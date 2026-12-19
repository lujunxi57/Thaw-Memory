//
//  MenuBarItemImageCache+DisplaySnapshots.swift
//  Project: Thaw
//
//  Copyright (Ice) © 2023–2025 Jordan Baird
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import Cocoa

extension MenuBarItemImageCache {
    // MARK: Per-Display Snapshots

    /// Force-recaptures a section for a specific display, including off-screen
    /// (hidden / always-hidden) items via SkyLight.
    ///
    /// For the Thaw Bar opening on another screen: updateCacheWithoutChecks
    /// skips off-screen items, and waiting for live refresh flashes the wrong tint.
    @MainActor
    func recaptureSection(
        _ section: MenuBarSection.Name,
        preferredDisplayID: CGDirectDisplayID
    ) async {
        guard let appState else { return }
        guard let resolvedScreen = Self.resolveScreen(preferredDisplayID: preferredDisplayID) else {
            return
        }
        let screen = resolvedScreen.screen
        let scale = screen.backingScaleFactor
        let items = appState.itemManager.itemCache.managedItems(for: section)
            .filter { !$0.isControlItem }
        guard !items.isEmpty else { return }

        MenuBarItemImageCache.diagLog.notice(
            "recaptureSection: section=\(section.logString) displayID=\(screen.displayID) items=\(items.count)"
        )

        await withCapturePermit {
            if section == .visible {
                await refreshImages(of: items, scale: scale, viaSCK: true)
                lastSCKRefreshAt = ContinuousClock.now
            } else {
                // Shares the live-refresh cadence so opens can't bypass the SkyLight throttle (#759).
                await awaitOffscreenRefreshSlot(for: section)
                await refreshImages(of: items, scale: scale, viaSCK: false)
            }
        }
        guard !Task.isCancelled else { return }
        storeImages(for: screen.displayID, capturedTags: items.map(\.tag))
    }

    /// Restores icons for items a display's notch swallowed.
    ///
    /// Those items have no window on that display, so `recaptureSection` can
    /// never capture them there. Copies the first match from another display's
    /// snapshot into `images` so the Thaw Bar paints a real icon instead of
    /// falling back to a blank app icon.
    @MainActor
    @discardableResult
    func restoreSwallowedItemImages(
        _ tags: [MenuBarItemTag],
        excluding displayID: CGDirectDisplayID
    ) -> Int {
        guard !tags.isEmpty else { return 0 }
        var restored = 0
        for tag in tags {
            guard Self.image(for: tag, in: images) == nil else { continue }
            for (candidateDisplayID, store) in imagesByDisplay where candidateDisplayID != displayID {
                guard let image = Self.image(for: tag, in: store) else { continue }
                images[tag] = image
                updateAccessOrder(for: tag)
                restored += 1
                break
            }
        }
        if restored > 0 {
            MenuBarItemImageCache.diagLog.notice(
                "restoreSwallowedItemImages: restored \(restored)/\(tags.count) icon(s) for display \(displayID)"
            )
        }
        return restored
    }

    /// Which display currently renders each swallowed item's window.
    ///
    /// Pure, so the grouping is testable: an item whose window has no live
    /// bounds, or that no display renders, is left out.
    static nonisolated func swallowedCapturePlan(
        items: [MenuBarItem],
        liveBounds: [CGWindowID: CGRect],
        displayFrames: [CGDirectDisplayID: CGRect]
    ) -> [CGDirectDisplayID: [MenuBarItem]] {
        var plan = [CGDirectDisplayID: [MenuBarItem]]()
        for item in items {
            guard let bounds = liveBounds[item.windowID] else { continue }
            guard let displayID = displayFrames.first(where: { $0.value.intersects(bounds) })?.key else {
                continue
            }
            plan[displayID, default: []].append(item)
        }
        return plan
    }

    /// Recaptures the icons of items a display's notch swallowed, live, from
    /// the display that still renders them.
    ///
    /// Those items have no window on the notched display, so nothing there can
    /// refresh them and the stored icon ages. Returns how many were recaptured.
    @MainActor
    @discardableResult
    func recaptureSwallowedItemImages(
        _ items: [MenuBarItem],
        excluding displayID: CGDirectDisplayID
    ) async -> Int {
        guard !items.isEmpty else { return 0 }
        let screens = NSScreen.screens.filter { $0.displayID != displayID }
        guard !screens.isEmpty else { return 0 }

        let displayFrames = Dictionary(
            uniqueKeysWithValues: screens.map { ($0.displayID, CGDisplayBounds($0.displayID)) }
        )

        var liveBounds = [CGWindowID: CGRect]()
        for item in items {
            if let bounds = Bridging.getWindowBounds(for: item.windowID) {
                liveBounds[item.windowID] = bounds
            }
        }
        var plan = Self.swallowedCapturePlan(
            items: items,
            liveBounds: liveBounds,
            displayFrames: displayFrames
        )
        var tagOverrides = [CGWindowID: MenuBarItemTag]()

        // If any swallowed item's cached windowID belongs to `displayID` or was
        // recycled, resolve its live on-screen copy from another display.
        let plannedWindowIDs = Set(plan.values.flatMap { $0.map(\.windowID) })
        let unresolved = items.filter { !plannedWindowIDs.contains($0.windowID) }
        if !unresolved.isEmpty {
            let orderedScreens = screens.sorted { lhs, rhs in
                if lhs.displayID == CGMainDisplayID() { return true }
                if rhs.displayID == CGMainDisplayID() { return false }
                return lhs.displayID < rhs.displayID
            }
            var otherDisplayItems = [CGDirectDisplayID: [MenuBarItem]]()
            for screen in orderedScreens {
                otherDisplayItems[screen.displayID] = await MenuBarItem.getMenuBarItems(
                    on: screen.displayID,
                    option: .onScreen
                )
            }
            for item in unresolved {
                for screen in orderedScreens {
                    let candidates = otherDisplayItems[screen.displayID] ?? []
                    if let liveCopy = LayoutSolver.crossDisplayMatch(for: item, in: candidates) {
                        plan[screen.displayID, default: []].append(liveCopy)
                        tagOverrides[liveCopy.windowID] = item.tag
                        break
                    }
                }
            }
        }

        guard !plan.isEmpty else {
            let diag = items.map { item in
                let b = liveBounds[item.windowID].map { "\($0)" } ?? "nil"
                return "\(item.uniqueIdentifier)(wid=\(item.windowID),bounds=\(b))"
            }.joined(separator: ", ")
            MenuBarItemImageCache.diagLog.warning(
                "recaptureSwallowedItemImages: none of \(items.count) item(s) render on other displays \(displayFrames): \(diag)"
            )
            return 0
        }

        var captured = 0
        await withCapturePermit {
            for (sourceID, group) in plan {
                guard let screen = screens.first(where: { $0.displayID == sourceID }) else { continue }
                await refreshImages(
                    of: group,
                    scale: screen.backingScaleFactor,
                    viaSCK: true,
                    tagOverrides: tagOverrides
                )
                captured += group.count
            }
        }
        guard !Task.isCancelled else { return captured }

        // Refresh the source display's snapshot too, without claiming it as the
        // last capture display: the bar's own tint still belongs to displayID.
        for (sourceID, group) in plan {
            var snapshot = imagesByDisplay[sourceID] ?? [:]
            for item in group {
                let tag = tagOverrides[item.windowID] ?? item.tag
                if let image = Self.image(for: tag, in: images) {
                    snapshot[tag] = image
                }
            }
            imagesByDisplay[sourceID] = snapshot
        }

        MenuBarItemImageCache.diagLog.notice(
            "recaptureSwallowedItemImages: refreshed \(captured)/\(items.count) icon(s) from other displays"
        )
        return captured
    }

    /// Waits for, then claims, the live-refresh offscreen slot for section.
    @MainActor
    private func awaitOffscreenRefreshSlot(for section: MenuBarSection.Name) async {
        let interval = Duration.seconds(
            MenuBarLiveRefreshPolicy.refreshInterval(
                for: section,
                target: Self.minIconRefreshInterval
            ) ?? MenuBarCaptureService.minAlwaysHiddenInterval
        )
        let now = ContinuousClock.now
        let lastCaptureAt: ContinuousClock.Instant? = switch section {
        case .hidden: lastHiddenRefreshAt
        case .alwaysHidden: lastAlwaysHiddenRefreshAt
        case .visible: nil
        }
        if let lastCaptureAt, now - lastCaptureAt < interval {
            try? await Task.sleep(for: interval - (now - lastCaptureAt))
        }
        let claimedAt = ContinuousClock.now
        switch section {
        case .hidden:
            lastHiddenRefreshAt = claimedAt
        case .alwaysHidden:
            lastAlwaysHiddenRefreshAt = claimedAt
        case .visible:
            break
        }
    }

    /// Restores a warm per-display snapshot for the Thaw Bar, or clears the
    /// section when only another screen's bitmaps are available.
    ///
    /// Call before ordering the panel front so it never paints another screen's icons.
    ///
    /// Returns true when a background recapture is still needed (cold or
    /// incomplete warm restore).
    @MainActor
    @discardableResult
    func prepareImagesForDisplay(_ displayID: CGDirectDisplayID, section: MenuBarSection.Name) -> Bool {
        guard let appState else { return true }
        let sectionItems = appState.itemManager.itemCache[section]
        guard !sectionItems.isEmpty else { return false }

        if let stored = imagesByDisplay[displayID], !stored.isEmpty {
            var applied = 0
            var missingTags = [MenuBarItemTag]()
            for item in sectionItems {
                if let image = Self.image(for: item.tag, in: stored) {
                    images[item.tag] = image
                    updateAccessOrder(for: item.tag)
                    applied += 1
                } else {
                    missingTags.append(item.tag)
                }
            }
            // Drop unrestored tags so previous-display bitmaps cannot linger
            // beside a partial warm restore.
            for tag in missingTags {
                images.removeValue(forKey: tag)
                accessOrder.remove(tag)
            }
            if applied > 0 {
                lastCaptureDisplayID = displayID
                MenuBarItemImageCache.diagLog.notice(
                    "prepareImagesForDisplay: restored \(applied)/\(sectionItems.count) icons for display \(displayID)"
                )
                return !missingTags.isEmpty
            }
        }

        if lastCaptureDisplayID != displayID {
            MenuBarItemImageCache.diagLog.notice(
                "prepareImagesForDisplay: no warm cache for display \(displayID); clearing section \(section.logString) to avoid wrong tint"
            )
            clearImages(for: section)
            return true
        }
        return !sectionHasCachedImages(section)
    }

    /// Snapshots the tags a capture just produced for displayID.
    ///
    /// Only the captured tags: images holds other sections' bitmaps, possibly
    /// from another display. Entries gone from images are dropped.
    @MainActor
    func storeImages(
        for displayID: CGDirectDisplayID,
        capturedTags: some Sequence<MenuBarItemTag>
    ) {
        var snapshot = (imagesByDisplay[displayID] ?? [:]).filter { images[$0.key] != nil }
        for tag in capturedTags {
            if let image = Self.image(for: tag, in: images) {
                snapshot[tag] = image
            }
        }
        guard !snapshot.isEmpty else { return }
        imagesByDisplay[displayID] = snapshot
        lastCaptureDisplayID = displayID
        pruneDisconnectedDisplayCaches()
        enforcePerDisplayCacheLimit()
    }

    @MainActor
    private func pruneDisconnectedDisplayCaches() {
        let connected = Set(NSScreen.screens.map(\.displayID))
        imagesByDisplay = imagesByDisplay.filter { connected.contains($0.key) }
    }

    /// Caps total icons retained across per-display snapshots.
    @MainActor
    private func enforcePerDisplayCacheLimit() {
        let total = imagesByDisplay.values.reduce(0) { $0 + $1.count }
        let limit = Self.maxCacheSize * max(imagesByDisplay.count, 1)
        guard total > limit else { return }

        let standing = lastCaptureDisplayID
        let victims = imagesByDisplay.keys.filter { $0 != standing }
        for displayID in victims {
            imagesByDisplay.removeValue(forKey: displayID)
            let remaining = imagesByDisplay.values.reduce(0) { $0 + $1.count }
            if remaining <= limit {
                return
            }
        }

        if var standingImages = standing.flatMap({ imagesByDisplay[$0] }),
           standingImages.count > Self.maxCacheSize
        {
            let keys = Array(standingImages.keys.prefix(standingImages.count - Self.maxCacheSize))
            for key in keys {
                standingImages.removeValue(forKey: key)
            }
            if let standing {
                imagesByDisplay[standing] = standingImages
            }
        }
    }

    /// Prepares icons for displayID and reports whether a fresh capture is needed.
    @MainActor
    func prepareImagesForThawBar(
        displayID: CGDirectDisplayID,
        section: MenuBarSection.Name
    ) -> Bool {
        prepareImagesForDisplay(displayID, section: section)
    }

    @MainActor
    private func sectionHasCachedImages(_ section: MenuBarSection.Name) -> Bool {
        guard let appState else { return false }
        let items = appState.itemManager.itemCache[section]
        guard !items.isEmpty else { return true }
        let keys = Set(images.keys)
        return items.contains { keys.contains($0.tag) }
    }
}

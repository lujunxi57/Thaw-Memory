//
//  MenuBarItemManager+ParkedDividerRelocation.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import Cocoa

// MARK: - Parked divider relocation

extension MenuBarItemManager {
    /// Whether a section's divider must be revealed so a relocation can cross it.
    ///
    /// A collapsed divider is parked far offscreen and snaps back on mouse-up,
    /// so every move across it fails (#899). Expanding the section brings the
    /// divider back on screen.
    static nonisolated func shouldRevealDivider(
        dividerBounds: CGRect?,
        screenFrames: [CGRect],
        sectionIsEnabled: Bool,
        sectionIsHidden: Bool,
        isRelocationInProgress: Bool,
        lastRelocationAt: ContinuousClock.Instant?,
        now: ContinuousClock.Instant,
        cooldown: Duration = .seconds(5)
    ) -> Bool {
        guard sectionIsEnabled, sectionIsHidden else { return false }
        guard !isRelocationInProgress else { return false }
        if let lastRelocationAt, lastRelocationAt.duration(to: now) < cooldown {
            return false
        }
        guard let dividerBounds else { return false }
        return !LayoutSolver.isOnScreen(bounds: dividerBounds, screenFrames: screenFrames)
    }

    /// The current on-screen bounds of a section's divider, or nil.
    @MainActor
    func dividerBounds(for name: MenuBarSection.Name) -> CGRect? {
        guard let appState,
              let controlItem = appState.menuBarManager.controlItem(withName: name),
              let window = controlItem.menuBarWindow ?? controlItem.window,
              let windowID = CGWindowID(exactly: window.windowNumber)
        else {
            return nil
        }
        return Bridging.getWindowBounds(for: windowID)
    }

    /// Reveals the sections whose parked dividers a cross-section relocation
    /// must cross, and waits for the dividers to land on screen.
    ///
    /// The caller must call `restoreCollapsedSections()` when it finishes,
    /// on every exit path.
    @MainActor
    func revealParkedDividersIfNeeded(needsAlwaysHiddenBoundary: Bool) async -> [MenuBarSection.Name] {
        guard let appState else { return [] }
        guard appState.isDraggingMenuBarItem != true else { return [] }

        let screenFrames = NSScreen.screens.map { CGDisplayBounds($0.displayID) }
        let now = ContinuousClock.now
        var revealed = [MenuBarSection.Name]()

        for name in [MenuBarSection.Name.hidden, .alwaysHidden] {
            if name == .alwaysHidden, !needsAlwaysHiddenBoundary { continue }
            guard let section = appState.menuBarManager.section(withName: name) else { continue }
            guard Self.shouldRevealDivider(
                dividerBounds: dividerBounds(for: name),
                screenFrames: screenFrames,
                sectionIsEnabled: section.isEnabled,
                sectionIsHidden: section.isHidden,
                isRelocationInProgress: isParkedDividerRelocationInProgress,
                lastRelocationAt: lastParkedDividerRelocationAt,
                now: now
            ) else { continue }
            section.show()
            revealed.append(name)
        }

        guard !revealed.isEmpty else { return [] }
        isParkedDividerRelocationInProgress = true
        lastParkedDividerRelocationAt = now
        temporarilyRevealedSectionNames = revealed

        // The caller re-reads geometry right after this; give the dividers time
        // to land so the plan anchors on real bounds.
        for _ in 0 ..< 20 {
            try? await Task.sleep(for: .milliseconds(50))
            let allOnScreen = revealed.allSatisfy { name in
                guard let bounds = dividerBounds(for: name) else { return false }
                return LayoutSolver.isOnScreen(bounds: bounds, screenFrames: screenFrames)
            }
            if allOnScreen { break }
        }

        MenuBarItemManager.diagLog.info(
            "Parked divider relocation: revealed \(revealed.map(\.rawValue)) for a cross-section move"
        )
        return revealed
    }

    /// Puts the sections revealed for a relocation back the way they were.
    @MainActor
    func restoreCollapsedSections() {
        guard let appState else {
            temporarilyRevealedSectionNames = []
            isParkedDividerRelocationInProgress = false
            return
        }
        for name in temporarilyRevealedSectionNames {
            appState.menuBarManager.section(withName: name)?.hide()
        }
        if !temporarilyRevealedSectionNames.isEmpty {
            MenuBarItemManager.diagLog.info(
                "Parked divider relocation: restored \(temporarilyRevealedSectionNames.map(\.rawValue))"
            )
        }
        temporarilyRevealedSectionNames = []
        isParkedDividerRelocationInProgress = false
    }
}

//
//  NotchSwallowedMatchingTests.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import CoreGraphics
import Testing
@testable import Thaw

/// Which visible items a notched display swallowed.
///
/// The copies macOS renders on another display lose the identity a cached
/// item carries (namespace from the source PID, real title), so matching is
/// geometric: pair by owner PID and width, right to left.
@Suite("Notch swallowed visible items")
struct NotchSwallowedMatchingTests {
    private func item(
        namespace: MenuBarItemTag.Namespace,
        title: String,
        windowID: CGWindowID,
        ownerPID: pid_t,
        minX: CGFloat,
        width: CGFloat,
        sourcePID: pid_t? = nil,
        isOnScreen: Bool = true
    ) -> MenuBarItem {
        MenuBarItem(
            tag: MenuBarItemTag(namespace: namespace, title: title, windowID: windowID),
            windowID: windowID,
            ownerPID: ownerPID,
            sourcePID: sourcePID ?? ownerPID,
            bounds: CGRect(x: minX, y: 0, width: width, height: 24),
            title: title,
            isOnScreen: isOnScreen
        )
    }

    @Test("An item rendered under the same tag is not swallowed")
    func sameTagIsNotSwallowed() {
        let visible = [item(namespace: .string("com.example.app"), title: "Item-0", windowID: 1, ownerPID: 500, minX: 2000, width: 38)]
        let onDisplay = [item(namespace: .string("com.example.app"), title: "Item-0", windowID: 77, ownerPID: 500, minX: 3700, width: 38)]
        #expect(LayoutSolver.notchSwallowedVisibleItems(visible: visible, onDisplay: onDisplay).isEmpty)
    }

    /// The regression: a copy with no title and a helper namespace used to
    /// report every visible item as swallowed.
    @Test("A titleless copy of the same process and width is not swallowed")
    func titlelessCopyMatches() {
        let visible = [item(namespace: .string("com.example.app"), title: "Item-0", windowID: 1, ownerPID: 500, minX: 2000, width: 38)]
        let onDisplay = [
            item(namespace: .string("com.example.app.helper"), title: "", windowID: 77, ownerPID: 500, minX: 3700, width: 38)
        ]
        #expect(LayoutSolver.notchSwallowedVisibleItems(visible: visible, onDisplay: onDisplay).isEmpty)
    }

    /// Six Stats icons, five of them on the notched display: the leftmost is
    /// the one the notch dropped.
    @Test("Only the leftmost item of a multi-icon app is swallowed")
    func leftmostOfManyIsSwallowed() {
        let visible = [
            item(namespace: .string("eu.exelban.Stats"), title: "Disk_speed", windowID: 1, ownerPID: 700, minX: 2252, width: 71),
            item(namespace: .string("eu.exelban.Stats"), title: "GPU_mini", windowID: 2, ownerPID: 700, minX: 2323, width: 47),
            item(namespace: .string("eu.exelban.Stats"), title: "CPU_mini", windowID: 3, ownerPID: 700, minX: 2370, width: 47),
            item(namespace: .string("eu.exelban.Stats"), title: "RAM_pie_chart", windowID: 4, ownerPID: 700, minX: 2417, width: 34),
            item(namespace: .string("eu.exelban.Stats"), title: "Sensors_sensors", windowID: 5, ownerPID: 700, minX: 2451, width: 45),
            item(namespace: .string("eu.exelban.Stats"), title: "Network_speed", windowID: 6, ownerPID: 700, minX: 2687, width: 71),
        ]
        let onDisplay = [
            item(namespace: .string("eu.exelban.Stats"), title: "", windowID: 11, ownerPID: 700, minX: 3579, width: 47),
            item(namespace: .string("eu.exelban.Stats"), title: "", windowID: 12, ownerPID: 700, minX: 3626, width: 47),
            item(namespace: .string("eu.exelban.Stats"), title: "", windowID: 13, ownerPID: 700, minX: 3673, width: 34),
            item(namespace: .string("eu.exelban.Stats"), title: "", windowID: 14, ownerPID: 700, minX: 3707, width: 45),
            item(namespace: .string("eu.exelban.Stats"), title: "", windowID: 15, ownerPID: 700, minX: 3943, width: 71),
        ]

        let swallowed = LayoutSolver.notchSwallowedVisibleItems(visible: visible, onDisplay: onDisplay)
        #expect(swallowed.map(\.uniqueIdentifier) == ["eu.exelban.Stats:Disk_speed"])
    }

    @Test("A whole app missing from the display is swallowed")
    func missingAppIsSwallowed() {
        let visible = [
            item(namespace: .string("com.a"), title: "Item-0", windowID: 1, ownerPID: 500, minX: 2000, width: 38),
            item(namespace: .string("com.b"), title: "Item-0", windowID: 2, ownerPID: 600, minX: 2100, width: 38),
        ]
        let onDisplay = [
            item(namespace: .string("com.a"), title: "", windowID: 77, ownerPID: 500, minX: 3700, width: 38)
        ]
        #expect(
            LayoutSolver.notchSwallowedVisibleItems(visible: visible, onDisplay: onDisplay)
                .map(\.uniqueIdentifier) == ["com.b:Item-0"]
        )
    }

    @Test("Swallowed items keep the visible section's left-to-right order")
    func outputKeepsVisibleOrder() {
        let visible = [
            item(namespace: .string("com.a"), title: "Item-0", windowID: 1, ownerPID: 500, minX: 2000, width: 60),
            item(namespace: .string("com.b"), title: "Item-0", windowID: 2, ownerPID: 600, minX: 2060, width: 38),
            item(namespace: .string("com.c"), title: "Item-0", windowID: 3, ownerPID: 800, minX: 2100, width: 38),
        ]
        let onDisplay = [
            item(namespace: .string("com.c"), title: "", windowID: 77, ownerPID: 800, minX: 3700, width: 38)
        ]
        #expect(
            LayoutSolver.notchSwallowedVisibleItems(visible: visible, onDisplay: onDisplay)
                .map(\.uniqueIdentifier) == ["com.a:Item-0", "com.b:Item-0"]
        )
    }

    /// With the hidden section expanded, its items render on this display too.
    /// They must not be paired against visible items.
    @Test("Items of another section on the display do not shift the pairing")
    func nonVisibleItemsAreRemovedFromThePool() {
        let visible = [
            item(namespace: .string("com.a"), title: "Item-0", windowID: 1, ownerPID: 500, minX: 2000, width: 38)
        ]
        let hidden = [
            item(namespace: .string("com.hidden"), title: "Item-0", windowID: 9, ownerPID: 900, minX: 1900, width: 38)
        ]
        let onDisplay = [
            item(namespace: .string("com.hidden"), title: "Item-0", windowID: 99, ownerPID: 900, minX: 3600, width: 38),
            item(namespace: .string("com.a"), title: "", windowID: 77, ownerPID: 500, minX: 3700, width: 38),
        ]
        #expect(
            LayoutSolver.notchSwallowedVisibleItems(
                visible: visible,
                onDisplay: onDisplay,
                nonVisible: hidden
            ).isEmpty
        )
    }

    @Test("Control items are never reported as swallowed")
    func controlItemsAreNeverSwallowed() {
        let chevron = MenuBarItem(
            tag: .visibleControlItem,
            windowID: 9,
            ownerPID: 1,
            sourcePID: 1,
            bounds: .zero,
            title: "Thaw.ControlItem.Visible",
            isOnScreen: true
        )
        #expect(LayoutSolver.notchSwallowedVisibleItems(visible: [chevron], onDisplay: []).isEmpty)
    }

    @Test("An empty display swallows every visible item")
    func emptyDisplaySwallowsEverything() {
        let visible = [
            item(namespace: .string("com.a"), title: "Item-0", windowID: 1, ownerPID: 500, minX: 2000, width: 38)
        ]
        #expect(LayoutSolver.notchSwallowedVisibleItems(visible: visible, onDisplay: []).count == 1)
    }

    /// Two same-titled siblings of one app are told apart by instance index;
    /// a same-width copy carrying the other index is that sibling.
    @Test("A same-titled sibling with another instance index is not this item")
    func sameTitleOtherInstanceIsNotMatched() {
        let visible = [
            MenuBarItem.fixture(
                tag: MenuBarItemTag(namespace: .string("com.a"), title: "Item-0", windowID: 10, instanceIndex: 1),
                windowID: 10
            )
        ]
        let onDisplay = [
            MenuBarItem.fixture(
                tag: MenuBarItemTag(namespace: .string("com.a"), title: "Item-0", windowID: 900, instanceIndex: 0),
                windowID: 900
            )
        ]

        #expect(LayoutSolver.notchSwallowedVisibleItems(visible: visible, onDisplay: onDisplay).count == 1)
    }

    @Test("An empty visible section swallows nothing")
    func emptyVisibleYieldsNothing() {
        #expect(LayoutSolver.notchSwallowedVisibleItems(visible: [], onDisplay: []).isEmpty)
    }

    // MARK: - temporaryShowAnchor

    @Test("Non-notched display prefers visible control item as temporary show anchor")
    func nonNotchedDisplayUsesVisibleControlAnchor() {
        let chevron = MenuBarItem(
            tag: .visibleControlItem,
            windowID: 1,
            ownerPID: 10,
            sourcePID: 10,
            bounds: CGRect(x: 2096, y: 0, width: 33, height: 24),
            title: "Thaw.ControlItem.Visible",
            isOnScreen: true
        )
        let qq = item(namespace: .string("com.tencent.qq"), title: "Item-0", windowID: 2, ownerPID: 20, minX: 2500, width: 32)
        let input = item(namespace: .string("com.apple.TextInputMenuAgent"), title: "Item-0", windowID: 3, ownerPID: 30, minX: 2758, width: 44)
        let anchor = LayoutSolver.temporaryShowAnchor(
            forItemTag: MenuBarItemTag(namespace: .string("com.a"), title: "Item-0", windowID: 99),
            itemWidth: 60,
            in: [chevron, qq, input],
            auxiliaryTopRightMinX: nil
        )
        #expect(anchor?.windowID == chevron.windowID)
    }

    @Test("Full notched display without visible control picks rightmost safe movable anchor inside auxR")
    func fullNotchedDisplayPicksRightmostSafeAnchor() {
        let notchRightX: CGFloat = 3512
        let monitor = item(namespace: .string("app.monitorcontrol.MonitorControl"), title: "", windowID: 10, ownerPID: 100, minX: 3555, width: 36)
        let qq = item(namespace: .string("com.tencent.qq"), title: "", windowID: 11, ownerPID: 101, minX: 3756, width: 32)
        let statsNet = item(namespace: .string("eu.exelban.Stats"), title: "", windowID: 12, ownerPID: 102, minX: 3943, width: 71)
        let input = item(namespace: .string("com.apple.TextInputMenuAgent"), title: "", windowID: 13, ownerPID: 103, minX: 4014, width: 44)
        let battery = MenuBarItem(
            tag: MenuBarItemTag(namespace: .controlCenter, title: "Battery", windowID: 15),
            windowID: 15,
            ownerPID: 104,
            sourcePID: 104,
            bounds: CGRect(x: 4058, y: 1692, width: 42, height: 43),
            title: "Battery",
            isOnScreen: true
        )
        let bentoBox = MenuBarItem(
            tag: MenuBarItemTag(namespace: .controlCenter, title: "BentoBox", windowID: 16),
            windowID: 16,
            ownerPID: 104,
            sourcePID: 104,
            bounds: CGRect(x: 4100, y: 1692, width: 34, height: 43),
            title: "BentoBox",
            isOnScreen: true
        )
        let clock = MenuBarItem(
            tag: MenuBarItemTag(namespace: .controlCenter, title: "Clock", windowID: 14),
            windowID: 14,
            ownerPID: 104,
            sourcePID: 104,
            bounds: CGRect(x: 4134, y: 1692, width: 130, height: 43),
            title: "Clock",
            isOnScreen: true
        )

        let anchor = LayoutSolver.temporaryShowAnchor(
            forItemTag: MenuBarItemTag(namespace: .string("moe.chenxy.oppopods.macos"), title: "Item-0", windowID: 11309),
            itemWidth: 72,
            in: [monitor, qq, statsNet, input, battery, bentoBox, clock],
            auxiliaryTopRightMinX: notchRightX
        )
        #expect(anchor?.windowID == input.windowID)
    }

    @Test("Notched display with ample room left of visible control still uses visible control")
    func notchedDisplayWithRoomKeepsVisibleControl() {
        let notchRightX: CGFloat = 3512
        let chevron = MenuBarItem(
            tag: .visibleControlItem,
            windowID: 1,
            ownerPID: 10,
            sourcePID: 10,
            bounds: CGRect(x: 3700, y: 1692, width: 33, height: 43),
            title: "Thaw.ControlItem.Visible",
            isOnScreen: true
        )
        let input = item(namespace: .string("com.apple.TextInputMenuAgent"), title: "", windowID: 2, ownerPID: 20, minX: 4014, width: 44)
        let anchor = LayoutSolver.temporaryShowAnchor(
            forItemTag: MenuBarItemTag(namespace: .string("com.a"), title: "Item-0", windowID: 99),
            itemWidth: 72,
            in: [chevron, input],
            auxiliaryTopRightMinX: notchRightX
        )
        #expect(anchor?.windowID == chevron.windowID)
    }

    // MARK: - crossDisplayMatch

    @Test("crossDisplayMatch resolves same-PID same-width sibling closest to preferredMaxX")
    func crossDisplayMatchDisambiguatesSamePIDSiblingsNearAnchor() {
        let diskSpeed = item(namespace: .string("eu.exelban.Stats"), title: "Disk_speed", windowID: 8742, ownerPID: 555, minX: 2335, width: 71)
        // On display 1 after moving Disk_speed left of TextInputMenuAgent (x=4014):
        // Network shifted left to 3872..3943, Disk_speed landed at 3943..4014.
        let onDisplay1Network = item(namespace: .string("eu.exelban.Stats"), title: "", windowID: 15684, ownerPID: 555, minX: 3872, width: 71)
        let onDisplay1Disk = item(namespace: .string("eu.exelban.Stats"), title: "", windowID: 15999, ownerPID: 555, minX: 3943, width: 71)

        let matched = LayoutSolver.crossDisplayMatch(
            for: diskSpeed,
            in: [onDisplay1Network, onDisplay1Disk],
            preferredMaxX: 4014
        )
        #expect(matched?.windowID == onDisplay1Disk.windowID)
    }
}

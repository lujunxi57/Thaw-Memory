//
//  MenuOpenExclusionTests.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import CoreGraphics
import Testing
@testable import Thaw

/// The open-menu probe must never treat a menu bar item's own window as a
/// menu. The cache only knows the active menu bar display's windows, so the
/// copies macOS renders on the other displays have to come from the menu bar
/// window list.
@Suite("Menu open probe exclusion")
struct MenuOpenExclusionTests {
    @Test("All three sources are excluded")
    func unionsEverySource() {
        let excluded = MenuBarItemManager.menuOpenExclusionSet(
            callerWindowIDs: [1],
            cachedWindowIDs: [2, 3],
            menuBarWindowIDs: [4, 5, 6]
        )
        #expect(excluded == [1, 2, 3, 4, 5, 6])
    }

    /// The regression: a copy on a display the cache does not know about kept
    /// the probe open and blocked every apply.
    @Test("A copy on another display is excluded without the cache knowing it")
    func coversCopiesTheCacheMisses() {
        let excluded = MenuBarItemManager.menuOpenExclusionSet(
            callerWindowIDs: [],
            cachedWindowIDs: [10],
            menuBarWindowIDs: [11, 12]
        )
        #expect(excluded.contains(11))
        #expect(excluded.contains(12))
    }

    @Test("Nothing to exclude yields an empty set")
    func emptySources() {
        #expect(
            MenuBarItemManager.menuOpenExclusionSet(
                callerWindowIDs: [],
                cachedWindowIDs: [],
                menuBarWindowIDs: []
            ).isEmpty
        )
    }

    @Test("An excluded window is not a candidate")
    func excludedWindowIsNotACandidate() {
        let outcome = MenuBarItemManager.classifyMenuWindowCandidates(
            candidates: [.init(windowID: 60, bounds: CGRect(x: 0, y: 0, width: 30, height: 24))],
            pointerLocation: nil,
            firstSeen: [:],
            now: ContinuousClock.now,
            isFirstProbe: false,
            threshold: MenuBarItemManager.menuWindowPersistenceThreshold,
            excludedWindowIDs: [60]
        )
        #expect(!outcome.isMenuOpen)
    }

    @Test("A shared menu scan respects each move's own exclusions")
    @MainActor
    func cachedScanKeepsExclusionsLocalToTheCaller() async {
        let manager = MenuBarItemManager()
        manager.menuOpenCheckCachedCandidates = [
            .init(windowID: 60, bounds: CGRect(x: 40, y: 80, width: 160, height: 220)),
        ]
        manager.menuOpenCheckCachedAt = .now

        #expect(!(await manager.isAnyMenuBarItemMenuOpen(excludingItemWindowIDs: [60])))
        #expect(await manager.isAnyMenuBarItemMenuOpen(excludingItemWindowIDs: [61]))
    }
}

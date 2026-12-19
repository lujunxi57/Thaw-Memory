//
//  SavedOrderMismatchGateTests.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import Testing
@testable import Thaw

/// The two pure helpers behind the "do not bake in a bar Thaw never arranged"
/// gate: which identifiers contradict the saved order, and when that blocks
/// the save.
@Suite("Saved order mismatch gate")
struct SavedOrderMismatchGateTests {
    private let start = ContinuousClock.now

    @Test("An identifier in the section the saved order gives it is not a contradiction")
    func matchingSectionIsNotAContradiction() {
        let contradicting = LayoutSolver.identifiersContradictingSavedOrder(
            currentSections: ["visible": ["a", "b"], "hidden": ["c"]],
            savedOrder: ["visible": ["a", "b"], "hidden": ["c"]]
        )
        #expect(contradicting.isEmpty)
    }

    @Test("An identifier the saved order puts in visible but the bar shows in always-hidden contradicts")
    func crossSectionMoveContradicts() {
        let contradicting = LayoutSolver.identifiersContradictingSavedOrder(
            currentSections: [
                "visible": ["a"],
                "hidden": [],
                "alwaysHidden": ["tokenmonitor"],
            ],
            savedOrder: ["visible": ["a", "tokenmonitor"], "hidden": []]
        )
        #expect(contradicting == ["tokenmonitor"])
    }

    @Test("An identifier the saved order never knew is not a contradiction")
    func unknownIdentifierIsNotAContradiction() {
        let contradicting = LayoutSolver.identifiersContradictingSavedOrder(
            currentSections: ["visible": ["newcomer"]],
            savedOrder: ["visible": ["a"]]
        )
        #expect(contradicting.isEmpty)
    }

    @Test("No contradiction never blocks")
    func noContradictionNeverBlocks() {
        #expect(!LayoutSolver.shouldBlockSaveForUnappliedMismatch(
            contradictingIdentifiers: [],
            mismatchFirstSeenAt: nil,
            now: start,
            lastApplyWasBlocked: true,
            hasPendingUserEdit: false
        ))
    }

    @Test("A blocked apply blocks for as long as it stays blocked")
    func blockedApplyBlocks() {
        #expect(LayoutSolver.shouldBlockSaveForUnappliedMismatch(
            contradictingIdentifiers: ["tokenmonitor"],
            mismatchFirstSeenAt: start - .seconds(600),
            now: start,
            lastApplyWasBlocked: true,
            hasPendingUserEdit: false
        ))
    }

    @Test("An unresolved contradiction blocks only for the grace window")
    func graceWindowBoundsTheBlock() {
        #expect(LayoutSolver.shouldBlockSaveForUnappliedMismatch(
            contradictingIdentifiers: ["tokenmonitor"],
            mismatchFirstSeenAt: start - .seconds(5),
            now: start,
            lastApplyWasBlocked: false,
            hasPendingUserEdit: false
        ))
        #expect(!LayoutSolver.shouldBlockSaveForUnappliedMismatch(
            contradictingIdentifiers: ["tokenmonitor"],
            mismatchFirstSeenAt: start - .seconds(31),
            now: start,
            lastApplyWasBlocked: false,
            hasPendingUserEdit: false
        ))
    }

    @Test("A first sighting with no stamp yet blocks")
    func firstSightingBlocks() {
        #expect(LayoutSolver.shouldBlockSaveForUnappliedMismatch(
            contradictingIdentifiers: ["tokenmonitor"],
            mismatchFirstSeenAt: nil,
            now: start,
            lastApplyWasBlocked: false,
            hasPendingUserEdit: false
        ))
    }

    @Test("A section whose live order matches the saved order has no drift")
    func matchingOrderHasNoDrift() {
        #expect(!LayoutSolver.hasRelativeOrderDrift(
            currentSections: ["visible": ["a", "b", "c"]],
            savedOrder: ["visible": ["a", "b", "c"]]
        ))
    }

    @Test("A swapped pair inside a section is order drift")
    func swappedPairIsDrift() {
        #expect(LayoutSolver.hasRelativeOrderDrift(
            currentSections: ["visible": ["a", "c", "b"]],
            savedOrder: ["visible": ["a", "b", "c"]]
        ))
    }

    @Test("An unknown item appearing does not count as drift")
    func newItemIsNotDrift() {
        #expect(!LayoutSolver.hasRelativeOrderDrift(
            currentSections: ["visible": ["a", "b", "newcomer"]],
            savedOrder: ["visible": ["a", "b"]]
        ))
    }

    @Test("No divergence never blocks")
    func noDivergenceNeverBlocks() {
        #expect(!LayoutSolver.shouldBlockSaveForUnresolvedDivergence(
            hasDivergence: false,
            firstSeenAt: nil,
            now: start,
            lastApplyWasBlocked: true,
            hasPendingUserEdit: false
        ))
    }

    @Test("A blocked apply blocks an unresolved divergence")
    func blockedApplyBlocksDivergence() {
        #expect(LayoutSolver.shouldBlockSaveForUnresolvedDivergence(
            hasDivergence: true,
            firstSeenAt: start - .seconds(600),
            now: start,
            lastApplyWasBlocked: true,
            hasPendingUserEdit: false
        ))
    }

    @Test("A pending user edit never blocks a divergence")
    func pendingUserEditNeverBlocksDivergence() {
        #expect(!LayoutSolver.shouldBlockSaveForUnresolvedDivergence(
            hasDivergence: true,
            firstSeenAt: start,
            now: start,
            lastApplyWasBlocked: true,
            hasPendingUserEdit: true
        ))
    }

    @Test("A Control Center item no display shows is a ghost")
    func undisplayedControlCenterItemIsAGhost() {
        let ghost = MenuBarItem(
            tag: MenuBarItemTag(namespace: .controlCenter, title: "NowPlaying", windowID: 1),
            windowID: 1,
            ownerPID: 688,
            sourcePID: 688,
            bounds: .zero,
            title: "NowPlaying",
            isOnScreen: false
        )
        let shown = MenuBarItem(
            tag: MenuBarItemTag(namespace: .controlCenter, title: "Clock", windowID: 2),
            windowID: 2,
            ownerPID: 688,
            sourcePID: 688,
            bounds: .zero,
            title: "Clock",
            isOnScreen: true
        )
        let thirdParty = MenuBarItem(
            tag: MenuBarItemTag(namespace: .string("com.example.app"), title: "Item-0", windowID: 3),
            windowID: 3,
            ownerPID: 500,
            sourcePID: 500,
            bounds: .zero,
            title: "Item-0",
            isOnScreen: false
        )
        #expect(MenuBarItemManager.isUndisplayedControlCenterItem(ghost))
        #expect(!MenuBarItemManager.isUndisplayedControlCenterItem(shown))
        #expect(!MenuBarItemManager.isUndisplayedControlCenterItem(thirdParty))
    }

    @Test("A pending user edit is never blocked")
    func pendingUserEditWins() {
        #expect(!LayoutSolver.shouldBlockSaveForUnappliedMismatch(
            contradictingIdentifiers: ["tokenmonitor"],
            mismatchFirstSeenAt: start,
            now: start,
            lastApplyWasBlocked: true,
            hasPendingUserEdit: true
        ))
    }
}

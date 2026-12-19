//
//  ParkedDividerRelocationTests.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import CoreGraphics
import Testing
@testable import Thaw

/// A collapsed divider is parked far offscreen and snaps back on mouse-up, so
/// a relocation across it always fails. The reveal step brings it back on
/// screen; these tests cover when it may run.
@Suite("Parked divider relocation")
struct ParkedDividerRelocationTests {
    private let screen = CGRect(x: 0, y: 0, width: 3008, height: 1692)
    private let parked = CGRect(x: -2920, y: 0, width: 1, height: 24)
    private let onScreen = CGRect(x: 2013, y: 0, width: 33, height: 24)
    private let start = ContinuousClock.now

    private func shouldReveal(
        bounds: CGRect?,
        enabled: Bool = true,
        hidden: Bool = true,
        inProgress: Bool = false,
        lastAt: ContinuousClock.Instant? = nil,
        now: ContinuousClock.Instant? = nil
    ) -> Bool {
        MenuBarItemManager.shouldRevealDivider(
            dividerBounds: bounds,
            screenFrames: [screen],
            sectionIsEnabled: enabled,
            sectionIsHidden: hidden,
            isRelocationInProgress: inProgress,
            lastRelocationAt: lastAt,
            now: now ?? start
        )
    }

    @Test("A parked divider of a hidden, enabled section is revealed")
    func parkedDividerIsRevealed() {
        #expect(shouldReveal(bounds: parked))
    }

    @Test("A divider already on screen is left alone")
    func onScreenDividerIsLeftAlone() {
        #expect(!shouldReveal(bounds: onScreen))
    }

    @Test("A relocation in progress never reveals again")
    func reentrancyIsBlocked() {
        #expect(!shouldReveal(bounds: parked, inProgress: true))
    }

    @Test("The cooldown keeps a failing relocation from looping")
    func cooldownBlocksLoops() {
        #expect(!shouldReveal(bounds: parked, lastAt: start - .seconds(1), now: start))
        #expect(shouldReveal(bounds: parked, lastAt: start - .seconds(6), now: start))
    }

    @Test("A disabled or already revealed section is left alone")
    func disabledOrRevealedIsLeftAlone() {
        #expect(!shouldReveal(bounds: parked, enabled: false))
        #expect(!shouldReveal(bounds: parked, hidden: false))
    }

    @Test("Unknown divider bounds are left alone")
    func unknownBoundsAreLeftAlone() {
        #expect(!shouldReveal(bounds: nil))
    }
}

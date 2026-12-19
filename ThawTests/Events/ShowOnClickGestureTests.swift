//
//  ShowOnClickGestureTests.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import CoreGraphics
import Testing
@testable import Thaw

/// Show-on-click gesture classification. Ordinary repeated clicks on empty menu
/// bar space opened always-hidden, which on an empty section replaced a working
/// Thaw Bar with "No items in this section".
@Suite("Show on click gestures")
struct ShowOnClickGestureTests {
    private let start = ContinuousClock.now

    @Test("A single click is never a double click")
    func singleClickIsNotDouble() {
        #expect(!HIDEventManager.isGenuineShowOnClickDoubleClick(
            clickCount: 1,
            location: CGPoint(x: 100, y: 10),
            previousLocation: CGPoint(x: 100, y: 10),
            previousAt: start,
            now: start + .milliseconds(100),
            interval: 0.5
        ))
    }

    @Test("Two clicks inside the interval at the same spot are a double click")
    func genuineDoubleClick() {
        #expect(HIDEventManager.isGenuineShowOnClickDoubleClick(
            clickCount: 2,
            location: CGPoint(x: 100, y: 10),
            previousLocation: CGPoint(x: 102, y: 11),
            previousAt: start,
            now: start + .milliseconds(200),
            interval: 0.5
        ))
    }

    /// The regression: macOS kept counting clickCount past the interval the
    /// guard is armed for, so a plain click a second and a half later opened
    /// always-hidden.
    @Test("A repeated click past the interval is not a double click")
    func lateRepeatedClickIsNotDouble() {
        #expect(!HIDEventManager.isGenuineShowOnClickDoubleClick(
            clickCount: 2,
            location: CGPoint(x: 100, y: 10),
            previousLocation: CGPoint(x: 100, y: 10),
            previousAt: start,
            now: start + .milliseconds(1650),
            interval: 0.5
        ))
    }

    @Test("A click far from the previous one is not a double click")
    func distantClickIsNotDouble() {
        #expect(!HIDEventManager.isGenuineShowOnClickDoubleClick(
            clickCount: 2,
            location: CGPoint(x: 400, y: 10),
            previousLocation: CGPoint(x: 100, y: 10),
            previousAt: start,
            now: start + .milliseconds(200),
            interval: 0.5
        ))
    }

    @Test("A first click has no previous click to pair with")
    func firstClickIsNotDouble() {
        #expect(!HIDEventManager.isGenuineShowOnClickDoubleClick(
            clickCount: 2,
            location: CGPoint(x: 100, y: 10),
            previousLocation: nil,
            previousAt: nil,
            now: start,
            interval: 0.5
        ))
    }

    @Test("An empty always-hidden section is never revealed")
    func emptyAlwaysHiddenIsNeverRevealed() {
        #expect(!HIDEventManager.shouldRevealAlwaysHidden(hasItems: false, isExplicit: true))
    }

    @Test("An implicit gesture never reveals always-hidden")
    func implicitGestureNeverReveals() {
        #expect(!HIDEventManager.shouldRevealAlwaysHidden(hasItems: true, isExplicit: false))
    }

    @Test("An explicit gesture on a populated section reveals it")
    func explicitGestureReveals() {
        #expect(HIDEventManager.shouldRevealAlwaysHidden(hasItems: true, isExplicit: true))
    }
}

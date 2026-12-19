//
//  ThawBarCompositionTests.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import CoreGraphics
import Testing
@testable import Thaw

/// What the Thaw Bar renders on a display whose notch swallowed visible items,
/// and which display a live recapture of those items must read from.
@Suite("Thaw Bar composition")
struct ThawBarCompositionTests {
    private func item(_ bundleID: String, _ title: String, windowID: CGWindowID) -> MenuBarItem {
        MenuBarItem.fixture(
            tag: MenuBarItemTag(namespace: .string(bundleID), title: title, windowID: windowID),
            windowID: windowID
        )
    }

    // MARK: thawBarItems

    @Test("The visible section shows only what the notch swallowed")
    func visibleSectionShowsOnlySwallowed() {
        let visible = [item("com.a", "Item-0", windowID: 1), item("com.b", "Item-0", windowID: 2)]
        let swallowed = [item("com.a", "Item-0", windowID: 1)]

        let result = MenuBarItemManager.thawBarItems(
            section: .visible,
            sectionItems: visible,
            swallowed: swallowed
        )
        #expect(result.map(\.uniqueIdentifier) == ["com.a:Item-0"])
    }

    @Test("Without swallowed items the visible section is unchanged")
    func visibleSectionWithoutSwallowedIsUnchanged() {
        let visible = [item("com.a", "Item-0", windowID: 1), item("com.b", "Item-0", windowID: 2)]

        let result = MenuBarItemManager.thawBarItems(
            section: .visible,
            sectionItems: visible,
            swallowed: []
        )
        #expect(result.map(\.uniqueIdentifier) == ["com.a:Item-0", "com.b:Item-0"])
    }

    @Test("The hidden section keeps its items and gains the swallowed ones")
    func hiddenSectionAppendsSwallowed() {
        let hidden = [item("com.hidden", "Item-0", windowID: 3)]
        let swallowed = [item("com.a", "Item-0", windowID: 1)]

        let result = MenuBarItemManager.thawBarItems(
            section: .hidden,
            sectionItems: hidden,
            swallowed: swallowed
        )
        #expect(result.map(\.uniqueIdentifier) == ["com.hidden:Item-0", "com.a:Item-0"])
    }

    @Test("A swallowed item already in the section is not duplicated")
    func noDuplicates() {
        let hidden = [item("com.a", "Item-0", windowID: 1)]
        let swallowed = [item("com.a", "Item-0", windowID: 1)]

        let result = MenuBarItemManager.thawBarItems(
            section: .hidden,
            sectionItems: hidden,
            swallowed: swallowed
        )
        #expect(result.count == 1)
    }

    @Test("The always-hidden section never gains swallowed items")
    func alwaysHiddenIsUntouched() {
        let alwaysHidden = [item("com.ah", "Item-0", windowID: 4)]
        let swallowed = [item("com.a", "Item-0", windowID: 1)]

        let result = MenuBarItemManager.thawBarItems(
            section: .alwaysHidden,
            sectionItems: alwaysHidden,
            swallowed: swallowed
        )
        #expect(result.map(\.uniqueIdentifier) == ["com.ah:Item-0"])
    }

    // MARK: swallowedCapturePlan

    @Test("Each swallowed item is planned on the display that renders it")
    func plansByRenderingDisplay() {
        let a = item("com.a", "Item-0", windowID: 11)
        let b = item("com.b", "Item-0", windowID: 12)

        let plan = MenuBarItemImageCache.swallowedCapturePlan(
            items: [a, b],
            liveBounds: [
                11: CGRect(x: 100, y: 0, width: 30, height: 24),
                12: CGRect(x: -900, y: 0, width: 30, height: 24),
            ],
            displayFrames: [
                3: CGRect(x: 0, y: 0, width: 3008, height: 1692),
                2: CGRect(x: -1710, y: 0, width: 1710, height: 1112),
            ]
        )

        #expect(plan[3]?.map(\.windowID) == [11])
        #expect(plan[2]?.map(\.windowID) == [12])
    }

    @Test("An item with no live bounds is not planned")
    func missingBoundsAreSkipped() {
        let a = item("com.a", "Item-0", windowID: 11)

        let plan = MenuBarItemImageCache.swallowedCapturePlan(
            items: [a],
            liveBounds: [:],
            displayFrames: [3: CGRect(x: 0, y: 0, width: 3008, height: 1692)]
        )
        #expect(plan.isEmpty)
    }

    @Test("An item no display renders is not planned")
    func offDisplayItemIsSkipped() {
        let a = item("com.a", "Item-0", windowID: 11)

        let plan = MenuBarItemImageCache.swallowedCapturePlan(
            items: [a],
            liveBounds: [11: CGRect(x: -9000, y: 0, width: 30, height: 24)],
            displayFrames: [3: CGRect(x: 0, y: 0, width: 3008, height: 1692)]
        )
        #expect(plan.isEmpty)
    }

    @Test("Nothing to recapture plans nothing")
    func emptyInputPlansNothing() {
        #expect(
            MenuBarItemImageCache.swallowedCapturePlan(
                items: [],
                liveBounds: [:],
                displayFrames: [:]
            ).isEmpty
        )
    }
}

//
//  ThawBarOpeningCaptureTests.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import CoreGraphics
import Testing
@testable import Thaw

@MainActor
@Suite("Thaw Bar first icon row")
struct ThawBarOpeningCaptureTests {
    private let items = [CGWindowID(1), CGWindowID(2)].map { id in
        MenuBarItem.fixture(
            tag: .appItem(bundleID: "test.app", title: String(id), windowID: id),
            windowID: id
        )
    }

    private func waits(
        _ opening: ThawBarOpeningCapture,
        cache: MenuBarItemImageCache,
        section: MenuBarSection.Name = .hidden,
        prefersAppIcons: Bool = false,
        canCapture: Bool = true
    ) -> Bool {
        opening.shouldWaitForCaptures(
            for: items,
            in: section,
            cache: cache,
            prefersAppIcons: prefersAppIcons,
            canCapture: canCapture
        )
    }

    @Test("Always Hidden shows its item row while previews are pending")
    func alwaysHiddenDoesNotBlockTheRow() {
        let cache = MenuBarItemImageCache()
        let opening = ThawBarOpeningCapture()

        #expect(!waits(opening, cache: cache, section: .alwaysHidden))
        #expect(waits(opening, cache: cache))
    }

    @Test("Cold and partial openings wait, and warm and repeated openings show their captures")
    func firstRow() throws {
        let cache = MenuBarItemImageCache()
        let opening = ThawBarOpeningCapture()
        let context = try #require(CGContext(
            data: nil,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        let glyph = try #require(context.makeImage())
        let capture = MenuBarItemImageCache.CapturedImage(cgImage: glyph, scale: 1)

        #expect(waits(opening, cache: cache))
        cache.images[items[0].tag] = capture
        #expect(waits(opening, cache: cache))
        cache.images[items[1].tag] = capture
        #expect(!waits(opening, cache: cache))
        #expect(!waits(ThawBarOpeningCapture(), cache: cache))
    }

    @Test("Capture failure releases fallback only for its own presentation")
    func fallbackAfterAttempt() {
        let cache = MenuBarItemImageCache()
        let old = ThawBarOpeningCapture()
        let next = ThawBarOpeningCapture()

        old.isPending = false
        #expect(!waits(old, cache: cache))
        #expect(waits(next, cache: cache))
        #expect(!waits(next, cache: cache, canCapture: false))
        #expect(!waits(next, cache: cache, prefersAppIcons: true))
    }
}

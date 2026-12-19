//
//  CompactImageTrimTests.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import CoreGraphics
import Testing
@testable import Thaw

/// The floating Thaw Bar trims only the vertical padding of a capture.
///
/// macOS bakes the menu bar's item spacing into each item's frame, so trimming
/// the transparent left and right margins glued every icon to its neighbour.
@MainActor
@Suite("Compact capture trimming")
struct CompactImageTrimTests {
    /// An opaque rectangle floating in transparent padding.
    private func makeImage(width: Int, height: Int, opaque: CGRect) -> CGImage {
        let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.clear(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
        context.fill(opaque)
        return context.makeImage()!
    }

    private func cache(width: Int, height: Int, opaque: CGRect) -> (MenuBarItemImageCache, MenuBarItemTag) {
        let tag = MenuBarItemTag(namespace: .string("com.example.app"), title: "Item-0", windowID: 1)
        let image = makeImage(width: width, height: height, opaque: opaque)
        let cache = MenuBarItemImageCache(
            images: [tag: MenuBarItemImageCache.CapturedImage(cgImage: image, scale: 1)]
        )
        return (cache, tag)
    }

    @Test("The native horizontal padding survives")
    func keepsHorizontalPadding() {
        let (cache, tag) = cache(width: 60, height: 43, opaque: CGRect(x: 8, y: 10, width: 44, height: 22))
        let compact = cache.compactImage(for: tag)
        #expect(compact?.size.width == 60)
    }

    @Test("The vertical padding of a notched capture is trimmed")
    func trimsVerticalPadding() {
        let (cache, tag) = cache(width: 60, height: 43, opaque: CGRect(x: 8, y: 10, width: 44, height: 22))
        let compact = cache.compactImage(for: tag)
        #expect(compact?.size.height == 22)
    }

    @Test("A capture already flush vertically keeps its height")
    func keepsFlushHeight() {
        let (cache, tag) = cache(width: 40, height: 24, opaque: CGRect(x: 4, y: 0, width: 32, height: 24))
        let compact = cache.compactImage(for: tag)
        #expect(compact?.size.height == 24)
        #expect(compact?.size.width == 40)
    }

    @Test("An item with no capture has no compact image")
    func missingCaptureYieldsNothing() {
        let tag = MenuBarItemTag(namespace: .string("com.example.app"), title: "Item-0", windowID: 2)
        let cache = MenuBarItemImageCache()
        #expect(cache.compactImage(for: tag) == nil)
    }
}

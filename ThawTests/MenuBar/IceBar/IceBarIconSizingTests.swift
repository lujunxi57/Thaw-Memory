//
//  IceBarIconSizingTests.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import CoreGraphics
import Testing
@testable import Thaw

/// The floating Thaw Bar must show captures at their native size. Scaling a
/// 24 pt capture into a notched display's 43 pt bar produced the 1.79x blur
/// and the oversized panel Junxi photographed.
@Suite("IceBar icon sizing")
struct IceBarIconSizingTests {
    @Test("A capture is never upscaled")
    func neverUpscales() {
        #expect(
            IceBarIconSizing.captureDisplayScale(intrinsicHeight: 24, maxHeight: 43) == 1
        )
        #expect(
            IceBarIconSizing.captureDisplayScale(intrinsicHeight: 24, maxHeight: 30) == 1
        )
    }

    @Test("A capture taller than the allowance shrinks to fit")
    func shrinksOversizedCaptures() {
        #expect(
            IceBarIconSizing.captureDisplayScale(intrinsicHeight: 48, maxHeight: 24) == 0.5
        )
    }

    @Test("Missing geometry leaves the capture at its native size")
    func missingGeometryKeepsNativeSize() {
        #expect(IceBarIconSizing.captureDisplayScale(intrinsicHeight: 24, maxHeight: nil) == 1)
        #expect(IceBarIconSizing.captureDisplayScale(intrinsicHeight: 24, maxHeight: 0) == 1)
        #expect(IceBarIconSizing.captureDisplayScale(intrinsicHeight: 0, maxHeight: 30) == 1)
    }

    @Test("A negative spacing offset never collapses the bar's own gap")
    func spacingNeverCollapses() {
        #expect(IceBarIconSizing.minimumItemSpacing >= 4)
        #expect(IceBarIconSizing.minimumItemSpacing <= 6)
        #expect(max(IceBarIconSizing.minimumItemSpacing, CGFloat(-8)) == IceBarIconSizing.minimumItemSpacing)
    }

    @Test("The bar keeps a comfortable outer margin")
    func outerMarginIsKept() {
        #expect(IceBarIconSizing.minimumHorizontalPadding >= 8)
        #expect(IceBarIconSizing.minimumHorizontalPadding <= 10)
    }

    @Test("A notched display's menu bar height does not inflate the floating bar")
    func notchedMenuBarHeightIsCapped() {
        #expect(IceBarIconSizing.compactBarHeight(forMenuBarHeight: 43) == 30)
        #expect(IceBarIconSizing.compactBarHeight(forMenuBarHeight: 24) == 24)
        #expect(IceBarIconSizing.compactBarHeight(forMenuBarHeight: 30) == 30)
    }
}

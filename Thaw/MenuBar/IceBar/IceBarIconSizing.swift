//
//  IceBarIconSizing.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import CoreGraphics

/// Sizing rules for the floating Thaw Bar's icons and panel.
///
/// The bar floats below the menu bar and has no notch to make room for, so a
/// notched display's taller menu bar must not inflate it: a 24 pt capture
/// stretched into a 43 pt bar is a 1.79x upscale.
enum IceBarIconSizing {
    /// Tall enough for a 24 pt capture plus its rounded pill padding.
    static nonisolated let maxCompactBarHeight: CGFloat = 30

    /// The floating bar's content height for a given menu bar height.
    static nonisolated func compactBarHeight(forMenuBarHeight menuBarHeight: CGFloat) -> CGFloat {
        min(menuBarHeight, maxCompactBarHeight)
    }

    /// The floating bar's own minimum gap between two icons.
    ///
    /// `itemSpacingOffset` tunes the system menu bar, where macOS bakes the
    /// spacing into each item's frame. The floating bar keeps that native
    /// padding in its captures, and an offset of -8 must not collapse the gap
    /// between icons to zero.
    static nonisolated let minimumItemSpacing: CGFloat = 4

    /// The floating bar's own minimum left and right margin.
    static nonisolated let minimumHorizontalPadding: CGFloat = 10

    /// The scale a capture is displayed at. Never above 1.
    static nonisolated func captureDisplayScale(
        intrinsicHeight: CGFloat,
        maxHeight: CGFloat?
    ) -> CGFloat {
        guard let maxHeight, maxHeight > 0, intrinsicHeight > 0 else { return 1 }
        return min(1, maxHeight / intrinsicHeight)
    }
}

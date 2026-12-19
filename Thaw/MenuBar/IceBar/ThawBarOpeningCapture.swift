//
//  ThawBarOpeningCapture.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import SwiftUI

/// Each presentation owns its first capture. A closing panel's task cannot
/// release a newer panel's loading state.
@MainActor
@Observable
final class ThawBarOpeningCapture {
    var isPending = true

    func shouldWaitForCaptures(
        for items: [MenuBarItem],
        in section: MenuBarSection.Name,
        cache: MenuBarItemImageCache,
        prefersAppIcons: Bool,
        canCapture: Bool
    ) -> Bool {
        // Always Hidden already knows its items and can offer them while its previews arrive.
        section != .alwaysHidden && isPending && !prefersAppIcons && canCapture && items.contains {
            MenuBarItemImageCache.image(for: $0.tag, in: cache.images) == nil
        }
    }

    /// A partial snapshot still has items that would briefly show their app icons.
    @ViewBuilder
    func row(
        for items: [MenuBarItem],
        in section: MenuBarSection.Name,
        cache: MenuBarItemImageCache,
        prefersAppIcons: Bool,
        canCapture: Bool,
        @ViewBuilder content: () -> some View
    ) -> some View {
        if shouldWaitForCaptures(for: items, in: section, cache: cache, prefersAppIcons: prefersAppIcons, canCapture: canCapture) {
            Text("Loading menu bar items…")
                .padding(.horizontal, 10)
        } else {
            content()
        }
    }
}

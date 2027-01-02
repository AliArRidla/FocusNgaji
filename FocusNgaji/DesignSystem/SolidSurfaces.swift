//
//  SolidSurfaces.swift
//  FocusNgaji
//
//  Solid surface treatment (DECISIONS.md V-08, V-10 revised Jan 2, 2027).
//  Cards and controls are flat fills on the FocusPomo palette — white cards
//  and soft neutral pills in light mode — instead of Liquid Glass. Pinned
//  headers keep the system scroll-edge blur (`pinnedHeader`) so scrolled
//  content fades underneath the header row, as in the summary reference.
//

import SwiftUI

extension View {
    /// Fills `shape` with a solid semantic colour (no glass, no outline).
    ///
    /// - Parameters:
    ///   - shape: Outline of the surface (capsule, circle, rounded rectangle…).
    ///   - fill: A palette colour; category colours are only used where V-05
    ///     allows them (chart bars, calendar blocks, summary bars).
    func solidFill<S: Shape>(in shape: S, fill: Color) -> some View {
        background { shape.fill(fill) }
    }

    /// Pins `header` to the top and lets scrolling content fade underneath it.
    ///
    /// - Parameter header: The header content; laid out above the scrolling
    ///   content and kept clear of the top safe area.
    @ViewBuilder
    func pinnedHeader<Header: View>(@ViewBuilder _ header: () -> Header) -> some View {
        if #available(iOS 26.0, *) {
            // `.soft` is explicit: the automatic style differs between iOS 26 and 27.
            scrollEdgeEffectStyle(.soft, for: .top)
                .safeAreaBar(edge: .top, spacing: 0, content: header)
        } else {
            safeAreaInset(edge: .top, spacing: 0) {
                header().background(.ultraThinMaterial)
            }
        }
    }
}

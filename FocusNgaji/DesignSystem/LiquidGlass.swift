//
//  LiquidGlass.swift
//  FocusNgaji
//
//  Liquid Glass (iOS 26+) is the default surface treatment for controls,
//  cards, and pinned headers (DECISIONS.md V-08, V-10; ARCHITECTURE.md §7).
//  Every helper here keeps a material/solid fallback so the design system
//  still compiles and looks intentional on older systems.
//
//  - `liquidGlass(in:tint:interactive:)` dresses a control or card in glass.
//    Use `interactive: true` for anything tappable (it reacts to touch with
//    the system glass response) and keep it off for purely decorative fills.
//  - `glassHeader { … }` pins a header to the top of a scrolling page and
//    lets the content scroll underneath a soft edge effect.
//

import SwiftUI

extension View {
    /// Dresses the view in a Liquid Glass shape.
    ///
    /// - Parameters:
    ///   - shape: Outline of the glass (capsule, circle, rounded rectangle…).
    ///   - tint: Optional colour tint; `nil` keeps the neutral clear glass.
    ///     Semantic tokens only, so category colours never sit behind text
    ///     (V-05).
    ///   - interactive: `true` for tappable controls so the glass answers
    ///     touches; `false` for decorative surfaces.
    @ViewBuilder
    func liquidGlass<S: Shape>(in shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular.tint(tint).interactive(interactive), in: shape)
        } else {
            background {
                if let tint {
                    shape.fill(tint)
                } else {
                    shape.fill(.ultraThinMaterial)
                }
            }
            .overlay { shape.stroke(.white.opacity(0.5), lineWidth: 1).allowsHitTesting(false) }
        }
    }

    /// Pins `header` to the top and lets scrolling content fade underneath it.
    ///
    /// - Parameter header: The header content; laid out above the scrolling
    ///   content and kept clear of the top safe area.
    @ViewBuilder
    func glassHeader<Header: View>(@ViewBuilder _ header: () -> Header) -> some View {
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

//
//  LiquidGlass.swift
//  FocusNgaji
//
//  Liquid Glass on iOS 26+, with a material/solid fallback for older systems.
//

import SwiftUI

extension View {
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

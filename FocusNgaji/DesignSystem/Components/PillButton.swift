//
//  PillButton.swift
//  FocusNgaji
//
//  Secondary capsule button on Liquid Glass. `tonal` is tinted with
//  `Palette.pill` (e.g. "Show All"), `outline` is clear glass with a
//  hairline ring (e.g. a "2D ⌄" range picker). The primary tinted button
//  lives in `PrimaryCapsuleButton`.
//

import SwiftUI

struct PillButton: View {
    /// Which side of the title an optional SF Symbol is drawn on.
    enum ImagePlacement {
        case leading
        case trailing
    }

    private let title: String
    private let systemImage: String?
    private let imagePlacement: ImagePlacement
    private let variant: PillButtonStyle.Variant
    private let action: () -> Void

    /// - Parameters:
    ///   - title: Button label.
    ///   - systemImage: Optional SF Symbol, e.g. `chevron.down` for a picker pill.
    ///   - imagePlacement: Whether the symbol leads or trails the title.
    ///   - variant: `tonal` or `outline` fill treatment.
    ///   - action: Performed when the button is tapped.
    init(
        _ title: String,
        systemImage: String? = nil,
        imagePlacement: ImagePlacement = .leading,
        variant: PillButtonStyle.Variant = .tonal,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.systemImage = systemImage
        self.imagePlacement = imagePlacement
        self.variant = variant
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage, imagePlacement == .leading {
                    Image(systemName: systemImage)
                        .imageScale(.small)
                }
                Text(title)
                if let systemImage, imagePlacement == .trailing {
                    Image(systemName: systemImage)
                        .imageScale(.small)
                }
            }
        }
        .buttonStyle(PillButtonStyle(variant: variant))
    }
}

struct PillButtonStyle: ButtonStyle {
    enum Variant {
        case tonal
        case outline
    }

    var variant: Variant = .tonal
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.buttonLabel)
            .foregroundStyle(Palette.ink.color)
            .lineLimit(1)
            .padding(.horizontal, 22)
            .padding(.vertical, 13)
            .frame(minHeight: 48)
            .liquidGlass(in: Capsule(), tint: tint, interactive: true)
            .overlay {
                if variant == .outline {
                    Capsule()
                        .strokeBorder(Palette.line.color, lineWidth: 1)
                }
            }
            .contentShape(Capsule())
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }

    private var tint: Color? {
        switch variant {
        case .tonal:
            Palette.pill.color
        case .outline:
            nil
        }
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static var tonalPill: PillButtonStyle {
        PillButtonStyle(variant: .tonal)
    }

    static var outlinePill: PillButtonStyle {
        PillButtonStyle(variant: .outline)
    }
}

#if DEBUG
#Preview("Pill buttons") {
    ZStack {
        ScreenBackground(style: .canvas)
        VStack(spacing: 16) {
            HStack(spacing: 12) {
                PillButton("2D", systemImage: "chevron.down", imagePlacement: .trailing, variant: .outline) {}
                PillButton("All categories", systemImage: "chevron.down", imagePlacement: .trailing, variant: .outline) {}
            }
            PillButton("Show All") {}
                .frame(maxWidth: .infinity)
            PillButton("Outline with icon", systemImage: "plus", variant: .outline) {}
            PillButton("Disabled") {}
                .disabled(true)
        }
        .padding(24)
    }
}
#endif

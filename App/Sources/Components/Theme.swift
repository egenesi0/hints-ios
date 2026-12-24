import HintsCore
import SwiftUI

extension Color {
    static let accentInk = Color("AccentInk")
    static let mysteryCover = Color("MysteryCover")
    static let mysteryGlyph = Color("MysteryGlyph")
    static let screen = Color(.systemGroupedBackground)
    static let panel = Color(.secondarySystemGroupedBackground)
    static let inset = Color(.tertiarySystemGroupedBackground)
}

extension SwipeDirection {
    var color: Color {
        switch self {
        case .right: .green
        case .left: .red
        case .up: .orange
        }
    }
    var symbol: String {
        switch self {
        case .right: "heart.fill"
        case .left: "xmark"
        case .up: "arrow.up"
        }
    }
    var name: LocalizedStringKey {
        switch self {
        case .right: "Like"
        case .left: "Pass"
        case .up: "Snooze"
        }
    }
}

extension View {
    /// The main button of a screen: a full-width capsule.
    @ViewBuilder
    func primaryButton() -> some View {
        if #available(iOS 26, *) {
            buttonStyle(.glassProminent).buttonBorderShape(.capsule).controlSize(.large)
        } else {
            buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large)
        }
    }

    @ViewBuilder
    func secondaryButton() -> some View {
        if #available(iOS 26, *) {
            buttonStyle(.glass).buttonBorderShape(.capsule)
        } else {
            buttonStyle(.bordered).buttonBorderShape(.capsule)
        }
    }

    /// A bar that floats above the content, like the tab bar.
    @ViewBuilder
    func glassBar(cornerRadius: CGFloat) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            background(.regularMaterial, in: .rect(cornerRadius: cornerRadius, style: .continuous))
                .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
        }
    }

    /// System glass in an exact circle: `.buttonStyle(.glass)` adds its own padding around the label.
    @ViewBuilder
    func glassCircle(_ size: CGFloat) -> some View {
        let label = frame(width: size, height: size).contentShape(.circle)
        if #available(iOS 26, *) {
            label.glassEffect(.regular.interactive(), in: .circle)
        } else {
            label.background(Color(.tertiarySystemFill), in: .circle)
        }
    }
}

/// Text of a primary button, readable on the accent colour.
struct PrimaryLabel: View {
    let title: LocalizedStringKey
    var systemImage: String?

    var body: some View {
        HStack(spacing: 8) {
            if let systemImage { Image(systemName: systemImage) }
            Text(title)
        }
        .font(.headline)
        .foregroundStyle(Color.accentInk)
        .frame(maxWidth: .infinity, minHeight: 24)
    }
}

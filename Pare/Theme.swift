import SwiftUI

/// Design tokens from DESIGN.md: a photography-first look where the
/// interface recedes, one blue accent, no gradients, and a single soft
/// shadow reserved for photos.
enum Theme {
    // MARK: Colors

    /// The one accent color, used for every interactive element.
    static let primary = Color(light: 0x0066CC, dark: 0x2997FF)
    /// All text on the canvas.
    static let ink = Color(light: 0x1D1D1F, dark: 0xFFFFFF)
    /// Secondary text, disabled labels and fine print.
    static let inkMuted = Color(light: 0x7A7A7A, dark: 0xCCCCCC)
    /// Page background: parchment by day, true black at night so photos stand out.
    static let canvas = Color(light: 0xF5F5F7, dark: 0x000000)
    /// Surfaces sitting on the canvas, such as a photo that hasn't loaded yet.
    static let surface = Color(light: 0xFFFFFF, dark: 0x272729)
    /// Fill for round controls on the canvas.
    static let controlFill = Color(light: 0xD2D2D7, dark: 0x2A2A2C, lightOpacity: 0.64)
    /// Translucent chip over photos. It always uses dark ink, whatever the appearance.
    static let photoChip = Color(hex: 0xD2D2D7).opacity(0.64)
    static let photoChipInk = Color(hex: 0x1D1D1F)
    static let hairline = Color.black.opacity(0.08)

    /// Meaning colors, kept apart from the blue accent: red only for
    /// destructive actions, green only for keeping. They appear on icons
    /// and light tints, never as large fills or gradients.
    static let destructive = Color(.systemRed)
    static let positive = Color(.systemGreen)

    // MARK: Shape

    enum Radius {
        static let sm: CGFloat = 8
        static let lg: CGFloat = 18
    }

    // MARK: Spacing

    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 17
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
    }
}

// MARK: - Typography

/// The type scale from DESIGN.md, sized for a phone. Sizes scale with the
/// user's Dynamic Type setting.
enum TextStyle {
    case hero, display, tagline, body, bodyStrong, caption, captionStrong, finePrint

    var size: CGFloat {
        switch self {
        case .hero: 56
        case .display: 34
        case .tagline: 21
        case .body, .bodyStrong: 17
        case .caption, .captionStrong: 14
        case .finePrint: 12
        }
    }

    var weight: Font.Weight {
        switch self {
        case .hero, .display, .tagline, .bodyStrong, .captionStrong: .semibold
        default: .regular
        }
    }

    var tracking: CGFloat {
        switch self {
        case .hero, .display: -0.28
        case .tagline: 0.231
        case .body, .bodyStrong: -0.374
        case .caption, .captionStrong: -0.224
        case .finePrint: -0.12
        }
    }

    var lineHeight: CGFloat {
        switch self {
        case .hero, .display: 1.07
        case .tagline: 1.19
        case .body: 1.47
        case .bodyStrong: 1.24
        case .caption: 1.43
        case .captionStrong: 1.29
        case .finePrint: 1.3
        }
    }

    var relativeTo: Font.TextStyle {
        switch self {
        case .hero, .display: .largeTitle
        case .tagline: .title3
        case .body, .bodyStrong: .body
        case .caption, .captionStrong: .subheadline
        case .finePrint: .caption
        }
    }
}

private struct TextStyleModifier: ViewModifier {
    let style: TextStyle
    @ScaledMetric private var size: CGFloat

    init(_ style: TextStyle) {
        self.style = style
        _size = ScaledMetric(wrappedValue: style.size, relativeTo: style.relativeTo)
    }

    func body(content: Content) -> some View {
        content
            .font(.system(size: size, weight: style.weight))
            .tracking(style.tracking)
            .lineSpacing(size * (style.lineHeight - 1.2))
    }
}

extension View {
    func textStyle(_ style: TextStyle) -> some View {
        modifier(TextStyleModifier(style))
    }

    /// The system's only shadow, for photos resting on a surface.
    func photoShadow() -> some View {
        shadow(color: .black.opacity(0.22), radius: 15, x: 3, y: 5)
    }
}

// MARK: - Buttons

/// Round icon button in the iOS style: the glyph in a meaning color on a
/// light tint of the same color.
struct TintedCircleButtonStyle: ButtonStyle {
    let color: Color
    var size: CGFloat = 64
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        let tint = isEnabled ? color : Theme.inkMuted
        configuration.label
            .font(.system(size: size * 0.38, weight: .medium))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(Circle().fill(tint.opacity(colorScheme == .dark ? 0.24 : 0.14)))
            .contentShape(Circle())
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Capsule button. Primary is filled blue, secondary is a blue outline and
/// destructive is filled red.
struct PillButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, destructive }
    var kind: Kind = .primary
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.body)
            .lineLimit(1)
            .padding(.vertical, 11)
            .padding(.horizontal, 22)
            .frame(minHeight: 44)
            .foregroundStyle(foreground)
            .background(Capsule().fill(background))
            .overlay {
                if kind == .secondary {
                    Capsule().strokeBorder(isEnabled ? Theme.primary : Theme.inkMuted.opacity(0.4), lineWidth: 1)
                }
            }
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }

    private var foreground: Color {
        guard isEnabled else { return Theme.inkMuted }
        return kind == .secondary ? Theme.primary : .white
    }

    private var background: Color {
        guard isEnabled else { return kind == .secondary ? .clear : Theme.controlFill }
        switch kind {
        case .primary: return Theme.primary
        case .secondary: return .clear
        case .destructive: return Theme.destructive
        }
    }
}

/// 44pt round control with a translucent gray fill.
struct CircleButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .regular))
            .foregroundStyle(isEnabled ? Theme.ink : Theme.inkMuted)
            .frame(width: 44, height: 44)
            .background(Circle().fill(Theme.controlFill))
            .contentShape(Circle())
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - Color helpers

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    init(light: UInt32, dark: UInt32, lightOpacity: CGFloat = 1) {
        self.init(uiColor: UIColor { traits in
            let isDark = traits.userInterfaceStyle == .dark
            let hex = isDark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: isDark ? 1 : lightOpacity
            )
        })
    }
}

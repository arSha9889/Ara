import SwiftUI
import UIKit

extension Color {
    init(hex: String, opacity: Double = 1) {
        let value = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        let number = UInt64(value, radix: 16) ?? 0
        let red, green, blue: UInt64

        switch value.count {
        case 3:
            red = ((number >> 8) & 0xF) * 17
            green = ((number >> 4) & 0xF) * 17
            blue = (number & 0xF) * 17
        default:
            red = (number >> 16) & 0xFF
            green = (number >> 8) & 0xFF
            blue = number & 0xFF
        }

        self.init(
            .sRGB,
            red: Double(red) / 255,
            green: Double(green) / 255,
            blue: Double(blue) / 255,
            opacity: opacity
        )
    }
}

enum AppAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "Системная"
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        }
    }

    var symbol: String {
        switch self {
        case .system: return "circle.lefthalf.filled"
        case .light: return "sun.max.fill"
        case .dark: return "moon.stars.fill"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

/// Семантические значения полностью синхронизированы с Android `theme.ts`.
struct AppTheme {
    let canvas: Color
    let canvasMuted: Color
    let surface: Color
    let surfaceRaised: Color
    let surfacePressed: Color
    let input: Color
    let inputPressed: Color
    let chrome: Color
    let overlay: Color
    let borderSubtle: Color
    let borderInteractive: Color
    let borderStrong: Color
    let divider: Color
    let text: Color
    let textMuted: Color
    let textFaint: Color
    let accent: Color
    let accentPressed: Color
    let accentSubtle: Color
    let accentSelected: Color
    let accentDisabled: Color
    let onAccent: Color
    let success: Color
    let successSubtle: Color
    let danger: Color
    let dangerSubtle: Color
    let warning: Color
    let warningSubtle: Color
    let avatar: Color
    let avatarBorder: Color
    let shadow: Color
    let callPrimaryGlow: Color
    let callSecondaryGlow: Color

    init(colorScheme: ColorScheme) {
        if colorScheme == .dark {
            canvas = Color(hex: "#03140C")
            canvasMuted = Color(hex: "#061C11")
            surface = Color(hex: "#092218")
            surfaceRaised = Color(hex: "#0C2A1C")
            surfacePressed = Color(hex: "#123A26")
            input = Color(hex: "#071D13")
            inputPressed = Color(hex: "#0D2D1D")
            chrome = Color(hex: "#071F14", opacity: 0.88)
            overlay = Color.black.opacity(0.74)
            borderSubtle = Color(hex: "#185136")
            borderInteractive = Color(hex: "#297A50")
            borderStrong = Color(hex: "#4CC87A")
            divider = Color(hex: "#123F29")
            text = Color(hex: "#F2FFF5")
            textMuted = Color(hex: "#B0CFBA")
            textFaint = Color(hex: "#7EA58B")
            accent = Color(hex: "#00D66B")
            accentPressed = Color(hex: "#23E784")
            accentSubtle = Color(hex: "#00D66B", opacity: 0.16)
            accentSelected = Color(hex: "#00D66B", opacity: 0.25)
            accentDisabled = Color(hex: "#00D66B", opacity: 0.36)
            onAccent = Color(hex: "#002A16")
            success = Color(hex: "#57EE9C")
            successSubtle = Color(hex: "#57EE9C", opacity: 0.14)
            danger = Color(hex: "#FF9A95")
            dangerSubtle = Color(hex: "#FF9A95", opacity: 0.14)
            warning = Color(hex: "#FFD275")
            warningSubtle = Color(hex: "#FFD275", opacity: 0.15)
            avatar = Color(hex: "#123B28")
            avatarBorder = Color(hex: "#27794E")
            shadow = Color.black.opacity(0.52)
            callPrimaryGlow = Color(hex: "#00DE6B", opacity: 0.18)
            callSecondaryGlow = Color(hex: "#00813E", opacity: 0.14)
        } else {
            canvas = Color(hex: "#F2F9F4")
            canvasMuted = Color(hex: "#E2F0E6")
            surface = Color(hex: "#FFFFFF")
            surfaceRaised = Color(hex: "#F8FCF9")
            surfacePressed = Color(hex: "#E4F2E8")
            input = Color(hex: "#EEF8F0")
            inputPressed = Color(hex: "#E0F0E4")
            chrome = Color(hex: "#F8FCF9", opacity: 0.92)
            overlay = Color(hex: "#011E10", opacity: 0.58)
            borderSubtle = Color(hex: "#C9E4D0")
            borderInteractive = Color(hex: "#6CB884")
            borderStrong = Color(hex: "#398553")
            divider = Color(hex: "#D6E9DB")
            text = Color(hex: "#092315")
            textMuted = Color(hex: "#426653")
            textFaint = Color(hex: "#668674")
            accent = Color(hex: "#00B85C")
            accentPressed = Color(hex: "#009B4D")
            accentSubtle = Color(hex: "#D5F7E1")
            accentSelected = Color(hex: "#BCEFCF")
            accentDisabled = Color(hex: "#8ED1A8")
            onAccent = Color(hex: "#001E0E")
            success = Color(hex: "#087D3A")
            successSubtle = Color(hex: "#D9F5E2")
            danger = Color(hex: "#B73740")
            dangerSubtle = Color(hex: "#F8E2E0")
            warning = Color(hex: "#8A5A00")
            warningSubtle = Color(hex: "#FBECCB")
            avatar = Color(hex: "#DDF5E5")
            avatarBorder = Color(hex: "#9EDAB0")
            shadow = Color(hex: "#012D18", opacity: 0.14)
            callPrimaryGlow = Color(hex: "#00CA65", opacity: 0.17)
            callSecondaryGlow = Color(hex: "#007639", opacity: 0.11)
        }
    }
}

struct AvatarView: View {
    @Environment(\.colorScheme) private var colorScheme
    let symbol: String
    let name: String
    let size: CGFloat
    var isOnline = false

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme) }
    private var usesSymbol: Bool { symbol != "person.fill" }
    private var isBrandAvatar: Bool { symbol == "sparkles" || symbol == "bookmark.fill" }

    var body: some View {
        ZStack {
            Circle()
                .fill(isBrandAvatar ? theme.accent : theme.avatar)

            if usesSymbol {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.38, weight: .semibold))
                    .foregroundColor(isBrandAvatar ? theme.onAccent : theme.accent)
            } else {
                Text(String(name.prefix(1)).uppercased())
                    .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
                    .foregroundColor(theme.text)
            }
        }
        .frame(width: size, height: size)
        .overlay(Circle().stroke(theme.avatarBorder, lineWidth: 1))
        .overlay(alignment: .bottomTrailing) {
            if isOnline {
                Circle()
                    .fill(theme.accent)
                    .frame(width: max(10, size * 0.24), height: max(10, size * 0.24))
                    .overlay(Circle().stroke(theme.surface, lineWidth: 2))
                    .accessibilityHidden(true)
            }
        }
        .accessibilityHidden(true)
    }
}

enum LiquidGlassTabBar {
    static func apply() {
        if #available(iOS 26.0, *) {
            return
        }

        let appearance = UITabBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.backgroundEffect = UIBlurEffect(style: .systemChromeMaterial)
        appearance.backgroundColor = .clear
        appearance.shadowColor = .clear

        let normalItem = appearance.stackedLayoutAppearance.normal
        normalItem.iconColor = .secondaryLabel
        normalItem.titleTextAttributes = [.foregroundColor: UIColor.secondaryLabel]

        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }
}

struct AraCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .liquidGlass(cornerRadius: 22, elevated: true)
    }
}

extension View {
    func araCard(cornerRadius: CGFloat = 22) -> some View {
        liquidGlass(cornerRadius: cornerRadius)
    }

    func liquidGlass(cornerRadius: CGFloat = 22, elevated: Bool = false) -> some View {
        modifier(LiquidGlassModifier(cornerRadius: cornerRadius, elevated: elevated))
    }
}

private struct LiquidGlassModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme
    let cornerRadius: CGFloat
    let elevated: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        let theme = AppTheme(colorScheme: colorScheme)
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        if #available(iOS 26.0, *), !reduceTransparency {
            content
                .glassEffect(
                    .regular.tint(theme.accent.opacity(colorScheme == .dark ? 0.16 : 0.10)),
                    in: shape
                )
                .shadow(
                    color: theme.shadow.opacity(elevated ? 0.24 : 0),
                    radius: elevated ? 18 : 0,
                    x: 0,
                    y: elevated ? 6 : 0
                )
        } else {
            content
                .background {
                    if reduceTransparency {
                        shape.fill(theme.surfaceRaised)
                    } else {
                        ZStack {
                            shape.fill(.ultraThinMaterial)
                            shape.fill(theme.surface.opacity(colorScheme == .dark ? 0.44 : 0.68))
                            shape.fill(theme.accent.opacity(colorScheme == .dark ? 0.065 : 0.028))
                            shape.fill(
                                LinearGradient(
                                    colors: [Color.white.opacity(colorScheme == .dark ? 0.055 : 0.34), Color.clear],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        }
                    }
                }
                .clipShape(shape)
                .overlay {
                    if reduceTransparency {
                        shape.stroke(theme.borderSubtle, lineWidth: 1)
                    } else {
                        shape.stroke(
                            LinearGradient(
                                colors: [Color.white.opacity(colorScheme == .dark ? 0.22 : 0.82), theme.borderInteractive.opacity(0.72)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                    }
                }
                .shadow(
                    color: theme.shadow.opacity(elevated ? 0.3 : 0),
                    radius: elevated ? 18 : 0,
                    x: 0,
                    y: elevated ? 6 : 0
                )
        }
    }
}

struct FilledActionButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        let theme = AppTheme(colorScheme: colorScheme)
        configuration.label
            .font(.headline)
            .foregroundColor(theme.onAccent)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(configuration.isPressed ? theme.accentPressed : theme.accent)
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct OutlinedActionButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        let theme = AppTheme(colorScheme: colorScheme)
        configuration.label
            .font(.headline)
            .foregroundColor(theme.accent)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(configuration.isPressed ? theme.accentSelected : theme.accentSubtle)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(theme.borderInteractive, lineWidth: 1)
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct EmptyStateView: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    let message: String
    let symbol: String

    var body: some View {
        let theme = AppTheme(colorScheme: colorScheme)
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 34, weight: .medium))
                .foregroundColor(theme.accent)
                .accessibilityHidden(true)
            Text(title)
                .font(.headline)
                .foregroundColor(theme.text)
            Text(message)
                .font(.subheadline)
                .foregroundColor(theme.textMuted)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.canvas)
        .accessibilityElement(children: .combine)
    }
}

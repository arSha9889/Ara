import SwiftUI
import UIKit

private struct AppPaletteKey: EnvironmentKey {
    static let defaultValue = AppPalette.stored()
}

extension EnvironmentValues {
    var appPalette: AppPalette {
        get { self[AppPaletteKey.self] }
        set { self[AppPaletteKey.self] = newValue }
    }
}

struct AraChatBrandMark: View {
    let size: CGFloat

    var body: some View {
        Image("AraChatBrand")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityLabel("AraChat")
    }
}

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

enum AppPalette: String, CaseIterable, Identifiable {
    case navy
    case green
    case red
    case yellow

    static let storageKey = "arachat.color.palette"
    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .navy: return "Dark blue"
        case .green: return "Green"
        case .red: return "Red"
        case .yellow: return "Yellow"
        }
    }

    var symbol: String {
        switch self {
        case .navy: return "drop.fill"
        case .green: return "leaf.fill"
        case .red: return "flame.fill"
        case .yellow: return "sun.max.fill"
        }
    }

    var darkAccent: Color {
        switch self {
        case .navy: return Color(hex: "#5CA8FF")
        case .green: return Color(hex: "#00D66B")
        case .red: return Color(hex: "#FF7777")
        case .yellow: return Color(hex: "#FFD166")
        }
    }

    var lightAccent: Color {
        switch self {
        case .navy: return Color(hex: "#1769B0")
        case .green: return Color(hex: "#00B85C")
        case .red: return Color(hex: "#C62828")
        case .yellow: return Color(hex: "#9A6500")
        }
    }

    var darkOnAccent: Color {
        switch self {
        case .navy: return Color(hex: "#04101E")
        case .green: return Color(hex: "#002A16")
        case .red: return Color(hex: "#250607")
        case .yellow: return Color(hex: "#241A00")
        }
    }

    var lightOnAccent: Color {
        switch self {
        case .navy: return .white
        case .green: return Color(hex: "#001E0E")
        case .red: return .white
        case .yellow: return Color(hex: "#211500")
        }
    }

    var darkCanvas: Color {
        switch self {
        case .navy: return Color(hex: "#071426")
        case .green: return Color(hex: "#03140C")
        case .red: return Color(hex: "#1D0A0D")
        case .yellow: return Color(hex: "#191505")
        }
    }

    var darkSurface: Color {
        switch self {
        case .navy: return Color(hex: "#0D223B")
        case .green: return Color(hex: "#092218")
        case .red: return Color(hex: "#2A1117")
        case .yellow: return Color(hex: "#2A230D")
        }
    }

    var darkSurfaceRaised: Color {
        switch self {
        case .navy: return Color(hex: "#112E4B")
        case .green: return Color(hex: "#0C2A1C")
        case .red: return Color(hex: "#35161D")
        case .yellow: return Color(hex: "#352C12")
        }
    }

    var darkSurfacePressed: Color {
        switch self {
        case .navy: return Color(hex: "#173B5E")
        case .green: return Color(hex: "#123A26")
        case .red: return Color(hex: "#4A1D27")
        case .yellow: return Color(hex: "#493B17")
        }
    }

    var darkInput: Color {
        switch self {
        case .navy: return Color(hex: "#0A1D33")
        case .green: return Color(hex: "#071D13")
        case .red: return Color(hex: "#211017")
        case .yellow: return Color(hex: "#211C0B")
        }
    }

    var darkInputPressed: Color {
        switch self {
        case .navy: return Color(hex: "#102A47")
        case .green: return Color(hex: "#0D2D1D")
        case .red: return Color(hex: "#351923")
        case .yellow: return Color(hex: "#352C12")
        }
    }

    var darkChrome: Color {
        darkSurfaceRaised.opacity(0.88)
    }

    var darkBorderSubtle: Color {
        switch self {
        case .navy: return Color(hex: "#1E476E")
        case .green: return Color(hex: "#185136")
        case .red: return Color(hex: "#5A2632")
        case .yellow: return Color(hex: "#5A4B1B")
        }
    }

    var darkBorderInteractive: Color {
        switch self {
        case .navy: return Color(hex: "#3677B2")
        case .green: return Color(hex: "#297A50")
        case .red: return Color(hex: "#A54B5D")
        case .yellow: return Color(hex: "#A18A35")
        }
    }

    var darkBorderStrong: Color {
        switch self {
        case .navy: return Color(hex: "#70B8F5")
        case .green: return Color(hex: "#4CC87A")
        case .red: return Color(hex: "#E78391")
        case .yellow: return Color(hex: "#E6C65D")
        }
    }

    var darkDivider: Color { darkBorderSubtle.opacity(0.72) }

    var darkAvatar: Color {
        switch self {
        case .navy: return Color(hex: "#173A5D")
        case .green: return Color(hex: "#123B28")
        case .red: return Color(hex: "#4A1C27")
        case .yellow: return Color(hex: "#4A3C16")
        }
    }

    var darkAvatarBorder: Color { darkBorderInteractive }

    var lightSurface: Color {
        switch self {
        case .navy, .green, .red: return Color.white
        case .yellow: return Color(hex: "#FFFEF8")
        }
    }

    var lightSurfaceRaised: Color {
        switch self {
        case .navy: return Color(hex: "#F8FBFF")
        case .green: return Color(hex: "#F8FCF9")
        case .red: return Color(hex: "#FFF9F9")
        case .yellow: return Color(hex: "#FFFDF3")
        }
    }

    var lightSurfacePressed: Color {
        switch self {
        case .navy: return Color(hex: "#E8F2FC")
        case .green: return Color(hex: "#E4F2E8")
        case .red: return Color(hex: "#FBE9EA")
        case .yellow: return Color(hex: "#FFF3C9")
        }
    }

    var lightInput: Color {
        switch self {
        case .navy: return Color(hex: "#EEF5FC")
        case .green: return Color(hex: "#EEF8F0")
        case .red: return Color(hex: "#FFF0F0")
        case .yellow: return Color(hex: "#FFF8D9")
        }
    }

    var lightInputPressed: Color {
        switch self {
        case .navy: return Color(hex: "#E1EDF9")
        case .green: return Color(hex: "#E0F0E4")
        case .red: return Color(hex: "#F9DFE0")
        case .yellow: return Color(hex: "#FFEFBC")
        }
    }

    var lightChrome: Color { lightSurfaceRaised.opacity(0.92) }

    var lightBorderSubtle: Color {
        switch self {
        case .navy: return Color(hex: "#C7D9EB")
        case .green: return Color(hex: "#C9E4D0")
        case .red: return Color(hex: "#F0C9CC")
        case .yellow: return Color(hex: "#EAD99B")
        }
    }

    var lightBorderInteractive: Color {
        switch self {
        case .navy: return Color(hex: "#70A4D2")
        case .green: return Color(hex: "#6CB884")
        case .red: return Color(hex: "#D56A70")
        case .yellow: return Color(hex: "#C6A735")
        }
    }

    var lightBorderStrong: Color {
        switch self {
        case .navy: return Color(hex: "#3978AF")
        case .green: return Color(hex: "#398553")
        case .red: return Color(hex: "#B83C45")
        case .yellow: return Color(hex: "#9A7600")
        }
    }

    var lightDivider: Color { lightBorderSubtle.opacity(0.86) }

    var lightAvatar: Color {
        switch self {
        case .navy: return Color(hex: "#E0EFFC")
        case .green: return Color(hex: "#DDF5E5")
        case .red: return Color(hex: "#FBE1E2")
        case .yellow: return Color(hex: "#FFF1BD")
        }
    }

    var lightAvatarBorder: Color { lightBorderInteractive }

    var darkTextMuted: Color {
        switch self {
        case .navy: return Color(hex: "#B7C9DC")
        case .green: return Color(hex: "#B0CFBA")
        case .red: return Color(hex: "#D9B9C0")
        case .yellow: return Color(hex: "#D8C99A")
        }
    }

    var darkTextFaint: Color {
        switch self {
        case .navy: return Color(hex: "#829DB8")
        case .green: return Color(hex: "#7EA58B")
        case .red: return Color(hex: "#A97B84")
        case .yellow: return Color(hex: "#A99A68")
        }
    }

    var lightTextMuted: Color {
        switch self {
        case .navy: return Color(hex: "#536B83")
        case .green: return Color(hex: "#426653")
        case .red: return Color(hex: "#76565C")
        case .yellow: return Color(hex: "#766B43")
        }
    }

    var lightTextFaint: Color {
        switch self {
        case .navy: return Color(hex: "#71869B")
        case .green: return Color(hex: "#668674")
        case .red: return Color(hex: "#9A7C81")
        case .yellow: return Color(hex: "#9A8E64")
        }
    }

    var lightCanvas: Color {
        switch self {
        case .navy: return Color(hex: "#F3F7FC")
        case .green: return Color(hex: "#F2F9F4")
        case .red: return Color(hex: "#FFF7F7")
        case .yellow: return Color(hex: "#FFFDF2")
        }
    }
}

extension AppPalette {
    static func stored(in defaults: UserDefaults = .standard) -> AppPalette {
        guard let rawValue = defaults.string(forKey: storageKey), let palette = AppPalette(rawValue: rawValue) else {
            return .green
        }
        return palette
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

    init(colorScheme: ColorScheme, palette: AppPalette = AppPalette.stored()) {
        if colorScheme == .dark {
            canvas = palette.darkCanvas
            canvasMuted = palette.darkSurface
            surface = palette.darkSurface
            surfaceRaised = palette.darkSurfaceRaised
            surfacePressed = palette.darkSurfacePressed
            input = palette.darkInput
            inputPressed = palette.darkInputPressed
            chrome = palette.darkChrome
            overlay = Color.black.opacity(0.74)
            borderSubtle = palette.darkBorderSubtle
            borderInteractive = palette.darkBorderInteractive
            borderStrong = palette.darkBorderStrong
            divider = palette.darkDivider
            text = Color(hex: "#F2FFF5")
            textMuted = palette.darkTextMuted
            textFaint = palette.darkTextFaint
            accent = palette.darkAccent
            accentPressed = palette.darkAccent.opacity(0.84)
            accentSubtle = palette.darkAccent.opacity(0.16)
            accentSelected = palette.darkAccent.opacity(0.25)
            accentDisabled = palette.darkAccent.opacity(0.36)
            onAccent = palette.darkOnAccent
            success = Color(hex: "#57EE9C")
            successSubtle = Color(hex: "#57EE9C", opacity: 0.14)
            danger = Color(hex: "#FF9A95")
            dangerSubtle = Color(hex: "#FF9A95", opacity: 0.14)
            warning = Color(hex: "#FFD275")
            warningSubtle = Color(hex: "#FFD275", opacity: 0.15)
            avatar = palette.darkAvatar
            avatarBorder = palette.darkAvatarBorder
            shadow = Color.black.opacity(0.52)
            callPrimaryGlow = palette.darkAccent.opacity(0.18)
            callSecondaryGlow = palette.darkAccent.opacity(0.14)
        } else {
            canvas = palette.lightCanvas
            canvasMuted = palette.lightSurfacePressed
            surface = palette.lightSurface
            surfaceRaised = palette.lightSurfaceRaised
            surfacePressed = palette.lightSurfacePressed
            input = palette.lightInput
            inputPressed = palette.lightInputPressed
            chrome = palette.lightChrome
            overlay = Color(hex: "#011E10", opacity: 0.58)
            borderSubtle = palette.lightBorderSubtle
            borderInteractive = palette.lightBorderInteractive
            borderStrong = palette.lightBorderStrong
            divider = palette.lightDivider
            text = Color(hex: "#092315")
            textMuted = palette.lightTextMuted
            textFaint = palette.lightTextFaint
            accent = palette.lightAccent
            accentPressed = palette.lightAccent.opacity(0.84)
            accentSubtle = palette.lightAccent.opacity(0.12)
            accentSelected = palette.lightAccent.opacity(0.20)
            accentDisabled = palette.lightAccent.opacity(0.38)
            onAccent = palette.lightOnAccent
            success = Color(hex: "#087D3A")
            successSubtle = Color(hex: "#D9F5E2")
            danger = Color(hex: "#B73740")
            dangerSubtle = Color(hex: "#F8E2E0")
            warning = Color(hex: "#8A5A00")
            warningSubtle = Color(hex: "#FBECCB")
            avatar = palette.lightAvatar
            avatarBorder = palette.lightAvatarBorder
            shadow = Color(hex: "#012D18", opacity: 0.14)
            callPrimaryGlow = palette.lightAccent.opacity(0.17)
            callSecondaryGlow = palette.lightAccent.opacity(0.11)
        }
    }
}

struct AvatarView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette
    let symbol: String
    let name: String
    let size: CGFloat
    var isOnline = false

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }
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

struct ProfileAvatarView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appPalette) private var palette

    let avatarType: String?
    let avatarReference: String?
    let name: String
    let size: CGFloat

    private var theme: AppTheme { AppTheme(colorScheme: colorScheme, palette: palette) }

    var body: some View {
        Group {
            if avatarType == "uploaded", let url = uploadedURL {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case let .success(image):
                        image
                            .resizable()
                            .scaledToFill()
                    default:
                        fallback
                    }
                }
            } else if avatarType == "built_in", let emoji = builtInEmoji {
                ZStack {
                    Circle().fill(theme.avatar)
                    Text(emoji)
                        .font(.system(size: size * 0.50))
                        .minimumScaleFactor(0.7)
                }
            } else {
                fallback
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(theme.avatarBorder, lineWidth: 1))
        .accessibilityHidden(true)
    }

    private var fallback: some View {
        ZStack {
            Circle().fill(theme.avatar)
            Text(String(name.prefix(1)).uppercased())
                .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
                .foregroundColor(theme.text)
        }
    }

    private var builtInEmoji: String? {
        guard let avatarReference else { return nil }
        return Self.builtInEmojis[avatarReference]
    }

    private var uploadedURL: URL? {
        guard let reference = avatarReference?.trimmingCharacters(in: .whitespacesAndNewlines),
              !reference.isEmpty else { return nil }

        if let url = URL(string: reference),
           let scheme = url.scheme?.lowercased(),
           ["http", "https"].contains(scheme) {
            return url
        }

        guard reference.hasPrefix("/storage/") || reference.hasPrefix("/api/media/avatars/") else {
            return nil
        }
        return URL(string: reference, relativeTo: AppAPIConfiguration.baseURL)?.absoluteURL
    }

    private static let builtInEmojis: [String: String] = [
        "animal-01": "🦊", "animal-02": "🐼", "animal-03": "🐯", "animal-04": "🦁",
        "animal-05": "🐨", "animal-06": "🐸", "animal-07": "🐵", "animal-08": "🐧",
        "animal-09": "🦉", "animal-10": "🐺", "animal-11": "🐰", "animal-12": "🦄",
        "animal-13": "🐙", "animal-14": "🐢", "animal-15": "🦋", "animal-16": "🐝",
        "animal-17": "🦕", "animal-18": "🐬", "animal-19": "🦭", "animal-20": "🐿️",
    ]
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
    @Environment(\.appPalette) private var palette
    let cornerRadius: CGFloat
    let elevated: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        let theme = AppTheme(colorScheme: colorScheme, palette: palette)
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
    @Environment(\.appPalette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        let theme = AppTheme(colorScheme: colorScheme, palette: palette)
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
    @Environment(\.appPalette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        let theme = AppTheme(colorScheme: colorScheme, palette: palette)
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
    @Environment(\.appPalette) private var palette
    let title: String
    let message: String
    let symbol: String

    var body: some View {
        let theme = AppTheme(colorScheme: colorScheme, palette: palette)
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

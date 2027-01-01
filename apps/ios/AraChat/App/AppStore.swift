import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case ru, en, kk

    static let storageKey = "arachat.language"
    var id: String { rawValue }
    var flag: String {
        switch self { case .ru: return "🇷🇺"; case .en: return "🇬🇧"; case .kk: return "🇰🇿" }
    }
    var title: String {
        switch self { case .ru: return "Русский"; case .en: return "English"; case .kk: return "Қазақша" }
    }
    var locale: Locale { Locale(identifier: rawValue) }

    static func stored(in defaults: UserDefaults = .standard) -> AppLanguage {
        guard let value = defaults.string(forKey: storageKey), let language = AppLanguage(rawValue: value) else { return .ru }
        return language
    }
}

/// Explicit lookup for interpolated/dynamic UI strings. Static SwiftUI text should use
/// `Text("Key")`, `Label("Key", systemImage:)`, or `LocalizedStringKey` so the
/// `\.locale` environment can update the view immediately after a language change.
enum AppLocalization {
    static func string(_ key: String, language: AppLanguage, comment: String = "") -> String {
        guard let path = Bundle.main.path(forResource: language.rawValue, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return key
        }
        return bundle.localizedString(forKey: key, value: key, table: nil)
    }

    static func formatted(_ key: String, language: AppLanguage, _ arguments: CVarArg...) -> String {
        let format = string(key, language: language)
        return String(format: format, locale: language.locale, arguments: arguments)
    }
}

final class AppStore: ObservableObject {
    @Published var selectedTab: AppTab = .home
    @Published var appearance: AppAppearance
    @Published private(set) var language: AppLanguage
    @Published private(set) var palette: AppPalette
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let savedAppearance = defaults.string(forKey: "arachat.appearance.mode")
        appearance = AppAppearance(rawValue: savedAppearance ?? "") ?? .dark
        language = AppLanguage.stored(in: defaults)
        let savedPalette = defaults.string(forKey: AppPalette.storageKey)
        palette = AppPalette(rawValue: savedPalette ?? "") ?? .green
    }

    func selectAppearance(_ appearance: AppAppearance) {
        self.appearance = appearance
        defaults.set(appearance.rawValue, forKey: "arachat.appearance.mode")
    }

    func selectLanguage(_ language: AppLanguage) {
        guard self.language != language else { return }
        self.language = language
        defaults.set(language.rawValue, forKey: AppLanguage.storageKey)
    }

    func selectPalette(_ palette: AppPalette) {
        guard self.palette != palette else { return }
        self.palette = palette
        defaults.set(palette.rawValue, forKey: AppPalette.storageKey)
    }

    func localized(_ key: String, comment: String = "") -> String {
        AppLocalization.string(key, language: language, comment: comment)
    }
}

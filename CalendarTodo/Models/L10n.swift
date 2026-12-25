import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case zh
    case en

    var id: String { rawValue }

    var isEnglish: Bool {
        switch self {
        case .en: return true
        case .zh: return false
        case .system:
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? "zh"
            return !preferred.hasPrefix("zh")
        }
    }

    var displayLabel: String {
        switch self {
        case .system: return "系统 / System"
        case .zh: return "简体中文"
        case .en: return "English"
        }
    }

    var locale: Locale {
        isEnglish ? Locale(identifier: "en_US") : Locale(identifier: "zh_CN")
    }
}

enum L10n {
    static func t(_ zh: String, _ en: String, language: AppLanguage) -> String {
        language.isEnglish ? en : zh
    }

    static func tabTitle(_ tab: AppTab, language: AppLanguage) -> String {
        switch tab {
        case .today: return t("今天", "Today", language: language)
        case .upcoming: return t("接下来", "Upcoming", language: language)
        case .todos: return t("待办", "Todos", language: language)
        }
    }

    static func greeting(hour: Int, language: AppLanguage) -> String {
        if language.isEnglish {
            if hour < 6 { return "Late Night" }
            if hour < 12 { return "Good Morning" }
            if hour < 18 { return "Good Afternoon" }
            return "Good Evening"
        } else {
            if hour < 6 { return "夜深了" }
            if hour < 12 { return "早上好" }
            if hour < 14 { return "中午好" }
            if hour < 18 { return "下午好" }
            return "晚上好"
        }
    }
}

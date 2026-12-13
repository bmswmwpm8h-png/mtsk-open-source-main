import Foundation

struct ReaderBookAppearanceScope: Equatable {
    let bookID: String
    let systemIsDark: Bool

    static func onlineBookID(_ bookID: String) -> String { "online-book::" + bookID }
}

struct ReaderBookAppearanceProfile: Codable, Equatable {
    enum Mode: String, Codable, CaseIterable {
        case system, day, night

        var title: String {
            switch self {
            case .system: return String(localized: "跟随系统")
            case .day: return String(localized: "固定白天")
            case .night: return String(localized: "固定夜间")
            }
        }

        func isDark(systemIsDark: Bool) -> Bool {
            switch self {
            case .system: return systemIsDark
            case .day: return false
            case .night: return true
            }
        }
    }

    struct Variant: Codable, Equatable {
        var themeIndex: Int
        var layout: ReaderLayoutPreferences
    }

    var enabled: Bool
    var mode: Mode
    var day: Variant
    var night: Variant

    subscript(isDark: Bool) -> Variant {
        get { isDark ? night : day }
        set {
            if isDark { night = newValue }
            else { day = newValue }
        }
    }
}

struct ReaderBookAppearanceDraft: Identifiable {
    let bookID: String
    let systemIsDark: Bool
    let profileAtOpen: ReaderBookAppearanceProfile?
    var profile: ReaderBookAppearanceProfile
    var id: String { bookID }
}

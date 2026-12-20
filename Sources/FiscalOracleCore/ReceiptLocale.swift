import Foundation

public enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case russian
    case english
    case ukrainian

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .russian: "Русский"
        case .english: "English"
        case .ukrainian: "Українська"
        }
    }

    public var localeIdentifier: String {
        switch self {
        case .russian: "ru_RU"
        case .english: "en_US"
        case .ukrainian: "uk_UA"
        }
    }

    /// Follow the user's ordered preferences, falling back to English when unsupported.
    public static func systemLanguage(preferredLanguages: [String] = Locale.preferredLanguages) -> AppLanguage {
        for identifier in preferredLanguages {
            let code = identifier.replacingOccurrences(of: "_", with: "-")
                .split(separator: "-").first?.lowercased()
            switch code {
            case "uk": return .ukrainian
            case "en": return .english
            case "ru": return .russian
            default: continue
            }
        }
        return .english
    }

    public func text(russian: String, english: String, ukrainian: String) -> String {
        switch self {
        case .russian: russian
        case .english: english
        case .ukrainian: ukrainian
        }
    }
}

public enum ReceiptDates {
    public static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
    }

    public static func receiptDate(_ date: Date, language: AppLanguage = .russian) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: language.localeIdentifier)
        formatter.dateFormat = language == .english ? "MM/dd/yyyy h:mm a" : "dd.MM.yyyy HH:mm"
        return formatter.string(from: date)
    }
}

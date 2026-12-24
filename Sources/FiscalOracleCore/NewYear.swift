import Foundation

struct NewYearContent: Decodable, Equatable {
    let items: [String]
    let wishes: [String]

    static func fallback(_ language: AppLanguage) -> Self {
        Self(items: [
            language.text(russian: "Мандарин удачи", english: "Lucky tangerine", ukrainian: "Мандарин удачі"),
            language.text(russian: "Минута до чуда", english: "A minute to magic", ukrainian: "Хвилина до дива"),
            language.text(russian: "Имбирный пряник", english: "Gingerbread", ukrainian: "Імбирний пряник"),
            language.text(russian: "Утро без спешки", english: "A slow morning", ukrainian: "Ранок без поспіху")
        ], wishes: [
            language.text(russian: "Твоё желание принято без очереди.", english: "Your wish skipped the queue.", ukrainian: "Твоє бажання прийнято без черги."),
            language.text(russian: "Новый год приготовил тебе тёплую встречу.", english: "A warm reunion awaits you in the new year.", ukrainian: "У новому році на тебе чекає тепла зустріч.")
        ])
    }
}

extension AppLanguage {
    public var wishReceiptTitle: String {
        text(russian: "Чек желаний", english: "Wish receipt", ukrainian: "Чек бажань")
    }
}

extension ReceiptDocument {
    // Both archive formats preserve the printed shop and store stamp.
    public var isWishReceipt: Bool {
        storeImprint?.store == .newYear && !isDaily && kind == .regular &&
            !isRegisterAnswer && shop == receiptLanguage.wishReceiptTitle
    }
}

enum NewYearSeason {
    /// Identify the whole December–January season by the year of New Year's Day.
    static func id(at date: Date = Date(), calendar: Calendar = .current) -> Int? {
        var local = Calendar(identifier: .gregorian)
        local.timeZone = calendar.timeZone
        let parts = local.dateComponents([.year, .month, .day], from: date)
        guard let year = parts.year, let day = parts.day else { return nil }
        if parts.month == 12 { return year + 1 }
        if parts.month == 1 && day <= 14 { return year }
        return nil
    }

    // The 9,000 possible receipt numbers split evenly into quarters. Reusing the number
    // lets us decorate the paper without changing the forecast or the next random draw.
    static func itemCount(store: FateStore, at date: Date, number: Int) -> Int {
        let inSeason = id(at: date) != nil
        if store == .newYear { return inSeason && number.isMultiple(of: 2) ? 2 : 1 }
        return inSeason && !number.isMultiple(of: 4) ? 1 : 0
    }
}

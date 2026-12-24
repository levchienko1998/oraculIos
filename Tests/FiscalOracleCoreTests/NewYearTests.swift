import XCTest
@testable import FiscalOracleCore

final class NewYearTests: XCTestCase {
    func testSeasonUsesLocalMidnightAndDismissalExpiresNextDecember() throws {
        var calendar = Calendar(identifier: .buddhist)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 2 * 3600))
        let formatter = ISO8601DateFormatter()
        let start = try XCTUnwrap(formatter.date(from: "2026-11-30T22:00:00Z"))
        let newYear = try XCTUnwrap(formatter.date(from: "2026-12-31T22:00:00Z"))
        let end = try XCTUnwrap(formatter.date(from: "2027-01-14T22:00:00Z"))
        let next = try XCTUnwrap(formatter.date(from: "2027-11-30T22:00:00Z"))
        XCTAssertNil(NewYearSeason.id(at: start.addingTimeInterval(-1), calendar: calendar))
        for date in [start, newYear.addingTimeInterval(-1), newYear, end.addingTimeInterval(-1)] {
            XCTAssertEqual(NewYearSeason.id(at: date, calendar: calendar), 2027)
        }
        XCTAssertNil(NewYearSeason.id(at: end, calendar: calendar))

        var settings = TerminalSettings()
        XCTAssertTrue(settings.usesSeasonalStore)
        XCTAssertEqual(settings.store(at: start.addingTimeInterval(-1), calendar: calendar), .classic)
        XCTAssertEqual(settings.store(at: start, calendar: calendar), .newYear)
        XCTAssertEqual(settings.store(at: end.addingTimeInterval(-1), calendar: calendar), .newYear)
        XCTAssertEqual(settings.store(at: end, calendar: calendar), .classic)
        settings.dismissedNewYearSeason = 2027
        settings = try JSONDecoder().decode(TerminalSettings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual(settings.store(at: newYear, calendar: calendar), .classic)
        XCTAssertEqual(settings.store(at: next, calendar: calendar), .newYear)
        for store in FateStore.allCases {
            settings.fateStore = store
            settings = try JSONDecoder().decode(TerminalSettings.self, from: JSONEncoder().encode(settings))
            XCTAssertFalse(settings.usesSeasonalStore)
            XCTAssertEqual(settings.store(at: end, calendar: calendar), store)
            XCTAssertEqual(settings.store(at: next, calendar: calendar), store)
        }
        settings.useSeasonalStore()
        XCTAssertTrue(settings.usesSeasonalStore)
        XCTAssertEqual(settings.store(at: newYear, calendar: calendar), .newYear)
        XCTAssertEqual(settings.store(at: end, calendar: calendar), .classic)
    }

    func testEachCatalogFitsThePaperAndCyclesThroughAllWishesWithoutRepeating() throws {
        for language in AppLanguage.allCases {
            let generator = ReceiptGenerator(content: try .load(language: language), language: language)
            let catalog = try XCTUnwrap(generator.content.newYear)
            XCTAssertEqual(catalog.items.count, 24)
            XCTAssertEqual(Set(catalog.items).count, 24)
            XCTAssertTrue(catalog.items.allSatisfy { (1...25).contains($0.count) })
            XCTAssertEqual(catalog.wishes.count, 16)
            XCTAssertEqual(Set(catalog.wishes).count, 16)
            var profile = OracleProfile()
            var random = SeededOracleRandom(seed: 42)
            for _ in 0..<2 {
                var predictions = Set<String>()
                for _ in catalog.wishes {
                    let wish = generator.generateWishReceipt(profile: &profile, random: &random)
                    XCTAssertTrue(wish.isWishReceipt)
                    XCTAssertEqual(wish.shop, language.wishReceiptTitle)
                    XCTAssertEqual(wish.receiptLanguage, language)
                    XCTAssertEqual(wish.storeImprint?.store, .newYear)
                    XCTAssertEqual(wish.items.count, 4)
                    let names = Set(wish.items.map(\.canonicalName))
                    XCTAssertEqual(names.count, 4)
                    XCTAssertTrue(names.isSubset(of: catalog.items))
                    XCTAssertTrue(predictions.insert(wish.prediction).inserted)
                }
                XCTAssertEqual(predictions, Set(catalog.wishes))
            }
        }
    }

    func testWishIsABonusWithoutOffersAndLeavesDailyWidgetAndPreferencesAlone() throws {
        let generator = ReceiptGenerator(content: try .load(language: .ukrainian), language: .ukrainian)
        var profile = OracleProfile()
        profile.settings.fateStore = .bureau
        profile.settings.receiptTheme = .office
        var random = SeededOracleRandom(seed: 1002)
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let daily = generator.generate(daily: true, profile: &profile, now: now, random: &random)
        profile.addToHistory(daily)
        profile.lastDailyKey = ReceiptDates.dayKey(now)
        profile.lastDailyReceiptID = daily.id
        let before = profile
        let wish = generator.generateWishReceipt(profile: &profile, now: now, random: &random)
        profile.addToHistory(wish)
        XCTAssertTrue(wish.isWishReceipt)
        XCTAssertTrue(generator.makeOffers(for: wish, profile: profile, random: &random).isEmpty)
        XCTAssertEqual(profile.settings, before.settings)
        XCTAssertEqual(profile.widgetSnapshot(at: now), before.widgetSnapshot(at: now))
        XCTAssertEqual(profile.lastDailyReceiptID, daily.id)
        XCTAssertEqual(profile.lastDailyKey, before.lastDailyKey)
        XCTAssertEqual(profile.extraReceiptCount, 1)
        XCTAssertEqual(profile.dailyReceiptCount, before.dailyReceiptCount)
        XCTAssertEqual(profile.rareReceiptCount, before.rareReceiptCount)
        XCTAssertEqual(profile.anomalies, before.anomalies)
        XCTAssertEqual(profile.generatedToneCounts, before.generatedToneCounts)
        generator.recordShare(of: wish, profile: &profile)
        XCTAssertEqual(profile.shareCount, 1)
        XCTAssertEqual(profile.sharedToneCounts, before.sharedToneCounts)
        XCTAssertEqual(profile.themeScores, before.themeScores)
    }

    func testMissingOrIncompleteCatalogUsesLocalizedFallback() {
        for language in AppLanguage.allCases {
            var content = ReceiptContent.fallback(for: language)
            let fallback = NewYearContent.fallback(language)
            for catalog in [nil, NewYearContent(items: ["x", "x", "x", "x"], wishes: ["y", "y"])] {
                content.newYear = catalog
                let generator = ReceiptGenerator(content: content, language: language)
                var profile = OracleProfile()
                var random = SeededOracleRandom(seed: 7)
                let wish = generator.generateWishReceipt(profile: &profile, random: &random)
                XCTAssertEqual(Set(wish.items.map(\.canonicalName)), Set(fallback.items))
                XCTAssertTrue(fallback.wishes.contains(wish.prediction))
            }
        }
    }
}

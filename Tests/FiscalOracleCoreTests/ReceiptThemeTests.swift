import XCTest
@testable import FiscalOracleCore

final class ReceiptThemeTests: XCTestCase {
    private let themes: [ReceiptTheme] = [.gaming, .office, .school, .student]
    private let date = Date(timeIntervalSince1970: 1_700_000_000)

    private struct EdgeRandom: OracleRandomSource {
        let first: Bool
        mutating func nextInt(upperBound: Int) -> Int { first ? 0 : max(0, upperBound - 1) }
    }

    func testLegacySettingsKeepAutomaticGenerationAndCanSaveNewChoices() throws {
        let legacy = Data(#"{"vibrationEnabled":false,"showOffers":true,"reduceMotion":true,"printSpeed":"slow","language":"english"}"#.utf8)
        var settings = try JSONDecoder().decode(TerminalSettings.self, from: legacy)
        XCTAssertEqual(settings.receiptTheme, .automatic)
        XCTAssertFalse(settings.supportModeEnabled)
        XCTAssertNil(settings.receiptTheme.resolved(at: date))

        for choice in ReceiptTheme.allCases {
            settings.receiptTheme = choice
            settings.supportModeEnabled = true
            let restored = try JSONDecoder().decode(TerminalSettings.self, from: JSONEncoder().encode(settings))
            XCTAssertEqual(restored.receiptTheme, choice)
            XCTAssertTrue(restored.supportModeEnabled)
            XCTAssertEqual(restored.selectedLanguage, .english)
            XCTAssertEqual(restored.printSpeed, .slow)
            XCTAssertTrue(restored.reduceMotion)
            XCTAssertFalse(restored.vibrationEnabled)
        }
    }

    func testUnknownThemeKeyDoesNotDiscardTheProfile() throws {
        var profile = OracleProfile()
        profile.settings.receiptTheme = .office
        profile.settings.supportModeEnabled = true
        profile.extraReceiptCount = 42
        let data = try JSONEncoder().encode(profile)
        let future = String(decoding: data, as: UTF8.self)
            .replacingOccurrences(of: #""office""#, with: #""future-theme""#)
        let restored = try JSONDecoder().decode(OracleProfile.self, from: Data(future.utf8))
        XCTAssertEqual(restored.settings.receiptTheme, .automatic)
        XCTAssertTrue(restored.settings.supportModeEnabled)
        XCTAssertEqual(restored.extraReceiptCount, 42)
    }

    func testThemeOfDayFollowsLocalMidnightEvenOnShortAndLongDays() throws {
        let epoch = Date(timeIntervalSince1970: 0)
        let utc = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let west = try XCTUnwrap(TimeZone(secondsFromGMT: -3600))
        XCTAssertEqual(ReceiptTheme.daily.resolved(at: epoch, timeZone: utc), .gaming)
        XCTAssertEqual(ReceiptTheme.daily.resolved(at: epoch, timeZone: west), .student)
        let ny = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = ny
        // In New York these two civil days have 23 and 25 hours respectively.
        for (month, day, index) in [(3, 10, 0), (11, 3, 2)] {
            let midnight = try XCTUnwrap(calendar.date(from: DateComponents(year: 2024, month: month, day: day)))
            let next = try XCTUnwrap(calendar.date(byAdding: .day, value: 1, to: midnight))
            XCTAssertEqual(ReceiptTheme.daily.resolved(at: midnight, timeZone: ny), themes[index])
            XCTAssertEqual(ReceiptTheme.daily.resolved(at: next.addingTimeInterval(-1), timeZone: ny), themes[index])
            XCTAssertEqual(ReceiptTheme.daily.resolved(at: next, timeZone: ny), themes[index + 1])
        }
    }

    func testDailyAndExtraReceiptsUseTheLocalThemeAtGenerationTime() throws {
        let content = try ReceiptContent.load(language: .english)
        let generator = ReceiptGenerator(content: content, language: .english)
        var profile = OracleProfile()
        profile.settings.receiptTheme = .daily
        var random = EdgeRandom(first: false)
        for offset in 0..<4 {
            let now = try XCTUnwrap(Calendar.current.date(byAdding: .day, value: offset, to: date))
            let theme = try XCTUnwrap(ReceiptTheme.daily.resolved(at: now))
            let pool = try XCTUnwrap(content.themes.first { $0.key == theme.rawValue })
            for daily in [true, false] {
                let receipt = generator.generate(daily: daily, profile: &profile, now: now, random: &random)
                XCTAssertTrue(pool.predictions.all.contains(receipt.prediction))
                XCTAssertTrue(receipt.items.allSatisfy { pool.items.all.contains($0.canonicalName) })
                XCTAssertEqual(receipt.isDaily, daily)
            }
        }
        XCTAssertEqual(profile.settings.receiptTheme, .daily)
    }

    func testExplicitThemeControlsAllItemsAndForecastInEachLanguage() throws {
        for language in AppLanguage.allCases {
            let content = try ReceiptContent.load(language: language)
            let generator = ReceiptGenerator(content: content, language: language)
            var profile = OracleProfile()
            var random = EdgeRandom(first: false)
            for choice in themes {
                let pool = try XCTUnwrap(content.themes.first { $0.key == choice.rawValue })
                for item in pool.items.all {
                    XCTAssertLessThanOrEqual(item.count, 25, "Item would be truncated: \(item)")
                }
                profile.settings.receiptTheme = choice
                let receipt = generator.generate(daily: false, profile: &profile, now: date, random: &random)
                XCTAssertEqual(receipt.kind, .regular)
                let names = receipt.items.map(\.canonicalName)
                XCTAssertTrue((4...5).contains(names.count))
                XCTAssertEqual(Set(names).count, names.count)
                XCTAssertTrue(names.allSatisfy { pool.items.all.contains($0) })
                XCTAssertTrue(pool.predictions.all.contains(receipt.prediction))
                let prefix = language.text(russian: "Тема: ", english: "Theme: ", ukrainian: "Тема: ")
                XCTAssertTrue(receipt.plainText.localizedCaseInsensitiveContains(prefix + choice.title(language: language)))
            }
        }
    }

    func testAutomaticAndThemedReceiptsStillUnlockAllRareKinds() throws {
        let content = try ReceiptContent.load(language: .english)
        let generator = ReceiptGenerator(content: content, language: .english)
        let gaming = try XCTUnwrap(content.themes.first { $0.key == "gaming" })
        for choice in [ReceiptTheme.automatic, .gaming] {
            var profile = OracleProfile()
            profile.settings.receiptTheme = choice
            var random = EdgeRandom(first: true)
            for kind in ReceiptKind.rareCases {
                // Force a rare draw, leaving only this type eligible.
                profile.recentRareKinds = ReceiptKind.rareCases.filter { $0 != kind }.map(\.rawValue)
                let receipt = generator.generate(daily: false, profile: &profile, now: date, random: &random)
                XCTAssertEqual(receipt.kind, kind)
                XCTAssertEqual(profile.anomaly(for: kind).count, 1)
                if choice == .gaming {
                    XCTAssertTrue(receipt.plainText.localizedCaseInsensitiveContains("Theme: Gaming"))
                    XCTAssertFalse(receipt.items.isEmpty)
                    XCTAssertTrue(receipt.items.allSatisfy { gaming.items.all.contains($0.canonicalName) })
                    XCTAssertTrue(gaming.predictions.all.contains(receipt.prediction))
                } else {
                    XCTAssertFalse(receipt.plainText.localizedCaseInsensitiveContains("Theme: "))
                }
            }
            XCTAssertEqual(profile.discoveredAnomalyCount, 5)
        }
    }

    func testSupportStaysPositiveWhenEveryForecastHasAlreadyBeenUsed() throws {
        for language in AppLanguage.allCases {
            let content = try ReceiptContent.load(language: language)
            let generator = ReceiptGenerator(content: content, language: language)
            for choice in [ReceiptTheme.automatic] + themes {
                let pool = content.themes.first { $0.key == choice.rawValue }
                let items = pool?.items.positive ?? content.items.positive
                let predictions = pool?.predictions.positive ?? content.predictions.positive
                var profile = OracleProfile()
                profile.settings.receiptTheme = choice
                profile.settings.supportModeEnabled = true
                profile.sharedToneCounts[Tone.negative.rawValue] = 100
                profile.recentPredictions = predictions
                var random = EdgeRandom(first: true)
                var previous: String?
                for i in 0..<(predictions.count + 2) {
                    let receipt = generator.generate(daily: i == 0, profile: &profile, now: date, random: &random)
                    XCTAssertEqual(receipt.kind, .regular)
                    XCTAssertFalse(receipt.items.isEmpty)
                    XCTAssertTrue(receipt.items.allSatisfy { items.contains($0.canonicalName) })
                    XCTAssertTrue(predictions.contains(receipt.prediction))
                    XCTAssertNotEqual(receipt.prediction, previous)
                    previous = receipt.prediction
                    XCTAssertTrue(generator.makeOffers(for: receipt, profile: profile, random: &random).isEmpty)
                    let flag = language.text(russian: "Режим поддержки", english: "Support mode", ukrainian: "Режим підтримки")
                    XCTAssertFalse(receipt.plainText.localizedCaseInsensitiveContains(flag))
                }
                XCTAssertEqual(profile.rareReceiptCount, 0)
                XCTAssertEqual(profile.generatedToneCounts[Tone.positive.rawValue], predictions.count + 2)
            }
        }
    }

    func testSupportNeverFallsBackToNegativeOrNeutralContentWhenThemeIsMissing() {
        var content = ReceiptContent.fallbackEnglish
        content.items = ToneBuckets(neutral: ["NEUTRAL"], negative: ["NEGATIVE"])
        content.predictions = content.items
        let generator = ReceiptGenerator(content: content, language: .english)
        var profile = OracleProfile()
        profile.settings.receiptTheme = .school
        profile.settings.supportModeEnabled = true
        var random = EdgeRandom(first: false)
        let receipt = generator.generate(daily: true, profile: &profile, now: date, random: &random)
        XCTAssertFalse(receipt.items.isEmpty)
        XCTAssertFalse(receipt.prediction.isEmpty)
        XCTAssertFalse(receipt.plainText.contains("NEUTRAL"))
        XCTAssertFalse(receipt.plainText.contains("NEGATIVE"))
    }

    func testSettingsChangeDoesNotRewriteArchivedDailyReceiptOrItsSharedCard() throws {
        let content = try ReceiptContent.load(language: .ukrainian)
        let generator = ReceiptGenerator(content: content, language: .ukrainian)
        var profile = OracleProfile()
        profile.settings.receiptTheme = .gaming
        var random = EdgeRandom(first: false)
        var daily = generator.generate(daily: true, profile: &profile, now: date, random: &random)
        daily.isFavorite = true
        daily.canceledItemIDs = [try XCTUnwrap(daily.items.first).id]
        profile.addToHistory(daily)
        profile.lastDailyKey = ReceiptDates.dayKey(date)
        profile.lastDailyReceiptID = daily.id

        profile.settings.receiptTheme = .school
        profile.settings.supportModeEnabled = true
        profile.settings.selectedLanguage = .english
        let restored = try JSONDecoder().decode(OracleProfile.self, from: JSONEncoder().encode(profile))
        let saved = try XCTUnwrap(restored.archiveReceipts(query: "Тема: Ігри", favoritesOnly: true).first)
        XCTAssertEqual(restored.lastDailyReceiptID, daily.id)
        XCTAssertEqual(restored.lastDailyKey, ReceiptDates.dayKey(date))
        XCTAssertEqual(saved, daily)
        XCTAssertEqual(saved.plainText, daily.plainText)
        XCTAssertEqual(saved.cardContent(for: .forecast)?.shareText, daily.prediction)
    }
}

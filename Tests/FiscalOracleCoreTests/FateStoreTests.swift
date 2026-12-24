import XCTest
@testable import FiscalOracleCore

final class FateStoreTests: XCTestCase {
    private let custom = FateStore.allCases.filter { $0 != .classic }
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    // Record every draw, including probability bounds. Force a regular or rare receipt.
    private struct Draws: OracleRandomSource {
        var rare = false
        var numberOffset = 0
        var bounds: [Int] = []

        mutating func nextInt(upperBound: Int) -> Int {
            bounds.append(upperBound)
            if upperBound == 9_000 { return numberOffset }
            return rare ? 0 : max(0, upperBound - 1)
        }
    }

    func testClassicAndUnknownSettingsPreserveLegacyReceipts() throws {
        var profile = OracleProfile()
        XCTAssertEqual(profile.settings.store(at: now), .classic)
        let generator = ReceiptGenerator(content: .fallbackEnglish, language: .english)
        var draws = Draws()
        let receipt = generator.generate(daily: false, profile: &profile, now: now, random: &draws)
        profile.addToHistory(receipt)
        XCTAssertNil(receipt.storeImprint)
        XCTAssertEqual(receipt.textLines.first, "CHANCE & PARTNERS LLC")
        XCTAssertEqual(receipt.textLines.last, receipt.footer)
        XCTAssertEqual(receipt.cardContent(for: .forecast)?.brand, "FISCAL ORACLE")

        let data = try JSONEncoder().encode(profile)
        let legacy = String(decoding: data, as: UTF8.self)
        XCTAssertFalse(legacy.contains("storeImprint"))
        XCTAssertFalse(legacy.contains("fateStoreKey"))
        XCTAssertEqual(try JSONDecoder().decode(OracleProfile.self, from: data), profile)
        profile.settings.fateStore = .bureau
        let encoded = try JSONEncoder().encode(profile)
        let unknown = String(decoding: encoded, as: UTF8.self)
            .replacingOccurrences(of: #""bureau""#, with: #""future-store""#)
        let restored = try JSONDecoder().decode(OracleProfile.self, from: Data(unknown.utf8))
        XCTAssertEqual(restored.settings.fateStore, .classic)
        XCTAssertEqual(restored.history, [receipt])
    }

    func testPreviewsAndThreeCashiersDistinguishEachStoreWithoutColor() throws {
        for language in AppLanguage.allCases {
            let generator = ReceiptGenerator(content: try .load(language: language), language: language)
            XCTAssertNil(FateStore.classic.preview(language: language).storeImprint)
            var titles = Set<String>(), stamps = Set<String>(), farewells = Set<String>()
            var allCashiers = Set<String>()
            for store in custom {
                let preview = store.preview(language: language)
                let imprint = try XCTUnwrap(preview.storeImprint)
                XCTAssertEqual(preview, store.preview(language: language))
                XCTAssertEqual(preview.receiptLanguage, language)
                XCTAssertEqual(imprint.store, store)
                XCTAssertEqual(imprint.title, store.title(language: language))
                XCTAssertTrue(titles.insert(imprint.title).inserted)
                XCTAssertTrue(stamps.insert(imprint.stamp).inserted)
                XCTAssertTrue(farewells.insert(imprint.farewell).inserted)

                var profile = OracleProfile()
                profile.settings.fateStore = store
                var cashiers: [String] = []
                for offset in 0..<6 {
                    var draws = Draws(numberOffset: offset)
                    let receipt = generator.generate(daily: false, profile: &profile, now: now, random: &draws)
                    XCTAssertEqual(receipt.storeImprint, imprint)
                    cashiers.append(receipt.cashier)
                }
                XCTAssertEqual(Set(cashiers).count, 3)
                XCTAssertEqual(Array(cashiers.prefix(3)), Array(cashiers.suffix(3)))
                XCTAssertTrue(allCashiers.isDisjoint(with: cashiers))
                allCashiers.formUnion(cashiers)
            }
        }
    }

    func testStoresPreserveAllThemeAndSupportDraws() throws {
        let generator = ReceiptGenerator(content: try .load(language: .english), language: .english)
        for theme in ReceiptTheme.allCases {
            for support in [false, true] {
                var profile = OracleProfile()
                profile.settings.receiptTheme = theme
                profile.settings.supportModeEnabled = support
                try compareStores(generator, profile: profile, kind: .regular, daily: false)
            }
        }
    }

    func testOrdinaryNewYearReceiptsRotateOneItemWithoutChangingDrawsOrForecast() throws {
        for language in AppLanguage.allCases {
            let generator = ReceiptGenerator(content: try .load(language: language), language: language)
            let catalog = try XCTUnwrap(generator.content.newYear)
            var seen = Set<String>()
            for offset in catalog.items.indices {
                let daily = offset.isMultiple(of: 2)
                var baseline = OracleProfile(), winter = OracleProfile()
                winter.settings.fateStore = .newYear
                var classicDraws = Draws(numberOffset: offset), winterDraws = classicDraws
                let classic = generator.generate(daily: daily, profile: &baseline, now: now, random: &classicDraws)
                let receipt = generator.generate(daily: daily, profile: &winter, now: now, random: &winterDraws)
                XCTAssertFalse(receipt.isWishReceipt)
                XCTAssertEqual(receipt.kind, .regular)
                XCTAssertEqual(winterDraws.bounds, classicDraws.bounds)
                XCTAssertEqual(receipt.prediction, classic.prediction)
                XCTAssertEqual(receipt.items.count, classic.items.count)
                let names = receipt.items.map(\.canonicalName)
                let festive = names.filter(catalog.items.contains)
                XCTAssertEqual(festive.count, 1)
                XCTAssertEqual(names.filter { classic.items.map(\.canonicalName).contains($0) }.count, names.count - 1)
                XCTAssertEqual(winter.recentItems, receipt.items.map(\.displayName))
                seen.formUnion(festive)
            }
            XCTAssertEqual(seen, Set(catalog.items))
        }
    }

    func testWinterStockAcrossAllStoresAndAutomaticSeasonChange() throws {
        let winter = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-12-21T12:00:00Z"))
        let generator = ReceiptGenerator(content: try .load(language: .ukrainian), language: .ukrainian)
        let catalog = try XCTUnwrap(generator.content.newYear)
        var automatic = OracleProfile()
        var draws = Draws()
        let daily = generator.generate(daily: true, profile: &automatic, now: winter, random: &draws)
        XCTAssertEqual(daily.storeImprint?.store, .newYear)
        XCTAssertEqual(generator.generateAnswer(profile: automatic, now: winter, random: &draws).storeImprint?.store, .newYear)
        XCTAssertNil(generator.generateAnswer(profile: automatic, now: now, random: &draws).storeImprint)
        XCTAssertNil(generator.generate(daily: false, profile: &automatic, now: now, random: &draws).storeImprint)
        XCTAssertTrue(automatic.settings.usesSeasonalStore)

        for store in FateStore.allCases {
            for offset in 0..<4 {
                var profile = OracleProfile()
                profile.settings.fateStore = store
                var random = Draws(numberOffset: offset)
                let receipt = generator.generate(daily: offset < 2, profile: &profile, now: winter, random: &random)
                let festive = receipt.items.map(\.canonicalName).filter(catalog.items.contains)
                let expected = store == .newYear ? [2, 1, 2, 1] : [0, 1, 1, 1]
                XCTAssertEqual(festive.count, expected[offset], store.rawValue)
                XCTAssertEqual(Set(festive).count, festive.count)
                XCTAssertEqual(profile.recentItems, receipt.items.map(\.displayName))
            }
        }
        for theme in ReceiptTheme.allCases {
            var profile = OracleProfile()
            profile.settings.receiptTheme = theme
            profile.settings.supportModeEnabled = theme == .automatic
            let receipt = generator.generate(daily: true, profile: &profile, now: winter, random: &draws)
            XCTAssertTrue(Set(receipt.items.map(\.canonicalName)).isDisjoint(with: catalog.items))
        }
    }

    func testStoresPreserveRareOddsAndAllAnomalyUnlocks() throws {
        let generator = ReceiptGenerator(content: try .load())
        for kind in ReceiptKind.rareCases {
            var profile = OracleProfile()
            profile.shareCount = 4
            profile.extraReceiptCount = 8
            profile.recentRareKinds = ReceiptKind.rareCases.filter { $0 != kind }.map(\.rawValue)
            try compareStores(generator, profile: profile, kind: kind, daily: true)
        }
    }

    private func compareStores(
        _ generator: ReceiptGenerator, profile: OracleProfile, kind: ReceiptKind, daily: Bool
    ) throws {
        var baseline = profile
        var classicDraws = Draws(rare: kind.isRare)
        let classic = generator.generate(daily: daily, profile: &baseline, now: now, random: &classicDraws)
        XCTAssertEqual(classic.kind, kind)
        generator.recordShare(of: classic, profile: &baseline)
        for store in custom {
            // Only an unthemed regular receipt gets one festive item, tested separately.
            if store == .newYear, kind == .regular, profile.settings.receiptTheme == .automatic,
               !profile.settings.supportModeEnabled { continue }
            var decorated = profile
            decorated.settings.fateStore = store
            var draws = Draws(rare: kind.isRare)
            let receipt = generator.generate(daily: daily, profile: &decorated, now: now, random: &draws)
            let imprint = try XCTUnwrap(receipt.storeImprint)
            XCTAssertEqual(imprint.store, store)
            XCTAssertEqual(receipt.kind, classic.kind)
            XCTAssertEqual(draws.bounds, classicDraws.bounds)
            var lines = classic.textLines
            lines[0] = imprint.title
            lines[2] = receipt.textLines[2] // Only the cashier differs within the original body.
            lines += [imprint.stamp, imprint.farewell]
            XCTAssertEqual(receipt.textLines, lines)
            generator.recordShare(of: receipt, profile: &decorated)
            decorated.settings = profile.settings
            XCTAssertEqual(decorated, baseline)
        }
    }

    func testArchiveAndBothCardSelectionsKeepIssuedStoreAfterLanguageAndStoreChange() throws {
        let generator = ReceiptGenerator(content: try .load(language: .ukrainian), language: .ukrainian)
        var profile = OracleProfile()
        profile.settings.selectedLanguage = .ukrainian
        profile.settings.fateStore = .night
        profile.settings.receiptTheme = .office
        var draws = Draws()
        var daily = generator.generate(daily: true, profile: &profile, now: now, random: &draws)
        let imprint = try XCTUnwrap(daily.storeImprint)
        let first = try XCTUnwrap(daily.items.first)
        daily.canceledItemIDs = [first.id]
        daily.isFavorite = true
        profile.addToHistory(daily)
        profile.lastDailyReceiptID = daily.id
        profile.lastDailyKey = ReceiptDates.dayKey(now)
        profile.settings.selectedLanguage = .english
        profile.settings.fateStore = .hope
        let saved = try JSONDecoder().decode(OracleProfile.self, from: JSONEncoder().encode(profile))
        XCTAssertEqual(saved.settings.fateStore, .hope)
        XCTAssertEqual(saved.widgetSnapshot(at: now).prediction, daily.prediction)
        let archived = try XCTUnwrap(saved.archiveReceipts(query: imprint.title, favoritesOnly: true).first)
        XCTAssertEqual(archived, daily)
        XCTAssertEqual(archived.plainText, daily.plainText)
        XCTAssertTrue(archived.isCanceledLine(at: 6))
        for choice in [ReceiptCardSelection.forecast, .item(first.id)] {
            let card = try XCTUnwrap(archived.cardContent(for: choice))
            XCTAssertEqual(card, daily.cardContent(for: choice))
            XCTAssertEqual(card.brand, imprint.title)
            XCTAssertEqual(card.storeImprint, imprint)
        }
    }

    func testAnswersKeepTheirDisclaimerAndChoiceAcrossStores() throws {
        for language in AppLanguage.allCases {
            let generator = ReceiptGenerator(content: try .load(language: language), language: language)
            var profile = OracleProfile()
            profile.settings.supportModeEnabled = true
            var classicDraws = Draws()
            let classic = generator.generateAnswer(profile: profile, now: now, random: &classicDraws)
            for store in custom {
                profile.settings.fateStore = store
                var draws = Draws()
                let receipt = generator.generateAnswer(profile: profile, now: now, random: &draws)
                let imprint = try XCTUnwrap(receipt.storeImprint)
                XCTAssertEqual(imprint.store, store)
                XCTAssertEqual(receipt.registerAnswerID, classic.registerAnswerID)
                XCTAssertFalse(receipt.isWishReceipt)
                XCTAssertEqual(draws.bounds, classicDraws.bounds)
                XCTAssertEqual(receipt.textLines[1], language.askRegisterTitle)
                XCTAssertEqual(Array(receipt.textLines.suffix(3)), [language.answerDisclaimer, imprint.stamp, imprint.farewell])
                let card = try XCTUnwrap(receipt.cardContent(for: .forecast))
                XCTAssertEqual(card.brand, imprint.title)
                XCTAssertEqual(card.storeImprint, imprint)
                XCTAssertEqual(card.shareText, "\(classic.prediction)\n\(language.answerDisclaimer)")
            }
        }
    }

    func testOldStampAndTitleAreReadFromPaperNotRecreatedFromStoreKey() throws {
        let issued = FateStore.hope.preview(language: .english)
        let data = try JSONEncoder().encode(issued)
        var fields = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var imprint = try XCTUnwrap(fields["storeImprint"] as? [String: String])
        imprint["title"] = "Former kiosk"
        imprint["stamp"] = "Original stamp"
        imprint["farewell"] = "Original farewell"
        fields["storeImprint"] = imprint
        let original = try JSONSerialization.data(withJSONObject: fields)
        let saved = try JSONDecoder().decode(ReceiptDocument.self, from: original)
        XCTAssertEqual(saved.textLines.first, "Former kiosk")
        XCTAssertEqual(Array(saved.textLines.suffix(2)), ["Original stamp", "Original farewell"])
        XCTAssertEqual(saved.cardContent(for: .forecast)?.brand, "Former kiosk")
    }
}

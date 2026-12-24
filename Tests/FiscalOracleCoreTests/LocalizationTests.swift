import XCTest
@testable import FiscalOracleCore

final class LocalizationTests: XCTestCase {
    func testSystemLanguageHonorsPreferenceOrderAndRegionalTags() {
        XCTAssertEqual(AppLanguage.systemLanguage(preferredLanguages: ["uk-UA", "en-US"]), .ukrainian)
        XCTAssertEqual(AppLanguage.systemLanguage(preferredLanguages: ["UK_ua"]), .ukrainian)
        XCTAssertEqual(AppLanguage.systemLanguage(preferredLanguages: ["fr-FR", "ru-Cyrl-UA", "uk-UA"]), .russian)
        XCTAssertEqual(AppLanguage.systemLanguage(preferredLanguages: ["en-GB", "uk"]), .english)
        XCTAssertEqual(AppLanguage.systemLanguage(preferredLanguages: ["de", "uk-Latn-UA"]), .ukrainian)
    }

    func testUnsupportedOrEmptySystemLanguagesFallBackToEnglish() {
        XCTAssertEqual(AppLanguage.systemLanguage(preferredLanguages: []), .english)
        XCTAssertEqual(AppLanguage.systemLanguage(preferredLanguages: ["fr-FR", "de-DE"]), .english)
    }

    func testManualAndSystemSelectionsRoundTripWithoutRewritingPreferences() throws {
        for language in AppLanguage.allCases {
            var settings = TerminalSettings()
            settings.selectedLanguage = language
            settings.printerSoundEnabled = true
            let decoded = try JSONDecoder().decode(TerminalSettings.self, from: JSONEncoder().encode(settings))
            XCTAssertEqual(decoded.language, language)
            XCTAssertEqual(decoded.selectedLanguage, language)
            XCTAssertTrue(decoded.printerSoundEnabled)
        }
        var system = TerminalSettings()
        system.selectedLanguage = .ukrainian
        system.language = nil
        let decoded = try JSONDecoder().decode(TerminalSettings.self, from: JSONEncoder().encode(system))
        XCTAssertNil(decoded.language)
        XCTAssertEqual(decoded.selectedLanguage, AppLanguage.systemLanguage())
    }

    func testLegacyExplicitLanguageIsPreserved() throws {
        for rawLanguage in ["russian", "english"] {
            let data = Data("{\"vibrationEnabled\":true,\"showOffers\":true,\"reduceMotion\":false,\"printSpeed\":\"normal\",\"language\":\"\(rawLanguage)\"}".utf8)
            let settings = try JSONDecoder().decode(TerminalSettings.self, from: data)
            XCTAssertEqual(settings.language?.rawValue, rawLanguage)
            XCTAssertEqual(settings.selectedLanguage.rawValue, rawLanguage)
            XCTAssertFalse(settings.printerSoundEnabled)
        }
    }

    func testUkrainianBundleCoversEveryContentFamily() throws {
        let content = try ReceiptContent.load(language: .ukrainian)
        let families = [content.shops, content.cashiers, content.items.positive, content.items.neutral,
                        content.items.negative, content.moods, content.predictions.positive,
                        content.predictions.neutral, content.predictions.negative, content.rareNotes,
                        content.paymentDeclinedPredictions, content.fateRefundPredictions,
                        content.futurePredictions, content.serviceDocumentPredictions,
                        content.classifiedPredictions]
        XCTAssertTrue(families.allSatisfy { !$0.isEmpty })
        XCTAssertEqual(content.themes.map(\.key), ["gaming", "office", "school", "student"])
        XCTAssertTrue(content.themes.allSatisfy { !$0.items.isEmpty && !$0.predictions.isEmpty })
        let text = (families.flatMap { $0 } + content.themes.flatMap { $0.items.all + $0.predictions.all })
            .joined(separator: " ")
        XCTAssertNil(text.range(of: "[ЫыЭэЁёЪъ]", options: .regularExpression))
    }

    func testUkrainianGenerationIncludesEveryRareKindAndLocalizedLayout() throws {
        let content = try ReceiptContent.load(language: .ukrainian)
        try assertUkrainianGeneration(content: content)
    }

    func testUkrainianCatalogFitsPrintedItemColumn() throws {
        let content = try ReceiptContent.load(language: .ukrainian)
        let names = content.items.all + content.themes.flatMap { theme in
            theme.items.all + theme.items.positive.map { "Знижка: " + $0 }
        }
        for name in names {
            XCTAssertLessThanOrEqual(name.count, 25, "Truncated receipt item: \(name)")
        }
    }

    func testUkrainianFallbackAlsoLocalizesEveryReceiptKind() throws {
        try assertUkrainianGeneration(content: .fallback(for: .ukrainian))
    }

    func testSwitchingInterfaceLanguagePreservesLegacyReceiptTextAndMetadata() throws {
        var profile = OracleProfile()
        var random = SeededOracleRandom(seed: 42)
        var receipt = ReceiptGenerator(content: .fallback).generate(daily: true, profile: &profile, random: &random)
        receipt.language = nil // The legacy format has no receipt-language field.
        receipt.isFavorite = true
        receipt.canceledItemIDs = [try XCTUnwrap(receipt.items.first).id]
        profile.addToHistory(receipt)
        profile.lastDailyReceiptID = receipt.id
        let originalText = receipt.plainText

        for language in AppLanguage.allCases {
            profile.settings.selectedLanguage = language
            let restored = try JSONDecoder().decode(OracleProfile.self, from: JSONEncoder().encode(profile))
            let saved = try XCTUnwrap(restored.history.first)
            XCTAssertEqual(saved, receipt)
            XCTAssertEqual(saved.receiptLanguage, .russian)
            XCTAssertEqual(saved.plainText, originalText)
            XCTAssertEqual(restored.lastDailyReceiptID, receipt.id)
            XCTAssertTrue(saved.isFavorite)
            XCTAssertTrue(saved.plainText.contains("[ОТМЕНЕНО]"))
        }
    }

    func testUkrainianArchiveKeepsLanguageCancellationAndSearchAfterSwitch() throws {
        var profile = OracleProfile()
        var random = SeededOracleRandom(seed: 42)
        var receipt = ReceiptGenerator(content: .fallbackUkrainian, language: .ukrainian)
            .generate(daily: true, profile: &profile, random: &random)
        receipt.isFavorite = true
        receipt.canceledItemIDs = [try XCTUnwrap(receipt.items.first).id]
        profile.addToHistory(receipt)
        profile.settings.selectedLanguage = .english
        let restored = try JSONDecoder().decode(OracleProfile.self, from: JSONEncoder().encode(profile))
        XCTAssertEqual(restored.history.first, receipt)
        XCTAssertTrue(try XCTUnwrap(restored.history.first).plainText.contains("[СКАСОВАНО]"))
        XCTAssertEqual(restored.archiveReceipts(query: "передбачення", favoritesOnly: true).map(\.id), [receipt.id])
    }

    func testUkrainianDiscountCanonicalizationAndDateFormat() {
        let item = ReceiptItem(displayName: "Знижка: Маленька перемога", price: "0.00")
        XCTAssertEqual(item.canonicalName, "Маленька перемога")
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertEqual(ReceiptDates.receiptDate(date, language: .ukrainian), ReceiptDates.receiptDate(date, language: .russian))
        XCTAssertNotEqual(ReceiptDates.receiptDate(date, language: .ukrainian), ReceiptDates.receiptDate(date, language: .english))
    }

    private func assertUkrainianGeneration(content: ReceiptContent) throws {
        let generator = ReceiptGenerator(content: content, language: .ukrainian)
        var profile = OracleProfile()
        profile.settings.fateStore = .classic
        var random = SeededOracleRandom(seed: 42)
        var kinds = Set<ReceiptKind>()
        for _ in 0..<500 {
            let receipt = generator.generate(daily: false, profile: &profile, random: &random)
            kinds.insert(receipt.kind)
            XCTAssertEqual(receipt.receiptLanguage, .ukrainian)
            XCTAssertTrue(receipt.items.allSatisfy { $0.displayName.count <= 25 })
            XCTAssertTrue(receipt.plainText.contains("ТОВ \"Випадковість і Партнери\""))
            XCTAssertTrue(receipt.plainText.contains("ПЕРЕДБАЧЕННЯ:"))
            XCTAssertTrue(receipt.plainText.contains("РАЗОМ:"))
            XCTAssertNil(receipt.plainText.range(of: "[ЫыЭэЁёЪъ]", options: .regularExpression))
            XCTAssertFalse(receipt.plainText.contains("FORECAST:"))
            XCTAssertFalse(receipt.plainText.contains("ПРЕДСКАЗАНИЕ:"))
        }
        XCTAssertEqual(kinds, Set(ReceiptKind.allCases))
    }
}

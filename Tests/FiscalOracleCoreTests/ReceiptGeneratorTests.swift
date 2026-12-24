import XCTest
@testable import FiscalOracleCore

final class ReceiptGeneratorTests: XCTestCase {
    func testBundledAndroidContentLoads() throws {
        let content = try ReceiptContent.load()

        XCTAssertGreaterThan(content.shops.count, 10)
        XCTAssertGreaterThan(content.cashiers.count, 10)
        XCTAssertGreaterThan(content.items.all.count, 90)
        XCTAssertGreaterThan(content.predictions.all.count, 50)
        XCTAssertEqual(content.themes.map(\.key), ["gaming", "office", "school", "student"])
        XCTAssertTrue(content.paymentDeclinedPredictions.count > 5)
    }

    func testDailyReceiptHasCompleteFiscalLayoutAndUpdatesProfile() throws {
        let content = try ReceiptContent.load()
        let generator = ReceiptGenerator(content: content)
        var profile = OracleProfile()
        var random = SeededOracleRandom(seed: 42)
        let date = Date(timeIntervalSince1970: 1_700_000_000)

        let receipt = generator.generate(daily: true, profile: &profile, now: date, random: &random)

        XCTAssertTrue(receipt.isDaily)
        XCTAssertFalse(receipt.items.isEmpty)
        XCTAssertTrue(receipt.plainText.contains("ООО \"Случайность и Партнеры\""))
        XCTAssertTrue(receipt.plainText.contains("ПРЕДСКАЗАНИЕ:"))
        XCTAssertEqual(profile.dailyReceiptCount, 1)
        XCTAssertFalse(profile.recentItems.isEmpty)
    }

    func testEnglishContentAndReceiptContainNoRussianText() throws {
        let content = try ReceiptContent.load(language: .english)
        let generator = ReceiptGenerator(content: content, language: .english)
        var profile = OracleProfile()
        profile.settings.fateStore = .classic
        var random = SeededOracleRandom(seed: 42)

        let receipt = generator.generate(daily: true, profile: &profile, random: &random)
        var generatedText = [receipt.plainText]
        var rareKinds = Set<ReceiptKind>()
        for _ in 0..<300 {
            let generated = generator.generate(daily: false, profile: &profile, random: &random)
            generatedText.append(generated.plainText)
            if generated.kind.isRare { rareKinds.insert(generated.kind) }
        }
        let allContent = [
            content.shops,
            content.cashiers,
            content.items.all,
            content.moods,
            content.predictions.all,
            content.rareNotes,
            content.paymentDeclinedPredictions,
            content.fateRefundPredictions,
            content.futurePredictions,
            content.serviceDocumentPredictions,
            content.classifiedPredictions,
            content.themes.flatMap { $0.items.all + $0.predictions.all }
        ].flatMap { $0 }.joined(separator: " ")

        XCTAssertGreaterThan(content.items.all.count, 90)
        XCTAssertGreaterThan(content.predictions.all.count, 50)
        XCTAssertNil(allContent.range(of: "[А-Яа-яЁё]", options: .regularExpression))
        XCTAssertNil(generatedText.joined(separator: " ").range(of: "[А-Яа-яЁё]", options: .regularExpression))
        XCTAssertEqual(rareKinds, Set(ReceiptKind.rareCases))
        XCTAssertEqual(receipt.receiptLanguage, .english)
        XCTAssertTrue(receipt.plainText.contains("FORECAST:"))
        XCTAssertTrue(receipt.plainText.contains("CHANCE & PARTNERS LLC"))
    }

    func testOldSettingsWithoutLanguageFollowSystemLanguage() throws {
        let data = Data(#"{"vibrationEnabled":true,"showOffers":true,"reduceMotion":false,"printSpeed":"normal"}"#.utf8)
        let settings = try JSONDecoder().decode(TerminalSettings.self, from: data)

        XCTAssertNil(settings.language)
        XCTAssertEqual(settings.selectedLanguage, AppLanguage.systemLanguage())
    }

    func testRareReceiptsPopulateEveryAnomalySlot() throws {
        let content = try ReceiptContent.load()
        let generator = ReceiptGenerator(content: content)
        var profile = OracleProfile()
        var random = SeededOracleRandom(seed: 7)
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        var found = Set<ReceiptKind>()

        for _ in 0..<500 {
            let receipt = generator.generate(daily: false, profile: &profile, now: date, random: &random)
            if receipt.kind.isRare { found.insert(receipt.kind) }
        }

        XCTAssertEqual(found, Set(ReceiptKind.rareCases))
        for kind in ReceiptKind.rareCases {
            XCTAssertGreaterThan(profile.anomaly(for: kind).count, 0)
        }
    }

    func testOffersNeverRepeatItemsAlreadyOnReceipt() throws {
        let content = try ReceiptContent.load()
        let generator = ReceiptGenerator(content: content)
        var profile = OracleProfile()
        var random = SeededOracleRandom(seed: 99)
        let receipt = generator.generate(daily: false, profile: &profile, random: &random)
        let offers = generator.makeOffers(for: receipt, profile: profile, random: &random)
        let receiptItems = Set(receipt.items.map(\.canonicalName))

        XCTAssertEqual(Set(offers.map(\.canonicalName)).count, offers.count)
        XCTAssertTrue(offers.allSatisfy { !receiptItems.contains($0.canonicalName) })
    }

    func testProfileRoundTripsThroughJSON() throws {
        var profile = OracleProfile()
        profile.settings.printSpeed = .instant
        profile.themeScores["gaming"] = 3
        profile.anomalies[ReceiptKind.future.rawValue] = AnomalyProgress(count: 2, lastDate: "01.02.2026 10:00")

        let data = try JSONEncoder().encode(profile)
        let decoded = try JSONDecoder().decode(OracleProfile.self, from: data)

        XCTAssertEqual(decoded, profile)
    }
}

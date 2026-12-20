import XCTest
@testable import FiscalOracleCore

final class AnomalyCollectionTests: XCTestCase {
    func testOnlyDistinctKnownRareTypesUnlockSlots() {
        var profile = OracleProfile()
        profile.anomalies["regular"] = AnomalyProgress(count: 100)
        profile.anomalies["unknown"] = AnomalyProgress(count: 8)
        XCTAssertEqual(profile.discoveredAnomalyCount, 0)
        XCTAssertFalse(profile.setAnomalyBadge(.regular))
        XCTAssertEqual(ReceiptKind.rareCases.map(\.anomalyCode), ["A-01", "A-02", "A-03", "A-04", "A-05"])
        for (index, kind) in ReceiptKind.rareCases.enumerated() {
            XCTAssertFalse(profile.setAnomalyBadge(kind))
            profile.anomalies[kind.rawValue] = AnomalyProgress(count: 4)
            XCTAssertEqual(profile.discoveredAnomalyCount, index + 1)
            XCTAssertTrue(profile.setAnomalyBadge(kind))
            XCTAssertEqual(profile.activeAnomalyBadge, kind)
        }
    }

    func testBadgeSurvivesLanguageSwitchAndCanBeRemovedWithoutChangingReceipts() throws {
        var profile = OracleProfile()
        profile.addToHistory(receipt(.fateRefund))
        profile = try reload(profile)
        let history = profile.history
        XCTAssertTrue(profile.setAnomalyBadge(.fateRefund))
        XCTAssertFalse(profile.setAnomalyBadge(.classified))
        profile.settings.selectedLanguage = .english
        profile = try reload(profile)
        XCTAssertEqual(profile.activeAnomalyBadge, .fateRefund)
        XCTAssertEqual(profile.history, history)
        XCTAssertTrue(profile.setAnomalyBadge(nil))
        let restored = try reload(profile)
        XCTAssertNil(restored.activeAnomalyBadge)
        XCTAssertEqual(restored.discoveredAnomalyCount, 1)
        XCTAssertEqual(restored.history, history)
    }

    func testUnknownOrLockedBadgeDoesNotBreakDecodingOrEquipItself() throws {
        var profile = OracleProfile()
        profile.addToHistory(receipt(.regular))
        let data = try JSONEncoder().encode(profile)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertNil(json["anomalyBadgeID"])
        for invalidID in ["futureVersion", "regular", "classified"] {
            json["anomalyBadgeID"] = invalidID
            let invalidData = try JSONSerialization.data(withJSONObject: json)
            var restored = try reload(JSONDecoder().decode(OracleProfile.self, from: invalidData))
            XCTAssertNil(restored.activeAnomalyBadge)
            XCTAssertEqual(restored.history, profile.history)
            restored.anomalies["classified"] = AnomalyProgress(count: 1)
            XCTAssertNil(restored.activeAnomalyBadge)
        }
    }

    func testArchiveBackfillsMissingStatsOnceAndUsesRealFindDate() throws {
        var profile = OracleProfile()
        let older = receipt(.future)
        var newest = receipt(.future)
        newest.createdAt = older.createdAt.addingTimeInterval(3600)
        newest.dateText = "31.12.2099 23:59"
        newest.isFavorite = true
        newest.canceledItemIDs = [newest.items[0].id]
        profile.history = [receipt(.regular), newest, older, older]
        let restored = try reload(profile)
        let date = ReceiptDates.receiptDate(newest.createdAt, language: newest.receiptLanguage)
        XCTAssertEqual(restored.anomaly(for: .future), AnomalyProgress(count: 2, lastDate: date))
        XCTAssertEqual(restored.rareReceiptCount, 2)
        XCTAssertEqual(restored.latestReceipt(for: .future), newest)
        XCTAssertNil(restored.latestReceipt(for: .regular))
        XCTAssertNil(restored.activeAnomalyBadge)
        XCTAssertEqual(try reload(restored), restored)
    }

    func testLifetimeFindsOutlivingArchiveRemainUnlockedWithOriginalDates() throws {
        var profile = OracleProfile()
        profile.addToHistory(receipt(.serviceDocument))
        profile.anomalies["serviceDocument"] = AnomalyProgress(count: 19, lastDate: "01.01.2025 10:00")
        profile.anomalies["paymentDeclined"] = AnomalyProgress(count: 12, lastDate: "02.01.2025 10:00")
        profile.rareReceiptCount = 31
        var restored = try reload(profile)
        XCTAssertEqual(restored, profile)
        XCTAssertEqual(restored.discoveredAnomalyCount, 2)
        XCTAssertNil(restored.latestReceipt(for: .paymentDeclined))
        XCTAssertTrue(restored.setAnomalyBadge(.paymentDeclined))
    }

    func testGenerationAndArchivingDoNotCountSameFindTwice() throws {
        struct RareRandom: OracleRandomSource {
            mutating func nextInt(upperBound: Int) -> Int { 0 }
        }
        var profile = OracleProfile()
        var random = RareRandom()
        let generator = ReceiptGenerator(content: .fallback)
        let find = generator.generate(daily: true, profile: &profile, random: &random)
        XCTAssertTrue(find.kind.isRare)
        XCTAssertTrue(profile.setAnomalyBadge(find.kind))
        profile.addToHistory(find)
        profile.addToHistory(find)
        let restored = try reload(profile)
        XCTAssertEqual(restored.anomaly(for: find.kind).count, 1)
        XCTAssertEqual(restored, profile)
    }

    func testClearingCollectionDropsBadgeAndCountsWithoutTouchingPreferences() throws {
        var profile = OracleProfile()
        profile.settings.selectedLanguage = .ukrainian
        profile.themeScores["gaming"] = 5
        profile.addToHistory(receipt(.classified))
        profile = try reload(profile)
        XCTAssertTrue(profile.setAnomalyBadge(.classified))
        profile.history = []
        profile.clearAnomalyCollection()
        var restored = try reload(profile)
        XCTAssertEqual(restored.discoveredAnomalyCount, 0)
        XCTAssertEqual(restored.rareReceiptCount, 0)
        XCTAssertNil(restored.activeAnomalyBadge)
        XCTAssertEqual(restored.settings.selectedLanguage, .ukrainian)
        XCTAssertEqual(restored.themeScores["gaming"], 5)
        restored.anomalies["classified"] = AnomalyProgress(count: 1)
        XCTAssertNil(restored.activeAnomalyBadge)
    }

    private func reload(_ profile: OracleProfile) throws -> OracleProfile {
        let suite = "AnomalyCollectionTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let repository = ProfileRepository(defaults: defaults)
        repository.save(profile)
        return repository.load()
    }

    private func receipt(_ kind: ReceiptKind) -> ReceiptDocument {
        ReceiptDocument(
            createdAt: Date(timeIntervalSince1970: 1_700_000_000), kind: kind, isDaily: false,
            shop: "Крамниця", cashier: "Касир", number: "1234", dateText: "14.11.2023 22:13",
            items: [ReceiptItem(displayName: "Кава", price: "0.00")],
            notices: [], total: "0.00", payment: nil, prediction: "Пауза.", footer: "Дякуємо.",
            language: .ukrainian
        )
    }
}

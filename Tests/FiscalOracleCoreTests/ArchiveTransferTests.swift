import CryptoKit
import Foundation
import XCTest
@testable import FiscalOracleCore

final class ArchiveTransferTests: XCTestCase {
    private func fixture(_ name: String = "android-archive") throws -> Data {
        let url = try XCTUnwrap(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
        return try Data(contentsOf: url)
    }

    private func updated(_ data: Data, _ edit: (inout [String: Any]) -> Void) throws -> Data {
        var root = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        edit(&root)
        return try JSONSerialization.data(withJSONObject: root)
    }

    private func restore(_ data: Data, into profile: OracleProfile = OracleProfile()) throws -> OracleProfile {
        try ArchiveTransfer(data: data, into: profile).merging(into: profile)
    }

    func testAndroidFilePreservesPaperAnnotationsStampsAndOriginalIssueDay() throws {
        let data = try fixture()
        let merged = try restore(data)
        XCTAssertEqual(merged.history.count, 3)
        let first = try XCTUnwrap(merged.history.first)
        XCTAssertEqual(first.items.map(\.displayName), ["Кава", "Кава"])
        XCTAssertEqual(first.storeImprint?.store, .hope)
        XCTAssertEqual(first.prediction, "Сьогодні буде затишно.")
        XCTAssertEqual(first.forecastOutcome, .almost)
        XCTAssertTrue(first.isFavorite)
        XCTAssertFalse(first.isCanceledLine(at: 6))
        XCTAssertTrue(first.isCanceledLine(at: 7))
        XCTAssertEqual(first.issueDay, "2000-02-29")
        XCTAssertEqual(merged.history[1].issueDay, "2000-03-01")
        XCTAssertTrue(merged.history[1].dateText.contains("2199"))
        XCTAssertTrue(merged.history[2].isRegisterAnswer)
        XCTAssertEqual(merged.history.map(\.language), [.ukrainian, .english, .russian])
        XCTAssertEqual(merged.activeAnomalyBadge, .future)
        XCTAssertEqual(merged.anomaly(for: .future).count, 3)
        let roundTrip = try ArchiveTransfer.export(merged)
        XCTAssertEqual(try JSONSerialization.jsonObject(with: roundTrip) as? NSDictionary,
                       try JSONSerialization.jsonObject(with: data) as? NSDictionary)
    }

    func testAndroidWishKeepsPrintedStampAndCanceledLineOnReexport() throws {
        let text = """
        Новорічна крамниця
        Чек бажань
        Касир: Сніжок
        ЧЕК № 1003 / БОНУС
        Дата: 31.12.2026 23:59
        ------------------------------
        1 x Мандарин удачі 0.00
        1 x Зірка для ялинки 0.00
        1 x Дванадцятий удар 0.00
        1 x Імбирний пряник 0.00
        ------------------------------
        РАЗОМ: одне заповітне бажання

        ПЕРЕДБАЧЕННЯ:
        Твоє бажання прийнято без черги.

        Загадай бажання та збережи чек.
        * Y-04 · З НОВИМ РОКОМ *
        Решта — жменя конфеті.
        """
        let id = SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
        let data = try updated(ArchiveTransfer.export(OracleProfile())) {
            $0["receipts"] = [["text": text, "id": id, "language": "uk", "day": "2026-12-31",
                               "role": "bonus", "kind": "regular", "favorite": true, "canceledLines": [8]] as [String: Any]]
        }
        let profile = try restore(data)
        let wish = try XCTUnwrap(profile.history.first)
        XCTAssertTrue(wish.isWishReceipt)
        XCTAssertTrue(wish.isCanceledLine(at: 8))
        XCTAssertEqual(wish.cardContent(for: .forecast)?.storeImprint?.stamp, "* Y-04 · З НОВИМ РОКОМ *")
        XCTAssertEqual(wish.prediction, "Твоє бажання прийнято без черги.")
        let exported = try ArchiveTransfer.export(profile)
        XCTAssertEqual(try JSONSerialization.jsonObject(with: exported) as? NSDictionary,
                       try JSONSerialization.jsonObject(with: data) as? NSDictionary)
    }

    func testNativeWishKeepsPrintedLanguageAndDesignAfterChangingShopsAndTransferring() throws {
        for language in AppLanguage.allCases {
            var profile = OracleProfile()
            profile.settings.fateStore = .newYear
            profile.settings.selectedLanguage = language
            var random = SeededOracleRandom(seed: 1002)
            let generator = ReceiptGenerator(content: try .load(language: language), language: language)
            let wish = generator.generateWishReceipt(profile: &profile, random: &random)
            profile.addToHistory(wish)
            profile.settings.fateStore = .night
            profile.settings.selectedLanguage = language == .english ? .ukrainian : .english
            let saved = try JSONDecoder().decode(OracleProfile.self, from: JSONEncoder().encode(profile))
            let restored = try restore(ArchiveTransfer.export(saved))
            let paper = try XCTUnwrap(restored.history.first)
            XCTAssertTrue(paper.isWishReceipt)
            XCTAssertEqual(paper.receiptLanguage, language)
            XCTAssertEqual(paper.plainText, wish.plainText)
            XCTAssertEqual(paper.cardContent(for: .forecast)?.storeImprint, wish.storeImprint)
            XCTAssertEqual(paper.cardContent(for: .item(wish.items[0].id))?.storeImprint, wish.storeImprint)
        }
    }

    func testIOSFileReturnedByAndroidRetainsItsNativeDocumentAndIdentity() throws {
        let data = try fixture("ios-via-android")
        let restored = try restore(data)
        let receipt = try XCTUnwrap(restored.history.first)
        XCTAssertEqual(receipt.id.uuidString, "94864A7D-1CE6-4AE2-A465-D050C4CB9AC2")
        XCTAssertEqual(receipt.items.first?.id.uuidString, "A6E97F42-AF53-40F9-97A1-D715A984FC47")
        XCTAssertTrue(receipt.isCanceledLine(at: 6))
        XCTAssertTrue(receipt.isFavorite)
        XCTAssertEqual(receipt.forecastOutcome, .hit)
        XCTAssertEqual(receipt.storeImprint?.store, .hope)
        XCTAssertEqual(restored.history[1].kind, .future)
        XCTAssertEqual(restored.history[1].storeImprint?.store, .night)
        XCTAssertTrue(restored.history[2].isRegisterAnswer)
        XCTAssertEqual(restored.activeAnomalyBadge, .future)
        XCTAssertEqual(try restore(ArchiveTransfer.export(restored)).history, restored.history)
        XCTAssertEqual(try restore(data, into: restored), restored)
    }

    func testPreviewAndConflictsKeepLocalEditsDailyWidgetPreferencesAndBadge() throws {
        let data = try fixture()
        var local = try restore(data)
        local.history.removeLast(2)
        local.history[0].isFavorite = false
        local.lastDailyReceiptID = local.history[0].id
        local.lastDailyKey = local.history[0].issueDay
        local.settings.selectedLanguage = .english
        local.settings.fateStore = .bureau
        local.anomalies["classified"] = .init(count: 7, lastDate: "2025")
        local.setAnomalyBadge(.classified)
        let before = local
        let plan = try ArchiveTransfer(data: data, into: local)
        XCTAssertEqual(local, before)
        XCTAssertEqual(plan.added, 2)
        XCTAssertEqual(plan.conflicts, 1)
        XCTAssertEqual(plan.duplicates, 0)
        let merged = try plan.merging(into: local)
        XCTAssertEqual(merged.history.first, local.history.first)
        XCTAssertEqual(merged.settings, local.settings)
        XCTAssertEqual(merged.activeAnomalyBadge, .classified)
        XCTAssertEqual(merged.lastDailyKey, local.lastDailyKey)
        XCTAssertEqual(merged.lastDailyReceiptID, local.lastDailyReceiptID)
        let day = try XCTUnwrap(local.history.first?.issueDate(in: .current))
        XCTAssertEqual(merged.widgetSnapshot(at: day), local.widgetSnapshot(at: day))
        local.toggleFavorite(receiptID: local.history[0].id)
        XCTAssertThrowsError(try plan.merging(into: local))
        let repeatPlan = try ArchiveTransfer(data: data, into: merged)
        XCTAssertEqual(repeatPlan.duplicates, 2)
        XCTAssertEqual(repeatPlan.conflicts, 1)
        XCTAssertEqual(try repeatPlan.merging(into: merged), merged)
    }

    func testNewLocalEditsSurviveSaveAndReexportOfTextReceipts() throws {
        let suite = "transfer-tests-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let storage = ProfileRepository(defaults: defaults)
        var imported = try restore(fixture())
        let daily = imported.history[0]
        imported.toggleFavorite(receiptID: daily.id)
        imported.history[0].canceledItemIDs.insert(daily.items[0].id)
        XCTAssertTrue(imported.setForecastOutcome(.miss, for: daily.id))
        try storage.saveChecked(imported)
        XCTAssertEqual(storage.load(), imported)
        let file = try ArchiveTransfer.export(storage.load())
        let fresh = try restore(file)
        XCTAssertEqual(fresh.history[0].textLines, daily.textLines)
        XCTAssertTrue(fresh.history[0].isCanceledLine(at: 6))
        XCTAssertTrue(fresh.history[0].isCanceledLine(at: 7))
        XCTAssertFalse(fresh.history[0].isFavorite)
        XCTAssertEqual(fresh.history[0].forecastOutcome, .miss)
        XCTAssertEqual(try restore(file, into: imported), imported)
    }

    func testLegacyUnknownRoleAndMissingDateStayUnknown() throws {
        let text = "ЧЕК N1 / БУДУЩЕЕ\nДата: 20.10.2199\n1 x Кофе 0.00\n"
        let id = SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
        let file = try updated(ArchiveTransfer.export(OracleProfile())) {
            $0["receipts"] = [["text": text, "id": id, "role": "unknown", "kind": "future",
                               "favorite": false, "canceledLines": [2]] as [String: Any]]
        }
        let profile = try restore(file)
        let receipt = try XCTUnwrap(profile.history.first)
        XCTAssertNil(receipt.language)
        XCTAssertNil(receipt.issueDay)
        XCTAssertTrue(receipt.isCanceledLine(at: 2))
        XCTAssertFalse(receipt.canMarkForecast())
        XCTAssertEqual(receipt.textLines.joined(separator: "\n"), text)
        XCTAssertEqual(profile.anomaly(for: .future).lastDate, "")
        XCTAssertTrue(WeeklyReport(receipts: profile.history, containing: .distantPast).isEmpty)
        let restored = try restore(ArchiveTransfer.export(profile))
        XCTAssertNil(restored.history[0].issueDay)
        XCTAssertNil(restored.history[0].language)
    }

    func testDamagedForeignAndOversizedFilesDoNotApplyEvenTheFirstReceipt() throws {
        let source = try fixture()
        var profile = OracleProfile()
        profile.settings.selectedLanguage = .ukrainian
        let before = profile
        var failures = [Data(source.dropLast(10)), Data(repeating: 32, count: ArchiveTransfer.byteLimit + 1),
                        Data("plain text".utf8), Data([255, 0])]
        for (key, value) in ["format": "foreign", "version": 2, "badge": "classified",
                             "anomalies": ["future": ["count": -1, "lastDate": ""]]] as [String: Any] {
            failures.append(try updated(source) { $0[key] = value })
        }
        for (key, value) in ["id": "bad", "text": "changed", "role": "bad", "outcome": "hit",
                             "day": "2023-02-29", "favorite": 1, "language": "pl",
                             "canceledLines": [0], "kind": "wrong"] as [String: Any] {
            failures.append(try updated(source) { root in
                var rows = root["receipts"] as! [[String: Any]]
                rows[2][key] = value
                root["receipts"] = rows
            })
        }
        for data in failures {
            XCTAssertThrowsError(try ArchiveTransfer(data: data, into: profile))
            XCTAssertEqual(profile, before)
        }
    }

    func testNativeDayFromAnotherTimeZoneSurvivesRepeatAndReexport() throws {
        var original = OracleProfile()
        var receipt = FateStore.hope.preview(language: .english)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        receipt.createdAt = try XCTUnwrap(utc.date(from: DateComponents(year: 2026, month: 6, day: 1, hour: 23)))
        let foreignDay = receipt.issueDay == "2026-06-01" ? "2026-06-02" : "2026-06-01"
        original.history = [receipt]
        let file = try updated(ArchiveTransfer.export(original)) { root in
            var rows = root["receipts"] as! [[String: Any]]
            rows[0]["day"] = foreignDay
            root["receipts"] = rows
        }
        let imported = try restore(file)
        let second = try ArchiveTransfer(data: file, into: imported)
        XCTAssertEqual(second.duplicates, 1)
        XCTAssertEqual(second.conflicts, 0)
        let again = try restore(ArchiveTransfer.export(imported))
        XCTAssertEqual(again.history.first?.issueDay, foreignDay)
        XCTAssertEqual(again.history.first?.createdAt, receipt.createdAt)
    }

    func testExportIsAllowlistedAndOldNativeReceiptsNeedNoMigration() throws {
        var profile = OracleProfile()
        profile.recentItems = ["DO-NOT-EXPORT"]
        profile.settings.selectedLanguage = .ukrainian
        var legacy = FateStore.classic.preview(language: .russian)
        legacy.language = nil
        profile.history = [legacy]
        let file = try ArchiveTransfer.export(profile)
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: file) as? [String: Any])
        XCTAssertEqual(Set(root.keys), ["version", "format", "receipts", "anomalies"])
        XCTAssertFalse(String(decoding: file, as: UTF8.self).contains("DO-NOT-EXPORT"))
        XCTAssertEqual(try restore(file).history, [legacy])
    }
}

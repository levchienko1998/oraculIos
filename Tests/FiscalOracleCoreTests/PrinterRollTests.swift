import XCTest
@testable import FiscalOracleCore

final class PrinterRollTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_791_536_400)
    private var today: String { ReceiptDates.dayKey(now) }
    private let generator = ReceiptGenerator(content: .fallback(for: .ukrainian), language: .ukrainian)

    func testRestartRestoresBonusWithEditsAndKeepsDailyForWidget() throws {
        let suite = "RollTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let repository = ProfileRepository(defaults: defaults)
        var profile = OracleProfile()
        var random = SeededOracleRandom(seed: 42)
        let daily = generator.generate(daily: true, profile: &profile, now: now, random: &random)
        profile.recordPrint(daily)
        var bonus = generator.generate(daily: false, profile: &profile, now: now, random: &random)
        profile.recordPrint(bonus)
        bonus.canceledItemIDs = [try XCTUnwrap(bonus.items.first).id]
        bonus.isFavorite = true
        profile.updateReceipt(bonus)
        try repository.saveChecked(profile)

        var restored = repository.load()
        XCTAssertEqual(restored.lastPrintedReceipt(for: today), bonus)
        XCTAssertEqual(restored.dailyReceipt(for: today), daily)
        XCTAssertEqual(restored.widgetSnapshot(at: now).prediction, daily.prediction)
        XCTAssertNil(restored.lastPrintedReceipt(for: ReceiptDates.dayKey(now.addingTimeInterval(86_400))))
        restored.detachPaper()
        try repository.saveChecked(restored)
        XCTAssertEqual(repository.load().lastPrintedReceipt(for: today), daily)
        XCTAssertEqual(repository.load().history, [bonus, daily])
    }

    func testAnswerBeforeDailyPrintSurvivesAndNeverUsesDailySlot() throws {
        var profile = OracleProfile()
        var random = SeededOracleRandom(seed: 83)
        let answer = generator.generateAnswer(profile: profile, now: now, random: &random)
        profile.recordPrint(answer)
        XCTAssertEqual(profile.lastPrintedReceipt(for: today), answer)
        XCTAssertNil(profile.dailyReceipt(for: today))
        XCTAssertNil(profile.widgetSnapshot(at: now).prediction)
        profile.detachPaper()
        XCTAssertNil(profile.lastPrintedReceipt(for: today))
        XCTAssertEqual(profile.history, [answer])

        profile.recordPrint(answer)
        let daily = generator.generate(daily: true, profile: &profile, now: now, random: &random)
        profile.recordPrint(daily)
        XCTAssertEqual(profile.lastPrintedReceipt(for: today), daily)
    }

    func testArchiveImportDoesNotMoveRollOrTransferItsPosition() throws {
        var profile = OracleProfile()
        var random = SeededOracleRandom(seed: 5)
        let bonus = generator.generate(daily: false, profile: &profile, now: now, random: &random)
        profile.recordPrint(bonus)
        let file = try ArchiveTransfer.export(profile)
        let empty = OracleProfile()
        let imported = try ArchiveTransfer(data: file, into: empty).merging(into: empty)
        XCTAssertNil(imported.lastPrintedReceipt(for: today))
        XCTAssertEqual(imported.history.first?.id, bonus.id)
        let answer = generator.generateAnswer(profile: profile, now: now, random: &random)
        var local = OracleProfile()
        local.recordPrint(answer)
        let merged = try ArchiveTransfer(data: file, into: local).merging(into: local)
        XCTAssertEqual(merged.lastPrintedReceipt(for: today), answer)
    }
}

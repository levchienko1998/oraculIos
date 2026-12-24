import XCTest
@testable import FiscalOracleCore

final class WidgetAppearanceTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 0)

    func testLegacySettingsAndSnapshotsUseOpaqueClassicStyle() throws {
        let settings = try JSONDecoder().decode(TerminalSettings.self, from: Data(
            #"{"vibrationEnabled":true,"showOffers":false,"reduceMotion":false,"printSpeed":"normal"}"#.utf8
        ))
        let snapshot = try JSONDecoder().decode(WidgetSnapshot.self, from: Data(
            #"{"language":"english","dayKey":"1970-01-01","prediction":"Hello"}"#.utf8
        ))
        let entry = WidgetSnapshot.Entry(date: now, snapshot: snapshot, calendar: .fixedClock)
        XCTAssertEqual(entry.prediction, "Hello")
        XCTAssertEqual(entry.appearance, settings.widgetAppearance)
        XCTAssertEqual(entry.appearance.palette, .classic)
        XCTAssertEqual(entry.appearance.opacity, 100)
    }

    func testAppearanceUpdatesWithoutPrintingAndSurvivesMidnight() throws {
        var profile = OracleProfile()
        for palette in WidgetAppearance.Palette.allCases {
            for opacity in WidgetAppearance.opacitySteps {
                profile.settings.widgetAppearance.palette = palette
                profile.settings.widgetAppearance.opacity = opacity
                let settingsData = try JSONEncoder().encode(profile.settings)
                profile.settings = try JSONDecoder().decode(TerminalSettings.self, from: settingsData)
                let snapshot = profile.widgetSnapshot(at: now, calendar: .fixedClock)
                let data = try JSONEncoder().encode(snapshot)
                let loaded = try JSONDecoder().decode(WidgetSnapshot.self, from: data)
                let tomorrow = WidgetSnapshot.nextMidnight(after: now, calendar: .fixedClock)
                let entry = WidgetSnapshot.Entry(date: tomorrow, snapshot: loaded, calendar: .fixedClock)
                XCTAssertEqual(entry.appearance.palette, palette)
                XCTAssertEqual(entry.appearance.opacity, opacity)
                XCTAssertNil(entry.prediction)
                XCTAssertNil(entry.dateLabel)
            }
        }
        profile.settings.widgetAppearance = WidgetAppearance()
        XCTAssertEqual(profile.widgetSnapshot(at: now, calendar: .fixedClock), .empty)
    }

    func testUnsupportedPaletteAndOpacityFallBackIndependently() throws {
        let unknownColor = try JSONDecoder().decode(WidgetAppearance.self, from: Data(
            #"{"paletteKey":"future","opacityPercent":0}"#.utf8
        ))
        XCTAssertEqual(unknownColor.palette, .classic)
        XCTAssertEqual(unknownColor.opacity, 0)
        let unknownOpacity = try JSONDecoder().decode(WidgetAppearance.self, from: Data(
            #"{"paletteKey":"lavender","opacityPercent":-1}"#.utf8
        ))
        XCTAssertEqual(unknownOpacity.palette, .lavender)
        XCTAssertEqual(unknownOpacity.opacity, 100)
    }
}

import XCTest
@testable import FiscalOracleCore

final class PrinterPolicyTests: XCTestCase {
    func testLegacySettingsKeepPrinterSoundOffAndOtherPreferencesUnchanged() throws {
        let data = Data(#"{"vibrationEnabled":false,"showOffers":true,"reduceMotion":true,"printSpeed":"slow","language":"english"}"#.utf8)
        let settings = try JSONDecoder().decode(TerminalSettings.self, from: data)

        XCTAssertNil(settings.printerSound)
        XCTAssertFalse(settings.printerSoundEnabled)
        XCTAssertFalse(settings.vibrationEnabled)
        XCTAssertTrue(settings.showOffers)
        XCTAssertTrue(settings.reduceMotion)
        XCTAssertEqual(settings.printSpeed, .slow)
        XCTAssertEqual(settings.selectedLanguage, .english)
    }

    func testPrinterSoundDefaultsOffAndRoundTripsBothChoices() throws {
        var profile = OracleProfile()
        XCTAssertFalse(profile.settings.printerSoundEnabled)

        for enabled in [true, false] {
            profile.settings.printerSoundEnabled = enabled
            let data = try JSONEncoder().encode(profile)
            let restored = try JSONDecoder().decode(OracleProfile.self, from: data)
            XCTAssertEqual(restored.settings.printerSoundEnabled, enabled)
            XCTAssertEqual(restored, profile)
        }
    }

    func testPrintingAnimationHonorsSystemAndLocalMotionSettingsAndInstantSpeed() {
        var settings = TerminalSettings()
        for speed in PrintSpeed.allCases {
            for localReduceMotion in [false, true] {
                for systemReduceMotion in [false, true] {
                    settings.printSpeed = speed
                    settings.reduceMotion = localReduceMotion
                    let expected = speed != .instant && !localReduceMotion && !systemReduceMotion
                    XCTAssertEqual(
                        settings.shouldAnimatePrinting(systemReduceMotion: systemReduceMotion),
                        expected,
                        "speed=\(speed), local=\(localReduceMotion), system=\(systemReduceMotion)"
                    )
                }
            }
        }
    }

    func testPrinterSoundRequiresOptInAndActiveApplication() {
        var settings = TerminalSettings()
        for enabled in [false, true] {
            settings.printerSoundEnabled = enabled
            for active in [false, true] {
                XCTAssertEqual(
                    settings.shouldPlayPrinterSound(isApplicationActive: active),
                    enabled && active
                )
            }
        }
    }

    func testHorizontalTearWorksInEitherDirectionAtThresholdOnlyWhenIdle() {
        for horizontal in [-100.0, -90.0, 90.0, 100.0] {
            XCTAssertTrue(PrinterInteraction.shouldTear(horizontal: horizontal, vertical: 0, isPrinting: false))
            XCTAssertFalse(PrinterInteraction.shouldTear(horizontal: horizontal, vertical: 0, isPrinting: true))
        }
        for horizontal in [-89.9, 0, 89.9] {
            XCTAssertFalse(PrinterInteraction.shouldTear(horizontal: horizontal, vertical: 0, isPrinting: false))
        }
    }

    func testTearDoesNotCompeteWithVerticalOrDiagonalScrolling() {
        for horizontal in [-90.0, 90.0] {
            for vertical in [-90.0, -60.0, 60.0, 90.0] {
                XCTAssertFalse(PrinterInteraction.shouldTear(
                    horizontal: horizontal, vertical: vertical, isPrinting: false
                ))
            }
            for vertical in [-59.9, 59.9] {
                XCTAssertTrue(PrinterInteraction.shouldTear(
                    horizontal: horizontal, vertical: vertical, isPrinting: false
                ))
            }
        }
    }
}

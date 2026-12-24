import XCTest
@testable import MessengerCompanion

final class AppLanguageTests: XCTestCase {
    func testLanguageChoice() {
        XCTAssertTrue(AppLanguage.isFrench(.french, preferred: ["en-US"]))
        XCTAssertFalse(AppLanguage.isFrench(.english, preferred: ["fr-FR"]))
        XCTAssertTrue(AppLanguage.isFrench(.system, preferred: ["fr-CA", "en"]))
        XCTAssertFalse(AppLanguage.isFrench(.system, preferred: ["de-DE", "fr"]))
        XCTAssertFalse(AppLanguage.isFrench(.system, preferred: []))
    }
}

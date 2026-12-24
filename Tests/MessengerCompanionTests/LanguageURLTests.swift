import XCTest
@testable import MessengerCompanion

final class LanguageURLTests: XCTestCase {
    func testHomeFollowsChosenLanguage() {
        XCTAssertEqual(MessengerURLs.home(for: .system), MessengerURLs.home)
        XCTAssertEqual(MessengerURLs.home(for: .english).query, "locale=en_US")
        XCTAssertEqual(MessengerURLs.home(for: .french).query, "locale=fr_FR")
        XCTAssertTrue(MessengerURLs.isMessenger(MessengerURLs.home(for: .english)))
    }
}

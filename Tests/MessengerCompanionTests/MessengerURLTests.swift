import XCTest
@testable import MessengerCompanion

final class MessengerURLTests: XCTestCase {
    func testMessengerPages() {
        for good in ["https://www.facebook.com/messages/", "https://www.facebook.com/messages/t/1",
                     "https://www.messenger.com/"] {
            XCTAssertTrue(MessengerURLs.isMessenger(URL(string: good)!), good)
        }
        for bad in ["https://www.facebook.com/", "https://www.facebook.com/login/",
                    "https://evil.com/messages/"] {
            XCTAssertFalse(MessengerURLs.isMessenger(URL(string: bad)!), bad)
        }
    }
}

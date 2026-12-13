import XCTest
import UserNotifications
@testable import MessengerCompanion

final class MessagePayloadTests: XCTestCase {
    func testValidPayload() {
        let payload = MessagePayload(body: ["sender": "Alex", "preview": "Salut", "group": "",
                                            "thread": "/messages/e2ee/t/123"])
        XCTAssertEqual(payload?.sender, "Alex")
        XCTAssertNil(payload?.group)
        XCTAssertEqual(payload?.threadPath, "/messages/e2ee/t/123")
    }

    func testRejectsEmptyOrWrongTypes() {
        XCTAssertNil(MessagePayload(body: ["sender": " ", "preview": "x"]))
        XCTAssertNil(MessagePayload(body: ["sender": "A", "preview": 3]))
    }

    func testLimitsAndControlCharacters() {
        let payload = MessagePayload(body: ["sender": "A\u{0}B", "preview": String(repeating: "x", count: 900)])
        XCTAssertEqual(payload?.sender, "A B")
        XCTAssertEqual(payload?.preview.count, MessagePayload.maxPreview)
    }

    func testThreadPathAndHost() {
        for bad in ["https://evil.com/t/1", "//evil.com/t/1", "/t/..", "/login", "/t/1?x=1"] {
            XCTAssertNil(MessagePayload.threadPath(bad), bad)
        }
        XCTAssertTrue(MessagePayload.isTrustedHost("www.facebook.com"))
        XCTAssertFalse(MessagePayload.isTrustedHost("facebook.com.evil.com"))
    }
}

@MainActor
final class NotificationDelegateTests: XCTestCase {
    /// Échoue si une signature ne correspond pas au protocole (méthode jamais appelée par macOS).
    func testDelegateMethodsAreVisibleToTheSystem() {
        for selector in ["userNotificationCenter:willPresentNotification:withCompletionHandler:",
                         "userNotificationCenter:didReceiveNotificationResponse:withCompletionHandler:"] {
            XCTAssertTrue(NotificationManager.shared.responds(to: NSSelectorFromString(selector)), selector)
        }
    }
}

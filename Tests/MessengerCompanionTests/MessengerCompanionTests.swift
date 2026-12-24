//
//  MessengerCompanionTests.swift
//  MessengerCompanion
//
//  Tests unitaires pour les composants de l'application.
//

import XCTest
@testable import MessengerCompanion

final class AppStateTests: XCTestCase {
    func testInitialState() {
        let state = AppState()
        XCTAssertFalse(state.isLoading)
        XCTAssertNil(state.currentURL)
        XCTAssertFalse(state.canGoBack)
        XCTAssertFalse(state.canGoForward)
        XCTAssertFalse(state.isMessengerLoaded)
        XCTAssertNil(state.errorMessage)
    }

    func testSetError() {
        let state = AppState()
        state.setError("Test error")
        XCTAssertEqual(state.errorMessage, "Test error")
        XCTAssertFalse(state.isMessengerLoaded)
    }

    func testResetError() {
        let state = AppState()
        state.setError("Test error")
        state.resetError()
        XCTAssertNil(state.errorMessage)
    }

    func testMessengerURL() {
        let state = AppState()
        let expected = URL(string: "https://www.facebook.com/messages/")!
        // The messengerURL is a private property, so we test the behavior indirectly
        XCTAssertTrue(state.messengerURL.absoluteString.hasPrefix("https://www.facebook.com/messages/"))
    }
}

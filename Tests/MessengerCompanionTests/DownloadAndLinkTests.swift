//
//  DownloadAndLinkTests.swift
//  MessengerCompanion
//
//  Tests des fonctions pures : routage des liens, pièces jointes, noms de fichiers.
//

import XCTest
@testable import MessengerCompanion

final class LinkRoutingTests: XCTestCase {
    private func decide(_ scheme: String?, host: String? = "example.com", click: Bool = true,
                        download: Bool = false, safari: Bool = true) -> LinkAction {
        LinkRouting.decide(scheme: scheme, host: host, isLinkActivated: click,
                           shouldPerformDownload: download, openLinksInSafari: safari)
    }

    func testClickedWebLinkOpensInSafariForAnyDomain() {
        for host in ["example.com", "www.facebook.com", "www.instagram.com", "www.messenger.com", "l.facebook.com", "youtu.be"] {
            XCTAssertEqual(decide("https", host: host), .openInSafari, host)
            XCTAssertEqual(decide("http", host: host), .openInSafari, host)
        }
    }

    func testPreferenceDisabledKeepsInternalNavigation() {
        XCTAssertEqual(decide("https", safari: false), .allow)
    }

    func testNonClickedNavigationsStayInternal() {
        XCTAssertEqual(decide("https", host: "www.facebook.com", click: false), .allow)
    }

    func testDownloadWinsOverSafari() {
        XCTAssertEqual(decide("https", download: true), .download)
        XCTAssertEqual(decide("blob", host: nil, click: false, download: true), .download)
    }

    func testAttachmentHostsAreDownloads() {
        XCTAssertEqual(decide("https", host: "scontent-cdg4-1.xx.fbcdn.net"), .download)
        XCTAssertEqual(decide("https", host: "cdn.fbsbx.com"), .download)
        XCTAssertEqual(decide("https", host: "notfbcdn.net"), .openInSafari)
    }

    func testSystemSchemes() {
        for scheme in ["mailto", "tel", "sms"] { XCTAssertEqual(decide(scheme, host: nil), .openWithSystem) }
    }

    func testDangerousSchemesNeverGoExternal() {
        for scheme in ["javascript", "data", "blob", "file", "about"] {
            XCTAssertEqual(decide(scheme, host: nil), .allow, scheme)
        }
    }

    func testResponsePolicy() {
        XCTAssertTrue(LinkRouting.shouldDownloadResponse(isAttachment: true, canShowMIMEType: true, statusCode: 200))
        XCTAssertTrue(LinkRouting.shouldDownloadResponse(isAttachment: false, canShowMIMEType: false, statusCode: 200))
        XCTAssertFalse(LinkRouting.shouldDownloadResponse(isAttachment: false, canShowMIMEType: true, statusCode: 200)) // PDF inline
        XCTAssertFalse(LinkRouting.shouldDownloadResponse(isAttachment: false, canShowMIMEType: false, statusCode: 404))
    }

    func testPreferenceDefaultAndStoredValues() {
        let suite = UserDefaults(suiteName: "mc.tests.linkrouting")!
        suite.removePersistentDomain(forName: "mc.tests.linkrouting")
        XCTAssertTrue(LinkRouting.openLinksInSafariPreference(suite))            // défaut = true (comme SettingsView)
        suite.set(false, forKey: LinkRouting.preferenceKey)
        XCTAssertFalse(LinkRouting.openLinksInSafariPreference(suite))
        suite.set(true, forKey: LinkRouting.preferenceKey)
        XCTAssertTrue(LinkRouting.openLinksInSafariPreference(suite))
        suite.removePersistentDomain(forName: "mc.tests.linkrouting")
    }
}

final class DownloadPathsTests: XCTestCase {
    func testContentDisposition() {
        XCTAssertTrue(DownloadPaths.isAttachment(disposition: "attachment"))
        XCTAssertTrue(DownloadPaths.isAttachment(disposition: "Attachment; filename=\"a.pdf\""))
        XCTAssertFalse(DownloadPaths.isAttachment(disposition: "inline; filename=a.pdf"))
        XCTAssertFalse(DownloadPaths.isAttachment(disposition: nil))
    }

    func testSanitize() {
        XCTAssertEqual(DownloadPaths.sanitize("../../etc/passwd"), "_.._etc_passwd")
        XCTAssertFalse(DownloadPaths.sanitize("../../etc/passwd").contains("/"))
        XCTAssertFalse(DownloadPaths.sanitize(".hidden").hasPrefix("."))
        XCTAssertEqual(DownloadPaths.sanitize("   "), "Téléchargement")
        XCTAssertEqual(DownloadPaths.sanitize("photo.jpg"), "photo.jpg")
        XCTAssertLessThanOrEqual(DownloadPaths.sanitize(String(repeating: "a", count: 400) + ".pdf").utf8.count, 200)
    }

    func testUniqueDestination() {
        let dir = URL(fileURLWithPath: "/tmp/mc-downloads", isDirectory: true)
        let taken: Set<String> = [dir.appendingPathComponent("a.pdf").path, dir.appendingPathComponent("a 2.pdf").path]
        let url = DownloadPaths.uniqueDestination(directory: dir, filename: "a.pdf", reserved: [], exists: { taken.contains($0) })
        XCTAssertEqual(url.lastPathComponent, "a 3.pdf")
        // Téléchargements simultanés : la destination réservée par un autre téléchargement est évitée.
        let url2 = DownloadPaths.uniqueDestination(directory: dir, filename: "b.png", reserved: [dir.appendingPathComponent("b.png").path], exists: { _ in false })
        XCTAssertEqual(url2.lastPathComponent, "b 2.png")
        let url3 = DownloadPaths.uniqueDestination(directory: dir, filename: "noext", reserved: [], exists: { $0.hasSuffix("noext") })
        XCTAssertEqual(url3.lastPathComponent, "noext 2")
    }

    func testProbeOnTemporaryDirectory() {
        XCTAssertEqual(DownloadPaths.probeDirectory(FileManager.default.temporaryDirectory), .granted)
        if case .granted = DownloadPaths.probeDirectory(URL(fileURLWithPath: "/nonexistent-mc-dir")) { XCTFail() }
    }
}

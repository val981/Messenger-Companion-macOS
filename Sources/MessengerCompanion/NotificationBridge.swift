//
//  NotificationBridge.swift
//  MessengerCompanion
//
//  Pont JavaScript -> Swift pour les notifications (WKScriptMessageHandler).
//  Journalisation : uniquement des codes et des compteurs, jamais de nom ni de texte.
//

import AppKit
import WebKit
import os

private let bridgeLog = OSLog(subsystem: "com.user.messengercompanion", category: "Notifications")

@MainActor
final class NotificationBridge: NSObject, WKScriptMessageHandler {
    static let shared = NotificationBridge()
    static let world = WKContentWorld.world(name: "mc.notifications")
    static let handlerName = "mcNotify"

    private weak var webView: WKWebView?
    // Garde-fou contre une boucle si Meta renvoie sans cesse vers le fil.
    private var feedReturns = 0
    private var lastFeedReturn: TimeInterval = 0

    /// À appeler AVANT la création du WKWebView. Handler et script partagent le même monde isolé.
    static func install(in configuration: WKWebViewConfiguration) {
        let controller = configuration.userContentController
        controller.add(shared, contentWorld: world, name: handlerName)
        controller.addUserScript(WKUserScript(source: MessageDetectionScript.source,
                                              injectionTime: .atDocumentEnd,
                                              forMainFrameOnly: true,
                                              in: world))
        // La page doit continuer à tourner quand la vue n'est pas visible.
        configuration.preferences.inactiveSchedulingPolicy = .none
    }

    func attach(_ webView: WKWebView) {
        self.webView = webView
    }

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        let origin = message.frameInfo.securityOrigin
        guard message.name == Self.handlerName,
              message.frameInfo.isMainFrame,
              origin.protocol == "https",
              MessagePayload.isTrustedHost(origin.host),
              let body = message.body as? [String: Any],
              let type = body["type"] as? String else {
            trace("bridge.rejected", "reason=originOrFormat")
            return
        }

        switch type {
        case "message":
            guard let payload = MessagePayload(body: body) else {
                trace("bridge.rejected", "reason=invalidPayload")
                return
            }
            trace("bridge.received", "type=message hasThread=\(payload.threadPath != nil ? 1 : 0)")
            NotificationManager.shared.present(payload)
        case "test":
            trace("bridge.received", "type=test")
            NotificationManager.shared.sendBridgeTestNotification()
        case "feed":
            returnFromFeed()
        case "unread":
            let count = (body["count"] as? NSNumber)?.intValue ?? 0
            trace("badge.received", "count=\(count)")
            NotificationManager.shared.setUnreadCount(count)
        case "diagnostic":
            guard let code = body["code"] as? String,
                  code.range(of: "^[a-z_]{1,40}$", options: .regularExpression) != nil else { return }
            let count = (body["count"] as? NSNumber)?.intValue ?? 0
            if code == "chat_list_not_found" || code == "row_text_not_found" {
                // Visible aussi en Release : Meta a probablement changé la structure de la page.
                Diag.event(bridgeLog, "detector.\(code)",
                           "count=\(count) hint=messengerDOMChanged", type: .error)
                NotificationManager.shared.detectorProblem = code
            } else {
                if code == "baseline" {
                    NotificationManager.shared.detectorProblem = nil
                    feedReturns = 0
                }
                trace("detector.\(code)", "count=\(count)")
            }
        default:
            trace("bridge.rejected", "reason=unknownType")
        }
    }

    /// La page affiche le fil Facebook au lieu de la messagerie : on y retourne (2 essais au plus).
    private func returnFromFeed() {
        let now = ProcessInfo.processInfo.systemUptime
        guard feedReturns < 2, now - lastFeedReturn > 15 else { return }
        feedReturns += 1
        lastFeedReturn = now
        trace("bridge.returnFromFeed", "attempt=\(feedReturns)")
        webView?.load(URLRequest(url: MessengerURLs.start))
    }

    /// Test 2 : événement synthétique émis par le JavaScript de la page.
    func runBridgeTest() {
        webView?.callAsyncJavaScript("window.__mcNotify.synthetic()", arguments: [:],
                                     in: nil, in: Self.world) { result in
            if case .failure = result {
                Diag.event(bridgeLog, "bridge.testFailed", "reason=scriptNotPresent", type: .error)
            }
        }
    }

    /// Clic sur une notification : ramène la fenêtre et ouvre la conversation.
    func openConversation(_ threadPath: String?) {
        NSApp.activate(ignoringOtherApps: true)
        guard let webView else { return }
        webView.window?.makeKeyAndOrderFront(nil)
        guard let path = MessagePayload.threadPath(threadPath),
              let current = webView.url,
              current.path != path else { return }
        webView.callAsyncJavaScript("return window.__mcNotify.open(path)", arguments: ["path": path],
                                    in: nil, in: Self.world) { [weak webView] result in
            if case .success(let value) = result, (value as? Bool) == true { return }
            guard let host = current.host, MessagePayload.isTrustedHost(host),
                  let url = URL(string: "https://\(host)\(path)") else { return }
            webView?.load(URLRequest(url: url))
        }
    }

    private func trace(_ name: String, _ fields: String) {
        #if DEBUG
        Diag.event(bridgeLog, name, fields)
        #endif
    }
}

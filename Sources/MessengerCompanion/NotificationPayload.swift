//
//  NotificationPayload.swift
//  MessengerCompanion
//
//  Validation des messages reçus du JavaScript (fonctions pures, testables).
//

import Foundation

struct MessagePayload: Equatable, Sendable {
    let sender: String
    let preview: String
    let group: String?
    let threadPath: String?

    static let maxSender = 100
    static let maxPreview = 300

    init?(body: [String: Any]) {
        guard let sender = Self.clean(body["sender"], limit: Self.maxSender),
              let preview = Self.clean(body["preview"], limit: Self.maxPreview) else { return nil }
        self.sender = sender
        self.preview = preview
        self.group = Self.clean(body["group"], limit: Self.maxSender)
        self.threadPath = Self.threadPath(body["thread"])
    }

    /// Chaîne sans caractères de contrôle, tronquée ; nil si vide ou d'un autre type.
    static func clean(_ value: Any?, limit: Int) -> String? {
        guard let string = value as? String else { return nil }
        let scalars = string.unicodeScalars.map { scalar -> Character in
            scalar.properties.generalCategory == .control ? " " : Character(scalar)
        }
        let trimmed = String(scalars).trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : String(trimmed.prefix(limit))
    }

    /// N'accepte qu'un chemin de conversation relatif (jamais d'URL complète).
    static func threadPath(_ value: Any?) -> String? {
        guard let path = value as? String,
              path.range(of: #"^/(messages/)?(e2ee/)?t/[A-Za-z0-9._-]{1,64}/?$"#,
                         options: .regularExpression) != nil,
              !path.contains("..") else { return nil }
        return path
    }

    static func isTrustedHost(_ host: String) -> Bool {
        ["www.facebook.com", "facebook.com", "www.messenger.com", "messenger.com"].contains(host.lowercased())
    }
}

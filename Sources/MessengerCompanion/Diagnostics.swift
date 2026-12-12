//
//  Diagnostics.swift
//  MessengerCompanion
//
//  Journalisation structurée, publique et filtrable.
//  Format : event=<nom> pid=<pid> <clé=valeur …>
//
//  Règles de confidentialité : on ne journalise JAMAIS de contenu de message,
//  d'identifiant de conversation, de cookie, de jeton, d'en-tête ni de corps de
//  requête. Seuls des noms d'hôtes, des codes d'erreur, des compteurs et des
//  identifiants techniques d'objets sont écrits.
//
//  Filtrage :
//    log stream --level debug --predicate 'subsystem == "com.user.messengercompanion"'
//    log stream --level debug --predicate 'subsystem == "com.user.messengercompanion" AND category == "Navigation"'
//

import Foundation
import os

enum Diag {
    static let pid = ProcessInfo.processInfo.processIdentifier

    /// Identifiant court (adresse de l'objet) pour corréler WebView / delegate / moniteur.
    static func id(_ object: AnyObject?) -> String {
        guard let object else { return "none" }
        return String(UInt(bitPattern: ObjectIdentifier(object)) & 0xFFFFFF, radix: 16)
    }

    /// Écrit un événement avec visibilité publique (pas de masquage <private>).
    static func event(_ log: OSLog, _ name: String, _ fields: String = "", type: OSLogType = .info) {
        os_log("%{public}@", log: log, type: type, "event=\(name) pid=\(pid) \(fields)")
    }
}

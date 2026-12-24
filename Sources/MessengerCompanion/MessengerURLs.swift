//
//  MessengerURLs.swift
//  MessengerCompanion
//
//  Adresse d'accueil de la messagerie. messenger.com redirige vers facebook.com/messages depuis
//  avril 2026 : l'application vise directement cette page.
//

import Foundation

enum MessengerURLs {
    static let home = URL(string: "https://www.facebook.com/messages/")!

    /// Page Facebook où se règle la langue du compte (elle prime sur celle de l'application).
    static let languageSettings = URL(string: "https://www.facebook.com/settings/?tab=language")!

    /// Accueil avec la langue demandée à Facebook par le paramètre « locale ».
    static func home(for choice: AppLanguage) -> URL {
        let locale: String
        switch choice {
        case .system: return home
        case .french: locale = "fr_FR"
        case .english: locale = "en_US"
        }
        var components = URLComponents(url: home, resolvingAgainstBaseURL: false)!
        components.queryItems = [URLQueryItem(name: "locale", value: locale)]
        return components.url!
    }

    static var start: URL { home(for: .current) }

    /// Vrai si l'adresse affiche la messagerie (et non le fil Facebook ou une page de connexion).
    static func isMessenger(_ url: URL) -> Bool {
        let host = url.host?.lowercased() ?? ""
        if host == "messenger.com" || host.hasSuffix(".messenger.com") { return true }
        guard host == "facebook.com" || host == "www.facebook.com" else { return false }
        return url.path == "/messages" || url.path.hasPrefix("/messages/")
    }
}

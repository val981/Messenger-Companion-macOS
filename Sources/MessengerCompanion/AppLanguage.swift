//
//  AppLanguage.swift
//  MessengerCompanion
//
//  Choix de la langue de l'application : système, français ou anglais.
//  Les traductions sont dans le code (tr) : aucun fichier de ressources à empaqueter.
//

import Foundation

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case french = "fr"
    case english = "en"

    static let key = "appLanguage"
    var id: String { rawValue }

    static var current: AppLanguage {
        AppLanguage(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .system
    }

    /// En mode « système », toute langue autre que le français donne l'anglais.
    static func isFrench(_ choice: AppLanguage, preferred: [String]) -> Bool {
        switch choice {
        case .french: return true
        case .english: return false
        case .system: return preferred.first?.lowercased().hasPrefix("fr") ?? false
        }
    }

    /// Préférence « AppleLanguages » de l'application : après relance, WebKit et les dialogues
    /// système suivent aussi le choix. En mode « système », la surcharge est retirée.
    func apply(to defaults: UserDefaults = .standard) {
        if self == .system {
            defaults.removeObject(forKey: "AppleLanguages")
        } else {
            defaults.set([rawValue], forKey: "AppleLanguages")
        }
    }
}

/// Texte d'interface dans la langue choisie.
func tr(_ french: String, _ english: String) -> String {
    let preferred = UserDefaults.standard.stringArray(forKey: "AppleLanguages") ?? Locale.preferredLanguages
    return AppLanguage.isFrench(AppLanguage.current, preferred: preferred) ? french : english
}

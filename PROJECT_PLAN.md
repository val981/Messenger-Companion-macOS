# Messenger Companion — Plan de Projet

## Vue d'ensemble

Application macOS native alternative au client Messenger desktop abandonné.

## Technologies

- **Langage**: Swift 6 (strict mode)
- **UI Framework**: SwiftUI
- **Web**: WebKit (WKWebView)
- **Gestion de projet**: Swift Package Manager
- **Cible**: macOS 14+ (Sonoma)
- **Architecture**: Apple Silicon (ARM64)

## Structure du projet

```
MessengerCompanion/
├── Package.swift                    # Configuration SPM
├── Sources/MessengerCompanion/
│   ├── MessengerCompanionApp.swift  # Point d'entrée (@main)
│   ├── AppState.swift               # État global et gestion de navigation
│   ├── ContentView.swift            # Vue principale
│   ├── WebViewContainer.swift       # Wrapper WKWebView pour SwiftUI
│   ├── SettingsView.swift           # Préférences utilisateur
│   ├── CustomWindow.swift           # Personnalisation de fenêtre
│   └── StatusBar.swift              # Barre d'état
├── Tests/MessengerCompanionTests/
│   └── MessengerCompanionTests.swift # Tests unitaires
├── Resources/                       # Ressources (icône, images)
├── build_app.sh                     # Script de compilation
└── Documentation...
```

## Fonctionnalités implémentées

### Priorité 1 — Authentification et chargement
- [x] Chargement de messenger.com via WKWebView
- [x] Stockage persistant des données WebKit
- [x] Session conservée entre les lancements
- [x] Connexion Meta complète (identifiant, mot de passe, 2FA, PIN)
- [x] Fallback Safari siWKWebView est bloqué

### Priorité 2 — Interface macOS native
- [x] Fenêtre native macOS
- [x] Barre de titre personnalisée (hiddenTitleBar)
- [x] Barre d'outils avec commandes macOS
- [x] Support clair/sombre
- [x] Fenêtre redimensionnable (700x500 min)
- [x] Icône SF Symbols

### Priorité 3 — Navigation
- [x] Navigation précédente / suivante
- [x] Actualisation
- [x] Gestion des liens externes (ouverture dans Safari)
- [x] Indicateur de chargement
- [x] Gestion des erreurs réseau

### Priorité 4 — Persistance et préférences
- [x] Cookies et sessions WebKit persistants
- [x] Préférences utilisateur (UserDefaults)
- [x] Restauration de l'état de la fenêtre

### Priorité 5 — Sécurité
- [x] Aucune interception de formulaire de connexion
- [x] Aucun stockage d'identifiants
- [x] Aucune extraction de cookies/tokens
- [x] Aucune télémétrie
- [x] Aucune connexion à un serveur externe

## Limitations connues

Voir [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md).

## Plan de tests

Voir [TEST_PLAN.md](TEST_PLAN.md).

# Notes de version — Messenger Companion 2.3.1

## Fonctionnalités

- Application macOS native Swift / SwiftUI / AppKit avec WKWebView.
- Fenêtre dédiée Messenger avec intégration macOS (menu, icône, notifications).
- **Téléchargements de photos et documents** via le bouton intégré Messenger.
  Les fichiers sont enregistrés dans le dossier `~/Downloads`.
- Gestion des collisions de noms (`(1)`, `(2)`, etc.).
- Ouverture des liens HTTP/HTTPS dans Safari (configurable).
- Support du microphone pour les messages vocaux.

## Corrections dans cette version

- Système de téléchargement réécrit avec `WKDownload` et `WKDownloadDelegate`.
- Routage des liens Messenger (fbcdn.net, fbsbx.com) traité comme téléchargement.
- Gestion des réponses `Content-Disposition: attachment`.
- Ajout de `NSDownloadsFolderUsageDescription` dans le plist.
- Menu contextuel réécrit via pont JavaScript isolé (`WKContentWorld`).
- `DownloadCoordinator` singleton conservant les téléchargements actifs.

## Limitations connues

- Le téléchargement par **clic droit** (menu contextuel natif « Télécharger l'image » ou « Télécharger le fichier lié ») peut ne pas fonctionner dans certaines configurations.
- L'application n'est pas notarized par Apple (signature ad hoc uniquement).
- L'application n'est pas sandboxée (intentionnel).

## Compatibilité

- macOS 14.0 (Sonoma) ou ultérieur
- Architecture Apple Silicon (arm64)

## Installation

1. Monter le fichier `.dmg`.
2. Glisser `Messenger Companion.app` dans le dossier `Applications`.
3. Ejecter le DMG.
4. Lancer l'application.

Si macOS affiche un avertissement de sécurité au premier lancement :

    xattr -dr com.apple.quarantine "/Applications/Messenger Companion.app"

Cette commande ne désactive pas Gatekeeper.

---

*Application tierce indépendante. Non affiliée à Meta Platforms, Inc.*
*© 2026 Messenger Companion. Tous droits réservés.*

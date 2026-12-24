# Notes de version — Messenger Companion 2.5.0

## Nouveautés

- Notifications macOS natives (nom de l'expéditeur, aperçu, son, regroupement par conversation).
- Badge sur l'icône du Dock : nombre de conversations non lues.
- Pièces jointes : le sélecteur de fichiers s'ouvre de nouveau.
- Messagerie seule : la barre Facebook est masquée sur les pages de messages.
- Choix de la langue de l'application (système, français, anglais).
- Fenêtre de réglages refaite (⌘,).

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
- Application signée (Developer ID) et notarisée par Apple.
- L'application n'est pas sandboxée (intentionnel).

## Compatibilité

- macOS 15.0 (Sequoia) ou ultérieur
- Architecture Apple Silicon (arm64)

## Installation

1. Monter le fichier `.dmg`.
2. Glisser `Messenger Companion.app` dans le dossier `Applications`.
3. Ejecter le DMG.
4. Lancer l'application.

L'application est notarisée par Apple : aucune manipulation n'est nécessaire au premier lancement.

## Vérification SHA-256

SHA-256 de `Messenger-Companion-2.5.0.dmg` :

`011fe21c660f9283b6807a751a60ee902ec44af2b5297f9131ba3080a063ac57`

Vérification : `shasum -a 256 Messenger-Companion-2.5.0.dmg`

---

*Application tierce indépendante. Non affiliée à Meta Platforms, Inc.*
*© 2026 Messenger Companion. Tous droits réservés.*

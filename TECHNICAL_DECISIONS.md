# Messenger Companion — Décisions Techniques

## Environnement

| Élément | Valeur | Justification |
|---|---|---|
| macOS | 27.2.1 | Version installée |
| Swift | 6.4.2 | Version installée |
| Xcode | 27.2 | Version installée |
| CPU | Apple Silicon (ARM64) | Machine cible |

## Décisions d'architecture

### 1. Swift Package Manager (SPM)
**Décision**: Utiliser SPM au lieu de Xcode project (.xcodeproj).
**Motif**: SPM est le standard moderne Apple. Le fichier `Package.swift` est portable et reproductible.
**Impact**: Le build se fait via `swift build` et le produit `.app` est généré automatiquement.

### 2. WKWebsiteDataStore.default()
**Décision**: Utiliser le store de données par défaut, pas de store éphémère.
**Motif**: Les cookies et données de session doivent persister entre les lancements.
**Impact**: L'utilisateur reste connecté après fermeture/redémarrage.

### 3. Chargement direct de messenger.com
**Décision**: Charger directement `https://www.messenger.com/` dans WKWebView.
**Motif**: C'est le seul moyen d'avoir le véritable service Messenger.
**Impact**: Toute l'authentification (2FA, PIN, etc.) se fait dans le WebView.

### 4. Pas d'extraction de tokens/cookies
**Décision**: Ne jamais lire ou stocker les cookies, tokens ou données de session.
**Motif**: Sécurité et respect de la vie privée de l'utilisateur.
**Impact**: L'application est un simple conteneur WebKit sans accès aux données d'authentification.

### 5. Fallback Safari
**Décision**: Si Meta bloque WKWebView, ouvrir dans Safari.
**Motif**: Certains flux d'authentification Meta peuvent ne pas fonctionner dans WebKit.
**Impact**: L'utilisateur a une sortie de secours documentée.

### 6. hiddenTitleBar + commandes
**Décision**: Utiliser `.windowStyle(.hiddenTitleBar)` avec des commandes macOS natives.
**Motif**: Expérience plus immersive, style类似 les apps modernes (Messages, Mail).
**Impact**: La navigation est dans les commandes du menu et les raccourcis clavier.

### 7. Pas de dépendances externes
**Décision**: Aucune bibliothèque tierce.
**Motif**: Réduire la surface d'attaque, simplifier la compilation.
**Impact**: L'application utilise uniquement les frameworks Apple.

## Limitations documentées

Voir [KNOWN_LIMITATIONS.md](KNOWN_LIMITATIONS.md).

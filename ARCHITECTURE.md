# Messenger Companion — Architecture

## Architecture générale

```
┌─────────────────────────────────────────────────┐
│                  SwiftUI App                      │
│  ┌───────────────────────────────────────────┐  │
│  │           MessengerCompanionApp           │  │
│  │  (@main, App lifecycle, Scene, Commands)  │  │
│  └───────────────────────────────────────────┘  │
│                      │                          │
│  ┌───────────────────────────────────────────┐  │
│  │              ContentView                  │  │
│  │  ┌─────────────────────────────────────┐  │  │
│  │  │           URLBarView                │  │  │
│  │  │  (status indicator + URL display)   │  │  │
│  │  └─────────────────────────────────────┘  │  │
│  │  ┌─────────────────────────────────────┐  │  │
│  │  │         WebViewContainer            │  │  │
│  │  │  ┌───────────────────────────────┐  │  │  │
│  │  │  │         WKWebView             │  │  │  │
│  │  │  │  (messenger.com)              │  │  │  │
│  │  │  │  (WKWebsiteDataStore.default) │  │  │  │
│  │  │  └───────────────────────────────┘  │  │  │
│  │  └─────────────────────────────────────┘  │  │
│  └───────────────────────────────────────────┘  │
└─────────────────────────────────────────────────┘
```

## Flux de données

```
User Action
    │
    ▼
ContentView (UI)
    │
    ▼
AppState (ViewModel)
    │
    ├── setWebView()  →  configure WKWebView
    ├── loadMessenger()  →  load URL
    ├── refresh()  →  reload
    ├── goBack()/goForward()  →  navigate
    │
    ▼
WKWebView (WebKit)
    │
    ├── WKNavigationDelegate (routing)
    ├── WKWebsiteDataStore (persistence)
    │
    ▼
messenger.com (Meta service)
```

## Composants

### MessengerCompanionApp
Point d'entrée de l'application. Configure le cycle de vie SwiftUI, les commandes macOS et les raccourcis clavier.

### AppState
ViewModel central. Gère :
- L'état de chargement et de navigation
- Les erreurs et leur affichage
- La connexion avec le WKWebView
- Les actions utilisateur (navigate, refresh, open in Safari)

### ContentView
Vue principale combinant la barre d'URL et le contenu Web.
Affiche soit le WebView, soit un écran de chargement, soit un écran d'erreur.

### WebViewContainer
Wrapper NSViewRepresentable pour intégrer WKWebView dans SwiftUI.
Configure le WKWebsiteDataStore persistant par défaut.

### SettingsView
Préférences utilisateur : gestion des données WebKit, options de navigation.

### WebViewNavigationDelegate
Délégué WKNavigationDelegate gérant :
- Les redirections (autoriser messenger.com)
- Les liens externes (ouvrir dans Safari)
- Les erreurs de chargement
- L'authentification TLS

## Décisions techniques clés

### 1. Stockage WebKit persistant
Nous utilisons `WKWebsiteDataStore.default()` qui conserve :
- Cookies
- Stockage local
- Cache

Cela permet de retrouver la session Messenger entre les lancements.

### 2. Pas de proxy, pas d'interception
L'application charge directement `https://www.messenger.com/`.
Aucun proxy, aucun intercepteur de requête, aucun traitement de cookies.

### 3. SwiftUI + WebKit
WKWebView intégré via `NSViewRepresentable`.
C'est l'approche recommandée par Apple pour intégrer du contenu Web dans SwiftUI.

### 4. Pas de backend
Toute la communication se fait directement avec les serveurs Meta.
Aucun serveur intermédiaire, aucune clé API, aucun compte créé.

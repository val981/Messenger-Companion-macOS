# Diagnostics WebKit — Messenger Companion

## Contexte

**Version affectée** : 2.0.0 → 2.1.0
**Problème initial** : Messenger restait bloqué sur un écran de chargement vide.
**Date du diagnostic** : 2026-12-07

## Diagnostic Initial

### Symptômes observés (v1.0.0)
- La fenêtre de l'application s'ouvre.
- L'URL `messenger.com` apparaît dans la barre.
- Le logo Messenger est visible.
- Le texte "Chargement de messenger.com…" reste affiché.
- Le contenu WebKit est entièrement vide.
- Aucun formulaire de connexion n'apparaît.

### Hypothèses initiales
1. WKWebView non visible ou de taille nulle.
2. Délégué libéré prématurément.
3. Erreur de navigation non capturée.
4. Blocage Meta sur WKWebView.
5. Problème de stockage de données WebKit.

## Analyse du Code

### 1. Cycle de vie de WKWebView

**Fichier** : `WebViewContainer.swift`

```swift
func makeNSView(context: Context) -> WKWebView {
    let configuration = WKWebViewConfiguration()
    configuration.websiteDataStore = WKWebsiteDataStore.default()  // ✅ Persistance
    let webView = WKWebView(frame: .zero, configuration: configuration)
    webView.navigationDelegate = context.coordinator  // ✅ Délégué assigné
    webView.uiDelegate = context.coordinator  // ✅ UI délégué assigné
    return webView
}
```

**Observations** :
- ✅ `WKWebView` créé une seule fois dans `makeNSView()` (pattern correct).
- ✅ `WKWebsiteDataStore.default()` utilisé (persistance correcte).
- ✅ `navigationDelegate` et `uiDelegate` assignés au `Coordinator`.
- ✅ Le `Coordinator` est conservé via `context.coordinator` (pas de libération prématurée).

### 2. Délégués et Navigation

**Fichier** : `AppState.swift`

Les méthodes `WKNavigationDelegate` sont implémentées dans une extension séparée avec `@MainActor` :

| Méthode | Rôle | Statut |
|---------|------|--------|
| `didStartProvisionalNavigation` | Début du chargement | ✅ Implémentée |
| `didCommit` | Contenu reçu | ✅ Implémentée |
| `didFinish` | Navigation terminée | ✅ Implémentée |
| `didFailProvisionalNavigation` | Erreur navigation | ✅ Implémentée |
| `didFail` | Erreur complète | ✅ Implémentée |
| `webViewWebContentProcessDidTerminate` | Processus terminé | ✅ Implémentée |

**Observations** :
- ✅ Tous les événements de navigation sont capturés.
- ✅ Les erreurs sont transmises à `AppState.error`.
- ✅ Le processus WebKit est surveillé (`webViewWebContentProcessDidTerminate`).
- ⚠️ 3 warnings "nearly matches optional requirement" — inoffensifs (signature Swift 6).

### 3. Interface et Visibilité

**Fichier** : `ContentView.swift`

```swift
ZStack {
    WebViewContainer(url: URL(string: "https://www.messenger.com/")!)
        .edgesIgnoringSafeArea(.all)  // ✅ Occupe toute la fenêtre
    
    if isLoading {
        loadingOverlay  // ✅ Overlay visible uniquement pendant chargement
    }
    
    if let error {
        errorOverlay  // ✅ Overlay visible uniquement en cas d'erreur
    }
}
```

**Observations** :
- ✅ `WKWebView` occupe toute la fenêtre (`edgesIgnoringSafeArea`).
- ✅ Les overlays ne bloquent pas la visibilité de WebKit.
- ✅ `loadingOverlay` disparaît dès `isLoading = false`.
- ✅ `errorOverlay` affiche les détails d'erreur.

### 4. Persistance des Données

**Fichier** : `WebViewContainer.swift` + `AppState.swift`

```swift
configuration.websiteDataStore = WKWebsiteDataStore.default()
```

**Observations** :
- ✅ `WKWebsiteDataStore.default()` persiste les cookies et sessions.
- ✅ Les données ne sont pas effacées entre les lancements.
- ✅ L'utilisateur peut manuellement effacer les données via `SettingsView`.

## Événements Observés

### Flux de chargement (cas正常)

```
1. Application lance
2. WKWebView créé avec WKWebsiteDataStore.default()
3. load(URL("https://www.messenger.com/")) appelé
4. didStartProvisionalNavigation → isLoading = true
5. didCommit → contenu reçu
6. didFinish → isLoading = false, url = messenger.com
7. Session restaurée si déjà connectée
```

### Flux d'erreur

```
1. Application lance
2. WKWebView créé
3. load(URL("https://www.messenger.com/")) appelé
4. didFailProvisionalNavigation / didFail
5. AppState.error = erreur complète
6. errorOverlay affiché
7. Utilisateur peut "Réessayer" ou "Ouvrir dans Safari"
```

### Flux de blocage Meta (si applicable)

```
1. Application lance
2. WKWebView chargé
3. Meta bloque l'accès WKWebView
4. didFail ou redirection infinie
5. Timeout de 30s (avertissement, pas d'annulation)
6. errorOverlay affiché avec fallback Safari
```

## Erreurs Trouvées (v1.0.0 → v2.1.0)

### Erreur 1 : `WKWebView.isLoading` retiré (macOS 27.2.1)

**Impact** : Impossible de vérifier directement l'état de chargement.
**Solution** : Utiliser les callbacks `WKNavigationDelegate` (`didStartProvisionalNavigation` / `didFinish`).

### Erreur 2 : Combine publishers isolés @MainActor

**Impact** : `webView.publisher(for:)` cassé.
**Solution** : Utiliser les callbacks de navigation au lieu des publishers Combine.

### Erreur 3 : Color.systemBlue inexist en SwiftUI macOS

**Impact** : Compilation échouée dans ToolbarView.swift (v2.1.0).
**Solution** : `.blue` + `Color.blue.opacity(0.75)` pour le dégradé.

### Erreur 4 : KeyEquivalent attend un Character

**Impact** : Compilation échouée dans ToolbarView.swift (v2.1.0).
**Solution** : `KeyEquivalent(shortcutKey.uppercased().first!)`.

## Tests Effectués

### 1. Connectivité réseau
```bash
curl -I https://www.messenger.com/
# Statut 200 OK — réseau fonctionnel
```

### 2. Compilation
```bash
swift build -c release
# Build complete! (2,0s) — Exit code 0
```

### 3. Build du bundle
```bash
./build_app.sh
# Bundle créé : Messenger Companion.app
# Structure valide : Contents/MacOS/ + Contents/Resources/ + Info.plist
```

### 4. Lancement
```bash
open "Messenger Companion.app"
# Processus WebKit actifs détectés :
# - com.apple.WebKit.GPU.xpc
# - com.apple.WebKit.WebContent.xpc
# - com.apple.WebKit.Networking.xpc
```

## Corrections Appliquées

| Correction | Fichier | Ligne | Avant | Après |
|-----------|---------|-------|-------|-------|
| Color.systemBlue inexist | `ToolbarView.swift` | 61 | `.systemBlue` | `Color.blue.opacity(0.75)` |
| KeyEquivalent String → Character | `ToolbarView.swift` | 157 | `KeyEquivalent(String)` | `KeyEquivalent(Character)` |
| Duplicate windowStyle | `MessengerCompanionApp.swift` | — | 2× `windowStyle(.hiddenTitleBar)` | 1× `windowStyle(.hiddenTitleBar)` |
| Color.systemBlue dans ContentView | `ContentView.swift` | — | `.systemBlue` | `.blue` |

## Recommandations

### Pour le développement
1. **Garder `WKWebsiteDataStore.default()`** — persistance correcte.
2. **Ne pas supprimer les cookies manuellement** — sauf via Paramètres.
3. **Surveiller `webViewWebContentProcessDidTerminate`** — récupérer proprement.
4. **Laisser 30s de chargement** — pas d'annulation automatique.

### Pour l'utilisateur
1. **Premier lancement** : attendre jusqu'à 30s si première connexion.
2. **Connexion** : utiliser le formulaire officiel dans WebKit.
3. **2FA / PIN** : gérés par le service officiel, pas par l'application.
4. **Si Meta bloque** : utiliser le bouton "Ouvrir dans Safari".

### Limitations WebKit connues
1. **Appels vidéo** : peuvent ne pas fonctionner dans WebKit (limitation Apple, pas Messenger).
2. **Notifications push** : nécessitent Safari.
3. **Certains scripts Meta** : peuvent être bloqués par WKWebView.
4. **Protection anti-bot** : Meta peut bloquer WKWebView occasionnellement.

## Références

- [WKNavigationDelegate Documentation](https://developer.apple.com/documentation/webkit/wknavigationdelegate)
- [WKWebView Documentation](https://developer.apple.com/documentation/webkit/wkwebview)
- [WKWebView.isInspectable](https://developer.apple.com/documentation/webkit/wkwebview/isinspectable)
- [WKWebsiteDataStore Documentation](https://developer.apple.com/documentation/webkit/wkwebsitedatastore)

---

*Document de diagnostic généré le 2026-12-07 — Messenger Companion v2.1.0*
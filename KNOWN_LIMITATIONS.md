# Messenger Companion — Limitations connues

## Limitations techniques

### 1. Authentification 2FA et PIN Messenger
La double authentification (SMS, application d'authentification) et le PIN Messenger à 6 chiffres **doivent être testés manuellement**.

**Procédure de test**:
1. Lancer l'application.
2. Si vous n'êtes pas connecté, cliquer sur "Se connecter".
3. Saisir vos identifiants Messenger normalement.
4. Suivre les étapes 2FA si activées (code SMS ou application).
5. Saisir le PIN Messenger à 6 chiffres si demandé.
6. Valider les appareils de confiance si demandé.

**Résultat attendu**: L'authentification complète se déroule dans le WebView.
**Statut**: Non testé automatiquement — nécessite un compte Messenger réel.

### 2. Blocage potentiel de Meta dans WKWebView
Meta peut bloquer certaines opérations dans WKWebView car ce n'est pas un navigateur complet.

**Signes de blocage**:
- Page de chargement infinie.
- Message d'erreur "This content can't be opened in WebView".
- Redirection vers un blocage Meta.

**Solution**: Cliquer sur "Ouvrir dans Safari" dans l'écran d'erreur.

### 3. Fonctionnalités Messenger non disponibles
Certaines fonctionnalités de Messenger peuvent ne pas fonctionner dans WKWebView :
- Appels vidéo (peut nécessiter des permissions WebRTC complexes)
- Partage de fichiers (peut être limité par les permissions WebView)
- Certaines animations Messenger

### 4. Performance WebKit
WKWebView est performant mais :
- Le premier chargement peut être lent (téléchargement du JS Messenger).
- Les conversations très chargées peuvent être lentes.
- Le rendu peut différer de Safari (pas de rendu GPU identique).

### 5. Notifications
Les notifications push Messenger ne sont pas supportées dans WKWebView.
L'utilisateur doit garder l'application ouverte pour recevoir les messages.

### 6. Stockage WebKit
Les données WebKit peuvent occuper de l'espace disque :
- Cookies: ~quelques Mo
- Cache: peut croître avec le temps
- Stockage local: variables Messenger

L'utilisateur peut effacer ces données dans les Préférences.

## Limitations de sécurité

### 7. Aucune protection contre les attaques par phishing dans le WebView
L'application ne vérifie pas si la page affichée est légitime.
C'est le rôle de l'utilisateur de vérifier l'URL.

### 8. Pas de chiffrement supplémentaire
Les données transitent en HTTPS via le vrai Messenger.
L'application n'ajoute pas de couche de chiffrement supplémentaire.

## Limitations connues du code

### 9. Tests unitaires limités
Les tests unitaires couvrent la logique de l'AppState mais pas l'intégration WebKit (qui nécessite un environnement macOS graphique).

### 10. Pas de gestion des mises à jour
L'application ne vérifie pas automatiquement les mises à jour.

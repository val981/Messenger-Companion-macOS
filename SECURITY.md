# Messenger Companion — Sécurité

## Principes de sécurité

### 1. Aucune interception d'authentification
L'application ne :
- Ne lit jamais les formulaires de connexion.
- Ne capture jamais les identifiants (email, mot de passe).
- Ne stocke jamais les codes 2FA.
- Ne récupère jamais le PIN Messenger.
- N'extrait jamais les cookies ou tokens de session.

### 2. Pas de stockage local de données sensibles
- Aucun mot de passe stocké dans UserDefaults.
- Aucun token sauvegardé dans le système de fichiers.
- Aucun fichier de log contenant des données personnelles.

### 3. Pas de communication externe
- Aucune requête HTTP vers un serveur tiers.
- Aucune télémétrie, aucun analytics.
- Aucune clé API externe.

### 4. Respect des mécanismes Meta
- L'authentification se fait dans le véritable Messenger.
- Le 2FA, le PIN, les validations SMS sont gérés par Meta.
- L'application ne contourne aucune protection.

### 5. Pas de désactivation TLS
- Les vérifications TLS sont actives.
- Les certificats sont validés normalement.
- Aucun certificat auto-signé n'est accepté.

### 6. Pas d'API non documentées
- Seules les API publiques Apple sont utilisées.
- Aucune API privée ou non documentée.
- Aucune inversion de binaire.

### 7. Isolation des données
- Les données Messenger restent dans le WKWebsiteDataStore de l'application.
- Elles ne sont pas accessibles par d'autres applications.
- Elles ne sont pas exportées.

## Vérification

Pour vérifier la sécurité de l'application :

1. **Outil de network**: Utiliser `netstat` ou `Little Snitch` pour vérifier qu'aucune connexion externe n'est établie en dehors de messenger.com.

2. **Outil de filesystem**: Vérifier que les seules données écrites sont dans le dossier `~/Library/Caches/` de l'application (cookies WebKit standard).

3. **Code review**: Le code source est disponible et peut être examiné.

4. **Sandbox**: L'application est sandboxée par défaut sur macOS.

## Checklist de sécurité

- [x] Pas d'interception de formulaires
- [x] Pas de stockage d'identifiants
- [x] Pas d'extraction de cookies/tokens
- [x] Pas de journalisation de données personnelles
- [x] Pas de contournement de protections Meta
- [x] TLS activé et validé
- [x] Pas d'API privées
- [x] Pas de serveur externe
- [x] Pas de télémétrie
- [x] Pas d'extensions ni de dépendances suspectes

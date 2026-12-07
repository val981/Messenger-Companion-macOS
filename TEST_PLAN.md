# Messenger Companion — Plan de Tests

## Tests unitaires (automatisés)

### AppStateTests
- `testInitialState`: Vérifier les valeurs par défaut.
- `testSetError`: Vérifier la définition d'une erreur.
- `testResetError`: Vérifier la réinitialisation d'une erreur.
- `testMessengerURL`: Vérifier l'URL de base.

**Exécution**: `swift test`

## Tests d'intégration (manuels requis)

### T1 — Chargement de Messenger
1. Lancer l'application.
2. Vérifier que `https://www.messenger.com/` se charge.
3. Vérifier que le contenu Messenger apparaît.
4. Vérifier que la barre d'état montre l'état de connexion.

**Résultat attendu**: La page d'accueil de Messenger s'affiche.

### T2 — Authentification (si non connecté)
1. Si non connecté, cliquer sur "Se connecter".
2. Saisir l'email/numéro de téléphone.
3. Saisir le mot de passe.
4. Compléter le 2FA (SMS ou app d'authentification) si activé.
5. Saisir le PIN Messenger à 6 chiffres si demandé.

**Résultat attendu**: L'utilisateur est connecté à son compte Messenger.

### T3 — Persistance de session
1. Se connecter à Messenger.
2. Fermer l'application.
3. Relancer l'application.
4. Vérifier que l'utilisateur est toujours connecté.

**Résultat attendu**: La session est conservée.

### T4 — Navigation
1. Naviguer vers une conversation.
2. Cliquer sur "Retour" (ou Cmd+[).
3. Vérifier que l'on revient à la liste des conversations.
4. Cliquer sur "Avant" (ou Cmd+]).
5. Vérifier que l'on revient à la conversation.

**Résultat attendu**: La navigation fonctionne normalement.

### T5 — Actualisation
1. Cliquer sur le bouton actualiser (ou Cmd+R).
2. Vérifier que la page se recharge.

**Résultat attendu**: La page se recharge.

### T6 — Fallback Safari
1. Simuler un échec de chargement (couper le réseau).
2. Vérifier que l'écran d'erreur apparaît.
3. Cliquer sur "Ouvrir dans Safari".
4. Vérifier que Safari s'ouvre sur messenger.com.

**Résultat attendu**: Safari s'ouvre avec Messenger.

### T7 — Liens externes
1. Cliquer sur un lien externe dans Messenger.
2. Vérifier que le lien s'ouvre dans Safari.

**Résultat attendu**: Les liens externes s'ouvrent dans Safari.

### T8 — Préférences
1. Ouvrir les Préférences (Cmd+,).
2. Vérifier l'affichage de l'espace utilisé par les données.
3. Cliquer sur "Effacer les données de navigation".
4. Vérifier que les données sont effacées.

**Résultat attendu**: Les données sont effacées correctement.

### T9 — Mode clair/sombre
1. Basculer entre les modes clair et sombre du système.
2. Vérifier que l'application suit le thème du système.

**Résultat attendu**: L'interface s'adapte au mode clair/sombre.

### T10 — Redimensionnement de fenêtre
1. Redimensionner la fenêtre.
2. Vérifier que le contenu se redimensionne correctement.
3. Vérifier les limites min (700x500).

**Résultat attendu**: La fenêtre se redimensionne correctement.

## Tests de sécurité

### S1 — Aucun stockage d'identifiants
1. Vérifier que le code ne contient aucune référence à `UserDefaults` pour les mots de passe.
2. Vérifier qu'aucun fichier de log ne contient de données sensibles.

### S2 — Pas d'extraction de cookies
1. Vérifier que le code ne lit jamais les cookies du WKWebsiteDataStore.
2. Vérifier qu'aucun token n'est stocké localement.

### S3 — Pas de communication externe
1. Utiliser un outil de monitoring réseau (`netstat`).
2. Vérifier que seules les connexions à `*.messenger.com` et `*.facebook.com` sont établies.

## Résultats attendus

| Test | Statut |
|---|---|
| T1 — Chargement | À tester manuellement |
| T2 — Authentification | À tester manuellement |
| T3 — Persistance | À tester manuellement |
| T4 — Navigation | À tester manuellement |
| T5 — Actualisation | À tester manuellement |
| T6 — Fallback Safari | À tester manuellement |
| T7 — Liens externes | À tester manuellement |
| T8 — Préférences | À tester manuellement |
| T9 — Mode clair/sombre | À tester manuellement |
| T10 — Redimensionnement | À tester manuellement |
| S1 — Sécurité identifiants | Vérifié par code review |
| S2 — Pas d'extraction cookies | Vérifié par code review |
| S3 — Pas de comms externe | À vérifier avec netstat |

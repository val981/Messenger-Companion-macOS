# Messenger Companion 2.3.1

**A native macOS window for Messenger — Apple Silicon only.**
**Une fenêtre macOS dédiée à Messenger — Apple Silicon uniquement.**

> **Compatibility / Compatibilité:** macOS Sequoia 15.0 or later · Apple Silicon (`arm64`) only. Intel Macs are not supported.
> macOS Sequoia 15.0 ou ultérieur · Apple Silicon (`arm64`) uniquement. Les Mac Intel ne sont pas pris en charge.

---

# Français

## Présentation

Messenger Companion est une application macOS indépendante qui affiche Messenger dans une fenêtre dédiée et s'intègre à certaines fonctionnalités de macOS. Elle utilise le site Messenger dans une vue WebKit ; ce n'est pas un client officiel de Meta.

**Version :** 2.3.1
**Configuration minimale :** macOS Sequoia 15.0
**Architecture :** Apple Silicon (`arm64`) uniquement — Mac équipés d'une puce Apple M.
**Mac Intel :** non pris en charge.

## Fonctionnalités

- Accès à Messenger dans une fenêtre macOS dédiée.
- Conservation de la session Messenger entre les lancements, via le stockage WebKit persistant.
- Envoi et réception de messages.
- Réponse à un message, modification et suppression des messages lorsque Messenger propose ces actions.
- Recherche dans les messages.
- Envoi de photos et de documents.
- Enregistrement et envoi de messages vocaux (accès au microphone requis).
- Notifications macOS, selon les autorisations accordées.
- Ouverture des liens Web HTTP/HTTPS dans Safari.
- Téléchargement d'une photo ou d'une pièce jointe avec le bouton de téléchargement fourni par Messenger.

Les fonctionnalités disponibles peuvent dépendre de l'interface et des services de Messenger, qui sont contrôlés par Meta.

## Installation

1. Téléchargez `Messenger-Companion-2.3.1.dmg` depuis la section **Releases** de ce dépôt GitHub.
2. (Recommandé) Vérifiez le fichier avec le checksum fourni dans `SHA256SUMS.txt` :

   ```bash
   shasum -a 256 Messenger-Companion-2.3.1.dmg
   ```

   Comparez la valeur obtenue à celle publiée dans `SHA256SUMS.txt`.
3. Ouvrez le DMG.
4. Faites glisser **Messenger Companion.app** dans le dossier **Applications**.
5. Éjectez le volume DMG, puis lancez Messenger Companion depuis **Applications**.
6. Connectez-vous à votre compte Messenger.

## Premier lancement et Gatekeeper

Cette version est signée **ad hoc** et n'est pas notarized par Apple. macOS peut donc afficher un avertissement indiquant que le développeur ne peut pas être vérifié ou que l'application n'a pas été vérifiée pour détecter les logiciels malveillants.

N'autorisez l'ouverture que si vous avez téléchargé le DMG depuis la publication officielle et vérifié son checksum.

Si macOS bloque l'ouverture :

1. Essayez d'ouvrir Messenger Companion une première fois depuis **Applications**.
2. Ouvrez **Réglages Système → Confidentialité et sécurité**.
3. Dans la section **Sécurité**, recherchez le message concernant Messenger Companion et choisissez **Ouvrir quand même** si cette option est proposée.
4. Confirmez à nouveau l'ouverture dans la boîte de dialogue macOS.

Les intitulés peuvent varier légèrement selon la version de macOS. Ne désactivez pas Gatekeeper globalement. Consultez également [les instructions d'Apple pour ouvrir des apps en toute sécurité](https://support.apple.com/fr-fr/102445).

## Autorisations macOS

Selon les fonctions utilisées, macOS peut demander une autorisation :

- **Téléchargements :** autorisez l'accès au dossier Téléchargements pour enregistrer les photos et documents téléchargés depuis Messenger.
- **Microphone :** autorisez l'accès si vous souhaitez enregistrer et envoyer des messages vocaux.
- **Notifications :** autorisez-les si vous souhaitez recevoir les notifications macOS.

Vous pouvez consulter les autorisations de l'application dans **Réglages Système → Confidentialité et sécurité**.

## Limitations et problèmes connus

Les points suivants sont connus dans la version 2.3.1. Certains dépendent du comportement de Messenger et de WebKit ; leur cause n'est pas toujours établie.

- **Téléchargement par clic droit :** les commandes du menu contextuel « Télécharger l'image » et « Télécharger le fichier lié » ne fonctionnent pas actuellement. Pour télécharger une photo ou une pièce jointe, utilisez le bouton de téléchargement intégré à Messenger.
- **Compatibilité Sequoia non testée sur matériel réel :** le bundle est configuré avec macOS 15.0 comme version minimale et a été compilé sur macOS 27.2.1 avec Xcode 27.2. Le fonctionnement sur un Mac exécutant réellement macOS Sequoia 15.x n'a pas encore été vérifié. Les retours des utilisateurs de Sequoia sont particulièrement bienvenus.
- **Chargement d'une conversation :** un problème intermittent a été observé où la liste et l'en-tête d'une conversation apparaissent, mais où le contenu des messages reste vide avec un indicateur de chargement. Le rechargement de Messenger peut parfois rétablir l'affichage. La cause n'est pas confirmée.
- **Lecture des messages vocaux :** certains messages vocaux peuvent s'interrompre avant leur fin dans l'interface Web sur macOS. Un comportement similaire a également été observé dans Safari ; la cause exacte n'est pas établie.
- **Appels vidéo :** les appels vidéo ne sont pas pris en charge dans cette version.
- **Dépendance à Messenger :** Messenger Companion utilise le service Web Messenger. Les changements apportés par Meta à son site, à ses API ou à ses règles peuvent affecter l'application sans préavis.
- **Signature et notarisation :** cette version n'est pas signée avec un certificat Developer ID et n'est pas notarized par Apple. Un avertissement Gatekeeper peut donc apparaître au premier lancement.

Si vous rencontrez un autre problème, veuillez ouvrir une issue GitHub en précisant votre version de macOS, le modèle de Mac (Apple Silicon), les étapes permettant de reproduire le problème et, si possible, les messages d'erreur non sensibles. **Ne publiez jamais de cookies, jetons de session, URL privées ou contenu de conversations.**

## Confidentialité et affiliation

Messenger Companion est un projet tiers indépendant. Il n'est ni développé, ni approuvé, ni pris en charge par Meta Platforms, Inc. Messenger et les marques associées appartiennent à leurs propriétaires respectifs.

La connexion et les données de session sont gérées par le site Messenger au moyen du stockage WebKit persistant de l'application. L'utilisation de Messenger reste soumise aux conditions et à la politique de confidentialité de Meta.

---

# English

## Overview

Messenger Companion is an independent macOS application that opens Messenger in a dedicated window and integrates with selected macOS features. It displays the Messenger website using WebKit; it is not an official Meta client.

**Version:** 2.3.1
**Minimum requirement:** macOS Sequoia 15.0
**Architecture:** Apple Silicon (`arm64`) only.
**Intel Macs:** not supported.

## Features

- Access Messenger from a dedicated macOS window.
- Persistent Messenger session between launches, using WebKit's persistent website data store.
- Send and receive messages.
- Reply to, edit, and delete messages where Messenger provides those actions.
- Search messages.
- Send photos and documents.
- Record and send voice messages (microphone access required).
- Native macOS notifications, subject to user permission.
- Open HTTP/HTTPS web links in Safari.
- Download a photo or attachment using Messenger's built-in download button.

Available features may depend on Messenger's interface and services, which are controlled by Meta.

## Installation

1. Download `Messenger-Companion-2.3.1.dmg` from this repository's **Releases** section.
2. (Recommended) Verify the DMG using the checksum in `SHA256SUMS.txt`:

   ```bash
   shasum -a 256 Messenger-Companion-2.3.1.dmg
   ```

   Compare the result with the value published in `SHA256SUMS.txt`.
3. Open the DMG.
4. Drag **Messenger Companion.app** into the **Applications** folder.
5. Eject the DMG, then launch Messenger Companion from **Applications**.
6. Sign in to your Messenger account.

## First launch and Gatekeeper

This release is **ad-hoc signed** and has not been notarized by Apple. macOS may therefore warn that the developer cannot be verified or that the app has not been checked for malicious software.

Only proceed if you downloaded the DMG from the official release and verified its checksum.

If macOS blocks the app:

1. Try to open Messenger Companion once from **Applications**.
2. Open **System Settings → Privacy & Security**.
3. In the **Security** section, find the message about Messenger Companion and select **Open Anyway**, if available.
4. Confirm the decision in the macOS dialog.

Wording may vary slightly between macOS versions. Do not disable Gatekeeper globally. See [Apple's instructions for safely opening apps](https://support.apple.com/en-us/102445).

## macOS permissions

Depending on which features you use, macOS may ask for permission:

- **Downloads:** allow access to the Downloads folder to save photos and documents from Messenger.
- **Microphone:** allow access if you want to record and send voice messages.
- **Notifications:** allow notifications if you want to receive macOS alerts.

You can review app permissions in **System Settings → Privacy & Security**.

## Known issues and limitations

The following issues are known in version 2.3.1. Some depend on Messenger and WebKit behaviour; their root cause has not always been established.

- **Right-click downloads:** the context-menu commands “Download Image” and “Download Linked File” are currently not working. To download a photo or attachment, use Messenger's built-in download button.
- **Sequoia runtime testing:** the app bundle is configured for macOS 15.0 minimum and was built on macOS 27.2.1 with Xcode 27.2. It has not yet been verified on a Mac actually running macOS Sequoia 15.x. Feedback from Sequoia users is especially welcome.
- **Intermittent conversation loading:** a conversation may occasionally show its list entry and header while the message area remains blank with a loading indicator. Reloading Messenger may restore the conversation. The root cause is not confirmed.
- **Voice-message playback:** some voice messages may stop before the end when played in the macOS web interface. Similar behaviour has also been observed in Safari; the exact cause is unknown.
- **Video calls:** video calls are not supported in this release.
- **Messenger dependency:** Messenger Companion relies on the Messenger website. Changes to Meta's website, APIs, or policies may affect the app without notice.
- **Signing and notarization:** this release is not signed with a Developer ID certificate and has not been notarized by Apple. A Gatekeeper warning may therefore appear on first launch.

For other issues, please open a GitHub issue and include your macOS version, Mac model (Apple Silicon), steps to reproduce, and any relevant non-sensitive error messages. **Never post cookies, session tokens, private URLs, or message content.**

## Privacy and affiliation

Messenger Companion is an independent third-party project. It is not developed, endorsed, or supported by Meta Platforms, Inc. Messenger and related trademarks belong to their respective owners.

Sign-in and session data are handled by the Messenger website through the app's persistent WebKit website data store. Use of Messenger remains subject to Meta's terms and privacy policy.

---

## Feedback / Retours

Feedback is especially welcome from users running macOS Sequoia 15.x on Apple Silicon. Please report compatibility issues and reproducible bugs through the project's GitHub Issues page.

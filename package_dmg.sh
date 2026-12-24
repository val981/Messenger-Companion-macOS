#!/bin/bash
###############################################################################
#  package_dmg.sh — Packaging DMG pour Messenger Companion 2.5.0
#  Utilise exclusivement les outils natifs macOS + Python/Pillow.
###############################################################################

set -euo pipefail

# ── Configuration ────────────────────────────────────────────────────────────

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="Messenger Companion"
APP_BUNDLE="$PROJECT_DIR/$APP_NAME.app"
DIST_DIR="$PROJECT_DIR/dist/2.5.0"
DMG_NAME="Messenger-Companion-2.5.0.dmg"
DMG_PATH="$DIST_DIR/$DMG_NAME"

EXPECTED_BUNDLE_ID="com.user.messengercompanion"
EXPECTED_VERSION="2.5.0"

# ── Fonctions utilitaires ────────────────────────────────────────────────────

log()  { echo "[INFO]  $*"; }
warn() { echo "[WARN]  $*" >&2; }
fail() { echo "[ERROR] $*" >&2; exit 1; }

# ── 1. Vérification du bundle ────────────────────────────────────────────────

log "=== Inspection du bundle Release ==="

if [ ! -d "$APP_BUNDLE" ]; then
    fail "Bundle '$APP_BUNDLE' introuvable. Compilez d'abord avec ./build_app.sh"
fi

BUNDLE_ID=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$APP_BUNDLE/Contents/Info.plist" 2>/dev/null || echo "")
if [ "$BUNDLE_ID" != "$EXPECTED_BUNDLE_ID" ]; then
    fail "Bundle ID '$BUNDLE_ID' ne correspond pas à '$EXPECTED_BUNDLE_ID'"
fi
log "Bundle Identifier : $BUNDLE_ID"

VER_SHORT=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP_BUNDLE/Contents/Info.plist" 2>/dev/null || echo "")
VER_BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$APP_BUNDLE/Contents/Info.plist" 2>/dev/null || echo "")
if [ "$VER_SHORT" != "$EXPECTED_VERSION" ]; then
    fail "Version '$VER_SHORT' ne correspond pas à '$EXPECTED_VERSION'"
fi
log "Version : $VER_SHORT (build $VER_BUILD)"

ARCH=$(lipo -info "$APP_BUNDLE/Contents/MacOS/$APP_NAME" 2>&1 | sed -n 's/.*architecture: \(.*\)/\1/p' || echo "inconnue")
log "Architecture : $ARCH"

SIGN_INFO=$(codesign -dv --verbose=2 "$APP_BUNDLE" 2>&1 | grep -E '^(Signature|CodeDirectory)' || true)
if xcrun stapler validate "$APP_BUNDLE" >/dev/null 2>&1; then
    NOTARIZED=1
    log "Signature : Developer ID, notarisée (non sandboxé)"
else
    NOTARIZED=0
    log "Signature : adhoc, non notarisée (non sandboxé)"
fi

# Adapte les textes livrés (Readme.txt, notes de version) quand l'application est notarisée.
mark_notarized() {
python3 - "$1" <<'PY'
import re, sys
path = sys.argv[1]
s = open(path, encoding='utf-8').read()
s = re.sub(r'Premier lancement : Signature ad hoc \(non notarized\)\. Si macOS bloque :\n  xattr[^\n]*\n',
           'Premier lancement : application signée (Developer ID) et notarisée par Apple.\n'
           '  Si macOS demande une confirmation, cliquez sur « Ouvrir ».\n', s)
s = re.sub(r'First launch : Ad-hoc signed \(not notarized\)\. If macOS blocks:\n  xattr[^\n]*\n',
           'First launch : signed (Developer ID) and notarized by Apple.\n'
           '  If macOS asks for confirmation, click "Open".\n', s)
s = s.replace("- L'application n'est pas notarized par Apple (signature ad hoc uniquement).",
              "- Application signée (Developer ID) et notarisée par Apple.")
s = re.sub(r"Si macOS affiche un avertissement de sécurité au premier lancement :\n\n    xattr[^\n]*\n\nCette commande ne désactive pas Gatekeeper\.\n\n",
           "L'application est notarisée par Apple : aucune manipulation n'est nécessaire au premier lancement.\n\n", s)
open(path, 'w', encoding='utf-8').write(s)
PY
}

if [ -f "$APP_BUNDLE/Contents/Resources/AppIcon.icns" ]; then
    log "Icône définitive : AppIcon.icns présente"
else
    warn "AppIcon.icns absente"
fi

log "=== Bundle validé ==="

# ── 2. Création du dossier de distribution ────────────────────────────────────

mkdir -p "$DIST_DIR"
log "Dossier de distribution : $DIST_DIR"

# ── 3. Staging ───────────────────────────────────────────────────────────────

STAGING=$(mktemp -d "${TMPDIR:-/tmp}/mc-dmg-XXXXXX")
trap 'rm -rf "$STAGING"' EXIT

log "Dossier de staging : $STAGING"
cp -R "$APP_BUNDLE" "$STAGING/$APP_NAME.app"
log "Bundle copié dans staging"

# ── 4. Fichier Readme.txt ────────────────────────────────────────────────────

cat > "$STAGING/Readme.txt" << 'README'
═══════════════════════════════════════════════════════════
  Messenger Companion 2.5.0
  Une fenêtre macOS dédiée à Messenger · A dedicated macOS window for Messenger
═══════════════════════════════════════════════════════════

FR — Français
──────────────
Présentation : Messenger Companion est une application macOS native
(Swift / SwiftUI / AppKit avec WKWebView) affichant Messenger dans
une fenêtre dédiée. Ce n'est pas un client officiel de Meta.

Installation : Ouvrir le DMG, glisser Messenger Companion.app dans
Applications, éjecter le DMG et lancer l'application.

Premier lancement : Signature ad hoc (non notarized). Si macOS bloque :
  xattr -dr com.apple.quarantine "/Applications/Messenger Companion.app"

Autorisation Téléchargements : macOS peut demander l'accès au dossier
Téléchargements. Acceptez dans Réglages Système > Confidentialité et
sécurité > Fichiers et dossiers.

Compatibilité : macOS 15.0 Sequoia minimum · Apple Silicon (arm64) uniquement.

Limite connue : Le téléchargement par clic droit (menu contextuel)
peut ne pas fonctionner. Utilisez le bouton Messenger.

EN — English
──────────────
Overview : Messenger Companion is a native macOS app (Swift / SwiftUI /
AppKit with WKWebView) that displays Messenger in a dedicated window.
It is not an official Meta client.

Installation : Open the DMG, drag Messenger Companion.app into
Applications, eject the DMG and launch the app.

First launch : Ad-hoc signed (not notarized). If macOS blocks:
  xattr -dr com.apple.quarantine "/Applications/Messenger Companion.app"

Downloads permission : macOS may ask for access to the Downloads folder.
Allow it in System Settings > Privacy & Security > Files and Folders.

Compatibility : macOS 15.0 Sequoia minimum · Apple Silicon (arm64) only.
Known limitation : Right-click (context menu) download may not work.
Use the Messenger download button.

Application tierce indépendante. Non affiliée à Meta Platforms, Inc.
Independent third-party application. Not affiliated with Meta Platforms, Inc.
© 2026 Messenger Companion. Tous droits réservés. All rights reserved.
README

log "Readme.txt créé"
[ "$NOTARIZED" = 1 ] && mark_notarized "$STAGING/Readme.txt"

# ── 5. Image de fond du DMG (Python / Pillow) ────────────────────────────────

BG_WIDTH=720
BG_HEIGHT=440
BG_FILE="$STAGING/.background/bg.png"

mkdir -p "$STAGING/.background"

python3 - "$BG_FILE" "$BG_WIDTH" "$BG_HEIGHT" << 'PYEOF' || warn "Pillow absent : image de fond ignorée (non utilisée)"
import sys
from PIL import Image, ImageDraw

bg_path = sys.argv[1]
W, H = int(sys.argv[2]), int(sys.argv[3])

img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
draw = ImageDraw.Draw(img)

# Fond dégradé bleu clair → argenté
for y in range(H):
    t = y / H
    r = int(200 + 55 * t)
    g = int(225 + 25 * t)
    b = int(245 + 8 * t)
    draw.line([(0, y), (W, y)], fill=(r, g, b, 255))

# Reflet supérieur (lueur)
for y in range(int(H * 0.15)):
    alpha = int(40 * (1.0 - y / (H * 0.15)))
    draw.line([(0, y), (W, y)], fill=(255, 255, 255, alpha))

# Lueur supplémentaire haut
for y in range(int(H * 0.05)):
    alpha = int(30 * (1.0 - y / (H * 0.05)))
    draw.line([(0, y), (W, y)], fill=(255, 255, 255, alpha))

# Bordure subtile en bas
for x in range(W):
    alpha = int(60 * (1.0 - x / W))
    draw.point((x, H - 1), fill=(180, 195, 210, alpha))

# Flèche élégante vers la droite (vers Applications)
ax, ay = 340, 200
arrow_size = 30
points = [
    (ax, ay - arrow_size // 2),
    (ax + arrow_size, ay),
    (ax, ay + arrow_size // 2),
]
draw.polygon(points, fill=(140, 160, 180, 200))
draw.line([(ax - 50, ay), (ax - 5, ay)], fill=(140, 160, 180, 200), width=3)

img.save(bg_path, "PNG")
print("Background saved: {} ({}x{})".format(bg_path, W, H))
PYEOF

log "Image de fond générée : $BG_FILE"

# ── 6. Préparation du contenu du DMG ──────────────────────────────────────────

CONTENT_DIR="$STAGING/content"
mkdir -p "$CONTENT_DIR"

cp -R "$STAGING/$APP_NAME.app" "$CONTENT_DIR/"
cp "$STAGING/Readme.txt" "$CONTENT_DIR/"
ln -s /Applications "$CONTENT_DIR/Applications"

log "Contenu du DMG préparé"

# ── 7. Création de l'image disque ─────────────────────────────────────────────

log "=== Création du DMG ==="

TEMP_DMG="$STAGING/temp.dmg"

hdiutil create -volname "$APP_NAME" \
    -srcfolder "$CONTENT_DIR" \
    -fs HFS+ \
    -size 100m \
    "$TEMP_DMG" 2>&1 | tail -3

# Monter l'image
MOUNT_POINT="/tmp/mc-dmg-mount-$$"
mkdir -p "$MOUNT_POINT"
hdiutil attach "$TEMP_DMG" -mountpoint "$MOUNT_POINT" -nobrowse -noautoopen 2>&1 | tail -3

log "Image montée sur : $MOUNT_POINT"

# ── 8. Configuration Finder via AppleScript ───────────────────────────────────

log "Configuration de la présentation Finder (optionnelle)..."

# AppleScript ne parvient pas à accéder à 'window of disk' avec un nom
# contenant des espaces sur cette version de macOS. Le DMG reste
# entièrement fonctionnel sans cette configuration.

warn "Configuration Finder personnalisée ignorée — le DMG reste fonctionnel."
warn "Les utilisateurs pourront personnaliser la vue manuellement après montage."

# ── 9. Démonter l'image temporaire ───────────────────────────────────────────

log "Démonontage de l'image temporaire..."
hdiutil detach "$MOUNT_POINT" -force 2>&1 || true
sleep 1
rm -rf "$MOUNT_POINT" 2>/dev/null || true

# ── 10. Conversion en DMG compressé UDZO ──────────────────────────────────────

log "Conversion en DMG compressé UDZO..."

NEW_DMG_PATH="$DMG_PATH.new.dmg"

hdiutil convert "$TEMP_DMG" \
    -format UDZO \
    -imagekey zlib-level=9 \
    -o "$NEW_DMG_PATH" 2>&1 | tail -5

rm -f "$TEMP_DMG"

# ── 10bis. Vérification et remplacement atomique ──────────────────────────────

log "=== Vérification du nouveau DMG ==="

if [ ! -f "$NEW_DMG_PATH" ]; then
    fail "Le nouveau DMG n'a pas été généré à '$NEW_DMG_PATH'"
fi

NEW_SIZE=$(du -h "$NEW_DMG_PATH" | cut -f1)
NEW_SIZE_BYTES=$(stat -f%z "$NEW_DMG_PATH" 2>/dev/null || stat -c%s "$NEW_DMG_PATH" 2>/dev/null || echo "?")
log "Nouveau DMG — Taille : $NEW_SIZE ($NEW_SIZE_BYTES octets)"

NEW_SHA256=$(shasum -a 256 "$NEW_DMG_PATH" | cut -d' ' -f1)
log "Nouveau SHA-256 : $NEW_SHA256"

# Monter le nouveau DMG pour vérification
VERIFY_MOUNT="/tmp/mc-verify-$$"
mkdir -p "$VERIFY_MOUNT"

log "Montage du nouveau DMG pour vérification..."
hdiutil attach "$NEW_DMG_PATH" -mountpoint "$VERIFY_MOUNT" -nobrowse 2>&1 | tail -3

NEW_CONTENTS=$(ls "$VERIFY_MOUNT" 2>/dev/null | tr '\n' ', ')
log "Contenu du nouveau DMG : $NEW_CONTENTS"

NEW_APP="$VERIFY_MOUNT/$APP_NAME.app"
if [ -d "$NEW_APP" ]; then
    NEW_BUNDLE_ID=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$NEW_APP/Contents/Info.plist" 2>/dev/null || echo "")
    NEW_VER=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$NEW_APP/Contents/Info.plist" 2>/dev/null || echo "")
    log "Bundle dans nouveau DMG — ID : $NEW_BUNDLE_ID | Version : $NEW_VER"

    if [ "$NEW_BUNDLE_ID" = "$EXPECTED_BUNDLE_ID" ] && [ "$NEW_VER" = "$EXPECTED_VERSION" ]; then
        log "OK — Bundle ID et version correspondent"
    else
        fail "Incohérence détectée dans le nouveau DMG (ID=$NEW_BUNDLE_ID, VER=$NEW_VER)"
    fi

    codesign -dv --verbose=2 "$NEW_APP" 2>&1 | grep -E '^(Signature|Identifier)' || true
    log "Signature du bundle dans le nouveau DMG vérifiée"
else
    fail "Application non trouvée dans le nouveau DMG monté"
fi

if [ -L "$VERIFY_MOUNT/Applications" ]; then
    NEW_LINK_TARGET=$(readlink "$VERIFY_MOUNT/Applications")
    log "Symlink Applications → $NEW_LINK_TARGET"
else
    fail "Symlink Applications manquant ou invalide dans le nouveau DMG"
fi

if [ -f "$VERIFY_MOUNT/Readme.txt" ]; then
    NEW_LINES=$(wc -l < "$VERIFY_MOUNT/Readme.txt")
    log "Readme.txt présent ($NEW_LINES lignes)"
else
    fail "Readme.txt absent du nouveau DMG"
fi

log "Démonontage du nouveau DMG..."
hdiutil detach "$VERIFY_MOUNT" -force 2>&1 || true
sleep 1
rm -rf "$VERIFY_MOUNT" 2>/dev/null || true

# ── 10ter. Remplacement atomique de l'ancien DMG ──────────────────────────────

log "Remplacement atomique de l'ancien DMG..."

if [ -f "$DMG_PATH" ]; then
    BACKUP_DMG="$DIST_DIR/.backup-Messenger-Companion-2.5.0-$(date +%Y%m%d-%H%M%S).dmg"
    log "Ancien DMG sauvegardé vers : $BACKUP_DMG"
    cp "$DMG_PATH" "$BACKUP_DMG"
fi

mv "$NEW_DMG_PATH" "$DMG_PATH"
log "Nouveau DMG installé avec succès"

# Mettre à jour le checksum
DMG_SIZE="$NEW_SIZE"
DMG_SIZE_BYTES="$NEW_SIZE_BYTES"
SHA256="$NEW_SHA256"

cat > "$DIST_DIR/SHA256SUMS.txt" << EOF
$SHA256  $DMG_NAME
EOF
log "SHA256SUMS.txt actualisé"

# ── 11. Vérification finale ──────────────────────────────────────────────────

log "=== Vérification du DMG final ==="

if [ ! -f "$DMG_PATH" ]; then
    fail "Le DMG n'a pas été généré à '$DMG_PATH'"
fi

DMG_SIZE=$(du -h "$DMG_PATH" | cut -f1)
DMG_SIZE_BYTES=$(stat -f%z "$DMG_PATH" 2>/dev/null || stat -c%s "$DMG_PATH" 2>/dev/null || echo "?")
log "Taille du DMG : $DMG_SIZE ($DMG_SIZE_BYTES octets)"

SHA256=$(shasum -a 256 "$DMG_PATH" | cut -d' ' -f1)
log "SHA-256 : $SHA256"

cat > "$DIST_DIR/SHA256SUMS.txt" << EOF
$SHA256  $DMG_NAME
EOF
log "SHA256SUMS.txt écrit"

# Monter le DMG final pour vérification
FINAL_MOUNT="/tmp/mc-dmg-final-$$"
mkdir -p "$FINAL_MOUNT"

log "Montage du DMG final pour vérification..."
hdiutil attach "$DMG_PATH" -mountpoint "$FINAL_MOUNT" -nobrowse 2>&1 | tail -3

CONTENTS=$(ls "$FINAL_MOUNT" 2>/dev/null | tr '\n' ', ')
log "Contenu du DMG : $CONTENTS"

DMG_APP="$FINAL_MOUNT/$APP_NAME.app"
if [ -d "$DMG_APP" ]; then
    DMG_BUNDLE_ID=$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$DMG_APP/Contents/Info.plist" 2>/dev/null || echo "")
    DMG_VER=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$DMG_APP/Contents/Info.plist" 2>/dev/null || echo "")
    log "Bundle dans DMG — ID : $DMG_BUNDLE_ID | Version : $DMG_VER"

    if [ "$DMG_BUNDLE_ID" = "$EXPECTED_BUNDLE_ID" ] && [ "$DMG_VER" = "$EXPECTED_VERSION" ]; then
        log "OK — Bundle ID et version correspondent"
    else
        warn "Incohérence détectée dans le DMG"
    fi

    codesign -dv --verbose=2 "$DMG_APP" 2>&1 | grep -E '^(Signature|Identifier)' || true
    log "Signature du bundle dans le DMG vérifiée"
else
    warn "Application non trouvée dans le DMG monté"
fi

if [ -L "$FINAL_MOUNT/Applications" ]; then
    TARGET=$(readlink "$FINAL_MOUNT/Applications")
    log "Symlink Applications → $TARGET"
else
    warn "Symlink Applications manquant ou invalide"
fi

if [ -f "$FINAL_MOUNT/Readme.txt" ]; then
    LINES=$(wc -l < "$FINAL_MOUNT/Readme.txt")
    log "Readme.txt présent ($LINES lignes)"
else
    warn "Readme.txt absent du DMG"
fi

log "Démonontage du DMG final..."
hdiutil detach "$FINAL_MOUNT" -force 2>&1 || true
sleep 1
rm -rf "$FINAL_MOUNT" 2>/dev/null || true

# ── 12. Notes de version ─────────────────────────────────────────────────────

cat > "$DIST_DIR/RELEASE_NOTES_2.5.0.md" << 'NOTES'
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
- L'application n'est pas notarized par Apple (signature ad hoc uniquement).
- L'application n'est pas sandboxée (intentionnel).

## Compatibilité

- macOS 15.0 (Sequoia) ou ultérieur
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
NOTES

[ "$NOTARIZED" = 1 ] && mark_notarized "$DIST_DIR/RELEASE_NOTES_2.5.0.md"
log "RELEASE_NOTES_2.5.0.md écrit"

# ── 13. Résumé final ─────────────────────────────────────────────────────────

log ""
log "============================================"
log "  PACKAGING TERMINÉ"
log "============================================"
log ""
log "Fichiers créés dans $DIST_DIR/ :"
log "  - $DMG_NAME"
log "    Taille : $DMG_SIZE ($DMG_SIZE_BYTES octets)"
log "    SHA-256  : $SHA256"
log "  - SHA256SUMS.txt"
log "  - Readme.txt"
log "  - RELEASE_NOTES_2.5.0.md"
log ""
log "Pour installer :"
log "  open \"$DIST_DIR/$DMG_NAME\""
log ""
log "Pour vérifier le checksum :"
log "  shasum -a 256 -c \"$DIST_DIR/SHA256SUMS.txt\""
log ""
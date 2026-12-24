#!/bin/bash
# build_app.sh — Script de compilation de Messenger Companion
# Utilise Swift Package Manager pour produire le bundle .app

set -eo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$SCRIPT_DIR"
BUILD_DIR="$PROJECT_DIR/.build"
APP_NAME="Messenger Companion"
APP_PATH="$PROJECT_DIR/$APP_NAME.app"

echo "============================================"
echo "  Messenger Companion — Build Script"
echo "============================================"
echo ""

# Vérifier l'environnement
echo "[1/5] Vérification de l'environnement..."
swift --version | head -1
sw_vers | head -2
echo ""

# Nettoyer les builds précédents
echo "[2/5] Nettoyage des builds précédents..."
rm -rf "$BUILD_DIR"
rm -rf "$APP_PATH"
echo "  Done."
echo ""

# Compiler avec SPM
echo "[3/5] Compilation avec Swift Package Manager..."
cd "$PROJECT_DIR"
export ARCHS=arm64
swift build -c release --product MessengerCompanion 2>&1 | tail -20
echo ""

# Vérifier l'architecture du binaire
echo "  Vérification de l'architecture..."
BINARY_ARCHS=$(lipo -archs "$BUILD_DIR/release/MessengerCompanion" 2>/dev/null)
echo "  Architectures détectées : $BINARY_ARCHS"
if echo "$BINARY_ARCHS" | grep -q "x86_64"; then
    echo "ERREUR : Le binaire contient x86_64. Se arm64 est autorisé."
    exit 1
fi
if [ "$BINARY_ARCHS" != "arm64" ]; then
    echo "ERREUR : Architecture inattendue : $BINARY_ARCHS. Attendu : arm64."
    exit 1
fi
echo "  ✓ Architecture arm64 confirmée."

# Trouver l'exécutable
EXECUTABLE="$BUILD_DIR/release/MessengerCompanion"

if [ ! -f "$EXECUTABLE" ]; then
    echo "ERREUR: L'exécutable n'a pas été trouvé dans $BUILD_DIR/release/"
    echo "Les fichiers disponibles:"
    ls -la "$BUILD_DIR/release/" 2>/dev/null || echo "  (répertoire vide ou inexistant)"
    exit 1
fi

echo "  Executable trouvé: $EXECUTABLE"
echo ""

# Créer le bundle .app
echo "[4/5] Création du bundle $APP_NAME.app..."

# Structure du bundle
mkdir -p "$APP_PATH/Contents/MacOS"
mkdir -p "$APP_PATH/Contents/Resources"

# Copier l'exécutable
cp "$EXECUTABLE" "$APP_PATH/Contents/MacOS/$APP_NAME"

# Créer Info.plist
cat > "$APP_PATH/Contents/Info.plist" << 'PLIST_EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>Messenger Companion</string>
    <key>CFBundleDisplayName</key>
    <string>Messenger Companion</string>
    <key>CFBundleIdentifier</key>
    <string>com.user.messengercompanion</string>
    <key>CFBundleVersion</key>
    <string>2.5.0</string>
    <key>CFBundleShortVersionString</key>
    <string>2.5.0</string>
    <key>CFBundleExecutable</key>
    <string>Messenger Companion</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleSignature</key>
    <string>????</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSMicrophoneUsageDescription</key>
    <string>Messenger Companion a besoin d'accéder au microphone pour permettre l'enregistrement de messages vocaux.</string>
    <key>NSDownloadsFolderUsageDescription</key>
    <string>Messenger Companion souhaite accéder à votre dossier Téléchargements afin d'y enregistrer les photos et documents que vous téléchargez depuis Messenger.</string>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright 2026 Messenger Companion. All rights reserved.</string>
    <key>NSMainStoryboardFile</key>
    <string></string>
    <key>LSSupportsOpeningDocumentsInPlace</key>
    <false/>
    <key>NSDocumentsAreSecure</key>
    <true/>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
</dict>
</plist>
PLIST_EOF

echo "  Bundle créé: $APP_PATH"
echo ""

# Vérifier le bundle
echo "[5/5] Vérification du bundle..."
if [ -f "$APP_PATH/Contents/MacOS/$APP_NAME" ]; then
    echo "  ✓ Exécutable présent"
else
    echo "  ✗ Exécutable manquant"
    exit 1
fi

if [ -f "$APP_PATH/Contents/Info.plist" ]; then
    echo "  ✓ Info.plist présent"
else
    echo "  ✗ Info.plist manquant"
    exit 1
fi

# Afficher les informations du bundle
echo ""
echo "============================================"
echo "  BUNDLE FINAL"
echo "============================================"
echo "Chemin: $APP_PATH"
echo ""
echo "Pour lancer l'application:"
echo "  open \"$APP_PATH\""
echo ""
echo "Ou depuis le Finder:"
echo "  Finder → Aller → Aller au dossier"
echo "  Coller le chemin ci-dessus"
echo ""

# Lancer l'application (optionnel, décommenter si souhaité)
# open "$APP_PATH"

# Intégrer l'icône depuis le pack fourni
ICON_SOURCE="$PROJECT_DIR/Resources/Icons/Messenger-Companion-Icon-Pack/AppIcon.icns"
if [ -f "$ICON_SOURCE" ]; then
    cp "$ICON_SOURCE" "$APP_PATH/Contents/Resources/AppIcon.icns"
    echo "  ✓ Icône intégrée: AppIcon.icns"
else
    echo "  ⚠ Attention: AppIcon.icns introuvé dans Resources/Icons/Messenger-Companion-Icon-Pack/"
    echo "    L'application affichera l'icône par défaut de macOS."
fi

# Catalogue d'icône compilé (Assets.car + CFBundleIconName), en complément de l'icns :
# source d'icône des macOS récents, visée ici pour les notifications. Doit précéder la signature.
ICONSET="$PROJECT_DIR/Resources/Icons/Messenger-Companion-Icon-Pack/AppIcon.iconset"
if xcrun --find actool >/dev/null 2>&1; then
    ICON_WORK=$(mktemp -d)
    APPICONSET="$ICON_WORK/Assets.xcassets/AppIcon.appiconset"
    mkdir -p "$APPICONSET" "$ICON_WORK/out"
    cp "$ICONSET"/*.png "$APPICONSET/"
    {
        echo '{"images":['
        SEP=''
        for SIZE in 16 32 128 256 512; do
            for SCALE in 1 2; do
                SUFFIX=''
                if [ "$SCALE" = 2 ]; then SUFFIX='@2x'; fi
                printf '%s{"idiom":"mac","size":"%sx%s","scale":"%sx","filename":"icon_%sx%s%s.png"}' \
                    "$SEP" "$SIZE" "$SIZE" "$SCALE" "$SIZE" "$SIZE" "$SUFFIX"
                SEP=','
            done
        done
        echo '],"info":{"version":1,"author":"xcode"}}'
    } > "$APPICONSET/Contents.json"

    if ! xcrun actool "$ICON_WORK/Assets.xcassets" --compile "$ICON_WORK/out" \
            --platform macosx --minimum-deployment-target 15.0 --app-icon AppIcon \
            --output-partial-info-plist "$ICON_WORK/partial.plist" > "$ICON_WORK/actool.log" 2>&1 \
            || [ ! -f "$ICON_WORK/out/Assets.car" ]; then
        cat "$ICON_WORK/actool.log"
        echo "ERREUR : compilation de l'icône (actool) échouée."
        exit 1
    fi
    cp "$ICON_WORK/out/Assets.car" "$APP_PATH/Contents/Resources/Assets.car"
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconName string AppIcon" "$APP_PATH/Contents/Info.plist"
    rm -rf "$ICON_WORK"
    echo "  ✓ Icône compilée: Assets.car (CFBundleIconName=AppIcon)"
else
    echo "  ⚠ actool absent (Xcode complet requis) : Assets.car non généré,"
    echo "    les notifications garderont probablement l'icône générique."
fi

# Signature ad-hoc obligatoire pour les notifications macOS
echo ""
echo "Signature ad-hoc..."
codesign --force \
  --sign - \
  --identifier com.user.messengercompanion \
  --timestamp=none \
  "$APP_PATH"

if codesign --verify --deep --strict --verbose=2 "$APP_PATH" 2>/dev/null; then
    echo "  ✓ Signature ad-hoc validée"
else
    echo "  ⚠ Signature ad-hoc présente mais la vérification stricte échoue (non bloquant)."
fi

echo "Build terminé avec succès!"

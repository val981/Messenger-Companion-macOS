#!/bin/bash
# notariser.sh — Signature Developer ID + notarisation Apple de Messenger Companion.
#
# Ordre : bash build_app.sh  →  bash notariser.sh  →  (le DMG notarisé est créé par ce script)
# Ce script signe l'application, la fait notariser, agrafe le ticket, crée le DMG
# (via package_dmg.sh), puis signe, notarise et agrafe le DMG.
#
# Prérequis (une seule fois) : voir les étapes 1 et 2 du message d'accompagnement.
#   DEVELOPER_ID  = nom exact du certificat « Developer ID Application: … (TEAMID) »
#   NOTARY_PROFILE = profil créé avec « xcrun notarytool store-credentials » (défaut : mc-notary)
# Sans profil, on peut aussi fournir directement :
#   NOTARY_APPLE_ID="vous@email.com" NOTARY_PASSWORD="mot-de-passe-d-app" bash notariser.sh
#   (NOTARY_TEAM_ID est déduit du certificat s'il n'est pas fourni)
set -eo pipefail

cd "$(dirname "$0")"
APP_NAME="Messenger Companion"
APP_PATH="$PWD/$APP_NAME.app"
PROFILE="${NOTARY_PROFILE:-mc-notary}"
IDENTITY="${DEVELOPER_ID:-}"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

say()  { printf '\n\033[1m==> %s\033[0m\n' "$*"; }
fail() { printf '\n\033[31mERREUR : %s\033[0m\n' "$*" >&2; exit 1; }

[ -d "$APP_PATH" ] || fail "« $APP_NAME.app » introuvable ici. Lancez d'abord : bash build_app.sh"

# --- Certificat -------------------------------------------------------------------------
if [ -z "$IDENTITY" ]; then
    IDENTITY=$(security find-identity -v -p codesigning | sed -n 's/.*"\(Developer ID Application:.*\)"/\1/p' | head -1)
    [ -n "$IDENTITY" ] || fail "Aucun certificat « Developer ID Application » trouvé dans le trousseau. Voir l'étape 1."
    echo "Certificat détecté : $IDENTITY"
fi

# --- Identifiants de notarisation -------------------------------------------------------
if [ -n "${NOTARY_APPLE_ID:-}" ] && [ -n "${NOTARY_PASSWORD:-}" ]; then
    TEAM="${NOTARY_TEAM_ID:-$(printf '%s' "$IDENTITY" | sed -n 's/.*(\([A-Z0-9]*\))$/\1/p')}"
    [ -n "$TEAM" ] || fail "Team ID introuvable : ajoutez NOTARY_TEAM_ID=\"XXXXXXXXXX\"."
    export NOTARY_PASSWORD
    AUTH=(--apple-id "$NOTARY_APPLE_ID" --team-id "$TEAM" --password "@env:NOTARY_PASSWORD")
    echo "Identifiants : compte $NOTARY_APPLE_ID (équipe $TEAM)"
else
    AUTH=(--keychain-profile "$PROFILE")
    echo "Identifiants : profil du trousseau « $PROFILE »"
fi
xcrun notarytool history "${AUTH[@]}" >/dev/null 2>&1 \
    || fail "Identifiants de notarisation refusés par Apple (profil « $PROFILE » introuvable, ou e-mail / mot de passe d'app / Team ID incorrect)."

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP_PATH/Contents/Info.plist")
DIST_DIR="$PWD/dist/$VERSION"
DMG_PATH="$DIST_DIR/Messenger-Companion-$VERSION.dmg"
echo "Version : $VERSION"

# --- Droits (runtime renforcé) : seul le micro est nécessaire (messages vocaux) ---------------
cat > "$WORK/entitlements.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.device.audio-input</key>
    <true/>
</dict>
</plist>
PLIST

# --- 1. Signature de l'application ------------------------------------------------------
say "Signature Developer ID de l'application"
find "$APP_PATH/Contents" -type f \( -perm -u+x -o -name "*.dylib" \) -print0 | while IFS= read -r -d '' f; do
    if file "$f" | grep -q "Mach-O"; then
        codesign --force --timestamp --options runtime --sign "$IDENTITY" "$f"
    fi
done
codesign --force --timestamp --options runtime \
    --entitlements "$WORK/entitlements.plist" --sign "$IDENTITY" "$APP_PATH"
codesign --verify --deep --strict --verbose=2 "$APP_PATH"

# --- 2. Notarisation de l'application ---------------------------------------------------
notarize() {
    local file="$1" out="$WORK/notary.txt"
    xcrun notarytool submit "$file" "${AUTH[@]}" --wait 2>&1 | tee "$out"
    if ! grep -q "status: Accepted" "$out"; then
        local id; id=$(sed -n 's/^ *id: //p' "$out" | head -1)
        [ -n "$id" ] && xcrun notarytool log "$id" "${AUTH[@]}" || true
        fail "Notarisation refusée pour $(basename "$file") (détails ci-dessus)."
    fi
}

say "Envoi de l'application à Apple (quelques minutes)"
ditto -c -k --keepParent "$APP_PATH" "$WORK/app.zip"
notarize "$WORK/app.zip"

say "Agrafage du ticket sur l'application"
xcrun stapler staple "$APP_PATH"
xcrun stapler validate "$APP_PATH"

# --- 3. DMG --------------------------------------------------------------------------------
say "Création du DMG"
bash package_dmg.sh
[ -f "$DMG_PATH" ] || fail "DMG attendu introuvable : $DMG_PATH"

say "Signature et notarisation du DMG"
codesign --force --timestamp --sign "$IDENTITY" "$DMG_PATH"
notarize "$DMG_PATH"
xcrun stapler staple "$DMG_PATH"
xcrun stapler validate "$DMG_PATH"

# L'agrafage modifie le DMG : les empreintes doivent être recalculées.
say "Empreinte SHA-256"
( cd "$DIST_DIR" && shasum -a 256 "$(basename "$DMG_PATH")" > SHA256SUMS.txt && cat SHA256SUMS.txt )
SHA=$(cut -d' ' -f1 "$DIST_DIR/SHA256SUMS.txt")
NOTES="$DIST_DIR/RELEASE_NOTES_$VERSION.md"
if [ -f "$NOTES" ]; then
python3 - "$NOTES" "$SHA" "$(basename "$DMG_PATH")" <<'PY'
import re, sys
path, sha, dmg = sys.argv[1:4]
s = open(path, encoding='utf-8').read()
s = re.sub(r'## Vérification SHA-256\n.*?(?=\n---\n|\Z)', '', s, flags=re.S).rstrip('\n') + '\n'
section = ('\n## Vérification SHA-256\n\nSHA-256 de `%s` :\n\n`%s`\n\n'
           'Vérification : `shasum -a 256 %s`\n' % (dmg, sha, dmg))
i = s.rfind('\n---\n')
s = (s[:i] + section + s[i:]) if i != -1 else (s + section)
open(path, 'w', encoding='utf-8').write(s)
PY
echo "SHA-256 ajouté aux notes de version : $NOTES"
fi

say "Vérification finale (Gatekeeper)"
spctl -a -vvv -t install "$DMG_PATH"
spctl -a -vvv -t exec "$APP_PATH"

say "Terminé : $DMG_PATH est signé, notarisé et agrafé."
echo "SHA-256 : $SHA"

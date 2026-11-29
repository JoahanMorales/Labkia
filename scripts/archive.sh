#!/usr/bin/env bash
# Archiva Labkia en Release y lo sube a App Store Connect para TestFlight (docs/release/README.md).
# Lo corre el titular de la membresía (Cristopher) desde el checkout principal en main.
#   bash scripts/archive.sh            archiva y sube
#   bash scripts/archive.sh --dry-run  solo revisa y dice qué haría (no archiva, no sube, no lee la llave)
# La llave de App Store Connect vive en el llavero de la Mac, nunca en el repositorio:
#   security add-generic-password -a "$USER" -s labkia-asc-key -w "$(base64 < AuthKey_XXXX.p8)"
#   security add-generic-password -a "$USER" -s labkia-asc-key-id -w XXXXXXXXXX
#   security add-generic-password -a "$USER" -s labkia-asc-issuer -w xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx
set -euo pipefail
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
dry=0
[ "${1:-}" = "--dry-run" ] && dry=1
problems=0
check() { # $1 condición (0 = bien), $2 mensaje
  if [ "$1" -ne 0 ]; then
    if [ "$dry" -eq 1 ]; then echo "AVISO: $2"; else echo "ALTO: $2" >&2; problems=1; fi
  fi
}

bash scripts/check-tools.sh
set +e
git diff --quiet && git diff --cached --quiet; check $? "hay cambios sin commit: el build debe salir de un commit exacto"
branch=$(git rev-parse --abbrev-ref HEAD)
[ "$branch" = "main" ]; check $? "no estás en main (estás en $branch)"
git fetch -q origin main 2>/dev/null
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main 2>/dev/null)" ]; check $? "tu main no coincide con origin/main: corre git pull"
bash scripts/check-privacy.sh >/dev/null; check $? "scripts/check-privacy.sh falla: corrígelo antes de subir"
set -e

build=$(git rev-list --count HEAD)
version=$(sed -n 's/^ *MARKETING_VERSION: *"\{0,1\}\([0-9.]*\)"\{0,1\}/\1/p' project.yml | head -n 1)
archive=".build/Labkia-$build.xcarchive"
echo "BUILD versión ${version:-?} ($build) desde $(git rev-parse --short HEAD) → $archive"

if [ "$dry" -eq 1 ]; then
  echo "DRY_RUN: archivaría con xcodebuild archive (Release, CURRENT_PROJECT_VERSION=$build) y subiría con -exportArchive."
  exit 0
fi
[ "$problems" -eq 0 ] || exit 1

key_b64=$(security find-generic-password -s labkia-asc-key -w 2>/dev/null) || { echo "ALTO: falta labkia-asc-key en el llavero (ver docs/release/README.md)" >&2; exit 1; }
key_id=$(security find-generic-password -s labkia-asc-key-id -w 2>/dev/null) || { echo "ALTO: falta labkia-asc-key-id en el llavero" >&2; exit 1; }
issuer=$(security find-generic-password -s labkia-asc-issuer -w 2>/dev/null) || { echo "ALTO: falta labkia-asc-issuer en el llavero" >&2; exit 1; }
keydir=$(mktemp -d)
trap 'rm -rf "$keydir"' EXIT
keyfile="$keydir/AuthKey_$key_id.p8"
printf '%s' "$key_b64" | base64 --decode > "$keyfile"
chmod 600 "$keyfile"

xcodegen generate --quiet
xcodebuild archive -scheme Labkia -configuration Release -destination 'generic/platform=iOS' \
  -archivePath "$archive" -derivedDataPath .build/DerivedData CURRENT_PROJECT_VERSION="$build" \
  -allowProvisioningUpdates -authenticationKeyPath "$keyfile" -authenticationKeyID "$key_id" \
  -authenticationKeyIssuerID "$issuer" -quiet
xcodebuild -exportArchive -archivePath "$archive" -exportOptionsPlist scripts/ExportOptions.plist \
  -exportPath ".build/export-$build" -allowProvisioningUpdates -authenticationKeyPath "$keyfile" \
  -authenticationKeyID "$key_id" -authenticationKeyIssuerID "$issuer"
echo "SUBIDO versión ${version:-?} ($build). Aparece en App Store Connect → TestFlight cuando Apple termine de procesarlo."

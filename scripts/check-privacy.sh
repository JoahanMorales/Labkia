#!/usr/bin/env bash
# Privacidad verificable de la app (C5, docs/ios/GUIDE.md §4). Sale con 1 y dice qué archivo rompe la regla.
# - Sin red propia: nada de URLSession ni del framework Network en App/.
# - CloudKit solo en App/Platform/Sync/ (iCloud privado del usuario, LBK-039).
# - Audio a disco solo en App/Platform/TTS/ (pistas pregeneradas) y App/Platform/Lab/ (modo laboratorio), y todo lo
#   de Lab/ dentro de #if LABKIA_LAB para que nunca llegue a Release.
# - Info.plist sin excepciones de ATS.
set -euo pipefail
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
fail=0
report() { echo "PRIVACY: $1" >&2; fail=1; }

[ -d App ] || { echo "PRIVACY_OK (sin App/ todavía)"; exit 0; }

while IFS= read -r hit; do report "red propia prohibida: $hit"; done < <(grep -rnE '\bURLSession\b|^import Network\b' App --include='*.swift' || true)

while IFS= read -r hit; do report "CloudKit fuera de App/Platform/Sync/: $hit"; done < <(
  grep -rnE '^import CloudKit\b|\bCKContainer\b|cloudKitDatabase: *\.(private|automatic)' App --include='*.swift' | grep -v '^App/Platform/Sync/' || true)

while IFS= read -r hit; do report "audio a disco fuera de TTS/ y Lab/: $hit"; done < <(
  grep -rnE '\bAVAudioFile\b|\bAVAudioRecorder\b|\.write\(to:.*\.(caf|m4a|wav|aac)' App --include='*.swift' \
    | grep -vE '^App/Platform/(TTS|Lab)/' || true)

if [ -d App/Platform/Lab ]; then
  for file in $(find App/Platform/Lab -name '*.swift'); do
    first=$(grep -vE '^\s*(//.*)?$' "$file" | head -n 1)
    last=$(grep -vE '^\s*(//.*)?$' "$file" | tail -n 1)
    case "$first" in '#if LABKIA_LAB'*) ;; *) report "$file debe empezar con #if LABKIA_LAB (modo laboratorio solo en Debug)";; esac
    case "$last" in '#endif'*) ;; *) report "$file debe terminar con #endif";; esac
  done
fi

if [ -f App/Info.plist ] && grep -q 'NSAppTransportSecurity' App/Info.plist; then
  report "App/Info.plist tiene NSAppTransportSecurity (excepciones de ATS)"
fi

[ "$fail" -eq 0 ] && echo "PRIVACY_OK"
exit "$fail"

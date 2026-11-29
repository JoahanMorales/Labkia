#!/usr/bin/env bash
# Ronda 2 del design lock: 3 variantes de Brisa × 2 pantallas × claro/oscuro, más las propuestas de ícono.
# Uso: bash docs/design-lock/shoot.sh   → docs/design-lock/screens/<variante>-<pantalla>-<apariencia>.png e icons.png
set -euo pipefail
root=$(CDPATH= cd -- "$(dirname -- "$0")/../.." && pwd)
cd "$root"
agent=${UAK_AGENT:-$(sed -n 's/^UAK_AGENT=//p' .uak-env 2>/dev/null | head -n 1)}
name="Labkia-${agent:-$(whoami)}"
udid=$(xcrun simctl list devices available | sed -n "s/.*$name (\([0-9A-F-]*\)).*/\1/p" | head -n 1)
[ -n "$udid" ] || { echo "No existe el simulador $name: corre antes bash scripts/test-app.sh" >&2; exit 1; }
xcodegen generate --quiet
xcodebuild -scheme Labkia -configuration Debug -destination "id=$udid" -derivedDataPath .build/DerivedData \
  CODE_SIGNING_ALLOWED=NO build -quiet
app=$(find .build/DerivedData/Build/Products/Debug-iphonesimulator -maxdepth 1 -name 'Labkia.app' | head -n 1)
bundle=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")
xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" -b >/dev/null
xcrun simctl install "$udid" "$app"
xcrun simctl status_bar "$udid" override --time 9:41 --batteryLevel 100 --cellularBars 4 2>/dev/null || true
mkdir -p docs/design-lock/screens
shot() {
  xcrun simctl terminate "$udid" "$bundle" 2>/dev/null || true
  xcrun simctl launch "$udid" "$bundle" -designLock "$1" -designVariant "$2" >/dev/null
  sleep 3
  xcrun simctl io "$udid" screenshot "docs/design-lock/screens/$3.png" >/dev/null 2>&1
  echo "captura $3"
}
for appearance in light dark; do
  xcrun simctl ui "$udid" appearance "$appearance"
  for variant in corriente aire susurro; do
    for screen in rehearsal dashboard; do
      shot "$screen" "$variant" "$variant-$screen-$appearance"
    done
  done
done
xcrun simctl ui "$udid" appearance light
shot icons corriente icons
xcrun simctl terminate "$udid" "$bundle" 2>/dev/null || true
xcrun simctl ui "$udid" appearance light

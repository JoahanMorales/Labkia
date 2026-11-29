#!/usr/bin/env bash
# Corre las pruebas de la app (AppTests) en un simulador propio de este agente, para que dos agentes nunca
# compartan simulador (docs/infra/INFRA.md §2.5). Uso: scripts/test-app.sh [Suite]   p. ej. StorageTests
set -euo pipefail
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
cd "$root"
filter=${1:-}

bash scripts/check-tools.sh >/dev/null
xcodegen generate --quiet

agent=${UAK_AGENT:-}
if [ -z "$agent" ] && [ -f .uak-env ]; then agent=$(sed -n 's/^UAK_AGENT=//p' .uak-env | head -n 1); fi
agent=${agent:-$(whoami)}
case "$agent" in *[!A-Za-z0-9._-]*) echo "UAK_AGENT con caracteres no válidos: $agent" >&2; exit 2;; esac
name="Labkia-$agent"

# El simulador de este agente: se reutiliza si existe; si no, se crea con el iPhone y el iOS más nuevos instalados.
udid=$(xcrun simctl list devices available -j | python3 -I -c '
import json, sys
name = sys.argv[1]
for runtime, devices in json.load(sys.stdin)["devices"].items():
    for d in devices:
        if d["name"] == name and d.get("isAvailable"):
            print(d["udid"]); raise SystemExit
' "$name")
if [ -z "$udid" ]; then
  # El iOS más nuevo instalado y, entre los iPhone que ese runtime declara compatibles, el Pro más nuevo.
  # (Xcode trae runtimes exclusivos de un modelo; elegir el tipo aparte da "Incompatible device".)
  read -r runtime devtype < <(xcrun simctl list runtimes available -j | python3 -I -c '
import json, sys
ios = [r for r in json.load(sys.stdin)["runtimes"] if r.get("platform") == "iOS" and r.get("isAvailable")]
ios.sort(key=lambda r: ([int(x) for x in r["version"].split(".")], len(r.get("supportedDeviceTypes", []))))
for r in reversed(ios):
    phones = [t for t in r.get("supportedDeviceTypes", []) if t["name"].startswith("iPhone")]
    pros = [t for t in phones if t["name"].endswith(" Pro")] or phones
    if pros:
        print(r["identifier"], pros[-1]["identifier"]); break
')
  [ -n "$runtime" ] && [ -n "$devtype" ] || { echo "No hay runtime de iOS o tipo de iPhone instalado en Xcode" >&2; exit 1; }
  udid=$(xcrun simctl create "$name" "$devtype" "$runtime")
  echo "SIM creado $name ($udid)"
fi

only=()
[ -n "$filter" ] && only=(-only-testing:"AppTests/$filter")
set -o pipefail
xcodebuild test -scheme Labkia -destination "id=$udid" -derivedDataPath .build/DerivedData ${only[@]+"${only[@]}"} \
  CODE_SIGNING_ALLOWED=NO -quiet
echo "APP_TESTS_PASS ${filter:-AppTests} en $name"

#!/usr/bin/env bash
# Comprueba que esta Mac tiene las herramientas fijadas (docs/infra/INFRA.md §1). Sale con 1 y dice qué falta.
set -euo pipefail
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
min_xcodegen="2.42.0"
fail=0

want_xcode=$(tr -d '[:space:]' < "$root/.xcode-version")
have_xcode=$(xcodebuild -version 2>/dev/null | sed -n 's/^Xcode //p' | head -n 1)
if [ -z "$have_xcode" ]; then
  echo "FALTA Xcode: instala Xcode $want_xcode y corre: sudo xcode-select -s /Applications/Xcode.app" >&2; fail=1
elif [ "$have_xcode" != "$want_xcode" ]; then
  echo "XCODE distinto: esta Mac tiene $have_xcode y el proyecto fija $want_xcode (.xcode-version). Instala esa versión o actualiza .xcode-version con todo el equipo." >&2; fail=1
fi

if ! command -v xcodegen >/dev/null 2>&1; then
  echo "FALTA XcodeGen: brew install xcodegen" >&2; fail=1
else
  have_gen=$(xcodegen --version 2>/dev/null | sed -n 's/^Version: //p')
  lowest=$(printf '%s\n%s\n' "$min_xcodegen" "$have_gen" | sort -V | head -n 1)
  if [ "$lowest" != "$min_xcodegen" ]; then
    echo "XCODEGEN viejo: $have_gen; se necesita $min_xcodegen o más: brew upgrade xcodegen" >&2; fail=1
  fi
fi

[ "$fail" -eq 0 ] && echo "TOOLS_OK Xcode $have_xcode · XcodeGen $have_gen"
exit "$fail"

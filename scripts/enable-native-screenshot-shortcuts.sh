#!/bin/bash
# Vuelve a activar los atajos nativos de captura de pantalla de macOS.

set -euo pipefail

PLIST="com.apple.symbolichotkeys"

echo "==> Reactivando atajos nativos de captura de pantalla..."

for id in 28 29 30 31 184; do
    /usr/libexec/PlistBuddy -c "Set :AppleSymbolicHotKeys:${id}:enabled true" \
        ~/Library/Preferences/${PLIST}.plist 2>/dev/null || true
    echo "  - Atajo $id reactivado"
done

killall cfprefsd 2>/dev/null || true
echo "✅ Atajos nativos reactivados (puede requerir cerrar sesión)."

#!/bin/bash
# Desactiva los atajos nativos de captura de pantalla de macOS
# para que ClipFlow pueda usar CMD+SHIFT+3/4/5 sin conflictos.
#
# Para revertir, ejecuta: bash enable-native-screenshot-shortcuts.sh

set -euo pipefail

PLIST="com.apple.symbolichotkeys"

echo "==> Desactivando atajos nativos de captura de pantalla..."

# 28 = CMD+SHIFT+3 (pantalla -> archivo)
# 29 = CMD+CTRL+SHIFT+3 (pantalla -> portapapeles)
# 30 = CMD+SHIFT+4 (selección -> archivo)
# 31 = CMD+CTRL+SHIFT+4 (selección -> portapapeles)
# 184 = CMD+SHIFT+5 (UI screenshot)

for id in 28 29 30 31 184; do
    /usr/libexec/PlistBuddy -c "Set :AppleSymbolicHotKeys:${id}:enabled false" \
        ~/Library/Preferences/${PLIST}.plist 2>/dev/null || \
    /usr/libexec/PlistBuddy -c "Add :AppleSymbolicHotKeys:${id}:enabled bool false" \
        ~/Library/Preferences/${PLIST}.plist
    echo "  - Atajo $id desactivado"
done

echo ""
echo "==> Reiniciando cfprefsd para aplicar cambios..."
killall cfprefsd 2>/dev/null || true

echo ""
echo "✅ Atajos nativos desactivados."
echo ""
echo "⚠️  Cierra sesión y vuelve a entrar (o reinicia) para que macOS"
echo "    deje de capturar estos atajos. Mientras tanto, abre y cierra"
echo "    Ajustes del Sistema > Teclado > Atajos > Capturas de pantalla"
echo "    para forzar la recarga."

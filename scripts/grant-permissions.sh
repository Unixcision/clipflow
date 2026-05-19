#!/bin/bash
# grant-permissions.sh
# Automatiza TODO lo posible para configurar permisos de ClipFlow.
# Lo único que tú tienes que hacer es marcar 2 switches en Settings (macOS
# no permite hacerlo programáticamente, eso es así por seguridad).
#
# Uso:
#   bash scripts/grant-permissions.sh
#
# (No necesita sudo: TCC reset + symbolichotkeys son del scope de usuario.)

set -euo pipefail

APP_NAME="ClipFlow"
BUNDLE_ID="com.unixcision.clipflow"
APP_PATH="/Applications/${APP_NAME}.app"

cyan()   { printf "\033[1;36m%s\033[0m\n" "$1"; }
green()  { printf "\033[1;32m%s\033[0m\n" "$1"; }
yellow() { printf "\033[1;33m%s\033[0m\n" "$1"; }
red()    { printf "\033[1;31m%s\033[0m\n" "$1"; }

cyan "================================================================"
cyan "  Configurando permisos para ${APP_NAME}"
cyan "================================================================"
echo ""

# ---------------------------------------------------------------------------
# 1. Cerrar la app
# ---------------------------------------------------------------------------
cyan "[1/5] Cerrando ${APP_NAME} si está activo..."
osascript -e "tell application \"${APP_NAME}\" to quit" 2>/dev/null || true
sleep 1
pkill -9 -f "${APP_NAME}" 2>/dev/null || true
sleep 1
green "      OK"
echo ""

# ---------------------------------------------------------------------------
# 2. Reset TCC para empezar limpio
# ---------------------------------------------------------------------------
cyan "[2/5] Limpiando permisos TCC viejos (entradas zombi de rebuilds)..."
for service in ScreenCapture Accessibility AppleEvents PostEvent ListenEvent SystemPolicyAllFiles; do
    tccutil reset "$service" "$BUNDLE_ID" 2>/dev/null || true
done
green "      OK"
echo ""

# ---------------------------------------------------------------------------
# 3. Desactivar atajos nativos de captura de pantalla
# ---------------------------------------------------------------------------
cyan "[3/5] Desactivando atajos nativos de captura (⌘⇧3/4/5)..."
PLIST="com.apple.symbolichotkeys"
for id in 28 29 30 31 184; do
    /usr/libexec/PlistBuddy -c "Set :AppleSymbolicHotKeys:${id}:enabled false" \
        ~/Library/Preferences/${PLIST}.plist 2>/dev/null || \
    /usr/libexec/PlistBuddy -c "Add :AppleSymbolicHotKeys:${id}:enabled bool false" \
        ~/Library/Preferences/${PLIST}.plist 2>/dev/null || true
done
killall cfprefsd 2>/dev/null || true
green "      OK"
echo ""

# ---------------------------------------------------------------------------
# 4. Lanzar la app (para que aparezca en las listas de permisos de Settings)
# ---------------------------------------------------------------------------
cyan "[4/5] Lanzando ${APP_NAME}..."
if [ ! -d "$APP_PATH" ]; then
    red "      ERROR: no encuentro ${APP_PATH}"
    red "      Ejecuta primero: bash scripts/install.sh"
    exit 1
fi
open "$APP_PATH"
sleep 2
green "      OK"
echo ""

# ---------------------------------------------------------------------------
# 5. Abrir Settings y guiar al usuario
# ---------------------------------------------------------------------------
cyan "[5/5] Abriendo Ajustes del Sistema..."
echo ""
yellow "  ⚠️  AHORA TÚ:"
echo ""
yellow "  PASO A) Se abrirá 'Grabación de Pantalla'"
echo "          → Busca '${APP_NAME}' en la lista y ACTIVA el switch."
echo "          → Si te pregunta, pulsa 'Salir y volver a abrir'."
echo ""
read -p "  Pulsa ENTER cuando estés listo para abrir 'Grabación de Pantalla'..."
open "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
echo ""
read -p "  Cuando hayas activado el switch, pulsa ENTER para continuar..."
echo ""

yellow "  PASO B) Se abrirá 'Accesibilidad'"
echo "          → Busca '${APP_NAME}' en la lista y ACTIVA el switch."
echo "          → Necesario para el atajo global ⌃⌘V y para auto-pegar."
echo ""
read -p "  Pulsa ENTER para abrir 'Accesibilidad'..."
open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
echo ""
read -p "  Cuando hayas activado el switch, pulsa ENTER para continuar..."
echo ""

# ---------------------------------------------------------------------------
# Relanzar app con permisos frescos
# ---------------------------------------------------------------------------
cyan "Reiniciando ${APP_NAME} para que pille los permisos nuevos..."
osascript -e "tell application \"${APP_NAME}\" to quit" 2>/dev/null || true
sleep 1
pkill -9 -f "${APP_NAME}" 2>/dev/null || true
sleep 1
open "$APP_PATH"
sleep 1
echo ""

green "================================================================"
green "  ¡Listo, cabrón!"
green "================================================================"
echo ""
echo "  Atajos activos:"
echo "    ⌃⌘V    → Historial del portapapeles"
echo "    ⌘⇧4   → Captura de selección (al portapapeles + Escritorio)"
echo "    ⌘⇧3   → Captura de pantalla completa"
echo "    ⌘⇧5   → Captura de ventana"
echo ""
echo "  Si algo no funciona, mira los logs:"
echo "    log stream --predicate 'subsystem == \"${BUNDLE_ID}\"' --info"
echo ""
yellow "  💡 Si los atajos ⌘⇧3/4/5 siguen abriendo el screenshot nativo de macOS,"
yellow "     cierra sesión y vuelve a entrar — macOS cachea los atajos hasta entonces."
echo ""

#!/bin/bash
# Elimina ClipFlow y sus datos

set -euo pipefail

echo "==> Cerrando ClipFlow si está activo…"
osascript -e 'tell application "ClipFlow" to quit' 2>/dev/null || true
sleep 1

if [ -d "/Applications/ClipFlow.app" ]; then
    echo "==> Eliminando /Applications/ClipFlow.app"
    rm -rf "/Applications/ClipFlow.app"
fi

read -p "¿Eliminar también el historial y datos? (y/N) " yn
case $yn in
    [Yy]*)
        rm -rf "$HOME/Library/Application Support/ClipFlow"
        defaults delete com.unixcision.clipflow 2>/dev/null || true
        echo "==> Datos eliminados"
        ;;
esac

echo "✅ Desinstalación completa"

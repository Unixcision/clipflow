#!/bin/bash
# Compila, empaqueta e instala ClipFlow en /Applications

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_DIR"

bash scripts/build-app.sh

APP="dist/ClipFlow.app"
DEST="/Applications/ClipFlow.app"

if [ -d "$DEST" ]; then
    echo "==> Cerrando instancia previa…"
    osascript -e 'tell application "ClipFlow" to quit' 2>/dev/null || true
    sleep 1
    rm -rf "$DEST"
fi

echo "==> Copiando a /Applications…"
cp -R "$APP" "$DEST"

echo "==> Lanzando ClipFlow…"
open "$DEST"

cat <<'EOF'

✅ ClipFlow instalado en /Applications/ClipFlow.app

Atajos por defecto:
  ⌘+⌃+V   → Abrir historial del portapapeles
  ⌘+⇧+4   → Captura de selección (al portapapeles + Escritorio)
  ⌘+⇧+3   → Captura de pantalla completa
  ⌘+⇧+5   → Captura de ventana

⚠️  IMPORTANTE: Para evitar conflictos con los atajos nativos de captura
de macOS, ve a Ajustes del Sistema → Teclado → Atajos → Capturas de pantalla
y desactiva los atajos de "Guardar imagen de…" que coincidan.

Permisos necesarios (concede cuando macOS los pida):
  - Accesibilidad (para atajos globales y simular ⌘V al pegar)
  - Grabación de pantalla (para las capturas)

EOF

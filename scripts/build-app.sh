#!/bin/bash
# Empaqueta el binario Swift como un bundle .app instalable

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="ClipFlow"
BUNDLE_ID="com.unixcision.clipflow"

cd "$PROJECT_DIR"

echo "==> Compilando en modo release..."
if swift build -c release --arch arm64 --arch x86_64 2>/dev/null; then
    BINARY_PATH=".build/apple/Products/Release/${APP_NAME}"
else
    swift build -c release
    BINARY_PATH=".build/release/${APP_NAME}"
fi

if [ ! -f "$BINARY_PATH" ]; then
    echo "[ERROR] No encuentro el binario en $BINARY_PATH"
    exit 1
fi

APP_DIR="dist/${APP_NAME}.app"
echo "==> Construyendo bundle en $APP_DIR"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

cp "$BINARY_PATH" "$APP_DIR/Contents/MacOS/${APP_NAME}"
cp "Resources/Info.plist" "$APP_DIR/Contents/Info.plist"

if [ -f "Resources/AppIcon.icns" ]; then
    cp "Resources/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"
fi

# Firma. Esto importa más de lo que parece: macOS asocia los permisos de
# Accesibilidad y Grabación de pantalla al "designated requirement" de la app.
# Con firma ad-hoc ese requisito es el cdhash del binario, así que CADA
# recompilación produce una app que TCC considera distinta: el permiso deja de
# aplicar aunque la casilla siga marcada en Ajustes del Sistema. Firmando con un
# certificado estable el requisito pasa a basarse en el certificado y los
# permisos sobreviven a las actualizaciones.
if [ -z "${CLIPFLOW_SIGN_IDENTITY:-}" ]; then
    CLIPFLOW_SIGN_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null \
        | grep "Apple Development" | head -1 | sed -E 's/.*"(.*)"/\1/')"
fi

if [ -n "${CLIPFLOW_SIGN_IDENTITY:-}" ]; then
    echo "==> Firmando con identidad estable: $CLIPFLOW_SIGN_IDENTITY"
    codesign --force --sign "$CLIPFLOW_SIGN_IDENTITY" "$APP_DIR"
else
    echo "==> [AVISO] Sin identidad de firma: se firma ad-hoc."
    echo "    Los permisos de Accesibilidad y Grabación de pantalla se romperán"
    echo "    en cada actualización. Exporta CLIPFLOW_SIGN_IDENTITY para evitarlo."
    codesign --force --sign - "$APP_DIR"
fi

echo "==> Requisito designado resultante:"
codesign -d -r- "$APP_DIR" 2>&1 | grep "designated" || true

echo ""
echo "[OK] Bundle listo: $APP_DIR"
echo ""
echo "Para instalar:"
echo "  cp -R $APP_DIR /Applications/"
echo "  open /Applications/${APP_NAME}.app"

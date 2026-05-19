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

echo "==> Firmando ad-hoc..."
codesign --force --deep --sign - "$APP_DIR"

echo ""
echo "[OK] Bundle listo: $APP_DIR"
echo ""
echo "Para instalar:"
echo "  cp -R $APP_DIR /Applications/"
echo "  open /Applications/${APP_NAME}.app"

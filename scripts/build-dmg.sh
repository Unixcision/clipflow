#!/bin/bash
# build-dmg.sh — Empaqueta ClipFlow como DMG instalable para distribución

set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="ClipFlow"
VERSION="1.0.0"
DMG_NAME="${APP_NAME}-${VERSION}"
DOWNLOADS="${HOME}/Downloads"

cd "$PROJECT_DIR"

echo "==> [1/4] Compilando bundle .app universal..."
bash scripts/build-app.sh > /dev/null

if [ ! -d "dist/${APP_NAME}.app" ]; then
    echo "[ERROR] Bundle no construido"
    exit 1
fi

# ---------------------------------------------------------------------------
# Staging directory — lo que verá el usuario al abrir el DMG
# ---------------------------------------------------------------------------
STAGING="dist/dmg-staging"
rm -rf "$STAGING"
mkdir -p "$STAGING"

echo "==> [2/4] Preparando staging..."

# 1. La app
cp -R "dist/${APP_NAME}.app" "$STAGING/"

# 2. Symlink a /Applications (para drag-and-drop)
ln -s /Applications "$STAGING/Applications"

# 3. Scripts útiles
mkdir -p "$STAGING/Scripts"
cp scripts/grant-permissions.sh "$STAGING/Scripts/"
cp scripts/disable-native-screenshot-shortcuts.sh "$STAGING/Scripts/"
cp scripts/enable-native-screenshot-shortcuts.sh "$STAGING/Scripts/"
cp scripts/uninstall.sh "$STAGING/Scripts/"

# 4. README
cat > "$STAGING/README.txt" <<'EOF'
========================================================================
  ClipFlow — Clipboard history + screenshot tool for macOS
========================================================================

INSTALLATION (3 steps):

  1. Drag "ClipFlow.app" into the "Applications" folder shown on the
     right (alias to /Applications).

  2. In Finder, open Applications, RIGHT-CLICK on ClipFlow → "Open".
     macOS will warn that the developer can't be verified (the app is
     ad-hoc signed, not with a $99/year Developer ID). Click "Open"
     anyway.

     (If "Open" isn't in the menu: System Settings → Privacy & Security
     → scroll down → "Open Anyway".)

  3. Open Terminal (⌘+Space → type "Terminal" → Enter) and run:

        bash /Volumes/ClipFlow*/Scripts/grant-permissions.sh

     This guides you through the 2 required permissions (Screen
     Recording + Accessibility). You only need to flip 2 switches.

========================================================================

USAGE:

  ⌃⌘V    → Open clipboard history (text and images)
  ⌘⇧4   → Selection screenshot (clipboard + ~/Desktop/Screenshots/)
  ⌘⇧3   → Full-screen screenshot
  ⌘⇧5   → Window screenshot

  Menubar icon (top-right) for preferences and quit.

========================================================================

WHAT IT DOES:

  - Keeps the last 100 items you copy (text, images, links, files).
    Hit ⌃⌘V to see them and click to paste — single click pastes
    directly into the app you were typing in.
  - Pinned items don't count against the 100 limit.
  - Screenshots save to ~/Desktop/Screenshots/ AND copy to clipboard
    simultaneously — you can paste immediately or grab the file later.
  - Lives in the menubar, not the Dock. Optional launch-at-login.
  - 100% local. No cloud. Data lives in
    ~/Library/Application Support/ClipFlow/

========================================================================

TROUBLESHOOTING:

  - "macOS says the app is damaged": right-click → Open, NOT double
    click. If that fails, run in Terminal:
      xattr -dr com.apple.quarantine /Applications/ClipFlow.app

  - ⌘⇧3/4/5 still launches the native screenshot tool: the
    grant-permissions.sh script disables those. If it still happens,
    log out (Apple menu → Log Out) and log back in.

  - "Screen Recording permission denied": run grant-permissions.sh
    again, flip the toggle, and restart the app from the menubar.

  - To uninstall: bash Scripts/uninstall.sh

========================================================================

REQUIREMENTS:

  macOS 14 (Sonoma) or later. Universal binary (Intel + Apple Silicon).

  Source code & latest releases:
  https://github.com/Unixcision/clipflow

========================================================================
EOF

# ---------------------------------------------------------------------------
# Crear DMG
# ---------------------------------------------------------------------------
echo "==> [3/4] Creando DMG..."

DMG_PATH="${DOWNLOADS}/${DMG_NAME}.dmg"
rm -f "$DMG_PATH"

# Crear DMG temporal R/W para personalizar
TMP_DMG="dist/${DMG_NAME}-tmp.dmg"
rm -f "$TMP_DMG"

hdiutil create -volname "$APP_NAME" \
    -srcfolder "$STAGING" \
    -ov \
    -format UDRW \
    -fs HFS+ \
    "$TMP_DMG" > /dev/null

# Convertir a read-only comprimido para distribución
hdiutil convert "$TMP_DMG" \
    -format UDZO \
    -imagekey zlib-level=9 \
    -o "$DMG_PATH" > /dev/null

rm -f "$TMP_DMG"
rm -rf "$STAGING"

# ---------------------------------------------------------------------------
# Resumen
# ---------------------------------------------------------------------------
echo "==> [4/4] Verificando..."
SIZE=$(du -h "$DMG_PATH" | cut -f1)
echo ""
echo "================================================================"
echo "  ✅ DMG listo:"
echo ""
echo "     $DMG_PATH"
echo "     ($SIZE)"
echo ""
echo "  Envíaselo a tu colega. Las instrucciones de instalación están"
echo "  dentro del DMG como 'LÉEME.txt'."
echo "================================================================"

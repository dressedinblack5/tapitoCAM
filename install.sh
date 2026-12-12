#!/bin/bash
set -euo pipefail

REPO_URL="https://gitlab.com/dressedinblack/tapitoCAM"
ARCHIVE_URL="$REPO_URL/-/archive/main/tapitoCAM-main.tar.gz"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE:-$0}")" && pwd 2>/dev/null || pwd)"
PREFIX="${PREFIX:-$HOME/.local}"
BIN_DIR="$PREFIX/bin"

# ── Self-bootstrap: download repo if running via curl | bash ──
if [[ ! -f "$SCRIPT_DIR/tapitocam_gui.py" ]]; then
    echo "Running standalone — downloading tapitoCAM..."
    TMPDIR_INSTALL="$(mktemp -d)"
    trap 'rm -rf "$TMPDIR_INSTALL"' EXIT

    if command -v git &>/dev/null; then
        git clone --depth 1 "$REPO_URL.git" "$TMPDIR_INSTALL/src" 2>/dev/null
    elif command -v curl &>/dev/null; then
        curl -fsSL "$ARCHIVE_URL" | tar xz -C "$TMPDIR_INSTALL"
        mv "$TMPDIR_INSTALL"/tapitoCAM-main-* "$TMPDIR_INSTALL/src"
    elif command -v wget &>/dev/null; then
        wget -qO- "$ARCHIVE_URL" | tar xz -C "$TMPDIR_INSTALL"
        mv "$TMPDIR_INSTALL"/tapitoCAM-main-* "$TMPDIR_INSTALL/src"
    else
        echo "Error: git, curl, or wget is required to download tapitoCAM."
        exit 1
    fi

    SCRIPT_DIR="$TMPDIR_INSTALL/src"
    echo ""
fi

echo "=== tapitoCAM Installer ==="

# ── Check system dependencies ──
echo "[1/3] Checking system dependencies..."
if ! command -v mpv &>/dev/null; then
    echo "mpv not found. Install it first:"
    echo "  sudo apt install mpv   (Debian/Ubuntu)"
    echo "  sudo pacman -S mpv     (Arch)"
    exit 1
fi
echo "       mpv — found"

# ── Install Python dependencies ──
echo "[2/3] Installing Python dependencies..."

install_python_deps() {
    if [[ "$PREFIX" == "/usr/local" ]]; then
        python3 -m pip install --break-system-packages -r "$SCRIPT_DIR/requirements.txt"
    else
        python3 -m pip install --user -r "$SCRIPT_DIR/requirements.txt" 2>/dev/null ||
        python3 -m pip install --user --break-system-packages -r "$SCRIPT_DIR/requirements.txt"
    fi
}

if ! install_python_deps; then
    echo "Error: Failed to install Python dependencies."
    echo "Try using pipx instead:"
    echo "  pipx install pyside6 onvif-zeep pytapo keyring"
    exit 1
fi

# ── Install files ──
echo "[3/3] Installing tapitoCAM..."

# Install scripts
install -Dm755 "$SCRIPT_DIR/tapitocam.sh"         "$BIN_DIR/tapitocam"
install -Dm755 "$SCRIPT_DIR/tapitocam_gui.py"      "$BIN_DIR/tapitocam-gui"
install -Dm755 "$SCRIPT_DIR/tapitocam_cli.py"      "$BIN_DIR/tapitocam-cli-helper"

# Install shared modules (needed for imports)
install -Dm644 "$SCRIPT_DIR/cameraconfig.py"        "$BIN_DIR/cameraconfig.py"
install -Dm644 "$SCRIPT_DIR/cameradialog.py"        "$BIN_DIR/cameradialog.py"
install -Dm644 "$SCRIPT_DIR/cameratile.py"          "$BIN_DIR/cameratile.py"
install -Dm644 "$SCRIPT_DIR/styles.py"              "$BIN_DIR/styles.py"
install -Dm644 "$SCRIPT_DIR/utils.py"               "$BIN_DIR/utils.py"

DESKTOP_DIR="$PREFIX/share/applications"
install -d -m755 "$DESKTOP_DIR"
cat > "$DESKTOP_DIR/tapitoCAM.desktop" <<EOF
[Desktop Entry]
Name=tapitoCAM
Comment=TP-Link Tapo Camera RTSP Viewer & PTZ Controller
Exec=$BIN_DIR/tapitocam-gui
Icon=camera-web
Terminal=false
Type=Application
StartupNotify=true
Categories=AudioVideo;
EOF
chmod 644 "$DESKTOP_DIR/tapitoCAM.desktop"

echo ""
echo "Done!"
if [[ "$BIN_DIR" == "$HOME/.local/bin" ]]; then
    echo "Add ~/.local/bin to your PATH if not already:"
    echo '  export PATH="$HOME/.local/bin:$PATH"'
fi
echo ""
echo "Run:  tapitocam       (CLI)"
echo "      tapitocam-gui   (GUI)"
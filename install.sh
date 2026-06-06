#!/usr/bin/env bash

set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

info()  { echo "[info] $*"; }
warn()  { echo "[warn] $*"; }
done_() { echo "[done] $*"; }

# ---------------------------------------------------------------------------
# 1. Check apt dependencies
# ---------------------------------------------------------------------------
info "Checking apt dependencies..."

APT_DEPS=(
    python3
    python3-cairo
    python3-gi
    gir1.2-rsvg-2.0
    python3-pil
    python3-dbus
    dunst
    bluez
    dbus
    yaru-theme-icon
)

# pulseaudio-utils and wireplumber are only needed for --heal-audio support.
OPTIONAL_DEPS=(pulseaudio-utils wireplumber)

MISSING=()
for pkg in "${APT_DEPS[@]}"; do
    if ! dpkg -l "$pkg" 2>/dev/null | grep -q '^ii'; then
        MISSING+=("$pkg")
    fi
done

if [[ ${#MISSING[@]} -gt 0 ]]; then
    warn "Missing apt packages: ${MISSING[*]}"
    warn "Install with: sudo apt install ${MISSING[*]}"
else
    done_ "All apt dependencies present."
fi

MISSING_OPT=()
for pkg in "${OPTIONAL_DEPS[@]}"; do
    if ! dpkg -l "$pkg" 2>/dev/null | grep -q '^ii'; then
        MISSING_OPT+=("$pkg")
    fi
done
if [[ ${#MISSING_OPT[@]} -gt 0 ]]; then
    info "Optional packages for --heal-audio not installed: ${MISSING_OPT[*]}"
    info "Install with: sudo apt install ${MISSING_OPT[*]}"
fi

# ---------------------------------------------------------------------------
# 2. Generate sprites
# ---------------------------------------------------------------------------
info "Generating sprites into ~/.local/share/pbwidget ..."

if python3 "$REPO/scripts/gen_sprites.py" "$HOME/.local/share/pbwidget"; then
    done_ "Sprites generated."
else
    warn "Sprite generation failed — continuing. Run 'python3 $REPO/scripts/gen_sprites.py ~/.local/share/pbwidget' manually to debug."
fi

# ---------------------------------------------------------------------------
# 3. Install bins to /usr/local/bin/
# ---------------------------------------------------------------------------
info "Installing binaries to /usr/local/bin/ (requires sudo)..."

if sudo cp "$REPO/bin/pbwidget" "$REPO/bin/pbwatch" /usr/local/bin/ \
   && sudo chmod +x /usr/local/bin/pbwidget /usr/local/bin/pbwatch; then
    done_ "Binaries installed."
else
    warn "sudo install failed. Run manually:"
    warn "  sudo cp $REPO/bin/pbwidget $REPO/bin/pbwatch /usr/local/bin/"
    warn "  sudo chmod +x /usr/local/bin/pbwidget /usr/local/bin/pbwatch"
fi

# ---------------------------------------------------------------------------
# 4. Copy config
# ---------------------------------------------------------------------------
info "Setting up ~/.pbwidget config..."

if [[ -e "$HOME/.pbwidget" ]]; then
    warn "~/.pbwidget already exists — skipping. Edit it manually if needed."
else
    cp "$REPO/pbwidget.conf.example" "$HOME/.pbwidget"
    warn "→ Optionally edit ~/.pbwidget to set DEVICE_MAC (for widget title) and display options."
fi

# ---------------------------------------------------------------------------
# 5. Install systemd user services
# ---------------------------------------------------------------------------
info "Installing systemd user services..."

mkdir -p "$HOME/.config/systemd/user"

# Disable and remove the old bt-pixel-buds service if present (renamed to pbwatch).
if systemctl --user is-enabled bt-pixel-buds.service &>/dev/null; then
    systemctl --user disable --now bt-pixel-buds.service 2>/dev/null || true
    rm -f "$HOME/.config/systemd/user/bt-pixel-buds.service"
    info "Removed old bt-pixel-buds.service (replaced by pbwatch.service)."
fi

if cp "$REPO/systemd/pbwatch.service" "$HOME/.config/systemd/user/"; then
    if systemctl --user daemon-reload \
       && systemctl --user enable --now pbwatch.service; then
        done_ "systemd user service enabled and started."
        warn "→ Edit ~/.config/systemd/user/pbwatch.service and set --mac to your Pixel Buds MAC."
        warn "  Then run: systemctl --user restart pbwatch"
    else
        warn "systemctl enable/start failed. Try manually:"
        warn "  systemctl --user daemon-reload"
        warn "  systemctl --user enable --now pbwatch.service"
    fi
else
    warn "Failed to copy service file. Check that systemd/ directory exists in the repo."
fi

# ---------------------------------------------------------------------------
# 6. Patch dunstrc
# ---------------------------------------------------------------------------
info "Checking ~/.config/dunst/dunstrc..."

DUNSTRC="$HOME/.config/dunst/dunstrc"
DUNST_BLOCK='# pbwidget — show battery/ANC widget as image-only notification
[pbwidget]
    appname = pbwidget
    format = ""
    icon_position = left
    min_icon_size = 0
    max_icon_size = 300'

if [[ -f "$DUNSTRC" ]]; then
    if grep -q '\[pbwidget\]' "$DUNSTRC"; then
        info "dunstrc already contains [pbwidget] rule — skipping."
    else
        printf '\n%s\n' "$DUNST_BLOCK" >> "$DUNSTRC"
        pkill -USR1 dunst 2>/dev/null || true
        done_ "dunstrc patched and dunst reloaded."
    fi
else
    warn "~/.config/dunst/dunstrc not found. Add the following block manually:"
    echo ""
    echo "$DUNST_BLOCK"
    echo ""
fi

# ---------------------------------------------------------------------------
# 7. Final summary
# ---------------------------------------------------------------------------
echo ""
echo "----------------------------------------------------------------------"
echo " pbutils — install complete"
echo "----------------------------------------------------------------------"
echo " [x] apt dependency check"
echo " [x] sprites generated -> ~/.local/share/pbwidget/"
echo " [x] binaries -> /usr/local/bin/{pbwidget,pbwatch}"
echo " [x] systemd user service enabled"
echo " [x] dunstrc patched"
echo ""
echo " NEXT STEP: Edit ~/.config/systemd/user/pbwatch.service and set --mac"
echo "           to your Pixel Buds MAC.  Find it with:  bluetoothctl devices"
echo "           Then run:  systemctl --user restart pbwatch"
echo "----------------------------------------------------------------------"

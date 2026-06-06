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
    dunst
    bluez
    dbus
    pulseaudio-utils
    wireplumber
)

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

# ---------------------------------------------------------------------------
# 2. Check for pbpctrl
# ---------------------------------------------------------------------------
info "Checking for pbpctrl..."

if [[ ! -x "$HOME/.cargo/bin/pbpctrl" ]]; then
    warn "pbpctrl not found at ~/.cargo/bin/pbpctrl — install from https://github.com/linux-link-buds/pbpctrl/releases"
else
    done_ "pbpctrl found."
fi

# ---------------------------------------------------------------------------
# 3. Generate sprites
# ---------------------------------------------------------------------------
info "Generating sprites into ~/.local/share/pbwidget ..."

if python3 "$REPO/scripts/gen_sprites.py" "$HOME/.local/share/pbwidget"; then
    done_ "Sprites generated."
else
    warn "Sprite generation failed — continuing. Run 'python3 $REPO/scripts/gen_sprites.py ~/.local/share/pbwidget' manually to debug."
fi

# ---------------------------------------------------------------------------
# 4. Install bins to /usr/local/bin/
# ---------------------------------------------------------------------------
info "Installing binaries to /usr/local/bin/ (requires sudo)..."

if sudo cp "$REPO/bin/pbwidget" "$REPO/bin/bt-pixel-buds-anc" "$REPO/bin/bt-device-notify" /usr/local/bin/ \
   && sudo chmod +x /usr/local/bin/pbwidget /usr/local/bin/bt-pixel-buds-anc /usr/local/bin/bt-device-notify; then
    done_ "Binaries installed."
else
    warn "sudo install failed. Run manually:"
    warn "  sudo cp $REPO/bin/pbwidget $REPO/bin/bt-pixel-buds-anc $REPO/bin/bt-device-notify /usr/local/bin/"
    warn "  sudo chmod +x /usr/local/bin/pbwidget /usr/local/bin/bt-pixel-buds-anc /usr/local/bin/bt-device-notify"
fi

# ---------------------------------------------------------------------------
# 5. Copy config
# ---------------------------------------------------------------------------
info "Setting up ~/.pbwidget config..."

if [[ -e "$HOME/.pbwidget" ]]; then
    warn "~/.pbwidget already exists — skipping. Edit it manually if needed."
else
    cp "$REPO/pbwidget.conf.example" "$HOME/.pbwidget"
    warn "→ Edit ~/.pbwidget and set DEVICE_MAC to your Pixel Buds MAC (run: bluetoothctl devices)"
fi

# ---------------------------------------------------------------------------
# 6. Install systemd user services
# ---------------------------------------------------------------------------
info "Installing systemd user services..."

mkdir -p "$HOME/.config/systemd/user"

if cp "$REPO/systemd/bt-pixel-buds-anc.service" "$REPO/systemd/bt-device-notify.service" "$HOME/.config/systemd/user/"; then
    if systemctl --user daemon-reload \
       && systemctl --user enable --now bt-pixel-buds-anc.service bt-device-notify.service; then
        done_ "systemd user services enabled and started."
    else
        warn "systemctl enable/start failed. Try manually:"
        warn "  systemctl --user daemon-reload"
        warn "  systemctl --user enable --now bt-pixel-buds-anc.service bt-device-notify.service"
    fi
else
    warn "Failed to copy service files. Check that systemd/ directory exists in the repo."
fi

# ---------------------------------------------------------------------------
# 7. Patch dunstrc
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
# 8. Final summary
# ---------------------------------------------------------------------------
echo ""
echo "----------------------------------------------------------------------"
echo " Install complete"
echo "----------------------------------------------------------------------"
echo " [x] apt dependency check"
echo " [x] pbpctrl check"
echo " [x] sprites generated -> ~/.local/share/pbwidget/"
echo " [x] binaries -> /usr/local/bin/{pbwidget,bt-pixel-buds-anc,bt-device-notify}"
echo " [x] systemd user services enabled"
echo " [x] dunstrc patched"
echo ""
echo " NEXT STEP: Edit ~/.pbwidget and set DEVICE_MAC to your Pixel Buds MAC."
echo "           Find it with:  bluetoothctl devices"
echo "----------------------------------------------------------------------"

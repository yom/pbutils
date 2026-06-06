# pbwidget

Pixel Buds Pro battery and ANC status widget for Linux desktop notifications.

## What it is

pbwidget renders a PNG showing battery levels (left bud, case, right bud) and ANC mode, then fires a dunst notification. It updates automatically when buds connect, disconnect, change ANC mode, or a bud is put in or taken out of the case. Designed for Debian/Ubuntu with dunst and PipeWire/WirePlumber.

## Architecture

Three components work together to deliver real-time status updates without polling.

| Component | Type | Role |
|---|---|---|
| `pbwidget` | Python script, called on demand | Queries battery (via pbpctrl) and ANC state, renders PNG, fires dunst notification |
| `bt-device-notify` | systemd user service (bash) | Watches BlueZ D-Bus for connect/disconnect events; fires widget on connect, disconnect notification on disconnect; self-heals WirePlumber audio routing |
| `bt-pixel-buds-anc` | systemd user service (Python) | Holds RFCOMM channel 2 open; decodes ANC state and bud placement from the Fast Pair Message Stream; triggers widget refresh on any change |

```
Pixel Buds ──RFCOMM──► bt-pixel-buds-anc ──► /tmp/pbwidget-anc
           ──D-Bus───► bt-device-notify   ──┐
                                             ├──► pbwidget ──► /tmp/pbwidget.png ──► dunst
                                pbpctrl ─────┘
```

## Dependencies

### apt packages

| Package | Purpose |
|---|---|
| `python3-cairo` | Cairo rendering engine |
| `python3-gi` | GObject introspection bindings |
| `gir1.2-rsvg-2.0` | SVG rendering (battery + ear icons) |
| `python3-pil` | Sprite sheet generation |
| `dunst` | Notification daemon |
| `bluez` | Bluetooth stack (RFCOMM + bluetoothctl) |
| `dbus` | D-Bus daemon (bt-device-notify) |
| `pulseaudio-utils` | `pactl` for audio routing |
| `wireplumber` | PipeWire session manager |

Install all at once:
```bash
sudo apt install python3-cairo python3-gi gir1.2-rsvg-2.0 python3-pil dunst bluez dbus pulseaudio-utils wireplumber
```

### Icon theme

pbwidget uses `battery-level-*-symbolic` SVGs from `scalable/status/` and `hearing-symbolic` from `scalable/org.gnome.Settings/`. The default theme is **Yaru**:

```bash
sudo apt install yaru-theme-icon
```

Any icon theme with these icons works — set `ICON_THEME` in `~/.pbwidget`.

### pbpctrl

pbpctrl reads the Pixel Buds battery level over Bluetooth. Install the pre-built binary from the releases page: https://github.com/linux-link-buds/pbpctrl/releases

Place it at `~/.cargo/bin/pbpctrl`.

## Install

```bash
git clone https://github.com/YOUR_USERNAME/pbwidget.git
cd pbwidget
./install.sh
```

`install.sh` requires `sudo` to copy scripts to `/usr/local/bin/`. It will:
- Generate the sprite sheet into `~/.local/share/pbwidget/`
- Install `pbwidget`, `bt-pixel-buds-anc`, `bt-device-notify` to `/usr/local/bin/`
- Create `~/.pbwidget` from the template (if not already present)
- Enable the two systemd user services
- Patch `~/.config/dunst/dunstrc` with a display rule

After install, edit `~/.pbwidget` and set your device's Bluetooth MAC address:

```bash
# Find your MAC:
bluetoothctl devices
# Then edit:
nano ~/.pbwidget  # set DEVICE_MAC="XX:XX:XX:XX:XX:XX"
```

## Configuration

All settings live in `~/.pbwidget` (bash key=value syntax). The file is created from `pbwidget.conf.example` on first install.

| Key | Default | Description |
|---|---|---|
| `DEVICE_MAC` | `AB:CD:EF:01:23:45` | Bluetooth MAC address of your Pixel Buds |
| `BG_COLOR` | `#1e1e2e` | Notification background colour |
| `TEXT_COLOR` | `#cdd6f4` | Label and percentage text colour |
| `ACCENT_COLOR` | `#89b4fa` | Active ANC mode highlight colour |
| `RING_COLOR` | `#ffffff20` | Battery gauge track colour (8-digit hex supports alpha) |
| `OPACITY` | `0.0` | PNG background opacity (0.0 = transparent, 1.0 = solid) |
| `AUTO_CLOSE` | `5000` | Milliseconds before dunst auto-dismisses the notification (0 = sticky) |
| `IMAGE_SIZE` | `300` | Width of the rendered PNG in pixels |
| `ICON_THEME` | `Yaru` | Icon theme name for battery and ear icons |
| `BATTERY_WARN` | `50` | Battery % at which the gauge arc turns yellow |
| `BATTERY_CRITICAL` | `10` | Battery % at which the gauge arc turns red |
| `ANC_ADAPTIVE` | `auto` | Whether to show the Adaptive ANC mode: `auto` (detect from device), `true` (always), `false` (never) |

## Troubleshooting

**Audio not routing to buds after connect**
bt-device-notify automatically detects when WirePlumber fails to register the Bluetooth audio sink and restarts it. You'll see a brief "Audio routing failed — Restarting WirePlumber…" notification if this happens. No manual action needed.

**Widget not updating / RFCOMM busy**
If bt-pixel-buds-anc can't acquire the RFCOMM connection (e.g. another process holds it), it retries every 5 seconds. Check its status:
```bash
systemctl --user status bt-pixel-buds-anc
journalctl --user -u bt-pixel-buds-anc -n 30
```

**Icon theme icons missing**
If battery or ear icons appear blank, the configured `ICON_THEME` doesn't have the required SVGs. Either install Yaru (`sudo apt install yaru-theme-icon`) or set `ICON_THEME` in `~/.pbwidget` to a theme that has them. Test with:
```bash
ls /usr/share/icons/YOUR_THEME/scalable/status/battery-level-50-symbolic.svg
ls /usr/share/icons/YOUR_THEME/scalable/org.gnome.Settings/hearing-symbolic.svg
```

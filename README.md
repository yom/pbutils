# pbwidget

Shows your Pixel Buds battery levels and noise cancellation mode as a desktop notification, using dunst. Updates automatically whenever something changes — buds connecting, ANC mode switching, a bud going back in the case.

The project is split into two programs:

- **pbwatch** — monitors the Pixel Buds RFCOMM channel and writes battery/ANC state to disk. Configured entirely via CLI flags; has no config file.
- **pbwidget** — reads pbwatch's state files, renders a PNG, and fires a dunst notification. Configured via `~/.pbwidget`.

## Before you start

You'll need a few things installed:

```bash
sudo apt install python3-cairo python3-gi gir1.2-rsvg-2.0 python3-pil python3-dbus dunst bluez dbus pulseaudio-utils wireplumber yaru-theme-icon
```


## Install

```bash
git clone https://github.com/YOUR_USERNAME/pbwidget.git
cd pbwidget
./install.sh
```

The script will ask for your password once to copy the programs to `/usr/local/bin/`. It also sets up a background service (`pbwatch`) that starts automatically with your session and keeps the widget up to date.

After install, edit the service file to set your Pixel Buds MAC address:

```bash
# Find your MAC:
bluetoothctl devices

# Edit the service file and set --mac:
$EDITOR ~/.config/systemd/user/pbwatch.service

# Apply the change:
systemctl --user restart pbwatch
```

## Configuration

Display settings are in `~/.pbwidget`:

- `DEVICE_MAC` — *(optional)* Bluetooth address of your buds; used only to look up the device name for the widget title. If unset and `DEVICE_LABEL` is also unset, no title is shown.
- `DEVICE_LABEL` — label shown at the top of the widget; leave empty to use the device's Bluetooth name (its `Device.Alias`, which you can customise with `bluetoothctl set-alias "Pixel Buds"`)
- `BG_COLOR` — background colour of the notification
- `TEXT_COLOR` — colour of the labels and percentages
- `ACCENT_COLOR` — highlight colour for the active ANC mode
- `RING_COLOR` — colour of the battery gauge track (supports transparency with 8-digit hex)
- `OPACITY` — background opacity: `0.0` is fully transparent, `1.0` is solid
- `AUTO_CLOSE` — how long in milliseconds before the notification disappears (0 = stays until dismissed)
- `IMAGE_SIZE` — width of the notification image in pixels
- `ICON_THEME` — icon theme to use for battery and ear icons (default: `Yaru`)
- `BATTERY_WARN` — battery percentage at which the gauge turns yellow
- `BATTERY_CRITICAL` — battery percentage at which the gauge turns red
- `ANC_ADAPTIVE` — controls the Adaptive ANC button: `auto` detects support from the device, `true` always shows it, `false` hides it

## Customising the trigger command

By default, `pbwatch` runs `pbwidget` whenever it detects a state change, and `pbwidget --disconnected` when the buds disconnect. You can replace either with any command using `--on-update` and `--on-disconnect`:

```
--on-update CMD       command run on battery/ANC/placement change (default: pbwidget)
--on-disconnect CMD   command run on disconnect (default: pbwidget --disconnected)
```

To change the commands for the background service, create a systemd override:

```bash
systemctl --user edit pbwatch
```

Then add:

```ini
[Service]
ExecStart=
ExecStart=/usr/local/bin/pbwatch --mac AB:CD:EF:01:23:45 --on-update "my-script" --on-disconnect "my-script --disconnected"
```

The blank `ExecStart=` before the new one is required by systemd to clear the original value.

## Troubleshooting

**Audio doesn't switch to the buds when they connect.**
This usually means WirePlumber had a hiccup registering the Bluetooth audio device. pbwatch detects this automatically and restarts WirePlumber — you'll see a brief "Audio routing failed" notification when it happens. No action needed.

**The widget stops updating.**
The background service may have lost its connection to the buds and failed to reconnect. Check what's happening with:

```bash
systemctl --user status pbwatch
journalctl --user -u pbwatch -n 30
```

**Battery or ear icons are missing.**
The icon theme set in `ICON_THEME` doesn't include the required icons. Install the default theme with `sudo apt install yaru-theme-icon`, or point `ICON_THEME` to one you already have installed.

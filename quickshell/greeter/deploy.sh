#!/usr/bin/env bash
# Install the Marble greeter. Run as root (sudo). Idempotent.
#
#   /etc/greetd/config.toml        greetd → Hyprland (greeter) on VT1
#   /etc/greetd/hyprland.lua       the greeter's bare compositor
#   /etc/greetd/marble/            the greeter: shell.qml, Theme, Flora,
#                                  the flora frames, and the colours
#   /usr/local/share/fonts/marble  Fraunces + Monaspace for the greeter user
#   /usr/local/share/icons/Marble  the Marble cursor
set -euo pipefail
src=$(dirname "$(readlink -f "$0")")
qs=$(dirname "$src")
home=$(getent passwd "${SUDO_USER:-x_x}" | cut -d: -f6)

install -d /etc/greetd/marble/components /etc/greetd/marble/assets
install -m644 "$src/config.toml" /etc/greetd/config.toml
install -m644 "$src/hyprland.lua" /etc/greetd/hyprland.lua
install -m644 "$src/shell.qml" "$src/greeter.json" /etc/greetd/marble/
install -m644 "$qs/Theme.qml" /etc/greetd/marble/Theme.qml
install -m644 "$qs/components/Flora.qml" /etc/greetd/marble/components/Flora.qml
rm -rf /etc/greetd/marble/assets/flora
cp -r "$qs/assets/flora" /etc/greetd/marble/assets/flora
install -m644 "$home/.config/theme/out/dark/colors.json" /etc/greetd/marble/colors.json
chmod -R a+rX /etc/greetd

install -d /usr/local/share/fonts/marble
cp -r "$home/.local/share/fonts/fraunces" "$home/.local/share/fonts/monaspace" /usr/local/share/fonts/marble/
chmod -R a+rX /usr/local/share/fonts/marble
fc-cache -f /usr/local/share/fonts/marble >/dev/null

# the Marble cursor (theme/cursors/recolor.py), for the greeter user too
rm -rf /usr/local/share/icons/Marble
install -d /usr/local/share/icons
cp -a "$home/.local/share/icons/Marble" /usr/local/share/icons/Marble
chmod -R a+rX /usr/local/share/icons/Marble
echo "deployed"

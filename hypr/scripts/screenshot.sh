#!/usr/bin/env bash
set -euo pipefail

output=${1:-eDP-1}
directory=${2:-"$HOME/Pictures/Screenshots"}
mkdir -p -- "$directory"
file=$(mktemp --suffix=.png "$directory/$(date +%Y-%m-%d_%H-%M-%S)-XXXXXX")

# Selecting the output by name lets grim use its Wayland transform.
if ! grim -o "$output" "$file"; then
    rm -f -- "$file"
    notify-send -a Hyprshot 'Screenshot failed' "Could not capture $output."
    exit 1
fi

wl-copy --type image/png < "$file"
notify-send -a Hyprshot -i "$file" 'Screenshot saved' "Saved to $file and copied to the clipboard."

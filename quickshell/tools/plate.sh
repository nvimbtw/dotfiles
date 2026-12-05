#!/usr/bin/env bash
# Render the plate and print it on paper: SVG -> PNG, then a fine
# monochrome grain soft-lit over it so the flat Marble fills read as ink
# on stock rather than pixels.   plate.sh OUT.png
set -eu
here=$(dirname "$(readlink -f "$0")")
out=${1:-$HOME/Pictures/wallpapers/marble/plate-i.png}
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
python3 "$here/plate.py" "$tmp/plate.svg"
rsvg-convert "$tmp/plate.svg" -o "$tmp/plate.png"
magick "$tmp/plate.png" \
  \( -size 2560x1600 xc:gray50 -seed 7 -attenuate 0.35 +noise Gaussian -colorspace Gray -blur 0x0.6 \) \
  -compose SoftLight -composite "$out"
echo "$out"

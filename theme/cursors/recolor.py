#!/usr/bin/env python3
"""Marble cursors: phinger-cursors (light) recoloured into Marble.

    python3 recolor.py SRC_THEME_DIR OUT_THEME_DIR

phinger's shapes are the reason to use it — slim, precise, a hairline edge,
nothing cartoonish. Two things kept it from belonging to this rice: a pure
white fill (the brightest thing on any screen here) and a rainbow busy
spinner. So, pixel by pixel through every frame of every size:

  neutral pixels   ramp from the frame tone to Marble's ink (fg) instead of
                   from black to white — the cursor is the same ink as text
  coloured pixels  snap to the nearest Marble accent by hue — the spinner
                   turns in blue, teal, green, sand, clay, terracotta…

Colours come from ~/.config/theme/out/dark/colors.json. Xcursor stores
premultiplied ARGB; sizes and hotspots are untouched, only pixels change.
"""
import colorsys, json, os, shutil, struct, sys

P = json.load(open(os.path.expanduser("~/.config/theme/out/dark/colors.json")))["palette"]
hexrgb = lambda h: tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))
INK, FRAME = hexrgb(P["fg"]), hexrgb(P["bg_dim"])
ACCENTS = [hexrgb(P[k]) for k in ("blue", "teal", "green", "yellow", "clay", "terracotta", "red", "violet", "pink")]
ACC_HUE = [colorsys.rgb_to_hsv(*(c / 255 for c in a))[0] for a in ACCENTS]

cache = {}


def recolor(r, g, b):
    key = (r << 16) | (g << 8) | b
    if key in cache:
        return cache[key]
    h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    if s < 0.18 or v < 0.12:
        out = tuple(round(f + (i - f) * v) for f, i in zip(FRAME, INK))
    else:
        d = [min(abs(h - a), 1 - abs(h - a)) for a in ACC_HUE]
        out = ACCENTS[d.index(min(d))]
    cache[key] = out
    return out


def convert(path_in, path_out):
    data = bytearray(open(path_in, "rb").read())
    assert data[:4] == b"Xcur"
    _, _, ntoc = struct.unpack_from("<III", data, 4)
    for i in range(ntoc):
        typ, _, pos = struct.unpack_from("<III", data, 16 + 12 * i)
        if typ != 0xFFFD0002:
            continue
        w, h = struct.unpack_from("<II", data, pos + 16)
        start = pos + 36
        for p in range(start, start + 4 * w * h, 4):
            b, g, r, a = data[p], data[p + 1], data[p + 2], data[p + 3]
            if not a:
                continue
            # un-premultiply, recolour, premultiply again
            R, G, B = recolor(min(255, r * 255 // a), min(255, g * 255 // a), min(255, b * 255 // a))
            data[p], data[p + 1], data[p + 2] = B * a // 255, G * a // 255, R * a // 255
    open(path_out, "wb").write(data)


def main():
    src, out = sys.argv[1], sys.argv[2]
    if os.path.exists(out):
        shutil.rmtree(out)
    os.makedirs(os.path.join(out, "cursors"))
    for name in sorted(os.listdir(os.path.join(src, "cursors"))):
        f = os.path.join(src, "cursors", name)
        t = os.path.join(out, "cursors", name)
        if os.path.islink(f):
            os.symlink(os.readlink(f), t)
        else:
            convert(f, t)
    with open(os.path.join(out, "index.theme"), "w") as fh:
        fh.write("[Icon Theme]\nName=Marble\nComment=phinger-cursors (light), recoloured in Marble ink and accents\nInherits=Adwaita\n")
    with open(os.path.join(out, "cursor.theme"), "w") as fh:
        fh.write("[Icon Theme]\nInherits=Marble\n")
    print("ok", len(cache), "colours")


if __name__ == "__main__":
    main()

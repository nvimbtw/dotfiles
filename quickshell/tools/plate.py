#!/usr/bin/env python3
"""The wallpaper: a botanical plate, drawn by the same hand as the shell's
flora (flora.py) so the desktop, the lock screen and the island are one
illustration.

    python3 plate.py OUT.svg [--w 2560 --h 1600]

Composition: a tall stem climbs out of the lower right and leans in over
the page; a lower stem answers it from the left; a few leaves have fallen
and lie half-curled on the ground; three blossoms open on a thin branch.
The upper middle stays empty — that is where the island lives — and the
caption sits in the margin like a plate number. Paper grain is added by
the caller (see plate.sh) so the SVG stays clean.
"""

import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import flora  # noqa: E402
from flora import C, INK, GROUND, Leaf, Sprig, Blossom, mix, smoothstep  # noqa: E402


def big_sprig(seed, base, lean, height, leaves, colors, stem_w=(11, 3.5)):
    """A stem from `base`, rising `height`, bending by `lean` (px of drift)."""
    bx, by = base
    top = (bx + lean, by - height)
    spine = [
        ((bx, by), (bx + lean * 0.05, by - height * 0.3), (bx + lean * 0.35, by - height * 0.55), (bx + lean * 0.6, by - height * 0.7)),
        ((bx + lean * 0.6, by - height * 0.7), (bx + lean * 0.8, by - height * 0.82), (bx + lean * 0.95, by - height * 0.93), top),
    ]
    r = random.Random(seed)
    specs = []
    for i in range(leaves):
        t = 0.1 + 0.8 * i / max(1, leaves - 1) + r.uniform(-0.03, 0.03)
        size = 1.0 - 0.55 * t
        specs.append(dict(t=min(0.97, t), side=(-1 if i % 2 else 1), len=300 * size, wid=122 * size,
                          color=colors[i % len(colors)], angle=r.uniform(48, 64), twig=22 * size + 6))
    specs.append(dict(t=0.995, side=1, len=112, wid=46, color=colors[0], angle=4, twig=12))
    return Sprig(seed=seed, spine=spine, leaves=specs, stem_w=stem_w, terminal=10)


def sprig_body(sprig, w, h):
    svg = sprig.render(sprig.frames() - 1, w, h, boil_seed=sprig.seed)
    return svg[svg.index(">") + 1: svg.rindex("</svg>")]


def blossom_body(seed, cx, cy, size, color=None):
    b = Blossom(seed=seed, color=color, size=48)
    svg = b.render(b.frames() - 1, size, size, boil_seed=seed)
    inner = svg[svg.index(">") + 1: svg.rindex("</svg>")]
    return f'<g transform="translate({cx - size / 2:.1f},{cy - size / 2:.1f})">{inner}</g>'


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "plate.svg"
    W, H = 2560, 1600
    parts = []

    # ground: the page, darkening toward the edges
    parts.append(f'''<defs>
      <radialGradient id="vig" cx="46%" cy="40%" r="75%">
        <stop offset="0" stop-color="{mix(GROUND, C["bg_raised"], 0.35)}"/>
        <stop offset="0.6" stop-color="{GROUND}"/>
        <stop offset="1" stop-color="{C["bg_dim"]}"/>
      </radialGradient>
    </defs>
    <rect width="{W}" height="{H}" fill="url(#vig)"/>''')

    # a faint ruled margin, like the edge of a printed plate
    m = 64
    parts.append(f'<rect x="{m}" y="{m + 60}" width="{W - 2 * m}" height="{H - 2 * m - 60}" fill="none" '
                 f'stroke="{C["edge_dim"]}" stroke-opacity="0.55" stroke-width="2"/>')

    # fallen leaves on the ground line, half curled
    r = random.Random(41)
    fallen = [
        (1180, 1440, -0.25, C["clay"], 0.22),
        (1420, 1462, 0.18, C["green"], 0.12),
        (980, 1470, 2.9, C["yellow"], 0.3),
        (1630, 1430, 3.4, C["green"], 0.18),
    ]
    for i, (x, y, ang, col, crumple) in enumerate(fallen):
        leaf = Leaf(900 + i, r.uniform(120, 160), r.uniform(48, 62), col)
        parts.append(leaf.svg(crumple, 1.0, ang, (x, y), random.Random(i)))

    # a faint stem behind everything, for depth — the same drawing at
    # watermark strength, like a second plate showing through the paper
    ghost = big_sprig(31, (1500, 1600), -160, 1240, leaves=9,
                      colors=[C["green"], C["teal"], C["green"]], stem_w=(9, 3))
    parts.append(f'<g opacity="0.16">{sprig_body(ghost, W, H)}</g>')

    # the tall stem, lower right, leaning in
    tall = big_sprig(7, (2140, 1600), -330, 1120, leaves=10,
                     colors=[C["green"], C["teal"], C["green"], C["yellow"], C["green"], C["clay"]])
    parts.append(sprig_body(tall, W, H))

    # the answering stem, lower left
    low = big_sprig(19, (420, 1600), 170, 660, leaves=6,
                    colors=[C["green"], C["clay"], C["teal"], C["green"]], stem_w=(9, 3))
    parts.append(sprig_body(low, W, H))

    # a thin flowering branch crossing from the left, three blossoms on it
    pts = flora.bezier((700, 1600), (720, 1380), (860, 1240), (1060, 1150), 40)
    boil = random.Random(3)
    d = flora.ribbon(flora.densify(pts, 3), 8, 3, random.Random(5), boil)
    parts.append(f'<path d="{d}" fill="{INK}"/>')
    for (x, y), s, seed in (((1062, 1148), 170, 3), ((905, 1225), 128, 8), ((760, 1352), 100, 12)):
        parts.append(blossom_body(seed, x, y, s))
    parts.append(f'<circle cx="700" cy="1598" r="7" fill="{INK}"/>')

    # the plate caption
    parts.append(f'''<g font-family="MonaspiceNe Nerd Font, monospace" font-size="22" letter-spacing="5" fill="{C["fg_muted"]}">
      <text x="{m + 36}" y="{m + 60 + 58}">PLATE  I</text>
    </g>
    <text x="{m + 36}" y="{m + 60 + 104}" font-family="Fraunces" font-style="italic" font-size="38" fill="{C["fg_dim"]}">Folia marmorea</text>
    <text x="{W - m - 36}" y="{H - m - 30}" text-anchor="end" font-family="MonaspiceNe Nerd Font, monospace" font-size="20" letter-spacing="4" fill="{C["fg_muted"]}" fill-opacity="0.8">MARBLE  ·  DARK</text>''')

    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">'
           + "".join(parts) + "</svg>")
    open(out, "w").write(svg)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Marble flora: hand-inked sprigs whose leaves unfurl like crumpled paper.

Writes one SVG per animation frame. The shell plays them back as stepped
stop-motion (each frame held, never tweened), which is what keeps the paper
reading as paper: a crumpled sheet opens in jolts, not in a smooth morph.

    python3 flora.py OUT_DIR [--sheet]

Everything is deterministic (seeded), except the per-frame "boil": a hair of
fresh jitter on the ink each frame, the way a hand-drawn animation never
traces the same line twice.

Colours are read from ~/.config/theme/out/dark/colors.json so the drawings
follow `theme sync` like everything else.
"""

import json
import math
import os
import random
import sys

COLORS = json.load(open(os.path.expanduser("~/.config/theme/out/dark/colors.json")))["palette"]


# ── colour helpers ────────────────────────────────────────────────────────────

def _rgb(h):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) for i in (0, 2, 4)]


def mix(a, b, t):
    """t=0 → a, t=1 → b."""
    ra, rb = _rgb(a), _rgb(b)
    return "#" + "".join(f"{round(x + (y - x) * t):02x}" for x, y in zip(ra, rb))


INK = COLORS["fg"]
GROUND = COLORS["bg"]


# ── geometry helpers ──────────────────────────────────────────────────────────

def rot(p, a, o=(0.0, 0.0)):
    x, y = p[0] - o[0], p[1] - o[1]
    c, s = math.cos(a), math.sin(a)
    return (o[0] + x * c - y * s, o[1] + x * s + y * c)


def lerp(a, b, t):
    return a + (b - a) * t


def smoothstep(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


class Noise:
    """Low-frequency 1-D wobble: a few sines with random phases."""

    def __init__(self, rng, amp, freqs=(1.3, 2.9, 6.1)):
        self.terms = [(amp / (i + 1), f, rng.uniform(0, math.tau)) for i, f in enumerate(freqs)]

    def __call__(self, t):
        return sum(a * math.sin(f * t * math.tau + p) for a, f, p in self.terms)


def fmt(pts):
    return " ".join(f"{x:.1f},{y:.1f}" for x, y in pts)


def ribbon(spine, w0, w1, rng, boil, wobble=0.9):
    """A filled, tapering brush stroke along `spine` — the ink line.

    Width runs w0 → w1 with a little pressure noise, and the spine itself is
    nudged sideways by a slow wobble plus per-frame boil. Returns an SVG path
    `d` closed around both edges, with round-ish caps from the dot terminals
    drawn separately.
    """
    n = len(spine)
    wob = Noise(rng, wobble)
    pressure = Noise(rng, 0.18)
    left, right = [], []
    for i, (x, y) in enumerate(spine):
        t = i / max(1, n - 1)
        a = spine[min(i + 1, n - 1)]
        b = spine[max(i - 1, 0)]
        dx, dy = a[0] - b[0], a[1] - b[1]
        ln = math.hypot(dx, dy) or 1
        nx, ny = -dy / ln, dx / ln
        off = wob(t) + boil.uniform(-0.35, 0.35)
        w = lerp(w0, w1, t) * (1 + pressure(t)) / 2
        cx, cy = x + nx * off, y + ny * off
        left.append((cx + nx * w, cy + ny * w))
        right.append((cx - nx * w, cy - ny * w))
    return "M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in left + right[::-1]) + " Z"


def densify(pts, step=3.0):
    out = [pts[0]]
    for a, b in zip(pts, pts[1:]):
        d = math.dist(a, b)
        k = max(1, int(d / step))
        for i in range(1, k + 1):
            out.append((lerp(a[0], b[0], i / k), lerp(a[1], b[1], i / k)))
    return out


def bezier(p0, p1, p2, p3, n=24):
    pts = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        pts.append((
            u ** 3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t ** 3 * p3[0],
            u ** 3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t ** 3 * p3[1],
        ))
    return pts


def wobbly_outline(pts, rng, boil, amp=0.7):
    """Closed ink outline: each vertex nudged, a touch of boil per frame."""
    out = []
    for x, y in pts:
        out.append((x + rng.uniform(-amp, amp) + boil.uniform(-0.3, 0.3),
                    y + rng.uniform(-amp, amp) + boil.uniform(-0.3, 0.3)))
    return out


# ── the leaf ──────────────────────────────────────────────────────────────────

class Leaf:
    """A faceted almond leaf that can be crumpled.

    Built in local space: base at the origin, midrib along +x to (length, 0).
    `crumple` 0 is flat and open; 1 is a balled-up scrap folded along its
    midrib, accordion-pleated, tip curled back over.
    """

    def __init__(self, seed, length, width, color, segs=5):
        self.rng = random.Random(seed)
        self.seed = seed
        self.length = length
        self.width = width
        self.color = color
        self.segs = segs
        r = self.rng
        # Fixed per-leaf irregularity — no two leaves the same almond.
        self.upper = [r.uniform(0.82, 1.12) for _ in range(segs + 1)]
        self.lower = [r.uniform(0.82, 1.12) for _ in range(segs + 1)]
        self.pleat = [r.uniform(0.55, 1.0) for _ in range(segs + 1)]
        self.facet = [r.uniform(-1, 1) for _ in range(4 * segs)]
        self.belly = r.uniform(0.38, 0.5)   # where along the leaf it is widest

    def _profile(self, t):
        # almond: zero at base and tip, widest at `belly`
        if t <= self.belly:
            s = math.sin(t / self.belly * math.pi / 2) ** 0.9
        else:
            s = math.cos((t - self.belly) / (1 - self.belly) * math.pi / 2) ** 0.75
        return s

    def geometry(self, crumple):
        c = smoothstep(crumple)
        n = self.segs
        # Open leaf: the flat almond.
        o_mid, o_up, o_lo = [], [], []
        for i in range(n + 1):
            t = i / n
            x = t * self.length
            w = self._profile(t) * self.width / 2
            o_mid.append((x, 0.0))
            o_up.append((x, -w * self.upper[i]))
            o_lo.append((x, w * self.lower[i]))
        # Crumpled: a jagged paper ball sitting at the leaf base. Its rim walks
        # round an irregular circle — the upper edge over the top, the lower
        # edge under — and every other station is pushed out or punched in,
        # which is what turns the facets into creased planes rather than a
        # smaller leaf. The midrib zig-zags through the middle of the wad.
        R = max(self.width * 0.42, self.length * 0.2)
        cx = R * 0.95
        b_mid, b_up, b_lo = [], [], []
        for i in range(n + 1):
            f = i / n
            jag_u = (1.18 if i % 2 else 0.78) * self.pleat[i] * 1.1
            jag_l = (0.8 if i % 2 else 1.15) * self.upper[i]
            a_u = math.pi - math.pi * f
            a_l = math.pi + math.pi * f
            b_up.append((cx + math.cos(a_u) * R * jag_u, math.sin(a_u) * -R * jag_u))
            b_lo.append((cx + math.cos(a_l) * R * jag_l, -math.sin(a_l) * R * jag_l * 0.9))
            b_mid.append((cx + (f - 0.5) * R * 1.1, (0.35 if i % 2 else -0.3) * R * self.pleat[i]))
        # pin the base so the leaf stays on its twig while it opens
        b_mid[0] = b_up[0] = b_lo[0] = (0.0, 0.0)

        def blend(a, b):
            return [(lerp(p[0], q[0], c), lerp(p[1], q[1], c)) for p, q in zip(a, b)]

        mid, up, lo = blend(o_mid, b_mid), blend(o_up, b_up), blend(o_lo, b_lo)
        # half-open stages keep a curl in the tip
        curl = math.sin(c * math.pi) * 0.9
        L = self.length

        def bend(p):
            k = max(0.0, p[0] / L) ** 2
            return rot(p, -curl * k, (p[0] * 0.4, 0))

        return [bend(p) for p in mid], [bend(p) for p in up], [bend(p) for p in lo]

    def svg(self, crumple, scale, angle, origin, boil, opacity=1.0):
        if scale <= 0.01:
            return ""
        mid, up, lo = self.geometry(crumple)
        c = smoothstep(crumple)

        def place(p):
            q = (p[0] * scale, p[1] * scale)
            q = rot(q, angle)
            return (q[0] + origin[0], q[1] + origin[1])

        mid = [place(p) for p in mid]
        up = [place(p) for p in up]
        lo = [place(p) for p in lo]

        out = []
        light = mix(self.color, INK, 0.12)
        shade = mix(self.color, GROUND, 0.42)
        deep = mix(self.color, GROUND, 0.62)
        # Facets. Open: one flat fill with the faintest facet variance (paper).
        # Crumpled: strong alternating planes — the creases catching light.
        k = 0
        # the fill sits a hair off the ink — a print, not a vector
        reg = (1.1 * scale, -0.8 * scale)
        for half, sign in ((up, 1), (lo, -1)):
            for i in range(self.segs):
                tri1 = [mid[i], half[i], half[i + 1]]
                tri2 = [mid[i], half[i + 1], mid[i + 1]]
                for tri in (tri1, tri2):
                    v = self.facet[k % len(self.facet)]
                    k += 1
                    if sign < 0:
                        base_t = 0.18 + 0.5 * c  # the underside goes into shadow as it tucks
                    else:
                        base_t = 0.0
                    t = base_t + c * (0.55 if (i + k) % 2 else 0.0) * (0.6 + 0.4 * abs(v)) + 0.05 * v
                    t = max(-0.15, min(0.85, t))
                    col = mix(self.color, GROUND, t) if t >= 0 else mix(self.color, INK, -t)
                    pts = [(x + reg[0], y + reg[1]) for x, y in tri]
                    out.append(f'<polygon points="{fmt(pts)}" fill="{col}" '
                               f'stroke="{col}" stroke-width="0.6" stroke-linejoin="round"/>')
        # crease lines (only while crumpled): faint dark folds across the paper
        if c > 0.05:
            for i in range(1, self.segs):
                if i % 2:
                    for half in (up, lo):
                        a, b = mid[i], half[i]
                        out.append(f'<path d="M{a[0]:.1f},{a[1]:.1f} L{b[0]:.1f},{b[1]:.1f}" '
                                   f'stroke="{deep}" stroke-opacity="{0.7 * c:.2f}" '
                                   f'stroke-width="{0.9 * scale:.2f}" stroke-linecap="round"/>')
        # midrib vein — a soft crease, darker than the leaf
        vein = densify(mid, 2.0)
        vr = random.Random(self.seed * 7)
        vd = ribbon(vein, 1.3 * scale, 0.3 * scale, vr, boil, wobble=0.3)
        out.append(f'<path d="{vd}" fill="{shade}" fill-opacity="0.9"/>')
        # ink outline — wobbly, closed, thin
        outline = up + lo[::-1]
        orng = random.Random(self.seed * 13)
        o = wobbly_outline(outline, orng, boil, amp=0.8 * scale)
        o = densify(o + [o[0]], 3.0)
        od = "M" + " L".join(f"{x:.1f},{y:.1f}" for x, y in o)
        out.append(f'<path d="{od}" fill="none" stroke="{INK}" stroke-width="{1.9 * scale:.2f}" '
                   f'stroke-linejoin="round" stroke-linecap="round"/>')
        g = "".join(out)
        if opacity < 1:
            return f'<g opacity="{opacity:.2f}">{g}</g>'
        return g


# ── the sprig ─────────────────────────────────────────────────────────────────

# Unfurl steps for one leaf, in frames. Each tuple: (crumple, scale).
# Starts as a tight scrap, swells, then opens in four jolts with a tiny
# overshoot on scale at the end — paper springing flat.
LEAF_STEPS = [
    (1.00, 0.35),
    (1.00, 0.62),
    (0.78, 0.80),
    (0.52, 0.92),
    (0.26, 1.02),
    (0.08, 1.04),
    (0.00, 1.00),
]


class Sprig:
    def __init__(self, seed, spine, leaves, stem_w=(4.2, 1.4), terminal=3.6):
        """spine: list of bezier control quads for the stem.
        leaves: list of dicts {t, side, len, wid, color, angle} — t along stem."""
        self.seed = seed
        pts = []
        for quad in spine:
            seg = bezier(*quad)
            pts += seg if not pts else seg[1:]
        self.stem = densify(pts, 2.5)
        self.leaves = leaves
        self.stem_w = stem_w
        self.terminal = terminal
        self.leaf_objs = [Leaf(seed * 101 + i, l["len"], l["wid"], l["color"]) for i, l in enumerate(leaves)]

    def point_at(self, t):
        i = min(len(self.stem) - 1, max(0, int(t * (len(self.stem) - 1))))
        a = self.stem[max(0, i - 1)]
        b = self.stem[min(len(self.stem) - 1, i + 1)]
        return self.stem[i], math.atan2(b[1] - a[1], b[0] - a[0])

    def frames(self, stem_frames=5, stagger=1):
        """Total frame count for a full unfurl."""
        return stem_frames + stagger * (len(self.leaves) - 1) + len(LEAF_STEPS) + 1

    def render(self, frame, width, height, stem_frames=5, stagger=1, boil_seed=0, bg=None):
        boil = random.Random(boil_seed * 9973 + frame)
        out = []
        if bg:
            out.append(f'<rect width="{width}" height="{height}" fill="{bg}"/>')
        # stem grows in steps (each step holds, like cut paper laid down)
        grown = min(1.0, (frame + 1) / stem_frames)
        n = max(2, int(len(self.stem) * grown))
        stem = self.stem[:n]
        srng = random.Random(self.seed)
        w0, w1 = self.stem_w
        d = ribbon(stem, w0, lerp(w0, w1, grown), srng, boil)
        # branches + leaves (branches appear with their leaf)
        leaf_svgs = []
        branch_paths = []
        terminals = [(self.stem[0], self.terminal)]
        for i, (spec, leaf) in enumerate(zip(self.leaves, self.leaf_objs)):
            if spec["t"] > grown:
                continue
            local = frame - stem_frames * spec["t"] - stagger * i * 0.6
            step = int(math.floor(local))
            if step < 0:
                continue
            crumple, scale = LEAF_STEPS[min(step, len(LEAF_STEPS) - 1)]
            p, ang = self.point_at(spec["t"])
            side = spec["side"]
            leaf_ang = ang + side * math.radians(spec.get("angle", 55))
            # the twig out to the leaf base
            twig_len = spec.get("twig", 9)
            base = (p[0] + math.cos(leaf_ang) * twig_len * min(1, scale + 0.3),
                    p[1] + math.sin(leaf_ang) * twig_len * min(1, scale + 0.3))
            mid = ((p[0] + base[0]) / 2 + math.cos(leaf_ang - side * 0.5) * 2,
                   (p[1] + base[1]) / 2 + math.sin(leaf_ang - side * 0.5) * 2)
            twig = densify(bezier(p, mid, mid, base, 8), 2)
            branch_paths.append(ribbon(twig, 2.4, 1.6, random.Random(self.seed + i), boil, wobble=0.3))
            # leaves fold back toward the stem while crumpled and swing out as they open
            swing = side * math.radians(28) * smoothstep(crumple)
            leaf_svgs.append(leaf.svg(crumple, scale, leaf_ang - swing, base, boil))
            terminals.append((p, 2.2))
        out.extend(leaf_svgs)
        out.append(f'<path d="{d}" fill="{INK}"/>')
        for bp in branch_paths:
            out.append(f'<path d="{bp}" fill="{INK}"/>')
        for (x, y), r in terminals:
            out.append(f'<circle cx="{x + boil.uniform(-.3, .3):.1f}" cy="{y + boil.uniform(-.3, .3):.1f}" r="{r}" fill="{INK}"/>')
        body = "".join(out)
        return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" '
                f'viewBox="0 0 {width} {height}">{body}</svg>')


# ── compositions ──────────────────────────────────────────────────────────────

C = COLORS


def lock_left():
    # climbs out of the bottom-left corner, leaning in, thinning as it rises
    return Sprig(
        seed=11,
        spine=[
            ((40, 640), (70, 560), (95, 500), (110, 430)),
            ((110, 430), (125, 360), (140, 300), (150, 230)),
            ((150, 230), (158, 170), (160, 130), (156, 90)),
        ],
        leaves=[
            dict(t=0.14, side=-1, len=92, wid=36, color=C["green"], angle=62),
            dict(t=0.26, side=1, len=84, wid=33, color=C["green"], angle=58),
            dict(t=0.40, side=-1, len=74, wid=30, color=C["teal"], angle=60),
            dict(t=0.52, side=1, len=66, wid=27, color=C["green"], angle=55),
            dict(t=0.65, side=-1, len=56, wid=23, color=C["yellow"], angle=58),
            dict(t=0.77, side=1, len=46, wid=19, color=C["green"], angle=52),
            dict(t=0.99, side=1, len=34, wid=15, color=C["green"], angle=10),
        ],
        stem_w=(6.0, 2.0),
        terminal=5,
    )


def lock_right():
    return Sprig(
        seed=23,
        spine=[
            ((250, 640), (225, 580), (205, 530), (195, 470)),
            ((195, 470), (185, 410), (182, 360), (176, 300)),
        ],
        leaves=[
            dict(t=0.18, side=1, len=86, wid=34, color=C["green"], angle=60),
            dict(t=0.34, side=-1, len=74, wid=30, color=C["clay"], angle=58),
            dict(t=0.52, side=1, len=62, wid=25, color=C["green"], angle=55),
            dict(t=0.70, side=-1, len=50, wid=21, color=C["teal"], angle=55),
            dict(t=0.99, side=-1, len=36, wid=15, color=C["green"], angle=12),
        ],
        stem_w=(5.5, 2.0),
        terminal=5,
    )


def sprig_small():
    # empty states: a single small stem, three leaves and a bud
    return Sprig(
        seed=5,
        spine=[((80, 252), (76, 205), (86, 150), (80, 100)), ((80, 100), (75, 75), (79, 58), (83, 46))],
        leaves=[
            dict(t=0.22, side=-1, len=58, wid=24, color=C["green"], angle=60),
            dict(t=0.42, side=1, len=52, wid=21, color=C["teal"], angle=58),
            dict(t=0.62, side=-1, len=44, wid=18, color=C["green"], angle=56),
            dict(t=0.78, side=1, len=36, wid=15, color=C["yellow"], angle=52),
            dict(t=0.99, side=1, len=26, wid=11, color=C["green"], angle=-8),
        ],
        stem_w=(4.2, 1.5),
        terminal=3.6,
    )


COMPOSITIONS = {
    "lock-left": (lock_left, 300, 640),
    "lock-right": (lock_right, 300, 640),
    "sprig": (sprig_small, 160, 260),
}


class Blossom:
    """The mark: five paper petals round an ink-ringed eye.

    Petals are Leaves — short and broad — so they crumple and open exactly
    like the foliage, going round the flower one after another. Drawn big
    and heavy-lined so it survives being shown at bar size (~18px).
    """

    def __init__(self, seed=3, petals=5, color=None, eye=None, size=48):
        self.seed = seed
        self.size = size
        self.n = petals
        self.color = color or C["pink"]
        self.eye = eye or C["terracotta_strong"]
        r = random.Random(seed)
        self.rot0 = r.uniform(0, math.tau)
        self.jit = [r.uniform(-0.12, 0.12) for _ in range(petals)]
        cols = [self.color, mix(self.color, C["violet_strong"], 0.25)]
        self.petals = [Leaf(seed * 31 + i, size * 0.36 * r.uniform(0.92, 1.04), size * 0.31, cols[i % 2], segs=4)
                       for i in range(petals)]

    def frames(self):
        return 2 + (self.n - 1) + len(LEAF_STEPS) + 1

    def render(self, frame, width, height, boil_seed=0, bg=None, **_):
        boil = random.Random(boil_seed * 9973 + frame)
        cx, cy = width / 2, height / 2
        s = width / self.size
        out = []
        if bg:
            out.append(f'<rect width="{width}" height="{height}" fill="{bg}"/>')
        for i, petal in enumerate(self.petals):
            step = frame - 2 - i
            if step < 0:
                continue
            crumple, scale = LEAF_STEPS[min(step, len(LEAF_STEPS) - 1)]
            ang = self.rot0 + i * math.tau / self.n + self.jit[i]
            # petals stand inward while crumpled and lie open as they unfold
            ang += 0.5 * smoothstep(crumple)
            base = (cx + math.cos(ang) * 2.2 * s, cy + math.sin(ang) * 2.2 * s)
            out.append(petal.svg(crumple, scale * s, ang, base, boil))
        # the eye grows in over the first two frames, then holds
        er = 5.6 * s * min(1.0, (frame + 1) / 2)
        ex, ey = cx + boil.uniform(-.25, .25) * s, cy + boil.uniform(-.25, .25) * s
        out.append(f'<circle cx="{ex:.1f}" cy="{ey:.1f}" r="{er:.1f}" fill="{self.eye}" '
                   f'stroke="{INK}" stroke-width="{2.0 * s:.2f}"/>')
        # three pollen dots in the eye
        if frame >= 2:
            pr = random.Random(self.seed)
            for k in range(3):
                a = pr.uniform(0, math.tau)
                d = pr.uniform(0.5, 2.6) * s
                out.append(f'<circle cx="{ex + math.cos(a) * d:.1f}" cy="{ey + math.sin(a) * d:.1f}" '
                           f'r="{0.9 * s:.2f}" fill="{INK}"/>')
        body = "".join(out)
        return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" '
                f'viewBox="0 0 {width} {height}">{body}</svg>')


COMPOSITIONS["blossom"] = (lambda: Blossom(), 48, 48)


def main():
    out_dir = sys.argv[1] if len(sys.argv) > 1 else "flora"
    os.makedirs(out_dir, exist_ok=True)
    manifest = {}
    for name, (make, w, h) in COMPOSITIONS.items():
        sp = make()
        n = sp.frames()
        d = os.path.join(out_dir, name)
        os.makedirs(d, exist_ok=True)
        for f in range(n):
            with open(os.path.join(d, f"{f:02d}.svg"), "w") as fh:
                fh.write(sp.render(f, w, h, boil_seed=sum(map(ord, name))))
        manifest[name] = {"frames": n, "width": w, "height": h}
    with open(os.path.join(out_dir, "manifest.json"), "w") as fh:
        json.dump(manifest, fh, indent=2)
    print(json.dumps(manifest))


if __name__ == "__main__":
    main()

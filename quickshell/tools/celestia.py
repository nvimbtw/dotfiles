"""Stepped paper astronomy for Marble. Run with python3 -B tools/celestia.py."""
import json
import math
from pathlib import Path
import random

from flora import COLORS as C, INK, bezier, fmt, ribbon, rot, smoothstep

OUT = Path(__file__).resolve().parents[1] / "assets" / "celestia"
GOLD, SKY, LILAC, RUST = (C[k] for k in ("yellow", "blue", "violet_strong", "terracotta_strong"))


def progress(frame, start, duration):
    return smoothstep((frame - start) / duration)


def arc(x, y, rx, ry, start=0, end=math.tau, tilt=0, steps=48):
    result = []
    for i in range(steps + 1):
        a = start + (end - start) * i / steps
        result.append(rot((x + rx * math.cos(a), y + ry * math.sin(a)), tilt, (x, y)))
    return result


class Plate:
    def __init__(self, frame):
        self.frame = frame
        self.boil = random.Random(734 + frame)
        self.body = []

    def dot(self, x, y, r, color=INK):
        if r > 0:
            self.body.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r:.2f}" fill="{color}"/>')

    def paper(self, points, color):
        self.body.append(f'<polygon points="{fmt(points)}" fill="{color}" stroke="{color}" stroke-width=".28"/>')

    def line(self, points, color, weight=1, amount=1, wobble=.45):
        n = round(amount * (len(points) - 1))
        if n < 1:
            return
        d = ribbon(points[:n + 1], weight, weight * .68, random.Random(29), self.boil, wobble)
        self.body.append(f'<path d="{d}" fill="{color}"/>')

    def star(self, x, y, size, angle=0, start=None, color=GOLD):
        # Four independently hinged points. Each catches light on one side
        # and a colder shadow on the back of its crease.
        if size < .5:
            return
        origin = x, y
        corners = []
        for i in range(4):
            t = 1 if start is None else progress(self.frame, start + i * 1.5, 5)
            a = angle + math.pi * i / 2 + (1 - t) * .46
            radius = size * (.19 + .81 * t) * (1, .84, .97, .87)[i]
            corners.append(rot((x + self.boil.uniform(-.45, .45), y - radius), a, origin))
            v = size * (.13 + .15 * t)
            corners.append(rot((x + v, y - v * .9), angle + math.pi * i / 2, origin))
        for i, p in enumerate(corners):
            self.paper([origin, p, corners[(i + 1) % 8]], (color, SKY, color, C["blue_dim"])[i % 4])
        self.line(corners + corners[:1], INK, max(1, size * .08), wobble=.16)
        self.dot(x, y, size * .09)

    def dust(self, width, height, count, seed):
        rng = random.Random(seed)
        for i in range(count):
            x, y = rng.uniform(8, width - 8), rng.uniform(6, height - 6)
            s = progress(self.frame, 10 * (1 - y / height), 4)
            if i % 11 or (seed == 33 and 90 < y < 510 and x < 203) or (seed == 51 and 129 < y < 282):
                self.dot(x, y, s * rng.uniform(.65, 1.65), rng.choice([SKY, C["edge_strong"], C["fg_dim"]]))
            else:
                self.star(x, y, s * rng.uniform(4, 8), rng.uniform(-.3, .3))

    def crescent(self, x, y, radius, angle, phase=.29):
        # Pair two arcs whose ends coincide, then fold the strip between them.
        outer = arc(x, y, radius, radius, math.pi / 2, 1.5 * math.pi, angle, 30)
        inner = arc(x, y, radius * (1 - 2 * phase), radius, math.pi / 2, 1.5 * math.pi, angle, 30)
        rng = random.Random(67)
        colors = [GOLD, GOLD, GOLD, C["clay"], INK]
        for i in range(30):
            self.paper([outer[i], outer[i + 1], inner[i]], rng.choice(colors))
            self.paper([inner[i], outer[i + 1], inner[i + 1]], rng.choice(colors))
        self.line(outer, INK, 1.9)
        self.line(inner, INK, 1.5)

    def route(self, points, start, spacing=1.6):
        for i, (x, y) in enumerate(points):
            t = progress(self.frame, start + i * spacing, 2)
            if i:
                a = points[i - 1]
                self.line(bezier(a, a, (x, y), (x, y), 10), C["fg_muted"], 1.45, t)
            self.dot(x, y, 4.6 * t, C["bg"])
            if i % 3 == 0:
                self.star(x, y, t * 9, -.15)
            else:
                self.dot(x, y, 3.2 * t, SKY if i % 2 else INK)

    def planet(self, x, y, radius, amount):
        r = radius * amount
        if r < 1:
            return
        def ring(start, end):
            for scale, color, weight in [(1.73, C["violet"], 1.2), (1.92, GOLD, 3.7), (2.03, INK, 1.25)]:
                self.line(arc(x, y, r * scale, r * scale * .19, start, end, -.34), color, weight)
        ring(math.pi, math.tau)
        contour = arc(x, y, r, r)
        self.paper(contour, C["slate"])
        # Latitudes are chains of slightly uneven paper facets.
        bands = [C["blue_dim"], SKY, LILAC, SKY, C["blue_dim"], C["slate"], C["violet"], C["slate"]]
        for j, color in enumerate(bands):
            a = math.pi * j / len(bands)
            b = math.pi * (j + 1) / len(bands)
            edge = arc(x, y, r, r, a - math.pi / 2, b - math.pi / 2, -.34, 6)
            far = arc(x, y, r, r, 1.5 * math.pi - b, 1.5 * math.pi - a, -.34, 6)
            self.paper(edge + far, color)
            self.paper([edge[0], edge[-1], far[0]], C["blue_dim"] if j in (1, 3, 5) else color)
        self.line(contour, INK, 2.4)
        ring(0, math.pi)

    def mark(self):
        self.star(24, 24, 22, .08, 0)
        if self.frame >= 8:
            self.star(39, 8, (2, 5, 4, 3)[min(3, self.frame - 8)], -.17, color=LILAC)

    def meteor(self):
        t = progress(self.frame, 0, 9)
        x, y = 13 + 61 * t, 28 - 14 * t
        for offset, col, weight in [(0, SKY, 2.7), (-5, LILAC, 1.2), (4, GOLD, 1.35)]:
            path = bezier((3, 29 + offset), (20, 32 + offset), (49, y + offset), (x, y))
            self.line(path, col, weight, t)
        self.star(x, y, 12, .14, 0)
        self.dot(23, 16, 1.6 * t)
        self.dot(37, 10, 1.3 * t, GOLD)
        self.dot(51, 30, 2 * t, SKY)

    def moon(self):
        self.dust(160, 260, 32, 99)
        self.crescent(84, 119, 49 * progress(self.frame, 0, 8) + .1, -.62)
        self.star(101, 112, 22, .08, 3)
        self.star(122, 80, 8, -.2, 5)
        self.route([(26, 203), (79, 190), (111, 213), (141, 174)], 7)

    def gauge(self):
        self.line(arc(32, 32, 26, 26), SKY, 1.8)
        self.crescent(32, 32, 22, -.48, .04 + .96 * self.frame / 20)

    def chart(self, left):
        f = self.frame
        self.dust(300, 640, 111, 33 if left else 51)
        # Sweep in from just beyond the page. Both arcs share a pole.
        for r, color, weight in [(381, C["fg_muted"], 1.6), (406, C["edge_strong"], 1.3)]:
            orbit = arc(-152, 455, r, 432, .53, -1.42, steps=125)
            if not left:
                orbit = [(300 - x, y) for x, y in orbit]
            s = progress(f, 0, 13)
            self.line(orbit, color, weight, s)
            if r == 406:
                for i in range(3, round(124 * s), 3):
                    a, b = orbit[i]
                    dx = (a - (-152 if left else 452)) / r
                    dy = (b - 455) / 432
                    k = 10 if i % 15 == 0 else 4
                    self.line([(a, b), (a + k * dx, b + k * dy)], SKY, 1.3, wobble=.1)
        if left:
            self.crescent(116, 196, 57 * progress(f, 3, 10) + .1, -.56)
            self.star(134, 200, 18, -.12, 6)
            self.star(166, 165, 7, .18, 8)
            # Orion's shoulders, belt and feet.
            self.route([(64, 337), (110, 421), (132, 411), (154, 400), (189, 308)], 3)
            self.route([(110, 421), (97, 532), (198, 493), (154, 400)], 9)
            self.star(64, 337, 11, .13, 4, RUST)
            self.star(198, 493, 13, -.15, 8, SKY)
            self.dot(225, 515, 5 * progress(f, 5, 4), GOLD)
        else:
            self.route([(249, 137), (191, 157), (198, 208), (128, 218), (152, 263)], 4)
            self.planet(166, 384, 59, progress(f, 1, 11))
            self.dot(221, 294, 10 * progress(f, 7, 5), C["clay"])
            self.star(93, 531, 19, .13, 5)
            self.star(124, 508, 7, -.2, 7)

    def left(self):
        self.chart(True)

    def right(self):
        self.chart(False)


def main():
    manifest = {}
    for name, w, h, count in [
        ("mark", 48, 48, 13), ("meteor", 90, 36, 12), ("moon", 160, 260, 16),
        ("gauge", 64, 64, 21), ("left", 300, 640, 19), ("right", 300, 640, 17)
    ]:
        directory = OUT / name
        directory.mkdir(parents=True, exist_ok=True)
        for frame in range(count):
            plate = Plate(frame)
            getattr(plate, name)()
            svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" '
                   f'viewBox="0 0 {w} {h}">' + "".join(plate.body) + "</svg>")
            (directory / f"{frame:02d}.svg").write_text(svg)
        manifest[name] = dict(width=w, height=h, frames=count)
    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n")


if __name__ == "__main__":
    main()

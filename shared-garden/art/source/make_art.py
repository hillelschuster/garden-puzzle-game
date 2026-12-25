#!/usr/bin/env python3
"""The drawings of the app, as vector shapes. Writes ../shapes.gd and ../../icon.svg.

    python3 make_art.py              rewrite shapes.gd and icon.svg
    python3 preview.py out/          pictures of the same shapes (needs cairosvg and Pillow)

Edit the shapes here, never in shapes.gd. Only paths, circles, ellipses and rects are used,
which Godot's SVG reader and cairosvg draw alike.
"""
import math
import random
from pathlib import Path

HERE = Path(__file__).resolve().parent

# The inks (palette.gd holds the ones screens use; keep them equal).
PAPER = "#F2EAD7"
CARD = "#FAF5E8"
INK = "#1F3029"
NIGHT = "#263468"
NIGHT_RIM = "#4C5C98"
TERRA = "#C45C34"
ROSE = "#C62F46"
ROSE_LIGHT = "#F28B8E"
SUN = "#F0AD22"
OCHRE = "#C06F14"
BROWN = "#59331A"
HONEY = "#E2962E"
HONEY_LIGHT = "#F4B552"
GREEN = "#2C6B49"
MINT_LIGHT = "#8FCB84"
FERN_DEEP = "#1D5446"
FERN_PALE = "#D3E6BE"
SAGE = "#A9C59A"
LETTUCE = "#8DB34C"
LETTUCE_PALE = "#C6E08A"
LETTUCE_EDGE = "#40682A"
WATER = "#43808F"
WATER_LINE = "#BCDCDA"
SHADE = "#3F5396"
SOIL = "#E5D7B6"
SOIL_GRAIN = "#C3AE84"
COMPOST = "#D3C099"
CRUMB = "#7A5A38"
YELLOW = "#FFD040"


def n(v):
    return ("%.1f" % v).rstrip("0").rstrip(".")


def pt(p):
    return "%s %s" % (n(p[0]), n(p[1]))


def path(d, fill="none", stroke=None, width=0.0, cap="round", opacity=None):
    out = '<path d="%s" fill="%s"' % (d, fill)
    if stroke:
        out += ' stroke="%s" stroke-width="%s" stroke-linecap="%s" stroke-linejoin="round"' % (stroke, n(width), cap)
    if opacity is not None:
        out += ' opacity="%s"' % n(opacity)
    return out + "/>"


def circle(x, y, r, fill="none", stroke=None, width=0.0):
    out = '<circle cx="%s" cy="%s" r="%s" fill="%s"' % (n(x), n(y), n(r), fill)
    if stroke:
        out += ' stroke="%s" stroke-width="%s"' % (stroke, n(width))
    return out + "/>"


def ellipse(x, y, rx, ry, fill="none", stroke=None, width=0.0, angle=0.0):
    out = '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s"' % (n(x), n(y), n(rx), n(ry), fill)
    if stroke:
        out += ' stroke="%s" stroke-width="%s"' % (stroke, n(width))
    if angle:
        out += ' transform="rotate(%s %s %s)"' % (n(angle), n(x), n(y))
    return out + "/>"


def rect(x, y, w, h, fill, rx=0.0):
    return '<rect x="%s" y="%s" width="%s" height="%s" rx="%s" fill="%s"/>' % (n(x), n(y), n(w), n(h), n(rx), fill)


def svg(body, size=100):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>'
            % (size, size, size, size, "".join(body)))


def polar(cx, cy, deg, r):
    a = math.radians(deg)
    return (cx + r * math.cos(a), cy + r * math.sin(a))


def leaf_points(base, deg, length, width, teeth=0, bite=0.0, belly=0.75, steps=40):
    """Outline of a leaf from `base` towards `deg`. With teeth, the edge is saw-toothed."""
    a = math.radians(deg)
    ux, uy = math.cos(a), math.sin(a)
    vx, vy = -uy, ux
    sides = []
    for side in (1, -1):
        pts = []
        for i in range(steps + 1):
            t = i / steps
            w = width / 2 * max(0.0, math.sin(math.pi * t ** belly)) ** 0.8
            if teeth and 0.12 < t < 0.93:
                phase = (t * teeth) % 1.0
                w *= 1.0 - bite + bite * 1.9 * phase
            pts.append((base[0] + ux * length * t + vx * w * side, base[1] + uy * length * t + vy * w * side))
        sides.append(pts)
    return sides[0] + sides[1][::-1][1:-1]


def poly_d(points):
    return "M" + " L".join(pt(p) for p in points) + " Z"


def leaf(base, deg, length, width, fill, **kw):
    stroke, sw = kw.pop("stroke", None), kw.pop("sw", 0.0)
    return path(poly_d(leaf_points(base, deg, length, width, **kw)), fill, stroke, sw)


def veins(base, deg, length, width, color, sw, count=3, spread=40.0):
    """Midrib and side veins, cut out of the leaf the way a lino print would."""
    out = [path("M%s L%s" % (pt(base), pt(polar(*base, deg, length * 0.8))), stroke=color, width=sw)]
    for i in range(count):
        t = 0.2 + 0.52 * i / max(1, count - 1)
        start = polar(*base, deg, length * t)
        reach = width * 0.34 * (1.0 - 0.45 * t)
        for side in (-1, 1):
            end = polar(*start, deg + spread * side, reach)
            out.append(path("M%s L%s" % (pt(start), pt(end)), stroke=color, width=sw * 0.7))
    return out


# ---------------------------------------------------------------- the six plants
# Each is drawn inside a circle of radius 42 about (50, 50). `p` is the pot it sits on:
# 0 = dark pot (light inks), 1 = light pot or paper card (deep inks).

def sunflower(p):
    cut = NIGHT if p == 0 else CARD
    edge = None if p == 0 else BROWN
    out = []
    for i in range(14):
        out.append(leaf((50, 50), i * 360 / 14 + 360 / 28, 43, 15, OCHRE, belly=1.0,
                        stroke=edge, sw=1.6))
    for i in range(14):
        ang = i * 360 / 14
        out.append(leaf((50, 50), ang, 45, 15, SUN, belly=1.0, stroke=edge, sw=2.0))
        out.append(path("M%s L%s" % (pt(polar(50, 50, ang, 23)), pt(polar(50, 50, ang, 35))),
                        stroke=OCHRE, width=1.8))
    out.append(circle(50, 50, 19, BROWN, cut, 2.6))
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(1, 30):
        r = 15.0 * math.sqrt(i / 30)
        out.append(circle(50 + r * math.cos(i * golden), 50 + r * math.sin(i * golden), 1.45, SUN))
    return out


def mint(p):
    body = MINT_LIGHT if p == 0 else GREEN
    cut = NIGHT if p == 0 else CARD
    edge = NIGHT if p == 0 else CARD
    out = [path("M50 94 C50 74 50 52 50 28", stroke=body, width=4.6)]
    # (height of the joint, angle up from level, length, width)
    for y, up, ln, wd in [(70, 2, 41, 30), (47, 30, 35, 26)]:
        for side in (-1, 1):
            deg = -up if side > 0 else 180 + up
            base = (50 + side * 1.0, y)
            out.append(leaf(base, deg, ln, wd, body, teeth=5, bite=0.2, belly=0.85, stroke=edge, sw=1.4))
            out += veins(base, deg, ln, wd, cut, 2.2)
    out.append(leaf((50, 34), -90, 29, 23, body, teeth=4, bite=0.2, belly=0.85, stroke=edge, sw=1.4))
    out += veins((50, 36), -90, 27, 23, cut, 2.0, count=2)
    return out


def hive(p):
    body = HONEY_LIGHT if p == 0 else HONEY
    line = NIGHT if p == 0 else BROWN
    wing = CARD if p == 0 else PAPER
    out = []
    # A straw skep: coils that swell out of each other, on a board.
    bands = [(19, 32, 24), (30, 45, 46), (43, 58, 62), (56, 71, 70), (69, 83, 72)]
    for top, bottom, w in reversed(bands):
        h = bottom - top
        x0, x1 = 50 - w / 2, 50 + w / 2
        r = h * 0.62
        d = ("M%s %s L%s %s C%s %s %s %s %s %s L%s %s C%s %s %s %s %s %s Z" % (
            n(x0 + r), n(top), n(x1 - r), n(top),
            n(x1 + 1.5), n(top), n(x1 + 1.5), n(bottom), n(x1 - r), n(bottom),
            n(x0 + r), n(bottom),
            n(x0 - 1.5), n(bottom), n(x0 - 1.5), n(top), n(x0 + r), n(top)))
        out.append(path(d, body, line, 2.6))
        # straw stitches
        count = int(w // 11)
        for i in range(count):
            x = x0 + w * (i + 0.5) / count
            out.append(path("M%s %s L%s %s" % (n(x + 1.6), n(top + h * 0.28), n(x - 1.6), n(top + h * 0.72)),
                            stroke=line, width=1.3))
    out.append(path("M41 83 L41 73 C41 61 59 61 59 73 L59 83 Z", BROWN, line, 2.4))
    out.append(path("M13 86 L87 86", stroke=body, width=5.5))
    # one bee
    out.append(ellipse(75, 15, 8.5, 5.2, wing, line, 1.6, -48))
    out.append(ellipse(85, 19, 7.5, 4.6, wing, line, 1.6, 8))
    out.append(ellipse(75, 26, 10, 7.2, SUN, line, 2.0, -18))
    out.append(path("M73 19.6 L77 32.2", stroke=BROWN, width=3.0, cap="butt"))
    out.append(path("M79.5 19.4 L82.8 29.2", stroke=BROWN, width=2.6, cap="butt"))
    out.append(circle(65.5, 29, 3.8, BROWN, line, 1.0))
    return out


def rose(p):
    bloom = ROSE_LIGHT if p == 0 else ROSE
    cut = NIGHT if p == 0 else CARD
    green = SAGE if p == 0 else GREEN
    out = []
    # stem, one thorn, two leaflets
    out.append(path("M50 62 C51 74 49 84 46 96", stroke=green, width=5.0))
    out.append(path("M49.5 80 L57.5 76 L50.5 86 Z", green))
    out.append(leaf((49, 77), 196, 32, 19, green, teeth=5, bite=0.16, belly=0.85))
    out += veins((49, 77), 196, 32, 19, cut, 1.5)
    out.append(leaf((49, 87), -16, 30, 17, green, teeth=5, bite=0.16, belly=0.85))
    out += veins((49, 87), -16, 30, 17, cut, 1.5)
    # sepals
    for deg, ln in [(152, 25), (28, 25), (112, 20), (68, 20)]:
        out.append(leaf((50, 58), deg, ln, 9, green, belly=0.8))
    # the cup: back petals, then the two that wrap round the front
    out.append(path("M19 25 C24 8 40 8 44 15 C50 4 66 6 68 16 C78 10 88 18 82 28 "
                    "C86 50 70 67 50 67 C30 67 14 48 19 25 Z", bloom))
    out.append(path("M19 25 C28 26 34 34 38 41 C46 52 62 55 75 48 C70 61 61 67 50 67 C30 67 14 48 19 25 Z",
                    bloom, cut, 2.6))
    out.append(path("M82 28 C76 30 70 35 67 42 C60 56 44 62 29 57", stroke=cut, width=2.6))
    # the furled heart
    out.append(path("M33 27 C36 15 61 12 68 23 C73 33 62 42 50 40 C41 39 38 30 45 26 "
                    "C52 21 62 25 59 31 C57 35 51 34 51 30", stroke=cut, width=2.8))
    return out


def fern(p):
    body = FERN_PALE if p == 0 else FERN_DEEP
    out = []
    # One frond: a rib that rises and curls over at the tip, leaflets down both sides.
    p0, p1, p2, p3 = (30, 96), (24, 56), (40, 14), (68, 14)

    def bez(t):
        u = 1 - t
        return tuple(u**3 * p0[i] + 3 * u*u * t * p1[i] + 3 * u * t*t * p2[i] + t**3 * p3[i] for i in (0, 1))

    def heading(t):
        a, b = bez(max(0, t - 0.01)), bez(min(1, t + 0.01))
        return math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))

    steps = 9
    for i in range(steps):
        t = 0.10 + 0.88 * i / steps
        base = bez(t)
        ln = 33 * (1 - 0.62 * i / steps) + (0 if i else -6)
        wd = 11.5 * (1 - 0.45 * i / steps)
        for side in (-1, 1):
            out.append(leaf(base, heading(t) + side * 64, ln, wd, body, teeth=4, bite=0.22, belly=0.7))
    # the rib and its curl (the fiddlehead)
    d = "M%s C%s %s %s" % (pt(p0), pt(p1), pt(p2), pt(p3))
    out.append(path(d, stroke=body, width=4.8))
    curl = [p3]
    cx, cy = 68, 27.5
    for i in range(1, 41):
        t = i / 40
        ang = -90 + 450 * t
        r = 13.5 * (1 - 0.72 * t)
        curl.append(polar(cx, cy, ang, r))
    out.append(path("M" + " L".join(pt(q) for q in curl), stroke=body, width=5.2))
    out.append(circle(*curl[-1], 3.8, body))
    return out


def frill(base, deg, length, width, waves=4.0, depth=0.085):
    """A lettuce leaf: narrow at the root, broad and crinkled at the top."""
    a = math.radians(deg)
    ux, uy = math.cos(a), math.sin(a)
    vx, vy = -uy, ux
    mid, half = length - width / 2, width / 2
    pts = []
    for i in range(121):
        # an egg-shaped end, crinkled, swung from one flank over the tip to the other
        th = -math.pi * 0.62 + math.pi * 1.24 * i / 120
        k = 1 + depth * math.sin(th * waves * 2.2) + depth * 0.4 * math.sin(th * waves * 5 + 1.3)
        along, across = mid + half * k * math.cos(th), half * k * math.sin(th)
        pts.append((base[0] + ux * along + vx * across, base[1] + uy * along + vy * across))
    return "M%s L%s Z" % (pt(base), " L".join(pt(q) for q in pts))


def lettuce(p):
    body = LETTUCE_PALE if p == 0 else LETTUCE
    inner = "#E4F2B8" if p == 0 else "#B9D670"
    line = NIGHT if p == 0 else LETTUCE_EDGE
    root = (50, 79)
    out = []
    # a loose head: two leaves lying open, two behind, one folded at the front
    for deg, ln, wd, fill in [(-154, 47, 39, body), (-26, 47, 39, body), (-116, 60, 45, body),
                              (-64, 60, 45, body), (-90, 50, 42, inner)]:
        out.append(path(frill(root, deg, ln, wd), fill, line, 2.6))
        out.append(path("M%s L%s" % (pt(root), pt(polar(*root, deg, ln * 0.7))), stroke=line, width=2.4))
        for t, side in [(0.36, -1), (0.36, 1), (0.54, -1), (0.54, 1)]:
            start = polar(*root, deg, ln * t)
            out.append(path("M%s L%s" % (pt(start), pt(polar(*start, deg + 36 * side, wd * 0.2))),
                            stroke=line, width=1.6))
    out.append(path("M42 77 Q50 89 58 77 Z", line, line, 2.0))
    return out


PLANTS = {"sunflower": sunflower, "mint": mint, "hive": hive, "rose": rose, "fern": fern, "lettuce": lettuce}

# Small corrections so each drawing sits in the middle of its pot: (right, down, scale).
FIT = {"hive": (-2, 1, 1.0), "rose": (0, -3, 0.97), "fern": (7, 1, 0.94), "lettuce": (0, -5, 0.94)}


def plant(name, p):
    body = PLANTS[name](p)
    if name not in FIT:
        return body
    dx, dy, k = FIT[name]
    return (['<g transform="translate(%s %s) scale(%s)">' % (n(50 + dx - 50 * k), n(50 + dy - 50 * k), "%.3f" % k)]
            + body + ["</g>"])


# ---------------------------------------------------------------- pots, plots, marks

def pot(player):
    """Seen from above. Dark: solid navy. Light: cream with a broad terracotta lip."""
    out = [circle(51.5, 52.5, 47, "#000000").replace("/>", ' opacity="0.14"/>')]
    if player == 0:
        out.append(circle(50, 50, 47, NIGHT))
        out.append(circle(50, 50, 42.6, "none", NIGHT_RIM, 2.2))
    else:
        out.append(circle(50, 50, 47, TERRA))
        out.append(circle(50, 50, 41, CARD))
        out.append(circle(50, 50, 38.6, "none", TERRA, 1.0))
    return out


def grain(seed, color, count, r0, r1, lo=7, hi=93):
    rng = random.Random(seed)
    return [circle(rng.uniform(lo, hi), rng.uniform(lo, hi), rng.uniform(r0, r1), color) for _ in range(count)]


def soil():
    return [rect(0, 0, 100, 100, SOIL, 13)] + grain(3, SOIL_GRAIN, 46, 0.6, 1.3)


def compost():
    out = [rect(0, 0, 100, 100, COMPOST, 13)] + grain(11, CRUMB, 34, 0.9, 2.4)
    rng = random.Random(5)
    for x, y in [(28, 30), (68, 26), (46, 58), (74, 70), (26, 74)]:
        deg = rng.uniform(0, 360)
        out.append(leaf((x, y), deg, 17, 9, CRUMB))
        out.append(path("M%s L%s" % (pt((x, y)), pt(polar(x, y, deg, 13))), stroke=COMPOST, width=1.4))
    return out


def shade():
    """Blue lines printed over the soil at 45 degrees, stopping short of the rounded corners."""
    out = []
    lo, hi, rad = 3.0, 97.0, 11.0

    def inside(x, y):
        dx = max(lo + rad - x, 0, x - (hi - rad))
        dy = max(lo + rad - y, 0, y - (hi - rad))
        return lo <= x <= hi and lo <= y <= hi and dx * dx + dy * dy <= rad * rad

    for s in range(20, 190, 15):  # lines x + y = s
        pts = [(i / 2, s - i / 2) for i in range(0, 201) if inside(i / 2, s - i / 2)]
        if len(pts) > 4:
            out.append(path("M%s L%s" % (pt(pts[0]), pt(pts[-1])), stroke=SHADE, width=4.4, opacity=0.62))
    return out


def pond():
    out = [rect(0, 0, 100, 100, WATER, 13)]
    for d in ["M10 22 C18 17 28 17 36 22", "M62 14 C70 10 80 10 88 15", "M9 78 C18 84 30 84 39 79",
              "M60 88 C68 92 80 91 88 85", "M76 36 C82 34 88 35 92 38"]:
        out.append(path(d, stroke=WATER_LINE, width=2.6))
    # lily pad with its notch, and one flower
    out.append(path("M45 55 L72 40 C76 58 62 76 45 76 C28 76 17 65 18 53 C19 40 32 33 45 34 "
                    "C53 34 60 36 65 39 Z", MINT_LIGHT, INK, 1.8))
    for deg in (100, 150, 200, 252):
        out.append(path("M45 55 L%s" % pt(polar(45, 55, deg, 18)), stroke=INK, width=1.2))
    for i in range(7):
        out.append(leaf((66, 63), i * 360 / 7 - 90, 15, 9, CARD, stroke=ROSE, sw=1.2, belly=1.0))
    out.append(circle(66, 63, 4.6, SUN))
    return out


def warning():
    return [circle(50, 50, 46, YELLOW, INK, 7),
            path("M50 24 L50 56", stroke=INK, width=13),
            circle(50, 75, 7.5, INK)]


def shapes():
    out = {}
    for name in PLANTS:
        for p in (0, 1):
            out["%s_%d" % (name, p)] = svg(plant(name, p))
    for p in (0, 1):
        out["pot_%d" % p] = svg(pot(p))
    out["soil"] = svg(soil())
    out["compost"] = svg(compost())
    out["shade"] = svg(shade())
    out["pond"] = svg(pond())
    out["warning"] = svg(warning())
    return out


def icon():
    """One sunflower between the two gardeners' grounds, throwing printed shade.

    Full bleed with everything that matters inside the middle two thirds, so any launcher mask fits.
    """
    body = [rect(0, 0, 512, 512, PAPER), path("M0 0 L512 0 L0 512 Z", NIGHT)]
    for s in range(560, 1000, 34):
        body.append(path("M%d %d L%d %d" % (s - 512, 512, 512, s - 512), stroke=SHADE, width=11,
                         cap="butt", opacity=0.55))
    body.append('<g transform="translate(106 106) scale(3.0)">')
    body.append(circle(50, 50, 51.5, TERRA))
    body.append(circle(50, 50, 47.5, CARD))
    body += sunflower(1)
    body.append("</g>")
    return svg(body, 512)


def icon_background():
    """The two gardeners' grounds, for Android's adaptive icon (the launcher crops the edges)."""
    body = [rect(0, 0, 432, 432, PAPER), path("M0 0 L432 0 L0 432 Z", NIGHT)]
    for s in range(470, 850, 29):
        body.append(path("M%d %d L%d %d" % (s - 432, 432, 432, s - 432), stroke=SHADE, width=9,
                         cap="butt", opacity=0.55))
    return svg(body, 432)


def icon_foreground():
    """The sunflower alone, inside the part of an adaptive icon every launcher shows."""
    body = ['<g transform="translate(106 106) scale(2.2)">']
    body.append(circle(50, 50, 51.5, TERRA))
    body.append(circle(50, 50, 47.5, CARD))
    body += sunflower(1)
    body.append("</g>")
    return svg(body, 432)


def write():
    lines = ["class_name ArtShapes",
             "## Generated by art/source/make_art.py. Edit the shapes there, not here.",
             "",
             "const SVG := {"]
    for name, text in shapes().items():
        lines.append("\t\"%s\": '%s'," % (name, text))
    lines.append("}")
    (HERE.parent / "shapes.gd").write_text("\n".join(lines) + "\n")
    (HERE.parent.parent / "icon.svg").write_text(icon() + "\n")
    (HERE.parent / "icon_background.svg").write_text(icon_background() + "\n")
    (HERE.parent / "icon_foreground.svg").write_text(icon_foreground() + "\n")


if __name__ == "__main__":
    write()

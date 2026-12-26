#!/usr/bin/env python3
"""The drawings of the app, as vector shapes. Writes ../shapes.gd and ../../icon.svg.

    python3 make_art.py              rewrite shapes.gd and icon.svg
    python3 preview.py out/          pictures of the same shapes (needs cairosvg and Pillow)

Edit the shapes here, never in shapes.gd. Only paths, circles, ellipses and rects are used,
which Godot's SVG reader and cairosvg draw alike.
"""
import math
import random
import re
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
    text = "".join(body)
    if "url(#lit)" in text:
        text = LIGHT + text
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>'
            % (size, size, size, size, text))


def stops(colors):
    out = ""
    for offset, color, alpha in colors:
        out += '<stop offset="%s" stop-color="%s" stop-opacity="%s"/>' % (n(offset), color, n(alpha))
    return out


def radial(key, cx, cy, r, colors):
    """Light falling on a round thing: `colors` are (offset, colour, opacity)."""
    return ('<defs><radialGradient id="%s" gradientUnits="userSpaceOnUse" cx="%s" cy="%s" r="%s">%s</radialGradient></defs>'
            % (key, n(cx), n(cy), n(r), stops(colors)))


def linear(key, x1, y1, x2, y2, colors):
    return ('<defs><linearGradient id="%s" gradientUnits="userSpaceOnUse" x1="%s" y1="%s" x2="%s" y2="%s">%s</linearGradient></defs>'
            % (key, n(x1), n(y1), n(x2), n(y2), stops(colors)))


# The one light of every drawing: the sun at the upper left. Laid over a shape's own paint it
# warms the upper-left flank and lets the lower-right flank fall into a soft warm shadow.
LIGHT = ('<defs><linearGradient id="lit" gradientUnits="userSpaceOnUse" x1="14" y1="8" x2="84" y2="92">'
         '<stop offset="0" stop-color="#FFF6DC" stop-opacity="0.42"/>'
         '<stop offset="0.42" stop-color="#FFF6DC" stop-opacity="0"/>'
         '<stop offset="0.58" stop-color="#2A1808" stop-opacity="0"/>'
         '<stop offset="1" stop-color="#2A1808" stop-opacity="0.34"/></linearGradient></defs>')


def lit(*ds):
    """The light laid over one or more outlines (path data), joined into one wash."""
    return '<path d="%s" fill="url(#lit)"/>' % " ".join(ds)


def ring_d(cx, cy, r):
    """A circle as path data, so it can join a wash."""
    return "M%s %s A%s %s 0 1 1 %s %s A%s %s 0 1 1 %s %s Z" % (
        n(cx - r), n(cy), n(r), n(r), n(cx + r), n(cy), n(r), n(r), n(cx - r), n(cy))


def glow(key, cx, cy, rx, ry, color="#FFFFFF", alpha=0.6, angle=0.0):
    """A soft pool of light that fades out at its edge."""
    return ('<g transform="translate(%s %s) rotate(%s) scale(1 %s)">' % (n(cx), n(cy), n(angle), "%.4f" % (ry / rx))
            + radial(key, 0, 0, rx, [(0, color, alpha), (0.5, color, alpha * 0.5), (1, color, 0)])
            + circle(0, 0, rx, "url(#%s)" % key) + "</g>")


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


def leaf_d(base, deg, length, width, **kw):
    return poly_d(leaf_points(base, deg, length, width, **kw))


def leaf(base, deg, length, width, fill, **kw):
    stroke, sw = kw.pop("stroke", None), kw.pop("sw", 0.0)
    return path(poly_d(leaf_points(base, deg, length, width, **kw)), fill, stroke, sw)


def half_leaf(base, deg, length, width, fill, side=0, opacity=0.45, **kw):
    """One flank of a leaf, washed lighter or darker: the paint on top of the print."""
    pts = leaf_points(base, deg, length, width, **kw)
    cut = len(pts) // 2 + 1
    flank = pts[:cut] if side == 0 else pts[cut - 1:] + pts[:1]
    return path(poly_d(flank), fill).replace("/>", ' opacity="%s"/>' % n(opacity))


def shine(d, color="#FFFFFF", width=2.4, opacity=0.5):
    """A brush stroke of light."""
    return path(d, stroke=color, width=width, opacity=opacity)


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
    petals = []
    for i in range(14):
        ang = i * 360 / 14
        out.append(leaf((50, 50), ang, 45, 15, SUN, belly=1.0, stroke=edge, sw=2.0))
        petals.append(leaf_d((50, 50), ang, 45, 15, belly=1.0))
    out.append(lit(*petals))
    for i in range(14):
        ang = i * 360 / 14
        out.append(path("M%s L%s" % (pt(polar(50, 50, ang, 23)), pt(polar(50, 50, ang, 35))),
                        stroke=OCHRE, width=1.8))
    for i in (8, 9, 10, 11, 12):  # light on the upper left petals
        ang = i * 360 / 14
        out.append(shine("M%s L%s" % (pt(polar(50, 50, ang - 3.5, 25)), pt(polar(50, 50, ang - 2, 38))),
                         "#FFE08A", 2.6, 0.95))
    out.append(radial("seed", 44, 43, 26, [(0, "#8A5328", 1), (1, "#43240F", 1)]))
    out.append(circle(50, 50, 19, "url(#seed)", cut, 2.6))
    golden = math.pi * (3 - math.sqrt(5))
    for i in range(1, 30):
        r = 15.0 * math.sqrt(i / 30)
        out.append(circle(50 + r * math.cos(i * golden), 50 + r * math.sin(i * golden), 1.45, SUN))
    out.append(lit(ring_d(50, 50, 17.6)))
    out.append(shine("M37.5 47 C38.5 41.5 42 38 47 37", "#FFD9A0", 2.2, 0.8))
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
            out.append(half_leaf(base, deg, ln, wd, "#C7F0B4" if p == 0 else "#54A06C", 0 if side < 0 else 1,
                                 0.6, teeth=5, bite=0.2, belly=0.85))
            out += veins(base, deg, ln, wd, cut, 2.2)
    out.append(leaf((50, 34), -90, 29, 23, body, teeth=4, bite=0.2, belly=0.85, stroke=edge, sw=1.4))
    out.append(half_leaf((50, 34), -90, 29, 23, "#C7F0B4" if p == 0 else "#54A06C", 1, 0.6,
                         teeth=4, bite=0.2, belly=0.85))
    out += veins((50, 36), -90, 27, 23, cut, 2.0, count=2)
    leaves = [leaf_d((50 + side * 1.0, y), -up if side > 0 else 180 + up, ln, wd, teeth=5, bite=0.2, belly=0.85)
              for y, up, ln, wd in [(70, 2, 41, 30), (47, 30, 35, 26)] for side in (-1, 1)]
    leaves.append(leaf_d((50, 34), -90, 29, 23, teeth=4, bite=0.2, belly=0.85))
    out.append(lit(*leaves))
    return out


def hive(p):
    body = HONEY_LIGHT if p == 0 else HONEY
    line = NIGHT if p == 0 else BROWN
    wing = CARD if p == 0 else PAPER
    out = []
    # A straw skep: coils that swell out of each other, on a board.
    bands = [(19, 32, 24), (30, 45, 46), (43, 58, 62), (56, 71, 70), (69, 83, 72)]
    coils = []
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
        coils.append(d)
        out.append(shine("M%s %s Q%s %s %s %s" % (n(x0 + 3), n(top + h * 0.56), n(x0 + 4), n(top + 3.4),
                                                  n(x0 + r + 4), n(top + 3.4)), "#FFE0A0", 2.6, 0.95))
        # straw stitches
        count = int(w // 11)
        for i in range(count):
            x = x0 + w * (i + 0.5) / count
            out.append(path("M%s %s L%s %s" % (n(x + 1.6), n(top + h * 0.28), n(x - 1.6), n(top + h * 0.72)),
                            stroke=line, width=1.3))
    out.append(lit(*[re_d for re_d in coils]))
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
    out.append(half_leaf((49, 77), 196, 32, 19, "#D9EBCB" if p == 0 else "#4F9A6A", 1, 0.55,
                         teeth=5, bite=0.16, belly=0.85))
    out += veins((49, 77), 196, 32, 19, cut, 1.5)
    out.append(leaf((49, 87), -16, 30, 17, green, teeth=5, bite=0.16, belly=0.85))
    out.append(lit(leaf_d((49, 87), -16, 30, 17, teeth=5, bite=0.16, belly=0.85)))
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
    out.append(lit("M19 25 C24 8 40 8 44 15 C50 4 66 6 68 16 C78 10 88 18 82 28 "
                   "C86 50 70 67 50 67 C30 67 14 48 19 25 Z"))
    out.append(shine("M24 25 C27 15 34 12 40 15", "#FFC4C4", 3.0, 0.9))
    out.append(shine("M56 11 C62 9 66 12 66 16", "#FFC4C4", 2.6, 0.9))
    out.append(shine("M74 19 C80 19 82 23 80 27", "#FFC4C4", 2.6, 0.85))
    out.append(path("M25 51 C34 62 44 65 52 65 C62 65 70 60 74 54 C66 57 58 58 50 58 C40 58 31 56 25 51 Z",
                    "#8F1B31").replace("/>", ' opacity="0.45"/>'))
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
    fronds = []
    for i in range(steps):
        t = 0.10 + 0.88 * i / steps
        base = bez(t)
        ln = 33 * (1 - 0.62 * i / steps) + (0 if i else -6)
        wd = 11.5 * (1 - 0.45 * i / steps)
        for side in (-1, 1):
            out.append(leaf(base, heading(t) + side * 64, ln, wd, body, teeth=4, bite=0.22, belly=0.7))
            fronds.append(leaf_d(base, heading(t) + side * 64, ln, wd, teeth=4, bite=0.22, belly=0.7))
            out.append(half_leaf(base, heading(t) + side * 64, ln, wd, "#F4FFE4" if p == 0 else "#47906F",
                                 0 if side > 0 else 1, 0.65, teeth=4, bite=0.22, belly=0.7))
    out.append(lit(*fronds))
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
    out.append(shine("M27.5 62 C27 48 30 36 36 27", "#FFFFFF" if p == 0 else "#7FC3A0", 1.8, 0.7))
    out.append(shine("M58 14.5 C62 13.6 65 13.6 68 14", "#FFFFFF" if p == 0 else "#7FC3A0", 1.8, 0.7))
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
    out.append(lit(*[frill(root, deg, ln, wd) for deg, ln, wd in
                     [(-154, 47, 39), (-26, 47, 39), (-116, 60, 45), (-64, 60, 45), (-90, 50, 42)]]))
    out.append(shine("M37 36 C40 30 46 30 50 32", "#F6FFD8", 3.2, 0.9))
    out.append(shine("M60 33 C66 30 70 34 70 38", "#F6FFD8", 2.8, 0.85))
    out.append(shine("M14 52 C16 47 22 46 26 48", "#F6FFD8", 2.8, 0.8))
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
    """Seen from above, glazed, lit from the upper left. No shadow of its own: whatever it sits on
    (the soil of the bed, a card) gives it one."""
    if player == 0:
        # deep indigo glaze, a pool of light on the upper left, warm light thrown back at lower right
        out = [radial("glaze", 34, 30, 76, [(0, "#5167B4", 1), (0.3, "#34458C", 1), (0.7, NIGHT, 1),
                                            (1, "#151C3E", 1)]),
               circle(50, 50, 47, "url(#glaze)", "#121835", 1.0),
               radial("well", 60, 62, 46, [(0, "#2D3C7A", 1), (0.75, "#222E62", 1), (1, "#172048", 1)]),
               circle(50, 50, 41, "url(#well)"),
               circle(50, 50, 41.6, "none", "#6676B4", 1.3),
               path("M14.5 47 C15.5 30 28 17 45 15.5", stroke="#121A3C", width=2.4, opacity=0.55),
               glow("pool", 29, 25, 21, 11, "#E4EAFF", 0.42, -42),
               shine("M9.5 41 C13.5 25 25 13.5 40 9.5", "#E2E8FF", 2.4, 0.75),
               shine("M22 15.2 C24.5 13.6 27 12.4 29.5 11.6", "#FFFFFF", 2.4, 0.75),
               glow("bounce", 80, 79, 13, 6, "#FFC88A", 0.22, -45),
               shine("M68 90.5 C78 86.5 86 78 90.5 67", "#F0C090", 1.8, 0.5)]
    else:
        # cream glaze inside a terracotta rim
        out = [radial("clay", 32, 28, 80, [(0, "#EC9466", 1), (0.45, "#CF6A3E", 1), (0.8, "#B5532C", 1),
                                           (1, "#8E3A1A", 1)]),
               circle(50, 50, 47, "url(#clay)", "#7A3115", 1.0),
               radial("cream", 40, 36, 56, [(0, "#FFFEF7", 1), (0.55, "#FAF3E2", 1), (1, "#E2D1A8", 1)]),
               circle(50, 50, 41, "url(#cream)", "#9A4524", 1.1),
               path("M14.5 50 C14.5 31 28 16 47 14.5", stroke="#B8A170", width=4.2, opacity=0.22),
               path("M13.5 47 C14.5 30 27 16.5 45 14.5", stroke="#B8A170", width=1.6, opacity=0.35),
               circle(50, 50, 38.4, "none", "#D98A60", 0.8),
               glow("pool", 33, 29, 17, 9, "#FFFFFF", 0.85, -42),
               shine("M9 41 C13 25 25 13 40 9", "#FFE3CF", 2.4, 0.85),
               shine("M22 15.2 C24.5 13.6 27 12.4 29.5 11.6", "#FFFFFF", 2.2, 0.7),
               glow("bounce", 80, 79, 13, 6, "#FFD7A8", 0.3, -45),
               shine("M68 90.5 C78 86.5 86 78 90.5 67", "#F7B790", 1.8, 0.55)]
    return out


def grain(seed, color, count, r0, r1, lo=7, hi=93):
    rng = random.Random(seed)
    return [circle(rng.uniform(lo, hi), rng.uniform(lo, hi), rng.uniform(r0, r1), color) for _ in range(count)]


def soil():
    return ([linear("earth", 0, 0, 30, 100, [(0, "#EDE2C4", 1), (1, "#DFCEA6", 1)]),
             rect(0, 0, 100, 100, "url(#earth)", 13)] + grain(3, SOIL_GRAIN, 46, 0.6, 1.3))


def compost():
    out = [linear("loam", 0, 0, 30, 100, [(0, "#DBC9A2", 1), (1, "#C6B085", 1)]),
           rect(0, 0, 100, 100, "url(#loam)", 13)] + grain(11, CRUMB, 34, 0.9, 2.4)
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
    out = [radial("water", 34, 26, 100, [(0, "#66A9B6", 1), (0.55, WATER, 1), (1, "#2C5E70", 1)]),
           rect(0, 0, 100, 100, "url(#water)", 13)]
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
    out.append(shine("M28 48 C31 42 37 39 43 39", "#D9F5CF", 2.6, 0.9))
    for x, y in [(22, 36), (82, 56), (30, 90)]:  # the sun on the water
        out.append(path(poly_d(star_points(x, y, 5.5, 1.2, 4)), "#FFFFFF"))
    return out


def lily():
    """The lily pad and its flower alone, laid on the painted water (textures/pond.png)."""
    out = [path("M47 57 L74 42 C78 60 64 78 47 78 C30 78 19 67 20 55 C21 42 34 35 47 36 "
                "C55 36 62 38 67 41 Z", "#1F1608", opacity=0.22)]
    out.append(linear("pad", 20, 34, 70, 78, [(0, "#B4DE9C", 1), (0.6, MINT_LIGHT, 1), (1, "#5E9E62", 1)]))
    out.append(path("M45 55 L72 40 C76 58 62 76 45 76 C28 76 17 65 18 53 C19 40 32 33 45 34 "
                    "C53 34 60 36 65 39 Z", "url(#pad)", "#2E5A3A", 1.6))
    for deg in (100, 150, 200, 252):
        out.append(path("M45 55 L%s" % pt(polar(45, 55, deg, 18)), stroke="#3E7448", width=1.1))
    for i in range(7):
        out.append(leaf((66, 63), i * 360 / 7 - 90, 15, 9, CARD, stroke=ROSE, sw=1.2, belly=1.0))
    out.append(circle(66, 63, 4.6, SUN))
    out.append(shine("M28 48 C31 42 37 39 43 39", "#E9FAE0", 2.6, 0.9))
    return out


def warning():
    """An amber enamel badge: a cream bezel so it reads on soil and glaze, a crisp "!" and a glint."""
    return [circle(50, 50, 48, "#FFF4D6", "#6B3A0C", 2.2),
            radial("amber", 36, 30, 62, [(0, "#FFE58A", 1), (0.45, "#F9C440", 1), (1, "#D98A0E", 1)]),
            circle(50, 50, 40, "url(#amber)", "#8A4A0A", 2.4),
            path("M20 58 C18 38 30 20 50 17", stroke="#FFF3C4", width=3.2, opacity=0.75),
            path("M80 44 C82 62 70 80 50 83", stroke="#A8600A", width=3.0, opacity=0.45),
            path("M50 27 L50 55", stroke="#3A2208", width=11.5),
            circle(50, 71.5, 6.6, "#3A2208"),
            glow("gleam", 35, 31, 10, 5.5, "#FFFFFF", 0.9, -40)]


# ---------------------------------------------------------------- the painted icons
# Same hand as the plants: flat paint, a darker edge, a cut line and a stroke of light.
# `p` is the ground: 0 = on dark ink (a filled button), 1 = on paper.

EW = 3.2  # the edge of an icon, as fine as the edge of a plant on the light pot


def light_up(body, skip):
    """Lays the one light (LIGHT) over every painted field of a drawing: each solid shape, and each
    broad stroke of paint, gets a copy of itself washed with the light just above it, so the upper
    left of everything is warm and the lower right falls into soft shadow. Edges, cut lines, strokes
    of shine and washes that are already see-through are left alone."""
    out = []
    for el in body:
        out.append(el)
        tag = el[1:el.find(" ")] if el.startswith("<") else ""
        if tag not in ("path", "circle", "ellipse", "rect") or "opacity=" in el:
            continue
        fill = re.search(r' fill="([^"]*)"', el).group(1)
        stroke = re.search(r' stroke="([^"]*)" stroke-width="([^"]*)"', el)
        if fill.startswith("#") and fill not in skip:
            copy = re.sub(r' stroke="[^"]*" stroke-width="[^"]*"( stroke-linecap="[^"]*" stroke-linejoin="[^"]*")?',
                          "", el)
            out.append(copy.replace(' fill="%s"' % fill, ' fill="url(#lit)"'))
        elif fill == "none" and stroke and stroke.group(1) not in skip and float(stroke.group(2)) >= 6:
            out.append(el.replace(' stroke="%s"' % stroke.group(1), ' stroke="url(#lit)"'))
    return out


def inks(p):
    if p == 0:
        return {"edge": NIGHT, "cut": NIGHT, "green": MINT_LIGHT, "leaf": LETTUCE_PALE, "terra": "#F09A70",
                "cream": CARD, "gold": SUN, "straw": HONEY_LIGHT, "wood": HONEY_LIGHT, "night": "#8FA0DC",
                "metal": "#BCDCDA"}
    return {"edge": BROWN, "cut": CARD, "green": GREEN, "leaf": LETTUCE, "terra": TERRA,
            "cream": "#FFF9EA", "gold": SUN, "straw": HONEY_LIGHT, "wood": HONEY, "night": NIGHT,
            "metal": WATER}


def arrow_left(c, body, light):
    return [path("M8 50 C24 38 37 27 50 14 C49 23 49 30 50 36 C64 36 78 35 91 38 C94 46 94 54 91 62 "
                 "C78 65 64 64 50 64 C49 70 49 77 50 86 C37 73 24 62 8 50 Z", body, c["edge"], EW),
            shine("M22 45 C30 38 36 32 43 26", light, 4.0, 0.9),
            path("M24 50 C44 49 64 49 82 50", stroke=c["cut"], width=3.6)]


def icon_back(p):
    c = inks(p)
    return arrow_left(c, c["green"], "#CDEFC0")


def mirror_d(d):
    """Path data (absolute M, L, C, Q only) turned over left to right."""
    nums = re.findall(r"[A-Z]|-?[\d.]+", d)
    out, xy = [], 0
    for tok in nums:
        if tok.isalpha():
            out.append(tok)
            xy = 0
        else:
            out.append(n(100 - float(tok)) if xy % 2 == 0 else tok)
            xy += 1
    return " ".join(out).replace(" Z", " Z")


def icon_next(p):
    """The back arrow turned round, still lit from the upper left."""
    c = inks(p)
    body = arrow_left(c, c["green"], "#CDEFC0")
    out = []
    for el in body:
        m = re.search(r' d="([^"]*)"', el)
        out.append(el.replace(m.group(0), ' d="%s"' % mirror_d(m.group(1))) if m else el)
    out[1] = shine("M57 26 C64 32 70 38 78 45", "#CDEFC0", 4.0, 0.9)
    return out


def icon_chevron(p):
    c = inks(p)
    d = "M34 18 L68 50 L34 82"
    return [path(d, stroke=c["edge"], width=14.0 + 2 * EW), path(d, stroke=c["green"], width=14.0),
            shine("M36 22 L56 41", "#CDEFC0", 4.4, 0.9)]


def icon_home(p):
    """A garden shed."""
    c = inks(p)
    return [path("M20 48 L20 88 L80 88 L80 48 L50 22 Z", c["cream"], c["edge"], EW),
            path("M41 88 L41 64 C41 53 59 53 59 64 L59 88 Z", c["green"], c["edge"], 3.4),
            circle(54, 72, 2.6, c["gold"]),
            path("M8 50 L50 12 L92 50 L84 58 L50 28 L16 58 Z", c["terra"], c["edge"], EW),
            shine("M17 48 L46 22", "#FFD9C2", 3.4, 0.85),
            leaf((68, 30), -40, 24, 14, c["leaf"], stroke=c["edge"], sw=2.0)]


def icon_hat(p):
    """The neighbour's straw hat."""
    c = inks(p)
    return [ellipse(50, 64, 45, 20, c["wood"], c["edge"], EW),
            path("M26 62 C24 30 36 20 50 20 C64 20 76 30 74 62 C64 72 36 72 26 62 Z", c["straw"], c["edge"], EW),
            path("M26 52 C38 60 62 60 74 52 L74 62 C62 71 38 71 26 62 Z", c["terra"], c["edge"], 2.6),
            shine("M33 46 C33 33 39 27 47 25", "#FFF0C0", 4.0, 0.9),
            shine("M12 66 C16 72 24 77 34 79", "#FFE0A0", 3.0, 0.9),
            leaf((66, 54), -52, 30, 17, c["leaf"], stroke=c["edge"], sw=2.0)]


def icon_pots(p):
    """Two gardeners: the two pots of the bed."""
    return (['<g transform="translate(-1 6) scale(0.66)">'] + pot(0) + ["</g>",
            '<g transform="translate(33 28) scale(0.66)">'] + pot(1) + ["</g>"])


def icon_letter(p):
    """A friend: a letter with a seal."""
    c = inks(p)
    return [path("M10 24 L90 24 L90 78 L10 78 Z", c["cream"], c["edge"], EW),
            path("M10 78 L42 50 M90 78 L58 50", stroke=c["edge"], width=2.6, opacity=0.6),
            path("M10 24 L50 58 L90 24 Z", "#F3E6C4", c["edge"], EW),
            circle(50, 57, 13, c["terra"], c["edge"], 3.0),
            leaf((43, 63), -45, 19, 12, c["cream"]),
            shine("M16 31 L30 43", "#FFFFFF", 3.0, 0.9)]


def icon_sun(p):
    """The daily garden: a sun coming up."""
    c = inks(p)
    out = []
    for i, deg in enumerate((180, 215, 250, 290, 325, 360)):
        out.append(leaf(polar(50, 64, deg, 27), deg, 23, 12, c["gold"], belly=1.0, stroke=c["edge"], sw=2.4))
    out.append(radial("day", 42, 52, 34, [(0, "#FFE38C", 1), (1, "#F0A01C", 1)]))
    out.append(path("M25 66 C25 33 75 33 75 66 Z", "url(#day)", c["edge"], EW))
    out.append(shine("M34 60 C34 50 39 45 46 43", "#FFF6CF", 3.6, 0.95))
    out.append(path("M6 68 C30 62 70 62 94 68 C82 84 18 84 6 68 Z", c["green"], c["edge"], EW))
    out.append(path("M22 71 C40 68 60 68 78 71", stroke=c["cut"], width=3.0))
    return out


def icon_sprout(p):
    """The first spring: a seedling."""
    c = inks(p)
    return [path("M50 78 C50 66 50 56 50 44", stroke=c["green"], width=7.0),
            leaf((49, 48), 205, 39, 26, c["leaf"], stroke=c["edge"], sw=3.0),
            half_leaf((49, 48), 205, 39, 26, "#E8F8B8", 1, 0.7),
            leaf((51, 44), -38, 42, 28, c["green"], stroke=c["edge"], sw=3.0),
            half_leaf((51, 44), -38, 42, 28, "#8FCB84", 0, 0.7),
            path("M51 44 L75 26 M49 48 L26 37", stroke=c["cut"], width=2.6),
            path("M14 86 C22 68 78 68 86 86 Z", c["wood"] if p == 0 else "#8A6238", c["edge"], EW),
            shine("M28 79 C36 73 46 72 54 73", "#D9B585", 3.0, 0.8)]


def icon_book(p):
    """The almanac."""
    c = inks(p)
    return [path("M22 14 L80 14 L80 90 L22 90 C16 90 16 80 22 80 Z", c["cream"], c["edge"], EW * 0.9),
            path("M22 80 L80 80 M24 85 L80 85", stroke=c["edge"], width=1.4, opacity=0.6),
            linear("cover", 20, 10, 82, 82, [(0, "#3F5294", 1), (1, "#1C2750", 1)]),
            path("M22 8 L80 8 L80 76 L22 76 C18 76 16 79 16 84 L16 14 C16 10 18 8 22 8 Z",
                 "url(#cover)", c["edge"] if p == 1 else CARD, 3.6),
            path("M28 8 L28 76", stroke="#8FA0DC", width=2.0, opacity=0.7),
            leaf((44, 58), -52, 36, 22, SUN),
            path("M44 58 L62 35", stroke="#8A5A10", width=2.4),
            path("M62 8 L74 8 L74 36 L68 30 L62 36 Z", c["terra"], c["edge"], 2.0),
            shine("M34 14 L56 14", "#C9D4FF", 3.0, 0.7)]


def icon_tools(p):
    """Settings: a trowel and a hand fork, crossed."""
    c = inks(p)
    metal = "#9FC3C6" if p == 0 else "#5E98A4"
    trowel = ['<g transform="rotate(42 50 50)">',
              path("M50 6 C66 18 66 36 58 46 L42 46 C34 36 34 18 50 6 Z", metal, c["edge"], EW),
              shine("M43 38 C39 28 42 19 48 13", "#EAF8F8", 3.4, 0.9),
              path("M50 46 L50 60", stroke=c["edge"], width=7.0),
              rect(42, 59, 16, 34, c["wood"], 8), path("M42 67 L42 85 C42 96 58 96 58 85 L58 67 "
                                                       "C58 56 42 56 42 67 Z", "none", c["edge"], EW * 0.9),
              "</g>"]
    fork = ['<g transform="rotate(-42 50 50)">',
            path("M34 10 L34 34 C34 48 66 48 66 34 L66 10", stroke=c["edge"], width=5.0 + 2 * EW),
            path("M34 10 L34 34 C34 48 66 48 66 34 L66 10 M50 10 L50 44", stroke=metal, width=5.0),
            path("M50 46 L50 60", stroke=c["edge"], width=7.0),
            rect(42, 59, 16, 34, c["terra"], 8), path("M42 67 L42 85 C42 96 58 96 58 85 L58 67 "
                                                      "C58 56 42 56 42 67 Z", "none", c["edge"], EW * 0.9),
            "</g>"]
    return fork + trowel


def icon_undo(p):
    c = inks(p)
    return [path("M24 42 C40 18 82 24 82 56 C82 76 66 86 48 84", stroke=c["edge"], width=10.0 + 2 * EW),
            path("M24 42 C40 18 82 24 82 56 C82 76 66 86 48 84", stroke=c["green"], width=10.0),
            path("M9 30 L44 27 L29 61 Z", c["green"], c["edge"], EW),
            shine("M44 28 C58 24 70 30 74 40", "#CDEFC0", 3.4, 0.9)]


def icon_play(p):
    c = inks(p)
    return [path("M24 14 C24 9 29 8 33 10 L84 44 C89 47 89 53 84 56 L33 90 C29 92 24 91 24 86 Z",
                 c["green"], c["edge"], EW),
            shine("M32 20 L32 60", "#CDEFC0", 5.0, 0.85)]


def icon_pause(p):
    c = inks(p)
    return [rect(22, 14, 20, 72, c["green"], 8), rect(58, 14, 20, 72, c["green"], 8),
            shine("M29 22 L29 62", "#CDEFC0", 4.0, 0.85), shine("M65 22 L65 62", "#CDEFC0", 4.0, 0.85)]


def icon_share(p):
    """A seed packet with its seeds flying up."""
    c = inks(p)
    return [path("M18 46 L34 46 L34 58 L30 58 L30 82 L70 82 L70 58 L66 58 L66 46 L82 46 L82 92 L18 92 Z",
                 c["wood"], c["edge"], EW),
            path("M42 70 L42 38 L28 38 L50 8 L72 38 L58 38 L58 70 Z", c["green"], c["edge"], EW),
            shine("M37 33 L49 17", "#CDEFC0", 3.6, 0.9),
            shine("M24 54 L24 80", "#FFE0A0", 3.0, 0.9)]


def icon_bell(p):
    """Sound."""
    c = inks(p)
    return [circle(50, 80, 9, c["terra"], c["edge"], EW * 0.9),
            linear("brass", 24, 20, 76, 74, [(0, "#FFD978", 1), (0.5, HONEY, 1), (1, "#B4701A", 1)]),
            path("M50 12 C32 12 28 28 28 44 C28 58 22 66 14 72 L86 72 C78 66 72 58 72 44 C72 28 68 12 50 12 Z",
                 "url(#brass)", c["edge"], EW),
            circle(50, 11, 6, c["wood"], c["edge"], 3.0),
            shine("M37 46 C37 32 40 24 48 21", "#FFF4C8", 4.4, 0.95),
            path("M10 30 C13 24 16 21 21 18 M90 30 C87 24 84 21 79 18", stroke=c["green"], width=4.6)]


def icon_shake(p):
    """Vibration: a phone that buzzes."""
    c = inks(p)
    return [rect(31, 12, 38, 76, NIGHT, 9), rect(36, 22, 28, 52, c["cream"], 3),
            circle(50, 81, 3, c["cream"]),
            leaf((43, 58), -55, 26, 17, c["leaf"]),
            path("M20 32 C14 40 14 60 20 68 M80 32 C86 40 86 60 80 68", stroke=c["terra"], width=6.0),
            path("M9 24 C1 38 1 62 9 76 M91 24 C99 38 99 62 91 76", stroke=c["terra"], width=4.0),
            shine("M37 16 L52 16", "#C9D4FF", 2.4, 0.8)]


def icon_snail(p):
    """Reduced motion."""
    c = inks(p)
    out = [path("M8 82 C20 80 30 78 40 78 L76 78 C86 76 86 62 84 52 C83 44 92 42 94 50 C98 66 94 88 76 88 "
                "L14 88 C8 88 6 86 8 82 Z", c["leaf"], c["edge"], EW * 0.9),
           path("M85 46 L80 26 M93 47 L95 28", stroke=c["edge"], width=4.0),
           circle(80, 24, 4.6, c["edge"]), circle(95, 26, 4.6, c["edge"]),
           radial("whorl", 36, 38, 42, [(0, "#F6B27F", 1), (0.55, TERRA, 1), (1, "#9C3F1C", 1)]),
           circle(45, 51, 31, "url(#whorl)", c["edge"], EW)]
    pts = []
    for i in range(80):
        t = i / 79
        pts.append(polar(45, 51, 100 + 620 * t, 23 * (1 - 0.82 * t)))
    out.append(path("M" + " L".join(pt(q) for q in pts), stroke=CARD, width=3.6))
    out.append(shine("M24 40 C28 30 36 25 45 24", "#FFE3C9", 4.0, 0.9))
    return out


def icon_ribbon(p):
    """A neighbour beaten: a rosette."""
    c = inks(p)
    out = [path("M33 58 L20 94 L33 88 L41 97 L52 66 Z", NIGHT, c["edge"], 3.0),
           path("M67 58 L80 94 L67 88 L59 97 L48 66 Z", c["terra"], c["edge"], 3.0)]
    for i in range(12):
        x, y = polar(50, 42, i * 30, 27)
        out.append(circle(x, y, 11, c["terra"], c["edge"], 2.6))
    out.append(circle(50, 42, 29, c["terra"]))
    out.append(radial("boss", 43, 34, 30, [(0, "#FFE89A", 1), (1, "#E9960F", 1)]))
    out.append(circle(50, 42, 22, "url(#boss)", c["edge"], 3.0))
    out.append(path("M39 43 L47 51 L62 34", stroke=BROWN, width=6.6))
    out.append(shine("M34 37 C36 29 42 24 50 23", "#FFFBE0", 3.4, 0.95))
    return out


def icon_seed(p):
    """Not yet: an empty seed waiting."""
    faded = "#B4A77F" if p == 1 else "#8FA0DC"
    return [circle(50, 50, 34, "none", faded, 5.0),
            path("M50 66 C50 58 50 52 50 46", stroke=faded, width=5.0),
            leaf((50, 50), 215, 20, 13, faded), leaf((50, 46), -35, 22, 14, faded)]


def icon_laurel(p):
    """The win."""
    c = inks(p)
    out = []
    for side in (-1, 1):
        stem = [polar(50, 48, 90 - side * (14 + 24 * i), 37) for i in range(7)]
        out.append(path("M" + " L".join(pt(q) for q in stem), stroke=c["green"], width=3.6))
        for i in range(1, 7):
            deg = 90 - side * (14 + 24 * i)
            heading = deg - side * 90
            for off, fill in ((-38, c["green"]), (38, c["leaf"])):
                out.append(leaf(stem[i], heading + off, 21 - i, 10.5 - i * 0.4, fill, stroke=c["edge"], sw=1.6))
    out.append(circle(50, 86, 7, c["terra"], c["edge"], 2.6))
    return out


def star_points(cx, cy, r0, r1, count=5, turn=-90.0):
    pts = []
    for i in range(count * 2):
        pts.append(polar(cx, cy, turn + i * 180 / count, r0 if i % 2 == 0 else r1))
    return pts


def icon_star(p):
    """A reward."""
    c = inks(p)
    outer = star_points(50, 54, 46, 21)
    out = [linear("gilt", 20, 10, 80, 92, [(0, "#FFE58A", 1), (0.5, SUN, 1), (1, "#C57A0C", 1)]),
           path(poly_d(outer), "url(#gilt)", c["edge"], EW)]
    for i in range(0, 10, 2):  # the facets
        out.append(path(poly_d([(50, 54), outer[i], outer[(i + 1) % 10]]), "#FFF4BE").replace("/>", ' opacity="0.55"/>'))
    return out


def icon_lock(p):
    """Still locked."""
    c = inks(p)
    return [path("M31 48 L31 34 C31 8 69 8 69 34 L69 48", stroke=c["edge"], width=8.0 + 2 * EW),
            path("M31 48 L31 34 C31 8 69 8 69 34 L69 48", stroke="#B9C6C2", width=8.0),
            linear("hasp", 20, 44, 80, 90, [(0, "#F9C868", 1), (1, "#C57A1A", 1)]),
            rect(20, 44, 60, 48, "url(#hasp)", 10),
            path("M30 44 L70 44 C76 44 80 48 80 54 L80 82 C80 88 76 92 70 92 L30 92 C24 92 20 88 20 82 "
                 "L20 54 C20 48 24 44 30 44 Z", "none", c["edge"], EW),
            circle(50, 64, 7, BROWN), path("M50 66 L50 79", stroke=BROWN, width=6.0),
            shine("M28 54 L28 76", "#FFEBB4", 4.0, 0.95)]


def icon_person(p):
    """An account: a gardener under a hat."""
    c = inks(p)
    return [path("M14 92 C16 68 32 62 50 62 C68 62 84 68 86 92 Z", c["green"], c["edge"], EW),
            path("M42 63 L50 76 L58 63", c["cream"], c["edge"], 2.6),
            circle(50, 44, 19, "#E7B58A", c["edge"], EW * 0.9),
            ellipse(50, 30, 34, 11, c["wood"], c["edge"], EW * 0.9),
            path("M31 29 C31 8 69 8 69 29 C60 34 40 34 31 29 Z", c["straw"], c["edge"], EW * 0.9),
            path("M32 25 C42 30 58 30 68 25", stroke=c["terra"], width=5.0),
            shine("M37 22 C38 16 43 13 49 12", "#FFF0C0", 3.0, 0.9),
            shine("M22 80 C26 72 32 69 38 68", "#8FCB84", 3.4, 0.9)]


def icon_search(p):
    c = inks(p)
    return [path("M62 62 L88 88", stroke=c["edge"], width=11.0 + 2 * EW),
            path("M62 62 L88 88", stroke=c["wood"], width=11.0),
            radial("lens", 34, 34, 36, [(0, "#FFFFFF", 1), (1, "#A8D2D4", 1)]),
            circle(42, 42, 29, "url(#lens)", c["edge"], 4.0 + 2 * EW),
            circle(42, 42, 29, "none", c["green"], 4.0),
            shine("M27 38 C29 30 34 26 41 25", "#FFFFFF", 4.4, 0.95)]


def icon_close(p):
    c = inks(p)
    return [path("M22 22 L78 78 M78 22 L22 78", stroke=c["edge"], width=11.0 + 2 * EW),
            path("M22 22 L78 78 M78 22 L22 78", stroke=c["terra"], width=11.0),
            shine("M24 22 L40 38", "#FFD9C2", 3.4, 0.9)]


def icon_again(p):
    """Once more: a turning arrow."""
    c = inks(p)
    arc = "M80 38 C72 20 52 12 36 20 C18 28 12 50 22 68 C34 86 60 90 76 74"
    return [path(arc, stroke=c["edge"], width=10.0 + 2 * EW), path(arc, stroke=c["green"], width=10.0),
            path("M92 16 L92 52 L57 44 Z", c["green"], c["edge"], EW),
            shine("M26 40 C30 30 38 24 48 22", "#CDEFC0", 3.4, 0.9)]


ICONS = {"back": icon_back, "next": icon_next, "chevron": icon_chevron, "home": icon_home, "hat": icon_hat,
         "pots": icon_pots, "letter": icon_letter, "sun": icon_sun, "sprout": icon_sprout, "book": icon_book,
         "tools": icon_tools, "undo": icon_undo, "play": icon_play, "pause": icon_pause, "share": icon_share,
         "bell": icon_bell, "shake": icon_shake, "snail": icon_snail, "ribbon": icon_ribbon, "seed": icon_seed,
         "laurel": icon_laurel, "star": icon_star, "lock": icon_lock, "person": icon_person,
         "search": icon_search, "close": icon_close, "again": icon_again}


def glint():
    """A four-pointed spark of light."""
    return [path("M50 2 C53 36 64 47 98 50 C64 53 53 64 50 98 C47 64 36 53 2 50 C36 47 47 36 50 2 Z", "#FFFFFF")]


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
    out["lily"] = svg(lily())
    out["warning"] = svg(warning())
    for name, draw in ICONS.items():
        for p in (0, 1):
            body = draw(p) if name in ("pots", "seed") else light_up(draw(p), (inks(p)["edge"], inks(p)["cut"]))
            out["icon_%s_%d" % (name, p)] = svg(body)
    out["glint"] = svg(glint())
    return out


def tile_ground(size, gap, width):
    """The two gardeners' grounds under the icon: deep blue glaze, and warm paper in faint shade."""
    body = [radial("night", size * 0.18, size * 0.12, size * 0.9, [(0, "#4A60AA", 1), (0.5, "#2A3A78", 1),
                                                                  (1, "#141B3E", 1)]),
            linear("day", size * 0.5, size * 0.5, size, size, [(0, "#FCF5E2", 1), (1, "#E9D8AE", 1)]),
            rect(0, 0, size, size, "url(#day)"), path("M0 0 L%d 0 L0 %d Z" % (size, size), "url(#night)")]
    for s in range(size + gap, size * 2 - 30, gap):
        body.append(path("M%d %d L%d %d" % (s - size, size, size, s - size), stroke=SHADE, width=width,
                         cap="butt", opacity=0.24))
    body.append(path("M0 %d L%d 0" % (size, size), stroke="#FFE7B0", width=size * 0.006, opacity=0.6))
    body.append(radial("halo", size / 2, size / 2, size * 0.48,
                       [(0, "#FFF0C2", 1), (0.62, "#FFDB7A", 0.55), (1, "#FFD05A", 0)]))
    body.append(circle(size / 2, size / 2, size * 0.48, "url(#halo)"))
    return body


def medallion(cx, cy, scale):
    """The sunflower in a glazed pot, on a soft shadow, with one spark of light."""
    body = [glow("drop", cx + 3 * scale, cy + 5 * scale, 50 * scale, 49 * scale, "#22160C", 0.5)]
    body += ['<g transform="translate(%s %s) scale(%s)">' % (n(cx - 50 * scale), n(cy - 50 * scale), n(scale))]
    body += pot(1)
    body += ['<g transform="translate(9 9) scale(0.82)">'] + sunflower(1) + ["</g>", "</g>"]
    for x, y, r in [(cx + 37 * scale, cy - 41 * scale, 8 * scale), (cx - 45 * scale, cy + 31 * scale, 4.5 * scale)]:
        body.append(path(poly_d(star_points(x, y, r, r * 0.2, 4)), "#FFFFFF"))
    return body


def icon():
    """One sunflower between the two gardeners' grounds, lit from behind.

    Full bleed with everything that matters inside the middle two thirds, so any launcher mask fits.
    """
    return svg(tile_ground(512, 34, 11) + medallion(256, 256, 3.3), 512)


def icon_background():
    """The two gardeners' grounds, for Android's adaptive icon (the launcher crops the edges)."""
    return svg(tile_ground(432, 29, 9), 432)


def icon_foreground():
    """The sunflower alone, inside the part of an adaptive icon every launcher shows."""
    return svg(medallion(216, 216, 2.3), 432)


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

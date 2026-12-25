#!/usr/bin/env python3
"""Pictures of the art, without Godot: the same shapes, sizes and layering as plant_art.gd.

    python3 preview.py OUTDIR     sheet.png, bed.png, bed_gray.png, small_gray.png, icon.png
                                  and rewrites tests/art/expected.json
"""
import io
import json
import sys
from functools import lru_cache
from pathlib import Path

import cairosvg
from PIL import Image, ImageDraw, ImageFont

import make_art as art

FONTS = Path(__file__).resolve().parent.parent / "fonts"
SHAPES = art.shapes()
NAMES = list(art.PLANTS)

# Keep equal to plant_art.gd.
PLANT_SPAN = 100.0 / 42.0   # side of a plant's picture, in radii
POT_SPAN = 2.0 * 50.0 / 47.0 * 0.95


@lru_cache(maxsize=None)
def shape(name, px):
    png = cairosvg.svg2png(bytestring=SHAPES[name].encode(), output_width=px, output_height=px)
    return Image.open(io.BytesIO(png)).convert("RGBA")


def put(im, name, cx, cy, side):
    px = max(1, round(side))
    s = shape(name, px)
    im.alpha_composite(s, (round(cx - px / 2), round(cy - px / 2)))


def font(name, size):
    return ImageFont.truetype(str(FONTS / name), size)


def paper(w, h):
    import random
    rng = random.Random(7)
    im = Image.new("RGBA", (w, h), art.PAPER)
    d = ImageDraw.Draw(im, "RGBA")
    for _ in range(w * h // 700):
        x, y = rng.randrange(w), rng.randrange(h)
        d.point((x, y), fill=(122, 98, 60, rng.randrange(14, 40)))
    return im


def cell(im, x, y, side, kind, owner=0, shaded=False, warn=False):
    cx, cy = x + side / 2, y + side / 2
    if kind == "pond":
        put(im, "pond", cx, cy, side)
        return
    put(im, "compost" if kind == "compost" else "soil", cx, cy, side)
    if shaded:
        put(im, "shade", cx, cy, side)
    if kind in NAMES:
        put(im, "pot_%d" % owner, cx, cy, side * 0.465 * POT_SPAN)
        put(im, "%s_%d" % (kind, owner), cx, cy, side * 0.31 * PLANT_SPAN)
    if warn:
        put(im, "warning", x + side * 0.82, y + side * 0.18, side * 0.17 * 2.08)


def sheet():
    w, h = 1320, 900
    im = paper(w, h)
    d = ImageDraw.Draw(im)
    d.text((40, 24), "Shared Garden: the pieces", font=font("EBGaramond.ttf", 44), fill=art.INK)
    labels = ["Sunflower", "Mint", "Beehive", "Rose", "Fern", "Lettuce"]
    for i, (name, label) in enumerate(zip(NAMES, labels)):
        x = 40 + i * 212
        d.text((x + 90, 96), label, font=font("Inter-SemiBold.otf", 22), fill=art.INK, anchor="ma")
        cell(im, x, 132, 180, name, 0)
        cell(im, x, 326, 180, name, 1)
    d.text((40, 516), "dark pot above, light pot below", font=font("Inter-Regular.otf", 18), fill="#6F6F5E")
    extras = [("soil", "Free plot"), ("shaded", "Shade"), ("compost", "Compost"), ("pond", "Pond"),
              ("warn", "Would wither"), ("shaded_pot", "Shaded plant")]
    for i, (kind, label) in enumerate(extras):
        x = 40 + i * 212
        if kind == "shaded":
            cell(im, x, 560, 180, "soil", shaded=True)
        elif kind == "warn":
            cell(im, x, 560, 180, "rose", 1, warn=True)
        elif kind == "shaded_pot":
            cell(im, x, 560, 180, "fern", 0, shaded=True)
        else:
            cell(im, x, 560, 180, kind)
        d.text((x + 90, 756), label, font=font("Inter-SemiBold.otf", 22), fill=art.INK, anchor="ma")
    d.text((40, 806), "Titles and names are set in EB Garamond, controls in Inter.",
           font=font("EBGaramond.ttf", 30), fill=art.INK)
    return im


BED = [
    "..Ss...", "..rR h.", "..rl~rh", "lfMhmmm", "fsMFmmm", ".MMsmFs", ".MMMmsl",
]
KINDS = {"s": "sunflower", "m": "mint", "h": "hive", "r": "rose", "f": "fern", "l": "lettuce"}


def bed(cell_px):
    """A made-up position. Capitals are the light pots here; lower case the dark ones."""
    rows = [r.replace(" ", "") for r in BED]
    gap = round(cell_px * 7 * 0.012)
    pad = gap * 3
    side = cell_px * 7 + gap * 6 + pad * 2
    im = paper(side, side)
    suns = [(r, c) for r, row in enumerate(rows) for c, ch in enumerate(row.ljust(7, ".")) if ch.lower() == "s"]
    for r, row in enumerate(rows):
        for c, ch in enumerate(row.ljust(7, ".")[:7]):
            x, y = pad + c * (cell_px + gap), pad + r * (cell_px + gap)
            kind = "pond" if ch == "~" else KINDS.get(ch.lower(), "soil")
            if (r, c) in [(1, 0), (2, 1)]:
                kind = "compost"
            shaded = any(abs(r - a) + abs(c - b) == 1 for a, b in suns)
            cell(im, x, y, cell_px, kind, 1 if ch.isupper() else 0, shaded, warn=(r, c) == (1, 3))
    return im


def small_gray():
    """All twelve pieces at the size of a plot on a small phone (48 px), shown 1:1 and enlarged."""
    side = 48
    im = paper(6 * 56 + 8, 2 * 56 + 8)
    for i, name in enumerate(NAMES):
        for p in (0, 1):
            cell(im, 8 + i * 56, 8 + p * 56, side, name, p)
    big = im.resize((im.width * 4, im.height * 4), Image.NEAREST)
    out = Image.new("RGBA", (big.width, big.height + im.height + 16), "white")
    out.alpha_composite(im, (8, 8))
    out.alpha_composite(big, (0, im.height + 16))
    return out.convert("L")


def expected():
    """What each shape covers and its mean colour at 100 px; tests/art holds Godot to it."""
    out = {}
    for name in SHAPES:
        im = shape(name, 100)
        solid = [p for p in zip(*[iter(im.tobytes())] * 4) if p[3] >= 128]
        box = im.getchannel("A").point(lambda a: 255 if a >= 128 else 0).getbbox()
        out[name] = {"cover": round(len(solid) / 10000, 4), "box": list(box),
                     "rgb": [round(sum(p[i] for p in solid) / len(solid)) for i in range(3)]}
    target = Path(__file__).resolve().parents[2] / "tests" / "art" / "expected.json"
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(out, indent=1) + "\n")


def icons():
    """Every painted icon on paper and on dark ink."""
    names = list(art.ICONS)
    per = 9
    rows = (len(names) + per - 1) // per
    w, h = per * 140 + 40, rows * 290 + 40
    im = paper(w, h)
    d = ImageDraw.Draw(im)
    for i, name in enumerate(names):
        x, y = 20 + (i % per) * 140, 20 + (i // per) * 290
        put(im, "icon_%s_1" % name, x + 70, y + 60, 110)
        d.rounded_rectangle([x + 8, y + 128, x + 132, y + 244], 10, fill=art.NIGHT)
        put(im, "icon_%s_0" % name, x + 70, y + 186, 96)
        d.text((x + 70, y + 252), name, font=font("Inter-Regular.otf", 18), fill=art.INK, anchor="ma")
    return im


def overview(mark):
    """One picture: the pieces, a bed in colour, the same bed in grey, and the app icon."""
    top = sheet()
    board = bed(84)
    grey = board.convert("L").convert("RGBA")
    im = paper(top.width, top.height + board.height + 90)
    im.alpha_composite(top, (0, 0))
    y = top.height + 40
    d = ImageDraw.Draw(im)
    d.text((40, y - 36), "A bed", font=font("Inter-SemiBold.otf", 22), fill=art.INK)
    d.text((40 + board.width + 20, y - 36), "The same in grey", font=font("Inter-SemiBold.otf", 22), fill=art.INK)
    im.alpha_composite(board.crop((0, 0, board.width, board.height)), (20, y))
    small = grey.resize((board.width * 3 // 4, board.height * 3 // 4), Image.LANCZOS)
    im.alpha_composite(small, (board.width + 40, y))
    side = 136
    mask = Image.new("L", (side, side), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, side - 1, side - 1], 32, fill=255)
    x, below = board.width + 56, y + small.height + 20
    im.paste(mark.resize((side, side), Image.LANCZOS), (x, below), mask)
    d.text((x + side + 24, below + side // 2), "App icon", font=font("Inter-SemiBold.otf", 22),
           fill=art.INK, anchor="lm")
    return im.convert("RGB")


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    sheet().convert("RGB").save(out / "sheet.png")
    b = bed(106)
    b.convert("RGB").save(out / "bed.png")
    b.convert("L").resize((b.width // 2, b.height // 2), Image.LANCZOS).save(out / "bed_gray.png")
    small_gray().save(out / "small_gray.png")
    icons().convert("RGB").save(out / "icons.png")
    png = cairosvg.svg2png(bytestring=art.icon().encode())
    mark = Image.open(io.BytesIO(png)).convert("RGBA")
    mark.save(out / "icon.png")
    overview(mark).save(out / "preview.png", optimize=True)
    expected()


if __name__ == "__main__":
    main()

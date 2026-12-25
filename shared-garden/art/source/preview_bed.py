#!/usr/bin/env python3
"""A picture of the painted bed, the way board_view.gd lays it out, without running the game.

    python3 preview_bed.py out.png [plantings]     (needs cairosvg, numpy, scipy, Pillow)

Uses ../textures (make_textures.py) and the shapes of ../shapes.gd. For trying a look quickly;
the game itself is the truth.
"""
import io
import re
import sys
from pathlib import Path

import cairosvg
import numpy as np
from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent
ART = HERE.parent
sys.path.insert(0, str(ART.parent / "reference"))
import rules as R  # noqa: E402
from gen_fixtures import RECOMMENDED, move_of  # noqa: E402

SAMPLE = [290, 93, 293, 95, 262, 47, 236, 83, 29, 38, 41, 224,
          218, 266, 227, 122, 163, 109, 157, 3, 156, 166, 118, 12]

# keep equal to board_view.gd
FRAME_RATIO = 36 / 944      # the rail, as a share of the bed's outer side (texture: 1024 - 2*40)
MARGIN_RATIO = 40 / 944
GAP_RATIO = 0.012           # soil between plots, as a share of the inner side
POT = 0.41                  # pot radius, in plot sides
PLANT = 0.275


def shapes():
    text = (ART / "shapes.gd").read_text()
    return dict(re.findall(r'"(\w+)": \'(<svg.*?</svg>)\'', text))


SHAPES = shapes()
_cache = {}


def shape(name, px):
    key = (name, px)
    if key not in _cache:
        png = cairosvg.svg2png(bytestring=SHAPES[name].encode(), output_width=px, output_height=px)
        _cache[key] = Image.open(io.BytesIO(png)).convert("RGBA")
    return _cache[key]


def tex(name):
    return Image.open(ART / "textures" / (name + ".png")).convert("RGBA")


def paste(canvas, img, box):
    x, y, w, h = [int(round(v)) for v in box]
    canvas.alpha_composite(img.resize((w, h), Image.LANCZOS), (x, y))


def multiply(canvas, img, box):
    x, y, w, h = [int(round(v)) for v in box]
    over = img.resize((w, h), Image.LANCZOS)
    region = canvas.crop((x, y, x + w, y + h))
    a = np.asarray(over, float)[..., 3:] / 255
    c = np.asarray(over, float)[..., :3] / 255
    base = np.asarray(region, float)
    out = base.copy()
    out[..., :3] = base[..., :3] * (1 - a + a * c) * 1.0
    canvas.paste(Image.fromarray(out.astype(np.uint8), "RGBA"), (x, y))


def render(state, side=780, scale=1):
    W = side
    canvas = Image.new("RGBA", (W, W), (242, 234, 215, 255))
    outer = W * 0.94
    o = (W - outer) / 2
    paste(canvas, tex("bed"), (o - outer * MARGIN_RATIO, o - outer * MARGIN_RATIO,
                               outer * (1 + 2 * MARGIN_RATIO), outer * (1 + 2 * MARGIN_RATIO)))
    inner = outer * (1 - 2 * FRAME_RATIO)
    io_ = o + outer * FRAME_RATIO
    pad = inner * 0.014
    n = 7
    gap = inner * GAP_RATIO
    cell = (inner - 2 * pad - gap * (n - 1)) / n
    shaded = R.shaded_cells(state)
    for c in range(R.CELLS):
        r, col = divmod(c, n)
        x = io_ + pad + col * (cell + gap)
        y = io_ + pad + r * (cell + gap)
        k = state.kind[c]
        sh = cell * 160 / 128
        paste(canvas, tex("plot_shadow"), (x - (sh - cell) / 2 + cell * 0.02, y - (sh - cell) / 2 + cell * 0.035, sh, sh))
        if k == R.POND:
            paste(canvas, tex("pond"), (x, y, cell, cell))
            paste(canvas, shape("lily", int(cell)), (x, y, cell, cell))
        elif k == R.EMPTY and state.compost[c]:
            paste(canvas, tex("compost_%d" % (c % 2)), (x, y, cell, cell))
        else:
            paste(canvas, tex("soil_%d" % ((c * 7 + c // 7) % 4)), (x, y, cell, cell))
        if shaded[c] and k != R.POND:
            paste(canvas, tex("shade"), (x, y, cell, cell))
        if k not in (R.EMPTY, R.POND):
            p = state.owner[c]
            pr = cell * POT
            cx, cy = x + cell / 2, y + cell / 2
            paste(canvas, tex("contact_shadow"), (cx - pr * 1.18, cy - pr * 1.1, pr * 2.5, pr * 2.5))
            ps = pr * 2 * 50 / 47 * 0.95
            paste(canvas, shape("pot_%d" % p, int(ps)), (cx - ps / 2, cy - ps / 2, ps, ps))
            pl = cell * PLANT * 100 / 42
            paste(canvas, shape("%s_%d" % (R.PLANT_NAMES[k], p), int(pl)), (cx - pl / 2, cy - pl / 2, pl, pl))
    return canvas


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "bed_preview.png"
    count = int(sys.argv[2]) if len(sys.argv) > 2 else 22
    s = R.State.new(RECOMMENDED)
    for code in SAMPLE[:count]:
        s.play(move_of(code))
    render(s).convert("RGB").save(out)


if __name__ == "__main__":
    main()

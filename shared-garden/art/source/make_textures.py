#!/usr/bin/env python3
"""The painted surfaces of the bed: soil, compost, shade, the wooden frame, the pond, shadows.

    python3 make_textures.py         rewrite ../textures/*.png  (needs numpy, scipy, Pillow)

These are things vectors cannot paint well (grain, crumbs, soft light), so they are made here once
as pictures and stretched by the game. The light always falls from the upper left, as on the plants.
Every texture is made from a fixed seed, so running this again gives the same files.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

OUT = Path(__file__).resolve().parent.parent / "textures"
LIGHT = np.array([-0.62, -0.62, 0.48])  # from the upper left, a little above
LIGHT = LIGHT / np.linalg.norm(LIGHT)


def hexc(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float) / 255.0


# ------------------------------------------------------------------ noise

def tile_noise(rng, size, cells):
    """Smooth noise that wraps at the edges, `cells` bumps across."""
    field = ndimage.gaussian_filter(rng.standard_normal((size, size)), size / cells / 2.2, mode="wrap")
    return (field - field.min()) / (field.max() - field.min() + 1e-9)


def fbm(rng, size, base=4, octaves=5, falloff=0.55):
    out = np.zeros((size, size))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        cells = base * 2 ** o
        if cells > size:
            break
        out += amp * tile_noise(rng, size, cells)
        total += amp
        amp *= falloff
    out /= total
    return (out - out.min()) / (out.max() - out.min() + 1e-9)


def lit(height, strength):
    """Brightness of a bumpy surface under the light (1 = flat)."""
    gy, gx = np.gradient(height * strength)
    nz = np.ones_like(height)
    norm = np.sqrt(gx * gx + gy * gy + nz * nz)
    dot = (-gx * LIGHT[0] - gy * LIGHT[1] + nz * LIGHT[2]) / norm
    return dot / LIGHT[2]


def rounded_box(size, radius, inset=0.0):
    """Signed distance (pixels, negative inside) to a rounded square."""
    y, x = np.mgrid[0:size, 0:size] + 0.5
    half = size / 2 - inset
    qx = np.abs(x - size / 2) - (half - radius)
    qy = np.abs(y - size / 2) - (half - radius)
    outside = np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2)
    inside = np.minimum(np.maximum(qx, qy), 0)
    return outside + inside - radius


def save(name, rgb, alpha=None):
    OUT.mkdir(exist_ok=True)
    rgb = np.clip(rgb, 0, 1)
    if alpha is None:
        img = Image.fromarray((rgb * 255 + 0.5).astype(np.uint8), "RGB")
    else:
        a = np.clip(alpha, 0, 1)[..., None]
        img = Image.fromarray((np.concatenate([rgb, a], -1) * 255 + 0.5).astype(np.uint8), "RGBA")
    img.save(OUT / (name + ".png"), optimize=True)


def stamp_grains(rng, img, size, count, r0, r1, colors, alpha=1.0, mask=None):
    """Crumbs: small soft dots, each with a lit top and a shadowed underside."""
    y, x = np.mgrid[0:size, 0:size]
    for _ in range(count):
        cx, cy = rng.uniform(0, size, 2)
        r = rng.uniform(r0, r1)
        col = colors[rng.integers(len(colors))]
        # only touch a small window
        x0, x1 = int(max(cx - r * 2 - 2, 0)), int(min(cx + r * 2 + 3, size))
        y0, y1 = int(max(cy - r * 2 - 2, 0)), int(min(cy + r * 2 + 3, size))
        if x1 <= x0 or y1 <= y0:
            continue
        sx, sy = x[y0:y1, x0:x1], y[y0:y1, x0:x1]
        d = np.sqrt((sx - cx) ** 2 + (sy - cy) ** 2)
        body = np.clip(r - d + 0.7, 0, 1) * alpha
        shadow = np.clip(r - np.sqrt((sx - cx - r * 0.45) ** 2 + (sy - cy - r * 0.55) ** 2) + 0.7, 0, 1) * 0.35 * alpha
        light = np.clip(r * 0.45 - np.sqrt((sx - cx + r * 0.35) ** 2 + (sy - cy + r * 0.35) ** 2) + 0.7, 0, 1) * 0.35 * alpha
        if mask is not None:
            m = mask[y0:y1, x0:x1]
            body, shadow, light = body * m, shadow * m, light * m
        win = img[y0:y1, x0:x1]
        win *= (1 - shadow[..., None] * (1 - body[..., None]))
        win[:] = win * (1 - body[..., None]) + col * body[..., None]
        win[:] = win + (1 - win) * light[..., None]


# ------------------------------------------------------------------ the plots

PLOT = 256
RADIUS = 30


def mound(dist):
    """A plot is a low raised square of worked soil: light catches its upper left rim."""
    alpha = np.clip(-dist + 0.5, 0, 1)
    rim = np.clip(1 + dist / 22.0, 0, 1)  # 1 at the edge, 0 deep inside
    y, x = np.mgrid[0:PLOT, 0:PLOT] / PLOT
    toward_light = ((1 - x) + (1 - y)) / 2  # 1 at upper left
    light = rim ** 1.6 * (toward_light - 0.5) * 0.55
    return alpha, light


def soil_plot(seed, base="#AC8963", dark="#9A7752", light="#D3B68C", grains=55):
    """Worked soil, painted flat with a soft light: gouache, not a photograph."""
    rng = np.random.default_rng(seed)
    b, d, l = hexc(base), hexc(dark), hexc(light)
    y, x = np.mgrid[0:PLOT, 0:PLOT] / PLOT
    # one soft light across the plot, brighter toward the upper left
    sun = np.clip(1.15 - np.sqrt((x - 0.2) ** 2 + (y - 0.18) ** 2), 0, 1)
    img = d + (b - d) * np.clip(sun * 1.25, 0, 1)[..., None]
    # a faint brush texture
    brush = fbm(rng, PLOT, base=5, octaves=3, falloff=0.5) - 0.5
    img = img * (1 + 0.07 * brush)[..., None]
    dist = rounded_box(PLOT, RADIUS, inset=1.5)
    alpha, rim = mound(dist)
    inside = (dist < -5).astype(float)
    stamp_grains(rng, img, PLOT, grains, 1.1, 2.3, [d * 0.8, l, b * 1.1], 0.5, inside)
    stamp_grains(rng, img, PLOT, 3, 2.6, 4.2, [hexc("#C9B79A"), hexc("#B5A285")], 0.9, inside)
    img = img + rim[..., None] * np.where(rim[..., None] > 0, l - img * 0.5, img * 0.9)
    under = np.clip(1 + dist / 7.0, 0, 1) ** 2
    img = img * (1 - under[..., None] * 0.3 * np.clip((x + y) - 0.6, 0, 1)[..., None])
    return img, alpha


def compost_plot(seed):
    rng = np.random.default_rng(seed)
    img, alpha = soil_plot(seed, base="#7D5B3B", dark="#6B4C30", light="#A3815B", grains=25)
    dist = rounded_box(PLOT, RADIUS, inset=1.5)
    inside = (dist < -8).astype(float)
    y, x = np.mgrid[0:PLOT, 0:PLOT]
    # straw and dry stems: short pale strokes
    for _ in range(26):
        cx, cy = rng.uniform(20, PLOT - 20, 2)
        ang = rng.uniform(0, np.pi)
        ln = rng.uniform(10, 26)
        w = rng.uniform(1.2, 2.4)
        col = [hexc("#D8B26A"), hexc("#C49A52"), hexc("#E6CD8E")][rng.integers(3)]
        ux, uy = np.cos(ang), np.sin(ang)
        px, py = x - cx, y - cy
        along = px * ux + py * uy
        across = -px * uy + py * ux
        m = np.clip(w - np.abs(across) + 0.5, 0, 1) * np.clip(ln / 2 - np.abs(along) + 0.5, 0, 1) * inside
        sh = np.clip(w - np.abs(across - 1.6) + 0.5, 0, 1) * np.clip(ln / 2 - np.abs(along) + 0.5, 0, 1) * inside
        img *= (1 - 0.35 * sh * (1 - m))[..., None]
        img[:] = img * (1 - m[..., None]) + col * m[..., None]
    # curled dry leaves
    for _ in range(7):
        cx, cy = rng.uniform(40, PLOT - 40, 2)
        ang = rng.uniform(0, np.pi)
        a, b = rng.uniform(11, 16), rng.uniform(5, 7.5)
        px, py = x - cx, y - cy
        u = px * np.cos(ang) + py * np.sin(ang)
        v = -px * np.sin(ang) + py * np.cos(ang)
        e = (u / a) ** 2 + (v / b) ** 2
        m = np.clip((1 - e) * 6, 0, 1) * inside
        col = [hexc("#9C5B2A"), hexc("#B8743A"), hexc("#7E4A24")][rng.integers(3)]
        tone = 1 + 0.25 * np.clip(-v / b, -1, 1)
        img *= (1 - 0.4 * np.clip((1 - ((u - 2) / a) ** 2 - ((v - 3) / b) ** 2) * 6, 0, 1) * inside * (1 - m))[..., None]
        img[:] = img * (1 - m[..., None]) + (col * tone[..., None]) * m[..., None]
        vein = np.clip(0.9 - np.abs(v), 0, 1) * (np.abs(u) < a * 0.8) * m
        img[:] = img * (1 - 0.4 * vein[..., None])
    return img, alpha


def shade_overlay(seed):
    """A cool shadow with leaf-dapple, laid over a shaded plot (multiplied in by the game)."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:PLOT, 0:PLOT] + 0.5
    dist = rounded_box(PLOT, RADIUS, inset=1.5)
    inside = np.clip(-dist + 0.5, 0, 1)
    wash = 0.26 + 0.06 * (fbm(rng, PLOT, base=3, octaves=3) - 0.5)
    # brushed lines across the plot, the printed sign for shade, softened by hand
    period = PLOT / 4.6
    u = (x + y) / np.sqrt(2)
    wobble = 2.2 * (fbm(rng, PLOT, base=4, octaves=2) - 0.5) * 2
    phase = np.abs(((u + wobble) % period) - period / 2)
    stroke_w = 15.0 + 3.0 * (fbm(rng, PLOT, base=6, octaves=2) - 0.5) * 2
    lines = np.clip(stroke_w / 2 - phase + 0.8, 0, 1)
    lines *= 0.72 + 0.2 * fbm(rng, PLOT, base=5, octaves=2)  # dry brush: uneven paint
    edge = np.clip(-dist / 8.0, 0, 1)
    alpha = np.clip(wash + lines * 0.62, 0, 1) * inside * (0.75 + 0.25 * edge)
    col = np.ones((PLOT, PLOT, 3)) * hexc("#34509F")
    return col, alpha


def leaf_shadow(seed):
    """The shadow of one big sunflower leaf, falling across a shaded plot."""
    size = PLOT
    y, x = np.mgrid[0:size, 0:size] / size
    rng = np.random.default_rng(seed)
    # a broad heart-shaped leaf seen from above, pointing to the lower right
    u = (x - 0.2) * 0.8 + (y - 0.2) * 0.6
    v = -(x - 0.2) * 0.6 + (y - 0.2) * 0.8
    width = 0.42 * np.sin(np.clip(u / 0.95, 0, 1) * np.pi) ** 0.7
    m = np.clip((width - np.abs(v)) * 40, 0, 1) * (u > 0)
    m = ndimage.gaussian_filter(m, 5)
    return m


# ------------------------------------------------------------------ the bed and its frame

BED = 1024
MARGIN = 40          # room for the frame's shadow on the paper
FRAME = 36           # the wooden rail, inside the margin


def wood(rng, w, h, along_x=True, tint="#A7743F"):
    """Painted planks: long grain, a few knots, light along the top edge."""
    if not along_x:
        out = wood(rng, h, w, True, tint)
        return out.transpose(1, 0, 2)
    base = hexc(tint)
    yy, xx = np.mgrid[0:h, 0:w]
    streak = fbm(rng, 256, base=2, octaves=5)
    streak = ndimage.zoom(streak, (h / 256, max(w, 256) / 256), order=1)[:h, :w]
    stretch = np.interp(np.linspace(0, 255, w), np.arange(256), np.arange(256)).astype(int)
    grain_rows = fbm(rng, 256, base=8, octaves=4)[:, 0]
    rows = np.interp(np.linspace(0, 255, h), np.arange(256), grain_rows)
    g = rows[:, None] * 0.7 + streak * 0.3
    lines = 0.5 + 0.5 * np.sin(g * 60 + xx / w * 3)
    tone = 0.93 + 0.05 * lines + 0.06 * (streak - 0.5)
    img = base * tone[..., None]
    return img


def bed_texture():
    rng = np.random.default_rng(11)
    img = np.zeros((BED, BED, 3))
    alpha = np.zeros((BED, BED))
    y, x = np.mgrid[0:BED, 0:BED] + 0.5
    outer = rounded_box(BED, 26, inset=MARGIN)
    inner = rounded_box(BED, 12, inset=MARGIN + FRAME)
    # the shadow the bed throws on the paper (down and right)
    sh = rounded_box(BED, 30, inset=MARGIN)
    sh = np.roll(np.roll(sh, 10, 0), 6, 1)
    shadow = ndimage.gaussian_filter(np.clip(-sh / 2, 0, 1), 14) * 0.38
    # rails: top and bottom run across, sides run down; mitred at the corners
    lx = np.minimum(x - MARGIN, BED - MARGIN - x)
    ly = np.minimum(y - MARGIN, BED - MARGIN - y)
    across = wood(rng, BED, BED, True, "#8F6239")
    down = wood(np.random.default_rng(12), BED, BED, False, "#8A5E36")
    top_bottom = ly < lx
    rail = np.where(top_bottom[..., None], across, down)
    # bevel: light on the upper/left faces of the rail, dark on lower/right
    d_out = -outer
    d_in = inner
    t = np.clip(d_out / FRAME, 0, 1)
    bevel = np.zeros((BED, BED))
    up = (y < BED / 2)
    left = (x < BED / 2)
    face_light = np.where(top_bottom, np.where(up, 1.0, -0.8), np.where(left, 0.75, -0.6))
    edge_outer = np.clip(1 - d_out / 5, 0, 1)
    edge_inner = np.clip(1 - d_in / 5, 0, 1)
    bevel += edge_outer * 0.22 * face_light
    bevel -= edge_inner * 0.28 * face_light
    rail = rail * (1 + bevel[..., None])
    # a top highlight line along the outer edge
    rail = rail + (np.clip(1 - np.abs(d_out - 3) / 1.5, 0, 1) * 0.18)[..., None]
    # seams where the rails meet at the corners
    seam = np.clip(1.2 - np.abs(lx - ly), 0, 1) * (inner > 0) * (outer < 0)
    rail = rail * (1 - seam[..., None] * 0.45)
    # the soil inside, between the plots: dark, worked, a little damp
    soil_h = fbm(rng, BED, base=8, octaves=4, falloff=0.5)
    soil = hexc("#553B27") * (0.92 + 0.16 * soil_h)[..., None]
    # the rail throws a shadow on the soil near its upper and left sides
    inner_shadow = ndimage.gaussian_filter((inner > -2).astype(float), 10)
    soil = soil * (1 - 0.45 * inner_shadow[..., None])
    is_rail = (outer < 0) & (inner >= 0)
    is_soil = inner < 0
    img = np.where(is_rail[..., None], rail, img)
    img = np.where(is_soil[..., None], soil, img)
    body_alpha = np.clip(-outer + 0.5, 0, 1)
    alpha = np.maximum(body_alpha, shadow)
    img = np.where((body_alpha > 0)[..., None], img, 0.0)
    # antialias the rail/soil line
    blend = np.clip(inner + 0.5, 0, 1)[..., None]
    img = np.where((outer < 0)[..., None], rail * blend + soil * (1 - blend), img)
    # shadow colour under the bed: a warm dark
    img = np.where((body_alpha == 0)[..., None], hexc("#3A2A1A"), img)
    return img, alpha


# ------------------------------------------------------------------ small pieces

def contact_shadow():
    """The soft dark a pot leaves on the soil, a little down and right of it."""
    size = 128
    y, x = np.mgrid[0:size, 0:size] + 0.5
    d = np.sqrt(((x - 66) / 50) ** 2 + ((y - 70) / 46) ** 2)
    a = np.clip(1.0 - d, 0, 1) ** 1.4
    a = ndimage.gaussian_filter(a, 4) * 0.85
    return np.ones((size, size, 3)) * hexc("#1E1208"), a


def plot_shadow():
    """The soft shadow a raised plot throws on the soil between the plots."""
    size = 160
    pad = 16
    d = rounded_box(size, RADIUS * (size - 2 * pad) / PLOT, inset=pad)
    a = ndimage.gaussian_filter(np.clip(-d + 0.5, 0, 1), 5) * 0.55
    return np.ones((size, size, 3)) * hexc("#22160C"), a


def glow():
    """A round soft light, white at the middle. Tinted by the game."""
    size = 128
    y, x = np.mgrid[0:size, 0:size] + 0.5
    d = np.sqrt((x - 64) ** 2 + (y - 64) ** 2) / 64
    a = np.clip(1 - d, 0, 1) ** 2.2
    return np.ones((size, size, 3)), a


def pond_plot(seed):
    rng = np.random.default_rng(seed)
    dist = rounded_box(PLOT, RADIUS, inset=1.5)
    alpha = np.clip(-dist + 0.5, 0, 1)
    y, x = np.mgrid[0:PLOT, 0:PLOT] / PLOT
    deep, mid, shallow = hexc("#1E4D5C"), hexc("#2F6F7E"), hexc("#5D9FA6")
    depth = np.clip(-dist / 70, 0, 1)
    n = fbm(rng, PLOT, base=4, octaves=4)
    t = np.clip(depth * 0.8 + (n - 0.5) * 0.3, 0, 1)[..., None]
    img = shallow * (1 - t) + deep * t
    img = img * (1 - 0.0 * x[..., None])
    # sky reflected toward the upper left
    sky = np.clip(1 - np.sqrt((x - 0.25) ** 2 + (y - 0.22) ** 2) / 0.5, 0, 1) ** 2
    img = img + sky[..., None] * 0.18
    # ripples: short light arcs
    for cx, cy, r in [(0.28, 0.74, 0.12), (0.74, 0.26, 0.09), (0.76, 0.80, 0.06)]:
        dd = np.sqrt((x - cx) ** 2 + ((y - cy) * 1.7) ** 2)
        ring = np.clip(1 - np.abs(dd - r) * PLOT / 1.4, 0, 1) * np.clip((cy - y) * 30 + 0.3, 0, 1)
        img = img + ring[..., None] * 0.22
    # the bank: a soft darker edge, like wet soil at the water
    bank = np.clip(1 + dist / 12, 0, 1) ** 1.5
    img = img * (1 - bank[..., None] * 0.35) + hexc("#3B3526") * bank[..., None] * 0.2
    edge_sh = np.clip(1 + (dist + 6) / 14, 0, 1)
    img = img * (1 - 0.18 * edge_sh[..., None])
    return img, alpha


def main():
    for i in range(4):
        save("soil_%d" % i, *soil_plot(100 + i))
    for i in range(2):
        save("compost_%d" % i, *compost_plot(200 + i))
    save("shade", *shade_overlay(300))
    save("pond", *pond_plot(400))
    save("bed", *bed_texture())
    save("contact_shadow", *contact_shadow())
    save("glow", *glow())
    save("plot_shadow", *plot_shadow())
    for f in sorted(OUT.glob("*.png")):
        print(f.name, f.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()

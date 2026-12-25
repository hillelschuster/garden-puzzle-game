"""Renders store/icon-512.png and store/feature-graphic.png from the app's own drawings.

    pip install cairosvg pillow && python3 -B make_graphics.py
"""
import io, sys
from pathlib import Path
import cairosvg
from PIL import Image, ImageDraw, ImageFont
root = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(root / "art/source"))
import make_art
shapes = make_art.shapes()

def render(name, size):
    data = cairosvg.svg2png(bytestring=shapes[name].encode(), output_width=size, output_height=size)
    return Image.open(io.BytesIO(data)).convert("RGBA")

def piece(sheet, plant, player, x, y, d):
    sheet.alpha_composite(render("pot_%d" % player, d), (x, y))
    s = int(d * 0.82)
    sheet.alpha_composite(render("%s_%d" % (plant, player), s), (x + (d - s) // 2, y + (d - s) // 2))

sheet = Image.new("RGBA", (1024, 500), (242, 234, 215, 255))
cell, gap = 132, 10
bed = [["sunflower:0", "fern:0", "lettuce:1"], ["fern:1", "rose:1", "hive:1"], ["mint:0", "hive:0", "rose:0"]]
x0 = 1024 - 3 * cell - 2 * gap - 40
y0 = (500 - 3 * cell - 2 * gap) // 2
for r, row in enumerate(bed):
    for c, item in enumerate(row):
        x, y = x0 + c * (cell + gap), y0 + r * (cell + gap)
        sheet.alpha_composite(render("soil", cell), (x, y))
        if (r, c) in ((0, 1), (1, 0)):
            sheet.alpha_composite(render("shade", cell), (x, y))
        plant, player = item.split(":")
        piece(sheet, plant, int(player), x + 8, y + 8, cell - 16)
draw = ImageDraw.Draw(sheet)
bold = ImageFont.truetype(str(root / "art/fonts/EBGaramond.ttf"), 92)
bold.set_variation_by_axes([600])
text = ImageFont.truetype(str(root / "art/fonts/Inter-Regular.otf"), 32)
draw.text((52, 128), "Shared", font=bold, fill=(31, 48, 41))
draw.text((52, 214), "Garden", font=bold, fill=(31, 48, 41))
draw.text((56, 330), "One garden, two players.", font=text, fill=(101, 101, 85))
sheet.convert("RGB").save(root / "store/feature-graphic.png")
icon = cairosvg.svg2png(url=str(root / "icon.svg"), output_width=512, output_height=512)
Image.open(io.BytesIO(icon)).convert("RGBA").save(root / "store/icon-512.png")

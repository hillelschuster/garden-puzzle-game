"""Renders store/icon-512.png and store/feature-graphic.png from the app's own drawings.

    pip install cairosvg pillow numpy scipy && python3 -B make_graphics.py
"""
import io, sys
from pathlib import Path
import cairosvg
from PIL import Image, ImageDraw, ImageFont
root = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(root / "art/source"))

sheet = Image.new("RGBA", (1024, 500), (242, 234, 215, 255))
# the painted bed, as the game lays it out (art/source/preview_bed.py), on the right
import preview_bed
state = preview_bed.R.State.new(preview_bed.RECOMMENDED)
for code in preview_bed.SAMPLE[:22]:
    state.play(preview_bed.move_of(code))
bed = preview_bed.render(state, side=1380).resize((476, 476), Image.LANCZOS)
sheet.alpha_composite(bed, (1024 - 476 - 24, 12))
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

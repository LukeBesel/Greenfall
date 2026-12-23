#!/usr/bin/env python3
"""Draws art/signs/ghost_signs.png: four old wall adverts, one in each channel (white = lettering,
black = ground colour). art/shaders/mural.gdshader paints one of them on a wall and wears it down.
Run from the repo root: python3 tools/make_ghost_signs.py (needs Pillow)."""
from PIL import Image, ImageDraw, ImageFont

W, H, S = 1024, 768, 2
GOTHIC = "ui/fonts/barlow/Barlow-Bold.ttf"
NARROW = "ui/fonts/barlow/BarlowSemiCondensed-SemiBold.ttf"
SCRIPT = "addons/gut/fonts/LobsterTwo-Bold.ttf"

# Each sign: rows of (text, font, top, height, width) as parts of the board; "-" is a painted rule.
SIGNS = [
	[("Harrow & Daughters", SCRIPT, 0.10, 0.24, 0.86), ("-", "", 0.41, 0.012, 0.6), ("SEEDS", GOTHIC, 0.46, 0.27, 0.80), ("TOOLS · TWINE · GOOD ADVICE", NARROW, 0.80, 0.075, 0.80)],
	[("PELLMAN'S", GOTHIC, 0.10, 0.20, 0.84), ("Soap", SCRIPT, 0.32, 0.36, 0.54), ("-", "", 0.75, 0.012, 0.8), ("GETS IT OUT. MOST OF IT.", NARROW, 0.80, 0.075, 0.80)],
	[("MOTH BROTHERS", NARROW, 0.10, 0.11, 0.80), ("PAINT", GOTHIC, 0.26, 0.34, 0.86), ("-", "", 0.66, 0.012, 0.86), ("one coat, two at the outside", SCRIPT, 0.71, 0.17, 0.82)],
	[("Wendwater", SCRIPT, 0.09, 0.32, 0.86), ("COLD CIDER", GOTHIC, 0.47, 0.20, 0.86), ("-", "", 0.73, 0.012, 0.5), ("ROUND THE CORNER, DOWN THE STEPS", NARROW, 0.79, 0.07, 0.84)],
]


def row(img, text, font, top, tall, wide):
	x0, y0, w, h = W * S * (1 - wide) / 2, H * S * top, W * S * wide, H * S * tall
	if text == "-":
		ImageDraw.Draw(img).rectangle((x0, y0, x0 + w, y0 + h), fill=255)
		return
	f = ImageFont.truetype(font, 400)
	box = f.getbbox(text)
	part = Image.new("L", (box[2] - box[0], box[3] - box[1]), 0)
	ImageDraw.Draw(part).text((-box[0], -box[1]), text, font=f, fill=255)
	if part.width * h / part.height < w * 0.8:  # a sign painter widens letters only so far
		w2 = part.width * h / part.height * 1.25
		x0, w = x0 + (w - w2) / 2, w2
	img.paste(part.resize((int(w), int(h)), Image.LANCZOS), (int(x0), int(y0)))


def sign(rows):
	img = Image.new("L", (W * S, H * S), 0)
	d = ImageDraw.Draw(img)
	for inset, thick in ((26, 12), (50, 4)):
		d.rectangle((inset * S, inset * S, (W - inset) * S, (H - inset) * S), outline=255, width=thick * S)
	for r in rows:
		row(img, *r)
	return img.resize((W, H), Image.LANCZOS)


Image.merge("RGBA", [sign(s) for s in SIGNS]).save("art/signs/ghost_signs.png")

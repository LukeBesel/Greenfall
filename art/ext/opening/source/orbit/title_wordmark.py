"""Greenfall opening: the wordmark (original work; PIL only).

  python3 title_wordmark.py OUTDIR     -> greenfall_wordmark.png (cream #e9e2d4), greenfall_wordmark_dark.png (graphite #2b2d30)

Inter Display Medium, all caps, tracking 0.30 em, transparent, 2400 px wide. No glow, gradient, bevel or shadow.
Drawn at 4x and reduced, glyph by glyph with the font's own advances plus the tracking, so the spacing is exact.
The trailing tracking is cut off, so the picture's centre is the word's optical centre.
"""
import sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/opentype/inter/InterDisplay-Medium.otf"
TEXT = "GREENFALL"
TRACK = 0.30
WIDTH = 2400
PAD = 0.045          # of the width, each side
SS = 4


def render(width=WIDTH):
	size = 400
	f = ImageFont.truetype(FONT, size)
	adv = [f.getlength(c) for c in TEXT]
	l0 = f.getbbox(TEXT[0])[0]
	last = f.getbbox(TEXT[-1])
	total = sum(adv[:-1]) + TRACK * size * (len(TEXT) - 1) + last[2] - l0
	# scale the font so the ink is exactly width * (1 - 2 PAD) at SS
	size = size * (width * SS * (1 - 2 * PAD)) / total
	f = ImageFont.truetype(FONT, size)
	asc, desc = f.getmetrics()
	cap = f.getbbox("H")
	cap_h = cap[3] - cap[1]
	H = int(round((cap_h + 2 * PAD * width * SS)))
	im = Image.new("L", (width * SS, H), 0)
	d = ImageDraw.Draw(im)
	x = PAD * width * SS - f.getbbox(TEXT[0])[0]
	y = PAD * width * SS - cap[1]
	for c in TEXT:
		d.text((x, y), c, font=f, fill=255)
		x += f.getlength(c) + TRACK * size
	h = int(round(H / SS / 2)) * 2
	return np.asarray(im.resize((width, h), Image.LANCZOS))


def save(a, col, path):
	c = [int(col[i:i + 2], 16) for i in (1, 3, 5)]
	out = np.zeros(a.shape + (4,), np.uint8)
	out[..., 0], out[..., 1], out[..., 2], out[..., 3] = c[0], c[1], c[2], a
	Image.fromarray(out).save(path, optimize=True)


if __name__ == "__main__":
	out = sys.argv[1] if len(sys.argv) > 1 else "."
	a = render()
	save(a, "#e9e2d4", os.path.join(out, "greenfall_wordmark.png"))
	save(a, "#2b2d30", os.path.join(out, "greenfall_wordmark_dark.png"))
	print("wordmark", a.shape[::-1])

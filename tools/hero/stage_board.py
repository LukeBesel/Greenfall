#!/usr/bin/env python3
"""[a1] Board of a staged render of Lumi (tools/hero/stage_render.sh), with the concept on top.
Usage: tools/hero/stage_board.py OUT.jpg DIR [DIR2]     (two dirs: before above, after below, per row)
Rows: the concept turnaround; the studio turnaround; the six designs (front, play angle); the play
camera at noon / dusk / night (far and close crops of Lumi); portrait, title and one frame of each
film shot; with --locker the Locker choices (head pieces, held items, the rest)."""
import glob
import os
import sys
from PIL import Image, ImageDraw, ImageFont

args = [a for a in sys.argv[1:] if not a.startswith("--")]
out, dirs = args[0], args[1:]
W = 2000
try:
	font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 20)
except OSError:
	font = ImageFont.load_default()
rows = []


def fit(im, w):
	return im.resize((w, int(im.height * w / im.width)), Image.LANCZOS)


def row(label, im):
	cap = Image.new("RGB", (W, 30), (24, 24, 26))
	ImageDraw.Draw(cap).text((8, 4), label, fill=(235, 235, 235), font=font)
	rows.append(cap)
	rows.append(fit(im, W) if im.width != W else im)


def hcat(ims, h):
	ims = [i.resize((int(i.width * h / i.height), h), Image.LANCZOS) for i in ims]
	s = Image.new("RGB", (sum(i.width for i in ims), h), (24, 24, 26))
	x = 0
	for i in ims:
		s.paste(i, (x, 0))
		x += i.width
	return s


def turn(d):
	ims = [Image.open("%s/studio_turn_%d.png" % (d, i)).convert("RGB") for i in range(5)]
	w, h = ims[0].size
	cw = int(h * 0.62)
	return hcat([im.crop(((w - cw) // 2, int(h * 0.08), (w + cw) // 2, int(h * 0.82))) for im in ims], 420)


def play(d):
	ims = [Image.open("%s/play/p_%d.png" % (d, i)).convert("RGB") for i in range(6)]
	w, h = ims[0].size
	cells = []
	for i, im in enumerate(ims):
		cw, ch = (150, 150) if i < 3 else (260, 260)
		cx, cy = w // 2, int(h * (0.52 if i < 3 else 0.6))
		cells.append(im.crop((cx - cw // 2, cy - ch // 2, cx + cw // 2, cy + ch // 2)))
	return hcat(cells, 330)


def film(d):
	cells = [Image.open(d + "/studio_portrait.png").convert("RGB"), Image.open(d + "/title.png").convert("RGB")]
	for sh, k in (("tend", 6), ("seal", 1), ("voice", 6)):
		fs = sorted(glob.glob("%s/film_%s/*.jpg" % (d, sh)))
		if fs:
			cells.append(Image.open(fs[min(k, len(fs) - 1)]).convert("RGB"))
	return hcat(cells, 240)


def line(d, name, y0=0.2, y1=0.86):
	im = Image.open("%s/line_%s.png" % (d, name)).convert("RGB")
	return im.crop((0, int(im.height * y0), im.width, int(im.height * y1)))


tags = ["before", "after"] if len(dirs) == 2 else [""]
concept = Image.open("art/concept/aurora_turnaround.png").convert("RGB")
row("The concept (art/concept/aurora_turnaround.png)", concept.crop((0, 10, concept.width, 400)))
for name, fn in (("Studio turnaround (the sheet's five views and light)", turn),
		("The six designs, front", lambda d: line(d, "designs_f")), ("The six designs, from the play camera's side", lambda d: line(d, "designs_p")),
		("Play camera on the start pad: noon, dusk, night; then from 3.2 m", play),
		("Portrait view, title screen, film shots tend / seal / voice", film)):
	for d, t in zip(dirs, tags):
		try:
			row("%s%s" % (name, "  ·  " + t if t else ""), fn(d))
		except (OSError, IndexError) as e:
			print("skipped", name, d, e)
if "--locker" in sys.argv:
	for g, lab in (("head", "Locker: head pieces"), ("held", "Locker: held items"), ("more", "Locker: companions, shoulders, chest icons"), ("look", "Locker: patterns, wear, colours"), ("eyes", "Locker: eye shapes")):
		for d, t in zip(dirs, tags):
			if os.path.exists("%s/line_%s_f.png" % (d, g)):
				row("%s%s" % (lab, "  ·  " + t if t else ""), line(d, g + "_f"))
board = Image.new("RGB", (W, sum(r.height for r in rows)), (24, 24, 26))
y = 0
for r in rows:
	board.paste(r, (0, y))
	y += r.height
board.save(out, quality=86)
print(out, board.size)

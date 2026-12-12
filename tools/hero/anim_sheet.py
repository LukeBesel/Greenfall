#!/usr/bin/env python3
"""[a1] Contact sheet of a frame burst from res://tools/hero/anim.tscn.
Usage: tools/hero/anim_sheet.py PREFIX OUT.jpg [--every=2] [--cols=12] [--from=F --to=F] [--crop=x0,y0,x1,y1 as shares]
Each cell is labelled with its frame number (30 fps: frame / 30 = seconds)."""
import glob
import sys
from PIL import Image, ImageDraw

args = [a for a in sys.argv[1:] if not a.startswith("--")]
opt = dict(a[2:].split("=") for a in sys.argv[1:] if a.startswith("--"))
every, cols = int(opt.get("every", 2)), int(opt.get("cols", 12))
crop = [float(x) for x in opt.get("crop", "0.3,0.1,0.7,0.95").split(",")]
files = sorted(glob.glob(args[0] + "_[0-9][0-9][0-9].png"))[int(opt.get("from", 0)):int(opt.get("to", 9999))][::every]
ims = []
for f in files:
	im = Image.open(f).convert("RGB")
	w, h = im.size
	im = im.crop((int(w * crop[0]), int(h * crop[1]), int(w * crop[2]), int(h * crop[3])))
	ImageDraw.Draw(im).text((4, 2), f[-7:-4], fill=(255, 230, 120))
	ims.append(im)
cw, ch = ims[0].size
rows = (len(ims) + cols - 1) // cols
sheet = Image.new("RGB", (cw * cols, ch * rows), (20, 20, 22))
for i, im in enumerate(ims):
	sheet.paste(im, ((i % cols) * cw, (i // cols) * ch))
sheet.save(args[1], quality=88)
print(args[1], sheet.size, len(ims), "frames")

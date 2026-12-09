#!/usr/bin/env python3
"""[a1] The play camera frames of tools/hero/stage_render.sh (DIR/play/p_0..6.png) as one sheet:
top row the play camera at noon, dusk, night; bottom row the same from closer (3.2 m).
Usage: tools/hero/play_sheet.py DIR OUT.jpg [--crop]   (--crop: only Lumi, enlarged)"""
import sys
from PIL import Image
d, out = sys.argv[1], sys.argv[2]
ims = [Image.open("%s/play/p_%d.png" % (d, i)).convert("RGB") for i in range(6)]
w, h = ims[0].size
if "--crop" in sys.argv:
	cells = []
	for i, im in enumerate(ims):
		cw, ch = (120, 140) if i < 3 else (220, 250)
		cx, cy = w // 2, int(h * (0.52 if i < 3 else 0.6))
		cells.append(im.crop((cx - cw // 2, cy - ch // 2, cx + cw // 2, cy + ch // 2)).resize((330, 380) if i < 3 else (330, 375), Image.LANCZOS))
	sheet = Image.new("RGB", (330 * 6, 380))
	for i, c in enumerate(cells):
		sheet.paste(c, (i * 330, 0))
else:
	sheet = Image.new("RGB", (w * 3 * 2 // 3, h * 2 * 2 // 3))
	for i, im in enumerate(ims):
		sheet.paste(im.resize((w * 2 // 3, h * 2 // 3), Image.LANCZOS), ((i % 3) * w * 2 // 3, (i // 3) * h * 2 // 3))
sheet.save(out, quality=88)
print(out, sheet.size)

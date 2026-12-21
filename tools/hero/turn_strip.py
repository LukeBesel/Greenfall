#!/usr/bin/env python3
"""[a1] The five turnaround frames (PREFIX_0..4.png from hero_preview --view=turn) as one strip.
Usage: tools/hero/turn_strip.py PREFIX OUT.jpg"""
import sys
from PIL import Image
ims = [Image.open("%s_%d.png" % (sys.argv[1], i)).convert("RGB") for i in range(5)]
w, h = ims[0].size
cw = int(h * 0.62)
sheet = Image.new("RGB", (cw * 5, h))
for i, im in enumerate(ims):
	sheet.paste(im.crop(((w - cw) // 2, 0, (w + cw) // 2, h)), (i * cw, 0))
sheet.save(sys.argv[2], quality=88)

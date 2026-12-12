#!/usr/bin/env python3
"""Contact sheet of fauna lineup / tour frames: tools/fauna_sheet.py OUT.jpg COLS IMG... (labels = file names)."""
import os, sys
from PIL import Image, ImageDraw
out, cols, fs = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
w, h = 480, 360 if Image.open(fs[0]).size[1] * 4 == Image.open(fs[0]).size[0] * 3 else 270
rows = (len(fs) + cols - 1) // cols
S = Image.new('RGB', (cols * w, rows * h), (20, 20, 20))
for i, f in enumerate(fs):
    im = Image.open(f).convert('RGB').resize((w, h), Image.LANCZOS)
    ImageDraw.Draw(im).text((6, 4), os.path.splitext(os.path.basename(f))[0], fill=(255, 255, 0))
    S.paste(im, ((i % cols) * w, (i // cols) * h))
S.save(out, quality=88)

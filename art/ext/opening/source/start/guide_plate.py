"""Lay the re-rendered guide region over the dusk play frame: play_dusk.jpg + border render -> play_dusk_guide.jpg.
The border numbers must match the --border given to build_start_scene.py (x0,y0,x1,y1 from the bottom left)."""
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
V2 = os.path.abspath(os.path.join(HERE, "..", "..", "..", "start", "renders", "v2"))
BORDER = (0.40, 0.40, 0.64, 1.0)
src = sys.argv[1] if len(sys.argv) > 1 else "/tmp/gf2/start/guide_border.png"
base = Image.open(os.path.join(V2, "play_dusk.jpg")).convert("RGB")
top = Image.open(src).convert("RGB")
w, h = base.size
x0, x1 = int(BORDER[0] * w), int(BORDER[2] * w)
y0, y1 = int((1 - BORDER[3]) * h), int((1 - BORDER[1]) * h)
f = 40  # feather, px
mask = Image.new("L", (w, h), 0)
mask.paste(255, (x0 + f, y0 + (f if y0 > 0 else 0), x1 - f, y1 - f))
mask = mask.filter(ImageFilter.GaussianBlur(f / 2.5))
out = Image.composite(top, base, mask)
out.save(os.path.join(V2, "play_dusk_guide.jpg"), quality=93)
d = np.abs(np.asarray(out, np.int16) - np.asarray(base, np.int16)).mean()
print("wrote play_dusk_guide.jpg, mean abs change %.2f" % d)

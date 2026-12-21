"""Reference sheet of the ark model used in the key art: both flanks and the keel rack.

  python3 sheet_ark.py [OUT.jpg]
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import orbit_common as C
from PIL import Image

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(C.SCRATCH, "sheet_ark.jpg")
sc = C.reset(1280, 720, 96)
sc.render.film_transparent = False
sc.world.node_tree.nodes["Background"].inputs[0].default_value = C.lin("#1b1d20") + (1,)
C.ark(detail=1.0, tex_w=8192, pods_missing=(1,))
C.sun((0.5, -0.6, 0.6), 4.5, (1.0, 0.93, 0.84), 2.0)
C.area((0, 0, -60), (0, 0, 0), 90, 4.5e5, C.lin("#d8ad8c"))
C.sun((-0.5, 0.7, 0.3), 0.6, (0.7, 0.8, 1.0), 10)
views = [((44, -40, 15), (0, 0, -1), 50), ((-42, 38, 9), (0, 0, -1), 50), ((21, -5.5, -9.0), (2, 0.4, -7.6), 28), ((17, -14, 13), (4.5, 0, 5.5), 60)]
tiles = []
for i, (loc, look, lens) in enumerate(views):
	C.camera(loc, look, lens)
	p = os.path.join(C.SCRATCH, "sheet_ark_%d.png" % i)
	C.render(p)
	tiles.append(Image.open(p).convert("RGB"))
sheet = Image.new("RGB", (2560, 1440))
for i, t in enumerate(tiles):
	sheet.paste(t, ((i % 2) * 1280, (i // 2) * 720))
sheet.save(OUT, quality=90)

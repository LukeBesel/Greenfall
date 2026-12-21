"""Contact sheet of a shot's frames: python3 sheet.py SHOT f1,f2,... [--cols 3] -> /tmp/gf3/landing/out/SHOT/sheet.jpg (+ stats)."""
import os
import sys
from PIL import Image
import fx

shot = sys.argv[1]
fs = [int(v) for v in sys.argv[2].split(",")]
cols = int(sys.argv[sys.argv.index("--cols") + 1]) if "--cols" in sys.argv else 3
d = os.path.join(fx.ROOT, "out", shot)
rows = (len(fs) + cols - 1) // cols
tw = 1440 // cols
th = tw * 9 // 16
W = Image.new("RGB", (tw * cols, th * rows))
for i, k in enumerate(fs):
    im = Image.open(os.path.join(d, "f_%04d.png" % k))
    s = fx.stats(im)
    print("%s f%d mean %.0f crushed %.2f%% clipped %.2f%% R/B %.2f" % (shot, k, s["mean"], s["crushed"], s["clipped"], s["rb"]))
    W.paste(im.resize((tw, th), Image.LANCZOS), ((i % cols) * tw, (i // cols) * th))
W.save(os.path.join(d, "sheet.jpg"), quality=88)

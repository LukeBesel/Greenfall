"""Contact sheet of a shot's composed frames. python3 sheet3.py FRAMES_DIR OUT.jpg [n=8] [cols=2] [w=480]"""
import sys, os, glob
from PIL import Image
d, out = sys.argv[1], sys.argv[2]
n = int(sys.argv[3]) if len(sys.argv) > 3 else 8; cols = int(sys.argv[4]) if len(sys.argv) > 4 else 2; w = int(sys.argv[5]) if len(sys.argv) > 5 else 480
fs = sorted(glob.glob(os.path.join(d, "f*.png")))
pick = [fs[round(i * (len(fs) - 1) / (n - 1))] for i in range(n)]
h = w * 9 // 16
s = Image.new("RGB", (cols * w, ((n + cols - 1) // cols) * h))
for i, p in enumerate(pick):
	s.paste(Image.open(p).resize((w, h), Image.LANCZOS), ((i % cols) * w, (i // cols) * h))
s.save(out, quality=88)
print(" ".join(os.path.basename(p) for p in pick))

"""Contact sheet: python3 sheet.py OUT.jpg COLS IMG... (each tile 480 wide)."""
import sys
from PIL import Image
out, cols, files = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
ims = [Image.open(f).convert("RGB") for f in files]
tw = 480; th = int(tw * ims[0].height / ims[0].width)
rows = (len(ims) + cols - 1) // cols
sh = Image.new("RGB", (cols * tw + (cols + 1) * 4, rows * th + (rows + 1) * 4), (20, 20, 20))
for i, im in enumerate(ims):
	sh.paste(im.resize((tw, th), Image.LANCZOS), (4 + (i % cols) * (tw + 4), 4 + (i // cols) * (th + 4)))
sh.save(out, quality=88)

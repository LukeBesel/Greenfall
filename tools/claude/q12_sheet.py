#!/usr/bin/env python3
"""Q12 (issue #98): contact sheet of one planet's night-yard frames (tools/claude/q12_steps.gd).
Usage: tools/claude/q12_sheet.py SRC_DIR PLANET OUT.jpg [--jpg-dir=DIR]
Rows: bench, bin, pad. Columns: day, night without Glim, [night with the lamp raised,] Glim tier 0,
Glim top tier. With --jpg-dir every frame is also written there as PLANET_spot_variant.jpg."""
import os
import sys
from PIL import Image, ImageDraw

SPOTS = ["bench", "bin", "pad"]
VARIANTS = [("day", "day"), ("night_noglim", "night, no Glim"), ("night_lamp", "night, lamp 2.2"),
            ("night_glim0", "night, Glim tier 0"), ("night_glim3", "night, Glim top tier")]
TW, TH = 480, 270


def main():
    src, planet, out = sys.argv[1:4]
    jpg_dir = next((a.split("=", 1)[1] for a in sys.argv[4:] if a.startswith("--jpg-dir=")), "")
    cols = [v for v in VARIANTS if any(os.path.exists(f"{src}/{planet}_{s}_{v[0]}.png") for s in SPOTS)]
    sheet = Image.new("RGB", (TW * len(cols), (TH + 20) * len(SPOTS) + 24), (20, 20, 20))
    d = ImageDraw.Draw(sheet)
    d.text((6, 6), f"{planet}: start yard, play camera, 960x540 Low", fill=(230, 230, 230))
    for r, spot in enumerate(SPOTS):
        for c, (var, label) in enumerate(cols):
            p = f"{src}/{planet}_{spot}_{var}.png"
            if not os.path.exists(p):
                continue
            im = Image.open(p).convert("RGB")
            if jpg_dir:
                os.makedirs(jpg_dir, exist_ok=True)
                im.save(f"{jpg_dir}/{planet}_{spot}_{var}.jpg", quality=82)
            y = 24 + r * (TH + 20)
            sheet.paste(im.resize((TW, TH)), (c * TW, y + 20))
            d.text((c * TW + 6, y + 4), f"{spot} / {label}", fill=(230, 230, 230))
    sheet.save(out, quality=85)


if __name__ == "__main__":
    main()

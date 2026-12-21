#!/usr/bin/env python3
"""Contact sheets of the screens, one per resolution and interface scale.

  python3 tools/screens_sheet.py SHOTS_DIR OUT_DIR [--cols 4] [--w 640] [--prefix before_]

SHOTS_DIR is what `--ui-audit --ui-audit-shots=SHOTS_DIR` wrote in a rendered run:
SHOTS_DIR/<WxH>@<scale>/<screen>.png. Writes OUT_DIR/<prefix><WxH>_x<scale>[_NN].jpg, each tile
with the screen's name. Several SHOTS_DIRs (the game run and the title run) may be given,
separated by commas.
"""
import argparse
import glob
import os

from PIL import Image, ImageDraw


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("shots")
    ap.add_argument("out")
    ap.add_argument("--cols", type=int, default=4)
    ap.add_argument("--rows", type=int, default=6)
    ap.add_argument("--w", type=int, default=640)
    ap.add_argument("--prefix", default="")
    a = ap.parse_args()
    by_cfg: dict[str, list[str]] = {}
    for root in a.shots.split(","):
        for d in sorted(glob.glob(os.path.join(root, "*@*"))):
            by_cfg.setdefault(os.path.basename(d), []).extend(sorted(glob.glob(os.path.join(d, "*.png"))))
    os.makedirs(a.out, exist_ok=True)
    for cfg, files in by_cfg.items():
        size, scale = cfg.split("@")
        w, h = (int(v) for v in size.split("x"))
        th = a.w * h // w
        per = a.cols * a.rows
        for page in range(0, len(files), per):
            chunk = files[page : page + per]
            rows = (len(chunk) + a.cols - 1) // a.cols
            sheet = Image.new("RGB", (a.cols * a.w, rows * (th + 18)), (16, 17, 20))
            d = ImageDraw.Draw(sheet)
            for i, f in enumerate(chunk):
                x, y = (i % a.cols) * a.w, (i // a.cols) * (th + 18)
                sheet.paste(Image.open(f).convert("RGB").resize((a.w, th), Image.LANCZOS), (x, y + 18))
                d.text((x + 6, y + 3), os.path.basename(f)[:-4], fill=(230, 230, 225))
            n = "" if len(files) <= per else "_%02d" % (page // per + 1)
            out = os.path.join(a.out, "%s%s_x%s%s.jpg" % (a.prefix, size, scale.rstrip("0").rstrip("."), n))
            sheet.save(out, quality=82)
            print(out, len(chunk))


if __name__ == "__main__":
    main()

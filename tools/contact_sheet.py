#!/usr/bin/env python3
"""Tiles every PNG in a folder into one contact sheet, each with its file name under it.

    python3 tools/contact_sheet.py OUTDIR SHEET.jpg [--cols=4] [--width=480]

Made for tools/machine_shots.gd (--machine-shots=OUTDIR). Needs Pillow
(pip install --break-system-packages pillow).
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

FONTS = ["ui/fonts/barlow/Barlow-Medium.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"]


def font(size):
    here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    for f in FONTS:
        p = f if os.path.isabs(f) else os.path.join(here, f)
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()


def main(argv):
    args = [a for a in argv[1:] if not a.startswith("--")]
    opts = dict(a[2:].split("=", 1) for a in argv[1:] if a.startswith("--") and "=" in a)
    if len(args) != 2:
        print(__doc__)
        return 2
    src, out = args
    cols = int(opts.get("cols", 4))
    tw = int(opts.get("width", 480))
    names = sorted(f for f in os.listdir(src) if f.lower().endswith(".png"))
    if not names:
        print("no PNGs in %s" % src)
        return 1
    first = Image.open(os.path.join(src, names[0]))
    th = round(tw * first.height / first.width)
    label_h, pad = 26, 8
    rows = (len(names) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * (tw + pad) + pad, rows * (th + label_h + pad) + pad), (24, 26, 30))
    draw = ImageDraw.Draw(sheet)
    f = font(17)
    for i, n in enumerate(names):
        im = Image.open(os.path.join(src, n)).convert("RGB")
        im.thumbnail((tw, th), Image.LANCZOS)
        x = pad + (i % cols) * (tw + pad)
        y = pad + (i // cols) * (th + label_h + pad)
        sheet.paste(im, (x, y))
        draw.text((x + 2, y + th + 3), os.path.splitext(n)[0], fill=(235, 235, 225), font=f)
    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)
    sheet.save(out, quality=88)
    print("contact sheet: %d shots -> %s (%dx%d)" % (len(names), out, sheet.width, sheet.height))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))

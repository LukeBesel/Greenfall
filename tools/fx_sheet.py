#!/usr/bin/env python3
"""[fx] Contact sheets of a frame burst (tools/fx_burst.gd).
Usage: tools/fx_sheet.py DIR OUT_PREFIX [--cols 6] [--crop x0,y0,x1,y1 (fractions)] [--seq scoop,bale]
One sheet per sequence: OUT_PREFIX_<seq>.jpg, frames in order, numbered."""
import glob, os, sys
from collections import defaultdict
from PIL import Image, ImageDraw

def main():
    a = sys.argv[1:]
    d, out = a[0], a[1]
    cols = int(a[a.index("--cols") + 1]) if "--cols" in a else 6
    crop = [float(x) for x in a[a.index("--crop") + 1].split(",")] if "--crop" in a else None
    only = a[a.index("--seq") + 1].split(",") if "--seq" in a else None
    w = int(a[a.index("--w") + 1]) if "--w" in a else 320
    seqs = defaultdict(list)
    for f in sorted(glob.glob(os.path.join(d, "*_[0-9][0-9].png"))):
        seqs[os.path.basename(f).rsplit("_", 1)[0]].append(f)
    for name, files in seqs.items():
        if only and name not in only:
            continue
        ims = []
        for f in files:
            im = Image.open(f).convert("RGB")
            if crop:
                W, H = im.size
                im = im.crop((int(crop[0] * W), int(crop[1] * H), int(crop[2] * W), int(crop[3] * H)))
            im = im.resize((w, int(w * im.size[1] / im.size[0])), Image.LANCZOS)
            ImageDraw.Draw(im).text((4, 2), os.path.basename(f)[:-4].rsplit("_", 1)[1], fill=(255, 255, 255))
            ims.append(im)
        h = ims[0].size[1]
        rows = (len(ims) + cols - 1) // cols
        sheet = Image.new("RGB", (cols * w, rows * h), (16, 16, 16))
        for i, im in enumerate(ims):
            sheet.paste(im, ((i % cols) * w, (i // cols) * h))
        path = "%s_%s.jpg" % (out, name)
        sheet.save(path, quality=88)
        print(path, len(ims), "frames")

main()

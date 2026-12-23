#!/usr/bin/env python3
"""Cuts the trailer from the pictures tools/trailer/director.gd wrote.

  python3 tools/trailer/edit.py --takes DIR [DIR ...] --edit tools/trailer/edit.json --audio mix.wav \
      --out trailer.mp4 [--size 1920x1080] [--fps 60] [--takes-fps 60] [--range 20:28] [--sheet sheet.jpg]

A later DIR wins when two hold the same take. A take that is missing shows as a grey card with its name.
Needs Pillow, numpy and ffmpeg.
"""
import argparse
import json
import pathlib
import subprocess

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parents[2]
FONTS = ROOT / "ui/fonts/barlow"
CREAM = (238, 234, 220)


def font(name, px):
    return ImageFont.truetype(str(FONTS / f"Barlow-{name}.ttf"), round(px))


def lettering(text, style, w, h):
    """The text as a full-frame premultiplied layer with a soft shadow, cropped to its box: (rgb, alpha, x, y)."""
    from PIL import ImageFilter
    face, size, y = {"title": ("SemiBold", 0.075, 0.91), "place": ("SemiBold", 0.05, 0.86),
                     "slogan": ("Medium", 0.044, 0.80)}[style]
    f = font(face, h * size)
    mask = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(mask)
    if style == "place":
        d.text((w * 0.06, h * y), text, font=f, fill=255, anchor="ls")
    else:
        d.text((w / 2, h * y), text, font=f, fill=255, anchor="ms")
    box = mask.getbbox()
    pad = round(h * 0.05)
    box = (max(0, box[0] - pad), max(0, box[1] - pad), min(w, box[2] + pad), min(h, box[3] + pad))
    ink = mask.crop(box)
    shade = ink.filter(ImageFilter.GaussianBlur(h * 0.012)).point(lambda v: min(255, int(v * 1.25)))
    a = np.asarray(ink, np.float32) / 255
    s = np.asarray(shade, np.float32) / 255 * 0.62
    alpha = a + s * (1 - a)
    return np.array(CREAM, np.float32) * a[..., None], alpha[..., None], box[0], box[1]


def logo_layer(spec, w, h):
    im = Image.open(spec["file"]).convert("RGBA")
    im = im.crop(im.getbbox())
    lw = round(w * spec["width"])
    im = im.resize((lw, round(im.height * lw / im.width)), Image.LANCZOS)
    px = np.asarray(im, np.float32)
    a = px[..., 3:] / 255
    return px[..., :3] * a, a, (w - lw) // 2, round(h * spec["y"] - im.height / 2)


def lay(img, layer, k):
    rgb, a, x, y = layer
    part = img[y:y + a.shape[0], x:x + a.shape[1]]
    part[:] = np.clip(part * (1 - a * k) + rgb * k, 0, 255).astype(np.uint8)


def ramp(t, start, end, up, down):
    k = 1.0
    if up > 0:
        k = min(k, (t - start) / up)
    if down > 0:
        k = min(k, (end - t) / down)
    return max(0.0, min(1.0, k))


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--takes", nargs="+", required=True)
    p.add_argument("--edit", default=str(ROOT / "tools/trailer/edit.json"))
    p.add_argument("--audio")
    p.add_argument("--out", required=True)
    p.add_argument("--size", default="1280x720")
    p.add_argument("--fps", type=float, default=30)
    p.add_argument("--takes-fps", type=float, default=0)
    p.add_argument("--range")
    p.add_argument("--crf", default="17")
    p.add_argument("--sheet")
    o = p.parse_args()
    takes_fps = o.takes_fps or o.fps
    w, h = map(int, o.size.split("x"))
    cut = json.loads(pathlib.Path(o.edit).read_text())
    found = {}
    for d in o.takes:
        for t in pathlib.Path(d).iterdir():
            pics = sorted(t.glob("*.jpg")) if t.is_dir() else []
            if pics:
                found[t.name] = {int(x.stem): x for x in pics}
    missing = sorted({s["take"] for s in cut["shots"]} - set(found))
    print("missing takes:", ", ".join(missing) or "none")
    texts = [(t, lettering(t["text"], t["style"], w, h)) for t in cut.get("texts", [])]
    logo = cut.get("logo")
    mark = logo_layer(logo, w, h) if logo else None
    a, b = (map(float, o.range.split(":")) if o.range else (0.0, float(cut["seconds"])))
    cmd = ["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{w}x{h}", "-r", str(o.fps), "-i", "-"]
    if o.audio:
        cmd += ["-ss", str(a), "-t", str(b - a), "-i", o.audio, "-c:a", "aac", "-b:a", "256k", "-ar", "48000"]
    cmd += ["-vf", "scale=out_color_matrix=bt709:out_range=tv", "-c:v", "libx264", "-preset", "medium", "-crf", o.crf, "-pix_fmt", "yuv420p",
            "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-movflags", "+faststart", o.out]
    enc = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    last, base = None, None
    for n in range(round(a * o.fps), round(b * o.fps)):
        t = n / o.fps
        shot = next(s for s in cut["shots"] if s["at"] <= t + 1e-6 < s["until"])
        pics = found.get(shot["take"])
        if pics:
            i = int((shot.get("in", 0) + (t - shot["at"]) * shot.get("speed", 1)) * takes_fps + 0.5)
            want = pics.get(i) or pics[min(pics, key=lambda k: abs(k - i))]
        else:
            want = shot["take"]
        if want != last:
            if pics:
                im = Image.open(want).convert("RGB")
                if im.size != (w, h):
                    im = im.resize((w, h), Image.LANCZOS)
            else:
                im = Image.new("RGB", (w, h), (60, 64, 68))
                ImageDraw.Draw(im).text((w / 2, h / 2), want, font=font("Medium", h * 0.05), fill=CREAM, anchor="mm")
            last, base = want, np.asarray(im)
        k = ramp(t, shot["at"], shot["until"], shot.get("fade_in", 0), shot.get("fade_out", 0))
        dark = k * (1 - shot.get("dim", 0) * ramp(t, shot["at"], 1e9, 0.4, 0))
        img = (base * dark).astype(np.uint8) if dark < 1 else base.copy()
        for spec, layer in texts:
            if spec["from"] <= t < spec["to"]:
                lay(img, layer, k * ramp(t, spec["from"], spec["to"], 0.25, spec.get("out", 0.25 if spec["style"] == "title" else 0)))
        if mark and logo["from"] <= t < logo["to"]:
            lay(img, mark, k * ramp(t, logo["from"], logo["to"], 0.15, 0))
        enc.stdin.write(img.tobytes())
    enc.stdin.close()
    if enc.wait():
        raise SystemExit("ffmpeg failed")
    print("wrote", o.out)
    if o.sheet:
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", o.out, "-vf", "fps=1,scale=320:-1,tile=9x8", "-frames:v", "1", "-update", "1", o.sheet], check=True)


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Steam store pictures from a few master renders of the real game. Nothing is uploaded.

  python3 tools/trailer/store_art.py                                  the real masters
  python3 tools/trailer/store_art.py --config=X.json --in=DIR --out=DIR   anything else
  python3 tools/trailer/store_art.py --guides --out=DIR               framing guides for the renderer
  python3 tools/trailer/store_art.py --only=small                     sizes whose name holds "small"

Reads key_wide.png, key_hero.png and key_tall.png from --in and the crops from store_art.json next to
this file. Writes every size, store_board.jpg (all of them on one page) and readability_strip.png (the
small capsule at the two sizes Steam makes from it). Exit code 1 if a check fails.
What the masters must look like: docs/steam/KEY_ART_BRIEF.md. The logotype: logotype.py.

Config. All positions are fractions, 0,0 = top left.
  masters.<name>  file; face = Lumi's visor [x0,y0,x1,y1] in the master; body = all of Lumi and guide = guide size
                  (both only for --guides)
  sizes[]         name, size, master, focus [x,y] = centre of the crop, zoom (1 = largest crop that fits)
    logo          variant (wide|tight|stacked), width and/or height (of the picture, the tighter one
                  wins), at [x,y], anchor [ax,ay] (which point of the logo sits there), shadow 0..1
    shade[]       {"side": left|right|top|bottom, "reach": 0..1, "amount": 0..1} darkening from an edge,
                  {"behind": amount, "spread": 0..1} soft pool behind the logo only
    calm          blur behind the logo, in % of the height: quiets litter without a dark box
    dim, saturation   whole picture (page background)
Needs: Pillow, numpy, fonttools, resvg-py.
"""
import argparse
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

import logotype

HERE = Path(__file__).resolve().parent
OUT = Path("/mnt/project-files/trailer/store")
MASTERS = Path("/mnt/project-files/trailer/masters")
# Steamworks docs, read 23 Dec 2026. A config cannot change these.
REQUIRED = {
    "header_capsule": (920, 430), "small_capsule": (462, 174), "main_capsule": (1232, 706),
    "vertical_capsule": (748, 896), "page_background": (1438, 810), "library_capsule": (600, 900),
    "library_header": (920, 430), "library_hero": (3840, 1240),
}
NO_LOGO = ("library_hero", "page_background")
SAFE = (860, 380)            # library hero, centred
MIN_CONTRAST = 4.5           # logo against the brightest tenth of what is right around it


def luminance(a: np.ndarray) -> np.ndarray:
    c = a[..., :3].astype(np.float32) / 255.0
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return c @ np.array([0.2126, 0.7152, 0.0722], np.float32)


def crop_box(mw: int, mh: int, w: int, h: int, focus, zoom: float):
    a = w / h
    ch = min(mh, mw / a) / max(zoom, 1.0)
    cw = ch * a
    x = min(max(focus[0] * mw - cw / 2, 0), mw - cw)
    y = min(max(focus[1] * mh - ch / 2, 0), mh - ch)
    return x, y, x + cw, y + ch


def smooth(t: np.ndarray) -> np.ndarray:
    t = np.clip(t, 0, 1)
    return t * t * t * (t * (t * 6 - 15) + 10)


def dark_tint(img: Image.Image) -> np.ndarray:
    """A near-black in the picture's own hue, so shading looks like shade and not like a grey box."""
    m = np.asarray(img.resize((1, 1), Image.BOX), np.float32)[0, 0]
    return m / max(1.0, float(m.max())) * 26.0


def apply_shade(img: Image.Image, shades: list, box) -> Image.Image:
    if not shades:
        return img
    a = np.asarray(img, np.float32)
    h, w = a.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    keep = np.ones((h, w), np.float32)
    for s in shades:
        if "side" in s:
            t = {"left": xx / w, "right": 1 - xx / w, "top": yy / h, "bottom": 1 - yy / h}[s["side"]]
            keep *= 1 - s["amount"] * smooth(1 - t / s["reach"])
        elif box:
            x0, y0, x1, y1 = box
            sp = s.get("spread", 0.5) * (y1 - y0)
            m = Image.new("L", (w, h))
            ImageDraw.Draw(m).rounded_rectangle((x0 - sp * .3, y0 - sp * .3, x1 + sp * .3, y1 + sp * .3), sp * .5, fill=255)
            keep *= 1 - s["behind"] * np.asarray(m.filter(ImageFilter.GaussianBlur(sp * .5)), np.float32) / 255
    k = keep[..., None]
    out = a * k + dark_tint(img) * (1 - k)
    out += np.random.default_rng(7).uniform(-0.5, 0.5, (h, w, 1))   # no banding in the dark ramps
    return Image.fromarray(np.clip(out + 0.5, 0, 255).astype(np.uint8))


def calm(img: Image.Image, pct: float, box) -> Image.Image:
    h = img.height
    m = Image.new("L", img.size)
    g = (box[3] - box[1]) * 0.18
    ImageDraw.Draw(m).rounded_rectangle((box[0] - g, box[1] - g, box[2] + g, box[3] + g), g, fill=255)
    m = m.filter(ImageFilter.GaussianBlur(g * 1.1))
    return Image.composite(img.filter(ImageFilter.GaussianBlur(h * pct / 100)), img, m)


def compose(spec: dict, master: Image.Image, info: dict, notes: list) -> Image.Image:
    w, h = spec["size"]
    name = spec["name"]
    box = crop_box(*master.size, w, h, spec.get("focus", [.5, .5]), spec.get("zoom", 1.0))
    if box[2] - box[0] < w - 1:
        notes.append(("warn", f"master is enlarged {w / (box[2] - box[0]):.2f}x"))
    img = master.resize((w, h), Image.LANCZOS, box=box)

    def to_px(r):
        mw, mh = master.size
        return [(r[0] * mw - box[0]) * w / (box[2] - box[0]), (r[1] * mh - box[1]) * h / (box[3] - box[1]),
                (r[2] * mw - box[0]) * w / (box[2] - box[0]), (r[3] * mh - box[1]) * h / (box[3] - box[1])]

    if spec.get("saturation", 1) != 1:
        img = ImageEnhance.Color(img).enhance(spec["saturation"])
    lg, lbox, logo = spec.get("logo"), None, None
    if lg:
        logo = logotype.render(lg["variant"], lg.get("width", 0) * w, lg.get("height", 0) * h)
        ax, ay = lg.get("anchor", [0, 0])
        x, y = round(lg["at"][0] * w - ax * logo.width), round(lg["at"][1] * h - ay * logo.height)
        lbox = (x, y, x + logo.width, y + logo.height)
        if x < 0 or y < 0 or lbox[2] > w or lbox[3] > h:
            notes.append(("FAIL", "logo runs off the picture"))
    if lbox and spec.get("calm"):
        img = calm(img, spec["calm"], lbox)
    img = apply_shade(img, spec.get("shade", []), lbox)
    if spec.get("dim"):
        a = np.asarray(img, np.float32)
        img = Image.fromarray((a * (1 - spec["dim"]) + dark_tint(img) * spec["dim"]).astype(np.uint8))

    if lbox:
        unit = logotype.cap_px(lg["variant"], logo.width)
        pad = int(unit * 0.6) + 4
        sh = logotype.shadow(logo, pad, unit, lg.get("shadow", 1.0))
        img = img.convert("RGBA")
        layer = Image.new("RGBA", img.size)
        layer.paste(sh, (lbox[0] - pad, lbox[1] - pad))
        img = Image.alpha_composite(img, layer)
        under = np.asarray(img.convert("RGB"))
        layer = Image.new("RGBA", img.size)
        layer.paste(logo, lbox[:2])
        # contrast: the ring just outside the letters
        a = layer.getchannel("A")
        k = max(3, int(unit * .06) * 2 + 1)
        ring = (np.asarray(a.filter(ImageFilter.MaxFilter(k))) > 128) & (np.asarray(a) < 20)
        bg = float(np.percentile(luminance(under)[ring], 90))
        cream = float(luminance(np.array([[[255, 243, 220]]], np.uint8))[0, 0])
        ratio = (cream + .05) / (bg + .05)
        notes.append(("ok" if ratio >= MIN_CONTRAST else "FAIL", f"logo contrast {ratio:.1f}:1"))
        img = Image.alpha_composite(img, layer).convert("RGB")

    if info.get("face"):
        f = to_px(info["face"])
        inside = f[0] >= 0 and f[1] >= 0 and f[2] <= w and f[3] <= h
        if not inside and name != "page_background":
            notes.append(("FAIL", "Lumi's face is cut"))
        if lbox and not (f[2] < lbox[0] or f[0] > lbox[2] or f[3] < lbox[1] or f[1] > lbox[3]):
            notes.append(("FAIL", "logo over Lumi's face"))
        if name == "library_hero":
            sx, sy = (w - SAFE[0]) / 2, (h - SAFE[1]) / 2
            ok = f[0] >= sx and f[2] <= w - sx and f[1] >= sy and f[3] <= h - sy
            notes.append(("ok" if ok else "FAIL", f"face {'inside' if ok else 'outside'} the 860x380 safe area"))
        notes.append(("ok", f"face {f[2] - f[0]:.0f} px wide"))
    return img


def library_logos(out: Path) -> dict:
    """Transparent logos with their own soft shadow: stacked in a 1280x720 frame, one line at 1280 wide."""
    made = {}
    for fname, variant, frame in (("library_logo_1280x720", "stacked", (1280, 720)),
                                  ("library_logo_wide_1280", "wide", (1280, 0))):
        m = 26 if frame[1] else 22
        logo = logotype.render(variant, frame[0] - 2 * m, (frame[1] - 2 * m) if frame[1] else 0)
        size = (frame[0], frame[1] or logo.height + 2 * m)
        unit = logotype.cap_px(variant, logo.width)
        im = Image.new("RGBA", size, (12, 13, 15, 0))
        pos = ((size[0] - logo.width) // 2, (size[1] - logo.height) // 2)
        sh = logotype.shadow(logo, m, unit * .55, .8)
        # fade the shadow out before the frame edge so no straight cut shows
        fade = np.minimum.outer(np.clip(np.minimum(np.arange(sh.height), np.arange(sh.height)[::-1]) / (m * .8), 0, 1),
                                np.clip(np.minimum(np.arange(sh.width), np.arange(sh.width)[::-1]) / (m * .8), 0, 1))
        sh.putalpha(Image.fromarray((np.asarray(sh.getchannel("A")) * fade).astype(np.uint8)))
        im.paste(sh, (pos[0] - m, pos[1] - m))
        im.alpha_composite(logo, pos)
        im.save(out / f"{fname}.png", optimize=True)
        made[fname] = im
    return made


def icons(cfg: dict, load, out: Path) -> None:
    """Community page: app icon 184x184 JPG; shortcut icon 256 or 512 square, PNG or ICO."""
    ic = cfg.get("icon")
    if not ic:
        return
    m = load(ic["master"])
    s = ic["size"] * m.width
    cx, cy = ic["focus"][0] * m.width, ic["focus"][1] * m.height
    box = (cx - s / 2, cy - s / 2, cx + s / 2, cy + s / 2)
    if box[0] < 0 or box[1] < 0 or box[2] > m.width or box[3] > m.height:
        raise SystemExit("icon crop runs off the master")
    m.resize((184, 184), Image.LANCZOS, box=box).save(out / "app_icon_184x184.jpg", quality=95, subsampling=0)
    n = 512 if s >= 512 else 256   # never enlarge
    m.resize((n, n), Image.LANCZOS, box=box).save(out / f"shortcut_icon_{n}x{n}.png")


def guides(cfg: dict, src: Path, out: Path) -> None:
    """One framing guide per master: where Lumi's visor goes, every crop, and the area each logo covers.
    Drawn over the master itself when it exists, so a new render can be checked against the plan."""
    colours = ["#ffb342", "#7cd4ff", "#ff8f7a", "#c9a4ff", "#9edba8", "#e8e2d0"]
    for name, m in cfg["masters"].items():
        W, H = m["guide"]
        p = src / m["file"]
        im = Image.open(p).convert("RGB").resize((W, H), Image.LANCZOS) if p.exists() else Image.new("RGB", (W, H), "#4b4a46")
        im = Image.blend(im, Image.new("RGB", (W, H), "#20201f"), .45)
        d = ImageDraw.Draw(im, "RGBA")
        f = label_font(26, "SemiBold")
        seen: dict = {}
        for i, sp in enumerate(s for s in cfg["sizes"] if s["master"] == name):
            b = crop_box(W, H, *sp["size"], sp.get("focus", [.5, .5]), sp.get("zoom", 1.0))
            key = tuple(round(v) for v in b)
            c = colours[i % len(colours)]
            n = seen[key] = seen.get(key, -1) + 1
            if n == 0:
                d.rectangle(b, outline=c, width=4)
            d.text((b[0] + 12, b[3] - 40 - 32 * (i if name == "tall" else n)), sp["name"].replace("_", " "), font=f, fill=c)
            lg = sp.get("logo")
            if lg and n == 0:
                k, (w, h) = (b[2] - b[0]) / sp["size"][0], sp["size"]
                l = logotype.render(lg["variant"], lg.get("width", 0) * w, lg.get("height", 0) * h)
                x = b[0] + k * (lg["at"][0] * w - lg["anchor"][0] * l.width)
                y = b[1] + k * (lg["at"][1] * h - lg["anchor"][1] * l.height)
                d.rectangle((x, y, x + k * l.width, y + k * l.height), fill=c + "38", outline=c)
        if name == "hero":
            x, y = (W - SAFE[0] * W / 3840) / 2, (H - SAFE[1] * H / 1240) / 2
            d.rectangle((x, y, W - x, H - y), outline="#ffffff", width=3)
            d.text((x + 10, y + 6), "860x380 safe area", font=f, fill="#ffffff")
        for part, c in (("body", "#ffffff"), ("face", "#38e0ff")):
            if m.get(part):
                q = [m[part][0] * W, m[part][1] * H, m[part][2] * W, m[part][3] * H]
                d.rounded_rectangle(q, 16, outline=c, width=5)
                d.text((q[0] + 8, q[1] + 6), "visor" if part == "face" else "all of Lumi", font=f, fill=c)
        im.save(out / f"guide_{name}.png")
        print("wrote", out / f"guide_{name}.png")


def label_font(px: int, weight: str = "Medium"):
    return ImageFont.truetype(str(logotype.FONTS / f"Barlow-{weight}.ttf"), px)


def board(cfg: dict, pics: dict, logos: dict, notes: dict, out: Path) -> None:
    W, M, G = 2400, 48, 32
    bg = Image.new("RGB", (W, 4000), "#171a1f")
    d = ImageDraw.Draw(bg)
    d.text((M, 34), cfg.get("title", "Greenfall store pictures, draft"), font=label_font(40, "SemiBold"), fill="#f4ead6")
    y = 116

    def row(names: list, y: int, limit: int = 1000) -> int:
        """Pictures side by side at one height, filling the width."""
        items = [(n, pics[n]) for n in names if n in pics]
        if not items:
            return y
        hh = (W - 2 * M - G * (len(items) - 1)) / sum(p.width / p.height for _, p in items)
        hh = min(hh, limit)
        x = M
        for n, p in items:
            ww = round(hh * p.width / p.height)
            bg.paste(p.resize((ww, round(hh)), Image.LANCZOS), (round(x), y))
            bad = any(k == "FAIL" for k, _ in notes.get(n, []))
            d.text((x, y + hh + 8), (n[0].upper() + n[1:]).replace("_", " "), font=label_font(24, "SemiBold"), fill="#f4ead6")
            d.text((x, y + hh + 38), f"{p.width} x {p.height}" + ("   check failed" if bad else ""),
                   font=label_font(20), fill="#ff9a7a" if bad else "#a7a196")
            x += ww + G
        return round(y + hh + 88)

    y = row(["main_capsule", "header_capsule"], y)
    y = row(["vertical_capsule", "library_capsule", "page_background"], y)
    y = row(["library_hero"], y)
    # The hero as the Steam library shows it: Steam lays the transparent logo over it.
    if "library_hero" in pics and logos:
        hero = pics["library_hero"].resize((1920, 620), Image.LANCZOS).convert("RGBA")
        l = logos["library_logo_1280x720"].resize((560, 315), Image.LANCZOS)
        hero.alpha_composite(l, (70, 620 - 315 - 50))
        pics = {**pics, "hero_with_logo_as_Steam_places_it": hero.convert("RGB")}
        chk = Image.new("RGB", (1280, 720), "#3b4048")
        chk.paste(logos["library_logo_1280x720"], (0, 0), logos["library_logo_1280x720"])
        pics["library_logo_(transparent)"] = chk
        y = row(["hero_with_logo_as_Steam_places_it", "library_logo_(transparent)"], y)
    y = row(["small_capsule", "library_header"], y)
    bg.crop((0, 0, W, y + 10)).save(out / "store_board.jpg", quality=92, subsampling=0)


def strip(small: Image.Image, out: Path) -> None:
    """The small capsule at the sizes Steam makes from it, real size and enlarged 3x (hard pixels)."""
    shots = [(w, h, k) for w, h in ((120, 45), (184, 69)) for k in (1, 3)]
    im = Image.new("RGB", (28 + sum(w * k + 20 for w, _, k in shots), 270), "#1b2838")
    d, x = ImageDraw.Draw(im), 24
    for w, h, k in shots:
        s = small.resize((w, h), Image.LANCZOS)
        im.paste(s.resize((w * k, h * k), Image.NEAREST), (x, 24))
        d.text((x, 24 + h * k + 8), f"{w}x{h}" + (", 3x" if k == 3 else ""), font=label_font(17), fill="#c7d5e0")
        x += w * k + 20
    im.save(out / "readability_strip.png")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--config", type=Path, default=HERE / "store_art.json")
    ap.add_argument("--in", dest="src", type=Path, default=MASTERS)
    ap.add_argument("--out", type=Path, default=OUT)
    ap.add_argument("--only", default="")
    ap.add_argument("--guides", action="store_true", help="only write the framing guides (guide_*.png)")
    o = ap.parse_args()
    cfg = json.loads(o.config.read_text())
    o.out.mkdir(parents=True, exist_ok=True)
    if o.guides:
        guides(cfg, o.src, o.out)
        return 0
    cache: dict = {}

    def load(name: str) -> Image.Image:
        if name not in cache:
            p = o.src / cfg["masters"][name]["file"]
            if not p.exists():
                raise SystemExit(f"missing master {p}")
            cache[name] = Image.open(p).convert("RGB")
        return cache[name]

    pics, notes = {}, {}
    for spec in cfg["sizes"]:
        n = spec["name"]
        if o.only and o.only not in n:
            continue
        nt = notes[n] = []
        if tuple(spec["size"]) != REQUIRED.get(n):
            nt.append(("FAIL", f"Steam wants {REQUIRED.get(n)}"))
        if n in NO_LOGO and spec.get("logo"):
            raise SystemExit(f"{n} must not carry a logo or text")
        im = compose(spec, load(spec["master"]), cfg["masters"][spec["master"]], nt)
        p = o.out / f"{n}_{im.width}x{im.height}.png"
        im.save(p, optimize=True)
        back = Image.open(p)
        if back.size != REQUIRED.get(n) or back.mode != "RGB":
            nt.append(("FAIL", f"file is {back.size} {back.mode}"))
        pics[n] = im
    if not o.only:
        for n in REQUIRED:
            if n not in pics:
                notes[n] = [("FAIL", "not in the config")]
        logos = library_logos(o.out)
        for n, im in logos.items():
            a = im.getchannel("A")
            edge = max(a.crop(b).getextrema()[1] for b in ((0, 0, im.width, 1), (0, im.height - 1, im.width, im.height),
                                                          (0, 0, 1, im.height), (im.width - 1, 0, im.width, im.height)))
            ok = im.mode == "RGBA" and im.width == 1280 and edge == 0
            notes[n] = [("ok" if ok else "FAIL", f"{im.width}x{im.height} {im.mode}, clear edges")]
        icons(cfg, load, o.out)
        board(cfg, pics, logos, notes, o.out)
    if "small_capsule" in pics:
        strip(pics["small_capsule"], o.out)
    bad = False
    for n, nt in notes.items():
        bad |= any(k == "FAIL" for k, _ in nt)
        print(f"{n:24}", "; ".join(("" if k == "ok" else k + ": ") + t for k, t in nt))
    print("FAILED" if bad else "all checks passed", "->", o.out)
    return int(bad)


if __name__ == "__main__":
    sys.exit(main())

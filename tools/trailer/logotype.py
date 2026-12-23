#!/usr/bin/env python3
"""The GREENFALL logotype for store art: the title screen's font (Barlow, ui/fonts/barlow), drawn as
vector outlines, with one accent: the sprout of the brand mark (website/assets/brand/mark.svg)
growing on the foot of the last L.

Three variants, all as SVG first and then PNG:
  wide     one line, tracked like the title screen        (header, main capsule)
  tight    one line, heavier and closer                   (when one line must be tiny)
  stacked  GREEN / FALL, both lines the same width        (portrait sizes, small capsule, library logo)

  python3 tools/trailer/logotype.py --out=DIR      writes the three SVGs and a proof sheet
Needs: Pillow, fonttools, resvg-py (pip install fonttools resvg-py). No Godot, no GPU.
"""
import argparse
import io
from pathlib import Path

import resvg_py
from fontTools.misc.transform import Transform
from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.recordingPen import RecordingPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
FONTS = ROOT / "ui/fonts/barlow"
CREAM = "#fff3dc"   # StoreArt.LOGO_COLOR
GREEN = "#8fdc7c"   # the sprout; brand green, lifted so it still reads green at 120 px wide
CAP = 700.0         # Barlow cap height, units per 1000 em

# Optical spacing for the pairs that need it, in font units.
KERN = {("F", "A"): -46, ("A", "L"): 6, ("L", "L"): 0, ("G", "R"): 4, ("R", "E"): 2}

# name: lines of (text, weight, tracking, embolden, scale), gap between lines
VARIANTS = {
    "wide":    {"lines": [("GREENFALL", "Bold", 78, 5, 1.0)], "gap": 0},
    "tight":   {"lines": [("GREENFALL", "Bold", 26, 14, 1.0)], "gap": 0},
    "stacked": {"lines": [("GREEN", "Bold", 26, 14, 1.0), ("FALL", "SemiBold", 34, 12, 0.0)], "gap": 124},
}

_fonts: dict = {}


def _font(weight: str) -> TTFont:
    if weight not in _fonts:
        _fonts[weight] = TTFont(FONTS / f"Barlow-{weight}.ttf")
    return _fonts[weight]


def _layout(text: str, weight: str, tracking: float):
    """[(glyph name, x)] with the first letter's ink at x = 0, and the ink width."""
    f = _font(weight)
    gs, cmap = f.getGlyphSet(), f.getBestCmap()
    x, out, right = 0.0, [], 0.0
    for i, ch in enumerate(text):
        g = cmap[ord(ch)]
        b = BoundsPen(gs)
        gs[g].draw(b)
        if i == 0:
            x = -b.bounds[0]
        out.append((g, x))
        right = x + b.bounds[2]
        x += gs[g].width + tracking + (KERN.get((ch, text[i + 1]), 0) if i + 1 < len(text) else 0)
    return out, right


def _l_points(gs, g):
    pen = RecordingPen()
    gs[g].draw(pen)
    return [p for _, pts in pen.value for p in pts]


def f_top(gs, g) -> float:
    """Top of the foot of an L: the highest ink near its right end."""
    pts = _l_points(gs, g)
    r = max(p[0] for p in pts)
    return max(p[1] for p in pts if p[0] > r - 30)


def f_stem(gs, g) -> float:
    """Right edge of the stem of an L."""
    return max(p[0] for p in _l_points(gs, g) if p[1] > CAP * 0.8)


def _sprout(cx: float, base: float, s: float) -> str:
    """The brand mark's sprout (100-unit box, stem 50,80 to 50,50), standing at (cx, base)."""
    return (f'<g transform="translate({cx:.2f} {base:.2f}) scale({s:.4f}) translate(-50 -80)" fill="{GREEN}">'
            '<path d="M47 80 H53 L52.6 49.8 L50 49.8 L49.4 55 L47 55.6 Z"/>'
            '<path d="M50 56 C50 40 38 32 24 33 C24 48 34 57 50 56 Z"/>'
            '<path d="M50 50 C50 33 62 24 77 25 C77 41 66 51 50 50 Z"/></g>')


def svg(variant: str, sprout: bool = True) -> tuple[str, float, float]:
    """(svg text, width, height) in font units, cropped to the ink."""
    v = VARIANTS[variant]
    body, y, full = [], 0.0, 0.0
    extra_r = 0.0
    for n, (text, weight, tracking, bold, scale) in enumerate(v["lines"]):
        glyphs, w = _layout(text, weight, tracking)
        w += 2 * bold
        if n == 0:
            full = w * (scale or 1.0)
        if not scale:
            scale = full / w   # this line is set to the width of the first
        cap = (CAP + 2 * bold) * scale
        base = y + cap - bold * scale
        gs = _font(weight).getGlyphSet()
        for g, x in glyphs:
            pen = SVGPathPen(gs, lambda q: f"{q:.2f}".rstrip("0").rstrip("."))
            gs[g].draw(TransformPen(pen, Transform(scale, 0, 0, -scale, (x + bold) * scale, base)))
            body.append(f'<path d="{pen.getCommands()}" stroke-width="{2 * bold * scale:.2f}"/>')
        if sprout and n == len(v["lines"]) - 1:
            g, x = glyphs[-1]
            # Stand it on the foot of the last L, centred in the open space right of the stem.
            foot_top, stem_r = f_top(gs, g) + bold, f_stem(gs, g)
            b = BoundsPen(gs)
            gs[g].draw(b)
            cx = (x + bold + (stem_r + b.bounds[2]) / 2 + 30) * scale
            s = 5.35 * scale
            body.append(_sprout(cx, base - foot_top * scale, s))
            extra_r = max(0.0, cx + 27 * s - full)
        y += cap + v["gap"]
    h = y - v["gap"]
    ov = 14.0   # G overshoots the cap height
    w = full + extra_r
    text = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 {-ov:g} {w:.2f} {h + 2 * ov:.2f}" '
            f'width="{w:.2f}" height="{h + 2 * ov:.2f}"><title>Greenfall</title>'
            f'<g fill="{CREAM}" stroke="{CREAM}" stroke-linejoin="miter" stroke-miterlimit="8">')
    text += "".join(p for p in body if p.startswith("<path")) + "</g>"
    text += "".join(p for p in body if p.startswith("<g")) + "</svg>"
    return text, w, h + 2 * ov


def render(variant: str, width: float = 0, height: float = 0, sprout: bool = True) -> Image.Image:
    """RGBA logotype at an exact ink width (or height), drawn from the outlines at that size."""
    text, w, h = svg(variant, sprout)
    if width and height:
        width = min(width, height * w / h)
    elif height:
        width = height * w / h
    width = round(width)
    png = bytes(resvg_py.svg_to_bytes(svg_string=text, width=width))
    return Image.open(io.BytesIO(png)).convert("RGBA")


def shadow(logo: Image.Image, pad: int, unit: float, strength: float = 1.0) -> Image.Image:
    """Two plain shadows, a tight one that holds the edge and a wide soft one. `unit` = cap height."""
    a = Image.new("L", (logo.width + 2 * pad, logo.height + 2 * pad))
    a.paste(logo.getchannel("A"), (pad, pad))
    out = Image.new("L", a.size)
    for blur, dy, op, grow in ((0.022, 0.018, 0.62, 0.02), (0.16, 0.05, 0.55, 0.05)):
        k = max(3, int(unit * grow) * 2 + 1)
        m = a.filter(ImageFilter.MaxFilter(k)) if k < 40 else a
        m = m.filter(ImageFilter.GaussianBlur(max(0.6, unit * blur)))
        m = m.transform(m.size, Image.AFFINE, (1, 0, 0, 0, 1, -round(unit * dy)))
        m = m.point(lambda p, op=op: int(min(255, p * op * strength)))
        # screen the two masks together
        out = Image.composite(Image.new("L", a.size, 255), out, m)
    img = Image.new("RGBA", a.size, (12, 13, 15, 0))
    img.putalpha(out)
    return img


def cap_px(variant: str, width: int) -> float:
    """Cap height in pixels of the first line at this ink width."""
    return CAP * width / svg(variant)[1]


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", type=Path, required=True)
    out = ap.parse_args().out
    out.mkdir(parents=True, exist_ok=True)
    sheet = Image.new("RGB", (1500, 1180), "#2a2723")
    y = 40
    for v in VARIANTS:
        (out / f"logotype_{v}.svg").write_text(svg(v)[0])
        im = render(v, 1100 if v != "stacked" else 860)
        sheet.paste(im, (40, y), im)
        yy = y
        for w in (300, 160, 100):
            s = render(v, w)
            sheet.paste(s, (1170, yy), s)
            yy += s.height + 16
        y += max(im.height, yy - y) + 50
    sheet.save(out / "logotype_proof.png")
    print("wrote", out)


if __name__ == "__main__":
    main()

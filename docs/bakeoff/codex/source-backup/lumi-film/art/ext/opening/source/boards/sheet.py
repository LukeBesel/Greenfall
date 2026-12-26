"""Storyboard sheet, colour script, value check for the Greenfall opening boards.
Usage: python3 sheet.py   (reads the panels in art/ext/opening/boards/, writes storyboard_sheet.jpg, colorscript.jpg, value_check.jpg)"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../../.."))
OUT = REPO + "/art/ext/opening/boards"
INTER = "/usr/share/fonts/opentype/inter/"
PAPER, INK, SOFT = (238, 233, 224), (43, 45, 48), (112, 108, 102)

# (id, name, start s, end s, [(file, sub-label)], caption)
SHOTS = [
    ("S1", "BLACK", 0, 4, [("s01_black", "")], "Black. One note. The stars come up to 30%."),
    ("S2", "LIMB", 4, 12, [("s02_limb", "")], "Verdance at sunrise, the ark small on the limb. Title in the empty upper half."),
    ("S3", "KEEL", 12, 18, [("s03_keel_a", "A  13.5 s  clamp lets go"), ("s03_keel_b", "B  tilt follows, then lets it go")], "Under the keel. The pod drops away in silence."),
    ("S4", "DESCENT", 18, 25, [("s04_descent_a", "A  into the cloud deck"), ("s04_descent_b", "B  21.5 s  the cloud parts")], "Heat bloom on the shield: the film's only saturated colour. The coast shows."),
    ("S5", "HARBOUR", 25, 31, [("s05_harbour", "")], "Wide aerial of the harbour town at low sun. Retro burn at 29.0 s."),
    ("S6", "TOUCHDOWN", 31, 34, [("s06_touchdown", "")], "The pod settles on its legs. Low dust. One gull lifts."),
    ("S7", "EYES", 34, 39, [("s07_eyes_a", "A  dark cabin"), ("s07_eyes_b", "B  35.2 s  eyes on")], "Two cyan eyes open: the first cyan in the film."),
    ("S8", "FIRST LOOK", 39, 47, [("s08_first_look_a", "A  over the shoulder"), ("s08_first_look_b", "B  43.5 s  top of the crane")], "Lumi rolls out. Slow crane up: wet quay, heaps, ocean left, town in haze."),
    ("S9", "FIRST STEPS", 47, 53, [("s09_first_steps_a", "A  glides to the can"), ("s09_first_steps_b", "B  49.0 s  beam, clean patch")], "The can lifts. Under it, clean wet asphalt: the game's reward in one image."),
    ("S10", "HAND-OFF", 53, 57, [("s10_handoff_a", "A  bars opening"), ("s10_handoff_b", "B  the play camera")], "The camera becomes the play camera. The one amber guide marks the workbench."),
]


def font(name, size):
    return ImageFont.truetype(INTER + name, size)


def tc(s):
    return f"{int(s) // 60}:{int(s) % 60:02d}"


def sheet():
    panels = [(sid, nm, a, b, f, lab, cap) for (sid, nm, a, b, fs, cap) in SHOTS for (f, lab) in fs]
    cols, pw, ph = 4, 560, 315
    gx, gy, mx, top, caph = 28, 30, 56, 150, 86
    rows = (len(panels) + cols - 1) // cols
    Wd = mx * 2 + cols * pw + (cols - 1) * gx
    Ht = top + rows * (ph + caph + gy) + 40
    im = Image.new("RGB", (Wd, Ht), PAPER)
    d = ImageDraw.Draw(im)
    d.text((mx, 44), "Greenfall  /  opening  “Landfall”", font=font("Inter-SemiBold.otf", 34), fill=INK)
    d.text((mx, 92), "Storyboard, blocking renders. 57 s, 10 shots, 2.39:1 bars until the hand-off. Times are film time.",
           font=font("Inter-Regular.otf", 19), fill=SOFT)
    d.line((mx, 132, Wd - mx, 132), fill=(200, 194, 184), width=1)
    fb, fr, fs_ = font("Inter-SemiBold.otf", 19), font("Inter-Regular.otf", 16), font("Inter-Medium.otf", 15)
    for i, (sid, nm, a, b, f, lab, cap) in enumerate(panels):
        x = mx + (i % cols) * (pw + gx); y = top + (i // cols) * (ph + caph + gy)
        p = Image.open(f"{OUT}/{f}.jpg").convert("RGB").resize((pw, ph), Image.LANCZOS)
        im.paste(p, (x, y))
        head = f"{sid}  {nm}"
        d.text((x, y + ph + 9), head, font=fb, fill=INK)
        t = f"{tc(a)}–{tc(b)}  ({b - a:.0f} s)"
        d.text((x + pw - d.textlength(t, font=fs_), y + ph + 12), t, font=fs_, fill=SOFT)
        line = cap if not lab else lab
        # wrap to the panel width, two lines at most
        words, lines, cur = line.split(), [], ""
        for w in words:
            if d.textlength((cur + " " + w).strip(), font=fr) <= pw:
                cur = (cur + " " + w).strip()
            else:
                lines.append(cur); cur = w
        lines.append(cur)
        for k, ln in enumerate(lines[:2]):
            d.text((x, y + ph + 36 + k * 21), ln, font=fr, fill=INK if not lab else SOFT)
    im.save(f"{OUT}/storyboard_sheet.jpg", quality=88, subsampling=0)
    print("sheet", im.size)


FOCUS = {"s01_black": 0.5, "s02_limb": 0.43, "s03_keel_a": 0.48, "s03_keel_b": 0.48, "s04_descent_a": 0.6, "s04_descent_b": 0.6,
         "s05_harbour": 0.58, "s06_touchdown": 0.52, "s07_eyes_a": 0.5, "s07_eyes_b": 0.5, "s08_first_look_a": 0.4,
         "s08_first_look_b": 0.5, "s09_first_steps_a": 0.32, "s09_first_steps_b": 0.47, "s10_handoff_a": 0.5, "s10_handoff_b": 0.5}


def strip_of(name, w, h):
    """A shot's strip: the panel's picture area (bars removed) at strip height, cropped round its focal point and
    simplified (median + light blur) so it reads as colour and value masses, not as a frame."""
    p = Image.open(f"{OUT}/{name}.jpg").convert("RGB")
    g = np.asarray(p).astype(np.float32).max(axis=2)
    rows = np.where(g.mean(axis=1) > 9)[0]
    if len(rows) > 20 and name != "s01_black":
        p = p.crop((0, int(rows.min()), p.width, int(rows.max()) + 1))
    sw = int(round(p.width * h / p.height))
    p = p.resize((sw, h), Image.LANCZOS)
    x0 = int(round(min(max(FOCUS.get(name, 0.5) * sw - w / 2, 0), sw - w)))
    p = p.crop((x0, 0, x0 + w, h))
    return p.filter(ImageFilter.MedianFilter(9)).filter(ImageFilter.GaussianBlur(2.2))


def colorscript():
    Wd, Ht, total = 3000, 420, 57.0
    lab_h = 54
    im = Image.new("RGB", (Wd, Ht), PAPER)
    d = ImageDraw.Draw(im)
    fb, fs_ = font("Inter-SemiBold.otf", 17), font("Inter-Regular.otf", 15)
    x = 0.0
    sh = Ht - lab_h
    for (sid, nm, a, b, fs, cap) in SHOTS:
        w = (b - a) / total * Wd
        x0, x1 = int(round(x)), int(round(x + w))
        ww = x1 - x0
        if len(fs) == 1:
            s = strip_of(fs[0][0], ww, sh)
        else:      # A on the left, B on the right (B is the frame the shot lands on, so it gets more room), soft join
            wa = int(ww * (0.3 if sid == "S10" else 0.42))
            s0 = np.asarray(strip_of(fs[0][0], ww, sh)).astype(np.float32)
            s1 = np.asarray(strip_of(fs[-1][0], ww, sh)).astype(np.float32)
            sa = np.asarray(strip_of(fs[0][0], wa + 30, sh)).astype(np.float32)
            sb = np.asarray(strip_of(fs[-1][0], ww - wa + 30, sh)).astype(np.float32)
            canvas = np.zeros((sh, ww, 3), np.float32)
            canvas[:, :wa + 30] = sa
            t = np.clip((np.arange(ww) - (wa - 15)) / 30.0, 0, 1)[None, :, None]
            right = np.zeros_like(canvas); right[:, wa - 30:] = sb[:, :ww - wa + 30]
            s = Image.fromarray((canvas * (1 - t) + right * t + 0.5).astype(np.uint8))
        im.paste(s, (x0, 0))
        if x0 > 0:
            d.line((x0, 0, x0, sh), fill=PAPER, width=3)
        d.text((x0 + 10, sh + 8), f"{sid}  {nm}", font=fb, fill=INK)
        d.text((x0 + 10, sh + 30), f"{tc(a)}\u2013{tc(b)}", font=fs_, fill=SOFT)
        x += w
    im.save(f"{OUT}/colorscript.jpg", quality=90, subsampling=0)
    im.convert("L").convert("RGB").save(f"{OUT}/value_check.jpg", quality=90)
    print("colorscript", im.size)


if __name__ == "__main__":
    import sys
    which = sys.argv[1:] or ["sheet", "color"]
    if "sheet" in which: sheet()
    if "color" in which: colorscript()

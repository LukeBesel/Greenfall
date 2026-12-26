"""Animatic for the Greenfall opening "Landfall": the board panels timed to the shot list (57 s, 24 fps, 960x540, no audio).
Usage: python3 animatic.py   -> boards/animatic.mp4 and boards/animatic.gif
Reads the un-letterboxed panels shots.py leaves in the scratch dir (falls back to the boards themselves), adds a slow
push per shot, dissolves A to B at the storyboard's cue times, the title placeholder, WREN's two lines and the 2.39:1 bars."""
import os, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../../../.."))
OUT = REPO + "/art/ext/opening/boards"
SCR = "/tmp/gf/boards"
INTER = "/usr/share/fonts/opentype/inter/"
W, H, FPS, DUR = 960, 540, 24, 57.0
BAR = round((H - W / 2.39) / 2)


def panel(name):
    for p in (f"{SCR}/{name}_nobars.jpg", f"{OUT}/{name}.jpg"):
        if os.path.exists(p):
            return Image.open(p).convert("RGB")
    raise FileNotFoundError(name)


P = {}
def get(name, zoom=1.0):
    """Panel as float array, scaled about the centre by `zoom` (quantised so the cache stays small)."""
    z = round(zoom * 400) / 400
    k = (name, z)
    if k not in P:
        if len(P) > 40:
            P.clear()
        im = panel(name)
        if z != 1.0:
            w, h = W / z, H / z
            im = im.resize((W, H), Image.BICUBIC, box=((W - w) / 2, (H - h) / 2, (W + w) / 2, (H + h) / 2))
        P[k] = np.asarray(im).astype(np.float32)
    return P[k]


def ease(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def ramp(t, a, b):
    return ease((t - a) / (b - a))


def text_layer(lines):
    """lines: [(text, font, y_centre, tracking_px)] -> alpha map (float 0..1)."""
    im = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(im)
    for txt, f, yc, tr in lines:
        if tr:
            wd = sum(d.textlength(c, font=f) for c in txt) + tr * (len(txt) - 1)
            x = (W - wd) / 2
            for c in txt:
                d.text((x, yc), c, font=f, fill=255, anchor="lm"); x += d.textlength(c, font=f) + tr
        else:
            d.text((W / 2, yc), txt, font=f, fill=255, anchor="mm")
    return np.asarray(im).astype(np.float32)[..., None] / 255.0


TITLE = text_layer([("GREENFALL", ImageFont.truetype(INTER + "Inter-Light.otf", 44), 168, 22)])
SUB1 = text_layer([("I can't keep you safe here. I have to let you go.", ImageFont.truetype(INTER + "Inter-Regular.otf", 20), H - BAR - 26, 0)])
SUB2 = text_layer([("Lumi... it's WREN. Can you hear me? I can hardly reach you down there.", ImageFont.truetype(INTER + "Inter-Regular.otf", 20), H - BAR - 26, 0)])
CREAM = np.array([233, 226, 212], np.float32)
LABELS = [(0, "S1  BLACK"), (4, "S2  LIMB"), (12, "S3  KEEL"), (18, "S4  DESCENT"), (25, "S5  HARBOUR"), (31, "S6  TOUCHDOWN"),
          (34, "S7  EYES"), (39, "S8  FIRST LOOK"), (47, "S9  FIRST STEPS"), (53, "S10  HAND-OFF")]
_lab = {}
def label(t):
    name = [n for (a, n) in LABELS if t >= a][-1]
    key = (name, int(t))
    if key not in _lab:
        _lab.clear()
        im = Image.new("L", (W, H), 0)
        d = ImageDraw.Draw(im)
        f = ImageFont.truetype(INTER + "Inter-Medium.otf", 15)
        d.text((24, BAR / 2), name, font=f, fill=255, anchor="lm")
        d.text((W - 24, BAR / 2), f"0:{int(t):02d}", font=f, fill=255, anchor="rm")
        _lab[key] = np.asarray(im).astype(np.float32)[..., None] / 255.0
    return _lab[key]


def ab(t, a, b, t0, t1, z0=1.0, z1=1.03, s=None, e=None):
    """Dissolve panel a -> b between t0 and t1, with one slow push across the shot (s..e)."""
    z = z0 + (z1 - z0) * ((t - s) / (e - s))
    k = ramp(t, t0, t1)
    if k <= 0: return get(a, z)
    if k >= 1: return get(b, z)
    return get(a, z) * (1 - k) + get(b, z) * k


def frame(t):
    bars = 1.0
    over = []
    if t < 4:                                   # S1: black, stars up to 30% from 2.5 s (the panel is already at 30%)
        img = get("s01_black") * ramp(t, 2.5, 4.0)
    elif t < 12:                                # S2: 3% push, ease-out; title 6.0-7.5 in, 10.5-11.5 out
        u = (t - 4) / 8
        img = get("s02_limb", 1.0 + 0.03 * (1 - (1 - u) ** 2))
        a = ramp(t, 6.0, 7.5) * (1 - ramp(t, 10.5, 11.5))
        over.append((TITLE, a * 0.92))
    elif t < 18:                                # S3: clamp lets go at 13.5; the tilt follows for 2 s
        img = ab(t, "s03_keel_a", "s03_keel_b", 14.0, 15.1, 1.0, 1.02, 12, 18)
        over.append((SUB1, ramp(t, 12.6, 12.9) * (1 - ramp(t, 15.6, 15.9)) * 0.9))
    elif t < 25:                                # S4: cloud parts at 21.5; dip to warm off-white over the last 0.4 s
        img = ab(t, "s04_descent_a", "s04_descent_b", 20.9, 21.9, 1.0, 1.03, 18, 25)
        k = ramp(t, 24.6, 25.0)
        img = img * (1 - k) + np.array([250, 235, 209], np.float32) * k
    elif t < 31:                                # S5: slow descending push
        img = get("s05_harbour", 1.0 + 0.05 * (t - 25) / 6)
        k = 1 - ramp(t, 25.0, 25.35)
        img = img * (1 - k) + np.array([250, 235, 209], np.float32) * k
    elif t < 34:                                # S6: static
        img = get("s06_touchdown")
    elif t < 39:                                # S7: eyes on at 35.2 (0.6 s), one soft blink at 36.8; 5 cm push
        z = 1.0 + 0.015 * (t - 34) / 5
        k = ramp(t, 35.2, 35.8)
        if 36.8 <= t < 37.1:
            k *= 1 - np.sin((t - 36.8) / 0.3 * np.pi) * 0.92
        img = get("s07_eyes_a", z) * (1 - k) + get("s07_eyes_b", z) * k
    elif t < 47:                                # S8: hatch opens 39.2 (daylight floods in), crane tops out at 43.5
        warm = np.array([250, 235, 209], np.float32)
        if t < 39.2:
            img = get("s07_eyes_b", 1.015)
        elif t < 39.6:
            k = ramp(t, 39.2, 39.6); img = get("s07_eyes_b", 1.015) * (1 - k) + warm * k
        else:
            img = ab(t, "s08_first_look_a", "s08_first_look_b", 41.6, 42.8, 1.0, 1.02, 39, 47)
            k = 1 - ramp(t, 39.6, 40.3); img = img * (1 - k) + warm * k
        over.append((SUB2, ramp(t, 40.4, 40.7) * (1 - ramp(t, 44.6, 44.9)) * 0.9))
    elif t < 53:                                # S9: beam at 49.0; settles on the patch for the last 2 s
        img = ab(t, "s09_first_steps_a", "s09_first_steps_b", 48.7, 49.5, 1.0, 1.04, 47, 53)
    else:                                       # S10: 2.2 s glide into the play camera; bars open over 1.1 s
        img = ab(t, "s10_handoff_a", "s10_handoff_b", 54.0, 55.0, 1.0, 1.0, 53, 57)
        bars = 1 - ramp(t, 54.1, 55.2)
    img = np.clip(img, 0, 255).copy()
    b = int(round(BAR * bars))
    if b > 0:
        img[:b] = 6; img[H - b:] = 6
    for layer, a in over:
        if a > 0.003:
            img = img * (1 - layer * a) + CREAM * (layer * a)
    if bars > 0.5:
        L = label(t) * 0.42
        img = img * (1 - L) + np.array([150, 146, 140], np.float32) * L
    return np.clip(img + 0.5, 0, 255).astype(np.uint8)


def main():
    n = int(DUR * FPS)
    mp4 = f"{OUT}/animatic.mp4"
    ff = subprocess.Popen(["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS),
                           "-i", "-", "-an", "-c:v", "libx264", "-preset", "slow", "-crf", "23", "-pix_fmt", "yuv420p", "-threads", "1",
                           "-movflags", "+faststart", mp4], stdin=subprocess.PIPE)
    for i in range(n):
        ff.stdin.write(frame(i / FPS).tobytes())
    ff.stdin.close(); ff.wait()
    gif = f"{OUT}/animatic.gif"
    pal = f"{SCR}/animatic_pal.png"
    vf = "fps=8,scale=480:-1:flags=lanczos"
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", mp4, "-vf", vf + ",palettegen=max_colors=96:stats_mode=diff", pal], check=True)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", mp4, "-i", pal, "-lavfi", vf + "[x];[x][1:v]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle", gif], check=True)
    for p in (mp4, gif):
        print(p, f"{os.path.getsize(p) / 1e6:.2f} MB")


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[1] == "still":      # python3 animatic.py still 43.0 out.jpg
        Image.fromarray(frame(float(sys.argv[2]))).save(sys.argv[3], quality=90)
    else:
        main()

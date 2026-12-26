"""Greenfall opening: the title card and its 5 s fade (original work; PIL + ffmpeg).

  python3 title_card.py KEY_LIMB.jpg WORDMARK.png OUTDIR [FRAMES_DIR]

title_card.jpg: the wordmark over the limb key art, centred, 38 % of the screen width, in the empty upper half.
title_card_sequence.mp4/.gif: 5 s at 24 fps (1280x720): the picture alone, the wordmark eases in over 1.5 s from 0.5 s,
holds, eases out over 1.0 s from 3.75 s. The wordmark does not move or glow; the picture pushes in 1.5 % (the shot's
slow push). Storyboard S2.
"""
import sys, os, subprocess, tempfile
import numpy as np
from PIL import Image

key, wm_path, out = sys.argv[1], sys.argv[2], sys.argv[3]
frames = sys.argv[4] if len(sys.argv) > 4 else tempfile.mkdtemp()
os.makedirs(frames, exist_ok=True)
WIDTH_FRAC = 0.38
Y_FRAC = 0.30                      # centre of the wordmark's caps, from the top


def card(bg, wm, alpha=1.0):
	w, h = bg.size
	ww = int(round(w * WIDTH_FRAC / (1 - 2 * 0.045)))      # the PNG has 4.5 % padding each side; 38 % is the ink
	m = wm.resize((ww, int(round(wm.size[1] * ww / wm.size[0]))), Image.LANCZOS)
	if alpha < 1.0:
		a = np.asarray(m).copy(); a[..., 3] = (a[..., 3] * alpha).astype(np.uint8); m = Image.fromarray(a)
	o = bg.convert("RGBA")
	o.alpha_composite(m, ((w - ww) // 2, int(round(h * Y_FRAC - m.size[1] / 2))))
	return o.convert("RGB")


def ease(t):
	t = min(max(t, 0.0), 1.0)
	return t * t * (3 - 2 * t)


bg = Image.open(key).convert("RGB")
wm = Image.open(wm_path).convert("RGBA")
card(bg, wm).save(os.path.join(out, "title_card.jpg"), quality=92, subsampling=0)
FPS, DUR, W, H = 24, 5.0, 1280, 720
n = int(FPS * DUR)
for i in range(n):
	t = i / FPS
	z = 1.0 + 0.015 * (1 - (1 - t / DUR) ** 2)             # ease-out push
	cw, ch = bg.size[0] / z, bg.size[1] / z
	box = ((bg.size[0] - cw) / 2, (bg.size[1] - ch) * 0.62, (bg.size[0] + cw) / 2, (bg.size[1] - ch) * 0.62 + ch)
	f = bg.resize((W, H), Image.LANCZOS, box=box)
	a = ease((t - 0.5) / 1.5) * (1 - ease((t - 3.75) / 1.0))
	if a > 0:
		f = card(f, wm, a)
	f.save(os.path.join(frames, "f_%04d.png" % i))
mp4 = os.path.join(out, "title_card_sequence.mp4")
subprocess.check_call(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", os.path.join(frames, "f_%04d.png"),
	"-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "23", "-preset", "slow", "-movflags", "+faststart", mp4])
gif = os.path.join(out, "title_card_sequence.gif")
subprocess.check_call(["ffmpeg", "-y", "-loglevel", "error", "-i", mp4, "-vf",
	"fps=12,scale=480:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=96:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4", gif])
print("title card done", os.path.getsize(mp4), os.path.getsize(gif))

"""Greenfall opening / orbit: previz clips for S2 LIMB, S3 KEEL, S4 DESCENT (original work).

  python3 orbit_previz.py SHOT OUTDIR SCRATCH [--tex DIR] [--spp N]      SHOT = s2_limb | s3_keel | s4_descent

Renders a few pictures a second with orbit_scene.py (640x360, few samples, denoised; S2 4/s, S3 6/s, S4 5/s: one
CPU thread is all there was), puts the stars behind them with orbit_post.py, and lets ffmpeg fill in the frames between
(S2: cross-blend, the motion is under a pixel a frame; S3/S4: motion-compensated). Writes OUTDIR/SHOT.mp4 (H.264,
24 fps) and SHOT.gif (480 wide, 12 fps). Set FPS_RENDER to 24 for a true frame-by-frame render on a faster machine.
Frames already in SCRATCH are kept, so a stopped run can be continued.
"""
import sys, os, subprocess
from PIL import Image
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
shot, out, scratch = sys.argv[1], sys.argv[2], sys.argv[3]
tex = sys.argv[sys.argv.index("--tex") + 1] if "--tex" in sys.argv else os.path.join(HERE, "../../textures")
SHOTS = {"s2_limb": ("limb", 8.0, 8, ["--glow", "1.5"], 4, "blend"), "s3_keel": ("keel", 6.0, 8, ["--stars", "0.3"], 6, "mci"),
	"s4_descent": ("descent", 7.0, 6, ["--stars", "0.15", "--glowcol", "1.0,0.46,0.14", "--glow", "3.2", "--hot", "0.86"], 5, "mci")}
name, dur, spp, post, FPS, MI = SHOTS[shot]
FPS = int(os.environ.get("FPS_RENDER", FPS))
if "--spp" in sys.argv:
	spp = int(sys.argv[sys.argv.index("--spp") + 1])
n = int(dur * FPS) + 1
d = os.path.join(scratch, shot)
os.makedirs(d, exist_ok=True)


def ease(t):
	t = min(max(t, 0.0), 1.0)
	return t * t * (3 - 2 * t)


wm = None
for i in range(n):
	t = i / (n - 1)
	sec = i / FPS
	raw = os.path.join(d, "r_%04d.png" % i); fin = os.path.join(d, "f_%04d.png" % i)
	if os.path.exists(fin):
		continue
	subprocess.run([sys.executable, os.path.join(HERE, "orbit_scene.py"), name, raw, "--w", "640", "--spp", str(spp), "--t", "%.4f" % t, "--tex", tex, "--seg", "192"],
		check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
	extra = list(post)
	if shot == "s2_limb":
		extra += ["--plate", os.path.join(d, "plate.npy"), "--fade", "%.3f" % ease(sec / 1.0)]     # up from black; the camera does not turn, so one star plate
	if shot == "s4_descent" and sec > dur - 0.4:
		extra += ["--white", "%.3f" % ease((sec - (dur - 0.4)) / 0.4)]
	subprocess.run([sys.executable, os.path.join(HERE, "orbit_post.py"), raw, fin] + extra, check=True, stdout=subprocess.DEVNULL)
	if shot == "s2_limb":                              # the title: in from 2.0 s over 1.5 s, out from 6.5 s over 1.0 s (film 6.0 / 10.5 s)
		a = ease((sec - 2.0) / 1.5) * (1 - ease((sec - 6.5) / 1.0))
		if a > 0:
			if wm is None:
				wm = Image.open(os.path.join(HERE, "../../title/greenfall_wordmark.png")).convert("RGBA")
				ww = int(round(640 * 0.38 / 0.91)); wm = wm.resize((ww, int(round(wm.size[1] * ww / wm.size[0]))), Image.LANCZOS)
			m = np.asarray(wm).copy(); m[..., 3] = (m[..., 3] * a).astype(np.uint8)
			im = Image.open(fin).convert("RGBA"); im.alpha_composite(Image.fromarray(m), ((640 - wm.size[0]) // 2, int(360 * 0.30 - wm.size[1] / 2)))
			im.convert("RGB").save(fin)
	os.remove(raw)
	print(shot, i + 1, "/", n, flush=True)
mp4 = os.path.join(out, shot + ".mp4")
vf = "minterpolate=fps=24:mi_mode=blend" if MI == "blend" else "minterpolate=fps=24:mi_mode=mci:mc_mode=aobmc:me_mode=bidir:vsbmc=1"
if FPS >= 24:
	vf = "null"
vf = "tpad=stop_mode=clone:stop_duration=2," + vf     # hold the last picture: minterpolate ends a few frames short; -t cuts to length
subprocess.check_call(["ffmpeg", "-y", "-loglevel", "error", "-framerate", str(FPS), "-i", os.path.join(d, "f_%04d.png"), "-vf", vf, "-t", str(dur),
	"-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "23", "-preset", "slow", "-movflags", "+faststart", mp4])
gif = os.path.join(out, shot + ".gif")
for colors in (128, 80, 56, 40):                      # the GIF must stay under 4 MB
	subprocess.check_call(["ffmpeg", "-y", "-loglevel", "error", "-i", mp4, "-vf",
		"fps=12,scale=480:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=%d:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4" % colors, gif])
	if os.path.getsize(gif) <= 4_000_000:
		break
print("done", mp4, os.path.getsize(mp4), gif, os.path.getsize(gif))

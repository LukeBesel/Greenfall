"""Greenfall opening / orbit: put the star field behind a transparent render from orbit_scene.py and save it.

  python3 orbit_post.py IN.png OUT.jpg [--stars 1.0] [--plate PLATE.npy] [--fade F]

The stars are drawn from the same catalogue and milky-band function as the skybox (orbit_stars.py), but at the
picture's own resolution, so they stay points. IN.json (written by orbit_scene.py) carries the camera.
"""
import sys, os, json
import numpy as np
from PIL import Image
import orbit_stars as S


def arg(name, default, cast=float):
	return cast(sys.argv[sys.argv.index(name) + 1]) if name in sys.argv else default


def star_plate(meta, gain=1.0):
	w, h = meta["w"], meta["h"]
	Rm = np.array(meta["cam_rot"], np.float64)          # columns: right, up, back (world)
	f = 0.5 * h / np.tan(np.radians(meta["fov_v"]) / 2)
	# milky band at 1/4 resolution
	q = 4
	xs = (np.arange(0, w, q) + q / 2 - w / 2) / f; ys = (h / 2 - (np.arange(0, h, q) + q / 2)) / f
	d = xs[None, :, None] * Rm[:, 0] + ys[:, None, None] * Rm[:, 1] - Rm[:, 2]
	d /= np.linalg.norm(d, axis=-1, keepdims=True)
	mk = S.milky(d.astype(np.float32))
	mk = np.stack([np.asarray(Image.fromarray(mk[..., c], 'F').resize((w, h), Image.BICUBIC)) for c in range(3)], -1)
	img = mk * 0.10                                       # the band stays a hint behind the planet
	dirs, flux, rgb = S.catalog()
	c = dirs.astype(np.float64) @ Rm                     # camera coords: x right, y up, z back
	vis = c[:, 2] < -0.2
	c = c[vis]; flux = flux[vis]; rgb = rgb[vis]
	px = c[:, 0] / -c[:, 2] * f + w / 2 - 0.5; py = h / 2 - c[:, 1] / -c[:, 2] * f - 0.5
	ok = (px > -4) & (px < w + 4) & (py > -4) & (py < h + 4)
	px = px[ok]; py = py[ok]; flux = flux[ok]; rgb = rgb[ok]
	# a narrow lens sees fainter stars: the plate scale spreads the catalogue thin, so lift the flux with the zoom
	zoom = max(1.0, 20.0 / meta["fov_v"]) ** 0.8
	sig = (0.55 + 0.20 * np.clip(np.log10(flux * zoom + 1e-9), 0, 3)) * w / 1920.0
	sig = np.maximum(sig, 0.45)
	amp = (flux * zoom) ** 1.3 * 0.022 * (0.55 * w / 1920.0) ** 2 / sig ** 2 * max(1.0, (w / 1920.0)) ** 0
	ix = np.round(px).astype(int); iy = np.round(py).astype(int)
	hw = int(np.ceil(3 * sig.max()))
	for dy in range(-hw, hw + 1):
		for dx in range(-hw, hw + 1):
			x = ix + dx; y = iy + dy
			m = (x >= 0) & (x < w) & (y >= 0) & (y < h)
			g = amp * np.exp(-((x - px) ** 2 + (y - py) ** 2) / (2 * sig ** 2))
			np.add.at(img, (y[m], x[m]), (g[:, None] * rgb)[m])
	x = img * 12.0 * gain
	x = x / (1 + x)
	return np.where(x < 0.0031308, 12.92 * x, 1.055 * np.power(x, 1 / 2.4) - 0.055).astype(np.float32)


def stats(a, label=""):
	g = np.asarray(Image.fromarray(a).convert('L'))
	print("%s mean %.1f  crushed(0) %.2f%%  <=2 %.2f%%  clipped(255) %.2f%%" % (label, g.mean(), (g == 0).mean() * 100, (g <= 2).mean() * 100, (g >= 255).mean() * 100))


if __name__ == "__main__":
	src, dst = sys.argv[1], sys.argv[2]
	meta = json.load(open(os.path.splitext(src)[0] + ".json"))
	im = np.asarray(Image.open(src)).astype(np.float32)
	im = im / (65535.0 if im.max() > 255 else 255.0)
	a = im[..., 3:4]
	plate_path = arg("--plate", "", str)
	if plate_path and os.path.exists(plate_path):
		plate = np.load(plate_path)
	else:
		plate = star_plate(meta, arg("--stars", 1.0))
		if plate_path:
			np.save(plate_path, plate)
	# halation: a small soft glow round whatever is brighter than paper white (the sun's disc). Not a flare: no streaks, no ghosts.
	lum = (im[..., :3] * a).max(-1)
	hot = np.clip((lum - arg("--hot", 0.93)) / 0.07, 0, 1)
	if hot.max() > 0:
		from PIL import ImageFilter
		s_ = meta["w"] / 1920.0
		hi = Image.fromarray((hot * 255).astype(np.uint8))
		g1 = np.asarray(hi.filter(ImageFilter.GaussianBlur(6 * s_)), np.float32) / 255.0
		g2 = np.asarray(hi.filter(ImageFilter.GaussianBlur(22 * s_)), np.float32) / 255.0
		g3 = np.asarray(hi.filter(ImageFilter.GaussianBlur(70 * s_)), np.float32) / 255.0
		gl = (0.9 * g1 / max(g1.max(), 1e-6) * 0.55 + g2 / max(g2.max(), 1e-6) * 0.22 + g3 / max(g3.max(), 1e-6) * 0.07) * arg("--glow", 1.0)
		HAL = gl[..., None] * np.array([float(v) for v in arg("--glowcol", "1.0,0.86,0.68", str).split(',')], np.float32)
	else:
		HAL = 0.0
	floor = np.array([5, 5, 6], np.float32) / 255.0       # space is near black, never 0
	out = im[..., :3] * a + (np.maximum(plate, floor)) * (1 - a)
	out = np.maximum(out, floor * 0.8)
	out = 1 - (1 - np.clip(out, 0, 1)) * (1 - np.clip(HAL, 0, 1))   # screen
	out *= arg("--fade", 1.0)
	wf = arg("--white", 0.0)                           # dip to the film's warm off-white (S4's last frames)
	out = out * (1 - wf) + np.array([1.0, 0.92, 0.82], np.float32) * wf
	rng = np.random.RandomState(7)
	out += (rng.rand(*out.shape[:2], 1) - 0.5) / 255.0    # dither against banding in the dark gradients
	o8 = (np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8)
	if dst.endswith(".jpg"):
		Image.fromarray(o8).save(dst, quality=arg("--q", 92, int), subsampling=0)
	else:
		Image.fromarray(o8).save(dst)
	stats(o8, os.path.basename(dst))

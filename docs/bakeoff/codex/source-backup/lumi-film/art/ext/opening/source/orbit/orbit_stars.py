"""Greenfall opening / orbit: the star field (original work, numpy + bpy for the EXR writer).

  python3 orbit_stars.py [OUTDIR]     -> space_stars.exr (4096x2048 equirect, half float, DWAA) + space_stars_preview.jpg

The same catalogue and the same milky-band function are used by orbit_post.py to draw the stars at full screen
resolution behind the key art, so the skybox and the stills show the same sky.
Direction convention of the equirect: Blender world/Environment Texture (Z up):  u = atan2(y, -x) / 2pi + 0.5,
v = asin(z) / pi + 0.5 (v up).  In Godot's PanoramaSkyMaterial the picture simply wraps around the Y axis.
"""
import sys, os
import numpy as np
import orbit_textures as T

SEED = 90210
MAG_LIMIT = 9.2
# galactic frame: plane normal tilted against the planet's equator; centre direction in the plane
_n = np.array([0.46, -0.32, 0.83]); _n /= np.linalg.norm(_n)
_c = np.cross(_n, [0.0, 0.0, 1.0]); _c /= np.linalg.norm(_c)
_s = np.cross(_n, _c)
GAL = np.stack([_c, _s, _n])          # rows: toward centre, in-plane, pole


def catalog():
	"""-> dirs (N,3), flux (N,), rgb (N,3).  Counts follow N(<m) ~ 10^(0.5 m): about 9000 naked-eye stars."""
	r = np.random.RandomState(SEED)
	n = int(9100 * 10 ** (0.5 * (MAG_LIMIT - 6.5)))
	mag = MAG_LIMIT + np.log10(r.uniform(1e-5, 1, n)) / 0.5
	mag = np.clip(mag, -1.2, None)
	# 55 % isotropic, 45 % concentrated toward the galactic plane (and a little toward the centre)
	d = r.normal(size=(n, 3)); d /= np.linalg.norm(d, axis=1, keepdims=True)
	k = int(n * 0.45)
	b = np.radians(np.clip(r.laplace(0, 9.0, k), -89, 89))
	l = r.vonmises(0.0, 0.6, k)
	g = np.stack([np.cos(b) * np.cos(l), np.cos(b) * np.sin(l), np.sin(b)], 1)
	d[:k] = g @ GAL
	# colour: B-V like spread -> temperature -> a gentle tint (stars are nearly white to the eye)
	temp = np.clip(r.lognormal(np.log(5800), 0.33, n), 3000, 22000)
	t = (temp - 3000) / 19000.0
	rgb = np.stack([1.0 - 0.22 * t ** 0.5, 0.86 + 0.10 * np.sin(np.pi * np.clip(t * 2.2, 0, 1)), 0.66 + 0.5 * t ** 0.45], 1)
	rgb = rgb / rgb.max(1, keepdims=True)
	rgb = 0.45 + 0.55 * rgb          # desaturate
	flux = 10 ** (-0.4 * (mag - 6.5) * 0.82)
	return d.astype(np.float32), flux.astype(np.float32), rgb.astype(np.float32)


def milky(dirs):
	"""Diffuse galactic band for unit directions (...,3) -> linear RGB radiance (faint, desaturated, with dust lanes)."""
	sh = dirs.shape[:-1]
	g = dirs.reshape(-1, 3) @ GAL.T
	b = np.arcsin(np.clip(g[:, 2], -1, 1)); l = np.arctan2(g[:, 1], g[:, 0])
	p = (g[:, 0].astype(np.float32), g[:, 1].astype(np.float32), g[:, 2].astype(np.float32))
	wob = T.fbm(p, 2.0, 4, 301) * 0.10
	bb = b + wob
	core = np.exp(-(bb / 0.085) ** 2) * (0.55 + 0.45 * np.cos(l * 0.5) ** 2)
	halo = np.exp(-(np.abs(bb) / 0.30)) * 0.22 * (0.6 + 0.4 * np.cos(l * 0.5) ** 2)
	bulge = 0.9 * np.exp(-((l / 0.42) ** 2 + (bb / 0.16) ** 2))
	cloud = 0.65 + 0.9 * T.fbm(p, 6.0, 6, 302)
	lane = T.fbm((p[0], p[1], p[2] * 3.5), 3.2, 5, 303, ridged=True)
	dust = 1.0 - 0.6 * T.sstep(0.22, 0.95, lane) * np.exp(-(bb / 0.07) ** 2)
	grain = 1.0 + 0.5 * T.fbm(p, 180.0, 2, 304)
	v = ((core + bulge) * np.clip(cloud, 0.2, 2) * dust + halo) * grain
	warm = np.clip(bulge + 0.3 * (1 - dust), 0, 1)
	col = np.stack([v * (1.0 + 0.06 * warm), v * 0.96, v * (0.93 - 0.10 * warm)], -1) * 0.008
	return col.reshape(sh + (3,)).astype(np.float32)


def bake_equirect(W=4096):
	H = W // 2
	d, flux, rgb = catalog()
	img = np.zeros((H, W, 3), np.float32)
	# background band, row blocks
	u = (np.arange(W) + 0.5) / W; lon = (u - 0.5) * 2 * np.pi
	for r0 in range(0, H, 256):
		v = 1.0 - (np.arange(r0, min(r0 + 256, H)) + 0.5) / H           # row 0 = top = +Z
		lat = (v - 0.5) * np.pi
		dirs = np.stack([-np.cos(lat)[:, None] * np.cos(lon)[None, :], np.cos(lat)[:, None] * np.sin(lon)[None, :],
			np.broadcast_to(np.sin(lat)[:, None], (len(lat), W))], -1)
		img[r0:r0 + 256] = milky(dirs)
	# stars: gaussian in true angle, so they stay round on the sphere (wide in pixels near the poles)
	tex = 2 * np.pi / W
	slat = np.arcsin(np.clip(d[:, 2], -1, 1)); slon = np.arctan2(d[:, 1], -d[:, 0])
	sig = tex * (0.50 + 0.22 * np.clip(np.log10(flux + 1e-9), 0, 3))
	fx = (slon / (2 * np.pi) + 0.5) * W - 0.5; fy = (0.5 - slat / np.pi) * H - 0.5
	hw = np.ceil(3.0 * sig / tex / np.maximum(np.cos(slat), 1e-3)).astype(int)
	hw = np.minimum(hw, W // 2)
	hh = 3
	amp = flux ** 1.3 * 0.022 * (0.5 * tex) ** 2 / sig ** 2     # peak radiance; steeper than nature so the faint crowd stays quiet
	order = np.argsort(hw)
	for w_ in np.unique(hw):
		m = np.nonzero(hw == w_)[0]
		ix = np.round(fx[m]).astype(int); iy = np.round(fy[m]).astype(int)
		for dy in range(-hh, hh + 1):
			py = iy + dy
			ok = (py >= 0) & (py < H)
			plat = (0.5 - (py + 0.5) / H) * np.pi
			for dx in range(-w_, w_ + 1):
				px = ix + dx
				plon = ((px + 0.5) / W - 0.5) * 2 * np.pi
				dl = (plon - slon[m] + np.pi) % (2 * np.pi) - np.pi
				d2 = (plat - slat[m]) ** 2 + (np.cos(plat) * np.cos(slat[m])) * dl ** 2
				wgt = np.where(ok, amp[m] * np.exp(-d2 / (2 * sig[m] ** 2)), 0)
				np.add.at(img, (np.clip(py, 0, H - 1), px % W), wgt[:, None] * rgb[m])
	return img


def save_exr(img, path, codec='DWAA'):
	import bpy
	h, w = img.shape[:2]
	im = bpy.data.images.new("stars", w, h, alpha=False, float_buffer=True)
	rgba = np.ones((h, w, 4), np.float32); rgba[..., :3] = img[::-1]
	im.pixels.foreach_set(rgba.ravel())
	sc = bpy.context.scene
	s = sc.render.image_settings
	s.file_format = 'OPEN_EXR'; s.color_depth = '16'; s.color_mode = 'RGB'; s.exr_codec = codec
	sc.view_settings.view_transform = 'Raw' if 'Raw' in [i.identifier for i in type(sc.view_settings).bl_rna.properties['view_transform'].enum_items] else 'Standard'
	im.save_render(path, scene=sc)
	bpy.data.images.remove(im)


if __name__ == "__main__":
	out = sys.argv[1] if len(sys.argv) > 1 else "."
	from PIL import Image
	img = bake_equirect(4096)
	np.save(os.path.join(os.environ.get("ORBIT_SCRATCH", out), "space_stars_lin.npy"), img.astype(np.float16))
	save_exr(img, os.path.join(out, "space_stars.exr"))
	# preview: exposure x12, simple filmic shoulder, sRGB
	x = img * 12.0; x = x / (1 + x); x = np.where(x < 0.0031308, 12.92 * x, 1.055 * x ** (1 / 2.4) - 0.055)
	Image.fromarray((np.clip(x, 0, 1) * 255 + 0.5).astype(np.uint8)).resize((2048, 1024), Image.LANCZOS).save(
		os.path.join(out, "space_stars_preview.jpg"), quality=90)
	print("stars", img.shape, "max %.2f mean %.5f" % (img.max(), img.mean()))

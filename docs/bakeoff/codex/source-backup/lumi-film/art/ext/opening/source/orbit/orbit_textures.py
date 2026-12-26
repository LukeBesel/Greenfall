"""Greenfall opening / orbit: procedural planet textures for Verdance (original work, numpy only).

  python3 orbit_textures.py [WIDTH] [OUTDIR]

WIDTH 8192 = render master (scratch), 4096 = shipped size. Everything is sampled as 3D noise on the unit sphere,
so the equirectangular maps have no seam at the wrap and no pinching at the poles.
Outputs: verdance_albedo.jpg, verdance_clouds.png (L, coverage), verdance_height.png (16 bit, ocean = 0),
verdance_night.png (L, dim lights).  Polar axis = image vertical (v=0 north), u wraps in longitude.
"""
import sys, os, time
import numpy as np
from multiprocessing import Pool
from PIL import Image

W = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 1024
OUT = sys.argv[2] if len(sys.argv) > 2 and sys.argv[1].isdigit() else "."
H = W // 2
SEED = 4107

# ------------------------------------------------------------------ noise
_G = np.array([[1, 1, 0], [-1, 1, 0], [1, -1, 0], [-1, -1, 0], [1, 0, 1], [-1, 0, 1], [1, 0, -1], [-1, 0, -1],
	[0, 1, 1], [0, -1, 1], [0, 1, -1], [0, -1, -1], [1, 1, 0], [0, -1, 1], [-1, 1, 0], [0, -1, -1]], np.float32)


_GX = np.ascontiguousarray(_G[:, 0]); _GY = np.ascontiguousarray(_G[:, 1]); _GZ = np.ascontiguousarray(_G[:, 2])


def perlin(x, y, z, seed=0):
	x0 = np.floor(x); y0 = np.floor(y); z0 = np.floor(z)
	fx = x - x0; fy = y - y0; fz = z - z0
	ix = x0.astype(np.int32); iy = y0.astype(np.int32); iz = z0.astype(np.int32)
	u = fx * fx * fx * (fx * (fx * 6 - 15) + 10); v = fy * fy * fy * (fy * (fy * 6 - 15) + 10)
	w = fz * fz * fz * (fz * (fz * 6 - 15) + 10)
	hx = (ix * np.int32(374761393), (ix + 1) * np.int32(374761393))
	hy = (iy * np.int32(668265263), (iy + 1) * np.int32(668265263))
	hz = (iz * np.int32(1274126177) + np.int32(seed * 1013 + 7), (iz + 1) * np.int32(1274126177) + np.int32(seed * 1013 + 7))
	out = np.zeros_like(fx)
	for dx in (0, 1):
		wx = u if dx else 1 - u
		for dy in (0, 1):
			wxy = wx * (v if dy else 1 - v)
			hxy = hx[dx] + hy[dy]
			for dz in (0, 1):
				h = hxy + hz[dz]
				h = (h ^ ((h >> 13) & 0x7FFFF)) * np.int32(1274126177)
				h = (h ^ ((h >> 16) & 0xFFFF)) & 15
				out += wxy * (w if dz else 1 - w) * (_GX[h] * (fx - dx) + _GY[h] * (fy - dy) + _GZ[h] * (fz - dz))
	return out


def fbm(p, freq, octaves, seed, lac=2.03, gain=0.5, ridged=False, billow=False):
	x, y, z = p
	amp = 1.0; tot = 0.0; out = np.zeros_like(x, dtype=np.float32)
	for o in range(octaves):
		n = perlin(x * freq + 17.3 * o, y * freq - 9.1 * o, z * freq + 4.7 * o, seed + o * 31)
		if ridged:
			n = 1.0 - np.abs(n) * 2.0; n = n * n
		elif billow:
			n = np.abs(n) * 2.0
		out += amp * n; tot += amp; amp *= gain; freq *= lac
	return out / tot


def sstep(a, b, x):
	t = np.clip((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)


def mixc(a, b, t):
	return a + (b - a) * t[..., None]


def srgb(hexs):
	hexs = hexs.lstrip('#')
	return np.array([int(hexs[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255.0


# ------------------------------------------------------------------ the world, evaluated per block of rows
def swirl(p, rng_centers):
	"""Rotate points around a few storm centres (cyclones) before sampling the cloud noise."""
	x, y, z = p
	P = np.stack([x, y, z], -1)
	for (c, s, k) in rng_centers:
		d = np.arccos(np.clip(P @ c, -1, 1))
		ang = k * np.exp(-(d / s) ** 2) / (0.25 + d / s)
		ca = np.cos(ang)[..., None]; sa = np.sin(ang)[..., None]
		P = P * ca + np.cross(np.broadcast_to(c, P.shape), P) * sa + c * (P @ c)[..., None] * (1 - ca)
	return P[..., 0].astype(np.float32), P[..., 1].astype(np.float32), P[..., 2].astype(np.float32)


def storm_centres():
	r = np.random.RandomState(SEED + 5)
	out = []
	for i in range(5):
		lat = np.radians(r.uniform(28, 62)) * (1 if i % 2 else -1)
		lon = r.uniform(0, 2 * np.pi)
		c = np.array([np.cos(lat) * np.cos(lon), np.cos(lat) * np.sin(lon), np.sin(lat)], np.float32)
		out.append((c, r.uniform(0.14, 0.26), r.uniform(0.5, 1.0) * (1 if lat > 0 else -1)))
	return out


def block(rows):
	r0, r1 = rows[0], abs(rows[1])
	v = (np.arange(r0, r1, dtype=np.float32) + 0.5) / H
	u = (np.arange(W, dtype=np.float32) + 0.5) / W
	lat = (0.5 - v) * np.pi
	lon = (u - 0.5) * 2 * np.pi
	cl = np.cos(lat)[:, None]
	x = (cl * np.cos(lon)[None, :]).astype(np.float32)
	y = (cl * np.sin(lon)[None, :]).astype(np.float32)
	z = np.broadcast_to(np.sin(lat)[:, None], x.shape).astype(np.float32)
	alat = np.abs(np.degrees(np.arcsin(z)))
	p = (x, y, z)
	# ---- domain warp, two levels
	wx = fbm(p, 1.1, 3, SEED + 1); wy = fbm(p, 1.1, 3, SEED + 2); wz = fbm(p, 1.1, 3, SEED + 3)
	q = (x + 0.42 * wx, y + 0.42 * wy, z + 0.42 * wz)
	w2x = fbm(q, 5.0, 4, SEED + 11); w2y = fbm(q, 5.0, 4, SEED + 12); w2z = fbm(q, 5.0, 4, SEED + 13)
	q2 = (q[0] + 0.025 * w2x, q[1] + 0.025 * w2y, q[2] + 0.025 * w2z)
	qd = (x + 0.06 * wx, y + 0.06 * wy, z + 0.06 * wz)      # detail space: almost unwarped, so small features stay isotropic
	# ---- continents
	cont = fbm(q2, 0.95, 10, SEED + 20, gain=0.53)
	plate = fbm(q, 0.55, 3, SEED + 21)
	crink = fbm(qd, 30.0, 7, SEED + 22, gain=0.58)                 # crisp, crinkled coastlines (fjords, spits)
	fj = fbm(q2, 3.4, 6, SEED + 23, ridged=True, gain=0.55)      # ridged term: peninsulas and island arcs, not blobs
	e = cont * 1.15 + plate * 0.35 + 0.035 * crink + 0.09 * (fj - 0.45) - SEA
	if rows[1] < 0:
		return e
	land = sstep(-0.0012, 0.0012, e)
	# ---- mountains: ridged belts
	belt = sstep(0.02, 0.28, fbm(q, 2.1, 4, SEED + 30) + 0.12)
	ridge = fbm(qd, 6.0, 8, SEED + 31, ridged=True, gain=0.6)
	mount = belt * np.clip(ridge - 0.38, 0, 1) ** 1.4 * 2.3
	rough = fbm(qd, 22.0, 6, SEED + 32)
	height = np.clip(e, 0, None) * 0.9 + mount * sstep(0.0, 0.06, e) + 0.02 * rough * land
	height = np.clip(height, 0, None)
	# ---- climate
	moist = fbm(q, 1.7, 6, SEED + 40)
	arid = np.clip(np.exp(-((alat - 24) / 15.0) ** 2) * 0.9 + 0.5 - moist * 2.2, 0, 1)
	cold = sstep(48, 80, alat + moist * 30 + height * 60)
	fine = fbm(qd, 60.0, 5, SEED + 41)
	strata = fbm(qd, 34.0, 4, SEED + 42, ridged=True)
	# ---- land colour
	c_grey = srgb('#6a5f57'); c_ochre = srgb('#94785a'); c_umber = srgb('#453c37'); c_dust = srgb('#ab9a82')
	c_olive = srgb('#55563f'); c_rock = srgb('#5a5450'); c_tundra = srgb('#77716a'); c_ice = srgb('#cfcabf')
	zone = fbm(q, 2.3, 5, SEED + 46)
	col = mixc(c_grey, c_ochre, sstep(0.35, 0.9, arid + zone * 0.9))
	col = mixc(col, c_dust, sstep(0.7, 1.05, arid + fine * 0.5 - zone) * 0.7)
	basalt = sstep(0.04, 0.30, fbm(q, 3.3, 5, SEED + 43))
	col = mixc(col, c_umber, basalt * 0.8)
	dead_green = sstep(0.1, 0.32, moist) * (1 - sstep(0.3, 0.7, arid)) * (1 - cold) * sstep(0.0, 0.2, fbm(qd, 9.0, 4, SEED + 44) + 0.08)
	col = mixc(col, c_olive, dead_green * 0.55)
	col = mixc(col, c_tundra, cold * 0.7)
	col = mixc(col, c_rock, sstep(0.10, 0.45, mount) * 0.85)
	col *= (1.0 + 0.16 * fine + 0.05 * (strata - 0.5) * sstep(0.3, 0.8, arid))[..., None]
	col *= (1.0 - 0.25 * sstep(0.2, 0.9, mount) * (0.5 + rough * 3))[..., None]
	# dry river scars: thin dark lines running off the high ground
	riv = fbm(qd, 11.0, 5, SEED + 45, ridged=True)
	rivm = sstep(0.80, 0.93, riv) * land * (1 - sstep(0.15, 0.4, mount)) * 0.22
	col *= (1 - rivm)[..., None]
	# ---- cities: pale scars on low coasts, plus a wider disturbed halo
	coast = land * (1 - sstep(0.012, 0.075, e)) * (1 - sstep(60, 72, alat)) * (1 - sstep(0.05, 0.2, mount))
	cn = fbm(q, 9.0, 4, SEED + 50) + 0.25 * fbm(qd, 40.0, 3, SEED + 51)
	city = coast * sstep(0.10, 0.20, cn)
	halo = land * (1 - sstep(0.03, 0.14, e)) * sstep(0.02, 0.18, cn) * (1 - sstep(60, 72, alat))
	grid = fbm(qd, 420.0, 2, SEED + 52)
	blocks = sstep(-0.05, 0.12, fbm(qd, 160.0, 3, SEED + 53, ridged=True) - 0.55)
	c_city = srgb('#a39b90') * (1.0 + 0.35 * grid[..., None]) * (1 - 0.3 * blocks[..., None])
	col = mixc(col, srgb('#817668'), halo * 0.45)
	col = mixc(col, c_city, city * 0.85)
	# ---- snow / ice
	snow = sstep(0.62, 0.95, mount * 0.8 + cold * 0.45 + rough * 1.2) * sstep(38, 60, alat + mount * 25)
	col = mixc(col, c_ice * 0.9, snow * 0.7)
	cap = sstep(0.0, 1.0, (alat + moist * 26 + fine * 5 + 10 * fbm(q, 4.0, 4, SEED + 47) - 79) / 2.5)
	# ---- ocean
	depth = np.clip(-e, 0, None)
	c_deep = srgb('#1d2325'); c_mid = srgb('#293230'); c_shelf = srgb('#434c46'); c_plume = srgb('#6b6452')
	oc = mixc(c_shelf, c_mid, sstep(0.0, 0.022, depth))
	oc = mixc(oc, c_deep, sstep(0.03, 0.22, depth))
	gy = fbm(qd, 4.0, 5, SEED + 60)
	oc *= (1.0 + 0.22 * gy)[..., None]
	# sediment / waste plumes hugging the coast, strongest off the towns
	pl = np.exp(-depth / 0.013) * sstep(-0.05, 0.25, fbm(qd, 14.0, 5, SEED + 61) + 0.6 * (cn - 0.1))
	oc = mixc(oc, c_plume, np.clip(pl, 0, 1) * 0.42)
	seaice = cap * (0.75 + 0.5 * fine)
	oc = mixc(oc, srgb('#b9b6ad'), np.clip(seaice, 0, 1) * 0.9)
	col = mixc(col, c_ice, np.clip(cap * 1.2, 0, 1) * 0.92)
	alb = mixc(oc, col, land)
	# ---- night lights (few, dim): only the densest city cores, most of them dark
	alive = sstep(0.22, 0.3, fbm(q, 2.6, 3, SEED + 70))
	night = city * alive * sstep(0.12, 0.4, grid + 0.15) * sstep(0.16, 0.26, cn)
	# ---- height for bump: ocean exactly 0, land from a small step upward
	hmap = np.where(e > 0, 0.04 + 0.96 * np.clip(height / 1.1, 0, 1) ** 0.8, 0.0)
	# ---- clouds: sparse haze bands + a few weather systems
	s = swirl(p, STORMS)
	cwx = fbm(s, 2.2, 4, SEED + 80); cwy = fbm(s, 2.2, 4, SEED + 81); cwz = fbm(s, 2.2, 4, SEED + 82)
	cq = (s[0] + 0.30 * cwx, s[1] + 0.30 * cwy, (s[2] + 0.18 * cwz) * 2.6)       # stretched east-west
	base = fbm(cq, 2.4, 8, SEED + 83, gain=0.55)
	wisp = fbm((cq[0], cq[1], cq[2] * 1.6), 9.0, 6, SEED + 84, ridged=True)
	puff = fbm(cq, 26.0, 5, SEED + 85, billow=True)
	zonal = 0.10 * np.exp(-(alat / 9.0) ** 2) + 0.13 * np.exp(-((alat - 50) / 13.0) ** 2) - 0.10 * np.exp(-((alat - 24) / 10.0) ** 2)
	storm = np.zeros_like(base)
	P = np.stack([x, y, z], -1)
	for (c, sz, k) in STORMS:
		storm += 0.12 * np.exp(-(np.arccos(np.clip(P @ c, -1, 1)) / (sz * 1.5)) ** 2)
	sparse = sstep(-0.12, 0.22, fbm(p, 1.3, 4, SEED + 86))
	cov = base + zonal + storm - 0.055
	cl_ = sstep(0.0, 0.30, cov) * (0.35 + 0.65 * sparse)
	cl_ *= 0.80 + 0.20 * sstep(0.2, 0.7, wisp)
	cl_ *= 0.72 + 0.5 * (puff - 0.25)
	cl_ += 0.05 * sstep(0.0, 0.25, cov + 0.1) * sstep(0.3, 0.9, wisp)          # thin streaky haze
	cl_ = np.clip(cl_, 0, 1) ** 1.15
	return (np.clip(alb, 0, 1), hmap.astype(np.float32), np.clip(cl_, 0, 1), np.clip(night, 0, 1))


STORMS = storm_centres()
SEA = 0.0


def calibrate(land_fraction=0.37):
	"""Sea level from the area-weighted quantile of the continent field at low resolution."""
	global W, H, SEA
	w0, h0 = W, H
	W, H = 1024, 512
	e = block((0, -H))
	wgt = np.repeat(np.cos((0.5 - (np.arange(H) + 0.5) / H) * np.pi)[:, None], W, 1).ravel()
	o = np.argsort(e.ravel()); cw = np.cumsum(wgt[o]); cw /= cw[-1]
	SEA = float(e.ravel()[o][np.searchsorted(cw, 1 - land_fraction)])
	W, H = w0, h0

if __name__ == "__main__":
	t0 = time.time()
	calibrate()
	step = max(16, (1 << 21) // W)
	jobs = [(r, min(r + step, H)) for r in range(0, H, step)]
	with Pool(int(os.environ.get("ORBIT_PROCS", "2"))) as pool:
		res = pool.map(block, jobs, chunksize=1)
	alb = np.concatenate([r[0] for r in res]); hm = np.concatenate([r[1] for r in res])
	cl = np.concatenate([r[2] for r in res]); ni = np.concatenate([r[3] for r in res])
	land = ((hm > 0) * np.cos((0.5 - (np.arange(H)[:, None] + 0.5) / H) * np.pi)).sum() / (W * np.cos((0.5 - (np.arange(H) + 0.5) / H) * np.pi).sum())
	os.makedirs(OUT, exist_ok=True)
	Image.fromarray((alb * 255 + 0.5).astype(np.uint8)).save(os.path.join(OUT, "verdance_albedo.jpg"), quality=91, subsampling=0)
	Image.fromarray((cl * 255 + 0.5).astype(np.uint8), 'L').save(os.path.join(OUT, "verdance_clouds.png"), optimize=True)
	hs = hm if W <= 2048 else np.asarray(Image.fromarray(hm, 'F').resize((2048, 1024), Image.LANCZOS))
	Image.fromarray((np.clip(hs, 0, 1) * 65535 + 0.5).astype(np.uint16)).save(os.path.join(OUT, "verdance_height.png"))
	if W > 2048:   # full-res 8 bit copy for the render master only
		Image.fromarray((hm * 255 + 0.5).astype(np.uint8), 'L').save(os.path.join(OUT, "verdance_height_full.png"))
	Image.fromarray((ni * 255 + 0.5).astype(np.uint8), 'L').save(os.path.join(OUT, "verdance_night.png"), optimize=True)
	print("W", W, "land %.3f" % land, "cloud mean %.3f" % cl.mean(), "albedo mean", alb.mean((0, 1)), "%.0fs" % (time.time() - t0))

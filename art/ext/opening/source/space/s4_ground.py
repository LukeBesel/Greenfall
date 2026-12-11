"""S4 DESCENT: paints the coast under the cloud (numpy only): a curved harbour town on the ocean, seen from 6-9 km.
python3 s4_ground.py OUT.png [SIZE]   (the map is 36 km across, north up; the bay's centre is the map's centre)
The light is painted in: a low gold sun through broken cloud (lit patches and cool cloud shadow)."""
import sys, numpy as np
from PIL import Image, ImageFilter
OUT = sys.argv[1]; S = int(sys.argv[2]) if len(sys.argv) > 2 else 4096
KM = 36.0
rng = np.random.default_rng(7)

def fbm(shape, scale_px, octaves=5, seed=0, rough=0.55):
	"""Value-noise fbm in 0..1 by upsampling random grids (cubic)."""
	r = np.random.default_rng(seed); out = np.zeros(shape, np.float32); amp = 1.0; tot = 0.0
	for o in range(octaves):
		n = max(2, int(round(shape[0] / scale_px * (2 ** o))) + 3)
		g = (r.random((n, n)).astype(np.float32) * 255).astype(np.uint8)
		im = Image.fromarray(g).resize((int(shape[1] * (n) / (n - 3)), int(shape[0] * (n) / (n - 3))), Image.BICUBIC)
		a = np.asarray(im, np.float32)[:shape[0], :shape[1]] / 255.0
		out += a * amp; tot += amp; amp *= rough
	return out / tot

def sst(a, b, x):
	t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def hexc(h):
	return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)], np.float32)

def blur(a, r):
	return np.asarray(Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(r)), np.float32) / 255

yy, xx = np.mgrid[0:S, 0:S].astype(np.float32)
x = (xx / S - 0.5) * KM; y = (0.5 - yy / S) * KM           # km, y north
shape = (S, S); px = KM / S                                 # km per pixel

# ---- land / sea: the coast runs WSW-ENE, land to the north; the bay is a round bite with two horns
n1 = fbm(shape, S / 5, 6, 1); n2 = fbm(shape, S / 28, 5, 2)
nx, ny = -0.22, 0.975
s = x * nx + y * ny + 0.55 + (n1 - 0.5) * 5.5 + (n2 - 0.5) * 0.7          # > 0 land
BR = 1.45                                                  # bay radius, km
r = np.hypot(x, y); th = np.arctan2(y, x)
bay = BR - r + (n2 - 0.5) * 0.25                          # > 0 inside the bay
s = np.minimum(s, -bay * 1.0 + 0.0)                       # carve the bay
# horns: two low headlands that close the bay to a 'C' open to the south-west
for a0 in (np.radians(200.0), np.radians(292.0)):
	hx, hy = np.cos(a0) * (BR + 0.12), np.sin(a0) * (BR + 0.12)
	d = np.hypot(x - hx, y - hy)
	s = np.maximum(s, 0.42 - d + (n2 - 0.5) * 0.3)
land = sst(-0.012, 0.012, s)
landb = blur(land, 0.35 / px)                              # soft: shelf depth / distance to coast
# ---- sea
sea_n = fbm(shape, S / 60, 4, 5); swell = fbm((S, S), S / 400, 2, 6)
sea = hexc('#27393d')[None, None] * (0.80 + 0.40 * sea_n[..., None]) + 0.03 * (swell[..., None] - 0.5)
shelf = sst(0.08, 0.62, landb) * (1 - land)
sea = sea * (1 - 0.55 * shelf[..., None]) + hexc('#66726a')[None, None] * 0.55 * shelf[..., None]
inbay = sst(-0.05, 0.15, BR - r) * (1 - land)
sea = sea * (1 - 0.35 * inbay[..., None]) + hexc('#3d4a4a')[None, None] * 0.35 * inbay[..., None]
# a dirty brown plume from the river mouth, drifting west along the shore
pl = np.exp(-(((x + 3.9) / 2.4) ** 2 + ((y + 0.9 - 0.12 * x) / 0.55) ** 2)) * fbm(shape, S / 30, 4, 9)
sea = sea * (1 - 0.6 * pl[..., None]) + hexc('#7a6a55')[None, None] * 0.6 * pl[..., None]
# ---- land colour: grey-brown and ochre, a low-sun relief, faint field patchwork
hgt = fbm(shape, S / 9, 7, 11, 0.6)
gy, gx = np.gradient(hgt)
relief = np.clip((gx * -0.75 + gy * 0.65) * S / 26, -1, 1)          # sun from the east-north-east, low
c1, c2, c3 = hexc('#807060'), hexc('#998470'), hexc('#6a615a')
m1 = fbm(shape, S / 14, 5, 12); m2 = fbm(shape, S / 6, 4, 13)
lc = c1[None, None] * (1 - sst(0.4, 0.62, m1))[..., None] + c2[None, None] * sst(0.4, 0.62, m1)[..., None]
lc = lc * (1 - 0.6 * sst(0.5, 0.7, m2))[..., None] + c3[None, None] * (0.6 * sst(0.5, 0.7, m2))[..., None]
# fields: rotated grid cells with a random tone
ang = 0.5; u = (x * np.cos(ang) + y * np.sin(ang)) / 0.42; v = (-x * np.sin(ang) + y * np.cos(ang)) / 0.3
cell = (np.floor(u).astype(np.int64) * 73856093) ^ (np.floor(v + 0.5 * np.floor(u)).astype(np.int64) * 19349663)
tone = ((cell % 1000) / 1000.0).astype(np.float32)
fmask = sst(0.5, 0.6, fbm(shape, S / 8, 3, 14)) * 0.9
lc *= (1 + (tone - 0.5) * 0.16 * fmask)[..., None]
olive = sst(0.66, 0.78, fbm(shape, S / 12, 5, 15)) * 0.5
lc = lc * (1 - olive[..., None]) + hexc('#4e5838')[None, None] * olive[..., None]
lc *= (1 + 0.38 * relief)[..., None]
# a dry river coming down to the shore west of the town
rx = -4.2 + 0.9 * np.sin(y * 0.55) + 0.35 * np.sin(y * 1.9 + 1.0)
river = np.exp(-((x - rx) / (0.05 + 0.012 * np.maximum(0, 6 - y))) ** 2) * (y > -3)
lc = lc * (1 - 0.6 * river[..., None]) + hexc('#3f4844')[None, None] * 0.6 * river[..., None]
# ---- the town: rings and radials round the bay (a curved harbour town), ragged at the edge
wa = fbm(shape, S / 60, 3, 51); wb = fbm(shape, S / 60, 3, 52); wc = fbm(shape, S / 25, 2, 53)
rr = r - BR + 0.07 * (wa - 0.5) + 0.03 * (wc - 0.5)          # warped, so the rings and radials are not ruler-drawn
th = th + (0.09 * (wb - 0.5) + 0.04 * (wc - 0.5)) / np.maximum(r, 0.5)
ring_w = 0.072
ri = np.floor(rr / ring_w); rf = rr / ring_w - ri
nseg = np.maximum(8, np.round(2 * np.pi * (BR + (ri + 0.5) * ring_w) / 0.105))
tf = (th / (2 * np.pi) + 0.5) * nseg; ti = np.floor(tf); tfr = tf - ti
bh = ((ri.astype(np.int64) * 9176 + ti.astype(np.int64) * 7919) % 9973) / 9973.0
bh2 = ((ri.astype(np.int64) * 5501 + ti.astype(np.int64) * 3301) % 7919) / 7919.0
street = np.maximum(sst(0.74, 0.9, np.abs(rf - 0.5) * 2), sst(0.80, 0.93, np.abs(tfr - 0.5) * 2))
tn = fbm(shape, S / 16, 5, 21)
dens = sst(3.0, 0.2, rr + (tn - 0.5) * 2.6) * land * (rr > 0.03)          # falls off 2.5 km out, ragged
# the town thins toward the south horns and reaches further inland (north-east)
dens *= 0.55 + 0.45 * sst(-0.6, 0.6, (x * 0.5 + y * 0.86) / np.maximum(r, 0.1))
built = (bh < dens * 1.7 - 0.12 * (fbm(shape, S / 40, 3, 54) > 0.62)).astype(np.float32)             # which blocks are built on
roofs = [hexc('#5b4138'), hexc('#51403a'), hexc('#644840'), hexc('#57504c'), hexc('#6a5c52'), hexc('#4a413e')]
roof = np.zeros((S, S, 3), np.float32)
for k, c in enumerate(roofs):
	roof += ((bh2 >= k / len(roofs)) & (bh2 < (k + 1) / len(roofs)))[..., None] * c[None, None]
fine = fbm(shape, 3.0, 2, 22)                               # roof-scale grain inside a block
roof *= (0.78 + 0.5 * fine)[..., None]
paving = hexc('#8c7671')[None, None] * (0.85 + 0.25 * fbm(shape, 6.0, 2, 23))[..., None]
trash = sst(0.52, 0.7, fbm(shape, S / 90, 4, 24))           # pale drifts along streets and empty lots
paving = paving * (1 - 0.55 * trash[..., None]) + hexc('#b8a98c')[None, None] * 0.55 * trash[..., None]
townc = roof * (built * (1 - street))[..., None] + paving * (1 - built * (1 - street))[..., None]
tmask = sst(0.02, 0.2, dens) * land
tmask = np.maximum(tmask, built * (1 - street) * sst(0.0, 0.08, dens) * land)
lc = lc * (1 - tmask[..., None]) + townc * tmask[..., None]
# roads out of town
for a0, bend in ((0.35, 0.25), (1.35, -0.2), (2.3, 0.3), (-0.1, -0.15)):
	ta = a0 + bend * np.sin(r * 0.35)
	dth = np.abs(((th - ta + np.pi) % (2 * np.pi)) - np.pi) * r
	road = np.exp(-(dth / 0.014) ** 2) * (r > BR + 0.3) * land
	lc = lc * (1 - 0.5 * road[..., None]) + hexc('#a39686')[None, None] * 0.5 * road[..., None]
	hamlet = np.exp(-(dth / 0.16) ** 2) * (bh < 0.16) * (1 - street) * sst(2.0, 3.0, rr) * land
	lc = lc * (1 - 0.8 * hamlet[..., None]) + roof * 0.8 * hamlet[..., None]
img = sea * (1 - land[..., None]) + lc * land[..., None]
# ---- the harbour: quay, breakwaters, piers, three moored hulks
quay = sst(0.07, 0.02, np.abs(rr - 0.03)) * (land > 0.3)
img = img * (1 - 0.8 * quay[..., None]) + hexc('#978578')[None, None] * 0.8 * quay[..., None]
def arc(r0, a0, a1, w):
	a = (th - a0) % (2 * np.pi); span = (a1 - a0) % (2 * np.pi)
	return sst(w, w * 0.45, np.abs(r - r0)) * (a < span)
bw = np.maximum(arc(BR + 0.34, np.radians(196), np.radians(238), 0.030), arc(BR + 0.30, np.radians(252), np.radians(296), 0.030))
bw *= 1 - land * 0.0
img = img * (1 - bw[..., None]) + hexc('#8a7c70')[None, None] * bw[..., None]
for a0 in np.radians([20, 48, 75, 104, 133, 160]):          # piers into the bay
	t_ = BR - r; dth = np.abs(((th - a0 + np.pi) % (2 * np.pi)) - np.pi) * r
	pier = sst(0.016, 0.008, dth) * sst(0.0, 0.02, t_) * sst(0.36, 0.33, t_)
	img = img * (1 - pier[..., None]) + hexc('#80736a')[None, None] * pier[..., None]
for (sx, sy, sa, L) in ((0.55, 0.62, 0.9, 0.11), (-0.35, 0.95, 2.2, 0.09), (-1.25, -1.9, 0.3, 0.14)):
	du = (x - sx) * np.cos(sa) + (y - sy) * np.sin(sa); dv = -(x - sx) * np.sin(sa) + (y - sy) * np.cos(sa)
	ship = sst(L, L * 0.8, np.abs(du)) * sst(0.02, 0.012, np.abs(dv))
	img = img * (1 - ship[..., None]) + hexc('#5a3d2c')[None, None] * ship[..., None]
# surf: a thin pale line at the shore
edge = np.clip(1 - np.abs(blur(land, 1.2) - 0.5) * 5.0, 0, 1) ** 2 * 0.35 * (0.5 + fbm(shape, 8.0, 2, 30))
img = img * (1 - edge[..., None]) + hexc('#b9b4a6')[None, None] * edge[..., None]
# ---- light: gold sun through broken cloud. Lit patches are warm, the shade is cool and darker.
cs = fbm(shape, S / 7, 5, 40, 0.5)
lit = sst(0.40, 0.58, cs)
lit = np.maximum(lit, np.exp(-((x - 0.3) ** 2 + (y - 0.4) ** 2) / 3.2 ** 2) * 0.95)          # the town sits in a pool of sun
warm = np.array([1.17, 1.03, 0.84], np.float32); cool = np.array([0.60, 0.66, 0.75], np.float32)
img = img * (cool[None, None] * (1 - lit[..., None]) + warm[None, None] * lit[..., None])
# low sun on the sea: a broad dull sheen toward the east, only where it is lit
sheen = sst(-6, 16, x * 0.8 + y * 0.4) * (1 - land) * lit * (0.6 + 0.8 * sea_n)
img = np.clip(img, 0, 1)
Image.fromarray((img * 255 + 0.5).astype(np.uint8)).save(OUT)
Image.fromarray(((1 - land) * 255 + 0.5).astype(np.uint8)).save(OUT.replace('.png', '_sea.png'))
Image.fromarray((img * 255 + 0.5).astype(np.uint8)).resize((1024, 1024), Image.LANCZOS).save(OUT.replace('.png', '_small.jpg'), quality=90)
print("wrote", OUT)

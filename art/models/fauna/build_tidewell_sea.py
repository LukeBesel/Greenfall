"""The shore crab, the sea turtle, the dolphin, the eagle ray and the reef fish of Tidewell: run by
build_tidewell.py with its helpers in scope. The water line of the ones that swim is y = 0."""


def tube(pts, radii, segs=6):
	"""A tapering limb through points anywhere in space."""
	bm = bmesh.new()
	rows = []
	up = Vector((0, 1, 0.01))
	for i, p in enumerate(pts):
		t = (Vector(pts[min(len(pts) - 1, i + 1)]) - Vector(pts[max(0, i - 1)])).normalized()
		a = t.cross(up).normalized()
		b = a.cross(t)
		rows.append([bm.verts.new(Vector(p) + (a * math.cos(2 * math.pi * k / segs) + b * math.sin(2 * math.pi * k / segs)) * radii[i]) for k in range(segs)])
	for a, b in zip(rows, rows[1:]):
		for k in range(segs):
			bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
	bm.faces.new(rows[0])
	bm.faces.new(rows[-1])
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
	return bm


def squash_below(bm, y, k):
	"""The part under y made flatter (a shell's flat belly)."""
	for v in bm.verts:
		if v.co.y < y:
			v.co.y = y + (v.co.y - y) * k
	return bm


# ----------------------------------------------------------------------------------- shore crab
def crab():
	SH, LEG, PALE_ = (0.74, 0.66, 0.52), (0.68, 0.56, 0.44), (0.82, 0.74, 0.62)
	y0 = 0.042
	shell = loft([(y0, -0.047, 0.03, 0.006), (y0 + 0.004, -0.04, 0.05, 0.015), (y0 + 0.008, -0.018, 0.062, 0.024), (y0 + 0.008, 0.008, 0.056, 0.025), (y0 + 0.004, 0.032, 0.036, 0.018), (y0 - 0.001, 0.046, 0.018, 0.008)], 12, 20, 2.3)
	squash_below(shell, y0, 0.7)

	def shellc(co, n):
		if n.y < -0.1:
			return PALE_ + (0.3,)
		m = 1.0 + 0.24 * noise.noise(co * 75.0) + 0.1 * noise.noise(co * 190.0)
		groove = step(0.004, 0.0, abs(abs(co.x) - 0.018 - 0.25 * abs(co.z + 0.005))) * step(0.032, 0.012, abs(co.z))
		return scale3(SH, m * (1.0 - 0.35 * groove)) + (1.0,)
	parts = [P2("BODY", V(0, y0, 0), [shell], shellc, 460)]
	k = 0
	for side in (-1, 1):
		sfx = "L" if side < 0 else "R"
		for i, (z, ahead, reach) in enumerate(((-0.026, -0.034, 0.074), (-0.008, -0.012, 0.084), (0.01, 0.014, 0.082), (0.026, 0.038, 0.068))):
			hip = V(side * 0.044, y0 - 0.003, z)
			knee = V(side * (0.044 + reach * 0.5), y0 + 0.02, z + ahead * 0.5)
			shin = V(side * (0.044 + reach * 0.85), y0 - 0.012, z + ahead * 0.85)
			toe = V(side * (0.044 + reach), 0.0, z + ahead)
			nm = "WING_%s%d" % (sfx, i) if i % 2 == 0 else "WINGTIP_%s%d__WING_%s0" % (sfx, i, sfx)
			parts.append(P2(nm if i else "WING_%s0" % sfx, hip, [tube([hip, hip.lerp(knee, 0.5), knee, shin, toe], [0.0055, 0.0072, 0.006, 0.0042, 0.0012], 6)],
				lambda co, n: mix(LEG, (0.4, 0.31, 0.24), step(0.016, 0.004, co.y)) + (0.8,), 60))
			k += 1
	claws = []
	for side in (-1, 1):
		big = 1.12 if side > 0 else 0.92
		a, b, c = V(side * 0.036, y0 - 0.004, -0.034), V(side * 0.064, y0 - 0.004, -0.052), V(side * 0.05, y0 - 0.008, -0.074)
		claws.append(tube([a, a.lerp(b, 0.6), b, b.lerp(c, 0.5)], [0.008, 0.0105, 0.0105, 0.008], 7))
		palm = fb.ellipsoid(c + V(-side * 0.002, 0, -0.002), V(0.0135, 0.0125, 0.02) * big, segs=10, rings=7)
		claws.append(palm)
		tip = c + V(-side * 0.022, 0.0, -0.03) * big
		claws.append(tube([c + V(side * 0.004, 0.004, -0.012), c + V(side * 0.001, 0.007, -0.028) * big, tip + V(0, 0.003, 0)], [0.0085 * big, 0.0062 * big, 0.0012], 6))
		claws.append(tube([c + V(-side * 0.006, -0.005, -0.012), c + V(-side * 0.008, -0.0075, -0.025) * big, tip + V(side * 0.003, -0.002, 0.003)], [0.007 * big, 0.0048 * big, 0.001], 6))
	parts.append(P2("HEAD", V(0, y0 - 0.004, -0.034), claws, lambda co, n: mix(mix(SH, (0.7, 0.46, 0.34), 0.45), (0.28, 0.2, 0.17), step(-0.094, -0.104, co.z)) + (0.6,), 420))
	eyes = []
	for side in (-1, 1):
		eyes += [tube([V(side * 0.014, y0 + 0.004, -0.042), V(side * 0.016, y0 + 0.016, -0.05)], [0.003, 0.0026], 6), fb.ellipsoid(V(side * 0.016, y0 + 0.0185, -0.051), V(0.0042, 0.005, 0.0042), segs=8, rings=6)]
	parts.append(P2("BODY2__", V(0, y0, 0), eyes, lambda co, n: (0.06, 0.05, 0.05) if co.y > y0 + 0.014 else LEG, 150, gloss=True))
	return assemble(parts, "stand")


# ----------------------------------------------------------------------------------- sea turtle
def sea_turtle():
	SKIN, EDGE = (0.47, 0.47, 0.38), (0.78, 0.74, 0.6)
	SHELL, SEAM = (0.46, 0.38, 0.26), (0.24, 0.2, 0.15)
	shell = loft([(-0.012, -0.43, 0.06, 0.012), (0.0, -0.4, 0.16, 0.05), (0.01, -0.28, 0.285, 0.115), (0.014, -0.08, 0.34, 0.15), (0.01, 0.12, 0.305, 0.135), (0.0, 0.3, 0.2, 0.085), (-0.01, 0.44, 0.075, 0.03), (-0.014, 0.48, 0.012, 0.008)], 44, 40, 2.05)
	squash_below(shell, 0.0, 0.5)
	seeds = [(0, -0.36), (0, -0.2), (0, 0.0), (0, 0.2), (0, 0.35)] + [(s * 0.185, z) for s in (-1, 1) for z in (-0.27, -0.09, 0.1, 0.26)]

	def shellc(co, n):
		if n.y < 0.0 and co.y < 0.0:
			return (0.8, 0.75, 0.58)
		wide = by_z([(-0.44, 0.05), (-0.4, 0.15), (-0.28, 0.285), (-0.08, 0.34), (0.12, 0.305), (0.3, 0.2), (0.44, 0.075), (0.48, 0.01)], co.z)[0]
		rim = abs(co.x) / max(wide, 0.01)
		d = sorted(((co.x - x) ** 2 + (co.z - z) ** 2) ** 0.5 for x, z in seeds)
		seam = step(0.05, 0.012, d[1] - d[0])
		if rim > 0.87:
			seam = max(step(0.93, 0.87, rim) * 0.8, step(0.7, 0.95, (math.atan2(co.x, co.z) * 5.5) % 1.0))
		ray_ = 0.12 * noise.noise(Vector((co.x * 9, co.z * 9, d[0] * 6))) - 0.55 * d[0]
		return mix(scale3(SHELL, 1.12 + ray_ * 1.5), SEAM, seam * 0.95)
	parts = [P2("BODY", V(0, 0, 0), [shell], shellc, 2500)]

	def skinc(co, n):
		"""Dark plates in a pale net."""
		if n.y < -0.35:
			return (0.83, 0.79, 0.66)
		c = noise.noise(co * 34.0) + 0.5 * noise.noise(co * 62.0)
		return mix(EDGE, SKIN, step(-0.22, 0.02, c))
	hp = V(0, 0.0, -0.38)
	parts.append(P2("HEAD", hp, [loft([(-0.005, -0.34, 0.08, 0.055), (0.005, -0.43, 0.066, 0.052), (0.02, -0.5, 0.062, 0.056), (0.022, -0.56, 0.056, 0.05), (0.01, -0.605, 0.034, 0.034), (0.002, -0.625, 0.012, 0.014)], 12, 14)], skinc, 420))
	parts.append(eye_pair(hp, (0.05, 0.034, -0.568), 0.0125))
	for side in (-1, 1):
		sfx = "L" if side < 0 else "R"
		sh = V(side * 0.2, -0.018, -0.27)

		def fore(u, v, side=side, sh=sh):
			"""A long blade swept back."""
			w = lerp(0.075, 0.018, u) + 0.05 * math.sin(min(1, u * 1.5) * math.pi) ** 2 * (1 - u)
			mid = V(side * 0.5 * u, -0.02 * u, -0.1 * math.sin(u * 1.9) + 0.3 * u * u)
			return sh + mid + V(side * -0.25 * (v - 0.5) * w, 0, (v - 0.5) * 2 * w)
		parts.append(P2("WING_" + sfx, sh, [sheet(fore, 12, 4, 0.034, 0.3)], lambda co, n: mix(skinc(co, n), EDGE, 0.0), 300))

		def hind(u, v, side=side):
			w = lerp(0.045, 0.06, math.sin(u * math.pi * 0.7))
			return V(side * (0.13 + 0.17 * u), -0.022, 0.32 + 0.16 * u) + V(side * -0.7 * (v - 0.5) * w, 0, (v - 0.5) * 1.5 * w)
		parts.append(P2("LEG_%s" % ("BL" if side < 0 else "BR"), V(side * 0.13, -0.02, 0.32), [sheet(hind, 6, 4, 0.024, 0.3)], skinc, 130))
	return assemble(parts, "stand")


# ----------------------------------------------------------------------------------- dolphin
def dolphin():
	BACK, FLANK, BELLY = (0.36, 0.4, 0.45), (0.56, 0.6, 0.64), (0.88, 0.87, 0.86)
	ks = [(-0.045, -1.2, 0.018, 0.012), (-0.04, -1.16, 0.036, 0.03), (-0.03, -1.06, 0.05, 0.045), (0.0, -0.97, 0.088, 0.095), (0.012, -0.85, 0.135, 0.15), (0.01, -0.6, 0.19, 0.2), (0.0, -0.25, 0.215, 0.235), (0.0, 0.1, 0.19, 0.215), (0.012, 0.45, 0.125, 0.15), (0.02, 0.75, 0.062, 0.095), (0.02, 0.98, 0.028, 0.055), (0.02, 1.12, 0.012, 0.02)]
	body = loft(ks, 34, 20)

	def fin(u, v):
		"""The back fin, leaning back to a hooked tip."""
		return V(0, 0.19 + 0.25 * u, -0.08 + 0.34 * v * (1 - u) ** 1.1 + 0.3 * u ** 1.35 + 0.03 * (v - 0.5) * 2 * (1 - u))

	def skin_(co, n):
		w = noise.noise(co * 3.0) * 0.03
		y = co.y + w - 0.05 * step(0.2, 0.9, co.z)
		c = mix(FLANK, BACK, step(0.0, 0.11, y + 0.02 * math.sin(co.z * 3)))
		return mix(BELLY, c, step(-0.13, -0.055, y))
	piv = V(0, 0, -0.35)
	parts = [P2("HEAVE", piv, [body], skin_, 1700)]
	fins = [sheet(fin, 9, 4, 0.03, 0.3)]
	for s in (-1, 1):
		def pec(u, v, s=s):
			w = lerp(0.085, 0.012, u ** 1.4)
			return V(s * (0.13 + 0.25 * u), -0.13 - 0.15 * u, -0.6 + 0.2 * u ** 1.3) + V(0, 0, (v - 0.4) * 2 * w)
		fins.append(sheet(pec, 7, 3, 0.022, 0.3))

		def fluke(u, v, s=s):
			lead = 1.0 + 0.26 * u ** 1.25
			trail = 1.17 - 0.05 * math.sin(u * math.pi) + 0.115 * u ** 2
			return V(s * 0.33 * u, 0.02, lerp(lead, max(trail, lead + 0.006), v))
		fins.append(sheet(fluke, 8, 4, 0.026, 0.3))
	parts.append(P2("HEAVE2__", piv, fins, lambda co, n: scale3(BACK, 0.92), 620))
	e = eye_pair(piv, (0.118, -0.012, -0.86), 0.013)
	e.name = "HEAVE3__"
	parts.append(e)
	line = [tube([V(s * 0.03, -0.047, -1.17), V(s * 0.054, -0.04, -1.06), V(s * 0.095, -0.045, -0.97), V(s * 0.118, -0.03, -0.92)], [0.003, 0.004, 0.004, 0.001], 5) for s in (-1, 1)]
	parts.append(P2("HEAVE4__", piv, line, lambda co, n: (0.2, 0.2, 0.22), 80))
	return assemble(parts, "stand")


# ----------------------------------------------------------------------------------- eagle ray
def eagle_ray():
	TOP, SPOT, UNDER = (0.25, 0.27, 0.32), (0.82, 0.83, 0.8), (0.92, 0.91, 0.88)

	def skin_(co, n):
		if n.y < -0.1:
			return UNDER
		x, z = abs(co.x) * 15, co.z * 15  # pale spots in crooked rows
		best = 9.0
		for i in (-1, 0, 1):
			for j in (-1, 0, 1):
				cx, cz = math.floor(x) + i, math.floor(z) + j
				q = noise.noise(Vector((cx * 1.7 + 0.3, cz * 2.3 + 0.7, 4.2)))
				r = noise.noise(Vector((cx * 2.9 + 0.1, cz * 1.3 + 0.2, 8.4)))
				best = min(best, ((x - cx - 0.5 - q * 0.7) ** 2 + (z - cz - 0.5 - r * 0.7) ** 2) ** 0.5)
		return mix(TOP, SPOT, step(0.36, 0.2, best) * step(-0.3, -0.12, co.z) * 0.9)
	body = loft([(0.0, -0.46, 0.02, 0.012), (0.004, -0.42, 0.06, 0.034), (0.012, -0.33, 0.085, 0.056), (0.012, -0.2, 0.115, 0.066), (0.008, 0.0, 0.13, 0.062), (0.0, 0.17, 0.08, 0.036), (0.0, 0.29, 0.022, 0.015)], 20, 16, 2.2)
	parts = [P2("BODY", V(0, 0, 0), [body], skin_, 640)]
	half, wrist = 0.72, 0.5
	lead = lambda t: -0.24 + 0.16 * t ** 0.9 + 0.2 * t ** 3
	trail = lambda t: 0.2 - 0.12 * math.sin(min(1, t * 1.05) * math.pi * 0.62) + 0.07 * t ** 3
	for s in (-1, 1):
		sfx = "L" if s < 0 else "R"

		def place(t, c, s=s):
			z = lerp(lead(t), max(trail(t), lead(t) + 0.008), c)
			z = lerp(z, trail(1.0) - 0.005, step(0.9, 1.0, t) * 0.8)
			return V(s * (0.06 + half * t), 0.008 + 0.02 * math.sin(c * math.pi) * (1 - t), z)
		root = V(s * 0.07, 0.008, 0)
		parts.append(P2("WING_" + sfx, root, [sheet(lambda u, v: place(lerp(0, wrist + 0.03, u), v), 9, 9, 0.05, 0.4)], skin_, 420))
		parts.append(P2("WINGTIP_%s__WING_%s" % (sfx, sfx), place(wrist, 0.4), [sheet(lambda u, v: place(lerp(wrist - 0.01, 1.0, u), v), 9, 7, 0.024, 0.4)], skin_, 330))
	parts.append(P2("TAIL", V(0, 0, 0.27), [tube([V(0, 0, 0.25), V(0, 0.002, 0.5), V(0.01, 0.004, 0.8), V(-0.01, 0, 1.15), V(0.015, 0, 1.5)], [0.013, 0.008, 0.006, 0.004, 0.0015], 6)], lambda co, n: TOP, 80))
	parts.append(eye_pair(V(0, 0, 0), (0.079, 0.028, -0.37), 0.012))
	parts[-1].name = "BODY3__"
	return assemble(parts, "stand")


# ----------------------------------------------------------------------------------- reef fish
def reef_fish():
	piv = V(0, 0, -0.04)
	body = loft([(0.0, -0.115, 0.004, 0.006), (0.002, -0.1, 0.012, 0.022), (0.004, -0.065, 0.021, 0.05), (0.002, -0.01, 0.023, 0.062), (0.0, 0.045, 0.015, 0.044), (0.0, 0.08, 0.006, 0.017), (0.0, 0.096, 0.003, 0.013)], 16, 12)

	def c(co, n):
		bar = max(step(0.013, 0.005, abs(co.z + 0.07)), step(0.012, 0.004, abs(co.z - 0.052)) * 0.7)
		b = mix((0.97, 0.96, 0.93), (0.8, 0.8, 0.8), step(0.0, 0.9, n.y))
		return mix(b, (0.2, 0.2, 0.22), bar) + (1.0 - bar,)
	fins = [sheet(lambda u, v: V(0, 0.034 + 0.05 * u * (1 - 0.4 * v), lerp(-0.045, 0.075, v) + 0.025 * u), 3, 6, 0.004, 0.3),
		sheet(lambda u, v: V(0, -0.032 - 0.046 * u, lerp(0.0, 0.07, v) + 0.03 * u), 3, 4, 0.004, 0.3),
		sheet(lambda u, v: V(0, (v - 0.5) * lerp(0.02, 0.095, u), 0.09 + 0.055 * u - 0.022 * u * (1 - abs(v - 0.5) * 2)), 4, 6, 0.004, 0.3)]
	parts = [P2("FLEX", piv, [body], c, 420), P2("FLEX2__", piv, fins, lambda co, n: (0.9, 0.88, 0.82, 1.0), 200)]
	for s in (-1, 1):
		parts.append(P2("FLEX%d__" % (5 + s), piv, [fb.ellipsoid(V(s * 0.0155, 0.012, -0.084), V(0.004, 0.0075, 0.0075), segs=8, rings=6)], lambda co, n: (0.03, 0.03, 0.03), 60, gloss=True))
	return assemble(parts, "stand")


SPECIES["shore_crab"] = crab
SPECIES["sea_turtle"] = sea_turtle
SPECIES["dolphin"] = dolphin
SPECIES["eagle_ray"] = eagle_ray
SPECIES["reef_fish"] = reef_fish

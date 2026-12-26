extends RefCounted
## [rime-bases] The seven Rime bases that used to repeat another base's prefab, each a place of its
## own now. Built into a RimeHubSite by RimeBases.build (same groups, same yard, same kit):
##   hub_coldstore  Cold Store: a long insulated hall with loading doors, ice blocks on the dock, a vent stack
##   hub_mess       Mess Hall: a big hall with a stone chimney, long tables behind the windows, a hotbed garden
##   hub_halt       Ice Road Halt: the old ice road with marker poles, a fuel canopy, a parked road train
##   hub_shaft      North Shaft: a timber headframe, tubs on a short rail, a collapsed winder shed
##   hub_ferry      Ferry Cut: a channel cut through the lake ice, an ice-locked ferry, a slipway
##   hub_weather    Weather Hut: an instrument mast, a radome, a field of screens, a balloon shed
##   hub_bend       Pipe Bend: the heat pipeline's big elbow, a valve house, expansion loops, a gin pole
## Layout is plain site space (x east, z south; RimeHubSite.layout_plain): the yard is the mirrored
## one (variant 1: bench and locker east, bin and bot bay west), the ploughed lanes run south and
## to the east-north-east and west-north-west, and every feature keeps off them.

const R := preload("res://planet/planets/rime/rime_bases.gd")


static func M(k: String) -> String:
	return TideProps.m(null, k)


static func build(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	match s.site_id:
		"hub_coldstore":
			_coldstore(s, a, r, g, f)
		"hub_mess":
			_mess(s, a, r, g, f)
		"hub_halt":
			_halt(s, a, r, g, f)
		"hub_shaft":
			_shaft(s, a, r, g, f)
		"hub_ferry":
			_ferry(s, a, r, g, f)
		"hub_weather":
			_weather(s, a, r, g, f)
		"hub_bend":
			_bend(s, a, r, g, f)


# --- Shared pieces -------------------------------------------------------------------------------

static func _unit(s: RimeHubSite, key: String) -> Mesh:
	var m: Mesh = s._mats.get("_rm_" + key)
	if m:
		return m
	match key:
		"icicle":
			var c := CylinderMesh.new()
			c.top_radius = 0.5
			c.bottom_radius = 0.0
			c.height = 1.0
			c.radial_segments = 5
			c.rings = 1
			m = c
		"box":
			m = BoxMesh.new()
		"ball":
			var sp := SphereMesh.new()
			sp.radius = 1.0
			sp.height = 2.0
			sp.radial_segments = 20
			sp.rings = 10
			m = sp
		"cone":
			var c := CylinderMesh.new()
			c.top_radius = 0.0
			c.bottom_radius = 1.0
			c.height = 1.0
			c.radial_segments = 14
			c.rings = 1
			m = c
		"prism":
			var p := PrismMesh.new()
			p.size = Vector3.ONE
			m = p
	s._mats["_rm_" + key] = m
	return m


## Icicles hanging along the edge p0 -> p1 (site-local), in a group's ice batch.
static func _icicles(s: RimeHubSite, group: String, p0: Vector3, p1: Vector3, n: int, lmin: float, lmax: float) -> void:
	var ic: Mesh = _unit(s, "icicle")
	for k: int in n:
		var q: Vector3 = p0.lerp(p1, (k + s._rng.randf()) / n)
		var ln: float = s._rng.randf_range(lmin, lmax)
		var w: float = s._rng.randf_range(0.14, 0.26) * clampf(ln, 0.6, 1.5)
		s._ice_add(group, ic, Transform3D(Basis.from_scale(Vector3(w, ln, w)), q - Vector3(0, ln * 0.5, 0)), s._ice_mat("clear"))


## A lump of rime frost (half extents scl) at p.
static func _frost(s: RimeHubSite, group: String, p: Vector3, scl: Vector3, k: int = 0, key: String = "frost") -> void:
	s._ice_add(group, s._lumpy(k % 5, 0.3, 1.5), Transform3D(Basis(Vector3.UP, k * 1.3) * Basis.from_scale(scl), p), s._ice_mat(key))


## A snow lump (half extents scl) at p.
static func _snow(s: RimeHubSite, b: KitMesh.Builder, p: Vector3, scl: Vector3, k: int = 0, yaw: float = 0.0) -> void:
	TideProps.add_mesh(b, M("snow"), s._lumpy(k % 5, 0.3, 1.4), Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(scl), p))


## The same lump lying on the ground, in the ground's own snow.
static func _bank(s: RimeHubSite, group: String, p: Vector3, scl: Vector3, k: int = 0, yaw: float = 0.0) -> void:
	s.bank_snow(group, s._lumpy(k % 5, 0.3, 1.4), Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(scl), p))


## A sawn block of clear ice.
static func _block(s: RimeHubSite, group: String, xf: Transform3D, size: Vector3, key: String = "clear") -> void:
	s._ice_add(group, _unit(s, "box"), Transform3D(xf.basis * Basis.from_scale(size), xf.origin), s._ice_mat(key))


## Sawn ice blocks stacked on a pallet at p (on the ground or a deck), nx by nz by ny.
static func _ice_stack(s: RimeHubSite, a: KitMesh.Builder, p: Vector3, yaw: float, nx: int, ny: int, nz: int) -> void:
	var bs := Basis(Vector3.UP, yaw)
	TideProps.box(a, p, bs, Vector3(0, 0.07, 0), Vector3(nx * 1.0 + 0.2, 0.14, nz * 0.66 + 0.2), M("timber"), Vector3.ZERO, 0.02)
	for iy: int in ny:
		for ix: int in nx:
			for iz: int in nz:
				if iy == ny - 1 and ny > 1 and (ix + iz + int(p.x)) % 3 == 0:
					continue  # the top course is part used
				var q := Vector3((ix - (nx - 1) * 0.5) * 1.0, 0.14 + 0.29 + iy * 0.58, (iz - (nz - 1) * 0.5) * 0.66)
				q += Vector3(s._rng.randf_range(-0.03, 0.03), 0, s._rng.randf_range(-0.03, 0.03))
				_block(s, "always", Transform3D(bs * Basis(Vector3.UP, s._rng.randf_range(-0.04, 0.04)), p + bs * q), Vector3(0.94, 0.56, 0.6), "clear" if (ix + iy + iz) % 3 else "ice")
	R.foot(s, p, maxf(nx, nz) * 0.7 + 0.4)


## A pitched roof: a prism (ridge along local x), in paint `key`, with a snow blanket leaving
## the eaves showing. `pos` is the middle of the roof's base.
static func _roof(s: RimeHubSite, a: KitMesh.Builder, o: Vector3, bs: Basis, pos: Vector3, length: float, span: float, rise: float, key: String, snow: float = 0.82) -> void:
	var turn := bs * Basis(Vector3.UP, PI * 0.5)
	TideProps.add_mesh(a, M(key), _unit(s, "prism"), Transform3D(turn * Basis.from_scale(Vector3(span, rise, length)), o + bs * (pos + Vector3(0, rise * 0.5, 0))))
	if snow > 0.0:
		TideProps.add_mesh(a, M("snow"), _unit(s, "prism"), Transform3D(turn * Basis.from_scale(Vector3(span * snow, rise * snow, length - 0.3)), o + bs * (pos + Vector3(0, rise * snow * 0.5 + rise * (1.0 - snow) + 0.16, 0))))


## A gable wall under a _roof (same span and rise), thickness t, at local x.
static func _gable(s: RimeHubSite, a: KitMesh.Builder, o: Vector3, bs: Basis, pos: Vector3, span: float, rise: float, key: String) -> void:
	TideProps.add_mesh(a, M(key), _unit(s, "prism"), Transform3D(bs * Basis(Vector3.UP, PI * 0.5) * Basis.from_scale(Vector3(span, rise, 0.3)), o + bs * (pos + Vector3(0, rise * 0.5, 0))))


## A ring of thin rods (a handwheel, a hoop) round `c`, in the plane across `axis`.
static func _ring(b: KitMesh.Builder, key: String, c: Vector3, axis: Vector3, rad: float, thick: float, n: int = 12, spokes: int = 0) -> void:
	var u: Vector3 = axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v: Vector3 = axis.cross(u).normalized()
	for k: int in n:
		var a0: float = TAU * k / n
		var a1: float = TAU * (k + 1) / n
		b.rod(key, c + (u * cos(a0) + v * sin(a0)) * rad, c + (u * cos(a1) + v * sin(a1)) * rad, thick, 5)
	for k: int in spokes:
		var a0: float = TAU * k / spokes
		b.rod(key, c, c + (u * cos(a0) + v * sin(a0)) * rad, thick * 0.8, 4)


## A stack of logs or pipes lying along local x: rows of n, n-1, ... (a pyramid).
static func _pile(s: RimeHubSite, a: KitMesh.Builder, p: Vector3, yaw: float, n: int, rad: float, ln: float, key: String, key2: String = "") -> void:
	var bs := Basis(Vector3.UP, yaw)
	var row: int = 0
	while n - row > 0 and row < 3:
		for k: int in n - row:
			var q := Vector3(s._rng.randf_range(-0.12, 0.12), rad + row * rad * 1.74, (k - (n - row - 1) * 0.5) * rad * 2.02)
			TideProps.pipe(a, p, bs, q - Vector3(ln * 0.5, 0, 0), q + Vector3(ln * 0.5, 0, 0), rad, M(key2 if key2 != "" and (k + row) % 3 == 0 else key), 10 if rad > 0.3 else 7)
		row += 1
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, p, bs, Vector3(sd * ln * 0.3, 0.06, 0), Vector3(0.2, 0.12, n * rad * 2.1 + 0.4), M("timber2"), Vector3.ZERO, 0.02)
	_snow(s, a, p + Vector3(0, rad * 2.0 + (mini(n, 3) - 1) * rad * 1.74 - 0.05, 0), Vector3(ln * 0.36, 0.14, rad * 1.3), n, yaw)
	TideProps.solid_box(s._groups["always"], p, bs, Vector3(0, rad * 2.0, 0), Vector3(ln, rad * 4.0, n * rad * 2.0))
	R.foot(s, p, maxf(ln * 0.55, n * rad))


## A plain timber table with two benches (a mess table, a picnic table), top at h.
static func _table(a: KitMesh.Builder, o: Vector3, bs: Basis, pos: Vector3, ln: float, key: String = "timber") -> void:
	TideProps.box(a, o, bs, pos + Vector3(0, 0.74, 0), Vector3(ln, 0.07, 0.8), M(key), Vector3.ZERO, 0.02)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, o, bs, pos + Vector3(0, 0.44, sd * 0.72), Vector3(ln, 0.06, 0.3), M(key), Vector3.ZERO, 0.02)
		for ex: float in [-1.0, 1.0]:
			TideProps.box(a, o, bs, pos + Vector3(ex * (ln * 0.5 - 0.3), 0.37, sd * 0.3), Vector3(0.09, 0.74, 0.09), M("timber2"), Vector3.ZERO, 0.01)
			TideProps.box(a, o, bs, pos + Vector3(ex * (ln * 0.5 - 0.3), 0.21, sd * 0.72), Vector3(0.08, 0.42, 0.26), M("timber2"), Vector3.ZERO, 0.01)


## An H-frame trestle carrying a pipe whose middle is at `top` (site-local), across `dir`.
static func _trestle(s: RimeHubSite, a: KitMesh.Builder, top: Vector3, dir: Vector3, rad: float, collide: bool = true) -> void:
	var side: Vector3 = dir.cross(Vector3.UP).normalized()
	var gy: float = s.ground_y(top.x, top.z)
	var y: float = top.y - rad - 0.12
	for sd: float in [-1.0, 1.0]:
		var ft: Vector3 = Vector3(top.x, gy - 0.3, top.z) + side * sd * (rad + 0.75)
		a.rod(M("steel"), ft, Vector3(top.x, y, top.z) + side * sd * (rad + 0.2), 0.11, 6)
		TideProps.box(a, Vector3(ft.x, gy + 0.12, ft.z), Basis(), Vector3.ZERO, Vector3(0.6, 0.3, 0.6), M("concrete"), Vector3.ZERO, 0.04)
	a.rod(M("steel"), Vector3(top.x, y, top.z) - side * (rad + 0.5), Vector3(top.x, y, top.z) + side * (rad + 0.5), 0.12, 6)
	a.rod(M("steel"), Vector3(top.x, gy + 0.5, top.z) - side * (rad + 0.7), Vector3(top.x, y - 0.2, top.z) + side * (rad + 0.25), 0.05, 4)
	if collide:
		for sd: float in [-1.0, 1.0]:
			TideProps.solid_cyl(s._groups["always"], Vector3(top.x, gy, top.z) + side * sd * (rad + 0.6), Basis(), Vector3.ZERO, Vector3(0, 2.0, 0), 0.3)


## A marker pole: timber, an orange top band, a reflector.
static func _marker(s: RimeHubSite, a: KitMesh.Builder, g: KitMesh.Builder, p: Vector3, h: float, lean: Vector3 = Vector3.ZERO, lit: bool = false) -> void:
	p.y = s.ground_y(p.x, p.z)
	var top: Vector3 = p + Vector3(0, h, 0) + lean
	a.rod(M("timber2"), p - Vector3(0, 0.3, 0), top, 0.055, 6)
	a.rod(M("orange"), p.lerp(top, 0.8), p.lerp(top, 0.97), 0.075, 6)
	a.rod(M("cream"), p.lerp(top, 0.7), p.lerp(top, 0.76), 0.07, 6)
	if lit:
		g.rod(M("lamp_warm"), top, top + Vector3(0, 0.14, 0), 0.07, 6)


# --- Cold Store ----------------------------------------------------------------------------------

## The long insulated hall north of the yard on its loading dock: four sectional doors under a
## canopy (frost-sealed, then one rolled up on a lit bay), sawn ice blocks on pallets, the
## refrigeration plant on its east end with the Store Stack, an ice-saw shed and an office.
static func _coldstore(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	var o: Vector3 = R.G(s, -1.0, -22.5)
	var bs := Basis()
	var w: float = 24.0
	var d: float = 7.6
	var h: float = 5.2
	var body: String = M("#d5dde1")
	var trim: String = M("#3d5a73")
	var fz: float = d * 0.5
	TideProps.box(a, o, bs, Vector3(0, 0.2, 1.4), Vector3(w + 0.8, 1.6, d + 3.4), M("concrete"), Vector3.ZERO, 0.08)
	TideProps.box(a, o, bs, Vector3(0, 1.01, fz + 2.95), Vector3(w + 0.8, 0.04, 0.22), "hazard", Vector3.ZERO, 0.01)
	TideProps.box(a, o, bs, Vector3(0, 1.0 + h * 0.5, 0), Vector3(w, h, d), body, Vector3.ZERO, 0.06)
	TideProps.box(a, o, bs, Vector3(0, 1.35, 0), Vector3(w + 0.08, 0.7, d + 0.08), trim, Vector3.ZERO, 0.03)
	TideProps.ribs(a, o, bs, Vector3(-w * 0.5 + 0.5, 1.7 + (h - 0.7) * 0.5, fz), Vector3(w * 0.5 - 0.5, 1.7 + (h - 0.7) * 0.5, fz), 20, h - 0.9, Vector3(0, 0, 1), body)
	for sd: float in [-1.0, 1.0]:
		TideProps.ribs(a, o, bs, Vector3(sd * w * 0.5, 1.7 + (h - 0.7) * 0.5, -fz + 0.5), Vector3(sd * w * 0.5, 1.7 + (h - 0.7) * 0.5, fz - 0.5), 6, h - 0.9, Vector3(sd, 0, 0), body)
		# The low double-pitch roof and its snow.
		TideProps.box(a, o, bs, Vector3(0, 1.0 + h + 0.32, sd * (d * 0.25 + 0.1)), Vector3(w + 0.7, 0.2, d * 0.5 + 0.5), trim, Vector3(sd * 8.0, 0, 0), 0.05)
		TideProps.box(a, o, bs, Vector3(0, 1.0 + h + 0.52, sd * (d * 0.25 + 0.05)), Vector3(w + 0.5, 0.26, d * 0.5 + 0.2), M("snow"), Vector3(sd * 8.0, 0, 0), 0.1)
	TideProps.box(a, o, bs, Vector3(0, 1.0 + h + 0.1, 0), Vector3(w, 0.3, d), body, Vector3.ZERO, 0.02)
	# Four loading doors: a dark frame, a ribbed sectional door, bumpers, a bay number.
	var doors: Array[float] = [-9.0, -3.0, 3.0, 9.0]
	for i: int in doors.size():
		var x: float = doors[i]
		TideProps.box(a, o, bs, Vector3(x, 2.85, fz + 0.03), Vector3(3.5, 3.7, 0.16), trim, Vector3.ZERO, 0.04)
		var open: bool = i == 1
		var dr: KitMesh.Builder = r if open else a
		TideProps.box(dr, o, bs, Vector3(x, 2.7, fz + 0.12), Vector3(3.0, 3.36, 0.1), M("#aebcc4"), Vector3.ZERO, 0.02)
		for k: int in 5:
			TideProps.box(dr, o, bs, Vector3(x, 1.4 + k * 0.66, fz + 0.18), Vector3(2.9, 0.05, 0.03), M("#8797a1"), Vector3.ZERO, 0.0)
		if open:
			# Restored: the bay stands open on a lit store, blocks inside.
			TideProps.box(g, o, bs, Vector3(x, 2.7, fz + 0.115), Vector3(3.0, 3.36, 0.08), M("#1b2329"), Vector3.ZERO, 0.0)
			TideProps.box(g, o, bs, Vector3(x, 4.2, fz + 0.17), Vector3(3.0, 0.45, 0.16), M("#aebcc4"), Vector3.ZERO, 0.03)
			TideProps.box(g, o, bs, Vector3(x, 3.9, fz + 0.2), Vector3(2.4, 0.07, 0.05), M("lamp_warm"), Vector3.ZERO, 0.0)
			R._light(g, o + Vector3(x, 3.2, fz + 1.4), 7.0, 1.5)
			for k: int in 5:
				_block(s, "green", Transform3D(Basis(Vector3.UP, 0.03 * k), o + Vector3(x - 0.95 + (k % 3) * 0.97, 1.3 + (k / 3) * 0.58, fz + 0.5)), Vector3(0.94, 0.56, 0.6), "clear")
		for sd: float in [-1.0, 1.0]:
			TideProps.box(a, o, bs, Vector3(x + sd * 1.3, 1.25, fz + 0.2), Vector3(0.3, 0.5, 0.2), M("dark_rubber"), Vector3.ZERO, 0.04)
		TideProps.decal(a, o, bs, Vector3(x, 4.95, fz + 0.12), Vector3.BACK, 0.6, 0.6, "num_0%d" % (i + 1))
		TideProps.lamp(a, g, o, bs, Vector3(x + 1.9, 4.6, fz + 0.1), Vector3.BACK, M("steel"), M("lamp_warm"))
		# Frost sealing the doors shut, drift on the dock (ruin).
		_snow(s, r, o + Vector3(x + (i - 1.5) * 0.3, 1.1, fz + 0.7), Vector3(1.8, 0.45, 0.7), i)
		_frost(s, "ruin", o + Vector3(x - 0.7, 2.6 + (i % 2) * 0.5, fz + 0.16), Vector3(0.8, 1.1, 0.07), i + 2)
		_frost(s, "ruin", o + Vector3(x + 0.8, 1.9, fz + 0.16), Vector3(0.6, 0.7, 0.06), i)
	# Canopy over the dock on five posts, snow on it, icicles off its edge when ruined.
	var cy: float = 5.55
	TideProps.box(a, o, bs, Vector3(0, cy, fz + 1.55), Vector3(w + 0.4, 0.2, 3.3), trim, Vector3(4.0, 0, 0), 0.05)
	TideProps.box(a, o, bs, Vector3(0, cy + 0.2, fz + 1.5), Vector3(w + 0.1, 0.22, 3.0), M("snow"), Vector3(4.0, 0, 0), 0.1)
	for k: int in 5:
		var x: float = -w * 0.5 + 0.2 + k * (w - 0.4) / 4.0
		TideProps.pipe(a, o, bs, Vector3(x, 1.0, fz + 2.9), Vector3(x, cy - 0.15, fz + 2.9), 0.09, M("steel"), 8)
		TideProps.solid_cyl(s._groups["always"], o, bs, Vector3(x, 1.0, fz + 2.9), Vector3(x, cy, fz + 2.9), 0.15)
	_icicles(s, "ruin", o + Vector3(-w * 0.5, cy - 0.22, fz + 3.15), o + Vector3(w * 0.5, cy - 0.22, fz + 3.15), 30, 0.4, 1.5)
	_icicles(s, "always", o + Vector3(-w * 0.5, cy - 0.22, fz + 3.15), o + Vector3(w * 0.5, cy - 0.22, fz + 3.15), 8, 0.2, 0.5)
	# Steps up to the dock at both ends.
	for sd: float in [-1.0, 1.0]:
		for k: int in 4:
			TideProps.box(a, o, bs, Vector3(sd * (w * 0.5 - 1.2), 0.125 + k * 0.25, fz + 3.3 + (3 - k) * 0.32), Vector3(1.8, 0.25, 0.34), M("steel"), Vector3.ZERO, 0.02)
	# Blocks and crates on the dock.
	_ice_stack(s, a, o + Vector3(-6.0, 1.0, fz + 1.5), 0.05, 2, 3, 2)
	_ice_stack(s, a, o + Vector3(6.2, 1.0, fz + 1.6), -0.08, 3, 2, 2)
	_ice_stack(s, a, o + Vector3(0.2, 1.0, fz + 1.9), 0.3, 1, 2, 2)
	KitProps.crate_stack(g, Transform3D(Basis(Vector3.UP, 0.4), o + Vector3(-10.6, 1.0, fz + 1.6)), 4, "restored")
	TideProps.solid_box(s._groups["always"], o, bs, Vector3(0, 3.2, 0), Vector3(w, 6.4, d))
	TideProps.solid_box(s._groups["always"], o, bs, Vector3(0, 0.5, fz + 1.5), Vector3(w + 0.8, 1.0, 3.2))
	R.foot(s, o, 13.5)
	R.foot(s, o + Vector3(-7.0, 0, 3.0), 8.0)
	R.foot(s, o + Vector3(7.0, 0, 3.0), 8.0)
	# The refrigeration plant on the east end: two condensers with fans, pipes into the hall.
	var pp: Vector3 = o + Vector3(w * 0.5 + 2.6, 0.0, -0.6)
	TideProps.box(a, pp, bs, Vector3(0, 0.2, 0), Vector3(4.4, 1.0, 6.4), M("concrete"), Vector3.ZERO, 0.06)
	for k: int in 2:
		var cz: float = -1.5 + k * 3.0
		TideProps.box(a, pp, bs, Vector3(0, 1.6, cz), Vector3(3.0, 1.8, 2.4), M("#6d7d86"), Vector3.ZERO, 0.08)
		TideProps.vent(a, pp, bs, Vector3(0, 1.6, cz + 1.21), 2.2, 1.0, Vector3.BACK, M("steel"))
		TideProps.pipe(a, pp, bs, Vector3(0, 2.5, cz), Vector3(0, 2.62, cz), 0.95, M("dark"), 18)
		TideProps.pipe(a, pp, bs, Vector3(0, 2.6, cz), Vector3(0, 2.7, cz), 1.02, M("steel"), 18)
		TideProps.pipe(a, pp, bs, Vector3(-1.5, 2.0, cz), Vector3(-2.7, 2.0, cz), 0.14, M("orange"), 8)
		_snow(s, r, pp + Vector3(0.2, 2.8, cz), Vector3(1.2, 0.3, 1.0), k)
	TideProps.solid_box(s._groups["always"], pp, bs, Vector3(0, 1.4, 0), Vector3(4.4, 2.8, 6.4))
	R.foot(s, pp, 4.0)
	# The Store Stack: an insulated vent flue in a lattice frame, a gallery, a cowl and a beacon.
	var st: Vector3 = R.G(s, 16.0, -17.0)
	var sh: float = 15.5
	TideProps.box(a, st, bs, Vector3(0, 0.3, 0), Vector3(3.4, 1.0, 3.4), M("concrete"), Vector3.ZERO, 0.08)
	TideProps.pipe(a, st, bs, Vector3(0, 0.8, 0), Vector3(0, sh, 0), 0.5, body, 16)
	for k: int in 4:
		TideProps.pipe(a, st, bs, Vector3(0, 3.0 + k * 3.4, 0), Vector3(0, 3.4 + k * 3.4, 0), 0.56, trim, 16)
	TideProps.tower(a, st, bs, Vector3.ZERO, 0.8, 11.0, 1.5, 0.95, 4, trim, 0.1, 2.55, PI * 0.25)
	TideProps.box(a, st, bs, Vector3(0, 11.05, 0), Vector3(2.6, 0.12, 2.6), M("steel"), Vector3.ZERO, 0.03)
	TideProps.rail(a, st, bs, [Vector3(-1.3, 11.1, -1.3), Vector3(1.3, 11.1, -1.3), Vector3(1.3, 11.1, 1.3), Vector3(-1.3, 11.1, 1.3), Vector3(-1.3, 11.1, -1.3)] as Array[Vector3], 0.9, M("steel"))
	TideProps.ladder(a, st, bs, Vector3(0, 0.8, 1.0), Vector3(0, 11.0, 0.72), 0.5, Vector3(0, 0, 1), M("steel"))
	TideProps.pipe(a, st, bs, Vector3(0, sh, 0), Vector3(0, sh + 0.5, 0), 0.78, M("dark"), 16)
	TideProps.add_mesh(a, M("dark"), _unit(s, "cone"), Transform3D(Basis.from_scale(Vector3(0.95, 0.6, 0.95)), st + Vector3(0, sh + 1.0, 0)))
	TideProps.pipe(a, pp, bs, Vector3(1.0, 2.2, 1.6), Vector3(1.0, 2.2, 4.6), 0.2, M("orange"), 8)
	TideProps.pipe(g, st, bs, Vector3(0, sh + 1.3, 0), Vector3(0, sh + 1.55, 0), 0.14, M("lamp_red"), 8)
	TideProps.lamp(a, g, st, bs, Vector3(0, 10.6, 1.35), Vector3.BACK, M("steel"), M("lamp_warm"))
	s._steam_at(st + Vector3(0, sh + 1.4, 0), 0.4)
	# Ruin: rime clinging to the flue, long icicles off the gallery, the cowl's frost cap.
	for k: int in 4:
		_frost(s, "ruin", st + Vector3(-0.42, 4.2 + k * 3.0, 0.25), Vector3(0.36, 1.0, 0.42), k)
	_snow(s, r, st + Vector3(0, sh + 1.25, 0), Vector3(0.8, 0.3, 0.8), 2)
	_icicles(s, "ruin", st + Vector3(-1.3, 11.0, 1.3), st + Vector3(1.3, 11.0, 1.3), 7, 0.8, 2.6)
	_icicles(s, "ruin", st + Vector3(-1.3, 11.0, -1.3), st + Vector3(-1.3, 11.0, 1.3), 6, 0.6, 2.2)
	TideProps.pipe(f, st, bs, Vector3(0, 11.3, 0), Vector3(0, 11.42, 0), 0.6, M("lamp_cool"), 16)
	TideProps.solid_cyl(s._groups["always"], st, Basis(), Vector3.ZERO, Vector3(0, 11.0, 0), 1.6)
	R.foot(s, st, 2.6)
	s.mark_landmark("smokestack", st, sh + 1.5, 3.6)
	# East: the ice-saw shed, pallets of blocks waiting, a block sledge.
	R._shed(s, a, g, f, 18.5, 4.5, -PI * 0.5, Vector3(5.0, 3.0, 4.0), "#59707f", "cream")
	_ice_stack(s, a, R.G(s, 14.6, 9.8), 0.2, 2, 3, 2)
	_ice_stack(s, a, R.G(s, 18.2, 10.6), -0.3, 3, 2, 2)
	_ice_stack(s, a, R.G(s, 15.8, 13.2), 1.2, 2, 1, 2)
	TideProps.solid_box(s._groups["always"], R.G(s, 16.4, 10.4), Basis(), Vector3(0, 0.9, 0), Vector3(5.6, 1.8, 3.2))
	TideProps.solid_box(s._groups["always"], R.G(s, 15.8, 13.2), Basis(Vector3.UP, 1.2), Vector3(0, 0.36, 0), Vector3(2.0, 0.72, 1.4))
	# The saw table outside the shed: a long bench with a big circular blade.
	var sw: Vector3 = R.G(s, 13.6, 3.4)
	TideProps.box(a, sw, bs, Vector3(0, 0.8, 0), Vector3(1.2, 0.12, 3.4), M("steel"), Vector3.ZERO, 0.03)
	for k: int in 4:
		TideProps.box(a, sw, bs, Vector3(-0.5 + (k % 2) * 1.0, 0.38, -1.5 + (k / 2) * 3.0), Vector3(0.1, 0.78, 0.1), M("steel"), Vector3.ZERO, 0.01)
	TideProps.pipe(a, sw, bs, Vector3(-0.02, 0.9, 0.3), Vector3(0.02, 0.9, 0.3), 0.55, M("steel"), 20)
	TideProps.box(a, sw, bs, Vector3(0.35, 1.25, 0.3), Vector3(0.3, 0.7, 1.3), M("orange"), Vector3.ZERO, 0.08)
	_block(s, "always", Transform3D(Basis(), sw + Vector3(0, 1.15, -1.0)), Vector3(0.94, 0.56, 0.6))
	TideProps.solid_box(s._groups["always"], sw, bs, Vector3(0, 0.6, 0), Vector3(1.2, 1.2, 3.4))
	R.foot(s, sw, 2.0)
	# West: the store office, a crate sledge, drums.
	R._cab(s, a, g, f, -17.5, 5.5, PI * 0.5, Vector3(6.2, 2.7, 3.4), "#3d5a73")
	R._sledge(s, a, -14.0, 12.2, 0.9, 4.2, "")
	R._drums(s, a, r, -18.5, 12.5, 4, "teal")
	# Ruin: a drift half way up the hall's west end, a split pallet of blocks on the yard's edge.
	_bank(s, "ruin", o + Vector3(-w * 0.5 - 0.5, 0.6, 0.5), Vector3(2.6, 1.6, 3.8), 1)
	for k: int in 5:
		var q: Vector3 = R.G(s, 10.5 + (k % 3) * 0.9, -13.6 + (k / 3) * 0.8)
		_block(s, "ruin", Transform3D(Basis.from_euler(Vector3(s._rng.randf_range(-0.5, 0.5), s._rng.randf() * TAU, s._rng.randf_range(-0.4, 0.4))), q + Vector3(0, 0.22, 0)), Vector3(0.94, 0.56, 0.6), "ice")
	TideProps.box(f, o, bs, Vector3(0, 1.0 + h + 0.3, fz + 0.2), Vector3(w + 0.2, 0.08, 0.05), M("lamp_cool"), Vector3.ZERO, 0.01)


# --- Mess Hall -----------------------------------------------------------------------------------

## The communal hall north of the yard: a timber hall under a steep snow roof with a stone
## chimney on its west gable, a glazed front (frosted and boarded, then clear on long laid
## tables), a porch; the Hall Tank on its timber tower, the kitchen garden's hotbeds, a woodpile.
static func _mess(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	var o: Vector3 = R.G(s, 0.0, -21.5)
	var bs := Basis()
	var w: float = 17.0
	var d: float = 8.4
	var y0: float = 0.5
	var wh: float = 3.6
	var wall: String = M("#8a3a2c")
	var trim: String = M("cream")
	var stone: String = M("#7b756c")
	var fz: float = d * 0.5
	TideProps.box(a, o, bs, Vector3(0, 0.0, 0), Vector3(w + 0.7, 1.0, d + 0.7), stone, Vector3.ZERO, 0.08)
	TideProps.box(a, o, bs, Vector3(0, y0 + 0.03, 0), Vector3(w - 0.3, 0.06, d - 0.3), M("timber"), Vector3.ZERO, 0.0)
	TideProps.box(a, o, bs, Vector3(0, y0 + wh * 0.5, -fz + 0.15), Vector3(w, wh, 0.3), wall, Vector3.ZERO, 0.03)
	TideProps.box(a, o, bs, Vector3(0, y0 + wh * 0.5, -fz + 0.32), Vector3(w - 0.6, wh - 0.1, 0.04), M("#d9c9a8"), Vector3.ZERO, 0.0)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, o, bs, Vector3(sd * (w * 0.5 - 0.15), y0 + wh * 0.5, 0), Vector3(0.3, wh, d), wall, Vector3.ZERO, 0.03)
		_gable(s, a, o, bs, Vector3(sd * (w * 0.5 - 0.15), y0 + wh, 0), d + 0.1, 3.3, "#8a3a2c")
		TideProps.box(a, o, bs, Vector3(sd * (w * 0.5 + 0.01), y0 + wh + 1.3, 0), Vector3(0.06, 1.1, 1.0), M("glass"), Vector3.ZERO, 0.01)
		TideProps.box(g, o, bs, Vector3(sd * (w * 0.5 + 0.03), y0 + wh + 1.3, 0), Vector3(0.05, 0.95, 0.85), M("glass_lit"), Vector3.ZERO, 0.0)
	# The glazed front: sill and header bands, posts between seven bays, the door in the middle.
	TideProps.box(a, o, bs, Vector3(0, y0 + 0.5, fz - 0.15), Vector3(w, 1.0, 0.3), wall, Vector3.ZERO, 0.03)
	TideProps.box(a, o, bs, Vector3(0, y0 + wh - 0.3, fz - 0.15), Vector3(w, 0.6, 0.3), wall, Vector3.ZERO, 0.03)
	TideProps.box(a, o, bs, Vector3(0, y0 + 1.02, fz + 0.03), Vector3(w, 0.08, 0.14), trim, Vector3.ZERO, 0.02)
	var bay: float = (w - 0.4) / 7.0
	for k: int in 8:
		var x: float = -w * 0.5 + 0.2 + k * bay
		TideProps.box(a, o, bs, Vector3(x, y0 + wh * 0.5, fz - 0.15), Vector3(0.4, wh, 0.34), trim if k % 7 else wall, Vector3.ZERO, 0.03)
	for k: int in 7:
		var x: float = -w * 0.5 + 0.2 + (k + 0.5) * bay
		if k == 3:
			# The door: two leaves, a step, a porch roof on posts, a lamp.
			TideProps.box(a, o, bs, Vector3(x, y0 + 1.5, fz - 0.12), Vector3(bay - 0.4, 3.0, 0.12), M("timber2"), Vector3.ZERO, 0.03)
			TideProps.box(a, o, bs, Vector3(x, y0 + 1.5, fz - 0.05), Vector3(0.05, 2.9, 0.04), M("dark"), Vector3.ZERO, 0.0)
			for sd: float in [-1.0, 1.0]:
				TideProps.box(a, o, bs, Vector3(x + sd * 0.45, y0 + 2.1, fz - 0.05), Vector3(0.5, 0.9, 0.03), M("glass"), Vector3.ZERO, 0.0)
				TideProps.box(g, o, bs, Vector3(x + sd * 0.45, y0 + 2.1, fz - 0.03), Vector3(0.42, 0.8, 0.02), M("glass_lit"), Vector3.ZERO, 0.0)
				TideProps.pipe(a, o, bs, Vector3(x + sd * 1.5, -0.3, fz + 2.2), Vector3(x + sd * 1.5, y0 + 3.0, fz + 2.2), 0.09, M("timber2"), 6)
				TideProps.solid_cyl(s._groups["always"], o, bs, Vector3(x + sd * 1.5, 0, fz + 2.2), Vector3(x + sd * 1.5, 3.4, fz + 2.2), 0.15)
			TideProps.box(a, o, bs, Vector3(x, 0.2, fz + 1.2), Vector3(3.4, 0.6, 2.2), stone, Vector3.ZERO, 0.05)
			TideProps.box(a, o, bs, Vector3(x, 0.05, fz + 2.6), Vector3(2.6, 0.3, 0.7), stone, Vector3.ZERO, 0.04)
			_roof(s, a, o, bs * Basis(Vector3.UP, PI * 0.5), Vector3(-(fz + 1.2), y0 + 3.0, x), 2.6, 3.6, 1.1, "#4c4039")
			TideProps.lamp(a, g, o, bs, Vector3(x, y0 + 3.2, fz + 0.1), Vector3.BACK, M("steel"), M("lamp_warm"))
			continue
		# A window bay: mullions always; frosted panes and boards when ruined; clear when restored.
		TideProps.box(a, o, bs, Vector3(x, y0 + 2.1, fz - 0.15), Vector3(0.07, 2.2, 0.1), trim, Vector3.ZERO, 0.0)
		TideProps.box(a, o, bs, Vector3(x, y0 + 2.3, fz - 0.15), Vector3(bay - 0.4, 0.07, 0.1), trim, Vector3.ZERO, 0.0)
		TideProps.box(r, o, bs, Vector3(x, y0 + 2.1, fz - 0.2), Vector3(bay - 0.4, 2.2, 0.04), M("glass"), Vector3.ZERO, 0.0)
		_frost(s, "ruin", o + Vector3(x + (k % 3 - 1) * 0.3, y0 + 1.5 + (k % 2) * 0.5, fz - 0.1), Vector3(0.8, 0.7, 0.07), k)
		if k == 1 or k == 5:
			for j: int in 3:
				TideProps.box(r, o, bs, Vector3(x, y0 + 1.5 + j * 0.6, fz + 0.04), Vector3(bay - 0.1, 0.24, 0.05), M("timber"), Vector3(0, 0, -5.0 + j * 6.0), 0.01)
	_icicles(s, "ruin", o + Vector3(-w * 0.5, y0 + wh + 0.05, fz + 0.6), o + Vector3(w * 0.5, y0 + wh + 0.05, fz + 0.6), 22, 0.3, 1.2)
	# Inside: four long tables with benches, laid and lamp-lit when restored.
	for k: int in 4:
		var tp := Vector3((-1.0 if k % 2 == 0 else 1.0) * 4.6, y0 + 0.06, 1.9 if k < 2 else -1.3)
		_table(a, o, bs, tp, 6.2)
		for j: int in 5:
			TideProps.pipe(g, o, bs, tp + Vector3(-2.4 + j * 1.2, 0.78, 0.12 * (j % 2)), tp + Vector3(-2.4 + j * 1.2, 0.86, 0.12 * (j % 2)), 0.13, M("cream" if j % 2 else "#c96a3a"), 8)
		for j: int in 2:
			var lp: Vector3 = tp + Vector3(-1.6 + j * 3.2, 2.5, 0)
			a.rod(M("dark"), o + lp, o + lp + Vector3(0, 0.9, 0), 0.015, 3)
			TideProps.pipe(a, o, bs, lp, lp + Vector3(0, 0.16, 0), 0.2, M("dark"), 8)
			TideProps.pipe(g, o, bs, lp + Vector3(0, -0.06, 0), lp, 0.14, M("lamp_warm"), 8)
	R._light(g, o + Vector3(-4.6, 2.6, 0.6), 9.0, 1.8)
	R._light(g, o + Vector3(4.6, 2.6, 0.6), 9.0, 1.8)
	# The serving hatch and stove at the back, seen from the yard through the glass.
	TideProps.box(a, o, bs, Vector3(5.5, y0 + 0.6, -fz + 0.8), Vector3(3.6, 1.1, 0.8), M("steel"), Vector3.ZERO, 0.04)
	TideProps.box(a, o, bs, Vector3(-5.8, y0 + 0.8, -fz + 0.8), Vector3(1.3, 1.5, 0.9), M("dark"), Vector3.ZERO, 0.06)
	TideProps.box(g, o, bs, Vector3(-5.8, y0 + 0.65, -fz + 1.26), Vector3(0.6, 0.35, 0.02), M("lamp_warm"), Vector3.ZERO, 0.0)
	# The roof, and the stone chimney on the west gable with two pots.
	_roof(s, a, o, bs, Vector3(0, y0 + wh, 0), w + 1.2, d + 1.4, 3.75, "#4c4039")
	var ch := Vector3(-w * 0.5 - 0.75, 0, -1.2)
	TideProps.box(a, o, bs, ch + Vector3(0, 1.6, 0), Vector3(2.2, 4.2, 2.0), stone, Vector3.ZERO, 0.1)
	TideProps.box(a, o, bs, ch + Vector3(0.2, 6.3, 0), Vector3(1.5, 5.6, 1.4), stone, Vector3.ZERO, 0.08)
	TideProps.box(a, o, bs, ch + Vector3(0.2, 9.2, 0), Vector3(1.8, 0.3, 1.7), M("#5f5a53"), Vector3.ZERO, 0.05)
	for sd: float in [-1.0, 1.0]:
		TideProps.pipe(a, o, bs, ch + Vector3(0.2, 9.3, sd * 0.35), ch + Vector3(0.2, 10.0, sd * 0.35), 0.2, M("#9a5a3c"), 10)
	_snow(s, r, o + ch + Vector3(0.2, 9.5, 0), Vector3(0.9, 0.35, 0.8), 2)
	_snow(s, a, o + ch + Vector3(-0.2, 3.75, 0), Vector3(1.0, 0.25, 0.9), 3)
	s._steam_at(o + ch + Vector3(0.2, 10.2, 0), 0.4)
	TideProps.solid_box(s._groups["always"], o, bs, Vector3(0, 2.4, 0), Vector3(w, 4.8, d))
	TideProps.solid_box(s._groups["always"], o, bs, ch + Vector3(0, 2.5, 0), Vector3(2.2, 5.0, 2.0))
	TideProps.solid_box(s._groups["always"], o, bs, Vector3(0, 0.3, fz + 1.2), Vector3(3.4, 0.6, 2.2))
	R.foot(s, o, 10.5)
	R.foot(s, o + Vector3(-5.5, 0, 0), 7.0)
	R.foot(s, o + Vector3(5.5, 0, 0), 7.0)
	# Lantern strings from the eaves out to two poles on the yard's edge.
	for sd: float in [-1.0, 1.0]:
		var pl: Vector3 = R.G(s, sd * 9.5, -13.2)
		TideProps.pipe(a, pl, bs, Vector3(0, -0.2, 0), Vector3(0, 4.0, 0), 0.08, M("timber2"), 6)
		TideProps.solid_cyl(s._groups["always"], pl, bs, Vector3.ZERO, Vector3(0, 4.0, 0), 0.15)
		R._string(s, a, g, o + Vector3(sd * 6.0, y0 + wh + 0.1, fz + 0.7), pl + Vector3(0, 3.9, 0), 9, 0.6)
		R.foot(s, pl, 0.6)
	# The Hall Tank: a stave tank with a cone roof on a braced timber tower.
	var tk: Vector3 = R.G(s, 14.0, -15.5)
	var th: float = 8.0
	for c: int in 4:
		var ang: float = TAU * c / 4.0 + PI * 0.25
		var dir := Vector3(cos(ang), 0, sin(ang))
		a.rod(M("timber2"), tk + dir * 2.5 + Vector3(0, -0.3, 0), tk + dir * 1.75 + Vector3(0, th, 0), 0.16, 6)
		var a1: float = ang + TAU / 4.0
		var d1 := Vector3(cos(a1), 0, sin(a1))
		for k: int in 3:
			var ya: float = 0.6 + k * 2.45
			var yb: float = ya + 2.45
			var ra: float = lerpf(2.5, 1.75, ya / th)
			var rb: float = lerpf(2.5, 1.75, yb / th)
			a.rod(M("timber"), tk + dir * ra + Vector3(0, ya, 0), tk + d1 * rb + Vector3(0, yb, 0), 0.07, 4)
			a.rod(M("timber"), tk + dir * rb + Vector3(0, yb, 0), tk + d1 * rb + Vector3(0, yb, 0), 0.08, 4)
	TideProps.pipe(a, tk, bs, Vector3(0, th, 0), Vector3(0, th + 0.22, 0), 2.75, M("timber"), 16)
	TideProps.pipe(a, tk, bs, Vector3(0, th + 0.22, 0), Vector3(0, th + 3.6, 0), 2.2, M("#8b6a48"), 20)
	for k: int in 4:
		TideProps.pipe(a, tk, bs, Vector3(0, th + 0.5 + k * 0.95, 0), Vector3(0, th + 0.6 + k * 0.95, 0), 2.24, M("steel"), 20)
	TideProps.add_mesh(a, M("#4c4039"), _unit(s, "cone"), Transform3D(Basis.from_scale(Vector3(2.5, 1.5, 2.5)), tk + Vector3(0, th + 3.6 + 0.75, 0)))
	TideProps.add_mesh(a, M("snow"), _unit(s, "cone"), Transform3D(Basis.from_scale(Vector3(2.0, 1.25, 2.0)), tk + Vector3(0, th + 3.6 + 0.95, 0)))
	TideProps.pipe(a, tk, bs, Vector3(0, -0.3, 0), Vector3(0, th, 0), 0.14, M("steel"), 8)
	TideProps.ladder(a, tk, bs, Vector3(0, 0, 2.55), Vector3(0, th + 3.4, 2.3), 0.5, Vector3(0, 0, 1), M("steel"))
	TideProps.lamp(a, g, tk, bs, Vector3(0, th - 0.2, 1.9), Vector3.BACK, M("steel"), M("lamp_warm"))
	TideProps.pipe(g, tk, bs, Vector3(0, th + 5.2, 0), Vector3(0, th + 5.4, 0), 0.12, M("lamp_red"), 8)
	_icicles(s, "ruin", tk + Vector3(-2.3, th, 1.4), tk + Vector3(2.3, th, 1.4), 9, 0.8, 3.0)
	_icicles(s, "ruin", tk + Vector3(-1.4, th, -2.2), tk + Vector3(-2.4, th, 1.2), 6, 0.6, 2.4)
	_frost(s, "ruin", tk + Vector3(-0.9, th + 1.7, 2.02), Vector3(0.8, 1.0, 0.22), 1)
	TideProps.pipe(f, tk, bs, Vector3(0, th + 0.24, 0), Vector3(0, th + 0.34, 0), 2.28, M("lamp_cool"), 20)
	TideProps.solid_cyl(s._groups["always"], tk, Basis(), Vector3.ZERO, Vector3(0, th + 3.6, 0), 2.3)
	R.foot(s, tk, 3.2)
	s.mark_landmark("water_tower", tk, th + 5.2, 4.0)
	# East: the kitchen garden's hotbeds, heated off the hall's stove; a tool rack.
	for k: int in 3:
		var hb: Vector3 = R.G(s, 15.2 + k * 2.3, 6.5)
		var hbs := Basis(Vector3.UP, PI * 0.5)
		TideProps.box(a, hb, hbs, Vector3(0, 0.3, 0), Vector3(4.4, 0.6, 1.6), M("timber2"), Vector3.ZERO, 0.03)
		TideProps.box(a, hb, hbs, Vector3(0, 0.62, -0.72), Vector3(4.4, 0.5, 0.16), M("timber2"), Vector3.ZERO, 0.02)
		TideProps.box(a, hb, hbs, Vector3(0, 0.56, 0), Vector3(4.1, 0.1, 1.3), M("soil"), Vector3.ZERO, 0.0)
		# Ruin: the lids shut under snow (one off and broken); restored: propped open on green rows.
		if k != 1:
			TideProps.box(r, hb, hbs, Vector3(0, 0.76, 0.02), Vector3(4.3, 0.05, 1.55), M("glass"), Vector3(-10.0, 0, 0), 0.01)
			_snow(s, r, hb + Vector3(0, 0.82, 0.2 - k * 0.2), Vector3(0.6, 0.16, 1.7), k)
		else:
			TideProps.box(r, hb, hbs, Vector3(0.4, 0.25, 1.6), Vector3(4.3, 0.05, 1.55), M("glass"), Vector3(-62.0, 8.0, 0), 0.01)
			_snow(s, r, hb + Vector3(0, 0.6, 0), Vector3(0.65, 0.22, 1.9), 4)
		TideProps.box(g, hb, hbs, Vector3(0, 1.38, -0.5), Vector3(4.3, 0.05, 1.55), M("glass"), Vector3(52.0, 0, 0), 0.01)
		for sd: float in [-1.0, 1.0]:
			g.rod(M("timber"), hb + hbs * Vector3(sd * 2.0, 0.6, 0.6), hb + hbs * Vector3(sd * 2.0, 1.5, -0.1), 0.025, 4)
		for j: int in 6:
			KitProps.bush(g, Transform3D(Basis(Vector3.UP, j * 1.1), hb + hbs * Vector3(-1.75 + j * 0.7, 0.6, 0.1 * (j % 2))), 0.26 + 0.05 * (j % 3))
		TideProps.solid_box(s._groups["always"], hb, hbs, Vector3(0, 0.5, 0), Vector3(4.4, 1.0, 1.6))
	var hg: Vector3 = R.G(s, 17.5, 6.5)
	TideProps.pipe(a, hg, bs, Vector3(-3.4, 0.35, -2.6), Vector3(3.4, 0.35, -2.6), 0.1, M("#9a5a3c"), 8)
	TideProps.pipe(a, hg, bs, Vector3(-3.4, 0.35, -2.6), Vector3(-3.4, 1.6, -2.6), 0.1, M("#9a5a3c"), 8)
	s._steam_at(hg + Vector3(-3.4, 1.7, -2.6), 0.2)
	R._light(g, hg + Vector3(0, 1.8, 0), 7.0, 1.2)
	KitProps.planter(g, Transform3D(Basis(Vector3.UP, 0.0), R.G(s, 17.5, 11.6)), 3.0, "restored")
	R.foot(s, hg, 5.2)
	# Picnic tables out front for the long days, west of the way in.
	for k: int in 2:
		var pt: Vector3 = R.G(s, -12.5 - k * 2.6, 13.5 + k * 1.2)
		var pbs := Basis(Vector3.UP, 0.5 + k * 0.5)
		_table(a, pt, pbs, Vector3.ZERO, 2.2, "timber")
		s.settled.table(pt, pbs, Vector3.ZERO, 2.2)
		TideProps.solid_box(s._groups["always"], pt, pbs, Vector3(0, 0.4, 0), Vector3(2.2, 0.8, 1.7))
		R.foot(s, pt, 1.6)
	# West: the fuel store and the woodpile, a hand sledge.
	R._shed(s, a, g, f, -18.0, 4.5, PI * 0.5, Vector3(4.6, 2.8, 3.8), "#5a6b4c", "cream")
	_pile(s, a, R.G(s, -13.8, 7.4), 1.45, 5, 0.17, 2.4, "timber", "timber2")
	_pile(s, a, R.G(s, -14.6, 10.0), 1.6, 4, 0.17, 2.4, "timber2", "timber")
	R._sledge(s, a, -19.0, 10.6, 0.5, 3.4, "drums")
	# The dinner bell on its post by the porch.
	var bl: Vector3 = R.G(s, 3.6, -14.6)
	TideProps.pipe(a, bl, bs, Vector3(0, -0.2, 0), Vector3(0, 2.9, 0), 0.08, M("timber2"), 6)
	TideProps.pipe(a, bl, bs, Vector3(0, 2.8, 0), Vector3(0.7, 2.8, 0), 0.04, M("timber2"), 5)
	TideProps.add_mesh(a, M("#b08a3a"), _unit(s, "cone"), Transform3D(Basis.from_scale(Vector3(0.24, 0.36, 0.24)), bl + Vector3(0.6, 2.5, 0)))
	TideProps.solid_cyl(s._groups["always"], bl, bs, Vector3.ZERO, Vector3(0, 2.9, 0), 0.15)
	R.foot(s, bl, 0.8)
	TideProps.box(f, o, bs, Vector3(0, y0 + wh + 0.06, fz + 0.72), Vector3(w + 1.0, 0.05, 0.05), M("lamp_cool"), Vector3.ZERO, 0.01)


# --- Ice Road Halt -------------------------------------------------------------------------------

## The halt on the old ice road: the road itself ploughed east-west north of the yard between
## snow banks and marker poles, a fuel island under a canopy, a road train of sledges parked
## behind its snowcat, the halt's tall road beacon, the waiting room and the workshop.
static func _halt(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	var bs := Basis()
	var rz: float = -23.5
	# The road: packed slabs following the ground, two ruts, banks of ploughed snow, marker poles.
	for k: int in 16:
		var x: float = -30.0 + k * 4.0
		var p: Vector3 = R.G(s, x, rz)
		var p2: Vector3 = R.G(s, x + 4.0, rz)
		var tilt: float = atan2(p2.y - p.y, 4.0)
		var xf := Transform3D(Basis(Vector3.BACK, tilt), p.lerp(p2, 0.5) + Vector3(0, 0.03, 0))
		_block(s, "always", xf, Vector3(4.15, 0.1, 6.6), "ice")
		for sd: float in [-1.0, 1.0]:
			a.box(M("#8d9aa3"), Vector3(4.15, 0.03, 0.55), xf.translated_local(Vector3(0, 0.06, sd * 1.1)), 0.0)
			var bk: Vector3 = R.G(s, x + 2.0 + s._rng.randf_range(-0.6, 0.6), rz + sd * (4.2 + s._rng.randf_range(-0.2, 0.4)))
			if absf(bk.x) > 5.5 or sd < 0.0:
				_bank(s, "always", bk + Vector3(0, -0.1, 0), Vector3(2.6, s._rng.randf_range(0.5, 0.9), 1.1), k)
		if k % 2 == 0:
			for sd: float in [-1.0, 1.0]:
				var lean := Vector3(s._rng.randf_range(-0.25, 0.25), 0, s._rng.randf_range(-0.2, 0.2))
				_marker(s, a, g, Vector3(x + 0.5, 0, rz + sd * 3.55), 3.0, lean, true)
	for k: int in 4:
		R.foot(s, R.G(s, -24.0 + k * 16.0, rz), 9.0)
	# Ruin: drifts lying across the road.
	for k: int in 5:
		_bank(s, "ruin", R.G(s, -26.0 + k * 11.0, rz + (k % 2) * 1.4 - 0.7) + Vector3(0, -0.15, 0), Vector3(3.2, 0.5, 2.2), k, k * 0.7)
	# The fuel island and its canopy, between the road and the yard.
	var fi: Vector3 = R.G(s, -1.0, -16.2)
	TideProps.box(a, fi, bs, Vector3(0, 0.05, 0), Vector3(8.4, 0.5, 2.2), M("concrete"), Vector3.ZERO, 0.06)
	TideProps.box(a, fi, bs, Vector3(0, 0.31, 1.0), Vector3(8.4, 0.03, 0.18), "hazard", Vector3.ZERO, 0.0)
	TideProps.box(a, fi, bs, Vector3(0, 0.31, -1.0), Vector3(8.4, 0.03, 0.18), "hazard", Vector3.ZERO, 0.0)
	for k: int in 2:
		var px: float = -1.9 + k * 3.8
		var pm: KitMesh.Builder = a
		TideProps.box(pm, fi, bs, Vector3(px, 1.2, 0), Vector3(0.9, 1.8, 0.6), M("red" if k == 0 else "#c9772e"), Vector3.ZERO, 0.08)
		TideProps.box(pm, fi, bs, Vector3(px, 2.2, 0), Vector3(1.0, 0.25, 0.7), M("cream"), Vector3.ZERO, 0.05)
		for sd: float in [-1.0, 1.0]:
			TideProps.box(pm, fi, bs, Vector3(px, 1.6, sd * 0.31), Vector3(0.6, 0.4, 0.02), M("glass"), Vector3.ZERO, 0.0)
			TideProps.box(g, fi, bs, Vector3(px, 1.6, sd * 0.325), Vector3(0.52, 0.32, 0.02), M("lamp_warm"), Vector3.ZERO, 0.0)
			a.rod(M("dark_rubber"), fi + Vector3(px + 0.42, 1.5, sd * 0.2), fi + Vector3(px + 0.62, 0.9, sd * 0.5), 0.03, 4)
			a.rod(M("dark_rubber"), fi + Vector3(px + 0.62, 0.9, sd * 0.5), fi + Vector3(px + 0.48, 1.25, sd * 0.33), 0.03, 4)
		_frost(s, "ruin", fi + Vector3(px - 0.2, 2.4, 0), Vector3(0.55, 0.3, 0.4), k)
	TideProps.box(a, fi, bs, Vector3(0, 0.9, 0), Vector3(0.7, 1.2, 0.7), M("#3d5a73"), Vector3.ZERO, 0.06)
	var cy: float = 4.5
	for cx: float in [-4.6, 4.6]:
		for cz: float in [-1.7, 1.7]:
			TideProps.pipe(a, fi, bs, Vector3(cx, -0.3, cz), Vector3(cx, cy, cz), 0.14, M("cream"), 10)
			TideProps.pipe(a, fi, bs, Vector3(cx, 0.0, cz), Vector3(cx, 1.0, cz), 0.19, M("red"), 10)
			TideProps.solid_cyl(s._groups["always"], fi, bs, Vector3(cx, 0, cz), Vector3(cx, cy, cz), 0.22)
	TideProps.box(a, fi, bs, Vector3(0, cy + 0.25, 0), Vector3(11.6, 0.5, 5.6), M("cream"), Vector3.ZERO, 0.06)
	TideProps.box(a, fi, bs, Vector3(0, cy + 0.25, 0), Vector3(11.68, 0.2, 5.68), M("red"), Vector3.ZERO, 0.03)
	TideProps.box(a, fi, bs, Vector3(0, cy + 0.62, 0), Vector3(11.0, 0.3, 5.0), M("snow"), Vector3.ZERO, 0.12)
	TideProps.box(a, fi, bs, Vector3(0, cy + 1.15, 2.3), Vector3(4.4, 1.0, 0.25), M("#3d5a73"), Vector3.ZERO, 0.05)
	TideProps.box(a, fi, bs, Vector3(0.6, cy + 1.15, 2.44), Vector3(2.6, 0.14, 0.02), M("cream"), Vector3.ZERO, 0.0)
	TideProps.decal(a, fi, bs, Vector3(-1.5, cy + 1.15, 2.44), Vector3.BACK, 0.7, 0.7, "logo")
	for k: int in 4:
		var lx: float = -3.6 + k * 2.4
		TideProps.box(a, fi, bs, Vector3(lx, cy - 0.03, 0), Vector3(1.2, 0.06, 0.4), M("steel"), Vector3.ZERO, 0.01)
		TideProps.box(g, fi, bs, Vector3(lx, cy - 0.07, 0), Vector3(1.0, 0.03, 0.26), M("lamp_warm"), Vector3.ZERO, 0.0)
	R._light(g, fi + Vector3(-2.4, 3.6, 0), 8.0, 1.6)
	R._light(g, fi + Vector3(2.4, 3.6, 0), 8.0, 1.6)
	# Ruin: a heavy drift on the canopy, icicles off its fascia, a fascia panel hanging by one end.
	_snow(s, r, fi + Vector3(-1.5, cy + 0.9, -0.4), Vector3(4.4, 0.6, 2.2), 2)
	_icicles(s, "ruin", fi + Vector3(-5.8, cy, 2.84), fi + Vector3(5.8, cy, 2.84), 18, 0.4, 1.7)
	_icicles(s, "ruin", fi + Vector3(-5.84, cy, -2.6), fi + Vector3(-5.84, cy, 2.6), 8, 0.4, 1.3)
	TideProps.box(r, fi, bs, Vector3(4.2, cy - 0.5, 2.9), Vector3(3.0, 0.4, 0.06), M("red"), Vector3(0, 0, -24.0), 0.02)
	_bank(s, "ruin", fi + Vector3(2.2, 0.2, 0.9), Vector3(1.6, 0.6, 1.0), 3)
	TideProps.box(f, fi, bs, Vector3(0, cy - 0.02, 2.82), Vector3(11.6, 0.05, 0.05), M("lamp_cool"), Vector3.ZERO, 0.0)
	TideProps.solid_box(s._groups["always"], fi, bs, Vector3(0, 1.1, 0), Vector3(8.4, 2.2, 1.6))
	R.foot(s, fi, 6.6)
	# The road train: a snowcat and three loaded sledges, tow bars between them.
	# (Its snowcat is the one up on the plinth: the train stands as she left it, tow bar down.)
	var tbar: Vector3 = R.G(s, 5.3, rz - 0.2)
	a.rod(M("steel"), tbar + Vector3(0, 0.45, 0), tbar + Vector3(1.9, 0.1, 0.5), 0.05, 5)
	_ring(a, M("steel"), tbar + Vector3(2.0, 0.1, 0.52), Vector3.UP, 0.14, 0.03, 8)
	var loads: Array = ["fuel", "", "pipe"]
	for k: int in 3:
		var sx: float = 2.6 - k * 6.3
		R._sledge(s, a, sx, rz - 0.2, PI * 0.5, 5.0, str(loads[k]))
		var t0: Vector3 = R.G(s, sx + 2.6, rz - 0.2) + Vector3(0, 0.45, 0)
		var t1: Vector3 = R.G(s, sx + 3.9, rz - 0.2) + Vector3(0, 0.55, 0)
		a.rod(M("steel"), t0, t1, 0.05, 5)
		_bank(s, "ruin", R.G(s, sx - 0.5, rz + 1.2) + Vector3(0, 0.1, 0), Vector3(2.2, 0.55, 0.8), k)
	# The Road Snowcat: the last cat that ran the ice road, lifted onto a steel plinth as the
	# halt's sign, the road beacon's banded mast standing over her with the round sign and lamp.
	var cp: Vector3 = R.G(s, 15.0, -16.4)
	var ph: float = 2.5  # the plinth's deck
	var pl: float = 6.0
	var pw: float = 3.9
	TideProps.box(a, cp, bs, Vector3(0, 0.1, 0), Vector3(pl + 1.0, 0.6, pw + 1.0), M("concrete"), Vector3.ZERO, 0.08)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var leg := Vector3(sx * (pl * 0.5 - 0.5), 0, sz * (pw * 0.5 - 0.45))
			TideProps.box(a, cp, bs, leg + Vector3(0, ph * 0.5 + 0.1, 0), Vector3(0.3, ph - 0.2, 0.3), M("#3d5a73"), Vector3.ZERO, 0.03)
			TideProps.box(a, cp, bs, leg + Vector3(0, 0.46, 0), Vector3(0.6, 0.08, 0.6), M("steel"), Vector3.ZERO, 0.01)
		# Cross-bracing on the two long sides and the ends.
		a.rod(M("#3d5a73"), cp + Vector3(-pl * 0.5 + 0.5, 0.5, sx * (pw * 0.5 - 0.45)), cp + Vector3(pl * 0.5 - 0.5, ph - 0.3, sx * (pw * 0.5 - 0.45)), 0.06, 5)
		a.rod(M("#3d5a73"), cp + Vector3(pl * 0.5 - 0.5, 0.5, sx * (pw * 0.5 - 0.45)), cp + Vector3(-pl * 0.5 + 0.5, ph - 0.3, sx * (pw * 0.5 - 0.45)), 0.06, 5)
		a.rod(M("#3d5a73"), cp + Vector3(sx * (pl * 0.5 - 0.5), 0.5, -pw * 0.5 + 0.45), cp + Vector3(sx * (pl * 0.5 - 0.5), ph - 0.3, pw * 0.5 - 0.45), 0.05, 5)
	TideProps.box(a, cp, bs, Vector3(0, ph - 0.14, 0), Vector3(pl, 0.28, pw), M("#3d5a73"), Vector3.ZERO, 0.04)
	TideProps.box(a, cp, bs, Vector3(0, ph + 0.03, 0), Vector3(pl - 0.2, 0.06, pw - 0.2), M("steel"), Vector3.ZERO, 0.01)
	for sz: float in [-1.0, 1.0]:
		TideProps.box(a, cp, bs, Vector3(0, ph - 0.14, sz * (pw * 0.5 + 0.01)), Vector3(pl, 0.12, 0.03), "hazard", Vector3.ZERO, 0.0)
		# Wheel chocks, welded down.
		for sx: float in [-1.0, 1.0]:
			TideProps.box(a, cp, bs, Vector3(sx * 2.25, ph + 0.16, sz * 1.15), Vector3(0.22, 0.26, 0.8), M("red"), Vector3.ZERO, 0.04)
	# The name plate on the yard side and a ladder up the east end.
	TideProps.box(a, cp, bs, Vector3(0, ph - 0.75, pw * 0.5 - 0.3), Vector3(2.6, 0.7, 0.08), M("cream"), Vector3.ZERO, 0.02)
	TideProps.box(a, cp, bs, Vector3(0, ph - 0.75, pw * 0.5 - 0.25), Vector3(2.3, 0.14, 0.02), M("#3d5a73"), Vector3.ZERO, 0.0)
	TideProps.decal(a, cp, bs, Vector3(-0.95, ph - 0.75, pw * 0.5 - 0.25), Vector3.BACK, 0.42, 0.42, "logo")
	TideProps.ladder(a, cp, bs, Vector3(pl * 0.5 + 0.05, 0.4, 0.9), Vector3(pl * 0.5 + 0.05, ph + 0.1, 0.9), 0.5, Vector3(1, 0, 0), M("steel"))
	s._snowcat(a, g, Vector3(cp.x, ph + 0.06, cp.z), PI * 0.5, "#c9772e")
	# Her lamps and cab burn again when the halt is up; a calm strip under the deck's edge.
	for sz: float in [-1.0, 1.0]:
		TideProps.box(g, cp, bs, Vector3(0.6, ph + 2.11, sz * 1.03), Vector3(0.7, 0.6, 0.03), M("glass_lit"), Vector3.ZERO, 0.0)
		TideProps.box(g, cp, bs, Vector3(0, ph - 0.32, sz * (pw * 0.5 - 0.05)), Vector3(pl - 0.8, 0.05, 0.05), M("lamp_warm"), Vector3.ZERO, 0.0)
	TideProps.box(f, cp, bs, Vector3(0, ph - 0.3, 0), Vector3(pl + 0.06, 0.05, pw + 0.06), M("lamp_cool"), Vector3.ZERO, 0.0)
	R._light(g, cp + Vector3(0, ph + 3.4, 2.2), 11.0, 1.8)
	# Ruin: she sits under a drift, icicles off the deck, rime up the windward legs.
	_snow(s, r, cp + Vector3(0.5, ph + 2.75, 0), Vector3(1.2, 0.35, 1.1), 2)
	_snow(s, r, cp + Vector3(-1.5, ph + 1.6, 0), Vector3(0.9, 0.3, 1.2), 1)
	_snow(s, r, cp + Vector3(-2.2, ph + 0.2, -1.2), Vector3(0.9, 0.4, 0.8), 3)
	for sz: float in [-1.0, 1.0]:
		_icicles(s, "ruin", cp + Vector3(-pl * 0.5 + 0.2, ph - 0.28, sz * pw * 0.5), cp + Vector3(pl * 0.5 - 0.2, ph - 0.28, sz * pw * 0.5), 11, 0.4, 1.5)
	_frost(s, "ruin", cp + Vector3(-pl * 0.5 + 0.4, 1.3, -pw * 0.5 + 0.4), Vector3(0.4, 1.1, 0.4), 2)
	_frost(s, "ruin", cp + Vector3(-pl * 0.5 + 0.4, 1.1, pw * 0.5 - 0.4), Vector3(0.36, 0.9, 0.4), 4)
	TideProps.solid_box(s._groups["always"], cp, bs, Vector3(0, ph * 0.5 + 0.1, 0), Vector3(pl, ph + 0.2, pw))
	R.foot(s, cp, 4.4)
	# The beacon mast behind her, by the road: banded lattice, the round sign, the lamp.
	var bp: Vector3 = R.G(s, 15.0, -19.3)
	var bh: float = 14.5
	TideProps.box(a, bp, bs, Vector3(0, 0.2, 0), Vector3(2.0, 0.8, 2.0), M("concrete"), Vector3.ZERO, 0.08)
	for k: int in 6:
		var ya: float = 0.6 + k * (bh - 0.6) / 6.0
		var yb: float = 0.6 + (k + 1) * (bh - 0.6) / 6.0
		TideProps.tower(a, bp, bs, Vector3.ZERO, ya, yb, lerpf(0.8, 0.38, k / 6.0), lerpf(0.8, 0.38, (k + 1) / 6.0), 3, M("#c9772e" if k % 2 == 0 else "#eef1f1"), 0.1, 1.2)
	var sgb := Basis(Vector3.UP, 0.75)  # the signs face up and down the road, turned a little to the yard
	for sd: float in [-1.0, 1.0]:
		TideProps.pipe(a, bp, sgb, Vector3(sd * 0.5, bh - 2.2, 0), Vector3(sd * 0.62, bh - 2.2, 0), 1.5, M("cream"), 24)
		TideProps.pipe(a, bp, sgb, Vector3(sd * 0.56, bh - 2.2, 0), Vector3(sd * 0.6, bh - 2.2, 0), 1.62, M("red"), 24)
		TideProps.box(a, bp, sgb, Vector3(sd * 0.64, bh - 2.2, 0), Vector3(0.03, 0.5, 2.0), M("#3d5a73"), Vector3.ZERO, 0.0)
		TideProps.box(a, bp, sgb, Vector3(sd * 0.56, bh - 4.6, 0), Vector3(0.08, 0.7, 2.6), M("#3d5a73"), Vector3.ZERO, 0.02)
		TideProps.box(a, bp, sgb, Vector3(sd * 0.61, bh - 4.6, 0), Vector3(0.02, 0.12, 2.2), M("cream"), Vector3.ZERO, 0.0)
		TideProps.box(g, bp, sgb, Vector3(sd * 0.66, bh - 4.6, 0), Vector3(0.02, 0.07, 2.0), M("lamp_warm"), Vector3.ZERO, 0.0)
	TideProps.pipe(a, bp, bs, Vector3(0, bh, 0), Vector3(0, bh + 0.5, 0), 0.3, M("dark"), 10)
	TideProps.pipe(a, bp, bs, Vector3(0, bh + 0.5, 0), Vector3(0, bh + 1.0, 0), 0.26, M("glass"), 10)
	TideProps.pipe(g, bp, bs, Vector3(0, bh + 0.53, 0), Vector3(0, bh + 0.97, 0), 0.275, M("lamp_warm"), 10)
	TideProps.pipe(f, bp, bs, Vector3(0, bh + 0.46, 0), Vector3(0, bh + 0.5, 0), 0.4, M("lamp_cool"), 12)
	TideProps.pipe(a, bp, bs, Vector3(0, bh + 1.0, 0), Vector3(0, bh + 1.12, 0), 0.36, M("red"), 10)
	R._light(g, bp + Vector3(0, bh + 0.8, 0), 14.0, 2.0)
	# Two stays tie the mast to the plinth's deck.
	for sx: float in [-1.0, 1.0]:
		a.rod(M("steel"), bp + Vector3(0, 6.2, 0.3), cp + Vector3(sx * (pl * 0.5 - 0.5), ph, -pw * 0.5 + 0.2), 0.045, 5)
	_frost(s, "ruin", bp + sgb * Vector3(0.7, bh - 1.8, 0.4), Vector3(0.5, 0.6, 0.5), 1)
	_frost(s, "ruin", bp + sgb * Vector3(-0.7, bh - 2.7, -0.3), Vector3(0.5, 0.55, 0.55), 3)
	_snow(s, r, bp + Vector3(0, bh + 1.15, 0), Vector3(0.36, 0.2, 0.36), 0)
	_icicles(s, "ruin", bp + sgb * Vector3(0.6, bh - 4.95, -1.3), bp + sgb * Vector3(0.6, bh - 4.95, 1.3), 7, 0.5, 2.0)
	_icicles(s, "ruin", bp + sgb * Vector3(-0.6, bh - 3.7, -1.0), bp + sgb * Vector3(-0.6, bh - 3.7, 1.0), 5, 0.5, 1.6)
	TideProps.solid_cyl(s._groups["always"], bp, Basis(), Vector3.ZERO, Vector3(0, bh, 0), 1.0)
	R.foot(s, bp, 2.0)
	s.mark_landmark("old_bus", bp, bh + 1.1, 6.6)
	# East: the waiting room with its bench and a timetable board.
	R._cab(s, a, g, f, 18.0, 5.5, -PI * 0.5, Vector3(7.0, 2.8, 3.6), "red")
	var tb: Vector3 = R.G(s, 13.6, 10.8)
	var tbs := Basis(Vector3.UP, -PI * 0.5)
	for sd: float in [-1.0, 1.0]:
		TideProps.pipe(a, tb, tbs, Vector3(sd * 0.9, -0.2, 0), Vector3(sd * 0.9, 2.3, 0), 0.06, M("timber2"), 6)
	TideProps.box(a, tb, tbs, Vector3(0, 1.6, 0), Vector3(2.0, 1.1, 0.08), M("#3d5a73"), Vector3.ZERO, 0.02)
	for k: int in 4:
		TideProps.box(a, tb, tbs, Vector3(0, 1.95 - k * 0.24, 0.05), Vector3(1.7, 0.08, 0.01), M("cream"), Vector3.ZERO, 0.0)
	TideProps.box(a, tb, tbs, Vector3(0, 2.3, 0.2), Vector3(2.4, 0.06, 0.6), M("timber"), Vector3(12.0, 0, 0), 0.01)
	_table(a, R.G(s, 14.2, 14.0), Basis(Vector3.UP, 0.3), Vector3.ZERO, 2.2)
	s.settled.table(R.G(s, 14.2, 14.0), Basis(Vector3.UP, 0.3), Vector3.ZERO, 2.2)
	TideProps.solid_box(s._groups["always"], R.G(s, 14.2, 14.0), Basis(Vector3.UP, 0.3), Vector3(0, 0.4, 0), Vector3(2.2, 0.8, 1.7))
	R.foot(s, tb, 1.4)
	R.foot(s, R.G(s, 14.2, 14.0), 1.6)
	R._drums(s, a, r, 19.5, 11.5, 3, "red")
	# West: the workshop, a fuel tank, spare runners and tyres.
	R._shed(s, a, g, f, -18.0, 4.5, PI * 0.5, Vector3(5.2, 3.2, 4.2), "#59707f", "orange")
	R._tank(s, a, -15.5, 11.2, 0.5, 5.0, 1.0, "red")
	R._drums(s, a, r, -19.5, 13.5, 4, "ledger")
	for k: int in 3:
		var q: Vector3 = R.G(s, -13.2, 5.2 + k * 0.5)
		TideProps.box(a, q, Basis(Vector3.UP, 0.1), Vector3(0, 0.12 + k * 0.2, 0), Vector3(0.16, 0.18, 4.4), M("steel"), Vector3(0, k * 3.0, 0), 0.04)
	R.foot(s, R.G(s, -13.2, 5.6), 2.4)


# --- North Shaft ---------------------------------------------------------------------------------

## The older, smaller shaft: a timber headframe with back-stays and a sheave over a cribbed
## collar (iced shut, then glowing), tubs on a short rail out to the tip, the winder under the
## wreck of its shed (a new lean-to over it when restored), pit props, the shaft-keeper's cabin.
static func _shaft(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	var o: Vector3 = R.G(s, 0.0, -23.0)
	var bs := Basis()
	var ht: float = 11.0
	var tim: String = M("#6b4f36")
	var tim2: String = M("#4f3b2a")
	# The collar: a timber crib round the dark mouth.
	for k: int in 4:
		var ang: float = PI * 0.5 * k
		var cb := Basis(Vector3.UP, ang)
		for j: int in 3:
			TideProps.box(a, o, cb, Vector3(0, 0.15 + j * 0.3, 2.2), Vector3(4.9 - (j % 2) * 0.3, 0.3, 0.42), tim if j % 2 else tim2, Vector3.ZERO, 0.04)
	TideProps.box(a, o, bs, Vector3(0, 0.1, 0), Vector3(4.0, 0.2, 4.0), M("#0b0f13"), Vector3.ZERO, 0.0)
	TideProps.box(g, o, bs, Vector3(0, 0.22, 0), Vector3(2.6, 0.04, 2.6), M("lamp_warm"), Vector3.ZERO, 0.0)
	R._light(g, o + Vector3(0, 1.6, 0), 9.0, 2.0)
	_frost(s, "ruin", o + Vector3(0, 0.3, 0), Vector3(2.0, 0.7, 2.0), 2, "ice")
	_frost(s, "ruin", o + Vector3(0.5, 0.8, -0.4), Vector3(1.1, 0.6, 1.2), 4, "clear")
	# The headframe: four raking posts, girts and braces, a planked sheave house, two back-stays.
	var feet: Array[Vector3] = []
	for c: int in 4:
		var ang: float = TAU * c / 4.0 + PI * 0.25
		feet.append(Vector3(cos(ang), 0, sin(ang)))
	for c: int in 4:
		var d0: Vector3 = feet[c]
		var d1: Vector3 = feet[(c + 1) % 4]
		a.rod(tim2, o + d0 * 3.3 + Vector3(0, -0.3, 0), o + d0 * 2.1 + Vector3(0, ht, 0), 0.2, 6)
		for k: int in 4:
			var ya: float = 0.9 + k * 2.5
			var yb: float = minf(ya + 2.5, ht)
			var ra: float = lerpf(3.3, 2.1, ya / ht)
			var rb: float = lerpf(3.3, 2.1, yb / ht)
			a.rod(tim, o + d0 * rb + Vector3(0, yb, 0), o + d1 * rb + Vector3(0, yb, 0), 0.12, 5)
			if k > 0 or c % 2 == 1:
				a.rod(tim, o + d0 * ra + Vector3(0, ya, 0), o + d1 * rb + Vector3(0, yb, 0), 0.08, 4)
	for sd: float in [-1.0, 1.0]:
		a.rod(tim2, o + Vector3(-1.2, ht + 0.4, sd * 1.4), o + Vector3(-8.6, -0.3, sd * 2.2), 0.2, 6)
		a.rod(tim, o + Vector3(-4.9, ht * 0.5 + 0.1, sd * 1.8), o + Vector3(-2.6, ht * 0.5 - 1.2, sd * 1.95), 0.1, 5)
		TideProps.box(a, o + Vector3(-8.6, s.ground_y(o.x - 8.6, o.z + sd * 2.2) - o.y, sd * 2.2), bs, Vector3(0, 0.15, 0), Vector3(1.1, 0.5, 1.1), M("concrete"), Vector3.ZERO, 0.05)
		TideProps.solid_cyl(s._groups["always"], o, bs, Vector3(-8.6, 0, sd * 2.2), Vector3(-7.0, 2.4, sd * 2.0), 0.35)
	a.rod(tim, o + Vector3(-5.0, ht * 0.5, -1.8), o + Vector3(-5.0, ht * 0.5, 1.8), 0.1, 5)
	TideProps.box(a, o, bs, Vector3(0, ht + 0.12, 0), Vector3(4.6, 0.24, 4.6), tim2, Vector3.ZERO, 0.04)
	TideProps.box(a, o, bs, Vector3(0, ht + 1.35, 0), Vector3(3.6, 2.2, 3.6), tim, Vector3.ZERO, 0.05)
	for sd: float in [-1.0, 1.0]:
		TideProps.ribs(a, o, bs, Vector3(-1.6, ht + 1.35, sd * 1.8), Vector3(1.6, ht + 1.35, sd * 1.8), 7, 2.0, Vector3(0, 0, sd), tim)
	TideProps.box(a, o, bs, Vector3(0, ht + 1.5, 1.82), Vector3(1.0, 0.8, 0.05), M("glass"), Vector3.ZERO, 0.0)
	TideProps.box(g, o, bs, Vector3(0, ht + 1.5, 1.85), Vector3(0.9, 0.7, 0.03), M("glass_lit"), Vector3.ZERO, 0.0)
	_roof(s, a, o, bs, Vector3(0, ht + 2.45, 0), 4.4, 4.4, 1.5, "#4a4f55")
	# The sheave, out on the winder's side, and the rope down to the drum and down the shaft.
	var sv := Vector3(-1.9, ht + 0.9, 0)
	TideProps.pipe(a, o, bs, sv + Vector3(0, 0, -0.1), sv + Vector3(0, 0, 0.1), 1.25, M("dark"), 22)
	TideProps.pipe(a, o, bs, sv + Vector3(0, 0, -0.14), sv + Vector3(0, 0, 0.14), 1.0, M("#8c3b2e"), 22)
	TideProps.pipe(a, o, bs, sv + Vector3(0, 0, -0.5), sv + Vector3(0, 0, 0.5), 0.12, M("steel"), 8)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, o, bs, sv + Vector3(0.6, -0.5, sd * 0.5), Vector3(2.2, 0.25, 0.2), tim2, Vector3(0, 0, -12.0), 0.03)
	var wd: Vector3 = R.G(s, -12.5, -22.8)
	a.rod(M("dark"), o + sv + Vector3(-1.05, 0.65, 0), wd + Vector3(0.4, 2.3, 0), 0.03, 4)
	a.rod(M("dark"), o + sv + Vector3(1.25, 0, 0), o + Vector3(-0.65, 1.9, 0), 0.03, 4)
	# The cage at the collar: a steel frame with a mesh gate.
	TideProps.box(a, o, bs, Vector3(-0.65, 1.0, 0), Vector3(1.5, 0.1, 1.5), M("steel"), Vector3.ZERO, 0.02)
	TideProps.box(a, o, bs, Vector3(-0.65, 2.9, 0), Vector3(1.5, 0.1, 1.5), M("steel"), Vector3.ZERO, 0.02)
	for c: int in 4:
		TideProps.pipe(a, o, bs, Vector3(-0.65 + (c % 2 - 0.5) * 1.4, 1.0, (c / 2 - 0.5) * 1.4), Vector3(-0.65 + (c % 2 - 0.5) * 1.4, 2.9, (c / 2 - 0.5) * 1.4), 0.05, M("#c9772e"), 5)
	TideProps.ladder(a, o, bs, Vector3(2.45, 0.2, 2.3), Vector3(1.7, ht, 1.55), 0.5, Vector3(0.7, 0, 0.7), M("steel"))
	TideProps.lamp(a, g, o, bs, Vector3(0, ht - 0.2, 1.6), Vector3.BACK, M("steel"), M("lamp_warm"))
	TideProps.pipe(g, o, bs, Vector3(0, ht + 3.95, 0), Vector3(0, ht + 4.2, 0), 0.13, M("lamp_red"), 8)
	TideProps.pipe(a, o, bs, Vector3(0, ht + 3.6, 0), Vector3(0, ht + 3.95, 0), 0.05, M("steel"), 5)
	# Ruin: icicles off every girt, rime on the sheave house.
	for k: int in 3:
		var y: float = 3.4 + k * 2.5
		var rr: float = lerpf(3.3, 2.1, y / ht) * 0.707
		_icicles(s, "ruin", o + Vector3(-rr, y - 0.1, rr), o + Vector3(rr, y - 0.1, rr), 5, 0.5, 1.8)
		_icicles(s, "ruin", o + Vector3(rr, y - 0.1, -rr), o + Vector3(rr, y - 0.1, rr), 4, 0.5, 1.6)
	_icicles(s, "ruin", o + Vector3(-2.2, ht + 2.5, 2.25), o + Vector3(2.2, ht + 2.5, 2.25), 8, 0.4, 1.4)
	_frost(s, "ruin", o + Vector3(-1.0, ht + 1.2, 1.9), Vector3(1.3, 0.9, 0.25), 1)
	for c: int in 4:
		TideProps.solid_cyl(s._groups["always"], o, bs, feet[c] * 3.2, feet[c] * 2.9 + Vector3(0, 3.0, 0), 0.35)
	TideProps.solid_box(s._groups["always"], o, bs, Vector3(0, 0.5, 0), Vector3(4.9, 1.0, 4.9))
	R.foot(s, o, 6.0)
	s.mark_landmark("crane", o, ht + 4.0, 6.4)
	TideProps.pipe(f, o, bs, Vector3(0, ht + 0.26, 0), Vector3(0, ht + 0.36, 0), 2.4, M("lamp_cool"), 4)
	# The winder on its bed west of the frame, under what is left of its shed.
	TideProps.box(a, wd, bs, Vector3(0, 0.15, 0), Vector3(4.6, 0.9, 3.6), M("concrete"), Vector3.ZERO, 0.06)
	TideProps.pipe(a, wd, bs, Vector3(0.4, 1.7, -1.0), Vector3(0.4, 1.7, 1.0), 1.05, M("dark"), 20)
	TideProps.pipe(a, wd, bs, Vector3(0.4, 1.7, -0.85), Vector3(0.4, 1.7, 0.85), 0.86, M("rope"), 20)
	for sd: float in [-1.0, 1.0]:
		TideProps.pipe(a, wd, bs, Vector3(0.4, 1.7, sd * 1.0), Vector3(0.4, 1.7, sd * 1.12), 1.2, M("#8c3b2e"), 20)
		TideProps.box(a, wd, bs, Vector3(0.4, 1.1, sd * 1.35), Vector3(1.2, 1.3, 0.3), M("steel"), Vector3.ZERO, 0.05)
	TideProps.box(a, wd, bs, Vector3(-1.4, 1.25, 0), Vector3(1.2, 1.3, 1.6), M("#3d5a43"), Vector3.ZERO, 0.08)
	TideProps.pipe(a, wd, bs, Vector3(-1.4, 1.9, 0.4), Vector3(-1.4, 3.3, 0.4), 0.09, M("steel"), 6)
	a.rod(M("steel"), wd + Vector3(1.6, 0.6, 1.5), wd + Vector3(1.9, 2.0, 1.5), 0.04, 4)
	# What stands of the shed: the back wall leaning, two posts, a fallen tie beam.
	TideProps.box(a, wd, bs, Vector3(0, 2.0, -2.3), Vector3(6.2, 3.2, 0.16), tim, Vector3(-9.0, 0, 0), 0.03)
	TideProps.ribs(a, wd, Basis(Vector3.RIGHT, deg_to_rad(-9.0)), Vector3(-2.9, 2.0, -2.2), Vector3(2.9, 2.0, -2.2), 12, 3.0, Vector3(0, 0, 1), tim)
	for sd: float in [-1.0, 1.0]:
		a.rod(tim2, wd + Vector3(sd * 3.0, -0.3, 2.2), wd + Vector3(sd * 3.0 + sd * 0.25, 3.3 - (sd + 1.0) * 0.7, 2.3), 0.13, 5)
	a.rod(tim2, wd + Vector3(-3.0, 3.1, 2.2), wd + Vector3(2.4, 0.5, 3.4), 0.12, 5)
	# Ruin: the roof sheets fallen in and drifted over.
	for k: int in 4:
		TideProps.box(r, wd, bs, Vector3(-2.0 + k * 1.5, 1.3 + (k % 2) * 0.9, 0.6 + (k % 3) * 0.7), Vector3(1.6, 0.05, 2.8), M("#7a8388" if k % 2 else "#6e5a4a"), Vector3(-38.0 + k * 14.0, k * 23.0, 18.0 - k * 11.0), 0.01)
	_bank(s, "ruin", wd + Vector3(1.6, 0.6, 1.9), Vector3(2.4, 0.8, 1.5), 1)
	_bank(s, "ruin", wd + Vector3(-2.2, 0.5, -0.6), Vector3(1.6, 0.9, 1.9), 3)
	_icicles(s, "ruin", wd + Vector3(-0.2, 2.7, -1.0), wd + Vector3(-0.2, 2.7, 1.0), 6, 0.3, 1.0)
	# Restored: a new lean-to roof on fresh posts over the winder, a lamp under it.
	for sd: float in [-1.0, 1.0]:
		g.rod(M("#b08a5a"), wd + Vector3(sd * 2.6, 0.5, 1.9), wd + Vector3(sd * 2.6, 3.5, 1.9), 0.1, 5)
		g.rod(M("#b08a5a"), wd + Vector3(sd * 2.6, 0.5, -1.7), wd + Vector3(sd * 2.6, 4.3, -1.7), 0.1, 5)
	TideProps.box(g, wd, bs, Vector3(0, 4.05, 0.1), Vector3(6.2, 0.1, 4.6), M("#7a8388"), Vector3(12.5, 0, 0), 0.02)
	TideProps.lamp(g, g, wd, bs, Vector3(0, 3.7, 1.9), Vector3.BACK, M("steel"), M("lamp_warm"))
	TideProps.solid_box(s._groups["always"], wd, bs, Vector3(0, 1.4, 0), Vector3(4.6, 2.8, 3.6))
	TideProps.solid_box(s._groups["always"], wd, bs, Vector3(0, 1.6, -2.3), Vector3(6.2, 3.2, 0.5))
	R.foot(s, wd, 4.6)
	# The tub rail from the collar out east to the tip, sleepers under it, a buffer at its end.
	var r0: Vector3 = R.G(s, 3.0, -22.4)
	var r1: Vector3 = R.G(s, 20.0, -19.6)
	var dir: Vector3 = ((r1 - r0) * Vector3(1, 0, 1)).normalized()
	var side: Vector3 = dir.cross(Vector3.UP).normalized()
	var ryaw: float = atan2(dir.x, dir.z)
	var rl: float = (r1 - r0).length()
	var n: int = int(rl / 0.85)
	for k: int in n:
		var q: Vector3 = r0.lerp(r1, (k + 0.5) / n)
		q.y = lerpf(r0.y, r1.y, (k + 0.5) / n) + 0.06
		TideProps.box(a, q, Basis(Vector3.UP, ryaw), Vector3.ZERO, Vector3(1.5, 0.12, 0.2), tim2 if k % 4 else tim, Vector3(0, s._rng.randf_range(-3, 3), 0), 0.02)
	for sd: float in [-1.0, 1.0]:
		a.rod(M("steel"), r0 + side * sd * 0.45 + Vector3(0, 0.16, 0), r1 + side * sd * 0.45 + Vector3(0, 0.16, 0), 0.045, 4)
	TideProps.box(a, r1, Basis(Vector3.UP, ryaw), Vector3(0, 0.5, 0.3), Vector3(1.6, 0.3, 0.3), tim2, Vector3.ZERO, 0.03)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, r1, Basis(Vector3.UP, ryaw), Vector3(sd * 0.6, 0.3, 0.55), Vector3(0.22, 0.9, 0.22), tim2, Vector3(-20.0, 0, 0), 0.03)
	# The tip: a heap of mined ice past the buffer.
	for k: int in 7:
		var q: Vector3 = r1 + dir * s._rng.randf_range(1.2, 3.6) + side * s._rng.randf_range(-2.0, 2.0)
		q.y = s.ground_y(q.x, q.z)
		_frost(s, "always", q + Vector3(0, 0.1, 0), Vector3(1.1, s._rng.randf_range(0.5, 1.0), 0.9), k, "clear" if k % 2 else "ice")
	R.foot(s, r1 + dir * 2.4, 3.4)
	TideProps.solid_cyl(s._groups["always"], r1 + dir * 2.4, Basis(), Vector3.ZERO, Vector3(0, 1.2, 0), 2.4)
	# Three tubs on the rail, heaped; a fourth off the rail on its side when ruined.
	for k: int in 3:
		var q: Vector3 = r0.lerp(r1, 0.3 + k * 0.17)
		_tub(s, a, q + Vector3(0, 0.2, 0), Basis(Vector3.UP, ryaw), k)
		TideProps.solid_box(s._groups["always"], q, Basis(Vector3.UP, ryaw), Vector3(0, 0.8, 0), Vector3(1.3, 1.6, 1.8))
	var q4: Vector3 = r0.lerp(r1, 0.82) + side * 1.7
	q4.y = s.ground_y(q4.x, q4.z)
	_tub(s, r, q4 + Vector3(0, 0.55, 0), Basis(Vector3.UP, ryaw + 0.5) * Basis(Vector3.BACK, deg_to_rad(96.0)), 3, false)
	_frost(s, "ruin", q4 + side * 1.2 + Vector3(0, 0.15, 0), Vector3(1.0, 0.45, 0.8), 2, "clear")
	R.foot(s, r0.lerp(r1, 0.5), rl * 0.5)
	# East: pit props stacked, the lamp room. West: the keeper's cabin, drums, a sledge.
	_pile(s, a, R.G(s, 14.6, 3.6), 0.2, 5, 0.19, 3.4, "#7a5a3c", "#6b4f36")
	_pile(s, a, R.G(s, 18.6, 5.6), -0.15, 4, 0.19, 3.4, "#6b4f36", "#7a5a3c")
	R._shed(s, a, g, f, 17.5, 11.5, -PI * 0.5, Vector3(4.4, 2.7, 3.6), "#6e4a36", "cream")
	R._cab(s, a, g, f, -17.5, 5.5, PI * 0.5, Vector3(6.0, 2.6, 3.4), "#3d5a43")
	R._drums(s, a, r, -13.5, 11.5, 4, "ledger")
	R._sledge(s, a, -18.0, 12.4, 0.7, 3.8, "")


## An ore tub on four wheels (axis along local z), heaped with ice.
static func _tub(s: RimeHubSite, b: KitMesh.Builder, p: Vector3, bs: Basis, k: int, loaded: bool = true) -> void:
	TideProps.box(b, p, bs, Vector3(0, 0.75, 0), Vector3(1.15, 0.8, 1.6), M("#6e4a36" if k % 2 else "#5a5f63"), Vector3.ZERO, 0.08)
	TideProps.box(b, p, bs, Vector3(0, 1.15, 0), Vector3(1.25, 0.1, 1.7), M("steel"), Vector3.ZERO, 0.03)
	TideProps.box(b, p, bs, Vector3(0, 0.3, 0), Vector3(0.7, 0.16, 1.9), M("dark"), Vector3.ZERO, 0.03)
	for c: int in 4:
		var wx: float = (c % 2 - 0.5) * 0.9
		var wz: float = (c / 2 - 0.5) * 1.0
		TideProps.pipe(b, p, bs, Vector3(wx - 0.06, 0.2, wz), Vector3(wx + 0.06, 0.2, wz), 0.22, M("dark"), 10)
	if loaded:
		s._ice_add("always", s._lumpy(k % 5, 0.4, 1.8), Transform3D(bs * Basis.from_scale(Vector3(0.5, 0.35, 0.7)), p + bs * Vector3(0, 1.2, 0)), s._ice_mat("clear" if k % 2 else "ice"))


# --- Ferry Cut -----------------------------------------------------------------------------------

## A frozen lake east of the yard with the ferry's channel sawn through it: the cut blocks
## stacked along both edges, the little ferry ice-locked in the channel (refrozen and drifted,
## then standing in open dark water with her lamps on), a concrete slipway and its winch, the
## Ferry Lantern on the shore, the ticket office, an upturned skiff.
static func _ferry(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	var bs := Basis()
	var lc: Vector3 = R.G(s, 24.0, 3.0)
	lc.y = 0.0
	var lr: float = 14.5
	const SURFACE := 0.045
	var pm := ShaderMaterial.new()
	pm.shader = RimeHubSite.POOL_SHADER
	pm.set_shader_parameter("ice", Color(0.2, 0.36, 0.5))
	pm.set_shader_parameter("frost_from", 0.72)
	pm.set_shader_parameter("lake_ice", true)
	pm.set_shader_parameter("frozen_rough", 0.29)
	pm.set_shader_parameter("frozen_spec", 0.2)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 1.0
	disc.radial_segments = 48
	disc.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.material_override = pm
	mi.name = "FerryIce"
	mi.position = lc + Vector3.UP * (SURFACE - 0.05)
	mi.scale = Vector3(lr * 2.0, 0.1, lr * 1.7)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s._groups["always"].add_child(mi)
	R.foot(s, lc, lr)
	for k: int in 34:
		var ang: float = TAU * k / 34.0
		var q: Vector3 = lc + Vector3(cos(ang) * lr * 0.98, 0, sin(ang) * lr * 0.83)
		if absf(q.z - lc.z) < 3.4 and q.x < lc.x:
			continue  # the slipway comes in here
		var sc: float = s._rng.randf_range(0.6, 1.3)
		s.bank_snow("always", s._lumpy(k % 5, 0.35, 1.6), TidewellEnv._lxf(q + Vector3(0, -0.15, 0), Vector3(0, s._rng.randf() * 360.0, 0), Vector3(sc * 2.0, sc * 0.4, sc)))
	var y: float = lc.y + SURFACE
	# The cut: 22 m of channel from the slip out across the lake.
	var x0: float = 15.4
	var x1: float = 37.4
	var cw: float = 7.4
	var fx: float = 24.2  # the ferry's middle: her bow ramp reaches the foot of the slip
	var mid := Vector3((x0 + x1) * 0.5, y, lc.z)
	var water := MeshInstance3D.new()
	var wb := BoxMesh.new()
	wb.size = Vector3(x1 - x0, 0.04, cw)
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.015, 0.045, 0.07)
	wm.roughness = 0.3
	wm.metallic = 0.0
	wm.metallic_specular = 0.35
	wb.material = wm
	water.mesh = wb
	water.name = "CutWater"
	water.position = mid + Vector3(0, 0.0, 0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s._groups["green"].add_child(water)
	# Ruin: the cut refrozen, paler than the lake, with plates of broken ice shoved up in it.
	_block(s, "ruin", Transform3D(Basis(), mid + Vector3(0, 0.01, 0)), Vector3(x1 - x0, 0.06, cw), "frost")
	for k: int in 16:
		var q: Vector3 = mid + Vector3(s._rng.randf_range(-10.5, 10.5), 0.1, s._rng.randf_range(-3.2, 3.2))
		if absf(q.x - fx) < 6.6 and absf(q.z - lc.z) < 2.7:
			continue
		_block(s, "ruin", Transform3D(Basis.from_euler(Vector3(s._rng.randf_range(-0.3, 0.3), s._rng.randf() * TAU, s._rng.randf_range(-0.25, 0.25))), q), Vector3(s._rng.randf_range(1.0, 1.9), 0.16, s._rng.randf_range(0.8, 1.3)), "ice" if k % 2 else "clear")
	# Restored: a few floes left drifting in the open water.
	for k: int in 5:
		var q: Vector3 = mid + Vector3(-9.5 + k * 4.6 + (k % 2) * 0.8, 0.05, (-1.0 if k % 2 else 1.0) * 2.2)
		if absf(q.x - fx) < 6.6:
			q.z = lc.z + (-1.0 if k % 2 else 1.0) * 3.2
		_block(s, "green", Transform3D(Basis(Vector3.UP, k * 0.9), q), Vector3(0.9 + (k % 3) * 0.3, 0.1, 0.5), "clear")
	# The sawn blocks stacked along both edges (always): a low wall with gaps, some two high.
	for sd: float in [-1.0, 1.0]:
		var n: int = 18
		for k: int in n:
			if (k + int(sd)) % 6 == 2:
				continue
			var q := Vector3(lerpf(x0 + 0.6, x1 - 0.4, (k + 0.5) / n), y, lc.z + sd * (cw * 0.5 + 0.55 + s._rng.randf_range(0.0, 0.3)))
			var bx := Basis(Vector3.UP, s._rng.randf_range(-0.15, 0.15))
			_block(s, "always", Transform3D(bx, q + Vector3(0, 0.3, 0)), Vector3(1.05, 0.6, 0.62), "clear" if k % 3 else "ice")
			if k % 4 == 1:
				_block(s, "always", Transform3D(bx * Basis(Vector3.UP, 0.2), q + Vector3(0.1, 0.9, 0)), Vector3(1.0, 0.58, 0.6), "clear")
		TideProps.solid_box(s._groups["always"], Vector3(mid.x, y, lc.z + sd * (cw * 0.5 + 0.7)), bs, Vector3(0, 0.5, 0), Vector3(x1 - x0, 1.0, 0.8))
	# Nobody walks on the open cut: the whole channel is closed (the block walls along it, the
	# ferry in it, a chain across the foot of the slip and a stop of blocks at the far end).
	TideProps.solid_box(s._groups["always"], Vector3(mid.x + 0.6, y, lc.z), bs, Vector3(0, 0.7, 0), Vector3(x1 - x0 - 0.6, 1.4, cw + 0.8))
	for sd: float in [-1.0, 1.0]:
		var cp := Vector3(x0 + 0.35, y, lc.z + sd * (cw * 0.5 - 0.1))
		TideProps.pipe(a, cp, bs, Vector3(0, -0.3, 0), Vector3(0, 1.15, 0), 0.11, M("#c9772e"), 8)
		TideProps.pipe(a, cp, bs, Vector3(0, 1.15, 0), Vector3(0, 1.25, 0), 0.14, M("cream"), 8)
		# The chain runs from each post to the ramp's side, sagging.
		var prev: Vector3 = cp + Vector3(0, 1.0, 0)
		for k: int in range(1, 5):
			var t: float = k / 4.0
			var q: Vector3 = cp + Vector3(0, 1.0 - sin(t * PI) * 0.28, -sd * t * (cw * 0.5 - 1.75))
			a.rod(M("dark"), prev, q, 0.03, 4)
			prev = q
		TideProps.box(a, cp, bs, Vector3(0, 0.7, -sd * (cw * 0.25 - 0.9)), Vector3(0.03, 0.26, 0.4), M("red"), Vector3.ZERO, 0.0)
	for k: int in 5:
		_block(s, "always", Transform3D(Basis(Vector3.UP, 0.1 * (k % 3) - 0.1), Vector3(x1 + 0.25, y + 0.3, lc.z - 3.0 + k * 1.5)), Vector3(0.62, 0.6, 1.05), "clear" if k % 2 else "ice")
	# The ferry, bow to the slip, heeled a little in the ice.
	var fp := Vector3(fx, y - 0.85, lc.z + 0.5)
	var fb := Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.BACK, deg_to_rad(3.5))
	var ln: float = 12.0
	var beam: float = 4.6
	var dp: float = 2.1
	TideProps.add_mesh(a, M("navy"), TideProps.hull_mesh(ln, beam, dp), Transform3D(fb, fp))
	TideProps.box(a, fp, fb, Vector3(0, dp - 0.02, -0.4), Vector3(beam - 0.5, 0.1, ln * 0.86), M("#7b6f62"), Vector3.ZERO, 0.02)
	TideProps.box(a, fp, fb, Vector3(0, dp - 0.25, 0), Vector3(beam + 0.12, 0.22, ln * 0.9), M("cream"), Vector3.ZERO, 0.05)
	# Wheelhouse aft over the engine casing, funnel, mast.
	TideProps.box(a, fp, fb, Vector3(0, dp + 0.55, -3.3), Vector3(beam - 1.0, 1.1, 4.2), M("cream"), Vector3.ZERO, 0.08)
	TideProps.box(a, fp, fb, Vector3(0, dp + 2.15, -3.2), Vector3(beam - 1.6, 2.1, 2.8), M("cream"), Vector3.ZERO, 0.1)
	TideProps.box(a, fp, fb, Vector3(0, dp + 3.26, -3.2), Vector3(beam - 1.2, 0.14, 3.3), M("navy"), Vector3.ZERO, 0.04)
	TideProps.box(a, fp, fb, Vector3(0, dp + 3.42, -3.2), Vector3(beam - 1.5, 0.2, 3.0), M("snow"), Vector3.ZERO, 0.09)
	TideProps.box(a, fp, fb, Vector3(0, dp + 2.5, -1.79), Vector3(beam - 2.1, 0.8, 0.04), M("glass"), Vector3.ZERO, 0.0)
	TideProps.box(g, fp, fb, Vector3(0, dp + 2.5, -1.77), Vector3(beam - 2.3, 0.68, 0.03), M("glass_lit"), Vector3.ZERO, 0.0)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, fp, fb, Vector3(sd * (beam * 0.5 - 0.79), dp + 2.5, -3.2), Vector3(0.04, 0.8, 1.9), M("glass"), Vector3.ZERO, 0.0)
		TideProps.box(g, fp, fb, Vector3(sd * (beam * 0.5 - 0.77), dp + 2.5, -3.2), Vector3(0.03, 0.68, 1.7), M("glass_lit"), Vector3.ZERO, 0.0)
		for k: int in 3:
			TideProps.pipe(a, fp, fb, Vector3(sd * (beam * 0.5 - 0.5), dp + 0.6, -4.7 + k * 1.3), Vector3(sd * (beam * 0.5 - 0.46), dp + 0.6, -4.7 + k * 1.3), 0.22, M("glass"), 10)
			TideProps.pipe(g, fp, fb, Vector3(sd * (beam * 0.5 - 0.47), dp + 0.6, -4.7 + k * 1.3), Vector3(sd * (beam * 0.5 - 0.44), dp + 0.6, -4.7 + k * 1.3), 0.17, M("glass_lit"), 10)
		TideProps.rail(a, fp, fb, [Vector3(sd * (beam * 0.5 - 0.15), dp, -5.4), Vector3(sd * (beam * 0.5 - 0.1), dp, 0.0), Vector3(sd * (beam * 0.5 - 0.35), dp + 0.1, 4.6)] as Array[Vector3], 1.0, M("cream"))
		TideProps.box(a, fp, fb, Vector3(sd * (beam * 0.5 - 0.95), dp + 0.3, 1.2), Vector3(0.6, 0.5, 1.6), M("#c9772e"), Vector3.ZERO, 0.06)
	TideProps.pipe(a, fp, fb, Vector3(0, dp + 1.1, -4.6), Vector3(0, dp + 4.6, -4.6), 0.55, M("red"), 16)
	TideProps.pipe(a, fp, fb, Vector3(0, dp + 3.7, -4.6), Vector3(0, dp + 4.1, -4.6), 0.57, M("cream"), 16)
	TideProps.pipe(a, fp, fb, Vector3(0, dp + 4.6, -4.6), Vector3(0, dp + 4.9, -4.6), 0.58, M("dark"), 16)
	TideProps.pipe(a, fp, fb, Vector3(0, dp + 3.3, -2.4), Vector3(0, dp + 6.4, -2.4), 0.06, M("steel"), 6)
	TideProps.pipe(a, fp, fb, Vector3(-0.8, dp + 5.4, -2.4), Vector3(0.8, dp + 5.4, -2.4), 0.03, M("steel"), 5)
	TideProps.pipe(g, fp, fb, Vector3(0, dp + 6.4, -2.4), Vector3(0, dp + 6.6, -2.4), 0.1, M("lamp_warm"), 8)
	s._steam_at(fp + fb * Vector3(0, dp + 5.1, -4.6), 0.35)
	# The bow ramp, down on the slip.
	TideProps.box(a, fp, fb, Vector3(0, dp - 0.75, ln * 0.5 + 0.55), Vector3(3.0, 0.14, 3.2), M("steel"), Vector3(27.0, 0, 0), 0.03)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, fp, fb, Vector3(sd * 1.5, dp - 0.5, ln * 0.5 + 0.55), Vector3(0.1, 0.5, 3.2), M("#c9772e"), Vector3(27.0, 0, 0), 0.02)
		a.rod(M("dark"), fp + fb * Vector3(sd * 1.5, dp + 1.6, ln * 0.5 - 1.6), fp + fb * Vector3(sd * 1.5, dp - 1.1, ln * 0.5 + 1.8), 0.025, 4)
		TideProps.pipe(a, fp, fb, Vector3(sd * 1.5, dp, ln * 0.5 - 1.6), Vector3(sd * 1.5, dp + 1.7, ln * 0.5 - 1.6), 0.08, M("cream"), 6)
	# A crate sledge left on the car deck; lantern string from the mast to the bow posts.
	KitProps.crate_stack(a, Transform3D(fb, fp + fb * Vector3(-0.6, dp + 0.03, 3.0)), 4, a.state)
	for sd: float in [-1.0, 1.0]:
		R._string(s, a, g, fp + fb * Vector3(0, dp + 6.2, -2.4), fp + fb * Vector3(sd * 1.5, dp + 1.7, ln * 0.5 - 1.6), 9, 0.5)
	R._light(g, fp + fb * Vector3(0, dp + 2.4, 1.5), 9.0, 1.6)
	# Ruin: drifts on her deck, rime on the wheelhouse, icicles off the rubbing strake, ice shoved up her sides.
	_snow(s, r, fp + fb * Vector3(0.5, dp + 0.2, 2.6), Vector3(1.5, 0.5, 2.4), 1)
	_snow(s, r, fp + fb * Vector3(-0.9, dp + 1.2, -4.4), Vector3(1.0, 0.3, 1.6), 3)
	_frost(s, "ruin", fp + fb * Vector3(0, dp + 2.2, -1.75), Vector3(1.2, 0.8, 0.12), 2)
	for sd: float in [-1.0, 1.0]:
		_icicles(s, "ruin", fp + fb * Vector3(sd * (beam * 0.5 + 0.05), dp - 0.38, -5.0), fp + fb * Vector3(sd * (beam * 0.5 + 0.05), dp - 0.38, 3.4), 12, 0.3, 0.9)
		for k: int in 5:
			_frost(s, "ruin", Vector3(fp.x - 4.6 + k * 2.3, y + 0.1, fp.z + sd * (beam * 0.5 + 0.1)), Vector3(1.2, 0.45, 0.6), k + int(sd), "ice")
	TideProps.solid_box(s._groups["always"], fp, fb, Vector3(0, dp * 0.5 + 0.6, -0.3), Vector3(beam, dp + 1.2, ln))
	TideProps.solid_box(s._groups["always"], fp, fb, Vector3(0, dp + 2.0, -3.6), Vector3(beam - 1.0, 3.0, 4.6))
	# The slipway: a concrete ramp down to the cut, timber guides, a winch at its head.
	var sl: Vector3 = R.G(s, 13.0, 3.0)
	TideProps.box(a, Vector3(13.2, y + 0.02, lc.z), bs, Vector3.ZERO, Vector3(5.6, 0.36, 4.8), M("concrete"), Vector3(0, 0, -3.5), 0.05)
	for k: int in 6:
		TideProps.box(a, Vector3(11.2 + k * 0.85, y + 0.24 - k * 0.05, lc.z), bs, Vector3.ZERO, Vector3(0.14, 0.08, 4.4), M("timber2"), Vector3(0, 0, -3.5), 0.01)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, Vector3(13.2, y + 0.3, lc.z + sd * 2.5), bs, Vector3.ZERO, Vector3(5.8, 0.3, 0.3), M("timber2"), Vector3(0, 0, -3.5), 0.04)
		for k: int in 2:
			var bp := Vector3(11.4 + k * 4.2, y, lc.z + sd * 3.0)
			TideProps.pipe(a, bp, bs, Vector3(0, -0.3, 0), Vector3(0, 1.1, 0), 0.16, M("timber2"), 8)
			TideProps.pipe(a, bp, bs, Vector3(0, 1.1, 0), Vector3(0, 1.2, 0), 0.2, M("steel"), 8)
			TideProps.solid_cyl(s._groups["always"], bp, bs, Vector3.ZERO, Vector3(0, 1.2, 0), 0.25)
	var wn: Vector3 = R.G(s, 10.9, 6.4)
	TideProps.box(a, wn, bs, Vector3(0, 0.15, 0), Vector3(1.6, 0.5, 1.4), M("concrete"), Vector3.ZERO, 0.05)
	TideProps.pipe(a, wn, bs, Vector3(0, 0.9, -0.45), Vector3(0, 0.9, 0.45), 0.4, M("dark"), 14)
	TideProps.pipe(a, wn, bs, Vector3(0, 0.9, -0.38), Vector3(0, 0.9, 0.38), 0.3, M("rope"), 14)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, wn, bs, Vector3(0, 0.75, sd * 0.55), Vector3(0.9, 0.8, 0.1), M("red"), Vector3.ZERO, 0.03)
	_ring(a, M("steel"), wn + Vector3(0, 0.9, 0.75), Vector3.BACK, 0.42, 0.025, 10, 4)
	TideProps.solid_box(s._groups["always"], wn, bs, Vector3(0, 0.7, 0), Vector3(1.6, 1.4, 1.6))
	R.foot(s, wn, 1.5)
	R.foot(s, sl, 3.4)
	# The Ferry Lantern: a banded steel column on a drum base, a gallery, the lamp under a red cap.
	var tw: Vector3 = R.G(s, 11.5, 14.0)
	var th: float = 9.0
	TideProps.pipe(a, tw, bs, Vector3(0, -0.3, 0), Vector3(0, 1.1, 0), 1.5, M("concrete"), 18)
	for k: int in 5:
		var ya: float = 1.1 + k * (th - 1.1) / 5.0
		var yb: float = 1.1 + (k + 1) * (th - 1.1) / 5.0
		TideProps.pipe(a, tw, bs, Vector3(0, ya, 0), Vector3(0, yb, 0), lerpf(0.75, 0.5, (k + 0.5) / 5.0), M("red" if k % 2 == 0 else "cream"), 16)
	TideProps.pipe(a, tw, bs, Vector3(0, th, 0), Vector3(0, th + 0.16, 0), 1.45, M("steel"), 18)
	var gp: Array[Vector3] = []
	for k: int in 13:
		gp.append(Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0)) * 1.38 + Vector3(0, th + 0.16, 0))
	TideProps.rail(a, tw, bs, gp, 0.85, M("steel"))
	TideProps.pipe(a, tw, bs, Vector3(0, th + 0.16, 0), Vector3(0, th + 0.5, 0), 0.7, M("dark"), 14)
	TideProps.pipe(a, tw, bs, Vector3(0, th + 0.5, 0), Vector3(0, th + 1.6, 0), 0.62, M("glass"), 14)
	TideProps.pipe(g, tw, bs, Vector3(0, th + 0.58, 0), Vector3(0, th + 1.52, 0), 0.635, M("lamp_warm"), 14)
	TideProps.box(g, tw, bs, Vector3(0, 1.9, 0.76), Vector3(0.3, 0.3, 0.03), M("glass_lit"), Vector3.ZERO, 0.0)
	for k: int in 6:
		var ang: float = TAU * k / 6.0
		TideProps.pipe(a, tw, bs, Vector3(cos(ang), 0, sin(ang)) * 0.64 + Vector3(0, th + 0.5, 0), Vector3(cos(ang), 0, sin(ang)) * 0.64 + Vector3(0, th + 1.6, 0), 0.03, M("dark"), 4)
	TideProps.add_mesh(a, M("red"), _unit(s, "cone"), Transform3D(Basis.from_scale(Vector3(0.85, 0.75, 0.85)), tw + Vector3(0, th + 1.6 + 0.375, 0)))
	TideProps.pipe(a, tw, bs, Vector3(0, th + 2.3, 0), Vector3(0, th + 2.7, 0), 0.05, M("steel"), 5)
	TideProps.ladder(a, tw, bs, Vector3(0, 1.1, 0.8), Vector3(0, th, 0.56), 0.5, Vector3(0, 0, 1), M("steel"))
	TideProps.box(a, tw, bs, Vector3(0, 1.9, 0.72), Vector3(0.7, 1.4, 0.06), M("navy"), Vector3.ZERO, 0.02)
	R._light(g, tw + Vector3(0, th + 1.0, 0), 14.0, 2.0)
	_icicles(s, "ruin", tw + Vector3(-1.2, th, 0.8), tw + Vector3(1.2, th, 0.8), 6, 0.6, 2.2)
	_icicles(s, "ruin", tw + Vector3(-1.0, th, -1.0), tw + Vector3(-1.3, th, 0.6), 4, 0.5, 1.8)
	_frost(s, "ruin", tw + Vector3(-0.5, th + 1.0, 0.3), Vector3(0.5, 0.7, 0.55), 1)
	_frost(s, "ruin", tw + Vector3(-0.6, 4.5, 0.2), Vector3(0.45, 1.6, 0.6), 3)
	TideProps.pipe(f, tw, bs, Vector3(0, th + 0.18, 0), Vector3(0, th + 0.26, 0), 1.5, M("lamp_cool"), 18)
	TideProps.solid_cyl(s._groups["always"], tw, Basis(), Vector3.ZERO, Vector3(0, th + 1.6, 0), 1.5)
	R.foot(s, tw, 2.4)
	s.mark_landmark("lighthouse", tw, th + 2.4, 3.4)
	# North: the ticket office with its queue rail and board, an upturned skiff on trestles.
	R._cab(s, a, g, f, -3.0, -19.5, 0.0, Vector3(6.6, 2.8, 3.6), "navy")
	var qr: Vector3 = R.G(s, 2.6, -15.2)
	TideProps.rail(a, qr, bs, [Vector3(-1.6, 0, 0), Vector3(1.8, 0, 0), Vector3(1.8, 0, 1.6)] as Array[Vector3], 1.0, M("cream"))
	TideProps.solid_box(s._groups["always"], qr, bs, Vector3(0.1, 0.5, 0), Vector3(3.4, 1.0, 0.3))
	R.foot(s, qr, 2.2)
	var sk: Vector3 = R.G(s, 9.0, -18.0)
	var sb := Basis(Vector3.UP, 0.5)
	for sd: float in [-1.0, 1.0]:
		TideProps.box(a, sk, sb, Vector3(0, 0.75, sd * 1.2), Vector3(1.9, 0.1, 0.14), M("timber2"), Vector3.ZERO, 0.02)
		for ex: float in [-1.0, 1.0]:
			a.rod(M("timber2"), sk + sb * Vector3(ex * 1.0, -0.2, sd * 1.2), sk + sb * Vector3(ex * 0.6, 0.75, sd * 1.2), 0.05, 5)
	TideProps.add_mesh(a, M("#b5482f"), TideProps.hull_mesh(4.4, 1.6, 0.6), Transform3D(sb * Basis(Vector3.BACK, PI), sk + Vector3(0, 1.42, 0) + sb * Vector3(0, 0, -2.2)))
	_snow(s, a, sk + Vector3(0, 1.45, 0), Vector3(0.5, 0.12, 1.5), 2, 0.5)
	TideProps.solid_box(s._groups["always"], sk, sb, Vector3(0, 0.75, 0), Vector3(1.9, 1.5, 4.4))
	R.foot(s, sk, 2.6)
	_pile(s, a, R.G(s, -11.5, -15.8), 0.3, 3, 0.12, 4.6, "timber", "#c9772e")
	# West: the fuel tank and drums, a net and rope rack.
	R._tank(s, a, -18.0, 3.5, 1.45, 5.6, 1.1, "red")
	R._drums(s, a, r, -14.0, 9.0, 4, "navy")
	R._sledge(s, a, -18.5, 11.5, 0.6, 3.8, "drums")
	var rk: Vector3 = R.G(s, -13.0, 13.8)
	var rb := Basis(Vector3.UP, 0.9)
	for sd: float in [-1.5, 1.5]:
		TideProps.pipe(a, rk, rb, Vector3(sd, -0.2, 0), Vector3(sd, 2.0, 0), 0.06, M("timber2"), 6)
	TideProps.pipe(a, rk, rb, Vector3(-1.7, 1.95, 0), Vector3(1.7, 1.95, 0), 0.05, M("timber"), 6)
	for k: int in 5:
		_ring(a, M("rope"), rk + rb * Vector3(-1.1 + k * 0.55, 1.6, 0.03), rb * Vector3.BACK, 0.3, 0.035, 8)
	TideProps.solid_box(s._groups["always"], rk, rb, Vector3(0, 1.0, 0), Vector3(3.2, 2.0, 0.4))
	R.foot(s, rk, 2.0)


# --- Weather Hut ---------------------------------------------------------------------------------

## The weather station: the hut with its roof instruments, a radome on a drum tower, the tall
## banded instrument mast (anemometers, a vane, shields), a fenced field of white screens and
## gauges, and the balloon shed with its gas rack (a sounding balloon up on its line when restored).
static func _weather(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	var bs := Basis()
	var white: String = M("#e9eef1")
	# The hut, a roof platform with a mushroom vent and a small aerial.
	R._cab(s, a, g, f, -5.0, -19.5, 0.0, Vector3(7.6, 2.9, 4.0), "#3d5a73")
	var hut: Vector3 = R.G(s, -5.0, -19.5)
	KitProps.antenna(a, Transform3D(Basis(), hut + Vector3(-2.6, 3.3, -1.0)), 4.0, a.state)
	# The radome: a drum tower with a door and a gallery, the white ball on top.
	var rd: Vector3 = R.G(s, 8.5, -21.0)
	TideProps.pipe(a, rd, bs, Vector3(0, -0.3, 0), Vector3(0, 3.2, 0), 2.7, M("#8794a0"), 10)
	TideProps.pipe(a, rd, bs, Vector3(0, 0.0, 0), Vector3(0, 0.5, 0), 2.85, M("concrete"), 10)
	TideProps.pipe(a, rd, bs, Vector3(0, 3.2, 0), Vector3(0, 3.36, 0), 3.5, M("steel"), 20)
	var gp: Array[Vector3] = []
	for k: int in 17:
		gp.append(Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0)) * 3.42 + Vector3(0, 3.36, 0))
	TideProps.rail(a, rd, bs, gp, 0.9, M("steel"))
	TideProps.add_mesh(a, white, _unit(s, "ball"), Transform3D(Basis.from_scale(Vector3.ONE * 3.0), rd + Vector3(0, 5.6, 0)))
	for k: int in 3:
		var lat: float = [-0.25, 0.3, 0.75][k]
		_ring(a, M("#b9c4cb"), rd + Vector3(0, 5.6 + sin(lat) * 3.0, 0), Vector3.UP, cos(lat) * 3.02, 0.03, 20)
	for k: int in 6:
		var ang: float = TAU * k / 6.0 + 0.3
		var prev := Vector3.INF
		for j: int in 6:
			var lat: float = lerpf(-0.6, 1.2, j / 5.0)
			var q: Vector3 = rd + Vector3(cos(ang) * cos(lat), sin(lat), sin(ang) * cos(lat)) * 3.02 + Vector3(0, 5.6, 0)
			if prev != Vector3.INF:
				a.rod(M("#b9c4cb"), prev, q, 0.03, 4)
			prev = q
	TideProps.box(a, rd, bs, Vector3(0, 1.15, 2.62), Vector3(1.0, 2.0, 0.2), M("#3d5a73"), Vector3.ZERO, 0.03)
	TideProps.lamp(a, g, rd, bs, Vector3(0, 2.55, 2.7), Vector3.BACK, M("steel"), M("lamp_warm"))
	TideProps.ladder(a, rd, bs, Vector3(2.2, 0.0, 1.9), Vector3(2.2, 3.3, 1.9), 0.5, Vector3(0.7, 0, 0.7), M("steel"))
	_ring(f, M("lamp_cool"), rd + Vector3(0, 3.44, 0), Vector3.UP, 3.1, 0.04, 20)
	for k: int in 8:
		var ang: float = TAU * k / 8.0 + 0.2
		if absf(angle_difference(ang, PI * 0.5)) < 0.5:
			continue  # the door
		var pd := Vector3(cos(ang), 0, sin(ang))
		TideProps.pipe(a, rd, bs, pd * 2.6 + Vector3(0, 2.2, 0), pd * 2.66 + Vector3(0, 2.2, 0), 0.3, M("steel"), 10)
		TideProps.pipe(a, rd, bs, pd * 2.66 + Vector3(0, 2.2, 0), pd * 2.675 + Vector3(0, 2.2, 0), 0.23, M("glass"), 10)
		TideProps.pipe(g, rd, bs, pd * 2.675 + Vector3(0, 2.2, 0), pd * 2.69 + Vector3(0, 2.2, 0), 0.2, M("glass_lit"), 10)
	# Ruin: a frost cap, a panel gone dark, icicles round the gallery.
	_frost(s, "ruin", rd + Vector3(-0.3, 8.3, 0.2), Vector3(2.3, 0.7, 2.2), 2)
	_frost(s, "ruin", rd + Vector3(-2.4, 5.4, 1.4), Vector3(0.9, 1.6, 1.3), 4)
	TideProps.box(r, rd, Basis(Vector3.UP, 0.75), Vector3(0, 6.6, 2.72), Vector3(1.3, 1.2, 0.2), M("#20282e"), Vector3(-20.0, 0, 8.0), 0.02)
	_icicles(s, "ruin", rd + Vector3(-2.6, 3.2, 2.3), rd + Vector3(2.6, 3.2, 2.3), 9, 0.4, 1.5)
	_icicles(s, "ruin", rd + Vector3(-3.4, 3.2, -0.6), rd + Vector3(-2.6, 3.2, 2.3), 5, 0.4, 1.3)
	TideProps.solid_cyl(s._groups["always"], rd, Basis(), Vector3.ZERO, Vector3(0, 8.4, 0), 3.0)
	R.foot(s, rd, 4.2)
	# The instrument mast: red and white lattice, three cross-arms of instruments, guys, a beacon.
	var mp: Vector3 = R.G(s, -14.0, -17.5)
	var mh: float = 19.0
	TideProps.box(a, mp, bs, Vector3(0, 0.1, 0), Vector3(1.8, 0.7, 1.8), M("concrete"), Vector3.ZERO, 0.06)
	# Seven even bands, signal red and clean white (the white members a touch heavier: thin
	# white lattice vanishes against the snow and the mast read as all red).
	for k: int in 7:
		var ya: float = 0.45 + k * (mh - 0.45) / 7.0
		var yb: float = 0.45 + (k + 1) * (mh - 0.45) / 7.0
		var wht: bool = k % 2 == 1
		TideProps.tower(a, mp, bs, Vector3.ZERO, ya, yb, lerpf(0.62, 0.26, k / 7.0), lerpf(0.62, 0.26, (k + 1) / 7.0), 3, white if wht else M("#c23a2b"), 0.115 if wht else 0.085, 0.9 if wht else 1.3)
	var arms: Array = [[6.5, 0.0], [11.5, PI * 0.5], [16.0, 0.0]]
	for i: int in arms.size():
		var ay: float = float(arms[i][0])
		var ab := Basis(Vector3.UP, float(arms[i][1]))
		# The top arm is the one that went: hanging by a stay when ruined, new when restored.
		var b: KitMesh.Builder = g if i == 2 else a
		b.rod(M("steel"), mp + ab * Vector3(-1.7, ay, 0), mp + ab * Vector3(1.7, ay, 0), 0.045, 6)
		_anemometer(s, b, mp + ab * Vector3(1.7, ay, 0))
		_vane(b, mp + ab * Vector3(-1.7, ay, 0), 0.7 + i)
		for j: int in 4:
			TideProps.pipe(b, mp + ab * Vector3(0.9, ay - 0.5 + j * 0.09, 0), Basis(), Vector3.ZERO, Vector3(0, 0.04, 0), 0.15 - j * 0.012, white, 10)
		b.rod(M("steel"), mp + ab * Vector3(0.9, ay, 0), mp + ab * Vector3(0.9, ay - 0.5, 0), 0.02, 4)
	r.rod(M("steel"), mp + Vector3(0.2, 16.0, 0), mp + Vector3(1.5, 12.9, 0.5), 0.045, 6)
	_anemometer(s, r, mp + Vector3(1.5, 12.7, 0.5))
	r.rod(M("dark"), mp + Vector3(0.1, 17.5, 0), mp + Vector3(0.9, 14.4, 0.3), 0.012, 3)
	for k: int in 3:
		var ang: float = TAU * k / 3.0 + 1.0
		var gd := Vector3(cos(ang), 0, sin(ang)) * 9.0
		gd.y = s.ground_y(mp.x + gd.x, mp.z + gd.z) - mp.y
		a.rod(M("dark"), mp + Vector3(0, mh * 0.82, 0), mp + gd, 0.014, 3)
		a.rod(M("dark"), mp + Vector3(0, mh * 0.45, 0), mp + gd, 0.014, 3)
		TideProps.box(a, mp, bs, gd + Vector3(0, 0.15, 0), Vector3(0.5, 0.35, 0.5), M("concrete"), Vector3.ZERO, 0.03)
	TideProps.pipe(a, mp, bs, Vector3(0, mh, 0), Vector3(0, mh + 1.2, 0), 0.03, M("steel"), 5)
	TideProps.pipe(g, mp, bs, Vector3(0, mh, 0), Vector3(0, mh + 0.3, 0), 0.16, M("lamp_red"), 8)
	# Marker lamps at each cross-arm and a lit instrument box at the foot; a cool line in the future.
	for ay: float in [6.5, 11.5, 16.0]:
		for k: int in 3:
			var ang: float = TAU * k / 3.0 + 0.5
			var rr: float = lerpf(0.62, 0.26, ay / mh) + 0.06
			TideProps.pipe(g, mp, bs, Vector3(cos(ang) * rr, ay + 0.2, sin(ang) * rr), Vector3(cos(ang) * rr, ay + 0.36, sin(ang) * rr), 0.07, M("lamp_red"), 6)
		_ring(f, M("lamp_cool"), mp + Vector3(0, ay - 0.12, 0), Vector3.UP, lerpf(0.62, 0.26, ay / mh) + 0.1, 0.025, 10)
	TideProps.box(a, mp, bs, Vector3(0.0, 1.25, 0.75), Vector3(0.7, 0.9, 0.35), M("#3d5a73"), Vector3.ZERO, 0.03)
	TideProps.box(g, mp, bs, Vector3(0.0, 1.4, 0.935), Vector3(0.4, 0.22, 0.02), M("glass_lit"), Vector3.ZERO, 0.0)
	# Rime feathers on the windward side (ruin).
	for k: int in 6:
		_frost(s, "ruin", mp + Vector3(-0.3 + k * 0.03, 3.0 + k * 2.8, 0.05), Vector3(0.3 - k * 0.02, 0.75, 0.14), k)
	TideProps.solid_cyl(s._groups["always"], mp, Basis(), Vector3.ZERO, Vector3(0, mh, 0), 0.8)
	R.foot(s, mp, 1.8)
	s.mark_landmark("radio_mast", mp, mh + 0.3, 2.8)
	# East: the instrument field. A low white fence with a gate gap toward the yard.
	var fc: Vector3 = R.G(s, 18.0, 6.5)
	var hx: float = 5.0
	var hz: float = 5.4
	var corners: Array[Vector3] = [Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz), Vector3(hx, 0, hz), Vector3(-hx, 0, hz)]
	for c: int in 4:
		var c0: Vector3 = corners[c]
		var c1: Vector3 = corners[(c + 1) % 4]
		var n: int = int(c0.distance_to(c1) / 1.8)
		for k: int in n:
			var q: Vector3 = fc + c0.lerp(c1, float(k) / n)
			q.y = s.ground_y(q.x, q.z)
			TideProps.box(a, q, bs, Vector3(0, 0.5, 0), Vector3(0.1, 1.3, 0.1), white, Vector3.ZERO, 0.02)
			if c == 3 and k == 2:
				continue  # the gate
			var q1: Vector3 = fc + c0.lerp(c1, float(k + 1) / n)
			q1.y = s.ground_y(q1.x, q1.z)
			for hgt: float in [0.55, 1.0]:
				a.rod(white, q + Vector3(0, hgt, 0), q1 + Vector3(0, hgt, 0), 0.028, 4)
	TideProps.solid_box(s._groups["always"], fc, bs, Vector3(0, 0.6, -hz), Vector3(hx * 2.0, 1.2, 0.3))
	TideProps.solid_box(s._groups["always"], fc, bs, Vector3(0, 0.6, hz), Vector3(hx * 2.0, 1.2, 0.3))
	TideProps.solid_box(s._groups["always"], fc, bs, Vector3(hx, 0.6, 0), Vector3(0.3, 1.2, hz * 2.0))
	TideProps.solid_box(s._groups["always"], fc, bs, Vector3(-hx, 0.6, -3.3), Vector3(0.3, 1.2, 4.2))
	TideProps.solid_box(s._groups["always"], fc, bs, Vector3(-hx, 0.6, 4.0), Vector3(0.3, 1.2, 2.8))
	R.foot(s, fc, 7.4)
	_screen(s, a, fc + Vector3(-2.2, 0, -2.6), Basis(Vector3.UP, 0.1), true)
	_screen(s, a, fc + Vector3(2.2, 0, -1.4), Basis(Vector3.UP, -0.15), true)
	_screen(s, g, fc + Vector3(0.2, 0, 2.8), Basis(Vector3.UP, 0.05), false)
	var fl: Vector3 = fc + Vector3(0.6, 0, 2.9)
	fl.y = s.ground_y(fl.x, fl.z)
	_screen(s, r, fl + Vector3(0, 0.45, 0), Basis(Vector3.UP, 0.6) * Basis(Vector3.BACK, deg_to_rad(84.0)), false, false)
	_bank(s, "ruin", fl + Vector3(0.9, 0.1, 0.2), Vector3(1.2, 0.4, 0.9), 2)
	# Rain gauge, snow stake, sunshine recorder, a small mast of its own.
	var rg: Vector3 = fc + Vector3(-3.2, 0, 1.2)
	rg.y = s.ground_y(rg.x, rg.z)
	TideProps.pipe(a, rg, bs, Vector3(0, 0, 0), Vector3(0, 0.9, 0), 0.2, M("steel"), 12)
	TideProps.pipe(a, rg, bs, Vector3(0, 0.9, 0), Vector3(0, 1.1, 0), 0.26, M("#b08a3a"), 12)
	var sk: Vector3 = fc + Vector3(3.4, 0, 3.2)
	sk.y = s.ground_y(sk.x, sk.z)
	for k: int in 8:
		TideProps.pipe(a, sk, bs, Vector3(0, k * 0.3, 0), Vector3(0, k * 0.3 + 0.3, 0), 0.05, M("red" if k % 2 else "#e9eef1"), 6)
	var sr: Vector3 = fc + Vector3(3.2, 0, -4.0)
	sr.y = s.ground_y(sr.x, sr.z)
	TideProps.pipe(a, sr, bs, Vector3(0, -0.2, 0), Vector3(0, 1.3, 0), 0.07, M("concrete"), 8)
	TideProps.add_mesh(a, M("glass"), _unit(s, "ball"), Transform3D(Basis.from_scale(Vector3.ONE * 0.16), sr + Vector3(0, 1.5, 0)))
	TideProps.pipe(a, sr, bs, Vector3(0, 1.3, 0), Vector3(0, 1.36, 0), 0.2, M("#b08a3a"), 10)
	var sm: Vector3 = fc + Vector3(-0.2, 0, -4.2)
	sm.y = s.ground_y(sm.x, sm.z)
	TideProps.pipe(a, sm, bs, Vector3(0, -0.2, 0), Vector3(0, 3.2, 0), 0.04, M("steel"), 6)
	_anemometer(s, a, sm + Vector3(0, 3.2, 0))
	KitProps.solar_panel(g, Transform3D(Basis(Vector3.UP, PI * 0.5), fc + Vector3(3.6, s.ground_y(fc.x + 3.6, fc.z + 0.6) - fc.y, 0.6)), Vector2(2.0, 1.2), "restored", 1.0)
	R._light(g, fc + Vector3(-1.0, 2.4, 0.5), 7.0, 1.0)
	# West: the balloon shed, tall doors toward the yard, the gas rack, the launch ring.
	var sh: Vector3 = R.G(s, -18.5, 6.0)
	var sbs := Basis(Vector3.UP, PI * 0.5)
	var sw: float = 5.2
	var sd_: float = 5.0
	var shh: float = 5.8
	var paint: String = M("#a8452f")
	TideProps.box(a, sh, sbs, Vector3(0, 0.0, 0), Vector3(sw + 0.3, 0.6, sd_ + 0.3), M("concrete"), Vector3.ZERO, 0.05)
	TideProps.box(a, sh, sbs, Vector3(0, 0.3 + shh * 0.5, 0), Vector3(sw, shh, sd_), paint, Vector3.ZERO, 0.05)
	for sd: float in [-1.0, 1.0]:
		TideProps.ribs(a, sh, sbs, Vector3(sd * sw * 0.5, 0.3 + shh * 0.5, -sd_ * 0.5 + 0.3), Vector3(sd * sw * 0.5, 0.3 + shh * 0.5, sd_ * 0.5 - 0.3), 8, shh - 0.3, Vector3(sd, 0, 0), paint)
	TideProps.box(a, sh, sbs, Vector3(0, 0.3 + shh + 0.35, 0), Vector3(sw + 0.6, 0.18, sd_ + 0.7), M("#4a4f55"), Vector3(-7.0, 0, 0), 0.04)
	TideProps.box(a, sh, sbs, Vector3(0, 0.3 + shh + 0.55, 0), Vector3(sw + 0.3, 0.22, sd_ + 0.3), M("snow"), Vector3(-7.0, 0, 0), 0.1)
	# The door opening (dark inside), frame, and the two tall leaves.
	TideProps.box(a, sh, sbs, Vector3(0, 0.3 + 2.45, sd_ * 0.5 + 0.02), Vector3(3.5, 4.9, 0.1), M("cream"), Vector3.ZERO, 0.03)
	TideProps.box(a, sh, sbs, Vector3(0, 0.3 + 2.35, sd_ * 0.5 + 0.05), Vector3(3.1, 4.7, 0.08), M("#1b2329"), Vector3.ZERO, 0.0)
	for sd: float in [-1.0, 1.0]:
		# Ruin: frozen ajar. Restored: folded back flat against the wall.
		var hinge := Vector3(sd * 1.55, 0.3 + 2.35, sd_ * 0.5 + 0.12)
		var open_r := Basis(Vector3.UP, sd * deg_to_rad(18.0 if sd > 0.0 else 42.0))
		TideProps.box(r, sh + sbs * hinge, sbs * open_r, Vector3(-sd * 0.78, 0, 0.03), Vector3(1.55, 4.7, 0.08), M("#59707f"), Vector3.ZERO, 0.02)
		TideProps.box(r, sh + sbs * hinge, sbs * open_r, Vector3(-sd * 0.78, 0, 0.08), Vector3(1.3, 0.1, 0.03), M("cream"), Vector3(0, 0, 55.0), 0.0)
		var open_g := Basis(Vector3.UP, sd * deg_to_rad(172.0))
		TideProps.box(g, sh + sbs * hinge, sbs * open_g, Vector3(-sd * 0.78, 0, 0.03), Vector3(1.55, 4.7, 0.08), M("#59707f"), Vector3.ZERO, 0.02)
	TideProps.box(g, sh, sbs, Vector3(0, 0.3 + 4.5, sd_ * 0.5 + 0.1), Vector3(2.4, 0.07, 0.05), M("lamp_warm"), Vector3.ZERO, 0.0)
	R._light(g, sh + sbs * Vector3(0, 3.0, sd_ * 0.5 + 1.5), 8.0, 1.5)
	_snow(s, r, sh + sbs * Vector3(0.3, 0.5, sd_ * 0.5 + 0.9), Vector3(1.3, 0.6, 1.0), 1)
	_icicles(s, "ruin", sh + sbs * Vector3(-sw * 0.5, 0.3 + shh + 0.1, sd_ * 0.5 + 0.4), sh + sbs * Vector3(sw * 0.5, 0.3 + shh + 0.1, sd_ * 0.5 + 0.4), 9, 0.4, 1.4)
	TideProps.solid_box(s._groups["always"], sh, sbs, Vector3(0, 3.0, 0), Vector3(sw, 6.0, sd_))
	R.foot(s, sh, 4.4)
	# The gas rack: six cylinders upright in a frame.
	var gk: Vector3 = R.G(s, -14.6, 11.4)
	var gb := Basis(Vector3.UP, 0.4)
	TideProps.box(a, gk, gb, Vector3(0, 0.08, 0), Vector3(2.4, 0.16, 0.9), M("steel"), Vector3.ZERO, 0.02)
	for k: int in 6:
		var cx: float = -0.95 + k * 0.38
		TideProps.pipe(a, gk, gb, Vector3(cx, 0.16, 0), Vector3(cx, 1.6, 0), 0.16, M("red" if k != 2 else "#e9eef1"), 10)
		TideProps.pipe(a, gk, gb, Vector3(cx, 1.6, 0), Vector3(cx, 1.78, 0), 0.07, M("steel"), 6)
	for hgt: float in [0.7, 1.3]:
		TideProps.box(a, gk, gb, Vector3(0, hgt, 0.2), Vector3(2.4, 0.06, 0.04), M("steel"), Vector3.ZERO, 0.0)
	TideProps.solid_box(s._groups["always"], gk, gb, Vector3(0, 0.9, 0), Vector3(2.4, 1.8, 0.9))
	R.foot(s, gk, 1.6)
	# The launch ring, and the balloon: limp on the ring when ruined, up on its line when restored.
	var lp: Vector3 = R.G(s, -13.2, 6.6)
	TideProps.pipe(a, lp, bs, Vector3(0, -0.1, 0), Vector3(0, 0.08, 0), 1.3, M("concrete"), 20)
	_ring(a, M("#c9772e"), lp + Vector3(0, 0.1, 0), Vector3.UP, 1.05, 0.03, 20)
	TideProps.add_mesh(r, M("#d9d5c8"), s._lumpy(3, 0.3, 1.4), Transform3D(Basis.from_scale(Vector3(1.0, 0.14, 0.75)), lp + Vector3(0.1, 0.14, 0)))
	var bl: Vector3 = lp + Vector3(0.9, 9.0, -0.4)
	TideProps.add_mesh(g, M("#f1efe8"), _unit(s, "ball"), Transform3D(Basis.from_scale(Vector3(0.95, 1.08, 0.95)), bl))
	TideProps.add_mesh(g, M("#f1efe8"), _unit(s, "cone"), Transform3D(Basis(Vector3.RIGHT, PI) * Basis.from_scale(Vector3(0.36, 0.5, 0.36)), bl - Vector3(0, 1.15, 0)))
	g.rod(M("dark"), bl - Vector3(0, 1.4, 0), lp + Vector3(0, 0.1, 0), 0.012, 3)
	TideProps.box(g, bl - Vector3(0.12, 3.6, -0.05), bs, Vector3.ZERO, Vector3(0.24, 0.3, 0.2), white, Vector3.ZERO, 0.03)
	R.foot(s, lp, 1.6)
	# A wind sock on a pole by the launch plate's corner: limp and iced, then flying.
	var wp: Vector3 = R.G(s, 10.5, -13.5)
	TideProps.pipe(a, wp, bs, Vector3(0, -0.2, 0), Vector3(0, 5.2, 0), 0.06, M("steel"), 6)
	_ring(a, M("steel"), wp + Vector3(0.22, 5.0, 0), Vector3.RIGHT, 0.24, 0.02, 8)
	for k: int in 4:
		g.rod(M("#c9772e" if k % 2 == 0 else "#e9eef1"), wp + Vector3(0.22 + k * 0.4, 5.0 - k * 0.04, 0), wp + Vector3(0.62 + k * 0.4, 4.96 - k * 0.04, 0), 0.22 - k * 0.035, 8)
		r.rod(M("#c9772e" if k % 2 == 0 else "#e9eef1"), wp + Vector3(0.24 + k * 0.03, 4.9 - k * 0.38, 0), wp + Vector3(0.27 + k * 0.03, 4.52 - k * 0.38, 0), 0.19 - k * 0.03, 8)
	TideProps.solid_cyl(s._groups["always"], wp, bs, Vector3.ZERO, Vector3(0, 5.0, 0), 0.15)
	R.foot(s, wp, 0.8)
	R._drums(s, a, r, 12.6, 14.6, 3, "#3d5a73")
	R._sledge(s, a, -19.0, 13.5, 0.4, 3.6, "")


## A cup anemometer on top of a short spindle at p.
static func _anemometer(s: RimeHubSite, b: KitMesh.Builder, p: Vector3) -> void:
	b.rod(M("steel"), p, p + Vector3(0, 0.4, 0), 0.025, 4)
	for k: int in 3:
		var ang: float = TAU * k / 3.0 + 0.5
		var q: Vector3 = p + Vector3(cos(ang) * 0.34, 0.4, sin(ang) * 0.34)
		b.rod(M("steel"), p + Vector3(0, 0.4, 0), q, 0.014, 3)
		TideProps.add_mesh(b, M("#20282e"), _unit(s, "ball"), Transform3D(Basis.from_scale(Vector3.ONE * 0.1), q))


## A wind vane: an arrow with a tail fin on a spindle at p.
static func _vane(b: KitMesh.Builder, p: Vector3, yaw: float) -> void:
	var vb := Basis(Vector3.UP, yaw)
	b.rod(M("steel"), p, p + Vector3(0, 0.45, 0), 0.025, 4)
	b.rod(M("steel"), p + Vector3(0, 0.45, 0) + vb * Vector3(-0.5, 0, 0), p + Vector3(0, 0.45, 0) + vb * Vector3(0.5, 0, 0), 0.016, 4)
	TideProps.box(b, p + Vector3(0, 0.45, 0), vb, Vector3(-0.42, 0, 0), Vector3(0.3, 0.26, 0.015), M("red"), Vector3.ZERO, 0.0)
	TideProps.box(b, p + Vector3(0, 0.45, 0), vb, Vector3(0.5, 0, 0), Vector3(0.1, 0.08, 0.02), M("red"), Vector3.ZERO, 0.0)


## A louvred instrument screen on four legs (base at p).
static func _screen(s: RimeHubSite, b: KitMesh.Builder, p: Vector3, bs: Basis, collide: bool, snow: bool = true) -> void:
	if collide or snow:
		p.y = s.ground_y(p.x, p.z)
	var white: String = M("#eef2f4")
	for c: int in 4:
		var lx: float = (c % 2 - 0.5) * 0.74
		var lz: float = (c / 2 - 0.5) * 0.54
		b.rod(M("#c9d2d8"), p + bs * Vector3(lx * 1.25, -0.2, lz * 1.25), p + bs * Vector3(lx, 1.25, lz), 0.03, 4)
	TideProps.box(b, p, bs, Vector3(0, 1.6, 0), Vector3(0.86, 0.72, 0.64), white, Vector3.ZERO, 0.03)
	for k: int in 5:
		TideProps.box(b, p, bs, Vector3(0, 1.33 + k * 0.135, 0), Vector3(0.9, 0.035, 0.68), M("#b4c0c8"), Vector3.ZERO, 0.0)
	TideProps.box(b, p, bs, Vector3(0, 2.02, 0), Vector3(1.04, 0.07, 0.84), white, Vector3(6.0, 0, 0), 0.02)
	if snow:
		_snow(s, b, p + bs * Vector3(0, 2.1, 0), Vector3(0.42, 0.1, 0.34), 1)
	if collide:
		TideProps.solid_box(s._groups["always"], p, bs, Vector3(0, 1.0, 0), Vector3(0.9, 2.0, 0.7))


# --- Pipe Bend -----------------------------------------------------------------------------------

## Where the heat main turns: the lagged pipeline comes down from the north on trestles, swings
## through a big flanged elbow on a thrust block and runs out east through an expansion loop;
## a gin-pole derrick stands over the elbow with a spare section on its hook, a valve house with
## a handwheel and a bypass, a stack of spare sections. Icicles and a torn jacket, then steam
## at the joints.
static func _bend(s: RimeHubSite, a: KitMesh.Builder, r: KitMesh.Builder, g: KitMesh.Builder, f: KitMesh.Builder) -> void:
	var bs := Basis()
	var rad: float = 0.8
	var lag: String = M("#b7c1c7")
	var flg: String = M("#8c3b2e")
	var c: Vector3 = R.G(s, 1.0, -30.0)
	var py: float = R.G(s, -8.0, -27.0).y + 3.1
	var cr: float = 9.0
	const EN := 12  # the elbow's mitred segments
	var hero: String = M("#c9772e")  # the elbow's own jacket: the bend is what the place is named for
	# The run's centre line: north leg (with a rise-and-fall loop), the elbow, the east leg with
	# its loop out toward the yard, both ends diving under the snow.
	var pts: Array[Vector3] = [Vector3(-8.0, -1.0, -43.5), Vector3(-8.0, py, -40.0), Vector3(-8.0, py, -36.6), Vector3(-8.0, py + 2.6, -36.6), Vector3(-8.0, py + 2.6, -32.6), Vector3(-8.0, py, -32.6)]
	for k: int in EN + 1:
		var ang: float = PI - k * (PI * 0.5) / EN
		pts.append(Vector3(c.x + cos(ang) * cr, py, c.z + sin(ang) * cr))
	var elbow0: int = 5
	pts.append_array([Vector3(11.0, py, -21.0), Vector3(11.0, py, -17.2), Vector3(19.0, py, -17.2), Vector3(19.0, py, -21.0), Vector3(36.5, py, -21.0), Vector3(40.5, -1.0, -21.0)])
	for i: int in pts.size() - 1:
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var ln: float = p0.distance_to(p1)
		var dir: Vector3 = (p1 - p0) / ln
		if i > elbow0 and i <= elbow0 + EN:
			# The elbow: a fatter orange jacket with a white band through the middle of the turn,
			# a steel strap on every mitre, and a heavy bolted flange at each end.
			var e: int = i - elbow0 - 1
			var band: bool = e == EN / 2 - 1 or e == EN / 2
			TideProps.pipe(a, Vector3.ZERO, bs, p0 - dir * 0.06, p1 + dir * 0.06, rad + 0.16, M("#eef1f1") if band else hero, 18)
			TideProps.pipe(a, Vector3.ZERO, bs, p1 - dir * 0.05, p1 + dir * 0.05, rad + 0.2, M("steel"), 18)
			if e == 0 or e == EN - 1:
				var fp: Vector3 = p0 if e == 0 else p1
				var fd: Vector3 = Vector3(0, 0, 1) if e == 0 else Vector3(1, 0, 0)
				TideProps.pipe(a, Vector3.ZERO, bs, fp - fd * 0.2, fp + fd * 0.2, rad + 0.42, flg, 20)
				TideProps.pipe(a, Vector3.ZERO, bs, fp - fd * 0.03, fp + fd * 0.03, rad + 0.46, M("dark"), 20)
				var side: Vector3 = fd.cross(Vector3.UP)
				for bk: int in 12:
					var ba: float = TAU * bk / 12.0
					var bo: Vector3 = (side * cos(ba) + Vector3.UP * sin(ba)) * (rad + 0.3)
					TideProps.pipe(a, Vector3.ZERO, bs, fp + bo - fd * 0.27, fp + bo + fd * 0.27, 0.055, M("steel"), 6)
			continue
		TideProps.pipe(a, Vector3.ZERO, bs, p0, p1, rad, lag, 16)
		# A flange pair at every joint, cladding straps along the long runs.
		TideProps.pipe(a, Vector3.ZERO, bs, p1 - dir * 0.14, p1 + dir * 0.02, rad + 0.14, flg, 16)
		if i > 0:
			TideProps.pipe(a, Vector3.ZERO, bs, p0 - dir * 0.02, p0 + dir * 0.14, rad + 0.14, flg, 16)
		var n: int = int(ln / 2.2)
		for k: int in range(1, n + 1):
			var q: Vector3 = p0.lerp(p1, float(k) / (n + 1))
			TideProps.pipe(a, Vector3.ZERO, bs, q - dir * 0.05, q + dir * 0.05, rad + 0.035, M("steel"), 16)
		# Nobody walks into it, but the camera did: it filled the picture from under the run.
		if absf(dir.y) < 0.1:
			var run := Node3D.new()
			s._groups["always"].add_child(run)
			run.transform = Transform3D(Basis(Vector3.UP.cross(dir), Vector3.UP, dir), p0.lerp(p1, 0.5))
			YardArt.view_wall(run, Vector3(rad * 2.0, rad * 2.0, ln), Vector3.ZERO)
		# Snow lying along the top of the level runs.
		if absf(dir.y) < 0.1 and ln > 3.0:
			_snow(s, a, p0.lerp(p1, 0.5) + Vector3(0, rad - 0.02, 0), Vector3(ln * 0.42 if absf(dir.x) > 0.5 else 0.5, 0.16, 0.5 if absf(dir.x) > 0.5 else ln * 0.42), i)
	# Trestles under the runs (none in the lanes), posts under the loop's corners.
	for tp: Vector3 in [Vector3(-8.0, py, -38.6), Vector3(-8.0, py, -31.4), Vector3(4.4, py, -21.0), Vector3(9.4, py, -21.0), Vector3(20.6, py, -21.0), Vector3(26.5, py, -21.0)]:
		_trestle(s, a, tp, Vector3(0, 0, 1) if absf(tp.x + 8.0) < 0.1 else Vector3(1, 0, 0), rad)
	_trestle(s, a, Vector3(15.0, py, -17.2), Vector3(1, 0, 0), rad)
	for q: Vector3 in [Vector3(-8.0, py + 2.6, -34.6)]:
		_trestle(s, a, q, Vector3(0, 0, 1), rad, false)
	# The thrust block under the elbow: concrete, a saddle, two straps.
	var em: Vector3 = Vector3(c.x + cos(PI * 0.75) * cr, 0, c.z + sin(PI * 0.75) * cr)
	em.y = s.ground_y(em.x, em.z)
	var eb := Basis(Vector3.UP, PI * 0.25)
	TideProps.box(a, em, eb, Vector3(0, 0.9, 0), Vector3(3.4, 2.6, 2.6), M("concrete"), Vector3.ZERO, 0.1)
	TideProps.box(a, em, eb, Vector3(0, 0.1, 0), Vector3(4.4, 0.8, 3.4), M("concrete"), Vector3.ZERO, 0.08)
	TideProps.box(a, em, eb, Vector3(0, 0.52, 1.72), Vector3(4.4, 0.05, 0.2), "hazard", Vector3.ZERO, 0.0)
	for sd: float in [-1.0, 1.0]:
		_ring(a, M("dark"), Vector3(em.x, py, em.z) + eb * Vector3(sd * 0.9, 0, 0), eb * Vector3.RIGHT, rad + 0.22, 0.07, 16)
		# The saddle's cheeks up to the pipe, and the strap's two hold-down bolts.
		TideProps.box(a, em, eb, Vector3(sd * 0.9, 2.2 + (py - em.y - 2.2 - rad) * 0.5, 0), Vector3(0.25, maxf(py - em.y - 2.2 - rad + 0.5, 0.3), 2.2), M("concrete"), Vector3.ZERO, 0.03)
	# The elbow shows warm seams when the main runs again; a thin cool line in the future.
	for k: int in [1, EN / 2, EN - 1]:
		var jp: Vector3 = pts[elbow0 + 1 + k]
		var jd: Vector3 = (pts[elbow0 + 2 + k] - pts[elbow0 + k]).normalized()
		TideProps.pipe(g, Vector3.ZERO, bs, jp - jd * 0.03, jp + jd * 0.03, rad + 0.215, M("lamp_warm"), 18)
		TideProps.pipe(f, Vector3.ZERO, bs, jp - jd * 0.035, jp + jd * 0.035, rad + 0.22, M("lamp_cool"), 18)
	TideProps.solid_box(s._groups["always"], em, eb, Vector3(0, 1.1, 0), Vector3(3.6, 2.2, 2.8))
	R.foot(s, em, 3.4)
	# The Pipe Derrick: a three-legged gin pole over the elbow, a head block, a chain hoist with
	# a spare section on the hook.
	var dh: float = 15.5
	var apex: Vector3 = em + Vector3(0, dh, 0)
	var legs: Array[Vector3] = []
	for k: int in 3:
		var ang: float = TAU * k / 3.0 + 0.95
		var ft: Vector3 = em + Vector3(cos(ang), 0, sin(ang)) * 7.4
		ft.y = s.ground_y(ft.x, ft.z)
		legs.append(ft)
		a.rod(M("#c9772e"), ft - Vector3(0, 0.3, 0), apex, 0.24, 8)
		a.rod(M("cream"), ft.lerp(apex, 0.3), ft.lerp(apex, 0.36), 0.265, 8)
		TideProps.box(a, ft, Basis(Vector3.UP, -ang), Vector3(0, 0.15, 0), Vector3(1.5, 0.5, 1.5), M("concrete"), Vector3.ZERO, 0.06)
		TideProps.solid_cyl(s._groups["always"], ft, Basis(), Vector3.ZERO, ft.lerp(apex, 0.2) - ft, 0.45)
		R.foot(s, ft, 1.4)
	for k: int in 3:
		a.rod(M("#c9772e"), legs[k].lerp(apex, 0.52), legs[(k + 1) % 3].lerp(apex, 0.52), 0.09, 5)
		a.rod(M("steel"), legs[k].lerp(apex, 0.52), legs[(k + 1) % 3].lerp(apex, 0.8), 0.05, 4)
	TideProps.box(a, apex, bs, Vector3(0, 0.1, 0), Vector3(1.3, 1.1, 1.3), M("#3d5a73"), Vector3.ZERO, 0.1)
	TideProps.pipe(a, apex, bs, Vector3(-0.2, -0.6, 0), Vector3(0.2, -0.6, 0), 0.5, M("dark"), 16)
	TideProps.pipe(a, apex, bs, Vector3(0, 0.65, 0), Vector3(0, 1.5, 0), 0.05, M("steel"), 5)
	TideProps.pipe(g, apex, bs, Vector3(0, 1.5, 0), Vector3(0, 1.8, 0), 0.16, M("lamp_red"), 8)
	for k: int in 4:
		var hb := Basis(Vector3.UP, k * PI * 0.5)
		TideProps.box(g, apex, hb, Vector3(0, 0.2, 0.66), Vector3(0.7, 0.4, 0.02), M("glass_lit"), Vector3.ZERO, 0.0)
	# Rungs up one leg and a little crow's nest.
	for k: int in 16:
		var q: Vector3 = legs[0].lerp(apex, 0.08 + k * 0.05)
		a.rod(M("steel"), q + Vector3(-0.35, 0, 0.2), q + Vector3(0.35, 0, -0.2), 0.02, 3)
	# The hook block and the spare section slung under it (hanging crooked and iced when ruined).
	var hk: Vector3 = apex + Vector3(1.6, -7.2, 1.4)
	a.rod(M("dark"), apex + Vector3(0.2, -0.9, 0.1), hk + Vector3(0, 0.5, 0), 0.03, 4)
	TideProps.box(a, hk, bs, Vector3(0, 0.25, 0), Vector3(0.4, 0.6, 0.3), "hazard", Vector3.ZERO, 0.05)
	var sb := Basis(Vector3.UP, PI * 0.25) * Basis(Vector3.BACK, deg_to_rad(9.0))
	var sp: Vector3 = hk + Vector3(0, -1.9, 0)
	TideProps.pipe(a, sp, sb, Vector3(-1.5, 0, 0), Vector3(1.5, 0, 0), rad, lag, 16)
	for sd: float in [-1.0, 1.0]:
		TideProps.pipe(a, sp, sb, Vector3(sd * 1.5, 0, 0), Vector3(sd * 1.36, 0, 0), rad + 0.14, flg, 16)
		a.rod(M("dark"), hk, sp + sb * Vector3(sd * 1.0, rad, 0), 0.025, 4)
		TideProps.pipe(a, sp, sb, Vector3(sd * 1.0 - 0.04, 0, 0), Vector3(sd * 1.0 + 0.04, 0, 0), rad + 0.03, M("dark"), 16)
	_icicles(s, "ruin", sp + sb * Vector3(-1.4, -rad + 0.1, 0), sp + sb * Vector3(1.4, -rad + 0.1, 0), 7, 0.5, 1.8)
	_frost(s, "ruin", apex + Vector3(0, 0.6, 0), Vector3(0.9, 0.5, 0.9), 2)
	_frost(s, "ruin", sp + Vector3(0, rad, 0), Vector3(1.3, 0.3, 0.7), 4)
	for k: int in 3:
		TideProps.lamp(a, g, legs[k].lerp(apex, 0.52), Basis(), Vector3(0, -0.2, 0), (em - legs[k]).normalized() * Vector3(1, 0, 1), M("steel"), M("lamp_warm"))
	TideProps.pipe(f, apex, bs, Vector3(0, -0.5, 0), Vector3(0, -0.42, 0), 0.9, M("lamp_cool"), 12)
	s.mark_landmark("crane", em, dh + 1.6, 6.2)
	# The line valve on the east leg: a gate valve with a big handwheel, a bypass down to the
	# valve house.
	var vp := Vector3(6.9, py, -21.0)
	TideProps.box(a, vp, bs, Vector3(0, 0, 0), Vector3(0.9, 2.2, 2.2), flg, Vector3.ZERO, 0.12)
	TideProps.box(a, vp, bs, Vector3(0, 1.5, 0), Vector3(0.6, 1.0, 0.9), flg, Vector3.ZERO, 0.08)
	TideProps.pipe(a, vp, bs, Vector3(0, 2.0, 0), Vector3(0, 3.1, 0), 0.07, M("steel"), 6)
	_ring(a, M("red"), vp + Vector3(0, 3.1, 0), Vector3.UP, 0.85, 0.05, 14, 5)
	R._shed(s, a, g, f, 3.2, -15.6, 0.0, Vector3(4.6, 3.0, 3.6), "#59707f", "orange")
	var vh: Vector3 = R.G(s, 3.2, -15.6)
	TideProps.pipe(a, Vector3.ZERO, bs, Vector3(5.6, py - rad, -21.0), Vector3(5.6, vh.y + 1.6, -21.0), 0.22, lag, 10)
	TideProps.pipe(a, Vector3.ZERO, bs, Vector3(5.6, vh.y + 1.6, -21.0), Vector3(5.6, vh.y + 1.6, -17.3), 0.22, lag, 10)
	TideProps.pipe(a, Vector3.ZERO, bs, Vector3(5.6, vh.y + 1.6, -17.3), Vector3(5.2, vh.y + 1.6, -17.3), 0.22, lag, 10)
	_ring(a, M("red"), Vector3(5.6, vh.y + 2.1, -19.0), Vector3.UP, 0.32, 0.03, 10, 4)
	TideProps.pipe(a, Vector3.ZERO, bs, Vector3(5.6, vh.y + 1.6, -19.0), Vector3(5.6, vh.y + 2.1, -19.0), 0.04, M("steel"), 5)
	TideProps.box(a, Vector3(5.6, vh.y + 1.6, -19.0), bs, Vector3.ZERO, Vector3(0.6, 0.6, 0.5), flg, Vector3.ZERO, 0.08)
	TideProps.solid_cyl(s._groups["always"], Vector3(5.6, vh.y, -20.0), bs, Vector3.ZERO, Vector3(0, 2.0, 0), 0.4)
	# Gauges on a stand by the valve house door.
	var gs: Vector3 = R.G(s, 0.2, -13.4)
	TideProps.pipe(a, gs, bs, Vector3(0, -0.2, 0), Vector3(0, 1.5, 0), 0.05, M("steel"), 6)
	TideProps.box(a, gs, bs, Vector3(0, 1.6, 0), Vector3(1.0, 0.5, 0.12), M("#3d5a73"), Vector3.ZERO, 0.03)
	for sd: float in [-1.0, 1.0]:
		TideProps.pipe(a, gs, bs, Vector3(sd * 0.25, 1.6, 0.06), Vector3(sd * 0.25, 1.6, 0.09), 0.17, M("cream"), 12)
		TideProps.pipe(g, gs, bs, Vector3(sd * 0.25, 1.6, 0.09), Vector3(sd * 0.25, 1.6, 0.1), 0.13, M("lamp_warm"), 12)
	TideProps.solid_cyl(s._groups["always"], gs, bs, Vector3.ZERO, Vector3(0, 1.8, 0), 0.3)
	R.foot(s, gs, 0.9)
	# Restored: steam off the joints. Ruin: icicles under the runs, a torn jacket, a frozen leak.
	s._steam_at(Vector3(pts[elbow0 + 4].x, py + rad + 0.3, pts[elbow0 + 4].z), 0.3)
	s._steam_at(Vector3(pts[elbow0 + 10].x, py + rad + 0.3, pts[elbow0 + 10].z), 0.3)
	s._steam_at(vp + Vector3(0, 2.2, 0), 0.25)
	s._steam_at(Vector3(19.0, py + rad + 0.2, -17.2), 0.3)
	s._steam_at(Vector3(-8.0, py + 2.6 + rad + 0.2, -36.6), 0.3)
	_icicles(s, "ruin", Vector3(1.6, py - rad + 0.08, -21.0), Vector3(10.6, py - rad + 0.08, -21.0), 11, 0.5, 2.2)
	_icicles(s, "ruin", Vector3(19.4, py - rad + 0.08, -21.0), Vector3(35.0, py - rad + 0.08, -21.0), 15, 0.5, 2.0)
	_icicles(s, "ruin", Vector3(11.4, py - rad + 0.08, -17.2), Vector3(18.6, py - rad + 0.08, -17.2), 9, 0.5, 2.4)
	_icicles(s, "ruin", Vector3(-8.0, py - rad + 0.08, -40.0), Vector3(-8.0, py - rad + 0.08, -30.6), 10, 0.5, 2.0)
	_icicles(s, "ruin", Vector3(-8.0, py + 2.6 - rad + 0.08, -36.4), Vector3(-8.0, py + 2.6 - rad + 0.08, -32.8), 5, 0.6, 2.2)
	TideProps.pipe(r, Vector3.ZERO, bs, Vector3(22.6, py, -21.0), Vector3(24.6, py, -21.0), rad + 0.02, M("#2a2f33"), 16)
	TideProps.box(r, Vector3(23.4, py - 1.1, -20.1), bs, Vector3.ZERO, Vector3(1.8, 1.5, 0.04), lag, Vector3(14.0, 6.0, 8.0), 0.0)
	TideProps.box(r, Vector3(24.4, s.ground_y(24.4, -19.4) + 0.1, -19.4), bs, Vector3.ZERO, Vector3(1.9, 0.04, 1.2), lag, Vector3(8.0, 40.0, -5.0), 0.0)
	var lk := Vector3(19.0, 0, -17.2)
	lk.y = s.ground_y(lk.x, lk.z)
	for k: int in 4:
		_frost(s, "ruin", lk + Vector3(0.2 * (k % 2), 0.4 + k * 0.62, 0.1), Vector3(1.0 - k * 0.2, 0.55, 0.9 - k * 0.18), k, "clear")
	R.foot(s, R.G(s, 15.0, -19.0), 5.0)
	R.foot(s, R.G(s, -8.0, -34.6), 3.0)
	# Snow banked over both ends where the main goes under.
	_bank(s, "always", R.G(s, -8.0, -43.0) + Vector3(0, 0.2, 0), Vector3(2.6, 1.3, 2.2), 1)
	_bank(s, "always", R.G(s, 40.0, -21.0) + Vector3(0, 0.2, 0), Vector3(2.2, 1.3, 2.6), 3)
	# East: the fitters' cabin and the spare sections. West: the jacket store, a pipe sledge, drums.
	R._cab(s, a, g, f, 18.0, 4.6, -PI * 0.5, Vector3(6.4, 2.7, 3.4), "#c9772e")
	_pile(s, a, R.G(s, 15.6, 11.8), 0.25, 3, rad, 4.6, "#b7c1c7", "#b7c1c7")
	for sd: float in [-1.0, 1.0]:
		var pe: Vector3 = R.G(s, 15.6, 11.8)
		TideProps.pipe(a, pe, Basis(Vector3.UP, 0.25), Vector3(sd * 2.3, rad, 0), Vector3(sd * 2.16, rad, 0), rad + 0.14, flg, 16)
	R._shed(s, a, g, f, -18.0, 4.5, PI * 0.5, Vector3(5.0, 3.0, 4.0), "#6d7d86", "cream")
	R._sledge(s, a, -14.2, 11.4, 0.8, 4.4, "pipe")
	R._drums(s, a, r, -19.0, 12.8, 4, "ledger")
	# Rolls of jacket sheet outside the store.
	for k: int in 3:
		var q: Vector3 = R.G(s, -13.4 + k * 0.1, 3.2 + k * 0.95)
		TideProps.pipe(a, q, Basis(Vector3.UP, 0.15 * k), Vector3(-0.9, 0.42, 0), Vector3(0.9, 0.42, 0), 0.42, lag, 12)
		TideProps.pipe(a, q, Basis(Vector3.UP, 0.15 * k), Vector3(-0.92, 0.42, 0), Vector3(0.92, 0.42, 0), 0.2, M("dark"), 8)
	TideProps.solid_box(s._groups["always"], R.G(s, -13.3, 4.2), Basis(), Vector3(0, 0.45, 0), Vector3(1.9, 0.9, 2.8))
	R.foot(s, R.G(s, -13.3, 4.2), 2.0)

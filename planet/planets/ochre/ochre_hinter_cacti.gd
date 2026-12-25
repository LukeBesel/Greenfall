class_name OchreHinterCacti
extends RefCounted
## [ochre-land] The cacti beside Ochre's haul roads: a tall ribbed column with two arms and small
## barrels at its foot, and a prickly pear. Grey-brown, shrunken and bent while the ground round them
## is dirty; green and upright once it is clean. Then they flower: their flowers are not in these
## meshes, OchreLandBlooms opens one at each of blooms(kind).
## Placed last of all (after OchreHinterWide), so nothing that stood here before has moved. All of a
## plant is one surface in the material of the land's bone and dead wood: one draw call, no new shader.

const TALL: String = "cactus_tall"
const PEAR: String = "cactus_pear"
const CAMP_CLEAR_M: float = 36.0   # the camps' side moments look for free ground round them
const FLESH: Array[String] = ["bone:63733f", "bone:566838", "bone:6f7b48"]
const FLESH_DRY: Array[String] = ["bone:84765a", "bone:75684e", "bone:8c7a58"]
const SPINE: String = "bone:c9bb8c"
const SPINE_DRY: String = "bone:a08f6b"
const FRUIT: String = "bone:8e3f35"
# Petals (sRGB): small, warm, and few enough to stay an accent.
const CREAM := Color(0.93, 0.87, 0.7)
const YELLOW := Color(0.9, 0.68, 0.25)
const APRICOT := Color(0.87, 0.52, 0.3)
const CORAL := Color(0.8, 0.36, 0.27)
const BARRELS: Array[Vector3] = [Vector3(0.42, 0.27, 0.38), Vector3(-0.4, 0.21, 0.3)]  # x, radius, z

static var _pear_pads: Array = []
static var _blooms: Dictionary = {}


static func build(kind: String, b: KitMesh.Builder, ruined: bool) -> bool:
	match kind:
		TALL: _tall(b, ruined)
		PEAR: _pear(b, ruined)
		_: return false
	return true


# --- Shapes ------------------------------------------------------------------------------------

## The column's middle line and how thick it is there: [points, radii]. Its arms: the same.
static func _trunk() -> Array:
	return [PackedVector3Array([Vector3(0, -0.4, 0), Vector3(0.01, 0.7, 0), Vector3(0.03, 1.7, 0.01), Vector3(0.05, 2.62, 0.02), Vector3(0.06, 2.98, 0.02), Vector3(0.06, 3.14, 0.02), Vector3(0.06, 3.2, 0.02)]),
		PackedFloat32Array([0.18, 0.23, 0.25, 0.225, 0.17, 0.09, 0.015])]


static func _arm(right: bool) -> Array:
	var out := Vector3(0.96, 0, 0.28) if right else Vector3(-0.98, 0, -0.2)
	var y: float = 1.35 if right else 0.98
	var top: float = 2.5 if right else 1.84
	var far: float = 0.68 if right else 0.6
	return [PackedVector3Array([out * 0.12 + Vector3(0, y, 0), out * far * 0.62 + Vector3(0, y + 0.06, 0), out * far * 0.95 + Vector3(0, y + 0.24, 0), out * far + Vector3(0, y + 0.55, 0),
		out * far + Vector3(0, top - 0.16, 0), out * far + Vector3(0, top - 0.04, 0), out * far + Vector3(0, top, 0)]),
		PackedFloat32Array([0.12, 0.125, 0.135, 0.14, 0.12, 0.07, 0.012])]


static func _tall(b: KitMesh.Builder, r: bool) -> void:
	var flesh: Array[String] = FLESH_DRY if r else FLESH
	var spine: String = SPINE_DRY if r else SPINE
	var thin: float = 0.8 if r else 1.0
	var t: Array = _trunk()
	_stem(b, flesh[0], spine, t[0], t[1], 8, thin, r)
	for right: bool in [true, false]:
		var a: Array = _arm(right)
		if r and right:  # broken off: a stub on the trunk, the rest in the sand
			_stem(b, flesh[1], spine, (a[0] as PackedVector3Array).slice(0, 3), PackedFloat32Array([0.12, 0.1, 0.03]), 7, 1.0, r)
			_stem(b, flesh[2], spine, PackedVector3Array([Vector3(0.62, 0.04, 0.7), Vector3(0.36, 0.08, 0.78), Vector3(0.0, 0.08, 0.76), Vector3(-0.3, 0.05, 0.7), Vector3(-0.38, 0.04, 0.68)]),
				PackedFloat32Array([0.03, 0.1, 0.11, 0.08, 0.01]), 7, 1.0, r)
		else:
			_stem(b, flesh[1 if right else 2], spine, a[0], a[1], 7, thin, r)
	for k: int in BARRELS.size():
		_barrel(b, flesh[(k + 1) % 3], spine, BARRELS[k], r)


## A round one, close to the ground.
static func _barrel(b: KitMesh.Builder, flesh: String, spine: String, at: Vector3, r: bool) -> void:
	var o := Vector3(at.x, 0, at.z)
	var s: float = at.y * (0.82 if r else 1.0)
	_stem(b, flesh, spine, PackedVector3Array([o + Vector3(0, -0.08, 0), o + Vector3(0, s * 0.7, 0), o + Vector3(0, s * 1.35, 0), o + Vector3(0, s * 1.68, 0), o + Vector3(0, s * 1.76, 0)]),
		PackedFloat32Array([s * 0.8, s, s * 0.78, s * 0.36, 0.01]), 8, 1.0, r)


## A ribbed stem along `path`, `radii` thick, with a pale line of spines down each rib. Far away: plain
## cones between a few of its points.
static func _stem(b: KitMesh.Builder, key: String, spine: String, path: PackedVector3Array, radii: PackedFloat32Array, ribs: int, thin: float, dry: bool) -> void:
	if OchreHinterProps.far:
		var last: int = path.size() - 1
		@warning_ignore("integer_division")
		var mid: int = last / 2
		OchreHinterRocks._limb(b, key, path[0], path[mid], radii[0] * thin, radii[mid] * thin)
		OchreHinterRocks._limb(b, key, path[mid], path[last], radii[mid] * thin, radii[mid] * thin * 0.45)
		return
	var deep: float = 0.34 if dry else 0.2
	var sides: int = ribs * 2
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var sv := PackedVector3Array()
	var sn := PackedVector3Array()
	var si := PackedInt32Array()
	var x := Vector3.RIGHT
	for i: int in path.size():
		var along: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		# The ring is carried along the bend, so the ribs don't twist round the stem.
		x = x - along * x.dot(along)
		if x.length() < 0.1:
			x = Vector3.BACK - along * along.z
		x = x.normalized()
		var z: Vector3 = x.cross(along)
		var ring: Array[Vector3] = []
		for k: int in sides:
			var a: float = TAU * k / sides
			ring.append((x * cos(a) + z * sin(a)) * radii[i] * thin * (1.0 if k % 2 == 0 else 1.0 - deep))
		for k: int in sides:
			var p: Vector3 = ring[k]
			var q: Vector3 = ring[(k + 1) % sides]
			# Half the face's own direction, half round: the ribs show in low light and the stem stays round.
			var face: Vector3 = along.cross(q - p).normalized()
			if face.dot(p + q) < 0.0:
				face = -face
			var tip: Vector3 = along * (0.0 if i < path.size() - 3 else 0.5 * (i - path.size() + 4))
			v.append(path[i] + p)
			v.append(path[i] + q)
			n.append((face + p.normalized() + tip).normalized())
			n.append((face + q.normalized() + tip).normalized())
		for k: int in ribs:
			var c: Vector3 = ring[k * 2]
			var w: Vector3 = along.cross(c).normalized() * minf(0.008, radii[i] * 0.3)
			sv.append(path[i] + c * 1.03 - w)
			sv.append(path[i] + c * 1.03 + w)
			sn.append(c.normalized())
			sn.append(c.normalized())
	for i: int in path.size() - 1:
		for k: int in sides:
			var o: int = (i * sides + k) * 2
			_quad(idx, v, n, o, o + 1, o + sides * 2 + 1, o + sides * 2)
		for k: int in ribs:
			var o2: int = (i * ribs + k) * 2
			_quad(si, sv, sn, o2, o2 + 1, o2 + ribs * 2 + 1, o2 + ribs * 2)
	b.add(key, _prim(v, n, idx), Transform3D.IDENTITY, -1.0, 0.0)
	b.add(spine, _prim(sv, sn, si), Transform3D.IDENTITY, 0.5, 0.0)


static func _quad(idx: PackedInt32Array, v: PackedVector3Array, n: PackedVector3Array, a: int, b: int, c: int, d: int) -> void:
	var out: Vector3 = n[a] + n[c]
	KitMesh._emit_tri(idx, a, b, c, v[a], v[b], v[c], out)
	KitMesh._emit_tri(idx, a, c, d, v[a], v[c], v[d], out)


static func _prim(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array) -> Array:
	var c := PackedColorArray()
	c.resize(v.size())
	c.fill(Color(0, 1, 0.5, 1))
	var uv := PackedVector2Array()
	uv.resize(v.size())
	return [v, n, c, uv, idx]


## The prickly pear's pads: [frame (Y up the pad, Z across it, its foot at the origin), half width,
## height, whether it is an outermost one]. Each new pad grows from the rim of an older one.
static func pads() -> Array:
	if not _pear_pads.is_empty():
		return _pear_pads
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var out: Array = []
	for k: int in 4:
		var a: float = TAU * k / 4.0 + 0.5
		var lean := Vector3(cos(a), 0, sin(a))
		var y: Vector3 = (Vector3.UP + lean * 0.42).normalized()
		var foot: Vector3 = lean * 0.14 + Vector3(0, -0.07, 0)
		_grow(out, rng, foot, y, a + rng.randf_range(0.9, 1.5), 0.36, 2)
	_pear_pads = out
	return out


static func _grow(out: Array, rng: RandomNumberGenerator, foot: Vector3, y: Vector3, turn: float, h: float, more: int) -> void:
	var z: Vector3 = Vector3(cos(turn), 0, sin(turn))
	z = (z - y * z.dot(y)).normalized()
	var t := Transform3D(Basis(y.cross(z), y, z), foot)
	var half: float = h * 0.36
	var kids: int = 0
	if more > 0:
		kids = 1 if rng.randf() < 0.4 else 2
	out.append([t, half, h, kids == 0])
	for k: int in kids:
		var side: float = (-1.0 if k == 0 else 1.0) * rng.randf_range(0.3, 0.75)
		var up: Vector3 = (y + t.basis.x * side + z * rng.randf_range(-0.3, 0.3)).normalized()
		if up.y < 0.35:
			up = (up + Vector3.UP * 0.6).normalized()
		_grow(out, rng, t * Vector3(sin(side) * half * 0.8, h * (0.5 + 0.46 * cos(side)), 0), up, turn + rng.randf_range(-0.7, 0.7), h * rng.randf_range(0.72, 0.86), more - 1)


static func _pear(b: KitMesh.Builder, r: bool) -> void:
	var flesh: Array[String] = FLESH_DRY if r else FLESH
	var i: int = 0
	for p: Array in pads():
		var t: Transform3D = p[0]
		if r:  # the outer ones hang, one in four has dropped
			if bool(p[3]) and i % 4 == 1:
				t = Transform3D(Basis(Vector3.UP, i * 1.3) * Basis(Vector3.RIGHT, PI * 0.5 - 0.1), Vector3(cos(i * 1.7) * 0.55, 0.05, sin(i * 1.7) * 0.42))
			elif bool(p[3]):
				t.basis = Basis(t.basis.z, 0.5 if i % 2 == 0 else -0.55) * t.basis
		_pad(b, flesh[i % 3], SPINE_DRY if r else SPINE, t, float(p[1]) * (0.84 if r else 1.0), float(p[2]) * (0.92 if r else 1.0), 0.012 if r else 0.026)
		if not r and not OchreHinterProps.far and bool(p[3]) and i % 2 == 0:
			for side: float in [-0.55, 0.6]:  # red fruit on the rim beside the flowers
				var at: Vector3 = _rim(p, side)
				b.add(FRUIT, KitMesh.lathe(PackedVector3Array([Vector3(0.008, 0, 0), Vector3(0.022, 0.026, 0), Vector3(0.017, 0.055, 0), Vector3(0, 0.058, 0)]), 6), KitMesh.look_y(at, at - t * Vector3(0, float(p[2]) * 0.45, 0)), -1.0, 0.0)
		i += 1


## The pad's rim, `a` radians round from its top.
static func _rim(p: Array, a: float) -> Vector3:
	return (p[0] as Transform3D) * _outline(a, float(p[1]), float(p[2]))


static func _outline(a: float, half: float, h: float) -> Vector3:
	var y: float = 0.5 + 0.5 * cos(a)
	return Vector3(sin(a) * half * lerpf(0.72, 1.08, y), h * y, 0)


## One flat pad, thicker in its middle, with a few pale tufts of spines on both faces.
static func _pad(b: KitMesh.Builder, key: String, spine: String, t: Transform3D, half: float, h: float, thick: float) -> void:
	var far: bool = OchreHinterProps.far
	var round_: int = 6 if far else 10
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for side: float in ([1.0] if far else [1.0, -1.0]):
		var base: int = v.size()
		v.append(t * Vector3(0, h * 0.5, thick * side))
		n.append((t.basis * Vector3(0, 0, side)).normalized())
		for ring: int in (1 if far else 2):
			for k: int in round_:
				var o: Vector3 = _outline(TAU * k / round_, half, h)
				var mid := Vector3(0, h * 0.5, 0)
				var rim: bool = far or ring == 1
				v.append(t * ((o if rim else mid + (o - mid) * 0.72) + Vector3(0, 0, 0.0 if rim else thick * 0.8 * side)))
				n.append((t.basis * ((o - mid).normalized() * (1.1 if rim else 0.35) + Vector3(0, 0, side))).normalized())
		for k: int in round_:
			var k1: int = (k + 1) % round_
			KitMesh._emit_tri(idx, base, base + 1 + k, base + 1 + k1, v[base], v[base + 1 + k], v[base + 1 + k1], n[base])
			if not far:
				_quad(idx, v, n, base + 1 + k, base + 1 + k1, base + 1 + round_ + k1, base + 1 + round_ + k)
	b.add(key, _prim(v, n, idx), Transform3D.IDENTITY, -1.0, 0.0)
	if far:
		return
	var sv := PackedVector3Array()
	var sn := PackedVector3Array()
	var si := PackedInt32Array()
	for side2: float in [1.0, -1.0]:
		for k: int in 5:
			var a: float = TAU * k / 5.0 + side2 * 0.4
			var at := Vector3(sin(a) * half * 0.5, h * (0.5 + 0.27 * cos(a)), thick * 0.86 * side2)
			var o: int = sv.size()
			sv.append_array(PackedVector3Array([t * (at + Vector3(-0.007, 0, 0)), t * (at + Vector3(0.007, 0, 0)), t * (at + Vector3(0.002 * side2, 0.012, 0.022 * side2))]))
			var nn: Vector3 = (t.basis * Vector3(0, 0.3, side2)).normalized()
			sn.append_array(PackedVector3Array([nn, nn, nn]))
			KitMesh._emit_tri(si, o, o + 1, o + 2, sv[o], sv[o + 1], sv[o + 2], nn)
	b.add(spine, _prim(sv, sn, si), Transform3D.IDENTITY, 0.5, 0.0)


# --- Flowers -----------------------------------------------------------------------------------

## Where a clean plant carries its flowers: [frame on the plant (Y out of it), petals' colour].
static func blooms(kind: String) -> Array:
	if _blooms.has(kind):
		return _blooms[kind]
	var out: Array = []
	match kind:
		TALL:
			_crown(out, Vector3(0.06, 3.14, 0.02), 0.12, 5, 2.1, CREAM)
			for right: bool in [true, false]:
				var a: PackedVector3Array = _arm(right)[0]
				_crown(out, a[5], 0.085, 3, 1.8, CREAM)
			for o: Vector3 in BARRELS:
				_crown(out, Vector3(o.x, o.y * 1.68, o.z), o.y * 0.42, 5, 1.25, CORAL)
		PEAR:
			var i: int = 0
			for p: Array in pads():
				if bool(p[3]):
					for a: float in ([0.0] if i % 2 == 0 else [-0.32, 0.36]):
						var at: Vector3 = _rim(p, a)
						var out_: Vector3 = (at - (p[0] as Transform3D) * Vector3(0, float(p[2]) * 0.5, 0)).normalized()
						out.append([_scaled(KitMesh.look_y(at - out_ * 0.006, out_), 1.8 - 0.1 * (i % 4)), YELLOW if i % 3 > 0 else APRICOT])
				i += 1
	_blooms[kind] = out
	return out


## `n` flowers in a ring round the top of a stem, turned a little outward.
static func _crown(out: Array, top: Vector3, r: float, n: int, size: float, col: Color) -> void:
	for k: int in n:
		var a: float = TAU * k / n + top.y
		var o := Vector3(cos(a), 0, sin(a))
		out.append([_scaled(KitMesh.look_y(top + o * r - Vector3(0, 0.012, 0), Vector3.UP + o * 0.75), size * (1.0 - 0.09 * (k % 3))), col])


static func _scaled(t: Transform3D, s: float) -> Transform3D:
	return Transform3D(t.basis.scaled_local(Vector3.ONE * s), t.origin)


# --- Where they stand --------------------------------------------------------------------------

## Families of two to four every 60 to 105 m of road, now on one side, now on the other.
static func plan(land: OchreHinter) -> void:
	var w := OchreHinterWide.new()
	w.land = land
	var camps: Array = land.places("camp", Vector3.UP)
	for r: int in land.roads.size():
		var line: PackedVector3Array = land.roads[r]
		var i: int = 9 + int(land._hash01(r, 300) * 10.0)
		var sg: float = 1.0 if land._hash01(r, 301) < 0.5 else -1.0
		while i < line.size() - 4:
			var salt: int = 2100000 + r * 10000 + i * 8
			var got: bool = false
			for k: int in 6:
				@warning_ignore("integer_division")
				var p: Array = w._at(line, clampi(i + (k + 1) / 2 * (2 if k % 2 == 0 else -2), 2, line.size() - 3))
				var side: Vector3 = (p[2] as Vector3) * sg * (1.0 if k < 4 else -1.0)
				var dir: Vector3 = land._off(p[0], side * lerpf(7.6, 11.5, land._hash01(salt + k, 302)))
				if _near(camps, dir, CAMP_CLEAR_M / land.terrain.R):
					break
				if _put(land, w, TALL if land._hash01(salt, 303) < 0.62 else PEAR, dir, salt):
					_company(land, w, dir, side, salt)
					land._groups.append(["cactus", dir, -side])
					got = true
					break
			sg = -sg
			i += int(lerpf(60.0, 105.0, land._hash01(salt, 304)) / OchreHinter.SEG_M) if got else 7


static func _near(places: Array, dir: Vector3, angle: float) -> bool:
	return places.any(func(p: Array) -> bool: return (p[0] as Vector3).angle_to(dir) < angle)


## One to three more, on the side away from the road.
static func _company(land: OchreHinter, w: OchreHinterWide, dir: Vector3, side: Vector3, salt: int) -> void:
	var along: Vector3 = dir.cross(side).normalized()
	for k: int in 1 + int(land._hash01(salt, 310) * 2.99):
		var a: float = lerpf(-1.3, 1.3, (k + land._hash01(salt + k, 311)) / 3.0)
		var at: Vector3 = land._off(dir, (side * cos(a) + along * sin(a)) * lerpf(4.6, 7.0, land._hash01(salt + k, 312)))
		_put(land, w, PEAR if land._hash01(salt + k, 313) < 0.6 else TALL, at, salt + 1 + k)


static func _put(land: OchreHinter, w: OchreHinterWide, kind: String, dir: Vector3, salt: int) -> bool:
	var id: int = land._try(kind, w._sit(dir, land._hash01(salt, 320) * TAU), salt, OchreHinterWide.LAMP_GAP_M)
	if id < 0:
		return false
	# No two quite alike: a little lower and slimmer, never wider than the room it was given.
	var s := Vector3(lerpf(0.86, 1.0, land._hash01(salt, 321)), lerpf(0.76, 1.08, land._hash01(salt, 322)), lerpf(0.86, 1.0, land._hash01(salt, 321)))
	land._xr[id] = Transform3D(land._xr[id].basis.scaled_local(s), land._xr[id].origin)
	land._xt[id] = Transform3D(land._xt[id].basis.scaled_local(s), land._xt[id].origin)
	return true

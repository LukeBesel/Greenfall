extends RefCounted
## What the magnet fishing on Lantern Lake is built of (fishing.gd): the rod, float and magnet, the five lost
## things, the shelf they go on, holes, ribbons and ice lanterns. Each is one merged mesh of the bases' kit.

const WATER := preload("res://planet/planets/rime/jobs/fishing_water.gdshader")
const ROD_M: float = 2.0       # handle to tip, along z
const HOLE_R: float = 0.52
const BRASS := "paint:#b3873a"
const POST := "wood:#664a33"
const PLANK := "wood:#8f6a47"
const RED := "paint:#b8402f"
const CREAM := "paint:#e6dfcd"
const TALL: Array[float] = [0.50, 0.52, 0.40, 0.44, 0.36]  # each thing's height, where the magnet holds it
## Where each stands on the shelf, and its turn.
const PLACE: Array = [[Vector3(-0.72, 1.27, 0.03), 0.5], [Vector3(0.55, 0.62, 0.03), 0.25], [Vector3(-0.42, 0.62, 0.03), 0.12],
	[Vector3(1.42, 1.32, 0.2), 0.0], [Vector3(0.28, 1.27, 0.04), -0.2]]


static func _kit() -> KitMesh.Builder:
	return KitMesh.Builder.new(41, {"main": "#e8eef2", "accent": "navy"}, "repaired")


## A bevelled box round its middle (the builder's own box_on stands on it).
static func _box(b: KitMesh.Builder, key: String, size: Vector3, at: Vector3, turn: Vector3 = Vector3.ZERO, bevel: float = -1.0) -> void:
	b.box(key, size, KitMesh.xf(at, turn), bevel)


static func _arc(c: Vector3, x: Vector3, y: Vector3, a0: float, a1: float, n: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i: int in n + 1:
		var a: float = lerpf(a0, a1, float(i) / n)
		out.append(c + x * cos(a) + y * sin(a))
	return out


static func _done(b: KitMesh.Builder, name_: String, shadow: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b)
	mi.name = name_
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# --- The rod -----------------------------------------------------------------------------------------

## Its handle at the origin, its tip ROD_M along z.
static func rod() -> MeshInstance3D:
	var b := _kit()
	b.rod(PLANK, Vector3(0, 0, -0.24), Vector3(0, 0, 0.42), 0.034, 10)
	b.rod("rubber", Vector3(0, 0, -0.26), Vector3(0, 0, -0.06), 0.042, 10)
	b.rod(PLANK, Vector3(0, 0, 0.4), Vector3(0, 0, 1.2), 0.024, 8)
	b.rod(PLANK, Vector3(0, 0, 1.2), Vector3(0, 0, ROD_M), 0.015, 8)
	for z: float in [0.42, 0.82, 1.2]:
		b.rod(RED, Vector3(0, 0, z - 0.02), Vector3(0, 0, z + 0.02), 0.032, 10)
	# The reel under the handle, with its crank.
	b.rod(BRASS, Vector3(-0.05, -0.09, 0.2), Vector3(0.05, -0.09, 0.2), 0.075, 14)
	b.rod("steel", Vector3(-0.065, -0.09, 0.2), Vector3(-0.05, -0.09, 0.2), 0.09, 14)
	b.rod("steel", Vector3(0.05, -0.09, 0.2), Vector3(0.065, -0.09, 0.2), 0.09, 14)
	b.rod("steel", Vector3(0.09, -0.09, 0.2), Vector3(0.09, -0.02, 0.25), 0.01, 6)
	b.rod("rubber", Vector3(0.09, -0.02, 0.25), Vector3(0.15, -0.02, 0.25), 0.018, 8)
	for z: float in [0.82, 1.4, ROD_M]:
		b.tube("steel", _arc(Vector3(0, -0.035, z), Vector3(0.022, 0, 0), Vector3(0, 0.022, 0), 0.0, TAU, 8), 0.005, 5)
	return _done(b, "Rod")


## The line: 1 m tall from the origin up, stretched by its scale.
static func line() -> MeshInstance3D:
	var b := _kit()
	b.rod("paint:#d9d2bd", Vector3.ZERO, Vector3.UP, 0.009, 5)
	return _done(b, "Line", false)


## A big horseshoe with its feet down; the line holds it at the origin.
static func magnet() -> MeshInstance3D:
	var b := _kit()
	var bow: PackedVector3Array = _arc(Vector3(0, -0.2, 0), Vector3(0.125, 0, 0), Vector3(0, 0.125, 0), 0.0, PI, 12)
	bow.insert(0, Vector3(0.125, -0.3, 0))
	bow.append(Vector3(-0.125, -0.3, 0))
	b.tube(RED, bow, 0.05, 10)
	for sd: float in [-1.0, 1.0]:
		b.rod("steel", Vector3(sd * 0.125, -0.38, 0), Vector3(sd * 0.125, -0.295, 0), 0.052, 10)
	b.tube("steel", _arc(Vector3(0, -0.03, 0), Vector3(0.03, 0, 0), Vector3(0, 0.03, 0), 0.0, TAU, 8), 0.009, 5)
	return _done(b, "Magnet")


## Its waterline at the origin; the thin top says which way it leans.
static func bob() -> MeshInstance3D:
	var b := _kit()
	b.add(CREAM, KitMesh.lathe(PackedVector3Array([Vector3(0, -0.13, 0), Vector3(0.05, -0.11, 0), Vector3(0.1, -0.03, 0), Vector3(0.108, 0.01, 0)]), 16))
	b.add(RED, KitMesh.lathe(PackedVector3Array([Vector3(0.108, 0.01, 0), Vector3(0.1, 0.06, 0), Vector3(0.05, 0.13, 0), Vector3(0.018, 0.16, 0), Vector3(0, 0.16, 0)]), 16))
	b.rod(CREAM, Vector3(0, 0.15, 0), Vector3(0, 0.33, 0), 0.016, 8)
	b.rod(RED, Vector3(0, 0.33, 0), Vector3(0, 0.44, 0), 0.022, 8)
	return _done(b, "Float")


# --- The things ----------------------------------------------------------------------------------------

## Stands on the origin, TALL[k] high.
static func thing(k: int) -> MeshInstance3D:
	var b := _kit()
	match k:
		0:
			_kettle(b)
		1:
			_skate(b)
		2:
			_toolbox(b)
		3:
			_lens(b)
		_:
			_music_box(b)
	return _done(b, ["Kettle", "Skate", "Toolbox", "Lens", "MusicBox"][k])


static func _kettle(b: KitMesh.Builder) -> void:
	const BLUE := "paint:#3c6e8c"
	b.add(BLUE, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.17, 0, 0), Vector3(0.2, 0.025, 0), Vector3(0.215, 0.09, 0), Vector3(0.195, 0.18, 0),
		Vector3(0.14, 0.25, 0), Vector3(0.105, 0.268, 0), Vector3(0, 0.268, 0)]), 24))
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.004, 0), Vector3(0.196, -0.004, 0), Vector3(0.206, 0.02, 0), Vector3(0.19, 0.02, 0)]), 24))
	b.add(CREAM, KitMesh.lathe(PackedVector3Array([Vector3(0.112, 0.262, 0), Vector3(0.112, 0.274, 0), Vector3(0.06, 0.298, 0), Vector3(0, 0.302, 0)]), 20))
	b.add("rubber", KitMesh.lathe(PackedVector3Array([Vector3(0, 0.3, 0), Vector3(0.014, 0.302, 0), Vector3(0.028, 0.325, 0), Vector3(0.014, 0.345, 0), Vector3(0, 0.346, 0)]), 12))
	b.tube(BLUE, PackedVector3Array([Vector3(0.15, 0.1, 0), Vector3(0.235, 0.14, 0), Vector3(0.275, 0.22, 0), Vector3(0.325, 0.265, 0)]), 0.032, 10)
	b.tube("steel", _arc(Vector3(0, 0.25, 0), Vector3(0.165, 0, 0), Vector3(0, 0.235, 0), 0.08, PI - 0.08, 14), 0.011, 6)
	b.rod(PLANK, Vector3(-0.075, 0.478, 0), Vector3(0.075, 0.478, 0), 0.022, 10)


static func _skate(b: KitMesh.Builder) -> void:
	const HIDE := "paint:#6d4630"
	# Toe toward +x. Sole, heel, foot, shaft, tongue, laces, and the blade on two stanchions.
	_box(b, "paint:#33241c", Vector3(0.36, 0.025, 0.115), Vector3(0.02, 0.135, 0), Vector3.ZERO, 0.01)
	_box(b, "paint:#33241c", Vector3(0.1, 0.03, 0.1), Vector3(-0.1, 0.11, 0), Vector3.ZERO, 0.01)
	_box(b, HIDE, Vector3(0.34, 0.1, 0.115), Vector3(0.02, 0.19, 0), Vector3.ZERO, 0.045)
	_box(b, HIDE, Vector3(0.16, 0.3, 0.12), Vector3(-0.07, 0.33, 0), Vector3(0, 0, 4), 0.045)
	_box(b, HIDE, Vector3(0.17, 0.1, 0.105), Vector3(0.05, 0.225, 0), Vector3(0, 0, -28), 0.04)
	_box(b, CREAM, Vector3(0.17, 0.05, 0.128), Vector3(-0.08, 0.475, 0), Vector3(0, 0, 4), 0.02)
	_box(b, "paint:#8a5b3e", Vector3(0.03, 0.27, 0.06), Vector3(0.018, 0.385, 0), Vector3(0, 0, 9), 0.012)
	for i: int in 5:
		var y: float = 0.27 + i * 0.042
		b.rod(CREAM, Vector3(0.03 - i * 0.007, y, -0.045), Vector3(0.03 - i * 0.007, y + 0.018, 0.045), 0.007, 5)
	for x: float in [-0.1, 0.11]:
		_box(b, "steel", Vector3(0.05, 0.07, 0.03), Vector3(x, 0.075, 0), Vector3.ZERO, 0.006)
	_box(b, "steel", Vector3(0.44, 0.045, 0.014), Vector3(0.02, 0.027, 0), Vector3.ZERO, 0.005)
	b.tube("steel", PackedVector3Array([Vector3(0.235, 0.027, 0), Vector3(0.275, 0.045, 0), Vector3(0.285, 0.085, 0), Vector3(0.262, 0.1, 0)]), 0.011, 6)


static func _toolbox(b: KitMesh.Builder) -> void:
	_box(b, RED, Vector3(0.52, 0.2, 0.26), Vector3(0, 0.1, 0), Vector3.ZERO, 0.014)
	_box(b, RED, Vector3(0.53, 0.07, 0.27), Vector3(0, 0.245, 0), Vector3.ZERO, 0.03)
	_box(b, "dark_steel", Vector3(0.534, 0.012, 0.274), Vector3(0, 0.206, 0), Vector3.ZERO, 0.003)
	for sd: float in [-1.0, 1.0]:
		_box(b, "steel", Vector3(0.05, 0.075, 0.014), Vector3(sd * 0.16, 0.205, 0.138), Vector3.ZERO, 0.004)
		_box(b, "steel", Vector3(0.04, 0.04, 0.05), Vector3(sd * 0.13, 0.29, 0), Vector3.ZERO, 0.006)
		for z: float in [-0.11, 0.11]:
			_box(b, "steel", Vector3(0.045, 0.045, 0.045), Vector3(sd * 0.245, 0.02, z), Vector3.ZERO, 0.008)
	b.tube("steel", PackedVector3Array([Vector3(-0.13, 0.3, 0), Vector3(-0.12, 0.38, 0), Vector3(0.12, 0.38, 0), Vector3(0.13, 0.3, 0)]), 0.012, 6, 0.03)
	b.rod("rubber", Vector3(-0.08, 0.38, 0), Vector3(0.08, 0.38, 0), 0.021, 8)
	_box(b, CREAM, Vector3(0.17, 0.05, 0.006), Vector3(0, 0.1, 0.131), Vector3.ZERO, 0.002)


## A lamp's glass in its brass ring, facing z.
static func _lens(b: KitMesh.Builder) -> void:
	var on := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.2, 0))
	b.add("glass", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.05, 0), Vector3(0.08, -0.042, 0), Vector3(0.155, -0.012, 0), Vector3(0.155, 0.012, 0), Vector3(0.08, 0.042, 0), Vector3(0, 0.05, 0)]), 24), on)
	b.tube(BRASS, _arc(Vector3(0, 0.2, 0), Vector3(0.17, 0, 0), Vector3(0, 0.17, 0), 0.0, TAU, 24), 0.026, 8)
	for r: float in [0.065, 0.11]:
		b.tube("paint:#c9dfe6", _arc(Vector3(0, 0.2, 0.046 - r * 0.1), Vector3(r, 0, 0), Vector3(0, r, 0), 0.0, TAU, 20), 0.005, 5)
	b.tube(BRASS, _arc(Vector3(0, 0.4, 0), Vector3(0.035, 0, 0), Vector3(0, 0.035, 0), 0.0, TAU, 10), 0.011, 6)
	_box(b, BRASS, Vector3(0.2, 0.026, 0.1), Vector3(0, 0.013, 0), Vector3.ZERO, 0.008)


static func _music_box(b: KitMesh.Builder) -> void:
	const NUT := "wood:#7a4a2c"
	_box(b, NUT, Vector3(0.36, 0.17, 0.25), Vector3(0, 0.085, 0), Vector3.ZERO, 0.014)
	_box(b, BRASS, Vector3(0.366, 0.014, 0.256), Vector3(0, 0.03, 0), Vector3.ZERO, 0.004)
	_box(b, "paint:#2b3a52", Vector3(0.31, 0.006, 0.2), Vector3(0, 0.172, 0), Vector3.ZERO, 0.002)
	b.rod(BRASS, Vector3(-0.115, 0.19, 0.02), Vector3(0.095, 0.19, 0.02), 0.038, 16)
	for i: int in 16:
		var a: float = i * 2.4
		b.rod("steel", Vector3(-0.1 + i * 0.0125, 0.19 + sin(a) * 0.036, 0.02 + cos(a) * 0.036), Vector3(-0.1 + i * 0.0125, 0.19 + sin(a) * 0.046, 0.02 + cos(a) * 0.046), 0.004, 4)
	_box(b, "steel", Vector3(0.2, 0.008, 0.05), Vector3(-0.01, 0.196, 0.085), Vector3.ZERO, 0.002)
	# The lid stands open; its loop is what the magnet holds.
	_box(b, NUT, Vector3(0.36, 0.19, 0.022), Vector3(0, 0.255, -0.135), Vector3(-14, 0, 0), 0.008)
	_box(b, "paint:#c9b98d", Vector3(0.29, 0.13, 0.004), Vector3(0, 0.257, -0.121), Vector3(-14, 0, 0), 0.001)
	b.tube(BRASS, _arc(Vector3(0, 0.335, -0.155), Vector3(0.025, 0, 0), Vector3(0, 0.025, 0), 0.0, TAU, 8), 0.007, 5)
	b.rod(BRASS, Vector3(0.18, 0.1, 0), Vector3(0.225, 0.1, 0), 0.012, 8)
	b.rod(BRASS, Vector3(0.22, 0.1, 0), Vector3(0.22, 0.17, 0.03), 0.008, 6)
	b.rod("rubber", Vector3(0.215, 0.17, 0.03), Vector3(0.265, 0.17, 0.03), 0.015, 8)


# --- The shelf --------------------------------------------------------------------------------------------

## A shelf in the open with a little roof, its front to z: two boards, a clip for the rod on its left, a
## lantern without a lens on its right.
static func shelf(root: Node3D) -> void:
	var b := _kit()
	for x: float in [-1.15, 1.15]:
		for z: float in [-0.24, 0.24]:
			_box(b, POST, Vector3(0.1, 2.15 + (0.0 if z > 0.0 else 0.18), 0.1), Vector3(x, 1.02 + (0.0 if z > 0.0 else 0.09), z), Vector3.ZERO, 0.014)
	for y: float in [0.58, 1.23]:
		for z: float in [-0.15, 0.0, 0.15]:
			_box(b, PLANK, Vector3(2.4, 0.045, 0.14), Vector3(0, y, z), Vector3(0, 0, 0.3 * signf(z)), 0.01)
		_box(b, POST, Vector3(2.4, 0.09, 0.04), Vector3(0, y - 0.055, 0.225), Vector3.ZERO, 0.01)
	for i: int in 6:  # the back
		_box(b, "paint:accent" if i % 5 else "paint:#2c4a68", Vector3(2.36, 0.235, 0.03), Vector3(0, 0.62 + i * 0.25, -0.26), Vector3(0, 0, [0.4, -0.3, 0.2, -0.5, 0.3, 0.0][i]), 0.008)
	# Roof: a sloped sheet of boards, snow on it, and a red magnet for a sign.
	_box(b, PLANK, Vector3(2.75, 0.07, 0.95), Vector3(0, 2.19, 0.03), Vector3(11, 0, 0), 0.012)
	_box(b, "snow", Vector3(2.66, 0.13, 0.86), Vector3(0, 2.285, 0.01), Vector3(11, 0, 0), 0.06)
	_box(b, "snow", Vector3(1.5, 0.12, 0.6), Vector3(-0.35, 2.36, -0.03), Vector3(11, 4, 0), 0.055)
	_box(b, CREAM, Vector3(0.46, 0.44, 0.03), Vector3(0, 1.92, 0.31), Vector3.ZERO, 0.02)
	b.tube(RED, _arc(Vector3(0, 1.94, 0.335), Vector3(0.1, 0, 0), Vector3(0, 0.1, 0), 0.0, PI, 10), 0.03, 8)
	for sd: float in [-1.0, 1.0]:
		b.rod(RED, Vector3(sd * 0.1, 1.86, 0.335), Vector3(sd * 0.1, 1.94, 0.335), 0.03, 8)
		b.rod("steel", Vector3(sd * 0.1, 1.79, 0.335), Vector3(sd * 0.1, 1.86, 0.335), 0.031, 8)
	# The rod's two clips.
	for y: float in [0.5, 1.5]:
		_box(b, "steel", Vector3(0.16, 0.05, 0.05), Vector3(-1.28, y, 0.2), Vector3.ZERO, 0.01)
	# The lantern on its bracket.
	b.rod("dark_steel", Vector3(1.15, 1.98, 0.2), Vector3(1.46, 1.98, 0.2), 0.02, 8)
	b.rod("dark_steel", Vector3(1.15, 1.78, 0.2), Vector3(1.38, 1.97, 0.2), 0.014, 6)
	b.rod("dark_steel", Vector3(1.42, 1.98, 0.2), Vector3(1.42, 1.86, 0.2), 0.012, 6)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.23, 0, 0), Vector3(0.23, 0.025, 0), Vector3(0.1, 0.1, 0), Vector3(0.04, 0.13, 0), Vector3(0, 0.13, 0)]), 16), KitMesh.xf(Vector3(1.42, 1.74, 0.2)))
	b.cyl("dark_steel", 0.21, 0.05, KitMesh.xf(Vector3(1.42, 1.27, 0.2)), 0.01, 16)
	for i: int in 4:
		var a: float = PI * 0.25 + i * PI * 0.5
		b.rod("dark_steel", Vector3(1.42 + cos(a) * 0.19, 1.3, 0.2 + sin(a) * 0.19), Vector3(1.42 + cos(a) * 0.19, 1.75, 0.2 + sin(a) * 0.19), 0.014, 6)
	# Snow round the feet.
	for i: int in 5:
		b.add("snow", KitMesh.lathe(PackedVector3Array([Vector3(1.0, -0.05, 0), Vector3(0.8, 0.12, 0), Vector3(0.4, 0.25, 0), Vector3(0, 0.29, 0)]), 14),
			Transform3D(Basis(Vector3.UP, i * 1.7).scaled(Vector3(0.55, 0.55, 0.3)), Vector3(-1.1 + i * 0.55, 0, [-0.12, 0.05, -0.1, 0.02, -0.08][i])))
	root.add_child(_done(b, "Shelf"))
	TideProps.solid_box(root, Vector3.ZERO, Basis(), Vector3(0, 1.1, 0), Vector3(2.5, 2.2, 0.66))


## The flame behind the lens, once it is back in its lantern.
static func flame() -> MeshInstance3D:
	var b := _kit()
	b.add("trim:warm", KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0, 0), Vector3(0.09, 0.08, 0), Vector3(0.06, 0.2, 0), Vector3(0, 0.3, 0)]), 12))
	b.add("trim:warm", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.14, 0, 0), Vector3(0.14, 0.012, 0), Vector3(0, 0.012, 0)]), 20), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.2, 0.012)))
	return _done(b, "Flame", false)


# --- On the ice ---------------------------------------------------------------------------------------------

## Cut ice round every hole, with the snow swept out of it, in one mesh each.
static func rims(root: Node3D, holes: Array[Vector2], y: float, ice: Material, lumps: Array) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b := _kit()
	for h: int in holes.size():
		var o := Vector3(holes[h].x, y, holes[h].y)
		var n: int = 13
		for i: int in n:
			var a: float = TAU * i / n + h
			var wide: float = 0.2 + 0.06 * sin(i * 2.3 + h)
			var xf := Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.14 * sin(i * 1.7 + h)), o + Vector3(cos(a), 0, sin(a)) * (HOLE_R + wide * 0.42) + Vector3(0, 0.02, 0))
			_add_prim(st, KitMesh.bevel_box(Vector3(wide, 0.13 + 0.04 * sin(i * 3.1 + h), TAU * HOLE_R / n * 1.28), 0.03), xf)
		for i: int in 5:
			var a: float = i * 1.31 + h * 2.1
			var s: float = 0.26 + 0.1 * sin(i * 2.9 + h)
			TideProps.add_mesh(b, "snow", lumps[(i + h) % lumps.size()], Transform3D(Basis(Vector3.UP, a * 1.9).scaled(Vector3(s * 1.5, s * 0.5, s)), o + Vector3(cos(a), -0.03, sin(a)) * (HOLE_R + 0.32)))
	st.set_material(ice)
	var mi := MeshInstance3D.new()
	mi.name = "Rims"
	mi.mesh = st.commit()
	root.add_child(mi)
	root.add_child(_done(b, "RimSnow", false))


static func _add_prim(st: SurfaceTool, prim: Array, xf: Transform3D) -> void:
	var v: PackedVector3Array = prim[0]
	var n: PackedVector3Array = prim[1]
	for i: int in (prim[4] as PackedInt32Array):
		st.set_normal((xf.basis * n[i]).normalized())
		st.add_vertex(xf * v[i])


static func water() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 28:
		for p: Vector2 in [Vector2.ZERO, Vector2.from_angle(TAU * i / 28.0), Vector2.from_angle(TAU * (i + 1) / 28.0)]:
			st.set_normal(Vector3.UP)
			st.set_tangent(Plane(1, 0, 0, 1))
			st.set_uv(p * 0.5 + Vector2(0.5, 0.5))
			st.add_vertex(Vector3(p.x, 0, p.y) * 0.5)
	return st.commit()


static func water_mat() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WATER
	return m


## The lid of new ice on the hole that froze over: plates that lie together, one mesh for each.
static func lid(ice: Material) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for i: int in 5:
		var a0: float = TAU * i / 5.0 + 0.3
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ring := PackedVector3Array()
		for j: int in 6:
			var a: float = a0 + (TAU / 5.0 - 0.035) * j / 5.0
			ring.append(Vector3(cos(a), 0, sin(a)) * (HOLE_R + 0.06))
		var mid := Vector3(cos(a0 + 0.63), 0, sin(a0 + 0.63)) * 0.02
		var up := Vector3(0, 0.05, 0)
		var c: Vector3 = (mid + ring[2] + ring[3]) / 3.0
		for j: int in 5:
			st.set_normal(Vector3.UP)
			for p: Vector3 in [mid + up, ring[j] + up, ring[j + 1] + up]:
				st.add_vertex(p - c)
		for e: Array in [[mid, ring[0]], [ring[5], mid]]:
			var side: Vector3 = Vector3.UP.cross((e[1] as Vector3) - (e[0] as Vector3)).normalized()
			st.set_normal(-side)
			for p: Vector3 in [e[0] + up, e[0], e[1] + up, e[1] + up, e[0], e[1]]:
				st.add_vertex(p - c)
		st.set_material(ice)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.position = c
		mi.set_meta("home", c)
		out.append(mi)
	return out


## A stake at the hole's rim and its red ribbon, pinned to the ice toward where the line leaned (z).
## Where nothing was felt it stays rolled up on the stake.
static func ribbon(points: bool) -> MeshInstance3D:
	var b := _kit()
	b.rod(PLANK, Vector3(0, -0.05, 0.86), Vector3(0, 0.62, 0.95), 0.028, 8)
	b.rod(CREAM, Vector3(0, 0.6, 0.945), Vector3(0, 0.67, 0.955), 0.034, 8)
	if not points:
		b.rod("paint:#c23a2c", Vector3(0, 0.42, 0.915), Vector3(0, 0.55, 0.935), 0.062, 12)
		return _done(b, "Ribbon", false)
	var from := Vector3(0, 0.56, 0.96)
	var to := Vector3(0, 0.04, 1.35)
	for i: int in 9:
		# From the stake down to the ice, then along it, with a few soft waves.
		var p: Vector3 = from.lerp(to, i / 3.0) if i < 3 else Vector3(sin(i * 1.4) * 0.02, 0.035 + 0.02 * absf(sin(i * 1.9)), 1.35 + (i - 3) * 0.2)
		var q: Vector3 = from.lerp(to, (i + 1) / 3.0) if i < 2 else Vector3(sin((i + 1) * 1.4) * 0.02, 0.035 + 0.02 * absf(sin((i + 1) * 1.9)), 1.35 + (i - 2) * 0.2)
		var way: Vector3 = q - p
		b.box("paint:#c23a2c", Vector3(0.12, 0.012, way.length() + 0.02), Transform3D(Basis.looking_at(-way.normalized(), Vector3.UP), (p + q) * 0.5), 0.004)
	# An arrow's head, so its end is told from its beginning.
	for sd: float in [-1.0, 1.0]:
		_box(b, "paint:#c23a2c", Vector3(0.11, 0.014, 0.36), Vector3(sd * 0.1, 0.05, 2.5), Vector3(0, sd * -38.0, 0), 0.004)
	b.rod("steel", Vector3(0, 0.0, 2.6), Vector3(0, 0.12, 2.6), 0.018, 6)
	return _done(b, "Ribbon", false)


## Blocks of clear ice round a flame. The ice and the flame are one node each.
static func lantern(ice: Material) -> Node3D:
	var out := Node3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 6:
		var a: float = TAU * i / 6.0
		_add_prim(st, KitMesh.bevel_box(Vector3(0.09, 0.36 + 0.03 * sin(i * 2.6), 0.17), 0.02), Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.2), Vector3(cos(a) * 0.19, 0.17, sin(a) * 0.19)))
	st.set_material(ice)
	var walls := MeshInstance3D.new()
	walls.mesh = st.commit()
	out.add_child(walls)
	var b := _kit()
	b.add("trim:warm", KitMesh.lathe(PackedVector3Array([Vector3(0.09, 0.02, 0), Vector3(0.12, 0.12, 0), Vector3(0.1, 0.27, 0), Vector3(0.05, 0.37, 0), Vector3(0, 0.4, 0)]), 12))
	out.add_child(_done(b, "Flame", false))
	return out


## The bases' ice with the flame's light in it.
static func lit_ice(ice: ShaderMaterial) -> ShaderMaterial:
	var m := ice.duplicate() as ShaderMaterial
	m.set_shader_parameter("site_local", false)
	m.set_shader_parameter("snow_top", 0.15)
	m.set_shader_parameter("ice_deep", Color(0.35, 0.3, 0.28))
	m.set_shader_parameter("glow", 0.85)
	m.set_shader_parameter("glow_col", Color(1.0, 0.56, 0.2))
	return m


## The dark of a thing that slides along under the ice.
static func shade() -> MeshInstance3D:
	var q := PlaneMesh.new()
	q.size = Vector2(1.9, 1.3)
	var g := Gradient.new()
	g.set_color(0, Color(0.0, 0.015, 0.035, 0.95))
	g.set_color(1, Color(0.01, 0.04, 0.08, 0.0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = t
	q.material = m
	var mi := MeshInstance3D.new()
	mi.name = "Shade"
	mi.mesh = q
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

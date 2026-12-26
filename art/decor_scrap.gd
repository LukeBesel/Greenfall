class_name DecorScrap
extends RefCounted
## Eight Garden Mode decorations made of scrap (data/decor.json; DecorProps.build hands their ids on):
## two that suit each later planet. Ochre: a truck door as a bench, hubcaps as flowers. Tidewell: a wind
## chime of spoons between two oars, a rowing boat full of flowers. Rime: a washing drum as a lantern, a
## kettle as a bird house. Anvil: a cog as a sundial, a heron of shovel blades.
##
## Origin: the middle of the footprint on the ground, facing +Z, nothing outside its own cells.
## Cheap to draw: the parts of one material are one mesh, made once and shared by every copy.
## Solid as they look (tests/test_decor_scrap.gd): what Lumi can step onto (the bench, the boat) is on
## the ground's layer with its top where it is drawn; the tall ones are props, which the camera ignores.

const KINDS: Array[String] = ["truck_bench", "hubcap_flowers", "spoon_chime", "dinghy_bed",
	"drum_lantern", "kettle_house", "cog_sundial", "shovel_heron"]

const WOOD := Color(0.5, 0.37, 0.25)
const WOOD_GREY := Color(0.52, 0.47, 0.4)
const TYRE := Color(0.09, 0.09, 0.095)
const SAND := Color(0.66, 0.46, 0.3)
const SOIL := Color(0.17, 0.12, 0.09)
const WHITE := Color(0.88, 0.87, 0.82)
const LEAF := Color(0.27, 0.42, 0.22)
## The spoons hang from here (m).
const BAR_Y: float = 1.7
## The boat's keel stands this high on its two timbers (m).
const BOAT_Y: float = 0.06

static var _mats: Dictionary = {}
static var _made: Dictionary = {}  # kind -> {material (or material/swing): mesh}


static func build(kind: String) -> Node3D:
	var n := Node3D.new()
	var meshes: Dictionary = _meshes(kind)
	for key: String in meshes:
		var mi := EggProps.mesh(meshes[key], _mat(key.get_slice("/", 0)))
		if key == "glow":
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not "/" in key:
			n.add_child(mi)
			continue
		var s := Swing.new()
		s.name = "Swing" + key.get_slice("/", 1)
		s.phase = 1.9 * float(key.get_slice("/", 1))
		s.position.y = BAR_Y
		s.add_child(mi)
		n.add_child(s)
	match kind:
		"truck_bench":
			EggProps.collider(n, Vector3(1.64, 0.445, 0.6), Vector3(0, 0.2225, -0.04))
			# (The back is over 0.15 m thick: SphereMotor._can_climb looks that far in from behind, found the seat and lifted him.)
			EggProps.collider(n, Vector3(1.48, 1.3, 0.16), Vector3(0, 0.65, -0.41))
		"hubcap_flowers":
			_prop(n, Vector3(0.86, 1.6, 0.7))
		"spoon_chime":
			_prop(n, Vector3(0.92, 1.75, 0.16))
		"dinghy_bed":
			EggProps.collider(n, Vector3(1.32, 0.44, 0.82), Vector3(-0.26, 0.22, 0))
			EggProps.collider(n, Vector3(0.48, 0.44, 0.48), Vector3(0.64, 0.22, 0))
			_flowers(n, "flower_gazania", 0.27, [Vector3(-0.72, 0, 0.14), Vector3(-0.5, 0, -0.18), Vector3(-0.24, 0, 0.16),
				Vector3(0.28, 0, -0.14), Vector3(0.5, 0, 0.1)])
			_flowers(n, "flower_heliophila", 0.31, [Vector3(-0.74, 0, -0.16), Vector3(-0.46, 0, 0.18), Vector3(-0.22, 0, -0.17),
				Vector3(0.3, 0, 0.16), Vector3(0.66, 0, -0.03)])
		"drum_lantern":
			_prop(n, Vector3(0.62, 1.3, 0.62))
			var l := EggProps.glow(Color(1.0, 0.74, 0.44), 1.0, 5.5, Vector3(0, 0.96, 0))
			l.name = "Light"
			YardArt.night_light(l, 1.0)  # with the yard's own lamps: bright at night, faint by day, none far off
			n.add_child(l)
		"kettle_house":
			_prop(n, Vector3(0.4, 1.75, 0.4))
		"cog_sundial":
			_prop(n, Vector3(0.76, 0.88, 0.76))
		"shovel_heron":
			_prop(n, Vector3(0.36, 1.6, 0.84), 0.04)  # as far as its beak: a hop put the tip 15 cm into Lumi
	return n


## A tall thing: solid for Lumi, robots and bales, and the camera does not jump in for it.
static func _prop(n: Node3D, size: Vector3, z: float = 0.0) -> void:
	EggProps.collider(n, size, Vector3(0, size.y * 0.5, z))
	(n.get_child(-1) as StaticBody3D).collision_layer = PhysLayers.PROP


static func _mat(key: String) -> Material:
	if not _mats.has(key):
		var m: Material
		match key:
			"door": m = Mats.worn_paint(Color(0.17, 0.42, 0.45), 0.74, 0.35, 3.0, 0.15)
			"hull": m = Mats.worn_paint(Color(0.3, 0.5, 0.62), 0.76, 0.25, 7.0, 0.15)
			"paint": m = EggProps.paint(0.42)
			"matt": m = EggProps.paint(0.88)
			"glow": m = Mats.lamp(Color(1.0, 0.72, 0.4), 1.5)
			"dark": m = _weathered("dark_steel", 1.0)
			"steel": m = _weathered("steel", 0.5)
			_: m = Mats.metal(key)  # chrome, brass
		_mats[key] = m
	return _mats[key]


## Steel that has stood outside: half as shiny, so that it has a grey of its own. Bare metal only mirrors the sky,
## and thin rods and blades out in a yard were black.
static func _weathered(kind: String, light: float) -> Material:
	var m: StandardMaterial3D = Mats.metal(kind).duplicate()
	if kind == "steel":
		m.albedo_texture = null  # its picture is of rusty plate: that is for the dark iron
	m.metallic = 0.45
	m.roughness = 0.5
	m.albedo_color = Color(light, light * 1.01, light * 1.04)
	return m


static func _meshes(kind: String) -> Dictionary:
	if not _made.has(kind):
		var k: Dictionary = {}
		match kind:
			"truck_bench": _truck_bench(k)
			"hubcap_flowers": _hubcap_flowers(k)
			"spoon_chime": _spoon_chime(k)
			"dinghy_bed": _dinghy_bed(k)
			"drum_lantern": _drum_lantern(k)
			"kettle_house": _kettle_house(k)
			"cog_sundial": _cog_sundial(k)
			"shovel_heron": _shovel_heron(k)
		for key: String in k:
			k[key] = ProcMesh.merge(k[key])
		_made[kind] = k
	return _made[kind]


# --- Parts -------------------------------------------------------------------------------

## One part of `mat`, scaled along its own axes, then turned (degrees), then moved, all in `on`.
static func _put(k: Dictionary, mat: String, mesh: Mesh, pos: Vector3, rot: Vector3 = Vector3.ZERO, col: Color = Color.WHITE,
		scl: Vector3 = Vector3.ONE, on: Transform3D = Transform3D.IDENTITY) -> void:
	if not k.has(mat):
		k[mat] = []
	var b: Basis = Basis.from_euler(rot * (PI / 180.0)) * Basis.from_scale(scl)
	(k[mat] as Array).append(ProcMesh.part(mesh, on * Transform3D(b, pos), col))


## A round bar from `a` up to `b`, `ra` thick (radius) at a and `rb` at b.
static func _rod(k: Dictionary, mat: String, a: Vector3, b: Vector3, ra: float, rb: float, col: Color = Color.WHITE, segs: int = 8) -> void:
	_put(k, mat, ProcMesh.cyl(rb, ra, a.distance_to(b), segs), Vector3.ZERO, Vector3.ZERO, col, Vector3.ONE, _along(a, b))


## Half way between a and b, +Y pointing from a to b.
static func _along(a: Vector3, b: Vector3) -> Transform3D:
	return Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5)


## A flat gear wheel, its middle at `pos`.
static func _cog(k: Dictionary, mat: String, teeth: int, r: float, h: float, pos: Vector3) -> void:
	_put(k, mat, ProcMesh.cyl(r * 0.88, r * 0.88, h, teeth * 2), pos)
	for i: int in teeth:
		var a: float = TAU * i / teeth
		_put(k, mat, ProcMesh.box(Vector3(r * 0.17, h, PI * r * 0.82 / teeth)), Vector3(pos.x + cos(a) * r * 0.92, pos.y, pos.z - sin(a) * r * 0.92), Vector3(0, rad_to_deg(a), 0))


## Triangles for a skin that no simple shape gives. Each faces the way its normals point.
class Faces:
	var at := PackedVector3Array()
	var up := PackedVector3Array()

	func tri(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
		var out: bool = (b - a).cross(c - a).dot(na + nb + nc) > 0.0  # Godot's front is clockwise
		at.append(a)
		at.append(c if out else b)
		at.append(b if out else c)
		up.append(na)
		up.append(nc if out else nb)
		up.append(nb if out else nc)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3) -> void:
		tri(a, b, c, na, nb, nc)
		tri(a, c, d, na, nc, nd)

	func mesh() -> Mesh:
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = at
		arrays[Mesh.ARRAY_NORMAL] = up
		return MeshData.of(arrays)


## A shovel's blade: `length` along +Z from the socket to the tip, hollow side down, two sides thick.
static func _blade(length: float, width: float, dish: float) -> Mesh:
	var s := Faces.new()
	var nu: int = 9
	var nv: int = 6
	for side: float in [1.0, -1.0]:
		for i: int in nu:
			for j: int in nv:
				var p: Array[Vector3] = []
				var q: Array[Vector3] = []
				for c: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
					var u: float = float(c.x) / nu
					var v: float = float(c.y) / nv * 2.0 - 1.0
					var half: float = width * 0.5 * minf(1.0, 0.8 + u * 2.0) * (1.0 - pow(maxf(0.0, (u - 0.5) / 0.5), 2.2))
					p.append(Vector3(v * half, dish * (1.0 - v * v) + side * 0.003, u * length))
					q.append(Vector3(v * dish * 4.0 / width, 1.0, 0.0).normalized() * side)
				s.quad(p[0], p[1], p[2], p[3], q[0], q[1], q[2], q[3])
	return s.mesh()


## Six-sided spots on a drum's side: `rows` x `cols` of them over the height `h`.
static func _holes(r: float, h: float, rows: int, cols: int, size: float) -> Mesh:
	var s := Faces.new()
	for i: int in rows:
		for j: int in cols:
			var a: float = TAU * (j + 0.5 * (i % 2)) / cols
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-sin(a), 0, cos(a))
			var mid: Vector3 = out * r + Vector3(0, h * (float(i) / (rows - 1) - 0.5), 0)
			for t: int in 6:
				var b: float = TAU * t / 6.0
				var c: float = TAU * (t + 1) / 6.0
				s.tri(mid, mid + (side * cos(b) + Vector3.UP * sin(b)) * size, mid + (side * cos(c) + Vector3.UP * sin(c)) * size, out, out, out)
	return s.mesh()


# --- Ochre -------------------------------------------------------------------------------

## How far back the truck's door leans at height y.
static func _lean(y: float) -> float:
	return -0.425 - (y - 0.7) * 0.07


## A plank seat on two wheel rims, a truck door behind it with its window frame still on.
static func _truck_bench(k: Dictionary) -> void:
	for s: float in [-1.0, 1.0]:
		var x: float = s * 0.6
		_put(k, "steel", ProcMesh.cyl(0.18, 0.18, 0.13, 24), Vector3(x, 0.205, -0.04), Vector3(0, 0, 90))
		for e: float in [-1.0, 1.0]:
			_put(k, "steel", ProcMesh.torus(0.165, 0.205, 28, 8), Vector3(x + e * 0.065, 0.205, -0.04), Vector3(0, 0, 90))
			_put(k, "dark", ProcMesh.cyl(0.05, 0.05, 0.02, 14), Vector3(x + e * 0.07, 0.205, -0.04), Vector3(0, 0, 90))
			for i: int in 8:
				var a: float = TAU * i / 8.0
				_put(k, "dark", ProcMesh.cyl(0.024, 0.024, 0.006, 10), Vector3(x + e * 0.066, 0.205 + cos(a) * 0.115, -0.04 + sin(a) * 0.115), Vector3(0, 0, 90))
		_put(k, "dark", ProcMesh.box(Vector3(0.24, 0.016, 0.44)), Vector3(x, 0.008, -0.04))
		_put(k, "dark", ProcMesh.box(Vector3(0.05, 0.5, 0.012)), Vector3(x, 0.655, -0.4845), Vector3.ZERO)
		_put(k, "dark", ProcMesh.box(Vector3(0.05, 0.016, 0.33)), Vector3(x, 0.402, -0.325))
	var tones: Array[Color] = [WOOD, WOOD.lightened(0.08), WOOD.darkened(0.08), WOOD.lightened(0.04), WOOD.darkened(0.04)]
	for i: int in 5:
		_put(k, "matt", ProcMesh.rounded_box(Vector3(1.64, 0.035, 0.112), 0.01, 1), Vector3(0, 0.4275, -0.284 + i * 0.122), Vector3.ZERO, tones[i])
	# The door: panel, crease, handle, window frame; behind it the inner card and the winder.
	_put(k, "door", ProcMesh.rounded_box(Vector3(1.46, 0.54, 0.08), 0.03, 2), Vector3(0, 0.72, _lean(0.72)), Vector3(-4, 0, 0))
	_put(k, "chrome", ProcMesh.box(Vector3(1.38, 0.016, 0.01)), Vector3(0, 0.8, _lean(0.8) + 0.042), Vector3(-4, 0, 0))
	_put(k, "dark", ProcMesh.cyl(0.05, 0.05, 0.006, 16), Vector3(0.52, 0.89, _lean(0.89) + 0.041), Vector3(86, 0, 0), Color.WHITE, Vector3(1.5, 1, 0.7))
	_put(k, "chrome", ProcMesh.rounded_box(Vector3(0.17, 0.026, 0.022), 0.01, 1), Vector3(0.52, 0.89, _lean(0.89) + 0.056), Vector3(-4, 0, 0))
	_put(k, "chrome", ProcMesh.cyl(0.013, 0.013, 0.012, 12), Vector3(0.655, 0.86, _lean(0.86) + 0.043), Vector3(86, 0, 0))
	_rod(k, "door", Vector3(-0.71, 0.97, _lean(0.97)), Vector3(-0.42, 1.3, _lean(1.3)), 0.024, 0.02)
	_rod(k, "door", Vector3(0.7, 0.97, _lean(0.97)), Vector3(0.7, 1.3, _lean(1.3)), 0.024, 0.02)
	_put(k, "door", ProcMesh.capsule(0.02, 1.16), Vector3(0.14, 1.3, _lean(1.3)), Vector3(0, 0, 90))
	_rod(k, "dark", Vector3(-0.34, 0.97, _lean(0.97)), Vector3(-0.34, 1.3, _lean(1.3)), 0.009, 0.009)
	_put(k, "matt", ProcMesh.rounded_box(Vector3(1.3, 0.4, 0.016), 0.006, 1), Vector3(0, 0.72, _lean(0.72) - 0.043), Vector3(-4, 0, 0), Color(0.3, 0.26, 0.21))
	_rod(k, "chrome", Vector3(-0.3, 0.7, _lean(0.7) - 0.056), Vector3(-0.21, 0.76, _lean(0.76) - 0.056), 0.008, 0.008)


## Three hubcaps with petals cut from tin, on iron rods in an old tyre.
static func _hubcap_flowers(k: Dictionary) -> void:
	_put(k, "matt", ProcMesh.torus(0.2, 0.42, 30, 10), Vector3(0, 0.11, 0), Vector3.ZERO, TYRE)
	for i: int in 30:
		var a: float = TAU * i / 30.0
		_put(k, "matt", ProcMesh.box(Vector3(0.018, 0.12, 0.034)), Vector3(cos(a) * 0.415, 0.11, -sin(a) * 0.415), Vector3(0, rad_to_deg(a), 0), TYRE)
	_put(k, "matt", ProcMesh.cyl(0.23, 0.25, 0.05, 22), Vector3(0, 0.13, 0), Vector3.ZERO, SAND)
	for i: int in 9:
		_put(k, "matt", ProcMesh.sphere(0.03, 7, 4), Vector3(cos(i * 2.4) * (0.06 + i * 0.015), 0.16, sin(i * 2.4) * (0.06 + i * 0.015)), Vector3(0, i * 50, 0),
			SAND.lightened(0.05 * (i % 4)), Vector3(1.2, 0.6, 0.9))
	_hubcap(k, Vector3(-0.04, 1.5, -0.06), Vector3(-0.05, 0.14, -0.04), 0.26, Color(0.86, 0.6, 0.13))
	_hubcap(k, Vector3(0.23, 1.09, 0.05), Vector3(0.06, 0.14, 0.03), 0.23, Color(0.76, 0.27, 0.13))
	_hubcap(k, Vector3(-0.24, 0.82, 0.1), Vector3(-0.09, 0.14, 0.07), 0.2, Color(0.87, 0.82, 0.68))


static func _hubcap(k: Dictionary, head: Vector3, foot: Vector3, r: float, col: Color) -> void:
	var knee := Vector3(foot.x + (head.x - foot.x) * 0.3, foot.y + (head.y - foot.y) * 0.55, foot.z - 0.02)
	_rod(k, "dark", foot, knee, 0.012, 0.011)
	_rod(k, "dark", knee, Vector3(head.x, head.y, head.z - 0.015), 0.011, 0.01)
	for i: int in 2:
		var turn: float = 35.0 + i * 170.0 + head.x * 200.0
		_put(k, "paint", ProcMesh.sphere(1.0, 10, 5), Vector3(knee.x + cos(deg_to_rad(turn)) * 0.09, knee.y - 0.12 + i * 0.09, knee.z - sin(deg_to_rad(turn)) * 0.09),
			Vector3(0, turn, 24), LEAF, Vector3(0.1, 0.006, 0.036))
	var on := Transform3D(Basis.from_euler(Vector3(deg_to_rad(66.0), 0, 0)), head)
	for i: int in 14:
		var a: float = TAU * i / 14.0
		var far: float = 0.66 if i % 2 == 0 else 0.62
		_put(k, "paint", ProcMesh.sphere(1.0, 8, 3), Vector3(cos(a) * r * far, 0.004 * (i % 2), -sin(a) * r * far), Vector3(0, rad_to_deg(a), 7),
			col if i % 2 == 0 else col.darkened(0.12), Vector3(r * 0.34, 0.005, r * 0.135), on)
	_put(k, "chrome", ProcMesh.cyl(r * 0.36, r * 0.42, 0.022, 26), Vector3(0, 0.012, 0), Vector3.ZERO, Color.WHITE, Vector3.ONE, on)
	_put(k, "chrome", ProcMesh.torus(r * 0.36, r * 0.44, 24, 5), Vector3(0, 0.014, 0), Vector3.ZERO, Color.WHITE, Vector3.ONE, on)
	_put(k, "chrome", ProcMesh.hemisphere(r * 0.2, 18, 5), Vector3(0, 0.022, 0), Vector3.ZERO, Color.WHITE, Vector3(1, 0.6, 1), on)
	for i: int in 10:
		var a: float = TAU * i / 10.0
		_put(k, "dark", ProcMesh.box(Vector3(r * 0.09, 0.004, r * 0.04)), Vector3(cos(a) * r * 0.28, 0.0235, -sin(a) * r * 0.28), Vector3(0, rad_to_deg(a), 0),
			Color.WHITE, Vector3.ONE, on)


# --- Tidewell ----------------------------------------------------------------------------

## Galley spoons and forks on wires, from a pipe between two old oars.
static func _spoon_chime(k: Dictionary) -> void:
	for s: float in [-1.0, 1.0]:
		var x: float = s * 0.39
		_rod(k, "matt", Vector3(x, 0.03, 0), Vector3(x, 1.8, 0), 0.026, 0.022, WOOD_GREY, 12)
		_put(k, "matt", ProcMesh.cyl(0.065, 0.023, 0.17, 14), Vector3(x, 1.79, 0), Vector3.ZERO, WOOD_GREY, Vector3(1, 1, 0.34))
		_put(k, "matt", ProcMesh.rounded_box(Vector3(0.13, 0.24, 0.022), 0.01, 2), Vector3(x, 1.98, 0), Vector3.ZERO, WOOD_GREY)
		_put(k, "paint", ProcMesh.rounded_box(Vector3(0.136, 0.14, 0.026), 0.012, 2), Vector3(x, 2.14, 0), Vector3.ZERO, Color(0.66, 0.2, 0.15))
		_put(k, "matt", ProcMesh.rounded_box(Vector3(0.09, 0.07, 0.62), 0.012, 1), Vector3(x, 0.035, 0), Vector3.ZERO, WOOD_GREY.darkened(0.2))
		for e: float in [-1.0, 1.0]:
			_rod(k, "dark", Vector3(x, 0.06, e * 0.25), Vector3(x, 0.4, e * 0.02), 0.01, 0.01)
		for i: int in 4:
			_put(k, "matt", ProcMesh.torus(0.02, 0.036, 12, 6), Vector3(x, 1.67 + i * 0.016, 0), Vector3(0, 0, 4 if i % 2 == 0 else -4), Color(0.7, 0.62, 0.46))
	_put(k, "matt", ProcMesh.rounded_box(Vector3(0.74, 0.05, 0.06), 0.01, 1), Vector3(0, 0.05, 0), Vector3.ZERO, WOOD_GREY.darkened(0.1))
	_put(k, "steel", ProcMesh.cyl(0.014, 0.014, 0.9, 10), Vector3(0, BAR_Y, 0), Vector3(0, 0, 90))
	for i: int in 9:
		var g: String = "chrome/1" if i % 2 == 0 else "chrome/2"
		var x: float = -0.28 + i * 0.07
		var y: float = -0.17 - 0.055 * ((i * 3) % 4)
		_put(k, g, ProcMesh.torus(0.013, 0.019, 10, 4), Vector3(x, 0, 0), Vector3(0, 0, 90))
		_put(k, g, ProcMesh.cyl(0.0022, 0.0022, absf(y), 5), Vector3(x, y * 0.5, 0))
		_cutlery(k, g, Vector3(x, y, 0), (i * 47) % 70 - 35.0, i % 3 == 1)


## A spoon or a fork hung up by the end of its handle at `top`, turned `yaw` degrees.
static func _cutlery(k: Dictionary, mat: String, top: Vector3, yaw: float, fork: bool) -> void:
	var on := Transform3D(Basis.from_euler(Vector3(0, deg_to_rad(yaw), 0)), top)
	_put(k, mat, ProcMesh.cyl(0.0105, 0.005, 0.15, 8), Vector3(0, -0.075, 0), Vector3.ZERO, Color.WHITE, Vector3(1, 1, 0.3), on)
	if not fork:
		_put(k, mat, ProcMesh.sphere(1.0, 12, 6), Vector3(0, -0.19, 0.003), Vector3(6, 0, 0), Color.WHITE, Vector3(0.027, 0.045, 0.008), on)
		return
	_put(k, mat, ProcMesh.sphere(1.0, 10, 5), Vector3(0, -0.165, 0.002), Vector3.ZERO, Color.WHITE, Vector3(0.021, 0.026, 0.005), on)
	for t: int in 4:
		_put(k, mat, ProcMesh.cyl(0.0032, 0.0018, 0.055, 5), Vector3(-0.0165 + t * 0.011, -0.205, 0.002), Vector3.ZERO, Color.WHITE, Vector3.ONE, on)


## The boat's side `t` of the way from the stern to the bow: half its width, its rail and its keel (m).
static func _boat(t: float) -> Vector3:
	var beam: float = 0.012 + 0.415 * (1.0 - pow(maxf(0.0, (t - 0.35) / 0.65), 2.5)) * lerpf(0.84, 1.0, minf(t / 0.35, 1.0))
	return Vector3(beam, 0.34 + 0.09 * pow(absf(t - 0.4) / 0.6, 2.0), 0.2 * pow(t, 6.0))


static func _boat_x(t: float) -> float:
	return -0.9 + 1.82 * t


## A point of its skin: `a` 0 at the keel, 1 at the rail; `s` the side; `thin` how much further in.
static func _boat_at(t: float, a: float, s: float, thin: float) -> Vector3:
	var b: Vector3 = _boat(t)
	return Vector3(_boat_x(t), BOAT_Y + b.z + (b.y - b.z) * (1.0 - cos(a * PI * 0.5)), s * maxf(0.0, b.x - thin) * pow(sin(a * PI * 0.5), 0.75))


## The hull: outside, the inside down to the soil, and the flat stern.
static func _hull() -> Mesh:
	var s := Faces.new()
	var nt: int = 16
	var na: int = 7
	for side: float in [-1.0, 1.0]:
		for i: int in nt:
			for j: int in na:
				var p: Array[Vector3] = []
				var q: Array[Vector3] = []
				for c: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
					var t: float = float(c.x) / nt
					var a: float = float(c.y) / na
					p.append(_boat_at(t, a, side, 0.0))
					var along: Vector3 = _boat_at(minf(t + 0.03, 1.0), a, side, 0.0) - _boat_at(maxf(t - 0.03, 0.0), a, side, 0.0)
					var over: Vector3 = _boat_at(t, minf(a + 0.05, 1.0), side, 0.0) - _boat_at(t, maxf(a - 0.05, 0.02), side, 0.0)
					var n: Vector3 = along.cross(over).normalized()
					q.append(n if n.z * side > 0.0 or (absf(n.z) < 0.01 and n.y < 0.0) else -n)
				s.quad(p[0], p[1], p[2], p[3], q[0], q[1], q[2], q[3])
				if j >= na - 3:
					s.quad(_boat_at(float(i) / nt, float(j) / na, side, 0.022), _boat_at(float(i + 1) / nt, float(j) / na, side, 0.022),
						_boat_at(float(i + 1) / nt, float(j + 1) / na, side, 0.022), _boat_at(float(i) / nt, float(j + 1) / na, side, 0.022), -q[0], -q[1], -q[2], -q[3])
		for j: int in na:
			var b: float = float(j) / na
			var c: float = float(j + 1) / na
			var top: float = _boat_at(0.0, 1.0, side, 0.0).y
			var p0: Vector3 = _boat_at(0.0, b, side, 0.0)
			var p1: Vector3 = _boat_at(0.0, c, side, 0.0)
			for way: float in [-1.0, 1.0]:  # seen from behind, and from inside above the soil
				var x: float = 0.0 if way < 0.0 else 0.022
				var n := Vector3(way, 0, 0)
				s.quad(Vector3(p0.x + x, p0.y, p0.z), Vector3(p1.x + x, p1.y, p1.z), Vector3(p1.x + x, top, p1.z), Vector3(p0.x + x, top, p0.z), n, n, n, n)
	return s.mesh()


## An old rowing boat on two timbers, full of soil. (The flowers: build.)
static func _dinghy_bed(k: Dictionary) -> void:
	_put(k, "hull", _hull(), Vector3.ZERO)
	for x: float in [-0.52, 0.36]:
		_put(k, "matt", ProcMesh.rounded_box(Vector3(0.1, 0.12, 0.62), 0.012, 1), Vector3(x, 0.06, 0), Vector3.ZERO, WOOD_GREY.darkened(0.25))
	var nt: int = 16
	for side: float in [-1.0, 1.0]:
		for i: int in nt:
			_rod(k, "matt", _boat_at(float(i) / nt, 1.0, side, 0.0), _boat_at(float(i + 1) / nt, 1.0, side, 0.0), 0.019, 0.019, WOOD, 6)
		_put(k, "steel", ProcMesh.torus(0.016, 0.026, 12, 5), Vector3(-0.02, 0.45, side * 0.425), Vector3(90, 0, 0))
		_rod(k, "steel", Vector3(-0.02, 0.39, side * 0.425), Vector3(-0.02, 0.43, side * 0.425), 0.007, 0.007)
	_rod(k, "matt", _boat_at(1.0, 0.0, 1.0, 0.0), _boat_at(1.0, 1.0, 1.0, 0.0), 0.022, 0.026, WOOD, 8)
	_put(k, "matt", ProcMesh.rounded_box(Vector3(0.035, 0.05, 0.74), 0.01, 1), Vector3(-0.9, _boat_at(0.0, 1.0, 1.0, 0.0).y, 0), Vector3.ZERO, WOOD)
	# The thwart (its seat) and the soil on both sides of it.
	_put(k, "matt", ProcMesh.rounded_box(Vector3(0.2, 0.03, 0.8), 0.008, 1), Vector3(0.02, 0.365, 0), Vector3.ZERO, WOOD.lightened(0.06))
	var s := Faces.new()
	for i: int in nt:
		var a: float = float(i) / nt
		var b: float = float(i + 1) / nt
		for side: float in [-1.0, 1.0]:
			var pa := Vector3(_boat_x(a), 0.31, side * maxf(0.0, _boat(a).x - 0.035))
			var pb := Vector3(_boat_x(b), 0.31, side * maxf(0.0, _boat(b).x - 0.035))
			s.quad(Vector3(pa.x, 0.335, 0), Vector3(pb.x, 0.335, 0), pb, pa, Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP)
	_put(k, "matt", s.mesh(), Vector3.ZERO, Vector3.ZERO, SOIL)


## One kind of flower at each point of the soil, `h` tall: one draw for all of them.
static func _flowers(n: Node3D, id: String, h: float, at: Array[Vector3]) -> void:
	# The slimmest plant of the file: its wide clumps, made `h` tall, would lie a metre and more across, far
	# over the boat's sides. As thin as the gardens have them, so that work is done once for both.
	var plant: Mesh = null
	var least: float = INF
	for m: Mesh in PlantParts.variants(id, Garden.VARIANT_TRIS):
		var size: Vector3 = m.get_aabb().size
		var wide: float = maxf(size.x, size.z) / maxf(size.y, 0.01)
		if wide < least:
			least = wide
			plant = m
	if plant == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = plant
	mm.instance_count = at.size()
	var ab: AABB = plant.get_aabb()
	var mid: Vector3 = ab.get_center()
	for i: int in at.size():
		var b: Basis = Basis(Vector3.UP, i * 2.4) * Basis.from_scale(Vector3.ONE * (h * (1.0 - 0.09 * (i % 3)) / maxf(ab.size.y, 0.01)))
		mm.set_instance_transform(i, Transform3D(b, Vector3(at[i].x, 0.325, at[i].z) - b * Vector3(mid.x, ab.position.y, mid.z)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	n.add_child(mi)


# --- Rime --------------------------------------------------------------------------------

## A washing machine's drum on three pipe legs, warm light in its holes, an old pan as its lid.
static func _drum_lantern(k: Dictionary) -> void:
	_put(k, "steel", ProcMesh.cyl(0.26, 0.26, 0.42, 36), Vector3(0, 0.96, 0))
	for y: float in [0.755, 1.165]:
		_put(k, "chrome", ProcMesh.torus(0.243, 0.275, 36, 8), Vector3(0, y, 0))
	_put(k, "glow", _holes(0.2622, 0.31, 6, 22, 0.0135), Vector3(0, 0.96, 0))
	_put(k, "glow", ProcMesh.cyl(0.21, 0.21, 0.012, 24), Vector3(0, 0.748, 0))
	_put(k, "glow", ProcMesh.cyl(0.19, 0.19, 0.03, 24), Vector3(0, 1.185, 0))
	for i: int in 3:
		var a: float = TAU * (i + 0.25) / 3.0
		_rod(k, "dark", Vector3(cos(a) * 0.4, 0.012, sin(a) * 0.4), Vector3(cos(a) * 0.235, 0.8, sin(a) * 0.235), 0.016, 0.016, Color.WHITE, 10)
		_put(k, "dark", ProcMesh.cyl(0.03, 0.036, 0.02, 12), Vector3(cos(a) * 0.4, 0.01, sin(a) * 0.4))
		_rod(k, "dark", Vector3(cos(a) * 0.24, 1.15, sin(a) * 0.24), Vector3(cos(a) * 0.24, 1.25, sin(a) * 0.24), 0.007, 0.007)
	_put(k, "dark", ProcMesh.torus(0.311, 0.329, 36, 6), Vector3(0, 0.35, 0))
	_put(k, "dark", ProcMesh.cyl(0.2, 0.335, 0.06, 32), Vector3(0, 1.265, 0))
	_put(k, "dark", ProcMesh.cyl(0.06, 0.2, 0.03, 32), Vector3(0, 1.31, 0))
	_put(k, "brass", ProcMesh.cyl(0.012, 0.016, 0.035, 10), Vector3(0, 1.34, 0))
	_put(k, "brass", ProcMesh.sphere(0.026, 14, 7), Vector3(0, 1.375, 0))


## An enamel kettle on a pipe, a round door cut into its side with a teaspoon to land on.
static func _kettle_house(k: Dictionary) -> void:
	var enamel := Color(0.12, 0.23, 0.36)
	_put(k, "dark", ProcMesh.cyl(0.2, 0.2, 0.03, 30), Vector3(0, 0.015, 0))
	_put(k, "dark", ProcMesh.cyl(0.075, 0.1, 0.06, 20), Vector3(0, 0.06, 0))
	for i: int in 5:
		var a: float = TAU * i / 5.0
		_put(k, "steel", ProcMesh.cyl(0.013, 0.013, 0.016, 6), Vector3(cos(a) * 0.145, 0.036, sin(a) * 0.145))
	_put(k, "steel", ProcMesh.cyl(0.027, 0.027, 1.34, 14), Vector3(0, 0.73, 0))
	_put(k, "matt", ProcMesh.cyl(0.2, 0.2, 0.028, 28), Vector3(0, 1.4, 0), Vector3.ZERO, WOOD)
	for s: float in [-1.0, 1.0]:
		_rod(k, "dark", Vector3(0, 1.24, s * 0.02), Vector3(0, 1.385, s * 0.14), 0.007, 0.007)
	# The kettle.
	_put(k, "paint", ProcMesh.cyl(0.178, 0.185, 0.12, 32), Vector3(0, 1.485, 0), Vector3.ZERO, enamel)
	_put(k, "paint", ProcMesh.cyl(0.162, 0.178, 0.05, 32), Vector3(0, 1.57, 0), Vector3.ZERO, enamel)
	_put(k, "paint", ProcMesh.hemisphere(0.162, 32, 7), Vector3(0, 1.595, 0), Vector3.ZERO, enamel, Vector3(1, 0.42, 1))
	_put(k, "paint", ProcMesh.torus(0.176, 0.192, 32, 6), Vector3(0, 1.424, 0), Vector3.ZERO, WHITE)
	_put(k, "paint", ProcMesh.cyl(0.082, 0.088, 0.016, 26), Vector3(0, 1.652, 0), Vector3.ZERO, WHITE)
	_put(k, "matt", ProcMesh.sphere(0.021, 12, 6), Vector3(0, 1.678, 0), Vector3.ZERO, TYRE)
	_rod(k, "paint", Vector3(0.155, 1.47, 0), Vector3(0.265, 1.585, 0), 0.034, 0.021, enamel, 14)
	_rod(k, "paint", Vector3(0.265, 1.585, 0), Vector3(0.315, 1.605, 0), 0.021, 0.017, WHITE, 14)
	for i: int in 9:
		var a: float = deg_to_rad(18.0 + i * 16.0)
		var b: float = deg_to_rad(18.0 + (i + 1) * 16.0)
		var grip: bool = i >= 3 and i <= 5
		_rod(k, "matt" if grip else "dark", Vector3(cos(a) * 0.168, 1.6 + sin(a) * 0.18, 0), Vector3(cos(b) * 0.168, 1.6 + sin(b) * 0.18, 0),
			0.013 if grip else 0.006, 0.013 if grip else 0.006, WOOD if grip else Color.WHITE, 8)
	# Its door, and the spoon under it.
	_put(k, "matt", ProcMesh.cyl(0.043, 0.043, 0.02, 22), Vector3(0, 1.525, 0.171), Vector3(90, 0, 0), Color(0.02, 0.02, 0.022))
	_put(k, "brass", ProcMesh.torus(0.041, 0.055, 24, 7), Vector3(0, 1.525, 0.18), Vector3(90, 0, 0))
	_rod(k, "chrome", Vector3(0, 1.452, 0.17), Vector3(0, 1.456, 0.27), 0.005, 0.004)
	_put(k, "chrome", ProcMesh.sphere(1.0, 12, 6), Vector3(0, 1.456, 0.29), Vector3.ZERO, Color.WHITE, Vector3(0.018, 0.005, 0.027))
	# A mug of seeds under the board.
	_rod(k, "dark", Vector3(-0.155, 1.335, 0), Vector3(-0.155, 1.39, 0), 0.004, 0.004)
	_put(k, "paint", ProcMesh.cyl(0.043, 0.037, 0.075, 18), Vector3(-0.155, 1.275, 0), Vector3.ZERO, WHITE)
	_put(k, "paint", ProcMesh.torus(0.039, 0.047, 18, 5), Vector3(-0.155, 1.312, 0), Vector3.ZERO, enamel)
	_put(k, "matt", ProcMesh.cyl(0.036, 0.036, 0.008, 14), Vector3(-0.155, 1.312, 0), Vector3.ZERO, Color(0.42, 0.31, 0.16))


# --- Anvil -------------------------------------------------------------------------------

## A big cog as the dial, a rail standing on a smaller one, a rail spike for the shadow.
static func _cog_sundial(k: Dictionary) -> void:
	_cog(k, "dark", 16, 0.4, 0.07, Vector3(0, 0.035, 0))
	_put(k, "steel", ProcMesh.cyl(0.13, 0.15, 0.03, 24), Vector3(0, 0.085, 0))
	_put(k, "dark", ProcMesh.box(Vector3(0.15, 0.7, 0.026)), Vector3(0, 0.44, -0.075))
	_put(k, "dark", ProcMesh.box(Vector3(0.03, 0.7, 0.13)), Vector3(0, 0.44, 0))
	_put(k, "steel", ProcMesh.rounded_box(Vector3(0.078, 0.7, 0.045), 0.014, 2), Vector3(0, 0.44, 0.075))
	_put(k, "steel", ProcMesh.cyl(0.17, 0.12, 0.03, 24), Vector3(0, 0.795, 0))
	_cog(k, "dark", 24, 0.43, 0.05, Vector3(0, 0.835, 0))
	_put(k, "brass", ProcMesh.cyl(0.31, 0.315, 0.012, 48), Vector3(0, 0.864, 0))
	_put(k, "dark", ProcMesh.torus(0.212, 0.219, 44, 5), Vector3(0, 0.87, 0))
	for i: int in 12:
		var a: float = TAU * i / 12.0
		var big: bool = i % 3 == 0
		_put(k, "dark", ProcMesh.box(Vector3(0.06 if big else 0.038, 0.006, 0.014 if big else 0.008)), Vector3(cos(a) * 0.262, 0.872, sin(a) * 0.262), Vector3(0, -rad_to_deg(a), 0))
	for i: int in 6:
		var a: float = TAU * (i + 0.5) / 6.0
		_put(k, "steel", ProcMesh.cyl(0.016, 0.016, 0.018, 6), Vector3(cos(a) * 0.345, 0.868, sin(a) * 0.345))
	_put(k, "steel", ProcMesh.cyl(0.028, 0.034, 0.016, 6), Vector3(0, 0.876, 0.07))
	_rod(k, "steel", Vector3(0, 0.872, 0.07), Vector3(0, 1.12, -0.14), 0.017, 0.013, Color.WHITE, 4)
	_rod(k, "steel", Vector3(0, 1.12, -0.14), Vector3(0, 1.17, -0.182), 0.013, 0.002, Color.WHITE, 4)


## A heron: a gas bottle and shovel blades for its body, a spring for its neck, a hammer's head.
static func _shovel_heron(k: Dictionary) -> void:
	_put(k, "dark", ProcMesh.cyl(0.29, 0.3, 0.03, 32), Vector3(0, 0.015, 0))
	for i: int in 8:
		var a: float = TAU * (i + 0.5) / 8.0
		_put(k, "steel", ProcMesh.cyl(0.013, 0.015, 0.014, 6), Vector3(cos(a) * 0.255, 0.035, sin(a) * 0.255))
	# Legs of iron rod with a nut for each knee, toes of nails.
	var feet: Array[Vector3] = [Vector3(-0.07, 0.036, -0.05), Vector3(0.075, 0.036, 0.09)]
	var knees: Array[Vector3] = [Vector3(-0.065, 0.42, -0.07), Vector3(0.07, 0.43, -0.04)]
	for i: int in 2:
		var f: Vector3 = feet[i]
		_rod(k, "dark", f, knees[i], 0.009, 0.01)
		_rod(k, "dark", knees[i], Vector3(-0.05 + i * 0.1, 0.8, -0.04), 0.01, 0.013)
		_put(k, "steel", ProcMesh.cyl(0.02, 0.02, 0.022, 6), knees[i], Vector3(0, 0, 90))
		for t: int in 4:
			var a: float = deg_to_rad([-32.0, 0.0, 32.0, 180.0][t])
			var long: float = 0.12 if t < 3 else 0.06
			_put(k, "steel", ProcMesh.cyl(0.002, 0.0065, long, 6), Vector3(f.x + sin(a) * long * 0.5, 0.038, f.z + cos(a) * long * 0.5), Vector3(90, rad_to_deg(a), 0))
	_put(k, "dark", ProcMesh.capsule(0.092, 0.47), Vector3(0, 0.87, -0.03), Vector3(62, 0, 0))
	# Two shovel blades for wings, one under them for the back, a garden fork for the tail.
	for s: float in [-1.0, 1.0]:
		_put(k, "steel", _blade(0.46, 0.23, 0.035), Vector3(s * 0.078, 0.98, 0.13), Vector3(25, 180, s * 62), Color.WHITE)
		_put(k, "steel", ProcMesh.cyl(0.018, 0.024, 0.09, 12), Vector3(s * 0.088, 0.995, 0.155), Vector3(68, 0, 0))
		_put(k, "steel", ProcMesh.sphere(0.007, 8, 4), Vector3(s * 0.112, 0.955, 0.075))
	_put(k, "steel", _blade(0.44, 0.17, 0.03), Vector3(0, 0.985, 0.1), Vector3(29, 180, 0))
	for t: int in 4:
		var x: float = -0.036 + t * 0.024
		_rod(k, "steel", Vector3(x, 0.79, -0.2), Vector3(x * 1.5, 0.66, -0.45), 0.007, 0.003)
	_put(k, "steel", ProcMesh.cyl(0.009, 0.009, 0.09, 8), Vector3(0, 0.785, -0.205), Vector3(0, 0, 90))
	# The neck: an S of iron inside a spring.
	var neck: Array[Vector3] = [Vector3(0, 0.96, 0.15), Vector3(0, 1.05, 0.235), Vector3(0, 1.16, 0.262), Vector3(0, 1.27, 0.22),
		Vector3(0, 1.37, 0.17), Vector3(0, 1.46, 0.165), Vector3(0, 1.535, 0.2)]
	for i: int in 6:
		var r: float = 0.036 - i * 0.0028
		_rod(k, "dark", neck[i], neck[i + 1], r - 0.008, r - 0.011, Color.WHITE, 10)
		for t: int in 5:
			_put(k, "steel", ProcMesh.torus(r - 0.01, r, 12, 5), Vector3(0, neck[i].distance_to(neck[i + 1]) * (t * 0.2 - 0.4), 0), Vector3(9, 0, 0), Color.WHITE, Vector3.ONE,
				_along(neck[i], neck[i + 1]))
	# The head: a ball hammer's, its ball at the back; a spike for the beak, two nails for the crest.
	_rod(k, "steel", Vector3(0, 1.553, 0.17), Vector3(0, 1.55, 0.29), 0.021, 0.027, Color.WHITE, 14)
	_put(k, "steel", ProcMesh.sphere(0.028, 14, 7), Vector3(0, 1.553, 0.165))
	_rod(k, "dark", Vector3(0, 1.548, 0.285), Vector3(0, 1.52, 0.492), 0.015, 0.002, Color.WHITE, 8)
	for s: float in [-1.0, 1.0]:
		_put(k, "brass", ProcMesh.cyl(0.009, 0.009, 0.008, 12), Vector3(s * 0.026, 1.56, 0.255), Vector3(0, 0, 90))
		_rod(k, "dark", Vector3(s * 0.008, 1.57, 0.17), Vector3(s * 0.018, 1.585, 0.03), 0.004, 0.0015, Color.WHITE, 6)


# --- Moving ------------------------------------------------------------------------------

## What hangs from here sways a little, near the camera only, and not at all with Reduced motion.
class Swing:
	extends Node3D
	const NEAR_M: float = 40.0
	const DEG: float = 5.0
	var phase: float = 0.0
	var _t: float = 0.0

	func _process(delta: float) -> void:
		if Settings.reduced_motion:
			rotation = Vector3.ZERO
			return
		var cam: Camera3D = get_viewport().get_camera_3d()
		if cam == null or cam.global_position.distance_squared_to(global_position) > NEAR_M * NEAR_M:
			return
		_t += delta
		rotation.x = deg_to_rad(DEG) * (0.7 * sin(_t * 1.7 + phase) + 0.3 * sin(_t * 2.9 + phase * 2.0))

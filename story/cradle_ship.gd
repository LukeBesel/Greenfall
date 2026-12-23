class_name CradleShip
extends Node3D
## The ark *Cradle*: the ship the Settlers sleep on, with the last plants under glass.
## A wedge-shaped rescue carrier with split heat sails and armoured outboard drives.
##   - the garden dome on its back (ribbed glass, small trees inside, a green glow): the seed
##     vault, where Lumi lives. `breach` breaks a hole in it
##   - a turning induction ring around the central drive
##   - an engine block: one main bell and four nacelles (they go dark with `thrust` 0)
##   - a keel with six drop pods docked under it (story/escape_pod.gd)
##   - a bridge visor on the nose, a dish on the back, running lights nose to tail
## All built in code (no model file), about 52 m long; flies toward -Z.
## API (the intro, the core-charge memories, the Bloom finale, the Homecoming): alarm, thrust,
## ring_speed, power, breach, dome_world(), breach_world(), engine_world(), dock_world(), pod_world(k),
## pod_xform(k), release_pod(k), wake_points(), CYAN, ALARM, PEARL, TANGERINE.

const CYAN := Color(0.3, 0.9, 1.0)
## [g8film] The ark's own lines and engines are warm (docs/ART_DIRECTION.md: cyan is Lumi's alone,
## engines burn warm). CYAN stays for callers; nothing on the ship uses it.
const LAMP := Color(1.0, 0.86, 0.62)
const ALARM := Color(1.0, 0.16, 0.1)
## Settler colours shared with the other ships.
const PEARL := Color(0.851, 0.824, 0.769)
const TANGERINE := Color(1.0, 0.5, 0.16)
const GRAPHITE := Color(0.19, 0.21, 0.24)
const PLATE := Color(0.6, 0.6, 0.6)
const VAULT_LAMP := Color(1.0, 0.88, 0.66)
const POD_Y: float = -7.05
const POD_Z0: float = -8.5
const POD_DZ: float = 2.7
const DOME_AT := Vector3(0, 4.9, -4.5)
const DOME_R: float = 4.2
const DOME_SY: float = 0.85
## The docking port under the belly, ahead of the pod row.
const DOCK_Z: float = -13.0
## The hull is wider than it is tall.
const HULL_SX: float = 1.3
const HULL_SHADER := preload("res://art/shaders/ark_hull.gdshader")
const DOME_SHADER := preload("res://art/shaders/ark_dome.gdshader")
## The hull's profile, nose to tail: (z, radius).
const PROFILE: Array[Vector2] = [
	Vector2(-23.0, 0.0), Vector2(-22.7, 0.9), Vector2(-21.9, 1.9), Vector2(-20.6, 2.8), Vector2(-18.8, 3.55),
	Vector2(-16.5, 4.1), Vector2(-14.3, 4.42), Vector2(-13.7, 4.47), Vector2(-10.0, 4.72), Vector2(-5.0, 4.8),
	Vector2(5.0, 4.8), Vector2(9.5, 4.6), Vector2(12.0, 4.32), Vector2(13.0, 4.18), Vector2(15.5, 3.7),
	Vector2(17.6, 3.2), Vector2(18.0, 3.65), Vector2(21.0, 3.55), Vector2(21.4, 2.7), Vector2(21.4, 0.0),
]

## 0..1: windows, seams and running lights pulse red (the meteor storm).
var alarm: float = 0.0
## Engine glow multiplier (0 = engines dead).
var thrust: float = 1.0
## How fast the ring turns and the line lights breathe.
var ring_speed: float = 0.12
## 0..1: how many windows are lit (the storm puts half the ship in the dark).
var power: float = 1.0
## 0..1: a hole broken in the garden dome (toward `breach_dir`, in the dome's own space).
var breach: float = 0.0
var breach_dir := Vector3(0.75, 0.55, -0.35)

## Set before entering the tree: _ready() then leaves the ship to build(), which takes a frame for each part.
var in_pieces := false

var _ring: Node3D
var _hull_mat: ShaderMaterial
var _ring_mat: ShaderMaterial
var _dome_mat: ShaderMaterial
var _glow: StandardMaterial3D
var _seam: StandardMaterial3D
var _engine: StandardMaterial3D
var _vault: StandardMaterial3D
var _nav: StandardMaterial3D
var _plume: StandardMaterial3D
var _pods: Array[Node3D] = []
var _lights: MultiMeshInstance3D
var _light_z: Array[float] = []
var _flank: Array[Vector3] = []
var _t: float = 0.0
var _vault_light: OmniLight3D
var _engine_light: OmniLight3D


# --- Mesh helpers ------------------------------------------------------------------------

## The hull's radius at z (before the sideways stretch).
static func radius_at(z: float) -> float:
	if z <= PROFILE[0].x or z >= PROFILE[-1].x:
		return 0.0
	for i: int in PROFILE.size() - 1:
		if z >= PROFILE[i].x and z <= PROFILE[i + 1].x and PROFILE[i + 1].x > PROFILE[i].x:
			return lerpf(PROFILE[i].y, PROFILE[i + 1].y, (z - PROFILE[i].x) / (PROFILE[i + 1].x - PROFILE[i].x))
	return 0.0


## A point on the hull's skin: `a` radians from the top (positive toward +X), `out` metres proud.
static func skin(z: float, a: float, out: float = 0.0) -> Vector3:
	var r: float = radius_at(z)
	return Vector3(sin(a) * (r * HULL_SX + out), cos(a) * (r + out), z)


static func skin_normal(_z: float, a: float) -> Vector3:
	return Vector3(sin(a) / HULL_SX, cos(a), 0.0).normalized()


## One quad ([point, normal, uv] x 4) as two triangles, wound so its front is the side the
## normals point to (Godot's front faces are clockwise).
static func _emit(st: SurfaceTool, quad: Array, col: Color) -> void:
	var p0: Vector3 = quad[0][0]
	var order: Array[int] = [0, 1, 2, 0, 2, 3]
	var n: Vector3 = (quad[0][1] as Vector3) + (quad[2][1] as Vector3)
	var geo: Vector3 = ((quad[2][0] as Vector3) - p0).cross((quad[1][0] as Vector3) - p0)
	if geo.length() < 0.000001:
		geo = ((quad[3][0] as Vector3) - p0).cross((quad[2][0] as Vector3) - p0)
	if geo.dot(n) < 0.0:
		order = [0, 2, 1, 0, 3, 2]
	for k: int in order:
		st.set_color(col)
		st.set_normal(quad[k][1])
		st.set_uv(quad[k][2])
		if quad[k].size() > 3:
			st.set_uv2(quad[k][3])
		st.add_vertex(quad[k][0])


## A shape turned round the Z axis from rows of [z, radius, colour] (colour.a = windows allowed),
## stretched sideways by sx. Smooth round the axis; each row band keeps its own colour.
## UV: x = metres round the shape, y = metres along it.
static func lathe(rows: Array, sides: int, sx: float = 1.0, girth: float = 30.0, a_from: float = 0.0, a_to: float = TAU) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in rows.size() - 1:
		var z0: float = float(rows[i][0])
		var r0: float = float(rows[i][1])
		var z1: float = float(rows[i + 1][0])
		var r1: float = float(rows[i + 1][1])
		var col: Color = rows[i][2]
		var slope := Vector2(z1 - z0, r1 - r0)
		if slope.length() < 0.0001:
			continue
		# Outward normal of this band in the (z, r) plane.
		var nz: float = -slope.y / slope.length()
		var nr: float = slope.x / slope.length()
		for j: int in sides:
			var a0: float = lerpf(a_from, a_to, float(j) / sides)
			var a1: float = lerpf(a_from, a_to, float(j + 1) / sides)
			var quad: Array = []
			for c: Array in [[a0, z0, r0], [a1, z0, r0], [a1, z1, r1], [a0, z1, r1]]:
				var a: float = float(c[0])
				var p := Vector3(sin(a) * float(c[2]) * sx, cos(a) * float(c[2]), float(c[1]))
				var n := Vector3(sin(a) * nr / sx, cos(a) * nr, nz).normalized()
				quad.append([p, n, Vector2(a / TAU * girth, float(c[1]))])
			_emit(st, quad, col)
	return st.commit()


## A ring round the Z axis: major radius `big`, tube half sizes (radial, axial). Windows are
## allowed on its outer shoulders. UV in metres.
static func ring_mesh(big: float, ra: float, rz: float, major: int = 64, minor: int = 16) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var around: float = TAU * big
	var tube: float = PI * (ra + rz)
	for i: int in major:
		for j: int in minor:
			var mid: float = TAU * (j + 0.5) / minor  # 0 = the outer rim, PI/2 = facing aft (+Z)
			# [space2] Two deck rows each side (16 sides: rows at 56 and 79 degrees); one row of
			# small square windows read as a line of dots.
			var win: bool = absf(sin(mid)) > 0.8 and cos(mid) > 0.0
			var band: bool = cos(mid) > 0.92
			var col: Color = (GRAPHITE if band else PEARL)
			col.a = 1.0 if win else 0.0
			var quad: Array = []
			for c: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var u: float = TAU * float(c[0]) / major
				var v: float = TAU * float(c[1]) / minor
				var rad: float = big + cos(v) * ra
				var p := Vector3(sin(u) * rad, cos(u) * rad, sin(v) * rz)
				var n := Vector3(sin(u) * cos(v) / ra, cos(u) * cos(v) / ra, sin(v) / rz).normalized()
				quad.append([p, n, Vector2(float(c[0]) / major * around, float(c[1]) / minor * tube)])
			_emit(st, quad, col)
	return st.commit()


## The dome's glass: a cap of a sphere standing on +Y. UV.x = round it (0..1), UV.y = rim to top.
static func dome_mesh(radius: float, squash: float, sides: int = 48, rings: int = 14) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in rings:
		for j: int in sides:
			var quad: Array = []
			for c: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
				var el: float = PI * 0.5 * float(c[0]) / rings
				var az: float = TAU * float(c[1]) / sides
				var d := Vector3(cos(el) * sin(az), sin(el), cos(el) * cos(az))
				quad.append([Vector3(d.x * radius, d.y * radius * squash, d.z * radius), Vector3(d.x, d.y / squash, d.z).normalized(), Vector2(float(c[1]) / sides, float(c[0]) / rings)])
			_emit(st, quad, Color.WHITE)
	return st.commit()


static func hull_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = HULL_SHADER
	return m


static func dome_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = DOME_SHADER
	return m


func _add(mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	(parent if parent else self).add_child(mi)
	return mi


## A bar from a to b (a rounded box: spokes, pylons, masts).
func _beam(a: Vector3, b: Vector3, w: float, h: float, mat: Material, parent: Node3D = null) -> MeshInstance3D:
	var dir: Vector3 = (b - a).normalized()
	var up: Vector3 = Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var x: Vector3 = up.cross(dir).normalized()
	var mi := MeshInstance3D.new()
	mi.mesh = ProcMesh.rounded_box(Vector3(w, h, a.distance_to(b)), minf(w, h) * 0.25, 2)
	mi.material_override = mat
	mi.transform = Transform3D(Basis(x, dir.cross(x), dir), (a + b) * 0.5)
	(parent if parent else self).add_child(mi)
	return mi


static func _paint(col: Color, rough: float = 0.45, metal: float = 0.3) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


# --- Build -------------------------------------------------------------------------------

func _ready() -> void:
	if in_pieces:
		set_process(false)
	else:
		build()


func build() -> void:
	_glow = Mats.lamp(LAMP, 0.8)
	_engine = Mats.lamp(Color(0.4, 0.82, 1.0), 6.0)
	_nav = Mats.lamp(Color(1.0, 0.88, 0.74), 3.0)  # [g9film] small warm strobes (they were orange)
	# [g9film] Seams are graphite lines in the paint; only the storm's alarm lights them, red.
	_seam = _paint(GRAPHITE, 0.45, 0.4)
	_seam.emission_enabled = true
	_seam.emission = ALARM
	_seam.emission_energy_multiplier = 0.0
	_build_hull()
	await _piece()
	_build_exchangers()
	await _piece()
	_build_dome()
	await _piece()
	_build_ring()
	await _piece()
	_build_engines()
	await _piece()
	_build_keel()
	_build_fittings()
	await _piece()
	_build_pods()
	_build_running_lights()
	set_process(true)


func _piece() -> void:
	if in_pieces:
		await get_tree().process_frame


## Rescue outriggers. Each station describes z, inner and outer x, height of
## the centre line and half thickness. The folded chines share the hull UVs.
func _foil(st: SurfaceTool, side: float, stations: Array, paint: Color, racing := false) -> void:
	var windows := 1.0 if stations == DECK else 0.0
	var prev: Array[Vector3] = []
	var widths := [0.0, 0.18, 0.8, 1.0, 0.8, 0.18]
	for row: Array in stations:
		var points: Array[Vector3] = []
		for uv: Vector2 in [Vector2(0, 0), Vector2(0.18, 1), Vector2(0.8, 0.8),
				Vector2(1, 0), Vector2(0.8, -0.65), Vector2(0.18, -0.75)]:
			points.append(Vector3(side * lerpf(row[1], row[2], uv.x), row[3] + uv.y * row[4], row[0]))
		if not prev.is_empty():
			for j: int in points.size():
				var k := (j + 1) % points.size()
				var normal := (points[j] - prev[j]).cross(prev[k] - prev[j]).normalized() * side
				if normal.is_zero_approx():
					normal = (points[j] - prev[j]).cross(points[k] - points[j]).normalized() * side
				var quad: Array = []
				for p: Vector3 in [prev[j], prev[k], points[k], points[j]]:
					var u: float = widths[j if quad.size() in [0, 3] else k]
					quad.append([p, normal, Vector2(p.x + p.y * 0.35, p.z), Vector2(u, float(racing))])
				_emit(st, quad, Color(paint.darkened(0.17 if j == 2 or j == 3 else 0.0), windows))
		prev = points


## The Cradle carries its habitats inside a lifting body. The outermost
## edge is also the path for the running lights in Homecoming.
const DECK := [
	[-29, -1.3, 1.3, 0, 0], [-26, -3, 3, 0, 1.0],
	[-14, -8, 8, -0.2, 3.7], [-6, -11, 11, -0.25, 5.1],
	[7, -16, 16, -0.25, 5.2], [15, -15, 15, 0, 4.2],
	[18, -10, 10, 0, 3.5], [20, -6, 6, 0, 2.4], [20, -6, 6, 0, 0],
]


func _build_hull() -> void:
	_hull_mat = hull_material()
	_hull_mat.set_shader_parameter("plate", Vector2(1.29, 2.38))
	_hull_mat.set_shader_parameter("metallic", 0.34)
	_hull_mat.set_shader_parameter("roughness", 0.29)
	_hull_mat.set_shader_parameter("window_cell", Vector2(0.43, 0.52))
	_hull_mat.set_shader_parameter("decks", Vector4(0.32, 0.115, -0.75, 0.12))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var alloy := Color(0.57, 0.61, 0.65)
	var ivory := Color(0.73, 0.75, 0.77)
	var rescue := Color(1.0, 0.63, 0.09)
	var dark := _paint(GRAPHITE, 0.28, 0.72)
	_foil(st, 1, DECK, GRAPHITE)
	_foil(st, 1, [[-28, -1, 1, 0.4, 0], [-14, -7.5, 7.5, 0.94, 3.2],
		[-6, -10.4, 10.4, 1.4, 3.9], [7, -14.5, 14.5, 1.3, 4.2],
		[15, -13, 13, 0.8, 3.7], [18, -8, 8, 0.4, 1.5], [18, -8, 8, 0.4, 0]], Color(0.98, 0.55, 0.085), true)
	# Recessed docking keel and main drive housing.
	_foil(st, 1, [[-19, -1, 1, -1, 0], [-13, -3, 3, -2.4, 3.3],
		[-8, -4, 4, -2, 4], [8, -4, 4, -2, 4], [17, -4, 4, 0, 3.8],
		[20, -3.6, 3.6, 0, 3.5], [20, -3.6, 3.6, 0, 0]], alloy)
	# A continuous smoked observation blister rising out of the prow.
	var glass := hull_material()
	glass.set_shader_parameter("bridge_glass", true)
	var bridge := lathe([[-22, 0, GRAPHITE], [-21, 0.88, GRAPHITE], [-19, 1.68, GRAPHITE], [-17, 2.21, GRAPHITE], [-15, 2.52, GRAPHITE],
		[-12, 2.85, GRAPHITE], [-10, 2.35, GRAPHITE], [-9, 0, GRAPHITE]], 28, 1.17)
	var visor := _add(bridge, glass, Vector3(0, 2.6, 0), Vector3(0.10, 0, 0))
	visor.name = "Visor"
	for rib: Vector2 in [Vector2(-15, 2.52), Vector2(-12, 2.85)]:
		_add(ProcMesh.torus(rib.y - 0.04, rib.y + 0.075, 40, 6), dark,
				Vector3(0, 0, rib.x), Vector3(PI * 0.5, 0, 0), Vector3(1.17, 1.7, 1), visor)
	for s: float in [-1.0, 1.0]:
		# The rescue stripe divides around the bridge, then runs to each drive.
		_foil(st, s, [[-27, 0.7, 1.6, 0.79, 0], [-20, 1.7, 4, 2.3, 0.55],
			[-10, 3.4, 6, 4.2, 0.85], [2, 6, 9, 4.2, 0.84], [9, 9, 12, 3, 0]], GRAPHITE)
		_foil(st, s, [[-12, 6, 7, 0, 0], [1, 7, 16, 0, 2.5],
			[5, 9, 22, 0, 2.15], [14, 9, 23, 0, 1.8], [16, 10, 21, 0, 0]], alloy)
		_foil(st, s, [[3, 17.6, 18, 0.54, 0], [6, 18.8, 21.7, 0.64, 1.36],
			[13, 19.6, 22.5, 0.62, 1.18], [15, 18, 21.6, 0.33, 0]], rescue)
		# Long, armoured nacelles with space between the trailing edges.
		_foil(st, s, [[-3, 11, 12, 0, 0], [3, 10, 17, 0, 3.8],
			[15, 10, 18, 0, 4.8], [20, 10.5, 17.5, 0, 3.85], [20, 11, 17, 0, 0]], GRAPHITE)
		_foil(st, s, [[-2, 11, 12, 0.6, 0], [4, 10, 16.5, 2.1, 2.5],
			[14, 10, 17.5, 2.7, 2.9], [18, 11, 17, 2.5, 2], [18, 11, 17, 2.5, 0]], ivory)
		# Repeated rescue hatches along the chine, each set into a dark
		# recess. Loft in the same batch as the deck, no extra draw calls.
		for i: int in 8:
			var z := -17.0 + i * 1.6
			var x := 6.45 + i * 0.61
			var y := 0.71 + i * 0.05
			_foil(st, s, [[z, x - 1.55, x, y, 0], [z + 0.24, x - 1.38, x + 0.21, y, 0.33],
				[z + 1.18, x - 1.12, x + 0.5, y, 0.32], [z + 1.4, x - 1, x + 0.53, y, 0]], alloy)
			_foil(st, s, [[z + 0.24, x - 1, x, y, 0], [z + 0.43, x - 0.86, x + 0.04, y, 0.4],
				[z + 0.84, x - 0.7, x + 0.18, y, 0.4], [z + 0.93, x - 0.7, x + 0.2, y, 0]], GRAPHITE)
		# Split, canted thermal sails. Each sail is a tapered slab in
		# its own local frame so its thickness stays constant at the root.
		for sign_y: float in [-1, 1]:
			var fin := SurfaceTool.new()
			fin.begin(Mesh.PRIMITIVE_TRIANGLES)
			var span := 13.0 if sign_y > 0 else 8.5
			_foil(fin, 1, [[1, 0, 1, 0, 0], [6, 0, span * 0.55, 0, 0.77],
				[11, 0, span, 0, 0.65], [15, 0, span, 0, 0.53],
				[18, span * 0.68, span, 0, 0.28], [18, span * 0.68, span, 0, 0]], rescue, true)
			_foil(fin, 1, [[5, 1, 2, 0, 0], [11, 4, 6, 0, 0.78],
				[16, span * 0.65, span * 0.86, 0, 0.64], [17, span * 0.7, span * 0.85, 0, 0]], GRAPHITE)
			var root := Vector3(15.6 * s, sign_y * 0.9, 0)
			_add(fin.commit(), _hull_mat, root, Vector3(0, 0, sign_y * (PI * 0.5 - s * 0.28)))
		# Armoured conduit with transverse cooling vanes.
		_beam(Vector3(s * 13, 4.55, 5), Vector3(s * 13, 5.38, 14), 2.35, 0.28, dark)
		for j: int in 9:
			var z := 5.6 + j * 0.97
			var y := 4.83 + j * 0.09
			_beam(Vector3(s * 12, y, z), Vector3(s * 14, y, z), 0.48, 0.22, _seam)
		_beam(Vector3(s * 2, 0, -27), Vector3(s * 8, -0.2, -14), 0.22, 0.53, dark)
		_beam(Vector3(s * 2.13, 0, -27), Vector3(s * 8.13, -0.2, -14), 0.09, 0.09, _glow)
	_add(st.commit(), _hull_mat, Vector3.ZERO).name = "Hull"


## Recessed exchanger banks behind the garden. Keep all the little service
## parts in one kit instead of instancing one mesh per bolt or louvre.
func _build_exchangers() -> void:
	var kit := YardArt.Kit.new()
	var hot := Color(1, 0.32, 0.025)
	var iron := Color(0.27, 0.31, 0.34)
	var rubber := Color(0.063, 0.072, 0.089)
	for s: float in [-1, 1]:
		var y := 4.95 - s * 0.22
		kit.push(Transform3D(Basis(Vector3.RIGHT, 0.047), Vector3(s * 4.6, y, 8)))
		kit.box(Vector3(5.6, 0.86, 12.8), Vector3.ZERO, iron, Vector3.ZERO, 0.36)
		kit.box(Vector3(4.9, 0.3, 11.9), Vector3(0, 0.4, 0), rubber, Vector3.ZERO, 0.14)
		for j: int in 3:
			var z := j * 3.86 - 3.86
			for i: int in 7:
				kit.box(Vector3(2.7, 0.15, 0.32), Vector3(0.37 * s, 0.66, z + 0.43 * (i - 3)), iron, Vector3(-23, 0, 0), 0.04)
			kit.box(Vector3(0.85, 0.4, 3.52), Vector3(-1.68 * s, 0.59, z), PLATE, Vector3.ZERO, 0.09)
			kit.box(Vector3(3.2, 0.25, 0.35), Vector3(s * 0.48, 0.55, z + 1.77), PEARL, Vector3.ZERO, 0.05)
			kit.glow_box(Vector3(0.11, 0.045, 2.88), Vector3(s * 2, 0.57, z), hot)
			for k: int in 2:
				kit.bolt(Vector3(-1.68 * s, 0.79, z + 1.38 * (2 * k - 1)), Vector3.UP, iron, 0.11)
		kit.pop()
		# Sidewall heat sinks between the two drive bells and the fins.
		for j: int in 2:
			var pos := Vector3(14 * s, 1.49 * (2 * j - 1), 21.18)
			for k: int in 18:
				var a := k * TAU / 18
				kit.box(Vector3(0.31, 0.17, 1.23), pos + Vector3(sin(a), cos(a), 0) * 1.62,
						iron if k % 3 else PLATE, Vector3(0, 0, -rad_to_deg(a)), 0.036)
	add_child(kit.mi(0.21, "Exchangers"))


func _build_dome() -> void:
	var holder := Node3D.new()
	holder.name = "Dome"
	holder.position = DOME_AT
	add_child(holder)
	var dark := _paint(GRAPHITE, 0.4, 0.5)
	# Collar: a low drum the glass stands on, with a tangerine lip.
	_add(ProcMesh.cyl(DOME_R + 0.25, DOME_R + 0.6, 0.9, 48), dark, Vector3(0, -0.35, 0), Vector3.ZERO, Vector3.ONE, holder)
	_add(ProcMesh.torus(DOME_R + 0.12, DOME_R + 0.3, 64, 6), _paint(PEARL, 0.45, 0.2), Vector3(0, 0.1, 0), Vector3.ZERO, Vector3(1, 0.8, 1), holder)
	_dome_mat = dome_material()
	# [g9film] fine ribs (the thick white ones read as a cage). [space2] Finer still, more of them
	# and graphite, like a real glazed frame: pale ribs still read as a bold cage in the close-up.
	_dome_mat.set_shader_parameter("rib_w", 0.011)
	_dome_mat.set_shader_parameter("ribs_round", 18.0)
	_dome_mat.set_shader_parameter("ribs_up", 4.0)
	_dome_mat.set_shader_parameter("rib", Color(0.3, 0.3, 0.3))
	var glass := _add(dome_mesh(DOME_R, DOME_SY), _dome_mat, Vector3(0, 0.1, 0), Vector3.ZERO, Vector3.ONE, holder)
	glass.name = "Glass"
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The garden.
	_vault = Mats.lamp(Color(0.4, 0.8, 0.45), 0.18)  # [g8film] was 0.5: the floor glowed green
	_vault.albedo_color = Color(0.15, 0.13, 0.09)
	_add(ProcMesh.cyl(DOME_R - 0.1, DOME_R - 0.1, 0.1, 40), _vault, Vector3(0, 0.12, 0), Vector3.ZERO, Vector3.ONE, holder)
	var bark := _paint(Color(0.3, 0.22, 0.15), 0.9, 0.0)
	# [g8film] What is seen through the glass is what the vault set shows from inside: two
	# crescent beds of low shrubs and ferns round a clear deck, a few saplings among them. (It was
	# thirty ball-on-a-stick trees, glowing.)
	var leaf := Mats.lamp(Color(0.3, 0.5, 0.22), 0.05)
	leaf.albedo_color = Color(0.16, 0.26, 0.1)  # [g9film] olive, in the dome's shade
	leaf.roughness = 0.85
	leaf.vertex_color_use_as_albedo = true  # [space2] each clump its own shade (see tones)
	var crowns: Array[Transform3D] = []
	var trunks: Array[Transform3D] = []
	var tones: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i: int in 130:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var a: float = rng.randf_range(-1.1, 1.1)
		var r: float = rng.randf_range(1.9, DOME_R - 0.55)
		var p := Vector3(side * cos(a) * r, 0.15, sin(a) * r)
		var sapling: bool = i % 11 == 0
		var h: float = rng.randf_range(0.5, 0.9) if sapling else rng.randf_range(0.02, 0.12)
		var cr: float = rng.randf_range(0.2, 0.3) if sapling else rng.randf_range(0.16, 0.34)
		if sapling:
			trunks.append(Transform3D(Basis().scaled(Vector3(1, h, 1)), p + Vector3(0, h * 0.5, 0)))
		var squash: float = rng.randf_range(0.9, 1.3) if sapling else rng.randf_range(0.35, 0.55)
		# [space2] A shrub is a clump of three smaller, uneven lobes in a few shades of olive (one
		# smooth flattened sphere each read as a ball in the close-up).
		var lobes: int = 2 if sapling else 3
		var tone: Color = Color(1, 1, 1).lerp(Color(1.25, 1.1, 0.75), rng.randf() * 0.6) * rng.randf_range(0.7, 1.15)
		for l: int in lobes:
			var la: float = rng.randf() * TAU
			var off := Vector3(cos(la), 0, sin(la)) * cr * rng.randf_range(0.3, 0.6)
			var lr: float = cr * rng.randf_range(0.6, 0.8)
			var lsq: float = squash * rng.randf_range(0.8, 1.25)
			off.y = lr * lsq * rng.randf_range(0.1, 0.5)
			crowns.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randf_range(-0.25, 0.25)).scaled(Vector3(lr * rng.randf_range(0.8, 1.3), lr * lsq, lr)), p + Vector3(0, h + lr * lsq * 0.55, 0) + off))
			tones.append(Color(tone.r * rng.randf_range(0.9, 1.1), tone.g * rng.randf_range(0.92, 1.08), tone.b, 1.0))
	_add(ProcMesh.cyl(1.7, 1.7, 0.03, 32), _paint(Color(0.3, 0.32, 0.35), 0.6, 0.3), Vector3(0, 0.19, 0), Vector3.ZERO, Vector3.ONE, holder)
	for spec: Array in [[ProcMesh.cyl(0.035, 0.05, 1.0, 5), bark, trunks], [ProcMesh.sphere(1.0, 8, 5), leaf, crowns]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var shaded: bool = spec[1] == leaf
		mm.use_colors = shaded
		mm.mesh = spec[0]
		var xs: Array[Transform3D] = spec[2]
		mm.instance_count = xs.size()
		for i: int in xs.size():
			mm.set_instance_transform(i, xs[i])
			if shaded:
				mm.set_instance_color(i, tones[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = spec[1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mmi)
	# The pedestal in the clearing and its little green lamp (where Lumi stands).
	_add(ProcMesh.cyl(0.3, 0.38, 0.7, 12), _paint(PEARL, 0.4, 0.1), Vector3(0, 0.5, 0), Vector3.ZERO, Vector3.ONE, holder)
	_add(ProcMesh.sphere(0.16, 8, 4), Mats.lamp(Color(1.0, 0.9, 0.72), 1.6), Vector3(0, 0.95, 0), Vector3.ZERO, Vector3(1.6, 0.5, 1.1), holder)
	_vault_light = OmniLight3D.new()
	_vault_light.light_color = VAULT_LAMP  # [g9film] warm grow light: green is the plants' own
	_vault_light.light_energy = 1.6
	_vault_light.omni_range = 9.0
	_vault_light.position = DOME_AT + Vector3(0, 1.8, 0)
	add_child(_vault_light)


## Rotating induction coils around the main drive.
func _build_ring() -> void:
	_ring = Node3D.new()
	_ring.name = "Ring"
	_ring.position.z = 20.25
	add_child(_ring)
	_ring_mat = hull_material()
	_add(ring_mesh(2.72, 0.58, 0.92), _ring_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, _ring)
	for k: int in 12:
		var d := Vector3(sin(k * TAU / 12), cos(k * TAU / 12), 0)
		_beam(d * 2.4 + Vector3.BACK * 0.88, d * 3.05 + Vector3.BACK * 0.88, 0.08, 0.11, _engine, _ring)


## A main bell flanked by two pairs of smaller drives.
func _build_engines() -> void:
	var dark := _paint(GRAPHITE, 0.35, 0.6)
	_plume = StandardMaterial3D.new()
	_plume.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_plume.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_plume.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_plume.cull_mode = BaseMaterial3D.CULL_DISABLED
	_plume.albedo_texture = EscapePod._soft_tex()
	_plume.albedo_color = Color(0.08, 0.55, 1.0, 0.1)
	_plume.disable_fog = true
	var nozzles: Array = [[Vector3(0, 0, 21.4), 1.9]]
	for sx: float in [-1, 1]:
		for sy: float in [-1, 1]:
			var at := Vector3(sx * 14.0, sy * 1.49, 20.0)
			_add(ProcMesh.cyl(1.58, 1.78, 2.8, 24), dark, at, Vector3(PI / 2, 0, 0))
			nozzles.append([at + Vector3.BACK * 1.4, 1.4])
	for nz: Array in nozzles:
		var p: Vector3 = nz[0]
		var r: float = float(nz[1])
		var bell := CylinderMesh.new()
		bell.top_radius = r * 0.62
		bell.bottom_radius = r
		bell.height = r * 1.1
		bell.radial_segments = 20
		bell.cap_top = false
		bell.cap_bottom = false
		var bm: StandardMaterial3D = dark.duplicate()
		bm.cull_mode = BaseMaterial3D.CULL_DISABLED
		_add(bell, bm, p + Vector3(0, 0, r * 0.5), Vector3(-PI * 0.5, 0, 0))
		var disc := _add(ProcMesh.cyl(r * 0.6, r * 0.6, 0.05, 20), _engine, p + Vector3(0, 0, 0.1), Vector3(PI * 0.5, 0, 0))
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var q := QuadMesh.new()
		q.size = Vector2(r * 4.4, r * 4.4)
		var m := _add(q, _plume, p + Vector3(0, 0, r * 1.15), Vector3(0, PI, 0))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Crossed, soft-edged ribbons share the throat glow's thrust
		# envelope. The short hot core is nested inside the longer jet.
		for a: float in [0.0, PI * 0.5]:
			for layer: int in 2:
				var length := r * (15.0 if layer == 0 else 7.0)
				var width := r * (2.2 if layer == 0 else 0.75)
				# Use the trailing half of the radial gradient only.
				var mesh := SurfaceTool.new()
				mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
				for v: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1)]:
					mesh.set_uv(Vector2(v.x, 0.5 + v.y * 0.5))
					mesh.add_vertex(Vector3((v.x - 0.5) * width, 0, length * v.y * 0.5))
				var trail := _add(mesh.commit(), _plume, p + Vector3.BACK * r, Vector3(0, 0, a))
				trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_engine_light = OmniLight3D.new()
	_engine_light.light_color = Color(0.19, 0.52, 1.0)
	_engine_light.light_energy = 2.0
	_engine_light.omni_range = 14.0
	_engine_light.position = Vector3(0, 0, 24.5)
	add_child(_engine_light)


## The keel: a graphite beam under the belly with a thin light line down each side.
func _build_keel() -> void:
	var dark := _paint(GRAPHITE, 0.4, 0.5)
	var z0: float = POD_Z0 - 2.0
	var z1: float = POD_Z0 + 5 * POD_DZ + 2.0
	_beam(Vector3(0, -5.0, z0), Vector3(0, -5.0, z1), 1.6, 1.3, dark)
	_beam(Vector3(0, -4.4, z0 - 1.2), Vector3(0, -5.0, z0 + 0.4), 1.4, 0.8, dark)
	_beam(Vector3(0, -5.0, z1 - 0.4), Vector3(0, -4.4, z1 + 1.2), 1.4, 0.8, dark)
	for s: float in [-1.0, 1.0]:
		var line := _beam(Vector3(s * 0.83, -5.35, z0 + 0.5), Vector3(s * 0.83, -5.35, z1 - 0.5), 0.05, 0.08, _glow)
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Communication hardware and docking collar.
func _build_fittings() -> void:
	var dark := _paint(GRAPHITE, 0.4, 0.5)
	var plate := _paint(PLATE, 0.45, 0.35)
	# Dish and mast on the back, behind the dome.
	var base: Vector3 = skin(3.2, 0.0)
	_beam(base + Vector3(0, -0.2, 0), base + Vector3(0, 2.2, 0), 0.22, 0.22, dark)
	var dish := CylinderMesh.new()
	dish.top_radius = 1.5
	dish.bottom_radius = 0.25
	dish.height = 0.5
	dish.radial_segments = 20
	var dm := _add(dish, plate, base + Vector3(0, 2.5, 0.2), Vector3(deg_to_rad(-38.0), 0, 0))
	dm.name = "Dish"
	_beam(base + Vector3(0, 2.6, 0.1), base + Vector3(0, 3.3, -0.5), 0.05, 0.05, dark)
	_beam(skin(11.0, 0.0), skin(11.0, 0.0) + Vector3(0, 3.6, 0), 0.1, 0.1, dark)
	var tip := _add(ProcMesh.sphere(0.11, 8, 4), _nav, skin(11.0, 0.0) + Vector3(0, 3.7, 0))
	tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The docking port under the forward belly: a collar with a lit ring.
	var port: Vector3 = Vector3(0, -radius_at(DOCK_Z), DOCK_Z)
	_add(ProcMesh.cyl(1.5, 1.8, 0.7, 20), dark, port + Vector3(0, -0.2, 0))
	var port_ring := _add(ProcMesh.torus(1.25, 1.4, 32, 6), _glow, port + Vector3(0, -0.58, 0), Vector3.ZERO, Vector3(1, 0.5, 1))
	port_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Six drop pods docked under the keel, hanging from clamps (the intro's pod is slot 2).
func _build_pods() -> void:
	var dark := _paint(GRAPHITE, 0.4, 0.5)
	# Each slot only hides its model on release. The moving pod is built independently.
	# Drop the repair kit's node links before copying the fixed meshes and paint.
	var rack := EscapePod.build()
	for key: StringName in rack.get_meta_list():
		rack.remove_meta(key)
	for n: String in ["Scorch", "Spill", "PodLight"]:
		var c := rack.get_node_or_null(n)
		if c:
			c.free()
	rack.position = Vector3(0, -EscapePod.HEIGHT * 0.5, 0)
	# Doors face the ship's side, turned a little so one pod's landing legs pass between its
	# neighbour's (square on, a foot of each pod stood inside the next one's).
	rack.rotation.y = PI * 0.5 + deg_to_rad(40.0)
	for k: int in 6:
		var holder := Node3D.new()
		holder.position = Vector3(0, POD_Y, POD_Z0 + k * POD_DZ)
		add_child(holder)
		holder.add_child(rack if k == 0 else rack.duplicate(0))
		_add(ProcMesh.cyl(0.3, 0.42, 0.5, 10), dark, Vector3(0, EscapePod.HEIGHT * 0.5 + 0.2, 0), Vector3.ZERO, Vector3.ONE, holder)
		_pods.append(holder)


## Thin running lights down the spine and along the flanks, a slow chase toward the tail.
func _build_running_lights() -> void:
	var xs: Array[Vector3] = []
	for i: int in range(1, DECK.size() - 2):
		var a: Array = DECK[i]
		var b: Array = DECK[i + 1]
		for j: int in 5:
			var t := j / 5.0
			for s: float in [-1.0, 1.0]:
				var p := Vector3(s * (lerpf(a[2], b[2], t) + 0.06), lerpf(a[3], b[3], t), lerpf(a[0], b[0], t))
				xs.append(p)
				_flank.append(p)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = ProcMesh.sphere(0.07, 6, 3)
	mm.instance_count = xs.size()
	for i: int in xs.size():
		mm.set_instance_transform(i, Transform3D(Basis(), xs[i]))
		mm.set_instance_color(i, Color(1, 1, 1))
		_light_z.append(xs[i].z)
	_lights = MultiMeshInstance3D.new()
	_lights.name = "RunningLights"
	_lights.multimesh = mm
	var m := Mats.lamp(Color(1.0, 0.86, 0.68), 1.4)  # [g9film] warm and quiet (they were cyan-white)
	m.vertex_color_use_as_albedo = true
	_lights.material_override = m
	_lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lights)


# --- API ---------------------------------------------------------------------------------

## Spots along the flanks (local) where the Homecoming's waking lights can sit.
func wake_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p: Vector3 in _flank:
		out.append(p + Vector3(0, 0.25, 0))
	return out


## The seed-vault dome's centre in world space.
func dome_world() -> Vector3:
	return global_transform * (DOME_AT + Vector3(0, 1.2, 0))


## Where the storm breaks the dome, in world space (on the glass).
func breach_world() -> Vector3:
	var d: Vector3 = breach_dir.normalized()
	return global_transform * (DOME_AT + Vector3(d.x * DOME_R, 0.1 + d.y * DOME_R * DOME_SY, d.z * DOME_R))


## Where a small ship docks: the port under the forward belly (the Homecoming's rocket), in
## world space.
func dock_world() -> Vector3:
	return global_transform * Vector3(0, -radius_at(DOCK_Z) - 1.2, DOCK_Z)


## The main engine's nozzle in world space.
func engine_world() -> Vector3:
	return global_transform * Vector3(0, 0, 22.6)


## Where the drop pods hang (k = 0..5) in world space.
func pod_world(k: int = 2) -> Vector3:
	return global_transform * Vector3(0, POD_Y, POD_Z0 + clampi(k, 0, 5) * POD_DZ)


## A docked pod's own transform (the intro swaps in its loose pod exactly there).
func pod_xform(k: int = 2) -> Transform3D:
	var h: Node3D = _pods[clampi(k, 0, _pods.size() - 1)]
	return (h.get_child(0) as Node3D).global_transform


## Hide a docked pod (it has been let go); release_pod(k, false) puts it back.
func release_pod(k: int, gone: bool = true) -> void:
	if k >= 0 and k < _pods.size():
		(_pods[k].get_child(0) as Node3D).visible = not gone


func _process(delta: float) -> void:
	_t += delta
	var pulse: float = 0.5 + 0.5 * sin(_t * 9.0)
	var a: float = clampf(alarm, 0.0, 1.0)
	var th: float = clampf(thrust, 0.0, 2.0)
	var pw: float = clampf(power, 0.0, 1.0)
	_ring.rotation.z += delta * ring_speed * 0.35
	_glow.emission = LAMP.lerp(ALARM, a * (0.55 + 0.45 * pulse))
	_glow.emission_energy_multiplier = (0.9 + a * pulse * 2.0) * lerpf(0.35, 1.0, pw)
	_seam.emission_energy_multiplier = a * (0.25 + 0.75 * pulse)
	_engine.emission_energy_multiplier = maxf(0.0, 6.0 * th + (sin(_t * 23.0) * 0.3 if th > 0.02 else 0.0))
	_plume.albedo_color.a = maxf(0.0, 0.72 * minf(th, 1.5) + (sin(_t * 31.0) * 0.02 if th > 0.02 else 0.0))
	_engine_light.light_energy = 2.0 * th
	var br: float = clampf(breach, 0.0, 1.0)
	_vault.emission_energy_multiplier = (0.18 + sin(_t * 1.3) * 0.04) * (1.0 - 0.6 * br)
	_vault_light.light_color = VAULT_LAMP.lerp(ALARM, a * pulse * 0.6)
	_vault_light.light_energy = 1.6 * (1.0 - 0.55 * br * (0.6 + 0.4 * pulse))
	_nav.emission_energy_multiplier = 6.0 if fmod(_t, 1.6) < 0.12 else 1.0
	for m: ShaderMaterial in [_hull_mat, _ring_mat]:
		m.set_shader_parameter("alarm", a)
		m.set_shader_parameter("power", pw)
	_dome_mat.set_shader_parameter("breach", br)
	_dome_mat.set_shader_parameter("hole_dir", breach_dir)
	# Running lights: a slow chase toward the tail (red in the storm), updated ten times a second.
	if _lights and fmod(_t, 0.1) < delta:
		var mm: MultiMesh = _lights.multimesh
		var head: float = fmod(_t * 9.0, 40.0) - 20.0
		for i: int in _light_z.size():
			var b: float = 0.35 + 0.65 * clampf(1.0 - absf(_light_z[i] - head) / 3.0, 0.0, 1.0)
			mm.set_instance_color(i, Color(b, b, b).lerp(Color(ALARM.r * b, ALARM.g * b, ALARM.b * b), a))

extends Node3D
## The inside of the Borehole's shaft, seen from its near wall: the half a camera in it looks at, everything
## that hangs there, and the lamp on its rope. shaft.gd makes it when Lumi first takes the winder's lever and
## shows it only while he holds it. It lies on a visual layer of its own and has its own camera, so nothing
## else is drawn meanwhile, and its light is a sum in the shaders (shaft_light.gdshaderinc): no real lights.
## Its own space: y up, 0 at the collar, the wall straight ahead at -z. `y` below is always metres down.

const DIR := "res://planet/planets/rime/jobs/"
const LAYER: int = 17
const R: float = 4.3
const LAMP_UP: float = 1.55  # the lamp hangs so far over the spot its light falls on
const LAMP_Z: float = 0.5
const EYE := Vector3(0.0, 1.15, 3.75)  # the camera, from that spot's depth
const FOV: float = 50.0
const LEVEL_M: float = 9.0
const LEVELS: int = 9

const BRASS := "paint:#a8792f"
const DARK := "paint:#23262a"
const STEEL := "paint:#596069"
const RUST := "paint:#6e3f2a"
const TIMBER := "wood:#77573a"
const TIMBER2 := "wood:#54402e"
const CHALK := "paint:#dfe3e0"
const ICE := "coral:#8fc0dc"

var cam: Camera3D
var step: Dictionary
var ready_: bool = false
var _mats: Array[ShaderMaterial] = []  # all that ask where the lamp is
var _mark_mats: Array[ShaderMaterial] = []
var _frost: ShaderMaterial
var _wall: ShaderMaterial
var _prop: ShaderMaterial
var _lamp: Node3D
var _can: Node3D
var _rope: MeshInstance3D
var _halo: MeshInstance3D
var _ice: Array[MeshInstance3D] = []
var _ice_mats: Array[ShaderMaterial] = []
var _motes: MeshInstance3D
var _dial: Node3D
var _hand: Node3D
var _dots: Array[MeshInstance3D] = []
var _cam_y: float = -INF
var _t: float = 0.0
var _swing: Vector2 = Vector2.ZERO
var _swing_v: Vector2 = Vector2.ZERO
var _v_was: Vector2 = Vector2.ZERO


## A piece in each frame, behind the dark of the way in.
func build(of: Dictionary) -> void:
	step = of
	_prop = _mat("shaft_prop")
	for piece: Callable in [_build_wall, _build_frames, _build_pipes, _build_marks, _build_finds, _build_ice, _build_lamp, _build_dial, _build_camera]:
		piece.call()
		await get_tree().process_frame
	for g: Node in find_children("*", "GeometryInstance3D", true, false):
		LiveLayers.put(g as GeometryInstance3D, 1 << (LAYER - 1))
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var inv: Transform3D = global_transform.affine_inverse()
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("shaft_from_world", Projection(inv))
	ready_ = true


func _mat(shader: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + shader + ".gdshader")
	_mats.append(m)
	return m


func _new_prop(gloss: float = 0.25) -> ShaderMaterial:
	var m: ShaderMaterial = _mat("shaft_prop")
	m.set_shader_parameter("gloss_k", gloss)
	return m


func _put(b: KitMesh.Builder, m: Material, under: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit()
	for k: int in mi.mesh.get_surface_count():
		mi.set_surface_override_material(k, m)
	under.add_child(mi)
	return mi


## On the wall, `down` metres deep and `deg` to the side, `off` metres before it; z looks at the middle.
static func on_wall(down: float, deg: float, off: float = 0.0) -> Transform3D:
	var a: float = deg_to_rad(deg)
	return Transform3D(Basis(Vector3.UP, -a), Vector3(sin(a) * (R - off), -down, -cos(a) * (R - off)))


static func _box(b: KitMesh.Builder, t: Transform3D, at: Vector3, size: Vector3, key: String, rot: Vector3 = Vector3.ZERO, bevel: float = -1.0) -> void:
	TideProps.box(b, t.origin, t.basis, at, size, key, rot, bevel)


static func _rod(b: KitMesh.Builder, t: Transform3D, from: Vector3, to: Vector3, r: float, key: String, sides: int = 8) -> void:
	TideProps.pipe(b, t.origin, t.basis, from, to, r, key, sides)


## A line drawn by hand on a flat thing: chalk, crayon.
static func _draw(b: KitMesh.Builder, t: Transform3D, pts: Array, w: float, key: String, z: float) -> void:
	for i: int in pts.size() - 1:
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[i + 1]
		var d: Vector2 = q - p
		var mid: Vector2 = (p + q) * 0.5
		b.add(key, KitMesh.quad(Vector2(d.length() + w * 0.8, w)), t * Transform3D(Basis(Vector3(0, 0, 1), d.angle()), Vector3(mid.x, mid.y, z + 0.0004 * (i % 3))), 0.5, 0.0)


# --- The wall and what runs down it ----------------------------------------------------------------

func _build_wall() -> void:
	_wall = _mat("shaft_wall")
	for t: Array in [["rock_tex", "quarry_wall", "diff"], ["rock_nrm", "quarry_wall", "nor_gl"], ["snow_tex", "snow_02", "diff"], ["snow_nrm", "snow_02", "nor_gl"]]:
		_wall.set_shader_parameter(t[0], AssetLib.tex(t[1], t[2]))
	_wall.set_shader_parameter("line_y", float(step["bottom"]) + 1.05)
	var rough := FastNoiseLite.new()
	rough.seed = 5
	rough.frequency = 0.22
	const COLS: int = 44
	const DOWN: float = 0.7
	var bottom: float = float(step["bottom"])
	var rows: int = int((bottom + 22.0) / DOWN)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j: int in rows + 1:
		var down: float = -3.0 + j * DOWN
		for i: int in COLS + 1:
			var deg: float = lerpf(-118.0, 118.0, float(i) / COLS)
			var a: float = deg_to_rad(deg)
			var calm: float = 1.0  # flat behind what hangs on the wall
			for m: Dictionary in step["marks"]:
				calm = minf(calm, smoothstep(0.9, 2.4, Vector2(down - float(m["at"]), (deg - float(m["angle"])) * 0.075).length()))
			var r: float = R + (absf(rough.get_noise_3d(sin(a) * R, down, cos(a) * R)) * 0.75 - 0.05) * calm
			# Under the line the empty place opens, and closes again far below.
			var hole: float = down - bottom - 1.6
			if hole > 0.0:
				r += sqrt(maxf(1.0 - pow(hole / 9.0 - 1.0, 2.0), 0.0)) * 5.5 if hole < 18.0 else -(hole - 18.0) * 2.5
			st.add_vertex(Vector3(sin(a) * r, -down, -cos(a) * r))
	for j: int in rows:
		for i: int in COLS:
			var q: int = j * (COLS + 1) + i
			for k: int in [q, q + 1, q + COLS + 2, q, q + COLS + 2, q + COLS + 1]:
				st.add_index(k)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _wall
	add_child(mi)


## Every nine metres a frame of old timbers with its number, icicles under it while there is ice.
func _build_frames() -> void:
	var b := KitMesh.Builder.new(51)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for n: int in range(1, LEVELS + 1):
		var down: float = n * LEVEL_M
		for k: int in range(-2, 3):
			var t: Transform3D = on_wall(down, k * 46.0, 0.42)
			var tilt := Vector3(0, 0, rng.randf_range(-1.6, 1.6))
			_box(b, t, Vector3(0, 0, 0), Vector3(3.46, 0.36, 0.34), TIMBER if (n + k) % 2 == 0 else TIMBER2, tilt, 0.03)
			_box(b, t, Vector3(0, -0.36, -0.08), Vector3(3.0, 0.24, 0.2), TIMBER2, tilt, 0.02)
			var post: Transform3D = on_wall(down, k * 46.0 + 23.0, 0.3)
			_box(b, post, Vector3(0, -0.1, 0.02), Vector3(0.42, 1.15, 0.5), TIMBER2, Vector3(0, 0, rng.randf_range(-2.0, 2.0)), 0.03)
			for s: float in [-0.1, 0.1]:
				_rod(b, post, Vector3(s, 0.12, 0.26), Vector3(s, 0.12, 0.3), 0.055, DARK, 6)
		if down < float(step["ice"]["at"]) + 4.0:
			for k: int in 26:
				var t: Transform3D = on_wall(down + 0.42, rng.randf_range(-92.0, 92.0), rng.randf_range(0.28, 0.52))
				var ln: float = rng.randf_range(0.18, 0.95) * (1.25 if k % 5 == 0 else 0.7)
				var w: float = 0.035 + ln * 0.05
				b.add(ICE, KitMesh.lathe(PackedVector3Array([Vector3(0, -ln, 1), Vector3(w * 0.45, -ln * 0.5, 1), Vector3(w, 0, 1), Vector3(0, 0.02, 1)]), 6), t)
		var plate: Transform3D = on_wall(down, 0.0, 0.62)
		_box(b, plate, Vector3(0, 0.05, 0), Vector3(0.78, 0.66, 0.05), "paint:#d9d3c2", Vector3(0, 0, rng.randf_range(-3.0, 3.0)), 0.02)
		for s: float in [-0.3, 0.3]:
			_rod(b, plate, Vector3(s, 0.28, 0.0), Vector3(s, 0.28, 0.04), 0.03, DARK, 6)
		_number(b, n, 0.44, plate * Transform3D(Basis(), Vector3(0, 0.05, 0.03)), "paint:#8f2f1d")
	_put(b, _prop)


## A number as somebody painted it with a broad brush; middle at t, `high` metres.
const STROKES: Array = [
	[[[-0.16, 0.30], [0.04, 0.5], [0.04, -0.5]]],
	[[[-0.27, 0.27], [-0.18, 0.44], [0.0, 0.5], [0.2, 0.43], [0.27, 0.24], [0.2, 0.05], [-0.27, -0.48], [0.3, -0.48]]],
	[[[-0.26, 0.42], [-0.02, 0.5], [0.2, 0.42], [0.25, 0.24], [0.16, 0.07], [-0.06, 0.02], [0.18, -0.05], [0.28, -0.24], [0.2, -0.43], [-0.02, -0.5], [-0.28, -0.42]]],
	[[[0.14, -0.5], [0.14, 0.5], [-0.3, -0.18], [0.32, -0.18]]],
	[[[0.25, 0.48], [-0.2, 0.48], [-0.24, 0.06], [0.02, 0.12], [0.22, 0.02], [0.28, -0.2], [0.18, -0.42], [-0.04, -0.5], [-0.28, -0.4]]],
	[[[0.2, 0.47], [-0.08, 0.36], [-0.25, 0.08], [-0.28, -0.2], [-0.18, -0.43], [0.02, -0.5], [0.22, -0.4], [0.28, -0.2], [0.18, 0.0], [-0.02, 0.05], [-0.24, -0.08]]],
	[[[-0.28, 0.48], [0.28, 0.48], [-0.06, -0.5]]],
	[[[0.0, 0.03], [-0.2, 0.13], [-0.23, 0.32], [-0.1, 0.48], [0.1, 0.48], [0.23, 0.32], [0.2, 0.13], [0.0, 0.03], [-0.23, -0.1], [-0.28, -0.3], [-0.14, -0.48], [0.14, -0.48], [0.28, -0.3], [0.23, -0.1], [0.0, 0.03]]],
	[[[-0.2, -0.47], [0.08, -0.36], [0.25, -0.08], [0.28, 0.2], [0.18, 0.43], [-0.02, 0.5], [-0.22, 0.4], [-0.28, 0.2], [-0.18, 0.0], [0.02, -0.05], [0.24, 0.08]]],
]


static func _number(b: KitMesh.Builder, n: int, high: float, t: Transform3D, key: String) -> void:
	for line: Array in STROKES[n - 1]:
		_draw(b, t, line.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]) * high), high * 0.17, key, 0.0)


## Two heat pipes in their old jackets on the left, a ladder and cables on the right.
func _build_pipes() -> void:
	var b := KitMesh.Builder.new(52)
	var end: float = float(step["bottom"]) + 1.2
	for p: Array in [[-67.0, 0.3, 0.46, "paint:#8a4a33"], [-78.0, 0.2, 0.36, "paint:#9aa0a0"]]:
		var t: Transform3D = on_wall(0.0, float(p[0]), float(p[2]))
		var y: float = -4.0
		while y < end:
			var ln: float = minf(3.0, end - y)
			_rod(b, t, Vector3(0, -y, 0), Vector3(0, -y - ln + 0.1, 0), float(p[1]), str(p[3]), 14)
			_rod(b, t, Vector3(0, -y + 0.06, 0), Vector3(0, -y - 0.12, 0), float(p[1]) * 1.28, STEEL, 14)
			y += 3.0
		for k: int in int(end / 6.0):
			_box(b, t, Vector3(0, -2.4 - k * 6.0, -0.2), Vector3(float(p[1]) * 2.6, 0.12, 0.5), DARK, Vector3.ZERO, 0.02)
	var side: Transform3D = on_wall(0.0, 73.0, 0.42)
	for s: float in [-0.26, 0.26]:
		_rod(b, side, Vector3(s, 4.0, 0), Vector3(s, -end, 0), 0.05, RUST, 6)
	for k: int in int(end / 0.42):
		if k % 37 not in [21, 22]:  # two rungs went long ago
			_rod(b, side, Vector3(-0.26, -k * 0.42, 0), Vector3(0.26, -k * 0.42, 0), 0.028, RUST, 5)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for c: int in 3:
		var pts: PackedVector3Array = []
		var deg: float = 87.0 + c * 2.2
		var y: float = -4.0
		while y < end:
			pts.append(on_wall(y, deg + rng.randf_range(-0.7, 0.7), 0.2 + 0.1 * float(c % 2)).origin)
			y += 4.5
		b.tube(["paint:#2b2d30", "paint:#5a2a22", "paint:#2b2d30"][c], pts, 0.045, 5)
	_put(b, _prop)


# --- The five marks --------------------------------------------------------------------------------

func _build_marks() -> void:
	for k: int in (step["marks"] as Array).size():
		var m: Dictionary = step["marks"][k]
		var b := KitMesh.Builder.new(60 + k)
		var t: Transform3D = on_wall(float(m["at"]), float(m["angle"]), 0.24).scaled_local(Vector3.ONE * 1.14)
		[_plate, _slate, _thermometer, _drawing, _line][k].call(b, t)
		var mat: ShaderMaterial = _new_prop([0.8, 0.1, 0.35, 0.02, 0.05][k])
		_mark_mats.append(mat)
		_put(b, mat)


func _plate(b: KitMesh.Builder, t: Transform3D) -> void:
	_box(b, t, Vector3(0, 0, 0), Vector3(1.9, 1.3, 0.1), TIMBER2, Vector3(0, 0, -1.0), 0.03)
	_box(b, t, Vector3(0, 0, 0.07), Vector3(1.66, 1.06, 0.05), BRASS, Vector3(0, 0, -1.0), 0.02)
	for x: float in [-0.74, 0.74]:
		for y: float in [-0.44, 0.44]:
			_rod(b, t, Vector3(x, y, 0.08), Vector3(x, y, 0.125), 0.05, "paint:#d8ab58", 8)
	const CUT := "paint:#3a2710"
	# A small drill over a round heart of a moon, then the lines of writing.
	var ring: Array = []
	for k: int in 25:
		ring.append(Vector2(cos(TAU * k / 24.0), sin(TAU * k / 24.0)) * 0.17 + Vector2(-0.46, 0.06))
	_draw(b, t, ring, 0.022, CUT, 0.098)
	_draw(b, t, [Vector2(-0.46, 0.40), Vector2(-0.46, 0.08)], 0.03, CUT, 0.098)
	_draw(b, t, [Vector2(-0.53, 0.34), Vector2(-0.39, 0.30), Vector2(-0.53, 0.26), Vector2(-0.39, 0.22), Vector2(-0.46, 0.1)], 0.018, CUT, 0.099)
	_scrawl(b, t, Rect2(-0.18, 0.22, 0.82, 0.13), 1, 0.036, CUT, 0.098, 3)
	_scrawl(b, t, Rect2(-0.18, -0.26, 0.82, 0.36), 4, 0.017, CUT, 0.098, 4)


## Lines that read as writing from a step away: short strokes with gaps between the words.
static func _scrawl(b: KitMesh.Builder, t: Transform3D, r: Rect2, lines: int, w: float, key: String, z: float, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for l: int in lines:
		var y: float = r.end.y - (l + 0.5) * r.size.y / lines
		var x: float = r.position.x
		var stop: float = r.end.x if l < lines - 1 or lines == 1 else r.position.x + r.size.x * 0.6
		while x < stop - 0.05:
			var ln: float = minf(rng.randf_range(0.06, 0.19), stop - x)
			var pts: Array = []
			var n: int = maxi(int(ln / (w * 1.1)), 2)
			for k: int in n + 1:
				pts.append(Vector2(x + ln * k / n, y + (w * (0.85 if k % 2 == 0 else -0.85)) * rng.randf_range(0.5, 1.2)))
			_draw(b, t, pts, w * 0.5, key, z)
			x += ln + w * 2.6


func _slate(b: KitMesh.Builder, t: Transform3D) -> void:
	_box(b, t, Vector3(0, 0, 0), Vector3(2.0, 1.4, 0.07), "paint:#2b3236", Vector3(0, 0, 1.6), 0.01)
	for s: float in [-1.0, 1.0]:
		_box(b, t, Vector3(0, s * 0.7, 0.02), Vector3(2.14, 0.11, 0.12), TIMBER, Vector3(0, 0, 1.6), 0.02)
		_box(b, t, Vector3(s * 1.0, 0, 0.02), Vector3(0.11, 1.4, 0.12), TIMBER, Vector3(0, 0, 1.6), 0.02)
	_rod(b, t, Vector3(-0.9, 0.72, 0.04), Vector3(0, 1.15, -0.04), 0.012, DARK, 4)
	_rod(b, t, Vector3(0.9, 0.76, 0.04), Vector3(0, 1.15, -0.04), 0.012, DARK, 4)
	# A tanker with its flame, and a line for every ship, five to a bundle.
	const Z: float = 0.042
	_draw(b, t, [Vector2(-0.78, 0.28), Vector2(-0.42, 0.29), Vector2(-0.24, 0.4), Vector2(-0.42, 0.5), Vector2(-0.78, 0.5), Vector2(-0.78, 0.28)], 0.022, CHALK, Z)
	_draw(b, t, [Vector2(-0.6, 0.29), Vector2(-0.6, 0.5)], 0.016, CHALK, Z)
	_draw(b, t, [Vector2(-0.80, 0.34), Vector2(-0.92, 0.39), Vector2(-0.80, 0.44)], 0.018, "paint:#d99a5a", Z)
	_scrawl(b, t, Rect2(-0.08, 0.3, 0.88, 0.2), 1, 0.04, CHALK, Z, 12)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for k: int in 47:
		var bundle: int = floori(k / 5.0)
		var at := Vector2(-0.82 + (bundle % 5) * 0.35, 0.02 - floori(bundle / 5.0) * 0.36)
		var j: int = k % 5
		var lean := Vector2(rng.randf_range(-0.012, 0.012), rng.randf_range(-0.015, 0.015))
		if j < 4:
			_draw(b, t, [at + Vector2(j * 0.055, 0.12) + lean, at + Vector2(j * 0.055, -0.12) - lean], 0.017, CHALK, Z)
		else:
			_draw(b, t, [at + Vector2(-0.04, -0.09) + lean, at + Vector2(0.21, 0.09) - lean], 0.017, CHALK, Z + 0.002)
	# The slate was full; they went on beside it, on the wall itself.
	for k: int in 14:
		_draw(b, t, [Vector2(1.16 + (k % 7) * 0.06, 0.2 - floori(k / 7.0) * 0.34) , Vector2(1.17 + (k % 7) * 0.06, -0.04 - floori(k / 7.0) * 0.34)], 0.016, CHALK, 0.11 + 0.022 * (k % 7))


func _thermometer(b: KitMesh.Builder, t: Transform3D) -> void:
	_box(b, t, Vector3(0, 0, 0), Vector3(0.72, 1.9, 0.07), "paint:#dcdccf", Vector3.ZERO, 0.03)
	_rod(b, t, Vector3(-0.12, -0.62, 0.07), Vector3(-0.12, 0.8, 0.07), 0.055, "paint:#aebcc2", 8)
	_rod(b, t, Vector3(-0.12, -0.62, 0.09), Vector3(-0.12, -0.44, 0.09), 0.036, "paint:#b3261a", 8)
	_rod(b, t, Vector3(-0.12, -0.72, 0.02), Vector3(-0.12, -0.72, 0.13), 0.11, "paint:#b3261a", 12)
	for k: int in 15:
		var y: float = -0.5 + k * 0.088
		_draw(b, t, [Vector2(-0.02, y), Vector2(0.14 if k % 5 == 0 else 0.07, y)], 0.016, DARK, 0.038)
	# Pencil marks, one for each time somebody looked: lower and lower.
	for k: int in 5:
		var y: float = [0.62, 0.42, 0.12, -0.22, -0.42][k]
		_draw(b, t, [Vector2(0.17, y), Vector2(0.2, y + 0.02), Vector2(0.3, y)], 0.014, "paint:#7d2a1d", 0.039)
	_box(b, t, Vector3(0.5, -0.3, 0.02), Vector3(0.05, 0.3, 0.05), "paint:#c7932c", Vector3(0, 0, 8), 0.01)
	_rod(b, t, Vector3(0.36, 0.5, 0.02), Vector3(0.48, -0.16, 0.02), 0.008, DARK, 4)
	# The frost that hides it until the lamp has warmed it.
	var ice := KitMesh.Builder.new(71)
	var rng := RandomNumberGenerator.new()
	rng.seed = 16
	for k: int in 30:
		var at := Vector3(rng.randf_range(-0.34, 0.34), 0.92 - k * 0.063, rng.randf_range(0.03, 0.06))
		var lie := Basis(Vector3(0, 0, 1), rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5)
		ice.add("coral:#b4cfdd", KitMesh.pebble(k % 3), t * Transform3D(lie * Basis.from_scale(Vector3(rng.randf_range(0.20, 0.30), rng.randf_range(0.12, 0.17), rng.randf_range(0.18, 0.26))), at))
	_frost = _new_prop(0.4)
	_put(ice, _frost)


func _drawing(b: KitMesh.Builder, t: Transform3D) -> void:
	_box(b, t, Vector3(0, 0, -0.02), Vector3(1.75, 1.35, 0.07), TIMBER, Vector3(0, 0, 1.0), 0.02)
	_box(b, t, Vector3(0.1, -0.13, 0.025), Vector3(1.02, 1.12, 0.008), "paint:#c9c3b0", Vector3(0, 0, -7.0), 0.001)  # the note
	_scrawl(b, t, Rect2(-0.32, -0.66, 0.7, 0.1), 2, 0.012, DARK, 0.031, 8)
	_box(b, t, Vector3(0, 0.05, 0.036), Vector3(1.42, 1.0, 0.008), "paint:#e9e4d2", Vector3(0, 0, 2.0), 0.001)
	const Z: float = 0.043
	const BLUE := "paint:#3f7fb8"
	var lake: Array = []
	for k: int in 29:
		var a: float = TAU * k / 28.0
		lake.append(Vector2(cos(a) * 0.5 + 0.08, sin(a) * 0.17 - 0.2) + Vector2(sin(k * 2.1), cos(k * 1.7)) * 0.008)
	_draw(b, t, lake, 0.026, BLUE, Z)
	for k: int in 9:  # filled in with a crayon, to and fro
		var x: float = -0.3 + k * 0.095
		var h: float = 0.14 * sqrt(maxf(1.0 - pow((x - 0.08) / 0.5, 2.0), 0.0))
		_draw(b, t, [Vector2(x, -0.2 - h), Vector2(x + 0.05, -0.2 + h)], 0.02, "paint:#74aed8", Z)
	for f: Vector2 in [Vector2(-0.12, -0.24), Vector2(0.26, -0.17)]:  # two fish
		_draw(b, t, [f + Vector2(-0.07, 0), f + Vector2(0, 0.035), f + Vector2(0.07, 0), f + Vector2(0.11, 0.035), f + Vector2(0.11, -0.035), f + Vector2(0.07, 0), f + Vector2(0, -0.035), f + Vector2(-0.07, 0)], 0.016, "paint:#d8662a", Z + 0.004)
	const RED := "paint:#b8382c"
	_draw(b, t, [Vector2(-0.6, 0.02), Vector2(-0.6, 0.22), Vector2(-0.46, 0.36), Vector2(-0.32, 0.22), Vector2(-0.32, 0.02), Vector2(-0.6, 0.02)], 0.022, RED, Z)
	_draw(b, t, [Vector2(-0.5, 0.02), Vector2(-0.5, 0.14), Vector2(-0.42, 0.14), Vector2(-0.42, 0.02)], 0.018, RED, Z)
	for who: Array in [[Vector2(0.0, 0.04), 0.2, "paint:#3c6b3a"], [Vector2(0.16, 0.04), 0.13, "paint:#7a3d86"]]:
		var o: Vector2 = who[0]
		var h: float = who[1]
		_draw(b, t, [o + Vector2(-0.04, 0), o + Vector2(0, h * 0.45), o + Vector2(0.04, 0)], 0.016, who[2], Z)
		_draw(b, t, [o + Vector2(0, h * 0.45), o + Vector2(0, h)], 0.018, who[2], Z)
		_draw(b, t, [o + Vector2(-0.06, h * 0.75), o + Vector2(0.07, h * 0.8)], 0.016, who[2], Z)
		var head: Array = []
		for k: int in 9:
			head.append(o + Vector2(0, h + 0.04) + Vector2(cos(TAU * k / 8.0), sin(TAU * k / 8.0)) * 0.04)
		_draw(b, t, head, 0.016, who[2], Z)
	var sun: Array = []
	for k: int in 13:
		sun.append(Vector2(0.48, 0.36) + Vector2(cos(TAU * k / 12.0), sin(TAU * k / 12.0)) * 0.075)
	_draw(b, t, sun, 0.024, "paint:#e0a52a", Z)
	for k: int in 8:
		var d := Vector2.from_angle(TAU * k / 8.0 + 0.2)
		_draw(b, t, [Vector2(0.48, 0.36) + d * 0.1, Vector2(0.48, 0.36) + d * 0.15], 0.018, "paint:#e0a52a", Z)
	for p: Vector2 in [Vector2(-0.62, 0.5), Vector2(0.62, 0.54)]:
		_rod(b, t, Vector3(p.x, p.y - 0.03, 0.03), Vector3(p.x, p.y - 0.03, 0.07), 0.035, RED, 8)


## The line itself is on the wall (shaft_wall.gdshader); here somebody drew what used to be under it.
func _line(b: KitMesh.Builder, t: Transform3D) -> void:
	_box(b, t, Vector3(0, 0.0, 0.0), Vector3(1.5, 0.95, 0.06), TIMBER2, Vector3(0, 0, -2.0), 0.02)
	const ORANGE := "paint:#d2571c"
	const Z: float = 0.036
	var heart: Array = []
	for k: int in 33:
		var a: float = TAU * k / 32.0
		heart.append(Vector2(16.0 * pow(sin(a), 3.0), 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a)) * 0.0165 + Vector2(-0.38, 0.06))
	_draw(b, t, heart, 0.045, ORANGE, Z)
	_draw(b, t, [Vector2(-0.38, -0.27), Vector2(-0.38, -0.44)], 0.04, ORANGE, Z)
	_draw(b, t, [Vector2(-0.46, -0.36), Vector2(-0.38, -0.45), Vector2(-0.30, -0.36)], 0.04, ORANGE, Z)
	_scrawl(b, t, Rect2(0.02, -0.28, 0.62, 0.56), 4, 0.026, ORANGE, Z, 31)
	_rod(b, t, Vector3(0.0, 0.42, 0.0), Vector3(0.0, 0.42, 0.06), 0.03, DARK, 6)


# --- Small things on the way -----------------------------------------------------------------------

func _build_finds() -> void:
	var b := KitMesh.Builder.new(80)
	var f: Array = step["finds"]
	# A kettle, wired to the hot pipe beside it.
	var t: Transform3D = on_wall(float(f[0]["at"]), float(f[0]["angle"]), 0.5)
	_box(b, t, Vector3(0, -0.34, -0.12), Vector3(1.0, 0.08, 0.7), TIMBER, Vector3.ZERO, 0.02)
	_box(b, t, Vector3(0, -0.52, -0.3), Vector3(0.1, 0.34, 0.3), TIMBER2, Vector3.ZERO, 0.02)
	var k_at := t * Transform3D(Basis(), Vector3(-0.12, -0.3, 0.02))
	b.add("paint:#2f6f73", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 1), Vector3(0.24, 0, 1), Vector3(0.27, 0.1, 1), Vector3(0.2, 0.3, 1), Vector3(0.1, 0.36, 1), Vector3(0, 0.37, 1)]), 16), k_at)
	_rod(b, k_at, Vector3(0, 0.37, 0), Vector3(0, 0.43, 0), 0.035, DARK, 8)
	_rod(b, k_at, Vector3(0.2, 0.14, 0), Vector3(0.38, 0.31, 0), 0.04, "paint:#2f6f73", 8)
	b.tube(DARK, PackedVector3Array([k_at * Vector3(-0.2, 0.26, 0), k_at * Vector3(-0.17, 0.5, 0), k_at * Vector3(0.1, 0.54, 0), k_at * Vector3(0.19, 0.3, 0)]), 0.02, 6)
	for y: float in [0.08, 0.16, 0.24]:
		b.tube("paint:#b0703a", PackedVector3Array([k_at * Vector3(-0.24, y, 0.06), k_at * Vector3(-0.7, y + 0.05, 0.16), k_at * Vector3(-1.25, y - 0.02, 0.1)]), 0.014, 5)
	var mug := t * Transform3D(Basis(), Vector3(0.33, -0.3, 0.05))
	b.add("paint:#d8d2c2", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 1), Vector3(0.08, 0, 1), Vector3(0.085, 0.17, 1), Vector3(0.07, 0.17, 1), Vector3(0.065, 0.03, 1), Vector3(0, 0.03, 1)]), 12), mug)
	# Two lunch tins on a ledge.
	t = on_wall(float(f[1]["at"]), float(f[1]["angle"]), 0.45)
	_box(b, t, Vector3(0, -0.3, -0.1), Vector3(1.5, 0.1, 0.66), TIMBER2, Vector3(0, 0, -1.5), 0.02)
	for s: float in [-0.5, 0.5]:
		_box(b, t, Vector3(s, -0.5, -0.24), Vector3(0.1, 0.36, 0.34), TIMBER, Vector3.ZERO, 0.02)
	_box(b, t, Vector3(-0.34, -0.12, 0), Vector3(0.52, 0.26, 0.34), "paint:#9c3a2b", Vector3(0, 12, 0), 0.05)
	_box(b, t, Vector3(-0.34, 0.03, 0), Vector3(0.54, 0.05, 0.36), "paint:#c9b483", Vector3(0, 12, 0), 0.02)
	_rod(b, t, Vector3(-0.44, 0.07, 0.02), Vector3(-0.24, 0.07, -0.02), 0.025, DARK, 6)
	_box(b, t, Vector3(0.36, -0.15, 0.02), Vector3(0.5, 0.2, 0.34), "paint:#4b6a86", Vector3(0, -9, 0), 0.05)
	_box(b, t, Vector3(0.36, 0.08, -0.2), Vector3(0.5, 0.34, 0.05), "paint:#4b6a86", Vector3(-14, -9, 0), 0.02)
	_rod(b, t, Vector3(0.3, -0.04, 0.05), Vector3(0.52, 0.12, 0.1), 0.014, "paint:#b9bec2", 6)
	_box(b, t, Vector3(0.53, 0.13, 0.1), Vector3(0.1, 0.02, 0.06), "paint:#b9bec2", Vector3(0, -20, 36), 0.01)
	# Five pegs, five helmets.
	t = on_wall(float(f[2]["at"]), float(f[2]["angle"]), 0.4)
	_box(b, t, Vector3(0, 0.16, 0), Vector3(2.7, 0.16, 0.08), TIMBER, Vector3(0, 0, 0.8), 0.02)
	for k: int in 5:
		var x: float = -1.08 + k * 0.54
		_rod(b, t, Vector3(x, 0.16, 0), Vector3(x, 0.2, 0.22), 0.025, STEEL, 6)
		var hat := t * Transform3D(Basis.from_euler(Vector3(deg_to_rad(20.0 + k * 3.0), deg_to_rad([4, -9, 6, 14, -5][k]), 0)), Vector3(x, -0.06, 0.17)).scaled_local(Vector3.ONE * 1.12)
		var col: String = "paint:" + ["#c9962f", "#c9962f", "#b9b4a4", "#c9962f", "#a34a2c"][k]
		b.add(col, KitMesh.lathe(PackedVector3Array([Vector3(0.24, 0, 1), Vector3(0.19, 0.03, 1), Vector3(0.185, 0.1, 1), Vector3(0.14, 0.18, 1), Vector3(0.06, 0.215, 1), Vector3(0, 0.22, 1)]), 14), hat)
		_box(b, hat, Vector3(0, 0.12, -0.17), Vector3(0.1, 0.09, 0.07), DARK, Vector3.ZERO, 0.02)
	_put(b, _new_prop(0.4))


# --- The ice that shuts the shaft ------------------------------------------------------------------

func _build_ice() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 12
	noise.frequency = 0.5
	for k: int in (step["ice"]["angles"] as Array).size():
		var ball := SphereMesh.new()
		ball.radius = 1.0
		ball.height = 2.0
		ball.radial_segments = 30
		ball.rings = 16
		var a: Array = ball.get_mesh_arrays()
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i: int in v.size():
			var flat := Vector3(v[i].x * 1.75, v[i].y * 0.95, v[i].z * 2.35)
			var p: Vector3 = flat * (1.0 + noise.get_noise_3dv(flat * 1.6 + Vector3(k * 9.0, 0, 0)) * 0.5)
			v[i] = p + Vector3(0, absf(noise.get_noise_2d(p.x * 3.0 + k * 5.0, p.z * 3.0)) * 0.5, 0)
		a[Mesh.ARRAY_VERTEX] = v
		var raw := ArrayMesh.new()
		raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		var st := SurfaceTool.new()
		st.create_from(raw, 0)
		st.generate_normals()
		a = st.commit_to_arrays()
		var paint: PackedFloat32Array = []
		for i: int in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
			paint.append_array([0.42, 0.66, 0.80, 0.1])
		a[Mesh.ARRAY_CUSTOM0] = paint
		var lump := ArrayMesh.new()
		lump.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		var mi := MeshInstance3D.new()
		mi.mesh = lump
		var m: ShaderMaterial = _new_prop(0.6)
		mi.material_override = m
		add_child(mi)
		mi.transform = _ice_at(k, 0.0)
		_ice.append(mi)
		_ice_mats.append(m)


func _ice_at(k: int, gone: float) -> Transform3D:
	return on_wall(float(step["ice"]["at"]) + 0.35 + gone * 0.7, float(step["ice"]["angles"][k]), 1.9).scaled_local(Vector3(0.45 + 0.55 * (1.0 - gone), 0.3 + 0.7 * (1.0 - gone), 0.5 + 0.5 * (1.0 - gone)))


# --- The lamp --------------------------------------------------------------------------------------

func _build_lamp() -> void:
	_lamp = Node3D.new()
	add_child(_lamp)
	var b := KitMesh.Builder.new(90)
	var o := Transform3D()
	_rod(b, o, Vector3(0, 0.44, 0), Vector3(0, 0.5, 0), 0.14, "paint:#d9a548", 14)
	_rod(b, o, Vector3(0, -0.36, 0), Vector3(0, -0.29, 0), 0.27, "paint:#d9a548", 18)
	_rod(b, o, Vector3(0, 0.32, 0), Vector3(0, 0.38, 0), 0.27, "paint:#d9a548", 18)
	for k: int in 6:
		var a: float = TAU * k / 6.0
		var out := Vector3(cos(a), 0, sin(a))
		_rod(b, o, out * 0.25 + Vector3(0, -0.31, 0), out * 0.25 + Vector3(0, 0.34, 0), 0.016, DARK, 6)
		_rod(b, o, out * 0.25 + Vector3(0, 0.36, 0), Vector3(0, 0.46, 0), 0.016, DARK, 6)
	b.tube(DARK, PackedVector3Array([Vector3(-0.09, 0.5, 0), Vector3(-0.07, 0.62, 0), Vector3(0.07, 0.62, 0), Vector3(0.09, 0.5, 0)]), 0.018, 6)
	var hand: ShaderMaterial = _new_prop(1.2)
	hand.set_shader_parameter("in_hand", true)
	_put(b, hand, _lamp)
	_can = Node3D.new()
	_lamp.add_child(_can)
	b = KitMesh.Builder.new(91)
	_rod(b, o, Vector3(0, -0.24, 0), Vector3(0, 0.26, 0), 0.14, "paint:#6b7076", 14)
	_rod(b, o, Vector3(0, 0, -0.1), Vector3(0, 0, -0.2), 0.15, BRASS, 16)
	for s: float in [-1.0, 1.0]:  # the shutter's two leaves
		_box(b, o, Vector3(s * 0.17, 0, -0.24), Vector3(0.03, 0.3, 0.14), BRASS, Vector3(0, s * -22.0, 0), 0.008)
	_put(b, hand, _can)
	var glass := MeshInstance3D.new()
	var disc := SphereMesh.new()
	disc.radius = 0.125
	disc.height = 0.13
	disc.radial_segments = 16
	disc.rings = 8
	glass.mesh = disc
	glass.material_override = _glow(Color(2.2, 1.35, 0.6))
	_can.add_child(glass)
	glass.position.z = -0.17
	# Light in the slits over and under the can: from behind, too, one sees that it burns.
	for y: float in [-0.265, 0.29]:
		var slit := MeshInstance3D.new()
		var ring := CylinderMesh.new()
		ring.top_radius = 0.10
		ring.bottom_radius = 0.10
		ring.height = 0.035
		ring.radial_segments = 14
		ring.rings = 1
		slit.mesh = ring
		slit.material_override = glass.material_override
		_can.add_child(slit)
		slit.position.y = y
	var cone := CylinderMesh.new()
	cone.top_radius = 0.12
	cone.bottom_radius = 1.45
	cone.height = 4.6
	cone.radial_segments = 28
	cone.rings = 1
	cone.cap_top = false
	cone.cap_bottom = false
	var beam := MeshInstance3D.new()
	beam.name = "Beam"
	beam.mesh = cone
	var bm := ShaderMaterial.new()
	bm.shader = load(DIR + "shaft_beam.gdshader")
	beam.material_override = bm
	_can.add_child(beam)
	beam.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -0.2 - 2.3))
	_halo = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.6, 2.6)
	_halo.mesh = q
	var hm := _glow(Color(0.42, 0.27, 0.12))
	hm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	hm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	hm.albedo_texture = _soft_dot()
	_halo.material_override = hm
	_lamp.add_child(_halo)
	var cord := CylinderMesh.new()
	cord.top_radius = 0.022
	cord.bottom_radius = 0.022
	cord.height = 1.0
	cord.radial_segments = 6
	cord.rings = 1
	_rope = MeshInstance3D.new()
	_rope.mesh = cord
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.disable_fog = true
	rm.albedo_color = Color(0.17, 0.13, 0.09)
	_rope.material_override = rm
	add_child(_rope)
	# Frost in the air: it shows where the beam goes through it.
	var dust := KitMesh.Builder.new(92)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for k: int in 130:
		var a: float = rng.randf_range(-1.35, 1.35)
		var r: float = rng.randf_range(0.8, 3.7)
		dust.add("paint:#ffffff", KitMesh.quad(Vector2.ONE * rng.randf_range(0.010, 0.026)), Transform3D(Basis(), Vector3(sin(a) * r, rng.randf_range(-6.0, 6.0), -cos(a) * r)), 0.5, 0.0)
	_motes = _put(dust, _new_prop(0.0))


static func _glow(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	m.albedo_color = col
	return m


static func _soft_dot() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.18, 0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.07), Color(1, 1, 1, 0)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 128
	t.height = 128
	return t


# --- The depth wheel, held beside the view, and the camera -----------------------------------------

func _build_dial() -> void:
	_dial = Node3D.new()
	var b := KitMesh.Builder.new(95)
	var o := Transform3D()
	_rod(b, o, Vector3(0, 0, -0.06), Vector3(0, 0, 0), 0.42, BRASS, 36)
	_rod(b, o, Vector3(0, 0, -0.03), Vector3(0, 0, 0.012), 0.365, "paint:#e4dcc6", 36)
	for k: int in 6:
		var a: float = TAU * (k + 0.5) / 6.0
		_rod(b, o, Vector3(cos(a), sin(a), 0) * 0.392, Vector3(cos(a), sin(a), 0.02) * 0.392 + Vector3(0, 0, 0.01), 0.013, DARK, 6)
	for k: int in LEVELS * 4 + 1:
		var d: Vector2 = _dial_way(k * LEVEL_M * 0.25)
		_draw(b, o, [d * (0.325 if k % 4 else 0.30), d * 0.35], 0.012 if k % 4 else 0.02, DARK, 0.016)
	for n: int in range(1, LEVELS + 1):
		var d: Vector2 = _dial_way(n * LEVEL_M) * 0.245
		_number(b, n, 0.075, Transform3D(Basis(), Vector3(d.x, d.y, 0.017)), DARK)
	var m: ShaderMaterial = _new_prop(1.0)
	m.set_shader_parameter("in_hand", true)
	_put(b, m, _dial)
	for k: int in (step["marks"] as Array).size():
		var dot := KitMesh.Builder.new(96)
		var d: Vector2 = _dial_way(float(step["marks"][k]["at"])) * 0.337
		_rod(dot, o, Vector3(d.x, d.y, 0.014), Vector3(d.x, d.y, 0.026), 0.024, "paint:#c4502a", 10)
		_dots.append(_put(dot, m, _dial))
	_hand = Node3D.new()
	_dial.add_child(_hand)
	b = KitMesh.Builder.new(97)
	_box(b, o, Vector3(0, 0.12, 0.034), Vector3(0.022, 0.34, 0.01), "paint:#8f2f1d", Vector3.ZERO, 0.003)
	_rod(b, o, Vector3(0, 0, 0.02), Vector3(0, 0, 0.05), 0.035, BRASS, 12)
	_put(b, m, _hand)


## Where on the dial's face so many metres stand: from lower left over the top to lower right.
func _dial_way(down: float) -> Vector2:
	return Vector2.from_angle(deg_to_rad(232.0 - 284.0 * down / (LEVELS * LEVEL_M + 9.0)))


func _build_camera() -> void:
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 0.1
	cam.far = 90.0
	cam.cull_mask = 1 << (LAYER - 1)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.003, 0.004, 0.006)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.1
	env.tonemap_white = 5.0
	if Settings.quality >= Settings.Quality.MEDIUM:
		env.glow_enabled = true
		env.glow_intensity = 0.35
		env.glow_bloom = 0.02
		env.glow_hdr_threshold = 1.1
	cam.environment = env
	add_child(cam)
	cam.add_child(_dial)


# --- Each frame, while it is seen ------------------------------------------------------------------

## The view comes in here: no gliding from where it was.
func start() -> void:
	_cam_y = -INF
	_swing = Vector2.ZERO
	_swing_v = Vector2.ZERO
	var size: Vector2 = get_viewport().get_visible_rect().size
	var wide: float = clampf(size.x / maxf(size.y, 1.0), 1.2, 2.4)
	var half: float = tan(deg_to_rad(FOV * 0.5)) * 2.4
	_dial.scale = Vector3.ONE * 0.66
	_dial.position = Vector3(half * wide - 0.42, -half + 0.42, -2.4)
	_dial.rotation = Vector3.ZERO  # flat to the picture: it stays round in the corner


## y, turn: where the light falls. v: its speed. look_y: what the camera follows if not that.
func show_at(delta: float, y: float, turn: float, v: Vector2, look_y: float = INF) -> void:
	_t += delta
	# The lamp swings a little behind its rope's jerks and never quite hangs still.
	if delta > 0.0:
		var push := Vector2(v.x * 0.02, (v.y - _v_was.y) * 0.12)
		_swing_v += (push - _swing * 7.0 - _swing_v * 1.5) * minf(delta, 0.05)
		_swing += _swing_v * minf(delta, 0.05)
	_v_was = v
	var at := Vector3(sin(_t * 0.7) * 0.035 + _swing.x * 0.6, -y + LAMP_UP, LAMP_Z + sin(_t * 0.53 + 1.0) * 0.03 + _swing.y * 0.3)
	var spot: Vector3 = on_wall(y, turn).origin + Vector3(sin(_t * 0.7) * 0.05, 0, 0)
	var way: Vector3 = (spot - at).normalized()
	_lamp.position = at
	_lamp.rotation = Vector3(_swing.y * 0.12, 0, sin(_t * 0.7) * -0.012 - _swing.x * 0.12)
	_can.basis = _lamp.basis.inverse() * Basis.looking_at(way, Vector3.UP)
	_rope.position = at + Vector3(0, 0.6 + 10.0, 0)
	_rope.scale.y = 20.0
	_motes.position = Vector3(sin(_t * 0.11) * 0.2, -snappedf(y, 3.0) + fposmod(-_t * 0.05, 1.0), 0)
	var to: float = -(look_y if look_y < INF else y)
	_cam_y = to if _cam_y == -INF else lerpf(_cam_y, to, 1.0 - exp(-delta * 4.0))
	var eye := EYE + Vector3(0, _cam_y, 0)
	cam.position = eye
	cam.basis = Basis.looking_at(Vector3(sin(deg_to_rad(turn)) * 0.55, _cam_y + 0.15, -R) - eye, Vector3.UP)
	_hand.rotation.z = _dial_way(y).angle() - PI * 0.5
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("lamp", at)
		m.set_shader_parameter("aim", way)
		m.set_shader_parameter("eye", eye)


## What the rules say about the marks and the ice. caught: how far the light has found mark `on`.
func show_state(read_: Array, on: int, caught: float, ice: Array[float]) -> void:
	for k: int in _mark_mats.size():
		_mark_mats[k].set_shader_parameter("catch_k", smoothstep(0.0, 1.0, caught) if k == on else 0.0)
		_dots[k].visible = k in read_
		if k == 2:
			_frost.set_shader_parameter("melt", 1.0 if k in read_ else (caught if k == on else 0.0))
	for k: int in _ice.size():
		var left: float = 1.0 - ice[k]
		_ice[k].visible = left > 0.0
		_ice[k].transform = _ice_at(k, 1.0 - left)
		_ice_mats[k].set_shader_parameter("melt", smoothstep(0.35, 1.0, ice[k]) * 0.95)


## The warmth from below: how strong, and how many metres down it still ends.
func show_warm(k: float, top: float) -> void:
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("warm", k)
		m.set_shader_parameter("warm_top", -top)

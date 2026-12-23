extends Node3D
## The whale of "The song under the water". +Z is ahead, y = 0 the sea's surface, the origin the
## middle of its body. Its mesh is built once from cross sections; swimming, turning and the fins'
## stroke happen in the vertex shader (whale_bend.gdshaderinc). Whoever leads it moves this node and
## calls swim() with its speed; everything else is its own.
##   setup(size_m), set_nets(n), net_point(k), swim(ms), dive(0..1), blow(), sing(loud), breach()

signal landed  # the leap is over

const SongProps := preload("res://planet/planets/tidewell/song_props.gd")
const Song := preload("res://planet/planets/tidewell/whale_song.gd")
const DIR := "res://planet/planets/tidewell/"
const NETS: PackedStringArray = ["tail", "left fin", "right fin", "back"]  # the order they are cut in
const RINGS: int = 46
const SIDES: int = 28
const STOUT: float = 1.17  # the sections of BODY, made this much rounder
const MID_Y: float = -0.018
const FLOAT_Y: float = -0.012  # the origin against the surface while its back is out, in lengths
const DEEP: float = 0.3  # how far down it goes, in lengths
const BREACH_S: float = 4.4
const SEEN_M: float = 700.0
const NEAR_M: float = 350.0
## Nose to tail stock: [z, half width, top, bottom], in lengths.
const BODY: Array = [
	[0.5, 0.0002, -0.0168, -0.0172], [0.498, 0.012, -0.0075, -0.0255], [0.492, 0.026, 0.002, -0.036], [0.47, 0.044, 0.014, -0.05], [0.43, 0.06, 0.027, -0.068],
	[0.37, 0.074, 0.041, -0.087], [0.3, 0.086, 0.054, -0.105], [0.2, 0.096, 0.069, -0.118], [0.08, 0.098, 0.078, -0.115],
	[-0.05, 0.089, 0.079, -0.096], [-0.17, 0.071, 0.071, -0.072], [-0.28, 0.048, 0.056, -0.051], [-0.37, 0.028, 0.041, -0.038],
	[-0.43, 0.017, 0.029, -0.03], [-0.47, 0.012, 0.012, -0.024], [-0.485, 0.004, -0.004, -0.018],
]

var net_parts: int = 0

var _size: float = 16.0
var _tilt: Node3D  # the body, turned about its middle
var _nets: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []  # all that bend
var _dark: ShaderMaterial
var _foam: MeshInstance3D
var _spout: CPUParticles3D
var _spray: CPUParticles3D
var _voice: AudioStreamPlayer3D
var _wet: AudioStreamPlayer3D
var _phase: float = 0.0
var _beat: float = 0.25
var _speed: float = 0.0
var _bend: float = 0.0
var _down: float = 0.0
var _down_to: float = 0.0
var _leap: float = -1.0
var _splashed: bool = false
var _was: Vector3 = Vector3.ZERO
var _songs: int = 0
var _tail: float = 0.05  # how far the tail hangs, in lengths; below 0 it is lifted out of the water

static var _meshes: Dictionary = {}  # size -> [body, nets]: whales of one size share them


func setup(size_m: float = 16.0) -> void:
	_size = size_m
	Song.warm()
	_tilt = Node3D.new()
	add_child(_tilt)
	if not _meshes.has(_size):
		_meshes[_size] = [_body_mesh(), []]
	var body: ArrayMesh = _meshes[_size][0]
	var skin: ShaderMaterial = _mat("whale_skin.gdshader")
	_tilt.add_child(_show(body, skin, true))
	var eye := SphereMesh.new()
	eye.radius = 0.0085 * _size
	eye.height = eye.radius * 2.0
	eye.radial_segments = 10
	eye.rings = 5
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.02, 0.022, 0.03)
	black.roughness = 0.08
	for side: float in [-1.0, 1.0]:
		var e: MeshInstance3D = _show(eye, black, false)
		e.position = _skin_at(0.292, PI * 0.5 + side * (PI * 0.5 + 0.5)) * _size * Vector3(0.975, 1, 1)
		_tilt.add_child(e)
	_dark = _mat("whale_shadow.gdshader")
	add_child(_show(body, _dark, false))
	var sheet := QuadMesh.new()
	sheet.orientation = PlaneMesh.FACE_Y
	sheet.size = Vector2(0.34, 1.02) * _size
	var white := ShaderMaterial.new()
	white.shader = load(DIR + "whale_foam.gdshader")
	_foam = _show(sheet, white, false)
	_foam.position.y = 0.1
	add_child(_foam)
	_spout = _mist(90, 2.0, 0.8, 9.0, 12.0)
	_spout.position = Vector3(0, 0.066, 0.3) * _size
	_tilt.add_child(_spout)
	_spray = _mist(170, 2.2, 1.9, 40.0, 15.0)
	_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_spray.emission_box_extents = Vector3(0.1, 0.01, 0.36) * _size
	add_child(_spray)
	_voice = _player(60.0, 1500.0)
	_wet = _player(22.0, 500.0)
	set_nets(0)
	_place()


# --- What it does ----------------------------------------------------------------------------------

## So many of the four nets are still on it. They come off in the order of NETS: with n left, the
## next one to cut is 4 - n.
func set_nets(n: int) -> void:
	net_parts = clampi(n, 0, NETS.size())
	if net_parts > 0 and _nets.is_empty():
		var made: Array = _meshes[_size][1]
		for k: int in NETS.size():
			if made.size() <= k:
				made.append(_net_mesh(k))
			var net: MeshInstance3D = _show(made[k], _mat("whale_net.gdshader"), true)
			net.name = "Net%d" % k
			_tilt.add_child(net)
			_nets.append(net)
	for k: int in _nets.size():
		_nets[k].visible = k >= NETS.size() - net_parts


## Where a boat lies to cut net k: on the surface, beside it.
func net_point(k: int) -> Vector3:
	return global_transform * ([Vector3(0.13, 0, -0.4), Vector3(0.36, 0, 0.12), Vector3(-0.36, 0, 0.12), Vector3(-0.19, 0, -0.1)][k] * _size)


func swim(speed_ms: float) -> void:
	_speed = speed_ms


## 0: its back is out of the water. 1: only a dark shape in the sea. Takes a few seconds.
func dive(amount: float) -> void:
	_down_to = clampf(amount, 0.0, 1.0)


func blow() -> void:
	_spout.restart()
	_play(_wet, "blow", 0.0, randf_range(0.92, 1.05))


## One verse of its song. loud 0 to 1: how well it carries, from faint to near.
func sing(loud: float) -> void:
	_play(_voice, "song%d" % (_songs % Song.SONGS), lerpf(-18.0, 4.0, clampf(loud, 0.0, 1.0)), 1.0)
	_songs += 1


func is_singing() -> bool:
	return _voice != null and _voice.playing


## Out of the water, over on its side, and down again. `landed` when the sea has it back.
func breach() -> void:
	if _leap < 0.0:
		_leap = 0.0
		_splashed = false


func is_leaping() -> bool:
	return _leap >= 0.0


func _process(delta: float) -> void:
	if _tilt == null:
		return
	_down = move_toward(_down, _down_to, delta * 0.4)
	_beat = lerpf(_beat, clampf(0.2 + _speed * 0.075, 0.2, 0.85), 1.0 - exp(-2.0 * delta))
	_phase = fmod(_phase + delta * (1.1 + minf(_speed, 14.0) * 0.21), TAU * 20.0)
	var ahead: Vector3 = global_basis.z.normalized()
	if _was != Vector3.ZERO:
		var turn: float = _was.signed_angle_to(ahead, global_basis.y.normalized()) / maxf(delta, 0.001)
		_bend = lerpf(_bend, clampf(turn * 1.2, -0.8, 0.8), 1.0 - exp(-1.6 * delta))
	_was = ahead
	# At the surface the tail hangs, so that the sea never cuts the fluke off from the body. Going
	# down it comes up first, stock and fluke together.
	var tail: float = lerpf(0.05, 0.075, _beat)
	if _leap >= 0.0:
		tail = 0.0
	elif _down_to - _down > 0.25 and _down < 0.55:
		tail = -0.2
	_tail = lerpf(_tail, tail, 1.0 - exp(-2.2 * delta))
	if _leap >= 0.0:
		_leap += delta
		if _leap > BREACH_S:
			_leap = -1.0
			landed.emit()
	_place()


func _place() -> void:
	var y: float = lerpf(FLOAT_Y, -DEEP, smoothstep(0.0, 1.0, _down)) * _size + sin(_phase * 0.37) * 0.006 * _size
	var pitch: float = clampf((_down_to - _down) * 1.2, -0.16, 0.16)
	var roll: float = -_bend * 0.25
	var show_dark: float = smoothstep(0.15, 0.75, _down) * lerpf(0.62, 0.42, _down)
	var white: float = 1.0 - smoothstep(0.1, 0.5, _down)
	var ahead: float = 0.0
	if _leap >= 0.0:
		# Down first, then up nose first, over on its side, and flat into the sea.
		var t: float = _leap
		var up: float = smoothstep(0.9, 2.1, t) * smoothstep(3.4, 2.35, t)
		var dip: float = smoothstep(0.0, 0.8, t) * smoothstep(1.5, 0.9, t) + smoothstep(2.9, 3.4, t) * smoothstep(BREACH_S, 3.5, t)
		y += (0.36 * up - 0.24 * dip) * _size
		pitch = -1.02 * smoothstep(0.6, 1.5, t) * smoothstep(3.2, 2.2, t)
		roll = 1.75 * smoothstep(1.7, 3.0, t) * smoothstep(BREACH_S, 3.4, t)
		ahead = 0.1 * up * _size
		show_dark = maxf(show_dark, 0.55 * dip)
		white = maxf(white * (1.0 - dip), 0.0) if t < 0.9 or t > 3.3 else 0.0
		if t > 2.95 and not _splashed:
			_splashed = true
			_spray.restart()
			for k: float in [1.7, 2.6]:
				add_child(SongProps.ring(_size * k, 1.4 + k))
			_play(_wet, "splash", 5.0, 1.0)
	_tilt.transform = Transform3D(Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll), Vector3(0, y, ahead))
	_tilt.visible = _down < 0.985 or _leap >= 0.0
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("phase", _phase)
		m.set_shader_parameter("beat", _beat)
		m.set_shader_parameter("bend", _bend)
		m.set_shader_parameter("tail", _tail)
	_dark.set_shader_parameter("show", show_dark)
	(_foam.material_override as ShaderMaterial).set_shader_parameter("show", white * clampf(0.45 + _speed * 0.1, 0.0, 1.0))
	_foam.visible = white > 0.01


func _play(p: AudioStreamPlayer3D, what: String, db: float, pitch: float) -> void:
	var s: AudioStreamWAV = Song.stream(what)
	if s == null or p == null or not p.is_inside_tree():
		return
	p.stream = s
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


# --- How it is built --------------------------------------------------------------------------------

func _mat(file: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + file)
	m.set_shader_parameter("size_m", _size)
	_mats.append(m)
	return m


func _show(mesh: Mesh, mat: Material, shadow: bool) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.visibility_range_end = SEEN_M
	n.extra_cull_margin = _size * 0.2
	if not shadow:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func _player(unit: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = "SFX"
	p.unit_size = unit
	p.max_distance = far
	p.attenuation_filter_cutoff_hz = 20500.0
	add_child(p)
	return p


## Water thrown up from a point and falling back, in the whale's own up. (The globe has no one down.)
func _mist(count: int, life: float, size: float, spread: float, speed: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = count
	p.lifetime = life
	p.explosiveness = 0.82
	p.local_coords = true
	p.direction = Vector3.UP
	p.spread = spread
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = speed * 0.45
	p.initial_velocity_max = speed
	p.damping_min = speed * 0.55
	p.damping_max = speed * 0.8
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.5))
	grow.max_value = 1.6
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(0.95, 0.99, 1.0, 0.0), Color(0.95, 0.99, 1.0, 0.42), Color(0.9, 0.96, 1.0, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	p.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var dot := GradientTexture2D.new()
	dot.width = 48
	dot.height = 48
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	var soft := Gradient.new()
	soft.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0)])
	soft.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	dot.gradient = soft
	m.albedo_texture = dot
	quad.material = m
	p.mesh = quad
	p.visibility_range_end = NEAR_M
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## [half width, top, bottom] of the body at z, smoothly between the sections.
static func _section(z: float) -> Vector3:
	for i: int in BODY.size() - 1:
		if z <= float(BODY[i][0]) and z >= float(BODY[i + 1][0]):
			var t: float = (float(BODY[i][0]) - z) / (float(BODY[i][0]) - float(BODY[i + 1][0]))
			var out := Vector3.ZERO
			for c: int in 3:
				var z0: float = BODY[i][0]
				var z1: float = BODY[i + 1][0]
				var a: Array = BODY[maxi(i - 1, 0)]
				var b: Array = BODY[mini(i + 2, BODY.size() - 1)]
				var s: float = z0 - z1
				var m0: float = (float(BODY[i + 1][c + 1]) - float(a[c + 1])) / maxf(float(a[0]) - z1, 0.001) * s
				var m1: float = (float(b[c + 1]) - float(BODY[i][c + 1])) / maxf(z0 - float(b[0]), 0.001) * s
				var t2: float = t * t
				var t3: float = t2 * t
				out[c] = (2.0 * t3 - 3.0 * t2 + 1.0) * float(BODY[i][c + 1]) + (t3 - 2.0 * t2 + t) * m0 + (3.0 * t2 - 2.0 * t3) * float(BODY[i + 1][c + 1]) + (t3 - t2) * m1
			return out
	return Vector3(0.0002, MID_Y + 0.0002, MID_Y - 0.0002)


## A point of the skin: a = 0 at its left side, a quarter turn at the top.
static func _skin_at(z: float, a: float, out: float = 1.0) -> Vector3:
	var s: Vector3 = _section(z)
	var mid: float = clampf(MID_Y, s.z + 0.002, s.y - 0.002) if s.y - s.z > 0.006 else (s.y + s.z) * 0.5
	var c: float = cos(a)
	var up: float = sin(a)
	# A little squarer below than above, as a full throat is.
	var x: float = signf(c) * pow(absf(c), 0.86 if up < 0.0 else 1.0) * s.x
	return Vector3(x * out * STOUT, (mid + ((s.y - mid) if up > 0.0 else (mid - s.z)) * up * out) * STOUT, z)


## Vertices, triangles and their parts, gathered and then smoothed.
class Shape:
	var at := PackedVector3Array()
	var uv := PackedVector2Array()
	var part := PackedFloat32Array()
	var color := PackedColorArray()
	var tris := PackedInt32Array()

	func put(p: Vector3, on: Vector2 = Vector2.ZERO, t: Vector2 = Vector2.ZERO, c: Color = Color(0, 0, 0)) -> int:
		at.append(p)
		uv.append(t)
		part.append_array([on.x, on.y, 0.0, 0.0])
		color.append(c)
		return at.size() - 1

	## A sheet between rows of the same length. turn: the way round.
	func sheet(rows: Array, turn: bool, closed: bool) -> void:
		for r: int in rows.size() - 1:
			var a: PackedInt32Array = rows[r]
			var b: PackedInt32Array = rows[r + 1]
			for k: int in a.size() if closed else a.size() - 1:
				var n: int = (k + 1) % a.size()
				for v: int in ([a[k], a[n], b[k], a[n], b[n], b[k]] if turn else [a[k], b[k], a[n], a[n], b[k], b[n]]):
					tris.append(v)

	func mesh(size: float) -> ArrayMesh:
		var normals := PackedVector3Array()
		normals.resize(at.size())
		for i: int in range(0, tris.size(), 3):
			var n: Vector3 = (at[tris[i + 2]] - at[tris[i]]).cross(at[tris[i + 1]] - at[tris[i]])
			for k: int in 3:
				normals[tris[i + k]] += n
		for i: int in at.size():
			normals[i] = normals[i].normalized() if normals[i].length_squared() > 0.0 else Vector3.UP
			at[i] *= size
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = at
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_COLOR] = color
		arrays[Mesh.ARRAY_CUSTOM0] = part
		arrays[Mesh.ARRAY_INDEX] = tris
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		return out


static func _body_mesh_unit() -> Shape:
	var s := Shape.new()
	var rows: Array = []
	for r: int in RINGS + 1:
		var t: float = float(r) / RINGS
		var z: float = lerpf(0.5, -0.485, t + 0.055 * sin(t * TAU) * -1.0 * (1.0 if t < 0.5 else 0.4))  # closer at the nose
		var row := PackedInt32Array()
		for k: int in SIDES:
			row.append(s.put(_skin_at(z, TAU * k / SIDES)))
		rows.append(row)
	s.sheet(rows, true, true)
	for side: float in [1.0, -1.0]:
		_blade(s, 13, side, 1.0, _fin_at)
		_blade(s, 10, side, 2.0, _fluke_at)
	_blade(s, 5, 1.0, 0.0, _dorsal_at)
	return s


func _body_mesh() -> ArrayMesh:
	return _body_mesh_unit().mesh(_size)


## A thin loft from the body out: shape(u) gives its front edge, its rear edge and its thickness.
static func _blade(s: Shape, steps: int, side: float, kind: float, shape: Callable, out: float = 1.0, from: float = 0.0, to: float = 1.0) -> void:
	const ROUND: int = 10
	var rows: Array = []
	for r: int in steps + 1:
		var u: float = lerpf(from, to, float(r) / steps)
		var e: Array = shape.call(u)
		var front: Vector3 = e[0]
		var rear: Vector3 = e[1]
		var row := PackedInt32Array()
		for k: int in ROUND:
			var a: float = TAU * k / ROUND
			var along: float = 0.5 - 0.5 * cos(a) * out  # 0 in front
			var thick: float = sin(a) * float(e[2]) * pow(clampf(1.0 - along, 0.0, 1.0), 0.35) * out
			var p: Vector3 = front.lerp(rear, along) + (e[3] as Vector3) * thick
			p.x *= side
			row.append(s.put(p, Vector2(u, kind)))
		rows.append(row)
	s.sheet(rows, side < 0.0, true)


static func _fin_at(u: float) -> Array:
	var x: float = 0.07 + 0.25 * u
	var y: float = -0.062 - 0.035 * u - 0.03 * u * u
	var chord: float = lerpf(0.072, 0.03, u) * sqrt(maxf(1.0 - pow(u, 5.0), 0.0)) + 0.001
	var z: float = 0.235 - 0.07 * u - 0.1 * u * u
	var knob: float = 0.0045 * sin(u * 34.0) * smoothstep(0.1, 0.3, u)
	return [Vector3(x, y, z + knob), Vector3(x + 0.004, y - 0.004, z - chord), 0.0125 * (1.0 - 0.7 * u), Vector3(0.12, 1, 0)]


static func _fluke_at(u: float) -> Array:
	var x: float = 0.165 * u
	var lead: float = -0.43 - 0.012 * u - 0.062 * u * u
	var trail: float = -0.489 - 0.026 * sin(minf(u * 1.9, 1.0) * PI * 0.5) + 0.004 * sin(u * 40.0) * (1.0 - u)
	trail = lerpf(trail, lead - 0.001, smoothstep(0.72, 1.0, u))
	return [Vector3(x, -0.004 + 0.012 * u * u, lead), Vector3(x, -0.006 + 0.014 * u * u, trail), 0.012 * (1.0 - 0.8 * u), Vector3.UP]


static func _dorsal_at(u: float) -> Array:
	var y: float = 0.068 + 0.045 * u
	var lead: float = -0.125 - 0.075 * u
	return [Vector3(0, y, lead), Vector3(0, y - 0.002, lerpf(-0.225, lead - 0.004, smoothstep(0.35, 1.0, u))), 0.011 * (1.0 - 0.7 * u), Vector3.RIGHT]


## Net k over what it holds, with ropes at its edges and floats on them.
func _net_mesh(k: int) -> ArrayMesh:
	var s := Shape.new()
	var mesh_m: float = 0.045 * 16.0 / _size  # one diamond, in lengths
	if k == 0 or k == 3:
		var z0: float = -0.29 if k == 0 else 0.13
		var z1: float = -0.43 if k == 0 else -0.09
		var rows: Array = []
		for r: int in 9:
			var row := PackedInt32Array()
			for j: int in SIDES + 1:
				var a: float = TAU * j / SIDES
				var ragged: float = 0.012 * sin(a * 5.0 + k) * (1.0 if r == 8 else (-1.0 if r == 0 else 0.0))
				var z: float = lerpf(z0, z1, r / 8.0) + ragged
				var sec: Vector3 = _section(z)
				row.append(s.put(_skin_at(z, a, 1.03 + 0.0035 / maxf(sec.x, 0.01)), Vector2.ZERO, Vector2(z / mesh_m * 1.6, float(j) / SIDES * roundf(TAU * maxf(sec.x, 0.03) / mesh_m * 0.9 if r < 0 else 7.0 if k == 0 else 13.0))))
			rows.append(row)
		s.sheet(rows, true, false)
		for edge: float in [z0, z1]:
			var loop: PackedVector3Array = []
			for j: int in 25:
				var a: float = TAU * j / 24.0
				loop.append(_skin_at(edge + 0.012 * sin(a * 5.0 + k) * (1.0 if edge == z1 else -1.0), a, 1.05 + 0.004 / maxf(_section(edge).x, 0.01)))
			_rope(s, loop, 0.0032, Vector2.ZERO)
			for j: int in 5:
				var a: float = lerpf(0.25, PI - 0.25, j / 4.0)
				_cork(s, _skin_at(edge, a, 1.1 + 0.008 / maxf(_section(edge).x, 0.01)), Vector2.ZERO)
	else:
		var side: float = 1.0 if k == 1 else -1.0
		var steps: int = 9
		var rows: Array = []
		for r: int in steps + 1:
			var u: float = lerpf(0.14, 0.72, float(r) / steps)
			var e: Array = _fin_at(u)
			var row := PackedInt32Array()
			for j: int in 13:
				var a: float = TAU * j / 12.0
				var p: Vector3 = (e[0] as Vector3).lerp(e[1], 0.5 - 0.62 * cos(a)) + (e[3] as Vector3) * sin(a) * (float(e[2]) + 0.008)
				p.x *= side
				row.append(s.put(p, Vector2(u, 1.0), Vector2(u * 0.26 / mesh_m * 1.6, j * 5.0 / 12.0)))
			rows.append(row)
		s.sheet(rows, side < 0.0, false)
		for r: int in [0, steps]:
			var loop: PackedVector3Array = []
			for j: int in 13:
				loop.append(s.at[(rows[r] as PackedInt32Array)[j]])
			var on := Vector2(lerpf(0.14, 0.72, float(r) / steps), 1.0)
			_rope(s, loop, 0.003, on)
			for j: int in [2, 4]:
				_cork(s, loop[j] + Vector3(0, 0.007, 0), on)
	return s.mesh(_size)


static func _rope(s: Shape, pts: PackedVector3Array, r: float, on: Vector2) -> void:
	var rows: Array = []
	for i: int in pts.size():
		var ahead: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var a: Vector3 = ahead.cross(Vector3.UP if absf(ahead.y) < 0.9 else Vector3.RIGHT).normalized()
		var b: Vector3 = ahead.cross(a)
		var row := PackedInt32Array()
		for k: int in 5:
			row.append(s.put(pts[i] + (a * cos(TAU * k / 5.0) + b * sin(TAU * k / 5.0)) * r, on, Vector2.ZERO, Color(1, 0, 0)))
		rows.append(row)
	s.sheet(rows, true, true)


static func _cork(s: Shape, at: Vector3, on: Vector2) -> void:
	const R: float = 0.0115
	var rows: Array = []
	for r: int in 6:
		var a: float = PI * r / 5.0
		var row := PackedInt32Array()
		for k: int in 8:
			row.append(s.put(at + Vector3(sin(a) * cos(TAU * k / 8.0), sin(a) * sin(TAU * k / 8.0), -cos(a) * 1.25) * R, on, Vector2.ZERO, Color(1, 1, 0)))
		rows.append(row)
	s.sheet(rows, true, true)

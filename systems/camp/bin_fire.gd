class_name BinFire
extends Node3D
## What makes the trash bin read as an incinerator: a red ember bed inside it, fed by robot energy
## cells on its sides. It idles low; burn() flares it for a second as trash goes in; power_up() is
## Lumi charging the cells, after which the fire comes up. It costs nothing to run and never goes out.
## Two draws and no real lights. Added to the chest incinerator by automation/depot.gd.

const FIRE: Shader = preload("res://systems/camp/bin_fire.gdshader")
const CELL: Shader = preload("res://systems/camp/bin_cell.gdshader")
const BEAM: Shader = preload("res://art/shaders/tractor_beam.gdshader")
const BEAM_COLOR := Color(0.3, 0.88, 1.0)
const SEEN_M: float = 60.0  # how far away the glow is still drawn
const FLARE_IN_S: float = 0.16
const FLARE_OUT_S: float = 1.1
const PUFF_GAP_S: float = 0.45  # fed without pause, the bin still smokes in single puffs
const CHARGE_S: float = 0.9
const KINDLE_S: float = 1.0

const METAL := Color(0.05, 0.055, 0.065)
const BAND := Color(0.72, 0.19, 0.05)
## Where the cells stand, by level: [x side, z]. Clear of the way a bale takes over the rim (it
## crosses the middle) and of the press.
const CELLS: Array = [
	[[1, -0.38]],
	[[1, -0.5], [-1, -0.5]],
	[[1, -0.5], [-1, -0.5], [1, 0.5]],
	[[1, -0.5], [-1, -0.5], [1, 0.5], [-1, 0.5]],
	[[1, -0.5], [-1, -0.5], [1, 0.5], [-1, 0.5]],
]

static var _meshes: Dictionary = {}  # level -> [fire mesh, cell mesh]

var level: int = 1
var mouth_y: float = 1.43
var _fire := ShaderMaterial.new()
var _cell := ShaderMaterial.new()
var _hearth: StandardMaterial3D  # the model's own vents and glow bars, inside and at its foot
var _flare: float = 0.0
var _power: float = 1.0
var _fed: float = 0.0  # seconds of rise still to come
var _puff_t: float = 0.0
var _power_tw: Tween
var _beam: MeshInstance3D  # Lumi's energy on its way into a cell, only while powering up


static func make(l: int, mouth: float, hearth: StandardMaterial3D = null) -> BinFire:
	var f := BinFire.new()
	f.name = "Fire"
	f.level = clampi(l, 1, CELLS.size())
	f.mouth_y = mouth
	f._hearth = hearth
	f._glow_hearth()
	f._fire.shader = FIRE
	f._cell.shader = CELL
	f._fire.set_shader_parameter("grade", (f.level - 1) / float(CELLS.size() - 1))
	var made: Array = _mesh_of(f.level)
	for i: int in 2:
		var mi := MeshInstance3D.new()
		mi.name = ["Embers", "Cells"][i]
		mi.mesh = made[i]
		mi.material_override = f._fire if i == 0 else f._cell
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = SEEN_M
		mi.set_meta("no_collide", true)
		f.add_child(mi)
	return f


func _ready() -> void:
	set_process(false)
	_steady()
	Settings.changed.connect(_steady)


func _steady() -> void:
	for m: ShaderMaterial in [_fire, _cell]:
		m.set_shader_parameter("drift", 0.0 if Settings.reduced_motion else 1.0)


## Trash went in: the fire swells and settles, with a few sparks and a little smoke.
func burn() -> void:
	if Settings.reduced_motion or not is_inside_tree():
		return
	_fed = FLARE_IN_S
	set_process(true)
	if _puff_t > 0.0 or not is_visible_in_tree():
		return
	_puff_t = PUFF_GAP_S
	var up: Vector3 = global_basis.y.normalized()
	var rim: Vector3 = to_global(Vector3(0, mouth_y - 0.25, 0))
	Vfx.burst("spark", rim, Color(1.0, 0.4, 0.1), 0.9)
	Vfx.burst("dust", rim + up * 0.3, Color(0.16, 0.14, 0.13, 0.38), 0.5)


## Well fed: two slow swells of the glow, no sparks.
func purr() -> void:
	if not is_inside_tree():
		return
	var tw := create_tween()
	for i: int in 2:
		tw.tween_callback(func() -> void:
			_fed = 0.45
			set_process(true))
		tw.tween_interval(1.25)


func _process(delta: float) -> void:
	_puff_t = maxf(0.0, _puff_t - delta)
	if _fed > 0.0:
		_fed -= delta
		_flare = move_toward(_flare, 1.0, delta / FLARE_IN_S)
	else:
		_flare = move_toward(_flare, 0.0, delta / FLARE_OUT_S)
	var e: float = _flare * _flare * (3.0 - 2.0 * _flare)
	_fire.set_shader_parameter("flare", e)
	_cell.set_shader_parameter("flare", e)
	_glow_hearth(e)
	if _flare <= 0.0 and _fed <= 0.0 and _puff_t <= 0.0:
		set_process(false)


## The bin is new: it stands cold until Lumi's beam has filled the cells, then the fire comes up.
## `lumi`: whose beam (null, or too far away: the cells fill by themselves). Only a show: trash is
## taken and paid all the while, and a bin that is not being powered up is always lit.
func power_up(lumi: Node3D = null, delay: float = 0.0) -> void:
	if _power_tw and _power_tw.is_valid():
		_power_tw.kill()
	_end_beam()
	if Settings.reduced_motion or not is_inside_tree():
		_set_charge(1.0)
		_set_power(1.0)
		return
	_set_charge(0.0)
	_set_power(0.0)
	var model: Node = lumi.get("model") as Node if lumi else null
	if model and (not (model.has_method("beam_at") and model.has_method("claw_point")) or lumi.global_position.distance_to(global_position) > 9.0):
		model = null
	_power_tw = create_tween()
	_power_tw.tween_interval(delay)
	_power_tw.tween_callback(func() -> void:
		if is_instance_valid(model):
			model.call("beam_at", _nearest_cell(lumi.global_position))
			_beam = _make_beam()
		Audio.play_machine("servo", self, 0.8, -8.0))
	_power_tw.tween_method(func(v: float) -> void:
		_set_charge(v)
		if _beam and is_instance_valid(model):
			_aim_beam(model.call("claw_point"), _nearest_cell(lumi.global_position), v), 0.0, 1.0, CHARGE_S)
	_power_tw.tween_callback(func() -> void:
		_end_beam()
		if is_instance_valid(model):
			model.call("beam_at", null)
		Audio.play_machine("whoosh", self, 0.55, -8.0)
		burn())
	_power_tw.tween_method(_set_power, 0.0, 1.0, KINDLE_S).set_trans(Tween.TRANS_SINE)


## Lumi is still charging it, or the fire is still coming up.
func is_kindling() -> bool:
	return _power_tw != null and _power_tw.is_running()


func _exit_tree() -> void:  # flown off or upgraded again halfway: never left cold
	if _power_tw and _power_tw.is_valid():
		_power_tw.kill()
		_end_beam()
		_set_charge(1.0)
		_set_power(1.0)


func _make_beam() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Beam"
	var bar := CylinderMesh.new()
	bar.top_radius = 0.045
	bar.bottom_radius = 0.02
	bar.height = 1.0
	bar.radial_segments = 8
	bar.rings = 1
	bar.cap_top = false
	bar.cap_bottom = false
	mi.mesh = bar
	var mat := ShaderMaterial.new()
	mat.shader = BEAM
	mat.set_shader_parameter("beam_color", BEAM_COLOR)
	mat.set_shader_parameter("swirl", 0.0)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_collide", true)
	mi.top_level = true
	mi.visible = false
	add_child(mi)
	return mi


## The shader's rings run toward the bar's top, so the top is the cell. It fades in and out with `v`.
func _aim_beam(from: Vector3, to: Vector3, v: float) -> void:
	var d: Vector3 = to - from
	var y: Vector3 = d.normalized()
	var x: Vector3 = y.cross(global_basis.z if absf(y.dot(global_basis.z.normalized())) < 0.9 else global_basis.x).normalized()
	_beam.global_transform = Transform3D(Basis(x, d, x.cross(y)), from + d * 0.5)
	_beam.visible = d.length() > 0.05
	var mat := _beam.material_override as ShaderMaterial
	mat.set_shader_parameter("beam_length", d.length())
	mat.set_shader_parameter("intensity", 0.9 * smoothstep(0.0, 0.15, v) * (1.0 - smoothstep(0.85, 1.0, v)))


func _end_beam() -> void:
	if _beam:
		_beam.queue_free()
		_beam = null


func _set_charge(v: float) -> void:
	_cell.set_shader_parameter("charge", v)


func _set_power(v: float) -> void:
	_power = v
	_fire.set_shader_parameter("power", v)
	_glow_hearth()


func _glow_hearth(flare: float = 0.0) -> void:
	if _hearth:
		_hearth.emission_energy_multiplier = _power * (0.85 + 0.2 * flare)


func _nearest_cell(from: Vector3) -> Vector3:
	var best := Vector3.INF
	for c: Array in CELLS[level - 1]:
		var at: Vector3 = to_global(_cell_at(level, c) + Vector3(0, 0.3, 0))
		if at.distance_squared_to(from) < best.distance_squared_to(from):
			best = at
	return best


# --- Meshes ------------------------------------------------------------------------------------

## The inside of the body (half width, half depth), the ember bed's height and the rim's.
static func _inside(l: int) -> Array:
	return [Vector2(0.405, 0.425), 0.94, 1.2] if l <= 1 else [Vector2(1.17, 0.675), 1.1, 1.4]


static func _cell_at(l: int, c: Array) -> Vector3:
	return Vector3(float(c[0]) * (0.6 if l <= 1 else 1.43), 0.98 if l <= 1 else 1.14, float(c[1]))


static func _mesh_of(l: int) -> Array:
	if not _meshes.has(l):
		_meshes[l] = [_embers(l), _cells(l)]
	return _meshes[l]


static func _quad(st: SurfaceTool, at: Array, uv: Array, uv2: Array) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uv[i])
		st.set_uv2(uv2[i])
		st.add_vertex(at[i])


static func _embers(l: int) -> Mesh:
	var box: Array = _inside(l)
	var h: Vector2 = box[0]
	var y0: float = box[1]
	var y1: float = box[2]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c: Array = [Vector3(-h.x, y0, -h.y), Vector3(h.x, y0, -h.y), Vector3(h.x, y0, h.y), Vector3(-h.x, y0, h.y)]
	var flat: Array = c.map(func(v: Vector3) -> Vector2: return Vector2(v.x, v.z))
	_quad(st, c, flat, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
	for i: int in 4:
		var a: Vector3 = c[i]
		var b: Vector3 = c[(i + 1) % 4]
		var up := Vector3(0, y1 - y0, 0)
		var w: float = a.distance_to(b)
		_quad(st, [a, b, b + up, a + up], [Vector2(0, 0), Vector2(w, 0), Vector2(w, 1), Vector2(0, 1)],
			[Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT, Vector2.RIGHT])
	_grilles(st, l)
	var wide: float = h.x * 1.05
	var tall: float = 0.62 if l <= 1 else 0.8
	var low := Vector3(0, y1 - 0.12, 0)
	_quad(st, [low, low, low + Vector3(0, tall, 0), low + Vector3(0, tall, 0)], [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)],
		[Vector2(2, -wide), Vector2(2, wide), Vector2(2, wide), Vector2(2, -wide)])
	var m: ArrayMesh = st.commit()
	var out: float = h.x + 0.2  # the haze turns, so it needs the same room every way
	m.custom_aabb = AABB(Vector3(-out, 0.38, -out), Vector3(out * 2, y1 - 0.38 + tall, out * 2))
	return m


## The fire seen from outside: Lumi's eyes are lower than the rim, so from most places the inside of
## the bin is hidden. It shines between the slats of the model's louvres on both sides, and through
## a row of slots under the rim, front and back. Each lies just proud of the model's own surface.
static func _grilles(st: SurfaceTool, l: int) -> void:
	var small: bool = l <= 1
	var x: float = 0.4965 if small else 1.3165
	var hz: float = 0.225 if small else 0.375
	for side: float in [-1.0, 1.0]:
		for y: float in [0.443, 0.534, 0.627, 0.72, 0.812]:  # the gaps between the slats
			_slot(st, Vector3(side * x, y, 0), Vector3(0, 0, hz), 0.031, 4.0)
		if small:  # the dark insets in the rim's side bands
			for z: float in [-0.172, 0.172]:
				_slot(st, Vector3(side * 0.4905, 1.162, z), Vector3(0, 0, 0.145), 0.027, 3.0)
	for face: float in [-1.0, 1.0]:
		for side: float in [-1.0, 1.0]:
			if small:
				_slot(st, Vector3(side * 0.16, 1.162, face * 0.5205), Vector3(0.138, 0, 0), 0.027, 3.0)
			else:  # the back's plate stands further out, and Low's front a little
				_slot(st, Vector3(side * 0.83, 1.197, 0.783 if face > 0.0 else -0.797), Vector3(0.26, 0, 0), 0.05, 3.0)


## An upright glowing strip round `at`: `half` along it, `hy` its half height. `kind`: 3 barred, 4 plain.
static func _slot(st: SurfaceTool, at: Vector3, half: Vector3, hy: float, kind: float) -> void:
	var up := Vector3(0, hy, 0)
	var n: float = half.length()
	var k := Vector2(kind, n)
	_quad(st, [at - half - up, at + half - up, at + half + up, at - half + up],
		[Vector2(-n, 0), Vector2(n, 0), Vector2(n, 1), Vector2(-n, 1)], [k, k, k, k])


static func _cells(l: int) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var glass: float = 0.34 + 0.03 * l
	for c: Array in CELLS[l - 1]:
		var at: Vector3 = _cell_at(l, c)
		var side: float = float(c[0])
		var top: float = glass + 0.08
		_tube(st, [at, at + Vector3(0, 0.09, 0)], 0.095, METAL, 0.0, Vector2.ZERO, true)
		_tube(st, [at + Vector3(0, 0.08, 0), at + Vector3(0, top, 0)], 0.066, METAL, 1.0, Vector2(0.0, 0.45), false)
		for k: float in ([0.5] if l < 3 else [0.36, 0.68]):  # the better cells have more bands
			var y: float = lerpf(0.08, top, k)
			_tube(st, [at + Vector3(0, y - 0.016, 0), at + Vector3(0, y + 0.016, 0)], 0.082, BAND, 0.0, Vector2.ZERO, true)
		_tube(st, [at + Vector3(0, top, 0), at + Vector3(0, top + 0.07, 0)], 0.09, METAL, 0.0, Vector2.ZERO, true)
		# Its foot is held by an arm on the bin's side.
		_tube(st, [at + Vector3(0, 0.045, 0), at + Vector3(-side * 0.16, 0.045, 0)], 0.035, METAL, 0.0, Vector2.ZERO, false)
		# The cable: up out of the cap, over the rim and down the inside wall to the embers.
		var h: Vector2 = _inside(l)[0]
		var from: Vector3 = at + Vector3(0, top + 0.06, 0)
		var to := Vector3(side * (h.x - 0.05), float(_inside(l)[1]) + 0.02, at.z)
		var way: Array = []
		for i: int in 11:
			var t: float = i / 10.0
			way.append(from.bezier_interpolate(from + Vector3(0, 0.17, 0), Vector3(to.x, from.y + 0.17, to.z), to, t))
		_tube(st, way, 0.024, METAL, 1.0, Vector2(0.45, 1.0), false)
	return st.commit()


## A round bar along `way`. `kind`: UV2.x; `run`: UV2.y at its two ends.
static func _tube(st: SurfaceTool, way: Array, r: float, col: Color, kind: float, run: Vector2, capped: bool) -> void:
	const N: int = 8
	var rings: Array = []
	for i: int in way.size():
		var d: Vector3 = ((way[mini(i + 1, way.size() - 1)] as Vector3) - (way[maxi(i - 1, 0)] as Vector3)).normalized()
		var x: Vector3 = d.cross(Vector3.BACK if absf(d.z) < 0.9 else Vector3.UP).normalized()
		var y: Vector3 = d.cross(x)
		var ring: Array = []
		for k: int in N + 1:
			ring.append(x * cos(TAU * k / N) + y * sin(TAU * k / N))
		rings.append([way[i], ring, lerpf(run.x, run.y, i / float(way.size() - 1)), d])
	st.set_color(col.srgb_to_linear())
	for i: int in rings.size() - 1:
		for k: int in N:
			for q: Array in [[i, k], [i, k + 1], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i + 1, k]]:
				var ring: Array = rings[q[0]]
				st.set_normal(ring[1][q[1]])
				st.set_uv2(Vector2(kind, ring[2]))
				st.add_vertex((ring[0] as Vector3) + (ring[1][q[1]] as Vector3) * r)
	if not capped:
		return
	for e: int in 2:
		var ring: Array = rings[0] if e == 0 else rings[-1]
		st.set_normal((ring[3] as Vector3) * (-1.0 if e == 0 else 1.0))
		st.set_uv2(Vector2(kind, ring[2]))
		for k: int in N:
			for p: int in ([-1, k + 1, k] if e == 0 else [-1, k, k + 1]):
				st.add_vertex((ring[0] as Vector3) + (Vector3.ZERO if p < 0 else (ring[1][p] as Vector3) * r))

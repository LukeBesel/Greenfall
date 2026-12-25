class_name OchreLandMarks
extends MultiMeshInstance3D
## [ochre-land] The trail behind Lumi in the desert between Ochre's bases: his hover presses a shallow
## furrow into the sand, and the wind fills it again within half a minute (sooner in a sand drift).
## A ring of a few flat marks in one draw call (ochre_land_mark.gdshader). A new one every SPACING_M he
## goes, laid on the ground as it is drawn; the shader ages them. He leaves none in the air, on
## water, on a base's pad, or on something that is not the ground. When the last one has gone the node
## is hidden, so standing still costs nothing. Nothing is saved.

const COUNT: int = 48
const COUNT_LOW: int = 24
const SPACING_M: float = 0.46
const WIDE_M: float = 0.95
const LIFE_S: float = 24.0
const LIFE_WINDY_S: float = 11.0
const JUMP_M: float = 6.0        # further than this in one frame: he was put somewhere else
const LOW_M: float = 0.7         # no higher than this over the ground
const PAD_M: float = 2.0
const LIFT_M: float = 0.025
const TICK_S: float = 0.2
const WRAP_S: float = 200.0      # the marks keep their seconds in half floats: a long walk starts the clock anew

var land: OchreHinter
var air: OchreLandAir
var mat: ShaderMaterial
var made: int = 0                # for the checks: marks laid so far
var _n: int = COUNT
var _head: int = -1
var _tail: int = 0               # the oldest mark that is not filled yet
var _alive: int = 0
var _born := PackedFloat32Array()
var _deep := PackedFloat32Array()
var _last := Vector3.INF
var _at := Transform3D()         # the newest mark
var _now: float = 0.0
var _tick: float = 0.0


static func make(p_land: OchreHinter, p_air: OchreLandAir) -> OchreLandMarks:
	var m := OchreLandMarks.new()
	m.name = "Marks"
	m.land = p_land
	m.air = p_air
	m._build()
	return m


func _build() -> void:
	_n = COUNT_LOW if Settings.quality <= 0 else COUNT
	mat = ShaderMaterial.new()
	mat.shader = preload("res://planet/planets/ochre/ochre_land_mark.gdshader")
	mat.render_priority = 1  # over the haul road, which is see-through at its edges too
	mat.set_shader_parameter("count", _n)
	mat.set_shader_parameter("life", LIFE_S)
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = _n
	multimesh = mm
	_born.resize(_n)
	_deep.resize(_n)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	set_meta("no_collide", true)
	visible = false


func _process(delta: float) -> void:
	if land.focus == null or not is_instance_valid(land.focus) or not land.focus.is_inside_tree() or not land.is_planned() or land._hidden:
		return
	follow(land.focus.global_position, delta)


## One frame: Lumi is at `pos`.
func follow(pos: Vector3, delta: float) -> void:
	if _alive > 0:
		_now += delta
		_tick += delta
		if _tick >= TICK_S:
			_tick = 0.0
			_fill()
	if _last == Vector3.INF or pos.distance_to(_last) > JUMP_M:
		_last = pos
		return
	var way: float = pos.distance_to(_last)
	if way < SPACING_M:
		return
	var from: Vector3 = _last
	for k: int in int(way / SPACING_M):
		var to: Vector3 = from.move_toward(pos, SPACING_M)
		_press(from, to)
		from = to
	_last = from


## The wind has filled the oldest ones.
func _fill() -> void:
	var life: float = lerpf(LIFE_S, LIFE_WINDY_S, smoothstep(0.4, 1.0, air.blow)) if air != null else LIFE_S
	while _alive > 0 and _now - _born[_tail] > life:
		multimesh.set_instance_custom_data(_tail, Color(-1.0, 0, 0, 0))
		_tail = (_tail + 1) % _n
		_alive -= 1
	if _alive == 0:
		visible = false
		_now = 0.0
		return
	if _now > WRAP_S:
		_rewind()
	mat.set_shader_parameter(&"now", _now)
	mat.set_shader_parameter(&"life", life)


## The clock back to the oldest mark that is still there.
func _rewind() -> void:
	var by: float = _born[_tail]
	_now -= by
	for k: int in _alive:
		var i: int = (_tail + k) % _n
		_born[i] -= by
		multimesh.set_instance_custom_data(i, Color(_born[i], _deep[i], 0, 0))


func _press(from: Vector3, to: Vector3) -> void:
	var dir: Vector3 = to.normalized()
	var deep: float = _depth(dir)
	if deep <= 0.0:
		return
	var at: Vector3 = land.mesh_ground(dir)
	if to.length() - at.length() > LOW_M or to.length() - at.length() < -LOW_M:
		return
	var along: Vector3 = to - from
	along = along - dir * along.dot(dir)
	if along.length() < 0.05:
		return
	along = along.normalized()
	var side: Vector3 = land.mesh_ground(land._off(dir, along.cross(dir) * -WIDE_M * 0.5)) - at
	var x: Vector3 = side.normalized()
	# The slope the way he goes: the ground half a mark ahead.
	var z: Vector3 = land.mesh_ground(land._off(dir, along * SPACING_M)) - at
	z = (z - x * z.dot(x)).normalized()
	var y: Vector3 = z.cross(x)
	if y.dot(dir) < 0.0:
		y = -y
		x = -x
	_put(Transform3D(Basis(x * WIDE_M, y, z * SPACING_M * 2.0), at + y * LIFT_M), deep)


## How deep a mark is here: none on a pad or on water, shallow where the ground is clean and holds.
func _depth(dir: Vector3) -> float:
	if land._pad_gap(dir) < PAD_M:
		return 0.0
	var c: int = land.grid.cell_at(dir)
	if land._is_water(c):
		return 0.0
	return 1.0 if land.cells.is_dirty(c) or land.on_road(dir * land.terrain.R) else 0.45


func _put(xf: Transform3D, deep: float) -> void:
	if _alive == 0:
		# The others lie under this one until they are needed: the ring's bounds stay where Lumi is.
		for i: int in _n:
			multimesh.set_instance_transform(i, xf)
			multimesh.set_instance_custom_data(i, Color(-1.0, 0, 0, 0))
		_head = -1
		_tail = 0
		_now = 0.0
		_tick = 0.0
		mat.set_shader_parameter(&"now", 0.0)
		visible = true
	_head = (_head + 1) % _n
	if _alive == _n:
		_tail = (_tail + 1) % _n
	else:
		_alive += 1
	_born[_head] = _now
	_deep[_head] = deep
	_at = xf
	multimesh.set_instance_transform(_head, xf)
	multimesh.set_instance_custom_data(_head, Color(_now, deep, 0, 0))
	mat.set_shader_parameter(&"head", _head)
	made += 1

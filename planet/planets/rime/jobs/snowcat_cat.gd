extends Node3D
## The last snowcat of Snowcat Depot (snowcat.gd), on its tracks. It drives slow and heavy toward where the
## walking keys point: a small turn is a broad bend, a big one it makes on the spot, so there is always a
## way out. It takes the ground's pitch and roll, climbs what a snowcat climbs, and stops softly at
## buildings, heaps, water, the rocket pad and too steep a slope, sliding along them where it can.
## Its origin lies on the snow under its middle, y up, z ahead.

const Props := preload("res://planet/planets/rime/jobs/snowcat_props.gd")
const ROUND_M: float = 2.1       # the cat is a round thing to what it meets: turning never jams it
const TRACK := Vector2(1.15, 1.55)
const COMB_M: float = -2.75      # the comb, behind the middle
const STEEP: float = 0.6         # rise over run, up or down: steeper snow it only crawls over
const CRAWL_MS: float = 1.1      # never less: no hollow in the snow can hold it

var floor_at: Callable           # (Vector3) -> Vector3
var keep_off: Callable           # (Vector3) -> Array[Vector3]: the ways back from water, pad or edge
var top_ms: float = 5.2
var turn_rs: float = 0.8
var running: bool = false: set = _set_running
var speed: float = 0.0
var yaw_rate: float = 0.0
var combing: bool = false        # the comb is down and moving
var push: float = 0.0            # 0 to 1: the blade is in a drift
var stopped_by: String = ""      # what it stands against, for the tests
var body: StaticBody3D

var _look := Node3D.new()        # what shakes and leans
var _hull: MeshInstance3D
var _blade: MeshInstance3D
var _comb: Node3D
var _lamps: MeshInstance3D
var _lid: Node3D
var _belt: ShaderMaterial
var _light: SpotLight3D
var _hum: AudioStreamPlayer3D
var _spray: CPUParticles3D
var _puff_t: float = 0.0
var _roll := Vector2.ZERO        # how far each belt has run
var _t: float = 0.0
var _shake: float = 0.0
var _comb_down: float = 0.0
var _lid_open: float = 0.0
var _shape: PhysicsShapeQueryParameters3D
var _off: Array[Vector3] = []    # keep_off's last answer, and where it was asked
var _ways: Array[Vector3] = []   # out of everything it touches
var _off_at := Vector3.INF
var _bump_t: float = 0.0
var _n := Vector3.UP             # the ground's slope under the tracks, eased


func _init() -> void:
	name = "Snowcat"


func _ready() -> void:
	add_child(_look)
	_hull = Props.body()
	_look.add_child(_hull)
	var belts: MeshInstance3D = Props.belts()
	_belt = belts.material_override
	_look.add_child(belts)
	_lamps = Props.lamps()
	_look.add_child(_lamps)
	_blade = Props.blade()
	_look.add_child(_blade)
	_comb = Props.comb()
	_look.add_child(_comb)
	_lid = Props.lid()
	_look.add_child(_lid)
	_lid.position = Props.HATCH + Vector3(0, 0.06, -0.64)
	_light = SpotLight3D.new()
	_light.light_color = Color(1.0, 0.87, 0.66)
	_light.light_energy = 6.0
	_light.spot_range = 26.0
	_light.spot_angle = 38.0
	_light.spot_attenuation = 0.8
	_light.shadow_enabled = false
	_light.position = Vector3(0, 2.7, 0.7)
	_light.rotation = Vector3(-0.24, PI, 0)
	_look.add_child(_light)
	_hum = AudioStreamPlayer3D.new()
	_hum.bus = "SFX"
	_hum.unit_size = 7.0
	_hum.max_distance = 70.0
	_hum.volume_db = -10.0
	var own: Array = Audio.streams_of("ri_snowcat_engine")
	var streams: Array = own if not own.is_empty() else Audio.streams_of("cradle_drive")
	if not streams.is_empty():
		_hum.stream = streams[0]
	_hum.pitch_scale = 1.0 if not own.is_empty() else 0.55
	_look.add_child(_hum)
	_spray = _snow_spray()
	_look.add_child(_spray)
	body = TideProps.solid_box(self, Vector3.ZERO, Basis(), Vector3(0, 1.35, 0), Vector3(3.0, 2.7, 4.4))
	_shape = PhysicsShapeQueryParameters3D.new()
	var round_ := CylinderShape3D.new()
	round_.radius = ROUND_M
	round_.height = 1.5
	_shape.shape = round_
	_shape.collision_mask = PhysLayers.PROP | PhysLayers.MOUND | PhysLayers.ROBOT
	_shape.exclude = [body.get_rid()]
	_set_running(running)
	_pose(0.0)


func _set_running(on: bool) -> void:
	running = on
	if _lamps == null:
		return
	KitMat.apply(_lamps, "repaired", on)
	for mi: MeshInstance3D in [_hull, _blade]:  # rust and old frost shake off as it wakes
		KitMat.apply(mi, "restored" if on else "repaired", true)
	_light.visible = on
	if on and _hum.stream != null and _hum.is_inside_tree():
		_hum.play()
	else:
		_hum.stop()


func shake(how: float) -> void:
	_shake = maxf(_shake, how)


## Straight to a place on the snow, looking along `fwd`.
func put(at: Vector3, fwd: Vector3) -> void:
	var up: Vector3 = at.normalized()
	var z: Vector3 = fwd.slide(up)
	z = z.normalized() if z.length() > 0.01 else SphereGrid.frame(up).z
	global_transform = Transform3D(Basis(up.cross(z).normalized(), up, z), floor_at.call(at))
	speed = 0.0
	yaw_rate = 0.0
	_off_at = Vector3.INF
	_n = up
	for k: int in 6:
		_settle(1.0)
	_pose(0.0)


func heading() -> Vector3:
	return global_basis.z.slide(global_position.normalized()).normalized()


func seat() -> Vector3:
	return global_transform * Vector3(0, Props.SEAT_Y, Props.HATCH.z)


# --- On its way -------------------------------------------------------------------------------------

## One step toward `wish` (along the ground, up to 1 long; ZERO lets it roll out).
func drive(wish: Vector3, delta: float) -> void:
	var up: Vector3 = global_position.normalized()
	var z: Vector3 = heading()
	var want: float = 0.0
	var turn: float = 0.0
	wish = wish.slide(up).limit_length(1.0)
	if wish.length() > 0.1:
		var off: float = z.signed_angle_to(wish.normalized(), up)
		turn = clampf(off * 2.2, -turn_rs, turn_rs)
		if absf(off) < 1.75:  # further round than that it turns on the spot first
			want = top_ms * wish.length() * lerpf(1.0, 0.3, clampf(absf(off) / 1.2, 0.0, 1.0))
	want *= 1.0 - 0.72 * push
	yaw_rate = move_toward(yaw_rate, turn, delta * 1.7)
	z = z.rotated(up, yaw_rate * delta)
	speed = move_toward(speed, want, delta * (2.0 if want > speed else 3.6))
	stopped_by = ""
	if speed > 0.01:
		var ahead: Vector3 = floor_at.call(global_position + z * (ROUND_M + 0.5))
		var rise: float = (ahead.length() - global_position.length()) / (ROUND_M + 0.5)
		var most: float = lerpf(top_ms, CRAWL_MS, smoothstep(0.12, STEEP, absf(rise)))
		if speed > most:
			speed = move_toward(speed, most, delta * 9.0)
		_go(z * speed * delta, delta)
	up = global_position.normalized()
	z = z.slide(up).normalized()
	global_basis = Basis(up.cross(z).normalized(), up, z)
	_settle(delta)
	combing = running and speed > 0.9 and absf(yaw_rate) < speed * 0.32
	_bump_t = maxf(0.0, _bump_t - delta)


func _go(motion: Vector3, delta: float) -> void:
	for k: int in 3:
		_touch(global_position + motion)
		var clear: bool = true
		for way: Vector3 in _ways:  # each by itself: between two walls their sum would point nowhere
			if motion.dot(way) >= -0.00001:
				continue  # along it or away from it
			if _bump_t <= 0.0 and speed > 1.6 and motion.normalized().dot(way) < -0.5:
				_bump_t = 1.5
				shake(0.5)
				Audio.play_at("ri_snowcat_bump" if Audio.has_sound("ri_snowcat_bump") else "thud", global_position, 0.7, -10.0)
			motion = motion.slide(way)
			clear = false
		if clear:
			global_position += motion
			return
		speed = move_toward(speed, minf(speed, motion.length() / maxf(delta, 0.0001)), delta * 16.0)


## Fills _ways: level directions out of what stands at p, none when it is free there.
func _touch(p: Vector3) -> void:
	var up: Vector3 = p.normalized()
	_ways.clear()
	if keep_off.is_valid():
		if _off_at.distance_squared_to(p) > 0.04:
			_off_at = p
			_off = keep_off.call(p)
		_ways.append_array(_off)
		if not _off.is_empty():
			stopped_by = "edge"
	_shape.transform = Transform3D(global_basis, p + up * 1.55)
	var hits: Array[Vector3] = get_world_3d().direct_space_state.collide_shape(_shape, 8)
	var k: int = 1
	while k < hits.size():  # pairs: on the cat, then on the other
		var way: Vector3 = (p - hits[k]).slide(up)
		if way.length() > 0.05:
			_ways.append(way.normalized())
			stopped_by = "solid"
		k += 2


## Down on its tracks: height, pitch and roll from the snow under the four corners and the middle.
func _settle(delta: float) -> void:
	var up: Vector3 = global_position.normalized()
	var p: Array[Vector3] = []
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		p.append(floor_at.call(global_position + global_basis.x * c.x * TRACK.x + global_basis.z * c.y * TRACK.y))
	var mid: Vector3 = (p[0] + p[1] + p[2] + p[3]) * 0.25
	var high: float = maxf(mid.dot(up), (floor_at.call(global_position) as Vector3).dot(up))
	var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[3])
	n = n.normalized() if n.dot(up) > 0.0 else -n.normalized()
	var k: float = 1.0 - exp(-7.0 * delta)
	_n = _n.lerp(n, k).normalized()
	global_position += up * (high - global_position.dot(up)) * (1.0 - exp(-12.0 * delta))


# --- What it looks like -----------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	_pose(delta)


func _pose(delta: float) -> void:
	# The whole cat leans with the ground; the node itself stays upright for Lumi and the camera.
	var up: Vector3 = global_basis.y
	var z: Vector3 = global_basis.z.slide(_n).normalized()
	var lean := Basis(_n.cross(z).normalized(), _n, z)
	_look.basis = global_basis.inverse() * lean
	_shake = maxf(0.0, _shake - delta * 0.9)
	var hum: float = (0.0035 if running else 0.0) + _shake * 0.035
	_look.position = Vector3(sin(_t * 61.0) * hum * 0.6, sin(_t * 47.0) * hum, 0.0)
	_look.rotate_object_local(Vector3.RIGHT, _shake * sin(_t * 17.0) * 0.014)
	var half: float = yaw_rate * 1.15
	_roll += Vector2(speed + half, speed - half) * delta  # turning left (+), the right belt runs faster
	_belt.set_shader_parameter("roll_left", fposmod(_roll.x, 1000.0))  # x points to the cat's own left
	_belt.set_shader_parameter("roll_right", fposmod(_roll.y, 1000.0))
	_comb_down = move_toward(_comb_down, 1.0 if combing or not running else 0.0, delta * 1.8)
	_comb.position = Vector3(0, 0.36 + 0.42 * (1.0 - _comb_down), -2.5)
	_comb.rotation.x = 0.3 * (1.0 - _comb_down)
	_blade.position = Vector3(0, lerpf(0.86, 0.5, push) if running else 0.5, 2.3)
	_lid_open = move_toward(_lid_open, 1.0 if running else 0.0, delta * 1.4)
	_lid.rotation.x = -3.05 * smoothstep(0.0, 1.0, _lid_open)
	_spray.emitting = running and speed > 0.8
	if _hum.playing:
		var own: bool = Audio.has_sound("ri_snowcat_engine")
		var rev: float = clampf((speed + absf(yaw_rate) * 1.5) / top_ms, 0.0, 1.0)
		_hum.pitch_scale = (1.0 if own else 0.55) * (1.0 + rev * 0.28 + push * 0.12)
	if running:
		_puff_t -= delta
		if _puff_t <= 0.0:
			_puff_t = 1.6 if speed < 0.5 else 0.7
			Vfx.burst("puff", _look.global_transform * Vector3(0.93, 3.0, -1.76), Color(0.72, 0.76, 0.82, 0.35), 1.5)


## Whether anything near enough to matter is going on: far away the cat sleeps.
func sleep(on: bool) -> void:
	set_process(not on)
	_hum.stream_paused = on


static func _snow_spray() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 18
	p.lifetime = 0.7
	p.local_coords = false
	p.position = Vector3(0, 0.25, -2.7)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(1.4, 0.05, 0.1)
	p.direction = Vector3(0, 0.7, -1.0)
	p.spread = 25.0
	p.gravity = Vector3.ZERO  # down is another way at every base
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.3
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.5
	var fade := Gradient.new()
	fade.set_color(0, Color(0.9, 0.95, 1.0, 0.42))
	fade.set_color(1, Color(0.9, 0.95, 1.0, 0.0))
	p.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2(0.34, 0.34)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.8))
	g.set_color(1, Color(1, 1, 1, 0))
	var soft := GradientTexture2D.new()
	soft.gradient = g
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 32
	soft.height = 32
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(0.8, 0.86, 0.94)
	m.albedo_texture = soft
	q.material = m
	p.mesh = q
	return p

extends "res://planet/planets/rime/jobs/rime_job.gd"
## Thaw Springs: three baths, each with a hot and a cold tap and a board with two gauges, heat and water. Lumi
## takes hold of the taps (E); then left and right change wheels, forward opens the one in hand, back shuts
## it, E lets go. Both needles in the green: that bath is right. The first bath only wants more heat, the
## second fills up too far when it gets it, and the third takes its hot water out of the second.
## The sums: baths_rules.gd. The models: baths_props.gd. Numbers and words: the step in planet.json.
## The base's own three pool discs and their steam rest while these stand here (it dresses them for far away).

const Rules := preload("res://planet/planets/rime/jobs/baths_rules.gd")
const Props := preload("res://planet/planets/rime/jobs/baths_props.gd")
const WATER := preload("res://planet/planets/rime/jobs/baths_water.gdshader")
const STREAM := preload("res://planet/planets/rime/jobs/baths_stream.gdshader")

const HOLD_Z: float = -1.3  # Lumi's stand, in front of the wheels
const LEAVE_M: float = 5.0
const NEAR_M: float = 60.0
const LOW_M: float = 0.05  # the water over the ground at mark 0, and at mark 8
const HIGH_M: float = 0.33
const REST_S: float = 1.0  # both needles rest in the green this long
const VIEW_M: float = 8.6
const VIEW_PITCH: float = -0.47


class Bath:
	var stand: Node3D
	var hold: Node3D
	var disc: MeshInstance3D
	var wheels: Array[MeshInstance3D] = []
	var stems: Array[MeshInstance3D] = []
	var streams: Array[MeshInstance3D] = []
	var columns: Array[MeshInstance3D] = []
	var markers: Array[MeshInstance3D] = []
	var lenses: Array[MeshInstance3D] = []
	var steam: MeshInstance3D
	var reach: Vector2  # the disc's half axes
	var foot: float  # the ground's height under it, along the base's up
	var heat: float = 0.0  # what the gauges show now; they follow the sums
	var water: float = 0.0
	var open: Array[float] = [0.0, 0.0]
	var warm: float = -1.0
	var green: Array[bool] = [false, false]


var rules: Rules
var _baths: Array[Bath] = []
var _b: RimeHubSite
var _duck: Node3D
var _duck_at: Vector3
var _duck_free: float = 0.0
var _first: Dictionary = {}  # one of each small model; the others are copies
var _held: int = -1  # the bath whose taps Lumi holds
var _tap: int = 0
var _key: Vector2i = Vector2i.ZERO
var _again: float = 0.0
var _rest: float = 0.0
var _eye: Node3D
var _turned: float = 1.0  # the view's way round behind him, 0 to 1
var _from: Basis
var _saved: Dictionary = {}
var _slow: float = 0.0
var _t: float = 0.0
var _off: float = -1.0  # seconds until he lets go by himself


# --- Where things stand ----------------------------------------------------------------------------

## The baths are the base's own, so the spots are the stands beside them.
func plan() -> Array:
	var out: Array = []
	for k: int in (step["pools"] as Array).size():
		var at: Vector3 = _stand_xf(k) * Vector3(0, 0, HOLD_Z)
		out.append([at.x, at.y, at.z, 0])
	return out


func _pool(k: int) -> MeshInstance3D:
	return base()._pools_mi[int(step["pools"][k]["pool"])]


## The stand on the rim, on the side the step names, its z over the bath.
func _stand_xf(k: int) -> Transform3D:
	var pool: MeshInstance3D = _pool(k)
	var side: Array = step["pools"][k]["side"]
	var way := Vector3(float(side[0]), 0, float(side[1])).normalized()
	var own: Vector3 = pool.basis.orthonormalized().inverse() * way
	var half: Vector3 = pool.scale * 0.5
	var rim: float = 1.0 / sqrt(pow(own.x / half.x, 2.0) + pow(own.z / half.z, 2.0))
	var at: Vector3 = pool.position + way * (rim + float(step["pools"][k].get("off", 0.5)))
	return stand(base_point(at.x, at.z), pool.global_position)


func lay_out() -> void:
	_b = base()
	if _b == null or _b._pools_mi.size() < 3:
		return
	rules = Rules.new(step)
	rules.read_state(state(), range(rules.pools.size()).map(func(k: int) -> bool: return done(k)))
	var water := ShaderMaterial.new()
	water.shader = WATER
	var falls: Array[ShaderMaterial] = []
	for tint: Color in [Color(0.8, 0.93, 0.93, 0.8), Color(0.55, 0.75, 0.86, 0.75)]:
		var m := ShaderMaterial.new()
		m.shader = STREAM
		m.set_shader_parameter("tint", tint)
		falls.append(m)
	for k: int in rules.pools.size():
		_baths.append(_build(k, water, falls))
		await get_tree().process_frame
		if not is_inside_tree() or not is_instance_valid(_b):
			return
	_lay_pipe()
	_lay_duck()
	_hide_base_pools(true)
	for k: int in _baths.size():
		if done(k):
			_junk_out(1.0, k)
	_eye = Node3D.new()
	add_child(_eye)
	for k: int in _baths.size():
		var bath: Bath = _baths[k]
		bath.heat = rules.heat(k)
		bath.water = rules.water(k)
		for i: int in 2:
			bath.open[i] = rules.taps[k][i]
		_show(k)


func _copy(key: String, make: Callable) -> MeshInstance3D:
	if _first.has(key):
		return (_first[key] as MeshInstance3D).duplicate() as MeshInstance3D
	_first[key] = make.call()
	return _first[key]


func _build(k: int, water: ShaderMaterial, falls: Array[ShaderMaterial]) -> Bath:
	var of: Dictionary = rules.pools[k]
	var pool: MeshInstance3D = _pool(k)
	var bath := Bath.new()
	bath.reach = Vector2(pool.scale.x, pool.scale.z) * 0.5
	bath.foot = pool.position.y - 0.1
	bath.disc = MeshInstance3D.new()
	bath.disc.name = "Bath%d" % k
	bath.disc.mesh = pool.mesh
	bath.disc.material_override = water
	bath.disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bath.disc)
	bath.disc.global_transform = pool.global_transform
	bath.stand = Props.stand(k, int(of["want"][0]), int(of["want"][1]), not of.has("draws"), PackedStringArray([tr("HOT"), tr("COLD"), tr("HEAT"), tr("WATER")]))
	bath.stand.name = "Taps%d" % k
	add_child(bath.stand)
	bath.stand.global_transform = _stand_xf(k)
	Props.TideKit.solid_box(bath.stand, Vector3.ZERO, Basis(), Vector3(-1.3, 1.1, 0.1), Vector3(4.9, 2.4, 0.55))
	bath.hold = Node3D.new()
	bath.stand.add_child(bath.hold)
	bath.hold.position = Vector3(0, 0, HOLD_Z)
	make_room(bath.hold.global_position, 3.6)
	make_room(pool.global_position, bath.reach.x + 0.8)
	var board: Transform3D = Props.board_xf()
	for i: int in 2:
		var x: float = Props.WHEEL_X if i == 0 else -Props.WHEEL_X
		var wheel: MeshInstance3D = _copy("wheel%d" % i, Props.wheel.bind(i == 0))
		bath.stand.add_child(wheel)
		wheel.position = Vector3(x, Props.WHEEL_Y, Props.WHEEL_Z)
		bath.wheels.append(wheel)
		var stem: MeshInstance3D = _copy("stem%d" % i, Props.stem.bind(i == 0, rules.most))
		bath.stand.add_child(stem)
		bath.stems.append(stem)
		var fall: MeshInstance3D = Props.stream(falls[i])
		bath.stand.add_child(fall)
		bath.streams.append(fall)
		var slot: float = -Props.SLOT_X if i == 0 else Props.SLOT_X
		var column: MeshInstance3D = Props.column(Color(0.8, 0.22, 0.13) if i == 0 else Color(0.2, 0.55, 0.8))
		bath.stand.add_child(column)
		column.transform = board * Transform3D(Basis(), Vector3(slot, 0, 0.088))
		bath.columns.append(column)
		var marker: MeshInstance3D = _copy("marker%d" % i, Props.marker.bind(i == 1))
		bath.stand.add_child(marker)
		marker.transform = board * Transform3D(Basis(), Vector3(slot, 0, 0.13))
		bath.markers.append(marker)
		var lens: MeshInstance3D = Props.lens()
		bath.stand.add_child(lens)
		lens.transform = board * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(slot, 2.17, 0.09))
		bath.lenses.append(lens)
	bath.steam = Props.steam(18 + 5 * k, bath.reach)
	add_child(bath.steam)
	bath.steam.global_transform = Transform3D(pool.global_basis.orthonormalized(), pool.global_position)
	usable(bath.hold, 2.3, _words.bind(k), _use.bind(k), _can.bind(k))
	return bath


## From the bath it draws on, over a robot's head, to the last stand's hot tap.
func _lay_pipe() -> void:
	for k: int in rules.pools.size():
		var from: int = int(rules.pools[k].get("draws", -1))
		if from < 0:
			continue
		var root := Node3D.new()
		root.name = "Draw"
		add_child(root)
		root.global_transform = _baths[k].stand.global_transform
		var inv: Transform3D = root.global_transform.affine_inverse()
		var mid: Vector3 = inv * _baths[from].disc.global_position
		var end := Vector3(Props.BOARD.x - 1.35, 0, 0.45)
		var way: Vector3 = ((end - mid) * Vector3(1, 0, 1)).normalized()
		var lip: Vector3 = mid + way * (minf(_baths[from].reach.x, _baths[from].reach.y) - 0.45)
		var out: Vector3 = mid + way * (_baths[from].reach.x + 0.9)
		const UP := 2.3
		Props.draw_pipe(root, lip, [Vector3(lip.x, lip.y + UP, lip.z), Vector3(end.x, UP + 0.1, end.z)] as Array[Vector3],
			[Vector3(end.x, 0.42, end.z), Vector3(Props.WHEEL_X, 0.42, 0.45), Vector3(Props.WHEEL_X, 0.42, 0.0), Vector3(Props.WHEEL_X, 0.7, 0.0)] as Array[Vector3],
			[Vector3(out.x, UP, out.z), Vector3(end.x, UP, end.z)] as Array[Vector3])
		Props.TideKit.solid_cyl(root, Vector3.ZERO, Basis(), Vector3(end.x, 0, end.z), Vector3(end.x, UP, end.z), 0.22)


func _lay_duck() -> void:
	var k: int = int(step["duck"]["bath"])
	_duck = Props.duck(0.62)
	_duck.name = "Duck"
	add_child(_duck)
	var at: Array = step["duck"]["at"]
	_duck_at = _baths[k].stand.global_transform * Vector3(float(at[0]), 0, float(at[1]))
	_duck_free = 1.0 if done(k) else 0.0
	usable(_duck, 2.2, "squeeze the duck", _squeeze, all_done)


func _hide_base_pools(on: bool) -> void:
	if is_instance_valid(_b):
		for mi: MeshInstance3D in _b._pools_mi:
			mi.visible = not on
		for k: int in mini(_b._pools_mi.size(), _b._steam.size()):  # its steam is made pool by pool, in the same order
			_b._steam[k].emitting = _b.stage >= 1 and not on


## The tyres and cans that were frozen into bath k shrink away (at 1 they are gone): nobody bathes with those.
func _junk_out(gone: float, k: int) -> void:
	if not is_instance_valid(_b):
		return
	var mid: Vector3 = _pool(k).position
	for n: Node in (_b._groups["ruin"] as Node3D).get_children():
		var many: MultiMesh = (n as MultiMeshInstance3D).multimesh if n is MultiMeshInstance3D else null
		if many == null:
			continue
		for i: int in many.instance_count:
			var at: Transform3D = many.get_instance_transform(i)
			if ((at.origin - mid) * Vector3(1, 0, 1)).length() < minf(_baths[k].reach.x, _baths[k].reach.y) * 0.85:
				many.set_instance_transform(i, Transform3D(at.basis.orthonormalized() * maxf(1.0 - gone, 0.001), at.origin))


func _exit_tree() -> void:
	_let_go(true)
	_hide_base_pools(false)


# --- At the taps -----------------------------------------------------------------------------------

## Any bath that is not finished, and one another bath still draws from.
func _can(k: int) -> bool:
	if _held >= 0:
		return k == _held
	return due() and _open_for_work(k)


func _open_for_work(k: int) -> bool:
	if not done(k):
		return true
	return range(rules.pools.size()).any(func(n: int) -> bool: return int(rules.pools[n].get("draws", -1)) == k and not done(n))


func _words(_k: int) -> String:
	return tr("let go of the taps") if _held >= 0 else tr("take hold of the taps")


func _use(k: int) -> void:
	if _held >= 0:
		_let_go()
	elif _can(k):
		_take(k)


func _take(k: int) -> void:
	_held = k
	_tap = Rules.HOT
	_key = Vector2i.ZERO
	_again = 0.3
	_rest = 0.0
	_off = -1.0
	var bath: Bath = _baths[k]
	_eye.global_transform = bath.stand.global_transform * Transform3D(Basis(), Vector3(-0.75, 0.1, 1.2))
	sound("ri_baths_take", "clunk", 1.1, -12.0)
	if on_stage() or lumi().get("sphere_motor") == null:
		return
	var m: SphereMotor = lumi().get("sphere_motor")
	_saved = {"speed_mult": m.speed_mult, "can_jump": m.can_jump}
	m.speed_mult = 0.0
	m.can_jump = false
	m.hv = Vector3.ZERO
	lumi().set_meta("aboard", true)  # the parked sled leaves E alone (player/vehicle.gd)
	var cam: SphereCam = _cam()
	for key: String in ["distance", "pitch", "prop_mask"]:
		_saved[key] = cam.get(key)
	cam.prop_mask = 0  # neither the board nor a lantern pulls the view in; the snow still does
	cam.target = _eye
	cam.distance = VIEW_M
	_from = cam.frame
	_turned = 0.0


func _let_go(gone: bool = false) -> void:
	if _held < 0:
		return
	_held = -1
	_off = -1.0
	if _saved.is_empty():
		return
	var saved: Dictionary = _saved
	_saved = {}
	if is_instance_valid(lumi()):
		var m: SphereMotor = lumi().get("sphere_motor")
		m.speed_mult = saved["speed_mult"]
		m.can_jump = saved["can_jump"]
		m.hv = Vector3.ZERO
		lumi().remove_meta("aboard")
	var cam: SphereCam = _cam()
	if is_instance_valid(cam) and cam.target == _eye:
		cam.target = lumi()
		for key: String in ["distance", "prop_mask"]:
			cam.set(key, saved[key])
		if gone or Settings.reduced_motion:
			cam.pitch = saved["pitch"]
			if not gone and is_instance_valid(cam.target) and cam.target.is_inside_tree():
				cam.snap()
		else:
			create_tween().tween_property(cam, "pitch", float(saved["pitch"]), 0.7).set_trans(Tween.TRANS_SINE)


func _cam() -> SphereCam:
	return (world.get("orbit") as SliceOrbit).cam


## Lumi's place in front of the wheel in hand.
func _place_of(k: int) -> Vector3:
	return _baths[k].stand.global_transform * Vector3((Props.WHEEL_X if _tap == Rules.HOT else -Props.WHEEL_X) * 0.86, 0, HOLD_Z + 0.2)


func _physics_process(_delta: float) -> void:
	if _held < 0 or _saved.is_empty():
		return
	var m: SphereMotor = lumi().get("sphere_motor")
	var up: Vector3 = lumi().global_position.normalized()
	m.hv = ((_place_of(_held) - lumi().global_position).slide(up) * 7.0).limit_length(3.5)
	var ahead: Vector3 = _baths[_held].stand.global_basis.z.slide(up).normalized()
	m.face(lumi(), m.fwd.slide(up).lerp(ahead, 0.18))


## The walking keys: across changes wheels, forward opens, back shuts. A held key goes on click by click.
func _steer(delta: float) -> void:
	var move: Vector3 = Vector3.ZERO
	if not on_stage():
		move = (lumi().get("input") as InputSource).get_world_move(0.0)
	var key := Vector2i.ZERO
	if absf(move.z) > 0.5 and absf(move.z) >= absf(move.x):
		key.y = -signi(roundi(move.z * 2.0))
	elif absf(move.x) > 0.5:
		key.x = signi(roundi(move.x * 2.0))
	_again -= delta
	if key == _key and _again > 0.0:
		return
	var fresh: bool = key != _key
	_key = key
	if key.x != 0 and fresh:
		choose(Rules.HOT if key.x < 0 else Rules.COLD)
	elif key.y != 0:
		_again = 0.42 if fresh else 0.3
		click(_tap, key.y)


func choose(tap: int) -> void:
	if tap != _tap:
		_tap = tap
		sound("ri_baths_hand", "tick", 1.1, -14.0)


func click(tap: int, by: int) -> void:
	if _held < 0 or _off >= 0.0:
		return
	_tap = tap
	_rest = 0.0
	if not rules.turn(_held, tap, by):
		sound("ri_baths_stop", "tick", 0.7, -10.0)
		var wheel: MeshInstance3D = _baths[_held].wheels[tap]
		wheel.create_tween().tween_property(wheel, "rotation:z", wheel.rotation.z, 0.2).from(wheel.rotation.z + 0.08 * by)
		return
	rules.write_state(state())
	sound("ri_baths_turn", "clunk", 0.95 + 0.07 * int(rules.taps[_held][tap]), -9.0)


# --- Every frame -----------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _baths.is_empty() or _eye == null or not is_instance_valid(_b):
		return
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.5
		_tidy()
	var away: float = lumi().global_position.distance_to(_b.global_position) if is_instance_valid(lumi()) else INF
	if _held >= 0:
		if world.get("launching") == true or lumi().global_position.distance_to(_baths[_held].hold.global_position) > LEAVE_M:
			_let_go()
		else:
			_hold(delta)
	if away > NEAR_M and not on_stage():
		return
	_t += delta
	for k: int in _baths.size():
		_follow(k, delta)
	_float_duck(delta)


## The base may have been built anew under the job, or woken: its own discs stay hidden.
func _tidy() -> void:
	var now: RimeHubSite = base()
	if now != null and now != _b:
		_b = now
	_hide_base_pools(true)


func _hold(delta: float) -> void:
	if _turned < 1.0 and not _saved.is_empty():
		_turned = 1.0 if Settings.reduced_motion else minf(_turned + delta / 0.9, 1.0)
		var e: float = smoothstep(0.0, 1.0, _turned)
		var cam: SphereCam = _cam()
		var up: Vector3 = _eye.global_position.normalized()
		var to: Basis = SphereMath.basis_from_up_fwd(up, _baths[_held].stand.global_basis.z)
		var was: Basis = SphereMath.basis_from_up_fwd(up, -_from.z)
		cam.frame = Basis(was.get_rotation_quaternion().slerp(to.get_rotation_quaternion(), e))
		cam.pitch = lerpf(float(_saved["pitch"]), VIEW_PITCH, e)
		if Settings.reduced_motion:
			cam.reset_frame(-to.z)  # The new frame already uses the tap's local up.
	if _off >= 0.0:
		_off -= delta
		if _off < 0.0:
			_let_go()
		return
	_steer(delta)
	_rest += delta
	if _rest < REST_S:
		return
	for k: int in rules.pools.size():
		if not done(k) and rules.ready(k):
			_right(k)


## Bath k is right: a deep breath of steam, WREN has a word, and Lumi lets go by himself.
func _right(k: int) -> void:
	finish(k)
	rules.write_state(state())
	_off = 2.2
	var bath: Bath = _baths[k]
	create_tween().tween_method(_junk_out.bind(k), 0.0, 1.0, 1.4)
	sound("ri_baths_right", "ding", 0.8 + 0.08 * done_count(), -5.0)
	sound("ri_baths_steam", "steam", 0.8, -10.0)
	if not on_stage():
		Vfx.burst("puff", bath.disc.global_position + bath.disc.global_position.normalized() * 0.5, Color(0.93, 0.97, 1.0, 0.6), 2.0)
	if not all_done():
		if rules.pools[k].has("toast"):
			EventBus.toast.emit(tr(str(rules.pools[k]["toast"])), "story")
		return
	_off = 4.5  # a look over to the last bath, where the duck floats
	sound("ri_baths_all", "chime", 0.9, -6.0)
	var last: Bath = _baths[int(step["duck"]["bath"])]
	_show_duck(last.disc.global_position)


func _show_duck(at: Vector3) -> void:
	if Settings.reduced_motion:
		_eye.global_position = at
		if not _saved.is_empty() and _cam().target == _eye:
			_cam().snap()
	else:
		_eye.create_tween().tween_property(_eye, "global_position", at, 1.8).set_trans(Tween.TRANS_SINE)


## The gauges, wheels and the water follow the sums, unhurried.
func _follow(k: int, delta: float) -> void:
	var bath: Bath = _baths[k]
	var heat: float = rules.heat(k)
	var water: float = rules.water(k)
	var moved: bool = absf(bath.heat - heat) + absf(bath.water - water) > 0.0005
	for i: int in 2:
		moved = moved or absf(bath.open[i] - float(rules.taps[k][i])) > 0.0005
	if moved:
		bath.heat = move_toward(lerpf(bath.heat, heat, 1.0 - exp(-delta * 2.6)), heat, delta * 0.15)
		bath.water = move_toward(lerpf(bath.water, water, 1.0 - exp(-delta * 2.6)), water, delta * 0.15)
		for i: int in 2:
			bath.open[i] = move_toward(bath.open[i], float(rules.taps[k][i]), delta * 4.5)
		_show(k)
	_wade(bath)


func _show(k: int) -> void:
	var bath: Bath = _baths[k]
	var was: float = bath.warm
	bath.warm = warm_of(k, bath.heat)
	if was >= 0.0 and was < 0.35 and bath.warm >= 0.35:
		sound("ri_baths_ice", "ice_crack", 1.2, -10.0)
	var over: float = lerpf(LOW_M, HIGH_M, clampf(bath.water / Rules.MARKS, 0.0, 1.0))
	var local: Vector3 = _b.to_local(bath.disc.global_position)
	bath.disc.global_position = _b.to_global(Vector3(local.x, bath.foot + over - 0.04, local.z))
	bath.disc.set_instance_shader_parameter("warm", bath.warm)
	var mid: Vector3 = bath.disc.to_local(bath.stand.global_transform * Vector3(0, 0, Props.SPOUT.z))
	bath.disc.set_instance_shader_parameter("inlet", Vector2(mid.x, mid.z))
	var steams: float = smoothstep(0.3, 1.0, bath.warm) + maxf(0.0, bath.warm - 1.0) * 0.6
	bath.steam.visible = steams > 0.01
	bath.steam.set_instance_shader_parameter("amount", steams)
	var top: float = bath.stand.to_local(bath.disc.global_position).y + 0.04
	for i: int in 2:
		var side: float = 1.0 if i == 0 else -1.0
		bath.wheels[i].rotation.z = -bath.open[i] * TAU * 0.375
		bath.stems[i].position = Vector3(side * Props.WHEEL_X, Props.WHEEL_Y + 0.26 + bath.open[i] * Props.STEM_UP, 0)
		var fall: float = Props.SPOUT.y - top
		var thick: float = 0.0 if bath.open[i] < 0.02 else 0.3 + 0.2 * bath.open[i]
		bath.streams[i].visible = thick > 0.0
		if thick > 0.0:
			bath.streams[i].transform = Transform3D(Basis.from_scale(Vector3(thick, fall, thick)), Vector3(side * Props.SPOUT.x, top + fall * 0.5, Props.SPOUT.z))
	var board: Transform3D = Props.board_xf()
	var reads: Array[float] = [bath.heat, bath.water]
	var wants: Array[int] = [rules.want_heat(k), rules.want_water(k)]
	for i: int in 2:
		var slot: float = -Props.SLOT_X if i == 0 else Props.SLOT_X
		var y: float = Props.mark_y(reads[i])
		var from: float = Props.SLOT_Y - 0.06
		bath.columns[i].transform = board * Transform3D(Basis.from_scale(Vector3(1, y - from, 1)), Vector3(slot, (y + from) * 0.5, 0.088))
		bath.markers[i].position = board * Vector3(slot, y, 0.13)
		var green: bool = absf(reads[i] - wants[i]) < 0.25
		if green and not bath.green[i] and was >= 0.0 and k == _held:
			sound("ri_baths_green", "tick", 1.5, -8.0)
		bath.green[i] = green
		bath.lenses[i].material_override = Props.plain(Color(0.2, 0.85, 0.35), 1.1) if green else Props.plain(Color(0.16, 0.24, 0.2))


## 0 as cold as it was found, 1 right, up to 2 far too hot.
func warm_of(k: int, heat: float) -> float:
	var cold: float = float(rules.pools[k]["base"][0]) + float(rules.pools[k]["start"][0]) - float(rules.pools[k]["start"][1])
	var want: float = rules.want_heat(k)
	return clampf((heat - cold) / (want - cold), 0.0, 1.0) if heat <= want else minf(1.0 + (heat - want) * 0.45, 2.0)


## Rings on the water round Lumi when he wades.
func _wade(bath: Bath) -> void:
	var own: Vector3 = bath.disc.to_local(lumi().global_position)
	var inside: bool = Vector2(own.x, own.z).length() < 0.5
	if not inside and not bath.disc.get_meta("wading", false):
		return
	bath.disc.set_meta("wading", inside)
	bath.disc.set_instance_shader_parameter("wader", Vector3(own.x * bath.reach.x * 2.0, own.z * bath.reach.y * 2.0, 1.0 if inside and bath.warm > 0.4 else 0.0))


## Frozen in, one side down; then it bobs and drifts round a small ring.
func _float_duck(delta: float) -> void:
	var bath: Bath = _baths[int(step["duck"]["bath"])]
	if bath.warm > 0.8 and _duck_free < 1.0:
		if _duck_free == 0.0 and not state().get("duck", false):
			state()["duck"] = true
			sound("ri_baths_duck", "rubber_duck", 1.0, -6.0)
			EventBus.toast.emit(tr(str(step["duck"]["toast"])), "story")
		_duck_free = minf(_duck_free + delta / 1.6, 1.0)
	elif bath.warm < 0.5:
		_duck_free = 0.0
	var e: float = smoothstep(0.0, 1.0, _duck_free)
	var up: Vector3 = bath.disc.global_position.normalized()
	var f: Basis = bath.stand.global_basis
	var a: float = _t * 0.16
	var at: Vector3 = _duck_at + (f.x * (cos(a) - 1.0) + f.z * sin(a)) * 0.7 * e
	at += up * (bath.disc.global_position - at).dot(up)
	at += up * lerpf(-0.16, 0.0 + 0.018 * sin(_t * 1.9), e)
	_duck.global_position = at
	var lean := Vector3(lerpf(0.35, 0.05 * sin(_t * 1.5), e), 2.6 - a * e, lerpf(-0.4, 0.06 * sin(_t * 1.15), e))
	_duck.global_basis = f * Basis.from_euler(lean)


func _squeeze() -> void:
	sound("ri_baths_duck", "rubber_duck", 1.0, -3.0)
	var model: Node3D = _duck.get_child(0) as Node3D
	var s: Vector3 = model.scale
	var squash: Tween = model.create_tween()
	squash.tween_property(model, "scale", s * Vector3(1.12, 0.78, 1.12), 0.09)
	squash.tween_property(model, "scale", s, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# --- The card --------------------------------------------------------------------------------------

## The bath to go to: the first unfinished one, or the one it drew empty.
func _next() -> int:
	for k: int in rules.pools.size():
		if not done(k):
			var from: int = int(rules.pools[k].get("draws", -1))
			return from if from >= 0 and rules.right(k) and not rules.right(from) else k
	return -1


func focus() -> Dictionary:
	if rules == null or _baths.size() < rules.pools.size() or _next() < 0:
		return {}
	var k: int = _next()
	if _held >= 0 and _off < 0.0 and (_held == k or not rules.right(_held) or rules.ready(k)):
		k = _held
		var line: String = str(rules.pools[k]["text"])
		if rules.clicks.max() < 2:
			line = str(step["hint"])
		elif done(k):  # drawn down again by the next one
			line = str(rules.pools[k]["lines"][1]) if rules.help(k) > 1 else str(rules.pools[k]["hint"])
		elif rules.help(k) > 0:
			line = str(rules.pools[k]["lines"][rules.help(k) - 1])
		return {"pos": _baths[k].hold.global_position, "text": tr(line), "bath": k}
	var text: String = tr(str(rules.pools[k]["hint"])) if done(k) else says(str(step["text"]))
	return {"pos": _baths[k].hold.global_position, "text": text, "bath": k}


func use_focus() -> void:
	if DevHooks.has("baths-check"):  # dev: real key presses take over from here (baths_check.gd)
		if not has_node("Check"):
			add_child((load("res://planet/planets/rime/jobs/baths_check.gd") as GDScript).new())
		return
	var at: Dictionary = focus()
	if at.is_empty() or _off >= 0.0:
		return
	var k: int = int(at["bath"])
	if _held != k:
		if _held >= 0:
			_let_go()
		else:
			_use(k)
		return
	var todo: Array = rules.next_click(k)
	if not todo.is_empty():
		click(todo[0], todo[1])


# --- Pictures --------------------------------------------------------------------------------------

func stage_shots() -> Array:
	var set_to := func(taps: Array, finished: Array, at: int, tap: int) -> void:
		for k: int in 3:
			rules.taps[k] = (taps[k] as Array).duplicate()
			_baths[k].heat = rules.heat(k)
			_baths[k].water = rules.water(k)
			for i: int in 2:
				_baths[k].open[i] = rules.taps[k][i]
			_show(k)
		state()["done"] = finished
		_duck_free = 0.0
		_tap = tap
		var place: Vector3 = _place_of(at)
		lumi().global_transform = Transform3D(_baths[at].stand.global_basis * Basis(Vector3.UP, PI), place + place.normalized() * 0.08)
		await get_tree().create_timer(1.2).timeout
	var start: Array = [[0, 1], [0, 4], [0, 3]]
	var view := func(k: int, back: float, up: float, right_: float, ahead: float) -> Array:
		var t: Transform3D = _baths[k].stand.global_transform
		return [t * Vector3(-0.75 - right_, up, -back), t * Vector3(-0.75, 1.0, ahead)]
	var a: Array = view.call(0, 6.4, 4.7, 0.0, 1.2)
	var b: Array = view.call(1, 6.4, 4.7, 0.0, 1.2)
	var c: Array = view.call(2, 6.4, 4.7, 0.0, 1.2)
	var near: Array = view.call(0, 3.4, 2.1, 0.0, 0.4)
	var wide: Array = view.call(1, 12.0, 9.0, -3.0, 9.0)
	var duck_: Array = view.call(2, -1.5, 2.6, 0.0, 6.0)
	return [
		{"name": "one_cold", "set": set_to.bind(start, [], 0, 0), "eye": a[0], "look": a[1]},
		{"name": "gauge", "set": set_to.bind([[2, 1], [0, 4], [0, 3]], [], 0, 0), "eye": near[0], "look": near[1]},
		{"name": "two_half", "set": set_to.bind([[3, 1], [2, 4], [0, 3]], [0], 1, 0), "eye": b[0], "look": b[1]},
		{"name": "three_drawn", "set": set_to.bind([[3, 1], [2, 1], [2, 1]], [0, 1], 2, 0), "eye": c[0], "look": c[1]},
		{"name": "all_wide", "set": set_to.bind([[3, 1], [3, 2], [2, 1]], [0, 1, 2], 1, 0), "eye": wide[0], "look": wide[1]},
		{"name": "duck", "eye": duck_[0], "look": duck_[1]},
		{"name": "all_night", "eye": c[0], "look": c[1], "night": true, "wait": 1.0},
	]

extends "res://planet/planets/rime/jobs/rime_job.gd"
## North Shaft: by the shaft stand three bells on ropes, a board with the old signal code and a wall of
## chalked loads. The slate says what the winder wants; Lumi takes the ropes (E) and the walking keys pull
## them: left, forward, right. Right strokes bring the cage up with what was left below, and E at the
## landing takes it off: a tub of clear ice, a crate of lamps, the crew's bench. Two of the third signal's
## signs are rubbed off the board; the wall still knows them. Last the set of bells below rings the end of
## the shift, Lumi rings it back, and the great shaft bell comes up to hang in the headframe. From then on
## it rings once when he comes home to the base.
## Rules: bells_rules.gd. Looks and the bells' note: bells_props.gd. Nothing here depends on hearing it.
## state(): {"up": the round whose load waits in the cage, -1 for none}.

const Rules := preload("res://planet/planets/rime/jobs/bells_rules.gd")
const Props := preload("res://planet/planets/rime/jobs/bells_props.gd")
const More := preload("res://planet/planets/rime/rime_more_bases.gd")

# Places in the base's own metres (x, z): rime_more_bases.gd _shaft() has the headframe at (0, -23).
const SHELTER := Vector2(-6.0, -17.7)
const SHELTER_YAW := 0.42
const CAGE_X := 0.95
const SHAFT_Z := -23.0
const LANDING_Z := -20.5
const STAND_Z := 1.75  # Lumi before the ropes, in the shelter's metres
const TUB := [4.5, -18.5, 0.35]
const CRATE := [7.2, -17.2, -0.25]
const BENCH := [4.7, -14.4, 3.7]
const BELL_AT := Vector3(-0.05, 5.62, -21.05)  # over the headframe's foot
const WHEEL_AT := Vector3(-1.9, 11.9, 0.0)
const LAMPS: Array = [[-1.35, 3.3, -20.82], [1.95, 3.3, -20.82]]  # under the headframe's first girt

const CAGE_DOWN := -2.3
const CAGE_BUMP := -0.55
const SLOT := 0.29
const SLOT_GAP := 0.12
const NOTE: Array[float] = [0.75, 1.0, 1.26]  # G, C, E
const NAMES: PackedStringArray = ["low", "mid", "high"]
const KEYS: PackedStringArray = ["move_left", "move_forward", "move_right", "move_back"]
const HINT_AT := 2  # wrong signals before the sign to read is marked, and as many again before it is given
const VIEW_M := 5.3
const LIFT_VIEW_M := 9.0
const LIFT_LOOK := Vector3(0.33, 0, -0.94)  # past the shelter, clear of the rocket
const FAR_M := 60.0
const HOME_M := 34.0

var _root: Node3D  # the base's own frame
var _house: Node3D
var _stand: Node3D
var _door: Node3D
var _bells: Array[Node3D] = []
var _ropes: Array[MeshInstance3D] = []
var _great: Node3D
var _cage: Node3D
var _wheel: Node3D
var _slate: MeshInstance3D
var _board: MeshInstance3D
var _wall: MeshInstance3D
var _loads: Array[Node3D] = []
var _lamps: Array[Node3D] = []
var _eye: Node3D

var _swing: PackedFloat32Array = [0, 0, 0, 0]  # the three bells and the great one: angle and speed
var _swing_v: PackedFloat32Array = [0, 0, 0, 0]
var _dip: PackedFloat32Array = [0, 0, 0]
var _dip_v: PackedFloat32Array = [0, 0, 0]
var _held: Array[bool] = [true, true, true, true]  # the walking keys, as they were a frame ago
var _rung: String = ""
var _struck: bool = false  # the slate's strokes are crossed out
var _wrong: int = 0
var _aboard: bool = false
var _moving: bool = false  # the cage or a load is on its way
var _saved: Dictionary = {}
var _tune: int = -1  # the stroke from below that comes next, -1 when it is still
var _tune_t: float = 0.0
var _lit: int = 0  # so many strokes of it stand lit on the slate
var _view_t: float = 0.0  # seconds left of turning the view
var _pulls: int = 0
var _poll: float = 0.0
var _near: bool = true
var _away: bool = true
var _lift: float = CAGE_DOWN
var _gen: int = 0


# --- What stands there -------------------------------------------------------------------------------

## Everything has its fixed place at the shaft: the spots only say how many there are.
func plan() -> Array:
	var at: Vector3 = _site_point(SHELTER.x, SHELTER.y)
	return range(int(step["count"])).map(func(_k: int) -> Array: return [at.x, at.y, at.z, 0])


func _site_point(x: float, z: float) -> Vector3:
	return base_point(x, z)


func lay_out() -> void:
	if is_instance_valid(_root):
		_root.queue_free()
	for l: Array in [_bells, _ropes, _loads, _lamps]:
		l.clear()
	_root = Node3D.new()
	_root.name = "Shaft"
	add_child(_root)
	_root.global_transform = base().global_transform.orthonormalized()
	_build_house()
	_build_shaft()
	if not await _base_frame():
		return
	_build_loads()
	for v: Vector2 in [SHELTER, Vector2(CAGE_X, LANDING_Z + 2.4), Vector2(TUB[0], TUB[1]), Vector2(CRATE[0], CRATE[1]), Vector2(BENCH[0], BENCH[1])]:
		make_room(base_point(v.x, v.y), 4.6 if v == SHELTER else 2.6)
	make_room(_stand.global_position, 3.4)
	_away = true
	_draw_board()
	_draw_wall()
	_wipe()
	_make_notes()


func _at(x: float, z: float) -> Vector3:
	return Vector3(x, base().ground_y(x, z), z)


func _build_house() -> void:
	_house = Node3D.new()
	_house.name = "SignalHouse"
	_root.add_child(_house)
	_house.transform = Transform3D(Basis(Vector3.UP, SHELTER_YAW), _at(SHELTER.x, SHELTER.y))
	_house.add_child(Props.shelter(base(), func(x: float, z: float) -> float:
		var at: Vector3 = _house.transform * Vector3(x, 0, z)
		return base().ground_y(at.x, at.z) - _house.position.y))
	TideProps.solid_box(_house, Vector3.ZERO, Basis(), Vector3(0, 1.5, 0.05), Vector3(3.9, 3.2, 0.4))
	for side: float in [-1.0, 1.0]:
		var w: Transform3D = Props.wing(side)
		TideProps.solid_box(_house, w.origin, w.basis, Vector3(0, 1.5, 0), Vector3(Props.WING + 0.2, 3.2, 0.3))
	_board = Props.board(Props.wing(-1.0), Props.BOARD_Y)
	_wall = Props.board(Props.wing(1.0), Props.BOARD_Y)
	_slate = Props.board(Transform3D(), Props.SLATE_Y)
	for b: Node3D in [_board, _wall, _slate]:
		_house.add_child(b)
	for k: int in 3:
		var bell: Node3D = Props.bell(Props.BELL_R[k], false, true)
		bell.position = Vector3(Props.BELL_X[k], Props.AXLE_Y, Props.AXLE_Z)
		_house.add_child(bell)
		_bells.append(bell)
		var rope: MeshInstance3D = Props.rope(k)
		rope.position = Vector3(Props.BELL_X[k], 0, Props.ROPE_Z)
		_house.add_child(rope)
		_ropes.append(rope)
	_stand = Node3D.new()
	_stand.name = "Ropes"
	_house.add_child(_stand)
	_stand.position = Vector3(0, 0, STAND_Z)
	usable(_stand, 2.3, _rope_words, _use_ropes, _can_ring)
	_eye = Node3D.new()
	_house.add_child(_eye)


func _build_shaft() -> void:
	var foot: Vector3 = _at(0.0, SHAFT_Z)
	_cage = Props.cage()
	_root.add_child(_cage)
	_cage.position = foot + Vector3(CAGE_X, 0, 0)
	_wheel = Props.wheel()
	_root.add_child(_wheel)
	_wheel.position = foot + WHEEL_AT
	var ramp: Node3D = Props.landing()
	_root.add_child(ramp)
	ramp.position = _at(CAGE_X, LANDING_Z)
	TideProps.solid_box(_root, ramp.position, Basis(), Vector3(0, 0.55, 0.65), Vector3(1.7, 1.5, 1.6))
	_door = Node3D.new()
	_door.name = "Landing"
	_root.add_child(_door)
	_door.position = _at(CAGE_X, LANDING_Z + 3.6)
	usable(_door, 2.6, func() -> String: return tr(str(_round_words().get("prompt", ""))), _unload, _can_unload)
	_set_lift(Props.DECK_Y if _up() >= 0 else CAGE_DOWN)


func _build_loads() -> void:
	for k: int in int(step["count"]):
		var it: Node3D = Props.load_of(k, base())
		_root.add_child(it)
		_loads.append(it)
		it.visible = done(k) or k == _up()
		if done(k):
			it.transform = _place_of(k)
			_after(k, false)
		elif k == _up():
			it.transform = _in_cage()
	_great = _loads[3].get_child(0) as Node3D
	for v: Array in LAMPS:
		_hang_lamp(_root, _at(0.0, SHAFT_Z) * Vector3(0, 1, 0) + Vector3(v[0], v[1], v[2]))
	for side: float in [-1.0, 1.0]:
		_hang_lamp(_house, Vector3(side * 1.55, 4.36, Props.AXLE_Z + 0.2))
	for l: Node3D in _lamps:
		l.visible = done(1)


func _hang_lamp(under: Node3D, at: Vector3) -> void:
	var l: Node3D = Props.lamp()
	under.add_child(l)
	l.position = at
	_lamps.append(l)


## Where round k's load is for good, in the base's metres.
func _place_of(k: int) -> Transform3D:
	if k == 3:
		return Transform3D(Basis(), _at(0.0, SHAFT_Z) * Vector3(0, 1, 0) + BELL_AT - Vector3(0, 1.16, 0))
	var v: Array = [TUB, CRATE, BENCH][k]
	return Transform3D(Basis(Vector3.UP, v[2]), _at(v[0], v[1]))


func _in_cage() -> Transform3D:
	return Transform3D(Basis(), _cage.position)


## A thing that has come up for good: solid now, and the board written whole again after the third.
func _after(k: int, _now: bool) -> void:
	if k == 3:
		return
	var size: Vector3 = [Vector3(1.05, 1.5, 1.35), Vector3(1.0, 0.9, 1.0), Vector3(1.4, 1.0, 0.7)][k]
	TideProps.solid_box(_loads[k], Vector3.ZERO, Basis(), Vector3(0, size.y * 0.5, 0), size)


# --- Chalk ---------------------------------------------------------------------------------------------

## The code: six signs with their strokes. Two are rubbed off until the bench is up; then someone with a
## piece of chalk has put them back.
func _draw_board() -> void:
	var c := Props.Chalk.new()
	var signs: Array = (step["signs"] as Array).slice(0, 6)  # the seventh is only ever rung from below
	for i: int in signs.size():
		var id: String = signs[i]["id"]
		var at := Vector2((i % 2 - 0.5) * 1.22, 0.7 - floorf(i / 2.0) * 0.7)
		c.put(id, at + Vector2(-0.33, 0), Vector2.ONE * 0.52, Props.WHITE)
		var gone: bool = Rules.worn(step, id) and not done(2)
		var code: String = signs[i]["code"]
		if gone:
			c.put("smear", at + Vector2(0.24, 0.01), Vector2(0.86, 0.62), Props.WHITE, 0.08 - 0.2 * (i % 2))
		else:
			for k: int in code.length():
				c.stroke(Rules.BELLS.find(code[k]), at + Vector2(0.06 + k * 0.2, 0), 0.21)
		if _wrong >= HINT_AT and not all_done() and not gone and id in _wanted() and not _below():
			c.line(at + Vector2(-0.56, -0.3), at + Vector2(0.56, -0.29), 0.05, Color(1.0, 0.9, 0.6))
	for i: int in 2:
		c.line(Vector2(-1.14, 0.35 - i * 0.7), Vector2(1.14, 0.35 - i * 0.7), 0.022, Color(Props.WHITE, 0.45))
	c.line(Vector2(0, 1.0), Vector2(0, -1.0), 0.022, Color(Props.WHITE, 0.45))
	c.on(_board)


## The wall of loads: how many came up, the signs that were rung for them, and under those the strokes.
func _draw_wall() -> void:
	var c := Props.Chalk.new()
	var rows: Array = step["tally"]
	var told: Dictionary = Rules.told_by(step)
	for r: int in rows.size():
		var y: float = 0.72 - r * 0.72
		var n: int = int(rows[r]["loads"])
		var x: float = -1.06
		for f: int in n / 5:
			c.put("five", Vector2(x, y), Vector2(0.3, 0.34), Color(Props.WHITE, 0.8))
			x += 0.33
		for f: int in n % 5:
			c.line(Vector2(x - 0.06 + f * 0.07, y - 0.13), Vector2(x - 0.05 + f * 0.07, y + 0.13), 0.026, Color(Props.WHITE, 0.8))
		var signs: Array = rows[r]["signs"]
		var code: String = Rules.strokes(step, signs)
		var wide: float = 0.198
		var from: float = 1.12 - (code.length() - 0.5) * wide
		for i: int in signs.size():
			c.put(str(signs[i]), Vector2(from + (i + 0.5) * (code.length() - 0.5) * wide / signs.size() - wide * 0.25, y + 0.14), Vector2.ONE * 0.36, Props.WHITE)
		for k: int in code.length():
			c.stroke(Rules.BELLS.find(code[k]), Vector2(from + k * wide, y - 0.17), 0.19)
		if r > 0:
			c.line(Vector2(-1.14, y + 0.37), Vector2(1.14, y + 0.37), 0.022, Color(Props.WHITE, 0.45))
		if _wrong >= HINT_AT and not all_done() and _wanted().any(func(id: String) -> bool: return told.get(id, -1) == r) and not _below():
			c.line(Vector2(from - 0.12, y - 0.3), Vector2(1.14, y - 0.29), 0.05, Color(1.0, 0.9, 0.6))
	c.on(_wall)


## What the winder wants, over a ring for each stroke; the strokes Lumi rang fill them.
func _draw_slate() -> void:
	var c := Props.Chalk.new()
	var k: int = _round()
	if k < 0:
		c.put("bell", Vector2(-0.62, 0), Vector2.ONE * 0.62, Props.WHITE)
		c.put("home", Vector2(0.62, 0), Vector2.ONE * 0.62, Props.WHITE)
		c.on(_slate)
		return
	var signs: Array = _wanted()
	var code: String = Rules.strokes(step, signs)
	var lay: Dictionary = Rules.layout(step, signs, SLOT, SLOT_GAP)
	# A short signal stands left of the middle rope, which would hang before it.
	var aside: float = -0.56 if code.length() <= 5 and signs.size() == 1 else 0.0
	for i: int in signs.size():
		c.put(str(signs[i]), Vector2(float(lay["signs"][i]) + aside, 0.2), Vector2.ONE * 0.56, Props.WHITE)
	if _below():
		c.put("bell", Vector2(0.72, 0.0), Vector2.ONE * 0.5, Color(Props.WHITE, 0.55))
	for s: int in code.length():
		var at := Vector2(float(lay["slots"][s]) + aside, -0.28)
		c.put("ring", at, Vector2.ONE * 0.29, Color(Props.WHITE, 0.6))
		if _up() >= 0:
			c.stroke(Rules.BELLS.find(code[s]), at, 0.22)  # rung and answered: the load waits in the cage
		elif s < _rung.length():
			c.stroke(Rules.BELLS.find(_rung[s]), at, 0.22)
		elif s < _lit:
			c.stroke(Rules.BELLS.find(code[s]), at, 0.22, 1.0 if _tune >= 0 else 0.5)
		elif _wrong >= HINT_AT * 2:
			c.stroke(Rules.BELLS.find(code[s]), at, 0.22, 0.32)
	if _struck:
		c.line(Vector2(float(lay["slots"][0]) + aside - 0.15, -0.33), Vector2(float(lay["slots"][-1]) + aside + 0.15, -0.23), 0.055, Props.WHITE)
	c.on(_slate)


func _wipe() -> void:
	_rung = ""
	_struck = false
	_draw_slate()


# --- Where the job is ------------------------------------------------------------------------------------

func _round() -> int:
	for k: int in int(step["count"]):
		if not done(k):
			return k
	return -1


func _up() -> int:
	var k: int = int(state().get("up", -1))
	return k if k >= 0 and not done(k) else -1


func _wanted() -> Array:
	return Rules.want(step, _round()) if _round() >= 0 else []


func _below() -> bool:
	return _round() >= 0 and Rules.from_below(step, _round())


func _round_words() -> Dictionary:
	return (step["rounds"] as Array)[maxi(_round(), 0)]


## Once the work is done the ropes are there to be rung for fun.
func _can_ring() -> bool:
	return _aboard or not _moving and (all_done() or due() and _up() < 0)


func _can_unload() -> bool:
	return due() and _up() >= 0 and not _moving and not _aboard


func _tell(text: String) -> void:
	var wren: Object = world.get("wren") as Object
	if text != "" and wren != null:
		wren.call("speak", tr(text), 1)


func _tell_round(k: int, i: int) -> void:
	var lines: Array = (step["rounds"] as Array)[k].get("lines", [])
	if i < lines.size():
		_tell(lines[i])


# --- At the ropes ------------------------------------------------------------------------------------------

func _rope_words() -> String:
	return tr(str(step["label"] if _aboard else step["prompt"]))


func _use_ropes() -> void:
	if _aboard:
		_let_go()
	elif _can_ring():
		_take()


func _motor() -> SphereMotor:
	return lumi().get("sphere_motor") as SphereMotor if is_instance_valid(lumi()) and "sphere_motor" in lumi() else null


func _cam() -> SphereCam:
	var orbit: Object = world.get("orbit") as Object
	return orbit.get("cam") as SphereCam if orbit != null else null


func _take() -> void:
	_aboard = true
	_pulls = 0
	_held.fill(true)  # a key still down from walking up is no pull
	_wipe()
	if _below():
		_play_tune(0.9)
	var m: SphereMotor = _motor()
	if m == null:
		return
	_saved = {"speed_mult": m.speed_mult, "can_jump": m.can_jump}
	m.speed_mult = 0.0
	m.can_jump = false
	m.hv = Vector3.ZERO
	m.fwd = -_house.global_basis.z
	lumi().set_meta("aboard", true)  # the parked sled leaves E alone (player/vehicle.gd)
	var cam: SphereCam = _cam()
	if cam != null:
		for k: String in ["distance", "pitch", "collide_mask", "prop_mask"]:
			_saved[k] = cam.get(k)
		cam.collide_mask = 0  # the shelter's own posts don't pull the view in
		cam.prop_mask = 0
		_eye.position = Vector3(0, 1.35, 0.5)
		cam.target = _eye
		_view_t = 1.6
	sound("ri_bells_rope", "click", 0.7, -8.0)


func _let_go() -> void:
	if not _aboard:
		return
	_aboard = false
	_view_t = 0.0
	_tune = -1
	_lit = 0
	if is_inside_tree() and not _moving:
		_wipe()
	var m: SphereMotor = _motor()
	if m == null or _saved.is_empty():
		return
	m.speed_mult = _saved["speed_mult"]
	m.can_jump = _saved["can_jump"]
	lumi().remove_meta("aboard")
	var cam: SphereCam = _cam()
	if is_instance_valid(cam) and cam.target == _eye:
		cam.target = lumi()
		for k: String in ["distance", "pitch", "collide_mask", "prop_mask"]:
			cam.set(k, _saved[k])
	_saved = {}
	if DevHooks.has("bells-keys"):
		print("[bells] let go: speed %.2f, jump %s, view on Lumi %s" % [m.speed_mult, m.can_jump, cam.target == lumi()])


func _exit_tree() -> void:
	_let_go()


## Left, forward and right pull a rope; back wipes the slate, or asks for the signal from below again.
func _read_keys() -> void:
	var controls: Object = lumi().get("input") as Object
	var free: bool = controls == null or controls.get("enabled") != false
	var fresh: int = -1
	for k: int in 4:
		var on: bool = Input.is_action_pressed(KEYS[k])
		if on and not _held[k] and _leads(k):
			fresh = k
		_held[k] = on
	if fresh < 0 or not free or _moving:
		return
	if fresh < 3:
		_pull(fresh)
	elif _below():
		_wipe()
		_play_tune(0.35)
	elif _rung != "" and _round() >= 0:
		sound("ri_bells_wipe", "sweep", 1.4, -12.0)
		_wipe()


## A stick pushed aslant means the way it is pushed furthest; a key already held down doesn't count.
func _leads(k: int) -> bool:
	for other: int in 4:
		if other != k and not _held[other] and Input.get_action_strength(KEYS[other]) > Input.get_action_strength(KEYS[k]):
			return false
	return true


## Rope k is pulled: it dips, its bell swings and rings, and the stroke stands on the slate.
func _pull(k: int) -> void:
	if _moving:
		return
	if _struck:
		_wipe()
	_tune = -1
	_lit = 0
	_pulls += 1
	_ring(k, 1.0)
	var model: Object = lumi().get("model") as Object
	if model != null and model.has_method("squash"):
		model.call("squash", 0.22)
	_rung += Rules.BELLS[k]
	if _round() < 0:
		_ring_free()
		return
	var code: String = Rules.strokes(step, _wanted())
	_draw_slate()
	if _rung.length() >= code.length():
		_judge(_rung == code)


## Nobody is waiting for a signal any more. But the shaft bell still knows the end of the shift.
func _ring_free() -> void:
	_rung = _rung.right(5)
	if _rung != Rules.strokes(step, Rules.want(step, int(step["count"]) - 1)):
		return
	_rung = ""
	await _wait(1.0)
	if is_inside_tree():
		_ring_great(0.7)


func _ring(k: int, how: float) -> void:
	_dip_v[k] -= 6.0 * how
	_swing_v[k] += (2.7 + 0.35 * k) * how
	_note("ri_bells_" + NAMES[k], NOTE[k], -5.0 + linear_to_db(how))


func _judge(right: bool) -> void:
	_moving = true
	var mine: int = _gen
	if right:
		_wrong = 0
		var k: int = _round()
		state()["up"] = k
		await _wait(0.7)
		if mine == _gen and is_inside_tree():
			_bring_up(k)
		return
	_wrong += 1
	_struck = true
	await _wait(0.55)
	if mine != _gen or not is_inside_tree():
		return
	_draw_slate()
	_bump()
	if _wrong % HINT_AT == 0:
		_draw_board()
		_draw_wall()
		EventBus.toast.emit(tr(str(_round_words()["hint"])), "hint")
	elif _wrong == 1:
		EventBus.toast.emit(tr(str(step["hint"])), "info")


func _wait(s: float) -> void:
	await get_tree().create_timer(s, false).timeout


# --- From below ---------------------------------------------------------------------------------------------

func _play_tune(after: float) -> void:
	_tune = 0
	_lit = 0
	_tune_t = after


## The bells at the shaft's foot hang on the same ropes: each stroke tugs one, and lights its mark.
func _step_tune(delta: float) -> void:
	_tune_t -= delta
	if _tune_t > 0.0:
		return
	var code: String = Rules.strokes(step, _wanted())
	if _tune >= code.length():
		_tune = -1
		if _wrong < HINT_AT:
			_lit = 0  # from memory; after two wrong tries the marks stay
		_draw_slate()
		return
	var k: int = Rules.BELLS.find(code[_tune])
	_ring(k, 0.45)
	_tune += 1
	_lit = _tune
	_tune_t = 0.8 if _tune < code.length() else 1.5
	_draw_slate()


# --- The cage -----------------------------------------------------------------------------------------------

func _set_lift(y: float) -> void:
	_wheel.rotation.z += (y - _lift) / 1.25
	_lift = y
	_cage.position.y = _at(0.0, SHAFT_Z).y + y


## A signal the winder can't use: the cage lifts a little, finds no sense in it, and rests again.
func _bump() -> void:
	sound("ri_bells_winch", "groan", 0.8, -14.0)
	var go: Tween = create_tween()
	go.tween_method(_set_lift, CAGE_DOWN, CAGE_BUMP, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	go.tween_interval(0.25)
	go.tween_method(_set_lift, CAGE_BUMP, CAGE_DOWN, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	go.tween_callback(func() -> void:
		sound("ri_bells_rest", "thud", 0.7, -12.0)
		_moving = false
		_wipe()
		if _below() and _aboard:
			_play_tune(0.6))


func _bring_up(k: int) -> void:
	_moving = true
	var it: Node3D = _loads[k]
	it.visible = true
	it.transform = _in_cage()
	_look_at_shaft()
	sound("ri_bells_winch", "groan", 0.9, -9.0)
	var go: Tween = create_tween()
	go.tween_method(_lift_with.bind(it), CAGE_DOWN, Props.DECK_Y, 3.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	go.parallel().tween_callback(func() -> void:
		sound("ri_bells_ice", "ice_crack", 1.0, -10.0)
		Vfx.burst("puff", _root.to_global(_at(CAGE_X, SHAFT_Z) + Vector3(0, 1.3, 0.4)), Color(0.9, 0.95, 1.0, 0.8), 1.5)).set_delay(1.5)
	go.tween_callback(func() -> void:
		sound("ri_bells_dock", "clunk", 0.8, -6.0)
		Vfx.burst("dust", _root.to_global(_at(CAGE_X, LANDING_Z) + Vector3(0, 1.4, 0.0)), FxPalette.dust(0.4), 0.7)
		_tell_round(k, 0))
	go.tween_interval(1.1)
	go.tween_callback(func() -> void:
		_moving = false
		_let_go()
		_wipe())


func _lift_with(y: float, it: Node3D) -> void:
	_set_lift(y)
	it.position = _cage.position


## The view leaves the boards and goes over to the shaft while the cage comes up.
func _look_at_shaft() -> void:
	if not _aboard or _saved.is_empty() or _cam() == null:
		return
	_eye.global_position = _root.to_global(_at(0.2, LANDING_Z + 1.0) + Vector3(0, 0.9, 0))
	_view_t = 3.0


## E at the landing: the load leaves the cage, down the ramp to its own place.
func _unload() -> void:
	if not _can_unload():
		return
	var k: int = _up()
	_moving = true
	state()["up"] = -1
	finish(k)
	_tell_round(k, 1)
	var it: Node3D = _loads[k]
	var from: Transform3D = _in_cage()
	it.transform = from
	var to: Transform3D = _place_of(k)
	var toe := Vector3(CAGE_X, _at(CAGE_X, LANDING_Z + 2.9).y + 0.1, LANDING_Z + 2.9)
	var go: Tween = create_tween()
	if k == 3:
		sound("ri_bells_winch", "groan", 1.0, -9.0)
		var out := Vector3(BELL_AT.x, from.origin.y + 0.3, to.origin.z + 0.9)
		go.tween_property(it, "position", out, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		go.tween_property(it, "position", to.origin, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		go.tween_interval(0.5)
		go.tween_callback(_ring_great.bind(1.0))
	else:
		sound("ri_bells_slide", "whoosh", 0.6, -12.0)
		var sill := Vector3(CAGE_X, from.origin.y + 0.05, LANDING_Z + 0.1)
		var lean := Basis(Vector3.RIGHT, 0.46)
		go.tween_property(it, "position", sill, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		go.tween_property(it, "basis", lean, 0.2)
		go.parallel().tween_property(it, "position", toe, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		go.parallel().tween_property(it, "basis", Basis(), 0.25).set_delay(0.85)
		go.tween_method(func(t: float) -> void:
			it.transform = Transform3D(Basis(), toe).interpolate_with(to, t)
			it.position.y += sin(t * PI) * 0.35, 0.0, 1.0, 1.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		go.tween_callback(func() -> void:
			sound("ri_bells_set", "thud", 0.9, -8.0)
			Vfx.burst("dust", it.global_position, FxPalette.dust(0.4), 0.9)
			_after(k, true))
	go.tween_method(_set_lift, Props.DECK_Y, CAGE_DOWN, 2.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	go.parallel().tween_callback(func() -> void:
		_moving = false
		_draw_board()
		_draw_wall()
		_wipe()
		if k == 1:
			_light_lamps())


func _light_lamps() -> void:
	var go: Tween = create_tween()
	for l: Node3D in _lamps:
		go.tween_callback(func() -> void:
			l.visible = true
			sound("ri_bells_lamp", "ding", 0.8, -14.0)
			l.create_tween().tween_property(l, "scale", Vector3.ONE, 0.35).from(Vector3.ONE * 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
		go.tween_interval(0.45)


func _ring_great(how: float) -> void:
	_swing_v[3] += 1.5 * how
	_note("ri_bells_great", 0.5, -4.0 + linear_to_db(how), _great.global_position)


# --- Every frame ---------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_instance_valid(_root) or _loads.size() < 4 or not is_instance_valid(lumi()):
		return
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.4
		_look_round()
	if not _near:
		return
	if _aboard:
		if world.get("launching") == true or lumi().global_position.distance_to(_stand.global_position) > 5.0:
			_let_go()
		elif _motor() != null:
			_read_keys()
	if _tune >= 0:
		_step_tune(delta)
	if _view_t > 0.0:
		_turn_view(delta)
	_sway(minf(delta, 0.05))


## Coming home to the base: the shaft bell says so, once.
func _look_round() -> void:
	if not is_instance_valid(base()):
		_near = false  # the yard was put away before the job was: nothing here to hear or to hold
		return
	var d: float = lumi().global_position.distance_to(_root.to_global(_at(0.0, SHAFT_Z)))
	_near = d < FAR_M
	if d > FAR_M + 20.0:
		_away = true
	elif d < HOME_M and _away and not world.get("launching") == true:
		_away = false
		if all_done():
			_ring_great(0.5)


func _turn_view(delta: float) -> void:
	_view_t -= delta
	var cam: SphereCam = _cam()
	if cam == null or not _aboard or cam.target != _eye:
		return
	var up: Vector3 = cam.frame.y
	var to: Vector3 = (-_house.global_basis.z).slide(up).normalized()
	if _moving:
		to = (_root.global_basis * LIFT_LOOK).slide(up).normalized()
	var soft: float = 1.0 - exp(-4.0 * delta)
	cam.add_yaw((-cam.frame.z).signed_angle_to(to, up) * soft)
	cam.pitch = lerpf(cam.pitch, -0.12, soft)
	cam.distance = lerpf(cam.distance, LIFT_VIEW_M if _moving else VIEW_M, soft)


## Bells and ropes are pendulums and springs of their own; still ones cost nothing.
func _sway(delta: float) -> void:
	for k: int in 4:
		if absf(_swing[k]) + absf(_swing_v[k]) < 0.002:
			continue
		var fast: float = 4.6 + 0.7 * k if k < 3 else 3.2
		_swing_v[k] += (-fast * fast * _swing[k] - (0.9 if k < 3 else 0.5) * _swing_v[k]) * delta
		_swing[k] += _swing_v[k] * delta
		var bell: Node3D = _bells[k] if k < 3 else _great
		bell.rotation.x = _swing[k]
		(bell.get_node("Clapper") as Node3D).rotation.x = clampf(-_swing_v[k] * 0.16, -0.45, 0.45)
	for k: int in 3:
		if absf(_dip[k]) + absf(_dip_v[k]) < 0.002:
			continue
		_dip_v[k] += (-95.0 * _dip[k] - 8.5 * _dip_v[k]) * delta
		_dip[k] += _dip_v[k] * delta
		_ropes[k].position.y = _dip[k]
		_ropes[k].rotation.x = _dip[k] * 0.07


# --- The note --------------------------------------------------------------------------------------------------

const OWN_NOTE := "ri_bells_own_note"


## A recording under the bell's name if there is one, else the note made here, at the bell's pitch.
func _note(id: String, pitch: float, db: float, at: Variant = null) -> void:
	var name_: String = id if Audio.has_sound(id) else OWN_NOTE
	var p: float = 1.0 if Audio.has_sound(id) else pitch
	if at is Vector3:
		Audio.play_at(name_, at, p, db, 0.0)
	else:
		Audio.play(name_, p, db, 0.0)


## No recording yet: a cast bell's note, put together over some frames, once a game.
func _make_notes() -> void:
	if Audio.has_sound(OWN_NOTE) or Audio.has_sound("ri_bells_mid"):
		return
	var n: int = int(Props.RATE * Props.NOTE_S)
	var b := PackedFloat32Array()
	b.resize(n)
	const CHUNK := 5000
	for k: int in Props.PARTIALS.size():
		for from: int in range(0, n, CHUNK):
			b = Props.partial(b, k, from, from + CHUNK)
			if from % (CHUNK * 2) == 0:
				await get_tree().process_frame
				if not is_inside_tree():
					return
	var data := PackedByteArray()
	data.resize(n * 2)
	for from: int in range(0, n, CHUNK * 2):
		data = Props.pcm(b, data, from, from + CHUNK * 2)
		await get_tree().process_frame
		if not is_inside_tree():
			return
	Audio.override(OWN_NOTE, [Props.wav(data)])


# --- The card ---------------------------------------------------------------------------------------------------

func focus() -> Dictionary:
	if not is_instance_valid(_root) or _loads.size() < 4 or _round() < 0:
		return {}
	if _up() >= 0:
		return {"pos": _door.global_position, "text": tr(str(_round_words()["title"]))}
	if not _aboard:
		return {"pos": _stand.global_position, "text": says(str(step["text"]))}
	var line: String = str(_round_words()["text"])
	if _round() == 0 and _pulls < 3:
		line = str(step["desc"])
	return {"pos": _stand.global_position, "text": tr(line)}


## The test player rings one right stroke a turn, as the keys would.
func use_focus() -> void:
	if _round() < 0 or _moving:
		return
	if _up() >= 0:
		_unload()
	elif not _aboard:
		_use_ropes()
	else:
		if _struck:
			_wipe()
		var code: String = Rules.strokes(step, _wanted())
		var k: int = Rules.BELLS.find(code[_rung.length()])
		if DevHooks.has("bells-keys") and _motor() != null:
			_press_keys(k)
		else:
			_pull(k)


## Dev (--bells-keys, with --rime-jobs): the same with real key presses. Before the first stroke of a
## round: Lumi stays where he stands, and back wipes a wrong stroke off the slate.
func _press_keys(k: int) -> void:
	var from: Vector3 = lumi().global_position
	if _rung == "" and _round() == 0 and _wrong < HINT_AT:
		for n: int in 3:
			await _tap("move_right")
		await _wait(1.6)
		print("[bells] keys: a wrong signal: %d wrong, crossed out %s, cage at %.2f %s" % [_wrong, _struck, _lift, "ok" if _struck and _moving and _aboard else "FAIL"])
		return
	if _rung == "" and not _below():
		await _tap(KEYS[(k + 1) % 3])
		var one: String = _rung
		await _tap("move_back")
		print("[bells] keys: a stroke '%s', then back: '%s' %s" % [one, _rung, "ok" if one.length() == 1 and _rung == "" else "FAIL"])
	var had: int = _rung.length()
	await _tap(KEYS[k])
	print("[bells] keys: %s, %d strokes, moved %.2f m %s" % [KEYS[k], _rung.length(), lumi().global_position.distance_to(from), "ok" if _rung.length() == had + 1 else "FAIL"])


func _tap(action: String) -> void:
	Input.action_press(action)
	await _wait(0.1)
	Input.action_release(action)
	await _wait(0.1)


# --- Pictures ----------------------------------------------------------------------------------------------------

func _shot_from(at: Vector3, look: Vector3) -> Dictionary:
	return {"eye": _root.to_global(at), "look": _root.to_global(look)}


func stage_shots() -> Array:
	var h: Transform3D = _house.transform
	var ropes: Dictionary = _shot_from(h * Vector3(0, 3.2, 6.6), h * Vector3(0, 2.35, 0.5))
	var out: Array = [
		{"name": "ropes", "set": _show_round.bind(0)}.merged(ropes),
		{"name": "third", "set": _show_round.bind(2)}.merged(ropes),
		{"name": "home", "set": _show_round.bind(3)}.merged(ropes),
		{"name": "yard", "set": _show_round.bind(0)}.merged(_shot_from(Vector3(-1.0, 4.4, -5.0), Vector3(-1.5, 3.0, -20.0))),
		{"name": "rise", "set": _show_rise}.merged(_shot_from(_at(0.2, LANDING_Z + 1.0) + Vector3(-3.0, 3.1, 8.4), _at(0.2, LANDING_Z + 1.0) + Vector3(0, 2.0, 0))),
		{"name": "loads", "set": _show_up.bind(1)}.merged(_shot_from(Vector3(3.6, 3.6, -11.5), Vector3(1.2, 1.7, -20.0))),
		{"name": "bell_up", "set": _show_up.bind(3)}.merged(_shot_from(Vector3(3.6, 3.6, -11.5), Vector3(1.2, 1.7, -20.0))),
		{"name": "done", "set": _show_done}.merged(_shot_from(Vector3(3.5, 4.4, -7.0), Vector3(-0.6, 3.2, -20.0))),
		{"name": "night", "set": _show_done, "night": true}.merged(_shot_from(Vector3(-0.5, 4.2, -8.0), Vector3(-2.2, 2.9, -19.5)))]
	return out


func _show(n: int, up: int) -> void:
	_gen += 1
	state()["done"] = range(n)
	state()["up"] = up
	_wrong = 0
	_moving = false
	_aboard = false
	_tune = -1
	_lit = 0
	await lay_out()
	var l: Node3D = lumi()
	l.global_transform = stand(floor_under(_stand.global_position), _house.global_position)
	l.rotate_object_local(Vector3.UP, PI)


func _show_round(k: int) -> void:
	await _show(k, -1)
	if k == 2:
		for s: String in ["S", "S", "M", "M"]:
			_rung += s
	if k == 3:
		_tune = 3
		_tune_t = 100.0
		_lit = 3
	_draw_slate()
	_dip_v[k % 3] = -6.0
	_swing_v[k % 3] = 2.6


func _show_rise() -> void:
	await _show(0, 0)
	_set_lift(0.5)
	_loads[0].position = _cage.position


func _show_up(k: int) -> void:
	await _show(k, k)
	lumi().global_transform = stand(floor_under(_door.global_position), _root.to_global(_at(CAGE_X, SHAFT_Z)))
	lumi().rotate_object_local(Vector3.UP, PI)


func _show_done() -> void:
	await _show(4, -1)

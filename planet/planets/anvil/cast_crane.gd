extends Node3D
## The gantry crane of the casting yard (home_light.gd). Lumi rides its cab: the walking keys move the
## bridge and the trolley, hold E lowers the magnet, let go raises it. The magnet takes what it touches
## and lets go over the target; only Lumi's hands say where. Used twice for a ring: the crates into the
## furnace, and the finished ring over to the mast, which winds it up and over with its own line.
##   setup(yard, seat, props)   the crane stands in the yard's frame (rails along X, trolley along Z)
##   begin(job)                 {"crates": [{"id", "sign", "good", "at"?, "metal"?}], "need": [..], "to": ..}
##                              or {"lift": Node3D, "to": "mast", "seat": "Ring0"} (the ring stays where
##                              it is in the tree). "to": "furnace", "mast", a Node3D or a yard Vector3.
##                              need: ids or signs, or {id or sign: count}; empty = every good crate
##   tick(delta)                while Lumi sits there. Left alone it comes to rest by itself
##   view()                     what machine_seat.gd wants to know to sit him down (sit(crane, crane.view()))
##   to_state(), from_state(d)  after begin() of the same job
## No physics: steps of 1/60 s by hand, however long the frame was. Nothing can be dropped or lost.

signal finished
signal took(id: String)        # the magnet has a crate (or "lift")
signal went_back(id: String)   # not one we need: it is on its way home
signal delivered(id: String)

const STEP: float = 1.0 / 60.0
const REST_S: float = 30.0
const SPEED: float = 3.6            # m/s over the yard
const ACCEL: float = 3.0            # m/s²: it gathers way and runs out, it does not snap
const BRAKE: float = 4.2
const DOWN: float = 3.2             # m/s of the hook
const UP: float = 3.6
const HOOK_ACCEL: float = 6.0
const SWING_W: float = 2.7          # rad/s of the hook's swing (2.3 s to and fro)
const SWING_DAMP: float = 0.24      # share of critical: about three swings and it hangs still
const SWING_PULL: float = 0.75     # how much of the trolley's push the hook feels: less than a real one
const SWING_MAX: float = 0.6        # m
const RANGE := Rect2(-17.2, -7.2, 30.4, 14.4)  # cast_props.gd BRIDGE_X, TROLLEY_Z
const HOOK_UP: float = 8.6          # the hook's point over the ground (cast_props.gd HOOK_Y)
const ROPE_TOP: float = 10.05
const MAGNET_M: float = 1.15        # the magnet's face under the hook's point
const GRAB_R: float = 1.0           # m off a crate's middle that the magnet still takes it
const DROP_R: float = 1.7
const HELP_R: float = 2.1           # lowering this near, the trolley comes the rest of the way by itself
const HOME_S: float = 1.1
const SINK_S: float = 0.9
const WIND_SPEED: float = 2.6       # m/s of the mast's own line
const START := Vector2(-17.0, 0.0)  # where it is parked: out of everybody's picture
const PARK_AFTER_S: float = 1.5
const RACKS: Array[Vector3] = [Vector3(-14.0, 0, -4.6), Vector3(-14.0, 0, 4.6)]
const SLOTS: Array[Vector3] = [Vector3(-11, 0.225, -4.6), Vector3(-13, 0.225, 4.6), Vector3(-15, 0.225, -4.6), Vector3(-11, 0.225, 4.6),
		Vector3(-13, 0.225, -4.6), Vector3(-15, 0.225, 4.6), Vector3(-17, 0.225, -4.6), Vector3(-17, 0.225, 4.6)]
const FURNACE := Vector3(-3.0, 5.55, -4.0)
const HAND_OVER := Vector3(13.0, 0.1, 4.8)  # beside the mast, clear of all its rings: the derrick takes over
const DERRICK := Vector3(18.9, 0.0, 5.6)    # as far from HAND_OVER as from the mast: its boom only turns
const BOOM_Y: float = 18.9
const OVER_M: float = 1.0           # the ring goes this far over the mast's head
const HITCH_S: float = 2.2          # the derrick's line comes down and takes hold
const BOOM_RATE: float = 0.5        # rad/s when it swings back empty
const AWAY_X: float = -4.0          # and there it stands behind the picture while the ring is set
const CLEAR_M: float = 2.4          # the bridge backs off this far past the ring before that goes up
const VIEW_M: float = 15.0
const VIEW_LIFT_M: float = 15.5

var yard: Node3D
var seat: Node
var job: Dictionary = {}
var active: bool = false
var pos: Vector2 = START            # the trolley over the yard: x, z
var vel := Vector2.ZERO
var sway := Vector2.ZERO            # the hook off the trolley's plumb line
var drop: float = 0.0               # m of rope out, 0 = up
var crates: Array[Dictionary] = []  # {id, sign, good, home, node, h, state: home | held | back | sink | sent, t, from}
var held: int = -1                  # index in crates
var lift: Node3D
var lift_state: String = ""         # "" | wait | held | wind | done
var seat_node: Node3D               # where the ring belongs on the mast

var _sway_v := Vector2.ZERO
var _drop_v: float = 0.0
var _spent: bool = false            # E has done its work: it counts again once it was let go
var _grip := Vector3.ZERO           # the load off the magnet's middle, easing to nothing
var _turned := Basis()              # how the load lay when it was taken
var _need: Array = []               # [key, count] pairs
var _target: Variant = null         # Node3D or a yard Vector3
var _to: String = ""
var _wind: float = 0.0              # m along the way onto the mast
var _wind_v: float = 0.0
var _hitch: float = 0.0             # the derrick's line on its way down to the ring, 0..1
var _way: PackedVector3Array = []
var _bends: PackedFloat32Array = []
var _derrick: Node3D
var _boom: Node3D
var _boom_to: float = 0.0
var _line_n: Node3D
var _shackle: Node3D
var _lift_r: float = 1.5
var _lift_h: float = 0.4
var _lift_from := Transform3D()
var _told: float = 0.0              # s that the kind word still stands
var _word: String = ""
var _idle: int = 99                 # frames since the last tick
var _rest_s: float = 0.0            # s since anything happened here: after REST_S it costs nothing
var _looks: float = -1.0
var _model: Node3D
var _bridge: Node3D
var _trolley: Node3D
var _hook: Node3D
var _magnet: Node3D
var _top: float = HOOK_UP - MAGNET_M  # what hangs on the hook, over the ground with the hook up
var _parked: float = 0.0
var _eye: Node3D
var _spot: Node3D
var _motor_at := Vector3.ZERO
var _motor_k: float = 0.0
var _sling: Array[MeshInstance3D] = []
var _props: GDScript


# --- Shared with the furnace and the ladle ------------------------------------------------------------

## The box round everything drawn under `root`, in its own frame (hidden parts count).
static func box_of(root: Node3D) -> AABB:
	var out := AABB()
	var first: bool = true
	var todo: Array = [[root, Transform3D()]]
	while not todo.is_empty():
		var e: Array = todo.pop_back()
		var n: Node = e[0]
		var xf: Transform3D = e[1]
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var b: AABB = xf * (n as MeshInstance3D).mesh.get_aabb()
			out = b if first else out.merge(b)
			first = false
		for c: Node in n.get_children():
			if c is Node3D:
				todo.append([c, xf * (c as Node3D).transform])
	return out


## The transform of `n` in the frame of `root`, also while neither is in a scene.
static func within(root: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D()
	var at: Node = n
	while at != root and at is Node3D:
		xf = (at as Node3D).transform * xf
		at = at.get_parent()
	return xf


# --- The job -----------------------------------------------------------------------------------------

func setup(p_yard: Node3D, p_seat: Node, props: GDScript) -> void:
	yard = p_yard
	seat = p_seat
	_props = props
	if get_parent() == null:
		yard.add_child(self)
	_model = props.call("crane")
	add_child(_model)
	_bridge = _model.get_node("Bridge")
	_trolley = _model.get_node("Bridge/Trolley")
	_hook = _model.get_node("Bridge/Trolley/Hook")
	_magnet = props.call("magnet")
	_hook.add_child(_magnet)
	for at: Vector3 in RACKS:
		var rack: Node3D = props.call("rack")
		rack.position = at
		add_child(rack)
	_build_derrick()
	_spot = props.call("land_mark")
	add_child(_spot)
	_eye = Node3D.new()
	_eye.name = "Eye"
	add_child(_eye)
	_eye.position = _eye_goal()
	_show()


func begin(p_job: Dictionary) -> void:
	job = p_job
	for c: Dictionary in crates:
		if str(c["state"]) != "sent" or str(_to) == "furnace":
			(c["node"] as Node3D).queue_free()
	crates.clear()
	held = -1
	_spent = true
	_told = 0.0
	_to = str(job.get("to")) if job.get("to") is String else ""
	_target = job.get("to")
	_looks = -1.0
	_parked = 0.0
	lift = job.get("lift") as Node3D
	lift_state = "wait" if lift != null else ""
	_magnet.visible = lift == null
	_top = HOOK_UP - (MAGNET_M if lift == null else 0.05)
	if lift != null:
		_begin_lift()
	else:
		_begin_crates()
	if _to == "furnace":
		var mouth: Node = yard.find_child("Mouth", true, false)
		_target = mouth if mouth is Node3D else FURNACE
	active = true
	_rest_s = 0.0
	_show()


func _begin_crates() -> void:
	for i: int in (job.get("crates", []) as Array).size():
		var c: Dictionary = (job["crates"] as Array)[i]
		var sign_: String = str(c.get("sign", ""))
		var node: Node3D = _props.call("crate", str(c.get("metal", sign_)), sign_)
		add_child(node)
		var at: Variant = c.get("at", SLOTS[i % SLOTS.size()])
		node.position = at
		var box: AABB = box_of(node)
		crates.append({"id": str(c.get("id", i)), "sign": sign_, "good": bool(c.get("good", true)), "home": node.position, "node": node,
				"h": box.end.y if box.size.y > 0.05 else 1.1, "state": "home", "t": 0.0, "from": node.position})
	_need = []
	var asked: Variant = job.get("need", [])
	if asked is Dictionary:
		for key: String in asked:
			_need.append([key, int(asked[key])])
	else:
		for e: Variant in asked:
			if e is Array:
				_need.append([str(e[0]), int(e[1])])
			elif e is Dictionary:
				_need.append([str((e as Dictionary).get("sign", (e as Dictionary).get("id"))), int((e as Dictionary).get("count", 1))])
			else:
				var had: bool = false
				for n: Array in _need:
					if n[0] == str(e):
						n[1] = int(n[1]) + 1
						had = true
				if not had:
					_need.append([str(e), 1])
	if _need.is_empty():
		for c: Dictionary in crates:
			if c["good"]:
				_need.append([c["id"], 1])
	# Never more than stand in the yard: a list that asks too much could not be finished.
	for n: Array in _need:
		var there: int = 0
		for c: Dictionary in crates:
			if c["good"] and _is(c, n[0]):
				there += 1
		n[1] = mini(int(n[1]), there)


func _begin_lift() -> void:
	_lift_from = _pose(lift)
	var box: AABB = box_of(lift)
	_lift_r = maxf(0.4, maxf(box.size.x, box.size.z) * 0.5 - 0.12)
	_lift_h = maxf(0.1, box.end.y)
	_wind = 0.0
	_hitch = 0.0
	_way = PackedVector3Array()
	seat_node = null
	if _to == "mast":
		seat_node = yard.find_child(str(job.get("seat", "Ring0")), true, false) as Node3D
		_target = HAND_OVER - Vector3(0, minf(0.0, box.position.y), 0)  # it lies on the slab, not in it
	_build_sling(_lift_r)


func progress() -> float:
	if lift_state != "":
		match lift_state:
			"held":
				return 0.35
			"wind":
				return 0.5 + 0.5 * (_wind / maxf(0.1, _way_m()))
			"done":
				return 1.0
		return 0.0
	var want: int = 0
	var got: int = 0
	for n: Array in _need:
		want += int(n[1])
		got += mini(int(n[1]), _got(n[0]))
	return float(got) / float(want) if want > 0 else 1.0


## Where to go now, in the world.
func mark() -> Vector3:
	return _world(_goal())


func view() -> Dictionary:
	return {"at": _model.get_node("Bridge/Seat"), "look": _eye, "distance": VIEW_M, "pitch": -0.52, "fwd": yard.global_basis.x, "keys": _keys()}


func _goal() -> Vector3:
	if lift_state == "wait":
		return _lift_from.origin
	if lift_state in ["wind", "done"]:
		return _way_at(_wind)
	if held >= 0 or lift_state == "held":
		return _target_at()
	var i: int = _next()
	return crates[i]["home"] if i >= 0 else _target_at()


func _target_at() -> Vector3:
	if _target is Node3D and is_instance_valid(_target):
		return _local((_target as Node3D).global_position)
	return _target if _target is Vector3 else FURNACE


## The nearest crate that is still needed; -1 when there is none.
func _next() -> int:
	var best: int = -1
	for i: int in crates.size():
		if str(crates[i]["state"]) == "home" and _wanted(crates[i]):
			if best < 0 or _flat(crates[i]["home"]).distance_to(pos) < _flat(crates[best]["home"]).distance_to(pos):
				best = i
	return best


static func _is(c: Dictionary, key: String) -> bool:
	return str(c["id"]) == key or str(c["sign"]) == key


func _got(key: String) -> int:
	var n: int = 0
	for c: Dictionary in crates:
		if str(c["state"]) in ["sink", "sent"] and _is(c, key):
			n += 1
	return n


func _wanted(c: Dictionary) -> bool:
	if not bool(c["good"]):
		return false
	for n: Array in _need:
		if _is(c, n[0]) and _got(n[0]) < int(n[1]):
			return true
	return false


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _local(p: Vector3) -> Vector3:
	return global_transform.affine_inverse() * p if is_inside_tree() else p


func _world(p: Vector3) -> Vector3:
	return global_transform * p if is_inside_tree() else p


func _pose(n: Node3D) -> Transform3D:
	return global_transform.affine_inverse() * n.global_transform if n.is_inside_tree() else n.transform


# --- The play ----------------------------------------------------------------------------------------

func tick(delta: float) -> void:
	_idle = 0
	_rest_s = 0.0
	var ax: Vector2 = seat.call("axis")
	var down: bool = bool(seat.call("held", "interact"))
	_run(delta, _steer(ax), down)
	seat.call("set_keys", _keys() + [["drop", tr("Step off")]])
	seat.call("say", _line())
	_look()


## Nobody at the controls: the hook goes up, the swing dies away, what was on its way arrives.
func _process(delta: float) -> void:
	_idle += 1
	_rest_s += delta
	if _idle == 12:
		_motor(delta, false)
	if _idle <= 12 or _model == null or _rest_s > REST_S:
		return
	# Its work is done: it rolls home, out of the way of the next machine's picture.
	var home := Vector2.ZERO
	if not active:
		_parked += delta
		if _parked > PARK_AFTER_S and drop < 0.5:
			home = ((START - pos) * 0.5).limit_length(0.8)
	_run(delta, home if home.length() > 0.02 else Vector2.ZERO, false)


func _run(delta: float, go: Vector2, down: bool) -> void:
	var left: float = clampf(delta, 0.0, 4.0)
	while left > 0.0001:
		var h: float = minf(STEP, left)
		left -= h
		_sim(h, go, down)
	_show()
	if _idle <= 12:
		_motor(delta, true)


## The motor runs while the player moves the bridge or the hook, and coasts down after.
func _motor(delta: float, manned: bool) -> void:
	var at := Vector3(pos.x, drop, pos.y)
	var ms: float = at.distance_to(_motor_at) / maxf(delta, 0.001) if manned else 0.0
	_motor_at = at
	if manned:
		_motor_k = move_toward(_motor_k, clampf(ms * 1.5, 0.0, 1.0), delta * 3.0)
	else:
		_motor_k = 0.0
	Audio.loop("an_light_crane", 0.6 * _motor_k)


func _exit_tree() -> void:
	Audio.loop("an_light_crane", 0.0)


## The walking keys, read in the view the player sees, as a direction over the yard (x, z).
func _steer(ax: Vector2) -> Vector2:
	var a: Array[Vector2] = _view_axes()
	return (a[0] * ax.x + a[1] * ax.y).limit_length(1.0)


## Right and ahead of the picture, over the yard. Without a camera: as view() starts, along +X.
func _view_axes() -> Array[Vector2]:
	var ahead := Vector2(1, 0)
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam != null:
		var f: Vector3 = global_basis.inverse() * -cam.global_basis.z
		if Vector2(f.x, f.z).length() > 0.05:
			ahead = Vector2(f.x, f.z).normalized()
	return [Vector2(-ahead.y, ahead.x), ahead]


func _loaded() -> bool:
	return held >= 0 or lift_state == "held"


func _hook_flat() -> Vector2:
	return pos + sway


func _sim(h: float, go: Vector2, down: bool) -> void:
	_told = maxf(0.0, _told - h)
	if not down:
		_spent = false
	if lift_state == "wind":
		_sim_wind(h, down)
		down = false
		go = Vector2(clampf((AWAY_X - pos.x) * 0.5, -1.0, 0.0), 0.0)
	var lower: bool = down and not _spent and active
	# The trolley. With the hook down it creeps, so that a load can be set down finely.
	var want: Vector2 = go * SPEED * lerpf(1.0, 0.3, clampf(drop / maxf(1.0, _top * 0.6), 0.0, 1.0))
	if lower and go.length() < 0.15:
		var near: Variant = _near_spot()
		if near is Vector2:
			want = (((near as Vector2) - pos) * 2.2).limit_length(1.3)
	var was: Vector2 = vel
	vel = vel.move_toward(want, (ACCEL if want.length() > vel.length() else BRAKE) * h)
	pos += vel * h
	var kept: Vector2 = pos.clamp(RANGE.position, RANGE.end)
	if kept.x != pos.x:
		vel.x = 0.0
	if kept.y != pos.y:
		vel.y = 0.0
	pos = kept
	# The hook hangs behind the trolley's push and swings out.
	var push: Vector2 = (vel - was) / h
	_sway_v += (-push * SWING_PULL - sway * SWING_W * SWING_W - _sway_v * 2.0 * SWING_DAMP * SWING_W) * h
	sway += _sway_v * h
	if sway.length() > SWING_MAX:
		sway = sway.normalized() * SWING_MAX
		_sway_v = _sway_v.slide(sway.normalized())
	# The rope, softly onto whatever is below.
	var room: float = _low() - drop
	var rope_want: float = -minf(UP, 0.4 + drop * 2.5) if drop > 0.0 else 0.0
	if lower:
		rope_want = minf(DOWN, 0.35 + maxf(0.0, room) * 2.0) if room > 0.0 else 0.0
	_drop_v = move_toward(_drop_v, rope_want, HOOK_ACCEL * h * (2.0 if signf(rope_want) != signf(_drop_v) else 1.0))
	drop += _drop_v * h
	if drop < 0.0:
		drop = 0.0
		_drop_v = 0.0
	if lower and drop >= _low() - 0.01:
		drop = maxf(0.0, _low())
		_drop_v = 0.0
		_touch()
	_boom_to = _boom_at(_way_at(_wind)) if lift_state in ["wind", "done"] else rotate_toward(_boom_to, _boom_at(HAND_OVER), BOOM_RATE * h)
	_grip = _grip.lerp(Vector3.ZERO, 1.0 - exp(-4.0 * h))
	_sim_crates(h)


## How far the rope may run out: to what stands under the magnet, or until the load does.
func _low() -> float:
	var at: Vector2 = _hook_flat()
	if _loaded():
		var tall: float = _lift_h + _sling_m() if lift_state == "held" else float(crates[held]["h"])
		if _flat(_target_at()).distance_to(at) < DROP_R:
			return _top - tall - maxf(0.0, _target_at().y) - 0.05
		return minf(_top * 0.3, _top - tall - 1.0)
	if lift_state == "wait" and _flat(_lift_from.origin).distance_to(at) < GRAB_R:
		return _top - _lift_from.origin.y - _lift_h - _sling_m()
	var i: int = _under(at, GRAB_R)
	if i >= 0:
		return _top - (crates[i]["home"] as Vector3).y - float(crates[i]["h"])
	return _top - 0.35


func _under(at: Vector2, r: float) -> int:
	var best: int = -1
	for i: int in crates.size():
		var d: float = _flat(crates[i]["home"]).distance_to(at)
		if str(crates[i]["state"]) == "home" and d < r and (best < 0 or d < _flat(crates[best]["home"]).distance_to(at)):
			best = i
	return best


## What the trolley helps to find once the player lowers: null when nothing is near.
func _near_spot() -> Variant:
	var spot: Variant = null
	if _loaded():
		spot = _flat(_target_at())
	elif lift_state == "wait":
		spot = _flat(_lift_from.origin)
	else:
		var i: int = _under(pos, HELP_R)
		if i >= 0:
			spot = _flat(crates[i]["home"])
	return spot if spot is Vector2 and (spot as Vector2).distance_to(pos) < HELP_R else null


func _touch() -> void:
	var at: Vector2 = _hook_flat()
	if _loaded():
		if _flat(_target_at()).distance_to(at) < DROP_R:
			_let_go()
		return
	if lift_state == "wait":
		if _flat(_lift_from.origin).distance_to(at) < GRAB_R:
			lift_state = "held"
			_hold(_lift_from, _top - drop - _sling_m() - _lift_h)
			_sound("an_light_hook", 1.0)
			took.emit("lift")
		return
	var i: int = _under(at, GRAB_R)
	if i < 0:
		return
	held = i
	crates[i]["state"] = "held"
	_hold(Transform3D((crates[i]["node"] as Node3D).basis, crates[i]["home"]), _top - drop - float(crates[i]["h"]))
	_sound("an_light_hook", 1.0)
	took.emit(str(crates[i]["id"]))


func _hold(was: Transform3D, y: float) -> void:
	_turned = was.basis
	_grip = was.origin - Vector3(_hook_flat().x, y, _hook_flat().y)
	_spent = true
	_told = 0.0


func _let_go() -> void:
	_spent = true
	if lift_state == "held":
		_start_wind()
		return
	var c: Dictionary = crates[held]
	held = -1
	c["from"] = (c["node"] as Node3D).position
	c["t"] = 0.0
	c["state"] = "sink"
	_sound("an_light_ring_set", 1.0)
	delivered.emit(str(c["id"]))
	_check()


func _check() -> void:
	if active and progress() >= 0.999:
		active = false
		finished.emit()


func _sim_crates(h: float) -> void:
	# A crate nobody asked for: the magnet lifts it a hand's breadth, thinks better of it and lets go.
	if held >= 0 and not _wanted(crates[held]) and drop < _top - float(crates[held]["h"]) - (crates[held]["home"] as Vector3).y - 0.45:
		var c: Dictionary = crates[held]
		held = -1
		c["state"] = "back"
		c["t"] = 0.0
		c["from"] = (c["node"] as Node3D).position
		_word = tr("~ We have enough of that one. It goes back.") if bool(c["good"]) else tr("~ Not for this ring. It goes back to its place.")
		_told = 4.0
		_sound("an_light_chain", 1.0)
		went_back.emit(str(c["id"]))
	for c: Dictionary in crates:
		if str(c["state"]) == "back":
			c["t"] = float(c["t"]) + h / HOME_S
			if float(c["t"]) >= 1.0:
				c["state"] = "home"
				_sound("an_light_ring_set", 1.1)
		elif str(c["state"]) == "sink":
			c["t"] = float(c["t"]) + h / SINK_S
			if float(c["t"]) >= 1.0:
				c["state"] = "sent"


# --- The derrick by the mast ---------------------------------------------------------------------------

## The ring has to come over the mast's head: up beside it, round with the boom, down onto its own seat.
func _start_wind() -> void:
	lift_state = "wind"
	_make_way(_pose(lift).origin)
	_wind = 0.0
	_wind_v = 0.0
	_hitch = 0.0
	_sound("an_light_hook", 0.9)
	delivered.emit("lift")


func _make_way(from: Vector3) -> void:
	var end: Vector3 = _local(seat_node.global_position) if seat_node != null and seat_node.is_inside_tree() else HAND_OVER
	_way = PackedVector3Array([from])
	_bends = PackedFloat32Array()
	if seat_node != null:
		var over: float = maxf(end.y, _mast_top()) + OVER_M
		var a := Vector2(from.x - DERRICK.x, from.z - DERRICK.z)
		var b := Vector2(end.x - DERRICK.x, end.z - DERRICK.z)
		_bends.append(over - from.y)
		for i: int in 17:
			var t: float = i / 16.0
			var at: Vector2 = a.rotated(a.angle_to(b) * t).normalized() * lerpf(a.length(), b.length(), t)
			_way.append(Vector3(DERRICK.x + at.x, over, DERRICK.z + at.y))
		_bends.append(_way_m())
	_way.append(end)


func _mast_top() -> float:
	var top: Node3D = yard.find_child("LampSeat", true, false) as Node3D
	return _local(top.global_position).y if top != null and top.is_inside_tree() else 15.0


func _clear_x() -> float:
	return HAND_OVER.x - _lift_r - CLEAR_M


func _way_m() -> float:
	var m: float = 0.0
	for i: int in range(1, _way.size()):
		m += _way[i - 1].distance_to(_way[i])
	return m


func _way_at(m: float) -> Vector3:
	for i: int in range(1, _way.size()):
		var l: float = _way[i - 1].distance_to(_way[i])
		if m <= l:
			return _way[i - 1].lerp(_way[i], m / maxf(0.001, l))
		m -= l
	return _way[_way.size() - 1] if not _way.is_empty() else HAND_OVER


func _sim_wind(h: float, down: bool) -> void:
	if _hitch < 1.0:  # first the bridge backs off, then the line comes down where it was
		if pos.x <= _clear_x():
			_hitch = minf(1.0, _hitch + h / HITCH_S)
			if _hitch >= 1.0:
				_sound("an_light_chain", 1.0)
		return
	var left: float = _way_m() - _wind
	# It slows down where the way bends and onto its seat, and needs no hand for the last metre.
	var want: float = minf(WIND_SPEED, 0.22 + left * 1.1) if (down and not _spent) or left < 1.0 else 0.0
	for at: float in _bends:
		want = minf(want, 0.5 + absf(at - _wind) * 1.2)
	_wind_v = move_toward(_wind_v, want, 2.4 * h)
	_wind += _wind_v * h
	if left - _wind_v * h <= 0.004:
		_wind = _way_m()
		_wind_v = 0.0
		lift_state = "done"
		_sound("an_light_ring_set", 0.9)
		_check()


## A guyed steel pole with a boom that turns: what sets the rings on the mast.
func _build_derrick() -> void:
	var kit: GDScript = load("res://planet/planets/anvil/cast_kit.gd")
	_derrick = Node3D.new()
	_derrick.name = "Derrick"
	_derrick.position = DERRICK
	add_child(_derrick)
	var iron: String = "paint:#4a4744"
	var ochre: String = "paint:#a8762c"
	var b: KitMesh.Builder = kit.call("builder", 8301)
	b.cyl("concrete", 0.75, 0.32, KitMesh.xf(Vector3(0, -0.06, 0)), 0.04, 16)
	b.cyl(iron, 0.44, 0.06, KitMesh.xf(Vector3(0, 0.26, 0)), 0.015, 20)
	for k: int in 6:
		var a: float = TAU * k / 6.0
		b.cyl("steel", 0.035, 0.1, KitMesh.xf(Vector3(cos(a) * 0.36, 0.31, sin(a) * 0.36)), 0.008, 6)
		b.rod(iron, Vector3(cos(a) * 0.34, 0.3, sin(a) * 0.34), Vector3(cos(a) * 0.17, 0.95, sin(a) * 0.17), 0.025, 5)
	var line := PackedVector3Array()
	for k: int in 5:  # five lengths of pipe, flanged together
		var y: float = 0.3 + k * 3.8
		var r: float = 0.19 - k * 0.018
		line.append_array([Vector3(r, y, 1), Vector3(r, y + 3.7, 1), Vector3(r + 0.07, y + 3.71, 1), Vector3(r + 0.07, y + 3.8, 1)])
	line.append(Vector3(0.0, 19.3, 1))
	b.add(ochre, KitMesh.lathe(line, 18), Transform3D.IDENTITY)
	b.box("paint:#3f5a48", Vector3(0.5, 0.5, 0.42), KitMesh.xf(Vector3(0, 1.25, 0.36)), 0.04)
	b.cyl("dark_steel", 0.15, 0.56, KitMesh.xf(Vector3(-0.28, 1.72, 0.34), Vector3(0, 0, -90)), 0.02, 14)
	for foot: Vector3 in [Vector3(2.6, 0, 7.6), Vector3(2.6, 0, -6.4)]:  # stays, to the yard's edge
		b.rod("dark_steel", Vector3(0, 19.0, 0), foot + Vector3(0, 0.2, 0), 0.016, 5)
		b.box("concrete", Vector3(0.6, 0.5, 0.6), KitMesh.xf(foot + Vector3(0, 0.05, 0)), 0.04)
	kit.call("commit", b, "Pole", _derrick)
	_boom = Node3D.new()
	_boom.name = "Boom"
	_boom.position.y = BOOM_Y
	_derrick.add_child(_boom)
	var reach: float = Vector2(HAND_OVER.x - DERRICK.x, HAND_OVER.z - DERRICK.z).length()
	b = kit.call("builder", 8302)
	b.cyl(iron, 0.22, 0.34, KitMesh.xf(Vector3(0, -0.2, 0)), 0.03, 18)
	for z: float in [-1.0, 1.0]:  # it points along its own +X
		kit.call("bar", b, ochre, Vector3(-1.5, 0, z * 0.18), Vector3(reach + 0.15, 0, z * 0.07), 0.09, 0.06)
	for k: int in 8:
		var x: float = 0.4 + k * (reach - 0.6) / 7.0
		var half: float = lerpf(0.16, 0.08, k / 7.0)
		kit.call("bar", b, ochre, Vector3(x, 0, -half), Vector3(x, 0, half), 0.05, 0.04)
	b.rod(ochre, Vector3(0, 0, 0), Vector3(0, 1.5, 0), 0.06, 8)
	for x: float in [reach, reach * 0.5, -1.4]:
		b.rod("dark_steel", Vector3(0, 1.46, 0), Vector3(x, 0.04, 0), 0.014, 5)
	b.box("rusty", Vector3(0.6, 0.55, 0.5), KitMesh.xf(Vector3(-1.4, -0.1, 0)), 0.03)
	b.cyl("steel", 0.14, 0.07, KitMesh.xf(Vector3(reach, -0.06, -0.035), Vector3(90, 0, 0)), 0.02, 16)
	kit.call("commit", b, "Jib", _boom)
	_line_n = Node3D.new()
	_line_n.position = Vector3(reach, -0.1, 0)
	_boom.add_child(_line_n)
	b = kit.call("builder", 8303)
	b.rod("dark_steel", Vector3.ZERO, Vector3(0, -1, 0), 0.013, 6)
	kit.call("commit", b, "Line", _line_n)
	_shackle = Node3D.new()
	_boom.add_child(_shackle)
	b = kit.call("builder", 8304)
	b.cyl("steel", 0.09, 0.26, KitMesh.xf(Vector3(0, 0.1, 0)), 0.03, 14)
	b.cyl("dark_steel", 0.05, 0.14, KitMesh.xf(Vector3(0, -0.02, 0)), 0.015, 10)
	kit.call("commit", b, "Weight", _shackle)
	_boom_to = _boom_at(HAND_OVER)
	_show_derrick()


static func _boom_at(p: Vector3) -> float:
	return atan2(-(p.z - DERRICK.z), p.x - DERRICK.x)


func _show_derrick() -> void:
	_boom.rotation.y = _boom_to
	var low: float = BOOM_Y - 2.2
	if lift_state == "wind":
		var apex: float = _way_at(_wind).y + _lift_h + _sling_m()
		low = lerpf(low, apex, smoothstep(0.0, 1.0, _hitch))
	_line_n.scale.y = maxf(0.1, BOOM_Y - 0.1 - low)
	_shackle.position = Vector3(_line_n.position.x, low - BOOM_Y, 0)


# --- What is seen ------------------------------------------------------------------------------------

func _show() -> void:
	_bridge.position.x = pos.x
	_trolley.position.z = pos.y
	var rope: float = ROPE_TOP - _top + drop  # from the drum to what is held
	_props.call("hang", _model, HOOK_UP - drop, Vector2(asin(clampf(sway.x / rope, -0.5, 0.5)), asin(clampf(sway.y / rope, -0.5, 0.5))))
	for c: Dictionary in crates:
		_show_crate(c)
	if lift != null and is_instance_valid(lift):
		_show_lift()
	_show_marks()
	_show_derrick()


## Where the load is whose lifting point is `tall` over its foot: it leans with the rope.
func _load_at(tall: float) -> Transform3D:
	var lean: Basis = _hook.basis.orthonormalized()
	return Transform3D(lean, Vector3(_hook_flat().x, _top - drop, _hook_flat().y) - lean.y * tall + _grip)


func _show_crate(c: Dictionary) -> void:
	var node: Node3D = c["node"]
	match str(c["state"]):
		"home":
			node.transform = Transform3D(Basis(), c["home"])
		"held":
			node.transform = _load_at(float(c["h"]))
		"back":
			var t: float = smoothstep(0.0, 1.0, float(c["t"]))
			node.basis = node.basis.slerp(Basis(), 0.2)
			node.position = (c["from"] as Vector3).lerp(c["home"], t)
		"sink":
			var t: float = float(c["t"])
			node.position = c["from"]
			if _to == "furnace":  # it tips over the lip and goes down into the heat
				node.position += Vector3(0, -1.5 * t * t, 0)
				node.basis = Basis.from_scale(Vector3.ONE * lerpf(1.0, 0.62, t))
		"sent":
			if _to == "furnace":
				node.visible = false
			elif float(c["t"]) >= 1.0:
				node.position = _target_at() if (c["from"] as Vector3) == c["home"] else c["from"]


func _show_lift() -> void:
	_show_sling()
	if lift_state == "wait":
		return
	var held_at: Transform3D = _load_at(_lift_h + _sling_m())
	var at: Vector3 = held_at.origin if lift_state == "held" else _way_at(_wind)
	var b: Basis = held_at.basis * _turned if lift_state == "held" else _turned
	if lift_state != "held" and seat_node != null and seat_node.is_inside_tree():
		b = _turned.orthonormalized().slerp(_pose(seat_node).basis.orthonormalized(), smoothstep(0.0, 1.0, _wind / maxf(0.1, _way_m())))
	var xf := Transform3D(b, at)
	if lift.is_inside_tree():
		lift.global_transform = global_transform * xf
	else:
		lift.transform = xf


## The hook's shadow and the chalk ring round it: on whatever is below, green over what E would take
## and over the place the load is for.
func _show_marks() -> void:
	_spot.visible = active and lift_state != "wind"
	var at: Vector2 = _hook_flat()
	var y: float = 0.0
	var good: bool = false
	if _loaded() or lift_state == "wait":
		var spot: Vector3 = _target_at() if _loaded() else _lift_from.origin
		good = _flat(spot).distance_to(at) < (DROP_R if _loaded() else GRAB_R)
		if good:
			y = maxf(0.0, spot.y) + (0.0 if _loaded() else _lift_h)
	else:
		var i: int = _under(at, GRAB_R)
		good = i >= 0
		if good:
			y = (crates[i]["home"] as Vector3).y + float(crates[i]["h"])
	_spot.position = Vector3(at.x, y + 0.02, at.y)
	_props.call("set_mark", _spot, drop / maxf(1.0, _top), good)


func _sling_m() -> float:
	return clampf(_lift_r * 0.75, 0.8, 1.7)


## Four chains from the magnet's hook to the ring's rim.
func _build_sling(r: float) -> void:
	for m: Variant in _sling:
		if is_instance_valid(m):
			(m as Node).queue_free()
	_sling.clear()
	for i: int in 4:
		var b := KitMesh.Builder.new(31 + i, {}, "restored")
		var top := Vector3(0, _lift_h + _sling_m(), 0)
		var foot: Vector3 = Vector3(cos(PI * 0.5 * i + 0.4), 0, sin(PI * 0.5 * i + 0.4)) * (r - 0.05) + Vector3(0, _lift_h - 0.03, 0)
		b.rod("steel", top, foot, 0.028, 6)
		var m: MeshInstance3D = KitMesh.instance(b, b.state, true)
		m.visible = false
		lift.add_child(m)
		_sling.append(m)


func _show_sling() -> void:
	for m: Variant in _sling:
		if is_instance_valid(m):
			(m as Node3D).visible = lift_state == "held" or (lift_state == "wind" and _hitch >= 1.0)


# --- The view and the words --------------------------------------------------------------------------

func _eye_goal() -> Vector3:
	if lift_state == "wind" or lift_state == "done":
		return _way_at(_wind) + Vector3(0, -1.5, 0)
	var at: Vector2 = _hook_flat()
	var on: Vector2 = (_flat(_goal()) - at).limit_length(8.0) * 0.4 if active else Vector2.ZERO
	return Vector3(at.x + on.x, 1.6, at.y + on.y)


func _look() -> void:
	var goal: Vector3 = _eye_goal()
	_eye.position = _eye.position.lerp(goal, 1.0 - exp(-3.0 * get_process_delta_time())) if is_inside_tree() else goal
	var far: float = VIEW_LIFT_M if lift_state in ["wind", "done"] else VIEW_M
	if far != _looks:
		seat.call("look_at_part", _eye, far)
		_looks = far


func _keys() -> Array:
	if lift_state == "wind":
		return [["interact", tr("Hold: wind it on")]]
	return [["@move", tr("Drive the crane")], ["interact", tr("Hold: lower") if not _loaded() else tr("Hold: set down")]]


func _line() -> String:
	if not active:
		return ""
	if _told > 0.0:
		return _word
	if lift_state == "wind" and _hitch < 1.0:
		return tr("~ The derrick by the mast takes it from here")
	if lift_state == "wind":
		return tr("E   Hold to wind the ring onto the mast") if job.get("seat", "Ring0") != "LampSeat" else tr("E   Hold to wind the lamp onto the mast")
	var at: Vector2 = _hook_flat()
	if _loaded():
		if held >= 0 and not _wanted(crates[held]):
			return ""
		if _flat(_target_at()).distance_to(at) < HELP_R:
			return tr("E   Hold to set it down")
		if _to == "furnace":
			return tr("~ Bring it over the furnace")
		return tr("~ Bring it to the mast") if _to == "mast" else tr("~ Bring it to its place")
	if lift_state == "wait":
		return tr("E   Hold to lower the hook") if _flat(_lift_from.origin).distance_to(at) < HELP_R else tr("~ Drive the hook over the casting")
	if _under(at, HELP_R) >= 0:
		return tr("E   Hold to lower the magnet")
	return tr("~ Drive the magnet over a crate")


func _sound(what: String, pitch: float) -> void:
	if is_inside_tree():
		Audio.play_machine(what, _hook, pitch)


# --- The test player ---------------------------------------------------------------------------------

func bot(_delta: float) -> void:
	seat.set("bot_axis", Vector2.ZERO)
	if not active:
		return
	if lift_state == "wind":
		if not _spent:
			seat.call("bot_press", "interact")
		return
	var d: Vector2 = _flat(_goal()) - pos
	if (_loaded() or drop > 0.5) and not _flat(_goal()).distance_to(_hook_flat()) < 0.7 and drop > 0.6:
		return  # up first
	if d.length() > 0.3 or vel.length() > 0.5:
		var want: Vector2 = (d * 0.55 - vel * 0.18).limit_length(1.0)
		var a: Array[Vector2] = _view_axes()
		seat.set("bot_axis", Vector2(want.dot(a[0]), want.dot(a[1])))
	elif not _spent and sway.length() < 0.35:
		seat.call("bot_press", "interact")


# --- Saves -------------------------------------------------------------------------------------------

func to_state() -> Dictionary:
	var done_: Array = []
	for c: Dictionary in crates:
		if str(c["state"]) in ["sink", "sent"]:
			done_.append(c["id"])
	return {"pos": [pos.x, pos.y], "drop": drop, "sent": done_, "held": str(crates[held]["id"]) if held >= 0 else "",
			"lift": lift_state, "wind": _wind, "way": [_way[0].x, _way[0].y, _way[0].z] if not _way.is_empty() else []}


func from_state(d: Dictionary) -> void:
	_rest_s = 0.0
	var p: Array = d.get("pos", [START.x, START.y])
	pos = Vector2(float(p[0]), float(p[1])).clamp(RANGE.position, RANGE.end)
	vel = Vector2.ZERO
	sway = Vector2.ZERO
	_sway_v = Vector2.ZERO
	_drop_v = 0.0
	_grip = Vector3.ZERO
	drop = clampf(float(d.get("drop", 0.0)), 0.0, _top)
	held = -1
	for i: int in crates.size():
		if (d.get("sent", []) as Array).has(crates[i]["id"]):
			crates[i]["state"] = "sent"
			crates[i]["t"] = 1.0
		elif str(d.get("held", "")) == str(crates[i]["id"]):
			held = i
			crates[i]["state"] = "held"
	if lift != null and str(d.get("lift", "wait")) != "":
		lift_state = str(d.get("lift", "wait"))
		_turned = _lift_from.basis
		if lift_state in ["wind", "done"]:
			var w: Array = d.get("way", [])
			_make_way(Vector3(float(w[0]), float(w[1]), float(w[2])) if w.size() == 3 else _target_at() + Vector3(0, 0.1, 0))
			_wind = clampf(float(d.get("wind", 0.0)), 0.0, _way_m()) if lift_state == "wind" else _way_m()
			_hitch = 1.0 if _wind > 0.0 else 0.0
			pos.x = minf(pos.x, _clear_x())
			lift_state = "wind"  # one that was down already is set down again: only that tells the yard
	_spent = true
	active = lift_state == "wind" or progress() < 0.999
	_show()
	_eye.position = _eye_goal()

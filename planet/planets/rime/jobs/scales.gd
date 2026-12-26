extends "res://planet/planets/rime/jobs/rime_job.gd"
## Cold Store: the big beam balance by the loading dock. A crew's sealed crate stands on its east pan; Lumi
## sets goods from the rack on either pan until the beam rests level. Nobody says what a good weighs: the
## lean tells it (one mark on the scale for each step), and it is the same all through. The fourth crate is
## lighter than any good, so something must go on its own pan as well. A level beam rings the bell, the crate
## gets its chalk mark, and its motor sledge takes it back to its door with the lamp lit.
## Weights, texts and hints: the job's step in planet.json. Models: scales_props.gd.
## state(): "at" {good: RACK, LEFT or RIGHT}, "tries" and "hints" of the crate on the scales, "met".

const Props := preload("res://planet/planets/rime/jobs/scales_props.gd")

enum {RACK, LEFT, RIGHT}

## The base's own space: x east, z south, the dock's edge at z = -15.6 (rime_more_bases.gd _coldstore).
const SCALES := Vector2(-3.6, -12.0)
const RACK_AT := Vector2(-10.3, -12.0)  # the yard's post and a kerb timber stand between them
const DOORS: Array[float] = [-10.0, -4.0, 2.0, 8.0]
const DOOR_Z: float = -14.95
const LANE_Z: float = -14.0
const LIST_AT := Vector3(-0.6, 2.98, -15.58)  # on the front of the canopy's middle post, under its icicles
const POST_X: float = -1.0
const HALL_LAMP := Vector3(-1.0, 4.6, -15.0)

const LEAN_MAX: float = 0.27        # radians, never quite reached
const LEAN_HALF: float = 6.0        # this many steps of weight lean it half as far
const NEEDLE: float = 4.0           # the needle turns so many times the beam's lean
const SWING: float = 2.7            # radians a second: heavy iron
const DAMP: float = 0.36
const REST_S: float = 0.55
const SEE_M: float = 60.0
const CARRY_M: float = 17.0         # further off, what he carries goes back on the rack
const CARRY_UP_M: float = 1.25
const REACH_M: float = 2.3
const SET_REACH_M: float = 3.4       # with a good in hand E means the scales, not the rocket behind him
const RIDE_MPS: float = 4.0
const RIDE_ACC: float = 3.0
const HINT_S: float = 2.2

const LEFT_SLOTS: Array[Vector2] = [Vector2(-0.48, 0.33), Vector2(0.0, 0.33), Vector2(0.48, 0.33), Vector2(-0.26, -0.27), Vector2(0.26, -0.27)]
const RIGHT_SLOTS: Array[Vector2] = [Vector2(-0.52, 0.32), Vector2(0.52, 0.32), Vector2(-0.52, -0.3), Vector2(0.52, -0.3)]

var _root: Node3D               # the base's own space
var _pivot: Vector3
var _beam: Node3D
var _needle: Node3D
var _bell: Node3D
var _pans: Array[Node3D] = [null, null, null]   # by place
var _pan_mark: Array[Node3D] = [null, null, null]
var _goods: Dictionary = {}     # id -> Node3D
var _slot: Dictionary = {}      # id -> its slot on the pan
var _carried: String = ""
var _sledges: Array[Node3D] = []
var _lamps: Array[Node3D] = []
var _ticks: Array[Node3D] = []
var _bodies: Array[CollisionShape3D] = []
var _paths: Array[Curve3D] = []
var _list_ticks: Array[Node3D] = []
var _hall: Node3D
var _on: int = -1               # the crate standing on the pan
var _ride: Dictionary = {}      # the sledge under way: {k, s, v, out, held}
var _lean: float = 0.0
var _turn: float = 0.0          # how fast the beam turns
var _sway: float = 0.0          # the pans on their chains
var _sway_v: float = 0.0
var _rest: float = 0.0
var _bell_t: float = 0.0
var _hint_in: float = -1.0
var _slow: float = 0.0
var _near: bool = true
var _built: bool = false
var _goals: Array[Dictionary] = []


# --- The rules (no world needed) -----------------------------------------------------------------------

## How far the beam leans for a difference of d steps of weight; right side heavier: above 0.
static func lean_for(d: float) -> float:
	return LEAN_MAX * d / (absf(d) + LEAN_HALF)


static func weight_of(goods: Array, id: String) -> int:
	for g: Dictionary in goods:
		if g["id"] == id:
			return int(g["weight"])
	return 0


## Right pan less left pan, with a crate of `crate` on the right (0: none).
static func difference(goods: Array, at: Dictionary, crate: int) -> int:
	var d: int = crate
	for id: String in at:
		match int(at[id]):
			LEFT: d -= weight_of(goods, id)
			RIGHT: d += weight_of(goods, id)
	return d


## Every way to level a crate: [{good: place}]. own_pan: goods may stand beside the crate too.
static func answers(goods: Array, crate: int, own_pan: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ways: int = 3 if own_pan else 2
	for n: int in int(pow(ways, goods.size())):
		var at: Dictionary = {}
		var rest: int = n
		for g: Dictionary in goods:
			at[str(g["id"])] = rest % ways
			rest /= ways
		if difference(goods, at, crate) == 0 and at.values().count(RIGHT) <= RIGHT_SLOTS.size():
			out.append(at)
	return out


## The way with the fewest goods: what the last hint and the test player lead to.
static func short_answer(goods: Array, crate: int) -> Dictionary:
	var best: Dictionary = {}
	for at: Dictionary in answers(goods, crate, true):
		if best.is_empty() or at.values().count(RACK) > best.values().count(RACK):
			best = at
	return best


## Where the goods stand, from a state that may come out of a save (floats) or be empty.
static func places(goods: Array, saved: Variant) -> Dictionary:
	var at: Dictionary = {}
	for g: Dictionary in goods:
		var id: String = str(g["id"])
		at[id] = clampi(int((saved as Dictionary).get(id, RACK)), RACK, RIGHT) if saved is Dictionary else RACK
	return at


## How many hints are out after so many tries.
static func hints_for(order: Dictionary, tries: int) -> int:
	return (order["hint_after"] as Array).filter(func(n: Variant) -> bool: return tries >= int(n)).size()


# --- Laying it out ----------------------------------------------------------------------------------------

func plan() -> Array:
	var out: Array = []
	for x: float in DOORS:
		var p: Vector3 = base_point(x, DOOR_Z)
		out.append([p.x, p.y, p.z, -1 if on_stage() else (world.get("field") as SphereField).grid.cell_at(p.normalized())])
	return out


func lay_out() -> void:
	var goods: Array = step["goods"]
	state()["at"] = places(goods, state().get("at"))
	for o: Dictionary in step["orders"]:
		_goals.append(short_answer(goods, int(o["weight"])))
	_root = Node3D.new()
	_root.name = "Scales"
	add_child(_root)
	_root.global_transform = base().global_transform
	for p: Vector2 in [SCALES, RACK_AT, SCALES + Vector2(0, 2.4), RACK_AT + Vector2(0, 2.4), (SCALES + RACK_AT) * 0.5]:
		make_room(base_point(p.x, p.y), 3.2)
	for x: float in [-11.0, -7.0, -3.0, 1.0, 5.0, 8.5]:
		make_room(base_point(x, -14.4), 2.0)
	var foot: Vector3 = _floor(SCALES.x, SCALES.y)
	_pivot = foot + Vector3(0, Props.PIVOT_Y, 0)
	var turned: Callable = func(d: int) -> float: return lean_for(d) * NEEDLE
	_put(Props.stand([1, 2, 3, 4].map(turned), [5, 10, 20].map(turned)), foot)
	_beam = _put(Props.beam(), _pivot)
	_needle = _put(Props.needle(), _pivot + Vector3(0, 0, -0.04))
	_bell = _put(Props.bell(), _pivot + Vector3(0, Props.DIAL_R + 0.34, 0.08))
	for side: int in [LEFT, RIGHT]:
		_pans[side] = _put(Props.pan(), _pivot)
		var mark := Node3D.new()
		_root.add_child(mark)
		mark.position = foot + Vector3(_arm(side), 0.2, 0.2)
		_pan_mark[side] = mark
	if not await _base_frame():
		return
	var rack_foot: Vector3 = _floor(RACK_AT.x, RACK_AT.y)
	_pan_mark[RACK] = _put(Props.rack(goods.size()), rack_foot)
	TideProps.solid_box(_root, foot, Basis(), Vector3(-Props.ARM, 0.5, 0), Vector3(Props.PAN.x + 0.1, 1.0, Props.PAN.y + 0.1))
	TideProps.solid_box(_root, foot, Basis(), Vector3(Props.ARM, 0.5, 0), Vector3(Props.PAN.x + 0.1, 1.0, Props.PAN.y + 0.1))
	TideProps.solid_box(_root, foot, Basis(), Vector3(0, 1.0, 0), Vector3(1.5, 2.0, 0.8))
	TideProps.solid_box(_root, foot, Basis(), Vector3(Props.ARM, 0.25, (Props.RAMP.x + Props.RAMP.y) * 0.5), Vector3(0.9, 0.5, Props.RAMP.x - Props.RAMP.y))
	TideProps.solid_box(_root, rack_foot, Basis(), Vector3(0, 0.45, 0), Vector3(goods.size() * Props.GAP + 0.2, 0.9, 0.75))
	for g: Dictionary in goods:
		var id: String = g["id"]
		_goods[id] = _put(Props.good(id), Vector3.ZERO)
		_seat(id, int(state()["at"][id]))
	if not await _base_frame():
		return
	for k: int in DOORS.size():
		_make_sledge(k)
	if not await _base_frame():
		return
	_make_list()
	_hall = _put(Props.hall_light(21.0), Vector3(-1.0, 5.15, -16.0))
	if all_done():
		_light_hall(false)
	else:
		_hall.visible = false
		_board_crate(_next())
	_lean = lean_for(_weigh())
	_pose()
	_wire()
	_built = true


func _put(node: Node3D, at: Vector3) -> Node3D:
	_root.add_child(node)
	node.position = at
	return node


func _floor(x: float, z: float) -> Vector3:
	return Vector3(x, base().ground_y(x, z), z)


static func _arm(side: int) -> float:
	return Props.ARM if side == RIGHT else -Props.ARM


func _make_sledge(k: int) -> void:
	var sledge: Node3D = _put(Props.sledge(k), Vector3.ZERO)
	var lamp: Node3D = Props.lamp(k)
	sledge.add_child(lamp)
	lamp.visible = done(k)
	var tick: Node3D = Props.tick(0.2 if k < 3 else 0.13)
	sledge.add_child(tick)
	tick.position = Props.tick_on_crate(k)
	tick.visible = done(k)
	var body: StaticBody3D = TideProps.solid_box(sledge, Vector3.ZERO, Basis(), Vector3(0, 0.45, 0), Vector3(0.7, 0.9, 1.15))
	_sledges.append(sledge)
	_lamps.append(lamp)
	_ticks.append(tick)
	_bodies.append(body.get_child(0) as CollisionShape3D)
	_paths.append(_way_to(k))
	_park(k)


## From the pan (its start) down the ramp and along the dock to door k.
static func _way_to(k: int) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 0.1
	var x0: float = SCALES.x + Props.ARM
	var x1: float = DOORS[k]
	var s: float = signf(x1 - x0)
	c.add_point(Vector3(x0, 0, SCALES.y))
	c.add_point(Vector3(x0, 0, SCALES.y + Props.RAMP.y + 0.2), Vector3(0, 0, 0.4), Vector3(0, 0, -0.55))
	c.add_point(Vector3(x0 + s * 1.05, 0, LANE_Z), Vector3(-s * 0.6, 0, 0), Vector3(s * 0.5, 0, 0))
	c.add_point(Vector3(x1 - s * 0.9, 0, LANE_Z), Vector3(-s * 0.4, 0, 0), Vector3(s * 0.6, 0, 0))
	c.add_point(Vector3(x1, 0, DOOR_Z), Vector3(0, 0, 0.55))
	return c


func _park(k: int) -> void:
	_sledges[k].position = _floor(DOORS[k], DOOR_Z)
	_sledges[k].rotation = Vector3.ZERO


func _make_list() -> void:
	var list: Node3D = _put(Props.board(POST_X - LIST_AT.x), LIST_AT + Vector3(0, base().ground_y(-1.0, -22.5), 0))
	list.add_child(Props.words(tr(str(step["title"])), -1))
	for k: int in (step["orders"] as Array).size():
		list.add_child(Props.words(tr(str(step["orders"][k]["name"])), k))
		var tick: Node3D = Props.tick(0.26)
		list.add_child(tick)
		tick.position = Props.board_box(k) + Vector3(0.02, 0.03, 0.004)
		tick.visible = done(k)
		_list_ticks.append(tick)


func _wire() -> void:
	for g: Dictionary in step["goods"]:
		var id: String = g["id"]
		usable(_goods[id], REACH_M, str(g["prompt"]), lift.bind(id), _can_lift.bind(id))
	usable(_pan_mark[LEFT], SET_REACH_M, str(step["pan"]["prompt"]), set_on.bind(LEFT), _can_set.bind(LEFT))
	usable(_pan_mark[RIGHT], SET_REACH_M, str(step["crate_pan"]["prompt"]), set_on.bind(RIGHT), _can_set.bind(RIGHT))
	usable(_pan_mark[RACK], SET_REACH_M, str(step["rack"]["prompt"]), set_on.bind(RACK), _can_set.bind(RACK))


func _exit_tree() -> void:
	if _carried != "" and is_instance_valid(_goods.get(_carried)):
		(_goods[_carried] as Node).queue_free()  # it hung on Lumi, not on this node


# --- Goods -------------------------------------------------------------------------------------------------

func _at() -> Dictionary:
	return state()["at"]


## Puts a good where it stands: its own place on the rack, or a free slot of a pan.
func _seat(id: String, place: int) -> void:
	var good: Node3D = _goods[id]
	_at()[id] = place
	_slot.erase(id)
	var home: Node3D = _root if place == RACK else _pans[place]
	if good.get_parent() != home:
		good.reparent(home, false)
	good.rotation = Vector3.ZERO
	if place == RACK:
		var n: int = _goods_index(id)
		good.position = _pan_mark[RACK].position + Vector3((n - ((step["goods"] as Array).size() - 1) * 0.5) * Props.GAP, Props.RACK_Y, 0.0)
		return
	var slots: Array[Vector2] = LEFT_SLOTS if place == LEFT else RIGHT_SLOTS
	var used: Array = []
	for other: String in _slot:
		if int(_at()[other]) == place:
			used.append(int(_slot[other]))
	for k: int in slots.size():
		if k not in used:
			_slot[id] = k
			good.position = Vector3(slots[k].x, Props.PAN_Y - Props.PIVOT_Y, slots[k].y)
			return


func _goods_index(id: String) -> int:
	for k: int in (step["goods"] as Array).size():
		if step["goods"][k]["id"] == id:
			return k
	return 0


func _can_lift(id: String) -> bool:
	return _built and _carried == "" and due() and not all_done()


func _can_set(place: int) -> bool:
	if not _built or _carried == "" or not due():
		return false
	return place != RIGHT or _at().values().count(RIGHT) < RIGHT_SLOTS.size()


func lift(id: String) -> void:
	if not _can_lift(id):
		return
	_carried = id
	_at()[id] = RACK  # what he holds is not saved: a loaded game has it on the rack
	_slot.erase(id)
	var good: Node3D = _goods[id]
	good.reparent(lumi(), false)
	good.position = Vector3(0, CARRY_UP_M, 0)
	LoadOffLens.watch(good)
	good.rotation = Vector3.ZERO
	_rest = 0.0
	sound("ri_scales_lift", "pop", 0.8, -7.0)


func set_on(place: int) -> void:
	if not _can_set(place):
		return
	var id: String = _carried
	_carried = ""
	_seat(id, place)
	_rest = 0.0
	if place == RACK:
		sound("ri_scales_rack", "thunk", 1.1, -8.0)
		return
	sound("ri_scales_set", "thud", 0.9, -7.0)
	sound("ri_scales_beam", "groan", 1.25, -14.0)
	_turn += 0.05 * (1.0 if place == RIGHT else -1.0)  # the thump of it
	if _on >= 0 and _weigh() != 0:
		state()["tries"] = int(state().get("tries", 0)) + 1
		if _hint_in <= 0.0 and hints_for(step["orders"][_on], int(state()["tries"])) > int(state().get("hints", 0)):
			_hint_in = HINT_S  # once the beam has shown him what it thinks


func _weigh() -> int:
	return difference(step["goods"], _at(), int(step["orders"][_on]["weight"]) if _on >= 0 else 0)


func _next() -> int:
	for k: int in int(step["count"]):
		if not done(k):
			return k
	return -1


# --- The beam ----------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not _built:
		return
	_slow -= delta
	if _slow <= 0.0:
		_slow = 0.3
		_look_round()
	if not _near:
		return
	var dt: float = minf(delta, 0.05)
	_swing(dt)
	if not _ride.is_empty():
		_drive(dt)
	elif _on >= 0:
		_listen(dt)
	if _hint_in > 0.0:
		_hint_in -= dt
		if _hint_in <= 0.0:
			_hint()


## A few times a second: how far Lumi is, the first words, the parked sledges' colliders.
func _look_round() -> void:
	var from: Vector3 = _root.to_local(lumi().global_position)
	var off: float = Vector2(from.x - SCALES.x, from.z - SCALES.y).length()
	_near = off < SEE_M
	if _carried != "" and (off > CARRY_M or not due()):
		var id: String = _carried
		_carried = ""
		_seat(id, RACK)
	if off < 13.0 and due() and not all_done() and not bool(state().get("met", false)):
		state()["met"] = true
		_say(str(step["line"]))
	for k: int in _sledges.size():
		var parked: bool = k != _on and int(_ride.get("k", -1)) != k
		if not parked:
			_bodies[k].disabled = true
		elif _bodies[k].disabled:
			_bodies[k].disabled = _sledges[k].position.distance_to(from) < 1.7  # never round him


func _swing(dt: float) -> void:
	var to: float = lean_for(_weigh())
	var push: float = SWING * SWING * (to - _lean) - 2.0 * DAMP * SWING * _turn
	if absf(to - _lean) < 0.0004 and absf(_turn) < 0.0008 and absf(_sway) < 0.0008 and absf(_sway_v) < 0.002:
		_turn = 0.0
		if _lean != to:
			_lean = to
			_pose()
	else:
		_turn += push * dt
		_lean += _turn * dt
		_sway_v += (-14.0 * _sway - 1.5 * _sway_v - push * 0.35) * dt
		_sway += _sway_v * dt
		_pose()
	if _bell_t > 0.0:
		_bell_t = maxf(0.0, _bell_t - dt)
		_bell.rotation.z = sin(_bell_t * 9.0) * 0.4 * (_bell_t / 2.6) ** 2


func _pose() -> void:
	_beam.rotation.z = -_lean
	_needle.rotation.z = -_lean * NEEDLE
	for side: int in [LEFT, RIGHT]:
		_pans[side].position = _pivot + Vector3(_arm(side) * cos(_lean), -signf(_arm(side)) * Props.ARM * sin(_lean), 0)
		_pans[side].rotation.z = _sway


## Level and at rest for a moment: weighed.
func _listen(dt: float) -> void:
	if _weigh() != 0 or absf(_lean) > 0.005 or absf(_turn) > 0.012:
		_rest = 0.0
		return
	_rest += dt
	if _rest >= REST_S:
		_weighed()


func _weighed() -> void:
	var k: int = _on
	_rest = 0.0
	_hint_in = -1.0
	state()["tries"] = 0
	state()["hints"] = 0
	finish(k)
	_bell_t = 2.6
	sound("ri_scales_bell", "tidewell_bell", 1.5, -9.0)
	_ride = {"k": k, "s": 0.0, "v": 0.0, "out": true, "held": 0.0, "wait": 1.5}
	_chalk(_ticks[k], 0.5)
	_chalk(_list_ticks[k], 0.9)


func _chalk(tick: Node3D, after: float) -> void:
	tick.scale = Vector3(0.05, 0.05, 1.0)
	var t: Tween = tick.create_tween()
	t.tween_interval(after)
	t.tween_callback(func() -> void:
		tick.visible = true
		sound("ri_scales_chalk", "tick", 0.8, -8.0))
	t.tween_property(tick, "scale", Vector3.ONE, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


# --- The sledges ---------------------------------------------------------------------------------------------

## Crate k stands on the pan (at once).
func _board_crate(k: int) -> void:
	_on = k
	var sledge: Node3D = _sledges[k]
	if sledge.get_parent() != _pans[RIGHT]:
		sledge.reparent(_pans[RIGHT], false)
	sledge.position = Vector3(0, Props.PAN_Y - Props.PIVOT_Y, 0)
	sledge.rotation = Vector3.ZERO
	_bodies[k].disabled = true


## The sledge under way: s metres from the pan. It waits for Lumi when he is in front of it.
func _drive(dt: float) -> void:
	if float(_ride.get("wait", 0.0)) > 0.0:
		_ride["wait"] = float(_ride["wait"]) - dt
		if float(_ride["wait"]) <= 0.0:
			sound("ri_scales_sledge", "servo", 0.7, -10.0)
			if bool(_ride["out"]):
				_sledges[int(_ride["k"])].reparent(_root)
				_lamps[int(_ride["k"])].visible = true
		return
	var k: int = _ride["k"]
	var out: bool = _ride["out"]
	var long: float = _paths[k].get_baked_length()
	var left: float = long - float(_ride["s"]) if out else float(_ride["s"])
	var fast: float = minf(RIDE_MPS, sqrt(2.0 * RIDE_ACC * left) + 0.12)
	var ahead: Vector3 = _paths[k].sample_baked(clampf(float(_ride["s"]) + (1.1 if out else -1.1), 0.0, long))
	var him: Vector3 = _root.to_local(lumi().global_position)
	if float(_ride["held"]) < 3.0 and Vector2(him.x - ahead.x, him.z - ahead.z).length() < 1.0:
		_ride["held"] = float(_ride["held"]) + dt
		fast = 0.0
	_ride["v"] = move_toward(float(_ride["v"]), fast, (RIDE_ACC if fast > 0.0 else 12.0) * dt) if fast > float(_ride["v"]) or fast == 0.0 else fast
	_ride["s"] = clampf(float(_ride["s"]) + float(_ride["v"]) * dt * (1.0 if out else -1.0), 0.0, long)
	var s: float = _ride["s"]
	if out and _on == k and s > 0.75:
		_on = -1  # its weight is off the pan
	_stand_on_way(k, s)
	if out and s >= long - 0.01:
		_park(k)
		sound("ri_scales_door", "thunk", 0.8, -8.0)
		_after_ride(k)
	elif not out and s <= 0.01:
		_ride = {}
		_board_crate(k)
		_turn += 0.05
		sound("ri_scales_set", "thud", 0.75, -6.0)
		sound("ri_scales_beam", "groan", 1.1, -14.0)


func _after_ride(k: int) -> void:
	_ride = {}
	var next: int = _next()
	if next >= 0:
		_ride = {"k": next, "s": _paths[next].get_baked_length(), "v": 0.0, "out": false, "held": 0.0, "wait": 0.35}
	else:
		_light_hall(true)


func _stand_on_way(k: int, s: float) -> void:
	var way: Curve3D = _paths[k]
	var long: float = way.get_baked_length()
	var front: Vector3 = way.sample_baked(minf(s + 0.35, long))
	var back: Vector3 = way.sample_baked(maxf(s - 0.35, 0.0))
	front.y = _way_y(front)
	back.y = _way_y(back)
	var here: Vector3 = way.sample_baked(s)
	here.y = (front.y + back.y) * 0.5
	var nose: Vector3 = front - back
	if s < 0.36:
		nose = Vector3(0, nose.y, -0.7)
	elif long - s < 0.05:
		nose = Vector3(0, 0, -1)
	_sledges[k].transform = Transform3D(Basis.looking_at(nose.normalized(), Vector3.UP), here)


## The pan, the ramp, the snow.
func _way_y(p: Vector3) -> float:
	var snow: float = base().ground_y(p.x, p.z)
	if absf(p.x - SCALES.x - Props.ARM) > 0.6:
		return snow
	var z: float = p.z - SCALES.y
	var foot: float = _pivot.y - Props.PIVOT_Y
	var ramp: float = foot + lerpf(Props.RAMP_Y + 0.04, 0.0, clampf(inverse_lerp(Props.RAMP.x, Props.RAMP.y, z), 0.0, 1.0))
	var pan: float = _pans[RIGHT].position.y + Props.PAN_Y - Props.PIVOT_Y
	return maxf(lerpf(pan, ramp, smoothstep(-0.45, Props.RAMP.x, z)), snow)


func _light_hall(slowly: bool) -> void:
	_hall.visible = true
	var lamp := OmniLight3D.new()
	lamp.light_color = KitMat.GLOW["warm"]
	lamp.omni_range = 11.0
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 45.0
	_root.add_child(lamp)
	lamp.position = HALL_LAMP
	lamp.light_energy = 0.0 if slowly else 1.6
	if slowly:
		sound("ri_scales_light", "bench_on", 0.9, -6.0)
		lamp.create_tween().tween_property(lamp, "light_energy", 1.6, 1.2)


# --- Words ---------------------------------------------------------------------------------------------------

func _say(text: String) -> void:
	var wren: Variant = world.get("wren")
	if wren is Wren and (wren as Wren).awake():
		(wren as Wren).speak(tr(text), (wren as Wren).stage())
	else:
		EventBus.toast.emit(tr(text), "info")


func _hint() -> void:
	if _on < 0 or _weigh() == 0:
		return
	var n: int = int(state().get("hints", 0))
	var order: Dictionary = step["orders"][_on]
	if n < hints_for(order, int(state().get("tries", 0))):
		state()["hints"] = n + 1
		_say(str(order["lines"][n]))
		if DevHooks.has("scales-wrong"):
			print("[scales] hint %d after %d tries: %s" % [n + 1, int(state()["tries"]), order["lines"][n]])


# --- The card, the test player ----------------------------------------------------------------------------------

func focus() -> Dictionary:
	if not _built or all_done():
		return {}
	var k: int = _on if _on >= 0 and not done(_on) else _next()
	var order: Dictionary = step["orders"][k]
	var pos: Vector3 = base_point(SCALES.x, SCALES.y + 1.2)
	if _on == k and int(state().get("hints", 0)) >= (order["lines"] as Array).size():
		var move: Dictionary = _right_move()  # every hint is out: now the marker helps too
		if not move.is_empty():
			var at: Vector3 = _root.to_local((_goods[move["lift"]] if move.has("lift") else _pan_mark[int(move["set"])]).global_position)
			pos = base_point(at.x, SCALES.y + 1.2)
	return {"pos": pos, "text": says(str(order["text"]))}


## {"lift": good} or {"set": place} toward the crate's short answer; {} when all stands right.
func _right_move() -> Dictionary:
	if _on < 0:
		return {}
	var goal: Dictionary = _goals[_on]
	if _carried != "":
		return {"set": int(goal[_carried])}
	for id: String in goal:
		if int(goal[id]) == RACK and int(_at()[id]) != RACK:
			return {"lift": id}
	for id: String in goal:
		if int(goal[id]) != int(_at()[id]):
			return {"lift": id}
	return {}


func use_focus() -> void:
	if not _built or not _ride.is_empty():
		return
	var move: Dictionary = _right_move()
	if DevHooks.has("scales-wrong") and _on == 0 and int(state().get("hints", 0)) < 3:
		if _carried == "":  # dev: the jars on and off until every hint is out
			lift("jars")
		else:
			set_on(LEFT)
		return
	if DevHooks.has("scales-keys"):
		await _press_e(move)
	elif move.has("lift"):
		lift(move["lift"])
	elif move.has("set"):
		set_on(int(move["set"]))


## Dev, --scales-keys: the same move with the E key, from where a player would stand.
func _press_e(move: Dictionary) -> void:
	if move.is_empty():
		return
	var to: Vector3 = _root.to_local((_goods[move["lift"]] if move.has("lift") else _pan_mark[int(move["set"])]).global_position)
	lumi().global_position = base_point(to.x, SCALES.y + 1.15) + lumi().global_position.normalized() * 0.15
	await get_tree().create_timer(0.25).timeout
	var says_: String = (world.get("interactables") as Interactables).prompt(lumi().global_position)
	var had: String = _carried
	if on_stage():
		(world.get("interactables") as Interactables).try_use(lumi().global_position)
	else:
		Input.action_press("interact")
		await get_tree().create_timer(0.12).timeout
		Input.action_release("interact")
		await get_tree().create_timer(0.1).timeout
	var right: bool = _carried == str(move.get("lift", "")) and _carried != had
	print("[scales] %s %s | %s" % ["ok  " if right else "WRONG", move, says_])


# --- Pictures ----------------------------------------------------------------------------------------------------

func _for_picture(at: Dictionary, crate: int, carry: String = "") -> void:
	if crate >= 0 and _on != crate and not all_done():
		_board_crate(crate)
	for id: String in _goods:
		_seat(id, int(at.get(id, RACK)))
	if carry != "":
		lift(carry)
	_turn = 0.0
	_lean = lean_for(_weigh())
	_sway = 0.0
	_sway_v = 0.0
	_pose()
	var p: Vector3 = base_point(SCALES.x + 1.0, SCALES.y + 1.7)
	lumi().global_transform = stand(p, base_point(SCALES.x + 1.0, SCALES.y + 9.0))


func _view(x: float, y: float, z: float) -> Vector3:
	return _root.to_global(Vector3(x, _pivot.y - Props.PIVOT_Y + y, z))


func stage_shots() -> Array:
	var k: int = _next()
	var x: float = SCALES.x
	return [
		{"name": "play", "set": _for_picture.bind({"tins": LEFT}, k, "cheese"), "eye": _view(x - 1.4, 4.6, -2.9), "look": _view(x - 1.4, 1.2, -12.0), "wait": 0.3},
		{"name": "close", "set": _for_picture.bind({"cheese": LEFT, "jars": LEFT, "herring": LEFT, "tins": RIGHT}, k), "eye": _view(x + 1.0, 2.6, -6.4), "look": _view(x, 1.7, -12.0), "wait": 0.3},
		{"name": "rack", "set": _for_picture.bind({}, k), "eye": _view(-10.6, 1.9, -9.0), "look": _view(-10.3, 0.5, -12.0)},
		{"name": "ramp", "set": _ride_for_picture.bind(1, 1.15), "eye": _view(x + 5.2, 2.4, -11.4), "look": _view(x + 1.4, 0.7, -13.0), "wait": 0.3},
		{"name": "ride", "set": _ride_for_picture.bind(2, 2.7), "eye": _view(x + 5.2, 3.0, -9.2), "look": _view(x + 1.6, 0.6, -13.4), "wait": 0.3},
		{"name": "hall", "set": _all_for_picture, "eye": _view(-3.0, 5.0, -1.5), "look": _view(-1.5, 2.6, -16.0), "wait": 0.4},
		{"name": "list", "eye": _view(-2.4, 3.2, -9.6), "look": _view(-1.2, 2.6, -15.6)},
		{"name": "night", "eye": _view(-3.5, 4.6, -2.4), "look": _view(-1.5, 1.8, -13.0), "night": true},
	]


## Sledge k held still s metres from the pan.
func _ride_for_picture(k: int, s: float) -> void:
	_for_picture({}, -1)
	if _sledges[k].get_parent() != _root:
		_sledges[k].reparent(_root, false)
	_on = -1
	_ride = {"k": k, "s": s, "v": 0.0, "out": true, "held": 0.0, "wait": 9999.0}
	_stand_on_way(k, s)


func _all_for_picture() -> void:
	_ride = {}
	_on = -1
	for k: int in DOORS.size():
		finish(k)
		if _sledges[k].get_parent() != _root:
			_sledges[k].reparent(_root, false)
		_park(k)
		for lit: Node3D in [_lamps[k], _ticks[k], _list_ticks[k]]:
			lit.visible = true
	_for_picture({"cheese": LEFT, "tins": RIGHT}, -1)
	if not _hall.visible:
		_light_hall(false)

extends "res://planet/planets/rime/jobs/rime_job.gd"
## Melt Works: the old sorting line. Ice comes down a chute one load at a time; three points send it over
## roller tracks to three hoppers, each marked by colour and by shape (round core: fuel, square block:
## drinking water, wedge: dirty ice to be cleaned). Lumi walks up on the deck in the middle, turns the points
## with E and pulls the feed lever. The wrong ice does not fit the hopper's lid: it goes down to the return
## belt and is back on the chute a moment later. The rules: belts_rules.gd. What it looks like: belts_build.gd.
##
## state(): turn [J1, J2, J3], left [[round, [kind, ..]], ..] (what is not in a hopper yet; ice on the line
## counts as not in, so after a load it stands on the chute again), miss (wrong ones since the last right one),
## said (WREN's lines so far), wrongs (all of them, for the notes).

const Rules := preload("res://planet/planets/rime/jobs/belts_rules.gd")
const Build := preload("res://planet/planets/rime/jobs/belts_build.gd")

const SEE_M: float = 60.0
const ROLL: float = 2.5  # m/s on the rollers
const BACK: float = 4.2  # m/s on the return belt
const PUSH: float = 3.5  # m/s2
const GAP: float = 0.95  # between two blocks on one line
const STOP_X: float = Build.GATE_X - 0.5  # where the first block stands at a shut gate
const STAND_M: float = 0.95  # a block waits this far from Lumi's middle when he is on the rollers
const REACH: float = 1.75
const TURN_S: float = 0.5
enum {QUEUED, MAIN, LINE, LEAF, OVER, SINK, STUCK, DOWN, RETURN, LIFT}


class Block:
	var node: Node3D
	var kind: String
	var round_: int
	var mode: int = QUEUED
	var at: float = 0.0  # metres along its path, or seconds in its act
	var v: float = 0.0
	var line: int = 0
	var way: int = 0
	var through: bool = false  # past its gate
	var from: Vector3


var _root: Node3D
var _turn: Array = [0, 0, 0]
var _feed: Array = []  # [[round, [Block, ..]], ..], the next first
var _on: Array = []  # blocks on the line
var _arrows: Array = []
var _blades: Array = []
var _handles: Array = []  # the points' three, the gates' two, the feed's
var _gates: Array = []
var _gate_up: Array = [0.0, 0.0]
var _plates: Dictionary = {}  # "feed", "00".."11": the lift plates
var _levels: Dictionary = {}
var _glasses: Dictionary = {}
var _fuel: Node3D
var _fuel_level: float = 0.0
var _smoke: CPUParticles3D
var _rod: Node3D
var _rod_in: float = 0.0
var _yokes: Array = []
var _main_len: float
var _line_len: float
var _bend: float  # metres from the first point to a line's bend
var _low: Callable


func plan() -> Array:
	var at: Array = await find_pitch(float(step.get("room", 11.5)), 34.0, 95.0)
	if at.is_empty():
		at = await find_pitch(9.0, 25.0, 110.0)
	if at.is_empty():
		return []
	var out: Array = []
	for k: int in int(step["count"]):
		out.append(at)
	return out


func lay_out() -> void:
	if spots().is_empty():
		return
	make_room(spot_at(0), 14.0)
	_main_len = _length(Build.MAIN)
	_line_len = _length(Build.LINES[0])
	_bend = Build.J1.distance_to(Build.LINES[0][1])
	_read_state()
	_place()
	await get_tree().process_frame
	_dress()
	_make_moving()
	_fill_chute()
	_show_all()
	if DevHooks.has("belts-keys") and get_node_or_null("Keys") == null:
		var keys: Node = (load("res://planet/planets/rime/jobs/belts_keys.gd") as GDScript).new()
		keys.name = "Keys"
		keys.set("job", self)
		add_child(keys)


func _read_state() -> void:
	var st: Dictionary = state()
	if not st.get("left") is Array:
		st["left"] = Rules.left_after(step["loads"], done_count())
	if all_done():
		st["left"] = []
	if not st.get("turn") is Array:
		st["turn"] = [0, 1, 1]
	_turn = [int(st["turn"][0]), int(st["turn"][1]), int(st["turn"][2])]
	if Rules.linked(_round()):
		_turn[2] = 1 - _turn[0]
	_rod_in = 1.0 if Rules.linked(_round()) else 0.0


func _round() -> int:
	return 3 if all_done() else Rules.round_of(state()["left"])


## The line's own space: y = 0 is as high as the ground gets under it, so nothing sinks into a drift.
func _place() -> void:
	_root = Node3D.new()
	_root.name = "IceLine"
	add_child(_root)
	var xf: Transform3D = stand(spot_at(0))
	var high: float = -INF
	for i: int in 23:
		for k: int in 13:
			var p: Vector3 = xf * Vector3(-11.5 + i, 0, -6.0 + k)
			high = maxf(high, (xf.affine_inverse() * ground(p)).y)
	xf.origin += xf.basis.y * minf(high - 0.04, 0.9)
	_root.global_transform = xf
	var back: Transform3D = xf.affine_inverse()
	var known: Dictionary = {}
	_low = func(x: float, z: float) -> float:
		var key := Vector2(x, z)
		if not known.has(key):
			known[key] = (back * ground(xf * Vector3(x, 0, z))).y
		return known[key]


func _dress() -> void:
	var b := KitMesh.Builder.new(41, {"main": "#e8eef2", "accent": "navy"}, "repaired")
	Build.line(b, _low)
	var mi: MeshInstance3D = KitMesh.instance(b)
	mi.name = "Works"
	_root.add_child(mi)
	Build.solids(_root, _low)
	_snow()


## Snow on what lies still, and blown against the legs.
func _snow() -> void:
	var s: RimeHubSite = base()
	if s == null:
		return
	var b := KitMesh.Builder.new(7, {}, "repaired")
	var caps: Array = [[Vector3(-11.15, 3.28, 0), Vector3(0.75, 0.2, 0.75)], [Build._at(Build.TANK, float(_low.call(9.8, 0.0)) + 3.42), Vector3(0.72, 0.22, 0.72)]]
	for kind: String in Build.HOPPERS:
		var t: Transform3D = Build.sign_xf(kind)
		caps.append([t * Vector3(0, 0.82, 0), Vector3(0.75, 0.09, 0.14), t.basis])
	for side: float in [-1.0, 1.0]:
		caps.append([Vector3(Build.GATE_X, 2.06, side * 3.3), Vector3(0.12, 0.07, 0.25)])
	for k: int in caps.size():
		TideProps.add_mesh(b, "snow", s._lumpy(k % 5, 0.3, 1.5), Transform3D((caps[k][2] as Basis if (caps[k] as Array).size() > 2 else Basis()) * Basis.from_scale(caps[k][1]), caps[k][0]))
	for d: Array in [[-10.8, -0.9, 1.5], [-8.9, 0.8, 0.8], [6.2, -5.6, 1.2], [6.9, 5.5, 1.1], [10.6, 0.8, 1.2], [3.6, -5.0, 0.8], [3.5, 5.0, 0.7], [-3.6, -2.5, 0.8], [-3.9, 2.3, 0.7], [5.0, -2.4, 0.7]]:
		TideProps.add_mesh(b, "snow", s._lumpy(int(absf(d[0])) % 5, 0.3, 1.5), Transform3D(Basis(Vector3.UP, d[0]) * Basis.from_scale(Vector3(d[2] * 1.5, 0.17, d[2])), Vector3(d[0], float(_low.call(d[0], d[1])) - 0.06, d[1])))
	var mi: MeshInstance3D = KitMesh.instance(b)
	mi.name = "Snow"
	_root.add_child(mi)


func _make_moving() -> void:
	var points: Array = [Build.J1, Build.J2, Build.J3]
	for k: int in 3:
		var board := Node3D.new()
		_root.add_child(board)
		board.transform = Build.board_xf(points[k])
		_arrows.append(_put(Build.arrow(), board))
		_blades.append(_put(Build.blade(), _root, Build._at(points[k], Build.DECK)))
	for p: Vector2 in Build.HANDLES + Build.GATE_HANDLES + ([Build.FEED_HANDLE] as Array[Vector2]):
		_handles.append(_put(Build.handle(), _root, Build._at(p, Build.DECK + 0.05)))
	for line: int in 2:
		_gates.append(_put(Build.gate_plate(), _root, Vector3(Build.GATE_X, Build.DECK, [-2.9, 2.9][line])))
	_plates["feed"] = _put(Build.lift_plate(), _root, Build._at(Build.START, Build.DECK))
	for line: int in 2:
		for way: int in 2:
			_plates["%d%d" % [line, way]] = _put(Build.lift_plate(), _root, _leaf_end(line, way))
	for kind: String in Build.HOPPERS:
		var t: Transform3D = Build.sign_xf(kind)
		var col: Color = Build.FLUID[kind]
		var rise: Node3D = _put(Build.fluid(col, 0.07, 0.5), _root)
		rise.transform = t * KitMesh.xf(Vector3(0.98, -0.74, 0.02))
		_glasses[kind] = rise
		_put(Build.glass(0.095, 1.5), _root).transform = t * KitMesh.xf(Vector3(0.98, -0.75, 0.02))
		_levels[kind] = 0.0
	var g: Transform3D = Build.glass_xf(float(_low.call(Build.TANK.x, Build.TANK.y)))
	_fuel = _put(Build.fluid(Color(0.16, 0.5, 1.0), 0.1, 1.1), _root)
	_fuel.transform = g
	_put(Build.glass(0.135, 1.75), _root).transform = g
	_smoke = _steam(Build._at(Build.TANK + Vector2(0.35, -0.3), float(_low.call(Build.TANK.x, Build.TANK.y)) + 5.25))
	var a: Vector2 = Build.HANDLES[0] + Vector2(0.32, 0.22)
	var c: Vector2 = Build.HANDLES[2] + Vector2(-0.36, 0.0)
	_rod = _put(Build.rod(a.distance_to(c)), _root)
	_rod.transform = Build._along(Build._at(a, Build.DECK), c - a)
	for k: int in 3:
		usable(_handles[k], REACH, _point_words.bind(k), _turn_point.bind(k), _can_turn.bind(k))
	for line: int in 2:
		usable(_handles[3 + line], REACH, str(step["gate"]["prompt"]), _open_gate.bind(line), _can_open.bind(line))
	usable(_handles[5], REACH, str(step["lever"]["prompt"]), _pull_lever, _can_feed)


func _put(n: Node3D, under: Node3D, at: Vector3 = Vector3.ZERO) -> Node3D:
	under.add_child(n)
	n.position = at
	return n


func _steam(at: Vector3) -> CPUParticles3D:
	var s: RimeHubSite = base()
	if s == null or s._steam.is_empty():
		return null
	var like: CPUParticles3D = s._steam[0]
	var st: CPUParticles3D = like.duplicate() as CPUParticles3D
	st.amount = 8
	st.scale_amount_min = 0.7
	st.scale_amount_max = 1.5
	st.emission_box_extents = Vector3(0.05, 0.02, 0.05)
	st.emitting = false
	_root.add_child(st)
	st.position = at
	return st


static func _length(pts: Array) -> float:
	var ln: float = 0.0
	for i: int in pts.size() - 1:
		ln += (pts[i] as Vector2).distance_to(pts[i + 1])
	return ln


## The place `at` metres along a path.
static func _on_path(pts: Array, at: float) -> Vector2:
	for i: int in pts.size() - 1:
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[i + 1]
		var ln: float = p.distance_to(q)
		if at <= ln or i == pts.size() - 2:
			return p.lerp(q, clampf(at / ln, 0.0, 1.0))
		at -= ln
	return pts[-1]


## The middle of the plate at a leaf's end.
func _leaf_end(line: int, way: int) -> Vector3:
	return Build._at((Build.LEAVES[line][way] as Array)[-1] + Vector2(-0.42, 0), Build.DECK)


# --- The chute ------------------------------------------------------------------------------------------------

func _fill_chute() -> void:
	for load_: Array in state()["left"]:
		var row: Array = []
		for kind: String in load_[1]:
			row.append(_new_block(kind, int(load_[0])))
		_feed.append([int(load_[0]), row])
	_seat_all(true)


func _new_block(kind: String, round_: int) -> Block:
	var b := Block.new()
	b.kind = kind
	b.round_ = round_
	b.node = _put(Build.ice(kind), _root)
	return b


## Everyone on the chute to his place, at once or (every frame) a little nearer.
func _seat_all(now: bool, delta: float = 0.0) -> bool:
	var k: int = 0
	var moving: bool = false
	for load_: Array in _feed:
		for b: Block in load_[1]:
			var to: Transform3D = Build.slot(mini(k, 4))
			to.origin.y += 0.005
			var off: float = b.node.position.distance_to(to.origin)
			if b.mode == LIFT:
				moving = true
			elif now or off < 0.005:
				b.node.transform = to
			else:
				moving = true
				b.node.position = b.node.position.move_toward(to.origin, minf(1.6, off * 3.0 + 0.15) * delta)
				b.node.basis = b.node.basis.slerp(to.basis, minf(1.0, 6.0 * delta))
			b.node.visible = k < 4 or b.node.position.x > -10.6
			k += 1
	return moving


func _hang_yokes() -> void:
	for y: Node3D in _yokes:
		y.queue_free()
	_yokes.clear()
	for load_: Array in _feed:
		if (load_[1] as Array).size() > 1:
			_yokes.append(_put(Build.yoke(), (load_[1][0] as Block).node))


# --- What Lumi does --------------------------------------------------------------------------------------------

func _point_words(k: int) -> String:
	return tr(str(step["points"]["prompt"] if k == 1 or not Rules.linked(_round()) else step["rod"]["prompt"]))


## Not while a block is about to go over it.
func _busy(k: int) -> bool:
	for b: Block in _on:
		if k == 0 and b.mode == MAIN:
			return true
		if k > 0 and b.line == k - 1 and (b.mode == LINE and (b.through or not Rules.gated(b.round_)) or b.mode == LEAF and b.at < 0.7):
			return true
	return false


func _can_turn(k: int) -> bool:
	if not due() or all_done() or _busy(k):
		return false
	return k == 1 or not Rules.linked(_round()) or not (_busy(0) or _busy(2))


func _turn_point(k: int) -> void:
	if not _can_turn(k):
		return
	_turn = Rules.turned(_turn, k, _round())
	state()["turn"] = _turn.duplicate()
	sound("ri_belts_point", "clunk", 0.9, -4.0)


func _can_open(line: int) -> bool:
	return due() and _waiting(line) != null and not _busy(1 + line)


## The block that stands first at a line's shut gate.
func _waiting(line: int) -> Block:
	var first: Block = null
	for b: Block in _on:
		if b.mode == LINE and b.line == line and not b.through and Rules.gated(b.round_) and (first == null or b.at > first.at):
			first = b
	return first if first != null and first.at > _stop_at() - 0.1 else null


func _stop_at() -> float:
	return _bend + STOP_X - (Build.LINES[0][1] as Vector2).x


func _open_gate(line: int) -> void:
	if not _can_open(line):
		return
	_waiting(line).through = true
	sound("ri_belts_gate", "servo", 0.8, -5.0)


func _can_feed() -> bool:
	if not due() or _feed.is_empty() or int(_feed[0][0]) > _round():
		return false
	var row: Array = _feed[0][1]
	if (row[0] as Block).node.position.distance_to(Build.slot(0).origin) > 0.06:
		return false
	for b: Block in _on:
		if b.mode == LIFT or b.mode == MAIN or b.mode == RETURN and not Rules.gated(_round()):
			return false
	return _on.size() + row.size() <= (Rules.HOLDS if Rules.gated(_round()) else 1)


func _pull_lever() -> void:
	if not _can_feed():
		return
	var row: Array = _feed.pop_front()[1]
	for k: int in row.size():
		var b: Block = row[k]
		b.mode = MAIN
		b.at = -GAP * k
		b.v = 0.0
		b.through = false
		b.from = b.node.position
		_on.append(b)
	_hang_yokes()
	sound("ri_belts_lever", "clunk", 0.75, -3.0)
	sound("ri_belts_roll", "groan", 1.6, -14.0)


# --- Rolling --------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _root == null or _handles.size() < 6 or _rod == null:
		return
	var him: Node3D = lumi()
	if him == null or him.global_position.distance_squared_to(_root.global_position) > SEE_M * SEE_M:
		return
	delta = minf(delta, 0.1)
	var here: Vector3 = _root.to_local(him.global_position)
	if due() and here.length() < 16.0:
		_say_for(_round())
	for k: int in range(_on.size() - 1, -1, -1):
		_move(_on[k], delta, here)
	_seat_all(false, delta)
	_pose(delta)


## WREN's word as a round begins: once each.
func _say_for(n: int) -> void:
	var st: Dictionary = state()
	if int(st.get("said", 0)) >= n or all_done():
		return
	st["said"] = n
	EventBus.toast.emit(tr(str(step["lines"][n - 1])), "story")
	if n == 3:
		_turn[2] = 1 - _turn[0]
		st["turn"] = _turn.duplicate()
		sound("ri_belts_rod", "clunk", 0.6, -3.0)


func _move(b: Block, delta: float, here: Vector3) -> void:
	match b.mode:
		MAIN, LINE, LEAF:
			_roll(b, delta, here)
		OVER:  # from the lip to over the lid's hole
			b.at += delta
			var hole: Vector3 = Build._at(Build.HOPPERS[Rules.KINDS[b.line + b.way]], Build.DECK + 0.01)
			b.node.position = b.from.lerp(hole, smoothstep(0.0, 0.55, b.at))
			if b.at >= 0.6:
				b.at = 0.0
				b.from = b.node.position
				b.mode = SINK if Rules.KINDS[b.line + b.way] == b.kind else STUCK
				if b.mode == STUCK:
					_wrong(b)
				else:
					sound("ri_belts_drop", "thud", 0.8, -4.0)
		SINK:
			b.at += delta
			b.node.position = b.from - Vector3(0, 2.2 * b.at * b.at, 0)
			b.node.scale = Vector3.ONE * lerpf(1.0, 0.86, minf(b.at * 3.0, 1.0))
			if b.at > 0.5:
				_landed(b)
		STUCK:  # it knocks at the hole, then slides back to the plate
			b.at += delta
			var end: Vector3 = _leaf_end(b.line, b.way) + Vector3(0, 0.02, 0)
			b.node.position = b.from.lerp(end, smoothstep(0.75, 1.5, b.at)) + Vector3(0, 0.05 * absf(sin(b.at * 13.0)) * maxf(0.0, 1.0 - b.at * 2.2), 0)
			if b.at > 1.55:
				b.mode = DOWN
				b.at = 0.0
				b.from = b.node.position
				sound("ri_belts_lift", "hydraulic", 1.2, -9.0)
		DOWN:
			b.at += delta
			b.node.position = b.from - Vector3(0, (Build.DECK - Build.LOW) * smoothstep(0.0, 0.8, b.at), 0)
			if b.at > 0.85:
				b.mode = RETURN
				b.at = 0.42
				b.v = 0.0
		RETURN:
			b.v = minf(b.v + PUSH * delta, BACK)
			b.at += b.v * delta
			var way: Array = Build.LEAVES[b.line][b.way]
			var leaf: float = _length(way)
			var all: float = leaf + _line_len + _main_len
			var p: Vector2 = Build.START
			if b.at < leaf:
				p = _on_path(way, leaf - b.at)
			elif b.at < leaf + _line_len:
				p = _on_path(Build.LINES[b.line], leaf + _line_len - b.at)
			elif b.at < all:
				p = _on_path(Build.MAIN, all - b.at)
			elif not _on.any(func(o: Block) -> bool: return o.mode == LIFT):
				_lift(b)
			b.node.position = Build._at(p, Build.LOW)
		LIFT:
			b.at += delta
			b.node.position = Build._at(Build.START, lerpf(Build.LOW, Build.DECK + 0.005, smoothstep(0.7, 1.6, b.at)))
			if b.at > 1.65:
				_on.erase(b)
				b.mode = QUEUED
				_hang_yokes()


## Back at the start: the others make room for it, then it comes up.
func _lift(b: Block) -> void:
	b.mode = LIFT
	b.at = 0.0
	_feed.push_front([b.round_, [b]])
	sound("ri_belts_lift", "hydraulic", 1.0, -8.0)


func _roll(b: Block, delta: float, here: Vector3) -> void:
	var room: float = INF  # metres free ahead
	if b.mode == LINE and not b.through and Rules.gated(b.round_):
		room = _stop_at() - b.at
	for o: Block in _on:
		if o != b and o.mode in [MAIN, LINE, LEAF] and (o.mode == b.mode and (b.mode == MAIN or o.line == b.line and (b.mode == LINE or o.way == b.way)) and o.at > b.at):
			room = minf(room, o.at - b.at - GAP)
		elif o != b and b.mode == MAIN and o.mode == LINE and o.line == int(_turn[0]):
			room = minf(room, _main_len - b.at + o.at - GAP)
	# He stands on the rollers: it waits for him.
	var p: Vector3 = b.node.position
	if here.y > 0.35 and here.y < 2.0 and Vector2(here.x - p.x, here.z - p.z).length() < STAND_M:
		room = 0.0
	var most: float = minf(ROLL, sqrt(maxf(0.0, 2.0 * PUSH * maxf(0.0, room - 0.01))))
	b.v = minf(b.v + PUSH * 0.7 * delta, most)
	b.at += minf(b.v * delta, maxf(0.0, room))
	var was: Vector3 = p
	match b.mode:
		MAIN:
			if b.at >= _main_len:
				b.at -= _main_len
				b.mode = LINE
				b.line = int(_turn[0])
		LINE:
			if b.at >= _line_len:
				b.at -= _line_len
				b.mode = LEAF
				b.way = int(_turn[1 + b.line])
	var to: Vector3
	match b.mode:
		MAIN:
			to = Build._at(_on_path(Build.MAIN, b.at), Build.DECK) if b.at >= 0.0 else _down_chute(-b.at)
		LINE:
			to = Build._at(_on_path(Build.LINES[b.line], b.at), Build.DECK)
		LEAF:
			var way: Array = Build.LEAVES[b.line][b.way]
			to = Build._at(_on_path(way, b.at), Build.DECK)
			if b.at >= _length(way) - 0.42:
				b.mode = OVER
				b.at = 0.0
				b.from = to
	to.y += 0.005
	b.node.position = to
	b.node.basis = b.node.basis.slerp(Basis() if b.at >= 0.0 or b.mode != MAIN else Build.slot(1).basis, minf(1.0, 7.0 * delta))
	var gone: Vector3 = to - was
	if b.at >= 0.0 and Vector2(gone.x, gone.z).length() > 0.0005 and b.mode != MAIN:  # it turns with the track
		b.node.basis = b.node.basis.slerp(Basis(Vector3.UP, -Vector2(gone.x, gone.z).angle()), minf(1.0, 5.0 * delta))


## Still on the chute, `up` metres before its foot.
func _down_chute(up: float) -> Vector3:
	return Build.slot(0).origin.lerp(Build.slot(1).origin, up / GAP)


func _landed(b: Block) -> void:
	_on.erase(b)
	var at: Vector3 = _root.to_global(Build._at(Build.HOPPERS[b.kind], Build.DECK + 0.15))
	Vfx.burst("steam", at, Color(0.9, 0.96, 1.0, 0.7), 1.1)
	Vfx.burst("puff", at, Build.FLUID[b.kind].lerp(Color.WHITE, 0.55), 0.9)
	b.node.queue_free()
	var st: Dictionary = state()
	for load_: Array in st["left"]:
		if int(load_[0]) == b.round_ and b.kind in (load_[1] as Array):
			(load_[1] as Array).erase(b.kind)
			if (load_[1] as Array).is_empty():
				(st["left"] as Array).erase(load_)
			break
	st["miss"] = 0
	sound("ri_belts_splash", "steam", 1.1, -5.0)
	for k: int in int(step["count"]):
		if not done(k):
			finish(k)
			break
	if all_done():
		sound("ri_belts_full", "steam_breath", 1.0, -3.0)


func _wrong(b: Block) -> void:
	var st: Dictionary = state()
	st["miss"] = int(st.get("miss", 0)) + 1
	st["wrongs"] = int(st.get("wrongs", 0)) + 1
	sound("ri_belts_wrong", "thunk", 0.8, -4.0)
	EventBus.toast.emit(tr(str(step["wrong"]["text"])), "info")


# --- How it stands -------------------------------------------------------------------------------------------

func _show_all() -> void:
	for k: int in 2:
		_gate_up[k] = 0.0 if Rules.gated(_round()) and not all_done() else 1.0
	for kind: String in Build.HOPPERS:
		_levels[kind] = _in(kind)
	_fuel_level = 1.0 if all_done() else 0.0
	_hang_yokes()
	_pose(100.0)


## How full a hopper is, 0 to 1.
func _in(kind: String) -> float:
	var all: int = 0
	var left: int = 0
	for load_: Dictionary in step["loads"]:
		all += (load_["ice"] as Array).count(kind)
	for load_: Array in state()["left"]:
		left += (load_[1] as Array).count(kind)
	return float(all - left) / maxi(all, 1)


## Arrows, bars, handles, gates, plates and glasses move toward what is so now.
func _pose(delta: float) -> void:
	var quick: float = minf(1.0, delta * 9.0)
	var ends: Array = [
		[_way_of(Build.LINES[0]), _way_of(Build.LINES[1])],
		[_way_of(Build.LEAVES[0][0]), _way_of(Build.LEAVES[0][1])],
		[_way_of(Build.LEAVES[1][0]), _way_of(Build.LEAVES[1][1])]]
	for k: int in 3:
		var on: int = int(_turn[k])
		(_arrows[k] as Node3D).rotation.y = lerp_angle((_arrows[k] as Node3D).rotation.y, float(ends[k][on]), quick)
		(_blades[k] as Node3D).rotation.y = lerp_angle((_blades[k] as Node3D).rotation.y, float(ends[k][1 - on]), quick)
		var h: Node3D = _handles[k]
		h.rotation.x = lerpf(h.rotation.x, 0.42 if on == 1 else -0.42, quick)
	var gated: bool = Rules.gated(_round()) and not all_done()
	for line: int in 2:
		var open: bool = not gated
		for b: Block in _on:
			if b.mode == LINE and b.line == line and b.through and b.at < _stop_at() + 1.05:
				open = true
		_gate_up[line] = move_toward(_gate_up[line], 1.0 if open else 0.0, delta * 2.8)
		(_gates[line] as Node3D).position.y = Build.DECK + 0.62 * smoothstep(0.0, 1.0, _gate_up[line])
		(_handles[3 + line] as Node3D).rotation.z = lerpf(0.42, -0.42, _gate_up[line])
	var pulled: bool = _on.any(func(b: Block) -> bool: return b.mode == MAIN)
	var lever: Node3D = _handles[5]
	lever.rotation.z = lerpf(lever.rotation.z, -0.5 if pulled else 0.42, quick)
	_pose_plates()
	_rod_in = move_toward(_rod_in, 1.0 if Rules.linked(_round()) else 0.0, delta * 1.2)
	_pose_rod()
	for kind: String in _glasses:
		_levels[kind] = move_toward(_levels[kind], _in(kind), delta * 0.25)
		(_glasses[kind] as Node3D).scale.y = maxf(0.02, 1.46 * float(_levels[kind]))
		(_glasses[kind] as Node3D).visible = float(_levels[kind]) > 0.01
	if all_done():
		_fuel_level = move_toward(_fuel_level, 1.0, delta * 0.22)
	_fuel.scale.y = maxf(0.02, 1.7 * _fuel_level)
	_fuel.visible = _fuel_level > 0.01
	if _smoke != null and _smoke.emitting != (_fuel_level > 0.6):
		_smoke.emitting = _fuel_level > 0.6


static func _way_of(pts: Array) -> float:
	return -((pts[1] as Vector2) - (pts[0] as Vector2)).angle()


## A plate is under its block on the way down, and up at the chute.
func _pose_plates() -> void:
	for id: String in _plates:
		var y: float = Build.DECK - 0.01
		for b: Block in _on:
			if b.mode == DOWN and id == "%d%d" % [b.line, b.way]:
				y = b.node.position.y - 0.03
			elif b.mode == RETURN and b.at < 1.4 and id == "%d%d" % [b.line, b.way]:
				y = Build.LOW - 0.03
			elif b.mode == LIFT and id == "feed":
				y = maxf(Build.LOW - 0.03, b.node.position.y - 0.03) if b.at > 0.5 else lerpf(Build.DECK, Build.LOW - 0.03, b.at * 2.0)
		(_plates[id] as Node3D).position.y = y


## Loose, the rod lies a little to the side; joined, it goes to and fro as the points turn.
func _pose_rod() -> void:
	var a: Vector2 = Build.HANDLES[0] + Vector2(0.32, 0.22)
	var c: Vector2 = Build.HANDLES[2] + Vector2(-0.36, 0.0)
	var d: Vector2 = (c - a).normalized()
	var to: float = (0.09 if int(_turn[0]) == 1 else -0.09) * _rod_in
	var off: Vector2 = Vector2(0.35, -0.75) * (1.0 - _rod_in)
	_rod.position = _rod.position.lerp(Build._at(a + d * to + off, Build.DECK), 0.2 if _rod_in >= 1.0 else 1.0)


# --- The card ---------------------------------------------------------------------------------------------------

func _table() -> Dictionary:
	var wait: Array = [[], []]
	var sorted: Array = _on.duplicate()
	sorted.sort_custom(func(p: Block, q: Block) -> bool: return p.at > q.at)
	for b: Block in sorted:
		if b.mode == LINE and not b.through:
			(wait[b.line] as Array).append(b.kind)
	var feed: Array = []
	for load_: Array in _feed:
		feed.append([load_[0], (load_[1] as Array).map(func(b: Block) -> String: return b.kind)])
	return {"turn": _turn.duplicate(), "feed": feed, "wait": wait}


## Nothing on its way: what is on the line stands at a gate.
func _still() -> bool:
	for b: Block in _on:
		if b.mode != LINE or b.through or not Rules.gated(b.round_) or b.v > 0.05:
			return false
	return true


func _next() -> Array:
	return Rules.next_act(_table(), _round()) if _still() else []


func focus() -> Dictionary:
	if all_done() or _root == null or _handles.size() < 6 or DevHooks.has("belts-keys"):
		return {}
	var at: Node3D = _handles[5]
	var text: String = str(step["text"])
	if _still():
		var first: bool = done_count() == 0 and int(state().get("wrongs", 0)) == 0
		var next: Array = _next() if first or int(state().get("miss", 0)) >= int(step.get("hint_after", 2)) else []
		if not next.is_empty() and next[0] == "turn":
			at = _handles[int(next[1])]
			text = str(step["points"]["text"] if first else step["points"]["hint"])
		elif _waiting(0) != null or _waiting(1) != null:
			at = _handles[3 if _waiting(0) != null else 4]
			text = str(step["gate"]["text"])
	return {"pos": at.global_position, "text": says(text)}


## The test player: the next right thing, through the same calls as E.
func use_focus() -> void:
	var next: Array = _next()
	if next.is_empty():
		return
	match str(next[0]):
		"turn":
			_turn_point(int(next[1]))
		"feed":
			_pull_lever()
		"gate":
			_open_gate(int(next[1]))


# --- Pictures -----------------------------------------------------------------------------------------------------

func stage_shots() -> Array:
	var g: Callable = func(x: float, y: float, z: float) -> Vector3: return _root.to_global(Vector3(x, y, z))
	var on_deck: Callable = func() -> void: _stand_lumi(Vector3(-1.9, Build.DECK, 0.55), 1.2)
	return [
		{"name": "arrive", "set": func() -> void: _stand_lumi(Vector3(0.9, 0, 8.0), PI), "eye": g.call(0.9, 5.2, 16.5), "look": g.call(0.4, 1.2, 2.0)},
		{"name": "deck", "set": on_deck, "eye": g.call(-8.8, 5.6, 2.6), "look": g.call(1.5, 0.9, -0.3)},
		{"name": "hoppers", "set": on_deck, "eye": g.call(0.4, 2.7, 0.2), "look": g.call(6.5, 1.5, -1.2)},
		{"name": "feed", "set": on_deck, "eye": g.call(-3.0, 3.0, 5.5), "look": g.call(-8.4, 1.4, 0)},
		{"name": "top", "eye": g.call(-0.5, 17.0, 6.0), "look": g.call(-0.5, 0, 0)},
		{"name": "rolling", "set": _shot_roll, "eye": g.call(-5.5, 4.6, 5.5), "look": g.call(1.5, 0.9, -1.0), "wait": 0.05},
		{"name": "play", "set": on_deck, "eye": g.call(-9.6, 4.6, 0.6), "look": g.call(-1.9, 1.9, 0.5)},
		{"name": "wrong", "set": _shot_wrong, "eye": g.call(0.5, 3.4, 1.4), "look": g.call(5.0, 0.7, -3.4), "wait": 0.05},
		{"name": "night", "set": on_deck, "eye": g.call(-8.8, 5.6, 2.6), "look": g.call(1.5, 0.9, -0.3), "night": true},
		{"name": "pair", "set": _shot_at.bind(3), "eye": g.call(-3.6, 3.0, 5.0), "look": g.call(-7.6, 1.2, 0)},
		{"name": "round3", "set": _shot_at.bind(5), "eye": g.call(-9.6, 4.6, 0.6), "look": g.call(-1.9, 1.9, 0.5)},
		{"name": "end", "set": _shot_at.bind(9), "eye": g.call(0.2, 3.4, 3.4), "look": g.call(8.0, 1.9, -0.6), "wait": 6.0},
		{"name": "end_far", "eye": g.call(-7.0, 5.2, 12.5), "look": g.call(2.4, 1.2, 0.0)},
	]


func _stand_lumi(at: Vector3, yaw: float) -> void:
	lumi().global_transform = _root.global_transform * Transform3D(Basis(Vector3.UP, yaw), at)


## Built again as after a loaded save with n blocks in.
func _shot_at(n: int) -> void:
	state()["done"] = range(n)
	state().erase("left")
	_feed.clear()
	_on.clear()
	for list: Array in [_arrows, _blades, _handles, _gates, _yokes]:
		list.clear()
	_root.free()
	await lay_out()
	_stand_lumi(Vector3(-1.9, Build.DECK, 0.55), 1.2)
	await get_tree().create_timer(1.5).timeout


func _shot_wrong() -> void:
	while not _still():
		await get_tree().process_frame
	_turn[1] = 0 if (_feed[0][1][0] as Block).kind == "blue" else 1
	_turn[0] = 0
	_pull_lever()
	while not _on.any(func(b: Block) -> bool: return b.mode == DOWN and b.at > 0.45):
		await get_tree().process_frame


func _shot_roll() -> void:
	_stand_lumi(Vector3(-1.9, Build.DECK, 0.55), 1.2)
	for k: int in 12:
		if _on.is_empty():
			use_focus()
			await get_tree().create_timer(0.5).timeout
	await get_tree().create_timer(1.7).timeout

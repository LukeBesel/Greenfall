extends "res://planet/planets/rime/tales/tale.gd"
## The midwinter hall. Every midwinter the crews of Rime sawed blocks from the lake and built one hall
## of ice; the last one was never finished. Lumi finishes it: a block he pushes slides over the smooth
## ice until something stops it, and a board whose marks are all filled is a course of the hall.
##
## The rules are hall_board.gd, the boards and notes hall.json, the looks hall_props.gd.
## Steps: rime_hall_bell, rime_hall_1 .. 8 (a board each, target = its marks), rime_hall_lamps,
## rime_hall_feast. Which board is laid follows from what the card has counted (board_now), so a step
## and its board can't come apart.
## state: "board" the one `at` belongs to, "at" where its pieces rest (hall_board.gd; also while one
## still slides), "undo" the positions before, "again" how often it was started again, "lamps" "01101".

const Rules := preload("res://planet/planets/rime/tales/hall_board.gd")
const Props := preload("res://planet/planets/rime/tales/hall_props.gd")
const PATH: String = "res://planet/planets/rime/tales/hall.json"
const AURORA := preload("res://planet/planets/rime/rime_aurora.gdshader")
const ICE_ID: String = "hall"
const SITE: int = 3
const RADIUS: float = 26.0
const CELL: float = 2.4
const BOARD := Vector2(0.0, 9.6)       # the board's middle on the ice; the hall stands behind it
const HALL := Vector2(0.0, -13.0)
const BELL := Vector2(-13.8, 7.0)
const SIGN := Vector2(-13.8, 12.4)
const CRATE := Vector2(13.8, 9.6)
const YARD_LAMPS: Dictionary = {2: Vector2(13.6, 3.6), 4: Vector2(-13.6, 2.4), 5: Vector2(13.6, 15.0), 7: Vector2(-13.2, 16.6)}  # lit after that board
const TABLE_Z: float = -0.7            # in the hall's own frame
const SPEED: float = 8.0               # a block on smooth ice, metres a second
const BACK_SPEED: float = 14.0         # put back by the bell
const REACH_M: float = 1.3             # from a block's side to Lumi's middle
const UNDO_MAX: int = 120
const HINT_S: float = 90.0
const AGAIN_MAX: int = 3
const LAMPS: int = 5
const NIGHT: float = 0.02              # the hour of the last scene
const LOW_EXTRA: float = 0.45  # m
const KINDS: Array[String] = ["block", "long", "long", "key"]

var cfg: Dictionary = {}
var boards: Array[Dictionary] = []

var _ice: Ice
var _b: Dictionary = {}                # the board that is laid, {} for none
var _ground: Node3D                    # its kerb, marks, stakes and blocks
var _blocks: Array[Dictionary] = []    # {"node", "body", "goal": Vector2, "v", "back", "cell"}
var _marks: Array = []                 # [node empty, node filled] a mark
var _holes: Dictionary = {}            # cell -> [node open, node filled, body]
var _hall: Node3D
var _hall_stage: int = -1
var _lamps: Array[Node3D] = []
var _yard: Dictionary = {}
var _bell: Node3D
var _crate: Node3D
var _table: Node3D
var _hand: Node3D                      # stands by Lumi while he can push: what E is registered on
var _aim: Dictionary = {}
var _hoist: Tween
var _round: Array[Vector3] = []        # x, z and radius of what stands about on the ice, for the test player
var _busy: bool = false                # a course is on its way to the hall, or the last scene plays
var _since: float = 0.0                # seconds without a push that helps
var _known: Dictionary = {}            # str(at) -> the shortest way from there
var _asked: String = ""
static var _pale_mat: StandardMaterial3D

var _box: Dictionary = {}              # what the solver's thread is given and gives back
var _task: int = -1


func _init() -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	for d: Dictionary in cfg["boards"]:
		var b: Dictionary = Rules.parse(d["rows"])
		b["way"] = (d["way"] as Array).map(func(m: Array) -> Array: return [int(m[0]), int(m[1])])
		boards.append(b)


func _exit_tree() -> void:
	_box["stop"] = true
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


static func key_of(n: int) -> String:
	return "rime_hall_%d" % (n + 1)


## The board to play now: -1 before the bell is rung, boards.size() when the hall is built.
func board_now() -> int:
	if counted("rime_hall_bell") < 1:
		return -1
	for n: int in boards.size():
		if counted(key_of(n)) < (boards[n]["marks"] as Array).size():
			return n
	return boards.size()


func _wake() -> void:
	state["board"] = int(state.get("board", -1))
	state["at"] = _ints(state.get("at", []))
	state["undo"] = (state.get("undo", []) as Array).map(_ints)
	state["again"] = int(state.get("again", 0))
	state["lamps"] = str(state.get("lamps", "")).rpad(LAMPS, "0")
	if state["board"] >= 0 and state["board"] < boards.size() and (state["at"] as Array).size() != (boards[state["board"]]["start"] as Array).size():
		state["board"] = -1  # not this board's pieces: it is laid afresh


static func _ints(a: Array) -> Array:
	return a.map(func(v: Variant) -> int: return int(v))


func _tend() -> void:
	_ice = ice(ICE_ID, SITE, RADIUS)
	if _ice == null:
		return
	_solver_done()
	if _busy:
		return
	var n: int = board_now()
	if state["board"] != n:
		_start(n)
	_tend_hall()


# --- On the ice --------------------------------------------------------------------------------------

func _dress(ice_: Ice, _name: String) -> void:
	_ice = ice_
	_put(Props.dress(RADIUS, 11), Vector2.ZERO)
	_bell = _put(Props.bell(), BELL, PI * 0.5)
	usable(_bell, 2.7, _bell_words, _ring, _can_ring)
	usable(_put(Props.sign_board(), SIGN, PI * 0.5), 2.5, tr("start this board again"), _again, _can_restart)
	_crate = _put(_crate_node(), CRATE, -0.5)
	usable(_crate, 2.6, tr("read the note"), _read_note, func() -> bool: return _note() >= 0 and not _busy)
	_hand = Node3D.new()
	_hand.visible = false
	ice_.add_child(_hand)
	usable(_hand, 1.0, tr("push the block"), _push_aimed)
	_show_hall()
	_show_yard()
	if state["board"] >= 0 and state["board"] < boards.size():
		_lay(false)


func _undress(_name: String) -> void:
	_ice = null
	_ground = null
	_hall = null
	_table = null
	_b = {}
	_blocks.clear()
	_marks.clear()
	_holes.clear()
	_lamps.clear()
	_yard.clear()
	_round.clear()
	_hall_stage = -1
	_busy = false
	_aim = {}


func _put(n: Node3D, q: Vector2, yaw: float = 0.0, parent: Node3D = null) -> Node3D:
	(parent if parent != null else _ice as Node3D).add_child(n)
	n.position = Vector3(q.x, 0.0, q.y)
	n.rotation.y = yaw
	_solid(n, StaticBody3D.new())
	if n.get_parent() == _ice:
		for b: Array in n.get_meta("solid", []):
			var at: Vector3 = n.transform * (b[0] as Transform3D).origin
			if (b[1] as Vector3).length() < 5.0:
				_round.append(Vector3(at.x, at.z, Vector2(b[1].x, b[1].z).length() * 0.5))
	return n


## The boxes a thing says it is solid with.
func _solid(n: Node3D, body: PhysicsBody3D) -> PhysicsBody3D:
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	for s: Array in n.get_meta("solid", []):
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = s[1]
		shape.shape = box
		shape.transform = s[0]
		# The camera climbs over a block or a wall right behind Lumi (they hid him while he pushed). To it a
		# block is a little taller than it is: past its edge only his head showed.
		if box.size.y >= 1.0 and box.size.y < 1.5 and shape.position.y < 1.0:
			YardArt.view_wall(n, box.size + Vector3(0, LOW_EXTRA, 0), shape.position + Vector3(0, LOW_EXTRA * 0.5, 0))
		elif box.size.y >= 1.0 and maxf(box.size.x, box.size.z) >= 0.6:
			shape.add_to_group(&"view_wall")
		body.add_child(shape)
	n.add_child(body)
	return body


func _crate_node() -> Node3D:
	var b := KitMesh.Builder.new(31, {}, "repaired")
	KitProps.crate(b, KitMesh.xf(Vector3.ZERO), Vector3(1.2, 0.8, 0.9), "wood:#8f6a47")
	b.box("paint:#efe6cf", Vector3(0.34, 0.012, 0.44), KitMesh.xf(Vector3(0.05, 0.81, 0.05), Vector3(0, 14, 0)), 0.002)
	b.cyl("dark_steel", 0.07, 0.05, KitMesh.xf(Vector3(0.12, 0.81, -0.08)), 0.01, 10)
	var n := Node3D.new()
	n.add_child(KitMesh.instance(b, "repaired", false))
	n.set_meta("solid", [[Transform3D(Basis(), Vector3(0, 0.4, 0)), Vector3(1.2, 0.8, 0.9)]])
	return n


func _snd(name_: String, stand_in: String, pitch: float = 1.0, db: float = 0.0) -> void:
	Audio.play(name_ if Audio.has_sound(name_) else stand_in, pitch, db)


# --- The board ----------------------------------------------------------------------------------------

func _playing() -> bool:
	return not _busy and not _b.is_empty()


## A new board (or none, once the hall is built): its blocks come sliding in from the lake.
func _start(n: int) -> void:
	state["board"] = n
	state["undo"] = []
	state["again"] = 0
	state["at"] = []
	_since = 0.0
	if n >= 0 and n < boards.size():
		state["at"] = (boards[n]["start"] as Array).duplicate()
		_lay(true)
	elif _ground != null:
		_clear_board()
	keep()


func _clear_board() -> void:
	_ground.queue_free()
	_ground = null
	_b = {}
	_blocks.clear()
	_marks.clear()
	_holes.clear()
	_aim = {}


## A cell's middle, metres from the board's.
func _xy(c: int) -> Vector2:
	var w: int = _b["w"]
	@warning_ignore("integer_division")
	return Vector2(c % w - (w - 1) * 0.5, c / w - (int(_b["h"]) - 1) * 0.5) * CELL


## Where a piece's middle is when it lies on this cell (or in the hole there).
func _spot(i: int, cell: int) -> Vector2:
	var q: Vector2 = _xy(cell if cell >= 0 else -1 - cell)
	match int(_b["kinds"][i]):
		Rules.LONG_X: return q + Vector2(CELL * 0.5, 0.0)
		Rules.LONG_Z: return q + Vector2(0.0, CELL * 0.5)
	return q


func _half(i: int) -> Vector2:
	return _half_of(_b["kinds"][i])


static func _half_of(kind: int) -> Vector2:
	match kind:
		Rules.LONG_X: return Vector2(2.05, 0.85)
		Rules.LONG_Z: return Vector2(0.85, 2.05)
	return Vector2(0.85, 0.85)


## The ice in a mark is swept pale, so that it is seen from the other end of the board.
static func _pale(half: Vector2, q: Vector2) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = half * 2.0
	mi.mesh = plane
	mi.position = Vector3(q.x, 0.008, q.y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _pale_mat == null:
		_pale_mat = StandardMaterial3D.new()
		_pale_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_pale_mat.albedo_color = Color(0.75, 0.9, 1.0, 0.3)
		_pale_mat.roughness = 0.6
	mi.material_override = _pale_mat
	return mi


func _lay(arrive: bool) -> void:
	if _ground != null:
		_clear_board()
	_b = boards[state["board"]]
	_known.clear()
	_learn(_b["start"], _b["way"])
	_ground = Node3D.new()
	_ground.name = "Board"
	_ice.add_child(_ground)
	_ground.position = Vector3(BOARD.x, 0.0, BOARD.y)
	_put(Props.kerb(Vector2(_b["w"], _b["h"]) * CELL * 0.5), Vector2.ZERO, 0.0, _ground)
	for c: int in (_b["floor"] as PackedInt32Array).size():
		match int(_b["floor"][c]):
			Rules.STAKE:
				var stake: Node3D = Props.stake()  # with the snow at its foot: no room between it and a block
				stake.set_meta("solid", [[Transform3D(Basis(Vector3.UP, -c * 1.3), Vector3(0, 0.5, 0)), Vector3(1.15, 1.0, 1.15)]])
				_put(stake, _xy(c), c * 1.3, _ground)
			Rules.ROUGH:
				_put(Props.rough(Vector2.ONE * CELL), _xy(c), 0.0, _ground)
			Rules.HOLE:
				var open: Node3D = Props.hole(false)
				open.set_meta("solid", [[Transform3D(Basis(), Vector3(0, 0.5, 0)), Vector3(1.5, 1.0, 1.5)]])
				_put(open, _xy(c), 0.0, _ground)
				_holes[c] = [open, _put(Props.hole(true), _xy(c), 0.0, _ground), open.get_child(open.get_child_count() - 1)]
	for m: Dictionary in _b["marks"]:
		var pair: Array = []
		for full: bool in [false, true]:
			var q: Vector2 = _xy(m["cell"])
			if m["kind"] == Rules.LONG_X:
				q.x += CELL * 0.5
			elif m["kind"] == Rules.LONG_Z:
				q.y += CELL * 0.5
			if not full:
				_ground.add_child(_pale(_half_of(m["kind"]) + Vector2.ONE * 0.1, q))
			pair.append(_put(Props.mark(KINDS[m["kind"]], full), q, PI * 0.5 if m["kind"] == Rules.LONG_X else 0.0, _ground))
		_marks.append(pair)
	for i: int in (state["at"] as Array).size():
		var n: Node3D = Props.block(KINDS[_b["kinds"][i]])
		var spot: Vector2 = _spot(i, state["at"][i])
		_ground.add_child(n)
		n.rotation.y = PI * 0.5 if _b["kinds"][i] == Rules.LONG_X else 0.0
		var from: Vector2 = spot
		if arrive:  # over the kerb's gaps from the nearer side of the lake
			from.x = 15.5 * (1.0 if spot.x > 0.0 else -1.0)
		n.position = Vector3(from.x, 0.0, from.y)
		var body: PhysicsBody3D = AnimatableBody3D.new()
		(body as AnimatableBody3D).sync_to_physics = false
		_solid(n, body)
		_blocks.append({"node": n, "body": body, "goal": spot, "v": 0.0, "back": arrive, "cell": state["at"][i], "wait": 0.3 * i if arrive else 0.0})
		if state["at"][i] < 0:
			n.visible = false
	_refresh()


## Marks and holes as the blocks that lie still have left them; who is solid.
func _refresh() -> void:
	var lies: Array = []
	for i: int in _blocks.size():
		var bl: Dictionary = _blocks[i]
		lies.append(bl["cell"] if not _moves(bl) else 1 << 20)
		var on: bool = int(bl["cell"]) >= 0 and not bool(bl["back"])
		for s: Node in (bl["body"] as Node).get_children():
			(s as CollisionShape3D).set_deferred("disabled", not on)
	var set_down: int = 0
	for k: int in _marks.size():
		var full: bool = Rules.filled(_b, lies, _b["marks"][k])
		set_down += int(full)
		(_marks[k][0] as Node3D).visible = not full
		(_marks[k][1] as Node3D).visible = full
	_tell(set_down)
	for c: int in _holes:
		var full: bool = lies.has(-1 - c)
		(_holes[c][0] as Node3D).visible = not full
		(_holes[c][1] as Node3D).visible = full
		for s: Node in (_holes[c][2] as Node).get_children():
			(s as CollisionShape3D).set_deferred("disabled", full)


## The card counts the marks that are covered now, and takes one back when its block is pushed on. Only
## _finish() counts a board as full: the next one is laid after that.
func _tell(set_down: int) -> void:
	var n: int = state["board"]
	if _busy or n != board_now():
		return
	GameState.stats[key_of(n)] = mini(set_down, (_b["marks"] as Array).size() - 1)


static func _moves(bl: Dictionary) -> bool:
	var p: Vector3 = (bl["node"] as Node3D).position
	return Vector2(p.x, p.z).distance_squared_to(bl["goal"]) > 0.0001


func _any_moves() -> bool:
	return _blocks.any(_moves)


func _live(delta: float) -> void:
	if _ice == null or not is_instance_valid(_ice):
		return
	var loud: float = 0.0
	for i: int in _blocks.size():
		if _moves(_blocks[i]):
			loud = maxf(loud, _glide(i, delta))
	Audio.loop("ice_slide", loud, 0.9 + 0.2 * loud)
	if _hand != null:
		_aim = _aimed() if _playing() and not _any_moves() else {}
		_hand.visible = not _aim.is_empty()
		if _hand.visible:
			_hand.global_position = lumi().global_position
	if not _playing() or _any_moves():
		return
	if Rules.solved(_b, state["at"]):
		_finish()
		return
	_make_way()
	if _ice.on(lumi().global_position).length() < RADIUS + 10.0:
		_since += delta
	_hint()


## One frame of a block's way to where it already counts as lying. Returns how loud it slides, 0..1.
func _glide(i: int, delta: float) -> float:
	var bl: Dictionary = _blocks[i]
	bl["wait"] = float(bl["wait"]) - delta
	if float(bl["wait"]) > 0.0:
		return 0.0
	var node: Node3D = bl["node"]
	var here := Vector2(node.position.x, node.position.z)
	var left: Vector2 = (bl["goal"] as Vector2) - here
	var way: Vector2 = left.normalized()
	if not bool(bl["back"]):  # it stops short of Lumi and goes on when he has stepped aside
		var to: Vector2 = _ice.on(lumi().global_position) - BOARD - here
		var half: Vector2 = _half(i)
		var ahead: float = to.dot(way) - absf(half.dot(way.abs()))
		if ahead > -0.2 and ahead < 1.1 and absf(to.cross(way)) < absf(half.dot(Vector2(way.y, way.x).abs())) + 0.6:
			bl["v"] = 0.0
			return 0.0
	var top: float = BACK_SPEED if bool(bl["back"]) else SPEED
	bl["v"] = move_toward(float(bl["v"]), top, delta * 26.0)
	if bool(bl["back"]):
		bl["v"] = minf(float(bl["v"]), 0.8 + left.length() * 4.0)
	here = here.move_toward(bl["goal"], float(bl["v"]) * delta)
	node.position = Vector3(here.x, 0.0, here.y)
	if not _moves(bl):
		node.position = Vector3(bl["goal"].x, 0.0, bl["goal"].y)
		_rests(i)
	return clampf(float(bl["v"]) / SPEED, 0.0, 1.0) * (0.5 if bool(bl["back"]) else 1.0)


func _rests(i: int) -> void:
	var bl: Dictionary = _blocks[i]
	var was_back: bool = bl["back"]
	bl["back"] = false
	bl["v"] = 0.0
	var node: Node3D = bl["node"]
	if int(bl["cell"]) < 0:
		_snd("ice_stop", "thud", 0.7, -5.0)
		var tw: Tween = node.create_tween()
		bl["sink"] = tw
		tw.tween_property(node, "position:y", -1.22, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void: node.visible = false)
		Vfx.burst("dust", node.global_position + node.global_basis.y * 0.3, Color(0.85, 0.93, 1.0, 0.6), 0.9)
	elif not was_back:
		_snd("ice_stop", "thud", randf_range(0.94, 1.06), -5.0)
	_refresh()
	for m: Dictionary in _b["marks"]:
		if not was_back and int(m["cell"]) == int(bl["cell"]) and int(m["kind"]) == int(_b["kinds"][i]):
			_snd("ice_ring", "chime", 1.0, -9.0)


## A block that came to lie where Lumi stands (a save closed while it slid) sets him beside it.
func _make_way() -> void:
	var q: Vector2 = _ice.on(lumi().global_position) - BOARD
	for i: int in _blocks.size():
		if int(_blocks[i]["cell"]) < 0:
			continue
		var d: Vector2 = q - (_blocks[i]["goal"] as Vector2)
		var h: Vector2 = _half(i)
		if absf(d.x) < h.x + 0.2 and absf(d.y) < h.y + 0.2:
			var free: Dictionary = Rules.reach(_b, state["at"], 0)
			var best: Vector2 = Vector2.INF
			for wc: int in free:
				var p: Vector2 = _walk_spot(wc)
				if p.distance_to(q) < best.distance_to(q):
					best = p
			_set_lumi(best + BOARD, q - best)
			return


func _set_lumi(q: Vector2, look: Vector2) -> void:
	if lumi().has_method("place_on_sphere"):
		lumi().call("place_on_sphere", _ice.at(q, 0.1), (_ice.global_basis * Vector3(look.x, 0.0, look.y)).normalized())


func _walk_spot(wc: int) -> Vector2:
	var p: Vector2i = Rules.walk_xy(_b, wc)
	return Vector2(p.x - (int(_b["w"]) - 1) * 0.5, p.y - (int(_b["h"]) - 1) * 0.5) * CELL


func _lumi_cell() -> int:
	var q: Vector2 = (_ice.on(lumi().global_position) - BOARD) / CELL
	return Rules.walk_cell(_b, roundi(q.x + (int(_b["w"]) - 1) * 0.5), roundi(q.y + (int(_b["h"]) - 1) * 0.5))


# --- Pushing ------------------------------------------------------------------------------------------

## The block Lumi stands at and the way it would go: straight away from him.
func _aimed() -> Dictionary:
	var q: Vector2 = _ice.on(lumi().global_position) - BOARD
	var face := Vector2.ZERO
	if lumi().has_method("forward"):
		var f: Vector3 = _ice.global_basis.inverse() * (lumi().call("forward") as Vector3)
		face = Vector2(f.x, f.z)
	var best: Dictionary = {}
	var best_d: float = INF
	for i: int in _blocks.size():
		if int(_blocks[i]["cell"]) < 0:
			continue
		var d: Vector2 = q - (_blocks[i]["goal"] as Vector2)
		var h: Vector2 = _half(i)
		for dir: int in 4:
			var way := Vector2(Rules.DIRS[dir])
			var gap: float = -d.dot(way) - h.dot(way.abs())
			if gap < 0.0 or gap > REACH_M or absf(d.cross(way)) > h.dot(Vector2(way.y, way.x).abs()) + 0.1:
				continue
			var cost: float = gap - 0.4 * face.dot(way)  # between two blocks: the one he looks at
			if cost < best_d:
				best_d = cost
				best = {"i": i, "dir": dir}
	return best


func _push_aimed() -> void:
	if not _aim.is_empty():
		push(_aim["i"], _aim["dir"])


## Pushes piece `i`. It counts as lying at its end at once; the picture follows (_glide).
func push(i: int, dir: int) -> void:
	if not _playing() or _any_moves():
		return
	var at: Array = state["at"]
	var to: int = Rules.slide(_b, at, i, dir)
	if to == at[i]:
		_nudge(i, dir)
		return
	var left: int = (_known[str(at)] as Array).size() if _known.get(str(at)) is Array else -1
	_remember_board()
	at[i] = to
	var helps: bool = left > 0 and _known.get(str(at)) is Array and (_known[str(at)] as Array).size() < left
	_since = 0.0 if helps else minf(_since, HINT_S - 30.0)
	if helps:
		state["again"] = 0
	_glow(-1)
	keep()
	_blocks[i].merge({"cell": to, "goal": _spot(i, to), "v": 1.5, "back": false, "wait": 0.0}, true)
	_refresh()
	_snd("ice_push", "clank", randf_range(0.95, 1.05), -7.0)


## It can't go that way: it knocks against what is behind it.
func _nudge(i: int, dir: int) -> void:
	_snd("ice_stop", "thud", 1.25, -11.0)
	var ice_: Node3D = (_blocks[i]["node"] as Node3D).get_node_or_null("Ice")
	if ice_ != null:
		var way: Vector3 = (_blocks[i]["node"] as Node3D).basis.inverse() * Vector3(Rules.DIRS[dir].x, 0.0, Rules.DIRS[dir].y)
		var tw: Tween = ice_.create_tween()
		tw.tween_property(ice_, "position", way * 0.05, 0.06)
		tw.tween_property(ice_, "position", Vector3.ZERO, 0.16)


## A restart is a move too. Keep the same limit when a save already has a long history.
func _remember_board() -> void:
	var undo: Array = state["undo"]
	undo.append((state["at"] as Array).duplicate())
	if undo.size() > UNDO_MAX:
		state["undo"] = undo.slice(-UNDO_MAX)


func _can_ring() -> bool:
	return not _busy and (board_now() < 0 or (_playing() and not _any_moves() and not (state["undo"] as Array).is_empty()))


func _can_restart() -> bool:
	return _playing() and not _any_moves() and state["at"] != _b["start"]


func _bell_words() -> String:
	return tr("ring the camp bell") if board_now() < 0 else tr("take back the last push")


func _ring() -> void:
	if not _can_ring():
		return
	_sway()
	_snd("camp_bell", "chime", 1.0 if board_now() < 0 else 1.12, -4.0)
	if board_now() < 0:
		count("rime_hall_bell", 1)
	else:
		_back_to((state["undo"] as Array).pop_back())


## The blocks lie as when the board was laid. The bell can take this back too.
func _again() -> void:
	if not _can_restart():
		return
	_remember_board()
	state["again"] = int(state["again"]) + 1
	_snd("ice_push", "clank", 0.8, -7.0)
	_back_to((_b["start"] as Array).duplicate())


func _back_to(at: Array) -> void:
	state["at"] = at
	keep()
	_glow(-1)
	for i: int in at.size():
		var node: Node3D = _blocks[i]["node"]
		if int(_blocks[i]["cell"]) < 0 and at[i] >= 0:
			var sink: Tween = _blocks[i].get("sink") as Tween
			if sink != null:
				sink.kill()  # still going down: at its end it would hide the block that is back on the board
			node.visible = true
			node.position.y = 0.0
		if _blocks[i]["cell"] != at[i]:
			_blocks[i].merge({"cell": at[i], "goal": _spot(i, at[i]), "v": 0.0, "back": true, "wait": 0.0}, true)
	_refresh()


func _sway() -> void:
	var swing: Node3D = _bell.get_node_or_null("Swing")
	if swing == null:
		return
	var tw: Tween = swing.create_tween()
	for k: int in 7:
		tw.tween_property(swing, "rotation:x", (0.5 if k % 2 == 0 else -0.5) * (1.0 - k / 7.0), 0.36).set_trans(Tween.TRANS_SINE)
	tw.tween_property(swing, "rotation:x", 0.0, 0.4).set_trans(Tween.TRANS_SINE)


# --- The next right push: the soft glow, and the test player -----------------------------------------

func _learn(at: Array, way: Array) -> void:
	var s: Array = at.duplicate()
	for k: int in way.size():
		_known[str(s)] = way.slice(k)
		s[way[k][0]] = Rules.slide(_b, s, way[k][0], way[k][1])


## The shortest way from here: an Array, null for "there is none", or "wait" while the solver looks.
func _way() -> Variant:
	var key: String = str(state["at"])
	if _known.has(key):
		return _known[key]
	if _task < 0:
		_asked = key
		_box = {"at": (state["at"] as Array).duplicate(), "board": state["board"]}
		var box: Dictionary = _box
		var b: Dictionary = _b
		var from: int = _lumi_cell()
		_task = WorkerThreadPool.add_task(func() -> void: box["way"] = Rules.solve(b, box["at"], from, box), false, "midwinter hall")
	return "wait"


func _solver_done() -> void:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if _box.get("board") != state["board"] or _b.is_empty():
		return
	if _box.get("way") is Array:
		_learn(_box["at"], _box["way"])
	elif not _box.has("stop"):
		_known[_asked] = null


## After a while without a push that helps, or after three fresh starts: the block to push next glows.
## Which way it must go is not said. Where nothing helps any more, the bell sways instead.
func _hint() -> void:
	if _since < HINT_S and int(state["again"]) < AGAIN_MAX:
		if _since > HINT_S * 0.4:
			_way()  # a big board takes the solver a while
		return
	var way: Variant = _way()
	if way is Array and not (way as Array).is_empty():
		_glow(way[0][0])
	elif way == null and _since >= HINT_S:
		_since = HINT_S - 30.0
		_sway()
		_snd("camp_bell", "chime", 1.0, -16.0)


func _glow(which: int) -> void:
	for i: int in _blocks.size():
		var g: Node3D = (_blocks[i]["node"] as Node3D).get_node_or_null("Glow")
		if g == null or g.visible == (i == which):
			continue
		g.visible = i == which
		if i != which:
			g.get_node("Lamp").queue_free()
			continue
		var lamp := OmniLight3D.new()  # the glow at its foot is hidden from where the block stands in the way
		lamp.name = "Lamp"
		lamp.light_color = Color(0.6, 0.9, 1.0)
		lamp.omni_range = 4.2
		lamp.light_energy = 0.0
		lamp.position.y = 2.1
		g.add_child(lamp)
		var tw: Tween = lamp.create_tween().set_loops()
		tw.tween_property(lamp, "light_energy", 1.8, 1.6).set_trans(Tween.TRANS_SINE)
		tw.tween_property(lamp, "light_energy", 0.7, 1.6).set_trans(Tween.TRANS_SINE)


# --- The hall ------------------------------------------------------------------------------------------

func _hall_at(local: Vector3) -> Vector3:
	return _ice.at(HALL + Vector2(local.x, local.z), local.y)


## How much of the hall stands: a course for each board that is done.
func stage() -> int:
	return clampi(board_now(), 0, boards.size())


func _show_hall() -> void:
	if _hall != null:
		_hall.queue_free()
	_hall_stage = stage()
	_hall = _put(Props.hall(_hall_stage), HALL)
	_lamps.clear()
	if _hall_stage == boards.size():
		for i: int in LAMPS:
			_lamps.append(null)
			_show_lamp(i)
		if not str(state["lamps"]).contains("0"):
			_show_table()


func _show_lamp(i: int) -> void:
	if _lamps[i] != null:
		unusable(_lamps[i])
		_lamps[i].queue_free()
	var lit: bool = str(state["lamps"])[i] == "1"
	var at: Vector3 = Props.lamp_spots()[i]
	_lamps[i] = _put(Props.lamp(lit), Vector2(at.x, at.z), 0.0 if i == LAMPS - 1 else (PI * 0.5 if at.x < 0.0 else -PI * 0.5), _hall)
	if lit:
		Props.set_lamp_light(_hall, i, 1.0)
	else:
		usable(_lamps[i], 2.0, tr("light the lamp"), _light_lamp.bind(i), func() -> bool: return not _busy)


func _light_lamp(i: int) -> void:
	if str(state["lamps"])[i] == "1":
		return
	var bits: String = state["lamps"]
	bits[i] = "1"
	state["lamps"] = bits
	_show_lamp(i)
	var hall: Node3D = _hall
	hall.create_tween().tween_method(func(k: float) -> void: Props.set_lamp_light(hall, i, k), 0.0, 1.0, 1.6).set_trans(Tween.TRANS_SINE)
	_snd("lamp_on", "chime", 0.9 + 0.05 * bits.count("1"), -6.0)
	count("rime_hall_lamps", bits.count("1"))


## The table is carried in once all five lamps burn.
func _show_table() -> void:
	_table = _put(Props.table(), Vector2(0.0, TABLE_Z), 0.0, _hall)
	for z: float in [3.0, -3.0]:  # its near end, and its head with the guest book
		var end := Node3D.new()
		_table.add_child(end)
		end.position.z = z
		usable(end, 1.9, _table_words, _use_table, func() -> bool: return not _busy)
	var q: Vector2 = _ice.on(lumi().global_position) - HALL
	if absf(q.x) < 1.7 and absf(q.y - TABLE_Z) < 3.2:
		_set_lumi(HALL + Vector2(0.0, TABLE_Z + 3.9), Vector2(0.0, -1.0))


func _table_words() -> String:
	return tr("read the guest book") if counted("rime_hall_feast") > 0 else tr("sit down at the table")


func _use_table() -> void:
	if counted("rime_hall_feast") > 0:
		_guest_book()
	else:
		_feast()


func _guest_book() -> void:
	read(tr("THE GUEST BOOK"), tr("Midwinter at Lantern Lake"), tr(str(cfg["guest_book"])))


## Lamps lit by an older order of things: the card's count and the lamps say the same.
func _tend_hall() -> void:
	if _hall_stage != stage():
		_show_hall()
	if _hall_stage == boards.size():
		if counted("rime_hall_lamps") >= LAMPS and str(state["lamps"]).contains("0"):
			state["lamps"] = "1".repeat(LAMPS)
			_show_hall()
		elif counted("rime_hall_lamps") < str(state["lamps"]).count("1"):
			count("rime_hall_lamps", str(state["lamps"]).count("1"))
		if _table == null and not str(state["lamps"]).contains("0"):
			_show_table()
	_show_yard()


## The board is full: it counts now, and its blocks go up onto the hall as the next course.
func _finish() -> void:
	_busy = true
	_glow(-1)
	_aim = {}
	_hand.visible = false
	var n: int = state["board"]
	var key: String = key_of(n)
	var target: int = (_b["marks"] as Array).size()
	_snd("ice_ring", "chime", 0.8, -4.0)
	count(key, target)
	var course: Node3D = Props.course(n + 1)
	_ice.add_child(course)
	course.position = Vector3(HALL.x, 7.0, HALL.y)
	course.visible = false
	_hoist = _ice.create_tween()
	var tw: Tween = _hoist  # not the course's own: it goes before the end
	tw.tween_interval(0.7)
	var up: Array[Node3D] = []
	for bl: Dictionary in _blocks:
		for s: Node in (bl["body"] as Node).get_children():
			(s as CollisionShape3D).set_deferred("disabled", true)
		if (bl["node"] as Node3D).visible:
			up.append(bl["node"])
	var from: Array = up.map(func(b: Node3D) -> Vector3: return b.position)
	var over := Vector3(HALL.x - BOARD.x, 7.6, HALL.y - BOARD.y)
	tw.tween_method(func(k: float) -> void:
		for i: int in up.size():
			var t: float = smoothstep(0.0, 1.0, clampf(k * 1.5 - 0.5 * i / up.size(), 0.0, 1.0))
			up[i].position = (from[i] as Vector3).lerp(over, smoothstep(0.25, 1.0, t))
			up[i].position.y = lerpf(0.0, over.y, smoothstep(0.0, 0.6, t))
			up[i].scale = Vector3.ONE * lerpf(1.0, 0.55, smoothstep(0.7, 1.0, t)), 0.0, 1.0, 2.6)
	tw.tween_callback(func() -> void:
		for b: Node3D in up:
			b.visible = false
		course.visible = true
		_snd("ice_ring", "chime", 1.15, -8.0))
	tw.tween_property(course, "position:y", 0.0, 2.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		_snd("ice_stop", "thud", 0.6, -3.0)
		Vfx.burst("dust", _hall_at(Vector3(0.0, 0.4, 7.2)), Color(0.88, 0.95, 1.0, 0.7), 1.6)
		course.queue_free()
		_show_hall()
		_out_of_walls())
	tw.tween_interval(0.8)
	tw.tween_callback(func() -> void:
		_busy = false
		_start(board_now()))  # at once: the full board must not be found full again


## A wall now stands where Lumi stood: he is set before the door.
func _out_of_walls() -> void:
	var q: Vector2 = _ice.on(lumi().global_position) - HALL
	if absf(q.x) < 5.2 and absf(q.y) < 7.8 and not (absf(q.x) < 2.2 and absf(q.y) < 5.0):
		_set_lumi(HALL + Vector2(0.0, 9.2), Vector2(0.0, -1.0))


## Round the board the crew's lamps come on one after the other, and notes turn up on the crate.
func _show_yard() -> void:
	for after: int in YARD_LAMPS:
		var lit: bool = stage() >= after
		if _yard.has(after) and _yard[after][1] == lit:
			continue
		if _yard.has(after):
			(_yard[after][0] as Node).queue_free()
			_snd("lamp_on", "chime", 1.0, -10.0)
		_yard[after] = [_put(Props.lamp(lit), YARD_LAMPS[after], PI * 0.5 if YARD_LAMPS[after].x < 0.0 else -PI * 0.5), lit]
	_crate.visible = _note() >= 0
	for s: Node in _crate.get_child(_crate.get_child_count() - 1).get_children():
		(s as CollisionShape3D).disabled = not _crate.visible


## The newest note on the crate, -1 for none yet.
func _note() -> int:
	var out: int = -1
	for i: int in (cfg["notes"] as Array).size():
		if stage() >= int(cfg["notes"][i]["after"]):
			out = i
	return out


func _read_note() -> void:
	var note: Dictionary = cfg["notes"][_note()]
	read(tr("A NOTE ON THE CRATE"), tr(str(note["title"])), tr(str(note["body"])))


# --- The last scene -------------------------------------------------------------------------------------

## Midwinter night: along the table, then out over the hall with the aurora. The step counts when it
## ends (or is skipped); a game closed in it asks for the table again.
func _feast() -> void:
	_busy = true
	var lines: Array = PlanetFiles.read("rime", "story.json").get("hall", [])
	var film := Cine.new()
	film.world = world
	add_child(film)
	film.begin()
	film.cam.far = 7000.0
	film.fade_to(1.0, 0.6)
	await film.hold(0.7)
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	var was: Array = [sky.frozen, sky.time_of_day, sky.spin] if sky != null else []
	if sky != null:
		sky.time_of_day = NIGHT
		sky.spin = sky.phase_for(NIGHT, _ice.global_position)
		sky.frozen = true
	_set_lumi(HALL + Vector2(-0.4, TABLE_Z + 3.4), Vector2(0.0, -1.0))
	var curtains: Array[ShaderMaterial] = _aurora()
	_shot(film.cam, [Vector3(1.9, 1.75, 5.0), Vector3(1.2, 1.55, 4.1)], [Vector3(-0.2, 0.9, -1.5), Vector3(-0.1, 1.0, -2.5)], 13.0, 58.0)
	await film.hold(0.5)
	film.fade_to(0.0, 1.2)
	await film.hold(2.0)
	if lines.size() > 0:
		film.wren(tr(str(lines[0])))
	if not await film.hold(7.5):
		film.fade_to(1.0, 0.7)
		await film.hold(0.8)
		_shot(film.cam, [Vector3(4.5, 1.9, 14.0), Vector3(13.0, 11.0, 33.0)], [Vector3(0.0, 3.6, 0.0), Vector3(0.0, 13.0, -6.0)], 21.0, 60.0)
		film.create_tween().tween_method(func(k: float) -> void:
			for m: ShaderMaterial in curtains:
				m.set_shader_parameter("strength", k * float(m.get_meta("k")))
				m.set_shader_parameter("t_slow", k * 1.6), 0.0, 1.0, 9.0).set_trans(Tween.TRANS_SINE)
		film.fade_to(0.0, 1.2)
		await film.hold(3.0)
		for i: int in range(1, lines.size()):
			film.wren(tr(str(lines[i])))
			if await film.hold(7.0):
				break
		await film.hold(2.5)
	count("rime_hall_feast", 1)
	film.fade_to(1.0, 0.6)
	await get_tree().create_timer(0.7).timeout  # also after a skip: the hour changes back in the dark
	if sky != null:
		sky.time_of_day = was[1]
		sky.spin = was[2]
		sky.frozen = was[0]
	for m: ShaderMaterial in curtains:
		(m.get_meta("node") as Node).queue_free()
	await film.end()
	await StoryScene.screen_free(self, world)  # Esc twice, and the pause menu is up by now
	_busy = false
	_guest_book()


## The camera from one place to another in the hall's own frame, looking from one point to another.
func _shot(cam: Camera3D, eye: Array, look: Array, seconds: float, fov: float) -> void:
	var up: Vector3 = _ice.global_basis.y
	var go := func(k: float) -> void:
		cam.look_at_from_position(_hall_at((eye[0] as Vector3).lerp(eye[1], k)), _hall_at((look[0] as Vector3).lerp(look[1], k)), up)
	cam.fov = fov
	go.call(0.0)
	cam.create_tween().tween_method(go, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Two curtains high behind the hall, dark until the film lights them.
func _aurora() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for c: int in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const SEG := 44
		const ROWS := 5
		var pts: Array[Vector3] = []
		for i: int in SEG + 1:
			var u: float = float(i) / SEG
			var az: float = PI + (u - 0.5) * 2.4 + 0.25 * (c * 2 - 1)
			var r: float = (560.0 + 150.0 * c) * (1.0 + 0.12 * sin(u * 11.0 + c * 2.0) + 0.05 * sin(u * 29.0))
			for j: int in ROWS + 1:
				var v: float = float(j) / ROWS
				pts.append(Vector3(sin(az) * r, lerpf(120.0 + 60.0 * c, 430.0 + 120.0 * c, v), cos(az) * r))
		for i: int in SEG:
			for j: int in ROWS:
				for k: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var p: Vector3 = pts[(i + k.x) * (ROWS + 1) + j + k.y]
					st.set_normal(-Vector3(p.x, 0.0, p.z).normalized())
					st.set_uv(Vector2(float(i + k.x) / SEG, float(j + k.y) / ROWS))
					st.add_vertex(p)
		var mat := ShaderMaterial.new()
		mat.shader = AURORA
		mat.set_shader_parameter("phase", c * 1.7)
		mat.set_shader_parameter("rays", 40.0 + c * 9.0)
		mat.set_meta("k", 0.9 - 0.25 * c)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ice.add_child(mi)
		mat.set_meta("node", mi)
		out.append(mat)
	return out


# --- The card and the test player ----------------------------------------------------------------------

func _mark(def: Dictionary) -> Variant:
	if _ice == null:
		return place_of(ICE_ID)
	match str(def.get("key")):
		"rime_hall_bell":
			return _ice.at(BELL)
		"rime_hall_lamps":
			return _hall_at(_next_lamp()) if not _busy else _hall_at(Vector3(0, 0, 9))
		"rime_hall_feast":
			return _hall_at(Vector3(0.0, 0.0, TABLE_Z + 3.2))
	return _ice.at(BOARD) if not _busy else _hall_at(Vector3(0, 0, 9))


func _next_lamp() -> Vector3:
	var q: Vector2 = _ice.on(lumi().global_position) - HALL
	var best := Vector3(0.0, 0.0, 9.0)
	var best_m: float = INF
	for i: int in LAMPS:
		var at: Vector3 = Props.lamp_spots()[i]
		if str(state["lamps"])[i] == "0" and Vector2(at.x, at.z).distance_to(q) < best_m:
			best_m = Vector2(at.x, at.z).distance_to(q)
			best = at
	return best


func trail_bot(def: Dictionary) -> Dictionary:
	var move: Dictionary = _bot_move(def)
	if _ice == null or not move.get("pos") is Vector3:
		return move
	# A straight line may lead into a sledge or the bell: first to a place beside it.
	var q: Vector2 = _ice.on(lumi().global_position)
	var to: Vector2 = _ice.on(move["pos"])
	for r: Vector3 in _round:
		var c := Vector2(r.x, r.y)
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(c, q, to)
		if near.distance_to(c) < r.z + 0.65 and near.distance_to(to) > 0.3 and near.distance_to(q) > 0.05 and c.distance_to(to) > r.z + 0.65:
			var side: Vector2 = (to - q).normalized().orthogonal()
			side *= 1.0 if (near - c).dot(side) >= 0.0 else -1.0
			return {"pos": _ice.at(c + side * (r.z + 1.3)), "near": 0.4, "press": false}
	return move


func _bot_move(def: Dictionary) -> Dictionary:
	if _ice == null:
		var to: Variant = place_of(ICE_ID)
		return {"pos": to, "near": 12.0, "press": false} if to is Vector3 else {}
	if _busy:
		return {}
	match str(def.get("key")):
		"rime_hall_bell":
			return {"pos": _ice.at(BELL), "near": 2.2, "press": true}
		"rime_hall_lamps":
			return _into_hall(_next_lamp(), 1.4)
		"rime_hall_feast":
			return _into_hall(Vector3(0.0, 0.0, TABLE_Z + 3.8), 0.9) if _table != null else {}
	return _next_move() if _playing() and not _any_moves() else {}


## Through the door, then to a place in the hall.
func _into_hall(to: Vector3, near: float) -> Dictionary:
	var q: Vector2 = _ice.on(lumi().global_position) - HALL
	if q.y > 5.0 and absf(q.x) > 0.7:
		return {"pos": _hall_at(Vector3(0.0, 0.0, maxf(q.y, 9.0))), "near": 0.5, "press": false}
	if q.y > 5.0:
		return {"pos": _hall_at(Vector3(0.0, 0.0, 4.2)), "near": 0.6, "press": false}
	return {"pos": _hall_at(to), "near": near, "press": true}


func _next_move() -> Dictionary:
	_solver_done()
	var way: Variant = _way()
	if way is String:
		return {}
	if way == null:  # no way from here: the bell takes the last push back
		return {"pos": _ice.at(BELL), "near": 2.2, "press": true}
	var i: int = way[0][0]
	var dir: int = way[0][1]
	var here: int = _lumi_cell()
	var from: Dictionary = Rules.reach(_b, state["at"], here)
	var q: Vector2 = _ice.on(lumi().global_position) - BOARD
	for stand: int in Rules.stands(_b, state["at"], i, dir):
		if not from.has(stand):
			continue
		var side := Vector2(Rules.DIRS[dir])
		if stand == here:
			return {"pos": _ice.at(BOARD + _walk_spot(stand) + side * 0.65), "near": 0.3, "press": true}
		var cells: Array[int] = [stand]
		while int(from[cells[0]]) != here:
			cells.push_front(int(from[cells[0]]))
		# Along a straight stretch at once, but from the middle of the cell: corners of blocks stick out.
		var mid: Vector2 = _walk_spot(here)
		var step_: Vector2 = (_walk_spot(cells[0]) - mid).normalized()
		if absf((q - mid).cross(step_)) > 0.3:
			return {"pos": _ice.at(BOARD + mid), "near": 0.25, "press": false}
		var to: int = cells[0]
		for c: int in cells:
			if absf((_walk_spot(c) - mid).cross(step_)) > 0.1:
				break
			to = c
		return {"pos": _ice.at(BOARD + _walk_spot(to)), "near": 0.3, "press": false}
	_known.erase(str(state["at"]))  # shut off from it: a way from where he stands
	return {}


# --- The picture stage -----------------------------------------------------------------------------------

func _stage_at(n: int, pushes: int = 0, lamps: String = "00000") -> void:
	GameState.stats["rime_hall_bell"] = 1
	for k: int in boards.size():
		GameState.stats[key_of(k)] = (boards[k]["marks"] as Array).size() if k < n else 0
	state["lamps"] = lamps
	if _hoist != null:
		_hoist.kill()
	_busy = false
	_start(n)
	if n < boards.size():
		for k: int in pushes:
			state["at"][_b["way"][k][0]] = Rules.slide(_b, state["at"], _b["way"][k][0], _b["way"][k][1])
		_lay(false)
	_show_hall()
	_show_yard()


func stage_shots() -> Array:
	var out: Array = []
	for n: int in boards.size():
		out.append({"name": "board_%d" % (n + 1), "ice": ICE_ID, "set": _stage_at.bind(n), "lumi": BOARD + Vector2(0, 11), "eye": Vector3(0, 9.0, 29.0), "look": Vector3(0, 0.0, 9.0)})
	out.append({"name": "play_view", "ice": ICE_ID, "set": _stage_at.bind(6, 3), "lumi": Vector2(1.0, 12.0), "eye": Vector3(4.0, 5.2, 21.0), "look": Vector3(-0.5, 0.6, 4.0)})
	out.append({"name": "glow", "ice": ICE_ID, "set": func() -> void:
		_stage_at(4)
		_glow(2), "lumi": Vector2(3, 18), "eye": Vector3(5.0, 7.0, 22.0), "look": Vector3(0, 0.0, 9.0), "wait": 1.6})
	out.append({"name": "hoist", "ice": ICE_ID, "set": func() -> void:
		_stage_at(2, (boards[2]["way"] as Array).size()), "lumi": Vector2(3, 18), "eye": Vector3(9.0, 6.0, 20.0), "look": Vector3(0, 3.0, -8.0), "wait": 2.6})
	out.append({"name": "overview", "ice": ICE_ID, "set": _stage_at.bind(7), "eye": Vector3(24, 17, 34), "look": Vector3(0, 0.5, -1.0)})
	out.append({"name": "day", "ice": ICE_ID, "set": _stage_at.bind(4), "day": true, "eye": Vector3(16, 11, 27), "look": Vector3(0, 0.5, -1.0)})
	out.append({"name": "hall_dark", "ice": ICE_ID, "set": _stage_at.bind(8, 0, "10010"), "lumi": Vector2(0, -2), "eye": Vector3(5.0, 2.6, 4.0), "look": Vector3(0, 3.0, -13.0)})
	out.append({"name": "table", "ice": ICE_ID, "set": _stage_at.bind(8, 0, "11111"), "lumi": HALL + Vector2(-0.4, TABLE_Z + 3.4), "eye": Vector3(1.6, 1.65, HALL.y + 4.6), "look": Vector3(-0.2, 1.0, HALL.y - 2.0)})
	out.append({"name": "aurora", "ice": ICE_ID, "set": func() -> void:
		_stage_at(8, 0, "11111")
		for m: ShaderMaterial in _aurora():
			m.set_shader_parameter("strength", m.get_meta("k")), "lumi": HALL + Vector2(-0.4, 3), "eye": Vector3(9.5, 7.6, HALL.y + 25.0), "look": Vector3(0, 9.5, HALL.y - 4.0)})
	return out

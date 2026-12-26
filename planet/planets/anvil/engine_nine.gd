extends Node3D
## Engine Nine: the chapter before Anvil's gardens are found (docs/planets/ANVIL_CHAPTERS.md). Lumi wakes
## an engine that is in nobody's books, makes up its last train, drives it by Kiln Street to Slagback
## Quarry and brings each wagon to its garden. This node owns the play. The railway as numbers is
## rail_line.gd, the track on the planet rail_land.gd, every model rail_props.gd, the seat
## machine_seat.gd, the words nine_words.gd, the numbers nine.json.
##
## PARTS. PARTS lists the card's steps with their stat and target. The first whose stat is short is the
## one being played (part()), so the work goes on at once while the card still says well done.
##
## ONE THING AT A TIME. _plan() asks the line for the moves to what comes next (route_for, route_put).
## The first of them is the marker, the white mark by the rails, the hint and what the test player does.
## Lumi may do anything else: whenever the train stands or changes, the moves are asked for again.
## Nothing is timed. What he must not pass yet is a closed gate of the line: the pipe, a red signal, the
## "fence" behind the work of a part.
##
## Saved: GameState.flags[STATE] = {"line", "land" (their own), "done": [ids], "pots": "010", "level" 0..1,
## "hook_m", "pull" 0..1, "seated"}.

const Words := preload("res://planet/planets/anvil/nine_words.gd")
const Land := preload("res://planet/planets/anvil/rail_land.gd")
const Line := preload("res://planet/planets/anvil/rail_line.gd")
const Props := preload("res://planet/planets/anvil/rail_props.gd")
const Seat := preload("res://planet/planets/anvil/machine_seat.gd")
const PATH: String = "res://planet/planets/anvil/nine.json"
const STATE: String = "anvil_nine"
const FIRST: String = "anvil_nine_wake"
const LAST: String = "anvil_nine_book"
const PARTS: Array = [["wake", "anvil_nine_ready", 3], ["shunt", "anvil_nine_made", 4], ["run1", "anvil_nine_way1", 10],
	["pots", "anvil_nine_pots", 3], ["water", "anvil_nine_tank", 1], ["run2", "anvil_nine_way2", 10],
	["deliver", "anvil_nine_left", 5], ["book", "anvil_nine_book", 1]]
const ENGINE: String = Line.ENGINE
const STRAY: String = "stray"
const TRAIN: Array[String] = ["soil", "water", "saplings", "glass", "pots"]  # from the engine back
const GARDEN: Dictionary = {"soil": "garden_0", "water": "garden_1", "saplings": "garden_2", "glass": "garden_3", "pots": "garden_4"}
const SITE_SHED: int = Land.SITE_SHED
const SITE_KILN: int = Land.SITE_KILN
const SITE_QUARRY: int = Land.SITE_QUARRY
const POLL_S: float = 0.3
const RUN_LEVEL: float = 0.5  # the engine's loops, under everything the player does
const HORN: String = "nine_horn"
const DUSK: float = 0.79          # the hour of the last scene (SkyDirector.time_of_day)
const EYE_BACK_M: float = 22.0
const POINTS_NEAR_M: float = 110.0
const LOADER_REST: float = 1.35   # the loader's arm out of the train's way
const CATCH: float = 0.9          # brakes this hard by itself on a mark, once the keys are let go
const PIPE_HALF: float = 3.4      # from the ring in its middle to the end that drags
const YARD_M: float = 200.0       # a base's own tracks end within this of its middle
const WARM := Color(1.0, 0.74, 0.42)

## The line, that also looks at the points the train itself stands across: with the engine still in a side
## track and the wagons on the main line the way back is a few metres, not round by the next station.
class NineLine:
	extends "res://planet/planets/anvil/rail_line.gd"

	func _drive(who: String, track: String, m: float, moves: Array) -> bool:
		var start: Dictionary = to_state()
		var best: Array = []
		var least: float = INF
		var end: Dictionary = {}
		for dir: int in [0, 1, -1]:
			from_state(start)
			var mine: Array = []
			if dir != 0:
				var off: float = _off_the_points(dir)
				if off < 0.0:
					continue
				_go(dir, off, {}, "", mine)
			if not super(who, track, m, mine):
				continue
			var cost: float = 0.0
			for move: Dictionary in mine:
				cost += float(move["metres"]) + 40.0
			if cost < least:
				least = cost
				best = mine
				end = to_state()
		if least == INF:
			return false
		from_state(end)
		moves.append_array(best)
		return true

	## Metres that way until the whole train is off the points under it, -1: none there, or no room.
	func _off_the_points(dir: int) -> float:
		var tr: Array = train_of(ENGINE)
		var c: Dictionary = _tip(tr, -dir)
		c["d"] = -int(c["d"])
		c["skip"] = -1
		var gone: float = 0.0
		while gone < _len_of(tr):
			var n: Array = _next(c)
			gone += float(n[0])
			if int(n[1]) < 0 or gone >= _len_of(tr):
				return -1.0
			if int(n[2]) >= 0:
				var off: float = gone + SPARE
				return off if float(_scan(_tip(tr, dir), off + 1.0, tr)["gap"]) >= off else -1.0
			if not _cross(c, n, {}):
				return -1.0
		return -1.0


var trail: Node
var seat: Seat
var world: Node
var cfg: Dictionary = {}
var land: Land
var line: Line
var ready_: bool = false
var state: Dictionary = {}
var nodes: Dictionary = {}        # vehicle -> Node3D
var engine: Node3D

var _use: Interactables
var _wait: float = 0.0
var _anchors: Dictionary = {}     # what E is for on foot -> Node3D
var _moves: Array = []            # the way to what comes next, the first one is asked for now
var _aim: Dictionary = {}         # {"id", "who", "track", "m", "window"}: a place to stand at
var _dirty: bool = true
var _planned_for: String = ""
var _stood: bool = true
var _busy: bool = false           # a machine is at work, or the last scene
var _on_duty: bool = false        # from the moment he sits down until _off_duty()
var _side_down: bool = false      # A or D is still held from the last choice
var _cut: int = -1                # the coupling chosen by hand in the sidings (-1: the one asked for)
var _marked: Dictionary = {}       # the move the white mark was laid for
var _eye: Node3D
var _eye_k: float = 0.0           # 0 looks at the engine, 1 at the train's end
var _view: String = ""
var _view_tw: Tween               # on its way to another view
var _fwd := Vector3.ZERO
var _mark: Node3D
var _arrows: MultiMeshInstance3D
var _pin: Node3D                  # over the coupling that E lets go of
var _chain: MeshInstance3D
var _bells: Dictionary = {}       # "run1:0" -> {"m", "part", "node"}
var _lanterns: Node3D
var _joint_m: float = 0.0
var _throttle: float = 0.0
var _ran_ms: float = 0.0  # the fastest since it last stood
var _puff_t: float = 0.0
var _bot_t: float = 0.0


func setup(p_trail: Node) -> void:
	name = "EngineNine"
	trail = p_trail
	seat = trail.get("seat")
	world = trail.get("world")
	cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))


func _process(delta: float) -> void:
	if trail == null:
		return
	if ready_ and seat.taken() and seat.machine == engine:
		_drive(delta)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = POLL_S
	if not ready_:
		if int(trail.call("steps_until", FIRST)) <= int(cfg["ahead_steps"]):
			_lay_out()
		return
	_tend()


func _exit_tree() -> void:
	_run_sound(0.0, false)


# --- How far the story is ---------------------------------------------------------------------------

func _n(key: String) -> int:
	return int(GameState.stats.get(key, 0))


func part() -> String:
	if int(trail.call("steps_until", LAST)) < 0:
		return ""
	for p: Array in PARTS:
		if _n(str(p[1])) < int(p[2]):
			return str(p[0])
	return ""


## Whether a part is behind him.
func past(id: String) -> bool:
	var now: String = part()
	for p: Array in PARTS:
		if str(p[0]) == now:
			return false
		if str(p[0]) == id:
			return true
	return true


## A stat only grows here: what was done stays done.
func _count(id: String, n: int) -> void:
	for p: Array in PARTS:
		if str(p[0]) == id and n > _n(str(p[1])):
			GameState.stats[str(p[1])] = mini(n, int(p[2]))
			_dirty = true
			_keep()


func done(id: String) -> bool:
	return (state["done"] as Array).has(id)


func _tick_off(id: String) -> void:
	if not done(id):
		(state["done"] as Array).append(id)
	_dirty = true
	_keep()


func _keep() -> void:
	state["line"] = line.to_state()
	state["land"] = land.to_state()
	state["seated"] = seat.taken() and seat.machine == engine
	GameState.flags[STATE] = state


# --- Setting it all up ------------------------------------------------------------------------------

func _lay_out() -> void:
	state = (GameState.flags.get(STATE, {}) as Dictionary).duplicate(true)
	state["done"] = state.get("done", [])
	state["pots"] = str(state.get("pots", "")).rpad(3, "0")
	state["level"] = float(state.get("level", 0.0))
	state["hook_m"] = float(state.get("hook_m", -1.0))
	state["pull"] = float(state.get("pull", 0.0))
	land = Land.new()
	add_child(land)
	land.setup(trail, NineLine)
	land.from_state(state.get("land", {}))
	land.open()
	line = land.line as Line
	line.add_gate("pipe", "main", _m("pipe") - 2.6)
	line.add_gate("gate1", "main", _m("gate1"))
	line.add_gate("gate2", "main", _m("gate2"))
	line.add_gate("fence", "main", _m("yard_end"))
	if not line.from_state(state.get("line", {})) or line.wagons(1).any(func(id: String) -> bool: return not _nose().has(id)) \
			or (past("deliver") and not line.wagons().is_empty()):
		_stand_by_stats()  # (or a save from before 24 or 25 Dec with a wagon in front, or at the end, that nothing lets go of)
	_settle_gates()
	_build_train()
	_build_guides()
	_build_bells()
	_register()
	_dress()
	ready_ = true
	var lumi: Patch = world.get("patch") as Patch
	if bool(state.get("seated", false)) or lumi.global_position.distance_to(engine.global_position) < 5.0:
		if lumi.global_position.distance_to(engine.global_position) < 40.0:
			lumi.place_on_sphere(_cab_side(), -engine.global_basis.z)  # he was saved in the cab: beside it now
	_keep()


func _m(mark: String) -> float:
	return float(land.marks[mark]["m"])


func _stray_m() -> float:
	return _m("gate2") - float(cfg["stray_before_gate_m"])


## No train in the save, or one from another map's tracks: everything stands where the counted steps leave it.
func _stand_by_stats() -> void:
	line.clear()
	var now: String = part()
	var i: int = PARTS.size()
	for k: int in PARTS.size():
		if str(PARTS[k][0]) == now:
			i = k
	for id: String in _doing_before(i):
		if not done(id):
			(state["done"] as Array).append(id)
	line.set_points("loop_in", 0 if i > 2 else 1)
	line.set_points("table", 3)
	if i > 3:
		state["pots"] = "111"
	if i > 4:
		state["level"] = 1.0
	if i > 2:
		state["pull"] = 1.0
	if i <= 1:
		line.add_vehicle(ENGINE, Line.ENGINE_LEN, "main", _m("shed"))
		for id: String in Line.START:
			line.add_row(Line.START[id], id, 1, line.clear_of(id) + 1.5)
	elif i <= 5:
		var at: Array[float] = [_m("yard_end") - 22.0, _m("kiln"), _m("kiln") + 60.0, _m("crane") + 13.6]
		_stand_train(at[i - 2], TRAIN if i > 3 else TRAIN.slice(0, 4))
	elif i == 6:
		var left: int = _n("anvil_nine_left")
		_stand_train(_m("quarry"), TRAIN.slice(0, 5 - left))
		for k: int in left:
			line.add_vehicle(TRAIN[4 - k], Line.WAGON_LEN, str(GARDEN[TRAIN[4 - k]]), _m("garden_0"))
	else:
		line.add_vehicle(ENGINE, Line.ENGINE_LEN, "turn", 14.0, true)
		for kind: String in TRAIN:
			line.add_vehicle(kind, Line.WAGON_LEN, str(GARDEN[kind]), _m("garden_0"))
	if i <= 3:
		line.add_vehicle("pots", Line.WAGON_LEN, "loop", _m("pots"))
	if i <= 5 and not done("stray"):
		line.add_vehicle(STRAY, Line.WAGON_LEN, "main", _stray_m())
	else:
		line.add_vehicle(STRAY, Line.WAGON_LEN, "spur", land.length("spur") - 6.0)


func _stand_train(at: float, wagons: Array) -> void:
	line.add_vehicle(ENGINE, Line.ENGINE_LEN, "main", at)
	var before: String = ENGINE
	var m: float = at - Line.ENGINE_LEN * 0.5 - Line.WAGON_LEN * 0.5
	for kind: String in wagons:
		line.add_vehicle(kind, Line.WAGON_LEN, "main", m)
		line.couple(before, kind)
		before = kind
		m -= Line.WAGON_LEN


func _doing_before(i: int) -> Array[String]:
	var out: Array[String] = []
	if i > 0:
		out.append("doors")
		out.append("fuse")
	if i > 2:
		out.append_array(["hooked", "pipe", "gate1"])
	if i > 5:
		out.append_array(["stray", "gate2"])
	return out


## What the story has opened is open for the line; the fence stands behind the part being played.
func _settle_gates() -> void:
	line.set_gate("pipe", done("pipe"))
	line.set_gate("gate1", done("gate1"))
	line.set_gate("gate2", done("gate2"))
	var fence: float = -1.0
	match part():
		"wake", "shunt": fence = _m("yard_end")
		"run1", "pots": fence = _m("kiln") + 88.0
		"water": fence = _m("crane") + 90.0
	line.add_gate("fence", "main", maxf(fence, 0.0), fence < 0.0)


func _build_train() -> void:
	for v: Dictionary in line.vehicles:
		var id: String = v["id"]
		var n: Node3D = Props.engine() if id == ENGINE else Props.wagon("soil" if id == STRAY else id)
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = PhysLayers.WORLD
		body.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.1, 2.5, float(v["len"]) - 0.5)
		shape.shape = box
		shape.position.y = 1.0
		body.add_child(shape)
		n.add_child(body)
		n.name = "Nine_" + id
		add_child(n)
		nodes[id] = n
	engine = nodes[ENGINE]
	if (nodes[STRAY] as Node3D).has_node("Sign"):
		((nodes[STRAY] as Node3D).get_node("Sign") as Node3D).visible = false  # it belongs to no garden
	_show_load(STRAY, false)
	if engine.has_node("Shelf"):
		engine.get_node("Shelf").add_child(_model("book"))
	_chain = MeshInstance3D.new()
	var links := CylinderMesh.new()
	links.top_radius = 0.035
	links.bottom_radius = 0.035
	links.height = 1.0
	links.radial_segments = 6
	links.rings = 0
	_chain.mesh = links
	_chain.material_override = AnvilOutskirts.mat("iron", false)
	_chain.visible = false
	add_child(_chain)
	_draw_train()


## A model of rail_props.gd by its name.
static func _model(make: String, args: Array = []) -> Node3D:
	var n: Node3D = Land._prop(make, args) as Node3D
	return n if n != null else Node3D.new()


func _show_load(id: String, on: bool) -> void:
	var it: Node3D = (nodes[id] as Node3D).get_node_or_null("Load") as Node3D
	if it != null:
		it.visible = on


func _build_guides() -> void:
	_eye = Node3D.new()
	add_child(_eye)
	_mark = _white_mark()
	_mark.visible = false
	add_child(_mark)
	_pin = _pointer()
	_pin.visible = false
	add_child(_pin)
	_arrows = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _chevron()
	mm.instance_count = 16
	mm.visible_instance_count = 0
	_arrows.multimesh = mm
	_arrows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arrows.custom_aabb = AABB(Vector3.ONE * -1.0e5, Vector3.ONE * 2.0e5)
	add_child(_arrows)
	if not Audio.has_sound(HORN):
		Audio.override(HORN, [_horn_wave()])


## Everything that shows what has been done already.
func _dress() -> void:
	var shed: Node3D = land.thing("shed")
	if done("doors"):
		_open_doors(shed, 0.0)
	var board: Node3D = land.thing("board")
	var slots: Node = board.get_node_or_null("Slots") if board != null else null
	if slots != null:
		for i: int in mini(slots.get_child_count(), 4):
			if slots.get_child(i).get_child_count() == 0:
				slots.get_child(i).add_child(_model("sign_plate", [TRAIN[i]]))
	for id: String in ["A", "B", "C", "loop_in", "loop_out", "spur", "turn"]:
		land.throw_points(id, int(line.points.get(id, 0)), false)
	land.throw_points("table", int(line.points.get("table", 3)), false)
	for g: String in ["gate1", "gate2"]:
		if done(g):
			land.gate(g).open(false)
	if done("hooked"):
		_pose_pipe(float(state["pull"]))
	for i: int in 3:
		_show_pots(i, str(state["pots"])[i] == "1")
	Props.set_level(nodes["water"], float(state["level"]))
	_turn(land.thing("loader"), "Arm", LOADER_REST)
	_turn(land.thing("crane"), "Spout", PI * 0.5)
	if not done("fuse") and land.thing("fuse").has_node("Fuse"):
		(land.thing("fuse").get_node("Fuse") as Node3D).visible = false
	_lamps(past("wake"))
	for kind: String in TRAIN:
		if _is_home(kind):
			_show_garden(kind, false)
	if past("book"):
		_light_lanterns(false)


static func _turn(thing: Node3D, part_: String, yaw: float, by: float = TAU) -> void:
	var it: Node3D = thing.get_node_or_null(part_) as Node3D
	if it != null:
		it.rotation.y = move_toward(it.rotation.y, yaw, by)


func _lamps(on: bool) -> void:
	var it: Node3D = engine.get_node_or_null("Lamps") as Node3D
	if it != null:
		it.visible = on


func _show_pots(i: int, on: bool) -> void:
	var it: Node3D = (nodes["pots"] as Node3D).get_node_or_null("Load%d" % i) as Node3D
	if it != null:
		it.visible = on


# --- What E is for on foot --------------------------------------------------------------------------

func _register() -> void:
	_use = world.get("interactables") as Interactables
	var climb: Dictionary = _use.register(engine, float(cfg["climb_m"]), _engine_words, _use_engine,
		func() -> bool: return ready_ and not _busy and not seat.taken() and done("fuse"))
	_use.mark_build(climb, true)
	_spot("doors", land.beside("main", _m("shed") + 9.4, 0.0), func() -> bool: return part() == "wake" and not done("doors"), _slide_doors)
	_spot("fuse", land.thing("fuse").global_transform, func() -> bool: return part() == "wake" and done("doors") and not done("fuse"), _put_fuse)
	_spot("waybill", land.thing("board").global_transform, func() -> bool: return part() in ["wake", "shunt"] and done("fuse"), _read.bind("waybill"))
	_spot("order", land.beside("loop", _m("loader") + 8.0, -3.4), func() -> bool: return part() in ["pots", "water"], _read.bind("order"))
	_spot("chain", _hook_spot(), _chain_wanted, _hook_chain, 4.6)


func _spot(id: String, xf: Transform3D, when: Callable, on_use: Callable, reach: float = -1.0) -> void:
	var n := Node3D.new()
	add_child(n)
	n.global_transform = xf
	_anchors[id] = n
	var e: Dictionary = _use.register(n, reach if reach > 0.0 else float(cfg["use_m"]), Words.e(Words.prompt(id)), on_use,
		func() -> bool: return ready_ and not _busy and not seat.taken() and bool(when.call()))
	_use.mark_build(e, true)
	if id in ["waybill", "order"]:
		e["low"] = true  # to read, never before the work


func _engine_words() -> String:
	if part() == "wake":
		return Words.e(Words.prompt("brake"))
	return Words.e(Words.prompt("book" if part() == "book" else "climb"))


func _use_engine() -> void:
	match part():
		"wake":
			Audio.play("an_train_start")
			_count("wake", 3)
			_lamps(true)
			_say("cab")
			_climb()
		"book":
			_read_book()
		_:
			_climb()


func _slide_doors() -> void:
	_tick_off("doors")
	_open_doors(land.thing("shed"), 2.2)
	Audio.play("groan", 0.8, -5.0)
	Audio.play("servo", 0.5, -8.0)
	_count("wake", 1)
	_say("doors")


static func _open_doors(shed: Node3D, seconds: float) -> void:
	for leaf: Array in [["DoorL", Props.DOOR_RAD], ["DoorR", -Props.DOOR_RAD]]:
		var it: Node3D = shed.get_node_or_null(str(leaf[0])) as Node3D
		if it == null:
			continue
		if seconds <= 0.0:
			it.rotation.y = float(leaf[1])
		else:
			it.create_tween().tween_property(it, "rotation:y", float(leaf[1]), seconds).set_trans(Tween.TRANS_SINE)


func _put_fuse() -> void:
	_tick_off("fuse")
	if land.thing("fuse").has_node("Fuse"):
		(land.thing("fuse").get_node("Fuse") as Node3D).visible = true
	Audio.play("clunk", 1.3, -4.0)
	Audio.play("zap", 0.7, -10.0)
	Vfx.burst("sparkle", (_anchors["fuse"] as Node3D).global_position + (_anchors["fuse"] as Node3D).global_basis.y * 1.2, WARM, 0.6)
	_count("wake", 2)


func _read(id: String) -> void:
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	if viewer == null:
		return
	(world.get("orbit") as Object).call("set_input", false)
	viewer.show_doc(Words.letters()[id])


# --- In and out of the cab --------------------------------------------------------------------------

func _climb() -> void:
	if seat.taken() or _hopping():
		return
	_fwd = -engine.global_basis.z
	_eye_k = 0.0
	_place_eye(0.0)
	_view = "drive"
	var v: Array = cfg["camera"]["drive"]
	seat.sit(engine, {"at": engine.get_node("Seat"), "look": _eye, "distance": float(v[0]), "pitch": float(v[1]), "fwd": _fwd})
	_on_duty = true
	_dirty = true
	_cut = -1
	_side_down = true
	if part() == "shunt":
		_say("yard")
	Audio.play("an_train_sit")
	_keep()


func _leave() -> void:
	seat.stand(_cab_side(), -engine.global_basis.z)
	_off_duty()


func _off_duty() -> void:
	_on_duty = false
	if _view_tw != null:
		_view_tw.kill()  # his own view is back already (machine_seat.gd stand())
	_run_sound(0.0, false)
	line.halt()
	if part() == "water":
		_rest_crane()
	_mark.visible = false
	_pin.visible = false
	_arrows.multimesh.visible_instance_count = 0
	_keep()


## On the ground beside the cab where there is room, or before the engine's nose (in its shed).
func _cab_side() -> Vector3:
	var reach: TargetReach = TargetReach.for_world(world, true)
	var at_home: bool = line.vehicle(ENGINE)["track"] == "main" and float(line.vehicle(ENGINE)["m"]) < _m("shed") + 8.0
	for off: Vector3 in [Vector3(0.0, 0.0, -6.4)] if at_home else [Vector3(-3.0, 0.0, 1.7), Vector3(3.0, 0.0, 1.7), Vector3(-2.8, 0.0, -2.0), Vector3(2.8, 0.0, -2.0), Vector3(0.0, 0.0, -6.4)]:
		var at: Vector3 = land.mesh_ground((engine.global_transform * off).normalized())
		if reach == null or reach.is_free(at.normalized()):
			return at
	return land.mesh_ground((engine.global_transform * Vector3(0.0, 0.0, -6.4)).normalized())


func _hopping() -> bool:
	var sites: OrbitSites = OrbitSites.of(world)
	return world.get("launching") == true or (sites != null and sites.hop != null and sites.hop.flying)


# --- What comes next ----------------------------------------------------------------------------------

## Where in a run he is: the thing on the line that has to be done now.
func stage() -> String:
	match part():
		"run1":
			if not done("hooked"):
				return "chain"
			if not done("pipe"):
				return "pull"
			return "signal" if not done("gate1") else "kiln"
		"pots":
			return "fetch" if line.made(TRAIN) < 5 else "bay"
		"run2":
			return "stray" if not done("stray") else "quarry"
	return part()


func _plan() -> void:
	_dirty = false
	_planned_for = stage()
	_moves = []
	_aim = {}
	match _planned_for:
		"shunt":
			_moves = line.route_for(Line.ORDER)
		"chain":
			_aim_at("chain", ENGINE, "main", _m("pipe") - float(cfg["chain_before_pipe_m"]))
		"pull":
			_aim_at("pull", ENGINE, "main", float(state["hook_m"]) - float(cfg["pull_m"]) - 0.5)
		"signal", "kiln":
			_beyond("gate1", func() -> void: _aim_at("kiln", ENGINE, "main", _m("kiln")))
		"fetch":
			_moves = line.route_for(TRAIN)
			if not line.route_ok:  # he came in from the other end and has the wagon ahead: round it, past the points
				_moves = line.route_for([], "main", _m("kiln"))
		"bay":
			var bay: int = _bay()
			if bay >= 0:
				var turned: float = -1.0 if bool(line.vehicle("pots")["rev"]) else 1.0
				_aim_at("bay", "pots", "loop", _m("loader") + float(Props.POT_BAYS[bay]) * turned)
		"water":
			_aim_at("crane", "water", "main", _m("crane"))
		"stray":
			_beyond("gate2", func() -> void: _moves = line.route_put({STRAY: "spur"}, 1))
		"quarry":
			_beyond("gate2", func() -> void: _aim_at("quarry", ENGINE, "main", _m("quarry")))
		"deliver":
			var tail: String = _tail()
			if tail != ENGINE:
				_moves = line.route_put({tail: GARDEN[tail]})
				if not line.route_ok:  # Bring a train outside the shunting yard back within reach of the turntable.
					_moves = line.route_for([], "main", _m("quarry"))
	if _moves.is_empty() and not line.route_ok and OS.is_debug_build():  # never seen in play; a map changed under the tracks
		print("[nine] %s: no way (%s), aim %s, trains %s, points %s" % [_planned_for, line.route_ok, _aim, line.to_state()["trains"], line.points])


func _aim_at(id: String, who: String, track: String, m: float) -> void:
	_aim = {"id": id, "who": who, "track": track, "m": m, "window": float((cfg["window"] as Dictionary).get(id, cfg["window"]["mark"]))}
	_moves = line.route_for([], track, m, who)


## The way to something behind a signal that is still red: planned as if it were green.
func _beyond(gate: String, plan: Callable) -> void:
	var was: bool = line.gates[gate]["open"]
	line.set_gate(gate, true)
	plan.call()
	line.set_gate(gate, was)


## The move asked for now ({}: none).
func _move() -> Dictionary:
	if _dirty or _planned_for != stage():
		_plan()
	while not _moves.is_empty() and bool(line.play(_moves[0], _top())["done"]):
		_moves.pop_front()
	return _moves[0] if not _moves.is_empty() else {}


func _tail() -> String:
	var wagons: Array = line.wagons()
	return str(wagons[wagons.size() - 1]) if not wagons.is_empty() else ENGINE


## The next bay without pots: from the front back, as they come under the loader.
func _bay() -> int:
	return str(state["pots"]).find("0")


## Metres to a move's end the way it goes, less than 0 past it, INF: not on the way.
func _left(move: Dictionary) -> float:
	if move.is_empty() or str(move["do"]) != "go":
		return INF
	return _left_to(str(move["who"]), str(move["track"]), float(move["m"]), int(move["dir"]))


func _left_to(who: String, track: String, m: float, dir: int) -> float:
	var v: Dictionary = line.vehicle(who)
	if v["track"] == track:
		return (m - float(v["m"])) * dir * (-1.0 if _against(who) else 1.0)
	var gap: float = line._gap_to(who, dir, track, m, {}, 9000.0)
	if gap >= 0.0:
		return gap
	gap = line._gap_to(who, -dir, track, m, {}, 400.0)
	return -gap if gap >= 0.0 else INF


## Whether the engine's forward runs against the metres of the track this vehicle stands on.
func _against(id: String) -> bool:
	var v: Dictionary = line.vehicle(id)
	return line.frame(str(v["track"]), float(v["m"])).basis.z.dot(line.vehicle_xf(ENGINE).basis.z) < 0.0


## Metres from the place to stand at, INF without one.
func _off_aim() -> float:
	if _aim.is_empty():
		return INF
	return _left_to(str(_aim["who"]), str(_aim["track"]), float(_aim["m"]), 1)


func _at_aim() -> bool:
	return absf(line.speed) < 0.03 and absf(_off_aim()) <= float(_aim.get("window", 0.0))


## Which way the train goes now, or should.
func _heading(move: Dictionary) -> int:
	if absf(line.speed) > 0.2:
		return 1 if line.speed > 0.0 else -1
	return int(move.get("dir", 1)) if not move.is_empty() else 1


# --- Driving --------------------------------------------------------------------------------------------

## What may couple to the front of the engine: only the coal wagon, while it is in the way. Every other wagon
## is counted, and let go of, behind the engine: one in front stayed there for good.
func _nose() -> Array:
	return [STRAY] if part() == "run2" and not done("stray") else []


func _top() -> float:
	var v: Dictionary = cfg["speed"]
	var at: Dictionary = line.vehicle(ENGINE)
	var top: float = float(v["train"]) if line.train_of(ENGINE).size() > 1 else float(v["alone"])
	if part() in ["wake", "shunt"] or stage() == "bay" or stage() == "fetch":
		top = float(v["yard"])
	elif part() == "deliver" or str(at["track"]) != "main":
		top = float(v["deliver"])
	elif not line.wagons(1).is_empty():
		top = float(v["push"])
	var off: float = absf(_off_aim())
	if off < 200.0:
		var least: float = float(v["exact"]) if str(_aim["id"]) in ["chain", "crane", "bay"] else 3.0
		top = minf(top, sqrt(least * least + 1.6 * maxf(off - float(cfg["exact_from_m"]) * 0.3, 0.0)))
	return top


func _drive(delta: float) -> void:
	if _hopping():
		_leave()
		return
	var move: Dictionary = _move()
	var axis: Vector2 = seat.axis() if not _busy else Vector2.ZERO
	var throttle: float = axis.y
	_choose(axis.x, move)
	if throttle == 0.0 and line.speed != 0.0 and absf(_off_aim()) < float(_aim.get("window", 0.0)) * 0.8:
		throttle = -CATCH * signf(line.speed)  # let go on the mark: it stands there
		if absf(line.speed) < 0.12:
			line.halt()
			throttle = 0.0
	# Once all are delivered no key lets go of a wagon, so none couples: its garden stood bare after a load.
	var soft: float = Line.COUPLE_V if not past("deliver") else -1.0
	for ev: Dictionary in line.step(throttle, {"max": _top(), "nose": _nose(), "couple": soft}, delta):
		_on_event(ev)
	if line.speed != 0.0:
		_stood = false
		var blade: Transform3D = engine.global_transform
		if line.speed > 0.2 and line.wagons(1).is_empty():
			land.plough(Transform3D(blade.basis, blade * Vector3(0.0, 0.0, -4.6)), 2.7, line.speed)
		_draw_train()
		_on_the_way(delta)
	elif not _stood:
		_stood = true
		_dirty = true
		_keep()
	_signals()
	_arrive()
	_view_tick(delta)
	_guide(_move())
	_run_sound(axis.y, true)
	if _busy:
		return
	var act: String = _act()
	if part() == "water":  # also when he drives off with E down: the crane has to stop then
		_fill(act == "water" and seat.held("interact"), delta)
	if act != "water" and seat.pressed("interact"):
		_do(act)
	if seat.taken() and seat.pressed("drop") and absf(line.speed) < 0.05:
		_leave()


## A and D: the next points, the table, or in a siding the coupling that E lets go of.
func _choose(x: float, move: Dictionary) -> void:
	if absf(x) < 0.5:
		_side_down = false
		return
	if _side_down:
		return
	_side_down = true
	var side: int = signi(roundi(x))
	if _can_cut_anywhere():
		var most: int = line.wagons().size() - 1
		_cut = clampi((_cut if _cut >= 0 else _asked_cut(move)) + (-side), 0, most)
		Audio.play("tick", 0.9, -8.0)
		return
	var dir: int = _heading(move)
	var next: Dictionary = line.next_points(dir)
	if next.is_empty() or float(next["m_away"]) > POINTS_NEAR_M:
		return
	if line.turn_points(dir, side * dir):
		Audio.play("an_train_points")
		land.throw_points(str(next["id"]), int(line.points[str(next["id"])]))
		_dirty = _dirty or absf(line.speed) < 0.05
	else:
		Audio.play("tick", 0.7, -8.0)


## The train stands with its end in a siding, clear of the points: any coupling may be let go.
func _can_cut_anywhere() -> bool:
	if part() != "shunt" or absf(line.speed) > 0.05 or _tail() == ENGINE:
		return false
	var v: Dictionary = line.vehicle(_tail())
	return Line.START.has(str(v["track"])) and land.length(str(v["track"])) - float(v["m"]) > line.clear_of(str(v["track"])) + 3.2


## The coupling the plan would open: the number of wagons that stay.
func _asked_cut(move: Dictionary) -> int:
	if str(move.get("do", "")) == "uncouple":
		return maxi(line.wagons().find(str(move["b"])), 0)
	return line.wagons().size() - 1


## The engine as it is heard from the cab: idling, then slow and fast steam, and the rails under it.
func _run_sound(throttle: float, manned: bool) -> void:
	var ms: float = absf(line.speed) if manned else 0.0
	var fast: float = smoothstep(4.0, 8.0, ms)
	var slow: float = smoothstep(0.3, 2.0, ms) * (1.0 - fast)
	Audio.loop("an_train_idle", RUN_LEVEL * (1.0 - smoothstep(0.3, 2.5, ms)) if manned else 0.0)
	Audio.loop("an_train_run_slow", RUN_LEVEL * slow)
	Audio.loop("an_train_run_fast", RUN_LEVEL * fast)
	Audio.loop("an_train_rails", RUN_LEVEL * clampf(ms / 8.0, 0.0, 1.0))
	if manned:
		if throttle != 0.0 and _throttle == 0.0:
			if ms > 1.5 and throttle * line.speed < 0.0:
				Audio.play("an_train_brake")
			else:
				Audio.play("an_train_regulator")
		if ms < 0.05 and _ran_ms > 1.0:
			Audio.play("an_train_stop")
			_ran_ms = 0.0
	_ran_ms = maxf(_ran_ms, ms) if ms >= 0.05 else 0.0
	_throttle = throttle


func _on_event(ev: Dictionary) -> void:
	match str(ev["kind"]):
		"touch":
			_dirty = true
			_cut = -1
			var other: String = str(ev["b"])
			if not bool(ev["coupled"]):
				Audio.play("an_train_couple", 1.12)
				if not bool(ev.get("barred", false)):  # in front nothing couples: the hint says which way instead
					EventBus.toast.emit(Words.toast("clank"), "info")
				return
			Audio.play("an_train_couple")
			if other != STRAY:
				EventBus.toast.emit(Words.coupled(other), "info")
			_count_made()
			_keep()
		"end":
			_dirty = true
			Audio.play("an_train_steam_off")
			if str(ev["id"]) == "fence":
				EventBus.toast.emit(Words.hint("fence"), "info")
		"points":
			land.throw_points(str(ev["id"]), int(ev["way"]))
			Audio.play("an_train_points")


func _count_made() -> void:
	if part() != "shunt":
		return
	var n: int = line.made(Line.ORDER)
	if n == 4 and line.wagons().size() > 4:
		n = 3
	GameState.stats["anvil_nine_made"] = n  # it may fall again: wagons go to and fro here
	if n == 4:
		_settle_gates()
		_dirty = true
		Audio.play("fanfare", 1.0, -10.0)
		_say("made")


## What the way itself brings: how far he is, a view, the joints of the rails.
func _on_the_way(delta: float) -> void:
	var m: float = float(line.vehicle(ENGINE)["m"])
	var on_main: bool = line.vehicle(ENGINE)["track"] == "main"
	_joint_m += absf(line.speed) * delta
	_puff_t -= delta * (0.4 + absf(line.speed) * 0.12)
	if _puff_t <= 0.0 and engine.has_node("Smoke"):
		_puff_t = 0.5
		Vfx.burst("puff", (engine.get_node("Smoke") as Node3D).global_position, Color(0.32, 0.3, 0.29, 0.4), 0.7)
	if _joint_m > 12.0:
		_joint_m = 0.0
		Audio.play("an_train_joint", 1.0, -8.0 + absf(line.speed) * 0.5)
	if not on_main:
		return
	var now: String = part()
	var ends: Array = _run(now)
	if ends.is_empty():
		return
	var k: float = (m - float(ends[0])) / (float(ends[1]) - float(ends[0]))
	if now in ["run1", "run2"]:
		_count(now, clampi(int(k * 10.0), 0, 9))
	for id: String in (cfg["views"] as Dictionary).get(now, {}):
		if k > float(cfg["views"][now][id]) and k < 1.0:
			_say(id)


## The metres of the main line where a run begins and ends.
func _run(id: String) -> Array:
	match id:
		"run1": return [_m("yard_end"), _m("kiln")]
		"water": return [_m("kiln"), _m("crane")]
		"run2": return [_m("crane"), _m("quarry")]
	return []


## A signal goes to green when the points behind it are right and he is near enough to see it.
func _signals() -> void:
	if part() == "run1" and done("pipe") and not done("gate1"):
		_signal("gate1", int(line.points["loop_in"]) == 0)
	elif part() == "run2" and not done("gate2"):
		_signal("gate2", line.wagons(1).has(STRAY) and int(line.points["spur"]) == 1)


func _signal(id: String, right: bool) -> void:
	var gap: float = _m(id) - float(line.vehicle(ENGINE)["m"])
	if gap > float(cfg["signal_near_m"]) + 30.0:
		return
	if gap < 60.0 and absf(line.speed) < 4.0:
		_say("signal" if id == "gate1" else "siding")
	if not right or gap > float(cfg["signal_near_m"]):
		return
	line.set_gate(id, true)
	land.gate(id).open()
	Audio.play("an_train_lever")
	Audio.play("ding", 0.8, -8.0)
	_tick_off(id)


## Parts that end by standing in the right place.
func _arrive() -> void:
	if done("hooked") and not done("pipe"):
		_pull_pipe()
	if absf(line.speed) > 0.03 or _aim.is_empty():
		return
	var off: float = _off_aim()  # further than the mark is far enough too
	match str(_aim["id"]):
		"kiln":
			if done("gate1") and off < float(_aim["window"]):
				_count("run1", 10)
				_arrived(SITE_KILN, "kiln")
		"quarry":
			if off < float(_aim["window"]):
				_count("run2", 10)
				_arrived(SITE_QUARRY, "quarry")


func _arrived(site: int, words: String) -> void:
	_settle_gates()
	Audio.play("an_train_arrive_bell")
	_bring_rocket(site)
	_say(words)


## The rocket comes on to the base he has driven to, so that it is never five kilometres behind him.
func _bring_rocket(site: int) -> void:
	var sites: OrbitSites = OrbitSites.of(world)
	if sites != null and sites.rocket_unlocked() and not sites.hop.flying and sites.rocket_site() != site:
		GameState.orbit["rocket_site"] = site


# --- What E does in the cab -----------------------------------------------------------------------------

## What E is for now. The horn whenever nothing else is.
func _act() -> String:
	var still: bool = absf(line.speed) < 0.05
	match stage():
		"shunt":
			if still and (str(_move().get("do", "")) == "uncouple" or (_cut >= 0 and _can_cut_anywhere())):
				return "let_go"
		"chain":
			if _at_aim():
				return "leave"  # also on E: Q may be the player's own key by now (Settings.QUIET)
		"bay":
			if _at_aim():
				return "load"
		"water":
			if _at_aim():
				return "water"
		"stray":
			if still and line.wagons(1).has(STRAY) and _is_clear(STRAY, "spur"):
				return "stray"
		"deliver":
			var tail: String = _tail()
			if still and tail != ENGINE and _is_clear(tail, str(GARDEN[tail])):
				return "leave_wagon"
		"book":
			if still:
				return "book"
	return "horn"


## Far enough into a side track to be left there. Side tracks of the quarry: 0 m at the buffer but the spur.
func _is_clear(id: String, track: String) -> bool:
	var v: Dictionary = line.vehicle(id)
	if str(v["track"]) != track:
		return false
	if track == "spur":
		return float(v["m"]) - 3.2 > line.clear_of("spur")
	return float(v["m"]) < _m(track) + 9.0


func _do(act: String) -> void:
	match act:
		"let_go":
			_let_go()
		"leave":
			_leave()
		"load":
			_load_pots(_bay())
		"stray":
			if line.uncouple(STRAY, ENGINE):
				_uncoupled()
				_tick_off("stray")
				EventBus.toast.emit(Words.toast("stray"), "info")
		"leave_wagon":
			_deliver(_tail())
		"book":
			_read_book()
		_:
			_sound_horn()


func _uncoupled() -> void:
	Audio.play("an_train_uncouple")
	_cut = -1
	_dirty = true
	_keep()


func _let_go() -> void:
	var wagons: Array = line.wagons()
	var stay: int = _cut if _cut >= 0 else _asked_cut(_move())
	if stay < 0 or stay >= wagons.size():
		return
	if line.uncouple(str(wagons[stay - 1]) if stay > 0 else ENGINE, str(wagons[stay])):
		_uncoupled()
		_count_made()


## The loader swings a group of pots onto the bay under it.
func _load_pots(bay: int) -> void:
	if bay < 0 or _busy:
		return
	_busy = true
	var s: float = float(cfg["load_s"])
	var loader: Node3D = land.thing("loader")
	var arm: Node3D = loader.get_node_or_null("Arm") as Node3D
	var load_: Node3D = loader.get_node_or_null("Arm/Hook/Pots") as Node3D
	Audio.play("an_light_crane_start")
	if arm == null or load_ == null:
		_set_pots(bay)
	else:
		load_.visible = true
		var at: Node3D = (nodes["pots"] as Node3D).get_node_or_null("Load%d" % bay) as Node3D
		var down: float = clampf((load_.global_position - at.global_position).dot(engine.global_basis.y) if at != null else 1.5, 0.3, 3.0)
		var tw: Tween = create_tween().set_trans(Tween.TRANS_SINE)
		tw.tween_property(arm, "rotation:y", 0.0, s * 0.4)
		tw.tween_method(func(k: float) -> void: Props.set_hook(loader, k), 0.0, down, s * 0.3)
		tw.tween_callback(func() -> void:
			load_.visible = false
			_set_pots(bay))
		tw.tween_method(func(k: float) -> void: Props.set_hook(loader, k), down, 0.0, s * 0.15)
		tw.tween_property(arm, "rotation:y", LOADER_REST, s * 0.25)
		await tw.finished
	_busy = false
	_dirty = true
	if past("pots"):
		EventBus.toast.emit(Words.toast("bays"), "reward")
		_say("pots_done")


func _set_pots(bay: int) -> void:
	var bits: String = state["pots"]
	bits[bay] = "1"
	state["pots"] = bits
	_show_pots(bay, true)
	Audio.play("an_light_ring_set")
	_count("pots", bits.count("1"))
	_settle_gates()
	_keep()


func _fill(on: bool, delta: float) -> void:
	var crane: Node3D = land.thing("crane")
	var stream: Node3D = crane.get_node_or_null("Spout/Stream") as Node3D
	var spout: Node3D = crane.get_node_or_null("Spout") as Node3D
	_turn(crane, "Spout", 0.0 if on else PI * 0.5, delta * (1.6 if on else 0.5))
	on = on and (spout == null or absf(spout.rotation.y) < 0.02)  # first it swings over the tank
	if stream != null:
		stream.visible = on
	if not on:
		return
	_say("crane")
	var was: float = state["level"]
	state["level"] = minf(was + delta / float(cfg["fill_s"]), 1.0)
	Props.set_level(nodes["water"], float(state["level"]))
	if int(was * 6.0) != int(float(state["level"]) * 6.0):
		Audio.play("steam", 0.55, -14.0)
		Audio.play("lake_lap", 1.2, -10.0)
	if float(state["level"]) < 1.0:
		return
	_rest_crane()
	_count("water", 1)
	_settle_gates()
	Audio.play("ding", 0.8, -4.0)
	EventBus.toast.emit(Words.toast("tank"), "reward")
	_say("tank_done")


## No more water, and the spout swings off the rails.
func _rest_crane() -> void:
	var spout: Node3D = land.thing("crane").get_node_or_null("Spout") as Node3D
	if spout == null:
		return
	if spout.has_node("Stream"):
		(spout.get_node("Stream") as Node3D).visible = false
	spout.create_tween().tween_property(spout, "rotation:y", PI * 0.5, 1.4).set_trans(Tween.TRANS_SINE)


func _deliver(kind: String) -> void:
	var wagons: Array = line.wagons()
	if not line.uncouple(str(wagons[wagons.size() - 2]) if wagons.size() > 1 else ENGINE, kind):
		return
	_uncoupled()
	_show_garden(kind, true)
	EventBus.toast.emit(Words.delivered(kind), "reward")
	Audio.play("chime", 0.8 + 0.08 * _n("anvil_nine_left"), -6.0)
	var home: int = TRAIN.filter(_is_home).size()
	_count("deliver", home)
	if home == 1:
		_say("first_garden")
	elif home == 5:
		_say("last_garden")


## The wagon stands in its garden, off the train.
func _is_home(kind: String) -> bool:
	return str(line.vehicle(kind)["track"]) == str(GARDEN[kind]) and not line.train_of(ENGINE).has(kind)


func _show_garden(kind: String, slowly: bool) -> void:
	_show_load(kind, false)
	if kind == "pots":
		for i: int in 3:
			_show_pots(i, false)
	elif kind == "water":
		Props.set_level(nodes["water"], 0.0)
	var bed: Node3D = land.thing(str(GARDEN[kind]))
	var before: Node3D = bed.get_node_or_null("Before") as Node3D
	var after: Node3D = bed.get_node_or_null("After") as Node3D
	if before != null:
		before.visible = false
	if after != null:
		after.visible = true
		if slowly:
			after.scale = Vector3(1.0, 0.05, 1.0)
			after.create_tween().tween_property(after, "scale", Vector3.ONE, 1.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			Vfx.burst("sparkle", bed.global_position + bed.global_basis.y, Color(0.7, 1.0, 0.6), 1.0)


# --- The pipe on the rails ----------------------------------------------------------------------------

func _pipe_xf() -> Transform3D:
	var f: Transform3D = land.mark_frame("pipe")
	return Transform3D(f.basis, f.origin - f.basis.y * Props.RAIL)


## Beside the rails, by the pipe's near end.
func _hook_spot() -> Transform3D:
	return land.beside("main", _m("pipe") - 1.6, 2.2)


func _chain_wanted() -> bool:
	return stage() == "chain" and absf(_m("pipe") - float(cfg["chain_before_pipe_m"]) - float(line.vehicle(ENGINE)["m"])) <= float(cfg["window"]["chain"]) + 0.3


func _hook_chain() -> void:
	state["hook_m"] = float(line.vehicle(ENGINE)["m"])
	_tick_off("hooked")
	_pose_pipe(0.0)
	Audio.play("an_light_chain")


## The train backs, the chain goes tight and turns the pipe round its far end until it lies beside the rails.
func _pull_pipe() -> void:
	var k: float = clampf((float(state["hook_m"]) - float(line.vehicle(ENGINE)["m"])) / float(cfg["pull_m"]), 0.0, 1.0)
	if k > float(state["pull"]) + 0.02 and int(k * 5.0) != int(float(state["pull"]) * 5.0):
		Audio.play("groan", 0.7 + 0.2 * k, -6.0)
	state["pull"] = maxf(float(state["pull"]), k)
	_pose_pipe(float(state["pull"]))
	if float(state["pull"]) < 1.0:
		return
	_tick_off("pipe")
	line.set_gate("pipe", true)
	_chain.visible = false
	Audio.play("thud", 0.6, 0.0)
	Vfx.burst("dust", _pipe_xf().origin + _pipe_xf().basis.y * 0.4, Color(0.5, 0.3, 0.22, 0.7), 1.6)
	EventBus.toast.emit(Words.toast("pipe"), "reward")


## The pull is in its middle and its left end drags: it swings round and slides back at once, so that the
## chain keeps its length, and comes to lie along the track on the left.
func _pose_pipe(k: float) -> void:
	var pipe: Node3D = land.thing("pipe")
	var home: Transform3D = _pipe_xf()
	var hook: Node3D = pipe.get_node_or_null("Hook") as Node3D
	var ring: float = hook.position.z if hook != null else 0.8
	var nose: float = _m("pipe") - float(state["hook_m"]) - Line.ENGINE_LEN * 0.5  # the coupler, metres before the pipe
	var chain: float = maxf(nose - ring, PIPE_HALF + ring + 0.3)
	var turn: float = deg_to_rad(92.0) * k
	var x: float = -PIPE_HALF * (1.0 - cos(turn)) - ring * sin(turn)
	var slide: float = nose + float(cfg["pull_m"]) * k - sqrt(chain * chain - x * x) - PIPE_HALF * sin(turn) - ring * cos(turn)
	var about := Basis(Vector3.UP, -turn)
	var pivot := Vector3(-PIPE_HALF, 0.0, 0.0)
	pipe.global_transform = home * Transform3D(about, pivot - about * pivot + Vector3(0.0, 0.0, maxf(slide, 0.0)))
	_chain.visible = done("hooked") and not done("pipe") and hook != null
	if _chain.visible:
		var a: Vector3 = (engine.get_node("Front") as Node3D).global_position
		var b: Vector3 = hook.global_position
		var y: Vector3 = b - a
		var side: Vector3 = y.cross(home.basis.y).normalized()
		_chain.global_transform = Transform3D(Basis(side, y, side.cross(y).normalized()), (a + b) * 0.5)


# --- The horn, and who answers ------------------------------------------------------------------------

func _build_bells() -> void:
	for run: String in cfg["horns"]:
		var ends: Array = _run(run)
		for i: int in (cfg["horns"][run] as Array).size():
			var m: float = lerpf(ends[0], ends[1], float(cfg["horns"][run][i]))
			var n: Node3D = _model("garden_bed", ["saplings" if _bells.size() % 2 == 0 else "soil"])
			add_child(n)
			n.global_transform = _free_beside(m)
			_bells["%s:%d" % [run, i]] = {"m": m, "part": run, "node": n}
			_show_bell("%s:%d" % [run, i])


## A level spot some way off the line where nothing of the land between the bases stands.
func _free_beside(m: float) -> Transform3D:
	var pieces: Array = (trail.get("land") as Object).call("all_pieces") if trail.get("land") != null else []
	var best: Transform3D = land.beside("main", m, 17.0)
	for k: int in 40:
		@warning_ignore("integer_division")
		var side: float = [17.0, -19.0, 21.0, -23.0][k % 4]
		@warning_ignore("integer_division")
		var on: float = float(k / 4) * 9.0
		var xf: Transform3D = land.beside("main", m + on, side, 0.0, -PI * 0.5 * signf(side))
		var free: bool = true
		for p: Object in pieces:
			if (p.get("xf") as Transform3D).origin.distance_to(xf.origin) < (p.get("size") as Vector2).length() * 0.5 + 5.0:
				free = false
				break
		if free:
			best = xf
			break
	_keep_free("nine:bell:%d" % int(m), best, Vector2(7.0, 7.4))
	return best


## No junk on this ground, now or later.
func _keep_free(id: String, xf: Transform3D, size: Vector2) -> void:
	var keep: YardKeepOut = (trail.get("ctx") as Dictionary).get("keep_out")
	if keep != null:
		keep.add_world(id, [[xf, Rect2(-size * 0.5, size)]], true)
	var sites: OrbitSites = OrbitSites.of(world)
	if sites != null and sites.sm != null:
		sites.sweep_ground(xf.origin, size.length() * 0.5 + 2.0)


## A garden somebody looks after already. Its lantern is lit once he has answered.
func _show_bell(id: String) -> void:
	var n: Node3D = _bells[id]["node"]
	for nm: String in ["Before", "After"]:
		if n.has_node(nm):
			(n.get_node(nm) as Node3D).visible = nm == "After"
	if n.has_node("After/Light"):
		(n.get_node("After/Light") as Node3D).visible = done(id)


## The garden that waits for the horn here ("" none).
func _bell_near() -> String:
	var v: Dictionary = line.vehicle(ENGINE)
	if str(v["track"]) != "main":
		return ""
	for id: String in _bells:
		var ahead: float = float(_bells[id]["m"]) - float(v["m"])
		if not done(id) and str(_bells[id]["part"]) == part() and ahead < float(cfg["horn_near_m"]) and ahead > -float(cfg["horn_near_m"]) * 0.4:
			return id
	return ""


func _sound_horn() -> void:
	Audio.play("an_train_whistle", 1.0, 0.0, 0.0)
	var id: String = _bell_near()
	if id == "":
		return
	_tick_off(id)
	await get_tree().create_timer(1.5).timeout
	Audio.play("tidewell_bell", 1.5, -9.0)
	_show_bell(id)
	EventBus.toast.emit(Words.toast("answered"), "info")
	_say("bell" if id.begins_with("run1") else "garden_bell")


## Two notes of an old air horn, a fourth apart, with a little breath in them.
static func _horn_wave() -> AudioStreamWAV:
	var rate: int = 22050
	var n: int = int(rate * 1.25)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var breath: float = 0.0
	for i: int in n:
		var t: float = float(i) / rate
		var env: float = smoothstep(0.0, 0.09, t) * (1.0 - smoothstep(0.85, 1.25, t))
		var bend: float = 1.0 - 0.03 * exp(-t * 14.0)
		var v: float = 0.0
		for tone: Array in [[233.1, 0.5], [311.1, 0.42]]:
			var a: float = TAU * float(tone[0]) * bend * t
			v += float(tone[1]) * (sin(a) + 0.55 * sin(a * 2.0) + 0.3 * sin(a * 3.0) + 0.14 * sin(a * 4.0) + 0.07 * sin(a * 5.0))
		breath = lerpf(breath, rng.randf_range(-1.0, 1.0), 0.3)
		data.encode_s16(i * 2, int(clampf((v * 0.42 + breath * 0.07) * env, -1.0, 1.0) * 26000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav


# --- What he sees ----------------------------------------------------------------------------------------

func _draw_train() -> void:
	var near: Array = []
	for v: Dictionary in line.vehicles:
		var id: String = v["id"]
		var xf: Transform3D = line.vehicle_xf(id)
		(nodes[id] as Node3D).global_transform = xf
		Props.roll(nodes[id], float(v["m"]) * (-1.0 if bool(v["rev"]) else 1.0))
		near.append(xf)
	if part() in ["deliver", "book", ""]:
		land.ride(near)


func _place_eye(delta: float) -> void:
	var a: Vector3 = (engine.get_node("Look") as Node3D).global_position
	var tail: Node3D = nodes[_tail()]
	# So far behind the last wagon that the points and what he backs up to are in the picture.
	var b: Vector3 = tail.global_transform * Vector3(0.0, 1.6, EYE_BACK_M if not _reversed(tail) else -EYE_BACK_M)
	var back: bool = _view == "yard" and int((_moves[0] if not _moves.is_empty() else {}).get("dir", 1)) < 0
	var end: float = 1.0 if back else 0.0
	_eye_k = end if Settings.reduced_motion else move_toward(_eye_k, end, delta * 0.8)
	_eye.global_transform = Transform3D(engine.global_basis, a.lerp(b, smoothstep(0.0, 1.0, _eye_k)))


func _reversed(n: Node3D) -> bool:
	return n.global_basis.z.dot(engine.global_basis.z) < 0.0


## The view turns with the engine. In the yards it looks down from higher up, at the end that moves first.
func _view_tick(delta: float) -> void:
	var fwd: Vector3 = -engine.global_basis.z
	var up: Vector3 = engine.global_basis.y
	if _fwd != Vector3.ZERO:
		seat.turn_view(_fwd.slide(up).signed_angle_to(fwd.slide(up), up))
	_fwd = fwd
	var want: String = "drive"
	if stage() in ["shunt", "fetch", "deliver"]:
		want = "yard"
	elif stage() in ["bay", "water", "chain", "pull"] and absf(_off_aim()) < 30.0:
		want = "close"
	var still: bool = Settings.reduced_motion
	var reframe: bool = want != _view or (still and _view_tw != null and _view_tw.is_running())
	var previous_end: float = _eye_k
	if still:
		_view = want  # Cut to the right end of the train and its new lens together.
	_place_eye(delta)
	if not reframe and (not still or previous_end == _eye_k):
		return
	var cam: SphereCam = (world.get("orbit") as SliceOrbit).cam
	if reframe:
		_view = want
		var v: Array = cfg["camera"][want]
		if _view_tw != null:
			_view_tw.kill()
		var distance: float = minf(float(v[0]), cam.max_distance)
		if still:
			_view_tw = null
			cam.distance = distance
			cam.pitch = float(v[1])
		else:
			_view_tw = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
			_view_tw.tween_property(cam, "distance", distance, 1.2)
			_view_tw.tween_property(cam, "pitch", float(v[1]), 1.2)
	if still and cam.target == _eye:
		cam.snap()


## The hint, the prompt, the strip, the white mark, the arrows over the points and the pin.
func _guide(move: Dictionary) -> void:
	var dir: int = _heading(move)
	var act: String = _act()
	var still: bool = absf(line.speed) < 0.05
	var next: Dictionary = line.next_points(dir)
	var near: bool = not next.is_empty() and float(next["m_away"]) < POINTS_NEAR_M * (0.5 if part() in ["shunt", "deliver"] else 1.0) and not line.points_locked(str(next["id"]))
	var cutting: bool = _can_cut_anywhere()
	var keys: Array = [["@move", Words.key("drive")]]
	if cutting:
		keys.append(["move_left", ""])
		keys.append(["move_right", Words.key("coupling")])
	elif near:
		keys.append(["move_left", ""])
		keys.append(["move_right", Words.key("table" if str(next["id"]) == "table" else "points")])
	if act == "horn" and _bell_near() == "":
		keys.append(["interact", Words.prompt("horn")])
	if act == "leave":
		keys.append(["interact", Words.key("leave")])
	elif still:
		keys.append(["drop", Words.key("leave")])
	seat.set_keys(keys)
	if _busy:
		seat.say("")
	elif not act in ["horn", "leave"] or _bell_near() != "":  # "leave": the hint says why, the keys below say how
		seat.say(Words.e(Words.prompt(act)))
	else:
		var text: String = _hint(move)
		seat.say("~ " + text if text != "" else "")
	_show_mark(move)
	_show_arrows(dir, next if near else {})
	_pin.visible = act == "let_go"
	if _pin.visible:
		var wagon: Node3D = nodes[str(line.wagons()[_cut if _cut >= 0 else _asked_cut(move)])]
		_pin.global_transform = Transform3D(engine.global_basis, wagon.global_transform * Vector3(0.0, 2.6, 3.2 if _reversed(wagon) else -3.2))


func _hint(move: Dictionary) -> String:
	var left: float = _left(move)
	var set_first: Dictionary = line.play(move, _top())["points"] if not move.is_empty() and str(move["do"]) == "go" else {}
	var wrong: bool = not set_first.is_empty()
	match stage():
		"shunt", "fetch":
			if move.is_empty():
				return ""
			if int(move.get("dir", 1)) > 0:
				return Words.metres(Words.hint("pull_out"), maxf(left, 0.0))
			if str(move.get("touch", "")) != "":
				return Words.metres(Words.hint("back_in" if wrong else "touch"), maxf(left, 0.0))
			if stage() == "fetch":
				return Words.hint("stray_back")
			return Words.hint("back_set") if wrong else Words.metres(Words.hint("back_empty"), maxf(left, 0.0))
		"chain":
			if _at_aim():
				return Words.hint("chain")
			return _mark_hint("start")
		"pull":
			return Words.metres(Words.hint("pull_pipe"), maxf((1.0 - float(state["pull"])) * float(cfg["pull_m"]), 0.0))
		"signal":
			var gap: float = _m("gate1") - float(line.vehicle(ENGINE)["m"])
			return Words.metres(Words.hint("red"), maxf(gap - 4.0, 0.0)) if gap < 220.0 else Words.hint("onward")
		"kiln":
			return _mark_hint("onward")
		"bay":
			return Words.hint("bay")
		"water":
			return Words.metres(Words.hint("crane"), left) if left < 160.0 and left > float(_aim["window"]) else _mark_hint("onward")
		"stray":
			if not line.wagons(1).has(STRAY):
				var to: float = float(line.vehicle(STRAY)["m"]) - float(line.vehicle(ENGINE)["m"]) - 7.2
				return Words.metres(Words.hint("stray"), maxf(to, 0.0)) if to < 260.0 else Words.hint("onward")
			return Words.hint("stray_points" if int(line.points["spur"]) == 0 else "stray_in")
		"quarry":
			if int(move.get("dir", 1)) < 0:
				return Words.hint("stray_back")
			return Words.hint("straight") if wrong else _mark_hint("onward")
		"deliver":
			if int(move.get("dir", 1)) > 0:
				return Words.metres(Words.hint("over_points"), maxf(left, 0.0))
			if wrong and set_first.has("turn"):
				return Words.hint("to_table")
			return Words.hint("table") if wrong else Words.metres(Words.hint("garden"), maxf(left, 0.0))
	return ""


func _mark_hint(far: String) -> String:
	var off: float = _off_aim()
	if off < -float(_aim.get("window", 0.0)):
		return Words.hint("too_far")
	return Words.metres(Words.hint("mark"), maxf(off, 0.0)) if off < 160.0 else Words.hint(far)


func _show_mark(move: Dictionary) -> void:
	if not _aim.is_empty():
		var f: Transform3D = line.frame(str(_aim["track"]), float(_aim["m"]))
		_mark.visible = true
		_mark.global_transform = Transform3D(f.basis, f.origin - f.basis.y * Props.RAIL)
		return
	if move.is_empty() or str(move["do"]) != "go" or str(move["touch"]) != "" or not (line.play(move, _top())["points"] as Dictionary).is_empty():
		_mark.visible = false
		_marked = {}
		return
	if is_same(_marked, move):
		return
	# In the yards it lies where the end that goes first will stand, not under the train.
	var path: PackedVector3Array = line.path_ahead(maxf(_left(move), 0.0), int(move["dir"]))
	_marked = move
	_mark.visible = path.size() > 1
	if _mark.visible:
		var o: Vector3 = path[path.size() - 1]
		var f: Transform3D = Line._look(o, (o - path[path.size() - 2]) * int(move["dir"]), o.normalized())
		_mark.global_transform = Transform3D(f.basis, f.origin - f.basis.y * Props.RAIL)


## The way that is set now, drawn between the rails from the next points on.
func _show_arrows(dir: int, next: Dictionary) -> void:
	var mm: MultiMesh = _arrows.multimesh
	if next.is_empty():
		mm.visible_instance_count = 0
		return
	var path: PackedVector3Array = line.path_ahead(float(next["m_away"]) + 24.0, dir)
	var from: int = maxi(int(float(next["m_away"]) / 2.0) - 2, 1)
	var n: int = 0
	for i: int in range(from, path.size() - 1):
		if n >= mm.instance_count:
			break
		var up: Vector3 = path[i].normalized()
		var z: Vector3 = -(path[i + 1] - path[i]).normalized()
		mm.set_instance_transform(n, Transform3D(Basis(up.cross(z).normalized(), up, z), path[i] - up * 0.06))
		n += 1
	mm.visible_instance_count = n


# --- What the guides look like ------------------------------------------------------------------------------

static func _paint(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	m.emission_enabled = true  # so that the paint is seen in the dark, no more
	m.emission = c
	m.emission_energy_multiplier = 0.12
	return m


## A white board between the rails and a banded stake to the right of them.
static func _white_mark() -> Node3D:
	var b: KitMesh.Builder = Props.Yard.builder(41)
	b.box("paint:#d9d4c4", Vector3(1.24, 0.06, 0.42), KitMesh.xf(Vector3(0.0, 0.2, 0.0)), 0.012)
	for k: int in 5:
		b.box("paint:#d9d4c4" if k % 2 == 0 else "paint:#6d2a20", Vector3(0.13, 0.34, 0.13), KitMesh.xf(Vector3(1.95, 0.17 + 0.34 * k, 0.0)), 0.012)
	b.box("paint:#d9d4c4", Vector3(0.5, 0.2, 0.05), KitMesh.xf(Vector3(1.72, 1.6, 0.08)), 0.012)
	var root := Node3D.new()
	root.add_child(KitMesh.instance(b, "repaired", false))
	return root


## A small painted wedge that points down at a coupling.
static func _pointer() -> Node3D:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.3
	cone.bottom_radius = 0.0
	cone.height = 0.6
	cone.radial_segments = 4
	cone.rings = 0
	var mi := MeshInstance3D.new()
	mi.mesh = cone
	mi.material_override = _paint(Color(0.86, 0.82, 0.7))
	return mi


## A flat arrow head, pointing along -Z.
static func _chevron() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var q: Array[Vector3] = [Vector3(0, 0, -0.42), Vector3(0.46, 0, 0.1), Vector3(0.46, 0, 0.38), Vector3(0, 0, -0.14), Vector3(-0.46, 0, 0.38), Vector3(-0.46, 0, 0.1)]
	for t: Array in [[0, 1, 2], [0, 2, 3], [0, 3, 4], [0, 4, 5]]:
		for i: int in t:
			st.set_normal(Vector3.UP)
			st.add_vertex(q[i])
	var m: StandardMaterial3D = _paint(Color(0.86, 0.82, 0.7))
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(m)
	return st.commit()


# --- WREN --------------------------------------------------------------------------------------------------

## A line of hers, once in a game.
func _say(id: String) -> void:
	if done("say:" + id):
		return
	(state["done"] as Array).append("say:" + id)
	var wren: Wren = world.get("wren") as Wren
	var text: String = Words.wren(id)
	if wren != null and wren.awake() and text != "":
		wren.speak(text, wren.stage())


# --- The book and the last scene -----------------------------------------------------------------------------

func _read_book() -> void:
	if _busy:
		return
	_busy = true
	if seat.taken():
		_leave()
	Audio.play("sweep", 1.3, -6.0)
	_read("book")
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	if viewer != null and viewer.is_open:
		await viewer.closed
	await _evening()
	_busy = false


## Dusk over the quarry: the lights of the gardens come on, one after another. The step is done when it ends.
func _evening() -> void:
	if not await trail.call("stage_free", self, 0.5):
		return  # the book lies there still
	var film := Cine.new()
	film.world = world
	add_child(film)
	film.begin()
	StoryScene.stand_still(world)
	film.cam.far = 7000.0
	film.fade_to(1.0, 0.6)
	await film.hold(0.7)
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	var frozen: bool = sky.frozen if sky != null else false
	var mid: Transform3D = land.mark_frame("turntable")
	if sky != null:
		sky.time_of_day = DUSK
		sky.spin = sky.phase_for(DUSK, mid.origin)
		sky.frozen = true
	_light_lanterns(true)
	_frame_gardens(film.cam, mid)
	await film.hold(0.6)
	film.fade_to(0.0, 1.4)
	await film.hold(2.4)
	for text: String in Words.closing():
		film.wren(text)
		if await film.hold(5.4):
			break
	GameState.stats["anvil_nine_book"] = 1
	_tick_off("evening")
	if sky != null:
		sky.frozen = frozen
	if _lanterns != null:
		_all_lit()
	EventBus.toast.emit(Words.toast("delivered"), "reward")
	Audio.play("fanfare", 1.0, -8.0)
	await film.end()


## From behind the turntable, over it and the five gardens, slowly up and back.
func _frame_gardens(cam: Camera3D, mid: Transform3D) -> void:
	var up: Vector3 = mid.basis.y
	var out: Vector3 = _gardens_way(mid)
	var a: Vector3 = mid.origin - out * 20.0 + up * 6.0
	var z: Vector3 = mid.origin - out * 38.0 + up * 15.0
	var at: Vector3 = mid.origin + out * 46.0 + up * 1.0
	cam.fov = 54.0
	Cine.camera_move(cam, func(k: float) -> void:
		cam.look_at_from_position(a.lerp(z, k), at, up), 26.0)


## From the turntable to the middle garden.
func _gardens_way(mid: Transform3D) -> Vector3:
	return (land.mark_frame("garden_2").origin - mid.origin).slide(mid.basis.y).normalized()


## Lanterns stand among pots in rows behind the gardens: the ones nobody had seen. They stay lit.
func _light_lanterns(slowly: bool) -> void:
	if _lanterns == null:
		_build_lanterns()
	var glow: MultiMesh = (_lanterns.get_node("Glow") as MultiMeshInstance3D).multimesh
	if not slowly:
		_all_lit()
		return
	glow.visible_instance_count = 0
	var n: int = glow.instance_count
	var tw: Tween = _lanterns.create_tween()
	tw.tween_interval(3.2)
	tw.tween_method(func(k: float) -> void:
		var on: int = int(k)
		if on != glow.visible_instance_count:
			glow.visible_instance_count = on
			if on % 4 == 1:
				Audio.play("chime", 0.7 + 0.5 * on / n, -14.0), 0.0, float(n), n * float(cfg["lanterns"]["each_s"]))
	for i: int in _lanterns.get_child_count():
		var lit: OmniLight3D = _lanterns.get_child(i) as OmniLight3D
		if lit != null:
			lit.light_energy = 0.0
			lit.create_tween().tween_property(lit, "light_energy", 2.6, 2.0).set_delay(3.4 + i * 0.7)


func _all_lit() -> void:
	var glow: MultiMesh = (_lanterns.get_node("Glow") as MultiMeshInstance3D).multimesh
	glow.visible_instance_count = glow.instance_count
	for n: Node in _lanterns.get_children():
		if n is OmniLight3D:
			(n as OmniLight3D).light_energy = 2.6


func _build_lanterns() -> void:
	_lanterns = Node3D.new()
	add_child(_lanterns)
	var mid: Transform3D = land.mark_frame("turntable")
	var out: Vector3 = _gardens_way(mid)
	var reach: TargetReach = TargetReach.for_world(world, true)
	var spots: Array[Transform3D] = []
	var c: Dictionary = cfg["lanterns"]
	for r: float in c["rows"]:
		var half: float = deg_to_rad(float(c["half_angle_deg"]))
		var n: int = int(2.0 * half * r / float(c["every_m"]))
		for i: int in n + 1:
			var a: float = lerpf(-half, half, float(i) / n) + 0.06 * sin(i * 2.7 + r)
			var d: Vector3 = (mid.origin + out.rotated(mid.basis.y, a) * (r + 1.6 * sin(i * 1.9 + r))).normalized()
			if not land.grows_at(d * mid.origin.length(), 1.2) or (reach != null and not reach.is_free(d)):
				continue
			var z: Vector3 = (mid.origin - land.mesh_ground(d)).slide(d).normalized().rotated(d, 0.5 * sin(i * 3.1))
			var xf := Transform3D(Basis(d.cross(z).normalized(), d, z), land.mesh_ground(d))
			spots.append(xf)
			_keep_free("nine:lamp:%d" % spots.size(), xf, Vector2(2.2, 1.6))
	var b: KitMesh.Builder = Props.Yard.builder(77)
	b.box("dark_steel", Vector3(0.07, 1.5, 0.07), KitMesh.xf(Vector3(0.0, 0.7, 0.0)), 0.01)
	b.box("dark_steel", Vector3(0.05, 0.05, 0.36), KitMesh.xf(Vector3(0.0, 1.42, 0.14)), 0.01)
	b.cyl("dark_steel", 0.13, 0.05, KitMesh.xf(Vector3(0.0, 1.34, 0.28)), 0.01, 10)
	b.cyl("dark_steel", 0.11, 0.04, KitMesh.xf(Vector3(0.0, 1.06, 0.28)), 0.01, 10)
	for p: Vector3 in [Vector3(-0.5, 0.0, 0.1), Vector3(0.45, 0.0, 0.2), Vector3(0.15, 0.0, 0.55)]:
		Props.Yard.pot(b, KitMesh.xf(p), 0.2 + 0.05 * p.x, 1.0)
	var holder := Node3D.new()
	var stand: MeshInstance3D = Props.Yard.node(b, holder, "Stand", "yard")
	var lens := CylinderMesh.new()
	lens.top_radius = 0.085
	lens.bottom_radius = 0.085
	lens.height = 0.24
	lens.radial_segments = 10
	lens.rings = 0
	var hot := StandardMaterial3D.new()
	hot.albedo_color = Color(0.5, 0.34, 0.16)
	hot.emission_enabled = true
	hot.emission = WARM
	hot.emission_energy_multiplier = 2.4
	lens.material = hot
	for it: Array in [["Stands", stand.mesh, Vector3.ZERO], ["Glow", lens, Vector3(0.0, 1.2, 0.28)]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = it[1]
		mm.instance_count = spots.size()
		for i: int in spots.size():
			mm.set_instance_transform(i, spots[i] * Transform3D(Basis(), it[2]))
		var mi := MultiMeshInstance3D.new()
		mi.name = str(it[0])
		mi.multimesh = mm
		mi.visibility_range_end = 420.0
		_lanterns.add_child(mi)
	if stand.material_override != null:
		(_lanterns.get_node("Stands") as MultiMeshInstance3D).material_override = stand.material_override
	holder.free()
	for i: int in 6:  # pools of light for all of them: a few lamps are enough
		if spots.is_empty():
			break
		@warning_ignore("integer_division")
		var xf: Transform3D = spots[(i * 2 + 1) * spots.size() / 12]
		var lit := OmniLight3D.new()
		lit.light_color = WARM
		lit.light_energy = 2.6
		lit.omni_range = 13.0
		lit.shadow_enabled = false
		lit.distance_fade_enabled = true
		lit.distance_fade_begin = 180.0
		_lanterns.add_child(lit)
		lit.global_position = xf * Vector3(0.0, 1.9, 0.3)


# --- Near and far ----------------------------------------------------------------------------------------------

func _tend() -> void:
	if seat.taken():
		if line.speed != 0.0:
			_keep()
		return
	if _on_duty:  # the rocket took him out of the seat
		_off_duty()
	_come_round()


## Where the train may wait for him, by the base it is at: [[site, metres of the engine or -1: it stays]..].
func _places() -> Array:
	match stage():
		"wake", "shunt": return [[SITE_SHED, -1.0]]
		"chain", "pull": return [[SITE_SHED, _m("yard_end") - 12.0]]
		"signal": return [[SITE_SHED, _m("yard_end") - 12.0], [SITE_KILN, _m("gate1") - 10.0]]
		"kiln": return [[SITE_KILN, _m("kiln") - 20.0]]
		"fetch", "bay": return [[SITE_KILN, _m("kiln")]]
		"water": return [[SITE_KILN, _m("kiln") + 62.0]]
		"stray":
			if line.wagons(1).has(STRAY):
				return [[SITE_QUARRY, _m("gate2") - 12.0]]
			return [[SITE_KILN, _m("kiln") + 62.0], [SITE_QUARRY, _stray_m() - 14.0]]
		"quarry": return [[SITE_QUARRY, _m("gate2") - 12.0]]
		"deliver", "book": return [[SITE_QUARRY, _m("quarry")]]
	return [[SITE_QUARRY, -1.0]]


## Nobody is ever stranded: left in the middle of nowhere, the engine comes round to the base he is at.
func _come_round() -> void:
	var lumi: Vector3 = (world.get("patch") as Node3D).global_position
	if engine.global_position.distance_to(lumi) < float(cfg["recall_from_m"]) or _hopping():
		return
	for place: Array in _places():
		var hub: Vector3 = trail.call("hub_pos", int(place[0]))
		if float(place[1]) >= 0.0 and hub.distance_to(lumi) < float(cfg["near_base_m"]):
			if hub.distance_to(engine.global_position) > YARD_M:  # else it is there already, at the yard's far end
				move_train(float(place[1]))
			return


## Return the coupled train to the main line, even from a siding or across points. The coal wagon can
## stand in front of the engine. Leave other rows, the points and the gates where they were.
func move_train(engine_m: float) -> bool:
	if not is_finite(engine_m) or line.train_of(ENGINE).is_empty():
		return false
	var nose: float = engine_m + float(line.vehicle(ENGINE)["len"]) * 0.5
	for id: String in line.wagons(1):
		nose += float(line.vehicle(id)["len"])
	if nose > line.length("main") or nose < line.train_length():
		return false
	var d: Dictionary = line.to_state()
	for row: Array in d["trains"]:
		if not row.any(func(v: Dictionary) -> bool: return str(v["id"]) == ENGINE):
			continue
		for v: Dictionary in row:
			v["track"] = "main"
			v["m"] = nose - float(v["len"]) * 0.5
			v["rev"] = v["flip"]  # The engine faces increasing metres on the main line.
			nose -= float(v["len"])
		break
	if not line.from_state(d):
		return false
	if stage() == "pull":  # the chain is let go of; it is hooked on again
		(state["done"] as Array).erase("hooked")
		_chain.visible = false
	_dirty = true
	_draw_train()
	_keep()
	return true


# --- What the card asks (foundry_trail.gd) ------------------------------------------------------------------------

func trail_site(_def: Dictionary) -> int:
	if not ready_ or seat.taken():
		return -1
	var best: Array = []
	for place: Array in _places():
		if best.is_empty() or _to_hub(place) < _to_hub(best):
			best = place
	return int(trail.call("flight", int(best[0]), engine.global_position))


func _to_hub(place: Array) -> float:
	return (trail.call("hub_pos", int(place[0])) as Vector3).distance_to(engine.global_position)


func trail_target(_def: Dictionary) -> Variant:
	if not ready_:
		return trail.call("hub_pos", SITE_SHED)
	if not seat.taken():
		if part() == "wake" and not done("fuse"):
			return (_anchors["fuse" if done("doors") else "doors"] as Node3D).global_position
		if _chain_wanted():
			return (_anchors["chain"] as Node3D).global_position
		return _cab_side()
	if stage() == "signal":
		return land.mark_frame("gate1").origin
	if stage() == "stray" and not line.wagons(1).has(STRAY):
		return (nodes[STRAY] as Node3D).global_position
	if not _aim.is_empty():
		return line.pos(str(_aim["track"]), float(_aim["m"]))
	var move: Dictionary = _moves[0] if not _moves.is_empty() else {}
	if str(move.get("do", "")) == "go":
		if str(move["touch"]) != "":
			return (nodes[str(move["touch"])] as Node3D).global_position
		return line.pos(str(move["track"]), float(move["m"]))
	return engine.global_position


func trail_press(_def: Dictionary) -> bool:
	return ready_


## The test player at the controls: the keys only, as a person has them.
func trail_play(_def: Dictionary, delta: float) -> bool:
	if not ready_:
		return false
	if _busy:
		return true
	if not seat.taken():
		return false
	seat.bot = true
	seat.bot_axis = Vector2.ZERO
	_bot_t -= delta
	if absf(line.speed) < 0.05 and stage() == "chain" and _at_aim():
		_bot_press("drop")
		return true
	var act: String = _act()
	if act == "water":
		seat.bot_press("interact")
		return true
	if act != "horn" or _bell_near() != "":
		_bot_press("interact")
		if act != "horn":
			return true
	var move: Dictionary = _move()
	if move.is_empty():
		return true
	var now: Dictionary = line.play(move, _top())
	seat.bot_axis = Vector2(0.0, float(now["throttle"]))
	var dir: int = int(move.get("dir", 1))
	var next: Dictionary = line.next_points(dir)
	# One tap at a time, let go once it was read: this runs several times to one read at a high time scale.
	if int(now["turn"]) != 0 and not _side_down and not next.is_empty() and float(next["m_away"]) < POINTS_NEAR_M - 10.0:
		seat.bot_axis = Vector2(int(now["turn"]) * dir, 0.0)
	return true


func _bot_press(action: String) -> void:
	if _bot_t <= 0.0:
		_bot_t = 0.7
		seat.bot_press(action)

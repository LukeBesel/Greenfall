extends Node3D
## Night shift: Lumi brings the current back to the workers' streets outside Furnace Row
## (docs/planets/ANVIL_CHAPTERS.md, section 3). This node owns the play. The cable as numbers is
## night_cable.gd, the switchboard night_board.gd, every model night_props.gd, the seat
## machine_seat.gd, the words night_words.gd, the numbers and every place night.json.
##
## PARTS lists the card's steps with their stat and target. The first whose stat is short is the one
## being played (part()), so the work goes on at once while the card still says well done.
##
## THE GROUND. All places are flat metres in the base's own frame (_flat, _at): x east, y south. What
## stands there is built once the chapter is near and stays. Lanes along every way the cable can take are
## kept free: junk goes aside in its own hex or away, without pay and without counting as cleaned.
##
## THE CABLE follows the hand every frame. What is drawn (class Rope) lies where he walked and is drawn
## tight only bit by bit, or at once when the numbers say it is tight. At its end he is slowed by the
## metres he still has (_hold_back), long before it is tight, so nothing ever jerks him.
##
## Saved: GameState.flags[STATE] = {"done": [ids], "fuse": amps in his hand, "boxes": "010",
## "lines": {id: night_cable state}, "boards": {id: night_board state}}.

const Words := preload("res://planet/planets/anvil/night_words.gd")
const Cable := preload("res://planet/planets/anvil/night_cable.gd")
const Board := preload("res://planet/planets/anvil/night_board.gd")
const Props := preload("res://planet/planets/anvil/night_props.gd")
const Seat := preload("res://planet/planets/anvil/machine_seat.gd")
const RailLand := preload("res://planet/planets/anvil/rail_land.gd")
const PATH: String = "res://planet/planets/anvil/night.json"
const STATE: String = "anvil_night"
const FIRST: String = "anvil_night_fuses"
const PARTS: Array = [["fuses", "anvil_night_ready", 3], ["line1", "anvil_night_hung1", 3], ["street", "anvil_night_lit1", 3],
	["line2", "anvil_night_hung2", 5], ["share", "anvil_night_lit2", 5], ["line3", "anvil_night_hung3", 5], ["on", "anvil_night_on", 1]]
const LINES: Array[String] = ["line1", "line2", "line3", "line4"]
const POLL_S: float = 0.3
const GROW_M: float = 0.25        # the cable keeps this far off a wall
const WALK_OFF_M: float = 1.1     # and Lumi this far, when the test player walks
const LANE_M: float = 4.0         # half a lane
const HAND := Vector3(0.0, 0.62, 0.34)  # where he holds the end, in his own frame
const JUMP_M: float = 5.0         # further in one tick: he was carried off, not walking
const REST_S: float = 0.5         # after hanging, E does nothing for a moment
const PROMPT_PX: float = 60.0
const DIAL_LIMIT: float = 0.7     # where the red begins on the big meter
const CLEAR_US: int = 1500
const WARM := Color(1.0, 0.74, 0.42)
const LIT_FROM: float = 0.755     # the hours the street is lit (SkyDirector.time_of_day)
const LIT_TILL: float = 0.245

var trail: Node
var seat: Seat
var world: Node
var cfg: Dictionary = {}
var ready_: bool = false
var state: Dictionary = {}
var frame := Transform3D.IDENTITY # the base's ground
var lines: Dictionary = {}        # id -> Cable
var ropes: Dictionary = {}        # id -> Rope
var board: Board
var hut: Node3D

var _use: Interactables
var _wait: float = 0.0
var _lumi: Patch
var _tool: RailLand               # its mesh_ground: the ground as it is drawn
var _heights: Dictionary = {}     # Vector2i -> metres from the planet's middle
var _blocks: Array[PackedVector2Array] = []
var _wide: Cable                  # the same obstacles, wider: the ways he can walk
var _pylons: Dictionary = {}      # id -> Node3D
var _drums: Dictionary = {}       # line -> Node3D
var _anchors: Dictionary = {}     # what E is for -> Node3D
var _fuses: Dictionary = {}       # amps -> Node3D
var _in_hand: Node3D
var _rows: Dictionary = {}        # row id -> Transform3D
var _lights: Dictionary = {}      # street -> [{"node", "make", "k", "want", "wait"}]
var _turn: float = 0.0
var _board_node: Node3D
var _chair: Node3D
var _view: Node3D
var _board_id: String = ""
var _pick: int = 0
var _side_down: bool = false
var _pin: Node3D
var _blades: Dictionary = {}      # switch -> how far it is in
var _full_t: float = 0.0
var _busy: bool = false
var _hung_at: float = -10.0
var _clock: float = 0.0
var _was: Vector2 = Vector2.INF   # where the hand was in the last tick
var _slack_t: float = 0.0         # how long he has stood at the cable's end
var _panel: CanvasLayer
var _pill: PanelContainer
var _panel_text: Label
var _panel_left: Label
var _lanes: Array = []            # [frame, half size]
var _lane_cells: Dictionary = {}  # cell -> [index into _lanes..]
var _clear_q: Array[int] = []
var _look_t: float = 0.0
var _bot: Walker
var _own_input: InputSource
var _bot_t: float = 0.0
var _bot_way := PackedVector2Array()
var _bot_to := Vector2.INF
var _bot_still: float = 0.0
var _bot_at := Vector2.ZERO
var _bot_side: float = 1.0
var _bot_side_t: float = 0.0
var _bot_near: float = INF        # his best so far to the next corner, how many are left, how long ago
var _bot_left: int = 0
var _bot_slow: float = 0.0


## The test player's legs: it walks where `wish` points, as the pacing bot does.
class Walker:
	extends InputSource
	var world_space: bool = true
	var enabled: bool = true
	var wish := Vector3.ZERO

	func get_world_move(_cam_yaw: float) -> Vector3:
		return wish


func setup(p_trail: Node) -> void:
	name = "NightShift"
	trail = p_trail
	seat = trail.get("seat")
	world = trail.get("world")
	cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	process_physics_priority = 10  # after Lumi's own tick


func _process(delta: float) -> void:
	if trail == null:
		return
	_clock += delta
	if ready_:
		_draw_cables(delta)
		if seat.taken() and seat.machine == hut:
			_at_the_board(delta)
		_run_lights(delta)
		_clear_some()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = POLL_S
	if not ready_:
		if int(trail.call("steps_until", FIRST)) <= int(cfg["ahead_steps"]):
			_lay_out()
		return
	_tend()


func _physics_process(delta: float) -> void:
	if ready_:
		_carry(delta)


# --- How far the story is ---------------------------------------------------------------------------

func _n(key: String) -> int:
	return int(GameState.stats.get(key, 0))


## By what is done, not by the card: a save that was past this chapter before it joined the route
## ("joined" in route.json) finds it dark, and may play it whenever he likes.
func part() -> String:
	for p: Array in PARTS:
		if _n(str(p[1])) < int(p[2]):
			return str(p[0])
	return ""


func past(id: String) -> bool:
	var now: String = part()
	for p: Array in PARTS:
		if str(p[0]) == now:
			return false
		if str(p[0]) == id:
			return true
	return true


## What the card counts. It may fall again: a cable is taken down, a switch is opened.
func _count(id: String, n: int) -> void:
	if part() != id:
		return
	for p: Array in PARTS:
		if str(p[0]) == id:
			GameState.stats[str(p[1])] = clampi(n, 0, int(p[2]))
	_keep()


func done(id: String) -> bool:
	return (state["done"] as Array).has(id)


func _tick_off(id: String) -> void:
	if not done(id):
		(state["done"] as Array).append(id)
	_keep()


func _keep() -> void:
	for id: String in lines:
		state["lines"][id] = (lines[id] as Cable).to_state()
	if board != null and _board_id != "":
		state["boards"][_board_id] = board.to_state()
	GameState.flags[STATE] = state


## The line he works on now ("" none).
func line_now() -> String:
	match part():
		"line1", "line2": return part()
		"line3": return "line3" if not (lines["line3"] as Cable).done() else "line4"
	return ""


func _cable() -> Cable:
	return lines.get(line_now())


func carrying() -> bool:
	return _cable() != null and _cable().held


# --- Places ---------------------------------------------------------------------------------------------

static func _v(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


func _dir(p: Vector2) -> Vector3:
	return (frame * Vector3(p.x, 0.0, p.y)).normalized()


func _flat(p: Vector3) -> Vector2:
	var up: Vector3 = frame.basis.y
	var q: Vector3 = frame.affine_inverse() * (p * (frame.origin.dot(up) / maxf(p.dot(up), 1.0)))
	return Vector2(q.x, q.z)


## Metres of the drawn ground from the planet's middle. Asked for along every cable, every frame: so it is
## worked out once a metre and evened out between.
func _height(p: Vector2) -> float:
	var c := Vector2i(floori(p.x), floori(p.y))
	var f: Vector2 = p - Vector2(c)
	return lerpf(lerpf(_grid_h(c), _grid_h(c + Vector2i(1, 0)), f.x), lerpf(_grid_h(c + Vector2i(0, 1)), _grid_h(c + Vector2i.ONE), f.x), f.y)


func _grid_h(c: Vector2i) -> float:
	var h: float = _heights.get(c, 0.0)
	if h == 0.0:
		h = _tool.mesh_ground(_dir(Vector2(c))).length()
		_heights[c] = h
	return h


func _ground(p: Vector2, up: float = 0.0) -> Vector3:
	return _dir(p) * (_height(p) + up)


## Upright on the ground, its -Z towards yaw (degrees, 0 north, 90 west). size: a building as wide and deep:
## it stands a hand under the highest ground at its corners, so no floor is in the air.
func _stand(p: Vector2, yaw: float, size: Vector2 = Vector2.ZERO) -> Transform3D:
	var d: Vector3 = _dir(p)
	var b: Basis = Basis(Quaternion(frame.basis.y, d)) * frame.basis * Basis(Vector3.UP, deg_to_rad(yaw))
	var h: float = _height(p)
	if size != Vector2.ZERO:
		for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			h = maxf(h, _height(p + (k * size * 0.5).rotated(-deg_to_rad(yaw))) - 0.2)
	return Transform3D(b.orthonormalized(), d * h)


## The plan's rectangle of a box (middle, size, yaw in its thing's frame) that belongs to a thing at `at`.
static func _corners(at: Vector2, yaw: float, mid: Vector2, size: Vector2, turned: float, grow: float) -> PackedVector2Array:
	var whole := Transform2D(-deg_to_rad(yaw), at) * Transform2D(-turned, mid)
	var out := PackedVector2Array()
	for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(whole * (k * (size * 0.5 + Vector2.ONE * grow)))
	return out


## Every wall the cable can meet, grown by `grow`: the big pieces, the hut, the hall.
static func blocks_of(c: Dictionary, grow: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for p: Dictionary in c["pieces"]:
		for b: Dictionary in AnvilOutskirts.colliders(str(p["piece"]), int(p["seed"]), float(p["rest"])):
			var mid: Vector3 = b["pos"]
			var size: Vector3 = b["size"]
			out.append(_corners(_v(p["at"]), float(p["yaw"]) + 180.0, Vector2(mid.x, mid.z), Vector2(size.x, size.z), float(b["yaw"]), grow))
	out.append(_corners(_v(c["hut"]["at"]), float(c["hut"]["yaw"]), Vector2.ZERO, Vector2(6.3, 5.3), 0.0, grow))
	out.append(_corners(_v(c["hall"]["at"]), float(c["hall"]["yaw"]), Vector2.ZERO, Vector2(float(c["hall"]["size"][0]), float(c["hall"]["size"][2])), 0.0, grow))
	return out


static func cable_of(c: Dictionary, id: String, blocks: Array[PackedVector2Array]) -> Cable:
	var d: Dictionary = c["lines"][id]
	var pylons: Dictionary = {}
	for k: String in d["pylons"]:
		pylons[k] = _v(d["pylons"][k])
	var out := Cable.new()
	out.setup({"start": _v(d["drum"]), "goal": str(d["goal"]), "metres": float(d["metres"]), "drag": float(c["drag_m"]), "pylons": pylons, "blocks": blocks})
	return out


# --- Setting it all up ------------------------------------------------------------------------------

func _lay_out() -> void:
	state = (GameState.flags.get(STATE, {}) as Dictionary).duplicate(true)
	state["done"] = state.get("done", [])
	state["fuse"] = int(state.get("fuse", 0))
	state["boxes"] = str(state.get("boxes", "")).rpad(3, "0")
	state["lines"] = state.get("lines", {})
	state["boards"] = state.get("boards", {})
	_lumi = world.get("patch") as Patch
	var ctx: Dictionary = trail.get("ctx")
	var terrain: SphereTerrain = ctx["terrain"]
	_tool = RailLand.new()
	_tool.set("_grid", ctx["grid"])
	_tool.set("_terrain", terrain)
	frame = _base_frame(terrain, (ctx["hubs"] as Array)[int(cfg["site"])])
	_blocks = blocks_of(cfg, GROW_M)
	_wide = Cable.new()
	_wide.setup({"start": Vector2.ZERO, "goal": "", "metres": INF, "drag": INF, "pylons": {}, "blocks": blocks_of(cfg, WALK_OFF_M)})
	for id: String in LINES:
		lines[id] = cable_of(cfg, id, _blocks)
		if not (lines[id] as Cable).from_state(state["lines"].get(id, {})):
			_by_the_stats(id)
		(lines[id] as Cable).held = false  # he stands beside it after a load
	_build_streets()
	_build_hut()
	_build_lines()
	_build_lights()
	_build_panel()
	_register()
	_bar_ground()
	ready_ = true
	_dress()
	_keep()


static func _base_frame(terrain: SphereTerrain, hub: Vector3) -> Transform3D:
	for s: Dictionary in terrain.sites:
		if (s["dir"] as Vector3).dot(hub.normalized()) > 0.9999999:
			return terrain.site_transform(s)
	return Transform3D(SphereGrid.frame(hub.normalized()), terrain.ground(hub))


## No cable in the save, or one of other pylons: a finished line hangs on its shortest way.
func _by_the_stats(id: String) -> void:
	var c: Cable = lines[id]
	if not past("line3" if id == "line4" else id):
		return
	for p: String in c.plan():
		c.take(c.pylons[p])
		c.hang(p)


func _add(node: Node3D, xf: Transform3D) -> Node3D:
	add_child(node)
	node.global_transform = xf
	return node


## A solid box or, with size.z 0, a post: middle and size in the node's own metres.
static func _solid(on: Node3D, mid: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = on.get_node_or_null("Solid") as StaticBody3D
	if body == null:
		body = StaticBody3D.new()
		body.name = "Solid"
		body.collision_layer = PhysLayers.WORLD if size.z > 0.0 else PhysLayers.PROP
		body.collision_mask = 0
		on.add_child(body)
	var cs := CollisionShape3D.new()
	if size.z > 0.0:
		var box := BoxShape3D.new()
		box.size = size
		cs.shape = box
	else:
		var post := CylinderShape3D.new()
		post.radius = size.x * 0.5
		post.height = size.y
		cs.shape = post
	cs.position = mid
	body.add_child(cs)


func _build_streets() -> void:
	for p: Dictionary in cfg["pieces"]:
		var root: Node3D = AnvilOutskirts.build(self, str(p["piece"]), int(p["seed"]), float(p["rest"]), {"lights": false})
		root.global_transform = _stand(_v(p["at"]), float(p["yaw"]) + 180.0, AnvilOutskirts.footprint(str(p["piece"])) * 0.8)
		(root.get_node("Mesh") as MeshInstance3D).visibility_range_end = 420.0
		_rows[str(p["id"])] = root.global_transform
	var h: Dictionary = cfg["hall"]
	var size := Vector3(float(h["size"][0]), float(h["size"][1]), float(h["size"][2]))
	var hall: Node3D = _add(_hall(size), _stand(_v(h["at"]), float(h["yaw"]), Vector2(size.x, size.z)))
	_solid(hall, Vector3(0.0, size.y * 0.5 - 0.5, 0.0), size)
	_rows["hall"] = hall.global_transform


## The dance hall: long, brick, a slate roof, double doors with the sign over them. Its front is -Z.
static func _hall(size: Vector3) -> Node3D:
	var c := AnvilOutskirts.Ctx.new()
	c.band = AnvilOutskirts.MENDED
	c.st = "repaired"
	c.derelict = false
	c.rng.seed = 4711
	c.b = KitMesh.Builder.new(4711, AnvilOutskirts.OUT_PALETTE, c.st)
	var w: float = size.x
	var d: float = size.z
	AnvilOutskirts._hut(c, Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), size, {"roof": "gable", "roof_key": "slate", "rise": 3.0,
		"door": 0.62, "door_key": "paint:accent", "win": [-5.4, -3.2, 3.2, 5.4], "win_y": 3.0, "win_size": Vector2(1.2, 2.5), "back": [-5.0, 0.0, 5.0]})
	c.bx("paint:accent", Vector3(1.0, 2.1, 0.08), Transform3D(Basis(Vector3.UP, PI), Vector3(0.55, 1.55, -d * 0.5 - 0.08)))
	c.bx("dark_steel", Vector3(1.2, 2.3, 0.1), Transform3D(Basis(Vector3.UP, PI), Vector3(0.6, 1.65, -d * 0.5 - 0.02)))
	c.bx("concrete", Vector3(4.2, 0.5, 1.6), Transform3D(Basis(), Vector3(0.0, 0.2, -d * 0.5 - 0.8)))
	for k: int in 6:  # brick piers between the windows
		c.bx("brick", Vector3(0.45, size.y - 0.3, 0.3), Transform3D(Basis(), Vector3([-7.2, -4.3, -2.0, 2.0, 4.3, 7.2][k] * w / 15.0, size.y * 0.5 - 0.1, -d * 0.5 - 0.1)))
	return _finished(c)


## The kit's parts as one mesh with their materials, as AnvilOutskirts.built() does it.
static func _finished(c: AnvilOutskirts.Ctx) -> Node3D:
	var mesh: ArrayMesh = c.b.commit()
	for s: int in mesh.get_surface_count():
		var k: String = mesh.surface_get_name(s)
		mesh.surface_set_material(s, AnvilOutskirts.mat(k, false) if (k in AnvilOutskirts.OWN_KEYS or k in AnvilOutskirts.HUB_KEYS) else KitMat.for_key(k, c.st, false, c.b.palette))
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.visibility_range_end = 700.0
	root.add_child(mi)
	return root


func _build_hut() -> void:
	hut = _add(Props.substation(), _stand(_v(cfg["hut"]["at"]), float(cfg["hut"]["yaw"]), Vector2(6.0, 5.0)))
	var knob: KitMesh.Builder = Props.Yard.builder(431)
	Props.Yard.box(knob, "paint:black", Vector3(0.07, 0.07, 0.5), KitMesh.xf(Vector3(-3.0, 2.56, -2.64)), 0.01)
	Props.pin_insulator(knob, KitMesh.xf(Vector3(-3.0, 2.59, -2.86)), 0.1, 0.24)
	hut.add_child(KitMesh.instance(knob, "repaired", false))
	_chair = Node3D.new()  # beside the board, so that he doesn't stand before the switches
	hut.add_child(_chair)
	_chair.transform = Transform3D(Basis(Vector3.UP, PI + 0.5), Vector3(1.75, 0.3, -2.75))
	_view = Node3D.new()
	hut.add_child(_view)
	_view.position = Vector3(0.0, float(cfg["camera"]["board"][2]), -Props.BOARD_Z)
	_solid(hut, Vector3(0.0, 1.6, 0.35), Vector3(6.2, 4.2, 4.5))
	for s: float in [-1.0, 1.0]:
		_solid(hut, Vector3(s * 2.5, 1.6, -2.2), Vector3(1.2, 4.2, 0.7))
	for f: Dictionary in cfg["fuses"]:
		var amps: int = int(f["amps"])
		var stand_: Node3D = _add(_crate(amps), _stand(_v(f["at"]), float(amps) * 7.0))
		_solid(stand_, Vector3(0.0, 0.2, 0.0), Vector3(0.7, 0.5, 0.5))
		var fuse: Node3D = _fuse_model()
		stand_.add_child(fuse)
		fuse.position = Vector3(0.0, 0.52, 0.0)
		fuse.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		fuse.scale = Vector3.ONE * 1.5
		_fuses[amps] = fuse
		_anchors["fuse%d" % amps] = stand_
	_in_hand = _fuse_model()
	_in_hand.visible = false
	_in_hand.scale = Vector3.ONE * 1.5
	_lumi.add_child(_in_hand)
	_in_hand.position = Vector3(0.0, 0.66, -0.46)
	_in_hand.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	for b: Array in [["notice", cfg["hut"]["yaw"]], ["poster", cfg["hall"]["yaw"]]]:
		_anchors[b[0]] = _add(_paper_board(str(b[0]) == "poster"), _stand(_v(cfg[b[0]]), float(b[1])))
		_solid(_anchors[b[0]], Vector3(0.0, 0.8, 0.05), Vector3(1.0, 1.6, 0.14))
	_pin = _pointer()
	_pin.visible = false
	add_child(_pin)


func _fuse_model() -> Node3D:
	var it: Node3D = hut.get_node("FuseBox0/Fuse").duplicate() as Node3D
	it.visible = true
	it.transform = Transform3D.IDENTITY
	return it


## A short crate of sleepers' wood: the fuse lies on it where he can see it.
static func _crate(seed_v: int) -> Node3D:
	var b: KitMesh.Builder = Props.Yard.builder(seed_v)
	for y: int in 3:
		for z: float in [-0.21, 0.21]:
			Props.Yard.plank(b, Vector3(0.66, 0.12, 0.03), KitMesh.xf(Vector3(0.0, 0.08 + 0.14 * y, z)))
		for s: float in [-1.0, 1.0]:
			Props.Yard.plank(b, Vector3(0.03, 0.12, 0.42), KitMesh.xf(Vector3(s * 0.32, 0.08 + 0.14 * y, 0.0)))
	for k: int in 3:
		Props.Yard.plank(b, Vector3(0.7, 0.03, 0.14), KitMesh.xf(Vector3(0.0, 0.445, (k - 1) * 0.155)))
	var root := Node3D.new()
	root.add_child(KitMesh.instance(b, "repaired", false))
	return root


## Two posts and a board with a sheet of paper on it, read from -Z.
static func _paper_board(big: bool) -> Node3D:
	var b: KitMesh.Builder = Props.Yard.builder(77)
	for s: float in [-1.0, 1.0]:
		Props.Yard.plank(b, Vector3(0.09, 2.0, 0.09), KitMesh.xf(Vector3(s * 0.46, 0.75, 0.05)), "sleeper")
	for k: int in 5:
		Props.Yard.plank(b, Vector3(1.02, 0.19, 0.03), KitMesh.xf(Vector3(0.0, 0.86 + 0.2 * k, 0.0)))
	b.box("paint:#d8ccb0", Vector3(0.72, 0.84, 0.008) if big else Vector3(0.5, 0.64, 0.008), KitMesh.xf(Vector3(0.0, 1.28, -0.022)), 0.0)
	b.box("paint:#7a2d22", Vector3(0.6, 0.12, 0.004) if big else Vector3(0.38, 0.07, 0.004), KitMesh.xf(Vector3(0.0, 1.55 if big else 1.5, -0.028)), 0.0)
	for k: int in 5:
		b.box("paint:#3a3330", Vector3((0.5 if big else 0.36) - 0.05 * (k % 3), 0.018, 0.004), KitMesh.xf(Vector3(0.0, 1.4 - 0.07 * k, -0.028)), 0.0)
	var root := Node3D.new()
	root.add_child(KitMesh.instance(b, "repaired", false))
	return root


func _build_lines() -> void:
	for id: String in LINES:
		var c: Cable = lines[id]
		var to: Vector2 = c.pylons[c.goal]
		var first: Vector2 = c.start
		var away: float = INF
		for p: String in c.pylons:
			if c.start.distance_to(c.pylons[p]) < away:
				away = c.start.distance_to(c.pylons[p])
				first = c.pylons[p]
		var drum: Node3D = _add(Props.drum(c.metres), _stand(c.start, _yaw_to(first - c.start)))
		_solid(drum, Vector3(0.0, 0.7, 0.0), Vector3(1.1, 1.5, 1.4))
		_drums[id] = drum
		for p: String in c.pylons:
			if _pylons.has(p):
				continue
			var kind: int = 2 if p == "c5" else (1 if p == c.goal else 0)
			var back: Vector2 = c.start - (c.pylons[p] as Vector2)
			var pole: Node3D = _add(Props.pylon(kind), _stand(c.pylons[p], _yaw_to(back)))
			for s: float in [-0.8, 0.8] if kind == 2 else [0.0]:
				_solid(pole, Vector3(s, 3.0, 0.0), Vector3(0.4 if kind != 1 else 0.8, 6.4, 0.0))
			_pylons[p] = pole
		ropes[id] = Rope.new(self, c, drum)
		add_child(ropes[id])
		# From the hut to its drums, and from the dance hall to its own: a cable that hangs there already.
		var from: Vector3 = (hut.get_node("Line") as Node3D).global_position
		if id != "line2":  # round the corner, so that no cable hangs before the board
			from = hut.global_transform * Vector3(-3.0, 2.86, -2.86)
		if id == "line4":
			from = (_rows["hall"] as Transform3D) * Vector3(-5.0, 5.2, -float(cfg["hall"]["size"][2]) * 0.5 - 0.15)
		add_child(_feed(from, drum.global_transform * Vector3(0.0, 0.62, 0.0)))
		if to == Vector2.INF:
			push_warning("night: no goal")


static func _yaw_to(d: Vector2) -> float:
	return rad_to_deg(atan2(-d.x, -d.y))


static func _feed(a: Vector3, b: Vector3) -> MeshInstance3D:
	var pts := PackedVector3Array()
	var up: Vector3 = a.normalized()
	for i: int in 19:
		var t: float = i / 18.0
		pts.append(a.lerp(b, t) - up * (a - b).dot(up) * 0.75 * (t - t * t) - up * 0.9 * (t - t * t) - a)
	var mi := MeshInstance3D.new()
	mi.mesh = Props.cable_mesh(pts)
	mi.position = a
	return mi


# --- The lights ---------------------------------------------------------------------------------------------

func _build_lights() -> void:
	for street: String in cfg["lights"]:
		var all: Array = []
		for l: Dictionary in cfg["lights"][street]:
			var make: String = l["make"]
			match make:
				"windows":
					for x: float in [-1.35, 1.35]:
						for house: int in 3:
							var w: Node3D = _add(Props.window_glow(1.02, 1.36), (_rows[str(l["row"])] as Transform3D)
								* Transform3D(Basis(Vector3.UP, PI), Vector3(-1.6 + (house - 1) * 5.4 + x, 4.4, 2.2 + 3.75 + 0.075)))
							all.append(_light(w, "window"))
				"sign":
					var front: float = float(cfg["hall"]["size"][2]) * 0.5
					for x: float in [-5.4, -3.2, 3.2, 5.4]:
						all.append(_light(_add(Props.window_glow(1.22, 2.5), (_rows["hall"] as Transform3D) * Transform3D(Basis(), Vector3(x, 3.0, -front - 0.075))), "window"))
					all.append(_light(_add(Props.dance_hall_sign(), (_rows["hall"] as Transform3D) * Transform3D(Basis(), Vector3(0.0, 4.75, -front - 0.24))), "sign"))
				_:
					var xf: Transform3D = _stand(_v(l["at"]), float(l["yaw"]))
					if make == "string":
						xf.origin += xf.basis.y * float(l["up"])
					var n: Node3D = Props.street_lamp() if make == "lamp" else (Props.pump() if make == "pump" else Props.lamp_string(float(l["len"]), int(l["n"])))
					all.append(_light(_add(n, xf), make))
					if make == "lamp":
						_solid(n, Vector3(0.0, 2.0, 0.0), Vector3(0.32, 4.2, 0.0))
					elif make == "pump":
						_solid(n, Vector3(0.0, 0.7, 0.1), Vector3(1.3, 1.6, 2.2))
		_lights[street] = all


static func _light(n: Node3D, make: String) -> Dictionary:
	Props.light_up(n, 0.0)
	return {"node": n, "make": make, "k": 0.0, "want": 0.0, "wait": 0.0}


## Which lamps of a street get current. only: the kinds, [] all. gap: seconds between one and the next.
func _give(street: String, on: bool, only: Array = [], gap: float = 0.0) -> void:
	var i: int = 0
	for l: Dictionary in _lights[street]:
		if not only.is_empty() and not only.has(l["make"]):
			continue
		if float(l["want"]) != (1.0 if on else 0.0):
			l["want"] = 1.0 if on else 0.0
			l["wait"] = gap * i
		i += 1


func _run_lights(delta: float) -> void:
	_turn = fposmod(_turn + delta * 7.0, TAU)
	for street: String in _lights:
		for l: Dictionary in _lights[street]:
			var want: float = l["want"]
			if float(l["wait"]) > 0.0:
				l["wait"] = float(l["wait"]) - delta
				continue
			if float(l["k"]) != want:
				if float(l["k"]) == 0.0 and _busy:
					Audio.play("tick", 0.8 + 0.4 * randf(), -13.0)
				l["k"] = move_toward(float(l["k"]), want, delta * 1.6)
				Props.light_up(l["node"], smoothstep(0.0, 1.0, float(l["k"])))
				if l["make"] == "pump" and float(l["k"]) == 0.0:
					Props.run_pump(l["node"], 0.0, false)
			if l["make"] == "pump" and want > 0.0:
				Props.run_pump(l["node"], _turn, float(l["k"]) > 0.9)


## After the chapter the streets have light whenever it is dark there.
func _night() -> bool:
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	if sky == null:
		return false
	var t: float = SkyDirector.local_time_at(sky.spin, sky.sky_frame.transposed() * _dir(Vector2(-140.0, 100.0)))
	return t > LIT_FROM or t < LIT_TILL


func _street_light() -> void:
	if _busy or not done("lit"):
		return
	var on: bool = _night()
	for street: String in _lights:
		_give(street, on, ["lamp", "string", "window", "sign"], 0.15)
		_give(street, true, ["pump"])
	Props.set_lamp(hut.get_node("Lamp"), 1.0 if on else 0.0)


# --- What E is for on foot --------------------------------------------------------------------------

func _register() -> void:
	_use = world.get("interactables") as Interactables
	for f: Dictionary in cfg["fuses"]:
		var amps: int = int(f["amps"])
		_spot("fuse%d" % amps, Words.e(Words.take_fuse(amps)), func() -> bool:
			return part() == "fuses" and int(state["fuse"]) == 0 and not done("took%d" % amps), _take_fuse.bind(amps))
	for i: int in 3:
		_anchors["box%d" % i] = hut.get_node("FuseBox%d" % i)
		var amps: int = int(cfg["boxes"][i])
		_spot("box%d" % i, func() -> String: return Words.e(Words.put_fuse(amps) if int(state["fuse"]) == amps else Words.look_box(amps)),
			func() -> bool: return part() == "fuses" and int(state["fuse"]) != 0 and str(state["boxes"])[i] == "0", _use_box.bind(i), 2.5)
	for id: String in LINES:
		_anchors["end:" + id] = _add(Node3D.new(), (_drums[id] as Node3D).global_transform)
		_spot("end:" + id, _end_words, func() -> bool: return line_now() == id and not carrying(), _take_end)
		_anchors["drum:" + id] = _add(Node3D.new(), (_drums[id] as Node3D).global_transform)
		_spot("drum:" + id, Words.e(Words.prompt("wind")), func() -> bool:
			return line_now() == id and (carrying() or _end_at(id).distance_to(_cable().start) > 4.0) and not _cable().hung.is_empty(), _wind_back)
	for p: String in _pylons:
		_anchors["pylon:" + p] = _pylons[p]
		_spot("pylon:" + p, _pylon_words.bind(p), _pylon_wanted.bind(p), _use_pylon.bind(p))
	_anchors["sit"] = hut.get_node("Seat")
	_spot("sit", Words.e(Words.prompt("sit")), func() -> bool: return part() in ["street", "share"], _sit, 2.6)
	_anchors["main"] = _add(Node3D.new(), Transform3D(hut.global_basis, (hut.get_node("MainLever") as Node3D).global_position - hut.global_basis.z * 0.5))
	_spot("main", Words.e(Words.prompt("main")), func() -> bool: return part() == "on", _throw_main)
	_spot("notice", Words.e(Words.prompt("notice")), func() -> bool: return part() != "", _read.bind("notice"), 2.2)
	_spot("poster", Words.e(Words.prompt("poster")), func() -> bool: return true, _read.bind("poster"), 2.2)


func _spot(id: String, words: Variant, when: Callable, on_use: Callable, reach: float = -1.0) -> void:
	var e: Dictionary = _use.register(_anchors[id], reach if reach > 0.0 else float(cfg["use_m"]), words, on_use,
		func() -> bool: return ready_ and not _busy and not seat.taken() and bool(when.call()))
	_use.mark_build(e, true)
	if id in ["notice", "poster"] or id.begins_with("drum:"):
		e["low"] = true  # never before the work


func _read(id: String) -> void:
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	if viewer == null:
		return
	(world.get("orbit") as Object).call("set_input", false)
	viewer.show_doc(Words.letters()[id])


func _take_fuse(amps: int) -> void:
	state["fuse"] = amps
	_tick_off("took%d" % amps)
	Audio.play("clink", 1.1, -5.0)
	_say("found")
	_dress()


func _use_box(i: int) -> void:
	var want: int = int(cfg["boxes"][i])
	var have: int = int(state["fuse"])
	var box: Node3D = hut.get_node("FuseBox%d" % i)
	if have != want:
		Audio.play("tick", 0.7, -6.0)
		EventBus.toast.emit(Words.wrong_fuse(have, want), "info")
		return
	var bits: String = state["boxes"]
	bits[i] = "1"
	state["boxes"] = bits
	state["fuse"] = 0
	Audio.play("clunk", 1.2, -4.0)
	Audio.play("zap", 0.7, -12.0)
	Vfx.burst("sparkle", box.global_position - box.global_basis.z * 0.3, WARM, 0.5)
	_dress()
	_count("fuses", bits.count("1"))
	if part() != "fuses":
		Audio.play("ding", 0.8, -5.0)
		EventBus.toast.emit(Words.toast("fuses"), "reward")
		_say("fuses")
		_dress()


## Everything that shows what has been done already.
func _dress() -> void:
	for i: int in 3:
		var put: bool = str(state["boxes"])[i] == "1" or past("fuses")
		Props.set_fuse(hut.get_node("FuseBox%d" % i), 0.0 if put else 1.0, put)
	for amps: int in _fuses:
		(_fuses[amps] as Node3D).visible = not done("took%d" % amps) and not past("fuses")
	_in_hand.visible = int(state["fuse"]) != 0 and part() == "fuses"
	Props.set_main(hut, 1.0 if done("lit") else 0.0)
	Props.set_lamp(hut.get_node("Lamp"), 1.0 if past("fuses") and part() != "" else 0.0)
	_set_board()


# --- The cable ----------------------------------------------------------------------------------------------

func _end_at(id: String) -> Vector2:
	return (lines[id] as Cable).end


func _end_words() -> String:
	var c: Cable = _cable()
	return Words.e(Words.prompt("take" if c == null or c.end.distance_to(c.start) < 0.5 else "again"))


## Where the numbers have the end: the middle of him. His hand turns with him, and at a tight cable that would
## rock him to and fro.
func _hand() -> Vector2:
	return _flat(_lumi.global_position)


func _take_end() -> void:
	var c: Cable = _cable()
	if c == null:
		return
	_get_off_the_sled()
	c.take(_hand())
	_was = _hand()
	Audio.play("squeak", 0.6, -10.0)
	Audio.play("clink", 0.7, -9.0)
	_keep()


## He pulls it on foot.
func _get_off_the_sled() -> void:
	var sled: HoverSled = _lumi.get_node_or_null("HoverSled") as HoverSled
	if sled != null and sled.mounted:
		sled.dismount()


func _wind_back() -> void:
	var c: Cable = _cable()
	c.reset()
	Audio.play("servo", 0.6, -8.0)
	Audio.play("clunk", 0.9, -8.0)
	(ropes[line_now()] as Rope).anew()
	_count_hung()


func _pylon_words(p: String) -> String:
	var c: Cable = _cable()
	if c == null or not c.hung.is_empty() and c.hung[c.hung.size() - 1] == p:
		return Words.e(Words.prompt("down"))
	if p == c.goal:
		return Words.e(Words.prompt("join" if p == "c5" else "goal"))
	return Words.e(Words.prompt("hang"))


func _pylon_wanted(p: String) -> bool:
	var c: Cable = _cable()
	if c == null or not c.pylons.has(p) or c.done():
		return false
	if not c.hung.is_empty() and c.hung[c.hung.size() - 1] == p:
		return _clock - _hung_at > REST_S
	return c.held and not c.hung.has(p)


func _use_pylon(p: String) -> void:
	var id: String = line_now()
	var c: Cable = lines[id]
	if not c.hung.is_empty() and c.hung[c.hung.size() - 1] == p:
		c.take_down()
		_was = _hand()
		c.move(_was)
		(ropes[id] as Rope).anew()
		Audio.play("clink", 0.8, -7.0)
		_count_hung()
		return
	if not c.hang(p):
		Audio.play("tick", 0.7, -6.0)
		EventBus.toast.emit(Words.hint("stretch" if c.empty() else "heavy"), "info")
		return
	_hung_at = _clock
	Audio.play("clank", 1.2, -7.0)
	Audio.play("clunk", 1.1, -8.0)
	(ropes[id] as Rope).anew()
	if not c.done():
		c.move(_hand())
		_was = _hand()
		_count_hung()
		return
	_connected(id)


func _connected(id: String) -> void:
	Audio.play("ding", 0.8, -5.0)
	Vfx.burst("sparkle", (_pylons[(lines[id] as Cable).goal].get_node("Hook") as Node3D).global_position, WARM, 0.8)
	_count_hung()
	EventBus.toast.emit(Words.toast(id), "info" if id == "line3" else "reward")
	_say({"line1": "line1", "line2": "line2", "line3": "box", "line4": "joined"}[id])
	_dress()


## Pylons on the card: those that hang now. A finished line counts as all of them, however few it took.
func _count_hung() -> void:
	match part():
		"line1", "line2":
			var c: Cable = lines[part()]
			var most: int = 3 if part() == "line1" else 5
			_count(part(), most if c.done() else mini(c.hung.size(), most - 1))
		"line3":
			var a: Cable = lines["line3"]
			var b: Cable = lines["line4"]
			_count("line3", 5 if b.done() else (3 + mini(b.hung.size(), 1) if a.done() else mini(a.hung.size(), 2)))
	_keep()


## Every tick with the end in his hand.
func _carry(delta: float) -> void:
	var c: Cable = _cable()
	if c == null or not c.held:
		_slack_t = 0.0
		return
	var now: Vector2 = _hand()
	if _hopping() or now.distance_to(_was) > JUMP_M:
		_put_down()  # the rocket or the map took him along: the cable stays
		return
	_get_off_the_sled()
	c.move(now)
	_was = now
	_slack_t = _slack_t + delta if c.room() < 1.2 else 0.0
	if _slack_t > 0.4 and c.empty() and c.plan().is_empty():
		_say("too_long")
	_hold_back(c)


## The cable's end: the nearer, the slower he may go outwards. Sideways and back he is free. Stretched, it
## draws him in by a few centimetres.
func _hold_back(c: Cable) -> void:
	var m: SphereMotor = _lumi.sphere_motor
	if m == null:
		return
	var from: Vector3 = _ground(c.bend())
	var up: Vector3 = _lumi.global_position.normalized()
	var out: Vector3 = (_lumi.global_position - from).slide(up)
	if out.length() < 0.4:
		return
	out = out.normalized()
	m.hv = held_back(m.hv, out, c.room(), float(cfg["brake"]))


static func held_back(v: Vector3, out: Vector3, room: float, brake: float) -> Vector3:
	var most: float = sqrt(2.0 * brake * room) if room > 0.0 else maxf(room * 5.0, -1.2)
	var goes: float = v.dot(out)
	return v - out * (goes - most) if goes > most else v


func _put_down() -> void:
	var c: Cable = _cable()
	if c == null or not c.held:
		return
	c.lay()
	Audio.play("thud", 1.4, -10.0)
	_keep()


func _draw_cables(delta: float) -> void:
	for id: String in LINES:
		var c: Cable = lines[id]
		var rope: Rope = ropes[id]
		rope.draw(delta, _lumi.global_transform * HAND if c.held else Vector3.ZERO)
	var id_now: String = line_now()
	if id_now != "" and not carrying():
		var c: Cable = lines[id_now]
		(_anchors["end:" + id_now] as Node3D).global_position = _ground(c.end)
	_tell()


# --- What is drawn of a cable --------------------------------------------------------------------------------

class Rope:
	extends Node3D
	## One night_cable.gd on the ground and in the air. The spans that hang are made once. The piece in his
	## hand is made anew each frame it moves: `_lie` are its points, one every STEP metres from where it
	## hangs. New ones are laid where his hand is; then each drifts to its place on the tight line, slowly
	## far behind him, fast near his hand and when the cable is tight.
	const STEP: float = 0.8
	const LIFT: float = 0.045
	const HOLD_M: float = 1.7     # it rises to his hand over this much

	var cable: Cable
	var _by: Node3D               # night_shift.gd
	var _drum: Node3D
	var _hung := MeshInstance3D.new()
	var _tail := MeshInstance3D.new()
	var _lie := PackedVector2Array()
	var _still: bool = false
	var _left: float = -1.0
	var _origin: Vector3
	var _last := Vector3.ZERO

	func _init(by: Node3D, c: Cable, drum: Node3D) -> void:
		_by = by
		cable = c
		_drum = drum
		_origin = drum.global_position
		add_child(_hung)
		add_child(_tail)
		for m: MeshInstance3D in [_hung, _tail]:
			m.position = _origin
		anew()

	## After a hang, a take down or a load: the hanging spans once more, the rest straight.
	func anew() -> void:
		var pts := PackedVector3Array()
		for i: int in cable.hung.size():
			var span: PackedVector3Array = _span(i)
			pts.append_array(span if i == 0 else span.slice(1))
		_hung.mesh = Props.cable_mesh(pts)
		_lie.clear()
		var way: PackedVector2Array = _way()
		for i: int in int(_long(way) / STEP):
			_lie.append(_on(way, (i + 1) * STEP))
		_still = false

	func _hook(id: String) -> Vector3:
		return (_by.get("_pylons")[id].get_node("Hook") as Node3D).global_position

	func _from(i: int) -> Vector3:
		return _hook(cable.hung[i - 1]) if i > 0 else (_drum.get_node("End") as Node3D).global_position

	func _span(i: int) -> PackedVector3Array:
		var a: Vector3 = _from(i)
		var b: Vector3 = _hook(cable.hung[i])
		var corners: PackedVector2Array = cable.spans[i]
		var out := PackedVector3Array()
		if corners.is_empty():
			var m: float = a.distance_to(b)
			var n: int = maxi(int(m / 1.2), 6)
			var sag: float = 0.3 + m * m * 0.0011
			for k: int in n + 1:
				var t: float = float(k) / n
				var p: Vector3 = a.lerp(b, t)
				p -= p.normalized() * sag * 4.0 * (t - t * t)
				out.append(_over(p) - _origin)
			return out
		var way := PackedVector2Array([_by.call("_flat", a)])
		way.append_array(corners)
		way.append(_by.call("_flat", b))
		var whole: float = _long(way)
		var first: float = minf(way[0].distance_to(way[1]) * 0.96, 16.0)
		var last: float = minf(way[way.size() - 1].distance_to(way[way.size() - 2]) * 0.96, 16.0)
		var n2: int = maxi(int(whole / 0.8), 8)
		for k: int in n2 + 1:
			var s: float = whole * k / n2
			var q: Vector2 = _on(way, s)
			var g: float = _by.call("_height", q)
			var h: float = LIFT + (a.length() - g) * _fall(s / first) + (b.length() - g) * _fall((whole - s) / last)
			out.append((_by.call("_dir", q) as Vector3) * (g + maxf(h, LIFT)) - _origin)
		return out

	## 1 at the hook, 0 where it reaches the ground.
	static func _fall(t: float) -> float:
		return pow(maxf(1.0 - t, 0.0), 2.0)

	func _over(p: Vector3) -> Vector3:
		var g: float = _by.call("_height", _by.call("_flat", p))
		return p.normalized() * maxf(p.length(), g + LIFT)

	## The tight line of the piece in his hand.
	func _way() -> PackedVector2Array:
		var w := PackedVector2Array([cable._anchor()])
		w.append_array(cable.tail)
		w.append(cable.end)
		return w

	static func _long(w: PackedVector2Array) -> float:
		var m: float = 0.0
		for i: int in w.size() - 1:
			m += w[i].distance_to(w[i + 1])
		return m

	static func _on(w: PackedVector2Array, s: float) -> Vector2:
		for i: int in w.size() - 1:
			var m: float = w[i].distance_to(w[i + 1])
			if s <= m and m > 0.0:
				return w[i].lerp(w[i + 1], s / m)
			s -= m
		return w[w.size() - 1]

	## hand: where he holds the end, ZERO: it lies.
	func draw(delta: float, hand: Vector3) -> void:
		var left: float = cable.left() / cable.metres
		if absf(left - _left) > 0.0005:
			_left = left
			Props.set_drum(_drum, left)
			_still = false
			if not cable.hung.is_empty() and absf(_drum.get_node("End").position.y - _last.y) > 0.02:
				_last = _drum.get_node("End").position
		_tail.visible = not cable.done()
		if cable.done() or (_still and hand == Vector3.ZERO):
			return
		var way: PackedVector2Array = _way()
		if hand != Vector3.ZERO:
			way[way.size() - 1] = _by.call("_flat", hand)  # this frame's, not the last tick's
		var whole: float = _long(way)
		var n: int = int(whole / STEP)
		while _lie.size() > n:
			_lie.remove_at(_lie.size() - 1)
		while _lie.size() < n:
			_lie.append(_on(way, (_lie.size() + 1) * STEP))
		var tight: float = smoothstep(3.5, 0.3, cable.room())
		var moved: float = 0.0
		for i: int in n:
			var s: float = (i + 1) * STEP
			var to: Vector2 = _on(way, s)
			var rate: float = 0.55 + 11.0 * smoothstep(5.0, 0.0, whole - s) + 7.0 * tight
			var p: Vector2 = _lie[i].lerp(to, 1.0 - exp(-rate * delta))
			if not cable.tail.is_empty():
				p = cable._outside(p)
			moved = maxf(moved, p.distance_squared_to(_lie[i]))
			_lie[i] = p
		_still = hand == Vector3.ZERO and moved < 0.000001
		_tail.mesh = Props.cable_mesh(_points(way, whole, hand, tight))

	func _points(way: PackedVector2Array, whole: float, hand: Vector3, tight: float) -> PackedVector3Array:
		var a: Vector3 = _hook(cable.hung[cable.hung.size() - 1]) if not cable.hung.is_empty() else (_drum.get_node("End") as Node3D).global_position
		var out := PackedVector3Array([a - _origin])
		var end: Vector3 = hand
		if hand == Vector3.ZERO:
			end = _by.call("_ground", cable.end, LIFT)
		if whole < 0.05:
			return out
		var fall: float = minf(whole * 0.7, 9.0)
		var lift: float = tight if cable.tail.is_empty() and hand != Vector3.ZERO else 0.0
		for i: int in _lie.size():
			var s: float = (i + 1) * STEP
			if whole - s < 0.25:
				break
			var q: Vector2 = _lie[i]
			var g: float = _by.call("_height", q)
			var h: float = LIFT + (a.length() - g) * _fall(s / fall)
			if hand != Vector3.ZERO:
				h += (hand.length() - g) * _fall((whole - s) / HOLD_M)
			if lift > 0.0:
				var t: float = s / whole
				h = lerpf(h, lerpf(a.length(), end.length(), t) - g - whole * 0.05 * (t - t * t) * 4.0, lift)
			out.append((_by.call("_dir", q) as Vector3) * (g + maxf(h, LIFT)) - _origin)
		out.append(end - _origin)
		return out


# --- The line over the hotbar while he carries ------------------------------------------------------------------

func _build_panel() -> void:
	_panel = CanvasLayer.new()
	_panel.layer = 5
	_panel.visible = false
	add_child(_panel)
	var pill := PanelContainer.new()
	pill.theme = UITheme.get_theme()
	pill.add_theme_stylebox_override("panel", UITheme.box(Color(0.03, 0.04, 0.055, 0.66), Color(1, 1, 1, 0.07), 1, 12, 9))
	pill.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pill.offset_bottom = -Seat.STRIP_UP_PX
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(pill)
	_pill = pill
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 5)
	pill.add_child(rows)
	_panel_text = UITheme.label("", 16, Color(0.96, 0.94, 0.88))
	_panel_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_panel_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	rows.add_child(row)
	_panel_left = UITheme.label("", 15, Color(1.0, 0.84, 0.56))
	row.add_child(_panel_left)
	var gap := Control.new()
	gap.custom_minimum_size.x = 14.0
	row.add_child(gap)
	row.add_child(PromptGlyph.new("drop", 15))
	row.add_child(UITheme.label(Words.key("lay"), 15, Color(0.93, 0.93, 0.9)))


func _tell() -> void:
	var on: bool = carrying() and _free_hands()
	_panel.visible = on
	if not on:
		return
	var c: Cable = _cable()
	_pill.offset_bottom = -Seat.STRIP_UP_PX - (PROMPT_PX if _lumi.prompt != "" else 0.0)  # room for what E does
	_pill.offset_top = _pill.offset_bottom
	_panel_left.text = Words.metres_left(c.left())
	_panel_text.text = Words.hint(_carry_hint(c))
	if Input.is_action_just_pressed("drop") and _lumi.carried.is_empty() and not _busy:
		_put_down()


func _free_hands() -> bool:
	if get_tree().paused or _busy or world.get("hud") == null or not (world.get("hud") as CanvasLayer).visible:
		return false
	return not (world.has_method("any_screen_open") and bool(world.call("any_screen_open")))


func _carry_hint(c: Cable) -> String:
	if c.room() < 1.6:
		if c.empty():
			return "empty" if c.plan().is_empty() else "stretch"
		return "heavy"
	for p: String in c.pylons:
		if not c.hung.has(p) and c.end.distance_to(c.pylons[p]) < float(cfg["use_m"]) - 0.3:
			return "near"
	if line_now() == "line1" and c.hung.is_empty():
		return "walk"
	return {"line1": "goal1", "line2": "goal2", "line3": "goal3", "line4": "goal4"}[line_now()]


# --- The board ------------------------------------------------------------------------------------------------

## The board as this part needs it. A finished or later one stands as it was left.
func _set_board() -> void:
	var id: String = "share" if past("street") else "street"
	if id == _board_id:
		return
	_board_id = id
	var d: Dictionary = cfg["boards"][id]
	board = Board.new()
	board.setup(d["loads"], float(d["limit"]))
	for i: int in board.loads.size():
		if (d.get("on", []) as Array).has(str(board.loads[i]["id"])):
			board.on[i] = 1
	board.from_state(state["boards"].get(id, {}))
	if past(id):
		board.on.fill(1)
	board.needle = 0.0
	if is_instance_valid(_board_node):
		_board_node.queue_free()
	var signs: Array[String] = []
	for l: Dictionary in board.loads:
		signs.append(str(l["sign"]))
	_board_node = Props.board(signs.size(), signs)
	hut.get_node("BoardAt").add_child(_board_node)
	_blades.clear()
	_pick = 0
	_show_board(1.0)


func _sit() -> void:
	if seat.taken() or _hopping():
		return
	var v: Array = cfg["camera"]["board"]
	_side_down = true
	_full_t = 0.0
	seat.sit(hut, {"at": _chair, "look": _view, "distance": float(v[0]), "pitch": float(v[1]), "fwd": hut.global_basis.z})
	Audio.play("clunk", 1.1, -9.0)
	_say("board" if part() == "street" else "share")
	_keep()


func _stand_up() -> void:
	var at: Vector2 = _flat(hut.global_transform * Vector3(0.0, 0.0, -4.2))
	seat.stand(_ground(at), hut.global_basis.z)
	_off_the_board()


func _off_the_board() -> void:
	_pin.visible = false
	for street: String in _lights:
		_give(street, false)
	_keep()


## One tick at the switches.
func _at_the_board(delta: float) -> void:
	if part() != _board_id:
		return  # done, he is getting up
	if _hopping():
		_stand_up()
		return
	if board.step(delta):
		Audio.play("clunk", 0.6, 0.0)
		Audio.play("clank", 0.6, -5.0)
		EventBus.toast.emit(Words.toast("clunk"), "info")
		_keep()
	var x: float = seat.axis().x
	var last: int = board.loads.size() - (0 if not board.breaker else 1)
	if absf(x) < 0.5:
		_side_down = false
	elif not _side_down:
		_side_down = true
		_pick = clampi(_pick + signi(roundi(x)), 0, last)
		Audio.play("tick", 0.9, -9.0)
	_pick = mini(_pick, last)
	if seat.pressed("interact") and _full_t <= 0.0:
		_press_switch()
	_show_board(delta)
	_feed_street()
	_board_words()
	_count_lit()
	if board.all_run():
		_full_t += delta
		if _full_t > 1.8:
			_board_done()
	else:
		_full_t = 0.0
		if seat.pressed("drop"):
			_stand_up()


func _press_switch() -> void:
	if _pick >= board.loads.size():
		board.reset()
		Audio.play("clunk", 0.8, -3.0)
	else:
		board.flip(_pick)
		Audio.play("clank" if board.on[_pick] == 1 else "clunk", 1.3, -7.0)
		if board.on[_pick] == 1 and board.breaker:
			Audio.play("servo" if board.is_motor(_pick) else "tick", 0.5, -9.0)
	_keep()


func _count_lit() -> void:
	var n: int = mini(board.running(), board.loads.size() - 1)  # the last one counts when he gets up
	for p: Array in PARTS:
		if str(p[0]) == _board_id and _n(str(p[1])) != n:
			_count(_board_id, n)


func _board_done() -> void:
	var was: String = _board_id
	_count(was, board.loads.size())
	_stand_up()
	Audio.play("fanfare", 1.0, -10.0)
	EventBus.toast.emit(Words.toast(was), "reward")
	_say("street" if was == "street" else "shared")
	_dress()


func _show_board(delta: float) -> void:
	for i: int in board.loads.size():
		var k: float = move_toward(float(_blades.get(i, float(board.on[i]))), float(board.on[i]), delta * 5.0)
		_blades[i] = k
		Props.set_switch(_board_node, i, k)
		Props.set_lamp(_board_node.get_node("Lamp%d" % i), 1.0 if board.on[i] == 1 and board.breaker and seat.taken() else 0.0)
	var b: float = move_toward(float(_blades.get(-1, 1.0)), 1.0 if board.breaker else 0.0, delta * 7.0)
	_blades[-1] = b
	Props.set_breaker(_board_node, b)
	Props.set_needle(_board_node, board.needle / board.limit * DIAL_LIMIT, DIAL_LIMIT)
	_pin.visible = seat.taken() and _full_t <= 0.0
	if _pin.visible:
		var to: Node3D = _board_node.get_node("Breaker" if _pick >= board.loads.size() else "Sign%d" % _pick)
		var up: float = 0.3 if _pick >= board.loads.size() else 0.39
		_pin.global_transform = Transform3D(_board_node.global_basis, to.global_position + _board_node.global_basis * Vector3(0.0, up + 0.015 * sin(_clock * 3.0), -0.12))


## The streets answer the switches at once, so he can hear and see who has current.
func _feed_street() -> void:
	for i: int in board.loads.size():
		var on: bool = board.on[i] == 1 and board.breaker
		match str(board.loads[i]["id"]):
			"lamps": _give("street", on, ["lamp", "string"], 0.2)
			"pump": _give("street", on, ["pump"])
			"canteen": _give("street", on, ["window"], 0.1)
			"street": _give("street", on, [], 0.1)
			"houses": _give("houses", on, ["lamp"], 0.2)
			"bakery": _give("houses", on, ["window"], 0.1)
			"wash", "well":
				var pumps: Array = (_lights["houses"] as Array).filter(func(l: Dictionary) -> bool: return l["make"] == "pump")
				(pumps[0 if str(board.loads[i]["id"]) == "wash" else 1] as Dictionary)["want"] = 1.0 if on else 0.0


func _board_words() -> void:
	if _full_t > 0.0:
		seat.set_keys([])
		seat.say("~ " + Words.hint("all"))
		return
	var on_breaker: bool = _pick >= board.loads.size()
	var what: String
	if on_breaker:
		what = Words.prompt("breaker")
	else:
		what = Words.prompt("open" if board.on[_pick] == 1 else "close")
	seat.set_keys([["move_left", ""], ["move_right", Words.key("choose")], ["interact", what], ["drop", Words.key("leave")]])
	var line: String = Words.load_of(board.draw(), board.limit)
	if not board.breaker:
		line = Words.hint("ready" if board._sum(board._mask(), "start") <= board.limit else "tripped")
	elif not board.settled():
		line += "  " + Words.hint("starting")
	elif not on_breaker:
		var l: Dictionary = board.loads[_pick]
		line = "%s  %s" % [Words.consumer_line(str(l["id"]), int(l["run"]), int(l["start"]), board.is_motor(_pick), board.known.has(str(l["id"]))), line]
	seat.say("~ " + line)


## A small painted wedge that points down at a switch.
static func _pointer() -> Node3D:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.055
	cone.bottom_radius = 0.0
	cone.height = 0.11
	cone.radial_segments = 4
	cone.rings = 0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.86, 0.82, 0.7)
	m.roughness = 0.85
	m.emission_enabled = true
	m.emission = m.albedo_color
	m.emission_energy_multiplier = 0.25
	var mi := MeshInstance3D.new()
	mi.mesh = cone
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# --- WREN ----------------------------------------------------------------------------------------------------

## A line of his, once in a game.
func _say(id: String) -> void:
	if done("say:" + id):
		return
	(state["done"] as Array).append("say:" + id)
	var wren: Wren = world.get("wren") as Wren
	var text: String = Words.wren(id)
	if wren != null and wren.awake() and text != "":
		wren.speak(text, wren.stage())


# --- The main switch and the last scene ------------------------------------------------------------------------

func _throw_main() -> void:
	if _busy:
		return
	_busy = true
	await _evening()
	_busy = false


## Dusk. The lever goes up and the lamps come on along the cable, the canteen street, the houses, the dance hall
## with its sign last. Then the one window far out blinks twice. The step is done when it ends or is skipped.
func _evening() -> void:
	var film := Cine.new()
	film.world = world
	add_child(film)
	film.begin()
	film.cam.far = 7000.0
	film.fade_to(1.0, 0.5)
	await film.hold(0.6)
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	var frozen: bool = sky.frozen if sky != null else false
	if sky != null:
		sky.time_of_day = float(cfg["film"]["dusk"])
		sky.spin = sky.phase_for(sky.time_of_day, _dir(Vector2(-140.0, 100.0)))
		sky.frozen = true
	for street: String in _lights:
		_give(street, false)
		for l: Dictionary in _lights[street]:
			l["k"] = 0.0
			l["wait"] = 0.0
			Props.light_up(l["node"], 0.0)
	_lumi.place_on_sphere(_ground(_flat(hut.global_transform * Vector3(2.4, 0.0, -4.0))), hut.global_basis.z)
	var far: Node3D = _far_window()
	await _shots(film, far)
	Props.set_main(hut, 1.0)
	for street: String in _lights:
		_give(street, true)
	GameState.stats["anvil_night_on"] = 1
	_tick_off("lit")
	if sky != null:
		sky.frozen = frozen
	EventBus.toast.emit(Words.toast("end"), "reward")
	Audio.play("fanfare", 1.0, -8.0)
	await film.end()
	if is_instance_valid(far):
		far.queue_free()


func _shots(film: Cine, far: Node3D) -> void:
	var words: PackedStringArray = Words.closing()
	var h: Transform3D = hut.global_transform
	# He at the lever, the dark streets behind him.
	_shot(film, h * Vector3(-0.6, 2.2, -9.0), h * Vector3(0.5, 1.9, -7.4), h * Vector3(1.5, 1.5, -2.4), h * Vector3(1.9, 1.6, -2.4), 50.0, 5.0)
	await film.hold(0.3)
	film.fade_to(0.0, 0.9)
	if await film.hold(0.6):
		return
	film.wren(words[0])
	if await film.hold(1.4):
		return
	Audio.play("groan", 1.2, -10.0)
	_lumi.model.look_toward((hut.get_node("MainLever") as Node3D).global_position)
	create_tween().tween_method(func(k: float) -> void: Props.set_main(hut, k), 0.0, 1.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if await film.hold(0.9):
		return
	Audio.play("clunk", 0.55, 1.0)
	Props.set_lamp(hut.get_node("Lamp"), 1.0)
	if await film.hold(1.1):
		return
	# Out along the first cable, down into the canteen street.
	_shot(film, _ground(Vector2(-88.0, 118.0), 9.5), _ground(Vector2(-92.0, 138.0), 5.4), _ground(Vector2(-92.0, 164.0), 2.6), _ground(Vector2(-92.0, 172.0), 2.6), 52.0, 5.8)
	_give("street", true, [], 0.17)
	film.wren(words[1])
	if await film.hold(5.6):
		return
	_shot(film, _ground(Vector2(-176.0, 17.0), 9.5), _ground(Vector2(-186.0, 22.0), 6.6), _ground(Vector2(-216.0, 30.0), 3.0), _ground(Vector2(-217.0, 33.0), 3.0), 58.0, 5.6)
	_give("houses", true, [], 0.17)
	film.wren(words[2])
	if await film.hold(5.4):
		return
	# The hall: windows and lamps first, the sign when everything else is lit.
	var front: Transform3D = _rows["hall"]
	_shot(film, front * Vector3(5.0, 3.6, -25.0), front * Vector3(1.5, 3.0, -17.0), front * Vector3(0.0, 3.6, -5.0), front * Vector3(0.0, 3.9, -5.0), 50.0, 6.2)
	_give("hall", true, ["lamp", "string", "window"], 0.28)
	film.wren(words[3])
	if await film.hold(2.7):
		return
	_give("hall", true, ["sign"])
	Audio.play("chime", 0.8, -7.0)
	if await film.hold(3.3):
		return
	# From the roof of the hut to the far side of the land.
	var pane: MeshInstance3D = far.get_node("Pane")
	_shot(film, h.origin + h.basis.y * 7.5, h.origin + h.basis.y * 7.8, pane.global_position, pane.global_position, 11.0, 6.0)
	film.wren(words[4])
	if await film.hold(2.4):
		return
	for i: int in 2:
		for k: float in [0.0, 1.0]:  # goes out and comes back, softly
			create_tween().tween_method(_far_glow.bind(pane), 1.0 - k, k, 0.16)
			if await film.hold(0.4 if k == 0.0 else 0.65):
				return
	await film.hold(1.7)


## One slow move of the camera, from a to b, looking from p to q.
func _shot(film: Cine, a: Vector3, b: Vector3, p: Vector3, q: Vector3, fov: float, s: float) -> void:
	if film.cam == null:
		return
	var cam: Camera3D = film.cam
	cam.fov = fov
	if cam.has_meta("move") and (cam.get_meta("move") as Tween).is_valid():
		(cam.get_meta("move") as Tween).kill()
	cam.look_at_from_position(a, p, a.normalized())
	var tw: Tween = cam.create_tween()
	tw.tween_method(func(k: float) -> void:
		cam.look_at_from_position(a.lerp(b, k), p.lerp(q, k), a.normalized()), 0.0, 1.0, s).set_trans(Tween.TRANS_SINE)
	cam.set_meta("move", tw)


static func _far_glow(k: float, pane: MeshInstance3D) -> void:
	(pane.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.8, 0.46, k)


## A dark block of offices out towards the north, with one window that has light. Only the film sees it.
func _far_window() -> Node3D:
	var c := AnvilOutskirts.Ctx.new()
	c.band = AnvilOutskirts.MENDED
	c.st = "repaired"
	c.derelict = false
	c.rng.seed = 99
	c.b = KitMesh.Builder.new(99, AnvilOutskirts.OUT_PALETTE, c.st)
	AnvilOutskirts._hut(c, Transform3D.IDENTITY, Vector3(15.0, 21.0, 9.0), {"roof": "flat", "win": [-6.0, -3.6, -1.2, 1.2, 3.6, 6.0], "win_y": 17.4, "win_size": Vector2(1.2, 1.7)})
	for y: float in [13.8, 10.2]:
		for x: float in [-6.0, -3.6, -1.2, 1.2, 3.6, 6.0]:
			AnvilOutskirts._window(c, Transform3D(Basis(), Vector3(x, y, 4.5)), Vector2(1.2, 1.7), false)
	c.bx("brick", Vector3(2.0, 9.0, 2.0), Transform3D(Basis(), Vector3(-5.2, 24.0, -2.0)))
	var at: Vector2 = _v(cfg["film"]["far"])
	var root: Node3D = _add(_finished(c), _stand(at, _yaw_to(_v(cfg["hut"]["at"]) - at) + 180.0 + 14.0))
	var pane := MeshInstance3D.new()  # seen over 340 m of haze: a plain pane that shines through it
	pane.name = "Pane"
	var glass := QuadMesh.new()
	glass.size = Vector2(1.24, 1.72)
	pane.mesh = glass
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.disable_fog = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.material_override = m
	root.add_child(pane)
	pane.position = Vector3(3.6, 17.4, 4.66)
	_far_glow(1.0, pane)
	return root


# --- The ground stays free ------------------------------------------------------------------------------------------

## Asked by hooks.gd before anything is put round the bases, long before this chapter is laid out. ctx["free"]:
## where the land between the bases (AnvilOutskirtsField) puts nothing. The junk keep-out gets the hut, the
## drums, the fuses, the pylons and the way to each from the hut, so the ball run (ball_run.gd, 74 to 90 m
## out) and the outposts look for other ground.
static func hold_ground(ctx: Dictionary) -> void:
	var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var hubs: Array = ctx.get("hubs", [])
	var terrain: SphereTerrain = ctx.get("terrain")
	if terrain == null or hubs.size() <= int(c["site"]):
		return
	var f: Transform3D = _base_frame(terrain, hubs[int(c["site"])])
	var free: Array = ctx.get("free", [])
	for r: Dictionary in c["free"]:
		free.append([_level(terrain, f, _v(r["at"]), float(r["yaw"])), _v(r["size"]) * 0.5])
	ctx["free"] = free
	var keep: YardKeepOut = ctx.get("keep_out")
	if keep != null:
		keep.add_world("night:first", _things_of(c, terrain, f), true)


## The drums, the fuses, the pylons and the notice, in the base's flat metres.
static func _spots_of(c: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = [_v(c["notice"])]
	for it: Dictionary in c["fuses"]:
		out.append(_v(it["at"]))
	for id: String in c["lines"]:
		out.append(_v(c["lines"][id]["drum"]))
		for p: String in c["lines"][id]["pylons"]:
			out.append(_v(c["lines"][id]["pylons"][p]))
	return out


## The same places on the globe, and the hut with the ground before its board. The ball run keeps off them,
## also one that a save from before this chapter had put there (ball_run.gd setup()).
static func places(ctx: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	var c: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var hubs: Array = ctx.get("hubs", [])
	var terrain: SphereTerrain = ctx.get("terrain")
	if terrain == null or hubs.size() <= int(c["site"]):
		return out
	var f: Transform3D = _base_frame(terrain, hubs[int(c["site"])])
	var h: Transform3D = _level(terrain, f, _v(c["hut"]["at"]), float(c["hut"]["yaw"]))
	for x: float in [-3.2, 0.0, 3.2]:
		for z: float in [-4.6, -1.0, 2.7]:
			out.append(h * Vector3(x, 0.0, z))
	for at: Vector2 in _spots_of(c):
		out.append(_level(terrain, f, at, 0.0).origin)
	return out


## [frame, rectangle] of what stands near the base.
static func _things_of(c: Dictionary, terrain: SphereTerrain, f: Transform3D) -> Array:
	var hut_at: Vector2 = _v(c["hut"]["at"])
	var out: Array = [[_level(terrain, f, hut_at, float(c["hut"]["yaw"])), Rect2(-3.2, -2.7, 6.4, 5.4)]]
	var ways: Array = [[hut_at * 0.62, hut_at]]
	for it: Dictionary in c["fuses"]:
		ways.append([hut_at, _v(it["at"])])
	for id: String in c["lines"]:
		var line: Dictionary = c["lines"][id]
		if id != "line4":  # that one stands at the dance hall
			ways.append([hut_at, _v(line["drum"])])
	for at: Vector2 in _spots_of(c):
		out.append([_level(terrain, f, at, 0.0), Rect2(-1.2, -1.2, 2.4, 2.4)])
	for w: Array in ways:
		var d: Vector2 = w[1] - w[0]
		out.append([_level(terrain, f, (w[0] + w[1]) * 0.5, _yaw_to(d)), Rect2(-1.5, -d.length() * 0.5, 3.0, d.length())])
	return out


## Upright on the ground at p of the base's frame f, its -Z towards yaw.
static func _level(terrain: SphereTerrain, f: Transform3D, p: Vector2, yaw: float) -> Transform3D:
	var d: Vector3 = (f * Vector3(p.x, 0.0, p.y)).normalized()
	return Transform3D((Basis(Quaternion(f.basis.y, d)) * f.basis * Basis(Vector3.UP, deg_to_rad(yaw))).orthonormalized(), terrain.ground(d))


## Every way the cable can take, the streets, and the way here from the base.
func _bar_ground() -> void:
	var hut_at: Vector2 = _v(cfg["hut"]["at"])
	_lane(hut_at * 0.62, hut_at)
	for id: String in LINES:
		var c: Cable = lines[id]
		_lane(hut_at if id != "line4" else c.start, c.start)
		var at: Dictionary = c.pylons.duplicate()
		at[""] = c.start
		var names: Array = at.keys()
		for i: int in names.size():
			for j: int in i:
				if c.way_m(at[names[i]], at[names[j]]) <= c.drag:
					var w: PackedVector2Array = c.way_round(at[names[i]], at[names[j]])
					for k: int in w.size() - 1:
						_lane(w[k], w[k + 1])
	var door: Vector2 = _flat(hut.global_transform * Vector3(0.0, 0.0, -4.5))
	var ways: Array = [_v(cfg["lines"]["line4"]["drum"])]  # from the board to where he goes next, and back
	for id: String in ["line1", "line2", "line3"]:
		ways.append((lines[id] as Cable).pylons[(lines[id] as Cable).goal])
	for f: Dictionary in cfg["fuses"]:
		ways.append(_v(f["at"]))
	for to: Vector2 in ways:
		var w: PackedVector2Array = _wide.way_round(door, _wide._outside(to))
		for k: int in w.size() - 1:
			_lane(w[k], w[k + 1])
	for b: Array in [[Vector2(-92.0, 141.0), Vector2(-92.0, 186.0), 9.0], [Vector2(-196.0, 20.0), Vector2(-220.0, 20.0), 6.0], [Vector2(-212.0, 18.0), Vector2(-212.0, 58.0), 7.0],
			[Vector2(-206.0, 41.0), Vector2(-212.0, 41.0), 5.0], [_v(cfg["hall"]["at"]), Vector2(-182.0, 163.0), 9.5]]:
		_lane(b[0], b[1], b[2])
	for p: Dictionary in cfg["pieces"]:
		var size: Vector2 = AnvilOutskirts.footprint(str(p["piece"]))
		_lanes.append([_stand(_v(p["at"]), float(p["yaw"]) + 180.0), size * 0.5 + Vector2.ONE * 3.5])  # room to walk round it
	_lanes.append([hut.global_transform, Vector2(5.5, 5.0)])
	_lanes.append([_stand(_v(cfg["hall"]["at"]), float(cfg["hall"]["yaw"])), Vector2(8.5, 6.0)])
	var grid: SphereGrid = (trail.get("ctx") as Dictionary)["grid"]
	var keep: YardKeepOut = (trail.get("ctx") as Dictionary).get("keep_out")
	var used: Variant = trail.get("land").get("_used") if trail.get("land") != null else null
	for i: int in _lanes.size():
		var xf: Transform3D = _lanes[i][0]
		var half: Vector2 = _lanes[i][1]
		if keep != null:
			var r: Vector2 = half - Vector2.ONE * YardKeepOut.FOOT_GROW_M
			keep.add_world("night:%d" % i, [[xf, Rect2(-r, r * 2.0)]], true)
		for ix: int in range(-ceili(half.x / 3.0), ceili(half.x / 3.0) + 1):
			for iz: int in range(-ceili(half.y / 3.0), ceili(half.y / 3.0) + 1):
				var q := Vector3(clampf(ix * 3.0, -half.x, half.x), 0.0, clampf(iz * 3.0, -half.y, half.y))
				var cell: int = grid.cell_at((xf * q).normalized())
				var list: Array = _lane_cells.get(cell, [])
				if not list.has(i):
					list.append(i)
					_lane_cells[cell] = list
				if used is Dictionary:
					(used as Dictionary)[cell] = true  # no junk heap is ever laid there
	_clear_q.assign(_lane_cells.keys())
	for n: Node in world.get_children():
		if n is CellVerdure:
			(n as CellVerdure).keep_ground(self, _ground(Vector2(-150.0, 95.0)), 170.0)


func _lane(a: Vector2, b: Vector2, half: float = LANE_M) -> void:
	var xf: Transform3D = _stand((a + b) * 0.5, _yaw_to(b - a) if a != b else 0.0)
	_lanes.append([xf, Vector2(half, a.distance_to(b) * 0.5 + minf(half, 3.0))])


## Wild plants ask this (CellVerdure._own_ground): this node stands in the planet's middle, so p is a world place.
func grows_at(p: Vector3) -> bool:
	return not _on_lane(p, -0.6)


func _on_lane(p: Vector3, more: float = 0.0) -> bool:
	var grid: SphereGrid = (trail.get("ctx") as Dictionary)["grid"]
	for i: int in _lane_cells.get(grid.cell_at(p.normalized()), []):
		var q: Vector3 = (_lanes[i][0] as Transform3D).affine_inverse() * p
		var half: Vector2 = _lanes[i][1]
		if absf(q.x) < half.x + more and absf(q.z) < half.y + more:
			return true
	return false


func _clear_some() -> void:
	var t0: int = Time.get_ticks_usec()
	while not _clear_q.is_empty() and Time.get_ticks_usec() - t0 < CLEAR_US:
		_clear(_clear_q.pop_back())


func clearing() -> bool:
	return not _clear_q.is_empty()


## The junk of a hex that lies on a lane goes to free ground of its own hex, or away where there is none; heaps
## and wrecks on a lane go. As rail_land.gd: nothing is paid and the hex doesn't count as cleaned by him.
func _clear(cell: int) -> void:
	var field: SphereField = world.get("field") as SphereField
	if field == null:
		return
	var view: SphereJunkView = world.get("view") as SphereJunkView
	var globe: Object = (world.get("orbit") as Object).get("globe")
	_clear_heaps(cell, field, view)
	var r: Array = field.relocate_blocked(cell)
	if (r[0] as PackedInt32Array).is_empty() and (r[1] as PackedInt32Array).is_empty():
		return
	if view != null:
		for pid: int in r[0]:
			view.move_piece(pid, field.piece_pos[pid])
		for pid: int in r[1]:
			view.hide_piece(pid)
	if globe != null:
		globe.call("write_cell", cell)
		if not (r[1] as PackedInt32Array).is_empty() and field.check_clean(cell):
			globe.call("write_cell", cell)
			if view != null:
				view.refresh_hex(cell, true)
			return
	if view != null:
		view.refresh_hex(cell)


func _clear_heaps(cell: int, field: SphereField, view: SphereJunkView) -> void:
	var gone: Array = []  # [place, reach]
	var wreck: Variant = field._cell_landmark.get(cell)
	if wreck != null:
		var lm: Dictionary = field.landmarks[int(wreck)]
		if _on_lane(lm["pos"], float(lm.get("clear", 2.2)) * 0.7):
			gone.append(lm["pos"])
	for pile: Vector4 in field.hex_piles[cell]:
		var at: Vector3 = field.pile_transform(cell, pile).origin
		if _on_lane(at, pile.z * 1.1):
			gone.append(at)
	for p: Vector3 in gone:
		for c: int in field.clear_piles_near(p, 1.5):
			if view != null:
				view.piles_changed(c)


# --- Near and far ----------------------------------------------------------------------------------------------------

func _hopping() -> bool:
	var sites: OrbitSites = OrbitSites.of(world)
	return bool(world.get("launching")) or (sites != null and sites.hop != null and sites.hop.flying)


func _tend() -> void:
	if carrying():
		_keep()
	if _pin.visible and not seat.taken():  # the rocket took him from the board
		_off_the_board()
	_street_light()
	_look_t -= POLL_S
	if _look_t <= 0.0 and _clear_q.is_empty():
		_look_t = 2.0
		var field: SphereField = world.get("field") as SphereField
		var lumi: Vector3 = _lumi.global_position
		if field != null and lumi.distance_to(_ground(Vector2(-150.0, 95.0))) < 330.0:
			for cell: int in _lane_cells:  # what was laid only now, and wrecks, which ask nobody
				if field._cell_landmark.has(cell) and field.materialized[cell] != 0:
					_clear_heaps(cell, field, world.get("view") as SphereJunkView)


func _exit_tree() -> void:
	_give_back()
	if is_instance_valid(_tool):
		_tool.free()
	if is_instance_valid(_in_hand):
		_in_hand.queue_free()


# --- What the card asks (foundry_trail.gd) ------------------------------------------------------------------------------

func trail_site(_def: Dictionary) -> int:
	if not ready_ or seat.taken() or carrying():
		return -1
	return int(trail.call("flight", int(cfg["site"]), hut.global_position))


func trail_target(_def: Dictionary) -> Variant:
	if not ready_:
		return trail.call("hub_pos", int(cfg["site"]))
	match part():
		"fuses":
			var have: int = int(state["fuse"])
			if have != 0:
				var i: int = (cfg["boxes"] as Array).map(func(a: Variant) -> int: return int(a)).find(have)
				var box: Node3D = hut.get_node("FuseBox%d" % i)
				return _ground(_flat(box.global_position - box.global_basis.z * 1.3))
			var best: Variant = null
			for f: Dictionary in cfg["fuses"]:
				var at: Vector3 = _ground(_v(f["at"]))
				if not done("took%d" % int(f["amps"])) and (best == null or at.distance_to(_lumi.global_position) < (best as Vector3).distance_to(_lumi.global_position)):
					best = at
			return best if best != null else hut.global_position
		"line1", "line2", "line3":
			return _line_target()
		"street", "share":
			return _ground(_flat((hut.get_node("Seat") as Node3D).global_position - hut.global_basis.z * 0.9))
		"on":
			return _ground(_flat((_anchors["main"] as Node3D).global_position - hut.global_basis.z * 0.9))
	return hut.global_position


## The goal while he carries; the last pylon once the drum is too short from here and he stands at the
## cable's end; else the end that lies there. The test player asks for the very next pylon.
func _line_target() -> Vector3:
	var c: Cable = _cable()
	if not c.held:
		return _ground(c.end)
	var way: Array[String] = c.plan()
	if way.is_empty():
		if seat.bot or c.room() < 1.6:
			return _ground(c._anchor())
		return _ground(c.pylons[c.goal])
	return _ground(c.pylons[way[0] if seat.bot else c.goal])


func trail_press(_def: Dictionary) -> bool:
	return ready_


# --- The test player ------------------------------------------------------------------------------------------------------

## It walks as he does, from what is asked for to what is asked for, and works the board with the keys.
func trail_play(def: Dictionary, delta: float) -> bool:
	if not ready_:
		return false
	if _busy:
		_give_back()
		return true
	if seat.taken():
		_give_back()
		_play_board(delta)
		return true
	var to: Variant = trail_target(def)
	if not to is Vector3 or _lumi.global_position.distance_to(to) > 400.0:
		_give_back()
		return false
	return _walk_to(_flat(to), delta)


## True while he is still on the way.
func _walk_to(to: Vector2, delta: float) -> bool:
	var here: Vector2 = _flat(_lumi.global_position)
	if here.distance_to(to) < (1.7 if carrying() else 1.6):
		_give_back()
		return false
	if _bot == null:
		_bot = Walker.new()
		_own_input = _lumi.input
		_lumi.input = _bot
		_bot_still = 0.0
		_bot_near = INF
	if _bot_to.distance_to(to) > 0.5 or _bot_way.is_empty():
		_bot_to = to
		_bot_way = _wide.way_round(_wide._outside(here), _wide._outside(to))
		_bot_way[_bot_way.size() - 1] = to
		_bot_way.remove_at(0)
	while _bot_way.size() > 1 and here.distance_to(_bot_way[0]) < 0.7:
		_bot_way.remove_at(0)
	var aim: Vector2 = _bot_way[0]
	_bot.wish = (_ground(aim) - _ground(here)).normalized()
	_bot_still = _bot_still + delta if here.distance_to(_bot_at) < 0.6 * delta else maxf(_bot_still - delta * 0.1, 0.0)
	_bot_at = here
	_bot_side_t -= delta
	if _bot_still > 0.4 and _bot_side_t < -0.2:  # a drum or a piece of junk in front of him: he goes round it
		_bot_side = -_bot_side
		_bot_side_t = 0.6 + _bot_slow * 0.25
	if _bot_side_t > 0.0:
		_bot.wish = _bot.wish.rotated(_lumi.global_position.normalized(), _bot_side * 1.5)
	if here.distance_to(aim) < _bot_near - 1.0 or _bot_way.size() != _bot_left:
		_bot_near = here.distance_to(aim)
		_bot_left = _bot_way.size()
		_bot_slow = 0.0
	_bot_slow += delta
	if _bot_slow > 9.0:  # something of the base's own is in the way: he is set down there
		var by := PhysicsShapeQueryParameters3D.new()
		by.shape = SphereShape3D.new()
		(by.shape as SphereShape3D).radius = 1.2
		by.transform.origin = _lumi.global_position * (1.0 + 0.9 / _lumi.global_position.length())
		var near: Array[String] = []
		for h: Dictionary in _lumi.get_world_3d().direct_space_state.intersect_shape(by):
			var it: Node3D = h["collider"]
			if it == _lumi or str(it.get_path()).contains("Streamer"):
				continue
			near.append("%s %s%s" % [str(it.get_path()).right(44), _flat(it.global_position).round(), " on a lane" if _on_lane(it.global_position) else ""])
		print("[night] the test player is stuck at %s on the way to %s by %s: %s" % [here.round(), to.round(), aim.round(), near.slice(0, 6)])
		_give_back()
		if carrying():
			return true
		return false
	return true


func _give_back() -> void:
	if _bot == null:
		return
	_bot = null
	if is_instance_valid(_lumi):
		_lumi.input = _own_input
	_bot_way.clear()


func _play_board(delta: float) -> void:
	seat.bot = true
	seat.bot_axis = Vector2.ZERO
	_bot_t -= delta
	if _bot_t > 0.0 or not board.settled() or board.all_run():
		return
	var way: Array[int] = board.plan()
	if way.is_empty():
		return
	_bot_t = 0.35
	var want: int = way[0] if way[0] >= 0 else board.loads.size()
	if want == _pick:
		seat.bot_press("interact")
		_bot_t = 0.9
	elif not _side_down:
		seat.bot_axis = Vector2(signf(want - _pick), 0.0)
		_bot_t = 0.1

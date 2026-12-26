extends "res://planet/planets/tidewell/fun_part.gd"
## Odd catches. Every six to ten minutes a water robot near Lumi hauls something odd out of the sea,
## stands still, holds it up and looks round for him. E takes it, and it goes on a shelf at Saltpan
## Landing. If he doesn't come, the thing floats ashore and waits there. Out of the way of the mail boat,
## a race or a storm it goes ashore at once.
##
## The crew knows nothing of it: only the robot's body stands still, for a few seconds at a time and
## never long enough to count as stuck; between two stops it works on with the thing on its head.
## Every catch has its place on the shore from the start, so leaving or quitting loses nothing.
## Saved: {"shelf": [id..], "waits": [{"id", "site", "at": [x, y, z]}], "in": seconds to the next,
## "won", "told": the full shelf's prize stands there / they have talked about it}.
## Also here: Lumi and Juno's talks about the sea (_sea_talk).
## Texts and numbers: fun_catch.json. Looks: fun_catch_props.gd.

const IN_THE_GAME: bool = true
const Props := preload("res://planet/planets/tidewell/fun_catch_props.gd")
const Sea := preload("res://planet/planets/tidewell/fun_drift_sea.gd")
const Dredger := preload("res://robots/kinds/dredger.gd")
const STAT: String = "tw_catches"  # how many stand on the shelf: a goal in route.json counts them
const PATH: String = "res://planet/planets/tidewell/fun_catch.json"
const KINDS: Array[String] = ["dredger", "skimmer"]
## The shelf at the home base, its back to the sea: clear of the build spots, the Museum's ground, the
## generator, the ramp to the Pan Light and the way to the pad. Site metres.
const SHELF_AT := Vector3(-8.0, 0, 13.6)
const SHELF_YAW: float = PI
const HAND: float = 0.8          # how big a catch is while a robot has it: shelf size times this
const HAUL_S: float = 3.4
const TO_HEAD_S: float = 0.9
const STOP_S: float = 14.0       # one stop, while the crew isn't waiting for it to drive on
const STALL_OK_S: float = 5.0    # SphereCrew gives up a drive after 8 s without headway
const GAP_S: float = 5.0         # and works at least so long before the next stop
const LONELY_S: float = 22.0     # with nobody near it stops this often to look round
const NEAR_M: float = 11.0
const TAKE_M: float = 4.2
const FLOAT_M_S: float = 1.7
const FLOAT_MOST_S: float = 24.0
const SHORE_CELLS: int = 260     # so many cells round a robot are searched for a shore
const TRIES_AFTER_S: float = 12.0
const CLEAR_M: float = 6.0       # from anything else with E, a catch on the shore
const HINT_S: float = 40.0
const ISLAND_M: float = 190.0    # and so near the pad that Lumi is on this island when he gets there
## The crane with a catch in it: [luff deg, slew deg, cable m, open 0..1], in the water and up.
const POSE_LOW: Array = [40.0, 8.0, 0.86, 0.0]
const POSE_HIGH: Array = [74.0, 0.0, 0.1, 0.0]

enum { NONE, HAUL, HEAD, CARRY, STOP, OVERBOARD, FLOAT }

var cfg: Dictionary = {}
var shelf: Node3D
var rests: Dictionary = {}       # id -> Node3D waiting on this island's shore
var phase: int = NONE
var item: Node3D                 # the catch a robot has, or that floats ashore
var bot: SphereBot
var _order: Array[String] = []
var _things: Dictionary = {}     # id -> its entry in fun_catch.json
var _unit: Dictionary = {}
var _id: String = ""
var _t: float = 0.0              # in this phase
var _held: float = 0.0           # since it was hauled up
var _from := Transform3D.IDENTITY
var _up_m: float = 1.0           # the robot's own height
var _to := Vector3.ZERO          # its place on the shore
var _told: bool = true           # they have pointed it out to him
var _hint_in: float = HINT_S     # until he is told of one that lies on the shore here; INF: he knows
var _sea: Sea
var _looking: bool = false       # a search for a robot and a shore is running
var _retry: float = 0.0
var _here: int = -99
var _reader: Node3D
var _read_at: String = ""        # what E at the shelf reads
var _read_last: String = ""
var _slots: Dictionary = {}      # id -> its model on the shelf
var _cards: Dictionary = {}      # id -> Label3D
var _talk_for: float = -1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	for e: Dictionary in cfg["things"]:
		_order.append(str(e["id"]))
		_things[e["id"]] = e
	_rng.randomize()
	set_process(false)


func _exit_tree() -> void:
	phase = NONE
	_let_go()


# --- What is saved ------------------------------------------------------------------------------

func on_shelf() -> Array:
	return _list("shelf")


func waits() -> Array:
	return _list("waits")


func _list(key: String) -> Array:
	if not mine().get(key) is Array:
		mine()[key] = []
	return mine()[key]


func full() -> bool:
	return on_shelf().size() >= _order.size()


func _wait_here(at: int) -> Dictionary:
	for w: Dictionary in waits():
		if int(w["site"]) == at:
			return w
	return {}


## Not on the shelf and not waiting on a shore.
func _left_over() -> Array[String]:
	var out: Array[String] = []
	for id_: String in _order:
		if not id_ in on_shelf() and not waits().any(func(w: Dictionary) -> bool: return w["id"] == id_):
			out.append(id_)
	return out


# --- Coming and going ---------------------------------------------------------------------------

func came(at: int) -> void:
	_here = at
	_hint_in = HINT_S
	_sea = Sea.new(fun.field)
	_retry = 0.0
	for w: Dictionary in waits():
		if int(w["site"]) == at:
			_lay(str(w["id"]), _v3(w["at"]))
	if at == 0:
		_raise_shelf()


func left(_at: int) -> void:
	_here = -99
	phase = NONE
	_let_go()
	_drop_item()
	set_process(false)
	for n: Node3D in rests.values():
		_free_usable(n)
	rests.clear()
	_take_shelf_down()
	Props.forget_meshes()


func _free_usable(n: Node3D) -> void:
	if is_instance_valid(n):
		fun.forget(n)
		n.queue_free()


static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func poll(dt: float) -> void:
	_sea_talk()
	if _here < 0:
		return
	if _here == 0:
		_tend_shelf()
	if phase != NONE and Sea.storm(fun):
		_put_ashore()
	if phase in [STOP, CARRY] and not _told and fun.may_speak():
		_point_out()
	if not rests.is_empty():
		_hint_in -= dt
		if _hint_in <= 0.0 and fun.may_speak():
			_hint_in = INF
			fun.note(tr(str(cfg["line"])) % _compass((rests.values()[0] as Node3D).global_position))
	if phase != NONE or _looking or not _wait_here(_here).is_empty() or _left_over().is_empty() or not fun.may_begin():
		return
	var left_s: float = float(mine().get("in", cfg["first_s"])) - dt
	mine()["in"] = maxf(left_s, 0.0)
	_retry -= dt
	if left_s <= 0.0 and _retry <= 0.0 and not fun.aboard() and fun.may_speak() and not Sea.storm(fun):
		_retry = TRIES_AFTER_S
		_look_for_one()


## Only while the thing comes up and is put on the head: from then on it just waits for him.
func on_now() -> bool:
	return phase in [HAUL, HEAD]


# --- A robot and a shore ------------------------------------------------------------------------

## The nearest water robot with a body, in or at the water. {} for none.
func _fisher() -> Dictionary:
	var crew: SphereCrew = SphereCrew.active
	if crew == null or not is_instance_valid(crew):
		return {}
	var best: Dictionary = {}
	var best_m: float = float(cfg["to_m"])
	for u: Dictionary in crew.near_units():
		if not str(u["type"]) in KINDS or not is_instance_valid(u["bot"]) or not str(u["mode"]) in ["idle", "work", "go"]:
			continue
		var b: SphereBot = u["bot"]
		var away: float = fun.near_m(b.global_position)
		if away < float(cfg["from_m"]) or away > best_m or b.visual == null or _plays(b):
			continue
		var c: int = fun.field.grid.cell_at_exact(b.dir)
		if fun.field.is_water(c) or fun.by_water(c):
			best = u
			best_m = away
	return best


## It is in the middle of one of its habits (BotCharacter): not now.
static func _plays(b: SphereBot) -> bool:
	var own: BotCharacter = b.get_node_or_null("Character") as BotCharacter
	return own != null and own.playing() != ""


func _look_for_one() -> void:
	var u: Dictionary = _fisher()
	if u.is_empty():
		return
	_looking = true
	var here: int = _here
	var shore: Vector3 = await _shore_by((u["bot"] as SphereBot).dir)
	_looking = false
	if shore == Vector3.ZERO or here != _here or not is_instance_valid(u["bot"]) or _plays(u["bot"]) or fun.aboard() or not fun.may_speak():
		return
	begin(u, shore)


## The nearest free shore to a direction that Lumi can walk to; ZERO when there is none close by.
func _shore_by(dir: Vector3) -> Vector3:
	var grid: SphereGrid = fun.field.grid
	var cells: SphereCells = fun.purpose.sm.cells
	var reach: TargetReach = TargetReach.for_world(fun.world, true)
	var shut: Array = Sea.kept_free(fun)
	var line: Array[int] = [grid.cell_at_exact(dir)]
	var seen: Dictionary = {line[0]: true}
	var at: int = 0
	var tests: int = 0
	while at < line.size() and at < SHORE_CELLS and tests < 8:
		var c: int = line[at]
		at += 1
		if not fun.field.is_water(c) and cells.state[c] != 5 and not cells.has_flag(c, SphereCells.F_HUB) and fun.field.hex_hub[c] == 0 and fun.by_water(c):
			var p: Vector3 = fun.in_hex(c, true)
			if _is_free(p, shut):
				tests += 1
				await get_tree().process_frame  # each reach test floods the ground round it
				if not is_instance_valid(fun.field):
					return Vector3.ZERO
				if reach.reach(p) == "":
					return p
		for n: int in grid.neighbors(c):
			if not seen.has(n):
				seen[n] = true
				line.append(n)
	return Vector3.ZERO


## Nothing else with E stands there, no chapter wants the place, and it is still this island.
func _is_free(p: Vector3, shut: Array) -> bool:
	if _here >= 0 and fun.pad(_here).distance_to(p) > ISLAND_M:
		return false
	if (fun.world.get("interactables") as Interactables).crowds(p, CLEAR_M):
		return false
	return not shut.any(func(s: Array) -> bool: return (s[0] as Vector3).angle_to(p.normalized()) * p.length() < float(s[1]))


# --- The catch ----------------------------------------------------------------------------------

func begin(u: Dictionary, shore: Vector3) -> void:
	var rest: Array[String] = _left_over()
	_id = rest[_rng.randi() % rest.size()]
	_unit = u
	bot = u["bot"]
	_to = shore
	waits().append({"id": _id, "site": _here, "at": [shore.x, shore.y, shore.z]})
	mine()["in"] = _rng.randf_range(float(cfg["in_s"][0]), float(cfg["in_s"][1]))
	_up_m = _height_of(bot)
	item = Props.thing(_id)
	item.scale = Vector3.ONE * 0.01
	add_child(item)
	fun.usable(item, TAKE_M, func() -> String: return tr(str(_things[_id]["take"])), _take.bind(_id), func() -> bool: return phase != HAUL)
	_held = 0.0
	_told = false
	_enter(HAUL)
	_itself(false)
	set_process(true)
	Audio.play_at("servo", bot.global_position, 0.8, 4.0)
	Audio.play_at("tw_fun_haul" if Audio.has_sound("tw_fun_haul") else "sweep", bot.global_position, 0.7, -4.0)


## Once it holds the thing up: Lumi and Juno see it the first time, later a line says where to look.
func _point_out() -> void:
	_told = true
	var n: int = int(mine().get("seen", 0))
	mine()["seen"] = n + 1
	if n == 0 and Glim.is_found() and fun.chat("first_catch", cfg["first"]):
		return
	fun.note(tr(str(cfg["found"][n % (cfg["found"] as Array).size()])) % _compass(bot.global_position))


## "north", as Lumi sees it from where he is.
func _compass(at: Vector3) -> String:
	return WorldEvents.compass_label(SphereGrid.frame(fun.lumi.global_position).inverse() * (at - fun.lumi.global_position))


## Where the top of its head is. The badge's own measure counts the aerial and the crane.
func _height_of(b: SphereBot) -> float:
	var neck: Node3D = _neck(b)
	return b.to_local(neck.global_position).y + Dredger.HEAD_W * 0.8 if neck != null else BotBadge.top_of(b.visual)


static func _neck(b: SphereBot) -> Node3D:
	for key: String in ["dr", "sk"]:
		if b.visual.has_meta(key):
			var n: Variant = (b.visual.get_meta(key) as Dictionary).get("neck")
			if n is Node3D:
				return n
	return null


func _enter(to: int) -> void:
	phase = to
	_t = 0.0
	if is_instance_valid(item):
		_from = item.global_transform
	if to in [HAUL, HEAD, STOP]:
		_hold()
	else:
		_let_go()


## Its body stands still. The crew's own record of it is not touched.
func _hold() -> void:
	if is_instance_valid(bot):
		bot.set_process(false)
		bot.moving_speed = 0.0


func _let_go() -> void:
	if is_instance_valid(bot):
		bot.set_process(true)
	if phase != CARRY:
		_itself(true)


## The robot as it always is. Not while it has a catch: its state light hangs where that is, some wear a
## small thing on the head (BotCharacter), and nobody does a trick with a tuba up there.
func _itself(on: bool) -> void:
	if not is_instance_valid(bot):
		return
	if bot.has_node("Badge"):
		(bot.get_node("Badge") as Node3D).visible = on
	var life: Node = bot.get_node_or_null("Life")  # it would nod off, or ask Lumi for something else
	if life != null:
		life.set_process(on)
	var own: BotCharacter = bot.get_node_or_null("Character") as BotCharacter
	if own != null:
		own.set_process(on)
		if is_instance_valid(own._worn):
			own._worn.visible = on


func _process(delta: float) -> void:
	_t += delta
	if not is_instance_valid(item):
		phase = NONE
		set_process(false)
		return
	if phase < OVERBOARD and not is_instance_valid(bot):
		_put_ashore()  # its body has gone with the distance
		return
	if phase < OVERBOARD:
		_held += delta
	elif Races.running(fun.world) or Sea.in_the_way(fun.lumi.global_position, Sea.sailing(fun), item.global_position):
		_put_ashore()  # nothing floats before a boat
		return
	match phase:
		HAUL:
			_stand_still(delta)
			var up: float = smoothstep(0.25, 1.0, _t / HAUL_S)
			item.global_transform = _in_grab(up)
			if _t >= HAUL_S:
				_enter(HEAD)
		HEAD:
			_stand_still(delta)
			var k: float = clampf(_t / TO_HEAD_S, 0.0, 1.0)
			var on: Transform3D = _on_head()
			item.global_transform = _from.interpolate_with(on, smoothstep(0.0, 1.0, k))
			item.global_position += bot.dir * sin(k * PI) * 0.45
			if k >= 1.0:
				(bot.visual as RobotVisual).nod(1.0)
				Audio.play_at("robot_start", bot.global_position, 1.25, 0.0)
				_enter(STOP)
		STOP:
			_stand_still(delta)
			item.global_transform = _on_head()
			var pressing: bool = str(_unit["mode"]) not in ["idle", "work"] and float(_unit.get("stall_t", 0.0)) > STALL_OK_S
			if pressing or _t > STOP_S:
				_enter(CARRY)
		CARRY:
			item.global_transform = _on_head()
			var due: bool = fun.near_m(bot.global_position) < NEAR_M or _t > LONELY_S
			if _held > float(cfg["proud_s"]) and fun.near_m(bot.global_position) > NEAR_M and fun.at_ease():
				_enter(OVERBOARD)
				fun.note(tr(str(cfg["ashore"])))
			elif _t > GAP_S and due and float(_unit.get("stall_t", 0.0)) < 1.0:
				_enter(STOP)
				Audio.play_at("blip", bot.global_position, 0.9, 0.0)  # here!
		OVERBOARD:
			var k: float = clampf(_t / 1.1, 0.0, 1.0)
			var water: Transform3D = _afloat(_from.origin.normalized())
			item.global_transform = _from.interpolate_with(water, k)
			item.global_position += water.origin.normalized() * sin(k * PI) * 0.5
			if k >= 1.0:
				Vfx.burst("bits", item.global_position, Color(0.8, 0.92, 0.95), 0.8)
				_enter(FLOAT)
		FLOAT:
			var way: float = _from.origin.distance_to(_to)
			var k: float = clampf(_t / clampf(way / FLOAT_M_S, 1.0, FLOAT_MOST_S), 0.0, 1.0)
			var dir: Vector3 = SphereMath.slerp_safe(_from.origin.normalized(), _to.normalized(), k)
			item.global_transform = _afloat(dir).interpolate_with(_rest_xf(_to), smoothstep(0.88, 1.0, k))
			if k >= 1.0:
				_put_ashore()


## One frame of a robot that shows what it has: it turns to Lumi, or looks about while he is far.
func _stand_still(delta: float) -> void:
	var lumi: Vector3 = fun.lumi.global_position
	var to: Vector3 = SphereMath.tangent_dir(lumi - bot.global_position, bot.dir, bot.heading)
	if fun.near_m(bot.global_position) > NEAR_M * 2.0:
		to = SphereMath.tangent_dir(to.rotated(bot.dir, sin(_t * 0.7) * 0.9), bot.dir, bot.heading)
	bot.heading = SphereSteer.turn(bot.dir, bot.heading, to, 1.5, delta)
	bot._apply_transform(delta)
	var v: RobotVisual = bot.visual as RobotVisual
	if v == null:
		return
	v.attend = lumi + lumi.normalized() * 0.55
	v.mood = RobotVisual.MOOD_READY  # nobody naps with a tuba on his head
	v.animate(0.0, false, delta)
	if v.has_meta("dr"):
		var pose: Array = (v.get_meta("dr") as Dictionary)["pose"]
		var up: float = smoothstep(0.25, 1.0, _t / HAUL_S) if phase == HAUL else 1.0
		var ease_in: float = 1.0 if phase != HAUL else smoothstep(0.0, 0.2, _t / HAUL_S)
		for i: int in 4:
			pose[i] = lerpf(float(pose[i]), lerpf(float(POSE_LOW[i]), float(POSE_HIGH[i]), up), ease_in if phase == HAUL else 1.0 - exp(-delta * 4.0))
		Dredger._pose(v, pose)


## Under the grab of a Dredger; beside the bow of a robot without one. up: 0 in the water, 1 high.
func _in_grab(up: float) -> Transform3D:
	var size: float = HAND * smoothstep(0.0, 0.3, up)
	var basis_: Basis = bot.global_basis.orthonormalized().rotated(bot.dir, PI + sin(_t * 1.6) * 0.25)
	var at: Vector3
	if bot.visual.has_meta("dr"):
		var grab: Node3D = (bot.visual.get_meta("dr") as Dictionary)["grab"]
		at = grab.global_position - bot.dir * (0.16 + _tall() * maxf(size, 0.01))
	else:
		at = bot.global_position - bot.global_basis.z.normalized() * 0.95 + bot.dir * lerpf(-0.8, 0.35, up)
	return Transform3D(basis_.scaled(Vector3.ONE * maxf(size, 0.01)), at)


func _tall() -> float:
	return (item.get_child(0) as MeshInstance3D).mesh.get_aabb().end.y


## Its front the way the robot looks.
func _on_head() -> Transform3D:
	var neck: Node3D = _neck(bot)
	var on: Node3D = neck if neck != null else bot
	var up: Vector3 = on.global_basis.y.normalized()
	var ahead: Vector3 = -on.global_basis.z.normalized()
	var at: Vector3 = neck.global_position + up * Dredger.HEAD_W * 0.8 if neck != null else bot.to_global(Vector3(0, _up_m, 0))
	return Transform3D(Basis(up.cross(ahead).normalized(), up, ahead).scaled(Vector3.ONE * HAND), at)


func _afloat(dir: Vector3) -> Transform3D:
	var c: int = fun.field.grid.cell_at_exact(dir)
	var at: Vector3 = _sea.top(dir) - dir * 0.12 if fun.field.is_water(c) else fun.field.terrain.ground(dir)
	at += dir * sin(_t * 1.9) * 0.05
	var frame: Basis = SphereGrid.frame(dir).rotated(dir, _t * 0.35)
	frame = frame.rotated(frame.x.normalized(), 0.25 + sin(_t * 1.5) * 0.12)
	return Transform3D(frame.orthonormalized().scaled(Vector3.ONE * lerpf(HAND, 1.0, clampf(_t / 4.0, 0.0, 1.0) if phase == FLOAT else 0.0)), at)


func _rest_xf(at: Vector3) -> Transform3D:
	var t: Transform3D = Fun.stand(at, fun.pad(maxi(_here, 0)))
	return Transform3D(t.basis.rotated(at.normalized(), PI), at)  # its front to who comes from the pad


func _put_ashore() -> void:
	_hint_in = INF if phase >= OVERBOARD else 0.0  # over the side: he has been told
	_drop_item()
	phase = NONE
	_let_go()
	set_process(false)
	if _here >= 0:
		_lay(_id, _to)


func _drop_item() -> void:
	if is_instance_valid(item):
		_free_usable(item)
	item = null


## A catch waiting on the shore.
func _lay(id_: String, at: Vector3) -> void:
	if rests.has(id_):
		return
	var n: Node3D = Props.thing(id_)
	add_child(n)
	n.global_transform = _rest_xf(at)
	rests[id_] = n
	fun.make_room(at, 2.5)
	fun.usable(n, 2.8, func() -> String: return tr(str(_things[id_]["take"])), _take.bind(id_))


func _take(id_: String) -> void:
	if id_ in on_shelf():
		return
	var n: Node3D = item if phase != NONE and id_ == _id else rests.get(id_)
	var kept: Array = waits().filter(func(w: Dictionary) -> bool: return w["id"] != id_)
	mine()["waits"] = kept
	on_shelf().append(id_)
	GameState.stats[STAT] = on_shelf().size()
	if n != null and n == item:
		if phase < OVERBOARD and is_instance_valid(bot):
			(bot.visual as RobotVisual).nod(1.0)
			Audio.play_at("blip", bot.global_position, 1.3, 0.0)
		phase = NONE
		_let_go()
		set_process(false)
		item = null
	rests.erase(id_)
	if is_instance_valid(n):
		fun.forget(n)
		_into_chest(n)
	Audio.play("pop", 0.8, -4.0)
	fun.gift(fun.lumi.global_position, float(cfg["gift_s"]))
	fun.note(tr(str(cfg["shelved"])) % tr(str(_things[id_]["name"])))
	if _here == 0:
		_raise_shelf()


func _into_chest(n: Node3D) -> void:
	n.reparent(fun.lumi)
	var go: Tween = n.create_tween().set_parallel()
	go.tween_property(n, "position", Vector3(0, 0.6, 0), 0.45).set_trans(Tween.TRANS_SINE)
	go.tween_property(n, "scale", Vector3.ONE * 0.05, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	go.chain().tween_callback(n.queue_free)


# --- The shelf ----------------------------------------------------------------------------------

## Stands from the first catch on. Built over some frames; called again it only adds what is new.
func _raise_shelf() -> void:
	if on_shelf().is_empty():
		return
	if shelf == null:
		var p: SitePrefab = fun.purpose.sm.prefab(0)
		if p == null or not p.is_built or not p.is_inside_tree():
			return  # _tend_shelf asks again
		var at: Vector3 = SHELF_AT
		at.y = FarYard.floor_y(p, fun.field.terrain, SHELF_AT)
		shelf = Props.shelf()
		add_child(shelf)
		shelf.global_transform = p.global_transform * Transform3D(Basis(Vector3.UP, SHELF_YAW), at)
		shelf.add_child(_solid())
		shelf.add_child(_text(tr(str(cfg["board"])), KitMesh.xf(Vector3(-1.35, 2.2, -0.335), Vector3(-6, 0, 0.8)), 1.8, 0.0022, Color(0.96, 0.93, 0.84)))
		fun.make_room(shelf.global_position, 3.4)
		for k: int in _order.size():
			var card: Label3D = _text("", KitMesh.xf(Props.card(k) + Vector3(0, 0, 0.0075)), 0.5, 0.00085, Color(0.16, 0.17, 0.2))
			_cards[_order[k]] = card
			shelf.add_child(card)
			_write_card(_order[k])
		_reader = Node3D.new()
		shelf.add_child(_reader)
		fun.usable(_reader, 2.6, _read_words, _read, func() -> bool: return _read_at != "", func() -> bool: return false)  # a bale keeps E
		if full():
			_award()
	var whose: Node3D = shelf
	for id_: String in on_shelf().duplicate():
		if _slots.has(id_) or not _things.has(id_):
			continue
		_slots[id_] = Props.thing(id_)
		shelf.add_child(_slots[id_])
		(_slots[id_] as Node3D).position = Props.place(_order.find(id_))
		_write_card(id_)
		_turn_trophy()
		await get_tree().process_frame
		if shelf != whose or not is_instance_valid(shelf):
			return


func _take_shelf_down() -> void:
	if is_instance_valid(_reader):
		fun.forget(_reader)
	if is_instance_valid(shelf):
		shelf.queue_free()
	shelf = null
	_reader = null
	_read_at = ""
	_slots.clear()
	_cards.clear()


func _solid() -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(Props.SHELF_W + 0.3, 2.4, 0.9)
	shape.shape = box
	shape.position = Vector3(0, 1.2, -0.08)
	body.add_child(shape)
	return body


## Text painted on a board, never wider than `wide`.
func _text(words: String, t: Transform3D, wide: float, pixel: float, col: Color) -> Label3D:
	var l := Label3D.new()
	l.font = UITheme.face("bold", 1)
	l.font_size = 72
	l.outline_size = 0
	l.modulate = col
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.shaded = true
	l.transform = t
	l.visibility_range_end = 34.0
	l.set_meta("fit", Vector2(wide, pixel))
	_put(l, words)
	return l


static func _put(l: Label3D, words: String) -> void:
	var fit: Vector2 = l.get_meta("fit")
	l.text = words
	var px: float = l.font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x
	l.pixel_size = minf(fit.y, fit.x / maxf(px, 1.0))


func _write_card(id_: String) -> void:
	var there: bool = id_ in on_shelf()
	var l: Label3D = _cards[id_]
	_put(l, tr(str(_things[id_]["name"] if there else cfg["empty"])))
	l.modulate = Color(0.16, 0.17, 0.2) if there else Color(0.55, 0.52, 0.45)


## The nearest card is the one E reads. Upper and lower row stand in one column: they take turns.
func _tend_shelf() -> void:
	if shelf == null:
		_raise_shelf()
		return
	if fun.near_m(shelf.global_position) > 30.0:
		if full() and not mine().get("won", false):
			mine()["won"] = true  # while nobody looks
			_award()
		return
	var at: Vector3 = shelf.to_local(fun.lumi.global_position)
	if at.z < 0.2 or absf(at.x) > Props.SHELF_W * 0.5 + 0.8 or at.z > 4.0:
		_read_at = ""
	else:
		var near: Array = []
		var best: float = INF
		for id_: String in _slots:
			var dx: float = absf(Props.place(_order.find(id_)).x - at.x)
			if dx < best - 0.01:
				near = [id_]
				best = dx
			elif dx < best + 0.01:
				near.append(id_)
		if mine().get("won", false) and absf(at.x) < 0.4:
			near.append("prize")
		if not near.is_empty():
			var i: int = near.find(_read_last)
			_read_at = near[(i + 1) % near.size()]
			_reader.position = Vector3(clampf(at.x, -Props.SHELF_W * 0.5, Props.SHELF_W * 0.5), 0.0, 0.5)
	if mine().get("won", false) and not mine().get("told", false) and at.z > 0.0 and fun.near_m(shelf.global_position) < 6.5 and fun.may_speak():
		if fun.chat("shelf_won", cfg["won"]):
			mine()["told"] = true
			fun.gift(shelf.to_global(Props.top()), float(cfg["prize_s"]), int(cfg["prize_parts"]))


func _read_words() -> String:
	var name_: String = str(cfg["prize_name"]) if _read_at == "prize" else str(_things[_read_at]["name"])
	return tr(str(cfg["read"])) % tr(name_)


func label_of(id_: String) -> String:
	if id_ == "prize":
		return tr(str(cfg["prize_label"]))
	if id_ == "trophy" and mine().get("won", false):
		return tr(str(cfg["trophy_after"]))
	return tr(str(_things[id_]["label"]))


func _read() -> void:
	if _read_at == "":
		return
	_read_last = _read_at
	fun.note(label_of(_read_at))
	if _read_at == "bagpipes":
		if Audio.has_sound("tw_fun_bagpipe_sigh"):
			Audio.play("tw_fun_bagpipe_sigh", 1.0, -6.0)
		else:
			Audio.play("groan", 1.7, -16.0)
	else:
		Audio.play("tick", 1.0, -4.0)


## A full shelf wins a prize overnight. The trophy for second place takes it badly.
func _award() -> void:
	if not mine().get("won", false) or shelf == null or _slots.has("prize"):
		return
	_slots["prize"] = Props.thing("prize")
	shelf.add_child(_slots["prize"])
	(_slots["prize"] as Node3D).position = Props.top()
	_turn_trophy()


func _turn_trophy() -> void:
	if mine().get("won", false) and _slots.has("trophy"):
		(_slots["trophy"] as Node3D).rotation.y = PI * 0.94


# --- Talks about the sea ------------------------------------------------------------------------

## data/banter.json has no tag for this planet or for the end of its story, so the talks about the
## sea are kept here. They have no clock of their own: half the times an ordinary moment is due, one
## of these is told in its place, and Banter counts it like any other.
func _sea_talk() -> void:
	var talk: Banter = fun.world.get_node_or_null("Banter") as Banter
	if talk == null or not talk.playing.is_empty() or DevHooks.has("banter"):
		return
	var s: Dictionary = Banter.st()
	var next: float = float(s["next"])
	if int(s["heard"]) == 0 or float(s["t"]) < next - 0.8 or talk._quiet < float(Banter.cfg().get("quiet_s", 4.0)) - 0.8 or not fun.may_begin() or not talk.play_free():
		return
	if _talk_for == next:
		return
	_talk_for = next
	if _rng.randf() < 0.5:
		var m: Dictionary = sea_talk(talk)
		if not m.is_empty():
			talk.play(m)


## One that fits the moment and has not been told, {} for none.
func sea_talk(talk: Banter) -> Dictionary:
	var pool: Array = []
	var seen: Array = Banter.st()["seen"]
	for m: Dictionary in cfg["talks"]:
		if not "sea_" + str(m["id"]) in seen and talk_fits(talk, m):
			pool.append(m)
	if pool.is_empty():
		return {}
	var pick: Dictionary = (pool[_rng.randi() % pool.size()] as Dictionary).duplicate()
	pick["id"] = "sea_" + str(pick["id"])
	return pick


func talk_fits(talk: Banter, m: Dictionary) -> bool:
	var when: Array = m.get("when", []).duplicate()
	for own: String in ["told", "!told"]:
		if own in when:
			when.erase(own)
			if Fun.story_told() == own.begins_with("!"):
				return false
	return talk.fits({"when": when})


# --- For tools/tw_fun_preview.gd ----------------------------------------------------------------

func demo(p: Node) -> void:
	if p.resuming():
		await _demo_again(p)
		return
	await _demo_talks(p)
	var crew: SphereCrew = SphereCrew.active
	p.say("a crew is there", crew != null)
	# A Dredger of our own on the water beside home, at work like any other.
	var dir := Vector3.ZERO
	for far_m: float in [60.0, 90.0, 130.0, 180.0, 240.0]:
		if dir == Vector3.ZERO:
			dir = fun.sea_place(0, "catch_demo", far_m * 0.6, far_m)
	print("[tw-fun] open water %.0f m from the pad" % (dir * fun.pad(0).length()).distance_to(fun.pad(0)))
	var u: Dictionary = crew.spawn("dredger", 1, fun.field.grid.cell_at_exact(dir), 0, "", "", dir)
	await p.until(func() -> bool: return is_instance_valid(u["bot"]), 20.0)
	p.say("a Dredger with a body", is_instance_valid(u["bot"]))
	if not is_instance_valid(u["bot"]):
		return
	var shore: Vector3 = await _shore_by((u["bot"] as SphereBot).dir)
	p.say("a shore for it", shore != Vector3.ZERO)
	await p.stand_at(shore, 2.0)
	mine()["in"] = 0.0
	fun._quiet_until = 0.0
	_retry = 0.0
	print("[tw-fun] %.0f m from the Dredger, site %d" % [fun.near_m((u["bot"] as SphereBot).global_position), _here])
	var by_itself: bool = await p.until(func() -> bool: return phase != NONE, 60.0)
	p.say("the robot hauls something up by itself", by_itself)
	if not by_itself:
		begin(u, shore)
	u = _unit
	shore = _to
	p.say("it waits on the shore from the start (a quit now loses nothing)", waits().size() == 1 and _wait_here(0)["id"] == _id)
	await p.seconds(1.7)
	await _demo_pic(p, "haul")
	await p.until(func() -> bool: return phase == STOP, 10.0)
	p.say("hauled up and on its head", phase == STOP and item.global_position.distance_to(bot.global_position) < 2.0)
	await p.seconds(1.0)
	p.say("no badge and no nap over it", not (bot.get_node("Badge") as Node3D).visible and (bot.visual as RobotVisual).mood == RobotVisual.MOOD_READY)
	await _demo_pic(p, "proud")
	var stuck: float = float(u["log"]["unstuck"])
	var stops: int = 0
	var began: Vector3 = bot.global_position
	var far: int = fun.field.grid.cell_at_exact((bot.global_position + bot.global_basis.x * 70.0).normalized())
	crew.order(u, far)
	print("[tw-fun] ordered to a hex %.0f m off, mode %s" % [fun.field.hex_center(far).distance_to(began), u["mode"]])
	var t0: float = p.now()
	while p.now() - t0 < 45.0 and phase in [STOP, CARRY]:
		var was: int = phase
		await get_tree().process_frame
		stops += 1 if phase == STOP and was == CARRY else 0
	print("[tw-fun] mode %s, %.0f m from where it began" % [u["mode"], bot.global_position.distance_to(began) if is_instance_valid(bot) else -1.0])
	p.say("it works on between its stops (%d more), never stuck" % stops, float(u["log"]["unstuck"]) == stuck and stops >= 1)
	p.say("nothing of it in the crew's record", not JSON.stringify(crew.to_dict()).contains("catch"))
	# He comes.
	if phase in [STOP, CARRY]:
		await p.stand_at(bot.global_position, 2.2)
		await _demo_pic(p, "meets")
		p.say("the prompt: %s" % p.prompt(), p.prompt().contains(tr(str(_things[_id]["take"]))))
		await p.press()
	p.say("on the list for the shelf", on_shelf().size() == 1 and waits().is_empty() and phase == NONE and (not is_instance_valid(bot) or bot.is_processing() and (bot.get_node("Badge") as Node3D).visible))
	await p.seconds(1.5)
	p.say("the shelf stands at home", shelf != null and _slots.size() == 1)
	# The second one is left alone.
	await p.stand_at(shelf.global_position, 3.0)
	begin(u, shore)
	var second: String = _id
	await p.until(func() -> bool: return phase == CARRY or phase == STOP, 12.0)
	_held = 1000.0
	_enter(CARRY)
	fun.lumi.global_position = fun.lumi.global_position  # he stays at the shelf
	var gone: bool = await p.until(func() -> bool: return phase == FLOAT, 30.0)
	p.say("nobody came: over the side", gone)
	await p.seconds(3.0)
	await _demo_pic(p, "afloat")
	await p.until(func() -> bool: return rests.has(second), 40.0)
	p.say("it lies on the shore, within reach", rests.has(second) and TargetReach.for_world(fun.world, true).reach(shore) == "")
	if p.pictures():
		await p.pic("ashore", shore + shore.normalized() * 0.4, shore + (fun.pad(0) - shore).normalized() * 3.4 + shore.normalized() * 1.7)
	if p.saving():
		p.save_and_quit()
		return
	await _demo_rest(p, second)


func _demo_again(p: Node) -> void:
	p.say("after a load: one on the shelf, one on the shore", on_shelf().size() == 1 and waits().size() == 1 and rests.size() == 1)
	p.say("the shelf stands", shelf != null)
	await _demo_rest(p, str(waits()[0]["id"]))


func _demo_rest(p: Node, id_: String) -> void:
	await p.stand_at((rests[id_] as Node3D).global_position, 1.6)
	p.say("the prompt on the shore: %s" % p.prompt(), p.prompt().contains(tr(str(_things[id_]["take"]))))
	await p.press()
	p.say("two on the shelf", on_shelf().size() == 2)
	# Away and back.
	if not p.pictures():
		await p.awake_all([1])
		await p.fly(1)
		p.say("away: nothing of it stands", shelf == null and rests.is_empty())
		await p.fly(0)
		await p.seconds(1.0)
		p.say("back: the shelf with two", shelf != null and _slots.size() == 2)
	await p.stand_at(shelf.global_position, 3.0)  # near it, so that the prize waits
	for k: String in _left_over():
		on_shelf().append(k)
	await _raise_shelf()
	p.say("fourteen on the shelf", _slots.size() == 14)
	await _demo_shelf_pics(p, "")
	await p.stand_at(shelf.global_position + shelf.global_basis.z * 0.6, 1.4)
	await p.seconds(0.6)
	var first: String = _read_at
	p.say("the card: %s" % p.prompt(), first != "" and p.prompt().contains(tr(str(_things[first]["name"]))))
	await p.press()
	await p.seconds(0.6)
	p.say("then the other row's", _read_at != first and _read_at != "")
	await p.pic("reading")
	p.say("no prize while he looks", not _slots.has("prize"))
	var up: Vector3 = fun.lumi.global_position
	fun.lumi.global_position = fun.field.terrain.ground((up + shelf.global_basis.z * 38.0).normalized()) + up.normalized()
	await p.seconds(1.5)
	p.say("a prize when he has gone", mine().get("won", false) and _slots.has("prize"))
	fun._quiet_until = 0.0
	await p.stand_at(shelf.global_position + shelf.global_basis.z * 0.6, 2.4)
	var told: bool = await p.until(func() -> bool: return mine().get("told", false), 60.0)
	p.say("they talk about it", told)
	await _demo_shelf_pics(p, "_won")
	p.say("no more catches", _left_over().is_empty())


func _demo_talks(p: Node) -> void:
	var talk: Banter = fun.world.get_node_or_null("Banter") as Banter
	var good: bool = true
	for m: Dictionary in cfg["talks"]:
		good = good and (m["beats"] as Array).size() <= 5
		for b: Dictionary in m["beats"]:
			good = good and str(b.values()[0]).length() <= 60 and (b.has("lumi") or "juno" in m["when"])
	p.say("%d talks, all well formed" % (cfg["talks"] as Array).size(), good)
	for id_: String in _order + ["shelf"]:
		var t0: int = Time.get_ticks_usec()
		var n: Node3D = Props.shelf() if id_ == "shelf" else Props.thing(id_)
		print("[tw-fun] built %s in %.1f ms, %d faces" % [id_, (Time.get_ticks_usec() - t0) / 1000.0, (n.get_child(0) as MeshInstance3D).mesh.get_faces().size() / 3])
		n.free()
	var keep: Dictionary = Banter.st().duplicate(true)
	var pick: Dictionary = sea_talk(talk)
	p.say("one that fits now: %s" % pick.get("id", "none"), true)
	var told_only: Dictionary = {"when": ["told"]}
	p.say("the ones for later wait for the harbour radio", talk_fits(talk, told_only) == Fun.story_told())
	# A moment is due: within some turns (half of them are left to the others) one of ours is told.
	await p.seconds(3.0)
	var told: String = ""
	for turn: int in 14:
		Banter.st()["heard"] = 1
		Banter.st()["next"] = 5000.0 + turn
		Banter.st()["t"] = 4999.5 + turn
		talk._quiet = 3.5
		talk._wait = 2.0
		fun.lumi._idle_time = 20.0
		_sea_talk()
		if not talk.playing.is_empty():
			told = str(talk.playing["id"])
			break
	p.say("a talk about the sea takes its turn: %s" % told, told.begins_with("sea_"))
	talk.stop()
	GameState.flags[Banter.FLAG] = keep


## From the side, so that robot and catch are both seen.
func _demo_pic(p: Node, name_: String) -> void:
	if not p.pictures() or not is_instance_valid(item):
		return
	var at: Vector3 = bot.global_position if phase < OVERBOARD else item.global_position
	var up: Vector3 = at.normalized()
	var ahead: Vector3 = (fun.lumi.global_position - at).slide(up).normalized()
	await p.pic(name_, at + up * 0.7, at + ahead.rotated(up, 0.6) * 3.6 + up * 1.5)


func _demo_shelf_pics(p: Node, tail: String) -> void:
	if not p.pictures():
		return
	var s: Transform3D = shelf.global_transform
	await p.pic("shelf" + tail, s * Vector3(0, 1.25, 0), s * Vector3(0.6, 1.9, 5.2))
	await p.pic("shelf_left" + tail, s * Vector3(-1.3, 1.1, 0), s * Vector3(-1.5, 1.6, 2.6))
	await p.pic("shelf_right" + tail, s * Vector3(1.3, 1.1, 0), s * Vector3(1.5, 1.6, 2.6))
	await p.pic("shelf_far" + tail, s * Vector3(0, 0.8, 0), s * Vector3(9, 5.5, 13))

class_name TownClock
extends Node3D
## The old town clock of Bellford (data/town_clock.json): a small thing to do after Verdance's ending.
## The crew has put it back on its feet on a pavement near the Landing Yard, but it stopped at ten past
## two and the four figures of its little stage are gone. They lie about the streets, under the trash
## where a hex is still dirty. The rooster on top points to the nearest one. E picks a figure up, E at
## the clock puts it back. With the fourth it runs again for good: it shows the planet's own time, its
## faces are lit, and the milk bottle, the sun, the kettle and the moon take turns through the day,
## each with its own few notes. For fun only: no step, goal or stat counts it, nothing presses for time,
## and it pays once what a curiosity pays.
##
## Only on Verdance, at the home base (planet/planets/verdance/hooks.gd, `hub`), and only once the
## ending is over (open()): before that nothing of it exists.
## GameState.flags.town_clock {at: [x, y, z, yaw], spots: {id: [x, y, z, yaw]}, told, got: [ids],
## in: [ids], done}. All places are chosen once, in the base's own metres.
## Dev: --town-clock=N opens it in any save, puts Lumi in front of it and N figures (0 to 4) in his
## hopper; --town-clock-use=S presses E there every S seconds; --town-clock-cam=DIST,PITCH the view.

const PATH: String = "res://data/town_clock.json"
const FLAG: String = "town_clock"
const POLL_S: float = 0.5
const STOPPED: float = 0.5903   # ten past two in the afternoon, as a share of the day
const SEE_M: float = 110.0      # nothing of it moves for a Lumi farther off than this
const HEAR_M: float = 42.0      # its short chime through the day
const LIFT_S: float = 0.8
const SWEEP_S: float = 5.0      # the hands go from ten past two to the time it is
const GLINT_S: float = 5.5
const FIGURE_SCALE: float = 1.35
const LOW_NOTE: float = 0.5     # the clock's lowest note, an octave under the music box's
const FOOT_CLEAR: float = 0.9
const FACES: Array[String] = ["Front", "Back"]
const FAR_PARTS: Array[String] = ["Body", "Brass", "Dial", "Rooster"]  # seen from down the street, the rest from near by

static var _cfg: Dictionary = {}

var world: Node
var hub_index: int = 0
var stand: Node3D                    # where the clock stands (its model is changed when it wakes)
var placed: Array[Dictionary] = []   # the figures lying about: {id, node, glint, hex, phase, taken}
var _t: float = 0.0
var _poll: float = 0.0
var _looked: bool = false            # a place for the clock was looked for this session
var _awake: bool = false             # the model that runs
var _part: int = 0                   # whose part of the day it is
var _turn: float = 0.0
var _vane: float = 0.0
var _sweep: float = 1.0
var _swing: float = 99.0             # seconds since the bell was struck
var _tune: Tween
var _show: Tween
var _hushed: bool = false
var _blocked: bool = false
var _tinkle: float = 0.0


## What a look for a place has to go by: gathered once.
class Survey:
	var town: VerdanceSite
	var reach: TargetReach
	var decor: Decor
	var solid: Array[Rect2] = []
	var used: Array[Vector2] = []

	func use(p: Vector3) -> void:
		used.append(Vector2(p.x, p.z))


# --- Data and what is saved ----------------------------------------------------------------------

static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
	return _cfg


static func figures() -> Array:
	return cfg().get("figures", [])


## Where figure `id` comes in figures(), -1 for none.
static func index_of(id: String) -> int:
	for k: int in figures().size():
		if str(figures()[k]["id"]) == id:
			return k
	return -1


## Verdance's ending is behind the player: the film, the numbers and the credits.
static func open() -> bool:
	return VerdanceEnding.onward_done() or VerdanceEnding.seen() or DevHooks.has("town-clock")


static func peek() -> Dictionary:
	var s: Variant = GameState.flags.get(FLAG)
	return s if s is Dictionary else {}


static func state() -> Dictionary:
	if not GameState.flags.get(FLAG) is Dictionary:
		GameState.flags[FLAG] = {}
	return GameState.flags[FLAG]


static func _ids(key: String) -> Array[String]:
	var out: Array[String] = []
	var l: Variant = peek().get(key)
	for v: Variant in l if l is Array else []:
		if not str(v) in out and index_of(str(v)) >= 0:
			out.append(str(v))
	return out


## Figures back on the stage.
static func back() -> Array[String]:
	return _ids("in")


## Figures found and not yet put back.
static func carried() -> Array[String]:
	var out: Array[String] = []
	var there := back()
	for id: String in _ids("got"):
		if not id in there:
			out.append(id)
	return out


## Figures still lying about.
static func missing() -> Array[String]:
	var out: Array[String] = []
	var there := back()
	var got := _ids("got")
	for d: Dictionary in figures():
		var id: String = str(d["id"])
		if not id in there and not id in got:
			out.append(id)
	return out


static func done() -> bool:
	return bool(peek().get("done", false))


## Lumi has found a figure. False when it was found before.
static func take(id: String) -> bool:
	if not id in missing():
		return false
	var got := _ids("got")
	got.append(id)
	state()["got"] = got
	return true


## The first figure in the hopper goes back on the stage. Returns its id, "" when there is none.
static func put_back() -> String:
	var c := carried()
	if c.is_empty():
		return ""
	var there := back()
	there.append(c[0])
	state()["in"] = there
	return c[0]


## With all four back the clock runs. Paid once.
static func finish() -> bool:
	if done() or back().size() < figures().size():
		return false
	state()["done"] = true
	GameState.award_scaled_cubes(float(cfg().get("cubes", 0)))
	return true


## Whose part of the day it is at time `t` (0 midnight, 0.5 noon): an index into figures().
static func part_at(t: float) -> int:
	var part: int = figures().size() - 1  # the last one's part goes on over midnight
	for k: int in figures().size():
		if float(figures()[k]["from"]) <= t:
			part = k
	return part


static func _say(key: String, field: String = "text") -> String:
	return str(cfg()["say"][key][field])


# --- In the world --------------------------------------------------------------------------------

func setup() -> void:
	set_process(world != null and world.get("field") is SphereField)
	if DevHooks.has("town-clock"):
		_dev_stage.call_deferred()


func _exit_tree() -> void:
	_hush(false)
	_block(false)


func _process(delta: float) -> void:
	_t += delta
	_poll -= delta
	if _poll <= 0.0:
		_poll = POLL_S
		tick()
	if stand and visible and _lumi_m(stand.global_position) < SEE_M:
		_animate(delta)
		_glint(delta)


func _field() -> SphereField:
	return world.get("field") as SphereField


func _lumi() -> Node3D:
	return world.get("patch") as Node3D if is_instance_valid(world) else null


func _lumi_m(p: Vector3) -> float:
	var lumi := _lumi()
	return OrbitUp.ground_dist(lumi.global_position, p) if lumi else INF


## The planet's time where Lumi is: what a running clock shows.
func _time() -> float:
	var sky := world.get("sky_director") as SkyDirector
	return sky.time_of_day if sky else 0.5


## One look, twice a second.
func tick() -> void:
	var lumi := _lumi()
	if lumi == null or world.get("building") == true or Loader.active or not open():
		return
	visible = not ((lumi is Patch and (lumi as Patch).cine_hold) or StoryScene.busy(world))  # it is in no film
	if stand == null and not _raise():
		return
	for e: Dictionary in placed:
		var n: Node3D = e["node"]
		if not e["taken"] and n.visible != _field().is_clean(int(e["hex"])):
			n.visible = not n.visible
			if n.visible:
				Audio.play_at("pop", n.global_position, 1.1, -10.0)
	if not done() and not peek().get("told", false) and _lumi_m(stand.global_position) < 130.0 and _may_speak():
		state()["told"] = true
		if missing().size() == figures().size():  # else he knows already
			_juno_says(_say("hello"))
			Vfx.pillar(stand.global_position, Treasures.AMBER, 9.0, 4.0)
	var now: int = part_at(_time())
	if _awake and now != _part:
		_part = now
		if _show_over() and not _playing() and _quiet() and _lumi_m(stand.global_position) < HEAR_M:
			_chime([now], -16.0 if now == figures().size() - 1 else -10.0)  # the moon comes round softly


func _show_over() -> bool:
	return _show == null or not _show.is_valid() or not _show.is_running()


## Its whole tune is on: the music is hushed until its end, so no other chime may cut it short.
func _playing() -> bool:
	return _hushed and _tune != null and _tune.is_running()


## Puts the clock and the missing figures into the street. False: not now, or no room at this base.
func _raise() -> bool:
	var at: Variant = _saved(peek().get("at"))
	if at == null:
		if _looked or _town_building():
			return false
		_looked = true
		var a: Array = _plan_clock()
		print("[clock] %s" % ("stands at %s" % str(a) if not a.is_empty() else "no room for it"))
		if a.is_empty():
			return false
		state()["at"] = a
		at = _saved(a)
	var xf: Transform3D = at
	if _lumi_m(to_global(xf.origin)) < (1.3 if peek().get("told", false) else 9.0):
		return false  # nothing solid is put down on him, also not when a save loads him here
	finish()  # a save with every figure back and no more to come
	stand = Node3D.new()
	stand.name = "Stand"
	add_child(stand)
	stand.transform = xf
	_dress(done())
	if not done():
		_lay_out()
	_vane = _vane_to()
	_block(true)
	var ia := world.get("interactables") as Interactables
	if ia:
		var e: Dictionary = ia.register(stand, float(cfg().get("use_m", 3.4)), prompt, use, func() -> bool: return visible and _show_over() and not _playing())
		e["low"] = true  # never takes E from a thing of the job
	return true


func _town_building() -> bool:
	var sites := OrbitSites.of(world)
	if sites == null or sites.sm == null:
		return false
	var p: SitePrefab = sites.sm.prefab(hub_index)
	return p == null or not p.is_built


## The clock's model, asleep or awake, with the figures that are back.
func _dress(awake: bool) -> void:
	var old := stand.get_node_or_null("Clock")
	if old:
		stand.remove_child(old)
		old.queue_free()
	var c := TownClockProps.clock(awake)
	stand.add_child(c)
	for id: String in back():
		_seat(id)
	for g: Node in c.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).visibility_range_end = 170.0 if str(g.name) in FAR_PARTS else 60.0  # few draws from afar
	_awake = awake
	_sweep = 1.0
	_hands(_time() if awake else STOPPED)
	if awake:
		_part = part_at(_time())
		_turn = _turn_to()
		_bit("Turn").rotation.y = _turn


## A part of the model by its path.
func _bit(path: String) -> Node3D:
	return stand.get_node("Clock/" + path) as Node3D


## Figure `id` at its own place on the stage, looking outwards.
func _seat(id: String) -> Node3D:
	var k: int = index_of(id)
	var n := TownClockProps.figure(id)
	_bit("Turn").add_child(n)
	n.position = TownClockProps.slot_at(k) + Vector3(0, 0.02, 0)
	n.rotation.y = TAU * k / TownClockProps.SLOTS
	n.scale = Vector3.ONE * 1.15
	return n


## Robots drive round it.
func _block(on: bool) -> void:
	var so := world.get("orbit") as SliceOrbit if is_instance_valid(world) else null
	var crew: SphereCrew = so.crews.crew if so and so.crews else null
	if crew == null or on == _blocked:
		return
	_blocked = on
	crew.set_obstacles(FLAG, [[crew.surface.up_at(stand.global_position), FOOT_CLEAR]] if on else [], false)


# --- Where ---------------------------------------------------------------------------------------

## A saved place as a transform in the base's metres, standing upright; null when there is none.
func _saved(v: Variant) -> Variant:
	if not v is Array or (v as Array).size() < 4:
		return null
	var p := Vector3(float(v[0]), float(v[1]), float(v[2]))
	var up: Vector3 = (global_basis.inverse() * to_global(p).normalized()).normalized()
	return Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, float(v[3])), p)


func _dir(q: Vector3) -> Vector3:
	return to_global(Vector3(q.x, 0, q.z)).normalized()


## A place on the ground under `q`, as it is saved.
func _entry(q: Vector3, yaw: float) -> Array:
	var g: Vector3 = to_local(_field().terrain.ground(_dir(q)))
	return [snappedf(g.x, 0.001), snappedf(g.y, 0.001), snappedf(g.z, 0.001), snappedf(yaw, 0.001)]


func _survey() -> Survey:
	var s := Survey.new()
	s.reach = TargetReach.for_field(_field(), get_world_3d().direct_space_state)
	var sites := OrbitSites.of(world)
	var p: SitePrefab = sites.sm.prefab(hub_index) if sites and sites.sm else null
	for c: Node in p.content.get_children() if p and p.content else []:
		if c is VerdanceSite:
			s.town = c as VerdanceSite
			s.solid.append_array(s.town.footprints())
			s.solid.append_array(s.town.prop_rects())
	s.solid.append(Museum.ground("verdance"))
	for key: String in ["spot", "line"]:  # this town's party and its washing line, up already or still to come
		var party: Variant = _saved(TownEvenings.peek(hub_index).get(key))
		if party != null:
			s.solid.append(_round((party as Transform3D).origin, 4.5))
	var races := world.get_node_or_null("Races") as Races
	for def: Dictionary in races.defs if races else []:  # the start boards, also of a race that is not offered yet
		s.solid.append(_round(to_local(races.board_xf(def).origin), 6.0))
	if get_parent() is HubFrame:
		s.decor = (get_parent() as HubFrame).node("Decor") as Decor
	var ia := world.get("interactables") as Interactables
	for e: Dictionary in ia._items if ia else []:  # whatever Lumi can already use keeps its own room and its E
		var n: Variant = e["node"]
		if is_instance_valid(n) and (n as Node3D).is_inside_tree():
			s.use(to_local((n as Node3D).global_position))
	for lm: Dictionary in _field().landmarks:
		s.use(to_local(lm["pos"]))
	return s


func _round(p: Vector3, m: float) -> Rect2:
	return Rect2(p.x - m, p.z - m, m * 2.0, m * 2.0)


## Open land, off the yard, clear of houses, of the Museum's ground, of the race courses and of everything
## Lumi can use.
func _open_ground(q: Vector3, s: Survey, room: float, apart: float) -> bool:
	var at := Vector2(q.x, q.z)
	for r: Rect2 in s.solid:
		if r.grow(room).has_point(at):
			return false
	for u: Vector2 in s.used:
		if u.distance_to(at) < apart:
			return false
	var f := _field()
	var d := _dir(q)
	var g: Vector3 = f.terrain.ground(d)
	var c: int = f.hex_at(g)
	if c < 0 or f.is_water(c) or f.hex_hub[c] != 0 or f.ground_height(c, g) > 0.05:
		return false
	if f.keep_out.is_valid() and bool(f.keep_out.call(d)):
		return false
	if s.decor and s.decor._near_anchor(q):
		return false
	return s.reach.is_free(d) and not (TrashPileView.keep_free.is_valid() and bool(TrashPileView.keep_free.call(g, room)))


## The nearest pavement to the pad with room for the clock, its face to the pad; else any ground beside
## the road. [x, y, z, yaw], or [] when there is none.
func _plan_clock() -> Array:
	var s := _survey()
	var c: Dictionary = cfg()["clock"]
	for walk_only: bool in [true, false]:
		var r: float = float(c["from_m"])
		while r <= float(c["to_m"]):
			var n: int = int(TAU * r / 1.2)
			for k: int in n:
				var out := Vector3.BACK.rotated(Vector3.UP, TAU * k / n)
				var q := out * r
				if s.town and not _beside_road(q, s.town, walk_only):
					continue
				if not _open_ground(q, s, 0.8, 3.6) or _crowded(q, out, s.reach):
					continue
				if s.reach.escapes(_dir(q - out * 2.2)):  # Lumi has to get to its front
					return _entry(q, atan2(-q.x, -q.z))
			r += 1.0
	return []


## Something solid stands where the clock's foot would come.
func _crowded(q: Vector3, out: Vector3, reach: TargetReach) -> bool:
	var side := out.cross(Vector3.UP)
	for o: Vector3 in [out, -out, side, -side]:
		if reach._solid(_dir(q + o * FOOT_CLEAR)):
			return true
	return false


## On the inner side of the kerb: robots and Lumi keep the whole road.
func _beside_road(q: Vector3, town: VerdanceSite, walk_only: bool) -> bool:
	var what: int = town.layout.surface_at(q.x, q.z)
	if what != CityLayout.Surface.SIDEWALK and (walk_only or what != CityLayout.Surface.LOT):
		return false
	var at := Vector2(q.x, q.z)
	var off: Vector2 = (at - Vector2(town.layout.block_key_at(q.x, q.z)) * CityLayout.PITCH).abs()
	if maxf(off.x, off.y) > (CityLayout.PITCH - CityLayout.ROAD_W) * 0.5 - 0.85:
		return false
	return not town._lane_blocks(at, 1.4) and (town.furniture == null or town.furniture._clear_of(at, 1.8))


## Lays the missing figures into the streets: where they lay before, else at a new place each.
func _lay_out() -> void:
	var spots: Dictionary = peek()["spots"] if peek().get("spots") is Dictionary else {}
	var s := _survey()
	s.use(stand.position)
	for id: String in missing():
		var at: Variant = _saved(spots.get(id))
		if at == null or _built_over(to_global((at as Transform3D).origin), s.reach):
			spots[id] = _plan_figure(index_of(id), s)
			at = _saved(spots[id])
		s.use((at as Transform3D).origin)
		_lay(id, at)
	state()["spots"] = spots
	print("[clock] missing: %s" % str(placed.map(func(e: Dictionary) -> String:
		return "%s %.0f m" % [e["id"], (e["node"] as Node3D).position.distance_to(stand.position)])))


## Something stands on a figure's place now. Trash does not count: it goes, and the figure waits under it.
func _built_over(p: Vector3, reach: TargetReach) -> bool:
	return _field().is_clean(_field().hex_at(p)) and reach.reach(p) != ""


## A place in the streets, on the clock's side of the river. Farther out when there is no room, and in
## front of the clock when there is none at all: the four can always be found.
func _plan_figure(k: int, s: Survey) -> Array:
	var d: Dictionary = figures()[k]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_field().seed_value, FLAG, str(d["id"])])
	var from: float = float(d["ring"][0])
	var to: float = float(d["ring"][1])
	for go: int in 4:
		for i: int in 80:
			var q: Vector3 = stand.position + Vector3.BACK.rotated(Vector3.UP, rng.randf() * TAU) * lerpf(from, to, rng.randf())
			q.y = 0.0
			if q.length() < 16.0:
				continue
			if go < 2 and s.town and s.town.layout.surface_at(q.x, q.z) == CityLayout.Surface.ROAD:
				continue
			if _open_ground(q, s, 0.5, 9.0 if go < 3 else 4.0) and _dry_way(q) and s.reach.escapes(_dir(q)):
				return _entry(q, rng.randf() * TAU)
		from = maxf(7.0, from * 0.7)
		to = minf(to * 1.35, 130.0)
	print("[clock] no room for %s: it lies by the clock" % d["id"])
	return _entry(stand.transform * Vector3((k - 1.5) * 0.8, 0, 2.4), 0.0)


## No water between the clock and `q`.
func _dry_way(q: Vector3) -> bool:
	var f := _field()
	var n: int = ceili(q.distance_to(stand.position) / 4.0)
	for i: int in range(1, n):
		if f.is_water(f.hex_at(f.terrain.ground(_dir(stand.position.lerp(q, float(i) / n))))):
			return false
	return true


## How high the pavement lies over the globe's ground there (0: bare ground).
func _step_up(p: Vector3) -> float:
	var up: Vector3 = p.normalized()
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + up * 0.5, p, PhysLayers.WORLD))
	return ((hit["position"] as Vector3) - p).dot(up) if not hit.is_empty() else 0.0


func _lay(id: String, at: Transform3D) -> void:
	var n := TownClockProps.figure(id)
	add_child(n)
	n.transform = at.translated_local(Vector3(0, _step_up(to_global(at.origin)), 0)).scaled_local(Vector3.ONE * FIGURE_SCALE)
	var hex: int = _field().hex_at(n.global_position)
	n.visible = _field().is_clean(hex)
	var g := _make_glint()
	n.add_child(g)
	var e: Dictionary = {"id": id, "node": n, "glint": g, "hex": hex, "phase": GLINT_S * placed.size() / 4.0, "taken": false}
	placed.append(e)
	var ia := world.get("interactables") as Interactables
	if ia:
		ia.register(n, float(cfg().get("pick_m", 2.6)), func() -> String: return "E   " + tr(str(figures()[index_of(id)]["prompt"])), pick.bind(e),
			func() -> bool: return n.visible and visible and not bool(e["taken"]))


func _make_glint() -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(0.52, 0.52)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.albedo_texture = Treasures._glint_tex()
	var g := EggProps.mesh(q, m, Vector3(0, TownClockProps.FIGURE_H * 0.7, 0))
	g.name = "Glint"
	g.visible = false
	return g


# --- Using it ------------------------------------------------------------------------------------

## E by a figure: the beam lifts it into the hopper. It is kept at once, not when it arrives.
func pick(e: Dictionary) -> void:
	var id: String = e["id"]
	if e["taken"] or not take(id):
		return
	e["taken"] = true
	var n: Node3D = e["node"]
	(e["glint"] as Node3D).visible = false
	var ia := world.get("interactables") as Interactables
	if ia:
		ia.unregister(n)
	print("[clock] found %s, %d still missing" % [id, missing().size()])
	var lumi := _lumi()
	var model: Node = lumi.get("model") if lumi else null
	if model and model.has_method("beam_at"):
		model.call("beam_at", n.global_position, false)
	Treasures._sfx("find", 1.0, -6.0, "servo", 1.4, -12.0)
	var from: Vector3 = n.global_position
	var big: Vector3 = n.scale
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		var to: Vector3 = lumi.global_position + OrbitUp.up(lumi.global_position) * 0.7 if is_instance_valid(lumi) else from
		n.global_position = from.lerp(to, k * k) + OrbitUp.up(from) * sin(k * PI) * 0.5
		n.scale = big * lerpf(1.0, 0.15, k * k), 0.0, 1.0, LIFT_S)
	tw.tween_callback(func() -> void:
		if is_instance_valid(model) and model.has_method("beam_at"):
			model.call("beam_at", null)
		placed.erase(e)
		n.queue_free()
		EventBus.toast.emit(tr(str(figures()[index_of(id)]["text"])), "story"))


func prompt() -> String:
	if done():
		return "E   " + tr(_say("listen", "prompt"))
	var c := carried()
	if c.is_empty():
		return "E   " + tr(_say("look", "prompt"))
	return "E   " + tr(str(figures()[index_of(c[0])]["final_prompt"]))


## E at the clock: put a figure back, else ask the rooster; once it runs, its tune.
func use() -> void:
	if done():
		if not _playing():
			_whole_tune()
			EventBus.toast.emit(tr(str(figures()[part_at(_time())]["caption"])), "info")
		return
	var id := put_back()
	if id == "":
		_point()
		return
	var n := _seat(id)
	print("[clock] %s is back, %d of %d" % [id, back().size(), figures().size()])
	if not Settings.reduced_motion:
		var full: Vector3 = n.scale
		n.scale = full * 0.05
		n.create_tween().tween_property(n, "scale", full, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Audio.play_at("clunk", stand.global_position, 1.2, -10.0)
	_chime([index_of(id)], -8.0)
	var at: Vector3 = stand.to_global(Vector3(0, TownClockProps.STAGE_Y + 0.9, 0.7))
	if not finish():
		Vfx.float_text(at, "%d / %d" % [back().size(), figures().size()], Color(1.0, 0.88, 0.62), 1.0, 0.8)
		return
	Vfx.float_text(at, L10nFmt.reward(Currencies.CUBES, int(cfg().get("cubes", 0))), Color(1.0, 0.88, 0.62), 1.0, 0.8)
	_show = create_tween()
	_show.tween_interval(1.9)  # the last figure's own notes first
	_show.tween_callback(_wake)
	_show.tween_interval(7.4)
	_show.tween_callback(func() -> void: EventBus.toast.emit(tr(_say("runs", "toast")), "story"))


## The rooster shows the way to the nearest figure that is missing.
func _point() -> void:
	var e := _nearest()
	if e.is_empty():
		return
	var n: Node3D = e["node"]
	var m: int = maxi(5, roundi(OrbitUp.ground_dist(stand.global_position, n.global_position) / 5.0) * 5)
	var line: String = tr(str(figures()[index_of(str(e["id"]))]["hint"])) % m
	if not n.visible:
		line += " " + tr(_say("under"))
	StorySfx.ensure()
	_strike(LOW_NOTE, -12.0)
	EventBus.toast.emit(line, "info")  # an answer to E: a "hint" can wait 20 s for the last one
	Vfx.pillar(n.global_position, Treasures.AMBER, 9.0, 4.0)


## The figure lying nearest to the clock, {} when none is left.
func _nearest() -> Dictionary:
	var best: Dictionary = {}
	var best_m: float = INF
	for e: Dictionary in placed:
		var m: float = (e["node"] as Node3D).position.distance_to(stand.position)
		if not e["taken"] and m < best_m:
			best_m = m
			best = e
	return best


## All four are back: fresh paint, light in its faces, and the hands go to the time it is.
func _wake() -> void:
	_dress(true)
	_sweep = 0.0
	print("[clock] it runs")
	if not Settings.reduced_motion:
		_turn += PI  # the stage goes half round to whose turn it is
		var c := stand.get_node("Clock") as Node3D
		c.scale = Vector3(1.04, 0.94, 1.04)
		c.create_tween().tween_property(c, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Vfx.burst("dust", stand.global_position + OrbitUp.up(stand.global_position) * 0.3, FxPalette.dust(0.4), 0.8)
	_whole_tune()
	_juno_says(_say("done"))


# --- Its sound -----------------------------------------------------------------------------------

func _whole_tune() -> void:
	_hush(true)
	_chime(range(figures().size()), -4.0)
	_tune.tween_interval(1.2)
	_tune.tween_callback(_hush.bind(false))


## The notes of these figures one after another, from the clock.
func _chime(who: Array, db: float) -> void:
	StorySfx.ensure()
	if _tune and _tune.is_valid():
		_tune.kill()
	_tune = create_tween()
	for k: int in who:
		for n: Array in figures()[k]["notes"]:
			_tune.tween_callback(_strike.bind(LOW_NOTE * pow(2.0, float(n[0]) / 12.0), db))
			_tune.tween_interval(float(n[1]) * float(cfg()["beat_s"]))


func _strike(pitch: float, db: float) -> void:
	_swing = 0.0
	Audio.play_at("tine", stand.global_position, pitch, db, 0.0, "", 9.0, HEAR_M)


func _hush(on: bool) -> void:
	if on == _hushed:
		return
	_hushed = on
	if on:
		Audio.hush_music(FLAG)
	else:
		Audio.unhush_music(FLAG)


# --- What moves ----------------------------------------------------------------------------------

func _hands(t: float) -> void:
	for f: String in FACES:
		_bit(f + "/Hour").rotation.z = -TAU * fmod(t * 2.0, 1.0)
		_bit(f + "/Minute").rotation.z = -TAU * fmod(t * 24.0, 1.0)


func _turn_to() -> float:
	return -TAU * _part / TownClockProps.SLOTS


func _animate(delta: float) -> void:
	var calm: bool = Settings.reduced_motion
	if _awake:
		var t: float = _time()
		if _sweep < 1.0:
			_sweep = minf(1.0, _sweep + (1.0 if calm else delta / SWEEP_S))
			t = STOPPED + fposmod(t - STOPPED, 0.5) * smoothstep(0.0, 1.0, _sweep)  # forwards, less than once round the dial
		_hands(t)
		_turn = rotate_toward(_turn, _turn_to(), delta * 0.9)
		_bit("Turn").rotation.y = _turn
	_swing += delta
	_bit("Bell").rotation.z = sin(_swing * 8.0) * exp(-_swing * 1.6) * (0.08 if calm else 0.34)
	_vane = rotate_toward(_vane, _vane_to(), delta * 1.6)
	_bit("Vane").rotation.y = _vane + (0.0 if calm else sin(_t * 1.7) * 0.035)


## Where the rooster looks, in the clock's own frame: to the nearest missing figure, to Lumi when he
## has the last of them, and with the wind once the clock runs.
func _vane_to() -> float:
	if _awake:
		return sin(_t * 0.11) * 0.9 + 0.6 * sin(_t * 0.043)
	var e := _nearest()
	var to: Node3D = _lumi() if e.is_empty() else e["node"]
	if to == null:
		return 0.0
	var at: Vector3 = stand.to_local(to.global_position)
	return atan2(at.x, at.z)


## A figure in the open catches the light now and then. One under the trash rings very softly.
func _glint(delta: float) -> void:
	_tinkle -= delta
	for e: Dictionary in placed:
		if e["taken"]:
			continue
		var n: Node3D = e["node"]
		var m: float = _lumi_m(n.global_position)
		var k: float = fmod(_t + float(e["phase"]), GLINT_S) / 1.6
		var a: float = sin(k * PI) if k < 1.0 and n.visible and m < float(cfg().get("glint_m", 28.0)) else 0.0
		var g: MeshInstance3D = e["glint"]
		g.visible = a > 0.01
		(g.material_override as StandardMaterial3D).albedo_color = Color(Treasures.AMBER, a * 0.85)
		if not n.visible and m < 9.0 and _tinkle <= 0.0 and _quiet():
			_tinkle = 7.0
			StorySfx.ensure()
			Audio.play_at("tine", n.global_position, 2.0, -20.0, 0.0, "", 9.0, 20.0)


# --- Saying things -------------------------------------------------------------------------------

## No film, screen, flight, race, event or lesson has the player.
func _quiet() -> bool:
	if StoryScene.busy(world) or Races.running(world):
		return false
	var b := world.get_node_or_null("Banter") as Banter
	return b == null or b.scene_free()


## And nobody is talking or has something to say: right after the ending the story goes first.
func _may_speak() -> bool:
	var home := HomewardDirector.of(world)
	if not _quiet() or (home and not home._calm()):
		return false
	var bar := Subtitles.current
	return not Settings.subtitles_enabled or not is_instance_valid(bar) or (not Subtitles.chat_up and bar.story_toast_ready())


func _juno_says(line: String) -> void:
	var d := GlimDirector.of(world)
	if d and is_instance_valid(d.bot) and not d.bot.broken:
		Subtitles.say(tr(line), "glim")
		if not Settings.reduced_motion:
			d.bot.celebrate(1.5)
	else:
		EventBus.toast.emit(tr(line), "info")


# --- Dev -----------------------------------------------------------------------------------------

func _dev_stage() -> void:
	while world.get("building") or Loader.active or OrbitSites.of(world) == null:
		await get_tree().process_frame
	await DevHooks.wait_wall_for(3.0)
	if world.get("tutorial") is Tutorial and not (world.get("tutorial") as Tutorial).done():
		(world.get("tutorial") as Tutorial).skip()
	for i: int in int(DevHooks.get_f("town-clock", 0.0)):
		if not missing().is_empty():
			take(missing()[0])
	tick()
	if stand == null:
		return
	var xf: Transform3D = stand.global_transform
	var lumi := _lumi() as Patch
	lumi.place_on_sphere(_field().terrain.ground((xf * Vector3(0.3, 0, 2.6)).normalized()), -xf.basis.z)
	var cam: SphereCam = (world.get("orbit") as SliceOrbit).cam
	var a: PackedStringArray = DevHooks.get_s("town-clock-cam", "5.5,-0.12").split(",")
	var up: Vector3 = xf.basis.y.normalized()
	var behind: Vector3 = xf.basis.z.rotated(up, 0.25)
	cam.frame = Basis(up.cross(behind).normalized(), up, behind)
	cam.distance = float(a[0])
	if a.size() > 1:
		cam.pitch = float(a[1])
	cam.snap()
	if not DevHooks.has("town-clock-use"):
		return
	var ia := world.get("interactables") as Interactables
	for i: int in maxi(1, carried().size()):
		await DevHooks.wait_wall_for(DevHooks.get_f("town-clock-use", 3.0))
		print("[clock] dev: prompt '%s'" % ia.prompt(lumi.global_position))
		ia.try_use(lumi.global_position)

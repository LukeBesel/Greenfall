class_name AnvilFun
extends Node3D
## Anvil's small surprises: things to find, machines that answer, life at the restored bases and
## what there is to do late, when the crews do most of the cleaning. Added to the world by
## planet/planets/anvil/hooks.gd. Each surprise is a part of its own (PARTS, planet/planets/anvil/
## fun/<name>.gd, extends fun_part.gd); this node tells them where Lumi is and what just happened,
## lays out their spots, and lets one of them speak at a time.
##
## Nothing here is needed for the story, nothing is timed, and nothing is lost by walking on.
## Saved in GameState.flags["anvil_fun"]: {<part>: {..}, "spots": {"<site>/<key>": [x, y, z, hex]}}.
## Dev: --fun-play=PART walks one part on its own (fun_play.gd).

const FLAG: String = "anvil_fun"
const DIR: String = "res://planet/planets/anvil/fun/"
## In the order they are asked for a word: the first wins when two have something to say.
const PARTS: Array[String] = ["clock", "machines_a", "machines_b", "counter", "awards", "bowling", "favours"]
## Finished but not in the game yet (docs/planets/ANVIL_FUN.md). Only --fun-play=NAME starts one.
const PARKED: Array[String] = ["finds", "gardens", "life", "events", "spotless"]
const POLL_S: float = 0.4
const ROOM_M: float = 3.5
const GAP_M: float = 11.0  # between two of these spots
## Between two remarks nobody asked for. What Lumi himself sets off with E may answer at once.
const TALK_GAP_S: float = 40.0

const BallRun := preload("res://planet/planets/anvil/ball_run.gd")

static var _files: Dictionary = {}

var world: Node
var purpose: HubPurpose
## The base Lumi is at with everything standing (-1: under way, or still being built).
var site: int = -1
var parts: Dictionary = {}  # name -> its node

var _wait: float = 0.0
var _talk_t: float = 0.0
var _share: float = -1.0
var _finding: bool = false


static func attach(p_world: Node) -> AnvilFun:
	var fun := AnvilFun.new()
	fun.name = "AnvilFun"
	fun.world = p_world
	p_world.add_child(fun)
	if DevHooks.has("fun-play"):
		p_world.add_child((load(DIR + "fun_play.gd") as GDScript).new())
	return fun


static func of(p_world: Node) -> AnvilFun:
	return p_world.get_node_or_null("AnvilFun") as AnvilFun if p_world else null


## data/planets/anvil/fun/<name>.json, read once.
static func data(part: String) -> Dictionary:
	if not _files.has(part):
		var path: String = "res://data/planets/anvil/fun/%s.json" % part
		_files[part] = Economy.read_json(path) if FileAccess.file_exists(path) else {}
	return _files[part]


## What a part keeps in the save. Numbers come back from a load as floats.
static func state(part: String) -> Dictionary:
	if not GameState.flags.get(FLAG) is Dictionary:
		GameState.flags[FLAG] = {}
	var all: Dictionary = GameState.flags[FLAG]
	if not all.get(part) is Dictionary:
		all[part] = {}
	return all[part]


func _ready() -> void:
	add_to_group(&"surprise")  # the game's own list of them, where it is there (systems/marks/surprises.gd): one at a time
	var asked: PackedStringArray = DevHooks.get_s("fun-play", "").split(",", false)
	for part: String in PARTS + PARKED.filter(func(p: String) -> bool: return p in asked):
		if not ResourceLoader.exists(DIR + part + ".gd"):
			continue
		# A part that doesn't compile is left out, so that it can't take the others down with it.
		var script: GDScript = load(DIR + part + ".gd") as GDScript
		if script == null or not script.can_instantiate():
			push_error("AnvilFun: %s.gd could not be loaded" % part)
			continue
		var node: FunPart = script.new()
		node.name = part.to_pascal_case()
		node.fun = self
		node.world = world
		parts[part] = node
		add_child(node)


func _process(delta: float) -> void:
	_talk_t = maxf(0.0, _talk_t - delta)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait += POLL_S
	if _wait <= 0.0:
		_wait = POLL_S
	if Loader.active:
		return
	if not is_instance_valid(purpose):
		var sites: OrbitSites = OrbitSites.of(world)
		if sites == null or sites.purpose == null or world.get("interactables") == null:
			return
		purpose = sites.purpose
		purpose.woke.connect(func(i: int) -> void: _tell(&"on_woke", [i]))
	_follow()
	if site >= 0:
		var now: float = share(site)
		if now != _share:
			_share = now
			_tell(&"on_share", [site, now])
	if free_to_play():
		_tell(&"tick", [POLL_S])


func _follow() -> void:
	var now: int = purpose.site
	if now != site and site >= 0:
		var old: int = site
		site = -1
		_share = -1.0
		for part: FunPart in parts.values():
			part.on_leave(old)
			part.drop_kept()
	if now >= 0 and site < 0 and purpose.sm.prefab(now) != null and not purpose.landmark(now).is_empty():
		site = now
		_tell(&"on_arrive", [now])


func _tell(what: StringName, with: Array) -> void:
	for part: FunPart in parts.values():
		part.callv(what, with)


# --- Where things are ---------------------------------------------------------------------------

func field() -> SphereField:
	return world.get("field") as SphereField


func lumi() -> Patch:
	return world.get("patch") as Patch


func crew() -> SphereCrew:
	var fleet: SphereFleet = world.get("fleet") as SphereFleet
	return fleet.crew if fleet else null


func pad(i: int) -> Vector3:
	return purpose.sm.pad_xf(i).origin


## {pos, top, up} of the base's landmark ({} while it is not built).
func landmark(i: int) -> Dictionary:
	return purpose.landmark(i)


## data/planets/anvil/planet.json's entry of a base: id, name, order, ..
func base(i: int) -> Dictionary:
	return HubPlan.entry("anvil", i)


## The home base counts as awake from the start.
func awake(i: int) -> bool:
	return i == 0 or HubPlan.woken(i)


## How much of a base's land is clean, 0..1.
func share(i: int) -> float:
	return purpose.sm.region_clean(i)


## Upright at the point, its +Z toward the other point.
static func stand(at: Vector3, toward: Vector3) -> Transform3D:
	var up: Vector3 = at.normalized()
	var ahead: Vector3 = (toward - at).slide(up)
	if ahead.length() < 0.1:
		ahead = SphereGrid.frame(up).z
	ahead = ahead.normalized()
	return Transform3D(Basis(up.cross(ahead).normalized(), up, ahead), at)


## A free point Lumi can walk to on a base's land, the same one in every later visit. want:
##   near, far   metres from the pad (default 18 and 80)
##   by, by_m    a point it must be within by_m metres of (default none)
##   clean       true: only a hex that is clean already; false: only one still dirty; missing: any
## Returns {pos: Vector3, hex: int}, or {} when there is none or Lumi flew on. Await it.
func find_spot(i: int, key: String, want: Dictionary = {}) -> Dictionary:
	var kept: Dictionary = state("spots")
	var id: String = "%d/%s" % [i, key]
	if not kept.get(id) is Array:
		while _finding:  # one search at a time: they must see each other's spots
			await get_tree().process_frame
		_finding = true
		var found: Array = await _search(i, want)
		_finding = false
		if found.is_empty():
			return {}
		kept[id] = found
	var v: Array = kept[id]
	return {"pos": Vector3(v[0], v[1], v[2]), "hex": int(v[3])}


func _search(i: int, want: Dictionary) -> Array:
	var land: SphereField = field()
	var cells: SphereCells = purpose.sm.cells
	var from: Vector3 = pad(i)
	var taken: Array[Vector3] = _taken(i)
	var hexes: Dictionary = {}
	var posts: Outposts = world.get("outposts") as Outposts
	if posts != null and posts.hub_index == i:
		for s: Dictionary in posts.spots:
			hexes[int(s["hex"])] = true
	var open: Array[int] = []
	for c: int in purpose.sm.regions[i]:
		if hexes.has(c) or land.is_water(c) or cells.has_flag(c, SphereCells.F_HUB) or land.hex_hub[c] != 0:
			continue
		var at: Vector3 = land.hex_center(c)
		var away: float = at.distance_to(from)
		if away < float(want.get("near", 18.0)) or away > float(want.get("far", 80.0)):
			continue
		if want.has("by") and at.distance_to(want["by"]) > float(want.get("by_m", 20.0)):
			continue
		if want.has("clean") and land.is_clean(c) != bool(want["clean"]):
			continue
		if taken.all(func(t: Vector3) -> bool: return t.distance_to(at) >= GAP_M):
			open.append(c)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%d/%s" % [i, taken.size(), str(want.get("near", 18.0))])
	var reach: TargetReach = TargetReach.for_field(land)
	for tries: int in 40:
		if open.is_empty():
			break
		var k: int = rng.randi() % open.size()
		var c: int = open[k]
		open.remove_at(k)
		var at: Vector3 = land.terrain.ground(land.hex_center(c).normalized())
		if on_a_course(at):
			continue
		await get_tree().process_frame  # a reach test floods the ground round it: one a frame
		if not is_instance_valid(land) or not is_instance_valid(purpose) or purpose.site != i:
			return []
		if reach.reach(at) == "":
			return [at.x, at.y, at.z, c]
	return []


## Whether a race runs through here (planet/races/): nothing may stand in its way.
static func on_a_course(at: Vector3, room_m: float = 2.0) -> bool:
	return TrashPileView.keep_free.is_valid() and bool(TrashPileView.keep_free.call(at, room_m))


## Spots nothing new may stand on: this node's own at the base, those of the base's job, the old TV, and at
## Furnace Row the ball run and its lost ball.
func _taken(i: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var tv: int = int(VisionTvs.saved_spot(i).get("hex", -1))
	if tv >= 0:
		out.append(field().terrain.ground(field().hex_center(tv).normalized()))
	var run: Variant = GameState.flags.get(BallRun.STATE)
	if i == BallRun.SITE and run is Dictionary:
		for key: String in ["at", "spot"]:
			var v: Variant = (run as Dictionary).get(key)
			if v is Array and (v as Array).size() >= 4:
				out.append(Vector3(v[0], v[1], v[2]))
	var kept: Dictionary = state("spots")
	for id: String in kept:
		if id.begins_with("%d/" % i):
			out.append(Vector3(kept[id][0], kept[id][1], kept[id][2]))
	for step: Dictionary in HubPlan.chain("anvil", i):
		if step["do"] == "job":
			for v: Array in HubPlan.job_peek(i, str(step["id"])).get("spots", []):
				out.append(Vector3(v[0], v[1], v[2]))
	return out


## No heap within a few metres: Lumi must be able to walk up to it.
func make_room(at: Vector3, room_m: float = ROOM_M) -> void:
	var changed: PackedInt32Array = field().clear_piles_near(at, room_m)
	var view: Object = world.get("view")
	if view != null and view.has_method("piles_changed"):
		for c: int in changed:
			view.call("piles_changed", c)


# --- When, and who speaks -----------------------------------------------------------------------

## Something of ours is moving that Lumi should be let look at (nobody else starts anything meanwhile).
func surprise_on() -> bool:
	return parts.values().any(func(part: FunPart) -> bool: return part.showing())


## Play is free: no screen, film, flight or race has the player, and no world event is on.
func free_to_play() -> bool:
	if world == null or Loader.active or purpose == null or StoryScene.busy(world) or Races.running(world):
		return false
	var him: Patch = lumi()
	if him == null or him.cine_hold or world.get("launching") == true:
		return false
	if world.has_method("any_screen_open") and world.any_screen_open():
		return false
	var sites: OrbitSites = OrbitSites.of(world)
	if sites.hop and sites.hop.flying:
		return false
	var events: WorldEvents = world.get("events") as WorldEvents
	return events == null or events.active.is_empty()


## Whether something nobody asked for may say a word now: by the game's own rule for that (Banter),
## which also waits for WREN, for Juno's own moments and for a lesson.
func may_talk() -> bool:
	var bar: Subtitles = Subtitles.current
	var banter: Banter = _banter()
	return _talk_t <= 0.0 and free_to_play() and banter != null and banter.hands_free() \
			and is_instance_valid(bar) and bar.story_toast_ready() and not Subtitles.chat_up


func _banter() -> Banter:
	return world.get_node_or_null("Banter") as Banter


## One line on the message bar. unasked: only when nobody is speaking; false when it had to wait.
func say(text: String, unasked: bool = false) -> bool:
	if unasked and not may_talk():
		return false
	_talk_t = TALK_GAP_S
	EventBus.toast.emit(text, "story")
	return true


## A thought of Lumi's or a word of Juno's over their heads: [{"lumi": ".."}, {"juno": ".."}], in
## English (tr() is done for you). False when they are not free to chat.
func chat(beats: Array) -> bool:
	if not Glim.is_found():
		beats = beats.filter(func(b: Dictionary) -> bool: return b.has("lumi"))
	if beats.is_empty() or not may_talk() or not _banter().aside({"id": "anvil_fun", "beats": beats}):
		return false
	_talk_t = TALK_GAP_S
	return true


## Opens a paper to read (ui/document_view.gd): {kind, header, title, body}, texts in English.
func read(paper: Dictionary) -> void:
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	if viewer == null or viewer.is_open:
		return
	var orbit: Node = world.get("orbit") as Node
	if orbit != null and orbit.has_method("set_input"):
		orbit.call("set_input", false)
	Audio.play("sweep", 1.3, -4.0)
	viewer.show_doc(paper)

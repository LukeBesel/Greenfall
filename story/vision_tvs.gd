class_name VisionTvs
extends Node3D
## Rare old TVs that still hold a moment of a planet's past: one in the dirty land of each of five
## towns on the way to Verdance's ending (data/visions.json), and of a few bases of each later planet
## (data/planets/<id>/visions.json: the same keys, over the shared ones). A flicker and soft static
## give one away. Verdance's are shuffled by the seed; a later planet's slot names its "vision", so
## that its set shows the very place it stands in, as it once was.
## Lumi tunes it in, a vision plays (story/vision_player.gd), and it is kept in the Codex.
## Never needed for progress. Hosted per town by the hub frame (planet/orbit/hub_frame.gd), like
## the treasures: the spot is chosen on the first visit from the save's seed and saved
## (flags.vision_spots), so nothing that gets cleaned moves it, and an old save gets its TVs the
## next time Lumi reaches the town. The set is a prop of its own, not junk: robots clean round it.

const PATH: String = "res://data/visions.json"
const MODEL: String = "res://assets/junk/vision/vision.res"
const CABINET: String = "res://assets/junk/vision/vision.tres"
const PICTURE: int = 1  # its glass: the surface each set wears its own copy of
const HOST_KEY: String = "VisionTv"
## Room kept round the set: other finds, and trash heaps.
const APART_M: float = 9.0
const TRIES: int = 400

static var _cfg: Dictionary = {}

var world: Node
var hub_index: int = 0
var frame_cells := PackedInt32Array()
var tv: Node3D
var vision_id: String = ""
var _glass: MeshInstance3D
var _snow: StandardMaterial3D  # this set's picture while it is on
var _light: OmniLight3D
var _hiss: AudioStreamPlayer3D
var _warm_refs: Array[Resource] = []
var _warm_paths: PackedStringArray = PackedStringArray()
var _t: float = 0.0


# --- Data (no world needed) ---------------------------------------------------------------------

static func cfg() -> Dictionary:
	if _cfg.is_empty():
		var all: Dictionary = Economy.read_json(PATH)
		var first: String = str(Homeward.planet_def(0).get("id", "verdance"))
		var by: Dictionary = {first: {"slots": all.get("slots", []), "visions": all.get("visions", [])}}
		for k: int in range(1, Homeward.planets().size()):
			var pid: String = str(Homeward.planet_def(k)["id"])
			var own: Dictionary = PlanetFiles.read(pid, "visions.json")
			if not (own.get("visions", []) as Array).is_empty():
				by[pid] = {"slots": own.get("slots", []), "visions": own["visions"]}
		for pid: String in by:
			for v: Dictionary in by[pid]["visions"]:
				v["planet"] = pid
		all["planets"] = by
		_cfg = all
	return _cfg


## The planet Lumi is on.
static func here() -> String:
	return PlanetCfg.current_or("verdance")


## The planets that have visions, in the order Lumi reaches them.
static func planets() -> Array:
	return (cfg()["planets"] as Dictionary).keys()


## Every vision of a planet, oldest first.
static func visions(planet_: String = here()) -> Array:
	return ((cfg()["planets"] as Dictionary).get(planet_, {}) as Dictionary).get("visions", [])


## A vision of any planet.
static func vision(id: String) -> Dictionary:
	for pid: String in planets():
		for v: Dictionary in visions(pid):
			if str(v["id"]) == id:
				return v
	return {}


static func slots(planet_: String = here()) -> Array:
	return ((cfg()["planets"] as Dictionary).get(planet_, {}) as Dictionary).get("slots", [])


## What Lumi has watched, on one planet or on all of them (""). The list travels with him
## (systems/locker_items.gd), so the Codex and the last Museum have it anywhere.
static func found_ids(planet_: String = "") -> Array[String]:
	var out: Array[String] = []
	var l: Variant = GameState.flags.get("visions_found", [])
	if l is Array:
		for v: Variant in l:
			var d: Dictionary = vision(str(v))
			if not (str(v) in out) and not d.is_empty() and planet_ in ["", str(d["planet"])]:
				out.append(str(v))
	return out


static func is_found(id: String) -> bool:
	return id in found_ids()


## How many there are on a planet, or on all of them ("").
static func total(planet_: String = "") -> int:
	if planet_ != "":
		return visions(planet_).size()
	var n: int = 0
	for pid: String in planets():
		n += visions(pid).size()
	return n


## Keeps a vision. False when it was kept already.
static func keep(id: String) -> bool:
	if is_found(id) or vision(id).is_empty():
		return false
	var l: Array[String] = found_ids()
	l.append(id)
	GameState.flags["visions_found"] = l
	return true


## Which vision each slot shows: the save's seed shuffles them, so two games differ. Slots that name
## their own keep it.
static func order_for(seed_v: int, planet_: String = here()) -> Array[String]:
	var ids: Array[String] = []
	for s: Dictionary in slots(planet_):
		if s.has("vision"):
			ids.append(str(s["vision"]))
	if ids.size() == slots(planet_).size():
		return ids
	ids.clear()
	for v: Dictionary in visions(planet_):
		ids.append(str(v["id"]))
	var r := RandomNumberGenerator.new()
	r.seed = seed_v * 31 + 90173
	for i: int in range(ids.size() - 1, 0, -1):
		var j: int = r.randi_range(0, i)
		var k: String = ids[i]
		ids[i] = ids[j]
		ids[j] = k
	return ids


static func slot_of(hub: int) -> int:
	var l: Array = slots()
	for i: int in l.size():
		if int((l[i] as Dictionary)["site"]) == hub:
			return i
	return -1


# --- Into the world --------------------------------------------------------------------------------

## The one line the world calls (planet/sites/orbit_sites.gd).
static func attach(so: Node) -> void:
	var w := Waiter.new()
	w.name = "VisionTvAttach"
	w.so = so
	(so.get("w") as Node).add_child(w)
	if DevHooks.has("walk-visions"):
		(so.get("w") as Node).add_child.call_deferred((load("res://tools/walk_visions.gd") as GDScript).new())


## The hub frame is made a little after the sites: this waits for it, hands over and goes.
class Waiter extends Node:
	var so: Node

	func _process(_d: float) -> void:
		if not is_instance_valid(so):
			queue_free()
			return
		var hf: Variant = so.get("hub_frame")
		if not (hf is HubFrame):
			return
		if not VisionTvs.slots().is_empty():
			VisionTvs.host_on(hf as HubFrame, so.get("w") as Node)
		queue_free()


static func host_on(hf: HubFrame, w: Node) -> void:
	hf.host(HOST_KEY, func(f: HubFrame, hub: int) -> Node:
		if slot_of(hub) < 0:
			return null
		var n := VisionTvs.new()
		n.world = w
		n.hub_index = hub
		f.add_child(n)
		n.frame_cells = f.region()
		n.setup()
		return n)


func setup() -> void:
	set_process(false)
	if world == null or not (world.get("field") is SphereField):
		return
	var f: SphereField = world.field
	var si: int = slot_of(hub_index)
	if si < 0:
		return
	vision_id = order_for(f.seed_value)[si]
	var p: Dictionary = saved_spot(hub_index)
	if p.is_empty():
		p = plan(self, f, frame_cells, slots()[si], _taken(), f.seed_value + 7703 + hub_index * 97)
		if p.is_empty():
			push_warning("[visions] no spot at hub %d" % hub_index)
			return
		var pos: Vector3 = p["pos"]
		var all: Dictionary = GameState.flags.get("vision_spots", {}) if GameState.flags.get("vision_spots") is Dictionary else {}
		all[str(hub_index)] = {"hex": int(p["hex"]), "pos": [pos.x, pos.y, pos.z], "yaw": float(p["yaw"]), "vision": vision_id}
		GameState.flags["vision_spots"] = all
	else:
		if not vision(str(p.get("vision", ""))).is_empty():
			vision_id = str(p["vision"])
	_spawn(p)
	print("[visions] hub %d: %s at hex %d, %.0f m from the pad%s" % [hub_index, vision_id, int(p["hex"]), Vector2((p["pos"] as Vector3).x, (p["pos"] as Vector3).z).length(), " (seen)" if is_found(vision_id) else ""])
	if DevHooks.has("vision-at"):
		_dev_go.call_deferred()


static func saved_spot(hub: int) -> Dictionary:
	var all: Variant = GameState.flags.get("vision_spots")
	if not (all is Dictionary) or not ((all as Dictionary).get(str(hub)) is Dictionary):
		return {}
	var v: Dictionary = (all as Dictionary)[str(hub)]
	var a: Variant = v.get("pos")
	if not (a is Array) or (a as Array).size() < 3:
		return {}
	return {"hex": int(v.get("hex", -1)), "pos": Vector3(float(a[0]), float(a[1]), float(a[2])), "yaw": float(v.get("yaw", 0.0)), "vision": str(v.get("vision", ""))}


## What already stands in this town: its machines, eggs, treasures (local to the frame).
func _taken() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var hf: Node = get_parent()
	for key: String in ["Eggs", "EasterEggs", "Treasures"]:
		var n: Node = hf.get_node_or_null(key) if hf else null
		if n and n.get("placed") is Array:
			for e: Variant in n.get("placed"):
				if e is Dictionary and is_instance_valid((e as Dictionary).get("node")):
					out.append(to_local(((e as Dictionary)["node"] as Node3D).global_position))
	var jobs: Variant = HubPlan.peek(hub_index).get("jobs")  # a base's own task, laid out before this set (an older save)
	for job: Variant in (jobs as Dictionary).values() if jobs is Dictionary else []:
		for p: Variant in (job as Dictionary).get("spots", []) if job is Dictionary else []:
			if p is Array and (p as Array).size() >= 3:
				out.append(to_local(Vector3(float(p[0]), float(p[1]), float(p[2]))))
	var so: Variant = world.get("orbit")
	if hub_index == 0 and is_instance_valid(so) and (so as Object).has_method("yard_point"):
		for nm: String in ["bench", "depot", "bin", "pod", "signal_tower", "rocket_pad"]:
			out.append(to_local((so as Object).call("yard_point", nm)))
	return out


## A spot on this town's dirty land, inside the slot's distance band: dry, open, reachable, off the
## pad, the roads, the buildings and the trash heaps. Same seed, same land: same spot.
static func plan(frame: Node3D, f: SphereField, cells: PackedInt32Array, slot: Dictionary, taken: Array[Vector3], seed_v: int) -> Dictionary:
	var lo: float = float(slot.get("min_m", 30.0))
	var hi: float = float(slot.get("max_m", 78.0))
	var near: Array[int] = []
	for c: int in cells:
		var m: float = _flat(frame.to_local(f.hex_center(c)))
		if m > lo - f.hex_size and m < hi + f.hex_size:
			near.append(c)
	if near.is_empty():
		return {}
	near.sort()
	var used: Array[Vector3] = taken.duplicate()
	for lm: Dictionary in f.landmarks:
		if not bool(lm.get("gone", false)):
			var q: Vector3 = frame.to_local(lm["pos"])
			if _flat(q) < hi + 20.0 and absf(q.y) < 60.0:
				used.append(q)
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var spare: Dictionary = {}
	# The standing town's own street things (a lamp, a bench, a bin) are in no list: asked of their colliders.
	var solid: TargetReach = TargetReach.for_field(f, frame.get_world_3d().direct_space_state)
	for attempt: int in TRIES:
		var c: int = near[r.randi() % near.size()]
		var p: Vector3 = frame.to_local(f.hex_center(c)) + Vector3(r.randf_range(-1, 1), 0, r.randf_range(-1, 1)) * f.hex_size * 0.5
		var turn: float = r.randf_range(-0.6, 0.6)
		if kept_free(slot, p) or refuse(frame, f, c, p, lo, hi, used) != "":
			continue
		var at: Vector3 = frame.to_local(f.terrain.ground(frame.to_global(p).normalized()))
		var yaw: float = open_yaw(frame, f, at, atan2(-at.x, -at.z) + turn)
		if is_inf(yaw) or in_the_way(solid, frame, at, yaw):
			continue
		var out: Dictionary = {"hex": c, "pos": at, "yaw": yaw}
		if not f.is_clean(c) and TreasurePlaces.dry(f, frame.to_global(at)):
			return out
		if spare.is_empty():
			spare = out  # clean land (an old save) or the slope of a beach only when nothing better is there
	return spare


## Ground the base keeps for something else: the slot's "free", boxes [x, z, x, z] in the base's own frame.
static func kept_free(slot: Dictionary, p: Vector3) -> bool:
	for b: Array in slot.get("free", []):
		if p.x > float(b[0]) and p.z > float(b[1]) and p.x < float(b[2]) and p.z < float(b[3]):
			return true
	return false


## Whether something solid stands where the set would, or right before its glass.
static func in_the_way(solid: TargetReach, frame: Node3D, at: Vector3, yaw: float) -> bool:
	for m: float in [0.0, 1.2]:
		if not solid.is_free(frame.to_global(at + Vector3(sin(yaw), 0, cos(yaw)) * m).normalized()):
			return true
	return false


## Which way it looks: as near `want` as leaves open ground before the glass, so that a wall or a
## parked wreck never hides it. INF when it is shut in all round.
static func open_yaw(frame: Node3D, f: SphereField, at: Vector3, want: float) -> float:
	var reach: TargetReach = TargetReach.for_field(f)
	if reach == null:
		return want
	var ahead: float = float(cfg().get("open_m", 7.0))
	for k: int in [0, 1, -1, 2, -2, 3, -3, 4]:
		var yaw: float = want + k * PI * 0.25
		var to := Vector3(sin(yaw), 0, cos(yaw))
		var across := Vector3(to.z, 0, -to.x)
		var free: bool = true
		var m: float = 1.0
		while free and m <= ahead:
			for sd: float in [-0.35, 0.0, 0.35]:
				if not reach.is_free(frame.to_global(at + to * m + across * sd * m).normalized()):
					free = false
					break
			m += 0.75
		if free:
			return yaw
	return INF


## Why a TV may not stand at p ("" when it may).
static func refuse(frame: Node3D, f: SphereField, c: int, p: Vector3, lo: float, hi: float, used: Array[Vector3]) -> String:
	var m: float = _flat(p)
	if m < lo or m > hi:
		return "distance"
	if f.is_water(c):
		return "water"
	if f.hex_hub[c] != 0:
		return "yard"
	var g: Vector3 = f.terrain.ground(frame.to_global(p).normalized())
	if f.hex_at(g) != c:
		return "edge"
	if f.pile_block.is_valid() and bool(f.pile_block.call(c)):
		return "road"
	if f.terrain.on_service_road(g, 2.5):
		return "service road"
	if f.keep_out.is_valid() and bool(f.keep_out.call(g.normalized())):
		return "building"
	for u: Vector3 in used:
		if Vector2(u.x - p.x, u.z - p.z).length() < APART_M:
			return "taken"
	if f.ground_height(c, g) > 0.05:
		return "heap"
	for c2: int in f.grid.cells_within(g.normalized(), f.hex_size + 6.0):
		for pile: Vector4 in f.hex_piles[c2]:
			if f.grid.great_circle_m(f.pile_transform(c2, pile).origin.normalized(), g.normalized()) < pile.z * 1.1 + float(cfg().get("clear_m", 1.3)):
				return "heap"
	var reach: TargetReach = TargetReach.for_field(f)
	if reach:
		var no: String = reach.reach(g)
		if no != "":
			return no
	return ""


static func _flat(p: Vector3) -> float:
	return Vector2(p.x, p.z).length()


# --- The set ------------------------------------------------------------------------------------------

## The one place that makes the TV (docs/ART_LOG.md, "Vision TV, slot 37"): a mesh named "Set" with
## the cabinet on surface 0 and its glass on surface 1, and a box so Lumi and the bots go round it.
static func build_tv() -> Node3D:
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = "Set"
	mi.mesh = load(MODEL) as Mesh
	mi.set_surface_override_material(0, load(CABINET) as Material)
	n.add_child(mi)
	EggProps.collider(n, Vector3(0.72, 0.66, 0.5), Vector3(0, 0.33, 0))  # the case; the aerial catches nobody
	return n


static var _noise: ImageTexture


## Still grain with mipmaps, so it is an even grey from afar. One for all sets.
static func noise() -> Texture2D:
	if _noise == null:
		var r := RandomNumberGenerator.new()
		r.seed = 37
		var im := Image.create(128, 96, false, Image.FORMAT_L8)
		for y: int in 96:
			var run: float = 0.5
			for x: int in 128:
				if x % 4 == 0:
					run = r.randf()
				im.set_pixel(x, y, Color.from_hsv(0, 0, 0.55 * r.randf() + 0.45 * run))
		im.generate_mipmaps()
		_noise = ImageTexture.create_from_image(im)
	return _noise


## The lit glass: a copy of the set's own, with static for a picture. Its maps are left off so that
## it is a kind of material the game already has (data/shader_preheat.json): no new shader.
static func snow_glass(own: Material) -> StandardMaterial3D:
	var m: StandardMaterial3D = own.duplicate() as StandardMaterial3D if own is StandardMaterial3D else StandardMaterial3D.new()
	m.normal_enabled = false
	m.ao_enabled = false
	m.metallic = 0.0
	m.metallic_texture = null
	m.roughness_texture = null
	m.roughness = 0.2
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.albedo_texture = noise()
	m.albedo_color = Color(0.1, 0.11, 0.12)
	m.emission_enabled = true
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_texture = noise()
	m.emission = Color(0.62, 0.8, 0.95)
	return m


func _spawn(p: Dictionary) -> void:
	tv = build_tv()
	tv.name = "Tv"
	add_child(tv)
	tv.position = p["pos"]
	tv.rotation.y = float(p["yaw"])
	OrbitUp.fit_box(tv)
	_clear_heaps()
	_glass = tv.get_node("Set")
	_snow = snow_glass(_glass.mesh.surface_get_material(PICTURE))
	_light = OmniLight3D.new()
	_light.name = "Glow"
	_light.light_color = Color(0.62, 0.8, 1.0)
	_light.omni_range = 4.5
	_light.light_energy = 0.0
	_light.shadow_enabled = false
	_light.visible = false
	_light.position = Vector3(0, 0.45, 0.85)
	tv.add_child(_light)
	var ia: Variant = world.get("interactables")
	if ia != null:
		(ia as Interactables).register(tv, float(cfg().get("use_m", 2.8)), _prompt, use, func() -> bool: return not StoryScene.busy(world))
	var tm := Timer.new()
	tm.wait_time = 0.5
	tm.timeout.connect(_look)
	add_child(tm)
	tm.start()
	_look()


## No heap on it. The spot keeps off the heaps there are, but land Lumi has not been near has none yet
## (its cells are laid as he comes): one set in ten was buried by a heap that came after it.
func _clear_heaps() -> void:
	var view: Variant = world.get("view")
	for c: int in (world.get("field") as SphereField).clear_piles_near(tv.global_position, float(cfg().get("clear_m", 1.3))):
		if is_instance_valid(view) and (view as Object).has_method("piles_changed"):
			(view as Object).call("piles_changed", c)


func _prompt() -> String:
	return tr("E   Watch it again") if is_found(vision_id) else tr("E   Tune in the old TV")


## Twice a second: how near Lumi is decides what the set does. Far away it does nothing at all.
func _look() -> void:
	var patch: Variant = world.get("patch") if is_instance_valid(world) else null
	if not is_instance_valid(patch) or not is_instance_valid(tv):
		return
	var m: float = OrbitUp.ground_dist((patch as Node3D).global_position, tv.global_position)
	var seen: bool = is_found(vision_id)
	var wake: bool = m < float(cfg().get("wake_m", 70.0))
	_glass.set_surface_override_material(PICTURE, _snow if wake and not seen else null)  # dark once it has been watched
	_light.visible = wake and not seen
	set_process(_light.visible)
	_sound(wake and not seen and m < float(cfg().get("hear_m", 24.0)) + 4.0)
	if m < float(cfg().get("warm_m", 26.0)) and not seen:
		_warm()
	elif m > float(cfg().get("wake_m", 70.0)):
		_warm_refs.clear()
		_warm_paths.clear()


func _process(delta: float) -> void:
	_t += delta
	# One slow breath for the light and the glass: never a flash.
	var k: float = 0.72 + 0.2 * sin(_t * 1.3) * sin(_t * 0.47 + 1.0) + 0.08 * sin(_t * 3.1)
	var calm: bool = Settings.calm_light()
	if calm:
		k = 0.75
	_light.light_energy = 1.5 * k
	_snow.emission_energy_multiplier = 1.7 * k
	var frame: int = int(_t * (4.0 if calm else 18.0))
	_snow.uv1_offset = Vector3(fposmod(frame * 0.377, 1.0), fposmod(frame * 0.619, 1.0), 0)
	_take_warm()


func _sound(on: bool) -> void:
	if on and _hiss == null:
		StorySfx.prewarm_vision(str(vision(vision_id).get("scene", "")))
		var hiss: AudioStream = StorySfx.vision_recording("tv_hiss")
		if hiss == null and not StorySfx.vision_ready("static"):
			return
		_hiss = AudioStreamPlayer3D.new()
		_hiss.stream = hiss if hiss else StorySfx.vision_bed("v_static")
		_hiss.bus = "SFX"
		_hiss.volume_db = -14.0
		_hiss.unit_size = 5.0
		_hiss.max_distance = float(cfg().get("hear_m", 24.0))
		tv.add_child(_hiss)
		_hiss.position = Vector3(0, 0.7, 0)
	if _hiss:
		if on and not _hiss.playing and not Audio.holds(_hiss):
			_hiss.play()
		elif not on and _hiss.playing:
			_hiss.stop()


## Reads what the vision needs from disk on the loader threads while Lumi walks up.
func _warm() -> void:
	StorySfx.prewarm_vision(str(vision(vision_id).get("scene", "")))
	if not _warm_paths.is_empty() or not _warm_refs.is_empty():
		return
	if not BuildBudget.threads_ok():
		return
	for p: String in VisionScenes.files(str(vision(vision_id).get("scene", ""))):
		if ResourceLoader.exists(p) and ResourceLoader.load_threaded_request(p) == OK:
			_warm_paths.append(p)


func _take_warm() -> void:
	for i: int in range(_warm_paths.size() - 1, -1, -1):
		var p: String = _warm_paths[i]
		match ResourceLoader.load_threaded_get_status(p):
			ResourceLoader.THREAD_LOAD_LOADED:
				_warm_refs.append(ResourceLoader.load_threaded_get(p))
				if _warm_refs[-1] is Shader:
					(_warm_refs[-1] as Shader).get_rid()  # its compile starts on a worker now, not when he presses E
				_warm_paths.remove_at(i)
				return  # one a frame
			ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				_warm_paths.remove_at(i)


# --- Tuning in ------------------------------------------------------------------------------------------

func use() -> void:
	var p: VisionPlayer = VisionPlayer.open(world, vision_id)
	if p == null:
		return
	if _hiss:
		_hiss.stop()
	var first: bool = keep(vision_id)
	if first and not vision_id in _unsaid():
		GameState.flags["visions_unsaid"] = _unsaid() + [vision_id]  # until told() says it: the game may be left while it plays
	var id: String = vision_id
	p.finished.connect(func() -> void: told(world, id, first))


## After it: the count, and one short line from WREN the first time.
static func told(w: Node, id: String, first: bool) -> void:
	var d: Dictionary = vision(id)
	if not first:
		_say(w, id, d, true)
		return
	var on: String = str(d.get("planet", here()))
	EventBus.toast.emit(TranslationServer.translate("Vision kept: %s (%d of %d). Watch it again in the Codex ({open_juno}).") % [
		TranslationServer.translate(str(d.get("name", id))), found_ids(on).size(), total(on)], "story")
	print("[visions] kept %s (%d of %d)" % [id, found_ids(on).size(), total(on)])
	_say(w, id, d, false)


static func _unsaid() -> Array:
	return GameState.flags["visions_unsaid"] if GameState.flags.get("visions_unsaid") is Array else []


## WREN's line about a vision, once. On a planet whose signal tower is still down he can't be heard: then
## he says it when the set is watched again.
static func _say(w: Node, id: String, d: Dictionary, again: bool) -> void:
	var late: Array = _unsaid()
	if again and not id in late:
		return
	var wren: Wren = w.get("wren") as Wren if is_instance_valid(w) else null
	if wren == null:
		return
	if not wren.awake():
		if not id in late:
			GameState.flags["visions_unsaid"] = late + [id]
		return
	if id in late:
		GameState.flags["visions_unsaid"] = late.filter(func(x: Variant) -> bool: return x != id)
	if d.has("wren"):  # a later planet's own line, in its visions.json
		wren.lines["vision_" + id] = [d["wren"]]
		wren.say("vision_" + id, 1.0, true)
	elif wren.lines.has(str(d.get("line", ""))):
		wren.say(str(d["line"]), 1.0, true)


# --- Dev ---------------------------------------------------------------------------------------------------

## --vision-at[=ID] puts Lumi by this town's TV (as that vision); --vision-dist=M how far off,
## --vision-cam=D,P frames it from behind him, --vision-use=S presses E there S seconds after start,
## --vision-bench times it, --vision-tour=DIR takes the pictures and tunes every vision in once.
func _dev_go() -> void:
	var want: String = DevHooks.get_s("vision-at", "")
	if not vision(want).is_empty():
		vision_id = want
	var patch: Node3D = world.get("patch")
	var up: Vector3 = OrbitUp.up(tv.global_position)
	var side: Vector3 = tv.global_transform.basis.z.normalized()
	side = (side - up * side.dot(up)).normalized().rotated(up, DevHooks.get_f("vision-turn", 0.25))
	var dist: float = DevHooks.get_f("vision-dist", 2.0)
	patch.global_position = (world.field as SphereField).terrain.ground((tv.global_position + side * dist).normalized()) + up * 0.3
	await get_tree().create_timer(DevHooks.get_f("vision-frame", 2.0), false).timeout
	_dev_frame(patch)
	print("[visions] dev: Lumi %.1f m from %s" % [OrbitUp.ground_dist(patch.global_position, tv.global_position), vision_id])
	if DevHooks.has("vision-bench"):
		await _bench()
	if DevHooks.has("vision-tour"):
		await _tour(DevHooks.get_s("vision-tour", "."))
	if DevHooks.has("vision-use"):
		while DevHooks._elapsed < DevHooks.get_f("vision-use", 8.0):
			await get_tree().process_frame
		use()


func _tour(dir: String) -> void:
	await _picture(dir + "/tv_near.png")
	use()
	var p: VisionPlayer = VisionPlayer.current
	await get_tree().create_timer(0.9).timeout
	await _picture(dir + "/tuning.png")
	while is_instance_valid(p) and p.picture_t < 10.0:
		await get_tree().process_frame
	await _picture(dir + "/playing.png")
	while VisionPlayer.playing():
		await get_tree().process_frame
	await get_tree().create_timer(2.5).timeout
	await _picture(dir + "/after.png")
	for v: Dictionary in visions():
		p = VisionPlayer.open(world, str(v["id"]))
		while is_instance_valid(p) and p.picture_t < 2.0:
			await get_tree().process_frame
		p.close()
		await get_tree().create_timer(1.0).timeout
	(world.get("orbit") as SliceOrbit).open_codex("codex")
	await get_tree().create_timer(1.5).timeout
	for l: Node in (world.get("codex") as Node).find_children("*", "Button", true, false):
		if (l as Button).text.begins_with("5.  "):
			(l as Button).grab_focus()
	await get_tree().create_timer(0.6).timeout
	await _picture(dir + "/codex.png")
	print("[visions] tour done")
	get_tree().quit()


func _picture(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)


## --vision-bench: what the waiting set costs, in view and out of the world by turns (medians, ms).
func _bench() -> void:
	var vp: RID = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var got: Array = [[], [], [], []]
	await get_tree().create_timer(4.0).timeout
	for turn: int in 12:
		var on: bool = turn % 2 == 0
		tv.visible = on
		set_process(on)
		for k: int in 70:
			await get_tree().process_frame
			if k >= 10:
				(got[0 if on else 1] as Array).append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
				(got[2 if on else 3] as Array).append(RenderingServer.viewport_get_measured_render_time_cpu(vp) + Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		if turn < 2:
			print("[visions] bench: %s, %d draws" % ["with" if on else "without", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	for a: Array in got:
		a.sort()
	print("[visions] bench: gpu %.2f with, %.2f without; cpu %.2f with, %.2f without" % [got[0][180], got[1][180], got[2][180], got[3][180]])
	tv.visible = true
	set_process(true)


func _dev_frame(patch: Node3D) -> void:
	var so: Node = world.get("orbit")
	var cam: Variant = so.get("cam") if so else null
	var u: Vector3 = OrbitUp.up(patch.global_position)
	var to: Vector3 = tv.global_position - patch.global_position
	to = (to - u * to.dot(u)).normalized()
	var mot: Variant = patch.get("sphere_motor")
	if mot:
		(mot as SphereMotor).face(patch, to)
	if cam is SphereCam:
		var a: PackedStringArray = DevHooks.get_s("vision-cam", "3.6,-0.35").split(",")
		var back: Vector3 = -to.rotated(u, DevHooks.get_f("vision-yaw", 0.35))
		(cam as SphereCam).frame = Basis(u.cross(back).normalized(), u, back)
		(cam as SphereCam).distance = float(a[0])
		if a.size() > 1:
			(cam as SphereCam).pitch = float(a[1])
		(cam as SphereCam).snap()

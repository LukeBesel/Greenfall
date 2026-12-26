class_name Fauna
extends Node3D
## [wild] Ambient animals: a visible reward for restoring the world. Who lives where comes from
## FaunaRules.plan() (data/fauna.json): stray cats, pigeons and sparrows on clean city ground,
## rats on junky hexes (they thin out and leave as the hex is cleaned), rabbits on Growing hexes,
## deer at the edges of Sustained ground, foxes and bees, songbirds and fireflies on Thriving
## hexes, fish, ducks and frogs in and around clean lakes, and each frontier's own animals.
##
## Cheap by design: one MultiMesh per model (art/shaders/fauna.gdshader rigs legs, heads, tails
## and wings in the vertex shader), plain state machines in GDScript, far animals update every
## third frame, nothing has a collider (robots and Lumi walk straight through), and every place
## an animal stands is checked against junk (FaunaRules.spot_ok).
##
## Cats: sit, groom, wander, curl up asleep on warm spots by the base, follow Lumi a little when
## he stops nearby, and can be petted (E): a soft mew and a heart. Pet the same cat three times and
## it adopts you: it gets a name, lives at that base and follows you there (GameState.flags.fauna_cat).
## Sightings (in view and near Lumi) unlock Codex "Animals" entries (flags.fauna_seen); photos
## in photo mode go into the Collection (flags.fauna_photos, trinkets pic_<species>).
##
## Dev: --fauna-look=SPECIES[,dist,pitch,yaw] puts Lumi beside one and frames it with a held camera
## (--fauna-gap, --fauna-coat, --fauna-lerp, --fauna-fov, --fauna-free; after --fauna-look-at=S,
## default 0), --fauna-lakes cleans every lake, --fauna-pose=sit|groom|sleep|pet|graze|fly holds a pose, --fauna-dense spawns on
## every qualifying hex, --fauna-report[=S] prints the census.
##
## [wildlife] Verdance's own species (data/fauna.json "native"): glasswings circle in pairs high over
## Sustained ground, mossbacks graze and tuck into their shells when Lumi comes close, sand skippers
## scuttle sideways on shores, and in a hub on the sea (region "coast", FaunaSea) driftbells drift
## under the surface and a longback surfaces now and then far out. Dev: --fauna-sea-report (the
## field's water bodies, the hub's coast), --fauna-sea-shore[=K] (Lumi to the hub's sea shore),
## --fauna-native-watch[=S] (where the native animals are; BAD marks a broken rule).

enum St { IDLE, WALK, GRAZE, SIT, GROOM, SLEEP, FOLLOW, FLEE, FLY, PECK, PET, BASK, SWIM, SOAR, LEAVE, PERCH, TUCK }  # [wildlife] TUCK: a mossback in its shell
## [fauna2] Share of each species that likes a perch (lamp posts, roof crowns, trees) over the ground.
const RIME := preload("res://fauna/planets/rime_life.gd")
const PERCH_LIKE: Dictionary = {"songbird": 0.6, "sparrow": 0.3, "pigeon": 0.3, "gull": 0.25, "cormorant": 0.95, "pelican": 0.3, "jackdaw": 0.55}

const CAT_NAMES: Array[String] = ["Biscuit", "Pixel", "Mochi", "Rivet", "Clover", "Sprocket", "Juniper", "Nimbus", "Pepper", "Tofu"]
const UPDATE_FAR: float = 32.0
const TIDE := preload("res://fauna/planets/tidewell_life.gd")
const IN_VIEW_M: float = 30.0  # _in_view looks no further than this
## An animal in view but this far from the camera takes every 2nd frame while it stands, sits, eats
## or walks slowly: a sparrow's step there is about a pixel. Anything quick keeps every frame.
const CALM_M: float = 14.0
const CALM: Array[int] = [St.IDLE, St.GRAZE, St.SIT, St.GROOM, St.SLEEP, St.PECK, St.BASK, St.PERCH, St.TUCK]

class Animal:
	extends RefCounted
	var sp: String = ""
	var kind: String = ""
	var key: String = ""
	var hex: int = -1
	var block := Vector2i.MAX  # a resident Mossback's restored city block
	var pos: Vector3 = Vector3.ZERO
	var home: Vector3 = Vector3.ZERO
	var target: Vector3 = Vector3.ZERO
	var vel: Vector3 = Vector3.ZERO
	var yaw: float = 0.0
	var roll: float = 0.0
	var state: int = 0
	var t: float = 0.0
	var phase: float = 0.0
	var gait: float = 0.0
	var head_pitch: float = 0.0
	var head_yaw: float = 0.0
	var tail: float = 0.2
	var coat: int = 0
	var size: float = 1.0
	var fade: float = 0.0
	var bob: float = 0.0
	var alt: float = 0.0
	var members: Array = []  # schools / swarms: [offset Vector3, phase]
	var anchor: Node3D
	var pets: int = 0
	var cat_name: String = ""
	var named: bool = false
	var follow_t: float = 0.0
	var follow_cool: float = 0.0
	var sound_t: float = 0.0
	var acc: float = 0.0
	var check_t: float = 0.0
	var seen: bool = false
	var hold: bool = false
	var perch: bool = false  # [fauna2] landing on / sitting on a perch up high
	var rig: FaunaRig  # [fauna2] skinned model (cats), else drawn in a MultiMesh
	var rig_prev: Vector3 = Vector3.INF
	var fed_t: float = 0.0  # [fauna2] coming to / pecking at crumbs: not shy of Lumi meanwhile
	var base: float = 0.0  # [wildlife] per kind: a glasswing pair's shared start angle, a longback's clock up top, a driftbell group's current, a skipper's scuttles left, a mossback's tuck length
	var pitch: float = 0.0  # [wildlife] nose down (+) / up, drawn about the body's side axis (longbacks)
	var fresh: bool = true  # moved since it was last drawn: _draw_all poses it again
	var drawn_as: String = ""  # the MultiMesh its instances are in ("" none)
	var slot: int = -1  # ... from this instance on
	var drawn: int = 0  # ... and how many
	var rig_dt: float = 0.0  # seconds its skeleton is behind
	var close_until: float = -1.0  # the age its _close list is good for
	var step: float = 0.0  # [skins] how far what it stands on (a yard's slabs, a kerb) rises over the land, as drawn
	var step_to: float = 0.0
	var step_at := Vector3.INF  # ... looked up here
	var still_at := Vector3.INF  # where it stood free of the others when _separate last looked
	var still_n: int = 0  # updates left before it looks again there
	var girth: float = -1.0  # FaunaSpace.radius_of, at size 1
	var floor_y: float = 0.0  # _family_floor where it stood (floor_at) until floor_until
	var floor_at := Vector3.INF
	var floor_until: float = -1.0
	var like: String = ""  # the species whose habits it has ("like" in its data; else its own)
	var life: Dictionary = {}  # sleep, drink, play, herd ... (fauna/fauna_life.gd)
	var act: String = ""  # what FaunaLife has it doing
	var act_t: float = 0.0
	var look_t: float = 0.0
	var try_at: float = 0.0  # Fauna.age from which it looks again for a way it did not find
	var mate: Animal  # the other one in a chase (cleared by FaunaLife.end, _remove and on the way out)
	var robot := Vector3.INF  # the robot it looks at
	var wet := Vector3.ZERO  # the way to the water it drinks from
	var voice: String = ""  # its own recorded call
	var wears: String = ""  # another model than its species' (a duck with ducklings, a duckling)
	var young: bool = false  # keeps to guide, the grown one it came with (FaunaLife "young")
	var guide: Animal
	var alone_t: float = 0.0  # seconds without one
	var nap_until: float = -1.0  # the age until which it sleeps outside its hours
	var wall_m: float = 0.0  # metres to walk before it looks for a wall again (_wall_ahead)
	var wall_dir := Vector3.ZERO  # ... in this direction
	var cornered_until: float = -1.0  # the age until which it stays put: walls all round, no way to run

var world: Node
var animals: Array[Animal] = []
var regs: Array[String] = []
var district_seed: int = 0
var base_index: int = 0  # the globe's base this one belongs to (world.hub_index stays 0 there); set it before setup()
var dense: bool = false
var _cfg: Dictionary
var _batches: Dictionary = {}  # model id -> MultiMeshInstance3D
var _counts: Dictionary = {}
var _glow: MultiMeshInstance3D
var _glow_n: int = 0
var _rng := RandomNumberGenerator.new()
var _plan_t: float = 0.5
var _desired: Dictionary = {}  # key -> {sp, hex, n}
var _cooldown: Dictionary = {}  # key -> seconds before it may respawn
var _anchors: Dictionary = {}  # "sp|hex" -> flock anchor
var _frame: int = 0
var _sight_t: float = 0.0
var _toast_q: Array[String] = []
var _toast_t: float = 0.0
var _crickets: AudioStreamPlayer
var _cricket_vol: float = 0.0
var _green_share: float = 0.0
var _still_t: float = 0.0
var _lumi_speed: float = 0.0
var _lumi_pos: Vector3 = Vector3.ZERO
var _cam: Camera3D
var _night: float = 0.0
var _warm: Array[Vector3] = []
var _look_done: bool = false
var age: float = 0.0  # seconds since setup (game time)
var _heart_mesh: Mesh
var _heart_mat: StandardMaterial3D
var space := FaunaSpace.new()  # [fauna2] prop occupancy grid (rebuilt now and then)
var _space_t: float = 0.0
var _cyl := CylinderShape3D.new()
var ambience: FaunaAmbience
var robots_at := PackedVector3Array()  # FaunaLife.robots, good until robots_until
var robots_until: float = -1.0
var voice_next: float = 0.0  # the age before which no animal uses its own voice again
var _photo_source: Node
var _town: TownLife
var _just_repaired := Vector2i.MAX


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for a: Animal in animals:
			a.mate = null  # two that hold each other are never freed


func setup(p_world: Node) -> void:
	world = p_world
	name = "Fauna"
	_cfg = FaunaRules.cfg()
	_rng.seed = hash([int(world.get("hub_index") if world.get("hub_index") != null else 0), 1717])
	var f: HexField = world.field
	_globe = f is SphereField  # [orbB]
	district_seed = f.seed_value
	regs = FaunaRules.regions(f.biome)
	if _globe:
		regs.append_array(FaunaRules.planet_regions(PlanetCfg.current_or(), base_index))
		regs.append(FaunaRules.planet_tag(PlanetCfg.current_or()))
	var ts0: int = Time.get_ticks_usec()
	if _globe and FaunaSea.field_has_sea(f as SphereField, frame_cells):  # [wildlife] a hub on the sea: the coast's own animals
		regs.append("coast")
	var ts1: int = Time.get_ticks_usec() - ts0
	if _globe and DevHooks.has("fauna-sea-report"):  # [wildlife] dev: the field's water bodies, largest first
		var t0: int = Time.get_ticks_msec()
		var ms: Dictionary = FaunaSea.measure(f as SphereField)
		var sz: Array = ms["sizes"]
		var lakes: Array = sz.filter(func(v: int) -> bool: return v < FaunaSea.SEA_CELLS)
		print("[fauna] sea: %d water cells of %d in %d bodies; largest %s; lakes (< %d): %d, largest lake %d; %d ms" % [int(ms["water"]), int(ms["cells"]),
			sz.size(), str(sz.slice(0, 12)), FaunaSea.SEA_CELLS, lakes.size(), int(lakes[0]) if not lakes.is_empty() else 0, Time.get_ticks_msec() - t0])
		var near_b: Dictionary = {}
		for c: int in frame_cells:
			if int(ms["body"][c]) >= 0:
				near_b[int(ms["body_sizes"][int(ms["body"][c])])] = int(near_b.get(int(ms["body_sizes"][int(ms["body"][c])]), 0)) + 1
		print("[fauna] sea: hub region %d cells, water bodies in it (size: cells in region) %s, coast %s (%.1f ms), regs %s" % [frame_cells.size(), str(near_b), str("coast" in regs), ts1 / 1000.0, str(regs)])
	if "coast" in regs and DevHooks.has("fauna-sea-shore"):
		_dev_to_sea_shore()
	dense = DevHooks.has("fauna-dense")
	FaunaSounds.ensure()
	FaunaNativeSounds.ensure()  # [wildlife] Verdance's own animals' calls
	_crickets = AudioStreamPlayer.new()
	_crickets.bus = "Ambience"  # [v6sound] wildlife beds follow the Ambience slider
	_crickets.stream = FaunaSounds.crickets_loop()
	_crickets.volume_db = -80.0
	add_child(_crickets)
	ambience = FaunaAmbience.new()  # [fauna2] frontier soundscapes
	add_child(ambience)
	ambience.setup(regs)
	_build_warm_spots()
	_setup_feeding()
	_watch_yard(world.get("photo"))
	add_to_group("fauna")
	if DevHooks.has("fauna-lakes"):  # dev: clean every lake hex (water shots)
		var fl: HexField = world.field
		for pid: int in fl.piece_count():
			if fl.piece_alive[pid] == 1 and fl.is_water(fl.piece_hex[pid]):
				fl.remove_piece(pid)
				world.view.hide_piece(pid)
		for h: int in fl.hex_count():
			if fl.is_water(h) and not fl.is_clean(h):
				fl.hex_clean[h] = 1
				fl.cleaned_count += 1
			if fl.is_water(h):
				world.view.refresh_hex(h, false)
	if (DevHooks.has("fauna-look") or DevHooks.has("fauna-dense") or DevHooks.has("fauna-clip")) and not DevHooks.has("core-beat"):
		# Shots: --future previews would otherwise trigger the Bloom Core story beats (cinematics).
		var beats: Array = CoreCharge.beats_done()
		for b: int in [25, 50, 75]:
			if not (b in beats):
				beats.append(b)
	if DevHooks.has("fauna-look") or DevHooks.has("fauna-dense"):
		# Screenshots: software rendering draws only a few frames, so populate right away.
		_lumi_pos = _l(world.patch.global_position) if world.get("patch") else Vector3.ZERO
		replan()
		for a: Animal in animals:
			a.fade = 1.0
		if DevHooks.has("fauna-report"):
			print("[fauna] at start: ", census())
	if DevHooks.has("fauna-tour"):  # [a6] every animal from the play camera, one run
		FaunaTour.run(self)
	if _globe and DevHooks.has("fauna-clip"):  # [wildlife] dev: a held camera on one animal for clips (fauna/fauna_clip.gd)
		FaunaClip.attach(self)


## A hop removes the old host immediately but frees it at frame end.
## Only the animals in the current yard should see a photo or a repair.
func _watch_yard(photo: Node) -> void:
	if not EventBus.hex_level_changed.is_connected(_plan_sooner.unbind(2)):
		EventBus.hex_level_changed.connect(_plan_sooner.unbind(2))
	if not EventBus.hex_cleaned.is_connected(_plan_sooner.unbind(3)):
		EventBus.hex_cleaned.connect(_plan_sooner.unbind(3))
	_watch_photo(photo)


func _watch_photo(photo: Node) -> void:
	if is_instance_valid(_photo_source) and _photo_source.is_connected("captured", _on_photo):
		_photo_source.disconnect("captured", _on_photo)
	_photo_source = photo if is_instance_valid(photo) and photo.has_signal("captured") else null
	if _photo_source:
		_photo_source.connect("captured", _on_photo)


func _plan_sooner() -> void:
	_plan_t = minf(_plan_t, 0.4)


func _exit_tree() -> void:
	if EventBus.hex_level_changed.is_connected(_plan_sooner.unbind(2)):
		EventBus.hex_level_changed.disconnect(_plan_sooner.unbind(2))
	if EventBus.hex_cleaned.is_connected(_plan_sooner.unbind(3)):
		EventBus.hex_cleaned.disconnect(_plan_sooner.unbind(3))
	_watch_photo(null)
	bind_town(null)


# --- Planning ----------------------------------------------------------------------------------

func _level_of(h: int) -> int:
	var hl: Node = world.get("hex_levels")
	return int(hl.call("level_of", h)) if hl else (1 if world.field.is_clean(h) else 0)


func night_amount() -> float:
	var sky: Node = world.get("sky_director")
	if sky == null:
		return 0.0
	var tod: float = float(sky.get("time_of_day"))
	return maxf(1.0 - smoothstep(0.19, 0.27, tod), smoothstep(0.75, 0.83, tod))


func clarity() -> float:
	return clampf(Economy.stat("lake_clarity"), 0.0, 1.0) if Economy.has_method("stat") else 0.0


## Re-make the plan and start/stop animals to match it.
func replan() -> void:
	_read_planet_clean()
	_rp_scan = null
	_rp_contexts()
	_rp_make_plan()
	_rp_apply()
	_rp_spawn(0)


## For "min_planet". A world beyond the campaign has no stored share: what the HUD counts.
func _read_planet_clean() -> void:
	var k: int = Homeward.current_planet()
	FaunaRules.planet_clean = 1.0 if not _globe else (Homeward.clean_share(k) if k >= 0 else maxf(Homeward.hud_fraction(), 0.0))
	FaunaRules.planet_clean = maxf(FaunaRules.planet_clean, DevHooks.get_f("fauna-planet", 0.0))  # dev: --fauna-planet=0.5


# [v5load] replan() in four parts, so that in play on the globe it can run a part a frame
# (_replan_step): in one go it was a 35-45 ms frame every 2.5 s, and 200 ms on the first one.
var _rp_phase: int = 0
var _rp_ctxs: Array = []
var _rp_fd: Dictionary = {}
var _rp_plan: Array = []
var _rp_keys: Array = []
var _rp_spawned: int = 0


var _rp_scan: FaunaRules.CellScan  # the contexts being read


## Reads the ground near Lumi, at most budget_us this call (0: all). True when it is all read.
func _rp_contexts(budget_us: int = 0) -> bool:
	var f: HexField = world.field
	var ctxs: Array
	if f is SphereField:  # [orbB] the hub region near Lumi on the globe
		if _rp_scan == null or _rp_scan.field != f:
			_rp_scan = FaunaRules.CellScan.new(f as SphereField, _level_of, _near_cells())
		if not _rp_scan.run(budget_us):
			return false
		ctxs = _rp_scan.out
		_rp_scan = null
	else:
		ctxs = FaunaRules.contexts(f, _level_of, _near_cells())
	var fd: Dictionary = {}
	var green: int = 0
	var land: int = 0
	for c: Dictionary in ctxs:
		var h: int = int(c["hex"])
		fd[h] = _hex_c(h).distance_to(_lumi_pos)
		if dense:
			c["dense"] = true
		if int(c["level"]) >= 0:
			land += 1
			if int(c["level"]) >= 3:
				green += 1
	_green_share = float(green) / maxf(1.0, float(land))
	_rp_ctxs = ctxs
	_rp_fd = fd
	return true


func _rp_make_plan() -> void:
	if dense:
		_rp_plan = _dense_plan(_rp_ctxs, _rp_fd)
	else:
		_rp_plan = FaunaRules.plan(_rp_ctxs, regs, _night > 0.5, district_seed, _rp_fd, clarity(), _family_homes())
	if _globe and "anvil_foundry" in regs:
		_rp_plan = AnvilFauna.with_tip_herd(self, _rp_plan, _rp_ctxs)


func _rp_apply() -> void:
	_rp_ai = 0
	_desired.clear()
	_rp_apply_part(0)


var _rp_ai: int = 0  # [v6qa] the next plan entry _rp_apply_part looks at


## [v6qa] The plan's entries into _desired, at most budget_us this call (0: all). True when the
## apply is finished (the rest runs then). In one go it was a 40-100 ms frame on a big hub.
func _rp_apply_part(budget_us: int) -> bool:
	var t0: int = Time.get_ticks_usec()
	var fd: Dictionary = _rp_fd
	var plan: Array = _rp_plan
	var spawn_r: float = float(_cfg.get("spawn_radius", 55.0))
	var a0: int = _rp_ai
	while _rp_ai < plan.size():
		if (_rp_ai & 15) == 0 and BuildBudget.slice_over(t0, budget_us, _rp_ai - a0):
			return false
		var e: Dictionary = plan[_rp_ai]
		_rp_ai += 1
		if e.has("family"):
			var base: String = "family|%s|" % str(e["family"])
			if e["family"] == _just_repaired:
				e["arrival"] = true
				_just_repaired = Vector2i.MAX
			_desired[base + "0"] = e
			_desired[base + "1"] = e
			continue
		var h: int = int(e["hex"])
		if h >= 0 and float(fd.get(h, 0.0)) > spawn_r:  # (before the def lookup: most entries are far)
			continue
		var sid: String = str(e["sp"])
		var kind: String = str(FaunaRules.def(sid).get("kind", ""))
		if FaunaRules.is_group(kind):  # [wildlife] driftbells too
			_desired["%s|%d" % [sid, h]] = e
		else:
			for k: int in int(e["n"]):
				_desired["%s|%d|%d" % [sid, h, k]] = e
			for k: int in int(e.get("young", 0)):
				_desired["%s|%d|y%d" % [sid, h, k]] = e
	_rp_apply_rest()
	return true


func _rp_apply_rest() -> void:
	var ctxs: Array = _rp_ctxs
	var plan: Array = _rp_plan
	if DevHooks.has("fauna-debug"):
		var wn: int = 0
		var wc: int = 0
		var edges: int = 0
		for c: Dictionary in ctxs:
			wn += 1 if c["water"] else 0
			wc += 1 if c["water"] and c["clean"] else 0
			edges += 1 if c["edge"] else 0
		print("[fauna] plan ", plan.size(), " regs ", regs, " night ", _night, " desired ", _desired.size(), " water ", wn, " clean ", wc, " edges ", edges)
	if _cat_here():
		_desired["named_cat"] = {"sp": "cat", "hex": -2, "n": 1}
	var have: Dictionary = {}
	for a: Animal in animals:
		have[a.key] = true
		if not _desired.has(a.key) and a.state != St.LEAVE:
			_leave(a)
	_rp_keys = []
	for key: String in _desired:
		if not have.has(key):
			_rp_keys.append(key)
	_rp_spawned = 0
	_rp_ctxs = []
	_rp_fd = {}
	_rp_plan = []


var _rp_applying: bool = false


func _rp_apply_split() -> bool:
	if not _rp_applying:
		_rp_applying = true
		_rp_ai = 0
		_desired.clear()
	if _rp_apply_part(3000):
		_rp_applying = false
		return true
	return false


## Spawns the planned animals that are missing, in plan order. budget_us > 0: stop after that much
## time this call (true is returned when all are done or the round's cap is reached).
func _rp_spawn(budget_us: int) -> bool:
	var t0: int = Time.get_ticks_usec()
	var n: int = 0
	while not _rp_keys.is_empty():
		n += 1
		var key: String = _rp_keys.pop_front()
		if not _desired.has(key) or float(_cooldown.get(key, 0.0)) > 0.0:
			continue
		if DevHooks.has("fauna-debug"): print("[fauna] spawn ", key)
		if _spawn(key, _desired[key]):
			_rp_spawned += 1
		if _rp_spawned >= (40 if age < 4.0 else 12) and not dense and not DevHooks.has("fauna-look"):
			_rp_keys = []
			break
		if BuildBudget.slice_over(t0, budget_us, n):
			return false
	return true


const REPLAN_US: int = 1000  # a frame's share of a replan (one part of it may run over)


func _replan_step() -> void:
	var h: int = Hitch.t()
	var ran: int = _rp_phase  # [v6qa] the mark names the part that ran (it named the next one)
	match _rp_phase:
		1:
			if _rp_contexts(REPLAN_US):
				_rp_phase = 2
		2:
			_rp_make_plan()
			_rp_phase = 3
		3:
			if _rp_apply_split():  # [v6qa] a slice a frame
				_rp_phase = 4
		4:
			if _rp_spawn(REPLAN_US):
				_rp_phase = 0
	Hitch.mark("fauna replan %d" % ran, h)


## --fauna-dense: every qualifying hex gets the species (screenshots).
func _dense_plan(ctxs: Array, fd: Dictionary) -> Array:
	var out: Array = []
	for d: Dictionary in FaunaRules.defs():
		var used: int = 0
		var cap: int = int(d.get("cap", 99))
		if str(d.get("where", "")) == "district":
			if FaunaRules.in_region(d, regs) and FaunaRules.time_ok(d, _night > 0.5):
				out.append({"sp": d["id"], "hex": -1, "n": int((d.get("per_hex", [1, 1]) as Array)[1])})
			continue
		var order: Array = ctxs.duplicate()
		order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(fd[int(a["hex"])]) < float(fd[int(b["hex"])]))
		for c: Dictionary in order:
			if used >= cap:
				break
			if FaunaRules.suits(d, c, regs, _night > 0.5):
				var group: bool = FaunaRules.is_group(str(d.get("kind", "")))  # [wildlife]
				var n: int = int((d.get("per_hex", [1, 1]) as Array)[1])
				if not group:
					n = mini(n, cap - used)
				out.append({"sp": d["id"], "hex": int(c["hex"]), "n": n, "young": FaunaRules.young_for(d, int(c["hex"]), district_seed)})
				used += 1 if group else n
	return out


# --- Spawning ----------------------------------------------------------------------------------

var _snow: Object = null  # [rime] the base's snow under these animals (rime_life.gd Snow)


## `inland`: the caller knows that no water is near (FaunaBank.inland), so there is no slope to look up.
func _ground_y(p: Vector3, inland: bool = false) -> float:
	if _globe:  # [orbB] the globe's ground in this hub frame
		var up: Vector3 = to_global(p).normalized()
		var dip: float = 0.0 if inland else FaunaBank.of(world.field as SphereField).dip(up)
		return RIME.on_snow(self, p, to_local((world.field as SphereField).terrain.ground(up) - up * dip).y)  # [wildlife] on the beach's slope, not over it
	var lay: CityLayout = world.field.layout
	return clampf(lay.height_at(p.x, p.z), 0.0, 0.3) if lay else 0.0


# --- [orbB] The globe: Fauna sits under its hub's frame (HubFrame: site-local metres, +Y up), so
# its own positions are local; these convert at the edges. On the flat game they are identities.
var _globe: bool = false
var frame_cells := PackedInt32Array()  # the hub region's cells (globe)


func _hex_at(p: Vector3) -> int:
	return world.field.hex_at(to_global(p)) if _globe else world.field.hex_at(p)


func _hex_c(h: int) -> Vector3:
	return to_local(world.field.hex_center(h)) if _globe else world.field.hex_center(h)


## The land's own height on the globe, without the slope of a shore (that one is in _ground_y).
func _land_y(p: Vector3) -> float:
	if not _globe:
		return _ground_y(p)
	return to_local((world.field as SphereField).terrain.ground(to_global(p).normalized())).y


## The lake surface as it is drawn (flat: HexField.WATER_Y).
var _fans: Dictionary = {}  # water cell -> SphereWater.fan


func _water_y(p: Vector3) -> float:
	if _globe:
		var h: int = _hex_at(p)
		if h < 0 or not world.field.is_water(h):
			return _land_y(p) - SphereWater.BELOW_LAND
		if not _fans.has(h):
			if _fans.size() > 64:
				_fans.clear()
			var f := world.field as SphereField
			_fans[h] = SphereWater.fan(f.grid, f.terrain, h)
		var d: Vector3 = to_global(p).normalized()
		return to_local(d * SphereWater.fan_r(_fans[h], d)).y
	return HexField.WATER_Y  # (it was 0.33 m over the globe's water: swimmers hung in the air)


func _w(p: Vector3) -> Vector3:
	return to_global(p) if _globe else p


func _l(p: Vector3) -> Vector3:
	return to_local(p) if _globe else p


## [orbB] The globe: the frame's cells within spawning reach of Lumi (a flat district's worth),
## so replan's contexts skip the rest of the hub region. Recomputed as Lumi walks on.
var _near := PackedInt32Array()
var _near_at := Vector3.INF


func _near_cells() -> PackedInt32Array:
	if not _globe:
		return frame_cells
	if _near_at != Vector3.INF and _near_at.distance_to(_lumi_pos) < 8.0:
		return _near
	_near_at = _lumi_pos
	_near = PackedInt32Array()
	var r: float = float(_cfg.get("spawn_radius", 55.0)) + world.field.hex_size * 2.0
	var sf: SphereField = world.field as SphereField
	if sf:  # [v6qa] the grid's cells round Lumi that are in the region (it measured every region cell: 20-40 ms at a hub switch)
		if _frame_set.size() != frame_cells.size():
			_frame_set.clear()
			for i0: int in frame_cells.size():
				_frame_set[frame_cells[i0]] = i0
		var idx: Array[int] = []
		for h: int in sf.grid.cells_within(_w(_lumi_pos).normalized(), r + 2.0):
			if _frame_set.has(h) and _hex_c(h).distance_to(_lumi_pos) < r:
				idx.append(int(_frame_set[h]))
		idx.sort()  # the region's own order, as before (the plan's dice follow it)
		for i1: int in idx:
			_near.append(frame_cells[i1])
		return _near
	for h: int in frame_cells:
		if _hex_c(h).distance_to(_lumi_pos) < r:
			_near.append(h)
	return _near


var _frame_set: Dictionary = {}  # [v6qa]


## [orbB] The globe: rotates the hub frame's +Y onto the ground's own up at p (the frame is a
## tangent plane at the hub, about 5 degrees off at 100 m). Identity on the flat game.
## centre: the globe's middle in this frame.
func _tilt(p: Vector3, centre: Vector3) -> Basis:
	return Basis(Quaternion(Vector3.UP, (p - centre).normalized())) if _globe else Basis.IDENTITY


func _hexes() -> Variant:
	return frame_cells if _globe else world.field.hex_count()


## [wildlife] A point in the sea's open water (FaunaSea); far: FaunaSea.FAR_RINGS rings or more from land
## (a longback's water, about 25 m clear of the shore).
func sea_spot(p: Vector3, far: bool = false) -> bool:
	if not _globe:
		return false
	var sf: SphereField = world.field as SphereField
	var h: int = _hex_at(p)
	if h < 0 or not sf.is_water(h) or not open_water(p):
		return false
	var sea := FaunaSea.of(sf)
	if not sea.is_sea(h, sf.is_water, sf.grid.neighbors):
		return false
	return not far or sea.land_rings(h, sf.is_water, sf.grid.neighbors) >= FaunaSea.FAR_RINGS


## Visible lake surface: in city districts a lake hex's kerbs and lots sit above the water line,
## so only its road area shows open water.
func open_water(p: Vector3) -> bool:
	if _globe and FaunaShore.wet(self, p) < FaunaShore.AFLOAT:
		return false  # the bank of a water cell: a duck swam over the sand
	var lay: CityLayout = world.field.layout
	return lay == null or lay.wild or lay.surface_at(p.x, p.z) == CityLayout.Surface.ROAD


func _in_view(p: Vector3) -> bool:
	return _cam != null and _l(_cam.global_position).distance_to(p) < IN_VIEW_M and _cam.is_position_in_frustum(_w(p))


## TownLife and this hub's Fauna share the same tangent frame. A streamed
## site can finish loading after the frame or be replaced while it lives.
func bind_town(town: TownLife) -> void:
	if is_instance_valid(_town) and _town.block_repaired.is_connected(_on_block_repaired):
		_town.block_repaired.disconnect(_on_block_repaired)
	_town = town
	_just_repaired = Vector2i.MAX
	if _town:
		_town.block_repaired.connect(_on_block_repaired)
		_plan_t = minf(_plan_t, 0.2)


func _on_block_repaired(key: Vector2i) -> void:
	if Vector2(_lumi_pos.x, _lumi_pos.z).distance_to(Vector2(key) * CityLayout.PITCH) > CityLayout.PITCH:
		return
	_just_repaired = key
	_plan_t = minf(_plan_t, 0.2)


func _family_homes() -> Array[Vector2i]:
	var homes: Array[Vector2i] = []
	if not _globe or "city" not in regs:
		return homes
	if not is_instance_valid(_town):
		var frame := get_parent() as HubFrame
		if not frame or not frame.so or not frame.so.globe:
			return homes
		var sm: SiteManager = frame.so.globe.site_manager
		if not sm or sm.planet_id != "verdance":
			return homes
		var prefab := sm.prefab(frame.hub)
		if not prefab or not prefab.content:
			return homes
		for child in prefab.content.get_children():
			if child is VerdanceSite:
				bind_town(child.get_node_or_null("TownLife") as TownLife)
				break
	if not is_instance_valid(_town) or (_town.manager and _town.manager.planet_id != "verdance"):
		return homes
	# Derive residents on arrival too. Never replay a town's completion
	# events, or scan the whole region to find the two closest families.
	var at := Vector2(_lumi_pos.x, _lumi_pos.z)
	var here := _town.site.layout.block_key_at(at.x, at.y)
	var scores := {}
	for dx: int in range(-1, 2):
		for dz: int in range(-1, 2):
			var key := here + Vector2i(dx, dz)
			if not _town.is_repaired(key):
				continue
			var off := (at - Vector2(key) * CityLayout.PITCH).abs() - Vector2.ONE * CityLayout.PITCH * 0.5
			var d := off.max(Vector2.ZERO).length()
			if d <= 16.0:
				scores[key] = d - (8.0 if key == _just_repaired else 0.0)
				homes.append(key)
	homes.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return scores[a] < scores[b])
	if homes.size() > 2:
		homes.resize(2)
	return homes


## Site paving sits on top of the tangent ground. The yard and the raised
## kerbs of the kit plates are out of bounds (negative). The new grass can
## grow above the plates while a resident is already standing there.
func _family_floor(block: Vector2i, p: Vector3, with_grass: bool = false) -> float:
	var site := _town.site
	var at := Vector2(p.x, p.z)
	var off := (at - Vector2(block) * CityLayout.PITCH).abs()
	var d := maxf(off.x, off.y)
	var y := 0.0
	if block == Vector2i.ZERO and d < YardKeepOut.PAD_HALF_M + 0.5:
		return -1.0
	if d < Garden.LOT_HALF + 0.4:
		for lot: Dictionary in site._lots:
			if (lot["c"] as Vector2).is_equal_approx(Vector2(block) * CityLayout.PITCH):
				if d > Garden.LOT_HALF - Garden.LOT_KERB_M - 0.4:
					return -1.0
				y = Garden.PLATE_TOP
				break
	if with_grass:
		match site.layout.surface_at(p.x, p.z):
			CityLayout.Surface.SIDEWALK: y = 0.02
			CityLayout.Surface.ROAD: y = 0.03
		var lawns := site.get_node_or_null("TownLawns")
		if lawns:
			y = maxf(y, lawns.ground_lift(block, at))
	return y


## Safe for the whole shell, including on the edge of the street. On the
## globe the field itself has no CityLayout, so ask this particular town.
func _family_ground(a: Animal, p: Vector3) -> bool:
	if not is_instance_valid(_town) or not _town.is_repaired(a.block):
		return false
	var site := _town.site
	if site.layout.block_key_at(p.x, p.z) != a.block or Vector2(p.x, p.z).length() > site.town_r - 0.6:
		return false
	var h := _hex_at(p)
	if h < 0 or world.field.hex_hub[h] != 0 or world.field.is_water(h) or world.field.locked.has(h):
		return false
	if _family_floor(a.block, p) < 0.0 or not FaunaSpace.layout_ok(site.layout, p, 0.6) or near_outpost(p):
		return false
	return FaunaRules.spot_ok(world.field, _w(p), 0.48)


## Pick a place in walking view, leaving Lumi room. A smaller companion
## stays beside its adult. Never put an animal on a blocked fallback spot.
func _family_spot(a: Animal, young: bool) -> Vector3:
	if not is_instance_valid(_town):
		return Vector3.INF
	var centre := Vector2(a.block) * CityLayout.PITCH
	var edge := Vector2.ONE * (CityLayout.PITCH * 0.5 - 0.75)
	var at := Vector2(_lumi_pos.x, _lumi_pos.z).clamp(centre - edge, centre + edge)
	var radius := 4.3
	var heading := 0.0
	if _cam:
		var view: Vector3 = global_basis.inverse() * -_cam.global_basis.z
		heading = Vector2(view.x, view.z).angle()
	if young:
		var adult := animals.find_custom(func(o: Animal) -> bool: return o.block == a.block and o.state != St.LEAVE)
		if adult < 0:
			return Vector3.INF
		var home := animals[adult].home
		at = Vector2(home.x, home.z)
		radius = 1.05
	var best := Vector3.INF
	var crossing := Vector3.INF
	for i: int in 20:
		# At the middle of the yard only the last ring reaches its pavement.
		if i >= 14 and crossing != Vector3.INF:
			break
		var r := 13.0 if i >= 14 and not young else radius * (1.0 + 0.22 * (i % 4))
		var offset := Vector2.from_angle(heading + 0.55 + i * 2.4) * r
		var xz := (at + offset).clamp(centre - edge, centre + edge)
		var p := Vector3(xz.x, 0.0, xz.y)
		if _dist_xz(p) < 3.2 or (young and xz.distance_to(at) < 0.8):
			continue
		var road := _town.site.layout.surface_at(p.x, p.z) == CityLayout.Surface.ROAD
		if road and crossing != Vector3.INF:
			continue
		p.y = _ground_y(p)
		var in_view := _in_view(p)
		if (best != Vector3.INF or crossing != Vector3.INF) and not in_view:
			continue
		if not _family_ground(a, p) or not spot_free(p, a.sp, a.kind, null, a.size):
			continue
		if in_view:
			var ray := PhysicsRayQueryParameters3D.create(_cam.global_position, _w(p + Vector3.UP * 0.18), 1 | PhysLayers.PROP)
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				if not road or young:
					return p
				# Prefer the verge or a lawn to open asphalt when both are in sight.
				crossing = p
		best = p
	return crossing if crossing != Vector3.INF else best


## Short, checked strolls, both when the pair emerges and while grazing.
## A normal 14 m walk-in can cross the road into an unfinished block.
func _family_walk(a: Animal, arriving: bool = false) -> Vector3:
	for i: int in 5:
		var d := Vector2.from_angle(_rng.randf() * TAU) * _rng.randf_range(0.75, 1.35)
		var p := a.home + Vector3(d.x, 0.0, d.y)
		if arriving and (_dist_xz(p) < 3.0 or (_in_view(a.home) and not _in_view(p))):
			continue
		if not _family_ground(a, p) or not spot_free(p, a.sp, a.kind, a, a.size):
			continue
		var clear := true
		for q: Vector3 in FaunaArrival.path_points(a.pos, p, 0.4):
			if not _family_ground(a, q) or _props_blocked(q, 0.35):
				clear = false
				break
		if clear:
			p.y = _ground_y(p)
			return p
	return a.pos


## A free spot on hex h for the species (land, shore edge or water), or Vector3.INF.
func find_spot(sid: String, h: int, near: Vector3 = Vector3.INF, spread: float = -1.0) -> Vector3:
	var f: HexField = world.field
	var d: Dictionary = FaunaRules.def(sid)
	var where: String = str(d.get("where", "land"))
	var junk_ok: bool = bool(d.get("junk", false))
	var c: Vector3 = _hex_c(h) if near == Vector3.INF else near
	var rad: float = f.hex_size * 0.85 if spread < 0.0 else spread
	# Grazers and rabbits like to be among the plants.
	if near == Vector3.INF and sid in ["deer", "rabbit", "songbird", "fox"] and _rng.randf() < 0.8:
		var ps: Vector3 = _plant_near(h)
		if ps != Vector3.INF:
			c = ps
			rad = 1.6
	var best := Vector3.INF
	for i: int in 14:
		var p: Vector3 = c + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * rad
		var ph: int = _hex_at(p)
		if ph < 0:
			continue
		if where == "sea":  # [wildlife] open sea water (a longback: well clear of the land)
			if sea_spot(p, bool(d.get("open_sea", false))) and FaunaSpace.spaced_ok(p, FaunaSpace.radius_of(sid, str(d.get("kind", ""))), _others(null)):
				return Vector3(p.x, _water_y(p), p.z)
			continue
		if where == "water":
			# Open water only: kerbs and lots in a city lake hex sit above the water line.
			if f.is_water(ph) and (f.is_clean(ph) or bool(d.get("sea_ok", false))) and _hex_at(p + Vector3(0.6, 0, 0)) == ph and _hex_at(p - Vector3(0.6, 0, 0)) == ph \
					and open_water(p) and open_water(p + Vector3(0.8, 0, 0)) and open_water(p - Vector3(0.8, 0, 0)) \
					and open_water(p + Vector3(0, 0, 0.8)) and open_water(p - Vector3(0, 0, 0.8)) \
					and FaunaSpace.spaced_ok(p, FaunaSpace.radius_of(sid, str(d.get("kind", ""))), _others(null)):
				return Vector3(p.x, _water_y(p), p.z)  # [orbB]
			continue
		if f.is_water(ph):
			continue
		if near == Vector3.INF and ph != h:
			continue
		if not FaunaRules.spot_ok(f, _w(p), 0.45 if not junk_ok else 0.3, junk_ok) or near_outpost(p):
			continue
		if not spot_free(p, sid, str(d.get("kind", "")), null, 1.1):
			continue
		if where == "shore":
			# Frogs, herons and seals stand at the water's edge.
			var wet: bool = false
			for k: int in 6:
				var a: float = TAU * k / 6.0
				if f.is_water(_hex_at(p + Vector3(cos(a), 0, sin(a)) * 1.6)):
					wet = true
					break
			if not wet:
				continue
		p.y = _ground_y(p)
		if not _in_view(p):
			return p
		best = p
	return best


## A planted garden slot on hex h (Vector3.INF if none).
func _plant_near(h: int) -> Vector3:
	var g: Node = world.get("garden")
	if g == null:
		return Vector3.INF
	var slots: PackedInt32Array = (g.get("hex_slots") as Dictionary).get(h, PackedInt32Array())
	var sp_arr: PackedInt32Array = g.get("slot_species")
	var pos_arr: PackedVector3Array = g.get("slot_pos")
	var opts: Array[Vector3] = []
	for s: int in slots:
		if s < sp_arr.size() and sp_arr[s] >= 0:
			opts.append(_l(pos_arr[s]))  # [orbB] garden slots are world points
	return opts[_rng.randi() % opts.size()] if not opts.is_empty() else Vector3.INF


## Ruined outposts are full of props: animals keep out.
func near_outpost(p: Vector3) -> bool:
	var op: Node = world.get("outposts")
	if op == null:
		return false
	for o: Node3D in op.get("items"):
		if is_instance_valid(o) and OrbitUp.ground_dist(_w(p), o.global_position) < 7.5:
			return true
	return false


# --- [fauna2] Spacing: animals never overlap each other or the street furniture ----------------

## Is p free for this animal: off fences / the yard (cats may use it), clear of props (the
## occupancy grid and anything with a collider) and of every other grounded animal?
## me: the animal asking (skipped), or null for a new one.
func spot_free(p: Vector3, sid: String, kind: String, me: Animal = null, size: float = 1.0) -> bool:
	var r: float = FaunaSpace.radius_of(sid, kind) * size
	if world.field.layout and not FaunaSpace.layout_ok(world.field.layout, p, 0.6, kind == "cat"):
		return false
	if _props_blocked(p, r) or (kind in SHORE_SHY and FaunaShore.flooded(self, p)):
		return false
	return FaunaSpace.spaced_ok(p, r, _others(me))


const SHORE_SHY: Array[String] = ["quad", "deer", "hopper", "cat", "rat", "bird"]  # they keep out of the water


## Props only (grid + colliders), for animals already standing somewhere.
func _props_blocked(p: Vector3, r: float) -> bool:
	_ensure_space()
	if space.blocked(p, r + 0.12):
		return true
	return not _phys_clear(p, r + 0.05)


func _ensure_space() -> void:
	if _space_t > 0.0 and (_space_done or not space.cells.is_empty()) and (not _globe or space.center.distance_to(Vector2(_lumi_pos.x, _lumi_pos.z)) < 30.0):  # [orbB] rescan as Lumi walks on
		return
	if _space_next != null:
		return  # [v5load] a rescan is under way; the last scan serves until it is done
	_space_t = 90.0
	var sp := FaunaSpace.new()
	if _globe:  # [orbB] props in this hub frame, near Lumi only
		sp.frame = global_transform.affine_inverse()
		sp.ground_at = _ground_y
		sp.reach = float(_cfg.get("despawn_radius", 70.0)) + 12.0
		sp.center = Vector2(_lumi_pos.x, _lumi_pos.z)
	var skip: Array = [self]
	for nm: String in ["patch", "garden", "hud", "photo", "intro", "globe", "command", "pause_menu", "codex", "upgrades"]:
		var nd: Variant = world.get(nm)
		if nd is Node:
			skip.append(nd)
	var cr: Variant = world.get("_cubes_root")
	if cr is Node:
		skip.append(cr)
	# [v5load] In play on the globe, with a scan to fall back on: rescan a little a frame
	# (_space_step). The first scan, the flat game and tools scan in one go, as before.
	if _globe and _frame > 0 and space != null and (_space_done or not space.cells.is_empty()):
		sp.scan_begin(world, skip)
		_space_next = sp
		return
	space = sp
	var t0: int = Time.get_ticks_usec()
	var n: int = space.scan(world, skip)
	RIME.add_ice(self, space)
	AnvilFauna.add_hot(self, space)
	_space_done = _globe  # an empty result is a result too (it rescanned on every call)
	if DevHooks.has("fauna-debug") or DevHooks.has("fauna-report"):
		print("[fauna] space: %d props, %d cells, %d perches, %.1f ms" % [n, space.cells.size(), space.perches.size(), (Time.get_ticks_usec() - t0) / 1000.0])
		if DevHooks.has("fauna-debug"):
			var ks: Array = space.by_node.keys()
			ks.sort_custom(func(x: String, y: String) -> bool: return int(space.by_node[x]) > int(space.by_node[y]))
			for k: String in ks.slice(0, 40):
				print("[fauna]   ", k, " ", space.by_node[k])


var _space_next: FaunaSpace = null  # [v5load] the rescan in progress
var _space_done: bool = false


func _space_step() -> void:
	if _space_next == null:
		return
	var h: int = Hitch.t()
	if _space_next.scan_step(1500):
		RIME.add_ice(self, _space_next)
		AnvilFauna.add_hot(self, _space_next)
		var old: FaunaSpace = space
		space = _space_next
		_space_next = null
		_leave_lost_perches(old)
	Hitch.mark("fauna space scan", h)


## A street was repaired, a tree grew: birds whose lamp post or roof is no longer in the new scan sat on
## in the air there, asleep all night. They fly to another place.
func _leave_lost_perches(old: FaunaSpace) -> void:
	for a: Animal in animals.duplicate():
		if not a.perch or not (a.state in [St.PERCH, St.FLY]):
			continue
		var at: Vector3 = a.target if a.state == St.FLY else a.pos
		if not old.has_perch(at) or space.has_perch(at) or Vector2(at.x, at.z).distance_to(space.center) > space.reach - 6.0:
			continue  # (out at the edge the new scan may just not reach it)
		FaunaLife.end(a)
		a.perch = false
		a.home = Vector3(at.x, _ground_y(at), at.z)
		a.state = St.IDLE
		_take_off(a, false)
		if a.state != St.FLY:  # no place near: it comes back when there is one
			_leave(a)


## Physics: nothing on the static layer (buildings, hydrants, boxes, fences with colliders,
## outpost walls, crates) between knee and head height.
func _phys_clear(p: Vector3, r: float) -> bool:
	if not is_inside_tree():
		return true
	var w3: World3D = get_world_3d()
	if w3 == null or w3.direct_space_state == null:
		return true
	_cyl.radius = maxf(r, 0.08)
	_cyl.height = 1.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _cyl
	q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, p.y + 0.8, p.z))
	if _globe:  # [orbB] frame-local -> world, upright in the hub frame
		q.transform = Transform3D(global_basis.orthonormalized(), to_global(Vector3(p.x, p.y + 0.8, p.z)))
	q.collision_mask = 1 | (PhysLayers.PROP if _globe else 0)  # [orbB] the site prefabs build with prop colliders
	if not w3.direct_space_state.intersect_shape(q, 1).is_empty():
		return false
	# Nor under a low deck or in a ramp (a bridge's end over the bank): out of sight in there.
	var ray := PhysicsRayQueryParameters3D.create(_w(p + Vector3(0, DECK_M, 0)), _w(p + Vector3(0, 0.18, 0)), q.collision_mask)
	ray.hit_from_inside = true
	return w3.direct_space_state.intersect_ray(ray).is_empty()


const DECK_M: float = 2.0


## Grounded animals as Vector4(x, z, radius, 0): where they stand and where they're heading.
func _others(me: Animal) -> Array:
	var out: Array = []
	for o: Animal in animals:
		if o == me or not _grounded(o):
			continue
		var r: float = FaunaSpace.radius_of(o.sp, o.kind) * o.size
		if o.kind != "swim" and (o.act == "sleep" or o.kind == "seal"):
			r = FaunaLife.reach(self, o)  # it lies stretched out
		out.append(Vector4(o.pos.x, o.pos.z, r, 0.0))
		if o.target.distance_squared_to(o.pos) > 0.01 and o.target != Vector3.INF:
			out.append(Vector4(o.target.x, o.target.z, r, 0.0))
	return out


func _grounded(o: Animal) -> bool:
	if o.kind in ["school", "swarm", "soarer", "drift", "surfacer"] or o.state in [St.FLY, St.SOAR, St.LEAVE, St.PERCH] or o.hex == -1:  # [wildlife] drift, surfacer: in the sea
		return false
	return true


## Who is near enough to a to bump into it before the list is made again. Every animal against
## every other one was the largest part of a late world's frame (docs/qa/late_world.md).
const CLOSE_S: float = 0.5
const CLOSE_M: float = 3.0  # further than two animals close in on each other in CLOSE_S
var _close: Dictionary = {}  # Animal -> Array[Animal] (kept here: animals that hold each other are never freed)


func _close_to(a: Animal) -> Array[Animal]:
	if age < a.close_until and _close.has(a):
		return _close[a]
	var out: Array[Animal] = []
	var p: Vector3 = a.pos
	var m: float = 0.55 * a.size + CLOSE_M
	for o: Animal in animals:
		var dx: float = o.pos.x - p.x
		var dz: float = o.pos.z - p.z
		var r: float = m + 0.55 * o.size
		if dx * dx + dz * dz < r * r and o != a:
			out.append(o)
	_close[a] = out
	a.close_until = age + CLOSE_S * (0.7 + 0.3 * fposmod(a.phase, 1.0))  # not all in one frame
	return out


## _separate for an animal in play. One that stands still looks only every STILL_LOOKS updates:
## whoever walks into it steps back by itself every frame.
const STILL_LOOKS: int = 4


func _keep_apart(a: Animal) -> void:
	if a.act == "sleep" and a.kind != "swim":
		return  # a sleeper is not pushed along: the other one steps back
	if a.pos == a.still_at and a.still_n > 0:
		a.still_n -= 1
		return
	var from: Vector3 = a.pos
	_separate(a, _close_to(a))  # [fauna2]
	a.still_at = from if a.pos == from else Vector3.INF
	a.still_n = STILL_LOOKS - 1


func _girth(a: Animal) -> float:
	if a.girth < 0.0:
		a.girth = FaunaSpace.radius_of(a.sp, a.kind)
	return a.girth * a.size


## Nudges a grounded animal out of any of `others` it walked into.
func _separate(a: Animal, others: Array[Animal] = animals) -> void:
	if others.is_empty() or not _grounded(a):
		return
	var ra: float = _girth(a)
	for o: Animal in others:
		var d := Vector2(a.pos.x - o.pos.x, a.pos.z - o.pos.z)
		var mx: float = ra + 0.55 * o.size  # [orbB] cheap reject first (0.55: the largest radius_of)
		if d.x * d.x + d.y * d.y >= mx * mx:
			continue
		if o == a or not _grounded(o) or (o.kind == "swim") != (a.kind == "swim"):
			continue
		var m: float = ra + _girth(o)
		var l: float = d.length()
		if l < m:
			var push: Vector2 = (d / l if l > 0.001 else Vector2(1, 0)) * (m - l) * 0.5
			var np := Vector3(a.pos.x + push.x, a.pos.y, a.pos.z + push.y)
			if a.block != Vector2i.MAX and not _family_ground(a, np):
				continue
			if a.kind == "swim" or not _props_blocked(np, ra * 0.8):
				a.pos = np


func _spawn(key: String, e: Dictionary) -> bool:
	var sid: String = str(e["sp"])
	var d: Dictionary = FaunaRules.def(sid)
	var a := Animal.new()
	a.sp = sid
	a.kind = str(d.get("kind", "quad"))
	a.like = str(d.get("like", sid))
	a.life = d.get("life", {})
	a.voice = str(d.get("voice", ""))
	a.wears = FaunaRules.look_model(sid, PlanetCfg.current_or() if _globe else "")
	a.act_t = _rng.randf_range(2.0, 9.0)
	a.key = key
	a.hex = int(e["hex"])
	a.coat = _rng.randi() % maxi(1, (d.get("coats", ["#ffffff"]) as Array).size())
	a.size = float(d.get("scale", 1.0)) * _rng.randf_range(0.9, 1.08)
	a.phase = _rng.randf() * TAU
	var f: HexField = world.field
	var p := Vector3.INF
	var night_in: bool = a.kind == "bird" and FaunaLife.wants_perch(a.life, _night)
	if not e.has("family") and int(e.get("young", 0)) > 0 and FaunaLife.born(self, a):
		p = FaunaLife.beside_guide(self, a)
	elif e.has("family"):
		a.block = e["family"]
		var young := key.ends_with("|1")
		a.size = 0.77 if young else 1.12
		a.coat = posmod(hash([district_seed, a.block, young]), maxi(1, (d["coats"] as Array).size()))
		p = _family_spot(a, young)
		if p != Vector3.INF:
			a.hex = _hex_at(p)
	elif key == "named_cat":
		a.named = true
		a.cat_name = str(adopted_cat().get("name", "Biscuit"))
		a.coat = int(adopted_cat().get("coat", 0))
		a.size = 1.0
		_warm_done()  # [v6qa]
		p = _warm[0] if not _warm.is_empty() else Vector3(2, 0, 2)
		p.y = _ground_y(p)
		for k: int in 8:  # beside it, not in the machine
			var q: Vector3 = p + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
			q.y = _ground_y(q)
			if FaunaRules.spot_ok(f, _w(q), 0.3) and spot_free(q, a.sp, a.kind, a):
				p = q
				break
	elif a.hex == -1:
		p = Vector3.ZERO
	elif e.has("tip"):
		a.set_meta("tip_only", true)
		p = _hex_c(a.hex)  # (AnvilFauna gives it its place on the terraces, or it doesn't come)
	elif a.kind == "bird":
		var ak: String = "%s|%d" % [sid, a.hex]
		var anc: Vector3 = _anchors.get(ak, Vector3.INF)
		if anc == Vector3.INF or not FaunaRules.spot_ok(f, _w(anc), 0.4) or _props_blocked(anc, 0.1):  # a tree may have grown there
			anc = find_spot(sid, a.hex)
			_anchors[ak] = anc
		if anc != Vector3.INF:
			p = find_spot(sid, a.hex, anc, 1.6)
			if p == Vector3.INF:
				p = find_spot(sid, a.hex, anc, 3.2)  # a big flock: no two on one spot
			if p == Vector3.INF:
				p = anc
			# [fauna2] Some sit up on a lamp post, a roof edge or a tree instead.
			if p != Vector3.INF and (night_in or _rng.randf() < float(PERCH_LIKE.get(a.like, 0.0))):
				var pr: Vector3 = _pick_perch(p, FaunaLife.ROOST_M if night_in else 16.0)
				if pr != Vector3.INF:
					p = pr
					a.perch = true
				elif night_in:  # nowhere to sit up high: it stays away
					_cooldown[key] = 30.0
					return false
	else:
		p = find_spot(sid, a.hex)
	if p == Vector3.INF:
		_cooldown[key] = 6.0
		return false
	a.pos = p
	a.home = p
	a.target = p
	a.yaw = _rng.randf() * TAU
	a.fade = 0.0 if _in_view(p) else 1.0
	match a.kind:
		"school":
			for k: int in int(e["n"]):
				a.members.append([Vector3(_rng.randf_range(-0.7, 0.7), _rng.randf_range(-0.01, 0.01), _rng.randf_range(-0.9, 0.9)), _rng.randf() * TAU])
			a.pos.y = _water_y(a.pos) - (HexField.WATER_Y - 0.055) - FISH_DEEP  # [orbB] (0.055 on the flat game)
			a.state = St.SWIM
		"swarm":
			for k: int in int(e["n"]):
				a.members.append([Vector3(_rng.randf_range(-1.2, 1.2), _rng.randf_range(0.0, 0.5), _rng.randf_range(-1.2, 1.2)), _rng.randf() * TAU])
			a.pos = _swarm_center(a)
			a.home = a.pos
			a.fade = 1.0
		"soarer":
			a.state = St.SOAR
			a.home = Vector3.ZERO
			a.alt = _rng.randf_range(16.0, 30.0)
			a.target = Vector3(_rng.randf_range(18.0, 34.0), 0, _rng.randf_range(0.08, 0.14) * (1 if _rng.randf() < 0.7 else -1))
			a.fade = 1.0
			if a.like == "glasswing":
				_glasswing_pair(a)  # [wildlife]
		"drift":  # [wildlife] driftbells: a loose group just under the sea's surface
			for k: int in int(e["n"]):
				var ang: float = _rng.randf() * TAU
				var rr: float = sqrt(_rng.randf()) * 2.6
				a.members.append([Vector3(cos(ang) * rr, -_rng.randf_range(0.0, 0.22), sin(ang) * rr), _rng.randf() * TAU])
			a.alt = DRIFT_DEPTH
			a.pos.y = _water_y(a.pos) - a.alt
			a.base = _rng.randf() * TAU  # the current's heading
			a.state = St.SWIM
			a.t = _rng.randf_range(8.0, 20.0)
			a.yaw = _rng.randf() * TAU
		"surfacer":  # [wildlife] the longback: down below first, up in a while
			a.state = St.IDLE
			a.bob = LONGBACK_DEEP
			a.pos.y = _water_y(a.pos)  # [wildlife] at the water line: the draw adds a.bob (it was counted twice)
			a.t = _rng.randf_range(12.0, 40.0)  # the first time a little sooner than the usual 40-90 s
			a.fade = 1.0
		"skitter":  # [wildlife] sand skippers
			a.state = St.IDLE
			a.t = _rng.randf_range(0.5, 3.0)
		"swim":
			a.state = St.SWIM
		"bird":
			a.state = St.PERCH if a.perch else St.PECK
			var soar: int = int(d.get("soar", 0))
			if soar > 0 and int(key.get_slice("|", 2)) < 1 and _count_state(sid, St.SOAR) < soar:
				a.state = St.SOAR
				a.home = _hex_c(a.hex)
				a.alt = _rng.randf_range(7.0, 12.0)
				a.target = Vector3(_rng.randf_range(8.0, 16.0), 0, _rng.randf_range(0.25, 0.4))
			elif a.fade < 1.0:
				# In view: fly in and land instead of popping up.
				a.fade = 1.0
				a.state = St.FLY
				a.target = p
				a.pos = p + Vector3(_rng.randf_range(-8, 8), _rng.randf_range(5, 8), _rng.randf_range(-8, 8))
				a.alt = 1.0
			elif a.perch and FaunaLife.bedtime(a.life, _night, false):
				a.act = "sleep"
		"cat":
			a.state = St.SIT
			a.t = _rng.randf_range(2.0, 6.0)
			_attach_rig(a, "cat")
			a.anchor = Node3D.new()
			a.anchor.name = "CatAnchor"
			add_child(a.anchor)
			a.anchor.position = a.pos  # [orbB] (identical on the flat game)
			var ints: Node = world.get("interactables")
			if ints:
				var aa: Animal = a
				var entry: Dictionary = ints.call("register", a.anchor, 1.9, func() -> String: return _pet_prompt(aa), func() -> void: pet(aa), func() -> bool: return _pet_enabled(aa))
				entry["low"] = true  # a machine, the rocket or the bin in reach keeps E (story/interactables.gd)
		_:
			a.state = St.IDLE
			a.t = _rng.randf_range(1.0, 4.0)
			if a.like == "mossback":
				a.base = _rng.randf() * TAU  # [wildlife] its own tuck length
			var skinned: String = FaunaRules.rig_of(sid, hash(a.key) % 3 == 0 and int(e.get("young", 0)) == 0)
			if skinned != "":
				_attach_rig(a, skinned)
	if a.block != Vector2i.MAX:
		# On a return visit the adult watches Lumi while the little one eats.
		a.state = St.GRAZE if key.ends_with("|1") else St.IDLE
		if a.state == St.IDLE:
			a.yaw = atan2(p.x - _lumi_pos.x, p.z - _lumi_pos.z) + 0.55
		if e.get("arrival", false):
			a.pos = _family_walk(a, true)
			a.state = St.WALK
			a.t = 0.65 if key.ends_with("|1") else 0.0
			var to := a.home - a.pos
			a.yaw = atan2(-to.x, -to.z)
	elif not a.young:  # (a young one follows its mother in)
		FaunaArrival.begin(self, a)  # [wildlife] in view or near Lumi: walks in to its spot (fauna/fauna_arrival.gd)
	if a.sp in AnvilFauna.OWN and not AnvilFauna.begin(self, a):  # Anvil's bats, moths, kestrels ... find their chimney or lamp
		if a.rig:
			a.rig.queue_free()
		_cooldown[key] = float(AnvilFauna.AGAIN_S.get(a.sp, 20.0))
		return false
	animals.append(a)
	return true


## [fauna2] Gives an animal its skinned model, when one is built for it.
func _attach_rig(a: Animal, model: String) -> void:
	if DevHooks.has("fauna-no-rig"):
		return
	var r: FaunaRig = FaunaRig.make(model)
	if r == null:
		return
	add_child(r)
	r.position = a.pos  # [orbB]
	if model == "cat":
		r.set_coat(FaunaRig.CAT_COATS[a.coat % FaunaRig.CAT_COATS.size()])
	r.set_look(FaunaRules.look(a.sp, PlanetCfg.current_or() if _globe else ""))
	a.rig = r


## [skins] The land's height knows nothing of what was laid on it, so animals waded through a yard's slabs
## up to the belly. One ray under each that is near enough to see, when it has moved on a little.
const STEP_MAX: float = 0.42
const STEP_SEEN_M: float = 30.0


func _step_up(a: Animal, cam_at: Vector3) -> void:
	if not _grounded(a) or a.kind == "swim":
		a.step = 0.0
		a.step_to = 0.0
		a.step_at = Vector3.INF
		return
	if not is_inside_tree() or cam_at == Vector3.INF or _w(a.pos).distance_squared_to(cam_at) > STEP_SEEN_M * STEP_SEEN_M:
		return
	if a.step_at.distance_squared_to(a.pos) > 0.01:
		var new: bool = a.step_at == Vector3.INF
		a.step_at = a.pos
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(_w(a.pos + Vector3(0, STEP_MAX, 0)), _w(a.pos), PhysLayers.WORLD | PhysLayers.PROP)) if space else {}
		a.step_to = 0.0
		if not hit.is_empty() and (hit["normal"] as Vector3).dot((_w(a.pos + Vector3.UP) - _w(a.pos)).normalized()) > 0.8:
			a.step_to = clampf(_l(hit["position"]).y - a.pos.y, 0.0, STEP_MAX)
		a.step_to = maxf(a.step_to, OutpostPad.stand_height(get_tree(), _w(a.pos)))
		if new:
			a.step = a.step_to
	if a.step != a.step_to:
		a.step = lerpf(a.step, a.step_to, 0.3) if absf(a.step - a.step_to) > 0.004 else a.step_to
		a.fresh = true


## [fauna2] Poses a rigged animal from its state: the action, its speed, eyes and head look.
func _drive_rig(a: Animal, xf: Transform3D, dt: float) -> void:
	var r: FaunaRig = a.rig
	r.transform = xf if a.kind == "cat" else Transform3D(xf.basis, Vector3(xf.origin.x, a.pos.y + minf(a.bob, 0.0), xf.origin.z))  # the gallop has its own bounds
	var spd: float = 0.0
	if a.rig_prev != Vector3.INF and dt > 0.0001:
		spd = Vector2(a.pos.x - a.rig_prev.x, a.pos.z - a.rig_prev.z).length() / dt
	a.rig_prev = a.pos
	var closed: float = 0.0
	var look: bool = true
	if a.kind != "cat":
		# Deer and foxes: idle, walk, gallop, grazing. [a6] A gait plays at ground speed / the speed
		# it was keyed for (FaunaRig.gait_speed), so feet do not slide.
		var gs: float = a.size
		var lying: String = FaunaLife.lying(self, a)
		match (a.state if lying == "" else -1):
			-1:
				r.play(lying, 1.0, 1.1)
				look = false
			St.GRAZE:
				r.play("Eating", 1.0, 0.6)
				look = false
			St.FLEE:
				r.play("Gallop", clampf(spd / maxf(FaunaRig.gait_speed(r.id, "Gallop") * gs, 0.1), 0.6, 1.5), 0.2)
				look = false
			St.SLEEP when r.anim and r.anim.has_animation("Lie"):  # legs folded under it
				r.play("Lie", 1.0, 1.4)
				look = false
			_:
				if spd > 2.0:
					r.play("Gallop", clampf(spd / maxf(FaunaRig.gait_speed(r.id, "Gallop") * gs, 0.1), 0.6, 1.5), 0.25)
				elif spd > 0.05:
					r.play("Walk", clampf(spd / maxf(FaunaRig.gait_speed(r.id, "Walk") * gs, 0.1), 0.5, 1.6), 0.35)
				elif a.state == St.SIT:
					r.play("Sit", 1.0, 0.8)
				elif a.state == St.SLEEP and r.anim.has_animation("Rest"):  # lies down properly, its own look round
					r.play("Rest", 1.0, 1.4)
					look = false
				else:
					r.play("Idle", 1.0, 0.5)
		r.set_eyes_closed(1.0 if a.act == "sleep" and lying != "Rest" and a.life.get("sleep") != "heat" else 0.0)
		r.look(a.head_yaw * 0.7 if look else 0.0, 0.0)
		r.advance(dt)
		return
	match a.state:
		St.SIT:
			r.play("Sit")
		St.GROOM:
			r.play("Groom")
			look = false
		St.SLEEP:
			r.play("Sleep", 1.0, 0.6)
			closed = 1.0
			look = false
		St.PET:
			r.play("Pet")
			closed = 1.0
		_:
			if spd > 0.75:
				r.play("Trot", clampf(spd / maxf(FaunaRig.gait_speed("cat", "Trot") * a.size, 0.1), 0.6, 1.6), 0.2)
			elif spd > 0.06:
				r.play("Walk", clampf(spd / maxf(FaunaRig.gait_speed("cat", "Walk") * a.size, 0.1), 0.5, 1.7), 0.3)
			else:
				r.play("Sit" if a.state == St.SIT else "Idle")
	r.set_eyes_closed(closed)
	r.look(a.head_yaw if look else 0.0, clampf(a.head_pitch * 0.5, -0.12, 0.35) if look else 0.0)  # a cat looks up a little, not at the sky
	r.advance(dt)


func _count_state(sid: String, st: int) -> int:
	var n: int = 0
	for a: Animal in animals:
		if a.sp == sid and a.state == st:
			n += 1
	return n


func _leave(a: Animal) -> void:
	if a.hold:
		return  # dev: a posed animal stays for its frame (tools/fauna_tour.sh)
	FaunaLife.end(a)
	a.state = St.LEAVE
	a.t = 0.0
	if a.block != Vector2i.MAX:
		a.target = a.pos  # fade here instead of crossing an untested street
		return
	if a.anchor:
		var ints: Node = world.get("interactables")
		if ints:
			ints.call("unregister", a.anchor)
	match a.kind:
		"bird", "soarer", "heron":
			a.vel = Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized() * 5.0 + Vector3(0, 3.0, 0)
		"rat":
			a.target = _toward_junk(a.pos)
		"skitter", "drift", "surfacer":  # [wildlife] they fade (or go down) where they are
			a.target = a.pos
		_:
			var away: Vector3 = (a.pos - _lumi_pos)
			away.y = 0.0
			a.target = a.pos + (away.normalized() if away.length() > 0.1 else Vector3.FORWARD) * 8.0


func _remove(a: Animal) -> void:
	if a.rig:
		a.rig.queue_free()
		a.rig = null
	if a.anchor:
		var ints: Node = world.get("interactables")
		if ints:
			ints.call("unregister", a.anchor)
		a.anchor.queue_free()
		a.anchor = null
	a.mate = null
	_close.erase(a)
	animals.erase(a)


func _toward_junk(p: Vector3) -> Vector3:
	var f: HexField = world.field
	var best: Vector3 = p + Vector3(6, 0, 0)
	var bd: float = INF
	for h: int in (_near_cells() if _globe else _hexes()):  # [v6qa] on the globe the cells round Lumi (the whole hub region, each rat that left: 70-170 ms)
		if not f.is_clean(h) and not f.is_water(h) and f.hex_hub[h] == 0:
			var d: float = _hex_c(h).distance_to(p)
			if d < bd:
				bd = d
				best = _hex_c(h)
	return best


func _build_warm_spots() -> void:
	_warm.clear()
	var f: HexField = world.field
	var comp: Node3D = world.get("composter") as Node3D
	if comp:
		_warm.append(_l(comp.global_position) + Vector3(1.2, 0, 0.8))
	var dep: Node3D = world.get("depot") as Node3D
	if dep:
		_warm.append(_l(dep.global_position) + Vector3(-1.4, 0, 1.0))
	for h: int in _hexes():
		if f.hex_hub[h] != 0:
			_warm.append(_hex_c(h) + Vector3(_rng.randf_range(-3, 3), 0, _rng.randf_range(-3, 3)))
	# [v6qa] The ground and blocked checks below were 30 ms in a hub switch: in play they run a slice
	# a frame (_process), and anything that reads the spots first finishes them (_warm_done). The dice
	# above are thrown here as before, so the spots and every later draw are the same.
	_warm_pend = _warm.duplicate()
	_warm.clear()
	_warm_i = _warm_pend.size() - 1
	if not (BuildBudget.current != null and BuildBudget.current.play_slice_us > 0):
		_warm_done()


var _warm_pend: Array[Vector3] = []  # [v6qa]
var _warm_i: int = -1


## [v6qa] The warm spots' checks, at most budget_us (0: all). The list is published when all are done.
func _warm_step(budget_us: int) -> void:
	if _warm_i < 0 and _warm_pend.is_empty():
		return
	var t0: int = Time.get_ticks_usec()
	var f: HexField = world.field
	var n: int = 0
	while _warm_i >= 0:
		if BuildBudget.slice_over(t0, budget_us, n):
			return
		var i: int = _warm_i
		_warm_i -= 1
		n += 1
		var w: Vector3 = _warm_pend[i]
		w.y = _ground_y(w)
		_warm_pend[i] = w
		if not FaunaRules.spot_ok(f, _w(w), 0.4) or (is_inside_tree() and _props_blocked(w, 0.3)):  # [fauna2]
			_warm_pend.remove_at(i)
	_warm = _warm_pend
	_warm_pend = []


func _warm_done() -> void:
	_warm_step(0)


# --- Frame update ------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _warm_i >= 0 or not _warm_pend.is_empty():  # [v6qa]
		_warm_step(3000)
	if world == null or world.get("patch") == null:
		return
	_frame += 1
	age += delta
	var patch: Node3D = world.patch
	var pv: Vector3 = patch.get("velocity") if patch.get("velocity") != null else Vector3.ZERO
	_lumi_speed = Vector2(pv.x, pv.z).length()
	_lumi_pos = _l(patch.global_position)
	_still_t = _still_t + delta if _lumi_speed < 0.4 else 0.0
	still_s = _still_t  # [v9s] the bird clock thins calls while Lumi stands still
	_cam = get_viewport().get_camera_3d()
	_night = night_amount()
	for k: String in _cooldown.keys():
		_cooldown[k] = float(_cooldown[k]) - delta
		if float(_cooldown[k]) <= 0.0:
			_cooldown.erase(k)
	_space_t -= delta
	_feed_tick(delta)
	_plan_t -= delta
	if _plan_t <= 0.0:
		_plan_t = 2.5
		if _globe and not dense and not DevHooks.has("fauna-look"):
			if _rp_phase == 0:
				_rp_phase = 1  # [v5load] a part a frame
				_read_planet_clean()
		else:
			replan()
	if _rp_phase > 0:
		_replan_step()
	_space_step()
	var despawn_r: float = float(_cfg.get("despawn_radius", 70.0))
	var cam_p: Vector3 = _l(_cam.global_position) if _cam else _lumi_pos
	for i: int in range(animals.size() - 1, -1, -1):
		var a: Animal = animals[i]
		a.acc += delta
		var turn: int = (_frame + i) % 6
		var third: bool = turn % 3 == 0
		if third and a.hex >= 0 and (a.home if a.kind in ["soarer", "surfacer"] else a.pos).distance_to(_lumi_pos) > despawn_r:  # [wildlife] circlers and longbacks by the spot they keep to
			_remove(a)
			continue
		if not third and not FaunaClip.smooth and FaunaLife.still_asleep(a):
			continue  # it only breathes: every 3rd frame shows the same
		if not FaunaClip.smooth and turn != 0:  # [wildlife] a clip (dev) updates every frame
			var cam_d: float = a.pos.distance_to(cam_p)
			var far: bool = cam_d > UPDATE_FAR
			if far and not third:
				continue
			if _globe and (far or not third) and a.pos.distance_to(_lumi_pos) > 10.0 \
					and not (cam_d < IN_VIEW_M and _cam != null and _cam.is_position_in_frustum(_w(a.pos))):
				continue  # [orbB] offscreen and not by Lumi: every 3rd frame (far: every 6th)
			if turn % 2 == 1 and cam_d > CALM_M and a.mate == null and (a.state in CALM or (a.state == St.WALK and (a.kind == "bird" or a.like == "mossback"))):
				continue
		var dt: float = minf(a.acc, 0.25)
		a.acc = 0.0
		if a.state != St.LEAVE:  # (one that leaves fades out in _update_leave)
			a.fade = minf(a.fade + dt * 1.6, 1.0)
		a.fresh = true
		a.rig_dt += dt
		_update(a, dt)
		if a.anchor:
			a.anchor.position = a.pos  # [orbB] (identical on the flat game)
	_draw_all()
	_sightings_tick(delta)
	_ambience(delta)
	if not _look_done and DevHooks.has("fauna-look"):
		_dev_look()
	if DevHooks.has("cat-probe"):
		_dev_cat_probe(delta)
	if DevHooks.has("fauna-callcount"):  # [fauna2] dev: bird calls per real minute
		var now_s: float = Time.get_ticks_msec() * 0.001
		if not has_meta("cc_t0"):
			set_meta("cc_t0", now_s)
			set_meta("cc_n0", calls_played)
		elif now_s - float(get_meta("cc_t0")) >= 60.0:
			var birds: int = 0
			for b: Animal in animals:
				birds += 1 if b.kind in ["bird", "heron", "swim"] else 0
			print("[fauna] bird calls: %d in the last minute (%d birds/ducks, night %.1f)" % [calls_played - int(get_meta("cc_n0")), birds, _night])
			set_meta("cc_t0", now_s)
			set_meta("cc_n0", calls_played)
	if DevHooks.has("fauna-native-watch"):  # [wildlife] dev: where Verdance's own animals are, every few seconds
		_dev_native_watch(delta)
	if DevHooks.has("fauna-acts") and _frame % 60 == 0:  # dev: what they are doing (fauna/fauna_life.gd)
		var acts: Dictionary = {}
		for a: Animal in animals:
			var what: String = "%s %s" % [a.sp, a.act if a.act != "" else St.keys()[a.state].to_lower()]
			acts[what] = int(acts.get(what, 0)) + 1
		print("[acts] %.0f s, night %.2f: %s" % [age, _night, str(acts)])
	if DevHooks.has("fauna-report") and not has_meta("reported"):
		if age > DevHooks.get_f("fauna-report", 8.0):
			set_meta("reported", true)
			print("[fauna] ", census())


## Species -> live count (for tests and --fauna-report).
func census() -> Dictionary:
	var out: Dictionary = {}
	for a: Animal in animals:
		if a.state == St.LEAVE:
			continue
		out[a.sp] = int(out.get(a.sp, 0)) + (a.members.size() if not a.members.is_empty() else 1)
	return out


func _face(a: Animal, dir: Vector3, dt: float, rate: float = 6.0) -> void:
	if Vector2(dir.x, dir.z).length() < 0.001:
		return
	a.yaw = lerp_angle(a.yaw, atan2(-dir.x, -dir.z), minf(dt * rate, 1.0))


## Moves toward a.target at speed; returns true on arrival.
func _step(a: Animal, speed: float, dt: float, stop: float = 0.15) -> bool:
	var to: Vector3 = a.target - a.pos
	to.y = 0.0
	var d: float = to.length()
	if d <= stop:
		return true
	var mv: float = minf(speed * dt, d)
	var np: Vector3 = a.pos + to / d * mv
	if a.kind != "swim" and a.kind != "school":
		# [a6] A thin prop (a lamp post, a bollard) between here and the target: the end points and
		# the middle were free, the line was not. Stop in front of it; never when already inside
		# something (it must be able to walk out).
		if space != null and a.alt <= 0.01:
			var r: float = FaunaSpace.radius_of(a.sp, a.kind) * a.size * 0.6
			if (space.blocked(np, r) and not space.blocked(a.pos, r)) or _wall_ahead(a, to / d, d, mv):
				a.target = a.pos
				return true
		var inland: bool = not _globe or FaunaBank.of(world.field as SphereField).inland(_hex_at(np))
		var w: float = 0.0 if inland else FaunaShore.wet(self, np)
		if w > 0.35:
			var down: float = FaunaShore.low(self, np, w)
			if a.kind in SHORE_SHY and down < -FaunaShore.DRY_M - 0.02 and w > FaunaShore.wet(self, a.pos):  # at the water's edge
				a.target = a.pos
				return true
			np.y = _land_y(np) + maxf(down, -FaunaShore.DEEP_M)
		else:
			np.y = _ground_y(np, inland)
	a.pos = np
	_face(a, to, dt)
	return false


## A house, a fence or a big machine right in front of a walking animal. The prop grid knows none of
## them, only the end of a walk was looked at, so animals ran through walls. One ray for every
## WALL_EVERY_M walked, and at each turn; it reaches past the next one.
const WALL_EVERY_M: float = 0.5
const KNEE := Vector3(0, 0.45, 0)  # over kerbs and steps


func _wall_ahead(a: Animal, dir: Vector3, left: float, mv: float) -> bool:
	a.wall_m -= mv
	if a.wall_m > 0.0 and a.wall_dir.dot(dir) > 0.9:
		return false
	var r: float = FaunaSpace.radius_of(a.sp, a.kind) * a.size
	if not _line_clear(a.pos, a.pos + dir * (minf(WALL_EVERY_M + 0.1, left) + r)):
		a.wall_m = 0.0  # it looks again before the next step
		return true
	a.wall_m = WALL_EVERY_M
	a.wall_dir = dir
	return false


## Nothing solid between two places on the ground, at an animal's height; it follows the ground in steps
## of 5 m. (A place inside a solid body counts as open: whoever got in there can walk out.)
func _line_clear(from: Vector3, to: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var w3: World3D = get_world_3d()
	if w3 == null or w3.direct_space_state == null:
		return true
	var n: int = maxi(1, ceili(from.distance_to(to) / 5.0))
	var at: Vector3 = from
	for i: int in n:
		var next: Vector3 = from.lerp(to, float(i + 1) / n)
		next.y = _ground_y(next)
		var ray := PhysicsRayQueryParameters3D.create(_w(at + KNEE), _w(next + KNEE), 1 | (PhysLayers.PROP if _globe else 0))
		if not w3.direct_space_state.intersect_ray(ray).is_empty():
			return false
		at = next
	return true


func _look_at_lumi(a: Animal, dt: float, amount: float = 1.0) -> void:
	var to: Vector3 = _lumi_pos - a.pos
	var want: float = wrapf(atan2(-to.x, -to.z) - a.yaw, -PI, PI)
	a.head_yaw = lerpf(a.head_yaw, clampf(want, -1.1, 1.1) * amount, minf(dt * 4.0, 1.0))


func _relax_head(a: Animal, dt: float) -> void:
	a.head_yaw = lerpf(a.head_yaw, 0.0, minf(dt * 3.0, 1.0))


## Lumi is close (or rushing at it): a reason to bolt.
func _scared(a: Animal, r: float) -> bool:
	if a.fed_t > 0.0 or age < a.cornered_until:
		return false
	if a.act == "to_watch":
		r = minf(r, float(a.life.get("watch_m", 3.0)) - 0.4)  # it comes nearer than it lets him come
	var d: float = Vector2(a.pos.x - _lumi_pos.x, a.pos.z - _lumi_pos.z).length()
	return d < r or (_lumi_speed > 3.0 and d < r * 1.9)


## Dry ground at p for a land animal, the bank of a water cell too (one that already stands in water may
## go anywhere).
func _dry(a: Animal, p: Vector3, from: Vector3) -> bool:
	return a.kind in ["heron", "frog", "swim"] or not _in_water(p) or _in_water(from)


func _in_water(p: Vector3) -> bool:
	return world.field.is_water(_hex_at(p)) and not FaunaShore.beach(self, p)


func _flee_target(a: Animal, dist: float) -> Vector3:
	var away: Vector3 = a.pos - _lumi_pos
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else Vector3.FORWARD
	var junk_ok: bool = a.kind == "rat"
	for k: int in 7 + 13:  # away from him; with walls on that side a shorter way, past him if need be
		var i: int = k if k < 7 else k - 7
		var ang: float = (i + 1) / 2 * 0.5 * (1.0 if i % 2 == 0 else -1.0)
		var p: Vector3 = a.pos + away.rotated(Vector3.UP, ang) * dist * (1.0 if k < 7 else 0.4)
		if FaunaRules.spot_ok(world.field, _w(p), 0.35, junk_ok) and (a.kind != "rat" or _hex_at(p) >= 0) and _dry(a, p, a.pos) and _line_clear(a.pos, p) and spot_free(p, a.sp, a.kind, a, a.size):
			p.y = _ground_y(p)
			return p
	if _line_clear(a.pos, a.pos + away * 1.5):
		return a.pos + away * 1.5
	a.cornered_until = age + 1.0
	return a.pos


func _wander_target(a: Animal, r: float) -> Vector3:
	var junk_ok: bool = a.kind == "rat"
	for k: int in 6:
		var p: Vector3 = a.home + Vector3(_rng.randf_range(-r, r), 0, _rng.randf_range(-r, r))
		var mid: Vector3 = (p + a.pos) * 0.5
		if FaunaRules.spot_ok(world.field, _w(p), 0.35, junk_ok) and FaunaRules.spot_ok(world.field, _w(mid), 0.25, junk_ok) and _dry(a, p, a.pos) and _dry(a, mid, a.pos) and not near_outpost(p) \
				and not (a.kind == "seal" and FaunaLife.crowded(self, a, p)) and spot_free(p, a.sp, a.kind, a, a.size) and not _props_blocked(mid, FaunaSpace.radius_of(a.sp, a.kind) * 0.7 * a.size) and _line_clear(a.pos, p):
			p.y = _ground_y(p)
			return p
	return a.pos


## The nearest free ground round an animal that stands in something (a.pos when there is none in 4 m).
func _way_out(a: Animal) -> Vector3:
	var turn: float = float(hash(a.key) % 16)  # a flock does not all go one way
	for ring: int in range(1, 9):
		for k: int in 8:
			var p: Vector3 = a.pos + Vector3.FORWARD.rotated(Vector3.UP, TAU * (float(k) + turn / 16.0) / 8.0) * 0.5 * float(ring)
			if FaunaRules.spot_ok(world.field, _w(p), 0.35) and spot_free(p, a.sp, a.kind, a, a.size):
				p.y = _ground_y(p)
				return p
	return a.pos


## Their a.t is the time since they began (added up in _update_soar and _update_leave), not a countdown.
const COUNTS_UP: Array[int] = [St.SOAR, St.LEAVE]


func _update(a: Animal, dt: float) -> void:
	if a.hold or not (a.state in COUNTS_UP):
		a.t -= dt
	a.fed_t = maxf(0.0, a.fed_t - dt)
	a.sound_t -= dt
	# Dev: hold a posed animal still for screenshots.
	if a.hold:
		_hold_pose(a, dt)
		return
	if a.sp in TIDE.OWN and TIDE.update(self, a, dt):  # Tidewell's cormorants, flamingos, pelicans, crabs
		return
	if a.sp in AnvilFauna.OWN and AnvilFauna.step(self, a, dt):  # Anvil's bats, moths, kestrels, jackdaws, goats
		return
	if a.state == St.LEAVE:
		if not a.life.is_empty():
			FaunaLife.settle(a, dt)
		_update_leave(a, dt)
		return
	if a.has_meta("arrive") and FaunaArrival.step(self, a, dt):  # [wildlife] still walking in to its spot
		return
	# Never stand in junk: a stray piece moves the animal on.
	a.check_t -= dt
	if a.check_t <= 0.0:
		a.check_t = 1.0 + _rng.randf()
		if a.kind in ["quad", "deer", "hopper", "cat", "lizard", "frog", "seal", "heron", "skitter"] or (a.kind == "bird" and a.state != St.FLY and a.state != St.SOAR and a.state != St.PERCH):  # [wildlife] skitter
			if a.block != Vector2i.MAX:
				if not _family_ground(a, a.pos) or _props_blocked(a.pos, 0.3 * a.size):
					_leave(a)
					return
			elif (not FaunaRules.spot_ok(world.field, _w(a.pos), 0.2, false) and not FaunaShore.beach(self, a.pos)) or _props_blocked(a.pos, FaunaSpace.radius_of(a.sp, a.kind) * a.size * 0.8):
				FaunaLife.end(a)  # not a place to lie or to drink
				a.target = _wander_target(a, 4.0)
				if a.target == a.pos:  # its own ground is under a bush that grew: no way starts there
					a.target = _way_out(a)
				a.state = St.WALK
	if a.kind != "school" and a.kind != "swarm":
		_keep_apart(a)
	if FaunaLife.step(self, a, dt):  # asleep, drinking, at play, watching Lumi
		return
	if a.like in OchreLife.KINDS and OchreLife.update(self, a, dt):  # jerboas, sandgrouse
		return
	match a.kind:
		"cat": _update_cat(a, dt)
		"bird", "heron": _update_bird(a, dt)
		"soarer": _update_soar(a, dt)
		"school": _update_school(a, dt)
		"swarm": _update_swarm(a, dt)
		"swim": _update_swim(a, dt)
		"hopper", "frog": _update_hopper(a, dt)
		"skitter": _update_skitter(a, dt)  # [wildlife] sand skippers
		"drift": _update_drift(a, dt)  # [wildlife] driftbells
		"surfacer": _update_surfacer(a, dt)  # [wildlife] the longback
		_:
			if a.like == "mossback":
				_update_mossback(a, dt)  # [wildlife]
			elif a.like == "penguin":
				RIME.penguin(self, a, dt)
			else:
				_update_walker(a, dt)


func _update_leave(a: Animal, dt: float) -> void:
	a.t += dt
	match a.kind:
		"bird", "soarer", "heron":
			a.pos += a.vel * dt
			a.vel.y = minf(a.vel.y + dt * 0.5, 3.5)
			a.phase += dt * 22.0
			a.gait = 0.9
			_face(a, a.vel, dt)
		"school", "swarm", "swim", "drift":  # [wildlife] drift
			a.fade -= dt * 0.6
		"surfacer":  # [wildlife] a longback leaves by going down
			a.bob = maxf(a.bob - dt * 0.8, LONGBACK_DEEP)
			a.pos.y = _water_y(a.pos)  # [wildlife] at the water line: the draw adds a.bob (it was counted twice)
			a.pitch = lerpf(a.pitch, 0.2, minf(dt, 1.0))
			if a.bob <= LONGBACK_DEEP + 0.01:
				a.fade = 0.0
		_:
			var arrived: bool = _step(a, 3.2 if a.kind != "seal" else 0.6, dt)
			a.phase += dt * 14.0
			a.gait = 0.6
			if arrived:
				a.fade -= dt * 2.0
	if a.t > 9.0:  # still in sight: it does not go out like a lamp
		a.fade -= dt * 1.5
	# (not _in_view: that one ends at 30 m, and a crane far off in the picture is still seen)
	if a.fade <= 0.0 or (a.t > 1.5 and not (_cam != null and _cam.is_position_in_frustum(_w(a.pos)))):
		_remove(a)


# --- Behaviours --------------------------------------------------------------------------------

## Foxes, deer, lizards, rats, seals: idle / walk / graze / flee.
func _update_walker(a: Animal, dt: float) -> void:
	var walk_s: float = 0.7
	var run_s: float = 4.5
	var scare: float = 4.0
	var cyc: float = 7.0
	match a.kind:
		"deer":
			walk_s = 0.55
			run_s = 6.0
			scare = 5.5
			cyc = 5.0
		"rat":
			walk_s = 1.6
			run_s = 3.8
			scare = 2.6
			cyc = 26.0
		"lizard":
			walk_s = 1.2
			run_s = 3.5
			scare = 1.8
			cyc = 30.0
		"seal":
			walk_s = 0.25
			run_s = 0.6
			scare = 2.5
			cyc = 3.0
		_:
			if a.like == "fennec":
				scare = 3.2
	scare = float(FaunaRules.def(a.sp).get("scare", scare))  # a tamer (or shyer) one than its kind
	if a.state != St.FLEE and _scared(a, scare):
		a.state = St.FLEE
		a.target = _flee_target(a, 10.0 if a.kind == "deer" else 5.0)
		a.t = 4.0
		if a.kind == "seal" and a.sound_t <= 0.0:
			a.sound_t = _rng.randf_range(8.0, 18.0)  # [v9s] was a fixed 6 s
			_sound_at("seal", a.pos, -6.0)
	match a.state:
		St.FLEE:
			var arrived: bool = _step(a, run_s, dt, 0.3)
			a.phase += dt * run_s * cyc * 0.55
			a.gait = lerpf(a.gait, 0.85 if a.kind == "deer" else 0.6, minf(dt * 6.0, 1.0))
			a.head_pitch = lerpf(a.head_pitch, -0.15, dt * 4.0)
			if a.kind == "deer":
				a.bob = absf(sin(a.phase * 0.5)) * 0.22  # graceful bounds
				a.tail = 0.7
			if arrived or a.t <= 0.0:
				a.state = St.IDLE
				a.t = _rng.randf_range(2.5, 5.0)
				a.home = a.pos
		St.WALK:
			var arrived2: bool = _step(a, walk_s, dt)
			a.phase += dt * walk_s * cyc
			a.gait = lerpf(a.gait, 0.45, minf(dt * 5.0, 1.0))
			a.head_pitch = lerpf(a.head_pitch, 0.3 if a.kind == "deer" else 0.0, dt * 2.0)
			if arrived2:
				a.state = St.GRAZE if a.kind in ["deer", "rat"] or _rng.randf() < 0.4 else St.IDLE
				a.t = _rng.randf_range(3.0, 8.0) if a.kind != "lizard" else _rng.randf_range(6.0, 14.0)
		St.GRAZE:
			a.gait = lerpf(a.gait, 0.0, minf(dt * 5.0, 1.0))
			var down: float = 1.15 if a.kind == "deer" else 0.6
			a.head_pitch = lerpf(a.head_pitch, down + sin(Time.get_ticks_msec() * 0.003 + a.phase) * 0.06, dt * 2.5)
			_relax_head(a, dt)
			if a.kind == "deer" and _lumi_dist(a) < scare * 1.8:
				a.state = St.IDLE  # alert: head up, watch
				a.t = 3.0
			if a.t <= 0.0:
				_next_idle(a)
		_:
			a.gait = lerpf(a.gait, 0.0, minf(dt * 5.0, 1.0))
			a.head_pitch = lerpf(a.head_pitch, -0.1 if a.kind == "deer" else 0.0, dt * 3.0)
			if _lumi_dist(a) < 11.0:
				_look_at_lumi(a, dt, 0.8)
			else:
				a.head_yaw = lerpf(a.head_yaw, sin(Time.get_ticks_msec() * 0.0007 + a.phase) * 0.6, dt)
			a.tail = 0.25 if a.kind in ["quad"] else 0.1
			if a.t <= 0.0:
				_next_idle(a)
	if a.state != St.FLEE:
		a.bob = lerpf(a.bob, 0.0, minf(dt * 6.0, 1.0))


func _next_idle(a: Animal) -> void:
	if _rng.randf() < 0.55:
		a.target = _wander_target(a, 5.0 if a.kind != "rat" else 3.0)
		a.state = St.WALK
	else:
		a.state = St.GRAZE if a.kind in ["deer", "rat"] and _rng.randf() < 0.7 else St.IDLE
		a.t = _rng.randf_range(2.0, 6.0)


func _lumi_dist(a: Animal) -> float:
	return Vector2(a.pos.x - _lumi_pos.x, a.pos.z - _lumi_pos.z).length()


## Rabbits and frogs move in hops.
func _update_hopper(a: Animal, dt: float) -> void:
	var frog: bool = a.kind == "frog"
	var scare: float = 2.2 if frog else 3.5
	if a.state != St.FLEE and _scared(a, scare):
		a.state = St.FLEE
		a.t = 3.0
		if frog:
			# Into the water with a plop; it comes back later.
			var f: HexField = world.field
			for k: int in 12:
				var ang: float = TAU * k / 12.0
				var p: Vector3 = a.pos + Vector3(cos(ang), 0, sin(ang)) * 1.4
				if f.is_water(_hex_at(p)):
					a.target = p
					break
			if a.target == a.pos or not f.is_water(_hex_at(a.target)):
				a.target = _flee_target(a, 2.0)
		else:
			a.target = _flee_target(a, 7.0)
	var moving: bool = a.state in [St.FLEE, St.WALK]
	if moving:
		var spd: float = (3.8 if a.state == St.FLEE else 1.2) * (0.7 if frog else 1.0)
		a.phase += dt * (11.0 if a.state == St.FLEE else 7.0)
		var air: float = maxf(sin(a.phase), 0.0)
		a.bob = air * (0.16 if frog else 0.12)
		a.gait = 0.7 * air
		var arrived: bool = _step(a, spd * (0.4 + air), dt, 0.2)
		if frog and a.state == St.FLEE and world.field.is_water(_hex_at(a.pos)):
			Vfx.burst("soil", _w(a.pos + Vector3(0, 0.12, 0)), Color(0.7, 0.85, 1.0, 0.8), 0.25)
			_cooldown[a.key] = 40.0
			_remove(a)
			return
		if arrived or (a.state == St.FLEE and a.t <= 0.0):
			if a.state == St.FLEE:
				a.home = a.pos
			a.state = St.IDLE
			a.t = _rng.randf_range(2.0, 6.0)
	else:
		a.bob = lerpf(a.bob, 0.0, minf(dt * 10.0, 1.0))
		a.gait = 0.0
		a.head_pitch = lerpf(a.head_pitch, (0.45 if a.state == St.GRAZE else 0.0), dt * 3.0)
		if a.t <= 0.0:
			if _rng.randf() < 0.5:
				a.state = St.WALK
				a.target = _wander_target(a, 2.5 if frog else 4.0)
			else:
				a.state = St.GRAZE if not frog and _rng.randf() < 0.6 else St.IDLE
				a.t = _rng.randf_range(2.0, 7.0)
		if frog and a.sound_t <= 0.0:
			a.sound_t = _rng.randf_range(4.0, 11.0) * (0.6 if _night > 0.5 else 1.0)
			if _lumi_dist(a) < 18.0:
				_sound_at("frog", a.pos, -8.0)


## Ground birds: peck, toddle, take off as a flock when Lumi comes through, land somewhere else.
func _update_bird(a: Animal, dt: float) -> void:
	var heron: bool = a.kind == "heron"
	if a.state == St.SOAR:
		_update_soar(a, dt)
		return
	if a.state == St.FLY:
		a.phase += dt * float(a.life.get("flap", 9.0 if heron else (16.0 if a.like == "pigeon" or a.like == "gull" else 24.0)))
		var to: Vector3 = a.target - a.pos
		var hd: float = Vector2(to.x, to.z).length()
		if a.alt > 0.5:
			# Climbing / cruising: circle out then head for the landing spot.
			var want := Vector3(to.x, 0, to.z).normalized() * FaunaArrival.landing_speed(hd, 5.0 if not heron else 3.0)  # [wildlife] eases off to land softly
			var cruise: float = maxf(a.alt * 4.0, 2.5)
			want.y = clampf((a.target.y + cruise) - a.pos.y, -2.5, 3.0)
			if hd < 6.0:
				want.y = clampf((a.target.y + hd * 0.35) - a.pos.y, -3.0, 1.0)
			a.vel = a.vel.lerp(want, minf(dt * FaunaArrival.landing_turn(hd), 1.0))  # [wildlife]
			a.pos += a.vel * dt
			a.gait = 0.95 if a.vel.y > -0.4 else 0.25
			if a.life.has("flap"):  # an owl: a few deep beats to rise, then it glides
				a.gait = lerpf(a.gait, 0.7 if a.vel.y > 0.6 else 0.05, 0.93)
			_face(a, a.vel, dt, 4.0)
			a.roll = lerpf(a.roll, clampf(wrapf(atan2(-a.vel.x, -a.vel.z) - a.yaw, -PI, PI) * 2.0, -0.6, 0.6), dt * 3.0)
			if FaunaArrival.touched_down(hd, a.pos.y - a.target.y):  # [wildlife] (was within 0.4 m)
				a.pos = a.target
				a.state = St.PERCH if a.perch else St.PECK
				a.alt = 0.0
				a.roll = 0.0
				a.home = a.pos
				a.t = _rng.randf_range(1.0, 3.0)
		return
	if a.state == St.PERCH:
		_update_perch(a, dt)
		return
	# On the ground.
	var scare: float = 3.2 if a.like == "pigeon" else (4.2 if heron else 3.6)
	if _scared(a, scare):
		_take_off(a, true)
		return
	a.phase += dt * 6.0
	match a.state:
		St.WALK:
			var arrived: bool = _step(a, 0.45 if not heron else 0.3, dt, 0.08)
			a.gait = 0.55
			a.phase += dt * 6.0
			# Pigeons bob their heads as they walk.
			a.head_pitch = sin(a.phase * 2.0) * (0.25 if a.like == "pigeon" else 0.1)
			if arrived:
				a.state = St.PECK
				a.t = _rng.randf_range(1.0, 4.0)
		St.PECK:
			a.gait = 0.0
			var k: float = fmod(Time.get_ticks_msec() * 0.001 * (2.2 if not heron else 0.4) + a.phase, 3.0)
			a.head_pitch = (1.1 if k < 0.35 else 0.0) if not heron else (1.0 if k < 0.2 else -0.1)
			if a.t <= 0.0:
				if _rng.randf() < 0.6:
					a.state = St.WALK
					a.target = _wander_target(a, 1.5 if not heron else 2.0)
				else:
					a.state = St.IDLE
					a.t = _rng.randf_range(1.0, 3.0)
		_:
			a.gait = 0.0
			a.head_pitch = lerpf(a.head_pitch, -0.1, dt * 5.0)
			a.head_yaw = sin(Time.get_ticks_msec() * 0.002 + a.phase * 3.0) * 0.7
			if a.t <= 0.0:
				a.state = St.PECK
				a.t = _rng.randf_range(1.5, 4.0)
				# Now and then a songbird flits to another spot.
				if a.like == "songbird" and _rng.randf() < 0.25:
					_take_off(a, false)
	if a.sound_t <= 0.0:
		a.sound_t = _rng.randf_range(3.0, 9.0)
		var dl: float = _lumi_dist(a)
		if a.like == "songbird" and dl < 28.0:
			a.sound_t = _rng.randf_range(4.0, 12.0)
			_sound_at("song", a.pos, -10.0)
		elif a.like == "pigeon" and dl < 12.0 and _rng.randf() < 0.5:
			_sound_at("coo", a.pos, -10.0)
		elif a.like == "sparrow" and dl < 14.0 and _rng.randf() < 0.5:
			_sound_at("chirp", a.pos, -12.0)
		elif a.like == "gull" and dl < 25.0 and _rng.randf() < 0.3:
			_sound_at("gull", a.pos, -10.0)


## [fauna2] Up on a perch: look about, sing, now and then drop to the ground or hop to another.
func _update_perch(a: Animal, dt: float) -> void:
	a.gait = 0.0
	a.phase += dt * 2.0
	var high: float = a.pos.y - _ground_y(a.pos)
	if high < 2.2 and _scared(a, 2.6):
		_take_off(a, true)
		return
	a.head_yaw = sin(Time.get_ticks_msec() * 0.0016 + a.phase * 3.0) * 0.9
	a.head_pitch = lerpf(a.head_pitch, -0.15 + sin(Time.get_ticks_msec() * 0.0011 + a.phase) * 0.2, dt * 3.0)
	a.tail = 0.15
	if a.sound_t <= 0.0:
		a.sound_t = _rng.randf_range(3.0, 8.0)
		var dl: float = _lumi_dist(a)
		if a.like == "songbird" and dl < 30.0:
			_sound_at("song", a.pos, -8.0)
		elif a.like == "sparrow" and dl < 16.0 and _rng.randf() < 0.6:
			_sound_at("chirp", a.pos, -11.0)
		elif a.like == "pigeon" and dl < 14.0 and _rng.randf() < 0.4:
			_sound_at("coo", a.pos, -11.0)
	if a.t <= 0.0:
		a.t = _rng.randf_range(6.0, 16.0)
		if _rng.randf() < 0.3:
			_take_off(a, false)


## A free perch near p (not one another bird sits on or is heading to), or Vector3.INF.
func _pick_perch(p: Vector3, r: float) -> Vector3:
	_ensure_space()
	var taken: Array = []
	for o: Animal in animals:
		if o.perch:
			taken.append(o.target if o.state == St.FLY else o.pos)
	var opts: Array[Vector3] = space.free_perches(p, r, taken)
	return opts[_rng.randi() % opts.size()] if not opts.is_empty() else Vector3.INF


func _take_off(a: Animal, scared: bool) -> void:
	if str(a.life.get("perch", "")) == "only":
		FaunaLife.glide(self, a)
		return
	var away: Vector3 = a.pos - _lumi_pos
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else Vector3.FORWARD.rotated(Vector3.UP, _rng.randf() * TAU)
	var dist: float = _rng.randf_range(10.0, 20.0) if scared else _rng.randf_range(3.0, 6.0)
	var land: Vector3 = Vector3.INF
	var f: HexField = world.field
	for k: int in 16 if scared else 8:
		var p: Vector3 = a.pos + away.rotated(Vector3.UP, _rng.randf_range(-0.9, 0.9)) * dist
		if k >= 8:  # not far enough out is clean yet: nearer by, to any side but his
			p = a.pos + away.rotated(Vector3.UP, _rng.randf_range(-PI, PI)) * _rng.randf_range(5.0, 10.0)
			if _dist_xz(p) < 6.0:
				continue
		var h: int = _hex_at(p)
		if h >= 0 and (f.is_clean(h) or f.hex_hub[h] != 0) and FaunaRules.spot_ok(f, _w(p), 0.4) and spot_free(p, a.sp, a.kind, a, a.size):
			p.y = _ground_y(p)
			land = p
			break
	var ground: Vector3 = land  # where the flock comes down, also when this one picks a perch
	var sat: bool = a.perch
	a.perch = false
	# [fauna2] Perching species often head for a lamp post or a roof edge instead.
	if _rng.randf() < float(PERCH_LIKE.get(a.like, 0.0)) * (1.4 if scared else 1.0):
		var pr: Vector3 = _pick_perch(land if land != Vector3.INF else a.pos, 10.0)
		if pr != Vector3.INF:
			land = pr
			a.perch = true
	if land == Vector3.INF:  # no room anywhere (it used to land where it stood, on a perch's height too)
		a.perch = sat
		a.t = _rng.randf_range(4.0, 9.0)
		if scared:  # away with it, and back in a while
			_sound_at("flutter", a.pos, -13.0)
			_cooldown[a.key] = 20.0
			_leave(a)
		return
	a.state = St.FLY
	a.target = land
	a.alt = 1.0 if scared else 0.6
	a.vel = away * 2.0 + Vector3(0, 3.5, 0)
	if scared:
		_sound_at("flutter", a.pos, -13.0)
		if a.sp == "ptarmigan":
			RIME.snow(self, a.pos)
		# The flock goes together.
		var taken: Array[Vector3] = [land]
		for o: Animal in animals:
			if o != a and o.sp == a.sp and o.state != St.FLY and o.state != St.LEAVE and o.state != St.SOAR and o.pos.distance_to(a.pos) < 6.0:
				var spot: Vector3 = _flock_spot(o, ground, taken)
				if spot == Vector3.INF:
					continue  # it finds its own way when Lumi comes near it
				taken.append(spot)
				o.target = spot
				o.perch = false
				o.state = St.FLY
				o.alt = 1.0
				o.vel = away * _rng.randf_range(1.5, 2.5) + Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(3.0, 4.2), _rng.randf_range(-0.5, 0.5))


## Where one of a flock comes down when it was scared up: its own free place near `ground` (INF: the
## flock found none), or INF. It used to be the first bird's own spot, and when that was a lamp or a
## roof, the ground under it: in the post or inside the house.
func _flock_spot(o: Animal, ground: Vector3, taken: Array[Vector3]) -> Vector3:
	if ground != Vector3.INF:
		for k: int in 8:
			var r: float = 1.2 + 0.2 * k
			var p: Vector3 = ground + Vector3(_rng.randf_range(-r, r), 0, _rng.randf_range(-r, r))
			p.y = _ground_y(p)
			if taken.all(func(t: Vector3) -> bool: return t.distance_to(p) > 0.4) and FaunaRules.spot_ok(world.field, _w(p), 0.3) and spot_free(p, o.sp, o.kind, o, o.size):
				return p
	return Vector3.INF


## Circling high: cradle cranes, soaring gulls. target = (radius, -, angular speed).
func _update_soar(a: Animal, dt: float) -> void:
	if a.like == "glasswing":
		_update_glide(a, dt)  # [wildlife]
		return
	a.t += dt
	var r: float = a.target.x
	var w: float = a.target.z
	var ang: float = a.phase * 0.0 + a.t * w + float(hash(a.key) % 628) * 0.01
	var c: Vector3 = a.home
	a.pos = c + Vector3(cos(ang) * r, a.alt + sin(a.t * 0.3 + a.phase) * 1.5, sin(ang) * r)
	var tangent := Vector3(-sin(ang), 0, cos(ang)) * signf(w)
	a.yaw = atan2(-tangent.x, -tangent.z)
	a.roll = -0.35 * signf(w)
	# Slow flaps, long glides.
	var cyc: float = fmod(a.t + a.phase, 8.0)
	a.gait = 0.55 if cyc < 2.2 else 0.04
	a.phase += dt * (5.0 if cyc < 2.2 else 0.5)
	if a.like == "gull" and a.sound_t <= 0.0:
		a.sound_t = _rng.randf_range(8.0, 18.0)
		if _lumi_dist(a) < 30.0:
			_sound_at("gull", a.pos, -12.0)


## [a6] How far under the old swimming depth the fish keep: a dorsal fin stood out of the water before.
const FISH_DEEP: float = 0.07

## Fish: a school drifts around the lake hex, darts away when Lumi comes close.
func _update_school(a: Animal, dt: float) -> void:
	var f: HexField = world.field
	var dart: bool = _scared(a, 3.5)
	if dart and a.state != St.FLEE:
		a.state = St.FLEE
		a.t = 1.3
		var away: Vector3 = a.pos - _lumi_pos
		away.y = 0.0
		a.target = a.pos + away.normalized() * 4.0
	var spd: float = 3.2 if a.state == St.FLEE else 0.4
	var to: Vector3 = a.target - a.pos
	to.y = 0.0
	if to.length() < 0.4 or a.t <= -6.0 or (a.state == St.FLEE and a.t <= 0.0):
		a.state = St.SWIM
		a.t = 0.0
		var nt: Vector3 = find_spot(a.sp, a.hex) if a.hex >= 0 else a.pos
		a.target = nt if nt != Vector3.INF else a.home
	var ahead: Vector3 = a.pos + to.normalized() * 0.8
	if not f.is_water(_hex_at(ahead)) or not open_water(ahead):
		a.target = a.home
		to = a.target - a.pos
		to.y = 0.0
	if to.length() > 0.01:
		a.vel = a.vel.lerp(to.normalized() * spd, minf(dt * (5.0 if a.state == St.FLEE else 1.2), 1.0))
	a.pos += a.vel * dt
	a.pos.y = _water_y(a.pos) - (HexField.WATER_Y - 0.055) - FISH_DEEP  # [orbB]
	a.phase += dt * (25.0 if a.state == St.FLEE else 7.0)
	a.gait = 0.9 if a.state == St.FLEE else 0.35
	_face(a, a.vel, dt, 3.0)


## Bees around flowers, fireflies drifting over Thriving ground at night.
func _update_swarm(a: Animal, dt: float) -> void:
	if a.like == "bee":
		a.state = St.IDLE
		var to: Vector3 = a.target - a.pos
		if to.length() < 0.2 or a.t < -5.0:
			a.t = 0.0
			a.target = _swarm_center(a)
		a.pos += to.limit_length(dt * 0.8)
	a.phase += dt


func _swarm_center(a: Animal) -> Vector3:
	var f: HexField = world.field
	if a.like == "bee":
		var g: Node = world.get("garden")
		if g:
			var slots: PackedInt32Array = (g.get("hex_slots") as Dictionary).get(a.hex, PackedInt32Array())
			var sp_arr: PackedInt32Array = g.get("slot_species")
			var pos_arr: PackedVector3Array = g.get("slot_pos")
			var opts: Array[Vector3] = []
			for s: int in slots:
				if s < sp_arr.size() and sp_arr[s] >= 0:
					opts.append(_l(pos_arr[s]))  # [orbB] garden slots are world points
			if not opts.is_empty():
				return opts[_rng.randi() % opts.size()] + Vector3(0, 0.45, 0)
	var p: Vector3 = find_spot(a.sp, a.hex) if a.hex >= 0 else Vector3.INF
	return (p if p != Vector3.INF else _hex_c(a.hex)) + Vector3(0, 0.4 if a.like == "bee" else 0.6, 0)


## Ducks paddle and dabble; turtles cruise slowly with their heads up.
func _update_swim(a: Animal, dt: float) -> void:
	var f: HexField = world.field
	var duck: bool = a.like == "duck"
	if _scared(a, 3.0) and a.state != St.FLEE:
		if duck and _lumi_speed > 3.0 and _rng.randf() < 0.5:
			_sound_at("quack", a.pos, -6.0)
			_sound_at("flutter", a.pos, -14.0)
			a.vel = Vector3(0, 3.0, 0)
		a.state = St.FLEE
		a.t = 3.0
		var away: Vector3 = a.pos - _lumi_pos
		away.y = 0.0
		a.target = a.pos + away.normalized() * 3.5
	var to: Vector3 = a.target - a.pos
	to.y = 0.0
	var at_crumbs: bool = a.fed_t > 0.0 and f.is_water(_hex_at(a.target)) and open_water(a.target)  # [fauna2]
	if not at_crumbs and (not f.is_water(_hex_at(a.target)) or not open_water(a.target) or to.length() < 0.3 or a.t < -10.0):
		var nt: Vector3 = find_spot(a.sp, a.hex) if a.hex >= 0 else a.pos
		a.target = nt if nt != Vector3.INF else a.pos
		a.t = 0.0
		if a.state == St.FLEE:
			a.state = St.SWIM
		elif duck and _rng.randf() < 0.3:
			a.state = St.GRAZE  # dabbling: tail up
			a.t = 2.5
	var spd: float = (1.4 if a.state == St.FLEE else 0.3) * (0.5 if not duck else 1.0)
	if a.state != St.GRAZE:
		a.pos += to.limit_length(spd * dt)
		_face(a, to, dt, 2.0)
	elif a.t <= 0.0:
		a.state = St.SWIM
	a.pos.y = _water_y(a.pos) + (-0.05 if duck else -0.075) * a.size  # [orbB]
	a.phase += dt * 3.0
	a.bob = sin(a.phase) * 0.008
	a.head_pitch = lerpf(a.head_pitch, 1.3 if a.state == St.GRAZE else 0.0, dt * 5.0)
	a.tail = 0.3
	if duck and a.sound_t <= 0.0:
		a.sound_t = _rng.randf_range(6.0, 16.0)
		if _lumi_dist(a) < 16.0:
			_sound_at("quack", a.pos, -10.0)


# --- [wildlife] Verdance's own animals -----------------------------------------------------------

## A native species' sound (the ids come with the sounds branch: glasswing_call, mossback_tuck,
## skipper_click, longback_breath); silent while the game has no such sound.
func _native_sound(id: String, p: Vector3, db: float) -> void:
	if Audio.has_sound(id):
		_sound_at(id, p, db)


func _dist_xz(p: Vector3) -> float:
	return Vector2(p.x - _lumi_pos.x, p.z - _lumi_pos.z).length()


## Glasswings circle as a pair over the restored ground they came to: both share the centre (their
## hex), the radius, the turn and the clock (Fauna's age), the second a little behind, out and up.
func _glasswing_pair(a: Animal) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([district_seed, a.sp, a.hex])
	var second: bool = int(a.key.get_slice("|", 2)) % 2 == 1
	a.home = _hex_c(a.hex) if a.hex >= 0 else Vector3.ZERO
	a.alt = r.randf_range(19.0, 26.0) + (1.8 if second else 0.0)
	var w: float = r.randf_range(0.045, 0.07) * (1.0 if r.randf() < 0.5 else -1.0)
	a.target = Vector3(r.randf_range(11.0, 16.0) + (1.4 if second else 0.0), 0.3 if second else 0.0, w)  # radius, lag (rad), turn (rad/s)
	a.base = r.randf() * TAU
	a.phase = a.base + (0.6 if second else 0.0)
	a.sound_t = r.randf_range(25.0, 70.0)
	a.fade = 0.0  # a slow fade in (a pair can come and go as Lumi walks on)


## A glasswing: very slow wide circles high up, long glides with a few slow wingbeats now and then
## (the pair beats together: the same clock), the odd call.
func _update_glide(a: Animal, dt: float) -> void:
	var r: float = a.target.x
	var w: float = a.target.z
	var ang: float = a.base + age * w - a.target.y * signf(w)
	a.pos = a.home + Vector3(cos(ang) * r, a.alt + sin(age * 0.11 + a.base) * 1.2, sin(ang) * r)
	var tangent := Vector3(-sin(ang), 0, cos(ang)) * signf(w)
	a.yaw = atan2(-tangent.x, -tangent.z)
	a.roll = -0.22 * signf(w)
	var flap: bool = fmod(age + a.base * 3.0, 18.0) < 1.8
	a.gait = lerpf(a.gait, 0.45 if flap else 0.03, minf(dt * 3.0, 1.0))
	a.phase += dt * (3.2 if flap else 0.35)
	if a.sound_t <= 0.0:
		a.sound_t = _rng.randf_range(50.0, 120.0)
		if a.key.get_slice("|", 2) == "0" and _lumi_dist(a) < 40.0:
			_native_sound("glasswing_call" if a.sp == a.like else a.voice, a.pos, -12.0)


## Mossbacks graze slowly and often. Lumi close by doesn't send one running: it tucks into its shell,
## stays tucked a few seconds after he has gone, then comes out, looks round and wanders on.
const MOSSBACK_TUCK_M: float = 2.8


func _update_mossback(a: Animal, dt: float) -> void:
	var dl: float = _lumi_dist(a)
	var tuck_m: float = float(a.life.get("tuck_m", MOSSBACK_TUCK_M))
	var walk_s: float = float(a.life.get("walk", 0.22))
	var near: bool = dl < tuck_m or (_lumi_speed > 3.0 and dl < tuck_m * 1.7)
	if near:
		if a.state != St.TUCK:
			a.state = St.TUCK
			a.target = a.pos
			if a.sound_t <= 0.0:
				a.sound_t = _rng.randf_range(20.0, 45.0)
				if a.voice == "":  # one with a voice of its own has no shell to knock
					_native_sound("mossback_tuck", a.pos, -14.0)
		a.t = 3.5 + fposmod(a.base, 2.0)  # out again this long after Lumi has gone
	match a.state:
		St.TUCK:
			a.gait = lerpf(a.gait, 0.0, minf(dt * 8.0, 1.0))
			a.head_pitch = lerpf(a.head_pitch, 0.0, minf(dt * 6.0, 1.0))
			_relax_head(a, dt)
			if not near and a.t <= 0.0:
				a.state = St.IDLE
				a.t = _rng.randf_range(2.0, 4.0)
		St.WALK:
			if a.block != Vector2i.MAX and a.t > 0.0:
				_look_at_lumi(a, dt, 0.5)
				return
			var arrived: bool = _step(a, walk_s, dt)
			a.phase += dt * walk_s * (8.6 if walk_s < 0.3 else 26.0)  # (a small one trips along)
			a.gait = lerpf(a.gait, 0.35, minf(dt * 3.0, 1.0))
			a.head_pitch = lerpf(a.head_pitch, 0.2, dt * 2.0)
			if arrived:
				a.state = St.GRAZE if _rng.randf() < 0.75 else St.IDLE
				a.t = _rng.randf_range(5.0, 12.0)
		St.GRAZE:
			a.gait = lerpf(a.gait, 0.0, minf(dt * 4.0, 1.0))
			a.head_pitch = lerpf(a.head_pitch, 0.7 + sin(age * 1.4 + a.phase) * 0.07, dt * 2.0)
			_relax_head(a, dt)
			if a.t <= 0.0:
				_mossback_next(a)
		_:
			a.gait = lerpf(a.gait, 0.0, minf(dt * 4.0, 1.0))
			a.head_pitch = lerpf(a.head_pitch, 0.0, dt * 2.0)
			if dl < 8.0:
				_look_at_lumi(a, dt, 0.5)
			else:
				_relax_head(a, dt)
			if a.t <= 0.0:
				_mossback_next(a)
	a.tail = 0.1
	a.bob = 0.0


func _mossback_next(a: Animal) -> void:
	if _rng.randf() < 0.45:
		a.target = _family_walk(a) if a.block != Vector2i.MAX else _wander_target(a, 3.5)
		a.state = St.WALK
	else:
		a.state = St.GRAZE if _rng.randf() < 0.7 else St.IDLE
		a.t = _rng.randf_range(4.0, 10.0)


## Sand skippers: short sideways scuttles in bursts of one to three, a pause between bursts. Lumi
## within SKIP_SCARE_M sends one quickly to the water's edge (or away from him), where it stops.
## Never into the water, junk or props. a.base: scuttles left in this burst.
const SKIP_SCARE_M: float = 3.0


func _update_skitter(a: Animal, dt: float) -> void:
	if a.state != St.FLEE and _scared(a, SKIP_SCARE_M):
		a.state = St.FLEE
		a.target = _skitter_escape(a)
		a.t = 2.5
		a.base = 0.0
		if a.sound_t <= 0.0:
			a.sound_t = _rng.randf_range(15.0, 40.0)
			_native_sound("skipper_click", a.pos, -16.0)
	match a.state:
		St.FLEE, St.WALK:
			var fast: bool = a.state == St.FLEE
			var to: Vector3 = a.target - a.pos
			var yaw0: float = a.yaw
			var arrived: bool = _step(a, 2.4 if fast else 0.8, dt, 0.06)
			a.yaw = yaw0
			_skitter_face(a, to, dt)
			a.phase += dt * (34.0 if fast else 22.0)
			a.gait = 0.8
			if arrived or a.t <= 0.0:
				if fast:
					a.home = a.pos
				a.state = St.IDLE
				a.t = _rng.randf_range(0.15, 0.5) if a.base > 0.0 else _rng.randf_range(2.0, 6.0) * (1.5 if fast else 1.0)
		_:
			a.gait = lerpf(a.gait, 0.0, minf(dt * 10.0, 1.0))
			if a.t <= 0.0:
				if a.base <= 0.0:
					a.base = float(_rng.randi_range(1, 3))
				a.base -= 1.0
				a.target = _skitter_hop(a)
				a.state = St.WALK
				a.t = 1.5
	a.bob = 0.0


## Sideways: the skipper turns its side, not its head, to where it goes (whichever side is nearer).
func _skitter_face(a: Animal, to: Vector3, dt: float) -> void:
	if Vector2(to.x, to.z).length() < 0.01:
		return
	var mv: float = atan2(-to.x, -to.z)
	var c1: float = mv + PI * 0.5
	var c2: float = mv - PI * 0.5
	var want: float = c1 if absf(angle_difference(a.yaw, c1)) < absf(angle_difference(a.yaw, c2)) else c2
	a.yaw = lerp_angle(a.yaw, want, minf(dt * 10.0, 1.0))


## A spot a skipper may stand on: dry land, clean ground, no junk, prop or other animal.
func _skitter_ok(a: Animal, p: Vector3) -> bool:
	var h: int = _hex_at(p)
	if h < 0 or world.field.is_water(h):
		return false
	if not FaunaRules.spot_ok(world.field, _w(p), 0.12) or near_outpost(p):
		return false
	if not spot_free(p, a.sp, a.kind, a, a.size):
		return false
	return not space.blocked((p + a.pos) * 0.5, FaunaSpace.radius_of(a.sp, a.kind) * 0.7 * a.size)


## Water within r of p (the shore strip the skippers keep to).
func _wet_near(p: Vector3, r: float) -> bool:
	for k: int in 6:
		var ang: float = TAU * k / 6.0
		if world.field.is_water(_hex_at(p + Vector3(cos(ang), 0, sin(ang)) * r)):
			return true
	return false


## The next short sideways scuttle (0.3-0.9 m), back toward home when it has strayed.
func _skitter_hop(a: Animal) -> Vector3:
	var side := Vector3(cos(a.yaw), 0, -sin(a.yaw))  # the body's right (it faces -Z)
	if side.dot(a.home - a.pos) < 0.0 and a.pos.distance_to(a.home) > 2.5:
		side = -side
	for k: int in 6:
		var dir: Vector3 = (side if k % 2 == 0 else -side).rotated(Vector3.UP, _rng.randf_range(-0.4, 0.4))
		var p: Vector3 = a.pos + dir * _rng.randf_range(0.3, 0.9)
		if p.distance_to(a.home) < 4.0 and _skitter_ok(a, p) and _wet_near(p, 2.6):
			p.y = _ground_y(p)
			return p
	return a.pos


## Away from Lumi to the water's edge (dry land with the water just beyond), else just away.
func _skitter_escape(a: Animal) -> Vector3:
	var away: Vector3 = a.pos - _lumi_pos
	away.y = 0.0
	away = away.normalized() if away.length() > 0.05 else Vector3.FORWARD
	var best := Vector3.INF
	var bd: float = INF
	for k: int in 12:
		var dir := Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0))
		if dir.dot(away) < -0.2:
			continue
		for step: float in [0.8, 1.4, 2.0, 2.6]:
			var q: Vector3 = a.pos + dir * step
			if world.field.is_water(_hex_at(q)):
				break
			if world.field.is_water(_hex_at(q + dir * 0.45)):
				if step < bd and _skitter_ok(a, q):
					best = q
					bd = step
				break
	if best == Vector3.INF:
		for k: int in 5:
			var ang: float = float((k + 1) >> 1) * 0.5 * (1.0 if k % 2 == 0 else -1.0)
			var q2: Vector3 = a.pos + away.rotated(Vector3.UP, ang) * 2.2
			if _skitter_ok(a, q2):
				best = q2
				break
	if best == Vector3.INF:
		return a.pos
	best.y = _ground_y(best)
	return best


## Driftbells: a loose group just under the sea's surface, carried slowly round the spot they came
## to by a gentle current (the same for the whole group), pulsing slowly. They keep to open sea
## water and sink a little deeper while Lumi is close. a.alt: depth under the surface; a.base: the
## current's heading.
const DRIFT_DEPTH: float = 0.28


func _update_drift(a: Animal, dt: float) -> void:
	var to: Vector3 = a.target - a.pos
	to.y = 0.0
	if a.t <= 0.0 or to.length() < 0.5:
		a.t = _rng.randf_range(14.0, 30.0)
		var nt: Vector3 = find_spot(a.sp, a.hex) if a.hex >= 0 else Vector3.INF
		a.target = nt if nt != Vector3.INF else a.home
		to = a.target - a.pos
		to.y = 0.0
	if to.length() > 0.01 and not sea_spot(a.pos + to.normalized() * 2.0):
		a.target = a.home
		to = a.target - a.pos
		to.y = 0.0
	var cur := Vector3(cos(age * 0.013 + a.base), 0, sin(age * 0.013 + a.base)) * 0.04
	var want: Vector3 = (to.normalized() * 0.12 if to.length() > 0.01 else Vector3.ZERO) + cur
	a.vel = a.vel.lerp(want, minf(dt * 0.4, 1.0))
	var np: Vector3 = a.pos + a.vel * dt
	if sea_spot(np):
		a.pos = np
	else:
		a.vel = Vector3.ZERO
	a.alt = lerpf(a.alt, DRIFT_DEPTH + (0.25 if _lumi_dist(a) < 3.0 else 0.0), minf(dt * 0.8, 1.0))
	a.pos.y = _water_y(a.pos) - a.alt
	a.phase += dt * 1.5  # the slow pulse
	a.gait = 0.5
	if a.vel.length() > 0.02:
		_face(a, a.vel, dt, 0.5)


## The longback: one big animal far out in the open sea. Down below for 40-90 s, then up slowly (its
## back to the water line over LONGBACK_RISE_S), 10-15 m on at the surface (~LONGBACK_SWIM_S), the
## flukes lifted briefly as it goes down again. Its water is FaunaSea.FAR_RINGS rings or more from
## land with open sea 10 m round (about 25 m clear of the shore), and never near Lumi.
## a.bob: the body's height to the water line; a.base: seconds since it started up.
const LONGBACK_DEEP: float = -3.2
const LONGBACK_UP: float = 0.0  # the back just out at the surface: the model's y = 0 is its water line (fauna_native_models.gd)
const LONGBACK_RISE_S: float = 3.0
const LONGBACK_SWIM_S: float = 10.0
const LONGBACK_DIVE_S: float = 4.0


func _update_surfacer(a: Animal, dt: float) -> void:
	if a.state != St.SWIM:
		a.bob = LONGBACK_DEEP
		a.pos.y = _water_y(a.pos)  # [wildlife] at the water line: the draw adds a.bob (it was counted twice)
		a.pitch = 0.0
		a.tail = 0.0
		if a.t <= 0.0 and not _longback_route(a):
			a.t = _rng.randf_range(8.0, 15.0)  # no clear water just now: later
		return
	a.base += dt
	var tt: float = a.base
	a.pos += a.vel * dt
	a.phase += dt * 0.8
	a.gait = 0.25
	if tt < LONGBACK_RISE_S:
		var u: float = smoothstep(0.0, LONGBACK_RISE_S, tt)
		a.bob = lerpf(LONGBACK_DEEP, LONGBACK_UP, u)
		a.pitch = lerpf(-0.12, 0.0, u)
	elif tt < LONGBACK_RISE_S + LONGBACK_SWIM_S:
		a.bob = LONGBACK_UP + sin(tt * 0.9) * 0.04
		a.pitch = 0.0
	else:
		var v: float = clampf((tt - LONGBACK_RISE_S - LONGBACK_SWIM_S) / LONGBACK_DIVE_S, 0.0, 1.0)
		a.pitch = lerpf(0.0, 0.35, smoothstep(0.0, 0.5, v))
		a.bob = lerpf(LONGBACK_UP, LONGBACK_DEEP, smoothstep(0.15, 1.0, v))
		a.tail = sin(clampf(v * 1.4, 0.0, 1.0) * PI)  # the flukes up as it goes down
		if v >= 1.0:
			a.state = St.IDLE
			a.t = _rng.randf_range(40.0, 90.0)
			a.tail = 0.0
			a.pitch = 0.0
	a.pos.y = _water_y(a.pos)  # [wildlife] at the water line: the draw adds a.bob (it was counted twice)
	if a.sound_t <= 0.0:
		a.sound_t = 999.0  # one breath a surfacing
		if _lumi_dist(a) < 90.0:
			_native_sound("longback_breath", a.pos, -8.0)


## Picks where the longback comes up and which way it goes; false when no clear water was found.
func _longback_route(a: Animal) -> bool:
	var total: float = LONGBACK_RISE_S + LONGBACK_SWIM_S + LONGBACK_DIVE_S
	for k: int in 12:
		var ang: float = _rng.randf() * TAU
		var dir := Vector3(cos(ang), 0, sin(ang))
		var s0: Vector3 = a.home + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * 12.0
		var ln: float = _rng.randf_range(10.0, 15.0)
		var ok: bool = true
		for i: int in 5:
			var q: Vector3 = s0 + dir * ln * float(i) / 4.0
			if not _longback_water(q):
				ok = false
				break
		if ok:
			a.pos = Vector3(s0.x, _water_y(s0), s0.z)
			a.vel = dir * ln / total
			a.yaw = atan2(-dir.x, -dir.z)
			a.state = St.SWIM
			a.base = 0.0
			a.sound_t = LONGBACK_RISE_S * 0.9
			if DevHooks.has("fauna-native-watch"):
				_watch_up[a.key] = int(_watch_up.get(a.key, 0)) + 1
			return true
	return false


func _longback_water(q: Vector3) -> bool:
	if _dist_xz(q) < 18.0 or not sea_spot(q, true):
		return false
	for k: int in 6:
		var ang: float = TAU * k / 6.0
		if not sea_spot(q + Vector3(cos(ang), 0, sin(ang)) * 10.0):
			return false
	return true


# --- Cats --------------------------------------------------------------------------------------

func _update_cat(a: Animal, dt: float) -> void:
	a.follow_cool -= dt
	var dl: float = _lumi_dist(a)
	var follow_r: float = 20.0 if a.named else 7.0
	# Startled by Lumi rushing right past (not if he's just standing there).
	if a.state != St.PET and a.state != St.FOLLOW and _lumi_speed > 3.5 and dl < 1.6 and age >= a.cornered_until:
		a.state = St.WALK
		a.target = _flee_target(a, 3.0)
	if a.state == St.PET:
		a.gait = 0.0
		a.head_pitch = lerpf(a.head_pitch, -0.35, dt * 4.0)
		_look_at_lumi(a, dt)
		a.tail = 0.9
		if a.t <= 0.0:
			a.state = St.SIT
			a.t = _rng.randf_range(3.0, 6.0)
		return
	# Follow Lumi a little when he stops nearby.
	if a.state not in [St.FOLLOW, St.SLEEP] and _still_t > 1.2 and dl < follow_r and dl > 1.4 and a.follow_cool <= 0.0:
		a.state = St.FOLLOW
		a.follow_t = 0.0
		if a.sound_t <= 0.0:
			a.sound_t = _rng.randf_range(45.0, 110.0)  # [v10snd] a rare soft meow (was every 15-35 s)
			_sound_at("meow", a.pos, -12.0)
	match a.state:
		St.FOLLOW:
			a.follow_t += dt
			var to: Vector3 = _lumi_pos - a.pos
			to.y = 0.0
			if to.length() > 1.05:
				a.target = _lumi_pos - to.normalized() * 1.0
				var running: bool = to.length() > 4.0
				if _step(a, 1.3 if running else 0.5, dt, 0.05):  # [a6] a trot / an easy walk (the gaits' own speeds)
					a.state = St.SIT  # a wall or a post between them: she sits down in front of it
					a.t = _rng.randf_range(4.0, 9.0)
					a.follow_cool = 6.0
					return
				a.phase += dt * (16.0 if running else 9.0)
				a.gait = 0.5
				a.tail = 0.15
			else:
				a.gait = lerpf(a.gait, 0.0, dt * 6.0)
				_face(a, to, dt, 3.0)
				_look_at_lumi(a, dt)
				if _still_t > 0.0 and a.follow_t > 2.0:
					a.state = St.SIT  # sits and looks up at him
					a.t = _rng.randf_range(4.0, 9.0)
			var budget: float = 9999.0 if a.named else 25.0
			if a.follow_t > budget or (not a.named and a.pos.distance_to(a.home) > 14.0) or dl > follow_r + 6.0:
				a.state = St.GROOM
				a.t = _rng.randf_range(3.0, 6.0)
				a.follow_cool = 30.0 if not a.named else 3.0
		St.WALK:
			var arrived: bool = _step(a, 0.45, dt, 0.08)
			a.phase += dt * 8.0
			a.gait = 0.42
			a.tail = 0.12
			a.head_pitch = lerpf(a.head_pitch, 0.1, dt * 3.0)
			_relax_head(a, dt)
			if arrived:
				if a.has_meta("to_warm"):
					a.remove_meta("to_warm")
					a.state = St.SLEEP
					a.t = _rng.randf_range(20.0, 45.0)
				else:
					a.state = St.SIT if _rng.randf() < 0.6 else St.IDLE
					a.t = _rng.randf_range(3.0, 8.0)
		St.SLEEP:
			a.gait = 0.0
			a.head_pitch = 0.0
			a.head_yaw = 0.0
			a.tail = 0.0
			if a.t <= 0.0 or (dl < 1.2 and _lumi_speed > 2.0):
				a.state = St.SIT
				a.t = _rng.randf_range(3.0, 6.0)
		_:
			a.gait = lerpf(a.gait, 0.0, dt * 6.0)
			if a.state == St.GROOM:
				# Lick a raised paw.
				a.phase = -PI * 0.5
				a.gait = 0.0
				a.head_pitch = 0.55 + sin(Time.get_ticks_msec() * 0.012) * 0.12
				a.head_yaw = lerpf(a.head_yaw, -0.25, dt * 4.0)
			else:
				a.head_pitch = lerpf(a.head_pitch, -0.05, dt * 3.0)
				if dl < 6.0:
					_look_at_lumi(a, dt, 0.9)
				else:
					a.head_yaw = lerpf(a.head_yaw, sin(Time.get_ticks_msec() * 0.0005 + a.phase) * 0.5, dt)
			a.tail = 0.25
			if a.t <= 0.0:
				var r: float = _rng.randf()
				if _warm_i >= 0 or not _warm_pend.is_empty():
					_warm_done()  # [v6qa]
				if r < 0.25 and not _warm.is_empty() and (_night > 0.5 or _rng.randf() < 0.6):
					var w: Vector3 = _nearest_warm(a.pos)
					if w.distance_to(a.pos) < 22.0:
						a.target = w
						a.set_meta("to_warm", true)
						a.state = St.WALK
					else:
						a.state = St.SLEEP
						a.t = _rng.randf_range(20.0, 40.0)
				elif r < 0.45:
					a.state = St.GROOM
					a.t = _rng.randf_range(3.0, 6.0)
				elif r < 0.8:
					a.state = St.WALK
					a.target = _wander_target(a, 4.0)
				else:
					a.state = St.SIT
					a.t = _rng.randf_range(4.0, 10.0)


func _nearest_warm(p: Vector3) -> Vector3:
	var best: Vector3 = p
	var bd: float = INF
	for w: Vector3 in _warm:
		var d: float = w.distance_to(p)
		var taken: bool = false
		for o: Animal in animals:
			if o.kind == "cat" and o.state == St.SLEEP and o.pos.distance_to(w) < 0.8:
				taken = true
		if not taken and d < bd:
			bd = d
			best = w + Vector3(_rng.randf_range(-0.3, 0.3), 0, _rng.randf_range(-0.3, 0.3))
	return best


func _pet_prompt(a: Animal) -> String:
	if a.named:
		return tr("E   pet %s") % a.cat_name
	return tr("E   pet the cat")


func _pet_enabled(a: Animal) -> bool:
	if a.state == St.LEAVE or a.state == St.PET or a.fade < 0.5:  # still walking in out of sight: nothing to pet yet
		return false
	if world.has_method("near_bench") and bool(world.call("near_bench")):
		return false
	var fs: Node = world.get("first_seed")
	if fs and fs.has_method("near_tin") and bool(fs.call("near_tin", _w(_lumi_pos))):  # [orbB] a world point
		return false
	return true


## E on a cat: it sits up, leans in and gives a soft mew; a heart rises. Third time: it adopts you.
func pet(a: Animal) -> void:
	a.state = St.PET
	a.t = 2.6
	a.pets += 1
	var to: Vector3 = _lumi_pos - a.pos
	_face(a, to, 1.0, 1.0)
	Audio.play("mew", 1.0, -8.0, 0.05)  # [v10snd] a soft mew; the purr read as a helicopter (fauna_sounds.gd)
	_heart(a.pos + Vector3(0, 0.55, 0))
	var pm: Node = world.patch.get("model") if world.get("patch") else null
	if pm:
		if pm.has_method("look_toward"):
			pm.call("look_toward", a.pos + Vector3(0, 0.2, 0))
		if pm.has_method("set_happy"):
			pm.call("set_happy", 1.0)
		if pm.has_method("pet_reach"):
			pm.call("pet_reach", 2.4)  # [fauna2]
	GameState.inc_stat("cats_petted")
	GameState.inc_stat("wildlife_petted")  # any animal petted (unlocks the Pixel design, systems/designs.gd)
	mark_seen("cat")
	if a.pets >= 3 and not a.named and adopted_cat().is_empty():
		adopt(a)


# --- [fauna2] Feeding the birds -----------------------------------------------------------------

const FEEDABLE: Array[String] = ["pigeon", "sparrow", "duck"]
const FEED_REACH: float = 3.2
var _feed_anchor: Node3D
var _feed_target: Animal
var _feed_cool: float = 0.0
var _feed_scan: float = 0.0


## Near pigeons, sparrows or ducks, E scatters a handful of crumbs (free): the flock comes in
## and pecks, a happy chirp. Counts as befriending wildlife (Pixel design) and gives the Crumb
## Bag trinket the first time.
func _setup_feeding() -> void:
	_feed_anchor = Node3D.new()
	_feed_anchor.name = "FeedAnchor"
	add_child(_feed_anchor)
	_feed_anchor.position = Vector3(0, -1000, 0)
	var ints: Node = world.get("interactables")
	if ints:
		ints.call("register", _feed_anchor, FEED_REACH, func() -> String: return tr("E   scatter crumbs for the birds"), feed, func() -> bool: return _feed_target != null and _feed_cool <= 0.0)


func _feed_tick(delta: float) -> void:
	_feed_cool -= delta
	_feed_scan -= delta
	if _feed_scan > 0.0 or _feed_anchor == null:
		return
	_feed_scan = 0.25
	_feed_target = feed_candidate(_lumi_pos)
	_feed_anchor.position = _feed_target.pos if _feed_target else Vector3(0, -1000, 0)


## The nearest bird that can be fed from where Lumi is (on the ground or on the water, not up a
## lamp post or in the air), or null.
func feed_candidate(from: Vector3) -> Animal:
	var best: Animal = null
	var bd: float = FEED_REACH + 1.5
	for a: Animal in animals:
		if not (a.sp in FEEDABLE) or a.state in [St.FLY, St.SOAR, St.LEAVE, St.PERCH]:
			continue
		var d: float = Vector2(a.pos.x - from.x, a.pos.z - from.z).length()
		if d < bd:
			bd = d
			best = a
	return best


func feed() -> void:
	if _feed_target == null or _feed_cool > 0.0:
		return
	_feed_cool = 4.0
	var t: Animal = _feed_target
	var to: Vector3 = t.pos - _lumi_pos
	to.y = 0.0
	var spot: Vector3 = _lumi_pos + (to.normalized() if to.length() > 0.1 else Vector3.FORWARD) * minf(1.3, to.length())
	if t.kind == "swim":
		spot = t.pos.lerp(spot, 0.4)
		spot.y = t.pos.y
	else:
		spot.y = _ground_y(spot)
	Vfx.burst("bits", _w(spot + Vector3(0, 0.25, 0)), Color(0.86, 0.72, 0.45), 0.8)
	var n: int = feed_flock(t.sp, spot)
	Audio.play("chirp", 1.1, -7.0, 0.1)
	GameState.inc_stat("wildlife_fed")
	GameState.inc_stat("wildlife_petted")  # befriending any animal counts for the Pixel design
	mark_seen(t.sp)
	if Collection.grant("crumb_bag", true):
		EventBus.toast.emit(tr("The birds have decided you're all right. Crumb Bag added to your Collection."), "story")
	var pm: Node = world.patch.get("model") if world.get("patch") else null
	if pm:
		if pm.has_method("look_toward"):
			pm.call("look_toward", spot)
		if pm.has_method("set_happy"):
			pm.call("set_happy", 1.0)
	if DevHooks.has("fauna-debug"):
		print("[fauna] fed %d %s" % [n, t.sp])


## Sends every bird of the species within 14 m to peck round spot. Returns how many came.
func feed_flock(sid: String, spot: Vector3) -> int:
	var n: int = 0
	var k: int = 0
	for a: Animal in animals:
		if a.sp != sid or a.state == St.LEAVE or a.pos.distance_to(spot) > 14.0:
			continue
		var ang: float = TAU * float(k) / 7.0 + _rng.randf() * 0.5
		var r: float = 0.35 + 0.18 * float(k % 3)
		var tp: Vector3 = spot + Vector3(cos(ang), 0, sin(ang)) * r
		k += 1
		a.fed_t = 9.0
		a.perch = false
		a.home = tp
		if a.kind == "swim":
			tp.y = a.pos.y
			a.target = tp
			a.state = St.SWIM
			a.t = 0.0
		else:
			tp.y = _ground_y(tp)
			a.target = tp
			if a.state == St.PERCH or a.pos.distance_to(tp) > 4.0:
				a.state = St.FLY
				a.alt = 0.6
				a.vel = Vector3(0, 2.5, 0)
			else:
				a.state = St.WALK
		n += 1
	return n


func adopted_cat() -> Dictionary:
	var v: Variant = GameState.flags.get("fauna_cat")
	return v if v is Dictionary else {}


## Whether she lives at this base: at her own base of her own planet, as she was promised to. An older
## record does not say where that is, so she settles at the first awake base with cats that Lumi comes to.
## (`hub` is the flat game's district; on every globe it is 0.)
func _cat_here() -> bool:
	var cat: Dictionary = adopted_cat()
	if cat.is_empty() or int(cat.get("hub", -1)) != int(world.get("hub_index") if world.get("hub_index") != null else 0):
		return false
	if not cat.has("planet"):
		if _globe and not (FaunaRules.in_region(FaunaRules.def("cat"), regs) and (HubPlan.is_home(PlanetCfg.current_or(), base_index) or HubPlan.woken(base_index))):
			return false
		cat["planet"] = PlanetCfg.current_or()
		cat["base"] = base_index
	return str(cat["planet"]) == PlanetCfg.current_or() and int(cat.get("base", 0)) == base_index


func adopt(a: Animal) -> void:
	var nm: String = CAT_NAMES[absi(hash([district_seed, a.coat, a.key])) % CAT_NAMES.size()]
	var hub: int = int(world.get("hub_index") if world.get("hub_index") != null else 0)
	GameState.flags["fauna_cat"] = {"name": nm, "coat": a.coat, "hub": hub, "planet": PlanetCfg.current_or(), "base": base_index}
	GameState.flags["fauna_cat_named"] = true
	a.named = true
	a.cat_name = nm
	a.key = "named_cat"
	EventBus.toast.emit(tr("The cat has decided you're hers. Meet %s. She lives at this base now.") % nm, "story")
	Audio.play("sparkle", 1.2, -6.0)


func _heart(p: Vector3) -> void:
	if _heart_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pts := PackedVector2Array()
		for i: int in 40:
			var t: float = TAU * i / 40.0
			pts.append(Vector2(16.0 * pow(sin(t), 3.0), 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)) * 0.006)
		var tris: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
		for k: int in tris:
			st.set_normal(Vector3.BACK)
			st.add_vertex(Vector3(pts[k].x, pts[k].y, 0))
		_heart_mesh = st.commit()
		_heart_mat = StandardMaterial3D.new()
		_heart_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_heart_mat.albedo_color = Color(1.0, 0.42, 0.55)
		_heart_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_heart_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_heart_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi := MeshInstance3D.new()
	mi.mesh = _heart_mesh
	mi.material_override = _heart_mat.duplicate()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.position = p
	mi.scale = Vector3.ONE * 0.2
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi, "position", p + Vector3(0, 0.7, 0), 1.6).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi.material_override, "albedo_color:a", 0.0, 0.6).set_delay(1.0)
	tw.tween_callback(mi.queue_free)


func _hold_pose(a: Animal, dt: float) -> void:
	a.fade = 1.0
	if a.kind == "surfacer":  # [wildlife] a held longback keeps coming up (down below it shows nothing)
		if a.state != St.SWIM:
			a.t = minf(a.t, 2.0)
		_update_surfacer(a, dt)
		return
	match a.state:
		St.GROOM:
			a.phase = -PI * 0.5
			a.head_pitch = 0.55
		St.GRAZE:
			a.head_pitch = 1.15 if a.kind == "deer" else 0.6
		St.PET, St.SIT, St.FOLLOW:
			_look_at_lumi(a, dt)
			a.head_pitch = -0.3
		St.FLY:
			a.phase += dt * 14.0
			a.gait = 0.9
		St.SOAR:
			_update_soar(a, dt)
		St.SWIM:
			# Held: the school stays in frame and just swims on the spot.
			a.phase += dt * (1.5 if a.kind == "drift" else 7.0)  # [wildlife] driftbells: the slow pulse
			a.gait = 0.5 if a.kind == "drift" else 0.35
		_:
			pass
	if a.kind == "swarm":
		_update_swarm(a, dt)


# --- Drawing -----------------------------------------------------------------------------------

func _model_for(a: Animal) -> String:
	if a.wears != "":
		return a.wears
	if a.sp in TIDE.OWN and TIDE.model(a) != "":
		return TIDE.model(a)
	match a.kind:
		"cat":
			match a.state:
				St.SIT, St.GROOM, St.PET:
					return "cat_sit"
				St.SLEEP:
					return "cat_curl"
			return "cat"
		"bird", "heron":
			if a.state == St.SLEEP and FaunaModels.has(a.sp + "_sit"):
				return a.sp + "_sit"  # fluffed up asleep on the ground
			return a.sp + "_fly" if a.state in [St.FLY, St.SOAR, St.LEAVE] else a.sp
		"soarer":
			return a.sp + "_fly"
		"swim":
			return a.sp  # (it fades where it swims: the flight model lay on the water for that second)
		"deer":
			return a.sp + ("_stag" if hash(a.key) % 3 == 0 and FaunaModels.has(a.sp + "_stag") else "")
		"quad":
			if "mossback" in [a.sp, a.like] and a.state == St.TUCK:
				return a.sp + "_tuck"  # [wildlife]
			return RIME.model(a) if a.like == "penguin" else a.sp
		"hopper":  # up on its haunches to look round, when it has that pose
			return a.sp + ("_sit" if a.state == St.IDLE and FaunaModels.has(a.sp + "_sit") else "")
	return a.sp


func _batch(model: String) -> MultiMeshInstance3D:
	if _batches.has(model):
		return _batches[model]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	# [a6] Godot 4.7 Compatibility renderer: a MultiMesh with custom data and no instance colours
	# hands the shader COLOR = 0, so every shader-rigged animal drew black. White instance colours
	# cost 4 floats an animal and are right on every renderer (tools/fauna_lineup.tscn shows it).
	mm.use_colors = true
	mm.mesh = FaunaModels.mesh(model)
	mm.instance_count = 8
	for i: int in 8:
		mm.set_instance_color(i, Color.WHITE)
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.name = "Fauna_" + model
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-500, -20, -500), Vector3(1000, 120, 1000))
	mi.layers = 1 | FaunaRig.LAYER  # [fauna2] out of Lumi's hover light
	if is_rigged(mm.mesh):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://art/shaders/fauna.gdshader")
		var sid: String = model.trim_suffix("_fly").trim_suffix("_sit").trim_suffix("_curl").trim_suffix("_stag").trim_suffix("_tuck").trim_suffix("_marked")  # [wildlife] _tuck
		var coats: Array = FaunaRules.def(sid).get("coats", ["#ffffff"])
		var pal := PackedVector3Array()
		for k: int in 8:
			var c: Color = Color.html(str(coats[k % coats.size()]))
			pal.append(Vector3(c.r, c.g, c.b))
		mat.set_shader_parameter("coats", pal)
		var gain: Array = FaunaRules.def(sid).get("coat_gain", [])
		if gain.size() == 3:
			mat.set_shader_parameter("coat_gain", Vector3(gain[0], gain[1], gain[2]))
		var lk: Dictionary = FaunaRules.look(sid, PlanetCfg.current_or() if _globe else "")
		if not lk.is_empty():
			mat.set_shader_parameter("look_tint", FaunaRules.look_color(lk))
			mat.set_shader_parameter("look_amt", float(lk.get("amount", 0.7)))
		if bool(FaunaRules.def(sid).get("wet", false)) or sid in ["fish", "frog", "turtle", "seal", "duck", "driftbell", "longback", "skipper"]:  # [wildlife] wet ones
			mat.set_shader_parameter("fur_rim", 0.12)
			mat.set_shader_parameter("roughness_base", 0.72 if sid == "frog" else 0.5)  # [a6] damp skin, not plastic
		FaunaModels.dress(mat, mm.mesh, model)
		mi.material_override = mat
	if model in ["bee", "frog", "lizard", "lizard_marked", "sparrow", "songbird", "skipper", "driftbell"]:  # [fauna2] fish shadow on the lakebed; [wildlife] skipper, driftbell
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_batches[model] = mi
	return mi


var _grown: bool = false  # a MultiMesh grew (which clears it) while this frame was being drawn
const GLOW: String = "(glow)"  # Animal.drawn_as of a firefly swarm


## Writes a model's next instance. Nothing is ever read back from the GPU.
func _put(model: String, xf: Transform3D, custom: Color) -> void:
	var k: int = int(_counts.get(model, 0))
	var mm: MultiMesh = _batch(model).multimesh
	if k >= mm.instance_count:
		mm.visible_instance_count = -1
		mm.instance_count = nearest_po2(k + 1)
		for i: int in mm.instance_count:
			mm.set_instance_color(i, Color.WHITE)
		_grown = true
	mm.set_instance_transform(k, xf)
	mm.set_instance_custom_data(k, custom)
	_counts[model] = k + 1


## Procedural meshes carry the rig (CUSTOM0); the vendor rat keeps its own materials.
static func is_rigged(m: Mesh) -> bool:
	return m is ArrayMesh and m.get_surface_count() > 0 and ((m as ArrayMesh).surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0) != 0


static func pack_custom(phase: float, gait: float, head_yaw: float, head_pitch: float, coat: int, tail: float) -> Color:
	var hz: float = floor((clampf(head_yaw, -1.95, 1.95) + 2.0) * 50.0) + clampf((head_pitch + 1.0) / 2.5, 0.0, 1.0) * 0.99
	return Color(fmod(phase, TAU * 64.0), gait, hz, float(coat) * 2.0 + clampf(tail, 0.0, 1.95))


## [v9d] Flying animals closer than this to the camera are not drawn (they fade over 3 m more).
const NEAR_CAM_M: float = 3.0
const NEAR_CAM_KINDS: Array[String] = ["bird", "soarer"]


## Draws the animals. One that has not moved since the last frame (far off, or out of view: _process
## moves those every 3rd or 6th frame) keeps the instances it has, as long as they are still in place.
func _draw_all() -> void:
	_grown = false
	_draw_pass()
	if _grown:  # the instances written before it grew are gone
		for a: Animal in animals:
			a.fresh = a.rig == null
		_draw_pass()
	for model: String in _batches:
		var mm: MultiMesh = (_batches[model] as MultiMeshInstance3D).multimesh
		var n: int = int(_counts.get(model, 0))
		if mm.visible_instance_count != n:
			mm.visible_instance_count = n
	if _glow and _glow.multimesh.visible_instance_count != _glow_n:
		_glow.multimesh.visible_instance_count = _glow_n
	if DevHooks.has("fauna-debug") and (_frame % 60 == 1 or _frame == 5):
		_dev_drawn()


## Whether a's instances from the last frame still stand where this frame's would go.
func _still_drawn(a: Animal) -> bool:
	if a.rig or a.drawn == 0:
		return true
	if a.drawn_as == GLOW:
		if _glow_n != a.slot:
			return false
		_glow_n += a.drawn
		return true
	if int(_counts.get(a.drawn_as, 0)) != a.slot:
		return false
	_counts[a.drawn_as] = a.slot + a.drawn
	return true


func _draw_pass() -> void:
	_counts.clear()
	_glow_n = 0
	var centre: Vector3 = to_local(Vector3.ZERO) if _globe else Vector3.ZERO
	var now: float = Time.get_ticks_msec() * 0.001
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var cam_at: Vector3 = cam.global_position if cam else Vector3.INF
	for a: Animal in animals:
		if not a.fresh and _still_drawn(a):
			continue
		a.fresh = false
		a.drawn = 0
		var s: float = a.size * clampf(a.fade, 0.0, 1.0)
		if a.kind in NEAR_CAM_KINDS and cam_at != Vector3.INF:  # [v9d] a bird crossing the lens: shrink away, never a black blot over the screen
			s *= clampf((_w(a.pos).distance_to(cam_at) - NEAR_CAM_M) / 3.0, 0.0, 1.0)
		if s <= 0.001:
			if a.rig:
				a.rig.visible = false
				a.rig_dt = 0.0
			continue
		if a.kind == "swarm" and AnvilFauna.draw(self, a, s):
			continue
		match a.kind:
			"school":
				_slot(a, a.sp)
				var b := Basis(Vector3.UP, a.yaw)
				for m: Array in a.members:
					var off: Vector3 = m[0]
					var ph: float = float(m[1])
					var wob := Vector3(sin(now * 0.9 + ph) * 0.25, 0, cos(now * 0.7 + ph * 1.3) * 0.2)
					var fy: float = a.yaw + sin(now * 1.3 + ph) * 0.25
					var p: Vector3 = a.pos + b * (off + wob)
					if not world.field.is_water(_hex_at(p)) or not open_water(p):
						continue
					_put(a.sp, Transform3D(Basis(Vector3.UP, fy).scaled(Vector3.ONE * s * (0.8 + 0.25 * fmod(ph, 1.0))), p), pack_custom(a.phase + ph, a.gait, 0.0, 0.0, a.coat, 0.0))
			"drift":  # [wildlife] driftbells, each a little out of step with the others
				_slot(a, a.sp)
				var tbd: Basis = _tilt(a.pos, centre)
				var bd: Basis = tbd * Basis(Vector3.UP, a.yaw)
				for m: Array in a.members:
					var off3: Vector3 = m[0]
					var ph3: float = float(m[1])
					var sway := Vector3(sin(now * 0.21 + ph3) * 0.35, sin(a.phase + ph3) * 0.03, cos(now * 0.17 + ph3 * 1.3) * 0.3)
					var p3: Vector3 = a.pos + bd * (off3 + sway)
					if not world.field.is_water(_hex_at(p3)) or not open_water(p3):
						continue
					_put(a.sp, Transform3D(tbd * Basis(Vector3.UP, ph3).scaled(Vector3.ONE * s * (0.8 + 0.3 * fmod(ph3, 1.0))), p3), pack_custom(a.phase + ph3, a.gait, 0.0, 0.0, a.coat, 0.0))
			"swarm":
				_slot(a, a.sp if a.like == "bee" else GLOW)
				for m: Array in a.members:
					var off2: Vector3 = m[0]
					var ph2: float = float(m[1])
					var p2: Vector3 = a.pos + Vector3(sin(now * (0.7 + fmod(ph2, 0.5)) + ph2) * off2.x, off2.y + sin(now * 1.7 + ph2) * 0.15, cos(now * (0.6 + fmod(ph2, 0.4)) + ph2 * 1.7) * off2.z)
					if a.like == "bee":
						var dir: float = now * 2.0 + ph2
						_put(a.sp, Transform3D(Basis(Vector3.UP, dir).scaled(Vector3.ONE * 1.6 * s), p2), pack_custom(now * 140.0 + ph2, 0.9, 0.0, 0.0, 0, 0.0))
					else:
						var blink: float = clampf(sin(now * (1.3 + fmod(ph2, 0.7)) + ph2 * 5.0) * 2.0 - 0.6, 0.0, 1.0) * clampf(_night * 1.5 - 0.3, 0.0, 1.0) * a.fade
						_put_glow(p2 + Vector3(0, 0.3, 0), blink)
			_:
				if a.kind == "surfacer" and a.state != St.SWIM and a.state != St.LEAVE:
					continue  # [wildlife] the longback is down below
				var tb: Basis = _tilt(a.pos, centre)  # [orbB] the ground's own up (identity on the flat game)
				var b2 := tb * Basis(Vector3.UP, a.yaw)
				_step_up(a, cam_at)
				if a.rig:
					a.rig.visible = true
					_drive_rig(a, Transform3D(b2.scaled(Vector3.ONE * s), a.pos + tb * Vector3(0, a.bob, 0)), a.rig_dt)
					a.rig.position += tb.y * a.step
					a.rig_dt = 0.0
					continue
				if a.roll != 0.0:
					b2 = b2 * Basis(Vector3.BACK, a.roll)
				if a.pitch != 0.0:
					b2 = b2 * Basis(Vector3.RIGHT, -a.pitch)  # [wildlife] nose down
				if a.kind == "swim" and a.state == St.GRAZE and a.like == "duck":
					b2 = b2 * Basis(Vector3.RIGHT, -0.9 * clampf(a.head_pitch / 1.3, 0.0, 1.0))
				var breathe: float = 1.0
				if a.kind == "cat" and a.state == St.SLEEP:
					breathe = 1.0 + sin(now * 1.6 + a.phase) * 0.025
				var xf := Transform3D((b2 * Basis.from_scale(Vector3(s, s * breathe, s))) if _globe else b2.scaled(Vector3(s, s * breathe, s)), a.pos + tb * Vector3(0, a.bob + a.step, 0))
				if a.block != Vector2i.MAX and is_instance_valid(_town):
					if a.pos != a.floor_at or age > a.floor_until:
						a.floor_at = a.pos
						a.floor_until = age + 1.0  # the lawn under it may grow
						a.floor_y = _family_floor(a.block, a.pos, true)
					xf.origin.y = maxf(xf.origin.y, a.floor_y)
				var model: String = _model_for(a)
				if model == "rat" and not is_rigged(FaunaModels.mesh("rat")):
					xf = Transform3D(xf.basis * _rat_fix(), xf.origin)
				_slot(a, model)
				_put(model, xf, pack_custom(a.phase, a.gait, a.head_yaw, a.head_pitch, a.coat, a.tail))
		if a.drawn_as == GLOW:
			a.drawn = _glow_n - a.slot
		else:
			a.drawn = int(_counts.get(a.drawn_as, 0)) - a.slot


## a's instances start here in this model's MultiMesh.
func _slot(a: Animal, model: String) -> void:
	a.drawn_as = model
	a.slot = _glow_n if model == GLOW else int(_counts.get(model, 0))


func _dev_drawn() -> void:
	print("[fauna] drawn ", _counts)
	var vc: Camera3D = get_viewport().get_camera_3d()
	if vc and _batches.has("fish"):
		var mmf: MultiMesh = (_batches["fish"] as MultiMeshInstance3D).multimesh
		var inview: int = 0
		for k: int in mmf.visible_instance_count:
			if vc.is_position_in_frustum(mmf.get_instance_transform(k).origin):
				inview += 1
		print("[fauna] cam ", vc.name, " at ", vc.global_position, " fish in view ", inview, " first ", mmf.get_instance_transform(0).origin)


var _rat_basis: Basis = Basis.IDENTITY
var _rat_basis_ok: bool = false


## The Poly Haven rat's own scale and facing, normalised to ~0.32 m nose to tail-base, facing -Z.
func _rat_fix() -> Basis:
	if _rat_basis_ok:
		return _rat_basis
	_rat_basis_ok = true
	var m: Mesh = FaunaModels.mesh("rat")
	var bb: AABB = m.get_aabb()
	var longest: float = maxf(bb.size.x, bb.size.z)
	var k: float = 0.42 / maxf(longest, 0.001)
	var b := Basis.from_scale(Vector3.ONE * k)
	if bb.size.x > bb.size.z:
		b = Basis(Vector3.UP, PI * 0.5) * b
	_rat_basis = b
	return b


func _put_glow(p: Vector3, a: float) -> void:
	var far: float = 1.0
	if a > 0.02 and is_instance_valid(_cam):  # close to the lens one would fill the view: it dims away there
		var off: float = _l(_cam.global_position).distance_to(p)
		a *= smoothstep(0.9, 3.2, off)
		far = clampf(off / 7.0, 1.0, 2.3)  # and across the street it must still be a point, not less than a pixel
	if a <= 0.02:
		return
	if _glow == null:
		var q := QuadMesh.new()
		q.size = Vector2(0.1, 0.1)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		mat.vertex_color_use_as_albedo = true
		mat.no_depth_test = false
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 0.8, 1))
		g.set_color(1, Color(0.6, 1.0, 0.3, 0))
		g.add_point(0.12, Color(0.9, 1.0, 0.55, 0.9))  # a small bright point in a faint halo, not a ball
		g.add_point(0.26, Color(0.75, 1.0, 0.4, 0.2))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		gt.width = 64
		gt.height = 64
		mat.albedo_texture = gt
		q.material = mat
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = q
		mm.instance_count = 256
		mm.visible_instance_count = 0
		_glow = MultiMeshInstance3D.new()
		_glow.name = "Fireflies"
		_glow.multimesh = mm
		_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_glow.custom_aabb = AABB(Vector3(-500, -20, -500), Vector3(1000, 120, 1000))
		add_child(_glow)
	if _glow_n >= _glow.multimesh.instance_count:
		return
	_glow.multimesh.set_instance_transform(_glow_n, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (0.6 + 0.4 * a) * far), p))
	_glow.multimesh.set_instance_color(_glow_n, Color(1, 1, 1, a))
	_glow_n += 1


# --- Sightings, photos, sound ------------------------------------------------------------------

func seen_list() -> Array:
	var v: Variant = GameState.flags.get("fauna_seen")
	if not (v is Array):
		v = []
		GameState.flags["fauna_seen"] = v
	return v


func photo_list() -> Array:
	var v: Variant = GameState.flags.get("fauna_photos")
	if not (v is Array):
		v = []
		GameState.flags["fauna_photos"] = v
	return v


## First sighting of a species: Codex entry, a quiet toast, achievement flags.
func mark_seen(sid: String) -> bool:
	if sid == "deer":
		GameState.flags["seen_deer"] = true
	if sid == "fish":
		GameState.flags["seen_fish"] = true
	if sid in seen_list():
		return false
	seen_list().append(sid)
	GameState.inc_stat("animals_spotted")
	Codex.unlock("animals:" + sid)
	_toast_q.append(tr("New sighting: %s. It's in the Codex now.") % tr(str(FaunaRules.def(sid).get("name", sid))))
	return true


## The opening owns the camera from its loading cover through the final
## fade, and so does every other film. Hold previously queued notices too, including on a rewatch.
func _sightings_tick(delta: float) -> void:
	_sight_t -= delta
	_toast_t -= delta
	if _sight_t > 0.0 and (_toast_t > 0.0 or _toast_q.is_empty()):
		return
	if Loader.busy() or StoryScene.busy(world):
		return
	if _sight_t <= 0.0:
		_sight_t = 0.5
		_sightings()
	if _toast_t <= 0.0 and not _toast_q.is_empty():
		_toast_t = 4.0
		EventBus.toast.emit(_toast_q.pop_front(), "hint")


func _sightings() -> void:
	if _cam == null:
		return
	for a: Animal in animals:
		if a.seen or a.state == St.LEAVE or a.fade < 0.9:
			continue
		var reach: float = 14.0 if a.kind in ["swarm", "school", "frog", "lizard", "rat", "drift", "skitter"] else 26.0  # [wildlife] drift, skitter
		if a.kind in ["soarer", "surfacer"]:
			reach = 60.0
		reach = float(FaunaRules.def(a.sp).get("sight_m", reach))
		if a.kind == "surfacer" and a.state != St.SWIM:
			continue  # [wildlife] seen only while it is up
		if a.kind == "swarm" and a.like == "firefly" and _night < 0.5:
			continue
		var p: Vector3 = a.pos + Vector3(0, 0.2, 0)
		if p.distance_to(_lumi_pos) < reach and _cam.is_position_in_frustum(_w(p)):  # the camera is in the world, p in this base's frame
			a.seen = true
			mark_seen(a.sp)


## Photo mode capture: the animals in frame (close enough to make out) go into the Collection.
func _on_photo(_path: String) -> void:
	var ph: Node = world.get("photo")
	var cam: Camera3D = ph.call("camera") if ph and ph.has_method("camera") else _cam
	var got: Array[String] = photo_subjects(cam)
	for sid: String in got:
		record_photo(sid)


## Species clearly in a camera's frame (projected size >= ~4% of the view height).
func photo_subjects(cam: Camera3D) -> Array[String]:
	var out: Array[String] = []
	if cam == null:
		return out
	var vh: float = float(cam.get_viewport().get_visible_rect().size.y) if cam.get_viewport() else 720.0
	for a: Animal in animals:
		if a.state == St.LEAVE or a.sp in out or (a.kind == "surfacer" and a.state != St.SWIM):  # [wildlife] not a longback down below
			continue
		var p: Vector3 = a.pos + Vector3(0, 0.25 * a.size, 0)
		if not cam.is_position_in_frustum(_w(p)):
			continue
		var d: float = _l(cam.global_position).distance_to(p)
		var body: float = _body_size(a)
		var proj: float = body / maxf(d * 2.0 * tan(deg_to_rad(cam.fov) * 0.5), 0.001)
		if proj >= 0.04 or (a.kind in ["swarm", "school", "drift"] and d < 6.0):  # [wildlife] drift
			out.append(a.sp)
	if vh <= 0.0:
		return out
	return out


func _body_size(a: Animal) -> float:
	if FaunaRules.def(a.sp).has("body_m"):
		return float(FaunaRules.def(a.sp)["body_m"])
	match a.kind:
		"surfacer": return 4.0  # [wildlife]
		"deer", "heron", "soarer": return 1.2
		"cat", "quad", "seal": return 0.55
		"bird", "swim", "hopper": return 0.3
	return 0.2


func record_photo(sid: String) -> bool:
	mark_seen(sid)
	if sid in photo_list():
		return false
	photo_list().append(sid)
	GameState.inc_stat("animal_photos")
	var first: bool = Collection.grant("pic_" + sid, true)
	var ph: Node = world.get("photo")
	var msg: String = tr("Photo taken: %s. It's in your Collection.") % tr(str(FaunaRules.def(sid).get("name", sid)))
	if ph and ph.has_method("toast") and bool(ph.get("is_open")):
		ph.call("toast", msg)
	else:
		EventBus.toast.emit(msg, "story")
	return first


## A one-shot animal sound, quieter with distance from the camera.
## [fauna2] Bird sounds are occasional, not constant: each category has one shared cooldown
## (a flock's wings at most every ~2 s, one bird call every 7-16 s, twice as rare at night), so
## dozens of birds never stack up or steal each other's voices mid-sound.
## [v9s] Owner, 2026-11-13: "super annoying to hear the same bird chirp so many times over and over
## ... lively but just peaceful". The numbers now live in data/sound.json "wildlife" (these are the
## fallbacks): the shared gap, a per-species gap (one species never calls twice within it), a cap
## per minute, calls thinning out while Lumi stands still, and the odd short phrase (a second call
## from the same bird a moment later, another take), then real silence. Frogs share a clock too
## (they had none: 15 croaks a minute by a pond).
const SND_CAT: Dictionary = {"flutter": "flutter", "song": "call", "coo": "call", "chirp": "call", "gull": "gull", "quack": "quack", "heron": "call", "frog": "frog",
	"glasswing_call": "glasswing", "skipper_click": "skipper", "mossback_tuck": "mossback", "longback_breath": "longback"}  # [wildlife] own clocks (data/sound.json wildlife.gap_s); the glasswing is not "call": CALL_NEAR (18 m) would mute a bird that circles 18-30 m up
const SND_GAP: Dictionary = {"flutter": Vector2(5.0, 14.0), "call": Vector2(22.0, 50.0), "gull": Vector2(20.0, 60.0), "quack": Vector2(15.0, 40.0), "frog": Vector2(8.0, 40.0),
	"glasswing": Vector2(90.0, 200.0), "skipper": Vector2(25.0, 70.0), "mossback": Vector2(15.0, 40.0), "longback": Vector2(120.0, 300.0)}  # [wildlife] fallbacks
## Bird calls only when a bird is this close to the listener.
const CALL_NEAR: float = 18.0
var _snd_next: Dictionary = {}
## One clock for every bird call in the game (Fauna and the life bed's birds), so calls never pile
## up however many birds there are. calls_played counts them (tests, reports).
static var _call_next_s: float = -1.0
static var calls_played: int = 0
static var _species_next: Dictionary = {}  # [v9s] sound -> real s before which it may not call again
static var _recent: Array = []  # [v9s] real s of the calls in the last minute
static var still_s: float = 0.0  # [v9s] how long Lumi has stood still (set by the live Fauna)


## [v9s] data/sound.json "wildlife" (planet-wide; {} when missing).
static func wild_cfg() -> Dictionary:
	var v: Variant = SoundCfg.cfg().get("wildlife")
	return v if v is Dictionary else {}


## May a bird call play now? One shared gap (data: wildlife.call_gap_s, longer at night and while
## Lumi stands still), a per-species gap for `sound` (wildlife.species_gap_s) and a cap per minute.
static func bird_call_ok(night: float = 0.0, sound: String = "") -> bool:
	var now: float = Time.get_ticks_msec() * 0.001  # real seconds: what the player hears
	if now < _call_next_s:
		return false
	if sound != "" and now < float(_species_next.get(sound, -1.0)):
		return false
	var wc: Dictionary = wild_cfg()
	for i: int in range(_recent.size() - 1, -1, -1):
		if now - float(_recent[i]) >= 60.0:
			_recent.remove_at(i)
	if _recent.size() >= int(wc.get("calls_per_min", 3)):
		return false
	_call_next_s = now + sound_gap("call", night, randf()) * still_mult(still_s)
	if sound != "":
		var sg: float = float((wc.get("species_gap_s", {}) as Dictionary).get(sound, 0.0))
		_species_next[sound] = now + sg * randf_range(0.85, 1.3)
	_recent.append(now)
	calls_played += 1
	return true


## [v9s] How much longer the bird gap gets while Lumi stands still (1 when moving): from
## wildlife.still_after_s it grows to wildlife.still_mult at still_full_s.
static func still_mult(still: float) -> float:
	var wc: Dictionary = wild_cfg()
	var a: float = float(wc.get("still_after_s", 45.0))
	var b: float = maxf(a + 1.0, float(wc.get("still_full_s", 240.0)))
	return lerpf(1.0, float(wc.get("still_mult", 2.5)), clampf((still - a) / (b - a), 0.0, 1.0))


static func sound_gap(cat: String, night: float, r: float) -> float:
	var g: Vector2 = SND_GAP.get(cat, Vector2(0.0, 0.0))
	var dg: Variant = (wild_cfg().get("gap_s", {}) as Dictionary).get(cat)
	if dg is Array and (dg as Array).size() >= 2:
		g = Vector2(float(dg[0]), float(dg[1]))
	if cat == "frog":  # frogs call a little more at night, birds a lot less; r*r: mostly short gaps, now and then a long hush (not a metronome)
		return lerpf(g.x, g.y, r * r) * lerpf(1.0, float(wild_cfg().get("frog_night_mult", 0.85)), clampf(night, 0.0, 1.0))
	return lerpf(g.x, g.y, r) * (1.0 + clampf(night, 0.0, 1.0))


func _sound_ok(sound: String, p: Vector3 = Vector3.INF) -> bool:
	var cat: String = str(SND_CAT.get(sound, ""))
	if cat == "":
		return true
	if _night > 0.5 and sound in ["song", "coo", "chirp"]:
		return false  # the day birds are asleep on their perches
	if cat in ["call", "gull", "quack"]:
		var lis: Vector3 = _l(_cam.global_position) if _cam else _lumi_pos
		if p != Vector3.INF and Vector2(p.x - lis.x, p.z - lis.z).length() > CALL_NEAR:
			return false
		if not bird_call_ok(_night, sound):
			return false
		return true
	if age < float(_snd_next.get(cat, -1.0)):
		return false
	_snd_next[cat] = age + sound_gap(cat, _night, _rng.randf())
	return true


func _sound_at(sound: String, p: Vector3, db: float) -> void:
	if not _sound_ok(sound, p):
		return
	if str(SND_CAT.get(sound, "")) in ["call", "gull", "quack"]:
		db -= 3.0 + 5.0 * _night  # short, soft calls; quieter at night
	var d: float = (_l(_cam.global_position) if _cam else _lumi_pos).distance_to(p)
	var att: float = -20.0 * log(maxf(d, 2.0) / 2.0) / log(10.0)
	if db + att < -40.0:
		return
	Audio.play_at(sound, _w(p), 1.0, db + att, 0.08, "", 1.0e6)  # the level is worked out above; the place is for its caption
	# [v9s] Now and then a bird answers itself a moment later (another take), then silence.
	var ph: Variant = (wild_cfg().get("phrase", {}) as Dictionary).get(sound)
	if ph is Array and (ph as Array).size() >= 3 and _rng.randf() < float(ph[0]) and is_inside_tree():
		var v: float = db + att - 2.0
		get_tree().create_timer(_rng.randf_range(float(ph[1]), float(ph[2])), false).timeout.connect(
			func() -> void: Audio.play(sound, 1.0, v, 0.08))


func _ambience(delta: float) -> void:
	# Crickets at night once the ground is growing again.
	var want: float = _night * clampf(_green_share * 2.5, 0.0, 1.0)
	_cricket_vol = move_toward(_cricket_vol, want, delta * 0.2)
	if _cricket_vol > 0.01:
		if not _crickets.playing and not Audio.holds(_crickets):  # [v8pause]
			_crickets.play()
		AudioVol.set_db(_crickets, linear_to_db(_cricket_vol) - 14.0)  # [qafix] crash fix; [v10snd] was -8
	elif _crickets.playing:
		_crickets.stop()
	if ambience:
		ambience.tick(delta, _night, _sound_at, _lumi_pos)


# --- Dev hooks ---------------------------------------------------------------------------------

func _hide_hud(n: Node = null) -> void:
	for c: Node in (world if n == null else n).get_children():
		if c is CanvasLayer:
			var sc: Script = c.get_script()
			if sc and sc.resource_path in ["res://ui/hud.gd", "res://ui/subtitles.gd", "res://ui/event_hud.gd"]:
				(c as CanvasLayer).visible = false
		elif c.get_child_count() > 0 and not (c is Control) and not (c is Fauna):
			_hide_hud(c)


## [fauna2] A camera spot looking at focus from about (yaw, dist, pitch) that is not inside or
## behind anything: tries 16 yaws either side, then falls back to the clearest one pulled in
## front of what blocks it.
func _shot_eye(focus: Vector3, yaw: float, dist: float, pitch: float) -> Vector3:
	var best := Vector3.INF
	var best_d: float = -1.0
	for k: int in 17:
		var yk: float = yaw + (k + 1) / 2 * 0.37 * (1.0 if k % 2 == 1 else -1.0)
		var bk := Vector3(sin(yk), 0, cos(yk))
		var ek: Vector3 = focus + bk * dist * cos(pitch) + Vector3(0, -sin(pitch) * dist, 0)
		var free: float = _view_clear(focus, ek)
		if free >= 0.999:
			return ek
		if free > best_d:
			best_d = free
			best = ek
	# Nothing fully clear: the clearest view, pulled in to just before the obstacle.
	var dir: Vector3 = best - focus
	return focus + dir * maxf(best_d - 0.6 / maxf(dir.length(), 0.01), 0.15)


## Share (0..1) of the segment focus -> eye that is clear of colliders and building footprints.
func _view_clear(focus: Vector3, eye: Vector3) -> float:
	var frac: float = 1.0
	var lay: CityLayout = world.field.layout
	if lay and not lay.wild:
		for t: int in 24:
			var q: Vector3 = focus.lerp(eye, (t + 1) / 24.0)
			if q.y < 40.0 and lay.surface_at(q.x, q.z) == CityLayout.Surface.BUILDING:
				frac = minf(frac, t / 24.0)
				break
	var w3: World3D = get_world_3d()
	if w3 and w3.direct_space_state:
		var ss: PhysicsDirectSpaceState3D = w3.direct_space_state
		var from: Vector3 = focus + (eye - focus).normalized() * 0.4
		var sph := SphereShape3D.new()
		sph.radius = 0.35
		var q2 := PhysicsShapeQueryParameters3D.new()
		q2.shape = sph
		q2.transform = Transform3D(Basis.IDENTITY, from)
		q2.motion = eye - from
		q2.collision_mask = 1
		var res: PackedFloat32Array = ss.cast_motion(q2)
		if res.size() == 2 and res[0] < 1.0:
			var dd: float = (eye - from).length()
			frac = minf(frac, (0.4 + res[0] * dd) / maxf(0.4 + dd, 0.01))
	return frac


## [v10snd] --cat-probe[=S]: the nearest cat is petted every S seconds (default 9) once one is within
## 12 m, and every state it goes through is logged (`[catprobe]`), so an --audio-capture run
## records the real mix of a cat being followed, petted and left alone (owner: "cats still sound
## like helicopter", the third report; nobody can listen here).
var _cat_probe_t: float = 6.0
var _cat_probe_state: int = -1
func _dev_cat_probe(delta: float) -> void:
	var best: Animal = null
	for a: Animal in animals:
		if a.kind == "cat" and a.state != St.LEAVE and (best == null or a.pos.distance_to(_lumi_pos) < best.pos.distance_to(_lumi_pos)):
			best = a
	if best == null:
		return
	if int(best.state) != _cat_probe_state:
		_cat_probe_state = int(best.state)
		print("[catprobe] t=%.1f cat %.1f m away, state %s" % [age, best.pos.distance_to(_lumi_pos), St.keys()[best.state]])
	_cat_probe_t -= delta
	if _cat_probe_t <= 0.0 and best.pos.distance_to(_lumi_pos) >= 12.0:
		_cat_probe_t = 3.0
		print("[catprobe] t=%.1f nearest cat %.1f m away (%s): brought to Lumi" % [age, best.pos.distance_to(_lumi_pos), St.keys()[best.state]])
		best.pos = _lumi_pos + Vector3(2.5, 0.0, 1.0)
		best.pos.y = _ground_y(best.pos)
	if _cat_probe_t <= 0.0 and best.pos.distance_to(_lumi_pos) < 12.0:
		_cat_probe_t = DevHooks.get_f("cat-probe", 9.0)
		print("[catprobe] t=%.1f pet" % age)
		pet(best)


var _watch_t: float = 0.0
var _watch_up: Dictionary = {}  # key -> times a longback came up


## [wildlife] Dev (--fauna-native-watch[=S]): every S s (default 10) a [fauna] native line per animal of
## Verdance's own species: state, distance to Lumi, and for the sea's ones the cell (sea? rings to
## land); "BAD" marks one where it must never be (a skipper or mossback in water, sea life off the
## sea, a longback near land or Lumi).
func _dev_native_watch(delta: float) -> void:
	_watch_t -= delta
	if _watch_t > 0.0:
		return
	_watch_t = DevHooks.get_f("fauna-native-watch", 10.0)
	var sf: SphereField = world.field as SphereField
	for a: Animal in animals:
		if not bool(FaunaRules.def(a.sp).get("native", false)):
			continue
		var h: int = _hex_at(a.pos)
		var wet: bool = h >= 0 and world.field.is_water(h)
		var info: String = "%s %s %s, Lumi %.1f m, cell %d %s" % [a.sp, a.key.get_slice("|", 2), St.keys()[a.state], _dist_xz(a.pos), h, "water" if wet else "land"]
		var bad: bool = false
		if a.kind in ["drift", "surfacer"] and sf:
			var sea := FaunaSea.of(sf)
			var is_s: bool = wet and sea.is_sea(h, sf.is_water, sf.grid.neighbors)
			var rings: int = sea.land_rings(h, sf.is_water, sf.grid.neighbors) if is_s else 0
			info += " sea %s rings %d" % [str(is_s), rings]
			bad = not is_s or (a.kind == "surfacer" and (rings < FaunaSea.FAR_RINGS or (a.state == St.SWIM and _dist_xz(a.pos) < 15.0)))
			if a.kind == "surfacer":
				info += " depth %.2f, up %d times" % [a.bob, int(_watch_up.get(a.key, 0))]
		elif a.kind in ["skitter", "quad"]:
			bad = wet
			if a.kind == "skitter":
				info += " water within 2.6 m: %s" % str(_wet_near(a.pos, 2.6))
		elif a.kind == "soarer":
			info += " alt %.1f over home %.1f m from Lumi" % [a.pos.y - a.home.y, _dist_xz(a.home)]
		print("[fauna] native %s%s" % [info, " BAD" if bad else ""])


## [wildlife] Dev (--fauna-sea-shore[=K], a coast hub): Lumi to the K-th nearest sea-shore cell of the
## hub region (from the hub's middle, default 0), facing the sea. Add --life-clean-at=S to clean
## round him there (sea life comes back as the shore is cleaned).
func _dev_to_sea_shore() -> void:
	var sf: SphereField = world.field as SphereField
	var patch: Node3D = world.get("patch") as Node3D
	if sf == null or patch == null or not patch.has_method("place_on_sphere"):
		return
	var sea := FaunaSea.of(sf)
	var found: Array = []  # [metres from the hub's middle, land cell, sea cell]
	for c: int in frame_cells:
		if sf.is_water(c):
			continue
		for j: int in sf.grid.neighbors(c):
			if sf.is_water(j) and sea.is_sea(j, sf.is_water, sf.grid.neighbors):
				found.append([_hex_c(c).length(), c, j])
				break
	if found.is_empty():
		return
	found.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) < float(y[0]))
	var e: Array = found[clampi(int(DevHooks.get_f("fauna-sea-shore", 0.0)), 0, found.size() - 1)]
	var dir: Vector3 = sf.grid.centers[int(e[1])]
	var to_sea: Vector3 = sf.grid.centers[int(e[2])] - dir
	patch.call("place_on_sphere", sf.terrain.ground(dir), (to_sea - dir * to_sea.dot(dir)).normalized())
	_lumi_pos = _l(patch.global_position)
	print("[fauna] sea shore: Lumi to cell %d, %.0f m from the hub's middle (%d shore cells in the region)" % [int(e[1]), float(e[0]), found.size()])


## --fauna-look=SPECIES[,dist,pitch,yaw]: put Lumi beside the nearest one and frame both.
## [fauna2] --fauna-look=wide[,dist,pitch,yaw]: a wide shot centred on the busiest patch of
## animals near Lumi (he stands at its edge, watching).
func _dev_look() -> void:
	if age < DevHooks.get_f("fauna-look-at", 0.0):
		return
	_hide_hud()
	var parts: PackedStringArray = DevHooks.get_s("fauna-look", "cat").split(",")
	var sid: String = parts[0]
	var best: Animal = null
	var wide: bool = sid == "wide"
	var wide_c := Vector3.ZERO
	if wide:
		# The busiest patch: the grounded animal with the most others within 9 m.
		var best_n: int = -1
		for a: Animal in animals:
			if not _grounded(a) or a.pos.distance_to(_lumi_pos) > 35.0:
				continue
			var n: int = 0
			var acc := Vector3.ZERO
			for o: Animal in animals:
				if _grounded(o) and o.pos.distance_to(a.pos) < 9.0:
					n += 1
					acc += o.pos
			if n > best_n:
				best_n = n
				best = a
				wide_c = acc / maxf(1.0, float(n))
	for a: Animal in animals:
		if wide:
			break
		if a.sp == sid and a.state != St.LEAVE and (best == null or a.pos.distance_to(_lumi_pos) < best.pos.distance_to(_lumi_pos)):
			best = a
	if best == null:
		if age > DevHooks.get_f("fauna-look-at", 0.0) + 20.0:
			_look_done = true
			print("[fauna] look: no %s here (%s)" % [sid, str(census())])
		return
	_look_done = true
	# Shots: hide one-off particle bursts (level-up sparkles) that would sit on the first frames.
	for c: Node in Vfx.get_children():
		if c is CPUParticles3D:
			(c as CPUParticles3D).emitting = false
			(c as CPUParticles3D).visible = false
	var a: Animal = best
	var patch: Node3D = world.patch
	var side: float = float(parts[4]) if parts.size() > 4 else 1.0
	var gap: float = 1.1 if a.kind == "cat" else (3.5 if a.kind in ["deer", "bird", "swim", "school", "drift"] else 2.0)
	if a.kind == "surfacer":
		gap = 30.0  # [wildlife]
	if wide:
		gap = 5.0
	if DevHooks.has("fauna-gap"):
		gap = DevHooks.get_f("fauna-gap", gap)
	var dir := Vector3(sin(a.yaw + 0.9 * side), 0, cos(a.yaw + 0.9 * side)) * -1.0
	var lp: Vector3 = a.pos + dir * gap
	if a.kind in ["school", "swim", "drift", "surfacer"]:  # [wildlife] drift, surfacer (out to 3x the gap: the sea is wide)
		lp = a.pos + dir * gap
		var f: HexField = world.field
		var found: bool = false
		for mul: float in ([1.0] if a.kind in ["school", "swim"] else [1.0, 1.5, 2.0, 3.0]):
			for k: int in 16:
				var cand: Vector3 = a.pos + Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0)) * gap * mul
				if not f.is_water(_hex_at(cand)):
					lp = cand
					found = true
					break
			if found:
				break
	patch.global_position = Vector3(lp.x, _ground_y(lp) + 0.05, lp.z)
	var to: Vector3 = a.pos - lp
	var base_yaw: float = atan2(to.x, to.z)
	patch.rotation.y = base_yaw + PI  # Lumi's model faces -Z: turn him toward the animal
	var lm: Node = patch.get("model")
	if lm and lm.has_method("look_toward"):
		lm.call("look_toward", a.pos + Vector3(0, 0.2, 0))
	if a.kind == "cat":
		a.yaw = atan2(-(lp.x - a.pos.x), -(lp.z - a.pos.z))
	a.hold = true
	if DevHooks.has("fauna-coat"):
		a.coat = int(DevHooks.get_f("fauna-coat", 0.0))
		if a.rig and a.kind == "cat":
			a.rig.set_coat(FaunaRig.CAT_COATS[a.coat % FaunaRig.CAT_COATS.size()])
	var pose: String = DevHooks.get_s("fauna-pose", "")
	match pose:
		"sit": a.state = St.SIT
		"groom": a.state = St.GROOM
		"sleep": a.state = St.SLEEP
		"pet":
			a.state = St.PET
			_heart(a.pos + Vector3(0, 0.55, 0))
		"graze": a.state = St.GRAZE
		"fly":
			a.state = St.FLY
			a.pos.y += 1.5
		"": a.hold = not DevHooks.has("fauna-free")
	if pose == "pet":
		var pm: Node = patch.get("model")
		if pm and pm.has_method("set_happy"):
			pm.call("set_happy", 1.0)
		if pm and pm.has_method("pet_reach"):
			pm.call("pet_reach", 9999.0)  # [fauna2] hold the reach for the shot
	var cam: Node = world.get("cam")
	if cam:
		# Frame the animal (and Lumi beside it) with the rig's own camera, held still.
		var yaw_off: float = float(parts[3]) if parts.size() > 3 else 0.6
		var dist: float = float(parts[1]) if parts.size() > 1 else 3.2
		var pitch: float = float(parts[2]) if parts.size() > 2 else -0.22
		var rc: Camera3D = cam.get("camera") as Camera3D
		if rc:
			# Our own camera, so nothing that steers the rig can move the shot.
			var c3 := Camera3D.new()
			c3.name = "FaunaShotCam"
			c3.top_level = true
			c3.attributes = rc.attributes
			c3.environment = rc.environment
			c3.near = 0.05
			c3.far = rc.far
			add_child(c3)
			c3.current = true
			var lerp_k: float = DevHooks.get_f("fauna-lerp", 0.0 if a.kind in ["school", "bird", "swarm", "frog", "lizard"] else 0.3)
			var focus: Vector3 = a.pos.lerp(patch.global_position, lerp_k) + Vector3(0, 0.3 * a.size if a.kind != "school" else 0.0, 0)
			if wide:
				focus = wide_c.lerp(patch.global_position, 0.25) + Vector3(0, 0.6, 0)
			if a.kind == "bird":
				focus.y = a.pos.y + 0.12
			if a.kind in ["deer", "heron"] and not wide:
				focus.y += 0.35
			var yw: float = base_yaw + PI + yaw_off
			var back := Vector3(sin(yw), 0, cos(yw))
			var eye: Vector3 = focus + back * dist * cos(pitch) + Vector3(0, -sin(pitch) * dist, 0)
			# [fauna2] Never inside geometry: turn around the subject until the view is clear (ray and
			# sphere casts against the world, plus the layout's building footprints); if no angle is
			# clear, pull in to just in front of the nearest hit.
			eye = _shot_eye(focus, yw, dist, pitch)
			c3.global_transform = Transform3D(Basis.looking_at(focus - eye, Vector3.UP), eye)
			c3.fov = DevHooks.get_f("fauna-fov", 50.0)
	if DevHooks.has("fauna-debug"):
		var hx: int = _hex_at(a.pos)
		var ax: Vector2i = world.field.hex_axial[hx]
		var img: Image = world.view.get("_state_img")
		print("[fauna] state px ", img.get_pixel(ax.x + world.field.radius, ax.y + world.field.radius), " axial ", ax, " center ", _hex_c(hx))
	print("[fauna] look: %s at %s, Lumi at %s (hex %d water=%s clean=%s)" % [sid, str(a.pos), str(patch.global_position), _hex_at(a.pos), str(world.field.is_water(_hex_at(a.pos))), str(world.field.is_clean(_hex_at(a.pos)))])

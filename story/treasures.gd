class_name Treasures
extends Node3D
## A few hidden things to find and keep (data/treasures.json): one per base, each lying at a fixed
## spot in that base's land, some in the open, most under the trash until their hex is cleaned.
## E picks one up: Lumi's beam lifts it into her hopper, it is kept in flags.treasures, and it shows
## on Pause > Keepsakes > Treasures (ui/treasure_shelf.gd) with its note. A planet's full set opens
## one last letter. Calm on purpose: no confetti, no counters over Lumi, one line said once; an
## unfound treasure Lumi is near catches the light now and then (a slow amber glint, the colour
## that means "you can use this").
## Hosted per hub by the hub frame (planet/orbit/hub_frame.gd), like the easter eggs.

const PATH: String = "res://data/treasures.json"
const AMBER := Color(1.0, 0.702, 0.259)  # #ffb342: the one next step / usable
const GLINT_PERIOD_S: float = 5.5
const LIFT_S: float = 0.8
## Drawn a little bigger than the models so they read from the play camera.
const WORLD_SCALE: float = 1.35
const CORNER_M: float = 22.0  # so close to its "near" a find is looked for first (a hex is 10 m)
const REMARK_TRIES: int = 40  # twice a second

static var _cfg: Dictionary = {}
static var _others: Dictionary = {}
static var _crew: Dictionary = {}

var world: Node
var hub_index: int = 0
var _named: bool = false  # this base's town name is saved with its finds (_name_spots)
var frame_cells := PackedInt32Array()
var planet: String = "verdance"
var placed: Array[Dictionary] = []  # {id, def, node, hex, glint}
var _t: float = 0.0
var _poll: float = 0.0
var _dev_use: Dictionary = {}


# --- Data (static: the shelf and the tests read it without a world) ----------------------

static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
	return _cfg


static func planets() -> Array[String]:
	var out: Array[String] = []
	for k: String in (cfg().get("planets", {}) as Dictionary):
		out.append(k)
	return out


static func planet_cfg(pid: String) -> Dictionary:
	return (cfg().get("planets", {}) as Dictionary).get(pid, {})


## The set of the planet's main person: its letter and the card's steps count only these.
static func list(pid: String) -> Array:
	return planet_cfg(pid).get("treasures", [])


## What other people left at the planet's later bases, one to a base (data/planets/<id>/treasures.json).
## Kept, shown and exhibited like the set, but no step waits for them.
static func others(pid: String) -> Array:
	if not _others.has(pid):
		_others[pid] = PlanetFiles.read(pid, "treasures.json").get("treasures", [])
	return _others[pid]


## What the robots turn up while they clean, from the first bases to 100% (data/planets/<id>/finds.json,
## story/crew_finds.gd). They have no base of their own and count for no set and no step.
static func crew(pid: String) -> Array:
	if not _crew.has(pid):
		_crew[pid] = PlanetFiles.read(pid, "finds.json").get("finds", [])
	return _crew[pid]


## [found, total] of the crew's finds.
static func crew_tally(pid: String) -> Vector2i:
	var have: Array = found_ids()
	return Vector2i(crew(pid).filter(func(d: Dictionary) -> bool: return str(d["id"]) in have).size(), crew(pid).size())


static func all(pid: String) -> Array:
	return list(pid) + others(pid) + crew(pid)


static func def(id: String) -> Dictionary:
	for pid: String in planets():
		for d: Dictionary in all(pid):
			if str(d["id"]) == id:
				return d
	return {}


static func planet_of(id: String) -> String:
	for pid: String in planets():
		for d: Dictionary in all(pid):
			if str(d["id"]) == id:
				return pid
	return ""


static func found_ids() -> Array:
	var out: Array = []
	for v: Variant in GameState.flags.get("treasures", []):
		if not (str(v) in out):
			out.append(str(v))
	return out


static func is_found(id: String) -> bool:
	return id in found_ids()


static func found_on(pid: String) -> int:
	var n: int = 0
	for d: Dictionary in list(pid):
		if is_found(str(d["id"])):
			n += 1
	return n


static func total_on(pid: String) -> int:
	return list(pid).size()


## [found, all] of what other people left on a planet.
static func others_tally(pid: String) -> Vector2i:
	var have: Array = found_ids()
	return Vector2i(others(pid).filter(func(d: Dictionary) -> bool: return str(d["id"]) in have).size(), others(pid).size())


static func set_done(pid: String) -> bool:
	return total_on(pid) > 0 and found_on(pid) >= total_on(pid)


## The set letter of a planet as a DocumentView doc ({} until the set is done).
static func set_doc(pid: String) -> Dictionary:
	var s: Dictionary = planet_cfg(pid).get("set", {})
	if s.is_empty() or not set_done(pid):
		return {}
	return {"kind": "letter", "header": "A   L E T T E R", "title": TranslationServer.translate(str(s.get("title", ""))),
		"body": TranslationServer.translate(str(s.get("body", "")))}


## Records a find. Returns false if it was already kept (nothing changes then).
static func keep(id: String) -> bool:
	if is_found(id) or def(id).is_empty():
		return false
	var l: Array = found_ids()
	l.append(id)
	GameState.flags["treasures"] = l
	GameState.inc_stat("treasures_found")
	return true


# --- Hidden CDs ------------------------------------------------------------------------------
# Every CD song of a planet that has a file (data/songs.json found_on, unlock cd) lies hidden at
# one of the planet's "cd_sites", in data order, round the list: a new song file gets a spot by
# itself. The first CD (by the start pad, planet/cd_finds.gd) is not one of them. Picking one up
# adds the song to the CD player for good (Tunes.grant): play it any time with the radio key.
# Rubble drops (planet/cd_finds.gd) skip these songs on that planet.

static func cds(pid: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sites: Array = planet_cfg(pid).get("cd_sites", [])
	if sites.is_empty():
		return out
	var first: String = Tunes.first_cd_song()
	var swap: String = str(Tunes.first_cd_cfg().get("old_song", ""))  # takes the base the first CD left empty
	if swap == first or Tunes.found_on(swap) != Tunes.found_on(first) or not Tunes.has_file(swap):
		swap = ""
	var bonus: String = str(Tunes.cfg().get("first_cd", {}).get("bonus_track", ""))  # owned with the first CD: no base of its own
	var i: int = 0
	for s: Dictionary in Tunes.songs():
		var sid: String = str(s["id"])
		if swap != "" and sid in [first, swap]:
			if sid == swap:
				continue
			sid = swap
		if s.has("secret") or str(s.get("unlock", "cd")) != "cd" or Tunes.found_on(sid) != pid or sid == first or sid == bonus or not Tunes.has_file(sid):
			continue
		out.append({"id": "cd:" + sid, "cd": sid, "kind": "cd", "reveal": "clean", "site": int(sites[i]),
			"name": Tunes.title(sid),
			"max_m": float(planet_cfg(pid).get("cd_max_m", 0.0))})  # how far from the pad it may lie (0: anywhere at the base)
		i += 1
		if i >= sites.size():
			break  # one CD per base at most: the rest stay rubble finds
	return out


## True when this song lies hidden somewhere on that planet (rubble drops leave it alone).
static func cd_hidden(pid: String, song_id: String) -> bool:
	for d: Dictionary in cds(pid):
		if str(d["cd"]) == song_id:
			return true
	return false


## The base a hidden CD lies at (-1: not hidden).
static func cd_site(pid: String, song_id: String) -> int:
	for d: Dictionary in cds(pid):
		if str(d["cd"]) == song_id:
			return int(d["site"])
	return -1


static func is_kept(id: String) -> bool:
	return Tunes.is_found(id.substr(3)) if id.begins_with("cd:") else is_found(id)


# --- In the world --------------------------------------------------------------------------

## Keep the index of every earlier spot, including CDs. _plan uses that
## index in its seed and keeps later finds off the earlier ground.
func _site_plan(entries: Array) -> Array[Dictionary]:
	var here: Array[Dictionary] = []
	var later: Array[Dictionary] = []
	for d: Dictionary in entries:
		if int(d.get("site", -1)) != hub_index:
			continue
		if d.get("after_story", false):
			later.append(d)
		else:
			here.append(d)
	here.append_array(later)
	return here


func setup() -> void:
	planet = _planet_id()
	if hub_index == 0 and world and (Museum.built() or DevHooks.has("museum-built")):
		Museum.attach.call_deferred(world)
	var here := _site_plan(all(planet) + cds(planet))  # include kept and unrevealed finds
	if world and set_done(planet):
		_open_set_letter.call_deferred()  # still owed: Lumi flew off, or the game closed, before it opened
	if here.is_empty() or world == null or not (world.field is SphereField):
		return
	var f: SphereField = world.field
	var avoid: Array[Vector3] = [Vector3.ZERO]
	var so: Node = world.get("orbit")
	if so:  # keep clear of the yard's machines
		for nm: String in ["bench", "depot", "bin", "pod", "signal_tower", "telescope", "radio", "locker", "nursery", "rocket_pad", "stations", "bot_bay"]:
			avoid.append(to_local(so.call("yard_point", nm)))
	var min_r: float = float(cfg().get("min_spawn_m", 22.0))
	var spots: Dictionary = GameState.flags.get("treasure_spots", {}) if GameState.flags.get("treasure_spots") is Dictionary else {}
	for d: Dictionary in here:  # a find that is new to this save keeps off the spots it already has
		var had: Dictionary = _saved_spot(spots, str(d["id"]))
		if not had.is_empty():
			avoid.append(had["pos"] as Vector3)
	for k: int in here.size():
		var d: Dictionary = here[k]
		var id: String = str(d["id"])
		var p: Dictionary = _saved_spot(spots, id)
		if p.is_empty():
			p = _plan(f, d, avoid, min_r, k)
			if p.is_empty():
				push_warning("[treasures] no spot for %s at hub %d" % [id, hub_index])
				continue
			var pos: Vector3 = p["pos"]
			spots[id] = {"hub": hub_index, "hex": int(p["hex"]), "pos": [pos.x, pos.y, pos.z], "yaw": float(p["yaw"])}
			GameState.flags["treasure_spots"] = spots
		avoid.append(p["pos"] as Vector3)
		if not is_kept(id):
			_spawn(p, d)
	_refresh()
	print("[treasures] %s hub %d: %s" % [planet, hub_index, str(placed.map(func(e: Dictionary) -> String:
		return "%s hex %d %s" % [e["id"], int(e["hex"]), "shown" if (e["node"] as Node3D).visible else "under trash"]))])
	if DevHooks.has("treasure-at"):
		_dev_go.call_deferred(DevHooks.get_s("treasure-at", ""))
	if DevHooks.has("treasure-shelf") and hub_index == 0:  # dev: --treasure-shelf=S opens Pause > Keepsakes > Treasures S s in
		_dev_shelf.call_deferred()


## This base's name as the player sees it, when the planet's data has none (other worlds name
## their bases from the globe's towns). "" when it would only say "Base N".
func _here_name() -> String:
	if HubPlan.hub_name(planet, hub_index) != "" or world == null:
		return ""
	var st: Node = world.get_node_or_null("OrbitSites")
	if not (st is OrbitSites):
		return ""
	var n: String = (st as OrbitSites).site_name(hub_index)
	return "" if n == tr("Base %d") % hub_index else n


## Saves this base's town name with every find planned here, once the sites know it (they wire up
## after the hub is built): the shelf then says "Found in Rustmouth", not "Ochre, base 2".
func _name_spots() -> void:
	if HubPlan.hub_name(planet, hub_index) != "":
		_named = true  # Verdance's bases have names of their own
		return
	var n: String = _here_name()
	if n == "":
		return
	_named = true
	var spots: Variant = GameState.flags.get("treasure_spots")
	if not (spots is Dictionary):
		return
	for id: String in (spots as Dictionary):
		var v: Variant = (spots as Dictionary)[id]
		var pid: String = Tunes.found_on(id.substr(3)) if id.begins_with("cd:") else planet_of(id)
		if v is Dictionary and int((v as Dictionary).get("hub", -1)) == hub_index and pid == planet:
			(v as Dictionary)["place"] = n
	print("[treasures] %s hub %d is %s" % [planet, hub_index, n])


## Where a find lies, by the name its base had on the first visit ("" before that).
static func place(id: String) -> String:
	var spots: Variant = GameState.flags.get("treasure_spots")
	if not (spots is Dictionary) or not ((spots as Dictionary).get(id) is Dictionary):
		return ""
	return str(((spots as Dictionary)[id] as Dictionary).get("place", ""))


## A spot chosen once and saved (flags.treasure_spots): it never moves, whatever gets cleaned.
func _saved_spot(spots: Dictionary, id: String) -> Dictionary:
	var v: Variant = spots.get(id)
	if not (v is Dictionary) or int((v as Dictionary).get("hub", -1)) != hub_index:
		return {}
	var a: Array = (v as Dictionary).get("pos", [])
	if a.size() < 3:
		return {}
	return {"id": id, "hex": int((v as Dictionary).get("hex", -1)), "pos": Vector3(float(a[0]), float(a[1]), float(a[2])), "yaw": float((v as Dictionary).get("yaw", 0.0))}


## A new spot on this base's land: under the trash (a dirty hex) for "clean" finds, anywhere open
## for the rest; reachable, off the yard, away from the other finds (story/eggs.gd's planner).
func _plan(f: SphereField, d: Dictionary, avoid: Array[Vector3], min_r: float, k: int) -> Dictionary:
	var id: String = str(d["id"])
	var defs: Dictionary = {id: {"min_spawn_dist": min_r}}
	var seed_v: int = f.seed_value + 4421 + hub_index * 53 + k * 7
	if d.has("by"):  # by the shore, on the heights
		var own: Dictionary = TreasurePlaces.plan(self, f, d, frame_cells, avoid, min_r, seed_v)
		if not own.is_empty():
			return own
	if str(d.get("reveal", "open")) == "clean":
		for ring: Array in _rings(d):
			var mid: Vector3 = ring[0]
			var m: float = ring[1]
			var dirty := PackedInt32Array()
			for c: int in frame_cells:
				if not f.is_clean(c) and (m <= 0.0 or to_local(f.hex_center(c)).distance_to(mid) < m):
					dirty.append(c)
			if dirty.size() > 0:
				var pl: Array[Dictionary] = EasterEggs.plan_spots_cells(self, f, dirty, [id], defs, avoid, seed_v)
				if not pl.is_empty():
					return pl[0]
	var pl2: Array[Dictionary] = EasterEggs.plan_spots_cells(self, f, frame_cells, [id], defs, avoid, seed_v)
	return pl2[0] if not pl2.is_empty() else {}


## Where a find under the trash is looked for, one after the other: [the middle, metres round it] (0: anywhere here).
static func _rings(d: Dictionary) -> Array:
	var out: Array = []
	if d.has("near"):  # the corner of the base it belongs to: [x, z] in metres from the pad
		var at := Vector3(float(d["near"][0]), 0.0, float(d["near"][1]))
		out = [[at, CORNER_M], [at, CORNER_M * 1.8]]
	var max_m: float = float(d.get("max_m", 0.0))  # near the yard: found while the first hexes get cleaned
	# Where the yard and the shore leave no spot that near, a little farther out each time.
	for m: float in ([max_m, max_m * 1.4, max_m * 2.0, max_m * 2.8, 0.0] if max_m > 0.0 else [0.0]):
		out.append([Vector3.ZERO, m])
	return out


func _planet_id() -> String:
	var so: Node = world.get("orbit") if world else null
	var g: Variant = so.get("globe") if so else null
	var sm: Variant = (g as Node).get("site_manager") if g is Node else null
	if sm is Node and (sm as Node).get("planet_id") != null:
		return str((sm as Node).get("planet_id"))
	return "verdance"


func _spawn(p: Dictionary, d: Dictionary) -> void:
	var node: Node3D = CdFinds.build_cd() if d.has("cd") else TreasureProps.build(str(d.get("kind", "")))
	node.name = "Treasure_%s" % p["id"]
	add_child(node)
	node.position = p["pos"]
	node.rotation.y = float(p["yaw"])
	node.scale = Vector3.ONE * WORLD_SCALE
	var glint := _make_glint(TreasureProps.height(str(d.get("kind", ""))) * WORLD_SCALE + 0.12)
	node.add_child(glint)
	glint.scale = Vector3.ONE / WORLD_SCALE
	var e: Dictionary = {"id": str(p["id"]), "def": d, "node": node, "hex": int(p["hex"]), "glint": glint, "phase": randf() * GLINT_PERIOD_S}
	placed.append(e)
	var ia: Variant = world.get("interactables")
	if ia != null:
		(ia as Interactables).register(node, float(cfg().get("use_m", 2.4)), _prompt.bind(e), _pick.bind(e),
			func() -> bool: return node.visible and not is_kept(str(e["id"])))


func _prompt(e: Dictionary) -> String:
	if e["def"].has("cd"):
		return tr("E   Pick up the CD")
	return tr("E   Pick up the %s") % tr(str(e["def"].get("name", "")))


func _shown(e: Dictionary) -> bool:
	if e["def"].get("after_story", false):
		# The local chain ends before the return cards and optional goals.
		# Those can stay open even when every hex on the planet is clean.
		var story: Objectives = world.get("objectives") as Objectives if is_instance_valid(world) else null
		if not is_instance_valid(story) or story.world != world or story.chain.is_empty() or story.step < story.chain.size():
			return false
	if e["def"].has("cd") and not Tunes.first_cd_found():
		return false
	if str(e["def"].get("reveal", "open")) != "clean":
		return true
	var f: HexField = world.field
	var h: int = int(e["hex"])
	return h < 0 or f.is_clean(h)


func _refresh() -> void:
	if not _named:
		_name_spots()
	for e: Dictionary in placed.duplicate():
		if not is_instance_valid(e["node"]) or bool(e.get("taken", false)):
			continue
		if is_kept(str(e["id"])):
			_drop(e)  # kept some other way (another copy of the save, a dev grant): nothing left here
			continue
		(e["node"] as Node3D).visible = _shown(e)


func _drop(e: Dictionary) -> void:
	var ia: Variant = world.get("interactables") if world else null
	var n: Variant = e["node"]
	if is_instance_valid(n):
		if ia != null:
			(ia as Interactables).unregister(n as Node3D)
		(n as Node3D).queue_free()
	placed.erase(e)


func _process(delta: float) -> void:
	_t += delta
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.5
		_refresh()
	if not _dev_use.is_empty() and DevHooks._elapsed >= DevHooks.get_f("treasure-use", 1.0) - 12.0 and not bool(_dev_use.get("moved", false)):
		_dev_use["moved"] = true
		_dev_go(str(_dev_use["id"]))  # again: a hop may have moved Lumi since
	if not _dev_use.is_empty() and DevHooks._elapsed >= DevHooks.get_f("treasure-use", 1.0):
		var du: Dictionary = _dev_use
		_dev_use = {}
		print("[treasures] dev: pressing E by %s at %.1fs, frame %d" % [du["id"], DevHooks._elapsed, Engine.get_process_frames()])
		Input.action_press("interact")
		get_tree().create_timer(0.2, false).timeout.connect(func() -> void: Input.action_release("interact"))
	var patch: Node3D = world.get("patch") if world else null
	var glint_m: float = float(cfg().get("glint_m", 26.0))
	for e: Dictionary in placed:
		if not is_instance_valid(e["node"]) or not is_instance_valid(e["glint"]):
			continue
		var n: Node3D = e["node"]
		var g: MeshInstance3D = e["glint"]
		var near: bool = patch != null and n.visible and not bool(e.get("taken", false)) \
			and OrbitUp.ground_dist(patch.global_position, n.global_position) < glint_m
		if not near:
			g.visible = false
			continue
		# A slow swell and fade, once every few seconds: noticed, never nagging.
		var k: float = fmod(_t + float(e["phase"]), GLINT_PERIOD_S) / 1.6
		var a: float = sin(k * PI) if k < 1.0 else 0.0
		g.visible = a > 0.01
		(g.material_override as StandardMaterial3D).albedo_color = Color(AMBER.r, AMBER.g, AMBER.b, a * 0.85)


func _make_glint(h: float) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = Vector2(0.7, 0.7)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.no_depth_test = false
	m.albedo_texture = _glint_tex()
	m.albedo_color = Color(AMBER.r, AMBER.g, AMBER.b, 0.0)
	var mi := MeshInstance3D.new()
	mi.name = "Glint"
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0, h, 0)
	mi.visible = false
	return mi


static var _tex: GradientTexture2D


## A small soft star: a bright point, a faint halo, four thin rays.
static func _glint_tex() -> Texture2D:
	if _tex:
		return _tex
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.08, Color(1, 1, 1, 0.9))
	g.add_point(0.22, Color(1, 1, 1, 0.18))
	_tex = GradientTexture2D.new()
	_tex.gradient = g
	_tex.fill = GradientTexture2D.FILL_RADIAL
	_tex.fill_from = Vector2(0.5, 0.5)
	_tex.fill_to = Vector2(1.0, 0.5)
	_tex.width = 64
	_tex.height = 64
	return _tex


## E by a treasure: the beam lifts it into Lumi, then it is kept.
func _pick(e: Dictionary) -> void:
	var id: String = e["id"]
	var n: Node3D = e["node"]
	if is_kept(id) or bool(e.get("taken", false)) or not n.visible:
		return
	e["taken"] = true
	(e["glint"] as Node3D).visible = false
	var patch: Node3D = world.get("patch")
	var model: Node = patch.get("model") if patch else null
	if model and model.has_method("beam_at"):
		model.call("beam_at", n.global_position, false)
	# [sound] the sound thread's find / cd_case (PR 54); the old servo until that is in
	_sfx("cd_case" if (e["def"] as Dictionary).has("cd") else "find", 1.0, -6.0, "servo", 1.4, -12.0)
	var from: Vector3 = n.global_position
	var s0: Vector3 = n.scale
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void:
		if not is_instance_valid(n):
			return
		var to: Vector3 = patch.global_position + OrbitUp.up(patch.global_position) * 0.7 if is_instance_valid(patch) else from
		var arc: Vector3 = OrbitUp.up(from) * sin(k * PI) * 0.5
		n.global_position = from.lerp(to, k * k) + arc
		n.scale = s0 * lerpf(1.0, 0.15, k * k), 0.0, 1.0, LIFT_S)
	tw.tween_callback(func() -> void:
		if model and model.has_method("beam_at"):
			model.call("beam_at", null)
		_kept(e))


func _kept(e: Dictionary) -> void:
	var id: String = e["id"]
	_drop(e)
	var d: Dictionary = e["def"]
	if d.has("cd"):
		_kept_cd(str(d["cd"]))
		return
	if not keep(id):
		return
	print("[treasures] kept %s (%d / %d on %s)" % [id, found_on(planet), total_on(planet), planet])
	if not Audio.has_sound("find"):
		Audio.play("chime", 0.9, -10.0)
	EventBus.toast.emit(tr("New for your Collection: %s. See it in the Codex ({open_juno}).") % tr(str(d.get("name", id))), "story")
	if set_done(planet) and d in list(planet):
		_open_set_letter.call_deferred()
	_remark(d)


## What Lumi thinks or Juno says about it ("lumi" or "juno" in the data), as small talk (story/banter.gd):
## once the message bar is free and nobody else is speaking. Left out when that takes too long.
func _remark(d: Dictionary) -> void:
	var who: String = "juno" if d.has("juno") else "lumi"
	if not d.has(who) or not is_instance_valid(world):
		return
	var host: int = world.get_instance_id()
	var flags: Dictionary = GameState.flags
	var pid: String = PlanetCfg.current
	for k: int in REMARK_TRIES:
		await StoryScene.wait(self, 0.5, false)
		if not _same_find(host, flags, pid):
			return
		var talk := world.get_node_or_null("Banter") as Banter
		if talk == null or (who == "juno" and not talk.tag("juno")):
			return
		if talk.aside({"id": "treasure_" + str(d["id"]), "beats": [{who: str(d[who])}]}):
			return


func _kept_cd(song_id: String) -> void:
	if not Tunes.grant(song_id, true):
		return
	print("[treasures] CD kept: %s" % song_id)
	if not Audio.has_sound("cd_case"):
		Audio.play("chime", 1.05, -10.0)
	EventBus.toast.emit(Tunes.discovery_text(song_id), "story")


## One sound, or the older one where this build does not have it yet.
static func _sfx(sound: String, pitch: float, db: float, old: String, old_pitch: float, old_db: float) -> void:
	if Audio.has_sound(sound):
		Audio.play(sound, pitch, db)
	elif old != "":
		Audio.play(old, old_pitch, old_db)


## The last of a planet's treasures: its letter opens once, a moment after the pickup.
func _open_set_letter() -> void:
	var key: String = "treasures_set_%s" % planet
	if bool(GameState.flags.get(key, false)):
		return
	var dv: DocumentView = await _letter_reader(2.5)
	if dv == null:
		return
	var doc: Dictionary = set_doc(planet)
	if doc.is_empty() or bool(GameState.flags.get(key, false)):
		return
	GameState.flags[key] = true
	var so: Node = world.get("orbit")
	if so and so.has_method("set_input"):
		so.call("set_input", false)
	_sfx("find_rare", 1.0, -6.0, "", 1.0, 0.0)  # [sound] the whole set: the Greenfall motif, once
	dv.show_doc(doc)


func _same_find(host: int, flags: Dictionary, pid: String) -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(world) \
		and world.get_instance_id() == host and world.is_inside_tree() and not world.is_queued_for_deletion() \
		and is_same(GameState.flags, flags) and PlanetCfg.current == pid


## A missed letter is still owed on the next visit. Check the reader before polling the screen, too.
func _letter_reader(delay: float) -> DocumentView:
	if not is_inside_tree() or not is_instance_valid(world):
		return null
	var host: int = world.get_instance_id()
	var flags: Dictionary = GameState.flags
	var pid: String = PlanetCfg.current
	# A spread load can yield between the hub hosts and the document view.
	if world.get("doc_view") == null and world.get("building") == true and world.has_signal("built"):
		await Signal(world, &"built")
		if not _same_find(host, flags, pid):
			return null
	if not is_instance_valid(world.get("doc_view")):
		return null
	var dv := world.get("doc_view") as DocumentView
	await StoryScene.wait(self, delay, false)
	while _same_find(host, flags, pid) and is_instance_valid(dv) and world.get("doc_view") == dv:
		if not dv.is_inside_tree() or dv.is_queued_for_deletion():
			return null
		if not dv.is_open and _letter_turn():
			return dv
		await StoryScene.wait(self, 0.5, false)
	return null


## Continue can restore both a set letter and a crew letter. Keep each
## owed through the last page, including a warning or a line still with WREN.
func _letter_turn() -> bool:
	var home: HomewardDirector = HomewardDirector.of(world)
	if home and not home._quiet():  # flight, film or another screen
		return false
	var bar := Subtitles.current
	if is_instance_valid(bar) and bar.world == world and (Subtitles.chat_up or bar.needs_bar()):
		return false
	# A short aside has a bubble but does not reserve the radio.
	var talk := world.get_node_or_null("Banter") as Banter
	if talk and not talk.playing.is_empty():
		return false
	var radio := world.get("wren") as Wren
	return radio == null or not radio.heard() or radio.queued() == 0


func _dev_frame(patch: Node3D, at: Vector3) -> void:
	var so: Node = world.get("orbit")
	var cam: Variant = so.get("cam") if so else null
	var u: Vector3 = OrbitUp.up(patch.global_position)
	var to: Vector3 = at - patch.global_position
	to = (to - u * to.dot(u)).normalized()
	var mot: Variant = patch.get("sphere_motor")
	if mot:
		(mot as SphereMotor).face(patch, to)
	if cam is SphereCam:
		var a: PackedStringArray = DevHooks.get_s("treasure-cam", "4.5,-0.5").split(",")
		var back: Vector3 = -to.rotated(u, 0.4)
		(cam as SphereCam).frame = Basis(u.cross(back).normalized(), u, back)
		(cam as SphereCam).distance = float(a[0])
		if a.size() > 1:
			(cam as SphereCam).pitch = float(a[1])
		(cam as SphereCam).snap()


func _dev_shelf() -> void:
	if DevHooks.has("treasure-sample"):  # dev: --treasure-sample=N marks the first N treasures of this planet found
		for d: Dictionary in list(planet).slice(0, int(DevHooks.get_f("treasure-sample", 3))):
			keep(str(d["id"]))
	while DevHooks._elapsed < DevHooks.get_f("treasure-shelf", 5.0):  # wall clock (slow renders)
		await get_tree().process_frame
	print("[treasures] dev: opening the shelf (%d / %d found)" % [found_on(planet), total_on(planet)])
	ExtrasPanel.open_for(world, "treasures")


## dev: --treasure-at=ID puts Lumi next to that treasure (cleaning its hex first if it lies under
## the trash); add --treasure-use[=S] to press E there S wall-clock seconds after start.
func _dev_go(id: String) -> void:
	for e: Dictionary in placed:
		if id != "" and e["id"] != id:
			continue
		var n: Node3D = e["node"]
		if not n.visible and world.field is SphereField:
			(world.field as SphereField).force_clean(int(e["hex"]))
			_refresh()
		var patch: Node3D = world.get("patch")
		var up: Vector3 = OrbitUp.up(n.global_position)
		var side: Vector3 = n.global_transform.basis.z.normalized()
		side = (side - up * side.dot(up)).normalized()
		patch.global_position = n.global_position + side * DevHooks.get_f("treasure-dist", 1.6) + up * 0.2
		if DevHooks.has("treasure-cam"):  # dev: --treasure-cam=D,P frames Lumi and the find from behind (clips)
			_dev_frame(patch, n.global_position)
		print("[treasures] dev: Lumi by %s at %s (shown %s)" % [e["id"], str(n.global_position), str(n.visible)])
		if DevHooks.has("treasure-use") and _dev_use.is_empty():
			_dev_use = e
		return
	print("[treasures] dev: '%s' is not at this base (placed: %s)" % [id, str(placed.map(func(x: Dictionary) -> String: return x["id"]))])

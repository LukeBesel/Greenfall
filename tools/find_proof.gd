extends Node
## Every find of a planet, found (planet/sites/orbit_sites.gd loads it):
##   godot --headless --path . -- --fresh --orbit --no-intro --hop-skip --orbit-planet=<id> --planet-start=<id> --find-proof[=FROM-TO] --save-dir=find_proof
## Base by base (FROM-TO, as 3-3: only those), for each keepsake, hidden CD, curiosity and part, memory shard and
## old TV planned there: it was laid, on ground Lumi can reach; its hex cleaned, it shows; with Lumi
## beside it the E key's own call takes it; it is kept, the Codex or the collection lists it and its
## place in the Museum counts one more. Each base starts with no curiosity found, so a machine that
## stands at several bases is tried at each. After the last base the crews finish the planet far from
## Lumi: the CDs of the rubble come up near him and the landmarks are in the Codex.
## One [find-proof] PASS or FAIL line per find, exit 1 on a FAIL. Finds without a picture yet are counted.

const SPEED: float = 3.0

var _so: SliceOrbit
var _w: Node
var _lumi: Patch
var _f: SphereField
var _planet: String
var _base: int = 0
var _fails: Array[String] = []
var _passed: int = 0
var _tried: String = ""  # what stood in the way on each side of the last find
var _plain: Array[String] = []  # finds whose picture is not made yet


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_w = get_parent()
	_run()


func _run() -> void:
	while Loader.busy() or _w.get("patch") == null or _w.get("objectives") == null or _w.get("codex") == null \
			or (_w.get("orbit") as SliceOrbit).hub_frame == null or bool(_w.get("building")):
		await get_tree().process_frame
	_so = _w.get("orbit")
	_lumi = _w.get("patch")
	_f = _w.get("field")
	_planet = PlanetCfg.current_or()
	SiteManager.probe_at_once = true
	await _wait(2.0)
	Engine.time_scale = SPEED
	Tunes.find_first_cd()  # CDs lie waiting only once Lumi has the first one
	if not (Tunes.st().get("scratch_left") is Dictionary):
		Tunes.st()["scratch_left"] = {}
	Tunes.st()["scratch_left"][_planet] = 0  # a scratched disc asks a question over the walk
	var sm: SiteManager = _so.globe.site_manager
	var from: int = 0
	var to: int = sm.sites.size() - 1
	var span: PackedStringArray = DevHooks.get_s("find-proof", "").split("-", false)
	if span.size() == 2:  # (a flag without a value reads "1")
		from = clampi(int(span[0]), 0, to)
		to = clampi(int(span[1]), from, to)
	print("[find-proof] %s, bases %d to %d of %d" % [_planet, from, to, sm.sites.size()])
	for i: int in range(from, to + 1):
		await _one_base(sm, i)
	if from == 0 and to == sm.sites.size() - 1:
		await _crews_finish(sm)
	_done()


func _one_base(sm: SiteManager, i: int) -> void:
	_base = i
	var t0: int = Time.get_ticks_msec()
	_forget_eggs()
	if sm.nearest != i:
		GameState.add_currency("cubes", BigNum.from_float(1e9))
		if not await _so.sites.hop_to(i):
			_line(false, "base", "not reached")
			return
	await TargetAudit.site_settled(sm, i, get_tree())
	var hf: HubFrame = _so.hub_frame
	var ready: Callable = func() -> bool:
		var eg: Node = hf.node("EasterEggs")
		return hf.hub == i and not bool(hf.get("_switching")) and eg is EasterEggs and not (eg as EasterEggs)._placing_eggs \
			and hf.node("Treasures") != null and (VisionTvs.slot_of(i) < 0 or hf.node(VisionTvs.HOST_KEY) != null)
	if not await _until(ready, 90.0):
		_line(false, "base", "its finds were not laid in time")
		return
	# The town can finish after them; what it built over steps aside a moment later (story/eggs.gd).
	var t: TargetReach = TargetReach.for_world(_w, true)
	await _until(func() -> bool: return t.keep_out == null or (hf.node("EasterEggs") as EasterEggs)._walls_known == t.keep_out.version, 10.0)
	await _treasures(hf.node("Treasures") as Treasures)
	await _eggs(hf.node("EasterEggs") as EasterEggs)
	if VisionTvs.slot_of(i) >= 0:
		await _tv(hf.node(VisionTvs.HOST_KEY) as VisionTvs)
	if i == 0:
		await _shards()
	print("[find-proof] base %d done in %d s" % [i, (Time.get_ticks_msec() - t0) / 1000])


# --- The kinds ---------------------------------------------------------------------------------------

func _treasures(t: Treasures) -> void:
	for d: Dictionary in Treasures.all(_planet) + Treasures.cds(_planet):
		if int(d.get("site", -1)) != _base:
			continue
		var id: String = str(d["id"])
		var cd: bool = d.has("cd")
		var song: String = str(d.get("cd", ""))
		var kind: String = "CD" if cd else "keepsake"
		var e: Dictionary = {}
		for x: Dictionary in t.placed:
			if str(x["id"]) == id:
				e = x
		if e.is_empty():
			_line(false, kind, id + " has no place")
			continue
		var kept: Callable = func() -> bool: return Treasures.is_kept(id)
		var listed: Callable = func() -> bool: return song in Tunes.found() and song in Tunes.listed() if cd \
			else id in Treasures.found_ids() and not Museum.exhibit(id).is_empty()
		# This walk starts fresh. Visit the extra slots in their real story
		# window, then put the active card back before the next stop.
		var story: Objectives = _w.get("objectives")
		var before := story.step
		var running := story.is_processing()
		if d.get("after_story", false):
			story.set_process(false)  # no goal checks against the temporary step
			story.step = story.chain.size()
		await _find(kind, id, e["node"], int(e["hex"]), kept, listed, _exhibits("cds") if cd else [Museum.exhibit(id)], "" if cd else "treasure:" + id)
		if d.get("after_story", false) and is_instance_valid(story):
			story.step = before
			story.set_process(running)


func _eggs(eg: EasterEggs) -> void:
	for id: String in eg.globe_eggs(Economy.read_json("res://data/eggs.json"), _planet, _f.seed_value):
		var d: Dictionary = eg.defs[id]
		var parts: int = int(d.get("parts", 1))
		for part: int in parts + (1 if d.has("final") else 0):
			var name_: String = id if parts == 1 else "%s %d of %d" % [id, part + 1, parts + (1 if d.has("final") else 0)]
			var e: Dictionary = {}
			for x: Dictionary in eg.placed:
				if str(x["id"]) == id and int(x["part"]) == part:
					e = x
			if e.is_empty():
				_line(false, "curiosity", name_ + " has no place")
				continue
			var last: bool = part >= parts - 1 and (part == parts or not d.has("final"))
			var kept: Callable = func() -> bool: return EasterEggs.is_found(id) if parts == 1 or part == parts else EggCollect.has_part(id, part)
			var listed: Callable = func() -> bool:
				if str(d.get("trigger", "")) != "chain":
					return _egg_listed(id)
				return _egg_listed(id) if last else Codex.kept_parts(id).size() > 0
			var shelf: Array = _exhibits("egg_parts", id)
			if last:
				shelf += _exhibits("eggs")
			await _find("curiosity", name_, e["node"], int(e["hex"]), kept, listed, shelf, "egg:" + id, str(d.get("trigger", "")))


func _egg_listed(id: String) -> bool:
	return Codex.curiosities().any(func(c: Dictionary) -> bool: return str(c["id"]) == id and bool(c["found"]))


func _tv(v: VisionTvs) -> void:
	if v == null or not is_instance_valid(v.tv):
		_line(false, "TV", "base %d's set has no place" % _base)
		return
	var id: String = v.vision_id
	var kept: Callable = func() -> bool: return VisionTvs.is_found(id)
	await _until(func() -> bool: return not StoryScene.busy(_w), 60.0)
	await _find("TV", id, v.tv, -1, kept, func() -> bool: return id in VisionTvs.found_ids(_planet), _exhibits("visions"), "")


func _shards() -> void:
	var sh: ShardSystem = _w.get("shards")
	if sh == null:
		return
	for i: int in sh.docs.size():
		var id: String = str(sh.docs[i]["id"])
		var hid: int = -1
		for h: int in sh._placed:
			if int(sh._placed[h]) == i:
				hid = h
		if hid < 0:
			_line(false, "shard", id + " has no place")
			continue
		var listed: Callable = func() -> bool:
			Codex.scan(null)
			return Codex.is_unlocked("shards:" + id) and not Codex.entry("shards:" + id).is_empty()
		if not _f.is_clean(hid):
			_clean(hid)
		if not await _until(func() -> bool: return sh._visible.has(hid), 5.0):
			_line(false, "shard", id + " did not surface")
			continue
		await _find("shard", id, sh._visible[hid], hid, func() -> bool: return sh.found(i), listed, _exhibits("shards"), "shards:" + id)


## Crews clean every base's land as they do while Lumi is on another planet.
func _crews_finish(sm: SiteManager) -> void:
	var rubble: Array[String] = Tunes.cds_left(_planet).filter(func(id: String) -> bool: return not Treasures.cd_hidden(_planet, id))
	for c: int in sm._region_of:
		SphereWork.write_cell(_so.globe.cells, _f, c, 0.0)
	var n: Vector2i = sm.live_counts()
	_line(n.x >= n.y, "planet", "the crews finished it (%d of %d hexes)" % [n.x, n.y])
	var cf: CdFinds = _w.find_child("CdFinds", true, false) as CdFinds
	for id: String in rubble:
		if not await _until(func() -> bool: return cf._discs.has(id) or Tunes.is_found(id), 30.0):
			_line(false, "CD", id + " never comes up")
			continue
		var before: int = _count(_exhibits("cds"))
		var why: String = ""
		if not Tunes.is_found(id):
			var at: Vector3 = (cf._discs[id] as Node3D).global_position
			why = TargetReach.for_world(_w, true).reach(at)
			_lumi.place_on_sphere(at + at.normalized() * 0.2, _lumi.global_basis.z)
			if not await _until(func() -> bool: return Tunes.is_found(id), 10.0):
				why += " not picked up"
			elif _count(_exhibits("cds")) <= before:
				why += " the Museum does not count it"
		_line(why == "", "CD", "%s (rubble)%s" % [id, "" if why == "" else ": " + why])
	await _wait(3.0)
	for d: Dictionary in _f.landmark_defs:
		if Economy.landmark_is_junk(str(d["id"])):
			_line(Codex.is_unlocked("landmarks:" + str(d["id"])), "landmark", str(d["id"]) + " is in the Codex")


# --- One find ----------------------------------------------------------------------------------------

func _find(kind: String, id: String, n: Node3D, hid: int, kept: Callable, listed: Callable, shelf: Array, picture: String, trigger: String = "") -> void:
	var at: Vector3 = n.global_position
	var pad_m: float = _so.globe.site_manager.pad_xf(_base).origin.distance_to(at)
	var what: String = "%s, %.0f m from the pad" % [id, pad_m]
	var wrong: Array[String] = []
	var no: String = TargetReach.for_world(_w, true, n).reach(at)
	if no != "":
		wrong.append("out of reach (%s)" % no)
	if kept.call():
		_line(wrong.is_empty(), kind, what + (", found in passing" if wrong.is_empty() else ": " + "; ".join(wrong)))
		return
	var before: int = _count(shelf)
	if hid >= 0 and not _f.is_clean(hid):
		_clean(hid)
	if not await _until(func() -> bool: return is_instance_valid(n) and n.is_visible_in_tree(), 5.0):
		wrong.append("not shown on its clean hex")
	elif not await _take(n, kept, trigger) and not (await _stepped_aside(n, at) and await _take(n, kept, trigger)):
		wrong.append("Lumi cannot take it (prompt '%s'; tried%s)" % [_so.interact_prompt(_lumi), _tried])
	else:
		if not listed.call():
			wrong.append("not listed as found")
		if not shelf.is_empty() and _count(shelf) <= before:
			wrong.append("the Museum does not count it")
	if picture != "" and not CodexArt.has(picture) and not picture in _plain:
		_plain.append(picture)
	_line(wrong.is_empty(), kind, what + ("" if wrong.is_empty() else ": " + "; ".join(wrong)))


## The last footprints of a town can come in while Lumi already stands there: what they cover moves.
func _stepped_aside(n: Variant, from: Vector3) -> bool:
	return await _until(func() -> bool: return is_instance_valid(n) and (n as Node3D).global_position.distance_to(from) > 0.5, 5.0)


## Lumi beside it, from one side after another until E means this find; then E.
func _take(n: Node3D, kept: Callable, trigger: String) -> bool:
	var at: Vector3 = n.global_position
	var up: Vector3 = at.normalized()
	var front: Vector3 = n.global_basis.z.slide(up).normalized()
	var ia: Interactables = _w.get("interactables")
	var by_hand: bool = ia._items.any(func(e: Dictionary) -> bool: return e["node"] == n)
	_tried = ""
	for m: float in [1.5, 2.0, 1.1]:
		for k: int in 8:
			var q: Vector3 = _f.terrain.ground((at + front.rotated(up, k * PI * 0.25) * m).normalized())
			if not TargetReach.for_world(_w, true).is_free(q.normalized()):
				_tried += " shut(%s)" % TargetReach.for_world(_w, true).why(q.normalized())
				continue
			_lumi.place_on_sphere(q + up * 0.2, at - q)
			for j: int in 4:
				await get_tree().physics_frame
			if trigger in ["near", "watched"]:
				if await _until(kept, 9.0):
					return true
				_tried += " %.1fm" % _lumi.global_position.distance_to(at)
				continue
			if trigger == "night":
				_night()
			var e: Dictionary = ia.nearest(_lumi.global_position)
			if by_hand and (e.is_empty() or e["node"] != n):
				_tried += " %s(%.1f/%.1fm)" % [e["node"].name if not e.is_empty() else "none", _lumi.global_position.distance_to(at), _lumi.global_position.distance_to(q)]
				continue
			if _so.interact_prompt(_lumi) == "":
				continue
			_so.try_interact(_lumi)
			if await _until(kept, 40.0 if trigger == "night" or n.name.begins_with("Egg_tv") else 6.0):
				return true
	return false


func _clean(hid: int) -> void:
	_f.force_clean(hid)
	EventBus.hex_cleaned.emit(hid, _f.hex_center(hid), BigNum.new(0.0))


func _night() -> void:
	var sky: SkyDirector = _w.get("sky_director")
	sky.time_of_day = 0.0
	if sky.get("spin") != null and sky.has_method("phase_for"):
		sky.set("spin", sky.call("phase_for", 0.0, _lumi.global_position))


## The letter of a full set opens a moment after its last find and stops the game, even in a flight.
func _process(_delta: float) -> void:
	if _so and _so.hub_frame:
		_quiet()


## Papers, pictures and films a find opens are left at once.
func _quiet() -> void:
	var dv: DocumentView = _w.get("doc_view")
	if dv and dv.is_open:
		dv.close_doc()
	if VisionPlayer.playing():
		VisionPlayer.current.close()
	for n: Node in _so.hub_frame.find_children("*", "TvBroadcast", true, false) + _so.hub_frame.find_children("*", "StarPeek", true, false):
		n.call("close")


func _forget_eggs() -> void:
	for key: Variant in GameState.flags.keys():
		if str(key).begins_with("egg_") or str(key) in ["eggs_found", "museum_eggs", "museum_gnomes", "eggs_wild"]:
			GameState.flags.erase(key)


func _exhibits(kind: String, ref: String = "") -> Array:
	return Museum.exhibits().filter(func(x: Dictionary) -> bool: return str(x["kind"]) == kind and (ref == "" or str(x.get("ref", "")) == ref))


func _count(shelf: Array) -> int:
	var n: int = 0
	for x: Dictionary in shelf:
		n += Museum.progress(x).x
	return n


func _until(ok: Callable, most_s: float) -> bool:
	var t: float = 0.0
	while t < most_s:
		if ok.call():
			return true
		await get_tree().process_frame
		t += get_process_delta_time()
	return bool(ok.call())


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _line(ok: bool, kind: String, what: String) -> void:
	print("[find-proof] %s base %d %s %s" % ["PASS" if ok else "FAIL", _base, kind, what])
	if ok:
		_passed += 1
	else:
		_fails.append("base %d %s %s" % [_base, kind, what])


func _done() -> void:
	Engine.time_scale = 1.0
	var laid: Dictionary = {}
	for l: Dictionary in _f.landmarks:
		laid[str(l["model"])] = int(laid.get(str(l["model"]), 0)) + 1
	print("[find-proof] landmarks laid on this walk: %s" % str(laid))
	if not _plain.is_empty():
		print("[find-proof] no picture yet for %d: %s" % [_plain.size(), ", ".join(_plain)])
	print("[find-proof] %s: %d passed, %d failed%s" % [_planet, _passed, _fails.size(), "" if _fails.is_empty() else "\n  " + "\n  ".join(_fails)])
	get_tree().quit(0 if _fails.is_empty() else 1)

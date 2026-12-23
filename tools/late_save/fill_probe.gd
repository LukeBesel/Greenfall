extends Node
## Late save maker, step 2: takes the world the game has loaded and hands over the rest, up to the
## fullest world a player could own: every hex that counts clean, paid, planted and Thriving, every
## base built at level 5, --ls-robots=N robots over all bases, --ls-bales=M bales waiting, every
## decoration, find, song and page, the Museum. Then it plays --ls-play=S game seconds, saves with the
## real SaveManager and quits. Nothing is bought: this says nothing about balance.
## --ls-robots=-1 keeps the crew as it is; --ls-share=0.5 fills only half of the hexes.

const MIX: Array[String] = ["scoopie", "scoopie", "scoopie", "haulbug", "scoopie", "multibot", "scoopie", "haulbug"]

var so: SliceOrbit


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _say(t: String) -> void:
	print("[late-save] %.1f s  %s" % [Time.get_ticks_msec() / 1000.0, t])


func _run() -> void:
	var tree := get_tree()
	while so == null or so.crews == null or so.crews.crew == null or Loader.active:
		await tree.process_frame
		var s: Node = tree.current_scene
		so = (s as SliceOrbit) if s is SliceOrbit else (s.get("orbit") as SliceOrbit if s and s.get("orbit") is SliceOrbit else null)
	for i: int in 30:
		await tree.process_frame
	_say("in %s" % CradleMode.world_name())
	seed(20261223)
	_bases()
	_finds()
	await _land(clampf(DevHooks.get_f("ls-share", 1.0), 0.0, 1.0))
	_decor()
	await _crew(int(DevHooks.get_f("ls-robots", -1.0)), int(DevHooks.get_f("ls-bales", 0.0)))
	GameState.stats["time_played"] = maxf(float(GameState.stats.get("time_played", 0.0)), DevHooks.get_f("ls-hours", 50.0) * 3600.0)
	GameState.add_currency("cubes", BigNum.from_float(1.0e9))
	var left := DevHooks.get_f("ls-play", 20.0)
	while left > 0.0:
		await tree.process_frame
		left -= get_process_delta_time()
	var pc: Vector2i = so.sites.sm.planet_counts()
	var t := Time.get_ticks_usec()
	var ok := SaveManager.save_game()
	var bytes := FileAccess.open(SaveManager.slot_path(), FileAccess.READ).get_length()
	_say("SAVED %s %s in %.0f ms: %d bytes, %d of %d hexes clean, %d planted cells, %d slots, %d robots, %d bales" % [SaveManager.slot_path(), str(ok),
		(Time.get_ticks_usec() - t) / 1000.0, bytes, pc.x, pc.y, _garden().hex_slots.size(), _garden().slot_species.size(), so.crews.crew.units.size(), so.crews.crew.bales.size()])
	tree.quit(0 if ok else 1)


func _garden() -> Garden:
	return so.w.get("garden") as Garden


func _bases() -> void:
	var sm: SiteManager = so.sites.sm
	for i: int in sm.sites.size():
		sm.set_built(i, true)
		sm.levels[i] = 5
		sm.growth_m[i] = SiteManager.GROW_MAX_M
		GameState.flags["hub_woken_%d" % i] = true
	GameState.orbit["hubs_flown"] = range(sm.sites.size())
	_say("%d bases built at level 5" % sm.sites.size())


func _finds() -> void:
	var ids := func(defs: Array) -> Array: return defs.map(func(d: Dictionary) -> String: return str(d["id"]))
	var f: Dictionary = GameState.flags
	f["museum_eggs"] = ids.call(Codex.egg_defs())
	f["eggs_found"] = ids.call(Codex.egg_defs())
	f["trinkets"] = ids.call(Collection.defs())
	f["shards_found"] = ids.call(Economy.read_json("res://data/shards.json").get("shards", []))
	f["visions_found"] = ids.call(VisionTvs.visions())
	f["treasures"] = []
	for p: String in Treasures.planets():
		(f["treasures"] as Array).append_array(ids.call(Treasures.list(p)))
	for s: Dictionary in Tunes.songs():
		if not Tunes.is_found(str(s["id"])):
			(Tunes.st()["found"] as Array).append(str(s["id"]))
	var pages: Array = []
	var cx: Dictionary = Economy.read_json("res://data/codex.json")
	for c: Dictionary in cx.get("categories", []):
		for k: String in (cx.get(str(c["id"]), {}) as Dictionary):
			pages.append("%s:%s" % [c["id"], k])
	f["codex"] = pages
	f["museum_built"] = true
	_say("%d songs, %d pages, %d trinkets" % [(Tunes.st()["found"] as Array).size(), pages.size(), (f["trinkets"] as Array).size()])


func _land(share: float) -> void:
	var sm: SiteManager = so.sites.sm
	var g := _garden()
	var hl := so.w.get("hex_levels") as HexLevels
	var f: SphereField = so.globe.field
	var pd := so.globe.get("planet") as PlanetData
	var paid: Dictionary = GameState.orbit.get("hexes_paid", {})
	var window := PackedByteArray()
	window.resize(hl._window)
	window.fill(100)
	var all: Array = sm._region_of.keys()
	var n := 0
	for i: int in int(all.size() * share):
		var c: int = all[i]
		if not sm.counts_for_pct(c, true):
			continue
		if sm.cells.is_dirty(c):
			sm.cells.set_junk(c, 0.0)
			if f.materialized[c] == 1:
				f.sweep_cell(c)
			else:
				f.hex_left[c] = 0.0
			SphereWork.sync_clean(sm.cells, f, c)
			pd.set_junk(c, 0.0)
			pd.mark_clean(c)
		paid[str(c)] = true
		hl.track(c)
		if not hl.levels.has(c):
			continue
		g.ensure_hex(c)
		for s: int in g.hex_slots.get(c, PackedInt32Array()):
			if g.slot_species[s] < 0 and (randf() > 0.9 or not g.plantable(s)):
				continue
			if g.slot_species[s] < 0:
				g.slot_species[s] = g._pick_species(s)
			g.slot_stage[s] = 4
			g.slot_progress[s] = 0.0
			g.slot_water[s] = Garden.AUTO_WATER
			g._update_inst(s)
		g._recount(c)
		hl.levels[c] = HexLevels.MAX_LEVEL
		sm.cells.set_level(c, HexLevels.MAX_LEVEL)
		hl._ring[c] = window
		hl._ring_i[c] = randi() % window.size()
		hl._ring_n[c] = window.size()
		hl._ring_sum[c] = 100 * window.size()
		n += 1
		if n % 200 == 0:
			await get_tree().process_frame
	GameState.orbit["hexes_paid"] = paid
	hl._recalc_bonus()
	_say("%d hexes clean and Thriving, %d plant slots" % [n, g.slot_species.size()])


func _decor() -> void:
	var items: Array = []
	var k := 0
	for r: int in 14:
		for t: Dictionary in Decor.types():
			items.append({"t": str(t["id"]), "x": 14 + (k % 20) * 3, "z": -30 + int(k / 20.0) * 3, "r": k % 4})
			k += 1
	var dc := (so.w.get("hub_frame") as Object) if so.w.get("hub_frame") else null
	var live: Decor = dc.call("node", "Decor") as Decor if dc and dc.has_method("node") else null
	if live == null:
		live = so.w.find_child("Decor", true, false) as Decor
	if live:
		for it: Dictionary in items:
			live._add(it, false)
	else:
		GameState.world["decor"] = {"items": items}
	var far := {}
	for i: int in range(1, so.sites.sm.sites.size()):
		far[str(i)] = {"items": items.duplicate(true)}
	GameState.world["orbit_decor"] = far
	_say("%d decorations at every base (live %s)" % [items.size(), str(live != null)])


func _crew(robots: int, bales: int) -> void:
	var crew: SphereCrew = so.crews.crew
	var k := 0
	while crew.units.size() < robots:
		var hub: int = crew.hubs[k % crew.hubs.size()]
		var around: PackedInt32Array = crew.grid.cells_around(hub, 3)
		var u := crew.spawn(MIX[(k / crew.hubs.size()) % MIX.size()], 3, around[(k * 7 + 1) % around.size()], hub)
		for key: String in SphereCrew.LOG_KEYS:
			u["log"][key] = snappedf(randf() * 9000.0, 0.001) + 0.123456789
		k += 1
		if k % 100 == 0:
			await get_tree().process_frame
	for i: int in bales - crew.bales.size():
		var hub: int = crew.hubs[i % crew.hubs.size()]
		var around: PackedInt32Array = crew.grid.cells_around(hub, 12)
		var c: int = around[randi() % around.size()]
		if crew.cells.state[c] == 5:
			c = hub
		crew._bale_seq += 1
		crew.bales.append({"id": crew._bale_seq, "cell": c, "dir": crew.grid.centers[c], "value": randf_range(400.0, 1200.0), "units": randf_range(60.0, 250.0), "claimed": ""})
	_say("%d robots, %d bales" % [crew.units.size(), crew.bales.size()])

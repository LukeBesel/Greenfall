extends Node
## [O209] Cost of the projected-income / projected-% reads behind the system map, on a loaded
## profile whose other worlds have saves (made by tools/opus/o206 five-world loops).
## Production calls only: RemoteProgress.snapshot / estimate_gain / saved_pct, Homeward.clean_share
## / projected, SystemMap.shared(world).open_map() and close_map().
## Cold = RemoteProgress's caches empty, as RemoteProgress.arrive() leaves them after every landing.

var lines: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _say(t: String) -> void:
	print("[o209] " + t)
	lines.append(t)


static func arg(key: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.split("=", true, 1)[1]
	return fallback


static func stat(v: Array) -> Dictionary:
	if v.is_empty():
		return {"n": 0, "median": 0, "max": 0, "min": 0}
	var s := v.duplicate()
	s.sort()
	return {"n": s.size(), "median": s[s.size() / 2], "max": s[-1], "min": s[0]}


static func st(v: Array) -> String:
	var s := stat(v)
	return "n=%d med %d / min %d / max %d us" % [s.n, s.median, s.min, s.max]


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _cold() -> void:
	(RemoteProgress as Script).set("_snaps", {})
	(RemoteProgress as Script).set("_gains", {})


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	var w: Node = null
	while true:
		var sc := get_tree().current_scene
		var os_ := OrbitSites.of(sc) if sc else null
		if os_ and os_.sm and not Loader.active and BuildBudget.current == null:
			w = sc
			break
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 300000:
			_say("FAIL no loaded globe")
			get_tree().quit(2)
			return
	await _frames(240)
	var reps := int(arg("o209-reps", "7"))
	var away := float(arg("o209-away", "3600"))
	var worlds: Array = CradleMode.worlds()
	_say("boot %.1f s, on planet %d, %d worlds in the profile, %d other visited (with a save)" % [(Time.get_ticks_msec() - t0) / 1000.0, Homeward.current_planet(), worlds.size(), RemoteProgress.visited_worlds().size()])
	# Fixture: play time elsewhere on every other world (what tick() adds while Lumi is here), so
	# the map shows projected values (estimate_gain > 0). In memory only.
	for wr: Dictionary in RemoteProgress.visited_worlds():
		wr["away_s"] = away
	# 1. Per world: file, JSON size, cold read and snapshot.
	for wr: Dictionary in RemoteProgress.visited_worlds():
		var slot := int(wr.get("slot", -1))
		var p: String = SaveManager.slot_path(slot)
		var f := FileAccess.open_compressed(p, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		var chars := f.get_as_text().length() if f else -1
		f = null
		var t_read: Array = []
		var t_snap: Array = []
		var t_gain: Array = []
		var t_warm: Array = []
		for r: int in reps:
			var t := Time.get_ticks_usec()
			var d := SaveManager.read_world(p)
			t_read.append(Time.get_ticks_usec() - t)
			d = {}
			_cold()
			t = Time.get_ticks_usec()
			RemoteProgress.snapshot(wr)
			t_snap.append(Time.get_ticks_usec() - t)
			(RemoteProgress as Script).set("_gains", {})
			t = Time.get_ticks_usec()
			RemoteProgress.estimate_gain(wr)
			t_gain.append(Time.get_ticks_usec() - t)
			t = Time.get_ticks_usec()
			RemoteProgress.estimate_gain(wr)
			RemoteProgress.saved_pct(wr)
			t_warm.append(Time.get_ticks_usec() - t)
		var snap := RemoteProgress.snapshot(wr)
		_say("world %s (slot %d, planet %s): file %d bytes, %d JSON chars, robots %d, hubs %d | read_world %s | cold snapshot %s | estimate_gain after snapshot %s | warm estimate_gain+saved_pct %s | gain %.4f" % [
			str(wr.get("name", "?")), slot, str(snap.get("planet_id", "?")), FileAccess.get_file_as_bytes(p).size(), chars, (snap.get("robots", []) as Array).size(), (snap.get("hubs", []) as Array).size(),
			st(t_read), st(t_snap), st(t_gain), st(t_warm), RemoteProgress.estimate_gain(wr)])
	# 2. All planets' values as the map reads them: cold (first read after a landing) and warm.
	var t_cold: Array = []
	var t_hot: Array = []
	for r: int in reps:
		_cold()
		var t := Time.get_ticks_usec()
		for k: int in Homeward.planets().size():
			Homeward.clean_share(k)
			Homeward.projected(k)
		t_cold.append(Time.get_ticks_usec() - t)
		t = Time.get_ticks_usec()
		for k: int in Homeward.planets().size():
			Homeward.clean_share(k)
			Homeward.projected(k)
		t_hot.append(Time.get_ticks_usec() - t)
	_say("clean_share+projected for all %d planets: cold %s | warm %s" % [Homeward.planets().size(), st(t_cold), st(t_hot)])
	# 3. The real map: open (cold, then warm), close.
	var map := SystemMap.shared(w)
	await _frames(2)
	var o_cold: Array = []
	var o_warm: Array = []
	var o_none: Array = []
	var snaps_after: Array = []
	for r: int in reps:
		_cold()
		var t := Time.get_ticks_usec()
		map.open_map()
		o_cold.append(Time.get_ticks_usec() - t)
		snaps_after.append(((RemoteProgress as Script).get("_snaps") as Dictionary).size())
		await _frames(3)
		map.close_map()
		await _frames(3)
		var held: Dictionary = ((RemoteProgress as Script).get("_snaps") as Dictionary).duplicate()
		t = Time.get_ticks_usec()
		map.open_map()
		o_warm.append(Time.get_ticks_usec() - t)
		# Re-reads during a warm open: entries whose snapshot object changed.
		var reread := 0
		for k: Variant in held:
			var now: Variant = ((RemoteProgress as Script).get("_snaps") as Dictionary).get(k)
			if not (now is Dictionary) or not is_same((now as Dictionary)["snap"], (held[k] as Dictionary)["snap"]):
				reread += 1
		if reread > 0:
			_say("warm open re-read %d snapshots" % reread)
		await _frames(3)
		map.close_map()
		await _frames(3)
	# Baseline: same open with no other world projected (away 0 = estimate_gain returns before reading).
	var vis: Array = RemoteProgress.visited_worlds()
	for wr: Dictionary in vis:
		wr["away_s"] = 0.0
	for r: int in reps:
		_cold()
		var t := Time.get_ticks_usec()
		map.open_map()
		o_none.append(Time.get_ticks_usec() - t)
		await _frames(3)
		map.close_map()
		await _frames(3)
	for wr: Dictionary in vis:
		wr["away_s"] = away
	_say("open_map cold (after a landing) %s | warm %s | cold with no away time (estimate skipped, saved_pct still reads) %s | snapshots cached after a cold open %s" % [st(o_cold), st(o_warm), st(o_none), str(snaps_after)])
	# 4. The map's 1 s refresh (clean_share per planet) while open: paused, so the away count stands.
	_cold()
	map.open_map()
	var refresh: Array = []
	for r: int in 30:
		var t := Time.get_ticks_usec()
		for k: int in Homeward.planets().size():
			Homeward.clean_share(k)
		refresh.append(Time.get_ticks_usec() - t)
	# The away count moving (the telescope's view while play runs): estimate recomputed per world.
	var moving: Array = []
	for r: int in 30:
		for wr: Dictionary in RemoteProgress.visited_worlds():
			RemoteProgress.add_away(wr, 1.0)
		var t := Time.get_ticks_usec()
		for k: int in Homeward.planets().size():
			Homeward.clean_share(k)
		moving.append(Time.get_ticks_usec() - t)
	map.close_map()
	_say("1 s refresh (clean_share x %d) paused %s | with the away count moving %s" % [Homeward.planets().size(), st(refresh), st(moving)])
	# 5. Stress: SphereWork.estimate on a synthetic late-game fleet (10 hubs, 331 robots, long runs).
	var hubs: Array = []
	for h: int in 10:
		var bots: Array = []
		for i: int in 33:
			bots.append({"type": "scoopie" if i % 4 != 3 else "haulbug", "tier": 3, "hub": h, "role": "clean" if i % 4 != 3 else "haul"})
		var runs: Array = []
		for i: int in 600:
			runs.append(i)
			runs.append(float(i) * 30.0)
		hubs.append({"cell": h, "robots": bots, "land_units": 200000.0, "water_units": 0.0, "dirty": 600, "dirty_units": 18000.0, "steps": [], "runs": runs})
	var est: Array = []
	for r: int in reps:
		var t := Time.get_ticks_usec()
		SphereWork.estimate(hubs, 3600.0, 0.5)
		est.append(Time.get_ticks_usec() - t)
	_say("SphereWork.estimate synthetic 10 hubs x 33 robots, 600 runs each: %s" % st(est))
	if arg("o209-trip", "") != "":
		await _trip(int(arg("o209-trip", "1")), reps)
	var out := arg("o209-out", "")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(lines) + "\n")
	_say("DONE")
	get_tree().quit(0)


## [O209] A real round trip (CradleMode.switch_world out to world `k` and back home), then the
## first map open after the landing: how many other worlds' saves it reads again. Repeated `reps`
## times. Before each trip the cache is warm (a map open on the home world).
func _trip(k: int, reps: int) -> void:
	var home: int = CradleMode.current_index()
	var dest: int = Homeward.world_of(k)
	var times: Array = []
	var reread: Array = []
	for r: int in reps:
		var sc := get_tree().current_scene
		var m0 := SystemMap.shared(sc)
		m0.open_map()
		await _frames(3)
		m0.close_map()
		await _frames(3)
		var held: Dictionary = ((RemoteProgress as Script).get("_snaps") as Dictionary).duplicate()
		for leg: int in [dest, home]:
			var old_id := get_tree().current_scene.get_instance_id()
			if not CradleMode.switch_world(leg, get_tree()):
				_say("switch_world(%d) refused" % leg)
				return
			var q := 0
			while q < 120:
				await get_tree().process_frame
				var c := get_tree().current_scene
				if c == null or c.get_instance_id() == old_id or Loader.active or BuildBudget.current != null:
					q = 0
				else:
					q += 1
		for wr: Dictionary in RemoteProgress.visited_worlds():
			wr["away_s"] = maxf(float(wr.get("away_s", 0.0)), 3600.0)
		var m1 := SystemMap.shared(get_tree().current_scene)
		await _frames(2)
		var t := Time.get_ticks_usec()
		m1.open_map()
		times.append(Time.get_ticks_usec() - t)
		var now: Dictionary = (RemoteProgress as Script).get("_snaps")
		var n := 0
		for key: Variant in now:
			if not held.has(key) or not is_same((now[key] as Dictionary)["snap"], (held[key] as Dictionary)["snap"]):
				n += 1
		reread.append(n)
		await _frames(3)
		m1.close_map()
		await _frames(3)
	_say("round trip home -> world %d -> home, first map open after landing: %s | saves read again per open %s" % [dest, st(times), str(reread)])

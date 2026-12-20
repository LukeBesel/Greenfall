extends Node
## O057 probe driver, added to the tree after the game boots (see probe.gd).

var _route: Array[int] = []
var _leg := 0
var _phase := "boot"
var _t := 0.0
var _planet := -2
var _cells_n := 60
var _frames_n := 300
var _seed := 57
var _rng := RandomNumberGenerator.new()
var _listener_us: Dictionary = {}  # "signal|listener" -> Array of ms
var _last_us := 0
var _dt_ms := 0.0
var _restore: Array = []  # [signal, wrapper, callable, flags]
var _changed := 0
var _hexes := 0
var _meter := false
var _only := ""
const Meter := preload("res://tools/opus/o057/scan_meter.gd")


func _ready() -> void:
	get_tree().process_frame.connect(_on_frame)
	process_priority = -1000
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o057-route="):
			var r := a.trim_prefix("--o057-route=")
			if r == "auto":
				_route.append(-1)
			else:
				for s: String in r.split(","):
					_route.append(int(s))
		elif a.begins_with("--o057-cells="):
			_cells_n = int(a.trim_prefix("--o057-cells="))
		elif a.begins_with("--o057-frames="):
			_frames_n = int(a.trim_prefix("--o057-frames="))
		elif a.begins_with("--o057-only="):
			_only = a.trim_prefix("--o057-only=")
		elif a == "--o057-meter":
			_meter = true
		elif a.begins_with("--o057-seed="):
			_seed = int(a.trim_prefix("--o057-seed="))
	print("[o057] probe: route %s, %d cells, %d frames, seed %d, %s" % [str(_route), _cells_n, _frames_n, _seed, OS.get_processor_name()])


func _world() -> Node:
	var s := get_tree().current_scene
	if s == null:
		return null
	var os_ := OrbitSites.of(s)
	return s if os_ != null and os_.sm != null and s.get("patch") != null else null


func _process(delta: float) -> void:
	_t += delta
	var w := _world()
	match _phase:
		"boot", "landing":
			if w != null and not bool(w.get("launching")) and not OrbitSites.of(w).hop.flying and not bool(get_tree().root.get_node("SaveManager").call("in_flight")):
				if _t > 3.0 and Homeward.current_planet() != _planet:
					_planet = Homeward.current_planet()
					_t = 0.0
					_phase = "settle"
			if _t > 900.0:
				print("[o057] FAIL timed out waiting for a world (%s)" % _phase)
				get_tree().quit(1)
		"settle":
			if _t > 15.0:
				if _route.is_empty() or _route[0] < 0:
					_route.clear()
					for k: int in 5:
						if k != _planet:
							_route.append(k)
					print("[o057] auto route from %s: %s" % [Homeward.planet_name(_planet), str(_route)])
				_phase = "measure"
				_measure(w)


func _next(w: Node) -> void:
	if _leg >= _route.size():
		print("[o057] DONE")
		get_tree().quit(0)
		return
	var to := _route[_leg]
	_leg += 1
	var why := SystemMap.launch_blocker(w, to)
	if why != "":
		print("[o057] FAIL %s -> %s blocked: %s" % [Homeward.planet_name(_planet), Homeward.planet_name(to), why])
		get_tree().quit(1)
		return
	HomewardDirector.launch_planet(w, to)
	_phase = "landing"
	_t = 0.0


static func _stats(a: PackedFloat64Array) -> String:
	if a.is_empty():
		return "n=0"
	var s := Array(a)
	s.sort()
	var tot := 0.0
	for v: float in s:
		tot += v
	var q := func(p: float) -> float: return float(s[clampi(int(ceil(p * s.size())) - 1, 0, s.size() - 1)])
	return "n=%d med=%.3f p90=%.3f p99=%.3f max=%.3f mean=%.3f" % [s.size(), q.call(0.5), q.call(0.9), q.call(0.99), float(s[-1]), tot / s.size()]


func _wait(frames: int) -> void:
	for i: int in frames:
		await get_tree().process_frame


## Wall time of the last whole frame (process_frame to process_frame). Performance's TIME_PROCESS
## only refreshes about once a second, so it cannot see one frame.
func _frame_ms() -> float:
	return _dt_ms


func _on_frame() -> void:
	var now := Time.get_ticks_usec()
	if _last_us > 0:
		_dt_ms = (now - _last_us) / 1000.0
	_last_us = now


func _measure(w: Node) -> void:
	var so: Node = w.get("orbit")
	var crews: OrbitCrews = so.get("crews")
	var crew: SphereCrew = crews.crew
	var globe: OrbitPlanet = so.get("globe")
	var cells: SphereCells = globe.cells
	var sm: SiteManager = OrbitSites.of(w).sm
	var pid := str(Homeward.planet_def(_planet)["id"])
	if _only != "" and pid != _only:
		print("[o057] %s skipped (--o057-only=%s)" % [pid, _only])
		_next(w)
		return
	_rng.seed = hash("%d|%s" % [_seed, pid])
	var on_change := func(_c: int) -> void: _changed += 1
	cells.cell_changed.connect(on_change)
	print("[o057] %s: %d cells, %d region cells, %d sites (%d built), %d robots, %d visited other worlds" % [
		pid, cells.n, sm._region_of.size(), sm.sites.size(), Array(sm.built).count(1), crew.robots().size(), RemoteProgress.visited_worlds().size()])

	# 1. Active frame cost, crews working, Lumi standing.
	var fr := PackedFloat64Array()
	_changed = 0
	for i: int in _frames_n:
		await get_tree().process_frame
		fr.append(_frame_ms())
	print("[o057] %s active frame ms (wall, frame to frame): %s; cell_changed during window %d" % [pid, _stats(fr), _changed])

	# 2. Primitive costs: the scans a single cell change invalidates.
	var p_counts := PackedFloat64Array()
	var p_cached := PackedFloat64Array()
	var p_frac := PackedFloat64Array()
	var p_reg := PackedFloat64Array()
	var p_vis := PackedFloat64Array()
	for i: int in 20:
		var t0 := Time.get_ticks_usec()
		sm.planet_counts()
		p_counts.append((Time.get_ticks_usec() - t0) / 1000.0)
		t0 = Time.get_ticks_usec()
		sm.live_counts()
		p_cached.append((Time.get_ticks_usec() - t0) / 1000.0)
		t0 = Time.get_ticks_usec()
		cells.clean_fraction()
		p_frac.append((Time.get_ticks_usec() - t0) / 1000.0)
		t0 = Time.get_ticks_usec()
		for s: int in sm.sites.size():
			sm.region_counts(s)
		p_reg.append((Time.get_ticks_usec() - t0) / 1000.0)
		t0 = Time.get_ticks_usec()
		RemoteProgress.visited_worlds()
		p_vis.append((Time.get_ticks_usec() - t0) / 1000.0)
		await get_tree().process_frame
	var wc: Vector2i = cells.world_counts
	print("[o057] %s haze share: clean_fraction %.5f vs world_counts %d/%d = %.5f (diff %.3f points)" % [
		pid, cells.clean_fraction(), wc.x, wc.y, float(wc.x) / maxf(1.0, wc.y), 100.0 * (cells.clean_fraction() - float(wc.x) / maxf(1.0, wc.y))])
	print("[o057] %s scan ms: planet_counts %s | live_counts(cached) %s | clean_fraction %s | region_counts(all %d sites) %s" % [
		pid, _stats(p_counts), _stats(p_cached), _stats(p_frac), sm.sites.size(), _stats(p_reg)])

	# 3. Parked worlds: the per-second count and the per-view estimate.
	var gain_forced := PackedFloat64Array()
	var gain_cached := PackedFloat64Array()
	var add := PackedFloat64Array()
	for i: int in 10:
		var t0 := Time.get_ticks_usec()
		for ow: Dictionary in RemoteProgress.visited_worlds():
			RemoteProgress.add_away(ow.duplicate(), 1.0)  # a copy: the probe never moves the real count
		add.append((Time.get_ticks_usec() - t0) / 1000.0)
		RemoteProgress._gains.clear()
		t0 = Time.get_ticks_usec()
		for ow: Dictionary in RemoteProgress.visited_worlds():
			RemoteProgress.estimate_gain(ow)
		gain_forced.append((Time.get_ticks_usec() - t0) / 1000.0)
		t0 = Time.get_ticks_usec()
		for ow: Dictionary in RemoteProgress.visited_worlds():
			RemoteProgress.estimate_gain(ow)
		gain_cached.append((Time.get_ticks_usec() - t0) / 1000.0)
		await get_tree().process_frame
	var aw: Array[String] = []
	for ow: Dictionary in RemoteProgress.visited_worlds():
		aw.append("%s away %.0f s" % [str(ow.get("planet_id", ow.get("name", "?"))), RemoteProgress.away_s(ow)])
	print("[o057] %s parked ms per second-tick (visited_worlds + add_away, all others): %s | estimate_gain all others forced %s cached %s | parked: %s | visited_worlds alone %s" % [
		pid, _stats(add), _stats(gain_forced), _stats(gain_cached), ", ".join(aw), _stats(p_vis)])

	# 4. One cell cleaned through the production path, with every listener timed.
	var lumi: Node3D = w.get("patch")
	var near: Array[int] = []
	var far: Array[int] = []
	var keys: Array = sm._region_of.keys()
	var tries := 0
	while (near.size() < _cells_n / 3 or far.size() < _cells_n - _cells_n / 3) and tries < 400000:
		tries += 1
		var c: int = int(keys[_rng.randi_range(0, keys.size() - 1)])
		if not cells.is_dirty(c) or crew._claimed.has(c) or c in near or c in far:
			continue
		var m: float = lumi.global_position.distance_to(globe.surface.ground(globe.grid.centers[c]))
		if m < 60.0 and near.size() < _cells_n / 3:
			near.append(c)
		elif m >= 200.0 and far.size() < _cells_n - _cells_n / 3:
			far.append(c)
	_wrap_all(cells, crew, crews)
	var res := {}
	for group: String in ["near", "far"]:
		var list: Array[int] = near if group == "near" else far
		var sync := PackedFloat64Array()
		var after := PackedFloat64Array()
		var control := PackedFloat64Array()
		var sync_recount := 0
		for c: int in list:
			await _wait(3)
			control.append(_frame_ms())  # a quiet frame just before
			var rev0: int = cells.survey_revision
			var before_l := {}
			for k: String in _listener_us:
				before_l[k] = (_listener_us[k] as Array).size()
			var t0 := Time.get_ticks_usec()
			crew.work_cell(c, 0.0)
			var one := (Time.get_ticks_usec() - t0) / 1000.0
			sync.append(one)
			if one > 20.0 and group == "far":
				var slow: Array[String] = []
				for k: String in _listener_us:
					var a: Array = _listener_us[k]
					for j: int in range(int(before_l.get(k, 0)), a.size()):
						if float(a[j]) > 2.0:
							slow.append("%s %.1f" % [k, float(a[j])])
				print("[o057] %s slow far cell %d (%.0f m from Lumi, site region %s): %.1f ms; listeners over 2 ms: %s" % [
					pid, c, lumi.global_position.distance_to(globe.surface.ground(globe.grid.centers[c])), str(sm._region_of.get(c, -1)), one, ", ".join(slow)])
			if sm._survey_revision == cells.survey_revision and rev0 != cells.survey_revision:
				sync_recount += 1
			await get_tree().process_frame
			await get_tree().process_frame
			after.append(_frame_ms())
		res[group] = [sync, after, control, sync_recount]
		print("[o057] %s one cell %s (%d): work_cell sync ms %s | next frame ms %s | control frame ms %s | live_counts recomputed inside the call %d/%d" % [
			pid, group, list.size(), _stats(sync), _stats(after), _stats(control), sync_recount, list.size()])
	_unwrap_all()
	var rows: Array = []
	for k: String in _listener_us:
		var a := PackedFloat64Array(_listener_us[k])
		var tot := 0.0
		for v: float in a:
			tot += v
		rows.append([tot / maxf(1, a.size()), k, a])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	for r: Array in rows.slice(0, 14):
		print("[o057] %s listener %s ms: %s" % [pid, str(r[1]), _stats(r[2])])
	_listener_us.clear()

	# 5. Arrival catch-up (what a parked world's away time costs when Lumi lands): 15 min of play.
	_changed = 0
	_wrap_all(cells, crew, crews)
	var t1 := Time.get_ticks_usec()
	var cu: Dictionary = crews.catch_up(900.0, RemoteProgress.factor())
	var cu_ms := (Time.get_ticks_usec() - t1) / 1000.0
	_unwrap_all()
	var lsum := 0.0
	var top: Array[String] = []
	var lrows: Array = []
	for k: String in _listener_us:
		var tot := 0.0
		for v: float in _listener_us[k]:
			tot += v
		lsum += tot
		lrows.append([tot, k, (_listener_us[k] as Array).size()])
	lrows.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	for r: Array in lrows.slice(0, 4):
		top.append("%s %.1f ms/%d calls" % [r[1], r[0], r[2]])
	print("[o057] %s catch_up(900 s): %.1f ms, %d cells cleaned, %d cell_changed, listeners %.1f ms: %s" % [
		pid, cu_ms, int(cu.get("cells", 0)), _changed, lsum, "; ".join(top)])
	_listener_us.clear()

	if _meter:
		await _meter_phase(pid, crew, cells, sm, lumi)
	cells.cell_changed.disconnect(on_change)
	_next(w)


func _meter_phase(pid: String, crew: SphereCrew, cells: SphereCells, sm: SiteManager, lumi: Node3D) -> void:
	var on_hex := func(_h: int, _p: Vector3, _b: BigNum) -> void: _hexes += 1
	EventBus.hex_cleaned.connect(on_hex)
	# Natural play: crews working, Lumi standing.
	Meter.reset()
	_changed = 0
	_hexes = 0
	var t0 := Time.get_ticks_usec()
	await _wait(_frames_n * 2)
	var secs := (Time.get_ticks_usec() - t0) / 1e6
	_meter_print(pid, "natural %d frames %.1f s, cell_changed %d, hex_cleaned %d" % [_frames_n * 2, secs, _changed, _hexes], secs)
	# Forced: one far counted cell cleaned every 10 frames.
	var keys: Array = sm._region_of.keys()
	var list: Array[int] = []
	var tries := 0
	while list.size() < 30 and tries < 200000:
		tries += 1
		var c: int = int(keys[_rng.randi_range(0, keys.size() - 1)])
		if cells.is_dirty(c) and not crew._claimed.has(c) and not c in list \
				and lumi.global_position.distance_to(crew.surface.ground(crew.grid.centers[c])) > 200.0:
			list.append(c)
	Meter.reset()
	_changed = 0
	_hexes = 0
	t0 = Time.get_ticks_usec()
	for c: int in list:
		crew.work_cell(c, 0.0)
		await _wait(10)
	secs = (Time.get_ticks_usec() - t0) / 1e6
	_meter_print(pid, "forced %d far cells over %d frames %.1f s, cell_changed %d, hex_cleaned %d" % [list.size(), list.size() * 10, secs, _changed, _hexes], secs)
	EventBus.hex_cleaned.disconnect(on_hex)


func _meter_print(pid: String, what: String, secs: float) -> void:
	var names: Array = Meter.calls.keys()
	names.sort()
	var parts: Array[String] = []
	for n: String in names:
		parts.append("%s %d (%.1f/s)" % [n, int(Meter.calls[n]), int(Meter.calls[n]) / maxf(secs, 0.001)])
	print("[o057] %s meter %s: %s" % [pid, what, ", ".join(parts) if not parts.is_empty() else "no metered calls (not an instrumented copy?)"])
	var rows: Array = []
	for k: String in Meter.callers:
		rows.append([int(Meter.callers[k]), k])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return int(x[0]) > int(y[0]))
	for r: Array in rows.slice(0, 16):
		print("[o057] %s   caller x%d %s" % [pid, int(r[0]), str(r[1])])


func _label(cb: Callable) -> String:
	var o: Object = cb.get_object()
	var who := "?"
	if o != null:
		var sc: Variant = o.get_script()
		who = (sc as Script).resource_path.get_file() if sc is Script and (sc as Script).resource_path != "" else o.get_class()
	return "%s.%s" % [who, cb.get_method()]


func _wrap(sig: Signal, name: String) -> void:
	var nargs := 0
	for d: Dictionary in sig.get_object().get_signal_list():
		if d.name == sig.get_name():
			nargs = (d.args as Array).size()
	for con: Dictionary in sig.get_connections():
		var cb: Callable = con["callable"]
		var flags: int = int(con["flags"])
		if flags & CONNECT_DEFERRED:
			continue  # deferred work lands in the next frame's number
		var key := "%s|%s" % [name, _label(cb)]
		var wrapper := func(a0: Variant = null, a1: Variant = null, a2: Variant = null) -> void:
			var args: Array = [a0, a1, a2].slice(0, nargs)
			var t0 := Time.get_ticks_usec()
			cb.callv(args)
			if not _listener_us.has(key):
				_listener_us[key] = []
			(_listener_us[key] as Array).append((Time.get_ticks_usec() - t0) / 1000.0)
		sig.disconnect(cb)
		sig.connect(wrapper, flags)
		_restore.append([sig, wrapper, cb, flags])


func _wrap_all(cells: SphereCells, crew: SphereCrew, _crews: OrbitCrews) -> void:
	_wrap(cells.cell_changed, "cells.cell_changed")
	_wrap(cells.green_changed, "cells.green_changed")
	_wrap(crew.cell_worked, "crew.cell_worked")
	_wrap(crew.cell_cleaned, "crew.cell_cleaned")
	_wrap(EventBus.hex_cleaned, "hex_cleaned")
	_wrap(EventBus.field_progress_changed, "field_progress_changed")
	_wrap(EventBus.currency_changed, "currency_changed")
	_wrap(EventBus.hex_level_changed, "hex_level_changed")


func _unwrap_all() -> void:
	for r: Array in _restore:
		var sig: Signal = r[0]
		if sig.is_connected(r[1]):
			sig.disconnect(r[1])
		if not sig.is_connected(r[2]):
			sig.connect(r[2], int(r[3]))
	_restore.clear()

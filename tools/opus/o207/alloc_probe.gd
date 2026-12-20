extends Node
## [O207] Peak transient allocations during an autosave, a hub town's build in play, and both at
## once, on the real loaded game (production calls only: SaveManager.save_game, SiteManager's own
## distance streaming, which builds the town under a play BuildBudget).
## A sampler thread reads OS.get_static_memory_usage() every ~100 us; "peak" = highest reading
## minus the reading when the window opened. Also: the stages of one save done one by one on the
## main thread (gather, to_dict, JSON, UTF-8, compressed write, read-back) with their sizes.
## Counts (bytes, objects, frames) are the result; wall times are noisy (shared 4-core box).

var lines: PackedStringArray = []
var _th: Thread
var _stop: bool = false
var sites: OrbitSites
var sm: SiteManager
var focus: Node3D
var _frame_us: Array[int] = []
var _last_us: int = 0
var _rec: bool = false
var _wt0: int = 0
var _wdone: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	if _rec and _last_us > 0:
		_frame_us.append(now - _last_us)
	_last_us = now
	if _wt0 > 0 and _wdone == 0:
		var task := int(SaveManager.get("_write_task"))
		if task < 0 or WorkerThreadPool.is_task_completed(task):
			_wdone = now - _wt0


func _say(t: String) -> void:
	print("[o207] " + t)
	lines.append(t)


static func arg(key: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.split("=", true, 1)[1]
	return fallback


static func mb(b: int) -> String:
	return "%.2f MB" % (float(b) / 1048576.0)


static func stat(v: Array) -> Dictionary:
	if v.is_empty():
		return {"n": 0, "median": 0, "max": 0, "min": 0}
	var s := v.duplicate()
	s.sort()
	return {"n": s.size(), "median": s[s.size() / 2], "max": s[-1], "min": s[0]}


# --- Peak sampler -------------------------------------------------------------------------------

func _loop() -> int:
	var m := 0
	while not _stop:
		var v := OS.get_static_memory_usage()
		if v > m:
			m = v
		OS.delay_usec(100)
	return m


func peak_begin() -> int:
	_stop = false
	var base := OS.get_static_memory_usage()
	_th = Thread.new()
	_th.start(_loop)
	return base


func peak_end() -> int:
	_stop = true
	var m: int = _th.wait_to_finish()
	return maxi(m, OS.get_static_memory_usage())


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _save_idle() -> bool:
	return int(SaveManager.get("_write_task")) < 0


# --- Setup --------------------------------------------------------------------------------------

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	while true:
		var sc := get_tree().current_scene
		sites = OrbitSites.of(sc) if sc else null
		if sites and sites.sm and not Loader.active and BuildBudget.current == null:
			break
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 300000:
			_say("FAIL no loaded globe")
			get_tree().quit(2)
			return
	sm = sites.sm
	await _frames(240)
	focus = Node3D.new()
	focus.name = "O207Focus"
	get_tree().current_scene.add_child(focus)
	focus.global_position = sm.pad_xf(0).origin
	sm.focus_node = focus
	await _frames(60)
	var town := _pick_town()
	_say("boot %.1f s planet=%s town hub=%d (%.0f m from home) static=%s objects=%d" % [(Time.get_ticks_msec() - t0) / 1000.0, sm.planet_id, town,
		sm.pad_xf(0).origin.distance_to(sm.pad_xf(town).origin), mb(OS.get_static_memory_usage()), int(Performance.get_monitor(Performance.OBJECT_COUNT))])
	await _stages()
	var reps := int(arg("o207-reps", "5"))
	var res: Dictionary = {}
	for r: int in reps:
		for mode: String in ["save", "town", "both", "both_mid", "both_end", "sync_save", "town_sync_save"]:
			var row: Dictionary = await _case(mode, town)
			if not res.has(mode):
				res[mode] = []
			(res[mode] as Array).append(row)
			_say("rep %d %-15s peak +%s (retained +%s) objs %+d frames %d max frame %d us, save main %d us, worker %d us" % [r, mode, mb(row.peak), mb(row.retained), row.objs, row.frames, row.max_frame, row.save_main_us, row.worker_us])
	_say("summary (n=%d per mode; peak above the window's start, bytes; median / min / max)" % reps)
	for mode: String in res:
		var pk := stat((res[mode] as Array).map(func(x: Dictionary) -> int: return x.peak))
		var mf := stat((res[mode] as Array).map(func(x: Dictionary) -> int: return x.max_frame))
		var sv := stat((res[mode] as Array).map(func(x: Dictionary) -> int: return x.save_main_us))
		_say("  %-15s peak %s / %s / %s | max frame us %d / %d / %d | save main us %d / %d" % [mode, mb(pk.median), mb(pk.min), mb(pk.max), mf.median, mf.min, mf.max, sv.median, sv.max])
	var out := arg("o207-out", "")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(lines) + "\n")
	_say("DONE")
	get_tree().quit(0)


## The nearest other base (the one a short hop or a walk reaches first).
func _pick_town() -> int:
	var best := -1
	var bd := INF
	var home: Vector3 = sm.pad_xf(0).origin
	for i: int in range(1, sm.sites.size()):
		var d := home.distance_to(sm.pad_xf(i).origin)
		if d < bd:
			bd = d
			best = i
	return best


# --- One case -----------------------------------------------------------------------------------

## mode: save (autosave alone), town (the town builds alone), both (autosave in the frame the
## build starts), both_mid (autosave half way through the build), sync_save (a synchronous save,
## the travel / quit / focus-loss path), town_sync_save (that save half way through a build).
func _case(mode: String, town: int) -> Dictionary:
	# Start from home with the town freed.
	focus.global_position = sm.pad_xf(0).origin
	var guard := 0
	while sm.prefab(town) != null and guard < 2000:
		await get_tree().process_frame
		guard += 1
	await _frames(30)
	var objs0 := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var base := peak_begin()
	var row := {"save_main_us": 0, "worker_us": 0}
	_frame_us.clear()
	_last_us = 0
	_rec = true
	var builds := mode in ["town", "both", "both_mid", "both_end", "town_sync_save"]
	_wt0 = 0
	_wdone = 0
	if builds:
		focus.global_position = sm.pad_xf(town).origin  # Lumi is now by the town: the next stream poll builds it
		var g2 := 0
		while sm.prefab(town) == null and g2 < 600:
			await get_tree().process_frame
			g2 += 1
	if mode == "both" or mode == "save":
		row = _save(true)
	if builds:
		var nf := 0
		var mid_done := false
		while (sm.prefab(town) == null or not sm.prefab(town).is_built or BuildBudget.current != null) and nf < 5000:
			await get_tree().process_frame
			nf += 1
			if not mid_done and nf == 20 and mode in ["both_mid", "town_sync_save"]:
				mid_done = true
				row = _save(mode == "both_mid")
		row["build_frames"] = nf
		if mode == "both_end":
			row = _save(true)  # the frame the town's budget closed: the whole town is in memory
	if mode == "sync_save":
		row = _save(false)
	while not _save_idle():
		await get_tree().process_frame
	row["worker_us"] = _wdone
	await _frames(10)
	_rec = false
	var peak := peak_end()
	row["peak"] = peak - base
	row["retained"] = OS.get_static_memory_usage() - base
	row["objs"] = int(Performance.get_monitor(Performance.OBJECT_COUNT)) - objs0
	row["frames"] = _frame_us.size()
	row["max_frame"] = stat(_frame_us)["max"]
	return row


func _save(background: bool) -> Dictionary:
	var t := Time.get_ticks_usec()
	var ok: bool = SaveManager.save_game(true, background)
	var main_us := Time.get_ticks_usec() - t
	if background:
		_wt0 = Time.get_ticks_usec()
		_wdone = 0
	return {"save_main_us": main_us, "worker_us": 0, "ok": ok}


# --- Stages of one save -------------------------------------------------------------------------

func _stages() -> void:
	while not _save_idle():
		await get_tree().process_frame
	await _frames(10)
	var m0 := OS.get_static_memory_usage()
	var base := peak_begin()
	var t := Time.get_ticks_usec()
	get_tree().call_group("persist", "persist_save")
	var t_gather := Time.get_ticks_usec() - t
	var m1 := OS.get_static_memory_usage()
	t = Time.get_ticks_usec()
	var d: Dictionary = GameState.to_dict()
	var t_dict := Time.get_ticks_usec() - t
	var m2 := OS.get_static_memory_usage()
	t = Time.get_ticks_usec()
	var s: String = JSON.stringify(d)
	var t_json := Time.get_ticks_usec() - t
	var m3 := OS.get_static_memory_usage()
	t = Time.get_ticks_usec()
	var b: PackedByteArray = s.to_utf8_buffer()
	var t_utf := Time.get_ticks_usec() - t
	var m4 := OS.get_static_memory_usage()
	var path := "user://o207_stage.tmp"
	t = Time.get_ticks_usec()
	var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_buffer(b)
	f.close()
	var t_write := Time.get_ticks_usec() - t
	var m5 := OS.get_static_memory_usage()
	t = Time.get_ticks_usec()
	var back := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	var rb: PackedByteArray = back.get_buffer(b.size())
	var same := rb == b
	back = null
	var t_read := Time.get_ticks_usec() - t
	var m6 := OS.get_static_memory_usage()
	var peak := peak_end() - base
	var file_b := FileAccess.get_file_as_bytes(path).size()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_say("stages (one save, main thread, held until the end): gather %d us +%s | to_dict %d us +%s | JSON %d us +%s (%d chars) | utf8 %d us +%s (%d bytes) | zstd write %d us +%s (file %d bytes) | read-back %d us +%s (same %s) | peak +%s" % [
		t_gather, mb(m1 - m0), t_dict, mb(m2 - m1), t_json, mb(m3 - m2), s.length(), t_utf, mb(m4 - m3), b.size(), t_write, mb(m5 - m4), file_b, t_read, mb(m6 - m5), str(same), mb(peak)])
	var sizes: Array = []
	for k: String in d:
		sizes.append([JSON.stringify(d[k]).length(), k])
	sizes.sort()
	sizes.reverse()
	_say("save keys by JSON chars: %s" % str(sizes.slice(0, 8)))
	if d.get("orbit") is Dictionary:
		var os_: Array = []
		for k: String in d["orbit"]:
			os_.append([JSON.stringify(d["orbit"][k]).length(), k])
		os_.sort()
		os_.reverse()
		_say("orbit keys by JSON chars: %s" % str(os_.slice(0, 10)))
	s = ""
	b = PackedByteArray()
	rb = PackedByteArray()
	d = {}

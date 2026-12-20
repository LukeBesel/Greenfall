extends Node
## [X005] Copy of tools/opus/o251/stress_probe.gd (branch opus/O251-6762a034) with: far-step frames
## found by the crew's own far clock resetting (works with and without far turns), the far-turn
## knobs (--x005-far-turns=K, --x005-far-per-turn=P; ignored on base), and phase "equiv": every
## robot far (focus off), the crew ticked at a fixed 1/60 s for --o251-game-s game seconds, then
## cleaned cells, bales, haul, junk and cubes cashed.
## O251-O255 headless worker stress. SYNTHETIC FLEET INJECTION: workers are added with the
## production SphereCrew.spawn (as systems/perf_bench.gd does), spread over every hub, 3 Scoopies to
## 1 Haul Bug, names "O251-####". Nothing is bought; the Fabricator and Bay caps are bypassed on
## purpose. One process per size, same seed, fresh world.
##
## Phase "run" (with --fresh --save-dir=o251_N):
##   inject N, warm 240 frames, then 600 frames with the crew ticked by the probe:
##   frame wall time, crew tick split into near-only frames and far-step frames, memory, objects;
##   then an in-process round trip (to_dict -> from_dict) and the real SaveManager.save_game():
##   save time, file size, crew JSON size; roster digest written to user://o251_roster.json.
## Phase "reload" (same --save-dir, no --fresh): Continue loads the save; compares the loaded
##   roster with the digest (count, duplicate names/slots, per hub+type, lost/added names).
## Guards: aborts (exit 3) when RSS passes --o251-rss-mb (default 6000) or a frame passes 20 s.
##
##   godot --headless --path . res://tools/opus/x030/stress.tscn -- --fresh --orbit --no-intro \
##       --no-steam --save-dir=o251_98 --o251-n=98 [--o251-phase=run|reload]

const MIX: Array = ["scoopie", "scoopie", "scoopie", "haulbug"]

var live: SphereCrew
var _frame_us: Array[int] = []
var _near_us: Array[int] = []
var _far_us: Array[int] = []
## [X005] Main-thread CPU time of each crew tick (ns, /proc/thread-self/schedstat): unlike wall time,
## not inflated while the shared box makes the thread wait for a core.
var _near_cpu: Array[int] = []
var _far_cpu: Array[int] = []
var _frame_cpu: Array[int] = []
var _last_cpu := 0
## Ticks with a major page fault on this thread (the shared box evicts file pages): kept apart,
## the cpu figures below are over fault-free ticks only.
var _faulted := {"near": 0, "far": 0}
var _last_us := 0
var _recording := false
var _drive := false
var _rss_cap_mb := 6000


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rss_cap_mb = int(arg("o251-rss-mb", "6000"))
	_run.call_deferred()


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _recording and _last_us > 0:
		_frame_us.append(now - _last_us)
		if now - _last_us > 20000000:
			_say("ABORT frame over 20 s")
			get_tree().quit(3)
	_last_us = now
	if _drive and live != null:
		var acc0: float = live._far_acc
		var m0 := majflt()
		var c0 := cpu_ns()
		var t0 := Time.get_ticks_usec()
		live.tick(delta)
		var t1 := Time.get_ticks_usec()
		var c1 := cpu_ns()
		var far: bool = live._far_acc < acc0 + delta * 0.5
		if _recording:
			(_far_us if far else _near_us).append(t1 - t0)
			if majflt() == m0:
				(_far_cpu if far else _near_cpu).append((c1 - c0) / 1000)
			else:
				_faulted["far" if far else "near"] += 1
			if _last_cpu > 0:
				_frame_cpu.append((c1 - _last_cpu) / 1000)
		_last_cpu = c1


static func majflt() -> int:
	var f := FileAccess.open("/proc/thread-self/stat", FileAccess.READ)
	if f == null:
		return 0
	var line := f.get_line()
	return int(line.substr(line.rfind(")") + 2).split(" ")[9])


static func cpu_ns() -> int:
	var f := FileAccess.open("/proc/thread-self/schedstat", FileAccess.READ)
	if f == null:
		return 0
	return int(f.get_line().get_slice(" ", 0))


func _say(text: String) -> void:
	print("[o251] " + text)


static func arg(key: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.split("=", true, 1)[1]
	return fallback


static func stat(v: Array) -> Dictionary:
	if v.is_empty():
		return {"n": 0, "median": 0, "p99": 0, "max": 0}
	var s := v.duplicate()
	s.sort()
	return {"n": s.size(), "median": s[s.size() / 2], "p99": s[mini(s.size() - 1, int(ceil(s.size() * 0.99)) - 1)], "max": s[-1]}


static func rss_mb() -> int:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null:
		return -1
	while not f.eof_reached():
		var l: String = f.get_line()
		if l.begins_with("VmRSS:"):
			return int(l.get_slice(":", 1).strip_edges().get_slice(" ", 0)) / 1024
	return -1


func _mem(tag: String) -> void:
	var rss := rss_mb()
	_say("mem %s rss_mb=%d static_mb=%.1f objects=%d nodes=%d resources=%d orphans=%d" % [tag, rss,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)])
	if rss > _rss_cap_mb:
		_say("ABORT resource pressure: rss %d MB over cap %d MB at %s" % [rss, _rss_cap_mb, tag])
		get_tree().quit(3)


func _find_crew() -> bool:
	for n: Node in get_tree().root.find_children("*", "SphereCrew", true, false):
		live = n as SphereCrew
		return live.cells != null and live.grid != null and live.hub_cell >= 0
	return false


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	while not _find_crew() or Loader.active:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 300000:
			_say("FAIL no crew after 300 s")
			get_tree().quit(2)
			return
	for i: int in 120:
		await get_tree().process_frame
	_say("boot %.1f s phase=%s units=%d hubs=%d cells=%d max_near=%d" % [(Time.get_ticks_msec() - t0) / 1000.0,
		arg("o251-phase", "run"), live.units.size(), live.hubs.size(), live.grid.cell_count(), live.max_near])
	_mem("boot")
	if arg("o251-phase", "run") == "reload":
		_reload_check()
	elif arg("o251-phase", "run") == "equiv":
		await _equiv(int(arg("o251-n", "98")))
	else:
		await _stress(int(arg("o251-n", "98")))
	_say("DONE")
	get_tree().quit(0)


static func roster(crew: SphereCrew) -> Dictionary:
	var names: Dictionary = {}
	var slots: Dictionary = {}
	var dup_names: Array = []
	var dup_slots: Array = []
	var by_hub_type: Dictionary = {}
	for u: Dictionary in crew.units:
		var nm: String = str(u["name"])
		if names.has(nm):
			dup_names.append(nm)
		names[nm] = "%s|%d|%d" % [u["type"], int(u["tier"]), int(u["hub"])]
		var sl: int = int(u.get("slot", -1))
		if slots.has(sl):
			dup_slots.append(sl)
		slots[sl] = true
		var k: String = "%d:%s" % [int(u["hub"]), u["type"]]
		by_hub_type[k] = int(by_hub_type.get(k, 0)) + 1
	var claims: Dictionary = {}
	var dup_claims: int = 0
	for u: Dictionary in crew.units:
		var j: int = int(u.get("job", -1))
		if j >= 0 and str(u.get("mode", "")) in ["work", "go"]:
			if claims.has(j):
				dup_claims += 1
			claims[j] = true
	return {"count": crew.units.size(), "names": names, "dup_names": dup_names, "dup_slots": dup_slots, "by_hub_type": by_hub_type, "dup_claims": dup_claims}


static func compare(a: Dictionary, b: Dictionary) -> Dictionary:
	var lost: Array = []
	var added: Array = []
	var changed: Array = []
	for nm: String in a["names"]:
		if not (b["names"] as Dictionary).has(nm):
			lost.append(nm)
		elif a["names"][nm] != b["names"][nm]:
			changed.append(nm)
	for nm: String in b["names"]:
		if not (a["names"] as Dictionary).has(nm):
			added.append(nm)
	return {"before": a["count"], "after": b["count"], "lost": lost.size(), "added": added.size(), "changed": changed.size(),
		"dup_names_after": (b["dup_names"] as Array).size(), "dup_slots_after": (b["dup_slots"] as Array).size(),
		"hub_type_equal": _norm(a["by_hub_type"]) == _norm(b["by_hub_type"]), "sample_lost": lost.slice(0, 3), "sample_added": added.slice(0, 3)}


static func _norm(d: Dictionary) -> String:
	var keys: Array = d.keys()
	keys.sort()
	var parts: PackedStringArray = []
	for k: Variant in keys:
		parts.append("%s=%d" % [str(k), int(d[k])])
	return ",".join(parts)


func _stress(n: int) -> void:
	seed(251251)
	var have := live.units.size()
	var t0 := Time.get_ticks_usec()
	var k := 0
	while live.units.size() < n:
		var hub: int = live.hubs[k % live.hubs.size()]
		var around := live.grid.cells_around(hub, 2)
		live.spawn(MIX[(k / live.hubs.size()) % MIX.size()], 0, around[(k + 1) % around.size()], hub, "O251-%04d" % k)
		k += 1
	_say("inject n=%d (had %d) in %.1f ms near=%d" % [live.units.size(), have, (Time.get_ticks_usec() - t0) / 1000.0, live.near_count()])
	_mem("injected")
	_far_knobs()
	live.set_process(false)
	_drive = true
	for i: int in 240:
		await get_tree().process_frame
	_mem("warm")
	_frame_us.clear()
	_near_us.clear()
	_far_us.clear()
	_near_cpu.clear()
	_far_cpu.clear()
	_frame_cpu.clear()
	_faulted = {"near": 0, "far": 0}
	_recording = true
	var g0 := Time.get_ticks_msec()
	var game_s := 0.0
	var budget_s := float(arg("o251-game-s", "60"))
	while game_s < budget_s and _frame_us.size() < 30000:
		await get_tree().process_frame
		game_s += get_process_delta_time()
	_recording = false
	var f := stat(_frame_us)
	var nr := stat(_near_us)
	var fr := stat(_far_us)
	var busy := 0
	for u: Dictionary in live.units:
		if u.mode != "idle":
			busy += 1
	_say("game_s=%.1f" % game_s)
	_say("frames n=%d units=%d near=%d busy=%d wall_s=%.1f frame_us med=%d p99=%d max=%d | near-only tick_us med=%d p99=%d max=%d (n=%d) | far-step tick_us med=%d p99=%d max=%d (n=%d)" % [
		f.n, live.units.size(), live.near_count(), busy, (Time.get_ticks_msec() - g0) / 1000.0, f.median, f.p99, f.max,
		nr.median, nr.p99, nr.max, nr.n, fr.median, fr.p99, fr.max, fr.n])
	var nc := stat(_near_cpu)
	var fc := stat(_far_cpu)
	var frc := stat(_frame_cpu)
	_say("cpu_us main thread: frame med=%d p99=%d max=%d | near-only tick med=%d p99=%d max=%d | far-step tick med=%d p99=%d max=%d (n=%d) | ticks with a major fault left out: near %d far %d" % [
		frc.median, frc.p99, frc.max, nc.median, nc.p99, nc.max, fc.median, fc.p99, fc.max, fc.n, _faulted["near"], _faulted["far"]])
	var fk: int = int(live.get("_far_k")) if "_far_k" in live else 1
	var far_n: int = live.units.size() - live.near_count()
	_say("far_k=%d far_n=%d far robots per far-step frame<=%d load=%s" % [fk, far_n, ceili(float(far_n) / fk), FileAccess.get_file_as_string("/proc/loadavg").strip_edges()])
	_mem("measured")
	_drive = false
	live.set_process(true)
	# In-process round trip of the crew alone.
	var before := roster(live)
	var tdict := Time.get_ticks_usec()
	var d: Dictionary = live.to_dict()
	var dict_ms := (Time.get_ticks_usec() - tdict) / 1000.0
	var crew_json := JSON.stringify(d)
	var tfrom := Time.get_ticks_usec()
	live.from_dict(JSON.parse_string(crew_json))
	var from_ms := (Time.get_ticks_usec() - tfrom) / 1000.0
	var mid := roster(live)
	_say("roundtrip to_dict_ms=%.1f from_dict_ms=%.1f crew_json_bytes=%d dup_names_before=%d dup_claims_before=%d cmp=%s" % [
		dict_ms, from_ms, crew_json.length(), (before["dup_names"] as Array).size(), int(before["dup_claims"]), str(compare(before, mid))])
	for i: int in 60:
		await get_tree().process_frame
	# The real save.
	var pre := roster(live)
	var ts := Time.get_ticks_usec()
	var ok: Variant = SaveManager.save_game()
	var save_ms := (Time.get_ticks_usec() - ts) / 1000.0
	for i: int in 30:
		await get_tree().process_frame
	if SaveManager.has_method("finish_pending"):
		SaveManager.call("finish_pending")
	_say("save ok=%s main_ms=%.1f files=%s" % [str(ok), save_ms, str(_save_files())])
	var f2 := FileAccess.open("user://o251_roster.json", FileAccess.WRITE)
	f2.store_string(JSON.stringify(pre))
	f2.close()
	_mem("saved")


func _far_knobs() -> void:
	if "far_turns" in live:
		live.set("far_turns", int(arg("x005-far-turns", str(live.get("far_turns")))))
		live.set("far_per_turn", int(arg("x005-far-per-turn", str(live.get("far_per_turn")))))
		_say("far turns ON far_turns=%d far_per_turn=%d" % [int(live.get("far_turns")), int(live.get("far_per_turn"))])
	else:
		_say("far turns absent (base)")


func _inject(n: int) -> void:
	var k := 0
	while live.units.size() < n:
		var hub: int = live.hubs[k % live.hubs.size()]
		var around := live.grid.cells_around(hub, 2)
		live.spawn(MIX[(k / live.hubs.size()) % MIX.size()], 0, around[(k + 1) % around.size()], hub, "O251-%04d" % k)
		k += 1


func _totals() -> Dictionary:
	var t := {"cells": live.cells_cleaned(), "bales_waiting": live.bales.size(), "cashed": live.cashed}
	for key: String in ["junk", "bales", "hauled", "dumps"]:
		var v := 0.0
		for u: Dictionary in live.units:
			v += float((u["log"] as Dictionary).get(key, 0.0))
		t[key] = snappedf(v, 0.01)
	var dirty := 0
	for c: int in live.grid.cell_count():
		if live.cells.is_dirty(c):
			dirty += 1
	t["dirty_cells"] = dirty
	return t


## Every robot far, the crew ticked at a fixed 1/60 s (--x005-fps), 600 ticks a frame.
## [X030] loops on game time (any fps), totals every 300 game s, --x030-jitter=J.
func _equiv(n: int) -> void:
	seed(int(arg("x005-seed", "251251")))
	live.set_process(false)
	live.focus = null
	_inject(n)
	_far_knobs()
	# [X030] --x030-settle=N real frames first (sites, obstacles and depots finish streaming in)
	for i: int in int(arg("x030-settle", "0")):
		await get_tree().process_frame
	for i: int in 30:
		live.focus = null
		live.tick(1.0 / 60.0)
	_say("equiv start n=%d near=%d totals=%s" % [live.units.size(), live.near_count(), JSON.stringify(_totals())])
	var budget_s := float(arg("o251-game-s", "1800"))
	var ticks := int(round(budget_s * 60.0))
	var w0 := Time.get_ticks_msec()
	var dt := 1.0 / float(arg("x005-fps", "60"))
	ticks = int(round(budget_s / dt))
	_say("equiv fps=%s ticks=%d jitter=%s" % [arg("x005-fps", "60"), ticks, arg("x030-jitter", "0")])
	# [X030] optional frame-time jitter (+-J of dt, own RNG so the game's randf sequence is untouched)
	var jit := float(arg("x030-jitter", "0"))
	var jr := RandomNumberGenerator.new()
	jr.seed = 30
	var game_t := 0.0
	var next_say := 300.0
	var next_yield := float(arg("x030-yield-s", "0"))
	var i := 0
	while game_t < budget_s - dt * 0.5:
		var step := dt * (1.0 + jit * (jr.randf() * 2.0 - 1.0)) if jit > 0.0 else dt
		live.focus = null
		live.tick(step)
		game_t += step
		i += 1
		if game_t >= next_say - 1e-9:
			next_say += 300.0
			_say("equiv t=%d s near=%d totals=%s wall_s=%.0f" % [int(round(game_t)), live.near_count(), JSON.stringify(_totals()), (Time.get_ticks_msec() - w0) / 1000.0])
		# [X030] --x030-yield-s=S: one real frame per S game seconds (same count at any fps); 0: every 600 ticks
		var ys := float(arg("x030-yield-s", "0"))
		if (ys <= 0.0 and i % 600 == 0) or (ys > 0.0 and game_t >= next_yield - 1e-9):
			next_yield += ys
			await get_tree().process_frame
	_say("equiv END n=%d game_s=%.0f totals=%s wall_s=%.0f" % [live.units.size(), budget_s, JSON.stringify(_totals()), (Time.get_ticks_msec() - w0) / 1000.0])


func _save_files() -> Dictionary:
	var out := {}
	_list("user://saves_" + str(SaveManager.dev_dir), out)
	_list("user://saves_" + str(SaveManager.dev_dir) + "_round", out)
	return out


func _list(root: String, out: Dictionary) -> void:
	var da := DirAccess.open(root)
	if da == null:
		return
	for fn: String in da.get_files():
		var fa := FileAccess.open(root.path_join(fn), FileAccess.READ)
		if fa:
			out[root.path_join(fn).trim_prefix("user://")] = fa.get_length()
	for dn: String in da.get_directories():
		_list(root.path_join(dn), out)


func _reload_check() -> void:
	var f := FileAccess.open("user://o251_roster.json", FileAccess.READ)
	if f == null:
		_say("reload FAIL no roster digest")
		return
	var saved: Dictionary = JSON.parse_string(f.get_as_text())
	var now := roster(live)
	_say("reload units=%d near=%d cmp=%s dup_claims=%d" % [live.units.size(), live.near_count(), str(compare(saved, now)), int(now["dup_claims"])])

extends Node
## Big crews bench: what hundreds or thousands of robots cost, and what they earn.
## The real game boots on Verdance; robots are added with the production SphereCrew.spawn, spread
## over every hub, 3 Scoopies to 1 Haul Bug. Nothing is bought and the Fabricator and Bay limits
## are bypassed on purpose, so this says nothing about balance. Lumi stays at the start base, so
## the robots of that base are real bodies (up to SphereCrew.max_near) and the rest are records.
##
## Phase "run": spawn N, warm up, then --bc-game-s game seconds with the crew ticked from here:
##   time per frame, crew tick, engine process and physics time, memory, then what the crew did
##   (tiles cleaned, cubes sold), then the real save (time, sizes) and a roster digest.
## Phase "reload" (same --save-dir, no --fresh): Continue loads that save; boot time and roster.
## A finished planet: --bc-done=1, and other robots: --bc-mix=scoopie,haulbug,seedling,drip (one of each to every base in turn).
## Run with --fixed-fps 60 so every size sees the same game time per frame. tools/big_crews/run.sh.

const MIX: Array = ["scoopie", "scoopie", "scoopie", "haulbug"]

var live: SphereCrew
var _frame_us: PackedInt64Array = []
var _tick_us: PackedInt64Array = []
var _proc_us: PackedInt64Array = []
var _phys_us: PackedInt64Array = []
var _last_us := 0
var _recording := false
var _drive := false
var _rss_cap_mb := 6000
var _out := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rss_cap_mb = int(arg("bc-rss-mb", "6000"))
	_run.call_deferred()


func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _recording and _last_us > 0:
		_frame_us.append(now - _last_us)
		_proc_us.append(int(Performance.get_monitor(Performance.TIME_PROCESS) * 1e6))
		_phys_us.append(int(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1e6))
		if now - _last_us > 20000000:
			_say("ABORT frame over 20 s")
			get_tree().quit(3)
	_last_us = now
	if _drive and live != null:
		var t0 := Time.get_ticks_usec()
		live.tick(delta)
		if _recording:
			_tick_us.append(Time.get_ticks_usec() - t0)


func _say(text: String) -> void:
	print("[big-crews] " + text)


static func arg(key: String, fallback: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + key + "="):
			return a.split("=", true, 1)[1]
	return fallback


static func stat(v: PackedInt64Array) -> Dictionary:
	if v.is_empty():
		return {"n": 0, "mean": 0, "median": 0, "p99": 0, "max": 0}
	var s := v.duplicate()
	s.sort()
	var total := 0
	for x: int in s:
		total += x
	return {"n": s.size(), "mean": total / s.size(), "median": s[s.size() >> 1], "p99": s[mini(s.size() - 1, int(ceil(s.size() * 0.99)) - 1)], "max": s[-1]}


static func rss_mb() -> int:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	if f == null:
		return -1
	while not f.eof_reached():
		var l: String = f.get_line()
		if l.begins_with("VmRSS:"):
			return int(l.get_slice(":", 1).strip_edges().get_slice(" ", 0)) >> 10
	return -1


func _mem(tag: String) -> Dictionary:
	var m := {"rss_mb": rss_mb(), "static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))}
	_say("mem %s %s" % [tag, str(m)])
	if int(m.rss_mb) > _rss_cap_mb:
		_say("ABORT rss %d MB over cap %d MB at %s" % [int(m.rss_mb), _rss_cap_mb, tag])
		get_tree().quit(3)
	return m


func _find_crew() -> bool:
	for n: Node in get_tree().root.find_children("*", "SphereCrew", true, false):
		live = n as SphereCrew
		return live.cells != null and live.grid != null and live.hub_cell >= 0
	return false


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	while not _find_crew() or Loader.active:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 400000:
			_say("FAIL no crew after 400 s")
			get_tree().quit(2)
			return
	var boot_s := (Time.get_ticks_msec() - t0) / 1000.0
	for i: int in 120:
		await get_tree().process_frame
	var phase := arg("bc-phase", "run")
	_out = {"phase": phase, "boot_s": boot_s, "units_at_boot": live.units.size(), "hubs": live.hubs.size(), "cells": live.grid.cell_count(), "max_near": live.max_near}
	_say("boot %.1f s %s" % [boot_s, str(_out)])
	_out["mem_boot"] = _mem("boot")
	if phase == "reload":
		_reload_check()
	else:
		await _bench(int(arg("bc-n", "50")))
	var path := arg("bc-out", "")
	if path != "":
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(_out, "  "))
		f.close()
	_say("DONE")
	get_tree().quit(0)


static func roster(crew: SphereCrew) -> Dictionary:
	var names: Dictionary = {}
	var slots: Dictionary = {}
	var dup_names := 0
	var dup_slots := 0
	for u: Dictionary in crew.units:
		var nm: String = str(u["name"])
		if names.has(nm):
			dup_names += 1
		names[nm] = "%s|%d|%d" % [u["type"], int(u["tier"]), int(u["hub"])]
		var sl: int = int(u.get("slot", -1))
		if slots.has(sl):
			dup_slots += 1
		slots[sl] = true
	return {"count": crew.units.size(), "names": names, "dup_names": dup_names, "dup_slots": dup_slots}


static func compare(a: Dictionary, b: Dictionary) -> Dictionary:
	var lost := 0
	var added := 0
	var changed := 0
	for nm: String in a["names"]:
		if not (b["names"] as Dictionary).has(nm):
			lost += 1
		elif a["names"][nm] != b["names"][nm]:
			changed += 1
	for nm: String in b["names"]:
		if not (a["names"] as Dictionary).has(nm):
			added += 1
	return {"before": int(a["count"]), "after": int(b["count"]), "lost": lost, "added": added, "changed": changed,
		"dup_names_after": int(b["dup_names"]), "dup_slots_after": int(b["dup_slots"])}


## What the crew has done so far: the numbers that must not change when robots get cheaper.
func outcome() -> Dictionary:
	var busy := 0
	var junk := 0.0
	var hauled := 0.0
	for u: Dictionary in live.units:
		if u.mode != "idle":
			busy += 1
		junk += float(u["log"].get("junk", 0.0))
		hauled += float(u["log"].get("hauled", 0.0))
	return {"cells_cleaned": live.cells_cleaned(), "cashed": snappedf(live.cashed, 0.01), "bales_waiting": live.bales.size(),
		"junk": snappedf(junk, 0.01), "hauled": snappedf(hauled, 0.01), "busy": busy, "near": live.near_count()}


## --bc-done=1: every base awake, all ground clean and grown over. Nobody has any work left.
func _finish_planet() -> void:
	var plan: Dictionary = GameState.orbit.get_or_add("hub_plan", {})
	for i: int in live.hubs.size():
		(plan.get_or_add(str(i), {}) as Dictionary)["woken"] = true
	for c: int in live.cells.state.size():
		if live.cells.state[c] == 0 or live.cells.junk[c] > 0.0:
			live.cells.set_junk(c, 0.0)
		if live.cells.state[c] != 5:
			live.cells.set_level(c, 5)
	live.cells.flush()


func _bench(n: int) -> void:
	seed(int(arg("bc-seed", "251251")))
	if arg("bc-done", "") != "":
		_finish_planet()
	var kinds: Array = arg("bc-mix", ",".join(MIX)).split(",", false)
	var k := 0
	while live.units.size() < n:
		var hub: int = live.hubs[k % live.hubs.size()]
		var around := live.grid.cells_around(hub, 2)
		live.spawn(kinds[(k / live.hubs.size()) % kinds.size()], 0, around[(k + 1) % around.size()], hub, "BC-%04d" % k)
		k += 1
	if arg("bc-far-work", "") != "":  # A/B: 0.25 is the old step for far cleaners
		live.set("far_work_every", float(arg("bc-far-work", "2")))
	if arg("bc-bale-lists", "") != "":  # A/B: 0 searches every waiting bale on the planet
		live.set("bale_lists", arg("bc-bale-lists", "1") != "0")
	_out["far_work_every"] = live.get("far_work_every")  # null on a build without it
	_out["bale_lists"] = live.get("bale_lists")
	_out["n"] = live.units.size()
	_say("spawned n=%d near=%d" % [live.units.size(), live.near_count()])
	live.set_process(false)
	_drive = true
	for i: int in 240:
		await get_tree().process_frame
	_out["mem_warm"] = _mem("warm")
	var start := outcome()
	_recording = true
	var g0 := Time.get_ticks_msec()
	var game_s := 0.0
	var budget_s := float(arg("bc-game-s", "120"))
	var marks := {}
	while game_s < budget_s and _frame_us.size() < 60000:
		await get_tree().process_frame
		game_s += get_process_delta_time()
		var m := int(game_s / 30.0)
		if m > 0 and not marks.has(m):
			marks[m] = outcome()
	_recording = false
	_out["game_s"] = snappedf(game_s, 0.01)
	_out["wall_s"] = (Time.get_ticks_msec() - g0) / 1000.0
	_out["frame_us"] = stat(_frame_us)
	_out["crew_tick_us"] = stat(_tick_us)
	_out["engine_process_us"] = stat(_proc_us)
	_out["engine_physics_us"] = stat(_phys_us)
	_out["outcome_start"] = start
	_out["outcome_end"] = outcome()
	_out["outcome_marks"] = marks
	_out["far_turns_used"] = live.get("_far_k")
	_say("frames %s" % str(_out["frame_us"]))
	_say("crew tick %s" % str(_out["crew_tick_us"]))
	_say("engine process %s physics %s" % [str(_out["engine_process_us"]), str(_out["engine_physics_us"])])
	_say("outcome %s" % str(_out["outcome_end"]))
	_out["mem_measured"] = _mem("measured")
	_drive = false
	live.set_process(true)
	# The crew alone, there and back.
	var before := roster(live)
	var t := Time.get_ticks_usec()
	var d: Dictionary = live.to_dict()
	var dict_ms := (Time.get_ticks_usec() - t) / 1000.0
	var crew_json := JSON.stringify(d)
	t = Time.get_ticks_usec()
	live.from_dict(JSON.parse_string(crew_json))
	var from_ms := (Time.get_ticks_usec() - t) / 1000.0
	_out["crew_to_dict_ms"] = dict_ms
	_out["crew_from_dict_ms"] = from_ms
	_out["crew_json_bytes"] = crew_json.length()
	_out["roundtrip"] = compare(before, roster(live))
	_say("roundtrip to_dict %.1f ms from_dict %.1f ms json %d bytes %s" % [dict_ms, from_ms, crew_json.length(), str(_out["roundtrip"])])
	for i: int in 60:
		await get_tree().process_frame
	# The real save.
	var pre := roster(live)
	t = Time.get_ticks_usec()
	var ok: bool = SaveManager.save_game()
	_out["save_main_ms"] = (Time.get_ticks_usec() - t) / 1000.0
	_out["save_ok"] = ok
	for i: int in 30:
		await get_tree().process_frame
	_out["save_files"] = _save_files()
	_out["save_slot_bytes"] = int((_out["save_files"] as Dictionary).get(SaveManager.slot_path().trim_prefix("user://"), 0))
	_say("save ok=%s main %.1f ms files %s" % [str(ok), float(_out["save_main_ms"]), str(_out["save_files"])])
	var f2 := FileAccess.open("user://big_crews_roster.json", FileAccess.WRITE)
	f2.store_string(JSON.stringify(pre))
	f2.close()


func _save_files() -> Dictionary:
	var out := {}
	_list(SaveManager.save_dir(), out)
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
	var f := FileAccess.open("user://big_crews_roster.json", FileAccess.READ)
	if f == null:
		_say("reload FAIL no roster digest")
		_out["reload"] = "no digest"
		return
	var saved: Dictionary = JSON.parse_string(f.get_as_text())
	_out["reload"] = compare(saved, roster(live))
	_out["n"] = live.units.size()
	_say("reload units=%d near=%d %s" % [live.units.size(), live.near_count(), str(_out["reload"])])

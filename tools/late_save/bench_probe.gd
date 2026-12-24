extends Node
## Late save bench: what a big save costs to read, gather and write, and what a frame costs in the
## world it holds. Prints [ls-bench] lines. Times are CPU time of the main thread (other programs on
## the computer do not count) unless a line says wall.
##   godot --headless --fixed-fps 60 --path . res://tools/late_save/bench.tscn -- --orbit --no-intro --no-steam \
##       --save-dir=late [--ls-planet=K] [--ls-frames=1200] [--ls-warm=300]
## With --ls-digest it prints what the world earned and grew at the end: two builds, or a change
## switched off, must print the same line for the same save and --ls-frames.

var so: SliceOrbit
var _cpu: PackedInt64Array = []
var _on := false
var _last := 0


static func say(t: String) -> void:
	print("[ls-bench] " + t)


## CPU time of the main thread so far, in microseconds (Linux; elsewhere the wall clock).
static func cpu() -> int:
	var f := FileAccess.open("/proc/self/task/%d/schedstat" % OS.get_process_id(), FileAccess.READ)
	return int(f.get_line().get_slice(" ", 0)) / 1000 if f else Time.get_ticks_usec()


static func status(key: String) -> int:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)
	while f and not f.eof_reached():
		var l := f.get_line()
		if l.begins_with(key + ":"):
			return int(l.get_slice(":", 1).strip_edges().get_slice(" ", 0)) >> 10
	return -1


static func forget_peak() -> void:
	var f := FileAccess.open("/proc/self/clear_refs", FileAccess.WRITE)
	if f:
		f.store_string("5")


static func ms(from: int) -> float:
	return (cpu() - from) / 1000.0


## The reads a start and a map do, before the world is up.
static func reads() -> void:
	for w: Dictionary in CradleMode.worlds():
		var p := SaveManager.slot_path(int(w["slot"]))
		if not FileAccess.file_exists(p):
			continue
		var f := FileAccess.open_compressed(p, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		var json := f.get_length()
		f = null
		forget_peak()
		var was := status("VmRSS")
		var t := cpu()
		var d := SaveManager.read_world(p)
		var read := ms(t)
		t = cpu()
		RemoteProgress.snapshot_from_save(d, w)
		say("read %s: file %d bytes, JSON %d bytes, read %.0f ms (memory +%d MB), map forecast %.1f ms" % [p.get_file(),
			FileAccess.open(p, FileAccess.READ).get_length(), json, read, status("VmHWM") - was, ms(t)])
		t = cpu()
		var ends := SaveManager.read_world_head(p)
		var took := ms(t)
		d.erase("orbit")
		say("  its two ends: %.0f ms, %s" % [took, "the same" if hash(ends) == hash(d) else "NOT the same"])
	var t2 := cpu()
	CradleMode.load_profile()
	say("profile load %.0f ms" % ms(t2))
	t2 = cpu()
	ProfileSlots.summary(SaveManager.profile_slot)
	say("title card %.0f ms" % ms(t2))


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -10000
	_run.call_deferred()


func _process(_d: float) -> void:
	var now := cpu()
	if _on:
		_cpu.append(now - _last)
	_last = now


func _run() -> void:
	var tree := get_tree()
	var t := cpu()
	while so == null or so.crews == null or so.crews.crew == null or Loader.active:
		await tree.process_frame
		var s: Node = tree.current_scene
		so = s.get("orbit") as SliceOrbit if s and s.get("orbit") is SliceOrbit else null
	say("Continue to play %.1f s, memory %d MB" % [ms(t) / 1000.0, status("VmRSS")])
	seed(77)
	for i: int in int(DevHooks.get_f("ls-warm", 300.0)):
		await tree.process_frame
	_on = true
	_cpu.clear()
	seed(77)
	for i: int in int(DevHooks.get_f("ls-frames", 1200.0)):
		await tree.process_frame
	_on = false
	var v := _cpu.duplicate()
	v.sort()
	var sum := 0
	var over := 0
	for x: int in v:
		sum += x
		over += int(x > 33000)
	if not v.is_empty():
		say("frames %d: mean %.2f ms, median %.2f, worst 5%% %.2f, worst 1%% %.2f, longest %.2f, over 33 ms %d" % [v.size(), sum / 1000.0 / v.size(), v[v.size() / 2] / 1000.0,
			v[int(v.size() * 0.95)] / 1000.0, v[int(v.size() * 0.99)] / 1000.0, v[-1] / 1000.0, over])
	var g := so.w.get("garden") as Garden
	var hl := so.w.get("hex_levels") as HexLevels
	say("at the end: %d robots, %d hexes tracked, %d of them sampled, %d plant slots, %d hexes still growing" % [so.crews.crew.units.size(), hl.levels.size(),
		hl.levels.size() - hl._rest.size(), g.slot_species.size(), g._growing_spans(true).size() / 2])
	_parts(g, hl)
	if DevHooks.has("ls-digest"):
		_digest()
	await _saves()
	tree.quit()


## What the steps that look at the whole planet or the whole crew take, one by one: the shortest of five.
func _parts(g: Garden, hl: HexLevels) -> void:
	var keepers := so.sites.get_node_or_null("BaseKeepers")
	var sounds := so.w.find_child("CrewSounds", true, false)
	var steps := {"hex levels, one sample": hl._sample_all, "garden, half a second of growth": func() -> void:
			g._tick = 0.5
			g._process(0.0),
		"garden, one sowing pass": func() -> void: g._sow_batch(hl.levels.keys(), 0.0),
		"base keepers": func() -> void: if keepers: keepers._process(2.0),
		"towns' growth": func() -> void: so.sites.sm.grow(0.0),
		"crew sounds": func() -> void: if sounds: sounds.poll(),
		"bales": func() -> void: so.crews.crew.bale_view.sync(),
		"crew, one frame": func() -> void: so.crews.crew.tick(0.0)}
	for k: String in steps:
		var best := INF
		for i: int in 5:
			var t := Time.get_ticks_usec()
			(steps[k] as Callable).call()
			best = minf(best, (Time.get_ticks_usec() - t) / 1000.0)
		say("  %s: %.1f ms" % [k, best])


func _digest() -> void:
	var g := so.w.get("garden") as Garden
	var hl := so.w.get("hex_levels") as HexLevels
	var stats := GameState.stats
	say("digest %d" % JSON.stringify([GameState.get_currency("cubes").serialize(), stats.get("hexes_cleaned"), stats.get("plants_sprouted"), stats.get("plants_bloomed"), stats.get("hex_level_ups"),
		stats.get("garden_stipend"), stats.get("wildlife_cubes"), so.sites.sm.planet_counts().x]).hash())
	say("digest parts: cubes %s cleaned %s sprouted %s bloomed %s levels %s stipend %s notes %s garden %d rings %d" % [GameState.get_currency("cubes").serialize(), stats.get("hexes_cleaned"),
		stats.get("plants_sprouted"), stats.get("plants_bloomed"), stats.get("hex_level_ups"), stats.get("garden_stipend"), stats.get("wildlife_cubes"),
		hash([g.slot_species, g.slot_stage, g.slot_progress]), hash(hl.persist())])


func _saves() -> void:
	for round_: int in 2:
		var per: Array = []
		for n: Node in get_tree().get_nodes_in_group("persist"):
			if not n.has_method("persist_save"):
				continue
			var t := cpu()
			n.call("persist_save")
			per.append([ms(t), n.name])
		per.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		say("gather, whole: %s" % ", ".join(per.slice(0, 5).map(func(e: Array) -> String: return "%s %.1f ms" % [e[1], e[0]])))
	var g := so.globe
	var hub: Dictionary = GameState.world
	var parts := {"planet": g.planet.to_dict, "cells": g.cells.to_dict, "field": g.field.to_dict, "hex levels": (so.w.get("hex_levels") as HexLevels).persist,
		"crew": so.crews.save_crew, "crew regions": so.crews.region_summary.bind(g.site_manager), "garden, on the save thread": func() -> void: GardenSaveJob.take(so.w.get("garden") as Garden, hub)}
	for k: String in parts:
		var t := cpu()
		(parts[k] as Callable).call()
		say("  %s %.1f ms" % [k, ms(t)])
	var t0 := cpu()
	var d := GameState.to_dict()
	say("to_dict %.1f ms" % ms(t0))
	t0 = cpu()
	var b := SaveManager.json_bytes(d)
	say("json_bytes %.0f ms, %d bytes" % [ms(t0), b.size()])
	b.clear()
	d.clear()
	for i: int in 2:
		forget_peak()
		var was := status("VmRSS")
		t0 = cpu()
		var wall := Time.get_ticks_msec()
		var ok := SaveManager.save_game()
		say("save in one go %.0f ms (wall %d), %s, memory +%d MB" % [ms(t0), Time.get_ticks_msec() - wall, str(ok), status("VmHWM") - was])
		await get_tree().process_frame
	for i: int in 3:
		for k: int in 30:
			await get_tree().process_frame
		forget_peak()
		var was := status("VmRSS")
		t0 = cpu()
		var wall := Time.get_ticks_msec()
		SaveManager.save_game(true, true)
		var main := ms(t0)
		while SaveManager._write_task >= 0:
			await get_tree().process_frame
		say("autosave: main thread %.1f ms, on disk after %d ms wall, memory +%d MB" % [main, Time.get_ticks_msec() - wall, status("VmHWM") - was])

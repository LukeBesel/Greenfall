extends Node
## [F159] What one frame costs when completion, discovery and activation land in it together, in
## the running game, and what the bounded deferral prototype makes of the same burst.
##
##   godot --headless --path . res://tools/fable/f159/same_frame.tscn -- --fresh --orbit \
##       --no-intro --no-steam --save-dir=NEW [--f159-gate] [--f159-budget=4000] [--f159-out=FILE]
##
## Completion: the crew's own SphereCrew.work_cell on dirty tiles away from Lumi (the yard then
## pays, counts and emits EventBus.hex_cleaned). Discovery: RobotParts.salvage (EventBus.part_found).
## Activation: Research._complete on a real project (EventBus.research_completed).
## Each workload is run in one frame. Reported: the time of the calls themselves (everything the
## game does before they return), the slowest of the next 30 frames, and with --f159-gate the
## drains. Then each listener alone. Main-thread wall time on a headless build: compare runs on one
## machine only. Use a new save dir for every run.

const Gate := preload("res://systems/fable/f159/event_gate.gd")
const WORKLOADS := [["completion", 8, 0, 0], ["completion", 32, 0, 0], ["discovery", 0, 4, 0], ["activation", 0, 0, 2],
	["all three", 8, 4, 2], ["all three", 32, 8, 2], ["all three", 64, 16, 4]]
const SETTLE_FRAMES := 30

var crew: SphereCrew
var gate: Gate
var lines: PackedStringArray = []
var _frame_us: Array[int] = []
var _drain_us: Array[int] = []
var _last_us := 0
var _recording := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000
	_run.call_deferred()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _recording and _last_us > 0:
		_frame_us.append(now - _last_us)
	_last_us = now
	if gate:
		var us := gate.drain()
		if _recording:
			_drain_us.append(us)


func _say(text: String) -> void:
	print("[f159] " + text)
	lines.append(text)


func _frames(n: int) -> Array[int]:
	_frame_us.clear()
	_drain_us.clear()
	_recording = true
	for i: int in n:
		await get_tree().process_frame
	_recording = false
	return _frame_us.duplicate()


static func _stat(v: Array[int]) -> Dictionary:
	if v.is_empty():
		return {"median": 0, "max": 0}
	var s := v.duplicate()
	s.sort()
	return {"median": s[s.size() / 2], "max": s[-1]}


func _find_crew() -> bool:
	for n: Node in get_tree().root.find_children("*", "SphereCrew", true, false):
		crew = n as SphereCrew
		return crew.cells != null and crew.grid != null and crew.hub_cell >= 0
	return false


## Dirty land tiles away from Lumi (no pieces on screen), nearest first.
func _tiles(n: int, used: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for c: int in crew.grid.cells_around(crew.hub_cell, 60):
		if out.size() >= n:
			break
		if used.has(c) or not crew.cells.is_dirty(c) or crew.is_claimed(c):
			continue
		if crew.field != null and crew.field.materialized[c] == 1:
			continue
		used[c] = true
		out.append(c)
	return out


func _research_ids(n: int) -> Array[String]:
	var out: Array[String] = []
	for id: String in Research.ids():
		if out.size() < n and not Research.has(id) and not Research.is_story(id):
			out.append(id)
	return out


func _digest() -> String:
	var st: Dictionary = GameState.stats
	return "hexes %s, parts found %s, research %s, cubes %.0f, parts %.0f, achievements %d, flags %d" % [st.get("hexes_cleaned", 0),
		st.get("parts_found", 0), st.get("research_done", 0), GameState.get_currency("cubes").to_float(),
		GameState.get_currency("parts").to_float(), (GameState.flags.get("achievements", []) as Array).size() if GameState.flags.get("achievements") is Array else -1, GameState.flags.size()]


func _listeners(sig: Signal, args: Array, times: int) -> void:
	var rows: Array = []
	var total := 0
	for conn: Dictionary in sig.get_connections():
		var callable: Callable = conn["callable"]
		var t0 := Time.get_ticks_usec()
		for i: int in times:
			callable.callv(args)
		var us := (Time.get_ticks_usec() - t0) / times
		var owner := callable.get_object()
		var label := "?"
		if owner != null and owner.get_script() != null:
			label = str((owner.get_script() as Script).resource_path).get_file()
		rows.append([us, label])
		total += us
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	_say("%s: %d listeners, %d us for one event, slowest %s" % [sig.get_name(), rows.size(), total, rows.slice(0, 5)])


func _run() -> void:
	var waited := 0.0
	while not _find_crew() or Loader.active:
		await get_tree().create_timer(1.0).timeout
		waited += 1.0
		if waited > 600.0:
			_say("no crew after 600 s")
			get_tree().quit(1)
			return
	for i: int in 120:
		await get_tree().process_frame
	var gated := DevHooks.has("f159-gate")
	_say("game ready after %.0f s; listeners: hex_cleaned %d, part_found %d, research_completed %d; %s" % [waited,
		EventBus.hex_cleaned.get_connections().size(), EventBus.part_found.get_connections().size(),
		EventBus.research_completed.get_connections().size(), "bounded deferral" if gated else "straight delivery"])
	var idle := _stat(await _frames(120))
	_say("idle frame: median %d us, max %d us" % [idle.median, idle.max])
	if gated:
		gate = Gate.new()
		gate.budget_us = int(DevHooks.get_f("f159-budget", 4000.0))
		gate.hold(EventBus.hex_cleaned, 3)
		gate.hold(EventBus.part_found, 2)
		gate.hold(EventBus.research_completed, 1)
		_say("budget %d us a frame, at most %d frames of waiting" % [gate.budget_us, gate.max_frames])
	var used := {}
	for wl: Array in WORKLOADS:
		var tiles := _tiles(int(wl[1]), used)
		var ids := _research_ids(int(wl[3]))
		if tiles.size() < int(wl[1]) or ids.size() < int(wl[3]):
			_say("%s %s: not enough dirty ground or research left" % [wl[0], wl.slice(1)])
			continue
		for c: int in tiles:
			crew.set_zone_cell("clean", c, true)
		await get_tree().process_frame
		var before := [gate.delivered, gate.forced, gate.max_wait] if gate else [0, 0, 0]
		if gate:
			gate.max_drain_us = 0
			gate.max_wait = 0
		var t0 := Time.get_ticks_usec()
		for c: int in tiles:
			crew.work_cell(c, 0.0)
		crew.prune_zones()
		var done_us := Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		for i: int in int(wl[2]):
			RobotParts.salvage(i % 4, i % 3)
		var found_us := Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		for id: String in ids:
			Research._complete(id)
		var woke_us := Time.get_ticks_usec() - t0
		var after := _stat(await _frames(SETTLE_FRAMES))
		var drains := _stat(_drain_us.duplicate())
		var line := "%s (%d tiles, %d parts, %d projects): calls in the frame %d us (completion %d, discovery %d, activation %d), next 30 frames median %d / max %d us" % [
			wl[0], wl[1], wl[2], wl[3], done_us + found_us + woke_us, done_us, found_us, woke_us, after.median, after.max]
		if gate:
			var busy := 0
			for us: int in _drain_us:
				busy += 1 if us > 0 else 0
			line += "; handlers run later: %d calls over %d frames, slowest drain %d us, longest wait %d frames, past budget %d, still waiting %d" % [
				gate.delivered - int(before[0]), busy, drains.max, gate.max_wait, gate.forced - int(before[1]), gate.pending()]
		_say(line)
		await get_tree().create_timer(1.0).timeout
	_say("state after the workloads: " + _digest())
	if gate:
		_say("gate totals: delivered %d, carried over a frame %d, past budget %d, longest queue %d" % [gate.delivered, gate.carried, gate.forced, gate.max_queue])
		gate.release()
		gate = null
	var probe_tile := -1
	for c: int in used:
		probe_tile = c
		break
	if probe_tile >= 0:
		_listeners(EventBus.hex_cleaned, [probe_tile, crew.grid.centers[probe_tile] * crew.surface.radius, BigNum.from_float(0.0)], 10)
	_listeners(EventBus.part_found, [0, 0], 3)
	var out := DevHooks.get_s("f159-out", "")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(lines) + "\n")
	get_tree().quit(0)

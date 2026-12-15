extends Node
## F093 profiler. Boots the real game, then replays controlled cleanups through
## the crew's own calls and times what the game does about them.
##
##   godot --headless --path . res://tools/fable/f093/spike.tscn -- --fresh \
##       --orbit --no-intro --no-steam --save-dir=f093 [--f093-near] [--f093-bursts] [--f093-fix] [--f093-out=FILE]
##
## Each workload cleans K painted patches of S tiles. "burst" finishes all of
## them in one frame (several patches completing together); "spread" finishes
## the same number one tile per frame. Reported per workload: the burst frame,
## the slowest of the next 30 frames, per-tile cost of the crew's write and of
## the game's reaction, patch closing, objects and nodes created and still
## alive 3 s later. Then every listener of EventBus.hex_cleaned is timed alone.
## Timings are main-thread wall time on a headless build: compare runs on one
## machine only. Nothing here is a Mac or a rendered measurement.

const WORKLOADS := [[1, 1], [8, 1], [16, 1], [4, 4], [16, 4], [1, 64]]
const NEAR_WORKLOADS := [[1, 1], [8, 1], [4, 4]]
const ATTRIBUTION_TILES := 16
const SETTLE_FRAMES := 30

var crew: SphereCrew
var so: Node
var lines: PackedStringArray = []
var _frame_us: Array[int] = []
var _last_us := 0
var _recording := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _recording and _last_us > 0:
		_frame_us.append(now - _last_us)
	_last_us = now


func _say(text: String) -> void:
	print("[f093] " + text)
	lines.append(text)


func _frames(n: int) -> Array[int]:
	_frame_us.clear()
	_recording = true
	for i: int in n:
		await get_tree().process_frame
	_recording = false
	return _frame_us.duplicate()


static func _stat(v: Array[int]) -> Dictionary:
	if v.is_empty():
		return {"median": 0, "p95": 0, "max": 0}
	var s := v.duplicate()
	s.sort()
	return {"median": s[s.size() / 2], "p95": s[mini(s.size() - 1, int(s.size() * 0.95))], "max": s[-1]}


func _find_crew() -> bool:
	for n: Node in get_tree().root.find_children("*", "SphereCrew", true, false):
		crew = n as SphereCrew
		return crew.cells != null and crew.grid != null and crew.hub_cell >= 0
	return false


## K groups of S connected dirty land tiles, apart from each other.
func _patches(k: int, s: int, far: bool, used: Dictionary) -> Array:
	var grid := crew.grid
	var out: Array = []
	var ring_from := 8 if far else 2
	for seed_cell: int in grid.cells_around(crew.hub_cell, 40):
		if out.size() >= k:
			break
		if used.has(seed_cell) or (far and grid.distance_m(seed_cell, crew.hub_cell) < ring_from * 17.0):
			continue
		var group: Array[int] = []
		var queue: Array[int] = [seed_cell]
		var seen := {seed_cell: true}
		while not queue.is_empty() and group.size() < s:
			var c: int = queue.pop_front()
			if not crew.cells.is_dirty(c) or used.has(c) or crew.is_claimed(c):
				continue
			if crew.field != null and (crew.field.materialized[c] == 1) == far:
				continue  # near: tiles with real pieces on screen; away: tiles without
			group.append(c)
			for nb: int in grid.neighbors(c):
				if not seen.has(nb):
					seen[nb] = true
					queue.append(nb)
		if group.size() < s:
			continue
		var clear := true
		for c: int in group:
			for nb: int in grid.neighbors(c):
				if used.has(nb):
					clear = false
		if not clear:
			continue
		for c: int in group:
			used[c] = true
		out.append(group)
	return out


## Where a tile's cost goes: the same burst with layers unplugged. `view` false
## also takes the junk view away from the crew for the burst.
func _attribute(n: int, near: bool, used: Dictionary) -> void:
	var layers := [["everything connected", [], true], ["without EventBus.hex_cleaned listeners", [EventBus.hex_cleaned], true],
		["without the crew's cell_cleaned listeners", [crew.cell_cleaned], true],
		["without cell_cleaned and cell_worked listeners", [crew.cell_cleaned, crew.cell_worked], true],
		["without the junk view (pieces stay drawn)", [], false],
		["crew bookkeeping only (no view, no listeners)", [crew.cell_cleaned, crew.cell_worked], false]]
	for layer: Array in layers:
		var groups := _patches(n, 1, not near, used)
		if groups.size() < n:
			_say("attribution: not enough dirty ground for '%s'" % layer[0])
			continue
		var unplugged: Array = []
		for sig: Signal in layer[1]:
			for conn: Dictionary in sig.get_connections():
				if (conn["callable"] as Callable).get_object() == self:
					continue
				unplugged.append([sig, conn["callable"], int(conn["flags"])])
				sig.disconnect(conn["callable"])
		var view: Node = crew.junk_view
		if not bool(layer[2]):
			crew.junk_view = null
		var t0 := Time.get_ticks_usec()
		for g: Array in groups:
			crew.work_cell(int(g[0]), 0.0)
		var us := Time.get_ticks_usec() - t0
		crew.junk_view = view
		for item: Array in unplugged:
			(item[0] as Signal).connect(item[1], int(item[2]) & ~CONNECT_REFERENCE_COUNTED)
		var settle := _stat(await _frames(SETTLE_FRAMES))
		_say("attribution%s, %d tiles in one frame, %s: %d us per tile, following frames max %d us" % [" near Lumi" if near else " away from Lumi", n, layer[0], us / n, settle.max])
	# One tile the way a far record cleans it: a fifth at a time.
	var one := _patches(1, 1, not near, used)
	if not one.is_empty():
		var steps: Array[int] = []
		for left: float in [0.8, 0.6, 0.4, 0.2, 0.0]:
			var t0 := Time.get_ticks_usec()
			crew.work_cell(int(one[0][0]), left)
			steps.append(Time.get_ticks_usec() - t0)
			await get_tree().process_frame
		_say("one tile%s cleaned in five steps, us per step: %s" % [" near Lumi" if near else " away from Lumi", steps])


## One tile turns clean with every SphereCells.cell_changed listener unplugged,
## then each listener is called alone on that tile and timed.
func _cell_listeners(near: bool, used: Dictionary, rounds: int) -> void:
	var totals := {}
	var write_us := 0
	var done := 0
	for i: int in rounds:
		var one := _patches(1, 1, not near, used)
		if one.is_empty():
			break
		var c := int(one[0][0])
		var conns: Array = crew.cells.cell_changed.get_connections()
		for conn: Dictionary in conns:
			crew.cells.cell_changed.disconnect(conn["callable"])
		var t0 := Time.get_ticks_usec()
		crew.work_cell(c, 0.0)
		write_us += Time.get_ticks_usec() - t0
		for conn: Dictionary in conns:
			var callable: Callable = conn["callable"]
			var owner := callable.get_object()
			var label := "?"
			if owner != null and owner.get_script() != null:
				label = "%s.%s" % [str((owner.get_script() as Script).resource_path).get_file(), callable.get_method()]
			t0 = Time.get_ticks_usec()
			callable.call(c)
			totals[label] = int(totals.get(label, 0)) + Time.get_ticks_usec() - t0
		for conn: Dictionary in conns:
			crew.cells.cell_changed.connect(conn["callable"], int(conn["flags"]) & ~CONNECT_REFERENCE_COUNTED)
		done += 1
		await _frames(5)
	if done == 0:
		_say("cell_changed listeners: no tile to try")
		return
	var rows: Array = []
	var total := 0
	for label: String in totals:
		rows.append([int(totals[label]) / done, label])
		total += int(totals[label]) / done
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	_say("one tile turning clean%s, mean of %d: crew write with no cell listeners %d us; cell_changed listeners %d us in all: %s" % [
		" near Lumi" if near else " away from Lumi", done, write_us / done, total, rows])


## The field's own signals when a tile with real pieces turns clean. First
## with every field listener unplugged (the data work alone), then with one
## listener plugged in at a time, one tile each.
func _field_listeners(used: Dictionary) -> void:
	var field: SphereField = crew.field
	if field == null:
		return
	var plugs: Array = []  # [signal, callable, flags, label]
	for info: Dictionary in field.get_signal_list():
		var sig := Signal(field, str(info["name"]))
		for conn: Dictionary in sig.get_connections():
			var callable: Callable = conn["callable"]
			var owner := callable.get_object()
			var label := str(owner)
			if owner != null and owner.get_script() != null:
				label = str((owner.get_script() as Script).resource_path).get_file()
			plugs.append([sig, callable, int(conn["flags"]) & ~CONNECT_REFERENCE_COUNTED, "%s -> %s.%s" % [info["name"], label, callable.get_method()]])
	for pl: Array in plugs:
		(pl[0] as Signal).disconnect(pl[1])
	var base := 0
	var base_n := 0
	var pieces := 0
	for i: int in 3:
		var one := _patches(1, 1, false, used)
		if one.is_empty():
			break
		pieces += field.pieces_in(int(one[0][0])).size()
		var t0 := Time.get_ticks_usec()
		crew.work_cell(int(one[0][0]), 0.0)
		base += Time.get_ticks_usec() - t0
		base_n += 1
	if base_n == 0:
		for pl: Array in plugs:
			(pl[0] as Signal).connect(pl[1], int(pl[2]))
		_say("field listeners: no tile with pieces to try")
		return
	base /= base_n
	var rows: Array = []
	for pl: Array in plugs:
		var one := _patches(1, 1, false, used)
		if one.is_empty():
			break
		(pl[0] as Signal).connect(pl[1], int(pl[2]))
		var n := field.pieces_in(int(one[0][0])).size()
		var t0 := Time.get_ticks_usec()
		crew.work_cell(int(one[0][0]), 0.0)
		rows.append([Time.get_ticks_usec() - t0 - base, "%s (%d pieces)" % [pl[3], n]])
		(pl[0] as Signal).disconnect(pl[1])
	for pl: Array in plugs:
		(pl[0] as Signal).connect(pl[1], int(pl[2]))
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	_say("tile with pieces turning clean, no field listeners: %d us (about %d pieces a tile). Extra us with one field listener plugged in, %d listeners: %s" % [base, pieces / base_n, plugs.size(), rows.slice(0, 8)])
	await _frames(SETTLE_FRAMES)


## Where the time goes inside the field when a tile with real pieces turns clean:
## the same write three ways (as shipped, leftover rule counted, leftover rule off).
func _field_inside(used: Dictionary) -> void:
	var field: SphereField = crew.field
	if field == null:
		_say("field inside: no field found")
		return
	var real: Callable = field.leftover_check
	for mode: String in ["as shipped", "leftover rule counted", "candidate, leftover rule asked once"]:
		var sum_us := 0
		var check_us := [0]
		var checks := [0]
		var pieces := 0
		var n := 0
		for i: int in 4:
			var one := _patches(1, 1, false, used)
			if one.is_empty():
				break
			var c := int(one[0][0])
			pieces += field.pieces_in(c).size()
			if mode == "leftover rule counted":
				field.leftover_check = func(pid: int) -> bool:
					var t := Time.get_ticks_usec()
					var r: bool = bool(real.call(pid)) if real.is_valid() else true
					check_us[0] += Time.get_ticks_usec() - t
					checks[0] += 1
					return r
			elif mode == "candidate, leftover rule asked once":
				field.leftover_check = func(_pid: int) -> bool: return true
			var t0 := Time.get_ticks_usec()
			crew.work_cell(c, 0.0)
			sum_us += Time.get_ticks_usec() - t0
			field.leftover_check = real
			n += 1
			await _frames(5)
		if n == 0:
			_say("field inside: no tile to try")
			return
		_say("tile with pieces turning clean, %s: %d us a tile (%d pieces a tile); leftover checks %d a tile taking %d us" % [
			mode, sum_us / n, pieces / n, checks[0] / n, check_us[0] / n])


## Nodes in the tree by script (or class), to name what a late spike built.
func _census() -> Dictionary:
	var out := {}
	var todo: Array[Node] = [get_tree().root]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		var scr: Script = n.get_script()
		var key := n.get_class()
		if scr != null:
			key = str(scr.resource_path).get_file()
		else:
			var p := n.get_parent()
			while p != null and p.get_script() == null:
				p = p.get_parent()
			if p != null:
				key += " under " + str((p.get_script() as Script).resource_path).get_file()
		out[key] = int(out.get(key, 0)) + 1
		todo.append_array(n.get_children())
	return out


func _objects() -> Vector2i:
	return Vector2i(int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))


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
	_say("game ready after %.0f s, crew hub %d, %d listeners on hex_cleaned" % [waited, crew.hub_cell, EventBus.hex_cleaned.get_connections().size()])
	var near := DevHooks.has("f093-near")
	var used := {}
	var idle := _stat(await _frames(120))
	_say("idle frame: median %d us, p95 %d us, max %d us" % [idle.median, idle.p95, idle.max])
	var heard := [0, 0]
	crew.cell_cleaned.connect(func(_c: int) -> void: heard[0] += 1)
	crew.area_finished.connect(func(_n: int) -> void: heard[1] += 1)
	if crew.field != null:
		var shown := 0
		for c: int in crew.grid.cells_around(crew.hub_cell, 40):
			if crew.field.materialized[c] == 1 and crew.cells.is_dirty(c):
				shown += 1
		_say("dirty tiles with real pieces on screen: %d" % shown)
	var bursts_only := DevHooks.has("f093-bursts")
	var fix := DevHooks.has("f093-fix")
	if near and not bursts_only:
		await _field_inside(used)
		await _field_listeners(used)
	if not bursts_only:
		await _cell_listeners(near, used, 6)
		await _attribute(2 if near else ATTRIBUTION_TILES, near, used)
	var rule: Callable = crew.field.leftover_check if crew.field != null else Callable()
	if fix and crew.field != null:
		# What the candidate does for a tile going all the way clean (systems/fable/f093/fast_reduce.gd).
		crew.field.leftover_check = func(_pid: int) -> bool: return true
		_say("bursts below run with the candidate (leftover rule not asked per piece)")
	for wl: Array in (NEAR_WORKLOADS if near else WORKLOADS):
		for mode: String in ["burst", "spread"]:
			var groups := _patches(int(wl[0]), int(wl[1]), not near, used)
			if groups.size() < int(wl[0]):
				_say("%dx%d %s: not enough dirty ground (%d patches)" % [wl[0], wl[1], mode, groups.size()])
				continue
			var tiles: Array[int] = []
			for g: Array in groups:
				for c: int in g:
					tiles.append(c)
					crew.set_zone_cell("clean", c, true)
			await get_tree().process_frame
			heard[0] = 0
			heard[1] = 0
			var obj0 := _objects()
			var census0 := _census()
			var write_us := 0
			var close_us := 0
			var burst_frame := 0
			var after: Array[int] = []
			if mode == "burst":
				var t0 := Time.get_ticks_usec()
				for c: int in tiles:
					crew.work_cell(c, 0.0)
				write_us = Time.get_ticks_usec() - t0
				t0 = Time.get_ticks_usec()
				crew.prune_zones()
				close_us = Time.get_ticks_usec() - t0
				after = await _frames(SETTLE_FRAMES)
				burst_frame = write_us + close_us
			else:
				_frame_us.clear()
				for c: int in tiles:
					var t0 := Time.get_ticks_usec()
					crew.work_cell(c, 0.0)
					var w := Time.get_ticks_usec() - t0
					write_us += w
					burst_frame = maxi(burst_frame, w)
					after.append_array(await _frames(1))
				var t1 := Time.get_ticks_usec()
				crew.prune_zones()
				close_us = Time.get_ticks_usec() - t1
				after.append_array(await _frames(SETTLE_FRAMES))
			var obj1 := _objects()
			await get_tree().create_timer(3.0).timeout
			var obj2 := _objects()
			if obj2.y - obj0.y > 200:
				var census1 := _census()
				var grew: Array = []
				for key: String in census1:
					var d := int(census1[key]) - int(census0.get(key, 0))
					if d > 20:
						grew.append([d, key])
				grew.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
				_say("  nodes that appeared after this workload: %s" % [grew.slice(0, 8)])
			var st := _stat(after)
			_say("%dx%d %s%s: clean calls %d us (%d us per tile), patch close %d us, biggest single step %d us, following frames median %d / p95 %d / max %d us, signals cell_cleaned %d area_finished %d, objects +%d (nodes +%d), kept after 3 s +%d (nodes +%d)" % [
				wl[0], wl[1], mode, " near Lumi" if near else " away from Lumi", write_us, write_us / maxi(tiles.size(), 1), close_us, burst_frame,
				st.median, st.p95, st.max, heard[0], heard[1], obj1.x - obj0.x, obj1.y - obj0.y, obj2.x - obj0.x, obj2.y - obj0.y])
	# Each listener alone, on a tile that is already clean (their own guards apply).
	var probe_tile := -1
	for c: int in used:
		probe_tile = c
		break
	if probe_tile >= 0:
		var centre: Vector3 = crew.grid.centers[probe_tile] * crew.surface.radius
		var rows: Array = []
		for conn: Dictionary in EventBus.hex_cleaned.get_connections():
			var callable: Callable = conn["callable"]
			var t0 := Time.get_ticks_usec()
			for i: int in 20:
				callable.call(probe_tile, centre, BigNum.from_float(0.0))
			var us := (Time.get_ticks_usec() - t0) / 20
			var owner := callable.get_object()
			var label := "?"
			if owner != null and owner.get_script() != null:
				label = str((owner.get_script() as Script).resource_path).get_file()
			rows.append([us, "%s.%s" % [label, callable.get_method()]])
		rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
		var total := 0
		for r: Array in rows:
			total += int(r[0])
		_say("hex_cleaned listeners, us per call (sum %d): %s" % [total, rows.slice(0, 10)])
	var out := DevHooks.get_s("f093-out", "")
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f:
			f.store_string("\n".join(lines) + "\n")
	get_tree().quit(0)

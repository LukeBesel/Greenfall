extends Node
## [F093] The replay itself (see burst_probe.gd). Uses the crew's own path for a finished cell:
## SphereCrew.work_cell(cell, 0.0) writes the cell, hides its pieces and emits cell_worked and
## cell_cleaned; the game's listeners do the rest (pay, stats, EventBus.hex_cleaned and its
## listeners, the progress signal, toasts). SphereCrew.prune_zones() then closes the painted
## patches (area_finished), as the crew's tick does about once a second.

var patches_n: int = 4
var size_n: int = 4
var spread: int = 0
var near: bool = false
var mute: bool = false
var json_path: String = ""
var split: bool = false
var leftover: String = ""   # "wrap": time the leftover rule's check; "off": take the check away for the burst
var _lo_calls: int = 0
var _lo_us: int = 0
var _lo_orig: Callable
var _split_us: Dictionary = {"write": 0, "hide": 0, "refresh": 0, "worked": 0, "cleaned": 0}

var _crew: SphereCrew
var _frames: Array[int] = []      # wall us of each frame while recording
var _rec: bool = false
var _last: int = 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		var v: String = a.get_slice("=", 1)
		if a.begins_with("--burst-patches="):
			patches_n = int(v)
		elif a.begins_with("--burst-size="):
			size_n = int(v)
		elif a.begins_with("--burst-spread="):
			spread = int(v)
		elif a.begins_with("--burst-near="):
			near = v == "1"
		elif a.begins_with("--burst-mute="):
			mute = v == "1"
		elif a.begins_with("--burst-leftover="):
			leftover = v
		elif a.begins_with("--burst-split="):
			split = v == "1"
		elif a.begins_with("--burst-json="):
			json_path = v
	_run.call_deferred()


func _process(_d: float) -> void:
	var now: int = Time.get_ticks_usec()
	if _rec and _last > 0:
		_frames.append(now - _last)
	_last = now


func _record(n: int) -> Array[int]:
	_frames = []
	_last = 0
	_rec = true
	while _frames.size() < n:
		await get_tree().process_frame
	_rec = false
	return _frames.duplicate()


static func _stats(a: Array[int]) -> Dictionary:
	var s: Array[int] = a.duplicate()
	s.sort()
	var sum: int = 0
	for v: int in s:
		sum += v
	return {"n": s.size(), "median_us": s[s.size() / 2], "p95_us": s[int(s.size() * 0.95)], "max_us": s[-1], "sum_us": sum}


static func _mon() -> Dictionary:
	return {
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"static_kb": int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1024.0),
	}


static func _diff(a: Dictionary, b: Dictionary) -> Dictionary:
	var d: Dictionary = {}
	for k: String in a:
		d[k] = int(b[k]) - int(a[k])
	return d


## `patches_n` groups of `size_n` dirty land cells, each group joined edge to edge, no two groups
## touching, all within (near) or beyond (far) 60 m of Lumi. Same cells every run of a fresh game.
func _pick() -> Array:
	var grid: SphereGrid = _crew.grid
	var cells: SphereCells = _crew.cells
	var field: SphereField = _crew.field
	var lumi: Vector3 = _crew.focus.global_position if _crew.focus else field.hex_center(_crew.hub_cell)
	var pool: PackedInt32Array = grid.cells_around(_crew.hub_cell, 14)
	var taken: Dictionary = {}
	var out: Array = []
	for c0: int in pool:
		if out.size() >= patches_n:
			break
		var group: Array[int] = []
		var queue: Array[int] = [c0]
		var seen: Dictionary = {}
		while not queue.is_empty() and group.size() < size_n:
			var c: int = queue.pop_front()
			if seen.has(c):
				continue
			seen[c] = true
			var d: float = lumi.distance_to(field.hex_center(c))
			if taken.has(c) or not cells.is_dirty(c) or field.is_water(c) or field.hex_hub[c] != 0 \
					or (near and d >= 55.0) or (not near and d < 80.0):
				continue
			group.append(c)
			for nb: int in grid.neighbors(c):
				queue.append(nb)
		if group.size() < size_n:
			continue
		out.append(group)
		for c: int in group:  # and a ring round it, so patches do not join
			taken[c] = true
			for nb: int in grid.neighbors(c):
				taken[nb] = true
	return out


## SphereCrew.work_cell(c, 0.0) step for step, with a clock between the steps.
func _work_cell_split(c: int) -> void:
	var cells: SphereCells = _crew.cells
	var was_dirty: bool = cells.is_dirty(c) or _crew.water_dirty(c)
	var t: int = Time.get_ticks_usec()
	var held: Callable = _crew.field.leftover_check
	if leftover == "once":  # the candidate: pieces first, the rule once (systems/fable/f093/reduce_once.gd)
		_crew.field.leftover_check = func(_pid: int) -> bool: return true
	var gone: PackedInt32Array = SphereWork.write_cell(cells, _crew.field, c, 0.0)
	if leftover == "once":
		_crew.field.leftover_check = held
		if _crew.field._leftover_flip(c):
			_crew.field.sweep_cell(c)
			_crew.field.clear_junk_landmark(c)
	_crew._left.erase(c)
	var t2: int = Time.get_ticks_usec()
	_split_us["write"] += t2 - t
	var jv: Node = _crew.junk_view
	if jv != null and not gone.is_empty():
		for pid: int in gone:
			jv.call("hide_piece", pid)
		var t3: int = Time.get_ticks_usec()
		_split_us["hide"] += t3 - t2
		if jv.has_method("refresh_hex"):
			jv.call("refresh_hex", c)
		_split_us["refresh"] += Time.get_ticks_usec() - t3
	t = Time.get_ticks_usec()
	_crew.cell_worked.emit(c)
	t2 = Time.get_ticks_usec()
	_split_us["worked"] += t2 - t
	if was_dirty and not (cells.is_dirty(c) or _crew.water_dirty(c)):
		_crew.cell_cleaned.emit(c)
	_split_us["cleaned"] += Time.get_ticks_usec() - t2


func _lo_wrapped(pid: int) -> bool:
	var t: int = Time.get_ticks_usec()
	var r: bool = bool(_lo_orig.call(pid))
	_lo_us += Time.get_ticks_usec() - t
	_lo_calls += 1
	return r


func _label(c: Callable) -> String:
	var o: Object = c.get_object()
	var where: String = "?"
	if o != null:
		var s: Script = o.get_script()
		where = s.resource_path.trim_prefix("res://") if s != null else o.get_class()
	return "%s %s" % [where, c.get_method()]


func _run() -> void:
	_crew = SphereCrew.active
	if _crew == null:
		push_error("[f093] no crew on the loaded game")
		get_tree().quit(1)
		return
	var field: SphereField = _crew.field
	var groups: Array = _pick()
	if groups.size() < patches_n:
		push_error("[f093] found only %d of %d patches" % [groups.size(), patches_n])
		get_tree().quit(1)
		return
	var order: Array[int] = []
	for g: Array[int] in groups:
		for c: int in g:
			_crew.set_zone_cell("clean", c, true)
			order.append(c)
	var pieces: int = 0
	for c: int in order:
		pieces += field.hex_pieces[c].size() if c < field.hex_pieces.size() else 0
	print("[f093] %d patches of %d cells (%s Lumi), %d laid pieces on them, spread %d, mute %s" % [
		patches_n, size_n, "near" if near else "far from", pieces, spread, str(mute)])
	var res: Dictionary = {"patches": patches_n, "size": size_n, "spread": spread, "near": near, "mute": mute, "pieces": pieces}
	var base: Array[int] = await _record(120)
	res["before"] = _stats(base)
	# Listeners off for the burst when asked: the clean signals' own cost is then the difference.
	var sigs: Array = [[EventBus, &"hex_cleaned"], [EventBus, &"field_progress_changed"], [field, &"hex_became_clean"]]
	_lo_orig = field.leftover_check
	if leftover == "wrap" and _lo_orig.is_valid():
		field.leftover_check = _lo_wrapped
	elif leftover == "off":
		field.leftover_check = func(_pid: int) -> bool: return true  # every live piece counts as findable: the rule never fires
	var held: Array = []
	if mute:
		for s: Array in sigs:
			for conn: Dictionary in (s[0] as Object).get_signal_connection_list(s[1]):
				held.append([s[0], s[1], conn["callable"], int(conn["flags"])])
				(s[0] as Object).disconnect(s[1], conn["callable"])
	var m0: Dictionary = _mon()
	var burst_us: int = 0
	var worst_cell_us: int = 0
	_frames = []
	_last = 0
	_rec = true
	for i: int in order.size():
		var t: int = Time.get_ticks_usec()
		if split:
			_work_cell_split(order[i])
		else:
			_crew.work_cell(order[i], 0.0)
		var d: int = Time.get_ticks_usec() - t
		burst_us += d
		worst_cell_us = maxi(worst_cell_us, d)
		if spread > 0:
			for k: int in spread:
				await get_tree().process_frame
	field.leftover_check = _lo_orig
	if leftover == "wrap":
		res["leftover_calls"] = _lo_calls
		res["leftover_us"] = _lo_us
		print("[f093] leftover rule: its check ran %d times for %d pieces, %.1f ms" % [_lo_calls, pieces, _lo_us / 1000.0])
	var t1: int = Time.get_ticks_usec()
	var dropped: int = _crew.prune_zones()
	var prune_us: int = Time.get_ticks_usec() - t1
	var m1: Dictionary = _mon()
	while _frames.size() < 90 + order.size() * spread:
		await get_tree().process_frame
	_rec = false
	var after: Array[int] = _frames.duplicate()
	var m2: Dictionary = _mon()
	res["burst_us"] = burst_us
	res["worst_cell_us"] = worst_cell_us
	res["prune_us"] = prune_us
	res["dropped"] = dropped
	res["after"] = _stats(after)
	res["first_frames_us"] = after.slice(0, 12)
	res["alloc_in_burst"] = _diff(m0, m1)
	res["alloc_after_90_frames"] = _diff(m0, m2)
	var over: int = 0
	for v: int in after:
		over += maxi(0, v - int(res["before"]["median_us"]))
	res["extra_frame_us"] = over
	print("[f093] finishing the cells: %.1f ms in all, worst cell %.1f ms; closing the patches: %.1f ms (%d cells dropped)" % [
		burst_us / 1000.0, worst_cell_us / 1000.0, prune_us / 1000.0, dropped])
	print("[f093] frames before: median %.1f ms, p95 %.1f, max %.1f | after: median %.1f, p95 %.1f, max %.1f | first frames after: %s" % [
		res["before"]["median_us"] / 1000.0, res["before"]["p95_us"] / 1000.0, res["before"]["max_us"] / 1000.0,
		res["after"]["median_us"] / 1000.0, res["after"]["p95_us"] / 1000.0, res["after"]["max_us"] / 1000.0,
		str(after.slice(0, 8).map(func(v: int) -> int: return int(v / 1000.0)))])
	print("[f093] objects made in the burst: %s | still there 90 frames on: %s" % [str(res["alloc_in_burst"]), str(res["alloc_after_90_frames"])])
	var hc := HashingContext.new()
	hc.start(HashingContext.HASH_SHA256)
	for c: int in order:
		var alive: PackedByteArray = []
		for pid: int in field.hex_pieces[c]:
			alive.append(field.piece_alive[pid])
		hc.update(("%d|%d|%s|%s|%d|%s|" % [c, field.hex_clean[c], var_to_str(field.hex_left[c]), var_to_str(_crew.cells.junk[c]),
			_crew.cells.state[c], alive.hex_encode()]).to_utf8_buffer())
	hc.update(("%d|%s|%d" % [field.cleaned_count, str(GameState.currency("cubes")) if GameState.has_method("currency") else "",
		int(GameState.stats.hexes_cleaned)]).to_utf8_buffer())
	res["state_hash"] = hc.finish().hex_encode().left(16)
	print("[f093] state of the %d cells, the clean count and the hex stat after the burst: %s" % [order.size(), res["state_hash"]])
	if split:
		res["split_us"] = _split_us
		print("[f093] the same steps as work_cell, timed apart (ms): ledger write %.1f, hiding %d pieces %.1f, re-seating and mounds %.1f, cell_worked %.1f, cell_cleaned (pay, stats, listeners) %.1f" % [
			_split_us["write"] / 1000.0, pieces, _split_us["hide"] / 1000.0, _split_us["refresh"] / 1000.0,
			_split_us["worked"] / 1000.0, _split_us["cleaned"] / 1000.0])
	if mute:
		# The fan-out, one listener at a time, for the same cells (they have not seen them yet).
		var rows: Array = []
		for h: Array in held:
			var cb: Callable = h[2]
			var t: int = Time.get_ticks_usec()
			if h[1] == &"hex_became_clean":
				for c: int in order:
					cb.call(c)
			elif h[1] == &"hex_cleaned":
				for c: int in order:
					cb.call(c, field.hex_center(c), BigNum.zero())
			else:
				for c: int in order:
					cb.call(field.cleaned_count, field.junk_hex_count)
			rows.append([Time.get_ticks_usec() - t, str(h[1]), _label(cb)])
			(h[0] as Object).connect(h[1], cb, h[3])
		rows.sort()
		rows.reverse()
		var total: int = 0
		for r: Array in rows:
			total += int(r[0])
		print("[f093] %d listeners called for the %d cells: %.1f ms in all" % [rows.size(), order.size(), total / 1000.0])
		for r: Array in rows.slice(0, 14):
			print("[f093]   %6.2f ms  %-22s %s" % [r[0] / 1000.0, r[1], r[2]])
		res["listeners"] = rows
		res["listeners_us"] = total
		var tail: Array[int] = await _record(60)
		res["after_listeners"] = _stats(tail)
		print("[f093] frames after the listeners ran: median %.1f ms, max %.1f; first: %s" % [
			res["after_listeners"]["median_us"] / 1000.0, res["after_listeners"]["max_us"] / 1000.0,
			str(tail.slice(0, 8).map(func(v: int) -> int: return int(v / 1000.0)))])
	if json_path != "":
		var fa := FileAccess.open(json_path, FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify(res, "\t"))
	get_tree().quit()

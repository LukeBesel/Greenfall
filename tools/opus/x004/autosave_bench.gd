extends Node
## [X004] Based on tools/opus/o055/autosave_bench.gd (O055). Measures the autosave's main-thread
## pause with three save paths interleaved in ONE process on the same planet: mode 0 = base,
## 1 = O055 Patch A, 2 = X004 (garden built on the save thread). The modes need the bench-only
## toggle SaveManager.x004_bench_mode (see docs/opus/X004.md); on a build without it only the
## build's own path is measured (--x004-modes=0). Each mode's first save per level is checked
## byte for byte against base's save of the same frame (Garden.persist_sparse + to_dict).
## [O055] Autosave main-thread pause on a cleaned Verdance. Boots the real game (scenes/slice.tscn
## on the globe), cleans land cells with the production path (SphereField.materialize ->
## SliceOrbit.collect_piece per piece, which pays, flips, writes cells and grows gardens), lets the
## game run, then times the main-thread part of SaveManager.save_game(true, true) at each level.
## Run (headless, isolated XDG):
##   godot --headless --path . res://tools/opus/o055/autosave_bench.tscn -- --fresh --orbit \
##       --save-dir=o055bench --o055-levels=0,0.5,0.95 --o055-n=15 --o055-seed=55
## Prints "[o055] ..." lines; nothing else is written except the bench's own save folder.

const TAG := "[x004]"
var so: SliceOrbit
var _levels: PackedFloat32Array = PackedFloat32Array([0.0, 0.5, 0.95])
var _n: int = 15
var _lumi_cells: int = 0


func _ready() -> void:
	if not has_meta("runner"):  # the scene change frees the current scene: run from a root child
		var r := Node.new()
		r.set_script(get_script())
		r.set_meta("runner", true)
		r.name = "X004Runner"
		get_tree().root.add_child.call_deferred(r)
		return
	var lv: String = _arg("o055-levels", "")
	if lv != "":
		_levels = PackedFloat32Array(Array(lv.split(",")).map(func(s: String) -> float: return float(s)))
	_n = int(_arg("o055-n", "15"))
	seed(int(_arg("o055-seed", "55")))
	Loader.goto("res://scenes/slice.tscn")
	await _wait_loaded()
	await _run()
	get_tree().quit(0)


static func _arg(k: String, dflt: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return dflt


func _wait_loaded() -> void:
	var t0: int = Time.get_ticks_msec()
	while true:
		await get_tree().process_frame
		var sc: Node = get_tree().current_scene
		if sc != null and sc.get("orbit") != null and not bool(sc.get("building")) and not Loader.active:
			so = sc.get("orbit")
			if so.globe != null and so.globe.field != null:
				break
		if Time.get_ticks_msec() - t0 > 600000:
			push_error("load timeout")
			get_tree().quit(2)
	for i: int in 30:
		await get_tree().process_frame
	print("%s loaded in %d ms" % [TAG, Time.get_ticks_msec() - t0])


func _land_cells() -> PackedInt32Array:
	var f: SphereField = so.globe.field
	var out := PackedInt32Array()
	for c: int in f.hex_count():
		if f.hex_hub[c] == 0 and f.hex_water[c] == 0:
			out.append(c)
	return out


## Cleans land cells (nearest-first from Lumi, like a player) until `frac` of land is clean.
func _clean_to(frac: float) -> void:
	var f: SphereField = so.globe.field
	var land := _land_cells()
	var lumi: Vector3 = (so.w.get("patch") as Node3D).global_position
	var order: Array = Array(land)
	order.sort_custom(func(a: int, b: int) -> bool: return f.hex_center(a).distance_squared_to(lumi) < f.hex_center(b).distance_squared_to(lumi))
	var want: int = int(ceil(frac * land.size()))
	var clean: int = 0
	for c: int in land:
		clean += 1 if (f.hex_clean[c] == 1 or so.globe.cells.state[c] != 0) else 0
	var t0: int = Time.get_ticks_msec()
	var since_yield: int = 0
	var per: int = int(_arg("o055-per-frame", "40"))
	var tm: Array = [0, 0, 0, 0]  # materialize, collect, force, frames
	var done: int = 0
	for c: int in order:
		if clean >= want:
			break
		if f.hex_clean[c] == 1 or so.globe.cells.state[c] != 0:
			continue
		var t: int = _us()
		if _lumi_cells < int(_arg("o055-lumi", "200")):
			# Lumi's own path near the start: real pieces, real pickup, real pay.
			_lumi_cells += 1
			f.materialize(c)
			tm[0] += _us() - t
			t = _us()
			for pid: int in f.pieces_in(c):
				if f.piece_alive[pid] == 1:
					so.collect_piece(pid, true)
			tm[1] += _us() - t
			t = _us()
			if f.hex_clean[c] == 0 and f.force_clean(c):
				so.globe.write_cell(c)
				so.on_hex_clean(c, true)
			tm[2] += _us() - t
		else:
			# The crews' keeper path (planet/sites/base_keepers.gd): work the cell to nothing, pay quietly.
			so.crews.work_cell(c, 0.0)
			tm[0] += _us() - t
			t = _us()
			so.on_hex_clean(c, true, {})
			tm[2] += _us() - t
		if f.hex_clean[c] == 0 and so.globe.cells.state[c] != 0:
			pass
		if f.hex_clean[c] == 1 or so.globe.cells.state[c] != 0:
			clean += 1
		done += 1
		since_yield += 1
		if since_yield >= per:
			since_yield = 0
			t = _us()
			await get_tree().process_frame
			tm[3] += _us() - t
		if done % int(_arg("o055-every", "2000")) == 0:
			print("%s   ... %d cells: materialize/work %.0f ms, collect %.0f ms, force/pay %.0f ms, frames %.0f ms" % [TAG, done, tm[0] / 1000.0, tm[1] / 1000.0, tm[2] / 1000.0, tm[3] / 1000.0])
			tm = [0, 0, 0, 0]
	print("%s cleaned land %d / %d (%.1f%%) in %d ms" % [TAG, clean, land.size(), 100.0 * clean / land.size(), Time.get_ticks_msec() - t0])


static func _us() -> int:
	return Time.get_ticks_usec()


func _stats(a: Array) -> String:
	var s: Array = a.duplicate()
	s.sort()
	var med: float = s[s.size() / 2] if s.size() % 2 == 1 else 0.5 * (s[s.size() / 2 - 1] + s[s.size() / 2])
	return "med %.2f ms  p90 %.2f  max %.2f  min %.2f (n=%d)" % [med / 1000.0, s[int(0.9 * (s.size() - 1))] / 1000.0, s[-1] / 1000.0, s[0] / 1000.0, s.size()]


func _run() -> void:
	SaveManager.enabled = true
	for lv: float in _levels:
		await _clean_to(lv)
		for i: int in 120:  # let gardens, crews and sites react for ~2 s of frames
			await get_tree().process_frame
		await _measure(lv)


func _measure(lv: float) -> void:
	var modes: Array = Array(_arg("x004-modes", "0,1,2").split(",")).map(func(s: String) -> int: return int(s))
	var rows: Dictionary = {}
	var add := func(k: String, v: int) -> void:
		if not rows.has(k):
			rows[k] = []
		(rows[k] as Array).append(v)
	var gap: float = float(_arg("o055-gap", "0"))
	var checked: Dictionary = {}
	var gdn: Garden = so.w.get("garden")
	for i: int in _n * modes.size():
		var mode: int = modes[i % modes.size()]
		if "x004_bench_mode" in SaveManager:
			SaveManager.set("x004_bench_mode", mode)
		await get_tree().process_frame
		if gap > 0.0:  # play on between autosaves (gardens grow, crews work), at 20x
			Engine.time_scale = 20.0
			var until: int = Time.get_ticks_msec() + int(gap / 20.0 * 1000.0)
			while Time.get_ticks_msec() < until:
				await get_tree().process_frame
			Engine.time_scale = 1.0
		SaveManager.finish_write()
		var t: int = _us()
		SaveManager.save_game(true, true)
		add.call("m%d save_game main thread" % mode, _us() - t)
		var ref_bytes := PackedByteArray()
		var bloom_stat: int = int(GameState.stats.get("plants_bloomed", 0))
		var check_modes: String = _arg("x004-check-modes", "0,1,2")
		if not checked.has(mode) and str(mode) in check_modes.split(","):  # base's save of this same frame (nothing has run since)
			var su: float = GameState.saved_unix
			var keep: Variant = GameState.world.get("garden")
			GameState.world["garden"] = gdn.persist_sparse()
			var ref: Dictionary = GameState.to_dict()
			GameState.world["garden"] = keep
			ref["saved_unix"] = su
			CradleMode.CampaignParts.stamp(ref)
			ref_bytes = JSON.stringify(ref).to_utf8_buffer()
			ref = {}
		var tw: int = _us()
		while SaveManager._write_task >= 0 and not WorkerThreadPool.is_task_completed(SaveManager._write_task):
			OS.delay_usec(500)
		add.call("m%d (worker) whole background write" % mode, _us() - tw)
		t = _us()
		SaveManager.finish_write()  # what _process does on the frame the write lands
		add.call("m%d finish_write on landing (main)" % mode, _us() - t)
		print("%s sample level %.2f mode %d: main %.1f ms, worker %.1f ms, landing %.1f ms" % [TAG, lv, mode, rows["m%d save_game main thread" % mode][-1] / 1000.0, rows["m%d (worker) whole background write" % mode][-1] / 1000.0, rows["m%d finish_write on landing (main)" % mode][-1] / 1000.0])
		if not ref_bytes.is_empty():
			checked[mode] = true
			var f := FileAccess.open_compressed(SaveManager.slot_path(), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
			var bytes: PackedByteArray = f.get_buffer(f.get_length()) if f else PackedByteArray()
			f = null
			var same: bool = bytes == ref_bytes
			print("%s level %.2f mode %d: file %s base's save of the same frame (%d bytes vs %d), plants_bloomed %d" % [TAG, lv, mode, "BYTE-IDENTICAL to" if same else "DIFFERENT from", bytes.size(), ref_bytes.size(), bloom_stat])
	print("%s ==== level %.2f" % [TAG, lv])
	var keys: Array = rows.keys()
	keys.sort()
	for k: String in keys:
		print("%s   %-44s %s" % [TAG, k, _stats(rows[k])])

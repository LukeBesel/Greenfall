extends Node
## [X027] Based on X004's bench (tools/opus/x004, itself O055's). Interleaves, in ONE process on
## the same planet, SaveManager.x027_mode (bench-only toggle in the X027 disposable copy, see
## docs/opus/X027.md): 1 = X003 alone (packed garden encoded on the main thread), 2 = X004 alone
## (dict garden built on the save worker), 3 = X027 (packed garden encoded on the save worker).
## Times per-thread CPU (/proc/thread-self/schedstat) and wall for: the autosave's main-thread pause
## (save_game(true,true)), finish_write on landing, the worker's task (CPU measured inside it), sync
## save_game(true,false), read_dict; file size; and checks each mode's first file per level byte for
## byte against the synchronous save of the same frame in that mode's format.
## [O055] Autosave main-thread pause on a cleaned Verdance. Boots the real game (scenes/slice.tscn
## on the globe), cleans land cells with the production path (SphereField.materialize ->
## SliceOrbit.collect_piece per piece, which pays, flips, writes cells and grows gardens), lets the
## game run, then times the main-thread part of SaveManager.save_game(true, true) at each level.
## Run (headless, isolated XDG):
##   godot --headless --path . res://tools/opus/o055/autosave_bench.tscn -- --fresh --orbit \
##       --save-dir=o055bench --o055-levels=0,0.5,0.95 --o055-n=15 --o055-seed=55
## Prints "[o055] ..." lines; nothing else is written except the bench's own save folder.

const TAG := "[x027]"
var so: SliceOrbit
var _levels: PackedFloat32Array = PackedFloat32Array([0.0, 0.5, 0.95])
var _n: int = 15
var _lumi_cells: int = 0


func _ready() -> void:
	if not has_meta("runner"):  # the scene change frees the current scene: run from a root child
		var r := Node.new()
		r.set_script(get_script())
		r.set_meta("runner", true)
		r.name = "X027Runner"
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


static func _cpu() -> int:
	return SaveManager.x027_cpu_ns()


func _measure(lv: float) -> void:
	var modes: Array = Array(_arg("x027-modes", "1,2,3").split(",")).map(func(s: String) -> int: return int(s))
	var rows: Dictionary = {}
	var add := func(k: String, v: int) -> void:
		if not rows.has(k):
			rows[k] = []
		(rows[k] as Array).append(v)
	var gap: float = float(_arg("o055-gap", "0"))
	var checked: Dictionary = {}
	var sizes: Dictionary = {}
	var gdn: Garden = so.w.get("garden")
	for i: int in _n * modes.size():
		var mode: int = modes[i % modes.size()]
		SaveManager.x027_mode = mode
		await get_tree().process_frame
		if gap > 0.0:  # play on between autosaves (gardens grow, crews work), at 20x
			Engine.time_scale = 20.0
			var until: int = Time.get_ticks_msec() + int(gap / 20.0 * 1000.0)
			while Time.get_ticks_msec() < until:
				await get_tree().process_frame
			Engine.time_scale = 1.0
		SaveManager.finish_write()
		var c: int = _cpu()
		var t: int = _us()
		SaveManager.save_game(true, true)
		add.call("m%d autosave main CPU" % mode, (_cpu() - c) / 1000)
		add.call("m%d autosave main wall" % mode, _us() - t)
		var ref_bytes := PackedByteArray()
		var bloom_stat: int = int(GameState.stats.get("plants_bloomed", 0))
		if not checked.has(mode):  # the sync save of this same frame (nothing has run since), in this mode's format
			var su: float = GameState.saved_unix
			var keep: Variant = GameState.world.get("garden")
			GameState.world["garden"] = gdn.persist_sparse() if mode == 2 else gdn.persist_packed()
			var ref: Dictionary = GameState.to_dict()
			GameState.world["garden"] = keep
			ref["saved_unix"] = su
			CradleMode.CampaignParts.stamp(ref)
			ref_bytes = JSON.stringify(ref).to_utf8_buffer()
			ref = {}
		var tw: int = _us()
		while SaveManager._write_task >= 0 and not WorkerThreadPool.is_task_completed(SaveManager._write_task):
			OS.delay_usec(500)
		add.call("m%d worker wall (whole task)" % mode, _us() - tw)
		add.call("m%d worker CPU (whole task)" % mode, SaveManager.x027_worker_cpu_ns / 1000)
		c = _cpu()
		t = _us()
		SaveManager.finish_write()  # what _process does on the frame the write lands
		add.call("m%d landing finish_write main CPU" % mode, (_cpu() - c) / 1000)
		var path: String = SaveManager.slot_path()
		var fa := FileAccess.open(path, FileAccess.READ)
		sizes[mode] = fa.get_length() if fa else -1
		fa = null
		print("%s sample level %.2f mode %d: main CPU %.1f ms (wall %.1f), worker CPU %.1f ms, landing CPU %.1f ms, file %d B" % [TAG, lv, mode, rows["m%d autosave main CPU" % mode][-1] / 1000.0, rows["m%d autosave main wall" % mode][-1] / 1000.0, rows["m%d worker CPU (whole task)" % mode][-1] / 1000.0, rows["m%d landing finish_write main CPU" % mode][-1] / 1000.0, sizes[mode]])
		if not ref_bytes.is_empty():
			checked[mode] = true
			var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
			var bytes: PackedByteArray = f.get_buffer(f.get_length()) if f else PackedByteArray()
			f = null
			var same: bool = bytes == ref_bytes
			print("%s level %.2f mode %d: file %s the sync save of the same frame (%d bytes vs %d), plants_bloomed %d" % [TAG, lv, mode, "BYTE-IDENTICAL to" if same else "DIFFERENT from", bytes.size(), ref_bytes.size(), bloom_stat])
			bytes = PackedByteArray()
			ref_bytes = PackedByteArray()
			c = _cpu()
			var back: Dictionary = SaveManager.read_dict(path)
			add.call("m%d load read_dict CPU" % mode, (_cpu() - c) / 1000)
			var g0: Dictionary = (back.get("orbit", {}).get("hub_worlds", {}).get("0", {}) as Dictionary).get("garden", {})
			print("%s level %.2f mode %d: garden fmt %d, decoded planted cells %d" % [TAG, lv, mode, int(g0.get("fmt", 1)), Garden.decode_cells(g0).size()])
			back = {}
	# synchronous saves (quit, focus loss, travel): the whole save on the main thread
	for i: int in int(_arg("x027-sync", "3")):
		for m: int in modes:
			SaveManager.x027_mode = m
			await get_tree().process_frame
			var c: int = _cpu()
			SaveManager.save_game(true, false)
			add.call("m%d SYNC save_game(true,false) main CPU" % m, (_cpu() - c) / 1000)
	SaveManager.x027_mode = 3
	print("%s ==== level %.2f" % [TAG, lv])
	for m: int in sizes:
		print("%s   mode %d file %d B" % [TAG, m, sizes[m]])
	var keys: Array = rows.keys()
	keys.sort()
	for k: String in keys:
		print("%s   %-44s %s" % [TAG, k, _stats(rows[k])])

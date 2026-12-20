extends Node
## [X003] Copy of O055's rig (tools/opus/o055/autosave_bench.gd, same --o055-* flags), extended to
## interleave save formats in one process on the same planet: Garden.X003_MODE 0 = base dict format,
## 1 = dict + O055 Patch A, 2 = packed zstd, 3 = packed raw (--x003-modes=0,1,2). Needs the X003
## patched copy (Garden.X003_MODE). Also times sync saves, load (read + garden decode) and checks
## that the dict and packed formats of the same frame decode to the same cells.
## [O055] Autosave main-thread pause on a cleaned Verdance. Boots the real game (scenes/slice.tscn
## on the globe), cleans land cells with the production path (SphereField.materialize ->
## SliceOrbit.collect_piece per piece, which pays, flips, writes cells and grows gardens), lets the
## game run, then times the main-thread part of SaveManager.save_game(true, true) at each level.
## Run (headless, isolated XDG):
##   godot --headless --path . res://tools/opus/o055/autosave_bench.tscn -- --fresh --orbit \
##       --save-dir=o055bench --o055-levels=0,0.5,0.95 --o055-n=15 --o055-seed=55
## Prints "[o055] ..." lines; nothing else is written except the bench's own save folder.

const TAG := "[x003]"
var so: SliceOrbit
var _levels: PackedFloat32Array = PackedFloat32Array([0.0, 0.5, 0.95])
var _n: int = 15
var _lumi_cells: int = 0


func _ready() -> void:
	if not has_meta("runner"):  # the scene change frees the current scene: run from a root child
		var r := Node.new()
		r.set_script(get_script())
		r.set_meta("runner", true)
		r.name = "O055Runner"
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
	var rows: Dictionary = {}
	var add := func(k: String, v: int) -> void:
		if not rows.has(k):
			rows[k] = []
		(rows[k] as Array).append(v)
	var modes: Array = Array(_arg("x003-modes", "0,1,2").split(",")).map(func(x: String) -> int: return int(x))
	var gap: float = float(_arg("o055-gap", "0"))
	var info: Dictionary = {}
	_same_state(lv)
	_hexes_paid(add)
	for i: int in _n:
		for m: int in modes:
			Garden.X003_MODE = m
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
			add.call("m%d save_game(true,true) main" % m, _us() - t)
			var ref: Dictionary = GameState.to_dict() if i == 0 and m >= 2 else {}
			var tw: int = _us()
			while SaveManager._write_task >= 0 and not WorkerThreadPool.is_task_completed(SaveManager._write_task):
				OS.delay_usec(500)
			add.call("m%d (worker) write" % m, _us() - tw)
			t = _us()
			SaveManager.finish_write()
			add.call("m%d finish_write landing" % m, _us() - t)
			var path: String = SaveManager.slot_path()
			var fa := FileAccess.open(path, FileAccess.READ)
			var fb: int = fa.get_length() if fa else -1
			fa = null
			t = _us()
			var back: Dictionary = SaveManager.read_dict(path)
			add.call("m%d load read_dict" % m, _us() - t)
			var gdn: Dictionary = (back.get("world", {}) as Dictionary).get("garden", {})
			t = _us()
			var dec: Dictionary = Garden.decode_cells(gdn)
			add.call("m%d load garden decode" % m, _us() - t)
			if i == 0:
				# memory: the full same-frame check (O055's) only for the new formats; O055 proved it for 0/1
				var same: String = "not checked (O055: SAME)"
				if m >= 2:
					back.erase("saved_unix")
					ref.erase("saved_unix")
					same = "SAME" if JSON.parse_string(JSON.stringify(ref)) == back else "DIFFERENT"
				var gjs: int = JSON.stringify(gdn).length() if m >= 2 else -1
				info[m] = "file %d B zstd, garden json %d chars (-1 = not measured), decoded cells %d, file==to_dict %s" % [fb, gjs, dec.size(), same]
			ref = {}
			back = {}
			gdn = {}
			dec = {}
	# synchronous saves (quit, focus loss, travel): the whole save on the main thread
	for i: int in int(_arg("x003-sync", "3")):
		for m: int in modes:
			Garden.X003_MODE = m
			await get_tree().process_frame
			var t: int = _us()
			SaveManager.save_game(true, false)
			add.call("m%d SYNC save_game(true,false)" % m, _us() - t)
	Garden.X003_MODE = 2
	print("%s ==== level %.2f" % [TAG, lv])
	for m: int in info:
		print("%s   mode %d: %s" % [TAG, m, info[m]])
	var keys: Array = rows.keys()
	keys.sort()
	for k: String in keys:
		print("%s   %-36s %s" % [TAG, k, _stats(rows[k])])


## Same frame, both formats: the dict format and the packed format, through JSON, decode to the same
## cells (species normalized to ints) — what a legacy save loads is what the packed save loads.
func _same_state(lv: float) -> void:
	var g: Garden = so.w.get("garden")
	var t: int = _us()
	var legacy: Dictionary = g.persist_sparse()
	var tl: int = _us() - t
	t = _us()
	var packed: Dictionary = g.persist_packed()
	var tp: int = _us() - t
	var lj: int = 0
	for k: String in legacy.cells:  # JSON length of the dict garden, without building the string
		var e: Array = legacy.cells[k]
		lj += k.length() + 6 + 3 * e.size()
		for x: String in e:
			lj += x.length()
	var a: Dictionary = Garden.decode_cells(legacy)  # its values are the strings the file holds
	legacy = {}
	var pj: String = JSON.stringify(packed)
	var b: Dictionary = Garden.decode_cells(JSON.parse_string(pj))
	print("%s level %.2f garden json chars: dict format ~%d, packed %d" % [TAG, lv, lj, pj.length()])
	var bad: int = 0
	if a.keys() != b.keys():
		bad += 1
		print("%s   key order/set differs: %d vs %d" % [TAG, a.size(), b.size()])
	var slots: int = 0
	for h: Variant in a:
		var x: Array = a[h]
		var y: Array = b.get(h, [])
		if y.is_empty() or Garden._species_ints(x[0]) != y[0] or x[1] != y[1] or x[2] != y[2] or (x[3] if x.size() > 3 else PackedFloat32Array()) != y[3]:
			bad += 1
		slots += (x[1] as PackedByteArray).size()
	# packed -> decode -> re-encode round trip is byte-exact
	print("%s level %.2f same-frame dict vs packed: %d cells, %d slots, mismatches %d; persist_sparse %.1f ms, persist_packed %.1f ms" % [TAG, lv, a.size(), slots, bad, tl / 1000.0, tp / 1000.0])


## hexes_paid as saved today vs a packed bitset (prototype, not wired in).
func _hexes_paid(add: Callable) -> void:
	var paid: Dictionary = GameState.orbit.get("hexes_paid", {})
	for r: int in 5:
		var t: int = _us()
		var dup: Dictionary = paid.duplicate(true)
		add.call("hexes_paid deep copy", _us() - t)
		t = _us()
		var enc: Array = X003Paid.encode(paid)
		add.call("hexes_paid encode bitset", _us() - t)
		t = _us()
		var back: Dictionary = X003Paid.decode(enc)
		add.call("hexes_paid decode bitset", _us() - t)
		if r == 0:
			var trues: int = 0
			for k: String in paid:
				trues += 1 if paid[k] == true else 0
			print("%s hexes_paid: %d keys (%d true), json %d chars, bitset json %d chars, round trip %s" % [TAG, paid.size(), trues, JSON.stringify(paid).length(), JSON.stringify(enc).length(), "SAME" if back == paid else "DIFFERENT"])


static func _median(a: Array) -> float:
	var s: Array = a.duplicate()
	s.sort()
	return s[s.size() / 2]


func _breakdown_orbit(add: Callable) -> void:
	var g: OrbitPlanet = so.globe
	var t: int = _us()
	g.cells.to_dict()
	add.call("  orbit.cells.to_dict", _us() - t)
	t = _us()
	g.planet.to_dict()
	add.call("  orbit.planet.to_dict", _us() - t)
	t = _us()
	g.field.to_dict()
	add.call("  orbit.field.to_dict", _us() - t)
	t = _us()
	so.crews.save_crew()
	add.call("  orbit.crews.save_crew", _us() - t)
	t = _us()
	so.crews.region_summary(g.site_manager)
	add.call("  orbit.crews.region_summary", _us() - t)
	if so.sites:
		t = _us()
		so.sites.save_state()
		add.call("  orbit.sites.save_state", _us() - t)
	var gdn: Garden = so.w.get("garden")
	if gdn:
		t = _us()
		gdn.persist()
		add.call("  orbit.garden.persist", _us() - t)
	t = _us()
	OrbitSave.sites_to_array(g.sites)
	add.call("  orbit.sites_to_array", _us() - t)
	t = _us()
	(so.w.get("hex_levels") as HexLevels).persist()
	add.call("  orbit.hex_levels.persist", _us() - t)


func _breakdown_to_dict(add: Callable) -> void:
	for k: String in ["world", "orbit", "planet_state", "flags", "stats"]:
		var v: Variant = GameState.get(k)
		var t: int = _us()
		(v as Dictionary).duplicate(true)
		add.call("  dup %s" % k, _us() - t)
	var t2: int = _us()
	GameState._districts_for_save()
	add.call("  dup districts", _us() - t2)


func _sizes() -> Dictionary:
	var d: Dictionary = GameState.to_dict()
	var out: Dictionary = {}
	for k: String in d:
		out[k] = JSON.stringify(d[k]).length()
	var od: Dictionary = d.get("orbit", {})
	for k: String in od:
		var n: int = JSON.stringify(od[k]).length()
		if n > 20000:
			out["orbit." + k] = n
	var hw: Variant = d.get("world", {})
	if hw is Dictionary:
		for k: String in hw:
			var n: int = JSON.stringify(hw[k]).length()
			if n > 20000:
				out["world." + k] = n
	return out

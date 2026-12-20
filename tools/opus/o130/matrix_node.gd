extends Node
## [O130] A paid Bot Bay order, mid-build, across a return flight whose load falls back.
## Same machinery as tools/opus/o129/matrix_node.gd (itself built on O012's matrix): every version
## of each file is kept and every main/.tmp/.bak layout is loaded with a fresh-launch Continue.
## The seed places a paid Bay order on Verdance exactly as SphereFleet.start_order records it
## (flags.bay_orders_verdance[key] = {type, paid, left}; GameState.settle_order(paid)), 20 s into
## its 60 s assembly, flies to Ochre and back. The question per layout: is the order and its
## payment either both kept or both undone (never Parts lost, never paid twice)?
## Original O129 header:
## [O129] Valid .tmp and older .bak copies side by side, with divergent planet inventories.
## Built on tools/opus/o012/matrix_node.gd (O011/O012 worker): same real two-planet seed
## (Verdance v1 -> Ochre o1, o2 -> Verdance v2, v3) and the same fresh-launch Continue.
##
## What is new: every version each file ever had during the seed is kept (in write order). For
## each component (profile, slot_0, slot_1) and each layout
##   main: missing | the latest | an older version
##   .tmp: any valid version (newer OR older than the .bak)
##   .bak: any valid version
## it rebuilds the folder, does a title Continue, saves, Continues again and flies to the other
## planet. Each row records which version was loaded, the newest version that was on disk for
## that file, Parts, world count and whether the other planet is still reachable.
## Run: godot --headless --path . -s res://tools/opus/o130/matrix.gd -- --save-dir=o130 --o130-out=F

const LaunchScene := preload("res://tools/opus/o130/launch_scene.gd")
const FILES := ["profile.save", "slot_0.save"]
const ORDER := {"type": "scoopie", "paid": {"cubes": 150.0, "parts": 30.0}, "left": 40.0}

var _args: Dictionary = {}
var _latest: Dictionary = {}  # file name -> bytes at the end of the seed (incl. .bak)
var _versions: Dictionary = {}  # main file name -> Array of {tag, bytes} in write order (distinct)


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o130-"):
			_args[a.get_slice("=", 0).trim_prefix("--o130-")] = a.get_slice("=", 1) if "=" in a else "1"
	_run.call_deferred()


func _snap(tag: String) -> void:
	var dir := SaveManager.save_dir()
	for nm: String in FILES:
		var p := dir.path_join(nm)
		if not FileAccess.file_exists(p):
			continue
		var b := FileAccess.get_file_as_bytes(p)
		var vs: Array = _versions.get(nm, [])
		if vs.is_empty() or (vs[-1]["bytes"] as PackedByteArray) != b:
			vs.append({"tag": tag, "bytes": b})
		_versions[nm] = vs


func _run() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not CradleMode.persist:
		push_error("[o130] persist is off: pass --save-dir")
		get_tree().quit(3)
		return
	Loader.set_process(false)
	for nm: String in DirAccess.get_files_at(SaveManager.save_dir()):
		DirAccess.remove_absolute(SaveManager.save_dir().path_join(nm))
	_relaunch()
	var seeded := await _seed()
	if seeded != 0:
		push_error("[o130] seed failed at step %d" % seeded)
		get_tree().quit(10)
		return
	var dir := SaveManager.save_dir()
	for nm: String in DirAccess.get_files_at(dir):
		_latest[nm] = FileAccess.get_file_as_bytes(dir.path_join(nm))
	var vinfo := {}
	for nm: String in _versions:
		vinfo[nm] = (_versions[nm] as Array).map(func(v: Dictionary) -> Dictionary: return _describe(nm, v))
	print("[o130] versions: ", JSON.stringify(vinfo))
	var rows: Array = [{"ref": true, "versions": vinfo, "case": _case({})}]
	for nm: String in FILES:
		var n: int = (_versions[nm] as Array).size()
		for main: int in range(-1, n):  # -1 = missing; else a version index
			for t: int in n:
				for b: int in range(-1, n):  # -1 = no .bak
					if t == main or (b >= 0 and b == t):
						continue
					if main >= 0 and main != n - 1 and t < main:
						continue  # an old main plus a still older .tmp: never written that way
					rows.append({"file": nm, "main": main, "tmp": t, "bak": b, "case": _case({nm: [main, t, b]})})
	var f := FileAccess.open(str(_args.get("out", "/tmp/o130.json")), FileAccess.WRITE)
	f.store_string(JSON.stringify(rows))
	f = null
	print("[o130] %d cases written" % rows.size())
	get_tree().quit(0)


func _describe(nm: String, v: Dictionary) -> Dictionary:
	var p := "user://o130_probe.tmpfile"
	var fw := FileAccess.open(p, FileAccess.WRITE)
	fw.store_buffer(v["bytes"])
	fw = null
	var d := SaveManager.read_dict(ProjectSettings.globalize_path(p))
	var out := {"tag": v["tag"]}
	if nm.begins_with("slot_"):
		out.merge({"order": (d.get("flags", {}).get("bay_orders_verdance", {}) as Dictionary).has("0"),
			"cubes": _num(d.get("currencies", {}).get("cubes")), "parts": _num(d.get("currencies", {}).get("parts")),
			"marker": d.get("orbit", {}).get("o130_marker"), "rev": int(d.get(CradleMode.CampaignParts.KEY, {}).get("rev", 0))})
	else:
		var r: Dictionary = d.get(CradleMode.CampaignParts.KEY, {})
		out.merge({"current": int(d.get("current", -1)), "worlds": (d.get("worlds", []) as Array).size(),
			"rev": int(r.get("rev", 0)), "parts": _num(r.get("amount"))})
	return out


## layout: main file name -> [main version or -1, tmp version, bak version or -1]; others as at the end.
func _restore(layout: Dictionary) -> void:
	var dir := SaveManager.save_dir()
	for nm: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(nm))
	for nm: String in _latest:
		var base := nm.trim_suffix(".bak")
		if layout.has(base):
			continue
		FileAccess.open(dir.path_join(nm), FileAccess.WRITE).store_buffer(_latest[nm])
	for nm: String in layout:
		var l: Array = layout[nm]
		var vs: Array = _versions[nm]
		if int(l[0]) >= 0:
			FileAccess.open(dir.path_join(nm), FileAccess.WRITE).store_buffer(vs[int(l[0])]["bytes"])
		FileAccess.open(dir.path_join(nm + ".tmp"), FileAccess.WRITE).store_buffer(vs[int(l[1])]["bytes"])
		if int(l[2]) >= 0:
			FileAccess.open(dir.path_join(nm + ".bak"), FileAccess.WRITE).store_buffer(vs[int(l[2])]["bytes"])


func _case(layout: Dictionary) -> Dictionary:
	_restore(layout)
	var first := _continue()
	first["profile_rev"] = int(CradleMode.CampaignParts.receipt(CradleMode.profile).get("rev", 0)) if CradleMode.profile else 0
	var second := {}
	if first["ok"]:
		SaveManager.save_game(false)
		second = _continue()
		var other := 1 if Homeward.current_planet() == 0 else 0
		var sc := LaunchScene.new()
		sc.launching = true
		get_tree().root.add_child(sc)
		get_tree().current_scene = sc
		var flew := Homeward.travel_to_planet(other, null)
		get_tree().current_scene = null
		sc.free()
		second["flew_to_other"] = flew
		second["other_after_flight"] = _ledger(flew)
	return {"first": first, "second": second, "files_after": Array(DirAccess.get_files_at(SaveManager.save_dir()))}


func _relaunch() -> void:
	CradleMode.profile = {}
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	GameState.new_game()


func _ledger(ok: bool) -> Dictionary:
	return {"ok": ok, "planet": Homeward.current_planet(), "slot": SaveManager.slot,
		"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float(),
		"carry": float((GameState.flags.get("whole_carry", {}) as Dictionary).get("parts", 0.0)),
		"worlds": CradleMode.worlds().size(), "current": CradleMode.current_index(),
		"marker": GameState.orbit.get("o130_marker"),
		"order": (GameState.flags.get("bay_orders_verdance", {}) as Dictionary).get("0", {})}


func _continue() -> Dictionary:
	_relaunch()
	var saved := CradleMode.read_continue_save()
	var ok := not saved.is_empty() and SaveManager.load_game()
	return _ledger(ok)


static func _num(v: Variant) -> float:
	return BigNum.from_serialized(v).to_float() if v != null else 0.0


## Verdance (pad save, marker v1) -> Ochre (arrival, marker o1; pad save o2) ->
## Verdance (arrival v2; one more save v3). Every file then has a distinct backup.
func _seed() -> int:
	_snap("start")
	GameState.new_game()
	GameState.add_currency("cubes", BigNum.from_float(1000.0))
	GameState.add_currency("parts", BigNum.from_float(37.25))
	GameState.orbit["o130_marker"] = "v1"
	if not SaveManager.save_game(false):
		return 1
	_snap("v1")
	# The paid order, as SphereFleet.start_order records it; 20 s of the 60 s assembly done.
	var orders: Dictionary = GameState.flags.get("bay_orders_verdance", {})
	orders["0"] = ORDER.duplicate(true)
	GameState.flags["bay_orders_verdance"] = orders
	if not GameState.settle_order(ORDER.paid):
		return 30
	if not SaveManager.save_game(false):
		return 31
	_snap("order")
	if await _fly(1) != 0:
		return 2
	_snap("fly1")
	GameState.orbit["o130_marker"] = "o1"
	GameState.add_currency("cubes", BigNum.from_float(5.0))
	if not SaveManager.save_game(false):
		return 3
	_snap("o1")
	GameState.orbit["o130_marker"] = "o2"
	GameState.add_currency("cubes", BigNum.from_float(7.0))
	GameState.spend("parts", BigNum.from_float(100.0))
	if not SaveManager.save_game(false):
		return 4
	_snap("o2")
	if await _fly(0) != 0:
		return 5
	_snap("fly0")
	GameState.orbit["o130_marker"] = "v2"
	GameState.add_currency("cubes", BigNum.from_float(3.0))
	if not SaveManager.save_game(false):
		return 6
	_snap("v2")
	GameState.orbit["o130_marker"] = "v3"
	GameState.add_currency("cubes", BigNum.from_float(2.0))
	GameState.add_currency("parts", BigNum.from_float(1.5))
	if not SaveManager.save_game(false):
		return 7
	_snap("v3")
	return 0


func _fly(k: int) -> int:
	var sc := LaunchScene.new()
	sc.launching = true
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	GameState.flags["arrived_from_rocket"] = true
	if not Homeward.travel_to_planet(k, get_tree()):
		return 20
	await get_tree().process_frame
	Loader.active = false
	get_tree().current_scene = null
	sc.queue_free()
	await get_tree().process_frame
	OrbitSites.prepare_arrival()
	return 0 if SaveManager.save_game(false) else 21

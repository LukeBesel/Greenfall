extends Node
## O122 driver (loaded by scan_matrix.gd once the autoloads exist). Builds O012's two-planet
## profile with the production calls (seed copied from tools/opus/o012/matrix_node.gd), then for
## the pristine folder and every O012 damage case (6 components x 6 kinds, singly and in pairs:
## 576 cases) puts the pristine folder back, damages it, relaunches the profile like a title
## does, and runs RecoveryCandidates.scan with the live profile and cold from disk. Each scan is
## wrapped in SHA-256 + size + mtime of every file, has_save for slots 0..11, the live profile,
## GameState and Economy. One JSON row per case.
## Run: godot --headless --path . -s res://tools/opus/o122/scan_matrix.gd -- --save-dir=o122 --o122-out=F

const LaunchScene := preload("res://tools/opus/o122/launch_scene.gd")
const RC := preload("res://systems/opus/o122/recovery_candidates.gd")
const COMPONENTS := ["profile.save", "profile.save.bak", "slot_0.save", "slot_0.save.bak", "slot_1.save", "slot_1.save.bak"]
const KINDS := ["missing", "zero", "half", "garbage", "shape", "empty"]

var _args: Dictionary = {}
var _pristine: Dictionary = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o122-"):
			_args[a.get_slice("=", 0).trim_prefix("--o122-")] = a.get_slice("=", 1) if "=" in a else "1"
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not CradleMode.persist:
		push_error("[o122] persist is off: pass --save-dir")
		get_tree().quit(3)
		return
	Loader.set_process(false)
	for nm: String in DirAccess.get_files_at(SaveManager.save_dir()):
		DirAccess.remove_absolute(SaveManager.save_dir().path_join(nm))
	_relaunch()
	var seeded := await _seed()
	if seeded != 0:
		push_error("[o122] seed failed at step %d" % seeded)
		get_tree().quit(10)
		return
	var dir := SaveManager.save_dir()
	for nm: String in DirAccess.get_files_at(dir):
		_pristine[nm] = FileAccess.get_file_as_bytes(dir.path_join(nm))
	print("[o122] pristine files: ", _pristine.keys())
	var t0 := Time.get_ticks_msec()
	var rows: Array = [_case([], [])]
	for i: int in COMPONENTS.size():
		for k: String in KINDS:
			rows.append(_case([COMPONENTS[i]], [k]))
	for i: int in COMPONENTS.size():
		for j: int in range(i + 1, COMPONENTS.size()):
			for k1: String in KINDS:
				for k2: String in KINDS:
					rows.append(_case([COMPONENTS[i], COMPONENTS[j]], [k1, k2]))
	var f := FileAccess.open(str(_args.get("out", "/tmp/o122.json")), FileAccess.WRITE)
	f.store_string(JSON.stringify(rows))
	f = null
	print("[o122] %d cases written in %d ms" % [rows.size(), Time.get_ticks_msec() - t0])
	get_tree().quit(0)


func _snapshot() -> Dictionary:
	var dir := SaveManager.save_dir()
	var files := {}
	for nm: String in DirAccess.get_files_at(dir):
		var p := dir.path_join(nm)
		files[nm] = [FileAccess.get_sha256(p), FileAccess.get_file_as_bytes(p).size(), FileAccess.get_modified_time(p)]
	var has := []
	for s: int in 12:
		has.append(SaveManager.has_save(s))
	return {"files": files, "has": has, "profile": var_to_str(CradleMode.profile),
		"game": var_to_str([GameState.currencies, GameState.upgrades, GameState.flags, GameState.stats]),
		"economy": var_to_str([Economy.planet, Economy.parts])}


func _case(dmg: Array, kinds: Array) -> Dictionary:
	_restore(dmg, kinds)
	_relaunch()
	var before := _snapshot()
	var live := RC.scan(SaveManager.save_dir(), CradleMode.profile)
	var cold := RC.scan(SaveManager.save_dir())
	var after := _snapshot()
	var changed: Array = []
	for k: String in before:
		if var_to_str(before[k]) != var_to_str(after[k]):
			changed.append(k)
	var cands: Array = []
	for c: Dictionary in live["candidates"]:
		cands.append({"slot": c["slot"], "kind": c["kind"], "status": c["status"], "planet": c["planet"], "score": c["score"],
			"best": c.get("best_copy", ""), "reasons": c["reasons"]})
	return {"damage": dmg, "kinds": kinds, "listed": live["listed"], "candidates": cands, "planets": live["planets"],
		"live_eq_cold": var_to_str(live["candidates"]) == var_to_str(cold["candidates"]), "changed": changed,
		"has_save": before["has"]}


func _restore(dmg: Array, kinds: Array) -> void:
	var dir := SaveManager.save_dir()
	for nm: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(nm))
	for nm: String in _pristine:
		var f := FileAccess.open(dir.path_join(nm), FileAccess.WRITE)
		f.store_buffer(_pristine[nm])
	for i: int in dmg.size():
		var p := dir.path_join(str(dmg[i]))
		var src: PackedByteArray = _pristine.get(dmg[i], PackedByteArray())
		match str(kinds[i]):
			"missing":
				DirAccess.remove_absolute(p)
			"zero":
				FileAccess.open(p, FileAccess.WRITE)
			"half":
				FileAccess.open(p, FileAccess.WRITE).store_buffer(src.slice(0, src.size() / 2))
			"garbage":
				var g := PackedByteArray()
				var rng := RandomNumberGenerator.new()
				rng.seed = 12 + i
				for b: int in maxi(src.size(), 64):
					g.append(rng.randi() & 255)
				FileAccess.open(p, FileAccess.WRITE).store_buffer(g)
			"shape":  # reads as JSON, wrong types (a save's flags as text, a profile's worlds as a number)
				SaveManager.write_dict(p, {"version": 7, "flags": "oops", "currencies": [], "worlds": 3, "current": "x"})
				DirAccess.remove_absolute(p + ".bak")  # write_dict rotated: keep the pristine backup instead
				if _pristine.has(str(dmg[i]) + ".bak") and not (str(dmg[i]) + ".bak") in dmg:
					FileAccess.open(p + ".bak", FileAccess.WRITE).store_buffer(_pristine[str(dmg[i]) + ".bak"])
			"empty":  # a valid compressed {}
				SaveManager.write_dict(p, {})
				DirAccess.remove_absolute(p + ".bak")
				if _pristine.has(str(dmg[i]) + ".bak") and not (str(dmg[i]) + ".bak") in dmg:
					FileAccess.open(p + ".bak", FileAccess.WRITE).store_buffer(_pristine[str(dmg[i]) + ".bak"])


func _relaunch() -> void:
	CradleMode.profile = {}
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	GameState.new_game()


static func _num(v: Variant) -> float:
	return BigNum.from_serialized(v).to_float() if v != null else 0.0


## Verdance (pad save, marker v1) -> Ochre (arrival, marker o1; pad save o2) ->
## Verdance (arrival v2; one more save v3). Every file then has a distinct backup.
func _seed() -> int:
	GameState.new_game()
	GameState.add_currency("cubes", BigNum.from_float(1000.0))
	GameState.add_currency("parts", BigNum.from_float(37.25))
	GameState.orbit["o122_marker"] = "v1"
	if not SaveManager.save_game(false):
		return 1
	if await _fly(1) != 0:
		return 2
	GameState.orbit["o122_marker"] = "o1"
	GameState.add_currency("cubes", BigNum.from_float(5.0))
	if not SaveManager.save_game(false):
		return 3
	GameState.orbit["o122_marker"] = "o2"
	GameState.add_currency("cubes", BigNum.from_float(7.0))
	GameState.spend("parts", BigNum.from_float(100.0))
	if not SaveManager.save_game(false):
		return 4
	if await _fly(0) != 0:
		return 5
	GameState.orbit["o122_marker"] = "v2"
	GameState.add_currency("cubes", BigNum.from_float(3.0))
	if not SaveManager.save_game(false):
		return 6
	GameState.orbit["o122_marker"] = "v3"
	GameState.add_currency("cubes", BigNum.from_float(2.0))
	GameState.add_currency("parts", BigNum.from_float(1.5))
	if not SaveManager.save_game(false):
		return 7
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

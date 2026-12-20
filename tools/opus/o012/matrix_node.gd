extends Node
## O012 driver (loaded by matrix.gd once the autoloads exist). One process:
## 1. builds a two-planet profile with real trips (Verdance -> Ochre -> Verdance),
##    so every component has a distinct main and backup copy;
## 2. for every component alone and every pair, under every damage kind, puts the
##    pristine folder back, damages it, then does a title Continue exactly like a
##    fresh launch (profile reload, read_continue_save, load_game);
## 3. plays on (one save, Continue again) and reads every other world's preview;
## 4. writes one JSON row per case to --o012-out.
## Run: godot --headless --path . -s res://tools/opus/o012/matrix.gd -- --save-dir=o012 --o012-out=F
## Always with a private XDG_DATA_HOME.

const LaunchScene := preload("res://tools/opus/o012/launch_scene.gd")
const COMPONENTS := ["profile.save", "profile.save.bak", "slot_0.save", "slot_0.save.bak", "slot_1.save", "slot_1.save.bak"]
const KINDS := ["missing", "zero", "half", "garbage", "shape", "empty"]

var _args: Dictionary = {}
var _pristine: Dictionary = {}  # file name -> bytes


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o012-"):
			_args[a.get_slice("=", 0).trim_prefix("--o012-")] = a.get_slice("=", 1) if "=" in a else "1"
	_run.call_deferred()


func _run() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not CradleMode.persist:
		push_error("[o012] persist is off: pass --save-dir")
		get_tree().quit(3)
		return
	Loader.set_process(false)
	# Start from an empty profile folder every run.
	for nm: String in DirAccess.get_files_at(SaveManager.save_dir()):
		DirAccess.remove_absolute(SaveManager.save_dir().path_join(nm))
	_relaunch()
	var seeded := await _seed()
	if seeded != 0:
		push_error("[o012] seed failed at step %d" % seeded)
		get_tree().quit(10)
		return
	var dir := SaveManager.save_dir()
	for nm: String in DirAccess.get_files_at(dir):
		_pristine[nm] = FileAccess.get_file_as_bytes(dir.path_join(nm))
	print("[o012] pristine files: ", _pristine.keys())
	var rows: Array = []
	var ref := _case([], [])
	ref["copies"] = _copies()
	rows.append(ref)
	var only := str(_args.get("only", ""))
	for i: int in COMPONENTS.size():
		for k: String in KINDS:
			rows.append(_case([COMPONENTS[i]], [k]))
	if only != "single":
		for i: int in COMPONENTS.size():
			for j: int in range(i + 1, COMPONENTS.size()):
				for k1: String in KINDS:
					for k2: String in KINDS:
						rows.append(_case([COMPONENTS[i], COMPONENTS[j]], [k1, k2]))
	var f := FileAccess.open(str(_args.get("out", "/tmp/o012.json")), FileAccess.WRITE)
	f.store_string(JSON.stringify(rows))
	f = null
	print("[o012] %d cases written" % rows.size())
	get_tree().quit(0)


## What each pristine copy holds: planet slot -> cubes / parts / receipt rev.
func _copies() -> Dictionary:
	var out := {}
	for nm: String in _pristine:
		var p := SaveManager.save_dir().path_join(nm)
		var d := SaveManager.read_dict(p)
		if nm.begins_with("slot_"):
			out[nm] = {"cubes": _num(d.get("currencies", {}).get("cubes")), "parts": _num(d.get("currencies", {}).get("parts")),
				"rev": int(d.get(CradleMode.CampaignParts.KEY, {}).get("rev", 0)), "planet": str(d.get("orbit", {}).get("planet_id", "?"))}
		else:
			var r: Dictionary = d.get(CradleMode.CampaignParts.KEY, {})
			out[nm] = {"current": int(d.get("current", -1)), "worlds": (d.get("worlds", []) as Array).size(),
				"rev": int(r.get("rev", 0)), "parts": _num(r.get("amount"))}
	return out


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


func _ledger(ok: bool) -> Dictionary:
	return {"ok": ok, "planet": Homeward.current_planet(), "slot": SaveManager.slot,
		"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float(),
		"carry": float((GameState.flags.get("whole_carry", {}) as Dictionary).get("parts", 0.0)),
		"worlds": CradleMode.worlds().size(), "current": CradleMode.current_index(),
		"marker": GameState.orbit.get("o012_marker")}


func _continue() -> Dictionary:
	_relaunch()
	var saved := CradleMode.read_continue_save()
	var ok := not saved.is_empty() and SaveManager.load_game()
	return _ledger(ok)


func _case(dmg: Array, kinds: Array) -> Dictionary:
	_restore(dmg, kinds)
	var first := _continue()
	var others := {}
	for w: Dictionary in CradleMode.worlds():
		var s := int(w.get("slot", -1))
		if s != SaveManager.slot:
			var d := SaveManager.read_world(SaveManager.slot_path(s))
			others[str(s)] = null if d.is_empty() else {"cubes": _num(d.get("currencies", {}).get("cubes")), "marker": d.get("orbit", {}).get("o012_marker")}
	var second := {}
	if first["ok"]:
		SaveManager.save_game(false)
		second = _continue()
		# and travel to the other planet and back to prove it is still reachable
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
	var files := Array(DirAccess.get_files_at(SaveManager.save_dir()))
	return {"damage": dmg, "kinds": kinds, "first": first, "others": others, "second": second, "files_after": files}


static func _num(v: Variant) -> float:
	return BigNum.from_serialized(v).to_float() if v != null else 0.0


## Verdance (pad save, marker v1) -> Ochre (arrival, marker o1; pad save o2) ->
## Verdance (arrival v2; one more save v3). Every file then has a distinct backup.
func _seed() -> int:
	GameState.new_game()
	GameState.add_currency("cubes", BigNum.from_float(1000.0))
	GameState.add_currency("parts", BigNum.from_float(37.25))
	GameState.orbit["o012_marker"] = "v1"
	if not SaveManager.save_game(false):
		return 1
	if await _fly(1) != 0:
		return 2
	GameState.orbit["o012_marker"] = "o1"
	GameState.add_currency("cubes", BigNum.from_float(5.0))
	if not SaveManager.save_game(false):
		return 3
	GameState.orbit["o012_marker"] = "o2"
	GameState.add_currency("cubes", BigNum.from_float(7.0))
	GameState.spend("parts", BigNum.from_float(100.0))
	if not SaveManager.save_game(false):
		return 4
	if await _fly(0) != 0:
		return 5
	GameState.orbit["o012_marker"] = "v2"
	GameState.add_currency("cubes", BigNum.from_float(3.0))
	if not SaveManager.save_game(false):
		return 6
	GameState.orbit["o012_marker"] = "v3"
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

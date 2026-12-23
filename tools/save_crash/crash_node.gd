extends Node
## Save crash driver (loaded by crash.gd once the autoloads exist; from O011's). tools/save_crash/run.py
## runs it three times: "seed" builds one save folder per case, "act" does the writes with crashfs.c
## copying the folder before every single file change, "check" starts from each copy and says what is left.
## Cases: A first flight Verdance -> Ochre, B back, C second visit, S autosave, F three saves within
## seconds, N New Game over an old game, D profile deleted, P profile picked, M old files moved into
## profile 1, X settings.

const LaunchScene := preload("res://tools/save_crash/launch_scene.gd")

var _args: Dictionary = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o011-"):
			_args[a.get_slice("=", 0).trim_prefix("--o011-")] = a.get_slice("=", 1) if "=" in a else "1"
	_run.call_deferred()


func _arg(k: String, d: String = "") -> String:
	return str(_args.get(k, d))


func _run() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not CradleMode.persist:
		push_error("[save_crash] persist is off: pass --save-dir")
		get_tree().quit(3)
		return
	Loader.set_process(false)
	SaveManager.enabled = true
	SaveManager._timer = -1e9  # no autosave of its own
	var code := 0
	match _arg("phase"):
		"seed":
			for scn: String in _arg("scn").split(","):
				_point("seed" + scn)
				code = maxi(code, await _seed(scn))
		"act":
			for scn: String in _arg("scn").split(","):
				_point("seed" + scn)
				_boot()
				print("[save_crash] act %s -> %d" % [scn, await _act(scn)])
				SaveManager.finish_write()
		"full":  # the disk refuses everything from file change K on; then it has room again, or the game dies
			for line: String in FileAccess.get_file_as_string(_arg("list")).split("\n", false):
				var w := line.split(" ")  # folder, case, K, enospc|eacces, room again?
				_point(w[0])
				_boot()
				var mark := SaveManager.root_dir().path_join("reset_ops")
				FileAccess.open(mark, FileAccess.WRITE).close()
				DirAccess.remove_absolute(mark)
				OS.set_environment("O011_FAIL_FROM", w[2])
				OS.set_environment("O011_FAIL", w[3])
				var rc := await _act(w[1])
				SaveManager.finish_write()
				var told := SaveManager.write_failed
				OS.set_environment("O011_FAIL", "")
				var again := w[4] == "1" and SaveManager.save_game(false)
				print("[save_crash] full %s rc=%d told=%s again=%s failed=%s" % [line, rc, told, again, SaveManager.write_failed])
		"cut":  # every write is cut in half (O011_FAIL=enospc from 1): how many were called whole?
			var said := 0
			for i: int in 400:
				var d := {"n": i, "a": "x%d" % (i * 7919)}
				for k: int in (i % 40) * (1 + (i >> 5)):  # up to some 13 KB, as profile.save, then a small world
					d["k%d" % k] = hash(k * i)
				said += int(SaveManager.write_dict(SaveManager.root_dir().path_join("cut.save"), d))
			print("[save_crash] cut writes taken for whole: %d of 400" % said)
		"check":
			var out := {}
			for line: String in FileAccess.get_file_as_string(_arg("list")).split("\n", false):
				var scn: String = line.get_slice(" ", 1)
				_point(line.get_slice(" ", 0))
				out[line.get_slice(" ", 0)] = await _check(scn)
			var f := FileAccess.open(_arg("out"), FileAccess.WRITE)
			f.store_string(JSON.stringify(out, "", true))
			f.close()
	get_tree().quit(code)


func _point(dir: String) -> void:
	SaveManager.finish_write()
	SaveManager.dev_dir = dir
	SaveManager.profile_slot = 1
	SaveManager.slot = 0
	SaveManager.write_failed = false
	CradleMode.profile = {}
	Settings.settings_path = SaveManager.root_dir().path_join("settings.cfg")
	GameState.new_game()


## What a start of the game does before the title shows.
func _boot() -> void:
	SaveManager.migrate_to_profiles(SaveManager.root_dir())
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.boot()


## The writes under test, on the state the seed left on disk.
func _act(scn: String) -> int:
	match scn:
		"A", "B", "C":
			_continue()
			return await _xfer(_target(scn))
		"S":  # the autosave
			_continue()
			_cubes(2000.0)
			SaveManager.save_game(true, true)
			SaveManager.finish_write()
		"F":  # focus loss, pause, quit within seconds
			_continue()
			for n: float in [2000.0, 3000.0, 4000.0]:
				_cubes(n)
				SaveManager.save_game()
				await get_tree().create_timer(1.1).timeout
		"N":  # New Game over an old game, and its first save
			_continue()
			if not ProfilePicker.start_new_game("Zed"):
				return 1
			_cubes(5.0)
			SaveManager.save_game()
		"D":  # profile 2 deleted while 1 is the current one
			_continue()
			SaveManager.delete_profile(2)
		"P":  # another profile picked
			SaveManager.set_profile(2)
			CradleMode.reload_for_profile()
			_continue()
			_cubes(2000.0)
			SaveManager.save_game()
		"M":  # the start itself moved the old files
			_continue()
			SaveManager.save_game()
		"X":  # settings, changed three times
			Settings.load_settings()
			for v: float in [0.31, 0.32, 0.33]:
				Settings.master_volume = v
				Settings.save_settings()
	return 0


func _cubes(n: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(n)


## A start after the crash: what Continue shows, and for a trip what the trip ends with.
func _check(scn: String) -> Dictionary:
	_boot()
	var out := {"choice": SaveManager.profile_slot, "played": []}
	for n: int in range(1, 4):
		(out["played"] as Array).append(ProfileSlots.played(n))
	if scn == "X":
		Settings.master_volume = 0.99
		Settings.fov = 61.0
		Settings.load_settings()
		out["master"] = Settings.master_volume
		out["fov"] = Settings.fov
		return out
	out["go"] = _continue()
	out["cont"] = _ledger()
	if scn in ["A", "B", "C"] and out["go"]:
		if Homeward.current_planet() != _target(scn):
			_pad_save()
			out["xfer"] = await _xfer(_target(scn))
			_boot()
			GameState.new_game()
			_continue()
		out["settle"] = _ledger()
	return out


static func _target(scn: String) -> int:
	return 0 if scn == "B" else 1


## Title Continue in a fresh process: CradleBoot already loaded the profile.
func _continue() -> bool:
	var saved := CradleMode.read_continue_save()
	if saved.is_empty():
		return false
	return SaveManager.load_game()


## The rocket pad checkpoint (orbit_sites._begin_launch): a full save before launching.
func _pad_save() -> bool:
	return SaveManager.save_game(false)


func _seed(scn: String) -> int:
	if scn == "X":
		DirAccess.make_dir_recursive_absolute(SaveManager.save_dir())
		Settings.master_volume = 0.3
		Settings.fov = 72.0
		Settings.save_settings()
		return 0
	if scn in ["D", "P"]:  # two played profiles
		SaveManager.set_profile(1)
		_boot()
		if await _seed("C") != 0:
			return 15
		SaveManager.set_profile(2)
		CradleMode.reload_for_profile()
		if await _seed("A") != 0:
			return 16
		SaveManager.set_profile(1)
		return 0
	if scn in ["S", "F", "N", "M"]:
		if await _seed("C") != 0:
			return 17
		if scn == "M":  # as before profiles: everything directly in the root
			for nm: String in DirAccess.get_files_at(SaveManager.save_dir()):
				DirAccess.rename_absolute(SaveManager.save_dir().path_join(nm), SaveManager.root_dir().path_join(nm))
			DirAccess.remove_absolute(SaveManager.root_dir().path_join(SaveManager.PROFILES_CFG))
		return 0
	DirAccess.make_dir_recursive_absolute(SaveManager.save_dir())
	CradleMode.boot()
	GameState.new_game()
	GameState.add_currency("cubes", BigNum.from_float(1234.0))
	GameState.add_currency("parts", BigNum.from_float(37.25))
	GameState.upgrades["lift_strength"] = 2
	GameState.flags["rocket_tier"] = 2
	GameState.flags["patch_cargo"] = {"o011": "cargo-1"}
	GameState.orbit["o011_crew"] = ["scoopie#1", "haulbug#2"]
	if not _pad_save():
		return 10
	CradleMode.save_profile()  # the story beats before the first flight write it many times
	if scn == "A":
		return 0
	# B and C: fly to Ochre for real first (no faults), spend and earn there.
	if await _xfer(1) != 0:
		return 11
	GameState.spend("parts", BigNum.from_float(100.0))
	GameState.add_currency("cubes", BigNum.from_float(55.5))
	GameState.add_currency("parts", BigNum.from_float(0.5))
	GameState.orbit["o011_crew"] = ["ochre-scoopie#7"]
	if not _pad_save():
		return 12
	if scn == "B":
		return 0
	if await _xfer(0) != 0:
		return 13
	GameState.add_currency("cubes", BigNum.from_float(10.0))
	if not _pad_save():
		return 14
	return 0


## Homeward.travel_to_planet as the rocket calls it: the old scene is still
## current and launching (its pad save is the consistent checkpoint), then the
## loading screen hands over and the arrival writes the first checkpoint.
func _xfer(k: int) -> int:
	var sc := LaunchScene.new()
	sc.launching = true
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	GameState.flags["arrived_from_rocket"] = true
	if not Homeward.travel_to_planet(k, get_tree()):
		return 20
	print("[o011] travelled to %d slot %d" % [k, SaveManager.slot])
	await get_tree().process_frame  # the deferred Loader.goto runs; its loading would build the globe
	Loader.active = false
	get_tree().current_scene = null
	sc.queue_free()
	await get_tree().process_frame
	# Arrival (slice_orbit + orbit_sites.prepare_arrival), then its first save.
	OrbitSites.prepare_arrival()
	if not SaveManager.save_game(false):
		return 21
	print("[o011] arrival checkpoint written")
	return 0


func _num(v: Variant) -> float:
	return BigNum.from_serialized(v).to_float() if v != null else 0.0


func _ledger() -> Dictionary:
	var led := {}
	led["slot"] = SaveManager.slot
	led["planet"] = Homeward.current_planet()
	led["cubes"] = GameState.get_currency("cubes").to_float()
	led["parts"] = GameState.get_currency("parts").to_float()
	led["carry"] = float((GameState.flags.get("whole_carry", {}) as Dictionary).get("parts", 0.0))
	led["cargo"] = GameState.flags.get("patch_cargo")
	led["crew"] = GameState.orbit.get("o011_crew")
	led["kit_robots"] = (GameState.flags.get("late_start_robots", []) as Array).size()
	led["lift"] = int(GameState.upgrades.get("lift_strength", 0))
	led["rocket_tier"] = int(GameState.flags.get("rocket_tier", 0))
	led["flights"] = float(GameState.stats.get("planet_flights", 0.0))
	var p := CradleMode.profile
	var worlds := []
	for w: Dictionary in CradleMode.worlds():
		worlds.append({"planet": str(w.get("planet", "verdance")), "slot": int(w.get("slot", -1))})
	led["worlds"] = worlds
	led["current"] = CradleMode.current_index()
	led["receipt"] = p.get(CradleMode.CampaignParts.KEY, {})
	led["travel_upgrades"] = p.get("travel_upgrades", {})
	led["profile_rocket_tier"] = int(p.get("homeward", {}).get("rocket_tier", 1))
	var slots := {}
	for w: Dictionary in CradleMode.worlds():
		var s := int(w.get("slot", -1))
		var d := SaveManager.read_world(SaveManager.slot_path(s))
		if d.is_empty():
			slots[str(s)] = null
			continue
		slots[str(s)] = {"cubes": _num(d.get("currencies", {}).get("cubes")),
			"parts": _num(d.get("currencies", {}).get("parts")),
			"crew": d.get("orbit", {}).get("o011_crew"), "cargo": d.get("flags", {}).get("patch_cargo"),
			"flights": float(d.get("stats", {}).get("planet_flights", 0.0)),
			"rev": int(d.get(CradleMode.CampaignParts.KEY, {}).get("rev", 0))}
	led["slots"] = slots
	return led

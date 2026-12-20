extends Node
## [O126] Based on tools/opus/o011/xfer_node.gd (O011 worker, branch opus/O011-6762a034), with:
## - seed plants a preexisting broken archive (--o126-archive-slot=N: <slot N>.save.broken made of the
##   first half of the Verdance pad save, as a damaged file load_game moved aside earlier would be);
## - the ledger lists every file in the save folder with its SHA-1, so the archive can be followed.
## Original header:
## O011 driver (loaded by xfer.gd once the autoloads exist): one step of a planet transfer per process, so an LD_PRELOAD shim
## (tools/opus/o011/crashfs.c) can kill the process before any file write,
## rename or delete under the save folder. tools/opus/o011/run.py drives it.
##
## Phases (user args after --):
##   --o126-phase=seed --o126-scn=A|B|C   build the departure state and its pad save
##   --o126-phase=xfer --o126-scn=A|B|C   the real Homeward.travel_to_planet with a
##                                         launching scene, then the arrival checkpoint
##   --o126-phase=continue --o126-out=F   a fresh boot's title Continue, ledger to F
##   --o126-phase=settle --o126-scn=X --o126-out=F   Continue, finish the trip if the
##                                         crash rolled it back, Continue again, ledger
## Always run with --save-dir=NAME (persist on) and a private XDG_DATA_HOME.
##
## Scenarios: A first flight Verdance -> Ochre (new world record),
## B return Ochre -> Verdance (existing slot), C second visit Verdance -> Ochre.

const LaunchScene := preload("res://tools/opus/o126/launch_scene.gd")

var _args: Dictionary = {}


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o126-"):
			_args[a.get_slice("=", 0).trim_prefix("--o126-")] = a.get_slice("=", 1) if "=" in a else "1"
	_run.call_deferred()


func _arg(k: String, d: String = "") -> String:
	return str(_args.get(k, d))


func _run() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not CradleMode.persist:
		push_error("[o126] persist is off: pass --save-dir")
		get_tree().quit(3)
		return
	Loader.set_process(false)
	var phase := _arg("phase")
	var scn := _arg("scn", "A")
	var code := 0
	match phase:
		"seed":
			code = await _seed(scn)
		"xfer":
			code = await _xfer(_target(scn))
		"continue":
			code = 0 if _continue() else 4
			_dump(_arg("out"))
		"settle":
			if not _continue():
				# Nothing to continue: the title would start a new game. Report as is.
				_dump(_arg("out"))
				get_tree().quit(5)
				return
			if Homeward.current_planet() != _target(scn):
				_pad_save()
				code = await _xfer(_target(scn))
				CradleMode.reload_for_profile()
				GameState.new_game()
				if not _continue():
					code = 6
			_dump(_arg("out"))
		"trip2":
			# [O126] The second flight of the chain: Continue as a player would, then fly on. If
			# the first flight rolled back, that is the same trip again; if it committed, the
			# return flight. The shim may kill this process at any mutation.
			if not _continue():
				_dump(_arg("out"))
				get_tree().quit(5)
				return
			var to := 1 if Homeward.current_planet() != 1 else 0
			print("[o126] trip2 from %d to %d" % [Homeward.current_planet(), to])
			_pad_save()
			code = await _xfer(to)
		"final":
			# [O126] Continue; if the second flight rolled back, fly it again; Continue again.
			var fin := int(_arg("final", "1"))
			if not _continue():
				_dump(_arg("out"))
				get_tree().quit(5)
				return
			if Homeward.current_planet() != fin:
				_pad_save()
				code = await _xfer(fin)
				CradleMode.reload_for_profile()
				GameState.new_game()
				if not _continue():
					code = 6
			_dump(_arg("out"))
		_:
			code = 2
	get_tree().quit(code)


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
	GameState.new_game()
	GameState.add_currency("cubes", BigNum.from_float(1234.0))
	GameState.add_currency("parts", BigNum.from_float(37.25))
	GameState.upgrades["lift_strength"] = 2
	GameState.flags["rocket_tier"] = 2
	GameState.flags["patch_cargo"] = {"o011": "cargo-1"}
	GameState.orbit["o011_crew"] = ["scoopie#1", "haulbug#2"]
	if not _pad_save():
		return 10
	var arch := int(_arg("archive-slot", "-1"))
	if arch >= 0:
		var whole := FileAccess.get_file_as_bytes(SaveManager.slot_path(0))
		var f := FileAccess.open(SaveManager.slot_path(arch) + SaveManager.BROKEN_EXT, FileAccess.WRITE)
		f.store_buffer(whole.slice(0, whole.size() / 2))
		f.close()
		print("[o126] planted %s (%d bytes)" % [(SaveManager.slot_path(arch) + SaveManager.BROKEN_EXT).get_file(), whole.size() / 2])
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
	print("[o126] travelled to %d slot %d" % [k, SaveManager.slot])
	await get_tree().process_frame  # the deferred Loader.goto runs; its loading would build the globe
	Loader.active = false
	get_tree().current_scene = null
	sc.queue_free()
	await get_tree().process_frame
	# Arrival (slice_orbit + orbit_sites.prepare_arrival), then its first save.
	OrbitSites.prepare_arrival()
	if not SaveManager.save_game(false):
		return 21
	print("[o126] arrival checkpoint written")
	return 0


func _num(v: Variant) -> float:
	return BigNum.from_serialized(v).to_float() if v != null else 0.0


func _dump(out: String) -> void:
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
	var dir := SaveManager.slot_path(0).get_base_dir()
	var fl := {}
	for nm: String in DirAccess.get_files_at(dir):
		fl[nm] = FileAccess.get_sha256(dir.path_join(nm)).left(16)
	led["files"] = fl
	var txt := JSON.stringify(led, "  ", true)
	print("[o126] ledger ", JSON.stringify(led))
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string(txt)

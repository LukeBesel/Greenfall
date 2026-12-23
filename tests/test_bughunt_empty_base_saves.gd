extends GutTest
## Bases that start with nothing standing (PR 186), on the real world through real saves: an unbuilt
## bin is still its free marked spot after Continue, a bin saved in the frame it was built stands,
## and a save from before the player built the bins keeps every one it had.
## Everything is in a scratch save folder (SaveManager.dev_dir), never the player's.

const DIR: String = "res://tests/fixtures/old_saves/"

var _keep: Array
var _args: Dictionary
var _state: Dictionary
var _world: Node3D


func before_all() -> void:
	_args = DevHooks.args.duplicate()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override]
	_state = GameState.to_dict()


func before_each() -> void:
	DevHooks.args["orbit"] = "1"
	DevHooks.args["no-intro"] = "1"
	DevHooks.args.erase("fresh")
	SaveManager.dev_dir = "empty_base_test"
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	SaveManager.damage_notice = ""
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()


func after_each() -> void:
	await _close()
	SaveManager.enabled = false
	_wipe(SaveManager.root_dir())
	SaveManager.damage_notice = ""


func after_all() -> void:
	DevHooks.args = _args
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	GameState.from_dict(_state)
	SteamService.detach()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _open() -> void:
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or _world.get("planet") == null) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	for i: int in 10:
		await get_tree().physics_frame


func _close() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_world = null
	get_tree().paused = false


func _money(id: String) -> float:
	return GameState.get_currency(id).to_float()


func _robots() -> Array:
	var out: Array = []
	var so: SliceOrbit = _world.get("orbit")
	for u: Dictionary in so.crews.crew.robots():
		out.append("%s %s t%d" % [u["name"], u["type"], int(u["tier"])])
	out.sort()
	return out


func _put(name: String) -> Dictionary:
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(DIR + name)
	assert_gt(bytes.size(), 0, "fixture %s" % name)
	var f := FileAccess.open(SaveManager.slot_path(), FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	return SaveManager.read_dict(SaveManager.slot_path())


func test_the_oldest_flat_saves_keep_their_bin() -> void:
	await _keeps_its_bin("v1_flat_m0.save")
	await _close()
	GameState.new_game()
	await _keeps_its_bin("v3_flat_two_bases.save")


func _keeps_its_bin(name: String) -> void:
	_put(name)
	await _open()
	_assert_bin(true, name)


func _again() -> void:
	assert_true(SaveManager.save_game())
	await _continue()


func _continue() -> void:
	await _close()
	SaveManager.enabled = false
	GameState.new_game()
	SaveManager.enabled = true
	await _open()


func _assert_bin(on: bool, label: String) -> void:
	var dep: Depot = _world.get("depot")
	assert_eq(Camp.bin_ok(), on, "%s: the bin is recorded" % label)
	assert_eq(dep.standing, on, "%s: the bin stands" % label)
	var ia: Interactables = _world.get("interactables")
	assert_eq(ia.prompt(dep.global_position) == tr("E   Build the trash bin"), not on, "%s: E at the spot" % label)


func test_an_unbuilt_bin_waits_through_continue_and_a_built_one_stands() -> void:
	await _open()
	_assert_bin(false, "a new game")
	await _again()
	_assert_bin(false, "left before it was built")
	var money: float = _money("cubes")
	var ia: Interactables = _world.get("interactables")
	assert_true(ia.try_use((_world.get("depot") as Depot).global_position), "E builds it")
	assert_true(SaveManager.save_game(), "saved in the same frame")
	await _continue()
	_assert_bin(true, "saved in the frame it was built")
	assert_eq(_money("cubes"), money, "for free")


## A globe save with robots, made into one from just before PR 186: base 7 half built, 9 woken with
## its Bot Bay, 8 never seen.
func test_a_globe_save_from_before_keeps_every_bin() -> void:
	var raw: Dictionary = _put("v6_globe_planting.save")
	var orbit: Dictionary = raw["orbit"]
	orbit.erase(FarYard.BINS_KEPT)
	orbit["hub_plan"] = {"7": {"seen": true, "base": 0, "yard": {"bench": true}},
		"9": {"seen": true, "woken": true, "base": 0, "yard": {"bench": true, "locker": true}}}
	(raw["world"].get_or_add("camp", {}) as Dictionary).erase("bin")
	assert_true(SaveManager.write_dict(SaveManager.slot_path(), raw))
	await _open()
	var robots: Array = _robots()
	assert_gt(robots.size(), 0)
	var money: float = _money("cubes")
	for pass_: String in ["loaded", "again"]:
		_assert_bin(true, pass_)
		assert_true(FarYard.is_built(7, "bin") and FarYard.is_built(7, "bench"), "%s: base 7 keeps its machines" % pass_)
		assert_true(FarYard.is_built(9, "bin") and FarYard.is_built(9, "locker"), "%s: a woken base keeps its Locker" % pass_)
		assert_false(FarYard.is_built(8, "bin"), "%s: an unseen base starts empty" % pass_)
		assert_eq(_robots(), robots, "%s: robots" % pass_)
		assert_gte(_money("cubes"), money - 0.5, "%s: nothing charged" % pass_)
		var purpose: HubPurpose = (_world.get("orbit") as SliceOrbit).sites.purpose
		assert_ne(str(purpose.current_step(7).get("id", "")), "bin", "%s: base 7 doesn't go back to the bin" % pass_)
		assert_eq(purpose.current_step(9), {}, "%s: base 9 is done" % pass_)
		assert_eq(str(purpose.current_step(8).get("id", "")), "bin", "%s: base 8 starts with its bin" % pass_)
		if pass_ == "loaded":
			HubPlan.state(8)["seen"] = true  # landed there and left before building
			await _again()
	var far: FarYard = FarYard.of(_world)
	assert_true(far.build(8, "bin"))
	assert_false(far.build(8, "bin"), "not twice")
	await _again()
	assert_true(FarYard.is_built(8, "bin"), "the late bin is kept")
	assert_false(FarYard.is_built(8, "bench"), "and brings nothing with it")

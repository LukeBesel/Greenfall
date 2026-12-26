extends GutTest
## Anvil's small surprises (planet/planets/anvil/fun/) in the real world: a new game on Anvil, three bases
## one after the other with every part played as a player would, then save, quit and Continue at the
## third. A script error anywhere on the way fails it. Everything is in a scratch save folder.
## Slow (some minutes): run it on its own.

const FunPlay := preload("res://planet/planets/anvil/fun/fun_play.gd")
const HOME: int = 0
const CRANE: int = 1  # Coilworks: machines_a, asleep until Lumi wakes it
const TURNTABLE: int = 17  # Roundhouse End: machines_b
const WAIT_MS: int = 300000

var _keep: Array
var _args: Dictionary
var _state: Dictionary
var _world: Node3D


func before_all() -> void:
	_args = DevHooks.args.duplicate()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override, PlanetCfg.current]
	_state = GameState.to_dict()
	SaveManager.dev_dir = "anvil_fun_run"
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	GameState.new_game()
	for k: String in ["fresh", "orbit", "no-intro", "hop-skip"]:
		DevHooks.args[k] = "1"
	DevHooks.args["planet-start"] = "anvil"
	DevHooks.args["orbit-planet"] = "anvil"
	DevHooks.args["rocket-tier"] = str(RocketTiers.max_tier())
	CradleMode.boot()


func after_all() -> void:
	await _close()
	SaveManager.enabled = false
	_wipe(SaveManager.root_dir())
	DevHooks.args = _args
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	PlanetCfg.use_planet(_keep[7])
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


func _until(done: Callable, ms: int = WAIT_MS) -> bool:
	var end: int = Time.get_ticks_msec() + ms
	while not done.call():
		if Time.get_ticks_msec() > end:
			return false
		await get_tree().process_frame
	return true


func _open() -> AnvilFun:
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	assert_true(await _until(func() -> bool: return AnvilFun.of(_world) != null and AnvilFun.of(_world).purpose != null), "Anvil has its small surprises")
	var lesson: Tutorial = _world.get("tutorial") as Tutorial
	if lesson and not lesson.done():
		lesson.skip()
	return AnvilFun.of(_world)


func _close() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_world = null
	get_tree().paused = false


func _play(fun: AnvilFun, part: String, i: int) -> void:
	gut.p("%s at base %d" % [part, i])
	var bad: Array[String] = await (fun.parts[part] as FunPart).play_through(i, func(_name: String) -> void: pass)
	assert_eq(bad, [] as Array[String], "%s at base %d" % [part, i])


func _fly(fun: AnvilFun, i: int) -> void:
	assert_true(await fun.purpose.sites.hop_to(i), "flown to base %d" % i)
	assert_true(await _until(func() -> bool: return fun.site == i), "base %d stands" % i)
	await wait_seconds(2.0)


func test_three_bases_then_save_quit_and_continue() -> void:
	var fun: AnvilFun = await _open()
	assert_eq(fun.parts.keys(), AnvilFun.PARTS, "only the parts that are in the game")
	assert_true(await _until(func() -> bool: return fun.site == HOME), "Cinder Gate stands")
	await wait_seconds(2.0)

	await _play(fun, "clock", HOME)
	FunPlay._clean(fun, HOME, 0.4)
	await wait_seconds(1.0)
	await _play(fun, "counter", HOME)
	await _play(fun, "awards", HOME)

	await _fly(fun, CRANE)
	FunPlay._clean(fun, CRANE, 0.2)
	assert_false(is_instance_valid(fun.parts["clock"].get("_clock")), "a base that sleeps has no clock yet")
	assert_false(is_instance_valid(fun.parts["machines_a"].get("_stand")), "and nothing to play with")
	await _play(fun, "machines_a", CRANE)
	assert_true(fun.awake(CRANE), "woken at its console")
	await _play(fun, "clock", CRANE)
	await _play(fun, "counter", CRANE)

	await _fly(fun, TURNTABLE)
	FunPlay._clean(fun, TURNTABLE, 0.5)
	await _play(fun, "machines_b", TURNTABLE)
	await _play(fun, "clock", TURNTABLE)
	await _play(fun, "counter", TURNTABLE)

	var before: Dictionary = AnvilFun.state("clock").duplicate(true)
	assert_eq((before["stamps"] as Array).size(), 3, "three stamps on the card")
	assert_eq((AnvilFun.state("counter")["read"] as Dictionary).size(), 3, "three sheets read")
	var winner: String = str(AnvilFun.state("awards")["now"]["name"])
	var pulls: int = int(AnvilFun.state("machines_a")[str(CRANE)])
	var turns: int = int((AnvilFun.state("machines_b")[str(TURNTABLE)] as Dictionary)["n"])
	var spots: int = AnvilFun.state("spots").size()
	assert_gt(pulls, 0)
	assert_gt(turns, 0)
	assert_true(SaveManager.save_game(), "saved")
	await _close()

	SaveManager.enabled = false
	GameState.new_game()
	assert_false(GameState.flags.has(AnvilFun.FLAG), "nothing is left in memory")
	SaveManager.enabled = true
	for k: String in ["fresh", "planet-start", "orbit-planet"]:
		DevHooks.args.erase(k)
	fun = await _open()
	assert_true(await _until(func() -> bool: return fun.site == TURNTABLE), "Continue at Roundhouse End")
	await wait_seconds(6.0)
	assert_eq((AnvilFun.state("clock")["stamps"] as Array).size(), 3, "the card came back")
	assert_eq((AnvilFun.state("counter")["read"] as Dictionary).size(), 3, "and the sheets")
	assert_eq(str(AnvilFun.state("awards")["now"]["name"]), winner, "and the robot of the shift")
	assert_eq(int(AnvilFun.state("machines_a")[str(CRANE)]), pulls)
	assert_eq(int((AnvilFun.state("machines_b")[str(TURNTABLE)] as Dictionary)["n"]), turns)
	assert_eq(AnvilFun.state("spots").size(), spots, "everything keeps its place")
	assert_true(await _until(func() -> bool: return is_instance_valid(fun.parts["machines_b"].get("rig")), 30000), "the turntable's lever stands again")
	assert_true(await _until(func() -> bool: return is_instance_valid(fun.parts["clock"].get("_clock")), 30000), "the clock stands again")
	assert_true(await _until(func() -> bool: return is_instance_valid(fun.parts["counter"].get("_post")), 30000), "the sheet's post stands again")
	await _play(fun, "clock", TURNTABLE)

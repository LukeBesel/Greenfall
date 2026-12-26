extends GutTest
## The real world on Anvil in a scratch save folder, for the tests that play its small surprises
## (planet/planets/anvil/fun/): test_anvil_fun_run.gd, test_anvil_fun_base.gd and test_anvil_fun_favours.gd.

const FunPlay := preload("res://planet/planets/anvil/fun/fun_play.gd")
const WAIT_MS: int = 300000

## Each test has a save folder of its own: set it in _init().
var save_dir: String = "anvil_fun_run"
var _keep: Array
var _args: Dictionary
var _state: Dictionary
var _world: Node3D


func before_all() -> void:
	_args = DevHooks.args.duplicate()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override, PlanetCfg.current]
	_state = GameState.to_dict()
	SaveManager.dev_dir = save_dir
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


## Saves, closes the world and starts the game again as Continue does.
func _quit_and_continue() -> AnvilFun:
	assert_true(SaveManager.save_game(), "saved")
	await _close()
	SaveManager.enabled = false
	GameState.new_game()
	assert_false(GameState.flags.has(AnvilFun.FLAG), "nothing is left in memory")
	SaveManager.enabled = true
	for k: String in ["fresh", "planet-start", "orbit-planet"]:
		DevHooks.args.erase(k)
	return await _open()


func _play(fun: AnvilFun, part: String, i: int) -> void:
	var t0: int = Time.get_ticks_msec()
	gut.p("%s at base %d" % [part, i])
	var bad: Array[String] = await (fun.parts[part] as FunPart).play_through(i, func(_name: String) -> void: pass)
	assert_eq(bad, [] as Array[String], "%s at base %d" % [part, i])
	gut.p("%s at base %d took %d s" % [part, i, (Time.get_ticks_msec() - t0) / 1000.0])


func _fly(fun: AnvilFun, i: int) -> void:
	assert_true(await fun.purpose.sites.hop_to(i), "flown to base %d" % i)
	# A skipped hop returns under cover. The frame can still be changing
	# its hosts, and the next hop takes its origin from the nearest base.
	var landed := func() -> bool:
		var frame: HubFrame = fun.purpose.so.hub_frame
		var hop: HubHop = fun.purpose.sites.hop
		return fun.site == i and fun.purpose.site == i and fun.purpose.sm.nearest == i \
			and frame != null and frame.hub == i and not frame._switching \
			and not hop.flying and hop._veil == null and not fun.landmark(i).is_empty()
	assert_true(await _until(landed), "base %d stands" % i)

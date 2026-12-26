extends GutTest
## Plays a part of Tidewell's small surprises (planet/planets/tidewell/fun_<part>.gd) on the real planet,
## from a save that a player's game wrote at the start of Tidewell: the first half, a save, a quit, a
## Continue and the second half. The playing is the part's own demo(), driven by tools/tw_fun_preview.gd.
## Everything is in a scratch save folder (SaveManager.dev_dir), never the player's.

const Hands := preload("res://tests/fixtures/tidewell_fun_hands.gd")
const Fun := preload("res://planet/planets/tidewell/fun.gd")
const SAVE: String = "res://tests/fixtures/old_saves/real/v1223a_tidewell/"
const DEV: String = "tw_fun_test"
const FAST: float = 4.0

var _keep: Array
var _planet: String
var _args: Dictionary
var _state: Dictionary
var _world: Node3D


func before_all() -> void:
	_args = DevHooks.args.duplicate()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override]
	_state = GameState.to_dict()
	_planet = PlanetCfg.current


func before_each() -> void:
	DevHooks.args["orbit"] = "1"
	DevHooks.args["no-intro"] = "1"
	DevHooks.args["hop-skip"] = "1"
	DevHooks.args.erase("fresh")
	SaveManager.dev_dir = DEV
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.damage_notice = ""


func after_each() -> void:
	Engine.time_scale = 1.0
	await _close()
	SaveManager.enabled = false
	_wipe(SaveManager.root_dir())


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
	PlanetCfg.current = _planet
	PlanetWords.apply()
	SteamService.detach()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _close() -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_world = null
	get_tree().paused = false


## The save at the start of Tidewell, continued.
func _begin() -> bool:
	var dir: String = SaveManager.root_dir().path_join("p1")
	DirAccess.make_dir_recursive_absolute(dir)
	for f: String in ["profile.save", "slot_1.save"]:
		assert_eq(DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE + f), ProjectSettings.globalize_path(dir.path_join(f))), OK, f)
	if await _continue():
		return true
	fail_test("Continue refused the save")
	return false


func _quit_and_continue() -> void:
	await _close()
	GameState.new_game()
	assert_true(await _continue(), "and continued")


func _play(part: String, second: bool) -> Hands:
	(_world.get("events") as WorldEvents).active = {}  # the save has a rain shower with 7 s left
	(_world.get("events") as Node).set_process(false)  # a supply drop is another test's; a bottle waits for its end
	var hands := Hands.new()
	hands.test = self
	hands.second = second
	_world.add_child(hands)
	Engine.time_scale = FAST
	await hands.play(part)
	Engine.time_scale = 1.0
	return hands


## The title's Continue, as tests/test_old_real_saves.gd has it.
func _continue() -> bool:
	SaveManager.enabled = true
	SaveManager.migrate_to_profiles(SaveManager.root_dir())
	SaveManager.profile_slot = SaveManager.read_profile_choice()
	CradleMode.reload_for_profile()
	if not CradleMode.select_world(CradleMode.current_index()):
		return false
	_world = (load("res://scenes/slice.tscn") as PackedScene).instantiate()
	add_child(_world)
	var t0: int = Time.get_ticks_msec()
	while (_world.get("orbit") == null or _world.get("objectives") == null or SaveManager.loading() or BuildBudget.active()) and Time.get_ticks_msec() - t0 < 240000:
		await get_tree().process_frame
	for i: int in 10:
		await get_tree().physics_frame
	return true

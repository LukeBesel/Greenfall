extends RefCounted
## F076 harness: plays the real game in turn on several save profiles inside one
## process, the way a player does with Quit to Title and the Profiles page.
##
## Every step is the game's own: ProfilePicker.start_new_game, SaveManager.set_profile,
## CradleMode.reload_for_profile and select_world (what ui/profile_picker.gd calls),
## scenes/slice.tscn building and loading the save, the crew and the autosave running on
## physics frames, SaveManager.save_game on quit (ui/pause_menu.gd). Saves go to their
## own folder (SaveManager.dev_dir), never the player's.

const DEV_DIR := "fable_f076"
const SLICE := "res://scenes/slice.tscn"

var host: Node
var world: Node3D
var _keep: Dictionary = {}


func _init(p_host: Node) -> void:
	host = p_host


func begin() -> void:
	_keep = {
		"dev_dir": SaveManager.dev_dir, "profile_slot": SaveManager.profile_slot, "slot": SaveManager.slot,
		"enabled": SaveManager.enabled, "profile": CradleMode.profile.duplicate(true), "persist": CradleMode.persist,
		"path_override": CradleMode.path_override, "args": DevHooks.args.duplicate(),
	}
	SaveManager.finish_write()
	SaveManager.dev_dir = DEV_DIR
	wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	DevHooks.args.erase("fresh")
	DevHooks.args.erase("nosave")
	for k: String in ["orbit", "no-intro"]:
		DevHooks.args[k] = "1"


func end() -> void:
	await quit(false)
	SaveManager.finish_write()
	wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep["dev_dir"]
	SaveManager.profile_slot = _keep["profile_slot"]
	SaveManager.slot = _keep["slot"]
	SaveManager.enabled = _keep["enabled"]
	CradleMode.profile = _keep["profile"]
	CradleMode.persist = _keep["persist"]
	CradleMode.path_override = _keep["path_override"]
	DevHooks.args = _keep["args"]
	GameState.new_game()


static func wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


static func copy_dir(from: String, to: String) -> void:
	wipe(to)
	DirAccess.make_dir_recursive_absolute(to)
	for f: String in DirAccess.get_files_at(from):
		DirAccess.copy_absolute(from.path_join(f), to.path_join(f))


## {file name: md5} of a profile folder: what is on disk for that profile right now.
static func folder_print(dir: String) -> Dictionary:
	var out := {}
	if DirAccess.dir_exists_absolute(dir):
		for f: String in DirAccess.get_files_at(dir):
			out[f] = FileAccess.get_md5(dir.path_join(f))
	return out


## The Profiles page, "New" on profile n: that profile starts over and its world is built.
func new_game(n: int, pilot: String) -> void:
	await quit(false)
	SaveManager.set_profile(n)
	CradleMode.reload_for_profile()
	ProfilePicker.start_new_game(pilot)
	await _build()


## The Profiles page, "Continue" on profile n (ProfilePicker._use and _continue_world),
## then the game scene, which loads the save.
func continue_game(n: int) -> void:
	await quit(false)
	if n != SaveManager.profile_slot:
		SaveManager.set_profile(n)
		CradleMode.reload_for_profile()
	CradleMode.select_world(CradleMode.current_index())
	await _build()


func _build() -> void:
	world = (load(SLICE) as PackedScene).instantiate()
	host.add_child(world)
	var t0 := Time.get_ticks_msec()
	while (world.get("orbit") == null or orbit().layers == null or orbit().sites == null) and Time.get_ticks_msec() - t0 < 240000:
		await host.get_tree().process_frame
	for k: int in 3:
		await host.get_tree().physics_frame


func orbit() -> SliceOrbit:
	return world.get("orbit") as SliceOrbit


func crew() -> SphereCrew:
	return orbit().crews.crew


## `seconds` of play: physics frames with the crew, the sim tick and the autosave running.
func play(seconds: float) -> void:
	var frames := int(ceil(seconds * Engine.physics_ticks_per_second))
	for k: int in frames:
		await host.get_tree().physics_frame


## Pause menu, Quit to Title: the game is saved and the scene leaves. Between games the
## title holds saving off (ui/main_menu.gd); the harness leaves no time for an autosave.
func quit(save: bool = true) -> void:
	if not is_instance_valid(world):
		world = null
		return
	if save:
		SaveManager.save_game()
	host.get_tree().paused = false
	world.queue_free()
	world = null
	for k: int in 3:
		await host.get_tree().process_frame
	SaveManager.finish_write()
	SaveManager._timer = 0.0


## What the save file of the open game would hold right now (the game's own gathering).
func save_now() -> Dictionary:
	host.get_tree().call_group("persist", "persist_save")
	return JSON.parse_string(JSON.stringify(GameState.to_dict()))


## The open game in the words a player would use: wallet, crew, unlocks.
func summary() -> Dictionary:
	var names: Array = []
	for u: Dictionary in crew().units:
		names.append("%s:%s" % [u.get("type", "?"), u.get("name", "")])
	names.sort()
	var unlocks: Array = GameState.flags.keys()
	unlocks.sort()
	return {
		"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float(),
		"crew": names, "upgrades": GameState.upgrades.duplicate(true), "flags": unlocks,
		"pilot": str(CradleMode.profile.get("name", "")),
	}

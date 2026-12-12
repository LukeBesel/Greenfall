extends GutTest
## When a save may be written (autoload/SaveManager.gd): never behind the loading screen and never
## while the title fades out, when the save on disk has not been loaded yet and GameState holds a
## blank game. A focus loss at those moments (a click on another window) used to write the blank
## game over the player's slot.

const MM := preload("res://ui/main_menu.gd")

var _keep: Array
var _before: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile.duplicate(true),
		CradleMode.persist, CradleMode.path_override, Loader.active]
	SaveManager.dev_dir = "timing_test"  # its own folder: never the player's saves
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	GameState.new_game()
	GameState.currencies["cubes"] = BigNum.from_float(100.0)
	assert_true(SaveManager.save_game(false), "a game with 100 cubes is on disk")
	GameState.new_game()  # what is in memory at start-up and on the title: a blank game


func after_each() -> void:
	Loader.active = _keep[7]
	_wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	GameState.from_dict(_before)


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _cubes_on_disk() -> float:
	var d: Dictionary = SaveManager.read_dict(SaveManager.slot_path())
	return BigNum.from_serialized((d.get("currencies", {}) as Dictionary).get("cubes")).to_float()


func test_a_focus_loss_behind_the_loading_screen_writes_nothing() -> void:
	Loader.active = true
	for what: int in [Node.NOTIFICATION_APPLICATION_FOCUS_OUT, Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT, Node.NOTIFICATION_WM_CLOSE_REQUEST,
			Node.NOTIFICATION_APPLICATION_PAUSED]:
		SaveManager.notification(what)
		assert_almost_eq(_cubes_on_disk(), 100.0, 0.01, "notification %d: the save on disk is the player's" % what)
	assert_false(SaveManager.save_game(), "no save behind the loading screen")
	assert_false(SaveManager.save_game(true, true), "nor an autosave")
	SaveManager.finish_write()
	assert_almost_eq(_cubes_on_disk(), 100.0, 0.01)
	Loader.active = false
	assert_true(SaveManager.save_game(false), "saving works again once the loading screen is gone")


func test_a_focus_loss_while_the_title_fades_out_writes_nothing() -> void:
	var mm: Node3D = MM.new()
	var fade := ColorRect.new()
	mm.add_child(fade)
	mm.set("_fade", fade)
	SaveManager.enabled = false  # what the title's _ready sets
	mm.set_script(null)  # into the tree without building the title (_ready), then the script again
	add_child(mm)
	mm.set_script(MM)
	mm.set("_fade", fade)
	mm.call("_go", true)  # Continue pressed: the 0.45 s fade starts
	# (This test's --save-dir style folder saves whatever `enabled` says, so the switch itself is checked.)
	assert_false(SaveManager.enabled, "saving stays off until the loading screen takes over")
	assert_false(Loader.active, "which it has not yet")
	mm.free()  # (before the fade ends: no game is loaded in a unit test)

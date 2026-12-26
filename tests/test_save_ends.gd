extends GutTest
## SaveManager.read_world_head: a start asks every world for its flags and receipts, and reads only the
## two ends of a large save for them.

var _keep: Array
var _before: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile.duplicate(true),
		CradleMode.persist, CradleMode.path_override]
	SaveManager.dev_dir = "save_ends_test"  # its own folder: never the player's saves
	SaveManager.remove_tree(SaveManager.root_dir())
	CradleMode.path_override = ""
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	GameState.new_game()


func after_each() -> void:
	SaveManager.finish_write()
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	GameState.from_dict(_before)


func _big() -> Dictionary:
	GameState.orbit = {"schema": 1, "filler": {}}
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i: int in 60000:
		GameState.orbit["filler"][str(i)] = ["ünïcode %d" % rng.randi(), {"parts": [rng.randi()]}, rng.randi()]
	GameState.flags["note"] = "naïve ,\"orbit\":{ and },\"parts\":["
	GameState.stats["cells_cleaned"] = 1234.0
	return GameState.to_dict()


func test_a_saves_ends_say_the_same_as_the_whole_file() -> void:
	var path := SaveManager.slot_path()
	assert_true(SaveManager.write_dict(path, _big()))
	var whole := SaveManager.read_world(path)
	var head := SaveManager.read_world_head(path)
	assert_true(whole.has("orbit") and not head.has("orbit"), "the globe is left out")
	whole.erase("orbit")
	assert_eq(JSON.stringify(head), JSON.stringify(whole))
	DirAccess.copy_absolute(path, path + ".tmp")
	assert_true(SaveManager.read_world_head(path).has("orbit"), "with a cut-off save beside it: read whole, as before")
	DirAccess.remove_absolute(path + ".tmp")
	GameState.orbit = {"schema": 1}
	assert_true(SaveManager.write_dict(path, GameState.to_dict()))
	assert_eq(JSON.stringify(SaveManager.read_world_head(path)), JSON.stringify(SaveManager.read_world(path)), "a small save")
	FileAccess.open(path, FileAccess.WRITE).store_string("not a save")
	assert_eq(SaveManager.read_world_head(path), SaveManager.read_world(path), "a damaged one")

extends GutTest
## O119 · Quit during a transitional screen, then Continue.
## The OS close reaches SaveManager as NOTIFICATION_WM_CLOSE_REQUEST (propagated to every node),
## and SaveManager.save_game() decides whether the state on screen is written. This suite drives
## that real notification in each transitional state (fixture flags on real production nodes) and
## checks the file on disk: written in steady play, untouched behind the loader, during a rocket
## launch, a base-to-base hop and on the title screen, and that Continue (read_continue_save +
## load_game) then gives back the last checkpoint whole: a purchase and its price together.
## The real-game sweep (tools/opus/o119/run_case.sh) is the end-to-end evidence; this is the
## fast regression net for the same rules.

const BUY := "compartment_size"

var _keep: Array
var _before: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override, Loader.active]
	SaveManager.dev_dir = "o119_test"
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	CradleMode.profile = CradleMode.default_profile()
	ProfileSlots.dev_summaries = {}
	GameState.new_game()
	GameState.add_currency("cubes", BigNum.from_float(5000.0))


func after_each() -> void:
	SaveManager.finish_write()
	_wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	Loader.active = _keep[7]
	GameState.from_dict(_before)
	SteamService.detach()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _on_disk() -> Dictionary:
	SaveManager.finish_write()
	var d: Dictionary = SaveManager.read_world(SaveManager.slot_path())
	if d.is_empty():
		return {}
	return {"level": int((d.get("upgrades", {}) as Dictionary).get(BUY, 0)),
		"cubes": BigNum.from_serialized(d["currencies"]["cubes"]).to_float(), "saved_unix": float(d.get("saved_unix", 0.0))}


## The OS close, as Godot delivers it: to every node. Only SaveManager writes on it.
func _close_window() -> void:
	get_tree().root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	SaveManager.finish_write()


## A checkpoint, then a purchase inside the autosave window (not yet on disk).
func _checkpoint_then_buy() -> Dictionary:
	assert_true(SaveManager.save_game(false), "checkpoint")
	var cp := _on_disk()
	assert_eq(Economy.buy_upgrade(BUY, 1), 1, "bought one level")
	return cp


## Continue as the title does it, in this process: profile pointer, then the slot.
func _continue() -> Dictionary:
	GameState.new_game()
	if CradleMode.read_continue_save().is_empty() or not SaveManager.load_game():
		return {}
	return {"level": GameState.level_of(BUY), "cubes": GameState.get_currency("cubes").to_float()}


func _whole(resumed: Dictionary, cp: Dictionary, bought_cubes: float) -> String:
	if resumed.is_empty():
		return "no continue"
	if resumed["level"] == cp["level"] + 1 and is_equal_approx(resumed["cubes"], bought_cubes):
		return "kept"
	if resumed["level"] == cp["level"] and is_equal_approx(resumed["cubes"], cp["cubes"]):
		return "rolled-back"
	return "BROKEN level %d cubes %.2f" % [resumed["level"], resumed["cubes"]]


class _Scene extends Node:
	var launching := false


class _Hop extends Node:
	var flying := false


func test_steady_play_close_writes_the_purchase() -> void:
	var cp := _checkpoint_then_buy()
	var cubes := GameState.get_currency("cubes").to_float()
	_close_window()
	var disk := _on_disk()
	assert_eq(disk["level"], cp["level"] + 1, "close in play: the purchase is on disk")
	assert_eq(_whole(_continue(), cp, cubes), "kept")


func test_close_behind_the_loader_keeps_the_checkpoint() -> void:
	var cp := _checkpoint_then_buy()
	var cubes := GameState.get_currency("cubes").to_float()
	Loader.active = true  # any Loader.goto: New Game, Continue, title, planet flight
	_close_window()
	Loader.active = false
	assert_eq(_on_disk()["saved_unix"], cp["saved_unix"], "nothing written behind the cover")
	assert_eq(_whole(_continue(), cp, cubes), "rolled-back", "purchase and price roll back together")


func test_close_during_a_rocket_launch_keeps_the_pad_checkpoint() -> void:
	var cp := _checkpoint_then_buy()
	var cubes := GameState.get_currency("cubes").to_float()
	var sc := _Scene.new()
	sc.launching = true
	var keep: Node = get_tree().current_scene
	get_tree().root.add_child(sc)
	get_tree().current_scene = sc
	_close_window()
	get_tree().current_scene = keep
	sc.free()
	assert_eq(_on_disk()["saved_unix"], cp["saved_unix"], "launching: refused")
	assert_eq(_whole(_continue(), cp, cubes), "rolled-back")


func test_close_during_a_base_hop_keeps_the_boarding_checkpoint() -> void:
	var cp := _checkpoint_then_buy()
	var cubes := GameState.get_currency("cubes").to_float()
	var hop := _Hop.new()
	hop.flying = true
	add_child_autofree(hop)
	hop.add_to_group(&"hub_hop")
	assert_true(SaveManager.in_flight())
	_close_window()
	hop.flying = false
	assert_eq(_on_disk()["saved_unix"], cp["saved_unix"], "in flight: refused")
	assert_eq(_whole(_continue(), cp, cubes), "rolled-back")


func test_title_screen_close_never_writes_its_blank_state() -> void:
	assert_true(SaveManager.save_game(false))
	var cp := _on_disk()
	SaveManager.enabled = false  # ui/main_menu.gd _ready
	GameState.new_game()  # whatever the title holds in memory
	# A player's build has no --save-dir: save_game returns before it touches any path, so this
	# cannot reach a real profile even outside an isolated user dir.
	var dev := SaveManager.dev_dir
	SaveManager.dev_dir = ""
	_close_window()
	SaveManager.dev_dir = dev
	assert_eq(_on_disk(), cp, "the slot is untouched")
	# Dev/QA runs with --save-dir ([beat]: saves even with --fresh) skip the title's guard: a focus
	# loss on the title then writes the title's in-memory state over the slot. Pin it so a change
	# is noticed; tools that pass --save-dir and visit the title should not rely on their slot.
	_close_window()
	assert_ne(_on_disk(), cp, "known: --save-dir bypasses the title's enabled=false")
	SaveManager.enabled = true


func test_pause_menu_quit_writes_before_the_loader() -> void:
	var cp := _checkpoint_then_buy()
	var cubes := GameState.get_currency("cubes").to_float()
	# ui/pause_menu.gd _quit_to_title: save, then Loader.goto(title); a close during that load.
	assert_true(SaveManager.save_game())
	Loader.active = true
	_close_window()
	Loader.active = false
	assert_eq(_whole(_continue(), cp, cubes), "kept")

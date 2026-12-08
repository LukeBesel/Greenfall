extends GutTest
## Mid and late game, saves and reloads (QA pass on long autoplay runs with reloads).

var _keep: Array
var _before: Dictionary


func before_each() -> void:
	_before = GameState.to_dict()
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.profile.duplicate(true),
		CradleMode.persist, CradleMode.path_override]
	SaveManager.dev_dir = "late_qa_test"  # its own folder: never the player's saves
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	GameState.new_game()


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


## A save written while the rocket hops between two hubs of a globe stored Lumi 45 m up near the
## far hub, with the rocket still on the pad he left: after a reload he stood by Garden Row and
## the rocket waited at home (played: --orbit-hop=9 with a save 6 s into the flight). The window
## closed mid-flight, or the autosave in the air, must leave the save from before the flight.
func test_no_save_while_a_hub_hop_is_in_the_air() -> void:
	GameState.currencies["cubes"] = BigNum.from_float(100.0)
	assert_true(SaveManager.save_game(), "a game with 100 cubes is on disk")
	var hop := HubHop.new()
	add_child_autofree(hop)
	GameState.currencies["cubes"] = BigNum.from_float(500.0)
	hop.flying = true
	assert_false(SaveManager.save_game(), "no save while the rocket is in the air")
	assert_false(SaveManager.save_game(true, true), "nor an autosave")
	SaveManager.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	SaveManager.finish_write()
	assert_almost_eq(_cubes_on_disk(), 100.0, 0.01, "the window closed mid-flight leaves the save from before the flight")
	hop.flying = false
	assert_true(SaveManager.save_game(), "saving works again once the rocket has landed")
	assert_almost_eq(_cubes_on_disk(), 500.0, 0.01)


## A Haul Bug with its speed upgrades (16.5 m/s, turning 2.4 rad/s) whose drop point lay 3.5 m
## off to its side circled it: its turning circle was wider than the gap, so it never got
## closer, stalled after 8 s, dropped the job and tried again (late game, 117-minute save:
## "[soak] WARN robot Cog-86 (haulbug) stuck at cell 99758 mode to_depot", several a minute,
## goal 3.3-4 m away with nothing in the way). It must slow enough to turn in.
func test_a_fast_robot_reaches_a_goal_beside_it() -> void:
	var r: float = 1840.0
	var surf := SphereSurface.new(r)
	var root := Node3D.new()
	add_child_autofree(root)
	var b := SphereBot.new()
	root.add_child(b)
	b.setup(surf, Vector3.UP, Vector3.BACK)
	b.speed = 16.54
	b.turn_rate = 2.4
	b.stop_m = 0.5
	b.moving_speed = 8.4  # rolling in at speed
	var side: Vector3 = Vector3.UP.rotated(Vector3.BACK, 3.5 / r)  # 3.5 m to its side
	b.go_to_point(side * r)
	var t: float = 0.0
	while b.has_goal() and t < 8.0:
		b.step(1.0 / 60.0)
		t += 1.0 / 60.0
	assert_false(b.has_goal(), "reached the point beside it in %.1f s (left %.1f m away)" % [t, b.distance_to_goal()])

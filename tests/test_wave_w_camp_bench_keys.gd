extends GutTest
## Building or mending the workbench takes Lumi's keys for a few seconds. On a later planet Juno's robots
## page can be opened in that time: its map moves with the same keys, and the end of the work gave them
## back to Lumi as well, so he walked and scooped underneath while the player moved the map.

var _keep: Array


func before_each() -> void:
	_keep = [GameState.world, GameState.orbit, GameState.flags, GameState.stats, GameState.flat_world, CradleMode.profile, CradleMode.persist]
	GameState.world = {}
	GameState.orbit = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.flat_world = null
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = CradleMode.worlds().size() - 1


func after_each() -> void:
	GameState.world = _keep[0]
	GameState.orbit = _keep[1]
	GameState.flags = _keep[2]
	GameState.stats = _keep[3]
	GameState.flat_world = _keep[4]
	CradleMode.profile = _keep[5]
	CradleMode.persist = _keep[6]


class Lumi extends Node3D:
	var input := PlayerInput.new()


class World extends Node3D:
	var patch: Lumi
	var orbit: SliceOrbit

	func bench_pos() -> Vector3:
		return Vector3(3.0, 0.0, 3.0)


## The bench is built with the camera in `view_at_the_end`; returns whether Lumi has his keys after it.
func _keys_after_building(view_at_the_end: String) -> bool:
	Camp.set_bin_ok(false)
	Camp.set_bench_ok(false)
	assert_true(Camp.bench_missing(), "a later planet starts without a workbench")
	var w := World.new()
	add_child_autofree(w)
	w.patch = Lumi.new()
	w.add_child(w.patch)
	w.orbit = autofree(SliceOrbit.new())
	w.orbit.cam = autofree(SphereCam.new())
	var camp := Camp.new()
	camp.world = w
	w.add_child(camp)
	camp.repair_bench()
	assert_true(camp.repairing)
	assert_false(w.patch.input.enabled, "Lumi stands still while he builds")
	w.orbit.cam.view = view_at_the_end
	await wait_until(func() -> bool: return not camp.repairing, 10.0)
	assert_false(camp.repairing)
	assert_true(Camp.bench_ok(), "the bench stands")
	return w.patch.input.enabled


func test_the_finished_bench_leaves_the_keys_to_the_robots_map() -> void:
	assert_false(await _keys_after_building("command"), "the map from above still has the move keys")


func test_the_finished_bench_gives_lumi_his_keys_back() -> void:
	assert_true(await _keys_after_building("follow"), "with no map open he walks on")

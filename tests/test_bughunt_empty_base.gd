extends GutTest
## Bases that start with nothing standing (PR 186): what an unbuilt bin or bench must not do.

var _keep: Array


func before_each() -> void:
	_keep = [GameState.world, GameState.orbit, GameState.flags, GameState.stats, GameState.flat_world, CradleMode.profile, CradleMode.persist]
	GameState.world = {}
	GameState.orbit = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.flat_world = null
	CradleMode.persist = false


func after_each() -> void:
	GameState.world = _keep[0]
	GameState.orbit = _keep[1]
	GameState.flags = _keep[2]
	GameState.stats = _keep[3]
	GameState.flat_world = _keep[4]
	CradleMode.profile = _keep[5]
	CradleMode.persist = _keep[6]


## The bin's level belongs to the home base, but every bin of the planet wears it. Raising it while a
## far base's bin was still a marked spot put that bin's solid body on the spot: an invisible wall.
func test_a_bin_upgrade_leaves_an_unbuilt_bin_as_its_marked_spot() -> void:
	var dep: Depot = add_child_autofree(Depot.new())
	dep.set_standing(false)
	TrashBin.set_level(2)
	TrashBin.events.changed.emit(2)
	await wait_physics_frames(2)
	var solid: Array = dep.find_children("*", "CollisionShape3D", true, false).filter(
		func(c: CollisionShape3D) -> bool: return not c.is_queued_for_deletion() and not c.disabled)
	assert_eq(solid.size(), 0, "nothing solid on the marked spot")
	assert_false(dep._chute.visible)
	dep.set_standing(true)
	assert_eq(dep._body_level, 2, "built later, it wears the new level")
	assert_true(dep._chute.find_children("*", "CollisionShape3D", true, false).all(func(c: CollisionShape3D) -> bool: return not c.disabled), "and it is solid")


## A flat save from before the yard's camp record had a bin in its yard, like every base then.
func test_a_flat_save_without_a_camp_record_keeps_its_bin() -> void:
	GameState.world = {"field": {}, "hub_level": 1}
	GameState.stats["upgrades_bought"] = 3
	GameState.use_orbit_world(OrbitMigrate.hub_world())
	Camp.migrate()
	assert_true(Camp.bench_ok())
	assert_true(Camp.bin_ok(), "the bin that stood there still stands")
	GameState.flat_world = null
	GameState.world = {}
	GameState.use_orbit_world(OrbitMigrate.hub_world())
	assert_false(Camp.bin_ok(), "a yard nobody played starts empty")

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


class Purpose extends HubPurpose:
	var at := Vector3.ZERO

	func _ready() -> void:
		pass

	func bench_point() -> Variant:
		return at


class Sites extends OrbitSites:
	func _ready() -> void:
		pass

	func interact_prompt() -> String:
		return ""


class Menu extends UpgradesScreen:
	func open_screen() -> void:
		is_open = true


class World extends Node3D:
	var patch: Patch
	var interactables: Interactables
	var camp: Camp
	var pause_menu := PauseMenu.new()
	var upgrades := Menu.new()


## On a later planet Lumi can fly on from an empty landing yard and build base 2's workbench first.
## E at that bench then built the landing yard's instead, from across the planet.
func test_a_far_bench_opens_while_the_landing_yard_has_none() -> void:
	CradleMode.profile = CradleMode.default_profile()
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	Camp.set_bin_ok(false)
	Camp.set_bench_ok(false)
	assert_true(Camp.bench_missing())
	var w := World.new()
	add_child_autofree(w)
	autofree(w.pause_menu)
	autofree(w.upgrades)
	var so: SliceOrbit = autofree(SliceOrbit.new())
	so.w = w
	so.cam = autofree(SphereCam.new())
	so.globe = autofree(OrbitPlanet.new())
	so.sites = autofree(Sites.new())
	so.sites.purpose = autofree(Purpose.new())
	w.camp = Camp.new()
	w.camp.world = w
	w.add_child(w.camp)
	w.patch = Patch.new()
	w.patch.set_physics_process(false)
	w.add_child(w.patch)
	assert_true(so.near_bench(), "Lumi stands at the far base's own bench")
	assert_eq(so.interact_prompt(w.patch), tr("E   Open the workbench"))
	so.try_interact(w.patch)
	assert_false(w.camp.repairing, "the landing yard's bench is not built from here")
	assert_true(w.upgrades.is_open, "its menu opens")

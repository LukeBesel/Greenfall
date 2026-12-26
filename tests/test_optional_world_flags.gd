extends GutTest
## A preview or a world being assembled can lack properties that the full slice supplies.
## Object.get returns null in that case. Converting null with bool, int or float stops the script.

const EngineNine := preload("res://planet/planets/anvil/engine_nine.gd")
const NightShift := preload("res://planet/planets/anvil/night_shift.gd")


class Yard extends Node3D:
	var launching := false
	var building := false
	var hub_index := 0


class Chest extends Node3D:
	var compartment := Compartment.new()

	func capacity() -> float:
		return 10.0


class ActivePress extends Chest:
	var _cubing := 1.25


class FleetStub extends Node:
	func robots() -> Array[Node]:
		return get_children()


class FleetYard extends Node3D:
	var fleet: FleetStub


class Driver extends Node3D:
	var visual: Node


class FloatModel extends Node:
	var floats := true


func test_flights_hold_events_and_films_only_when_the_launch_flag_is_set() -> void:
	var bare := Node3D.new()
	add_child_autofree(bare)
	var yard := Yard.new()
	add_child_autofree(yard)
	var events := WorldEvents.new()
	autofree(events)
	var charge := CoreCharge.new()
	autofree(charge)
	var engine := EngineNine.new()
	autofree(engine)
	var shift := NightShift.new()
	autofree(shift)
	for w: Node3D in [bare, yard]:
		events.world = w
		charge.world = w
		engine.world = w
		shift.world = w
		assert_false(events._paused())
		assert_true(charge._quiet())
		assert_false(engine._hopping())
		assert_false(shift._hopping())
	yard.launching = true
	assert_true(events._paused())
	assert_false(charge._quiet())
	assert_true(engine._hopping())
	assert_true(shift._hopping())


func test_the_probe_waits_for_a_present_build_flag() -> void:
	var bare := Node3D.new()
	autofree(bare)
	var probe := PerfSplit.new()
	bare.add_child(probe)
	probe._process(0.25)
	assert_eq(probe._ready_t, 0.25)
	var yard := Yard.new()
	autofree(yard)
	var loading := PerfSplit.new()
	yard.add_child(loading)
	yard.building = true
	loading._process(0.25)
	assert_eq(loading._ready_t, 0.0)
	yard.building = false
	loading._process(0.25)
	assert_eq(loading._ready_t, 0.25)


func test_an_unfinished_core_does_not_claim_the_screen() -> void:
	var yard := Node3D.new()
	add_child_autofree(yard)
	var marker := Node.new()
	marker.name = "CoreCharge"
	yard.add_child(marker)
	assert_false(StoryScene.busy(yard))
	marker.free()
	var charge := CoreCharge.new()
	charge._busy = true
	# Keep the real node out of the tree so it does not start the story.
	var holder := Node3D.new()
	autofree(holder)
	charge.name = "CoreCharge"
	holder.add_child(charge)
	assert_true(StoryScene.busy(holder))


func test_missing_base_index_uses_the_landing_yard() -> void:
	var camp := Camp.new()
	autofree(camp)
	var bare := Node3D.new()
	autofree(bare)
	camp.world = bare
	assert_true(camp._was_shown("lamp"))
	var yard := Yard.new()
	autofree(yard)
	camp.world = yard
	assert_true(camp._was_shown("lamp"))
	yard.hub_index = 2
	assert_false(camp._was_shown("lamp"))


func test_a_missing_press_timer_means_idle_and_a_live_one_still_blocks() -> void:
	var old: Dictionary = GameState.upgrades
	GameState.upgrades = {Pace.UP_BALER: 1}
	var chest := Chest.new()
	autofree(chest)
	chest.compartment.add("metal", 10.0)
	assert_true(Pace.press_ready(chest, null))
	var press := ActivePress.new()
	autofree(press)
	press.compartment.add("metal", 10.0)
	assert_false(Pace.press_ready(press, null))
	assert_eq(Pace.dump_compartment(press, Vector3.ZERO), 0.0)
	assert_eq(press.compartment.fill, 10.0)
	press._cubing = 0.0
	assert_true(Pace.press_ready(press, null))
	GameState.upgrades = old


func test_a_tidewell_model_can_supply_only_one_motion_flag() -> void:
	var yard := FleetYard.new()
	autofree(yard)
	yard.fleet = FleetStub.new()
	yard.add_child(yard.fleet)
	var dry := Driver.new()
	yard.fleet.add_child(dry)
	dry.visual = Node.new()
	dry.add_child(dry.visual)
	var afloat := Driver.new()
	yard.fleet.add_child(afloat)
	afloat.visual = FloatModel.new()
	afloat.add_child(afloat.visual)
	var foam := TideHover.new()
	autofree(foam)
	foam.world = yard
	foam._collect_robots()
	assert_eq(foam._robot_wakes, [afloat])


func test_a_plain_camera_has_no_lens_overlay() -> void:
	var view := LensOverlay.new()
	view.set_process(false)
	add_child_autofree(view)
	view.cam = Camera3D.new()
	autofree(view.cam)
	view._root.visible = true
	view._process(0.0)
	assert_false(view._root.visible)

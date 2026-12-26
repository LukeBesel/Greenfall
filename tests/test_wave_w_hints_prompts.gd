extends GutTest
## The line on the screen and what the use key does have to agree: beside a sleeping landmark, at a
## workbench in its reach, at the trash bin, and on a controller, where one button is use and hop.

const LINE := "~ Water tower: asleep."

var _radius: float
var _orbit: Dictionary
var _flags: Dictionary
var _active: String


func before_each() -> void:
	_radius = JunkCube.planet_radius
	_orbit = GameState.orbit
	_flags = GameState.flags
	_active = HubPlan.active_planet
	JunkCube.planet_radius = 0.0
	GameState.orbit = {"schema": 1}
	GameState.flags = {}
	HubPlan.active_planet = "verdance"


func after_each() -> void:
	JunkCube.planet_radius = _radius
	GameState.orbit = _orbit
	GameState.flags = _flags
	HubPlan.active_planet = _active


class Purpose extends HubPurpose:
	var work_done := false
	var limited := false

	func current_step(_i: int) -> Dictionary:
		return {"do": "wake", "done": false} if work_done else {"do": "clean", "done": false, "have": 1, "need": 5}

	func needs_supply_upgrade(_i: int) -> bool:
		return limited


func test_a_sleeping_landmark_says_on_the_screen_what_it_waits_for() -> void:
	var hud: HUD = autofree(HUD.new())
	var hp: Purpose = autofree(Purpose.new())
	hp.site = 2
	var said := hud._prompt_text(hp.landmark_prompt())
	assert_string_contains(said, HubPlan.landmark_name("verdance", 2))
	assert_string_contains(said, hp.step_text(2, hp.current_step(2)))
	assert_false(said.begins_with("~"), "the mark for 'no key' is not shown")
	hp.work_done = true
	hp.limited = true
	assert_eq(hud._prompt_text(hp.landmark_prompt()), hp.limit_text(), "why this rocket can wake no more bases")
	hp.limited = false
	assert_true(hp.landmark_prompt().begins_with("E "), "ready: the key is offered")


class Yard extends Node3D:
	var interactables: Interactables
	var orbit: SliceOrbit
	var uses: int = 0

	func try_interact(_p: Patch) -> void:
		uses += 1


class Pilot extends Patch:
	func _ready() -> void:
		pass


class BenchOrbit extends SliceOrbit:
	var at_bench := true
	var opened: int = 0

	func near_bench() -> bool:
		return at_bench

	func _at_field_bench() -> bool:
		return true

	func open_upgrades() -> void:
		opened += 1


func _yard() -> Yard:
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.interactables = Interactables.new()
	yard.add_child(yard.interactables)
	return yard


func _pilot(yard: Yard) -> Pilot:
	var p := Pilot.new()
	p.process_mode = Node.PROCESS_MODE_DISABLED
	p.world = yard
	p.input = FeelProbe.FeelInput.new()
	yard.add_child(p)
	return p


func _anchor(x: float) -> Node3D:
	var n := Node3D.new()
	add_child_autofree(n)
	n.global_position = Vector3(x, 0, 0)
	return n


func test_a_line_to_read_leaves_e_to_the_workbench_in_its_reach() -> void:
	var yard := _yard()
	var p := _pilot(yard)
	var orbit: BenchOrbit = autofree(BenchOrbit.new())
	orbit.w = yard
	var told: Array[int] = [0]
	var words: Array[String] = [LINE]
	yard.interactables.register(_anchor(8.0), 11.0, func() -> String: return words[0], func() -> void: told[0] += 1, Callable(), func() -> Dictionary: return {"cubes": 100.0})
	assert_eq(orbit.interact_prompt(p), tr("E   Open the workbench"))
	assert_true(p.prompt_bill.is_empty(), "without the landmark's price")
	orbit.try_interact(p)
	assert_eq(orbit.opened, 1, "E opens the workbench it names")
	assert_eq(told[0], 0)
	# Away from the bench the line is back, and E still answers there.
	orbit.at_bench = false
	assert_eq(orbit.interact_prompt(p), LINE)
	orbit.try_interact(p)
	assert_eq(told[0], 1)
	# A landmark that can be woken keeps E, as before.
	orbit.at_bench = true
	words[0] = "E   Wake the water tower"
	assert_eq(orbit.interact_prompt(p), words[0])
	orbit.try_interact(p)
	assert_eq(told[0], 2)
	assert_eq(orbit.opened, 1)


func test_the_trash_bin_with_no_upgrade_to_buy_takes_no_key() -> void:
	var yard := _yard()
	var bin: Array[String] = [""]
	var used: Array[String] = []
	yard.interactables.register(_anchor(0.5), 1.6, func() -> String: return bin[0], func() -> void: used.append("bin"))
	assert_false(yard.interactables.try_use(Vector3.ZERO), "nothing on the screen: the key does nothing")
	assert_eq(used, [] as Array[String])
	# What stands beside it, and says so, has the key.
	var cat: Dictionary = yard.interactables.register(_anchor(1.0), 1.9, "E   pet the cat", func() -> void: used.append("cat"))
	cat["low"] = true
	assert_eq(yard.interactables.prompt(Vector3.ZERO), "E   pet the cat")
	assert_true(yard.interactables.try_use(Vector3.ZERO))
	assert_eq(used, ["cat"] as Array[String])
	# With an upgrade to buy the bin offers it, and E buys it.
	bin[0] = "E   Trash bin (Lv 1): upgrade"
	assert_eq(yard.interactables.prompt(Vector3.ZERO), bin[0])
	assert_true(yard.interactables.try_use(Vector3.ZERO))
	assert_eq(used, ["cat", "bin"] as Array[String])


## A marked build says nothing for a moment while its work runs (a line on its way to the sea floor):
## an impatient E is still its own, and not the next thing's in reach.
func test_a_marked_build_keeps_e_while_it_says_nothing() -> void:
	var ia := _yard().interactables
	var used: Array[String] = []
	ia.register(_anchor(1.0), 3.0, "E   step off", func() -> void: used.append("boat"))
	ia.mark_build(ia.register(_anchor(0.5), 2.0, "", func() -> void: used.append("winch")), true)
	assert_true(ia.at_build(Vector3.ZERO, Vector3.UP), "no bale gets E there")
	assert_true(ia.try_use(Vector3.ZERO))
	assert_eq(used, ["winch"] as Array[String])


## However near its anchor: first what the job needs, then an animal, then a line to read.
func test_a_line_to_read_leaves_e_to_everything_else_in_reach() -> void:
	var yard := _yard()
	var ia := yard.interactables
	var used: Array[String] = []
	var line: Dictionary = ia.register(_anchor(0.5), 11.0, LINE, func() -> void: used.append("line"))
	ia.register(_anchor(0.2), 11.0, "~ nearer", func() -> void: used.append("nearer"))
	assert_eq(ia.prompt(Vector3.ZERO), "~ nearer", "of two lines the nearer")
	var cat: Dictionary = ia.register(_anchor(1.5), 1.9, "E   pet the cat", func() -> void: used.append("cat"))
	cat["low"] = true
	assert_eq(ia.prompt(Vector3.ZERO), "E   pet the cat")
	ia.try_use(Vector3.ZERO)
	assert_eq(used, ["cat"] as Array[String], "the cat can be petted beside a sleeping landmark")
	ia.register(_anchor(2.5), 3.0, "E   Rocket", func() -> void: used.append("rocket"))
	ia.try_use(Vector3.ZERO)
	assert_eq(used, ["cat", "rocket"] as Array[String])
	# Ready to wake, the landmark is a thing of the job again and the nearest one.
	line["prompt"] = "E   Wake the water tower"
	assert_eq(ia.prompt(Vector3.ZERO), "E   Wake the water tower")


class LandingOrbit extends SliceOrbit:
	func at_bench_spot() -> bool:
		return true


## A later planet's first workbench, still to be built, with a bale at Lumi's feet.
func test_a_line_to_read_does_not_give_the_unbuilt_workbench_to_a_bale() -> void:
	var yard := _yard()
	var p := _pilot(yard)
	yard.orbit = autofree(LandingOrbit.new())
	yard.orbit.w = yard
	var bale := JunkCube.create(BigNum.from_float(65.0), {})
	yard.add_child(bale)
	bale.freeze = true
	bale.global_position = Vector3(0, 0, -0.8)
	var words: Array[String] = [LINE]
	yard.interactables.register(_anchor(8.0), 11.0, func() -> String: return words[0], func() -> void: pass)
	assert_eq(p.nearest_loose_cube(), bale, "the bale is in reach")
	assert_true(p._at_build_spot(), "E is the workbench's")
	assert_null(p.pickup_target(), "not the bale's")
	words[0] = "E   Wake the water tower"
	assert_false(p._at_build_spot(), "something else to use there: as before")
	assert_eq(p.pickup_target(), bale)


## A on a controller is use and hop. Real presses are read by both in the same tick.
class PadInput extends FeelProbe.FeelInput:
	func interact_pressed() -> bool:
		return interact


func test_a_line_to_read_does_not_hold_lumi_on_the_ground() -> void:
	var yard := _yard()
	var p := _pilot(yard)
	p.input = PadInput.new()
	(p.input as PadInput).interact = true
	p.prompt = "~ Bolt: cleaning"
	assert_false(p.has_use_target(), "what a robot is doing is nothing to use")
	assert_false(p._use_takes_press(), "so A is the hop")
	p.prompt = "E   open the Bot Bay"
	assert_true(p._use_takes_press(), "a prompt with a key still has A")


## The landmark's answer came with every hop beside it. One real press here: _move reads it for the hop,
## then _handle_interact for the use, in one tick as in play.
func test_the_press_that_hops_uses_nothing() -> void:
	var yard := _yard()
	var pad := PadInput.new()
	pad.world_space = true
	var p := Patch.new()
	p.input = pad
	p.enable_sphere(SphereSurface.new(1840.0), null)
	add_child_autofree(p)
	p.place_on_sphere(Vector3.UP * 1840.0, Vector3.FORWARD)
	for i: int in 30:
		await get_tree().physics_frame
	p.set_physics_process(false)
	p.set_process(false)
	await get_tree().physics_frame
	var hops: Array[int] = [0]
	p.sphere_motor.jumped.connect(func() -> void: hops[0] += 1)
	p.prompt = LINE
	pad.jump = true
	pad.interact = true
	p._move(1.0 / 60.0)
	p.world = yard
	p._handle_interact()
	assert_eq(hops[0], 1, "A hops beside a line to read")
	assert_eq(yard.uses, 0, "and the same press uses nothing")
	await get_tree().physics_frame
	p._handle_interact()
	assert_eq(yard.uses, 1, "E alone still answers")

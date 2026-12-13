extends GutTest
## A cat by the rocket took the E key: the prompt read "pet the cat" and the rocket's list never
## opened (travel walk at Gantry Works). Animals are "low" entries: anything else in reach wins.

var _r: float


func before_each() -> void:
	_r = JunkCube.planet_radius
	JunkCube.planet_radius = 0.0


func after_each() -> void:
	JunkCube.planet_radius = _r


func _anchor(x: float) -> Node3D:
	var n := Node3D.new()
	add_child_autofree(n)
	n.global_position = Vector3(x, 0, 0)
	return n


func test_a_cat_nearer_than_the_rocket_does_not_take_e() -> void:
	var ia := Interactables.new()
	add_child_autofree(ia)
	var used: Array[String] = []
	ia.register(_anchor(4.0), 6.5, "E   Rocket", func() -> void: used.append("rocket"))
	var cat: Dictionary = ia.register(_anchor(0.5), 1.9, "E   pet the cat", func() -> void: used.append("cat"))
	cat["low"] = true
	assert_eq(ia.prompt(Vector3.ZERO), "E   Rocket", "the rocket keeps the prompt with a cat at Lumi's feet")
	assert_true(ia.try_use(Vector3.ZERO))
	assert_eq(used, ["rocket"] as Array[String], "E opens the rocket, not the cat")


func test_a_cat_alone_can_still_be_petted() -> void:
	var ia := Interactables.new()
	add_child_autofree(ia)
	var used: Array[String] = []
	ia.register(_anchor(40.0), 6.5, "E   Rocket", func() -> void: used.append("rocket"))
	var cat: Dictionary = ia.register(_anchor(0.5), 1.9, "E   pet the cat", func() -> void: used.append("cat"))
	cat["low"] = true
	assert_eq(ia.prompt(Vector3.ZERO), "E   pet the cat")
	ia.try_use(Vector3.ZERO)
	assert_eq(used, ["cat"] as Array[String])


func test_of_two_job_things_the_nearer_wins() -> void:
	var ia := Interactables.new()
	add_child_autofree(ia)
	ia.register(_anchor(4.0), 6.5, "far", func() -> void: pass)
	ia.register(_anchor(1.0), 3.0, "near", func() -> void: pass)
	assert_eq(ia.prompt(Vector3.ZERO), "near")


class Yard extends Node3D:
	var orbit: SliceOrbit
	var interactables: Interactables
	var patch: Patch
	var depot: Depot
	var field = null

	func try_interact(p: Patch) -> void:
		orbit.try_interact(p)


class PadSites extends OrbitSites:
	var opened := 0

	func open_rocket() -> void:
		opened += 1


func _pad() -> Yard:
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.interactables = Interactables.new()
	yard.add_child(yard.interactables)
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.w = yard
	var sites: PadSites = autofree(PadSites.new())
	yard.orbit.sites = sites
	sites.so = yard.orbit
	sites.hop = autofree(HubHop.new())
	sites.rocket_spot = _anchor(5.4)
	assert_true(sites._register_rocket())
	yard.depot = Depot.new()
	yard.depot.bare = true
	yard.depot.position = Vector3(20, 0, 0)
	yard.add_child(yard.depot)
	yard.depot.set_physics_process(false)
	var cubes := Node3D.new()
	cubes.name = "Cubes"
	yard.add_child(cubes)
	yard.patch = Patch.new()
	yard.patch.world = yard
	yard.patch.input = FeelProbe.FeelInput.new()
	yard.add_child(yard.patch)
	yard.patch.set_physics_process(false)
	return yard


func test_e_can_board_with_a_bale_and_q_still_drops_it_for_pickup() -> void:
	var yard := _pad()
	var p := yard.patch
	var controls := p.input as FeelProbe.FeelInput
	var sites := yard.orbit.sites as PadSites
	var bale := JunkCube.create(BigNum.from_float(65.0), {})
	yard.add_child(bale)
	p.pick_up(bale)
	p._update_hints(0.01)
	assert_eq(p.prompt, sites.rocket_prompt())
	controls.drop = true
	p._handle_interact()
	assert_true(p.carried.is_empty())
	await wait_until(func() -> bool: return not bale.carried, 1.0)
	p._update_hints(0.01)
	assert_eq(p.prompt, "pick_up", "a loose bale still gets the first E")
	controls.interact = true
	p._handle_interact()
	assert_eq(p.carried.front(), bale)
	assert_eq(sites.opened, 0)
	p._update_hints(0.01)
	assert_eq(p.prompt, sites.rocket_prompt())
	controls.interact = true
	p._handle_interact()
	assert_eq(sites.opened, 1, "the next E opens the destination list")
	assert_eq(p.carried.front(), bale, "the picker leaves the stack in place")
	sites.hop.flying = true
	p._update_hints(0.01)
	assert_eq(p.prompt, "place")
	sites.hop.flying = false
	yard.interactables.register(_anchor(2.0), 3.0, "near", func() -> void: fail_test("used another station"))
	p._update_hints(0.01)
	assert_eq(p.prompt, "place", "only the rocket can take E over placement")
	controls.interact = true
	p._handle_interact()
	assert_true(p.carried.is_empty())
	assert_eq(sites.opened, 1)


func test_launch_note_names_the_origin_for_a_stack_partial_or_incoming_load() -> void:
	var yard := _pad()
	var map: SystemMap = autofree(SystemMap.new())
	map.world = yard
	map.travel = true
	var old := CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	var note := tr("Your load stays on %s. Parts travel with you.") % Homeward.planet_name(0)
	assert_eq(map._cargo_note(), "")
	yard.patch.compartment.reserve(1.875)
	assert_eq(map._cargo_note(), note)
	yard.patch.compartment.add("metal", 1.875)
	assert_eq(map._cargo_note(), note)
	yard.patch.compartment.take_all()
	var bale := JunkCube.create(BigNum.from_float(65.0), {})
	yard.add_child(bale)
	yard.patch.pick_up(bale)
	assert_eq(map._cargo_note(), note)
	map.travel = false
	assert_eq(map._cargo_note(), "", "the survey map is not a launch")
	map.travel = true
	map._locked = true
	assert_eq(map._cargo_note(), "", "the in-flight label takes over")
	CradleMode.profile = old

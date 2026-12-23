extends GutTest
## A bale by a far base's "Build here" spot took E: pick up, put down, pick up, and the Workbench
## was never bought while Lumi stood on the spot (the outposts' QA-007, at the build spots).

var _r: float
var _purse: Dictionary
var _orbit: Dictionary
var _stats: Dictionary
var _flags: Dictionary


func before_each() -> void:
	_r = JunkCube.planet_radius
	JunkCube.planet_radius = 0.0
	_purse = GameState.currencies.duplicate()
	_orbit = GameState.orbit
	_stats = GameState.stats.duplicate(true)
	_flags = GameState.flags.duplicate(true)
	GameState.currencies = {}
	GameState.orbit = {}


func after_each() -> void:
	JunkCube.planet_radius = _r
	GameState.currencies = _purse
	GameState.orbit = _orbit
	GameState.stats = _stats
	GameState.flags = _flags


class Yard extends Node3D:
	var interactables: Interactables
	var orbit: SliceOrbit
	var patch: Patch
	var depot: Depot
	var field = null

	func try_interact(p: Patch) -> void:
		orbit.try_interact(p)

	func interact_prompt(p: Patch) -> String:
		return interactables.prompt(p.global_position, p.prompt_bill)


class Sites extends OrbitSites:
	pass


## Lumi 1.3 m from the E point of base 2's unbuilt Workbench spot, registered as FarYard does.
func _yard() -> Array:
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.interactables = Interactables.new()
	yard.add_child(yard.interactables)
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.w = yard
	var sites: Sites = autofree(Sites.new())
	sites.so = yard.orbit
	sites.hop = autofree(HubHop.new())
	yard.depot = Depot.new()
	yard.depot.bare = true
	yard.depot.position = Vector3(40, 0, 0)
	yard.add_child(yard.depot)
	yard.depot.set_physics_process(false)
	var cubes := Node3D.new()
	cubes.name = "Cubes"
	yard.add_child(cubes)
	var far := FarYard.new()
	far.sites = sites
	far.so = yard.orbit
	far.planet = "verdance"
	far.set_process(false)
	yard.add_child(far)
	var e := Node3D.new()
	yard.add_child(e)
	far._register_spot(yard.interactables, e, 2, "bench")
	yard.patch = Patch.new()
	yard.patch.world = yard
	yard.patch.input = FeelProbe.FeelInput.new()
	yard.add_child(yard.patch)
	yard.patch.set_physics_process(false)
	yard.patch.position = Vector3(0, 0, 1.3)
	var bale := JunkCube.create(BigNum.from_float(65.0), {})
	yard.add_child(bale)
	yard.patch.pick_up(bale)
	return [yard, far]


func _press_e(p: Patch) -> void:
	(p.input as FeelProbe.FeelInput).interact = true
	p._handle_interact()
	(p.input as FeelProbe.FeelInput).interact = false
	p._update_hints(0.01)


## At 1.8 m (third Mac, Gantry Works, 23 December) the prompt had read "Build here" and a bale still took E.
func test_a_bale_does_not_take_e_from_a_payable_build_spot(how: Array = use_parameters([[true, 1.3], [false, 1.3], [true, 1.8], [false, 1.8], [true, 2.8], [false, 2.8]])) -> void:
	var carrying: bool = how[0]
	var at_z: float = how[1]
	var made: Array = _yard()
	var yard: Yard = made[0]
	var far: FarYard = made[1]
	var p := yard.patch
	var bale: JunkCube = p.carried.front()
	var cost: Dictionary = FarYard.cost("verdance", "bench")
	assert_false(cost.is_empty(), "the Workbench has a price")
	p._update_hints(0.01)
	assert_eq(p.prompt, "place", "too poor to build: E still handles the bale")
	if not carrying:
		_press_e(p)
		await wait_until(func() -> bool: return not bale.carried, 1.0)
		bale.freeze = true
		bale.global_position = Vector3(0, 0, 0.8)
		p._update_hints(0.01)
		assert_eq(p.prompt, "pick_up", "too poor to build: the loose bale keeps E")
	for id: String in cost:
		GameState.add_currency(id, BigNum.from_float(100000.0))
	p.position.z = 3.2
	if not carrying:
		bale.global_position = Vector3(0, 0, 2.6)
	p._update_hints(0.01)
	assert_eq(p.prompt, "place" if carrying else "pick_up", "off the spot the bale can be handled")
	p.position.z = at_z
	p._update_hints(0.01)
	assert_eq(p.prompt, far._prompt(2, "bench"), "on the spot the prompt is the build's")
	_press_e(p)
	assert_true(FarYard.is_built(2, "bench"), "the first E builds the Workbench")
	assert_eq(p.carried.size(), 1 if carrying else 0, "the bale stays where it was")


## The trash bin's spot is free, so it has no price to check: it keeps E the same way.
func test_a_free_build_spot_keeps_e() -> void:
	var yard: Yard = _yard()[0]
	var ia := yard.interactables
	var at := Node3D.new()
	at.position = Vector3(0, 0, -60)
	yard.add_child(at)
	var e: Dictionary = ia.register(at, 3.0, "E   Build the trash bin", func() -> void: pass)
	ia.mark_build(e)
	assert_false(ia.at_build(at.global_position, Vector3.UP), "no price, not marked free")
	ia.mark_build(e, true)
	assert_true(ia.at_build(at.global_position, Vector3.UP), "the free bin comes before a bale")
	assert_true(ia.at_build(at.global_position + Vector3(2.5, 0, 0), Vector3.UP), "at the rim too, where its prompt shows")
	assert_false(ia.at_build(at.global_position + Vector3(3.2, 0, 0), Vector3.UP), "off the spot a bale can be handled")


## A bale that has just come out while Lumi stands on the spot: E still builds.
func test_a_fresh_bale_does_not_take_e_from_the_build() -> void:
	var made: Array = _yard()
	var far: FarYard = made[1]
	var p: Patch = (made[0] as Yard).patch
	var bale: JunkCube = p.carried.front()
	_press_e(p)
	await wait_until(func() -> bool: return not bale.carried, 1.0)
	bale.freeze = true
	bale.global_position = Vector3(0, 0, 0.8)
	p._cubing = 0.3
	p._cube_spawned = true
	p._ejected_bale = bale
	p._update_hints(0.01)
	assert_eq(p.prompt, "pick_up", "too poor to build: the fresh bale has E")
	var cost: Dictionary = FarYard.cost("verdance", "bench")
	for id: String in cost:
		GameState.add_currency(id, BigNum.from_float(100000.0))
	p._update_hints(0.01)
	assert_eq(p.prompt, far._prompt(2, "bench"), "the prompt says what E does")
	_press_e(p)
	assert_true(FarYard.is_built(2, "bench"), "E builds the Workbench")
	assert_true(p.carried.is_empty(), "the bale stays where it was")


class LandingOrbit extends SliceOrbit:
	func at_bench_spot() -> bool:
		return true


## A later planet's landing yard: its first workbench is built with E by its marked spot, also with a bale there.
func test_the_landing_workbench_keeps_e(carrying: bool = use_parameters([true, false])) -> void:
	var yard: Yard = _yard()[0]
	var p := yard.patch
	var bale: JunkCube = p.carried.front()
	p.position.z = 30.0
	if not carrying:
		_press_e(p)
		await wait_until(func() -> bool: return not bale.carried, 1.0)
		bale.freeze = true
		bale.global_position = Vector3(0, 0, 29.4)
	assert_eq(p._at_build_spot(), false, "nothing to build here")
	var so: LandingOrbit = autofree(LandingOrbit.new())
	so.w = yard
	yard.orbit = so
	assert_true(p._at_build_spot(), "E is the workbench's")
	assert_null(p.pickup_target(), "not the bale's")


## At the mail boat's wheel (Lumi's meta "aboard") a second E while the sounding line ran out, or any
## E under way, threw the bale in his arms into the sea.
func test_e_at_a_boats_wheel_never_throws_the_bale_overboard() -> void:
	var made: Array = _yard()
	var yard: Yard = made[0]
	var p := yard.patch
	p.position.z = 20.0  # by nothing that could use E
	p.set_meta("aboard", true)
	p._update_hints(0.01)
	assert_eq(p.prompt, "", "nothing is offered")
	_press_e(p)
	assert_eq(p.carried.size(), 1, "the bale stays in his arms")
	(p.input as FeelProbe.FeelInput).drop = true
	p._handle_interact()
	(p.input as FeelProbe.FeelInput).drop = false
	assert_eq(p.carried.size(), 0, "its own key still puts it down")


func test_ashore_e_still_puts_the_bale_down() -> void:
	var yard: Yard = _yard()[0]
	var p := yard.patch
	p.position.z = 20.0
	p._update_hints(0.01)
	assert_eq(p.prompt, "place")
	_press_e(p)
	assert_eq(p.carried.size(), 0)

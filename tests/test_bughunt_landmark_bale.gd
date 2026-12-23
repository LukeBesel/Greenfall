extends GutTest
## A bale by a far base's landmark took E: pick up, put down, pick up, and the base was never woken
## while Lumi stood at its foot with the work done and the price paid for.

var _r: float
var _purse: Dictionary


func before_each() -> void:
	_r = JunkCube.planet_radius
	JunkCube.planet_radius = 0.0
	_purse = GameState.currencies.duplicate()
	GameState.currencies = {}


func after_each() -> void:
	JunkCube.planet_radius = _r
	GameState.currencies = _purse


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


## Base 2 with its work done or not, and a rocket that can supply it or not.
class Purpose extends HubPurpose:
	var work_done := true
	var limited := false
	var wakes: int = 0

	func _ready() -> void:
		set_process(false)

	func current_step(_i: int) -> Dictionary:
		return {"do": "wake", "done": false} if work_done else {"do": "clean", "done": false, "have": 1, "need": 5}

	func needs_supply_upgrade(_i: int) -> bool:
		return limited

	func wake(_i: int, _free: bool = false) -> bool:
		wakes += 1
		return true


## The landmark's foot at the origin, Lumi `z` m from it, a bale in hand or 0.5 m nearer the foot.
func _yard(carrying: bool, z: float) -> Array:
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.interactables = Interactables.new()
	yard.add_child(yard.interactables)
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.w = yard
	var sites: OrbitSites = autofree(OrbitSites.new())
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
	var hp := Purpose.new()
	hp.sites = sites
	hp.so = yard.orbit
	hp.site = 2
	yard.add_child(hp)
	hp._spot = Node3D.new()
	hp.add_child(hp._spot)
	assert_true(hp._register_spot(), "the landmark has its E entry")
	yard.patch = Patch.new()
	yard.patch.world = yard
	yard.patch.input = FeelProbe.FeelInput.new()
	yard.add_child(yard.patch)
	yard.patch.set_physics_process(false)
	yard.patch.position = Vector3(0, 0, z)
	var bale := JunkCube.create(BigNum.from_float(65.0), {})
	yard.add_child(bale)
	yard.patch.pick_up(bale)
	if not carrying:
		_press_e(yard.patch)
		await wait_until(func() -> bool: return not bale.carried, 1.0)
		bale.freeze = true
		bale.global_position = Vector3(0, 0, z - 0.5)
	yard.patch._update_hints(0.01)
	return [yard.patch, hp]


func _press_e(p: Patch) -> void:
	(p.input as FeelProbe.FeelInput).interact = true
	p._handle_interact()
	(p.input as FeelProbe.FeelInput).interact = false
	p._update_hints(0.01)


func _pay() -> void:
	var cost: Dictionary = HubPlan.wake_cost("verdance")
	assert_false(cost.is_empty(), "waking has a price")
	for id: String in cost:
		GameState.add_currency(id, BigNum.from_float(1.0e9))


func test_a_bale_does_not_take_e_from_a_landmark_that_can_wake(how: Array = use_parameters([[true, 1.0], [false, 1.0], [true, 4.0], [false, 4.0]])) -> void:
	var made: Array = await _yard(how[0], how[1])
	var p: Patch = made[0]
	var hp: Purpose = made[1]
	var bales: int = p.carried.size()
	_pay()
	p._update_hints(0.01)
	assert_eq(p.prompt, hp.landmark_prompt(), "the prompt says what E does")
	_press_e(p)
	assert_eq(hp.wakes, 1, "the first E wakes the landmark")
	assert_eq(p.carried.size(), bales, "the bale stays where it was")


## Until it can be woken with this E, bales are handled at its foot as before.
func test_a_landmark_that_cannot_wake_leaves_e_to_the_bale(why: String = use_parameters(["poor", "work", "rocket", "far"])) -> void:
	for carrying: bool in [true, false]:
		GameState.currencies = {}
		var made: Array = await _yard(carrying, 7.0 if why == "far" else 1.0)
		var p: Patch = made[0]
		var hp: Purpose = made[1]
		if why != "poor":
			_pay()
		hp.work_done = why != "work"
		hp.limited = why == "rocket"
		p._update_hints(0.01)
		assert_eq(p.prompt, "place" if carrying else "pick_up", "%s: E is the bale's" % why)
		_press_e(p)
		assert_eq(hp.wakes, 0, "%s: nothing is woken" % why)

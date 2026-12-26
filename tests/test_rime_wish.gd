extends GutTest
## Rime's last chapter (planet/planets/rime/tales/wish.gd): after the last base the card leads to the old
## crew's drawings, to the Ice Run and down it. The rules of buying and riding are tested with the late works.

const Wish := preload("res://planet/planets/rime/tales/wish.gd")
const Tales := preload("res://planet/planets/rime/tales/tales.gd")


## A run that is standing: only what the chapter asks of it.
class FakeRide:
	extends Node3D
	var on: bool = false

	func busy() -> bool:
		return on

	func foot() -> Vector3:
		return Vector3(3, 0, 4)


var _late: LateWorks
var _tale: Node3D
var _was: Array


func before_each() -> void:
	_was = [PlanetCfg.current, GameState.flags.duplicate(true), GameState.stats.duplicate(true)]
	PlanetCfg.current = "rime"
	GameState.flags = {}
	GameState.stats = {}
	var world := Node3D.new()
	add_child_autofree(world)
	_late = LateWorks.new()
	_late.set_process(false)
	_late.name = "LateWorks"
	world.add_child(_late)
	_late.set_process(false)
	_tale = Wish.new()
	_tale.trail = "wish"
	world.add_child(_tale)
	_tale.set_process(false)
	_tale.world = world


func after_each() -> void:
	PlanetCfg.current = _was[0]
	GameState.flags = _was[1]
	GameState.stats = _was[2]


func test_the_steps_come_after_the_first_stretch_of_cleaning_and_before_the_way_out() -> void:
	var ids: Array = (PlanetFiles.read("rime", "route.json")["objectives"] as Array).map(func(d: Dictionary) -> String: return str(d.get("id", d.get("hubs", ""))))
	var at: int = ids.find("rest")
	assert_eq(ids.slice(at), ["rest", "rime_pct9", "rime_wish_drawings", "rime_wish_run", "rime_wish_ride", "rime_exit"])
	assert_true(Tales.CHAPTERS.has("wish"), "the card's marker knows the chapter")


func test_a_run_that_stands_already_counts() -> void:
	_tale._tend()
	assert_eq(_tale.counted(Wish.BUILT), 0)
	LateWorks.state()[Wish.WORK] = 1
	_tale._tend()
	assert_eq(_tale.counted(Wish.BUILT), 1, "also one that was bought before the card asked")
	assert_eq(_tale.counted(Wish.RIDDEN), 0)


func test_the_ride_counts_when_he_is_down() -> void:
	var ride := FakeRide.new()
	_late.add_child(ride)
	_late.works[Wish.WORK] = {"ride": ride, "root": null, "body": null, "stage": 1}
	assert_eq(_tale._mark({"part": "ride"}), ride.foot(), "the marker stands where he gets on")
	ride.on = true
	_tale._tend()
	assert_eq(_tale.counted(Wish.RIDDEN), 0, "not while he is on it")
	ride.on = false
	_tale._tend()
	assert_eq(_tale.counted(Wish.RIDDEN), 1)


func test_the_run_costs_ice_and_nothing_else() -> void:
	var first: Dictionary = LateWorks.def(Wish.WORK, "rime")["stages"][0]["cost"]
	assert_eq(first.keys(), ["cubes"])
	assert_between(float(first["cubes"]), 10.0e6, 20.0e6, "a real part of the 26 to 49M a test player has by then, and four minutes' income when the purse is empty")

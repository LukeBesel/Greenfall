extends GutTest
## Rime's last chapter (planet/planets/rime/tales/wish.gd): after the last base the card leads to the old
## crew's drawings, to the Ice Run and down it. The rules of buying and riding are tested with the late works.

const Wish := preload("res://planet/planets/rime/tales/wish.gd")
const Tales := preload("res://planet/planets/rime/tales/tales.gd")
const Run := preload("res://planet/late/rime/ice_run_root.gd")
const RealRide := preload("res://systems/late/late_ride.gd")


class World extends Node3D:
	var patch := Node3D.new()
	var objectives: Objectives


class Works extends LateWorks:
	func desk(_id: String) -> Transform3D:
		return Transform3D(Basis(), Vector3(12, 0, 18))


## A run that is standing: only what the chapter asks of it.
class FakeRide:
	extends Node3D
	signal ended
	var on: bool = false

	func busy() -> bool:
		return on

	func foot() -> Vector3:
		return Vector3(3, 0, 4)


var _world: World
var _late: LateWorks
var _tale: Node3D
var _was: Array


func before_each() -> void:
	_was = [PlanetCfg.current, GameState.flags.duplicate(true), GameState.stats.duplicate(true)]
	PlanetCfg.current = "rime"
	GameState.flags = {}
	GameState.stats = {}
	_world = World.new()
	add_child_autofree(_world)
	_world.add_child(_world.patch)
	_late = Works.new()
	_late.set_process(false)
	_late.name = "LateWorks"
	_world.add_child(_late)
	_late.set_process(false)
	_tale = Wish.new()
	_tale.trail = "wish"
	_world.add_child(_tale)
	_tale.set_process(false)
	_tale.world = _world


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


func _run() -> FakeRide:
	var run := Run.new()
	_late.add_child(run)
	run.transform = Transform3D(Basis(Vector3.RIGHT, 0.8), Vector3(10, 400, -20))
	var ride := FakeRide.new()
	run.add_child(ride)
	_late.works[Wish.WORK] = {"ride": ride, "root": run, "body": null, "stage": 1}
	LateWorks.state()[Wish.WORK] = 1.0
	_world.patch.global_position = run.to_global(Run.LIFT)
	return ride


func _land(ride: FakeRide) -> void:
	var run := ride.get_parent() as Run
	var line: Curve3D = run.ride_path()
	_world.patch.global_position = run.to_global(line.sample_baked(line.get_baked_length()) + Vector3.LEFT)
	ride.on = false
	ride.ended.emit()


func test_the_ride_counts_when_he_is_down() -> void:
	var ride := _run()
	assert_eq(_tale._mark({"part": "ride"}), ride.foot(), "the marker stands where he gets on")
	ride.on = true
	_tale._tend()
	assert_eq(_tale.counted(Wish.RIDDEN), 0, "not while he is on it")
	_land(ride)
	assert_eq(_tale.counted(Wish.RIDDEN), 1, "a save before the next poll already holds the landing")
	_tale._tend()
	assert_eq(_tale.counted(Wish.RIDDEN), 1)


func test_a_ride_before_the_drawings_card_counts() -> void:
	var ride := _run()
	ride.on = true
	_tale._poll()
	assert_eq(_tale.counted(Wish.RIDDEN), 0)
	_land(ride)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.stats))
	assert_eq(int(saved.get(Wish.RIDDEN, 0)), 1)


func test_an_interrupted_ride_does_not_finish_the_card(how: String = use_parameters(["gone", "replaced", "back at lift"])) -> void:
	var ride := _run()
	ride.on = true
	_tale._tend()
	match how:
		"gone":
			ride.free()
		"replaced":
			_run()
			_land(ride)  # the old model ends as the new one takes its place
		"back at lift":
			ride.on = false
			ride.ended.emit()
	_tale._tend()
	assert_eq(_tale.counted(Wish.RIDDEN), 0)
	var retry := _run()
	retry.on = true
	_tale._tend()
	_land(retry)
	assert_eq(_tale.counted(Wish.RIDDEN), 1, "the next real landing still counts")


func test_the_card_never_sends_him_to_buy_stage_two() -> void:
	var ride := _run()
	_tale._asleep = false
	var build := {"part": "build"}
	var down := {"part": "ride"}
	assert_null(_tale._mark(build), "the first stage is paid")
	assert_eq(_tale.trail_bot(build), {})
	_late.works[Wish.WORK]["ride"] = null
	assert_null(_tale._mark(down), "the lift is not ready")
	assert_eq(_tale.trail_bot(down), {})
	_late.works[Wish.WORK]["ride"] = ride
	_late.filming = true
	assert_eq(_tale.trail_bot(down), {})
	_late.filming = false
	assert_eq(_tale.trail_bot(down), {"pos": ride.foot(), "press": true})
	ride.on = true
	assert_eq(_tale.trail_bot(down), {}, "no press that skips the ride")


class RideStage extends "res://tools/late_ride_test.gd":
	func _run() -> void:  # use its little round world only
		pass


func test_only_a_real_landing_counts_even_if_the_lift_is_skipped() -> void:
	var radius: float = JunkCube.planet_radius
	var orbit: Dictionary = GameState.orbit
	var stage := RideStage.new()
	JunkCube.planet_radius = stage.R
	add_child_autofree(stage)
	await stage._set_up(Vector3(0.42, 0.61, -0.35).normalized(), 0.8, true)
	var frame: Transform3D = stage.model.transform
	stage.model.free()
	stage.model = Run.new()
	stage.model.transform = frame
	stage.w.add_child(stage.model)
	stage.ride = RealRide.attach(stage.w, stage.model)
	stage._to_foot()
	_late.reparent(stage.w)
	_tale.world = stage.w
	_late.works[Wish.WORK] = {"ride": stage.ride, "root": stage.model, "body": null, "stage": 1}
	LateWorks.state()[Wish.WORK] = 1
	assert_true(bool(stage.ride.call("start")))
	_tale._tend()
	stage.model.hide()
	stage.ride.call("_process", 0.05)
	_tale._tend()
	assert_eq(_tale.counted(Wish.RIDDEN), 0, "the hidden model put him back at the lift")
	stage.model.show()
	assert_true(bool(stage.ride.call("start")))
	_tale._tend()
	stage.ride.call("finish")
	stage.ride.call("_process", 0.4)
	assert_false(bool(stage.ride.call("busy")))
	assert_eq(_tale.counted(Wish.RIDDEN), 1, "the skip put him on the landing")
	JunkCube.planet_radius = radius
	GameState.orbit = orbit


func test_the_run_costs_ice_and_nothing_else() -> void:
	var first: Dictionary = LateWorks.def(Wish.WORK, "rime")["stages"][0]["cost"]
	assert_eq(first.keys(), ["cubes"])
	assert_between(float(first["cubes"]), 10.0e6, 20.0e6, "a real part of the 26 to 49M a test player has by then, and four minutes' income when the purse is empty")

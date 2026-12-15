extends GutTest
## [F040] Narrow passages for the real robot body at different frame times and speed tiers.
## The bench is tools/fable/f040/passage_bench.gd, the report docs/fable/F040.md. These tests
## hold what was measured with the game's own constants: a straight passage needs no spare
## room at any frame time, and a turn round a wall's end is safe from 2.0 m of route clearance.
##
## The full table: F040_WIDE=1 godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_040.gd -gexit

const Bench := preload("res://tools/fable/f040/passage_bench.gd")

## Verdance's ground crew with each type's speed at tiers 0, 1 and its top (data/robots.json).
const TYPES: Array[String] = ["scoopie", "haulbug"]
const FRAMES: Array[float] = [1.0 / 120.0, 1.0 / 60.0, 1.0 / 30.0, 0.1]
const HITCHES: Array[float] = [0.25, 0.5]
const TURNS: Array[Vector2] = [Vector2(-9.0, -2.0), Vector2(-9.0, -6.0), Vector2(-4.0, -9.0)]
const SAFE_TURN_M := 2.0

var radius: float


func before_all() -> void:
	radius = SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M).radius_m


func speeds(type_id: String) -> Array:
	return [SphereRobotKinds.speed(type_id, 0), SphereRobotKinds.speed(type_id, 1), SphereRobotKinds.top_speed(type_id)]


func test_a_straight_passage_as_wide_as_the_body_is_clean_at_every_frame_time() -> void:
	var bench := Bench.new(self, radius)
	for type_id: String in TYPES:
		for clear: float in [0.0, 0.1, 0.3]:
			assert_eq(bench.worst(type_id, speeds(type_id), FRAMES + HITCHES, "gap", clear), ".", "%s, %.1f m to spare" % [type_id, clear])


func test_a_turn_round_a_wall_end_is_clean_from_two_metres_of_clearance() -> void:
	for from: Vector2 in TURNS:
		var bench := Bench.new(self, radius)
		bench.corner_from = from
		for type_id: String in TYPES:
			for clear: float in [SAFE_TURN_M, 2.5, 3.0, 4.0]:
				assert_eq(bench.worst(type_id, speeds(type_id), FRAMES, "corner", clear), ".", "%s from %s, %.1f m" % [type_id, from, clear])


func test_no_run_ends_trapped() -> void:
	var bench := Bench.new(self, radius)
	for type_id: String in TYPES:
		for clear: float in [0.0, 0.4, 0.8, 1.2, 1.6]:
			assert_ne(bench.worst(type_id, speeds(type_id), [1.0 / 60.0, 0.1], "corner", clear), "x", "%s, %.1f m" % [type_id, clear])


## The bench must see a robot go through a wall: a waypoint passed absurdly early.
func test_the_bench_catches_a_robot_sent_through_the_wall() -> void:
	var bench := Bench.new(self, radius)
	bench.pass_open_m = 12.0
	bench.pass_tight_m = 12.0
	var r := bench.run("haulbug", 6.0, 1.0 / 60.0, "corner", 1.0)
	assert_eq(r.verdict, "through")
	assert_lt(float(r.worst), -0.3, "and the body was well inside a disc")


func test_wide_table() -> void:
	if OS.get_environment("F040_WIDE") == "":
		pass_test("set F040_WIDE=1 for the table")
		return
	var clears: Array[float] = [0.0, 0.2, 0.4, 0.6, 0.8, 1.0, 1.2, 1.4, 1.6, 1.8, 2.0, 2.2, 2.5, 3.0, 4.0]
	for passes: Array in [[SphereCrew.PASS_M, SphereCrew.PASS_TIGHT_M], [2.5, 2.5], [1.5, 1.5]]:
		for from: Vector2 in TURNS:
			var bench := Bench.new(self, radius)
			bench.pass_open_m = passes[0]
			bench.pass_tight_m = passes[1]
			bench.corner_from = from
			for type_id: String in TYPES:
				var row := ""
				var need := 0.0
				for c: float in clears:
					var w := bench.worst(type_id, speeds(type_id), FRAMES, "corner", c)
					row += " %.1f:%s" % [c, w]
					if w != ".":
						need = INF if c == clears[-1] else clears[clears.find(c) + 1]
				print("[f040] pass %.1f/%.1f from %s %s: clean from %.1f m |%s" % [passes[0], passes[1], from, type_id, need, row])
	var bench := Bench.new(self, radius)
	for type_id: String in TYPES:
		for dt: float in FRAMES + HITCHES:
			var row := ""
			for c: float in clears:
				row += " %.1f:%s" % [c, bench.worst(type_id, speeds(type_id), [dt], "corner", c)]
			print("[f040] frame %.4f s %s 90 degrees:%s" % [dt, type_id, row])
	pass_test("table printed")

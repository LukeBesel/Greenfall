extends GutTest
## [F039] Spatial queries under clustered buildings at all 38 Verdance bases against brute
## force, and the crew's routes on the same ground against Dijkstra. The tool is
## tools/fable/f039/query_stress.gd, the report docs/fable/F039.md.
##
## The table for the unchanged crew too:
##   F039_WIDE=1 godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_039.gd -gexit

const Fixture := preload("res://systems/fable/f036/bank_fixture.gd")
const Stress := preload("res://tools/fable/f039/query_stress.gd")
const Joined := preload("res://systems/fable/f039/joined_pockets_crew.gd")

const BOXES := 40  # per base

var fx: Fixture
var _flags: Dictionary


func before_all() -> void:
	fx = Fixture.new()
	fx.build(self)


func after_all() -> void:
	fx.free_all()


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = {Bellford.FLAG_FIXED: true}


func after_each() -> void:
	GameState.flags = _flags


func _built(kind: GDScript, stress: Stress) -> SphereCrew:
	var crew := fx.crew(self, kind)
	crew.hubs = fx.globe.planet.hubs
	for h: int in crew.hubs.size():
		crew.set_obstacles("site%d" % h, stress.buildings(crew.hubs[h], BOXES))
	return crew


func _all_routes(crew: SphereCrew, stress: Stress, pairs: int) -> Dictionary:
	var total := {"pairs": 0, "strict": 0, "loose": 0, "none": 0, "wrong": 0, "gave_up": 0, "worst_ms": 0.0, "total_ms": 0.0, "examples": []}
	for hub: int in crew.hubs:
		var r := stress.routes(crew, hub, pairs)
		for k: String in ["pairs", "strict", "loose", "none", "wrong", "gave_up", "total_ms"]:
			total[k] += r[k]
		total.worst_ms = maxf(total.worst_ms, r.worst_ms)
		(total.examples as Array).append_array(r.examples)
	return total


func test_indexed_lookups_equal_brute_force_at_every_base() -> void:
	var stress := Stress.new(fx, 39)
	var hubs := fx.globe.planet.hubs
	assert_eq(hubs.size(), 38)
	var swarm := SphereSwarm.new(fx.globe.surface)
	var per := {}
	for hub: int in hubs:
		per[hub] = stress.buildings(hub, BOXES)
		swarm.obstacles.append_array(per[hub])
	assert_gt(swarm.obstacles.size(), 20000, "far past the 48 discs where the bucket index starts")
	for hub: int in hubs:
		assert_eq(stress.near_mismatches(swarm, hub, 40), 0, "obstacles_near round base %d" % hub)
		for margin: float in [2.0, 0.0, -2.0]:
			assert_eq(stress.blocked_mismatches(hub, per[hub], margin), 0, "blocked_cells at base %d, margin %.1f" % [hub, margin])


## Fails on the unchanged crew: 17 of 456 trips go through blocked hexes although a strict route
## exists (docs/fable/F039.md).
func test_routes_are_strict_and_shortest_with_joined_pockets() -> void:
	var stress := Stress.new(fx, 39)
	var crew := _built(Joined, stress)
	var r := _all_routes(crew, stress, 12)
	assert_gt(int(r.pairs), 400)
	assert_eq(int(r.gave_up), 0, str((r.examples as Array).slice(0, 4)))
	assert_eq(int(r.wrong), 0, str((r.examples as Array).slice(0, 4)))
	assert_lt(float(r.worst_ms), 250.0, "one route stays far under a quarter second even on a slow machine")
	crew.free()


## The mechanism by itself: open land on both sides of a flood's 1200 m limit is one pocket.
func test_land_on_both_sides_of_a_flood_limit_is_one_pocket() -> void:
	var grid := fx.globe.grid
	for kind: GDScript in [Joined]:
		var crew := fx.crew(self, kind)
		crew.hubs = fx.globe.planet.hubs
		crew.blocked[grid.neighbors(fx.home)[0]] = true  # pockets are only asked about when something is blocked
		var near := -1
		var far := -1
		for c: int in grid.cells_within(grid.centers[fx.home], 1500.0):
			if fx.globe.cells.state[c] == 5 or crew.blocked.has(c):
				continue
			var d := grid.distance_m(c, fx.home)
			if d > 1100.0 and d < 1180.0 and near < 0:
				near = c
			if d > 1230.0 and d < 1300.0 and far < 0 and near >= 0 and grid.distance_m(c, near) < 160.0:
				far = c
		assert_gte(far, 0, "two open hexes either side of the limit")
		if far < 0:
			crew.free()
			continue
		assert_gte(crew._pocket_of(fx.home), 0, "the first flood starts at the pad")
		var by_land := stress_shortest(crew, near, far)
		assert_lt(by_land, INF, "joined by open land")
		assert_eq(crew._pocket_of(near), crew._pocket_of(far))
		assert_true(crew._strict_way(near, far))
		crew.free()


func stress_shortest(crew: SphereCrew, a: int, b: int) -> float:
	return Stress.new(fx, 1).shortest(crew, a, b, 2000.0)


func test_wide_table() -> void:
	if OS.get_environment("F039_WIDE") == "":
		pass_test("set F039_WIDE=1 for the table")
		return
	for row: Array in [["unchanged crew", null], ["joined pockets", Joined]]:
		var stress := Stress.new(fx, 39)
		var crew := _built(row[1], stress)
		var r := _all_routes(crew, stress, 12)
		print("[f039] %s: %d trips, %d strict, %d through blocked hexes, %d with no route, %d gave up a strict route that exists, %d not shortest; worst route %.1f ms, mean %.2f ms; %d blocked hexes, %d pocket numbers" % [
			row[0], r.pairs, r.strict, r.loose, r.none, r.gave_up, r.wrong, r.worst_ms, float(r.total_ms) / maxf(float(r.pairs), 1.0), crew.blocked.size(), crew._pocket_n])
		for e: String in (r.examples as Array).slice(0, 5):
			print("[f039]   ", e)
		crew.free()
	pass_test("table printed")

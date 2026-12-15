extends GutTest
## [F146] Dry routes from Bellford's bank edges to the Garden Row service lane, on the real
## Verdance survey (seed 4471). The game's bearing is walked a metre at a time and judged by a
## shortest-dry-way oracle. docs/fable/F146.md has the full counts (every edge, every bank cell,
## two more seeds); this file keeps a spread sample so it runs in about a minute.

const Fixture := preload("res://systems/fable/f146/journey_fixture.gd")
const Oracle := preload("res://systems/fable/f146/dry_oracle.gd")
const Follower := preload("res://systems/fable/f146/turn_follower.gd")
const Probe := preload("res://systems/fable/f146/bearing_probe.gd")
const LaneField := preload("res://systems/fable/f146/lane_field.gd")

var fx: Fixture


func before_all() -> void:
	fx = Fixture.new()
	fx.build(self)


func after_all() -> void:
	fx.restore()


func _count(res: Dictionary, suffix: String) -> int:
	var n := 0
	for k: String in res.counts:
		if k.ends_with(suffix):
			n += int(res.counts[k])
	return n


func test_the_real_opening_has_a_lane_and_two_banks() -> void:
	assert_true(fx.has_lane, "the service lane is laid on seed 4471")
	var edges: Dictionary = fx.bank_edges()
	assert_gt((edges.west as PackedInt32Array).size(), 100)
	assert_gt((edges.east as PackedInt32Array).size(), 50)


func test_oracle_distances_are_real_walks() -> void:
	fx.open_bridge(true)
	var oracle := Oracle.new(fx.globe, fx.town, fx.home)
	oracle.solve(true)
	assert_gt(oracle.sources.size(), 20, "lane cells found")
	var edges: Dictionary = fx.bank_edges()
	for bank: String in ["west", "east"]:
		var list: PackedInt32Array = edges[bank]
		for i: int in range(0, list.size(), 9):
			var way := oracle.way(list[i])
			if way.is_empty():
				continue
			var deck := 0
			for k: int in range(1, way.size()):
				assert_true(fx.dry(way[k]), "every cell on the way is dry")
				if oracle.crosses_deck(way[k - 1], way[k]):
					deck += 1
				else:
					assert_true(fx.globe.grid.neighbors(way[k - 1]).has(way[k]), "steps join neighbours")
			assert_eq(deck, 1 if bank == "east" else 0, "%s cell %d crosses the deck exactly when it must" % [bank, list[i]])
			assert_true(fx.globe.terrain.on_service_road(fx.globe.grid.centers[way[way.size() - 1]]), "ends on the lane")
	# With the bridge down the east bank is still joined to the lane round the river's end.
	oracle.solve(false)
	var east: PackedInt32Array = edges.east
	assert_gt(oracle.metres(east[0]), 1000.0, "a long dry way round, not none")
	assert_lt(oracle.metres(east[0]), INF)


func test_bridge_open_the_games_bearing_reaches_the_lane_from_both_banks() -> void:
	var res: Dictionary = Probe.run(fx, true, false, Callable(), 6)
	assert_gt(res.rows.size(), 40)
	assert_eq(_count(res, " lane"), res.rows.size(), "no water, cycle or stall: %s" % [res.counts])


## REPRODUCTION of the open defect (docs/fable/F146.md). When the game's bearing is fixed this
## test fails: delete it then, the next test holds the requirement.
func test_bridge_down_the_games_bearing_walks_east_bank_starts_into_the_wend() -> void:
	var res: Dictionary = Probe.run(fx, false, false, Callable(), 12)
	assert_eq(int(res.counts.get("west lane", 0)), _count(res, " lane"), "the west bank is unaffected")
	assert_gt(int(res.counts.get("east water", 0)), 0, "east starts are aimed across the river")
	assert_eq(int(res.counts.get("east lane", 0)), 0)


func test_lane_field_bearing_stays_dry_with_the_bridge_down_and_open() -> void:
	var field := LaneField.new(fx.globe, fx.town, fx.home)
	for open: bool in [false, true]:
		var res: Dictionary = Probe.run(fx, open, false, Probe.field_heading(fx, field), 12)
		assert_eq(_count(res, " lane"), res.rows.size(), "bridge open %s: %s" % [open, res.counts])
		for r: Dictionary in res.rows:
			assert_lt(float(r.walked_m), float(r.oracle_m) * 1.05 + 20.0, "no longer than the shortest dry way")


func test_lane_field_metres_fall_on_every_step_of_its_own_bearing() -> void:
	fx.open_bridge(false)
	var field := LaneField.new(fx.globe, fx.town, fx.home)
	field.refresh(false)
	var east: PackedInt32Array = fx.bank_edges().east
	var pos := fx.ground(east[east.size() / 2])
	var straight := pos.distance_to(fx.pad)
	var left := field.metres(pos)
	assert_gt(left, straight * 0.9, "the walk is no shorter than the crow's line to the lane's end")
	var follower := Follower.new(fx.globe, fx.pad)
	var rises := 0
	for i: int in 600:
		var to: Variant = follower.floor_at(pos.move_toward(field.heading(pos, fx.pad), 1.0))
		assert_not_null(to, "dry underfoot")
		if to == null:
			break
		pos = to
		var now := field.metres(pos)
		if now > left + 0.6:
			rises += 1
		left = now
	assert_lt(rises, 12, "the number counts down, bar a hex-edge wobble (%d rises in 600 m)" % rises)


func test_lane_field_rebuilds_only_when_the_bridge_changes() -> void:
	var field := LaneField.new(fx.globe, fx.town, fx.home)
	field.refresh(false)
	var first := field.oracle.expanded
	field.oracle.expanded = -1
	field.refresh(false)
	assert_eq(field.oracle.expanded, -1, "no second search")
	field.refresh(true)
	assert_gt(field.oracle.expanded, first - 1, "a new search when the deck opens")
	var east: PackedInt32Array = fx.bank_edges().east
	field.refresh(false)
	var round_m := field.metres(fx.ground(east[0]))
	field.refresh(true)
	assert_lt(field.metres(fx.ground(east[0])), round_m, "the deck shortens the east bank's walk")


## Lucas's call (15 Dec 2026): bridge down, the arrow points at the bridge.
func test_bridge_down_east_bank_starts_are_led_dry_to_the_bridge_end() -> void:
	fx.open_bridge(false)
	var field := LaneField.new(fx.globe, fx.town, fx.home)
	var follower := Follower.new(fx.globe, fx.pad)
	var span: Dictionary = fx.town.geo["bridge"]
	var end := fx.town.world_at((fx.town.geo["N"] as Vector2) * (float(span.b) + 3.0))
	var east: PackedInt32Array = fx.bank_edges().east
	var heading := func(here: Vector3) -> Vector3: return field.bridge_first(here)
	var led := 0
	var oracle := Oracle.new(fx.globe, fx.town, fx.home)
	oracle.solve(false)
	for i: int in range(0, east.size(), 6):
		if oracle.metres(east[i]) == INF:
			continue  # a river island: no dry way to anywhere
		var start := fx.ground(east[i])
		assert_ne(field.bridge_first(start), Vector3.INF)
		var got: Dictionary = follower.walk(start, heading, 1500.0)
		assert_eq(got.end, "stall", "cell %d stops at the aim, not at water (%s)" % [east[i], got.end])
		assert_lt((got.at as Vector3).distance_to(end), 1.5, "cell %d ends at the bridge's east end" % east[i])
		led += 1
	assert_gt(led, 10)
	var west: PackedInt32Array = fx.bank_edges().west
	assert_eq(field.bridge_first(fx.ground(west[0])), Vector3.INF, "the west bank keeps the game's bearing")
	fx.open_bridge(true)
	assert_eq(field.bridge_first(fx.ground(east[0])), Vector3.INF, "and so does an open bridge")

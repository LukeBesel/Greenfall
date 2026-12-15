extends GutTest
## [F037] Detours on steep ground, round the Wend's bends and with the yard beside a pole: a
## crew record driven along the real route never goes over water, never changes bank except on
## the deck, and never moves faster than its speed (a straight line through the planet would).
## Bellford is built on four planet seeds: the game's own (4471), 146 (the pad 2.8 degrees from
## the south pole), 25 (3.2 degrees from the north pole) and 19 (58 degrees south). The audit is
## tools/fable/f037/route_audit.gd, the report docs/fable/F037.md. No defect was found.

const Fixture := preload("res://systems/fable/f036/bank_fixture.gd")
const Audit := preload("res://tools/fable/f037/route_audit.gd")

const SEEDS: Array[int] = [4471, 146, 25, 19]
const TRIPS := 10  # per kind: 4 kinds a seed

var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = {}


func after_each() -> void:
	GameState.flags = _flags


func test_routes_stay_dry_on_their_bank_and_on_the_surface() -> void:
	var hand := 0
	for seed_value: int in SEEDS:
		var fx := Fixture.new()
		fx.build(self, seed_value)
		var audit := Audit.new(fx, self)
		var crew := fx.crew(self)
		GameState.flags[Bellford.FLAG_FIXED] = true
		var lanes := audit.lane_faults(crew)
		var this_hand := int((lanes.pop_back() as String).get_slice(" ", 1))
		assert_eq(lanes, [] as Array[String], "seed %d: lanes" % seed_value)
		if hand == 0:
			hand = this_hand
		assert_eq(this_hand, hand, "seed %d: traffic keeps to the same hand as on the game's planet" % seed_value)
		var plan := audit.trips(seed_value, TRIPS)
		var longest := 0.0
		for trip: Array in plan:
			var r := audit.drive(crew, trip[0], trip[1])
			assert_true(r.routed, "seed %d: a route %d -> %d with the bridge open" % [seed_value, trip[0], trip[1]])
			assert_eq(r.faults, [] as Array[String], "seed %d" % seed_value)
			if r.routed:
				longest = maxf(longest, float(r.driven) / maxf(float(r.straight), 1.0))
		assert_gt(longest, 1.5, "seed %d: the trips include real detours" % seed_value)
		GameState.flags[Bellford.FLAG_FIXED] = false
		crew._forget_roads(fx.home)
		for trip: Array in plan:
			var r := audit.drive(crew, trip[0], trip[1])
			if crew.crossing.crosses(trip[0], trip[1]):
				assert_false(r.routed, "seed %d: no route %d -> %d with the bridge down" % [seed_value, trip[0], trip[1]])
			else:
				assert_true(r.routed, "seed %d: a route %d -> %d on one bank" % [seed_value, trip[0], trip[1]])
				assert_eq(r.faults, [] as Array[String], "seed %d, bridge down" % seed_value)
		crew.free()
		fx.free_all()


## The audit must see the faults it looks for: a record sent straight over the Wend.
func test_the_audit_catches_a_straight_line_over_the_river() -> void:
	var fx := Fixture.new()
	fx.build(self)
	var audit := Audit.new(fx, self)
	var crew := fx.crew(self)
	var grid := fx.globe.grid
	var west := fx.bank_cells(false)
	var east := fx.bank_cells(true)
	var a := west[west.size() / 2]
	var b := east[east.size() / 2]
	var rec := {"dir": grid.centers[a], "goal": grid.centers[b], "path": [], "speed": 3.2}
	var wet := 0
	var changes := 0
	var side := audit.west_side(rec["dir"])
	for i: int in 4000:
		if rec["goal"] == Vector3.ZERO:
			break
		SphereCrewSim.advance(rec, Audit.DT, grid.radius_m)
		wet += int(fx.globe.cells.state[grid.cell_at(rec["dir"])] == 5 and not crew.crossing.on_deck(rec["dir"]))
		if audit.west_side(rec["dir"]) != side:
			side = not side
			changes += 1
	assert_gt(wet, 0, "the straight line is over water")
	assert_eq(changes % 2, 1, "and ends on the other bank")
	assert_true(crew.route(a, b).is_empty(), "the crew itself refuses it with the bridge down")
	crew.free()
	fx.free_all()

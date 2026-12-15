extends GutTest
## F216: where a Skimmer's load comes ashore on the real Wend (seed 4471).
## The prototype (systems/fable/f216/handoff.gd, not wired) picks the bank
## that minimizes water plus road distance; every point is proven reachable
## with the crew's own hauler routes.

const Fixture := preload("res://tools/fable/f216/wend_fixture.gd")
const Handoff := preload("res://systems/fable/f216/handoff.gd")
const Audit := preload("res://tools/fable/f216/audit.gd")
const RiverRun := preload("res://tools/fable/f216/river_run.gd")

var fx: Fixture


func before_all() -> void:
	fx = Fixture.new()
	fx.build(self)


func after_all() -> void:
	fx.free_all()


func before_each() -> void:
	fx.hold()


func after_each() -> void:
	fx.release()


func _crew(open: bool) -> SphereCrew:
	var crew := fx.new_crew(open)
	add_child_autofree(crew)
	return crew


func test_every_water_cell_has_a_bank_a_driver_can_reach() -> void:
	for open: bool in [false, true]:
		var crew := _crew(open)
		var h := Handoff.new().attach(crew, fx.home).build()
		var waters := fx.waters(crew)
		assert_gt(waters.size(), 80)
		var routes := {}
		for c: int in waters:
			var k := h.point(c)
			assert_gte(k, 0, "water cell %d has a point" % c)
			if k < 0:
				continue
			if not routes.has(k):
				routes[k] = Audit.road_m(crew, fx.home, k)
				assert_ne(int(crew.cells.state[k]), 5, "bank %d is dry" % k)
				assert_true(h.usable(k), "bank %d passes the crew's own bank rules" % k)
				assert_gte(float(routes[k]), 0.0, "a real hauler route from the scale ends on bank %d" % k)
				if not open:
					assert_false(crew.crossing.east.has(k), "bridge closed: never the far bank")
			assert_gte(Audit.water_m(crew, c, k), 0.0, "bank %d is on the water of cell %d" % [k, c])
		# The exact spots: dry, off the deck, on the hub's roads.
		for c: int in [waters[0], waters[waters.size() / 2], waters[-1]]:
			var at := h.slot(c)
			var cell := crew.grid.cell_at(at)
			assert_ne(int(crew.cells.state[cell]), 5)
			assert_true(crew.can_haul(fx.home, cell))
			assert_false(crew.crossing.on_deck(at))


func test_never_longer_in_total_and_much_less_road_with_the_bridge_open() -> void:
	for open: bool in [false, true]:
		var crew := _crew(open)
		var a := Audit.run(fx, crew, Handoff.new().attach(crew, fx.home))
		assert_eq(int(a["worse"]), 0, "no cell where water + road is longer than the crew's rule")
		assert_eq(int(a["new_unreach"]), 0)
		assert_eq(int(a["no_point"]), 0)
		if open:
			assert_lt(float(a["new_land"]), float(a["base_land"]) * 0.8, "over a fifth less road to the scale")
			assert_gt(float(a["worst_gain"]), 150.0, "the worst cell saves over 150 m")


func test_the_field_follows_the_bridge() -> void:
	var crew := _crew(false)
	var h := Handoff.new().attach(crew, fx.home).build()
	var east_road_before := 0
	for k: int in h.road:
		if crew.crossing.east.has(k):
			east_road_before += 1
	assert_eq(east_road_before, 0, "bridge closed: no road on the far bank")
	GameState.flags[Bellford.FLAG_FIXED] = true
	var c: int = fx.waters(crew)[0]
	assert_gte(h.point(c), 0)
	assert_true(h.bridge_open, "the field was rebuilt for the repaired bridge")
	var east_road := 0
	for k: int in h.road:
		if crew.crossing.east.has(k):
			east_road += 1
	assert_gt(east_road, 0, "the far bank is on the roads now")


func test_weights_move_the_point_and_keep_it_reachable() -> void:
	var crew := _crew(true)
	var near := Handoff.new().attach(crew, fx.home)
	near.water_weight = 1000.0  # water costs everything: the nearest bank through water
	near.build()
	var round_trip := Handoff.new().attach(crew, fx.home)
	round_trip.land_weight = 2.0  # a driver comes and goes
	round_trip.build()
	var plain := Handoff.new().attach(crew, fx.home).build()
	var near_road := 0.0
	var plain_road := 0.0
	var trip_road := 0.0
	for c: int in fx.waters(crew):
		near_road += float(near.field[c]["land_m"])
		plain_road += float(plain.field[c]["land_m"])
		trip_road += float(round_trip.field[c]["land_m"])
		assert_true(round_trip.usable(round_trip.point(c)))
	assert_gt(near_road, plain_road, "nearest-bank is the longer road")
	assert_lte(trip_road, plain_road + 0.5, "weighting the road more never lengthens it")


func test_half_an_hour_with_the_bridge_repaired_one_driver() -> void:
	var out := {}
	for use: bool in [false, true]:
		seed(216)
		var crew := fx.new_crew(true)
		add_child(crew)
		var r := RiverRun.new()
		r.start(fx, crew, 2, 1, 0, use)
		r.run(1800.0)
		for b: Dictionary in crew.bales:
			assert_ne(int(crew.cells.state[int(b["cell"])]), 5, "no load left in the water")
			assert_true(crew.can_haul(fx.home, int(b["cell"])), "every waiting load can be driven home")
		out[use] = [r.pressed, r.delivered(), r.waiting(), crew.cashed]
		gut.p("%s: %s" % ["prototype" if use else "crew rule", r.line()])
		crew.free()
	assert_eq(out[true][0], out[false][0], "the boats press the same loads")
	assert_gt(float(out[true][1]), float(out[false][1]) * 1.25, "over a quarter more loads reach the scale")
	assert_lt(int(out[true][2]), int(out[false][2]), "fewer loads left waiting")
	assert_gt(float(out[true][3]), float(out[false][3]))

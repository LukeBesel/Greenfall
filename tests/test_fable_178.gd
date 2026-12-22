extends GutTest
## F178: a painted order that touches dirty ground no robot can reach.
## Report: docs/fable/F178.md. Table: tools/fable/f178/measure.gd.

const Probe := preload("res://systems/fable/f178/island_probe.gd")
const Rule := preload("res://systems/fable/f178/island_rule.gd")

var g: SphereGrid


func before_all() -> void:
	g = Probe.new_grid()


func _pond(rule: String, out: int, robots: int = 2, on_island: int = 2) -> Probe:
	var p := Probe.new()
	add_child_autofree(p.build(g, rule, 178))
	p.add_island(out, 3)
	p.paint_across(4, on_island)
	for k: int in robots:
		p.crew.spawn("scoopie", 0, p.shore[k % p.shore.size()], Probe.HUB)
	return p


## Counterexample: four shore tiles, one water tile and two island tiles in one stroke.
func test_today_the_order_never_finishes() -> void:
	var p := _pond("base", 5)
	p.step(3600.0)
	assert_eq(p.dirty_in(p.shore), 0, "every tile the crew can reach was cleaned")
	assert_eq(p.finished.size(), 0, "but the order never reports finished")
	assert_eq(p.paint_left(), p.stroke.size(), "all the paint is still down, the clean tiles too")
	assert_true(p.open_order(), "and the crew still counts it as an open order")
	assert_eq(p.dirty_in(p.island), 3)


func test_candidate_finishes_what_can_be_reached_and_parks_the_rest() -> void:
	var p := _pond("reach", 5)
	p.step(3600.0)
	assert_eq(p.finished.size(), 1, "one finished cue")
	assert_lt(float(p.finished[0][0]), 400.0, "as the last shore tile is done")
	assert_eq(p.paint_left(), 2, "only the two island tiles keep their paint")
	assert_false(p.open_order(), "and they are not an open order")
	assert_eq(p.dropped_work(p.stroke), 0)


func test_parked_tiles_become_work_again_when_a_way_opens() -> void:
	var p := _pond("reach", 5)
	p.step(600.0)
	assert_eq(p.paint_left(), 2)
	p.connect_island()
	assert_true(p.open_order(), "open again at once")
	p.step(3000.0, func() -> bool: return p.finished.size() >= 2)
	assert_eq(p.finished.size(), 2, "a second cue when the island tiles are done")
	assert_eq(p.paint_left(), 0)
	assert_eq(p.dirty_in(p.stroke), 0)


func test_lumi_cleaning_the_island_clears_the_parked_paint() -> void:
	var p := _pond("reach", 5)
	p.step(600.0)
	for c: int in p.island:
		p.crew.cells.set_junk(c, 0.0)
		p.crew.cells.set_state(c, 1)
	p.step(5.0)
	assert_eq(p.paint_left(), 0)


## Just outside the region today's search hands the island tile out anyway.
func test_outside_the_region_today_sends_robots_to_a_tile_with_no_route() -> void:
	var base := _pond("base", 15)
	base.step(1800.0)
	var reach := _pond("reach", 15)
	reach.step(1800.0)
	gut.p("failed routes in 30 min: today %d, candidate %d" % [base.no_path, reach.no_path])
	assert_gt(base.no_path, 10, "a failed route about every 100 s, for good")
	assert_eq(reach.no_path, 0)
	assert_eq(reach.paint_left(), 2)


## Random ponds, strokes, crews and a way that opens at a random time (or never).
func test_random_layouts_keep_all_reachable_work() -> void:
	var rng := RandomNumberGenerator.new()
	var stuck_today := 0
	var touching := 0
	for s: int in 30:
		rng.seed = 1780 + s
		var out := rng.randi_range(3, 12)
		var size := rng.randi_range(1, 4)
		var pick := rng.randi_range(0, 5)
		var n_shore := rng.randi_range(1, 5)
		var on_island := rng.randi_range(0, size)
		var robots := rng.randi_range(1, 3)
		var opens := rng.randf_range(100.0, 1500.0) if rng.randf() < 0.5 else -1.0
		for rule: String in ["base", "reach"]:
			var p := Probe.new()
			var crew := p.build(g, rule, 1780 + s)
			add_child(crew)
			p.add_island(out, size, -1 - pick)
			p.paint_across(n_shore, on_island)
			for k: int in robots:
				crew.spawn("scoopie", 0, p.shore[k % p.shore.size()], Probe.HUB)
			var opened := false
			var dropped := 0
			while p.t < 3000.0:
				p.step(10.0)
				if opens >= 0.0 and not opened and p.t >= opens:
					opened = true
					p.connect_island()
				dropped += p.dropped_work(p.stroke)
			var parked := 0
			for c: int in p.stroke:
				if crew.cells.is_dirty(c):
					parked += 1
			if rule == "base":
				if on_island > 0 and not opened:
					touching += 1
					stuck_today += 1 if p.paint_left() > 0 and p.finished.is_empty() else 0
			else:
				assert_eq(dropped, 0, "seed %d: reachable painted work kept its paint" % s)
				assert_eq(p.paint_left(), parked, "seed %d: paint left only on unfinished tiles" % s)
				assert_eq(parked, 0 if opened else on_island, "seed %d: everything reachable was cleaned" % s)
				if n_shore > 0:
					assert_gt(p.finished.size(), 0, "seed %d: the order reported finished" % s)
			remove_child(crew)
			crew.free()
	gut.p("today: %d of %d strokes that touch an island never finish" % [stuck_today, touching])
	assert_eq(stuck_today, touching)
	assert_gt(touching, 5)

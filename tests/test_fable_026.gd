extends GutTest
## F026: a driver must not swing between equal piles after each sale.
## Every case drives the real SphereCrew (far records) through
## tools/fable/f026/sale_probe.gd and compares the shipped rule with the old
## one on the same seeded workload.

const Probe := preload("res://tools/fable/f026/sale_probe.gd")
const HUB := Probe.HUB
## [sell_on_way, pile_pull_m, age_loads]
const OLD := [-1.0, 0.0, 0]
const WAY_ONLY := [0.15, 0.0, 0]
const PILE_ONLY := [-1.0, 14.0, 0]
const NO_AGE := [0.15, 14.0, 0]

static var _grid: SphereGrid
var p: Probe
var crew: SphereCrew


func before_all() -> void:
	if _grid == null:
		_grid = Probe.new_grid()


func _make(rule: Array = [], dirty: bool = false, rng_seed: int = 26) -> void:
	p = Probe.new()
	crew = p.build(_grid, rng_seed, dirty)
	if not rule.is_empty():
		crew.sell_on_way = rule[0]
		crew.pile_pull_m = rule[1]
		crew.age_loads = rule[2]
	add_child_autofree(crew)


## Two piles, each fed one bale every `every` seconds.
func _piles(rule: Array, drivers: int, every: float, sides: Array, steps: Array, secs: float = 1800.0, rng_seed: int = 26) -> void:
	_make(rule, false, rng_seed)
	var a := p.cell_out(sides[0], steps[0])
	var b := p.cell_out(sides[1], steps[1])
	for i: int in drivers:
		crew.spawn("haulbug", 1, HUB)
	var feed := [0.0]
	p.step(secs, func() -> void:
		if p.t >= feed[0]:
			feed[0] += every
			p.add_bale(a)
			p.add_bale(b))


func _line(label: String) -> String:
	return "%s: sold %d, %.1f m a bale, %d cross-yard loads, longest wait %.0f s, %d lying" % [label, p.sold(),
		p.haul_metres() / maxf(1.0, p.sold()), p.crossings(100.0), p.longest_wait(), crew.bales.size()]


func _trace() -> Array:
	var out := []
	for e: Dictionary in p.events:
		out.append("%.2f %s %s %d" % [e["t"], e["name"], e["kind"], e["cell"]])
	return out


func test_shipped_defaults_are_the_measured_rule() -> void:
	_make()
	assert_eq(crew.sell_on_way, 0.15)
	assert_eq(crew.pile_pull_m, 14.0)
	assert_eq(crew.age_loads, 2)


func test_two_drivers_stop_crossing_the_yard_with_a_load() -> void:
	_piles(OLD, 2, 20.0, [0, 3], [6, 6])
	gut.p(_line("old rule"))
	var old_cross := p.crossings(100.0)
	var old_sold := p.sold()
	var old_m := p.haul_metres() / p.sold()
	assert_gt(old_cross, 20, "the old rule drags loads between the two piles")
	_piles([], 2, 20.0, [0, 3], [6, 6])
	gut.p(_line("shipped"))
	assert_eq(p.crossings(100.0), 0, "a loaded driver sells before it goes to the pile behind the scale")
	assert_eq(p.ping_pongs(), 0)
	assert_gte(p.sold(), old_sold)
	assert_lt(p.haul_metres() / p.sold(), old_m)


func test_slow_piles_do_not_pull_one_driver_back_and_forth() -> void:
	_piles(OLD, 1, 45.0, [0, 3], [6, 6])
	gut.p(_line("old rule"))
	var old_sold := p.sold()
	var old_m := p.haul_metres() / p.sold()
	assert_gt(p.crossings(100.0), 20)
	_piles([], 1, 45.0, [0, 3], [6, 6])
	gut.p(_line("shipped"))
	assert_eq(p.crossings(100.0), 0)
	assert_gte(p.sold(), old_sold)
	assert_lt(p.haul_metres() / p.sold(), old_m)
	assert_lt(p.longest_wait(), 120.0, "both piles are still served in turn")


func test_busy_far_pile_is_not_starved_by_the_near_one() -> void:
	_piles(OLD, 1, 20.0, [0, 3], [6, 6])
	gut.p(_line("old rule"))
	var old_sold := p.sold()
	assert_gt(p.longest_wait(), 600.0, "the old rule empties the near pile and tops up at the far one")
	_piles(WAY_ONLY, 1, 20.0, [0, 3], [6, 6])
	gut.p(_line("sell on the way alone"))
	assert_gt(p.longest_wait(), 1500.0, "without the pile rule the far pile is never visited: both ship together")
	_piles([], 1, 20.0, [0, 3], [6, 6])
	gut.p(_line("shipped"))
	assert_lt(p.longest_wait(), 200.0)
	assert_gt(p.sold(), old_sold + 30, "full loads from each pile in turn")
	assert_eq(p.crossings(100.0), 0)


func test_topping_up_on_the_way_out_is_unchanged() -> void:
	# The scale is not on the way from the near pile to the far one, or
	# between two neighbouring piles: the driver still fills its forks.
	for layout: Array in [[[0, 0], [3, 7]], [[0, 1], [6, 6]]]:
		_piles(OLD, 1, 30.0, layout[0], layout[1], 900.0)
		var old := _trace()
		_piles(NO_AGE, 1, 30.0, layout[0], layout[1], 900.0)
		assert_eq(_trace(), old, "same pickups, same order, same times")
		assert_gt(p.sold(), 40)


func test_same_workload_gives_the_same_trace() -> void:
	# Equal scores go to the older bale (queue order), with no random draw.
	_piles([], 2, 20.0, [0, 3], [6, 6], 600.0, 26)
	var first := _trace()
	_piles([], 2, 20.0, [0, 3], [6, 6], 600.0, 9001)
	assert_eq(_trace(), first, "another random seed cannot change which bale a driver takes")


func test_equal_bales_go_oldest_first() -> void:
	_make()
	var a := p.cell_out(0, 4)
	var ids := [p.add_bale(a), p.add_bale(a), p.add_bale(a)]
	var u: Dictionary = crew.spawn("haulbug", 1, HUB)
	var order: Array[int] = []
	p.step(120.0, func() -> void:
		if int(u["bale"]) >= 0 and not order.has(int(u["bale"])):
			order.append(int(u["bale"])))
	assert_eq(order, ids)


func test_a_new_bale_beside_a_loaded_driver_is_still_taken() -> void:
	# Priority response: the rule only refuses bales behind the scale.
	_make()
	var a := p.cell_out(0, 6)
	p.add_bale(a)
	var u: Dictionary = crew.spawn("haulbug", 1, HUB)
	p.step(200.0, func() -> void:
		if (u["carry"] as Array).size() == 1 and crew.bales.is_empty() and p.count("load") == 1 and p.count("bale") == 1:
			p.add_bale(_grid.neighbors(a)[0]))
	assert_eq(p.count("bale"), 2, "it turned for the bale pressed next to it")
	assert_eq(p.count("sale"), 1, "and sold both in one trip")
	assert_eq(p.sold(), 2)


func test_a_lone_old_bale_is_fetched_within_two_loads() -> void:
	var waits := {}
	for rule: Array in [NO_AGE, []]:
		_make(rule)
		var near := p.cell_out(0, 2)
		var far := p.cell_out(0, 8)
		for i: int in 12:
			p.add_bale(near)
		var lone := p.add_bale(far)
		crew.spawn("haulbug", 1, HUB)
		var feed := [0.0]
		p.step(900.0, func() -> void:
			if p.t >= feed[0]:
				feed[0] += 2.0
				p.add_bale(near))
		waits[rule.size()] = float(p.taken_at.get(lone, INF))
	gut.p("lone far bale loaded after %s s without the age rule, %s s with it" % [waits[3], waits[0]])
	assert_eq(waits[3], INF, "a near pile that never empties hides it for good")
	assert_lt(waits[0], 300.0)


func test_real_cleaning_shift_is_no_worse() -> void:
	var rows := {}
	for rule: Array in [OLD, []]:
		_make(rule, true)
		for i: int in 3:
			crew.spawn("scoopie", 2, HUB)
		for i: int in 3:
			crew.spawn("haulbug", 1, HUB)
		p.step(2400.0)
		gut.p(_line("3 Scoopies, 3 Haul Bugs, 40 min, %s" % ("old rule" if not rule.is_empty() else "shipped")))
		rows[rule.size()] = [p.sold(), p.haul_metres() / p.sold(), p.crossings(100.0), p.longest_wait()]
	assert_gte(rows[0][0], rows[3][0], "bales sold")
	assert_lte(rows[0][1], rows[3][1], "metres a bale")
	assert_lt(rows[0][2], rows[3][2], "cross-yard loads")
	assert_lte(rows[0][3], rows[3][3], "longest wait")

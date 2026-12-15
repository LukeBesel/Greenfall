extends GutTest
## F177: who may take a robot off its job. Report: docs/fable/F177.md.

const Fuzz := preload("res://systems/fable/f177/arbiter_fuzz.gd")
const Probe := preload("res://systems/fable/f176/order_probe.gd")

var g: SphereGrid


func before_all() -> void:
	g = Probe.new_grid()


func _sweep(arbitrate: bool, runs: int, steps: int) -> Dictionary:
	var kinds := {}
	var cover := {}
	var decisions := 0
	for sd: int in runs:
		var f := Fuzz.new()
		var crew := f.build(g, arbitrate, 17700 + sd)
		add_child(crew)
		var fault := f.run(17700 + sd, steps)
		for k: String in f.seen:
			cover[k] = int(cover.get(k, 0)) + int(f.seen[k])
		decisions += (crew.get("decisions") as Array).size()
		if fault != "":
			var kind := fault.substr(0, 2)
			if not kinds.has(kind):
				kinds[kind] = "seed %d: %s" % [17700 + sd, fault]
			kinds[kind + " count"] = int(kinds.get(kind + " count", 0)) + 1
		remove_child(crew)
		crew.free()
	gut.p("%s: %d runs x %d steps, ops %s, arbiter decisions %d" % ["arbiter" if arbitrate else "today", runs, steps, str(cover), decisions])
	for k: String in kinds:
		gut.p("  %s: %s" % [k, str(kinds[k])])
	return kinds


func test_today_a_direct_order_can_be_taken_away() -> void:
	var kinds := _sweep(false, 60, 60)
	assert_true(kinds.has("D1"), "on this base some reassignment cancels a direct order")
	assert_false(kinds.has("D2"), "ownership itself is sound")
	assert_false(kinds.has("D3"))


func test_with_the_arbiter_a_direct_order_survives() -> void:
	var kinds := _sweep(true, 60, 60)
	assert_eq(kinds.size(), 0, "no run loses a direct order or breaks ownership")


func _crew(arbitrate: bool) -> SphereCrew:
	var f := Fuzz.new()
	var crew := f.build(g, arbitrate, 177)
	add_child_autofree(crew)
	return crew


func _run(crew: SphereCrew, seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		crew.tick(0.25)
		left -= 0.25


## The ladder, one rung at a time.
func test_priority_ladder() -> void:
	var crew := _crew(true)
	var ring: Array = Array(g.cells_around(Fuzz.HUB, 6))
	var a: Dictionary = crew.spawn("scoopie", 0, Fuzz.HUB, Fuzz.HUB)
	var b: Dictionary = crew.spawn("scoopie", 0, g.neighbors(Fuzz.HUB)[0], Fuzz.HUB)
	_run(crew, 8.0)  # both say hello and take the nearest tile by themselves
	assert_eq(crew.call("source_of", a), "auto")
	var b_tile := int(b.job)
	assert_gt(b_tile, -1)
	# direct over auto, on a tile another robot holds: the order is taken, the other moves on.
	crew.order(a, b_tile)
	assert_eq(int(a.job), b_tile, "a direct order takes a tile a robot only found by itself")
	assert_eq(crew.call("source_of", a), "direct")
	assert_ne(int(b.job), b_tile)
	_run(crew, 3.0)
	assert_gt(int(b.job), -1, "the displaced robot found other work")
	# direct against direct on the same tile: refused, the first keeps it.
	var before := int(b.job)
	crew.order(b, b_tile)
	assert_eq(int(b.job), before, "a tile held by direct order is not taken")
	assert_eq(int(a.job), b_tile)
	# paint over auto, not over direct.
	var far: int = ring[-1]
	for c: int in g.cells_around(far, 1):
		crew.set_zone_cell("clean", c, true)
	_run(crew, 3.0)
	assert_eq(int(a.job), b_tile, "new paint does not cancel the direct order")
	assert_eq(crew.call("source_of", b), "paint", "and it does call the robot that was on its own")
	# a newer direct order to the same robot replaces the older one.
	var other: int = ring[ring.size() / 2]
	crew.order(a, other)
	assert_eq(int(a.job), other)
	assert_false(crew.is_claimed(b_tile), "the old tile is free again")
	# the mark ends with the tile; the robot then answers the paint.
	crew.cells.set_junk(other, 0.0)
	crew.cells.set_state(other, 1)
	_run(crew, 5.0)
	assert_eq(crew.call("source_of", a), "paint", "once its tile is done the robot answers the zone")


## Today's rule on the same first step, for the record: the order onto a held tile is refused.
func test_today_an_order_onto_a_held_tile_is_refused() -> void:
	var crew := _crew(false)
	var a: Dictionary = crew.spawn("scoopie", 0, Fuzz.HUB, Fuzz.HUB)
	var b: Dictionary = crew.spawn("scoopie", 0, g.neighbors(Fuzz.HUB)[0], Fuzz.HUB)
	_run(crew, 8.0)
	var mine := int(a.job)
	crew.order(a, int(b.job))
	assert_eq(int(a.job), mine, "refused without a word, even though the other robot only found it by itself")

extends GutTest
## O151 (docs/opus/O151.md): distant painted orders arriving every ~90 s while the crew works.
## Painted tiles are served nearest-first, so newer, nearer paint can overtake an older order
## again and again. Seed 16 (3 cleaners) is the worst case found in 24 seeds: on base its first
## orders wait until the player stops painting. The O041 crew (sweep bound) and the O151 age
## bound (systems/opus/o151/aged_crew.gd, 600 s) are compared on the same timeline.

const Fuzz := preload("res://tools/opus/o151/order_fuzz.gd")
const EVERY := 90.0
const SEED := 16


func _run(kind: String) -> Fuzz:
	var g := Fuzz.new_grid()
	var r := RandomNumberGenerator.new()
	r.seed = SEED * 7919 + 151
	var team := Fuzz.random_team(r)
	var f := Fuzz.new()
	var crew := f.build(g, SEED * 31 + 151, team["team"], int(team["haulers"]), int(team["limit"]), false, kind)
	add_child_autofree(crew)
	for i: int in int(3600.0 / EVERY):
		f.ops.append({"t": i * EVERY + r.randf_range(0.0, EVERY * 0.5), "kind": "far", "size": r.randi_range(1, 4), "r": r.randi()})
	f.run(5400.0)
	return f


func _overtaken(f: Fuzz) -> int:
	var m := 0
	for st: Dictionary in f.strokes:
		m = maxi(m, int(st.get("overtaken", 0)))
	return m


func test_old_orders_are_not_overtaken_without_bound() -> void:
	var base := _run("base")
	var aged := _run("aged600")
	gut.p("O151 seed %d every %.0f s: base oldest open %.0f s, overtaken %d times; age bound 600 s: %.0f s, %d times" % [SEED, EVERY, base.oldest_open, _overtaken(base), aged.oldest_open, _overtaken(aged)])
	assert_gt(_overtaken(base), 20, "base: an old order is overtaken by more than 20 newer ones (the defect)")
	assert_lt(_overtaken(aged), 8, "age bound: an old order is overtaken a handful of times at most")
	assert_lt(aged.oldest_open, base.oldest_open, "age bound: the oldest wait is shorter")
	for line: String in aged.faults:
		assert_false(line.contains(" L"), "ledger stays clean with the age bound: " + line)

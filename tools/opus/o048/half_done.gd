extends GutTest
## O048 minimal repro for observation 1 (a hex left half done by a Robot Command order). Not part of
## the suite. A lone cleaner is part way through hex X by the hub; the player orders it to a hex
## 6 rings out (no paint, so no sweep beside a patch afterwards). Prints the job it takes after the
## order and when X is finished. Run on the base and with the diff in docs/opus/O048.md:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o048/half_done.gd -gexit
## Env: O048_SEEDS (10), O048_TIER (2).

const Probe := preload("res://tools/opus/o048/goal_probe.gd")
const Measure := preload("res://tools/opus/o048/measure.gd")


func test_half_done() -> void:
	var g := Probe.new_grid()
	var waits: Array = []
	var back := 0
	var seeds := int(Measure.env("O048_SEEDS", "10"))
	for s: int in range(1, seeds + 1):
		var p := Probe.new()
		var crew := p.build(g, s, [["scoopie", int(Measure.env("O048_TIER", "2")), "clean"]])
		add_child(crew)
		var u := {}
		while p.t < 300.0 and u.is_empty():
			u = p._pick("work", RandomNumberGenerator.new())
			if u.is_empty():
				p.step_once()
		var x := int(u.job)
		var ring: Array = g.cells_around(Probe.HUB, 6)
		var y: int = ring[(s * 37) % ring.size()]
		while not p.crew.cells.is_dirty(y) or y == x:
			y = ring[(ring.find(y) + 1) % ring.size()]
		var left := p.crew.junk_left(x)
		p.crew.order(u, y)
		var t0 := p.t
		while p.t < t0 + 1200.0 and p.crew.cells.is_dirty(y):
			p.step_once()
		var t_y := p.t - t0
		while p.t < t0 + 1200.0 and (int(u.job) == y or int(u.job) < 0):
			p.step_once()
		var next := int(u.job)
		if next == x:
			back += 1
		while p.t < t0 + 3000.0 and p.crew.cells.is_dirty(x):
			p.step_once()
		var done := not p.crew.cells.is_dirty(x)
		waits.append(p.t - t0 if done else INF)
		print("[o048] seed %d: X=%d (%.2f left) ordered to Y=%d, Y done at +%.1f s, next job %d (%s), X %s at +%.1f s, faults %s" % [s, x, left, y, t_y, next, "X" if next == x else "%.0f m from X" % g.distance_m(next, x),
			"finished" if done else "STILL DIRTY", p.t - t0, str(p.fault_kinds)])
		crew.queue_free()
		await get_tree().process_frame
	print("[o048] returned to X first: %d of %d; X finished after: median %.1f max %.1f s" % [back, seeds, Measure.pct(waits, 0.5), Measure.pct(waits, 1.0)])
	assert_true(true)

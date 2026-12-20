extends GutTest
## O042: a building appears while a robot is on its way (docs/opus/O042.md).
## Real SphereCrew, near bodies stepped by hand (tools/opus/o042/build_probe.gd).
##   - every job, bale and load still completes and no bale value is lost;
##   - a route planned before the building leads through it: the base body
##     drives into the new machine; the re-plan prototype
##     (systems/opus/o042/o042_crew.gd) goes round it.
## Near runs use the yard detour worker thread, so timings vary by a frame.

const Probe := preload("res://tools/opus/o042/build_probe.gd")

var _gt: Array


func before_all() -> void:
	_gt = Probe.new_grid()


func _run(kind: String, near: bool, where: String, s: int, fixed: bool) -> Dictionary:
	var p := Probe.new()
	p.build(_gt[0], _gt[1], self, s * 7717 + kind.hash() + where.hash(), kind, near, where, fixed)
	p.run(240.0, p.rng.randf_range(2.0, 12.0))
	var r := p.row()
	p.world.free()
	return r


func test_every_job_and_load_completes_without_losing_value() -> void:
	for kind: String in ["cleaner", "hauler", "loaded"]:
		for near: bool in [true, false]:
			for s: int in [1, 2, 3]:
				var r := _run(kind, near, "path", s, false)
				assert_gte(float(r["done_t"]), 0.0, "%s near=%s seed %d done" % [kind, near, s])
				assert_almost_eq(float(r["lost_value"]), 0.0, 0.001, "%s near=%s seed %d value" % [kind, near, s])


## Cleaner, seed 1: a 3-circle wall 62 m ahead appears 6.8 s after it set off.
## Base: the body drives into it about 38 s later (seen 3.0 s inside, 1.5 m deep).
func test_a_route_planned_before_the_building_leads_through_it() -> void:
	var base := _run("cleaner", true, "path", 1, false)
	assert_gt(float(base["inside_s"]), 1.0, "base: inside the new wall")
	var fixed := _run("cleaner", true, "path", 1, true)
	assert_lt(float(fixed["inside_s"]), 0.5, "re-planned: round it")
	assert_gte(float(fixed["done_t"]), 0.0)
	assert_lt(float(fixed["done_t"]), float(base["done_t"]) + 10.0, "no slower than a few seconds")


func test_loaded_hauler_keeps_its_cargo_through_a_replan() -> void:
	for s: int in [2, 3, 4]:
		var r := _run("loaded", true, "path", s, true)
		assert_gte(float(r["done_t"]), 0.0)
		assert_almost_eq(float(r["lost_value"]), 0.0, 0.001)

extends GutTest
## [O245] Automatic hiring delivers to the right base and the robot starts working there.
## Real Verdance ground (seed 4471), real SphereCrew far records and a real BotFabricator wired like
## _wire(): six woken bases with a Bay, one woken base without a Bay, one asleep base. See
## docs/opus/O245.md. One 30-minute run per test, about 3 s each.

const Probe := preload("res://tools/opus/o245/delivery_probe.gd")


func _run(near_done: bool) -> Dictionary:
	if near_done:
		OS.set_environment("O245_CLEAN_SITE", "3")
		OS.set_environment("O245_LEFT", "3")
	else:
		OS.unset_environment("O245_CLEAN_SITE")
	var p := Probe.new()
	p.build(self, 1, 6)
	p.run(1800.0)
	var r := p.row()
	p.finish()
	OS.unset_environment("O245_CLEAN_SITE")
	OS.unset_environment("O245_LEFT")
	return r


func test_every_delivery_reaches_an_open_base_and_works() -> void:
	var r := _run(false)
	assert_gt(int(r.deliveries), 10, "the line keeps hiring for half an hour")
	assert_eq(int(r.bad), 0, "every robot appears at the base dispatch chose, and only at a woken base with a Bay")
	assert_false((r.per_site as Dictionary).has("6"), "a woken base without a Bay gets nothing")
	assert_false((r.per_site as Dictionary).has("7"), "a sleeping base gets nothing")
	assert_eq(int(r.never_worked), 0, "every delivered robot takes a job or a bale")
	assert_eq(int(r.off_region), 0, "its first job is in its own base's region")
	assert_eq(int(r.moved_base), 0, "nobody is reassigned to another base")
	assert_lt(float(r.first_max_s), 60.0, "first job within a minute of arriving")


func test_nearly_finished_base_still_gets_robots_today() -> void:
	# Pins today's rule (crew size first, one free tile counts as open work; F007 saw the same).
	# If dispatch learns to weigh ground left, flip this assert and say so in the report.
	var r := _run(true)
	assert_eq(int(r.bad), 0)
	assert_lte(int((r.dirty_end as Dictionary)["3"]), 3, "its last tiles never grow back (they take about 50 min to go)")
	assert_gt(int(r.to_nearly_done), 0, "a base with 5 or fewer dirty tiles still receives new robots")

extends GutTest
## F025: no claim outlives the robot behind it. An adversarial multi-robot
## replay audits every tick; an orphan claim must heal within RECOVER_S and the
## crew must go on working afterwards.

const Replay := preload("res://tools/fable/f025/claim_replay.gd")
const Probe := preload("res://tools/fable/f021/dispatch_probe.gd")
## An orphan may live for at most one far step of the crew.
const RECOVER_S := 0.5
const SEEDS := 12

var _g: SphereGrid


func before_all() -> void:
	_g = Probe.new_grid()


func _replay(rng_seed: int) -> Replay:
	var r := Replay.new()
	add_child_autofree(r.build(_g, rng_seed))
	r.staff()
	return r


func test_hostile_events_leave_no_orphan_claims() -> void:
	var worst := 0.0
	var lines: Array[String] = []
	var total := 0
	for s: int in SEEDS:
		var r := _replay(2500 + s)
		r.run(900.0, 4.0)
		total += r.events.size()
		lines.append("seed %d: %s" % [2500 + s, r.summary()])
		if r.worst_s > worst:
			worst = r.worst_s
		if r.worst_s > RECOVER_S or not r.open.is_empty():
			gut.p(lines[-1])
			gut.p("last events: %s" % [r.events.slice(-8)])
	gut.p(lines[0])
	gut.p("%d events over %d seeds, longest orphan %.2f s" % [total, SEEDS, worst])
	assert_gt(total, 1500, "the replay really ran")
	assert_lte(worst, RECOVER_S, "every orphan claim heals within %.2f s" % RECOVER_S)


func test_the_crew_recovers_and_keeps_working_after_the_storm() -> void:
	for s: int in 3:
		var r := _replay(2600 + s)
		r.run(600.0, 3.0)
		r.crew.set_obstacles("f025", [])
		r.crew.clear_zone("clean")
		r.crew.clear_zone("skim")
		var before := r.work_left()
		r.run(900.0, 0.0)
		var after := r.work_left()
		assert_true(r.open.is_empty(), "seed %d: nothing orphaned at the end (%s)" % [2600 + s, r.open.keys()])
		assert_lt(int(after.tiles), int(before.tiles), "seed %d: cleaning goes on (%d -> %d tiles)" % [2600 + s, before.tiles, after.tiles])
		var idle_claims := 0
		for c: int in r.crew._claimed:
			if not r.crew.wants("clean", c) and not r.crew.wants("skim", c):
				idle_claims += 1
		assert_eq(idle_claims, 0, "seed %d: no claim sits on a finished tile" % (2600 + s))
		assert_eq(r.crew.stuck_count(), 0, "seed %d: nobody is stuck" % (2600 + s))

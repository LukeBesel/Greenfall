extends GutTest
## F079: what a fully staffed Verdance crew costs, and the far step without polling.
## See docs/fable/F079.md. Real game and crew (tools/fable/f079/continue_cost.gd).

const Cost := preload("res://tools/fable/f079/continue_cost.gd")
const IdleGate := preload("res://systems/fable/f079/idle_gate.gd")

const FRAMES := 720  # 12 s of play, 48 far steps


func _line(tag: String, robots: int, far_n: int, m: Dictionary) -> void:
	gut.p("%-28s %3d robots (%3d records): ordinary frame %.2f ms, far-step frame %.2f ms (worst %.2f), so the far step adds %.2f ms" % [tag, robots, far_n, Cost.median(m["plain"]) / 1000.0, Cost.median(m["far"]) / 1000.0, Cost.top(m["far"]) / 1000.0, Cost.far_extra(m) / 1000.0])


func test_cost_model_and_event_driven_far_step() -> void:
	var s := Cost.new(self)
	s.begin()
	await s.new_game(1, "Staff")
	var crew := s.crew()
	var cap := s.cap()
	assert_eq(cap, 98, "the Fabricator's limit on Verdance")

	# --- Polling, as the game does it today ---------------------------------------------
	s.staff(cap / 2)
	await s.play(1.0)
	var half := await s.measure(FRAMES)
	_line("all working, half staff", crew.units.size(), s.far_count(), half)
	var half_far := s.far_count()
	s.staff(cap)
	await s.play(1.0)
	assert_eq(crew.units.size(), cap)
	var work := await s.measure(FRAMES)
	var far_n := s.far_count()
	_line("all working", cap, far_n, work)
	var once := s.save_and_restore()
	gut.p("save: crew %.1f ms, region summary %.1f ms. Continue: restore %.1f ms, first tick %.1f ms" % [once["save_crew"], once["region_summary"], once["restore"], once["first_tick"]])
	await s.play(1.0)
	for i: int in range(1, 6):
		s.finish(s.hubs[i])
	await s.play(3.0)  # the crews of the five finished bases come to rest
	var mixed := await s.measure(FRAMES)
	_line("five bases finished", cap, s.far_count(), mixed)
	var gate := IdleGate.new(crew)
	var w0 := Time.get_ticks_usec()
	gate.warm()
	gut.p("gate: reading nine bases' reach once took %.1f ms" % ((Time.get_ticks_usec() - w0) / 1000.0))
	var mixed_gate := await s.measure(FRAMES, gate)
	_line("five finished, gate", cap, s.far_count(), mixed_gate)
	var steps := (mixed_gate["far"] as Array).size()
	var busy_far := 0
	var done_far := 0
	for u: Dictionary in crew.units:
		if u["bot"] == null:
			if s.hubs.find(int(u["hub"])) in [1, 2, 3, 4, 5]:
				done_far += 1
			else:
				busy_far += 1
	gut.p("gate, five finished: %d far steps, %d thinks, %d skips (%d records at finished bases, %d at working ones)" % [steps, gate.thinks, gate.skips, done_far, busy_far])
	assert_true(gate.thinks >= busy_far * steps, "a robot at a base with work is stepped on every far step")
	assert_true(gate.skips <= done_far * steps, "only robots at finished bases ever sleep")
	assert_gt(gate.skips, done_far * steps * 8 / 10, "and they sleep nearly all the time")
	gate.close()
	for i: int in range(6, 10):
		s.finish(s.hubs[i])
	await s.play(3.0)
	var done := await s.measure(FRAMES)
	_line("all far bases finished", cap, s.far_count(), done)
	gate = IdleGate.new(crew)
	gate.warm()
	var done_gate := await s.measure(FRAMES, gate)
	_line("all finished, gate", cap, s.far_count(), done_gate)

	# --- The model: far step = records at work x a + records with nothing to do x b ------
	# Working records cost more the more robots share a base (each search steps over the
	# others' claims), so the working term is per record and per robot at its base.
	var per_base := float(cap) / float(s.hubs.size())
	var kq := Cost.far_extra(work) / (float(far_n) * per_base)
	var b := Cost.far_extra(done) / float(s.far_count())
	var predict_half := kq * float(half_far) * per_base * 0.5
	var predict_mixed := kq * float(busy_far) * per_base + b * float(done_far)
	gut.p("model: a far step adds %.2f us x working records x robots per base, plus %.1f us per record with nothing to do" % [kq, b])
	gut.p("half staff: predicted %.2f ms, measured %.2f ms. Five finished: predicted %.2f ms, measured %.2f ms" % [predict_half / 1000.0, Cost.far_extra(half) / 1000.0, predict_mixed / 1000.0, Cost.far_extra(mixed) / 1000.0])
	gut.p("gate: the far step adds %.2f ms with five bases finished (polling %.2f) and %.2f ms with all nine finished (polling %.2f)" % [Cost.far_extra(mixed_gate) / 1000.0, Cost.far_extra(mixed) / 1000.0, Cost.far_extra(done_gate) / 1000.0, Cost.far_extra(done) / 1000.0])
	assert_almost_eq(predict_half, Cost.far_extra(half), Cost.far_extra(half) * 0.4, "the model holds at half staff")
	assert_almost_eq(predict_mixed, Cost.far_extra(mixed), Cost.far_extra(mixed) * 0.4, "and with half the bases finished")
	assert_lt(Cost.top(work["far"]), 16000.0, "bounded: the worst far-step frame at the staffing limit stays inside one 60 Hz frame here")
	assert_lt(Cost.far_extra(done_gate), Cost.far_extra(done) * 0.5, "finished planet: the gate at least halves what the far step adds")
	assert_lt(Cost.far_extra(mixed_gate), Cost.far_extra(mixed), "half finished: the gate is cheaper too")

	# --- Equivalence: nothing is lost by sleeping ---------------------------------------
	var hub: int = s.hubs[7]
	var sleepers: Array = crew.units.filter(func(u: Dictionary) -> bool: return int(u["hub"]) == hub and u["bot"] == null)
	var idle0 := {}
	gate.flush()
	var resting: Array = sleepers.filter(func(u: Dictionary) -> bool: return gate.asleep(u, false))
	assert_gt(resting.size(), sleepers.size() / 2, "most of a finished base's crew is asleep")
	for u: Dictionary in resting:
		idle0[u["name"]] = float(u["log"]["idle_s"])
	var t := 0.0
	for k: int in 80:
		crew._t += 0.25
		gate.step_far(0.25)
		t += 0.25
	gate.flush()
	for u: Dictionary in resting:
		assert_almost_eq(float(u["log"]["idle_s"]) - float(idle0[u["name"]]), t, 0.001, "%s: slept time is logged as idle time" % u["name"])
		assert_eq(str(u["mode"]), "idle")
	# A hex in reach turns dirty (a world event, say): a Scoopie is sent as soon as the
	# crew's own "nothing here" note for that base runs out (a few seconds, as today).
	var g := s.orbit().globe
	var target := -1
	for cell: int in g.grid.cells_around(hub, 14):
		if target < 0 and g.cells.state[cell] == 1 and not g.cells.has_flag(cell, SphereCells.F_HUB) and not g.cells.has_flag(cell, SphereCells.F_SITE) \
				and g.grid.centers[cell].angle_to(g.grid.centers[hub]) * g.grid.radius_m > 60.0:
			target = cell
	assert_gt(target, -1, "a clean hex outside the yard, in reach")
	if target < 0:
		gate.close()
		await s.end()
		return
	g.cells.set_state(target, 0)
	g.cells.set_junk(target, 0.5)
	assert_true(g.cells.is_dirty(target))
	var woke := sleepers.filter(func(u: Dictionary) -> bool: return str(u["role"]) == "clean" and not gate.asleep(u, false)).size()
	assert_gt(woke, 0, "the base's cleaners are awake the moment the hex is dirty")
	var claimed_after := -1.0
	var waited := 0.0
	while waited < 600.0 and g.cells.is_dirty(target):
		crew._t += 0.25
		gate.step_far(0.25)
		waited += 0.25
		if claimed_after < 0.0 and sleepers.any(func(u: Dictionary) -> bool: return int(u["job"]) == target):
			claimed_after = waited
	assert_true(claimed_after > 0.0 and claimed_after <= 6.0, "a robot takes the new hex within seconds (%.2f s)" % claimed_after)
	assert_false(g.cells.is_dirty(target), "and cleans it")
	gut.p("a hex dirtied at a sleeping base was claimed %.2f s later and clean after %.0f s" % [claimed_after, waited])
	for k: int in 240:
		crew._t += 0.25
		gate.step_far(0.25)
	var asleep := sleepers.filter(func(u: Dictionary) -> bool: return gate.asleep(u, false)).size()
	gut.p("a minute later %d of the base's %d robots sleep again" % [asleep, sleepers.size()])
	assert_gt(asleep, sleepers.size() / 2, "afterwards the base goes back to sleep")
	gate.close()
	await s.end()

extends GutTest
## F023: the outward-expansion candidate (systems/fable/f023/outward.gd) keeps
## unpainted cleaning inside a bounded band around the hub, and still respects
## paint, a named survey and ground no cleaner can reach. It is not wired into
## the game: SphereCrew.idle_picker is unset unless a harness sets it.

const Probe := preload("res://tools/fable/f021/dispatch_probe.gd")
const Outward := preload("res://systems/fable/f023/outward.gd")
const Measure := preload("res://tools/fable/f023/measure.gd")

var _g: SphereGrid


func before_all() -> void:
	_g = Probe.new_grid()


func _probe() -> Probe:
	var p := Probe.new()
	add_child_autofree(p.build(_g, 23))
	return p


func _rings(hub: int, upto: int) -> Dictionary:
	var out := {}
	for r: int in range(0, upto + 1):
		for c: int in _g.cells_around(hub, r):
			if not out.has(c):
				out[c] = r
	return out


func test_the_game_default_is_untouched() -> void:
	var p := _probe()
	assert_false(p.crew.idle_picker.is_valid(), "no picker unless a harness sets one")
	var q := _probe()
	for probe: Probe in [p, q]:
		Measure.town(probe, 1)
		for i: int in 3:
			probe.crew.spawn("scoopie", 0, _g.neighbors(Probe.HUB)[i], Probe.HUB)
	q.crew.idle_picker = Callable()
	p.step(1500.0)
	q.step(1500.0)
	assert_eq(p.jobs, q.jobs, "same seed, same jobs")


func test_every_pick_stays_inside_the_band() -> void:
	var p := _probe()
	Measure.town(p, 2)
	var ring_of := _rings(Probe.HUB, Probe.RINGS + 2)
	var picker := Outward.new(2)
	var worst := [0]
	var picks := [0]
	p.crew.idle_picker = func(crew: SphereCrew, from: int, hub: int, lim: float, role: String, who: String) -> int:
		var inner := 99
		for c: int in ring_of:
			if crew.cells.is_dirty(c) and not crew.is_claimed(c) and _g.distance_m(c, hub) < lim:
				inner = mini(inner, int(ring_of[c]))
		var got := picker.pick(crew, from, hub, lim, role, who)
		if got >= 0:
			picks[0] += 1
			worst[0] = maxi(worst[0], int(ring_of[got]) - inner)
		return got
	for i: int in 4:
		p.crew.spawn("scoopie", 0, _g.neighbors(Probe.HUB)[i], Probe.HUB)
	p.step(4000.0)
	assert_gt(int(picks[0]), 100)
	assert_lte(int(worst[0]), 2, "no tile further than two rings past the innermost free work")
	assert_eq(int(picker.stats.fallback), 0, "open ground never needs the fallback")


func test_inner_ground_finishes_first_without_costing_time() -> void:
	var results := {}
	for band: int in [-2, 2]:
		var p := _probe()
		Measure.town(p, 1)
		var picker := Outward.new(maxi(band, 0))  # a Callable does not keep it alive
		if band >= 0:
			p.crew.idle_picker = picker.pick
		results[band] = Measure.run(p, 4)
	var today: Dictionary = results[-2]
	var outward: Dictionary = results[2]
	gut.p("today %s" % [today])
	gut.p("outward %s" % [outward])
	assert_lt(float(outward.ring_s[3]), 0.6 * float(today.ring_s[3]), "the three rings round the hub are clean far sooner")
	assert_lt(float(outward.stranded_avg), 0.25 * float(today.stranded_avg), "few dirty tiles are left behind the front")
	assert_lt(float(outward.done_s), 1.05 * float(today.done_s), "the whole region takes no longer")
	assert_lt(float(outward.travel_m), 1.25 * float(today.travel_m), "bounded extra driving")
	assert_lt(float(outward.idle_s), 60.0, "nobody waits")


func test_paint_still_comes_first() -> void:
	var p := _probe()
	var picker := Outward.new(1)
	p.crew.idle_picker = picker.pick
	var order: Array = [_g.cells_around(Probe.HUB, 7)[-1]]
	order.append(_g.neighbors(order[0])[0])
	p.paint(order)
	var a := p.crew.spawn("scoopie", 0, Probe.HUB, Probe.HUB)
	var b := p.crew.spawn("scoopie", 0, _g.neighbors(Probe.HUB)[0], Probe.HUB)
	p.step(2.0)
	assert_true(order.has(int(a["job"])) and order.has(int(b["job"])), "both answer the far paint, not the near band")


func test_a_named_survey_is_taken_first_inside_the_band() -> void:
	var p := _probe()
	var crew := p.crew
	var second: int = _g.cells_around(Probe.HUB, 30)[-1]
	crew.hubs = PackedInt32Array([Probe.HUB, second])
	var survey := {}
	var half := _g.cells_around(second, 3)
	for i: int in half.size():
		if i % 2 == 0:
			survey[half[i]] = true
	crew._surveys[second] = survey
	var picker := Outward.new(2)
	crew.idle_picker = picker.pick
	for i: int in 2:
		crew.spawn("scoopie", 0, _g.neighbors(second)[i], second)
	var taken: Array[int] = []
	var left := {"n": survey.size()}
	while p.t < 6000.0 and int(left.n) > 0:
		p.step(5.0)
		left.n = 0
		for c: int in survey:
			if crew.cells.is_dirty(c):
				left.n += 1
	for j: Dictionary in p.jobs:
		taken.append(int(j["cell"]))
	assert_eq(int(left.n), 0, "the survey is finished")
	var outside := 0
	for c: int in taken:
		if not survey.has(c):
			outside += 1
	assert_lte(outside, 2, "survey tiles in the band go before uncounted ones (%d of %d jobs were outside)" % [outside, taken.size()])


func test_ground_no_cleaner_can_reach_does_not_stall_the_crew() -> void:
	var p := _probe()
	var crew := p.crew
	crew.rings = 4
	# A dirty tile two rings out with water all round it.
	var island: int = _g.cells_around(Probe.HUB, 2)[-1]
	for nb: int in _g.neighbors(island):
		crew.cells.set_state(nb, 5)
		crew.cells.set_junk(nb, 0.0)
	var picker := Outward.new(0)
	crew.idle_picker = picker.pick
	for i: int in 3:
		crew.spawn("scoopie", 0, _g.neighbors(Probe.HUB)[i], Probe.HUB)
	var reachable := func() -> int:
		var n := 0
		for c: int in _g.cells_around(Probe.HUB, 5):
			if c != island and crew.cells.is_dirty(c) and _g.distance_m(c, Probe.HUB) < crew.region_m():
				n += 1
		return n
	p.step(9000.0, func() -> bool: return reachable.call() == 0)
	assert_eq(reachable.call(), 0, "everything the crew can reach is cleaned")
	assert_true(crew.cells.is_dirty(island), "the island is left")
	assert_gt(int(picker.stats.fallback), 0, "the ordinary search took over once the band held only the island")
	for j: Dictionary in p.jobs:
		assert_ne(int(j["cell"]), island, "nobody is sent to the island")
		if int(j["cell"]) == island:
			break

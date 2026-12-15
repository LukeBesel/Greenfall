extends GutTest
## F107: a new painted order one frame after a crew starts on the ground
## beside a finished patch. Reproduces what the base does (every cleaner
## drops its tile) and holds the prototype
## (systems/fable/f107/order_response.gd, not wired) to its latency bound.

const Probe := preload("res://tools/fable/f107/inject_probe.gd")
const Base := preload("res://tools/fable/f106/wait_probe.gd")
const Policy := preload("res://systems/fable/f107/order_response.gd")
const Measure := preload("res://tools/fable/f107/measure.gd")

var _g: SphereGrid


func before_all() -> void:
	_g = Base.new_grid()


func _run(policy: String, kind: String, s: int, offset: int, ring: int = 5, size: int = 1) -> Probe:
	var p := Probe.new()
	add_child_autofree(p.build(_g, policy, s, Measure.layout_for(kind, s)))
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	assert_true(p.run(offset, ring, size, rng), "the crew started on the ground beside the patch")
	return p


func _crew(spots: Array) -> Base:
	var b := Base.new()
	add_child_autofree(b.build(_g, "head", 107))
	for spot: Array in spots:
		b.crew.spawn(str(spot[0]), int(spot[1]), int(spot[2]), Base.HUB, "", "clean")
	return b


func test_on_the_base_one_tile_of_paint_makes_every_cleaner_drop_its_tile() -> void:
	for s: int in [1, 2, 3]:
		var p := _run("head", "same", s, 1)
		var holding := 0
		var started := 0
		for slot: int in p.before:
			if int(p.before[slot]["job"]) >= 0:
				holding += 1
				if str(p.before[slot]["state"]) == "load":
					started += 1
		assert_eq(p.dropped, holding, "seed %d: all %d cleaners holding a tile lost it for a one-tile order" % [s, holding])
		assert_eq(p.dropped_started, started, "started tiles are dropped like unstarted claims")
		assert_between(p.claim_s, Probe.FRAME, 0.4 + 0.25 + Probe.FRAME, "answer within the crew's assignment beat")
		assert_eq(p.on_order_max, 1)


func test_the_prototype_answers_in_one_frame_and_disturbs_nobody_else() -> void:
	for kind: String in ["same", "mixed"]:
		for s: int in [1, 2, 3, 4]:
			for off: int in [1, 24, 600]:
				var p := _run("select", kind, s, off)
				var holding := 0
				for slot: int in p.before:
					if int(p.before[slot]["job"]) >= 0:
						holding += 1
				assert_eq(p.dropped, 0, "%s seed %d +%d: nobody but the answerer drops a tile" % [kind, s, off])
				assert_lte(p.claim_s, p.promised_s + 2.0 * Probe.FRAME + 0.25, "under way within the promised time")
				assert_lte(p.promised_s, p.policy.finish_s)
				assert_gte(p.kept_jobs, holding - 1, "the others still hold or have finished their tile 2 s later")
				assert_eq(p.on_order_max, 1, "one cleaner for one tile")
				assert_lt(p.done_s, 1500.0, "the order is finished")
				assert_almost_eq(p.answer_extra_s, 0.0, 0.01, "the answerer is the soonest available")


func test_a_nearly_done_tile_is_finished_first_and_then_it_goes() -> void:
	var far: int = _g.cells_around(Base.HUB, 6)[-1]
	var b := _crew([["scoopie", 0, far], ["scoopie", 0, Base.HUB]])
	var driver: Dictionary = b.crew.units[0]
	var worker: Dictionary = b.crew.units[1]
	for i: int in 200:
		b.crew.tick(0.25)  # past the hello, both on a tile
	assert_eq(str(worker["mode"]), "work")
	var tile := int(worker["job"])
	var order := -1
	for nb: int in _g.neighbors(tile):
		if b.crew.cells.is_dirty(nb) and not b.crew.is_claimed(nb) and (order < 0 or _g.distance_m(nb, far) > _g.distance_m(order, far)):
			order = nb
	b.crew.cells.set_junk(tile, 0.12)
	b.crew._left.erase(tile)
	assert_eq(Policy.state_of(b.crew, worker), "load")
	assert_between(Policy.finish_time_s(b.crew, worker), 1.0, 20.0)
	var pol := Policy.new().attach(b.crew)
	var keep := int(driver["job"])
	pol.before_paint()
	b.crew.set_zone_cell("clean", order, true)
	var answers := pol.after_paint([order])
	assert_eq(answers.size(), 1)
	assert_eq(str(answers[0]["unit"]["name"]), str(worker["name"]), "the cleaner next to the order answers")
	assert_gt(float(answers[0]["wait_s"]), 0.0, "after the tile it is on")
	assert_eq(int(worker["job"]), tile, "still on its started tile this frame")
	var t := 0.0
	while int(worker["job"]) != order and t < 25.0:
		b.crew.tick(Probe.FRAME)
		pol.after_tick()
		t += Probe.FRAME
	assert_eq(int(worker["job"]), order, "then it goes")
	assert_false(b.crew.cells.is_dirty(tile), "and its tile was finished, not left")
	assert_lte(t, pol.last_bound_s + 0.25 + 2.0 * Probe.FRAME, "within the promised time")
	assert_true(int(driver["job"]) == keep or not b.crew.cells.is_dirty(keep), "the other cleaner was not disturbed")
	assert_eq(pol.kept_working, 1)
	assert_eq(pol.finished_first, 1)


func test_a_started_tile_with_much_left_is_left_and_listed() -> void:
	var b := _crew([["scoopie", 0, Base.HUB]])
	var u: Dictionary = b.crew.units[0]
	for i: int in 80:
		b.crew.tick(0.25)
	assert_eq(str(u["mode"]), "work")
	var tile := int(u["job"])
	assert_gt(Policy.finish_time_s(b.crew, u), 20.0)
	var order: int = _g.cells_around(Base.HUB, 4)[-1]
	var pol := Policy.new().attach(b.crew)
	pol.before_paint()
	b.crew.set_zone_cell("clean", order, true)
	pol.after_paint([order])
	assert_eq(int(u["job"]), order, "it leaves at once")
	assert_eq(str(u["mode"]), "go")
	assert_true(pol.stranded.has(tile), "the tile it had started is listed")
	assert_false(b.crew.is_claimed(tile), "and free for anyone")
	assert_eq(pol.left_started, 1)
	assert_eq(pol.last_bound_s, 0.0)


func test_busy_cleaners_and_the_robot_count_are_respected() -> void:
	var b := _crew([["scoopie", 0, Base.HUB], ["scoopie", 0, Base.HUB], ["scoopie", 0, Base.HUB]])
	var order: Array = Array(_g.cells_around(Base.HUB, 5)).slice(-3)
	# Fresh robots are saying hello: nobody may be pulled out of that.
	assert_eq(Policy.state_of(b.crew, b.crew.units[0]), "busy" if str(b.crew.units[0]["mode"]) == "hello" else "free")
	for i: int in 80:
		b.crew.tick(0.25)
	b.crew.units[2]["mode"] = "to_baler"
	assert_eq(Policy.state_of(b.crew, b.crew.units[2]), "busy")
	var plan := Policy.plan(b.crew, Base.HUB, order, 20.0)
	assert_eq(plan.size(), 2, "three tiles, two cleaners that can answer")
	for a: Dictionary in plan:
		assert_ne(int(a["unit"]["slot"]), 2)
	assert_ne(int(plan[0]["cell"]), int(plan[1]["cell"]), "one cleaner per tile")
	b.crew.set_zone_count("clean", 1, Base.HUB)
	assert_eq(Policy.plan(b.crew, Base.HUB, order, 20.0).size(), 1, "the player's robot count for the order holds")
	b.crew.units[2]["mode"] = "idle"


func test_continue_one_frame_after_the_order_keeps_it() -> void:
	var p := Probe.new()
	add_child_autofree(p.build(_g, "select", 5, Measure.layout_for("same", 5)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	assert_true(p.run(1, 5, 2, rng, Probe.FRAME))  # stop one frame after the order
	p.crew.from_dict(JSON.parse_string(JSON.stringify(p.crew.to_dict())))
	var pol := Policy.new().attach(p.crew)  # nothing of the policy is saved
	var t := 0.0
	var left := true
	while left and t < 1500.0:
		p.crew.tick(0.25)
		pol.after_tick()
		t += 0.25
		left = false
		for c: int in p.order:
			if p.crew.cells.is_dirty(c):
				left = true
	assert_false(left, "both order tiles are cleaned after the reload")
	for c: int in p.crew._claimed:
		var held := false
		for u: Dictionary in p.crew.units:
			if int(u["job"]) == c and str(u["name"]) == str(p.crew._claimed[c]):
				held = true
		assert_true(held, "tile %d is held by the cleaner working it" % c)

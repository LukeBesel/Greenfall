extends GutTest
## F217: two neighbouring Skimmer routes on the real Wend, banks filling,
## one home driver taken to another base. See docs/fable/F217.md.

const Fixture := preload("res://tools/fable/f216/wend_fixture.gd")
const Lab := preload("res://tools/fable/f217/bank_lab.gd")
const Trial := preload("res://tools/fable/f217/trial_crew.gd")
const ShoreWatch := preload("res://systems/fable/f217/shore_watch.gd")

var fx: Fixture


func before_all() -> void:
	fx = Fixture.new()
	fx.build(self)


func after_all() -> void:
	fx.free_all()


func before_each() -> void:
	fx.hold()


func after_each() -> void:
	fx.release()


func _lab(boats: int, drivers: int, age: bool = false, hold_boats: bool = false, plain: bool = false) -> Lab:
	seed(217)
	var crew: SphereCrew = fx.new_crew(false) if plain else fx.new_crew(false, 16, Trial)
	if not plain:
		(crew as Trial).age_step_m = 2.0 if age else 0.0
		(crew as Trial).age_cap_m = 400.0
		(crew as Trial).hold_boats = hold_boats
	add_child_autofree(crew)
	var lab := Lab.new()
	lab.start(fx, crew, boats, 0, drivers)
	return lab


func _balanced(lab: Lab) -> bool:
	return lab.pressed == lab.crew.bales.size() + lab.aboard() + int(lab.delivered())


func test_the_two_routes_are_neighbours_and_the_double_changes_nothing() -> void:
	var a := _lab(2, 2, false, false, true)
	var n := [0, 0]
	for c: int in a.stretch:
		n[int(a.stretch[c])] += 1
	assert_gt(n[0], 10)
	assert_gt(n[1], 10)
	var m := a.seam()
	assert_lt(a.crew.grid.distance_m(m[0], m[1]), 20.0, "the stretches touch")
	a.run(900.0)
	var b := _lab(2, 2)
	b.run(900.0)
	assert_eq(b.pressed, a.pressed)
	assert_eq(b.delivered(), a.delivered())
	assert_almost_eq(b.crew.cashed, a.crew.cashed, 0.001)
	assert_true(_balanced(a))


func test_a_recalled_driver_frees_its_claim_and_its_loads_are_paid_once() -> void:
	var lab := _lab(4, 2)
	lab.run(600.0)
	# On its way to a load: the claim comes back at once.
	var tries := 0
	while not lab.recall("claimed") and tries < 400:
		lab.run(0.25)
		tries += 1
	assert_eq(lab.recalled.size(), 1, "a driver was on its way to a load")
	var gone := str(lab.recalled[0]["name"])
	for b: Dictionary in lab.crew.bales:
		assert_ne(str(b["claimed"]), gone)
	assert_true(_balanced(lab))
	# With loads on the fork: they are paid at the other base, once.
	tries = 0
	while not lab.recall("loaded") and tries < 2000:
		lab.run(0.25)
		tries += 1
	assert_eq(lab.recalled.size(), 2, "the other driver had loads aboard")
	var cargo: Array = lab.recalled[1]["carry"]
	var other := int(lab.crew.hubs[1])
	var before := float(lab.crew._hub_log(other)["cubes"])
	var paid_before := lab.crew.cashed
	lab.run(120.0)
	var owed := 0.0
	for v: float in cargo:
		owed += v * Hub.trade_mult()
	assert_almost_eq(float(lab.crew._hub_log(other)["cubes"]) - before, owed, 0.001)
	assert_almost_eq(lab.crew.cashed - paid_before, owed, 0.001, "nobody else delivered meanwhile")
	assert_true(_balanced(lab))
	assert_eq(lab.aboard(), 0)
	assert_eq(lab.drivers().size(), 0)


func test_after_the_recall_one_load_waits_most_of_an_hour() -> void:
	# REPRODUCED on 4f5366d: the remaining driver keeps taking the nearest loads.
	var lab := _lab(2, 2)
	lab.run(1200.0)
	assert_lt(lab.oldest(), 300.0, "two drivers keep up")
	assert_eq(lab.watch.state(), "ok")
	lab.recall()
	lab.run(2400.0)
	assert_gt(lab.oldest(), 1800.0, "a load nobody is coming for")
	assert_lt(lab.watch.median_wait(), 120.0, "while most loads go within two minutes")
	assert_eq(lab.watch.state(), "starving")
	assert_eq(int(lab.watch.starving()[0]["id"]) in lab.born, true)
	assert_gt(lab.crew.bales.size(), 8, "and the pile creeps up")
	var base_delivered := lab.delivered()
	# Candidate: older loads score nearer.
	var fix := _lab(2, 2, true)
	fix.run(1200.0)
	fix.recall()
	fix.run(2400.0)
	assert_lt(fix.oldest(), 600.0)
	assert_ne(fix.watch.state(), "starving")
	assert_gte(fix.delivered(), base_delivered * 0.95)
	assert_true(_balanced(fix))


func test_four_boats_and_one_driver_fill_the_banks_and_waiting_boats_bound_it() -> void:
	# REPRODUCED on 4f5366d: nothing slows the boats, so loads end up sharing spots.
	var lab := _lab(4, 2)
	lab.run(1200.0)
	lab.recall()
	lab.run(5400.0)
	assert_gt(lab.crew.bales.size(), 250)
	assert_gt(lab.shared(), 0)
	assert_eq(lab.watch.state(), "full")
	assert_eq(lab.boats_idle(), 0.0)
	# "starving" outranks "growing", so either one is the warning.
	var state_then := "ok"
	for s: Array in lab.states:
		if float(s[0]) <= 2400.0:
			state_then = str(s[1])
	assert_true(state_then in ["starving", "growing"], "20 minutes after the recall the watch says %s" % state_then)
	# Candidate: a full boat waits while its bank has no free spot.
	var held := _lab(4, 2, false, true)
	held.run(1200.0)
	held.recall()
	held.run(5400.0)
	assert_eq(held.shared(), 0)
	assert_gt(held.boats_idle(), 0.0)
	assert_gte(held.crew.cashed, lab.crew.cashed * 0.97, "the driver was the limit either way")
	assert_true(_balanced(held))
	for u: Dictionary in held.crew.units:
		if str(u["role"]) == "skim":
			assert_lte(float(u["hopper"]), held.crew._capacity(u) + 2.0, "a waiting boat stops taking junk")


func test_bank_full_and_age_credit_rules() -> void:
	var lab := _lab(0, 0)
	var crew := lab.crew
	var src := lab.stretch_end(0)
	assert_false(ShoreWatch.bank_full(crew, src, fx.home))
	var room := lab.bank_room([src])
	assert_gt(room, 50)
	for i: int in room:
		var at: Vector3 = crew._shore_slot(src, fx.home)
		crew.bales.append({"id": i + 1, "cell": crew.grid.cell_at(at), "dir": at, "value": 1.0, "units": 1.0, "claimed": "", "info": {}})
		if i == 23:
			assert_true(ShoreWatch.bank_full(crew, src, fx.home, 24))
			assert_false(ShoreWatch.bank_full(crew, src, fx.home, 25))
			assert_false(ShoreWatch.bank_full(crew, src, fx.home))
	assert_eq(ShoreWatch.shared(crew), 0)
	assert_true(ShoreWatch.bank_full(crew, src, fx.home))
	crew.bales.remove_at(7)
	assert_false(ShoreWatch.bank_full(crew, src, fx.home), "a freed spot reopens the bank")
	assert_eq(ShoreWatch.age_credit(100, 100), 0.0)
	assert_eq(ShoreWatch.age_credit(100, 90, 2.0, 400.0), 20.0)
	assert_eq(ShoreWatch.age_credit(1000, 1, 2.0, 400.0), 400.0)
	assert_eq(ShoreWatch.age_credit(5, 9), 0.0)

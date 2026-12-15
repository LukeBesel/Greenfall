extends GutTest
## F024: one robot's direct order survives changes to the crew around it
## (a hire, a changed call count, new paint), and role, hub and job ownership
## stay consistent through an upgrade and a transfer.

const Probe := preload("res://tools/fable/f021/dispatch_probe.gd")

var _g: SphereGrid


func before_all() -> void:
	_g = Probe.new_grid()


func _probe() -> Probe:
	var p := Probe.new()
	add_child_autofree(p.build(_g, 24))
	return p


func _ring(r: int, i: int = -1) -> int:
	return _g.cells_around(Probe.HUB, r)[i]


## Every claim has exactly one robot working it and every working cleaner
## holds the claim on its cell. "" when consistent.
func _audit(p: Probe) -> String:
	var holders := {}
	for u: Dictionary in p.crew.units:
		var job := int(u["job"])
		if job < 0:
			continue
		if holders.has(job):
			return "%s and %s both work cell %d" % [holders[job], u["name"], job]
		holders[job] = str(u["name"])
		if str(p.crew._claimed.get(job, "")) != str(u["name"]):
			return "%s works cell %d, claimed by '%s'" % [u["name"], job, p.crew._claimed.get(job, "")]
	for c: int in p.crew._claimed:
		if not holders.has(c):
			return "cell %d is claimed by %s, who is not working it" % [c, p.crew._claimed[c]]
	return ""


func _zone_with_three(p: Probe) -> Array[Dictionary]:
	var n := _g.neighbors(Probe.HUB)
	p.paint([Probe.HUB, n[0], n[1], n[2], n[3]])
	var out: Array[Dictionary] = []
	for i: int in 3:
		out.append(p.crew.spawn("scoopie", 0, n[i], Probe.HUB))
	p.step(1.0)
	return out


func test_a_direct_order_outlives_new_paint() -> void:
	var p := _probe()
	var bots := _zone_with_three(p)
	var target := _ring(6)
	p.crew.order(bots[0], target)
	p.paint([_ring(3), _ring(3, -2)])  # the player goes on painting for the others
	p.step(2.0)
	assert_eq(int(bots[0]["job"]), target, "the ordered robot keeps its order")
	assert_eq(_audit(p), "")
	for i: int in [1, 2]:
		assert_true(p.crew.zones["clean"].has(int(bots[i]["job"])), "the others answer the paint")


func test_a_direct_order_outlives_a_hire_and_a_changed_call_count() -> void:
	var p := _probe()
	var bots := _zone_with_three(p)
	var outside := _ring(6)
	p.crew.order(bots[0], outside)
	p.crew.set_zone_count("clean", 1, Probe.HUB)
	p.step(1.0)
	assert_eq(int(bots[0]["job"]), outside, "lowering the count leaves the order alone")
	p.crew.spawn("scoopie", 0, Probe.HUB, Probe.HUB)
	p.crew.spawn("scoopie", 0, outside, Probe.HUB)
	p.step(1.0)
	assert_eq(int(bots[0]["job"]), outside, "so does a hire")
	p.crew.set_zone_count("clean", 0, Probe.HUB)
	p.step(1.0)
	assert_eq(int(bots[0]["job"]), outside, "and calling everyone")
	assert_eq(_audit(p), "")


func test_an_order_inside_the_zone_outlives_being_dismissed() -> void:
	var p := _probe()
	var bots := _zone_with_three(p)
	var far_paint := _ring(5)
	p.paint([far_paint])
	p.step(1.0)
	p.crew.order(bots[2], far_paint)
	p.crew.set_zone_count("clean", 1, Probe.HUB)  # the nearest one stays called, not this one
	p.step(2.0)
	assert_eq(int(bots[2]["job"]), far_paint, "its own order is not a call to be withdrawn")
	assert_eq(_audit(p), "")


func test_the_order_ends_with_its_tile() -> void:
	var p := _probe()
	var bots := _zone_with_three(p)
	var target := _ring(4)
	p.crew.order(bots[0], target)
	p.step(900.0, func() -> bool: return not p.crew.cells.is_dirty(target))
	assert_false(p.crew.cells.is_dirty(target))
	p.step(2.0)
	assert_false(bots[0].has("ordered"), "nothing is left of the order")
	p.paint([_ring(3)])
	p.step(2.0)
	assert_true(p.crew.zones["clean"].has(int(bots[0]["job"])), "it answers paint again")


func test_an_order_that_cannot_be_reached_changes_nothing() -> void:
	var p := _probe()
	var bots := _zone_with_three(p)
	var job := int(bots[0]["job"])
	assert_gte(job, 0)
	# A dirty tile with water on every side.
	var island := _ring(6)
	for nb: int in _g.neighbors(island):
		p.crew.cells.set_state(nb, 5)
	p.crew.order(bots[0], island)
	assert_eq(int(bots[0]["job"]), job, "the job in hand is kept")
	assert_eq(str(bots[0]["mode"]) in ["go", "work"], true)
	assert_false(p.crew.is_claimed(island), "no claim is left on the island")
	assert_eq(_audit(p), "")


func test_an_order_onto_a_held_tile_is_refused() -> void:
	var p := _probe()
	var bots := _zone_with_three(p)
	var held := int(bots[1]["job"])
	var mine := int(bots[0]["job"])
	assert_ne(held, mine)
	p.crew.order(bots[0], held)
	assert_eq(int(bots[0]["job"]), mine, "the first robot keeps its own tile")
	assert_eq(int(bots[1]["job"]), held)
	assert_eq(_audit(p), "")
	p.crew.order(bots[1], held)  # ordering a robot onto its own tile is allowed
	assert_eq(int(bots[1]["job"]), held)
	assert_eq(_audit(p), "")


func test_an_upgrade_mid_job_keeps_job_claim_and_load() -> void:
	var p := _probe()
	var bots := _zone_with_three(p)
	p.step(20.0)
	var u := bots[0]
	var job := int(u["job"])
	var load := float(u["hopper"])
	assert_gt(load, 0.0)
	# What SphereFleet.upgrade_tier writes on a crew record.
	u["tier"] = 2
	u["rec"]["speed"] = SphereRobotKinds.speed("scoopie", 2)
	p.step(1.0)
	assert_eq(int(u["job"]), job)
	assert_gte(float(u["hopper"]), load, "no load is lost")
	assert_eq(_audit(p), "")


func test_a_transfer_hands_back_the_tile_and_starts_clean_at_the_new_hub() -> void:
	var p := _probe()
	var crew := p.crew
	var second: int = _g.cells_around(Probe.HUB, 30)[-1]
	crew.hubs = PackedInt32Array([Probe.HUB, second])
	var n := _g.neighbors(Probe.HUB)
	p.paint([Probe.HUB, n[0]])
	crew.cells.set_junk(Probe.HUB, 0.2)
	var a := crew.spawn("scoopie", 0, Probe.HUB, Probe.HUB)
	var b := crew.spawn("scoopie", 0, n[0], Probe.HUB)
	p.step(60.0, func() -> bool: return a.has("stay_at"))
	assert_true(a.has("stay_at"), "a finished its tile and stays by the patch")
	var held := int(a["job"])
	crew.transfer(a, second)
	assert_eq(int(a["hub"]), second)
	assert_false(a.has("stay_at") or a.has("sweep_near") or a.has("sweep_area"), "the old patch has no hold on it")
	if held >= 0:
		assert_false(crew.is_claimed(held), "its tile is free for the crew it left")
	p.step(10.0)
	assert_gte(int(a["job"]), 0, "it finds work at the new hub")
	assert_lt(_g.distance_m(int(a["job"]), second), crew.region_m(), "inside the new hub's region")
	assert_eq(int(b["hub"]), Probe.HUB)
	assert_eq(_audit(p), "")
	var saved := crew.to_dict()
	crew.from_dict(saved)
	assert_eq(int(crew.units[0]["hub"]), second, "the new hub is what the save holds")
	assert_eq(str(crew.units[0]["role"]), "clean")

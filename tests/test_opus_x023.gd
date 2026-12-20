extends GutTest
## [X023] The arrival kits against the home crew cap (1 + 2 x base level). Pure data, mirrors
## SphereFleet.spawn_kit: a specialist takes its own job; a Multibot takes the first auto job
## with room (AutoGrow is on for later planets), else SphereRobotKinds.role_of(type, "") = clean.
## Pins the facts the real-game probe (tools/opus/x023) saw on Rime and states every kit's fit.


func _kit_jobs(robots: Array, cap: int) -> Dictionary:
	var jobs := {}
	for t: Variant in robots:
		var role := str(Economy.robots[str(t)].get("role", "clean"))
		var job := role
		if role == "any":
			job = ""
			for j: String in Fleet.AUTO_JOBS:
				if int(jobs.get(j, 0)) < cap:
					job = j
					break
			job = SphereRobotKinds.role_of(str(t), job)
		jobs[job] = int(jobs.get(job, 0)) + 1
	return jobs


## The lowest base level at which every job of the kit fits under the cap.
func _fit_level(jobs: Dictionary) -> int:
	var top := (Hub._hub_cfg()["levels"] as Array).size()
	for l: int in range(1, top + 1):
		var ok := true
		for j: String in jobs:
			if int(jobs[j]) > Fleet.crew_cap_at(l):
				ok = false
		if ok:
			return l
	return top + 1


func test_crew_cap_formula() -> void:
	assert_eq(Fleet.crew_cap_at(1), 3)
	assert_eq(Fleet.crew_cap_at(2), 5)
	assert_eq(Fleet.crew_cap_at(3), 7)


func test_every_kit_against_the_level_1_cap() -> void:
	var expect := {"ochre": [{"clean": 3, "haul": 1}, 1], "tidewell": [{"clean": 3, "haul": 2}, 1],
		"rime": [{"clean": 4, "haul": 3}, 2], "anvil": [{"clean": 7, "haul": 3}, 3]}
	var cap := Fleet.crew_cap_at(1)
	for k: int in range(1, Homeward.planets().size()):
		var pid := str(Homeward.planet_def(k).get("id", ""))
		var kit: Dictionary = Homeward.arrival_kit(k)
		var jobs := _kit_jobs(kit.get("robots", []), cap)
		var fit := _fit_level(jobs)
		gut.p("%s kit %s -> jobs %s at cap %d; all fit from base level %d" % [pid, str(kit.get("robots", [])), str(jobs), cap, fit])
		if expect.has(pid):
			assert_eq(jobs, expect[pid][0], pid + " kit jobs")
			assert_eq(fit, expect[pid][1], pid + " fit level")


func test_rime_kit_tiers_come_from_duplicate_json_keys() -> void:
	# data/homeward.json lists robot_tier keys twice for Rime and Anvil; the parser keeps the last.
	var rt: Dictionary = Homeward.arrival_kit(3).get("robot_tier", {})
	assert_eq(int(rt.get("scoopie", -1)), 1)
	assert_eq(int(rt.get("haulbug", -1)), 2)
	var at: Dictionary = Homeward.arrival_kit(4).get("robot_tier", {})
	assert_eq(int(at.get("scoopie", -1)), 3)
	assert_eq(int(at.get("haulbug", -1)), 3)


# --- Real SphereFleet / BotBay / SphereCrew: the kits at the home Bay -----------------------
# (rig borrowed from tests/test_opus_x006.gd, opus/X006-6762a034)

var _g: SphereGrid
var _t: SphereTerrain
var _old: Array = []


class RolloutYard extends Node3D:
	var launching := false
	var fleet: SphereFleet
	var _ruin_bits := {}


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_old = [GameState.flags, GameState.stats, GameState.currencies, GameState.orbit, GameState.world, PlanetCfg.current]
	PlanetCfg.current = "verdance"
	GameState.world = {"hub_level": 1}
	GameState.stats = {}
	GameState.orbit = {}
	var done: Array = []
	for t: String in ["scoopie", "haulbug", "multibot"]:
		done.append(Research.robot_requirement(t))
	GameState.flags = {"bench_tier": 2, "research": {"done": done}}
	GameState.currencies = {"cubes": BigNum.from_float(1.0e7), "parts": BigNum.from_float(1.0e6)}


func after_each() -> void:
	await get_tree().process_frame
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	GameState.currencies = _old[2]
	GameState.orbit = _old[3]
	GameState.world = _old[4]
	PlanetCfg.current = _old[5]


func _rig() -> Dictionary:
	var cells := SphereCells.new(_g.cell_count())
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	crew.hubs = PackedInt32Array([100])
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[100])
	crew.focus = lumi
	var yard := RolloutYard.new()
	add_child_autofree(yard)
	var fleet := SphereFleet.new()
	yard.fleet = fleet
	fleet.world = yard
	fleet.crew = crew
	yard.add_child(fleet)
	var home := BotBay.new()
	yard.add_child(home)
	home.setup(yard)
	home.global_position = lumi.global_position
	return {"fleet": fleet, "home": home, "crew": crew}


func _land(fleet: SphereFleet, k: int) -> void:
	var i := 0
	for t: Variant in Homeward.arrival_kit(k).get("robots", []):
		i += 1
		assert_false(fleet.spawn_kit(str(t), "Heir-%d" % i).is_empty())


func _money() -> Vector2:
	return Vector2(GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float())


func test_rime_kit_level_1_refuses_every_order_and_level_2_goes_one_over_once() -> void:
	var r := _rig()
	var fleet: SphereFleet = r.fleet
	_land(fleet, 3)
	assert_eq([fleet.crew_size("clean"), fleet.crew_size("haul"), fleet.crew_cap()], [4, 3, 3], "Rime kit lands 4/3 cleaners")
	var m0 := _money()
	for rid: String in ["scoopie", "haulbug"]:
		assert_false(fleet.start_order(r.home, rid), "L1 " + rid)
	assert_eq(fleet.build_block_reason("scoopie"), tr("No room for more robots."), "O065 F2 wording at 4/3")
	assert_eq(fleet.build_block_reason("haulbug"), tr("Crew full (%d/%d): upgrade the base") % [3, 3])
	assert_eq(_money(), m0, "nothing charged")
	GameState.world["hub_level"] = 2
	assert_true(fleet.start_order(r.home, "scoopie"))
	assert_not_null(fleet.build("scoopie", Vector3.ZERO))  # fills 5/5 during assembly
	fleet.advance_orders(61.0)
	assert_true(fleet.release_order(r.home, "scoopie"))
	assert_eq(fleet.crew_size("clean"), 6, "the paid robot goes one over (cap 5 + 1)")
	assert_true(fleet.start_order(r.home, "haulbug"))
	while fleet.join_crew("haulbug") != "":
		assert_not_null(fleet.build("haulbug", Vector3.ZERO))
	fleet.advance_orders(61.0)
	var m1 := _money()
	assert_eq(fleet.release_role(r.home, "haulbug"), "", "the Bay is already one over: refund")
	assert_true(fleet.release_order(r.home, "haulbug"))
	assert_eq(fleet.crew_size("haul"), 5)
	assert_gt(_money().x, m1.x, "refunded")
	var names := {}
	for u: Dictionary in r.crew.robots():
		names[u["name"]] = true
	assert_eq(names.size(), r.crew.robots().size(), "no duplicate names")


func test_anvil_kit_over_cap_turns_a_paid_hauler_into_a_refund_at_level_2() -> void:
	var r := _rig()
	var fleet: SphereFleet = r.fleet
	_land(fleet, 4)
	assert_eq([fleet.crew_size("clean"), fleet.crew_size("haul")], [7, 3], "Anvil kit (multibot joins clean: haul is full at cap 3)")
	GameState.world["hub_level"] = 2  # cap 5: cleaners 7 (two over from the kit), haulers 3/5
	assert_true(fleet.start_order(r.home, "haulbug"), "a hauler order is open")
	while fleet.join_crew("haulbug") != "":
		assert_not_null(fleet.build("haulbug", Vector3.ZERO))
	fleet.advance_orders(61.0)
	var m := _money()
	assert_eq(fleet.release_role(r.home, "haulbug"), "", "no one-over: the kit already put this Bay over")
	assert_true(fleet.release_order(r.home, "haulbug"))
	assert_eq(fleet.crew_size("haul"), 5)
	assert_gt(_money().x, m.x, "full refund, nothing lost")
	GameState.world["hub_level"] = 3  # cap 7: the kit fits; the same order now goes one over
	assert_true(fleet.start_order(r.home, "haulbug"))
	while fleet.join_crew("haulbug") != "":
		assert_not_null(fleet.build("haulbug", Vector3.ZERO))
	fleet.advance_orders(61.0)
	assert_true(fleet.release_order(r.home, "haulbug"))
	assert_eq(fleet.crew_size("haul"), 8)

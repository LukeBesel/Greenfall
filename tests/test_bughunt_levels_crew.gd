extends GutTest
## Robot levels on the round world: the look always follows the kind's level, a Locker colour goes
## on every robot of the kind and survives upgrades, saves and far robots coming near.

const LOOKS: Array[String] = ["salvage", "restored", "modern", "hover"]

var _g: SphereGrid
var _t: SphereTerrain
var _flags: Dictionary
var _cur: Dictionary
var _stats: Dictionary


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_flags = GameState.flags
	_cur = GameState.currencies
	_stats = GameState.stats
	GameState.flags = {"locker_owned": true, "skins_unlocked": ["aurora", "sprout", "bolt"]}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.from_float(1e12), "parts": BigNum.from_float(1e12)}


func after_each() -> void:
	GameState.flags = _flags
	GameState.currencies = _cur
	GameState.stats = _stats


func _world() -> Dictionary:
	var cells := SphereCells.new(_g.cell_count())
	var surface := SphereSurface.new(_g.radius_m)
	surface.height_fn = _t.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g.centers[c]
	var crew := SphereCrew.new()
	add_child_autofree(crew)
	crew.setup(_g, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[100])
	crew.focus = lumi
	var fleet := SphereFleet.new()
	fleet.crew = crew
	add_child_autofree(fleet)
	return {"crew": crew, "fleet": fleet, "lumi": lumi, "surface": surface}


func _far_hub() -> int:
	var best: int = 0
	var bd: float = 0.0
	for c: int in range(0, _g.cell_count(), 37):
		var d: float = _g.distance_m(100, c)
		if d > bd:
			bd = d
			best = c
	return best


func _head_colour(v: RobotVisual) -> Color:
	var m: Material = ((v._eye.get_parent() as Node3D).get_child(0) as MeshInstance3D).material_override
	return m.get_shader_parameter("paint_color") if m is ShaderMaterial else (m as StandardMaterial3D).albedo_color


func _check(crew: SphereCrew, why: String) -> void:
	for u: Dictionary in crew.robots():
		var want: String = LOOKS[int(GameState.flags.get("tier_" + str(u["type"]), 0))]
		assert_eq(int(u["tier"]), int(GameState.flags.get("tier_" + str(u["type"]), 0)), "%s: %s record level" % [why, u["name"]])
		if u["bot"] == null:
			continue
		var v := (u["bot"] as SphereBot).visual as RobotVisual
		assert_not_null(v, "%s: %s has a model" % [why, u["name"]])
		if v == null:
			continue
		assert_eq(v.look, want, "%s: %s look" % [why, u["name"]])
		var theme: String = RobotDesign.theme_for(str(u["type"]))
		assert_eq(v.theme_id, "" if want == "salvage" else theme, "%s: %s design" % [why, u["name"]])
		var bd := (u["bot"] as Node).get_node_or_null("Badge") as BotBadge
		if bd:
			assert_eq(bd.tier, int(u["tier"]), "%s: %s badge" % [why, u["name"]])
		var lv: Node = (u["bot"] as Node).get_node_or_null(Liveries.NODE_NAME)
		var want_l: String = RobotDesign.livery_for(str(u["type"]), want)
		assert_eq(str(lv.get_meta("livery", "")) if lv else "", want_l, "%s: %s livery" % [why, u["name"]])


func test_looks_follow_the_level_for_near_far_and_reloaded_robots() -> void:
	var w := _world()
	var crew: SphereCrew = w["crew"]
	var fleet: SphereFleet = w["fleet"]
	var far := _far_hub()
	crew.hubs = [100, far] if "hubs" in crew else []
	var ring: Array = _g.cells_around(100, 2)
	var n := 0
	for type_id: String in ["scoopie", "haulbug", "skimmer", "multibot", "finder", "seedling", "drip"]:
		for k: int in 3:
			crew.spawn(type_id, 0, ring[n % ring.size()], 100, "%s-%d" % [type_id, k])
			n += 1
		crew.spawn(type_id, 0, far, far, "%s-far" % type_id)
	_check(crew, "fresh")
	assert_true(RobotDesign.set_theme(fleet, "scoopie", "sprout"))
	GameState.flags["livery"] = "livery_neon"
	_check(crew, "colour at level 1")
	assert_true(fleet.upgrade_tier("scoopie"))
	assert_true(fleet.upgrade_tier("haulbug"))
	_check(crew, "after one upgrade")
	for u: Dictionary in crew.robots():
		if u["type"] == "scoopie" and u["bot"] != null:
			assert_eq(_head_colour((u["bot"] as SphereBot).visual), PatchModel.VARIANTS["sprout"]["paint"], "the colour chosen as garbage shows")
	# a save and a load
	var saved: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	crew.from_dict(saved)
	_check(crew, "after a load")
	assert_true(fleet.upgrade_tier("scoopie"))
	assert_true(fleet.upgrade_tier("scoopie"))
	assert_false(fleet.upgrade_tier("scoopie"), "no fifth level")
	assert_true(RobotDesign.set_theme(fleet, "scoopie", "bolt"))
	_check(crew, "full design")
	# Lumi flies to the far base: the far records come near
	(w["lumi"] as Node3D).global_position = (w["surface"] as SphereSurface).ground(_g.centers[far])
	for i: int in 40:
		crew.tick(0.1)
	var seen := 0
	for u: Dictionary in crew.robots():
		if int(u["hub"]) == far and u["bot"] != null:
			seen += 1
	assert_gt(seen, 0, "the far crew has bodies now")
	_check(crew, "at the far base")
	# hired there
	GameState.flags["research"] = {"done": [Research.robot_requirement("scoopie")]}
	var had: int = crew.count("scoopie")
	fleet.build("scoopie", (w["lumi"] as Node3D).global_position)
	assert_eq(crew.count("scoopie"), had + 1, "one more Scoopie")
	_check(crew, "hired at the far base")
	await get_tree().process_frame


func test_upgrades_and_colour_changes_leave_nothing_behind() -> void:
	var w := _world()
	var crew: SphereCrew = w["crew"]
	var fleet: SphereFleet = w["fleet"]
	var ring: Array = _g.cells_around(100, 3)
	for k: int in 30:
		crew.spawn(["scoopie", "haulbug", "skimmer"][k % 3], 0, ring[k % ring.size()], 100, "B-%d" % k)
	for type_id: String in ["scoopie", "haulbug", "skimmer"]:
		assert_true(fleet.upgrade_tier(type_id))
	# once round every design first: meshes and shaders made once and shared stay for good
	for id: String in ["sprout", "bolt", ""]:
		for type_id: String in ["scoopie", "haulbug", "skimmer"]:
			RobotDesign.set_theme(fleet, type_id, id)
			RobotDesign.set_field(fleet, type_id, "glow", {"sprout": "mint", "bolt": "amber", "": ""}[id])
	await get_tree().create_timer(2.5).timeout  # the upgrade's rings fade
	var nodes0: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var res0: int = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	var orphans0: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for i: int in 20:
		for type_id: String in ["scoopie", "haulbug", "skimmer"]:
			assert_true(RobotDesign.set_theme(fleet, type_id, ["sprout", "bolt", ""][i % 3]))
			assert_true(RobotDesign.set_field(fleet, type_id, "glow", ["mint", "amber", ""][i % 3]))
		await get_tree().process_frame
	# back to what it wore at the start
	for type_id: String in ["scoopie", "haulbug", "skimmer"]:
		RobotDesign.set_theme(fleet, type_id, "")
		RobotDesign.set_field(fleet, type_id, "glow", "")
	for i: int in 4:
		await get_tree().process_frame
	var nodes1: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var res1: int = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	gut.p("nodes %d -> %d, resources %d -> %d, orphans %d -> %d" % [nodes0, nodes1, res0, res1, orphans0, int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))])
	assert_lt(absi(nodes1 - nodes0), 40, "nodes after 20 colour changes")
	assert_lt(res1 - res0, 100, "resources after 20 colour changes")
	# 20 level changes: push the level up and down by hand, as an upgrade does
	for i: int in 20:
		GameState.flags["tier_scoopie"] = i % 3
		assert_true(fleet.upgrade_tier("scoopie"))
		await get_tree().process_frame
	GameState.flags["tier_scoopie"] = 0
	fleet.upgrade_tier("scoopie")
	await get_tree().create_timer(2.5).timeout
	var nodes2: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var res2: int = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	gut.p("nodes %d -> %d, resources %d -> %d" % [nodes1, nodes2, res1, res2])
	assert_lt(absi(nodes2 - nodes1), 60, "nodes after 20 upgrades")
	assert_lt(res2 - res1, 100, "resources after 20 upgrades")


func test_a_colour_costs_nothing_and_is_never_charged_again() -> void:
	var w := _world()
	var crew: SphereCrew = w["crew"]
	var fleet: SphereFleet = w["fleet"]
	crew.spawn("scoopie", 0, 100, 100, "A")
	var before := GameState.currencies.duplicate(true)
	assert_true(RobotDesign.set_theme(fleet, "scoopie", "sprout"))
	crew.spawn("scoopie", 0, 100, 100, "B")
	assert_eq(str(GameState.currencies), str(before), "choosing and hiring charge no colour")
	assert_false(RobotDesign.set_theme(fleet, "scoopie", "nova"), "a design not earned is refused")
	assert_eq(RobotDesign.theme_for("scoopie"), "sprout")
	var cost: Dictionary = fleet.tier_requirements("scoopie")
	var cubes: float = (GameState.currencies["cubes"] as BigNum).to_float()
	assert_true(fleet.upgrade_tier("scoopie"))
	assert_almost_eq(cubes - (GameState.currencies["cubes"] as BigNum).to_float(), (cost["cost"] as BigNum).to_float(), 1.0, "only the upgrade is paid, once for the kind")
	assert_eq(RobotDesign.theme_for("scoopie"), "sprout")


## An old save's Seedling Mk III became a Scoopie Mk III (SaveManager.drop_planting keeps its level)
## while the Scoopies were still Mk I.
func test_buying_a_level_never_takes_one_from_a_robot_that_is_already_higher() -> void:
	var w := _world()
	var crew: SphereCrew = w["crew"]
	var fleet: SphereFleet = w["fleet"]
	var d: Vector3 = _g.centers[100]
	var old := {"version": 6, "flags": {"tier_seedling": 2}, "orbit": {"robots": {"v": 1, "robots": [
		{"name": "Old", "type": "scoopie", "tier": 0, "hub": 100, "dir": [d.x, d.y, d.z], "role": "clean"},
		{"name": "Fern", "type": "seedling", "tier": 2, "hub": 100, "dir": [d.x, d.y, d.z], "role": "plant"}]}}}
	old = SaveManager.drop_planting(old)
	crew.from_dict(old["orbit"]["robots"])
	var fern: Dictionary = crew.robots()[1]
	assert_eq(str(fern["type"]), "scoopie")
	assert_eq(int(fern["tier"]), 2, "the old save's Mk III is still one")
	assert_eq(((fern["bot"] as SphereBot).visual as RobotVisual).look, "modern")
	assert_true(fleet.upgrade_tier("scoopie"), "Scoopies to Mk II")
	assert_eq(int(crew.robots()[0]["tier"]), 1)
	assert_eq(int(fern["tier"]), 2, "paying for Mk II does not take Mk III away")
	assert_eq(((fern["bot"] as SphereBot).visual as RobotVisual).look, "modern")
	assert_eq(((fern["bot"] as SphereBot).get_node("Badge") as BotBadge).tier, 2)
	assert_true(fleet.upgrade_tier("scoopie"))
	assert_true(fleet.upgrade_tier("scoopie"))
	for u: Dictionary in crew.robots():
		assert_eq(int(u["tier"]), 3, "all at the top together")
		assert_eq(((u["bot"] as SphereBot).visual as RobotVisual).look, "hover")

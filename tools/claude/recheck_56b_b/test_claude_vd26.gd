extends GutTest
## VD26 (issue #98, Verdance queue): the Scoopie's Mk tier is raised at the workbench
## (SphereFleet.upgrade_tier, the Models row's own call) while the Fabricator is halfway through a
## paid Scoopie. The delivered worker's tier, capacity (hopper load), speed and skin (RobotVisual look,
## badge) are compared with the current tier, then far -> near (Lumi walks to its hub, the crew
## promotes it), then after a save/load (JSON, a new crew) both far and near.
## A Scoopie built before the upgrade and far at that moment is checked too (every robot of the
## type is upgraded). Fixture as tests/test_bot_fabricator.gd, crew visuals on.
## Notes and numbers: docs/qa/claude/vd26.md.

const PID: String = "vd26_planet"
const DT: float = 0.5
const HOME: int = 100
const FAR: int = 3000

var _g5: SphereGrid
var _t5: SphereTerrain
var _flags: Dictionary
var _cur: Dictionary
var _stats: Dictionary


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = {}
	for id: String in ["cubes", "parts"]:
		_cur[id] = GameState.get_currency(id).to_float()


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	for id: String in _cur:
		GameState.currencies[id] = BigNum.from_float(float(_cur[id]))


func _crew(lumi: Node3D) -> SphereCrew:
	var cells := SphereCells.new(_g5.cell_count())
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	var crew := SphereCrew.new()
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))  # visuals on
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.hubs = PackedInt32Array([HOME, FAR])
	crew.set_process(false)
	crew.focus = lumi
	return crew


func _lumi_at(cell: int) -> Node3D:
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = _g5.centers[cell].normalized() * (_g5.radius_m + _t5.height(_g5.centers[cell].normalized()))
	return lumi


func _fab(crew: SphereCrew, deliver_to: int, made: Array) -> BotFabricator:
	var f := BotFabricator.new()
	add_child_autofree(f)
	f.planet_id = PID
	f.set_process(false)
	BotFabricator.state(PID)["built"] = true
	f.cap = 50
	f.only_types = ["scoopie"]
	f.set_mix({"scoopie": 1})
	f.count_fn = func() -> int: return crew.robots().size()
	f.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, [{"cell": deliver_to}], t, tier)
	f.robot_made.connect(func(t: String) -> void: made.append(crew.robots()[crew.robots().size() - 1]))
	return f


## What a robot is: tier, capacity (hopper load), the speed it moves at (near bot or far record), its look.
func _what(crew: SphereCrew, u: Dictionary) -> Dictionary:
	var b: SphereBot = u["bot"]
	var look: String = ""
	if b != null and b.visual != null and "look" in b.visual:
		look = str(b.visual.get("look"))
	var badge: Node = b.get_node_or_null("Badge") if b != null else null
	return {"near": b != null, "tier": int(u["tier"]), "capacity": crew._capacity(u),
		"speed": snappedf(b.speed if b != null else float((u["rec"] as Dictionary).get("speed", -1.0)), 0.001),
		"look": look, "badge": badge != null}


func _want(tier: int, near: bool) -> Dictionary:
	return {"near": near, "tier": tier, "capacity": Economy.robot_stat("scoopie", "capacity", tier),
		"speed": snappedf(SphereRobotKinds.speed("scoopie", tier), 0.001),
		"look": str(Economy.robot_tiers[tier].get("look", "salvage")) if near else "", "badge": near}


func _settle(crew: SphereCrew) -> void:
	for i: int in 3:
		crew.tick(0.3)


## Runs the order to half, upgrades Mk 0 -> 1 at the bench, finishes it. Returns the new unit.
func _assemble_and_upgrade(crew: SphereCrew, f: BotFabricator, made: Array) -> Dictionary:
	GameState.flags["tier_scoopie"] = 0
	GameState.currencies["cubes"] = BigNum.from_float(1.0e7)
	GameState.currencies["parts"] = BigNum.from_float(1.0e6)
	var sf := SphereFleet.new()
	sf.crew = crew
	add_child_autofree(sf)
	var bs: float = float(BotFabricator.cfg()["build_s"])
	f.tick(DT)
	while float(BotFabricator.state(PID)["t"]) < 0.5:
		f.tick(DT)
	assert_eq(str(BotFabricator.state(PID)["cur"]), "scoopie", "a Scoopie in assembly")
	var m: Vector2 = Vector2(GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float())
	assert_true(sf.upgrade_tier("scoopie"), "Mk upgrade bought at the bench mid-assembly")
	assert_eq(int(GameState.flags.get("tier_scoopie", 0)), 1)
	var paid: Vector2 = m - Vector2(GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float())
	gut.p("Mk II upgrade paid %s" % str(paid))
	while made.is_empty() and float(BotFabricator.state(PID)["t"]) < 2.0:
		f.tick(DT)
	assert_eq(made.size(), 1, "delivered")
	return made[0] if not made.is_empty() else {}


func _reload(crew: SphereCrew, lumi: Node3D) -> SphereCrew:
	var d: Variant = JSON.parse_string(JSON.stringify(crew.to_dict()))
	var c2: SphereCrew = _crew(lumi)
	c2.from_dict(d)
	_settle(c2)
	return c2


func _by_name(crew: SphereCrew, nm: String) -> Dictionary:
	for u: Dictionary in crew.robots():
		if str(u["name"]) == nm:
			return u
	return {}


func test_upgrade_mid_assembly_far_delivery_then_near_and_reload() -> void:
	var lumi: Node3D = _lumi_at(HOME)
	var crew: SphereCrew = _crew(lumi)
	var made: Array = []
	var old: Dictionary = crew.spawn("scoopie", 0, FAR, FAR, "Old-1")  # built before, far
	var f: BotFabricator = _fab(crew, FAR, made)
	var u: Dictionary = _assemble_and_upgrade(crew, f, made)
	_settle(crew)
	var nm: String = str(u["name"])
	var a: Dictionary = _what(crew, u)
	gut.p("new, far: %s" % str(a))
	assert_eq(a, _want(1, false), "the new worker, far: Mk II tier, capacity and speed")
	var o: Dictionary = _what(crew, old)
	gut.p("built before the upgrade, far: %s" % str(o))
	assert_eq(int(o["tier"]), 1, "the older far Scoopie is Mk II too")
	# Side finding (not the worker in assembly): SphereFleet.upgrade_tier sets u["tier"] but not a
	# far record's rec["speed"], which SphereCrewSim.advance moves it at; it stays at Mk I speed
	# until it is promoted near or the game is reloaded.
	assert_eq(o["speed"], _want(1, false)["speed"], "the older far Scoopie moves at Mk II speed after the upgrade (far record speed %.2f, Mk II %.2f)" % [float(o["speed"]), float(_want(1, false)["speed"])])
	# Far -> near: Lumi walks to the far hub.
	lumi.global_position = _g5.centers[FAR].normalized() * (_g5.radius_m + _t5.height(_g5.centers[FAR].normalized()))
	_settle(crew)
	var b: Dictionary = _what(crew, u)
	gut.p("new, near: %s" % str(b))
	assert_eq(b, _want(1, true), "the new worker, promoted near: Mk II look, speed, capacity")
	assert_eq(_what(crew, old), _want(1, true), "the older one, promoted near: Mk II")
	# Reload while near, then far.
	var c2: SphereCrew = _reload(crew, lumi)
	var r: Dictionary = _what(c2, _by_name(c2, nm))
	gut.p("after reload, near: %s" % str(r))
	assert_eq(r, _want(1, true), "after the reload, near: Mk II")
	var lumi_home: Node3D = _lumi_at(HOME)
	var c3: SphereCrew = _reload(crew, lumi_home)
	var s: Dictionary = _what(c3, _by_name(c3, nm))
	gut.p("after reload, far: %s" % str(s))
	assert_eq(s, _want(1, false), "after the reload, far: Mk II")
	lumi_home.global_position = lumi.global_position
	_settle(c3)
	assert_eq(_what(c3, _by_name(c3, nm)), _want(1, true), "after the reload, far -> near: Mk II")


func test_upgrade_mid_assembly_near_delivery_and_reload() -> void:
	var lumi: Node3D = _lumi_at(HOME)
	var crew: SphereCrew = _crew(lumi)
	var made: Array = []
	var f: BotFabricator = _fab(crew, HOME, made)
	var u: Dictionary = _assemble_and_upgrade(crew, f, made)
	_settle(crew)
	var a: Dictionary = _what(crew, u)
	gut.p("new, near: %s" % str(a))
	assert_eq(a, _want(1, true), "the new worker, near: Mk II")
	var c2: SphereCrew = _reload(crew, lumi)
	assert_eq(_what(c2, _by_name(c2, str(u["name"]))), _want(1, true), "after the reload: Mk II")

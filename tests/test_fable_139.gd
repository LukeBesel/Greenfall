extends GutTest
## F139: a robot's paint after it changes yard, its type goes up a tier, the crew list is
## reordered, robots are added, and the save's flags go through JSON. Real SphereCrew,
## SphereFleet, RobotDesign and Liveries, with visible robots.

const Audit := preload("res://systems/fable/f139/paint_audit.gd")
const HOME := 100
const AWAY := 3000
const TYPES := ["scoopie", "haulbug"]

var grid: SphereGrid
var terrain: SphereTerrain
var crew: SphereCrew
var fleet: SphereFleet
var lumi: Node3D
var paints: Array[String] = [""]
var _saved: Array
var _dressed: Array = []


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)
	terrain = SphereTerrain.new(grid, 7)
	for l: Dictionary in Contracts.shop():
		paints.append(str(l["id"]))


func before_each() -> void:
	_saved = [GameState.flags, GameState.currencies, GameState.stats, GameState.upgrades, GameState.world, GameState.districts]
	GameState.flags = {}
	GameState.currencies = {}
	GameState.stats = {}
	GameState.upgrades = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	_dressed.clear()
	LockerCabinet.provision_landing_yard("verdance")
	GameState.flags["shop_owned"] = paints.slice(1)
	var cells := SphereCells.new(grid.cell_count())
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	crew = SphereCrew.new()
	crew.visuals = true
	add_child_autofree(crew)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	lumi = Node3D.new()
	add_child_autofree(lumi)
	crew.focus = lumi
	_stand(HOME)
	fleet = SphereFleet.new()
	fleet.crew = crew
	add_child_autofree(fleet)
	RobotDesign.register_hooks()
	assert_true(SphereCrew.dress_hooks.has(RobotDesign.dress_sphere), "the game's own dress hook is in place")
	# A witness after the game's own hook: which type each body was dressed as.
	SphereCrew.dress_hooks.append(_witness)


func after_each() -> void:
	SphereCrew.dress_hooks.erase(_witness)
	GameState.flags = _saved[0]
	GameState.currencies = _saved[1]
	GameState.stats = _saved[2]
	GameState.upgrades = _saved[3]
	GameState.world = _saved[4]
	GameState.districts = _saved[5]


func _witness(b: Node3D, _v: Node3D, type_id: String, tier: int) -> void:
	_dressed.append([b.get_instance_id(), type_id, tier])


func _stand(cell: int) -> void:
	lumi.global_position = crew.surface.ground(grid.centers[cell])
	for i: int in 6:
		crew.tick(0.5)


## Every dress call so far named the type and tier of the unit that owns that body now.
func _dress_calls_match() -> String:
	var owner := {}
	for u: Dictionary in crew.robots():
		if u.get("bot") != null and is_instance_valid(u["bot"]):
			owner[(u["bot"] as Node).get_instance_id()] = u
	var last := {}
	for d: Array in _dressed:
		last[d[0]] = d
	for id: int in owner:
		var u: Dictionary = owner[id]
		if not last.has(id):
			return "%s was never dressed" % u["name"]
		if str(last[id][1]) != str(u["type"]) or int(last[id][2]) != int(u["tier"]):
			return "%s (%s Mk %d) was last dressed as %s Mk %d" % [u["name"], u["type"], int(u["tier"]) + 1, last[id][1], int(last[id][2]) + 1]
	return ""


func _check(what: String) -> String:
	var faults := Audit.audit(crew)
	if not faults.is_empty():
		return "%s: %s" % [what, faults[0]]
	var calls := _dress_calls_match()
	return "" if calls == "" else "%s: %s" % [what, calls]


func _crew_of(n_each: int) -> void:
	for t: String in TYPES:
		for i: int in n_each:
			crew.spawn(t, fleet.tier_of(t), HOME, HOME)
	_stand(HOME)


func test_each_type_keeps_its_paint_through_tier_yard_and_reload() -> void:
	_crew_of(3)
	assert_eq(crew.near_count(), 6, "all six are visible at home")
	assert_true(RobotDesign.set_field(fleet, "scoopie", "livery", paints[1]))
	assert_true(RobotDesign.set_field(fleet, "haulbug", "livery", paints[2]))
	assert_eq(_check("after choosing"), "")
	var worn: Dictionary = Audit.worn(crew)
	for u: Dictionary in crew.robots():
		assert_eq(worn[u["name"]], paints[1] if u["type"] == "scoopie" else paints[2])
	# The type goes up a tier: every model is rebuilt.
	GameState.add_currency("cubes", BigNum.from_float(1.0e9))
	GameState.add_currency("parts", BigNum.from_float(1.0e6))
	assert_true(fleet.upgrade_tier("scoopie"))
	assert_eq(_check("after the Scoopies' tier upgrade"), "")
	assert_eq(Audit.worn(crew), worn, "same paints on the same robots")
	# One of each goes to the other yard and Lumi follows.
	var movers: Array = [crew.robots()[0], crew.robots()[3]]
	for u: Dictionary in movers:
		crew.transfer(u, AWAY)
	assert_eq(_check("after the transfer"), "")
	_stand(AWAY)
	assert_eq(_check("Lumi at the other yard"), "")
	for u: Dictionary in movers:
		assert_not_null(u["bot"], "visible there")
		assert_eq(Audit.worn(crew)[u["name"]], worn[u["name"]])
	# The save: flags through JSON, list in another order, back home.
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	crew.units.reverse()
	_stand(HOME)
	assert_eq(_check("home again after a reload and a reorder"), "")
	# "Plain" for one type is a choice of its own, not "whatever the fleet wears".
	GameState.flags["livery"] = paints[3]
	assert_true(RobotDesign.set_field(fleet, "haulbug", "livery", ""))
	crew.spawn("haulbug", fleet.tier_of("haulbug"), HOME, HOME)
	_stand(HOME)
	assert_eq(_check("plain Haul Bugs beside a fleet-wide paint"), "")


## Random traces: choose paints, upgrade, transfer, walk between yards, reorder, hire,
## reload. After every step each visible robot wears its own type's paint and was last
## dressed as itself.
func test_random_traces_never_bleed() -> void:
	var bad: Array[String] = []
	var steps := 0
	var kinds := {}
	for s: int in 40:
		if s > 0:
			after_each()
			before_each()
		var rng := RandomNumberGenerator.new()
		rng.seed = 139000 + s
		GameState.add_currency("cubes", BigNum.from_float(1.0e12))
		GameState.add_currency("parts", BigNum.from_float(1.0e9))
		GameState.flags["livery"] = paints[rng.randi_range(0, paints.size() - 1)]  # an old save's fleet-wide paint
		_crew_of(2)
		var here := HOME
		for step: int in 40:
			var k := rng.randi_range(0, 7)
			var what := ""
			match k:
				0, 1:
					var t: String = TYPES[rng.randi_range(0, 1)]
					var p: String = paints[rng.randi_range(0, paints.size() - 1)]
					RobotDesign.set_field(fleet, t, "livery", p)
					what = "%s chooses '%s'" % [t, p]
				2:
					var t: String = TYPES[rng.randi_range(0, 1)]
					what = "%s tier upgrade (%s)" % [t, str(fleet.upgrade_tier(t))]
				3:
					var all := crew.robots()
					var u: Dictionary = all[rng.randi_range(0, all.size() - 1)]
					var to := AWAY if int(u["hub"]) == HOME else HOME
					crew.transfer(u, to)
					what = "%s moves yard" % u["name"]
				4:
					here = AWAY if here == HOME else HOME
					_stand(here)
					what = "Lumi walks to the other yard"
				5:
					var a := rng.randi_range(0, crew.units.size() - 1)
					var b := rng.randi_range(0, crew.units.size() - 1)
					var tmp: Dictionary = crew.units[a]
					crew.units[a] = crew.units[b]
					crew.units[b] = tmp
					what = "list reordered"
				6:
					if crew.robots().size() < 10:
						var t: String = TYPES[rng.randi_range(0, 1)]
						crew.spawn(t, fleet.tier_of(t), here, here)
						_stand(here)
					what = "a hire"
				7:
					GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
					what = "reload"
			kinds[k] = int(kinds.get(k, 0)) + 1
			steps += 1
			var why := _check(what)
			if why != "":
				bad.append("seed %d step %d: %s" % [139000 + s, step, why])
				break
	gut.p("F139: 40 traces, %d steps, by kind %s, %d faults" % [steps, kinds, bad.size()])
	for line: String in bad.slice(0, 6):
		gut.p("  " + line)
	assert_eq(bad.size(), 0)


## The one mismatch found, pinned so the audit is known to see it. The old fleet-wide
## paint (flags.livery, Contracts.buy) reaches a visible globe robot only when it is next
## dressed: Liveries.sync walks the flat game's Robot nodes, and a SphereFleet has none.
## No screen calls Contracts.buy in this build (only the --livery dev hook sets the flag).
func test_fleet_wide_switch_is_not_seen_until_the_next_dress() -> void:
	_crew_of(2)
	assert_true(RobotDesign.set_field(fleet, "haulbug", "livery", paints[2]))
	assert_eq(_check("before"), "")
	GameState.flags["livery"] = paints[1]  # what Contracts.buy does
	Liveries.sync(fleet)                   # what WorldEvents does every second
	for i: int in 4:
		crew.tick(0.5)
	var faults := Audit.audit(crew)
	gut.p("F139 fleet-wide switch: %s" % [faults])
	assert_eq(faults.size(), 2, "the two Scoopies (no choice of their own) still wear nothing")
	for line: String in faults:
		assert_string_contains(line, "scoopie")
	_stand(AWAY)
	crew.max_near = 0
	crew.tick(0.5)
	crew.max_near = 48
	_stand(HOME)
	assert_eq(_check("after they were out of sight and back"), "", "the next dress puts it on; Haul Bugs kept their own")

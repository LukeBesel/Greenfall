extends GutTest
## The optional scale is one of the blocks on the way back from east Bellford.
## All other jobs still own their target, price, and spoken cue.

const Guide := preload("res://systems/glim/glim_guide.gd")
const HOME := 100
const WEST := {"id": "wend_west", "bank": "west", "type": "river", "text": "West"}


class Walker extends Patch:
	func _ready() -> void:
		pass


class Yard extends Node3D:
	var patch: Walker
	var fleet: SphereFleet
	var field: SphereField
	var outposts: Outposts


var yard: Yard
var crew: SphereCrew
var ob: Objectives
var nearby: int
var site: int
var _old: Array


func before_each() -> void:
	_old = [GameState.world, GameState.flags, GameState.currencies, Bellford.inst, SphereCrew.active, JunkCube.planet_radius]
	GameState.world = {}
	GameState.flags = {Bellford.FLAG_FIXED: true, "research": {"done": ["haul_rig"]}}
	yard = Yard.new()
	add_child_autofree(yard)
	var grid := SphereGrid.for_freq(32, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	var surface := SphereSurface.new(grid.radius_m)
	JunkCube.planet_radius = grid.radius_m
	var origin := grid.centers[HOME]
	var town := Bellford.new()
	autofree(town)
	Bellford.inst = town
	town.geo = BellfordRiver.frame(origin, grid.radius_m)
	town.geo.merge({"N": Vector2.RIGHT, "T": Vector2.DOWN, "D": 160.0, "A": 0.0, "L": 520.0,
		"bridge": {"a": 140.0, "b": 180.0}})
	town.bridge = BellfordBridge.new()
	yard.add_child(town.bridge)
	var ramp := SphereMath.advance(origin, SphereGrid.frame(origin).x, 140.0 / grid.radius_m)
	var start: Vector3 = ramp[0]
	var forward: Vector3 = ramp[1]
	town.bridge.global_transform = Transform3D(Basis(forward, start, forward.cross(start)), surface.ground(start))
	town.bridge.repair_anchor = Node3D.new()
	town.bridge.add_child(town.bridge.repair_anchor)
	nearby = grid.cell_at(BellfordRiver.to_dir(town.geo, Vector2(119, 0)))
	site = grid.cell_at(BellfordRiver.to_dir(town.geo, Vector2(125, 43)))
	var east := grid.cell_at(BellfordRiver.to_dir(town.geo, Vector2(224, 0)))
	town.west_cells = PackedInt32Array([nearby, site])
	town.east_cells = PackedInt32Array([east])
	cells.junk.fill(1.0)
	yard.field = SphereField.new(grid, SphereTerrain.new(grid, 4471), cells)
	yard.field.materialized.fill(1)
	yard.patch = Walker.new()
	yard.patch.process_mode = Node.PROCESS_MODE_DISABLED
	yard.add_child(yard.patch)
	yard.patch.global_position = yard.field.hex_center(nearby)
	yard.patch._focus_hex = nearby
	yard.outposts = Outposts.new()
	yard.add_child(yard.outposts)
	yard.outposts.cfg = Outposts.load_cfg()
	yard.outposts.world = yard
	yard.outposts._globe = true
	yard.outposts.spots.append({"hex": site})
	yard.outposts.items.append(autofree(Outpost.new()))
	var bill := yard.outposts.repair_cost(0)
	GameState.currencies = {"cubes": BigNum.from_float(bill.cubes), "parts": BigNum.from_float(bill.parts)}
	crew = SphereCrew.new()
	crew.visuals = false
	yard.add_child(crew)
	crew.setup(grid, cells, null, surface)
	crew.hub_cell = HOME
	crew.set_banks(5, town)
	crew.spawn("haulbug", 0, HOME)
	crew.focus = yard.patch
	for i: int in CrewTalk.PILE_NO_HAULER + CrewTalk.PILE_PER_HAULER:
		crew.bales.append({"cell": east, "claimed": ""})
	crew.short_haul[HOME] = CrewTalk.needs_hauler(crew, HOME)
	yard.fleet = autofree(SphereFleet.new())
	yard.fleet.crew = crew
	ob = autofree(Objectives.new())
	ob.world = yard
	ob.chain = [WEST]
	ob._river_id = "wend_west"


func after_each() -> void:
	GameState.world = _old[0]
	GameState.flags = _old[1]
	GameState.currencies = _old[2]
	Bellford.inst = _old[3]
	SphereCrew.active = _old[4]
	JunkCube.planet_radius = _old[5]


func test_second_driver_only_when_the_next_yard_and_crew_still_fit() -> void:
	var prior := PlanetCfg.current
	PlanetCfg.current = "verdance"
	GameState.flags["bench_tier"] = 2
	var fleet := yard.fleet
	crew.spawn("scoopie", 0, HOME)
	crew.spawn("scoopie", 0, HOME)
	var guide := Guide.new()
	var target := {"to": "hex"}
	var bill := Guide._crossing_budget(fleet)
	for key: String in bill:
		GameState.currencies[key] = BigNum.from_float(bill[key])
	var tip := guide._automatic_task(WEST, target, ob)
	assert_eq(tip.get("id"), "wend_west/haul")
	assert_eq(tip.get("hire_role"), "haul")
	assert_eq(tip.get("text"), CrewTalk.pile_line(crew, HOME))
	assert_eq(target, {"to": "hex"})
	assert_eq(fleet.count("haulbug"), 1)
	for key: String in ["parts", "cubes"]:
		GameState.currencies[key] = BigNum.from_float(bill[key] - 1)
		assert_false(guide._can_relieve_crossing(fleet), "protect every unit of " + key)
		GameState.currencies[key] = BigNum.from_float(bill[key])
	crew.bales[0].claimed = "already on the way"
	assert_false(guide._can_relieve_crossing(fleet), "recheck the live pile")
	crew.bales[0].claimed = ""
	var scale := {"to": "hex", "scale_cost": yard.outposts.repair_cost(0)}
	assert_eq(guide._automatic_task(WEST, scale, ob).get("id"), "wend_west", "the nearby outpost comes first")
	GameState.flags["glim_guide"] = {"wend_west/haul": true}
	assert_ne(guide._automatic_task(WEST, target, ob).get("id"), "wend_west/haul")
	var price := fleet.build_cost("haulbug").to_float()
	var parts := fleet.build_parts("haulbug").to_float()
	crew.spawn("haulbug", 0, HOME)
	assert_false(guide._can_relieve_crossing(fleet), "never suggest a third driver")
	var remaining := HubPlan.wake_cost("verdance").duplicate()
	for building: String in ["bench", "bot_bay"]:
		var cost := FarYard.cost("verdance", building)
		for key: String in cost:
			remaining[key] = float(remaining.get(key, 0)) + float(cost[key])
	for model: String in ["scoopie", "haulbug"]:
		remaining.cubes += fleet.build_cost(model).to_float()
		remaining.parts += fleet.build_parts(model).to_float()
	assert_almost_eq(float(bill.cubes) - price, float(remaining.cubes), 0.001)
	assert_almost_eq(float(bill.parts) - parts, float(remaining.parts), 0.001)
	PlanetCfg.current = prior


func test_one_return_block_offers_the_local_price_without_charging_or_requiring_it() -> void:
	ob._set_hex(ob._pick_hex())
	assert_eq(ob.target_hex, site)
	var marker := ob.step_target(WEST)
	var price := yard.outposts.repair_cost(0)
	assert_eq(marker.to, "hex")
	assert_eq(marker.get("scale_cost"), price)
	var cue := Guide.new().task_cue(WEST, marker, ob)
	assert_eq(cue.id, "wend_west")
	assert_string_contains(cue.text, Outposts.cost_text(price))
	assert_eq(ob.step_price(WEST), {}, "no mandatory bill on the cleanup objective")
	assert_true(Hub.can_pay(price))
	assert_eq(yard.outposts.level_of(0), 0)
	yard.patch.global_position = yard.field.hex_center(HOME)
	ob._set_hex(ob._pick_hex())
	assert_eq(ob.target_hex, nearby, "walking away restores normal targeting")
	assert_false(ob.step_target(WEST).has("scale_cost"))


func test_prior_work_and_the_first_crossing_are_never_replaced() -> void:
	ob._river_id = "wend_approach"
	assert_eq(ob._pick_hex(), nearby)
	ob._river_id = "wend_west"
	yard.field.hex_left[nearby] = 0.9
	assert_eq(ob._pick_hex(), nearby)
	yard.field.hex_left[nearby] = 1.0
	ob._set_hex(nearby)
	assert_eq(ob._pick_hex(), nearby)
	ob._set_hex(-1)
	ob.situation = "urgent"
	ob.situation_to = "home"
	assert_eq(ob._pick_hex(), nearby)


func test_continue_outlines_the_saved_hex_again() -> void:
	ob._river_id = "wend_approach"
	ob._set_hex(site)
	assert_eq(int(GameState.flags["outlined_hex"]), site, "the save knows the outlined hex")
	ob.target_hex = -1  # a fresh load
	ob._saved_hex = int(GameState.flags["outlined_hex"])
	assert_eq(ob._pick_hex(), site, "not the neighbour a fresh pick finds")
	ob.target_hex = -1
	assert_eq(ob._pick_hex(), nearby, "only once: after that the usual pick")
	yard.field.locked[site] = true
	ob._saved_hex = site
	assert_eq(ob._pick_hex(), nearby, "a hex that can't be cleaned any more is not brought back")


func test_the_shortcut_needs_a_reachable_station_a_real_backlog_and_an_affordable_repair() -> void:
	var parts := GameState.get_currency("parts")
	GameState.currencies.parts = parts.sub(BigNum.from_float(1))
	assert_eq(ob._pick_hex(), nearby)
	GameState.currencies.parts = parts
	yard.field.hex_water[site] = 1
	assert_eq(ob._pick_hex(), nearby)
	yard.field.hex_water[site] = 0
	crew.short_haul[HOME] = false
	assert_eq(ob._pick_hex(), nearby)
	crew.short_haul[HOME] = true
	for bale: Dictionary in crew.bales:
		bale.cell = nearby
	assert_eq(ob._pick_hex(), nearby, "the west pile has no need for a crossing")

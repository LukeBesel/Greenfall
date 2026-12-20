extends GutTest
## [X006] One cap rule for Bot Bay hires on a round planet (docs/opus/X006.md).
## Rule: a new robot needs room under the Fabricator's planet cap (BotFabricator.cap_for_cells)
## and under its Bay's job crew limit. A paid Bay order may go one over at release, at most one
## per Bay (Lucas, 15 Dec). Nothing removes a robot: a save already over the cap keeps them all.
## Runs the real SphereFleet / BotBay / SphereCrew / BotFabricator code. The rule's two functions
## live in systems/opus/x006/capped_fleet.gd until Codex applies the diff; once SphereFleet itself
## has planet_cap(), every test runs on production SphereFleet instead.

const CAPPED := preload("res://systems/opus/x006/capped_fleet.gd")

var _g: SphereGrid
var _t: SphereTerrain
var _far: int = -1
var _mid: int = -1  # a third hub with no Bay: robots from older hires and the Fabricator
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
	var bd: float = 0.0
	for c: int in range(0, _g.cell_count(), 37):
		var d: float = _g.distance_m(100, c)
		if d > bd:
			bd = d
			_far = c
	var half := bd * 0.5
	var bm: float = INF
	for c: int in range(0, _g.cell_count(), 37):
		var e: float = absf(_g.distance_m(100, c) - half) + absf(_g.distance_m(_far, c) - half)
		if e < bm:
			bm = e
			_mid = c


func before_each() -> void:
	_old = [GameState.flags, GameState.stats, GameState.currencies, GameState.orbit, GameState.world, PlanetCfg.current]
	PlanetCfg.current = "verdance"
	GameState.world = {}
	GameState.stats = {}
	GameState.orbit = {"bot_bays": {"1": true}}
	var done: Array = []
	for t: String in ["scoopie", "haulbug", "finder"]:
		done.append(Research.robot_requirement(t))
	GameState.flags = {"bench_tier": 2, "research": {"done": done}}
	GameState.currencies = {"cubes": BigNum.from_float(1.0e20), "parts": BigNum.from_float(1.0e20)}  # prices grow per robot


func after_each() -> void:
	await get_tree().process_frame  # flush queued rollout stand-ins
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	GameState.currencies = _old[2]
	GameState.orbit = _old[3]
	GameState.world = _old[4]
	PlanetCfg.current = _old[5]


static func patched() -> bool:
	var f := SphereFleet.new()
	var yes := f.has_method("planet_cap")
	f.free()
	return yes


func _crew() -> SphereCrew:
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
	crew.hubs = PackedInt32Array([100, _far, _mid])
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g.centers[100])
	crew.focus = lumi
	return crew


## {fleet, home, far}: a fleet on `crew` with the home Bay (hub 100) and Bay "1" (the far hub).
func _rig(crew: SphereCrew, shipped: bool = false) -> Dictionary:
	var yard := RolloutYard.new()
	add_child_autofree(yard)
	var fleet: SphereFleet = SphereFleet.new() if shipped or patched() else CAPPED.new()
	yard.fleet = fleet
	fleet.world = yard
	fleet.crew = crew
	yard.add_child(fleet)
	var home := BotBay.new()
	var far := BotBay.new()
	yard.add_child(home)
	yard.add_child(far)
	home.setup(yard)
	far.setup(yard, "1")
	home.global_position = crew.focus.global_position
	far.global_position = crew.surface.ground(_g.centers[_far])
	assert_eq(crew.nearest_hub(crew.grid.centers[crew.grid.cell_at(home.build_point())]), 100)
	assert_eq(crew.nearest_hub(crew.grid.centers[crew.grid.cell_at(far.build_point())]), _far)
	return {"fleet": fleet, "home": home, "far": far}


func _fill(crew: SphereCrew, hub: int, type_id: String, n: int, tag: String) -> void:
	var role := Fleet.crew_of_type(type_id)
	for i: int in n:
		crew.spawn(type_id, 1, hub, hub, "%s-%s-%d" % [tag, type_id, i], role)


## Verdance's real cap. The rule reads the planet's globe spec, not this small test grid.
func _cap() -> int:
	return BotFabricator.cap_for_cells(GlobeSpec.cells_for(int(GlobeSpec.of("verdance").frequency)))


## Robots of earlier hires at the third base, mixed so no job there matters to either Bay.
func _bulk(crew: SphereCrew, n: int, tag: String = "old") -> void:
	for i: int in n:
		var t: String = "scoopie" if i % 4 != 3 else "haulbug"
		crew.spawn(t, 1, _mid, _mid, "%s-%d" % [tag, i], Fleet.crew_of_type(t))


func _names(crew: SphereCrew) -> Array:
	var out: Array = []
	for u: Dictionary in crew.robots():
		out.append("%s|%s|%d" % [u["name"], u["type"], int(u["hub"])])
	out.sort()
	return out


func _fab(crew: SphereCrew) -> BotFabricator:
	var fab: BotFabricator = autofree(BotFabricator.new())
	fab.planet_id = "verdance"
	fab.cap = _cap()  # as _wire on the live globe: cap_for_cells of the globe's cells
	fab.count_fn = func() -> int: return crew.robots().size()
	return fab


func test_verdance_numbers() -> void:
	# The O054 ceiling: 10 Bays x 3 jobs x (1 + 2 x level 5) + 1 finder.
	assert_eq(BotFabricator.cap_for_cells(163842), 98)
	assert_eq(Fleet.crew_cap_at(5), 11)
	assert_eq(10 * 3 * Fleet.crew_cap_at(5) + 1, 331)
	# Under the rule: the cap, plus at most one paid robot per Bay, plus the one finder.
	assert_eq(98 + 10 + 1, 109)
	assert_eq(_cap(), 98, "the rule reads Verdance's globe spec")
	assert_eq(GlobeSpec.cells_for(int(GlobeSpec.of("verdance").frequency)), 163842)


## Reproduction on shipped SphereFleet: the Bay hires while the planet is at the Fabricator cap.
func test_shipped_bay_hires_past_the_fabricator_cap() -> void:
	var crew := _crew()
	_fill(crew, _far, "scoopie", 3, "far")
	_fill(crew, _far, "haulbug", 3, "far")
	_bulk(crew, _cap() - 6)
	var rig := _rig(crew, true)
	var fleet: SphereFleet = rig.fleet
	var fab := _fab(crew)
	assert_true(fab.at_verdance_limit(), "the Fabricator stops here")
	if patched():
		assert_false(fleet.start_order(rig.home, "scoopie"), "patched production: no Bay hire at the cap")
		return
	assert_eq(fleet.build_block_reason("scoopie"), "", "shipped: only the home job crew is checked")
	assert_true(fleet.start_order(rig.home, "scoopie"))
	fleet.advance_orders(60.0)
	assert_true(fleet.release_order(rig.home, "scoopie"))
	assert_eq(fleet.robot_total(), _cap() + 1)
	# Keep going: every job at every Bay fills to its own limit, whatever the planet holds.
	_fill(crew, 100, "scoopie", 2, "home")
	assert_true(fleet.start_order(rig.home, "haulbug"))
	fleet.advance_orders(60.0)
	assert_true(fleet.release_order(rig.home, "haulbug"))
	assert_eq(fleet.robot_total(), _cap() + 4, "planet past cap, nothing stops the Bay")


func test_rule_blocks_new_hires_at_the_planet_cap() -> void:
	var crew := _crew()
	_fill(crew, _far, "scoopie", 3, "far")
	_fill(crew, _far, "haulbug", 2, "far")
	_bulk(crew, _cap() - 6)
	var rig := _rig(crew)
	var fleet: SphereFleet = rig.fleet
	assert_eq(fleet.call("planet_cap"), _cap())
	assert_eq(fleet.call("planet_cap"), _fab(crew).cap, "one number for Bay and Fabricator")
	assert_eq(fleet.robot_total(), _cap() - 1)
	assert_eq(fleet.build_block_reason("scoopie"), "", "room for one")
	_fill(crew, 100, "haulbug", 1, "fab")
	assert_eq(fleet.robot_total(), _cap())
	var cubes := GameState.get_currency("cubes").to_float()
	for t: String in ["scoopie", "haulbug"]:
		assert_eq(fleet.build_block_reason(t), tr("No room for more robots."))
		assert_false(fleet.start_order(rig.home, t))
		assert_false(fleet.start_order(rig.far, t))
		assert_null(fleet.build(t, Vector3.ZERO), "the bench uses the same rule")
	assert_eq(GameState.get_currency("cubes").to_float(), cubes, "nothing charged")
	assert_eq(fleet.bay_orders().size(), 0)
	assert_eq(fleet.robot_total(), _cap())
	# The one Parts Finder is exempt (it only finds Parts and is not a crew robot).
	assert_eq(fleet.build_block_reason("finder"), "")
	# A locked type still says why it is locked, not that the planet is full.
	GameState.flags.research = {"done": []}
	assert_ne(fleet.build_block_reason("haulbug"), tr("No room for more robots."))


func test_a_paid_order_goes_one_over_per_bay_and_no_further() -> void:
	var crew := _crew()
	_fill(crew, _far, "scoopie", 2, "far")
	_fill(crew, _far, "haulbug", 1, "far")
	_bulk(crew, _cap() - 6)
	var rig := _rig(crew)
	var fleet: SphereFleet = rig.fleet
	var fab := _fab(crew)
	assert_true(fleet.start_order(rig.home, "scoopie"))
	assert_true(fleet.start_order(rig.far, "scoopie"))
	assert_false(fleet.start_order(rig.home, "haulbug"), "one order per Bay")
	# While both assemble, the Fabricator fills the planet to its cap, all at home.
	var n := 0
	while not fab.at_verdance_limit():
		_fill(crew, 100, "scoopie", 1, "fab%d" % n)
		n += 1
	assert_eq(fleet.robot_total(), _cap())
	assert_eq(fleet.crew_size("clean"), fleet.crew_cap(), "home job crew full too")
	var cubes := GameState.get_currency("cubes").to_float()
	fleet.advance_orders(60.0)
	assert_eq(fleet.release_role(rig.home, "scoopie"), "clean", "paid: one over")
	assert_true(fleet.release_order(rig.home, "scoopie"))
	assert_eq(fleet.crew_size("clean"), fleet.crew_cap() + 1)
	assert_true(fleet.release_order(rig.far, "scoopie"))
	assert_eq(GameState.get_currency("cubes").to_float(), cubes, "no refund: both paid robots out")
	assert_eq(fleet.robot_total(), _cap() + 2, "cap + one per Bay")
	assert_eq(n, 3, "the Fabricator stopped at the cap")
	# Nothing more from either Bay or the bench.
	for bay: BotBay in [rig.home, rig.far]:
		for t: String in ["scoopie", "haulbug"]:
			assert_false(fleet.start_order(bay, t))
	# A second paid receipt at a Bay already one over is refunded, not stacked.
	GameState.currencies["cubes"] = BigNum.zero()
	cubes = 0.0
	fleet.bay_orders()[rig.home.key] = {"type": "scoopie", "left": 0.0, "paid": {"parts": 30.0, "cubes": 150.0}}
	assert_eq(fleet.release_role(rig.home, "scoopie"), "")
	assert_true(fleet.release_order(rig.home, "scoopie"))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), cubes + 150.0, 0.01, "refunded")
	assert_eq(fleet.robot_total(), _cap() + 2)


func test_legacy_save_over_the_cap_keeps_every_robot_and_takes_no_new_ones() -> void:
	# A save made on shipped code: 294 robots (3x the cap of 98), the home base far over its job
	# limits, and two paid orders ready on the pads.
	var old_crew := _crew()
	_fill(old_crew, 100, "scoopie", 6, "home")
	_fill(old_crew, 100, "haulbug", 6, "home")
	_fill(old_crew, _far, "scoopie", 3, "far")
	_fill(old_crew, _far, "haulbug", 3, "far")
	_bulk(old_crew, 3 * _cap() - 18)
	var before := _names(old_crew)
	assert_eq(before.size(), 3 * _cap())
	var orders := {
		BotBay.HOME: {"type": "scoopie", "left": 0.0, "paid": {"parts": 30.0, "cubes": 150.0}},
		"1": {"type": "scoopie", "left": 0.0, "paid": {"parts": 30.0, "cubes": 150.0}},
	}
	GameState.flags["bay_orders_verdance"] = orders
	var save := JSON.stringify({"robots": old_crew.to_dict(), "flags": GameState.flags})
	# Continue: a new crew reads the save.
	var data: Dictionary = JSON.parse_string(save)
	GameState.flags = data.flags
	var crew := _crew()
	crew.from_dict(data.robots)
	assert_eq(_names(crew), before, "every robot kept, same names, types and hubs")
	var rig := _rig(crew)
	var fleet: SphereFleet = rig.fleet
	assert_eq(fleet.bay_orders().size(), 2, "the paid orders survive too")
	assert_eq(fleet.build_block_reason("scoopie"), tr("No room for more robots."))
	assert_eq(fleet.build_block_reason("haulbug"), tr("No room for more robots."))
	GameState.currencies["cubes"] = BigNum.zero()
	var cubes := 0.0
	# Far Bay: no job is over its limit there, so its paid robot goes one over.
	assert_true(fleet.release_order(rig.far, "scoopie"))
	# Home Bay: already over (6 > 3), so the paid robot is refunded, never stacked.
	assert_true(fleet.release_order(rig.home, "scoopie"))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), cubes + 150.0, 0.01)
	assert_eq(fleet.robot_total(), 3 * _cap() + 1)
	for name: String in before:
		assert_has(_names(crew), name)
	for bay: BotBay in [rig.home, rig.far]:
		assert_false(fleet.start_order(bay, "scoopie"), "no new hires past the cap")
		assert_false(fleet.start_order(bay, "haulbug"))
	# And the next save holds all of them again.
	var again := _crew()
	again.from_dict(JSON.parse_string(JSON.stringify(crew.to_dict())))
	assert_eq(_names(again), _names(crew))
	assert_eq(again.robots().size(), 3 * _cap() + 1)

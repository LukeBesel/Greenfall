extends GutTest
## Shards belong to the landing yard, even when the last trash there is
## cleared by crews while Lumi is somewhere else.

const HOME := 100
const AWAY := 3000

class Pilot extends Patch:
	func _ready() -> void:
		pass

class Yard extends Node3D:
	var field: SphereField
	var orbit: SliceOrbit
	var patch: Patch
	var shards: ShardSystem
	var goals: Goals
	var objectives: Objectives

var _state: Dictionary
var _previous: Array
var _yard: Yard
var _crew: SphereCrew
var _home: Vector3
var _away: Vector3


func before_each() -> void:
	_state = GameState.to_dict()
	_previous = [CradleMode.persist, CradleMode.profile, PlanetCfg.current, RemoteProgress._dirty]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	PlanetCfg.current = "verdance"
	GameState.new_game()
	GameState.world["hub_level"] = 5
	_yard = Yard.new()
	_yard.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(_yard)
	_yard.patch = Pilot.new()
	_yard.add_child(_yard.patch)
	var so: SliceOrbit = autofree(SliceOrbit.new())
	so.w = _yard
	_yard.orbit = so
	var g: OrbitPlanet = autofree(OrbitPlanet.new())
	so.globe = g
	g.grid = SphereGrid.new()
	g.grid.generate(5)
	g.grid.radius_m = SphereGrid.radius_for(5, 10.0)
	g.cells = SphereCells.new(g.grid.cell_count())
	g.cells.junk.fill(0.0)
	for h: int in [HOME, AWAY]:
		g.sites.append({"cell": h})
		for c: int in g.grid.cells_around(h, 4):
			g.cells.set_junk(c, 1.0)
		g.cells.flags[h] |= SphereCells.F_HUB
		g.cells.set_junk(h, 0.0)
	g.terrain = SphereTerrain.new(g.grid, 7)
	g.field = SphereField.new(g.grid, g.terrain, g.cells, 7)
	for site: Dictionary in g.sites:
		var at := g.field.hex_center(site.cell)
		site["transform"] = Transform3D(SphereGrid.frame(at.normalized()), at)
	g.site_manager = autofree(SiteManager.new())
	g.site_manager.setup(g, "verdance", g.sites)
	g.site_manager.built.fill(1)
	_yard.field = g.field
	g.surface = SphereSurface.new(g.grid.radius_m)
	g.surface.height_fn = g.terrain.height
	g.surface.cell_fn = func(p: Vector3, _hint: int) -> int: return g.grid.cell_at(p)
	g.surface.center_fn = func(c: int) -> Vector3: return g.grid.centers[c]
	_home = g.surface.ground(g.grid.centers[HOME])
	_away = g.surface.ground(g.grid.centers[AWAY])
	_yard.patch.global_position = _home
	so.crews = OrbitCrews.new()
	_yard.add_child(so.crews)
	so.crews.setup(g)
	_crew = SphereCrew.new()
	_yard.add_child(_crew)
	so.crews.crew = _crew
	_crew.visuals = false
	_crew.max_near = 0
	_crew.setup(g.grid, g.cells, g.field, g.surface, SphereSwarm.new(g.surface))
	_crew.rings = 4
	_crew.hubs = PackedInt32Array([HOME, AWAY])
	_crew.hub_cell = HOME
	_crew.depot_cell = HOME
	var bay: SphereFleet = autofree(SphereFleet.new())
	bay.crew = _crew
	for h: int in _crew.hubs:
		for i: int in bay.crew_cap():
			_crew.spawn("scoopie", 1, h, h)
			_crew.spawn("haulbug", 1, h, h)
	_yard.goals = autofree(Goals.new())
	_yard.goals.world = _yard
	_yard.goals.load_chain()
	_yard.goals.driven = true
	for goal: Dictionary in _yard.goals.chain:
		if goal.id == "shards_1":
			break
		_yard.goals._done[goal.id] = true
	_yard.objectives = autofree(Objectives.new())
	_yard.objectives.world = _yard
	_yard.objectives.revealed = true
	_attach_shards()


func _attach_shards() -> void:
	if is_instance_valid(_yard.shards):
		_yard.shards.free()
	_yard.shards = ShardSystem.new()
	_yard.shards.world = _yard
	_yard.add_child(_yard.shards)
	_yard.shards.setup()


func after_each() -> void:
	CradleMode.persist = _previous[0]
	CradleMode.profile = _previous[1]
	PlanetCfg.current = _previous[2]
	RemoteProgress._dirty = _previous[3]
	GameState.from_dict(_state)


func _land() -> Dictionary:
	# Load the roster in the same order as the slice. The shard system
	# has already checked the saved cells when the away work is applied.
	_crew.from_dict(JSON.parse_string(JSON.stringify(_crew.to_dict())))
	RemoteProgress.add_away(CradleMode.current_world(), 3600.0)
	return RemoteProgress.arrive(_yard.orbit.crews)


func test_offsite_guidance_leads_to_the_local_pad_then_the_recorder_at_home() -> void:
	var so := _yard.orbit
	var sites: OrbitSites = autofree(OrbitSites.new())
	so.sites = sites
	sites.so = so
	sites.sm = so.globe.site_manager
	sites.purpose = autofree(HubPurpose.new())
	sites.purpose.planet = "verdance"
	sites.purpose.site = 1
	GameState.orbit["rocket_site"] = 1
	sites.rocket_spot = Node3D.new()
	_yard.add_child(sites.rocket_spot)
	sites.rocket_spot.global_transform = sites.sm.pad_xf(1)
	_yard.patch.global_position = _away
	_land()
	var card := _yard.objectives
	assert_eq(_yard.patch.global_position, _away)
	assert_eq(card.current().id, "shards_1")
	assert_eq(card.waypoint_target(), sites.sm.pad_xf(1).origin)
	assert_string_contains(card.current().desc, HubPlan.hub_name("verdance", 0))
	assert_true(card.needs_home())
	var marker: Waypoint = autofree(Waypoint.new())
	marker.world = _yard
	marker.set_target(card.waypoint_target())
	assert_true(marker.wants() and sites.rocket_spot.global_position.distance_to(marker._target) < 6.5)
	sites.rocket_spot.visible = false
	assert_false(card.needs_home(), "do not send Lumi to a hidden rocket")
	sites.rocket_spot.visible = true
	GameState.orbit["rocket_site"] = 0
	assert_false(card.needs_home(), "no local ride after walking here without the ship")
	sites.purpose.site = 0
	sites.rocket_spot.global_transform = sites.sm.pad_xf(0)
	_yard.patch.global_position = _home
	var target: Variant = card.waypoint_target()
	assert_true(target is Vector3 and _yard.shards.nearby(target) >= 0)


func test_return_reveals_the_last_shards_without_teleporting_or_collecting_them() -> void:
	var sh := _yard.shards
	assert_eq(sh._placed.size(), sh.docs.size())
	assert_true(sh._visible.is_empty())
	assert_false(sh.waypoint(_home).surfaced)
	_crew.bales.append({"id": 1, "cell": AWAY, "value": 18.0, "claimed": ""})
	_crew.units[0].hopper = 0.4
	var workers := _crew.units.size()
	watch_signals(EventBus)
	var work := _land()
	assert_gt(work.cells, 0)
	assert_gt(work.pct_gain, 0.0)
	assert_eq(_yard.orbit.globe.site_manager.planet_fraction(), 1.0)
	assert_eq(_yard.field.cleaned_count, _yard.field.junk_hex_count)
	assert_eq(_crew.units.size(), workers)
	assert_eq(_crew.units[0].hopper, 0.4)
	assert_eq(_crew.bales.size(), 1)
	assert_eq(_crew.bales.front().cell, AWAY)
	assert_eq(_yard.patch.global_position, _home)
	assert_signal_not_emitted(EventBus, "hex_cleaned")
	assert_signal_not_emitted(EventBus, "toast")
	assert_eq(GameState.stats.get("shards_found", 0.0), 0.0)
	var paid := GameState.get_currency("cubes").to_float()
	assert_gt(paid, 0.0)
	assert_true(RemoteProgress.arrive(_yard.orbit.crews).is_empty())
	assert_eq(GameState.get_currency("cubes").to_float(), paid)
	assert_eq(sh._visible.size(), sh.docs.size())
	var card := _yard.objectives
	assert_eq(card.current().id, "shards_1")
	var marker: Waypoint = autofree(Waypoint.new())
	marker.world = _yard
	marker.set_target(card.waypoint_target())
	assert_true(marker.wants(), "a clean globe still has a visible recorder to read")
	if not marker.wants():
		return
	var spot: Vector3 = marker._target
	assert_true(TargetReach.for_world(_yard, true).escapes(spot))
	assert_gte(sh.nearby(spot), 0)
	_yard.patch.global_position = spot
	assert_eq(_yard.orbit.interact_prompt(_yard.patch), "shard")
	_yard.orbit.try_interact(_yard.patch)
	assert_eq(GameState.stats.shards_found, 1.0)
	assert_eq(GameState.get_currency("cubes").to_float(), paid)
	assert_true(card._fold_front())
	assert_almost_eq(GameState.get_currency("cubes").to_float(), paid + 60.0, 0.000001)
	_attach_shards()
	assert_eq(_yard.shards._visible.size(), _yard.shards.docs.size() - 1)
	assert_eq(_yard.shards.nearby(spot), -1)
	assert_false(card._fold_front())
	assert_almost_eq(GameState.get_currency("cubes").to_float(), paid + 60.0, 0.000001)
	# A loose bale from before the flight is still an actual delivery. The
	# landing payment covers the new work, not this original load.
	_crew.run_far(30.0, 0.5)
	assert_true(_crew.bales.is_empty())
	assert_almost_eq(_crew._hub_log(AWAY).cubes, 18.0 * Hub.trade_mult(), 0.000001)
	_crew.from_dict(_crew.to_dict())
	_crew.run_far(30.0, 0.5)
	assert_almost_eq(_crew._hub_log(AWAY).cubes, 18.0 * Hub.trade_mult(), 0.000001)

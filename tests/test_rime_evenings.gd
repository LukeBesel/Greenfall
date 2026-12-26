extends GutTest
## Rime's own ground and acts. Shared rules are in test_planet_evenings.gd.

const SITES := {1: "thaw_springs", 6: "glasshouse_ridge", 9: "cold_store", 12: "north_shaft"}


class Town extends Node3D:
	var field: SphereField
	var interactables: Interactables
	var patch: Patch
	var orbit: SliceOrbit
	var building: bool = false
	var menu: bool = false

	func any_screen_open() -> bool:
		return menu


class Near extends TownEvenings:
	func _lumi_m(_p: Vector3) -> float:
		return 10.0

	func _lumi_in(_spot_: Transform3D) -> Vector2:
		return Vector2(0, 10)


var _saved: Dictionary
var _was: Array
var _calls: Array[String] = []


func before_each() -> void:
	_saved = {"flags": GameState.flags, "stats": GameState.stats, "currencies": GameState.currencies, "orbit": GameState.orbit}
	for k: String in _saved:
		GameState.set(k, (_saved[k] as Dictionary).duplicate(true))
	_was = [PlanetCfg.current, Settings.quality, Settings.reduced_motion, Settings.subtitles_enabled,
		WindStorm.live, TownEvenings._cfgs, JunkCube.planet_radius]
	PlanetCfg.current = "rime"
	Settings.subtitles_enabled = false
	WindStorm.live = null
	TownEvenings._cfgs = {}
	EventBus.toast.connect(_hear)


func after_each() -> void:
	EventBus.toast.disconnect(_hear)
	for k: String in _saved:
		GameState.set(k, _saved[k])
	PlanetCfg.current = _was[0]
	Settings.quality = _was[1]
	Settings.reduced_motion = _was[2]
	Settings.subtitles_enabled = _was[3]
	WindStorm.live = _was[4]
	TownEvenings._cfgs = _was[5]
	JunkCube.planet_radius = _was[6]


func _hear(line: String, kind: String) -> void:
	if kind == "story":
		_calls.append(line)


func _base(site: int) -> Town:
	var seed_v: int = int(GlobeSpec.of("rime")["seed"])
	var grid := SphereGrid.for_freq(32, 10.0)
	var terrain := SphereTerrain.new(grid, seed_v)
	JunkCube.planet_radius = terrain.R
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	var town := Town.new()
	add_child_autofree(town)
	town.field = SphereField.new(grid, terrain, cells)
	town.patch = autofree(Patch.new())
	town.interactables = Interactables.new()
	town.add_child(town.interactables)
	var yard := SitePrefab.new()
	yard.planet_id = "rime"
	yard.site_id = SiteBuilders.hub_prefab("rime", site)
	town.add_child(yard)
	yard.global_transform = terrain.reserve_site(100, OrbitPlanet.HUB_SITE_M)["transform"]
	assert_true(SiteBuilders.configure(yard, {"hub_index": site, "seed": seed_v}))
	await yard.build()
	town.orbit = autofree(SliceOrbit.new())
	town.orbit.sites = autofree(OrbitSites.new())
	town.orbit.sites.purpose = autofree(HubPurpose.new())
	town.orbit.sites.sm = autofree(SiteManager.new())
	town.orbit.sites.sm.planet_id = "rime"
	town.orbit.sites.sm.prefabs.resize(site + 1)
	town.orbit.sites.sm.prefabs[site] = yard
	return town


func _come(town: Town, site: int) -> Near:
	var e := Near.new()
	e.planet = "rime"
	e.world = town
	e.hub_index = site
	e.def = TownEvenings.town(site, "rime")
	town.add_child(e)
	e.set_process(false)
	e.global_transform = town.orbit.sites.sm.prefab(site).global_transform
	return e


func test_both_sides_of_the_way_in_are_clear_on_the_real_bases() -> void:
	assert_eq(TownEvenings.cfg("rime")["towns"].size(), SITES.size())
	for site: int in SITES:
		assert_eq(HubPlan.entry("rime", site)["id"], SITES[site])
		var town := await _base(site)
		var e := _come(town, site)
		var yard: SitePrefab = town.orbit.sites.sm.prefab(site)
		var slots: Array = e.def["at"]
		e.def = e.def.duplicate(true)
		var rooms: Array[Rect2] = [TownEvenings.ROOM]
		for stage: int in [3, 4, 5]:
			yard.set_state(stage, stage * 0.2)
			await get_tree().physics_frame
			await get_tree().physics_frame
			for at: Array in slots:
				e.def["at"] = [at]
				var spot: Array = e._given(rooms)
				var why := "%s, level %d at %s" % [SITES[site], stage, at]
				assert_eq(spot.size(), 4, why)
				if not spot.is_empty():
					assert_almost_eq(float(spot[1]), 0.0, 0.04, why)
		# A saved interactive object in the first place makes the crew cross the road.
		e.def["at"] = slots
		var marker := Node3D.new()
		town.add_child(marker)
		marker.global_position = e.to_global(Vector3(slots[0][0], 0, slots[0][1]))
		town.interactables.register(marker, 2.0, "", Callable())
		var other: Array = e._given(rooms)
		assert_true(not other.is_empty() and is_equal_approx(other[0], slots[1][0]), str(SITES[site]))
		town.queue_free()
		await get_tree().process_frame


func test_half_clean_to_the_photo_on_low_with_reduced_motion() -> void:
	Settings.quality = Settings.Quality.LOW
	Settings.reduced_motion = true
	for site: int in SITES:
		GameState.flags = {}
		_calls.clear()
		var town := await _base(site)
		var e := _come(town, site)
		assert_true(e.act is RimeEvenings)
		HubPlan.state(site)["woken"] = true
		await get_tree().physics_frame
		await get_tree().physics_frame
		TownEvenings.note(site, 0.499, "rime")
		e._tick()
		assert_null(e.trace)
		TownEvenings.note(site, 0.5, "rime")
		town.menu = true
		e._tick()
		assert_true(_calls.is_empty(), "wait for the menu")
		town.menu = false
		e._tick()
		e._tick()
		assert_eq(_calls, [tr(str(e.def["call"]))] as Array[String])
		for k: int in 6:
			await get_tree().process_frame
		assert_eq(e.robots.size(), 4)
		if site == 6:
			# Continue while they are waiting. The unlit lamp belongs to the rebuilt party.
			e.free()
			GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
			e = _come(town, site)
			e._tick()
			for k: int in 6:
				await get_tree().process_frame
			assert_eq(_calls.size(), 1)
			assert_false((e.party.get_node("Lamp/Light") as Node3D).visible)
		assert_false(e._photo().visible)
		var front := e.party.to_global(Vector3(0.4, 0, TownEvenings.ROOM.end.y + 1.1))
		assert_eq(town.interactables.prompt(front), tr(str(e.def["prompt"])))
		assert_true(town.interactables.try_use(front))
		assert_false(town.interactables.try_use(front), "only once")
		_play(e)
		assert_true(e._photo().visible)
		assert_lt(e.dance_t, 0.0)
		e.free()
		GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
		TownEvenings.note(site, 1.0, "rime")
		e = _come(town, site)
		e._tick()
		assert_null(e.party, "finished before loading")
		assert_true(e._photo().visible)
		assert_eq(_calls.size(), 1)
		town.queue_free()
		await get_tree().process_frame


func _play(e: TownEvenings) -> void:
	var act := e.act as RimeEvenings
	var travel: float = 0.0
	var right: float = 0.0
	var left: float = 0.0
	var total: float = float(TownEvenings.cfg("rime")["dance_s"])
	for k: int in ceili(total * 10.0) + 2:
		e._animate(0.1)
		if e.def["act"] == "ducks":
			travel = maxf(travel, absf(act._flock.rotation.y))
		if e.def["act"] == "sunflower":
			right = maxf(right, act._lamp.position.x)
			left = minf(left, act._lamp.position.x)
		if k == 35:
			assert_true(e.robots.all(func(h: Node3D) -> bool: return is_zero_approx(h.position.y)), "no hopping")
	match e.def["act"]:
		"ducks":
			assert_eq(act._flock.get_child_count(), 3)
			assert_between(travel, 2.0, 2.2, "a third of a turn")
		"sunflower":
			assert_true((act._lamp.get_node("Light") as Node3D).visible)
			assert_between(right, 0.22, 0.25)
			assert_between(left, -0.25, -0.22)
		"tart":
			assert_lt(act._lid.basis.z.z, 0.0, "the cover is past upright")
			assert_almost_eq(act._plate.rotation.y, 0.0, 0.001, "no spin")
		"sunrise":
			assert_gt(act._sun.position.y, 2.0)
			assert_lt(act._weight.position.y, 0.9)


func test_the_acts_on_high_and_their_cost_on_low() -> void:
	Settings.reduced_motion = false
	for site: int in SITES:
		var e := TownEvenings.new()
		e.planet = "rime"
		e.hub_index = site
		e.def = TownEvenings.town(site, "rime")
		var act := e.act as RimeEvenings
		Settings.quality = Settings.Quality.LOW
		var low: Node3D = act.party()
		var points := _points(low)
		low.free()
		Settings.quality = Settings.Quality.HIGH
		var high: Node3D = act.party()
		assert_lt(points, _points(high), str(SITES[site]))
		assert_lt(points, 10000)
		act.step(0.1, -1.0, 0.0)
		if site == 6:
			assert_false((act._lamp.get_node("Light") as Node3D).visible)
		act.begin()
		act.step(0.1, 2.0, 1.0)
		match site:
			1:
				var ducks := act._flock
				var first := ducks.get_child(0) as Node3D
				var last := ducks.get_child(2) as Node3D
				assert_lt(last.scale.x, first.scale.x)
				assert_gt(ducks.rotation.y, 1.0)
				assert_gt(first.basis.z.dot(Vector3.UP.cross(first.position)), 0.0)
				assert_lt(last.basis.z.dot(Vector3.UP.cross(last.position)), 0.0)
			6:
				assert_gt(act._lamp.position.x, 0.8)
				var to: Vector3 = act._lamp.position - act._flower.position
				assert_gt(act._flower.basis.z.dot(to.normalized()), 0.999)
			9:
				assert_lt(act._lid.rotation.x, -1.4)
				assert_almost_eq(act._plate.rotation.y, 0.0, 0.001, "lid opens first")
				act.step(0.1, 5.0, 1.0)
				assert_gt(act._plate.rotation.y, 1.0)
			12:
				var sum: float = act._sun.position.y + act._weight.position.y
				assert_gt(act._sun.position.y, 0.8)
				act.step(0.1, 5.0, 1.0)
				assert_gt(act._sun.position.y, act._weight.position.y)
				assert_almost_eq(act._sun.position.y + act._weight.position.y, sum, 0.001)
		high.free()
		e.free()


func _points(n: Node3D) -> int:
	assert_not_null(n.get_node_or_null("Flash"))
	assert_eq(n.find_children("*", "Light3D", true, false).size(), 0)
	var meshes := n.find_children("*", "MeshInstance3D", true, false)
	assert_lte(meshes.size(), 4)
	var count: int = 0
	for part: Node in meshes:
		var m := part as MeshInstance3D
		for s: int in m.mesh.get_surface_count():
			count += (m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return count

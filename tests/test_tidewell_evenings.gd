extends GutTest
## Tidewell's four shows. The shared rules are in test_planet_evenings.gd.
## These places have water under the planks. The site, its collision, the evening,
## interaction and flags run as in the game. A stand-in supplies Lumi's distance.

const SITES: Array[int] = [1, 5, 6, 9]
const PLANET := "tidewell"


class Town extends Node3D:
	var field: SphereField
	var interactables: Interactables
	var orbit: SliceOrbit
	var patch: Patch
	var building: bool = false
	var screen: bool = false

	func any_screen_open() -> bool:
		return screen


class Near extends TownEvenings:
	func _lumi_m(_p: Vector3) -> float:
		return 2.2

	func _lumi_in(_at: Transform3D) -> Vector2:
		return Vector2(0.4, act.rooms()[0].end.y + 1.1)  # as in --town-party


var _saved: Dictionary
var _was: Array
var _calls: Array[String] = []


func before_each() -> void:
	_saved = {"flags": GameState.flags, "stats": GameState.stats, "currencies": GameState.currencies, "orbit": GameState.orbit}
	for k: String in _saved:
		GameState.set(k, (_saved[k] as Dictionary).duplicate(true))
	GameState.flags = {}
	_was = [PlanetCfg.current, Settings.subtitles_enabled, Settings.quality, Settings.reduced_motion,
		WindStorm.live, JunkCube.planet_radius, TownEvenings._cfgs]
	PlanetCfg.current = PLANET
	Settings.subtitles_enabled = false
	Settings.reduced_motion = false
	WindStorm.live = null
	TownEvenings._cfgs = {}
	_calls.clear()
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	for k: String in _saved:
		GameState.set(k, _saved[k])
	PlanetCfg.current = _was[0]
	Settings.subtitles_enabled = _was[1]
	Settings.quality = _was[2]
	Settings.reduced_motion = _was[3]
	WindStorm.live = _was[4]
	JunkCube.planet_radius = _was[5]
	TownEvenings._cfgs = _was[6]


func _on_toast(line: String, kind: String) -> void:
	if kind == "story":
		_calls.append(line)


func test_only_four_crews_wait_at_half_clean() -> void:
	for hub: Dictionary in HubPlan.entries(PLANET):
		var site: int = int(hub["site"])
		TownEvenings.note(site, 0.499, PLANET)
		assert_true(TownEvenings.peek(site).is_empty())
		TownEvenings.note(site, 0.5, PLANET)
		assert_eq(TownEvenings.waiting(site), site in SITES, str(hub["id"]))
		assert_false(TownEvenings.peek(site).has("half_due"), "no washing line")
		TownEvenings.note(site, 1.0, PLANET)
		assert_eq(TownEvenings.waiting(site), site in SITES)


func _base(site: int) -> Town:
	var town := Town.new()
	add_child_autofree(town)
	var globe: Dictionary = GlobeSpec.of(PLANET)
	var seed_v: int = int(globe["seed"])
	# A small grid with the curvature of the full globe. No dry hex to hide a missed deck.
	var grid := SphereGrid.for_freq(32, GlobeSpec.HEX_M * float(globe["frequency"]) / 32.0)
	JunkCube.planet_radius = grid.radius_m
	var terrain := SphereTerrain.new(grid, seed_v)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(PlanetData.State.WATER)
	cells.junk.fill(0.0)
	town.field = SphereField.new(grid, terrain, cells, seed_v)
	town.patch = autofree(Patch.new())
	town.interactables = Interactables.new()
	town.add_child(town.interactables)
	town.orbit = autofree(SliceOrbit.new())
	town.orbit.sites = autofree(OrbitSites.new())
	town.orbit.sites.purpose = autofree(HubPurpose.new())
	var sm: SiteManager = autofree(SiteManager.new())
	town.orbit.sites.sm = sm
	sm.planet_id = PLANET
	sm.prefabs.resize(site + 1)
	var yard := SitePrefab.new()
	yard.planet_id = PLANET
	yard.site_id = SiteBuilders.hub_prefab(PLANET, site)
	yard.stage = 2
	yard.restoration = 0.5
	town.add_child(yard)
	sm.prefabs[site] = yard
	yard.global_transform = terrain.reserve_site(100, 72.0)["transform"]
	assert_true(SiteBuilders.configure(yard, {"hub_index": site, "seed": seed_v}))
	await yard.build()
	return town


func _come(town: Town, site: int) -> Near:
	var e := Near.new()
	e.planet = PLANET
	e.def = TownEvenings.town(site, PLANET)
	e.hub_index = site
	e.world = town
	town.add_child(e)
	e.set_process(false)
	e.global_transform = town.orbit.sites.sm.prefab(site).global_transform
	return e


func test_all_the_places_are_on_a_clear_deck_in_both_site_looks() -> void:
	for site: int in SITES:
		var town := await _base(site)
		var yard := town.orbit.sites.sm.prefab(site)
		var e := _come(town, site)
		var room: Rect2 = e.act.rooms()[0]
		for stage: int in [2, 3, 4, 5]:
			yard.set_state(stage, 0.5 if stage < 5 else 1.0)
			await get_tree().physics_frame
			await get_tree().physics_frame
			e._scan()
			for a: Array in e.def["at"]:
				var where := Vector3(a[0], 0, a[1])
				var yaw := deg_to_rad(float(a[2]))
				var id := "%d level %d at %s" % [site, stage, a]
				assert_true(e._free(where, yaw, room), id + " is open and has a way out")
				# Check height as well: free water on a hover planet is no place for the crew.
				for x: float in [room.position.x, 0.0, room.end.x]:
					for z: float in [room.position.y, room.end.y]:
						var foot := where + Basis(Vector3.UP, yaw) * Vector3(x, 0, z)
						assert_almost_eq(e._ground(foot), TideSite.BERTH_Y, 0.025, id)
				var stand := where + Basis(Vector3.UP, yaw) * Vector3(0.4, 0, room.end.y + 1.1)
				assert_almost_eq(e._ground(stand), TideSite.BERTH_Y, 0.025, id + " under Lumi")
		town.queue_free()
		await get_tree().process_frame


func test_the_show_waits_then_plays_and_keeps_its_last_pose() -> void:
	var weather: PlanetWeather = autofree(PlanetWeather.new())
	var storm: WindStorm = autofree(WindStorm.new())
	storm.weather = weather
	WindStorm.live = storm
	for site: int in SITES:
		_calls.clear()
		var town := await _base(site)
		await get_tree().physics_frame
		await get_tree().physics_frame
		HubPlan.state(site)["woken"] = false
		TownEvenings.note(site, 0.5, PLANET)
		var e := _come(town, site)
		e._tick()
		assert_null(e.trace, "the landmark wakes first")
		HubPlan.state(site)["woken"] = true
		weather.coming = "storm"
		e._tick()
		assert_not_null(e.trace, "the toy stays outside")
		assert_null(e.party)
		assert_true(_calls.is_empty())
		weather.coming = ""
		town.screen = true
		e._tick()
		assert_true(_calls.is_empty(), "no call over a screen")
		town.screen = false
		e._tick()
		e._tick()
		for k: int in 8:
			await get_tree().process_frame
		assert_eq(_calls, [tr(str(e.def["call"]))] as Array[String], "one invitation")
		assert_eq(e.robots.size(), 4)
		assert_almost_eq(e.party.position.y, TideSite.BERTH_Y, 0.025)
		var before := _pose(e)
		var spot := e.trace.position
		e = await _reload(town, e, site)
		assert_eq(_calls.size(), 1, "still waiting, no second call")
		assert_eq(_pose(e), before, "still at the start")
		assert_almost_eq(e.trace.position, spot, Vector3.ONE * 0.025)
		var at := e.party.to_global(Vector3(0.4, 0, e.act.rooms()[0].end.y + 1.1))
		var machine := Node3D.new()
		e.party.add_child(machine)
		machine.position = Vector3(2.8, 0, 0.5)
		town.interactables.register(machine, 5.0, "machine", Callable())
		assert_eq(town.interactables.prompt(at), "machine", "work gets the prompt first")
		town.interactables.unregister(machine)
		machine.free()
		assert_eq(town.interactables.prompt(at), tr(str(e.def["prompt"])))
		assert_true(town.interactables.try_use(at))
		assert_false(town.interactables.try_use(at), "once")
		for k: int in 34:
			e._animate(0.1)
		var halfway := _pose(e)
		assert_ne(halfway, before, "the toy moved")
		assert_false(e._photo().visible)
		for k: int in 37:
			e._animate(0.1)
		var last := _pose(e)
		assert_ne(halfway, last, "it finishes before the photo")
		_check_final(e)
		for k: int in 35:
			e._animate(0.1)
		assert_true(e._photo().visible)
		assert_eq(_pose(e), last, "the toy holds still")
		var again := await _reload(town, e, site)
		assert_null(again.party)
		assert_true(again._photo().visible)
		assert_almost_eq(again.trace.position, spot, Vector3.ONE * 0.025)
		assert_eq(_pose(again), last, "the whole scene survives a load")
		assert_eq(_calls.size(), 1)
		town.queue_free()
		await get_tree().process_frame


func _reload(town: Town, e: Near, site: int) -> Near:
	e.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var again := _come(town, site)
	again._tick()
	for k: int in 8:
		await get_tree().process_frame
	return again


func _pose(e: TownEvenings) -> Dictionary:
	var result: Dictionary = {}
	for child: Node in e.trace.get_children():
		if child is MeshInstance3D:
			result[child.name] = (child as Node3D).transform
	return result


func _check_final(e: TownEvenings) -> void:
	var act := e.act as TidewellEvenings
	match e.hub_index:
		1:
			assert_almost_eq(act._hat.position.x, act._crab.position.x, 0.001)
			assert_almost_eq(act._hat.position.y - act._crab.position.y, 0.71, 0.001)
		5:
			assert_eq(act._arms.size(), 8)
			for arm: Node3D in act._arms:
				assert_gt(absf(arm.rotation.z), 0.2)
		6:
			assert_gt(act._branches.back().rotation.z - act._branches.front().rotation.z, 2.8)
		9:
			assert_eq(act._terns.size(), 6)
			for tern: Node3D in act._terns:
				assert_gt(tern.position.y, 2.10, "above the rail")


func test_reduced_motion_and_low_keep_the_whole_scene() -> void:
	Settings.reduced_motion = true
	for site: int in SITES:
		var high: int = 0
		for quality: int in [Settings.Quality.HIGH, Settings.Quality.LOW]:
			Settings.quality = quality
			var e: TownEvenings = autofree(TownEvenings.new())
			e.hub_index = site
			e.planet = PLANET
			e.def = TownEvenings.town(site, PLANET)
			e.trace = e.act.trace(tr(str(e.def["caption"])), TownEvenings.cfg(PLANET)["flags"], 4)
			e.add_child(e.trace)
			e.party = e.act.party()
			e.add_child(e.party)
			e.act.begin()
			_check_final(e)
			var still := _pose(e)
			e.act.step(0.1, 3.4, 1.0)
			assert_eq(_pose(e), still)
			assert_true(e.find_children("*", "Light3D", true, false).is_empty())
			assert_lt(e.find_children("*", "GeometryInstance3D", true, false).size(), 16)
			var points: int = 0
			for m: Node in e.find_children("*", "MeshInstance3D", true, false):
				var mesh: Mesh = (m as MeshInstance3D).mesh
				for s: int in mesh.get_surface_count():
					points += (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			if quality == Settings.Quality.HIGH:
				high = points
			else:
				assert_lt(points, high)
				assert_lt(points, 30000)

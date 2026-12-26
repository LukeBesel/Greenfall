extends GutTest
## Anvil's four shifts at half clean. Shared timing, payouts and repeat visits
## for every planet are also exercised in test_planet_evenings.gd.

const SITES: Array[int] = [5, 11, 17, 18]
const ACTS: Array[String] = ["catch", "umbrellas", "eggs", "bird"]


class Town extends Node3D:
	var field: SphereField
	var interactables: Interactables
	var orbit: SliceOrbit
	var patch: Patch
	var building: bool = false

	func any_screen_open() -> bool:
		return false


class Near extends TownEvenings:
	func _lumi_m(_p: Vector3) -> float:
		return 12.0

	func _lumi_in(_spot_: Transform3D) -> Vector2:
		return Vector2(0, 12)


var _saved: Dictionary
var _was: Array
var _calls: Array[String] = []


func before_each() -> void:
	_saved = {"flags": GameState.flags, "stats": GameState.stats, "currencies": GameState.currencies, "orbit": GameState.orbit}
	for k: String in _saved:
		GameState.set(k, (_saved[k] as Dictionary).duplicate(true))
	GameState.flags = {}
	_was = [PlanetCfg.current, Settings.subtitles_enabled, Settings.quality, Settings.reduced_motion, WindStorm.live, TownEvenings._cfgs]
	PlanetCfg.current = "anvil"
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
	TownEvenings._cfgs = _was[5]


func _on_toast(line: String, kind: String) -> void:
	if kind == "story":
		_calls.append(line)


func test_the_four_yards() -> void:
	var cfg: Dictionary = TownEvenings.cfg("anvil")
	assert_eq((cfg["towns"] as Dictionary).size(), SITES.size())
	for n: Variant in cfg["robots"]:
		assert_eq(int(n), 4, "two pairs, at every quality")
	for i: int in SITES.size():
		var site: int = SITES[i]
		assert_eq(str(TownEvenings.town(site, "anvil").get("act", "")), ACTS[i])
		TownEvenings.note(site, 0.499, "anvil")
		assert_false(TownEvenings.waiting(site))
		TownEvenings.note(site, 0.5, "anvil")
		assert_true(TownEvenings.waiting(site))
		assert_false(TownEvenings.peek(site).has("half_due"))


## The same prefab can be three different yards. Pass the hub index and
## the planet's seed through SiteBuilders, including the per-site rotation.
func _base(site: int) -> Near:
	var grid := SphereGrid.for_freq(32, 10.0)
	var terrain := SphereTerrain.new(grid)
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
	yard.planet_id = "anvil"
	yard.site_id = SiteBuilders.hub_prefab("anvil", site)
	town.add_child(yard)
	yard.site = terrain.reserve_site(100, 82.0)
	yard.global_transform = yard.site["transform"]
	var globe: Dictionary = Economy.read_json("res://data/planets/anvil/planet.json")["globe"]
	assert_true(SiteBuilders.configure(yard, {"hub_index": site, "seed": int(globe["seed"])}))
	town.orbit = autofree(SliceOrbit.new())
	town.orbit.sites = autofree(OrbitSites.new())
	town.orbit.sites.purpose = autofree(HubPurpose.new())
	town.orbit.sites.sm = autofree(SiteManager.new())
	town.orbit.sites.sm.planet_id = "anvil"
	town.orbit.sites.sm.prefabs.resize(site + 1)
	town.orbit.sites.sm.prefabs[site] = yard
	var e := Near.new()
	e.world = town
	e.planet = "anvil"
	e.hub_index = site
	e.def = TownEvenings.town(site, "anvil")
	town.add_child(e)
	e.set_process(false)
	e.global_transform = yard.global_transform
	return e


func _build(e: Near, stage: int, restored: float) -> void:
	var yard: SitePrefab = e._sites().sm.prefab(e.hub_index)
	yard.stage = stage
	yard.restoration = restored
	await yard.build()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(yard.is_built)


func test_level_reachable_ground_clear_of_the_rocks() -> void:
	for site: int in SITES:
		var e := _base(site)
		for dress: Array in [[3, 0.5], [4, 0.5], [5, 1.0]]:
			await _build(e, dress[0], dress[1])
			var where: String = "site %d, stage %d" % [site, dress[0]]
			var found: Array = e._given(e.act.rooms())
			assert_false(found.is_empty(), where)
			if found.is_empty():
				continue
			var origin := Vector2(found[0], found[2])
			var turn := Basis(Vector3.UP, float(found[3]))
			var room: Rect2 = e.act.rooms()[0]
			var stand := Vector3(0.4, 0, room.end.y + 1.1)
			assert_lt(e.act.use_at().distance_to(stand), float(TownEvenings.cfg("anvil")["use_m"]), where)
			# The apron is inside the 12 m core. The reserve strip is
			# beyond the slag but inside the 70 m invitation range.
			assert_true(origin.length() < 12.0 or origin.length() > 64.0, where)
			assert_lt(origin.length(), float(TownEvenings.cfg("anvil")["see_m"]), where)
			var clear: bool = true
			for p: Vector3 in e._loose:
				var local := turn.inverse() * Vector3(p.x - origin.x, 0, p.y - origin.y)
				if room.grow(p.z).has_point(Vector2(local.x, local.z)):
					clear = false
					break
			assert_true(clear, "%s at %s" % [where, found])
		e.world.queue_free()
		await get_tree().process_frame


func test_the_call_waits_for_the_wake_and_clear_weather() -> void:
	var e := _base(11)
	await _build(e, 4, 0.5)
	var town := e.world as Town
	HubPlan.state(11)["woken"] = false
	TownEvenings.note(11, 0.5, "anvil")
	e._tick()
	assert_null(e.trace)
	assert_eq(_calls.size(), 0)
	HubPlan.state(11)["woken"] = true
	var storm: WindStorm = autofree(WindStorm.new())
	storm.weather = autofree(PlanetWeather.new())
	storm.weather.coming = "storm"
	WindStorm.live = storm
	e._tick()
	assert_not_null(e.trace)
	assert_null(e.party)
	assert_eq(_calls.size(), 0)
	storm.weather.coming = ""
	e._tick()
	e._tick()
	for k: int in 6:
		await get_tree().process_frame
	assert_eq(_calls, [tr(str(e.def["call"]))] as Array[String])
	assert_eq(e.robots.size(), 4)
	assert_not_null(e._anchor)
	if e._anchor:
		assert_eq(town.interactables.prompt(e._anchor.global_position), tr(str(e.def["prompt"])))


## For the close views, put up just the machine and the four guests.
func _up(site: int, count: int = 4) -> TownEvenings:
	var e := TownEvenings.new()
	e.world = autofree(Node.new())
	e.planet = "anvil"
	e.hub_index = site
	e.def = TownEvenings.town(site, "anvil")
	add_child_autofree(e)
	e.set_process(false)
	assert_true(e.act is AnvilEvenings)
	e.trace = e.act.trace(str(e.def["caption"]), TownEvenings.cfg("anvil")["flags"], 4)
	e.add_child(e.trace)
	e._photo().visible = false
	e.party = e.act.party()
	e.add_child(e.party)
	e._anchor = Node3D.new()
	e._anchor.position = e.act.use_at()
	e.party.add_child(e._anchor)
	for k: int in count:
		e._put_robot([["scoopie", "haulbug"][k % 2], 0])
	TownEvenings.note(site, 0.5, "anvil")
	return e


func test_stillwater_reels_in_the_spoon() -> void:
	var e := _up(5)
	var fish := e.trace.get_node("Spoon") as Node3D
	var line := e.trace.get_node("Line") as Node3D
	var crank := e.trace.get_node("Crank") as Node3D
	assert_lt(fish.position.y, 0.8)
	var slack: float = line.scale.y
	e.use()
	e._animate(3.25)
	assert_gt(fish.position.y, 1.0)
	assert_lt(fish.position.y, 2.0)
	assert_gt(absf(crank.rotation.z), 0.25)
	assert_almost_eq(line.position.y - line.scale.y, fish.position.y + 0.23, 0.001)
	e._animate(4.0)
	assert_almost_eq(fish.position.y, 2.0, 0.001)
	assert_lt(line.scale.y, slack)
	e._animate(4.0)
	assert_true(e._photo().visible)
	for h: Node3D in e.robots:
		assert_lt(h.basis.z.z, 0.0, "facing the camera after the catch")
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var after: Node3D = autofree(e.act.trace(str(e.def["caption"]), TownEvenings.cfg("anvil")["flags"], 4))
	assert_almost_eq((after.get_node("Spoon") as Node3D).position.y, fish.position.y, 0.001)
	assert_almost_eq((after.get_node("Line") as Node3D).scale.y, line.scale.y, 0.001)


func test_raincatch_opens_in_pairs_with_one_upside_down() -> void:
	var e := _up(11)
	var first := e.robots[0].get_node("Umbrella") as Node3D
	var second := e.robots[2].get_node("Umbrella") as Node3D
	assert_lt(first.scale.x, 0.2)
	e.use()
	e._animate(1.02)
	assert_gt(first.scale.x, 0.8)
	assert_lt(second.scale.x, 0.2)
	e._animate(1.2)
	assert_almost_eq(second.scale.x, 1.0, 0.001)
	e._animate(1.9)
	assert_lt(first.scale.x, 0.4, "the first pair fold once to the beat")
	e._animate(7.0)
	for i: int in e.robots.size():
		var shade := e.robots[i].get_node("Umbrella") as Node3D
		assert_almost_eq(shade.scale.x, 1.0, 0.001)
		assert_eq(shade.basis.y.y < 0, i == 1)


func test_roundhouse_flips_one_then_the_other_then_both() -> void:
	var e := _up(17)
	var a := e.trace.get_node("Egg0") as Node3D
	var b := e.trace.get_node("Egg1") as Node3D
	var rest: float = a.position.y
	e.use()
	e._animate(1.02)
	assert_gt(a.position.y - rest, 1.0)
	assert_almost_eq(b.position.y, rest, 0.001)
	e._animate(1.7)
	assert_almost_eq(a.position.y, rest, 0.001)
	assert_gt(b.position.y - rest, 1.0)
	e._animate(2.8)
	for egg: Node3D in [a, b]:
		assert_almost_eq(egg.position.y - rest, 9.8 * 1.16 * 1.16 / 8.0, 0.001)
		assert_lt(egg.basis.y.y, -0.99, "yolk down at the top of the arc")
	e._animate(5.0)
	for egg: Node3D in [a, b]:
		assert_almost_eq(egg.position.y, rest, 0.001)
		assert_gt(egg.basis.y.y, 0.99)


func test_pipe_orchard_winds_up_and_bows_twice() -> void:
	var e := _up(18)
	var bird := e.trace.get_node("Bird") as Node3D
	var key := e.trace.get_node("Key") as Node3D
	var wing := bird.get_node("Wing1") as Node3D
	e.use()
	e._animate(1.0)
	assert_lt(key.basis.x.x, -0.99, "half a turn")
	assert_almost_eq(bird.rotation.x, 0.0, 0.001)
	e._animate(2.2)
	assert_gt(bird.rotation.x, 0.7)
	assert_gt(wing.rotation.z, 0.0)
	e._animate(1.2)
	assert_almost_eq(bird.rotation.x, 0.0, 0.001)
	e._animate(1.1)
	assert_gt(bird.rotation.x, 0.6)
	e._animate(5.0)
	assert_lt(wing.rotation.z, 0.0)
	assert_almost_eq(bird.rotation.x, 0.0, 0.001)
	assert_almost_eq(key.rotation.z, 0.0, 0.001)


func test_reduced_motion_and_a_frame_that_crosses_the_shutter() -> void:
	Settings.reduced_motion = true
	for site: int in SITES:
		var e := _up(site)
		e.use()
		e._animate(3.2)
		match site:
			5:
				assert_almost_eq((e.trace.get_node("Spoon") as Node3D).rotation.z, 0.0, 0.001)
			11:
				assert_almost_eq((e.robots[0].get_node("Umbrella") as Node3D).rotation.y, 0.0, 0.001)
			17:
				e._animate(2.32)
				var egg := e.trace.get_node("Egg0") as Node3D
				assert_between(egg.position.y, 1.46, 1.55)
				assert_gt(egg.basis.y.y, 0.99)
			18:
				assert_between((e.trace.get_node("Bird") as Node3D).rotation.x, 0.2, 0.3)
		for h: Node3D in e.robots:
			assert_almost_eq(h.position.y, 0.0, 0.001)
		e._animate(12.0)
		assert_lt(e.dance_t, 0.0)
		assert_true(e._photo().visible)
		if site == 5:
			assert_almost_eq((e.trace.get_node("Spoon") as Node3D).position.y, 2.0, 0.001)


func test_no_lamps_and_fewer_vertices_on_low() -> void:
	for site: int in SITES:
		Settings.quality = Settings.Quality.HIGH
		var high: int = _points(site)
		Settings.quality = Settings.Quality.LOW
		var low: int = _points(site)
		assert_lt(low, high, "site %d" % site)
		assert_lt(low, 60000, "site %d" % site)


func _points(site: int) -> int:
	var e := _up(site, 0)
	var vertices: int = 0
	for part: Node3D in [e.trace, e.party]:
		assert_eq(part.find_children("*", "Light3D", true, false).size(), 0)
		for n: Node in part.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (n as MeshInstance3D).mesh
			for s: int in mesh.get_surface_count():
				vertices += (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return vertices

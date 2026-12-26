extends GutTest
## Ochre's four evenings (data/planets/ochre/evenings.json, planet/planets/ochre/evenings.gd): each has level,
## free ground on its real base at every stage it can meet, is called out once, waits indoors while a storm
## blows, and does what it says. What all planets share: tests/test_planet_evenings.gd.

const SITES: Array[int] = [3, 4, 5, 6]  # Bench Cut, Mirror Field, Truck Stop OH-7, Slag Dunes


class Town extends Node3D:
	var field: SphereField
	var interactables: Interactables
	var orbit: SliceOrbit
	var patch: Patch
	var building: bool = false
	var screen: bool = false

	func any_screen_open() -> bool:
		return screen


## Lumi is a few steps in front of it, wherever it is.
class Near extends TownEvenings:
	func _lumi_m(_p: Vector3) -> float:
		return 12.0

	func _lumi_in(_spot_: Transform3D) -> Vector2:
		return Vector2(0, 12)


var town: Town
var yard: SitePrefab
var _saved: Dictionary
var _was: Array
var _calls: Array[String] = []


func before_each() -> void:
	_saved = {"flags": GameState.flags, "stats": GameState.stats, "currencies": GameState.currencies, "orbit": GameState.orbit}
	for k: String in _saved:
		GameState.set(k, (_saved[k] as Dictionary).duplicate(true))
	GameState.flags = {}
	_was = [PlanetCfg.current, Settings.subtitles_enabled, Settings.quality, Settings.reduced_motion, WindStorm.live]
	PlanetCfg.current = "ochre"
	Settings.subtitles_enabled = false  # no bar in this world that could be free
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


func _on_toast(text: String, kind: String) -> void:
	if kind == "story":
		_calls.append(text)


## The real base of `site` on a small globe, as the game builds it.
func _base(site: int) -> void:
	var grid := SphereGrid.for_freq(32, 10.0)
	var terrain := SphereTerrain.new(grid)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	town = Town.new()
	add_child_autofree(town)
	town.field = SphereField.new(grid, terrain, cells)
	town.patch = autofree(Patch.new())
	town.interactables = Interactables.new()
	town.add_child(town.interactables)
	yard = SitePrefab.new()
	yard.planet_id = "ochre"
	yard.site_id = SiteBuilders.hub_prefab("ochre", site)
	town.add_child(yard)
	yard.global_transform = terrain.reserve_site(100, 72.0)["transform"]
	var opts: Dictionary = SiteBuilders.site_opts("ochre", yard.site_id, {"hub_index": site, "seed": 4471})
	yard.builder = func(holder: Node3D, stage: int, restored: float) -> Node3D:
		return OchreSites.build(yard.site_id, holder, stage, restored, opts)
	town.orbit = autofree(SliceOrbit.new())
	town.orbit.sites = autofree(OrbitSites.new())
	town.orbit.sites.purpose = autofree(HubPurpose.new())
	town.orbit.sites.sm = autofree(SiteManager.new())
	town.orbit.sites.sm.planet_id = "ochre"
	town.orbit.sites.sm.prefabs.resize(site + 1)
	town.orbit.sites.sm.prefabs[site] = yard


func _dress(stage: int, restored: float) -> void:
	yard.stage = stage
	yard.restoration = restored
	yard.build()
	await get_tree().physics_frame
	await get_tree().physics_frame


func _come(site: int) -> Near:
	var e := Near.new()
	e.world = town
	e.planet = "ochre"
	e.hub_index = site
	e.def = TownEvenings.town(site, "ochre")
	town.add_child(e)
	e.set_process(false)
	e.global_transform = yard.global_transform
	return e


## What is in the way there, for the message.
func _in_the_way(e: TownEvenings, at: Array) -> String:
	e._scan()
	var room: Rect2 = TownEvenings.ROOM
	var turn := Basis(Vector3.UP, deg_to_rad(float(at[2])))
	var out: PackedStringArray = []
	var lo: float = INF
	var hi: float = -INF
	for ix: int in 9:
		for iz: int in 7:
			var p: Vector3 = Vector3(float(at[0]), 0, float(at[1])) + turn * Vector3(room.position.x + room.size.x * ix / 8.0, 0, room.position.y + room.size.y * iz / 6.0)
			var d: Vector3 = e.to_global(p).normalized()
			lo = minf(lo, e._ground(p))
			hi = maxf(hi, e._ground(p))
			if not e._open(p) and out.size() < 5:
				out.append("(%.1f, %.1f) %s %s %.2f m up" % [p.x, p.z, e._reach.why_ground(d), e._reach._why_own(d), e._reach._own_h(d, TargetReach.SKY_M)])
	for u: Vector3 in e._loose:
		var l: Vector3 = turn.inverse() * (Vector3(u.x, 0, u.y) - Vector3(float(at[0]), 0, float(at[1])))
		if room.grow(u.z).has_point(Vector2(l.x, l.z)) and out.size() < 8:
			out.append("something loose at (%.1f, %.1f), %.1f m wide" % [u.x, u.y, u.z * 2.0])
	return "ground from %.2f to %.2f; %s" % [lo, hi, ", ".join(out)]


func test_each_has_its_place_on_the_real_base() -> void:
	for site: int in SITES:
		var at: Array = TownEvenings.town(site, "ochre")["at"][0]
		_base(site)
		for dress: Array in [[3, 0.4], [4, 0.6], [5, 1.0]]:
			await _dress(dress[0], dress[1])
			GameState.flags = {}
			var e := _come(site)
			var room: Array[Rect2] = [TownEvenings.ROOM]
			var found: Array = e._given(room)
			var there: bool = not found.is_empty() and Vector2(found[0], found[2]).distance_to(Vector2(at[0], at[1])) < 0.01
			assert_true(there, "base %d at stage %d: %s" % [site, dress[0], "found %s" % [found] if there else _in_the_way(e, at)])
			e.free()
		town.queue_free()
		await get_tree().process_frame


func test_only_these_bases_keep_ground_for_it() -> void:
	for e: Dictionary in HubPlan.entries("ochre"):
		var r: Rect2 = OchreSites.evening_ground(e)
		assert_eq(r.has_area(), int(e["site"]) in SITES, str(e["id"]))
	assert_false(OchreSites.evening_ground({}).has_area(), "a base built without its entry")


func test_it_calls_once_and_never_in_a_storm() -> void:
	_base(6)
	await _dress(4, 0.6)
	HubPlan.state(6)["woken"] = true
	var weather: PlanetWeather = autofree(PlanetWeather.new())
	weather._spells = {"sand_drift": {"storm": {}}}
	var storm: WindStorm = autofree(WindStorm.new())
	storm.weather = weather
	WindStorm.live = storm
	var e := _come(6)
	TownEvenings.note(6, 0.49, "ochre")
	e._tick()
	assert_null(e.trace, "not before half of the land is clean")

	TownEvenings.note(6, 0.5, "ochre")
	weather.coming = "sand_drift"
	e._tick()
	assert_not_null(e.trace, "the chimes hang in any weather")
	assert_null(e.party, "but nobody comes out when a storm is on its way")
	assert_eq(_calls.size(), 0, "and nobody calls")

	weather.coming = ""
	town.screen = true
	e._tick()
	assert_eq(_calls.size(), 0, "not over a menu")
	town.screen = false
	e._tick()
	e._tick()
	assert_eq(_calls, [tr(str(e.def["call"]))] as Array[String], "once")
	await _frames(8)
	assert_eq(e.robots.size(), 4)
	var at: Vector3 = e._anchor.global_position
	assert_eq(town.interactables.prompt(at), tr("E   Conduct the band"))

	weather.spell = "sand_drift"
	assert_eq(town.interactables.prompt(at), "", "E does nothing in a storm")
	e._tick()
	assert_null(e.party, "they went in")
	assert_eq(town.interactables.count(), 0)
	weather.spell = ""
	e._tick()
	await _frames(8)
	assert_not_null(e.party, "and came back")

	e = await _after_a_load(e)
	assert_not_null(e.party, "a load finds them waiting")
	assert_eq(_calls.size(), 1, "without another call")
	assert_true(town.interactables.try_use(e._anchor.global_position))
	assert_eq(e.dance_t, 0.0)
	weather.spell = "sand_drift"
	e._process(0.6)
	assert_gt(e.dance_t, 0.0, "a song that has begun is played to its end")
	weather.spell = ""
	for k: int in 110:
		e._process(0.1)
	assert_lt(e.dance_t, 0.0)
	assert_true(e._photo().visible, "the photo hangs")
	assert_false(town.interactables.try_use(e._anchor.global_position), "once")

	e = await _after_a_load(e)
	assert_null(e.party, "it is over for good")
	assert_true(e._photo().visible, "the photo stays")
	assert_eq(_calls.size(), 1)


func _after_a_load(e: Near) -> Near:
	e._end_music(false)
	e.queue_free()
	await _frames(2)
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var again := _come(6)
	again._tick()
	await _frames(8)
	return again


func _frames(n: int) -> void:
	for k: int in n:
		await get_tree().process_frame


# --- What they do ----------------------------------------------------------------------------------

## The evening of base `site` with its things and robots up, on nothing.
func _up(site: int, robots: int = 6) -> TownEvenings:
	var e := TownEvenings.new()
	e.world = autofree(Node.new())
	e.planet = "ochre"
	e.hub_index = site
	e.def = TownEvenings.town(site, "ochre")
	add_child_autofree(e)
	e.set_process(false)
	e.trace = e.act.trace(str(e.def["caption"]), TownEvenings.cfg("ochre")["flags"], maxi(4, robots))
	e.add_child(e.trace)
	e._photo().visible = false
	e.party = e.act.party()
	e.add_child(e.party)
	e._anchor = Node3D.new()
	e._anchor.position = e.act.use_at()
	e.party.add_child(e._anchor)
	for k: int in robots:
		e._put_robot([["scoopie", "haulbug"][k % 2], 0])
	TownEvenings.note(site, 1.0, "ochre")
	return e


func test_the_kites() -> void:
	var e := _up(3)
	assert_true(e.act is OchreEvenings)
	for h: Node3D in e.robots:
		var tied: Vector3 = h.position + (h.get_node("Kite") as Node3D).position
		assert_gt(tied.y + tan(OchreEvenings.RISE) * (h.position.z - OchreEvenings.BACK_Z), 1.76, "its line goes over the rack")
	assert_true((e.party.get_node("Ready") as Node3D).visible, "Lumi's own waits on the crate")
	e.use()
	assert_false((e.party.get_node("Ready") as Node3D).visible)
	assert_not_null((e.act as OchreEvenings)._own_kite, "and flies")
	_run(e, 2.0)


func test_the_mirror_ball() -> void:
	var e := _up(4)
	e._animate(0.1)
	var spots := e.party.get_node("Spots0") as Node3D
	assert_false(spots.visible, "no light before Lumi turns the mirror")
	e.use()
	_run(e, 2.5)
	assert_true(spots.visible)
	_run(e, 9.0)
	assert_true(spots.visible, "the light stays while he is near")


func test_the_film() -> void:
	var e := _up(5)
	var film := e.party.get_node("Film") as Node3D
	e._animate(0.1)
	assert_false(film.visible)
	e.use()
	_run(e, 1.0)
	assert_true((film.get_node("Title") as Node3D).visible, "the title first")
	assert_false((film.get_node("Truck") as Node3D).visible)
	_run(e, 3.0)
	assert_true(e.robots.all(func(h: Node3D) -> bool: return absf(h.position.y) < 0.001), "nobody hops in front of the screen")
	_run(e, 3.2)
	var truck := film.get_node("Truck") as Node3D
	var lizard := film.get_node("Lizard") as Node3D
	assert_true(truck.visible and lizard.visible)
	assert_almost_eq(lizard.position.x, truck.position.x + OchreEvenings.TRUCK_BED.x, 0.02, "he gets his ride")
	_run(e, 4.0)
	assert_false(film.visible, "the end")


func test_the_band_plays_its_whole_song() -> void:
	var struck: Dictionary = {}
	for s: Array in OchreEvenings.SONG:
		struck[int(s[1])] = true
		assert_between(int(s[1]), 0, OchreEvenings.BARS.size() - 1)
	var last: float = 0.4 + float(OchreEvenings.SONG[-1][0]) * OchreEvenings.BEAT_S
	assert_lt(last, float(TownEvenings.cfg("ochre").get("dance_s", 10.0)) - 2.2, "it is over before the photo")
	var e := _up(6)
	var act := e.act as OchreEvenings
	e.use()
	assert_eq(act._players.size(), OchreEvenings.BARS.size())
	var heard: Dictionary = {}
	for k: int in 160:
		e._animate(0.05)
		for b: int in act._ring.size():
			if act._ring[b] > 0.9:
				heard[b] = true
	assert_eq(heard.size(), struck.size(), "every bar that is in it")
	_run(e, 4.0)


func test_low_costs_less_and_nobody_brings_a_lamp() -> void:
	for site: int in SITES:
		Settings.quality = Settings.Quality.HIGH
		var high: int = _points(site)
		Settings.quality = Settings.Quality.LOW
		var low: int = _points(site)
		assert_lte(low, high, "base %d" % site)
		assert_lt(low, 60000, "base %d" % site)
	Settings.quality = Settings.Quality.LOW
	assert_null(_up(5).party.get_node_or_null("Beam"), "no beam of light through the air")


## How many points its models have; no lamps among them.
func _points(site: int) -> int:
	var e := _up(site, 0)
	var n: int = 0
	for part: Node3D in [e.trace, e.party]:
		assert_eq(part.find_children("*", "Light3D", true, false).size(), 0, "base %d has no lamp" % site)
		for m: Node in part.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (m as MeshInstance3D).mesh
			for s: int in mesh.get_surface_count():
				n += (mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return n


func test_with_reduced_motion_it_happens_too() -> void:
	Settings.reduced_motion = true
	for site: int in SITES:
		var e := _up(site)
		e.use()
		for k: int in 50:
			e._animate(0.1)
			assert_true(e.robots.all(func(h: Node3D) -> bool: return absf(h.position.y) < 0.001), "nobody hops")
		_run(e, 6.0)
		assert_lt(e.dance_t, 0.0, "base %d ends" % site)
		assert_true(e._photo().visible)


func _run(e: TownEvenings, seconds: float) -> void:
	for k: int in roundi(seconds / 0.05):
		e._animate(0.05)
	assert_true(e.robots.all(func(h: Node3D) -> bool: return h.position.is_finite()))

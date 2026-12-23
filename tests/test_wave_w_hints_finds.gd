extends GutTest
## What the screen says about a find: it is shown, a one-time hint is not spent while hints are held
## back, and its counter is the Codex's.

const Clues := preload("res://systems/usb_clues.gd")

var _flags: Dictionary
var _stats: Dictionary
var _orbit: Dictionary
var _funds: Dictionary
var _income: Array[Vector2]
var _profile: Dictionary
var _planet: String
var _radius: float
var _shown: Array[String] = []


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_orbit = GameState.orbit
	_funds = GameState.currencies
	_income = GameState._income_log
	_profile = CradleMode.profile
	_planet = PlanetCfg.current
	_radius = JunkCube.planet_radius
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {}
	GameState.currencies = {}
	GameState._income_log = []
	CradleMode.profile = CradleMode.default_profile()
	PlanetCfg.current = "verdance"
	JunkCube.planet_radius = 0.0
	_shown.clear()
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.orbit = _orbit
	GameState.currencies = _funds
	GameState._income_log = _income
	CradleMode.profile = _profile
	PlanetCfg.current = _planet
	JunkCube.planet_radius = _radius


## Only what the message bar really shows.
func _on_toast(text: String, kind: String) -> void:
	if not Subtitles.cut(text, kind):
		_shown.append(text)


class Trail extends "res://systems/usb_clues.gd":
	func _exact(_id: String) -> Vector3:
		return Vector3.UP * 1450.0


class Places extends OrbitSites:
	func site_name(_i: int) -> String:
		return "Garden Row"


func test_a_usb_drive_says_what_was_on_it() -> void:
	var song: String = Treasures.cds("verdance")[0].cd
	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	orbit.w = autofree(Node3D.new())
	orbit.sites = autofree(Places.new())
	var trail := Trail.new()
	trail.set_process(false)
	add_child_autofree(trail)
	trail.set_process(false)
	trail.orbit = orbit
	trail.song = song
	trail.site = 2
	trail.drive = Node3D.new()
	trail.add_child(trail.drive)
	trail._read()
	assert_true(Clues.found(song))
	assert_eq(_shown.size(), 1, "the clue is on the screen")
	if not _shown.is_empty():
		assert_string_contains(_shown[0], Tunes.title(song))
		assert_string_contains(_shown[0], "Garden Row")


func test_a_paint_found_under_the_trash_is_named() -> void:
	GameState.flags = {"locker_owned": true, "paint_search": 2}
	var grid := SphereGrid.new()
	grid.generate(2)
	grid.radius_m = SphereGrid.radius_for(2, 10.0)
	var orbit: SliceOrbit = autofree(SliceOrbit.new())
	orbit.w = autofree(Node3D.new())
	orbit.globe = autofree(OrbitPlanet.new())
	orbit.globe.cells = SphereCells.new(grid.cell_count())
	orbit.globe.field = SphereField.new(grid, SphereTerrain.new(grid, 17), orbit.globe.cells, 17)
	orbit.on_hex_clean(3, false, {}, true)
	assert_true(LumiStyle.swatch_unlocked("copper"), "the third block Lumi clears holds a paint")
	var paint := tr(str(LumiStyle.swatch("copper").name))
	assert_eq(_shown.filter(func(line: String) -> bool: return line.contains(paint)).size(), 1, "and the screen says so")


class Rubble extends RefCounted:
	func hex_center(_hid: int) -> Vector3:
		return Vector3.ZERO


class Yard extends Node3D:
	var field := Rubble.new()


func test_the_first_cd_hint_waits_until_hints_are_shown() -> void:
	var finds := CdFinds.new()
	finds.world = autofree(Yard.new())
	finds._first_done = true
	add_child_autofree(finds)
	finds.set_process(false)
	finds._show("s:dune_caravan", 4, true)
	assert_true(_shown.is_empty(), "before the first robot no hint is shown")
	GameState.stats["robots_built"] = 1.0
	finds._show("s:morning_shift", 5, true)
	assert_eq(_shown, [tr("A scratched CD lay under the trash.")] as Array[String], "the first one that can be shown")
	finds._show("s:sunbaked", 6, true)
	assert_eq(_shown.size(), 1, "and only once")


func test_the_find_receipt_counts_as_the_codex_does_on_a_later_world() -> void:
	var eggs: EasterEggs = autofree(EasterEggs.new())
	var before: Array[String] = []
	for e: Dictionary in Economy.read_json("res://data/eggs.json")["eggs"]:
		var id := str(e["id"])
		eggs.defs[id] = e
		if before.size() < 3 and id != "hopscotch" and str(e.get("where", "")) == "":
			before.append(id)
	GameState.flags["museum_eggs"] = before  # what travels along (systems/locker_items.gd)
	eggs.found("hopscotch")
	assert_eq(Codex.curiosities_found(), 4)
	assert_eq(EasterEggs.found_count(), 4)
	assert_eq(_shown.size(), 1)
	if not _shown.is_empty():
		assert_string_contains(_shown[0], "(4 / %d)" % eggs.defs.size())
	GameState.flags["museum_eggs"] = before + ["hopscotch"]
	assert_eq(EasterEggs.found_count(), 4, "a find counts once")


func _ids(tag: String, n: int) -> Array[String]:
	var out: Array[String] = []
	for i: int in n:
		out.append("%s_%d" % [tag, i])
	return out


## "Find all 29 curiosities on Verdance" counts the finds made there; the others count them all.
func test_the_achievement_for_one_planet_counts_only_its_own_finds() -> void:
	GameState.stats = {"junk_removed": {}, "cubes_earned_total": [0.0, 0]}
	GameState.flags["eggs_found"] = _ids("here", 20)
	GameState.flags["museum_eggs"] = _ids("elsewhere", 20)
	var got := Achievements.check_all()
	assert_has(got, "curio_5")
	assert_has(got, "curio_15")
	assert_does_not_have(got, "curio_all", "20 here and 20 elsewhere are not 29 on Verdance")
	assert_almost_eq(Achievements.progress("curio_all"), 20.0 / 29.0, 0.001)
	GameState.flags["eggs_found"] = _ids("here", 29)
	PlanetCfg.current = "ochre"
	assert_does_not_have(Achievements.check_all(), "curio_all", "29 on another planet are not on Verdance")
	PlanetCfg.current = "verdance"
	assert_has(Achievements.check_all(), "curio_all")


## The line comes 6 s after the find that completes the list, never for an old one found again.
func test_the_whole_list_is_announced_only_by_a_new_find(again: bool = use_parameters([false, true])) -> void:
	var eggs := EasterEggs.new()
	add_child_autofree(eggs)
	eggs.set_process(false)
	var kept: Array[String] = []
	for e: Dictionary in Economy.read_json("res://data/eggs.json")["eggs"]:
		var id := str(e["id"])
		eggs.defs[id] = e
		if again or id != "hopscotch":
			kept.append(id)
	GameState.flags["museum_eggs"] = kept
	var speed := Engine.time_scale
	Engine.time_scale = 30.0
	eggs.found("hopscotch")
	await get_tree().create_timer(8.0).timeout
	Engine.time_scale = speed
	assert_eq(EasterEggs.found_count(), eggs.defs.size())
	assert_eq(_shown.count(tr("Every curiosity on the list is found.")), 0 if again else 1)

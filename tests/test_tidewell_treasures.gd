extends GutTest
## The eight things that came later to Tidewell's bases 4 to 11 (data/planets/tidewell/treasures.json,
## story/things/tidewell_more.gd, story/treasure_places.gd): on the real Tidewell each lies on dry ground of its
## base's own island, off the decks, the works between the bases and the races, and can be walked to; the old
## finds stay where they were; an old save counts right; every text is there in every language.

class World extends Node3D:
	var objectives: Objectives
	var patch: Node3D
	var field: SphereField
	var interactables: Interactables


class Here extends Treasures:
	func _planet_id() -> String:
		return "tidewell"


class Talk extends Banter:
	var said: Array = []

	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func tag(_id: String) -> bool:
		return true

	func aside(m: Dictionary) -> bool:
		said.append(m)
		return true


const PID: String = "tidewell"
const NEW: Array[String] = ["reef_slate", "knot_board", "paper_spyglass", "ticket_punch", "kelp_fiddle", "tern_counter", "sea_air_can", "rail_lantern"]
const OLD: Array[String] = ["borrowed_teapot", "diving_mask", "bell_cosy", "growing_stick", "half_tuba", "kelp_forecast", "tern_hat", "mouse_bed", "bottled_rig"]
const LANGS: Array[String] = ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]
const RETURN_ID := "mouse_lifeboat"
const RETURN_WORDS := "res://tools/words/new/astra-return-finds-ochre-tidewell.json"
const WORDS: String = "res://tools/words/new/playtest-tidewell-treasures.json"
const COURSES: String = "res://data/race_courses/tidewell.json"
const Way := preload("res://planet/races/race_way.gd")
const ON_PAD_M: float = 14.0
const DECKS_M: float = 50.0  # no base builds farther out from its middle
const COURSE_M: float = 10.0  # a gate at sea is 14 m wide

static var world: World
static var globe: OrbitPlanet
static var between: Node3D  # what stands between the bases
static var ways: Array = []
static var ways_seed: int = 0

var _was: Dictionary


# --- The real Tidewell, its ground, bases and outskirts as a new game makes them --------------------------

func before_all() -> void:
	world = World.new()
	add_child(world)
	world.patch = Node3D.new()
	world.add_child(world.patch)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	var spec: Dictionary = GlobeSpec.of(PID)
	globe = OrbitPlanet.new()
	globe.spec = spec
	globe.planet_id = PID
	globe.seed_value = int(spec["seed"])
	globe.mix = PlanetCfg.block(PID, "mix")
	globe.grid = SphereGrid.for_freq(int(spec["frequency"]), GlobeSpec.HEX_M)
	globe.planet = PlanetData.new(globe.seed_value, maxi(SphereGrid.level_of_freq(int(spec["frequency"])), 0), GlobeSpec.HEX_M, GeoSphere.from_grid(globe.grid))
	globe.planet.mix = globe.mix
	globe.planet.generate()
	var heights: PackedFloat32Array = globe.planet.elevation.duplicate()
	heights.sort()
	globe.terrain = SphereTerrain.new(globe.grid, globe.seed_value)
	globe.terrain.set_cell_elevation(globe.planet.elevation, 14.0, heights[int(heights.size() * float(globe.mix.get("water_fraction", 0.25)))])
	globe.cells = SphereCells.new(globe.planet.cell_count())
	globe.cells.junk = globe.planet.junk.duplicate()
	globe.cells.state = globe.planet.state.duplicate()
	globe.cells.biome = globe.planet.biome.duplicate()
	globe._place_hubs(int(spec["hub_count"]), true)
	globe.field = SphereField.new(globe.grid, globe.terrain, globe.cells, globe.seed_value)
	world.field = globe.field
	var hubs: Array[Vector3] = []
	for c: int in globe.hubs:
		hubs.append(globe.grid.centers[c])
	between = (load("res://planet/planets/tidewell/outskirts_field.gd") as GDScript).new()
	world.add_child(between)
	between.call("setup", {"planet": PID, "grid": globe.grid, "terrain": globe.terrain, "cells": globe.cells, "hubs": hubs,
		"seed": globe.seed_value, "keep_out": globe.outskirts_keep_out(), "focus": null})
	between.set_process(false)
	globe.field.pile_block = Callable(between, "is_track_cell")
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(COURSES))
	ways_seed = int(file["seed"])
	for id: String in file["courses"]:
		var pts := PackedVector3Array()
		for a: Array in file["courses"][id]["way"]:
			pts.append(Vector3(a[0], a[1], a[2]).normalized())
		ways.append(Way.new(pts, globe.terrain.R))


func after_all() -> void:
	world.free()
	globe.free()
	world = null
	globe = null
	between = null
	ways = []


func before_each() -> void:
	_was = {"flags": GameState.flags, "stats": GameState.stats}
	GameState.flags = {}
	GameState.stats = GameState.stats.duplicate(true)


func after_each() -> void:
	if _was.has("catalogue"):
		Treasures._others[PID] = _was["catalogue"]
	if _was.has("profile"):
		CradleMode.profile = _was["profile"]
	if _was.has("clean"):
		globe.field.hex_clean = _was["clean"]
		world.patch.global_position = _was["pilot"]
		world.objectives = null
	GameState.flags = _was["flags"]
	GameState.stats = _was["stats"]


## This base's finds, as the hub frame makes them when Lumi comes near (planet/orbit/hub_frame.gd).
func _lay(hub: int) -> Here:
	var finds := Here.new()
	finds.world = world
	finds.hub_index = hub
	world.add_child(finds)
	finds.set_process(false)
	finds.global_transform = globe.sites[hub]["transform"]
	finds.frame_cells = globe.grid.cells_around(int(globe.sites[hub]["cell"]), SiteManager.REGION_RINGS)
	finds.setup()
	return finds


## Where everything lies on all of the planet's bases, as a save keeps it.
func _lay_all() -> Dictionary:
	for hub: int in globe.sites.size():
		_lay(hub).free()
	return (GameState.flags["treasure_spots"] as Dictionary).duplicate(true)


func _new_ones() -> Array:
	return Treasures.others(PID).filter(func(d: Dictionary) -> bool: return str(d["id"]) in NEW)


func _entry(finds: Treasures, id: String) -> Dictionary:
	for e: Dictionary in finds.placed:
		if e["id"] == id:
			return e
	return {}


func _reload() -> void:
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))


static func _at(spot: Dictionary) -> Vector3:
	return Vector3(float(spot["pos"][0]), float(spot["pos"][1]), float(spot["pos"][2]))


# --- What they are ----------------------------------------------------------------------------------------

func _texts(d: Dictionary) -> Array:
	return ["owner", "name", "note", "hint", "juno"].map(func(k: String) -> String: return str(d.get(k, "")))


func test_a_second_one_at_bases_4_to_11_and_the_old_ones_first() -> void:
	var ids: Array = Treasures.others(PID).map(func(d: Dictionary) -> String: return str(d["id"]))
	assert_eq(ids.slice(0, 17), Array(OLD) + Array(NEW), "the first 17 stay in order")
	assert_eq(ids.slice(17), [RETURN_ID], "the lifeboat comes last")
	assert_eq(_new_ones().map(func(d: Dictionary) -> int: return int(d["site"])), range(4, 12), "one to a base")
	for d: Dictionary in _new_ones():
		var id: String = str(d["id"])
		assert_eq(str(d["reveal"]), "clean", id)
		assert_true(str(d["by"]) in ["shore", "high"], id)
		assert_true(str(d["hint"]).contains("by the water" if str(d["by"]) == "shore" else "on higher ground"), "%s: the hint says where to look" % id)
		assert_true(str(d["hint"]).to_lower().contains(HubPlan.hub_name(PID, int(d["site"])).to_lower()), "%s: and at which base" % id)
		assert_lt(str(d["note"]).length(), 120, "%s: a short note" % id)
		assert_lt(str(d["juno"]).length(), 70, "%s: a short line" % id)
		for text: String in _texts(d):
			assert_ne(text, "", id)
			for bad: String in [" - ", "—", "–", "junk", "!"]:
				assert_false(text.to_lower().contains(bad), "%s: %s" % [id, text])


func test_nothing_lies_there_twice() -> void:
	var times: Dictionary = {}
	for pid: String in Treasures.planets():
		for d: Dictionary in Treasures.all(pid):
			for key: String in ["id", "kind", "name"]:
				var mark: String = "%s %s" % [key, str(d[key]).to_lower()]
				times[mark] = int(times.get(mark, 0)) + 1
	for d: Dictionary in _new_ones():
		for key: String in ["id", "kind", "name"]:
			assert_eq(times["%s %s" % [key, str(d[key]).to_lower()]], 1, "%s: its %s is used once in the game" % [d["id"], key])


## In the language file, or in the file whose words go in there at the merge (docs/LOCALIZATION.md).
func test_every_text_is_there_in_every_language() -> void:
	var fresh: Dictionary = {}
	if FileAccess.file_exists(WORDS):
		fresh = JSON.parse_string(FileAccess.get_file_as_string(WORDS))
	if FileAccess.file_exists(RETURN_WORDS):
		fresh.merge(JSON.parse_string(FileAccess.get_file_as_string(RETURN_WORDS)))
	var locale: String = TranslationServer.get_locale()
	var override: String = Settings.locale_override
	for l: String in LANGS:
		var book: Translation = load("res://locale/%s.po" % l)
		Settings.locale_override = l
		Settings.apply_language()
		for d: Dictionary in _new_ones() + [Treasures.def(RETURN_ID)]:
			for text: String in _texts(d):
				var there := str(book.get_message(text))
				if there == "":
					there = str((fresh.get(text, {}) as Dictionary).get(l, ""))
				assert_ne(there, "", "%s: %s" % [l, text])
				for i: int in there.length():
					if there[i] != " " and not UITheme.font().has_char(there.unicode_at(i)):
						fail_test("%s: the font has no %s (%s)" % [l, there[i], there])
	Settings.locale_override = override
	Settings.apply_language()
	TranslationServer.set_locale(locale)


func test_the_models_stand_on_the_ground_and_are_cheap() -> void:
	for kind: String in NEW:
		var t0: int = Time.get_ticks_usec()
		var n: Node3D = TreasureProps.build(kind)
		var ms: float = (Time.get_ticks_usec() - t0) / 1000.0  # its base is built in one frame with it, the first time
		assert_true(n.has_meta("made"), "%s has a model of its own" % kind)
		var meshes: Array[Node] = n.find_children("*", "MeshInstance3D", true, false)
		var tris: int = 0
		for mi: MeshInstance3D in meshes:
			assert_not_null(mi.material_override, "%s: every part has its surface" % kind)
			for s: int in mi.mesh.get_surface_count():
				tris += AutoLod.triangles(mi.mesh.surface_get_arrays(s))
		var box: AABB = TreasureShelf.bounds(n)
		gut.p("%s: %d meshes, %d triangles, %.2f x %.2f x %.2f m, made in %.0f ms" % [kind, meshes.size(), tris, box.size.x, box.size.y, box.size.z, ms])
		assert_between(meshes.size(), 1, 14, "%s: few things to draw" % kind)
		assert_between(tris, 200, 20000, "%s: not too fine" % kind)
		assert_almost_eq(box.position.y, 0.0, 0.005, "%s stands on the ground" % kind)
		assert_between(maxf(box.size.x, box.size.z), 0.15, 0.6, "%s: as big as the others" % kind)
		assert_almost_eq(TreasureProps.height(kind), box.end.y, 0.05, "%s: its height is known" % kind)
		var again: Node3D = TreasureProps.build(kind)
		assert_eq((again.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh, (meshes[0] as MeshInstance3D).mesh, "%s is made once" % kind)
		again.free()
		n.free()


# --- Where they lie -----------------------------------------------------------------------------------------

func test_each_lies_dry_and_can_be_walked_to() -> void:
	assert_eq(globe.sites.size(), 12)
	assert_eq(ways.size(), 3, "the races are asked too")
	assert_eq(ways_seed, globe.seed_value, "and they are laid out on this globe")
	for hub: int in range(4, globe.sites.size()):
		var finds: Here = _lay(hub)
		_check_base(finds, true)
		finds.free()


## Nothing but clean ground left at the bases: each still has as good a place, and shows at once.
func test_bases_cleaned_long_ago_still_get_theirs() -> void:
	var clean: PackedByteArray = globe.field.hex_clean.duplicate()
	globe.field.hex_clean.fill(1)
	for hub: int in range(4, globe.sites.size()):
		var finds: Here = _lay(hub)
		_check_base(finds, false)
		finds.free()
	globe.field.hex_clean = clean


func _check_base(finds: Here, buried: bool) -> void:
	var mine: Array = _new_ones().filter(func(d: Dictionary) -> bool: return int(d["site"]) == finds.hub_index)
	assert_eq(mine.size(), 1)
	_check_place(finds, buried, mine[0])
	if buried and finds.hub_index == 10:
		_check_place(finds, true, Treasures.def(RETURN_ID))


func _check_place(finds: Here, buried: bool, d: Dictionary) -> void:
	var f: SphereField = globe.field
	var reach: TargetReach = TargetReach.for_field(f)
	var id: String = str(d["id"])
	var e: Dictionary = _entry(finds, id)
	assert_false(e.is_empty(), "%s lies at its base" % id)
	if e.is_empty():
		return
	var n: Node3D = e["node"]
	var at: Vector3 = n.global_position
	var dir: Vector3 = at.normalized()
	var hex: int = f.grid.cell_at(dir)
	var here := Vector2(n.position.x, n.position.z)
	var course: float = INF
	for way: Way in ways:
		course = minf(course, dir.angle_to(way.at(way.nearest_m(dir))) * globe.terrain.R)
	gut.p("%s: %.0f m from the pad's middle, %.1f m over it, %.0f m from a race" % [id, here.length(), n.position.y, course])
	# Dry: the hex is land, and the drawn ground is where the thing stands, not lower down a beach.
	assert_false(f.is_water(hex), "%s is not in the water" % id)
	assert_true(TreasurePlaces.dry(f, at), "%s is not on the slope to the water" % id)
	assert_almost_eq(at.distance_to(globe.terrain.ground(dir)), 0.0, 0.05, "%s lies on the ground" % id)
	# Reachable, without swimming and without a boat.
	assert_eq(reach.reach(at), "", "%s can be reached" % id)
	assert_true(_way_home(reach, finds, here), "%s: a walk leads there from the base" % id)
	assert_true(hex in TreasurePlaces.island(f, finds.frame_cells, int(globe.sites[finds.hub_index]["cell"])), "%s is on the base's own island" % id)
	# Nothing else has this ground.
	assert_eq(int(f.hex_hub[hex]), 0, "%s is not on the base's ground" % id)
	assert_gt(here.length(), DECKS_M, "%s is not in or under a deck" % id)
	assert_lt(here.length(), HubFrame.SLEEP_M - 20.0, "%s does not go to sleep before Lumi is there" % id)
	assert_false(bool(between.call("blocks", dir)), "%s is not inside a shack or on a track" % id)
	assert_false(bool(f.keep_out.call(dir)), "%s: nothing is built there" % id)
	assert_gt(course, COURSE_M, "%s is not on a race" % id)
	for other: Dictionary in finds.placed:
		if other != e:
			assert_gt((other["node"] as Node3D).position.distance_to(n.position), 4.9, "%s and %s lie apart" % [id, other["id"]])
	# Where its hint says.
	if str(d["by"]) == "shore":
		assert_true(Array(f.grid.neighbors(hex)).any(f.is_water), "%s lies by the water" % id)
	else:
		assert_gt(_lower_share(finds, hex, maxf(float(d["max_m"]), here.length() + 10.0)), 0.5, "%s lies higher than most of the land there" % id)
	assert_eq(not f.is_clean(int(e["hex"])), buried, "%s lies under trash" % id)
	assert_eq(n.visible, not buried, "%s shows when its hex is clean" % id)


## How much of the base's land within `m` metres is no higher than this hex.
func _lower_share(finds: Here, hex: int, m: float) -> float:
	var f: SphereField = globe.field
	var h: float = globe.terrain.height(f.grid.centers[hex])
	var land: int = 0
	var lower: int = 0
	for c: int in finds.frame_cells:
		if f.is_water(c) or f.hex_hub[c] != 0 or finds.to_local(f.hex_center(c)).length() > m:
			continue
		land += 1
		if globe.terrain.height(f.grid.centers[c]) <= h:
			lower += 1
	return float(lower) / maxi(land, 1)


## Two metres at a time over dry, free, walkable ground, towards the pad.
func _way_home(reach: TargetReach, finds: Node3D, from: Vector2) -> bool:
	var seen: Dictionary = {Vector2i.ZERO: true}
	var open: Array[Vector2i] = [Vector2i.ZERO]
	var steps: int = 0
	while not open.is_empty() and steps < 8000:
		var at: Vector2i = open.pop_back()
		var p: Vector2 = from + Vector2(at) * 2.0
		if at != Vector2i.ZERO and reach.why_ground((finds.global_transform * Vector3(p.x, 0, p.y)).normalized()) != "":
			continue
		steps += 1
		if p.length() < ON_PAD_M:
			return true
		var next: Array[Vector2i] = []
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not seen.has(at + o):
				seen[at + o] = true
				next.append(at + o)
		next.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (from + Vector2(a) * 2.0).length() > (from + Vector2(b) * 2.0).length())
		open.append_array(next)  # the one nearest the pad is looked at first
	return false


# --- Old saves ------------------------------------------------------------------------------------------------

func test_the_old_finds_stay_where_they_were() -> void:
	var now: Dictionary = _lay_all()
	var whole: Array = Treasures.others(PID)
	Treasures._others[PID] = whole.slice(0, OLD.size())
	GameState.flags = {}
	var before: Dictionary = _lay_all()
	Treasures._others[PID] = whole
	for id: String in OLD:
		assert_true(before.has(id), id)
		assert_almost_eq(_at(now[id]).distance_to(_at(before[id])), 0.0, 0.01, "%s: a new game lays it where it always lay" % id)
	# A save from before the eight: all it has stays, and each of them gets a place beside it.
	_reload()
	var later: Dictionary = _lay_all()
	for id: String in before:
		assert_almost_eq(_at(later[id]).distance_to(_at(before[id])), 0.0, 0.01, "%s does not move" % id)
	for id: String in NEW:
		assert_true(later.has(id), "%s has come" % id)
	# And from then on they lie there for good, whatever gets cleaned.
	_reload()
	var clean: PackedByteArray = globe.field.hex_clean.duplicate()
	globe.field.hex_clean.fill(1)
	var laid: Array = _lay_all().keys()
	var had: Array = later.keys()
	laid.sort()  # a save keeps them in another order
	had.sort()
	assert_eq_deep(laid, had)
	for id: String in NEW:
		assert_almost_eq(_at(GameState.flags["treasure_spots"][id]).distance_to(_at(later[id])), 0.0, 0.01, "%s stays" % id)
	globe.field.hex_clean = clean


## Ruth's three and all nine of the others kept, before there were eight more.
func test_an_old_save_keeps_its_count() -> void:
	var whole: Array = Treasures.others(PID)
	_was["catalogue"] = whole
	Treasures._others[PID] = whole.slice(0, 17)  # the old save used this catalogue
	for d: Dictionary in Treasures.list(PID):
		Treasures.keep(str(d["id"]))
	for id: String in OLD:
		Treasures.keep(id)
	GameState.flags["treasures_set_tidewell"] = true
	for again: int in 2:
		assert_eq(Treasures.others_tally(PID), Vector2i(9, 17))
		assert_eq(Museum.progress(Museum.exhibit("things_tidewell")), Vector2i(9, 17), "the museum counts the same")
		assert_eq(Treasures.found_on(PID), Treasures.total_on(PID), "Ruth's set stays whole")
		assert_true(Treasures.set_done(PID))
		assert_ne(Treasures.set_doc(PID), {}, "and her letter stays open")
		_reload()
	var found: int = int(GameState.stats.get("treasures_found", 0))
	for id: String in NEW:
		assert_true(Treasures.keep(id))
		assert_false(Treasures.keep(id), "%s counts once" % id)
		assert_eq(Treasures.planet_of(id), PID)
	_reload()
	assert_eq(Treasures.others_tally(PID), Vector2i(17, 17))
	assert_eq(Museum.progress(Museum.exhibit("things_tidewell")), Vector2i(17, 17))
	assert_eq(Treasures.total_on(PID), Treasures.list(PID).size(), "no step asks for more than before")
	assert_eq(int(GameState.stats["treasures_found"]), found + 8)
	Treasures._others[PID] = whole
	_reload()
	assert_eq(Treasures.others_tally(PID), Vector2i(17, 18))
	assert_eq(Museum.progress(Museum.exhibit(RETURN_ID)), Vector2i(17, 18))
	assert_true(Treasures.set_done(PID), "the original letter is still earned")


# --- Picking them up ------------------------------------------------------------------------------------------

func test_each_is_picked_up_with_a_press_and_juno_says_his_line() -> void:
	var talk := Talk.new()
	talk.name = "Banter"
	world.add_child(talk)
	var bases: Array[Here] = []
	var clean: PackedByteArray = globe.field.hex_clean.duplicate()
	for d: Dictionary in _new_ones():
		var finds: Here = _lay(int(d["site"]))
		bases.append(finds)
		var e: Dictionary = _entry(finds, str(d["id"]))
		assert_false(e.is_empty(), "%s lies there" % d["id"])
		if e.is_empty():
			continue
		var at: Vector3 = (e["node"] as Node3D).global_position
		assert_eq(world.interactables.prompt(at), "", "%s: nothing to press under the trash" % d["id"])
		globe.field.hex_clean[int(e["hex"])] = 1
		finds._refresh()
		world.patch.global_position = at
		assert_true(world.interactables.prompt(at).contains(tr(str(d["name"]))), "%s: the prompt names it" % d["id"])
		assert_true(world.interactables.try_use(at))
	await wait_seconds(Treasures.LIFT_S + 1.5)
	var lines: Array = talk.said.map(func(m: Dictionary) -> String: return str(m["beats"][0].get("juno", "")))
	for d: Dictionary in _new_ones():
		assert_true(Treasures.is_found(str(d["id"])), "%s is kept" % d["id"])
		assert_eq(lines.count(str(d["juno"])), 1, "%s: Juno says his line once" % d["id"])
	assert_eq(Treasures.others_tally(PID), Vector2i(8, 18))
	for finds: Here in bases:
		finds.free()
	talk.free()
	globe.field.hex_clean = clean


func test_return_lifeboat_on_a_fully_clean_save() -> void:
	var d := Treasures.def(RETURN_ID)
	assert_eq(d.get("after_story"), true)
	assert_eq(d.get("reveal"), "clean")
	assert_eq(int(d["site"]), 10)
	assert_eq(d["kind"], "paper_boat")
	assert_true(str(d["hint"]).to_lower().contains(HubPlan.hub_name(PID, 10).to_lower()))
	assert_eq(Treasures.planet_of(RETURN_ID), PID)
	assert_eq(Museum.exhibit(RETURN_ID)["id"], "things_tidewell")
	var hall := Museum.size(PID)
	var slots := Museum.case_slots(Museum.THINGS, hall.x, hall.y, PID)
	assert_eq(slots.size(), 18)
	assert_eq(slots.back()["id"], RETURN_ID)
	for i: int in slots.size() - 1:
		assert_gt((slots[i]["at"] as Transform3D).origin.distance_to((slots.back()["at"] as Transform3D).origin), 0.25)
	assert_gt((slots.back()["room"] as Vector3).x, 0.0)

	# Both existing keepsakes already have a place when the boat arrives.
	var whole: Array = Treasures.others(PID)
	_was["catalogue"] = whole
	Treasures._others[PID] = whole.slice(0, 17)
	_lay(10).free()
	for kept: Dictionary in Treasures.all(PID):
		Treasures.keep(str(kept["id"]))
	Treasures._others[PID] = whole
	GameState.flags["treasures_set_" + PID] = true
	GameState.flags["museum_built"] = true
	GameState.flags["museum_complete"] = true
	GameState.flags["museum_" + PID] = true
	_reload()
	_was["profile"] = CradleMode.profile
	CradleMode.profile = CradleMode.from_dict({"homeward": {"pct": {PID: 1.0}, "whole_cells": true}})
	assert_true(Homeward.restored(Homeward.planet_index(PID)))
	var old: Dictionary = GameState.flags["treasure_spots"].duplicate(true)
	assert_has(old, "sea_air_can")
	_was["clean"] = globe.field.hex_clean.duplicate()
	_was["pilot"] = world.patch.global_position
	globe.field.hex_clean.fill(1)
	world.objectives = autofree(Objectives.new())
	world.objectives.world = world
	world.objectives.chain = [{"id": "tw_pct25"}]
	world.objectives.step = 1
	var finds := _lay(10)
	assert_eq(Treasures.others_tally(PID), Vector2i(17, 18))
	for id: String in old:
		assert_eq_deep(GameState.flags["treasure_spots"][id], old[id])
	_check_place(finds, false, d)
	var e := _entry(finds, RETURN_ID)
	assert_false(e.is_empty())
	if not e.is_empty():
		var n: Node3D = e["node"]
		var at := n.global_position
		for prior: String in old:
			assert_gt(n.position.distance_to(_at(old[prior])), 4.9, "clear of " + prior)
		assert_true(n.has_meta("made"))
		assert_true(n.visible)
		var talk := Talk.new()
		talk.name = "Banter"
		world.add_child(talk)
		world.patch.global_position = at
		assert_true(world.interactables.prompt(at).contains(tr(str(d["name"]))))
		assert_true(world.interactables.try_use(at))
		assert_true(await wait_until(func() -> bool: return not talk.said.is_empty(), 3.0))
		assert_eq_deep(talk.said, [{"id": "treasure_" + RETURN_ID, "beats": [{"juno": str(d["juno"])}]}])
		talk.free()
	finds.free()
	_reload()
	assert_true(Treasures.is_found(RETURN_ID))
	assert_false(Treasures.keep(RETURN_ID))
	assert_eq(Treasures.others_tally(PID), Vector2i(18, 18))
	assert_eq(Museum.progress(Museum.exhibit(RETURN_ID)), Vector2i(18, 18))
	assert_eq(Treasures.found_on(PID), 3)
	assert_true(Homeward.restored(Homeward.planet_index(PID)))
	assert_true(GameState.flags["museum_complete"] and GameState.flags["museum_" + PID])
	finds = _lay(10)
	assert_true(_entry(finds, RETURN_ID).is_empty(), "the lifeboat is in the collection now")
	finds.free()

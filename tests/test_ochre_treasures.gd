extends GutTest
## The eight things that came later to Ochre's bases (data/planets/ochre/treasures.json, story/things/ochre_more.gd):
## on the real Ochre each can be reached on foot, off the signs' and the side moments' ground and apart from the
## other finds; an old save keeps what it had and counts right; every text is there in every language.

class World extends Node3D:
	var objectives: Objectives
	var patch: Node3D
	var field: SphereField
	var interactables: Interactables


class Here extends Treasures:
	func _planet_id() -> String:
		return "ochre"


class Talk extends Banter:
	var said: Array = []
	var busy: int = 0
	var juno: bool = true

	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func tag(_id: String) -> bool:
		return juno

	func aside(m: Dictionary) -> bool:
		if busy > 0:
			busy -= 1
			return false
		said.append(m)
		return true


const PID: String = "ochre"
const NEW: Array[String] = ["true_weight", "seat_cushion", "patched_can", "bench_shell", "two_sun_dial", "lizard_dish", "pour_marbles", "glass_boat"]
const OLD: Array[String] = ["peach_windmill", "mirror_egg", "order_bell", "furnace_clogs", "rain_gauge"]
const RETURN_ID := "wheel_spare_bolt"
const RETURN_WORDS := "res://tools/words/new/astra-return-finds-ochre-tidewell.json"
const WORDS: String = "res://tools/words/new/playtest-ochre-treasures.json"
const ON_PAD_M: float = 14.0

static var world: World
static var globe: OrbitPlanet
static var land: OchreHinter
static var signs: OchreSigns
static var early: Dictionary = {}  # where a new game puts everything before the signs and moments have their ground

var _was: Dictionary


# --- The real Ochre, its ground, bases, roads and side moments as a new game makes them ------------------

func before_all() -> void:
	_keep_state()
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
	land = OchreHinter.new()
	world.add_child(land)
	land.setup(globe.grid, globe.terrain, globe.cells, hubs, globe.seed_value, globe.outskirts_keep_out())
	land._finish_plan()
	land.set_process(false)
	globe.field.pile_block = land.is_track_cell
	GameState.flags = {}
	for hub: int in globe.sites.size():
		_lay(hub).free()
	early = GameState.flags.get("treasure_spots", {}).duplicate(true)
	signs = OchreSigns.new()
	signs.setup(land, world)
	signs.set_process(false)
	world.add_child(signs)
	signs.plan()
	var moments := OchreMoments.new()
	world.add_child(moments)
	moments.setup(land, world)
	moments.set_process(false)
	var sites := OrbitSites.new()
	sites.sm = SiteManager.new()
	sites.sm.sites = globe.sites
	moments._sites = sites
	for id: String in moments.moments:
		(moments.moments[id] as OchreMoment).plan()
	moments._sites = null
	sites.sm.free()
	sites.free()
	_put_back()


func after_all() -> void:
	world.free()
	globe.free()
	world = null
	globe = null
	land = null
	signs = null
	early = {}


func before_each() -> void:
	_keep_state()
	GameState.flags = {}


func after_each() -> void:
	if _was.has("catalogue"):
		Treasures._others[PID] = _was["catalogue"]
	if _was.has("profile"):
		CradleMode.profile = _was["profile"]
	if _was.has("clean"):
		globe.field.hex_clean = _was["clean"]
		world.patch.global_position = _was["pilot"]
		world.objectives = null
	_put_back()


func _keep_state() -> void:
	_was = {"flags": GameState.flags, "stats": GameState.stats}
	GameState.stats = GameState.stats.duplicate(true)


func _put_back() -> void:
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


func _new_ones() -> Array:
	return Treasures.others(PID).filter(func(d: Dictionary) -> bool: return str(d["id"]) in NEW)


func _entry(finds: Treasures, id: String) -> Dictionary:
	for e: Dictionary in finds.placed:
		if e["id"] == id:
			return e
	return {}


static func _at(spot: Dictionary) -> Vector3:
	return Vector3(float(spot["pos"][0]), float(spot["pos"][1]), float(spot["pos"][2]))


# --- What they are ----------------------------------------------------------------------------------------

func test_one_more_at_every_base_and_the_old_ones_first() -> void:
	var ids: Array = Treasures.others(PID).map(func(d: Dictionary) -> String: return str(d["id"]))
	assert_eq(ids.slice(0, 13), Array(OLD) + Array(NEW), "the first 13 stay in order")
	assert_eq(ids.slice(13), [RETURN_ID], "the bolt comes last")
	var sites: Array = _new_ones().map(func(d: Dictionary) -> int: return int(d["site"]))
	assert_eq(sites, range(8), "one to a base")
	for d: Dictionary in _new_ones():
		var id: String = str(d["id"])
		assert_eq(str(d["reveal"]), "clean", id)
		assert_eq((d["near"] as Array).size(), 2, "%s belongs to a corner of its base" % id)
		assert_eq(int(d.has("lumi")) + int(d.has("juno")), 1, "%s: one of them says one line" % id)
		assert_true(str(d["hint"]).to_lower().contains(HubPlan.hub_name(PID, int(d["site"])).to_lower()), "%s: the hint names its base" % id)
		assert_lt(str(d["note"]).length(), 120, "%s: a short note" % id)
		for text: String in _texts(d):
			assert_ne(text, "", id)
			for bad: String in [" - ", "—", "–", "junk"]:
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


func test_every_text_is_there_in_every_language() -> void:
	var words: Dictionary = {}
	if FileAccess.file_exists(WORDS):  # until the lead has put them into locale/
		words = JSON.parse_string(FileAccess.get_file_as_string(WORDS))
	if FileAccess.file_exists(RETURN_WORDS):
		words.merge(JSON.parse_string(FileAccess.get_file_as_string(RETURN_WORDS)))
	for loc: String in ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		var po: Translation = load("res://locale/%s.po" % loc)
		for d: Dictionary in _new_ones() + [Treasures.def(RETURN_ID)]:
			for text: String in _texts(d):
				var there: String = str(po.get_message(text))
				if there == "":
					there = str((words.get(text, {}) as Dictionary).get(loc, ""))
				assert_ne(there, "", "%s: %s" % [loc, text])


func _texts(d: Dictionary) -> Array:
	return ["owner", "name", "note", "hint", "juno" if d.has("juno") else "lumi"].map(func(k: String) -> String: return str(d.get(k, "")))


func test_the_models_stand_on_the_ground_and_are_cheap() -> void:
	for kind: String in NEW:
		var n: Node3D = TreasureProps.build(kind)
		assert_true(n.has_meta("made"), "%s has a model of its own" % kind)
		var meshes: Array[Node] = n.find_children("*", "MeshInstance3D", true, false)
		var tris: int = 0
		for mi: MeshInstance3D in meshes:
			assert_not_null(mi.material_override, "%s: every part has its surface" % kind)
			for s: int in mi.mesh.get_surface_count():
				tris += AutoLod.triangles(mi.mesh.surface_get_arrays(s))
		var box: AABB = TreasureShelf.bounds(n)
		gut.p("%s: %d meshes, %d triangles, %.2f x %.2f x %.2f m" % [kind, meshes.size(), tris, box.size.x, box.size.y, box.size.z])
		assert_between(meshes.size(), 1, 8, "%s: few things to draw" % kind)
		assert_between(tris, 200, 14000, "%s: not too fine" % kind)
		assert_between(box.position.y, -0.03, 0.02, "%s stands on the ground" % kind)
		assert_between(maxf(box.size.x, box.size.z), 0.15, 0.6, "%s: as big as the others" % kind)
		assert_almost_eq(TreasureProps.height(kind), box.end.y, 0.05, "%s: its height is known" % kind)
		var again: Node3D = TreasureProps.build(kind)
		assert_eq((again.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh, (meshes[0] as MeshInstance3D).mesh, "%s is made once" % kind)
		again.free()
		n.free()


# --- Where they lie -----------------------------------------------------------------------------------------

func test_the_corner_it_belongs_to_is_looked_at_first() -> void:
	var rings: Array = Treasures._rings({"near": [3, -4], "max_m": 90.0})
	assert_eq(rings[0], [Vector3(3, 0, -4), Treasures.CORNER_M])
	assert_eq(rings.slice(2), Treasures._rings({"max_m": 90.0}), "then round the pad as for all the others")
	assert_eq(Treasures._rings({}), [[Vector3.ZERO, 0.0]])


func test_each_can_be_reached_on_foot_and_has_its_place_to_itself() -> void:
	assert_eq(globe.sites.size(), 8)
	assert_eq(signs.places.size(), OchreSigns.N + 1)
	for hub: int in globe.sites.size():
		var finds: Here = _lay(hub)
		_check_base(finds, GameState.flags["treasure_spots"])
		finds.free()


## The finds of a base may be laid before the signs and moments have taken their ground.
func test_the_places_are_as_good_when_the_base_comes_first() -> void:
	for d: Dictionary in _new_ones():
		assert_true(early.has(d["id"]), "%s has a place" % d["id"])
	GameState.flags["treasure_spots"] = early.duplicate(true)
	for hub: int in globe.sites.size():
		var finds: Here = _lay(hub)
		_check_base(finds, early)
		finds.free()
	for id: String in early:
		assert_eq(_at(GameState.flags["treasure_spots"][id]), _at(early[id]), "%s stays where it was" % id)


func _check_base(finds: Here, spots: Dictionary) -> void:
	var reach: TargetReach = TargetReach.for_field(globe.field)
	assert_not_null(reach.keep_out, "the walk knows what stands on the land")
	for d: Dictionary in _new_ones() + [Treasures.def(RETURN_ID)]:
		if int(d["site"]) != finds.hub_index:
			continue
		var id: String = str(d["id"])
		var e: Dictionary = _entry(finds, id)
		assert_false(e.is_empty(), "%s lies at its base" % id)
		if e.is_empty():
			continue
		var n: Node3D = e["node"]
		var at: Vector3 = n.global_position
		var dir: Vector3 = at.normalized()
		var here := Vector2(n.position.x, n.position.z)
		var corner := Vector2(float(d["near"][0]), float(d["near"][1]))
		gut.p("%s: %.0f m from the pad's middle, %.0f m from its corner" % [id, here.length(), here.distance_to(corner)])
		assert_almost_eq(at.distance_to(globe.terrain.ground(dir)), 0.0, 0.05, "%s lies on the ground" % id)
		assert_eq(reach.reach(at), "", "%s can be reached" % id)
		assert_true(_way_home(reach, finds, here), "%s: a walk leads there from the base" % id)
		assert_false(globe.field.keep_out.call(dir), "%s: nothing else has this ground" % id)
		assert_gt(_road_m(dir), OchreHinter.ROAD_W * 0.5 - 0.3, "%s is not on the road" % id)
		assert_lt(here.distance_to(corner), Treasures.CORNER_M * 1.8 + 9.0, "%s lies in its corner" % id)
		assert_lt(here.length(), HubFrame.SLEEP_M - 20.0, "%s does not go to sleep before Lumi is there" % id)
		assert_false(globe.field.is_clean(int(e["hex"])), "%s lies under trash" % id)
		assert_false(n.visible, "%s shows when its hex is clean" % id)
		for i: int in signs.places.size():
			assert_gt(at.distance_to(signs.places[i].origin), 5.0, "%s is clear of sign %d" % [id, i])
		for other: String in spots:
			if other != id and int(spots[other]["hub"]) == finds.hub_index:
				assert_gt(_at(spots[other]).distance_to(n.position), 4.9, "%s and %s lie apart" % [id, other])


## Metres to the middle of the nearest road.
func _road_m(dir: Vector3) -> float:
	var best: float = INF
	for road: PackedVector3Array in land.roads:
		for p: Vector3 in road:
			best = minf(best, p.distance_to(dir) * globe.terrain.R)
	return best


## Two metres at a time over dry, free, walkable ground, towards the pad.
func _way_home(reach: TargetReach, finds: Node3D, from: Vector2) -> bool:
	var seen: Dictionary = {Vector2i.ZERO: true}
	var open: Array[Vector2i] = [Vector2i.ZERO]
	var steps: int = 0
	while not open.is_empty() and steps < 6000:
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

## Sam's three and all five of the others kept, the letter read, before there were eight more.
func _old_save() -> void:
	for d: Dictionary in Treasures.list(PID):
		Treasures.keep(str(d["id"]))
	for id: String in OLD:
		Treasures.keep(id)
	GameState.flags["treasures_set_ochre"] = true


func _reload() -> void:
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))


func test_an_old_save_keeps_its_count() -> void:
	var whole: Array = Treasures.others(PID)
	_was["catalogue"] = whole
	Treasures._others[PID] = whole.slice(0, 13)  # the old save used this catalogue
	_old_save()
	for again: int in 2:
		assert_eq(Treasures.others_tally(PID), Vector2i(5, 13))
		assert_eq(Museum.progress(Museum.exhibit("things_ochre")), Vector2i(5, 13), "the museum counts the same")
		assert_eq(Treasures.found_on(PID), Treasures.total_on(PID), "Sam's set stays whole")
		assert_true(Treasures.set_done(PID))
		assert_ne(Treasures.set_doc(PID), {}, "and his letter stays open")
		_reload()
	var found: int = int(GameState.stats.get("treasures_found", 0))
	for id: String in NEW:
		assert_true(Treasures.keep(id))
		assert_false(Treasures.keep(id), "%s counts once" % id)
		assert_eq(Treasures.planet_of(id), PID)
		assert_eq(str(Museum.exhibit(id).get("id", "")), "things_ochre", "%s stands with the others" % id)
	_reload()
	assert_eq(Treasures.others_tally(PID), Vector2i(13, 13))
	assert_eq(Treasures.total_on(PID), Treasures.list(PID).size(), "no step asks for more than before")
	assert_eq(int(GameState.stats["treasures_found"]), found + 8)
	Treasures._others[PID] = whole
	_reload()
	assert_eq(Treasures.others_tally(PID), Vector2i(13, 14))
	assert_eq(Museum.progress(Museum.exhibit(RETURN_ID)), Vector2i(13, 14))
	assert_true(Treasures.set_done(PID), "the original letter is still earned")


func test_an_old_save_gets_the_new_one_beside_what_it_has() -> void:
	# The worst case: the old find of Bench Cut lies just where the new one would go.
	var taken: Dictionary = (early["bench_shell"] as Dictionary).duplicate(true)
	GameState.flags["treasure_spots"] = {"peach_windmill": taken.duplicate(true)}
	_reload()
	var finds: Here = _lay(3)
	assert_almost_eq((_entry(finds, "peach_windmill")["node"] as Node3D).position.distance_to(_at(taken)), 0.0, 0.01, "the old one stays")
	assert_false(_entry(finds, "bench_shell").is_empty())
	_check_base(finds, GameState.flags["treasure_spots"])
	finds.free()
	# All that was there is kept: only the new one waits.
	_old_save()
	_reload()
	finds = _lay(3)
	assert_true(_entry(finds, "peach_windmill").is_empty(), "a kept find does not lie there again")
	assert_false(_entry(finds, "bench_shell").is_empty())
	finds.free()


## Nothing but clean ground left at the base: it still has a place, and shows at once.
func test_a_base_cleaned_long_ago_still_gets_its_new_one() -> void:
	var clean: PackedByteArray = globe.field.hex_clean.duplicate()
	globe.field.hex_clean.fill(1)
	var finds: Here = _lay(6)
	var e: Dictionary = _entry(finds, "pour_marbles")
	assert_false(e.is_empty())
	if not e.is_empty():
		assert_true((e["node"] as Node3D).visible, "in the open")
		assert_eq(TargetReach.for_field(globe.field).reach((e["node"] as Node3D).global_position), "")
	finds.free()
	globe.field.hex_clean = clean


# --- Picking them up ------------------------------------------------------------------------------------------

func test_each_is_picked_up_with_a_press_and_kept() -> void:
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
	await wait_seconds(Treasures.LIFT_S + 0.7)
	for id: String in NEW:
		assert_true(Treasures.is_found(id), "%s is kept" % id)
	assert_eq(Treasures.others_tally(PID), Vector2i(8, 14))
	for finds: Here in bases:
		finds.free()
	globe.field.hex_clean = clean


func test_the_line_waits_for_its_turn_and_is_said_once() -> void:
	var talk := Talk.new()
	talk.name = "Banter"
	world.add_child(talk)
	var finds := Here.new()
	finds.world = world
	world.add_child(finds)
	finds.set_process(false)
	talk.busy = 1
	finds._remark(Treasures.def("true_weight"))
	await wait_seconds(1.6)
	assert_eq(talk.said.size(), 1, "once somebody else is done")
	assert_eq(talk.said[0]["beats"], [{"juno": str(Treasures.def("true_weight")["juno"])}])
	talk.juno = false
	finds._remark(Treasures.def("lizard_dish"))
	finds._remark(Treasures.def("glass_boat"))
	finds._remark(Treasures.def("peach_windmill"))
	await wait_seconds(1.1)
	assert_eq(talk.said.size(), 2, "without Juno only Lumi has a thought, and the old finds have no line")
	assert_eq(talk.said[1]["beats"], [{"lumi": str(Treasures.def("glass_boat")["lumi"])}])
	finds.free()
	talk.free()


## Two finds lie at the depot now: the card's marker for "Find Sam's lunch tin" may only lead to Sam's.
func test_the_step_for_sams_things_leads_past_the_new_ones() -> void:
	var was: String = PlanetCfg.current
	PlanetCfg.current = PID
	assert_eq(PlanetSteps.planet(), PID)
	for d: Dictionary in Treasures.list(PID):
		assert_true(PlanetSteps.leads_to("treasures_found", d), str(d["id"]))
	for d: Dictionary in Treasures.others(PID):
		assert_false(PlanetSteps.leads_to("treasures_found", d), str(d["id"]))
	assert_true(PlanetSteps.leads_to("cds_found", {"id": "cd:x", "cd": "x"}))
	assert_false(PlanetSteps.leads_to("treasures_found", {"id": "cd:x", "cd": "x"}))
	PlanetCfg.current = was


func test_return_bolt_on_a_fully_clean_save() -> void:
	var d := Treasures.def(RETURN_ID)
	assert_eq(d.get("after_story"), true)
	assert_eq(d.get("reveal"), "clean")
	assert_eq(int(d["site"]), 1)
	assert_eq(d["kind"], "golden_bolt")
	assert_true(str(d["hint"]).to_lower().contains(HubPlan.hub_name(PID, 1).to_lower()))
	assert_eq(Treasures.planet_of(RETURN_ID), PID)
	assert_eq(Museum.exhibit(RETURN_ID)["id"], "things_ochre")
	var hall := Museum.size(PID)
	var slots := Museum.case_slots(Museum.THINGS, hall.x, hall.y, PID)
	assert_eq(slots.size(), 14)
	assert_eq(slots.back()["id"], RETURN_ID)
	for i: int in slots.size() - 1:
		assert_gt((slots[i]["at"] as Transform3D).origin.distance_to((slots.back()["at"] as Transform3D).origin), 0.25)
	assert_gt((slots.back()["room"] as Vector3).x, 0.0)

	# The previous layout includes the cushion and any disc already assigned here.
	var whole: Array = Treasures.others(PID)
	_was["catalogue"] = whole
	Treasures._others[PID] = whole.slice(0, 13)
	_lay(1).free()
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
	assert_has(old, "seat_cushion")
	_was["clean"] = globe.field.hex_clean.duplicate()
	_was["pilot"] = world.patch.global_position
	globe.field.hex_clean.fill(1)
	world.objectives = autofree(Objectives.new())
	world.objectives.world = world
	world.objectives.chain = [{"id": "ochre_exit"}]
	world.objectives.step = 1
	var finds := _lay(1)
	assert_eq(Treasures.others_tally(PID), Vector2i(13, 14))
	for id: String in old:
		assert_eq_deep(GameState.flags["treasure_spots"][id], old[id])
	var e := _entry(finds, RETURN_ID)
	assert_false(e.is_empty())
	if not e.is_empty():
		var n: Node3D = e["node"]
		var at := n.global_position
		for prior: String in old:
			assert_gt(n.position.distance_to(_at(old[prior])), 4.9, "clear of " + prior)
		assert_true(n.has_meta("made"))
		assert_true(n.visible)
		var reach := TargetReach.for_field(globe.field)
		assert_eq(reach.reach(at), "")
		assert_true(_way_home(reach, finds, Vector2(n.position.x, n.position.z)))
		assert_almost_eq(at.distance_to(globe.terrain.ground(at.normalized())), 0.0, 0.05)
		var talk := Talk.new()
		talk.name = "Banter"
		world.add_child(talk)
		world.patch.global_position = at
		assert_true(world.interactables.prompt(at).contains(tr(str(d["name"]))))
		assert_true(world.interactables.try_use(at))
		assert_true(await wait_until(func() -> bool: return not talk.said.is_empty(), 3.0))
		assert_eq_deep(talk.said, [{"id": "treasure_" + RETURN_ID, "beats": [{"lumi": str(d["lumi"])}]}])
		talk.free()
	finds.free()
	_reload()
	assert_true(Treasures.is_found(RETURN_ID))
	assert_false(Treasures.keep(RETURN_ID))
	assert_eq(Treasures.others_tally(PID), Vector2i(14, 14))
	assert_eq(Museum.progress(Museum.exhibit(RETURN_ID)), Vector2i(14, 14))
	assert_eq(Treasures.found_on(PID), 3)
	assert_true(Homeward.restored(Homeward.planet_index(PID)))
	assert_true(GameState.flags["museum_complete"] and GameState.flags["museum_" + PID])
	finds = _lay(1)
	assert_true(_entry(finds, RETURN_ID).is_empty(), "the bolt is in the collection now")
	finds.free()

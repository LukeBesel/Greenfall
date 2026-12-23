extends GutTest
## What the robots turn up while they clean (story/crew_finds.gd): the order, how many may wait, where
## they are laid, that they're kept once and stay put after a reload, and the data of every planet.

class World extends Node3D:
	var patch: Node3D
	var field: SphereField
	var interactables: Interactables

const PID: String = "verdance"
const DATA: Array = [{"id": "t_one", "kind": "tin_rocket", "name": "One", "note": "First.", "hint": "Hm.", "reveal": "crew", "at": 0.2},
	{"id": "t_two", "kind": "tin_rocket", "name": "Two", "note": "Second.", "hint": "Hm.", "reveal": "crew", "at": 0.3},
	{"id": "t_three", "kind": "tin_rocket", "name": "Three", "note": "Third.", "hint": "Hm.", "reveal": "crew", "at": 0.4}]

var _was: Dictionary


func before_each() -> void:
	_was = GameState.flags.duplicate(true)
	GameState.flags.erase("treasures")
	GameState.flags.erase("treasure_spots")
	Treasures._crew[PID] = DATA


func after_each() -> void:
	GameState.flags = _was
	Treasures._crew.erase(PID)


func test_one_after_the_other_and_never_a_heap() -> void:
	assert_eq(CrewFinds.next_due(PID, 0.19), {}, "nothing before its share")
	assert_eq(CrewFinds.next_due(PID, 0.9)["id"], "t_one", "an old save starts with the first")
	GameState.flags["treasure_spots"] = {"t_one": {}}
	assert_eq(CrewFinds.next_due(PID, 0.9)["id"], "t_two")
	GameState.flags["treasure_spots"]["t_two"] = {}
	assert_eq(CrewFinds.next_due(PID, 0.9), {}, "two wait already")
	Treasures.keep("t_one")
	assert_eq(CrewFinds.next_due(PID, 0.9)["id"], "t_three", "room again")


func test_they_count_for_no_set() -> void:
	var total: int = Treasures.total_on(PID)
	assert_true(Treasures.keep("t_one"))
	assert_eq(Treasures.found_on(PID), 0)
	assert_eq(Treasures.total_on(PID), total)
	assert_eq(Treasures.crew_tally(PID), Vector2i(1, 3))
	assert_eq(Treasures.planet_of("t_one"), PID)


func _world(near: SphereField) -> World:
	var w := World.new()
	add_child_autofree(w)
	w.field = near
	w.patch = Node3D.new()
	w.add_child(w.patch)
	w.interactables = Interactables.new()
	w.add_child(w.interactables)
	return w


func _finds(w: World, pad: Dictionary) -> CrewFinds:
	var finds := CrewFinds.new()
	finds.world = w
	add_child_autofree(finds)
	finds.global_transform = w.field.terrain.site_transform(pad)
	finds.frame_cells = w.field.grid.cells_around(int(pad["cell"]), 6)
	finds.setup()
	return finds


func test_uncovered_kept_and_the_same_after_a_reload() -> void:
	var grid := SphereGrid.for_freq(64)
	var terrain := SphereTerrain.new(grid, 7)
	var pad: Dictionary = terrain.reserve_site(0, 60.0)
	var f := SphereField.new(grid, terrain, SphereCells.new(grid.cell_count()))
	var w: World = _world(f)
	w.patch.global_position = terrain.ground(grid.centers[int(pad["cell"])])
	var finds: CrewFinds = _finds(w, pad)
	assert_eq(finds.placed.size(), 0)
	for c: int in finds.frame_cells:
		f.force_clean(c)
	var cells: PackedInt32Array = finds._near_cells(finds.frame_cells)
	assert_gt(cells.size(), 0, "clean ground near Lumi")
	assert_lt(CrewFinds.REACH_M, HubFrame.WAKE_M, "a find wakes with its base before Lumi is there")
	for c: int in cells:
		assert_lt(finds.to_local(f.hex_center(c)).length(), CrewFinds.REACH_M)
	assert_true(finds.uncover(DATA[0], cells), "a place is found")
	assert_eq(finds.placed.size(), 1)
	var at: Vector3 = (finds.placed[0]["node"] as Node3D).global_position
	assert_between(at.distance_to(w.patch.global_position), 10.0, 150.0)
	assert_not_null((finds.placed[0]["node"] as Node3D).get_node_or_null("Flag"), "with its flag")
	# A reload: the same place, still waiting.
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var again: CrewFinds = _finds(w, pad)
	assert_eq(again.placed.size(), 1)
	assert_almost_eq((again.placed[0]["node"] as Node3D).global_position.distance_to(at), 0.0, 0.05)
	again._kept(again.placed[0])
	assert_true(Treasures.is_found("t_one"))
	assert_eq(again.placed.size(), 0)
	assert_eq(_finds(w, pad).placed.size(), 0, "a kept find does not lie there again")
	assert_eq(TreasureShelf.site_of(DATA[0]), again.hub_index, "the shelf names the base it lay near")
	assert_eq(TreasureShelf.base_label(PID, TreasureShelf.site_of(DATA[1])), "", "and none for one still out there")


func test_every_planets_data_is_whole() -> void:
	Treasures._crew.erase(PID)
	var seen: Dictionary = {}
	for pid: String in PlanetCfg.ids(true):
		var last: float = 0.0
		for d: Dictionary in Treasures.crew(pid):
			for key: String in ["id", "kind", "name", "note", "hint"]:
				assert_ne(str(d.get(key, "")), "", "%s has a %s" % [d.get("id"), key])
			assert_false(seen.has(d["id"]), "%s is used once" % d["id"])
			seen[d["id"]] = true
			assert_eq(str(d.get("reveal")), "crew")
			assert_gt(float(d["at"]), last, "shares rise")
			last = float(d["at"])
			assert_not_null(TreasureProps._crew_props(str(d["kind"])), "%s has a model" % d["id"])
		assert_lt(last, 0.985, "%s: the last one comes before the end" % pid)

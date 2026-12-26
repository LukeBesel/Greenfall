extends GutTest
## The live director and street furniture for placements, no planet save.
const Seat := preload("res://planet/planets/verdance/marks/seat_garden.gd")
const DIR := "res://planet/planets/verdance/marks/"


class World extends Node3D:
	var orbit: SliceOrbit
	var interactables: Interactables


var _keep: Array


func before_each() -> void:
	_keep = [GameState.flags, Settings.quality, Settings.reduced_motion, HubPlan.active_planet]
	GameState.flags = {}
	HubPlan.active_planet = "verdance"


func after_each() -> void:
	GameState.flags = _keep[0]
	Settings.quality = _keep[1]
	Settings.reduced_motion = _keep[2]
	HubPlan.active_planet = _keep[3]


func test_exact_story_targets_return_steps_and_tool_ceilings() -> void:
	var goals := Economy.read_json("res://data/goals.json")
	var expected: Array[int] = []
	for goal: Dictionary in goals["goals"]:
		if goal["type"] == "planet_pct":
			expected.append(roundi(100.0 * float(goal["target"])))
	for pct: int in range(20, 101, 5):
		expected.append(pct)
	for gate: Array in Homeward.planet_def(0)["needs_tech"]:
		var pct := roundi(100.0 * float(gate[1]))
		if pct not in expected:
			expected.append(pct)
	expected.sort()
	var actual: Array[int] = []
	var stops := {}
	var scripts: Array = PlanetFiles.read("verdance", "preload.json")["scripts"]
	for row: Dictionary in PlanetFiles.read("verdance", "marks.json")["marks"]:
		var site := int(row["site"])
		assert_false(HubPlan.entry("verdance", site).is_empty())
		assert_eq(int(row["slot"]), int(stops.get(site, 0)), "one new place at this bench")
		stops[site] = int(row["slot"]) + 1
		assert_lt(int(row["slot"]), Seat.LANES.size())
		assert_has(FloraKit.FLOWERS, "flower_" + str(row["flower"]))
		assert_has(scripts, "marks/%s.gd" % row["id"])
		actual.append(roundi(float(row["pct"]) * 100.0))
	assert_eq_deep(actual, expected)
	assert_eq(stops.size(), HubPlan.entries("verdance").size())


## Build the real 10 towns sequentially so only one town is resident. The
## chosen fixture must belong to the street, not a guessed coordinate.
func test_every_authored_town_has_a_seat_and_keeps_it_after_an_upgrade() -> void:
	var spec := GlobeSpec.of("verdance")
	for hub: Dictionary in HubPlan.entries("verdance"):
		var site := int(hub["site"])
		var p := SitePrefab.new()
		p.start_yard = site == 0
		p.planet_id = "verdance"
		p.site_id = SiteBuilders.site_for_hub("verdance", site)
		p.position = Vector3.UP * 2400.0
		add_child(p)
		var args := {"hub_index": site, "name": hub["name"], "seed": int(spec.get("seed", 4471))}
		assert_true(SiteBuilders.configure(p, args))
		await p.build()
		var town := p.content.get_child(0) as VerdanceSite
		assert_not_null(town)
		if town and town.furniture:
			var chosen := Seat.stop(town.furniture)
			assert_false(chosen.is_empty(), hub["name"])
			if not chosen.is_empty():
				assert_has(town.furniture.benches, chosen["xf"], hub["name"])
				town.set_level(5)
				assert_eq_deep(Seat.stop(town.furniture), chosen)
		else:
			fail_test("No street at %s" % hub["name"])
		p.free()


func test_a_missing_seat_slat_leaves_a_sound_back_before_resorting_to_the_rail() -> void:
	var street: StreetFurniture = autofree(StreetFurniture.new())
	assert_true(Seat.stop(street).is_empty())
	var frame := Transform3D(Basis(Vector3.UP, 0.43), Vector3(6, 2, -8))
	street.lights.append({"xf": frame})
	assert_true(Seat.stop(street)["rail"])
	street._missing["wood"] = [{"xf": frame.translated_local(Vector3(0, 0.45, -0.02))}]
	var seat := Seat.stop(street)
	assert_false(seat["rail"])
	assert_true((seat["xf"] as Transform3D).is_equal_approx(frame))


## A small streamed yard per stop. A sloping frame catches additions in
## world axes instead of the street's own axes. With the scene clock off we
## can finish each actual animation without spending a minute waiting.
func _director() -> CleanMarks:
	var world: World = add_child_autofree(World.new())
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	world.orbit = autofree(SliceOrbit.new())
	var towns := OrbitSites.new()
	world.orbit.sites = towns
	world.orbit.add_child(towns)
	var sm := SiteManager.new()
	towns.sm = sm
	towns.add_child(sm)
	for site: int in HubPlan.entries("verdance").size():
		var p := SitePrefab.new()
		p.transform = Transform3D(Basis(Vector3.FORWARD, 0.18 * site), Vector3(0, 2400, 30 * site))
		world.add_child(p)
		p.content = Node3D.new()
		p.add_child(p.content)
		var town := VerdanceSite.new()
		p.content.add_child(town)
		town.furniture = StreetFurniture.new()
		town.add_child(town.furniture)
		for x: float in [37.0, 16.0]:
			town.furniture.benches.append(Transform3D(Basis(Vector3.UP, 0.73), Vector3(x, 0, 2)))
		p.is_built = true
		sm.sites.append({"transform": p.global_transform})
		sm.prefabs.append(p)
	var d := CleanMarks.new()
	d.world = world
	world.add_child(d)
	d.setup("verdance", PlanetFiles.read("verdance", "marks.json"), DIR)
	d.set_process(false)
	return d


func _all(low: bool) -> void:
	Settings.quality = Settings.Quality.LOW if low else Settings.Quality.HIGH
	Settings.reduced_motion = low
	var d := _director()
	assert_eq(d.marks.size(), 22)
	d.note_share(0.0)
	d.clock = CleanMarks.SETTLE_S + 1.0
	var seats := {}
	for id: String in d.marks:
		var m := d.marks[id] as Seat
		assert_not_null(m, id)
		if not m:
			continue
		assert_false(d.reached(id))
		d.note_share(m.pct)
		assert_true(d.reached(id))
		assert_true(d.can_stand(m))
		d._start(m)
		assert_true(m.standing and m._found, id)
		if not low:
			assert_not_null(m._rise)
			m._rise.custom_step(0.2)
			assert_between(m._rack.scale.x, 0.025, 0.99)
			m._rise.custom_step(4.0)
		else:
			assert_null(m._rise)
		assert_true(d._play_over)
		d._line_said = true
		d._play_on(0.0)
		assert_eq(d.playing_id, "")
		assert_true(m._rack.scale.is_equal_approx(Vector3.ONE))
		assert_true(m._heads.scale.is_equal_approx(Vector3.ONE))
		assert_eq(m._heads.multimesh.instance_count, 3 if low else 6)
		assert_not_null(m._heads.multimesh.mesh)
		assert_false(m.ticket().is_empty())
		var paper := m._tag.get_node("Stock") as MeshInstance3D
		assert_true(paper.mesh.surface_get_material(0) is StandardMaterial3D, "matte ticket stock")
		assert_eq(m.find_children("*", "CollisionObject3D", true, false).size(), 0)
		assert_lt(m.stand_point().distance_to(m.site_xf() * Vector3(16, 0, 2)), 0.002)
		var pos := m._rack.global_position
		for prior: Vector3 in seats.get(m.site(), []):
			assert_gt(pos.distance_to(prior), 0.49, "the pots do not share a mount")
		if not seats.has(m.site()):
			seats[m.site()] = []
		seats[m.site()].append(pos)
	var use := d.world.get("interactables") as Interactables
	assert_eq(use._items.size(), 10, "one prompt per bench")
	assert_eq(seats.size(), 10)


func test_all_marks_grow_in_the_tilted_frame() -> void:
	_all(false)


func test_all_marks_have_the_finished_pose_on_low_with_reduced_motion() -> void:
	_all(true)


func test_the_stop_remembers_the_next_ticket_after_rebuilding_from_json() -> void:
	Settings.reduced_motion = true
	var d := _director()
	d.note_share(1.0)
	var ids := ["vg_yard_kettle", "vg_yard_teacup", "vg_yard_place"]
	for id: String in ids:
		d._stand(d.marks[id])
	var first := d.marks[ids[0]] as Seat
	first._read()
	assert_eq(first.state()["last"], ids[2])
	var wire := JSON.stringify(GameState.flags)
	for id: String in ids:
		d._take_down(id)
	await get_tree().process_frame
	var use := d.world.get("interactables") as Interactables
	assert_true(use._items.is_empty())
	GameState.flags = JSON.parse_string(wire)
	for id: String in ids:
		d._stand(d.marks[id])
	assert_eq(use._items.size(), 1)
	first = d.marks[ids[0]] as Seat
	for i: int in [1, 0, 2]:
		first._read()
		assert_eq(first.state()["last"], ids[i])

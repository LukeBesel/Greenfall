extends GutTest
## [bellford] The Wend through the start city (planet/bellford/bellford_river.gd, data/bellford.json):
## a river past the pad town, the pad on the west bank, a straight stretch for the bridge, a span
## that covers the water, and the same river on every build (a load carves it again).
## The bridge broken, repaired and crossed with real keys: tools/walk_bellford.gd.

var _p: PlanetData
var _sea: float
var _g: Dictionary


func _survey() -> PlanetData:
	var grid := SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M)
	var lv: int = SphereGrid.level_of_freq(GlobeSpec.VERDANCE_FREQ)
	var p: PlanetData = PlanetData.new(4471, lv, GlobeSpec.HEX_M) if lv >= 0 else PlanetData.new(4471, 0, GlobeSpec.HEX_M, GeoSphere.from_grid(grid))
	p.generate()
	return p


func before_all() -> void:
	_p = _survey()
	var se: PackedFloat32Array = _p.elevation.duplicate()
	se.sort()
	_sea = se[int(se.size() * 0.25)]
	JourneyGround.dry_home(_p, _p.hubs[0], _sea)
	_g = BellfordRiver.carve(_p, _p.hubs[0], _sea, Array(_p.hubs.slice(1)))


func test_site_metres_round_trip() -> void:
	for q: Vector2 in [Vector2(0, 0), Vector2(120, -40), Vector2(-300, 250), Vector2(600, 10)]:
		var back: Vector2 = BellfordRiver.to_site(_g, BellfordRiver.to_dir(_g, q))
		assert_almost_eq(back.x, q.x, 0.05)
		assert_almost_eq(back.y, q.y, 0.05)


func test_the_river_runs_past_the_pad_town() -> void:
	assert_gt(int(_g.get("cells", 0)), 120, "river hexes cut")
	assert_gt(float(_g["t1"]) - float(_g["t0"]), 800.0, "at least 800 m of river")
	var home: Vector3 = _p.grid.centers[_p.hubs[0]]
	for c: int in _p.cells_within(_p.hubs[0], 17):
		if _p.grid.centers[c].angle_to(home) * _p.radius_m < 150.0:
			assert_ne(_p.state[c], PlanetData.State.WATER, "the Wend leaves the landing streets dry")
	assert_true(BellfordRiver.west(_g, Vector2.ZERO), "the pad is on the west bank")


func test_straight_at_the_bridge() -> void:
	var d: float = float(_g["D"])
	for t: float in [-30.0, 0.0, 30.0]:
		assert_almost_eq(BellfordRiver.mid_n(_g, t), d, 0.5, "straight round the bridge at t=%.0f" % t)


func test_the_last_block_updates_the_crossing_before_the_next_poll() -> void:
	var previous := Bellford.inst
	var flags := GameState.flags
	GameState.flags = {}
	var town: Bellford = autofree(Bellford.new())
	Bellford.inst = town
	town.so = autofree(SliceOrbit.new())
	town.so.globe = autofree(OrbitPlanet.new())
	town.so.globe.shore_v = 5
	town.bridge = autofree(BellfordBridge.new())
	town._registered = true
	var cells := SphereCells.new(150)
	town.so.globe.cells = cells
	town.west_cells = PackedInt32Array(range(100))
	town.east_cells = PackedInt32Array(range(100, 150))
	town._measure()
	assert_eq(town.crossing_task().id, "wend_approach")
	cells.set_junk(0, 0.06)
	town._process(0.016)
	assert_eq(town.totals.west.x, 0)
	assert_gt(town._t, 0.0, "an ordinary scoop does not trigger a full count")
	cells.set_junk(0, 0.05)
	town._process(0.016)
	assert_eq(town.crossing_task().id, "wend_repair")
	assert_false(Bellford.bridge_fixed(), "the repair still needs input")
	GameState.flags[Bellford.FLAG_FIXED] = true
	assert_eq(town.crossing_task().id, "wend_east")
	cells.set_junk(101, 0.0)
	town._process(0.016)
	assert_eq(town.crossing_task().id, "wend_west")
	assert_eq(town.crossing_task().have, 1)
	cells.set_junk(1, 0.0)
	town._process(0.016)
	assert_true(GameState.flags.get(Bellford.FLAG_BANKS, false))
	assert_true(town.crossing_task().is_empty())
	Bellford.inst = previous
	GameState.flags = flags


func test_the_last_part_moves_both_goals_and_the_marker_to_the_controls() -> void:
	var previous := Bellford.inst
	var flags := GameState.flags
	var wallet := GameState.currencies
	GameState.flags = {}
	GameState.currencies = wallet.duplicate()
	var town: Bellford = autofree(Bellford.new())
	Bellford.inst = town
	town.geo = _g
	town.so = autofree(SliceOrbit.new())
	town.so.globe = autofree(OrbitPlanet.new())
	town.so.globe.shore_v = 5
	town.west_cells = PackedInt32Array([1])
	town.east_cells = PackedInt32Array([2])
	town.shares.west = town.west_needed()
	town.bridge = autofree(BellfordBridge.new())
	town.bridge.repair_anchor = Node3D.new()
	add_child_autofree(town.bridge.repair_anchor)
	var home: Vector3 = _g.c0 * float(_g.R)
	town.bridge.repair_anchor.position = home + Vector3.RIGHT * 10
	var price := float(town.cost().parts)
	GameState.currencies.parts = BigNum.from_float(price - 1)
	var saving := town.crossing_task()
	assert_eq(saving.id, "wend_repair")
	assert_eq(Objectives.texts(saving)[1], tr("Find Parts in trash on the west bank."))
	assert_eq(town.crossing_target(saving, home).to, "hex")
	GameState.currencies.parts = BigNum.from_float(price)
	var ready := town.crossing_task()
	assert_eq(ready.id, saving.id, "funding does not advance the journey")
	assert_eq(Objectives.texts(ready)[1], Objectives.glyphs(tr("Use {interact} at the west end of the bridge.")))
	assert_eq(town.crossing_target(ready, home).pos, town.bridge.repair_anchor.global_position)
	Bellford.inst = previous
	GameState.flags = flags
	GameState.currencies = wallet


class RepairYard extends Node3D:
	var orbit: SliceOrbit
	var interactables: Interactables
	var field = null

	func try_interact(p: Patch) -> void:
		orbit.try_interact(p)

	func interact_prompt(p: Patch) -> String:
		return orbit.interact_prompt(p)


class RepairBridge extends BellfordBridge:
	func set_fixed(on: bool, _animate: bool) -> void:
		fixed = on  # omit the mesh rebuild


func test_repair_controls_and_bale_share_one_press(scenario: String = use_parameters([
		"carried", "loose", "unfunded", "dirty", "rim", "nearer"])) -> void:
	var previous := Bellford.inst
	var flags := GameState.flags
	var wallet := GameState.currencies
	var stats := GameState.stats
	GameState.flags = {}
	GameState.currencies = wallet.duplicate()
	GameState.stats = {}
	var yard := RepairYard.new()
	add_child_autofree(yard)
	yard.interactables = Interactables.new()
	yard.add_child(yard.interactables)
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.w = yard
	var town: Bellford = autofree(Bellford.new())
	Bellford.inst = town
	town.so = yard.orbit
	town.so.globe = autofree(OrbitPlanet.new())
	town.so.globe.shore_v = 5
	town.so.globe.cells = SphereCells.new(2)
	town.west_cells = PackedInt32Array([0])
	town.east_cells = PackedInt32Array([1])
	if scenario != "dirty":
		town.so.globe.cells.set_junk(0, 0.0)
	town._measure()
	town.bridge = autofree(RepairBridge.new())
	var anchor := Node3D.new()
	yard.add_child(anchor)
	anchor.position = Vector3.RIGHT * (1.7 if scenario == "rim" else 0.5)
	town.bridge.repair_anchor = anchor
	town._register()
	if scenario == "nearer":
		yard.interactables.register(yard, 1.0, "Other controls", func() -> void: pass)
	var balance := float(town.cost().parts) - (1.0 if scenario == "unfunded" else 0.0)
	GameState.currencies.parts = BigNum.from_float(balance)
	var controls := FeelProbe.FeelInput.new()
	var p := Patch.new()
	p.world = yard
	p.input = controls
	yard.add_child(p)
	p.set_physics_process(false)
	var bale := JunkCube.create(BigNum.from_float(20.0), {})
	yard.add_child(bale)
	bale.position = Vector3.FORWARD * 1.25
	if scenario == "carried":
		p.pick_up(bale)
	var repair := scenario in ["carried", "loose"]
	p._update_hints(0.01)
	assert_eq(p.prompt, town.prompt(true) if repair else "pick_up")
	assert_eq(p.prompt_bill, town.cost() if repair else {})
	assert_eq(p.pickup_target(), null if repair else bale)
	assert_false(Bellford.bridge_fixed(), "looking at the controls cannot spend Parts")
	controls.interact = true
	p._handle_interact()
	assert_eq(Bellford.bridge_fixed(), repair)
	assert_eq(GameState.get_currency("parts").to_float(), 0.0 if repair else balance)
	assert_eq(p.carried.has(bale), scenario != "loose")
	if scenario == "loose":
		assert_same(p.pickup_target(), bale, "the repaired bridge releases the button")
	Bellford.inst = previous
	GameState.flags = flags
	GameState.currencies = wallet
	GameState.stats = stats


func test_the_span_covers_the_water() -> void:
	var br: Dictionary = _g["bridge"]
	assert_lt(float(br["a"]), float(br["water_a"]))
	assert_gt(float(br["b"]), float(br["water_b"]))
	assert_lt(float(br["b"]) - float(br["a"]), 90.0, "a short town bridge")
	var hint: int = _p.hubs[0]
	for n: float in [float(br["a"]) - 1.0, float(br["b"]) + 1.0]:
		var c: int = _p.grid.nearest_from(BellfordRiver.to_dir(_g, (_g["N"] as Vector2) * n), hint)
		assert_ne(_p.state[c], PlanetData.State.WATER, "both ends stand on land")


func test_both_bank_surfaces_follow_the_real_span_and_repaint_in_place() -> void:
	var globe := OrbitPlanet.new()
	autofree(globe)
	globe.terrain = SphereTerrain.new(SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ, GlobeSpec.HEX_M))
	globe.streamer = SphereStreamer.new()
	globe.add_child(globe.streamer)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://planet/sphere/sphere_ground.gdshader")
	globe.streamer.material = mat
	var bridge := BellfordBridge.new()
	add_child_autofree(bridge)
	bridge.setup(globe, _g, false)
	var mid: Vector4 = mat.get_shader_parameter("wend_center")
	var axis: Vector4 = mat.get_shader_parameter("wend_axis")
	var side: Vector4 = mat.get_shader_parameter("wend_side")
	var bay: Vector4 = mat.get_shader_parameter("wend_bay")
	assert_almost_eq(mid.w * 2.0, bridge.length, 0.001)
	assert_almost_eq(side.w * 2.0, bridge.width, 0.001)
	assert_eq(axis.w, BellfordBridge.APPROACH_M)
	var origin := Vector3(mid.x, mid.y, mid.z)
	var x := Vector3(axis.x, axis.y, axis.z)
	var z := Vector3(side.x, side.y, side.z)
	for shore: String in ["a", "b"]:
		var normal: Vector2 = _g["N"]
		var dir := BellfordRiver.to_dir(_g, normal * float(_g["bridge"][shore]))
		var offset := globe.terrain.ground(dir) - origin
		assert_almost_eq(offset.dot(x), -mid.w if shore == "a" else mid.w, 0.002)
		assert_almost_eq(offset.dot(z), 0.0, 0.002)
	var ctrl := bridge.repair_anchor.global_position - origin
	assert_lt(absf(ctrl.dot(x) + mid.w - bay.x), bay.z)
	assert_lt(absf(ctrl.dot(z) - bay.y), bay.w)
	assert_false(mat.get_shader_parameter("wend_fixed"))
	bridge.set_fixed(true, false)
	assert_true(mat.get_shader_parameter("wend_fixed"))
	assert_eq(mat.get_shader_parameter("wend_center"), mid)
	assert_eq(mat.get_shader_parameter("wend_bay"), bay)
	assert_false(bridge.on_deck(bridge.to_global(Vector3(-3, 0, 0))), "the approach remains terrain")
	assert_false(bridge.on_deck(bridge.to_global(Vector3(bridge.length + 3.0, 0, 0))))
	await get_tree().process_frame


func test_the_same_river_every_build() -> void:
	var p2: PlanetData = _survey()
	JourneyGround.dry_home(p2, p2.hubs[0], _sea)
	var g2: Dictionary = BellfordRiver.carve(p2, p2.hubs[0], _sea, Array(p2.hubs.slice(1)))
	assert_eq(int(g2["cells"]), int(_g["cells"]))
	assert_eq(g2["N"], _g["N"])
	for i: int in p2.cell_count():
		if p2.state[i] != _p.state[i]:
			fail_test("cell %d differs between two builds" % i)
			return
	pass_test("identical")


func test_east_town_is_across_the_river() -> void:
	var core: Vector2 = BellfordRiver.east_core(_g)
	assert_false(BellfordRiver.west(_g, core))
	assert_true(BellfordRiver.in_east_town(_g, core))
	assert_false(BellfordRiver.in_east_town(_g, Vector2.ZERO), "the pad town is not the east town")


func test_new_west_route_and_legacy_repair_thresholds() -> void:
	var saved := GameState.flags
	var old := Bellford.inst
	GameState.flags = {"wend_local_route": true}
	var town: Bellford = autofree(Bellford.new())
	Bellford.inst = town
	town.so = autofree(SliceOrbit.new())
	town.so.globe = autofree(OrbitPlanet.new())
	town.so.globe.shore_v = 5
	town.bridge = autofree(BellfordBridge.new())
	town.west_cells = PackedInt32Array(range(1599))
	town.east_cells = PackedInt32Array([1599])
	var starter := (Economy.read_json("res://data/bellford.json")["starter"] as Dictionary)
	var goal := int(starter["west_blocks"])
	for count in [10, 24, 25, goal - 1, goal, 100]:
		town.totals.west = Vector2i(count, 1599)
		town.shares.west = float(count) / 1599
		var task := town.crossing_task()
		if count < goal:
			assert_eq(task.id, "wend_approach")
			assert_eq(task.need, goal)
			assert_eq(task.stage, int(starter["west_stage"]))
			assert_false(town._can_repair())
			assert_string_contains(town.prompt(true), "/ %d" % goal)
		else:
			assert_eq(task.id, "wend_repair", "a save made when 100 blocks were asked can cross too")
	town.totals.west = Vector2i(ceili(goal / 2.0) - 1, 1599)
	var cubes := GameState.get_currency("cubes").to_float()
	town._halfway()
	assert_eq(GameState.get_currency("cubes").to_float(), cubes, "not yet halfway")
	town.totals.west.x += 1
	town._halfway()
	town._halfway()
	assert_eq(GameState.get_currency("cubes").to_float(), cubes + float(starter["west_half"]["cubes"]), "the find comes once")
	town.totals.west = Vector2i(10, 50)
	assert_eq(town.west_needed(), 0.2)
	GameState.flags = {}
	town.totals.west = Vector2i(16, 1599)
	town.shares.west = 16.0 / 1599
	assert_eq(town.crossing_task().id, "wend_repair")
	GameState.flags = saved
	Bellford.inst = old

func test_bank_segments_keep_partial_blocks_and_a_short_last_group() -> void:
	var card := ObjectiveCard.new()
	add_child_autofree(card)
	for count in [0, 9, 10, 21, 22]:
		card._bank_slots = 22
		card._bank_done = count
		card._bank_work = 0.5
		card._bank_segments(10)
		assert_eq(card._bank_slots, 3)
		assert_eq(card._bank_done, 3 if count == 22 else floori(count / 10.0))
		assert_almost_eq(card._bank_work, float({0: 0.05, 9: 0.95, 10: 0.05, 21: 0.75, 22: 0.0}[count]), 0.0001)


func test_player_and_home_compass_take_the_crossing_in_both_directions() -> void:
	var previous := Bellford.inst
	var flags := GameState.flags
	GameState.flags = {}
	var town: Bellford = autofree(Bellford.new())
	Bellford.inst = town
	town.geo = _g
	town.so = autofree(SliceOrbit.new())
	town.so.globe = autofree(OrbitPlanet.new())
	town.so.globe.shore_v = 5
	town.bridge = BellfordBridge.new()
	add_child_autofree(town.bridge)
	town.bridge.repair_anchor = Node3D.new()
	town.bridge.add_child(town.bridge.repair_anchor)
	var normal: Vector2 = _g.N
	var across: Vector2 = _g.T
	var r := float(_g.R)
	var span: Dictionary = _g.bridge
	var home: Vector3 = _g.c0 * r
	var east := BellfordRiver.to_dir(_g,normal*(float(span.b)+22)+across*32)*r
	var panel := BellfordRiver.to_dir(_g,normal*(float(span.a)-5))*r
	town.bridge.repair_anchor.position = panel
	Waypoint.set_personal(east)
	assert_eq(Waypoint.compass_turn(home,east),panel)
	assert_eq(Waypoint.personal_point(),east)
	assert_eq(Waypoint.compass_turn(panel,home),home)
	var far := BellfordRiver.to_dir(_g,normal*1200)*r
	assert_eq(Waypoint.compass_turn(home,far),far)
	GameState.flags[Bellford.FLAG_FIXED] = true
	var out := BellfordRiver.to_site(_g,Waypoint.compass_turn(home,east))
	var back := BellfordRiver.to_site(_g,Waypoint.compass_turn(east,home))
	assert_lt(out.distance_to(normal*(float(span.a)-3)),0.1)
	assert_lt(back.distance_to(normal*(float(span.b)+3)),0.1)
	assert_eq(Waypoint.personal_point(),east)
	assert_true(town._bank_path.is_empty())
	Bellford.inst = previous
	GameState.flags = flags

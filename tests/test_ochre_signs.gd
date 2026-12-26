extends GutTest
## The miners' painted signs (planet/planets/ochre/ochre_signs.gd): where the row stands, also on the
## real Ochre; that every sign and the tap can be reached and used once; that it all comes back
## from a save; that nothing stays behind when Lumi goes.

class World extends Node3D:
	var interactables: Interactables


static var land: OchreHinter
static var home: Node3D
var world: World
var lumi: Node3D
var signs: OchreSigns
var _old: Dictionary


func before_all() -> void:
	home = Node3D.new()
	add_child(home)
	var grid := SphereGrid.for_freq(40, 20.0)
	var terrain := SphereTerrain.new(grid)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	var step: float = 1000.0 / terrain.R
	var hubs: Array[Vector3] = [Vector3.UP, Vector3(sin(step), cos(step), 0), Vector3(0, cos(step), sin(step))]
	land = OchreHinter.new()
	home.add_child(land)
	land.setup(grid, terrain, cells, hubs, 4471, null)
	land._finish_plan()
	land.set_process(false)


func after_all() -> void:
	home.free()
	land = null


func before_each() -> void:
	_old = {"flags": GameState.flags, "stats": GameState.stats, "currencies": GameState.currencies, "log": GameState._income_log}
	GameState.flags = {}
	GameState.stats = GameState.stats.duplicate(true)
	GameState.currencies = GameState.currencies.duplicate(true)
	var log_: Array[Vector2] = []
	GameState._income_log = log_
	land.cells.state.fill(1)
	land.cells.junk.fill(0.0)
	world = World.new()
	add_child_autofree(world)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	lumi = Node3D.new()
	world.add_child(lumi)
	signs = _new()


func after_each() -> void:
	GameState.flags = _old["flags"]
	GameState.stats = _old["stats"]
	GameState.currencies = _old["currencies"]
	GameState._income_log = _old["log"]


func _new() -> OchreSigns:
	var s := OchreSigns.new()
	s.setup(land, world)
	s.set_process(false)
	world.add_child(s)
	s.plan()
	return s


## Lumi walks up to sign or tap `i`; all of the row that is near is put up.
func _go(i: int) -> void:
	lumi.global_position = signs.places[i] * Vector3(0.3, 0, 1.6)
	for n: int in signs.places.size():
		signs.tend(lumi.global_position)


func _press() -> bool:
	return world.interactables.prompt(lumi.global_position) != "" and world.interactables.try_use(lumi.global_position)


func _bury(i: int) -> void:
	land.cells.state[signs._cell(i)] = 0
	land.cells.junk[signs._cell(i)] = 1.0


## What a row must be on any planet: in order along one road, readable for one who comes from the base,
## off the road, clear of all that stands there, and the tap behind the fourth sign.
func _check_row(on: OchreHinter, places: Array[Transform3D]) -> void:
	assert_eq(places.size(), OchreSigns.N + 1)
	if places.size() != OchreSigns.N + 1:
		return
	var r: float = on.terrain.R
	var out_m: float = 0.0
	for i: int in places.size():
		var dir: Vector3 = places[i].origin.normalized()
		assert_almost_eq(places[i].origin.distance_to(on.mesh_ground(dir)), 0.0, 0.01, "%d stands on the ground" % i)
		var foot := Vector3.ZERO
		for road: PackedVector3Array in on.roads:
			for p: Vector3 in road:
				if p.dot(dir) > foot.dot(dir):
					foot = p
		assert_between(foot.angle_to(dir) * r, OchreHinter.ROAD_W * 0.5 + 2.0, 12.5, "%d is beside the road" % i)
		var half: Vector2 = OchreSigns.SIGN_HALF if i < OchreSigns.N else OchreSigns.TAP_HALF
		for c: int in on.grid.cells_within(dir, 24.0):
			for s: Array in on.solids(c):
				assert_gt(Hinterland.rect_gap(places[i], half * 2.0, (s[1] as Transform3D).orthonormalized(), s[2]), 0.6, "%d is clear of the %s" % [i, s[0]])
		if i > 0 and i < OchreSigns.N:
			assert_between(places[i].origin.distance_to(places[i - 1].origin), 18.0, 40.0, "the next one is in sight")
			assert_gt(places[i - 1].basis.z.dot(places[i - 1].origin - places[i].origin), 0.0, "a driver from the base reads it")
			if on != land:  # the test land's hexes are twice as large as the real ones
				assert_ne(on.grid.cell_at(dir), on.grid.cell_at(places[i - 1].origin.normalized()), "each has a hex of its own")
		out_m = maxf(out_m, dir.angle_to(places[0].origin.normalized()) * r)
	var board: Transform3D = places[OchreSigns.TAP_SIGN]
	var to_tap: Vector3 = places[OchreSigns.TAP].origin - board.origin
	assert_lt(to_tap.length(), 7.0, "the tap is at the fourth sign")
	assert_lt(to_tap.dot(board.basis.z), 0.0, "and behind it")
	assert_lt(out_m, 180.0)


func test_the_row_stands_the_same_every_time() -> void:
	_check_row(land, signs.places)
	assert_eq(OchreSigns.choose(land), signs.places)


## The real Ochre, its ground and bases as OrbitPlanet makes them for a new game.
func test_the_row_stands_on_the_real_ochre_by_the_depot() -> void:
	var spec: Dictionary = GlobeSpec.of("ochre")
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	globe.spec = spec
	globe.planet_id = "ochre"
	globe.seed_value = int(spec["seed"])
	globe.mix = PlanetCfg.block("ochre", "mix")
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
	var hubs: Array[Vector3] = []
	for c: int in globe.hubs:
		hubs.append(globe.grid.centers[c])
	assert_eq(hubs.size(), 8)
	var real := OchreHinter.new()
	add_child_autofree(real)
	real.setup(globe.grid, globe.terrain, globe.cells, hubs, globe.seed_value, null)
	real._finish_plan()
	real.set_process(false)
	var t0: int = Time.get_ticks_usec()
	var places: Array[Transform3D] = OchreSigns.choose(real)
	var took: float = (Time.get_ticks_usec() - t0) / 1000.0
	_check_row(real, places)
	if places.is_empty():
		return
	var from_depot: float = hubs[0].angle_to(places[0].origin.normalized()) * globe.terrain.R
	gut.p("the first sign is %.0f m from the depot's middle, chosen in %.1f ms" % [from_depot, took])
	assert_lt(from_depot, 450.0, "a walk from the depot, not a flight")
	for i: int in places.size():
		var c: int = globe.grid.cell_at(places[i].origin.normalized())
		assert_eq(int(globe.cells.state[c]), 0, "%d is on ground that can be cleaned" % i)


func test_a_sign_comes_free_when_its_hex_is_clean() -> void:
	_bury(1)
	_go(1)
	assert_eq(world.interactables.prompt(lumi.global_position), "", "stuck: nothing to press")
	assert_eq(int(signs.state()["said"]), 1, "and Lumi is told why")
	signs.stand_up(1)
	assert_eq(signs.count(), 0)
	land.cells.state[signs._cell(1)] = 1
	land.cells.junk[signs._cell(1)] = 0.0
	assert_true(_press())
	assert_eq(signs.up(), "01000")


func test_any_order_then_the_tap_and_it_pays_once() -> void:
	_go(OchreSigns.TAP)
	assert_eq(signs.built.size(), 6)
	assert_eq(world.interactables.prompt(lumi.global_position), "", "the tap keeps its secret")
	signs.open_tap()
	assert_false(signs.is_open())
	var before: float = GameState.get_currency("cubes").to_float()
	for k: int in [4, 1, 3, 0, 2]:
		_go(k)
		assert_true(_press(), "sign %d" % k)
		assert_eq(world.interactables.prompt(lumi.global_position), "", "a standing sign asks for nothing")
		signs.stand_up(k)
	assert_eq(signs.count(), 5)
	assert_eq(int(signs.state()["said"]), 3, "somebody was giving directions")
	assert_eq(GameState.get_currency("cubes").to_float(), before)
	_go(OchreSigns.TAP)
	assert_true(_press(), "the tap")
	assert_true(signs.is_open())
	var after: float = GameState.get_currency("cubes").to_float()
	assert_almost_eq(after - before, Hub.nice(OchreSigns.PAY * Hub.trade_mult()), 0.01)
	assert_gt(after, before)
	assert_true(_press(), "it still splashes")
	assert_eq(GameState.get_currency("cubes").to_float(), after, "but it pays once")


func test_the_signs_stand_and_the_water_runs() -> void:
	for k: int in OchreSigns.N:
		_go(k)
		_press()
	_go(OchreSigns.TAP)
	_press()
	await wait_seconds(OchreSigns.RISE_S + 0.3)
	for k: int in OchreSigns.N:
		var board: Node3D = signs.built[k]["board"]
		assert_almost_eq(board.quaternion.angle_to(Quaternion.IDENTITY), 0.0, 0.01)
		assert_false(signs.built[k].has("sand"))
		var words: Label3D = board.find_children("*", "Label3D", true, false)[0]
		assert_eq(words.text, signs.line(k))
	await wait_seconds(5.2)
	var tap: Dictionary = signs.built[OchreSigns.TAP]
	assert_true((tap["stream"] as Node3D).visible)
	assert_almost_eq((tap["pool"] as Node3D).position.y, OchreSigns.Props.WATER_FULL + 0.06, 0.01)
	assert_eq(int(signs.state()["said"]), 4)


func test_a_save_in_the_middle_and_one_at_the_end_come_back() -> void:
	for k: int in [0, 3]:
		_go(k)
		_press()
	_reload()
	assert_eq(signs.up(), "10010")
	_go(0)
	assert_false(signs.built[0].has("use"), "it stands already")
	assert_true(signs.built[1].has("use"))
	for k: int in [1, 2, 4, OchreSigns.TAP]:
		_go(k)
		assert_true(_press())
	var purse: float = GameState.get_currency("cubes").to_float()
	_reload()
	assert_true(signs.is_open())
	_go(OchreSigns.TAP)
	var tap: Dictionary = signs.built[OchreSigns.TAP]
	assert_true((tap["stream"] as Node3D).visible, "the water runs on")
	var green: StandardMaterial3D = (tap["grass"] as MeshInstance3D).material_override
	assert_almost_eq(green.albedo_color.a, 1.0, 0.01, "and it is green at once, not growing again")
	assert_true(_press())
	assert_eq(GameState.get_currency("cubes").to_float(), purse)


## As a save gives it back: every whole number a float.
func _reload() -> void:
	signs.clear()
	signs.free()
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	signs = _new()


func test_nothing_stays_behind_when_lumi_goes() -> void:
	for n: int in 2:
		_go(2)
		assert_eq(signs.built.size(), 6)
		_press()
		signs.tend(-lumi.global_position)
		await wait_process_frames(2)
		assert_eq(signs.get_child_count(), 0)
		assert_eq(world.interactables.count(), 0)


func test_a_planet_without_room_has_no_signs() -> void:
	signs.places.clear()
	signs.tend(Vector3.UP * land.terrain.R)
	assert_eq(signs.get_child_count(), 0)
	var bare := OchreHinter.new()
	bare.hub_dirs = land.hub_dirs
	bare.terrain = land.terrain
	bare.grid = land.grid
	bare.cells = land.cells
	assert_eq(OchreSigns.choose(bare).size(), 0, "no roads, no row")
	bare.free()


func test_the_words_fit_on_the_board_in_long_and_short_texts() -> void:
	var font: Font = UITheme.face("bold", 1)
	var room: Vector2 = OchreSigns.Props.ROOM
	for text: String in [signs.line(2), "Kurz", "Dann sagte sie: Du bist gerade daran vorbeigefahren.", "そして言った。いま通りすぎたよ。"]:
		var px: float = OchreSigns.Props.fit(font, text, room)
		var size: Vector2 = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, room.x / px, 96) * px
		assert_lte(size.x, room.x + 0.01, text)
		assert_lte(size.y, room.y + 0.01, text)
		assert_gt(px * 96.0, 0.13, "%s can be read from the road" % text)


func test_the_sand_at_a_fallen_sign_is_the_deserts_own() -> void:
	var heap: MeshInstance3D = OchreSigns.Props.sand_heap()
	autofree(heap)
	assert_gt(heap.mesh.get_surface_count(), 0)
	for s: int in heap.mesh.get_surface_count():
		assert_eq(heap.get_surface_override_material(s), OchreHinterKit.material("sand", true))

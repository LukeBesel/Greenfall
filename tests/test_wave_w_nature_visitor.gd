extends GutTest
## The visiting animal on the round world: it leaves along the ground, and never stands in a house or
## walks through one.

class FakeDesk extends Node:
	func register(_n: Node3D, _r: float, _p: Variant, _c: Callable, _w: Callable = Callable()) -> void:
		pass
	func unregister(_n: Node3D) -> void:
		pass

class FakeWorld extends Node3D:
	var field: HexField
	var patch: Node3D
	var hex_levels: HexLevels
	var interactables: FakeDesk

var _flags: Dictionary
var _stats: Dictionary
var _radius: float
var _grid: SphereGrid
var _field: SphereField
var _ko: YardKeepOut  # (the field's callable does not hold it)


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(3)
	_grid.radius_m = SphereGrid.radius_for(3, 10.0)


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_radius = JunkCube.planet_radius
	GameState.flags = {"photo_taught": true}
	GameState.stats = {}
	JunkCube.planet_radius = _grid.radius_m
	var terrain := SphereTerrain.new(_grid)
	terrain.macro_amp = 0.0  # even ground: only the round of the globe counts here
	terrain.detail_amp = 0.0
	_field = SphereField.new(_grid, terrain, SphereCells.new(_grid.cell_count()))


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	JunkCube.planet_radius = _radius


func _events() -> WorldEvents:
	var w := FakeWorld.new()
	w.field = _field
	w.patch = Node3D.new()
	w.add_child(w.patch)
	w.interactables = FakeDesk.new()
	w.add_child(w.interactables)
	w.hex_levels = HexLevels.new()
	w.add_child(w.hex_levels)
	w.hex_levels.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(w)
	var ev := WorldEvents.new()
	ev.world = w
	w.add_child(ev)
	ev.set_process(false)
	ev.rng.seed = 11
	return ev


## Lets the visitor come to the one green hex there is, at cell c.
func _visit(ev: WorldEvents, c: int) -> bool:
	var w: FakeWorld = ev.world
	w.patch.position = _field.hex_center(c) * 1.01
	w.hex_levels.levels.clear()
	w.hex_levels.levels[c] = 5
	return ev.start("wildlife_visit")


## A house (its ground without the metre the keep-out adds) in the middle of cell c.
func _house(c: int, size: Vector2) -> void:
	var d: Vector3 = _grid.centers[c]
	_ko = YardKeepOut.new()
	_ko.radius = _grid.radius_m
	_ko.add_world("house", [[Transform3D(SphereGrid.frame(d).rotated(d, 0.6), d * _grid.radius_m), Rect2(-size * 0.5, size)]])
	_field.keep_out = _ko.blocks


func _under_roof(p: Vector3) -> bool:
	return _ko.in_building(p) or _ko.bare_ground(p)


## Twelve visits to cell c, each with eight walks: none of it inside what stands there.
func _watch(c: int) -> void:
	var ev := _events()
	var inside: int = 0
	var through: int = 0
	var walks: int = 0
	for n: int in 12:
		assert_true(_visit(ev, c), "there is room beside the house")
		var an: Node3D = ev.active["animal"]
		inside += int(_under_roof(an.global_position))
		for k: int in 8:
			ev._tick_t = 100.0
			ev._update_wildlife(0.0)  # it picks where to go next
			var from: Vector3 = an.global_position
			var to: Vector3 = ev.active["goal"]
			walks += int(from.distance_to(to) > 0.5)
			for i: int in 21:
				if _under_roof(from.lerp(to, i / 20.0)):
					through += 1
					break
			an.global_position = to
		ev.cancel()
	assert_eq(inside, 0, "it never comes up inside the house")
	assert_eq(through, 0, "and never walks through it")
	assert_gt(walks, 12, "but it does walk about")


## A green hex may have a house on it. The visitor came up inside, where nobody could take its photo,
## and later walked through the walls.
func test_the_visitor_keeps_out_of_the_house_on_its_hex() -> void:
	var c: int = _grid.cell_at(Vector3(1, 0.2, 0.3))
	_house(c, Vector2(9, 8))
	_watch(c)


## A hall Lumi built is no building to the keep-out, only bare ground: the visitor stood in it.
func test_the_visitor_keeps_out_of_a_hall_lumi_built() -> void:
	var c: int = _grid.cell_at(Vector3(1, 0.2, 0.3))
	var d: Vector3 = _grid.centers[c]
	var fr := Transform3D(SphereGrid.frame(d).rotated(d, 0.6), d * _grid.radius_m)
	_ko = YardKeepOut.for_ground({"transform": fr}, _field.terrain)
	_ko.add_clear_box(fr, Vector2(5.0, 4.0), true)
	_field.keep_out = _ko.blocks
	_watch(c)


## Only the greenest hex was tried: with a hall on it no visit came at all, 40 seconds later neither.
func test_the_visit_goes_on_to_the_next_green_hex() -> void:
	var ev := _events()
	var w: FakeWorld = ev.world
	var home: int = _grid.cell_at(Vector3(1, 0.2, 0.3))
	var around: PackedInt32Array = _grid.cells_around(home, 5)
	var free: int = around[around.size() - 1]
	_house(home, Vector2(26, 26))
	w.patch.position = _field.hex_center(home) * 1.01
	w.hex_levels.levels.clear()
	w.hex_levels.levels[home] = 5
	w.hex_levels.levels[free] = 5
	assert_true(ev.start("wildlife_visit"), "one full hex: the visit comes to the other")
	assert_eq(int(ev.active["hex"]), free)
	ev.cancel()
	for c: int in _grid.cells_around(home, 2):  # and with a whole quarter of halls it comes a little later
		w.hex_levels.levels[c] = 5
		if c != home:
			_ko.add_world(c, [[Transform3D(SphereGrid.frame(_grid.centers[c]), _grid.centers[c] * _grid.radius_m), Rect2(-13, -13, 26, 26)]])
	assert_false(ev.start("wildlife_visit"), "one start looks at a few hexes only")
	for k: int in 3:
		if ev.start("wildlife_visit"):
			break
	assert_eq(int(ev.active.get("hex", -1)), free)


func test_no_visit_on_a_hex_that_a_hall_fills() -> void:
	var ev := _events()
	var c: int = _grid.cell_at(Vector3(1, 0.2, 0.3))
	_house(c, Vector2(26, 26))
	assert_false(_visit(ev, c))
	assert_true(ev.active.is_empty())


## Its way off was a step in the world's own x and z: at most places on the globe that led up into
## the air or down through the ground.
func test_the_visitor_leaves_along_the_ground_everywhere_on_the_globe() -> void:
	var ev := _events()
	var gone: Array[Node3D] = []
	var from: Array[Vector3] = []
	for up: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.UP, Vector3(1, -1, 1)]:
		assert_true(_visit(ev, _grid.cell_at(up)))
		var an: Node3D = ev.active["animal"]
		gone.append(an)
		from.append(an.global_position)
		ev._animal_leave(an)
		ev.cancel()
	await wait_seconds(1.4)
	for i: int in gone.size():
		assert_true(is_instance_valid(gone[i]), "still on its way")
		var at: Vector3 = gone[i].global_position
		assert_gt(at.distance_to(from[i]), 1.0, "it walks off")
		assert_almost_eq(at.length(), _grid.radius_m, 0.3, "on the ground, at %s" % str(at.normalized().snapped(Vector3.ONE * 0.1)))

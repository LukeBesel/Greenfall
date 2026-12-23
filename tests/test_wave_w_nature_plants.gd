extends GutTest
## Wild plants on cleaned ground past the towns keep out of the buildings that stand there, whether
## the building was known before the plants came up or joined the keep-out later.

const HOUSE := Vector2(9.0, 8.0)
const FULL: float = 0.7  # a tree's size is 0.75 or more, or half of that beside a house

class FakeWorld extends Node3D:
	var patch: Node3D
	var garden: Garden

class TownGarden extends Garden:
	var towns: Array = []

	func _towns() -> Array:
		return towns

var _grid: SphereGrid
var _globe: OrbitPlanet
var _ko: YardKeepOut
var _green: CellVerdure
var _home: int = -1  # Lumi's cell; the buildings go on the cells round it


func before_all() -> void:
	_grid = SphereGrid.new()
	_grid.generate(3)
	_grid.radius_m = SphereGrid.radius_for(3, 10.0)


## Thriving ground all round Lumi, on a globe without towns.
func before_each() -> void:
	_home = _grid.cell_at(Vector3(1, 0.2, 0.3))
	_globe = autofree(OrbitPlanet.new())
	_globe.grid = _grid
	_globe.terrain = SphereTerrain.new(_grid)
	_globe.cells = SphereCells.new(_grid.cell_count())
	for c: int in _grid.cells_around(_home, 4):
		_globe.cells.set_junk(c, 0.0)
		_globe.cells.set_level(c, 5)
	_globe.field = SphereField.new(_grid, _globe.terrain, _globe.cells)
	_ko = YardKeepOut.for_ground({"transform": _frame(_home, 0.0)}, _globe.terrain)
	_globe.field.keep_out = _ko.blocks
	var w := FakeWorld.new()
	add_child_autofree(w)
	w.patch = Node3D.new()
	w.add_child(w.patch)
	w.patch.position = _globe.terrain.ground(_grid.centers[_home])
	_green = CellVerdure.new()
	w.add_child(_green)
	_green.set_process(false)
	_green.setup(w, _globe)


## Lets the plants come up (or be done again).
func _grow() -> void:
	_green._process(1.0)
	for k: int in 6000:
		if _green._todo.is_empty():
			break
		_green._process(0.0)
	assert_true(_green._todo.is_empty(), "every cell has its plants")


func _frame(c: int, turn: float) -> Transform3D:
	var d: Vector3 = _grid.centers[c]
	return Transform3D(SphereGrid.frame(d).rotated(d, turn), _globe.terrain.ground(d))


## A town round Lumi that reaches r metres. Its site takes in every cell here, as a real one's does.
func _town(r: float) -> void:
	var vs: VerdanceSite = autofree(VerdanceSite.new())
	vs.town_r = r
	var g: TownGarden = autofree(TownGarden.new())
	g.towns = [[vs, _frame(_home, 0.0).affine_inverse()]]
	_green.world.set("garden", g)
	for c: int in _grid.cells_around(_home, 5):
		_globe.cells.set_flag(c, SphereCells.F_SITE)


## The houses: one on each cell of the first ring round Lumi, or of more rings.
func _houses(rings: int = 1) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for c: int in _grid.cells_around(_home, rings):
		if c != _home:
			out.append(_frame(c, float(c)))
	return out


func _build(at: Array[Transform3D]) -> void:
	for fr: Transform3D in at:
		_ko.add_world(str(fr), [[fr, Rect2(-HOUSE * 0.5, HOUSE)]])


## Every spot with a plant: cell -> its transforms, copied.
func _spots() -> Dictionary:
	var out: Dictionary = {}
	for c: int in _green._cache:
		out[c] = (_green._cache[c]["xf"] as Array).duplicate()
	return out


## Metres from a plant to a box on the ground (0 inside it).
func _gap(xf: Transform3D, fr: Transform3D, size: Vector2) -> float:
	var q: Vector3 = fr.affine_inverse() * (xf.origin.normalized() * fr.origin.length())
	return Vector2(maxf(absf(q.x) - size.x * 0.5, 0.0), maxf(absf(q.z) - size.y * 0.5, 0.0)).length()


## Every tree spot's plant in the first `n` cells of the globe.
func _trees(n: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for c: int in n:
		var e: Dictionary = _green._make_cache(c, false)
		for i: int in (e["xf"] as Array).size():
			if int(e["cls"][i]) == CellVerdure.C_TREE:
				out.append(e["xf"][i])
	return out


## [plants inside the houses, full-size trees whose crown reaches well into one]
func _in_the_way(at: Array[Transform3D]) -> Array[int]:
	var inside: int = 0
	var crowns: int = 0
	for c: int in _green._cache:
		var e: Dictionary = _green._cache[c]
		for i: int in (e["xf"] as Array).size():
			var xf: Transform3D = e["xf"][i]
			for fr: Transform3D in at:
				if xf.origin.distance_squared_to(fr.origin) > 144.0:
					continue
				var gap: float = _gap(xf, fr, HOUSE)
				inside += int(gap <= 0.0)
				if int(e["cls"][i]) == CellVerdure.C_TREE and xf.basis.x.length() > FULL:
					crowns += int(gap < 4.1 * xf.basis.x.length() * 0.6)
	return [inside, crowns]


func test_plants_keep_out_of_houses_that_were_there_first() -> void:
	_grow()
	var free: Dictionary = _spots()
	var at: Array[Transform3D] = _houses()
	assert_gt(_in_the_way(at)[0], 20, "without the houses plants stand there")
	_green.free()
	before_each()
	_build(at)
	_grow()
	assert_eq(_in_the_way(at), [0, 0] as Array[int], "[inside a house, crown in a wall]")
	var kept: int = 0
	var moved: int = 0
	var beside: int = 0
	for c: int in _green._cache:
		var stood: Dictionary = {}
		for xf: Transform3D in free[c]:
			stood[xf.origin] = true
		for xf: Transform3D in _green._cache[c]["xf"]:
			kept += 1
			moved += int(not stood.has(xf.origin))
			beside += int(at.any(func(fr: Transform3D) -> bool: return _gap(xf, fr, HOUSE) < 1.0))
	assert_gt(kept, 1000)
	assert_eq(moved, 0, "every other plant stands where it stood")
	assert_gt(beside, 5, "and the grass still comes up to the walls")


## A house fills most of its hex. With room asked for a full crown a street of houses had grass and
## next to no trees; small ones stand there now.
func test_a_street_of_houses_keeps_small_trees() -> void:
	const CELLS: int = 300
	var free: int = _trees(CELLS).size()
	assert_gt(free, 150)
	for c: int in CELLS:
		_build([_frame(c, float(c))])
	var kept: Array[Transform3D] = _trees(CELLS)
	assert_gt(kept.size() * 5, free, "at least one tree in five, %d of %d" % [kept.size(), free])
	var into: int = 0
	var small: int = 0
	for xf: Transform3D in kept:
		var c: int = _grid.cell_at(xf.origin.normalized())
		var gap: float = _gap(xf, _frame(c, float(c)), HOUSE)
		var size: float = xf.basis.x.length()
		into += int(gap <= 0.9 or (size > FULL and gap < 4.1 * size * 0.6))
		small += int(size < FULL)
	assert_eq(into, 0, "no trunk at a wall, no full-size crown in one")
	assert_gt(small, 0)


func test_fences_and_wrecks_do_not_shrink_the_trees() -> void:
	const CELLS: int = 300
	var free: int = _trees(CELLS).size()
	for c: int in CELLS:
		var foot := Vector2(6.0, 0.3) if c % 2 == 0 else Vector2(2.0, 4.4)
		_ko.add_world(c, [[_frame(c, float(c)), Rect2(-foot * 0.5, foot)]])
	var kept: Array[Transform3D] = _trees(CELLS)
	assert_gt(kept.size() * 4, free * 3, "only a trunk in the way goes, %d of %d stay" % [kept.size(), free])
	assert_true(kept.all(func(xf: Transform3D) -> bool: return xf.basis.x.length() > FULL), "at their full size")


## A town's lots and paving hold its trees back, but its site's ground reaches some 40 m further:
## trees there grew into the first houses past the town.
func test_trees_just_past_a_town_keep_out_of_the_houses() -> void:
	_town(2.0)
	var at: Array[Transform3D] = _houses(3)
	_build(at)
	_grow()
	assert_eq(_in_the_way(at), [0, 0] as Array[int], "[inside a house, crown in a wall]")
	_green.free()
	before_each()
	_town(200.0)
	_build(at)
	_grow()
	var way: Array[int] = _in_the_way(at)
	assert_eq(way[0], 0)
	assert_gt(way[1], 0, "in the town itself its lots and paving decide, as before")


## After a load, and when a far town is built as Lumi comes near, the plants are there first.
func test_plants_make_room_for_a_house_that_comes_later() -> void:
	_grow()
	var at: Array[Transform3D] = _houses()
	var far: int = -1
	for c: int in _grid.cells_around(_home, 4):
		if _green._cache.has(c) and at.all(func(fr: Transform3D) -> bool: return fr.origin.distance_to(_globe.terrain.ground(_grid.centers[c])) > 45.0):
			far = c
	assert_ne(far, -1)
	var untouched: Dictionary = _green._cache[far]
	_build(at)
	_grow()
	assert_eq(_in_the_way(at), [0, 0] as Array[int], "[inside a house, crown in a wall]")
	assert_true(is_same(_green._cache[far], untouched), "cells away from the houses are not worked out again")


## A cell done again while the next house beside it was still to be read had to be done once more, and
## reading and planting each took their own share of the same frame.
func test_no_cell_is_planted_while_houses_are_still_to_be_read() -> void:
	_grow()
	var at: Array[Transform3D] = _houses()
	_build(at)
	var many: PackedVector4Array = _ko.added
	for k: int in 4000:  # far more than one frame reads
		many.append(many[k % at.size()])
	_ko.added = many
	var waiting: Dictionary = {}
	var frames: int = 0
	var early: int = 0
	for k: int in 20000:
		_green._process(0.0)
		if _green._added_seen >= _ko.added.size():
			break
		frames += 1
		waiting.merge(_green._todo)
		for c: int in waiting:
			early += int(_green._cache.has(c))
	assert_gt(frames, 0, "the houses take more than one frame")
	assert_gt(waiting.size(), 6)
	assert_eq(early, 0, "no cell beside them has its plants yet")
	_grow()
	assert_eq(_green._added_seen, _ko.added.size())
	assert_eq(_in_the_way(at), [0, 0] as Array[int], "[inside a house, crown in a wall]")


func test_no_grass_comes_through_the_floor_of_a_hall_lumi_built() -> void:
	_grow()
	var fr: Transform3D = _frame(_home, 0.4)
	var hall := Vector2(12.0, 10.0)
	_ko.add_clear_box(fr, hall * 0.5, true)
	_grow()
	var on_floor: int = 0
	for c: int in _green._cache:
		for xf: Transform3D in _green._cache[c]["xf"]:
			on_floor += int(_gap(xf, fr, hall - Vector2(0.4, 0.4)) <= 0.0)
	assert_eq(on_floor, 0)

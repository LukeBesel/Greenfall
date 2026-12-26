extends GutTest
## What wants a lift on the later planets (planet/sites/road_folk_lifts.gd, data/planets/<id>/road_folk.json):
## on a small globe each of them finds a dry place by a road, comes along, lives through a save, water and
## other bases, gets off in the yard it longed for, and pays nothing.

const Lifts := preload("res://planet/sites/road_folk_lifts.gd")
const PLANETS: Array[String] = ["ochre", "tidewell", "rime", "anvil"]
const FREQ: int = 40
const BASES: int = 8


## The lifts on a globe without a game round it.
class Stage extends "res://planet/sites/road_folk_lifts.gd":
	var dirs: Array[Vector3] = []
	var built: Dictionary = {}  # base -> its pad
	var field: SphereField
	var roads: Dictionary = {}
	var land: Node3D
	var town: int = 1

	func _bases() -> int:
		return dirs.size()

	func _base_dir(i: int) -> Vector3:
		return dirs[i]

	func _yard(i: int) -> Transform3D:
		return built.get(i, Transform3D.IDENTITY)

	func _town(_i: int) -> int:
		return town

	func _laid_out(_i: int) -> bool:
		return true

	func _reach() -> TargetReach:
		return TargetReach.for_field(field)

	func _is_road(c: int) -> bool:
		return bool(land.call("is_track_cell", c)) if land else roads.has(c)

	func _on_road(p: Vector3) -> bool:
		return land != null and bool(land.call("on_road", p))

	func _cut_off(_p: Vector3) -> bool:
		return false

	func _yard_things(_i: int, pad: Transform3D) -> Array:
		return [[pad.origin, 5.0], [pad * Vector3(9, 0, 0), 2.0]]


var _saved: Dictionary
var _calm: bool
var grid: SphereGrid
var terrain: SphereTerrain
var dirs: Array[Vector3] = []
var lumi: Node3D


func before_all() -> void:
	grid = SphereGrid.for_freq(FREQ, GlobeSpec.HEX_M)
	terrain = SphereTerrain.new(grid)
	for d: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN, Vector3(1, 1, 1), Vector3(-1, -1, 1)]:
		dirs.append(d.normalized())
	assert_eq(dirs.size(), BASES)


func before_each() -> void:
	_saved = GameState.to_dict()
	_calm = Settings.reduced_motion
	Settings.reduced_motion = true
	GameState.new_game()
	lumi = Node3D.new()
	add_child_autofree(lumi)


func after_each() -> void:
	Settings.reduced_motion = _calm
	GameState.from_dict(_saved)


func _field(wet: Dictionary = {}) -> SphereField:
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	for c: int in wet:
		cells.state[c] = 5
	return SphereField.new(grid, terrain, cells)


func _stage(pid: String, field: SphereField, roads: Dictionary = {}) -> Stage:
	var s := Stage.new()
	s.dirs = dirs
	s.field = field
	s.roads = roads
	s.registry = Interactables.new()
	s.add_child(s.registry)
	s.setup(pid, terrain)
	for i: int in BASES:
		s.built[i] = Transform3D(SphereGrid.frame(dirs[i]), terrain.ground(dirs[i]))
	add_child_autofree(s)
	return s


## Lumi stands at p for a few of its looks.
func _stay(s: Stage, p: Vector3, looks: int = 3) -> void:
	lumi.global_position = p
	for k: int in looks:
		s._look(lumi)


func _pad(i: int) -> Vector3:
	return terrain.ground(dirs[i])


func _reload() -> void:
	GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))


## Every hex a line from base a toward base b runs over.
func _road(a: int, b: int) -> Dictionary:
	var out: Dictionary = {}
	var axis := dirs[a].cross(dirs[b]).normalized()
	if axis.is_zero_approx():
		axis = SphereGrid.frame(dirs[a]).x
	for m: int in range(0, 200, 4):
		out[grid.cell_at(dirs[a].rotated(axis, m / terrain.R))] = true
	return out


func _folk(pid: String) -> Dictionary:
	return PlanetFiles.read(pid, Lifts.FILE)["folk"]


func test_two_on_each_planet_and_whole() -> void:
	var ids: Dictionary = {}
	for pid: String in PLANETS:
		var folk := _folk(pid)
		assert_eq(folk.size(), 2, pid)
		var homes: Array = []
		for id: String in folk:
			var d: Dictionary = folk[id]
			assert_false(ids.has(id), "%s is on one planet only" % id)
			ids[id] = true
			for k: String in ["from", "to"]:
				assert_ne(HubPlan.hub_name(pid, int(d[k])), "", "%s: base %d is on %s" % [id, int(d[k]), pid])
			assert_ne(int(d["from"]), int(d["to"]))
			assert_gt(int(d["to"]), 0, "%s: home is a far base, its yard is a far yard" % id)
			assert_gt(int(HubPlan.entry(pid, int(d["to"]))["order"]), int(HubPlan.entry(pid, int(d["from"]))["order"]), "%s longs for a base further on" % id)
			homes.append(int(d["to"]))
			assert_between(float(d["out_m"]), Lifts.MIN_M + 10.0, Lifts.SEEK_M - 25.0)
			assert_true(str(d["prompt"]).begins_with("E   Take the "), str(d["prompt"]))
			for k: String in ["say", "take", "home"]:
				assert_between((d[k] as Array).size(), 1, 3, "%s %s" % [id, k])
				for b: Dictionary in d[k]:
					assert_true(b.keys()[0] in ["lumi", "juno"], "only the two of them talk")
					assert_lt(str(b.values()[0]).length(), 60)
		assert_ne(homes[0], homes[1], "%s: each to a base of its own" % pid)


func test_they_look_right_enough_to_stand_there() -> void:
	for pid: String in PLANETS:
		var looks: GDScript = load(Lifts.LOOKS % pid)
		for id: String in _folk(pid):
			for home: bool in [false, true]:
				var n: Node3D = autofree(looks.call("make", id, home))
				var box := AABB()
				for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
					var xf := Transform3D.IDENTITY
					var up: Node = m
					while up != n:
						xf = (up as Node3D).transform * xf
						up = up.get_parent()
					var b := xf * m.get_aabb()
					box = b if box.size == Vector3.ZERO else box.merge(b)
				assert_almost_eq(box.position.y, 0.0, 0.03, "%s stands on the ground" % id)
				assert_between(box.end.y, 0.35, 1.25, "%s: %.2f m high" % [id, box.end.y])
				assert_lt(maxf(-box.position.x, box.end.x), 0.45, "%s keeps clear of its sign" % id)
				assert_lt(maxf(-box.position.z, box.end.z), 0.45, id)
				assert_lt(n.find_children("*", "", true, false).size(), 12, id)
				for calm: bool in [false, true]:
					for t: float in [0.0, 1.3, 77.0]:
						looks.call("move", id, n, t, home, calm)
				assert_eq(n.position, Vector3.ZERO, "%s: the hop has its place to itself" % id)


func test_each_comes_along_and_gets_off_at_its_base() -> void:
	var field := _field()
	for pid: String in PLANETS:
		for id: String in _folk(pid):
			var d: Dictionary = _folk(pid)[id]
			var from: int = d["from"]
			var to: int = d["to"]
			var before := JSON.stringify(GameState.to_dict()["currencies"]) + str(GameState.parts)
			var road := _road(from, 7)
			var s := _stage(pid, field, road)
			_stay(s, _pad(from), 60)
			var at := s._kept_dir(id)
			assert_ne(at, Vector3.ZERO, "%s found a place" % id)
			assert_true(road.has(grid.cell_at(at)), "%s stands by the road" % id)
			assert_between(dirs[from].angle_to(at) * terrain.R, 50.0, float(d["out_m"]) + 55.0)
			assert_eq(TargetReach.for_field(field).reach(terrain.ground(at)), "", "Lumi can walk to %s" % id)
			_stay(s, terrain.ground(at) + at * 0.2)
			assert_true(s.live.has(id))
			var n: Node3D = s.live[id]["node"]
			assert_true(n.has_node("Crate") and n.has_node("Card"))
			assert_almost_eq(n.global_basis.y.normalized().dot(at), 1.0, 0.001, "%s stands upright" % id)
			JunkCube.planet_radius = terrain.R
			assert_true(s.registry.nearest(n.global_position).is_empty(), "no E while it is hidden")
			n.visible = true
			s.step(id, s.live[id], lumi, Vector2.ZERO, 0.05)
			assert_eq(s.line["beats"], d["say"])
			assert_true(s.registry.try_use(n.global_position), id)
			JunkCube.planet_radius = 0.0
			assert_eq(int(Lifts.kept(id)["s"]), 1, "%s is along" % id)
			assert_eq(s.line["beats"], d["take"])
			assert_true(s.live.has(id + Lifts.STAND) and not s.live.has(id), "its crate stays")
			s.take(id)
			assert_eq(int(Lifts.kept(id)["s"]), 1)
			# Saved and loaded while it rides along.
			s.free()
			_reload()
			s = _stage(pid, field, road)
			_stay(s, terrain.ground(at), 8)
			assert_false(s.live.has(id), "%s does not stand by the road as well" % id)
			assert_true(s.live.has(id + Lifts.STAND))
			for i: int in BASES:
				if i != to:
					_stay(s, _pad(i))
					assert_false(s.live.has(id), "%s does not get off at base %d" % [id, i])
			s.built.erase(to)
			_stay(s, _pad(to))
			assert_eq(int(Lifts.kept(id)["s"]), 1, "it waits until the base is there")
			s.built[to] = Transform3D(SphereGrid.frame(dirs[to]), _pad(to))
			_stay(s, _pad(to))
			assert_eq(int(Lifts.kept(id)["s"]), 2, "%s is home" % id)
			assert_eq(s.line["beats"], d["home"])
			_at_home(s, id, to)
			# And again after another load, without a word.
			s.free()
			_reload()
			s = _stage(pid, field, road)
			_stay(s, _pad(to))
			_at_home(s, id, to)
			assert_true(s.line.is_empty(), "nothing is said twice")
			s.town = 2
			_stay(s, _pad(to), 1)
			assert_false(s.live.has(id), "the yard is built anew: up it goes")
			_stay(s, _pad(to), 1)
			_at_home(s, id, to)
			s.free()
			assert_eq(JSON.stringify(GameState.to_dict()["currencies"]) + str(GameState.parts), before, "%s pays nothing, like Verdance's gnome" % id)


func _at_home(s: Stage, id: String, to: int) -> void:
	assert_true(s.live.has(id), "%s stands in its yard" % id)
	var n: Node3D = s.live[id]["node"]
	assert_between(n.global_position.distance_to(_pad(to)), 5.0, 15.0, "%s: beside the pad" % id)
	assert_false(n.has_node("Crate") or n.has_node("Card"), "it wants no lift now")


## All the ground where it would like to stand is a lake.
func test_never_in_the_water_and_not_lost_in_it() -> void:
	var pid := PLANETS[0]
	var id: String = _folk(pid).keys()[0]
	var from: int = _folk(pid)[id]["from"]
	var s := _stage(pid, _field())
	var wet: Dictionary = {}
	for c: int in s._hexes(id).slice(0, 60):
		wet[c] = true
	s.free()
	var field := _field(wet)
	s = _stage(pid, field, wet)
	_stay(s, _pad(from), 60)
	var at := s._kept_dir(id)
	assert_ne(at, Vector3.ZERO)
	assert_false(field.is_water(grid.cell_at(at)))
	# The save's place lies under water in this world (an old globe): it looks for another one.
	var lake := grid.centers[wet.keys()[0] as int]
	Lifts.kept(id)["at"] = [lake.x, lake.y, lake.z]
	s.free()
	s = _stage(pid, field, wet)
	_stay(s, _pad(from), 60)
	assert_ne(s._kept_dir(id), Vector3.ZERO)
	assert_false(field.is_water(grid.cell_at(s._kept_dir(id))))
	# Along, Lumi may go where he likes.
	_stay(s, terrain.ground(s._kept_dir(id)))
	s.take(id)
	_stay(s, terrain.ground(lake) - lake * 3.0, 6)
	assert_eq(int(Lifts.kept(id)["s"]), 1)
	_reload()
	assert_eq(int(Lifts.kept(id)["s"]), 1)
	_stay(s, _pad(int(_folk(pid)[id]["to"])))
	assert_eq(int(Lifts.kept(id)["s"]), 2)


## A race runs over the very place it had: it goes elsewhere, clear of the course.
func test_never_on_a_race_course() -> void:
	var pid := PLANETS[0]
	var id: String = _folk(pid).keys()[0]
	var from: int = _folk(pid)[id]["from"]
	var was := TrashPileView.keep_free
	TrashPileView.keep_free = Callable()
	var s := _stage(pid, _field(), _road(from, 7))
	_stay(s, _pad(from), 60)
	var first := s._kept_dir(id)
	s.free()
	assert_ne(first, Vector3.ZERO)
	TrashPileView.keep_free = func(at: Vector3, room: float) -> bool: return at.normalized().angle_to(first) * terrain.R < room + 12.0
	s = _stage(pid, _field(), _road(from, 7))
	_stay(s, _pad(from), 60)
	var now := s._kept_dir(id)
	TrashPileView.keep_free = was
	assert_ne(now, Vector3.ZERO, "it has another place")
	assert_gt(now.angle_to(first) * terrain.R, 12.0 + Lifts.ROOM_M - 0.1)


## Where things can be put down round a pier: on its planks, and in the sea 0.75 m below them.
class Pier extends TargetReach:
	var pad: Transform3D

	func set_down(p: Vector3) -> Vector3:
		var q := pad.affine_inverse() * p
		return pad * Vector3(q.x, 0.0 if absf(q.x) < 8.0 and absf(q.z) < 8.0 else -0.75, q.z)


class Mooring extends Stage:
	var pier: Pier

	func _reach() -> TargetReach:
		return pier

	func _yard_things(_i: int, pad: Transform3D) -> Array:
		return [[pad.origin, 5.0]]


## Tidewell's Ore Barge: the first clear spot by the pad lay in the sea between the hull and the pier.
func test_it_gets_off_on_the_pier_and_not_in_the_sea_beside_it() -> void:
	var s: Mooring = autofree(Mooring.new())
	s.terrain = terrain
	s.dirs = dirs
	s.pier = Pier.new()
	var pad := Transform3D(SphereGrid.frame(dirs[3]), _pad(3))
	s.pier.pad = pad
	assert_almost_eq((pad.affine_inverse() * s._home_point(3, pad)).y, 0.0, 0.05, "on the planks")
	s.pier.pad = pad.translated_local(Vector3(0, -1, 0))
	assert_between(s._home_point(3, pad).distance_to(pad.origin), 5.0, 15.0, "no level place: the next best one")


func test_a_globe_without_its_base_has_none_waiting() -> void:
	var s := _stage(PLANETS[0], _field())
	s.dirs = [dirs[0]]
	_stay(s, _pad(0), 60)
	assert_true(s.live.is_empty())
	for id: String in _folk(PLANETS[0]):
		assert_eq(s._kept_dir(id), Vector3.ZERO)


## Beside Ochre's real haul roads: on a hex the road keeps clear of heaps, off the lane itself.
func test_ochre_beside_a_real_haul_road() -> void:
	var g := SphereGrid.for_freq(36, 20.0)
	var t := SphereTerrain.new(g)
	var cells := SphereCells.new(g.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	var step: float = 620.0 / t.R
	var hubs: Array[Vector3] = [Vector3.UP, Vector3(sin(step), cos(step), 0), Vector3(0, cos(step), sin(step))]
	var field := SphereField.new(g, t, cells)
	var ko := YardKeepOut.new()
	ko.radius = t.R
	field.keep_out = ko.blocks
	var land := OchreHinter.new()
	add_child_autofree(land)
	land.set_process(false)
	land.setup(g, t, cells, hubs, 4471, ko)
	land._finish_plan()
	var s := Stage.new()
	s.field = field
	s.dirs = hubs
	s.land = land
	s.setup("ochre", t)
	s.built[0] = Transform3D(SphereGrid.frame(hubs[0]), t.ground(hubs[0]))
	add_child_autofree(s)
	lumi.global_position = t.ground(hubs[0])
	for k: int in 60:
		s._look(lumi)
	var at := s._kept_dir("boat")
	assert_ne(at, Vector3.ZERO)
	gut.p("the boat waits %.0f m from the pad" % (hubs[0].angle_to(at) * t.R))
	assert_true(land.is_track_cell(g.cell_at(at)), "a road runs over its hex")
	assert_false(land.on_road(at), "and it stands beside it")

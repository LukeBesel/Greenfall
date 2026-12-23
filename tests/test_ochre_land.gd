extends GutTest
## What fills the land between Ochre's bases (planet/planets/ochre/ochre_hinter_wide.gd, _rocks.gd,
## _works.gd): its meshes stay cheap, and on a small globe of three bases nothing of it stands on a
## road, in a lamp's place or wedged against its neighbour, and nothing floats.

const WALK := preload("res://tools/ochre_hinter_walk.gd")

static var land: OchreHinter
static var world: Node3D


func before_all() -> void:
	world = Node3D.new()
	add_child(world)
	var grid := SphereGrid.for_freq(40, 20.0)
	var terrain := SphereTerrain.new(grid)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	cells.junk.fill(0.0)
	var step: float = 620.0 / terrain.R
	var hubs: Array[Vector3] = [Vector3.UP, Vector3(sin(step), cos(step), 0), Vector3(0, cos(step), sin(step))]
	land = OchreHinter.new()
	world.add_child(land)
	land.setup(grid, terrain, cells, hubs, 4471, null)
	land._finish_plan()
	land.set_process(false)


func after_all() -> void:
	world.free()
	land = null


func _new_kinds() -> Array[String]:
	var out: Array[String] = []
	var from: int = OchreHinterProps.KINDS.keys().find("spire_a")
	for k: String in OchreHinterProps.KINDS.keys().slice(from):
		out.append(k)
	return out


func _count(kinds: Array) -> int:
	var n: int = 0
	for k: int in land._kt:
		if land._kinds[k] in kinds:
			n += 1
	return n


func test_every_new_thing_is_built_and_cheap_from_afar() -> void:
	for k: String in _new_kinds():
		for tidy: bool in [false, true]:
			var m: ArrayMesh = OchreHinterProps.mesh(k, tidy)
			assert_gt(m.get_surface_count(), 0, k)
			var tris: int = 0
			for s: int in m.get_surface_count():
				assert_gt(m.surface_get_array_index_len(s), 0, "%s has indices" % k)
				assert_not_null(m.surface_get_material(s), "%s has its material" % k)
				@warning_ignore("integer_division")
				tris += m.surface_get_array_index_len(s) / 3
			assert_lt(tris, 21500 if k in OchreHinterProps.BIG else 9000, "%s up close" % k)
			var f: ArrayMesh = OchreHinterProps.mesh_far(k, tidy)
			assert_eq(f.get_surface_count(), 1, "%s is one draw call from afar" % k)
			@warning_ignore("integer_division")
			var far: int = f.surface_get_array_index_len(0) / 3
			assert_between(far, 4, OchreHinterProps.FAR_TRIS_BIG if k in OchreHinterProps.BIG else OchreHinterProps.FAR_TRIS, "%s from afar" % k)


func test_a_tall_thing_keeps_its_height_from_afar() -> void:
	for k: String in ["spire_a", "spire_b", "spire_c", "butte", "arch", "headframe", "dragline", "ore_bin"]:
		var near: AABB = OchreHinterProps.mesh(k, false).get_aabb()
		var far: AABB = OchreHinterProps.mesh_far(k, false).get_aabb()
		assert_gt(near.end.y, 9.0, "%s shows over the horizon" % k)
		assert_almost_eq(far.end.y, near.end.y, 1.2, "%s does not shrink when its far mesh takes over" % k)


func test_the_land_is_filled_and_nothing_is_in_the_way() -> void:
	assert_gt(_count(["spire_a", "spire_b", "spire_c", "butte"]), 8)
	assert_gt(_count(["headframe", "dragline", "ore_bin"]), 0)
	assert_gt(_count(["scrub_a", "scrub_b"]), 60)
	var a: Dictionary = WALK.audit_plan(land)
	for what: String in ["tight", "on_road", "wet", "on_pad"]:
		assert_eq(int(a[what]), 0, "%s: %s" % [what, str(a)])


func test_big_things_leave_the_lamps_and_the_haul_truck_room() -> void:
	var kinds: Array[String] = _new_kinds()
	var checked: int = 0
	for c: int in land._solid_by_cell:
		for id: int in land._solid_by_cell[c]:
			if not land._kinds[land._kt[id]] in kinds or land._kinds[land._kt[id]] == "arch_foot":
				continue
			var t: Transform3D = land._xt[id]
			var half: Vector2 = land._size(id) * 0.5
			for o: int in land.grid.cells_around(c, 2):
				for p: Vector3 in land._pts_by_cell.get(o, PackedVector3Array()):
					var w: Vector3 = p * t.origin.length() - t.origin
					var out := Vector2(maxf(absf(w.dot(t.basis.x.normalized())) - half.x, 0.0), maxf(absf(w.dot(t.basis.z.normalized())) - half.y, 0.0))
					checked += 1
					if out.length() < OchreHinter.ROAD_W * 0.5 + 2.2:
						assert_gt(out.length(), OchreHinter.ROAD_W * 0.5 + 2.2, land._kinds[land._kt[id]])
	assert_gt(checked, 0)


func test_scrub_and_stones_sit_on_the_drawn_ground() -> void:
	var worst: float = 0.0
	for id: int in land._kt.size():
		if land._kinds[land._kt[id]] in ["scrub_a", "scrub_b", "stones"]:
			var at: Vector3 = land._xt[id].origin
			worst = maxf(worst, absf(at.length() - land.mesh_ground(at.normalized()).length()))
	assert_lt(worst, 0.05)


func test_an_arch_stands_on_its_two_feet_over_the_road() -> void:
	# The small globe's roads are too short for one, so its shape is looked at here: clear of a truck.
	var m: ArrayMesh = OchreHinterProps.mesh("arch", true)
	var v: PackedVector3Array = m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for p: Vector3 in v:
		if absf(p.x) < 4.6:
			assert_gt(p.y, 6.5, "nothing hangs into the road")
			if p.y <= 6.5:
				break


func test_nothing_is_planted_on_the_haul_roads() -> void:
	assert_gt(land.roads.size(), 0)
	for road: PackedVector3Array in land.roads:
		for i: int in range(2, road.size() - 2, 7):
			var side: Vector3 = road[i].cross(road[i + 1] - road[i - 1]).normalized()
			var mid: Vector3 = (road[i] + road[i + 1]) * 0.5
			for m: float in [0.0, OchreHinter.ROAD_W * 0.5, OchreHinter.ROAD_W * -0.5]:
				var at: Vector3 = (mid + side * m / land.terrain.R).normalized() * land.terrain.R
				assert_false(land.grows_at(at), "road point %d, %.1f m from the middle" % [i, m])
	var bare: int = 0
	for c: int in land._track_cells:
		bare += 0 if land.grows_at(land.grid.centers[c] * land.terrain.R) else 1
	assert_lt(bare, land._track_cells.size(), "the ground beside a road still grows")

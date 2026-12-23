extends GutTest
## Restored plots share the live street survey, without occupying a street,
## a path through a lot, an earned garden or a gameplay pad.

const Lawns := preload("res://planet/sites/town_lawns.gd")
const COURT := Vector2i.UP


func _site() -> VerdanceSite:
	var vs := VerdanceSite.new()
	vs.site_id = "start_yard"
	vs.layout = CityLayout.new(vs.seed_value, VerdanceSite.START_EXTENT)
	vs._town_layout()
	for key: Vector2i in [Vector2i.UP, Vector2i.DOWN]:
		vs._lots.append({"c": Vector2(key) * CityLayout.PITCH, "kind": "landfill"})
	return vs


func test_landing_town_has_lawns_inside_lots_and_a_free_crossing_at_every_corner() -> void:
	var vs := _site()
	var ctx := TownGreen.context_of(vs)
	var verges := 0
	var homes := 0
	var lawns := 0
	var total := 0.0
	for key: Vector2i in vs.layout.blocks:
		var beds := Lawns.plan(vs, key, ctx)
		var center := Vector2(key) * CityLayout.PITCH
		assert_eq(beds, Lawns.plan(vs, key, ctx), "deterministic after rebuild")
		if key == Vector2i.ZERO:
			assert_true(beds.is_empty(), "all yard machines keep the full pad")
			continue
		var block: Dictionary = vs.layout.blocks[key]
		var verge := false
		for bed: Rect2 in beds:
			for building: Dictionary in block["buildings"]:
				assert_false(bed.intersects((building["rect"] as Rect2).grow(1.6)), "steps and doors have clearance")
			for point: Vector2 in [bed.position, bed.end, Vector2(bed.position.x, bed.end.y), Vector2(bed.end.x, bed.position.y)]:
				var local := (point - center).abs()
				var inner := minf(local.x, local.y)
				var outer := maxf(local.x, local.y)
				assert_gte(inner, 1.19, "paths through the block stay clear")
				var surface := vs.layout.surface_at(point.x, point.y)
				if surface == CityLayout.Surface.SIDEWALK:
					verge = true
					assert_between(outer, TownGreen.INNER + 2.0, TownGreen.KERB - 0.1)
					assert_lte(inner, TownGreen.KERB - TownGreen.CORNER_CLEAR)
				else:
					assert_eq(surface, CityLayout.Surface.LOT)
					if Lawns.plated(vs, key):
						assert_lte(outer, Garden.LOT_HALF - Garden.LOT_KERB_M + 0.001)
			total += bed.get_area()
		if verge:
			verges += 1
		elif not beds.is_empty():
			lawns += 1
			if key.length_squared() <= 2:
				homes += 1
	print("[lawns] Landing Yard: %d full lawns, %d verge blocks, %.0f m² incl. edging" % [lawns, verges, total])
	assert_eq(homes, 8, "each forecourt on the first circuit has room for a lawn")
	assert_gt(verges, 0, "even fully occupied blocks have cut kerb verges")
	vs.free()


func test_landmarks_furniture_water_and_dedicated_gardens_keep_their_space() -> void:
	var vs := _site()
	var ctx := TownGreen.context_of(vs)
	var center := Vector2(COURT) * CityLayout.PITCH
	var prop := Rect2(center + Vector2(1, 1), Vector2(4, 8))
	var lamp := center - Vector2(7, 5)
	var pad := center + Vector2(-3, 3)
	ctx.rects.append(prop)
	ctx.obstacles.append(lamp)
	ctx.keep.append(Vector3(pad.x, pad.y, 2.4))
	vs.water = func(x: float, z: float) -> bool: return x > 1 and z < center.y
	var beds := Lawns.plan(vs, COURT, ctx)
	assert_false(beds.is_empty())
	for bed: Rect2 in beds:
		assert_false(prop.intersects(bed))
		assert_false(bed.grow(0.84).has_point(lamp))
		assert_false(bed.grow(2.39).has_point(pad))
		assert_false(bed.end.x > 1 and bed.position.y < center.y)
	vs.layout.blocks[COURT]["character"] = true
	assert_true(Lawns.plan(vs, COURT, ctx).is_empty(), "Garden Row keeps its own allotments")
	vs.free()


func test_last_real_cell_repairs_once_and_continue_restores_without_a_second_growth() -> void:
	var grid := SphereGrid.for_freq(8)
	var vs := _site()
	vs.position = Vector3.UP * grid.radius_m
	vs.layout.blocks = {COURT: vs.layout.blocks[COURT]}
	add_child_autofree(vs)
	var cells := SphereCells.new(grid.cell_count())
	var life := TownLife.attach(vs, grid, cells, 0)
	var lawns := Lawns.attach(vs, life)
	life._process(0.1)
	var last := -1
	for i: int in life._cells_of[COURT]:
		if life._owner[i] == COURT and last < 0:
			last = i
		else:
			cells.set_junk(i, 0.0)
	assert_gte(last, 0)
	life._process(3.0)
	lawns._process(0.1)
	assert_eq(lawns.get_child_count(), 0)
	cells.set_junk(last, 0.0)
	life._process(0.55)
	lawns._process(0.05)
	assert_eq(lawns.get_child_count(), 1)
	var plot := lawns.get_child(0) as MeshInstance3D
	var mat := plot.material_override as ShaderMaterial
	assert_eq(mat.get_shader_parameter("spread"), smoothstep(0.5, 0.82, life.repair_mix(COURT)))
	assert_not_null(mat.get_shader_parameter("grass"))
	var center := Vector2(COURT) * CityLayout.PITCH
	var edge := center + Vector2(7.95, 7.0)
	if life.repair_mix(COURT) < 0.6:
		assert_eq(lawns.ground_lift(COURT, edge), 0.0, "turf has not yet reached this edge")
	life._process(TownLife.REPAIR_S)
	lawns._process(0.1)
	assert_false(lawns.is_processing())
	assert_eq(plot.mesh.get_surface_count(), 1, "a single opaque mesh for the block")
	assert_lte(plot.mesh.surface_get_array_len(0), 300)
	assert_gt(plot.mesh.get_aabb().end.y, Garden.PLATE_TOP)
	assert_almost_eq(lawns.ground_lift(COURT, edge), plot.mesh.get_aabb().end.y, 0.001)
	assert_eq(lawns.ground_lift(COURT, center), 0.0, "resident walks on the path")
	assert_eq(lawns.ground_lift(COURT, center + Vector2(8.15, 8.15)), 0.0, "rounded corner")
	assert_true(lawns.find_children("*", "CollisionObject3D", true, false).is_empty())
	var flowers := plot.get_child(0) as MultiMeshInstance3D
	assert_true(flowers.visible)
	assert_gt(flowers.multimesh.instance_count, 0)
	assert_not_null(flowers.multimesh.mesh)
	var expected := plot.mesh.get_aabb()
	life = TownLife.attach(vs, grid, cells, 0)
	lawns = Lawns.attach(vs, life)
	life._process(0.1)
	lawns._process(0.1)
	assert_eq(lawns.get_child_count(), 1)
	plot = lawns.get_child(0) as MeshInstance3D
	assert_eq(plot.mesh.get_aabb(), expected)
	assert_false(lawns.is_processing(), "loaded repairs are already settled")
	cells.set_state(last, 0)
	cells.set_junk(last, 1.0)
	life._process(1.0)
	assert_eq(lawns.get_child_count(), 0, "loading an earlier survey removes unearned plots")
	assert_eq(lawns.ground_lift(COURT, edge), 0.0)


func test_residents_walk_on_a_low_soil_bed_away_from_the_kit_plates() -> void:
	var vs := _site()
	var key := Vector2i(0, -2)
	var center := Vector2(key) * CityLayout.PITCH
	var life := TownLife.new()
	var lawns := Lawns.attach(vs, life)
	lawns._build(key)
	var plot := lawns.get_child(0) as MeshInstance3D
	var y: float = lawns.ground_lift(key, center + Vector2(5, 5))
	assert_almost_eq(y, plot.mesh.get_aabb().end.y, 0.001)
	assert_between(y, 0.01, Garden.PLATE_TOP)
	assert_eq(lawns.ground_lift(key, center + Vector2(0.95, 5)), 0.0)
	assert_eq(lawns.ground_lift(key, center + Vector2(12, 3)), 0.0)
	life.free()
	vs.free()


func test_shop_paths_join_the_pavement_and_stop_at_walls_and_the_shore() -> void:
	var vs := _site()
	vs.city = CityView.new()
	vs.add_child(vs.city)
	vs.city.cell_fn = func(_x: float, _z: float) -> int: return 0
	vs.city.ground_material = StandardMaterial3D.new()
	var life := TownLife.new()
	var lawns := Lawns.attach(vs, life)
	var key := Vector2i.LEFT
	lawns._build(key)
	var plot: Lawns.Plot = lawns._plots[key]
	var path := plot.get_node_or_null("GardenWalk") as MeshInstance3D
	assert_not_null(path)
	if path:
		assert_same(path.material_override, vs.city.ground_material)
		assert_true(path.get_meta("no_collide"))
		assert_almost_eq(lawns.ground_lift(key, plot.court.get_center()), 0.02, 0.001)
		for building: Dictionary in vs.layout.blocks[key].buildings:
			assert_false(plot.court.intersects(building.rect))
		var centre := plot.court.get_center()
		lawns._changed(key, false)
		vs.water = func(x:float, z:float) -> bool: return Vector2(x, z).distance_to(centre) < 1.6
		lawns._build(key)
		if lawns._plots.has(key):
			assert_false(lawns._plots[key].has_node("GardenWalk"))
	life.free()
	vs.free()


func test_stack_works_corner_opens_only_after_the_last_cell_and_survives_continue() -> void:
	const KEY := Vector2i(-2, 2)
	var grid := SphereGrid.for_freq(8)
	var vs := VerdanceSite.new()
	vs.position = Vector3.UP * grid.radius_m
	vs.town_r = VerdanceSite.HUB_TOWN_R
	vs.kind = "industrial"
	vs.layout = CityLayout.new(4471, VerdanceSite.START_EXTENT)
	vs._town_layout()
	assert_false(vs.layout.blocks.has(KEY), "the factory layout ends at the bend")
	vs.city = CityView.new()
	vs.add_child(vs.city)
	vs.city.cell_fn = func(_x: float, _z: float) -> int: return 0
	vs.city.ground_material = StandardMaterial3D.new()
	add_child_autofree(vs)
	var cells := SphereCells.new(grid.cell_count())
	var life := TownLife.attach(vs, grid, cells, 4)
	var lawns := Lawns.attach(vs, life)
	for i: int in 12:
		life._process(0.1)
	assert_eq(life.edge_courts.size(), 4)
	assert_true(life.edge_courts.has(KEY))
	if not life.edge_courts.has(KEY):
		return
	var last := -1
	for cell: int in life._cells_of[KEY]:
		if life._owner[cell] == KEY and last < 0:
			last = cell
		else:
			cells.set_junk(cell, 0.0)
	assert_gte(last, 0)
	life._process(3.0)
	lawns._process(0.1)
	assert_false(lawns._plots.has(KEY))
	cells.set_junk(last, 0.0)
	for pass_id: int in 2:
		if pass_id == 1:
			var survey := cells.to_dict()
			cells = SphereCells.new(grid.cell_count())
			assert_true(cells.apply_dict(survey))
			life = TownLife.attach(vs, grid, cells, 4)
			lawns = Lawns.attach(vs, life)
		for i: int in 30:
			life._process(0.5)
			lawns._process(0.5)
		assert_true(life.is_repaired(KEY))
		assert_true(lawns._plots.has(KEY))
		var plot: Lawns.Plot = lawns._plots[KEY]
		assert_eq(plot.beds.size(), 4)
		assert_true(plot.has_node("GardenWalk"))
		assert_not_null(plot.canopy)
		if plot.canopy:
			assert_true(plot.canopy.visible)
			var trees := plot.canopy.multimesh
			assert_eq(trees.instance_count, 2)
			var roots := Lawns._roots(plot, KEY)
			assert_eq(roots.size(), trees.instance_count)
			for i: int in roots.size():
				assert_gt(lawns.ground_lift(KEY, roots[i]), 0.02, "trunks stay on grass")
				if DisplayServer.get_name() != "headless":
					var root := trees.get_instance_transform(i).origin
					assert_eq(Vector2(root.x, root.z), roots[i])
		assert_eq(lawns.ground_lift(KEY, plot.court.get_center()), 0.02)
		for bed: Rect2 in plot.beds:
			assert_lt((bed.get_center().abs() + bed.size * 0.5).length(), vs.town_r)
			assert_gt(lawns.ground_lift(KEY, bed.get_center()), 0.02)
		assert_false(vs.layout.blocks.has(KEY), "the roads and building rolls stay untouched")
	vs.water = func(x: float, z: float) -> bool: return x < -65.0 and z > 65.0
	life = TownLife.attach(vs, grid, cells, 4)
	assert_false(life.edge_courts.has(KEY))
	vs.water = Callable()
	var ground := SphereTerrain.new(grid)
	ground.service_clear_m = 4.0
	ground.service_normal = Vector3(1, 0, 1).normalized()
	ground.service_mid = Vector3.UP
	ground.service_limit = 0.0
	vs.globe_ctx = {"terrain": ground, "xf": vs.global_transform}
	life = TownLife.attach(vs, grid, cells, 4)
	assert_false(life.edge_courts.has(KEY), "leave the road from the other town clear")


const Gardens := preload("res://planet/sites/town_gardens.gd")


func test_every_open_lot_gets_all_four_gardens_and_its_crossing_stays_free() -> void:
	var vs := _site()
	var ctx := TownGreen.context_of(vs)
	var beds := Lawns.plan(vs, COURT, ctx)
	assert_eq(beds.size(), 4)
	var kinds: Dictionary = {}
	for i: int in 4:
		kinds[Gardens.kind_of(COURT, i)] = true
	assert_eq(kinds.size(), 4)
	var garden: Node3D = autofree(Gardens.build(vs, COURT, beds, 0.05, ctx, true))
	var mesh: Mesh = (garden.get_node("Planting") as MeshInstance3D).mesh
	assert_lte(mesh.get_surface_count(), 4, "a lot is a handful of draws")
	assert_lt(mesh.get_faces().size() / 3, 9000)
	assert_not_null(garden.get_node_or_null("Petals"))
	var centre := Vector2(COURT) * CityLayout.PITCH
	var solids: int = 0
	for cs: Node in garden.find_children("*", "CollisionShape3D", true, false):
		var at: Vector3 = (cs as CollisionShape3D).position
		var off := (Vector2(at.x, at.z) - centre).abs()
		assert_gt(minf(off.x, off.y), Lawns.PATH_HALF, "nothing solid on the paths")
		solids += 1
	assert_gt(solids, 4, "trees, beds, basin and bench are solid")
	assert_null(Gardens.build(vs, Vector2i.ZERO, [] as Array[Rect2], 0.05, ctx, true), "the yard is Lumi's")
	vs.free()


func test_only_flat_whole_works_roofs_are_planted() -> void:
	var bd: Dictionary = {"style": "factory", "floors": 3, "ruined": false}
	assert_true(Gardens.roof_fits(bd))
	assert_false(Gardens.roof_fits(bd.merged({"ruined": true}, true)))
	assert_false(Gardens.roof_fits(bd.merged({"floors": 12}, true)))
	assert_false(Gardens.roof_fits(bd.merged({"style": "apartments"}, true)), "it may have a pitched slate roof")

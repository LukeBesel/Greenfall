extends GutTest
## Two neighbouring kit fronts and one bare roof beyond the detailed streets.
## Exercise real inserts and TownLife's cell ownership without streaming a world.

const EAST := Vector2i.RIGHT
const WEST := Vector2i.LEFT
const FAR := Vector2i(2, 0)
const STOREYS := 5
const BAYS := 6


func test_flush_kerb_clears_asphalt_without_raising_the_walk_or_touching_paint() -> void:
	var city: CityView = autofree(CityView.new())
	city.flush_walks = true
	city.cell_fn = func(_x: float, _z: float) -> int: return -1
	city.water_fn = func(_x: float, _z: float) -> bool: return false
	city.layout = CityLayout.new(4471, CityLayout.PITCH)
	city._curb_mat = StandardMaterial3D.new()
	city._build_sidewalks(city.layout.blocks[Vector2i.ZERO]["rect"])
	var curb: Mesh
	for node: GeometryInstance3D in city._static.flush(city):
		var mi := node as MeshInstance3D
		if mi.material_override == city._curb_mat:
			curb = mi.mesh
		else:
			assert_almost_eq(mi.mesh.get_aabb().end.y, 0.02, 0.0001)
	assert_true(city.find_children("*", "StaticBody3D", true, false).is_empty())
	assert_not_null(curb)
	assert_eq(CoplanarAudit.audit(CoplanarAudit.tris_of(curb))["pairs"], 0, "no doubled tops at the corners")

	var site: VerdanceSite = autofree(VerdanceSite.new())
	var asphalt := SurfaceTool.new()
	asphalt.begin(Mesh.PRIMITIVE_TRIANGLES)
	site._road_quad(asphalt, 0, 18.0, -1.5, 1.5, CityLayout.ROAD_W * 0.5 + 0.2, 54.0)
	var road := asphalt.commit().get_aabb()
	var marks: StreetFurniture = autofree(StreetFurniture.new())
	marks._paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	marks._quad(Vector2(18, 0), Vector2.DOWN, 1.3, 0.28, Color.WHITE)
	var paint := marks._paint.commit().get_aabb()
	var top := curb.get_aabb().end.y
	assert_lt(road.position.x, curb.get_aabb().end.x, "asphalt extends under the kerb")
	assert_gt(top, road.end.y + CoplanarAudit.TOL, "stone is visible over the asphalt")
	assert_lt(top, paint.position.y - CoplanarAudit.TOL, "separate from the road paint")


func _parking_street(seed_v: int) -> StreetFurniture:
	var street: StreetFurniture = autofree(StreetFurniture.new())
	street.layout = CityLayout.new(seed_v, 72.0)
	street._rng.seed = seed_v + 9091
	street._body = PropColliders.body(street)
	street.goal_r = 18.0
	return street


func test_sliding_a_wreck_leaves_room_between_bumpers_and_off_the_crosswalk() -> void:
	for axis in 2:
		var street := _parking_street(4471)
		var control := _parking_street(4471)
		var along := Vector2.RIGHT if axis == 0 else Vector2.DOWN
		var origin := Vector2(36.0, 14.75) if axis == 0 else Vector2(14.75, -36.0)
		var yaw := PI * 0.5 if axis == 0 else 0.0
		# Two neighbours, a third slid too near the pair and one across the zebra.
		var slots := [-6.5, 0.0, 4.2, 9.5]
		for i in slots.size():
			street._car(origin + along * float(slots[i]), yaw, axis)
			control._car(origin + along * (i * 8.0), yaw)
		assert_eq(street._parking.cars.size(), 2)
		assert_eq(street.prop_rects.size(), 2)
		assert_eq(street._body.get_child_count(), 2)
		assert_eq(street._rng.state, control._rng.state, "later blocks keep the same seed sequence")
		if street.prop_rects.size() == 2:
			assert_true(street.prop_rects[0].get_center().is_equal_approx(origin - along * 6.5))
			assert_true(street.prop_rects[1].get_center().is_equal_approx(origin))


func test_marked_approach_keeps_bumpers_off_stop_line_without_emptying_other_kerb() -> void:
	var junction := Vector2(18, 18)
	for arm: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		var axis := 0 if arm.x != 0.0 else 1
		var side := Vector2(-arm.y, arm.x) * StreetFurniture.PARKING_OFFSET
		var yaw := PI * 0.5 if axis == 0 else 0.0
		for gap: float in [-0.1, 0.2, 0.45]:
			var street := _parking_street(4471)
			street._paint.begin(Mesh.PRIMITIVE_TRIANGLES)
			await street._road_paint()
			var control := _parking_street(4471)
			control._rng.state = street._rng.state
			var kind := street._rng.randi() % 3
			street._rng.state = control._rng.state
			# The stripe ends at 8.76 m. All three cases clear the zebra at 7.90 m.
			var centre: Vector2 = junction + arm * (8.76 + gap + StreetFurniture.Parked.LENGTH[kind] * 0.5 + 0.1)
			for sign_side: float in [1.0, -1.0]:
				street._car(centre + sign_side * side, yaw, axis)
				control._car(centre + sign_side * side, yaw, axis)
			assert_eq(control._parking.cars.size(), 2, "both slots fit without the line")
			var expected := 1 if gap < 0.4 else 2
			assert_eq(street._parking.cars.size(), expected, "arm %s, clearance %.2f" % [arm, gap])
			assert_eq(street.prop_rects.size(), expected)
			assert_eq(street._body.get_child_count(), expected)
			assert_eq(street._rng.state, control._rng.state)
			if not street._parking.cars.is_empty():
				assert_eq(street._parking.cars.back(), control._parking.cars.back(), "same opposite vehicle and repair block")


func test_skewed_vehicles_leave_the_pavement_clear_after_repairs() -> void:
	for axis in 2:
		var street := _parking_street(4471)
		var lot := _parking_street(4471)
		for i in 8:
			var p := Vector2(6.1 + 36.0 * i, 14.75)
			if axis == 1:
				p = Vector2(p.y, p.x)
			var yaw := (PI * 0.5 if axis == 0 else 0.0) + (0.48 if i % 2 else -0.48)
			street._car(p, yaw, axis)
			lot._car(p, yaw)
		assert_eq(street.prop_rects.size(), 8)
		assert_eq(street._rng.state, lot._rng.state)
		for rect: Rect2 in street.prop_rects:
			assert_gt(rect.position[1 - axis], StreetFurniture.KERB + 0.09)
		assert_lt(lot.prop_rects[0].position[1 - axis], StreetFurniture.KERB, "lot angles survive")


func test_seeded_yards_leave_a_passage_between_rotated_cars_and_rebuild_the_same_spaces() -> void:
	var street := _parking_street(4471)
	var repeat := _parking_street(4471)
	for layout: StreetFurniture in [street, repeat]:
		layout.obstacles.append(Vector2(36.0, 12.8))
		await layout._park_wrecks()
	assert_eq(street.prop_rects, repeat.prop_rects)
	assert_eq(street.obstacles.size(), street._parking.cars.size() + 1, "empty bays do not block regrowth")
	assert_eq(street._body.get_child_count(), street._parking.cars.size())
	assert_gt(street.prop_rects.size(), 20, "keep parked groups across the grid")
	for i in street.prop_rects.size():
		var space := street.prop_rects[i].grow(StreetFurniture.KERB_PASS_M)
		for j in i:
			if space.intersects(street.prop_rects[j]):
				fail_test("tight parking at %s and %s" % [street.prop_rects[i], street.prop_rects[j]])
				return


func test_oblique_view_beside_downpipe_hits_the_corner_before_the_room() -> void:
	var city: CityView = autofree(CityView.new())
	await city._load_kit(CityView.APT)
	await city._load_kit(CityView.FAC)
	for front: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var f := Vector3(front.x, 0, front.y)
		var a := Vector3(front.y, 0, -front.x)
		var r := Rect2(-6, -6, 12, 12)
		for style: String in ["factory", "apartments"]:
			var g := BuildingDetail.Geo.new()
			city._body = g
			city._det = BuildingDetail.Geo.new()
			city._build_building(EAST, {"rect": r, "face": front, "bays": 4, "floors": 3,
				"style": style, "seed": 4539})
			assert_eq(CoplanarAudit.audit(g.v)["pairs"], 0, "no overlap where the side wall meets its return")
			for side: Vector3 in [a, -a]:
				for depth: float in [0.02, 0.22, 0.39]:
					var corner := f * (6.0 - depth) + side * 6.0 + Vector3.UP * 1.3
					var eye := corner + side + f
					var closed := false
					for i: int in range(0, g.v.size(), 3):
						if g.n[i] != side or int(g.c[i].a * 16.0) != BuildingDetail.K_PLAIN:
							continue
						var hit: Variant = Geometry3D.ray_intersects_triangle(eye, corner - eye, g.v[i], g.v[i + 1], g.v[i + 2])
						if hit != null and corner.is_equal_approx(hit):
							closed = true
							break
					assert_true(closed, "%s corner %s" % [style, corner])


func test_intact_roof_keeps_its_equipment_and_loses_only_the_scattered_junk() -> void:
	var kit := BuildingDetail.new()
	var r := Rect2(0, 0, 18, 15)
	var old := BuildingDetail.Geo.new()
	var shared := BuildingDetail.Geo.new()
	kit.rng.seed = 4471
	kit.dress_roof(shared, old, r, 15.0, STOREYS, true)
	var equipment := BuildingDetail.Geo.new()
	var kept := BuildingDetail.Geo.new()
	kit.rng.seed = 4471
	kit.roof_damage = BuildingDetail.Geo.new()
	kit.dress_roof(kept, equipment, r, 15.0, STOREYS, true)
	assert_eq(shared.v, kept.v, "roof equipment never moves")
	assert_gt(equipment.tri_count(), 0)
	assert_gt(kit.roof_damage.tri_count(), 0)
	assert_eq(old.v, equipment.v + kit.roof_damage.v, "the original seeded roof is unchanged before cleanup")


func _site(grid: SphereGrid, pieces: Dictionary = {}) -> VerdanceSite:
	var site := VerdanceSite.new()
	site.position = Vector3.UP * grid.radius_m
	site.layout = CityLayout.new(4471, CityLayout.PITCH)
	site.layout.blocks.clear()
	var city := CityView.new()
	site.city = city
	city.layout = site.layout
	city.flush_walks = true
	city.proxy_collide = true
	site.add_child(city)
	add_child_autofree(site)
	await city._load_kit(CityView.APT)
	await city._load_kit(CityView.FAC)
	for key: Vector2i in [EAST, WEST, FAR]:
		var center := Vector2(key) * CityLayout.PITCH
		var b := {"type": CityLayout.Block.BUILDINGS, "rect": Rect2(center - Vector2(12, 12), Vector2(24, 24)), "buildings": [
			{"rect": Rect2(center - Vector2(9, 4.5), Vector2(18, 9)), "face": Vector2.UP, "bays": BAYS,
			"floors": STOREYS, "style": "factory" if key == WEST else "apartments", "seed": 4539, "ruined": true}]}
		site.layout.blocks[key] = b
		await city._build_block(key, b)
	# Keep the same CPU transform lists that the collision audit reads.
	for tag: String in city._batches:
		pieces[tag] = city._batches[tag]
	await city._flush_batches()
	await city._static.flush_async(city)
	return site


func _front(city: CityView, key: Vector2i) -> Array:
	var shown := []
	for tag: String in city._facades:
		var batch: CityView.FacadeBatch = city._facades[tag]
		assert_eq(batch.mesh.visible_instance_count, batch.shown.size())
		for xf: Transform3D in batch.shown:
			if city.layout.block_key_at(xf.origin.x, xf.origin.z) == key:
				shown.append([tag, xf])
	return shown


func _finish(life: TownLife, key: Vector2i, leave_one: bool = false) -> int:
	var last := -1
	for i: int in life._cells_of[key]:
		if life._owner[i] == key:
			if leave_one and last == -1:
				last = i
			else:
				life.cells.set_junk(i, 0.0)
	return last


func test_repaired_lanterns_stand_on_the_same_feet_and_fit_glass_only_on_their_block() -> void:
	var grid := SphereGrid.for_freq(8)
	var site := VerdanceSite.new()
	site.position = Vector3.UP * grid.radius_m
	site.layout = CityLayout.new(4471, CityLayout.PITCH)
	for key: Vector2i in site.layout.blocks.keys():
		if key not in [EAST, WEST]:
			site.layout.blocks.erase(key)
	var city := CityView.new()
	site.city = city
	city.layout = site.layout
	site.add_child(city)
	add_child_autofree(site)
	city._props.cell = CityLayout.PITCH * 2.0
	var foot := Vector3(CityLayout.PITCH, 0.02, 2.0)
	var other := Vector3(-foot.x, foot.y, foot.z)
	var yaw := 1.26
	# An eastern batch with an intact neighbour, a single western post
	# with the historic short collider, and a forbidden service lane.
	city._mesh_prop("street_lamp", foot, yaw, true, 1.0, 0.16)
	city._mesh_prop("street_lamp", foot + Vector3.RIGHT * 4.0, yaw, true)
	city._mesh_prop("street_lamp", other, yaw, true, 1.0, -0.18, 1.280118)
	city.road_clear = func(_p: Vector2, _r: float) -> bool: return true
	assert_false(city._mesh_prop("street_lamp", other + Vector3.BACK, yaw, true, 1.0, 0.17))
	var props := await city._props.flush_async(city)
	city._bind_lanterns(props)
	var bars := city._prop_body.get_children()
	assert_eq(bars.size(), 3)
	var batch: MultiMeshInstance3D = city._bent[EAST][0].node
	var single: MeshInstance3D = city._bent[WEST][0].node
	var panes := city.get_node("RepairedLanterns") as MultiMeshInstance3D
	var frames: Array = batch.get_meta("inst_xf")
	var old := frames.duplicate()
	var old_single := single.transform
	assert_eq(panes.multimesh.instance_count, 2)
	assert_eq(panes.multimesh.visible_instance_count, 0)
	assert_true(LightAudit.scan(city).is_empty())

	var cells := SphereCells.new(grid.cell_count())
	var life := TownLife.attach(site, grid, cells, 0)
	life._process(0.1)
	var last := _finish(life, EAST, true)
	life._process(3.0)
	city._process(3.0)
	assert_eq(frames, old)
	cells.set_junk(last, 0.0)
	life._process(3.0)
	city._process(3.0)
	assert_true((frames[0] as Transform3D).is_equal_approx(Transform3D(Basis(Vector3.UP, yaw), foot)))
	assert_eq(frames[1], old[1])
	assert_eq(single.transform, old_single)
	assert_eq(panes.multimesh.visible_instance_count, 1)
	var head: Transform3D = panes.get_meta("inst_xf")[0]
	assert_true(head.origin.is_equal_approx(foot + Vector3.UP * CityView.StreetLantern.HEAD_Y))
	assert_eq(LightAudit.scan(city).size(), 1)

	# Load a different recovered block on the same site. Both the
	# multi-instance and single-instance paths must use the new cells.
	var loaded := SphereCells.new(grid.cell_count())
	for i: int in life._cells_of[WEST]:
		loaded.set_junk(i, 0.0)
	var back := TownLife.attach(site, grid, loaded, 0)
	back._process(0.1)
	assert_eq(frames, old)
	assert_true(single.transform.is_equal_approx(Transform3D(Basis(Vector3.UP, yaw), other)))
	assert_eq(panes.multimesh.visible_instance_count, 1)
	head = panes.get_meta("inst_xf")[0]
	assert_true(head.origin.is_equal_approx(other + Vector3.UP * CityView.StreetLantern.HEAD_Y))
	assert_eq(city._prop_body.get_children(), bars)


func _assert_whole(city: CityView, kit: String, pieces: Dictionary) -> void:
	var walls := {}
	var crowns := 0
	var doors := 0
	for tag: String in pieces:
		if not tag.begins_with(kit + "|"):
			continue
		var part := tag.get_slice("|", 1)
		for xf: Transform3D in pieces[tag]:
			if part.begins_with("crown_"):
				crowns += 1
				assert_eq(xf.origin.y, STOREYS * CityView.FLOOR_H, "no low coping through an upper window")
			if not part.begins_with("wall_"):
				continue
			assert_false(walls.has(xf), "a single wall per bay")
			walls[xf] = true
			var insert := part.trim_prefix("wall_")
			if city._kit[kit].has(insert):
				assert_eq(pieces.get(kit + "|" + insert, []).count(xf), 1, "one matching %s" % insert)
				if insert.begins_with("door_"):
					doors += 1
	assert_gt(doors, 0)
	assert_eq(walls.size(), STOREYS * BAYS)
	assert_eq(crowns, BAYS)


func test_side_by_side_repairs_close_the_correct_openings_in_both_kits() -> void:
	var grid := SphereGrid.for_freq(8)
	var pieces := {}
	var site := await _site(grid, pieces)
	var life := TownLife.attach(site, grid, SphereCells.new(grid.cell_count()), 0)
	life._process(0.1)
	var dirty := _front(site.city, EAST)
	var motion := Settings.reduced_motion
	Settings.reduced_motion = false
	_finish(life, EAST)
	life._process(TownLife.REPAIR_S * 0.3)
	site.city._process(0.1)
	assert_eq(_front(site.city, EAST), dirty, "leave the broken shape until the wash reaches it")
	life._process(TownLife.REPAIR_S * 0.3)
	site.city._process(0.1)
	_assert_whole(site.city, CityView.APT, pieces)
	Settings.reduced_motion = true
	_finish(life, WEST)
	life._process(0.6)
	Settings.reduced_motion = motion
	_assert_whole(site.city, CityView.FAC, pieces)
	assert_false(site.city.is_processing(), "reduced motion needs no follow-up tick")


## What there is to bump into: the camera's panels over the hoods have no body.
func _solid(city: CityView) -> Array[Node]:
	return city.find_children("*", "CollisionShape3D", true, false).filter(func(n: Node) -> bool: return n.get_parent() is CollisionObject3D)


func test_last_cell_refits_the_kit_and_removes_only_that_blocks_roof_damage() -> void:
	var grid := SphereGrid.for_freq(8)
	var site := await _site(grid)
	var city := site.city
	var cells := SphereCells.new(grid.cell_count())
	var life := TownLife.attach(site, grid, cells, 0)
	life._process(0.1)
	var before := _front(city, EAST)
	var west := _front(city, WEST)
	var shapes := _solid(city)
	assert_eq(shapes.size(), 3)
	var far: MeshInstance3D = city._caps[FAR].node
	var east: MeshInstance3D = city._caps[EAST].node
	var low := east.mesh
	assert_true(far.visible)
	var last := _finish(life, EAST, true)
	assert_gte(last, 0)
	life._process(3.0)
	city._process(3.0)
	assert_eq(_front(city, EAST), before)
	assert_same(east.mesh, low)
	cells.set_junk(last, 0.0)
	life._process(3.0)
	city._process(3.0)
	var rebuilt := _front(city, EAST)
	assert_gt(rebuilt.size(), before.size())
	assert_eq(_front(city, WEST), west, "the neighbouring factory stays broken")
	assert_true(far.visible)
	assert_same(east.mesh, city._caps[EAST].clean)
	assert_gt(east.mesh.get_aabb().end.y, STOREYS * CityView.FLOOR_H)
	assert_false(city.is_processing(), "no update loop between repairs")

	_finish(life, FAR)
	life._process(3.0)
	city._process(3.0)
	assert_false(far.visible, "the exposed ironwork, black patch and debris are gone")
	assert_eq(_solid(city), shapes)
	for shape: CollisionShape3D in shapes:
		var box := shape.shape as BoxShape3D
		assert_eq(shape.position.y + box.size.y * 0.5, STOREYS * CityView.FLOOR_H)

	var saved := cells.to_dict()
	cells.set_state(last, 0)
	cells.set_junk(last, 1.0)
	life._process(3.0)
	city._process(3.0)
	assert_same(east.mesh, low)
	assert_eq(_front(city, EAST), before, "a reversal restores the exact seeded gaps")
	var back := await _site(grid)
	var loaded := SphereCells.new(grid.cell_count())
	assert_true(loaded.apply_dict(saved))
	var resume := TownLife.attach(back, grid, loaded, 0)
	resume._process(0.1)
	assert_eq(_front(back.city, EAST), rebuilt, "Continue needs no second clean or animation")
	assert_eq(_front(back.city, WEST), west)
	assert_false(back.city._caps[FAR].node.visible)


func test_low_draws_all_rooflines_in_one_mesh_and_repairs_them_too() -> void:
	var was: int = Settings.quality
	Settings.quality = Settings.Quality.LOW
	var grid := SphereGrid.for_freq(8)
	var site := await _site(grid)
	var city := site.city
	var cells := SphereCells.new(grid.cell_count())
	var life := TownLife.attach(site, grid, cells, 0)
	life._process(0.1)
	city._share_roofs()
	var far: MeshInstance3D = city._caps[FAR].node
	assert_eq(far.layers, 0, "drawn by the shared mesh")
	assert_true(city._roofs.visible)
	var points: int = _points(city._roofs.mesh)
	var broken: int = _points(city._caps[FAR].broken)
	_finish(life, FAR)
	life._process(3.0)
	city._process(3.0)
	assert_false(far.visible)
	assert_eq(_points(city._roofs.mesh), points - broken, "the repaired block's damage is gone from it")
	Settings.quality = Settings.Quality.HIGH
	Settings.changed.emit()
	assert_false(city._roofs.visible)
	assert_eq((city._caps[EAST].node as MeshInstance3D).layers, 1)
	Settings.quality = was as Settings.Quality
	Settings.changed.emit()


func _points(mesh: Mesh) -> int:
	return (mesh as ArrayMesh).surface_get_array_len(0)


func test_traffic_light_hangs_from_arm_and_lenses_face_out_of_housing() -> void:
	var furniture: StreetFurniture = autofree(StreetFurniture.new())
	furniture._body = PropColliders.body(furniture)
	furniture._rng.seed = 319
	var saved := furniture._rng.state
	var tilted := furniture._rng.randf() < 0.2
	furniture._rng.state = saved
	furniture._traffic_light(Vector2.ZERO, Vector2.UP)
	var unbend := Basis(Vector3.RIGHT, deg_to_rad(9.0) if tilted else 0.0)
	var mesh := furniture._builder(Vector2.ZERO)
	var vertices: PackedVector3Array = mesh.surf.paint[0]
	var indices: PackedInt32Array = mesh.surf.paint[4]
	var supported := false
	for i: int in range(0, indices.size(), 3):
		var top := -INF
		var bottom := INF
		for j: int in 3:
			var v := unbend * vertices[indices[i + j]]
			if absf(v.z + 3.9) < 0.1 and absf(v.x) < 0.1:
				top = maxf(top, v.y)
				bottom = minf(bottom, v.y)
		if bottom < 4.125 and top > 4.49:
			supported = true
			break
	assert_true(supported, "a triangle actually bridges the housing and arm")
	var front := INF
	for v: Vector3 in mesh.surf.trim[0]:
		front = minf(front, (unbend * v).z)
	assert_lt(front, -4.05, "lens projects through the housing")


func test_corner_signals_show_all_three_lenses_to_each_stop_line() -> void:
	for corner: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]:
		for bent: bool in [false, true]:
			var furniture: StreetFurniture = autofree(StreetFurniture.new())
			furniture._body = PropColliders.body(furniture)
			furniture._rng.seed = 319
			var saved := furniture._rng.state
			while (furniture._rng.randf() < 0.2) != bent:
				saved = furniture._rng.state
			furniture._rng.state = saved
			var centre := corner * (CityLayout.PITCH * 0.5 - 12.85)
			furniture._traffic_light(Vector2.ZERO, centre)
			var builder := furniture._builder(Vector2.ZERO)
			var mesh := builder.commit().generate_triangle_mesh()
			var diagonal := Vector3(corner.x, 0, corner.y).normalized()
			var bend := Basis(diagonal.cross(Vector3.UP), deg_to_rad(-9.0) if bent else 0.0)
			# As in _road_paint, each approach has its stop line 2.2 m
			# off the road centre. The other road runs beside the pole.
			var high := Vector3(0, 0, corner.y) if corner.x == corner.y else Vector3(corner.x, 0, 0)
			var low := high.cross(Vector3.UP)
			for face: Vector3 in [high, low]:
				var across := face.cross(Vector3.UP)
				var eye := Vector3(centre.x, 1.5, centre.y) + face * 8.6 + across * 2.2
				var head := diagonal * 3.9 + Vector3.UP * 3.65 if face == high else low * 0.23 + Vector3.UP * 2.6
				for dy: float in [-0.3, 0.0, 0.3]:
					# Aim just off the centre vertex of the circular lens.
					var lens := bend * (head + face * 0.19 + across * 0.012 + Vector3.UP * (dy + 0.02))
					var hit := mesh.intersect_segment(eye, lens + eye.direction_to(lens) * 0.1)
					var point: Vector3 = hit.get("position", Vector3.ZERO)
					assert_lt(point.distance_to(lens), 0.002, "clear lens from %s at corner %s, bent %s" % [face, corner, bent])
			var rear := INF
			for v: Vector3 in builder.surf.paint[0]:
				var p := bend.inverse() * v
				if absf(p.y - 2.6) < 0.48:
					rear = minf(rear, p.dot(low))
			assert_almost_eq(rear, 0.08, 0.001, "the housing rests against the 9 cm post")

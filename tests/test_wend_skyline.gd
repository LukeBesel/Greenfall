extends GutTest
## The low line along the Wend and the higher centre behind it. An existing
## save and a fresh city use the same streets, piers, lots and pickup mask.

const RIVER := {"T": Vector2.DOWN, "N": Vector2.RIGHT, "D": 205.0,
	"straight": 90.0, "A": 0.0, "L": 520.0}


func _house(p: Vector2, s: int, width: float = 12.0) -> Dictionary:
	var size := Vector2(width, 10.85)
	return {"rect": Rect2(p - size * 0.5, size), "face": Vector2.UP, "bays": int(width / 3.0),
		"seed": s, "style": "apartments", "floors": 7, "trim": s % 2, "ruined": false}


func test_both_parts_of_the_east_bank_profile_share_one_centre_and_keep_the_same_lots() -> void:
	var shop := _house(Vector2(249, 6), 11)
	var works := _house(Vector2(288, 6), 17, 9.0)
	var clock := _house(Vector2(357, 6), 36)
	var core := _house(Vector2(373, 6), 29)
	var broken := _house(Vector2(354, -6), 14)
	broken["ruined"] = true
	var west := _house(Vector2(143, 6), 2)
	var cottage := _house(Vector2(504, 6), 3)
	cottage["floors"] = 1
	var before := {Vector2i(3, 0): [shop, works, west], Vector2i(5, 0): [clock, core, broken],
		Vector2i(7, 0): [cottage]}
	var saved := before.duplicate(true)
	TownOutskirts.plan_ward(before, RIVER)
	assert_true(shop["gable"])
	assert_between(int(shop["floors"]), 1, 3)
	assert_between(int(works["floors"]), 2, 5)
	assert_true(clock["clock"])
	assert_gt(int(core["floors"]), int(works["floors"]))
	assert_false(core.has("clock"))
	assert_false(broken.has("clock"))
	assert_eq(west, saved[Vector2i(3, 0)][2])
	assert_eq(cottage, saved[Vector2i(7, 0)][0])
	for tile: Vector2i in saved:
		assert_eq(before[tile].size(), saved[tile].size())
		for i: int in saved[tile].size():
			for field: String in ["rect", "face", "seed", "trim", "ruined", "bays"]:
				assert_eq(before[tile][i][field], saved[tile][i][field], field)
	TownOutskirts.plan_ward(saved, RIVER)
	assert_eq(before, saved, "same plan on reload")


func test_exposed_glass_is_a_facade_flag_and_keeps_existing_shop_and_damage_bits() -> void:
	var house := _house(Vector2.ZERO, 36)
	house["ruined"] = true
	var detail := BuildingDetail.new()
	var original := BuildingDetail.Geo.new()
	var bank := BuildingDetail.Geo.new()
	detail.proxy_building(house, original, BuildingDetail.Geo.new())
	house["river"] = true
	detail.proxy_building(house, bank, BuildingDetail.Geo.new())
	assert_eq(bank.v, original.v)
	var marked := 0
	for i: int in range(0, bank.v.size(), 3):
		var flags := int(original.u2[i].y)
		if int(bank.c[i].a * 16.0) == BuildingDetail.K_FACADE:
			flags |= BuildingDetail.F_RIVER
			marked += 1
		if flags != int(bank.u2[i].y):
			fail_test("unexpected change in the packed material at vertex %d" % i)
			return
	assert_gt(marked, 0)


func test_warehouse_and_clock_faces_have_no_coplanar_overlaps() -> void:
	var detail := BuildingDetail.new()
	for width: int in [6, 9, 12, 15]:
		for side: Vector2 in [Vector2.RIGHT, Vector2.DOWN]:
			var house := _house(Vector2.ZERO, 427 + width, width)
			house["face"] = side
			house["floors"] = 2
			house["gable"] = true
			var body := BuildingDetail.Geo.new()
			detail.proxy_building(house, body, BuildingDetail.Geo.new())
			assert_lt(body.tri_count(), 400)
			assert_eq(int(CoplanarAudit.audit(body.v)["pairs"]), 0)
			assert_eq(body.mesh().get_surface_count(), 1)
	var clock := _house(Vector2.ZERO, 36)
	clock["floors"] = 8
	clock["clock"] = true
	var tower := BuildingDetail.Geo.new()
	detail.proxy_building(clock, tower, BuildingDetail.Geo.new())
	assert_eq(int(CoplanarAudit.audit(tower.v)["pairs"]), 0)
	assert_lt(tower.tri_count(), 920)
	assert_eq(tower.mesh().get_surface_count(), 1)


func test_wharf_loft_opens_onto_the_river_and_keeps_the_street_entrance() -> void:
	# Two adjacent lots from the quay row. Only the outer one can use
	# the bare end wall for a shutter and hoist above the towpath.
	var quay := _house(Vector2(283.1, -5.475), 16)
	var adjacent := _house(Vector2(293.6, -5.475), 17, 9.0)
	var clock := _house(Vector2(357, 6), 36)
	var tiles := {Vector2i(4, 0): [quay, adjacent], Vector2i(5, 0): [clock]}
	TownOutskirts.plan_ward(tiles, RIVER)
	assert_eq(quay.get("loft"), Vector2.LEFT)
	assert_eq(quay["face"], Vector2.UP)
	assert_false(adjacent.has("loft"))
	assert_false(clock.has("loft"))
	var detail := BuildingDetail.new()
	var body := BuildingDetail.Geo.new()
	var trim := BuildingDetail.Geo.new()
	detail.proxy_building(quay, body, trim)
	var roof := float(quay["floors"]) * BuildingDetail.FLOOR_H
	var r: Rect2 = quay.rect
	var reaches_quay := false
	var crosses_party_wall := false
	for i: int in body.v.size():
		var p: Vector3 = body.v[i]
		if p.y > roof + 0.5:
			reaches_quay = reaches_quay or p.x < r.position.x - 0.5
			crosses_party_wall = crosses_party_wall or p.x > r.end.x + 0.1
	assert_true(reaches_quay, "the beam projects over the quay")
	assert_false(crosses_party_wall, "the beam does not pass through the neighbour")
	assert_lt(body.tri_count(), 240)
	detail.proxy_building(adjacent, body, trim)
	assert_eq(int(CoplanarAudit.audit(body.v)["pairs"]), 0)
	assert_eq(body.mesh().get_surface_count(), 1)


func _outskirts(grid: SphereGrid) -> TownOutskirts:
	var out := TownOutskirts.new()
	out.grid = grid
	out.cells = SphereCells.new(grid.cell_count())
	out.terrain = SphereTerrain.new(grid)
	out.terrain.set_noise(0.0, 0.1, 0.0, 0.1)
	out.R = grid.radius_m
	out.site_xf = Transform3D(Basis.IDENTITY, Vector3.UP * out.R)
	out.transform = out.site_xf
	out.stats = {"skipped_slope": 0, "skipped_wet": 0, "tiles": 0, "buildings": 0, "tallest": 0}
	add_child_autofree(out)
	return out


func _repair_mask(mesh: MeshInstance3D) -> int:
	return (mesh.material_override as ShaderMaterial).get_shader_parameter("street_repairs")


func test_garden_row_windows_start_at_the_house_foot_on_a_slope() -> void:
	assert_almost_eq(TownOutskirts.house_base(0.0, 0.41), 0.245, 0.001)
	assert_almost_eq(TownOutskirts.house_base(0.0, 3.6), 3.25, 0.001)
	var out := _outskirts(SphereGrid.for_freq(32))
	out.kind = "suburb"
	var home := _house(Vector2(180, 6), 16)
	home.floors = 2
	await out._build_tile(Vector2i(3, 0), [home], {})
	var tile := out.get_node("Tile_3_0")
	var walls := tile.get_node("Buildings") as MeshInstance3D
	var arrays := walls.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var flags: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var kinds: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var foot := INF
	var stone_top := -INF
	var height := 0.0
	for i: int in vertices.size():
		if (int(flags[i].y) & BuildingDetail.F_HOUSE) and flags[i].x < BuildingDetail.NO_WALL:
			if int(kinds[i].a * 16.0) == BuildingDetail.K_PLAIN:
				stone_top = maxf(stone_top, vertices[i].y)
				continue
			foot = minf(foot, vertices[i].y)
			height = maxf(height, uv[i].y)
	assert_true(is_finite(foot), "window surfaces use the detached house flag")
	assert_almost_eq(stone_top, foot + 0.05, 0.001, "the stone courses meet the house foot")
	assert_almost_eq(height, 2.0 * BuildingDetail.FLOOR_H, 0.001)
	var collider := tile.get_node("Body").get_child(0) as CollisionShape3D
	var size := (collider.shape as BoxShape3D).size
	assert_almost_eq(collider.position.y + size.y * 0.5, foot + height, 0.001)
	assert_eq(out.foot.size(), 1)
	var exclusion: Vector2 = out.foot[0][1].size
	assert_true(exclusion.is_equal_approx(Vector2(12.6, 11.45)), "unchanged litter exclusion")


func test_crew_repairs_only_the_finished_roofs_and_landing_restores_them() -> void:
	var out := _outskirts(SphereGrid.for_freq(32))
	var row := [_house(Vector2(180, 6), 16), _house(Vector2(216, 6), 24)]
	var next := [_house(Vector2(252, 6), 27)]
	for house: Dictionary in row + next:
		house.ruined = true
		house.river = true
	await out._build_tile(Vector2i(3, 0), row, {})
	await out._build_tile(Vector2i(4, 0), next, {})
	var tile := out.get_node("Tile_3_0") as Node3D
	var cap := tile.get_node("RoofDamage") as MeshInstance3D
	var neighbour := out.get_node("Tile_4_0/RoofDamage") as MeshInstance3D
	var walls := tile.get_node("Buildings") as MeshInstance3D
	var mesh := walls.mesh
	var footprints := out.foot.duplicate()
	var solids := tile.get_node("Body").get_children()
	assert_eq(footprints.size(), 3)
	assert_eq(solids.size(), 2)
	var top := 0.0
	for shape: CollisionShape3D in solids:
		top = maxf(top, shape.position.y + (shape.shape as BoxShape3D).size.y * 0.5)
	assert_almost_eq(top, cap.get_aabb().end.y, 0.02, "flight clearance includes the broken frames")
	var street := out._roof_cells[cap]
	assert_true(street.has(out.grid.cell_at(out._dir(180, 0))))
	assert_true(street.has(out.grid.cell_at(out._dir(216, 0))))
	for c: int in street:
		assert_false(out._roof_cells[neighbour].has(c), "each block has one owner")
	var crew: SphereCrew = autofree(SphereCrew.new())
	crew.cells = out.cells
	var last := street[-1]
	var dirty := out.cells.to_dict()
	for c: int in street:
		crew.work_cell(c, 0.06 if c == last else 0.0)
	out._process(0.5)
	assert_true(cap.visible, "the last street still has work")
	assert_eq(_repair_mask(walls), 1 << 2,
		"the west facade is repaired while its neighbour still has work")
	crew.work_cell(last, 0.05)
	out._process(0.5)
	assert_false(cap.visible)
	assert_true(neighbour.visible)
	assert_eq(_repair_mask(walls), 12)
	assert_eq(_repair_mask(out.get_node("Tile_4_0/Buildings")), 0)
	var repaired := walls.material_override
	assert_same(walls.mesh, mesh)
	assert_eq(out.foot, footprints)
	assert_eq(tile.get_node("Body").get_children(), solids)
	var saved := out.cells.to_dict()
	assert_true(out.cells.apply_dict(dirty))
	out._process(0.5)
	assert_true(cap.visible, "replacing the survey refreshes a loaded town")
	assert_eq(_repair_mask(walls), 0)
	var back := _outskirts(out.grid)
	assert_true(back.cells.apply_dict(saved))
	await back._build_tile(Vector2i(3, 0), row, {})
	assert_false((back.get_node("Tile_3_0/RoofDamage") as MeshInstance3D).visible, "no damaged frame on return")
	assert_eq(back.foot, footprints.slice(0, 2))
	assert_same((back.get_node("Tile_3_0/Buildings") as MeshInstance3D).material_override, repaired)


func test_low_draws_a_broken_roof_with_its_walls_until_a_street_is_repaired() -> void:
	var was: int = Settings.quality
	Settings.quality = Settings.Quality.LOW
	var out := _outskirts(SphereGrid.for_freq(32))
	var house := _house(Vector2(180, 6), 16)
	house.ruined = true
	house.river = true
	await out._build_tile(Vector2i(3, 0), [house], {})
	var walls := out.get_node("Tile_3_0/Buildings") as MeshInstance3D
	var cap := out.get_node("Tile_3_0/RoofDamage") as MeshInstance3D
	var tile: Variant = out._repair_tiles[0]
	assert_false(cap.visible)
	assert_same(walls.mesh, tile.joined)
	Settings.quality = Settings.Quality.HIGH
	Settings.changed.emit()
	assert_true(cap.visible, "two meshes on the other presets, as before")
	assert_same(walls.mesh, tile.plain)
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	for c: int in out._roof_cells[cap]:
		out.cells.set_junk(c, 0.0)
	out._process(0.5)
	assert_false(cap.visible)
	assert_same(walls.mesh, tile.plain, "the damage goes with the last street")
	Settings.quality = was as Settings.Quality
	Settings.changed.emit()


func test_each_street_repairs_its_own_windows_regardless_of_roof_damage() -> void:
	var out := _outskirts(SphereGrid.for_freq(32))
	var row: Array = []
	for x: int in [-252, -216]:
		for z: int in [-36, 0]:
			row.append(_house(Vector2(x, z), 36))
	await out._build_tile(Vector2i(-3, 0), row, {})
	var walls := out.get_node("Tile_-3_0/Buildings") as MeshInstance3D
	var trim := out.get_node_or_null("Tile_-3_0/Detail") as MeshInstance3D
	var crew: SphereCrew = autofree(SphereCrew.new())
	crew.cells = out.cells
	var expected := 0
	for lane: int in [1, 3, 0, 2]:
		var key := Vector2i(-7 + lane % 2, -1 + (lane >> 1))
		var land := out._street_cells(key)
		assert_gt(land.size(), 0)
		for cell: int in land:
			crew.work_cell(cell, 0.0)
		out._process(0.3)
		expected |= 1 << lane
		assert_eq(_repair_mask(walls), expected)
		if trim:
			assert_same(trim.material_override, walls.material_override)
	assert_same(walls.material_override, TownOutskirts.material(15))
	assert_eq(TownOutskirts.material().get_shader_parameter("street_repairs"), 0)


func test_street_masks_share_sky_and_dusk_without_using_instance_slots() -> void:
	var base := TownOutskirts.material()
	assert_false(base.shader.code.contains("instance uniform"), "city meshes must fit the Compatibility renderer")
	var sky := ShaderMaterial.new()
	sky.shader = preload("res://planet/orbit/orbit_sky.gdshader")
	var defaults := {}
	for m: ShaderMaterial in OutpostPad.loaded_decks() + [BuildingDetail.material(), base] + CleanTrail.extra_mats:
		defaults[m] = {}
		for key: String in ["pavement_horizon", "pavement_zenith", "pavement_sun"]:
			defaults[m][key] = m.get_shader_parameter(key)
	for key: String in ["life_flat", "life_night"]:
		defaults[base][key] = base.get_shader_parameter(key)
	for mask: int in 16:
		var mat := TownOutskirts.material(mask)
		assert_same(mat, TownOutskirts.material(mask))
		assert_eq(mat.get_shader_parameter("street_repairs"), mask)
	assert_eq(TownOutskirts.loaded_materials().size(), 16)
	var light := Vector3(0.42, 0.71, 0.0)
	TownOutskirts.set_lighting(light, 0.63)
	SphereWater._sync_streets(SphereWater.sky_params(sky, null))
	for m: ShaderMaterial in TownOutskirts.loaded_materials():
		assert_eq(m.get_shader_parameter("life_flat"), light)
		assert_almost_eq(float(m.get_shader_parameter("life_night")), 0.63, 0.001)
		for key: String in ["pavement_horizon", "pavement_zenith", "pavement_sun"]:
			assert_eq(m.get_shader_parameter(key), base.get_shader_parameter(key))
		defaults[m] = defaults[base]
	for m: ShaderMaterial in defaults:
		for key: String in defaults[m]:
			m.set_shader_parameter(key, defaults[m][key])


func test_flight_rays_clear_the_whole_clock_and_the_loft_ridge() -> void:
	var out := _outskirts(SphereGrid.for_freq(5, 100.0))
	var gable := _house(Vector2(249, 6), 11)
	var loft := _house(Vector2(283.1, -5.475), 16)
	var clock := _house(Vector2(357, 6), 36)
	var tiles := {Vector2i(3, 0): [gable], Vector2i(4, 0): [loft], Vector2i(5, 0): [clock]}
	TownOutskirts.plan_ward(tiles, RIVER)
	for k: Vector2i in tiles:
		await out._build_tile(k, tiles[k], {})
	assert_eq(out.foot.size(), 3)
	await get_tree().physics_frame
	for k: Vector2i in tiles:
		var tile := out.get_node("Tile_%d_%d" % [k.x, k.y]) as Node3D
		var mesh := tile.get_node("Buildings") as MeshInstance3D
		var roof := mesh.get_aabb().end.y
		var profile: Dictionary = tiles[k][0]
		assert_gt(roof, float(profile["floors"]) * BuildingDetail.FLOOR_H + (15.0 if profile.has("clock") else 1.4))
		var p: Vector2 = profile["rect"].get_center()
		var up := out._dir(p.x, p.y)
		var ground := out.terrain.ground(up)
		var ray := PhysicsRayQueryParameters3D.create(ground + up * 320.0, ground - up * 4.0)
		var hit := out.get_world_3d().direct_space_state.intersect_ray(ray)
		assert_false(hit.is_empty())
		if not hit.is_empty():
			assert_almost_eq(tile.to_local(hit["position"]).y, roof, 0.02)

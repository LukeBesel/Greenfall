extends GutTest
## The street fittings are local to the near kit, baked into the same two block batches.


func test_kit_room_sits_behind_the_glass_and_in_front_of_the_core() -> void:
	var detail := BuildingDetail.new()
	var r := Rect2(-8.3, 5.25, 15, 9)
	for face: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var body := BuildingDetail.Geo.new()
		var det := BuildingDetail.Geo.new()
		var origin: Vector2 = BuildingDetail.facade_frame(r, face)[0]
		body.uv = Vector2(86, 39)
		detail._kit_front(body, det, r, face, 6.0, false, 231)
		assert_eq(body.tri_count(), 2, "one interior panel per front")
		assert_eq(body.uv, Vector2(86, 39), "the next wall keeps its own bay grid")
		for i: int in body.v.size():
			var v: Vector3 = body.v[i]
			var depth: float = (origin - Vector2(v.x, v.z)).dot(face)
			assert_between(depth, 0.29, 0.34)
			assert_between(v.y, 0.0, 6.0)
			assert_eq(body.n[i], Vector3(face.x, 0, face.y))
			assert_eq(int(body.c[i].a * 16.0), BuildingDetail.K_ROOM)
			var start: float = origin.y if face.x != 0 else origin.x
			assert_almost_eq(fposmod(start + body.u[i].x + 0.1, BuildingDetail.BAY), 0.1, 0.001)


func test_street_fittings_stay_on_the_facade_in_one_culled_batch() -> void:
	var detail := BuildingDetail.new()
	var r := Rect2(-8, -4, 12, 9)
	var plants: bool = false
	for face: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var frame: Array = BuildingDetail.facade_frame(r, face)
		var along: Vector2 = frame[1]
		var origin: Vector2 = frame[0]
		for seed_v: int in [1, 3, 10, 15, 646]:
			var det := BuildingDetail.Geo.new()
			var factory: bool = seed_v == 15
			detail._kit_front(BuildingDetail.Geo.new(), det, r, face, 12.0, factory, seed_v)
			assert_between(det.tri_count(), 1, 260, "limit detail even for a wide building")
			var scan: Dictionary = CoplanarAudit.audit(det.v)
			assert_eq(scan["pairs"], 0, str(scan["worst"]))
			var inside: bool = true
			for i: int in det.v.size():
				var v: Vector3 = det.v[i]
				var p := Vector2(v.x, v.z) - origin
				inside = inside and p.dot(along) >= 0.0 and p.dot(along) <= absf(along.dot(r.size))
				inside = inside and p.dot(face) <= (0.25 if v.y < 4.5 else 0.85) and p.dot(face) >= -0.05
				inside = inside and v.y >= 0.0 and v.y <= 12.0
				plants = plants or bool(int(det.u2[i].y) & BuildingDetail.F_PLANT)
			assert_true(inside, "stay within the facade and off the sidewalk")
	assert_true(plants, "balcony plants use the block's greening flag")


func test_kit_bays_face_outward_without_mirroring_their_normals() -> void:
	var r := Rect2(3, -6, 9, 9)
	for face: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var cv := CityView.new()
		autofree(cv)
		cv._kit = {CityView.APT: {"wall_standard_standard_01": BoxMesh.new()}}
		cv._body = BuildingDetail.Geo.new()
		cv._det = BuildingDetail.Geo.new()
		cv._build_building(Vector2i.ZERO, {"rect": r, "face": face, "floors": 2, "bays": 3, "style": "apartment", "seed": 11})
		var frame: Array = BuildingDetail.facade_frame(r, face)
		var start: Vector2 = frame[0]
		var along: Vector2 = frame[1]
		var walls: Array = cv._batches[CityView.APT + "|wall_standard_standard_01"]
		assert_eq(walls.size(), 6)
		for i: int in 3:
			var xf: Transform3D = walls[i * 2]
			assert_eq(xf.basis.determinant(), 1.0)
			assert_eq(xf.basis.z, Vector3(face.x, 0, face.y))
			var a := start + along * i * CityView.BAY
			var b := a + along * CityView.BAY
			assert_eq(xf.origin, Vector3(a.x, 0, a.y))
			assert_eq(xf * (Vector3.LEFT * CityView.BAY), Vector3(b.x, 0, b.y))


func test_kit_glazing_is_translucent_without_changing_the_cached_lod() -> void:
	# On Low the batches are joined into one mesh more (LowMerge): this test counts the batches alone,
	# whatever graphics setting the computer it runs on has picked.
	var was: int = Settings.quality
	Settings.quality = Settings.Quality.HIGH
	var cv := CityView.new()
	autofree(cv)
	for kit: String in [CityView.APT, CityView.FAC]:
		await cv._load_kit(kit)
		for part: String in ["wall_window_centered_large_01", "window_centered_large_01"]:
			cv._place(Vector2i.ZERO, kit, part, Transform3D.IDENTITY)
	await cv._flush_batches()
	Settings.quality = was as Settings.Quality
	assert_eq(cv.get_child_count(), 4)
	var panes: int = 0
	var plaster: int = 0
	for node: MultiMeshInstance3D in cv.get_children():
		var mesh: Mesh = node.multimesh.mesh
		for s: int in mesh.get_surface_count():
			var mat := (node.material_override if node.material_override else mesh.surface_get_material(s)) as BaseMaterial3D
			assert_not_null(mat)
			if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				panes += 1
				assert_between(mat.albedo_color.a, 0.1, 0.65)
			if mat.resource_name.ends_with("_plaster"):
				plaster += 1
				assert_lt(mat.albedo_color.r, 0.85)
	assert_eq(panes, 2)
	assert_eq(plaster, 1)
	var src: Mesh = AssetLib.lite(cv._kit[CityView.APT]["window_centered_large_01"], 600)
	assert_eq((src.surface_get_material(1) as BaseMaterial3D).albedo_color.a, 1.0)


func test_opaque_factory_doors_keep_their_hardware_and_do_not_read_as_lit_glass() -> void:
	var cv := CityView.new()
	autofree(cv)
	await cv._load_kit(CityView.FAC)
	var leaves := 0
	for part: String in ["door_centered_large_01", "door_recessed_large_01"]:
		var mesh := AssetLib.lite(cv._kit[CityView.FAC][part], 600)
		for i: int in mesh.get_surface_count():
			var src := mesh.surface_get_material(i) as BaseMaterial3D
			if src.resource_name != CityView.FAC + "_brick_doors":
				continue
			var before := src.albedo_color
			var leaf := CityView._facade_finish(src, {}) as BaseMaterial3D
			assert_same(leaf.albedo_texture, src.albedo_texture)
			assert_eq(leaf.transparency, BaseMaterial3D.TRANSPARENCY_DISABLED)
			assert_lt(leaf.albedo_color.v, 0.65)
			assert_lt(leaf.metallic_specular, 0.2)
			assert_eq(src.albedo_color, before, "leave the shared kit unchanged")
			leaves += 1
	assert_eq(leaves, 2)


func test_apartment_lods_keep_opaque_doors_and_plaster_openings_within_the_old_budget() -> void:
	var cv := CityView.new()
	autofree(cv)
	await cv._load_kit(CityView.APT)
	var before := 0
	var after := 0
	var doors := 0
	for part: String in cv._kit[CityView.APT]:
		var src: Mesh = cv._kit[CityView.APT][part]
		var sheet := part.begins_with("wall_window_") or part.begins_with("wall_door_centered_") or part.begins_with("wall_door_offset_")
		if sheet:
			if src.get_aabb().size.z > 0.001:
				continue
		elif not part.begins_with("door_centered_") and not part.begins_with("door_offset_"):
			continue
		cv._place(Vector2i.ZERO, CityView.APT, part, Transform3D.IDENTITY)
		await cv._flush_batches()
		var node := cv.get_child(-1) as MultiMeshInstance3D
		var mesh := node.multimesh.mesh
		var old := CoplanarAudit.tris_of(AssetLib.lite(src, 600))
		var current := CoplanarAudit.tris_of(mesh)
		before += old.size()
		after += current.size()
		if sheet:
			assert_almost_eq(_plaster_area(current), _plaster_area(old), 0.001, part)
			continue
		doors += 1
		var center := mesh.get_aabb().get_center().x
		var leaf := CoplanarAudit.tris_of(mesh, 0)
		assert_lte(leaf.size(), 900 * 3, "use the lightest intact door, including the double")
		# Probe both halves at several heights, clear of the central seam.
		for y: float in [0.38, 1.16, 1.84]:
			for dx: float in [-0.25, 0.25]:
				var point := Vector3(center + dx, y, 0.25)
				var hit := false
				for i: int in range(0, leaf.size(), 3):
					var q: Variant = Geometry3D.ray_intersects_triangle(point, Vector3.FORWARD, leaf[i], leaf[i + 1], leaf[i + 2])
					if q != null and q.z > -0.31:
						hit = true
						break
				assert_true(hit, "%s must still screen the room at %s" % [part, point])
	assert_eq(doors, 7)
	assert_lte(after, before, "one of each flat sheet and door stays within the old kit budget")


func _plaster_area(v: PackedVector3Array) -> float:
	var total := 0.0
	for i: int in range(0, v.size(), 3):
		total += (v[i + 1] - v[i]).cross(v[i + 2] - v[i]).length() * 0.5
	return total


func test_kit_windows_and_doors_match_the_sill_and_side_of_their_opening() -> void:
	for kit: String in [CityView.APT, CityView.FAC]:
		var city := CityView.new()
		autofree(city)
		await city._load_kit(kit)
		city._body = BuildingDetail.Geo.new()
		city._det = BuildingDetail.Geo.new()
		var rect := Rect2(-18, 0, 36, 9)
		city._build_building(Vector2i.ZERO, {"rect": rect, "face": Vector2.UP, "bays": 12, "floors": 2,
			"seed": 4539, "style": "factory" if kit == CityView.FAC else "apartments"})
		var inserts := 0
		var openings := 0
		for key: String in city._batches:
			var part := key.get_slice("|", 1)
			if part.begins_with("wall_") and city._kit[kit].has(part.trim_prefix("wall_")):
				openings += city._batches[key].size()
			if not part.begins_with("window_") and not part.begins_with("door_"):
				continue
			var walls: Array = city._batches.get(kit + "|wall_" + part, [])
			for xf: Transform3D in city._batches[key]:
				assert_has(walls, xf, part + " sits in its matching frame")
				inserts += 1
		assert_gt(inserts, 10)
		assert_lt(inserts, openings, "some windows still have broken or missing frames")


func test_kerb_tree_keeps_the_crossing_clear_and_the_crown_for_repair() -> void:
	const Town := preload("res://planet/sites/character/town_look.gd")
	var town := Town.new()
	var next_seed: int = 0
	for x: float in [-12.3, 12.3, 26.5]:
		var c := BaseCharacter.new()
		autofree(c)
		c.rng.seed = 41
		var bt := Town.Batch.new(41)
		town.tree(c, bt, Vector2(x, 35), 7.0)
		assert_eq(c.solids.size(), 1)
		assert_eq(c.solids[0][1], Vector3(0.6, 3.0, 0.6))
		assert_true(bt.g("alive").surf.has("leaves"))
		assert_false(bt.g("all").surf.has("leaves"))
		assert_lte(bt.g("all").tri_count(), 1175, "within the previous trunk and iron grate budget")
		assert_lte(bt.g("alive").tri_count(), 1158, "within the old canopy budget")
		assert_eq(bt.g("all").surf.size(), 3, "one grate, one soil and one bark surface")
		var bark: Array = bt.g("all").surf["foliage"]
		assert_lte((bark[4] as PackedInt32Array).size(), 864 * 3, "budget of the original trunk and straight rods")
		var clear: bool = true
		for v: Vector3 in bark[0]:
			if v.y < 2.0:
				clear = clear and Vector2(v.x - x, v.z - 35).length() < 0.66
		assert_true(clear)
		if next_seed != 0:
			assert_eq(c.rng.state, next_seed, "leaf variation must not move the next street prop")
		next_seed = c.rng.state


func test_matching_saplings_grow_into_different_trees_within_the_same_batch_budget() -> void:
	const Town := preload("res://planet/sites/character/town_look.gd")
	var town := Town.new()
	var flowering := 0
	var widths := PackedFloat32Array()
	var heights := PackedFloat32Array()
	for x: float in [33.0, 40.0, 47.0]:
		var c := BaseCharacter.new()
		autofree(c)
		c.rng.seed = 41
		var bt := Town.Batch.new(41)
		town.tree(c, bt, Vector2(x, 23.1), 7.6)
		assert_lte(bt.g("all").tri_count(), 577)
		assert_lte(bt.g("alive").tri_count(), 272)
		assert_eq(bt.g("alive").surf.size(), 1)
		var leaves: Array = bt.g("alive").surf["leaves"]
		var radius := 0.0
		var height := 0.0
		for v: Vector3 in leaves[0]:
			radius = maxf(radius, Vector2(v.x - x, v.z - 23.1).length())
			height = maxf(height, v.y)
		widths.append(radius)
		heights.append(height)
		var petals := 0
		for uv: Vector2 in leaves[3]:
			if floori(uv.y * 4) == 3 and floori(uv.x * 4) == 2:
				petals += 1
		if petals > 0:
			flowering += 1
			assert_lt(petals * 3, (leaves[3] as PackedVector2Array).size(), "keep leaves among the flowers")
		# The starting trunk, twigs and sparse sprays use no blossom.
		var sparse: Array = bt.g("all").surf["foliage"]
		var in_leaf := false
		for uv: Vector2 in sparse[3]:
			in_leaf = in_leaf or uv.y > 0.75
		assert_false(in_leaf)
	widths.sort()
	heights.sort()
	assert_gt(widths[2] - widths[0], 0.75)
	assert_gt(heights[2] - heights[0], 1.0)
	assert_eq(flowering, 1)


func test_short_avenue_trees_have_layered_shoots_above_the_walk_and_rooted_ferns() -> void:
	const Town := preload("res://planet/sites/character/town_look.gd")
	var town := Town.new()
	var c := BaseCharacter.new()
	autofree(c)
	for i: int in 24:
		var p := Vector2(i - 12, 24.6)
		c.rng.seed = 221 + i
		var bt := Town.Batch.new(77)
		town.tree(c, bt, p, 6.5)
		assert_lte(bt.g("all").tri_count(), 571, "shortest trees stay below the old 577 triangles")
		var mesh: Array = bt.g("all").surf["foliage"]
		var cards := {}
		var low_clear := true
		var at_soil := 0
		for j: int in (mesh[0] as PackedVector3Array).size():
			var v: Vector3 = mesh[0][j]
			var uv: Vector2 = mesh[3][j]
			var tile := floori(uv.x * 4.0) + 4 * floori(uv.y * 4.0)
			if tile == 6:
				continue
			if tile == 4:
				low_clear = low_clear and Vector2(v.x, v.z).distance_to(p) < 0.65 and v.y < 0.5
				if is_equal_approx(v.y, 0.04):
					at_soil += 1
			else:
				low_clear = low_clear and v.y >= 2.0
				cards[tile] = true
		assert_true(low_clear, "keep the planter's leaves inside its grate and the crown above the player")
		assert_eq(at_soil, 12, "both bottom corners of each frond reach the soil")
		assert_true(cards.has(0) and cards.has(1) and cards.has(3), "fine tips over the dense inner shoots")


func test_bark_follows_the_crook_and_each_twig_meets_the_bent_stem() -> void:
	const Town := preload("res://planet/sites/character/town_look.gd")
	var b := Town.Batch.new(13).g("all")
	var branch := Town._limb(b, Vector3.ZERO, Vector3.UP, 0.05, Town.Wood.ELBOW)
	var mesh: Array = b.surf["foliage"]
	var ring := 0
	for v: Vector3 in mesh[0]:
		if is_equal_approx(v.y, branch.y):
			assert_almost_eq(branch.distance_to(v), 0.05 * 0.56, 0.0001, "twig starts inside the knuckle")
			ring += 1
	assert_gt(ring, 0)
	var trunk: Array = Town._bark(Town.Wood.TRUNK)
	var swatch := true
	var repeats := 0
	for i: int in (trunk[0] as PackedVector3Array).size():
		var uv: Vector2 = trunk[3][i]
		var v: Vector3 = trunk[0][i]
		swatch = swatch and uv.x > 7.0 / 12.0 and uv.x < 8.0 / 12.0 and uv.y > 0.25 and uv.y < 0.5
		if v.y > 0.4 and uv.y > 0.48:
			repeats += 1
	assert_true(swatch, "the bend stays in the oak strip")
	assert_gt(repeats, 0, "the bark repeats above the root flare")


func test_square_lantern_keeps_the_line_hook_and_the_shared_canopy_surface() -> void:
	const Town := preload("res://planet/sites/character/town_look.gd")
	var town := Town.new()
	var c := BaseCharacter.new()
	autofree(c)
	var bt := Town.Batch.new(41)
	var hook := town.lantern(c, bt, Vector2(12.3, 28), 7.4, PI / 2.0)
	assert_true(hook.is_equal_approx(Vector3(12.3, 6.35, 28)))
	assert_eq(c.solids.size(), 1)
	assert_eq(c.solids[0][1], Vector3(0.45, 3.0, 0.45))
	assert_lte(bt.g("all").tri_count(), 928, "original post budget")
	assert_true(bt.g("all").surf.has("trim"))
	town.tree(c, bt, Vector2(12.3, 35), 7.6)
	town.flush(c, bt, "Square")
	var mi := c.get_node("Square_alive") as MeshInstance3D
	var am := mi.mesh as ArrayMesh
	var trunk := c.get_node("Square_all") as MeshInstance3D
	var wood := (trunk.mesh as ArrayMesh).surface_find_by_name("foliage")
	var glass := (trunk.mesh as ArrayMesh).surface_find_by_name("trim")
	assert_gte(wood, 0)
	assert_gte(glass, 0)
	var leaf := am.surface_find_by_name("leaves")
	assert_eq(am.get_surface_count(), 1, "tree and hanging basket share one batch")
	for level: int in [1, 2, 5, 1]:
		town.set_state(c, VerdanceSite.kit_state(level), level)
		assert_eq(mi.visible, level >= 2)
		assert_same(mi.get_active_material(leaf), FloraKit.material())
		assert_same(trunk.get_active_material(wood), FloraKit.material())
		var panes := trunk.get_active_material(glass) as ShaderMaterial
		assert_eq(panes.get_shader_parameter("powered"), 1.0 if level >= 2 else 0.0, "basket lamps follow the base")
	var a := am.surface_get_arrays(leaf)
	var atlas_ok := true
	for uv: Vector2 in a[Mesh.ARRAY_TEX_UV]:
		atlas_ok = atlas_ok and uv.y > 0.0 and uv.y < 0.25 and (uv.x < 0.25 or uv.x > 0.75)
	assert_true(atlas_ok, "only the leaf swatches of the plant atlas")


func test_stone_crests_meet_the_parapet_within_the_closed_roof_budget() -> void:
	var detail := BuildingDetail.new()
	var r := Rect2(-8.3, 5.25, 15, 9)
	for face: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		for factory: bool in [false, true]:
			var body := BuildingDetail.Geo.new()
			body.uv = Vector2(17.0, 4.0)
			detail._parapet(body, r, 12.0, 0.91, BuildingDetail.T_BRICK, Color.WHITE)
			var first := body.v.size()
			BuildingDetail._pediment(body, r, face, 13.0, 10, factory)
			assert_gt(body.v.size(), first)
			assert_eq(body.uv, Vector2(17.0, 4.0))
			assert_lte(body.tri_count() + 2, 90, "former closed parapet plus roof slab")
			var front: Vector2 = BuildingDetail.facade_frame(r, face)[0]
			var foot := 0
			var metal := 0
			for i: int in range(first, body.v.size()):
				var v := body.v[i]
				var gap := (Vector2(v.x, v.z) - front).dot(face)
				assert_between(gap, -0.33, 0.27)
				assert_between(v.y, 13.0, 14.69)
				if is_equal_approx(v.y, 13.0):
					foot += 1
				if int(body.c[i].a * 16.0) == BuildingDetail.K_METAL:
					assert_gt(body.n[i].dot(Vector3(face.x, 0, face.y)), 0.0)
					metal += 1
			assert_gt(foot, 4)
			assert_gte(metal, 6)


func test_shop_canopies_share_one_batch_and_leave_the_following_props_in_place() -> void:
	var d := StreetDressing.new()
	autofree(d)
	for bays: int in range(1, 4):
		var width := bays * StreetDressing.BAY - 0.4
		var seed_v := 4117 + bays
		# Original draw sequence, including the two cloth strips lost to a rip.
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_v
		var depth := rng.randf_range(1.15, 1.45) + 0.32
		rng.randf_range(0.5, 0.7)
		rng.randf_range(0.75, 1.0)
		var stripes := int(width / 0.32)
		var torn := rng.randi_range(-1, stripes - 1) if rng.randf() < 0.4 else -99
		var visible := 0
		for j: int in stripes:
			if j != torn and j != torn + 1:
				rng.randf_range(0.88, 1.0)
				visible += 1
		var heights := {}
		for profile: int in StreetDressing.Canopy.values():
			var out := Vector3.FORWARD.rotated(Vector3.UP, PI * 0.5 * profile)
			var al := out.cross(Vector3.UP)
			d._deco = StreetDressing.Geo.new()
			d._rng.seed = seed_v
			d._awning(Vector3.ZERO, al, out, width, StreetDressing.AWNING[0], profile)
			assert_eq(d._rng.state, rng.state, "the following dress and colliders keep their positions")
			var g := d._deco
			assert_lte(g.v.size(), (visible * 11 + 60) * 3, "within the original valance and rod budget")
			assert_eq(g.mesh().get_surface_count(), 1)
			assert_eq(CoplanarAudit.audit(g.v)["pairs"], 0)
			var attached := [false, false]
			var clear := true
			var exterior := true
			var hem := 3.0
			for i: int in g.v.size():
				var p: Vector3 = g.v[i]
				# The lowest wall bracket can share a height with another
				# canopy's hem. Compare only the projecting front.
				if p.dot(out) > 1.0:
					hem = minf(hem, p.y)
				if p.dot(out) < 0.0:
					attached[0 if p.dot(al) < 0.0 else 1] = true
				clear = clear and p.y > 1.88 and p.dot(out) < depth + 0.1 and absf(p.dot(al)) < width * 0.5 + 0.1
				if g.c[i].a > 0.75:
					exterior = exterior and g.n[i].y > -0.001 and g.n[i].dot(out) > -0.001
			heights[roundi(hem * 100.0)] = true
			assert_eq(attached, [true, true], "both supports touch masonry")
			assert_true(clear, "keep the walkway and next shop clear")
			assert_true(exterior, "canvas normals face the sky and street")
		assert_eq(heights.size(), 3, "the three silhouettes read differently from the street")


func test_painted_shop_lettering_stays_within_its_own_board() -> void:
	var d := StreetDressing.new()
	add_child_autofree(d)
	d._cur = d
	d._deco = StreetDressing.Geo.new()
	for word: String in StreetDressing.SHOP_NAMES:
		var width := minf(2.4, 0.32 * word.length() + 0.6)
		d._painted_sign(word, Vector3(0, 3.35, 0.36), Vector3.LEFT, Vector3.BACK, width)
		var lettering := d.get_child(-1) as Label3D
		var size := lettering.font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, lettering.font_size)
		assert_lte(size.x * lettering.pixel_size, width - 0.23, word)
		assert_true(lettering.shaded, "the shop needs daylight or street power")
		assert_eq(lettering.text, word)


func test_plinths_leave_shop_doors_clear_and_keep_the_same_collision() -> void:
	var rect := Rect2(-12, 0, 24, 9)
	for kit: String in [CityView.APT, CityView.FAC]:
		var city := CityView.new()
		autofree(city)
		await city._load_kit(kit)
		city._body = BuildingDetail.Geo.new()
		city._det = BuildingDetail.Geo.new()
		city._build_building(Vector2i.ZERO, {"rect": rect, "face": Vector2.UP, "bays": 8, "floors": 2,
			"seed": 4539, "style": "factory" if kit == CityView.FAC else "apartments"})
		var doors := []
		var stone := []
		for key: String in city._batches:
			var part := key.get_slice("|", 1)
			if part.begins_with("wall_door_"):
				doors.append_array(city._batches[key])
			if part.begins_with("base_standard_"):
				assert_false(part.contains("corner"))
				stone.append_array(city._batches[key])
		assert_gt(doors.size(), 0, kit)
		assert_gt(stone.size(), 0, kit)
		assert_eq(doors.size() + stone.size(), 8)
		for door: Transform3D in doors:
			assert_false(stone.has(door), "the threshold at %s stays open" % str(door.origin))
		if kit == CityView.FAC:
			var room := 0
			for i: int in city._body.v.size():
				if int(city._body.c[i].a * 16.0) == BuildingDetail.K_ROOM:
					# Factory door leaves lie 31.01 cm behind the brickwork.
					assert_between(city._body.v[i].z - rect.position.y, 0.325, 0.335)
					room += 1
			assert_eq(room, 6, "one interior quad behind the recessed doors")
		assert_eq(city.get_child_count(), 1, "one footprint collider")
		var collider := city.get_child(0).get_child(0) as CollisionShape3D
		assert_eq((collider.shape as BoxShape3D).size, Vector3(24, 6, 9))
		assert_eq(collider.position, Vector3(0, 3, 4.5))


func test_corner_canopy_clears_the_returning_storefront_and_its_rail() -> void:
	var d := StreetDressing.new()
	autofree(d)
	var shop := {"c": Vector2(-35.9, 35.6), "face": Vector2.RIGHT, "along": Vector2.DOWN, "width": 9.0}
	assert_eq(d._shop_span(shop), Vector2(-4.5, 4.5))
	d._facades.append({"a": Vector2(-35.9, 35.9), "b": Vector2(-26.9, 35.9), "face": Vector2.UP})
	var span := d._shop_span(shop)
	assert_eq(span.x, -4.5)
	assert_gt(span.y - span.x, 3.0, "a complete bay remains visible")
	assert_lt(35.6 + span.y - 0.2, 35.9 - 1.8, "no crossing cloth on the inside corner")


func test_box_flowers_have_stems_from_soil_to_head_in_the_existing_batch() -> void:
	const Town := preload("res://planet/sites/character/town_look.gd")
	var c := BaseCharacter.new()
	autofree(c)
	c.rng.seed = 4471
	var bt := Town.Batch.new(4471)
	Town.new().planter(c, bt, Vector2.ZERO, 0.0, 2.0)
	var flowers := bt.g("bloom")
	assert_eq(flowers.surface_count(), 1)
	assert_lte(flowers.tri_count(), 414, "within the old flower budget")
	var mesh: Array = flowers.surf["paint"]
	var v: PackedVector3Array = mesh[0]
	var idx: PackedInt32Array = mesh[4]
	var stems := 0
	for start: int in range(0, idx.size(), 3):
		var a := v[idx[start]]
		var b := v[idx[start + 1]]
		var z := v[idx[start + 2]]
		if minf(a.y, minf(b.y, z.y)) <= 0.55 and maxf(a.y, maxf(b.y, z.y)) > 0.8:
			stems += 1
	assert_eq(stems, 12 * 6, "twelve stems with three sides, two triangles per side")
	var bed: Array = bt.g("all").surf["paint"]
	var bed_v: PackedVector3Array = bed[0]
	var bed_idx: PackedInt32Array = bed[4]
	var soil := 0
	var rim := 0
	for start: int in range(0, bed_idx.size(), 3):
		var a := bed_v[bed_idx[start]]
		var b := bed_v[bed_idx[start + 1]]
		var z := bed_v[bed_idx[start + 2]]
		if not is_equal_approx(a.y, b.y) or not is_equal_approx(a.y, z.y):
			continue
		var area := absf((a - b).cross(z - b).y) * 0.5
		if is_equal_approx(a.y, 0.55) and area > 0.3:
			soil += 1
		if a.y > 0.58 and area > 0.01:
			rim += 1
	assert_eq(soil, 2, "one soil surface, no overlapping timber lid")
	assert_gte(rim, 8, "a raised rail on each edge")


func test_shoots_and_hedges_keep_depth_when_seen_edge_on() -> void:
	const Town := preload("res://planet/sites/character/town_look.gd")
	for variant: int in [4, 5, 6]:
		var points: PackedVector3Array = Town._crown(variant)[0]
		for i: int in range(0, points.size(), 4):
			var plane := Plane(points[i], points[i + 1], points[i + 2])
			assert_gt(absf(plane.distance_to(points[i + 3])), 0.1, "the leaf folds across the diagonal")


func test_outer_shop_canvas_wraps_around_the_eave_on_all_four_faces() -> void:
	var detail := BuildingDetail.new()
	var rng := RandomNumberGenerator.new()
	for face: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		var c := Vector2(-6.7, 15.3)
		var along := face.orthogonal()
		var geo := BuildingDetail.Geo.new()
		var tilt := Vector3(along.x, 0.0, along.y)
		detail.rng.seed = 8255
		rng.seed = 8255
		var drop := 1.35 * tan(deg_to_rad(rng.randf_range(18.0, 28.0)))
		rng.randf_range(0.0, 0.15)
		detail._awning(geo, c, along, face, Color.WHITE, true)
		assert_eq(detail.rng.state, rng.state, "keep subsequent street props in place")
		var seam := Vector3(c.x, 2.95 - drop, c.y) + Vector3(face.x, 0.0, face.y) * 1.35
		var across := true
		var tagged := true
		var hem_high := -INF
		var hem_low := INF
		for i: int in geo.v.size():
			var local := geo.v[i] - seam
			across = across and absf(geo.u[i].x - (local.dot(tilt) + 1.3)) < 0.0001
			tagged = tagged and int(geo.c[i].a * 16.0) == BuildingDetail.K_CANVAS and int(geo.u2[i].y) == BuildingDetail.F_STRIPES
			if geo.u[i].y > 0.1:
				hem_high = maxf(hem_high, local.y)
				hem_low = minf(hem_low, local.y)
		assert_true(across, "the seams of the sloped canvas and its valance meet")
		assert_true(tagged, "one batch, independent of street direction")
		assert_almost_eq(hem_high, -0.19, 0.001)
		assert_almost_eq(hem_low, -0.26, 0.001)

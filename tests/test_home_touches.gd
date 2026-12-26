extends GutTest
## Curtains, flower boxes and chalk in Bellford's clean streets (planet/bellford/home_touches.gd):
## earned with the block, on real windows and open pavement, cheap, and the same after a load.

const Homes := preload("res://planet/bellford/home_touches.gd")
const Kit := preload("res://art/kit/home_kit.gd")
const EAST := Vector2i.RIGHT
const WEST := Vector2i.LEFT
const BOX_GAP: float = 0.03  # between a box and what is behind it: more would look like floating

var _quality: Settings.Quality
var _motion: bool


func before_each() -> void:
	_quality = Settings.quality
	_motion = Settings.reduced_motion
	Settings.reduced_motion = false


func after_each() -> void:
	Settings.quality = _quality
	Settings.reduced_motion = _motion


## A plaster house to the east and a brick one to the west, both ruined, as in test_city_repairs.gd.
func _street(grid: SphereGrid) -> VerdanceSite:
	var site := VerdanceSite.new()
	site.site_id = "start_yard"
	site.position = Vector3.UP * grid.radius_m
	site.layout = CityLayout.new(4471, CityLayout.PITCH)
	site.layout.blocks.clear()
	for key: Vector2i in [EAST, WEST]:
		var center := Vector2(key) * CityLayout.PITCH
		site.layout.blocks[key] = {"type": CityLayout.Block.BUILDINGS, "rect": Rect2(center - Vector2(12, 12), Vector2(24, 24)), "buildings": [
			{"rect": Rect2(center - Vector2(9, 4.5), Vector2(18, 9)), "face": Vector2.UP, "bays": 6, "floors": 5,
			"style": "factory" if key == WEST else "apartments", "seed": 4539, "ruined": true}]}
	await _city(site)
	return site


func _city(site: VerdanceSite) -> void:
	var city := CityView.new()
	site.city = city
	city.layout = site.layout
	city.flush_walks = true
	city.proxy_collide = true
	site.add_child(city)
	add_child_autofree(site)
	await city._load_kit(CityView.APT)
	await city._load_kit(CityView.FAC)
	for key: Vector2i in site.layout.blocks:
		if maxi(absi(key.x), absi(key.y)) == 1:
			await city._build_block(key, site.layout.blocks[key])
	await city._flush_batches()


func _clean(life: TownLife, key: Vector2i) -> void:
	for i: int in life._cells_of[key]:  # with the cells it shares with the next block
		life.cells.set_junk(i, 0.0)


func _run(life: TownLife, homes: Node3D, seconds: float) -> void:
	for i: int in ceili(seconds / 0.1):
		life._process(0.1)
		if life.site.city.is_processing():
			life.site.city._process(0.1)
		if homes.is_processing():
			homes._process(0.1)


func _places(homes: Node3D) -> Array:
	return [homes._homes, homes.chalk_spots.keys(), homes.counts()]


func test_a_block_gets_its_things_when_it_is_clean_and_a_loaded_game_has_them_at_once() -> void:
	var grid := SphereGrid.for_freq(8)
	var site := await _street(grid)
	var cells := SphereCells.new(grid.cell_count())
	var life := TownLife.attach(site, grid, cells, 0)
	var homes := Homes.attach(site, life)
	_run(life, homes, 1.0)
	assert_eq(homes.counts(), {"curtains": 0, "boxes": 0, "chalk": 0}, "a new game starts with bare streets")
	for node: Node3D in homes.get_children():
		assert_false(node.visible, "no draw call for nothing")
	assert_false(homes.is_processing())
	assert_false(homes._glass.is_empty(), "the window models are read while the town loads, not when a block is finished")

	_clean(life, EAST)
	_run(life, homes, 0.8)
	var few: int = homes.counts()["boxes"]
	_run(life, homes, 8.0)
	var now: Dictionary = homes.counts()
	print("[home-touches] one clean block: %s" % now)
	assert_gt(now["curtains"], 8)
	assert_between(now["boxes"], 1, Homes.BOXES)
	assert_lt(few, now["boxes"], "the boxes come one after another")
	assert_eq(homes._homes.keys(), [EAST], "the dirty neighbour has none")
	assert_false(homes.is_processing(), "nothing runs between two repairs")

	var back := await _street(grid)
	var loaded := SphereCells.new(grid.cell_count())
	assert_true(loaded.apply_dict(cells.to_dict()))
	var life2 := TownLife.attach(back, grid, loaded, 0)
	var again := Homes.attach(back, life2)
	life2._process(0.1)
	assert_eq(_places(again), _places(homes), "Continue shows the same things without waiting")

	for i: int in life._cells_of[EAST]:
		cells.set_state(i, 0)  # a cleaned cell stays clean until its state says trash again
		cells.set_junk(i, 1.0)
	_run(life, homes, 1.0)
	assert_eq(homes.counts(), {"curtains": 0, "boxes": 0, "chalk": 0}, "and they leave with the trash back")


func test_every_piece_hangs_on_a_window_of_both_kinds_of_house() -> void:
	var grid := SphereGrid.for_freq(8)
	var site := await _street(grid)
	var life := TownLife.attach(site, grid, SphereCells.new(grid.cell_count()), 0)
	life._process(0.1)
	for key: Vector2i in [EAST, WEST]:
		_clean(life, key)
	life._process(3.0)
	site.city._process(3.0)
	var found := Homes.windows(site)
	var meshes := {}
	for node: Node in site.city.get_children():
		if node is MultiMeshInstance3D and node.has_meta(LowMerge.META):
			for xf: Transform3D in node.get_meta(LowMerge.META):
				(meshes.get_or_add(xf, []) as Array).append((node as MultiMeshInstance3D).multimesh.mesh)
	var fronts := {}
	for key: Vector2i in [EAST, WEST]:
		assert_gt((found.get(key, []) as Array).size(), 12 if key == EAST else 6, "upstairs bays with a window, block %s: the factory has slits too, which get nothing" % key)
		var once := {}
		for w: Dictionary in found[key]:
			var glass: AABB = w["glass"]
			assert_false(once.has(w["xf"]), "one window a bay")
			once[w["xf"]] = true
			assert_between(w["floor"], 1, 4)
			assert_lt(glass.end.z, 0.0, "the glass is set back in the wall")
			assert_between(glass.position.z - 0.055, -0.27, -0.12, "a curtain hangs between the glass and the room behind it (0.31 m)")
			# How far the frame and its sill stand out where a box would hang.
			for at: Vector3 in Homes.box_places(glass, w["sill"]):
				var front := 0.0
				for mesh: Mesh in meshes[w["xf"]]:
					if not fronts.has([mesh, at]):
						fronts[[mesh, at]] = _front(mesh, at)
					front = maxf(front, fronts[[mesh, at]])
				assert_between(at.z - front, -0.005, BOX_GAP, "a box rests against the wall or the sill, floor %d bay %d of %s" % [w["floor"], w["bay"], key])
				assert_lt(at.y, glass.position.y, "and does not cover the glass")
				assert_between(at.x, glass.position.x, glass.end.x)
	_boxes_rest_on_every_model(site.city)
	# Signs, fire escapes and the iron balcony keep their place.
	var low: Array = found[EAST].filter(func(w: Dictionary) -> bool: return w["floor"] == 1 and w["bay"] == 3)
	assert_eq(low.size(), 1)
	var none: Array[Vector3] = []
	site.city.escapes.clear()
	assert_true(Homes.box_fits(site, low[0], none))
	var board: Array[Vector3] = [(low[0]["xf"] as Transform3D).origin + Vector3(1, 0.4, 0)]
	assert_false(Homes.box_fits(site, low[0], board))
	var at_wall: Vector3 = (low[0]["xf"] as Transform3D).origin
	site.city.escapes.append(Vector2(at_wall.x, at_wall.z))
	assert_false(Homes.box_fits(site, low[0], none))


## The town draws its window models by chance, so all of them are measured, not only those of two houses.
func _boxes_rest_on_every_model(city: CityView) -> void:
	var sills := {}
	for kit: String in [CityView.APT, CityView.FAC]:
		for piece: String in city._kit[kit]:
			if not (piece.begins_with("window_centered") or piece.begins_with("window_offset")):
				continue
			var full: Mesh = city._kit[kit][piece]
			for mesh: Mesh in [full, AssetLib.lite(full, 600)]:  # the town draws the light one (CityView)
				var glass: AABB = Homes._glass_of(mesh)
				if glass.size.x < 0.5 or glass.size.y < 0.7:
					continue  # no box there (Homes.windows)
				for at: Vector3 in Homes.box_places(glass, Homes.sill_of(mesh, glass)):
					var front := _front(mesh, at)
					assert_between(at.z - front, -0.005, BOX_GAP, "a box rests against the sill of %s" % piece)
					if mesh == full:
						sills["%s|%s" % [kit, piece]] = front
	assert_gt(sills.size(), 20, "the windows of both kits")
	assert_almost_eq(float(sills.get(CityView.APT + "|window_centered_large_01", 0.0)), 0.08, 0.005, "a deep sill")
	assert_almost_eq(float(sills.get(CityView.APT + "|window_centered_large_03", 0.0)), 0.04, 0.005, "a shallow one with the same panes")


## How far a facade piece stands out of the wall behind a box that hangs at `at`. Looked at from the
## street, on its faces: a sill wider than the box has none of its corners there.
func _front(mesh: Mesh, at: Vector3) -> float:
	var faces := mesh.generate_triangle_mesh()
	var out := 0.0
	for i: int in 9:
		for k: int in 17:
			var p := Vector3(at.x + Kit.BOX.x * (i - 4) / 8.4, at.y - Kit.BOX.y * (k + 0.5) / 17.0, 0)
			var hit := faces.intersect_segment(p + Vector3.BACK, p + Vector3.FORWARD * 0.3)
			if not hit.is_empty():
				out = maxf(out, (hit["position"] as Vector3).z)
	return out


## The town as it is built for the player: its own houses round the yard, its own street furniture.
func test_the_whole_home_town_stays_cheap_and_leaves_doors_roads_and_ironwork_free() -> void:
	Settings.quality = Settings.Quality.MEDIUM
	var grid := SphereGrid.for_freq(8)
	var site := VerdanceSite.new()
	site.site_id = "start_yard"
	site.position = Vector3.UP * grid.radius_m
	site.layout = CityLayout.new(site.seed_value, VerdanceSite.START_EXTENT)
	site._town_layout()
	await _city(site)
	site.furniture = StreetFurniture.new()
	site.furniture.road_clear = site._street_blocks
	site.furniture.town_r = site.town_r
	site.furniture.goal_r = VerdanceSite.GOAL_R
	site.add_child(site.furniture)
	await site.furniture.build(site.layout, site.seed_value)
	site._extra_foot.append_array(site.furniture.prop_rects)
	var cells := SphereCells.new(grid.cell_count())
	for i: int in grid.cell_count():
		cells.set_junk(i, 0.0)
	var life := TownLife.attach(site, grid, cells, 0)
	var homes := Homes.attach(site, life)
	_run(life, homes, 3.0)
	var full: Dictionary = homes.counts()
	print("[home-touches] the whole home town: %s" % full)
	homes.report()
	assert_between(full["curtains"], 30, 400)
	assert_between(full["boxes"], 8, 8 * Homes.BOXES)
	assert_between(full["chalk"], 5, 14)

	# Cost: four draw calls, no shadows, nothing solid, no work while nothing changes.
	assert_eq(homes.get_child_count(), 4)
	var tris := 0
	for node: GeometryInstance3D in homes.get_children():
		assert_eq(node.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_eq(node.layers, 1)
		assert_eq((node.material_override as BaseMaterial3D).next_pass, null)
		var many := node as MultiMeshInstance3D
		var mesh: Mesh = many.multimesh.mesh if many else (node as MeshInstance3D).mesh
		assert_eq(mesh.get_surface_count(), 1)
		tris += mesh.get_faces().size() / 3 * (many.multimesh.instance_count if many else 1)
	print("[home-touches] %d triangles" % tris)
	assert_lt(tris, 45000)
	assert_true(homes.find_children("*", "CollisionObject3D", true, false).is_empty())
	assert_false(homes.is_processing())
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	assert_lt(homes.counts()["boxes"], full["boxes"], "fewer on Low")
	Settings.quality = Settings.Quality.MEDIUM
	Settings.changed.emit()
	assert_eq(homes.counts(), full)

	# Chalk: flat on dry pavement, never on a road, in a doorway or under a post.
	var seen: Array[Vector2] = []
	for key: Vector2i in homes.chalk_spots:
		var spot: Dictionary = homes.chalk_spots[key]
		var box: Rect2 = spot["box"]
		assert_eq(site.layout.block_key_at(spot["at"].x, spot["at"].y), key)
		for p: Vector2 in Homes.corners(box):
			assert_eq(site.layout.surface_at(p.x, p.y), CityLayout.Surface.SIDEWALK)
			var off := (p - Vector2(key) * CityLayout.PITCH).abs()
			assert_between(maxf(off.x, off.y), TownGreen.INNER + 0.3, TownGreen.KERB - TownGreen.PIT_IN - 0.3, "off the walls and the trees at the kerb")
		for building: Dictionary in site.layout.blocks[key]["buildings"]:
			assert_false((building["rect"] as Rect2).grow(0.3).intersects(box))
		for o: Vector2 in site.furniture.obstacles:
			assert_false(box.has_point(o), "a post at %s" % o)
		for r: Rect2 in site.prop_rects():
			assert_false(r.intersects(box))
		for other: Vector2 in seen:
			assert_gt(other.distance_to(spot["at"]), 6.0, "a few, spread over the town")
		seen.append(spot["at"])
	assert_almost_eq(homes.get_node("Decal_chalk").mesh.get_aabb().position.y, Homes.CHALK_Y, 0.0001)
	assert_between(Homes.CHALK_Y, TownGreen.WALK_Y + 0.01, 0.045)

	# Boxes: clear of everything BuildingDetail hangs on the same houses (balconies, hoods, pipes).
	var iron := _ironwork(site)
	var hit := 0
	for key: Vector2i in homes._homes:
		for item: Array in homes._homes[key]["boxes"]:
			var xf: Transform3D = item[0]
			assert_gt(xf.origin.y, 3.0, "over every door and head")
			var body: AABB = xf * AABB(Vector3(-Kit.BOX.x * 0.5, -Kit.BOX.y, 0.012), Kit.BOX)
			for i: int in range(0, iron.size(), 3):
				if body.intersects(AABB(iron[i], Vector3.ZERO).expand(iron[i + 1]).expand(iron[i + 2])):
					hit += 1
					print("[home-touches] box at %s meets a piece at %s" % [xf.origin, iron[i]])
					break
			for e: Vector2 in site.city.escapes:
				assert_gt(e.distance_to(Vector2(xf.origin.x, xf.origin.z)), 2.0)
	assert_eq(hit, 0, "no box stands in a balcony, a hood or a pipe")


func _ironwork(site: VerdanceSite) -> PackedVector3Array:
	var out := PackedVector3Array()
	var probe: CityView = autofree(CityView.new())
	probe._kit = site.city._kit
	for key: Vector2i in site.layout.blocks:
		if maxi(absi(key.x), absi(key.y)) != 1:
			continue
		for house: Dictionary in site.layout.blocks[key]["buildings"]:
			probe._body = BuildingDetail.Geo.new()
			probe._det = BuildingDetail.Geo.new()
			probe._mended = BuildingDetail.Geo.new()
			probe._detail.roof_damage = BuildingDetail.Geo.new()
			probe._build_building(key, house)
			out.append_array(probe._det.v)
			out.append_array(probe._mended.v)
	return out


func test_a_drawing_waits_until_nobody_looks_and_gives_way_to_what_stands_there() -> void:
	var grid := SphereGrid.for_freq(8)
	var site := await _street(grid)
	var ctx := TownGreen.context_of(site)
	var spot := Homes.chalk_spot(site, EAST, ctx)
	assert_false(spot.is_empty())
	assert_eq(Homes.chalk_spot(site, EAST, ctx), spot, "the same place every time")
	var post: Array[Vector2] = [spot["at"]]
	ctx["hash"] = TownGreen.obstacle_hash(post)
	var moved := Homes.chalk_spot(site, EAST, ctx)
	assert_false((moved["box"] as Rect2).grow(0.2).has_point(spot["at"]), "beside the new post")
	ctx["rects"] = [Rect2(Vector2(EAST) * CityLayout.PITCH, Vector2.ZERO).grow(20.0)] as Array[Rect2]
	assert_true(Homes.chalk_spot(site, EAST, ctx).is_empty(), "no room, no drawing")

	# The neighbour's trash over the edge: not yet.
	var cells := SphereCells.new(grid.cell_count())
	var life := TownLife.attach(site, grid, cells, 0)
	var homes := Homes.attach(site, life)
	_run(life, homes, 0.5)
	homes._pending[EAST] = spot
	homes._draw_chalk(false)
	assert_true(homes.chalk_spots.is_empty(), "never on trash")
	for cell: int in spot["cells"]:
		cells.set_junk(cell, 0.0)
	homes._draw_chalk(false)
	assert_eq(homes.chalk_spots.keys(), [EAST])
	assert_not_null(homes.get_node("Decal_chalk").mesh)

	# Lumi at the origin, the camera seven metres behind him, both looking north (-z).
	var eye := Transform3D(Basis.IDENTITY, Vector3(0, 3, 7))
	for ahead: float in [3.0, 17.0, 30.0]:
		assert_false(Homes.out_of_sight(Vector3(0, 0, -ahead), Vector3.ZERO, eye), "in view, %d m ahead" % ahead)
	assert_true(Homes.out_of_sight(Vector3(0, 0, -60), Vector3.ZERO, eye), "too far to see")
	assert_true(Homes.out_of_sight(Vector3(0, 0, 12), Vector3.ZERO, eye), "behind the camera")


func test_only_the_home_town_has_them_and_nothing_new_has_to_be_compiled() -> void:
	var site: VerdanceSite = autofree(VerdanceSite.new())
	site.layout = CityLayout.new(1, CityLayout.PITCH)
	site.site_id = "far_town"
	var life: TownLife = autofree(TownLife.new())
	assert_null(Homes.attach(site, life))
	var list: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/shader_preheat.json"))
	var made: Array = (list["materials"] as Array).map(func(k: Dictionary) -> String: return ShaderPreheat._key(k))
	for mat: BaseMaterial3D in [EggProps.vc(0.9), Kit.chalk()]:
		assert_has(made, ShaderPreheat._key(ShaderPreheat.settings_of(mat)), "made while the game loads")


func test_the_drawings_stay_inside_their_part_of_the_picture() -> void:
	var image := Kit.chalk_image()
	assert_eq(image.get_size(), Vector2i(512, 512))
	assert_true(image.has_mipmaps())
	for drawing: Dictionary in Kit.DRAWINGS:
		var px: Rect2 = drawing["px"]
		assert_almost_eq(px.size.x / px.size.y, drawing["size"].x / drawing["size"].y, 0.02, "not stretched")
		var ink := 0
		var edge := 0
		for y: int in range(int(px.position.y), int(px.end.y)):
			for x: int in range(int(px.position.x), int(px.end.x)):
				if image.get_pixel(x, y).a > 0.05:
					ink += 1
					if x < px.position.x + 1 or y < px.position.y + 1 or x > px.end.x - 2 or y > px.end.y - 2:
						edge += 1
		assert_between(ink / px.get_area(), 0.04, 0.5, "%s is a line drawing" % drawing["id"])
		assert_eq(edge, 0, "%s is not cut off" % drawing["id"])
	for mesh: Mesh in [Kit.curtains(), Kit.flower_box(), Kit.blossoms()]:
		assert_lt(mesh.get_faces().size() / 3, 200)
	var box := Kit.flower_box().get_aabb().merge(Kit.blossoms().get_aabb())
	assert_lt(box.end.z, 0.32, "over the pavement's edge only")
	assert_lt(box.end.y, 0.26)

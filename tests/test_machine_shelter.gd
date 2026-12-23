extends GutTest
## The lean-to over the landing yard's workbench (systems/camp/machines/shelter_model.gd, built by
## tools/yard_build/machines/shelter.py): YardArt.dress_board mounts the file's parts on the yard's
## own nodes, its lamps follow the power, Low draws the light meshes, and it clears the workbench.

const PATH: String = ShelterModel.PATH

var _quality: int


func before_each() -> void:
	_quality = Settings.quality
	Settings.quality = Settings.Quality.HIGH


func after_each() -> void:
	Settings.quality = _quality
	Settings.changed.emit()


## The node layout planet/sites/yard_site.gd makes for the lean-to.
func _bits() -> Dictionary:
	var shack := Node3D.new()
	add_child_autofree(shack)
	var bits: Dictionary = {}
	for k: String in ["frame", "roof", "back", "side", "bulb"]:
		var m := MeshInstance3D.new()
		m.name = k.capitalize()
		shack.add_child(m)
		bits[k] = m
	(bits["roof"] as Node3D).position = Vector3(0, 2.3, -0.05)
	(bits["back"] as Node3D).position = Vector3(0, 1.15, -1.15)
	(bits["side"] as Node3D).position = Vector3(-1.62, 0.8, -0.45)
	(bits["bulb"] as Node3D).position = Vector3(0, 2.15, -0.4)
	return bits


func _tris(m: Mesh) -> int:
	var n: int = 0
	for s: int in m.get_surface_count():
		@warning_ignore("integer_division")
		n += (m.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n


func _lit(node: MeshInstance3D) -> bool:
	for s: int in node.mesh.get_surface_count():
		if node.mesh.surface_get_material(s).resource_name in ["Lamp", "Pilot"]:
			return node.get_surface_override_material(s) == null
	return false


func test_the_board_mounts_the_modelled_shelter_on_the_yards_nodes() -> void:
	var bits := _bits()
	await YardArt.dress_board(bits)
	for part: String in ShelterModel.PARTS:
		var holder := bits[ShelterModel.PARTS[part]] as MeshInstance3D
		assert_null(holder.mesh, "the yard's own node draws nothing (no old Kit mesh)")
		var node := holder.get_node(part) as MeshInstance3D
		assert_eq(node.mesh, YardModels.mesh(PATH, part), part + " is the file's mesh")
		assert_eq(node.transform, Transform3D.IDENTITY, "in its holder's own space")
		var far := node.get_node(part + "Far") as MeshInstance3D
		assert_eq(far.mesh, YardModels.mesh(PATH, part + "Far"))
		assert_eq(far.visibility_range_begin, node.visibility_range_end, "one takes over where the other stops")
	for k: String in ["roof", "back"]:
		assert_null((bits[k] as MeshInstance3D).mesh, "posts, roof and back wall are one mesh under the frame")
		assert_eq((bits[k] as Node).get_child_count(), 0)
	assert_eq(str((bits["frame"] as Node).name), "Frame", "names and paths stay")
	await YardArt.dress_board(bits)
	assert_eq((bits["frame"] as Node).get_child_count(), 1, "dressing twice mounts it once")
	(bits["frame"] as Node3D).visible = false  # what Camp does until the lean-to is built
	assert_false(((bits["frame"] as Node).get_node("Shelter") as Node3D).is_visible_in_tree())


func test_levels_and_budget() -> void:
	var total: Dictionary = {"": 0, "Low": 0, "Far": 0}
	for part: String in ShelterModel.PARTS:
		var near: int = _tris(YardModels.mesh(PATH, part))
		var low: int = _tris(YardModels.mesh(PATH, part + "Low"))
		assert_between(float(low) / near, 0.1, 0.36, "%s Low is about a quarter (%d of %d)" % [part, low, near])
		for end: String in total:
			var m: Mesh = YardModels.mesh(PATH, part + end)
			total[end] += _tris(m)
			assert_true((m.surface_get_material(0) as BaseMaterial3D).vertex_color_use_as_albedo, "%s%s is painted by its vertex colours" % [part, end])
	assert_between(total[""], 3000, 9000, "the whole shelter, near")
	assert_lt(total["Far"], 700, "the whole shelter, far")
	gut.p("shelter: near %d, Low %d, Far %d triangles" % [total[""], total["Low"], total["Far"]])


func test_the_lamps_follow_the_power() -> void:
	var bits := _bits()
	await YardArt.dress_board(bits)
	var bulb := (bits["bulb"] as Node).get_node("ShelterBulb") as MeshInstance3D
	var frame := (bits["frame"] as Node).get_node("Shelter") as MeshInstance3D
	assert_true(_lit(bulb), "old-town work: lit whenever it shows")
	assert_true(_lit(frame), "the junction box's pilot light")
	YardArt.set_powered(bits["bulb"], false)
	assert_false(_lit(bulb), "the power reaches it through the yard's node")
	assert_true(_lit(frame))
	YardArt.set_powered(bits["bulb"], true)
	assert_true(_lit(bulb))
	YardArt.set_wear(bits["frame"], 0.72)  # it has one look: wear changes nothing and breaks nothing
	assert_eq(frame.mesh, YardModels.mesh(PATH, "Shelter"))


func test_low_graphics_draws_the_light_meshes() -> void:
	var bits := _bits()
	await YardArt.dress_board(bits)
	Settings.quality = Settings.Quality.LOW
	Settings.changed.emit()
	await wait_process_frames(2)
	for part: String in ShelterModel.PARTS:
		var node := (bits[ShelterModel.PARTS[part]] as Node).get_node(part) as MeshInstance3D
		assert_eq(node.mesh, YardModels.mesh(PATH, part + "Low"), part + " on Low")
	assert_true(_lit((bits["bulb"] as Node).get_node("ShelterBulb") as MeshInstance3D), "and still lit")


## Same footprint as the lean-to it replaces, and room for the settlers' workbench under it.
func test_it_fits_the_yards_colliders_and_clears_the_workbench() -> void:
	var a: AABB = YardModels.mesh(PATH, "Shelter").get_aabb()
	assert_almost_eq(a.position.y, 0.0, 0.02, "stands on the ground")
	assert_between(a.end.y, 2.5, 2.95, "roof and solar panel")
	assert_almost_eq(a.size.x, 4.0, 0.7, "roof 3.9 m wide, the rain butt and crates beside it")
	var side: AABB = YardModels.mesh(PATH, "ShelterSide").get_aabb()
	assert_almost_eq(side.position.y, -0.8, 0.01, "the half wall stands on the ground under its node")
	assert_lt(absf(side.get_center().x), 0.07, "in the plane of its body (0.14 m thick)")
	assert_between(side.size.z, 1.2, 1.45, "as long as its body (1.42 m)")
	# Nothing of the shelter inside the bench's own space: x -1.17..1.33, z -1.12..-0.06 (bench at
	# z -0.65 in the shack), up to its lamp at 2.15 m.
	var bench := AABB(Vector3(-1.17, 0.0, -1.12), Vector3(2.5, 2.15, 1.06))
	var verts: PackedVector3Array = YardModels.mesh(PATH, "Shelter").get_faces()
	var inside: int = 0
	for v: Vector3 in verts:
		if bench.has_point(v):
			inside += 1
	assert_eq(inside, 0, "no post, wall board, purlin or pipe reaches into the workbench")
	var bulb: AABB = YardModels.mesh(PATH, "ShelterBulb").get_aabb()
	assert_gt(bulb.position.y + 2.15, 2.0, "the lamp hangs above head height")
	# The workbench's picture sign stands on the roof's raised front edge (YardSite.SIGN_ON_ROOF).
	var top: float = 0.0
	for v: Vector3 in verts:
		if absf(v.x) < 0.3 and v.z > YardSite.SIGN_ON_ROOF.z - 0.06:
			top = maxf(top, v.y)
	assert_almost_eq(top, YardSite.SIGN_ON_ROOF.y, 0.05, "the roof's front edge is where the sign stands")

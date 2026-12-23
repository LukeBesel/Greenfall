extends GutTest
## The junk's meshes made on worker threads behind the loading screen (planet/orbit/junk_meshes.gd) are the
## same as those made one by one where they are first drawn.

var _tables: Array[Dictionary] = [AssetLib._lite, AssetLib._lite_by_rid, AssetLib._lite_src, JunkLod._far, JunkFarSingle._cache,
	JunkFarSingle._colors, JunkLooks._fit, JunkLooks._large, JunkLooks._near, JunkLooks._landmarks]
var _kept: Array[Dictionary] = []
var _quality: int = 0


func before_each() -> void:
	_quality = Settings.quality
	_kept.clear()
	for t: Dictionary in _tables:
		_kept.append(t.duplicate())
		t.clear()


func after_each() -> void:
	Settings.quality = _quality
	for i: int in _tables.size():
		_tables[i].clear()
		_tables[i].merge(_kept[i])


func _count() -> int:
	return _tables.reduce(func(n: int, t: Dictionary) -> int: return n + t.size(), 0)


## Its points and triangles, and what it is painted with. A look made again has a material of its own: the same
## kind with the same pictures and colour, another object.
func _look(mesh: Mesh) -> Array:
	var shape: Array = []
	var paint: Array = []
	for s: int in mesh.get_surface_count():
		shape.append(mesh.surface_get_arrays(s))
		paint.append(_paint(mesh.surface_get_material(s)))
	return [shape, paint]


func _paint(m: Material) -> Array:
	if m is ShaderMaterial:
		var sh: Shader = (m as ShaderMaterial).shader
		return [sh.resource_path if sh.resource_path != "" else sh.code]
	var std := m as BaseMaterial3D
	if std == null:
		return [m]
	return [std.albedo_color, std.albedo_texture, std.normal_texture, std.roughness, std.metallic, std.transparency, std.cull_mode]


func _all(looks: PackedStringArray) -> Dictionary:
	var out: Dictionary = {}
	var q: int = Settings.quality
	for id: String in JunkMeshes.shared_models():
		var near: Mesh = AssetLib.model_mesh_lite(id, JunkLod.NEAR_TRIS[q])
		out[id] = _look(JunkLooks.dressed(near, id))
		var far: Mesh = JunkLod.far_for(id, q, JunkLod._tris(near) > JunkLod.HEAVY_TRIS)
		out[id + " far"] = _look(JunkLooks.far(JunkFarSingle.single(far), id))
	for id: String in JunkMeshes.landmarks():
		out[id + " landmark"] = _look(AssetLib.model_mesh_lite(id, JunkLod.LANDMARK_TRIS[q]))
	for look: String in looks:
		for lod: int in 2:
			out["%s %d" % [look, lod]] = _look(JunkLooks.look_mesh(look, lod))
	return out


func test_made_ahead_is_the_same_as_made_one_by_one() -> void:
	var looks := PackedStringArray()
	for look: String in JunkLooks.all_looks():
		if AssetLib.has_model(JunkLooks.host(look)):
			looks.append(look)
	assert_gt(looks.size(), 20)
	for q: int in [0, 2]:
		Settings.quality = q
		for t: Dictionary in _tables:
			t.clear()
		BuildBudget.begin(get_tree())
		await JunkMeshes.make()
		BuildBudget.end()
		var made: int = _count()
		var ahead: Dictionary = _all(looks)
		assert_eq(_count(), made, "nothing was left to make at quality %d" % q)
		for t: Dictionary in _tables:
			t.clear()
		var one_by_one: Dictionary = _all(looks)
		for what: String in one_by_one:
			assert_true(ahead[what][0] == one_by_one[what][0], "%s at quality %d: its shape" % [what, q])
			assert_eq(ahead[what][1], one_by_one[what][1], "%s at quality %d: its paint" % [what, q])


## The build asks for them early, and again where it needs them: it then waits for the first.
func test_who_comes_second_waits() -> void:
	Settings.quality = 0
	BuildBudget.begin(get_tree())
	JunkMeshes.make()
	assert_true(JunkMeshes._busy)
	await JunkMeshes.make()
	assert_false(JunkMeshes._busy)
	var made: int = _count()
	await JunkMeshes.make()
	assert_eq(_count(), made)
	BuildBudget.end()


func test_without_a_loading_screen_it_does_nothing() -> void:
	await JunkMeshes.make()
	assert_eq(_count(), 0)

extends GutTest
## An Ochre base goes up a few milliseconds a frame as Lumi comes back to it (OchreSites.build_async,
## SitePrefab). It must be the same base as the one built in one go.

const BASES: Array = [["hub_base", ""], ["hub_base", "mirrors"], ["hub_base", "bench"], ["hub_base", "slag"],
	["toppled_excavator", ""], ["toppled_excavator", "truck"], ["oasis", ""], ["oasis", "glass"]]


func after_each() -> void:
	if BuildBudget.active():
		BuildBudget.end()


func _opts(variant: String) -> Dictionary:
	return {"hub": {"variant": variant}, "hub_index": 3, "seed": 5}


## Every mesh and every place, in order.
func _look(site: Node3D) -> PackedStringArray:
	var out := PackedStringArray()
	for n: Node in site.find_children("*", "Node3D", true, false):
		var line: String = "%s %s" % [n.get_class(), (n as Node3D).transform]
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			line += " %d %s" % [(n as MeshInstance3D).mesh.get_surface_count(), (n as MeshInstance3D).mesh.get_aabb()]
		elif n is MultiMeshInstance3D:
			line += " %d %s" % [(n as MultiMeshInstance3D).multimesh.instance_count, (n as MultiMeshInstance3D).multimesh.mesh.get_aabb()]
		out.append(line)
	out.append(str(site.get_meta("landmark", {})))
	return out


## Says where the first difference is: whole lists are too long to read.
func _same(got: PackedStringArray, want: PackedStringArray, what: String) -> void:
	var at: int = -1
	for k: int in maxi(got.size(), want.size()):
		if k >= got.size() or k >= want.size() or got[k] != want[k]:
			at = k
			break
	assert_eq(at, -1, "%s: %d and %d things, first difference: %s | %s" % [what, got.size(), want.size(),
		got[at] if at >= 0 and at < got.size() else "", want[at] if at >= 0 and at < want.size() else ""])


func _root() -> Node3D:
	var r := Node3D.new()
	r.process_mode = Node.PROCESS_MODE_DISABLED  # fans and wheels stand still: they turn while the rest goes up
	add_child_autofree(r)
	return r


func test_step_by_step_gives_the_same_base() -> void:
	for b: Array in BASES:
		var whole: PackedStringArray = _look(OchreSites.build(b[0], _root(), 4, 0.8, _opts(b[1])))
		KitMesh.clear_cache()
		BuildBudget.begin_play(get_tree(), 1)
		var from: int = Engine.get_process_frames()
		var site: Node3D = await OchreSites.build_async(_root(), b[0], 4, 0.8, _opts(b[1]))
		assert_gt(Engine.get_process_frames() - from, 4, "%s %s is spread over frames" % b)
		BuildBudget.end()
		_same(_look(site), whole, "%s %s" % b)


func test_two_bases_at_once_do_not_mix() -> void:
	var a: PackedStringArray = _look(OchreSites.build("hub_base", _root(), 4, 0.8, _opts("slag")))
	var b: PackedStringArray = _look(OchreSites.build("oasis", _root(), 4, 0.8, _opts("")))
	BuildBudget.begin_play(get_tree(), 1)
	var got: Array[Node3D] = [null, null]
	(func() -> void: got[0] = await OchreSites.build_async(_root(), "hub_base", 4, 0.8, _opts("slag"))).call()
	(func() -> void: got[1] = await OchreSites.build_async(_root(), "oasis", 4, 0.8, _opts(""))).call()
	for k: int in 600:
		if got[0] != null and got[1] != null:
			break
		await get_tree().process_frame
	_same(_look(got[0]), a, "hub_base")
	_same(_look(got[1]), b, "oasis")


func test_a_base_that_goes_away_half_built() -> void:
	for b: Array in BASES:
		KitMesh.clear_cache()
		BuildBudget.begin_play(get_tree(), 1)
		var root := Node3D.new()
		add_child(root)
		var done: Array = []
		(func() -> void:
			var site: Variant = await OchreSites.build_async(root, b[0], 4, 0.8, _opts(b[1]))
			done.append(site)).call()
		for k: int in 3:
			await get_tree().process_frame
		root.free()
		for k: int in 600:  # a worker may still be busy with one of its buildings
			if not done.is_empty():
				break
			await get_tree().process_frame
		assert_eq(done, [null], "%s %s stops without a word" % b)
		BuildBudget.end()


func test_a_big_model_is_solid_in_pieces_and_whole() -> void:
	var mesh: ArrayMesh = KitBuilding.mesh_for("module_large", "repaired", 51, OchreSites.KIT_PALETTE).mesh
	var tris: int = SitePrefab._triangles(mesh)
	assert_gt(tris, SitePrefab.SHAPE_TRIS, "a big one")
	var pieces: Array[PackedVector3Array] = []
	for s: int in mesh.get_surface_count():
		SitePrefab._cut_faces(mesh.surface_get_arrays(s), pieces)
	var n: int = 0
	var all := AABB(pieces[0][0], Vector3.ZERO)
	for p: PackedVector3Array in pieces:
		n += p.size()
		assert_lt(p.size(), SitePrefab.SHAPE_TRIS * 3 * 3)
		for v: Vector3 in p:
			all = all.expand(v)
	assert_eq(n, tris * 3, "no triangle is lost")
	assert_true(all.is_equal_approx(mesh.get_aabb()) or all.size.distance_to(mesh.get_aabb().size) < 0.01, "%s against %s" % [all, mesh.get_aabb()])


func test_a_building_made_ahead_is_the_same_building() -> void:
	var pal: Dictionary = KitBuilding.DEFAULT_PALETTE.duplicate()
	pal.merge(OchreSites.KIT_PALETTE, true)
	KitMesh.clear_cache()
	var whole: ArrayMesh = KitBuilding.mesh_for("hangar", "repaired", 52, pal).mesh
	KitMesh.clear_cache()
	BuildBudget.begin_play(get_tree(), 1)
	await KitBuilding.warm("hangar", "repaired", 52, OchreSites.KIT_PALETTE)
	BuildBudget.end()
	var builds: int = int(KitMesh.stats["mesh_builds"])
	var ahead: ArrayMesh = KitBuilding.mesh_for("hangar", "repaired", 52, pal).mesh
	assert_eq(int(KitMesh.stats["mesh_builds"]), builds, "it was ready")
	assert_eq(ahead.get_surface_count(), whole.get_surface_count())
	for k: int in whole.get_surface_count():
		assert_eq(ahead.surface_get_name(k), whole.surface_get_name(k))
		assert_eq(ahead.surface_get_arrays(k)[Mesh.ARRAY_VERTEX], whole.surface_get_arrays(k)[Mesh.ARRAY_VERTEX])


func test_quitting_halfway_ends_the_build() -> void:
	BuildBudget.begin_play(get_tree(), 1)
	var done: Array = []
	(func() -> void: done.append(await OchreSites.build_async(_root(), "hub_base", 4, 0.8, _opts("slag")))).call()
	await get_tree().process_frame
	assert_eq(done, [])
	BuildBudget.finish_pending()
	assert_eq(done, [null], "nobody waits for a frame any more")
	BuildBudget.closing = false
	BuildBudget.end()


## Ochre's prefab at a new level while its walls still go up: it stands at the new level in the end.
func test_a_new_level_while_the_walls_go_up() -> void:
	var p := SitePrefab.new()
	p.planet_id = "ochre"
	p.stage = 3
	p.builder = func(holder: Node3D, st: int, r: float) -> Variant:
		return await OchreSites.build_async(holder, "hub_base", st, r, _opts("bench"))
	BuildBudget.begin_play(get_tree(), 1)
	add_child_autofree(p)
	p.build()
	for k: int in 900:
		if p.content != null:
			break
		await get_tree().process_frame
	assert_not_null(p.content)
	assert_false(p.is_built, "its walls are still to come")
	var first: Node3D = p.content
	p.set_stage(4)
	assert_same(p.content, first, "not torn down in the middle")
	for k: int in 900:
		if p.is_built and p.content != first:
			break
		await get_tree().process_frame
	assert_true(p.is_built)
	assert_false(is_instance_valid(first), "built anew at the new level")
	assert_not_null(p.body)
	assert_eq(p.find_children("SiteBody*", "StaticBody3D", false, false).size(), 1, "one set of walls")
	BuildBudget.end()

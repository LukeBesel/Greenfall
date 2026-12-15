extends GutTest
## The works bases' own pieces (planet/sites/character/gantry_works.gd, stack_works.gd,
## crane_court.gd): each builds on its site without errors, adds meshes and colliders, keeps every
## solid off the yard and inside the pad, and changes with the base's level.

const HUBS: Dictionary = {7: "gantry_works", 4: "stack_works", 1: "crane_court"}


func _build(hub: int, stage: int) -> SitePrefab:
	var root := Node3D.new()
	add_child_autofree(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "prefab": "ruin_block", "hub_index": hub, "seed": 4471}, stage, 0.0)
	if not p.is_built:
		await p.rebuilt
	return p


func _character(p: SitePrefab) -> BaseCharacter:
	var vs: VerdanceSite = p.content.get_child(0) as VerdanceSite
	return vs.character if vs else null


func test_builders_are_named_in_the_data() -> void:
	for hub: int in HUBS:
		var id: String = HUBS[hub]
		var lk: Dictionary = BaseCharacter.look_for(id)
		assert_eq(str(lk.get("builder", "")), id, "%s names its builder" % id)
		assert_true(ResourceLoader.exists("res://planet/sites/character/%s.gd" % id), "%s builder exists" % id)


func test_each_works_base_builds_off_the_yard() -> void:
	for hub: int in HUBS:
		var p: SitePrefab = await _build(hub, 1)
		var c: BaseCharacter = _character(p)
		assert_not_null(c, "hub %d has its character layer" % hub)
		if c == null:
			continue
		assert_eq(c.hub_id, HUBS[hub])
		var meshes: Array = c.find_children("*", "MeshInstance3D", true, false)
		assert_gt(meshes.size(), 4, "%s placed its pieces" % c.hub_id)
		assert_gt(c.foot.size(), 4, "%s has solids" % c.hub_id)
		var yard := Rect2(-BaseCharacter.YARD_R, -BaseCharacter.YARD_R, BaseCharacter.YARD_R * 2.0, BaseCharacter.YARD_R * 2.0)
		for f: Rect2 in c.foot:
			assert_false(f.intersects(yard), "%s keeps %s off the yard" % [c.hub_id, f])
			assert_lt(f.get_center().length(), c.town_r, "%s keeps %s on the pad" % [c.hub_id, f])
		# No piece is a triangle hog.
		for mi: MeshInstance3D in meshes:
			var m: ArrayMesh = mi.mesh as ArrayMesh
			if m == null:
				continue
			var tris: int = 0
			for si: int in m.get_surface_count():
				tris += m.surface_get_array_len(si) / 3
			assert_lt(tris, 12000, "%s piece %s: %d tris" % [c.hub_id, mi.name, tris])


func test_level_changes_what_shows() -> void:
	for hub: int in HUBS:
		var p: SitePrefab = await _build(hub, 1)
		var c: BaseCharacter = _character(p)
		if c == null:
			fail_test("hub %d has no character" % hub)
			continue
		var shown_broken: String = _visible(c)
		var lights_broken: int = _lights(c)
		c.set_level(5)
		assert_eq(c.state, "restored")
		assert_ne(_visible(c), shown_broken, "%s shows different pieces when restored" % c.hub_id)
		assert_gt(_lights(c), lights_broken, "%s lights come on when restored" % c.hub_id)
		c.set_level(1)
		assert_eq(_visible(c), shown_broken, "%s goes back when broken" % c.hub_id)
		if c.hub_id == "stack_works":
			_check_stack_ground(c)


func _check_stack_ground(c: BaseCharacter) -> void:
	var slab := c._builder.get("_slab") as MeshInstance3D
	var weeds := c._builder.get("_tufts") as MultiMeshInstance3D
	var grass := weeds.multimesh
	var tall := grass.mesh
	assert_gt(grass.instance_count, 0)
	assert_almost_eq(slab.position.y + slab.mesh.get_aabb().end.y, 0.03, 0.001, "concrete clears the pad")
	for level: int in [1, 3, 4, 5, 2, 1]:
		c.set_level(level)
		assert_true(slab.is_visible_in_tree())
		assert_true(weeds.is_visible_in_tree())
		var surface := slab.get_active_material(0) as ShaderMaterial
		var tint: Color = surface.get_shader_parameter("base_tint")
		if level >= 4:
			assert_gt(tint.get_luminance(), 0.48, "the works concrete brightens on restoration")
			assert_lt(grass.mesh.get_aabb().size.y, tall.get_aabb().size.y * 0.5)
		else:
			assert_true(tint.is_equal_approx(Color(0.33, 0.335, 0.33)), "retain the weathered floor")
			assert_same(grass.mesh, tall, "the original growth returns on downgrade")


## Which meshes show, as a string of their instance ids.
func _visible(c: BaseCharacter) -> String:
	var ids: PackedStringArray = []
	for mi: Node in c.find_children("*", "MeshInstance3D", true, false):
		if (mi as Node3D).visible:
			ids.append(str(mi.get_instance_id()))
	return ",".join(ids)


func _lights(c: BaseCharacter) -> int:
	var n: int = 0
	for l: Node in c.find_children("*", "OmniLight3D", true, false):
		if (l as Node3D).visible:
			n += 1
	return n

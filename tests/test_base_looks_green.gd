extends GutTest
## The green suburbs' own pieces (planet/sites/character/garden_row.gd, tank_hill.gd, lake_light.gd):
## each builds without errors on its hub, keeps off the yard and the pad's edge, and changes with the
## base's level (dead plants while broken, green from repaired, blossom when restored).

const HUBS: Dictionary = {9: "garden_row", 3: "tank_hill", 6: "lake_light"}


func _site(hub: int, stage: int) -> VerdanceSite:
	var root := Node3D.new()
	add_child_autofree(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "prefab": "ruin_block", "hub_index": hub}, stage, 0.0)
	if not p.is_built:
		await p.rebuilt
	return p.content.get_child(0) as VerdanceSite


func _visible_named(c: Node, tag: String) -> int:
	var n: int = 0
	for mi: Node in c.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).visible and String(mi.name).contains(tag):
			n += 1
	return n


func test_builders_build_and_keep_off_the_yard() -> void:
	for hub: int in HUBS:
		var vs: VerdanceSite = await _site(hub, 1)
		assert_not_null(vs, "hub %d builds" % hub)
		var c: BaseCharacter = vs.character
		assert_not_null(c, "hub %d has its character layer (%s)" % [hub, HUBS[hub]])
		if c == null:
			continue
		assert_eq(str(c.look.get("builder", "")), HUBS[hub])
		assert_gt(c.find_children("*", "MeshInstance3D", true, false).size(), 3, "hub %d placed pieces" % hub)
		assert_gt(c.foot.size(), 3, "hub %d pieces are solid / keep the junk off" % hub)
		var yard := Rect2(-BaseCharacter.YARD_R, -BaseCharacter.YARD_R, BaseCharacter.YARD_R * 2.0, BaseCharacter.YARD_R * 2.0)
		for r: Rect2 in c.foot:
			assert_false(r.intersects(yard), "hub %d: %s is off the yard" % [hub, str(r)])
		var cs: Array = c.find_children("*", "CollisionShape3D", true, false)
		for n: Node in cs:
			var p: Vector3 = (n as Node3D).position
			assert_false(Vector2(p.x, p.z).length() < BaseCharacter.YARD_R, "hub %d: no collider in the yard" % hub)


func test_garden_row_opens_blocks_into_gardens() -> void:
	var vs: VerdanceSite = await _site(9, 1)
	var c: BaseCharacter = vs.character
	assert_not_null(c)
	var b: Variant = c.get("_builder")
	var gardens: Array = b.get("gardens")
	assert_gt(gardens.size(), 3, "several blocks are gardens")
	for key: Vector2i in gardens:
		assert_ne(key, Vector2i.ZERO, "the yard is never a garden")
		var bd: Dictionary = vs.layout.blocks.get(key, {})
		assert_eq((bd.get("buildings", []) as Array).size(), 0, "garden block %s has no buildings" % str(key))
	var st: Dictionary = b.get("stats")
	assert_gt(float(st.get("plots", 0)), 6.0, "allotment plots")
	assert_gt(float(st.get("trees", 0)), 6.0, "fruit trees")


func test_orchard_sprays_share_one_atlas_and_preserve_the_next_tree() -> void:
	const Garden := preload("res://planet/sites/character/green_kit.gd")
	var wood := KitMesh.Builder.new(53)
	var green := KitMesh.Builder.new(54)
	var bloom := KitMesh.Builder.new(55)
	var bare := KitMesh.Builder.new(53)
	var draws := RandomNumberGenerator.new()
	draws.seed = 54
	for k: int in 2:
		var t := Garden.x(Vector3(k * 6, 0, 0))
		Garden.fruit_tree(wood, green, bloom, t, 1.2)
		Garden.fruit_tree(bare, null, null, t, 1.2)
		# Old canopy: three radii in the wood builder, four turns and four
		# material seeds in the green builder. Fruit took nine xyz offsets.
		for i: int in 3 + 9 * 3:
			bare.rng.randf()
		for i: int in 8:
			draws.randf()
		assert_eq(wood.rng.state, bare.rng.state)
		assert_eq(green.rng.state, draws.state)
	assert_eq(green.surface_count(), 1)
	assert_lte(green.tri_count(), 2 * 360, "within the four original bushes per tree")
	assert_false(wood.surf.has("foliage"))
	assert_gt(bloom.tri_count(), 0)
	var mi := MeshInstance3D.new()
	autofree(mi)
	mi.mesh = green.commit()
	Garden.apply(mi, "restored", true)
	assert_eq(mi.get_surface_override_material(0), FloraKit.material_near_fade())
	assert_gt(mi.mesh.get_aabb().position.y, 2.0, "the lowest foliage clears the path")


func test_state_changes_plants() -> void:
	var vs: VerdanceSite = await _site(9, 1)
	var c: BaseCharacter = vs.character
	assert_not_null(c)
	var b: Variant = c.get("_builder")
	var dead: Array = b.get("dead")
	var green: Array = b.get("green")
	var bloom: Array = b.get("bloom")
	assert_gt(dead.size(), 0)
	assert_gt(green.size(), 0)
	assert_gt(bloom.size(), 0)
	assert_true((dead[0] as Node3D).visible, "broken: dead plants show")
	assert_false((green[0] as Node3D).visible, "broken: no green leaves")
	vs.set_level(3)
	assert_false((dead[0] as Node3D).visible)
	assert_true((green[0] as Node3D).visible, "repaired: green")
	assert_false((bloom[0] as Node3D).visible, "repaired: no blossom yet")
	vs.set_level(5)
	assert_true((bloom[0] as Node3D).visible, "restored: blossom and flowers")


func test_store_and_lawns_keep_their_own_textures_after_mesh_batching() -> void:
	var vs := await _site(9, 2)
	const K := preload("res://planet/sites/character/green_kit.gd")
	var seen := {}
	for node in vs.character.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		var am := mi.mesh as ArrayMesh
		if not am:
			continue
		for i in am.get_surface_count():
			var key := am.surface_get_name(i)
			if key in [K.LAWN, K.STRAW, K.BRICK, K.ROOF_TILE] and not seen.has(key):
				var mat := mi.get_surface_override_material(i) as StandardMaterial3D
				assert_not_null(mat)
				if mat:
					assert_true(mat.uv1_triplanar)
					assert_not_null(mat.albedo_texture)
					assert_not_null(mat.normal_texture)
					seen[key] = true
	assert_eq(seen.size(), 4)


func test_repaired_hedge_preserves_placement_seeds_and_limits_geometry() -> void:
	const K := preload("res://planet/sites/character/green_kit.gd")
	var base := KitMesh.Builder.new(93)
	var live := KitMesh.Builder.new(94)
	var expected := KitMesh.Builder.new(93)
	var original_green := live.rng.state
	K.hedge(base, live, Vector3.ZERO, Vector3.RIGHT * 7.5)
	for i in 7:  # one core and two draws for each 2.5 m section
		expected.rng.randf()
	assert_eq(base.rng.state, expected.rng.state)
	assert_eq(live.rng.state, original_green)
	assert_false(base.surf.has("hedge_leaf"))
	assert_eq(live.order, PackedStringArray(["hedge_leaf"]))
	assert_gt(live.tri_count(), 0)
	assert_lte(base.tri_count() + live.tri_count(), 360)


func test_a_dead_hedge_is_twigs_and_leaves_the_placement_alone() -> void:
	const K := preload("res://planet/sites/character/green_kit.gd")
	var alive := KitMesh.Builder.new(93)
	var dead := KitMesh.Builder.new(93)
	K.hedge(alive, KitMesh.Builder.new(94), Vector3.ZERO, Vector3.RIGHT * 7.5)
	K.hedge(dead, KitMesh.Builder.new(94), Vector3.ZERO, Vector3.RIGHT * 7.5, 1.1, 0.8, true)
	assert_eq(dead.rng.state, alive.rng.state)
	assert_true(dead.surf.has(K.DEAD_HEDGE))
	assert_false(dead.surf.has("leaves"))
	assert_true(dead.surf.has(K.DEAD_TWIGS))
	assert_lte(dead.tri_count(), 360)
	assert_not_null((K.finish(K.DEAD_HEDGE, "broken") as StandardMaterial3D).albedo_texture)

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

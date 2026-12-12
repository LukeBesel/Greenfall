extends GutTest
## [bases] The town bases' own pieces (planet/sites/character/: landing_yard, fairground,
## bus_depot, signal_heights) build without errors, keep off the yard, the start yard's machines
## and the lane north out of it, and change with the base's level.

const HUBS: Array = [[0, "start_yard", "landing_yard"], [2, "ruin_block", "fairground"], [5, "ruin_block", "bus_depot"], [8, "ruin_block", "signal_heights"]]


func _character(hub: int, prefab: String) -> BaseCharacter:
	var root := Node3D.new()
	add_child_autofree(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "prefab": prefab, "transform": Transform3D.IDENTITY, "hub_index": hub, "seed": 4471}, 1, 0.0)
	if not p.is_built:
		await p.rebuilt
	var found: Array[Node] = p.find_children("Character", "", true, false)
	for n: Node in found:
		if n is BaseCharacter:
			return n
	return null


func test_builders_are_named() -> void:
	for h: Array in HUBS:
		assert_eq(str(BaseCharacter.look_for(h[2]).get("builder", "")), h[2])
		assert_true(ResourceLoader.exists("res://planet/sites/character/%s.gd" % h[2]), h[2])


func test_town_bases_build_and_keep_off_the_yard() -> void:
	for h: Array in HUBS:
		var c: BaseCharacter = await _character(int(h[0]), str(h[1]))
		assert_not_null(c, "hub %d has its character layer" % h[0])
		if c == null:
			continue
		assert_eq(c.hub_id, h[2])
		var meshes: Array[Node] = c.find_children("*", "MeshInstance3D", true, false)
		assert_gt(meshes.size(), 2, "%s placed pieces in more than one level group" % h[2])
		assert_gt(c.foot.size(), 2, "%s pieces are solid" % h[2])
		var yard := Rect2(-BaseCharacter.YARD_R, -BaseCharacter.YARD_R, BaseCharacter.YARD_R * 2.0, BaseCharacter.YARD_R * 2.0)
		for f: Rect2 in c.foot:
			assert_false(f.intersects(yard), "%s piece %s keeps off the yard" % [h[2], str(f)])
			assert_lt(f.get_center().length(), c.town_r + 30.0, "%s piece on or by the pad" % h[2])
		for mi: Node in meshes:
			var m: Mesh = (mi as MeshInstance3D).mesh
			if m is ArrayMesh:
				var tris: int = 0
				for s: int in m.get_surface_count():
					tris += int((m as ArrayMesh).surface_get_array_len(s) / 3.0)
				assert_lt(tris, 60000, "%s %s stays a sane size" % [h[2], mi.name])


func test_landing_yard_keeps_the_lane_and_the_machines_clear() -> void:
	var c: BaseCharacter = await _character(0, "start_yard")
	assert_not_null(c)
	if c == null:
		return
	var lane := Rect2(-2.5, -c.town_r, 5.0, c.town_r)
	for f: Rect2 in c.foot:
		assert_false(f.intersects(lane), "the lane north stays open (%s)" % str(f))
		for k: String in VerdanceSite.START_YARD_ANCHORS:
			var a: Vector3 = VerdanceSite.START_YARD_ANCHORS[k][0]
			var d: bool = f.grow(2.0).has_point(Vector2(a.x, a.z))
			assert_false(d, "%s clear of the %s" % [str(f), k])
	# no water in the start town's own pieces: every solid stands on dry pad
	for f: Rect2 in c.foot:
		assert_false(c.wet(f.get_center().x, f.get_center().y), "dry: %s" % str(f))


func test_levels_show_and_hide_groups() -> void:
	var c: BaseCharacter = await _character(0, "start_yard")
	assert_not_null(c)
	if c == null:
		return
	c.set_level(1)
	var shown1: int = _visible(c)
	c.set_level(5)
	var shown5: int = _visible(c)
	assert_gt(shown5, shown1, "restored shows more (crowns, flowers, whole awnings)")
	c.set_level(3)
	assert_eq(c.state, "repaired")
	c.set_level(1)
	assert_eq(_visible(c), shown1, "back to broken")


func _visible(c: BaseCharacter) -> int:
	var n: int = 0
	for mi: Node in c.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).visible:
			n += 1
	return n

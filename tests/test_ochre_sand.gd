extends GutTest
## What stands in an Ochre base stands on its sand (planet/planets/ochre/sites.gd): the drifts ran up
## to a metre deep over scrap, plants, lamps and mirror posts that were all put at height 0.


func test_the_sand_is_level_under_the_big_things() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	for pair: Array in [["hub_base", ""], ["hub_base", "slag"], ["hub_base", "mirrors"], ["oasis", ""], ["toppled_excavator", "truck"]]:
		var s: Node3D = OchreSites.build(pair[0], root, 1, 0.0, {"hub": {"variant": pair[1]}, "hub_index": 3, "seed": 5})
		assert_gt(OchreSites._flats.size(), 0)
		for f: Vector3 in OchreSites._flats:
			for k: int in 6:
				var p := Vector2(f.x, f.y) + Vector2.from_angle(TAU * k / 6.0) * f.z * 0.7
				if p.length() < 0.8 * OchreSites._g_radius:
					assert_between(OchreSites.ground_y(p.x, p.y), -0.02, 0.12, "%s at %s" % [pair, p])
		s.free()


func test_scrap_and_plants_lie_on_the_drifts() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var s: Node3D = OchreSites.build("hub_base", root, 1, 0.5, {"hub": {}, "hub_index": 3, "seed": 5})
	var p := Vector3(0, -0.05, 33.0)
	assert_almost_eq(OchreSites.on_sand(p).y, OchreSites.ground_y(p.x, p.z) - 0.05, 0.001)
	var high: float = 0.0
	for a: int in 72:
		high = maxf(high, OchreSites.ground_y(cos(a * TAU / 72.0) * 36.0, sin(a * TAU / 72.0) * 36.0))
	assert_gt(high, 0.3, "there are still drifts")
	s.free()

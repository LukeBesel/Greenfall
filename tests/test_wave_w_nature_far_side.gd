extends GutTest
## The start yard's keep-out measures on the yard's own plane. The point right opposite on the globe
## has the same x and z there, so the start town's houses left their shapes in the trash on the far
## side too, and later in the plants.


func test_the_start_town_takes_no_ground_on_the_far_side() -> void:
	var grid := SphereGrid.new()
	grid.generate(2)
	grid.radius_m = 400.0
	var terrain := SphereTerrain.new(grid)
	var up := Vector3(0.3, 0.8, -0.5).normalized()
	var xf := Transform3D(SphereGrid.frame(up), up * terrain.R)
	var ko := YardKeepOut.for_site({"transform": xf}, terrain)
	var houses: Array[Rect2] = [Rect2(20.0, 10.0, 12.0, 9.0)]
	ko.add_footprints(houses)
	ko.add_clear_box(xf.translated_local(Vector3(-30.0, 0.0, 5.0)), Vector2(6.0, 4.0), true)
	var litter: Dictionary = {"rects": ko.rects, "discs": ko.discs, "inv": ko.xf_inv, "r": ko.radius, "bins": ko._bins, "bin_m": YardKeepOut.BIN_M}
	# the same x and z on the yard's plane: [here, on the far side]
	var spot := func(x: float, z: float) -> Array[Vector3]:
		var d: Vector3 = (xf * Vector3(x, 0.0, z)).normalized()
		return [d, d - up * 2.0 * d.dot(up)] as Array[Vector3]
	var pad: Array[Vector3] = spot.call(0.0, 0.0)
	var house: Array[Vector3] = spot.call(26.0, 14.5)
	var hall: Array[Vector3] = spot.call(-30.0, 5.0)
	assert_true(ko.blocks(pad[0]), "no trash on the pad")
	assert_true(ko.in_building(house[0]), "the house stands here")
	assert_true(ko.bare_ground(hall[0]), "and the hall")
	assert_true(SphereLitter._ko_blocks(litter, house[0]), "no paper in the house")
	for far: Vector3 in [pad[1], house[1], hall[1]]:
		assert_lt(far.dot(up), -0.9, "a point on the far side")
		assert_false(ko.blocks(far))
		assert_false(ko.blocks_local(ko.local(far)))
		assert_false(ko.in_building(far))
		assert_false(ko.bare_ground(far))
		assert_false(SphereLitter._ko_blocks(litter, far))

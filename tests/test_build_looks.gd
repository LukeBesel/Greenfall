extends GutTest
## The cheaper looks of what is built a little at a time in play give the same answers as the full ones.


func test_closer_than_agrees_with_the_measured_gap() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var near: int = 0
	for i: int in 1500:
		var xfs: Array[Transform3D] = []
		var sizes: Array[Vector2] = []
		for k: int in 2:
			var tilt := Basis(Vector3(1, 0, 0), rng.randf_range(-0.03, 0.03)) * Basis(Vector3.UP, rng.randf() * TAU)
			xfs.append(Transform3D(tilt.scaled(Vector3.ONE * rng.randf_range(0.8, 1.3)), Vector3(rng.randf_range(-14, 14), rng.randf_range(-1, 1), rng.randf_range(-14, 14))))
			sizes.append(Vector2(rng.randf_range(1, 18), rng.randf_range(1, 15)))
		var full: bool = Hinterland.rect_gap(xfs[0], sizes[0], xfs[1], sizes[1]) < Hinterland.MIN_GAP_M
		near += 1 if full else 0
		if Hinterland.closer_than(xfs[0], sizes[0], xfs[1], sizes[1], Hinterland.MIN_GAP_M) != full:
			fail_test("pair %d differs" % i)
			return
	assert_between(near, 100, 1400, "both answers came up")


extends GutTest
## The clean trail is drawn in fewer steps and looks the same.


## CleanTrail.stamp as it was written first, texel by texel.
static func _plain(data: PackedByteArray, at: Vector2, r: float, stride: int) -> void:
	var n: int = CleanTrail.TEX
	var k: float = float(n) / CleanTrail.SIZE_M
	var c: Vector2 = at * k + Vector2.ONE * n * 0.5
	for y: int in n:
		for x: int in n:
			var d: float = c.distance_to(Vector2(x + 0.5, y + 0.5))
			var v: int = int(clampf((r * k - d) / 1.5 + 0.5, 0.0, 1.0) * 255.0)
			data[(y * n + x) * stride] = maxi(data[(y * n + x) * stride], v)


func test_a_swept_disc_is_drawn_as_before() -> void:
	for stride: int in [1, 2]:
		var want := PackedByteArray()
		want.resize(CleanTrail.TEX * CleanTrail.TEX * stride)
		var got := want.duplicate()
		for spot: Vector3 in [Vector3(0.3, -0.2, 0.9), Vector3(1.1, 0.4, 1.7), Vector3(CleanTrail.SIZE_M * 0.5, 3.0, 1.2), Vector3(-7.7, 5.1, 0.05)]:
			_plain(want, Vector2(spot.x, spot.y), spot.z, stride)
			CleanTrail.stamp(got, Vector2(spot.x, spot.y), spot.z)
		var off: int = 0
		for i: int in want.size():
			off = maxi(off, absi(want[i] - got[i]))
		assert_lte(off, 1, "stride %d: at most one step of 255 from rounding" % stride)
		assert_gt(got.count(255), 10)

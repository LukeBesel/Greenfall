extends GutTest
## The kit's lamp posts and crate stacks stand on something (art/kit/kit_props.gd): the leaning post
## hung 35 cm over its foot, and the upper crates hung at one height over lower ones of any height.


class Boxes:
	extends KitMesh.Builder
	var boxes: Array = []  # [key, size, transform]
	var parts: Array = []  # [key, transform]

	func box(key: String, size: Vector3, t: Transform3D = Transform3D.IDENTITY, _bevel: float = -1.0, _seg: int = 1) -> void:
		boxes.append([key, size, t])

	func add(key: String, _prim: Array, t: Transform3D = Transform3D.IDENTITY, _seed: float = -1.0, _ao: float = 1.0) -> void:
		parts.append([key, t])


func test_a_lamp_post_stands_in_its_foot_in_every_state() -> void:
	for st: String in KitMat.STATES:
		var b := Boxes.new(4)
		KitProps.lamp_post(b, Transform3D.IDENTITY, 4.5, st)
		var foot: float = (b.boxes[0][1] as Vector3).y
		var pole: Transform3D = b.parts[0][1]
		assert_between(pole.origin.y, foot - 0.1, foot + 0.001, st)


func test_every_crate_lies_on_the_ground_or_on_another() -> void:
	for st: String in ["repaired", "broken", "restored"]:
		for seed_v: int in 40:
			var b := Boxes.new(seed_v)
			KitProps.crate_stack(b, Transform3D.IDENTITY, 5, st)
			var crates: Array[AABB] = []
			for q: Array in b.boxes:
				var s: Vector3 = q[1]
				if not is_equal_approx(s.y, 0.08):  # the frames
					crates.append((q[2] as Transform3D) * AABB(-s * 0.5, s))
			assert_eq(crates.size(), 5)
			for c: AABB in crates:
				var gap: float = absf(c.position.y)
				for o: AABB in crates:
					if o != c and absf(o.get_center().x - c.get_center().x) < 0.8:
						gap = minf(gap, absf(c.position.y - o.end.y))
				assert_lt(gap, 0.06, "%s, seed %d" % [st, seed_v])

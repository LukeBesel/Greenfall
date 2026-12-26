extends GutTest
## [a6] The four-legged animals (art/models/fauna/build_quad.py, fauna/fauna_rig.gd): they draw in
## colour on every renderer, carry the actions the game plays, have no fur shells, and a foot that
## is down stays where it was put when a gait plays at the speed it was keyed for.

const QUADS: Array[String] = ["cat", "deer", "stag", "fox", "fennec", "arctic_fox"]


func test_batches_carry_instance_colours() -> void:
	# Godot 4.7 Compatibility: custom data without instance colours gave the shader COLOR = 0 and
	# every shader-rigged animal drew black.
	var f := Fauna.new()
	add_child_autofree(f)
	for model: String in ["frog", "rabbit", "pigeon", "fish"]:
		var mm: MultiMesh = f._batch(model).multimesh
		assert_true(mm.use_colors, "%s batch has instance colours" % model)

func test_rigs_have_their_actions_and_no_shells() -> void:
	var want: Dictionary = {
		"cat": ["Idle", "Walk", "Trot", "Sit", "Groom", "Pet", "Sleep"],
		"deer": ["Idle", "Walk", "Gallop", "Eating"], "stag": ["Idle", "Walk", "Gallop", "Eating"],
		"fox": ["Idle", "Walk", "Gallop", "Eating", "Sit", "Sleep"], "fennec": ["Idle", "Walk", "Gallop", "Eating", "Sit", "Sleep"], "arctic_fox": ["Idle", "Walk", "Gallop", "Eating", "Sit", "Sleep"]}
	for id: String in QUADS:
		var r: FaunaRig = FaunaRig.make(id)
		assert_not_null(r, "%s rig loads" % id)
		if r == null:
			continue
		add_child_autofree(r)
		for a: String in want[id]:
			assert_true(r.anim.has_animation(a), "%s has action %s" % [id, a])
		assert_true(r.shells.is_empty(), "%s has no fur shells" % id)
		for mi: MeshInstance3D in r.meshes:  # every surface has one of the materials FaunaRig knows by name
			for si: int in mi.mesh.get_surface_count():
				var mat: Material = mi.mesh.surface_get_material(si)
				var nm: String = mat.resource_name if mat else ""
				assert_true(nm in ["Fur", "FurBaked", "FurSkin", "Skin", "Eye", "Gloss"], "%s surface material '%s' is one FaunaRig paints" % [id, nm])
		assert_true(r.skel.find_bone("head") >= 0, "%s has a head bone to look with" % id)


func test_real_proportions() -> void:
	# The toy cat's head was 16 cm wide on a 37 cm body. A house cat's is about a fifth of its length.
	var sizes: Dictionary = {"cat": [0.2, 0.34], "deer": [0.9, 1.15], "stag": [1.0, 1.3], "fox": [0.38, 0.56], "fennec": [0.33, 0.4], "arctic_fox": [0.38, 0.46]}
	for id: String in QUADS:
		var r: FaunaRig = FaunaRig.make(id)
		add_child_autofree(r)
		var bb := AABB()
		var first: bool = true
		for mi: MeshInstance3D in r.meshes:
			var b: AABB = FaunaRig._rel(mi, r) * mi.mesh.get_aabb()
			bb = b if first else bb.merge(b)
			first = false
		assert_between(bb.size.y, float(sizes[id][0]), float(sizes[id][1]), "%s stands %.2f m tall (ears and antlers included)" % [id, bb.size.y])
		assert_lt(bb.size.x, bb.size.z * 0.45, "%s is much longer than it is wide" % id)


func test_planted_feet_do_not_slide() -> void:
	for id: String in QUADS:
		var r: FaunaRig = FaunaRig.make(id)
		add_child_autofree(r)
		var v: float = FaunaRig.gait_speed(id, "Walk")
		assert_gt(v, 0.05, "%s Walk has a ground speed in gaits.json" % id)
		var bone: int = r.skel.find_bone("ftoe.L")
		assert_true(bone >= 0, "%s has a toe marker" % id)
		if bone < 0 or v <= 0.0:
			continue
		var len_s: float = r.anim.get_animation("Walk").length
		r.play("Walk", 1.0, 0.0)
		r.advance(0.0)
		for w: int in 5:  # the player takes a few steps to start the action; a whole cycle is sampled after
			r.advance(len_s / 48.0)
		# Sample one cycle: where the paw is and how high.
		var n: int = 48
		var pts: Array[Vector3] = []
		for k: int in n + 1:
			pts.append(r.to_local(r.skel.to_global(r.skel.get_bone_global_pose(bone).origin)))
			r.advance(len_s / n)
		var low: float = INF
		for p: Vector3 in pts:
			low = minf(low, p.y)
		var hgt: float = 0.0
		for p: Vector3 in pts:
			hgt = maxf(hgt, p.y - low)
		# While the toe is down (within 3% of its lift of the ground) it moves back under the body at
		# the gait's speed: on the ground it stands still.
		var worst: float = 0.0
		var down: int = 0
		for k: int in n:
			if pts[k].y - low < hgt * 0.03 and pts[k + 1].y - low < hgt * 0.03:
				var back: float = absf(pts[k].z - pts[k + 1].z) / (len_s / n)
				worst = maxf(worst, absf(back - v) / v)
				if absf(back - v) / v > 0.12:
					gut.p("%s sample %d: toe z %.4f -> %.4f, y %.4f -> %.4f (low %.4f, lift %.4f)" % [id, k, pts[k].z, pts[k + 1].z, pts[k].y, pts[k + 1].y, low, hgt])
				down += 1
		assert_gt(down, n * 2 / 5, "%s toe is on the ground for a good part of the walk (%d of %d samples)" % [id, down, n])
		assert_lt(worst, 0.12, "%s toe slides at most 12%% of its speed while down (worst %.0f%%)" % [id, worst * 100.0])
		assert_gt(hgt, 0.01, "%s lifts its paw in the swing (%.3f m)" % [id, hgt])

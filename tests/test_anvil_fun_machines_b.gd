extends GutTest
## Anvil's nine woken machines you can play with (planet/planets/anvil/fun/machines_b.gd).

const Part := preload("res://planet/planets/anvil/fun/machines_b.gd")
const Rig := preload("res://planet/planets/anvil/fun/machines_b_rig.gd")
const SITES: Array[int] = [17, 16, 18, 14, 15, 9, 19, 7, 8]


func test_every_machine_has_its_show_its_tricks_and_its_words() -> void:
	assert_eq(Part.table().size(), SITES.size())
	var rig: Rig = Rig.new()
	for i: int in SITES:
		var it: Dictionary = Part.row(i)
		assert_eq(tr(str(it.get("name", ""))), HubPlan.landmark_name("anvil", i), "the table's row is this base's landmark")
		assert_true(rig.has_method("_wake_%d" % i) and rig.has_method("_play_%d" % i), "site %d" % i)
		assert_eq((it["first"] as Array).size(), 2)
		for beat: Dictionary in it["first"]:
			assert_true(beat.has("lumi") or beat.has("juno"))
	rig.free()


func test_the_turntable_is_cut_out_of_the_roundhouse_whole() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	for stage: int in [2, 5]:
		var b: KitMesh.Builder = KitMesh.Builder.new(1812, AnvilKit.FOUNDRY, AnvilKit.kit_state(stage))
		AnvilHubs.turntable_roundhouse(b, Rig.PIT, PI * 0.5, 8, 11.5, 22.5, true, 8.6)
		AnvilHubs.shunter(b, Transform3D(Basis(Vector3.UP, Rig.DECK_YAW), Rig.PIT) * KitMesh.xf(Vector3(0.5, 1.02, 0)))
		var mesh: ArrayMesh = b.commit()
		var turning := AABB(Rig.PIT, Vector3.ZERO)
		var n: int = 0
		for s: int in mesh.get_surface_count():
			var a: Array = mesh.surface_get_arrays(s)
			var parts: Array[PackedInt32Array] = Rig._cut(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX])
			assert_eq(parts[0].size() + parts[1].size(), (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size())
			for i: int in parts[1]:
				turning = turning.expand((a[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i])
			for i: int in parts[0]:
				var p: Vector3 = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i]
				if p.y > 0.4 and Vector2(p.x, p.z - Rig.PIT.z).length() < Rig.PIT_R - 0.1:
					n += 1
		assert_eq(n, 0, "nothing of the deck or its engine stays behind")
		assert_gt(turning.size.y, 5.0, "the engine goes with it")
		assert_lt(turning.size.x, Rig.PIT_R * 2.0 + 0.01, "nothing of the house does")


func test_what_is_kept_reads_back_after_a_load() -> void:
	var before: Variant = GameState.flags.get(AnvilFun.FLAG)
	GameState.flags.erase(AnvilFun.FLAG)
	assert_eq(int(Part.kept(17).get("n", 0)), 0, "an old save has none of it")
	Part.kept(17)["n"] = 4
	Part.kept(17)["turn"] = 1.5
	GameState.flags[AnvilFun.FLAG] = JSON.parse_string(JSON.stringify(GameState.flags[AnvilFun.FLAG]))
	assert_eq(int(Part.kept(17)["n"]), 4)
	assert_almost_eq(float(Part.kept(17)["turn"]), 1.5, 0.001)
	if before == null:
		GameState.flags.erase(AnvilFun.FLAG)
	else:
		GameState.flags[AnvilFun.FLAG] = before

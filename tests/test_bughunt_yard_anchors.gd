extends GutTest
## Rime's home base with the telescope, the nursery or the radio built: when the base's anchors moved
## clear of its buildings, the yard met the stand-in it had already taken away, stopped with a script
## error, and left the machines and the lean-to where they were while E went to the new places.


func test_the_yard_follows_its_anchors_after_a_stand_in_has_gone() -> void:
	var p := SitePrefab.new()
	add_child_autofree(p)
	var y := YardSite.new()
	y.prefab = p
	p.add_child(y)
	for nm: String in ["telescope", "generator", "bench"]:
		p.set_anchor(nm, Vector3(1, 0, 1))
	y._telescope = y._slot("telescope")
	var generator: Node3D = y._slot("generator")
	y._shack = Node3D.new()
	y.add_child(y._shack)
	y._telescope.free()  # the real one stands (_yield_to_real_systems)
	p.anchor("generator").position = Vector3(6, 0, -4)
	p.anchor("bench").position = Vector3(-7, 0, 3)
	y._on_anchors_moved(PackedStringArray(["generator", "bench"]))
	assert_eq(generator.position, Vector3(6, 0, -4), "the generator")
	assert_eq(y._shack.position, Vector3(-7, 0, 3.65), "the lean-to over the bench")

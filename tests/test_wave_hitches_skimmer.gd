extends GutTest
## Every Skimmer of a look wears the same meshes: only the first one out of the Bot Bay has to make them.

const LOOKS: Array[String] = ["salvage", "restored", "modern", "hover"]


func _built(look: String) -> RobotVisual:
	var v: RobotVisual = add_child_autofree(RobotVisual.new())
	v.build("skimmer", look)
	return v


## The parts whose mesh the game made (a plain box or cylinder costs nothing to make).
func _made(v: RobotVisual) -> Array:
	return v._body.find_children("*", "MeshInstance3D", true, false).filter(func(n: Node) -> bool: return (n as MeshInstance3D).mesh is ArrayMesh)


func test_the_second_skimmer_of_a_look_makes_no_mesh() -> void:
	for look: String in LOOKS:
		var first: Array = _made(_built(look))
		var second: Array = _made(_built(look))
		assert_gt(first.size(), 8, "%s: hull, deck, basket, arm and net" % look)
		assert_eq(second.size(), first.size(), look)
		var own: int = 0
		for i: int in mini(first.size(), second.size()):
			if (first[i] as MeshInstance3D).mesh != (second[i] as MeshInstance3D).mesh:
				own += 1
		assert_eq(own, 0, "%s: parts with a mesh of their own" % look)


## The salvaged net hangs on an oval hoop, the others on a round one.
func test_the_looks_keep_their_own_meshes() -> void:
	var deep: Dictionary = {}
	for look: String in ["restored", "salvage", "modern", "salvage"]:
		var hoop: Node3D = (_built(look).get_meta("sk") as Dictionary)["hoop"]
		deep[look] = (hoop.get_child(0) as MeshInstance3D).mesh.get_aabb().size.z
	assert_lt(float(deep["salvage"]), float(deep["restored"]) - 0.01)
	assert_almost_eq(float(deep["modern"]), float(deep["restored"]), 0.001)

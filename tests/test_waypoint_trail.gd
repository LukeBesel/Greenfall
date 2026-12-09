extends GutTest
## The guide's trail arrows with Lumi standing right on the beam's spot (the walk at a far base's
## landmark, where the open spot is the landmark itself): the way along the ground is zero there,
## and every frame logged "The target vector can't be zero. at: looking_at" (story/waypoint.gd
## _update_trail).


func test_no_error_with_lumi_on_the_target() -> void:
	var lumi := Patch.new()
	add_child_autofree(lumi)
	lumi.global_position = Vector3(3.0, 0.0, -2.0)
	var w := Waypoint.new()
	w.world = Node.new()
	add_child_autofree(w)
	add_child_autofree(w.world)
	w._update_trail(lumi, lumi.global_position)  # straight under / on Lumi
	w._update_trail(lumi, lumi.global_position + Vector3.UP * 4.0)  # straight above him
	assert_engine_error_count(0, "no looking_at error with nothing to point along")
	var mm: MultiMesh = w._trail.multimesh
	for i: int in mm.instance_count:
		var b: Basis = mm.get_instance_transform(i).basis
		assert_true(b.x.is_finite() and b.y.is_finite() and b.z.is_finite(), "arrow %d has a usable basis" % i)

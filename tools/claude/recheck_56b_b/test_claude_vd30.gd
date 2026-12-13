extends GutTest
## VD30 (issue #98, QA by Claude): where BotFabricator._place_model puts the Fabricator at the start
## yard. It places a FabricatorModel at depot.transform * BotFabricator.MODEL_OFFSET; the start
## yard's depot anchor moved beside the workbench ([v1yard]), so that spot lands 0.5 m from the
## bench and the model's solid (FabricatorModel._ready: box 4.4 x 2.8 x 3.2 at local (0, 1.4, -0.3))
## covers the bench. These tests FAIL on c11b84d9 on purpose: they record the fault (measured in a
## real run with tools/claude/vd30_probe.gd, docs/qa/claude/vd30.md). No game code is changed.

const BOX := Vector3(4.4, 2.8, 3.2)  # FabricatorModel._ready, YardArt.solid(...)
const BOX_AT := Vector3(0.0, 1.4, -0.3)


func _xf(nm: String) -> Transform3D:
	var a: Array = VerdanceSite.START_YARD_ANCHORS.get(nm, [Vector3.ZERO, 0.0])
	return Transform3D(Basis(Vector3.UP, float(a[1])), a[0])


func _bench() -> Vector3:
	# The start yard keeps the hub's bench anchor (VerdanceSite.anchors(): not overridden).
	return Vector3(-8.0, 0.0, 7.5)


func _fab_xf() -> Transform3D:
	return _xf("depot") * Transform3D(Basis(), BotFabricator.MODEL_OFFSET)


func test_fabricator_spot_is_clear_of_the_workbench() -> void:
	var at: Vector3 = _fab_xf().origin
	var d: float = Vector2(at.x - _bench().x, at.z - _bench().z).length()
	assert_gt(d, 3.0, "the Fabricator model stands %.2f m from the workbench point (at %s)" % [d, str(at)])


func test_workbench_point_outside_the_fabricator_solid() -> void:
	var local: Vector3 = (_fab_xf() * Transform3D(Basis(), BOX_AT)).affine_inverse() * (_bench() + Vector3(0, 1.0, 0))
	var inside: bool = absf(local.x) < BOX.x * 0.5 and absf(local.y) < BOX.y * 0.5 and absf(local.z) < BOX.z * 0.5
	assert_false(inside, "the workbench point is inside the Fabricator's solid box (box-local %s)" % str(local))


func test_one_fabricator_spot_at_the_start_yard() -> void:
	# YardSite also shows a FabricatorModel on the yard's own "fabricator" anchor when one is built.
	var yard_spot: Vector3 = _xf("fabricator").origin
	var logic_spot: Vector3 = _fab_xf().origin
	assert_lt(yard_spot.distance_to(logic_spot), 0.5, "two Fabricator spots: yard anchor %s, BotFabricator._place_model %s" % [str(yard_spot), str(logic_spot)])

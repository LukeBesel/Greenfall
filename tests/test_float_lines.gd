extends GutTest
## Two floating sentences may not print on one spot.


func after_each() -> void:
	for l: Label3D in Vfx._texts:
		l.visible = false


func _lines() -> Array:
	return Vfx._texts.filter(func(l: Label3D) -> bool: return l.visible)


func test_two_sentences_over_lumi_do_not_print_on_each_other() -> void:
	for l: Label3D in Vfx._texts:
		l.visible = false
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.global_position = Vector3(0, 1003, 8)
	cam.make_current()
	await wait_physics_frames(1)
	Vfx.float_text(Vector3(0, 1002.0, 0), "Your chest is full. Press [Right-click or C] to make a bale.", Color.WHITE, 0.55, 0.6)
	Vfx.float_text(Vector3(0, 1001.9, 0), "Nothing here fits. Press [Right-click or C] to make a bale.", Color.WHITE, 0.4, 0.8)
	var up := _lines()
	assert_eq(up.size(), 2)
	for l: Label3D in up:
		assert_true(l.fixed_size, "both are whole sentences")
	var a: Vector2 = up[0].get_meta("line_at")
	var b: Vector2 = up[1].get_meta("line_at")
	assert_gt(absf(a.y - b.y), Vfx.LINE_EM * Settings.text_factor() + Vfx.LINE_RISE, "a line apart, also once the first has risen")

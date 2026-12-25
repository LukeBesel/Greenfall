extends GutTest
## The giant potato of the towns ("Best in Show"): brown, and the ribbon comes when Lumi pats it.


func test_the_ribbon_waits_for_lumi() -> void:
	var n: Node3D = EggProps.build("potato")
	add_child_autofree(n)
	var ribbon: Node3D = n.get_node("Anim/Ribbon")
	assert_false(ribbon.visible, "nobody judged it yet")
	EasterEggs._show_found_state(n, "potato")
	assert_true(ribbon.visible, "found: it keeps its first place, also after loading")


## Colours written as seen on screen need paint(): through vc() red came out pink and brown cream.
func test_colours_come_out_as_written() -> void:
	assert_true(EggProps.paint().vertex_color_is_srgb, "written as seen")
	assert_false(EggProps.vc().vertex_color_is_srgb, "light values, for callers that convert them")
	assert_ne(EggProps.paint(), EggProps.vc(), "two materials")
	for kind: String in ["potato", "gnome"]:
		var n: Node3D = EggProps.build(kind)
		add_child_autofree(n)
		var painted := 0
		for m: Node in n.find_children("*", "MeshInstance3D", true, false):
			var mat := (m as MeshInstance3D).material_override as StandardMaterial3D
			if mat and mat.vertex_color_use_as_albedo:
				painted += 1
				assert_true(mat.vertex_color_is_srgb, "%s: %s" % [kind, m.name])
		assert_gt(painted, 0, kind)

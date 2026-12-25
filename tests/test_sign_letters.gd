extends GutTest
## Letters on signs in the world have mipmaps, so a small line does not break up into bits a few steps
## off. The screens keep the sharp faces.


func test_sign_faces_have_mipmaps_and_the_screens_do_not() -> void:
	for weight: String in ["medium", "bold"]:
		var sign_font := (UITheme.sign_face(weight) as FontVariation).base_font as FontFile
		var ui_font := (UITheme.face(weight) as FontVariation).base_font as FontFile
		assert_true(sign_font.generate_mipmaps, weight)
		assert_false(ui_font.generate_mipmaps, "%s on the screens stays sharp" % weight)
		assert_eq(sign_font.fallbacks.size(), ui_font.fallbacks.size(), "%s: the same fallbacks for other scripts" % weight)
		assert_eq(UITheme.sign_face(weight).get_string_size("OLD TOWN", HORIZONTAL_ALIGNMENT_LEFT, -1, 96),
				UITheme.face(weight).get_string_size("OLD TOWN", HORIZONTAL_ALIGNMENT_LEFT, -1, 96), "%s: as wide as before" % weight)
	assert_same(UITheme.sign_face("bold", 2), UITheme.sign_face("bold", 2), "made once")

extends GutTest
## The Codex shows a thing's own picture where there is one (ui/codex_screen.gd art_view).


func test_a_picture_is_four_by_three_and_dark_until_found() -> void:
	var tex := GradientTexture2D.new()
	for got: bool in [true, false]:
		var v := CodexScreen.art_view("animals:fox", got, tex)
		add_child_autofree(v)
		v.size = Vector2(320, 0)
		await wait_physics_frames(2)
		assert_almost_eq(v.size.y, 240.0, 1.0, "4:3")
		var pic := v.get_child(0) as TextureRect
		assert_eq(pic.modulate == Color.WHITE, got, "in colour only once found")


func test_no_picture_leaves_the_icon() -> void:
	assert_null(CodexScreen.art_view("animals:no_such_thing", true))
	assert_null(CodexScreen.art_view("", true))

extends Button
## Hand-sized marks from the cabinet's four nameplates. Only the lit eyes on
## Lumi use cyan. Unavailable jobs carry the same padlock as the build list.


func _init(id: String, title: String, available: bool) -> void:
	set_meta("who", id)
	text = title
	disabled = not available
	focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(96, 42)
	add_theme_font_override("font", Inst.strong())
	add_theme_font_size_override("font_size", 16)
	add_theme_color_override("font_disabled_color", Inst.MUTED)
	add_theme_constant_override("outline_size", 0)
	mark_selected(false)


func mark_selected(on: bool) -> void:
	Inst.tab(self, on)
	add_theme_stylebox_override("disabled", Inst.box(Inst.GRAPHITE, Inst.LINE, 1, 6))
	add_theme_stylebox_override("pressed", get_theme_stylebox("hover"))
	for state: String in ["normal", "hover", "disabled"]:
		var plate := get_theme_stylebox(state) as StyleBoxFlat
		plate.content_margin_left = 34
		plate.content_margin_right = 6
		plate.content_margin_top = 4
		plate.content_margin_bottom = 4
	queue_redraw()


func _draw() -> void:
	var w := get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size("font_size")).x
	var c := Vector2(roundf((size.x - w) * 0.5) - 6, roundf(size.y * 0.5))
	if disabled:
		HudIcons.draw(self, "lock", c, 8, Inst.MUTED)
		return
	draw_set_transform(c)
	match str(get_meta("who")):
		"cats":
			draw_circle(Vector2(0, 3), 5, Inst.CREAM)
			for x in [-6, 0, 6]:
				draw_circle(Vector2(x, -6 if x == 0 else -3), 2.4, Inst.CREAM)
		"target:lumi":
			draw_line(Vector2(5, -6), Vector2(7, -11), Inst.CREAM, 1.6, true)
			draw_circle(Vector2(7, -11), 2, Inst.RED, true, -1, true)
			draw_rect(Rect2(-9, -6, 18, 13), Inst.SHELL)
			draw_rect(Rect2(-8, -4, 16, 9), Inst.INK)
			for x: int in [-4, 4]:
				draw_arc(Vector2(x, 1), 2, PI, TAU, 8, Color("#56e7f2"), 1.6, true)
				draw_rect(Rect2(x * 2.5 - 1, -2, 2, 6), Inst.ORANGE)
		"target:glim":
			for side: int in [-1, 1]:
				draw_circle(Vector2(side * 8, -3), 3.5, Inst.SHELL, true, -1, true)
			draw_circle(Vector2.ZERO, 8.0, Inst.ORANGE, true, -1, true)
			draw_circle(Vector2.ZERO, 5.0, Inst.INK, true, -1, true)
			draw_circle(Vector2.ZERO, 3.0, Inst.AMBER, true, -1, true)
		"rocket":
			draw_colored_polygon(PackedVector2Array([Vector2(-9, 0), Vector2(1, -5), Vector2(5, -1), Vector2(0, 9)]), Inst.ORANGE)
			draw_line(Vector2(-3, 3), Vector2(6, -6), Inst.SHELL, 7, true)
			draw_circle(Vector2(6, -6), 3.5, Inst.SHELL, true, -1, true)
			draw_circle(Vector2(4, -4), 2.0, Inst.GRAPHITE, true, -1, true)
			draw_line(Vector2(-6, 6), Vector2(-10, 10), Inst.AMBER, 2.5, true)
		_:
			draw_rect(Rect2(-7, -8, 14, 12), Inst.AMBER)
			draw_rect(Rect2(-6, -6, 12, 7), Inst.INK)
			draw_rect(Rect2(-10, 3, 20, 3), Inst.ORANGE)
			for x: int in [-1, 1]:
				draw_rect(Rect2(x * 3 - 1, -4, 2, 3), Inst.AMBER)
				draw_rect(Rect2(x * 7 - 3, 6, 6, 4), Inst.SHELL)

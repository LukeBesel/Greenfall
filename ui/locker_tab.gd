extends Button
## Labels only. Dim tabs are locked.

const WIDTH: float = 92.0


func _init(id: String, title: String, available: bool) -> void:
	set_meta("who", id)
	text = title
	disabled = not available
	focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(WIDTH, 34)
	add_theme_font_override("font", Inst.strong())
	add_theme_font_size_override("font_size", 16)
	add_theme_color_override("font_disabled_color", Inst.MUTED)
	add_theme_constant_override("outline_size", 0)
	mark_selected(false)


func mark_selected(on: bool) -> void:
	Inst.tab(self, on)
	add_theme_stylebox_override("disabled", Inst.box(Color("08141eb8"), Inst.LINE, 1, 6))
	add_theme_stylebox_override("pressed", get_theme_stylebox("hover"))
	for state: String in ["normal", "hover", "disabled"]:
		var plate := get_theme_stylebox(state) as StyleBoxFlat
		plate.content_margin_left = 6
		plate.content_margin_right = 6
		plate.content_margin_top = 4
		plate.content_margin_bottom = 4
	queue_redraw()

extends Button
## Thin line emblems echo the compass markers.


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
	add_theme_stylebox_override("disabled", Inst.box(Color("08141e"), Inst.LINE, 1, 6))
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
	var cyan := HoloFrame.EDGE
	var white := Color("e9fcff")
	match str(get_meta("who")):
		"target:lumi":
			draw_polyline(PackedVector2Array([Vector2(-10,-5),Vector2(0,-10),Vector2(10,-5),Vector2(7,4),Vector2(0,10),Vector2(-7,4),Vector2(-10,-5)]),cyan,1.5,true)
			draw_polyline(PackedVector2Array([Vector2(-3,-5),Vector2(-3,3),Vector2(4,3)]),white,2,true)
		"target:glim":
			draw_circle(Vector2.ZERO,7,cyan,false,1.6,true)
			draw_set_transform(c,-0.44,Vector2(1,0.32))
			draw_arc(Vector2.ZERO,12,-0.55,PI+0.55,32,white,2,true)
		"rocket":
			draw_polyline(PackedVector2Array([Vector2(0,-10),Vector2(8,8),Vector2(0,4),Vector2(-8,8),Vector2(0,-10)]),cyan,1.7,true)
			draw_line(Vector2(0,-3),Vector2(0,2),white,1.6,true)
		"cats":
			draw_circle(Vector2(0,4),4.7,cyan,false,1.7,true)
			for x in [-8,-3,3,8]:
				draw_circle(Vector2(x,-7 if abs(x)==3 else -3),1.8,white,true,-1,true)
		_:
			for y in [-4,0,4]:
				draw_polyline(PackedVector2Array([Vector2(-10,y-3),Vector2(0,y+2),Vector2(10,y-3)]),cyan if y else white,1.5,true)
	draw_set_transform(Vector2.ZERO)

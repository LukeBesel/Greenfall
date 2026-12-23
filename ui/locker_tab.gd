extends Button
## One tab of the Locker. A locked one carries a small lock and its tooltip says what opens it; it
## takes the focus, so a controller gets that tip too, but it never opens.

const WIDTH: float = 100.0
const LOCK_W: float = 24.0

var _locked := false


func _init(id: String, title: String, available: bool, why := "") -> void:
	set_meta("who", id)
	text = title
	_locked = not available
	disabled = _locked
	if _locked:
		tooltip_text = why if why != "" else TranslationServer.translate("Locked")
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	custom_minimum_size = Vector2(WIDTH, 38)
	add_theme_font_size_override("font_size", 16)
	add_theme_color_override("font_disabled_color", Inst.DIM)
	mark_selected(false)


func mark_selected(on: bool) -> void:
	Inst.tab(self, on)
	add_theme_stylebox_override("disabled", Inst.box(Color(Inst.GRAPHITE, 0.4), Color(Inst.ICE, 0.08), 1, 6))
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var plate := get_theme_stylebox(state) as StyleBoxFlat
		plate.content_margin_left = LOCK_W if _locked else 8.0
		plate.content_margin_right = 8
		plate.content_margin_top = 4
		plate.content_margin_bottom = 4


func _draw() -> void:
	if _locked:
		draw_set_transform(Vector2(14, size.y * 0.5), 0.0, Vector2.ONE * 0.75)
		HoloFrame.draw_lock(self, Vector2.ZERO)

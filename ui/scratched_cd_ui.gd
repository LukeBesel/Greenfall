class_name ScratchedCdUI
extends CanvasLayer
## A single disc can go straight into the player or into the case for later.
## The director announces the actual listen. Subtitles display the two toasts.

const Sleeve := preload("res://ui/record_sleeve.gd")
const ICE := Color("82edff")
const AMBER := Color("ffbb60")
const TEXT := Color("eff9ff")
const SOFT := Color("aec4d1")
const W := 676.0
const H := 408.0

var world: Node
var _root: Control
var _scrim: ColorRect
var _ask: Control
var _disc: ColorRect
var _title: Label
var _credit: Label
var _bio: Label
var _case_hint: Label
var _ask_text: Label
var _ask_hint: Label
var _keep: Button
var _play: Button
var _leave: Button
var _ask_id: String = ""
var _vignette: TextureRect
var _vig: float = 0.0


func _ready() -> void:
	name = "ScratchedCdUI"
	layer = 33
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UITheme.get_theme()
	add_child(_root)
	_build_vignette()
	_build_ask()
	var d: Node = Tunes.director()
	set_process(d != null and str(d.get("scratch")) != "")
	if d:
		d.connect("scratch_started", _on_started)
		d.connect("scratch_finished", _on_finished)


func _exit_tree() -> void:
	var d: Node = Tunes.director()
	if d:
		if d.is_connected("scratch_started", _on_started):
			d.disconnect("scratch_started", _on_started)
		if d.is_connected("scratch_finished", _on_finished):
			d.disconnect("scratch_finished", _on_finished)


func _build_vignette() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0.01, 0.015, 0.03, 1.0))
	g.set_offset(0, 0.55)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.05, 1.05)
	tex.width = 256
	tex.height = 256
	_vignette = TextureRect.new()
	_vignette.texture = tex
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	_root.add_child(_vignette)


func _build_ask() -> void:
	_scrim = ColorRect.new()
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.color = Color(0.014, 0.042, 0.065, 0.6)
	_scrim.hide()
	_root.add_child(_scrim)
	_ask = Control.new()
	_ask.size = Vector2(W, H)
	_ask.hide()
	_root.add_child(_ask)
	_ask.draw.connect(_chassis)
	_root.resized.connect(_fit)
	_fit()
	var title := _line(Rect2(66, 8, 280, 40), 20, TEXT, "bold")
	title.text = tr("SCRATCHED CD")
	_case_hint = _line(Rect2(344, 10, 188, 36), 14, SOFT, "medium", 2)
	_case_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var left := _line(Rect2(546, 12, 106, 32), 15, AMBER, "bold")
	left.text = tr("1 PLAY")
	left.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_disc = Sleeve.optical("", true)
	_ask.add_child(_disc)
	_disc.position = Vector2(36, 82)
	_disc.size = Vector2(160, 160)
	_title = _line(Rect2(236, 70, 416, 34), 24, TEXT, "semibold")
	_credit = _line(Rect2(236, 106, 416, 42), 16, ICE, "semibold", 2)
	_credit.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_bio = _line(Rect2(236, 149, 416, 100), 15, SOFT, "regular", 5)
	_bio.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_bio.mouse_filter = Control.MOUSE_FILTER_PASS
	_ask_text = _line(Rect2(24, 270, 628, 28), 18, AMBER, "semibold")
	_ask_hint = _line(Rect2(24, 299, 628, 36), 15, ICE, "medium", 2)
	_ask_hint.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_play = _button(24, tr("Play now"), AMBER, "play")
	_keep = _button(346, tr("Keep for later"), ICE, "keep")
	_leave = _button(346, tr("Leave it"), ICE, "leave")


func _fit() -> void:
	var k := clampf(minf((_root.size.x - 28.0) / W, (_root.size.y - 22.0) / H), 0.1, 1.0)
	_ask.scale = Vector2.ONE * k
	_ask.position = ((_root.size - _ask.size * k) * 0.5).round()


func _chassis() -> void:
	var points := PackedVector2Array([Vector2(20, 0), Vector2(W, 0), Vector2(W, H - 20),
		Vector2(W - 20, H), Vector2(0, H), Vector2(0, 20)])
	_ask.draw_colored_polygon(points, Color("07151f"))
	points.append(points[0])
	_ask.draw_polyline(points, Color("407083"), 1.5, true)
	_ask.draw_polyline(PackedVector2Array([Vector2(0, 58), Vector2(0, 20), Vector2(20, 0), Vector2(148, 0)]), ICE, 3.0, true)
	_ask.draw_polyline(PackedVector2Array([Vector2(W - 84, H), Vector2(W - 20, H), Vector2(W, H - 20), Vector2(W, H - 42)]), AMBER, 2.0, true)
	for y: float in [56.0, 265.0]:
		_ask.draw_line(Vector2(13, y), Vector2(W - 13, y), Color("294959"))
	for i: int in 7:
		var x := 23 + i * 5
		var h: float = [4, 9, 12, 7, 10, 5, 3][i]
		_ask.draw_line(Vector2(x, 28 - h), Vector2(x, 28 + h), ICE if i < 5 else AMBER, 3.0, true)
	_ask.draw_style_box(UITheme.box(Color("352b24"), Color(AMBER, 0.55), 1, 4, 0), Rect2(546, 12, 106, 32))
	_ask.draw_rect(Rect2(16, 65, 200, 192), Color("0b1d2a"))
	var hub := _disc.position + _disc.size * 0.5
	_ask.draw_circle(hub, 85.0, Color("030c11"))
	for i: int in 56:
		var radial := Vector2.RIGHT.rotated(TAU * i / 56.0)
		var accent := i % 7 == 0
		_ask.draw_line(hub + radial * 86.0, hub + radial * (93.0 if accent else 89.0),
			AMBER if accent else Color("3a6778"), 1.5, true)


func _line(rect: Rect2, px: int, ink: Color, weight: String, lines: int = 1) -> Label:
	var label := Inst.text("", px, ink, UITheme.face(weight))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if lines > 1:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_constant_override("line_spacing", 0)
		label.max_lines_visible = lines
	_ask.add_child(label)
	label.position = rect.position
	label.size = rect.size
	return label


func _button(x: float, text: String, tint: Color, answer: String) -> Button:
	var b := Button.new()
	b.text = text
	b.clip_text = true
	b.add_theme_font_override("font", UITheme.face("semibold"))
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", tint)
	b.add_theme_color_override("font_focus_color", TEXT)
	b.add_theme_color_override("font_hover_color", TEXT)
	b.add_theme_stylebox_override("normal", UITheme.box(Color(tint, 0.13), Color(tint, 0.55), 1, 4, 3))
	b.add_theme_stylebox_override("hover", UITheme.box(Color(tint, 0.22), tint, 1, 4, 3))
	b.add_theme_stylebox_override("pressed", UITheme.box(Color(tint, 0.31), tint, 1, 4, 3))
	b.add_theme_stylebox_override("focus", UITheme.box(Color.TRANSPARENT, tint, 2, 4, 0))
	b.add_theme_stylebox_override("disabled", UITheme.box(Color("11202a"), Color("263d4a"), 1, 4, 3))
	b.pressed.connect(func() -> void:
		Audio.play("click", 1.0, -6.0)
		_answer(answer))
	_ask.add_child(b)
	b.position = Vector2(x, 341)
	b.size = Vector2(306, 44)
	return b


static func ask_text(id: String) -> String:
	return TranslationServer.translate("%s by %s: it will only play once, then break. Play now?") % [
		TranslationServer.translate(Tunes.title(id)), TranslationServer.translate(Tunes.artist_name(id))]


static func hint_text(id: String) -> String:
	return TranslationServer.translate("Find the intact CD on %s to keep it.") % Tunes.planet_name(Tunes.where_found(id))


## The pickup choice. The game waits while it is open.
func ask(id: String) -> void:
	if _ask_id != "":
		return
	_ask_id = id
	var artist := Tunes.artist(str(Tunes.song(id).get("artist", "")))
	var bio := str(artist.get("bio", ""))
	_title.text = tr(Tunes.title(id))
	_credit.text = Tunes.credit(id)
	_bio.text = tr(bio) if bio != "" else ""
	_bio.tooltip_text = _bio.text
	_bio.add_theme_font_size_override("font_size", 14 if _bio.text.length() > 190 else 15)
	(_disc.material as ShaderMaterial).set_shader_parameter("label_ink", Sleeve.tone(id))
	var full := Tunes.case_full()
	var d := Tunes.director()
	var busy := d != null and bool(d.call("scratch_busy"))
	_case_hint.text = tr("Your CD case is full (%d).") % Tunes.case_size() if full else ""
	_ask_text.text = tr("Juno: I can play this just once. Listen now?") if Tunes.glim_built() and not busy and not Tunes.scratch_muted() else tr("A scratched CD breaks after one play.")
	_ask_hint.text = tr("Leave it here and come back later.") if full else hint_text(id)
	_play.accessibility_description = ask_text(id)
	_play.disabled = Tunes.scratch_muted() or busy
	if Tunes.scratch_muted():
		_ask_hint.text = tr("Turn up the volume to play this CD.")
	elif busy:
		_ask_hint.text = tr("Wait for the current disc to finish.")
	_keep.text = tr("Keep for later") + "     %d / %d" % [Tunes.held().size(), Tunes.case_size()]
	_keep.disabled = full
	_keep.visible = not full
	_leave.visible = full
	_scrim.show()
	_ask.show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	EventBus.ui_modal_changed.emit(true)
	# A button already down when he walks over the disc must not spend it.
	_focus_choice.call_deferred(_leave if full else _keep)


func _focus_choice(b: Button) -> void:
	if _ask.is_visible_in_tree() and b.is_visible_in_tree():
		b.grab_focus()


func _answer(what: String) -> void:
	var id: String = _ask_id
	if id == "":
		return
	_ask_id = ""
	_ask.hide()
	_scrim.hide()
	get_tree().paused = false
	EventBus.ui_modal_changed.emit(false)
	if world and world.has_method("_on_modal_closed"):
		world._on_modal_closed()
	match what:
		"play":
			var kept := Tunes.hold(id)
			if not Tunes.play_scratched(id, not kept):
				EventBus.toast.emit(tr("Kept in your CD case. Play it at the CD player.") if kept else tr("You leave the scratched CD where it lay."), "info")
		"keep":
			if Tunes.hold(id):
				EventBus.toast.emit(tr("Kept in your CD case (%d / %d). Play it at the CD player.") % [Tunes.held().size(), Tunes.case_size()], "info")
		_:
			EventBus.toast.emit(tr("You leave the scratched CD where it lay."), "info")


func _unhandled_input(event: InputEvent) -> void:
	if _ask.visible and Settings.just_pressed(event, "ui_cancel"):
		_answer("leave" if Tunes.case_full() else "keep")
		get_viewport().set_input_as_handled()


## [onboard2] Coordinator: the "NOW PLAYING · LAST PLAY" card folds into the one message line
## (ui/subtitles.gd): the title, then the hint, one at a time. The vignette stays (no text).
func _on_started(id: String) -> void:
	set_process(true)
	EventBus.toast.emit(tr("Last play: %s, by %s.") % [tr(Tunes.title(id)), tr(Tunes.artist_name(id))], "info")


func _on_finished(id: String) -> void:
	Audio.play("crunch", 1.9, -10.0)
	Audio.play("clink", 0.8, -8.0)
	EventBus.toast.emit(tr("The scratched CD cracks and falls apart. %s") % hint_text(id), "info")


func _process(delta: float) -> void:
	var playing: bool = Tunes.director() != null and str(Tunes.director().get("scratch")) != ""
	_vig = move_toward(_vig, 0.42 if playing else 0.0, delta / 2.0)
	_vignette.modulate.a = _vig
	if not playing and _vig <= 0.0:
		set_process(false)

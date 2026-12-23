class_name ToBeContinued
extends CanvasLayer
## [end] The end card of the planet the game ends on (owner, 8 Dec: one planet). After the finale
## (story/bloom_finale.gd: the Cradle comes home) a short full-screen card: the pad under the two
## suns, a title ("Verdance is home again") and one line that Lumi can stay and keep cleaning.
## Any press closes it; then free play. Once per save (flags.end_seen_<planet id>; the older
## "to be continued" card's flag, tbc_seen_<id>, is not read: such a save gets the ending once).
## All text is data: data/homeward.json closed.card {title, line, hint}.
## [ending] With the next planet open the same card is the way on instead: open_next(k) shows planet k
## itself, what it is for and two buttons, stay here or look at the star map (`answered`).
## The closed card is shown by HomewardDirector (systems/homeward_director.gd, maybe_show_tbc); dev: --open=tbc.

signal closed
signal opened  # [v9c]
signal answered(to_map: bool)  # [ending] open_next: true for the star map

# l10n:begin
const NEXT_TITLE := "Next: {planet}"
const NEXT_LINE := "Verdance will still be here. Stay as long as you like, and come back any time."
const STAY := "Keep playing"
const MAP := "Look at the star map"
# l10n:end

var is_open: bool = false
var _root: Control
var _title: Label
var _line: Label
var _hint: PromptLabel
var _t: float = 0.0
var _next: int = -1  # [ending] the planet open_next shows
var _foot: VBoxContainer
var _art: Control


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.name = "TbcRoot"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)
	var art := _Art.new()
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(art)
	_art = art
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 30)
	_root.add_child(margin)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	margin.add_child(vb)
	# [g7] The title stands on a plate like every screen's name (ui/inst.gd); cream, not amber
	# (amber is the one action).
	_title = Inst.text("", 30, Inst.CREAM, Inst.stencil())
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size.x = 420
	vb.add_child(_plate(_title, 18))
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(spacer)
	_line = Inst.text("", 18, Inst.CREAM)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.custom_minimum_size.x = 520
	_hint = PromptLabel.new("", 15, Color(1, 1, 1, 0.75))
	_hint.align_center = true
	var foot := VBoxContainer.new()
	foot.add_theme_constant_override("separation", 6)
	foot.add_child(_line)
	foot.add_child(_hint)
	_foot = foot
	vb.add_child(_plate(foot, 16))
	_root.visible = false


## A centred plate round `c` (the screens' panel).
func _plate(c: Control, pad: int) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Inst.panel(pad))
	pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pc.add_child(c)
	return pc


## The card's text for planet k, from data (pure; tests use it).
static func texts() -> Dictionary:
	var c: Dictionary = Homeward.closed_cfg().get("card", {})
	return {
		"title": TranslationServer.translate(str(c.get("title", ""))),
		"line": TranslationServer.translate(str(c.get("line", ""))),
		"hint": str(c.get("hint", "{interact}  continue")),
	}


static func seen_flag() -> String:
	return "end_seen_%s" % str(Homeward.planet_def(Homeward.current_planet()).get("id", ""))


func open_card() -> void:
	if is_open:
		return
	var t: Dictionary = texts()
	_title.text = str(t["title"]).to_upper()
	_line.text = str(t["line"])
	_hint.set_template(TranslationServer.translate(str(t["hint"])))
	is_open = true
	_t = 0.0
	GameState.flags[seen_flag()] = true
	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.8)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	EventBus.ui_modal_changed.emit(true)
	Audio.music_sting("first_sprout")
	opened.emit()
	print("[home] end card")


## [ending] The way on after a planet's ending: the next planet turning in the light of its two
## suns, what it is good for, and the choice. The caller stops the game and gives it back.
func open_next(k: int) -> void:
	if is_open:
		return
	_next = k
	_t = 0.0
	is_open = true
	_art.visible = false
	var view := SubViewportContainer.new()
	view.stretch = true
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(view)
	_root.move_child(view, 0)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	view.add_child(vp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.25, 7.4)
	cam.fov = 34.0
	vp.add_child(cam)
	var env := Environment.new()  # a solid sky: the ring needs something behind it to show through the air
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.011, 0.018)
	cam.environment = env
	cam.current = true
	var globe := PlanetGlobe.new()
	globe.radius = 1.0
	globe.position = Vector3(0, 0.25, 0)
	globe.spin_scale = 0.0 if Settings.reduced_motion else 1.0
	vp.add_child(globe)
	globe.setup(str(Homeward.planet_def(k).get("id", "")), Homeward.stored_pct(k))
	_title.text = tr(NEXT_TITLE).format({"planet": Homeward.planet_name(k)}).to_upper()
	_line.text = "%s\n%s" % [StoryArc.reason(k), tr(NEXT_LINE)]
	_line.custom_minimum_size.x = 640
	_hint.visible = false
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	_foot.add_child(row)
	for to_map: bool in [false, true]:
		var b := Button.new()
		b.text = tr(MAP) if to_map else tr(STAY)
		b.custom_minimum_size = Vector2(230, 46)
		b.add_theme_font_size_override("font_size", 18)
		if to_map:
			Inst.secondary(b)
		else:
			Inst.primary(b)
		b.pressed.connect(_answer.bind(to_map))
		row.add_child(b)
		if not to_map:
			b.grab_focus.call_deferred()
	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.8)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	print("[home] next planet card: %s" % str(Homeward.planet_def(k).get("id", "")))


func _answer(to_map: bool) -> void:
	if not is_open or _t < 0.5:
		return
	is_open = false
	_root.visible = false
	answered.emit(to_map)


func close_card() -> void:
	if not is_open:
		return
	if _next >= 0:
		_answer(false)
		return
	is_open = false
	_root.visible = false
	get_tree().paused = false
	EventBus.ui_modal_changed.emit(false)
	closed.emit()


func _process(delta: float) -> void:
	if is_open:
		_t += delta
		if DevHooks.has("autoplay") and _t > 3.0:  # the bot reads it and goes on, as a player would
			close_card()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if _next >= 0:  # [ending] the buttons take Enter / A and clicks; Esc / B stays; nothing else gets through
		if Settings.just_pressed(event, "ui_cancel") or Settings.just_pressed(event, "pause"):
			_answer(false)
		get_viewport().set_input_as_handled()
		return
	var back: bool = Settings.just_pressed(event, "ui_cancel") or Settings.just_pressed(event, "pause")  # B / Esc: at once
	var press: bool = _t >= 1.2 and (Settings.just_pressed(event, "interact") or Settings.just_pressed(event, "ui_accept") \
		or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed))  # a moment to read before a held key closes it
	if back or press:
		close_card()
		get_viewport().set_input_as_handled()


## [g7] The picture: a stored still of the real town at low sun with the Cradle at rest over it
## (the ending film's "home" shot, rendered once: ui/pictures/ending_home.png). It was a drawn
## scene of pastel hills, a flat sun and a vector ship: another game's art (art review 3). The
## card shows in live play for an old save, so it cannot hold the film's own last frame.
class _Art extends Control:
	const STILL: String = "res://ui/pictures/ending_home.png"
	var _tex: Texture2D

	func _ready() -> void:
		_tex = load(STILL) as Texture2D if ResourceLoader.exists(STILL) else null
		resized.connect(queue_redraw)

	func _draw() -> void:
		var s: Vector2 = size
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.06, 0.062, 0.068))
		if _tex == null:
			return
		var ts: Vector2 = _tex.get_size()
		var k: float = maxf(s.x / ts.x, s.y / ts.y)  # cover the screen, keep the picture's shape
		var d: Vector2 = ts * k
		draw_texture_rect(_tex, Rect2((s - d) * 0.5, d), false)

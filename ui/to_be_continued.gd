class_name ToBeContinued
extends CanvasLayer
## [end] The end card of the planet the game ends on (owner, 8 Dec: one planet). After the finale
## (story/bloom_finale.gd: the Cradle comes home) a short full-screen card: the pad under the two
## suns, a title ("Verdance is home again") and one line that Lumi can stay and keep cleaning.
## Any press closes it; then free play. Once per save (flags.end_seen_<planet id>; the older
## "to be continued" card's flag, tbc_seen_<id>, is not read: such a save gets the ending once).
## All text is data: data/homeward.json closed.card {title, line, hint}.
## Shown by HomewardDirector (systems/homeward_director.gd, maybe_show_tbc); dev: --open=tbc.

signal closed
signal opened  # [v9c]

var is_open: bool = false
var _root: Control
var _title: Label
var _line: Label
var _hint: PromptLabel
var _t: float = 0.0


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


func close_card() -> void:
	if not is_open:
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
	var back: bool = event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")  # B / Esc: at once
	var press: bool = _t >= 1.2 and (event.is_action_pressed("interact") or event.is_action_pressed("ui_accept") \
		or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed))  # a moment to read before a held key closes it
	if back or press:
		close_card()
		get_viewport().set_input_as_handled()


## [g7] The picture: a stored still of the real town at low sun with the Cradle at rest over it
## (the ending film's "home" shot, rendered once: ui/pictures/ending_home.jpg). It was a drawn
## scene of pastel hills, a flat sun and a vector ship: another game's art (art review 3). The
## card shows in live play for an old save, so it cannot hold the film's own last frame.
class _Art extends Control:
	const STILL: String = "res://ui/pictures/ending_home.jpg"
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

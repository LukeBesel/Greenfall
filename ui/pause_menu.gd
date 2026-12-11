class_name PauseMenu
extends CanvasLayer
## Pause menu. Pauses the tree while open. Settings live in the shared SettingsPanel.
## [ui2] Resume, Codex, Photo mode, (Garden / Ark when open), Keepsakes, Settings, Quit (saves, then title).

signal closed
signal codex_requested
signal photo_requested  # [photo]

const TITLE_SCENE: String = "res://scenes/main_menu.tscn"

var is_open: bool = false
var _root: Control
var _menu: Control
var _first: Button
var _settings_btn: Button
var _settings: SettingsPanel
var _center_keys: Control  # [onboard] key hints strip
var _buttons: Array[Button] = []


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.035, 0.04, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_menu = center
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(380, 0)
	panel.add_theme_stylebox_override("panel", BenchKit.holo(Color(BenchKit.HOLO, 0.5), Color(0.02, 0.035, 0.045, 0.88), 1.0, 12, 22))  # [ui2] holo
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	var title := UITheme.label(tr("PAUSED"), 28, BenchKit.HOLO)  # [ui2]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	vb.add_child(gap)
	var buttons: Array[Button] = []
	_first = _button(vb, tr("Resume"), close_menu)
	buttons.append(_first)
	var codex_btn: Button = _button(vb, tr("Codex"), func() -> void:
		close_menu()
		codex_requested.emit())
	Settings.bind_text(codex_btn, func() -> String: return _tagged(tr("Codex  [%s]"), "open_codex"))  # [deck]
	buttons.append(codex_btn)
	# [v11film] Owner: "add rewatch option to cut scene for a little bit after it happens". Shown
	# for the first half hour of play while Lumi is near the pod (Intro.rewatch_offered); after
	# that the film stays in the Codex. The game is stopped while it plays: nothing changes.
	var film_btn: Button = _button(vb, tr("Watch the opening again"), func() -> void:
		close_menu()
		var it: Variant = get_parent().get("intro") if get_parent() else null
		if it is Intro:
			get_tree().create_timer(0.25).timeout.connect((it as Intro).replay))
	film_btn.name = "FilmBtn"
	buttons.append(film_btn)
	var photo_btn: Button = _button(vb, tr("Photo mode  [%s]") % Settings.glyph("photo_mode"), func() -> void:  # [photo]
		close_menu()
		photo_requested.emit()
		# [g4pad] Nobody listened to that signal since the flat world went: the button closed the
		# menu and did nothing, and a controller (no photo key) could not reach photo mode at all.
		var ph: Variant = get_parent().get("photo") if get_parent() else null
		if ph is PhotoMode and photo_requested.get_connections().is_empty():
			(ph as PhotoMode).open.call_deferred(true))
	Settings.bind_text(photo_btn, func() -> String: return _tagged(tr("Photo mode  [%s]"), "photo_mode"))  # [g4pad]
	photo_btn.name = "PhotoBtn"  # [camp3] hidden until Blink, the camera bot, is built
	Settings.bind_text(photo_btn, func() -> String: return PromptGlyph.shortcut(tr("Photo mode  [%s]"), "photo_mode"))  # [prompts] no "[P]" on a pad
	buttons.append(photo_btn)
	var radio_btn: Button = _button(vb, tr("Radio  [%s]") % Settings.glyph(TunesPicker.ACTION), func() -> void:  # [v10snd]
		close_menu()
		var w: Node = get_tree().current_scene
		var pk: Node = w.find_child("TunesPicker", true, false) if w else null
		if pk:
			pk.call_deferred("open"))
	Settings.bind_text(radio_btn, func() -> String: return _tagged(tr("Radio  [%s]"), TunesPicker.ACTION))  # [g4pad]
	radio_btn.name = "RadioBtn"  # hidden until the first CD is found
	Settings.bind_text(radio_btn, func() -> String: return PromptGlyph.shortcut(tr("Radio  [%s]"), TunesPicker.ACTION))  # [prompts]
	buttons.append(radio_btn)
	buttons.append_array(LateMenu.add_buttons(self, vb, _button))  # [late] Garden Mode, Ark Bridge
	var keeps: Button = _button(vb, tr("Keepsakes"), func() -> void:  # [extras] radio, album, nursery, Seed of the Week
		close_menu()
		ExtrasPanel.open_for(get_parent(), ""))
	keeps.name = "KeepsakesBtn"  # [v6screens] hidden while it has no tab to show
	buttons.append(keeps)
	_settings_btn = _button(vb, tr("Settings"), _open_settings)
	buttons.append(_settings_btn)
	# [ui2] No Save button: the game autosaves every minute and on quit. Quit saves and goes to
	# the title screen (Quit to desktop lives on the title screen).
	var quit_btn: Button = _button(vb, tr("Quit"), _quit_to_title)
	quit_btn.tooltip_text = tr("Saves the game and goes back to the title screen.")  # [focus] no Save button: say it saves
	buttons.append(quit_btn)
	_buttons = buttons
	_link_focus()
	# [onboard] The controls at a glance, under the menu (in game: hold Tab away from the workbench).
	var keys_mc := MarginContainer.new()
	keys_mc.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)  # [ui4] full width: the strip wraps instead of running off a small screen
	keys_mc.add_theme_constant_override("margin_left", 24)
	keys_mc.add_theme_constant_override("margin_right", 24)
	keys_mc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	keys_mc.grow_vertical = Control.GROW_DIRECTION_BEGIN
	keys_mc.add_theme_constant_override("margin_bottom", 28)
	keys_mc.add_child(KeyHints.new(KeyHints.Mode.PAUSE))
	_center_keys = keys_mc
	_root.add_child(keys_mc)
	# [perf] The speed test's key (systems/perf_bench.gd): one quiet line in the corner.
	var bench := Label.new()
	bench.name = "SpeedTestHint"
	bench.text = tr("F9: speed test")
	bench.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	bench.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bench.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bench.position -= Vector2(16, 6)
	bench.add_theme_font_size_override("font_size", 13)
	bench.modulate = Color(1, 1, 1, 0.55)
	bench.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bench)
	_settings = SettingsPanel.new()
	_settings.dim_background = false
	_settings.closed.connect(func() -> void:
		_menu.visible = true
		_fit_keys()  # [onboard] [ui4]
		_settings_btn.grab_focus())
	_root.add_child(_settings)
	_root.visible = false


## [g4pad] "Photo mode  [P]": the key in brackets is a keyboard shortcut. On a controller the
## menu itself is the way in, so the name stands alone (it showed "[P]", "[N]" and "[Share]" to a
## pad player: keys he does not have).
static func _tagged(text: String, action: String) -> String:
	if Settings.last_input_pad:
		return text.substr(0, text.find("[")).strip_edges() if "[" in text else text
	return text % Settings.glyph(action)


## Up and down move between the buttons that are shown (some come and go: Photo mode, Keepsakes,
## the opening film), wrapping at the ends, so a controller never lands on a hidden one.
func _link_focus() -> void:
	var shown: Array[Button] = []
	for b: Button in _buttons:
		if is_instance_valid(b) and b.visible:
			shown.append(b)
	for i: int in shown.size():
		var b: Button = shown[i]
		b.focus_neighbor_top = b.get_path_to(shown[wrapi(i - 1, 0, shown.size())])
		b.focus_neighbor_bottom = b.get_path_to(shown[wrapi(i + 1, 0, shown.size())])


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 46)
	b.add_theme_font_size_override("font_size", 17)
	BenchKit.style_action(b, BenchKit.HOLO)  # [ui2]
	b.pressed.connect(func() -> void:
		Audio.play("click", 1.0, -6.0)
		cb.call())
	UITheme.juice(b, 1.025)
	parent.add_child(b)
	return b


func _open_settings() -> void:
	_menu.visible = false
	_center_keys.visible = false  # [onboard]
	_settings.open_panel()


func _quit_to_title() -> void:
	SaveManager.save_game()
	is_open = false
	get_tree().paused = false
	EventBus.ui_modal_changed.emit(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Loader.goto(TITLE_SCENE)  # [intro2] loading screen


func open_menu() -> void:
	var cx: Node = get_parent().get("codex") if get_parent() else null  # [ui7] never stack on the Codex
	if cx and bool(cx.get("is_open")) and cx.has_method("close_screen"):
		cx.call("close_screen")
	is_open = true
	_root.visible = true
	_menu.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.15)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	EventBus.ui_modal_changed.emit(true)
	var pb: Button = _menu.find_child("PhotoBtn", true, false) as Button  # [camp3]
	if pb:
		pb.visible = CameraBot.available()
	var rb: Button = _menu.find_child("RadioBtn", true, false) as Button  # [v10snd]
	if rb:
		rb.visible = Tunes.radio_open()
	var kb: Button = _menu.find_child("KeepsakesBtn", true, false) as Button  # [v6screens]
	if kb:
		kb.visible = not ExtrasPanel.open_tabs().is_empty()
	var fb: Button = _menu.find_child("FilmBtn", true, false) as Button  # [v11film]
	if fb:
		fb.visible = Intro.rewatch_offered(get_parent())
	LateMenu.refresh(self)  # [late] show Garden Mode / Ark Bridge once they are open
	_link_focus()
	_fit_keys()
	_first.call_deferred("grab_focus")


## [ui4] The key strip only shows where it can't overlap the menu (short screens / big UI scale).
func _fit_keys() -> void:
	if _center_keys:
		_center_keys.visible = get_viewport().get_visible_rect().size.y >= 680.0


func close_menu() -> void:
	is_open = false
	if _settings.is_open:
		_settings.close_panel()
	_root.visible = false
	get_tree().paused = false
	Settings.save_settings()
	EventBus.ui_modal_changed.emit(false)
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and not _settings.is_open and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		close_menu()
		get_viewport().set_input_as_handled()

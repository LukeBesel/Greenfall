class_name PauseMenu
extends CanvasLayer
## Pause menu. Pauses the tree while open. Settings live in the shared SettingsPanel.
## [ui2] Resume, Codex, Photo mode, (Garden / Ark when open), Keepsakes, Settings, Quit (saves, then title).
## [menus] A small graphite panel: "Paused", a quiet line (profile, play time, when it last saved)
## and the entries as a typographic list: the focused one gets a faint plate and an amber marker;
## shortcuts sit on the right as key / button glyphs. Quit stands apart at the bottom.
## Dev: `--pause-open[=S]` opens it S s (wall clock) into the run, `--pause-settings[=TAB]` then
## opens Settings on that tab (at `--pause-settings-at=S`), `--pause-all` shows every entry.

signal closed
signal codex_requested
signal photo_requested  # [photo]

const TITLE_SCENE: String = "res://scenes/main_menu.tscn"
## [menus] Panel width, side padding and the entry heights (shrunk to fit short screens).
const PANEL_W: float = 400.0
const PAD_X: int = 30
const ITEM_H: float = 40.0
const ITEM_H_MIN: float = 28.0
const FADE_S: float = 0.17

var is_open: bool = false
var _root: Control
var _menu: Control
var _first: Button
var _settings_btn: Button
var _settings: SettingsPanel
var _center_keys: Control  # [onboard] key hints strip
var _buttons: Array[Button] = []
var _panel: PanelContainer
var _list: VBoxContainer
var _status: Label
var _title: Label
var _head_mc: MarginContainer
var _list_mc: MarginContainer
var _quit_gap: Control
var _dim: ColorRect
var _fade_tw: Tween
## [menus] Ticks (ms) of the last save this session, -1 before the first; see _saved_text().
var _saved_ms: int = -1
var _status_t: float = 0.0
## [menus] The focus moved by code or by the mouse: no focus sound (as the title's list).
var _quiet_focus: bool = false


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)
	_dim = ColorRect.new()
	_dim.color = Color(0.02, 0.022, 0.026, 0.58)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	_menu = center
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(PANEL_W, 0)
	_panel.add_theme_stylebox_override("panel", UITheme.box(Color(UITheme.PLUM, 0.9), UITheme.RUST, 1, 3, 0))
	center.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	_panel.add_child(vb)
	# Head: the title and one quiet line under it.
	var head := MarginContainer.new()
	_margins(head, PAD_X, 24, PAD_X, 16)
	vb.add_child(head)
	_head_mc = head
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 2)
	head.add_child(hv)
	_title = UITheme.label(tr("Paused"), 30)
	_title.add_theme_font_override("font", UITheme.face("semibold"))
	hv.add_child(_title)
	_status = UITheme.label("", 14, UITheme.MUTED)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(_status)
	vb.add_child(_hairline(PAD_X))
	var lm := MarginContainer.new()
	_margins(lm, 14, 10, 14, 14)
	vb.add_child(lm)
	_list_mc = lm
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 2)
	lm.add_child(list)
	_list = list
	var buttons: Array[Button] = []
	_first = _button(list, tr("Resume"), close_menu)
	buttons.append(_first)
	var codex_btn: Button = _button(list, tr("Codex"), func() -> void:
		close_menu()
		codex_requested.emit(), "open_codex")  # [deck] the key / button follows the device in use
	buttons.append(codex_btn)
	# [v11film] Owner: "add rewatch option to cut scene for a little bit after it happens". Shown
	# for the first half hour of play while Lumi is near the pod (Intro.rewatch_offered); after
	# that the film stays in the Codex. The game is stopped while it plays: nothing changes.
	var film_btn: Button = _button(list, tr("Watch the opening again"), func() -> void:
		close_menu()
		var it: Variant = get_parent().get("intro") if get_parent() else null
		if it is Intro:
			get_tree().create_timer(0.25).timeout.connect((it as Intro).replay))
	film_btn.name = "FilmBtn"
	buttons.append(film_btn)
	var photo_btn: Button = _button(list, tr("Photo mode"), func() -> void:  # [photo]
		close_menu()
		photo_requested.emit(), "photo_mode")
	photo_btn.name = "PhotoBtn"  # [camp3] hidden until Blink, the camera bot, is built
	buttons.append(photo_btn)
	var radio_btn: Button = _button(list, tr("Radio"), func() -> void:  # [v10snd]
		close_menu()
		var w: Node = get_tree().current_scene
		var pk: Node = w.find_child("TunesPicker", true, false) if w else null
		if pk:
			pk.call_deferred("open"), TunesPicker.ACTION)
	radio_btn.name = "RadioBtn"  # hidden until the first CD is found
	buttons.append(radio_btn)
	buttons.append_array(LateMenu.add_buttons(self, list, _button))  # [late] Garden Mode, Ark Bridge
	var keeps: Button = _button(list, tr("Keepsakes"), func() -> void:  # [extras] radio, album, nursery, Seed of the Week
		close_menu()
		ExtrasPanel.open_for(get_parent(), ""))
	keeps.name = "KeepsakesBtn"  # [v6screens] hidden while it has no tab to show
	buttons.append(keeps)
	_settings_btn = _button(list, tr("Settings"), _open_settings)
	buttons.append(_settings_btn)
	# [ui2] No Save button: the game autosaves every minute and on quit. Quit saves and goes to
	# the title screen (Quit to desktop lives on the title screen). [menus] It stands apart, and
	# says that it saves.
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 15)
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rule := ColorRect.new()
	rule.color = UITheme.RUST
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule.anchor_right = 1.0
	rule.offset_left = 16.0
	rule.offset_right = -16.0
	rule.anchor_top = 0.5
	rule.anchor_bottom = 0.5
	rule.offset_bottom = 1.0
	gap.add_child(rule)
	list.add_child(gap)
	_quit_gap = gap
	var quit: Button = _button(list, tr("Quit"), _quit_to_title)
	quit.name = "QuitBtn"
	_side_note(quit, tr("Saves and returns to the title"))
	buttons.append(quit)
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
	keys_mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	keys_mc.add_child(KeyHints.new(KeyHints.Mode.PAUSE))
	_center_keys = keys_mc
	_root.add_child(keys_mc)
	_settings = SettingsPanel.new()
	_settings.dim_background = false
	_settings.closed.connect(func() -> void:
		_menu.visible = true
		_fit()  # [onboard] [ui4] the key strip, and the entries' room beside it
		_focus_quiet(_settings_btn))
	_root.add_child(_settings)
	_root.visible = false
	EventBus.game_saved.connect(_on_saved)
	if SaveManager.has_save():
		_saved_ms = Time.get_ticks_msec()  # loaded from it: everything up to now is on disk
	get_viewport().size_changed.connect(_fit)
	if DevHooks.has("pause-open"):
		_dev_open.call_deferred()


static func _margins(mc: MarginContainer, l: int, t: int, r: int, b: int) -> void:
	mc.add_theme_constant_override("margin_left", l)
	mc.add_theme_constant_override("margin_top", t)
	mc.add_theme_constant_override("margin_right", r)
	mc.add_theme_constant_override("margin_bottom", b)


## A 1 px hairline, inset `inset` px from both sides.
static func _hairline(inset: int) -> Control:
	var mc := MarginContainer.new()
	_margins(mc, inset, 0, inset, 0)
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := ColorRect.new()
	r.color = UITheme.RUST
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc.add_child(r)
	return mc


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
		b.focus_neighbor_left = b.get_path_to(b)
		b.focus_neighbor_right = b.get_path_to(b)


# [menus] Entry styles: nothing at rest; the focused entry gets a faint plate with a 2 px amber
# marker on its left edge. The mouse moves the focus, so only one entry is ever lit.
static var _st_rest: StyleBoxFlat
static var _st_lit: StyleBoxFlat
static var _st_down: StyleBoxFlat


static func _entry_styles() -> void:
	if _st_rest:
		return
	_st_rest = UITheme.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 2, 0)
	_st_lit = UITheme.box(Color(1, 1, 1, 0.055), UITheme.GOLD, 0, 2, 0)
	_st_lit.border_width_left = 2
	_st_down = _st_lit.duplicate() as StyleBoxFlat
	_st_down.bg_color = Color(1, 1, 1, 0.09)
	for s: StyleBoxFlat in [_st_rest, _st_lit, _st_down]:
		s.content_margin_left = 16
		s.content_margin_right = 14
		s.content_margin_top = 4
		s.content_margin_bottom = 4


## One entry: its text on the left; `glyph` (an input action) puts that key / button on the right.
func _button(parent: Control, text: String, cb: Callable, glyph: String = "") -> Button:
	_entry_styles()
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, ITEM_H)
	b.add_theme_font_override("font", UITheme.face("medium"))
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_stylebox_override("normal", _st_rest)
	b.add_theme_stylebox_override("hover", _st_rest)
	b.add_theme_stylebox_override("pressed", _st_down)
	b.add_theme_stylebox_override("hover_pressed", _st_down)
	b.add_theme_stylebox_override("focus", _st_lit)
	b.add_theme_color_override("font_color", Color(UITheme.CREAM, 0.78))
	b.add_theme_color_override("font_hover_color", UITheme.CREAM)
	b.add_theme_color_override("font_focus_color", Color(1.0, 0.98, 0.94))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.98, 0.94))
	b.add_theme_color_override("font_hover_pressed_color", Color(1.0, 0.98, 0.94))
	b.pressed.connect(func() -> void:
		UISfx.play(&"confirm")  # [menus] the interface's own quiet sounds (audio/ui_sfx.gd)
		cb.call())
	b.mouse_entered.connect(func() -> void:
		if is_open and b.is_visible_in_tree() and not b.has_focus():
			_focus_quiet(b))
	b.focus_entered.connect(func() -> void:  # [menus] a move with the arrows, the d-pad or the stick
		if is_open and not _quiet_focus and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			UISfx.play(&"focus"))
	if glyph != "":
		var g := PromptGlyph.new(glyph, 13)
		g.tint = UITheme.MUTED
		_pin_right(g)
		b.add_child(g)
	parent.add_child(b)
	return b


## [menus] Moves the focus with no focus sound (the menu opening, back from Settings, the mouse).
func _focus_quiet(b: Control) -> void:
	if b == null or not is_instance_valid(b) or not b.is_inside_tree():
		return
	_quiet_focus = true
	b.grab_focus()
	_quiet_focus = false


## Puts `c` at the right end of its button, centred vertically (it grows leftwards to its size).
static func _pin_right(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.anchor_left = 1.0
	c.anchor_right = 1.0
	c.anchor_top = 0.5
	c.anchor_bottom = 0.5
	c.offset_left = -14.0
	c.offset_right = -14.0
	c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	c.grow_vertical = Control.GROW_DIRECTION_BOTH


## A quiet note on the right of an entry (Quit: that it saves). The entry widens to fit it.
func _side_note(b: Button, text: String) -> void:
	var l := UITheme.label(text, 13, UITheme.MUTED)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pin_right(l)
	b.add_child(l)
	var f: Font = b.get_theme_font("font")
	var w: float = f.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	b.custom_minimum_size.x = ceilf(w + l.get_combined_minimum_size().x + 16.0 + 14.0 + 28.0)


func _open_settings() -> void:
	_center_keys.visible = false  # [onboard]
	_settings.open_panel()
	# [menus] the list stays under Settings while it fades in, then goes
	if Settings.reduced_motion:
		_menu.visible = false
	else:
		create_tween().tween_callback(func() -> void:
			if _settings.is_open:
				_menu.visible = false).set_delay(FADE_S)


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
	_menu.visible = true
	_set_mouse(true)
	_fade(true)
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
	if DevHooks.has("pause-all"):  # [menus] dev: every entry, for layout checks
		for b: Button in _buttons:
			b.visible = true
	_link_focus()
	_refresh_status()
	_fit()
	UISfx.play(&"open")  # [menus]
	_focus_quiet.call_deferred(_first)


## [menus] "Profile 1  ·  2h 05m  ·  Saved 1 min ago". The save's age counts from the last save
## this session (or from the load: what was loaded is what is on disk); never the system clock
## (tests/test_offline_gone.gd). Before a new game's first save the line leaves it out.
func _refresh_status() -> void:
	var parts: Array[String] = []
	var n: int = SaveManager.profile_slot
	parts.append(ProfileSlots.display_name(ProfileSlots.read_profile(n), n))
	var secs: int = int(float(GameState.stats.get("time_played", 0.0)))
	@warning_ignore("integer_division")
	parts.append(tr("%dh %02dm") % [secs / 3600, (secs / 60) % 60] if secs >= 3600 else tr("%dm") % maxi(1, secs / 60))
	var saved: String = _saved_text()
	if saved != "":
		parts.append(saved)
	_status.text = "  ·  ".join(parts)


func _on_saved() -> void:
	_saved_ms = Time.get_ticks_msec()


func _saved_text() -> String:
	if _saved_ms == -1:
		return ""
	@warning_ignore("integer_division")
	var mins: int = (Time.get_ticks_msec() - _saved_ms) / 60000
	return tr("Saved just now") if mins < 1 else tr("Saved %d min ago") % mins


func _process(delta: float) -> void:
	if not is_open:
		return
	_status_t += delta
	if _status_t >= 5.0:  # the autosave runs while paused too
		_status_t = 0.0
		_refresh_status()


## [ui4] The key strip only shows where it can't overlap the menu (short screens / big UI scale).
func _fit_keys() -> void:
	if _center_keys:
		var vs: Vector2 = get_viewport().get_visible_rect().size
		# [menus] and only where it fits across (a long language on a 1024 px wide view does not)
		_center_keys.visible = vs.y >= 680.0 and _center_keys.get_combined_minimum_size().x <= vs.x
		# [menus] the panel centres in the space above the strip
		(_menu as Control).offset_bottom = -78.0 if _center_keys.visible and _menu.visible else 0.0


## [menus] Narrower on small screens; on short ones (interface scale 1.5) the head, the gaps and
## the entries close up so every shown entry fits.
func _fit() -> void:
	if _panel == null:
		return
	_fit_keys()
	var vs: Vector2 = get_viewport().get_visible_rect().size
	var short: bool = vs.y < 600.0
	_panel.custom_minimum_size.x = minf(PANEL_W, vs.x - 32.0)
	_margins(_head_mc, PAD_X, 14 if short else 24, PAD_X, 10 if short else 16)
	_margins(_list_mc, 14, 6 if short else 10, 14, 8 if short else 14)
	_title.add_theme_font_size_override("font_size", 25 if short else 30)
	_quit_gap.custom_minimum_size.y = 11.0 if short else 15.0
	var shown: int = 0
	for b: Button in _buttons:
		if b.visible:
			shown += 1
	var chrome: float = 124.0 if short else 141.0  # head, rule, list margins, Quit's gap, border
	var room: float = vs.y - absf((_menu as Control).offset_bottom) - (16.0 if short else 32.0) - chrome
	var h: float = clampf(floorf(room / maxf(shown, 1.0)) - 2.0, ITEM_H_MIN, ITEM_H)
	for st: StyleBoxFlat in [_st_rest, _st_lit, _st_down]:
		st.content_margin_top = 1 if h < 34.0 else 4
		st.content_margin_bottom = st.content_margin_top
	for b: Button in _buttons:
		b.custom_minimum_size.y = h
		b.add_theme_font_size_override("font_size", 17 if h < 34.0 else 19)


func close_menu() -> void:
	if is_open:
		UISfx.play(&"close")  # [menus] (one sound with the Resume / Back that closed it)
	is_open = false
	if _settings.is_open:
		_settings.close_panel()
	var f: Control = get_viewport().gui_get_focus_owner() if get_viewport() else null
	if f and _root.is_ancestor_of(f):
		f.release_focus()
	_set_mouse(false)
	_fade(false)
	get_tree().paused = false
	Settings.save_settings()
	EventBus.ui_modal_changed.emit(false)
	closed.emit()


## [menus] Fades the whole menu in or out (FADE_S; at once with reduced motion). Hidden at the end
## of a fade out; `is_open` changes at once, so nothing waits for it.
func _fade(show: bool) -> void:
	if _fade_tw and _fade_tw.is_valid():
		_fade_tw.kill()
	if Settings.reduced_motion or not is_inside_tree():
		_root.modulate.a = 1.0
		_root.visible = show
		return
	if show and not _root.visible:
		_root.modulate.a = 0.0
	_root.visible = true
	_fade_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fade_tw.tween_property(_root, "modulate:a", 1.0 if show else 0.0, FADE_S * (1.0 if show else 0.8))
	if not show:
		_fade_tw.tween_callback(func() -> void:
			if not is_open:
				_root.visible = false
				_root.modulate.a = 1.0)


## While it fades out the menu lets the mouse through to the game.
func _set_mouse(catch: bool) -> void:
	var mf: Control.MouseFilter = Control.MOUSE_FILTER_STOP if catch else Control.MOUSE_FILTER_IGNORE
	_root.mouse_filter = mf
	_dim.mouse_filter = mf


func _unhandled_input(event: InputEvent) -> void:
	if is_open and not _settings.is_open and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		UISfx.play(&"back")  # [menus]
		close_menu()
		get_viewport().set_input_as_handled()


## Dev (stills of the menu in a running game): `--pause-open[=S]`, `--pause-settings[=TAB]`,
## `--pause-settings-at=S`.
func _dev_open() -> void:
	await DevHooks.wait_wall(DevHooks.get_f("pause-open", 140.0))
	if not is_inside_tree() or is_open:
		return
	var w: Object = get_parent()
	if w and w.get("intro") is Intro and (w.get("intro") as Intro).busy():
		return
	open_menu()
	if DevHooks.has("pause-settings"):
		await DevHooks.wait_wall(maxf(DevHooks.get_f("pause-settings-at", 0.0), DevHooks.get_f("pause-open", 140.0) + 0.3))
		_open_settings()
		_settings.select_tab(int(DevHooks.get_f("pause-settings", 0.0)))
		var tabs: Array = _settings.get("_tab_buttons")
		if int(DevHooks.get_f("pause-settings", 0.0)) > 0:
			(tabs[int(DevHooks.get_f("pause-settings", 0.0))] as Control).grab_focus()

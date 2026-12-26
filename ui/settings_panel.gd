class_name SettingsPanel
extends Control
## Reusable settings screen (title menu and pause menu). [ui2] Opens on Basics (volume, quality,
## fullscreen, sensitivity, language); "More settings" reveals the full tabs: Audio, Graphics,
## Controls, Gameplay, Accessibility. Controls holds key / controller rebinding (stored by Settings).
## Every change is applied immediately and written with Settings.save_settings().
## Controller: up/down moves between rows, left/right changes a value, Q/E or the shoulders switch
## tabs, B / Esc closes.

signal closed
## The Speed test row was pressed (shown only while the host offers it: in the game).
signal speed_test_requested

const TABS: Array[String] = ["Basics", "Audio", "Graphics", "Controls", "Gameplay", "Accessibility"]  # l10n
const ROW_W: float = 300.0
const BIND_W: float = 190.0
const CLEAR_W: float = 64.0
const ROW_H: float = 48.0  # every row, with or without a second line under it
const HINT_PX: int = 14
const LIST_H: float = 496.0  # the list at full height
const EDGE: float = 18.0  # clear space kept above and below the panel
## Seconds a rebind capture waits before giving up (pad-only players have no Esc).
const CAPTURE_TIMEOUT: float = 8.0
## Held this long while a slot waits, the controller's Back button cancels; a tap binds it.
const HOLD_TO_CANCEL: float = 1.0
const UI_SCALES: Array[float] = [0.8, 0.9, 1.0, 1.1, 1.25, 1.4, 1.5]

## Darken whatever is behind the panel (off when the host already dims).
var dim_background: bool = true
## The pause menu turns this on in test builds: a Speed test row on the Graphics page.
var offer_speed_test: bool = false
var is_open: bool = false
var _licenses: LicensesPage

var _tab_buttons: Array[Button] = []
var _pages: Array[VBoxContainer] = []
var _tab: int = 0
var _scroll: ScrollContainer
var _back: Button
var _gutter: MarginContainer
var _reset: Button
var _footer_note: Label
var _confirm_reset := false
var _panel: PanelContainer
## action -> [keyboard Button, pad Button]
var _bind_buttons: Dictionary = {}
var _bind_warning: Label
var _binding_marks := false
var _capture_action: String = ""
var _capture_pad: bool = false
var _capture_t: float = 0.0
## Sticks and triggers that were already pushed when the slot began to wait: they bind nothing until let go.
var _capture_held: Dictionary = {}
var _back_down: InputEventJoypadButton
var _back_t: float = 0.0
## "More controls": built when unfolded, gone when folded.
var _fold: VBoxContainer
var _fold_button: Button
var _fold_open: bool = false
var _bound_axis := Vector2i(-1, -1)  # controller and axis of a trigger or stick just bound, until it is let go
## [ui2] The full tabs (everything but Basics) show once "More settings" is pressed.
var _more: bool = false
var _tabs_hint: Control
var _back_hint: Control


## The panel of the front-end screens (settings, pause, profiles, planets): [ui2] the holo frame on
## a near-solid fill, so nothing behind it shows through the words.
static func glass() -> StyleBoxFlat:
	var sb := BenchKit.holo(Color(BenchKit.HOLO, 0.5), BenchKit.GLASS, 1.0, 12, 22)
	sb.bg_color.a = 0.97
	return sb


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.get_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	if dim_background:
		var dim := ColorRect.new()
		dim.color = Color(0.01,0.04,0.07,0.36)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(860, 0)
	_panel.add_theme_stylebox_override("panel", glass())
	center.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_panel.add_child(vb)

	var head := HBoxContainer.new()
	vb.add_child(head)
	var title: Control = Inst.header(tr("SETTINGS"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var hint := PromptLabel.new(tr("{ui_tab_prev}{ui_tab_next}  switch tabs     {ui_cancel}  back"), 14)  # [deck]
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(hint)
	_tabs_hint = hint
	_back_hint = PromptLabel.new(tr("{ui_cancel}  back"), 14)  # [ui5] Basics has one tab: no "switch tabs"
	_back_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_back_hint)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	vb.add_child(tabs)
	_tabs_row = tabs  # [v1menu]
	var group := ButtonGroup.new()
	for i: int in TABS.size():
		var b := Button.new()
		b.text = tr(TABS[i]).to_upper()
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(0, 38)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tab_look(b, false)
		b.add_theme_font_size_override("font_size", 15)
		b.toggled.connect(func(on: bool) -> void:
			if on:
				_show_tab(i))
		UITheme.juice(b, 1.02)
		tabs.add_child(b)
		_tab_buttons.append(b)
	var rule := ColorRect.new()
	rule.color = Color(UITheme.ICE, 0.22)
	rule.custom_minimum_size = Vector2(0, 1)
	vb.add_child(rule)

	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(0, 400)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	vb.add_child(_scroll)
	_gutter = MarginContainer.new()
	_gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_gutter)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gutter.add_child(stack)
	_scroll.get_v_scroll_bar().visibility_changed.connect(_fit_gutter)
	for i: int in TABS.size():
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 4)
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.add_child(page)
		_pages.append(page)
	_build_all()

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	vb.add_child(foot)
	_footer_note = UITheme.label("", HINT_PX, UITheme.MUTED)
	_footer_note.custom_minimum_size.y = 40.0  # two lines: a longer note never moves the panel
	_footer_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer_note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_footer_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_footer_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.add_child(_footer_note)
	_reset = Button.new()
	Inst.tab(_reset,false)
	_reset.custom_minimum_size = Vector2(126, 38)
	_reset.pressed.connect(_reset_pressed)
	UITheme.juice(_reset)
	foot.add_child(_reset)
	_back = Button.new()
	Inst.tab(_back,false)
	_back.custom_minimum_size = Vector2(126, 38)
	_back.pressed.connect(_back_pressed)
	UITheme.juice(_back)
	foot.add_child(_back)
	_tab_buttons[0].button_pressed = true
	_show_tab(0)
	_set_more(false)
	visible = false
	_fit()
	get_viewport().size_changed.connect(_fit)
	Settings.input_device_changed.connect(_on_device)
	Settings.changed.connect(_sync_binding_marks)
	_panel.minimum_size_changed.connect(_fit)  # wrapped text finds its height after the first layout


## The open tab is cyan with a bar under it, the others quiet (Inst.tab), pressed or not.
static func _tab_look(b: Button, on: bool) -> void:
	Inst.tab(b, on)
	var open_box: StyleBox = b.get_theme_stylebox("normal") if on else b.get_theme_stylebox("hover")
	b.add_theme_stylebox_override("pressed", open_box)
	b.add_theme_stylebox_override("hover_pressed", open_box)
	b.add_theme_color_override("font_hover_pressed_color", Inst.tab_ink(true))
	b.add_theme_stylebox_override("focus", FocusRing.empty_box())  # the ring is the one focus mark
	b.set_meta("own_focus_ring", true)


## [l10n] Rebuilds the pages, so that every row shows the new language (and the new values).
func _relocalize() -> void:
	_end_capture()
	_bind_buttons.clear()
	for page: VBoxContainer in _pages:
		for c: Node in page.get_children():
			page.remove_child(c)
			c.queue_free()
	_build_all()
	for i: int in TABS.size():
		_tab_buttons[i].text = tr(TABS[i]).to_upper()
	_show_tab(_tab)


## Another language was picked: the pages are new, and the focus is on the language row of this one again.
## (It went to the first row with a button, the graphics on Basics: the next step changed those.)
func _language_changed() -> void:
	_relocalize()
	var row := _language_button()
	if row:
		row.grab_focus()
		if not get_tree().process_frame.is_connected(_show_language):  # the new rows have their places by then
			get_tree().process_frame.connect(_show_language, CONNECT_ONE_SHOT)


func _language_button() -> Button:
	for c: Node in _pages[_tab].find_children("*", "Button", true, false):
		if c.has_meta("language"):
			return c as Button
	return null


func _show_language() -> void:
	var b := _language_button()
	if b and b.has_focus():
		_show_row(b.get_parent().get_parent() as Control)


func _on_device(_pad: bool) -> void:
	_sync_speeds()


## Keeps the panel inside the visible area at large UI scales.
func _fit() -> void:
	var vs: Vector2 = get_viewport_rect().size
	var w: float = minf(860.0, vs.x - 24.0)
	if not is_equal_approx(_panel.custom_minimum_size.x, w):
		_panel.custom_minimum_size.x = w
	# [ui5] Tall enough for every Basics row at 720 p. Everything round the list (title, tabs, footer,
	# padding) is measured, so the room it leaves is used and the panel never touches the screen edge.
	var chrome: float = _panel.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	var h: float = clampf(vs.y - chrome - 2.0 * EDGE, 200.0, LIST_H)
	if not is_equal_approx(_scroll.custom_minimum_size.y, h):
		_scroll.custom_minimum_size.y = h


## The scroll bar gets its own strip instead of lying against the values.
func _fit_gutter() -> void:
	_gutter.add_theme_constant_override("margin_right", 10 if _scroll.get_v_scroll_bar().visible else 0)


# --- Open / close -------------------------------------------------------------------

func open_panel() -> void:
	is_open = true
	visible = true
	if _tab == 0:
		_set_more(false)  # [ui2] start simple; the full tabs stay open if you were in one
	_sync_speeds()  # [g4pad] the stick's speed on a pad, the mouse's otherwise
	modulate.a = 0.0
	_panel.scale = Vector2.ONE if Settings.reduced_motion else Vector2(0.97, 0.97)  # [a11y] a fade alone
	_panel.pivot_offset = _panel.size * 0.5
	var tw: Tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 1.0, 0.18)
	tw.tween_property(_panel, "scale", Vector2.ONE, 0.22)
	_first_focus().call_deferred("grab_focus")  # [v6screens] Basics alone hides the tab row: focus its first row


## [v6screens] Where the focus starts: the tab, or on Basics alone (no tab row) its first row.
func _first_focus() -> Control:
	if _more:
		return _tab_buttons[_tab]
	for c: Node in _pages[_tab].find_children("*", "Control", true, false):
		var ctl: Control = c as Control
		if ctl.focus_mode == Control.FOCUS_ALL and ctl.has_meta("row_ctl") and ctl.is_visible_in_tree():
			return ctl
	return _back


func close_panel() -> void:
	if not is_open:
		return
	_end_capture()
	_reset_prompt(false)
	is_open = false
	_apply_quality_now()  # [v1menu]
	Settings.save_settings()
	visible = false
	closed.emit()


func _reset_prompt(confirm: bool) -> void:
	_confirm_reset = confirm
	_say(tr("Reset %s?") % tr(TABS[_tab]) if confirm else tr("Changes are saved automatically."), UITheme.CREAM if confirm else UITheme.MUTED)
	_reset.text = tr("Confirm") if confirm else tr("Reset to defaults")
	_back.text = tr("Cancel") if confirm else tr("Back")


## The line beside the buttons at the bottom, always in view: what is asked, what just happened.
func _say(text: String, col: Color = UITheme.MUTED) -> void:
	_footer_note.text = text
	_footer_note.add_theme_color_override("font_color", col)


func _reset_pressed() -> void:
	_end_capture()
	if not _confirm_reset:
		_reset_prompt(true)
		return
	if TABS[_tab] in ["Basics", "Graphics"]:
		if _quality_timer:
			_quality_timer.stop()
		_quality_applied = -1
	Settings.reset_tab(TABS[_tab])
	_relocalize()  # Also refresh shared sliders, bindings and translated option lists.
	_say(tr("This page is back to how it was at the start."), UITheme.ICE)
	_reset.grab_focus()
	Audio.play("click", 0.9, -8.0)


func _back_pressed() -> void:
	if _confirm_reset:
		_reset_prompt(false)
		_reset.grab_focus()
	else:
		close_panel()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if _licenses != null:  # it is on top: only its own keys
		if Settings.just_pressed(event, "ui_cancel") or Settings.just_pressed(event, "pause"):
			_licenses.close()
			get_viewport().set_input_as_handled()
		return
	if Settings.just_pressed(event, "ui_cancel") or Settings.just_pressed(event, "pause"):
		_back_pressed()
		get_viewport().set_input_as_handled()
	elif _more and (Settings.just_pressed(event, "ui_tab_next") or Settings.just_pressed(event, "ui_tab_prev")):  # [v6screens] Basics alone has no tab row to switch
		var step: int = 1 if Settings.just_pressed(event, "ui_tab_next") else -1
		var i: int = wrapi(_tab + step, 0, TABS.size())
		_tab_buttons[i].button_pressed = true
		_tab_buttons[i].grab_focus()
		get_viewport().set_input_as_handled()


func select_tab(i: int) -> void:
	if i > 0:
		_set_more(true)
	_tab_buttons[clampi(i, 0, TABS.size() - 1)].button_pressed = true


func _build_all() -> void:
	_build_basics(_pages[0])
	_build_audio(_pages[1])
	_build_graphics(_pages[2])
	_build_controls(_pages[3])
	_build_gameplay(_pages[4])
	_build_access(_pages[5])


## [ui2] Shows or hides the full tabs; Basics is always there.
func _set_more(on: bool) -> void:
	_more = on
	for i: int in range(1, _tab_buttons.size()):
		_tab_buttons[i].visible = on
	_tab_buttons[0].visible = true
	if _tabs_row:  # [v1menu] only Basics: no lone "BASICS" tab header
		_tabs_row.visible = on
		_link_focus()
	if _tabs_hint:
		_tabs_hint.visible = on
		_back_hint.visible = not on
	if _back:  # the tab row takes room from the list
		_fit()


## [v6screens] The languages a player can pick: Settings.LANGUAGES without the translators' test
## language (still there with --locale=pseudo, or when it is the saved choice).
static func picker_languages() -> Array:
	return Settings.LANGUAGES.filter(func(l: Array) -> bool:
		return str(l[0]) != "pseudo" or Settings.language == "pseudo" or Settings.locale_override == "pseudo")


var _look_slider: HSlider
## The same two speeds on the Controls page, which is not built again each time it is shown.
var _mouse_slider: HSlider
var _stick_slider: HSlider
## The renderer chosen when the game started (-1: not read yet): another choice waits for a restart.
static var _renderer_at_start: int = -1


## [g4pad] The look speed of the device in use, as the Basics row shows it.
static func _look_speed() -> float:
	var span := _look_span()
	return clampf(Settings.stick_sensitivity if Settings.last_input_pad else Settings.mouse_sensitivity / 0.0035, span.x, span.y)


## The slowest and the fastest of that device, as on the Controls page.
static func _look_span() -> Vector2:
	return Vector2(0.5, 2.0) if Settings.last_input_pad else Vector2(0.3, 2.3)


## The rows for the look speed show what is set now, for the device in use now. Nothing is saved.
func _sync_speeds() -> void:
	if is_instance_valid(_look_slider):
		var span := _look_span()
		_look_slider.set_block_signals(true)  # a new end of the range moves the value along
		_look_slider.min_value = span.x
		_look_slider.max_value = span.y
		_look_slider.set_block_signals(false)
		_show_value(_look_slider, _look_speed())
	if is_instance_valid(_mouse_slider):
		_show_value(_mouse_slider, Settings.mouse_sensitivity)
	if is_instance_valid(_stick_slider):
		_show_value(_stick_slider, Settings.stick_sensitivity)


func _show_value(s: HSlider, v: float) -> void:
	s.set_value_no_signal(v)
	(s.get_parent().get_child(1) as Label).text = (s.get_meta("text") as Callable).call(s.value)


## [ui2] The few settings most players want, then a way to everything else.
func _build_basics(p: VBoxContainer) -> void:
	# [ui5] No "Basics" caption (the tab says it), so the last row fits above the footer.
	_slider(p, tr("Overall volume"), Settings.master_volume, 0.0, 1.0, 0.05, _pct, func(v: float) -> void:  # l10n
		Settings.master_volume = v
		Audio.apply_volumes())
	_slider(p, tr("Music and CD songs"), Settings.music_volume, 0.0, 1.0, 0.05, _pct, func(v: float) -> void:
		Settings.music_volume = v
		Settings.songs_volume = v  # here Music is all of it, the title's song too; the Sound page has a slider for each
		Audio.apply_volumes())
	_mix_sliders(p, false)  # [v10snd] owner: reward sounds too loud, too much wind and birds: "add setting"
	_cycler(p, tr("Quality preset"), [tr("Low"), tr("Medium"), tr("High"), tr("Ultra")], Settings.quality, _queue_quality, tr("Try Low if the game stutters."))
	_toggle(p, tr("Fullscreen"), Settings.fullscreen, func(v: bool) -> void:
		Settings.fullscreen = v
		Settings.apply_display())
	# [g4pad] One "Look speed" row for the device in the player's hands: the right stick on a
	# controller, the mouse otherwise (a pad player saw "Mouse sensitivity" here). Both stay on the
	# Controls tab. The row follows the device (_sync_speeds).
	var span := _look_span()
	_look_slider = _slider(p, tr("Look speed"), _look_speed(), span.x, span.y, 0.1,
		func(v: float) -> String: return "x%.1f" % v,
		func(v: float) -> void:
			if Settings.last_input_pad:
				Settings.stick_sensitivity = clampf(v, 0.5, 2.0)
			else:
				Settings.mouse_sensitivity = v * 0.0035, tr("Turns the view faster or slower."))
	_language_row(p)
	var more := Button.new()
	more.text = tr("More settings")
	more.custom_minimum_size = Vector2(ROW_W, 36)
	Inst.tab(more, false)
	more.add_theme_font_size_override("font_size", 15)
	more.pressed.connect(func() -> void:
		_set_more(true)
		select_tab(1)
		_tab_buttons[1].grab_focus.call_deferred())
	_row(p, tr("Everything else"), more, tr("Graphics, controls, subtitles and accessibility."))


## The language picker, on Basics and on Gameplay.
func _language_row(p: VBoxContainer) -> void:
	var langs: Array = picker_languages()  # [v6screens] no "Pseudo (test)" for players
	var codes: Array = langs.map(func(l: Array) -> String: return str(l[0]))
	var names: Array = langs.map(func(l: Array) -> String: return tr("System language") if str(l[0]) == "" else str(l[1]))
	_cycler(p, tr("Language"), names, maxi(0, codes.find(Settings.language)), func(i: int) -> void:
		Settings.language = codes[i]
		Settings.apply_language()
		_language_changed.call_deferred())
	p.get_child(-1).find_children("*", "Button", true, false)[0].set_meta("language", true)


func _show_tab(i: int) -> void:
	if i != _tab and _pages.size() == TABS.size() and i != 3:  # [ui2] fresh values (Basics shares rows with the other tabs); Controls keeps its capture state
		for c: Node in _pages[i].get_children():
			_pages[i].remove_child(c)
			c.queue_free()
		[_build_basics, _build_audio, _build_graphics, _build_controls, _build_gameplay, _build_access][i].call(_pages[i])
	_tab = i
	_sync_speeds()
	_reset_prompt(false)
	for p: int in _pages.size():
		_pages[p].visible = p == i
		_tab_look(_tab_buttons[p], p == i)
	_scroll.scroll_vertical = 0
	_link_focus()


## Vertical focus chain: tabs -> rows of the visible page -> reset -> Back.
func _link_focus() -> void:
	var focusables: Array[Control] = []
	for c: Node in _pages[_tab].find_children("*", "Control", true, false):
		var ctl: Control = c as Control
		if ctl.focus_mode == Control.FOCUS_ALL and ctl.has_meta("row_ctl"):
			focusables.append(ctl)
	var tab_btn: Control = _tab_buttons[_tab] if _more else _back  # [v1menu] the tab row is hidden on Basics alone
	var first: Control = focusables[0] if not focusables.is_empty() else _back
	var last: Control = focusables[-1] if not focusables.is_empty() else tab_btn
	for b: Button in _tab_buttons:
		b.focus_neighbor_bottom = b.get_path_to(first)
		b.focus_neighbor_top = b.get_path_to(_back)
	for k: int in focusables.size():
		var c: Control = focusables[k]
		c.focus_neighbor_top = c.get_path_to(tab_btn if k == 0 else focusables[k - 1])
		c.focus_neighbor_bottom = c.get_path_to(_reset if k == focusables.size() - 1 else focusables[k + 1])
	_reset.focus_neighbor_top = _reset.get_path_to(last)
	_reset.focus_neighbor_bottom = _reset.get_path_to(_back)
	_reset.focus_neighbor_right = _reset.get_path_to(_back)
	_back.focus_neighbor_left = _back.get_path_to(_reset)
	_back.focus_neighbor_top = _back.get_path_to(_reset)
	_back.focus_neighbor_bottom = _back.get_path_to(tab_btn if _more else first)


# --- Pages ----------------------------------------------------------------------------

## [v10snd] The sliders a player reaches for when something is too loud, each with a sound to hear
## the new level by: Sound effects (scooping, machines), Reward sounds (the Jingles bus: fanfares,
## chimes, upgrade and level-up tunes) and Wind and animals (the Ambience bus: wind, water, birds,
## animals). On Basics (title and pause) and on the Sound page; saved with the settings.
func _mix_sliders(p: VBoxContainer, with_sfx: bool) -> void:
	if with_sfx:
		_slider(p, tr("Sound effects"), Settings.sfx_volume, 0.0, 1.0, 0.05, _pct, func(v: float) -> void:
			Settings.sfx_volume = v
			Audio.apply_volumes()
			Audio.play("pop", 1.0, -6.0), tr("Scooping, pressing bales and machines."))
	_slider(p, tr("Reward sounds"), Settings.jingle_volume, 0.0, 1.0, 0.05, _pct, func(v: float) -> void:
		Settings.jingle_volume = v
		Audio.apply_volumes()
		Audio.play("chime", 1.0, -6.0), tr("Chimes for purchases and rewards.") if with_sfx else "")
	_slider(p, tr("Wind and animals"), Settings.ambience_volume, 0.0, 1.0, 0.05, _pct, func(v: float) -> void:
		Settings.ambience_volume = v
		Audio.apply_volumes()
		Audio.play("bird", 1.0, -8.0), tr("Wind, water, birds and other animals.") if with_sfx else "")

func _build_audio(p: VBoxContainer) -> void:
	_section(p, tr("Volume"))
	_slider(p, tr("Overall volume"), Settings.master_volume, 0.0, 1.0, 0.05, _pct, func(v: float) -> void:  # l10n
		Settings.master_volume = v
		Audio.apply_volumes(), tr("Everything you hear."))
	_slider(p, tr("Music"), Settings.music_volume, 0.0, 1.0, 0.05, _pct, func(v: float) -> void:
		Settings.music_volume = v
		Audio.apply_volumes(), tr("Background music and the jukebox."))
	_mix_sliders(p, true)
	_slider(p, tr("Interface"), Settings.ui_volume, 0.0, 1.0, 0.05, _pct, func(v: float) -> void:  # [v6sound]
		Settings.ui_volume = v
		Audio.apply_volumes()
		Audio.play("click", 1.0, -6.0), tr("Clicks in menus like this one."))
	AccessRows.audio(self, p)


func _build_graphics(p: VBoxContainer) -> void:
	_section(p, tr("Rendering"))
	var hint: String = tr("Low runs faster. Ultra needs a fast graphics card.") if RenderingServer.get_current_rendering_method() == "forward_plus" \
		else tr("This renderer uses Low for lighting and shadows.")
	if Settings.quality_note != "":  # [deck] auto-detected preset
		var hardware: String = (tr("Detected %s\n%s") % [QualityDetect.preset_name(Settings.quality), Settings.quality_note]) if Settings.quality_auto \
			else (tr("Selected manually\n%s") % Settings.quality_note)
		# Keep renderer advice visible alongside the detected hardware.
		hint = hardware + "\n" + hint
	_cycler(p, tr("Quality preset"), [tr("Low"), tr("Medium"), tr("High"), tr("Ultra")], Settings.quality, _queue_quality, hint)  # [deck] a manual choice turns auto-detection off
	# [deck] Renderer: Mobile is lighter on old integrated GPUs (always the Low look). Restart needed.
	var methods: Array[String] = ["forward_plus", "mobile"]
	var cur_m: int = 1 if Settings.renderer_override() == "mobile" else 0
	if _renderer_at_start < 0:
		_renderer_at_start = cur_m
	var hint_l: Array[Label] = [null]
	var say: Callable = func(i: int) -> void:
		var waits: bool = i != _renderer_at_start
		hint_l[0].text = tr("Restart the game to switch.") if waits else tr("Try Light on an older computer.")
		hint_l[0].add_theme_color_override("font_color", UITheme.GOLD if waits else UITheme.MUTED)
	hint_l[0] = _cycler(p, tr("Renderer"), [tr("Standard"), tr("Light")], cur_m, func(i: int) -> void:
		Settings.set_renderer_override(methods[i])
		say.call(i), " ")
	say.call(cur_m)
	var scales: Array[float] = [0.5, 0.67, 0.75, 0.85, 1.0]
	var idx: int = 4
	for k: int in scales.size():
		if absf(scales[k] - Settings.render_scale) < 0.02:
			idx = k
	_cycler(p, tr("Render scale"), ["50%", "67%", "75%", "85%", "100%"], idx, func(i: int) -> void:
		Settings.render_scale = scales[i]
		Settings.apply_display(), tr("Lower for speed. Only the 3D view gets softer."))
	_section(p, tr("Display"))
	_toggle(p, tr("Fullscreen"), Settings.fullscreen, func(v: bool) -> void:
		Settings.fullscreen = v
		Settings.apply_display())
	_toggle(p, tr("V-Sync"), Settings.vsync, func(v: bool) -> void:
		Settings.vsync = v
		Settings.apply_display(), tr("Helps stop the picture tearing when you turn."))
	if offer_speed_test:
		var go := _value_button()
		go.text = tr("Start the test")
		go.pressed.connect(func() -> void: speed_test_requested.emit())
		_row(p, tr("Speed test"), go, tr("Lumi takes a short walk to test performance."))


func _build_controls(p: VBoxContainer) -> void:
	_section(p, tr("Keys and buttons"))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	var h0 := UITheme.label(tr("Pick a key or button to edit."), HINT_PX, UITheme.MUTED)
	h0.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(h0)
	for t: String in [tr("KEYBOARD / MOUSE"), tr("CONTROLLER")]:
		var h := UITheme.label(t, 12, UITheme.MUTED)
		h.custom_minimum_size = Vector2(BIND_W, 0)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_child(h)
	var over_clear := Control.new()
	over_clear.custom_minimum_size = Vector2(CLEAR_W, 0)
	head.add_child(over_clear)
	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_left", 6)
	hm.add_theme_constant_override("margin_right", 8)
	hm.add_child(head)
	p.add_child(hm)
	for e: Array in Settings.REBINDABLE.filter(func(row: Array) -> bool: return row[0] not in Settings.QUIET):
		_binding_row(p, e[0], tr(e[1]))
	_bind_warning = UITheme.label("", HINT_PX, ColorblindPalette.DANGER)
	_bind_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(_bind_warning)
	var reset := _value_button()
	reset.text = tr("Reset bindings")
	reset.pressed.connect(func() -> void:
		_end_capture()
		Settings.reset_bindings()
		Settings.save_settings()
		_refresh_bindings()
		_say(tr("Every key and button is back to normal."), UITheme.ICE)
		Audio.play("click", 0.9, -8.0))
	_row(p, tr("Key assignments"), reset, tr("Resets keyboard, mouse and controller bindings."))
	_refresh_bindings()
	_cycler(p, tr("Button prompts"), PadGlyphs.STYLE_NAMES.map(func(n: String) -> String: return tr(n)), Settings.glyph_style, func(i: int) -> void:  # [deck]
		Settings.glyph_style = i
		_refresh_bindings(), tr("Automatic matches your controller’s buttons."))
	_section(p, tr("Camera"))
	_mouse_slider = _slider(p, tr("Mouse sensitivity"), Settings.mouse_sensitivity, 0.001, 0.008, 0.00025,
		func(v: float) -> String: return "x%.1f" % (v / 0.0035),
		func(v: float) -> void: Settings.mouse_sensitivity = v)
	_stick_slider = _slider(p, tr("Stick look speed"), Settings.stick_sensitivity, 0.5, 2.0, 0.1,  # [deck]
		func(v: float) -> String: return "x%.1f" % v,
		func(v: float) -> void: Settings.stick_sensitivity = v)
	_toggle(p, tr("Reverse up and down"), Settings.invert_y, func(v: bool) -> void: Settings.invert_y = v)
	_toggle(p, tr("Mouse smoothing"), Settings.mouse_smoothing, func(v: bool) -> void: Settings.mouse_smoothing = v,
		tr("Smoother mouse look, slight delay."))
	AccessRows.camera(self, p)
	_fold_button = _value_button()
	_fold_button.pressed.connect(func() -> void:
		_unfold(not _fold_open)
		Audio.play("click", 1.0, -8.0))
	_row(p, tr("More controls"), _fold_button, tr("Extra keys, menus, robot orders and photos."))
	_fold = VBoxContainer.new()
	_fold.add_theme_constant_override("separation", 4)
	p.add_child(_fold)
	_unfold(_fold_open)


## The rest of the controls. Few keys are shown (Lucas, 23 Dec): these are named nowhere else.
func _unfold(on: bool) -> void:
	_end_capture()
	_fold_open = on
	_fold_button.text = tr("Hide") if on else tr("Show")
	for c: Node in _fold.get_children():
		_fold.remove_child(c)
		c.queue_free()
	for action: String in Settings.QUIET + Settings.LOOK + Settings.MENU + Settings.COMMAND + Settings.PHOTO:
		_bind_buttons.erase(action)
	if on:
		for group: Array in [[tr("In play"), Settings.QUIET + Settings.LOOK], [tr("In menus"), Settings.MENU],
				[tr("Robot orders"), Settings.COMMAND], [tr("Photo mode"), Settings.PHOTO]]:
			_section(_fold, group[0])
			for action: String in group[1]:
				_binding_row(_fold, action, Settings.display_name(action))
		_refresh_bindings()
	if _back:  # not while the panel is being built: it links its rows itself
		_link_focus()


func _binding_row(p: VBoxContainer, action: String, title: String) -> void:
	var row := PanelContainer.new()
	var idle: StyleBoxFlat = _row_box(false)
	var lit: StyleBoxFlat = _row_box(true)
	row.custom_minimum_size.y = ROW_H - 4.0
	row.add_theme_stylebox_override("panel", idle)
	p.add_child(row)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	row.add_child(hb)
	var l := UITheme.label(title, 17)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long name must not push the panel off a small screen
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(l)
	var btns: Array[Button] = []
	for pad: bool in [false, true]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(BIND_W, 34)
		Inst.tab(b, false)
		b.add_theme_font_size_override("font_size", 15)
		b.pressed.connect(_begin_capture.bind(action, pad))
		b.focus_entered.connect(func() -> void:
			row.add_theme_stylebox_override("panel", lit)
			_show_row.call_deferred(row))
		b.focus_exited.connect(func() -> void: row.add_theme_stylebox_override("panel", idle))
		hb.add_child(b)
		btns.append(b)
	btns[0].set_meta("row_ctl", true)
	btns[0].focus_neighbor_right = btns[0].get_path_to(btns[1])
	btns[1].focus_neighbor_left = btns[1].get_path_to(btns[0])
	if Settings.can_be_empty(action):
		var clear := Button.new()
		clear.text = tr("Clear", "remove a key")
		clear.tooltip_text = tr("Clears this action's key and button.")
		clear.custom_minimum_size = Vector2(CLEAR_W, 34)
		Inst.tab(clear, false)
		clear.add_theme_stylebox_override("focus", FocusRing.empty_box())
		clear.set_meta("own_focus_ring", true)
		clear.add_theme_font_size_override("font_size", 13)
		clear.pressed.connect(clear_binding.bind(action))
		clear.focus_entered.connect(func() -> void:
			row.add_theme_stylebox_override("panel", lit)
			_show_row.call_deferred(row))
		clear.focus_exited.connect(func() -> void: row.add_theme_stylebox_override("panel", idle))
		hb.add_child(clear)
		btns[1].focus_neighbor_right = btns[1].get_path_to(clear)
		clear.focus_neighbor_left = clear.get_path_to(btns[1])
	else:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(CLEAR_W, 0)
		hb.add_child(gap)
	_bind_buttons[action] = btns


## Controls keeps its rows while the player changes the look on Accessibility.
func _sync_binding_marks() -> void:
	if _binding_marks != Settings.show_shapes():
		_refresh_bindings()


func _refresh_bindings() -> void:
	_binding_marks = Settings.show_shapes()
	var conf: Dictionary = Settings.conflicts()
	for action: String in _bind_buttons:
		var btns: Array = _bind_buttons[action]
		for k: int in 2:
			var b: Button = btns[k]
			var pad: bool = k == 1
			# Start fresh even during capture. A previous underline must not stay when pressed.
			Inst.tab(b, false)
			b.add_theme_stylebox_override("focus", FocusRing.empty_box())
			b.set_meta("own_focus_ring", true)
			if action == _capture_action and pad == _capture_pad:
				b.text = "%s  %d" % [tr("press a button…") if pad else tr("press a key…"), _capture_left()]
				_ink(b, UITheme.GOLD)
				b.add_theme_stylebox_override("normal", Inst.box(Color("0b1f2b"), Color(UITheme.GOLD, 0.8), 1, 8))
				b.add_theme_stylebox_override("hover", b.get_theme_stylebox("normal"))
				b.tooltip_text = ""
				continue
			var ev: InputEvent = Settings.binding(action, pad)
			b.text = _input_name(ev, pad)  # [deck]
			# Alternatives (e.g. arrow keys next to WASD) in the tooltip.
			var alts: Array[String] = []
			for o: InputEvent in InputMap.action_get_events(action):
				if Settings.is_pad_event(o) == pad and o != ev:
					alts.append(Settings.event_label(o))
			b.tooltip_text = (tr("Also: %s") % ", ".join(alts)) if not alts.is_empty() else ""
			var clash: bool = false
			for other: String in conf.get(action, []):
				for o: InputEvent in InputMap.action_get_events(action):
					if Settings.is_pad_event(o) == pad and Settings.find_conflict(action, o) == other:
						clash = true
			var own := _is_own(action, ev, pad)
			var col: Color = ColorblindPalette.DANGER if clash else (UITheme.CHOSEN_INK if own else UITheme.CREAM)
			_ink(b, col)
			if _binding_marks and (own or clash):
				# Inst.tab gives each button fresh boxes. Pressed shares hover.
				for frame: String in ["normal", "hover"]:
					var box := b.get_theme_stylebox(frame) as StyleBoxFlat
					box.border_color = col
					box.border_width_bottom = 3
					if clash:
						box.border_width_top = 3
	if _bind_warning:
		var lines: Array[String] = []
		var seen: Dictionary = {}
		for action: String in conf:
			for other: String in conf[action]:
				var key: String = "|".join([action, other] if action < other else [other, action])
				if seen.has(key):
					continue
				seen[key] = true
				var shared: String = ""
				for o: InputEvent in InputMap.action_get_events(action):
					if Settings.find_conflict(action, o) == other:
						shared = _input_name(o, Settings.is_pad_event(o))
						break
				lines.append(tr("%s does both %s and %s. Change one.") % [shared, Settings.display_name(action), Settings.display_name(other)])
		_bind_warning.text = "\n".join(lines)
		_bind_warning.visible = not lines.is_empty()


## Every state of a key box in one colour (hover and focus kept the plain one: a clash looked fine
## while it was chosen).
static func _ink(b: Button, col: Color) -> void:
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, col)


## What a key box says: "Left click" and not "LMB".
func _input_name(ev: InputEvent, pad: bool) -> String:
	if ev == null:
		return "—"
	var mb := ev as InputEventMouseButton
	if mb:
		match mb.button_index:
			MOUSE_BUTTON_LEFT: return tr("Left click")
			MOUSE_BUTTON_RIGHT: return tr("Right click")
			MOUSE_BUTTON_MIDDLE: return tr("Middle click")
	return PadGlyphs.event_name(ev) if pad else Settings.event_label(ev)


## The player changed this box (the key or the controller button, each for itself).
static func _is_own(action: String, ev: InputEvent, pad: bool) -> bool:
	if ev == null or not Settings.is_rebound(action):
		return false
	for d: InputEvent in Settings._defaults.get(action, []):
		if Settings.is_pad_event(d) == pad:
			return not Settings.same_event(d, ev)
	return true


## Whole seconds until a waiting box gives up.
func _capture_left() -> int:
	return ceili(CAPTURE_TIMEOUT - _capture_t)


func _begin_capture(action: String, pad: bool) -> void:
	_reset_prompt(false)
	_capture_action = action
	_capture_pad = pad
	_capture_t = 0.0
	_capture_held = Settings.pushed_axes()
	_back_down = null
	_back_t = 0.0
	_refresh_bindings()
	_say(tr("Press the controller button for %s. Wait to keep the old one.") % Settings.display_name(action) + " " + tr("Hold %s to cancel.") % Settings.glyph("ui_cancel") if pad \
		else tr("Press the key for %s. Esc keeps the old one.") % Settings.display_name(action), UITheme.GOLD)
	Audio.play("click", 1.1, -8.0)


func _end_capture() -> void:
	if _capture_action == "":
		return
	_capture_action = ""
	_back_down = null
	_refresh_bindings()
	_say(tr("Nothing changed."))


func _process(delta: float) -> void:
	if _capture_action == "":
		return
	var left: int = _capture_left()
	_capture_t += delta
	if _back_down:
		_back_t += delta
	if _capture_left() != left:
		_refresh_bindings()
	if _capture_t > CAPTURE_TIMEOUT or _back_t >= HOLD_TO_CANCEL:
		_end_capture()


## Rebind capture: grabs the next key / mouse button (keyboard slot) or pad button / stick /
## trigger (controller slot) before the GUI sees it. Esc cancels, except on the rows it belongs to.
func _input(event: InputEvent) -> void:
	var jm := event as InputEventJoypadMotion
	if jm != null and _bound_axis == Vector2i(jm.device, jm.axis):
		if absf(jm.axis_value) >= Settings.TRIGGER_DEADZONE:
			# The rest of the pull that was bound a moment ago: with Pause on it, it shut Settings.
			get_viewport().set_input_as_handled()
			return
		_bound_axis = Vector2i(-1, -1)  # let go: this event goes on, so that nothing takes it for held
	if _capture_action == "" or not is_open:
		return
	if event is InputEventAction:  # a held stick repeating (MenuNav) would walk off the waiting slot
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and KeyNames.code_of(event as InputEventKey) == KEY_ESCAPE \
			and (_capture_pad or _capture_action not in ["pause", "ui_cancel"]):
		if event.is_pressed():
			_end_capture()
		get_viewport().set_input_as_handled()
		return
	if _capture_t < 0.15 or event is InputEventMouseMotion:
		return
	var got: InputEvent = null
	if _capture_pad:
		if event is InputEventJoypadButton:
			var button := event as InputEventJoypadButton
			if _back_down:
				# The Back button waits for its release: a tap binds it, a long press cancels.
				if not button.pressed and button.button_index == _back_down.button_index:
					got = Settings._joy(button.button_index)
			elif button.pressed and button.is_action("ui_cancel"):
				_back_down = button
				_back_t = 0.0
			elif button.pressed:
				got = Settings._joy(button.button_index)
		elif event is InputEventJoypadMotion:
			var motion := event as InputEventJoypadMotion
			var axis := "%d:%d" % [motion.device, motion.axis]
			if absf(motion.axis_value) < 0.3:
				_capture_held.erase(axis)
				return  # the menus must see the stick come back too
			elif absf(motion.axis_value) > 0.6 and not _capture_held.has(axis):
				got = Settings._axis(motion.axis, signf(motion.axis_value))
				_bound_axis = Vector2i(motion.device, motion.axis)
		elif (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
			# keyboard / mouse while waiting for a pad button: cancel. A left click on another slot,
			# row, tab or Back also does what it says (it was swallowed: the first click after a
			# controller slot did nothing). The wheel scrolls the list and the slot keeps waiting.
			var click := event as InputEventMouseButton
			if click and _is_wheel(click):
				return
			var passes: bool = click != null and click.button_index == MOUSE_BUTTON_LEFT and not _on_capture_slot()
			_end_capture()
			if not passes:
				get_viewport().set_input_as_handled()
			return
	else:
		if event is InputEventKey and event.is_pressed() and not (event as InputEventKey).echo:
			var k := InputEventKey.new()
			var src: InputEventKey = event
			k.physical_keycode = src.physical_keycode if src.physical_keycode != KEY_NONE else src.keycode
			got = k
		elif event is InputEventMouseButton and event.is_pressed():
			if _is_wheel(event as InputEventMouseButton) and not (_capture_action in ["zoom_in", "zoom_out"] and _on_capture_slot()):
				return  # scrolling the list while a slot waits: the wheel took E (or W) away, Reset alone gave it back
			if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not _on_capture_slot():
				_end_capture()  # a click on another slot or button does what it says: it bound the click (E gone, Scoop's button shared)
				return
			if _capture_action in Settings.COMMAND or _capture_action in Settings.PHOTO:
				_end_capture()  # in those two views the mouse points and drags
				get_viewport().set_input_as_handled()
				return
			var mb := InputEventMouseButton.new()
			mb.button_index = (event as InputEventMouseButton).button_index
			got = mb
		elif event is InputEventJoypadButton and event.is_pressed():
			# A controller has no key to give: its button calls the wait off, as a key does on a controller
			# slot. (The rows start on the keyboard's column, and A there left the controller dead for 8 s.)
			_end_capture()
	if got == null:
		if _capture_pad or Settings.is_pad_event(event) or event is InputEventKey:
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	var action: String = _capture_action
	var btn: Button = _bind_buttons[action][1 if _capture_pad else 0]
	_capture_action = ""
	_back_down = null
	apply_binding(action, got)
	btn.grab_focus()


## The mouse is over the slot that waits for a key (a left click there binds the left button).
func _on_capture_slot() -> bool:
	var btn: Button = _bind_buttons[_capture_action][1 if _capture_pad else 0]
	var h: Control = get_viewport().gui_get_hovered_control()
	return h != null and (h == btn or btn.is_ancestor_of(h))


static func _is_wheel(mb: InputEventMouseButton) -> bool:
	return mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]


## Binds `ev` to `action` (primary binding of its kind), saves, and refreshes the rows. What had it
## before takes the old one in exchange (Settings.bind), and the line at the bottom says so.
func apply_binding(action: String, ev: InputEvent) -> void:
	var done: Dictionary = Settings.bind(action, ev)
	Settings.save_settings()
	_refresh_bindings()
	_say_bound(action, ev, done)
	Audio.play("click" if done["ok"] else "buzz", 1.2, -8.0)


## The line at the bottom says what the new key did: where the old one went, or why it was not possible.
func _say_bound(action: String, ev: InputEvent, done: Dictionary) -> void:
	var key: String = _input_name(ev, Settings.is_pad_event(ev))
	var why: String = done["why"]
	if why != "":
		if Settings._bound(why, ev) and why not in Settings._set_of(action):
			_say(tr("%s is already %s there. Choose another one.") % [key, Settings.display_name(why)], ColorblindPalette.DANGER)
		else:
			_say(tr("%s would be left without a button. Give it another one first.") % Settings.display_name(why), ColorblindPalette.DANGER)
		return
	var others: String = ", ".join(PackedStringArray((done["others"] as Array).map(func(other: String) -> String: return Settings.display_name(other))))
	if others == "":
		_say(tr("%s: now on %s.") % [Settings.display_name(action), key], UITheme.ICE)
	elif done["got"]:
		_say(tr("%s was used by %s, which is on %s now.") % [key, others, _input_name(done["got"], Settings.is_pad_event(done["got"]))], UITheme.ICE)
	else:
		_say(tr("%s is not used by %s any more.") % [key, others], UITheme.ICE)


## Both the key and the button go; one of them alone is a matter of choosing the other again.
func clear_binding(action: String) -> void:
	_end_capture()
	for pad: bool in [false, true]:
		Settings.clear_binding(action, pad)
	_reset_prompt(false)
	Settings.save_settings()
	_refresh_bindings()
	Audio.play("click", 0.9, -8.0)


func _build_gameplay(p: VBoxContainer) -> void:
	# [l10n] Language picker: System default, English, sample languages, Pseudo (test).
	_section(p, tr("Language"))
	_language_row(p)
	# [a11y] Reduced motion is on Accessibility > Motion.
	_section(p, tr("Interface"))
	# [v6screens] No "Number format" (the HUD, the workbench and the map never used it) and no
	# "Best-value tags" (the workbench lists have no upgrade cards to tag): options that did nothing.
	_toggle(p, tr("Show control hints"), Settings.show_control_hints, func(on: bool) -> void:
		Settings.show_control_hints = on, tr("The small list of keys in the corner while you play."))
	_toggle(p, tr("Lumi and Juno's chats"), Settings.companion_chats, func(on: bool) -> void:
		Settings.companion_chats = on, tr("Chat bubbles also need subtitles turned on."))
	_cycler(p, tr("HUD"), [tr("Full", "HUD mode"), tr("Minimal"), tr("Hidden")], Settings.hud_mode, func(i: int) -> void:  # [hud]
		Settings.hud_mode = i, tr("Minimal fades extras. Hidden keeps prompts."))
	_section(p, tr("Camera"))
	_slider(p, tr("Field of view"), Settings.fov, 50.0, 90.0, 1.0,
		func(v: float) -> String: return "%d°" % roundi(v),
		func(v: float) -> void: Settings.fov = v, tr("Raise this to see more to either side."))
	_slider(p, tr("Camera shake"), Settings.shake_intensity, 0.0, 1.0, 0.05, _pct,
		func(v: float) -> void: Settings.shake_intensity = v, tr("Lower this if camera shake makes you dizzy."))
	_section(p, tr("About"))
	var lic := _value_button()
	lic.text = tr("Read")
	lic.pressed.connect(open_licenses)
	_licenses_btn = lic
	_row(p, tr("Licenses"), lic, tr("Engine, fonts, models and textures."))


var _licenses_btn: Button


## The notices the game has to carry, over this panel. Back or Esc returns to the row.
func open_licenses() -> void:
	if _licenses != null:
		return
	_licenses = LicensesPage.new()
	add_child(_licenses)
	_licenses.closed.connect(func() -> void:
		_licenses.queue_free()
		_licenses = null
		if is_instance_valid(_licenses_btn) and _licenses_btn.is_visible_in_tree():
			_licenses_btn.grab_focus())


## [a11y] Every accessibility option in one place, each with a line on what it does. Every change
## shows at once on the whole interface (this panel included): text sizes, the subtitle sample
## below its rows, and the colour samples under Colour-blind mode.
func _build_access(p: VBoxContainer) -> void:
	_section(p, tr("Text"))
	var tidx: int = 0
	for k: int in Settings.TEXT_SCALES.size():
		if absf(Settings.TEXT_SCALES[k] - Settings.text_scale) < 0.02:
			tidx = k
	_cycler(p, tr("Text size"), Settings.TEXT_SCALES.map(func(v: float) -> String: return "%d%%" % roundi(v * 100.0)), tidx, func(i: int) -> void:
		Settings.text_scale = Settings.TEXT_SCALES[i], tr("Text and interface scale together up to 150%."))
	var idx: int = 2
	for k: int in UI_SCALES.size():
		if absf(UI_SCALES[k] - Settings.ui_scale) < 0.02:
			idx = k
	var names: Array = UI_SCALES.map(func(v: float) -> String: return "%d%%" % roundi(v * 100.0))
	_cycler(p, tr("Interface scale"), names, idx, func(i: int) -> void:
		Settings.ui_scale = UI_SCALES[i]
		Settings.apply_ui_scale(), tr("Size of menus, HUD and subtitles."))
	AccessRows.hud_size(self, p)
	_section(p, tr("Subtitles"))
	_toggle(p, tr("Subtitles"), Settings.subtitles_enabled, func(v: bool) -> void: Settings.subtitles_enabled = v,
		tr("Shows WREN’s words and story captions. Chats need this too."))
	_cycler(p, tr("Subtitle size"), [tr("Small"), tr("Medium"), tr("Large"), tr("Extra large")], Settings.subtitle_size, func(i: int) -> void:
		Settings.subtitle_size = i)
	_cycler(p, tr("Subtitle backing"), [tr("None"), tr("Soft"), tr("Solid")], Settings.subtitle_backing, func(i: int) -> void:
		Settings.subtitle_backing = i, tr("The dark band behind subtitle text."))
	p.add_child(SubtitleSample.new())
	AccessRows.subtitles(self, p)
	_section(p, tr("Colour"))
	_cycler(p, tr("Colour-blind mode"), ColorblindPalette.MODE_NAMES.map(func(n: String) -> String: return tr(n)), Settings.colorblind_mode, func(i: int) -> void:
		Settings.colorblind_mode = i, tr("Compare the colours in the sample below."))
	p.add_child(ColourSample.new())
	AccessRows.shapes(self, p)
	_section(p, tr("Motion"))
	_toggle(p, tr("Reduced motion"), Settings.reduced_motion, func(v: bool) -> void: Settings.reduced_motion = v,
		tr("Try this for motion sickness. It steadies the camera and reduces flashes."))
	AccessRows.motion(self, p)
	AccessRows.holding(self, p)
	AccessRows.help(self, p)


# --- Row widgets ----------------------------------------------------------------------

func _pct(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


func _section(p: VBoxContainer, text: String) -> void:
	var l := UITheme.label(text.to_upper(), 13, Color(UITheme.ICE, 0.85))
	l.add_theme_font_override("font", UITheme.face("semibold", 1))
	if p.get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 8)
		p.add_child(gap)
	p.add_child(l)


## A row's box: a hairline under it, or cyan glass while its control has the focus.
static func _row_box(on: bool) -> StyleBoxFlat:
	var sb: StyleBoxFlat = Inst.box(Inst.SHELL if on else Color.TRANSPARENT, Color(UITheme.ICE, 0.45 if on else 0.14), 1 if on else 0, 6)
	sb.border_width_bottom = 1
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


## A row: label (and optional hint) on the left, the control on the right. The row lights up
## while its control has focus. Returns the hint's label (null without one).
func _row(p: VBoxContainer, text: String, ctl: Control, hint: String = "", focus_ctl: Control = null) -> Label:
	var row := PanelContainer.new()
	var idle: StyleBoxFlat = _row_box(false)
	var lit: StyleBoxFlat = _row_box(true)
	row.custom_minimum_size.y = ROW_H
	row.add_theme_stylebox_override("panel", idle)
	p.add_child(row)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	row.add_child(hb)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 0)
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(lv)
	var tl: Label = UITheme.label(text, 17)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # [v6screens] long names wrap instead of pushing the panel off a small screen
	lv.add_child(tl)
	var h: Label = null
	if hint != "":
		h = UITheme.label(hint, HINT_PX, UITheme.MUTED)
		h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(h)
	ctl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ctl)
	var f: Control = focus_ctl if focus_ctl else ctl
	f.set_meta("row_ctl", true)
	f.set_meta("own_focus_ring", true)  # [v6screens] the whole row lights up (tools/ui_audit.gd)
	f.focus_entered.connect(func() -> void:
		row.add_theme_stylebox_override("panel", lit)
		_show_row.call_deferred(row))
	f.focus_exited.connect(func() -> void: row.add_theme_stylebox_override("panel", idle))
	return h


## The whole row in view, not only its slider (the list follows the focused control alone: the top
## of the first row was cut on a small screen). The first row brings its section's name along.
func _show_row(row: Control) -> void:
	if _scroll == null or not is_instance_valid(row) or not row.is_visible_in_tree() or not _scroll.is_ancestor_of(row):
		return
	if row.position.y < 64.0:
		_scroll.scroll_vertical = 0
	else:
		_scroll.ensure_control_visible(row)


func _value_button() -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(ROW_W, 36)
	Inst.tab(b,false)
	b.add_theme_font_size_override("font_size", 15)
	return b


## A value picker: press (or right) for next, left for previous. One focus stop per row.
func _cycler(p: VBoxContainer, text: String, options: Array, index: int, cb: Callable, hint: String = "") -> Label:
	var b: Button = _value_button()
	_draw_arrows(b)
	var state: Array[int] = [clampi(index, 0, options.size() - 1)]
	var show_: Callable = func() -> void: b.text = str(options[state[0]])
	var step: Callable = func(d: int) -> void:
		state[0] = wrapi(state[0] + d, 0, options.size())
		show_.call()
		cb.call(state[0])
		Settings.save_settings()
		Audio.play("click", 1.0 + 0.05 * d, -8.0)
	show_.call()
	# A click on the left third, where the ‹ is, goes back. Read as the mouse is let go, and gone with
	# that same event: a press dragged off the button left it set, and the next Enter / A went back.
	var by_click: Array[int] = [1]
	b.pressed.connect(func() -> void: step.call(by_click[0]))
	b.button_up.connect(func() -> void: by_click[0] = 1)
	b.gui_input.connect(func(e: InputEvent) -> void:
		var click := e as InputEventMouseButton
		if click and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
			by_click[0] = -1 if click.position.x < b.size.x / 3.0 else 1
		elif e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right"):
			if Settings.just_pressed(e, "ui_left"):
				step.call(-1)
			elif Settings.just_pressed(e, "ui_right"):
				step.call(1)
			b.accept_event())  # also the rest of a stick's push, or the focus walks off the row
	return _row(p, text, b, hint)


## The arrows of a value picker, at the ends of its box, so they stay put while the value changes.
static func _draw_arrows(b: Button) -> void:
	for k: String in ["normal", "hover", "pressed"]:  # the value keeps clear of them
		var sb: StyleBox = b.get_theme_stylebox(k)
		sb.content_margin_left = 28
		sb.content_margin_right = 28
	b.draw.connect(func() -> void:
		var y: float = roundf(b.size.y * 0.5)
		var col := Color(UITheme.ICE, 1.0 if b.is_hovered() or b.has_focus() else 0.7)
		for side: float in [-1.0, 1.0]:
			var x: float = 16.0 if side < 0.0 else b.size.x - 16.0
			b.draw_polyline(PackedVector2Array([Vector2(x - 2.5 * side, y - 5.0), Vector2(x + 2.5 * side, y), Vector2(x - 2.5 * side, y + 5.0)]), col, 1.8, true))


func _toggle(p: VBoxContainer, text: String, value: bool, cb: Callable, hint: String = "") -> void:
	var b: Button = _value_button()
	b.toggle_mode = true
	b.button_pressed = value
	HoloFrame.compact(b)
	b.custom_minimum_size.x = 94
	b.add_theme_stylebox_override("hover_pressed",b.get_theme_stylebox("pressed"))
	var show_: Callable = func(v: bool) -> void:
		b.text = tr("On") if v else tr("Off")
		b.set_meta("selected",v)
		b.queue_redraw()
	show_.call(value)
	b.toggled.connect(func(v: bool) -> void:
		show_.call(v)
		cb.call(v)
		Settings.save_settings()
		Audio.play("click", 1.1 if v else 0.9, -8.0))
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right"):
			b.button_pressed = e.is_action_pressed("ui_right")
			b.accept_event())
	_row(p, text, b, hint)


func _slider(p: VBoxContainer, text: String, value: float, lo: float, hi: float, step: float, fmt: Callable, cb: Callable, hint: String = "") -> HSlider:
	var hb := HBoxContainer.new()
	hb.custom_minimum_size = Vector2(ROW_W, 36)
	hb.add_theme_constant_override("separation", 10)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(0, 30)
	s.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	s.add_theme_stylebox_override("grabber_area", UITheme.box(Color(UITheme.ICE, 0.85), Color.TRANSPARENT, 0, 1, 2))
	s.add_theme_stylebox_override("grabber_area_highlight", UITheme.box(UITheme.ICE, Color.TRANSPARENT, 0, 1, 2))
	hb.add_child(s)
	var val := UITheme.label(fmt.call(value), 15, UITheme.CREAM)
	val.custom_minimum_size = Vector2(52, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(val)
	s.value_changed.connect(func(v: float) -> void:
		val.text = fmt.call(v)
		cb.call(v)
		Settings.save_settings())
	s.set_meta("text", fmt)
	_row(p, text, hb, hint, s)
	return s


# --- [v1menu] Quality preset changes, applied once the player stops cycling ----------------
# Each preset change makes the renderer rebuild GPU pipelines (MSAA, TAA, SDFGI, shadow filter),
# a stall of up to seconds on a cold driver cache. Cycling Low -> Ultra used to pay it on every
# click; now the label changes at once and the preset applies QUALITY_SETTLE_S after the last click.

const QUALITY_SETTLE_S: float = 0.45
var _quality_timer: Timer
var _tabs_row: HBoxContainer
var _quality_applied: int = -1


func _queue_quality(i: int) -> void:
	if _quality_applied < 0:
		_quality_applied = Settings.quality
	Settings.set_quality_manual(i)
	if _quality_timer == null:
		_quality_timer = Timer.new()
		_quality_timer.one_shot = true
		_quality_timer.process_mode = Node.PROCESS_MODE_ALWAYS  # the pause menu pauses the tree
		_quality_timer.timeout.connect(_apply_quality_now)
		add_child(_quality_timer)
	_quality_timer.start(QUALITY_SETTLE_S)


func _apply_quality_now() -> void:
	if _quality_timer:
		_quality_timer.stop()
	if _quality_applied < 0 or Settings.quality == _quality_applied:
		_quality_applied = -1
		return
	_quality_applied = -1
	Settings.apply_quality_to_tree(get_tree().current_scene)


# --- [a11y] Live samples on the Accessibility tab ---------------------------------------------

## The subtitle bar as it will look: the speaker's name, a sample line, the chosen size and backing.
class SubtitleSample extends PanelContainer:
	var _pill: PanelContainer
	var _tag: Label
	var _text: Label

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 96)
		# A slice of daylight over ground behind it, so the backing has something to hold against.
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.52, 0.56, 1.0])
		g.colors = PackedColorArray([Color("7fa3ad"), Color("b3bfb8"), Color("6d6f62"), Color("4c4f47")])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.width = 8
		tex.height = 96
		tex.fill_to = Vector2(0, 1)
		var view := StyleBoxTexture.new()
		view.texture = tex
		view.set_content_margin_all(12)
		add_theme_stylebox_override("panel", view)
		var sky := CenterContainer.new()
		sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(sky)
		_pill = PanelContainer.new()
		_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sky.add_child(_pill)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pill.add_child(row)
		_tag = UITheme.label(tr("WREN"), 12, Color(0.5, 0.86, 1.0))
		_tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_tag.set_meta(&"a11y_text_fixed", true)
		row.add_child(_tag)
		_text = UITheme.label(Subtitles.wrap_two(tr("Carry your bale to the scale by the bin.")), 19, Color(0.95, 0.94, 0.9))
		_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_text.set_meta(&"a11y_text_fixed", true)
		row.add_child(_text)
		_refresh()
		Settings.changed.connect(_refresh)

	func _exit_tree() -> void:
		if Settings.changed.is_connected(_refresh):
			Settings.changed.disconnect(_refresh)

	func _refresh() -> void:
		var sz: Array[int] = Subtitles.font_sizes()
		_tag.add_theme_font_size_override("font_size", sz[0])
		_text.add_theme_font_size_override("font_size", sz[1])
		_pill.add_theme_stylebox_override("panel", Subtitles.backing_style(Settings.subtitle_backing))
		Subtitles.style_text(_text, Settings.subtitle_backing)
		Subtitles.style_text(_tag, Settings.subtitle_backing)
		modulate.a = 1.0 if Settings.subtitles_enabled else 0.45


## The four meaning colours with their names and shapes, drawn in the art's colours: the interface
## remap shows them as the chosen colour-blind mode has them.
class ColourSample extends HBoxContainer:
	# l10n:begin
	const ITEMS: Array = [["next", "Next step"], ["danger", "Can't / danger"], ["clean", "Clean"], ["lumi", "Lumi"]]
	# l10n:end

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		alignment = BoxContainer.ALIGNMENT_CENTER
		add_theme_constant_override("separation", 22)
		for it: Array in ITEMS:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 7)
			hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var mark := MeaningMark.new()
			mark.role = StringName(it[0])
			hb.add_child(mark)
			var col: Color = ColorblindPalette.role_color(StringName(it[0]), ColorblindPalette.Mode.OFF)
			hb.add_child(UITheme.label(tr(it[1]), 14, col))
			add_child(hb)


## A small swatch with the shape that goes with its meaning: an arrow (next), a cross (no), a tick
## (clean), a dot (Lumi). Shapes carry the meaning when colours do not.
class MeaningMark extends Control:
	var role: StringName = &"next"

	func _ready() -> void:
		custom_minimum_size = Vector2(22, 22)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var col: Color = ColorblindPalette.role_color(role, ColorblindPalette.Mode.OFF)
		var c: Vector2 = size * 0.5
		var r: float = minf(size.x, size.y) * 0.5 - 1.0
		draw_circle(c, r, Color(col, 0.18))
		draw_arc(c, r, 0.0, TAU, 28, col, 1.5, true)
		var k: float = r * 0.45
		match role:
			&"next":
				draw_polyline(PackedVector2Array([c + Vector2(-k * 0.5, -k), c + Vector2(k * 0.6, 0), c + Vector2(-k * 0.5, k)]), col, 2.0, true)
			&"danger":
				draw_line(c + Vector2(-k, -k), c + Vector2(k, k), col, 2.0, true)
				draw_line(c + Vector2(-k, k), c + Vector2(k, -k), col, 2.0, true)
			&"clean":
				draw_polyline(PackedVector2Array([c + Vector2(-k, 0), c + Vector2(-k * 0.25, k * 0.75), c + Vector2(k, -k * 0.7)]), col, 2.0, true)
			_:
				draw_circle(c, k * 0.7, col)

class_name SettingsPanel
extends Control
## Reusable settings screen (title menu and pause menu). [ui2] Opens on Basics (volume, quality,
## fullscreen, sensitivity, language); "More settings" reveals the full tabs: Audio, Graphics,
## Controls, Gameplay, Accessibility. Controls holds key / controller rebinding (stored by Settings).
## Every change is applied immediately and written with Settings.save_settings().
## Controller: up/down moves between rows, left/right changes a value, Q/E or the shoulders switch
## tabs, B / Esc closes.

signal closed

const TABS: Array[String] = ["Basics", "Audio", "Graphics", "Controls", "Gameplay", "Accessibility"]  # l10n
const ROW_W: float = 320.0  # [menus] the control column
const BIND_W: float = 190.0
## Seconds a rebind capture waits before giving up (pad-only players have no Esc).
const CAPTURE_TIMEOUT: float = 8.0
const UI_SCALES: Array[float] = [0.8, 0.9, 1.0, 1.1, 1.25, 1.4, 1.5]

## Darken whatever is behind the panel (off when the host already dims).
var dim_background: bool = true
var is_open: bool = false

var _tab_buttons: Array[Button] = []
var _pages: Array[VBoxContainer] = []
var _tab: int = 0
var _scroll: ScrollContainer
var _back: Button
var _panel: PanelContainer
## action -> [keyboard Button, pad Button]
var _bind_buttons: Dictionary = {}
var _bind_warning: Label
var _capture_action: String = ""
var _capture_pad: bool = false
var _capture_t: float = 0.0
## [ui2] The full tabs (everything but Basics) show once "More settings" is pressed.
var _more: bool = false
var _tabs_hint: Control
var _back_hint: Control
## [menus] The focus moved by code (the panel opening, a tab switch, a rebuild): no focus sound.
var _quiet_focus: bool = false


## [menus] Layout: a graphite panel with the title and the back hint on top, the tab strip (the
## open tab underlined in amber, the bumper / Q E glyphs at its ends), the rows (labels in one
## column, controls in a ROW_W column) and a fixed footer: the focused row's one-line description
## and Back. Rows carry no hint text of their own any more.
const PANEL_W: float = 900.0
const PAD_X: int = 36
## A row's own inner padding: its label lines up with the title.
const ROW_PAD: int = 14
const ROW_H: float = 44.0
const FADE_S: float = 0.17
var _title: Label
var _desc: Label
var _dim: ColorRect
var _strip: Control
var _fade_tw: Tween
var _head_mc: MarginContainer
var _body_mc: MarginContainer
var _foot_mc: MarginContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UITheme.get_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	if dim_background:
		_dim = ColorRect.new()
		_dim.color = Color(0.02, 0.022, 0.026, 0.6)
		_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(PANEL_W, 0)
	_panel.add_theme_stylebox_override("panel", UITheme.box(Color(UITheme.PLUM, 0.92), UITheme.RUST, 1, 3, 0))
	center.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	_panel.add_child(vb)

	# Header: the title, and how to go back.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	_head_mc = _pad(head, PAD_X, 22, PAD_X, 12)
	vb.add_child(_head_mc)
	_title = UITheme.label(tr("Settings"), 28)
	_title.add_theme_font_override("font", UITheme.face("semibold"))
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	_back_hint = PromptLabel.new(tr("{ui_cancel}  back"), 13)  # [ui5]
	_back_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_back_hint)

	# The tab strip (hidden while only Basics shows): LB / Q, the tabs, RB / E.
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 0)
	_tabs_row = tabs  # [v1menu]
	_strip = _pad(tabs, PAD_X, 0, PAD_X, 0)
	vb.add_child(_strip)
	var prev := PromptGlyph.new("ui_tab_prev", 13)  # [deck] the glyphs follow the device in use
	prev.tint = UITheme.MUTED
	tabs.add_child(prev)
	_tabs_hint = prev
	var lead := Control.new()
	lead.custom_minimum_size = Vector2(4, 0)
	tabs.add_child(lead)
	var group := ButtonGroup.new()
	for i: int in TABS.size():
		var b := Button.new()
		b.text = tr(TABS[i])
		b.toggle_mode = true
		b.button_group = group
		_tab_look(b)
		b.toggled.connect(func(on: bool) -> void:
			if on:
				_show_tab(i))
		b.focus_entered.connect(func() -> void:  # [menus] left / right along the strip opens the tab
			if _more and not b.button_pressed:
				b.button_pressed = true
				if not _quiet_focus:
					UISfx.play(&"tab")  # the tab changed: its sound, not the focus one
			else:
				_nav_sfx()
			_set_desc(""))
		tabs.add_child(b)
		_tab_buttons.append(b)
	var trail := Control.new()
	trail.custom_minimum_size = Vector2(4, 0)
	tabs.add_child(trail)
	var next := PromptGlyph.new("ui_tab_next", 13)
	next.tint = UITheme.MUTED
	tabs.add_child(next)
	vb.add_child(_hair(PAD_X))

	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(0, 400)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	# [menus] follow_focus scrolls inside the range the list had last layout; right after a window
	# or interface-scale change that range lags the rows by a few px, so the bottom row stopped
	# short of the edge (tools/walk_menus.gd). Scroll to the focused row once more a frame later.
	get_viewport().gui_focus_changed.connect(_follow_focus_late)
	_scroll.resized.connect(func() -> void: _follow_focus_late(get_viewport().gui_get_focus_owner()))
	_scroll.add_theme_constant_override("scrollbar_v_separation", 6)
	_thin_scrollbar(_scroll.get_v_scroll_bar())
	_body_mc = _pad(_scroll, PAD_X - ROW_PAD, 10, PAD_X - ROW_PAD, 10)
	vb.add_child(_body_mc)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(stack)
	for i: int in TABS.size():
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 2)
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.add_child(page)
		_pages.append(page)
	_build_all()

	# Footer: what the focused row does, and Back.
	vb.add_child(_hair(PAD_X))
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 24)
	_foot_mc = _pad(foot, PAD_X, 12, PAD_X, 16)
	vb.add_child(_foot_mc)
	_desc = UITheme.label("", 14, UITheme.MUTED)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_desc.custom_minimum_size = Vector2(0, 40)
	foot.add_child(_desc)
	_back = Button.new()
	_back.text = tr("Back")
	_back.custom_minimum_size = Vector2(140, 40)
	_back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_ghost(_back, true)
	_back.pressed.connect(func() -> void:
		UISfx.play(&"back")  # [menus]
		close_panel())
	_back.focus_entered.connect(func() -> void:
		_nav_sfx()
		_set_desc(""))
	foot.add_child(_back)
	_set_desc("")
	_tab_buttons[0].button_pressed = true
	_show_tab(0)
	_set_more(false)
	visible = false
	_fit()
	get_viewport().size_changed.connect(_fit)


func _pad(c: Control, l: int, t: int, r: int, b: int) -> MarginContainer:
	var mc := MarginContainer.new()
	mc.add_theme_constant_override("margin_left", l)
	mc.add_theme_constant_override("margin_top", t)
	mc.add_theme_constant_override("margin_right", r)
	mc.add_theme_constant_override("margin_bottom", b)
	mc.add_child(c)
	return mc


## A 1 px hairline, inset from both sides.
func _hair(inset: int) -> Control:
	var r := ColorRect.new()
	r.color = UITheme.RUST
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mc: MarginContainer = _pad(r, inset, 0, inset, 0)
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return mc


## [menus] A tab: muted words; the open one in cream with a 2 px amber underline on the strip's
## hairline. The focused tab (always the open one) adds a faint plate.
static func _tab_look(b: Button) -> void:
	var rest: StyleBoxFlat = UITheme.box(Color(0, 0, 0, 0), UITheme.GOLD, 0, 0, 0)
	rest.content_margin_left = 12
	rest.content_margin_right = 12
	rest.content_margin_top = 8
	rest.content_margin_bottom = 10
	var on: StyleBoxFlat = rest.duplicate() as StyleBoxFlat
	on.border_width_bottom = 2
	var focus: StyleBoxFlat = on.duplicate() as StyleBoxFlat
	focus.bg_color = Color(1, 1, 1, 0.05)
	focus.corner_radius_top_left = 2
	focus.corner_radius_top_right = 2
	b.add_theme_stylebox_override("normal", rest)
	b.add_theme_stylebox_override("hover", rest)
	b.add_theme_stylebox_override("pressed", on)
	b.add_theme_stylebox_override("hover_pressed", on)
	b.add_theme_stylebox_override("focus", focus)
	b.add_theme_font_override("font", UITheme.face("medium"))
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", UITheme.MUTED)
	b.add_theme_color_override("font_hover_color", UITheme.CREAM)
	b.add_theme_color_override("font_focus_color", UITheme.CREAM)
	for k: String in ["font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, Color(1.0, 0.98, 0.94))


## [menus] A 4 px scroll bar: a faint track, a light grabber.
static func _thin_scrollbar(sb: ScrollBar) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.04)
	track.set_corner_radius_all(2)
	track.content_margin_left = 2
	track.content_margin_right = 2
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(1, 1, 1, 0.2)
	grab.set_corner_radius_all(2)
	grab.content_margin_left = 2
	grab.content_margin_right = 2
	var grab_hi: StyleBoxFlat = grab.duplicate() as StyleBoxFlat
	grab_hi.bg_color = Color(1, 1, 1, 0.34)
	sb.add_theme_stylebox_override("scroll", track)
	sb.add_theme_stylebox_override("scroll_focus", track)
	sb.add_theme_stylebox_override("grabber", grab)
	sb.add_theme_stylebox_override("grabber_highlight", grab_hi)
	sb.add_theme_stylebox_override("grabber_pressed", grab_hi)


## [menus] The footer line: the hint of the focused (or hovered) row, else that changes save.
func _set_desc(hint: String) -> void:
	if _desc == null:
		return
	_desc.text = hint if hint != "" else tr("Changes are saved automatically.")
	_desc.add_theme_color_override("font_color", Color(UITheme.CREAM, 0.8) if hint != "" else UITheme.MUTED)


func _focused_hint() -> String:
	var f: Control = get_viewport().gui_get_focus_owner() if get_viewport() else null
	return str(f.get_meta("row_hint", "")) if f != null and is_ancestor_of(f) else ""


## [menus] Moves the focus with no focus sound (the panel opening, a tab switch, a rebuild).
func _focus_quiet(c: Control) -> void:
	if c == null or not is_instance_valid(c) or not c.is_inside_tree():
		return
	_quiet_focus = true
	c.grab_focus()
	_quiet_focus = false


## [menus] The focus sound, for a move made with the arrows, the d-pad or the stick only (as the
## title's list): not when code moved it, and not for a click (the mouse button is down while a
## click takes the focus; the click's own sound follows).
func _nav_sfx() -> void:
	if is_open and not _quiet_focus and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		UISfx.play(&"focus")


## [l10n] Rebuilds the pages after a language change so every row shows the new language, and
## puts focus back on the language picker.
func _relocalize() -> void:
	_end_capture()
	_bind_buttons.clear()
	for page: VBoxContainer in _pages:
		for c: Node in page.get_children():
			page.remove_child(c)
			c.queue_free()
	_build_all()
	for i: int in TABS.size():
		_tab_buttons[i].text = tr(TABS[i])
	_back.text = tr("Back")
	_title.text = tr("Settings")
	(_back_hint as PromptLabel).set_template(tr("{ui_cancel}  back"))
	_set_desc("")
	_show_tab(_tab)
	for c: Node in _pages[_tab].find_children("*", "Button", true, false):
		if (c as Control).has_meta("row_ctl"):
			_focus_quiet(c as Control)
			break


## Keeps the panel inside the visible area at large UI scales. [menus] The panel keeps one
## height for every tab (the list scrolls), so switching tabs never moves the frame. On a short
## view (interface scale 1.5) the header and footer close up so more rows show.
func _fit() -> void:
	var vs: Vector2 = get_viewport_rect().size
	var short: bool = vs.y < 600.0
	_panel.custom_minimum_size.x = minf(PANEL_W, vs.x - 24.0)
	if _head_mc:
		_head_mc.add_theme_constant_override("margin_top", 12 if short else 22)
		_head_mc.add_theme_constant_override("margin_bottom", 6 if short else 12)
		_title.add_theme_font_size_override("font_size", 24 if short else 28)
		_body_mc.add_theme_constant_override("margin_top", 6 if short else 10)
		_body_mc.add_theme_constant_override("margin_bottom", 6 if short else 10)
		_foot_mc.add_theme_constant_override("margin_top", 8 if short else 12)
		_foot_mc.add_theme_constant_override("margin_bottom", 10 if short else 16)
	var chrome: float = (130.0 if short else 166.0) + (42.0 if _more else 0.0)  # header, strip, rules, footer
	_scroll.custom_minimum_size.y = clampf(vs.y - chrome - (36.0 if short else 64.0), 180.0, 440.0)  # [ui5] every Basics row at 720 p


# --- Open / close -------------------------------------------------------------------

func open_panel() -> void:
	is_open = true
	_fade(true)
	if _tab == 0:
		_set_more(false)  # [ui2] start simple; the full tabs stay open if you were in one
	if _look_slider and not is_equal_approx(_look_slider.value, snappedf(_look_speed(), 0.1)):
		_look_slider.set_value_no_signal(_look_speed())  # [g4pad] the stick's speed on a pad, the mouse's otherwise
		(_look_slider.get_parent().get_child(1) as Label).text = "x%.1f" % _look_slider.value  # (no signal: opening Settings writes nothing)
	_fit()
	_set_desc("")
	UISfx.play(&"open")  # [menus] (one sound with the button that opened it: audio/ui_sfx.gd YIELD_TO)
	_focus_quiet.call_deferred(_first_focus())  # [v6screens] Basics alone hides the tab row: focus its first row
	if DevHooks.has("settings-row"):  # [menus] dev stills: focus the Nth row of the open tab
		_dev_focus_row.call_deferred(int(DevHooks.get_f("settings-row", 0.0)))


func _dev_focus_row(n: int) -> void:
	await get_tree().process_frame
	var k: int = 0
	for c: Node in _pages[_tab].find_children("*", "Control", true, false):
		if (c as Control).has_meta("row_ctl"):
			if k == n:
				(c as Control).grab_focus()
				return
			k += 1


## [a11y] Opens straight on one tab (TABS index) with the full tab row: the title's first-launch
## Settings goes to Accessibility, so text size, subtitles, sound captions and motion are one press
## from the first screen, before the opening film (PR 83 review "Settings before the opening").
func open_panel_at(tab: int) -> void:
	_set_more(true)
	_show_tab(clampi(tab, 0, TABS.size() - 1))
	open_panel()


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
	is_open = false
	UISfx.play(&"close")  # [menus]
	_apply_quality_now()  # [v1menu]
	Settings.save_settings()
	var f: Control = get_viewport().gui_get_focus_owner()
	if f != null and is_ancestor_of(f):
		f.release_focus()
	_fade(false)
	closed.emit()


## [menus] A short fade in or out (FADE_S; at once with reduced motion). `is_open` changes at
## once; the panel hides at the end of a fade out and lets the mouse through meanwhile.
func _fade(show: bool) -> void:
	if _fade_tw and _fade_tw.is_valid():
		_fade_tw.kill()
	var mf: Control.MouseFilter = Control.MOUSE_FILTER_STOP if show else Control.MOUSE_FILTER_IGNORE
	mouse_filter = mf
	if _dim:
		_dim.mouse_filter = mf
	if Settings.reduced_motion or not is_inside_tree():
		modulate.a = 1.0
		visible = show
		return
	if show and not visible:
		modulate.a = 0.0
	visible = true
	_fade_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_fade_tw.tween_property(self, "modulate:a", 1.0 if show else 0.0, FADE_S if show else FADE_S * 0.8)
	if not show:
		_fade_tw.tween_callback(func() -> void:
			if not is_open:
				visible = false
				modulate.a = 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		UISfx.play(&"back")  # [menus]
		close_panel()
		get_viewport().set_input_as_handled()
	elif _more and (event.is_action_pressed("ui_tab_next") or event.is_action_pressed("ui_tab_prev")):  # [v6screens] Basics alone has no tab row to switch
		var step: int = 1 if event.is_action_pressed("ui_tab_next") else -1
		var i: int = wrapi(_tab + step, 0, TABS.size())
		UISfx.play(&"tab")  # [menus]
		_tab_buttons[i].button_pressed = true
		_focus_quiet(_tab_buttons[i])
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
	if _strip:  # [v1menu] only Basics: no lone "Basics" tab header
		_strip.visible = on
		_link_focus()
		_fit()


## [v6screens] The languages a player can pick: Settings.LANGUAGES without the translators' test
## language (still there with --locale=pseudo, or when it is the saved choice).
static func picker_languages() -> Array:
	return Settings.LANGUAGES.filter(func(l: Array) -> bool:
		return str(l[0]) != "pseudo" or Settings.language == "pseudo" or Settings.locale_override == "pseudo")


var _look_slider: HSlider


## [g4pad] The look speed of the device in use, as the Basics row shows it (x0.5 .. x2.0).
static func _look_speed() -> float:
	return clampf(Settings.stick_sensitivity if Settings.last_input_pad else Settings.mouse_sensitivity / 0.0035, 0.3, 2.3)


## [ui2] The few settings most players want, then a way to everything else.
func _build_basics(p: VBoxContainer) -> void:
	# [ui5] No "Basics" caption (the tab says it), so the last row fits above the footer.
	_slider(p, "Master", Settings.master_volume, 0.0, 1.0, 0.05, _pct, func(v: float) -> void:
		Settings.master_volume = v
		Audio.apply_volumes())
	_slider(p, "Music", Settings.music_volume, 0.0, 1.0, 0.05, _pct, func(v: float) -> void:
		Settings.music_volume = v
		Audio.apply_volumes())
	_mix_sliders(p, false)  # [v10snd] owner: reward sounds too loud, too much wind and birds: "add setting"
	_cycler(p, tr("Quality preset"), [tr("Low"), tr("Medium"), tr("High"), tr("Ultra")], Settings.quality, _queue_quality)
	_window_mode_row(p, "")  # [menus] was a Fullscreen toggle: same one row
	# [g4pad] One "Look speed" row for the device in the player's hands: the right stick on a
	# controller, the mouse otherwise (a pad player saw "Mouse sensitivity" here). Both stay on the
	# Controls tab. The row follows the device each time Settings opens.
	_slider(p, tr("Look speed"), _look_speed(), 0.3, 2.3, 0.1,
		func(v: float) -> String: return "x%.1f" % v,
		func(v: float) -> void:
			if Settings.last_input_pad:
				Settings.stick_sensitivity = clampf(v, 0.5, 2.0)
			else:
				Settings.mouse_sensitivity = v * 0.0035)
	_look_slider = p.get_child(p.get_child_count() - 1).find_children("*", "HSlider", true, false)[0] as HSlider
	var langs: Array = picker_languages()  # [v6screens] no "Pseudo (test)" for players
	var codes: Array = langs.map(func(l: Array) -> String: return str(l[0]))
	var names: Array = langs.map(func(l: Array) -> String: return tr("System default") if str(l[0]) == "" else str(l[1]))
	_cycler(p, tr("Language"), names, maxi(0, codes.find(Settings.language)), func(i: int) -> void:
		Settings.language = codes[i]
		Settings.apply_language()
		_relocalize.call_deferred())
	var more := Button.new()
	# [menus] One line: what the tabs hold is the row's hint (the footer, on focus).
	more.text = tr("More settings")
	more.custom_minimum_size = Vector2(0, 44)
	more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # [v6screens] long in some languages
	more.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	more.pressed.connect(func() -> void:
		UISfx.play(&"confirm")  # [menus]
		_set_more(true)
		select_tab(1)
		_focus_quiet.call_deferred(_tab_buttons[1]))
	_row(p, tr("Everything else"), more, tr("Sound, graphics, controls, accessibility"))


func _show_tab(i: int) -> void:
	if i != _tab and _pages.size() == TABS.size() and i != 3:  # [ui2] fresh values (Basics shares rows with the other tabs); Controls keeps its capture state
		for c: Node in _pages[i].get_children():
			_pages[i].remove_child(c)
			c.queue_free()
		[_build_basics, _build_audio, _build_graphics, _build_controls, _build_gameplay, _build_access][i].call(_pages[i])
	_tab = i
	for p: int in _pages.size():
		_pages[p].visible = p == i
	_scroll.scroll_vertical = 0
	_link_focus()
	_set_desc(_focused_hint())


## Vertical focus chain: tabs -> rows of the visible page -> Back, wrapping. [menus] Left and
## right along the tab strip wrap too; Back keeps the focus on left / right.
func _link_focus() -> void:
	var focusables: Array[Control] = []
	for c: Node in _pages[_tab].find_children("*", "Control", true, false):
		var ctl: Control = c as Control
		if ctl.focus_mode == Control.FOCUS_ALL and ctl.has_meta("row_ctl"):
			focusables.append(ctl)
	var tab_btn: Control = _tab_buttons[_tab] if _more else _back  # [v1menu] the tab row is hidden on Basics alone
	var first: Control = focusables[0] if not focusables.is_empty() else _back
	var last: Control = focusables[-1] if not focusables.is_empty() else tab_btn
	var shown: Array[Button] = []
	for b: Button in _tab_buttons:
		b.focus_neighbor_bottom = b.get_path_to(first)
		b.focus_neighbor_top = b.get_path_to(_back)
		if b.visible:
			shown.append(b)
	for k: int in shown.size():
		shown[k].focus_neighbor_left = shown[k].get_path_to(shown[wrapi(k - 1, 0, shown.size())])
		shown[k].focus_neighbor_right = shown[k].get_path_to(shown[wrapi(k + 1, 0, shown.size())])
	for k: int in focusables.size():
		var c: Control = focusables[k]
		c.focus_neighbor_top = c.get_path_to(tab_btn if k == 0 else focusables[k - 1])
		c.focus_neighbor_bottom = c.get_path_to(_back if k == focusables.size() - 1 else focusables[k + 1])
	_back.focus_neighbor_top = _back.get_path_to(last)
	_back.focus_neighbor_bottom = _back.get_path_to(tab_btn if _more else first)
	_back.focus_neighbor_left = _back.get_path_to(_back)
	_back.focus_neighbor_right = _back.get_path_to(_back)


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
			Audio.play("pop", 1.0, -6.0), "", false)  # [menus] its own preview, no slider tick
	_slider(p, tr("Reward sounds"), Settings.jingle_volume, 0.0, 1.0, 0.05, _pct, func(v: float) -> void:
		Settings.jingle_volume = v
		Audio.apply_volumes()
		Audio.play("chime", 1.0, -6.0), "", false)
	_slider(p, tr("Wind and animals"), Settings.ambience_volume, 0.0, 1.0, 0.05, _pct, func(v: float) -> void:
		Settings.ambience_volume = v
		Audio.apply_volumes()
		Audio.play("bird", 1.0, -8.0), "", false)

func _build_audio(p: VBoxContainer) -> void:
	_section(p, tr("Volume"))
	_slider(p, "Master", Settings.master_volume, 0.0, 1.0, 0.05, _pct, func(v: float) -> void:
		Settings.master_volume = v
		Audio.apply_volumes())
	_slider(p, "Music", Settings.music_volume, 0.0, 1.0, 0.05, _pct, func(v: float) -> void:
		Settings.music_volume = v
		Audio.apply_volumes())
	_mix_sliders(p, true)
	_slider(p, tr("Interface"), Settings.ui_volume, 0.0, 1.0, 0.05, _pct, func(v: float) -> void:  # [v6sound]
		Settings.ui_volume = v
		Audio.apply_volumes())  # [menus] the slider's own tick (UI bus) is its preview
	_toggle(p, tr("Mute in the background"), Settings.mute_in_background, func(v: bool) -> void:  # [menus]
		Settings.mute_in_background = v, tr("Silence the game while you are in another window."))


func _build_graphics(p: VBoxContainer) -> void:
	# [menus] Display first: what most players look for (window, tearing, frame cap, brightness).
	_section(p, tr("Display"))
	_window_mode_row(p, tr("Borderless fills the screen and switches to other apps quickly."))
	_toggle(p, tr("V-Sync"), Settings.vsync, func(v: bool) -> void:
		Settings.vsync = v
		Settings.apply_display(), tr("Matches your screen's refresh rate to stop tearing."))
	var caps: Array = Settings.FRAME_LIMITS.map(func(n: int) -> String: return tr("Unlimited") if n <= 0 else str(n))
	_cycler(p, tr("Frame-rate limit"), caps, maxi(0, Settings.FRAME_LIMITS.find(Settings.max_fps)), func(i: int) -> void:
		Settings.max_fps = Settings.FRAME_LIMITS[i]
		Settings.apply_frame_limit(), tr("A lower limit saves power and keeps laptops cooler."))
	_slider_hint(p, tr("Brightness"), Settings.brightness, Settings.BRIGHTNESS_MIN, Settings.BRIGHTNESS_MAX, 0.05, _pct, func(v: float) -> void:
		Settings.brightness = v
		Settings.apply_brightness_all(), tr("Raise it if nights look too dark on your screen."))
	_section(p, tr("Rendering"))
	var hint: String = tr("Low drops GI and fog; Ultra adds reflections.") if RenderingServer.get_current_rendering_method() == "forward_plus" \
		else tr("This renderer always uses the Low preset.")
	if Settings.quality_note != "":  # [deck] auto-detected preset
		hint = (tr("Detected: %s for %s. ") % [QualityDetect.preset_name(Settings.quality), Settings.quality_note]) if Settings.quality_auto \
			else (tr("Your choice (hardware: %s). ") % Settings.quality_note)
		hint += tr("Low drops GI, fog and shadows detail; Ultra adds reflections.")
	_cycler(p, tr("Quality preset"), [tr("Low"), tr("Medium"), tr("High"), tr("Ultra")], Settings.quality, _queue_quality, hint)  # [deck] a manual choice turns auto-detection off
	# [deck] Renderer: Mobile is lighter on old integrated GPUs (always the Low look). Restart needed.
	var methods: Array[String] = ["forward_plus", "mobile"]
	var cur_m: int = 1 if Settings.renderer_override() == "mobile" else 0
	var running: String = RenderingServer.get_current_rendering_method()
	_cycler(p, tr("Renderer"), [tr("Standard (Forward+)"), tr("Light (Mobile)")], cur_m, func(i: int) -> void:
		Settings.set_renderer_override(methods[i]),
		tr("Light suits older integrated graphics. Takes effect after restarting the game (now: %s).") % running.capitalize().replace("_", " "))
	var scales: Array[float] = [0.5, 0.67, 0.75, 0.85, 1.0]
	var idx: int = 4
	for k: int in scales.size():
		if absf(scales[k] - Settings.render_scale) < 0.02:
			idx = k
	_cycler(p, tr("Render scale"), ["50%", "67%", "75%", "85%", "100%"], idx, func(i: int) -> void:
		Settings.render_scale = scales[i]
		Settings.apply_display(), tr("Lower renders 3D at a smaller size; the interface stays sharp."))


func _build_controls(p: VBoxContainer) -> void:
	# [menus] The short settings first, then the long bindings list (with its reset at the end).
	_section(p, tr("Camera"))
	_slider(p, tr("Mouse sensitivity"), Settings.mouse_sensitivity, 0.001, 0.008, 0.00025,
		func(v: float) -> String: return "x%.1f" % (v / 0.0035),
		func(v: float) -> void: Settings.mouse_sensitivity = v)
	_slider(p, tr("Stick look speed"), Settings.stick_sensitivity, 0.5, 2.0, 0.1,  # [deck]
		func(v: float) -> String: return "x%.1f" % v,
		func(v: float) -> void: Settings.stick_sensitivity = v)
	_toggle(p, tr("Invert look X"), Settings.invert_x, func(v: bool) -> void: Settings.invert_x = v,  # [menus]
		tr("Swap left and right when you turn the camera."))
	_toggle(p, tr("Invert look Y"), Settings.invert_y, func(v: bool) -> void: Settings.invert_y = v)
	_slider(p, tr("Field of view"), Settings.fov, 50.0, 90.0, 1.0,
		func(v: float) -> String: return "%d°" % roundi(v),
		func(v: float) -> void: Settings.fov = v)
	_toggle(p, tr("Mouse smoothing"), Settings.mouse_smoothing, func(v: bool) -> void: Settings.mouse_smoothing = v,
		tr("Eases mouse look over a few frames."))
	_section(p, tr("Controller"))
	_cycler(p, tr("Button prompts"), PadGlyphs.STYLE_NAMES, Settings.glyph_style, func(i: int) -> void:  # [deck]
		Settings.glyph_style = i
		_refresh_bindings(), tr("Controller art: Automatic follows the connected pad."))
	_slider_hint(p, tr("Stick dead zone"), Settings.stick_deadzone, 0.05, 0.5, 0.05, _pct, func(v: float) -> void:  # [menus]
		Settings.stick_deadzone = v
		Settings.apply_stick_deadzone(), tr("Raise it if Lumi or the camera drifts with the stick let go."))
	_toggle(p, tr("Vibration"), Settings.vibration, func(v: bool) -> void:  # [menus]
		Settings.vibration = v
		Settings.stop_rumble()
		Settings.rumble(0.3, 0.5, 0.2), tr("Rumble for landings, heavy lifts and launches."))  # a short buzz when on
	_slider_hint(p, tr("Vibration strength"), Settings.vibration_strength, 0.1, 1.0, 0.1, _pct, func(v: float) -> void:
		Settings.vibration_strength = v
		Settings.rumble(0.3, 0.5, 0.15), tr("How strong the rumble feels."))
	_section(p, tr("Scooping"))
	_cycler(p, tr("Scoop button"), [tr("Hold"), tr("Toggle")], 0 if Settings.hold_to_scoop else 1, func(i: int) -> void:
		Settings.hold_to_scoop = i == 0)
	_section(p, tr("Bindings"))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	var h0 := UITheme.label(tr("ACTION   (select a binding to rebind it)"), 12, UITheme.MUTED)
	h0.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(h0)
	for t: String in [tr("KEYBOARD / MOUSE"), tr("CONTROLLER")]:
		var h := UITheme.label(t, 12, UITheme.MUTED)
		h.custom_minimum_size = Vector2(BIND_W, 0)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.add_child(h)
	var hm := MarginContainer.new()
	hm.add_theme_constant_override("margin_left", 8)
	hm.add_theme_constant_override("margin_right", 8)
	hm.add_child(head)
	p.add_child(hm)
	for e: Array in Settings.REBINDABLE:
		_binding_row(p, e[0], tr(e[1]))
	_bind_warning = UITheme.label("", 13, Color(1.0, 0.45, 0.35))
	_bind_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(_bind_warning)
	var reset := _value_button()
	reset.text = tr("Reset to defaults")
	reset.pressed.connect(func() -> void:
		_end_capture()
		Settings.reset_bindings()
		Settings.save_settings()
		_refresh_bindings()
		UISfx.play(&"confirm"))  # [menus]
	_row(p, tr("Bindings"), reset, tr("Restore every key and controller binding."))
	_refresh_bindings()


func _binding_row(p: VBoxContainer, action: String, title: String) -> void:
	var row := PanelContainer.new()
	row.custom_minimum_size = Vector2(0, 40)
	p.add_child(row)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	row.add_child(hb)
	var l := UITheme.label(title, 17, LABEL_COL)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(l)
	# [menus] The row lights while either of its key caps has the focus; the focused cap also
	# gets an amber edge (two stops per row).
	var lit: Array[int] = [0]
	var paint: Callable = func() -> void:
		row.add_theme_stylebox_override("panel", _row_style(2 if lit[0] > 0 else 0, 8))  # the columns line up with the table's head
		l.add_theme_color_override("font_color", LABEL_LIT if lit[0] > 0 else LABEL_COL)
	paint.call()
	var btns: Array[Button] = []
	for pad: bool in [false, true]:
		var b := Button.new()
		b.custom_minimum_size = Vector2(BIND_W, 32)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_theme_font_size_override("font_size", 15)
		_keycap(b)
		b.pressed.connect(_begin_capture.bind(action, pad))
		b.focus_entered.connect(func() -> void:
			lit[0] += 1
			paint.call()
			_nav_sfx()
			_set_desc(""))
		b.focus_exited.connect(func() -> void:
			lit[0] = maxi(lit[0] - 1, 0)
			paint.call())
		hb.add_child(b)
		btns.append(b)
	btns[0].set_meta("row_ctl", true)
	btns[0].focus_neighbor_right = btns[0].get_path_to(btns[1])
	btns[0].focus_neighbor_left = btns[0].get_path_to(btns[0])
	btns[1].focus_neighbor_left = btns[1].get_path_to(btns[0])
	btns[1].focus_neighbor_right = btns[1].get_path_to(btns[1])
	_bind_buttons[action] = btns


## [menus] A binding's key cap: a dark cap with a hairline edge; amber edge when focused.
static func _keycap(b: Button) -> void:
	var cap: StyleBoxFlat = UITheme.box(Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.15), 1, 3, 0)
	cap.content_margin_left = 10
	cap.content_margin_right = 10
	cap.content_margin_top = 3
	cap.content_margin_bottom = 3
	var hover: StyleBoxFlat = cap.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1, 1, 1, 0.07)
	hover.border_color = Color(1, 1, 1, 0.3)
	var down: StyleBoxFlat = cap.duplicate() as StyleBoxFlat
	down.bg_color = Color(1, 1, 1, 0.1)
	down.border_color = UITheme.GOLD
	var ring: StyleBoxFlat = UITheme.box(Color(0, 0, 0, 0), UITheme.GOLD, 1, 3, 0)
	b.add_theme_stylebox_override("normal", cap)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", down)
	b.add_theme_stylebox_override("hover_pressed", down)
	b.add_theme_stylebox_override("focus", ring)


func _refresh_bindings() -> void:
	var conf: Dictionary = Settings.conflicts()
	for action: String in _bind_buttons:
		var btns: Array = _bind_buttons[action]
		for k: int in 2:
			var b: Button = btns[k]
			var pad: bool = k == 1
			if action == _capture_action and pad == _capture_pad:
				b.text = tr("press a button…") if pad else tr("press a key…")
				for kc: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
					b.add_theme_color_override(kc, UITheme.GOLD)
				continue
			var ev: InputEvent = Settings.binding(action, pad)
			b.text = (PadGlyphs.event_name(ev) if pad else Settings.event_label(ev)) if ev else "—"  # [deck]
			# Alternatives (e.g. arrow keys next to WASD) in the tooltip.
			var alts: Array[String] = []
			for o: InputEvent in InputMap.action_get_events(action):
				if Settings.is_pad_event(o) == pad and o != ev:
					alts.append(Settings.event_label(o))
			b.tooltip_text = ("Also: " + ", ".join(alts)) if not alts.is_empty() else ""
			var clash: bool = false
			for other: String in conf.get(action, []):
				for o: InputEvent in InputMap.action_get_events(action):
					if Settings.is_pad_event(o) == pad and Settings.find_conflict(action, o) == other:
						clash = true
			var col: Color = Color(1.0, 0.45, 0.35) if clash else (UITheme.GOLD if Settings.is_rebound(action) else UITheme.CREAM)
			for kc: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:  # [menus] the same when focused
				b.add_theme_color_override(kc, col)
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
						shared = Settings.event_label(o)
						break
				lines.append(tr("Conflict: %s is used by both %s and %s.") % [shared, Settings.display_name(action), Settings.display_name(other)])
		_bind_warning.text = "\n".join(lines)
		_bind_warning.visible = not lines.is_empty()


func _begin_capture(action: String, pad: bool) -> void:
	_capture_action = action
	_capture_pad = pad
	_capture_t = 0.0
	_refresh_bindings()
	UISfx.play(&"confirm")  # [menus]


func _end_capture() -> void:
	if _capture_action == "":
		return
	_capture_action = ""
	_refresh_bindings()


func _process(delta: float) -> void:
	if _capture_action == "":
		return
	_capture_t += delta
	if _capture_t > CAPTURE_TIMEOUT:
		_end_capture()


## Rebind capture: grabs the next key / mouse button (keyboard slot) or pad button / stick /
## trigger (controller slot) before the GUI sees it. Esc cancels.
func _input(event: InputEvent) -> void:
	if _capture_action == "" or not is_open:
		return
	if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		if event.is_pressed():
			UISfx.play(&"back")  # [menus]
			_end_capture()
		get_viewport().set_input_as_handled()
		return
	if _capture_t < 0.15 or event is InputEventMouseMotion:
		return
	var got: InputEvent = null
	if _capture_pad:
		if event is InputEventJoypadButton and event.is_pressed():
			var j := InputEventJoypadButton.new()
			j.button_index = (event as InputEventJoypadButton).button_index
			got = j
		elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.6:
			var m := InputEventJoypadMotion.new()
			m.axis = (event as InputEventJoypadMotion).axis
			m.axis_value = signf((event as InputEventJoypadMotion).axis_value)
			got = m
		elif (event is InputEventKey or event is InputEventMouseButton) and event.is_pressed():
			UISfx.play(&"back")  # [menus]
			_end_capture()  # keyboard / mouse while waiting for a pad button: cancel
			get_viewport().set_input_as_handled()
			return
	else:
		if event is InputEventKey and event.is_pressed() and not (event as InputEventKey).echo:
			var k := InputEventKey.new()
			var src: InputEventKey = event
			k.physical_keycode = src.physical_keycode if src.physical_keycode != KEY_NONE else src.keycode
			got = k
		elif event is InputEventMouseButton and event.is_pressed():
			if _is_wheel(event as InputEventMouseButton) and not _capture_action.begins_with("zoom_"):
				return  # scrolling the list while a slot waits: the wheel took E (or W) away, Reset alone gave it back
			if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not _on_capture_slot():
				_end_capture()  # a click on another slot or button does what it says: it bound the click (E gone, Scoop's button shared)
				return
			var mb := InputEventMouseButton.new()
			mb.button_index = (event as InputEventMouseButton).button_index
			got = mb
	if got == null:
		if Settings.is_pad_event(event) != _capture_pad or event is InputEventKey:
			get_viewport().set_input_as_handled()
		return
	get_viewport().set_input_as_handled()
	var action: String = _capture_action
	var btn: Button = _bind_buttons[action][1 if _capture_pad else 0]
	_capture_action = ""
	apply_binding(action, got)
	_focus_quiet(btn)


## The mouse is over the slot that waits for a key (a left click there binds the left button).
func _on_capture_slot() -> bool:
	var btn: Button = _bind_buttons[_capture_action][1 if _capture_pad else 0]
	var h: Control = get_viewport().gui_get_hovered_control()
	return h != null and (h == btn or btn.is_ancestor_of(h))


static func _is_wheel(mb: InputEventMouseButton) -> bool:
	return mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]


## Binds `ev` to `action` (primary binding of its kind), saves, and refreshes the rows; any
## clash with another gameplay action is shown as a warning.
func apply_binding(action: String, ev: InputEvent) -> void:
	Settings.set_binding(action, ev)
	Settings.save_settings()
	_refresh_bindings()
	# [menus] A key another action already uses: the conflict warning shows, with the soft thud.
	UISfx.play(&"error" if Settings.find_conflict(action, ev) != "" else &"confirm")


func _build_gameplay(p: VBoxContainer) -> void:
	# [l10n] Language picker: System default, English, sample languages, Pseudo (test).
	_section(p, tr("Language"))
	var langs: Array = picker_languages()  # [v6screens] no "Pseudo (test)" for players
	var codes: Array = langs.map(func(l: Array) -> String: return str(l[0]))
	var names: Array = langs.map(func(l: Array) -> String: return tr("System default") if str(l[0]) == "" else str(l[1]))
	_cycler(p, tr("Language"), names, maxi(0, codes.find(Settings.language)), func(i: int) -> void:
		Settings.language = codes[i]
		Settings.apply_language()
		_relocalize.call_deferred())  # [v6screens] the hint named the test language, which players no longer see
	# [a11y] Camera shake and Reduced motion moved to Accessibility > Motion.
	_section(p, tr("Interface"))
	# [v6screens] No "Number format" (the HUD, the workbench and the map never used it) and no
	# "Best-value tags" (the workbench lists have no upgrade cards to tag): options that did nothing.
	_cycler(p, tr("HUD"), [tr("Full"), tr("Minimal"), tr("Hidden")], Settings.hud_mode, func(i: int) -> void:  # [hud]
		Settings.hud_mode = i, tr("Minimal fades extras after a few seconds. Hidden keeps only prompts and messages."))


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
		Settings.text_scale = Settings.TEXT_SCALES[i], tr("Larger text everywhere: menus, HUD, cards and subtitles."))
	var idx: int = 2
	for k: int in UI_SCALES.size():
		if absf(UI_SCALES[k] - Settings.ui_scale) < 0.02:
			idx = k
	var names: Array = UI_SCALES.map(func(v: float) -> String: return "%d%%" % roundi(v * 100.0))
	_cycler(p, tr("Interface scale"), names, idx, func(i: int) -> void:
		Settings.ui_scale = UI_SCALES[i]
		Settings.apply_ui_scale(), tr("Size of menus, HUD and subtitles."))
	_section(p, tr("Subtitles"))
	_toggle(p, tr("Subtitles"), Settings.subtitles_enabled, func(v: bool) -> void: Settings.subtitles_enabled = v,
		tr("WREN's lines and story captions, with the speaker's name."))
	_cycler(p, tr("Subtitle size"), [tr("Small"), tr("Medium"), tr("Large"), tr("Extra large")], Settings.subtitle_size, func(i: int) -> void:
		Settings.subtitle_size = i)
	_cycler(p, tr("Subtitle backing"), [tr("None"), tr("Soft"), tr("Solid")], Settings.subtitle_backing, func(i: int) -> void:
		Settings.subtitle_backing = i, tr("The dark band behind subtitle text."))
	_toggle(p, tr("Sound captions"), Settings.sound_captions, func(v: bool) -> void: Settings.sound_captions = v,
		tr("Short notes for sounds that matter, like the locator's ping, with the side they come from."))
	p.add_child(SubtitleSample.new())
	_section(p, tr("Colour"))
	_cycler(p, tr("Colour-blind mode"), ColorblindPalette.MODE_NAMES.map(func(n: String) -> String: return tr(n)), Settings.colorblind_mode, func(i: int) -> void:
		Settings.colorblind_mode = i, tr("Changes the interface's red, green and amber to colours your eyes can tell apart."))
	p.add_child(ColourSample.new())
	_section(p, tr("Motion"))
	_toggle(p, tr("Reduced motion"), Settings.reduced_motion, func(v: bool) -> void: Settings.reduced_motion = v,
		tr("No screen flashes, shaking or flicker; a steadier camera."))
	_slider(p, tr("Camera shake"), Settings.shake_intensity, 0.0, 1.0, 0.05, _pct,
		func(v: float) -> void: Settings.shake_intensity = v)


# --- Row widgets ----------------------------------------------------------------------
# [menus] One column of labels, one of controls (ROW_W wide). Nothing at rest; the hovered row
# gets a faint plate, the focused one the plate and a 2 px amber marker on its left edge. A row's
# hint shows in the footer while the row is focused or hovered.

const LABEL_COL := Color(0.83, 0.83, 0.8)
const LABEL_LIT := Color(0.98, 0.97, 0.94)
## The switch: track and knob sizes.
const SW_W: float = 36.0
const SW_H: float = 18.0
const SW_KNOB: float = 12.0
static var _row_st: Array[StyleBoxFlat] = []
static var _slider_st: Dictionary = {}
static var _num: FontVariation


func _pct(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)


## A small caps heading, tracked, in the label column.
func _section(p: VBoxContainer, text: String) -> void:
	var l := UITheme.label(text.to_upper(), 12, UITheme.MUTED)
	l.add_theme_font_override("font", UITheme.face("semibold", 2))
	p.add_child(_pad(l, ROW_PAD, 18 if p.get_child_count() > 0 else 4, ROW_PAD, 4))


## Row plates: 0 at rest, 1 hovered, 2 focused (amber marker); `pad` the inner side padding
## (ROW_PAD, or 8 for the bindings table).
static func _row_style(level: int, pad: int = ROW_PAD) -> StyleBoxFlat:
	if _row_st.is_empty():
		for p: int in [ROW_PAD, 8]:
			for k: int in 3:
				var s: StyleBoxFlat = UITheme.box(Color(1, 1, 1, [0.0, 0.03, 0.05][k]), UITheme.GOLD, 0, 2, 0)
				if k == 2:
					s.border_width_left = 2
				s.content_margin_left = p
				s.content_margin_right = p
				s.content_margin_top = 3
				s.content_margin_bottom = 3
				_row_st.append(s)
	return _row_st[level + (3 if pad != ROW_PAD else 0)]


## A row: the label on the left, the control in the control column on the right. The row lights
## up while its control has focus, and its hint shows in the footer.
func _row(p: VBoxContainer, text: String, ctl: Control, hint: String = "", focus_ctl: Control = null) -> void:
	var row := PanelContainer.new()
	row.custom_minimum_size = Vector2(0, ROW_H)
	row.add_theme_stylebox_override("panel", _row_style(0))
	p.add_child(row)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 24)
	row.add_child(hb)
	var tl: Label = UITheme.label(text, 17, LABEL_COL)
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # [v6screens] long names wrap instead of pushing the panel off a small screen
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(tl)
	ctl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ctl.size_flags_horizontal = Control.SIZE_FILL  # one control column, whatever the caller asked
	ctl.custom_minimum_size.x = maxf(ctl.custom_minimum_size.x, ROW_W)
	hb.add_child(ctl)
	if ctl is Button and not ctl.has_meta("styled"):
		_ghost(ctl as Button)  # a plain action in a row ("More settings", "Reset to defaults")
	var f: Control = focus_ctl if focus_ctl else ctl
	f.set_meta("row_ctl", true)
	f.set_meta("own_focus_ring", true)  # [v6screens] the whole row lights up (tools/ui_audit.gd)
	f.set_meta("row_hint", hint)
	if f is Button:  # left / right change values (cyclers, switches) or stay put
		f.focus_neighbor_left = NodePath(".")
		f.focus_neighbor_right = NodePath(".")
	var st: Array[bool] = [false, false]  # focused, hovered
	var paint: Callable = func() -> void:
		row.add_theme_stylebox_override("panel", _row_style(2 if st[0] else (1 if st[1] else 0)))
		tl.add_theme_color_override("font_color", LABEL_LIT if st[0] else LABEL_COL)
	f.focus_entered.connect(func() -> void:
		st[0] = true
		paint.call()
		_nav_sfx()
		_set_desc(hint))
	f.focus_exited.connect(func() -> void:
		st[0] = false
		paint.call())
	row.mouse_entered.connect(func() -> void:
		st[1] = true
		paint.call()
		_set_desc(hint))
	row.mouse_exited.connect(func() -> void:
		st[1] = false
		paint.call()
		_set_desc(_focused_hint()))


## [menus] A plain button: a faint plate with a hairline edge. `ring`: an amber edge when focused
## (Back); a row's button leaves the focus to the row's marker.
static func _ghost(b: Button, ring: bool = false) -> void:
	b.set_meta("styled", true)
	var rest: StyleBoxFlat = UITheme.box(Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.16), 1, 2, 0)
	rest.content_margin_left = 14
	rest.content_margin_right = 14
	rest.content_margin_top = 6
	rest.content_margin_bottom = 6
	var hover: StyleBoxFlat = rest.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1, 1, 1, 0.065)
	hover.border_color = Color(1, 1, 1, 0.3)
	var down: StyleBoxFlat = rest.duplicate() as StyleBoxFlat
	down.bg_color = Color(1, 1, 1, 0.09)
	down.border_color = UITheme.GOLD
	b.add_theme_stylebox_override("normal", rest)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", down)
	b.add_theme_stylebox_override("hover_pressed", down)
	b.add_theme_stylebox_override("focus", UITheme.box(Color(0, 0, 0, 0), UITheme.GOLD, 1, 2, 0) if ring else StyleBoxEmpty.new())
	b.add_theme_font_override("font", UITheme.face("medium"))
	for k: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, UITheme.CREAM)


## [menus] No plate at all (cyclers, switches): the row shows hover and focus.
static func _flat(b: Button, left: float, right: float) -> void:
	b.set_meta("styled", true)
	var s := StyleBoxEmpty.new()
	s.content_margin_left = left
	s.content_margin_right = right
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	for k: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		b.add_theme_stylebox_override(k, s)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_override("font", UITheme.face("medium"))


func _value_button() -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(ROW_W, 36)
	b.add_theme_font_size_override("font_size", 16)
	_ghost(b)
	return b


## Numbers with tabular figures, so a value that changes does not jiggle.
static func _num_font() -> Font:
	if _num == null:
		_num = FontVariation.new()
		_num.base_font = (UITheme.face("medium") as FontVariation).base_font
		_num.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
	return _num


## A value picker: press (or right) for next, left for previous. One focus stop per row.
## [menus] The value sits between two arrows; the arrow of the way it moved flashes amber, and a
## click on the left third goes back.
func _cycler(p: VBoxContainer, text: String, options: Array, index: int, cb: Callable, hint: String = "") -> void:
	var b: Button = _value_button()
	_flat(b, 30, 30)
	for k: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, UITheme.CREAM)
	var arrows: Array[Label] = [_arrow(b, "‹", false), _arrow(b, "›", true)]
	var state: Array[int] = [clampi(index, 0, options.size() - 1)]
	var rest_col: Callable = func() -> Color: return UITheme.CREAM if b.has_focus() else Color(UITheme.MUTED, 0.75)
	var tint: Callable = func() -> void:
		for a: Label in arrows:
			if a.has_meta("tw") and (a.get_meta("tw") as Tween).is_valid():
				(a.get_meta("tw") as Tween).kill()
			a.modulate = rest_col.call()
	var show_: Callable = func() -> void: b.text = str(options[state[0]])
	var step: Callable = func(d: int) -> void:
		state[0] = wrapi(state[0] + d, 0, options.size())
		show_.call()
		cb.call(state[0])
		Settings.save_settings()
		UISfx.play(&"tick")  # [menus]
		var a: Label = arrows[1 if d > 0 else 0]
		tint.call()
		a.modulate = UITheme.GOLD
		var tw: Tween = a.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(a, "modulate", rest_col.call(), 0.3)
		a.set_meta("tw", tw)
	show_.call()
	tint.call()
	var down_x: Array[float] = [-1.0]
	b.pressed.connect(func() -> void:
		var d: int = -1 if down_x[0] >= 0.0 and down_x[0] < b.size.x * 0.3 else 1
		down_x[0] = -1.0
		step.call(d))
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			down_x[0] = (e as InputEventMouseButton).position.x
		elif e.is_action_pressed("ui_left"):
			step.call(-1)
			b.accept_event()
		elif e.is_action_pressed("ui_right"):
			step.call(1)
			b.accept_event())
	b.focus_entered.connect(tint)
	b.focus_exited.connect(tint)
	_row(p, text, b, hint)


## One of a cycler's arrows, pinned to its left or right end.
static func _arrow(b: Button, glyph: String, right: bool) -> Label:
	var a := UITheme.label(glyph, 22, Color.WHITE)
	a.add_theme_font_override("font", UITheme.face("medium"))
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	a.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.anchor_left = 1.0 if right else 0.0
	a.anchor_right = a.anchor_left
	a.anchor_bottom = 1.0
	a.offset_left = -26.0 if right else 2.0
	a.offset_right = -2.0 if right else 26.0
	a.offset_bottom = -3.0
	b.add_child(a)
	return a


## [menus] An On / Off switch: a square-cornered track with a knob, the state in words beside it.
## Press, or left (off) / right (on).
func _toggle(p: VBoxContainer, text: String, value: bool, cb: Callable, hint: String = "") -> void:
	var b: Button = _value_button()
	b.toggle_mode = true
	b.button_pressed = value
	_flat(b, 12, SW_W + 14.0)
	b.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var track := Panel.new()
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.anchor_left = 1.0
	track.anchor_right = 1.0
	track.anchor_top = 0.5
	track.anchor_bottom = 0.5
	track.offset_left = -SW_W - 2.0
	track.offset_right = -2.0
	track.offset_top = -SW_H * 0.5
	track.offset_bottom = SW_H * 0.5
	b.add_child(track)
	var knob := Panel.new()
	knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	knob.size = Vector2(SW_KNOB, SW_KNOB)
	track.add_child(knob)
	var paint: Callable = func(slide: bool) -> void:
		var on: bool = b.button_pressed
		var lit: bool = b.has_focus()
		b.text = tr("On") if on else tr("Off")
		var ink: Color = UITheme.CREAM if on else UITheme.MUTED
		for k: String in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
			b.add_theme_color_override(k, ink)
		var fill: Color = (UITheme.GOLD if lit else Color(0.8, 0.8, 0.77)) if on else Color(1, 1, 1, 0.05 if lit else 0.025)
		var edge: Color = fill if on else Color(1, 1, 1, 0.5 if lit else 0.26)
		track.add_theme_stylebox_override("panel", UITheme.box(fill, edge, 1, 2, 0))
		var kc: Color = Color(0.07, 0.075, 0.08) if on else (UITheme.CREAM if lit else Color(0.5, 0.52, 0.52))
		knob.add_theme_stylebox_override("panel", UITheme.box(kc, Color(0, 0, 0, 0), 0, 1, 0))
		var to := Vector2(SW_W - SW_KNOB - 3.0 if on else 3.0, (SW_H - SW_KNOB) * 0.5)
		if knob.has_meta("tw") and (knob.get_meta("tw") as Tween).is_valid():
			(knob.get_meta("tw") as Tween).kill()
		if slide and not Settings.reduced_motion and knob.is_inside_tree():
			var tw: Tween = knob.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.tween_property(knob, "position", to, 0.12)
			knob.set_meta("tw", tw)
		else:
			knob.position = to
	paint.call(false)
	b.toggled.connect(func(v: bool) -> void:
		paint.call(true)
		cb.call(v)
		Settings.save_settings()
		UISfx.play(&"on" if v else &"off"))  # [menus]
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right"):
			b.button_pressed = e.is_action_pressed("ui_right")
			b.accept_event())
	b.focus_entered.connect(paint.bind(false))
	b.focus_exited.connect(paint.bind(false))
	_row(p, text, b, hint)


## [menus] A slider: a thin track, a small square-ish grabber, the value right-aligned in
## tabular figures. Cream at rest, amber while focused. The mouse wheel scrolls the list.
## [menus] Each step ticks, a little higher up the range (`tick` false: the slider plays its own preview).
func _slider(p: VBoxContainer, text: String, value: float, lo: float, hi: float, step: float, fmt: Callable, cb: Callable, hint: String = "", tick: bool = true) -> void:
	var hb := HBoxContainer.new()
	hb.custom_minimum_size = Vector2(ROW_W, 30)
	hb.add_theme_constant_override("separation", 14)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.scrollable = false
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(0, 24)
	s.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_slider_look(s, false)
	hb.add_child(s)
	var val := UITheme.label(fmt.call(value), 16, UITheme.CREAM)
	val.add_theme_font_override("font", _num_font())
	val.custom_minimum_size = Vector2(54, 0)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(val)
	s.value_changed.connect(func(v: float) -> void:
		val.text = fmt.call(v)
		cb.call(v)
		Settings.save_settings()
		if tick:
			UISfx.play(&"tick", lerpf(0.95, 1.05, clampf(inverse_lerp(lo, hi, v), 0.0, 1.0))))
	s.focus_entered.connect(_slider_look.bind(s, true))
	s.focus_exited.connect(_slider_look.bind(s, false))
	_row(p, text, hb, hint, s)


static func _slider_look(s: HSlider, lit: bool) -> void:
	if _slider_st.is_empty():
		var track := StyleBoxFlat.new()
		track.bg_color = Color(1, 1, 1, 0.13)
		track.set_corner_radius_all(1)
		track.content_margin_top = 1.5
		track.content_margin_bottom = 1.5
		var rest: StyleBoxFlat = track.duplicate() as StyleBoxFlat
		rest.bg_color = Color(0.8, 0.8, 0.77, 0.75)
		var hot: StyleBoxFlat = track.duplicate() as StyleBoxFlat
		hot.bg_color = UITheme.GOLD
		_slider_st = {"track": track, "fill": [rest, hot], "grab": [_grabber(Color(0.86, 0.86, 0.83)), _grabber(UITheme.GOLD)]}
	var k: int = 1 if lit else 0
	s.add_theme_stylebox_override("slider", _slider_st["track"])
	s.add_theme_stylebox_override("grabber_area", _slider_st["fill"][k])
	s.add_theme_stylebox_override("grabber_area_highlight", _slider_st["fill"][k])
	s.add_theme_icon_override("grabber", _slider_st["grab"][k])
	s.add_theme_icon_override("grabber_highlight", _slider_st["grab"][k])


## A 12 x 14 grabber with a 1 px dark rim (reads on the fill and on the bare track).
static func _grabber(col: Color) -> Texture2D:
	var img := Image.create(12, 14, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.03, 0.035, 0.04, 0.85))
	img.fill_rect(Rect2i(1, 1, 10, 12), col)
	return ImageTexture.create_from_image(img)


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
class SubtitleSample extends CenterContainer:
	var _pill: PanelContainer
	var _tag: Label
	var _text: Label

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(0, 64)
		# A slice of daylight behind it, so the backing has something to hold against.
		var sky := PanelContainer.new()
		sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sky.add_theme_stylebox_override("panel", UITheme.box(Color(0.46, 0.55, 0.58, 0.9), Color(0, 0, 0, 0), 0, 8, 10))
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
# --- [menus] Helpers for the settings content ----------------------------------------------

## The window mode picker (Basics and Graphics): Windowed, Borderless (the old Fullscreen toggle's
## mode) or Fullscreen (exclusive).
func _window_mode_row(p: VBoxContainer, hint: String) -> void:
	_cycler(p, tr("Display mode"), [tr("Windowed"), tr("Borderless"), tr("Fullscreen")], Settings.window_mode, func(i: int) -> void:
		Settings.window_mode = i
		Settings.apply_display(), hint)


## A slider row with a description line under its name. _slider takes no hint, so the line is
## added to the row it just made, under the row's name label, in the hint style _row uses.
func _slider_hint(p: VBoxContainer, text: String, value: float, lo: float, hi: float, step: float, fmt: Callable, cb: Callable, hint: String) -> void:
	_slider(p, text, value, lo, hi, step, fmt, cb)
	var row: Node = p.get_child(p.get_child_count() - 1)
	var h := UITheme.label(hint, 12, UITheme.MUTED)
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for n: Node in row.find_children("*", "Label", true, false):
		if (n as Label).text == text and n.get_parent() is VBoxContainer:
			n.get_parent().add_child(h)
			n.get_parent().move_child(h, n.get_index() + 1)
			return
	p.add_child(h)  # a row of another shape: the line still shows, under it


## [menus] See _scroll.follow_focus in _ready: the focused row, fully in view, after layout settles.
func _follow_focus_late(c: Control) -> void:
	if c == null or not is_open or _scroll == null or not _scroll.is_ancestor_of(c):
		return
	await get_tree().process_frame
	if is_instance_valid(c) and c.has_focus() and is_instance_valid(_scroll):
		_scroll.ensure_control_visible(c)

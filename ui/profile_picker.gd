class_name ProfilePicker
extends Control
## [worlds2] Title screen save profiles (ui/main_menu.gd > Profiles): three slots, one card each.
## A card shows the profile's picture (the world as last saved, systems/save_thumb.gd; else a flat
## graphite panel with the planet's name), its name, planet, play time, when it was last played and
## the Bloom once it has started. Per card: Continue (then the world list, ui/world_picker.gd, when
## the profile has more than one world) or, when empty, Play; Start over (confirm; [v10ui] the title
## has no New Game button any more), Rename and Delete (confirm). The picture is a mouse shortcut
## for Continue / Play. Pad friendly: a focus grid over the slot buttons (the card with the focus
## is marked in amber); cancel backs out of a dialog, then the picker. On a short screen (interface
## scale 1.5) the cards get compact; the list scrolls only if even that does not fit. All text
## through tr(). Graphite panels, hairlines, cream text, amber for the focus (docs/ART_DIRECTION.md).
## Dev: --profiles-demo fills the sample profiles' dates and Bloom (stills, with --sample-profiles);
## =rename / =delete also opens that dialog for the active profile.

signal go          ## a profile/world is chosen: the title screen loads the game
signal closed(changed: bool)

const PANEL_W: float = 840.0
const COMPACT_H: float = 640.0  # logical screen height under which the cards get compact
const THUMB := Vector2(208, 117)
const THUMB_COMPACT := Vector2(136, 76.5)
const PANEL_BG := Color(0.045, 0.05, 0.055, 0.96)
const CARD_BG := Color(1, 1, 1, 0.025)
const CARD_LINE := Color(1, 1, 1, 0.07)
const LINE := Color(1, 1, 1, 0.08)
const BTN_BG := Color(0.1, 0.105, 0.11, 0.92)
const BTN_BG_PRIMARY := Color(0.15, 0.155, 0.16, 0.95)
const PLACEHOLDER_BG := Color(0.075, 0.08, 0.085)

var _list: VBoxContainer
var _grid: Array = []          # rows of Buttons (one row per slot), then [back]
var _back: Button
var _dialog: Control           # confirm / rename overlay (one at a time)
var _worlds: WorldPicker
var _changed: bool = false
var _focus_after: Vector2i = Vector2i(-1, 0)
var _panel: PanelContainer
var _scroll: ScrollContainer
var _subtitle: Label
var _title: Label
var _compact: bool = false
var _cards: Array[PanelContainer] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.017, 0.02, 0.74)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	center.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_panel.add_child(vb)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 2)
	vb.add_child(head)
	_title = _text(tr("SAVE PROFILES"), "semibold", 22, UITheme.CREAM, 2)
	head.add_child(_title)
	_subtitle = _text(tr("Each profile has its own progress. Settings are shared."), "regular", 14, UITheme.MUTED)
	_subtitle.clip_text = true  # one line (a wrapping label's height follows its width, and the fit with it)
	_subtitle.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(_subtitle)
	vb.add_child(_rule())
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	vb.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	_list.minimum_size_changed.connect(func() -> void: _fit.call_deferred())
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	vb.add_child(foot)
	_back = Button.new()
	_back.text = tr("Back")
	_back.custom_minimum_size = Vector2(140, 38)
	_back.pressed.connect(func() -> void:
		Audio.play("click", 1.0, -4.0)
		close_picker())
	foot.add_child(_back)
	if DevHooks.has("profiles-demo"):
		_dev_demo()
	_compact = _want_compact()
	_rebuild()
	get_viewport().size_changed.connect(_on_screen_resized)


func open_picker() -> void:
	_subtitle.text = tr("Each profile has its own progress. Settings are shared.")
	visible = true
	_fit.call_deferred()
	if Settings.reduced_motion:
		modulate.a = 1.0
	else:
		modulate.a = 0.0
		create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC).tween_property(self, "modulate:a", 1.0, 0.18)
	_focus(Vector2i(SaveManager.profile_slot - 1, 0))
	match DevHooks.get_s("profiles-demo", "") if DevHooks.has("profiles-demo") else "":
		"rename": _rename.call_deferred(SaveManager.profile_slot)
		"delete": _delete.call_deferred(SaveManager.profile_slot)


func close_picker() -> void:
	visible = false
	closed.emit(_changed)


# --- Layout --------------------------------------------------------------------------------------

func _want_compact() -> bool:
	return get_viewport_rect().size.y < COMPACT_H


func _on_screen_resized() -> void:
	if not is_inside_tree():
		return
	if _want_compact() != _compact:
		_compact = not _compact
		var at: Vector2i = _focused_at()
		_rebuild()
		if visible:
			_focus(at)
	_fit.call_deferred()


## Panel width and the list's height: all three cards when they fit (they do at 1280x720, and
## compact at interface scale 1.5), else the list scrolls (the focus keeps itself in view).
func _fit() -> void:
	if not is_inside_tree():
		return
	var vp: Vector2 = get_viewport_rect().size
	var pad: int = 14 if _compact else 24
	_panel.add_theme_stylebox_override("panel", UITheme.box(PANEL_BG, UITheme.RUST, 1, 4, pad))
	_panel.custom_minimum_size.x = minf(PANEL_W, vp.x - 32.0)
	_subtitle.visible = not _compact
	_title.add_theme_font_size_override("font_size", 19 if _compact else 22)
	# Everything but the list, as laid out with the list at its least height (scrolling).
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.custom_minimum_size.y = 0.0
	var other: float = _panel.get_combined_minimum_size().y
	var room: float = vp.y - 24.0 - other
	if _list.get_combined_minimum_size().y <= room:
		_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED  # it fits: the list sets the height, no bar
	else:
		_scroll.custom_minimum_size.y = maxf(room, 60.0)


func _rebuild() -> void:
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_list.add_theme_constant_override("separation", 6 if _compact else 10)
	_grid = []
	_cards = []
	for n: int in range(1, SaveManager.PROFILES + 1):
		_list.add_child(_card(n))
	_grid.append([_back])
	_chain()
	_back.custom_minimum_size = Vector2(130 if _compact else 140, 32 if _compact else 38)
	_style_button(_back)
	_fit.call_deferred()


# --- Cards ---------------------------------------------------------------------------------

func _card(n: int) -> Control:
	var s: Dictionary = ProfileSlots.summary(n)
	var empty: bool = bool(s.get("empty", true))
	var active: bool = n == SaveManager.profile_slot
	var pc := PanelContainer.new()
	pc.name = "Profile%d" % n
	_cards.append(pc)
	_card_style(pc, false)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14 if _compact else 18)
	pc.add_child(hb)
	var primary: Callable = _new.bind(n, true) if empty else _continue.bind(n)
	var pic := ThumbView.new()
	pic.texture = null if empty else SaveThumb.texture_for_profile(n)
	pic.planet = "" if empty else str(s.get("world", ""))
	pic.custom_minimum_size = THUMB_COMPACT if _compact else THUMB
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pic.clicked.connect(func() -> void:
		Audio.play("click", 1.0, -4.0)
		primary.call())
	hb.add_child(pic)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4 if _compact else 6)
	hb.add_child(info)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	info.add_child(head)
	head.add_child(_text(str(s["name"]).to_upper(), "semibold", 17 if _compact else 19, UITheme.CREAM, 1))
	if active:
		head.add_child(_tag(tr("ACTIVE")))
	if empty:
		info.add_child(_text(tr("Empty slot"), "regular", 13 if _compact else 15, UITheme.MUTED))
	elif _compact:
		var bits: Array[String] = [_planet_text(s), ProfileSlots.hours(float(s["time_s"]))]
		var when: String = ProfileSlots.played_on(float(s.get("saved_unix", 0.0)))
		if when != "":
			bits.append(when)
		var line := _text("  ·  ".join(bits), "regular", 13, Color(UITheme.CREAM, 0.72))
		line.clip_text = true
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		info.add_child(line)
	else:
		info.add_child(_stats(s))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(gap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	info.add_child(row)
	var btns: Array = []
	if not empty:
		btns.append(_btn(row, tr("Continue"), _continue.bind(n), true))
	else:
		btns.append(_btn(row, tr("Play"), _new.bind(n, true), true))
	if not empty:
		btns.append(_btn(row, tr("Start over"), _new.bind(n, false)))
	# [g7] On a controller Rename opened a text box nobody could type in (only B left it). There is
	# no Rename on a controller; with a keyboard it is here as before.
	if not Settings.last_input_pad:
		btns.append(_btn(row, tr("Rename"), _rename.bind(n)))
	if not empty:
		btns.append(_btn(row, tr("Delete"), _delete.bind(n)))
	for b: Button in btns:
		b.focus_entered.connect(_card_style.bind(pc, true))
		b.focus_exited.connect(_card_style.bind(pc, false))
	_grid.append(btns)
	return pc


## The stat strip of a played profile: planet (and how many), play time, last played, the Bloom.
func _stats(s: Dictionary) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	hb.add_child(_stat(tr("Planet"), _planet_text(s), 156))
	hb.add_child(_stat(tr("Play time"), ProfileSlots.hours(float(s["time_s"])), 84))
	var when: String = ProfileSlots.played_on(float(s.get("saved_unix", 0.0)))
	if when != "":
		hb.add_child(_stat(tr("Last played"), when, 132))
	var bloom: int = int(s.get("bloom_pct", 0))
	if bloom > 0:  # post-game: shown once it has begun (a 0% would say nothing)
		var col: VBoxContainer = _stat(tr("Bloom"), "%d%%" % bloom, 64)
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(64, 3)
		bar.draw.connect(func() -> void:
			bar.draw_rect(Rect2(Vector2.ZERO, bar.size), Color(1, 1, 1, 0.1))
			bar.draw_rect(Rect2(Vector2.ZERO, Vector2(bar.size.x * clampf(bloom / 100.0, 0.0, 1.0), bar.size.y)), Color(UITheme.CREAM, 0.8)))
		col.add_child(bar)
		hb.add_child(col)
	return hb


## One stat: a small caps key over its value. `w`: the column's least width (the columns line up
## from card to card).
func _stat(key: String, value: String, w: float = 0.0) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.custom_minimum_size.x = w
	col.add_child(_text(key.to_upper(), "cond_semibold", 11, UITheme.MUTED, 2))
	col.add_child(_text(value, "medium", 16, UITheme.CREAM))
	return col


static func _planet_text(s: Dictionary) -> String:
	var w: int = int(s.get("worlds", 1))
	var world: String = TranslationServer.translate(str(s.get("world", "Verdance")))
	if w > 1:
		return "%s  ·  %s" % [world, TranslationServer.translate_plural("%d planet", "%d planets", w) % w]
	return world


## Two summary lines for a slot (pure): play time, worlds, current world; district and Bloom %.
## (The title's profile buttons show the first line.)
static func summary_text(s: Dictionary) -> Array[String]:
	if s.get("unreadable", false):
		return [TranslationServer.translate("Couldn’t read this save. Your files are unchanged."), ""]
	if bool(s.get("empty", true)):
		return [TranslationServer.translate("Empty slot"), ""]
	var w: int = int(s["worlds"])
	# TRANSLATORS: Save profile summary: play time, number of planets, the current planet's name.
	var a: String = TranslationServer.translate("%s  ·  %s  ·  on %s") % [ProfileSlots.hours(float(s["time_s"])),
		TranslationServer.translate_plural("%d planet", "%d planets", w) % w, str(s["world"])]
	if w <= 1:  # [one planet] a count of one planet only hints at others
		# TRANSLATORS: Save profile summary: play time and the planet's name.
		a = TranslationServer.translate("%s  ·  on %s") % [ProfileSlots.hours(float(s["time_s"])), str(s["world"])]
	var parts: Array[String] = []
	if str(s.get("district", "")) != "":
		parts.append(str(s["district"]))
	# TRANSLATORS: Save profile summary: how far the Bloom (restoration milestones) has come.
	parts.append(TranslationServer.translate("Bloom %d%%") % int(s["bloom_pct"]))
	# Only the game's three currencies: Cubes, Seeds, Parts.
	parts.append(L10nFmt.amount("cubes", float(s.get("cubes", 0.0)), false, str(s.get("planet", Currencies.VERDANCE))))  # [planets-money] that world's money
	parts.append(TranslationServer.translate("%s seeds") % Settings.fmt(BigNum.from_float(float(s.get("seeds", 0.0)))))
	parts.append(TranslationServer.translate_plural("%d part", "%d parts", int(s.get("parts", 0.0))) % int(s.get("parts", 0.0)))
	return [a, "  ·  ".join(parts)]


# --- Look ------------------------------------------------------------------------------------------

func _text(t: String, weight: String, px: int, col: Color, tracking: int = 0) -> Label:
	var l := UITheme.label(t, px, col)
	l.add_theme_font_override("font", UITheme.face(weight, tracking))
	l.add_theme_constant_override("shadow_outline_size", 0)
	return l


func _tag(t: String) -> Control:
	var pc := PanelContainer.new()
	var sb := UITheme.box(Color(0, 0, 0, 0), Color(1, 1, 1, 0.16), 1, 2, 0)
	sb.content_margin_left = 6
	sb.content_margin_right = 5
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", sb)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pc.add_child(_text(t, "cond_semibold", 11, Color(UITheme.CREAM, 0.7), 2))
	return pc


func _rule() -> Control:
	var r := ColorRect.new()
	r.color = LINE
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## The card's frame: a hairline; the card holding the focus gets an amber edge.
func _card_style(pc: PanelContainer, on: bool) -> void:
	if not is_instance_valid(pc):
		return
	var pad: int = 8 if _compact else 12
	var sb := UITheme.box(Color(1, 1, 1, 0.05) if on else CARD_BG, Color(UITheme.GOLD, 0.7) if on else CARD_LINE, 1, 3, pad)
	if on:
		sb.border_width_left = 3
		sb.content_margin_left = pad - 2
	pc.add_theme_stylebox_override("panel", sb)


## Graphite buttons, hairline; hover and focus in amber (no scale, no glow).
func _style_button(b: Button, primary: bool = false) -> void:
	var h: int = 12 if _compact else 16
	var mk := func(bg: Color, line: Color) -> StyleBoxFlat:
		var sb := UITheme.box(bg, line, 1, 2, 0)
		sb.content_margin_left = h
		sb.content_margin_right = h
		sb.content_margin_top = 4
		sb.content_margin_bottom = 5
		return sb
	b.add_theme_stylebox_override("normal", mk.call(BTN_BG_PRIMARY if primary else BTN_BG, Color(1, 1, 1, 0.16 if primary else 0.1)))
	b.add_theme_stylebox_override("hover", mk.call(Color(0.14, 0.13, 0.11, 0.96), Color(UITheme.GOLD, 0.8)))
	b.add_theme_stylebox_override("pressed", mk.call(Color(0.22, 0.16, 0.07, 0.96), UITheme.GOLD))
	b.add_theme_stylebox_override("hover_pressed", mk.call(Color(0.22, 0.16, 0.07, 0.96), UITheme.GOLD))
	b.add_theme_stylebox_override("focus", mk.call(Color(0, 0, 0, 0), UITheme.GOLD))
	b.add_theme_font_override("font", UITheme.face("semibold" if primary else "medium", 0))
	b.add_theme_font_size_override("font_size", 14 if _compact else 15)
	b.add_theme_color_override("font_color", UITheme.CREAM)
	for k: String in ["font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color"]:
		b.add_theme_color_override(k, UITheme.GOLD)


func _btn(row: HBoxContainer, text: String, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(96 if _compact else 108, 30 if _compact else 34)
	_style_button(b, primary)
	b.pressed.connect(func() -> void:
		Audio.play("click", 1.0, -4.0)
		cb.call())
	b.focus_entered.connect(func() -> void: Audio.play("focus", 1.6, -18.0, 0.0))
	row.add_child(b)
	return b


## Focus grid: left/right along a slot's buttons, up/down between slots (same column, clamped).
func _chain() -> void:
	for r: int in _grid.size():
		var row: Array = _grid[r]
		for c: int in row.size():
			var b: Button = row[c]
			var up: Array = _grid[wrapi(r - 1, 0, _grid.size())]
			var dn: Array = _grid[wrapi(r + 1, 0, _grid.size())]
			b.focus_neighbor_left = b.get_path_to(row[maxi(c - 1, 0)])
			b.focus_neighbor_right = b.get_path_to(row[mini(c + 1, row.size() - 1)])
			b.focus_neighbor_top = b.get_path_to(up[mini(c, up.size() - 1)])
			b.focus_neighbor_bottom = b.get_path_to(dn[mini(c, dn.size() - 1)])


func _focus(at: Vector2i) -> void:
	var r: int = clampi(at.x, 0, _grid.size() - 1)
	var row: Array = _grid[r]
	(row[clampi(at.y, 0, row.size() - 1)] as Button).call_deferred("grab_focus")


func _focused_at() -> Vector2i:
	var f: Control = get_viewport().gui_get_focus_owner()
	for r: int in _grid.size():
		var c: int = (_grid[r] as Array).find(f)
		if c >= 0:
			return Vector2i(r, c)
	return Vector2i(SaveManager.profile_slot - 1, 0)


# --- Actions -------------------------------------------------------------------------------

func _use(n: int) -> void:
	if n == SaveManager.profile_slot:
		return  # already loaded (CradleBoot)
	_changed = true
	SaveManager.set_profile(n)
	CradleMode.reload_for_profile()


func _continue(n: int) -> void:
	_use(n)
	if CradleMode.worlds().size() > 1:
		# Profile, then world (ui/world_picker.gd).
		if _worlds:
			_worlds.queue_free()
		_worlds = WorldPicker.new()
		add_child(_worlds)
		_worlds.picked.connect(_continue_world)
		_worlds.closed.connect(func() -> void: _focus(Vector2i(n - 1, 0)))
		_worlds.open_picker()
		return
	_continue_world(CradleMode.current_index())


func _continue_world(i: int) -> void:
	if CradleMode.select_world(i):
		go.emit()
		return
	if is_instance_valid(_worlds) and _worlds.visible:
		_worlds.close_picker()
	if not visible:
		open_picker()
	_subtitle.text = tr("Couldn’t read this save. Your files are unchanged.")


func _new(n: int, empty: bool) -> void:
	var start := func() -> void:
		_use(n)
		if start_new_game():
			go.emit()
	if empty:
		start.call()
		return
	_confirm(tr("START OVER IN %s?") % str(ProfileSlots.summary(n)["name"]).to_upper(),
		tr("Everything in this profile will be erased. The other profiles stay as they are."),
		tr("Erase and start"), start, Vector2i(n - 1, 1), n)


## A fresh campaign in the current profile (it keeps its name).
static func start_new_game() -> bool:
	if not CradleMode.reset_all():
		return false
	GameState.new_game()
	return true


func _delete(n: int) -> void:
	var del: Callable = func() -> void:
		SaveManager.delete_profile(n)
		if n == SaveManager.profile_slot:
			CradleMode.reload_for_profile()
		_changed = true
		_rebuild()
		_focus(Vector2i(n - 1, 0))
	_confirm(tr("DELETE %s?") % str(ProfileSlots.summary(n)["name"]).to_upper(),
		tr("This profile's progress will be erased. This can't be undone."),
		tr("Delete"), del, Vector2i(n - 1, 0), n)


func _rename(n: int) -> void:
	_close_dialog()
	var box: VBoxContainer = _dialog_box(tr("RENAME PROFILE"))
	var le := LineEdit.new()
	le.text = ProfileSlots.summary(n)["name"]
	le.max_length = ProfileSlots.NAME_MAX
	le.custom_minimum_size = Vector2(400, 44)
	le.select_all_on_focus = true
	_style_line_edit(le)
	box.add_child(le)
	var ok: Callable = func() -> void:
		if ProfileSlots.rename(n, le.text):
			_changed = true
		_close_dialog()
		_rebuild()
		_focus(Vector2i(n - 1, 0))
	le.text_submitted.connect(func(_t: String) -> void: ok.call())
	var row: Array[Button] = _dialog_buttons(box, tr("Cancel"), tr("Save"), ok, Vector2i(n - 1, 0))
	le.focus_neighbor_bottom = le.get_path_to(row[1])
	row[0].focus_neighbor_top = row[0].get_path_to(le)
	row[1].focus_neighbor_top = row[1].get_path_to(le)
	le.call_deferred("grab_focus")


func _style_line_edit(le: LineEdit) -> void:
	var normal := UITheme.box(Color(0.025, 0.028, 0.032, 0.95), Color(1, 1, 1, 0.14), 1, 2, 10)
	le.add_theme_stylebox_override("normal", normal)
	le.add_theme_stylebox_override("focus", UITheme.box(Color(0, 0, 0, 0), UITheme.GOLD, 1, 2, 10))
	le.add_theme_font_override("font", UITheme.face("medium", 0))
	le.add_theme_font_size_override("font_size", 18)
	le.add_theme_color_override("font_color", UITheme.CREAM)
	le.add_theme_color_override("caret_color", UITheme.GOLD)
	le.add_theme_color_override("selection_color", Color(UITheme.GOLD, 0.3))
	le.add_theme_color_override("font_selected_color", UITheme.CREAM)


## A question before an erase. `n`: the profile it is about (its picture is shown beside the text).
func _confirm(title: String, msg: String, yes_text: String, yes: Callable, back_to: Vector2i, n: int = 0) -> void:
	_close_dialog()
	var box: VBoxContainer = _dialog_box(title)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	box.add_child(hb)
	if n > 0 and not _compact:
		var s: Dictionary = ProfileSlots.summary(n)
		var pic := ThumbView.new()
		pic.texture = SaveThumb.texture_for_profile(n)
		pic.planet = str(s.get("world", "")) if not bool(s.get("empty", true)) else ""
		pic.custom_minimum_size = Vector2(160, 90)
		pic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(pic)
	var m := _text(msg, "regular", 15, UITheme.CREAM)
	m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.custom_minimum_size = Vector2(320 if n > 0 and not _compact else 420, 0)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(m)
	var run: Callable = func() -> void:
		_close_dialog()
		yes.call()
	var row: Array[Button] = _dialog_buttons(box, tr("Cancel"), yes_text, run, back_to)
	row[0].call_deferred("grab_focus")


func _dialog_box(title: String) -> VBoxContainer:
	_dialog = Control.new()
	_dialog.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_dialog)
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.017, 0.02, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog.add_child(center)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UITheme.box(Color(0.05, 0.055, 0.06, 0.98), Color(1, 1, 1, 0.16), 1, 4, 22))
	pc.custom_minimum_size.x = minf(560.0, get_viewport_rect().size.x - 32.0)
	center.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	pc.add_child(vb)
	var t := _text(title, "semibold", 20, UITheme.CREAM, 2)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(t)
	vb.add_child(_rule())
	return vb


func _dialog_buttons(box: VBoxContainer, no_text: String, yes_text: String, yes: Callable, back_to: Vector2i) -> Array[Button]:
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_END
	hb.add_theme_constant_override("separation", 10)
	box.add_child(hb)
	var no := Button.new()
	no.text = no_text
	no.custom_minimum_size = Vector2(130, 38)
	_style_button(no)
	no.pressed.connect(func() -> void:
		Audio.play("click", 1.0, -4.0)
		_close_dialog()
		_focus(back_to))
	hb.add_child(no)
	var y := Button.new()
	y.text = yes_text
	y.custom_minimum_size = Vector2(150, 38)
	_style_button(y, true)
	y.pressed.connect(func() -> void:
		Audio.play("click", 1.0, -4.0)
		yes.call())
	hb.add_child(y)
	no.focus_neighbor_right = no.get_path_to(y)
	y.focus_neighbor_left = y.get_path_to(no)
	no.focus_neighbor_left = no.get_path_to(no)
	y.focus_neighbor_right = y.get_path_to(y)
	_focus_after = back_to
	return [no, y]


func _close_dialog() -> void:
	if _dialog and is_instance_valid(_dialog):
		_dialog.queue_free()
	_dialog = null


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event.is_action_pressed("ui_cancel"):
		return
	if _worlds and is_instance_valid(_worlds) and _worlds.visible:
		return  # the world list handles its own cancel
	get_viewport().set_input_as_handled()
	if _dialog:
		_close_dialog()
		_focus(_focus_after)
	else:
		close_picker()


## Dev (--profiles-demo, stills): the sample profiles (--sample-profiles) get last-played stamps a
## day and a few weeks before the real profile's save, and some Bloom, so every card shows its lines.
func _dev_demo() -> void:
	var anchor: float = float(ProfileSlots.summary(1).get("saved_unix", 0.0))
	var k: int = 0
	for n: int in ProfileSlots.dev_summaries:
		var s: Dictionary = ProfileSlots.dev_summaries[n]
		k += 1
		if anchor > 0.0:
			s["saved_unix"] = anchor - 86400.0 * (1.0 if k == 1 else 23.0) - 3600.0 * 2.5 * k
		s["bloom_pct"] = [0, 0, 14, 63][clampi(n, 0, 3)]
		if n == 3:
			s["worlds"] = 2


## A profile's picture: the saved world, or a flat graphite panel with the planet's name and a
## faint horizon (no picture yet, or another computer's save). Click: the card's first action.
class ThumbView:
	extends Control

	signal clicked

	var texture: Texture2D
	var planet: String = ""
	var _hover: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		clip_contents = true
		mouse_entered.connect(func() -> void:
			_hover = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hover = false
			queue_redraw())

	func _gui_input(event: InputEvent) -> void:
		var mb := event as InputEventMouseButton
		if mb and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and Rect2(Vector2.ZERO, size).has_point(mb.position):
			accept_event()
			clicked.emit()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if texture:
			var ts: Vector2 = texture.get_size()
			var want: float = r.size.x / maxf(r.size.y, 1.0)
			var src := Rect2(Vector2.ZERO, ts)
			if ts.x / maxf(ts.y, 1.0) > want:  # wider than the frame: crop the sides
				src.size.x = ts.y * want
				src.position.x = (ts.x - src.size.x) * 0.5
			else:
				src.size.y = ts.x / want
				src.position.y = (ts.y - src.size.y) * 0.5
			draw_texture_rect_region(texture, r, src)
		else:
			draw_rect(r, ProfilePicker.PLACEHOLDER_BG)
			# a planet's horizon low in the frame: one hairline arc
			var rad: float = r.size.x * 1.6
			var c := Vector2(r.size.x * 0.5, r.size.y * 0.72 + rad)
			var half: float = asin(clampf(r.size.x * 0.56 / rad, 0.0, 1.0))
			draw_arc(c, rad, -PI * 0.5 - half, -PI * 0.5 + half, 48, Color(1, 1, 1, 0.09), 1.0, true)
			if planet != "":
				var f: Font = UITheme.face("cond_semibold", 3)
				var px: int = 12 if r.size.y > 90.0 else 11
				var t: String = TranslationServer.translate(planet).to_upper()
				var w: float = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
				draw_string(f, Vector2((r.size.x - w) * 0.5, r.size.y * 0.47), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(UITheme.CREAM, 0.5))
		draw_rect(r, Color(UITheme.GOLD, 0.8) if _hover else Color(1, 1, 1, 0.12), false, 1.0)

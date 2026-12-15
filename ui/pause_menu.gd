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
# [hud2] The fit (_fit): the panel, its title and button box, the key strip, and what it was fitted to.
var _panel: PanelContainer
var _title: Label
var _vb: VBoxContainer
var _btn_box: VBoxContainer
var _btn_pad: MarginContainer  # the list's side margins: a gutter for the scroll bar when it scrolls
var _scroll: ScrollContainer
var _hints: KeyHints
var _fit_sig: String = ""
var _status: Label
## [menus] Ticks (ms) of the last save this session, -1 before the first; see _saved_text().
var _saved_ms: int = -1
var _status_t: float = 0.0

## [hud2] The menu keeps this far from the top and bottom of the screen; a screen too short for it
## (UI scale 1.5 with every late-game entry) packs the buttons tighter, then scrolls the list.
const EDGE: float = 16.0
## Per level: [button height, gap between buttons, panel padding, title px].
const FIT: Array = [[46.0, 10, 22, 28], [40.0, 5, 14, 22]]
## Space between the buttons and the scroll bar when the list scrolls.
const SCROLL_GAP: float = 6.0
## The key strip's bottom margin, and the clear gap it keeps under the menu (else it stays hidden).
const KEYS_BOTTOM: int = 28
const KEYS_GAP: float = 14.0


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
	_panel = panel
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)
	_vb = outer
	var title := UITheme.label(tr("Paused"), 28, UITheme.CREAM)  # [menus] set in Barlow SemiBold, not shouted
	title.add_theme_font_override("font", UITheme.face("semibold"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(title)
	_title = title
	# [menus] One quiet line: the profile, the time played and how long ago the game was saved.
	_status = UITheme.label("", 14, UITheme.MUTED)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	outer.add_child(_status)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	outer.add_child(gap)
	# [hud2] The buttons sit in a list that scrolls only when even the packed menu is taller than
	# the screen (_fit); otherwise it is a plain column.
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.focus_mode = Control.FOCUS_NONE
	outer.add_child(_scroll)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_pad = MarginContainer.new()
	_btn_pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_btn_pad)
	_btn_pad.add_child(vb)
	_btn_box = vb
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
	var keeps: Button = _button(vb, tr("Keepsakes"), func() -> void:  # [extras] radio, album, nursery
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
	keys_mc.add_theme_constant_override("margin_bottom", KEYS_BOTTOM)
	_hints = KeyHints.new(KeyHints.Mode.PAUSE)
	_hints.size_flags_horizontal = Control.SIZE_SHRINK_CENTER  # [hud2] the pill hugs its keys
	keys_mc.add_child(_hints)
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
		_fit()  # [onboard] [ui4] [hud2]
		_settings_btn.grab_focus())
	_root.add_child(_settings)
	_root.visible = false
	get_viewport().size_changed.connect(_refit)
	EventBus.game_saved.connect(_on_saved)  # [menus] "Saved N min ago"
	if SaveManager.has_save():
		_saved_ms = Time.get_ticks_msec()  # loaded from it: everything up to now is on disk  # [hud2] a new window size or UI scale while it is open
	if DevHooks.get_s("open", "") == "pause":  # dev (shots): --open=pause opens it just before --shot
		_dev_open.call_deferred()


## Dev: --open=pause opens the menu 4 s before --shot-delay (or at --pause-at=S, wall clock).
func _dev_open() -> void:
	await DevHooks.wait_wall(DevHooks.get_f("pause-at", maxf(1.0, DevHooks.get_f("shot-delay", 6.0) - 4.0)))
	if is_inside_tree() and not is_open:
		open_menu()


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
		rb.visible = Tunes.radio_open() or Tunes.glim_built()
		rb.text = PromptGlyph.shortcut(tr("Juno settings")+"  [%s]" if Tunes.glim_built() else tr("Radio  [%s]"), TunesPicker.ACTION)
	var kb: Button = _menu.find_child("KeepsakesBtn", true, false) as Button  # [v6screens]
	if kb:
		kb.visible = not ExtrasPanel.open_tabs().is_empty()
	var fb: Button = _menu.find_child("FilmBtn", true, false) as Button  # [v11film]
	if fb:
		fb.visible = Intro.rewatch_offered(get_parent())
	LateMenu.refresh(self)  # [late] show Garden Mode / Ark Bridge once they are open
	_link_focus()
	_refresh_status()
	_fit()
	UISfx.play(&"open")  # [menus]
	_first.call_deferred("grab_focus")


## [menus] "Profile 1  ·  2h 05m  ·  Saved 1 min ago". The save's age counts from the last save
## this session (or from the load: what was loaded is what is on disk); never the system clock
## (tests/test_offline_gone.gd). Before a new game's first save the line leaves it out.
func _refresh_status() -> void:
	if _status == null:
		return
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


func _refit() -> void:
	if is_open:
		_fit()


## [hud2] Checked each frame while open: a new window size or UI scale, an entry shown or hidden,
## or the key strip rebuilt (another device, another language) fits the menu again.
func _process(delta: float) -> void:
	if not is_open or _panel == null:
		return
	_status_t += delta
	if _status_t >= 5.0:  # [menus] the autosave runs while paused too
		_status_t = 0.0
		_refresh_status()
	if _sig() != _fit_sig:
		_fit()


func _sig() -> String:
	var n: int = 0
	for b: Button in _buttons:
		if is_instance_valid(b) and b.visible:
			n += 1
	var keys: int = _hints.item_count() if _hints else 0
	return "%s|%d|%d|%s" % [get_viewport().get_visible_rect().size, n, keys, _settings.is_open if _settings else false]


## [ui4] [hud2] Fits the menu to the screen: a short screen (big UI scale) packs the buttons
## tighter and, if even that is too tall, scrolls them; the key strip wraps to the screen's width
## and only shows where it stays clear of the menu (never off the edge, never over a button).
func _fit() -> void:
	if _panel == null:
		return
	_fit_sig = _sig()
	var view: Vector2 = get_viewport().get_visible_rect().size
	var room: float = view.y - 2.0 * EDGE
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size.y = 0.0
	_set_gutter(0.0)
	for lv: int in FIT.size():
		_set_level(lv)
		if _panel.get_combined_minimum_size().y <= room:
			break
	var ph: float = _panel.get_combined_minimum_size().y
	if ph > room:  # still too tall: the list scrolls (the focus keeps the chosen entry in view)
		var list_h: float = _btn_box.get_combined_minimum_size().y
		_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		# Whole buttons only: the list's window ends on a button's edge, never on a sliver of one.
		var sep: float = float(_btn_box.get_theme_constant("separation"))
		var row: float = _buttons[0].get_combined_minimum_size().y + sep
		var rows: int = maxi(3, floori((list_h - (ph - room) + sep) / row))
		_scroll.custom_minimum_size.y = rows * row - sep
		# The bar gets a gutter of its own and the buttons stay centred under the title: as much
		# room on their left as the bar and its gap take on their right.
		_set_gutter(_scroll.get_v_scroll_bar().get_combined_minimum_size().x + SCROLL_GAP)
		ph = _panel.get_combined_minimum_size().y
	if _center_keys == null or _hints == null:
		return
	var pad: float = _hints.get_theme_stylebox("panel").get_minimum_size().x
	_hints.wrap_w = minf(KeyHints.PAUSE_W, view.x - 48.0 - pad)
	var keys_top: float = view.y - KEYS_BOTTOM - _hints.height_at(_hints.wrap_w)
	var menu_bottom: float = (view.y + ph) * 0.5
	_center_keys.visible = _menu.visible and not (_settings and _settings.is_open) and keys_top >= menu_bottom + KEYS_GAP


func _set_gutter(w: float) -> void:
	_btn_pad.add_theme_constant_override("margin_left", roundi(w))
	_btn_pad.add_theme_constant_override("margin_right", roundi(SCROLL_GAP) if w > 0.0 else 0)


## One step of the fit: button height, gaps, padding and title size (FIT).
func _set_level(lv: int) -> void:
	var f: Array = FIT[lv]
	for b: Button in _buttons:
		if is_instance_valid(b):
			b.custom_minimum_size.y = float(f[0])
	_btn_box.add_theme_constant_override("separation", int(f[1]))
	_vb.add_theme_constant_override("separation", int(f[1]))
	var sb: StyleBox = _panel.get_theme_stylebox("panel")
	if sb is StyleBoxFlat:
		for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			(sb as StyleBoxFlat).set_content_margin(side, float(f[2]))
	_title.add_theme_font_size_override("font_size", int(f[3]))


## [hud2] For tests and audits: the fit level in use (0 = full size) and whether the list scrolls.
func fit_state() -> Dictionary:
	var lv: int = 0
	for i: int in FIT.size():
		if is_equal_approx(_buttons[0].custom_minimum_size.y, float(FIT[i][0])):
			lv = i
	return {"level": lv, "scrolls": _scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED, "keys": _center_keys.visible}


func close_menu() -> void:
	is_open = false
	if _settings.is_open:
		_settings.close_panel()
	_root.visible = false
	get_tree().paused = false
	Settings.save_settings()
	UISfx.play(&"close")  # [menus]
	EventBus.ui_modal_changed.emit(false)
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and not _settings.is_open and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		close_menu()
		get_viewport().set_input_as_handled()

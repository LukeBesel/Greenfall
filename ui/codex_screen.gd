class_name CodexScreen
extends CanvasLayer
## Codex (a page of Juno's button, and in the pause menu).
##   Codex        entries for junk, plants, robots, memory shards and landmarks you have found
##   Achievements every achievement with progress
##   Stats        lifetime stats
##   Curiosities  every easter egg: a silhouette and a hint until found, then its story
##   Collection   keepsakes, trinkets and Museum progress
##   Artists      music and credits
##   Said lately  the last lines anybody spoke (ui/said_lately.gd)
## What is found stands in front, with its name; what is still out there is one small dim shape each,
## which gives its hint. The chosen one is cyan and shows on the right.

signal closed

const OrbitEmblem := preload("res://ui/orbit_emblem.gd")
const FavourMemories := preload("res://ui/favour_memories.gd")

# l10n:begin
const TABS: Array[Dictionary] = [
	{"id": "codex", "name": "Codex"},
	{"id": "achievements", "name": "Achievements"},
	{"id": "stats", "name": "Stats"},
	{"id": "curiosities", "name": "Curiosities"},
	{"id": "collection", "name": "Collection"},
	{"id": "artists", "name": "Artists"},  # [tunes]
	{"id": "said", "name": "Said lately"},
]
# l10n:end
## The widest and tallest the book gets: on a large or ultra-wide screen it stays in the middle.
const MAX_SIZE := Vector2(1160, 780)
const COLLECT_COLOR := Color(0.42, 0.76, 0.84)  # the drawn things: a calmer cyan than the lines
const CHIP: float = 40.0
const STAMP: float = 76.0

var is_open: bool = false
var _hidden_hud: Array[CanvasLayer] = []
var _root: Control
var _panel: PanelContainer
var _body: Control
var _tab: String = "codex"
var _last_entry := ""
var _tab_buttons: Dictionary = {}
var _close_btn: Button
var _summary: Label
var _tween: Tween
# Curiosities tab detail pane.
var _c_pic: Control
var _c_where: Label
var _c_name: Label
var _c_text: Label
var _c_quote: Label
var _c_reward: Label
# Codex tab detail pane.
var _d_icon: ResearchIcons.IconView
var _d_mark: OrbitEmblem
var _d_art: HBoxContainer
var _d_cat: Label
var _d_name: Label
var _d_desc: Label
var _d_watch: Button
var _chosen: Button


func _ready() -> void:
	layer = 24
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.025, 0.03, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		mc.add_theme_constant_override(side, 40)
	_root.add_child(mc)
	_margins = mc
	_root.resized.connect(_fit_margins)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", Inst.panel(20))
	mc.add_child(_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	_panel.add_child(vb)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	vb.add_child(header)
	header.add_child(Inst.header(tr("CODEX")))
	_summary = UITheme.label("", 14, UITheme.MUTED)
	_summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # [vqa] wraps in long languages
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.custom_minimum_size.x = 100  # [v6screens] was 160: the header fits 853 px in every language
	header.add_child(_summary)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	var close := CloseButton.new()
	_close_btn = close
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_screen)
	header.add_child(close)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	vb.add_child(tabs)
	for t: Dictionary in TABS:
		var b := Button.new()
		b.text = tr(str(t["name"]))
		b.custom_minimum_size = Vector2(72, 42)  # [vqa] was 150: five tabs + the prompt overflowed the Deck at 110%; [ui4] 100: six tabs at 125%
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # [v6screens] two lines on a narrow screen instead of "Achieve..."
		b.focus_mode = Control.FOCUS_ALL  # the arrow keys reach the tabs too
		b.pressed.connect(_set_tab.bind(str(t["id"])))
		tabs.add_child(b)
		_tab_buttons[str(t["id"])] = b
	_bumpers = PromptLabel.new("{pad:ui_tab_prev}{pad:ui_tab_next}", 13)  # a keyboard player uses the mouse or the arrows
	tabs.add_child(_bumpers)
	Settings.input_device_changed.connect(_on_device)
	_on_device(Settings.last_input_pad)
	_body = MarginContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_body)
	_root.visible = false
	_panel.resized.connect(_fit_header)
	_fit_header.call_deferred()


var _margins: MarginContainer
var _bumpers: PromptLabel


func _on_device(pad: bool) -> void:
	_bumpers.visible = pad


## The book has a sensible size and stays in the middle. A short or narrow screen (UI scale 1.5) keeps every px. Juno's tabs stay clear on top.
func _fit_margins() -> void:
	_close_btn.visible = JunoHub.inset <= 0.0  # Juno's bar has the key and the cross for every page
	fit_book(_margins, _root.size, JunoHub.inset)


## The margins of a book of pages (this one and the Keepsakes) in a view; `inset` stays free on top.
static func fit_book(margins: MarginContainer, view: Vector2, inset: float = 0.0) -> void:
	var m: float = 40.0 if view.y >= 600.0 and view.x >= 1000.0 else 10.0
	var side: float = maxf(m, (view.x - MAX_SIZE.x) * 0.5)
	var top: float = maxf(m, (view.y - MAX_SIZE.y) * 0.5)
	var bottom: float = top
	if inset > 0.0:
		top = inset
		bottom = maxf(m, view.y - top - MAX_SIZE.y)
	for k: String in ["margin_left", "margin_right"]:
		margins.add_theme_constant_override(k, int(side))
	margins.add_theme_constant_override("margin_top", int(top))
	margins.add_theme_constant_override("margin_bottom", int(bottom))


## [g7] At the largest interface scale the six equal tabs were 86 px each and "Achievements" broke
## inside the word ("Achieveme / nts"). Each tab now gets the width its own word needs, at the
## largest type size at which the row fits (wrapping stays only as the last resort).
func _fit_header() -> void:
	if _panel == null or _tab_buttons.is_empty():
		return
	var room: float = _panel.size.x - 40.0 - 60.0  # the panel's padding, the Q/E glyphs
	var gaps: float = 8.0 * _tab_buttons.size()
	var first: Button = _tab_buttons.values()[0]
	var font: Font = first.get_theme_font("font")
	var done: bool = false
	for fs: int in [16, 15, 14, 13, 12]:
		var total: float = gaps
		for b: Button in _tab_buttons.values():
			total += font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 22.0
		if total > room and fs > 12:
			continue
		done = total <= room
		for b: Button in _tab_buttons.values():
			b.add_theme_font_size_override("font_size", fs)
			b.autowrap_mode = TextServer.AUTOWRAP_OFF if done else TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size.x = font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 22.0 if done else 72.0
		break


## The exhibit the Collection opens at next: the plaque Lumi reads in the Museum (systems/museum.gd).
static var wanted_exhibit: String = ""


func open_screen(tab: String = "") -> void:
	if tab != "":
		_tab = tab
	if not is_open:
		_hidden_hud = HoloFrame.hide_hud(get_tree(), layer)  # a message showed through the glass
	is_open = true
	Codex.scan(null)
	if tab == "" and str(GameState.flags.get("codex_lesson", "")) != "":
		_tab = "codex"
	_fit_margins()
	_root.visible = true
	_build_tab()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	EventBus.ui_modal_changed.emit(true)
	Audio.play("whoosh", 1.5, -14.0, 0.04, "menu")
	if _tween:
		_tween.kill()
	_root.modulate.a = 0.0
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.97, 0.97)
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_root, "modulate:a", 1.0, 0.18)
	_tween.tween_property(_panel, "scale", Vector2.ONE, 0.22)


func close_screen() -> void:
	if not is_open:
		return
	is_open = false
	HoloFrame.show_hud(_hidden_hud)
	EventBus.ui_modal_changed.emit(false)
	Audio.play("click", 0.8, -8.0)
	if _tween:
		_tween.kill()
	_panel.pivot_offset = _panel.size * 0.5
	_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_tween.tween_property(_root, "modulate:a", 0.0, 0.14)
	_tween.tween_property(_panel, "scale", Vector2(0.97, 0.97), 0.14)
	_tween.chain().tween_callback(func() -> void:
		if not is_open:
			_root.visible = false)
	closed.emit()


func _set_tab(id: String) -> void:
	if id == _tab:
		return
	_tab = id
	Audio.play("click", 1.1, -8.0)
	_build_tab()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if Settings.just_pressed(event, "ui_tab_next") or Settings.just_pressed(event, "ui_tab_prev"):
		var i: int = 0
		for k: int in TABS.size():
			if TABS[k]["id"] == _tab:
				i = k
		var step: int = 1 if Settings.just_pressed(event, "ui_tab_next") else TABS.size() - 1
		_set_tab(str(TABS[(i + step) % TABS.size()]["id"]))
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if MenuNav.opener(event, "open_juno") or Settings.just_pressed(event, "pause") or Settings.just_pressed(event, "ui_cancel"):
		close_screen()
		get_viewport().set_input_as_handled()


func _build_tab() -> void:
	for c: Node in _body.get_children():
		# A tab can change before the next frame. Discard its controls and
		# deferred focus requests together, including a whole collection grid.
		c.free()
	for id: String in _tab_buttons:
		var b: Button = _tab_buttons[id]
		var on: bool = id == _tab
		Inst.tab(b, on)
	_fit_header()
	_chosen = null
	# [ui5] One counter, for the tab you're on (four on one line wrapped and restated the tabs).
	match _tab:
		"curiosities":
			_summary.text = tr("%d / %d curiosities") % [Codex.curiosities_found(), Codex.curiosities_total()]
		"collection":
			_summary.text = tr("%d / %d complete") % [Museum.filled(), Museum.exhibits().size()]
		"achievements":
			_summary.text = tr("%d / %d achievements") % [Achievements.shown_unlocked_count(), Achievements.shown_defs().size()]
		"codex":
			var entries := _entry_counts()
			_summary.text = tr("%d / %d entries") % [entries.x, entries.y]
		"artists":
			_summary.text = tr("%d / %d known") % [Tunes.known_artists().size(), Tunes.listed_artists().size()]
		_:
			_summary.text = ""
	var first: Control = null
	match _tab:
		"codex":
			first = _build_codex()
		"achievements":
			first = _build_achievements()
		"stats":
			first = _build_stats()
		"curiosities":
			first = _build_curiosities()
		"collection":
			first = _build_collection()
		"artists":
			first = CodexArtists.build(self, _body)  # [tunes]
		"said":
			first = SaidLately.build(_body)
	_focus_first = first if first else _tab_buttons[_tab]  # an empty page has nothing to stand on
	_focus_tab.call_deferred()


var _focus_first: Control


func _focus_tab() -> void:
	if is_open and is_instance_valid(_focus_first) and _focus_first.is_visible_in_tree():
		_focus_first.grab_focus()
		_show_focus()


## Focus taken before the page is laid out scrolled it to a wrong place: show the top, or as far
## down as the chosen thing needs.
func _show_focus() -> void:
	_in_frames(2, _bring_focus_into_view)


## Connected and not awaited: a book closed and gone before then is simply forgotten.
func _in_frames(n: int, then: Callable) -> void:
	var step: Callable = then if n <= 1 else _in_frames.bind(n - 1, then)
	if not get_tree().process_frame.is_connected(step):  # two tabs in one frame ask once
		get_tree().process_frame.connect(step, CONNECT_ONE_SHOT)


func _bring_focus_into_view() -> void:
	if not is_open or not is_instance_valid(_focus_first) or not _focus_first.has_focus():
		return
	var n: Node = _focus_first.get_parent()
	while n != null and not n is ScrollContainer:
		n = n.get_parent()
	if n:
		(n as ScrollContainer).scroll_vertical = 0
		_in_frames(1, _ensure_focus_seen)


func _ensure_focus_seen() -> void:
	var n: Node = _focus_first if is_instance_valid(_focus_first) else null
	while n != null and not n is ScrollContainer:
		n = n.get_parent()
	if n:
		(n as ScrollContainer).ensure_control_visible(_focus_first)


func _scroll() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	return sc


## Name tiles share one width: the longest name fits, and each row fills the list. (They were a fixed
## width and cut long names, "Employee of the Mont".) Names past TILE_MAX take a second line.
const TILE_MAX: float = 300.0


static func _fit_tiles(flow: HFlowContainer, base: float, most: float = TILE_MAX) -> void:
	var need: float = base
	for b: Node in flow.get_children():
		var tile := b as Button
		tile.clip_text = false
		var font := tile.get_theme_font("font")
		var fs := tile.get_theme_font_size("font_size")
		var w := ceilf(font.get_string_size(tile.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) + tile.get_theme_stylebox("normal").get_minimum_size().x + 4.0
		need = maxf(need, minf(w, most))
		if w > most:
			tile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var place := func() -> void:
		var per_row := maxi(1, floori((flow.size.x + 8.0) / (need + 8.0)))
		var width := maxf(need, floorf((flow.size.x - 8.0 * (per_row - 1)) / per_row))
		for b: Node in flow.get_children():
			if (b as Button).custom_minimum_size.x != width:
				(b as Button).custom_minimum_size.x = width
	flow.resized.connect(place)
	place.call()


# --- Parts the pages share ------------------------------------------------------------

## A page with a list on the left and the chosen thing on the right: returns [list, detail].
func _two_panes() -> Array:
	return split(_body)


static func split(body: Control, ratio: float = 1.6) -> Array:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	body.add_child(hb)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_stretch_ratio = ratio
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	hb.add_child(sc)
	var mc := MarginContainer.new()  # room for the focus line at the edges, and clear of the scroll bar
	mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["margin_left", "margin_top", "margin_bottom"]:
		mc.add_theme_constant_override(side, 4)
	mc.add_theme_constant_override("margin_right", 12)
	sc.add_child(mc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	mc.add_child(list)
	var det := PanelContainer.new()
	var glass: StyleBoxFlat = UITheme.row_box()
	glass.set_content_margin_all(20)
	det.add_theme_stylebox_override("panel", glass)
	det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(det)
	var dsc := ScrollContainer.new()  # [v6screens] scrolls on a short screen (tools/ui_audit.gd)
	dsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Room is kept for the bar: a picture's height follows the width, so a bar that takes width away could
	# come and go without end in one frame (tests/test_codex_scroll_settles.gd).
	dsc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	dsc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	det.add_child(dsc)
	var dv := VBoxContainer.new()
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dv.add_theme_constant_override("separation", 8)
	dsc.add_child(dv)
	return [list, dv]


## The line over a page with things still to find.
static func guide(list: Control) -> void:
	var l := UITheme.label(TranslationServer.translate("Each dim shape is something still out there. Choose one for a hint."), 14, UITheme.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(l)


## A section's name and count; green once it is complete.
static func section(list: Control, name_: String, got: int, all: int, icon: String = "") -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	list.add_child(head)
	if icon != "":
		head.add_child(ResearchIcons.IconView.new(icon, 22, UITheme.ICE, false))
	head.add_child(UITheme.label(name_.to_upper(), 14, UITheme.CREAM))
	head.add_child(UITheme.label("%d / %d" % [got, all], 14, UITheme.GREEN if got >= all and all > 0 else UITheme.MUTED))


static func flow_in(list: Control) -> HFlowContainer:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	list.add_child(flow)
	return flow


## The found and the missing things of a section: two flows under each other (an empty one goes away).
static func shelves(list: Control) -> Array:
	return [flow_in(list), flow_in(list)]


static func shelves_done(rows: Array, base: float, most: float = TILE_MAX) -> void:
	for flow: HFlowContainer in rows:
		flow.visible = flow.get_child_count() > 0
	if (rows[0] as Control).visible:
		_fit_tiles(rows[0], base, most)
	# The arrow keys walk the small ones one after the other, whatever stands above them.
	var small: Array[Node] = (rows[1] as Control).get_children()
	for i: int in small.size() - 1:
		(small[i] as Control).focus_neighbor_right = small[i].get_path_to(small[i + 1])
		(small[i + 1] as Control).focus_neighbor_left = small[i + 1].get_path_to(small[i])


## A thing that is found: its name on glass.
static func tile(text: String, got: bool = true) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(150, 40)
	b.text = text
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 15)
	b.set_meta("got", got)
	if not got:
		b.add_theme_color_override("font_color", UITheme.MUTED)
	dress(b, false)
	UITheme.juice(b)
	return b


## A small square with a picture: a thing still to find (dim), or a stamp of the collection.
static func chip(pic: Control, got: bool = false, px: float = CHIP) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(px, px)
	b.set_meta("got", got)
	var mid := CenterContainer.new()
	mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(pic)
	b.add_child(mid)
	dress(b, false)
	UITheme.juice(b)
	return b


static func missing_icon(kind: String) -> Control:
	return ResearchIcons.IconView.new(kind, 24, Color(UITheme.MUTED, 0.6), false)


## The glass of a tile: chosen (cyan), found, or still missing.
static func dress(b: Button, on: bool) -> void:
	var got: bool = bool(b.get_meta("got", false))
	var bg: Color = UITheme.CHOSEN if on else (Color(UITheme.TEAL, 0.9) if got else Color(Inst.GRAPHITE, 0.4))
	var edge: Color = Color(UITheme.ICE, 0.75 if on else (0.28 if got else 0.1))
	b.add_theme_stylebox_override("normal", UITheme.box(bg, edge, 1, 4, 8))
	b.add_theme_stylebox_override("hover", UITheme.box(UITheme.CHOSEN if on else UITheme.BTN_HOVER, Color(UITheme.ICE, 0.75 if on else 0.6), 1, 4, 8))
	b.add_theme_stylebox_override("pressed", UITheme.box(UITheme.CHOSEN, Color(UITheme.ICE, 0.75), 1, 4, 8))


func _choose(b: Button) -> void:
	if b == _chosen:
		return
	if is_instance_valid(_chosen):
		dress(_chosen, false)
	_chosen = b
	dress(b, true)


## Focus, the mouse and a press all choose a tile and show it on the right.
func _wire(b: Button, show_: Callable) -> void:
	var pick := func() -> void:
		_choose(b)
		show_.call()
	b.focus_entered.connect(pick)
	b.mouse_entered.connect(pick)
	b.pressed.connect(func() -> void:
		pick.call()
		Audio.play("click", 1.3, -10.0))


## The picture, place, name and text of a chosen curiosity or treasure.
func _curio_detail(dv: VBoxContainer) -> void:
	_c_pic = HBoxContainer.new()
	dv.add_child(_c_pic)
	_c_where = UITheme.label("", 14, UITheme.MUTED)
	_c_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(_c_where)
	_c_name = UITheme.label("", 22, UITheme.CREAM)
	_c_name.autowrap_mode = TextServer.AUTOWRAP_WORD
	dv.add_child(_c_name)
	_c_text = _para(dv, 16, UITheme.CREAM)
	_c_quote = _para(dv, 15, UITheme.ICE)
	_c_reward = _para(dv, 14, UITheme.MUTED)


static func _para(dv: VBoxContainer, px: int, col: Color) -> Label:
	var l := UITheme.label("", px, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(200, 0)
	dv.add_child(l)
	return l


## The chosen thing's own picture, or `icon` while it has none.
func _set_pic(icon: Control, key: String = "", got: bool = true) -> void:
	for c: Node in _c_pic.get_children():
		c.queue_free()
	var art := art_view(key, got)
	if art:
		icon.queue_free()
	_c_pic.add_child(art if art else icon)


## The pictures of the Codex: `static func picture(key: String) -> Texture2D`, null where there is none.
const ART_SCRIPT: String = "res://systems/codex_art.gd"


static func art_for(key: String) -> Texture2D:
	if key == "" or not ResourceLoader.exists(ART_SCRIPT):
		return null
	return (load(ART_SCRIPT) as GDScript).call("picture", key) as Texture2D


## A 4:3 picture as wide as the pane, once found. Null before that (the pictures have a setting around
## the thing, so even a dark one would tell what it is) and without a picture.
static func art_view(key: String, got: bool, tex: Texture2D = art_for(key)) -> Control:
	if tex == null or not got:
		return null
	var box := AspectRatioContainer.new()
	box.ratio = 4.0 / 3.0
	box.stretch_mode = AspectRatioContainer.STRETCH_WIDTH_CONTROLS_HEIGHT
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.resized.connect(func() -> void: box.custom_minimum_size.y = box.size.x * 0.75)
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(r)
	return box


# --- Codex tab -----------------------------------------------------------------------

func _build_codex() -> Control:
	var panes: Array = _two_panes()
	var list: VBoxContainer = panes[0]
	var n := _entry_counts()
	if n.x < n.y:
		guide(list)
	var first: Control = null
	var chosen: Dictionary = {}
	var pending := str(GameState.flags.get("codex_lesson", ""))
	var wanted := pending if pending != "" else _last_entry
	for cat: Dictionary in _listed_categories():
		var cid: String = str(cat["id"])
		var icon: String = str(cat.get("icon", "book"))
		section(list, tr(str(cat["name"])), Codex.count(cid), Codex.total(cid), icon)
		var rows: Array = shelves(list)
		for e: Dictionary in Codex.shown():
			if e["cat"] != cid:
				continue
			var got: bool = Codex.is_unlocked(str(e["key"]))
			var b := _entry_button(e, icon)
			(rows[0 if got else 1] as Control).add_child(b)
			# The page opens at the entry asked for, else at the first find, else at the first hint.
			if first == null or e["key"] == wanted and got or got and not _is_got(chosen):
				first = b
				chosen = e
		shelves_done(rows, 150.0)
	# Like the TV visions, these notes sit outside the discovery count.
	var memory := _build_favours(list, wanted, FavourIndex.campaign())
	if not memory.is_empty():
		first = memory["button"]
		chosen = memory["entry"]
	var seen := _build_visions(list, wanted)
	if not seen.is_empty():
		first = seen["button"] if first == null or bool(seen["wanted"]) else first
		chosen = seen["entry"] if chosen.is_empty() or bool(seen["wanted"]) else chosen
	# Detail pane.
	var dv: VBoxContainer = panes[1]
	_d_icon = ResearchIcons.IconView.new("book", 64, UITheme.ICE)
	_d_icon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	dv.add_child(_d_icon)
	_d_art = HBoxContainer.new()
	dv.add_child(_d_art)
	_d_mark = OrbitEmblem.new()
	_d_mark.keepsake = true
	_d_mark.custom_minimum_size = Vector2(0, 72)
	_d_mark.visible = false
	dv.add_child(_d_mark)
	_d_cat = UITheme.label("", 14, UITheme.MUTED)
	dv.add_child(_d_cat)
	_d_name = UITheme.label("", 22, UITheme.CREAM)
	_d_name.autowrap_mode = TextServer.AUTOWRAP_WORD
	dv.add_child(_d_name)
	_d_desc = _para(dv, 16, UITheme.CREAM)
	_d_watch = Button.new()
	_d_watch.text = tr("Watch it again")
	_d_watch.custom_minimum_size = Vector2(200, 44)
	_d_watch.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_d_watch.visible = false
	_d_watch.pressed.connect(func() -> void: _watch_vision(str(_d_watch.get_meta("vision", ""))))
	dv.add_child(_d_watch)
	if not chosen.is_empty():
		_choose(first as Button)
		_show_entry(chosen)
		if pending != "":
			GameState.flags["codex_lesson"] = ""
	return first


## The same list and detail pane as the other finds. Read the campaign
## once while building this page. Focus, hover and presses reuse the rows.
func _build_favours(list: VBoxContainer, wanted: String, finished: Array[Dictionary]) -> Dictionary:
	var notes := FavourMemories.entries(finished)
	if notes.is_empty():
		return {}
	var heading := UITheme.label(tr("Finished favours").to_upper(), 14, UITheme.CREAM)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(heading)
	var pick: Dictionary = {}
	var planet := ""
	var flow: HFlowContainer = null
	for e: Dictionary in notes:
		if flow == null or e["planet"] != planet:
			if flow != null:
				_fit_tiles(flow, 150.0)
			planet = str(e["planet"])
			list.add_child(UITheme.label(Homeward.planet_name(Homeward.planet_index(planet)).to_upper(), 14, UITheme.MUTED))
			flow = flow_in(list)
		var b := _entry_button(e, "book")
		flow.add_child(b)
		if e["key"] == wanted:
			pick = {"button": b, "entry": e}
	_fit_tiles(flow, 150.0)
	return pick


# --- Visions: what the old TVs showed (story/vision_tvs.gd) ------------------------------------
# Their own list under the entries, numbered by age, not counted with them: a few rare finds on each
# planet that nothing asks for. A found one plays again from here, on whatever planet Lumi is.

# l10n:begin
const VISION_HINT: String = "Somewhere in the trash, an old TV flickers."
# l10n:end


## The planets whose visions are listed: the first one always, a later one once Lumi has been there
## or has seen a vision of it.
static func vision_planets() -> Array[String]:
	var out: Array[String] = []
	for pid: String in VisionTvs.planets():
		var k: int = Homeward.planet_index(pid)
		if k == 0 or pid == VisionTvs.here():
			out.append(pid)
		elif not OnePlanet.planet_closed(pid) and (Homeward.world_of(k) >= 0 or not VisionTvs.found_ids(pid).is_empty()):
			out.append(pid)
	return out


## The button and entry to show first ({} when no planet has any).
func _build_visions(list: VBoxContainer, wanted: String) -> Dictionary:
	var pick: Dictionary = {}
	var planets: Array[String] = vision_planets()
	if planets.is_empty():
		return pick
	var count := Vector2i.ZERO
	for pid: String in planets:
		count += Vector2i(VisionTvs.found_ids(pid).size(), VisionTvs.total(pid))
	section(list, tr("Visions on old TVs"), count.x, count.y, "star")
	for pid: String in planets:
		if planets.size() > 1:
			list.add_child(UITheme.label(Homeward.planet_name(Homeward.planet_index(pid)).to_upper(), 14, UITheme.MUTED))
		var rows: Array = shelves(list)
		for v: Dictionary in VisionTvs.visions(pid):
			var e: Dictionary = {"key": "vision:" + str(v["id"]), "cat": "visions", "id": str(v["id"]), "name": str(v["name"]), "desc": str(v["desc"]),
				"age": int(v["age"]), "hint": VISION_HINT}
			var got: bool = VisionTvs.is_found(str(v["id"]))
			var b := _entry_button(e, "star")
			b.pressed.connect(func() -> void:
				if VisionTvs.is_found(str(e["id"])) and Settings.last_input_pad:
					_watch_vision(str(e["id"])))
			(rows[0] as Control).add_child(b)
			if pick.is_empty() or (e["key"] == wanted and got):
				pick = {"button": b, "entry": e, "wanted": e["key"] == wanted and got}
		shelves_done(rows, 150.0)
	return pick


static func _is_got(e: Dictionary) -> bool:
	if e.is_empty():
		return false
	if e["cat"] == "favours":
		return true  # The index only returns completed work.
	return VisionTvs.is_found(str(e["id"])) if e["cat"] == "visions" else Codex.is_unlocked(str(e["key"]))


## Closes the Codex, plays the vision again, and comes back to the same page.
func _watch_vision(id: String) -> void:
	var w: Node = get_tree().current_scene
	if w == null or w.get("codex") != self:
		w = get_parent()
	if not VisionTvs.is_found(id) or w == null or VisionPlayer.playing():
		return
	close_screen()
	get_tree().create_timer(0.2).timeout.connect(func() -> void:
		if is_open or not is_instance_valid(w):
			return
		var p: VisionPlayer = VisionPlayer.open(w, id)
		if p:
			p.finished.connect(_back_to_codex.bind(w), CONNECT_DEFERRED))


func _back_to_codex(w: Node) -> void:
	var so: Variant = w.get("orbit") if is_instance_valid(w) else null
	if not is_open and is_instance_valid(so) and (so as Object).has_method("open_codex"):
		(so as Object).call("open_codex")


## Pages nothing in the game unlocks (data/codex.json "hide") are left out, unless a save holds one.
static func _listed_categories() -> Array:
	return Codex.categories().filter(func(c: Dictionary) -> bool: return not bool(c.get("hide", false)) or Codex.count(str(c["id"])) > 0)


## Found and listed entries.
static func _entry_counts() -> Vector2i:
	var out := Vector2i.ZERO
	for c: Dictionary in _listed_categories():
		out += Vector2i(Codex.count(str(c["id"])), Codex.total(str(c["id"])))
	return out


func _entry_button(e: Dictionary, icon: String) -> Button:
	var got: bool = _is_got(e)
	var b: Button
	if e.has("age"):  # visions are numbered by age, found in any order: a missing one keeps its place
		b = tile("%d.  %s" % [int(e["age"]), tr(str(e["name"])) if got else "? ? ?"], got)
	elif got:
		b = tile(tr(str(e["name"])))
	else:
		b = chip(missing_icon(icon))
	_wire(b, _show_entry.bind(e))
	return b


func _show_entry(e: Dictionary) -> void:
	_last_entry = str(e["key"])
	var got: bool = _is_got(e)
	var vision: bool = e["cat"] == "visions"
	var icon: String = "star" if vision else "book"
	for cat: Dictionary in Codex.categories():
		if cat["id"] == e["cat"]:
			icon = str(cat.get("icon", "book"))
	var log_id := str(e.get("id", "")) if got and e["cat"] == "homeward" else ""
	_d_mark.visible = log_id == Homeward.ORBIT_LOG or log_id == Homeward.GREEN_LOG
	for c: Node in _d_art.get_children():
		c.queue_free()
	var art := art_view(str(e["key"]), got) if not _d_mark.visible and e["cat"] != "favours" else null
	if art:
		_d_art.add_child(art)
	_d_art.visible = art != null
	_d_icon.visible = not _d_mark.visible and art == null
	if _d_mark.visible:
		_d_mark.restored = log_id == Homeward.GREEN_LOG
		_d_mark.queue_redraw()
	_d_icon.kind = icon if got else "lock"
	_d_icon.color = UITheme.ICE if got else UITheme.MUTED
	_d_icon.queue_redraw()
	var cat_name: String = str(e["cat"]).to_upper()
	for cat: Dictionary in Codex.categories():
		if cat["id"] == e["cat"]:
			cat_name = tr(str(cat["name"])).to_upper()
	if vision:
		cat_name = tr("Visions on old TVs").to_upper()
	elif e["cat"] == "favours":
		cat_name = Homeward.planet_name(Homeward.planet_index(str(e["planet"]))).to_upper()
	_d_watch.visible = vision and got
	_d_watch.set_meta("vision", str(e["id"]) if vision else "")
	_d_cat.text = cat_name
	_d_name.text = tr(str(e["name"])) if got else tr("Not found yet")
	if got:
		var extra: String = ""
		if e["cat"] == "junk":
			extra = tr("\n\nCleared so far: %s") % _kg(Codex.junk_kg(str(e["id"])))
		elif e["cat"] == "homeward" and str(e["id"]).ends_with("_arrive"):
			var k := Homeward.planet_index(str(e["id"]).trim_suffix("_arrive"))
			if k > 0:
				extra = "\n\n" + WorldBanner.planet_notes(k)
		_d_desc.text = tr(str(e["desc"])) + extra
	else:
		_d_desc.text = tr(str(e["hint"])) if vision else tr("Hint: %s") % tr(str(e["hint"]))
	_d_desc.add_theme_color_override("font_color", UITheme.CREAM if got else UITheme.MUTED)


# --- Curiosities tab -----------------------------------------------------------------

func _build_curiosities() -> Control:
	var panes: Array = _two_panes()
	var list: VBoxContainer = panes[0]
	_curio_detail(panes[1])
	var all: Array[Dictionary] = Codex.curiosities()
	if Codex.curiosities_found() < all.size():
		guide(list)
	var first: Button = null
	var pick: Dictionary = {}
	# Grouped by where they turn up, so a player knows a rocket trip might be needed.
	for group: String in [tr("Old Town"), tr("Anywhere"), tr("Wilderness bases"), tr("Frontiers"), tr("Other worlds")]:  # [late] +2 groups
		var items: Array[Dictionary] = []
		for c: Dictionary in all:
			if str(c["where"]).begins_with(group):
				items.append(c)
		if items.is_empty():
			continue
		section(list, group, items.filter(func(c: Dictionary) -> bool: return bool(c["found"])).size(), items.size())
		var rows: Array = shelves(list)
		for c: Dictionary in items:
			var got: bool = bool(c["found"])
			var b: Button = tile(tr(str(c["name"]))) if got else chip(missing_icon("star"))
			_wire(b, _show_curio.bind(c))
			(rows[0 if got else 1] as Control).add_child(b)
			if first == null or got and not bool(pick["found"]):  # the first find, else the first hint
				first = b
				pick = c
		shelves_done(rows, 168.0)
	if first:
		_choose(first)
		_show_curio(pick)
	return first


func _show_curio(c: Dictionary) -> void:
	var got: bool = bool(c["found"])
	_set_pic(ResearchIcons.IconView.new("star" if got else "lock", 64, UITheme.ICE if got else UITheme.MUTED), "egg:" + str(c["id"]), got)
	_c_where.text = str(c["where"]).to_upper()
	_c_name.text = tr(str(c["name"])) if got else tr("Not found yet")
	if got:
		_c_text.text = tr(str(c["lore"]))
		_c_quote.text = "\u201c%s\u201d" % tr(str(c["toast"])) if str(c["toast"]) != "" else ""
		_c_reward.text = tr("Found  ·  %s") % tr(str(c["reward"]))
	else:
		_c_text.text = tr("Hint: %s") % tr(str(c["hint"]))
		_c_quote.text = (tr("Parts found: %d / %d") % [int(c["parts_seen"]), int(c["parts"])]) if int(c["parts"]) > 1 else ""
		_c_reward.text = tr("Reward: a small surprise")
	_c_quote.visible = _c_quote.text != ""
	_c_text.add_theme_color_override("font_color", UITheme.CREAM if got else UITheme.MUTED)


# --- Collection tab ([events]) --------------------------------------------------------
# Trinkets and photos from world events, contracts, streaks and Curio Capsules (systems/collection.gd).

func _build_collection() -> Control:
	var panes: Array = _two_panes()
	var list: VBoxContainer = panes[0]
	_curio_detail(panes[1])
	if not Museum.complete():
		guide(list)
	var first: Button = _build_museum_list(list)  # [eggs2] Lumi's collection (every collectible, all planets)
	if first:
		_choose(first)
		_show_exhibit(first.get_meta("exhibit"))
	for src: String in Collection.sources():
		var items: Array = Collection.defs().filter(func(t: Dictionary) -> bool: return str(t.get("source", "")) == src)
		section(list, Collection.source_name(src), items.filter(func(t: Dictionary) -> bool: return Collection.has(str(t["id"]))).size(), items.size())
		var rows: Array = shelves(list)
		for t: Dictionary in items:
			var got: bool = Collection.has(str(t["id"]))
			var b: Button = tile(tr(str(t["name"]))) if got else chip(CollectIcon.new(_trinket_shape(t), false, UITheme.ICE, 24.0))
			_wire(b, _show_trinket.bind(t))
			(rows[0 if got else 1] as Control).add_child(b)
			if first == null:
				first = b
				_choose(b)
				_show_trinket(t)
		shelves_done(rows, 168.0)
	return first


static func _trinket_shape(t: Dictionary) -> String:
	match str(t.get("source", "")):
		"wildlife_visit", "animal_photos": return "photo"
		"contracts": return "clipboard"
		"capsule": return "capsule"
		"rain_shower": return "drop"
		"streak", "lumi_level": return "star"
	return "box"


# [eggs2] Lumi's collection: every collectible in the game (data/museum.json) with counts and a
# silhouette while missing; the same list fills the Museum's plinths.
func _build_museum_list(list: VBoxContainer) -> Button:
	# [g7] One planet for this release: an exhibit that can only be found on a planet that is not
	# open is not listed (it was a "? ? ?" row nobody could ever fill), and the count is of what
	# is listed.
	var xs: Array = []
	for x0: Dictionary in Museum.exhibits():
		var k: int = Homeward.planet_index(str(x0.get("planet", "")))
		if k >= 0 and not Homeward.planet_open(k):
			continue
		xs.append(x0)
	var first: Button = null
	var is_treasure := func(x: Dictionary) -> bool: return x.get("kind") == "treasure"
	for part: Array in [[tr("Treasures"), xs.filter(is_treasure)], [tr("LUMI'S COLLECTION"), xs.filter(func(x: Dictionary) -> bool: return not is_treasure.call(x))]]:
		if (part[1] as Array).is_empty():
			continue
		section(list, str(part[0]), Museum.filled(part[1]), (part[1] as Array).size())
		var flow := flow_in(list)
		for x: Dictionary in part[1]:
			var b := _stamp(x)
			_wire(b, _show_exhibit.bind(x))
			flow.add_child(b)
			if first == null or str(x["id"]) == wanted_exhibit:
				first = b
		_fit_tiles(flow, STAMP)
	wanted_exhibit = ""
	return first


## A stamp of the collection: the thing's picture, in colour once it is found, with its count.
func _stamp(x: Dictionary) -> Button:
	var p: Vector2i = Museum.progress(x)
	var b := chip(_exhibit_pic(x, 48.0), p.x > 0, STAMP)
	b.set_meta("exhibit", x)
	if p.y > 1:
		(b.get_child(0) as Control).offset_bottom = -16.0
		var n := UITheme.label("%d / %d" % [p.x, p.y], 14, UITheme.GREEN if p.x >= p.y else UITheme.MUTED)
		n.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		n.grow_vertical = Control.GROW_DIRECTION_BEGIN
		n.offset_bottom = -3.0
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(n)
	return b


static func _exhibit_pic(x: Dictionary, px: float) -> Control:
	var got: bool = Museum.progress(x).x > 0
	if x.get("kind") == "treasure":
		return TreasureShelf.picture(str(x.get("prop", "")), got, px)
	return CollectIcon.new(str(x.get("shape", "dot")), got, Color.html(str(x["color"])) if str(x.get("color", "")) != "" else COLLECT_COLOR, px)


func _show_exhibit(x: Dictionary) -> void:  # [eggs2]
	if _c_name == null:
		return
	var p: Vector2i = Museum.progress(x)
	var got: bool = p.x > 0
	_set_pic(_exhibit_pic(x, 120.0 if x.get("kind") == "treasure" else 72.0), "exhibit:" + str(x["id"]), got)
	var planet: String = str(x.get("planet", ""))
	if planet == "all" and OnePlanet.on():  # [one planet] the only planet there is
		planet = str(Homeward.planet_def(maxi(Homeward.current_planet(), 0)).get("id", "verdance"))
	_c_where.text = (tr("EVERY PLANET") if planet == "all" else tr(planet.capitalize()).to_upper()) + ("   ·   %d / %d" % [p.x, p.y] if p.y > 1 else "")
	_c_name.text = tr(str(x["name"])) if got else tr("Not found yet")
	if p.x >= p.y:
		_c_text.text = tr(str(x["note"])) if x.has("note") else tr("In Lumi's collection.")
	else:
		_c_text.text = tr("Hint: %s") % tr(Museum.hint(x)) if Museum.hint(x) != "" else ""
	if planet != "all" and planet != "verdance" and not got and not Homeward.discovered(Homeward.planet_index(planet)):
		_c_where.text = "? ? ?"
		_c_text.text = tr("Follow your goals to reach this planet.")
	elif x.get("kind") == "treasure":
		_c_where.text += "   ·   " + TreasureShelf.base_label(planet, int(x["site"]), str(x["id"]))
	_c_text.add_theme_color_override("font_color", UITheme.CREAM if got else UITheme.MUTED)
	if Museum.built():
		_c_reward.text = tr("The Museum: built")
	else:  # no word of it before it can be built (systems/museum.gd unlocked)
		_c_reward.text = tr("There is room for a Museum at this planet's home base.") if Museum.unlocked() else ""


func _show_trinket(t: Dictionary) -> void:
	var got: bool = Collection.has(str(t["id"]))
	var src: String = str(t.get("source", ""))
	_set_pic(CollectIcon.new(_trinket_shape(t), got, COLLECT_COLOR, 72.0), "trinket:" + str(t["id"]), got)
	_c_where.text = Collection.source_name(src).to_upper()
	_c_name.text = tr(str(t["name"])) if got else tr("Not found yet")
	_c_text.text = tr(str(t.get("desc", ""))) if got else _trinket_hint(t)
	_c_text.add_theme_color_override("font_color", UITheme.CREAM if got else UITheme.MUTED)
	_c_reward.text = tr("In your collection") if got else ""


static func _trinket_hint(t: Dictionary) -> String:
	match str(t.get("source", "")):
		"wildlife_visit": return TranslationServer.translate("Hint: a shy visitor comes to Lush and Thriving hexes. Bring a camera.")
		"animal_photos": return Objectives.glyphs(TranslationServer.translate("Hint: animals come back as the ground heals. Photograph them in photo mode ({open_juno})."))  # [wild]
		"contracts": return TranslationServer.translate("Hint: finish %d requests (Requests tab at the workbench).") % int(t.get("milestone", 1))
		"capsule": return TranslationServer.translate("Hint: Curio Capsules, on the Requests reward track at the workbench.")
		"streak": return TranslationServer.translate("Hint: keep scooping without stopping until the streak meter is full.")
	return TranslationServer.translate("Hint: turns up during %s.") % Collection.source_name(str(t.get("source", "")))  # as named: German nouns and "Lumi" keep their capital


# --- Achievements tab ----------------------------------------------------------------

func _build_achievements() -> Control:
	var sc := _scroll()
	_body.add_child(sc)
	var mc := MarginContainer.new()
	mc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: String in ["margin_left", "margin_top", "margin_bottom"]:
		mc.add_theme_constant_override(side, 4)
	mc.add_theme_constant_override("margin_right", 12)
	sc.add_child(mc)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	mc.add_child(page)
	var first: Control = null
	# Unlocked first (newest at the top), then the rest by progress.
	var um: Dictionary = Achievements.unlocked_map()
	var got: Array = Achievements.shown_defs().filter(func(a: Dictionary) -> bool: return um.has(a["id"]))
	var rest: Array = Achievements.shown_defs().filter(func(a: Dictionary) -> bool: return not um.has(a["id"]))
	got.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(um[a["id"]]) > float(um[b["id"]]))
	rest.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (-1.0 if Achievements.secret(a) else Achievements.progress(str(a["id"]))) > (-1.0 if Achievements.secret(b) else Achievements.progress(str(b["id"]))))  # the secret ones last
	for part: Array in [[tr("Unlocked"), got], [tr("Still to do"), rest]]:
		if (part[1] as Array).is_empty():
			continue
		page.add_child(UITheme.label("%s  ·  %d" % [str(part[0]).to_upper(), (part[1] as Array).size()], 14, UITheme.CREAM))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 8)
		grid.add_theme_constant_override("v_separation", 8)
		page.add_child(grid)
		sc.resized.connect(func() -> void: grid.columns = clampi(int(sc.size.x / 330.0), 1, 3))  # [v6screens] cards never squeeze into each other
		for a: Dictionary in part[1]:
			var card := _achievement_card(a)
			grid.add_child(card)
			if first == null:
				first = card
	return first


func _achievement_card(a: Dictionary) -> Button:
	var id: String = str(a["id"])
	var got: bool = Achievements.is_unlocked(id)
	var secret: bool = Achievements.secret(a)
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 84)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.set_meta("got", got)
	dress(b, false)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 12
	hb.offset_right = -12
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	var ic := ResearchIcons.IconView.new(str(a.get("icon", "star")), 44, UITheme.ICE if got else Color(UITheme.MUTED, 0.7))
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)
	var n := UITheme.label(tr("Secret achievement") if secret else tr(str(a["name"])), 16, UITheme.CREAM)
	n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(n)
	var d := UITheme.label(tr("You will know it when you do it.") if secret else tr(str(a.get("desc", ""))), 14, UITheme.MUTED)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(d)
	if got:
		var stamp: Variant = Achievements.unlocked_map()[id]
		var dated: bool = (stamp is float or stamp is int) and float(stamp) > 86400.0  # [o181] an old world's plain true has no date
		var l := UITheme.label(tr("Unlocked  ·  %s") % Time.get_date_string_from_unix_time(L10nFmt.local_unix(float(stamp))) if dated else tr("Unlocked"), 14, UITheme.ICE)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(l)
	elif secret:
		pass  # how far along would tell what it is
	elif not a.has("planet") or Achievements.is_on(str(a["planet"])):  # a planet counts its own only while Lumi is there: no "0 / 16" from afar
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(row)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.max_value = 1.0
		bar.value = Achievements.progress(id)
		bar.custom_minimum_size = Vector2(0, 6)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.add_theme_stylebox_override("fill", UITheme.box(UITheme.ICE, Color(0, 0, 0, 0), 0, 1, 0))
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bar)
		var c: Dictionary = a.get("cond", {})
		var pl := UITheme.label("  %s / %s" % [_amount(c, Achievements.journey_value(c)), _amount(c, float(c.get("target", 1)))], 14, UITheme.MUTED)
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pl)
	UITheme.juice(b)
	# [v6screens] The card grows with its text (long descriptions wrap to more lines in some
	# languages) instead of spilling into the card below.
	hb.minimum_size_changed.connect(_grow_card.bind(b, hb))
	_grow_card.bind(b, hb).call_deferred()
	return b


## How far along, in the unit the achievement speaks of: "2m 48s / 1h 00m", "120 kg / 500 kg".
static func _amount(cond: Dictionary, v: float) -> String:
	if str(cond.get("type", "")) == "junk_kg":
		return _kg(v)
	match str(cond.get("key", "")):
		"time_played": return _time(v)
		"distance_m", "cat_metres": return _dist(v)
	return _short(floorf(v))


## A method, not a lambda: the engine drops the deferred call when the screen is freed first
## (tests/test_deferred_calls.gd). The card itself can be gone by then (the tab was rebuilt).
func _grow_card(card: Variant, row: Variant) -> void:
	if is_instance_valid(card) and is_instance_valid(row):
		(card as Control).custom_minimum_size.y = maxf(84.0, (row as Control).get_combined_minimum_size().y + 12.0)


# --- Stats tab -----------------------------------------------------------------------

func _build_stats() -> Control:
	var sc := _scroll()
	_body.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	sc.add_child(grid)
	var cols: Array[VBoxContainer] = []  # two cards under each other in each column, about as long as the next
	for i: int in 3:
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 12)
		grid.add_child(col)
		cols.append(col)
	sc.resized.connect(func() -> void: grid.columns = clampi(int(sc.size.x / 300.0), 1, 3))  # [v6screens] narrow screens: fewer columns
	var st: Dictionary = GameState.stats
	var junk_rows: Array = []
	for t: String in Economy.junk_ids:
		junk_rows.append([tr(str(Economy.junk_types[t].get("name", t))), _kg(Codex.junk_kg(t))])
	junk_rows.append([tr("Total"), _kg(Codex.junk_kg("*"))])
	var first: Control = _stat_card(cols[0], tr("Trash removed"), junk_rows)
	_stat_card(cols[1], tr("Cleaning"), [
		[tr("Hexes cleaned"), _int(st.get("hexes_cleaned", 0))],
		[tr("Hexes restored"), _int(st.get("hexes_restored", 0))],
		[tr("Bales pressed"), _int(st.get("cubes_made", 0))],
		[tr("Pure bales"), _int(st.get("pure_cubes", 0))],
		[tr("Perfect bales"), _int(st.get("perfect_cubes", 0))],
		[tr("Lumpy bales"), _int(st.get("lumpy_cubes", 0))],
		[tr("Bales burned"), _int(st.get("cubes_cashed", 0))],
		# TRANSLATORS: a stat line; {money} is the planet's money by name (Cubes, Glass, Salt, Ice, Ingots).
		[tr("{money} earned").format({"money": Currencies.local_name()}), Currencies.have_text(BigNum.from_serialized(st.get("cubes_earned_total", [0.0, 0])).to_float())],  # [planets-money]
	])
	_stat_card(cols[0], tr("Growing", "stats heading"), [
		[tr("Plants grown") if AutoGrow.on() else tr("Seeds planted"), _int(st.get("plants_sprouted" if AutoGrow.on() else "plants_planted", 0))],  # [v13goals]
		[tr("Plants bloomed"), _int(st.get("plants_bloomed", 0))],
		[tr("Air filtered"), _int(st.get("air_filtered", 0))],
	])
	_stat_card(cols[1], tr("Robots"), [
		[tr("Robots built"), _int(st.get("robots_built", 0))],
		[tr("Bales by robots"), _int(st.get("robot_bales", 0))],
		[tr("Parts found"), _int(st.get("parts_found", 0))],
	])
	var entries := _entry_counts()
	_stat_card(cols[2], tr("Exploring"), [
		[tr("Distance covered"), _dist(float(st.get("distance_m", 0.0)))],
		[tr("Memory shards read"), _int(st.get("shards_found", 0))],
		[tr("Codex entries"), "%d / %d" % [entries.x, entries.y]],
		[tr("Time played"), _time(float(st.get("time_played", 0.0)))],
	])
	var projects := BenchLists.study_counts()
	_stat_card(cols[2], tr("Progress"), [
		[tr("Upgrades bought"), _int(st.get("upgrades_bought", 0))],
		[tr("Field notes logged"), _int(st.get("data_earned", 0))],
		[tr("Projects known"), "%d / %d" % [projects.x, projects.y]],
		[tr("Paid projects finished"), _int(Research.finished_count())],
		[tr("Achievements"), "%d / %d" % [Achievements.shown_unlocked_count(), Achievements.shown_defs().size()]],
		[tr("Best base level"), str(Achievements.best_hub_level())],
	])
	return first


## A stats card; focusable so a controller can scroll through them.
func _stat_card(parent: Control, title: String, rows: Array) -> Control:
	var pc := PanelContainer.new()
	var calm: StyleBoxFlat = UITheme.row_box()
	calm.set_content_margin_all(16)
	var lit: StyleBoxFlat = calm.duplicate()
	lit.border_color = Color(UITheme.ICE, 0.6)
	pc.add_theme_stylebox_override("panel", calm)
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.focus_mode = Control.FOCUS_ALL
	pc.set_meta("own_focus_ring", true)  # [v6screens] its border lights up on focus (tools/ui_audit.gd)
	parent.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	pc.add_child(vb)
	vb.add_child(UITheme.label(title.to_upper(), 14, UITheme.ICE))
	vb.add_child(UITheme.hazard_strip())
	for r: Array in rows:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		vb.add_child(hb)
		var n := UITheme.label(str(r[0]), 15, UITheme.CREAM)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(n)
		var none: bool = str(r[1]) in ["0", _kg(0.0), _dist(0.0)]
		hb.add_child(UITheme.label(str(r[1]), 15, UITheme.MUTED if none else Color.WHITE))
	pc.focus_entered.connect(func() -> void: pc.add_theme_stylebox_override("panel", lit))
	pc.focus_exited.connect(func() -> void: pc.add_theme_stylebox_override("panel", calm))
	return pc


# --- Formatting ----------------------------------------------------------------------

static func _int(v: Variant) -> String:
	if absf(float(v)) >= 1.0e15:  # past whole numbers, and past int's end it read -9,223,372,036...
		return Settings.fmt(BigNum.from_float(float(v)))
	return _group(int(round(float(v))))


static func _group(n: int) -> String:
	var s: String = str(absi(n))
	# A comma is a decimal point in most of the other languages.
	var sep: String = "," if TranslationServer.get_locale().begins_with("en") else "\u00a0"
	var out: String = ""
	while s.length() > 3:
		out = sep + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func _kg(kg: float) -> String:
	if kg >= 10000.0:
		return "%.1f t" % (kg / 1000.0)
	if kg >= 100.0:
		return TranslationServer.translate("%s kg") % _group(int(round(kg)))
	return TranslationServer.translate("%.1f kg") % kg


static func _dist(m: float) -> String:
	return TranslationServer.translate("%.2f km") % (m / 1000.0) if m >= 1000.0 else "%d m" % int(m)


static func _time(s: float) -> String:
	var n: int = int(s)
	if n >= 3600:
		@warning_ignore("integer_division")
		return TranslationServer.translate("%dh %02dm") % [n / 3600, (n % 3600) / 60]
	if n >= 60:
		@warning_ignore("integer_division")
		return TranslationServer.translate("%dm %02ds") % [n / 60, n % 60]
	return TranslationServer.translate("%ds") % n


static func _short(v: float) -> String:
	if v >= 1000.0:
		return Currencies.have_text(v)
	if is_equal_approx(v, round(v)) or v >= 100.0:
		return _group(int(round(v)))
	return "%.1f" % v

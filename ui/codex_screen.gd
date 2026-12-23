class_name CodexScreen
extends CanvasLayer
## Codex (a page of Juno's button, and in the pause menu).
##   Codex        entries for junk, plants, robots, memory shards and landmarks you have found
##   Achievements every achievement with progress
##   Stats        lifetime stats
##   Curiosities  every easter egg: a silhouette and a hint until found, then its story
##   Collection   keepsakes, trinkets and Museum progress
##   Artists      music and credits
## Slate glass panel, amber accent; tabs switch with Q/E or the shoulder buttons; tweens in/out.

signal closed

const OrbitEmblem := preload("res://ui/orbit_emblem.gd")

# l10n:begin
const TABS: Array[Dictionary] = [
	{"id": "codex", "name": "Codex"},
	{"id": "achievements", "name": "Achievements"},
	{"id": "stats", "name": "Stats"},
	{"id": "curiosities", "name": "Curiosities"},
	{"id": "collection", "name": "Collection"},
	{"id": "artists", "name": "Artists"},  # [tunes]
]
# l10n:end
const COLLECT_COLOR := Color(0.55, 0.95, 0.85)
const CURIO_COLOR := Color(1.0, 0.62, 0.78)
const CAT_COLORS: Dictionary = {
	"junk": Color(1.0, 0.7, 0.26), "plants": Color(0.56, 0.86, 0.54), "robots": Color(0.4, 0.72, 1.0),
	"shards": Color(0.5, 0.85, 1.0), "landmarks": Color(0.83, 0.61, 1.0),
}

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
var _c_icon: Label
var _c_where: Label
var _c_name: Label
var _c_text: Label
var _c_quote: Label
var _c_reward: Label
# Codex tab detail pane.
var _d_icon: ResearchIcons.IconView
var _d_mark: OrbitEmblem
var _d_cat: Label
var _d_name: Label
var _d_desc: Label
var _d_watch: Button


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
	header.add_child(ResearchIcons.IconView.new("book", 32, Inst.CREAM))
	header.add_child(Inst.text(tr("CODEX"), 24, Inst.CREAM, Inst.stencil()))  # [g7] a name, not an action: cream
	_summary = UITheme.label("", 14, UITheme.MUTED)
	_summary.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # [vqa] wraps in long languages
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.custom_minimum_size.x = 100  # [v6screens] was 160: the header fits 853 px in every language
	header.add_child(_summary)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	# [intro2] Rewatch the opening cinematic (owner playtest #2).
	var story := Button.new()
	story.text = tr("Watch the opening again")  # [v11film] the same words as the pause menu's entry
	story.custom_minimum_size = Vector2(120, 44)  # [v6screens] was 170; wraps in long languages
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.focus_mode = Control.FOCUS_ALL
	story.pressed.connect(func() -> void:
		close_screen()
		var w: Node = get_tree().current_scene
		var intro: Variant = w.get("intro") if w else null
		if intro is Intro:
			if (intro as Intro).can_replay():
				get_tree().create_timer(0.25).timeout.connect((intro as Intro).replay)
			else:  # [v11film] the film is shot round the pod: its ground has to be loaded
				Subtitles.say(tr("Go back to your pod to watch it.")))
	header.add_child(story)
	_story_btn = story
	var close := Button.new()
	_close_btn = close
	Settings.bind_text(close, _close_text)  # [deck]
	close.custom_minimum_size = Vector2(140, 44)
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
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_set_tab.bind(str(t["id"])))
		tabs.add_child(b)
		_tab_buttons[str(t["id"])] = b
	tabs.add_child(PromptLabel.new("  {ui_tab_prev}{ui_tab_next}", 13))  # [deck] [ui4] glyphs only (fits 125%)
	_body = MarginContainer.new()
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_body)
	_root.visible = false
	_panel.resized.connect(_fit_header)
	_fit_header.call_deferred()


var _story_btn: Button
var _margins: MarginContainer


## [v6screens] A short or narrow screen (UI scale 1.5) keeps every px. Juno's tabs stay clear on top.
func _fit_margins() -> void:
	var m: int = 40 if _root.size.y >= 600.0 and _root.size.x >= 1000.0 else 10
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		_margins.add_theme_constant_override(side, m)
	if JunoHub.inset > 0.0:
		_margins.add_theme_constant_override("margin_top", int(JunoHub.inset))


## [g7] At the largest interface scale the six equal tabs were 86 px each and "Achievements" broke
## inside the word ("Achieveme / nts"); the film button stood three lines tall. Each tab now gets
## the width its own word needs, at the largest type size at which the row fits (wrapping stays
## only as the last resort), and the film button gets its one line whenever the header has room.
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
	if _story_btn:
		var fs2: int = _story_btn.get_theme_font_size("font_size")
		var want: float = font.get_string_size(_story_btn.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x + 26.0
		var fits: bool = want <= _panel.size.x - 40.0 - 640.0  # the icon, CODEX, the count on one line, Close
		_story_btn.autowrap_mode = TextServer.AUTOWRAP_OFF if fits else TextServer.AUTOWRAP_WORD_SMART
		_story_btn.custom_minimum_size.x = want if fits else 120.0


## The exhibit the Collection opens at next: the plaque Lumi reads in the Museum (systems/museum.gd).
static var wanted_exhibit: String = ""


## The key in the label makes it a formatted text, which Godot does not re-translate by itself.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_instance_valid(_close_btn):
		_close_btn.text = _close_text()


func _close_text() -> String:
	return tr("Close  [%s]") % Settings.glyph("open_juno" if not Settings.last_input_pad else "ui_cancel")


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
	Audio.play("whoosh", 1.5, -14.0)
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
	if event.is_action_pressed("ui_tab_next") or event.is_action_pressed("ui_tab_prev"):
		var i: int = 0
		for k: int in TABS.size():
			if TABS[k]["id"] == _tab:
				i = k
		var step: int = 1 if event.is_action_pressed("ui_tab_next") else TABS.size() - 1
		_set_tab(str(TABS[(i + step) % TABS.size()]["id"]))
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("open_juno") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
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
		b.add_theme_stylebox_override("normal", UITheme.box(Color(0.2, 0.15, 0.07, 0.9) if on else UITheme.TEAL, UITheme.GOLD if on else UITheme.RUST, 1, 6, 8))
		b.add_theme_color_override("font_color", UITheme.GOLD if on else UITheme.CREAM)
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
			first = CodexArtists.build(_body)  # [tunes]
	if first:
		_focus_first = first
		_focus_tab.call_deferred()


var _focus_first: Control


func _focus_tab() -> void:
	if is_open and is_instance_valid(_focus_first) and _focus_first.is_visible_in_tree():
		_focus_first.grab_focus()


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


static func _fit_tiles(flow: HFlowContainer, base: float) -> void:
	var need: float = base
	for b: Node in flow.get_children():
		var tile := b as Button
		tile.clip_text = false
		var font := tile.get_theme_font("font")
		var fs := tile.get_theme_font_size("font_size")
		var w := ceilf(font.get_string_size(tile.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x) + tile.get_theme_stylebox("normal").get_minimum_size().x + 4.0
		need = maxf(need, minf(w, TILE_MAX))
		if w > TILE_MAX:
			tile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var place := func() -> void:
		var per_row := maxi(1, floori((flow.size.x + 8.0) / (need + 8.0)))
		var width := maxf(need, floorf((flow.size.x - 8.0 * (per_row - 1)) / per_row))
		for b: Node in flow.get_children():
			if (b as Button).custom_minimum_size.x != width:
				(b as Button).custom_minimum_size.x = width
	flow.resized.connect(place)
	place.call()


static func _glass(radius: int = 12, pad: int = 12) -> StyleBoxFlat:
	return UITheme.box(Color(0.04, 0.045, 0.055, 0.85), Color(1, 1, 1, 0.07), 1, radius, pad)


# --- Codex tab -----------------------------------------------------------------------

func _build_codex() -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	_body.add_child(hb)
	var sc := _scroll()
	sc.size_flags_stretch_ratio = 1.6
	hb.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	sc.add_child(list)
	var first: Control = null
	var chosen: Dictionary = {}
	var pending := str(GameState.flags.get("codex_lesson", ""))
	var wanted := pending if pending != "" else _last_entry
	for cat: Dictionary in _listed_categories():
		var cid: String = str(cat["id"])
		var col: Color = CAT_COLORS.get(cid, UITheme.GOLD)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8)
		list.add_child(head)
		head.add_child(ResearchIcons.IconView.new(str(cat.get("icon", "book")), 26, col))
		head.add_child(UITheme.label(tr(str(cat["name"])).to_upper(), 15, col))
		head.add_child(UITheme.label("%d / %d" % [Codex.count(cid), Codex.total(cid)], 13, UITheme.MUTED))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		list.add_child(flow)
		for e: Dictionary in Codex.shown():
			if e["cat"] != cid:
				continue
			var b := _entry_button(e, col)
			flow.add_child(b)
			if first == null or (e["key"] == wanted and Codex.is_unlocked(wanted)):
				first = b
				chosen = e
		_fit_tiles(flow, 150.0)
	var seen := _build_visions(list, wanted)
	if not seen.is_empty():
		first = seen["button"] if first == null or bool(seen["wanted"]) else first
		chosen = seen["entry"] if chosen.is_empty() or bool(seen["wanted"]) else chosen
	# Detail pane.
	var det := PanelContainer.new()
	det.add_theme_stylebox_override("panel", _glass(14, 20))
	det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(det)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	det.add_child(_scroll_wrap(dv))  # [v6screens] scrolls on a short screen
	_d_icon = ResearchIcons.IconView.new("book", 72, UITheme.GOLD)
	dv.add_child(_d_icon)
	_d_mark = OrbitEmblem.new()
	_d_mark.keepsake = true
	_d_mark.custom_minimum_size = Vector2(0, 72)
	_d_mark.visible = false
	dv.add_child(_d_mark)
	_d_cat = UITheme.label("", 12, UITheme.MUTED)
	dv.add_child(_d_cat)
	_d_name = UITheme.label("", 24, Color.WHITE)
	_d_name.autowrap_mode = TextServer.AUTOWRAP_WORD
	dv.add_child(_d_name)
	_d_desc = UITheme.label("", 16, UITheme.CREAM)
	_d_desc.autowrap_mode = TextServer.AUTOWRAP_WORD
	_d_desc.custom_minimum_size = Vector2(280, 0)
	dv.add_child(_d_desc)
	_d_watch = Button.new()
	_d_watch.text = tr("Watch it again")
	_d_watch.custom_minimum_size = Vector2(200, 44)
	_d_watch.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_d_watch.visible = false
	_d_watch.pressed.connect(func() -> void: _watch_vision(str(_d_watch.get_meta("vision", ""))))
	dv.add_child(_d_watch)
	if not chosen.is_empty():
		_show_entry(chosen)
		if pending != "":
			GameState.flags["codex_lesson"] = ""
	return first


# --- Visions: what the old TVs showed (story/vision_tvs.gd) ------------------------------------
# Their own list under the entries, numbered by age, not counted with them: a few rare finds on each
# planet that nothing asks for. A found one plays again from here, on whatever planet Lumi is.

const VISION_COLOR := Color(0.66, 0.84, 0.95)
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
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	list.add_child(head)
	head.add_child(ResearchIcons.IconView.new("star", 26, VISION_COLOR))
	head.add_child(UITheme.label(tr("Visions on old TVs").to_upper(), 15, VISION_COLOR))
	head.add_child(UITheme.label("%d / %d" % [count.x, count.y], 13, UITheme.MUTED))
	for pid: String in planets:
		if planets.size() > 1:
			list.add_child(UITheme.label(Homeward.planet_name(Homeward.planet_index(pid)).to_upper(), 12, UITheme.MUTED))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		list.add_child(flow)
		for v: Dictionary in VisionTvs.visions(pid):
			var e: Dictionary = {"key": "vision:" + str(v["id"]), "cat": "visions", "id": str(v["id"]), "name": str(v["name"]), "desc": str(v["desc"]),
				"age": int(v["age"]), "hint": VISION_HINT}
			var got: bool = VisionTvs.is_found(str(v["id"]))
			var b := _entry_button(e, VISION_COLOR)
			b.pressed.connect(func() -> void:
				if VisionTvs.is_found(str(e["id"])) and Settings.last_input_pad:
					_watch_vision(str(e["id"])))
			flow.add_child(b)
			if pick.is_empty() or (e["key"] == wanted and got):
				pick = {"button": b, "entry": e, "wanted": e["key"] == wanted and got}
		_fit_tiles(flow, 150.0)
	return pick


static func _is_got(e: Dictionary) -> bool:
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


func _entry_button(e: Dictionary, col: Color) -> Button:
	var got: bool = _is_got(e)
	var b := Button.new()
	b.custom_minimum_size = Vector2(150, 40)
	b.text = tr(str(e["name"])) if got else "? ? ?"
	if e.has("age"):
		b.text = "%d.  %s" % [int(e["age"]), b.text]  # visions are numbered by age, found in any order
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_stylebox_override("normal", UITheme.box(Color(col.r * 0.15 + 0.05, col.g * 0.15 + 0.05, col.b * 0.15 + 0.05, 0.9) if got else Color(0.06, 0.065, 0.07, 0.8), Color(col, 0.45) if got else Color(1, 1, 1, 0.06), 1, 8, 8))
	b.add_theme_stylebox_override("hover", UITheme.box(Color(0.12, 0.12, 0.12, 0.95), UITheme.GOLD, 1, 8, 8))
	b.add_theme_stylebox_override("focus", UITheme.box(Color(0, 0, 0, 0), UITheme.GOLD, 2, 8, 8))
	b.add_theme_color_override("font_color", UITheme.CREAM if got else UITheme.MUTED)
	UITheme.juice(b, 1.04)
	b.focus_entered.connect(_show_entry.bind(e))
	b.mouse_entered.connect(_show_entry.bind(e))
	b.pressed.connect(func() -> void:
		_show_entry(e)
		Audio.play("click", 1.3, -10.0))
	return b


func _show_entry(e: Dictionary) -> void:
	_last_entry = str(e["key"])
	var got: bool = _is_got(e)
	var vision: bool = e["cat"] == "visions"
	var col: Color = VISION_COLOR if vision else CAT_COLORS.get(str(e["cat"]), UITheme.GOLD)
	var icon: String = "star" if vision else "book"
	for cat: Dictionary in Codex.categories():
		if cat["id"] == e["cat"]:
			icon = str(cat.get("icon", "book"))
	var log_id := str(e.get("id", "")) if got and e["cat"] == "homeward" else ""
	_d_mark.visible = log_id == Homeward.ORBIT_LOG or log_id == Homeward.GREEN_LOG
	_d_icon.visible = not _d_mark.visible
	if _d_mark.visible:
		_d_mark.restored = log_id == Homeward.GREEN_LOG
		_d_mark.queue_redraw()
	_d_icon.kind = icon if got else "lock"
	_d_icon.color = col if got else UITheme.MUTED
	_d_icon.queue_redraw()
	var cat_name: String = str(e["cat"]).to_upper()
	for cat: Dictionary in Codex.categories():
		if cat["id"] == e["cat"]:
			cat_name = tr(str(cat["name"])).to_upper()
	if vision:
		cat_name = tr("Visions on old TVs").to_upper()
	_d_watch.visible = vision and got
	_d_watch.set_meta("vision", str(e["id"]) if vision else "")
	_d_cat.text = cat_name
	_d_cat.add_theme_color_override("font_color", col)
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
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	_body.add_child(hb)
	var sc := _scroll()
	sc.size_flags_stretch_ratio = 1.6
	hb.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	sc.add_child(list)
	var all: Array[Dictionary] = Codex.curiosities()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	list.add_child(head)
	head.add_child(ResearchIcons.IconView.new("star", 26, CURIO_COLOR))
	head.add_child(UITheme.label(tr("CURIOSITIES"), 15, CURIO_COLOR))
	head.add_child(UITheme.label(tr("%d / %d found") % [Codex.curiosities_found(), all.size()], 13, UITheme.MUTED))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = maxf(all.size(), 1)
	bar.value = Codex.curiosities_found()
	bar.custom_minimum_size = Vector2(160, 6)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(bar)
	var first: Control = null
	# Grouped by where they turn up, so a player knows a rocket trip might be needed.
	for group: String in [tr("Old Town"), tr("Anywhere"), tr("Wilderness bases"), tr("Frontiers"), tr("Other worlds")]:  # [late] +2 groups
		var items: Array[Dictionary] = []
		for c: Dictionary in all:
			if str(c["where"]).begins_with(group):
				items.append(c)
		if items.is_empty():
			continue
		var n_found: int = items.filter(func(c: Dictionary) -> bool: return bool(c["found"])).size()
		list.add_child(UITheme.label("%s   %d / %d" % [group.to_upper(), n_found, items.size()], 12, UITheme.MUTED))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		list.add_child(flow)
		for c: Dictionary in items:
			var b := _curio_button(c)
			flow.add_child(b)
			if first == null:
				first = b
		_fit_tiles(flow, 168.0)
	var det := PanelContainer.new()
	det.add_theme_stylebox_override("panel", _glass(14, 20))
	det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(det)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	det.add_child(_scroll_wrap(dv))  # [v6screens] scrolls on a short screen
	_c_icon = UITheme.label("?", 64, UITheme.MUTED)
	dv.add_child(_c_icon)
	_c_where = UITheme.label("", 12, CURIO_COLOR)
	_c_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(_c_where)
	_c_name = UITheme.label("", 24, Color.WHITE)
	_c_name.autowrap_mode = TextServer.AUTOWRAP_WORD
	dv.add_child(_c_name)
	_c_text = UITheme.label("", 16, UITheme.CREAM)
	_c_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	_c_text.custom_minimum_size = Vector2(280, 0)
	dv.add_child(_c_text)
	_c_quote = UITheme.label("", 14, UITheme.GOLD)
	_c_quote.autowrap_mode = TextServer.AUTOWRAP_WORD
	_c_quote.custom_minimum_size = Vector2(280, 0)
	dv.add_child(_c_quote)
	_c_reward = UITheme.label("", 13, UITheme.MUTED)
	dv.add_child(_c_reward)
	# Show the first found one (or the first hint) to start.
	var pick: Dictionary = all[0] if not all.is_empty() else {}
	for c: Dictionary in all:
		if bool(c["found"]):
			pick = c
			break
	if not pick.is_empty():
		_show_curio(pick)
	return first


func _curio_button(c: Dictionary) -> Button:
	var got: bool = bool(c["found"])
	var b := Button.new()
	b.custom_minimum_size = Vector2(168, 40)
	b.text = ("★  " + tr(str(c["name"]))) if got else "?   ? ? ?"
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 14)
	var col: Color = CURIO_COLOR
	b.add_theme_stylebox_override("normal", UITheme.box(Color(col.r * 0.15 + 0.05, col.g * 0.15 + 0.05, col.b * 0.15 + 0.05, 0.9) if got else Color(0.05, 0.055, 0.06, 0.85), Color(col, 0.45) if got else Color(1, 1, 1, 0.06), 1, 8, 8))
	b.add_theme_stylebox_override("hover", UITheme.box(Color(0.12, 0.12, 0.12, 0.95), UITheme.GOLD, 1, 8, 8))
	b.add_theme_stylebox_override("focus", UITheme.box(Color(0, 0, 0, 0), UITheme.GOLD, 2, 8, 8))
	b.add_theme_color_override("font_color", UITheme.CREAM if got else Color(UITheme.MUTED, 0.8))
	UITheme.juice(b, 1.04)
	b.focus_entered.connect(_show_curio.bind(c))
	b.mouse_entered.connect(_show_curio.bind(c))
	b.pressed.connect(func() -> void:
		_show_curio(c)
		Audio.play("click", 1.3, -10.0))
	return b


func _show_curio(c: Dictionary) -> void:
	var got: bool = bool(c["found"])
	_c_icon.text = "★" if got else "?"
	_c_icon.add_theme_color_override("font_color", CURIO_COLOR if got else Color(UITheme.MUTED, 0.6))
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
	_c_text.add_theme_color_override("font_color", UITheme.CREAM if got else UITheme.MUTED)


# --- Collection tab ([events]) --------------------------------------------------------
# Trinkets and photos from world events, contracts, streaks and Curio Capsules (systems/collection.gd).

func _build_collection() -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	_body.add_child(hb)
	var sc := _scroll()
	sc.size_flags_stretch_ratio = 1.6
	hb.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	sc.add_child(list)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	list.add_child(head)
	head.add_child(ResearchIcons.IconView.new("star", 26, COLLECT_COLOR))
	head.add_child(UITheme.label(tr("Collection").to_upper(), 15, COLLECT_COLOR))
	head.add_child(UITheme.label(tr("%d / %d complete") % [Museum.filled(), Museum.exhibits().size()], 13, UITheme.MUTED))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = maxf(Museum.exhibits().size(), 1)
	bar.value = Museum.filled()
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(48, 6)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(bar)
	var first: Control = _build_museum_list(list)  # [eggs2] Lumi's collection (every collectible, all planets)
	var pick: Dictionary = {}
	for src: String in Collection.sources():
		var items: Array = Collection.defs().filter(func(t: Dictionary) -> bool: return str(t.get("source", "")) == src)
		var n_found: int = items.filter(func(t: Dictionary) -> bool: return Collection.has(str(t["id"]))).size()
		list.add_child(UITheme.label("%s   %d / %d" % [Collection.source_name(src).to_upper(), n_found, items.size()], 12, UITheme.MUTED))
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		list.add_child(flow)
		for t: Dictionary in items:
			var got: bool = Collection.has(str(t["id"]))
			var b := Button.new()
			b.custom_minimum_size = Vector2(168, 40)
			b.text = ("◆  " + tr(str(t["name"]))) if got else "?   ? ? ?"
			b.clip_text = true
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.add_theme_font_size_override("font_size", 14)
			var col: Color = COLLECT_COLOR
			b.add_theme_stylebox_override("normal", UITheme.box(Color(col.r * 0.15 + 0.05, col.g * 0.15 + 0.05, col.b * 0.15 + 0.05, 0.9) if got else Color(0.05, 0.055, 0.06, 0.85), Color(col, 0.45) if got else Color(1, 1, 1, 0.06), 1, 8, 8))
			b.add_theme_stylebox_override("hover", UITheme.box(Color(0.12, 0.12, 0.12, 0.95), UITheme.GOLD, 1, 8, 8))
			b.add_theme_stylebox_override("focus", UITheme.box(Color(0, 0, 0, 0), UITheme.GOLD, 2, 8, 8))
			b.add_theme_color_override("font_color", UITheme.CREAM if got else Color(UITheme.MUTED, 0.8))
			UITheme.juice(b, 1.04)
			b.focus_entered.connect(_show_trinket.bind(t))
			b.mouse_entered.connect(_show_trinket.bind(t))
			b.pressed.connect(func() -> void:
				_show_trinket(t)
				Audio.play("click", 1.3, -10.0))
			flow.add_child(b)
			if first == null:
				first = b
			if pick.is_empty() and got:
				pick = t
		_fit_tiles(flow, 168.0)
	var det := PanelContainer.new()
	det.add_theme_stylebox_override("panel", _glass(14, 20))
	det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(det)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	det.add_child(_scroll_wrap(dv))  # [v6screens] scrolls on a short screen
	_c_icon = UITheme.label("?", 64, UITheme.MUTED)
	dv.add_child(_c_icon)
	_c_where = UITheme.label("", 12, COLLECT_COLOR)
	_c_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(_c_where)
	_c_name = UITheme.label("", 24, Color.WHITE)
	_c_name.autowrap_mode = TextServer.AUTOWRAP_WORD
	dv.add_child(_c_name)
	_c_text = UITheme.label("", 16, UITheme.CREAM)
	_c_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	_c_text.custom_minimum_size = Vector2(280, 0)
	dv.add_child(_c_text)
	_c_reward = UITheme.label("", 13, UITheme.MUTED)
	_c_reward.autowrap_mode = TextServer.AUTOWRAP_WORD
	_c_reward.custom_minimum_size = Vector2(280, 0)
	dv.add_child(_c_reward)
	if not Museum.exhibits().is_empty():  # [eggs2]
		_show_exhibit(first.get_meta("exhibit") if first and first.has_meta("exhibit") else Museum.exhibits()[0])
	else:
		if pick.is_empty() and not Collection.defs().is_empty():
			pick = Collection.defs()[0]
		if not pick.is_empty():
			_show_trinket(pick)
	return first


# [eggs2] Lumi's collection: every collectible in the game (data/museum.json) with counts and a
# silhouette while missing; the same list fills the Museum's plinths.
func _build_museum_list(list: VBoxContainer) -> Control:
	# [g7] One planet for this release: an exhibit that can only be found on a planet that is not
	# open is not listed (it was a "? ? ?" row nobody could ever fill), and the count is of what
	# is listed.
	var xs: Array = []
	for x0: Dictionary in Museum.exhibits():
		var k: int = Homeward.planet_index(str(x0.get("planet", "")))
		if k >= 0 and not Homeward.planet_open(k):
			continue
		xs.append(x0)
	if xs.is_empty():
		return null
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	list.add_child(head)
	head.add_child(UITheme.label(tr("Treasures").to_upper(), 15, COLLECT_COLOR))
	var treasures := xs.filter(func(x: Dictionary) -> bool: return x.get("kind") == "treasure")
	var found := treasures.filter(func(x: Dictionary) -> bool: return Museum.is_full(x)).size()
	head.add_child(UITheme.label(tr("%d / %d found") % [found, treasures.size()], 13, UITheme.MUTED))
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 8)
	flow.add_theme_constant_override("v_separation", 8)
	list.add_child(flow)
	var first: Control = null
	var other := xs.filter(func(e: Dictionary) -> bool: return e.get("kind") != "treasure")
	for x: Dictionary in treasures + other:
		if not other.is_empty() and x == other[0]:
			list.add_child(UITheme.label(tr("LUMI'S COLLECTION"), 15, COLLECT_COLOR))
			flow = HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", 8)
			flow.add_theme_constant_override("v_separation", 8)
			list.add_child(flow)
		var p: Vector2i = Museum.progress(x)
		var got: bool = p.x > 0
		var b := Button.new()
		b.set_meta("exhibit", x)
		b.custom_minimum_size = Vector2(236, 48)
		b.clip_text = true
		var col: Color = Color.html(str(x.get("color", ""))) if str(x.get("color", "")) != "" else COLLECT_COLOR
		b.add_theme_stylebox_override("normal", UITheme.box(Color(col.r * 0.15 + 0.05, col.g * 0.15 + 0.05, col.b * 0.15 + 0.05, 0.9) if got else Color(0.05, 0.055, 0.06, 0.85), Color(col, 0.45) if got else Color(1, 1, 1, 0.06), 1, 8, 8))
		b.add_theme_stylebox_override("hover", UITheme.box(Color(0.12, 0.12, 0.12, 0.95), UITheme.GOLD, 1, 8, 8))
		b.add_theme_stylebox_override("focus", UITheme.box(Color(0, 0, 0, 0), UITheme.GOLD, 2, 8, 8))
		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 8
		hb.add_theme_constant_override("separation", 8)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(hb)
		hb.add_child(CollectIcon.new(str(x.get("shape", "dot")), got, col, 34.0))
		var name_: String = tr(str(x["name"])) if got else "? ? ?"
		if not got and x.get("kind") == "treasure":
			var where := str(x["planet"])
			if where == "verdance" or Homeward.discovered(Homeward.planet_index(where)):
				name_ = "?   " + TreasureShelf.base_label(where, int(x["site"]), str(x["id"]))
		var cnt: String = ("  %d / %d" % [p.x, p.y]) if p.y > 1 else ("  ✓" if got else "")
		var l: Label = UITheme.label(name_ + cnt, 14, UITheme.CREAM if got else Color(UITheme.MUTED, 0.8))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(l)
		UITheme.juice(b, 1.04)
		b.focus_entered.connect(_show_exhibit.bind(x))
		b.mouse_entered.connect(_show_exhibit.bind(x))
		b.pressed.connect(func() -> void:
			_show_exhibit(x)
			Audio.play("click", 1.3, -10.0))
		flow.add_child(b)
		if first == null or str(x["id"]) == wanted_exhibit:
			first = b
	wanted_exhibit = ""
	list.add_child(UITheme.label(tr("TRINKETS AND CURIOS") + "   %d / %d" % [Collection.count(), Collection.total()], 13, UITheme.MUTED))
	return first


func _show_exhibit(x: Dictionary) -> void:  # [eggs2]
	if _c_icon == null:
		return
	var p: Vector2i = Museum.progress(x)
	var got: bool = p.x > 0
	_c_icon.text = "◆" if p.x >= p.y else ("◇" if got else "?")
	_c_icon.add_theme_color_override("font_color", COLLECT_COLOR if got else Color(UITheme.MUTED, 0.6))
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
		_c_text.text = tr("Keep exploring.")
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
	_c_icon.text = "◆" if got else "?"
	_c_icon.add_theme_color_override("font_color", COLLECT_COLOR if got else Color(UITheme.MUTED, 0.6))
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


## [v6screens] A detail column that scrolls when the screen is short (UI scale 1.5 at 720p), so
## the Codex never runs off the bottom (tools/ui_audit.gd).
func _scroll_wrap(c: Control) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(c)
	return sc


# --- Achievements tab ----------------------------------------------------------------

func _build_achievements() -> Control:
	var sc := _scroll()
	_body.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(grid)
	sc.resized.connect(func() -> void: grid.columns = clampi(int(sc.size.x / 330.0), 1, 3))  # [v6screens] cards never squeeze into each other
	var first: Control = null
	# Unlocked first (newest at the top), then the rest by progress.
	var list: Array = Achievements.shown_defs().duplicate()  # [v6screens]
	var um: Dictionary = Achievements.unlocked_map()
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ua: bool = um.has(a["id"])
		var ub: bool = um.has(b["id"])
		if ua != ub:
			return ua
		if ua:
			return float(um[a["id"]]) > float(um[b["id"]])
		return Achievements.progress(str(a["id"])) > Achievements.progress(str(b["id"])))
	for a: Dictionary in list:
		var card := _achievement_card(a)
		grid.add_child(card)
		if first == null:
			first = card
	return first


func _achievement_card(a: Dictionary) -> Button:
	var id: String = str(a["id"])
	var got: bool = Achievements.is_unlocked(id)
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 84)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_stylebox_override("normal", UITheme.box(Color(0.13, 0.1, 0.05, 0.9) if got else Color(0.05, 0.055, 0.065, 0.85), Color(UITheme.GOLD, 0.5) if got else Color(1, 1, 1, 0.06), 1, 12, 10))
	b.add_theme_stylebox_override("hover", UITheme.box(Color(0.12, 0.11, 0.1, 0.95), UITheme.GOLD, 1, 12, 10))
	b.add_theme_stylebox_override("pressed", UITheme.box(Color(0.12, 0.11, 0.1, 0.95), UITheme.GOLD, 1, 12, 10))
	b.add_theme_stylebox_override("focus", UITheme.box(Color(0, 0, 0, 0), UITheme.GOLD, 2, 12, 10))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 12
	hb.offset_right = -12
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	var ic := ResearchIcons.IconView.new(str(a.get("icon", "star")), 50, UITheme.GOLD if got else Color(0.5, 0.52, 0.53))
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(ic)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(vb)
	var n := UITheme.label(tr(str(a["name"])), 16, Color.WHITE if got else UITheme.CREAM)
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(n)
	var d := UITheme.label(tr(str(a.get("desc", ""))), 12, UITheme.MUTED)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(d)
	if got:
		var stamp: Variant = Achievements.unlocked_map()[id]
		var dated: bool = (stamp is float or stamp is int) and float(stamp) > 86400.0  # [o181] an old world's plain true has no date
		var l := UITheme.label(tr("Unlocked  ·  %s") % Time.get_date_string_from_unix_time(L10nFmt.local_unix(float(stamp))) if dated else tr("Unlocked"), 11, UITheme.GOLD)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(l)
	else:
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
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(bar)
		var c: Dictionary = a.get("cond", {})
		var pl := UITheme.label("  %s / %s" % [_short(Achievements.value_of(c)), _short(float(c.get("target", 1)))], 11, UITheme.MUTED)
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pl)
	UITheme.juice(b, 1.02)
	# [v6screens] The card grows with its text (long descriptions wrap to more lines in some
	# languages) instead of spilling into the card below.
	hb.minimum_size_changed.connect(_grow_card.bind(b, hb))
	_grow_card.bind(b, hb).call_deferred()
	return b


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
	sc.resized.connect(func() -> void: grid.columns = clampi(int(sc.size.x / 300.0), 1, 3))  # [v6screens] narrow screens: fewer columns
	var st: Dictionary = GameState.stats
	var junk_rows: Array = []
	for t: String in Economy.junk_ids:
		junk_rows.append([Color.html(str(Economy.junk_types[t].get("cube_color", "#888888"))).lightened(0.25), tr(str(Economy.junk_types[t].get("name", t))), _kg(Codex.junk_kg(t))])
	junk_rows.append([UITheme.GOLD, tr("Total"), _kg(Codex.junk_kg("*"))])
	var first: Control = _stat_card(grid, tr("Trash removed"), tr("by type"), junk_rows)
	_stat_card(grid, tr("Cleaning"), "", [
		[UITheme.GOLD, tr("Hexes cleaned"), _int(st.get("hexes_cleaned", 0))],
		[UITheme.GREEN, tr("Hexes restored"), _int(st.get("hexes_restored", 0))],
		[UITheme.CREAM, tr("Bales pressed"), _int(st.get("cubes_made", 0))],
		[Color(0.6, 0.86, 1.0), tr("Pure bales"), _int(st.get("pure_cubes", 0))],
		[UITheme.GOLD, tr("Perfect bales"), _int(st.get("perfect_cubes", 0))],
		[UITheme.MUTED, tr("Lumpy bales"), _int(st.get("lumpy_cubes", 0))],
		[UITheme.GOLD, tr("Bales burned"), _int(st.get("cubes_cashed", 0))],
		# TRANSLATORS: a stat line; {money} is the planet's money by name (Cubes, Glass, Salt, Ice, Ingots).
		[UITheme.GOLD, tr("{money} earned").format({"money": Currencies.local_name()}), Currencies.have_text(BigNum.from_serialized(st.get("cubes_earned_total", [0.0, 0])).to_float())],  # [planets-money]
	])
	_stat_card(grid, tr("Growing", "stats heading"), "", [
		[UITheme.GREEN, tr("Plants grown") if AutoGrow.on() else tr("Seeds planted"), _int(st.get("plants_sprouted" if AutoGrow.on() else "plants_planted", 0))],  # [v13goals]
		[Color(1.0, 0.85, 0.4), tr("Plants bloomed"), _int(st.get("plants_bloomed", 0))],
		[Color(0.6, 0.8, 1.0), tr("Air filtered"), _int(st.get("air_filtered", 0))],
	])
	_stat_card(grid, tr("Robots"), "", [
		[Color(0.4, 0.72, 1.0), tr("Robots built"), _int(st.get("robots_built", 0))],
		[UITheme.CREAM, tr("Bales by robots"), _int(st.get("robot_bales", 0))],
		[UITheme.GOLD, tr("Parts found"), _int(st.get("parts_found", 0))],
	])
	var entries := _entry_counts()
	_stat_card(grid, tr("Exploring"), "", [
		[UITheme.CREAM, tr("Distance covered"), _dist(float(st.get("distance_m", 0.0)))],
		[Color(0.5, 0.85, 1.0), tr("Memory shards read"), _int(st.get("shards_found", 0))],
		[Color(0.83, 0.61, 1.0), tr("Codex entries"), "%d / %d" % [entries.x, entries.y]],
		[UITheme.MUTED, tr("Time played"), _time(float(st.get("time_played", 0.0)))],
	])
	var projects := BenchLists.study_counts()
	_stat_card(grid, tr("Progress"), "", [
		[UITheme.GOLD, tr("Upgrades bought"), _int(st.get("upgrades_bought", 0))],
		[Color(0.45, 0.8, 1.0), tr("Field notes logged"), _int(st.get("data_earned", 0))],
		[Color(0.45, 0.8, 1.0), tr("Projects known"), "%d / %d" % [projects.x, projects.y]],
		[Color(0.45, 0.8, 1.0), tr("Paid projects finished"), _int(Research.finished_count())],
		[UITheme.GOLD, tr("Achievements"), "%d / %d" % [Achievements.shown_unlocked_count(), Achievements.shown_defs().size()]],
		[UITheme.CREAM, tr("Best base level"), str(Achievements.best_hub_level())],
	])
	return first


## A stats card; focusable so a controller can scroll through them.
func _stat_card(parent: Control, title: String, subtitle: String, rows: Array) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _glass(12, 14))
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.focus_mode = Control.FOCUS_ALL
	pc.set_meta("own_focus_ring", true)  # [v6screens] its border turns gold on focus (tools/ui_audit.gd)
	parent.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)  # all six cards fit a 16:9 window without scrolling
	pc.add_child(vb)
	var th := HBoxContainer.new()
	vb.add_child(th)
	th.add_child(UITheme.label(title.to_upper(), 15, UITheme.GOLD))
	if subtitle != "":
		th.add_child(UITheme.label("  " + subtitle, 12, UITheme.MUTED))
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.07)
	line.custom_minimum_size = Vector2(0, 1)
	vb.add_child(line)
	for r: Array in rows:
		vb.add_child(UITheme.stat_row(r[0], str(r[1]), str(r[2])))
	pc.focus_entered.connect(func() -> void: pc.add_theme_stylebox_override("panel", Inst.panel(14)))
	pc.focus_exited.connect(func() -> void: pc.add_theme_stylebox_override("panel", _glass(12, 14)))
	return pc


# --- Formatting ----------------------------------------------------------------------

static func _int(v: Variant) -> String:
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
	if v >= 1.0e6:
		return "%.1fM" % (v / 1.0e6)
	if v >= 10000.0:
		return "%.1fK" % (v / 1000.0)
	if is_equal_approx(v, round(v)) or v >= 100.0:
		return _group(int(round(v)))
	return "%.1f" % v

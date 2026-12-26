class_name ExtrasPanel
extends CanvasLayer
## [extras] Treasures, the CD player, the album and the nursery share the Keepsakes panel.
## Pause opens the last tab and the base radio opens the CD player.
## Pad: LB / RB switch tabs, the d-pad moves focus, A presses, left / right moves the album's
## before/after slider, B (or Esc) closes.

const TABS: Array[String] = ["treasures", "radio", "album", "nursery"]
const TAB_NAMES: Dictionary = {"treasures": "Treasures", "radio": "CD player", "album": "Album", "nursery": "Nursery"}  # l10n
const VIEW_SIZE := Vector2(620, 349)
const THUMBNAILS := 12

var world: Node
var is_open: bool = false
var tab: String = "treasures"
var _root: Control
var _margins: MarginContainer
var _tab_row: HBoxContainer
var _page := Vector2.ZERO  # the room inside the frame
var _close_btn: CloseButton
var _view_size: Vector2 = VIEW_SIZE
var _tab_btns: Dictionary = {}
var _body: HBoxContainer
var _first: Control
var _album_hub: int = -1
var _album_kind: String = ""
var _album_photo: int = -1
var _view: BeforeAfterView
var _slider: HSlider
var _tex_cache: Dictionary = {}
var _confirm: String = ""
var _hidden_hud: Array[CanvasLayer] = []


## A tab becomes available when its feature or collection exists.
static func tab_open(t: String) -> bool:
	match t:
		"treasures":  # [treasures] from the first find (the one in the open at Landing Yard says where it is kept)
			return not Treasures.found_ids().is_empty()
		"radio":
			return YardBuilds.built("radio")
		"album":
			return CameraBot.available() or not PhotoAlbum.districts().is_empty()
		"nursery":
			return YardBuilds.built("nursery") or Nursery.count() > 0
	return false


static func open_tabs() -> Array[String]:
	var out: Array[String] = []
	for t: String in TABS:
		if tab_open(t):
			out.append(t)
	return out


static func open_for(slice: Node, p_tab: String = "radio") -> void:
	var p: ExtrasPanel = slice.get_node_or_null("ExtrasPanel") as ExtrasPanel if slice else null
	if p:
		p.open_panel(p_tab)


func _ready() -> void:
	layer = 31
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.05, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_margins = MarginContainer.new()  # the frame, header and tabs of the Codex
	_margins.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_margins)
	_root.resized.connect(_fit)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Inst.panel(20))
	_margins.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	pc.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	vb.add_child(head)
	var title: Control = Inst.header(tr("KEEPSAKES"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_close_btn = CloseButton.new()
	_close_btn.pressed.connect(close_panel)
	head.add_child(_close_btn)
	_tab_row = HBoxContainer.new()
	_tab_row.add_theme_constant_override("separation", 8)
	vb.add_child(_tab_row)
	for t: String in TABS:
		var b := Button.new()
		b.text = tr(str(TAB_NAMES[t]))
		b.custom_minimum_size = Vector2(0, 42)
		b.focus_mode = Control.FOCUS_ALL
		b.pressed.connect(func() -> void: _set_tab(t))
		_tab_row.add_child(b)
		_tab_btns[t] = b
	_tab_row.add_child(PromptLabel.new("{pad:ui_tab_prev}{pad:ui_tab_next}", 13))
	_body = HBoxContainer.new()
	_body.add_theme_constant_override("separation", 12)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_body)
	_root.visible = false


## One size for every page, the Codex's; a short or narrow screen (interface scale 1.5) gets what fits.
func _fit() -> void:
	var before: Vector2 = _page
	CodexScreen.fit_book(_margins, _root.size)
	var side: float = _margins.get_theme_constant("margin_left") + _margins.get_theme_constant("margin_right")
	var ends: float = _margins.get_theme_constant("margin_top") + _margins.get_theme_constant("margin_bottom")
	_page = _root.size - Vector2(side, ends) - Vector2(40, 40)
	# A tab is as wide as one of the Codex's six, or as its word needs.
	for b: Button in _tab_btns.values():
		var word: float = b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x + 22.0
		b.custom_minimum_size.x = maxf(floorf((_page.x - 40.0) / CodexScreen.TABS.size()), word)
	# The picture with its slider and buttons fits beside the list and under the tabs.
	var part: float = minf((_page.x - 302.0) / VIEW_SIZE.x, (_page.y - 249.0) / VIEW_SIZE.y)
	_view_size = (VIEW_SIZE * clampf(part, 0.5, 1.3)).floor()
	if is_open and before != Vector2.ZERO and _page != before:
		_rebuild()


func open_panel(p_tab: String = "") -> void:
	# Pause passes an empty tab. A stale deep link must never open an unrelated tab.
	if not p_tab.is_empty():
		if p_tab not in TABS:
			return
		tab = p_tab
	var tabs: Array[String] = open_tabs()  # [qafix]
	if tabs.is_empty():  # [v6screens] nothing to show yet (Pause hides the button too)
		return
	if not (tab in tabs):
		tab = tabs[0]
	for k: String in _tab_btns:
		(_tab_btns[k] as Button).visible = k in tabs
	_tab_row.visible = tabs.size() > 1  # nothing to choose yet
	if not is_open:
		is_open = true
		_root.visible = true
		_fit()
		_root.modulate.a = 0.0
		create_tween().tween_property(_root, "modulate:a", 1.0, 0.15)
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		EventBus.ui_modal_changed.emit(true)
		GameState.inc_stat("keepsakes_opened")
		_hidden_hud = HoloFrame.hide_hud(get_tree(), layer)  # the compass showed over the panel
	_set_tab(tab)


func close_panel() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	HoloFrame.show_hud(_hidden_hud)
	_tex_cache.clear()
	get_tree().paused = false
	EventBus.ui_modal_changed.emit(false)
	if world and world.has_method("_on_modal_closed"):
		world._on_modal_closed()


func _set_tab(t: String) -> void:
	if t not in TABS:
		return
	tab = t
	_confirm = ""
	for k: String in _tab_btns:
		var b: Button = _tab_btns[k]
		var on: bool = k == t
		Inst.tab(b, on)
	_rebuild()


func _rebuild() -> void:
	for c: Node in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_view = null
	_slider = null
	_first = null
	match tab:
		"treasures": TreasureShelf.build(self, _body, func(b: Control) -> void: _first = b, _rebuild)
		"radio": _build_radio()
		"album": _build_album()
		"nursery": _build_nursery()
	_wire_page()
	_focus_current.call_deferred(_first)
	_show_focus()


## A scrolled list can sit beside a button below the visible part of the other column.
## Link the rows in reading order once at page build, before either column scrolls.
func _rows(column: int) -> Array[Array]:
	var rows: Array[Array] = []
	if column >= _body.get_child_count():
		return rows
	var last: Node
	for c: Control in _body.get_child(column).find_children("*", "Control", true, false):
		if not (c is Button or c == _slider) or c.focus_mode != Control.FOCUS_ALL or not c.is_visible_in_tree():
			continue
		var parent := c.get_parent()
		var wide := 1
		if parent is GridContainer:
			wide = (parent as GridContainer).columns
		elif parent is HFlowContainer:
			wide = parent.get_child_count()  # Left and right follow a row even when it wraps.
		if rows.is_empty() or parent != last or rows[-1].size() >= wide:
			rows.append([])
		rows[-1].append(c)
		last = parent
	return rows


func _wire_rows(rows: Array[Array], back: Control, left: Control, right: Control) -> void:
	for y: int in rows.size():
		var row: Array = rows[y]
		for x: int in row.size():
			var c: Control = row[x]
			var above: Control = back if y == 0 else rows[y - 1][mini(x, rows[y - 1].size() - 1)]
			c.focus_neighbor_top = c.get_path_to(above)
			if y + 1 < rows.size():
				c.focus_neighbor_bottom = c.get_path_to(rows[y + 1][mini(x, rows[y + 1].size() - 1)])
			if c == _slider:
				continue  # Left and right adjust the picture.
			if x > 0 or left:
				c.focus_neighbor_left = c.get_path_to(row[x - 1] if x > 0 else left)
			if x + 1 < row.size() or right:
				c.focus_neighbor_right = c.get_path_to(row[x + 1] if x + 1 < row.size() else right)


func _wire_page() -> void:
	var back: Control = _tab_btns[tab] if _tab_row.visible else _close_btn
	var left := _rows(0)
	var right := _rows(1)
	if _first == null:
		var choices := left if not left.is_empty() else right
		_first = back if choices.is_empty() else choices[0][0]
	var down: Control = back if _tab_row.visible else _first
	_close_btn.focus_neighbor_bottom = _close_btn.get_path_to(down) if down != _close_btn else NodePath()
	var prior: Button
	for b: Button in _tab_btns.values():
		if not b.is_visible_in_tree():
			continue
		b.focus_neighbor_top = b.get_path_to(_close_btn)
		b.focus_neighbor_bottom = b.get_path_to(_first) if b != _first else NodePath()
		b.focus_neighbor_left = b.get_path_to(prior) if prior else NodePath()
		b.focus_neighbor_right = NodePath()
		if prior:
			prior.focus_neighbor_right = prior.get_path_to(b)
		prior = b
	var home: Control = null
	if not left.is_empty():
		home = _first if _body.get_child(0).is_ancestor_of(_first) else left[0][0]
	_wire_rows(left, back, null, right[0][0] if not right.is_empty() else null)
	_wire_rows(right, back, home, null)


## A new page is focused before its rows have their places, and its list then scrolls to a wrong one.
func _show_focus() -> void:
	for k: int in 2:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	var at: Control = get_viewport().gui_get_focus_owner() if is_open else null
	if at == null or not _body.is_ancestor_of(at):
		return
	var up: Node = at.get_parent()
	while up != _body:
		if up is ScrollContainer:
			(up as ScrollContainer).ensure_control_visible(at)
		up = up.get_parent()


func _focus_current(control: Control) -> void:
	if is_instance_valid(control) and control == _first and control.is_visible_in_tree():
		control.grab_focus()


# --- Shared bits -------------------------------------------------------------------------

## A page's column: `width` px, or a share of the page when it is under 10.
func _col(width: float, title: String = "") -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", TreasureShelf._glass(16))
	if width < 10.0:
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pc.size_flags_stretch_ratio = width
	else:
		pc.custom_minimum_size = Vector2(width, 0)
	_body.add_child(pc)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	pc.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 8)
	sc.add_child(vb)
	if title != "":
		vb.add_child(UITheme.label(title.to_upper(), 14, UITheme.MUTED))
	return vb


func _btn(parent: Control, text: String, cb: Callable, h: float = 44.0) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(func() -> void:
		Audio.play("click", 1.0, -6.0)
		cb.call())
	parent.add_child(b)
	if _first == null:
		_first = b
	return b


## The chosen row: cyan.
static func _mark(b: Button) -> void:
	b.set_meta("got", true)
	CodexScreen.dress(b, true)
	b.add_theme_color_override("font_color", UITheme.CHOSEN_INK)


func _wrap(text: String, size: int, col: Color) -> Label:
	var l: Label = UITheme.label(text, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _tex(path: String, district: bool = false) -> Texture2D:
	var key := ("district/" if district else "photo/") + path
	if not _tex_cache.has(key):
		var texture := PhotoAlbum.load_texture(path, district)
		if texture == null:
			return null  # A background save may still be writing this file.
		_tex_cache[key] = texture
	return _tex_cache[key]


# --- Radio -------------------------------------------------------------------------------

func _build_radio() -> void:
	# [tunes] The CD player: Shuffle (all your CDs), or pick one to play on repeat. Locked CDs show
	# where they are found. ui/extras_cd_list.gd builds the rows.
	ExtrasCdList.build(self, _body, func(b: Button) -> void:
		if _first == null:
			_first = b, _rebuild)


# --- Album -------------------------------------------------------------------------------

func _milestone_hint(kind: String) -> String:
	match kind:
		"m50": return tr("Lumi takes the “Half clean” photo when the map reaches 50%.")
		"thriving": return tr("Bring %d%% of the land up to Thriving.") % roundi(PhotoAlbum.THRIVING_SHARE * 100.0)
		"base5": return tr("Upgrade the base to level 5")
	return tr("not yet")


func _build_album() -> void:
	var hubs: Array[int] = PhotoAlbum.districts()
	var photos: Array = PhotoAlbum.st()["photos"]
	var oldest := maxi(0, photos.size() - THUMBNAILS)
	if _album_photo >= 0 and (_album_photo < oldest or _album_photo >= photos.size()):
		_album_photo = photos.size() - 1  # The previous choice rolled out of the visible grid.
	if _album_photo < 0 and not hubs.has(_album_hub):
		_album_hub = -1
		_album_kind = ""
		if hubs.has(GameState.current_hub):
			_album_hub = GameState.current_hub
		elif not hubs.is_empty():
			_album_hub = hubs[0]
		elif not photos.is_empty():
			_album_photo = photos.size() - 1  # No base portrait yet. Start on the newest thumbnail.
	var left: VBoxContainer = _col(250, tr("Bases"))
	if hubs.is_empty():
		left.add_child(_wrap(tr("Lumi takes a picture of each base on arrival, and \"after\" pictures as it gets clean."), 14, UITheme.MUTED))
	for h: int in hubs:
		var e: Dictionary = PhotoAlbum.entry(h)
		var after: String = PhotoAlbum.latest_after(h)
		var b: Button = _btn(left, "%s\n%s" % [tr(str(e.get("name", "?"))), PhotoAlbum.milestone_name(after) if after != "" else tr("Before only")], func() -> void:
			_album_hub = h
			_album_photo = -1
			_album_kind = ""
			_rebuild(), 52)
		if h == _album_hub and _album_photo < 0:
			_mark(b)
			_first = b
	left.add_child(UITheme.label(tr("PHOTOS  ·  %d") % photos.size(), 14, UITheme.MUTED))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	left.add_child(grid)
	for i: int in range(photos.size() - 1, oldest - 1, -1):
		var p: Dictionary = photos[i]
		var tb := Button.new()
		tb.custom_minimum_size = Vector2(108, 61)
		tb.icon = _tex(str(p.get("thumb", "")))
		tb.expand_icon = true
		tb.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tb.text = "" if tb.icon else tr("Photo")
		var idx: int = i
		tb.pressed.connect(func() -> void:
			_album_photo = idx
			_rebuild())
		grid.add_child(tb)
		if idx == _album_photo:
			_mark(tb)
			_first = tb
	if photos.is_empty():
		left.add_child(_wrap(tr("Photos you take in photo mode show up here."), 14, UITheme.MUTED))
		left.add_child(_wrap(tr("Pause") + " > " + tr("Photo mode"), 14, UITheme.CREAM))
	var right: VBoxContainer = _col(1)
	if _album_photo >= 0 and _album_photo < photos.size():
		var p2: Dictionary = photos[_album_photo]
		right.add_child(UITheme.label(tr("PHOTO MODE"), 14, UITheme.MUTED))
		var tr_ := TextureRect.new()
		tr_.custom_minimum_size = _view_size
		tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr_.texture = _tex(str(p2.get("src", ""))) if _tex(str(p2.get("src", ""))) else _tex(str(p2.get("thumb", "")))
		if tr_.texture:
			right.add_child(tr_)
		else:
			tr_.free()
			right.add_child(_wrap(tr("No picture yet"), 15, UITheme.MUTED))
		right.add_child(UITheme.label(Time.get_datetime_string_from_unix_time(L10nFmt.local_unix(float(p2.get("unix", 0.0))), true), 14, UITheme.MUTED))
		return
	if _album_hub < 0:
		right.add_child(_wrap(tr("No pictures yet."), 15, UITheme.MUTED))
		return
	var e2: Dictionary = PhotoAlbum.entry(_album_hub)
	if _album_kind == "" or not PhotoAlbum.has_shot(_album_hub, _album_kind):
		_album_kind = PhotoAlbum.latest_after(_album_hub)
	right.add_child(UITheme.label(tr(str(e2.get("name", ""))).to_upper(), 14, UITheme.MUTED))
	_view = BeforeAfterView.new()
	_view.custom_minimum_size = _view_size
	_view.before = _tex(str(e2.get("before", "")), true)
	_view.after = _tex(str(e2.get(_album_kind, "")), true) if _album_kind != "" else null
	_view.after_label = PhotoAlbum.milestone_name(_album_kind).to_upper() if _album_kind != "" else ""
	_view.before_label = tr("BEFORE")
	right.add_child(_view)
	if _view.before != null and _view.after != null:
		_slider = HSlider.new()
		_slider.min_value = 0.0
		_slider.max_value = 1.0
		_slider.step = 0.01
		_slider.value = 0.5
		_slider.custom_minimum_size = Vector2(_view_size.x, 24)
		for part: String in ["grabber_area", "grabber_area_highlight"]:
			_slider.add_theme_stylebox_override(part, UITheme.box(Color(UITheme.ICE, 0.85), Color(0, 0, 0, 0), 0, 1, 2))
		_slider.value_changed.connect(func(v: float) -> void: _view.split = v)
		right.add_child(_slider)
		_first = _slider
	elif _view.before == null or _album_kind != "":
		right.add_child(_wrap(tr("This picture is missing. You can still take your own in photo mode."), 14, UITheme.MUTED))
	var row := HFlowContainer.new()  # wraps at large text and in long languages
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	right.add_child(row)
	for m: String in PhotoAlbum.MILESTONES:
		var mb := Button.new()
		var has: bool = PhotoAlbum.has_shot(_album_hub, m)
		mb.text = PhotoAlbum.milestone_name(m) if has else "%s  ·  %s" % [PhotoAlbum.milestone_name(m), tr("not yet")]
		mb.disabled = not has
		mb.focus_mode = Control.FOCUS_ALL
		mb.custom_minimum_size = Vector2(0, 36)
		mb.add_theme_font_size_override("font_size", 14)
		if m == _album_kind:
			_mark(mb)
		if has:
			var mm: String = m
			mb.pressed.connect(func() -> void:
				_album_kind = mm
				_rebuild())
		else:
			# MenuNav deliberately stops at a disabled control when it can explain the lock.
			mb.tooltip_text = _milestone_hint(m)
		row.add_child(mb)
	if _album_kind == "":
		right.add_child(_wrap(_milestone_hint("m50"), 14, UITheme.MUTED))


# --- Nursery -----------------------------------------------------------------------------

func _build_nursery() -> void:
	var recs: Array = Nursery.list()
	var fl: Fleet = world.get("fleet") as Fleet if world else null
	var crew: Array = fl.robots() if fl else []
	# On a round planet the fleet's robots are the crew's, and those can't retire: say nothing of them.
	var none: bool = fl == null or fl.robot_total() == 0
	if recs.is_empty():
		_nursery_start(crew.is_empty(), none)
		if crew.is_empty():  # one calm page, not two empty boxes
			return
	else:
		_nursery_list(recs)
	var right: VBoxContainer = _col(1, tr("RETIRE A ROBOT"))
	if not recs.is_empty():  # (the first page says it itself)
		right.add_child(_wrap(tr("Retiring gives a few Parts back, and the robot keeps its name and personality in the nursery."), 14, UITheme.MUTED))
	if crew.is_empty():
		if none:
			right.add_child(_wrap(tr("No robots at this base."), 15, UITheme.CREAM))
			right.add_child(_wrap(tr("Build a robot at the Bot Bay"), 14, UITheme.MUTED))
		return
	_nursery_crew(right, fl)


## Before the first caretaker: what the nursery is for and how it gets one.
func _nursery_start(alone: bool, no_robots: bool) -> void:
	var page: VBoxContainer = _col(1.2)
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.alignment = BoxContainer.ALIGNMENT_CENTER
	var mid := VBoxContainer.new()
	var low: bool = _page.y < 480.0  # interface scale 1.5: all of it without scrolling
	mid.add_theme_constant_override("separation", 8 if low else 16)
	mid.custom_minimum_size.x = minf(520.0, _page.x - 60.0) if alone else 0.0
	mid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER if alone else Control.SIZE_EXPAND_FILL
	page.add_child(mid)
	var pic := ResearchIcons.IconView.new("flower", 48 if low else 72, UITheme.ICE)
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid.add_child(pic)
	var name_l: Label = _wrap(tr("The garden is waiting for its first caretaker"), 20, UITheme.CREAM)
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(name_l)
	var lines: Array = [
		["bot", tr("Old or Mk I-II robots can retire here and look after the nursery garden.")],
		["gear", tr("Retiring gives a few Parts back, and the robot keeps its name and personality in the nursery.")],
		["sprout", tr("Each caretaker makes plants grow %d%% faster, up to %d%%.") % [roundi(Nursery.BONUS_PER * 100.0), roundi(Nursery.BONUS_CAP * 100.0)]]]
	if no_robots:
		lines.append(["map", tr("No robots at this base.") + " " + tr("Build a robot at the Bot Bay") + "."])
	for l: Array in lines:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.add_child(ResearchIcons.IconView.new(str(l[0]), 28, UITheme.ICE, false))
		var words: Label = _wrap(str(l[1]), 15, UITheme.MUTED)
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(words)
		mid.add_child(row)


func _nursery_list(recs: Array) -> void:
	var left: VBoxContainer = _col(1.2, tr("CARETAKERS  ·  %d") % recs.size())
	left.add_child(_wrap(tr("Garden bonus: plants grow %d%% faster (up to %d%%).") % [int(round(Nursery.garden_bonus() * 100.0)), int(round(Nursery.BONUS_CAP * 100.0))], 14, UITheme.GREEN))
	for i: int in range(recs.size() - 1, -1, -1):
		var r: Dictionary = recs[i]
		var tdef: Dictionary = RobotBuilder.trait_def(str(r.get("trait", "")))
		var tier: int = int(r.get("tier", 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(ResearchIcons.IconView.new("bot", 22, UITheme.ICE, false))
		row.add_child(_wrap("%s  ·  %s %s" % [str(r.get("name", "")), tr(str(Economy.robots.get(str(r.get("type", "")), {}).get("name", ""))), Economy.tier_name(tier)], 15, UITheme.CREAM))
		row.add_child(UITheme.label(tr(str(tdef.get("name", ""))), 14, UITheme.MUTED))
		left.add_child(row)


func _nursery_crew(right: VBoxContainer, fl: Fleet) -> void:
	for rb: Robot in fl.robots():
		var why: String = Nursery.retire_block_reason(rb)
		var key: String = rb.robot_name
		var label: String = "%s  ·  %s %s" % [rb.robot_name, tr(str(Economy.robots.get(rb.type_id, {}).get("name", ""))), Economy.tier_name(rb.tier)]
		if why == "":
			label += "\n" + (tr("Press again to retire (+%d Parts)") % Nursery.refund_for(rb.tier) if _confirm == key else tr("Retire  (+%d Parts)") % Nursery.refund_for(rb.tier))
		else:
			label += "\n" + why
		var robot: Robot = rb
		var b: Button = _btn(right, label, func() -> void:
			if Nursery.retire_block_reason(robot) != "":
				return
			if _confirm != key:
				_confirm = key
				_rebuild()
				return
			_confirm = ""
			Nursery.retire(fl, robot)
			_rebuild(), 52)
		b.add_theme_color_override("font_color", UITheme.GOLD if _confirm == key else (UITheme.CREAM if why == "" else UITheme.MUTED))
		if _confirm == key:
			_first = b


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if Settings.just_pressed(event, "pause") or Settings.just_pressed(event, "ui_cancel"):
		close_panel()
		get_viewport().set_input_as_handled()
	elif Settings.just_pressed(event, "ui_tab_next") or Settings.just_pressed(event, "ui_tab_prev"):
		var tabs: Array[String] = open_tabs()  # [qafix] only the tabs that are there
		var i: int = maxi(tabs.find(tab), 0)
		_set_tab(tabs[(i + (1 if Settings.just_pressed(event, "ui_tab_next") else tabs.size() - 1)) % tabs.size()])
		get_viewport().set_input_as_handled()


## Before / after: the "after" picture fills the frame and the "before" one is revealed to the
## left of the split line (0..1), with a thin handle.
class BeforeAfterView extends Control:
	var before: Texture2D
	var after: Texture2D
	var before_label: String = "BEFORE"
	var after_label: String = ""
	var split: float = 0.5:
		set(v):
			split = clampf(v, 0.0, 1.0)
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Color(0.02, 0.055, 0.08))
		var font: Font = UITheme.font()
		if before == null:
			if after != null:
				draw_texture_rect(after, r, false)
				_tag(font, after_label, Vector2(size.x - 10.0, 22.0), true)
				return
			draw_string(font, Vector2(16, size.y * 0.5), TranslationServer.translate("No picture yet"), HORIZONTAL_ALIGNMENT_LEFT, -1, ReadableUI.px(16), UITheme.MUTED)
			return
		if after == null:
			draw_texture_rect(before, r, false)
		else:
			draw_texture_rect(after, r, false)
			var ts: Vector2 = before.get_size()
			var w: float = size.x * split
			draw_texture_rect_region(before, Rect2(0, 0, w, size.y), Rect2(0, 0, ts.x * split, ts.y))
			draw_rect(Rect2(w - 1.0, 0, 2.0, size.y), Color(1, 1, 1, 0.85))
			draw_circle(Vector2(w, size.y * 0.5), 9.0, Color(1, 1, 1, 0.9))
			draw_circle(Vector2(w, size.y * 0.5), 6.0, Color(0.03, 0.1, 0.13, 0.9))
			_tag(font, after_label, Vector2(size.x - 10.0, 22.0), true)
		_tag(font, before_label, Vector2(10.0, 22.0), false)

	func _tag(font: Font, text: String, at: Vector2, right: bool) -> void:
		if text == "":
			return
		var px: int = ReadableUI.px(13)
		var tw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var x: float = at.x - tw - 12.0 if right else at.x
		draw_rect(Rect2(x, at.y - px - 3.0, tw + 12.0, px + 8.0), Color(0, 0, 0, 0.55))
		draw_string(font, Vector2(x + 6.0, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)

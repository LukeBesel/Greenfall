class_name ExtrasPanel
extends CanvasLayer
## [extras] Treasures, the CD player, the album and the nursery share the Keepsakes panel.
## Pause opens the last tab and the base radio opens the CD player.
## Pad: LB / RB switch tabs, the d-pad moves focus, A presses, left / right moves the album's
## before/after slider, B (or Esc) closes.

const TABS: Array[String] = ["treasures", "radio", "album", "nursery"]
const TAB_NAMES: Dictionary = {"treasures": "Treasures", "radio": "CD player", "album": "Album", "nursery": "Nursery"}  # l10n
const VIEW_SIZE := Vector2(560, 315)
## The Album reads this many small photos as it opens; the others follow, a few each frame.
const THUMBS_AT_ONCE: int = 12
const THUMBS_A_FRAME: int = 4

var world: Node
var is_open: bool = false
var tab: String = "treasures"
var _root: Control
var _tab_btns: Dictionary = {}
var _body: HBoxContainer
var _first: Control
var _album_hub: int = -1
var _album_kind: String = ""
var _album_photo: int = -1
var _view: BeforeAfterView
var _slider: HSlider
var _tex_cache: Dictionary = {}
var _thumbs_due: Array[Array] = []  # [button, path] of the small photos still to read
var _full_src: String = ""  # the photo shown in full: only this one stays in _tex_cache
var _album_col: ScrollContainer
var _confirm: String = ""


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
	dim.color = Color(0.03, 0.035, 0.04, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(cc)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(980, 560)
	pc.add_theme_stylebox_override("panel", Inst.panel(20))
	cc.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	pc.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)
	var title: Label = UITheme.label(tr("KEEPSAKES"), 24, Color.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	for t: String in TABS:
		var b := Button.new()
		b.text = tr(str(TAB_NAMES[t]))
		b.custom_minimum_size = Vector2(0, 38)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void: _set_tab(t))
		head.add_child(b)
		_tab_btns[t] = b
	var hint: Label = UITheme.label("", 12, UITheme.MUTED)
	Settings.bind_text(hint, func() -> String: return tr("%s / %s  switch tabs") % [Settings.glyph("ui_tab_prev"), Settings.glyph("ui_tab_next")])
	head.add_child(hint)
	_body = HBoxContainer.new()
	_body.add_theme_constant_override("separation", 16)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_body)
	_root.visible = false
	set_process(false)  # only while small photos wait to be read


func _process(_delta: float) -> void:
	var left: int = THUMBS_A_FRAME
	while left > 0 and not _thumbs_due.is_empty():
		var due: Array = _thumbs_due.pop_front()
		if is_instance_valid(due[0]):
			_show_thumb(due[0], due[1])
			left -= 1
	if _thumbs_due.is_empty():
		set_process(false)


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
	if not is_open:
		is_open = true
		_root.visible = true
		_root.modulate.a = 0.0
		create_tween().tween_property(_root, "modulate:a", 1.0, 0.15)
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		EventBus.ui_modal_changed.emit(true)
		GameState.inc_stat("keepsakes_opened")
	_set_tab(tab)


func close_panel() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	_tex_cache.clear()
	_thumbs_due.clear()
	_album_col = null  # the next visit starts at the top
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
		b.add_theme_stylebox_override("normal", UITheme.box(Color(0.2, 0.15, 0.07, 0.9) if on else UITheme.TEAL, UITheme.GOLD if on else Color(1, 1, 1, 0.08), 1, 6, 10))
		b.add_theme_color_override("font_color", UITheme.GOLD if on else UITheme.CREAM)
	_rebuild()


func _rebuild() -> void:
	var scrolled: int = _album_col.scroll_vertical if _album_col else 0
	_album_col = null
	_thumbs_due.clear()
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
	if _first:
		_focus_current.call_deferred(_first)
	if _album_col and scrolled > 0:
		_scroll_back.call_deferred(scrolled)


func _focus_current(control: Control) -> void:
	if is_instance_valid(control) and control == _first and control.is_visible_in_tree():
		control.grab_focus()


## The Album's new column has no height before the next frame, and the focus moves it: only then
## does it go back to where the player had scrolled.
func _scroll_back(to: int) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if _album_col:
		_album_col.scroll_vertical = to


# --- Shared bits -------------------------------------------------------------------------

func _col(width: float, title: String = "") -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UITheme.box(UITheme.CARD_BG, Color(1, 1, 1, 0.06), 1, 8, 12))
	pc.custom_minimum_size = Vector2(width, 0)
	if width <= 0.0:
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_child(pc)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	pc.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	sc.add_child(vb)
	if title != "":
		vb.add_child(UITheme.label(title, 12, UITheme.MUTED))
	return vb


func _btn(parent: Control, text: String, cb: Callable, h: float = 44.0) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(func() -> void:
		Audio.play("click", 1.0, -6.0)
		cb.call())
	parent.add_child(b)
	if _first == null:
		_first = b
	return b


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


func _show_thumb(b: Button, path: String) -> void:
	b.icon = _tex(path)
	if b.icon:
		b.text = ""


# --- Radio -------------------------------------------------------------------------------

func _build_radio() -> void:
	# [tunes] The CD player: Shuffle (all your CDs), or pick one to play on repeat. Locked CDs show
	# where they are found. ui/extras_cd_list.gd builds the rows.
	ExtrasCdList.build(self, _body, func(b: Button) -> void:
		if _first == null:
			_first = b, _rebuild)


# --- Album -------------------------------------------------------------------------------

func _build_album() -> void:
	var hubs: Array[int] = PhotoAlbum.districts()
	var photos: Array = PhotoAlbum.st()["photos"]
	if _album_hub < 0 and _album_photo < 0:
		if hubs.has(GameState.current_hub):
			_album_hub = GameState.current_hub
		elif not hubs.is_empty():
			_album_hub = hubs[0]
	# A photo in full size takes 8 MB (33 MB at twice the size): the last one goes when another is chosen.
	var full: String = str((photos[_album_photo] as Dictionary).get("src", "")) if _album_photo >= 0 and _album_photo < photos.size() else ""
	if full != _full_src:
		_tex_cache.erase("photo/" + _full_src)
		_full_src = full
	var left: VBoxContainer = _col(250, tr("DISTRICTS"))
	_album_col = left.get_parent() as ScrollContainer
	if hubs.is_empty():
		left.add_child(_wrap(tr("Lumi takes a picture of each base on arrival, and \"after\" pictures as it gets clean."), 13, UITheme.MUTED))
	for h: int in hubs:
		var e: Dictionary = PhotoAlbum.entry(h)
		var after: String = PhotoAlbum.latest_after(h)
		var b: Button = _btn(left, "%s\n%s" % [tr(str(e.get("name", "?"))), PhotoAlbum.milestone_name(after) if after != "" else tr("Before only")], func() -> void:
			_album_hub = h
			_album_photo = -1
			_album_kind = ""
			_rebuild(), 52)
		if h == _album_hub and _album_photo < 0:
			b.add_theme_color_override("font_color", UITheme.GOLD)
			_first = b
	left.add_child(UITheme.label(tr("PHOTOS  ·  %d") % photos.size(), 12, UITheme.MUTED))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	left.add_child(grid)
	for i: int in range(photos.size() - 1, -1, -1):  # the newest first
		var p: Dictionary = photos[i]
		var tb := Button.new()
		tb.custom_minimum_size = Vector2(108, 61)
		tb.expand_icon = true
		tb.text = tr("Photo")
		var thumb: String = str(p.get("thumb", ""))
		if grid.get_child_count() < THUMBS_AT_ONCE or _tex_cache.has("photo/" + thumb):
			_show_thumb(tb, thumb)
		else:
			_thumbs_due.append([tb, thumb])
		var idx: int = i
		tb.pressed.connect(func() -> void:
			_album_photo = idx
			_rebuild())
		grid.add_child(tb)
		if idx == _album_photo:
			_first = tb
	set_process(not _thumbs_due.is_empty())
	if photos.is_empty():
		left.add_child(_wrap(tr("Photos you take in photo mode show up here."), 13, UITheme.MUTED))
		left.add_child(_wrap(tr("Pause") + " > " + tr("Photo mode"), 14, UITheme.CREAM))
	var right: VBoxContainer = _col(0)
	if _album_photo >= 0 and _album_photo < photos.size():
		var p2: Dictionary = photos[_album_photo]
		right.add_child(UITheme.label(tr("PHOTO MODE"), 12, UITheme.MUTED))
		var tr_ := TextureRect.new()
		tr_.custom_minimum_size = VIEW_SIZE
		tr_.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr_.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr_.texture = _tex(str(p2.get("src", ""))) if _tex(str(p2.get("src", ""))) else _tex(str(p2.get("thumb", "")))
		if tr_.texture:
			right.add_child(tr_)
		else:
			tr_.free()
			right.add_child(_wrap(tr("No picture yet"), 15, UITheme.MUTED))
		right.add_child(UITheme.label(Time.get_datetime_string_from_unix_time(int(float(p2.get("unix", 0.0))), true), 13, UITheme.MUTED))
		return
	if _album_hub < 0:
		right.add_child(_wrap(tr("No pictures yet."), 15, UITheme.MUTED))
		return
	var e2: Dictionary = PhotoAlbum.entry(_album_hub)
	if _album_kind == "" or not PhotoAlbum.has_shot(_album_hub, _album_kind):
		_album_kind = PhotoAlbum.latest_after(_album_hub)
	right.add_child(UITheme.label(tr(str(e2.get("name", ""))).to_upper(), 12, UITheme.MUTED))
	_view = BeforeAfterView.new()
	_view.custom_minimum_size = VIEW_SIZE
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
		_slider.custom_minimum_size = Vector2(VIEW_SIZE.x, 24)
		_slider.value_changed.connect(func(v: float) -> void: _view.split = v)
		right.add_child(_slider)
		_first = _slider
	elif _view.before == null or _album_kind != "":
		right.add_child(_wrap(tr("This picture is missing. You can still take your own in photo mode."), 14, UITheme.MUTED))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	right.add_child(row)
	for m: String in PhotoAlbum.MILESTONES:
		var mb := Button.new()
		var has: bool = PhotoAlbum.has_shot(_album_hub, m)
		mb.text = PhotoAlbum.milestone_name(m) if has else "%s  ·  %s" % [PhotoAlbum.milestone_name(m), tr("not yet")]
		mb.disabled = not has
		mb.custom_minimum_size = Vector2(0, 36)
		mb.add_theme_color_override("font_color", UITheme.GOLD if m == _album_kind else UITheme.CREAM)
		var mm: String = m
		mb.pressed.connect(func() -> void:
			_album_kind = mm
			_rebuild())
		row.add_child(mb)
	if _album_kind == "":
		right.add_child(_wrap(tr("The \"after\" picture comes when the land round the base is half clean."), 13, UITheme.MUTED))


# --- Nursery -----------------------------------------------------------------------------

func _build_nursery() -> void:
	var left: VBoxContainer = _col(440, tr("CARETAKERS  ·  %d") % Nursery.count())
	left.add_child(_wrap(tr("Garden bonus: plants grow %d%% faster (up to %d%%).") % [int(round(Nursery.garden_bonus() * 100.0)), int(round(Nursery.BONUS_CAP * 100.0))], 14, UITheme.GREEN))
	var recs: Array = Nursery.list()
	if recs.is_empty():
		left.add_child(_wrap(tr("No one has retired yet. Old or Mk I-II robots can retire here and look after the nursery garden."), 14, UITheme.MUTED))
	for i: int in range(recs.size() - 1, -1, -1):
		var r: Dictionary = recs[i]
		var tdef: Dictionary = RobotBuilder.trait_def(str(r.get("trait", "")))
		var tier: int = int(r.get("tier", 0))
		var row: HBoxContainer = UITheme.stat_row(RobotBuilder.CREW_COLORS.get(str(Economy.robots.get(str(r.get("type", "")), {}).get("role", "clean")), UITheme.GOLD),
			"%s  ·  %s %s" % [str(r.get("name", "")), tr(str(Economy.robots.get(str(r.get("type", "")), {}).get("name", ""))), Economy.tier_name(tier)],
			tr(str(tdef.get("name", ""))))
		left.add_child(row)
	var right: VBoxContainer = _col(0, tr("RETIRE A ROBOT"))
	var fl: Fleet = world.get("fleet") as Fleet if world else null
	right.add_child(_wrap(tr("Retiring gives a few Parts back, and the robot keeps its name and personality in the nursery."), 13, UITheme.MUTED))
	if fl == null or fl.robots().is_empty():
		right.add_child(_wrap(tr("No robots at this base."), 14, UITheme.MUTED))
		return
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
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		close_panel()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_tab_next") or event.is_action_pressed("ui_tab_prev"):
		var tabs: Array[String] = open_tabs()  # [qafix] only the tabs that are there
		var i: int = maxi(tabs.find(tab), 0)
		_set_tab(tabs[(i + (1 if event.is_action_pressed("ui_tab_next") else tabs.size() - 1)) % tabs.size()])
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
		draw_rect(r, Color(0.03, 0.035, 0.04))
		var font: Font = UITheme.font()
		if before == null:
			if after != null:
				draw_texture_rect(after, r, false)
				_tag(font, after_label, Vector2(size.x - 10.0, 22.0), true)
				return
			draw_string(font, Vector2(16, size.y * 0.5), TranslationServer.translate("No picture yet"), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UITheme.MUTED)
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
			draw_circle(Vector2(w, size.y * 0.5), 6.0, Color(0.1, 0.11, 0.12, 0.9))
			_tag(font, after_label, Vector2(size.x - 10.0, 22.0), true)
		_tag(font, before_label, Vector2(10.0, 22.0), false)

	func _tag(font: Font, text: String, at: Vector2, right: bool) -> void:
		if text == "":
			return
		var tw: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var x: float = at.x - tw - 12.0 if right else at.x
		draw_rect(Rect2(x, at.y - 15.0, tw + 12.0, 20.0), Color(0, 0, 0, 0.55))
		draw_string(font, Vector2(x + 6.0, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color.WHITE)

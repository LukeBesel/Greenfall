class_name ListDetail
extends VBoxContainer
## [ui6] The workbench pattern the owner picked (a reference upgrade screen): small category tabs,
## one plain list on the left (a single line per row: icon, name, tiny level pips, a price tag;
## locked rows are "? ?" with a grey LOCKED tag) and one detail panel on the right for the selected
## row (category eyebrow, bold name, one sentence, a big icon, a short table, a REQUIRES line and
## one big action button). D-pad / stick up-down walks the list, A on a row does its action.
##
## Feed it with `provider`: Callable() -> Array[Dictionary], one dict per row:
##   id, cat (category id), icon (kind), icon_set ("ui" UIIcon | "hud" HudIcons | "research"),
##   name, desc, lv, max (pips; max 0 = none), price ({cubes/parts/seeds}),
##   state: "ready" | "short" | "locked" | "done" | "busy",
##   table: [[label, value, optional reward amounts], ...], requires: "" or text, action: button text, act: Callable() -> bool,
##   purchase_sound: optional false when the successful action supplies its own sound,
##   wearable: optional true for an owned look that needs no purchase,
##   custom: optional Callable(world) -> Control shown in the detail panel instead of the table.
##   custom_id: optional cache key for previews shared by several types of robot.
## `categories`: [[id, name], ...] in tab order. `counter`: Callable() -> String for the corner.

signal acted(id: String)

const ROW_H: float = 52.0  # [v3clear] big readable rows (owner item 41)
const GOAL := Color(1.0, 0.702, 0.259)  # [g7] amber: "your next step" (was cyan)  # [v3clear] the row the objective card asks for
const TAG_OK := Color(1.0, 0.55, 0.18)
const SEL_BG := Color(1.0, 0.55, 0.18, 0.9)
const LOCK_GREY := Color(0.5, 0.52, 0.55)

var provider: Callable
var categories: Array = []
var counter: Callable
var world: Node
var title: String = ""
## [ui7] Float the list and the detail as separate glass modules (ui/holo_frame.gd): the category
## chips go on top of the list module, the counter on the detail module's eyebrow row.
var modules: bool = false
## The workbench and the Bot Bay: the base's own totals stand under the list, and a locked thing
## still says what it does.
var bench: bool = false

var _cat: String = ""
var _sel: String = ""
var _items: Array = []
var _sig: String = ""
var _ids: Array[String] = []  # the rows as last shown, and their category
var _ids_cat: String = ""
var _cat_row: HBoxContainer
var _cat_btns: Dictionary = {}
var _counter: Label
var _list: VBoxContainer
var _list_box: VBoxContainer  # the list and what stands under it
var _rows: Dictionary = {}  # id -> Button
var _empty: Label
var _detail: VBoxContainer
var _detail_hide: Control  # [v6screens] what an empty selection hides (was _detail's third parent)
var _d_eyebrow: Label
var _name_row: Control
var _d_name: Label
var _d_desc: Label
var _d_icon_box: CenterContainer
var _d_icon_key: String = ""
var _d_pic: TextureRect  # [g7] the picture of the selected thing
var _d_table: GridContainer
var _d_gain: PanelContainer
var _d_line: HBoxContainer  # [v9d] now -> next
var _d_line_sig: String = ""
var _d_custom: Control
var _d_custom_id: String = ""
var _refund_id := ""
var _d_req: Label
var _d_btn: Button
var _d_cost: BenchKit.CostRow
var _t: float = 0.0
var _goal: String = ""  # [v3clear] id of the row the current goal needs


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	_cat_row = HBoxContainer.new()
	_cat_row.add_theme_constant_override("separation", 6)
	_cat_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_cat_row)
	_counter = Inst.text("", 13, Inst.MUTED) if modules else UITheme.label("", 14, UITheme.MUTED)
	_counter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_counter.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # [v6screens] was clipped ("RECHERCHÉ…" at UI 1.5): it wraps
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if not modules:
		add_child(top)
		top.add_child(_counter)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", HoloFrame.GAP if modules else 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(body)
	# Left: the list.
	var lp: Array = _panel()
	(lp[0] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(lp[0] as Control).size_flags_stretch_ratio = 1.0
	body.add_child(lp[0])
	if modules:
		(lp[1] as VBoxContainer).add_child(top)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0, 160 if modules else 300)
	sc.follow_focus = true
	_list_box = lp[1]
	_list_box.add_child(sc)
	_slim_bar(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	sc.add_child(_list)
	_empty = BenchKit.body(tr("Nothing here yet. Keep playing."), UITheme.MUTED, BenchKit.SMALL_SIZE)
	(lp[1] as VBoxContainer).add_child(_empty)
	# Right: the detail panel.
	var dp: Array = _panel()
	(dp[0] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(dp[0] as Control).size_flags_stretch_ratio = 0.9
	body.add_child(dp[0])
	# [v6screens] The detail scrolls when the screen is short (interface scale 1.5 at 720p), so the
	# frame never runs off the bottom (tools/ui_audit.gd).
	_detail_hide = (dp[1] as Node).get_parent().get_parent().get_parent()
	var dsc := ScrollContainer.new()
	dsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dsc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dsc.follow_focus = true
	(dp[1] as VBoxContainer).add_child(dsc)
	_slim_bar(dsc)
	PadScroll.on(dsc)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 8)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dsc.add_child(_detail)
	_d_eyebrow = BenchKit.caps("", Inst.MUTED)
	if modules:
		var er := HBoxContainer.new()
		er.add_theme_constant_override("separation", 10)
		_detail.add_child(er)
		er.add_child(_d_eyebrow)
		# [g7] The counter ("2 ROBOTS · ROOM FOR 3 AT THIS BASE") has its own line under the
		# eyebrow, left-aligned: beside it, the longer wording ran into "BUILD" and the pane's edge.
		_counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_detail.add_child(_counter)
	else:
		_detail.add_child(_d_eyebrow)
	var nr := HBoxContainer.new()
	_name_row = nr
	nr.add_theme_constant_override("separation", 12)
	_detail.add_child(nr)
	var nv := VBoxContainer.new()
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nr.add_child(nv)
	# The name is plain text (a filled bar behind it read as a button). The holder stays: the Locker
	# puts its previous / next arrows in it.
	_d_name = Inst.text("", 26, Color.WHITE, Inst.strong())
	_d_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_d_name.custom_minimum_size.x = 120
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	plate.add_child(_d_name)
	nv.add_child(plate)
	_d_desc = BenchKit.body("", UITheme.MUTED, BenchKit.SMALL_SIZE + 1)
	_d_desc.add_theme_constant_override("shadow_outline_size", 0)
	nv.add_child(_d_desc)
	_d_icon_box = CenterContainer.new()
	_d_icon_box.custom_minimum_size = Vector2(56, 56) if modules else Vector2(72, 72)
	nr.add_child(_d_icon_box)
	_d_table = GridContainer.new()
	_d_table.columns = 2
	_d_table.add_theme_constant_override("h_separation", 18)
	_d_table.add_theme_constant_override("v_separation", 4)
	_detail.add_child(_d_table)
	_d_req = UITheme.label("", BenchKit.SMALL_SIZE, UITheme.MUTED)
	_d_req.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_d_req.custom_minimum_size.x = 120
	_detail.add_child(_d_req)
	_detail.add_child(BenchKit.spacer(0, true))
	_d_cost = BenchKit.CostRow.new(26, 22)
	_d_cost.alignment = BoxContainer.ALIGNMENT_CENTER
	_detail.add_child(_d_cost)
	_d_btn = BenchKit.big_button("")
	if modules:  # [ui7] a little more compact inside the floating frame
		_d_btn.custom_minimum_size.y = 50
		_detail.add_theme_constant_override("separation", 8)
		_d_table.add_theme_constant_override("v_separation", 2)
	_d_btn.pressed.connect(func() -> void: _do(_sel))
	_d_btn.set_meta("primary_action", true)  # [v9d] tools/ui_audit.gd: never cut, scrolling or not
	# [v9d] The price and the button sit under the scrolling info, always fully on screen.
	var foot := VBoxContainer.new()
	foot.add_theme_constant_override("separation", 4)
	(dp[1] as VBoxContainer).add_child(foot)
	_detail.remove_child(_d_cost)
	foot.add_child(_d_cost)
	# [g7] Why the button is grey ("Need 2 more cubes.") stands right above the button, centred,
	# not up under the description.
	_detail.remove_child(_d_req)
	_d_req.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_child(_d_req)
	foot.add_child(_d_btn)
	_d_line = HBoxContainer.new()  # [v9d] ONE "now -> next" line with a picture
	_d_line.add_theme_constant_override("separation", 12)
	_d_gain = PanelContainer.new()
	_d_gain.add_theme_stylebox_override("panel", UITheme.row_box())
	_d_gain.add_child(_d_line)
	_detail.add_child(_d_gain)
	_detail.move_child(_d_gain, _d_table.get_index())
	refresh(true)


## A quiet scroll bar in the panel's colours.
static func _slim_bar(sc: ScrollContainer) -> void:
	var bar := sc.get_v_scroll_bar()
	bar.custom_minimum_size.x = 12
	var track := Inst.box(Color(Inst.ICE, 0.07), Color.TRANSPARENT, 0, 0)
	track.content_margin_left = 6  # what the rows make room for
	track.content_margin_right = 6
	track.expand_margin_left = -6  # the bar is 6 px wide, with a gap to the rows
	bar.add_theme_stylebox_override("scroll", track)
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var grip := Inst.box(Color(Inst.ICE, 0.35 if state == "grabber" else 0.65), Color.TRANSPARENT, 0, 0)
		grip.expand_margin_left = -6
		bar.add_theme_stylebox_override(state, grip)


## A dark panel with an orange hazard edge on top: [PanelContainer, VBoxContainer body].
func _panel() -> Array:
	if modules:  # [ui7] a floating glass module, no hazard edge
		var m: PanelContainer = HoloFrame.module(12)
		var mv := VBoxContainer.new()
		mv.add_theme_constant_override("separation", 8)
		m.add_child(mv)
		return [m, mv]
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", BenchKit.holo(Color(BenchKit.HOLO, 0.25), Color(0.02, 0.035, 0.045, 0.85), 0.3, 8, 0))
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 0)
	pc.add_child(outer)
	outer.add_child(_HazardEdge.new())  # drawn, not UITheme.hazard_strip's static texture (a static Resource crashed the quit)
	var mc := MarginContainer.new()
	mc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		mc.add_theme_constant_override(side, 12)
	outer.add_child(mc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	mc.add_child(vb)
	return [pc, vb]


func first_button() -> Button:
	var b: Button = _rows.get(_sel)
	if b:
		return b
	return _list.get_child(0) as Button if _list.get_child_count() > 0 else _d_btn


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return  # the workbench is closed: nothing to refresh
	_t += delta
	if _t >= 0.25:
		_t = 0.0
		refresh()


func _cat_items() -> Array:
	return _items.filter(func(it: Dictionary) -> bool: return str(it.get("cat", "")) == _cat)


func refresh(force: bool = false) -> void:
	_items = provider.call() if provider.is_valid() else []
	_goal = goal_row_id(world)
	# Categories: only the ones with rows (keep the current one).
	var cats_here: Array[String] = []
	for c: Array in categories:
		if _items.any(func(it: Dictionary) -> bool: return str(it.get("cat", "")) == str(c[0])):
			cats_here.append(str(c[0]))
	if _cat == "" or not (_cat in cats_here):
		_cat = cats_here[0] if not cats_here.is_empty() else ""
	var csig: String = ",".join(cats_here) + "|" + _cat
	if force or csig != str(get_meta("csig", "")):
		set_meta("csig", csig)
		_rebuild_cats(cats_here)
	var rows: Array = _cat_items()
	var ids: Array[String] = []
	for it: Dictionary in rows:
		ids.append(str(it["id"]))
	if _sel == "" or not (_sel in ids):
		# The chosen row is gone (bought once): the row that took its place, else the one above it.
		var at: int = maxi(0, _ids.find(_sel)) if _ids_cat == _cat else 0
		_sel = ids[mini(at, ids.size() - 1)] if not ids.is_empty() else ""
	_ids = ids
	_ids_cat = _cat
	var sig: String = _cat + "|" + ",".join(ids)
	if force or sig != _sig:
		_sig = sig
		_rebuild_rows(rows)
	for it: Dictionary in rows:
		_style_row(_rows.get(str(it["id"])), it)
	if bench:
		_line_up_tags()
	_empty.visible = rows.is_empty()
	_show_detail(_find(_sel))


## One width for every price in the list, so the levels beside them stand in one column.
func _line_up_tags() -> void:
	var w: float = TAG_W
	for b: Button in _rows.values():
		var parts: Array = b.get_meta("parts")
		w = maxf(w, ceilf((parts[4] as Control).get_combined_minimum_size().x + 12.0))
	for b: Button in _rows.values():
		var tag: Control = (b.get_meta("parts") as Array)[3]
		if tag.custom_minimum_size.x != w:
			tag.custom_minimum_size.x = w


func _find(id: String) -> Dictionary:
	for it: Dictionary in _items:
		if str(it["id"]) == id:
			return it
	return {}


func _rebuild_cats(cats_here: Array[String]) -> void:
	for c: Node in _cat_row.get_children():
		_cat_row.remove_child(c)
		c.queue_free()
	_cat_btns.clear()
	if cats_here.size() <= 1 and title == "":
		return
	for c: Array in categories:
		var cid: String = str(c[0])
		if not (cid in cats_here):
			continue
		var b := Button.new()
		b.text = tr(str(c[1]))
		b.custom_minimum_size = Vector2(0, 38)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size", 16)
		b.focus_mode = Control.FOCUS_NONE  # LB / RB style: the list keeps the focus
		var on: bool = cid == _cat
		Inst.tab(b, on)
		b.pressed.connect(func() -> void: set_category(cid))
		_cat_row.add_child(b)
		_cat_btns[cid] = b


## Switch category (also the shoulder buttons through the screen's next_category()).
func set_category(cid: String) -> void:
	if cid == _cat:
		return
	_cat = cid
	_sel = ""
	Audio.play("click", 1.15, -9.0)
	refresh(true)
	_focus_current.call_deferred()


## The next tab or a refresh can detach all of today's rows before layout.
## Resolve focus on the live selection, and never focus a page that closed.
func _focus_current() -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	var b := first_button()
	if is_instance_valid(b) and b.is_visible_in_tree() and not b.disabled and b.focus_mode != Control.FOCUS_NONE:
		b.grab_focus()


## [v1guide] Shows row `id` (its category, selected). False when it isn't listed.
func select_id(id: String) -> bool:
	var it: Dictionary = {} if _items.is_empty() else _find(id)
	if it.is_empty():  # [v9b] the rows may be old (read while a load was still building the yard): read them again
		_items = provider.call() if provider.is_valid() else []
		it = _find(id)
	if it.is_empty():
		return false
	_cat = str(it.get("cat", ""))
	_sel = id
	if is_inside_tree():
		refresh(true)
	return true


## The page as it is first seen: the first row chosen and in view.
func to_top() -> void:
	_sel = ""
	(_list.get_parent() as ScrollContainer).scroll_vertical = 0


func next_category(step: int) -> bool:
	var ids: Array = _cat_btns.keys()
	if ids.size() <= 1:
		return false
	var i: int = maxi(0, ids.find(_cat))
	set_category(str(ids[wrapi(i + step, 0, ids.size())]))
	return true


func _rebuild_rows(rows: Array) -> void:
	var had_focus: bool = false
	var fo: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if fo and _list.is_ancestor_of(fo):
		had_focus = true
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_rows.clear()
	for it: Dictionary in rows:
		var id: String = str(it["id"])
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, ROW_H)
		b.focus_mode = Control.FOCUS_ALL
		b.focus_entered.connect(func() -> void: _select(id))
		b.resized.connect(func() -> void:  # [g7] a locked row's reason is fitted to the row's width
			var row_it: Dictionary = _find(id)
			if not row_it.is_empty() and str(row_it.get("state", "")) == "locked" and b.has_meta("parts"):
				_style_row(b, row_it))
		b.gui_input.connect(func(ev: InputEvent) -> void:
			# Left / right on the list flips the category (the shoulders still change tabs).
			var right: bool = MenuNav.pressed(ev, &"ui_right")
			if right or MenuNav.pressed(ev, &"ui_left"):
				if next_category(1 if right else -1):
					b.accept_event())
		# [v1guide] Owner (2026-11-08 #25): a click on a row only shows its details; only the price
		# tag (or the detail panel's buy button) buys. A on a pad / Enter still acts on the row.
		b.button_down.connect(func() -> void:
			b.set_meta("mouse", Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)))
		b.pressed.connect(func() -> void:
			if bool(b.get_meta("mouse", false)):
				b.set_meta("mouse", false)
				_select(id)
			elif _sel != id:
				_select(id)
			else:
				_do(id))
		var hb := HBoxContainer.new()
		hb.set_anchors_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 10
		hb.offset_right = -8
		# On small displays two prices and the level meter can leave less
		# than 70 px for the rocket's name. Tighten only the three gaps,
		# keeping the price target, meter and minimum type size intact.
		hb.resized.connect(_space_row.bind(hb))
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(hb)
		var icon_box := CenterContainer.new()
		icon_box.custom_minimum_size = Vector2(ICON_PX + 4.0, ICON_PX)
		icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(icon_box)
		var nm: Label = Inst.text("", NAME_PX, UITheme.CREAM, UITheme.face("medium"))
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.resized.connect(_fit_name.bind(nm))  # [v6screens] long names step the font down before they cut
		var words := VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.add_theme_constant_override("separation", -2)
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(words)
		words.add_child(nm)
		var grow := _grow_row.bind(b, words)
		words.minimum_size_changed.connect(grow)
		words.resized.connect(grow)
		var pips := BenchKit.Pips.new(3, false, TAG_OK)
		pips.pip = 7.0
		hb.add_child(pips)
		var tag := PanelContainer.new()
		tag.custom_minimum_size = Vector2(TAG_W, 32)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_STOP  # [v1guide] the price square is the buy button
		tag.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tag.tooltip_text = tr("Buy")  # [focus] the full tip (action, name, price or what is missing) is set in _style_row
		tag.gui_input.connect(func(ev: InputEvent) -> void:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if not mb or mb.button_index != MOUSE_BUTTON_LEFT:
				return
			tag.accept_event()
			# Godot captures the release even when a trackpad drag ends
			# outside this tag. Leaving it cancels the purchase.
			var inside := Rect2(Vector2.ZERO, tag.size).has_point(mb.position)
			if mb.pressed:
				tag.set_meta("armed", inside)
				return
			var armed := bool(tag.get_meta("armed", false))
			tag.set_meta("armed", false)
			if not armed or not inside:
				return
			_select(id)
			# Inspecting a paid timer must never cancel the queue.
			# The action button and controller still act on the selection.
			if not _find(id).has("refund_tip"):
				_do(id))
		hb.add_child(tag)
		var tl := HBoxContainer.new()
		tl.alignment = BoxContainer.ALIGNMENT_CENTER
		tl.add_theme_constant_override("separation", 3)
		tag.add_child(tl)
		b.set_meta("parts", [icon_box, nm, pips, tag, tl])
		b.set_meta("icon_key", "")
		_list.add_child(b)
		_rows[id] = b
	# Explicit up / down links (A on a row acts; the detail button is a mouse target). No wrap: up
	# on the first row goes on to the screen's Close button and tabs above the list.
	var bl: Array = _list.get_children()
	for i: int in bl.size():
		var b: Button = bl[i]
		if i > 0:
			b.focus_neighbor_top = b.get_path_to(bl[i - 1])
		if i < bl.size() - 1:
			b.focus_neighbor_bottom = b.get_path_to(bl[i + 1])
		b.focus_neighbor_left = b.get_path()
		b.focus_neighbor_right = b.get_path()
	# A passive report below the buttons shares the list's scroll area.
	if not rows.is_empty() and rows[0].get("footer") is Callable:
		_list.add_child(rows[0].footer.call())
	_d_btn.focus_mode = Control.FOCUS_NONE  # A on a row acts; the big button is for the mouse
	if had_focus:
		_focus_current.call_deferred()


static func _icon(kind: String, set_: String, px: float, col: Color) -> Control:
	match set_:
		"picture":
			var pic := TextureRect.new()
			pic.texture = ItemPicture.texture(kind)
			pic.custom_minimum_size = Vector2(px, px)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED  # the picture's empty sides are cut
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if col == Inst.DIM:  # locked
				pic.modulate = Color(0.6, 0.6, 0.6)
			return pic
		"step":
			var sg := _StepGlyph.new(kind)
			sg.col = col
			sg.custom_minimum_size = Vector2(px, px)
			return sg
		"ui":
			return UIIcon.new(kind, px, col)
		"research":
			var g := _ResearchGlyph.new()
			g.kind = kind
			g.col = col
			g.custom_minimum_size = Vector2(px, px)
			return g
	var hg := BenchKit.Glyph.new(kind, px, col)
	return hg


## A thin orange / dark diagonal hazard edge along the top of a panel.
class _HazardEdge extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(0, 5)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(0, 0, size.x, 1.0), Inst.LINE)  # [g7] a hairline (it was a hazard strip)


## A picture from the goal card (ui/step_icons.gd), in the same ring as the other icons.
class _StepGlyph extends BenchKit.Glyph:
	func _draw() -> void:
		var r: float = minf(size.x, size.y) * 0.5
		draw_circle(size * 0.5, r, Color(col, 0.08))
		draw_arc(size * 0.5, r - 1.0, 0.0, TAU, 40, Color(col, 0.35), 1.2, true)
		StepIcons.draw(self, kind, size * 0.5, r * 0.62, col, w)


class _ResearchGlyph extends Control:
	var kind: String = ""
	var col: Color = Color.WHITE

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		ResearchIcons.draw(self, kind, size * 0.5, minf(size.x, size.y) * 0.42, col, 1.6)


func _style_row(b: Button, it: Dictionary) -> void:
	if b == null:
		return
	var parts: Array = b.get_meta("parts")
	var icon_box: CenterContainer = parts[0]
	var nm: Label = parts[1]
	var pips: BenchKit.Pips = parts[2]
	var tag: PanelContainer = parts[3]
	var tl: HBoxContainer = parts[4]
	var st: String = str(it.get("state", "ready"))
	var locked: bool = st == "locked"
	var on: bool = str(it["id"]) == _sel
	var factory: bool = it.get("cat", "") == "fabricator"
	var ikey: String = "%s|%s|%s|%s" % [it.get("icon", ""), it.get("icon_set", "hud"), str(locked), str(on)]
	if str(b.get_meta("icon_key")) != ikey:
		b.set_meta("icon_key", ikey)
		for c: Node in icon_box.get_children():
			icon_box.remove_child(c)
			c.queue_free()
		# A locked row keeps its own icon, dimmed, so every name starts on the same line.
		var ic: Control = _icon(str(it.get("icon", "cube")), str(it.get("icon_set", "hud")), ICON_PX + (4.0 if it.get("icon_set", "") == "picture" else 0.0), Inst.DIM if locked else (ObjectiveCard.ICE if factory and not on else Inst.row_ink(on)))
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_box.add_child(ic)
	# [v3clear] Locked rows keep their name (the detail says what unlocks them); the goal's row is cyan;
	# rows you can't pay yet are dimmer than the ones you can.
	var goal: bool = str(it["id"]) == _goal and not locked and st != "done"
	nm.text = ("▸ " if goal else "") + str(it.get("name", ""))
	_fit_name(nm)  # [v6screens]
	nm.add_theme_color_override("font_color", Inst.row_ink(true) if on else (Color(Inst.MUTED, 0.85) if locked else (UITheme.CREAM if st == "ready" or goal or (factory and st == "busy" and it.has("custom")) else Inst.MUTED)))
	var mx: int = int(it.get("max", 0))
	pips.visible = mx > (1 if bench else 0) and not locked  # [g7] every upgrade row shows its level the same way (it was dots, on short ladders only)
	if not pips.meter:
		pips.meter = true
		pips.custom_minimum_size.x = 0.0  # set_counts sizes it again
	if pips.visible:
		pips.col = Inst.row_ink(on)
		pips.set_counts(int(it.get("lv", 0)), mx)
		pips.queue_redraw()
	# Price tag: orange when you can pay, dim red when short, grey LOCKED / DONE.
	var tsig: String = "%s|%s|%s|%s|%d" % [st, JSON.stringify(it.get("price", {})), str(on), lock_text(it) if locked else "", int(b.size.x / 16.0) if locked else 0]  # a locked row's reason depends on the row's width
	tsig += "|" + str(it.get("tag", ""))  # WORN can change while the price stays the same
	if str(tag.get_meta("sig", "")) != tsig:
		tag.set_meta("sig", tsig)
		for c: Node in tl.get_children():
			tl.remove_child(c)
			c.queue_free()
		var sub_text: String = ""
		var tg: Dictionary = Inst.tag(st, on)
		var bg: Color = tg["bg"]
		var fg: Color = tg["fg"]
		match st:
			"locked":
				# [g7] The row itself says what unlocks it (it said LOCKED and nothing else).
				# A lock in the price's place; the reason goes under the name, so the tags line up. A
				# short count (the Locker's "3 / 10") fits beside the lock.
				tl.add_child(_LockMark.new())
				var why: String = lock_text(it)
				var wl: Label = _tag_label(why, Inst.MUTED)
				if why != "" and wl.get_theme_font("font").get_string_size(why, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x <= TAG_W - 36.0:
					tl.add_child(wl)
				else:
					wl.free()
					sub_text = why
			"done":
				tl.add_child(_tag_label(tr("DONE"), fg))
			"busy":
				tl.add_child(_tag_label(str(it.get("tag", tr("ACTIVE"))), fg))
			_:
				var price: Dictionary = Currencies.fold(it.get("price", {}))
				if str(it.get("tag", "")) != "" and price.is_empty():  # [ui7] WORN / OWNED style tags
					fg = Inst.CREAM
					tl.add_child(_tag_label(str(it["tag"]), fg))
					price = {"_": 1.0}
				var shown: int = 0
				for cid: String in Currencies.IDS:
					var v: float = float(price.get(cid, 0.0))
					if v <= 0.0 or shown >= 2:
						continue
					shown += 1
					var ic := CurrencyIcon.new(cid, 17.0)
					tl.add_child(ic)
					tl.add_child(_tag_label(Settings.fmt(BigNum.from_float(Currencies.display_price(v))), fg))
				if shown == 0 and not price.has("_"):
					tl.add_child(_tag_label(tr("FREE"), fg))
		tag.add_theme_stylebox_override("panel", Inst.box(bg, Color(0, 0, 0, 0), 0, 4))
		_set_sub(b, sub_text)
	# [g7] Row: the selected one carries the amber bar (and is a light plate in the hardware
	# variant); the goal's row carries the bar too. Affordable rows are bright, the rest muted.
	var rs: Dictionary = Inst.row(on, goal)
	b.add_theme_stylebox_override("normal", rs["normal"])
	b.add_theme_stylebox_override("hover", rs["hover"])
	b.add_theme_stylebox_override("pressed", rs["hover"])
	b.add_theme_stylebox_override("focus", FocusRing.empty_box())  # [focus] the FocusRing marks the focused row
	b.set_meta("own_focus_ring", true)
	var tip: String = tag_tip(it)  # [focus] the price square is the mouse's buy button: say what it does
	if tag.tooltip_text != tip:
		tag.tooltip_text = tip


## A locked row's reason: small, under the name. A long one takes more lines and the row grows with it.
func _set_sub(b: Button, text: String) -> void:
	var sub: Label = b.get_meta("sub") as Label if b.has_meta("sub") else null
	if text == "":
		if sub:
			sub.visible = false
		return
	if sub == null:
		sub = Inst.text("", 13, Inst.MUTED)
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sub.add_theme_constant_override("line_spacing", 0)
		((b.get_meta("parts") as Array)[1] as Label).get_parent().add_child(sub)
		b.set_meta("sub", sub)
	sub.text = text
	sub.visible = true


## A name or a reason on several lines: a taller row. The chosen row stays in view while the rows
## find their heights (the Bot Bay opened scrolled down to its last robot).
func _grow_row(b: Button, words: Control) -> void:
	if words.size.x < 40.0:
		return  # not laid out yet: one letter to a line
	var h: float = maxf(ROW_H, words.get_combined_minimum_size().y + 10.0)
	if is_equal_approx(b.custom_minimum_size.y, h):
		return
	b.custom_minimum_size.y = h
	if not _showing_row:
		_showing_row = true
		_show_row.call_deferred()


var _showing_row: bool = false


func _show_row() -> void:
	if is_inside_tree():  # once the rows are laid out again; a closed screen drops the call
		get_tree().process_frame.connect(_keep_row_in_view, CONNECT_ONE_SHOT)
	else:
		_showing_row = false


func _keep_row_in_view() -> void:
	_showing_row = false
	var b: Button = _rows.get(_sel) as Button
	if is_instance_valid(b) and b.is_visible_in_tree():
		(_list.get_parent() as ScrollContainer).ensure_control_visible(b)


## A padlock where the price would be.
class _LockMark extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(18, 20)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		HoloFrame.draw_lock(self, size * 0.5)


## What opens a locked row, readable on its own.
static func lock_text(it: Dictionary) -> String:
	var req := str(it.get("requires", ""))
	return TranslationServer.translate("Needs research: %s") % req if it.get("requires_research", false) else req


func _tag_label(t: String, col: Color) -> Label:
	return Inst.text(t, 15, col, UITheme.face("semibold"))


func _select(id: String) -> void:
	if id == _sel:
		return
	_sel = id
	Audio.play("click", 1.4, -14.0)
	for it: Dictionary in _cat_items():
		_style_row(_rows.get(str(it["id"])), it)
	_show_detail(_find(id))


## [v9b] A double click on a price tag acted twice: on a research row the second click hit the
## row's new action, "Cancel (refund)", so the project started and stopped at once. A second act
## on the same row this soon is the same click.
const REACT_MS: int = 450
var _did_id: String = ""
var _did_at: int = -1  # where that row stood in the list
var _did_ms: int = -100000


func _do(id: String) -> void:
	var it: Dictionary = _find(id)
	if it.is_empty() or it.get("read_only", false):
		return
	# Something bought once leaves the list at once and the next row takes its place: the second half of a
	# double press is meant for the row that is gone, not for that one. The same goes for a row that moved:
	# buying the base's level put the Locker under the pointer.
	if Time.get_ticks_msec() - _did_ms < REACT_MS and (id == _did_id or _find(_did_id).is_empty() or _ids.find(_did_id) != _did_at):
		return
	_did_id = id
	_did_at = _ids.find(id)
	_did_ms = Time.get_ticks_msec()
	# Interactive details can take focus without purchasing anything.
	if id == _sel and _d_custom and _d_custom.has_method("focus_controls"):
		_d_custom.call("focus_controls", _rows[id])
		return
	var act: Variant = it.get("act")
	if str(it.get("state", "")) != "ready" or not (act is Callable) or not (act as Callable).is_valid():
		Audio.play("buzz", 1.2, -10.0)
		var why: String = str(it.get("reason", ""))  # [v9d] say why
		if why == "" and it.get("state") == "locked":
			why = str(it.get("requires", ""))  # what opens it: with the price in hand the line blamed the money
		if why == "" and str(it.get("state", "")) in ["done", "busy"]:
			return  # nothing for sale here: no word about money
		# A sale can change the wallet before a queued shortage reaches
		# the field. Keep the feedback beside the live quote instead.
		if id == _sel and it.get("state") == "short" and why.is_empty() and str(it.get("requires", "")).is_empty():
			refresh()
			if _sel == id and _d_req.is_visible_in_tree() and not Settings.reduced_motion:
				_d_req.modulate = Color(1.6, 1.4, 1.1)
				_d_req.create_tween().set_ignore_time_scale(true).tween_property(_d_req, "modulate", Color.WHITE, 0.35)
			return
		Refuse.say(why if why != "" else (ListDetail.short_text(it.get("price", {})) if it.get("price") is Dictionary else ""))
		return
	if bool((act as Callable).call()):
		if it.get("setting", false):
			Audio.play("click", 1.15, -9.0)
		elif bool(it.get("purchase_sound", true)):
			Audio.play("buy", 1.0, -3.0)
			Audio.play("confirm", 1.05, -7.0)
		acted.emit(id)
	else:
		Audio.play("buzz", 1.2, -8.0)
		Refuse.say("")  # [v9d] say why
	refresh()
	_flash_row(id)  # [v3clear] the bought row lights up (the HUD is hidden behind the bench)


## [v3clear] A short soft light on a row and the detail's name: "that worked".
func _flash_row(id: String) -> void:
	var b: Control = _rows.get(id) as Control
	for c: Control in [b, _d_name]:
		if c == null or not c.is_inside_tree():
			continue
		c.modulate = Color(1.3, 1.3, 1.2)
		c.create_tween().set_ignore_time_scale(true).tween_property(c, "modulate", Color.WHITE, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## [g7] The picture takes exactly what the pane has left once the name, the sentence, the stat
## line and the counter are laid out, so nothing under it is ever cut or scrolled away; under
## 56 px it gives way to the small drawn icon. Measured from the real layout (it was a guess of
## 120 px, and "12 -> 17" was cut through at scale 1). Runs again whenever the pane refreshes.
var _d_pic_want: Texture2D
var _d_pic_locked: bool = false


func _fit_picture() -> void:
	var scroll: Control = _detail.get_parent() as Control
	if scroll == null:
		return
	if _d_pic != null:
		_d_pic.visible = false
		_d_pic.custom_minimum_size.y = 0.0
	_d_icon_box.visible = not _tight()  # the row beside it shows the same icon
	if _d_pic == null or _d_pic_want == null:
		return
	var rest: float = _detail.get_combined_minimum_size().y  # everything but the picture, icon shown
	var room: float = scroll.size.y - rest - float(_detail.get_theme_constant("separation")) - 4.0
	if room < 56.0:
		return
	_d_icon_box.visible = false
	_d_pic.texture = _d_pic_want
	_d_pic.modulate = Color(0.55, 0.55, 0.55) if _d_pic_locked else Color.WHITE
	_d_pic.custom_minimum_size = Vector2(0, minf(room, 260.0))
	_d_pic.visible = true


## A short screen (interface scale 1.5 at 720p).
func _tight() -> bool:
	return bench and size.y > 1.0 and size.y < 400.0


## True when the detail pane shows everything without scrolling (tools/ui_audit_run.gd: with a
## picture up, nothing under it may be cut).
func detail_fits() -> bool:
	var scroll: Control = _detail.get_parent() as Control
	return scroll == null or _detail.get_combined_minimum_size().y <= scroll.size.y + 1.0


func picture_shown() -> bool:
	return _d_pic != null and _d_pic.visible


static func _space_row(row: HBoxContainer) -> void:
	var gap := clampi(4 + int((row.size.x - 320.0) / 6.0), 4, 10)
	if row.get_theme_constant("separation") != gap:
		row.add_theme_constant_override("separation", gap)


## [v6screens] A row name that does not fit its width steps down from 18 px to 13 px before the
## ellipsis cuts it (long names in German, French and Portuguese on a narrow screen).
const ICON_PX: float = 34.0
const TAG_W: float = 92.0
const NAME_PX: int = 18
const NAME_MIN_PX: int = 13


static func _fit_name(nm: Label) -> void:
	if nm.size.x <= 1.0:
		return
	var font: Font = nm.get_theme_font("font")
	var px: int = NAME_PX
	while px > NAME_MIN_PX and font.get_string_size(nm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > nm.size.x:
		px -= 1
	# Still too long at the smallest size: two lines, never a cut name.
	var wrap: bool = font.get_string_size(nm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > nm.size.x
	if wrap != (nm.autowrap_mode != TextServer.AUTOWRAP_OFF):
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
		nm.clip_text = not wrap
		nm.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING if wrap else TextServer.OVERRUN_TRIM_ELLIPSIS
	if nm.get_theme_font_size("font_size") != px:
		nm.add_theme_font_size_override("font_size", px)


func _show_detail(it: Dictionary) -> void:
	# A planet-wide machine has its own counter instead of this yard's staffing.
	_counter.text = str(it.counter) if it.has("counter") else (str(counter.call()) if counter.is_valid() else "")
	# The selected paid project already has a timer or queue number.
	# Give refunds and dependent projects priority over the lab totals.
	var preview := it.has("refund_tip")
	_counter.visible = _counter.text != "" and not (modules and preview)
	if bench:
		_place_counter(not it.has("counter"))
	_d_eyebrow.visible = not preview
	if preview and _refund_id != it.id:
		(_detail.get_parent() as ScrollContainer).scroll_vertical = 0
	_refund_id = it.id if preview else ""
	_detail_hide.visible = not it.is_empty()
	if it.is_empty():
		return
	var st: String = str(it.get("state", "ready"))
	var locked: bool = st == "locked"
	var cat_name: String = ""
	for c: Array in categories:
		if str(c[0]) == str(it.get("cat", "")):
			cat_name = tr(str(c[1]))
	_d_eyebrow.text = cat_name.to_upper()
	_d_name.text = str(it.get("name", ""))  # [v3clear] locked items keep their name
	_d_desc.text = "" if locked and not bench else str(it.get("desc", ""))
	_d_desc.visible = _d_desc.text != ""
	_d_desc.add_theme_color_override("font_color", it.get("desc_color", UITheme.MUTED))
	var ikey: String = "%s|%s|%s" % [it.get("icon", ""), it.get("icon_set", "hud"), str(locked)]
	if ikey != _d_icon_key:
		_d_icon_key = ikey
		for c: Node in _d_icon_box.get_children():
			_d_icon_box.remove_child(c)
			c.queue_free()
		_d_icon_box.add_child(_icon("lock" if locked else str(it.get("icon", "cube")), "hud" if locked else str(it.get("icon_set", "hud")), 64.0, LOCK_GREY if locked else BenchKit.HOLO))
	# [g7] The picture of the thing itself (ui/item_picture.gd), above its name; the small drawn
	# icon stays for rows that have none.
	var pic: Texture2D = ItemPicture.for_row(it) if modules else null
	if _d_pic == null and pic != null:
		_d_pic = TextureRect.new()
		_d_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_d_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_d_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_detail.add_child(_d_pic)
		_detail.move_child(_d_pic, _name_row.get_index() + 1)
	_d_pic_want = pic
	_d_pic_locked = locked
	_fit_picture.call_deferred()  # after the rest of the pane is filled in below
	# A custom detail body (e.g. the launch pad) replaces the table.
	var cf: Variant = it.get("custom")
	var cid: String = str(it.get("custom_id", it["id"])) if cf is Callable else ""
	if cid != _d_custom_id:
		_d_custom_id = cid
		if _d_custom and is_instance_valid(_d_custom):
			_detail.remove_child(_d_custom)
			_d_custom.queue_free()
		_d_custom = null
		if cf is Callable:
			_d_custom = (cf as Callable).call(world) as Control
			if _d_custom:
				# A direct switch between the mix and Build next shares this
				# scroll area. Show the paid order first on entry, never on a tick.
				if _d_custom is FabricatorPanel or _d_custom is FabricatorPanel.Priority:
					(_detail.get_parent() as ScrollContainer).scroll_vertical = 0
				_detail.add_child(_d_custom)
				_detail.move_child(_d_custom, _d_table.get_index() + 1)
				if _d_custom.has_signal("refresh_requested"):
					_d_custom.connect("refresh_requested", refresh)
	elif _d_custom is StationsPanel:
		(_d_custom as StationsPanel).refresh(_rows.get(_sel))
	elif _d_custom is FabricatorPanel.Priority:
		(_d_custom as FabricatorPanel.Priority).refresh(_rows.get(_sel))
	elif _d_custom is FabricatorPanel:
		# Refresh the open controls with their badge and next order.
		# Preserve the focused button when a sale changes the line.
		(_d_custom as FabricatorPanel).refresh(_rows.get(_sel))
	elif _d_custom is RocketsPanel:
		(_d_custom as RocketsPanel).refresh_if_changed()
	var rows_in: Array = it.get("table", [])
	var squeezed: Array = squeeze_table(rows_in)  # [v9d] level to the eyebrow, cost to the chips, now/next to one line
	var level: String = str(squeezed[0])
	if level != "" and not (bench and level.ends_with("/ 1")):  # one purchase has no levels to count
		if level.left(1).is_valid_int():  # "3 / 25" alone does not say what it counts
			level = tr("Level").to_upper() + " " + level
		_d_eyebrow.text = "%s  ·  %s" % [cat_name.to_upper(), level]
	if it.has("gain") and str(squeezed[1]) != "":
		squeezed[1] = it.gain[0]
		squeezed[2] = it.gain[1] if str(squeezed[2]) != "" else ""
	var opens_at: String = lock_text(it) if locked and bench else ""
	if opens_at != "":
		_set_line(opens_at, "", tr("Locked"))
	else:
		_set_line(str(squeezed[1]), str(squeezed[2]))
	_d_gain.visible = opens_at != "" or not locked and (str(squeezed[1]) != "" or str(squeezed[2]) != "")
	it = it.duplicate()
	it["table"] = squeezed[3]
	var tsig: String = JSON.stringify(it.get("table", []))
	if str(_d_table.get_meta("sig", "")) != tsig:
		_d_table.set_meta("sig", tsig)
		for c: Node in _d_table.get_children():
			_d_table.remove_child(c)
			c.queue_free()
		for row: Variant in it.get("table", []):
			if not (row is Array) or (row as Array).size() < 2:
				continue
			var k: Label = UITheme.label(str(row[0]), 15, UITheme.MUTED)
			k.add_theme_constant_override("outline_size", 0)
			_d_table.add_child(k)
			var is_cost: bool = row.size() == 4 and row[3] == "cost"
			if (is_cost or row.size() == 3) and row[2] is Dictionary:
				var amounts := Currencies.fold(row[2])
				var reward := HBoxContainer.new()
				reward.accessibility_name = str(row[1])
				reward.tooltip_text = str(row[1])
				reward.add_theme_constant_override("separation", 6)
				for id: String in Currencies.IDS:
					var n := roundi(float(amounts.get(id, 0)))
					if n > 0:
						reward.add_child(CurrencyIcon.new(id, 18.0))
						var prefix := "" if is_cost else "+"
						var gain := UITheme.label(prefix + Currencies.exact_text(n), 17, Color.WHITE if is_cost else BenchKit.OK)
						gain.add_theme_constant_override("outline_size", 0)
						reward.add_child(gain)
				_d_table.add_child(reward)
				continue
			var v: Label = UITheme.label(str(row[1]), 17, Color.WHITE)
			v.add_theme_constant_override("outline_size", 0)
			v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.custom_minimum_size.x = 120
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_d_table.add_child(v)
	_d_table.visible = _d_table.get_child_count() > 0 and not locked
	var req: String = str(it.get("requires", ""))
	if locked:
		_d_req.text = "" if bench and req != "" else (tr("To unlock: %s") % req) if req != "" else tr("Locked. Keep playing to unlock it.")  # [v3clear]
		_d_req.add_theme_color_override("font_color", Inst.CREAM)
	elif st == "done" and it.id == Pace.UP_LIFT and _goal == Pace.UP_SCOOP_SIZE:
		# The bridge approach shares one spoken cue across both tools. Keep
		# Lift selected and explain the next highlighted row without a new popup.
		_d_req.text = tr("Scoop Size II grabs up to three pieces at once.")
		_d_req.add_theme_color_override("font_color", GOAL)
	elif req != "":
		_d_req.text = req if bench else tr("REQUIRES   %s") % req
		_d_req.add_theme_color_override("font_color", Inst.MUTED if st == "short" else UITheme.MUTED)
	elif it.get("read_only", false):
		_d_req.text = str(it.get("note", ""))
		_d_req.add_theme_color_override("font_color", it.get("note_color", UITheme.MUTED))
	elif st == "ready" and it.has("spend_warning"):
		_d_req.text = it.spend_warning
		_d_req.add_theme_color_override("font_color", UITheme.GOLD)
	elif st == "ready" and (it.get("wearable", false) or it.get("setting", false)) and it.get("price", {}).is_empty():
		_d_req.text = ""
	else:
		_d_req.text = str(it.get("ready_note", tr("You can buy this now."))) if st == "ready" else (need_text(it.get("price", {})) if st == "short" else "")  # [v3clear] [v9d] the one blocking need
		_d_req.add_theme_color_override("font_color", BenchKit.OK if st == "ready" else Inst.MUTED)
	_d_req.visible = _d_req.text != ""
	if _tight() and st == "ready" and _d_req.text == tr("You can buy this now."):
		_d_req.visible = false  # the amber button says it too; the room goes to what the thing gives
	var action: String = str(it.get("action", ""))
	_d_btn.visible = action != "" and not locked
	_d_btn.text = action
	_d_btn.disabled = st != "ready"
	var why: String = "" if st == "ready" else block_reason(it)  # [focus] a dim button says why
	if _d_btn.tooltip_text != why:
		_d_btn.tooltip_text = why
	_d_cost.visible = _d_btn.visible and st in ["ready", "short"] and not (it.get("setting", false) and it.get("price", {}).is_empty())
	if _d_cost.visible:
		_d_cost.set_cost(it.get("price", {}), " ")


## [focus] Why a row's action can't be done now: its own reason, else what the price still needs.
static func block_reason(it: Dictionary) -> String:
	var st: String = str(it.get("state", "ready"))
	var why: String = str(it.get("reason", ""))
	if why != "":
		return why
	match st:
		"short":
			return need_text(it.get("price", {})) if it.get("price") is Dictionary else ""
		"locked":
			var req: String = str(it.get("requires", ""))
			return (TranslationServer.translate("To unlock: %s") % req) if req != "" else TranslationServer.translate("Locked. Keep playing to unlock it.")
	return ""


## [focus] The price square's tooltip: the action, then the name (or what is missing), then the price.
static func tag_tip(it: Dictionary) -> String:
	if it.has("refund_tip"):
		return str(it.refund_tip)
	var st: String = str(it.get("state", "ready"))
	if not (st in ["ready", "short", "locked"]):
		return ""
	var nm: String = str(it.get("name", ""))
	if st == "locked":
		return TipPanel.text(nm, block_reason(it))
	var act: String = str(it.get("action", ""))
	var price: Dictionary = it.get("price", {}) if it.get("price") is Dictionary else {}
	var cost: String = Currencies.cost_text(price, 1.0, true)
	if st == "short":
		return TipPanel.text(act if act != "" else nm, block_reason(it), cost)
	if cost == "" and act == "":
		return ""  # an owned / worn row: nothing to buy
	if it.has("spend_warning") or it.has("ready_note"):
		return TipPanel.text(act, nm, cost + "\n" + str(it.get("spend_warning", it.get("ready_note"))))
	return TipPanel.text(act if act != "" else TranslationServer.translate("Buy"), nm, cost)


## [v9d] Table rows, sorted for a quick read: [level text, now, next, the other rows]. "Level" goes
## up by the name, "Cost" is dropped (the chips show it), "Now" and "Next" become one line.
static func squeeze_table(rows: Array) -> Array:
	var level: String = ""
	var now: String = ""
	var next: String = ""
	var rest: Array = []
	var k_level: String = TranslationServer.translate("Level").to_lower()
	var k_now: String = TranslationServer.translate("Now").to_lower()
	var k_next: String = TranslationServer.translate("Next").to_lower()
	var k_cost: String = TranslationServer.translate("Cost").to_lower()
	for r: Variant in rows:
		if not (r is Array) or (r as Array).size() < 2:
			continue
		var k: String = str(r[0]).strip_edges().to_lower()
		var v: String = str(r[1])
		if k == k_level:
			level = v
		elif k == k_now:
			now = v
		elif k == k_next:
			next = v
		elif k == k_cost:
			continue
		else:
			rest.append(r)
	var p: int = next.find(" (")
	if p > 0 and now != "":  # "(now +0%)" repeats the now side
		next = next.left(p)
	return [level, now, next, rest]


## "Now 12 -> After buying 17": each number under its own small heading.
func _set_line(now: String, next: String, heading: String = tr("Now")) -> void:
	var sig: String = "%s|%s|%s" % [now, next, heading]
	if sig == _d_line_sig:
		return
	_d_line_sig = sig
	for c: Node in _d_line.get_children():
		_d_line.remove_child(c)
		c.queue_free()
	var px: int = 21 if maxi(now.length(), next.length()) <= 14 else 16
	if now != "":
		_d_line.add_child(_side(heading, now, px, UITheme.CREAM))
	if now != "" and next != "":
		var arrow := Inst.text("→", 22, Inst.ICE)
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_d_line.add_child(arrow)
	if next != "":
		_d_line.add_child(_side(tr("After buying"), next, px, UITheme.GREEN))


static func _side(heading: String, value: String, px: int, col: Color) -> Control:
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 0)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_child(Inst.text(heading, 13, Inst.MUTED))
	var v: Label = Inst.text(value, px, col, UITheme.face("semibold"))
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(v)
	return side


## A row's own counter (the Fabricator's) stands over its name; the base's totals under the list.
func _place_counter(under_list: bool) -> void:
	var home: Node = _list_box if under_list else _detail
	if _counter.get_parent() == home:
		return
	_counter.get_parent().remove_child(_counter)
	home.add_child(_counter)
	if not under_list:
		home.move_child(_counter, 1)


## The first shortage, with its counted unit. The chips show the rest.
static func need_text(price: Dictionary) -> String:
	return Currencies.need_text(price)


## The full shortage plus one practical way to earn the first missing item.
static func short_text(price: Dictionary) -> String:
	var miss: PackedStringArray = []
	var how: String = ""
	var cost := Currencies.fold(price)
	for cid: String in Currencies.IDS:
		var need: float = float(cost.get(cid, 0.0))
		var left := Currencies.missing(cid, need)
		if left > 0.0:
			miss.append(Currencies.amount_text(cid, left))
			if how == "":
				how = TranslationServer.translate("Pick up trash to earn more.") if cid == "cubes" else TranslationServer.translate("Scoop electronics and metal to find Parts.")
	if miss.is_empty():
		return ""
	return TranslationServer.translate("You still need %s. %s") % [", ".join(miss), how]


## [v3clear] The id of the workbench row the objective card's current step asks for ("" for none).
static func goal_row_id(w: Node) -> String:
	var ob: Variant = w.get("objectives") if w else null
	if not ob is Objectives:
		return ""
	var r: Array = (ob as Objectives).bench_row()
	return str(r[1]) if r.size() >= 2 else ""

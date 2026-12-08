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
##   table: [[label, value], ...], requires: "" or text, action: button text, act: Callable() -> bool,
##   custom: optional Callable(world) -> Control shown in the detail panel instead of the table.
## `categories`: [[id, name], ...] in tab order. `counter`: Callable() -> String for the corner.

signal acted(id: String)

const ROW_H: float = 40.0  # [v3clear] big readable rows (owner item 41)
## [machines] The painted-hardware look (ui/machine_kit.gd): the goal's row gets an amber tick on
## its left edge, prices are amber ink when you can pay and muted when not, the selected row is the
## cream label with dark ink, locked rows are faint and say what opens them.
const GOAL: Color = MachineKit.AMBER  # [v3clear] the row the objective card asks for
const TAG_OK: Color = MachineKit.AMBER
const SEL_BG: Color = MachineKit.CREAM
const LOCK_GREY: Color = MachineKit.FAINT

var provider: Callable
var categories: Array = []
var counter: Callable
var world: Node
var title: String = ""
## [ui7] Float the list and the detail as separate glass modules (ui/holo_frame.gd): the category
## chips go on top of the list module, the counter on the detail module's eyebrow row.
var modules: bool = false

var _cat: String = ""
var _sel: String = ""
var _items: Array = []
var _sig: String = ""
var _cat_row: HBoxContainer
var _cat_btns: Dictionary = {}
var _counter: Label
var _list: VBoxContainer
var _rows: Dictionary = {}  # id -> Button
var _empty: Label
var _detail: VBoxContainer
var _detail_hide: Control  # [v6screens] what an empty selection hides (was _detail's third parent)
var _d_eyebrow: Label
var _d_name: Label
var _d_desc: Label
var _d_icon_box: CenterContainer
var _d_icon_key: String = ""
var _d_table: GridContainer
var _d_line: HBoxContainer  # [v9d] now -> next
var _d_line_sig: String = ""
var _d_custom: Control
var _d_custom_id: String = ""
var _d_req: Label
var _d_btn: Button
var _d_cost: BenchKit.CostRow
var _t: float = 0.0
var _goal: String = ""  # [v3clear] id of the row the current goal needs
var _body: HBoxContainer  # [machines] list + detail side by side
var _dpanel: Control  # the detail panel (shrinks to its content)
var _dsc: ScrollContainer  # the detail's text
var _foot: VBoxContainer  # cost + main button
var _d_costs: HBoxContainer  # "COST" + the chips
var _d_line_box: PanelContainer  # the inset round the now -> next line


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
	_counter = MachineKit.eyebrow("", MachineKit.MUTED)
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
	(lp[1] as VBoxContainer).add_child(sc)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 2)
	sc.add_child(_list)
	_empty = BenchKit.body(tr("Nothing here yet. Keep playing."), MachineKit.MUTED, BenchKit.SMALL_SIZE)
	(lp[1] as VBoxContainer).add_child(_empty)
	# Right: the detail panel.
	var dp: Array = _panel()
	(dp[0] as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(dp[0] as Control).size_flags_stretch_ratio = 0.9
	# [machines] The detail is as tall as what it says (no big empty middle); its text scrolls only
	# when the screen is too short for it (_fit_detail).
	(dp[0] as Control).size_flags_vertical = Control.SIZE_SHRINK_BEGIN if modules else Control.SIZE_FILL
	body.add_child(dp[0])
	_body = body
	_dpanel = dp[0]
	# [v6screens] The detail scrolls when the screen is short (interface scale 1.5 at 720p), so the
	# frame never runs off the bottom (tools/ui_audit.gd).
	_detail_hide = dp[0]  # [machines] only the detail panel hides when nothing is selected
	var dsc := ScrollContainer.new()
	dsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	dsc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dsc.follow_focus = true
	(dp[1] as VBoxContainer).add_child(dsc)
	_dsc = dsc
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 8)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dsc.add_child(_detail)
	_d_eyebrow = MachineKit.eyebrow("", MachineKit.MUTED)
	if modules:
		var er := HBoxContainer.new()
		er.add_theme_constant_override("separation", 10)
		_detail.add_child(er)
		er.add_child(_d_eyebrow)
		_counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		er.add_child(_counter)
	else:
		_detail.add_child(_d_eyebrow)
	var nr := HBoxContainer.new()
	nr.add_theme_constant_override("separation", 12)
	_detail.add_child(nr)
	var nv := VBoxContainer.new()
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nr.add_child(nv)
	_d_name = MachineKit.heading("", 26, MachineKit.CREAM)
	_d_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_d_name.custom_minimum_size.x = 120
	nv.add_child(_d_name)
	_d_desc = BenchKit.body("", MachineKit.MUTED, BenchKit.SMALL_SIZE + 1)
	nv.add_child(_d_desc)
	_d_icon_box = CenterContainer.new()
	_d_icon_box.custom_minimum_size = Vector2(44, 44) if modules else Vector2(64, 64)
	_d_icon_box.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_d_icon_box.visible = false  # [machines] the picture sits on the now -> next line, once
	nr.add_child(_d_icon_box)
	_d_table = GridContainer.new()
	_d_table.columns = 2
	_d_table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_d_table.add_theme_constant_override("h_separation", 16)
	_d_table.add_theme_constant_override("v_separation", 6)
	_detail.add_child(_d_table)
	_d_req = MachineKit.text("", BenchKit.SMALL_SIZE + 1, MachineKit.MUTED)
	_d_req.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_d_req.custom_minimum_size.x = 120
	_detail.add_child(_d_req)
	_d_cost = BenchKit.CostRow.new(20, 20)
	_d_cost.alignment = BoxContainer.ALIGNMENT_BEGIN
	_d_cost.show_missing = false  # [machines] the button says what is missing
	_d_btn = BenchKit.big_button("")
	if modules:  # [ui7] a little more compact inside the floating frame
		_d_btn.custom_minimum_size.y = 46
		_detail.add_theme_constant_override("separation", 10)
	_d_btn.pressed.connect(func() -> void: _do(_sel))
	_d_btn.set_meta("primary_action", true)  # [v9d] tools/ui_audit.gd: never cut, scrolling or not
	# [v9d] The price and the button sit under the scrolling info, always fully on screen.
	var foot := VBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	(dp[1] as VBoxContainer).add_child(foot)
	_foot = foot
	var costs := HBoxContainer.new()  # [machines] "COSTS  [cube] 35", left, above the button
	costs.add_theme_constant_override("separation", 10)
	costs.add_child(MachineKit.eyebrow(tr("Cost")))
	(costs.get_child(0) as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	costs.add_child(_d_cost)
	foot.add_child(costs)
	_d_costs = costs
	foot.add_child(_d_btn)
	_d_line = HBoxContainer.new()  # [v9d] ONE "now -> next" line with a picture
	_d_line.add_theme_constant_override("separation", 10)
	var lp_: PanelContainer = PanelContainer.new()  # [machines] an inset field: "12  →  17"
	lp_.add_theme_stylebox_override("panel", MachineKit.fill(MachineKit.STEEL_DOWN, 3, 10, MachineKit.SEAM))
	lp_.add_child(_d_line)
	_d_line_box = lp_
	_detail.add_child(lp_)
	_detail.move_child(lp_, _d_table.get_index())
	_body.resized.connect(_fit_detail)
	refresh(true)


## A painted-steel panel (MachineKit.panel): [PanelContainer, VBoxContainer body].
func _panel() -> Array:
	var m: PanelContainer = MachineKit.panel(14)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 10)
	m.add_child(mv)
	return [m, mv]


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
	_counter.text = str(counter.call()) if counter.is_valid() else ""
	var rows: Array = _cat_items()
	var ids: Array[String] = []
	for it: Dictionary in rows:
		ids.append(str(it["id"]))
	if _sel == "" or not (_sel in ids):
		_sel = ids[0] if not ids.is_empty() else ""
	var sig: String = _cat + "|" + ",".join(ids)
	if force or sig != _sig:
		_sig = sig
		_rebuild_rows(rows)
	for it: Dictionary in rows:
		_style_row(_rows.get(str(it["id"])), it)
	_empty.visible = rows.is_empty()
	_show_detail(_find(_sel))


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
		b.custom_minimum_size = Vector2(0, 30)
		b.focus_mode = Control.FOCUS_NONE  # LB / RB style: the list keeps the focus
		var on: bool = cid == _cat
		MachineKit.tab(b, on)  # [machines] the chosen one is the cream label
		b.add_theme_font_size_override("font_size", 16)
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
	var f: Button = first_button()
	if f:
		f.grab_focus.call_deferred()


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
		b.gui_input.connect(func(ev: InputEvent) -> void:
			# Left / right on the list flips the category (the shoulders still change tabs).
			if ev.is_action_pressed("ui_left") or ev.is_action_pressed("ui_right"):
				if next_category(1 if ev.is_action_pressed("ui_right") else -1):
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
		hb.offset_left = 12
		hb.offset_right = -10
		hb.add_theme_constant_override("separation", 10)
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(hb)
		var icon_box := CenterContainer.new()
		icon_box.custom_minimum_size = Vector2(16, 16)
		icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(icon_box)
		var nm: Label = MachineKit.text("", NAME_PX, MachineKit.CREAM, MachineKit.head_font())  # [machines] SemiCondensed SemiBold
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nm.clip_text = true
		nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nm.resized.connect(_fit_name.bind(nm))  # [v6screens] long names step the font down before they cut
		hb.add_child(nm)
		var pips := BenchKit.Pips.new(3, false, MachineKit.CREAM)
		pips.pip = 6.0
		hb.add_child(pips)
		var tag := PanelContainer.new()
		tag.custom_minimum_size = Vector2(64, 0)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag.mouse_filter = Control.MOUSE_FILTER_STOP  # [v1guide] the price square is the buy button
		tag.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tag.tooltip_text = tr("Buy")
		tag.gui_input.connect(func(ev: InputEvent) -> void:
			var mb: InputEventMouseButton = ev as InputEventMouseButton
			if mb and mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed:
				tag.accept_event()
				_select(id)
				_do(id))
		hb.add_child(tag)
		var tl := HBoxContainer.new()
		tl.alignment = BoxContainer.ALIGNMENT_END
		tl.add_theme_constant_override("separation", 4)
		tag.add_child(tl)
		b.set_meta("parts", [icon_box, nm, pips, tag, tl])
		b.set_meta("icon_key", "")
		_list.add_child(b)
		_rows[id] = b
	# Explicit up / down links (A on a row acts; the detail button is a mouse target).
	var bl: Array = _list.get_children()
	for i: int in bl.size():
		var b: Button = bl[i]
		if i > 0:
			b.focus_neighbor_top = b.get_path_to(bl[i - 1])
		if i < bl.size() - 1:
			b.focus_neighbor_bottom = b.get_path_to(bl[i + 1])
		b.focus_neighbor_left = b.get_path()
		b.focus_neighbor_right = b.get_path()
	_d_btn.focus_mode = Control.FOCUS_NONE  # A on a row acts; the big button is for the mouse
	if had_focus:
		var f: Button = first_button()
		if f:
			f.grab_focus.call_deferred()


static func _icon(kind: String, set_: String, px: float, col: Color) -> Control:
	match set_:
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
	# [machines] Ink: dark on the cream label, cream on steel, faint when locked.
	var ink: Color = MachineKit.INK if on else (LOCK_GREY if locked else MachineKit.CREAM)
	var ikey: String = "%s|%s|%s|%s" % [it.get("icon", ""), it.get("icon_set", "hud"), str(locked), str(on)]
	if str(b.get_meta("icon_key")) != ikey:
		b.set_meta("icon_key", ikey)
		for c: Node in icon_box.get_children():
			icon_box.remove_child(c)
			c.queue_free()
		if locked:  # [machines] the list is words: name, pips, price; a lock marks what is shut
			var ic: Control = _icon("lock", "hud", 18.0, MachineKit.INK if on else LOCK_GREY)
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon_box.add_child(ic)
	# [v3clear] Locked rows keep their name (the tag says what opens them); the goal's row has an
	# amber tick on its left edge; rows you can't pay yet are a little dimmer.
	var goal: bool = str(it["id"]) == _goal and not locked and st != "done"
	nm.text = str(it.get("name", ""))
	_fit_name(nm)  # [v6screens]
	nm.add_theme_color_override("font_color", ink if on or locked or st != "short" else Color(MachineKit.CREAM, 0.8))
	var mx: int = int(it.get("max", 0))
	pips.visible = mx > 0 and not locked and mx <= 10
	if pips.visible:
		pips.col = MachineKit.INK if on else MachineKit.CREAM
		pips.set_counts(int(it.get("lv", 0)), mx)
		pips.queue_redraw()
	# Price tag: amber ink when you can pay, muted when not; LOCKED says what opens it; DONE olive.
	var tsig: String = "%s|%s|%s|%s" % [st, JSON.stringify(it.get("price", {})), str(on), str(it.get("requires", ""))]
	if str(tag.get_meta("sig", "")) != tsig:
		tag.set_meta("sig", tsig)
		for c: Node in tl.get_children():
			tl.remove_child(c)
			c.queue_free()
		tag.tooltip_text = tr("Buy")
		match st:
			"locked":
				var req: String = str(it.get("requires", ""))
				var ll: Label = _tag_label(req if req != "" else tr("LOCKED"), MachineKit.INK if on else LOCK_GREY)
				ll.add_theme_font_override("font", MachineKit.body_font())
				ll.add_theme_font_size_override("font_size", 14)
				ll.clip_text = true
				ll.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				ll.custom_minimum_size.x = minf(MachineKit.body_font().get_string_size(ll.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 2.0, 190.0)
				ll.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				tl.add_child(ll)
				tag.tooltip_text = (tr("LOCKED.  To unlock: %s") % req) if req != "" else tr("LOCKED")
			"done":
				tl.add_child(_tag_label(tr("DONE"), MachineKit.INK if on else MachineKit.OLIVE))
			"busy":
				tl.add_child(_tag_label(str(it.get("tag", tr("ACTIVE"))), MachineKit.INK if on else MachineKit.CREAM))
			_:
				var fg: Color = MachineKit.AMBER if st == "ready" else MachineKit.MUTED
				if on:
					fg = MachineKit.INK
				var price: Dictionary = Currencies.fold(it.get("price", {}))
				if str(it.get("tag", "")) != "" and price.is_empty():  # [ui7] WORN / OWNED style tags
					tl.add_child(_tag_label(str(it["tag"]), MachineKit.INK if on else MachineKit.OLIVE))
					price = {"_": 1.0}
				var shown: int = 0
				for cid: String in Currencies.IDS:
					var v: float = float(price.get(cid, 0.0))
					if v <= 0.0 or shown >= 2:
						continue
					shown += 1
					var ic := CurrencyIcon.new(cid, 15.0, fg)
					tl.add_child(ic)
					tl.add_child(_tag_label(Settings.fmt(BigNum.from_float(ceilf(v))), fg))
				if shown == 0 and not price.has("_"):
					tl.add_child(_tag_label(tr("FREE"), fg))
		# [machines] A price is ink on the row, not a sticker: an affordable one sits on a small
		# dark plate so it reads as the thing to press, the rest have no plate.
		var plate: bool = st == "ready" and not on
		tag.add_theme_stylebox_override("panel", MachineKit.fill(MachineKit.STEEL_DOWN if plate else Color(0, 0, 0, 0), 3, 6))
	# Row background: the cream label when selected, plain steel otherwise.
	var rs: Array[StyleBoxFlat] = MachineKit.row_styles()
	for sb: StyleBoxFlat in rs:
		sb.content_margin_left = 8
		sb.content_margin_right = 8
	var idle: StyleBoxFlat = rs[0]
	var hov: StyleBoxFlat = rs[1]
	if goal:  # [v3clear] the row the current goal needs: an amber tick on its left edge
		for sb: StyleBoxFlat in [idle, hov]:
			sb.border_color = GOAL
			sb.border_width_left = 3
	b.add_theme_stylebox_override("normal", rs[2] if on else idle)
	b.add_theme_stylebox_override("hover", rs[2] if on else hov)
	b.add_theme_stylebox_override("pressed", rs[2])
	b.add_theme_stylebox_override("focus", MachineKit.fill(Color(0, 0, 0, 0), 3, 8, Color(MachineKit.CREAM, 0.0 if on else 0.35)))


func _tag_label(t: String, col: Color) -> Label:
	return MachineKit.text(t, 16, col, MachineKit.head_font())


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
var _did_ms: int = -100000


func _do(id: String) -> void:
	var it: Dictionary = _find(id)
	if it.is_empty():
		return
	if id == _did_id and Time.get_ticks_msec() - _did_ms < REACT_MS:
		return
	_did_id = id
	_did_ms = Time.get_ticks_msec()
	var act: Variant = it.get("act")
	if str(it.get("state", "")) != "ready" or not (act is Callable) or not (act as Callable).is_valid():
		Audio.play("buzz", 1.2, -10.0)
		var why: String = str(it.get("reason", ""))  # [v9d] say why
		Refuse.say(why if why != "" else (ListDetail.short_text(it.get("price", {})) if it.get("price") is Dictionary else ""))
		return
	if bool((act as Callable).call()):
		Audio.play("buy", 1.0, -3.0)
		Audio.play("confirm", 1.05, -7.0)
		acted.emit(id)
	else:
		Audio.play("buzz", 1.2, -8.0)
		Refuse.say("")  # [v9d] say why
	refresh()
	_flash_row(id)  # [v3clear] the bought row lights up (the HUD is hidden behind the bench)


## [v3clear] A short bright pulse on a row and the detail's name: "that worked".
func _flash_row(id: String) -> void:
	var b: Control = _rows.get(id) as Control
	for c: Control in [b, _d_name]:
		if c == null or not c.is_inside_tree():
			continue
		c.modulate = Color(1.15, 1.12, 1.04)  # [machines] a quiet lift, not a flash
		c.create_tween().set_ignore_time_scale(true).tween_property(c, "modulate", Color.WHITE, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## [v6screens] A row name that does not fit its width steps down from 19 px to 14 px before the
## ellipsis cuts it (long names in German, French and Portuguese on a narrow screen).
const NAME_PX: int = 19
const NAME_MIN_PX: int = 14


static func _fit_name(nm: Label) -> void:
	if nm.size.x <= 1.0:
		return
	var font: Font = nm.get_theme_font("font")
	var px: int = NAME_PX
	while px > NAME_MIN_PX and font.get_string_size(nm.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > nm.size.x:
		px -= 1
	if nm.get_theme_font_size("font_size") != px:
		nm.add_theme_font_size_override("font_size", px)


func _show_detail(it: Dictionary) -> void:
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
	_d_desc.text = "" if locked else str(it.get("desc", ""))
	_d_desc.visible = _d_desc.text != ""
	var ikey: String = "%s|%s|%s" % [it.get("icon", ""), it.get("icon_set", "hud"), str(locked)]
	if ikey != _d_icon_key:
		_d_icon_key = ikey
		for c: Node in _d_icon_box.get_children():
			_d_icon_box.remove_child(c)
			c.queue_free()
		_d_icon_box.add_child(_icon("lock" if locked else str(it.get("icon", "cube")), "hud" if locked else str(it.get("icon_set", "hud")), 40.0, LOCK_GREY if locked else MachineKit.MUTED))
	# A custom detail body (e.g. the launch pad) replaces the table.
	var cf: Variant = it.get("custom")
	var cid: String = str(it["id"]) if cf is Callable else ""
	if cid != _d_custom_id:
		_d_custom_id = cid
		if _d_custom and is_instance_valid(_d_custom):
			_detail.remove_child(_d_custom)
			_d_custom.queue_free()
		_d_custom = null
		if cf is Callable:
			_d_custom = (cf as Callable).call(world) as Control
			if _d_custom:
				_detail.add_child(_d_custom)
				_detail.move_child(_d_custom, _d_table.get_index() + 1)
	var rows_in: Array = it.get("table", [])
	var squeezed: Array = squeeze_table(rows_in)  # [v9d] level to the eyebrow, cost to the chips, now/next to one line
	if str(squeezed[0]) != "":
		_d_eyebrow.text = "%s   ·   %s %s" % [cat_name.to_upper(), tr("Level").to_upper(), str(squeezed[0]).to_upper()]
	_set_line(str(squeezed[1]), str(squeezed[2]), "lock" if locked else str(it.get("icon", "cube")), str(it.get("icon_set", "hud")))
	_d_line_box.visible = not locked and (str(squeezed[1]) != "" or str(squeezed[2]) != "")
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
			var k: Label = MachineKit.eyebrow(str(row[0]))
			k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			_d_table.add_child(k)
			var v: Label = MachineKit.text(str(row[1]), 17, MachineKit.CREAM)
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.custom_minimum_size.x = 120
			_d_table.add_child(v)
	_d_table.visible = _d_table.get_child_count() > 0 and not locked
	var req: String = str(it.get("requires", ""))
	var action: String = str(it.get("action", ""))
	var need: String = need_text(it.get("price", {})) if st == "short" and it.get("price") is Dictionary else ""
	var why: String = need if req == "" else req
	# [machines] One status line: what opens a locked thing, or what is missing. When the button can
	# say it ("Need 40 more cubes."), the button says it and the line keeps quiet.
	if locked:  # [machines] plain words: "Needs base level 2", the eyebrow says LOCKED
		_d_req.text = req if req != "" else tr("Locked. Keep playing to unlock it.")  # [v3clear]
		_d_req.add_theme_color_override("font_color", MachineKit.CREAM)
		_d_eyebrow.text = "%s   ·   %s" % [_d_eyebrow.text, tr("LOCKED")]
	elif req != "":
		_d_req.text = tr("REQUIRES   %s") % req
		_d_req.add_theme_color_override("font_color", MachineKit.RED if st == "short" else MachineKit.MUTED)
	else:
		_d_req.text = need  # [v3clear] [v9d] the one blocking need
		_d_req.add_theme_color_override("font_color", MachineKit.RED)
	var says_why: bool = action != "" and not locked and st == "short" and why != "" and why.length() <= 34
	_d_req.visible = _d_req.text != "" and not (says_why and why == need)
	_d_btn.visible = action != "" and not locked
	_d_btn.text = why if says_why else action  # [machines] the button says why it can't be pressed
	_d_btn.disabled = st != "ready"
	_d_btn.tooltip_text = tr("You can buy this now!") if st == "ready" else ""
	_d_costs.visible = _d_btn.visible and st in ["ready", "short"]
	if _d_costs.visible:
		_d_cost.set_cost(it.get("price", {}), " ")
	_fit_detail.call_deferred()


## [machines] The detail panel is as tall as its content; when that is taller than the room, its
## text scrolls and the cost and button stay in view.
func _fit_detail() -> void:
	if not modules or _body == null or not is_instance_valid(_dsc):
		return
	var want: float = _detail.get_combined_minimum_size().y
	var room: float = _body.size.y - _foot.get_combined_minimum_size().y - 14.0 * 2.0 - 12.0
	var h: float = clampf(want, 40.0, maxf(room, 40.0))
	if absf(_dsc.custom_minimum_size.y - h) > 0.5:
		_dsc.custom_minimum_size.y = h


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


func _set_line(now: String, next: String, icon: String, icon_set: String) -> void:
	var sig: String = "%s|%s|%s" % [now, next, icon]
	if sig == _d_line_sig:
		return
	_d_line_sig = sig
	for c: Node in _d_line.get_children():
		_d_line.remove_child(c)
		c.queue_free()
	var ic: Control = _icon(icon, icon_set, 24.0, MachineKit.MUTED)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_d_line.add_child(ic)
	# [machines] "Now → Next": now in muted ink, the arrow faint, next in cream, one line.
	if now != "":
		var a: Label = MachineKit.text(now, 18, MachineKit.MUTED, MachineKit.head_font())
		if next == "":
			a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL if next == "" else Control.SIZE_FILL
		a.size_flags_stretch_ratio = 1.0
		_d_line.add_child(a)
	if now != "" and next != "":
		var arr: Label = MachineKit.text("→", 20, MachineKit.FAINT, MachineKit.head_font())
		arr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_d_line.add_child(arr)
	if next != "":
		var b: Label = MachineKit.text(next, 20, MachineKit.CREAM, MachineKit.head_font())
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_d_line.add_child(b)


## [v9d] The one thing missing, short: "Need 50 more parts." (the chips show the rest).
static func need_text(price: Dictionary) -> String:
	for cid: String in Currencies.IDS:
		var need: float = float(Currencies.fold(price).get(cid, 0.0))
		var have: float = GameState.get_currency(cid).to_float()
		if need > have + 0.001:
			return TranslationServer.translate("Need %s.") % (TranslationServer.translate("%s more %s") % [Currencies.missing_text(cid, need), Currencies.display_name(cid).to_lower()])
	return ""


## [v3clear] "Need 40 more cubes. Pick up trash to earn them." for a price you can't pay yet.
static func short_text(price: Dictionary) -> String:
	var miss: PackedStringArray = []
	var how: String = ""
	for cid: String in Currencies.IDS:
		var need: float = float(Currencies.fold(price).get(cid, 0.0))
		var have: float = GameState.get_currency(cid).to_float()
		if need > have + 0.001:
			miss.append(TranslationServer.translate("%s more %s") % [Currencies.missing_text(cid, need), Currencies.display_name(cid).to_lower()])
			if how == "":
				how = TranslationServer.translate("Pick up trash to earn them.") if cid == "cubes" else TranslationServer.translate("Dig up parts and salvage junk to get them.")
	if miss.is_empty():
		return ""
	return TranslationServer.translate("Need %s. %s") % [", ".join(miss), how]  # [v5text] no English "and"


## [v3clear] The id of the workbench row the objective card's current step asks for ("" for none).
static func goal_row_id(w: Node) -> String:
	var ob: Variant = w.get("objectives") if w else null
	if not ob is Objectives:
		return ""
	var r: Array = (ob as Objectives).bench_row()
	return str(r[1]) if r.size() >= 2 else ""

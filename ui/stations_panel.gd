class_name StationsPanel
extends VBoxContainer
## Construction lives in the Build list. This panel controls working machines.
var compact := false
var _route_btn: Button
var _next: Label
var _stats: Label
var _relocate: Button
var _cards: Array[UpgradeCard] = []
var _entry: Button


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	if not compact:
		add_child(UITheme.label(tr("BALE AUTOMATION  &  RECYCLING"), 18, UITheme.CREAM))
	_route_btn = _control_button()
	_route_btn.pressed.connect(func() -> void:
		var s := Stations.of(self)
		if s and s.recycler and s.conveyor:
			s.cycle_route()
			Audio.play("click", 1.1, -6.0)
			refresh())
	_next = UITheme.label("", 16, BenchKit.HOLO)
	_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_next)
	_relocate = _control_button()
	_relocate.pressed.connect(func() -> void:
		var s := Stations.of(self)
		if s and s.relocate_baler():
			Audio.play("buy", 1.1, -4.0)
		else:
			Audio.play("buzz", 1.2, -8.0)
		refresh())
	_stats = UITheme.label("", 15, UITheme.MUTED)
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_stats)
	var grid := GridContainer.new()
	grid.columns = 1 if compact else 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	add_child(grid)
	for uid: String in Economy.upgrade_order:
		if str(Economy.upgrade_defs[uid].get("tab", "")) != "hub":
			continue
		var card := UpgradeCard.new(uid)
		card.compact = compact
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# A purchase changes the affordable level count on every machine.
		card.bought.connect(func(_id: String, _count: int) -> void: refresh())
		grid.add_child(card)
		_cards.append(card)
	if compact:
		for button: Button in _buttons():
			button.gui_input.connect(_back.bind(button))
	refresh()


func _control_button() -> Button:
	var b := Button.new()
	b.custom_minimum_size.y = 44.0
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 16)
	Inst.secondary(b)
	add_child(b)
	return b


func _buttons() -> Array[Button]:
	var result: Array[Button] = [_route_btn, _relocate]
	for c: UpgradeCard in _cards:
		result.append(c._btn1)
		result.append(c._btnmax)
	return result


func _back(event: InputEvent, button: Button) -> void:
	if Settings.just_pressed(event, "ui_cancel") or Settings.just_pressed(event, "pause"):
		if is_instance_valid(_entry) and _entry.is_visible_in_tree():
			button.accept_event()
			_entry.grab_focus()


func focus_controls(row: Button) -> void:
	refresh(row)
	for b: Button in _buttons():
		if b.is_visible_in_tree() and not b.disabled:
			b.grab_focus()
			return


func _wire_focus() -> void:
	if not is_instance_valid(_entry) or not _entry.is_inside_tree():
		return
	# Left returns to the build list from any row. Each pair of purchase
	# buttons keeps its column when moving between machines.
	var rows: Array = []
	for b: Button in [_route_btn, _relocate]:
		if b.visible and not b.disabled:
			rows.append([b])
	for c: UpgradeCard in _cards:
		if not c._btn1.disabled:
			rows.append([c._btn1, c._btnmax])
	for i: int in rows.size():
		var up: Array = rows[i - 1] if i else [_entry]
		var down: Array = rows[i + 1] if i + 1 < rows.size() else [_entry]
		for j: int in rows[i].size():
			var b: Button = rows[i][j]
			b.focus_neighbor_top = b.get_path_to(up[mini(j, up.size() - 1)])
			b.focus_neighbor_bottom = b.get_path_to(down[mini(j, down.size() - 1)])
			b.focus_neighbor_left = b.get_path_to(rows[i][0] if j else _entry)
			b.focus_neighbor_right = b.get_path_to(rows[i][-1])
	var focused := get_viewport().gui_get_focus_owner()
	if focused is Button and is_ancestor_of(focused) and (focused as Button).disabled:
		_entry.grab_focus()


func refresh(entry: Button = null) -> void:
	if entry:
		_entry = entry
	var s := Stations.of(self)
	visible = s != null and (s.conveyor != null or s.baler != null or s.recycler != null)
	if not visible:
		return
	_relocate.visible = s.baler != null
	if s.baler:
		var price: Dictionary = s.def("auto_baler").get("relocate_cost", {})
		var here := s.baler_at_frontier()
		_relocate.text = tr("Already at the frontier") if here else tr("Move to frontier") + "  ·  " + Currencies.cost_text(price, 1.0, true)
		_relocate.disabled = here or not s.baler.idle() or not Hub.can_pay(price)
		_relocate.tooltip_text = "" if here or not _relocate.disabled else (tr("Busy. Try again in a moment.") if not s.baler.idle() else ListDetail.need_text(price))
	_route_btn.visible = s.recycler != null and s.conveyor != null
	_next.visible = _route_btn.visible and s.route_n > 1
	if _route_btn.visible:
		_route_btn.text = tr("Auto-route: %s") % Stations.route_text(s.route_n)
	if _next.visible:
		var recycle := s.next_route(false) == "recycler"
		_next.text = tr("Next") + "   %d / %d   →   " % [s.route_count % s.route_n + 1, s.route_n] + (tr("Recycler") if recycle else tr("Depot"))
		_next.add_theme_color_override("font_color", UITheme.CREAM if recycle else BenchKit.HOLO)
	_stats.text = tr("Bales recycled %d   ·   Trash recycled %s kg   ·   Parts %s") % [int(GameState.stats.get("bales_recycled", 0.0)),  # [money]
		Settings.fmt(BigNum.from_float(float(GameState.stats.get("junk_destroyed_kg", 0.0)))), Currencies.have("parts")]
	for c: UpgradeCard in _cards:
		c.refresh()
	_wire_focus()
	# A button that can't be pressed is no stop for the keyboard or a pad.
	for b: Button in _buttons():
		b.focus_mode = Control.FOCUS_NONE if b.disabled else Control.FOCUS_ALL

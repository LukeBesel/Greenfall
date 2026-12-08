class_name StationsPanel
extends VBoxContainer
## The bale machines that stand (Conveyor Feeder, Auto-baler, Recycler): the detail body of the
## workbench Build tab's "Bale stations" row (ui/bench_lists.gd, Machines). Building one lives in
## the Build list itself; this only shows once one stands. [machines2] The MachineKit detail
## skeleton (docs/MACHINE_SCREENS.md):
##   - what stands: one line per machine, its name, the first sentence of what it does, BUILT;
##     under them one muted line of totals (bales recycled, junk destroyed, parts);
##   - Recycler route: Now → Next and a quiet Change button (only with the recycler and the feeder);
##   - Auto-baler: one sentence, the fee, and the screen's one amber button "Move to frontier",
##     which says why when it can't be pressed ("Busy pressing a bale", "Need 40 more cubes.");
## The machine upgrades (upgrades.json tab "hub") are UpgradeCards in a grid at the end; the
## workbench hides that grid (the Upgrades tab has them).

const IDS: Array[String] = ["conveyor", "auto_baler", "recycler"]

var _rows: Dictionary = {}  # id -> {"row": HBoxContainer, "name": Label, "desc": Label, "tag": Label}
var _route_box: VBoxContainer
var _route_now: Label
var _route_next: Label
var _route_btn: Button
var _move_box: VBoxContainer
var _move_cost: BenchKit.CostRow
var _relocate: Button
var _stats: Label
var _cards: Array[UpgradeCard] = []
var _grid: GridContainer


## The machine-upgrade grid is made here, before _ready: the workbench hides it with
## find_children right after StationsPanel.new() (ui/bench_lists.gd), before the panel is in the tree.
func _init() -> void:
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	add_child(_grid)
	for uid: String in Economy.upgrade_order:
		if str(Economy.upgrade_defs[uid].get("tab", "")) != "hub":
			continue
		var card := UpgradeCard.new(uid)
		_grid.add_child(card)
		_cards.append(card)


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# What stands.
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	add_child(list)
	for id: String in IDS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		list.add_child(row)
		var nm: Label = MachineKit.heading("", 17)
		nm.custom_minimum_size.x = 150
		nm.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		row.add_child(nm)
		var ds: Label = MachineKit.text("", 14, MachineKit.MUTED)
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ds.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ds.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ds.custom_minimum_size.x = 120
		row.add_child(ds)
		var tag: Label = MachineKit.tag("", MachineKit.OLIVE)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tag)
		_rows[id] = {"row": row, "name": nm, "desc": ds, "tag": tag}
	# What they have done so far.
	_stats = MachineKit.text("", 14, MachineKit.MUTED)
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats.custom_minimum_size.x = 160
	add_child(_stats)
	# The recycler's route: Now → Next, and Change.
	_route_box = VBoxContainer.new()
	_route_box.add_theme_constant_override("separation", 6)
	add_child(_route_box)
	_route_box.add_child(MachineKit.eyebrow(tr("Recycler route")))
	var rr := HBoxContainer.new()
	rr.add_theme_constant_override("separation", 10)
	_route_box.add_child(rr)
	var rl := VBoxContainer.new()
	rl.add_theme_constant_override("separation", 2)
	rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rr.add_child(rl)
	_route_now = _now_next_line(rl, tr("Now"), MachineKit.CREAM)
	_route_next = _now_next_line(rl, tr("Next"), MachineKit.MUTED)
	_route_btn = Button.new()
	_route_btn.text = tr("Change")
	_route_btn.custom_minimum_size = Vector2(110, 40)
	_route_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	MachineKit.quiet(_route_btn)
	_route_btn.pressed.connect(func() -> void:
		var s: Stations = _stations()
		if s:
			s.cycle_route()
			Audio.play("click", 1.1, -6.0)
		refresh())
	rr.add_child(_route_btn)
	# Moving the auto-baler: the one amber button.
	_move_box = VBoxContainer.new()
	_move_box.add_theme_constant_override("separation", 8)
	add_child(_move_box)
	_move_box.add_child(MachineKit.eyebrow(tr("Move the Auto-baler")))
	var ml: Label = MachineKit.text(tr("It goes to where the most junk is left, so your cleaners walk less."), 15, MachineKit.CREAM)
	ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ml.custom_minimum_size.x = 160
	_move_box.add_child(ml)
	var mr := HBoxContainer.new()
	mr.add_theme_constant_override("separation", 12)
	_move_box.add_child(mr)
	_move_cost = BenchKit.CostRow.new(20, 18)
	_move_cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mr.add_child(_move_cost)
	_relocate = Button.new()
	_relocate.custom_minimum_size = Vector2(220, 46)
	_relocate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MachineKit.primary(_relocate)
	_relocate.pressed.connect(func() -> void:
		var s: Stations = _stations()
		if s and s.relocate_baler():
			Audio.play("buy", 1.1, -4.0)
		else:
			Audio.play("buzz", 1.2, -8.0)
		refresh())
	mr.add_child(_relocate)
	move_child(_grid, -1)  # the upgrade cards last
	refresh()


## One "Now  <text>" / "Next  <text>" line; returns the text label.
func _now_next_line(box: VBoxContainer, word: String, col: Color) -> Label:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	box.add_child(h)
	var k: Label = MachineKit.eyebrow(word)
	k.custom_minimum_size.x = 46
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(k)
	var v: Label = MachineKit.text("", 16, col, MachineKit.head_font())
	v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.custom_minimum_size.x = 120
	h.add_child(v)
	return v


func _stations() -> Stations:
	return Stations.of(self)


## The first sentence of a description (the rows stay one plain line each).
static func first_sentence(s: String) -> String:
	for stop: String in ["。", ". "]:
		var i: int = s.find(stop)
		if i > 0:
			return s.substr(0, i + (1 if stop == ". " else stop.length()))
	return s


func refresh() -> void:
	var s: Stations = _stations()
	# [camp2] Building a station lives in the Build list; this only shows once one stands.
	if s == null or not (s.built("conveyor") or s.built("auto_baler") or s.built("recycler")):
		visible = false
		return
	visible = true
	for id: String in _rows:
		var r: Dictionary = _rows[id]
		var d: Dictionary = s.def(id)
		(r["row"] as Control).visible = s.built(id)
		(r["name"] as Label).text = tr(str(d.get("name", id)))
		(r["desc"] as Label).text = first_sentence(tr(str(d.get("desc", ""))))
		(r["tag"] as Label).text = tr("Built").to_upper()
	# Route: only with the recycler and the feeder.
	_route_box.visible = s.recycler != null and s.conveyor != null
	if _route_box.visible:
		var i: int = Stations.ROUTES.find(s.route_n)
		_route_now.text = Stations.route_text(s.route_n)
		_route_next.text = Stations.route_text(Stations.ROUTES[(i + 1) % Stations.ROUTES.size()])
	# Move the baler.
	_move_box.visible = s.baler != null
	if _move_box.visible:
		var fee: Dictionary = s.def("auto_baler").get("relocate_cost", {})
		_move_cost.set_cost(fee, tr("Free"))
		var why: String = ""
		if not s.baler.idle():
			why = tr("Busy pressing a bale")
		elif not Hub.can_pay(fee):
			why = ListDetail.need_text(fee)
		_relocate.text = why if why != "" else tr("Move to frontier")
		_relocate.disabled = why != ""
	_stats.text = tr("Bales recycled %d   ·   Junk destroyed %s kg   ·   Parts %s") % [int(GameState.stats.get("bales_recycled", 0.0)),  # [money]
		Settings.fmt(BigNum.from_float(float(GameState.stats.get("junk_destroyed_kg", 0.0)))), Currencies.have("parts")]
	for c: UpgradeCard in _cards:
		c.refresh()

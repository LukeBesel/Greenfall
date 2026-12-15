class_name RobotCard
extends PanelContainer
## [ui2] Bots tab card for one robot type, built like the Lumi cards: role icon, name, one line
## of what it does, its spots (crew spots filled / free, Mk steps) and two big buttons:
## Build (Parts + cubes) and Upgrade to the next Mk (Parts + cubes), then its fleet upgrades as
## one-line spots (level, now -> next, a buy button with the cube cost). A type that still needs
## research shows one Unlock line and a button to the Research tab.
## [machines] In the machine-screen look (ui/machine_kit.gd): painted steel, cream type, one amber
## Build button, quiet secondary buttons, no glow or tinted borders.

signal goto_tab(id: String)

const ROLE_ICON: Dictionary = {"clean": "scoop", "haul": "cube", "plant": "plant", "water": "water", "skim": "water", "any": "star"}

var type_id: String
var fleet: Fleet
var build_at: Callable

var _title: Label
var _tier_lbl: Label
var _desc: Label
var _crew_pips: BenchKit.Pips
var _crew_lbl: Label
var _mk_pips: BenchKit.Pips
var _mk_lbl: Label
var _extra: Label
var _build: Button
var _build_cost: HBoxContainer
var _tier_btn: Button
var _tier_cost: HBoxContainer
var _why: Label
var _spots: VBoxContainer
var _actions: HBoxContainer
var _lock_row: VBoxContainer
var _lock_lbl: Label
var _lock_btn: Button
var _col: Color
var _ups: VBoxContainer
var _up_rows: Array[Dictionary] = []


func _init(p_type: String, p_fleet: Fleet, p_build_at: Callable) -> void:
	type_id = p_type
	fleet = p_fleet
	build_at = p_build_at


func _ready() -> void:
	custom_minimum_size = Vector2(420, 0)
	var role: String = str(Economy.robots[type_id].get("role", "clean"))
	_col = MachineKit.CREAM
	add_theme_stylebox_override("panel", MachineKit.plate())
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	add_child(vb)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	vb.add_child(top)
	top.add_child(BenchKit.Glyph.new(str(ROLE_ICON.get(role, "star")), 44, MachineKit.MUTED))
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_theme_constant_override("separation", 0)
	top.add_child(tv)
	var tr_row := HBoxContainer.new()
	tv.add_child(tr_row)
	_title = MachineKit.heading(tr(str(Economy.robots[type_id]["name"])), 24)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tr_row.add_child(_title)
	_tier_lbl = MachineKit.heading("", 18, MachineKit.MUTED)
	tr_row.add_child(_tier_lbl)
	_desc = MachineKit.text(tr(str(Economy.robots[type_id].get("desc", ""))), 15, MachineKit.MUTED)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(_desc)
	# Spots: crew (built / free) and Mk steps.
	_spots = VBoxContainer.new()
	_spots.add_theme_constant_override("separation", 6)
	vb.add_child(_spots)
	var cr := HBoxContainer.new()
	cr.add_theme_constant_override("separation", 12)
	_spots.add_child(cr)
	var cl: Label = MachineKit.eyebrow(tr("Working here"))
	cl.custom_minimum_size = Vector2(64, 0)
	cr.add_child(cl)
	_crew_pips = BenchKit.Pips.new(3, false, _col)
	_crew_pips.mouse_filter = Control.MOUSE_FILTER_PASS  # [focus] the row's tooltip shows over the pips too
	cr.add_child(_crew_pips)
	cr.tooltip_text = tr("Crew spots: how many robots of this kind can work at this base.")
	_crew_lbl = MachineKit.text("", 14, MachineKit.MUTED)
	_crew_lbl.clip_text = true
	_crew_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cr.add_child(_crew_lbl)
	var mr := HBoxContainer.new()
	mr.add_theme_constant_override("separation", 12)
	_spots.add_child(mr)
	var ml: Label = MachineKit.eyebrow(tr("Model"))
	ml.custom_minimum_size = Vector2(64, 0)
	mr.add_child(ml)
	_mk_pips = BenchKit.Pips.new(Economy.robot_tiers.size(), true, _col)
	_mk_pips.mouse_filter = Control.MOUSE_FILTER_PASS
	mr.add_child(_mk_pips)
	mr.tooltip_text = tr("Tier: a higher tier makes every robot of this kind work faster.")
	_mk_lbl = MachineKit.text("", 14, MachineKit.MUTED)
	_mk_lbl.clip_text = true
	_mk_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mr.add_child(_mk_lbl)
	_extra = MachineKit.text("", 14, MachineKit.MUTED)
	_extra.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_extra.visible = false
	vb.add_child(_extra)
	# Actions: Build and Upgrade, each with its cost under it.
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 12)
	vb.add_child(_actions)
	var bcol := VBoxContainer.new()
	bcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bcol.add_theme_constant_override("separation", 6)
	_actions.add_child(bcol)
	_build = Button.new()
	_build.text = tr("Build")
	_build.custom_minimum_size = Vector2(0, 44)
	MachineKit.primary(_build)
	_build.pressed.connect(_on_build)
	bcol.add_child(_build)
	_build_cost = HBoxContainer.new()
	_build_cost.alignment = BoxContainer.ALIGNMENT_CENTER
	bcol.add_child(_build_cost)
	var tcol := VBoxContainer.new()
	tcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tcol.add_theme_constant_override("separation", 6)
	_actions.add_child(tcol)
	_tier_btn = Button.new()
	_tier_btn.custom_minimum_size = Vector2(0, 44)
	MachineKit.quiet(_tier_btn)
	_tier_btn.pressed.connect(_on_tier)
	tcol.add_child(_tier_btn)
	_tier_cost = HBoxContainer.new()
	_tier_cost.alignment = BoxContainer.ALIGNMENT_CENTER
	tcol.add_child(_tier_cost)
	# Fleet upgrades of this type (Economy "bots" tab upgrades), one row each.
	_ups = VBoxContainer.new()
	_ups.add_theme_constant_override("separation", 6)
	vb.add_child(_ups)
	_ups.add_child(MachineKit.eyebrow(tr("Robot upgrades")))
	for uid: String in Economy.upgrade_order:
		if str(Economy.upgrade_defs[uid].get("robot", "")) == type_id:
			_add_up_row(uid)
	_ups.visible = not _up_rows.is_empty()
	_why = MachineKit.text("", 14, MachineKit.RED)
	_why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_why.custom_minimum_size.x = 100
	vb.add_child(_why)
	# Locked: one line and a way to the Research tab.
	_lock_row = VBoxContainer.new()
	_lock_row.add_theme_constant_override("separation", 8)
	vb.add_child(_lock_row)
	_lock_lbl = MachineKit.text("", 16, MachineKit.CREAM)
	_lock_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lock_row.add_child(_lock_lbl)
	_lock_btn = Button.new()
	_lock_btn.text = tr("Open Research")
	_lock_btn.custom_minimum_size = Vector2(0, 40)
	MachineKit.quiet(_lock_btn)
	_lock_btn.pressed.connect(func() -> void: goto_tab.emit("research"))
	_lock_row.add_child(_lock_btn)
	refresh()


func _add_up_row(uid: String) -> void:
	var u: Dictionary = Economy.upgrade_defs[uid]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_ups.add_child(row)
	var nm: Label = MachineKit.text(tr(str(Economy.robots[type_id].get("upgrades", [{}]).filter(func(x: Dictionary) -> bool: return "%s.%s" % [type_id, x.get("stat", "")] == str(u["stat"]))[0].get("name", uid))), 15, MachineKit.CREAM)
	nm.custom_minimum_size = Vector2(130, 0)
	nm.clip_text = true
	row.add_child(nm)
	var val: Label = MachineKit.text("", 14, MachineKit.MUTED)
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	val.clip_text = true
	row.add_child(val)
	var b := Button.new()
	b.custom_minimum_size = Vector2(118, 38)
	MachineKit.quiet(b)
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(func() -> void:
		if Economy.buy_upgrade(uid, 1) > 0:
			Audio.play("buy", 1.1, -4.0)
		else:
			Audio.play("buzz", 1.2, -8.0)
			Refuse.say("")  # [v9d] say why
		refresh())
	row.add_child(b)
	_up_rows.append({"id": uid, "val": val, "btn": b})


func _refresh_ups() -> void:
	for r: Dictionary in _up_rows:
		var uid: String = r["id"]
		var lv: int = GameState.level_of(uid)
		var mx: int = Economy.upgrade_max(uid)
		var unit: String = tr(str(Economy.upgrade_defs[uid].get("unit", "")))
		var now: float = Economy.stat_with_upgrade_level(uid, lv)
		var b: Button = r["btn"]
		if Economy.is_maxed(uid):
			(r["val"] as Label).text = tr("Lv %d  ·  %s%s (max)") % [lv, _num(now), unit]
			b.text = tr("Max")
			b.disabled = true
		else:
			(r["val"] as Label).text = "Lv %d%s  ·  %s → %s%s" % [lv, ("/%d" % mx) if mx > 0 else "", _num(now), _num(Economy.stat_with_upgrade_level(uid, lv + 1)), unit]
			var cost: BigNum = Economy.upgrade_cost(uid)
			var can: bool = Economy.is_unlocked(uid) and GameState.can_afford("cubes", cost)
			b.text = "+  " + Currencies.local_amount(cost.to_float())  # [planets-money] the planet's money
			b.disabled = not can
			b.tooltip_text = "" if can else tr("Need %s.") % (tr("%s more %s") % [Currencies.missing_text("cubes", cost.to_float()), Currencies.local_unit()])  # [planets-money]


static func _num(v: float) -> String:
	if absf(v - round(v)) < 0.005:
		return str(int(round(v)))
	return "%.2f" % v


func first_button() -> Button:
	return _build if _actions.visible else _lock_btn


func refresh() -> void:
	var t: int = fleet.tier_of(type_id)
	var n: int = fleet.count(type_id)
	_tier_lbl.text = Economy.tier_name(t)
	var locked: bool = not Research.robot_unlocked(type_id)
	_spots.visible = not locked
	_actions.visible = not locked
	_lock_row.visible = locked
	_tier_lbl.visible = not locked
	if locked:
		_ups.visible = false
	modulate = Color(1, 1, 1, 0.72) if locked else Color.WHITE
	if locked:
		_lock_lbl.text = Research.robot_lock_text(type_id) if Research.is_story(Research.robot_requirement(type_id)) else tr("Unlock with research: %s") % tr(str(Research.def(Research.robot_requirement(type_id)).get("name", "?")))  # [v4bots]
		_why.visible = false
		_extra.visible = false
		add_theme_stylebox_override("panel", MachineKit.plate())
		return
	# Crew spots: robots in this type's crew vs the cap (a multibot can join any crew with room).
	var crew: String = Fleet.crew_of_type(type_id)
	var cap: int = fleet.crew_cap()
	var in_crew: int = fleet.crew_size(crew)
	_crew_pips.set_counts(mini(in_crew, cap), cap)
	_crew_lbl.text = (tr("%d built  ·  full: a higher base level gives more spots") % n) if in_crew >= cap else (tr("%d built  ·  %d free") % [n, cap - in_crew])
	_mk_pips.set_counts(t + 1, Economy.robot_tiers.size())
	if str(Economy.robots[type_id].get("role", "")) == "water" and fleet.water_net and n > 0:
		var wn: WaterNet = fleet.water_net
		_extra.text = tr("Water Tanks %d / %d  ·  place them from the Command view") % [wn.tanks.size(), int(WaterNet.cfg().get("max", 6))]
		_extra.visible = true
	else:
		_extra.visible = false
	_ups.visible = not _up_rows.is_empty() and n > 0
	if _ups.visible:
		_refresh_ups()
	var why: String = fleet.build_block_reason(type_id)
	_build.text = tr("Build") if n > 0 else tr("Build first")
	_build.disabled = why != ""
	var bcost: Dictionary = {"cubes": fleet.build_cost(type_id).to_float(), "parts": fleet.build_parts(type_id).to_float()}
	_set_cost(_build_cost, bcost)
	var btip: String = why if why != "" else TipPanel.text(tr("Build one more"), tr(str(Economy.robots[type_id]["name"])), Currencies.cost_text(bcost))  # [focus]
	if _build.tooltip_text != btip:
		_build.tooltip_text = btip
	var req: Dictionary = fleet.tier_requirements(type_id)
	var tier_ok: bool = false
	if req.get("maxed", false):
		_mk_lbl.text = tr("top tier")
		_tier_btn.text = tr("Top tier")
		_tier_btn.disabled = true
		_tier_btn.tooltip_text = tr("Already at the top tier.")  # [focus]
		_set_cost(_tier_cost, {})
	else:
		var nt: Dictionary = req["next"]
		_mk_lbl.text = tr("next: x%s work speed") % str(snappedf(float(nt["mult"]), 0.1))
		_tier_btn.text = tr("Upgrade to %s") % tr(str(nt["name"]))
		tier_ok = bool(req["ok"]) and n > 0
		_tier_btn.disabled = not tier_ok
		_set_cost(_tier_cost, {"cubes": (req["cost"] as BigNum).to_float(), "parts": (req["parts"] as BigNum).to_float()})
		# [focus] Enabled: what it does and the price; disabled: why (or that one must be built first).
		var ttip: String = TipPanel.text(_tier_btn.text, tr("Every robot of this kind works faster."), Currencies.cost_text({"cubes": (req["cost"] as BigNum).to_float(), "parts": (req["parts"] as BigNum).to_float()}))
		if not tier_ok:
			ttip = tr("Build one first.") if n == 0 else str(req["reason"])
		if _tier_btn.tooltip_text != ttip:
			_tier_btn.tooltip_text = ttip
	# One short line on what blocks the Build (crew full, short of parts / cubes).
	_why.text = why
	_why.visible = why != ""


## The price under a button, in the quiet machine look (FabricatorPanel.cost_row).
func _set_cost(box: HBoxContainer, cost: Dictionary) -> void:
	var sig: String = JSON.stringify(cost) + str(GameState.can_afford("cubes", BigNum.from_float(float(cost.get("cubes", 0.0)))))
	if str(box.get_meta("sig", "")) == sig:
		return
	box.set_meta("sig", sig)
	for c: Node in box.get_children():
		box.remove_child(c)
		c.queue_free()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	if not cost.is_empty():
		box.add_child(FabricatorPanel.cost_row(cost))


func _on_build() -> void:
	if fleet.build(type_id, build_at.call()) == null:
		Audio.play("buzz", 1.2, -8.0)
		Refuse.say("")  # [v9d] say why
	refresh()


func _on_tier() -> void:
	if fleet.upgrade_tier(type_id):
		Audio.play("buy", 0.9, -2.0)
	else:
		Audio.play("buzz", 1.2, -8.0)
		Refuse.say("")  # [v9d] say why
	refresh()

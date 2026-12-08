class_name HubPanel
extends HBoxContainer
## Workbench "Hub" tab. [ui2] Left: one big card for the next hub level (what it is, what it
## gives you, the cost in Parts and cubes, a big Upgrade button, the level spots). Right: the
## smaller things built at the hub (Air Scrubbers, bale stations, the Telescope).
## [machines2] MachineKit detail (docs/MACHINE_SCREENS.md): "Base level 2 → 3" over the next
## level's name, one sentence, what you get, the cost and the one amber Upgrade button, which says
## what is missing when it can't be pressed; the side column's buttons are quiet and say why too.

## Height of the scrolling side column (fits the workbench at 1280x800 and 110% UI scale).
const SIDE_H: float = 460.0

var hub: Hub
## [ui3] Only the next-level card (the Upgrades tab's Base section).
var hero_only: bool = false
var _lv_pips: BenchKit.Pips
var _lv_lbl: Label
var _name: Label
var _desc: Label
var _gains: VBoxContainer
var _gain_sig: String = ""
var _cost: BenchKit.CostRow
var _btn: Button
var _hero: PanelContainer
var _now: Label
var _scrub: Label
var _scrub_name: Label  # [machines2] "Air Scrubber" over its one plain line
var _scrub_n: Label  # "0 / 6"
var _scrub_cost: BenchKit.CostRow
var _scrub_btn: Button
var _stations: StationsPanel  # [stations]
var _scope: TelescopePanel  # [scope]
var _yard: YardBuildsPanel  # [camp]


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# --- The next level: one clear card ---------------------------------------------------
	var hc: Array = BenchKit.card(MachineKit.SEAM, 400)  # [machines2] painted steel, no lit edge
	_hero = hc[0]
	_hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hero.size_flags_stretch_ratio = 1.1
	_hero.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add_child(_hero)
	var hv: VBoxContainer = hc[1]
	hv.add_theme_constant_override("separation", 12)
	var lr := HBoxContainer.new()
	lr.add_theme_constant_override("separation", 12)
	hv.add_child(lr)
	_lv_lbl = BenchKit.caps("")
	_lv_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lr.add_child(_lv_lbl)
	_lv_pips = BenchKit.Pips.new(5, true, MachineKit.AMBER)
	lr.add_child(_lv_pips)
	_name = MachineKit.heading("", 32)  # [machines]
	hv.add_child(_name)
	_desc = BenchKit.body("", UITheme.MUTED)
	hv.add_child(_desc)
	hv.add_child(MachineKit.eyebrow(tr("What you get")))
	_gains = VBoxContainer.new()
	_gains.add_theme_constant_override("separation", 6)
	hv.add_child(_gains)
	hv.add_child(BenchKit.spacer(4))
	_cost = BenchKit.CostRow.new(28, 26)
	_cost.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_child(_cost)
	_btn = BenchKit.big_button(tr("Upgrade"))
	_btn.custom_minimum_size.y = 64
	MachineKit.primary(_btn)  # [machines2]
	_btn.add_theme_font_size_override("font_size", 23)
	_btn.pressed.connect(_on_upgrade)
	hv.add_child(_btn)
	_now = MachineKit.text("", 14, MachineKit.MUTED)
	_now.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(_now)
	if hero_only:  # [ui3] the Upgrades tab shows just the level card; buildings live in the Build tab
		refresh()
		return
	# --- Built at the hub -----------------------------------------------------------------
	# The side column scrolls on its own, so the level card always stays in view.
	var side_sc := ScrollContainer.new()
	side_sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side_sc.custom_minimum_size = Vector2(0, SIDE_H)
	side_sc.follow_focus = true
	add_child(side_sc)
	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 14)
	side_sc.add_child(side)
	var sc: Array = BenchKit.card()
	side.add_child(sc[0])
	var sv: VBoxContainer = sc[1]
	var sh := HBoxContainer.new()
	sh.add_theme_constant_override("separation", 10)
	sv.add_child(sh)
	_scrub_name = MachineKit.heading("", 19)
	_scrub_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.add_child(_scrub_name)
	_scrub_n = MachineKit.tag("", MachineKit.MUTED)
	_scrub_n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh.add_child(_scrub_n)
	_scrub = MachineKit.text("", 15, MachineKit.MUTED)
	_scrub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scrub.custom_minimum_size.x = 160
	sv.add_child(_scrub)
	var sr := HBoxContainer.new()
	sr.add_theme_constant_override("separation", 12)
	sv.add_child(sr)
	_scrub_btn = BenchKit.soft_button(tr("Build Air Scrubber"))
	MachineKit.quiet(_scrub_btn)  # [machines2] one amber button per screen: the level card's
	_scrub_btn.pressed.connect(func() -> void:
		if hub.build_scrubber():
			Audio.play("buy", 1.0, -2.0)
		else:
			Audio.play("buzz", 1.2, -8.0)
			Refuse.say("")  # [v9d] say why
		refresh())
	sr.add_child(_scrub_btn)
	_scrub_cost = BenchKit.CostRow.new(20, 18)
	sr.add_child(_scrub_cost)
	# [stations] Conveyor / auto-baler / recycler section (ui/stations_panel.gd).
	var stc: Array = BenchKit.card()
	side.add_child(stc[0])
	_stations = StationsPanel.new()
	(stc[1] as VBoxContainer).add_child(_stations)
	for g: Node in _stations.find_children("*", "GridContainer", true, false):
		(g as GridContainer).columns = 1  # one column beside the level card
	for b: Node in _stations.find_children("*", "Button", true, false):
		(b as Button).custom_minimum_size.x = 0.0  # fits beside the level card at 125% UI scale
		(b as Button).clip_text = true
		(b as Button).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	# [scope] The Telescope (ui/telescope_panel.gd).
	var tc: Array = BenchKit.card()
	side.add_child(tc[0])
	_scope = TelescopePanel.new()
	(tc[1] as VBoxContainer).add_child(_scope)
	# [camp] trash bin, radio, nursery (ui/yard_builds_panel.gd)
	var yc: Array = BenchKit.card()
	side.add_child(yc[0])
	_yard = YardBuildsPanel.new()
	(yc[1] as VBoxContainer).add_child(_yard)
	refresh()


func first_button() -> Button:
	return _btn


func _on_upgrade() -> void:
	if hub.upgrade():
		Audio.play("buy", 0.9, -2.0)
		Audio.play("fanfare", 1.0, -8.0)
		EventBus.ui_modal_changed.emit(false)
	else:
		Audio.play("buzz", 1.2, -8.0)
		Refuse.say("")  # [v9d] say why
	refresh()


static func cost_text(cost: Dictionary, mult: float = 1.0) -> String:
	# [money] Only cubes / parts / seeds; legacy keys are folded at their rates.
	var parts: Array[String] = []
	var f: Dictionary = Currencies.fold(cost)
	for k: String in Currencies.IDS:
		if float(f.get(k, 0.0)) <= 0.0:
			continue
		var need := BigNum.from_float(float(f[k]) * mult)
		var have: BigNum = GameState.get_currency(k)
		parts.append(L10nFmt.amount(k, need.to_float()) + ("" if have.gte(need) else TranslationServer.translate(" (have %s)") % Currencies.have(k)))
	return ",  ".join(parts)


## [ui2] What reaching hub level `lv` gives, one short line each (sell bonus, robot spots, and the
## things that open at that level).
static func level_gains(h: Hub, lv: int) -> Array[String]:
	var out: Array[String] = []
	var nd: Dictionary = h.level_def(lv)
	var pd: Dictionary = h.level_def(lv - 1)
	var s_new: int = int(round(float(nd.get("bonus", {}).get("sell_mult", 0.0)) * 100.0))
	var s_old: int = int(round(float(pd.get("bonus", {}).get("sell_mult", 0.0)) * 100.0))
	if s_new > s_old:
		out.append(TranslationServer.translate("Bales sell for +%d%% (now +%d%%)") % [s_new, s_old])
	var per: int = int(Economy.robot_cfg.get("crew_cap", {}).get("per_level", 2))
	if per > 0:
		out.append(TranslationServer.translate("+%d robot spots in every crew") % per)
	var sd: Dictionary = h.scrubber_def()
	if int(sd.get("requires_level", 2)) == lv:
		out.append(TranslationServer.translate("Air Scrubbers: clear the dusty sky"))
	var st: Stations = Stations.of(h) if h.is_inside_tree() else null
	if st:
		for id: String in ["conveyor", "auto_baler", "recycler"]:
			if int(st.def(id).get("requires_level", 0)) == lv:
				out.append(TranslationServer.translate("Unlocks the %s") % TranslationServer.translate(str(st.def(id).get("name", id))))
	if lv == LockerPanel.HUB_LEVEL:
		out.append(TranslationServer.translate("Opens the Locker: style Lumi and your robots"))
	if lv == 5:
		out.append(TranslationServer.translate("A launch pad: rockets to the next district"))
	return out


func refresh() -> void:
	if hub == null:
		return
	var max_lv: int = (hub.data.get("levels", []) as Array).size()
	_lv_pips.set_counts(hub.level, max_lv)
	var cur: Dictionary = hub.level_def(hub.level)
	var nxt: Dictionary = hub.level_def(hub.level + 1)
	_now.text = tr("Now: level %d, %s. Bales sell for +%d%%.") % [hub.level, tr(str(cur.get("name", ""))), int(round(hub.sell_mult() * 100.0))]
	if nxt.is_empty():
		_lv_lbl.text = tr("Base level %d  ·  fully built") % hub.level
		_name.text = tr(str(cur.get("name", "")))
		_desc.text = tr(str(cur.get("desc", "")))
		_set_gains([tr("Every base level is built.")])
		_cost.set_cost({}, " ")
		_btn.text = tr("Fully built")
		_btn.disabled = true
	else:
		_lv_lbl.text = tr("Base level %d → %d") % [hub.level, hub.level + 1]  # [machines2] Now → Next
		_name.text = tr(str(nxt["name"]))
		_desc.text = tr(str(nxt.get("desc", "")))
		_set_gains(level_gains(hub, hub.level + 1))
		var c: Dictionary = nxt.get("cost", {})
		_cost.set_cost(c)
		var ok: bool = Hub.can_pay(c)
		var need: String = ListDetail.need_text(c)  # [machines2] the button says why it can't be pressed
		_btn.text = tr("Upgrade to level %d") % (hub.level + 1) if ok else (need if need != "" else tr("Not enough yet"))
		_btn.disabled = not ok
		if not Demo.can_raise_base(hub.level):  # [steam] demo cap: the button opens the end-of-demo screen
			_desc.text = Demo.base_cap_text()
			_btn.text = tr("Continue in the full game")
			_btn.disabled = false
	if hero_only:
		return
	# Air Scrubbers.
	var sd: Dictionary = hub.scrubber_def()
	var locked: bool = hub.level < int(sd.get("requires_level", 2))
	var maxed: bool = hub.scrubbers >= int(sd.get("max", 6))
	var line2: String
	if locked:
		line2 = tr("Opens at base level %d.") % int(sd.get("requires_level", 2))
	elif maxed:
		line2 = tr("All built.")
	else:
		line2 = tr(str(sd.get("desc", "")))
	_scrub_name.text = tr(str(sd.get("name", "")))
	_scrub_n.text = "%d / %d" % [hub.scrubbers, int(sd.get("max", 6))]
	_scrub.text = line2
	var sdc: Dictionary = (sd.get("cost", {}) as Dictionary).duplicate()
	for k: String in sdc:
		sdc[k] = float(sdc[k]) * hub.scrubber_cost_mult()
	var poor: bool = not Hub.can_pay(sd.get("cost", {}), hub.scrubber_cost_mult())
	var why: String = ListDetail.need_text(sdc) if poor and not locked and not maxed else ""  # [machines2] say why
	_scrub_btn.text = tr("All built") if maxed else (why if why != "" else tr("Build Air Scrubber"))
	_scrub_btn.disabled = locked or maxed or poor
	_scrub_cost.set_cost({} if locked or maxed else sdc, " ")
	if _stations:  # [stations]
		_stations.refresh()
		(_stations.get_parent().get_parent() as Control).visible = _stations.visible
	if _scope:  # [scope]
		_scope.refresh()
		(_scope.get_parent().get_parent() as Control).visible = false  # [camp2] built from the BUILD list
	if _yard:  # [camp]
		_yard.refresh()


func _set_gains(lines: Array[String]) -> void:
	var sig: String = "|".join(lines)
	if sig == _gain_sig:
		return
	_gain_sig = sig
	for c: Node in _gains.get_children():
		_gains.remove_child(c)
		c.queue_free()
	for l: String in lines:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var dot: Label = MachineKit.heading("+", 20, MachineKit.OLIVE)
		row.add_child(dot)
		row.add_child(MachineKit.text(l, 15, MachineKit.CREAM))
		_gains.add_child(row)

class_name UpgradesScreen
extends CanvasLayer
## One place for every upgrade. [ui2] Seven tabs: Lumi, Bots, Hub, Research, Rockets, Requests and
## the Locker (Lumi's and the robots' looks; opens at hub level 3). Bigger text, one card style
## (ui/bench_kit.gd), costs shown with the currency icons, controller tab switching.
## Tabs can be gated by other systems: UpgradesScreen.set_tab_gate("contracts", func() -> bool)
## (a gated tab shows a lock and its hint until the gate opens).

signal closed

# l10n:begin
const TABS: Array[Dictionary] = [
	{"id": "patch", "name": "Upgrades"},  # [ui3] [ui6] everything with levels or tiers: Lumi, Base, Machines, Glim, Rocket
	{"id": "build", "name": "Build"},  # [ui3] [ui6] one-time buildings (HubBuilds): Yard, Machines, Story
	{"id": "bots", "name": "Robots"},
	{"id": "research", "name": "Research"},
	{"id": "contracts", "name": "Requests"},  # [money] contracts + world events (onboard gate)
]  # [ui6] the Locker is a yard build now (systems/camp/locker_cabinet.gd), not a tab
# l10n:end
## [ui2] Old tab ids (dev hooks, other branches) and where they went.
const TAB_ALIASES: Dictionary = {"upgrades": "patch", "cosmetics": "patch", "builder": "patch", "locker": "patch", "trade": "bots", "hub": "patch", "rockets": "patch"}  # [ui3] Hub and Rockets folded into Upgrades  # [qafix] "upgrades" is the Upgrades tab (id patch)
const TAB_FONT: int = 18

## [v10pace] Owner: "Make the bot bay another thing like the tool bench. seperate from other stuff."
## Tabs that are not on the workbench: each is a machine's own screen (the Bot Bay: systems/camp/
## bot_bay.gd), this same class with `solo` set to the tab: its title, no tab row, one list.
const SOLO_TABS: Dictionary = {"bots": "BOT BAY"}  # l10n

## [ui2] id -> Callable() -> bool. A tab whose gate returns false is locked (see set_tab_gate).
static var _gates: Dictionary = {}
static var _gate_hints: Dictionary = {}


## Locks a tab until `open_fn` returns true; `hint` says how to open it (shown on the tab).
static func set_tab_gate(id: String, open_fn: Callable, hint: String = "") -> void:
	_gates[id] = open_fn
	_gate_hints[id] = hint


static func clear_tab_gate(id: String) -> void:
	_gates.erase(id)
	_gate_hints.erase(id)


static func tab_open(id: String) -> bool:
	var g: Variant = _gates.get(id)
	return not (g is Callable and (g as Callable).is_valid()) or bool((g as Callable).call())


## [ui2] data/workbench.json: when each tab appears (any condition). Opened tabs stay open.
static var _tab_cfg: Dictionary = {}


static func tab_conditions(id: String) -> Array:
	if _tab_cfg.is_empty():
		_tab_cfg = Economy.read_json("res://data/workbench.json").get("tabs", {})
	return _tab_cfg.get(id, [["always"]])


static func _cond_ok(c: Array, w: Node) -> bool:
	return cond_ok(c, w)


## [v1guide] One workbench.json condition (tabs and bench tiers): see the file's _doc.
static func cond_ok(c: Array, w: Node) -> bool:
	match str(c[0]):
		"always":
			return true
		"bench_tier":  # [v1guide] the workbench's own tier (ui/bench_tiers.gd)
			return BenchTiers.tier() >= int(c[1])
		"tower":  # [v1guide] the signal tower's tier
			return SignalTower.tier() >= int(c[1])
		"earned":
			return BigNum.from_serialized(GameState.stats.get("cubes_earned_total", [0.0, 0])).to_float() >= float(c[1])
		"stat":
			var v: Variant = GameState.stats.get(str(c[1]), 0.0)
			return (v is float or v is int) and float(v) >= float(c[2])
		"hub_level":
			var lv: int = int(GameState.world.get("hub_level", 1))
			if w and w.get("hub") != null:
				lv = maxi(lv, int(w.hub.level))
			return lv >= int(c[1]) or Achievements.best_hub_level() >= int(c[1])
		"flag":
			return bool(GameState.flags.get(str(c[1]), false))
		"builds":  # [ui3] something to build, or something built (camp2's HubBuilds)
			return BuildPanel.has_content(w if w else (Engine.get_main_loop() as SceneTree).current_scene)
	return false


## [ui2] Whether a tab is shown at all: a code gate (set_tab_gate) if one is set, else the data.
static func tab_visible(id: String, w: Node = null) -> bool:
	if id in SOLO_TABS:  # [v10pace] never a workbench tab: it is a machine's own screen
		return false
	if DevHooks.has("bench-all"):
		return true
	# A finished hull unlocks this section even if the local yard has no
	# wake history. Check it before trusting a cached Windpump unlock.
	if id == "rockets" and not RocketTiers.can_refit():
		return false
	if _gates.has(id):
		return tab_open(id)
	if not BenchTiers.tab_open(id):  # [v1guide] Bots, Research, Requests: a workbench tier opens them
		return false
	if id == "contracts" and not Contracts.unlocked():  # [onboard] the board opens later (base 3, 45 min)
		return false
	var seen: Array = GameState.flags.get("bench_tabs", [])
	if id in seen:
		return true
	for c: Variant in tab_conditions(id):
		if c is Array and _cond_ok(c, w):
			seen.append(id)
			GameState.flags["bench_tabs"] = seen
			return true
	return false

var is_open: bool = false
var _root: Control
var _grid: GridContainer
var _frame: MarginContainer  # [ui7] the floating frame (ui/holo_frame.gd)
var _list_host: VBoxContainer
var _page: PanelContainer
var _hidden_hud: Array[CanvasLayer] = []
var _cards: Array[UpgradeCard] = []
var _currency: Label
var _parts_lbl: Label  # [money] the other two currencies, small, next to cubes
var _seeds_lbl: Label
var _tab_buttons: Array[Button] = []
var _tabs_row: HBoxContainer
var _tab: String = "patch"
var _refresh_t: float = 0.0
var _trade_t: float = 0.0
var _close_btn: Button
var _robot_cards: Array[RobotCard] = []
var fleet: Fleet
var _panel: Control  # [ui2] the single-panel tab's panel (focus target)
var _hub_panel: HubPanel
var hub: Hub
var _alloc: AllocationBoard
var build_at: Callable = func() -> Vector3: return Vector3.ZERO
## [v10pace] "" = the workbench; a SOLO_TABS id = that machine's own screen (set before _ready).
var solo: String = ""
var _first_bay_open := true
var _offered_crew_tool := false
var _offered_sale_tool := false


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DevHooks.has("tab"):
		_tab = DevHooks.get_s("tab", "patch")
	_tab = str(TAB_ALIASES.get(_tab, _tab))
	if solo != "":
		_tab = solo
	elif _tab in SOLO_TABS:
		_tab = "patch"
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)
	# [ui7] Not full screen: floating glass modules (header, tabs, list, detail) with gaps where
	# the world shows through, a light vignette instead of a dim (ui/holo_frame.gd).
	_root.add_child(HoloFrame.vignette())
	_frame = MarginContainer.new()
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_frame)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", MachineKit.GAP)
	_frame.add_child(vb)
	# [machines] One painted plate on top: the machine's name with its paint stroke, the wallet and
	# Close on the first line, the tabs (cream label = open) on the second (docs/MACHINE_SCREENS.md).
	var hm: PanelContainer = MachineKit.panel(12)
	vb.add_child(hm)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", 10)
	hm.add_child(hv)
	var header := HBoxContainer.new()
	hv.add_child(header)
	header.add_theme_constant_override("separation", 8)
	header.add_child(MachineKit.header(tr(str(SOLO_TABS[solo])) if solo != "" else tr("WORKBENCH"), BenchBots.subtitle() if solo == "bots" else "", "botbay" if solo == "bots" else "workbench"))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	# [money] [ui2] The currencies, same icons and size: cubes, parts ([v13goals] no seeds).
	for cur: String in Currencies.IDS:
		var ci := CurrencyIcon.new(cur, 20.0, MachineKit.CREAM)  # [g7] one ink for the counters
		ci.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		header.add_child(ci)
		var l: Label = MachineKit.text("0", 20, MachineKit.CREAM, MachineKit.head_font())
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		header.add_child(l)
		match cur:
			"cubes": _currency = l
			"parts": _parts_lbl = l
			_: _seeds_lbl = l
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(14, 0)
		header.add_child(gap)
	var close := Button.new()
	Settings.bind_text(close, func() -> String: return tr("Close  [%s]") % Settings.glyph("open_upgrades"))  # [deck]
	close.custom_minimum_size = Vector2(120, 36)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	MachineKit.quiet(close)
	close.pressed.connect(close_screen)
	_close_btn = close
	header.add_child(close)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	hv.add_child(tabs)
	tabs.visible = solo == ""  # [v10pace] a machine's own screen has one list and no tabs
	for t: Dictionary in TABS:
		var b := Button.new()
		b.text = tr(str(t["name"]))
		b.add_theme_font_size_override("font_size", TAB_FONT)  # [ui2] bigger, readable tabs
		b.pressed.connect(_set_tab.bind(str(t["id"])))
		b.custom_minimum_size = Vector2(104, 34)
		b.clip_text = true  # [vqa] long German / pseudo tab names never widen the panel ...
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS  # ... [machines2] and _fit_tabs sizes them so nothing is cut
		b.tooltip_text = b.text
		b.focus_mode = Control.FOCUS_NONE
		tabs.add_child(b)
		_tab_buttons.append(b)
	_style_tabs()
	var tsp := Control.new()
	tsp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(tsp)
	tabs.add_child(PromptLabel.new("{ui_tab_prev}{ui_tab_next}", 13))  # [deck] tab-switch glyphs
	_tabs_row = tabs
	tabs.resized.connect(_fit_tabs)
	# [ui7] List tabs bring their own list + detail modules; the others sit on one glass page.
	_list_host = VBoxContainer.new()
	_list_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_list_host)
	_page = MachineKit.panel(14)
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_page)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true  # [deck] D-pad focus scrolls the grid
	_page.add_child(scroll)
	_grid = GridContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL  # [machines2] the Requests page's foot line sits at the bottom
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	# [machines2] When the page has to scroll (Requests at a big interface scale) its content
	# steps clear of the scroll bar instead of running under it.
	var gpad := MarginContainer.new()
	gpad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gpad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gpad.add_theme_constant_override("margin_right", 0)
	scroll.add_child(gpad)
	gpad.add_child(_grid)
	var vbar: VScrollBar = scroll.get_v_scroll_bar()
	vbar.visibility_changed.connect(func() -> void:
		gpad.add_theme_constant_override("margin_right", 12 if vbar.visible else 0))
	_populate()
	_root.resized.connect(_relayout)
	_relayout()
	_root.visible = false
	if DevHooks.has("open-bench") and solo == "":  # [v7look] dev: opens the workbench S wall seconds in (shots; --tab, --bench-all)
		_dev_open_bench.call_deferred()
	if DevHooks.has("bench-report") and solo == "":  # [v1guide] dev: print the tabs and rows every N game seconds
		var t := Timer.new()
		t.wait_time = maxf(1.0, DevHooks.get_f("bench-report", 20.0))
		t.autostart = true
		t.timeout.connect(print_report)
		add_child(t)


## Deferred from _ready (--open-bench) as a method: the engine drops it if this node is freed first (tests/test_deferred_calls.gd).
func _dev_open_bench() -> void:
	await DevHooks.wait_wall(DevHooks.get_f("open-bench", 100.0))
	if is_inside_tree() and not is_open:
		open_screen()


## [v1guide] Dev (--bench-report[=S]): the open tabs and every row of the list tabs, in order.
func print_report() -> void:
	var w: Node = fleet.world if fleet else null
	var tabs: Array[String] = []
	for t: Dictionary in TABS:
		if tab_visible(str(t["id"]), w):
			tabs.append(str(t["id"]))
	print("[bench] t=%.0fs tier=%d cubes=%s parts=%s tabs=%s fleet=%s" % [float(GameState.stats.get("time_played", 0.0)), BenchTiers.tier(),
		Settings.fmt(GameState.get_currency("cubes")), Settings.fmt(GameState.get_currency("parts")), ",".join(tabs), str(w != null)])
	for tid: String in ["patch", "build"]:
		if not (tid in tabs):
			continue
		var rows: Array = BenchLists.upgrades(w) if tid == "patch" else BenchLists.builds(w)
		var names: Array[String] = []
		for r: Dictionary in rows:
			names.append("%s:%s(%s)" % [str(r.get("cat", "")), str(r.get("id", "")), str(r.get("state", ""))])
		print("[bench]   %s: %s" % [tid, "  ".join(names)])


func _populate() -> void:
	for host: Node in [_grid, _list_host]:
		for c: Node in host.get_children():
			host.remove_child(c)  # [ui2] out of the tree now: no focus neighbours into a dying tab
			c.queue_free()
	var listed: bool = tab_open(_tab) and _tab in ["patch", "build", "research", "bots"]
	_list_host.visible = listed
	_page.visible = not listed
	_cards.clear()
	_robot_cards.clear()
	_panel = null
	_alloc = null
	var w: Node = fleet.world if fleet else null
	if not tab_open(_tab):  # [ui2] a gated tab: say how it opens
		_grid.columns = 1
		var c: Array = BenchKit.card(MachineKit.SEAM)
		_grid.add_child(c[0])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		(c[1] as VBoxContainer).add_child(row)
		row.add_child(BenchKit.Glyph.new("lock", 40, MachineKit.MUTED))
		row.add_child(BenchKit.body(str(_gate_hints.get(_tab, "")) if str(_gate_hints.get(_tab, "")) != "" else tr("Not open yet. Keep playing."), MachineKit.CREAM, 20))
		return
	if _tab == "contracts":  # [events] contracts board + token shop
		_grid.columns = 1
		var cnp := ContractsPanel.new()
		cnp.world = w
		_grid.add_child(cnp)
		_panel = cnp
		return
	if _tab in ["patch", "build", "research", "bots"]:  # [ui6] [ui7] one list + one detail panel (ui/list_detail.gd)
		_grid.columns = 1
		var ld := ListDetail.new()
		ld.world = w
		match _tab:
			"patch":
				ld.provider = func() -> Array: return BenchLists.upgrades(w)
				ld.categories = BenchLists.UPGRADE_CATS
				# [v10ui] Critic 18: "INSTALLED 6 / 135" and "BUILT 1" were numbers with no meaning
				# for a child; each row shows its own level, so the corner stays empty here.
			"build":
				ld.provider = func() -> Array: return BenchLists.builds(w)
				ld.categories = BenchLists.BUILD_CATS
			"bots":  # [ui7] Build / Tiers / Fleet / Fabricator (ui/bench_bots.gd)
				var fl: Fleet = fleet
				var ba: Callable = build_at
				ld.provider = func() -> Array: return BenchBots.rows(fl, ba)
				ld.categories = BenchBots.CATS
				ld.counter = func() -> String: return BenchBots.counter(fl)
			"research":
				ld.provider = BenchLists.research
				ld.categories = BenchLists.research_cats()
				ld.counter = BenchLists.research_counter
		if _tab != "bots":  # [machines2] what opens more, under a short list (the Bot Bay says its own)
			var tab_id: String = _tab
			ld.foot = func(cat: String, rows: Array) -> String: return BenchLists.foot_text(tab_id, cat, rows, w)
		ld.modules = true  # [ui7] list and detail float as their own glass modules
		_list_host.add_child(ld)
		_panel = ld
		return
	_relayout()
	# [ui7] The Bots tab is a list + detail (ui/bench_bots.gd); orbC's Fabricator panel is its
	# "Fabricator" category's detail now.
	for id: String in Economy.upgrade_order:
		if str(Economy.upgrade_defs[id].get("tab", "patch")) != _tab or _tab == "bots":  # [ui2] bot upgrades live on their RobotCard
			continue
		var rs: String = str(Economy.upgrade_defs[id].get("requires_station", ""))
		if rs != "" and not Stations.built_in_state(rs):
			continue  # [camp] machine upgrades only show once the machine stands in the yard
		var card := UpgradeCard.new(id)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.bought.connect(func(_i: String, _n: int) -> void: _refresh_all())
		_grid.add_child(card)
		_cards.append(card)
	_relayout.call_deferred()  # [deck] again once the cards' minimum widths are known


func _set_tab(id: String) -> void:
	id = str(TAB_ALIASES.get(id, id))
	if id == _tab or solo != "" or id in SOLO_TABS:  # [v10pace]
		return
	_tab = id
	_close_btn.focus_neighbor_bottom = NodePath()  # [ui2] the old tab's buttons are going away
	_focus_sig = ""
	_style_tabs()
	Audio.play("click", 1.1, -8.0)
	_populate()
	_trade_t = 0.0
	_refresh_all()
	_focus_default.call_deferred()


## Highlights the active tab button (same amber "on" style as the Codex tabs).
func _style_tabs() -> void:
	for i: int in mini(TABS.size(), _tab_buttons.size()):
		var on: bool = TABS[i]["id"] == _tab
		var b: Button = _tab_buttons[i]
		var tid: String = str(TABS[i]["id"])
		# [GF-158] Owner (11 Dec): "Locked tabs show a lock and can't be opened." Every workbench tab
		# is on the row from the start; a shut one is faint, has a lock and says what opens it.
		var open_: bool = on or tab_visible(tid, fleet.world if fleet else null)
		b.visible = not (tid in SOLO_TABS)
		b.disabled = not open_
		b.tooltip_text = tr(str(TABS[i]["name"])) if open_ else "%s: %s" % [tr(str(TABS[i]["name"])), tab_lock_reason(tid)]
		# [machines] The open tab is the cream label with dark ink, the rest are plain text.
		MachineKit.tab(b, on)
		b.add_theme_font_size_override("font_size", TAB_FONT)
		_lock_tab(b, not open_)
	_fit_tabs()


## [GF-158] Why a workbench tab is still shut, in words the player can act on.
static func tab_lock_reason(id: String) -> String:
	if _gates.has(id):
		var h: String = str(_gate_hints.get(id, ""))
		return h if h != "" else TranslationServer.translate("Not yet. Keep playing.")
	if not BenchTiers.tab_open(id):
		return TranslationServer.translate("Upgrade the workbench")
	return TranslationServer.translate("Not yet. Keep playing.")


const LOCK_PX: float = 14.0


## [GF-158] A shut tab: a small faint lock left of its name, and room for it.
func _lock_tab(b: Button, locked: bool) -> void:
	var g: Control = b.get_node_or_null("Lock") as Control
	if locked and g == null:
		g = BenchKit.Glyph.new("lock", LOCK_PX, MachineKit.FAINT)
		g.name = "Lock"
		g.set_anchors_preset(Control.PRESET_CENTER_LEFT)
		g.position = Vector2(8.0, -LOCK_PX * 0.5)
		b.add_child(g)
	if g:
		g.visible = locked
	if locked:
		var sb: StyleBox = b.get_theme_stylebox("disabled").duplicate()
		sb.content_margin_left += LOCK_PX + 4.0
		b.add_theme_stylebox_override("disabled", sb)


## [machines2] Every tab shows its whole name: each is as wide as its name (at least 104 px), and
## when the row is too narrow for that (French, German at UI 1.5) the names step down to 14 px.
func _fit_tabs() -> void:
	if _tabs_row == null or _tab_buttons.is_empty():
		return
	var shown: Array[Button] = []
	for b: Button in _tab_buttons:
		if b.visible:
			shown.append(b)
	if shown.is_empty():
		return
	var room: float = _tabs_row.size.x
	var other: float = 0.0  # the glyphs and the gaps
	for c: Node in _tabs_row.get_children():
		if c is Control and (c as Control).visible and not (c is Button):  # the row holds only the tab buttons, a spacer and the glyphs
			other += (c as Control).get_combined_minimum_size().x
	other += float(_tabs_row.get_theme_constant("separation")) * float(shown.size() + 1)
	var font: Font = shown[0].get_theme_font("font")
	var pad: float = shown[0].get_theme_stylebox("normal").get_minimum_size().x + 6.0
	var px: int = TAB_FONT
	var widths: Array[float] = []
	while true:
		widths.clear()
		var total: float = other
		for b: Button in shown:
			var w: float = maxf(font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + pad + (LOCK_PX + 4.0 if b.disabled else 0.0), 104.0 if px == TAB_FONT else 72.0)  # [GF-158] room for a shut tab's lock
			widths.append(w)
			total += w
		if total <= room or px <= 14 or room <= 1.0:
			break
		px -= 1
	for i: int in shown.size():
		var b: Button = shown[i]
		if b.get_theme_font_size("font_size") != px:
			b.add_theme_font_size_override("font_size", px)
		if absf(b.custom_minimum_size.x - widths[i]) > 0.5:
			b.custom_minimum_size.x = widths[i]

## Gives controller/keyboard players a focused control on every tab. The old tab's children are
## only queue_freed, so freed or queued nodes are skipped.
func _focus_default() -> void:
	if not is_open:
		return
	_wire_focus()
	var target: Control = null
	if not _cards.is_empty() and is_instance_valid(_cards[0]):
		target = _cards[0].first_button()
	elif not _robot_cards.is_empty() and is_instance_valid(_robot_cards[0]):
		target = _robot_cards[0].first_button()
	elif is_instance_valid(_panel) and not _panel.is_queued_for_deletion() and _panel.has_method("first_button"):  # [ui2]
		target = _panel.call("first_button") as Control
	if target == null or not _focusable(target, true):
		target = _first_focusable(_list_host if _list_host.visible else _grid, false)  # [ui7]
	if target == null or (target is BaseButton and (target as BaseButton).disabled):
		target = _close_btn  # [ui6] a disabled button can't take focus: Close, not nothing
	if target:
		target.grab_focus()


## [deck] Card grids get explicit D-pad neighbours (Godot's search misses other cards).
var _focus_sig: String = ""


func _wire_focus() -> void:
	if not _tab.is_empty():  # [ui3] [ui6] [ui7] every tab is a list that links its own rows
		return
	var sig: String = FocusGrid.signature(_grid) + "|%d" % _grid.columns
	if sig != _focus_sig:
		_focus_sig = sig
		FocusGrid.wire(_grid, _close_btn)
		var first: Control = FocusGrid._focusables(_grid)[0] if not FocusGrid._focusables(_grid).is_empty() else null
		if first:
			_close_btn.focus_neighbor_bottom = _close_btn.get_path_to(first)


func _focusable(c: Control, allow_disabled: bool) -> bool:
	if not is_instance_valid(c) or c.is_queued_for_deletion() or not c.is_visible_in_tree():
		return false
	if c.focus_mode == Control.FOCUS_NONE:
		return false
	return allow_disabled or not (c is BaseButton and (c as BaseButton).disabled)


func _first_focusable(root: Node, allow_disabled: bool) -> Control:
	for child: Node in root.get_children():
		if child.is_queued_for_deletion():
			continue
		if child is Control and _focusable(child as Control, allow_disabled):
			return child as Control
		var f: Control = _first_focusable(child, allow_disabled)
		if f:
			return f
	return null


func _relayout() -> void:
	HoloFrame.fit_margins(_frame, _root.size)  # [ui7]
	# Single-panel tabs fill the width; only card grids reflow.
	if not _grid.get_children().any(func(c: Node) -> bool: return c is UpgradeCard or c is RobotCard):  # [ui7] every tab is one panel now
		_grid.columns = 1
		return
	var w: float = _root.size.x - 110.0
	# [deck] Never more columns than the widest card allows (no clipping at 1280x800 / 110%).
	var min_w: float = 420.0 if _tab == "bots" else 350.0
	for c: Node in _grid.get_children():
		if c is Control and not c.is_queued_for_deletion():
			min_w = maxf(min_w, (c as Control).get_combined_minimum_size().x + 14.0)
	_grid.columns = clampi(int(w / min_w), 1, 3 if _tab == "bots" else 4)


## [v1guide] The tab and row the current timeline step asks for ([] when none): every step that
## happens at the bench opens on its row (Objectives.step_target).
func objective_row() -> Array:
	var w: Node = fleet.world if fleet else null
	var tutorial := w.get("tutorial") as Tutorial if w else null
	# The checklist still owns the card while the three-load objective
	# counts in the background. Focus the same purchase the card suggests.
	if solo == "" and tutorial and tutorial.suggests_chest() and tab_visible("patch", w):
		return ["patch", "compartment_size"]
	var obj: Objectives = w.get("objectives") as Objectives if w else null
	if obj == null:
		return []
	var r: Array = obj.bench_row()
	if r.size() < 2:
		# A voluntary visit should match Juno's offer even if the last
		# visit ended on a different row. Keep the street as the waypoint.
		if solo == "bots" and obj.current().get("_scoopie_offer", false):
			return ["bots", "build_scoopie"]
		if solo.is_empty() and not _offered_sale_tool:
			var offers := Objectives.sale_tools(obj.current())
			if not offers.is_empty() and tab_visible("patch", w):
				return ["patch", offers[0]]
		return _crew_tool_row(obj)
	if solo != "":  # [v10pace] a machine's own screen: only its own rows
		return r if str(r[0]) == solo else []
	if not tab_visible(str(r[0]), w):
		return []
	return r


## After the first automatic sale, Lumi can spend time scooping instead of
## delivering bales. Offer the first extra grab on a voluntary bench visit.
## Leave the street marked and the Bot Bay and mission rows untouched.
func _crew_tool_row(obj: Objectives) -> Array:
	if _offered_crew_tool or solo != "" or not fleet is SphereFleet or PlanetCfg.current != "verdance":
		return []
	var sf := fleet as SphereFleet
	if not sf.crew or sf.here_hub() != sf.crew.hub_cell or GameState.crew_sale_rate() <= 0.0:
		return []
	var task := obj.current()
	if task.get("id") != "hex10" or obj.value_of(task) >= obj.target_of(task):
		return []
	var id := Pace.UP_SCOOP_SIZE
	if GameState.level_of(id) != 0 or not Economy.is_unlocked(id) or not GameState.can_afford("cubes", Economy.upgrade_cost(id)):
		return []
	return ["patch", id] if tab_visible("patch", fleet.world) else []


func open_screen() -> void:
	is_open = true
	if _tab == "contracts" and not Contracts.unlocked():  # [onboard]
		_tab = "patch"
		_populate()
	var orow: Array = objective_row()  # [v1guide] straight to what the objective card asks for
	var intro: BotFabricator
	if solo == "bots":
		if orow.is_empty() and fleet:
			intro = BotFabricator.pending_intro(fleet.world)
		orow = ["bots", "fabricator"] if intro else BenchBots.opening_row(fleet, orow, _first_bay_open)
		_first_bay_open = false  # Each Bot Bay keeps its own screen and selected row.
	if not orow.is_empty():
		if str(orow[0]) != _tab:
			_tab = str(orow[0])
			_populate()
		if _panel is ListDetail:
			var selected := (_panel as ListDetail).select_id(str(orow[1]))
			if selected and orow[0] == "patch" and orow[1] in ["carry_stack", "compactor_pressure"]:
				_offered_sale_tool = true
			if selected and orow == ["patch", Pace.UP_SCOOP_SIZE]:
				_offered_crew_tool = true
			if selected and intro:
				intro.controls_seen()
	_style_tabs()  # [onboard] the Requests tab appears once the board is open
	_root.visible = true
	_refresh_all()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	EventBus.ui_modal_changed.emit(true)
	Audio.play("click", 1.0, -6.0)
	_root.modulate.a = 1.0
	_hidden_hud = HoloFrame.hide_hud(get_tree(), layer)  # [ui7] no HUD text through the glass
	HoloFrame.unfold(_frame)  # [ui7] a hologram unfold, not a fade
	_trade_t = 0.0
	_focus_default.call_deferred()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	# Handled here (before GUI focus navigation) because Tab is also ui_focus_next.
	if event.is_action_pressed("open_upgrades"):
		close_screen()
		get_viewport().set_input_as_handled()
		return
	# A click on blank glass or a live list rebuild can leave nothing
	# focused. Use the first direction to recover, without skipping a row.
	if get_viewport().gui_get_focus_owner() == null and (
		event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up")
		or event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")
	):
		_focus_default()
		get_viewport().set_input_as_handled()
		return
	# [machines3] A machine's own screen (the Bot Bay) has no tab row: the shoulders step its list's
	# categories (Build, Models, Robots, Fabricator) as they step the workbench's tabs. They did nothing.
	if solo != "" and (event.is_action_pressed("ui_tab_next") or event.is_action_pressed("ui_tab_prev")):
		if _panel is ListDetail:
			(_panel as ListDetail).next_category(1 if event.is_action_pressed("ui_tab_next") else -1)
		get_viewport().set_input_as_handled()
		return
	if solo == "" and (event.is_action_pressed("ui_tab_next") or event.is_action_pressed("ui_tab_prev")):
		var order: Array[String] = []
		for t: Dictionary in TABS:
			if str(t["id"]) == _tab or tab_visible(str(t["id"]), fleet.world if fleet else null):  # [ui2] skip hidden tabs
				order.append(str(t["id"]))
		var i: int = maxi(0, order.find(_tab))
		_set_tab(order[(i + (1 if event.is_action_pressed("ui_tab_next") else order.size() - 1)) % order.size()])
		get_viewport().set_input_as_handled()


func close_screen() -> void:
	if not is_open:
		return
	is_open = false
	HoloFrame.show_hud(_hidden_hud)
	HoloFrame.fold(_frame, func() -> void:
		if not is_open:
			_root.visible = false)
	EventBus.ui_modal_changed.emit(false)
	Audio.play("click", 0.8, -6.0)
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		close_screen()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_open:
		return
	_currency.text = Currencies.exact_text(GameState.get_currency("cubes").to_float())
	_parts_lbl.text = Currencies.exact_text(GameState.get_currency("parts").to_float())
	if _seeds_lbl:
		_seeds_lbl.text = Currencies.have("seeds")
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = 0.25
		_refresh_all()
		_wire_focus()
		# [machines2] Focus is always drawn: when a bought or claimed row went away and took the
		# focus with it, the pad gets the screen's first stop back (never nothing).
		if get_viewport().gui_get_focus_owner() == null:
			_focus_default()
	_trade_t -= delta
	if _trade_t <= 0.0:
		_trade_t = 1.0
		_style_tabs()  # [ui2] gates can open while the screen is up

func _refresh_all() -> void:
	var best: UpgradeCard = null
	var best_score: float = 0.0
	for c: UpgradeCard in _cards:
		c.is_best_value = false
		var s: float = c.value_score()
		if s > best_score:
			best_score = s
			best = c
	if best:
		best.is_best_value = true
	for c: UpgradeCard in _cards:
		c.refresh()
	for rc: RobotCard in _robot_cards:
		rc.refresh()
	if _tab == "bots" and is_instance_valid(_alloc):
		_alloc.refresh()


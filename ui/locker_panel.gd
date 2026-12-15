class_name LockerPanel
extends VBoxContainer
## [ui2] The Locker: one place to style any bot. [ui6] Not a workbench tab any more: it is a real
## cabinet built in the yard (systems/camp/locker_cabinet.gd, Build tab); press E at it and
## open_overlay() shows this panel over the game. Lumi and the other cosmetic targets (Glim, ...)
## come from CosmeticTargets; robots after them. Left: who you are editing (Lumi first,
## then every robot) and the fleet paint (liveries won from Requests). Right: that bot's editor.
##
## Editors are pluggable, so the Lumi character builder (wt/style) drops in without touching
## this file:
##   LockerPanel.add_editor("lumi", func(world: Node) -> Control: ...)   # a factory (preferred)
##   LockerPanel.add_editor("lumi", some_control)                         # or a ready Control
## Without a registered "lumi" editor the Locker embeds ui/lumi_builder.gd when it exists
## (LumiBuilder.new(), world set, embedded mode), else the design picker (CosmeticsPanel).
## Robots use the cosmetic robot builder (BuilderPanel in locker_mode: parts, name, personality).
## The editor gets `world`, and `fleet` / select_robot(r) when it has them.

signal editing_changed(who: String)

const HUB_LEVEL: int = 3
const LUMI_BUILDER_PATH: String = "res://ui/lumi_builder.gd"

static var _editors: Dictionary = {}  # id -> Callable(world) -> Control, or a Control

var world: Node
var fleet: Fleet
var _who: String = "target:lumi"  # "lumi" or a robot name
var _list: HBoxContainer  # [ui3] the slim bot bar
var _who_btns: Array[Button] = []
var _host: VBoxContainer
var _editor: Control
var _editor_kind: String = ""
var _robot_editor: BuilderPanel
var _paint: HBoxContainer
var _bots_sig: String = ""
var _t: float = 0.0
## [ui7] Floating glass modules (ui/holo_frame.gd): the section bar and the editor page are their
## own modules; list + detail editors (Bots, Rocket) float as two.
var modules: bool = false
var _page: PanelContainer
## [machines] Where the who-tabs go (the overlay puts them in its header plate). Unset: the panel
## gives them their own slim plate on top.
var tabs_host: Container


## Registers the editor for a kind of bot ("lumi", or "robot" to replace the robot editor).
static func add_editor(id: String, editor: Variant) -> void:
	_editors[id] = editor


static func remove_editor(id: String) -> void:
	_editors.erase(id)


## The Locker is open from hub level HUB_LEVEL (any district), or when a dev flag opens it.
static func is_open_for(_w: Node) -> bool:
	return DevHooks.has("locker") or YardBuilds.built("locker")  # [ui6] the cabinet stands


## [ui6] The Locker over the game (from the cabinet's E prompt): [ui7] floating holo modules, Close / Esc / B.
## Pauses the world while open. Returns the layer (it frees itself on close).
static func open_overlay(w: Node) -> CanvasLayer:
	var cl := CanvasLayer.new()
	cl.layer = 40
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UITheme.get_theme()
	cl.add_child(root)
	root.add_child(MachineKit.backdrop())  # [machines] the world stays visible, a little darker
	var frame := MarginContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(frame)
	var fit := func() -> void: HoloFrame.fit_margins(frame, root.size)
	root.resized.connect(fit)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", MachineKit.GAP)
	frame.add_child(vb)
	# [machines] One plate on top: the Locker's name, one plain line, who you are dressing (tabs),
	# Close. The editor below gets the rest of the height (docs/MACHINE_SCREENS.md).
	var hm: PanelContainer = MachineKit.panel(10)
	vb.add_child(hm)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	hm.add_child(head)
	var t: HBoxContainer = MachineKit.header(TranslationServer.translate("LOCKER"), TranslationServer.translate("Pick who to dress, then pick a look."), "locker")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.clip_contents = true
	head.add_child(t)
	var tabs := HBoxContainer.new()
	tabs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(tabs)
	var close := Button.new()
	close.text = TranslationServer.translate("Close")
	close.custom_minimum_size = Vector2(96, 36)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	MachineKit.quiet(close)
	head.add_child(close)
	var lp := LockerPanel.new()
	lp.world = w
	lp.fleet = w.get("fleet") as Fleet if w else null
	lp.modules = true
	lp.tabs_host = tabs
	lp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(lp)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var was_paused: bool = tree.paused
	var hidden: Array[CanvasLayer] = HoloFrame.hide_hud(tree, cl.layer)  # [ui7] no HUD text through the glass
	var shut := func() -> void:
		if not is_instance_valid(cl) or cl.has_meta("closing"):
			return
		tree.paused = was_paused
		HoloFrame.show_hud(hidden)
		EventBus.ui_modal_changed.emit(false)
		cl.set_meta("closing", true)
		HoloFrame.fold(frame, func() -> void:
			if is_instance_valid(cl):
				cl.queue_free())
	close.pressed.connect(shut)
	cl.set_meta("shut", shut)
	var catcher := _OverlayInput.new()
	catcher.on_close = shut
	catcher.panel = lp
	cl.add_child(catcher)
	(w if w and w.is_inside_tree() else tree.root).add_child(cl)
	tree.paused = true
	EventBus.ui_modal_changed.emit(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(func() -> void:
		fit.call()
		HoloFrame.unfold(frame)
		var f: Button = lp.first_button()
		(f if f else close).grab_focus()).call_deferred()
	return cl


class _OverlayInput extends Node:
	var on_close: Callable
	var panel: LockerPanel

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _input(event: InputEvent) -> void:
		if MachineKit.tab_closes(event):  # [machines3] Tab closes it, as it closes the workbench
			on_close.call()
			get_viewport().set_input_as_handled()

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
			on_close.call()
			get_viewport().set_input_as_handled()
		elif panel and is_instance_valid(panel) and (event.is_action_pressed("ui_tab_next") or event.is_action_pressed("ui_tab_prev")):
			panel.step_editing(1 if event.is_action_pressed("ui_tab_next") else -1)  # [machines] LB / RB: who you dress
			get_viewport().set_input_as_handled()


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not is_open_for(world):
		_build_locked()
		return
	GameState.flags["locker_open"] = true
	# [ui3] One slim bar on top (who you edit, then the fleet paint), so the editor gets the full
	# width (the Lumi builder needs it at 1280x720 and 125% UI scale).
	add_theme_constant_override("separation", 10)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 10)
	if tabs_host != null and is_instance_valid(tabs_host):
		tabs_host.add_child(bar)
	elif modules:
		add_theme_constant_override("separation", MachineKit.GAP)
		var bm: PanelContainer = MachineKit.panel(6)
		add_child(bm)
		bm.add_child(bar)
	else:
		add_child(bar)
	if modules:
		add_theme_constant_override("separation", MachineKit.GAP)
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.follow_focus = true
	bar.add_child(sc)
	_list = HBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	sc.add_child(_list)
	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 2)
	bar.add_child(pv)
	_paint = HBoxContainer.new()  # [ui7] fleet paint moved into the Bots section (per robot type)
	_paint.visible = false
	pv.add_child(_paint)
	# The editor scrolls sideways if a wide one (the Lumi builder) meets a small screen at a big
	# UI scale, instead of pushing the workbench off the screen.
	var hsc := ScrollContainer.new()
	hsc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hsc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hsc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hsc.follow_focus = true
	if modules:
		hsc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO  # [ui7] a tall editor scrolls inside the floating frame
		_page = MachineKit.panel(12)
		_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_child(_page)
		_page.add_child(hsc)
	else:
		add_child(hsc)
	_host = VBoxContainer.new()
	_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hsc.add_child(_host)
	_rebuild_list()
	_show_editor()


func _build_locked() -> void:
	var pc: PanelContainer = MachineKit.panel(16)
	add_child(pc)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	pc.add_child(top)
	top.add_child(BenchKit.Glyph.new("lock", 44, MachineKit.MUTED))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tv)
	tv.add_child(MachineKit.heading(tr("The Locker"), 22))
	for line: String in [tr("Build the Locker in the Build tab, then open it in the yard."),
			tr("Style Lumi and every robot: colours, eyes, head pieces, toppers, robot paint. New pieces unlock as you play.")]:
		var l: Label = MachineKit.text(line, 15, MachineKit.CREAM if tv.get_child_count() == 1 else MachineKit.MUTED)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(l)


func first_button() -> Button:
	return _who_btns[0] if not _who_btns.is_empty() else null


func editing() -> String:
	return _who


func _bots() -> Array[Robot]:
	var out: Array[Robot] = []
	if fleet:
		out = fleet.robots()
	out.sort_custom(func(a: Robot, b: Robot) -> bool:
		var ra: int = Fleet.ROLES.find(a.role())
		var rb: int = Fleet.ROLES.find(b.role())
		return ra < rb if ra != rb else a.robot_name < b.robot_name)
	return out


func _bots_signature() -> String:
	var bits: Array[String] = []
	for r: Robot in _bots():
		bits.append("%s/%d" % [r.robot_name, r.tier])
	return ",".join(bits)


func _rebuild_list() -> void:
	_bots_sig = _bots_signature()
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_who_btns.clear()
	for t: Dictionary in CosmeticTargets.all():  # [ui6] Lumi, Glim, ... (locked ones aren't shown)
		var tid: String = str(t.get("id", ""))
		if CosmeticTargets.is_unlocked(tid):
			_add_who("target:" + tid, CosmeticTargets.display_name(tid), "", MachineKit.CREAM)
	# [ui7] Four sections: Lumi, Glim (CosmeticTargets), Bots (one design per robot type), Rocket.
	if not LockerEditors.bot_types(fleet).is_empty():
		_add_who("bots", tr("Robots"), "", MachineKit.CREAM)
	if _rocket_open():
		_add_who("rocket", tr("Rocket"), "", MachineKit.CREAM)
	var ok: bool = false
	for b: Button in _who_btns:
		ok = ok or str(b.get_meta("who")) == _who
	if not ok:
		_who = "target:lumi"
	_style_list()


func _rocket_open() -> bool:
	return UpgradesScreen.tab_visible("rockets", world) or int(GameState.flags.get("rocket_tier", 1)) > 1


func _add_who(id: String, title: String, sub: String, col: Color) -> void:
	var b := Button.new()
	b.text = title
	b.tooltip_text = sub
	b.custom_minimum_size = Vector2(78, 36)
	b.add_theme_font_size_override("font_size", 17)
	b.set_meta("who", id)
	b.set_meta("col", col)
	b.pressed.connect(func() -> void: set_editing(id))
	_list.add_child(b)
	_who_btns.append(b)


func _style_list() -> void:
	for b: Button in _who_btns:
		MachineKit.tab(b, str(b.get_meta("who")) == _who)


func _find_robot(rname: String) -> Robot:
	for r: Robot in _bots():
		if r.robot_name == rname:
			return r
	return null


## [machines] LB / RB: the next (or previous) tab of who you are dressing.
func step_editing(d: int) -> void:
	if _who_btns.is_empty():
		return
	var i: int = 0
	for k: int in _who_btns.size():
		if str(_who_btns[k].get_meta("who")) == _who:
			i = k
	var b: Button = _who_btns[posmod(i + d, _who_btns.size())]
	set_editing(str(b.get_meta("who")))
	b.grab_focus()


## Switches the editor to Lumi ("lumi") or a robot (its name).
func set_editing(who: String) -> void:
	if who == _who and _editor != null:
		return
	_who = who
	Audio.play("click", 1.1, -8.0)
	_style_list()
	# [machines] Focus on another tab would look like a second chosen tab: it follows the choice.
	var fo: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if fo is Button and fo in _who_btns:
		for b: Button in _who_btns:
			if str(b.get_meta("who")) == who:
				b.grab_focus()
	_show_editor()
	editing_changed.emit(who)


func _show_editor() -> void:
	var kind: String = _who
	_clear_editor()
	_editor_kind = kind
	var ed: Control = _make_editor(kind)
	if ed == null:
		return
	_editor = ed
	if _page:  # [ui7] list + detail editors bring their own modules; the rest sit on the glass page
		var own: bool = ed is LockerEditors.BotEditor or ed is LockerEditors.ShipEditor
		_page.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if own else MachineKit.plate(MachineKit.STEEL, 12))
		for c: Node in _page.get_children():
			if c is MachineKit.Grain:
				(c as Control).visible = not own
	ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_host.add_child(ed)
	if kind == "robot":
		if ed.has_method("select_robot"):
			ed.call("select_robot", _find_robot(_who))
		if ed is BuilderPanel:
			_robot_editor = ed


func _clear_editor() -> void:
	if _editor != null and is_instance_valid(_editor):
		_host.remove_child(_editor)
		var reg: Variant = _editors.get(_editor_kind)
		if not (reg is Control and reg == _editor):  # a registered Control is reused, not freed
			_editor.queue_free()
	_editor = null
	_robot_editor = null


func _make_editor(kind: String) -> Control:
	var reg: Variant = _editors.get(kind, _editors.get(kind.trim_prefix("target:")))
	var ed: Control = null
	if reg is Callable and (reg as Callable).is_valid():
		ed = (reg as Callable).call(world) as Control
	elif reg is Control and is_instance_valid(reg):
		ed = reg
		if ed.get_parent():
			ed.get_parent().remove_child(ed)
	elif kind == "bots":  # [ui7] per-type robot designs
		var be := LockerEditors.BotEditor.new()
		be.fleet = fleet
		be.modules = modules
		ed = be
	elif kind == "rocket":  # [ui7] ship paint, trim, glow
		var se := LockerEditors.ShipEditor.new()
		se.modules = modules
		ed = se
	elif kind.begins_with("target:"):  # [ui6] CosmeticTargets editors (Lumi's builder, Glim's looks, ...)
		ed = CosmeticTargets.make_editor(kind.substr(7), world)
	elif kind == "lumi":
		if ResourceLoader.exists(LUMI_BUILDER_PATH):
			var scr: Script = load(LUMI_BUILDER_PATH)
			if scr:
				ed = scr.new() as Control
		if ed == null:
			ed = CosmeticsPanel.new()
	else:
		var bp := BuilderPanel.new()
		bp.locker_mode = true
		ed = bp
	if ed == null:
		return null
	if "world" in ed:
		ed.set("world", world)
	if "fleet" in ed:
		ed.set("fleet", fleet)
	return ed


## Fleet paint: the liveries won from Requests (press to wear, again to take off).
func _rebuild_paint() -> void:
	for c: Node in _paint.get_children():
		_paint.remove_child(c)
		c.queue_free()
	var owned: Array = Contracts.owned()
	var any: bool = false
	for it: Dictionary in Contracts.shop():
		var id: String = str(it.get("id", ""))
		var have: bool = id in owned
		if not have:
			continue  # [ui3] only the paints you own (nothing shown before it's unlocked)
		var col: Color = Color.html(str(it.get("color", "#8fe8d8")))
		var b := Button.new()
		b.custom_minimum_size = Vector2(40, 40)
		b.tooltip_text = "%s\n%s" % [tr(str(it.get("name", id))), tr(str(it.get("desc", ""))) if have else Contracts.block_reason(id)]
		var on: bool = Liveries.equipped() == id
		b.add_theme_stylebox_override("normal", UITheme.box(Color(col, 0.85) if have else Color(col, 0.12), Color.WHITE if on else Color(col, 0.4), 3 if on else 1, 20, 4))
		b.add_theme_stylebox_override("hover", UITheme.box(Color(col, 1.0) if have else Color(col, 0.18), Color.WHITE, 2, 20, 4))
		b.disabled = not have
		if not have:
			b.focus_mode = Control.FOCUS_NONE  # [ui3] locked chips aren't stops for the D-pad
			b.custom_minimum_size = Vector2(28, 28)
		b.pressed.connect(func() -> void:
			if GameState.flags.get("livery", "") == id:
				GameState.flags["livery"] = ""
			else:
				GameState.flags["livery"] = id
			Audio.play("click", 1.2, -6.0)
			_rebuild_paint())
		_paint.add_child(b)
		any = true
	_paint.get_parent().get_child(_paint.get_index() - 1).visible = any
	_paint.visible = any


func _process(delta: float) -> void:
	if _list == null:
		return
	_t += delta
	if _t < 1.0:
		return
	_t = 0.0
	if _bots_signature() != _bots_sig:
		_rebuild_list()  # [ui7] keeps the section when it's still there


func _exit_tree() -> void:
	# A registered Control editor outlives the panel: detach it so the next Locker can reuse it.
	if _editor != null and is_instance_valid(_editor) and _editors.get(_editor_kind) is Control and _editors[_editor_kind] == _editor:
		_host.remove_child(_editor)

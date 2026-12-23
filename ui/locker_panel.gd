class_name LockerPanel
extends VBoxContainer
## Physical cabinet. The top rail chooses Lumi, Glim, a worker job or the ship.
## An unavailable station keeps its place on the rail but cannot make a preview.
## The two target editors are registered with CosmeticTargets. add_editor() can
## substitute a Control or a factory for a target, including the built-in Lumi.

signal editing_changed(who: String)

const HUB_LEVEL: int = 2
const LockerTab := preload("res://ui/locker_tab.gd")
const LUMI_BUILDER_PATH: String = "res://ui/lumi_builder.gd"

static var _editors: Dictionary = {}  # id -> Callable(world) -> Control, or a Control

var world: Node
var fleet: Fleet
var _who: String = "target:lumi"  # "lumi" or a robot name
var _rail: HBoxContainer
var _list: HBoxContainer
var _scroll: ScrollContainer
var _who_btns: Array[Button] = []
var _arrows: Array[Button] = []
var _tab_scroll: ScrollContainer
var _fit_tabs: Callable
var _close: Button  # the overlay's, beside the tabs
var _host: VBoxContainer
var _fit: Control
var _editor: Control
var _editor_kind: String = ""
var _robot_editor: BuilderPanel
var _bots_sig: String = ""
var _t: float = 0.0
## [ui7] Floating glass modules (ui/holo_frame.gd): the section bar and the editor page are their
## own modules; list + detail editors (Bots, Rocket) float as two.
var modules: bool = false
var _page: PanelContainer


## Registers the editor for a kind of bot ("lumi", or "robot" to replace the robot editor).
static func add_editor(id: String, editor: Variant) -> void:
	_editors[id] = editor


static func remove_editor(id: String) -> void:
	_editors.erase(id)


## The local cabinet must stand before the player can use the Locker.
static func is_open_for(_w: Node) -> bool:
	return DevHooks.has("locker") or YardBuilds.built("locker")  # [ui6] the cabinet stands


## [ui6] The Locker over the game (from the cabinet's E prompt): [ui7] floating holo modules, Close / Esc / B.
## Pauses the world while open. Returns the layer (it frees itself on close).
static func open_overlay(w: Node) -> CanvasLayer:
	RobotBuilder.starter_looks()  # the first two robot looks lie in it once a robot exists
	var cl := CanvasLayer.new()
	cl.layer = 40
	cl.process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UITheme.get_theme()
	cl.add_child(root)
	root.add_child(HoloFrame.vignette())  # [ui7] floating glass modules, no fullscreen dim
	var frame := MarginContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(frame)
	var fit := func() -> void: HoloFrame.fit_margins(frame, root.size)
	root.resized.connect(fit)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", HoloFrame.GAP)
	frame.add_child(vb)
	var hm: PanelContainer = HoloFrame.module(8)
	vb.add_child(hm)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	hm.add_child(head)
	var name_box := MarginContainer.new()
	name_box.add_theme_constant_override("margin_left", 8)
	name_box.add_child(Inst.header(TranslationServer.translate("LOCKER")))
	head.add_child(name_box)
	var rail := HBoxContainer.new()
	rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(rail)
	var close := Button.new()
	close.text = TranslationServer.translate("Close")
	close.custom_minimum_size = Vector2(92, 40)
	Inst.secondary(close)
	var close_box := HBoxContainer.new()
	close_box.alignment = BoxContainer.ALIGNMENT_END
	close_box.add_child(close)
	head.add_child(close_box)
	# Both ends equally wide where there is room, so the tabs stand in the middle of the page.
	var even := func() -> void:
		var side := maxf(name_box.get_combined_minimum_size().x, close.get_combined_minimum_size().x)
		close_box.custom_minimum_size.x = side if head.size.x > side * 2.0 + 560.0 else 0.0
	head.resized.connect(even)
	var lp := LockerPanel.new()
	lp.world = w
	lp.fleet = w.get("fleet") as Fleet if w else null
	lp.modules = true
	lp._rail = rail
	lp._close = close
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
		# The pointer goes back to the camera, as after every other screen: it stayed on the
		# picture until a click (for good on a controller).
		var so: Variant = w.get("orbit") if is_instance_valid(w) else null
		if so is SliceOrbit and not tree.paused and not (so as SliceOrbit).any_screen_open():
			(so as SliceOrbit).on_modal_closed()
		cl.set_meta("closing", true)
		HoloFrame.fold(frame, func() -> void:
			if is_instance_valid(cl):
				cl.queue_free())
	close.pressed.connect(shut)
	cl.set_meta("shut", shut)
	var catcher := _OverlayInput.new()
	catcher.on_close = shut
	catcher.on_tab = lp.next_tab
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
	var on_tab: Callable

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _unhandled_input(event: InputEvent) -> void:
		if Settings.just_pressed(event, "ui_cancel") or Settings.just_pressed(event, "pause"):
			on_close.call()
			get_viewport().set_input_as_handled()
		elif not get_parent().has_meta("closing") and (Settings.just_pressed(event, "ui_tab_next") or Settings.just_pressed(event, "ui_tab_prev")):
			on_tab.call(1 if Settings.just_pressed(event, "ui_tab_next") else -1)
			get_viewport().set_input_as_handled()


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not is_open_for(world):
		_build_locked()
		return
	GameState.flags["locker_open"] = true
	add_theme_constant_override("separation", HoloFrame.GAP)
	# The cabinet puts the selector beside Close. Embedded callers get the same rail.
	if _rail == null:
		_rail = HBoxContainer.new()
		add_child(_rail)
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# The strip sits in a plain Control, so the tabs take the room the header has and never widen it:
	# sized from the page, they kept a page that was once too wide too wide for good.
	var slot := Control.new()
	slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slot.mouse_filter = Control.MOUSE_FILTER_PASS
	_rail.add_child(slot)
	var strip := HBoxContainer.new()
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.set_anchors_preset(Control.PRESET_FULL_RECT)
	slot.add_child(strip)
	_rail = strip
	strip.add_theme_constant_override("separation", 8)
	sc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sc.custom_minimum_size.y = 40
	sc.follow_focus = true
	_tab_scroll = sc
	var glyphs: Array[Control] = []
	for dir: int in [-1, 1]:
		# Arrows only when the tabs don't all fit; the shoulder buttons only on a controller.
		var arrow := HoloFrame.step_button(dir, tr("Previous category") if dir < 0 else tr("Next category"), step_tab)
		arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_arrows.append(arrow)
		var glyph := PromptGlyph.new("ui_tab_prev" if dir < 0 else "ui_tab_next", 15)
		glyphs.append(glyph)
		for c: Control in ([glyph, arrow, sc] if dir < 0 else [arrow, glyph]):
			strip.add_child(c)
	_list = HBoxContainer.new()
	_list.alignment = BoxContainer.ALIGNMENT_CENTER
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	sc.add_child(_list)
	var fit_tabs := func() -> void:
		var gap := float(strip.get_theme_constant("separation"))
		var pad := Settings.last_input_pad
		var room := slot.size.x
		for g: Control in glyphs:
			g.visible = pad
			if pad:
				room -= g.get_combined_minimum_size().x + gap
		# Tabs give up their spare width before one of them is cut (they scroll if that is not enough).
		var gaps := float(_list.get_theme_constant("separation") * maxi(0, _who_btns.size() - 1))
		var wide := func(each: float) -> float:
			return _who_btns.reduce(func(sum: float, b: Button) -> float: return sum + maxf(each, b.get_minimum_size().x), gaps)
		var scrolls: bool = wide.call(0.0) > room
		for arrow: Button in _arrows:
			arrow.visible = scrolls
			if scrolls:
				room -= arrow.custom_minimum_size.x + gap
		var each := LockerTab.WIDTH
		while each > 0.0 and wide.call(each) > room:
			each -= 1.0
		for b: Button in _who_btns:
			b.custom_minimum_size.x = each
		sc.custom_minimum_size.x = maxf(92.0, minf(_list.get_combined_minimum_size().x, room))
		slot.custom_minimum_size = Vector2(180.0, 40.0)
	slot.resized.connect(fit_tabs)
	_list.minimum_size_changed.connect(fit_tabs)
	_fit_tabs = fit_tabs
	Settings.input_device_changed.connect(_on_device)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.follow_focus = true
	if modules:
		_page = HoloFrame.module(10)
		_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_child(_page)
		_page.add_child(_scroll)
	else:
		add_child(_scroll)
	_host = VBoxContainer.new()
	_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_host)
	_rebuild_list()
	_show_editor()


func _build_locked() -> void:
	var c: Array = BenchKit.card(Color(1, 1, 1, 0.12))
	add_child(c[0])
	var vb: VBoxContainer = c[1]
	vb.add_theme_constant_override("separation", 14)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	vb.add_child(top)
	top.add_child(BenchKit.Glyph.new("lock", 56, UITheme.MUTED))
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tv)
	tv.add_child(BenchKit.title(tr("The Locker")))
	tv.add_child(BenchKit.body(tr("Build the Locker at the workbench, then open it in the yard."), UITheme.CREAM))
	tv.add_child(BenchKit.body(tr("Style Lumi and every robot: colours, eyes, head pieces, toppers, robot paint. New pieces unlock as you play.")))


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
	# Sphere fleets don't expose individual Robot nodes. Work from job eligibility,
	# including a newly researched but as yet unstaffed job.
	var bits := LockerEditors.bot_types(fleet)
	for target: Dictionary in CosmeticTargets.all():
		var id: String = target["id"]
		if CosmeticTargets.is_unlocked(id):
			bits.append("target:" + id)
	if _rocket_open():
		bits.append("rocket")
	return ",".join(bits)


func _rebuild_list() -> void:
	_bots_sig = _bots_signature()
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	_who_btns.clear()
	_add_who("target:lumi", CosmeticTargets.display_name("lumi"), true)
	_add_who("target:glim", tr("Juno"), CosmeticTargets.is_unlocked("glim"), CosmeticTargets.hint("glim"))
	for target: Dictionary in CosmeticTargets.all():
		var id: String = target["id"]
		if id not in ["lumi", "glim"] and CosmeticTargets.is_unlocked(id):
			_add_who("target:" + id, CosmeticTargets.display_name(id), true)
	_add_who("bots", tr("Robots"), not LockerEditors.bot_types(fleet).is_empty(), tr("Build a robot at the Bot Bay"))
	_add_who("rocket", tr("Rocket"), _rocket_open(), tr("Build the rocket"))
	_add_who("cats", tr("Pets"), true)
	if _close:  # the D-pad's geometric search does not always find it from the tabs
		var last := _who_btns[-1]
		last.focus_neighbor_right = last.get_path_to(_close)
		_close.focus_neighbor_left = _close.get_path_to(last)
	if not _available(_who):
		_who = "target:lumi"
	_style_list()


func _rocket_open() -> bool:
	return Hub.rocket_built() or ShipTiers.look() > 1 or UpgradesScreen.tab_visible("rockets", world)


func _add_who(id: String, title: String, available: bool, hint: String = "") -> void:
	var b := LockerTab.new(id, title, available, hint)
	b.pressed.connect(func() -> void: set_editing(id))
	_list.add_child(b)
	_who_btns.append(b)


func _on_device(_pad: bool) -> void:
	_fit_tabs.call()


## The next open tab in that direction (arrows, shoulder buttons). Locked ones are passed over.
func step_tab(step: int) -> void:
	var at := _who_btns.find(_tab_of(_who))
	for n: int in range(1, _who_btns.size()):
		var btn := _who_btns[posmod(at + n * step, _who_btns.size())]
		if not btn.disabled:
			set_editing(btn.get_meta("who"))
			_tab_scroll.ensure_control_visible(btn)
			return


func _tab_of(id: String) -> Button:
	for b: Button in _who_btns:
		if str(b.get_meta("who")) == id:
			return b
	return null


## LB / RB (and their keys): the next open tab, with the focus on it: the old page's controls are gone.
func next_tab(step: int) -> void:
	step_tab(step)
	_tab_of(_who).grab_focus()


func _available(id: String) -> bool:
	var b := _tab_of(id)
	return b != null and not b.disabled


func _style_list() -> void:
	for b: Button in _who_btns:
		(b as LockerTab).mark_selected(str(b.get_meta("who")) == _who)


func _find_robot(rname: String) -> Robot:
	for r: Robot in _bots():
		if r.robot_name == rname:
			return r
	return null


## Never instantiate a disabled category, including through a stale keyboard event.
func set_editing(who: String) -> void:
	if who == "lumi":
		who = "target:lumi"
	if not _available(who) or (who == _who and _editor != null):
		return
	_who = who
	Audio.play("click", 1.1, -8.0)
	_style_list()
	# The focus goes along to the new tab: the page about to close may hold it, or the tab before.
	var held: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if held == null or _host.is_ancestor_of(held) or _list.is_ancestor_of(held):
		_tab_of(who).grab_focus()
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
	_scroll.scroll_horizontal = 0
	_scroll.scroll_vertical = 0
	if _page:
		# Bot and ship panels draw their own frames. The scroll hosts every editor.
		var own: bool = ed is LockerEditors.BotEditor or ed is LockerEditors.ShipEditor
		_page.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if own else HoloFrame.glass(0.76,0.6,10))
	ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if modules and ed is LumiBuilder:
		# At 150% on a 720p laptop the builder's fixed three columns are a
		# little wider than the page. Fit them as one unit, including the footer.
		_fit = Control.new()
		_fit.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_host.add_child(_fit)
		_fit.add_child(ed)
		ed.minimum_size_changed.connect(_fit_builder)
		_fit.resized.connect(_fit_builder)
		_fit_builder()
	else:
		_host.add_child(ed)
	if kind == "robot":
		if ed.has_method("select_robot"):
			ed.call("select_robot", _find_robot(_who))
		if ed is BuilderPanel:
			_robot_editor = ed


func _fit_builder() -> void:
	if not _fit or not is_instance_valid(_editor):
		return
	_fit.custom_minimum_size = _editor.get_combined_minimum_size() * 0.8
	var ratio := _fit.size / _editor.get_combined_minimum_size().max(Vector2.ONE)
	var k := clampf(minf(ratio.x, ratio.y), 0.8, 1.0)
	_editor.scale = Vector2.ONE * k
	_editor.size = _fit.size / k


func _clear_editor() -> void:
	if _editor != null and is_instance_valid(_editor):
		_editor.get_parent().remove_child(_editor)
		var reg: Variant = _editors.get(_editor_kind, _editors.get(_editor_kind.trim_prefix("target:")))
		if not (reg is Control and reg == _editor):  # a registered Control is reused, not freed
			_editor.queue_free()
	if _fit:
		_host.remove_child(_fit)
		_fit.queue_free()
		_fit = null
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
	elif kind == "cats":
		ed = preload("res://ui/locker_cats.gd").new()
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


func _process(delta: float) -> void:
	if _list == null:
		return
	_t += delta
	if _t < 1.0:
		return
	_t = 0.0
	if _bots_signature() != _bots_sig:
		_rebuild_list()
		if _editor_kind != _who:
			_show_editor()
		elif _editor is LockerEditors.BotEditor:
			_editor.refresh_types()


func _exit_tree() -> void:
	# A registered Control editor outlives the panel: detach it so the next Locker can reuse it.
	var reg: Variant = _editors.get(_editor_kind, _editors.get(_editor_kind.trim_prefix("target:")))
	if is_instance_valid(_editor) and reg is Control and reg == _editor:
		_editor.get_parent().remove_child(_editor)

class_name RocketPicker
extends CanvasLayer
## [v2map] The rocket's destination list (owner note 40: travel only at the rocket, never in the
## map). E at the parked rocket on a hub's pad (planet/sites/orbit_sites.gd) opens it: the other
## hubs on this globe (nearest first, each with a Fly button), then "Other planets" once the
## system is open (the solar-system map in travel mode, ui/system_map.gd) and "Launch home" when
## the Homeward rocket is ready. Esc / B closes. Pad: the first Fly button takes focus.

signal closed
signal picked(site: int)

var is_open: bool = false
var _hidden_hud: Array[CanvasLayer] = []  # [machines3] the HUD layers this screen hides while open
## Rows to offer: [{"site": int, "name": String, "km": float}], in the order shown. [v6hubs]
## Optional per row: "town", "offer", "state", "robots", "tag" (HOME / NEXT STOP), "locked" (why it
## can't be flown to yet; its Fly button is off).
var entries_fn: Callable = func() -> Array: return []
## "" when the rocket can fly now, else why not (shown instead of the buttons).
var blocker_fn: Callable = func() -> String: return ""
## Optional: the solar-system map in travel mode (hidden when invalid or the system is not open).
var open_planets: Callable = Callable()
var planets_open: Callable = func() -> bool: return false
var launch_home: Callable = Callable()
var home_ready: Callable = func() -> bool: return false
## [v6hubs] Optional line under the title ("Bases restored: 2 of 6"); "" hides it.
var planet_line_fn: Callable = func() -> String: return ""
var _planet_line: Label
var _scroll: ScrollContainer
## [v9c] Below the scrolling hub list: with every station and the extras listed, the list runs past
## the screen and "Other planets" (the way to the drive) sat at its very bottom, out of sight.
var _foot: VBoxContainer

var _root: Control
var _list: VBoxContainer
var _first: Button
var _panel: PanelContainer

## [machines] Painted steel, the rocket's livery orange in the header (docs/MACHINE_SCREENS.md).
const CREAM := MachineKit.CREAM
const GOLD := MachineKit.AMBER


func _ready() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	_root.visible = false
	add_child(_root)
	_root.add_child(MachineKit.backdrop())
	var pc: PanelContainer = MachineKit.panel(18)
	_panel = pc
	pc.custom_minimum_size = Vector2(500, 0)
	pc.set_anchors_preset(Control.PRESET_CENTER)
	pc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pc.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	pc.add_child(vb)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	vb.add_child(top)
	var head: HBoxContainer = MachineKit.header(tr("ROCKET"), tr("Where to?"), "rocket")
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(head)
	var hint := PromptLabel.new(tr("{ui_cancel}  close"), 13)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(hint)
	_planet_line = MachineKit.text("", 14, MachineKit.MUTED)
	_planet_line.visible = false
	vb.add_child(_planet_line)
	_scroll = ScrollContainer.new()  # [v6hubs] every restored hub is listed: the list scrolls when it is long
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	ExtrasCdList.style_scroll(_scroll)
	vb.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	_foot = VBoxContainer.new()  # [v9c] Launch home and Other planets stay in view under the list
	_foot.add_theme_constant_override("separation", 6)
	vb.add_child(_foot)


func open() -> void:
	if is_open:
		return
	is_open = true
	_rebuild()
	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.16)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	EventBus.ui_modal_changed.emit(true)
	_hidden_hud = HoloFrame.hide_hud(get_tree(), layer)  # [machines3] no HUD over the list
	Audio.play("blip", 1.0, -8.0)
	if _first:
		_first.call_deferred("grab_focus")


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	HoloFrame.show_hud(_hidden_hud)
	EventBus.ui_modal_changed.emit(false)
	closed.emit()


## Hub rows shown right now (site indices), for tests and the dev hook.
func offered_sites() -> Array:
	var out: Array = []
	for e: Dictionary in entries_fn.call():
		out.append(int(e["site"]))
	return out


func _rebuild() -> void:
	# [machines] Out of the list now, not at the frame's end: the old rows stood above the new ones for a
	# frame, so the focus scrolled the list down past them and the top rows (HOME first) opened hidden.
	for c: Node in _list.get_children():
		_list.remove_child(c)
		c.queue_free()
	for c: Node in _foot.get_children():
		_foot.remove_child(c)
		c.queue_free()
	_scroll.scroll_vertical = 0
	_first = null
	var pl_t: String = str(planet_line_fn.call())
	_planet_line.text = pl_t
	_planet_line.visible = pl_t != ""
	var why: String = str(blocker_fn.call())
	if why != "":
		var l := MachineKit.text(why, 15, MachineKit.MUTED)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(l)
	var entries: Array = entries_fn.call()
	if entries.is_empty():
		_list.add_child(MachineKit.text(tr("No other bases found yet."), 15, MachineKit.MUTED))
	for e: Dictionary in entries:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", MachineKit.fill(MachineKit.STEEL_DOWN, 3, 12, MachineKit.SEAM))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		row.add_child(hb)
		var tv := VBoxContainer.new()
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_theme_constant_override("separation", 2)
		var locked: bool = str(e.get("locked", "")) != ""
		# [v6hubs] Why go: name (+ HOME / NEXT STOP), town and distance, what it offers, its state.
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 10)
		head.add_child(MachineKit.heading(str(e["name"]), 19, MachineKit.MUTED if locked else CREAM))
		if str(e.get("tag", "")) != "":
			var tg: Label = MachineKit.tag(str(e["tag"]), GOLD if not locked else MachineKit.FAINT)
			tg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			head.add_child(tg)
		tv.add_child(head)
		var sub_t: String = tr("%.1f km") % float(e["km"])
		if str(e.get("town", "")) != "":
			sub_t = "%s  ·  %s" % [str(e["town"]), sub_t]
		tv.add_child(MachineKit.text(sub_t, 13, MachineKit.MUTED))
		if str(e.get("offer", "")) != "":
			var ol := MachineKit.text(str(e["offer"]), 14, CREAM)
			ol.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ol.custom_minimum_size = Vector2(320, 0)
			tv.add_child(ol)
		var st_t: String = str(e.get("state", ""))
		if str(e.get("robots", "")) != "":
			st_t = "%s  ·  %s" % [st_t, str(e["robots"])] if st_t != "" else str(e["robots"])
		if st_t != "":
			tv.add_child(MachineKit.text(st_t, 13, MachineKit.MUTED))
		if locked:
			var ll := MachineKit.text(str(e["locked"]), 13, MachineKit.RED)
			ll.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tv.add_child(ll)
		hb.add_child(tv)
		var b := _button(tr("Fly"))
		b.disabled = why != "" or locked
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var site: int = int(e["site"])
		b.pressed.connect(func() -> void:
			close()
			picked.emit(site))
		hb.add_child(b)
		_list.add_child(row)
		if _first == null and not b.disabled:
			_first = b
			MachineKit.primary(b)  # one amber button: the first place you can fly to
	if launch_home.is_valid() and bool(home_ready.call()):
		var hb2 := _button(tr("Launch home"))
		hb2.disabled = why != ""
		hb2.pressed.connect(func() -> void:
			close()
			launch_home.call())
		_foot.add_child(hb2)
		if _first == null and not hb2.disabled:
			_first = hb2
			MachineKit.primary(hb2)
	if open_planets.is_valid() and bool(planets_open.call()):
		var pb := _button(tr("Other planets"))
		pb.pressed.connect(func() -> void:
			close()
			open_planets.call())
		_foot.add_child(pb)
		if _first == null:
			_first = pb
	_fit.call_deferred()


## [v6hubs] The list takes the height it needs, up to what the screen leaves.
func _fit() -> void:
	# [machines] Measured, not guessed: the painted header and panel take more than the old 210 px, and
	# a centred panel taller than the screen pushed its top rows (HOME first) off it.
	var chrome: float = _panel.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y
	var room: float = maxf(160.0, get_viewport().get_visible_rect().size.y - 48.0 - chrome)
	_scroll.custom_minimum_size.y = minf(_list.get_combined_minimum_size().y, room)
	_recentre.call_deferred()


## Back to the list's own size, centred (after a longer list the panel kept its old height).
func _recentre() -> void:
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(104, 40)
	MachineKit.quiet(b)
	return b


func _input(event: InputEvent) -> void:
	if is_open and MachineKit.tab_closes(event):  # [machines3] Tab closes it, as it closes the workbench
		close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	# [v14travel] On a controller A is both "interact" (E: the key that opened the list) and
	# "ui_accept" (press the focused Fly): it closed the list before the button saw it, so a
	# controller could not fly at all. A presses the button; B or Start closes.
	var accept: bool = event.is_action("ui_accept")
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause") or (event.is_action_pressed("interact") and not accept):
		close()
		get_viewport().set_input_as_handled()

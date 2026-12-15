class_name FabricatorPanel
extends VBoxContainer
## [orbC] The Bot Fabricator's one panel (the Bot Bay's Fabricator category once it is built), in the
## machine-screen look (ui/machine_kit.gd, docs/MACHINE_SCREENS.md): what it is making now with a
## plain progress bar, how big the fleet is, the mix (one row per robot type: its cost and - n +)
## and one Pause / Resume button. Nothing else (owner: simple UI, nothing busy).
## [machines2] Beside "Building a Scoopie" stands the robot it is making (the Bot Bay's one
## RobotPortrait; the next one in the mix while it waits; given up on a screen too short for it).

var fab: BotFabricator
var _now: Label
var _bar: Bar
var _status: Label
var _rows: VBoxContainer
var _pause: Button
var _paused_shown: int = -1
var _counts: Dictionary = {}  # type -> Label
var _portrait: RobotPortrait
var _t: float = 0.0


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	# What it is making now (its picture), how big the fleet is, and how far along this robot is.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	add_child(head)
	_portrait = RobotPortrait.take()
	var ph: float = roundf(RobotPortrait.height_for(self) * 0.72)
	_portrait.set_px(Vector2(roundf(ph * 1.22), ph))
	_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_portrait)
	_portrait.squeeze.connect(_squeeze)
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hv.add_theme_constant_override("separation", 10)
	head.add_child(hv)
	_now = MachineKit.heading("", 20)
	_now.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_now.custom_minimum_size.x = 120
	_now.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.add_child(_now)
	_bar = Bar.new()
	hv.add_child(_bar)
	_status = MachineKit.text("", 14, MachineKit.MUTED)
	hv.add_child(_status)
	# The mix: how many of each it builds in turn.
	var mix: Label = MachineKit.text(tr("Mix: how many of each it builds in turn. New robots go to the base that needs them most."), 14, MachineKit.MUTED)
	mix.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mix.custom_minimum_size.x = 120
	mix.add_theme_constant_override("line_spacing", -2)
	add_child(mix)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 4)
	add_child(_rows)
	# The one control.
	_pause = Button.new()
	_pause.custom_minimum_size = Vector2(0, 44)
	_pause.focus_mode = Control.FOCUS_ALL
	_pause.pressed.connect(func() -> void:
		if fab:
			fab.set_paused(not fab.paused())
			Audio.play("click", 1.0, -8.0)
		refresh())
	add_child(_pause)
	_build_rows()
	refresh()


func _build_rows() -> void:
	for c: Node in _rows.get_children():
		c.queue_free()
	_counts.clear()
	for t: String in BotFabricator.types():
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", MachineKit.fill(MachineKit.STEEL_DOWN, 3, 6))
		_rows.add_child(row)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		row.add_child(hb)
		var nm: Label = MachineKit.heading(tr(str(Economy.robots.get(t, {}).get("name", t))), 17)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.clip_text = true
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(nm)
		hb.add_child(cost_row(BotFabricator.robot_cost(t)))
		var sp := Control.new()
		sp.custom_minimum_size = Vector2(6, 0)
		hb.add_child(sp)
		hb.add_child(_step_button("-", t, -1))
		var n: Label = MachineKit.heading("0", 18)
		n.custom_minimum_size.x = 28
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(n)
		_counts[t] = n
		hb.add_child(_step_button("+", t, 1))


func _step_button(text: String, t: String, d: int) -> Button:
	var b := Button.new()
	b.text = text
	MachineKit.quiet(b)
	b.add_theme_font_size_override("font_size", 18)
	b.custom_minimum_size = Vector2(36, 32)
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void:
		if fab:
			fab.set_weight(t, fab.weight(t) + d)
			Audio.play("click", 1.1 if d > 0 else 0.9, -8.0)
		refresh())
	return b


## A quiet price: currency icon and the number, muted (red where you are short).
static func cost_row(cost: Dictionary) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f: Dictionary = Currencies.fold(cost)
	var any: bool = false
	for id: String in Currencies.IDS:
		var v: float = float(f.get(id, 0.0))
		if v <= 0.0:
			continue
		if any:
			var g := Control.new()
			g.custom_minimum_size = Vector2(6, 0)
			hb.add_child(g)
		any = true
		var ok: bool = GameState.can_afford(id, BigNum.from_float(v))
		var ic := CurrencyIcon.new(id, 16, Color(CurrencyIcon.tint(id), 0.8))
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(ic)
		var l: Label = MachineKit.text(Settings.fmt(BigNum.from_float(ceilf(v - 0.0001))), 15, MachineKit.MUTED if ok else MachineKit.RED, MachineKit.head_font())
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(l)
	return hb


## A screen too short even for the least picture (interface scale 1.5 at 720p): the mix and Pause
## matter more; the words take the whole width.
func _squeeze() -> void:
	if _portrait != null and is_instance_valid(_portrait):
		_portrait.visible = false


func refresh() -> void:
	if fab == null or _status == null:
		return
	var st: Dictionary = BotFabricator.state(fab.planet_id)
	var cur: String = str(st.get("cur", ""))
	var making: bool = cur != "" and not fab.paused()
	if making:
		_now.text = tr("Building a %s, %d%%") % [tr(str(Economy.robots.get(cur, {}).get("name", cur))), int(float(st.get("t", 0.0)) * 100.0)]
		_bar.frac = clampf(float(st.get("t", 0.0)), 0.0, 1.0)
	else:
		_now.text = tr(fab.status) if fab.status != "" else (tr("Paused.") if fab.paused() else "")
		_bar.frac = 0.0
	_now.modulate.a = 1.0 if _now.text != "" else 0.0
	_bar.dim = not making
	_bar.queue_redraw()
	_status.text = tr("Robots %d / %d") % [fab.fleet_size(), fab.cap]
	var shown: String = cur
	if shown == "":
		var nx: Array[String] = fab.upcoming(1)
		shown = nx[0] if not nx.is_empty() else ""
	if shown != "" and _portrait != null and is_instance_valid(_portrait):
		var design: Dictionary = RobotDesign.of(shown)
		_portrait.show_robot(shown, int(GameState.flags.get("tier_" + shown, 0)), false,
			RobotDesign.parts(shown) if design.has("parts") else {}, str(design.get("glow", "")))
	for t: String in _counts:
		(_counts[t] as Label).text = str(fab.weight(t))
	var p: int = 1 if fab.paused() else 0
	if p != _paused_shown:  # restyle only on a change (no flicker under the cursor)
		_paused_shown = p
		_pause.text = tr("Resume") if p == 1 else tr("Pause")
		if p == 1:
			MachineKit.primary(_pause)  # paused: starting it again is the thing to press
		else:
			MachineKit.quiet(_pause)
			_pause.add_theme_font_size_override("font_size", 17)


func _process(delta: float) -> void:
	_t += delta
	if _t >= 0.5:
		_t = 0.0
		refresh()


## A plain progress bar: a cream fill in an inset steel groove.
class Bar extends Control:
	var frac: float = 0.0
	var dim: bool = false

	func _init() -> void:
		custom_minimum_size = Vector2(0, 8)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_style_box(MachineKit.fill(MachineKit.STEEL_DOWN, 3, 0, MachineKit.SEAM), r)
		if frac > 0.0:
			var w: float = maxf((size.x - 2.0) * frac, 4.0)
			draw_style_box(MachineKit.fill(Color(MachineKit.CREAM, 0.45 if dim else 0.85), 2, 0), Rect2(1.0, 1.0, w, size.y - 2.0))

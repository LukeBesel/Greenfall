extends CanvasLayer
## The storm chart (wind_run.gd): which island does Lumi make ready next? A sea chart with the storm
## drawn in at its edge, nearer with every island made ready, and the five islands with what is to
## be done there and how open to the wind they lie. The game stands still behind it. A pick calls
## run.pick(site); Esc / B keeps the pick there is.
## It never opens over a film or another screen: it waits a while for that to end, then lets it be.

const Sea := preload("res://planet/planets/tidewell/wind_chart_sea.gd")
const LAYER: int = 19            # over the HUD and the rocket's list, under documents and films
const WAIT_S: float = 12.0
const DEAF_S: float = 0.35       # a jump pressed as it opens picks nothing
const TICK := Color("8fd6a0")
const MOST_W: float = 880.0
const EDGE_M: float = 40.0
const APART := Vector2(0.62, 0.74)  # room for an island with its name, and its shutter on the board
const LOW: float = 560.0        # a window this low (interface scale 1.5) gets closer rows

var run: Node3D
var is_open: bool = false
var buttons: Dictionary = {}     # site -> Button, the waiting islands
var _root: Control
var _panel: PanelContainer
var _list: VBoxContainer
var _scroll: ScrollContainer
var _count: Label
var _sea: Sea
var _hint: PromptLabel
var _asked: float = 0.0          # seconds left to wait for another screen to close
var _age: float = 0.0
var _was_paused: bool = false
var _was_mouse: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _was_input: bool = false
var _hidden: Array[CanvasLayer] = []


func _init() -> void:
	name = "WindChart"
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_build()
	get_viewport().size_changed.connect(_fit)


func _exit_tree() -> void:
	if is_open:  # out to the title with the chart open
		is_open = false
		get_tree().paused = _was_paused


# --- What it says ---------------------------------------------------------------------------------

static func _t(text: String) -> String:
	return TranslationServer.translate(text)


static func _piece(spec: Dictionary) -> String:
	match "%s %d" % [spec.get("what", spec["do"]), int(spec["n"])]:
		"boat 2": return _t("two boats")
		"hopper 2": return _t("two hoppers")
		"freight 2": return _t("two loads of freight")
		"flame 2": return _t("two lamps")
		"flame 4": return _t("four lamps")
		"flame 6": return _t("six lamps")
		"shutters 2": return _t("two shutters")
		"shutters 4": return _t("four shutters")
		"shutters 5": return _t("five shutters")
		"chair 1": return _t("Grandad's chair")
	return ""


## "Two boats, four lamps".
static func work_words(work: Array) -> String:
	var parts := PackedStringArray()
	for spec: Dictionary in work:
		parts.append(_piece(spec))
	var all: String = ", ".join(parts)
	return all.left(1).to_upper() + all.substr(1)


static func open_words(open_: int) -> String:
	return [_t("Sheltered"), _t("Breezy"), _t("Wide open")][clampi(open_, 0, 2)]


## The list, in the order of wind_run.json: [{site, name, work, open, ready}].
static func rows_of(of: Node3D) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r: Dictionary in of.rows():
		var site: int = int(r["site"])
		out.append({"site": site, "name": HubPlan.hub_name("tidewell", site), "work": work_words(r["work"]), "open": int(r["open"]), "ready": of.is_ready(site)})
	return out


## Where the islands lie on a chart with home in the middle: x east, y north, all within -1..1.
## Direction as on the globe; distances are drawn closer together, and crowded ones moved apart.
static func places(hubs: Array[Vector3], sites: Array[int]) -> Array[Vector2]:
	var up: Vector3 = hubs[0].normalized()
	var east: Vector3 = Vector3.UP.cross(up).normalized()
	var north: Vector3 = up.cross(east)
	var out: Array[Vector2] = []
	var most: float = 0.001
	for s: int in sites:
		var d: Vector3 = hubs[s].normalized()
		var flat := Vector2(d.dot(east), d.dot(north)).normalized() * sqrt(up.angle_to(d))
		out.append(flat)
		most = maxf(most, maxf(absf(flat.x), absf(flat.y)))
	for i: int in out.size():
		out[i] /= most
	for turn: int in 40:
		for i: int in out.size():
			for j: int in range(-1, out.size()):  # -1: home
				if i == j:
					continue
				var from: Vector2 = out[j] if j >= 0 else Vector2.ZERO
				var away: Vector2 = (out[i] - from) / APART
				if away.length() < 1.0:
					out[i] += (away.normalized() if away.length() > 0.01 else Vector2.RIGHT) * APART * (1.0 - away.length()) * 0.5
			out[i] = out[i].clamp(-Vector2.ONE, Vector2.ONE)
	return out


## The way the wind blows over home, on the same chart.
static func wind_on_chart(home: Vector3, wind: Vector3) -> Vector2:
	var up: Vector3 = home.normalized()
	var east: Vector3 = Vector3.UP.cross(up).normalized()
	var v := Vector2(wind.dot(east), wind.dot(up.cross(east)))
	return v.normalized() if v.length() > 0.01 else Vector2.RIGHT


# --- The panel ------------------------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	_root.visible = false
	add_child(_root)
	_root.add_child(HoloFrame.vignette())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", SettingsPanel.glass())
	_panel.get_theme_stylebox("panel").set_content_margin_all(18)
	_panel.draw.connect(HoloFrame._edges.bind(_panel))
	center.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 9)
	_panel.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	var title: Label = Inst.text(tr("STORM CHART"), 21, BenchKit.HOLO, UITheme.face("semibold", 2))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(title)
	_count = Inst.text("", 15, Color(BenchKit.HOLO, 0.8), UITheme.face("semibold"))
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_count)
	col.add_child(head)
	col.add_child(_wrapped(tr("Which island do we make ready next?"), 17, Inst.CREAM))
	var both := HBoxContainer.new()
	both.add_theme_constant_override("separation", 16)
	both.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(both)
	_sea = Sea.new()
	_sea.size_flags_vertical = Control.SIZE_EXPAND_FILL
	both.add_child(_sea)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	both.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.minimum_size_changed.connect(_fit_list)
	col.minimum_size_changed.connect(_fit_list)
	_scroll.add_child(_list)
	col.add_child(_wrapped(tr("Open islands are easier while the wind is still low."), 14, Inst.MUTED))
	_hint = PromptLabel.new(tr("{ui_accept}  choose     {ui_cancel}  close"), 13)
	_hint.align_center = true
	col.add_child(_hint)


static func _wrapped(text: String, px: int, tint: Color, face: Font = null) -> Label:
	var l: Label = Inst.text(text, px, tint, face)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _fill() -> void:
	for old: Node in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	buttons.clear()
	var rows: Array[Dictionary] = rows_of(run)
	for r: Dictionary in rows:
		var b: Button = _row(r)
		_list.add_child(b)
		if not r["ready"]:
			buttons[int(r["site"])] = b
			b.pressed.connect(_pick.bind(int(r["site"])))
			b.focus_entered.connect(_sea.mark.bind(int(r["site"])))
			b.mouse_entered.connect(b.grab_focus)
	var ring: Array = buttons.values()
	for i: int in ring.size():
		var b: Button = ring[i]
		var before: NodePath = b.get_path_to(ring[wrapi(i - 1, 0, ring.size())])
		var after: NodePath = b.get_path_to(ring[wrapi(i + 1, 0, ring.size())])
		b.focus_neighbor_top = before
		b.focus_neighbor_left = before
		b.focus_previous = before
		b.focus_neighbor_bottom = after
		b.focus_neighbor_right = after
		b.focus_next = after
	var done: int = run.order().size()
	_count.text = tr("%d of %d ready") % [done, rows.size()]
	var sites: Array[int] = []
	sites.assign(rows.map(func(r: Dictionary) -> int: return int(r["site"])))
	var home: Vector3 = run.mail.hubs[0]
	_sea.show_islands(rows, places(run.mail.hubs, sites), HubPlan.hub_name("tidewell", 0),
		wind_on_chart(home, run.sky.call("wind_dir", home * run.mail.lane.radius)), float(done) / rows.size())


## A button that is as high as its two lines need.
func _row(r: Dictionary) -> Button:
	var b := Button.new()
	b.accessibility_name = "%s. %s. %s" % [r["name"], r["work"], tr("Ready") if r["ready"] else open_words(r["open"])]
	Inst.tab(b, false)
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 12)
	for side: String in ["top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 2 if _is_low() else 6)
	b.add_child(pad)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 10)
	pad.add_child(line)
	var words := VBoxContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	words.add_theme_constant_override("separation", 0)
	line.add_child(words)
	words.add_child(_wrapped(r["name"], 17, Inst.CREAM, UITheme.face("semibold")))
	if not r["ready"]:
		words.add_child(_wrapped(r["work"], 14, Inst.MUTED))
	var state := VBoxContainer.new()
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	state.add_theme_constant_override("separation", 1)
	line.add_child(state)
	var sign_ := Sea.WindSign.new()
	sign_.strength = -1 if r["ready"] else int(r["open"])
	state.add_child(sign_)
	var say: Label = Inst.text(tr("Ready") if r["ready"] else open_words(r["open"]), 13, TICK if r["ready"] else BenchKit.HOLO, UITheme.face("semibold"))
	say.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	state.add_child(say)
	if r["ready"]:
		b.disabled = true
		b.focus_mode = Control.FOCUS_NONE
		words.modulate.a = 0.6
	var grow: Callable = func() -> void: b.custom_minimum_size.y = pad.get_combined_minimum_size().y
	pad.minimum_size_changed.connect(grow)
	grow.call()
	return b


func _is_low() -> bool:
	return get_viewport().get_visible_rect().size.y < LOW


## The panel takes what the window leaves, at the largest interface scale 853 x 480.
func _fit() -> void:
	if _root == null or not is_inside_tree():
		return
	var w: float = minf(MOST_W, get_viewport().get_visible_rect().size.x - EDGE_M)
	_panel.custom_minimum_size.x = w
	_panel.get_theme_stylebox("panel").set_content_margin_all(13 if _is_low() else 18)
	_sea.custom_minimum_size = Vector2(w * 0.44, w * 0.32)
	_list.add_theme_constant_override("separation", 4 if _is_low() else 6)
	_fit_list()


## The list is as high as its rows, or as what the panel round it leaves; then it scrolls.
func _fit_list() -> void:
	if not is_inside_tree():
		return
	var round_it: float = _panel.get_combined_minimum_size().y - _sea.get_parent_control().get_combined_minimum_size().y
	var room: float = maxf(120.0, get_viewport().get_visible_rect().size.y - 12.0 - round_it)
	_scroll.custom_minimum_size.y = minf(_list.get_combined_minimum_size().y, room)


# --- Open and closed ------------------------------------------------------------------------------

func open() -> void:
	if is_open or run.phase() != "ready":
		return
	if _free():
		_show()
	else:
		_asked = WAIT_S


func _free() -> bool:
	return not run.mail._hopping() and not bool(run.world().get("orbit").call("any_screen_open")) and not StoryScene.busy(run.world())


func _process(delta: float) -> void:
	if is_open:
		_age += delta
		if not get_viewport().gui_get_focus_owner() in buttons.values():
			_focus_first()
		return
	if _asked <= 0.0:
		return
	_asked -= delta
	if run.phase() != "ready" or run.mail._hopping():
		_asked = 0.0
	elif _free():
		_asked = 0.0
		_show()


func _show() -> void:
	is_open = true
	_age = 0.0
	_was_paused = get_tree().paused
	_was_mouse = Input.mouse_mode
	var orbit: Object = run.world().get("orbit")
	var keys: PlayerInput = run.lumi().input as PlayerInput
	_was_input = keys != null and keys.enabled
	orbit.call("set_input", false)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hidden = HoloFrame.hide_hud(get_tree(), layer)
	_fill()
	_fit()
	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.18)
	Audio.play("blip", 1.0, -8.0)
	_focus_first()


## The island picked before, if it still waits, else the first that does.
func _focus_first() -> void:
	var b: Button = buttons.get(run.site_now()) as Button
	if b != null:
		b.grab_focus()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	HoloFrame.show_hud(_hidden)
	get_tree().paused = _was_paused
	if _was_input:
		run.world().get("orbit").call("on_modal_closed")
	InputGuard.give_back(_was_mouse)


func _pick(site: int) -> void:
	if not is_open or _age < DEAF_S:
		return
	run.pick(site)
	close()
	Audio.play("chime", 0.9, -12.0)


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		Audio.play("click", 1.0, -8.0)
		close()
	elif event.is_action_pressed("interact") and not event.is_action("ui_accept"):  # on a pad A is both: the button takes it
		get_viewport().set_input_as_handled()
		for site: int in buttons:
			if (buttons[site] as Button).has_focus():
				_pick(site)
				return


## Whatever the buttons did not use stops here.
func _unhandled_input(_event: InputEvent) -> void:
	if is_open:
		get_viewport().set_input_as_handled()

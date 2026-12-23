class_name EndingStats
extends CanvasLayer
## [ending] The numbers at the end of a planet: what this save did, read from GameState when the
## screen opens (values()). It lies over the stopped game between the ending film and the credits
## (story/verdance_ending.gd). Enter / A / a click on Continue goes on; Esc / B too.
## Dev: --verdance-ending --ending-shots=PREFIX saves a picture of it.

signal closed
signal closing  ## it starts to fade

const COUNT_S: float = 1.4  ## the numbers count up to their value in this long
const READ_S: float = 0.6  ## a key still held from the film cannot close it before this
const COLUMNS: int = 4
const TILE := Vector2(236, 116)
const GAP: int = 12
const EDGE: float = 16.0  ## kept free above and below
const STEP: int = 64  ## one press of up or down, when the page scrolls

var _root: Control
var _button: Button
var _tiles: Array[Dictionary] = []  # {label, value, format}
var _t: float = 0.0
var _done: bool = false
var _col: VBoxContainer
var _body: VBoxContainer
var _scroll: ScrollContainer


static func open(parent: Node) -> EndingStats:
	var s := EndingStats.new()
	s.name = "EndingStats"
	parent.add_child(s)
	return s


## The eight numbers, in reading order: [id, label, value, format]. All of them are lifetime counts
## the game keeps anyway (the Codex Stats page shows the same ones).
static func values() -> Array[Array]:
	var st: Dictionary = GameState.stats
	var out: Array[Array] = [
		["time", TranslationServer.translate("Time played"), _num(st, "time_played"), "time"],
		# Clean ground turns green by itself, so every hex cleaned (by Lumi or a robot) is one brought back.
		["hexes", TranslationServer.translate("Hexes restored"), _num(st, "hexes_cleaned"), "int"],
		["trash", TranslationServer.translate("Trash cleaned"), Codex.junk_kg("*"), "kg"],
		["cubes", TranslationServer.translate("Cubes earned"), BigNum.from_serialized(st.get("cubes_earned_total", [0.0, 0])).to_float(), "money"],
		["robots", TranslationServer.translate("Robots built"), _num(st, "robots_built"), "int"],
		["plants", TranslationServer.translate("Plants grown"), _num(st, "plants_sprouted"), "int"],
		["finds", TranslationServer.translate("Things found"), float(finds()), "int"],
		["songs", TranslationServer.translate("Songs collected"), float(Tunes.found_count()), "int"],
	]
	return out


## Curiosities, memory shards, treasures and trinkets: everything Lumi found by looking around.
static func finds() -> int:
	return EasterEggs.found_count() + _size("shards_found") + _size("treasures") + _size("trinkets")


static func _size(flag: String) -> int:
	var v: Variant = GameState.flags.get(flag)
	return (v as Array).size() if v is Array else 0


static func _num(st: Dictionary, key: String) -> float:
	var v: Variant = st.get(key, 0.0)
	return float(v) if v is float or v is int else 0.0


static func shown(value: float, format: String) -> String:
	match format:
		"time":
			return CodexScreen._time(value)
		"kg":
			return CodexScreen._kg(value)
		"money":
			return Currencies.have_text(value)
	return CodexScreen._int(value)


func _ready() -> void:
	layer = 36
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)
	var shade := ColorRect.new()  # the town stays in view behind the numbers
	shade.color = Color(0.015, 0.02, 0.025, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(centre)
	var col := VBoxContainer.new()
	_col = col
	col.add_theme_constant_override("separation", 14)
	centre.add_child(col)
	col.add_child(_head())
	# Large text on a small screen: the numbers scroll, the heading and Continue stay.
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.focus_mode = Control.FOCUS_NONE
	col.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_body)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	_body.add_child(grid)
	for v: Array in values():
		grid.add_child(_tile(str(v[1]), float(v[2]), str(v[3])))
	_body.add_child(_survey())
	_button = Button.new()
	_button.text = tr("Continue")
	_button.custom_minimum_size = Vector2(240, 48)
	_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_button.add_theme_font_size_override("font_size", 20)
	Inst.primary(_button)
	_button.pressed.connect(close)
	col.add_child(_button)
	_button.grab_focus()
	_root.resized.connect(_fit)
	_body.minimum_size_changed.connect(_fit_scroll)
	_fit()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.3)
	Audio.play("chime", 0.9, -8.0)
	_count(1.0 if Settings.reduced_motion else 0.0)


## A small window or a large interface: narrower, lower tiles, so that all of it stays on the screen.
func _fit() -> void:
	var view: Vector2 = _root.size
	if view.x < 1.0:
		return
	var w: float = minf(TILE.x, floorf((view.x - 48.0 - GAP * (COLUMNS - 1)) / COLUMNS))
	var low: bool = view.y < 560.0
	for box: VBoxContainer in [_col, _body]:
		box.add_theme_constant_override("separation", 8 if low else 14)
	for t: Dictionary in _tiles:
		(t["tile"] as Control).custom_minimum_size = Vector2(w, 92.0 if low else TILE.y)
		(t["label"] as Label).add_theme_font_size_override("font_size", 28 if low or w < 200.0 else 36)
		(t["name"] as Label).add_theme_font_size_override("font_size", 15 if low else 17)
	_button.custom_minimum_size.y = 42.0 if low else 48.0
	_fit_scroll()


## All of it where it fits, else a window on it with a bar.
func _fit_scroll() -> void:
	var gap: float = _col.get_theme_constant("separation")
	var rest: float = (_col.get_child(0) as Control).get_combined_minimum_size().y + _button.get_combined_minimum_size().y + 2.0 * gap
	var want: float = _body.get_combined_minimum_size().y
	var room: float = maxf(120.0, _root.size.y - 2.0 * EDGE - rest)
	var long: bool = want > room
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if long else ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size.y = room if long else 0.0


## Continue keeps the focus: up and down (keys, d-pad, stick) move the page.
func _scroll_by(event: InputEvent) -> bool:
	for a: StringName in [&"ui_down", &"ui_up"]:
		if MenuNav.pressed(event, a):
			if _scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				_scroll.scroll_vertical += STEP if a == &"ui_down" else -STEP
			return true
	return false


func _head() -> Control:
	var h: Control = Inst.header(Homeward.planet_name(maxi(Homeward.current_planet(), 0)))
	h.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return h


func _tile(label: String, value: float, format: String) -> Control:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Inst.panel(12))
	pc.custom_minimum_size = TILE
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 4)
	pc.add_child(vb)
	var number: Label = Inst.text("", 36, Inst.CREAM, Inst.strong())
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(number)
	var name_: Label = Inst.text(label, 17, Inst.MUTED)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(name_)
	_tiles.append({"tile": pc, "name": name_, "label": number, "value": value, "format": format})
	return pc


## How much of the planet is clean, as the HUD counts it, on a bar.
func _survey() -> Control:
	var k: int = maxi(Homeward.current_planet(), 0)
	var share: float = clampf(Homeward.stored_pct(k), 0.0, 1.0)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", Inst.panel(14))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	pc.add_child(vb)
	# TRANSLATORS: {pct} is a whole number, {planet} a planet's name.
	var line: Label = Inst.text(tr("{pct}% of {planet} is clean. Your robots keep going.").format({"pct": floori(share * 100.0 + 0.0001), "planet": Homeward.planet_name(k)}), 18)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(line)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.0
	bar.value = share
	bar.custom_minimum_size = Vector2(0, 10)
	bar.add_theme_stylebox_override("background", Inst.box(Color(1, 1, 1, 0.1), Color.TRANSPARENT, 0, 0))
	bar.add_theme_stylebox_override("fill", Inst.box(Inst.GREEN, Color.TRANSPARENT, 0, 0))
	vb.add_child(bar)
	return pc


func _count(k: float) -> void:
	for t: Dictionary in _tiles:
		(t["label"] as Label).text = shown(float(t["value"]) * k, str(t["format"]))


func _process(delta: float) -> void:
	if _done:
		return
	var dt: float = delta / maxf(Engine.time_scale, 0.001)
	var before: float = _t
	_t += dt
	if not Settings.reduced_motion and before < COUNT_S:
		_count(1.0 - pow(1.0 - clampf(_t / COUNT_S, 0.0, 1.0), 3.0))
	if _t > 3.0 and not DevHooks.has("ending-shots") and (DevHooks.has("autoplay") or DevHooks.args.keys().any(func(a: Variant) -> bool: return str(a).begins_with("walk-"))):
		close()  # the bots read it and go on, as a player would


func _input(event: InputEvent) -> void:
	if _done:
		get_viewport().set_input_as_handled()
		return
	if Settings.just_pressed(event, "ui_cancel") or Settings.just_pressed(event, "pause") or Settings.just_pressed(event, "ui_accept") or Settings.just_pressed(event, "interact"):
		get_viewport().set_input_as_handled()
		if _t >= READ_S:
			close()
	elif _scroll_by(event):
		get_viewport().set_input_as_handled()
	elif event is InputEventKey or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()  # no other screen opens over it


func close() -> void:
	if _done:
		return
	_done = true
	closing.emit()
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.35)
	tw.tween_callback(func() -> void:
		closed.emit()
		queue_free())

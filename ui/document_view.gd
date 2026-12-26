class_name DocumentView
extends CanvasLayer
## Reading a Memory Shard: a sheet of paper (or receipt, sign, log) with a button to put it away.

signal closed

var is_open: bool = false
var _root: Control
var _paper: PanelContainer
var _title: Label
var _body: Label
var _kind: Label
var _close: Button
var _page: ScrollContainer  # holds the text: a page too long for the screen scrolls, its button stays in sight


func _ready() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.05, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_paper = PanelContainer.new()
	_paper.custom_minimum_size = Vector2(520, 0)
	# Dark ink on light paper: the theme's dark drop shadow (made for light text) smeared it.
	var ink := Theme.new()
	ink.set_color("font_shadow_color", "Label", Color.TRANSPARENT)
	_paper.theme = ink
	center.add_child(_paper)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_paper.add_child(vb)
	_kind = UITheme.label("", 13, Color(0.35, 0.33, 0.3))
	vb.add_child(_kind)
	_title = UITheme.label("", 20, Color(0.15, 0.14, 0.12))
	vb.add_child(_title)
	_body = UITheme.label("", 17, Color(0.12, 0.11, 0.1))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	_page = ScrollContainer.new()
	_page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_page.follow_focus = false
	vb.add_child(_page)
	_page.add_child(_body)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	foot.alignment = BoxContainer.ALIGNMENT_END
	vb.add_child(foot)
	foot.add_child(PromptLabel.new("{interact}", 13, Color(0.4, 0.38, 0.35)))  # [deck]
	_close = Button.new()
	_close.text = tr("Close")
	_close.custom_minimum_size = Vector2(110, 40)
	_close.pressed.connect(close_doc)
	foot.add_child(_close)
	_root.resized.connect(_fit)
	_root.visible = false


const SIDE_M: float = 40.0    # paper beside the text, both sides together
const SCROLL_PX_S: float = 520.0


## [v6screens] The first of these that fits is taken: a wider paper, then smaller letters. What fits none
## of them scrolls (the longest papers with UI scale 1.5, or in German on 1280 x 720).
func _fit() -> void:
	var vs: Vector2 = _root.size
	var most: float = maxf(vs.x - 100.0, 480.0)
	var room: float = vs.y - _rest_height()
	var h: float = 0.0
	for look: Vector2i in [Vector2i(480, 17), Vector2i(600, 17), Vector2i(760, 17), Vector2i(760, 15)]:
		var w: float = minf(look.x, most)
		h = text_height(_body, w, look.y)
		if h <= room:
			break
	var over: bool = h > room
	_page.custom_minimum_size = Vector2(_body.custom_minimum_size.x + (_page.get_v_scroll_bar().get_combined_minimum_size().x + 8.0 if over else 0.0), clampf(h, 0.0, maxf(room, 80.0)))
	_page.scroll_vertical = 0
	_paper.custom_minimum_size.x = _page.custom_minimum_size.x + SIDE_M
	_paper.reset_size()


## What stands on the paper round the text, and a strip of the screen above and below it.
func _rest_height() -> float:
	var vb: Control = _page.get_parent() as Control
	var h: float = 16.0 + (_paper.get_theme_stylebox("panel") as StyleBox).get_minimum_size().y
	for c: Control in vb.get_children():
		if c != _page:
			h += c.get_combined_minimum_size().y
	return h + 10.0 * (vb.get_child_count() - 1)


## How high the text stands at this width and size of letters, before the containers are laid out.
static func text_height(label: Label, width: float, size: int) -> float:
	label.custom_minimum_size.x = width
	label.add_theme_font_size_override("font_size", size)
	label.size = Vector2(width, 0)
	return label.get_line_count() * (label.get_line_height() + label.get_theme_constant("line_spacing"))


## A long page follows the arrow keys, the stick and the wheel.
func _process(delta: float) -> void:
	if is_open:
		_page.scroll_vertical += roundi(Input.get_axis("ui_up", "ui_down") * SCROLL_PX_S * delta)


func show_doc(doc: Dictionary) -> void:
	var paper_col := Color(0.93, 0.9, 0.82)
	match str(doc.get("kind", "note")):
		"receipt": paper_col = Color(0.97, 0.97, 0.95)
		"drawing": paper_col = Color(0.98, 0.97, 0.92)
		"memo": paper_col = Color(0.9, 0.92, 0.94)
		"log": paper_col = Color(0.86, 0.9, 0.86)
		"sign": paper_col = Color(0.85, 0.75, 0.6)
		"poster": paper_col = Color(0.92, 0.85, 0.7)
		"voicemail": paper_col = Color(0.88, 0.9, 0.95)
		"letter": paper_col = Color(0.95, 0.93, 0.86)
		"contract": paper_col = Color(0.92, 0.93, 0.9)
	_paper.add_theme_stylebox_override("panel", UITheme.box(paper_col, Color(0, 0, 0, 0.2), 1, 2, 28))
	_kind.text = tr(str(doc["header"])) if doc.has("header") else tr("MEMORY SHARD  ·  %s") % tr(str(doc.get("kind", ""))).to_upper()
	_title.text = tr(str(doc.get("title", "")))
	_body.text = tr(str(doc.get("body", "")))
	is_open = true
	_fit()  # [v6screens]
	_root.visible = true
	_hidden_hud = HoloFrame.hide_hud(get_tree(), layer)  # [g7] the goal card was cut by the paper's edge
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_close.text = tr("Close")
	_close.grab_focus()
	Audio.play("whoosh", 1.4, -12.0, 0.04, "menu")


func close_doc() -> void:
	is_open = false
	_root.visible = false
	HoloFrame.show_hud(_hidden_hud)
	get_tree().paused = false
	closed.emit()


var _hidden_hud: Array[CanvasLayer] = []


## With the mouse alone a right click is "use", which closes the paper too.
func _input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if is_open and Settings.mouse_only and mb and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		close_doc()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and (Settings.just_pressed(event, "interact") or Settings.just_pressed(event, "pause") or Settings.just_pressed(event, "ui_cancel")):
		close_doc()
		get_viewport().set_input_as_handled()

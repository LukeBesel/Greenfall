class_name DocumentView
extends CanvasLayer
## Reading a Memory Shard: a sheet of paper (or receipt, sign, log) with typewriter text.

signal closed

var is_open: bool = false
var _root: Control
var _paper: PanelContainer
var _title: Label
var _body: Label
var _kind: Label


func _ready() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	add_child(_root)
	_root.add_child(MachineKit.backdrop())  # [machines] the world stays in view, warmer at the edges
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	_paper = PanelContainer.new()
	_paper.custom_minimum_size = Vector2(520, 0)
	center.add_child(_paper)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	_paper.add_child(vb)
	# [machines] A calm sheet of paper: plain ink, Barlow, no glow (docs/MACHINE_SCREENS.md).
	_kind = MachineKit.text("", 12, Color(0.38, 0.35, 0.3), MachineKit.caps_font())
	vb.add_child(_kind)
	_title = MachineKit.heading("", 23, Color(0.15, 0.13, 0.11))
	vb.add_child(_title)
	_body = MachineKit.text("", 17, Color(0.14, 0.12, 0.1))
	_body.add_theme_constant_override("line_spacing", 3)
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	_body.custom_minimum_size = Vector2(480, 0)
	vb.add_child(_body)
	var hint := PromptLabel.new(tr("{interact}  [k]/ Esc  [/k]close"), 13, Color(0.4, 0.38, 0.35))  # [deck]
	hint.child_entered_tree.connect(func(n: Node) -> void:  # [machines] plain ink on paper: no outline
		if n is Label:
			(n as Label).add_theme_constant_override("outline_size", 0)
			(n as Label).add_theme_constant_override("shadow_outline_size", 0)
			(n as Label).add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0)))
	vb.add_child(hint)
	_root.resized.connect(_fit)
	_root.visible = false


## [v6screens] On a short screen (UI scale 1.5) the paper gets wider and the text a little smaller,
## so a long page still fits (tools/ui_audit.gd).
func _fit() -> void:
	var vs: Vector2 = _root.size
	var short: bool = vs.y < 600.0
	var w: float = clampf(vs.x - 100.0, 480.0, 760.0) if short else 480.0
	_body.custom_minimum_size.x = w
	_paper.custom_minimum_size.x = w + 40.0
	_body.add_theme_font_size_override("font_size", 15 if vs.y < 520.0 else 17)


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
	var sb: StyleBoxFlat = MachineKit.plate(paper_col.darkened(0.04), 30, Color(0, 0, 0, 0.12), 2)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2(0, 6)
	_paper.add_theme_stylebox_override("panel", sb)
	_kind.text = tr(str(doc["header"])) if doc.has("header") else tr("M E M O R Y   S H A R D   ·   %s") % tr(str(doc.get("kind", ""))).to_upper()
	_title.text = tr(str(doc.get("title", "")))
	_body.text = tr(str(doc.get("body", "")))
	is_open = true
	_fit()  # [v6screens]
	_root.visible = true
	_hidden_hud = HoloFrame.hide_hud(get_tree(), layer)  # [g7] the goal card was cut by the paper's edge
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Audio.play("whoosh", 1.4, -12.0)


func close_doc() -> void:
	is_open = false
	_root.visible = false
	HoloFrame.show_hud(_hidden_hud)
	get_tree().paused = false
	closed.emit()


var _hidden_hud: Array[CanvasLayer] = []


func _input(event: InputEvent) -> void:
	if is_open and MachineKit.tab_closes(event):  # [machines3] Tab closes it, as it closes the workbench
		close_doc()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and (event.is_action_pressed("interact") or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
		close_doc()
		get_viewport().set_input_as_handled()

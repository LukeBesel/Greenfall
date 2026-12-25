extends CanvasLayer
## Lumi's works card, held up to read: his line at the top, a box for each of the 20 bases with its stamp or
## an empty ring, and what the works thinks of it. Opened at any punch clock (fun/clock.gd). It pauses the game
## like a paper (ui/document_view.gd) and closes with E or Esc.

signal closed

const Emblems := preload("res://planet/planets/anvil/fun/clock_emblems.gd")
const COLS: int = 5
const BUFF := Color(0.9, 0.83, 0.66)
const PRINT := Color(0.36, 0.2, 0.13)
const INK: Array[Color] = [Color(0.17, 0.2, 0.42, 0.9), Color(0.55, 0.13, 0.1, 0.88), Color(0.15, 0.33, 0.24, 0.9)]
const FAINT := Color(0.36, 0.2, 0.13, 0.28)

var is_open: bool = false
var _hidden_hud: Array[CanvasLayer] = []
var _boxes: Array[Control] = []


## One box of the card: the base's stamp, or the ring where it goes.
class Box:
	extends Control
	var id: String = ""
	var on: bool = false
	var order: int = 0
	var fresh: bool = false

	func _draw() -> void:
		var r: float = minf(size.x, size.y) * 0.5 - 3.0
		var mid: Vector2 = size * 0.5
		if not on:
			draw_arc(mid, r, 0.0, TAU, 40, FAINT, 1.5, true)
			return
		var col: Color = INK[order % INK.size()]
		var turn: float = sin(order * 2.7) * 0.2
		mid += Vector2(sin(order * 1.9), cos(order * 3.1)) * 2.0
		draw_arc(mid, r, 0.0, TAU, 48, col, 2.5, true)
		draw_arc(mid, r - 4.0, 0.0, TAU, 48, Color(col, 0.5), 1.0, true)
		Emblems.ink(self, id, mid, r * 0.68, col, turn)


func _init() -> void:
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS


## boxes: [{id, name, on}] in the order of the bases; text: {company, name, shift, height, foot}, translated.
func open(boxes: Array[Dictionary], text: Dictionary, newest: int = -1) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = UITheme.get_theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var card := PanelContainer.new()
	var plain := Theme.new()
	plain.set_color("font_shadow_color", "Label", Color.TRANSPARENT)
	card.theme = plain
	card.add_theme_stylebox_override("panel", UITheme.box(BUFF, Color(0.3, 0.2, 0.12, 0.6), 2, 4, 18))
	center.add_child(card)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 5)
	card.add_child(rows)
	rows.add_child(_line(str(text["company"]), 13, HORIZONTAL_ALIGNMENT_CENTER))
	rows.add_child(_line(str(text["name"]), 26, HORIZONTAL_ALIGNMENT_CENTER))
	var facts := HBoxContainer.new()
	facts.alignment = BoxContainer.ALIGNMENT_CENTER
	facts.add_theme_constant_override("separation", 28)
	facts.add_child(_line(str(text["shift"]), 16))
	facts.add_child(_line(str(text["height"]), 16))
	rows.add_child(facts)
	var rule := ColorRect.new()
	rule.color = PRINT
	rule.custom_minimum_size = Vector2(0, 2)
	rows.add_child(rule)
	var short: bool = get_viewport().get_visible_rect().size.y < 640.0  # a small window or a big UI scale
	var grid := GridContainer.new()
	grid.columns = COLS
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 3 if short else 7)
	rows.add_child(grid)
	for k: int in boxes.size():
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		var box := Box.new()
		box.id = str(boxes[k]["id"])
		box.on = bool(boxes[k]["on"])
		box.order = k
		box.custom_minimum_size = Vector2(118, 54 if short else 68)
		cell.add_child(box)
		var label: Label = _line(str(boxes[k]["name"]), 12, HORIZONTAL_ALIGNMENT_CENTER)
		label.modulate.a = 1.0 if box.on else 0.55
		cell.add_child(label)
		grid.add_child(cell)
		_boxes.append(box)
	var foot: Label = _line(str(text["foot"]), 15, HORIZONTAL_ALIGNMENT_CENTER)
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(foot)
	rows.add_child(PromptLabel.new(tr("{interact}  [k]/ Esc  [/k]close"), 13, Color(PRINT, 0.75)))
	MouseClose.inline(rows, tr("Close"), close)
	is_open = true
	_hidden_hud = HoloFrame.hide_hud(get_tree(), layer)
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if newest >= 0 and newest < _boxes.size() and not Settings.reduced_motion:
		_press(_boxes[newest])


func _line(text: String, px: int, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var out: Label = UITheme.label(text, px, PRINT)
	out.horizontal_alignment = align
	return out


## The new stamp settles onto the card.
func _press(box: Control) -> void:
	box.pivot_offset = box.custom_minimum_size * 0.5
	box.scale = Vector2.ONE * 1.5
	box.modulate.a = 0.0
	var fall: Tween = box.create_tween().set_parallel()
	fall.tween_property(box, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_property(box, "modulate:a", 1.0, 0.12)


func close() -> void:
	if not is_open:
		return
	is_open = false
	HoloFrame.show_hud(_hidden_hud)
	get_tree().paused = false
	closed.emit()
	queue_free()


## With the mouse alone a right click is "use", which closes the card too.
func _input(event: InputEvent) -> void:
	if is_open and MouseClose.leaves(event):
		get_viewport().set_input_as_handled()
		close()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and (Settings.just_pressed(event, "interact") or Settings.just_pressed(event, "pause") or Settings.just_pressed(event, "ui_cancel")):
		get_viewport().set_input_as_handled()
		close()

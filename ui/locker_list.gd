extends ListDetail
## Keep the shared price button and affordability checks. The large live preview
## replaces the ordinary item picture, so it gets the remaining vertical space.

var _goal_card: PanelContainer
var _hint: Label
var _amount: Label
var _bar: ProgressBar
var _turn: Label


func _ready() -> void:
	super._ready()
	# Mirror the Juno layout inside the Locker only.
	var body := _detail.get_parent()
	while body and body.get_parent() != self:
		body = body.get_parent()
	if body is HBoxContainer and body.get_child_count()==2:
		body.move_child(body.get_child(1),0)
	# The stand and progress card fill the area normally used by the detail spring.
	for child: Control in _detail.get_children():
		if child.get_class() == "Control" and child.size_flags_vertical & Control.SIZE_EXPAND:
			child.visible = false
	var plate := _d_name.get_parent() as PanelContainer
	plate.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	plate.remove_child(_d_name)
	var nav := HBoxContainer.new()
	plate.add_child(nav)
	nav.add_child(HoloFrame.step_button(-1,tr("Previous design"),page))
	_d_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_d_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_d_name.add_theme_color_override("font_color",Color.WHITE)
	nav.add_child(_d_name)
	nav.add_child(HoloFrame.step_button(1,tr("Next design"),page))
	_turn = ModelPreview.turn_hint()
	_detail.add_child(_turn)
	_counter.add_theme_font_size_override("font_size", 15)
	_counter.add_theme_color_override("font_color", Inst.CREAM)


## What a look is painted with: one colour, or paint with its accent stripe and lamp. Locked: a lock.
class Swatch extends Control:
	var colors: Array
	var locked := false

	func _init(chips: Array, hidden_color := false) -> void:
		locked = hidden_color
		colors = chips
		custom_minimum_size = Vector2(24, 22)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		# The lacquer, accent stripe and lamp use the same palette as the actual rig.
		draw_style_box(Inst.box(colors[0], Color(0, 0, 0, 0.45), 1), Rect2(0, 1, 24, 20))
		if locked:
			HoloFrame.draw_lock(self,Vector2(12,11))
			return
		if colors.size() == 3:
			draw_rect(Rect2(4, 2, 5, 18), colors[1])
			draw_circle(Vector2(17, 13), 4.5, Inst.INK, true, -1, true)
			draw_circle(Vector2(17, 13), 3, colors[2], true, -1, true)
		draw_line(Vector2(3, 4), Vector2(20, 4), Color(1, 1, 1, 0.42), 1)


func _style_row(b: Button, it: Dictionary) -> void:
	var row := it
	if it.has("progress_label"):
		# Only the count goes in the price tag. The whole goal gets a line in the card.
		row = it.duplicate()
		row["requires"] = it["progress_label"]
	super._style_row(b, row)
	var locked: bool = it.get("state","") == "locked" or it.get("purchase_sound",false) and not it.get("wearable",false)
	if not b or (not it.has("swatch") and not locked):
		return
	if locked:  # the lock stands in front of the name already
		for c: Node in (b.get_meta("parts")[4] as Node).get_children():
			if c is BenchKit.Glyph:
				c.hide()
	var box: CenterContainer = b.get_meta("parts")[0]
	if box.get_child_count() and box.get_child(0) is Swatch and box.get_child(0).locked == locked:
		return
	for child: Node in box.get_children():
		box.remove_child(child)
		child.queue_free()
	box.add_child(Swatch.new([Color("071522")] if locked else it["swatch"],locked))


## The tags in the face of the rest of the screen.
func _tag_label(t: String, col: Color) -> Label:
	var l := super._tag_label(t, col)
	l.add_theme_font_override("font", Inst.strong())
	return l


func _fit_picture() -> void:
	_d_icon_box.visible = false
	if _d_pic:
		_d_pic.visible = false


func _rebuild_cats(cats_here: Array[String]) -> void:
	super._rebuild_cats(cats_here)
	if _sel == "":
		for it: Dictionary in _cat_items():
			if it.get("tag", "") == tr("WORN"):
				_sel = it["id"]
				break


## A long list opens at the look that is worn, not at its top.
func _rebuild_rows(rows: Array) -> void:
	super._rebuild_rows(rows)
	if not _showing_row:
		_showing_row = true
		_show_row.call_deferred()


## The line under the list says how to get to the next look. A controller only walks the rows, so it
## comes into view with the last of them.
func _keep_row_in_view() -> void:
	super._keep_row_in_view()
	_show_foot()


func _select(id: String) -> void:
	super._select(id)
	_show_foot.call_deferred()


func _show_foot() -> void:
	if _rows.is_empty() or str(_rows.keys()[-1]) != _sel or not is_visible_in_tree():
		return
	var foot := _list.get_child(-1) as Label
	if foot:
		(_list.get_parent() as ScrollContainer).ensure_control_visible(foot)


func _show_detail(it: Dictionary) -> void:
	super._show_detail(it)
	_d_icon_box.visible = false
	_d_eyebrow.visible = false
	_d_cost.visible = _d_cost.visible and not it.get("price", {}).is_empty()
	if _goal_card == null:
		_build_goal_card()
	_goal_card.visible = it.has("progress_label")
	if _turn:  # the last line, under the picture; a silhouette has nothing to look at closer
		_turn.visible = not _goal_card.visible
		_detail.move_child(_turn, -1)
	if _goal_card.visible:
		_d_req.visible = false
		_hint.text = it["requires"]
		_amount.text = it["progress_label"]
		_bar.value = it["progress"]
		_bar.visible = _amount.text != ""


func _build_goal_card() -> void:
	_goal_card = PanelContainer.new()
	_goal_card.name = "GoalCard"
	_goal_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_goal_card.add_theme_stylebox_override("panel", Inst.box(Color(Inst.GRAPHITE, 0.62), Color(Inst.ICE, 0.12), 1, 16))
	_detail.add_child(_goal_card)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 12)
	_goal_card.add_child(col)
	var lock := BenchKit.Glyph.new("lock", 46, Inst.MUTED)
	lock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(lock)
	_hint = Inst.text("", 18, Inst.CREAM, Inst.strong())
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_hint)
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.step = 0.001
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = 8
	_bar.add_theme_stylebox_override("background", Inst.box(Inst.GRAPHITE, Inst.LINE, 1, 0))
	_bar.add_theme_stylebox_override("fill", Inst.box(Inst.ICE, Color.TRANSPARENT, 0, 0))
	col.add_child(_bar)
	_amount = Inst.text("", 16, Inst.MUTED, Inst.strong())
	_amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_amount.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_amount)

func page(step: int) -> void:
	var items := _cat_items()
	for i in items.size():
		if items[i].id == _sel:
			_select(items[wrapi(i+step,0,items.size())].id)
			return

class_name ChecklistCard
extends PanelContainer
## First-step guidance. A miniature version of the active beacon stays beside the
## task, with the bound input, step sequence and live count all kept separate.
## A finished step ticks green for a beat, then the next one slides in. After the last step the
## card says so and fades away. Other systems can borrow it for a one-off "NEXT STEP" (first seed).

const W: float = ObjectiveCard.W
const DONE_HOLD_S: float = 2.6

var tutorial: Tutorial
var _cap: Label
var _steps: Control
var _badge: Control
var _key_chip: PanelContainer
## [keys] The chip's key as its real badge (keyboard cap, mouse, pad button), following the device.
var _key_badge: KeyLabel
var _key: Label
var _picture: String = "star"
var _text: RichTextLabel
var _bar: Control
var _bar_label: Label
var _progress: float = -1.0
var _shown: float = 0.0
var _flash: float = 0.0
var _pending: String = ""
var _queued: bool = false  # Clearing the card is also a valid pending update.
var _first_steps: bool = false
var _fade: Tween
var _busy: bool = false
var _current: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(W, 0)
	size_flags_horizontal = Control.SIZE_SHRINK_END
	ObjectiveCard.frame(self)
	var body := HBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 10)
	add_child(body)
	_badge = Control.new()
	_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_badge.custom_minimum_size = Vector2(40, 40)
	_badge.draw.connect(_draw_badge)
	body.add_child(_badge)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(vb)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(head)
	_cap = UITheme.label("", 12, ObjectiveCard.ACCENT)
	ObjectiveCard.lettering(_cap, "bold", 1)
	_cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_cap)
	_steps = Control.new()
	_steps.custom_minimum_size = Vector2(62, 12)
	_steps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_steps.draw.connect(_draw_steps)
	head.add_child(_steps)
	var command := HBoxContainer.new()
	command.add_theme_constant_override("separation", 6)
	command.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(command)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text.add_theme_font_override("normal_font", UITheme.face("semibold"))
	_text.add_theme_font_size_override("normal_font_size", 19)
	_text.add_theme_color_override("default_color", ObjectiveCard.PAPER)
	_text.add_theme_color_override("font_shadow_color", Color.TRANSPARENT)
	command.add_child(_text)
	_key_chip = PanelContainer.new()
	_key_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_key_chip.add_theme_stylebox_override("panel", ObjectiveCard.key_style())
	_key = UITheme.label("", 15, ObjectiveCard.ACCENT)
	ObjectiveCard.lettering(_key, "bold")
	var kbox := HBoxContainer.new()
	kbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key_chip.add_child(kbox)
	kbox.add_child(_key)
	_key_badge = KeyLabel.make("", 18, ObjectiveCard.ACCENT)
	_key_badge.visible = false
	kbox.add_child(_key_badge)
	command.add_child(_key_chip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(row)
	_bar = Control.new()
	_bar.custom_minimum_size = Vector2(0, 8)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	row.add_child(_bar)
	_bar_label = UITheme.label("", 12, UITheme.MUTED)
	row.add_child(_bar_label)
	visible = false
	modulate.a = 0.0


## EventBus.tutorial_changed: the new step text ("" = checklist finished or hint cleared).
func set_text(text: String) -> void:
	if _busy:
		_pending = text
		_queued = true
		return
	if text == _current and visible:
		return
	var had: bool = visible and _current != ""
	if text == "":
		var finished: bool = tutorial != null and tutorial.done() and had and _first_steps
		if finished:
			_tick_then(func() -> void: _show_done())
		elif visible:
			_current = ""
			_fade_out(0.5)
		return
	var in_tutorial: bool = tutorial != null and not tutorial.done()
	if had:
		_tick_then(func() -> void: _show(text, true, in_tutorial))
	else:
		_show(text, false, in_tutorial)


func _show(text: String, slide: bool, in_tutorial: bool) -> void:
	if _fade and _fade.is_valid():
		_fade.kill()
	_current = text
	var key := ObjectiveCard.key_of(text)
	var parts := ObjectiveCard.split_key(_strip_bb(text), key)
	_key.text = parts[1]
	_key_chip.visible = _key.text != ""
	# [keys] A known key shows as its badge; the amber chip box steps back (not boxed twice).
	var keyed: String = KeyText.from_plain("[%s]" % _key.text) if _key.text != "" else ""
	var badge: bool = keyed != "" and KeyText.has_keys(keyed)
	if badge:
		_key_badge.set_keyed(keyed)
	_key_badge.visible = badge
	_key.visible = not badge
	_key_chip.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if badge else ObjectiveCard.key_style())
	_text.text = parts[0] if _key_chip.visible else text
	_picture = tutorial.picture() if in_tutorial else "star"
	_badge.queue_redraw()
	_flash = 0.0
	_first_steps = in_tutorial
	_cap.text = tr("FIRST STEPS") if in_tutorial else tr("NEXT STEP")
	_steps.visible = in_tutorial
	_steps.queue_redraw()
	_shown = 0.0
	_refresh_progress()
	visible = true
	var tw := create_tween().set_ignore_time_scale(true).set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.35)
	if slide:
		_text.modulate.a = 0.0
		tw.tween_property(_text, "modulate:a", 1.0, 0.3)
	else:
		_text.modulate.a = 1.0


## Green tick on the finished line for a beat, then run `next`.
func _tick_then(next: Callable) -> void:
	_busy = true
	_key_chip.visible = false
	_text.text = "[color=#9edba8]%s[/color]" % _strip_bb(_current)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_method(func(t: float) -> void:
		_flash = t
		_bar.queue_redraw()
		_steps.queue_redraw(), 0.0, 1.0, 0.25)
	tw.tween_interval(0.45)
	tw.tween_property(_text, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func() -> void:
		_busy = false
		next.call()
		if _queued:
			_queued = false
			var p: String = _pending
			_pending = ""
			set_text(p))


func _show_done() -> void:
	_current = ""
	_first_steps = false
	_picture = "check"
	_badge.queue_redraw()
	_text.text = "[color=#9edba8]%s[/color]" % tr(Tutorial.DONE_TEXT)
	_text.modulate.a = 1.0
	_cap.text = tr("FIRST STEPS  ·  DONE")
	_progress = -1.0
	_bar.get_parent().visible = false
	_steps.queue_redraw()
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_interval(DONE_HOLD_S)
	tw.tween_callback(func() -> void:
		if _current == "":
			_fade_out(0.9))


func _fade_out(d: float) -> void:
	_fade = create_tween().set_ignore_time_scale(true)
	var tw := _fade
	tw.tween_property(self, "modulate:a", 0.0, d)
	tw.tween_callback(func() -> void:
		if _current == "":
			visible = false)


static func _strip_bb(t: String) -> String:
	var re := RegEx.create_from_string("\\[[^\\]]*\\]")
	return re.sub(t, "", true)


func _refresh_progress() -> void:
	var pr: Array = tutorial.step_progress() if tutorial != null and not tutorial.done() else [-1.0, ""]
	_progress = float(pr[0])
	_bar_label.text = str(pr[1])
	_bar.get_parent().visible = _progress >= 0.0


func _process(delta: float) -> void:
	if visible:
		_cap.get_parent().visible = not Hotbar.radio_active()
	if not visible or _busy:
		return
	_refresh_progress()
	if _progress >= 0.0:
		_shown = lerpf(_shown, _progress, clampf(delta * 8.0, 0.0, 1.0))
		_bar.queue_redraw()


func _draw_bar() -> void:
	var w: float = _bar.size.x
	var y: float = _bar.size.y * 0.5 - 1.0
	_bar.draw_rect(Rect2(0, y, w, 2.0), Color(1, 1, 1, 0.14))
	_bar.draw_rect(Rect2(0, y, w * clampf(_shown if _flash <= 0.0 else 1.0, 0.0, 1.0), 2.0), ObjectiveCard.ACCENT.lerp(UITheme.GREEN, _flash))


func _draw_steps() -> void:
	if tutorial == null:
		return
	var n: int = Tutorial.STEPS.size()
	var cur: int = tutorial.step
	var step_width := _steps.size.x / n
	for i: int in n:
		var col := Color(ObjectiveCard.ICE, 0.23)
		if i < cur or tutorial.done():
			col = UITheme.GREEN
		elif i == cur:
			col = ObjectiveCard.ACCENT.lerp(UITheme.GREEN, _flash)
		_steps.draw_rect(Rect2(i * step_width + 2, floorf(_steps.size.y * 0.5) - 2, step_width - 3, 4), col)


func _draw_badge() -> void:
	var center := _badge.size * 0.5
	if _first_steps:
		_badge.draw_set_transform(center)
		Waypoint.Badge.draw_badge(_badge, _picture == "gear", false)
	else:
		var col := UITheme.GREEN if _picture == "check" else ObjectiveCard.ACCENT
		StepIcons.draw(_badge, _picture, center, 17.0, col, 1.8)

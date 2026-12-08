class_name StoryPause
extends CanvasLayer
## [intro2] Space (or pad A) pauses a story cinematic and resumes it (owner playtest #2). Esc / B
## skip. Pausing freezes the cinematic's clock (Engine.time_scale = 0: its timers, tweens, camera
## moves and the subtitle line all hold still) and shows a small "Paused" card.

var paused: bool = false
var _prev_scale: float = 1.0
var _card: Control


func _ready() -> void:
	layer = 46
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UITheme.get_theme()
	add_child(root)
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", UITheme.box(Color(0.02, 0.025, 0.035, 0.82), Color(1, 1, 1, 0.08), 1, 14, 16))
	c.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	c.grow_vertical = Control.GROW_DIRECTION_BOTH
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	c.add_child(vb)
	var t := UITheme.label(tr("Paused"), 26, Color(0.95, 0.94, 0.9))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	var h := PromptLabel.new(tr("{ui_accept}  resume   ·   {ui_cancel}  skip"), 13, Color(1, 1, 1, 0.6))  # [keys] badges of the device in use
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(h)
	_card = c
	c.visible = false


## [keys] The cinematic's corner hint as a PromptLabel template (badges of the device in use).
static func hint_template() -> String:
	return TranslationServer.translate("{ui_accept}  pause   ·   {ui_cancel}  skip")


## The corner hint as words ("[Enter]  pause   ·   [Esc]  skip").
static func hint() -> String:
	return KeyText.plain(hint_template())


## [keys] The corner hint for a cinematic (story/intro.gd, story/cine.gd): top right, its badges
## following the device in use.
static func hint_label(px: int, color: Color) -> PromptLabel:
	var l := PromptLabel.new(hint_template(), px, color)
	l.alignment = BoxContainer.ALIGNMENT_END
	l.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	l.offset_left = -300
	l.offset_right = -24
	l.offset_top = 24
	l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	return l


## True for the pause/resume key (Space, Enter, pad A).
static func is_pause_event(event: InputEvent) -> bool:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		return (event as InputEventKey).keycode == KEY_SPACE
	return event.is_action_pressed("ui_accept")


## True for skip (Esc, pad B, the pause action).
static func is_skip_event(event: InputEvent) -> bool:
	return event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")


func toggle() -> void:
	set_paused(not paused)


func set_paused(on: bool) -> void:
	if on == paused:
		return
	paused = on
	if on:
		_prev_scale = Engine.time_scale
		Engine.time_scale = 0.0
	else:
		Engine.time_scale = _prev_scale if _prev_scale > 0.0 else 1.0
	_card.visible = on
	Audio.hold_world("story_pause", on)  # [v8pause] owner item 78: the cinematic's sounds hold too


func _exit_tree() -> void:
	if paused:
		set_paused(false)

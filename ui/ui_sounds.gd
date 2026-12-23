class_name UISounds
extends Node
## Sounds for the screens in general, so no screen has to ask for them: every button, tab, switch, slider and
## popup that enters the tree gets its small sound (tools/sounds/ui.py). One node hook, like ReadableUI.
## A control whose own handler plays something keeps that sound alone: this waits until the handlers are
## through and stays silent when Audio started any sound in the last OWN_S. Meta "silent" on a control or on
## anything above it turns it off there. The focus sound is for keys and controller, never the mouse.
## Signals only: nothing runs per frame, and a paused game changes nothing (the sounds are on the UI bus).
## Started once, by the Settings autoload: add_child(UISounds.new()).

const SILENT := &"silent"
const HOOKED := &"_ui_sounds"
## A sound this fresh is the control's own.
const OWN_S: float = 0.06
## At most 12 slider sounds a second.
const SLIDER_GAP_MS: int = 84
const NAV: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev"]

## The one that listens (null before it starts).
static var node: UISounds
var _slider_ms: int = -SLIDER_GAP_MS
var _dragged: Slider
var _asked: bool = false  ## one sound a moment: the first asked for


func _enter_tree() -> void:
	node = self
	get_tree().node_added.connect(_on_added)


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_added)
	if node == self:
		node = null


func _on_added(n: Node) -> void:
	if n is Control:
		if n is BaseButton or n is Slider or n is TabBar:  # a TabContainer's tabs are a TabBar inside it
			_hook(n as Control)
	elif n is Popup and (n as Popup).theme_type_variation != &"TooltipPanel":
		_hook_popup(n as Popup)


func _hook(c: Control) -> void:
	if c.has_meta(HOOKED):  # it moved to another parent
		return
	c.set_meta(HOOKED, true)
	c.focus_entered.connect(_on_focus.bind(c))
	if c is OptionButton or c is MenuButton:
		pass  # its popup speaks
	elif c is BaseButton:
		(c as BaseButton).pressed.connect(_on_pressed.bind(c))
		(c as BaseButton).toggled.connect(_on_toggled.bind(c))
	elif c is Slider:
		(c as Slider).drag_started.connect(func() -> void: _dragged = c as Slider)
		(c as Slider).drag_ended.connect(func(_changed: bool) -> void: _dragged = null)
		(c as Slider).value_changed.connect(_on_slid.bind(c))
	else:
		(c as TabBar).tab_changed.connect(_on_tab.bind(c, Engine.get_process_frames()))


func _hook_popup(p: Popup) -> void:
	if p.has_meta(HOOKED):
		return
	p.set_meta(HOOKED, true)
	p.about_to_popup.connect(_ask.bind("ui_open", p))
	p.popup_hide.connect(_ask.bind("ui_close", p))


func _on_pressed(b: BaseButton) -> void:
	if not b.toggle_mode:
		_ask("ui_press", b)


## Only by the player's hand: a screen that sets its switches to the saved values says nothing.
func _on_toggled(on: bool, b: BaseButton) -> void:
	if not (b.has_focus() or b.is_hovered()):
		return
	if b.button_group:  # one of a row: a tab. The one that goes out is silent.
		if on:
			_ask("ui_tab", b)
	else:
		_ask("ui_toggle_on" if on else "ui_toggle_off", b)


func _on_tab(_tab: int, t: TabBar, born: int) -> void:
	if Engine.get_process_frames() != born and t.is_visible_in_tree():  # not while the screen is built
		_ask("ui_tab", t)


func _on_slid(_value: float, s: Slider) -> void:
	if s != _dragged and not s.has_focus():
		return
	var now: int = Time.get_ticks_msec()
	if now - _slider_ms >= SLIDER_GAP_MS:
		_slider_ms = now
		_ask("ui_slider", s)


## A screen that puts the focus on its first button is silent: no direction is held then.
func _on_focus(c: Control) -> void:
	for a: StringName in NAV:
		if Input.is_action_pressed(a):
			_ask("ui_focus", c)
			return


func _ask(sound: String, from: Node) -> void:
	if _asked or is_silent(from):
		return
	_asked = true
	_play.call_deferred(sound)  # the control may be gone by then: its name is not needed


func _play(sound: String) -> void:
	_asked = false
	if not just_played():
		Audio.play(sound)


static func is_silent(n: Node) -> bool:
	while n:
		if n.has_meta(SILENT) and bool(n.get_meta(SILENT)):
			return true
		n = n.get_parent()
	return false


## Audio started a sound within OWN_S.
static func just_played() -> bool:
	for p: AudioStreamPlayer in Audio._players:
		if p.playing and not p.stream_paused and p.get_playback_position() < OWN_S * p.pitch_scale:
			return true
	return false

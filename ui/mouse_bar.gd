class_name MouseBar
extends CanvasLayer
## "Play with the mouse only" (Settings.mouse_only): hands the mouse's buttons and wheel to
## SphereInput.mouse_event, and shows the bar with everything that has no button of its own. The bar
## opens on the wheel turned down, two fingers swiped down on a trackpad, or a right click with the
## left button held. The pointer is free and Lumi stands still while it is up; the world goes on.
## A button gives the keys back first and then acts, so the action meets the world as a key would.
## Walking, scooping and boosting go on after the bar, not after a screen opened from it.

# l10n:begin
const BUTTONS: Array[Array] = [
	["walk", "Walk"], ["use", "Use"], ["bale", "Bale"], ["jump", "Jump"], ["boost", "Boost"],
	["juno", "Juno"], ["map", "Map"], ["goals", "Goals"], ["zoom_in", "Zoom in"], ["zoom_out", "Zoom out"],
	["tool", "Next tool"], ["scoop", "SCOOP"], ["drop", "Drop"], ["pause", "Pause"], ["close", "Close"],
]
# l10n:end
## Buttons that open a screen: the action whose key does it.
const SCREENS: Dictionary[String, String] = {"juno": "open_juno", "map": "open_globe", "goals": "open_goals", "pause": "pause"}
const COLUMNS: int = 5
const BUTTON := Vector2(148, 60)

var world: Node
var is_open: bool = false
var _buttons: Dictionary[String, Button] = {}
## What went on when the bar opened (SphereInput.keep).
var _kept: Dictionary = {}
var _click_out: bool = false  # a click beside the bar began


static func of(w: Node) -> MouseBar:
	return w.get_node_or_null("MouseBar") as MouseBar if is_instance_valid(w) else null


func _ready() -> void:
	name = "MouseBar"
	layer = 13  # over the HUD, under every screen
	process_mode = Node.PROCESS_MODE_ALWAYS  # a screen that stops the game over it still puts it away
	visible = false
	var beside := Control.new()
	beside.set_anchors_preset(Control.PRESET_FULL_RECT)
	beside.gui_input.connect(_on_beside)
	add_child(beside)
	var box := PanelContainer.new()
	box.theme = UITheme.get_theme()
	box.add_theme_stylebox_override("panel", Inst.panel(12))
	box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.offset_bottom = -24.0
	add_child(box)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", Inst.GAP)
	grid.add_theme_constant_override("v_separation", Inst.GAP)
	box.add_child(grid)
	for e: Array in BUTTONS:
		var b := Button.new()
		b.name = "Bar_" + str(e[0])
		b.custom_minimum_size = BUTTON
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(press.bind(str(e[0])))
		grid.add_child(b)
		_buttons[str(e[0])] = b


func _so() -> SliceOrbit:
	return world.get("orbit") as SliceOrbit if is_instance_valid(world) else null


func _keys() -> SphereInput:
	var patch: Variant = world.get("patch") if is_instance_valid(world) else null
	return (patch as Object).get("input") as SphereInput if is_instance_valid(patch) else null


func _hotbar() -> Hotbar:
	var hud: Variant = world.get("hud") if is_instance_valid(world) else null
	return (hud as Object).get("hotbar") as Hotbar if is_instance_valid(hud) else null


# --- Opening and closing ------------------------------------------------------------------------

func open() -> bool:
	var so := _so()
	var keys := _keys()
	if is_open or so == null or keys == null or not keys.in_play() or StoryScene.busy(world):
		return false
	_kept = keys.keep()
	is_open = true
	visible = true
	_click_out = false
	so.set_input(false)
	keys._sync()  # even a bar opened and closed between ticks takes the keys
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh()
	return true


## Puts the bar away and gives play its keys back, with `go_on` still going on. Returns the input, or
## null when something else has the screen now (it gives the keys back itself).
func shut(go_on: Dictionary, give_back: bool = true) -> SphereInput:
	if not is_open:
		return null
	is_open = false
	visible = false
	_kept = {}
	var so := _so()
	var keys := _keys()
	if not give_back or so == null or keys == null:
		return null
	so.on_modal_closed()
	keys._sync()  # it sees the keys come back now, or it would forget what follows as pressed before
	keys.resume(go_on)
	return keys


func _refresh() -> void:
	var bar := _hotbar()
	for e: Array in BUTTONS:
		var id: String = str(e[0])
		var b: Button = _buttons[id]
		b.text = tr(str(e[1]))
		if id == "close":
			Inst.primary(b)
		elif id in ["walk", "boost", "scoop"]:
			Inst.tab(b, bool(_kept.get(id, false)))  # lit while it is on: a press stops it
		else:
			Inst.secondary(b)
	# The same button operates the scoop, seeds and watering can. Offer it here
	# when the player gave left click to something else.
	_buttons["scoop"].visible = not Settings._bound("scoop", Settings._mouse(MOUSE_BUTTON_LEFT))
	if bar != null and is_instance_valid(bar.patch) and bar.patch.tool >= 0 and bar.patch.tool < Hotbar.TOOLS.size():
		_buttons["scoop"].text = tr(str(Hotbar.TOOLS[bar.patch.tool]["name"]))
	var keys := _keys()
	_buttons["drop"].visible = keys != null and keys._carried_n() > 0
	_buttons["tool"].visible = bar != null and bar.unlocked_count() >= 2  # the wheel no longer changes it


## Something else took the screen while the bar was up: a film, a document, a flight.
func _covered() -> bool:
	var so := _so()
	return so == null or get_tree().paused or so.any_modal_open() or so.overlay_open() or StoryScene.busy(world) \
		or world.get("launching") == true or (so.sites != null and so.sites.hop != null and so.sites.hop.flying)


func _process(_delta: float) -> void:
	if not is_open:
		return
	if _covered():
		shut({}, false)
	elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- The buttons ----------------------------------------------------------------------------------

func press(id: String) -> void:
	if not is_open:
		return
	if id in ["zoom_in", "zoom_out"]:  # often wanted twice: the bar stays
		_so().cam.zoom_by(0.88 if id == "zoom_in" else 1.13)
		return
	if SCREENS.has(id):
		shut({})
		MouseClose.send(self, SCREENS[id])  # as its key: whoever opens it checks whether it may
		return
	var go_on: Dictionary = _kept
	if id in ["walk", "scoop"]:
		go_on[id] = not bool(go_on.get(id, false))
	elif id == "boost":
		go_on["boost"] = not bool(go_on.get("boost", false))
		if go_on["boost"]:
			go_on["walk"] = true  # a boost ends at once in a robot that stands
	var keys := shut(go_on)
	if keys == null:
		return
	match id:
		"use":
			keys.ask_use()
		"bale":
			keys.ask("cube")
		"jump", "drop":
			keys.ask(id)
		"tool":
			if _hotbar():
				_hotbar().cycle(1)


# --- Input ------------------------------------------------------------------------------------------

## A click beside the bar closes it, once it is let go: still down, it would scoop.
func _on_beside(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		_click_out = true
	elif _click_out:
		shut(_kept)


func _input(event: InputEvent) -> void:
	if is_open:
		var mb := event as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			return  # let the controls finish the click, even if left also pauses in play
		if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause") \
				or (mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT):
			shut(_kept)
		elif not (event is InputEventPanGesture or mb != null):
			return
		get_viewport().set_input_as_handled()
		return
	# A free pointer in play: the first click only captures it, as in every mode (slice_orbit.gd).
	if not Settings.mouse_only or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	var keys := _keys()
	if keys == null:
		return
	var took: int = keys.mouse_event(event)
	if took == SphereInput.Took.NO:
		return
	get_viewport().set_input_as_handled()
	if took == SphereInput.Took.BAR:
		open()

class_name UIFeel
extends Node
## [focus] How every menu feels to use, in one place on the root (survives scene changes):
##   - MenuNav (ui/menu_nav.gd): the left stick moves the focus like the d-pad, a held stick or
##     d-pad repeats (first step at once, the next after FIRST_REPEAT s, then every REPEAT s),
##     sliders step by a sensible amount, the focus never stops on a disabled button, and it comes
##     back to the last control when a sub-panel closes;
##   - FocusRing (ui/focus_ring.gd): one calm amber hairline with an underline round the focused
##     control, shown while the keyboard or a pad drives the menus (never for the mouse);
##   - the look stick scrolls the text or list on screen (credits, the Codex, the artists);
##   - TipPanel (ui/tooltip_panel.gd): one tooltip for the whole game, for the hovered control and,
##     on keys / pad, for the focused one.
## Installed once by UITheme.get_theme() (every screen asks for the theme), so no scene needs to
## know about it.

static var _inst: UIFeel

## true while the mouse is what the player uses last (the ring hides, tooltips follow the cursor).
var pointer: bool = true
var nav: MenuNav
var ring: FocusRing
var tip: TipPanel


static func ensure() -> void:
	if is_instance_valid(_inst) or Engine.is_editor_hint():
		return
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	_inst = UIFeel.new()
	_inst.name = "UIFeel"
	tree.root.add_child.call_deferred(_inst)


static func get_feel() -> UIFeel:
	return _inst if is_instance_valid(_inst) else null


## The mouse is in use (no focus ring; tooltips for the hovered control only).
static func pointer_mode() -> bool:
	return _inst.pointer if is_instance_valid(_inst) else true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	nav = MenuNav.new()
	nav.name = "MenuNav"
	add_child(nav)
	ring = FocusRing.new()
	ring.name = "FocusRing"
	add_child(ring)
	tip = TipPanel.new()
	tip.name = "TipPanel"
	add_child(tip)
	# Godot's own tooltip popup is made invisible (TipPanel draws them all): the game theme hides it
	# under every themed screen, this theme on the root under anything else.
	if get_tree().root.theme == null:
		get_tree().root.theme = UITheme.silent_tooltip_theme()


## Pixels a second with the look stick held all the way.
const SCROLL_SPEED: float = 900.0
var _scroll_for: Control  # the focused control _scroll was looked up for
var _scroll: ScrollContainer
var _scroll_rest: float = 0.0


func _process(delta: float) -> void:
	if not Settings.last_input_pad:
		return
	var push: float = Input.get_axis("look_up", "look_down")
	if absf(push) < 0.1:
		_scroll_for = null
		return
	var f: Control = nav.menu_focus()
	if f == null or MenuNav._in_stick_screen(f):
		return
	if f != _scroll_for or not is_instance_valid(_scroll):
		_scroll_for = f
		_scroll = scroll_near(f)
		_scroll_rest = 0.0
	if _scroll == null or _scroll.has_meta("pad_scroll"):  # (PadScroll moves that one: it went twice as fast)
		return
	_scroll_rest += push * absf(push) * SCROLL_SPEED * delta
	var whole: int = int(_scroll_rest)
	_scroll_rest -= whole
	_scroll.scroll_vertical += whole


## What the look stick scrolls while `f` has the focus: text beside it that nothing else can move
## (the Codex's page, the credits), else the list it stands in. Only on its own screen.
static func scroll_near(f: Control) -> ScrollContainer:
	var list: ScrollContainer = null
	var n: Node = f
	while n != null and not n is CanvasLayer and not n is Window:
		if n is ScrollContainer and list == null and _scrolls(n as ScrollContainer):
			list = n as ScrollContainer
		for c: Node in n.find_children("*", "ScrollContainer", true, false):
			if not c.is_ancestor_of(f) and _scrolls(c as ScrollContainer):
				return c as ScrollContainer
		if "is_open" in n:
			break
		n = n.get_parent()
	return list


static func _scrolls(sc: ScrollContainer) -> bool:
	var bar: VScrollBar = sc.get_v_scroll_bar()
	return sc.is_visible_in_tree() and bar.max_value > bar.page + 1.0


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_drop_engine_tip()
	if event is InputEventMouseMotion:
		if (event as InputEventMouseMotion).relative.length() >= 3.0:
			pointer = true
	elif event is InputEventMouseButton:
		if (event as InputEventMouseButton).pressed:
			pointer = true
	elif event is InputEventKey:
		if (event as InputEventKey).pressed:
			pointer = false
	elif event is InputEventJoypadButton:
		if (event as InputEventJoypadButton).pressed:
			pointer = false
	elif event is InputEventJoypadMotion:
		if absf((event as InputEventJoypadMotion).axis_value) >= 0.5:
			pointer = false


## Godot closes its own tooltip popup with Esc / B and keeps that press for itself. The popup is drawn as
## nothing here, so a page under a resting mouse needed two presses. It goes before Godot looks for it
## (_input runs first). free(), not queue_free(): it has to be gone within this same event.
func _drop_engine_tip() -> void:
	for w: Window in get_viewport().get_embedded_subwindows():
		if w is PopupPanel and w.theme_type_variation == &"TooltipPanel":
			w.free()


## [focus] Is `c` part of a menu screen (not the HUD, not the world)? Menus live on CanvasLayers
## from MENU_LAYER up; the title screen sits on the root canvas.
const MENU_LAYER: int = 10


static func in_menu(c: Control) -> bool:
	if c == null or not is_instance_valid(c) or not c.is_inside_tree():
		return false
	var cl: CanvasLayer = c.get_canvas_layer_node()
	if cl != null and cl.layer >= MENU_LAYER:
		return true
	var cs: Node = c.get_tree().current_scene
	return cs != null and cs.scene_file_path == "res://scenes/main_menu.tscn"


## The CanvasLayer number a control draws on (0 = the root canvas).
static func layer_of(c: Control) -> int:
	var cl: CanvasLayer = c.get_canvas_layer_node() if c and c.is_inside_tree() else null
	return cl.layer if cl else 0


## A control's rectangle on the screen canvas (what a CanvasLayer with no transform draws in),
## cut to the scroll areas and clipping parents it sits in. Rect2() when nothing of it shows.
static func screen_rect(c: Control) -> Rect2:
	var r: Rect2 = c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
	var p: Node = c.get_parent()
	while p != null and not (p is CanvasLayer) and not (p is Window):
		var pc: Control = p as Control
		if pc and pc.clip_contents and pc.is_visible_in_tree():
			var clip: Rect2 = pc.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, pc.size)
			r = r.intersection(clip)
			if r.size.x <= 0.5 or r.size.y <= 0.5:
				return Rect2()
		p = p.get_parent()
	return r


## The opacity a control is drawn with (its own and its parents' modulate), 0..1.
static func shown_alpha(c: Control) -> float:
	var a: float = c.self_modulate.a
	var n: Node = c
	while n != null and n is CanvasItem:
		a *= (n as CanvasItem).modulate.a
		n = n.get_parent()
	if n is CanvasLayer and not (n as CanvasLayer).visible:
		return 0.0
	return clampf(a, 0.0, 1.0)

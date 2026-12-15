class_name SaveIndicator
extends Control
## A small, quiet "Saved" mark at the bottom-right of the HUD each time the game saves
## (EventBus.game_saved: the autosave every minute, focus loss, travel). A thin ring draws itself
## closed once, a tick appears in it, and the word fades in beside it; it holds about 1.2 s and
## fades out. Cream on a soft dark halo like the HUD's labels: no box, no colour, no sound.
## Never while a film, the map, photo mode, a garden or telescope view (the HUD is hidden), a menu
## or panel (a modal is open, the game is paused) or the loading screen has the screen, and not
## with the Hidden HUD (Settings.hud_mode). Reduced motion: the ring is drawn whole, no sweep.
## It sits above the key-hint pill while that shows (it shares the corner).
## Dev: --save-mark=hold shows it and keeps it up (stills); --save-mark=loop shows it every 5 s.

const IN_S: float = 0.22
const HOLD_S: float = 1.2
const OUT_S: float = 0.55
const SWEEP_S: float = 0.5  # the ring closing (ease out)
const MARGIN := Vector2(26.0, 26.0)  # from the screen's bottom-right corner (the HUD's 22 + the halo)
const GAP_OVER_HINTS: float = 10.0
const TEXT_PX: int = 12
const RING_R: float = 6.5
const ICON_GAP: float = 8.0
const INK := Color(0.93, 0.92, 0.88)  # UITheme.CREAM, a touch lighter for 12 px on the world
const HALO := Color(0.0, 0.0, 0.0, 0.5)

var hud: CanvasLayer
var world: Node
var _age: float = -1.0  # seconds since it came up (the ring and the tick); < 0: hidden
var _alpha: float = 0.0  # 0..1, eased when drawn
var _hold: float = 0.0  # seconds left before it fades out
var _font: Font
var _word: String = ""
var _dev: String = ""
var _loop_t: float = 0.0


## Adds the mark to the HUD (scenes/slice_orbit.gd, where the HUD is made).
static func attach(p_hud: CanvasLayer, p_world: Node) -> SaveIndicator:
	var s := SaveIndicator.new()
	s.name = "SaveIndicator"
	s.hud = p_hud
	s.world = p_world
	p_hud.add_child(s)
	return s


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_font = UITheme.face("semibold", 2)
	_word = tr("Saved").to_upper()
	modulate.a = 0.0
	EventBus.game_saved.connect(show_saved)
	_dev = DevHooks.get_s("save-mark", "") if DevHooks.has("save-mark") else ""


## Shows the mark, or keeps it up a little longer if it is showing already (the ring does not
## start over).
func show_saved() -> void:
	if not may_show():
		return
	if _age < 0.0:
		_age = 0.0
		_alpha = 0.0
		_hold = IN_S + HOLD_S
	else:
		_hold = maxf(_hold, HOLD_S)


## Whether the HUD is the player's screen now (see the header).
func may_show() -> bool:
	if Settings.hud_mode == Settings.HudMode.HIDDEN or Loader.busy() or not is_inside_tree() or get_tree().paused:
		return false
	if hud != null and not hud.visible:
		return false
	if world != null and world.has_method("any_modal_open") and bool(world.call("any_modal_open")):
		return false
	return true


func _process(delta: float) -> void:
	if _dev == "hold":
		show_saved()
	elif _dev == "loop":
		_loop_t += delta
		if _loop_t >= 5.0:
			_loop_t = 0.0
			show_saved()
	if _age < 0.0:
		return
	if not may_show():
		_hold = 0.0  # something took the screen: let it go quietly
	_age += delta
	_hold -= delta
	if _hold > 0.0:
		_alpha = minf(_alpha + delta / IN_S, 1.0)
	else:
		_alpha = maxf(_alpha - delta / OUT_S, 0.0)
		if _alpha <= 0.0:
			_age = -1.0
	modulate.a = ease_out(_alpha) if _hold > 0.0 else _alpha * _alpha * (3.0 - 2.0 * _alpha)
	queue_redraw()


static func ease_out(x: float) -> float:
	var c: float = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - c, 3.0)


## Where the mark sits: bottom-right, above the key-hint pill while that shows.
func _anchor() -> Vector2:
	var vp: Vector2 = size
	var bottom: float = vp.y - MARGIN.y
	var hints: Variant = hud.get("_hints") if hud != null else null
	if hints is Control:
		var hc: Control = hints
		var mc: Control = hc.get_parent() as Control
		var shown: float = hc.modulate.a * (mc.modulate.a if mc else 1.0)
		if hc.is_visible_in_tree() and shown > 0.05 and hc.size.y > 1.0:
			var r: Rect2 = hc.get_global_rect()
			if r.position.x + r.size.x > vp.x * 0.5:
				bottom = minf(bottom, r.position.y - GAP_OVER_HINTS)
	return Vector2(vp.x - MARGIN.x, bottom)


func _draw() -> void:
	if _age < 0.0 or _font == null:
		return
	var at: Vector2 = _anchor()
	var tw: float = _font.get_string_size(_word, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_PX).x
	var asc: float = _font.get_ascent(TEXT_PX)
	var cap: float = asc * 0.72  # roughly the cap height: the ring centres on the capitals
	var base := Vector2(at.x - tw, at.y)
	var c := Vector2(base.x - ICON_GAP - RING_R, at.y - cap * 0.5)
	# The ring closes once (from 12 o'clock, clockwise); reduced motion: whole at once.
	var k: float = 1.0 if Settings.reduced_motion else ease_out(_age / SWEEP_S)
	var tick: float = 1.0 if Settings.reduced_motion else clampf((_age - SWEEP_S * 0.6) / 0.18, 0.0, 1.0)
	var a0: float = -PI * 0.5
	var a1: float = a0 + TAU * k
	draw_arc(c, RING_R, a0, a1, 40, HALO, 4.0, true)
	if tick > 0.0:
		draw_polyline(_tick_points(c), Color(HALO, HALO.a * tick), 4.0, true)
	draw_arc(c, RING_R, a0, a1, 40, Color(INK, 0.85), 1.4, true)
	if tick > 0.0:
		draw_polyline(_tick_points(c), Color(INK, 0.95 * tick), 1.5, true)
	draw_string_outline(_font, base, _word, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_PX, 5, HALO)
	draw_string(_font, base, _word, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_PX, Color(INK, 0.92))


static func _tick_points(c: Vector2) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(-2.7, 0.1), c + Vector2(-0.8, 2.1), c + Vector2(2.9, -1.9)])

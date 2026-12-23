class_name FocusRing
extends CanvasLayer
## [focus] The one focus mark of every menu: an amber hairline round the focused control with a
## solid underline (art rules: amber = what you can use next; calm, no glow). Drawn on its own
## layer just above the focused control's layer, so a screen on top still covers it. It shows
## while keys or a pad drive the menus and fades out when the mouse moves; a step glides to the
## next control in GLIDE s (a snap with Reduced motion). The controls' own focus boxes are made
## empty while they hold the focus, so there is one look everywhere (a control can keep its own
## with the meta "own_focus").

const GLIDE: float = 0.08
const FADE_IN: float = 10.0  # per second
const FADE_OUT: float = 7.0
const PAD: float = 3.0

static var _empty: StyleBoxEmpty

var _mark: _Mark
var _owner_c: Control = null
var _alpha: float = 0.0
var _from: Rect2
var _to: Rect2
var _t: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 11
	_mark = _Mark.new()
	add_child(_mark)
	get_viewport().gui_focus_changed.connect(_quiet_own_box)


## The control's own focus box goes the moment it takes the focus (not a frame later); the meta
## tells the layout audit (tools/ui_audit.gd) that a script draws its focus mark.
static func _quiet_own_box(c: Control) -> void:
	if c != null and not c.has_meta("own_focus") and c.get_theme_stylebox("focus") != empty_box():
		c.add_theme_stylebox_override("focus", empty_box())
		c.set_meta("own_focus_ring", true)


static func empty_box() -> StyleBoxEmpty:
	if _empty == null:
		_empty = StyleBoxEmpty.new()
	return _empty


## Amber, but cyan round an amber button (Resume, Buy): amber on amber did not show.
static func _ink_for(c: Control) -> Color:
	var sb: StyleBoxFlat = c.get_theme_stylebox("normal") as StyleBoxFlat if c is Button else null
	return UITheme.ICE if sb != null and sb.draw_center and sb.bg_color.a > 0.8 and sb.bg_color.r > 0.8 and sb.bg_color.b < 0.5 else UITheme.GOLD


## The control the ring is on now (null when hidden).
func target() -> Control:
	return _owner_c if is_instance_valid(_owner_c) and _alpha > 0.01 else null


func _process(delta: float) -> void:
	var vp: Viewport = get_viewport()
	var f: Control = vp.gui_get_focus_owner() if vp else null
	var want: bool = f != null and f.is_visible_in_tree() and f.has_focus(true) and not UIFeel.pointer_mode() \
		and not f.has_meta("no_focus_ring")
	var r: Rect2 = UIFeel.screen_rect(f) if want else Rect2()
	if want and r.size.x <= 0.5:
		want = false
	if want:
		_quiet_own_box(f)  # a screen may have styled it again since
		if f != _owner_c:
			var glide: bool = _alpha > 0.5 and is_instance_valid(_owner_c) and not Settings.reduced_motion
			_from = _mark.rect if glide else r
			_t = 0.0 if glide else 1.0
			_owner_c = f
			_mark.ink = _ink_for(f)
			_mark.queue_redraw()
		_to = r
		layer = clampi(UIFeel.layer_of(f) + 1, -127, 127)
		visible = true
		_alpha = minf(1.0, _alpha + delta * FADE_IN)
	else:
		_alpha = maxf(0.0, _alpha - delta * FADE_OUT)
		if _alpha <= 0.0:
			_owner_c = null
	_t = minf(1.0, _t + delta / GLIDE)
	var k: float = 1.0 - pow(1.0 - _t, 3.0)
	var shown: Rect2 = Rect2(_from.position.lerp(_to.position, k), _from.size.lerp(_to.size, k))
	var a: float = _alpha * (UIFeel.shown_alpha(_owner_c) if is_instance_valid(_owner_c) else 1.0)
	if not shown.is_equal_approx(_mark.rect) or not is_equal_approx(a, _mark.alpha):
		_mark.rect = shown
		_mark.alpha = a
		_mark.queue_redraw()


class _Mark extends Node2D:
	var rect: Rect2
	var alpha: float = 0.0
	var ink: Color = UITheme.GOLD
	var _sb: StyleBoxFlat

	func _init() -> void:
		_sb = StyleBoxFlat.new()
		_sb.draw_center = false
		_sb.set_border_width_all(1)
		_sb.set_corner_radius_all(4)
		_sb.anti_aliasing = true

	func _draw() -> void:
		if alpha <= 0.01 or rect.size.x <= 1.0:
			return
		var r: Rect2 = rect.grow(FocusRing.PAD)
		_sb.border_color = Color(ink, 0.7 * alpha)
		_sb.draw(get_canvas_item(), r)
		# The underline: a solid 2 px line along the bottom edge (inside the rounded corners).
		draw_rect(Rect2(r.position.x + 3.0, r.end.y - 2.0, maxf(0.0, r.size.x - 6.0), 2.0), Color(ink, 0.95 * alpha))

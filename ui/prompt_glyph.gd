class_name PromptGlyph
extends Control
## [deck] One input prompt badge for an action on the device in use: a keycap for keyboard, a
## small mouse for mouse buttons, or controller art in the active pad family (Xbox letters,
## PlayStation shapes, Switch / Deck monochrome letters, a positional diamond on a generic pad;
## bumpers, triggers, D-pad arms and sticks drawn as vectors). Redraws when the device in use or a
## binding changes, in the same frame (no fade: a device switch is instant).
## [prompts] One style for every prompt in the game: the badge is sized to the cap height of the
## text it sits in (`px`), centred on that text's cap middle (so it reads on the baseline of a
## Label of the same size beside it) and snapped to whole pixels. `dim` greys it (the action can't
## be done right now), `hold` marks a long press (a faint track the fill runs along) and `fill`
## (0..1) is the hold's progress in amber; a hold glyph follows PadHold.progress() by itself.
## Pseudo-actions: "@move" (WASD / left stick), "@look" (mouse / right stick), "@dpad";
## "#N" is raw controller button N (for screens that read buttons directly).

## Cap height / em of the UI font (Open Sans SemiBold, measured: 0.714).
const CAP: float = 0.714
const BG := Color(0.07, 0.075, 0.085, 0.9)
const AMBER := Color(1.0, 0.702, 0.259)  # #ffb342: the usable next step (here: a hold filling up)
const DIM_A: float = 0.42

var action: String = ""
var px: int = 16  # size of the text the badge sits in
var tint: Color = UITheme.CREAM
## Force a device (for previews): -1 follows Settings.last_input_pad, 0 keyboard, 1 pad.
var force_pad: int = -1
var dim: bool = false:
	set(v):
		if v != dim:
			dim = v
			queue_redraw()
## Hold progress 0..1 (drawn in amber along the hold track).
var fill: float = 0.0:
	set(v):
		v = clampf(v, 0.0, 1.0)
		if absf(v - fill) > 0.001:
			fill = v
			queue_redraw()
var _spec: Dictionary = {}
var _k: float = 1.0  # [a11y] the Text size it was last sized at


func _init(p_action: String = "", p_px: int = 16) -> void:
	action = p_action
	px = p_px
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _ready() -> void:
	Settings.input_device_changed.connect(_on_device)
	Settings.changed.connect(refresh)
	refresh()


func _on_device(_pad: bool) -> void:
	refresh()


func pad() -> bool:
	return Settings.last_input_pad if force_pad < 0 else force_pad == 1


## True when the action has a binding on that device (a prompt for it can be pressed there).
static func has_binding(p_action: String, use_pad: bool) -> bool:
	if p_action.begins_with("@"):
		return true
	if p_action.begins_with("#"):
		return use_pad
	if p_action == PadHold.LONG_ACTION and use_pad:
		return Settings.binding(PadHold.SHORT_ACTION, true) != null
	return Settings.binding(p_action, use_pad) != null


## Spec for the current device: {shape, text, color, dir} (+ arrow, button, press, hold).
static func spec_for(p_action: String, use_pad: bool) -> Dictionary:
	match p_action:
		"@move":
			return {"shape": "stick", "text": "L", "dir": Vector2.ZERO, "color": UITheme.CREAM} if use_pad \
				else {"shape": "key", "text": move_keys(), "color": UITheme.CREAM, "dir": Vector2.ZERO}
		"@look":
			return {"shape": "stick", "text": "R", "dir": Vector2.ZERO, "color": UITheme.CREAM} if use_pad \
				else {"shape": "mouse", "button": "", "text": "", "color": UITheme.CREAM, "dir": Vector2.ZERO}
		"@dpad":
			return {"shape": "dpad", "text": "", "dir": Vector2.ZERO, "color": UITheme.CREAM} if use_pad \
				else {"shape": "key", "text": TranslationServer.translate("Arrows", "key"), "color": UITheme.CREAM, "dir": Vector2.ZERO}
	if p_action.begins_with("#"):  # raw pad button by index (screens that read buttons directly)
		var jb := InputEventJoypadButton.new()
		jb.button_index = int(p_action.substr(1)) as JoyButton
		return PadGlyphs.badge(jb)
	if p_action == PadHold.LONG_ACTION and use_pad:  # [orbD] the goals on a pad: hold the map button
		var mb: InputEvent = Settings.binding(PadHold.SHORT_ACTION, true)
		if mb:
			var hs: Dictionary = PadGlyphs.badge(mb)
			hs["hold"] = true
			return hs
	var ev: InputEvent = Settings.binding(p_action, use_pad)
	if ev == null:
		ev = Settings.binding(p_action, not use_pad)
	if ev == null:
		return {"shape": "key", "text": "—", "color": UITheme.CREAM, "dir": Vector2.ZERO}
	return PadGlyphs.badge(ev)


## [prompts] A button label with its shortcut, for Settings.bind_text: `fmt` holds "[%s]" for the
## key ("Photo mode  [%s]"); with no binding on the device in use the brackets go too ("Photo
## mode" on a pad, never "[P]").
static func shortcut(fmt: String, p_action: String) -> String:
	if has_binding(p_action, Settings.last_input_pad):
		return fmt % Settings.glyph(p_action)
	return fmt.replace("[%s]", "").replace("%s", "").strip_edges()


## The four move keys as one cap ("WASD", "ZQSD" on AZERTY, a rebinding's own keys).
static func move_keys() -> String:
	var s: String = ""
	for a: String in ["move_forward", "move_left", "move_back", "move_right"]:
		var ev: InputEvent = Settings.binding(a, false)
		var t: String = Settings.event_label(ev) if ev else ""
		if t.length() != 1:
			return "%s %s %s %s" % [Settings.glyph("move_forward"), Settings.glyph("move_left"), Settings.glyph("move_back"), Settings.glyph("move_right")]
		s += t
	return s


func refresh() -> void:
	var was: Dictionary = _spec
	_spec = spec_for(action, pad())
	set_process(bool(_spec.get("hold", false)))
	if bool(was.get("hold", false)) and not bool(_spec.get("hold", false)):
		fill = 0.0
	if was != _spec or _k != ReadableUI.scale:  # [a11y] a Text size change resizes it too
		_k = ReadableUI.scale
		update_minimum_size()
		queue_redraw()


func _process(_delta: float) -> void:
	fill = PadHold.progress(action)


# --- Metrics ---------------------------------------------------------------------------------

## [a11y] The size of the text it sits in as that text is shown: the floor, then Text size
## (DrawnText), like the Labels beside it (ReadableUI).
func _px() -> int:
	return maxi(DrawnText.px(px), Settings.MIN_FONT_PX)


## Badge height for text of size p: a little over the cap height plus even padding.
static func badge_h(p: int) -> int:
	return roundi(float(maxi(p, Settings.MIN_FONT_PX)) * 1.3)


## Size of the name inside a badge.
static func inner_px(p: int) -> int:
	return maxi(Settings.MIN_FONT_PX, roundi(float(maxi(p, Settings.MIN_FONT_PX)) * 0.8))


## Width of a badge for this spec at text size p.
static func badge_w(spec: Dictionary, p: int) -> float:
	var h: float = float(badge_h(p))
	var tw: float = UITheme.font().get_string_size(str(spec.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, inner_px(p)).x
	match str(spec.get("shape", "key")):
		"key":
			if spec.has("arrow"):
				return h
			return maxf(h, roundf(tw + h * 0.62))
		"mouse":
			return roundf(h * 0.72) + (6.0 if str(spec.get("button", "")).begins_with("wheel") else 0.0)
		"bumper", "trigger":
			return maxf(roundf(h * 1.5), roundf(tw + h * 0.7))
		"menu", "view":
			return roundf(h * 1.3)
	return h


func _get_minimum_size() -> Vector2:
	var p: int = _px()
	var f: Font = UITheme.font()
	var line_h: float = f.get_height(p)
	var h: float = float(badge_h(p)) + (4.0 if bool(_spec.get("hold", false)) else 0.0)
	return Vector2(badge_w(_spec, p), maxf(line_h, h))


## Vertical offset from the control's middle to the cap middle of a Label of size p centred the
## same way (asc - desc - cap) / 2.
static func cap_offset(p: int) -> float:
	var f: Font = UITheme.font()
	return (f.get_ascent(p) - f.get_descent(p) - float(p) * CAP) * 0.5


# --- Drawing ---------------------------------------------------------------------------------

func _draw() -> void:
	var p: int = _px()
	var h: float = float(badge_h(p))
	var w: float = badge_w(_spec, p)
	var cy: float = size.y * 0.5 + cap_offset(p)
	var r := Rect2(Vector2(roundf((size.x - w) * 0.5), roundf(cy - h * 0.5)), Vector2(w, h))
	draw_badge(self, r, _spec, tint, inner_px(p), dim, fill)


## Draws one badge into `rect` on any canvas item (also used by the HUD prompt and key strip).
static func draw_badge(ci: CanvasItem, rect: Rect2, spec: Dictionary, tint: Color, fs: int, dimmed: bool = false, progress: float = 0.0) -> void:
	var a: float = DIM_A if dimmed else 1.0
	var ink := Color(tint, tint.a * a)
	var bg := Color(BG, BG.a * (0.75 if dimmed else 1.0))
	var edge := Color(tint, 0.5 * a)
	var f: Font = UITheme.font()
	var h: float = rect.size.y
	var c: Vector2 = rect.get_center()
	var shape: String = str(spec.get("shape", "key"))
	var text: String = str(spec.get("text", ""))
	var col: Color = spec.get("color", tint)
	col = Color(col.lerp(Color(0.6, 0.6, 0.6), 0.6), a) if dimmed else col
	var line_w: float = maxf(1.5, roundf(h * 0.09 * 2.0) * 0.5)
	var hold: bool = bool(spec.get("hold", false))
	var round_shape: bool = shape in ["face", "face_pos", "ps_cross", "ps_circle", "ps_square", "ps_triangle", "stick", "dpad", "plus", "minus"]
	match shape:
		"key":
			var sb: StyleBoxFlat = _cap_box(bg, edge, int(roundf(h * 0.2)))
			sb.border_width_bottom = 2
			ci.draw_style_box(sb, rect)
			_fill_rect(ci, rect, progress, int(roundf(h * 0.2)))
			var arrow: Vector2 = spec.get("arrow", Vector2.ZERO)
			if arrow != Vector2.ZERO:
				_arrow(ci, c + Vector2(0, -0.5), arrow, h * 0.22, ink)
			else:
				_text(ci, f, text, c + Vector2(0, -0.5), fs, ink)
		"mouse":
			_mouse(ci, rect, str(spec.get("button", "")), ink, bg, edge, progress)
		"face", "face_pos", "ps_cross", "ps_circle", "ps_square", "ps_triangle", "plus", "minus":
			var rad: float = h * 0.5 - 0.5
			ci.draw_circle(c, rad, bg)
			ci.draw_arc(c, rad - 0.5, 0.0, TAU, 40, Color(col, 0.75 * col.a) if shape != "face_pos" else edge, 1.2, true)
			var k: float = rad * 0.42
			match shape:
				"face":
					_text(ci, f, text, c, fs, col)
				"face_pos":
					var lit: Vector2 = spec.get("dir", Vector2.ZERO)
					for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
						var dc: Vector2 = c + d * rad * 0.46
						if d == lit:
							ci.draw_circle(dc, rad * 0.22, ink)
						else:
							ci.draw_arc(dc, rad * 0.17, 0.0, TAU, 16, Color(ink, ink.a * 0.45), 1.0, true)
				"ps_cross":
					ci.draw_line(c + Vector2(-k, -k), c + Vector2(k, k), col, line_w, true)
					ci.draw_line(c + Vector2(-k, k), c + Vector2(k, -k), col, line_w, true)
				"ps_circle":
					ci.draw_arc(c, k * 1.05, 0.0, TAU, 28, col, line_w, true)
				"ps_square":
					ci.draw_rect(Rect2(c - Vector2(k, k) * 0.88, Vector2(k, k) * 1.76), col, false, line_w)
				"ps_triangle":
					var pts := PackedVector2Array([c + Vector2(0, -k * 1.08), c + Vector2(k * 1.05, k * 0.78), c + Vector2(-k * 1.05, k * 0.78), c + Vector2(0, -k * 1.08)])
					ci.draw_polyline(pts, col, line_w, true)
				"plus", "minus":
					ci.draw_line(c + Vector2(-k, 0), c + Vector2(k, 0), ink, line_w, true)
					if shape == "plus":
						ci.draw_line(c + Vector2(0, -k), c + Vector2(0, k), ink, line_w, true)
		"bumper", "menu", "view":
			var r2 := rect.grow_individual(0, -1, 0, -1)
			ci.draw_style_box(_cap_box(bg, edge, int(roundf(r2.size.y * 0.45))), r2)
			_fill_rect(ci, r2, progress, int(roundf(r2.size.y * 0.45)))
			var u: float = h * 0.16
			match shape:
				"bumper":
					_text(ci, f, text, c, fs, ink)
				"menu":
					for i: int in 3:
						var y: float = roundf(c.y + (i - 1) * u * 1.15) + 0.5
						ci.draw_line(Vector2(c.x - u * 1.4, y), Vector2(c.x + u * 1.4, y), ink, 1.0)
				"view":
					ci.draw_rect(Rect2((c + Vector2(-u * 1.5, -u * 1.2)).round() + Vector2(0.5, 0.5), Vector2(u * 1.9, u * 1.6).round()), ink, false, 1.0)
					ci.draw_rect(Rect2((c + Vector2(-u * 0.4, -u * 0.4)).round() + Vector2(0.5, 0.5), Vector2(u * 1.9, u * 1.6).round()), ink, false, 1.0)
		"trigger":
			var sb3: StyleBoxFlat = _cap_box(bg, edge, 3)
			sb3.corner_radius_top_left = int(h * 0.45)
			sb3.corner_radius_top_right = int(h * 0.45)
			ci.draw_style_box(sb3, rect)
			_fill_rect(ci, rect, progress, 3)
			_text(ci, f, text, c + Vector2(0, 1), fs, ink)
		"dpad":
			var arm: float = h * 0.5 - 1.0
			var aw: float = roundf(arm * 0.62)
			var lit2: Vector2 = spec.get("dir", Vector2.ZERO)
			ci.draw_circle(c, h * 0.5 - 0.5, bg)
			for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				var on: bool = lit2 == Vector2.ZERO or lit2 == d
				var ar := Rect2((c + d * (arm - aw * 0.5) * 0.92 - Vector2(aw, aw) * 0.5).round(), Vector2(aw, aw))
				ci.draw_rect(ar, Color(ink, ink.a * (0.95 if on else 0.22)))
			ci.draw_rect(Rect2((c - Vector2(aw, aw) * 0.5).round(), Vector2(aw, aw)), Color(ink, ink.a * (0.22 if lit2 != Vector2.ZERO else 0.95)))
		"stick":
			var rr: float = h * 0.5 - 0.5
			ci.draw_circle(c, rr, bg)
			ci.draw_arc(c, rr - 0.5, 0.0, TAU, 40, edge, 1.2, true)
			var dir: Vector2 = spec.get("dir", Vector2.ZERO)
			ci.draw_circle(c + dir * rr * 0.28, rr * 0.55, Color(ink, ink.a * 0.16))
			ci.draw_arc(c + dir * rr * 0.28, rr * 0.55, 0.0, TAU, 28, Color(ink, ink.a * 0.6), 1.0, true)
			_text(ci, f, text, c + dir * rr * 0.28, fs, ink)
			if bool(spec.get("press", false)):
				ci.draw_arc(c, rr + 0.5, -PI * 0.75, -PI * 0.25, 10, ink, 1.6, true)
			elif dir != Vector2.ZERO:
				var tip: Vector2 = c + dir * (rr - 1.0)
				var side := Vector2(-dir.y, dir.x) * 2.5
				ci.draw_colored_polygon(PackedVector2Array([tip, tip - dir * 3.5 + side, tip - dir * 3.5 - side]), ink)
	if hold:  # a long press: a faint track, filled in amber as it is held
		if round_shape:
			var tr_r: float = h * 0.5 + 1.5
			ci.draw_arc(c, tr_r, 0.0, TAU, 48, Color(tint, 0.22 * a), 1.5, true)
			if progress > 0.0:
				ci.draw_arc(c, tr_r, -PI * 0.5, -PI * 0.5 + TAU * progress, maxi(4, int(48 * progress)), AMBER, 2.0, true)
		else:
			var y2: float = rect.end.y + 2.5
			ci.draw_line(Vector2(rect.position.x + 2.0, y2), Vector2(rect.end.x - 2.0, y2), Color(tint, 0.22 * a), 2.0)
			if progress > 0.0:
				ci.draw_line(Vector2(rect.position.x + 2.0, y2), Vector2(lerpf(rect.position.x + 2.0, rect.end.x - 2.0, progress), y2), AMBER, 2.0)
	elif progress > 0.0 and round_shape:
		ci.draw_arc(c, h * 0.5 + 1.5, -PI * 0.5, -PI * 0.5 + TAU * progress, maxi(4, int(48 * progress)), AMBER, 2.0, true)


static func _cap_box(bg: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = edge
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 0.75
	return sb


## The hold's progress as a soft amber fill from the left, inside the cap.
static func _fill_rect(ci: CanvasItem, r: Rect2, progress: float, radius: int) -> void:
	if progress <= 0.0:
		return
	var inner := r.grow(-1.0)
	inner.size.x = maxf(float(radius) * 2.0, roundf(inner.size.x * progress))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(AMBER, 0.32)
	sb.set_corner_radius_all(maxi(0, radius - 1))
	sb.anti_aliasing = true
	ci.draw_style_box(sb, inner)


static func _mouse(ci: CanvasItem, rect: Rect2, button: String, ink: Color, bg: Color, edge: Color, progress: float) -> void:
	var h: float = rect.size.y
	var mw: float = roundf(h * 0.72)
	var body := Rect2(rect.position, Vector2(mw, h))
	var rad: int = int(mw * 0.5)
	var sb: StyleBoxFlat = _cap_box(bg, edge, rad)
	sb.corner_radius_bottom_left = int(mw * 0.45)
	sb.corner_radius_bottom_right = int(mw * 0.45)
	ci.draw_style_box(sb, body)
	var split: float = roundf(body.position.y + h * 0.44) + 0.5
	var cx: float = roundf(body.get_center().x) + 0.5
	var lit := Color(ink, ink.a * 0.92)
	if button == "left" or button == "right":
		var half := Rect2(Vector2(body.position.x + 1.0 if button == "left" else cx, body.position.y + 1.0), Vector2(mw * 0.5 - 1.5, split - body.position.y - 1.0))
		var hb := StyleBoxFlat.new()
		hb.bg_color = lit if progress <= 0.0 else Color(AMBER, lerpf(0.5, 0.95, progress))
		hb.anti_aliasing = true
		if button == "left":
			hb.corner_radius_top_left = rad - 1
		else:
			hb.corner_radius_top_right = rad - 1
		ci.draw_style_box(hb, half)
	ci.draw_line(Vector2(body.position.x + 1.5, split), Vector2(body.end.x - 1.5, split), edge, 1.0)
	ci.draw_line(Vector2(cx, body.position.y + 1.0), Vector2(cx, split), edge, 1.0)
	if button in ["middle", "wheel_up", "wheel_down"]:
		var wh := Rect2(Vector2(cx - 1.5, body.position.y + h * 0.12), Vector2(3.0, h * 0.22))
		var ws := StyleBoxFlat.new()
		ws.bg_color = lit
		ws.set_corner_radius_all(2)
		ci.draw_style_box(ws, wh)
		if button != "middle":
			var up: bool = button == "wheel_up"
			var ax: float = body.end.x + 3.5
			var ay: float = wh.get_center().y
			var tip := Vector2(ax, ay + (-3.0 if up else 3.0))
			ci.draw_colored_polygon(PackedVector2Array([tip, Vector2(ax - 2.8, ay + (1.0 if up else -1.0)), Vector2(ax + 2.8, ay + (1.0 if up else -1.0))]), lit)


static func _arrow(ci: CanvasItem, c: Vector2, d: Vector2, s: float, col: Color) -> void:
	var side := Vector2(-d.y, d.x)
	var tip: Vector2 = c + d * s
	ci.draw_colored_polygon(PackedVector2Array([tip, c - d * s * 0.1 + side * s * 0.85, c - d * s * 0.1 - side * s * 0.85]), col)
	ci.draw_line(c - d * s * 0.2, c - d * s * 1.0, col, maxf(1.5, s * 0.38))


## Text with its cap middle on `centre`, on a whole-pixel baseline.
static func _text(ci: CanvasItem, f: Font, t: String, centre: Vector2, fs: int, col: Color) -> void:
	if t == "":
		return
	var tw: float = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var base := Vector2(roundf(centre.x - tw * 0.5), roundf(centre.y + float(fs) * CAP * 0.5))
	ci.draw_string(f, base, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

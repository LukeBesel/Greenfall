class_name LensOverlay
extends CanvasLayer
## First-person lens view dressing: soft vignette, corner brackets, reticle and a small
## diegetic readout (zoom, iris, hopper, signal). Shown only while the camera is in lens view.

var cam: Node  # CameraRig, or SphereCam on the globe [orbE] (anything with `lens_view`)
var patch: Patch
var hud: HUD
var block_reading_fn: Callable
var _root: Control
var _readout: Label
var _signal: Label
var _t: float = 0.0


func _ready() -> void:
	layer = 4
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UITheme.get_theme()
	add_child(_root)
	var fx := ColorRect.new()
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/lens_overlay.gdshader")
	fx.material = m
	_root.add_child(fx)
	_root.draw.connect(_draw_frame)
	_readout = UITheme.label("", 13, Color("#d7f7ff"))
	_readout.theme = HudReadable.theme()
	_readout.position = Vector2(60, 50)
	_root.add_child(_readout)
	_signal = UITheme.label("", 14, CurrencyCluster.gain_color(Currencies.PARTS))
	_signal.theme = HudReadable.theme()
	_root.add_child(_signal)
	_root.visible = false


func _draw_frame() -> void:
	var s: Vector2 = _root.size
	var col := Color(0.82, 0.96, 1.0, 0.65)
	var m: float = 40.0
	var l: float = 34.0
	for corner: Vector2 in [Vector2(m, m), Vector2(s.x - m, m), Vector2(m, s.y - m), Vector2(s.x - m, s.y - m)]:
		var dx: float = l if corner.x < s.x * 0.5 else -l
		var dy: float = l if corner.y < s.y * 0.5 else -l
		_root.draw_line(corner, corner + Vector2(dx, 0), col, 1.5)
		_root.draw_line(corner, corner + Vector2(0, dy), col, 1.5)
	var c: Vector2 = s * 0.5
	_root.draw_arc(c, 16.0, 0.0, TAU, 32, Color(col, 0.4), 1.0)
	for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		_root.draw_line(c + d * 22.0, c + d * 34.0, col, 1.0)


func _process(delta: float) -> void:
	_t += delta
	var on: bool = cam != null and bool(cam.get("lens_view"))  # [orbE]
	_root.visible = on
	if not on or patch == null:
		return
	_root.queue_redraw()
	var fill: float = patch.compartment.reserved_ratio(patch.capacity()) * 100.0
	_readout.text = tr("LM-1  OPTICAL   %s\nIRIS  f/%.1f      CHEST  %d%%\n%s") % [
		tr("REC") if fmod(_t, 1.2) < 0.7 else "   ",
		lerpf(8.0, 2.0, patch.model._iris_now if "_iris_now" in patch.model else 0.5), int(fill),
		tr("BALE READY") if fill >= 90.0 and Pace.baler_unlocked() else _block_line()]
	_signal.text = ""
	if patch.detector and patch.detector.target >= 0:
		_signal.text = tr("◢ BURIED PART %d%%") % int(patch.detector.strength * 100.0)
	_signal.reset_size()
	var panels: Array[Rect2] = hud.guide_panels() if is_instance_valid(hud) else []
	var origin := readout_origin(_root.size, _readout.get_combined_minimum_size(), panels)
	_readout.visible = origin.is_finite()
	if _readout.visible:
		_readout.position = origin
	_signal.visible = not _signal.text.is_empty()
	if _signal.visible:
		if _readout.visible:
			panels.append(Rect2(origin, _readout.get_combined_minimum_size()))
		var signal_at := signal_origin(_root.size, _signal.size, panels)
		_signal.visible = signal_at.is_finite()
		if _signal.visible:
			_signal.position = signal_at


## The carry count can occupy the lower slot at 150% scale.
static func signal_origin(view: Vector2, extent: Vector2, panels: Array[Rect2]) -> Vector2:
	var center := view * 0.5
	for y: float in [center.y + 44.0, center.y - 44.0 - extent.y]:
		var at := Vector2(center.x - extent.x * 0.5, y).round()
		if _clear(Rect2(at, extent), panels):
			return at
	return Vector2.INF


static func _clear(area: Rect2, panels: Array[Rect2]) -> bool:
	for panel: Rect2 in panels:
		if panel.has_area() and panel.grow(8.0).intersects(area):
			return false
	return true


## The radio can move up beside the wallet on short screens. Keep all
## three lines together, or give that space back until speech ends.
static func readout_origin(view: Vector2, extent: Vector2, panels: Array[Rect2]) -> Vector2:
	var wallet := panels[0] if not panels.is_empty() else Rect2()
	var start := Vector2(60, maxf(50.0, wallet.end.y + 8.0))
	for at: Vector2 in [start, Vector2(maxf(80.0, wallet.end.x + 8.0), 24)]:
		var area := Rect2(at.ceil(), extent)
		if area.end.x > view.x - 40.0 or area.end.y > view.y * 0.5 - 40.0:
			continue
		if _clear(area, panels):
			return area.position
	return Vector2.INF


func _block_line() -> String:
	if not block_reading_fn.is_valid():
		return ""
	var reading: Dictionary = block_reading_fn.call(patch.global_position)
	var counts: Vector2i = reading.get("counts", Vector2i.ZERO)
	if counts.y <= 0:
		return ""
	var left := counts.y - counts.x
	if left == 0:
		return tr("Block repaired")
	if left == 1:
		if not reading.has("offset"):
			return tr("Block repair · 1 hex left")
		var offset: Vector2 = reading.offset
		var metres := roundi(offset.length())
		if metres == 0:
			return tr("Last hex · Here")
		if absf(offset.x) > absf(offset.y):
			return (tr("Last hex · %d m right") if offset.x > 0 else tr("Last hex · %d m left")) % metres
		return (tr("Last hex · %d m ahead") if offset.y > 0 else tr("Last hex · %d m behind")) % metres
	return tr("Block repair · %d hexes left") % left

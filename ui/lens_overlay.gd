class_name LensOverlay
extends CanvasLayer
## First-person lens view dressing: soft vignette, corner brackets, reticle and two lines: how full
## the chest is and what is left on this block. Shown only while the camera is in lens view.

var cam: Node  # CameraRig, or SphereCam on the globe [orbE] (anything with `lens_view`)
var patch: Patch
var hud: HUD
var block_reading_fn: Callable
var _root: Control
var _readout: Label
var _leave: PromptLabel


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
	_readout = UITheme.label("", 15, UITheme.CREAM)
	_readout.theme = HudReadable.theme()
	_readout.position = Vector2(60, 50)
	_readout.add_theme_stylebox_override("normal", Inst.chip(8, 0.6))
	_root.add_child(_readout)
	_leave = PromptLabel.new(tr("%s  close") % "{open_juno}", 16, UITheme.CREAM)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", Inst.chip(8, 0.6))
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(_leave)
	plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 96)  # under the compass
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_root.add_child(plate)
	_root.visible = false


func _draw_frame() -> void:
	var s: Vector2 = _root.size
	var col := Color(UITheme.ICE, 0.65)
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


func _process(_delta: float) -> void:
	# The robots' map can open out of the lens view. SphereCam then looks from above, and only this
	# frame with its "close" stayed over the map.
	var on: bool = cam != null and cam.get("lens_view") == true and cam.get("view") != "command"  # [orbE]
	if on and not _root.visible:
		_leave.set_template(tr("%s  close") % "{open_juno}")
	_root.visible = on
	if not on or patch == null:
		return
	_root.queue_redraw()
	var fill: float = patch.compartment.reserved_ratio(patch.capacity()) * 100.0
	_readout.text = tr("Chest %d%% full\n%s") % [int(fill),
		tr("BALE READY") if fill >= 90.0 and Pace.baler_unlocked() else _block_line()]
	var panels: Array[Rect2] = hud.guide_panels() if is_instance_valid(hud) else []
	var origin := readout_origin(_root.size, _readout.get_combined_minimum_size(), panels)
	_readout.visible = origin.is_finite()
	if _readout.visible:
		_readout.position = origin


static func _clear(area: Rect2, panels: Array[Rect2]) -> bool:
	for panel: Rect2 in panels:
		if panel.has_area() and panel.grow(8.0).intersects(area):
			return false
	return true


## The radio can move up beside the wallet on short screens. Keep all
## two lines together, or give that space back until speech ends.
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

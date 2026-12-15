extends Control
## Anchored to the gameplay frame, above it on a small canvas. Radio
## dialogue reserves a separate rectangle while a song is playing.

const Art := preload("res://ui/album_art.gd")
const Controls := preload("res://ui/record_controls.gd")
const ICE := Color("53f6ff")
const HONEY := Color("ffc167")
const GAP := 14.0
const MAX_WIDTH := 400.0
const COMPACT := 286.0
const HIGH := 78.0

var world: Node
var remote := Controls.new()
var song := ""
var _name: Label
var _cover := Art.photo()
var _sleeve := Panel.new()
var _bars: Array = []
var _fraction := 0.0
var _tick := 0.0
var _glass: StyleBoxFlat
var _inset := 0.0
var _view := Vector2.ZERO


static func placement(view: Vector2, touch := false) -> Rect2:
	var pad := float(HudReadable.SAFE)
	var lane := view.x*0.5 - Hotbar.LEVEL_W*0.5 - pad - GAP
	var w := minf(MAX_WIDTH, lane)
	var floor_y := view.y - pad
	if lane < COMPACT:
		w = minf(COMPACT, view.x - 2*pad)
		floor_y -= 100.0
	if touch:
		floor_y = minf(floor_y, view.y - minf(196.0, view.y*0.35))
	var h := HIGH if w > 342.0 else 64.0
	return Rect2(pad, maxf(pad, floor_y-h), maxf(w, 0), h)


func _ready() -> void:
	name = "NowPlaying"
	mouse_filter = MOUSE_FILTER_PASS
	visible = false
	_glass = UITheme.box(Color(0.037,0.047,0.058,0.9),Color(0.9,0.96,1,0.6),1,19,0)
	_glass.shadow_color = Color(0,0,0,0.42)
	_glass.shadow_size = 7
	_glass.shadow_offset = Vector2(0,3)
	_sleeve.mouse_filter = MOUSE_FILTER_IGNORE
	_sleeve.add_theme_stylebox_override("panel",UITheme.box(Color.WHITE,Color.TRANSPARENT,0,9,0))
	_sleeve.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	add_child(_sleeve)
	_sleeve.add_child(_cover)
	_cover.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_name = Inst.text("",18,Color.WHITE,UITheme.face("semibold"))
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_name)
	add_child(remote)
	remote.activated.connect(func(_step: int) -> void: _tick = 0.0)


func _fit(view: Vector2) -> void:
	_view = view
	var rect := placement(view, DisplayServer.is_touchscreen_available())
	position = rect.position.round()
	size = rect.size
	var wide := size.x > 342.0
	var inset := 9.0 if wide else 8.0
	_sleeve.position = Vector2(inset + 3.0,inset)
	_sleeve.size = Vector2.ONE * (size.y - 2*inset)
	_inset = _sleeve.position.x + _sleeve.size.x + (26.0 if wide else 12.0)
	remote.position = Vector2(size.x - Controls.WIDTH - (10.0 if wide else 4.0), (size.y - Controls.HEIGHT)*0.5)
	_name.position = Vector2(_inset, 11.0 if wide else 6.0)
	_name.add_theme_font_size_override("font_size",19 if wide else 15)
	_name.size = Vector2(maxf(0,remote.position.x - _inset - 3),26)


func _process(dt: float) -> void:
	var d := Tunes.director()
	var parent := get_parent() as Control
	if not d or Settings.hud_mode == Settings.HudMode.HIDDEN or not parent.is_visible_in_tree() or parent.modulate.a < 0.1 or not d.on_air():
		visible = false
		return
	var view := parent.size
	if _view != view:
		_fit(view)
	if size.x < 245 or view.y < 290:
		hide()
		return
	_tick -= dt
	if _tick > 0 and visible and d.current() == song:
		return
	_tick = 0.085 if not Settings.reduced_motion else 0.35
	if song != d.current() or not visible:
		song = d.current()
		_cover.texture = Art.sleeve(song)
		_sleeve.visible = _cover.texture != null
		_bars = Art.envelope(song)
		_name.text = tr(Tunes.title(song))
		accessibility_name = _name.text
	visible = true
	_fraction = clampf(d.position() / maxf(d.track_length(),0.1), 0.0, 1.0)
	remote.sync(d, false)
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or get_tree().paused or Settings.hud_mode == Settings.HudMode.HIDDEN:
		return
	var step := remote.key_step(event)
	if step != 2 and Settings.find_conflict("",event).is_empty() and remote.activate(step):
		get_viewport().set_input_as_handled()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		Tunes.open_picker(world)
		accept_event()


func _draw() -> void:
	if not _glass:
		return
	draw_style_box(_glass,Rect2(Vector2.ZERO,size))
	var ink := HONEY if remote.scratched else ICE
	if size.x > 342.0:
		var dx := _inset-13
		draw_line(Vector2(dx,12),Vector2(dx,size.y-12),Color(1,1,1,0.37),1.0)
	if not _sleeve.visible:
		draw_arc(_sleeve.get_rect().get_center(),_sleeve.size.x*0.38,0,TAU,40,ink,2,true)
		draw_circle(_sleeve.get_rect().get_center(),4,ink)
	var w := _name.size.x-4
	var y := size.y * 0.645
	var count := maxi(8, floori(w / 4.3))
	for i in count:
		var t := float(i) / (count - 1)
		var h := 0.28
		if not _bars.is_empty():
			h = float(_bars[roundi((_bars.size()-1)*t)]) / 100.0
		var amp := 1.0 + h*(12 if size.x > 342.0 else 8)
		var c := Vector2(_inset + t*w + 2, y)
		var v := Vector2(0,amp)
		var col := ink if t <= _fraction else Color(ink,0.55)
		if not Settings.reduced_motion and absf(t-_fraction)<0.055:
			draw_line(c-v, c+v, Color(ink,0.12),6,true)
			col = ink.lightened(0.37)
		draw_line(c-v, c+v,col,2.5,true)
	var p := Vector2(_inset+2, size.y-10.5)
	draw_line(p,p+Vector2(w,0),Color(1,1,1,0.2),1,true)
	draw_line(p,p+Vector2(w*_fraction,0),ink,1.5,true)
	draw_circle(p+Vector2(w*_fraction,0),2.3,Color.WHITE,true,-1,true)

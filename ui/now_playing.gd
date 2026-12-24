extends Control
## Anchored to the gameplay frame, above it on a small canvas. Radio
## dialogue reserves a separate rectangle while a song is playing.

const Art := preload("res://ui/album_art.gd")
const Controls := preload("res://ui/record_controls.gd")
const Wave := preload("res://ui/song_wave.gd")
const ICE := Color("53f6ff")
const HONEY := Color("ffc167")
const GAP := 14.0
## Lucas, 22 Dec: the old 400 x 78 card took too much of the view. One slim row: sleeve, title, keys.
const WIDE := 264.0
const HIGH := 46.0
const TITLE_ROOM := 130.0  # grows with the Text size setting, so a title keeps its length
const KEYS := 0.62  # the shared remote, scaled down; full size on a touch screen
const TOUCH := Vector2(286, 64)

var world: Node
var remote := Controls.new()
var song := ""
var _name: Label
var _cover := Art.photo()
var _sleeve := Panel.new()
var wave := Wave.new()  # the song's place, drawn as a line that moves with the music
var _scratched := false
var _tick := 0.0
var _glass: StyleBoxFlat
var _inset := 0.0
var _view := Vector2.ZERO
var _factor := 0.0
var _grow := 0.0


static func _card(touch: bool) -> Vector2:
	var more := Settings.text_factor() - 1.0
	return TOUCH if touch else Vector2(WIDE + TITLE_ROOM * more, HIGH + 18.0 * more)


## The room left of the tool dock.
static func _lane(view: Vector2) -> float:
	return view.x*0.5 - Hotbar.level_w()*0.5 - HudReadable.SAFE - GAP


## HUD size, as far as there is room for it.
static func grow_for(view: Vector2, touch := false) -> float:
	var w := _card(touch).x
	var room := _lane(view)
	if room < w:  # it stands above the dock
		room = view.x - 2.0*HudReadable.SAFE
	return clampf(room / w, 1.0, Settings.hud_factor())


static func placement(view: Vector2, touch := false) -> Rect2:
	var pad := float(HudReadable.SAFE)
	var card := _card(touch) * grow_for(view, touch)
	var w := card.x
	var floor_y := view.y - pad
	if _lane(view) < _card(touch).x:
		w = minf(w, view.x - 2*pad)
		floor_y -= 100.0 * ReadableUI.drawn()
	if touch:
		floor_y = minf(floor_y, view.y - minf(196.0, view.y*0.35))
	return Rect2(pad, maxf(pad, floor_y-card.y), maxf(w, 0), card.y)


func _ready() -> void:
	name = "NowPlaying"
	set_meta(&"hud_scaled", true)
	mouse_filter = MOUSE_FILTER_PASS
	visible = false
	_glass = UITheme.box(Color(UITheme.PLUM,0.9),Color(UITheme.ICE,0.4),1,13,0)
	_glass.shadow_color = Color(0,0,0,0.42)
	_glass.shadow_size = 7
	_glass.shadow_offset = Vector2(0,3)
	_sleeve.mouse_filter = MOUSE_FILTER_IGNORE
	_sleeve.add_theme_stylebox_override("panel",UITheme.box(Color.WHITE,Color.TRANSPARENT,0,6,0))
	_sleeve.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	add_child(_sleeve)
	_sleeve.add_child(_cover)
	_cover.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_name = Inst.text("",14,Color.WHITE,UITheme.face("semibold"))
	_name.clip_text = true
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_name)
	add_child(wave)
	add_child(remote)
	remote.activated.connect(func(_step: int) -> void: _tick = 0.0)


func _fit(view: Vector2) -> void:
	_view = view
	_factor = Settings.text_factor()
	var touch := DisplayServer.is_touchscreen_available()
	var rect := placement(view, touch)
	position = rect.position.round()
	_grow = Settings.hud_factor()
	scale = Vector2.ONE * grow_for(view, touch)
	size = rect.size / scale
	_sleeve.position = Vector2(7, 7)
	_sleeve.size = Vector2.ONE * (size.y - 14)
	_inset = _sleeve.position.x + _sleeve.size.x + 9.0
	remote.scale = Vector2.ONE * (1.0 if touch else KEYS)
	var keys := Vector2(Controls.WIDTH, Controls.HEIGHT) * remote.scale
	remote.position = Vector2(size.x - keys.x - 4.0, (size.y - keys.y) * 0.5)
	_name.position = Vector2(_inset, 4.0)
	_name.size = Vector2(maxf(0, remote.position.x - _inset - 4), size.y * 0.5 - 3.0)
	wave.position = Vector2(_inset + 1, _name.position.y + _name.size.y)
	wave.size = Vector2(maxf(0, _name.size.x - 4), size.y - 3.0 - wave.position.y)
	queue_redraw()


func _process(dt: float) -> void:
	var d := Tunes.director()
	var parent := get_parent() as Control
	if not d or Settings.hud_mode == Settings.HudMode.HIDDEN or not parent.is_visible_in_tree() or parent.modulate.a < 0.1 or not d.on_air():
		visible = false
		return
	var view := parent.size
	if _view != view or _factor != Settings.text_factor() or _grow != Settings.hud_factor():
		_fit(view)
	if size.x < 200 or view.y < 290:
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
		_name.text = tr(Tunes.title(song))
		accessibility_name = _name.text
		tooltip_text = _name.text  # a long title is cut short in the row
		queue_redraw()
	visible = true
	remote.sync(d, false)
	if _scratched != remote.scratched:
		_scratched = remote.scratched
		queue_redraw()
	wave.show_song(clampf(d.position() / maxf(d.track_length(),0.1), 0.0, 1.0),
		not remote.latched and not d.paused, HONEY if _scratched else ICE)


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
	var ink := HONEY if _scratched else ICE
	if not _sleeve.visible:
		draw_arc(_sleeve.get_rect().get_center(),_sleeve.size.x*0.38,0,TAU,40,ink,2,true)
		draw_circle(_sleeve.get_rect().get_center(),4,ink)

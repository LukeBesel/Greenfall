extends Control
## Physical sleeve and moving optical disc in the receiver.

const Art := preload("res://ui/album_art.gd")
const DISC := preload("res://ui/optical_disc.gdshader")
const ICE := Color("75e6ff")
const AMBER := Color("ffb754")
const INK := Color("06151d")

var track := ""
var damaged := false
var _playing := false
var _time := 0.0
var _disc: ColorRect
var _print := Art.photo()
var _color: Color


static func tone(id: String) -> Color:
	match id:
		"sunbaked": return Color("ff993e")
		"harbor_lights": return Color("44cde1")
		"pocket_orbit": return Color("e984c3")
		"greenfall_main": return Color("64df93")
	return Color.from_hsv(fposmod(float(id.hash()) * 0.035,1.0),0.7,0.9)


static func optical(id: String, scratched: bool) -> ColorRect:
	var d := ColorRect.new()
	d.mouse_filter = MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = DISC
	mat.set_shader_parameter("label_ink", tone(id))
	mat.set_shader_parameter("damaged", scratched)
	d.material = mat
	return d


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_disc = optical("sunbaked",false)
	_disc.size = Vector2(119,119)
	_disc.position = Vector2(43,7)
	add_child(_disc)
	add_child(_print)
	_print.size = Vector2(131,131)
	_print.position = Vector2(0,1)


func show_track(id: String, scratched: bool, playing: bool) -> void:
	if track != id or damaged != scratched:
		track = id
		damaged = scratched
		_color = tone(id)
		_print.texture = Art.sleeve(id)
		_print.visible = _print.texture != null
		var mat := _disc.material as ShaderMaterial
		mat.set_shader_parameter("label_ink", _color)
		mat.set_shader_parameter("damaged",scratched)
	_playing = playing
	queue_redraw()


func _process(dt: float) -> void:
	if not _playing or not is_visible_in_tree() or Settings.reduced_motion:
		return
	_time += dt
	(_disc.material as ShaderMaterial).set_shader_parameter("phase",_time*0.75)


func _draw() -> void:
	if not _print.visible:
		return
	var border := UITheme.box(Color("0e0c0c"),Color(1,0.87,0.74,0.62),1,3,0)
	border.shadow_color = Color(0,0,0,0.54)
	border.shadow_size = 9
	draw_style_box(border, _print.get_rect().grow(2))

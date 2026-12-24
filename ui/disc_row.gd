extends Button
## A single record or equipped model on the lower shelf.
const Art := preload("res://ui/album_art.gd")
const Tray := preload("res://ui/record_sleeve.gd")
const Avatar := preload("res://ui/receiver_avatar.gd")
const ICE := UITheme.ICE
const AMBER := UITheme.GOLD
var key := ""
var selected := false
var playing := false
var locked := false
var scratched := false
var name_text := ""
var artist_text := ""
var length_text := ""
var slot := ""
var lamp := ICE
var _picture: TextureRect
var _disc: ColorRect
var _label: Label


func fill(id: String, broken: bool, playing_now: bool, blocked: bool) -> void:
	key = id
	scratched = broken
	playing = playing_now
	locked = blocked
	name_text = tr(Tunes.title(id))
	artist_text = tr(Tunes.artist_name(id))
	accessibility_name = "%s, %s" % [name_text, artist_text]
	if broken:
		length_text = tr("1 PLAY")
		accessibility_name += ", " + length_text
	elif locked:
		accessibility_description = ExtrasCdList.access_hint()
	_setup()
	_disc = Tray.optical(key,broken)
	add_child(_disc)
	_picture = Art.photo()
	_picture.texture = Art.sleeve(key)
	_picture.visible = _picture.texture != null
	add_child(_picture)
	_layout()


func outfit(category: String, id: String, caption: String, blocked: bool) -> void:
	slot = category
	key = id
	locked = blocked
	name_text = caption
	accessibility_name = caption
	if slot == "shells":
		lamp = Glim.light_for(id, Glim.worn("glows"))
	elif slot == "glows":
		lamp = Glim.light_for(Glim.worn("shells"),id)
	else:
		lamp = Glim.worn_color("glows")
	_setup()
	if not locked:
		_picture = Avatar.new()
		add_child(_picture)
		(_picture as Avatar).show_bot(true,true,slot,key)
	_layout()


func _setup() -> void:
	flat = true
	set_meta("own_focus_ring", true)  # the frame of the row previewed (_draw), which the focus moves
	custom_minimum_size = Vector2(183,152)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for mode in ["normal","hover","pressed","focus","disabled","hover_pressed"]:
		add_theme_stylebox_override(mode, StyleBoxEmpty.new())
	_label = Inst.text(name_text,16,Color.WHITE,UITheme.face("medium"))
	_label.mouse_filter = MOUSE_FILTER_IGNORE
	_label.clip_text = true
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_label)
	resized.connect(_layout)


func _layout() -> void:
	_label.position = Vector2(8, size.y - 35)
	_label.size = Vector2(size.x-16, 27)
	if not _picture:
		return
	if not slot.is_empty():
		var h := minf(size.y-37.0,(size.x-12.0)*220.0/300.0)
		_picture.size = Vector2(h*300.0/220.0,h)
		_picture.position = Vector2((size.x-_picture.size.x)*0.5,4.0)
		return
	var side := minf(107, size.y-44)
	var x := roundf(size.x*0.5 - side*0.5)
	_picture.position = Vector2(x-7,10)
	_picture.size = Vector2.ONE*side
	_disc.position = Vector2(x+18 if _picture.visible else x,14)
	_disc.size = Vector2.ONE * (side-7)


func _draw() -> void:
	var tint := AMBER if scratched else ICE
	if not slot.is_empty() and not locked:
		# Soft pool under the actual model. A concentrated reflection anchors
		# the floating lamp without a second ring on the floor.
		draw_set_transform(Vector2(size.x*0.50,106.0),0,Vector2(1.0,0.18))
		for i in 15:
			draw_circle(Vector2.ZERO, 7+i*4, Color(lamp,0.04-i*0.002),true,-1,true)
		draw_set_transform(Vector2.ZERO)
	# Both pointer entry and keyboard focus change the preview. Focus can
	# remain on the previous tile after moving the pointer or tapping.
	if selected:
		var frame := Inst.box(Color(tint,0.12),Color(tint,0.75),1,0)
		frame.border_width_bottom = 3
		draw_style_box(frame,Rect2(Vector2(5,4),size-Vector2(10,9)))
	elif is_hovered():
		draw_style_box(Inst.box(Color(tint,0.06),Color(tint,0.3),1,0),Rect2(Vector2(5,4),size-Vector2(10,9)))
	if _picture and _picture.visible and slot.is_empty():
		var mat := UITheme.box(Color("04101a"),Color(ICE,0.45),1,1,0)
		mat.shadow_size = 5
		mat.shadow_color = Color(0,0,0,0.7)
		draw_style_box(mat,_picture.get_rect().grow(1))
	if locked:
		var c := Vector2(size.x-19,26) if slot.is_empty() else Vector2(size.x*0.5,58)
		var k := 1.0 if slot.is_empty() else 1.6
		draw_circle(c,13*k,Color(0.03,0.04,0.05,0.86),true,-1,true)
		draw_arc(c+Vector2(0,-2)*k,4*k,PI,TAU,16,Color("d2d1ce"),2*k,true)
		draw_style_box(UITheme.box(Color("d2d1ce"),Color.TRANSPARENT,0,2,0),Rect2(c+Vector2(-6,-2)*k,Vector2(12,10)*k))
		draw_circle(c+Vector2(0,2.6)*k,1.75*k,Color("151717"))
	elif playing and not slot.is_empty():
		var at := Vector2(size.x-24,23)
		draw_polyline(PackedVector2Array([at+Vector2(-6,0),at+Vector2(-2,4),at+Vector2(6,-5)]),ICE,2.1,true)
	elif playing:
		for i in 4:
			var pos := Vector2(size.x-29+i*4,26)
			var d := Vector2(0,[4,8,5,3][i])
			draw_line(pos-d,pos+d,tint,2.5,true)
	elif scratched:
		draw_string(UITheme.face("bold"),Vector2(size.x-24,34),"1",HORIZONTAL_ALIGNMENT_LEFT,18,17,AMBER)


func refresh_avatar() -> void:
	if _picture is Avatar:
		(_picture as Avatar).show_bot(true,true,slot,key)

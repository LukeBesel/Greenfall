class_name TunesPicker
extends CanvasLayer
## Juno's receiver. The surrounding district and crew keep running. The
## live controls and inventory share one source of truth with the Locker.

const ACTION := "open_radio"
const Row := preload("res://ui/disc_row.gd")
const Art := preload("res://ui/album_art.gd")
const Glass := preload("res://ui/deck_glass.gd")
const ICE := Color("65f4fc")
const AMBER := Color("ffbf75")
const TEXT := Color("fff8eb")
const SOFT := Color("d4d0c9")
const W := 1240.0
const H := 682.0
const START := 743.0
const PAGES := ["shells","hats","glows","designs"]

var world: Node
var is_open := false
var _hidden_hud: Array[CanvasLayer] = []  # [machines3] the HUD layers this screen hides while open
var _shoulder: GlimBot
var _root: Control
var _card: Control
var _title: Label
var _remote := preload("res://ui/record_controls.gd").new()
var _count: Label
var _track: Label
var _credit: Label
var _genre: Label
var _bio: Label
var _where: Label
var _hint: Button
var _scroll: ScrollContainer
var _list: HBoxContainer
var _sleeve := preload("res://ui/record_sleeve.gd").new()
var _hero := preload("res://ui/receiver_avatar.gd").new()
var _modes: Dictionary = {}
var _collection: Button
var _case: Button
var _confirm: Button
var _empty: Label
var _broken := false
var _armed := ""
var _active := ""
var _selected := ""
var _tabs: Dictionary = {}
var _target := ""
var _heading: Label
var _position: Label
var _duration: Label
var _action: Button
var _volume: HSlider
var _level: Label
var _save_volume := false
var _samples: Array = []
var _progress := 0.0
var _elapsed := 0.0
var _last_paused := false
var _page_left: Button
var _page_right: Button
var _clock := 0.0


func _at(node: Control, x: float, y: float, w: float, h: float) -> void:
	_card.add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)


func _line(x: float, y: float, w: float, h: float, px: int, col: Color, weight := "medium", multiline := false, track := 0) -> Label:
	var l := Inst.text("",px,col,UITheme.face(weight,track))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if multiline:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_constant_override("line_spacing",0)
		l.max_lines_visible = maxi(1, int(h/(1.15*px)))
	_at(l,x,y,w,h)
	return l


func _button(x: float, y: float, w: float, h: float, caption: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = caption
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", UITheme.face("medium"))
	b.add_theme_font_size_override("font_size",16)
	b.pressed.connect(cb)
	_at(b,x,y,w,h)
	_style(b,false)
	return b


func _style(b: Button, on: bool, tint := ICE) -> void:
	var sb := UITheme.box(Color(tint,0.085) if on else Color.TRANSPARENT,Color(tint,0.92),0,2,2)
	sb.border_width_bottom = 2 if on else 0
	b.add_theme_stylebox_override("normal",sb)
	b.add_theme_stylebox_override("hover", UITheme.box(Color(tint,0.13),Color(tint,0.45),1,4,2))
	b.add_theme_stylebox_override("pressed",UITheme.box(Color(tint,0.25),tint,1,4,2))
	b.add_theme_stylebox_override("focus",UITheme.box(Color.TRANSPARENT,Color(tint,0.85),1,4,2))
	b.add_theme_color_override("font_color",tint if on else TEXT)
	b.add_theme_color_override("font_focus_color",Color.WHITE)
	b.add_theme_color_override("font_hover_color",Color.WHITE)


func _ready() -> void:
	name = "TunesPicker"
	layer = 32
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UITheme.get_theme()
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://ui/receiver_glass.gdshader")
	backdrop.material = mat
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(backdrop)
	_card = Control.new()
	_root.add_child(_card)
	_card.size = Vector2(W,H)
	_card.mouse_filter = Control.MOUSE_FILTER_PASS
	_card.draw.connect(_chassis)
	_root.resized.connect(_fit)
	_fit()
	_at(_hero,24,0,672,460)
	_title = _line(818,7,249,50,34,TEXT,"regular",false,5)
	_count = _line(1059,12,105,38,15,ICE,"semibold",false,1)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint = _button(1175,11,45,40,"",close)
	_hint.draw.connect(func() -> void:
		for s in [-1,1]:
			_hint.draw_line(Vector2(22-7,20-s*7),Vector2(22+7,20+s*7),TEXT,1.9,true))
	_heading = _line(789,64,426,29,14,TEXT,"semibold",false,2)
	_at(_sleeve,771,106,168,134)
	_track = _line(948,96,265,35,23,TEXT,"semibold")
	_credit = _line(948,130,265,25,14,SOFT)
	_position = _line(948,201,100,19,13,SOFT)
	_duration = _line(1125,201,88,19,13,SOFT)
	_duration.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_at(_remote,1016,216,132,48)
	_remote.activated.connect(_transport)
	_action = _button(996,221,168,38,"",_act)
	_action.move_to_front()
	_style(_action,true)
	_build_styles()
	_build_volume()
	_genre = _line(770,306,441,26,14,ICE,"semibold",false,1)
	_bio = _line(770,333,442,67,16,TEXT,"regular",true)
	_bio.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_where = _line(770,401,442,45,14,ICE,"medium",true)
	_confirm = _button(764,388,454,47,"",_play_armed)
	_style(_confirm,true,AMBER)
	_confirm.hide()
	_collection = _button(24,470,172,42,"",_choose.bind(false))
	_case = _button(203,470,191,42,"",_choose.bind(true))
	for i in PAGES.size():
		var slot: String = PAGES[i]
		_tabs[slot] = _button(419+128*i,470,122,42,"",_styles.bind(slot))
	# Keep music commands together, apart from the two libraries and the
	# four outfit slots. Their full names are available on hover and to AT.
	for i in 3:
		var id: String = ["",Tunes.SHUFFLE,Tunes.OFF][i]
		var b := _button(1046+58*i,470,52,42,"",_pick.bind(id))
		b.set_meta("pick",id)
		b.draw.connect(Glass.mode_icon.bind(b,i))
		_modes[id] = b
	_scroll = ScrollContainer.new()
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.follow_focus = true
	_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	_at(_scroll,46,517,1148,155)
	_list = HBoxContainer.new()
	_list.alignment = BoxContainer.ALIGNMENT_CENTER
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation",7)
	_scroll.add_child(_list)
	_scroll.gui_input.connect(_wheel)
	_empty = _line(240,549,760,75,19,SOFT,"medium",true)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_left = _button(6,535,37,108,"",_scroll_by.bind(-1))
	_page_right = _button(1197,535,37,108,"",_scroll_by.bind(1))
	for arrow in [_page_left,_page_right]:
		var dir := -1 if arrow == _page_left else 1
		arrow.draw.connect(func() -> void:
			arrow.draw_polyline(PackedVector2Array([Vector2(18-dir*4,44),Vector2(18+dir*4,54),Vector2(18-dir*4,64)]),TEXT,2.1,true))
	_page_left.accessibility_name = tr("Previous")
	_page_right.accessibility_name = tr("Next")
	_root.visible = false
	set_process(false)
	if DevHooks.has("show-records"):
		_show_when_ready()


func _show_when_ready() -> void:
	while is_inside_tree() and (not Tunes.radio_open() or not world or world.get("building") or (world.has_method("any_screen_open") and world.any_screen_open())):
		await get_tree().process_frame
	if is_inside_tree():
		open()
		if DevHooks.get_s("show-records","") in _tabs:
			_styles(DevHooks.get_s("show-records",""))


func _build_volume() -> void:
	_volume = HSlider.new()
	_volume.min_value = 0
	_volume.max_value = 100
	_volume.step = 1
	_volume.accessibility_name = tr("Music volume")
	_volume.add_theme_stylebox_override("slider",UITheme.box(Color("797774"),Color.TRANSPARENT,0,3,2))
	for style in ["grabber_area","grabber_area_highlight"]:
		_volume.add_theme_stylebox_override(style,UITheme.box(ICE,Color.TRANSPARENT,0,3,2))
	for item in ["grabber","grabber_highlight"]:
		_volume.add_theme_icon_override(item,GradientTexture2D.new())
		var dot := _volume.get_theme_icon(item) as GradientTexture2D
		dot.width = 16
		dot.height = 16
		dot.fill = GradientTexture2D.FILL_RADIAL
		dot.fill_from = Vector2(0.5,0.5)
		dot.fill_to = Vector2(1,0.5)
		dot.gradient = Gradient.new()
		dot.gradient.offsets = PackedFloat32Array([0,0.59,0.72,1])
		dot.gradient.colors = PackedColorArray([Color.WHITE,Color.WHITE,ICE,Color(ICE,0)])
	_volume.value_changed.connect(func(level: float) -> void:
		Settings.music_volume = level/100.0
		Audio.apply_volumes()
		_level.text = "%d%%" % int(level)
		_save_volume = true)
	_at(_volume,810,265,340,31)
	_level = _line(1156,263,58,34,15,TEXT,"medium")
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _chassis() -> void:
	Glass.panel(_card,Rect2(START,1,W-START-1,450),18,Color(0.069,0.072,0.080,0.88),Color(0.89,0.9,0.92,0.58))
	Glass.panel(_card,Rect2(1,463,W-2,H-464),19,Color(0.063,0.066,0.076,0.89),Color(0.89,0.9,0.92,0.53))
	for x in [769,783]:
		_card.draw_colored_polygon(PackedVector2Array([Vector2(x,44),Vector2(x+12,19),Vector2(x+21,19),Vector2(x+9,44)]),ICE if x==769 else Color("2c9ca6"))
	for y in [59,301]:
		_card.draw_line(Vector2(769,y),Vector2(1213,y),Color(1,1,1,0.42),1,true)
	_card.draw_line(Vector2(24,514),Vector2(1217,514),Color(1,1,1,0.22),1)
	_card.draw_colored_polygon(PackedVector2Array([Vector2(771,73),Vector2(781,79),Vector2(771,85)]),AMBER if _broken else ICE)
	_card.draw_colored_polygon(PackedVector2Array([Vector2(772,277),Vector2(778,277),Vector2(785,272),Vector2(785,289),Vector2(778,284),Vector2(772,284)]),TEXT)
	for r in [8,12]:
		_card.draw_arc(Vector2(784,280),r,-0.72,0.72,16,TEXT,1.7,true)
	if _sleeve.visible:
		var tint := AMBER if _broken else ICE
		Glass.wave(_card,_samples, Rect2(949,157,263,33),_progress,tint)
		_card.draw_line(Vector2(949,197),Vector2(1212,197),Color("84827f"),3,true)
		var end := Vector2(949 + 263*_progress,197)
		_card.draw_line(Vector2(949,197),end,tint,3,true)
		_card.draw_circle(end,6,Color(tint,0.3),true,-1,true)
		_card.draw_circle(end,3.8,Color.WHITE,true,-1,true)


func _fit() -> void:
	var k := maxf(0.1,minf((_root.size.x-28)/W, (_root.size.y-24)/H))
	_card.scale = Vector2.ONE*k
	_card.position = ((_root.size-_card.size*k)*0.5).round()


func _wheel(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll_by(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
		get_viewport().set_input_as_handled()


func _scroll_by(step: int) -> void:
	_scroll.scroll_horizontal += step*190


func _input(event: InputEvent) -> void:
	if is_open and MachineKit.tab_closes(event):  # [machines3] Tab closes it, as it closes the workbench
		close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and not event.is_echo():
		if is_open:
			close()
		elif can_open():
			open()
		else:
			return
		get_viewport().set_input_as_handled()
	elif is_open and event.is_action_pressed("ui_cancel"):
		if not _armed.is_empty():
			_disarm()
		else:
			close()
		get_viewport().set_input_as_handled()
	elif is_open:
		var step := _remote.key_step(event)
		if _armed.is_empty() and step!=2 and Settings.find_conflict("",event).is_empty():
			_remote.activate(step)
		get_viewport().set_input_as_handled()


func can_open() -> bool:
	if is_open or not (Tunes.radio_open() or Tunes.glim_built()) or get_tree().paused:
		return false
	if not world:
		return true
	if world.has_method("any_screen_open") and world.any_screen_open():
		return false
	var so := world.get("orbit") as SliceOrbit
	return not world.get("launching") and not (so and so.sites and so.sites.hop and so.sites.hop.flying)


func open() -> void:
	if not can_open():
		return
	is_open = true
	_hidden_hud = HoloFrame.hide_hud(get_tree(), layer)  # [machines3] no HUD over this screen
	# Juno flies into the foreground. Keep his follower moving with the
	# world, but show him only once. Other systems can hide him for a cut.
	var guide := GlimDirector.of(world)
	if guide and is_instance_valid(guide.bot) and guide.bot.visible and Tunes.glim_built():
		_shoulder = guide.bot
		_shoulder.set_in_receiver(true)
	var so := world.get("orbit") as SliceOrbit if world else null
	if so:
		so.set_input(false)
	_title.text = tr("Juno").to_upper() if Tunes.glim_built() else tr("Lumi").to_upper()
	_hint.tooltip_text = tr("%s / Esc  close") % Settings.glyph(ACTION)
	_hint.accessibility_name = tr("Close")
	_count.text = "CD   %02d / %02d" % [Tunes.found_count(), Tunes.listed().size()]
	_volume.set_value_no_signal(roundf(Settings.music_volume*100))
	_level.text = "%d%%" % roundi(Settings.music_volume*100)
	var modes := [tr("Random songs"), tr("Shuffle"), tr("Stop the music")]
	for i in modes.size():
		var command: Button = _modes.values()[i]
		command.tooltip_text = modes[i]
		command.accessibility_name = modes[i]
	_tabs["shells"].text = tr("Skins")
	_tabs["designs"].text = tr("Wings")
	_tabs["hats"].text = tr("Hats")
	_tabs["glows"].text = tr("Glow")
	for b: Button in _tabs.values():
		b.visible = Tunes.glim_built()
	_active = Tunes.now_playing()
	_last_paused = false
	_root.visible = true
	if Tunes.glim_built() and not Tunes.radio_open():
		_styles("shells")
	else:
		var deck := Tunes.director()
		_choose(deck != null and deck.scratch_busy())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	EventBus.ui_modal_changed.emit(true)
	set_process(true)


func close() -> void:
	if not is_open:
		return
	is_open = false
	HoloFrame.show_hud(_hidden_hud)
	_restore_guide()
	_root.visible = false
	_hero.sleep()
	_clear_items()
	set_process(false)
	if _save_volume:
		Settings.save_settings()
		_save_volume = false
	EventBus.ui_modal_changed.emit(false)
	if world and world.has_method("_on_modal_closed"):
		world._on_modal_closed()


func _restore_guide() -> void:
	if is_instance_valid(_shoulder):
		_shoulder.set_in_receiver(false)
	_shoulder = null


func _exit_tree() -> void:
	_restore_guide()


func _clear_items() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()


func _top(slot: String, broken := false) -> void:
	_target = slot
	_broken = broken
	_armed = ""
	_selected = ""
	_confirm.hide()
	_empty.hide()
	_where.show()
	_where.size.x = 442
	_where.add_theme_color_override("font_color", ICE)
	_style(_collection,slot=="" and not broken)
	_style(_case,broken,AMBER)
	_collection.text = tr("Collection") + "   %02d" % Tunes.found_count()
	_case.text = tr("Scratched") + "   %d / %d" % [Tunes.held().size(), Tunes.case_size()]
	for id: String in _tabs:
		_style(_tabs[id],slot==id)
	for id: String in _modes:
		_style(_modes[id],Radio.playing()==id)
		_modes[id].visible = slot.is_empty() and Tunes.radio_open()
	for c in [_track,_credit,_position,_duration,_sleeve]:
		c.visible = slot == ""
	_remote.visible = false
	_action.visible = false
	_scroll.scroll_horizontal = 0
	_clear_items()
	_look.hide()
	_equip.hide()
	_pair.hide()
	for arrow in _fits:
		arrow.hide()
	_page_left.hide()
	_page_right.hide()
	_card.queue_redraw()


func _playing_scratch() -> bool:
	var d := Tunes.director()
	return d != null and not _active.is_empty() and d.scratch == _active


func _choose(broken: bool) -> void:
	_top("",broken)
	_action.position = Vector2(996,221)
	_hero.show_bot(Tunes.glim_built())
	var cds: Array = Tunes.held().duplicate() if broken else Tunes.found()
	var first := Tunes.first_cd_id()
	if first in cds and not broken:
		cds.erase(first)
		cds.push_front(first)
	var focus: Button
	for id: String in cds:
		var item := Row.new()
		item.set_meta("pick",id)
		item.fill(id,broken,_active==id,not broken and not Tunes.can_play(id))
		_cell(item,_preview.bind(id),_pick.bind(id))
		if not focus or id == _active or (_active.is_empty() and id == Radio.playing()):
			focus = item
	_pages()
	# A scratched disc has already left the case by the time it can be
	# heard. Show the running player without making a new playable row.
	if broken and _playing_scratch():
		_preview(_active)
		_focus_later.call_deferred(_remote.buttons[1] if _remote.visible else _case)
		if not focus:
			_empty.show()
			_empty.text = tr("Find scratched CDs in the rubble. Each has one play left.")
	elif focus:
		_preview(str(focus.get_meta("pick")))
		_focus_later.call_deferred(focus)
	else:
		_empty.show()
		_empty.text = tr("Find scratched CDs in the rubble. Each has one play left.") if broken else tr("Find a CD")
		_where.text = tr("A scratched CD breaks after one play.") if broken else ""
		_where.add_theme_color_override("font_color",AMBER)
		_heading.text = tr("Scratched").to_upper() if broken else tr("Collection").to_upper()
		for c in [_track,_credit,_position,_duration,_sleeve,_genre,_bio]:
			c.hide()
		_focus_later.call_deferred(_case if broken else _collection)


func _pages() -> void:
	_page_left.visible = _list.get_child_count() > 6
	_page_right.visible = _page_left.visible


func _cell(item: Button, preview: Callable, choose: Callable) -> void:
	item.focus_entered.connect(preview)
	item.mouse_entered.connect(preview)
	item.pressed.connect(choose)
	item.gui_input.connect(_wheel)
	_list.add_child(item)


func _focus_later(b: Button) -> void:
	if is_open and is_instance_valid(b) and b.is_inside_tree() and b.is_visible_in_tree():
		# A tap can arrive before the deferred initial focus. Keep the new
		# selection so the cap editor and its field don't disappear on touch.
		if not _target.is_empty() and _list.is_ancestor_of(b) and b.get_meta("pick")!=_outfit:
			return
		b.grab_focus()
		if _list.is_ancestor_of(b):
			_scroll.ensure_control_visible(b)


func row(id: String) -> Button:
	if _target.is_empty() and _modes.has(id):
		return _modes[id]
	for b in _list.get_children():
		if str(b.get_meta("pick","")) == id:
			return b
	return null


func _preview(id: String) -> void:
	if not is_open or _armed != "":
		return
	_selected = id
	_track.text = tr(Tunes.title(id))
	_track.tooltip_text = _track.text
	_track.add_theme_font_size_override("font_size",19 if _track.text.length()>21 else 23)
	_credit.text = Tunes.credit(id)
	_credit.tooltip_text = _credit.text
	_credit.mouse_filter = Control.MOUSE_FILTER_PASS
	_credit.add_theme_font_size_override("font_size",13 if _credit.text.length()>37 else 15)
	var a := Tunes.artist(str(Tunes.song(id).get("artist","")))
	var genre := str(a.get("genre",""))
	_genre.show()
	_bio.show()
	_genre.text = (tr(genre).to_upper()+"    /    " if genre!="" else "")+"%d BPM" % roundi(Tunes.bpm_of(id))
	_bio.text = tr(str(Tunes.song(id).get("sleeve",a.get("bio",""))))
	_bio.tooltip_text = _bio.text
	_bio.mouse_filter = Control.MOUSE_FILTER_PASS
	_bio.add_theme_font_size_override("font_size",14 if _bio.text.length()>130 else 16)
	_samples = Art.envelope(id)
	var stream := Tunes.stream(id)
	_duration.text = _stamp(roundi(stream.get_length())) if stream else ""
	_sleeve.show_track(id,_broken,_active==id)
	if not _target.is_empty():
		_genre.hide()
		_bio.hide()
		_sync_track()
		return
	for b in _list.get_children():
		b.selected = b.key==id
		b.queue_redraw()
	var blocked := not _broken and not Tunes.can_play(id)
	_where.add_theme_color_override("font_color",AMBER if _broken or blocked else ICE)
	if _broken:
		_where.text = tr("A scratched CD breaks after one play.")
	elif blocked:
		_where.text = ExtrasCdList.access_hint()
	elif Tunes.is_secret(id):
		_where.text = Tunes.secret_source(id)
	elif Tunes.glim_music():
		_where.text = tr("Juno can play your collection anywhere.")
	else:
		_where.text = tr("Found on %s") % Tunes.planet_name(Tunes.where_found(id))
	_sync_track()


static func _stamp(seconds: int) -> String:
	return "%d:%02d" % [seconds / 60,seconds % 60]


func _sync_track() -> void:
	if _selected.is_empty():
		return
	var d := Tunes.director()
	var audible: bool = d and d.on_air() and _selected == _active
	_remote.visible = audible and _armed.is_empty()
	_action.visible = not audible and _armed.is_empty() and (not _broken or _selected in Tunes.held())
	_action.text = tr("1 PLAY") if _broken else tr("Play")
	_action.disabled = not _broken and not Tunes.can_play(_selected)
	_style(_action,not _action.disabled,AMBER if _broken else ICE)
	if audible:
		_remote.sync(d,true)
		_heading.text = tr("Paused").to_upper() if d.listening_paused else tr("NOW PLAYING")
	else:
		_heading.text = tr("Scratched").to_upper() if _broken else tr("Collection").to_upper()
	_update_wave(d)


func _update_wave(d: Node) -> void:
	var playing := d!=null and _selected == _active and not _active.is_empty()
	_elapsed = d.position() if playing else 0.0
	_progress = clampf(_elapsed/maxf(d.track_length(),0.1),0.0,1.0) if playing else 0.0
	_position.text = _stamp(floori(_elapsed))
	_card.queue_redraw()


func _transport(_step: int) -> void:
	_refresh_audio(true)


func _refresh_audio(follow: bool) -> void:
	var d := Tunes.director()
	var now := Tunes.now_playing()
	var paused: bool = d and d.listening_paused
	var changed := now != _active
	var was_live := _active == _selected
	_active = now
	_last_paused = paused
	# A requested disc may start after speech ends, while the case has
	# been reopened. Drop the spent copy and keep the running transport.
	if changed and _playing_scratch():
		_case.text = tr("Scratched") + "   %d / %d" % [Tunes.held().size(), Tunes.case_size()]
		if _target.is_empty():
			_choose(true)
			return
	if not _armed.is_empty():
		return
	if not _target.is_empty():
		_style_track()
		return
	for b in _list.get_children():
		b.playing = b.key == _active
		b.queue_redraw()
	for mode in _modes:
		_style(_modes[mode],Radio.playing()==mode)
	if changed and _broken and was_live and _selected not in Tunes.held():
		# The last listen ended while the case was open.
		_choose(now.is_empty() or _playing_scratch())
	elif not now.is_empty() and (follow or (changed and was_live)) and row(now):
		_preview(now)
		if not Settings.last_input_pad:
			_scroll.ensure_control_visible(row(now))
	elif not _selected.is_empty():
		_sleeve.show_track(_selected,_broken,not paused and now==_selected)
		_sync_track()


func _process(delta: float) -> void:
	_clock += delta
	if _clock < 0.095:
		return
	_clock = 0
	var d := Tunes.director()
	if not d:
		return
	if _active!=d.current() or d.listening_paused!=_last_paused or (_armed.is_empty() and not _selected.is_empty() and _remote.visible!=(d.on_air() and _selected==_active)):
		_refresh_audio(false)
	elif _selected==_active and _active!="":
		_update_wave(d)


func _act() -> void:
	_pick(_selected)


func _disarm() -> void:
	var old := _armed
	_armed = ""
	_confirm.hide()
	_where.show()
	_where.size.x = 442
	_sync_track()
	var b := row(old)
	if b:
		b.grab_focus()


func _play_armed() -> void:
	if not is_open or _armed.is_empty():
		return
	if Tunes.play_scratched(_armed):
		close()
		return
	_disarm()
	_where.text = tr("Turn up the volume to play this CD.") if Tunes.scratch_muted() else tr("Wait for the current disc to finish.")


func _pick(id: String) -> void:
	if not is_open:
		return
	if _broken and not _modes.has(id):
		var deck := Tunes.director()
		if deck and deck.scratch_busy():
			_where.text = tr("Wait for the current disc to finish.")
			return
		if not Tunes.can_play_scratched(id):
			return
		if not _armed.is_empty():
			_disarm()
		_preview(id)
		_armed = id
		_confirm.text = tr("Play once: %s") % tr(Tunes.title(id))
		_where.hide()
		_action.hide()
		_confirm.show()
		_confirm.grab_focus()
		return
	if not Radio.play(id):
		_where.text = ExtrasCdList.access_hint()
		_where.add_theme_color_override("font_color",AMBER)
		return
	Audio.play("click",1.0,-6.0)
	if not _target.is_empty():
		_refresh_audio(true)
	else:
		close()


# The bottom rail changes pages. Each preview is local until the player
# explicitly chooses it. Unlocks, costs and colors stay with the Locker.
var _look: Control
var _choice: Label
var _options: HBoxContainer
var _equip: Button
var _pair: Button
var _fits: Array[Button] = []
var _outfit := ""
var _initial: LineEdit


func _build_styles() -> void:
	_look = Control.new()
	_look.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_at(_look,770,303,446,145)
	_choice = Inst.text("",20,TEXT,UITheme.face("semibold"))
	_choice.size = Vector2(289,43)
	_choice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_choice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_choice.clip_text = true
	_look.add_child(_choice)
	_options = HBoxContainer.new()
	_options.position = Vector2(0,47)
	_options.add_theme_constant_override("separation",8)
	_look.add_child(_options)
	_equip = _button(1068,308,144,36,"",_wear_selection)
	_pair = _button(1035,403,177,38,tr("Match Lumi"),_match_lumi)
	_pair.add_theme_stylebox_override("normal",UITheme.box(Color(ICE,0.06),Color(ICE,0.5),1,5,3))
	_pair.add_theme_color_override("font_color", ICE)
	for side in [false,true]:
		var b := _button(990 if not side else 1103,353,109,39,tr("Backward") if side else tr("Forward"),_fit_cap.bind(side))
		_fits.append(b)
	_initial = LineEdit.new()
	_initial.max_length = 1
	_initial.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_initial.placeholder_text = "–"
	_initial.add_theme_constant_override("minimum_character_width", 1)
	_initial.position = Vector2(352,97)
	_initial.size = Vector2(80,40)
	_initial.add_theme_font_override("font",UITheme.face("bold"))
	_initial.add_theme_font_size_override("font_size",21)
	_initial.add_theme_stylebox_override("normal",UITheme.box(Color(0.12,0.14,0.17,0.82),Color(ICE,0.55),1,6,4))
	_initial.tooltip_text = tr("Hat initial")
	_initial.accessibility_name = _initial.tooltip_text
	_initial.add_theme_stylebox_override("focus",UITheme.box(Color(ICE,0.09),ICE,2,6,4))
	_initial.select_all_on_focus = true
	_initial.text_changed.connect(_monogram)
	_initial.text_submitted.connect(func(_t: String) -> void: _initial.release_focus())
	_look.add_child(_initial)


func _style_track() -> void:
	for mode in _modes:
		_style(_modes[mode],Radio.playing()==mode)
	var id := _active
	if id.is_empty():
		var found := Tunes.found()
		id = found[0] if not found.is_empty() else ""
	for c in [_track,_credit,_position,_duration,_sleeve]:
		c.visible = not id.is_empty()
	_genre.hide()
	_bio.hide()
	if id.is_empty():
		_heading.text = tr("Find a CD")
		_action.hide()
		_remote.hide()
	else:
		_preview(id)


func _styles(slot: String) -> void:
	if not is_open or not Tunes.glim_built() or slot not in PAGES:
		return
	_top(slot)
	_look.show()
	_style_track()
	_hero.show_bot(true)
	var items := Glim.looks(slot)
	if slot=="hats":
		items = [{"id":"","name":"Remove hat"}]
		for family: Array in Glim.hat_families().values():
			var id: String = Glim.equipped_hat() if Glim.equipped_hat() in family else family[0]
			items.append(Glim.look("hats",id))
	var focus: Button
	for item: Dictionary in items:
		var id := str(item["id"])
		var tile := Row.new()
		tile.set_meta("pick",id)
		var locked := not Glim.look_unlocked(slot,id)
		var caption := tr(str(item["name"]))
		if slot == "shells" and item.has("pair"):
			caption = tr(str(Designs.def(item.pair)["name"]))
		tile.outfit(slot,id,LumiStyle.LOCKED_NAME if locked else caption,locked)
		if locked:
			tile.accessibility_description = _locked_hint(slot,id)
		_cell(tile,_inspect.bind(slot,id),_wear.bind(id))
		if not focus or id==Glim.worn(slot):
			focus = tile
	_pages()
	if focus:
		_inspect(slot,focus.key)
		_focus_later.call_deferred(focus)


func _colors(slot: String, items: Array) -> void:
	for b in _options.get_children():
		_options.remove_child(b)
		b.queue_free()
	_options.size = Vector2.ZERO
	for item: Dictionary in items:
		if not item.has("color"):
			continue
		var id := str(item.id)
		var b := Button.new()
		var shell := _outfit if _target=="shells" else Glim.worn("shells")
		var tint := Glim.light_for(shell,id) if slot=="glows" else Color.html(item.color)
		var owned := Glim.look_unlocked(slot,id)
		b.focus_mode = Control.FOCUS_ALL
		b.custom_minimum_size = Vector2(44,44)
		b.flat = true
		b.tooltip_text = tr(item.name) if owned else _locked_hint(slot,id)
		b.accessibility_name = b.tooltip_text
		b.set_meta("option",id)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for mode in ["normal","hover","pressed","focus","disabled"]:
			b.add_theme_stylebox_override(mode,StyleBoxEmpty.new())
		b.draw.connect(_swatch.bind(b,slot,id,tint,owned))
		b.pressed.connect(_color_pick.bind(slot,id))
		_options.add_child(b)


func _swatch(b: Button, slot: String, id: String, tint: Color, owned: bool) -> void:
	var c := b.size*0.5
	if owned:
		for i in 7:
			b.draw_circle(c,15+i,Color(tint,0.085),true,-1,true)
	b.draw_circle(c,14,tint if owned else tint.darkened(0.65),true,-1,true)
	b.draw_arc(c,14,0,TAU,45,tint.lightened(0.38),1.5,true)
	if not owned:
		b.draw_arc(c+Vector2(0,-2),4.0,PI,TAU,12,TEXT,1.8,true)
		b.draw_rect(Rect2(c-Vector2(5,2),Vector2(10,8)),TEXT)
	if slot == "glows" and id == "matched":
		# Slanted chain links identify the automatic shell/light pairing.
		var ink := Color("11343c")
		var axis := Vector2(1, -1).normalized()
		var side := Vector2(1, 1).normalized()
		for sign_ in [-1.0, 1.0]:
			var end: Vector2 = c + axis * sign_ * 6.0
			var a := axis.angle() + (PI if sign_ < 0 else 0.0)
			b.draw_arc(end, 4.0, a - PI / 2.0, a + PI / 2.0, 12, ink, 2.1, true)
			for delta in [-4.0, 4.0]:
				b.draw_line(end + side * delta, c + side * delta + axis * sign_, ink, 2.1, true)
		b.draw_line(c - axis * 5.0, c + axis * 5.0, ink, 2.2, true)
	if Glim.worn(slot)==id or b.has_focus() or b.is_hovered():
		b.draw_arc(c,19,0,TAU,48,TEXT,2.4,true)


func _fit_cap(backward: bool) -> void:
	var color: String = Glim.look("hats",_outfit).get("color","")
	for hat: Dictionary in Glim.hats():
		if hat.get("shape")=="cap" and hat.get("color")==color and bool(hat.get("backward",false))==backward:
			_color_pick("hats",hat.id)
			_focus_later.call_deferred(_fits[int(backward)])
			return


func _color_pick(slot: String, id: String) -> void:
	if Glim.wear(slot,id):
		_applied()
		_styles(_target)
		for b in _options.get_children():
			if b.get_meta("option")==id:
				_focus_later.call_deferred(b)
		return
	_where.text = _locked_hint(slot,id)


func _locked_hint(slot: String,id: String) -> String:
	if not Glim.can_style():
		return tr("Build the Locker at the workbench.")
	if slot == "hats":
		return tr("Find hats in the rubble.")
	var hint := Glim.unlock_hint(slot,id)
	return tr(str(hint[0])) % [hint[1]] if hint[0]!="" else tr("Locked")


func _inspect(kind: String, id: String) -> void:
	if _target != kind:
		return
	_outfit = id
	var item := Glim.look(kind,id)
	var available := Glim.can_style() and Glim.look_unlocked(kind,id)
	var fitted := Glim.worn(kind)==id
	_choice.text = tr(str(item.name)) if item.has("name") else tr("Remove hat")
	_where.text = ""
	_where.size.x = 442
	_pair.hide()
	_initial.hide()
	var cap: bool = kind == "hats" and item.get("shape")=="cap"
	var back := bool(item.get("backward",false))
	for i in _fits.size():
		_fits[i].visible = cap
		_fits[i].disabled = not available
		_style(_fits[i],i==int(back))
	if kind == "glows":
		_colors("glows",Glim.looks("glows"))
		_choice.text = tr("Glow")+"   /   "+tr(str(item.name))
	elif kind == "shells":
		if item.has("pair"):
			_choice.text = tr(str(Designs.def(item.pair)["name"]))+"   /   "+tr(str(item.name))
		# A skin can inherit its factory lamps or keep a player's override.
		_colors("glows",Glim.looks("glows"))
		_where.text = tr("Glow")+"   /   "+tr(str(Glim.look("glows",Glim.worn("glows")).name))
	elif kind=="hats":
		var values: Array = []
		for group: Array in Glim.hat_families().values():
			if id in group and group.size()>1:
				for hat: String in group:
					var h := Glim.look("hats",hat)
					if bool(h.get("backward",false))==back:
						values.append(h)
		_colors("hats",values)
		if available and not id.is_empty():
			_initial.visible = true
			_initial.text = Glim.hat_initial()
			_where.text = tr("Hat initial")
			_where.size.x = 332
	else:
		_colors("",[])
		_where.text = tr(str(item.get("desc","")))
	if not available:
		_choice.text = LumiStyle.LOCKED_NAME
		_where.text = _locked_hint(kind,id)
		_colors("",[])
		for button in _fits:
			button.hide()
	elif kind=="shells":
		var linked := _lumi_shell()
		_pair.visible = not linked.is_empty() and Glim.look_unlocked("shells", linked) and (linked!=Glim.worn("shells") or Glim.worn("glows")!="matched")
		if _pair.visible:
			_where.size.x = 252
			_pair.text = tr("Match Lumi")
			_pair.tooltip_text = tr(str(Glim.look("shells",linked).name))
	_equip.visible = available or Glim.for_sale(kind,id)
	_equip.text = tr("Equipped") if fitted else tr("Equip")
	if Glim.for_sale(kind,id):
		_equip.text = tr("Buy")
	_equip.disabled = fitted or (not available and not GameState.can_afford_all(item.get("unlock",{}).get("cost",{})))
	_style(_equip,not _equip.disabled)
	_equip.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	_equip.add_theme_color_override("font_disabled_color", ICE if fitted else SOFT)
	for b in _list.get_children():
		b.selected = b.key==id
		b.playing = Glim.worn(kind)==b.key
		b.queue_redraw()
	if _hero.bot:
		_hero.show_bot(true,false,kind,id)


func _monogram(value: String) -> void:
	Glim.set_hat_initial(value)
	_initial.text = Glim.hat_initial()
	_initial.caret_column = _initial.text.length()
	_applied()
	for b in _list.get_children():
		if b.has_method("refresh_avatar"):
			b.refresh_avatar()
	if _hero.bot:
		_hero.show_bot(true,false,"hats",_outfit)


func _lumi_shell() -> String:
	return Glim.paired_shell(str(LumiStyle.current().get("preset", Designs.current())))


func _match_lumi() -> void:
	if not is_open or _target != "shells" or not Glim.can_style():
		return
	var id := _lumi_shell()
	if not id.is_empty() and Glim.wear("shells",id):
		Glim.wear("glows","matched")
		_applied()
		_styles("shells")


func _wear_selection() -> void:
	# The labelled purchase button is the only paid interaction. Selecting
	# a thumbnail or changing tabs must never charge the player's balance.
	if Glim.for_sale(_target,_outfit):
		if Glim.buy_look(_target,_outfit):
			Glim.wear(_target,_outfit)
			_applied()
			_styles(_target)
		return
	_wear(_outfit)


func _wear(id: String) -> void:
	if _target.is_empty():
		return
	var ok := Glim.equip_design(id) if _target=="designs" else Glim.wear(_target,id)
	if ok:
		_applied()
	_inspect(_target,id)


func _applied() -> void:
	var director := GlimDirector.of(world) if world else null
	if director:
		director.refresh()
	_hero.show_bot(true)
	if _hero.bot:
		_hero.bot.celebrate()
	Audio.play("click",1.13,-6.0)

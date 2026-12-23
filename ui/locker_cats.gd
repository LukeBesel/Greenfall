extends HBoxContainer
## Browse without changing the walking companion. Only the action button equips.
const Cat := preload("res://fauna/trail_cat.gd")
var view := ModelPreview.new(Vector2i(248,190))
var sample := Cat.new()
var hat_bar := HBoxContainer.new()
var shades := HFlowContainer.new()
var hat_label := Label.new()
var hats := OptionButton.new()
var hint := Label.new()
var title := Label.new()
var count := Label.new()
var friends := HFlowContainer.new()
var chips: Array[Button] = []
var action: Button
var index := 0
var world: Node
const Encounters := preload("res://fauna/pet_friends.gd")
var route: Button
var encounters: Encounters

func _ready() -> void:
	index = maxi(0,Cat.chosen())
	view.spin = 0
	view.pet_stage()
	view.frame(2.65,0.40)
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	HoloFrame.instrument(stage)
	add_theme_constant_override("separation",22)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.82
	left.custom_minimum_size.x = 288
	add_child(left)
	var header := HBoxContainer.new()
	left.add_child(header)
	header.add_child(HoloFrame.step_button(-1,tr("Previous pet"),page))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(title)
	header.add_child(HoloFrame.step_button(1,tr("Next pet"),page))
	left.add_child(stage)
	stage.add_child(view)
	view.mouse_filter = Control.MOUSE_FILTER_STOP
	view.mouse_default_cursor_shape = Control.CURSOR_DRAG
	view.gui_input.connect(_on_view)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size.x = 324
	right.add_theme_constant_override("separation",12)
	add_child(right)
	sample.preview = true
	sample.rotation.y = PI - 0.22
	sample.scale = Vector3.ONE*1.85
	sample.position = Vector3(0.022,0,-0.045)
	view.set_model(sample)
	# Everyone at a glance: a click shows that pet, a lock is one you haven't met yet.
	right.add_child(count)
	friends.add_theme_constant_override("h_separation",6)
	friends.add_theme_constant_override("v_separation",6)
	right.add_child(friends)
	for i in Cat.NAMES.size():
		var chip := Button.new()
		chip.text = Cat.NAMES[i]
		chip.custom_minimum_size = Vector2(96,38)
		chip.add_theme_font_size_override("font_size",16)
		chip.pressed.connect(func() -> void: page(i-index))
		chip.draw.connect(_mark_chip.bind(chip,i))
		friends.add_child(chip)
		chips.append(chip)
	right.add_child(HSeparator.new())
	for line in [title,count,hint]:
		line.add_theme_color_override("font_color",Color.WHITE if line == title else UITheme.CREAM)
		line.add_theme_font_size_override("font_size",22 if line == title else (18 if line == count else 16))
	title.add_theme_font_override("font",Inst.strong())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(hint)
	var tools := HFlowContainer.new()
	tools.add_theme_constant_override("h_separation",8)
	right.add_child(tools)
	action = _action_button(equip)
	tools.add_child(action)
	hats.custom_minimum_size = Vector2(128,36)
	hats.add_theme_font_size_override("font_size",16)
	hats.add_theme_stylebox_override("normal",HoloFrame.glass(0.9,0.6,6))
	hats.add_item(tr("No hat"))
	hats.set_item_metadata(0,"")
	for item: Dictionary in Glim.hats():
		if Glim.hat_owned(item.id):
			hats.add_item(tr(item.name))
			hats.set_item_metadata(hats.item_count-1,item.id)
	tools.add_child(hats)
	hats.hide()
	right.add_child(hat_bar)
	right.add_child(shades)
	hat_bar.add_child(HoloFrame.step_button(-1,tr("Previous hat"),page_hat))
	hat_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hat_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hat_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hat_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hat_bar.add_child(hat_label)
	hat_bar.add_child(HoloFrame.step_button(1,tr("Next hat"),page_hat))
	var back := hat_bar.get_child(0) as Button
	var on := hat_bar.get_child(2) as Button
	back.focus_neighbor_right = back.get_path_to(on)
	on.focus_neighbor_left = on.get_path_to(back)
	back.focus_neighbor_top = back.get_path_to(action)
	action.focus_neighbor_bottom = action.get_path_to(back)
	var orbit := world.get("orbit") as SliceOrbit if world else null
	if orbit:
		encounters = orbit.get_node_or_null("PetFriends") as Encounters
	route = _action_button(_track)
	tools.add_child(route)
	hats.item_selected.connect(func(i: int) -> void:
		if index == Cat.chosen():
			Cat.dress(hats.get_item_metadata(i))
			_update())
	_update()

func _action_button(what: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(180,42)
	b.add_theme_font_size_override("font_size",16)
	b.pressed.connect(what)
	return b


func _mark_chip(chip: Button, i: int) -> void:
	if not Cat.owned(i):
		chip.draw_set_transform(Vector2(15,chip.size.y*0.5),0.0,Vector2.ONE*0.75)
		HoloFrame.draw_lock(chip,Vector2.ZERO)
	elif i == Cat.chosen():  # out walking with Lumi
		var c := Vector2(15,chip.size.y*0.5)
		chip.draw_polyline(PackedVector2Array([c+Vector2(-5,0),c+Vector2(-1,4),c+Vector2(5,-4)]),Inst.ICE,2,true)


func _show_friends() -> void:
	var met := 0
	for i in chips.size():
		var known := Cat.owned(i)
		met += int(known)
		Inst.tab(chips[i],i == index)
		for state in ["normal","hover","pressed"]:
			chips[i].get_theme_stylebox(state).content_margin_left = 28 if not known or i == Cat.chosen() else 10
		if not known and i != index:
			chips[i].add_theme_color_override("font_color",Inst.DIM)
		chips[i].queue_redraw()
	count.text = "%s   %d / %d" % [tr("Pets"),met,Cat.NAMES.size()]


func page_hat(step: int) -> void:
	if not hats.disabled and index == Cat.chosen():
		hats.item_selected.emit(posmod(hats.selected+step,hats.item_count))


func _refresh_colors() -> void:
	for old in shades.get_children():
		shades.remove_child(old)
		old.queue_free()
	shades.visible = hat_bar.visible
	if not shades.visible:
		return
	var current := Glim.look("hats",Cat.current_hat())
	if not current.has("color"):
		return
	for i in range(1,hats.item_count):
		var item := Glim.look("hats",hats.get_item_metadata(i))
		if item.get("shape","") != current.get("shape","") or not item.has("color"):
			continue
		var reverse: bool = item.get("backward",false) != current.get("backward",false)
		if reverse and item.color != current.color:
			continue
		var b := Button.new()
		b.tooltip_text = hats.get_item_text(i)
		b.accessibility_name = b.tooltip_text
		b.custom_minimum_size = Vector2(38,38)
		if reverse:
			b.text = tr("Backward") if item.get("backward",false) else tr("Forward")
			Inst.secondary(b)
		else:
			var tint := Color.html(str(item.color))
			b.add_theme_stylebox_override("normal",Inst.box(tint,Color.WHITE if hats.selected==i else Inst.INK,2,4))
			b.add_theme_stylebox_override("hover",Inst.box(tint.lightened(0.12),HoloFrame.EDGE,2,4))
		b.pressed.connect(func() -> void: hats.item_selected.emit(i))
		shades.add_child(b)


## Drag (or the right stick) turns the pet, as every other picture in the Locker.
func _on_view(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_spin(event.relative.x*0.014)


func _process(delta: float) -> void:
	var stick := Input.get_joy_axis(Settings.last_pad_device, JOY_AXIS_RIGHT_X)
	if absf(stick) > 0.2:
		_spin(stick*delta*2.4)


func _spin(by: float) -> void:
	if turn and turn.is_valid():
		turn.kill()
	sample.rotation.y += by


var turn: Tween

func page(step: int) -> void:
	index = wrapi(index+step,0,Cat.NAMES.size())
	Audio.play("click",1.1,-8.0)
	_update()
	if turn and turn.is_valid():
		turn.kill()
	var facing := sample.rotation.y
	if not Settings.reduced_motion:
		sample.rotation.y += step * 0.44
		turn = create_tween()
		turn.tween_property(sample,"rotation:y",facing,0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _track() -> void:
	if is_instance_valid(encounters):
		encounters.toggle_route(index)
		_update()

func equip() -> void:
	if Cat.owned(index):
		Cat.select(-1 if index == Cat.chosen() else index)
		Audio.play("click",1.3,-6.0)
		_update()

func _update() -> void:
	var known := Cat.owned(index)
	var walking := index == Cat.chosen()
	sample.trial = index
	# The longer torso reads better in three-quarter view.
	sample.rotation.y = PI - (0.42 if index < 6 or index == 10 else 0.22)
	sample.scale = Vector3.ONE * (1.55 if index == 10 else 1.85)
	sample.refresh()
	title.text = "%s   ·   %s" % [Cat.NAMES[index],tr(Cat.COATS[index])]
	_show_friends()
	route.visible = not known and is_instance_valid(encounters) and encounters.spots.has(index)
	if route.visible:
		var tracked := Waypoint.personal_pet()
		route.disabled = tracked == "" and Waypoint.personal_point() != Vector3.ZERO
		route.text = tr("Clear your pin in Juno first") if route.disabled else (tr("Stop tracking") if tracked == Cat.NAMES[index] else tr("Track on compass"))
	hats.disabled = not walking or hats.item_count == 1
	hats.select(0)
	for i in range(1,hats.item_count):
		if walking and hats.get_item_metadata(i) == Cat.current_hat():
			hats.select(i)
	action.disabled = not known
	action.visible = known
	hat_bar.visible = walking and hats.item_count > 1
	hat_label.text = tr("Hat")+"   ·   "+hats.get_item_text(hats.selected)
	_refresh_colors()
	# Amber for the one thing to do; undoing it is a quiet button.
	if walking: Inst.secondary(action)
	else: Inst.primary(action)
	if Waypoint.personal_pet() == Cat.NAMES[index]: Inst.secondary(route)
	else: Inst.primary(route)
	action.text = tr("Leave at home") if walking else (tr("Walk together") if known else tr("Not yet friends"))
	hint.text = (tr("Walking together")+"  ·  " if walking else "")+Designs.companion_text(index)
	if not known:
		hint.text = tr("Look about %d m from Landing Yard along the Garden Row road. Give a treat to make friends.") % Cat.METRES[index]
		if route.visible and Waypoint.personal_pet() == Cat.NAMES[index]:
			hint.text = tr("Follow the cyan flag to %s. Get close and give a treat.") % Cat.NAMES[index]
		elif world and not is_instance_valid(encounters):
			hint.text = tr("Return to Verdance and look along the Garden Row road.")
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = Color("03070d")
		for part in sample.rig.find_children("*","MeshInstance3D",true,false):
			part.material_override = ink

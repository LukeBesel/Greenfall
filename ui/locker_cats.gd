extends VBoxContainer
## Browse without changing the walking companion. Only the action button equips.
const Cat := preload("res://fauna/trail_cat.gd")
var view := ModelPreview.new(Vector2i(248,190))
var sample := Cat.new()
var hats := OptionButton.new()
var hint := Label.new()
var title := Label.new()
var count := Label.new()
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
	view.frame(2.65,0.49)
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	HoloFrame.instrument(stage)
	add_child(stage)
	stage.add_child(view)
	sample.preview = true
	sample.rotation.y = PI - 0.22
	sample.scale = Vector3.ONE*1.85
	sample.position = Vector3(0.05,0,-0.045)
	view.set_model(sample)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	add_child(row)
	HoloFrame.cycle_arrows(view,page)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(names)
	names.add_child(title)
	names.add_child(count)
	for line in [title,count,hint]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_theme_color_override("font_color",Color.WHITE if line == title else HoloFrame.EDGE)
		line.add_theme_font_size_override("font_size",24 if line == title else (18 if line == hint else 15))
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(hint)
	var tools := HBoxContainer.new()
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	tools.add_theme_constant_override("separation",12)
	add_child(tools)
	action = HoloFrame.nav_button("",equip,true)
	HoloFrame.compact(action)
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
	var orbit := world.get("orbit") as SliceOrbit if world else null
	if orbit:
		encounters = orbit.get_node_or_null("PetFriends") as Encounters
	route = HoloFrame.nav_button("",_track,true)
	HoloFrame.compact(route)
	tools.add_child(route)
	hats.item_selected.connect(func(i: int) -> void:
		if index == Cat.chosen():
			Cat.dress(hats.get_item_metadata(i))
			_update())
	_update()

var turn: Tween

func page(step: int) -> void:
	index = wrapi(index+step,0,Cat.NAMES.size())
	_update()
	if turn and turn.is_valid():
		turn.kill()
	sample.rotation.y = PI - 0.22
	if not Settings.reduced_motion:
		sample.rotation.y += step * 0.44
		turn = create_tween()
		turn.tween_property(sample,"rotation:y",PI - 0.22,0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _track() -> void:
	if is_instance_valid(encounters):
		encounters.toggle_route(index)
		_update()

func equip() -> void:
	if Cat.owned(index):
		Cat.select(-1 if index == Cat.chosen() else index)
		_update()

func _update() -> void:
	var known := Cat.owned(index)
	var walking := index == Cat.chosen()
	sample.trial = index
	sample.refresh()
	title.text = "%s   ·   %s" % [Cat.NAMES[index],tr(Cat.COATS[index])]
	count.text = "%02d   /   %02d" % [index+1,Cat.NAMES.size()]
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
	action.set_meta("selected",walking)
	action.queue_redraw()
	hats.visible = walking
	route.set_meta("selected",Waypoint.personal_pet() == Cat.NAMES[index])
	route.queue_redraw()
	action.text = tr("Walking together") if walking else (tr("Walk together") if known else tr("Not yet friends"))
	hint.text = Designs.companion_text(index)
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

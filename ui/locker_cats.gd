extends VBoxContainer

const Cat := preload("res://fauna/trail_cat.gd")
var view := ModelPreview.new(Vector2i(260, 208))
var sample := Cat.new()
var cats := OptionButton.new()
var hats := OptionButton.new()
var hint := Label.new()

func _ready() -> void:
	view.spin = 0
	view.pet_stage()
	view.frame(2.52, 0.45)
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(view)
	sample.preview = true
	sample.rotation.y = PI - 0.18
	sample.scale = Vector3.ONE * 1.85
	sample.position = Vector3(0.05, 0, -0.045)
	view.set_model(sample)
	for title: String in ["Walking buddy", "Shared hats"]:
		var row := HBoxContainer.new()
		add_child(row)
		var caption := Label.new()
		caption.text = tr(title)
		caption.custom_minimum_size.x = 160
		row.add_child(caption)
		var menu := cats if title == "Walking buddy" else hats
		menu.add_theme_font_size_override("font_size", 20)
		caption.add_theme_font_size_override("font_size", 19)
		menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		menu.custom_minimum_size.y = 42
		row.add_child(menu)
	cats.add_item(tr("Walk alone"))
	for i in Cat.NAMES.size():
		cats.add_item("%s   ·   %s" % [Cat.NAMES[i], tr(Cat.COATS[i])])
	cats.select(Cat.chosen() + 1)
	hats.add_item(tr("No hat"))
	hats.set_item_metadata(0, "")
	for item: Dictionary in Glim.hats():
		if Glim.hat_owned(item.id):
			hats.add_item(tr(item.name))
			hats.set_item_metadata(hats.item_count - 1, item.id)
	cats.item_selected.connect(func(i: int) -> void:
		Cat.select(i - 1)
		_update())
	hats.item_selected.connect(func(i: int) -> void:
		Cat.dress(hats.get_item_metadata(i))
		_update())
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.modulate = Color("8ef5ea")
	add_child(hint)
	_update()

func _update() -> void:
	var solo := Cat.chosen() < 0
	sample.refresh()
	view.visible = not solo
	hats.disabled = solo or hats.item_count == 1
	hats.select(0)
	for i in range(1, hats.item_count):
		if hats.get_item_metadata(i) == Cat.current_hat():
			hats.select(i)
	hint.text = tr("Choose a cat to follow Lumi. Come back here to walk alone.") if solo else tr("Find hats while cleaning. Your cat and Juno can wear the same one.")

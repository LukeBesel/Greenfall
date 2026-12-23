extends Node
## Takes the picture the title opens on at a first launch (ui/title_picture.png): the title's stage in its first
## moment, without the menu. Again whenever that stage, its camera or its light changes:
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver vulkan --resolution 1920x1080 \
##       res://tools/first_start/title_picture.tscn -- --menu --menu-nosave --title-hold --no-preheat --quality=2

const TITLE := preload("res://scenes/main_menu.tscn")
const PICTURES: int = 12  # the effects settle


func _ready() -> void:
	var title: Node = TITLE.instantiate()
	get_viewport().disable_3d = true  # not drawn while it is built
	add_child(title)
	while title.get("building"):
		await get_tree().process_frame
	for layer: Node in title.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = false
	get_viewport().disable_3d = false
	for i: int in PICTURES:
		await get_tree().process_frame
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)  # tests/test_texture_formats.gd: the renderer has no RGB8
	print("[title-picture] ", img.get_size(), " ", error_string(img.save_png("res://ui/title_picture.png")))
	get_tree().quit()

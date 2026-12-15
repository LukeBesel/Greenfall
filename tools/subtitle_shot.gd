extends Node
## Dev: one subtitle line over a bright sky-and-snow backdrop, saved as a PNG (GF-152 readability).
## godot --path . res://tools/subtitle_shot.tscn -- --out=PNG [--film] [--ui-scale=1.5] [--backing=0..2] [--sub-size=0..3]

func _ready() -> void:
	var out: String = DevHooks.get_s("out", "user://sub.png")
	if DevHooks.has("ui-scale"):
		Settings.ui_scale = DevHooks.get_f("ui-scale", 1.0)
		Settings.apply_ui_scale()
	if DevHooks.has("backing"):
		Settings.subtitle_backing = int(DevHooks.get_f("backing", 1.0))
	if DevHooks.has("sub-size"):
		Settings.subtitle_size = int(DevHooks.get_f("sub-size", 1.0))
	var bg_layer := CanvasLayer.new()
	bg_layer.layer = -1
	add_child(bg_layer)
	var bg := TextureRect.new()
	var g := GradientTexture2D.new()
	g.fill_from = Vector2(0, 0)
	g.fill_to = Vector2(0, 1)
	var grad := Gradient.new()
	grad.set_color(0, Color("bfdcff"))  # bright noon sky
	grad.set_color(1, Color("fbfcfd"))  # sunlit snow
	grad.add_point(0.62, Color("eef5ff"))
	g.gradient = grad
	bg.texture = g
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg_layer.add_child(bg)
	var world := Node.new()
	world.name = "FakeWorld"
	add_child(world)
	if DevHooks.has("film"):
		Subtitles.force_low(true)
	var subs := Subtitles.new()
	subs.world = world
	world.add_child(subs)
	await get_tree().process_frame
	var text: String = DevHooks.get_s("text", "That junk has parts for a signal tower. I'll guide you [glitch]ho—[/glitch]")
	subs.queue_line(text, "wren")
	await get_tree().create_timer(DevHooks.get_f("wait", 1.4)).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out)
	print("[subshot] saved ", out, " ", get_viewport().get_visible_rect().size)
	get_tree().quit()

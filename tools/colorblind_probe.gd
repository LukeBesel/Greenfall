extends Node
## [a11y] Dev: checks the colour-blind shader (ui/colorblind_remap.gdshader) against its GDScript
## twin (ColorblindPalette.remap), which is what tests/test_colorblind.gd measures. Renders swatches
## of the HUD's colours through the material in every mode, reads the pixels back and prints the
## largest difference; exit 1 past 3/255. Needs a renderer:
##   xvfb-run -a godot --path . --rendering-driver opengl3 res://tools/colorblind_probe.tscn
## Add `-- --cb-probe-shot=/abs/file.png` to save the swatch sheet (normal row, then one row per mode).

const SW: int = 24
const COLS: Array[Color] = [
	Color(1.0, 0.7, 0.26), Color(1.0, 0.62, 0.25), Color(1.0, 0.82, 0.45), Color(1.0, 0.5, 0.15),
	Color(1.0, 0.45, 0.35), Color(1.0, 0.55, 0.4), Color(0.95, 0.4, 0.35), Color(0.8, 0.15, 0.14),
	Color(0.62, 0.86, 0.66), Color(0.45, 1.0, 0.6), Color(0.5, 0.95, 0.75), Color(0.3, 0.8, 0.45),
	Color(0.55, 0.9, 1.0), Color(0.45, 0.85, 1.0), Color(0.9, 0.9, 0.87), Color(0.58, 0.6, 0.6),
	Color(0.74, 0.48, 1.0), Color(1.0, 0.5, 0.85), Color(0.3, 0.3, 0.3), Color(0.55, 0.3, 0.2),
]
const MODES: Array[int] = [1, 2, 3]


func _ready() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED  # pixels 1:1
	get_window().content_scale_factor = 1.0
	var layer := CanvasLayer.new()
	add_child(layer)
	for row: int in MODES.size() + 1:
		for i: int in COLS.size():
			var r := ColorRect.new()
			r.color = COLS[i]
			r.position = Vector2(i * SW, row * SW)
			r.size = Vector2(SW, SW)
			if row > 0:
				var m := ShaderMaterial.new()
				m.shader = load(ColorblindPalette.SHADER_PATH)
				var src: ShaderMaterial = ColorblindPalette.material(MODES[row - 1])
				for u: Dictionary in RenderingServer.get_shader_parameter_list(m.shader.get_rid()):
					m.set_shader_parameter(u["name"], src.get_shader_parameter(u["name"]))
				r.material = m
			layer.add_child(r)
	for k: int in 6:
		await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var worst: float = 0.0
	var where: String = ""
	for row: int in range(1, MODES.size() + 1):
		for i: int in COLS.size():
			var got: Color = img.get_pixel(i * SW + SW / 2, row * SW + SW / 2)
			var want: Color = ColorblindPalette.remap(COLS[i], MODES[row - 1])
			var d: float = maxf(absf(got.r - want.r), maxf(absf(got.g - want.g), absf(got.b - want.b)))
			if d > worst:
				worst = d
				where = "mode %d %s: shader %s, gdscript %s" % [MODES[row - 1], COLS[i].to_html(false), got.to_html(false), want.to_html(false)]
	print("[cb-probe] largest difference %.1f/255 (%s)" % [worst * 255.0, where])
	var shot: String = DevHooks.get_s("cb-probe-shot", "")
	if shot != "":
		img.save_png(shot)
	get_tree().quit(1 if worst * 255.0 > 3.0 else 0)

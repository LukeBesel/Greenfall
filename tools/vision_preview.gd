extends Control
## [visions] The visions of the old TVs alone, no planet (story/vision_scenes.gd): stills or a clip.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 640x360 \
##     res://tools/vision_preview.tscn -- --scenes=sea,ferns --at=2,7,12,18 --out=/abs/prefix
## Writes PREFIX_<scene>.jpg, the asked seconds side by side, two to a row, and prints what each set
## costs to build and to draw. --beds also writes its sounds. --raw leaves the old set's glass off. --film plays one scene from
## tune-in to static in its own time instead: with --fixed-fps 15 --write-movie DIR/f.png it is a clip.

var _pic: SubViewport
var _glass: ShaderMaterial
var _stage: VisionScenes.Stage
var _t: float = -1.0
var _length: float = 20.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_length = float(VisionTvs.cfg().get("length_s", 20.0))
	_pic = SubViewport.new()
	_pic.size = get_window().size
	_pic.own_world_3d = true
	_pic.positional_shadow_atlas_size = 0
	_pic.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_pic)
	var r: Control
	if DevHooks.has("raw"):
		var t := TextureRect.new()
		t.texture = _pic.get_texture()
		r = t
	else:
		_glass = ShaderMaterial.new()
		_glass.shader = load("res://art/shaders/vision_crt.gdshader") as Shader
		_glass.set_shader_parameter("pic", _pic.get_texture())
		_glass.set_shader_parameter("snow", 0.0)
		var c := ColorRect.new()
		c.material = _glass
		r = c
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(r)
	var kinds: PackedStringArray = DevHooks.get_s("scenes", "sea").split(",", false)
	if DevHooks.has("film"):
		_build(kinds[0])
		_t = 0.0
		return
	for kind: String in kinds:
		await _sheet(kind)
	get_tree().quit()


func _build(kind: String) -> void:
	if _stage:
		_stage.free()
	for p: String in VisionScenes.files(kind):
		if not ResourceLoader.exists(p):
			push_error("[vision-preview] %s: no file %s" % [kind, p])
	_stage = VisionScenes.make(kind)
	_stage.length_s = _length
	_stage.calm = DevHooks.has("calm")
	_pic.add_child(_stage)
	_stage.cam.current = true
	var slow := 0.0
	var all := 0.0
	for c: Callable in _stage.steps():
		var t0: int = Time.get_ticks_usec()
		c.call()
		var ms: float = (Time.get_ticks_usec() - t0) / 1000.0
		slow = maxf(slow, ms)
		all += ms
	print("[vision-preview] %s: built in %.0f ms, longest step %.0f ms" % [kind, all, slow])


func _sheet(kind: String) -> void:
	_build(kind)
	var at: PackedFloat64Array = DevHooks.get_s("at", "2,7,12,18").split_floats(",")
	var shots: Array[Image] = []
	for t: float in at:
		_stage.tick(t)
		for k: int in 3:
			await RenderingServer.frame_post_draw
		var im: Image = get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		shots.append(im)
	print("[vision-preview] %s: %d draws, %d triangles" % [kind, _pic.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		_pic.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])
	var one: Vector2i = shots[0].get_size()
	var cols: int = mini(shots.size(), 2)
	var sheet := Image.create(one.x * cols, one.y * ceili(shots.size() / float(cols)), false, Image.FORMAT_RGB8)
	for i: int in shots.size():
		sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, one), Vector2i(i % cols, floori(i / float(cols))) * one)
	var path: String = "%s_%s.jpg" % [DevHooks.get_s("out", "user://vision"), kind]
	sheet.save_jpg(path, 0.9)
	print("[vision-preview] %s" % path)
	if DevHooks.has("beds"):
		_beds(kind)


## --beds: the scene's sounds as .wav files beside the picture, with how loud each really plays.
func _beds(kind: String) -> void:
	StorySfx.prewarm_vision(kind)
	StorySfx.finish_pending()
	for b: Array in StorySfx.vision_beds(kind):
		var st: AudioStreamWAV = StorySfx.vision_bed(str(b[0]))
		var top := 0.0
		var sum := 0.0
		var n: int = floori(st.data.size() / 2.0)
		for i: int in n:
			var v: float = st.data.decode_s16(i * 2) / 32768.0
			top = maxf(top, absf(v))
			sum += v * v
		var gain: float = db_to_linear(float(b[1]))
		print("[vision-preview] %s: %.1f s, peak %.3f, loudness %.4f as played (%s dB)" % [b[0], st.get_length(), top * gain, sqrt(sum / maxf(n, 1)) * gain, b[1]])
		st.save_to_wav("%s_%s.wav" % [DevHooks.get_s("out", "user://vision"), b[0]])


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	var fade: float = float(VisionTvs.cfg().get("fade_s", 1.4))
	var tune: float = 0.8
	var t: float = _t - tune
	_stage.tick(clampf(t, 0.0, _length))
	if _glass:
		_glass.set_shader_parameter("snow", smoothstep(0.0, 1.0, clampf(maxf(1.0 - t / fade, (t - _length + fade) / fade), 0.0, 1.0)))
	if t > _length + 0.5:
		get_tree().quit()

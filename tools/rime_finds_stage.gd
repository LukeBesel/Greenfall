extends Node3D
## Dev: pictures of Rime's twenty finds (planet/planets/rime/find_props.gd) on snow in daylight, no globe:
## every one from the play camera's distance, every one close up from the front and from behind, and all of
## them in one picture with Lumi beside them.
##   godot --path . --rendering-driver opengl3 --resolution 1280x720 res://tools/rime_finds_stage.tscn -- \
##       --fresh --quality=2 --out=/abs/prefix [--only=ukulele,sawn_cake] [--night]
## Writes PREFIX_play.png, PREFIX_close.png, PREFIX_back.png, PREFIX_lumi.png. Prints corners and surfaces.

const Props := preload("res://planet/planets/rime/find_props.gd")
const Ice := preload("res://planet/planets/rime/tales/ice.gd")
const SCALE: float = 1.35  # story/treasures.gd WORLD_SCALE
const CELL := Vector2i(400, 330)

var _cam: Camera3D


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	PlanetCfg.current = "rime"
	_light(DevHooks.has("night"))
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(120, 120)
	ground.mesh = plane
	var snow: StandardMaterial3D = Ice.snow().duplicate()
	snow.uv1_scale = Vector3.ONE * 40.0
	ground.material_override = snow
	add_child(ground)
	_cam = Camera3D.new()
	_cam.fov = 58.0
	add_child(_cam)
	_cam.make_current()
	var out: String = DevHooks.get_s("out", "/tmp/finds")
	var only: PackedStringArray = DevHooks.get_s("only", "").split(",", false)
	var kinds: Array[String] = []
	for kind: String in Props.KINDS:
		if only.is_empty() or kind in only:
			kinds.append(kind)
			var m: ArrayMesh = Props.mesh(kind)
			var tris: int = 0
			for i: int in m.get_surface_count():
				tris += m.surface_get_array_len(i) / 3
			print("[finds] %s size %s tris %d surfaces %d" % [kind, m.get_aabb().size.snappedf(0.01), tris, m.get_surface_count()])
	var cols: int = mini(5, kinds.size())
	for view: Array in [["play", 5.2, 2.5, 24.0, 1], ["close", 1.25, 0.72, 24.0, 2], ["back", 1.25, 0.72, 204.0, 2]]:
		var sheet := Image.create(CELL.x * cols, CELL.y * ceili(kinds.size() / float(cols)), false, Image.FORMAT_RGB8)
		for i: int in kinds.size():
			var n: Node3D = Props.build(kinds[i])
			n.scale = Vector3.ONE * SCALE
			n.rotation_degrees.y = view[3]
			add_child(n)
			var mid: float = Props.height(kinds[i]) * SCALE * 0.5
			_cam.look_at_from_position(Vector3(0, view[2] + mid * 0.5, view[1]), Vector3(0, mid, 0))
			var img: Image = await _shot()
			var part := img.get_region(Rect2i((img.get_size() - CELL * int(view[4])) / 2, CELL * int(view[4])))
			part.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(part, Rect2i(Vector2i.ZERO, CELL), Vector2i(i % cols, i / cols) * CELL)
			n.free()
		sheet.save_png("%s_%s.png" % [out, view[0]])
	var lumi := PatchModel.new()
	add_child(lumi)
	lumi.position = Vector3(0, 0, 0.6)
	lumi.rotation.y = PI
	for i: int in kinds.size():
		var n: Node3D = Props.build(kinds[i])
		n.scale = Vector3.ONE * SCALE
		n.position = Vector3((i % 10 - 4.5) * 0.95, 0, -1.2 - (i / 10) * 1.5)
		n.rotation.y = (4.5 - i % 10) * -0.08
		add_child(n)
	_cam.look_at_from_position(Vector3(0, 3.0, 5.4), Vector3(0, 0.3, -1.6))
	(await _shot()).save_png("%s_lumi.png" % out)
	print("[finds] done")
	get_tree().quit()


func _shot() -> Image:
	for k: int in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img


## Rime's air as in tools/rime_tale_stage.gd.
func _light(night: bool) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://planet/planets/rime/rime_sky.gdshader")
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.6
	env.ambient_light_color = Color(0.4, 0.5, 0.74) if night else Color(0.55, 0.64, 0.8)
	env.ambient_light_energy = 1.0 if night else 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.95 if night else 0.85
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, 140.0, 0.0) if night else Vector3(-48.0, -32.0, 0.0)
	sun.light_color = RimeEnv.GIANTSHINE_COLOR if night else Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.05 if night else 1.7
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	Settings.apply_render_quality(env, get_viewport())
	Settings.apply_sun_quality(sun)
	sm.set_shader_parameter("day", 0.0 if night else 1.0)
	sm.set_shader_parameter("sun_a_dir", sun.global_basis.z)
	sm.set_shader_parameter("sun_b_dir", sun.global_basis.z.rotated(Vector3.RIGHT, 0.16))
	sm.set_shader_parameter("aurora", 0.55 if night else 0.0)

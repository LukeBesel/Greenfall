extends Node3D
## [rime-bases] Many pictures of Rime's base designs in one run (one render-lock hold instead of one
## per picture): each site of --sheet=id,id,... is built and photographed for each of --sheet-shots.
##   godot --path . --rendering-driver opengl3 --resolution 960x540 res://planet/planets/rime/site_sheet.tscn --
##     --sheet=hub_camp,hub_springs --sheet-out=/abs/dir --sheet-shots=air0,play1,night1,fut
##     --sheet-variant=0|1
## Shots: air<r> from above, play<r> from the yard toward the landmark at about the play camera's
## height, yard<r> the whole base from the way in, night<r> play at night, fut = stage 2 (play);
## <r> is 0 frozen or 1 restored. Files: <out>/<site>_<shot>.png. Quits when done.

var _env: Environment
var _sun: DirectionalLight3D
var _sky: ShaderMaterial
var _cam: Camera3D


func _ready() -> void:
	_env = Environment.new()
	_env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	_sky = ShaderMaterial.new()
	_sky.shader = preload("res://planet/planets/rime/rime_sky.gdshader")
	sky.sky_material = _sky
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.tonemap_white = 6.0
	_env.fog_enabled = true
	_env.fog_density = 0.0006
	_env.fog_aerial_perspective = 0.5
	_env.volumetric_fog_density = 0.0006
	_env.volumetric_fog_albedo = Color(0.85, 0.9, 0.96)
	_env.volumetric_fog_length = 120.0
	_env.volumetric_fog_sky_affect = 0.1
	_env.fog_sky_affect = 0.15
	_env.adjustment_enabled = true
	_env.glow_enabled = true
	_env.glow_hdr_threshold = 1.2
	_env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = _env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 140.0
	add_child(_sun)
	Settings.apply_render_quality(_env, get_viewport())
	Settings.apply_sun_quality(_sun)
	_cam = Camera3D.new()
	_cam.far = 3000.0
	_cam.fov = 55.0
	add_child(_cam)
	_cam.current = true
	_run.call_deferred()


func _time(night: bool, restore: float) -> void:
	if night:
		var config: Dictionary = PlanetEnvs.entry("rime")
		var nt: Dictionary = config.get("night", {})
		_sun.rotation_degrees = Vector3(-38.0, 140.0, 0.0)
		_sun.light_color = RimeEnv.GIANTSHINE_COLOR
		_sun.light_energy = float(nt.get("giantshine", 1.05))
		_env.ambient_light_color = RimeEnv.night_ambient(config)
		_env.ambient_light_sky_contribution = float(config.get("ambient", {}).get("sky_contribution", 0.4))
		_env.ambient_light_energy = float(nt.get("ambient", 1.0))
		_env.tonemap_exposure = float(nt.get("exposure", 1.95))
		_env.adjustment_contrast = 1.08
		_env.adjustment_saturation = lerpf(1.02, 1.14, restore)
		_env.glow_intensity = 0.7
		_env.fog_light_color = Color(0.1, 0.14, 0.24)
	else:
		_sun.rotation_degrees = Vector3(-56.0, -12.0, 0.0)
		_sun.light_color = Color(1.0, 0.95, 0.86)
		_sun.light_energy = 2.8
		_env.ambient_light_color = Color(0.55, 0.64, 0.8)
		_env.ambient_light_sky_contribution = 0.6
		_env.ambient_light_energy = 0.55
		_env.tonemap_exposure = 0.85
		_env.adjustment_contrast = 1.15
		_env.adjustment_saturation = 1.15
		_env.glow_intensity = 0.4
		_env.fog_light_color = Color(0.72, 0.82, 0.96)
	var solar := Vector3(0.1, -0.8, 0.3).normalized() if night else _sun.global_basis.z
	_sky.set_shader_parameter("day", 0.0 if night else smoothstep(0.0, 0.32, solar.y))
	_sky.set_shader_parameter("sun_a_dir", solar)
	_sky.set_shader_parameter("sun_b_dir", solar.rotated(Vector3.RIGHT, 0.16))
	_sky.set_shader_parameter("aurora", 0.55 if night else 0.0)
	_sky.set_shader_parameter("haze", 1.0 - restore)


func _look(dist: float, pitch_deg: float, yaw_deg: float, target: Vector3) -> void:
	var p: float = deg_to_rad(pitch_deg)
	var y: float = deg_to_rad(yaw_deg)
	_cam.position = target + Vector3(sin(y) * cos(p), sin(p), cos(y) * cos(p)) * dist
	_cam.look_at(target, Vector3.UP)


func _run() -> void:
	var out: String = DevHooks.get_s("sheet-out", "/tmp")
	var variant: int = int(DevHooks.get_f("sheet-variant", 0.0))
	var shots: PackedStringArray = DevHooks.get_s("sheet-shots", "air0,play1").split(",")
	for id: String in DevHooks.get_s("sheet", "hub_camp").split(","):
		for shot: String in shots:
			var fut: bool = shot == "fut"
			var restored: bool = fut or shot.ends_with("1")
			var night: bool = shot.begins_with("night")
			var kind: String = shot.rstrip("01")
			_time(night, 1.0 if restored else 0.0)
			var site: RimeHubSite = RimeHubSite.place(id, self, 2 if fut else (1 if restored else 0), 1.0 if restored else 0.0, {"hub": {"variant": variant}})
			site.set_night(1.0 if night else 0.0)
			var lm: Dictionary = site.landmark_info()
			var top: Vector3 = lm.get("top", Vector3(0, 10, -20))
			match kind:
				"air":
					_look(82.0, 44.0, 25.0 if not restored else 205.0, Vector3(0, 2, 0))
				"yard":
					_look(58.0, 24.0, 18.0, Vector3(0, 4, -6))
				"close":
					_look(maxf(top.y * 1.9, 20.0), 14.0, rad_to_deg(atan2(-top.x, -top.z)) + 20.0, Vector3(top.x, top.y * 0.45, top.z))
				_:
					_look(34.0, 20.0, rad_to_deg(atan2(-top.x, -top.z)), Vector3(top.x * 0.55, 4.0, top.z * 0.55))
			for k: int in (40 if restored else 6):
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img: Image = get_viewport().get_texture().get_image()
			img.save_png("%s/%s_%s.png" % [out, id, shot])
			print("[site-sheet] %s %s" % [id, shot])
			site.queue_free()
			await get_tree().process_frame
	get_tree().quit()

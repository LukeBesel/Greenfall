extends Node3D
## Dev tool (issue 98 V07; the pattern of tools/claude/v06_preview.gd): Lake Light's site alone, no
## globe, a flat lake plane at the water line, for quick look-dev. Builds the base broken, wakes it
## live (the real set_level path) and saves a frame at each requested time. Not the play camera.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 960x540 \
##     --fixed-fps 10 res://tools/claude/v07_preview.tscn -- --out=/abs/prefix [--times=0,3,6,9] \
##     [--cam=a,b,h] [--look=a,b,h] [--level=2] [--night] [--then=5]
## Camera and aim in the jetty's frame: a metres out along the jetty, b to its side, h up.
## --then=L: after the last time, sets level L and saves PREFIX_L<L>.png.

var _out: String = "/tmp/v07p"
var _times: Array[float] = []
var _c: BaseCharacter
var _vs: VerdanceSite
var _t: float = -1.0
var _cam: Camera3D


func _ready() -> void:
	_out = DevHooks.get_s("out", _out)
	for s: String in DevHooks.get_s("times", "0,3,6,9").split(",", false):
		_times.append(float(s))
	var night: bool = DevHooks.has("night")
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.36, 0.5, 0.7) if not night else Color(0.03, 0.04, 0.09)
	sm.sky_horizon_color = Color(0.86, 0.74, 0.6) if not night else Color(0.08, 0.09, 0.15)
	sm.ground_horizon_color = Color(0.5, 0.42, 0.36)
	sm.ground_bottom_color = Color(0.2, 0.18, 0.16)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8 if not night else 0.25
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -40, 0) if not night else Vector3(-50, 120, 0)
	sun.light_energy = 1.8 if not night else 0.12
	sun.light_color = Color(1.0, 0.86, 0.7) if not night else Color(0.6, 0.7, 1.0)
	sun.shadow_enabled = true
	add_child(sun)
	var root := Node3D.new()
	add_child(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "prefab": "ruin_block", "hub_index": 6, "seed": 4471}, 1, 0.0)
	if not p.is_built:
		await p.rebuilt
	_vs = p.content.get_child(0) as VerdanceSite
	_c = _vs.character if _vs else null
	if _c == null:
		push_error("[v07-preview] no character layer")
		get_tree().quit(1)
		return
	var water := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	water.mesh = pm
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.12, 0.22, 0.28)
	wm.roughness = 0.15
	water.material_override = wm
	water.position = _c.global_transform * Vector3(0, -0.25, 0)
	add_child(water)
	var b: Object = _c._builder
	var base: Vector3 = b.get("jetty_base")
	var out: Vector3 = b.get("jetty_dir")
	var side := Vector3(-out.z, 0, out.x)
	var cv: Array = Array(DevHooks.get_s("cam", "-6,10,7").split(",")).map(func(x: String) -> float: return float(x))
	var lv: Array = Array(DevHooks.get_s("look", "10,0,0").split(",")).map(func(x: String) -> float: return float(x))
	_cam = Camera3D.new()
	_cam.fov = 70.0
	add_child(_cam)
	_cam.position = _c.global_transform * (base + out * float(cv[0]) + side * float(cv[1]) + Vector3(0, float(cv[2]), 0))
	_cam.look_at(_c.global_transform * (base + out * float(lv[0]) + side * float(lv[1]) + Vector3(0, float(lv[2]), 0)))
	for k: int in 30:
		await get_tree().process_frame
	if not DevHooks.has("no-wake"):
		_vs.set_level(int(DevHooks.get_f("level", 2.0)))
	_t = 0.0


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	if not _times.is_empty() and _t >= _times[0] - 0.001:
		var at: float = _times.pop_front()
		_t = at + 0.0005
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_t%04.1f.png" % [_out, at])
		print("[v07-preview] %s_t%04.1f.png" % [_out, at])
		if _times.is_empty():
			_t = -1.0
			if DevHooks.has("then"):
				_vs.set_level(int(DevHooks.get_f("then", 5.0)))
				for k: int in 5:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s_L%d.png" % [_out, int(DevHooks.get_f("then", 5.0))])
			get_tree().quit()

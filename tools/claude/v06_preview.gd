extends Node3D
## Dev tool (issue 98 V06, copied from art/base-restarts' tools/base_restart_preview.gd): Crane Court's
## repaired bay on its own site, no globe, for quick look-dev. Builds the base broken, wakes it live (the
## real set_level path), and saves a frame at each requested time of the move. Not the play camera:
## the evidence frames come from the game itself (tools/base_restart_shots.gd).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --resolution 1280x720 \
##     --fixed-fps 10 res://tools/claude/v06_preview.tscn -- --hub=1 --out=/abs/prefix [--times=0,4,8,13] \
##     [--cam=dx,dy,dz] [--look=dx,dy,dz]   (camera and aim, metres from the restart's focus point)
## Writes PREFIX_t<time>.png.

var _hub: int = 1
var _out: String = "/tmp/base_restart"
var _times: Array[float] = []
var _c: BaseCharacter
var _t: float = -1.0
var _cam: Camera3D


func _ready() -> void:
	_hub = int(DevHooks.get_f("hub", 1.0))
	_out = DevHooks.get_s("out", _out)
	for s: String in DevHooks.get_s("times", "0,3,6,9,13").split(",", false):
		_times.append(float(s))
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.36, 0.5, 0.7)
	sm.sky_horizon_color = Color(0.86, 0.74, 0.6)
	sm.ground_horizon_color = Color(0.5, 0.42, 0.36)
	sm.ground_bottom_color = Color(0.2, 0.18, 0.16)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-32, -40, 0)
	sun.light_energy = 1.8
	sun.light_color = Color(1.0, 0.86, 0.7)
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	ground.position.y = -0.02
	ground.material_override = AssetLib.pbr_material("dirty_concrete", 0.25, Color(0.6, 0.56, 0.5), true)
	add_child(ground)
	var root := Node3D.new()
	add_child(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "prefab": "ruin_block", "hub_index": _hub, "seed": 4471}, 1, 0.0)
	if not p.is_built:
		await p.rebuilt
	var vs: VerdanceSite = p.content.get_child(0) as VerdanceSite
	_c = vs.character if vs else null
	if _c == null:
		push_error("[restart-preview] hub %d has no character layer" % _hub)
		get_tree().quit(1)
		return
	var b0: Variant = _c._builder
	var pmp: Variant = b0.get("pump") if b0 else null
	while pmp is Node and not bool((pmp as Node).get("attached")):  # the pump waits for its landmark
		await get_tree().process_frame
	_cam = Camera3D.new()
	_cam.fov = 70.0
	add_child(_cam)
	var focus: Vector3 = _focus()
	var cv: Array = Array(DevHooks.get_s("cam", "-14,6,16").split(",")).map(func(x: String) -> float: return float(x))
	var lv: Array = Array(DevHooks.get_s("look", "0,4,0").split(",")).map(func(x: String) -> float: return float(x))
	_cam.position = focus + Vector3(cv[0], cv[1], cv[2])
	_cam.look_at(focus + Vector3(lv[0], lv[1], lv[2]))
	print("[restart-preview] hub %d focus %s camera %s" % [_hub, focus, _cam.position])
	for k: int in 30:
		await get_tree().process_frame
	if not DevHooks.has("no-wake"):
		vs.set_level(int(DevHooks.get_f("level", 2.0)))  # the live wake (also wakes the landmark)
	_t = 0.0


func _focus() -> Vector3:
	if DevHooks.has("focus"):  # --focus=x,y,z: site metres
		var fv: PackedStringArray = DevHooks.get_s("focus", "0,0,0").split(",")
		return _c.global_transform * Vector3(float(fv[0]), float(fv[1]), float(fv[2]))
	var b: Variant = _c._builder
	var n: Variant = b.get("section") if b else null
	if n == null and b:
		n = b.get("pump")
	if n is Node3D and (n as Node3D).is_inside_tree():
		var f: Variant = (n as Node3D).call("focus_point") if (n as Node3D).has_method("focus_point") else (n as Node3D).global_position
		return f
	for lm: Node in _c.site.find_children("*", "HubLandmarkNode", true, false):
		return (lm as Node3D).global_position
	return _c.global_position


func _process(delta: float) -> void:
	if _t < 0.0:
		return
	_t += delta
	if not _times.is_empty() and _t >= _times[0] - 0.001:
		var at: float = _times.pop_front()
		await RenderingServer.frame_post_draw
		var img: Image = get_viewport().get_texture().get_image()
		var path: String = "%s_t%04.1f.png" % [_out, at]
		img.save_png(path)
		print("[restart-preview] %s" % path)
		if _times.is_empty():
			get_tree().quit()

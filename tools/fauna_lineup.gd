extends Node3D
## [fauna2] Close-up renders of the procedural animals (fauna/fauna_models.gd) on their own, with
## the real fauna shader, for model work without loading a district:
##   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 640x480 res://tools/fauna_lineup.tscn -- \
##     --models=deer,seal,pigeon_fly --out=screenshots/lineup [--yaw=0.7] [--phase=1.2] [--coat=0]
## Writes <out>_<model>.png per model (3/4 front view, framed on the mesh bounds).
## [wildlife] More views and poses:
##   --views=q,side,top,low,front,back,play   one image per model and view: <out>_<model>_<view>.png
##                                            (play: as the game's camera, planet/sphere/sphere_cam.gd: FOV 70,
##                                            ~18 deg down, --play-dist m away, default 10)
##   --group=rabbit,mossback,skipper[;seal,longback]   models side by side for scale: <out>_group<N>_<view>.png
##   --sea=longback:0,driftbell:-0.35          these sit at that height in a water plane at y = 0
##   --gait=G --head-pitch=P --tail=T          rig pose (phase with --phase; defaults: flying 1.2 / 0.9)
##   --light=golden [--sun-yaw=Y]              a warm low sun (golden hour, as the style boards), a warm
##                                            sky, damp dark earth and a darker sea; the default is a
##                                            neutral midday light for checking colours

var _jobs: Array = []  # [file name, ids, view]
var _i: int = -1
var _wait: int = 0
var _out: String
var _cam: Camera3D
var _cur: Array[Node3D] = []
var _ground: MeshInstance3D
var _water: MeshInstance3D
var _floor: MeshInstance3D
var _sea: Dictionary = {}  # model id -> height in the water


func _ready() -> void:
	_out = DevHooks.get_s("out", "screenshots/lineup")
	var groups: PackedStringArray = DevHooks.get_s("group", "").split(";", false)
	var ids: PackedStringArray = DevHooks.get_s("models", "" if not groups.is_empty() else "cat,deer,deer_stag,seal,fox,rabbit,duck,pigeon,pigeon_fly,sparrow,songbird").split(",", false)
	var views: PackedStringArray = DevHooks.get_s("views", "").split(",", false)
	if views.is_empty():
		views = PackedStringArray([""])
	for kv: String in DevHooks.get_s("sea", "").split(",", false):
		_sea[kv.get_slice(":", 0)] = float(kv.get_slice(":", 1)) if ":" in kv else 0.0
	for id: String in ids:
		for v: String in views:
			_jobs.append([id + ("_" + v if v != "" else ""), PackedStringArray([id]), v])
	for g: int in groups.size():
		for v: String in views:
			_jobs.append(["group%d%s" % [g, "_" + v if v != "" else ""], groups[g].split(",", false), v])
	var golden: bool = DevHooks.get_s("light", "") == "golden"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.45, 0.6, 0.8) if not golden else Color(0.3, 0.4, 0.58)
	sm.sky_horizon_color = Color(0.82, 0.8, 0.74) if not golden else Color(0.98, 0.74, 0.52)
	sm.ground_horizon_color = Color(0.7, 0.62, 0.52) if not golden else Color(0.4, 0.36, 0.33)
	sm.ground_bottom_color = Color(0.45, 0.38, 0.3) if not golden else Color(0.2, 0.19, 0.18)
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9 if not golden else 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	if golden:  # a soft haze toward the low sun
		env.glow_enabled = true
		env.glow_intensity = 0.35
		env.glow_bloom = 0.04
		env.fog_enabled = true
		env.fog_light_color = Color(0.62, 0.56, 0.52)
		env.fog_density = 0.0015
		env.fog_sun_scatter = 0.12
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38 if not golden else -17, DevHooks.get_f("sun-yaw", 150.0), 0)
	sun.light_energy = 2.2 if not golden else 2.5
	sun.light_color = Color(1.0, 0.9, 0.78) if not golden else Color(1.0, 0.77, 0.52)
	sun.shadow_enabled = true
	add_child(sun)
	_ground = _plane(Vector2(40, 40), Color(0.5, 0.47, 0.4) if not golden else Color(0.27, 0.25, 0.22), 0.0)
	if golden:  # damp earth: a little sheen
		(_ground.mesh.surface_get_material(0) as StandardMaterial3D).roughness = 0.62
	# [wildlife] Sea models: a dark green-grey sea surface over a sand floor.
	_water = _plane(Vector2(80, 80), Color(0.14, 0.24, 0.25, 0.86) if not golden else Color(0.1, 0.17, 0.18, 0.84), 0.0)
	var wm := _water.mesh.surface_get_material(0) as StandardMaterial3D
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.roughness = 0.08
	wm.metallic_specular = 0.6
	_floor = _plane(Vector2(80, 80), Color(0.42, 0.39, 0.32) if not golden else Color(0.3, 0.27, 0.2), -3.5)
	_cam = Camera3D.new()
	_cam.fov = 35.0
	_cam.near = 0.01
	add_child(_cam)
	_cam.current = true


func _plane(size: Vector2, col: Color, y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	var gm := StandardMaterial3D.new()
	gm.albedo_color = col
	gm.roughness = 0.95
	pm.material = gm
	mi.mesh = pm
	mi.position.y = y
	add_child(mi)
	return mi


func _process(_delta: float) -> void:
	if _wait > 0:
		_wait -= 1
		if _wait == 0:
			if DisplayServer.get_name() == "headless":  # nothing is drawn: the run only builds the models
				print("[lineup] built ", _jobs[_i][0], " (headless, no image)")
				return
			var img: Image = get_viewport().get_texture().get_image()
			img.save_png("%s_%s.png" % [_out, _jobs[_i][0]])
			print("[lineup] saved ", _jobs[_i][0])
		return
	_i += 1
	if _i >= _jobs.size():
		get_tree().quit()
		return
	for n: Node3D in _cur:
		n.queue_free()
	_cur.clear()
	var job: Array = _jobs[_i]
	var ids: PackedStringArray = job[1]
	var view: String = job[2]
	var id0: String = ids[0]
	if id0.begins_with("rig:"):
		# rig:MODEL:ACTION:COAT  (skinned model, e.g. rig:cat:Sit:0)
		var bits: PackedStringArray = id0.split(":")
		var r: FaunaRig = FaunaRig.make(bits[1])
		add_child(r)
		r.set_coat(FaunaRig.CAT_COATS[int(bits[3]) % FaunaRig.CAT_COATS.size()] if bits.size() > 3 else {})
		r.set_eyes_closed(1.0 if bits[2] == "Sleep" else 0.0)
		r.play(bits[2], 1.0, 0.0)
		r.advance(0.3)
		_cur.append(r)
		var rr: float = DevHooks.get_f("rr", 0.42)
		var rc := Vector3(0, DevHooks.get_f("rcy", 0.2), DevHooks.get_f("rcz", -0.05))
		var ry: float = DevHooks.get_f("yaw", 0.75)
		var rp: float = DevHooks.get_f("pitch", 0.22)
		var rdir := Vector3(sin(ry) * cos(rp), sin(rp), -cos(ry) * cos(rp))
		_cam.global_transform = Transform3D(Basis.looking_at(-rdir, Vector3.UP), rc + rdir * rr / tan(deg_to_rad(_cam.fov * 0.5)))
		_jobs[_i][0] = (job[0] as String).replace(":", "_")
		_wait = 6
		return
	# One instance per model, side by side along X (a group) with a gap of a third of the larger.
	var bounds := AABB()
	var x: float = 0.0
	var any_fly: bool = false
	var wet: bool = false
	for k: int in ids.size():
		var id: String = ids[k]
		var mesh: Mesh = FaunaModels.mesh(id)
		var bb: AABB = mesh.get_aabb()
		var flying: bool = id.ends_with("_fly")
		any_fly = any_fly or flying
		var y0: float = 0.6 if flying else 0.0
		if _sea.has(id):
			y0 = float(_sea[id])
			wet = true
		var at := Vector3(x - bb.position.x if k > 0 else 0.0, y0, 0)
		var mmi := _instance(id, mesh, at, flying)
		_cur.append(mmi)
		var wb := AABB(bb.position + at, bb.size)
		bounds = wb if k == 0 else bounds.merge(wb)
		x = wb.end.x + maxf(0.12, minf(bb.size.x, 1.5) * 0.35)
	_water.visible = wet
	_floor.visible = wet
	_ground.visible = not wet and view != "low"
	var r2: float = bounds.size.length() * 0.5
	var ctr: Vector3 = bounds.get_center()
	var yaw: float = DevHooks.get_f("yaw", 0.75)
	var pitch: float = DevHooks.get_f("pitch", 0.22 if not any_fly else 0.5)
	match view:
		"q": pitch = 0.5 if any_fly else 0.3
		"side": yaw = PI * 0.5; pitch = 0.04 if not wet else 0.12
		"top": yaw = 0.02; pitch = 1.45
		"low": yaw = 0.6; pitch = -0.6
		"front": yaw = 0.0; pitch = 0.15
		"back": yaw = PI + 0.5; pitch = 0.3
		"play": yaw = 0.55; pitch = 0.32
	var dist: float = r2 / tan(deg_to_rad(_cam.fov * 0.5)) * 1.05
	if ids.size() > 1:
		# A row: frame its width (and height) rather than its diagonal.
		dist = maxf(bounds.size.x * 0.55, bounds.size.y * 0.75) / tan(deg_to_rad(_cam.fov * 0.5)) * 1.15
	_cam.fov = 70.0 if view == "play" else 35.0
	if view == "play":
		dist = DevHooks.get_f("play-dist", 10.0)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	_cam.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP if absf(pitch) < 1.5 else Vector3.FORWARD), ctr + dir * dist)
	_wait = 4


func _instance(id: String, mesh: Mesh, at: Vector3, flying: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true  # see Fauna._batch: without instance colours COLOR reads black on the Compatibility renderer
	mm.mesh = mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis.IDENTITY, at))
	mm.set_instance_color(0, Color.WHITE)
	var phase: float = DevHooks.get_f("phase", 1.2 if flying else 0.0)
	var gait: float = DevHooks.get_f("gait", 0.9 if flying else 0.0)
	mm.set_instance_custom_data(0, Fauna.pack_custom(phase, gait, 0.0, DevHooks.get_f("head-pitch", 0.0), int(DevHooks.get_f("coat", 0.0)), DevHooks.get_f("tail", 0.2)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	if Fauna.is_rigged(mesh):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://art/shaders/fauna.gdshader")
		var sid: String = id.trim_suffix("_fly").trim_suffix("_sit").trim_suffix("_curl").trim_suffix("_stag").trim_suffix("_tuck")
		var coats: Array = FaunaRules.def(sid).get("coats", ["#ffffff"])
		var pal := PackedVector3Array()
		for k: int in 8:
			var c: Color = Color.html(str(coats[k % coats.size()]))
			pal.append(Vector3(c.r, c.g, c.b))
		mat.set_shader_parameter("coats", pal)
		if sid in ["fish", "frog", "turtle", "seal", "duck", "driftbell", "longback"]:  # as Fauna._batch
			mat.set_shader_parameter("fur_rim", 0.12)
			mat.set_shader_parameter("roughness_base", 0.5)
		mi.material_override = mat
	add_child(mi)
	return mi

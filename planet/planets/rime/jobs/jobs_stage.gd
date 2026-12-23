extends Node3D
## Dev: pictures of a Rime base's own job (rime_job.gd) without the globe, in seconds instead of minutes:
## the real job at the real base in a bare world on the planet's own ground. The job names its pictures
## itself (stage_shots()). Rendered, so under xvfb on a server (tools/rime_job_shots.sh does it):
##   godot --path . --rendering-driver opengl3 --resolution 960x540 \
##       res://planet/planets/rime/jobs/jobs_stage.tscn -- --fresh --quality=2 --job=baths --out=/abs/DIR \
##       [--only=name,name] [--job-count=N: the first N already done] [--ruined]
## --play: no pictures; calls focus() and use_focus() over and over and says whether the job gets done.
## Missing here: hexes and their trash, the camera, Lumi's script (a model stands in for him), saves.


class StageWorld extends Node3D:
	var patch: Node3D
	var interactables: Interactables
	var field: Variant = null
	var doc_view: Variant = null
	var orbit: Variant = null
	var view: Variant = null


var terrain: SphereTerrain
var _step: Dictionary
var _saved: Dictionary = {}
var _site: RimeHubSite
var _air: Node3D
var _cam: Camera3D
var _taken: int = 0


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	PlanetCfg.current = "rime"
	var id: String = DevHooks.get_s("job", "")
	var entry: Dictionary = {}
	for e: Dictionary in HubPlan.entries("rime"):
		for s: Dictionary in HubPlan.chain("rime", int(e["site"])):
			if s["do"] == "job" and s["id"] == id:
				entry = e
				_step = s
	if _step.is_empty():
		print("[stage] FAIL no base of Rime has the job '%s'" % id)
		get_tree().quit(1)
		return
	terrain = SphereTerrain.new(SphereGrid.for_freq(205), 4471)
	var world := StageWorld.new()
	add_child(world)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	world.patch = PatchModel.new()
	world.add_child(world.patch)
	var middle: Vector3 = _level_place()
	var frame := Transform3D(SphereGrid.frame(middle.normalized()), middle)
	var holder := Node3D.new()
	world.add_child(holder)
	holder.global_transform = frame
	var level: int = 0 if DevHooks.has("ruined") else 1
	_site = RimeHubSite.place(str(entry["prefab"]), holder, level, 0.0 if level == 0 else 0.6, {"hub": entry})
	_ground(middle.normalized())
	world.patch.global_transform = frame.translated_local(Vector3(0, 0.4, 6))
	_cam = Camera3D.new()
	_cam.far = 3000.0
	_cam.fov = 58.0
	add_child(_cam)
	_light(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_saved["done"] = range(int(DevHooks.get_f("job-count", 0.0)))
	var game: Node3D = (load("res://planet/planets/rime/jobs/%s.gd" % id) as GDScript).new()
	world.add_child(game)
	game.call("setup", self, world, _step)
	_saved["spots"] = await game.call("plan")
	await game.call("lay_out")
	var bad: int = 0
	if DevHooks.has("play"):
		bad = await _play(game, world)
	else:
		await _shots(game)
	get_tree().quit(bad)


func _play(game: Node3D, world: StageWorld) -> int:
	for turn: int in 400:
		var at: Dictionary = game.call("focus")
		if at.is_empty():
			break
		var before: int = _have()
		var up: Vector3 = (at["pos"] as Vector3).normalized()
		world.patch.global_position = (at["pos"] as Vector3) + up * 0.4
		await get_tree().create_timer(0.2).timeout
		game.call("use_focus")
		await get_tree().create_timer(0.3).timeout
		if _have() != before or turn < 6:
			print("[stage] turn %d  %s" % [turn, at["text"]])
	var ok: bool = _have() >= int(_step["count"])
	print("[stage] %s %s: %d of %d" % ["PASS" if ok else "FAIL", _step["id"], _have(), int(_step["count"])])
	return 0 if ok else 1


func _have() -> int:
	return (_saved.get("done", []) as Array).size()


func _shots(game: Node3D) -> void:
	var out: String = DevHooks.get_s("out", "/tmp")
	var only: PackedStringArray = DevHooks.get_s("only", "").split(",", false)
	var night: bool = false
	for shot: Dictionary in game.call("stage_shots"):
		if not only.is_empty() and shot["name"] not in only:
			continue
		if bool(shot.get("night", false)) != night:
			night = not night
			_light(night)
			_site.set_night(1.0 if night else 0.0)
		if shot.has("set"):
			await (shot["set"] as Callable).call()
		_cam.look_at_from_position(shot["eye"], shot["look"], (shot["eye"] as Vector3).normalized())
		_cam.make_current()
		await get_tree().create_timer(float(shot.get("wait", 0.6))).timeout
		for k: int in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, shot["name"]])
		print("[stage] %s" % shot["name"])


# --- What rime_job.gd asks of rime_jobs.gd ----------------------------------------------------------

func _state() -> Dictionary:
	return _saved


func _is_due() -> bool:
	return true


func _is_done(k: int) -> bool:
	return k in (_saved.get("done", []) as Array)


func _counted(text: String) -> String:
	return tr(text) % [_have(), int(_step["count"])]


func count_done(k: int) -> void:
	if not _is_done(k):
		(_saved["done"] as Array).append(k)


func _base() -> RimeHubSite:
	return _site


func _pad() -> Vector3:
	return _site.to_global(_site.anchors()["rocket_pad"][0])


func _foot() -> Vector3:
	return _site.to_global(_site.landmark_info().get("pos", Vector3(0, 0, -18)))


## Spots on open snow round the base, "gap" apart: a stand-in for the hex search of the real game.
func _plan_spots() -> Array:
	var out: Array = []
	var gap: float = float(_step.get("gap", 14.0))
	var m: float = maxf(float(_step.get("near", 25.0)), 46.0)
	var turn: float = 0.4
	for k: int in int(_step["count"]):
		out.append(_open(m, turn))
		turn += gap / m
		if turn > TAU:
			turn = 0.4
			m += gap
	return out


func _pitch(radius: float) -> Array:
	_taken += 1
	return _open(48.0 + radius, 0.9 + _taken * (radius * 2.0 + 8.0) / (48.0 + radius))


func _open(m: float, turn: float) -> Array:
	var f: Basis = _site.global_basis
	var g: Vector3 = terrain.ground((_site.global_position + (f.x * cos(turn) + f.z * sin(turn)) * m).normalized())
	return [g.x, g.y, g.z, 0]


# --- The bare world ------------------------------------------------------------------------------------

## The most level ground near the pole for the base to stand on.
func _level_place() -> Vector3:
	var best := Vector3.UP
	var least: float = INF
	for i: int in 160:
		var d: Vector3 = Vector3.UP.rotated(Vector3.RIGHT, 0.004 * (i % 16)).rotated(Vector3.UP, 0.61 * i)
		var f: Basis = SphereGrid.frame(d)
		var low: float = INF
		var high: float = -INF
		for k: int in 12:
			var a: float = TAU * k / 6.0
			var h: float = terrain.height((d + (f.x * cos(a) + f.z * sin(a)) * (40.0 if k < 6 else 75.0) / terrain.R).normalized())
			low = minf(low, h)
			high = maxf(high, h)
		if high - low < least:
			least = high - low
			best = d
	return terrain.ground(best)


func _light(night: bool) -> void:
	if _air != null:
		_air.free()
	_air = Node3D.new()
	add_child(_air)
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://planet/planets/rime/rime_sky.gdshader")
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.6
	env.ambient_light_color = Color(0.55, 0.64, 0.8)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.85
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_density = 0.0006
	env.fog_light_color = Color(0.72, 0.82, 0.96)
	env.fog_aerial_perspective = 0.5
	env.fog_sky_affect = 0.15
	env.volumetric_fog_density = 0.0006
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	_air.add_child(we)
	var sun := DirectionalLight3D.new()
	const day_t: float = 0.3
	sun.rotation_degrees = Vector3(-maxf(sin(clampf(day_t, 0.0, 1.0) * PI) * 70.0, 4.0), -30.0 + day_t * 60.0, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	_air.add_child(sun)
	Settings.apply_render_quality(env, get_viewport())
	Settings.apply_sun_quality(sun)
	if night:
		sun.rotation_degrees = Vector3(-38.0, 140.0, 0.0)
		sun.light_color = RimeEnv.GIANTSHINE_COLOR
		sun.light_energy = 1.05
		env.ambient_light_color = Color(0.4, 0.5, 0.74)
		env.ambient_light_energy = 1.0
		env.tonemap_exposure = 1.95
		env.fog_light_color = Color(0.1, 0.14, 0.24)
	var solar := Vector3(0.1, -0.8, 0.3).normalized() if night else sun.global_basis.z
	sm.set_shader_parameter("day", 0.0 if night else smoothstep(0.0, 0.32, solar.y))
	sm.set_shader_parameter("sun_a_dir", solar)
	sm.set_shader_parameter("sun_b_dir", solar.rotated(Vector3.RIGHT, 0.16))
	sm.set_shader_parameter("aurora", 0.55 if night else 0.0)


## A snow patch 700 m square from the terrain's own heights (the globe's ground is not loaded).
func _ground(d: Vector3) -> void:
	var f: Basis = SphereGrid.frame(d)
	const N := 140
	const STEP := 5.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := PackedVector3Array()
	for j: int in N + 1:
		for i: int in N + 1:
			var g: Vector3 = terrain.ground((d + (f.x * (i - N * 0.5) + f.z * (j - N * 0.5)) * (STEP / terrain.R)).normalized())
			var off: Vector3 = g - _site.global_position
			if off.slide(d).length() < 43.0:  # under the base's own snow
				g -= d * (off.dot(d) + 1.0)
			pts.append(g)
	for p: Vector3 in pts:
		st.set_normal(p.normalized())
		st.set_uv(Vector2(p.dot(f.x), p.dot(f.z)) * 0.25)
		st.add_vertex(p)
	for j: int in N:
		for i: int in N:
			var q: int = j * (N + 1) + i
			for k: int in [q, q + 1, q + N + 2, q, q + N + 2, q + N + 1]:
				st.add_index(k)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _snow()
	add_child(mi)
	mi.create_trimesh_collision()


static func _snow() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.58, 0.7)  # as bright as the base's own snow in this light
	m.roughness = 0.92
	m.albedo_texture = AssetLib.tex("snow_02", "diff")
	m.normal_enabled = true
	m.normal_texture = AssetLib.tex("snow_02", "nor_gl")
	return m

extends Node3D
## [rime] Standalone preview of a stretch of Rime's outskirts (rime_outskirts.gd) without the
## globe: the real grid and terrain heights, a snow patch drawn from them, three stand-in bases
## about 1.1 km apart, and the outskirts node streaming round a focus point.
##   godot --path . res://planet/planets/rime/outskirts_preview.tscn -- [options]
##     --out-s=M        metres along the first run from its middle (0 = the middle, where the camp is)
##     --out-lat=M      metres to the right of the pipe (default 9.5, the trail)
##     --out-cam=dist,pitch_deg,yaw_deg[,fov[,target_y]]
##     --out-clean      all ground clean: lamps lit, valves steam
##     --out-near=KIND  stand at the nearest thing whose name has KIND (Valve, Snowcat, Spire, Slab, Pylon...)
##     --out-report     print the node's stats after it settles
##     --time=0..1 --shot=... --shot-delay=S --quit-after=S

const Outskirts := preload("res://planet/planets/rime/rime_outskirts.gd")

var node: Node3D
var focus: Node3D
var terrain: SphereTerrain
var _cam: Camera3D
var _placed: bool = false
var _reported: bool = false


func _ready() -> void:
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
	add_child(we)
	var sun := DirectionalLight3D.new()
	var tod: float = DevHooks.get_f("time", 0.4)
	var night: bool = tod < 0.24 or tod > 0.76
	var day_t: float = (tod - 0.25) / 0.5
	sun.rotation_degrees = Vector3(-maxf(sin(clampf(day_t, 0.0, 1.0) * PI) * 70.0, 4.0), -30.0 + day_t * 60.0, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	add_child(sun)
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

	var grid: SphereGrid = SphereGrid.for_freq(205)
	terrain = SphereTerrain.new(grid, 4471)
	var cells := SphereCells.new(grid.cell_count())
	if DevHooks.has("out-clean"):
		cells.junk.fill(0.0)
	# The first run's middle is the north pole, so world +Y is up where the camera looks.
	var half: float = 560.0 / terrain.R
	var hubs: Array[Vector3] = [Vector3.UP.rotated(Vector3.RIGHT, -half), Vector3.UP.rotated(Vector3.RIGHT, half),
		Vector3.UP.rotated(Vector3.RIGHT, half).rotated(Vector3.FORWARD, 0.35)]
	focus = Node3D.new()
	focus.name = "Focus"
	add_child(focus)
	focus.global_position = Vector3.UP * terrain.R
	node = Outskirts.build(self, {"planet": "rime", "grid": grid, "terrain": terrain, "cells": cells, "hubs": hubs, "seed": 4471, "keep_out": null, "focus": focus})
	node.call("_plan_all")
	var e: Dictionary = (node.get("_edges") as Array)[0]
	var s: float = float(e["len"]) * 0.5 + DevHooks.get_f("out-s", 0.0)
	var d: Vector3 = node.call("_dir", e, s, DevHooks.get_f("out-lat", 9.5))
	focus.global_position = terrain.ground(d)
	_ground(d)
	_cam = Camera3D.new()
	_cam.far = 3000.0
	add_child(_cam)
	_aim()


func _aim() -> void:
	var a: PackedStringArray = DevHooks.get_s("out-cam", "34,14,40").split(",")
	var dist: float = float(a[0])
	var pitch: float = deg_to_rad(float(a[1]) if a.size() > 1 else 14.0)
	var yaw: float = deg_to_rad(float(a[2]) if a.size() > 2 else 40.0)
	if a.size() > 3:
		_cam.fov = float(a[3])
	var up: Vector3 = focus.global_position.normalized()
	var f: Basis = SphereGrid.frame(up)
	var target: Vector3 = focus.global_position + up * (float(a[4]) if a.size() > 4 else 1.6)
	var back: Vector3 = (f.x * sin(yaw) + f.z * cos(yaw)) * cos(pitch) + up * sin(pitch)
	_cam.global_position = target + back * dist
	_cam.look_at(target, up)
	_cam.current = true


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
			pts.append(terrain.ground((d + (f.x * (i - N * 0.5) + f.z * (j - N * 0.5)) * (STEP / terrain.R)).normalized()))
	for p: Vector3 in pts:
		st.set_normal(p.normalized())
		st.add_vertex(p)
	for j: int in N:
		for i: int in N:
			var q: int = j * (N + 1) + i
			for k: int in [q, q + 1, q + N + 2, q, q + N + 2, q + N + 1]:
				st.add_index(k)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.5, 0.56, 0.66)
	m.roughness = 0.85
	mi.material_override = m
	add_child(mi)


func _process(_dt: float) -> void:
	if node == null or not bool(node.call("is_settled")):
		return
	if not _placed:
		_placed = true
		var want: String = DevHooks.get_s("out-near", "")
		if want != "":
			var names: PackedStringArray = node.get("NAMES")
			var best: float = INF
			var at := Vector3.ZERO
			for e: Array in node.call("entries_near", focus.global_position.normalized(), 500.0):
				var dd: float = (e[1] as Transform3D).origin.distance_to(focus.global_position)
				if names[int(e[0])].contains(want) and dd < best:
					best = dd
					at = (e[1] as Transform3D).origin
			if best < INF:
				focus.global_position = terrain.ground(at.normalized())
				_aim()
				print("[out-preview] %s at %.0f m" % [want, best])
	if DevHooks.has("out-report") and not _reported:
		_reported = true
		print("[out-preview] ", node.get("stats"))

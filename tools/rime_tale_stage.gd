extends Node3D
## Dev: pictures of a Rime story chapter's ice and everything on it, without the globe: the real chapter
## (planet/planets/rime/tales/) in a bare world, seconds a picture instead of minutes. The chapter names
## its pictures itself (tale.gd stage_shots()). Rendered, so under xvfb on a server:
##   godot --path . --rendering-driver opengl3 --resolution 960x540 res://tools/rime_tale_stage.tscn -- \
##       --fresh --quality=2 --stage=hall --out=/abs/DIR [--only=name,name]
## The ground is a snow patch from the terrain's heights; Lumi is a stand-in without his script.

const Ice := preload("res://planet/planets/rime/tales/ice.gd")
const Tales := preload("res://planet/planets/rime/tales/tales.gd")
const Outskirts := preload("res://planet/planets/rime/rime_outskirts.gd")


class Card extends Objectives:
	func _ready() -> void:
		pass
	func _process(_delta: float) -> void:
		pass


class StageWorld extends Node3D:
	var patch: Node3D
	var objectives: Objectives
	var interactables: Interactables


var _terrain: SphereTerrain
var _air: Node3D


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	PlanetCfg.current = "rime"
	var trail: String = DevHooks.get_s("stage", "hall")
	var out: String = DevHooks.get_s("out", "/tmp")
	var grid: SphereGrid = SphereGrid.for_freq(205)
	_terrain = SphereTerrain.new(grid, 4471)
	var cells := SphereCells.new(grid.cell_count())
	var hubs: Array[Vector3] = []
	for site: int in 16:
		hubs.append(Vector3.UP.rotated(Vector3.RIGHT, site * 1100.0 / _terrain.R))
	var world := StageWorld.new()
	add_child(world)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	world.objectives = Card.new()
	world.add_child(world.objectives)
	world.objectives.chain.clear()
	for def: Dictionary in PlanetFiles.read("rime", "route.json").get("objectives", []):
		if str(def.get("trail")) == trail:
			world.objectives.chain.append(def)
	world.patch = PatchModel.new()
	world.add_child(world.patch)
	world.patch.global_position = hubs[0] * _terrain.R
	var ctx: Dictionary = {"planet": "rime", "grid": grid, "terrain": _terrain, "cells": cells, "hubs": hubs, "seed": 4471, "keep_out": null, "focus": world.patch}
	var land: Node3D = Outskirts.build(world, ctx)
	land.call("_plan_all")
	var tale: Node3D = (load(Tales.CHAPTERS[trail]) as GDScript).new()
	tale.call("setup", trail, ctx, land)
	world.add_child(tale)
	tale.set_process(false)
	tale.call("open_in", world)
	var cam := Camera3D.new()
	cam.far = 3000.0
	cam.fov = 58.0
	add_child(cam)
	var only: PackedStringArray = DevHooks.get_s("only", "").split(",", false)
	var night: Variant = null
	var grounds: Dictionary = {}
	for shot: Dictionary in tale.call("stage_shots"):
		if not only.is_empty() and shot["name"] not in only:
			continue
		if night == null or bool(night) == bool(shot.get("day", false)):
			night = not bool(shot.get("day", false))
			_light(bool(night))
		var ice: Node3D
		for turn: int in 1200:  # the land is decided a little a frame; then the ice is laid
			tale.call("_tend")
			ice = tale.call("standing", shot["ice"])
			if ice != null:
				break
			var at: Variant = tale.call("place_of", shot["ice"])
			world.patch.global_position = at if at is Vector3 else hubs[int(shot.get("site", _site_of(world.objectives, trail)))] * _terrain.R
			await get_tree().process_frame
		if ice == null:
			print("[stage] FAIL %s: no ice '%s'" % [shot["name"], shot["ice"]])
			continue
		if not grounds.has(shot["ice"]):
			grounds[shot["ice"]] = true
			_ground(ice.global_position.normalized())
		world.patch.global_transform = Transform3D(ice.global_basis, ice.call("at", shot.get("lumi", Vector2(0, 3))))
		if shot.has("set"):
			(shot["set"] as Callable).call()
		tale.set_process(true)
		tale.set("_wait", 1.0e9)  # it lives, but nothing is polled
		cam.look_at_from_position(ice.global_transform * (shot["eye"] as Vector3), ice.global_transform * (shot["look"] as Vector3), ice.global_basis.y)
		cam.make_current()
		await get_tree().create_timer(float(shot.get("wait", 0.6))).timeout
		for k: int in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, shot["name"]])
		print("[stage] %s" % shot["name"])
		tale.set_process(false)
	get_tree().quit()


func _site_of(card: Objectives, _trail: String) -> int:
	return int(card.chain[0].get("from", 0)) if not card.chain.is_empty() else 0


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
			pts.append(_terrain.ground((d + (f.x * (i - N * 0.5) + f.z * (j - N * 0.5)) * (STEP / _terrain.R)).normalized()))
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
	mi.material_override = Ice.snow()
	add_child(mi)

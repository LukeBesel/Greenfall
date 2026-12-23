extends Node3D
## Dev: pictures of the things of "The long night" (planet/planets/rime/tales/night_props.gd) on a sheet of
## ice at night, close by and from the play camera's height:
##   godot --path . --rendering-driver opengl3 --resolution 960x540 res://tools/rime_night_props.tscn -- \
##       --fresh --quality=2 --out=/abs/DIR [--only=name,name]

const P := preload("res://planet/planets/rime/tales/night_props.gd")
const Ice := preload("res://planet/planets/rime/tales/ice.gd")
const POOL := preload("res://planet/planets/rime/rime_pool.gdshader")
const RADIUS := 20.0

var _set: Node3D
var _cam: Camera3D
var _moon: DirectionalLight3D


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	PlanetCfg.current = "rime"
	var out: String = DevHooks.get_s("out", "/tmp")
	DirAccess.make_dir_recursive_absolute(out)
	var only: PackedStringArray = DevHooks.get_s("only", "").split(",", false)
	_light()
	_sheet()
	_cam = Camera3D.new()
	_cam.fov = 58.0
	_cam.far = 900.0
	add_child(_cam)
	for q: Array in [["lantern", P.lantern(true)], ["lens", P.lens()], ["turntable", P.turntable()], ["splitter", P.splitter()], ["bed white", P.bed("white")], ["bed green", P.bed("green")], ["bed violet", P.bed("violet")], ["wall", P.wall()], ["beam", P.beam("white", 5.0)], ["glasshouse", P.glasshouse(1.0)], ["dress", P.dress(RADIUS, 3)]]:
		print("[night] %s: %d triangles" % [q[0], P.triangles(q[1])])
		(q[1] as Node).free()
	for shot: Array in [
		["play", _play, Vector3(0, 6.2, 9.5), Vector3(0, 0.4, -1.5)],
		["play_dark", _play, Vector3(3, 5.0, 8.0), Vector3(0.5, 0.4, -1.5)],  # the giant has set
		["close_lens", _lenses, Vector3(-0.6, 1.9, 3.9), Vector3(0, 0.75, 0)],
		["close_beds", _beds, Vector3(0.4, 2.3, 4.2), Vector3(0, 0.45, 0)],
		["close_lantern", _lantern, Vector3(2.0, 1.7, 2.9), Vector3(0.3, 0.8, 0.2)],
		["melting", _melting, Vector3(0.2, 2.4, 4.6), Vector3(0, 0.6, 0)],
		["house", _houses, Vector3(1.0, 4.2, 11.5), Vector3(0, 1.2, 0)],
		["edge", _edge, Vector3(14.6, 1.9, 0.6), Vector3(19.0, 0.5, 0.9)],
		["edge2", _edge2, Vector3(14.6, 1.9, 0.6), Vector3(19.0, 0.6, 0.9)],
	]:
		if not only.is_empty() and str(shot[0]) not in only:
			continue
		if _set != null:
			_set.free()
		_set = Node3D.new()
		add_child(_set)
		_moon.visible = str(shot[0]) != "play_dark"
		(shot[1] as Callable).call()
		_cam.look_at_from_position(shot[2], shot[3])
		_cam.make_current()
		for k: int in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, shot[0]])
		print("[night] ", shot[0])
	get_tree().quit()


func _put(n: Node3D, p: Vector3, yaw_deg: float = 0.0) -> Node3D:
	_set.add_child(n)
	n.position = p
	n.rotation_degrees.y = yaw_deg
	return n


func _ray(kind: String, a: Vector3, b: Vector3) -> void:
	var n: Node3D = P.beam(kind, a.distance_to(b))
	_put(n, a, rad_to_deg(atan2(b.x - a.x, b.z - a.z)))


func _lens(p: Vector3, yaw: float, kind: String = "") -> Node3D:
	var n: Node3D = _put(P.lens(), p)
	(n.get_node("Turn") as Node3D).rotation_degrees.y = yaw
	if kind != "":
		P.set_lit(n, kind, 1.0)
	return n


## A board as the play lays it.
func _play() -> void:
	_put(P.lantern(true), Vector3(-7, 0, 1), 90)
	_ray("white", Vector3(-6.6, 0, 1), Vector3(-3, 0, 1))
	_lens(Vector3(-3, 0, 1), 180, "white")
	_ray("white", Vector3(-3, 0, 1), Vector3(-3, 0, -4))
	var s: Node3D = _put(P.splitter(), Vector3(-3, 0, -4))
	(s.get_node("Turn") as Node3D).rotation_degrees.y = 90
	P.set_lit(s, "white", 1.0)
	_ray("green", Vector3(-3, 0, -4), Vector3(1, 0, -8))
	_ray("violet", Vector3(-3, 0, -4), Vector3(1, 0, 0))
	P.set_bed(_put(P.bed("green"), Vector3(1.6, 0, -8.5)), 1.0)
	_lens(Vector3(1, 0, 0), 90, "violet")
	_ray("violet", Vector3(1, 0, 0), Vector3(5.4, 0, 0))
	P.set_bed(_put(P.bed("violet"), Vector3(6.2, 0, 0)), 0.45)
	_put(P.bed("white"), Vector3(5.5, 0, -5))
	_put(P.wall(), Vector3(-7, 0, -6), 20)
	var hint: Node3D = _lens(Vector3(3.5, 0, 3.4), 45)
	(hint.get_node("Glow") as Node3D).visible = true
	_put(P.turntable(), Vector3(-1.5, 0, 4))
	_put(P.dress(RADIUS, 3), Vector3.ZERO)
	var lumi := MeshInstance3D.new()  # as tall as Lumi
	var cap := CapsuleMesh.new()
	cap.height = 1.1
	cap.radius = 0.32
	lumi.mesh = cap
	_put(lumi, Vector3(0, 0.55, 2.4))


func _lenses() -> void:
	_lens(Vector3(-1.7, 0, 0), 25)
	_lens(Vector3(0, 0, -0.6), 205, "white")
	var s: Node3D = _put(P.splitter(), Vector3(1.8, 0, 0))
	(s.get_node("Turn") as Node3D).rotation_degrees.y = -10
	_put(P.turntable(), Vector3(0.4, 0, 1.5))


func _beds() -> void:
	_put(P.bed("white"), Vector3(-2.1, 0, 0), 8)
	P.set_bed(_put(P.bed("violet"), Vector3(0, 0, -0.3)), 1.0)
	P.set_bed(_put(P.bed("green"), Vector3(2.1, 0, 0), -10), 0.4)
	P.set_bed(_put(P.bed("white"), Vector3(0.6, 0, -3)), 1.0)
	_put(P.wall(), Vector3(-2.6, 0, -3), 10)


func _melting() -> void:
	for k: int in 3:
		var w: Node3D = _put(P.wall(), Vector3(-3.2 + 3.2 * k, 0, -2.4))
		P.set_melt(w, [0.0, 0.35, 0.65][k])
		P.set_lit(w, "white", [0.0, 0.8, 0.8][k])
		P.set_bed(_put(P.bed(["white", "green", "violet"][k]), Vector3(-2.2 + 2.2 * k, 0, 0.6)), [0.15, 0.3, 1.0][k])


func _lantern() -> void:
	_put(P.lantern(true), Vector3.ZERO, 20)
	_ray("white", Vector3(0.12, 0, 0.35), Vector3(2.2, 0, 6.0))
	_put(P.lantern(false), Vector3(-1.3, 0, -0.5), 60)
	_put(P.wall(), Vector3(0.2, 0, -2.6))


func _houses() -> void:
	_put(P.glasshouse(0.0), Vector3(-3.6, 0, 0), 24)
	_put(P.glasshouse(1.0), Vector3(3.6, 0, 0), -18)
	_put(P.glasshouse(0.4), Vector3(0.5, 0, -9.5), 0)


func _edge() -> void:
	var d: Node3D = _put(P.dress(RADIUS, 3), Vector3.ZERO)
	_turn_to(d, "Sledge")


func _edge2() -> void:
	var d: Node3D = _put(P.dress(RADIUS, 3), Vector3.ZERO)
	_turn_to(d, "Rack")


func _turn_to(d: Node3D, nm: String) -> void:
	var p: Vector3 = (d.get_node(nm) as Node3D).position
	d.rotation.y = atan2(p.z, p.x)


func _sheet() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 0.02
	disc.radial_segments = 72
	var mat := ShaderMaterial.new()
	mat.shader = POOL
	for q: Array in [["lake_ice", true], ["frost_from", 0.86], ["frozen_rough", 0.2], ["frozen_spec", 0.5]]:
		mat.set_shader_parameter(q[0], q[1])
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.material_override = mat
	mi.scale = Vector3(RADIUS * 2.0, 1, RADIUS * 2.0)
	mi.position.y = -0.01
	add_child(mi)
	var bank := MeshInstance3D.new()  # the snow bank and the ground beyond, roughly as ice.gd lays it
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = [[RADIUS - 0.4, 0.004], [RADIUS + 0.75, 0.2], [RADIUS + 1.5, 0.32], [RADIUS + 2.4, 0.22], [RADIUS + 4.0, -0.3], [400.0, -0.3]]
	for r: int in rows.size() - 1:
		for k: int in 72:
			var a0: float = TAU * k / 72.0
			var a1: float = TAU * (k + 1) / 72.0
			for q: Array in [[a0, r], [a0, r + 1], [a1, r + 1], [a0, r], [a1, r + 1], [a1, r]]:
				var v := Vector3(cos(q[0]) * float(rows[q[1]][0]), rows[q[1]][1], sin(q[0]) * float(rows[q[1]][0]))
				st.set_uv(Vector2(v.x, v.z) * 0.25)
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	st.generate_tangents()
	bank.mesh = st.commit()
	bank.material_override = Ice.snow()
	add_child(bank)


## The night of tools/rime_tale_stage.gd.
func _light() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://planet/planets/rime/rime_sky.gdshader")
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.6
	env.ambient_light_color = Color(0.4, 0.5, 0.74)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.95
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_density = 0.0006
	env.fog_light_color = Color(0.1, 0.14, 0.24)
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_moon = DirectionalLight3D.new()
	var moon := _moon
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 120.0
	add_child(moon)
	Settings.apply_render_quality(env, get_viewport())
	Settings.apply_sun_quality(moon)
	env.ambient_light_energy = 1.0  # as the game has it at night, whatever the quality said
	env.fog_density = 0.0006
	env.fog_aerial_perspective = 0.5
	env.fog_sky_affect = 0.15
	env.volumetric_fog_density = 0.0006
	moon.rotation_degrees = Vector3(-38.0, 140.0, 0.0)
	moon.light_color = RimeEnv.GIANTSHINE_COLOR
	moon.light_energy = 1.05
	var solar := Vector3(0.1, -0.8, 0.3).normalized()
	sm.set_shader_parameter("day", 0.0)
	sm.set_shader_parameter("sun_a_dir", solar)
	sm.set_shader_parameter("sun_b_dir", solar.rotated(Vector3.RIGHT, 0.16))
	sm.set_shader_parameter("aurora", 0.55)

extends Node3D
## Dev: pictures of the lake chapter's things (planet/planets/rime/tales/lake_props.gd) on a real sheet of
## Rime's ice by night, and their triangle counts:
##   godot --path . --rendering-driver opengl3 --resolution 960x540 res://tools/rime_lake_props.tscn -- \
##       --fresh --quality=2 --out=/abs/DIR [--only=name,name]

const Props := preload("res://planet/planets/rime/tales/lake_props.gd")
const R: float = 20.0


class FlatIce extends "res://planet/planets/rime/tales/ice.gd":
	func _ground_y(_q: Vector2) -> float:
		return -0.3


var _cam := Camera3D.new()
var _line: MeshInstance3D
var _line2: MeshInstance3D
var _channel: MeshInstance3D
var _dress: Node3D
var _lumi: Node3D
var _sun: DirectionalLight3D


func _ready() -> void:
	_go.call_deferred()


func _go() -> void:
	PlanetCfg.current = "rime"
	var out: String = DevHooks.get_s("out", "/tmp")
	DirAccess.make_dir_recursive_absolute(out)
	_light()
	var ice := FlatIce.new()
	ice.radius = R
	add_child(ice)
	ice.call("_make_sheet")
	ice.call("_make_bank")
	var land := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	land.mesh = pm
	var ring := StandardMaterial3D.new()
	ring.albedo_color = Color(0.86, 0.91, 1.0)
	ring.roughness = 0.95
	land.material_override = ring
	land.position.y = -0.32
	add_child(land)
	_lumi = PatchModel.new()
	add_child(_lumi)
	_lumi.position = Vector3(0, 0.0, 4)
	_lumi.rotation.y = PI
	var sk: Node3D = _put(Props.skates(), Vector3.ZERO)
	sk.reparent(_lumi, false)
	_put(Props.skate_rack(), Vector3(-6, 0, 10), 0.3)
	_put(Props.bench(), Vector3(-2.5, 0, 11), -0.1)
	_put(Props.pole(true), Vector3(3, 0, 1), 0.2)
	_put(Props.pole(false), Vector3(-3, 0, -2), 1.2)
	_put(Props.hole(true), Vector3(1.8, 0, 6.4))
	_put(Props.hole(false), Vector3(4.2, 0, 6.6), 0.4)
	_put(Props.skates(), Vector3(2.9, 0, 11), 0.5)
	_put(Props.heap(1.6), Vector3(9.5, 0, 6))
	_put(Props.ridge(PackedVector2Array([Vector2(6, -2), Vector2(9, -1), Vector2(12, 1.5), Vector2(13, 4)])), Vector3.ZERO)
	add_child(Props.patches([[Vector2(-9, -1), 4.0, "black"], [Vector2(-8, 6), 3.2, "white"], [Vector2(8, -9), 4.5, "white"], [Vector2(0, -8), 4.0, "black"]], R))
	var p1 := PackedVector2Array()
	for i: int in 40:
		p1.append(Vector2(-13.0 + i * 0.6, 2.0 + 2.6 * sin(i * 0.16)))
	_line = Props.line_mesh(p1, 0.4)
	add_child(_line)
	var done := PackedByteArray([1, 1, 1, 1, 1, 0, 0, 0, 0, 0])
	Props.set_line(_line, done, 0.0)
	var p2 := PackedVector2Array()
	for i: int in 30:
		p2.append(Vector2(-12.0 + i * 0.8, -5.0 - 2.0 * cos(i * 0.2)))
	_line2 = Props.line_mesh(p2, 0.4)
	add_child(_line2)
	Props.set_line(_line2, PackedByteArray([0, 0, 0, 0, 0, 0]), 0.0)
	var tr := PackedVector2Array()
	for i: int in 40:
		tr.append(Vector2(6.0 - i * 0.155, 9.0 - i * 0.13 + 0.8 * sin(i * 0.2)))
	add_child(Props.trace(tr))
	var pc := PackedVector2Array()
	for i: int in 40:
		pc.append(Vector2(-15.0 + i * 0.78, -13.0 + 3.0 * sin(i * 0.11)))
	_channel = Props.channel(pc, 3.0)
	add_child(_channel)
	Props.set_channel(_channel, 0.0)
	_dress = Props.dress(R, 5)
	add_child(_dress)
	_cam.fov = 58.0
	_cam.far = 3000.0
	add_child(_cam)
	_cam.make_current()
	for k: String in Props._meshes:
		var m: Mesh = Props._meshes[k]
		var t: int = 0
		for s: int in m.get_surface_count():
			t += (m.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		print("[props] %-14s %5d tris %d surfaces" % [k, t, m.get_surface_count()])
	for mi: Node in find_children("Slabs", "MeshInstance3D", true, false) + [_line, _channel]:
		var n: int = 0
		for f: int in (mi as MeshInstance3D).mesh.get_surface_count():
			n += ((mi as MeshInstance3D).mesh.surface_get_arrays(f)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		print("[props] %-14s %5d tris" % [mi.name, n])
	print("[props] landing: %d boxes, nearest %.2f m" % [(_dress.get_meta("solid") as Array).size(), _nearest()])
	var spots: Dictionary = _dress.get_meta("spots")
	var on := func(a: float, r: float, y: float) -> Vector3: return Vector3(cos(a) * r, y, sin(a) * r)
	var shots: Array = [
		["play", Vector3(0, 6.0, 14.5), Vector3(0, 0.3, 0), func() -> void: Props.set_line(_line, done, 0.0)],
		["line", Vector3(-5.4, 1.5, 6.4), Vector3(-6, 0, 4.45), func() -> void: Props.set_line(_line, done, 0.0)],
		["hint", Vector3(3.4, 3.4, 5.6), Vector3(3.2, 0, 1.2), func() -> void: Props.set_line(_line, done, 1.0)],
		["fresh", Vector3(1.5, 4.2, 9.0), Vector3(1.5, 0, 2.0), func() -> void: Props.set_line(_line, PackedByteArray([1, 1, 1, 1, 1, 1, 1, 0, 0, 0]), 0.0)],
		["rack", Vector3(-5.0, 1.7, 13.4), Vector3(-5.9, 1.0, 10), null],
		["bench", Vector3(-1.3, 1.5, 13.6), Vector3(-2.2, 0.7, 11), null],
		["pole", Vector3(3.6, 1.6, 3.6), Vector3(3.0, 1.3, 1), null],
		["holes", Vector3(3.0, 2.2, 9.0), Vector3(3.0, 0.0, 6.4), null],
		["skates", Vector3(3.7, 0.6, 11.9), Vector3(2.9, 0.12, 11), null],
		["black", Vector3(-9.0, 3.2, 4.0), Vector3(-9, 0, -1), null],
		["white", Vector3(-7.0, 3.2, 11.0), Vector3(-8, 0, 6), null],
		["patches", Vector3(-2.0, 7.0, 9.0), Vector3(-3, 0, -3), null],
		["ridge", Vector3(8.0, 2.4, 5.6), Vector3(9.6, 0.3, 0), null],
		["chan_hair", Vector3(0, 5.0, -3.0), Vector3(0, 0, -12), null],
		["chan_half", Vector3(0, 5.0, -3.0), Vector3(0, 0, -12), func() -> void: Props.set_channel(_channel, 0.8, 17.0)],
		["chan_open", Vector3(3.0, 5.0, -3.0), Vector3(1, 0, -11), func() -> void: Props.set_channel(_channel, 1.0)],
		["chan_near", Vector3(1.0, 1.8, -7.6), Vector3(3, -0.3, -10.4), null],
		["chan_low", Vector3(1.6, 1.1, -7.9), Vector3(5.0, -0.1, -10.6), null],
		["boat", on.call(spots["boat"] + 0.1, R - 5.5, 2.3), on.call(spots["boat"] + 0.03, R, 0.4), null],
		["break", on.call(spots["windbreak"] + 0.06, R - 4.0, 1.7), on.call(spots["windbreak"], R + 1, 0.9), null],
		["shore", on.call(spots["boat"] - 0.2, R - 14.0, 5.5), on.call(spots["boat"] - 0.2, R, 0.3), null],
		["high", Vector3(-2.0, 6.0, 12.5), Vector3(-1.5, 0.3, 0), func() -> void: _sun.rotation_degrees.x = -40.0],
	]
	var only: PackedStringArray = DevHooks.get_s("only", "").split(",", false)
	await get_tree().create_timer(1.0).timeout
	for s: Array in shots:
		if s[3] != null:
			(s[3] as Callable).call()
		if not only.is_empty() and s[0] not in only:
			continue
		_cam.look_at_from_position(s[1], s[2], Vector3.UP)
		await get_tree().create_timer(0.35).timeout
		for k: int in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, s[0]])
		print("[props] ", s[0])
	get_tree().quit()


func _put(n: Node3D, at: Vector3, yaw: float = 0.0) -> Node3D:
	add_child(n)
	n.position = at
	n.rotation.y = yaw
	return n


## How near to the middle anything of the landing comes.
func _nearest() -> float:
	var best: float = INF
	for mi: Node in _dress.find_children("*", "MeshInstance3D", true, false):
		if mi.name == "Pool" or mi.name == "Glow":
			continue
		var t: Transform3D = (mi as MeshInstance3D).global_transform
		var m: Mesh = (mi as MeshInstance3D).mesh
		for s: int in m.get_surface_count():
			for v: Vector3 in m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var p: Vector3 = t * v
				best = minf(best, Vector2(p.x, p.z).length())
	return best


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
	env.fog_aerial_perspective = 0.5
	env.fog_sky_affect = 0.15
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_hdr_threshold = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-4.0, 140.0, 0.0)  # as low as it stands over the stage's ices
	sun.light_color = RimeEnv.GIANTSHINE_COLOR
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 220.0
	_sun = sun
	add_child(sun)
	Settings.apply_render_quality(env, get_viewport())
	Settings.apply_sun_quality(sun)
	var solar := Vector3(0.1, -0.8, 0.3).normalized()
	sm.set_shader_parameter("day", 0.0)
	sm.set_shader_parameter("sun_a_dir", solar)
	sm.set_shader_parameter("sun_b_dir", solar.rotated(Vector3.RIGHT, 0.16))
	sm.set_shader_parameter("aurora", 0.55)

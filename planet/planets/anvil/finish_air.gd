extends RefCounted
## [anvil-finish] The air of Anvil's finish film (finish_scene.gd): the stacks to the horizon and
## their black smoke, the embers over the works, and the lid of smoke that tears open. Everything
## here follows from the film's own second (no particles), so any second can be drawn on its own.
## Numbers: finish.json.

const PLUME: Shader = preload("res://planet/planets/anvil/finish_plume.gdshader")
const LID: Shader = preload("res://planet/planets/anvil/finish_lid.gdshader")
const EMBER: Shader = preload("res://planet/planets/anvil/finish_ember.gdshader")
const LID_R: float = 2600.0

var film: AnvilFinish
var plume: ShaderMaterial
var lid: MeshInstance3D
var lid_mat: ShaderMaterial
var embers: MultiMeshInstance3D
var ember_mat: ShaderMaterial
var red: OmniLight3D
## [foot (site), height, radius, the second its fire goes out], nearest first.
var stacks: Array[Array] = []


func _init(f: AnvilFinish) -> void:
	film = f
	for s: Array in (film.cfg["stacks"] as Dictionary)["list"]:
		stacks.append([film.ahead(float(s[0]), float(s[1]), -0.3), float(s[2]), float(s[3]), float(s[4])])


func steps() -> Array[Callable]:
	var out: Array[Callable] = []
	for k: int in int((film.cfg["stacks"] as Dictionary)["near"]):
		out.append(_near_stack.bind(k))
	out.append(_far_stacks)
	out.append(_plumes)
	out.append(_embers)
	if film.sky_director:
		out.append(_lid)
	return out


## A full foundry stack (AnvilKit.stack, the game's own).
func _near_stack(k: int) -> void:
	var s: Array = stacks[k]
	var b := KitMesh.Builder.new(500 + k, AnvilKit.FOUNDRY, "repaired")
	AnvilKit.stack(b, Transform3D(Basis(Vector3.UP, 0.7 * k), s[0]), float(s[1]) - 4.3, float(s[2]), 50 + k)
	var mi: MeshInstance3D = KitMesh.instance(b, "repaired", false)
	mi.name = "Stack%d" % k
	film.site().add_child(mi)


## The rest of the row: one plain shell with its collar and two bands, in the same colours.
func _far_stacks() -> void:
	var near: int = int((film.cfg["stacks"] as Dictionary)["near"])
	var prof: Array[Vector2] = [Vector2(1.45, 0.0), Vector2(1.45, 0.06), Vector2(1.05, 0.065), Vector2(0.93, 0.5), Vector2(0.84, 0.955), Vector2(1.0, 0.965), Vector2(1.0, 1.0), Vector2(0.7, 1.0)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES: int = 20
	for i: int in prof.size() - 1:
		# Split the long walls so the bands have edges of their own.
		var a: Vector2 = prof[i]
		var c: Vector2 = prof[i + 1]
		var cuts: int = 10 if c.y - a.y > 0.2 else 1
		for q: int in cuts:
			var p0: Vector2 = a.lerp(c, float(q) / cuts)
			var p1: Vector2 = a.lerp(c, float(q + 1) / cuts)
			var mid: float = (p0.y + p1.y) * 0.5
			var col := Color(0.36, 0.3, 0.27).lerp(Color(0.05, 0.045, 0.045), smoothstep(0.72, 0.95, mid))
			if cuts > 1 and q in [2, 7]:
				col = Color(0.6, 0.2, 0.1)
			for s: int in SIDES:
				var a0: float = TAU * s / SIDES
				var a1: float = TAU * (s + 1) / SIDES
				var v: Array[Vector3] = [Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x), Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x), Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x), Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x)]
				for idx: int in [0, 1, 2, 0, 2, 3]:
					var ang: float = a1 if idx in [1, 2] else a0
					st.set_color(col)
					st.set_normal(Vector3(cos(ang), 0.0, sin(ang)) if c.x != a.x or cuts > 1 or absf(c.y - a.y) > 0.01 else Vector3.UP)
					st.add_vertex(v[idx])
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.8
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	mm.instance_count = maxi(stacks.size() - near, 0)
	for k: int in mm.instance_count:
		var s: Array = stacks[near + k]
		mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3(s[2], s[1], s[2])), s[0]))
	var mi := MultiMeshInstance3D.new()
	mi.name = "FarStacks"
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film.site().add_child(mi)


func _plumes() -> void:
	var c: Dictionary = film.cfg["smoke"]
	var near: int = int((film.cfg["stacks"] as Dictionary)["near"])
	var share: float = float(c["low_share"]) if film.low else 1.0
	var rows: Array[Array] = []  # [mouth, stop, size, puffs]
	# Far ones first: they are drawn behind the near ones.
	for k: int in range(stacks.size() - 1, -1, -1):
		var s: Array = stacks[k]
		rows.append([(s[0] as Vector3) + Vector3(0.0, float(s[1]), 0.0), s[3], c["size_near"] if k < near else c["size_far"], int(float(c["puffs_near"] if k < near else c["puffs_far"]) * share)])
	rows.append([AnvilFinish.CHIMNEY_TOP, (film.cfg["stacks"] as Dictionary)["chimney_out"], 0.8, int(float(c["puffs_chimney"]) * share)])
	var total: int = 0
	for r: Array in rows:
		total += int(r[3])
	plume = ShaderMaterial.new()
	plume.shader = PLUME
	plume.render_priority = 2
	var q := QuadMesh.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = total
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var i: int = 0
	for r: Array in rows:
		var n: int = int(r[3])
		for k: int in n:
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, r[0]))
			mm.set_instance_custom_data(i, Color((k + rng.randf() * 0.7) / n, float(r[1]), float(r[2]), rng.randf()))
			i += 1
	var mi := MultiMeshInstance3D.new()
	mi.name = "Smoke"
	mi.multimesh = mm
	mi.material_override = plume
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-1500, -10, -1500), Vector3(3000, 400, 3000))
	film.site().add_child(mi)


func _embers() -> void:
	var c: Dictionary = film.cfg["embers"]
	var n: int = int(c["low"] if film.low else c["count"])
	ember_mat = ShaderMaterial.new()
	ember_mat.shader = EMBER
	ember_mat.render_priority = 3
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = n
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i: int in n:
		var at: Vector3
		if i % 3 == 0:  # off the pour
			at = film.line_at(rng.randf() * 44.0) + Vector3(rng.randf_range(-2.0, 2.0), 0.2, rng.randf_range(-2.0, 2.0))
		elif i % 3 == 1:  # out of the furnace
			at = AnvilFinish.FURNACE + Vector3(rng.randf_range(-9.0, 9.0), rng.randf_range(1.0, 14.0), rng.randf_range(-3.0, 10.0))
		else:  # on the wind over the yard
			at = Vector3(rng.randf_range(-38.0, 34.0), rng.randf_range(-1.0, 6.0), rng.randf_range(-20.0, 46.0))
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf_range(5.0, 9.0), rng.randf_range(0.05, 0.11), rng.randf()))
	embers = MultiMeshInstance3D.new()
	embers.name = "Embers"
	embers.multimesh = mm
	embers.material_override = ember_mat
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	embers.custom_aabb = AABB(Vector3(-60, -5, -60), Vector3(130, 50, 130))
	film.site().add_child(embers)
	# The furnaces' red over the whole yard, before.
	red = OmniLight3D.new()
	red.name = "WorksGlow"
	red.light_color = Color(1.0, 0.3, 0.09)
	red.omni_range = 58.0
	red.omni_attenuation = 1.1
	red.position = AnvilFinish.FURNACE + Vector3(5.0, 9.0, 15.0)
	film.site().add_child(red)


func _lid() -> void:
	var c: Dictionary = film.cfg["lid"]
	var sm := SphereMesh.new()
	sm.radius = LID_R
	sm.height = LID_R * 2.0
	sm.radial_segments = 32
	sm.rings = 16
	lid_mat = ShaderMaterial.new()
	lid_mat.shader = LID
	lid_mat.render_priority = -5  # behind the plumes and the birds, over the sky and its worlds
	lid_mat.set_shader_parameter("rip_at", Vector2(c["rip_at"][0], c["rip_at"][1]))
	lid_mat.set_shader_parameter("rip_dir", Vector2(c["rip_dir"][0], c["rip_dir"][1]).normalized())
	lid_mat.set_shader_parameter("fine", 0.0 if film.low else 1.0)
	lid = MeshInstance3D.new()
	lid.name = "SmokeLid"
	lid.mesh = sm
	lid.material_override = lid_mat
	lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	film.site().add_child(lid)


## How far the lid has torn open at second `t` (0..1).
func opened(t: float) -> float:
	var o: Array = (film.cfg["lid"] as Dictionary)["open"]
	var u: float = clampf((t - float(o[0])) / (float(o[1]) - float(o[0])), 0.0, 1.0)
	return u * u * (2.0 - u)


## After the sky and the camera are set for this second.
func apply(t: float) -> void:
	var open: float = opened(t)
	var fog: Color = film.air_colour()
	var air := Vector3(fog.r, fog.g, fog.b)
	if plume:
		plume.set_shader_parameter("clock", t)
		plume.set_shader_parameter("air_col", air)
		plume.set_shader_parameter("sun_view", film.sun_in_view())
		plume.set_shader_parameter("lit_col", Vector3(0.12, 0.088, 0.075).lerp(Vector3(0.4, 0.3, 0.25), open))
		(film.site().get_node("Smoke") as Node3D).visible = t < 32.5
	if ember_mat:
		var o: Array = (film.cfg["embers"] as Dictionary)["out"]
		var a: float = 1.0 - smoothstep(float(o[0]), float(o[1]), t)
		ember_mat.set_shader_parameter("clock", t + 40.0)
		ember_mat.set_shader_parameter("amount", a)
		embers.visible = a > 0.01
		red.light_energy = 5.0 * (1.0 - smoothstep(9.0, 17.5, t)) * (0.95 + 0.05 * sin(t * 0.9))
		red.visible = red.light_energy > 0.02
	if lid:
		lid.visible = open < 0.999
		lid.position = film.site().global_transform.affine_inverse() * film.camera.global_position
		lid_mat.set_shader_parameter("clock", t)
		lid_mat.set_shader_parameter("open", open)
		lid_mat.set_shader_parameter("air_col", air)
		lid_mat.set_shader_parameter("sun_dir", film.sun_in_site())
		lid_mat.set_shader_parameter("glow", 1.0 - 0.85 * smoothstep(17.5, 22.5, t))

extends Node3D
## One block of clear ice with a frozen moment in it (ice_blocks.gd says where; ice_moment.gd is what is
## inside). Its frame: y up, the floor of the scene at y = 0, +Z towards the snowcat trail.
## melt 0..1 is how much of the ice is gone; let_go() then runs the moment to its end.

const Moment := preload("res://planet/planets/rime/fun/ice_moment.gd")
const SHELL := preload("res://planet/planets/rime/fun/ice_block_shell.gdshader")
const SIZE := 1.25  # the scenes are built life-size; Lumi is round and stands in front, so a little larger
const CUBE := [-1.0, -0.965, -0.92, -0.865, -0.8, -0.6, -0.36, -0.12, 0.12, 0.36, 0.6, 0.8, 0.865, 0.92, 0.965, 1.0]

var moment: Moment
var half := Vector3.ONE
var melt: float = 0.0
var open_: bool = false       # the ice is gone
var time: float = 0.0         # seconds into the moment

var _walls: Array[MeshInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _body: StaticBody3D
var _drops: CPUParticles3D
var _breath: CPUParticles3D
var _wet: MeshInstance3D
var _belly := Vector3(0.0, 0.5, 1.0)
var _warmth: float = 0.0

static var _cube: ArrayMesh
static var _drop_mesh: Mesh
static var _breath_mesh: Mesh
static var _wet_mat: StandardMaterial3D


## foot: how high the snow lies round the block, asked for a place (x, z) in its own frame.
func stand(p_moment: Moment, gone: bool, p_melt: float, foot: Callable) -> void:
	visible = false
	moment = p_moment
	moment.build()
	half = moment.half * SIZE
	moment.scale = Vector3.ONE * SIZE
	add_child(moment)
	_make_snow(foot)
	_body = StaticBody3D.new()
	_body.name = "Solid"
	_body.collision_layer = PhysLayers.WORLD
	_body.collision_mask = 0
	add_child(_body)
	if gone:
		open_ = true
		melt = 1.0
		time = moment.length
		moment.pose(time)
		_solid()
		return
	melt = p_melt
	moment.pose(0.0)
	_make_ice()
	_solid()
	set_melt(melt)


## Makes the next part that is still missing, one a frame; the block shows itself when it is whole.
func work() -> void:
	visible = not moment.work()


## The middle of the near wall where he leans, for his place at p (world): on the block's side, belly high.
func wall_at(p: Vector3) -> Vector3:
	var l: Vector3 = global_transform.affine_inverse() * p
	var q := Vector3(clampf(l.x, -half.x + 0.15, half.x - 0.15), 0.0, clampf(l.z, -half.z + 0.15, half.z - 0.15))
	if absf(l.x) / half.x > absf(l.z) / half.z:
		q.x = signf(l.x) * half.x
	else:
		q.z = signf(l.z) * half.z
	return q


func lean_at(wall: Vector3) -> void:
	_belly = wall + Vector3(0, 0.48, 0)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("belly", _belly)
	if _breath != null:
		_breath.position = _belly * Vector3(1.04, 1.0, 1.04)


func set_melt(m: float) -> void:
	melt = clampf(m, 0.0, 1.0)
	for mat: ShaderMaterial in _mats:
		mat.set_shader_parameter("melt", melt)
	if _wet != null:
		var w: float = smoothstep(0.02, 0.8, melt)
		_wet.visible = w > 0.0
		_wet.scale = Vector3(half.x * (0.7 + 0.55 * w), 1.0, half.z * (0.7 + 0.55 * w))


## 0..1: he leans on it now.
func set_warmth(w: float) -> void:
	if is_equal_approx(w, _warmth):
		return
	_warmth = w
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("warmth", w)
	if _drops != null:
		_drops.emitting = w > 0.3
		_breath.emitting = w > 0.3


## The ice is gone: what stays solid is the scene itself, and it has its last few seconds to go.
func let_go() -> void:
	open_ = true
	time = 0.0
	for w: MeshInstance3D in _walls:
		w.queue_free()
	_walls.clear()
	_mats.clear()
	_drops.emitting = false
	_breath.emitting = false
	_solid()


## Runs the moment on. Returns the sounds that are due.
func run(delta: float) -> Array[Array]:
	var due: Array[Array] = []
	if time >= moment.length:
		return due
	var before: float = time
	time = minf(time + delta, moment.length)
	moment.pose(time)
	for c: Array in moment.cues:
		if float(c[0]) > before and float(c[0]) <= time:
			due.append(c)
	return due


func running() -> bool:
	return open_ and time < moment.length


func _solid() -> void:
	for ch: Node in _body.get_children():
		ch.free()
	var boxes: Array = moment.solids if open_ else [[Vector3(0, half.y, 0), half * 2.0 - Vector3(0.12, 0, 0.12)]]
	for b: Array in boxes:
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		var k: float = SIZE if open_ else 1.0
		box.size = (b[1] as Vector3) * k
		cs.shape = box
		cs.position = (b[0] as Vector3) * k
		_body.add_child(cs)


func _make_ice() -> void:
	for far: bool in [true, false]:
		var m := ShaderMaterial.new()
		m.shader = SHELL if not far else _far_shader()
		m.render_priority = -1 if far else 1
		m.set_shader_parameter("far_side", far)
		m.set_shader_parameter("half_m", half)
		m.set_shader_parameter("seed", float(absi(hash(moment.id)) % 97) * 0.37)
		var w := MeshInstance3D.new()
		w.name = "FarWalls" if far else "NearWalls"
		w.mesh = _unit_cube()
		w.material_override = m
		w.custom_aabb = AABB(Vector3(-half.x - 0.2, -0.2, -half.z - 0.2), half * 2.0 + Vector3(0.4, 0.4, 0.4))
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(w)
		_walls.append(w)
		_mats.append(m)
	_wet = MeshInstance3D.new()
	_wet.name = "Wet"
	_wet.mesh = KitMesh.cached("rime_moment:wet", func() -> Mesh:
		var d := CylinderMesh.new()
		d.top_radius = 1.0
		d.bottom_radius = 1.0
		d.height = 0.004
		d.radial_segments = 40
		d.rings = 0
		return d) as Mesh
	_wet.material_override = _wet_look()
	_wet.position.y = 0.006
	_wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wet)
	_make_drops()


static var _far: Shader

## The same shader turned inside out (culling is no uniform).
static func _far_shader() -> Shader:
	if _far == null:
		_far = Shader.new()
		_far.code = SHELL.code.replace("cull_back", "cull_front")
	return _far


static func _wet_look() -> StandardMaterial3D:
	if _wet_mat == null:
		_wet_mat = StandardMaterial3D.new()
		_wet_mat.resource_name = "rime_moment_wet"
		_wet_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.7, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.42), Color(1, 1, 1, 0.34), Color(1, 1, 1, 0.0)])
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		_wet_mat.albedo_texture = gt
		_wet_mat.uv1_scale = Vector3(2.0, 2.0, 1.0)   # a cylinder's caps lie in the lower half of its texture
		_wet_mat.uv1_offset = Vector3(0.0, -1.0, 0.0)
		_wet_mat.albedo_color = Color(0.42, 0.60, 0.72)
		_wet_mat.roughness = 0.12
	return _wet_mat


## Every wall of the unit cube as a grid, closer at its edges: the shader rounds them.
static func _unit_cube() -> ArrayMesh:
	if _cube != null:
		return _cube
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	var n: int = CUBE.size()
	for axis: int in 3:
		for s: float in [-1.0, 1.0]:
			var base: int = v.size()
			for j: int in n:
				for i: int in n:
					var p := Vector3.ZERO
					p[axis] = s
					p[(axis + 1) % 3] = CUBE[i]
					p[(axis + 2) % 3] = CUBE[j]
					v.append(p)
			for j: int in n - 1:
				for i: int in n - 1:
					var q: int = base + j * n + i
					if s > 0.0:
						idx.append_array([q, q + n + 1, q + 1, q, q + n, q + n + 1])
					else:
						idx.append_array([q, q + 1, q + n + 1, q, q + n + 1, q + n])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = v  # any: the shader makes them
	arr[Mesh.ARRAY_INDEX] = idx
	_cube = ArrayMesh.new()
	_cube.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _cube


## The snow the scene stands on: level under it, a low lip where the ice kept the wind off, then down to
## the ground.
func _make_snow(foot: Callable) -> void:
	const RING := 44
	var noise := FastNoiseLite.new()
	noise.seed = hash(moment.id)
	noise.frequency = 0.55
	var rows: Array[PackedVector3Array] = []
	for r: int in 6:
		rows.append(PackedVector3Array())
	for k: int in RING + 1:
		var a: float = TAU * (k % RING) / RING
		# A rounded rectangle a little wider than the ice.
		var c := Vector2(cos(a), sin(a))
		var p: float = pow(pow(absf(c.x), 4.0) + pow(absf(c.y), 4.0), -0.25)
		var out := Vector2(c.x * p * (half.x + 0.06), c.y * p * (half.z + 0.06))
		var dir: Vector2 = out.normalized()
		var n: float = noise.get_noise_2dv(c * 2.4)
		rows[0].append(Vector3.ZERO)
		rows[1].append(Vector3(out.x * 0.9, 0.0, out.y * 0.9))
		rows[2].append(Vector3(out.x, 0.035 + 0.05 * n, out.y))
		var q: Vector2 = out + dir * (0.26 + 0.12 * n)
		rows[3].append(Vector3(q.x, 0.10 + 0.13 * n, q.y))
		q = out + dir * (0.62 + 0.2 * n)
		rows[4].append(Vector3(q.x, minf(0.05 + 0.05 * n, 0.5 * float(foot.call(q)) + 0.06), q.y))
		q = out + dir * (1.25 + 0.3 * n)
		rows[5].append(Vector3(q.x, float(foot.call(q)) - 0.12, q.y))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for r: int in 5:
		for k: int in RING:
			for v: Vector3 in ([rows[r][k], rows[r + 1][k], rows[r + 1][k + 1]] if r == 0 else [rows[r][k], rows[r + 1][k], rows[r + 1][k + 1], rows[r][k], rows[r + 1][k + 1], rows[r][k + 1]]):
				st.set_uv(Vector2(v.x, v.z) * 0.25)
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Snow"
	mi.mesh = st.commit()
	mi.material_override = KitMat.snow()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "Floor"
	body.collision_layer = PhysLayers.WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = mi.mesh.create_trimesh_shape()
	(cs.shape as ConcavePolygonShape3D).backface_collision = true
	body.add_child(cs)
	add_child(body)


func _make_drops() -> void:
	if _drop_mesh == null:
		var s := SphereMesh.new()
		s.radius = 0.014
		s.height = 0.045
		s.radial_segments = 6
		s.rings = 4
		var m := StandardMaterial3D.new()
		m.resource_name = "rime_moment_drop"
		m.albedo_color = Color(0.72, 0.86, 0.94)
		m.roughness = 0.1
		m.metallic_specular = 0.7
		s.material = m
		_drop_mesh = s
		var q := QuadMesh.new()
		q.size = Vector2.ONE * 0.4
		var b := StandardMaterial3D.new()
		b.resource_name = "rime_moment_breath"
		b.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		b.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		b.vertex_color_use_as_albedo = true
		b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.6))
		g.set_color(1, Color(1, 1, 1, 0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(1.0, 0.5)
		b.albedo_texture = gt
		b.albedo_color = Color(0.92, 0.96, 1.0, 0.34)
		b.render_priority = 2
		q.material = b
		_breath_mesh = q
	_drops = CPUParticles3D.new()
	_drops.name = "Drops"
	_drops.mesh = _drop_mesh
	_drops.amount = 22
	_drops.lifetime = 0.65
	_drops.local_coords = true
	_drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_drops.emission_box_extents = Vector3(half.x * 0.92, half.y * 0.35, half.z * 0.92)
	_drops.position.y = half.y * 1.1
	_drops.direction = Vector3.DOWN
	_drops.spread = 0.0
	_drops.gravity = Vector3(0, -7.0, 0)
	_drops.initial_velocity_min = 0.0
	_drops.initial_velocity_max = 0.3
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.emitting = false
	add_child(_drops)
	_breath = CPUParticles3D.new()
	_breath.name = "Breath"
	_breath.mesh = _breath_mesh
	_breath.amount = 10
	_breath.lifetime = 2.6
	_breath.local_coords = true
	_breath.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_breath.emission_sphere_radius = 0.16
	_breath.direction = Vector3.UP
	_breath.spread = 14.0
	_breath.gravity = Vector3(0, 0.12, 0)
	_breath.initial_velocity_min = 0.2
	_breath.initial_velocity_max = 0.4
	_breath.scale_amount_min = 0.7
	_breath.scale_amount_max = 1.5
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	_breath.color_ramp = fade
	_breath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_breath.emitting = false
	add_child(_breath)

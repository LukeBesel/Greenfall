extends WakeAct
## A small old bell on a post by the landmark rings three times, the last one late. Each stroke sends
## a soft shiver outward: rings on open water, dust, snow or crumbs lifting off dry ground, loose
## trash hopping a few centimetres, the grass leaning. The bell and its post stay.
## opts: "rings" [seconds], "reach" metres, "speed" metres a second, "size" of the bell, "dust" "#rrggbb",
## "pitch"; "at" [x, y, z] from the foot with "post": false hangs it on the landmark's own wall instead.

const STAYS: bool = true
const Ground := preload("res://planet/sites/wake/wake_ground.gd")
const RINGS: Array[float] = [0.7, 2.3, 4.9]
const TAIL_S: float = 3.2
const SWING_S: float = 1.5       # one swing there and back
const SWING_A: float = 0.52
const HANG := Vector3(0.62, 2.74, 0)
const HOP_S: float = 0.3
const HOP_M: float = 0.05
const HOP_PIECES: int = 48
const HOP_VOL: float = 1.2       # heavier junk stays put
const PUFFS: int = 150
const CRUMBS: int = 150
const SPOKES: int = 56
const CIRCLES: int = 16

const BRONZE := "shader_type spatial;
varying vec3 at;
float h(vec3 p) { p = fract(p * 0.3183 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { at = VERTEX; }
void fragment() {
	float runs = n(vec3(at.x * 22.0, at.y * 5.0, at.z * 22.0)) * 0.6 + n(at * 34.0) * 0.25 + n(at * 90.0) * 0.15;
	float green = smoothstep(0.42, 0.86, runs + 0.16 * smoothstep(-0.45, -0.2, at.y));
	float worn = smoothstep(-0.66, -0.71, at.y);
	green *= 1.0 - 0.8 * worn;
	ALBEDO = mix(mix(vec3(0.33, 0.2, 0.095), vec3(0.55, 0.37, 0.17), worn), vec3(0.17, 0.26, 0.2), green * 0.8);
	ALBEDO *= 0.75 + 0.5 * n(at * 11.0);
	METALLIC = mix(0.75, 0.1, green);
	ROUGHNESS = mix(0.42, 0.85, green);
}"

## The sky lies on a wave's near face and leaves its back dark: that is all a ripple is.
const RIPPLE := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 front = vec3(-1.0);
uniform vec3 sky = vec3(0.5);
uniform float reach = 20.0;
varying vec3 at;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void vertex() { at = VERTEX; }
void fragment() {
	float r = length(at.xz) + (n(at.xz * 0.35) - 0.5) * 1.1;
	float s = 0.0;
	for (int i = 0; i < 3; i++) {
		if (front[i] <= 0.0) { continue; }
		float d = r - front[i];
		float wide = 1.1 + front[i] * 0.07;
		float fade = (1.0 - smoothstep(reach * 0.45, reach * 1.05, front[i])) * smoothstep(0.0, 2.0, front[i]);
		s += sin(d * (5.6 - front[i] * 0.1)) * exp(-d * d / (wide * wide)) * fade;
	}
	float broken = smoothstep(0.2, 0.62, n(at.xz * vec2(0.7, 0.9) + 7.0)) * (0.65 + 0.35 * n(at.xz * 3.1));
	s *= broken * COLOR.a;
	ALBEDO = s > 0.0 ? sky : sky * 0.05;
	ALPHA = clamp(abs(s) * (s > 0.0 ? 0.55 : 0.42), 0.0, 0.5);
}"

## Both kinds of fleck wait unseen where they lie until the shiver passes under them.
const FLECK := "shader_type spatial;
render_mode %s cull_disabled, shadows_disabled;
uniform vec3 front = vec3(-1.0);
uniform float speed = 6.5;
uniform float reach = 20.0;
uniform vec4 tint : source_color = vec4(0.7, 0.6, 0.45, 1.0);
varying float seen;
varying float rnd;
void vertex() {
	rnd = INSTANCE_CUSTOM.y;
	seen = 0.0;
	float lift = 0.0;
	float gone = 0.0;
	float last = %s;
	for (int i = 0; i < 3; i++) {
		if (front[i] <= 0.0) { continue; }
		float u = (front[i] - INSTANCE_CUSTOM.x) / speed / (last * (0.75 + 0.5 * rnd));
		if (u > 0.0 && u < 1.0) {
			float k = 1.0 - INSTANCE_CUSTOM.x / reach * 0.7;
			%s
		}
	}
	%s
}
%s"
const PUFF_RISE := "seen = max(seen, smoothstep(0.0, 0.22, u) * (1.0 - smoothstep(0.3, 1.0, u)) * k); lift = 0.16 + 0.34 * sqrt(u) * k; gone = u;"
const PUFF_POSE := "float size = 0.45 + 0.75 * gone;
	vec3 at = (MODEL_MATRIX * vec4(0.0, lift, 0.0, 1.0)).xyz;
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(VERTEX.x * size * 1.5, VERTEX.y * size, 0.0) * step(0.001, seen);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(at), 0.0)).xyz);
	MODELVIEW_MATRIX = mat4(1.0);
	MODELVIEW_NORMAL_MATRIX = mat3(1.0);"
const PUFF_DRAW := "float h(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1,0)), f.x), mix(h(i + vec2(0,1)), h(i + vec2(1,1)), f.x), f.y); }
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float body = (1.0 - smoothstep(0.1, 1.0, d)) * (1.0 - smoothstep(0.55, 0.85, UV.y)) * (0.35 + 0.9 * n(UV * 4.0 + rnd * 40.0));
	ALBEDO = tint.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	ALPHA = clamp(body * seen * 0.55, 0.0, 0.42);
}"
const CRUMB_RISE := "seen = 1.0; lift = max(lift, (0.1 + 0.16 * rnd) * 4.0 * u * (1.0 - u) * k); gone = u;"
const CRUMB_POSE := "float turn = gone * (4.0 + 5.0 * rnd);
	VERTEX.yz = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.yz;
	VERTEX = VERTEX * seen * smoothstep(0.0, 0.12, gone) * (1.0 - smoothstep(0.8, 1.0, gone)) + vec3(0.0, lift, 0.0);"
const CRUMB_DRAW := "void fragment() { ALBEDO = tint.rgb * (0.55 + 0.7 * rnd); ROUGHNESS = 0.95; SPECULAR = 0.1; }"

var _swing: Node3D
var _tongue: Node3D
var _rings: Array[float] = []
var _rung: int = 0
var _reach: float = 20.0
var _speed: float = 6.5
var _from := Vector3.ZERO        # the ground under the bell
var _mats: Array[ShaderMaterial] = []
var _front := Vector3(-1, -1, -1)
var _job: int = 0                # building steps left to do, a few a frame
var _wet: Array[PackedVector3Array] = []
var _wet_a: Array[PackedFloat32Array] = []
var _puff: MultiMesh
var _crumb: MultiMesh
var _rng := RandomNumberGenerator.new()
var _hops: Array[Vector2] = []   # x piece, y metres from the bell
var _view: SphereJunkView
var _leaned: bool = false


func begin() -> void:
	_plan()
	_stand()
	_flecks()
	_find_junk()
	sound("groan", _swing.global_position, 1.9, -20.0)


func rest() -> void:
	_plan()
	_stand()


func seconds() -> float:
	return (_rings[-1] if not _rings.is_empty() else RINGS[-1]) + TAIL_S


func _plan() -> void:
	_rng.seed = 90 + site
	_rings.clear()
	for r: Variant in opt("rings", RINGS):
		_rings.append(float(r))
	_rings.resize(mini(_rings.size(), 3))
	_reach = float(opt("reach", 20.0))
	_speed = float(opt("speed", 6.5))


func step(dt: float) -> void:
	_build_step()
	while _rung < _rings.size() and t >= _rings[_rung]:
		var last: bool = _rung == _rings.size() - 1
		var pitch: float = float(opt("pitch", 1.0)) * (0.98 if last else 1.0)
		var db: float = [-5.0, -7.0, -4.0][_rung]
		if not sound("wake_bell", _swing.global_position, pitch, db) and not sound("tidewell_bell", _swing.global_position, pitch * 0.92, db):
			sound("chime", _swing.global_position, pitch * 0.5, db)
		_rung += 1
	var still: float = 1.0 - smoothstep(seconds() - 1.6, seconds() - 0.1, t)
	_swing.rotation.z = _angle(t) * still
	_tongue.rotation.z = (_angle(t - 0.13) * 1.35 - _angle(t)) * still
	for i: int in 3:
		_front[i] = (t - _rings[i]) * _speed if i < _rings.size() and t > _rings[i] and (t - _rings[i]) * _speed < _reach * 1.5 else -1.0
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("front", _front)
	_hop(dt)
	_lean()


## The bell is set swinging a quarter swing before each stroke, so the clapper meets it at its widest.
func _angle(at: float) -> float:
	var a: float = 0.0
	for i: int in _rings.size():
		var s: float = at - _rings[i] + SWING_S * 0.25
		if s > 0.0:
			a += SWING_A * (1.0 if i != 1 else 0.7) * exp(-s * 0.75) * sin(TAU * s / SWING_S) * smoothstep(0.0, 0.3, s)
	return a


# --- The bell -----------------------------------------------------------------------------------

func _stand() -> void:
	var size: float = float(opt("size", clampf(tall() / 14.0, 1.1, 1.5)))
	var post: bool = bool(opt("post", true))
	var root := Node3D.new()
	add_child(root)
	if opts.has("at"):
		var at: Array = opts["at"]
		root.position = Vector3(float(at[0]), float(at[1]), float(at[2]))
		root.rotation.y = deg_to_rad(float(opt("yaw", 0.0)))
		if not post:
			root.position.y -= HANG.y * size
	else:
		root.global_transform = facing(_spot(), pad())
	root.scale = Vector3.ONE * size
	_from = Ground.floor_at(self, root.global_transform * Vector3(HANG.x, 0, 0))["pos"]
	var frame := MeshInstance3D.new()
	frame.mesh = KitMesh.cached("wake:bellpost:%s" % post, _frame_mesh.bind(post)) as Mesh
	KitMat.apply(frame, "repaired", true)
	root.add_child(frame)
	_swing = Node3D.new()
	_swing.position = HANG
	root.add_child(_swing)
	var bell := MeshInstance3D.new()
	bell.mesh = KitMesh.cached("wake:bell", _bell_mesh) as Mesh
	KitMat.apply(bell, "repaired", true)
	var bronze := ShaderMaterial.new()
	bronze.shader = _shader(BRONZE)
	for s: int in bell.mesh.get_surface_count():
		if (bell.mesh as ArrayMesh).surface_get_name(s) == "bronze":
			bell.set_surface_override_material(s, bronze)
	_swing.add_child(bell)
	_tongue = Node3D.new()
	_tongue.position = Vector3(0, -0.24, 0)
	_swing.add_child(_tongue)
	var clapper := MeshInstance3D.new()
	clapper.mesh = KitMesh.cached("wake:clapper", _clapper_mesh) as Mesh
	KitMat.apply(clapper, "repaired", true)
	_tongue.add_child(clapper)
	for g: MeshInstance3D in [frame, bell, clapper]:
		g.visibility_range_end = 160.0


## A dry, open place at the landmark's front corner, out of the way between it and the pad.
func _spot() -> Vector3:
	var mid: Vector3 = Ground.heart(self)
	var first := Vector3.ZERO
	var from: float = float(opt("angle", 42.0))
	for out: float in [5.4, 4.6, 6.4, 3.8, 7.6, 9.0]:
		for deg: float in [from, -from, from + 22.0, -from - 22.0, from + 45.0, -from - 45.0]:
			var f: Dictionary = Ground.floor_at(self, mid + Ground.way(self, deg) * out)
			var p: Vector3 = f["pos"]
			if first == Vector3.ZERO:
				first = p
			if f["water"] or absf((p - foot).dot(up)) > 1.6:
				continue
			var edge: bool = false
			for q: Vector3 in [Vector3(0.6, 0, 0), Vector3(-0.6, 0, 0), Vector3(0, 0, 0.6), Vector3(0, 0, -0.6)]:
				var n: Dictionary = Ground.floor_at(self, p + global_basis * q)
				edge = edge or n["water"] or absf(((n["pos"] as Vector3) - p).dot(up)) > 0.3
			if not edge and Ground.is_free(self, p, 0.8, 3.2):
				return p
	return first


static func _frame_mesh(post: bool) -> Mesh:
	var b := KitMesh.Builder.new(311, {}, "repaired")
	var iron := "paint:#33302d"
	var oak := "wood:#6a5138"
	var arm_y: float = HANG.y + 0.24
	if post:
		for k: int in 7:  # stones packed round the foot
			var a: float = TAU * k / 7.0 + 0.2 * sin(k * 2.1)
			b.add("concrete", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a * 2.0).scaled(Vector3.ONE * (0.15 + 0.035 * sin(k * 3.3))), Vector3(cos(a) * 0.23, -0.02, sin(a) * 0.23)))
		b.box(oak, Vector3(0.2, 3.32, 0.2), KitMesh.xf(Vector3(0, 1.58, 0)), 0.028, 2)
		for y: float in [0.42, 2.42]:
			b.box(iron, Vector3(0.225, 0.07, 0.225), KitMesh.xf(Vector3(0, y, 0)), 0.012)
	else:
		b.box(iron, Vector3(0.05, 0.9, 0.26), KitMesh.xf(Vector3(-0.02, arm_y - 0.25, 0)), 0.012)
	# The arm, and the brace under it with its curl.
	b.box(oak, Vector3(1.2, 0.13, 0.15), KitMesh.xf(Vector3(0.46, arm_y, 0)), 0.022, 2)
	b.box(iron, Vector3(0.05, 0.17, 0.19), KitMesh.xf(Vector3(0.92, arm_y, 0)), 0.01)
	var curve := PackedVector3Array()
	for k: int in 11:
		var u: float = k / 10.0
		curve.append(Vector3(0.1 + 0.3 * u * u, lerpf(2.02, arm_y - 0.07, sqrt(u)), 0))
	b.tube(iron, curve, 0.021, 7)
	var curl := PackedVector3Array()
	for k: int in 15:
		var a: float = PI + TAU * 1.15 * k / 14.0
		var r: float = lerpf(0.1, 0.03, k / 14.0)
		curl.append(Vector3(0.24 + cos(a) * r, 2.62 + sin(a) * r, 0))
	b.tube(iron, curl, 0.014, 6)
	# The fork the yoke turns in.
	for z: float in [-0.15, 0.15]:
		b.box(iron, Vector3(0.07, 0.3, 0.024), KitMesh.xf(Vector3(HANG.x, HANG.y + 0.08, z)), 0.008)
		b.add("dark_steel", KitMesh.bolt(0.03, 0.03), KitMesh.xf(Vector3(HANG.x, HANG.y, z + signf(z) * 0.01), Vector3(signf(z) * 90.0, 0, 0)))
	# Two boards for a roof, and the ridge over their joint.
	for s: float in [-1.0, 1.0]:
		for k: int in 3:
			b.box("wood:#5b4836" if k % 2 == 0 else "wood:#685442", Vector3(0.45, 0.035, 0.185), KitMesh.xf(Vector3(0.0 + k * 0.42, arm_y + 0.17 + 0.012 * sin(k * 5.0 + s), s * 0.105), Vector3(s * 32.0, 0, 1.2 * sin(k * 3.0 + s))), 0.01)
	b.rod(iron, Vector3(-0.24, arm_y + 0.235, 0), Vector3(1.08, arm_y + 0.235, 0), 0.026, 8)
	return b.commit(null, true)


static func _bell_mesh() -> Mesh:
	var b := KitMesh.Builder.new(312, {}, "repaired")
	var p := PackedVector3Array()
	for v: Vector2 in [Vector2(0.0, -0.2), Vector2(0.1, -0.21), Vector2(0.155, -0.28), Vector2(0.18, -0.42), Vector2(0.225, -0.56), Vector2(0.3, -0.69),
			Vector2(0.335, -0.725), Vector2(0.35, -0.715), Vector2(0.345, -0.685), Vector2(0.3, -0.625), Vector2(0.256, -0.55), Vector2(0.23, -0.46), Vector2(0.216, -0.36), Vector2(0.208, -0.27),
			Vector2(0.186, -0.2), Vector2(0.135, -0.155), Vector2(0.06, -0.135), Vector2(0.0, -0.13)]:
		p.append(Vector3(v.x, v.y, 0))
	b.add("bronze", KitMesh.lathe(p, 32))
	for q: Array in [[0.213, -0.3, 0.007], [0.217, -0.325, 0.005], [0.292, -0.6, 0.008], [0.28, -0.575, 0.005]]:
		var c := PackedVector3Array()
		for k: int in 33:
			c.append(Vector3(cos(TAU * k / 32.0) * float(q[0]), float(q[1]), sin(TAU * k / 32.0) * float(q[0])))
		b.tube("bronze", c, float(q[2]), 5)
	for x: float in [-0.045, 0.045]:  # the ears it hangs by
		b.tube("bronze", PackedVector3Array([Vector3(x, -0.15, -0.05), Vector3(x, -0.05, -0.045), Vector3(x, -0.05, 0.045), Vector3(x, -0.15, 0.05)]), 0.018, 7, 0.03)
	b.box("wood:#5a4330", Vector3(0.36, 0.11, 0.12), KitMesh.xf(Vector3(0, 0.0, 0)), 0.024, 2)
	for x: float in [-0.11, 0.11]:
		b.box("paint:#33302d", Vector3(0.035, 0.13, 0.135), KitMesh.xf(Vector3(x, -0.005, 0)), 0.008)
	b.rod("dark_steel", Vector3(0, 0, -0.17), Vector3(0, 0, 0.17), 0.02, 8)
	return b.commit(null, true)


static func _clapper_mesh() -> Mesh:
	var b := KitMesh.Builder.new(313, {}, "repaired")
	b.rod("dark_steel", Vector3.ZERO, Vector3(0, -0.42, 0), 0.014, 6)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.5, 0), Vector3(0.035, -0.485, 0), Vector3(0.052, -0.45, 0), Vector3(0.036, -0.41, 0), Vector3(0, -0.4, 0)]), 12))
	b.tube("paint:#b29a6c", PackedVector3Array([Vector3(0, -0.49, 0), Vector3(0.008, -0.65, 0.004), Vector3(-0.006, -0.82, 0), Vector3(0.004, -0.98, 0.003)]), 0.011, 6)
	for y: float in [-0.8, -0.97]:
		b.add("paint:#a58d60", KitMesh.pebble(1), Transform3D(Basis.from_scale(Vector3.ONE * 0.028), Vector3(0, y, 0)))
	return b.commit()


static var _shaders: Dictionary = {}


static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]


# --- What the stroke stirs ----------------------------------------------------------------------

func _flecks() -> void:
	var g: Dictionary = Ground.colours()
	var pale: Color = Ground.colour((g.get("far", {}) as Dictionary).get("clean"), Color(0.62, 0.55, 0.42))
	var dust: Color = Ground.colour(opt("dust", null), pale.lerp(Color(0.92, 0.88, 0.82), 0.5))  # raised dust is paler than where it lay
	var green: Color = Ground.colour(g.get("moss"), Color(0.34, 0.38, 0.17))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_puff = _swarm(quad, PUFFS, _shader(FLECK % ["depth_draw_never,", "1.5", PUFF_RISE, PUFF_POSE, PUFF_DRAW]), dust)
	var blade := PrismMesh.new()  # a bent crumb: a dry leaf, a blade of grass, a flake
	blade.size = Vector3(0.035, 0.075, 0.006)
	var snow: bool = float(g.get("ice", 0.0)) > 0.5
	_crumb = _swarm(blade, CRUMBS, _shader(FLECK % ["", "0.55", CRUMB_RISE, CRUMB_POSE, CRUMB_DRAW]), pale if snow else dust.lerp(green, 0.65).darkened(0.1))
	_job = CIRCLES + 10


func _swarm(mesh: Mesh, n: int, shader: Shader, tint: Color) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	for i: int in n:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		mm.set_instance_custom_data(i, Color(9999.0, 0, 0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = _material(shader)
	(node.material_override as ShaderMaterial).set_shader_parameter("tint", tint)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -_reach, Vector3.ONE * _reach * 2.0)
	add_child(node)
	node.global_transform = Transform3D(global_basis, _from)
	return mm


func _material(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("reach", _reach)
	m.set_shader_parameter("speed", _speed)
	m.render_priority = 2  # after the water, which would paint over it
	_mats.append(m)
	return m


## One circle of the water's net or a tenth of the flecks a frame. All of it is ready before the
## first stroke has gone far.
func _build_step() -> void:
	if _job <= 0:
		return
	_job -= 1
	if _job >= CIRCLES:
		var k: int = _job - CIRCLES
		for i: int in range(k, PUFFS, 10):
			_lay(_puff, i, Vector3.ONE)
		for i: int in range(k, CRUMBS, 10):
			_lay(_crumb, i, Vector3.ONE * _rng.randf_range(1.0, 2.0))
		return
	var ring := PackedVector3Array()
	var wet := PackedFloat32Array()
	var r: float = _reach * float(_wet.size()) / float(CIRCLES - 1)
	for j: int in SPOKES:
		var p: Vector3 = _from + Ground.way(self, 360.0 * j / SPOKES) * maxf(r, 0.05)
		var water: bool = Ground.is_water(self, p)
		ring.append(Ground.surface(self, p) + up * 0.11)
		wet.append((1.0 if water else 0.0) * (1.0 - smoothstep(0.75, 1.0, r / _reach)))
	_wet.append(ring)
	_wet_a.append(wet)
	if _job == 0:
		_lay_water()


func _lay(mm: MultiMesh, i: int, size: Vector3) -> void:
	var r: float = 1.2 + (_reach * 0.8 - 1.2) * sqrt(_rng.randf())
	var p: Vector3 = _from + Ground.way(self, _rng.randf() * 360.0) * r
	var f: Dictionary = Ground.floor_at(self, p)
	if f["water"]:
		return
	var home := Transform3D(global_basis, _from).affine_inverse()
	mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(size), home * (f["pos"] as Vector3)))
	mm.set_instance_custom_data(i, Color(r, _rng.randf(), 0, 0))


func _lay_water() -> void:
	var any: bool = false
	var home := Transform3D(global_basis, _from).affine_inverse()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in CIRCLES:
		for j: int in SPOKES:
			any = any or _wet_a[i][j] > 0.0
			st.set_color(Color(1, 1, 1, _wet_a[i][j]))
			st.add_vertex(home * _wet[i][j])
	if not any:
		return
	for i: int in CIRCLES - 1:
		for j: int in SPOKES:
			var a: int = i * SPOKES + j
			var b: int = i * SPOKES + (j + 1) % SPOKES
			if maxf(maxf(_wet_a[i][j], _wet_a[i + 1][j]), maxf(_wet_a[i][(j + 1) % SPOKES], _wet_a[i + 1][(j + 1) % SPOKES])) <= 0.0:
				continue
			for v: int in [a, b, a + SPOKES, b, b + SPOKES, a + SPOKES]:
				st.add_index(v)
	var node := MeshInstance3D.new()
	node.mesh = st.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m: ShaderMaterial = _material(_shader(RIPPLE))
	node.material_override = m
	var env: Environment = get_viewport().world_3d.environment
	var look: Dictionary = SphereWater.sky_params(env.sky.sky_material as ShaderMaterial if env and env.sky else null, get_viewport().get_camera_3d())
	if look.has("sky_hor"):
		var dim: float = 1.0 - float(look["sky_day"])  # at night the stars' light, or no wave would show
		m.set_shader_parameter("sky", (look["sky_hor"] as Vector3) * lerpf(0.85, 1.6, dim) + Vector3(0.05, 0.065, 0.075) * dim)
	add_child(node)
	node.global_transform = Transform3D(global_basis, _from)


## Loose junk near the bell, light enough to jump.
func _find_junk() -> void:
	var f: SphereField = world.get("field") as SphereField
	_view = world.get("view") as SphereJunkView
	if f == null or _view == null or Settings.reduced_motion:
		return
	for c: int in f.hexes_near(_from, 1):
		for pid: int in f.pieces_in(c):
			var far: float = f.piece_pos[pid].distance_to(_from)
			if far < _reach * 0.8 and f.piece_vol[pid] < HOP_VOL and pid < _view._where.size() and _view._where[pid] == 1:
				_hops.append(Vector2(pid, far))
	_hops.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	_hops.resize(mini(_hops.size(), HOP_PIECES))


## Only how a piece is drawn moves; the frame after its hop the view draws it where it lies.
func _hop(dt: float) -> void:
	for h: Vector2 in _hops:
		var pid: int = int(h.x)
		for i: int in 3:
			var s: float = (_front[i] - h.y) / _speed
			if _front[i] <= 0.0 or s < 0.0 or s > HOP_S + dt * 2.0:
				continue
			if pid >= _view._where.size() or _view._where[pid] == 0 or _view._rolls.has(pid) or _view._sinks.has(pid) or _view._jolts.has(pid):
				continue
			var u: float = clampf(s / HOP_S, 0.0, 1.0)
			var high: float = HOP_M * (1.0 - 0.6 * h.y / _reach) * 4.0 * u * (1.0 - u)
			if high <= 0.0005:
				_view._set_xf(pid)
				continue
			var xf: Transform3D = _view._xf(pid)
			xf.origin += up * high
			xf.basis = Basis(global_basis.x.normalized(), 0.8 * high * (1.0 if pid % 2 == 0 else -1.0)) * xf.basis
			_view._draw_at(_view._grp[pid] * 2 + _view._where[pid] - 1, _view._slot[pid], xf)


## The planted grass has one wind for all of it: it leans a little further while a stroke passes.
func _lean() -> void:
	var k: float = 0.0
	for r: float in _rings:
		if t > r:
			k = maxf(k, smoothstep(0.1, 0.6, t - r) * (1.0 - smoothstep(0.7, 2.4, t - r)))
	if k > 0.0 or _leaned:
		_wind(1.0 + 0.55 * k)
		_leaned = k > 0.0


static func _wind(to: float) -> void:
	for m: ShaderMaterial in [FloraKit._mat, FloraKit._mat_fade]:
		if m:
			m.set_shader_parameter("wind", to)


func done() -> bool:
	if t < seconds():
		return false
	_settle()
	return true


## Everything but the bell goes once the last ripple has.
func _settle() -> void:
	_swing.rotation = Vector3.ZERO
	_tongue.rotation = Vector3.ZERO
	for c: Node in get_children():
		if c is GeometryInstance3D:
			c.queue_free()
	_mats.clear()
	_calm()


func _calm() -> void:
	if _leaned:
		_wind(1.0)
		_leaned = false
	if is_instance_valid(_view):
		for h: Vector2 in _hops:
			_view._set_xf(int(h.x))
	_hops.clear()


func _exit_tree() -> void:
	_calm()

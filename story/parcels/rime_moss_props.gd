extends RefCounted
## What the pool at Thaw Springs is made of (rime_moss.gd): kelp, mossy stones, wet tubs, open pipes with the
## water in them, and the pool's surface. y = 0 is the ground, or the bed the plant stands on.
## Kelp and moss take a green front (`front`, metres from `edge`), so that one number spreads all of it.

const KELP_CODE: String = "
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec3 base : source_color = vec3(0.09, 0.11, 0.03);
uniform vec3 tip : source_color = vec3(0.36, 0.38, 0.1);
uniform float sway = 1.0;
uniform bool spread = false;
uniform vec2 edge = vec2(0.0);
uniform float front = 0.0;
varying vec4 vc;
void vertex() {
	vc = COLOR;
	float phase = COLOR.b * 1.7 + NODE_POSITION_WORLD.x;
	if (spread) {
		phase += INSTANCE_CUSTOM.z * 6.283;
		VERTEX *= smoothstep(-0.2, 2.2, front - distance(INSTANCE_CUSTOM.xy, edge));
	}
	float k = COLOR.r * COLOR.r;
	VERTEX.x += k * sway * (0.17 * sin(TIME * 0.8 + phase) + 0.05 * sin(TIME * 1.7 + phase * 2.0 + VERTEX.y * 2.0));
	VERTEX.z += k * sway * 0.11 * sin(TIME * 0.63 + phase * 1.3);
}
void fragment() {
	float rib = 1.0 - smoothstep(0.02, 0.16, abs(UV.x - 0.5));
	float vein = 0.5 + 0.5 * sin(UV.y * 70.0 + abs(UV.x - 0.5) * 16.0);
	vec3 c = mix(base, tip, smoothstep(0.0, 1.0, vc.r) * 0.85 + vc.a * 0.15);
	c *= 0.86 + 0.14 * vein;
	c = mix(c, tip * 1.15, rib * 0.35);
	ALBEDO = c * vc.g;
	BACKLIGHT = tip * 0.45;
	ROUGHNESS = 0.36;
	SPECULAR = 0.45;
}
"

## Shells: each layer keeps only the middle of its little cells, so that they stand up as moss.
const MOSS_CODE: String = "
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_disabled;
uniform vec3 dark : source_color = vec3(0.05, 0.1, 0.02);
uniform vec3 light : source_color = vec3(0.33, 0.43, 0.13);
uniform float cover = 0.7;
uniform float tall = 0.05;
uniform float grain = 62.0;
uniform bool spread = false;
uniform vec2 edge = vec2(0.0);
uniform float front = 0.0;
varying vec3 at;
varying float shell;
varying float top;
varying float grown;
float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}
float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
void vertex() {
	shell = COLOR.r;
	top = NORMAL.y;
	grown = 1.0;
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	at = VERTEX * scale + 20.0;
	if (spread) {
		grown = smoothstep(-0.2, 2.8, front - distance(INSTANCE_CUSTOM.xy, edge));
		at += INSTANCE_CUSTOM.z * 40.0;
	}
	VERTEX += NORMAL * (0.006 + shell * tall * grown) / scale;
}
void fragment() {
	float lump = noise3(at * 5.0);
	float here = (top * 0.75 + 0.25 + (lump - 0.5) * 0.9) - (1.0 - cover * grown) * 1.25;
	if (grown < 0.02 || here < 0.0) discard;
	vec3 g = at * grain;
	vec3 cell = floor(g);
	float high = h31(cell) * clamp(here * 5.0, 0.0, 1.0);
	if (shell > 0.0 && (shell > high || length(fract(g) - 0.5) > 0.72 - shell * 0.42)) discard;
	vec3 c = mix(dark, light, shell * 0.75 + 0.1 + lump * 0.25);
	ALBEDO = c * (0.8 + 0.3 * h31(cell + 7.0));
	ROUGHNESS = 0.95;
	BACKLIGHT = light * 0.15;
}
"

const POOL_CODE: String = "
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec2 size = vec2(1.0);
uniform vec3 deep : source_color = vec3(0.15, 0.45, 0.47);
uniform vec3 shallow : source_color = vec3(0.38, 0.66, 0.63);
uniform vec2 inlet = vec2(0.0);
uniform float thaw = 0.0;
uniform vec2 edge = vec2(0.0);
uniform float front = 0.0;
varying vec2 m;
varying vec2 unit;
float h21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}
// How near the seam between two plates of ice.
float seam(vec2 p) {
	vec2 i = floor(p);
	float one = 9.0;
	float two = 9.0;
	for (int x = -1; x <= 1; x++) for (int y = -1; y <= 1; y++) {
		vec2 c = i + vec2(float(x), float(y));
		float d = distance(p, c + 0.5 + 0.42 * (vec2(h21(c), h21(c + 19.0)) * 2.0 - 1.0));
		two = min(two, max(one, d));
		one = min(one, d);
	}
	return two - one;
}
void vertex() {
	m = VERTEX.xz * size;
	unit = VERTEX.xz * 2.0;
}
void fragment() {
	float r = length(unit);
	float big = vnoise(m * 0.8 + 3.0);
	float fine = vnoise(m * 5.0);
	// Ice: blue, clouded, with pale fissures and snow blown to the rim.
	float vein = seam(m * 0.55 + (fine - 0.5) * 0.1 + (big - 0.5) * 0.5);
	float crack = (1.0 - smoothstep(0.0, 0.02 + fwidth(vein), vein)) * smoothstep(0.25, 0.6, vnoise(m * 0.9 + 14.0));
	vec3 ice = mix(vec3(0.16, 0.36, 0.5), vec3(0.42, 0.64, 0.76), big * 0.7 + fine * 0.2);
	ice = mix(ice, vec3(0.82, 0.92, 0.97), crack * 0.6);
	float snow = smoothstep(0.55, 1.02, r + (big - 0.5) * 0.5 + (fine - 0.5) * 0.12);
	ice = mix(ice, vec3(0.9, 0.94, 0.98), snow * 0.9);
	// Warm water: clear over pale stone at the rim, deep in the middle.
	vec3 water = mix(deep, shallow, smoothstep(0.35, 1.0, r + (big - 0.5) * 0.25));
	vec2 drift = vec2(vnoise(m * 2.1 + TIME * vec2(0.25, 0.11)), vnoise(m * 2.9 - TIME * vec2(0.12, 0.23))) - 0.5;
	vec2 away = m - inlet;
	float dist = length(away);
	drift = drift * 0.22 + away / max(dist, 0.2) * sin(dist * 7.0 - TIME * 2.6) * 0.07 * exp(-dist * 0.7);
	float melt = thaw * (size.x * 1.15 + 1.0) - dist + (big - 0.5) * 1.3 + (fine - 0.5) * 0.25;
	float open = smoothstep(-0.04, 0.05, melt);
	float slush = smoothstep(-0.7, -0.05, melt) * (1.0 - open);
	ice = mix(ice, vec3(0.25, 0.5, 0.58), slush * 0.55);
	// The green: the water turns, and small leaves lie on it in drifts.
	float green = smoothstep(-0.6, 1.6, front - distance(m, edge) + (big - 0.5) * 1.4);
	water = mix(water, mix(vec3(0.03, 0.17, 0.09), vec3(0.13, 0.33, 0.13), smoothstep(0.3, 1.0, r)), green * 0.85);
	vec2 q = m * 9.0 + drift * 0.5;
	vec2 cell = floor(q);
	vec2 spot = fract(q) - 0.5 - (vec2(h21(cell), h21(cell + 7.0)) - 0.5) * 0.35;
	float patchy = vnoise(m * 1.1 + 31.0) * 0.6 + vnoise(m * 2.7 + 5.0) * 0.4 + (r - 0.6) * 0.3;
	float leaf = (1.0 - smoothstep(0.28, 0.34, length(spot))) * step(h21(cell + 3.0), smoothstep(0.42, 0.66, patchy) * green - 0.01);
	vec3 leaves = mix(vec3(0.14, 0.3, 0.05), vec3(0.36, 0.52, 0.14), h21(cell + 5.0)) * (0.75 + length(spot));
	vec3 wet = mix(water, leaves, leaf);
	ALBEDO = mix(ice, wet, open);
	vec2 slope = mix(vec2(fine - 0.5, big - 0.5) * 0.05, drift * (1.0 - leaf * 0.8), open);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(slope.x / size.x, 0.0, slope.y / size.y, 0.0)).xyz);
	ROUGHNESS = mix(mix(0.22, 0.85, snow), mix(0.07, 0.5, leaf), open);
	SPECULAR = mix(0.45, 0.5, open);
}
"

## Water in a pipe: it comes in at one end and stands as far as `fill`.
const RUN_CODE: String = "
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform float fill = 0.0;
uniform bool back = false;
void fragment() {
	float s = back ? 1.0 - UV.y : UV.y;
	if (s > fill + 0.02 * sin(UV.x * 9.0) - 0.02) discard;
	float x = (UV.x - 0.5) * 2.0;
	float wave = sin(s * 26.0 - TIME * 6.0 + sin(x * 3.0 + s * 9.0)) * 0.5 + 0.5;
	float line = smoothstep(0.75, 1.0, sin(x * 9.0 + sin(s * 11.0 - TIME * 3.0) * 1.3));
	ALBEDO = mix(vec3(0.05, 0.42, 0.45), vec3(0.32, 0.74, 0.72), wave * 0.45 + abs(x) * 0.2) + line * 0.16;
	ALBEDO = mix(ALBEDO, vec3(0.85, 0.96, 0.96), smoothstep(fill - 0.08, fill, s) * step(fill, 0.97) * 0.7);
	EMISSION = vec3(0.02, 0.12, 0.12);
	ROUGHNESS = 0.12;
}
"

const CELL_M: float = 2.0
const PIPE_R: float = 0.27
const PIPE_Y: float = 0.36          ## the pipes' middle: they are open on top, the water stands just under it
const SHELLS: int = 10

static var _made: Dictionary = {}


static func _once(key: String, build: Callable) -> Variant:
	if not _made.has(key):
		_made[key] = build.call()
	return _made[key]


static func shaded(code: String, values: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _once("shader:%d" % code.hash(), func() -> Shader:
		var s := Shader.new()
		s.code = code
		return s)
	for k: String in values:
		m.set_shader_parameter(k, values[k])
	return m


static func shown(mesh: Mesh, mat: Material, far: float = 160.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.visibility_range_end = far
	return mi


# --- Plants ---------------------------------------------------------------------------------------

const KELP_LOOKS: Dictionary = {
	"kelp": {"base": Color(0.15, 0.17, 0.06), "tip": Color(0.4, 0.43, 0.13)},
	"ribbon": {"base": Color(0.09, 0.16, 0.06), "tip": Color(0.34, 0.48, 0.17)},
}


static func kelp_material(kind: String, values: Dictionary = {}) -> ShaderMaterial:
	return shaded(KELP_CODE, (KELP_LOOKS[kind] as Dictionary).merged(values))


## A clump about 1.5 m high: stalks with a leaf and a float at every knot, or many slim ribbons.
static func kelp_mesh(kind: String, variant: int) -> ArrayMesh:
	return _once("%s:%d" % [kind, variant], func() -> ArrayMesh:
		var rng := RandomNumberGenerator.new()
		rng.seed = 40 + variant + (500 if kind == "kelp" else 0)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var n: int = 6 if kind == "kelp" else 20
		for i: int in n:
			var a: float = TAU * i / n + rng.randf_range(-0.3, 0.3)
			var out := Vector3(cos(a), 0, sin(a))
			var foot: Vector3 = out * rng.randf_range(0.02, 0.16)
			var long: float = rng.randf_range(1.0, 1.75)
			if kind == "kelp":
				_stalk(st, rng, foot, out, long)
			else:
				_frond(st, rng, foot, out, long, rng.randf_range(0.022, 0.036), 0.01, rng.randf_range(0.5, 1.15), 0.0)
		return st.commit())


## One stalk of kelp, leaves left and right in turn, each hanging from its float.
static func _stalk(st: SurfaceTool, rng: RandomNumberGenerator, foot: Vector3, out: Vector3, long: float) -> void:
	var knots: Array[Vector3] = _frond(st, rng, foot, out, long, 0.014, 0.0, rng.randf_range(0.15, 0.45), 0.0)
	var side: float = 1.0
	for k: int in range(3, knots.size()):
		var way: Vector3 = (out * 0.35 + out.cross(Vector3.UP) * side).rotated(Vector3.UP, rng.randf_range(-0.6, 0.6)).normalized()
		var sway: float = float(k) / (knots.size() - 1)
		_float(st, knots[k] + way * 0.035, sway)
		_frond(st, rng, knots[k] + way * 0.06, way, rng.randf_range(0.34, 0.52) * (1.15 - 0.4 * sway), rng.randf_range(0.04, 0.058), 0.018, rng.randf_range(0.9, 1.5), sway)
		side = -side


## A leaf from its foot up and over. droop: 0 stands, 1.5 hangs over. held: how far up a swaying stalk it
## grows. Returns the points of its middle line.
static func _frond(st: SurfaceTool, rng: RandomNumberGenerator, foot: Vector3, out: Vector3, length: float, half_w: float, ruffle: float, droop: float, held: float) -> Array[Vector3]:
	const N: int = 12
	var side: Vector3 = out.cross(Vector3.UP).rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
	var phase: float = rng.randf()
	var tint: float = rng.randf()
	var lean: float = rng.randf_range(0.12, 0.3)
	var mids: Array[Vector3] = [foot]
	for k: int in N:
		var tilt: float = lean + droop * 1.7 * pow((k + 0.5) / N, 1.5)
		mids.append(mids[k] + (Vector3.UP * cos(tilt) + out * sin(tilt)) * length / N)
	var rows: Array = []
	for k: int in N + 1:
		var t: float = float(k) / N
		var w: float = half_w * (0.35 + 0.65 * smoothstep(0.0, 0.2, t)) * (1.0 - 0.94 * smoothstep(0.6, 1.0, t))
		var bend: Vector3 = side.rotated(Vector3.UP, 0.5 * sin(t * 3.0 + phase * 6.0))
		var row: Array[Vector3] = []
		for j: int in 5:
			var x: float = (j - 2) * 0.5
			row.append(mids[k] + bend * x * w + Vector3.UP * (ruffle * absf(x) * sin(t * 26.0 + phase * 6.0 + signf(x) * 1.2)) - out * 0.3 * w * x * x)
		rows.append(row)
	for k: int in N:
		for j: int in 4:
			var t0: float = float(k) / N
			var t1: float = float(k + 1) / N
			var nrm: Vector3 = ((rows[k][j + 1] as Vector3) - rows[k][j]).cross((rows[k + 1][j] as Vector3) - rows[k][j]).normalized()
			for v: Array in [[k, j, t0], [k + 1, j, t1], [k + 1, j + 1, t1], [k, j, t0], [k + 1, j + 1, t1], [k, j + 1, t0]]:
				st.set_normal((nrm * (1.0 if nrm.dot(Vector3.UP) > 0.0 else -1.0) + Vector3.UP * 0.4).normalized())
				st.set_uv(Vector2(int(v[1]) / 4.0, v[2]))
				st.set_color(Color(lerpf(held, 1.0, float(v[2]) * (0.35 if held > 0.0 else 1.0)), lerpf(0.5, 1.0, minf(1.0, held + float(v[2]) * 2.5)), 0.5 if held > 0.0 or ruffle == 0.0 else phase, tint))
				st.add_vertex(rows[v[0]][v[1]])
	return mids


static func _float(st: SurfaceTool, at: Vector3, sway: float) -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.026
	ball.height = 0.07
	ball.radial_segments = 7
	ball.rings = 4
	var arr: Array = ball.get_mesh_arrays()
	for i: int in arr[Mesh.ARRAY_INDEX]:
		st.set_normal(arr[Mesh.ARRAY_NORMAL][i])
		st.set_uv(Vector2(0.5, 0.5))
		st.set_color(Color(sway, 1.0, 0.5, 1.0))
		st.add_vertex((arr[Mesh.ARRAY_VERTEX][i] as Vector3) + at)


## A rounded field stone, 1 m across and 1 high, its foot at y = -0.5. `shells` > 1: its moss.
static func stone_mesh(variant: int, shells: int = 1) -> ArrayMesh:
	return _once("stone:%d:%d" % [variant, shells], func() -> ArrayMesh:
		var lump := FastNoiseLite.new()
		lump.seed = 70 + variant
		lump.frequency = 0.9
		var ball := SphereMesh.new()
		ball.radius = 0.5
		ball.height = 1.0
		ball.radial_segments = 22
		ball.rings = 11
		var arr: Array = ball.get_mesh_arrays()
		var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i: int in pts.size():
			var d: Vector3 = pts[i].normalized()
			var p := Vector3(signf(d.x) * pow(absf(d.x), 0.68), signf(d.y) * pow(absf(d.y), 0.62), signf(d.z) * pow(absf(d.z), 0.68)) * 0.5
			pts[i] = p * (1.0 + 0.3 * lump.get_noise_3dv(d * 1.4) + 0.08 * lump.get_noise_3dv(d * 5.0))
		var nrm := PackedVector3Array()
		nrm.resize(pts.size())
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var sum: Dictionary = {}  # the sphere's seam has two of each point
		for i: int in range(0, idx.size(), 3):
			var flat: Vector3 = (pts[idx[i + 2]] - pts[idx[i]]).cross(pts[idx[i + 1]] - pts[idx[i]])
			for j: int in 3:
				var key := Vector3i(pts[idx[i + j]] * 2000.0)
				sum[key] = (sum.get(key, Vector3.ZERO) as Vector3) + flat
		for i: int in pts.size():
			nrm[i] = (sum.get(Vector3i(pts[i] * 2000.0), pts[i]) as Vector3).normalized()
		arr[Mesh.ARRAY_NORMAL] = nrm
		arr[Mesh.ARRAY_TANGENT] = null
		if shells > 1:
			arr = _layers(arr, shells)
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return out)


static func _layers(one: Array, n: int) -> Array:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var pts: PackedVector3Array = one[Mesh.ARRAY_VERTEX]
	for k: int in n:
		for i: int in one[Mesh.ARRAY_INDEX]:
			idx.append(i + k * pts.size())
		v.append_array(pts)
		nn.append_array(one[Mesh.ARRAY_NORMAL])
		var tint := PackedColorArray()
		tint.resize(pts.size())
		tint.fill(Color(float(k) / n, 0, 0))
		c.append_array(tint)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = nn
	out[Mesh.ARRAY_COLOR] = c
	out[Mesh.ARRAY_INDEX] = idx
	return out


static func stone_material(wet: float = 0.0) -> StandardMaterial3D:
	return _once("stone_mat:%.1f" % wet, func() -> StandardMaterial3D:
		var m: StandardMaterial3D = AssetLib.pbr_material("quarry_wall", 0.9, Color(1.05, 1.13, 1.27).darkened(wet * 0.45), true)
		m.metallic = 0.0
		m.metallic_texture = null
		if wet > 0.0:
			m.roughness_texture = null
			m.roughness = 0.32
		return m)


static func moss_material(values: Dictionary = {}) -> ShaderMaterial:
	return shaded(MOSS_CODE, values)


## Stones with moss on them, about 0.9 m across.
static func mossy_stones(variant: int) -> Node3D:
	var out := Node3D.new()
	for e: Array in [[Vector3(0, 0.16, 0), Vector3(0.82, 0.52, 0.66), 0.4], [Vector3(0.46, 0.08, 0.26), Vector3(0.44, 0.3, 0.4), 1.7], [Vector3(-0.42, 0.07, 0.3), Vector3(0.38, 0.26, 0.42), 2.9]]:
		var x := Transform3D(Basis(Vector3.UP, float(e[2]) + variant).scaled_local(e[1]), e[0])
		var k: int = (variant + int(float(e[2]))) % 4
		var stone: MeshInstance3D = shown(stone_mesh(k), stone_material(1.0))
		var moss: MeshInstance3D = shown(stone_mesh(k, SHELLS), moss_material({"cover": 0.86}), 60.0)
		stone.transform = x
		moss.transform = x
		out.add_child(stone)
		out.add_child(moss)
	return out


static func kelp_clump(kind: String, variant: int) -> MeshInstance3D:
	return shown(kelp_mesh(kind, variant), kelp_material(kind))


# --- Tubs -----------------------------------------------------------------------------------------

const TUB_Y: float = 0.46           ## the water in a tub


## A wooden tub full of sea water.
static func tub() -> Node3D:
	var out: Node3D = KitMesh.instance(_once("tub", func() -> KitMesh.Builder:
		var b := KitMesh.Builder.new(5201, {}, "repaired")
		for k: int in 18:
			var a: float = TAU * k / 18.0
			var tone: String = ["paint:#7d5b3c", "paint:#6d4e33", "paint:#89664a"][(k * 7) % 3]
			b.box(tone, Vector3(0.188, 0.56, 0.055), Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a), 0, sin(a)) * 0.52) * KitMesh.xf(Vector3(0, 0.29, 0), Vector3(-5, 0, 0)), 0.012)
		for y: float in [0.12, 0.44]:
			var r: float = 0.55 + (y - 0.29) * 0.087
			b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(r, y, 0), Vector3(r + 0.018, y, 1), Vector3(r + 0.022, y + 0.05, 1), Vector3(r, y + 0.05, 0)]), 28))
		b.cyl("paint:#5a412b", 0.5, 0.06, KitMesh.xf(Vector3(0, 0.02, 0)), 0.01, 18)
		return b), "repaired", false)
	var water := CylinderMesh.new()
	water.top_radius = 0.5
	water.bottom_radius = 0.5
	water.height = 0.02
	water.radial_segments = 24
	var mi: MeshInstance3D = shown(water, shaded(POOL_CODE, {"size": Vector2(0.98, 0.98), "thaw": 4.0, "inlet": Vector2(0.1, 0.1), "deep": Color(0.16, 0.32, 0.33), "shallow": Color(0.24, 0.42, 0.41)}))
	mi.scale = Vector3(0.98, 1, 0.98)
	mi.position.y = TUB_Y
	out.add_child(mi)
	return out


# --- Pipes ----------------------------------------------------------------------------------------

## The middle line of a pipe in its cell: straight from +x to -x, or a bend from +x to +z.
static func _line(bend: bool) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var h: float = CELL_M * 0.5
	for k: int in 17:
		var t: float = k / 16.0
		var p := Vector3(h - CELL_M * t, 0, 0)
		var ahead := Vector3.LEFT
		if bend:  # straight in, a quarter round, straight out
			const R: float = 0.55
			var a: float = PI * 1.5 - PI * 0.5 * clampf((t - 0.25) * 2.0, 0.0, 1.0)
			p = Vector3(R + cos(a) * R + maxf(0.0, 0.25 - t) * 4.0 * (h - R), 0, R + sin(a) * R + maxf(0.0, t - 0.75) * 4.0 * (h - R))
			ahead = Vector3(sin(a), 0, -cos(a))
		out.append(Transform3D(Basis(Vector3.UP.cross(ahead), Vector3.UP, ahead), p))
	return out


## A copper half pipe along a line, open on top, with a flange at each end.
static func _trough(line: Array[Transform3D]) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := PackedVector2Array()
	const SIDES: int = 10
	for k: int in SIDES + 1:
		var a: float = PI + PI * k / SIDES
		ring.append(Vector2(cos(a), sin(a)) * PIPE_R)
	for k: int in SIDES + 1:
		var a: float = TAU - PI * k / SIDES
		ring.append(Vector2(cos(a), sin(a)) * (PIPE_R - 0.035))
	_skin(st, line, ring)
	var fl := PackedVector2Array()
	for p: Vector2 in ring:
		fl.append(p * (1.24 if p.length() > PIPE_R - 0.01 else 1.0))
	for e: int in [0, line.size() - 1]:
		var way: Vector3 = line[e].basis.z * (0.07 if e == 0 else -0.07)
		var face: Transform3D = line[e].translated(way * 0.12)
		var collar: Array[Transform3D] = [face, face.translated(way)]
		if e > 0:
			collar.reverse()
		_skin(st, collar, fl, true)
	st.generate_normals()
	return st.commit()


static func _skin(st: SurfaceTool, line: Array[Transform3D], ring: PackedVector2Array, ends: bool = false) -> void:
	var n: int = ring.size()
	for i: int in line.size() - 1:
		for k: int in n:
			var a: Vector3 = line[i] * Vector3(ring[k].x, ring[k].y, 0)
			var b: Vector3 = line[i] * Vector3(ring[(k + 1) % n].x, ring[(k + 1) % n].y, 0)
			var c: Vector3 = line[i + 1] * Vector3(ring[k].x, ring[k].y, 0)
			var d: Vector3 = line[i + 1] * Vector3(ring[(k + 1) % n].x, ring[(k + 1) % n].y, 0)
			st.set_smooth_group(0 if k != n / 2 - 1 and k != n - 1 else 1)
			for v: Vector3 in [a, b, d, a, d, c]:
				st.add_vertex(v)
	if ends:
		st.set_smooth_group(2)
		for e: int in [0, line.size() - 1]:
			for k: int in n / 2 - 1:
				var q: Array[Vector3] = []
				for j: int in [k, k + 1, n - 2 - k, n - 1 - k]:
					q.append(line[e] * Vector3(ring[j].x, ring[j].y, 0))
				for j: int in ([0, 2, 1, 0, 3, 2] if e == 0 else [0, 1, 2, 0, 2, 3]):
					st.add_vertex(q[j])


static func copper() -> StandardMaterial3D:
	return _once("copper", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.72, 0.42, 0.27)
		m.metallic = 0.55
		m.roughness = 0.42
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)


## A piece of pipe: {node, water: its material}. A line of its own (the spring's and the pool's ends) or null.
static func pipe(bend: bool, line: Array[Transform3D] = []) -> Dictionary:
	var out := Node3D.new()
	var way: Array[Transform3D] = line if not line.is_empty() else _line(bend)
	var body: Mesh = _trough(way) if not line.is_empty() else _once("pipe:%s" % bend, _trough.bind(way))
	var mi: MeshInstance3D = shown(body, copper())
	mi.position.y = PIPE_Y
	out.add_child(mi)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w: float = PIPE_R - 0.045
	for i: int in way.size() - 1:
		var s0: float = float(i) / (way.size() - 1)
		var s1: float = float(i + 1) / (way.size() - 1)
		for v: Array in [[i, -w, s0], [i, w, s0], [i + 1, w, s1], [i, -w, s0], [i + 1, w, s1], [i + 1, -w, s1]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.5 + signf(v[1]) * 0.5, v[2]))
			st.add_vertex(way[v[0]] * Vector3(v[1], -0.07, 0))
	var mat: ShaderMaterial = shaded(RUN_CODE)
	var water: MeshInstance3D = shown(st.commit(), mat)
	water.position.y = PIPE_Y
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.add_child(water)
	return {"node": out, "water": mat}


## The round stone a piece turns on, with a steel ring and a post under the pipe.
static func plate() -> Node3D:
	var out := Node3D.new()
	out.add_child(shown(_once("plate", func() -> Mesh:
		var m := CylinderMesh.new()
		m.top_radius = 0.7
		m.bottom_radius = 0.76
		m.height = 0.6
		m.radial_segments = 28
		return m), stone_material()))
	(out.get_child(0) as Node3D).position.y = -0.24
	out.add_child(KitMesh.instance(_once("plate_ring", func() -> KitMesh.Builder:
		var b := KitMesh.Builder.new(5202, {}, "repaired")
		b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.5, 0.055, 0), Vector3(0.5, 0.085, 1), Vector3(0.58, 0.085, 1), Vector3(0.58, 0.055, 0)]), 28))
		b.cyl("dark_steel", 0.2, 0.06, KitMesh.xf(Vector3(0, 0.03, 0)), 0.01, 12)
		return b), "repaired", false))
	return out


# --- Steam ----------------------------------------------------------------------------------------

static func steam(area: Vector2, amount: int, size: float) -> CPUParticles3D:
	var st := CPUParticles3D.new()
	st.amount = amount
	st.lifetime = 6.0
	st.preprocess = 0.0
	st.local_coords = true
	st.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	st.emission_box_extents = Vector3(area.x, 0.05, area.y)
	st.direction = Vector3.UP
	st.spread = 14.0
	st.gravity = Vector3(0.05, 0.07, 0)
	st.initial_velocity_min = 0.15
	st.initial_velocity_max = 0.4
	st.scale_amount_min = size * 0.6
	st.scale_amount_max = size
	st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var grow := Curve.new()
	grow.max_value = 1.5
	grow.add_point(Vector2(0, 0.45))
	grow.add_point(Vector2(1, 1.5))
	st.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	st.color_ramp = fade
	st.mesh = _once("steam", func() -> Mesh:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.55))
		g.set_color(1, Color(1, 1, 1, 0))
		var soft := GradientTexture2D.new()
		soft.gradient = g
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(0.5, 0.5)
		soft.fill_to = Vector2(1.0, 0.5)
		var m := StandardMaterial3D.new()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = soft
		m.albedo_color = Color(0.93, 0.96, 1.0, 0.2)
		var q := QuadMesh.new()
		q.material = m
		return q)
	return st

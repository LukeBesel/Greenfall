extends RefCounted
## What the clean ice from Rime and the cold spring at Slagback Quarry look like (story/parcels/anvil_ice.gd).
##
## The spring is built round the middle of its basin: +Z is the way the ice comes up, +X the way the water
## runs down. y = 0 is the ground.

const Foundry := preload("res://planet/planets/anvil/foundry_job_props.gd")
const FONT := preload("res://ui/fonts/barlow/BarlowSemiCondensed-SemiBold.ttf")

const POTS: int = 7                  ## the row somebody planted; the new pot is one more
const RIM_Y: float = 1.27            ## the basin's rim, and the top of the ramp
const POOL_Y: float = 1.08
const POOL_R: float = 1.5
const BASIN_R: float = 2.0
const RAMP_Z: float = 10.4           ## the foot of the ramp
const RUN_X := Vector2(1.45, 11.3)   ## the channel, from the basin to its end
const POT_X := Vector2(2.95, 10.45)  ## the first pot and the last
const POT_OFF: float = 0.84          # from the middle of the channel to the middle of a pot
const POT_FOOT: float = 0.06
const NEW_POT := Vector3(13.0, 0.0, 2.15)
const BOWL := Vector3(11.75, 0.0, 1.32)

const STONES: Array[Color] = [Color(0.74, 0.6, 0.51), Color(0.86, 0.71, 0.6), Color(0.6, 0.5, 0.45)]
const CAPSTONE := Color(1.0, 0.86, 0.73)
const CLAY := Color(1.0, 0.6, 0.38)
const CLAY_DARK := Color(0.95, 0.5, 0.31)

const NOISE := "
float h31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}
float vn3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
"

## A few steps into the block: what hangs inside moves against the surface, so it reads as depth.
const ICE := "shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform float clarity = 1.0;
uniform float glow = 0.0;
uniform vec3 half_size = vec3(0.4);
uniform float seed = 0.0;
varying vec3 at;
varying vec3 eye;
%s
void vertex() {
	at = VERTEX;
	eye = (inverse(MODEL_MATRIX) * INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}
void fragment() {
	vec3 dir = normalize(normalize(at - eye) - 0.35 * normalize(at / half_size));
	float milk = 0.0;
	float deep = 0.0;
	vec3 p = at;
	for (int i = 0; i < 8; i++) {
		p += dir * 0.1;
		vec3 q = abs(p) / half_size;
		float inside = 1.0 - smoothstep(0.92, 1.02, max(q.x, max(q.y, q.z)));
		float cloud = vn3(p * 4.5 + seed);
		float vein = smoothstep(0.66, 0.8, vn3(p * vec3(11.0, 2.4, 11.0) + seed * 1.7));
		milk += inside * (vein * 0.10 + (1.0 - clarity) * smoothstep(0.2, 0.75, cloud) * 0.24);
		deep += inside * 0.125;
	}
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	vec3 col = mix(vec3(0.38, 0.62, 0.70), vec3(0.05, 0.27, 0.40), deep * 0.95);
	col = mix(col, vec3(0.56, 0.66, 0.71), clamp(milk, 0.0, 0.85));
	col = mix(col, vec3(0.72, 0.82, 0.86), fres * 0.5);
	float frost = smoothstep(0.55, 0.8, vn3(at * 7.0 + seed + 9.0));
	ALBEDO = mix(col, vec3(0.66, 0.75, 0.79), frost * 0.2);
	ROUGHNESS = mix(0.08, 0.5, clamp(frost * 0.5 + (1.0 - clarity) * 0.5, 0.0, 1.0));
	SPECULAR = 0.6;
	EMISSION = col * 0.07 + vec3(0.40, 0.78, 0.92) * glow * (0.35 + 0.65 * deep);
}
"

## UV: metres along the water, 0..1 across it. It is there as far as `reach`.
const WATER := "shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;
uniform float reach = 0.0;
uniform float speed = 1.0;
uniform float body = 0.78;
varying vec3 at;
%s
void vertex() {
	at = VERTEX;
}
void fragment() {
	float left = reach - UV.x;
	float t = TIME * speed;
	vec3 q = vec3(UV.x * 5.0 - t * 5.0, UV.y * 4.0, TIME * 0.5);
	float n = vn3(q) + 0.5 * vn3(q * 2.1 + 5.0);
	float nx = vn3(q + vec3(0.35, 0.0, 0.0)) - vn3(q - vec3(0.35, 0.0, 0.0));
	float ny = vn3(q + vec3(0.0, 0.35, 0.0)) - vn3(q - vec3(0.0, 0.35, 0.0));
	NORMAL = normalize(NORMAL + (nx * TANGENT + ny * BINORMAL) * 0.28);
	float glint = smoothstep(1.12, 1.3, n);
	float front = 1.0 - smoothstep(0.0, 0.35, left);
	ALBEDO = mix(vec3(0.16, 0.50, 0.56), vec3(0.86, 0.96, 0.98), clamp(glint * 0.5 + front * 0.45, 0.0, 1.0));
	ROUGHNESS = 0.07;
	SPECULAR = 0.6;
	ALPHA = clamp(body + glint * 0.15, 0.0, 1.0) * smoothstep(0.0, 0.06, left);
}
"

## CUSTOM0: how far each point hangs from its place while the plant is dry. COLOR.a: 1 on a petal.
const PLANT := "shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform float bloom = 0.0;
varying float petal;
void vertex() {
	float late = COLOR.a > 0.9 ? smoothstep(0.35, 1.0, bloom) : smoothstep(0.0, 0.75, bloom);
	VERTEX += CUSTOM0.xyz * (1.0 - late);
	float high = max(VERTEX.y, 0.0);
	VERTEX.xz += vec2(sin(TIME * 1.1 + VERTEX.x * 3.0), cos(TIME * 0.9 + VERTEX.z * 3.0)) * 0.018 * high * bloom;
	petal = COLOR.a;
}
void fragment() {
	vec3 dry = petal > 0.9 ? vec3(0.36, 0.25, 0.17) : vec3(0.40, 0.31, 0.17);
	float fresh = petal > 0.9 ? smoothstep(0.3, 0.8, bloom) : smoothstep(0.05, 0.6, bloom);
	ALBEDO = mix(dry, COLOR.rgb, fresh);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	BACKLIGHT = ALBEDO * 0.45;
	ROUGHNESS = 0.75;
	SPECULAR = 0.25;
}
"

## A strip or patch on the ground with soft edges. UV: metres along, -1..1 across (path); a patch has UV = -1..1.
const GROUND := "shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_burley;
uniform vec3 tint : source_color = vec3(0.5, 0.4, 0.33);
uniform float strength = 1.0;
uniform float rough = 0.95;
uniform bool strip = true;
uniform float grow = 1.0;
varying vec3 at;
%s
void vertex() {
	at = VERTEX;
}
void fragment() {
	float n = vn3(at * vec3(1.6, 0.0, 1.6)) * 0.6 + vn3(at * vec3(6.0, 0.0, 6.0)) * 0.4;
	float d = strip ? abs(UV.y) : length(UV) / max(grow, 0.01);
	float edge = 1.0 - smoothstep(0.62, 1.0, d + (n - 0.5) * 0.55);
	float broom = strip ? vn3(vec3(UV.y * 26.0 + sin(UV.x * 1.3) * 1.5, UV.x * 0.9, 0.0)) : n;
	ALBEDO = tint * (0.82 + 0.36 * broom);
	ROUGHNESS = rough;
	SPECULAR = rough < 0.5 ? 0.5 : 0.2;
	ALPHA = edge * strength * COLOR.a;
}
"

static var _shaders: Dictionary = {}


static func material(code: String, values: Dictionary = {}) -> ShaderMaterial:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code % NOISE if code.contains("%s") else code
		_shaders[code] = s
	var m := ShaderMaterial.new()
	m.shader = _shaders[code]
	for k: String in values:
		m.set_shader_parameter(k, values[k])
	return m


static func set_all(root: Node, what: String, v: Variant) -> void:
	for g: Node in root.find_children("*", "MeshInstance3D", true, false):
		var m := (g as MeshInstance3D).material_override as ShaderMaterial
		if m != null:
			m.set_shader_parameter(what, v)


# --- Ice --------------------------------------------------------------------------------------------

const BLOCK := Vector3(0.84, 0.7, 0.8)


## A cut block of ice standing on y = 0.
static func block(seed_v: int, clarity: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _chunk(BLOCK, 0.07, 0.03, seed_v)
	mi.position.y = BLOCK.y * 0.5
	mi.material_override = material(ICE, {"clarity": clarity, "half_size": BLOCK * 0.5, "seed": float(seed_v) * 3.7})
	return mi


## The three blocks frozen into one, as the rocket sets them down: two below and one across them.
static func big_block(clear: Array) -> Node3D:
	var out := Node3D.new()
	var at: Array[Transform3D] = [KitMesh.xf(Vector3(-0.41, 0, 0.04), Vector3(0, 4, 0)), KitMesh.xf(Vector3(0.4, 0, -0.03), Vector3(0, -5, 0)), KitMesh.xf(Vector3(0.02, 0.62, 0.0), Vector3(0, 24, 0))]
	for i: int in 3:
		var one := Node3D.new()
		one.transform = at[i]
		one.add_child(block(21 + i, float(clear[i]) if i < clear.size() else 1.0))
		out.add_child(one)
	return out


## A soft cap of snow for a block: it falls off when Lumi knocks.
static func snow_cap(seed_v: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _chunk(Vector3(0.94, 0.22, 0.9), 0.108, 0.05, seed_v)
	mi.position.y = BLOCK.y + 0.02
	mi.material_override = KitMat.snow()
	return mi


## Snow heaped in a box or round the foot of a block.
static func snow_heap(r: float, high: float, seed_v: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	nz.frequency = 1.1
	const N: int = 20
	const M: int = 7
	for j: int in N + 1:
		for i: int in M:
			var a: float = TAU * (j % N) / N
			var u: float = float(i) / (M - 1)
			var rr: float = r * u * (1.0 + nz.get_noise_2d(cos(a) * 1.5, sin(a) * 1.5) * 0.35)
			st.add_vertex(Vector3(cos(a) * rr, high * (cos(u * PI) * 0.5 + 0.5) * (1.0 + nz.get_noise_2d(cos(a) * rr * 2.0, sin(a) * rr * 2.0 + 7.0) * 0.5) - 0.03 * u, sin(a) * rr))
	for j: int in N:
		for i: int in M - 1:
			var a0: int = j * M + i
			for k: int in [a0, a0 + 1, a0 + M, a0 + M, a0 + 1, a0 + M + 1]:
				st.add_index(k)
	st.generate_normals()
	mi.mesh = st.commit()
	mi.material_override = KitMat.snow()
	return mi


## A box with soft edges and an uneven, hand-cut face, round its own middle.
static func _chunk(size: Vector3, soft: float, rough: float, seed_v: int) -> Mesh:
	return KitMesh.cached("parcel_chunk:%s:%.3f:%.3f:%d" % [size, soft, rough, seed_v], func() -> Resource:
		var nz := FastNoiseLite.new()
		nz.seed = seed_v
		nz.frequency = 1.3
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const N: int = 10
		var h: Vector3 = size * 0.5
		var core: Vector3 = h - Vector3.ONE * soft
		for f: Array in [[Vector3.RIGHT, Vector3.UP], [Vector3.LEFT, Vector3.UP], [Vector3.UP, Vector3.BACK], [Vector3.DOWN, Vector3.BACK], [Vector3.BACK, Vector3.UP], [Vector3.FORWARD, Vector3.UP]]:
			var n: Vector3 = f[0]
			var v: Vector3 = f[1]
			var u: Vector3 = v.cross(n)
			var grid: Array[Vector3] = []
			for i: int in N + 1:
				for j: int in N + 1:
					# Closer together towards the edges, where the block is round.
					var p: Vector3 = (n + u * sin((float(i) / N - 0.5) * PI) + v * sin((float(j) / N - 0.5) * PI)) * h
					var c: Vector3 = p.clamp(-core, core)
					var out: Vector3 = (p - c).normalized()
					grid.append(c + out * soft + out * nz.get_noise_3dv(c + out * soft) * rough)
			for i: int in N:
				for j: int in N:
					var a: int = i * (N + 1) + j
					for k: int in [a, a + 1, a + N + 1, a + N + 1, a + 1, a + N + 2]:
						st.add_vertex(grid[k])
		st.index()
		st.generate_normals()
		return st.commit()) as Mesh


# --- The spring -------------------------------------------------------------------------------------

## The middle of the channel at x; y is the water in it.
static func run_at(x: float) -> Vector3:
	return Vector3(x, lerpf(POOL_Y - 0.02, 0.8, clampf((x - RUN_X.x) / (RUN_X.y - RUN_X.x), 0.0, 1.0)), 0.0125 * maxf(x - 1.5, 0.0) * (x - 1.5))


static func run_side(x: float) -> Vector3:
	var d: Vector3 = run_at(x + 0.1) - run_at(x - 0.1)
	d.y = 0.0
	return d.normalized().cross(Vector3.UP)


static func pot_x(i: int) -> float:
	return lerpf(POT_X.x, POT_X.y, float(i) / (POTS - 1))


static func pot_at(i: int) -> Vector3:
	if i >= POTS:
		return NEW_POT
	var p: Vector3 = run_at(pot_x(i)) + run_side(pot_x(i)) * POT_OFF
	p.y = POT_FOOT
	return p


## The basin, the ramp and the wall with the channel: one mesh for each colour of stone.
static func masonry() -> Node3D:
	var out := Node3D.new()
	var by: Array[KitMesh.Builder] = []
	for k: int in 4:
		by.append(KitMesh.Builder.new(340 + k, {}, "restored"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 215
	_basin(by, rng)
	_ramp(by, rng)
	_wall(by, rng)
	for k: int in 4:
		out.add_child(_plain(by[k], KitMat.concrete("restored", STONES[k] if k < STONES.size() else CAPSTONE)))
	out.add_child(_earth())
	var clay := KitMesh.Builder.new(345, {}, "restored")
	for i: int in POTS:
		var x: float = pot_x(i)
		var s: Vector3 = run_side(x)
		clay.rod("concrete", run_at(x) + s * 0.2, run_at(x) + s * 0.6 + Vector3.DOWN * 0.05, 0.065, 10)
		clay.rod("concrete", run_at(x) + s * 0.27, run_at(x) + s * 0.35 + Vector3.DOWN * 0.01, 0.1, 12)
	out.add_child(_plain(clay, KitMat.concrete("restored", CLAY_DARK)))
	var wood := KitMesh.Builder.new(346, {}, "restored")
	_broom(wood)
	out.add_child(KitMesh.instance(wood, "restored", false))
	return out


static func _plain(b: KitMesh.Builder, m: Material) -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b, "restored", false)
	for k: int in mi.mesh.get_surface_count():
		mi.set_surface_override_material(k, m)
	return mi


static func _lay(by: Array[KitMesh.Builder], rng: RandomNumberGenerator, size: Vector3, t: Transform3D, tone: int = -1) -> void:
	var j := KitMesh.xf(Vector3(rng.randf_range(-0.012, 0.012), 0, rng.randf_range(-0.02, 0.02)), Vector3(rng.randf_range(-2, 2), rng.randf_range(-3, 3), rng.randf_range(-2, 2)))
	by[tone if tone >= 0 else rng.randi() % 3].box("concrete", size, t * j, minf(size.y, size.z) * 0.22, 2)


static func _basin(by: Array[KitMesh.Builder], rng: RandomNumberGenerator) -> void:
	const COURSE: float = 0.29
	for c: int in 4:
		for k: int in 14:
			var a: float = TAU * (k + 0.5 * (c % 2)) / 14.0
			_lay(by, rng, Vector3(0.84, COURSE * 1.02, 0.42), Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * 1.76, COURSE * (c + 0.5) - 0.02, cos(a) * 1.76)))
	for k: int in 16:
		var a: float = TAU * (k + 0.5) / 16.0
		if absf(angle_difference(a, PI * 0.5)) < 0.22:
			continue  # the channel leaves here
		_lay(by, rng, Vector3(0.72, 0.13, 0.56), Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * 1.76, RIM_Y - 0.065, cos(a) * 1.76)), 3)
	var bowl := PackedVector3Array([Vector3(1.75, RIM_Y - 0.1, 0), Vector3(POOL_R + 0.03, RIM_Y - 0.1, 0), Vector3(POOL_R, 0.8, 0), Vector3(1.3, 0.6, 0), Vector3(0, 0.55, 0)])
	bowl.reverse()
	by[2].add("concrete", KitMesh.lathe(bowl, 28))
	by[2].cyl("concrete", 1.7, 0.7, KitMesh.xf(Vector3(0, -0.2, 0)), 0.02, 20)


static func ramp_y(z: float) -> float:
	return clampf(RIM_Y * (RAMP_Z - z) / (RAMP_Z - BASIN_R), -0.05, RIM_Y)


static func ramp_half(z: float) -> float:
	return lerpf(1.75, 2.5, clampf((z - BASIN_R) / (RAMP_Z - BASIN_R), 0.0, 1.0))


static func _ramp(by: Array[KitMesh.Builder], rng: RandomNumberGenerator) -> void:
	var tilt: float = rad_to_deg(atan2(RIM_Y, RAMP_Z - BASIN_R))
	const ROWS: int = 11
	var step: float = (RAMP_Z - BASIN_R + 0.35) / ROWS
	for r: int in ROWS:
		var z: float = BASIN_R - 0.2 + step * (r + 0.5)
		var half: float = ramp_half(z) - 0.12
		var n: int = 4 + r % 2
		var from: float = -half
		for k: int in n:
			var to: float = half if k == n - 1 else -half + 2.0 * half * (k + 1 + rng.randf_range(-0.18, 0.18)) / n
			_lay(by, rng, Vector3(to - from - 0.04, 0.12, step - 0.04), KitMesh.xf(Vector3((from + to) * 0.5, ramp_y(z) - 0.062, z), Vector3(tilt, 0, 0)), 3 if rng.randf() < 0.45 else 1)
			from = to
		# The sides: courses of stone as high as the ramp is here.
		for sx: float in [-1.0, 1.0]:
			var y: float = ramp_y(z) - 0.1
			while y > 0.02:
				_lay(by, rng, Vector3(0.36, 0.27, step * 0.98), KitMesh.xf(Vector3(sx * half, y - 0.13, z + 0.12 * sin(y * 9.0))))
				y -= 0.265


static func _wall(by: Array[KitMesh.Builder], rng: RandomNumberGenerator) -> void:
	var x: float = 2.05
	while x < RUN_X.y - 0.1:
		var w: float = rng.randf_range(0.5, 0.74)
		var p: Vector3 = run_at(x + w * 0.5)
		var turn := Basis(Vector3.UP, -atan2(run_at(x + w).z - run_at(x).z, w))
		var y: float = p.y - 0.17
		var c: int = 0
		while y > -0.05:
			var high: float = 0.25
			_lay(by, rng, Vector3(w * 1.01, high, 0.52 + 0.05 * c), Transform3D(turn, Vector3(p.x + (0.14 if c % 2 == 1 else 0.0), y - high * 0.5, p.z)))
			y -= high * 0.97
			c += 1
		x += w
	# The trough: its floor and two lips, in lengths of cut stone.
	const LONG: int = 9
	for k: int in LONG:
		var x0: float = lerpf(RUN_X.x + 0.05, RUN_X.y, float(k) / LONG)
		var x1: float = lerpf(RUN_X.x + 0.05, RUN_X.y, float(k + 1) / LONG)
		var a: Vector3 = run_at(x0)
		var z: Vector3 = run_at(x1)
		var t := Transform3D(Basis(Vector3.UP, -atan2(z.z - a.z, x1 - x0)) * Basis(Vector3.BACK, atan2(z.y - a.y, x1 - x0)), (a + z) * 0.5)
		var l: float = a.distance_to(z) - 0.015
		by[2].box("concrete", Vector3(l, 0.1, 0.5), t * KitMesh.xf(Vector3(0, -0.14, 0)), 0.01)
		for side: float in [-1.0, 1.0]:
			by[3].box("concrete", Vector3(l, 0.24, 0.13), t * KitMesh.xf(Vector3(0, -0.03, side * 0.235)), 0.025, 2)
	# Where the water ends: a ring of small stones on the ground.
	for k: int in 9:
		var a: float = TAU * k / 9.0
		_lay(by, rng, Vector3(0.42, 0.24, 0.24), Transform3D(Basis(Vector3.UP, a), BOWL + Vector3(sin(a) * 0.56, 0.08, cos(a) * 0.56)))
	by[2].cyl("concrete", 0.5, 0.06, KitMesh.xf(BOWL + Vector3(0, -0.02, 0)), 0.01, 14)
	for i: int in POTS + 1:
		_lay(by, rng, Vector3(0.86, 0.12, 0.8), KitMesh.xf(pot_at(i) + Vector3.DOWN * (pot_at(i).y), Vector3(0, i * 37.0, 0)), 3 if i % 2 == 0 else 1)


## The body of the ramp under its slabs.
static func _earth() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p: Array[Vector3] = []
	for v: Vector2 in [Vector2(-1, BASIN_R - 0.3), Vector2(1, BASIN_R - 0.3), Vector2(-1, RAMP_Z), Vector2(1, RAMP_Z)]:
		p.append(Vector3(v.x * (ramp_half(v.y) - 0.14), ramp_y(v.y) - 0.07, v.y))
		p.append(Vector3(v.x * (ramp_half(v.y) - 0.14), -0.3, v.y))
	for k: int in [0, 2, 6, 0, 6, 4, 0, 4, 5, 0, 5, 1, 2, 3, 7, 2, 7, 6]:
		st.add_vertex(p[k])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = KitMat.dirt("repaired")
	return mi


## The one who sweeps here has left it leaning on the basin.
static func _broom(b: KitMesh.Builder) -> void:
	var foot := Vector3(-2.75, 0.02, 0.35)
	var top := Vector3(-1.95, 1.72, 0.1)
	b.rod(Foundry.TIMBER, foot.lerp(top, 0.2), top, 0.03, 8)
	var d: Vector3 = (top - foot).normalized()
	b.rod(Foundry.TIMBER, foot.lerp(top, 0.17), foot.lerp(top, 0.23), 0.065, 8)
	for k: int in 14:
		var a: float = TAU * k / 14.0
		var out: Vector3 = (Vector3(cos(a), 0, sin(a)) * (0.13 if k % 2 == 0 else 0.07)).slide(d)
		b.rod("paint:#b08d4f", foot.lerp(top, 0.19) + out * 0.35, foot + out, 0.014, 5)


## What Lumi bumps into: the ramp he can walk up, the basin, the wall with its pots.
static func bodies() -> Node3D:
	var out := Node3D.new()
	var slope := ConvexPolygonShape3D.new()
	slope.points = PackedVector3Array([Vector3(-1.75, RIM_Y, 0.6), Vector3(1.75, RIM_Y, 0.6), Vector3(-1.75, RIM_Y, BASIN_R), Vector3(1.75, RIM_Y, BASIN_R), Vector3(-2.5, 0.0, RAMP_Z), Vector3(2.5, 0.0, RAMP_Z),
		Vector3(-1.75, -0.4, 0.6), Vector3(1.75, -0.4, 0.6), Vector3(-2.5, -0.4, RAMP_Z), Vector3(2.5, -0.4, RAMP_Z)])
	_body(out, slope, Transform3D.IDENTITY, PhysLayers.WORLD)
	var round_ := CylinderShape3D.new()
	round_.radius = BASIN_R - 0.02
	round_.height = 3.2
	_body(out, round_, KitMesh.xf(Vector3(0, 1.6, 0)), PhysLayers.PROP)
	for k: int in 3:
		var a: Vector3 = run_at(lerpf(1.9, RUN_X.y + 0.1, k / 3.0))
		var z: Vector3 = run_at(lerpf(1.9, RUN_X.y + 0.1, (k + 1) / 3.0))
		var long := BoxShape3D.new()
		long.size = Vector3(Vector2(a.x, a.z).distance_to(Vector2(z.x, z.z)) + 0.1, 2.6, 1.62)
		var turn := Basis(Vector3.UP, -atan2(z.z - a.z, z.x - a.x))
		_body(out, long, Transform3D(turn, (a + z) * 0.5 * Vector3(1, 0, 1) + turn.z * 0.5 + Vector3.UP * 1.3), PhysLayers.PROP)
	var ring := CylinderShape3D.new()
	ring.radius = 0.7
	ring.height = 1.2
	_body(out, ring, KitMesh.xf(BOWL + Vector3.UP * 0.6), PhysLayers.PROP)
	return out


static func new_pot_body() -> Node3D:
	var out := Node3D.new()
	var pot_ := CylinderShape3D.new()
	pot_.radius = 0.46
	pot_.height = 1.4
	_body(out, pot_, KitMesh.xf(NEW_POT + Vector3.UP * 0.7), PhysLayers.PROP)
	return out


static func _body(root: Node3D, shape: Shape3D, at: Transform3D, layer: int) -> void:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var c := CollisionShape3D.new()
	c.shape = shape
	b.add_child(c)
	b.transform = at
	root.add_child(b)


# --- Water ------------------------------------------------------------------------------------------

static func pool() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.set_tangent(Plane(1, 0, 0, 1))
	const N: int = 32
	for k: int in N:
		for v: Vector3 in [Vector3.ZERO, Vector3(cos(TAU * k / N), 0, sin(TAU * k / N)), Vector3(cos(TAU * (k + 1) / N), 0, sin(TAU * (k + 1) / N))]:
			st.set_uv(Vector2(v.x, v.z) * 0.6)
			st.add_vertex(v * (POOL_R + 0.02))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material(WATER, {"reach": 99.0, "speed": 0.06, "body": 0.7})
	return mi


## The water in the channel and over its end, in metres from the basin (UV.x).
static func stream() -> MeshInstance3D:
	var pts := PackedVector3Array()
	for k: int in 41:
		pts.append(run_at(lerpf(RUN_X.x - 0.1, RUN_X.y + 0.05, k / 40.0)))
	var end: Vector3 = pts[40]
	for v: Vector2 in [Vector2(0.1, 0.02), Vector2(0.2, 0.1), Vector2(0.28, 0.25), Vector2(0.33, 0.45), Vector2(0.36, 0.7)]:
		pts.append(end + Vector3(v.x, -v.y, v.x * 0.24))
	return _ribbon_of(pts, 0.17, 1.0)


static func stream_long() -> float:
	return RUN_X.y - RUN_X.x + 1.2


## A thread of water from the wall into pot i.
static func thread(i: int) -> MeshInstance3D:
	var x: float = pot_x(i)
	var s: Vector3 = run_side(x)
	var from: Vector3 = run_at(x) + s * 0.59 + Vector3.DOWN * 0.045
	var pts := PackedVector3Array()
	var deep: float = from.y - (POT_FOOT + 0.55)
	for k: int in 7:
		var t: float = k / 6.0
		pts.append(from + s * 0.09 * t + Vector3.DOWN * deep * t * t)
	var mi: MeshInstance3D = _ribbon_of(pts, 0.032, 2.2)
	mi.material_override.set_shader_parameter("body", 0.88)
	return mi


## The end bowl's water.
static func puddle() -> MeshInstance3D:
	var mi: MeshInstance3D = pool()
	mi.scale = Vector3(0.33, 1.0, 0.33)
	mi.position = BOWL + Vector3.UP * 0.1
	return mi


static func _ribbon_of(pts: PackedVector3Array, half: float, speed: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var run: float = 0.0
	for k: int in pts.size():
		if k > 0:
			run += pts[k].distance_to(pts[k - 1])
		var d: Vector3 = (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var level: Vector3 = Vector3(d.x, 0, d.z)
		var side: Vector3 = (level.normalized() if level.length() > 0.05 else Vector3.RIGHT).cross(Vector3.UP)
		if half < 0.05:
			side = d.cross(Vector3.UP).normalized() if absf(d.y) < 0.95 else Vector3.RIGHT
		for e: float in [-1.0, 1.0]:
			st.set_uv(Vector2(run, e * 0.5 + 0.5))
			st.set_normal(side.cross(d).normalized())
			st.set_tangent(Plane(d.x, d.y, d.z, 1))
			st.add_vertex(pts[k] + side * half * e)
	for k: int in pts.size() - 1:
		for q: int in [k * 2, k * 2 + 1, k * 2 + 2, k * 2 + 2, k * 2 + 1, k * 2 + 3]:
			st.add_index(q)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = material(WATER, {"reach": 0.0, "speed": speed})
	return mi


# --- Pots and plants --------------------------------------------------------------------------------

## A clay pot with its painted number, and dry soil in it.
static func pot(number: int, fresh: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(60 + number, {}, "restored")
	const S: float = 0.88
	var profile := PackedVector3Array([Vector3(0, 0, 0), Vector3(0.3, 0, 1), Vector3(0.44, 0.56, 0), Vector3(0.5, 0.56, 1), Vector3(0.52, 0.72, 1), Vector3(0.43, 0.72, 1), Vector3(0.4, 0.55, 1)])
	b.add("concrete", KitMesh.lathe(profile, 26), Transform3D(Basis().scaled(Vector3.ONE * S), Vector3.ZERO))
	root.add_child(_plain(b, KitMat.concrete("restored", CLAY if number % 3 != 1 else CLAY_DARK)))
	var soil := KitMesh.Builder.new(1, {}, "restored")
	soil.cyl("dirt", 0.415 * S, 0.05, KitMesh.xf(Vector3(0, 0.58 * S, 0)), 0.02, 20)
	root.add_child(_plain(soil, _soil()))
	if fresh:  # the tin and the brush are still there
		var tin := KitMesh.Builder.new(61, {}, "restored")
		tin.cyl("steel", 0.085, 0.15, KitMesh.xf(Vector3(0.62, -POT_FOOT, 0.35)), 0.01, 14)
		tin.cyl(Foundry.CREAM, 0.07, 0.01, KitMesh.xf(Vector3(0.62, 0.145 - POT_FOOT, 0.35)), 0.002, 14)
		tin.rod(Foundry.TIMBER, Vector3(0.63, 0.06, 0.35), Vector3(0.74, 0.32, 0.3), 0.014, 6)
		root.add_child(KitMesh.instance(tin, "restored", false))
	var mark := MeshInstance3D.new()
	var text := TextMesh.new()
	text.text = str(number)
	text.font = FONT
	text.font_size = 32
	text.pixel_size = 0.0145
	text.depth = 0.012
	mark.mesh = text
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.96, 0.93, 0.84) if fresh else Color(0.84, 0.78, 0.66)
	paint.roughness = 0.25 if fresh else 0.9
	mark.material_override = paint
	mark.position = Vector3(0, 0.3 * S, 0.388 * S)
	mark.rotation_degrees.x = 14.0
	root.add_child(mark)
	return root


static func _soil() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.1, 0.07)
	m.roughness = 1.0
	return m


## stems, height, petals of a flower and their length, how far they stand up, heads along the stem, colours.
const KINDS: Array[Dictionary] = [
	{"n": 7, "h": 0.5, "petals": 10, "long": 0.105, "up": 0.25, "heads": 1, "col": Color(0.96, 0.94, 0.88), "mid": Color(0.94, 0.7, 0.16)},
	{"n": 6, "h": 0.52, "petals": 6, "long": 0.13, "up": 1.1, "heads": 1, "col": Color(0.93, 0.42, 0.33), "mid": Color(0.9, 0.75, 0.3)},
	{"n": 5, "h": 0.82, "petals": 5, "long": 0.07, "up": 0.7, "heads": 5, "col": Color(0.55, 0.42, 0.8), "mid": Color(0.85, 0.8, 0.95)},
	{"n": 8, "h": 0.4, "petals": 13, "long": 0.085, "up": 0.55, "heads": 1, "col": Color(0.97, 0.6, 0.14), "mid": Color(0.75, 0.36, 0.08)},
	{"n": 6, "h": 0.62, "petals": 5, "long": 0.12, "up": 0.45, "heads": 1, "col": Color(0.92, 0.55, 0.68), "mid": Color(0.35, 0.25, 0.3)},
	{"n": 8, "h": 0.55, "petals": 9, "long": 0.09, "up": 0.6, "heads": 1, "col": Color(0.33, 0.5, 0.88), "mid": Color(0.2, 0.26, 0.6)},
	{"n": 4, "h": 0.85, "petals": 14, "long": 0.15, "up": 0.2, "heads": 1, "col": Color(0.98, 0.78, 0.2), "mid": Color(0.36, 0.22, 0.12)},
]


## The plant of pot i, standing on its soil. Its material's `bloom`: 0 dry and hanging, 1 in flower.
static func plant(i: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = KitMesh.cached("parcel_plant:%d" % i, func() -> Resource: return _plant_mesh(i)) as Mesh
	mi.material_override = material(PLANT, {"bloom": 0.0})
	mi.extra_cull_margin = 0.5
	mi.position.y = 0.63 * 0.88
	return mi


static func _plant_mesh(i: int) -> ArrayMesh:
	var up: Soup = _plant_arrays(KINDS[i % KINDS.size()], i, false)
	var dry: Soup = _plant_arrays(KINDS[i % KINDS.size()], i, true)
	var hang := PackedFloat32Array()
	for k: int in up.v.size():
		var d: Vector3 = dry.v[k] - up.v[k]
		hang.append_array([d.x, d.y, d.z, 0.0])
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = up.v
	a[Mesh.ARRAY_NORMAL] = up.n
	a[Mesh.ARRAY_COLOR] = up.c
	a[Mesh.ARRAY_CUSTOM0] = hang
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m


class Soup:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()


## The same triangles in the same order, fresh or dry, so that one can turn into the other.
static func _plant_arrays(kind: Dictionary, seed_v: int, dry: bool) -> Soup:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + seed_v
	var out := Soup.new()
	var n: int = kind["n"]
	for s: int in n:
		var a: float = TAU * s / n + rng.randf_range(-0.3, 0.3)
		var dir := Vector3(cos(a), 0, sin(a))
		var far: float = 0.02 if s == 0 else rng.randf_range(0.12, 0.32)
		var h: float = float(kind["h"]) * rng.randf_range(0.82, 1.12)
		var root: Vector3 = dir * minf(far * 0.4, 0.12)
		var way: Array[Vector3] = []
		for k: int in 7:
			var t: float = k / 6.0
			if dry:
				way.append(root + dir * h * 0.52 * sin(t * 1.9) + Vector3.UP * h * (1.5 * t - 1.15 * t * t))
			else:
				way.append(root + dir * far * t * t + Vector3.UP * h * t)
		var green := Color(0.27, 0.44, 0.17, 0.0).lerp(Color(0.38, 0.55, 0.22, 0.0), rng.randf())
		for k: int in 6:
			for e: int in 3:
				var o0 := Vector3(cos(TAU * e / 3.0), 0, sin(TAU * e / 3.0)) * 0.011
				var o1 := Vector3(cos(TAU * (e + 1) / 3.0), 0, sin(TAU * (e + 1) / 3.0)) * 0.011
				_quad(out, way[k] + o0, way[k] + o1, way[k + 1] + o0, way[k + 1] + o1, green, (o0 + o1).normalized())
		for k: int in 4:
			var t: float = 0.12 + 0.19 * k
			var from: Vector3 = _on(way, t)
			var la: float = a + k * 2.4 + rng.randf_range(-0.4, 0.4)
			_leaf(out, from, Vector3(cos(la), 0, sin(la)), h * rng.randf_range(0.26, 0.36), dry, green.lightened(0.06 * k))
		var heads: int = kind["heads"]
		for k: int in heads:
			var t: float = 1.0 - 0.13 * k
			var ahead: Vector3 = (_on(way, t) - _on(way, t - 0.1)).normalized()
			if not dry:
				ahead = (ahead + dir * 0.25 + Vector3(0, 0, 0.45)).normalized()
			var at: Vector3 = _on(way, t) + (Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * 0.035 if heads > 1 else Vector3.ZERO)
			_flower(out, at, ahead, kind, dry, 1.0 + 0.12 * k)
	return out


static func _on(way: Array[Vector3], t: float) -> Vector3:
	var f: float = clampf(t, 0.0, 1.0) * (way.size() - 1)
	var k: int = mini(int(f), way.size() - 2)
	return way[k].lerp(way[k + 1], f - k)


static func _leaf(out: Soup, from: Vector3, dir: Vector3, long: float, dry: bool, col: Color) -> void:
	var side: Vector3 = dir.cross(Vector3.UP)
	var last: Array[Vector3] = [from, from, from]
	for k: int in range(1, 5):
		var t: float = k / 4.0
		var mid: Vector3 = from + (dir * long * 0.35 * sin(t * 2.0) + Vector3.DOWN * long * 0.55 * t * t if dry else dir * long * t + Vector3.UP * long * (0.75 * t - 0.6 * t * t))
		var w: float = long * 0.17 * sin(minf(t * 1.1 + 0.15, 1.0) * PI) * (0.35 if dry else 1.0)
		var lift: Vector3 = Vector3.UP * w * 0.35
		var now: Array[Vector3] = [mid - side * w + lift, mid, mid + side * w + lift]
		_quad(out, last[0], last[1], now[0], now[1], col, (Vector3.UP - side * 0.3).normalized())
		_quad(out, last[1], last[2], now[1], now[2], col, (Vector3.UP + side * 0.3).normalized())
		last = now


static func _flower(out: Soup, at: Vector3, ahead: Vector3, kind: Dictionary, dry: bool, size: float) -> void:
	var u: Vector3 = ahead.cross(Vector3.RIGHT if absf(ahead.x) < 0.8 else Vector3.UP).normalized()
	var v: Vector3 = ahead.cross(u)
	var n: int = kind["petals"]
	var long: float = float(kind["long"]) * size * (0.42 if dry else 1.0)
	var open: float = 1.45 if dry else float(kind["up"])
	var col: Color = kind["col"]
	col.a = 1.0
	for k: int in n:
		var a: float = TAU * k / n
		var o: Vector3 = u * cos(a) + v * sin(a)
		var s: Vector3 = ahead.cross(o)
		var lay: float = open + (0.22 if k % 2 == 1 else 0.0)
		var d1: Vector3 = o * cos(lay) + ahead * sin(lay)
		var d2: Vector3 = o * cos(lay * 0.7) + ahead * sin(lay * 0.7)
		var w: float = long * minf(2.6 / n, 0.42)
		var foot: Vector3 = at + o * long * 0.12
		var mid: Vector3 = foot + d1 * long * 0.6
		var tip: Vector3 = mid + d2 * long * 0.4
		var nrm: Vector3 = (ahead - o * sin(lay) * 0.5).normalized()
		_quad(out, foot - s * w * 0.35, foot + s * w * 0.35, mid - s * w, mid + s * w, col.darkened(0.12), nrm)
		_quad(out, mid - s * w, mid + s * w, tip - s * w * 0.45, tip + s * w * 0.45, col, nrm)
	var mid_col: Color = kind["mid"]
	mid_col.a = 1.0
	var r: float = long * 0.3
	for k: int in 6:
		var a0: float = TAU * k / 6.0
		var a1: float = TAU * (k + 1) / 6.0
		var p0: Vector3 = at + (u * cos(a0) + v * sin(a0)) * r
		var p1: Vector3 = at + (u * cos(a1) + v * sin(a1)) * r
		var top: Vector3 = at + ahead * r * 0.8
		_quad(out, p0, p1, top, top, mid_col, (ahead + (p0 + p1 - at * 2.0).normalized() * 0.5).normalized())


static func _quad(out: Soup, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, n: Vector3) -> void:
	for p: Vector3 in [a, b, c, c, b, d]:
		out.v.append(p)
		out.n.append(n)
		out.c.append(col)


# --- On the ground ----------------------------------------------------------------------------------

## A soft strip along `pts` (its own places, on the ground).
static func strip(pts: PackedVector3Array, half: float, tint: Color, rough: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var seen := PackedFloat32Array()  # it begins and ends softly
	for k: int in pts.size():
		seen.append(clampf(minf(k, pts.size() - 1 - k) / 2.0, 0.0, 1.0))
	mi.mesh = strip_mesh(pts, seen, half)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = material(GROUND, {"tint": tint, "rough": rough})
	return mi


## `seen`: how much there is of it at each point (none: all of it).
static func strip_mesh(pts: PackedVector3Array, seen: PackedFloat32Array, half: float) -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var run: float = 0.0
	for k: int in pts.size():
		if k > 0:
			run += pts[k].distance_to(pts[k - 1])
		var d: Vector3 = pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]
		var side: Vector3 = d.cross(Vector3.UP).normalized()
		for e: float in [-1.0, 0.0, 1.0]:
			v.append(pts[k] + side * half * e)
			n.append(side.cross(d).normalized())
			uv.append(Vector2(run, e))
			col.append(Color(1, 1, 1, seen[k] if k < seen.size() else 1.0))
		if k > 0:
			for e: int in 2:
				var q: int = (k - 1) * 3 + e
				idx.append_array([q, q + 3, q + 1, q + 1, q + 3, q + 4])
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	if pts.size() > 1:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## Moss that spreads where the water ends and at the feet of the pots: `grow` 0..1.
static func moss(r: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	st.set_color(Color.WHITE)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		st.set_uv(q * 1.05)
		st.add_vertex(Vector3(q.x * r, 0.0, q.y * r))
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = material(GROUND, {"tint": Color(0.27, 0.36, 0.13), "strip": false, "strength": 0.92, "grow": 0.0})
	return mi


## Grass round the bowl and along the wall, on ground of height `low`.
static func tufts(low: Callable) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var at: Array[Transform3D] = []
	for k: int in 70:
		var p: Vector3
		if k < 30:
			var a: float = rng.randf() * TAU
			p = BOWL + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.78, 1.5)
		else:
			var x: float = rng.randf_range(2.6, 11.0)
			p = run_at(x) + run_side(x) * (rng.randf_range(1.3, 1.65) if k % 3 != 0 else rng.randf_range(-0.6, -0.4))
		if p.distance_to(NEW_POT) < 0.95:
			continue
		p.y = float(low.call(p.x, p.z)) - 0.02
		at.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 0.95)), p))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = KitMesh.grass_tuft()
	mm.instance_count = at.size()
	for k: int in at.size():
		mm.set_instance_transform(k, at[k])
	var out := MultiMeshInstance3D.new()
	out.multimesh = mm
	out.material_override = KitMat.foliage("restored")
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out

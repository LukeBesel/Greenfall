extends RefCounted
## What the Pan Light's parcel looks like (story/parcels/tidewell_lens.gd): the pieces of glass, straw, the
## beam, the crank on its deck, and the three marks on the water with their small lamps.

const R: float = 0.95               ## the lens fits the lighthouse's outer ring (HubLandmarks, 1.0 m)
const LEVER: float = 1.05
const DECK := Vector3(6.4, 0.14, 6.2)
const SAND: String = "#b98a5c"
const WARM := Color(1.0, 0.86, 0.62)

const BEAM: String = "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 color : source_color;
uniform float energy = 0.0;
uniform float reach = 60.0;
uniform float r0 = 0.8;
uniform float r1 = 4.0;
uniform float far_fade = 0.0;
varying float along;
void vertex() {
	along = UV.y;
	float r = mix(r0, r1, along);
	VERTEX = vec3(VERTEX.x * r, VERTEX.y * r, along * reach);
}
void fragment() {
	float edge = abs(dot(normalize(NORMAL), VIEW));
	float a = pow(edge, 3.6) * smoothstep(0.0, 0.015, along) * (1.0 - smoothstep(0.86, 1.0, along));
	a *= mix(mix(1.0, 0.45, along), pow(1.0 - along, 2.0), far_fade);
	a *= smoothstep(1.0, 14.0, -VERTEX.z);
	ALBEDO = color * a * energy;
}"
const POOL: String = "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 color : source_color;
uniform float energy = 0.0;
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = color * energy * exp(-d * d * 4.0) * (1.0 - smoothstep(0.7, 1.0, d));
}"
const GLOW: String = "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 color : source_color;
uniform float energy = 0.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float a = exp(-d * d * 7.0) * 0.55 + exp(-d * d * 60.0);
	ALBEDO = color * energy * a * (1.0 - smoothstep(0.75, 1.0, d));
}"
## What falls on the ground behind a piece held to the light: a bright patch in a thin shadow when it is
## clear, a dull shadow when it is cloudy.
const PATCH: String = "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float clear_k = 1.0;
uniform float energy = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p) * (1.0 + 0.05 * sin(atan(p.y, p.x) * 5.0));
	float t = TIME * 0.7;
	float lines = pow(1.0 - abs(sin(p.x * 5.0 + sin(p.y * 4.0 + t) * 1.3)), 3.0) + pow(1.0 - abs(sin(p.y * 6.0 + sin(p.x * 3.0 - t) * 1.2)), 3.0);
	float core = 1.0 - smoothstep(0.35, 0.68, d);
	float body = 1.0 - smoothstep(0.7, 0.98, d);
	vec3 lit = vec3(1.0, 0.95, 0.76) * (1.25 + 0.55 * lines) * energy;
	ALBEDO = mix(vec3(0.06, 0.06, 0.07), lit, core * clear_k);
	ALPHA = body * mix(0.42, mix(0.4, 0.9, core), clear_k);
}"


static func shader(code: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = KitMesh.cached("lens_shader:%d" % code.hash(), func() -> Resource:
		var s := Shader.new()
		s.code = code
		return s) as Shader
	return m


static func quad(code: String, size: Vector2, flat: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	if flat:
		q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	mi.material_override = shader(code)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# --- Glass ------------------------------------------------------------------------------------------

## One third of the lens round the origin, facing +Z: thick in the middle, with the steps of a lighthouse
## lens. `raw`: as it lay in the sand, with a melted edge.
static func third(raw: bool) -> ArrayMesh:
	return KitMesh.cached("lens_third:%s" % raw, func() -> Resource:
		var rings: int = 12
		var fan: int = 14
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var at := func(i: int, j: int, side: float) -> Vector3:
			var k: float = float(i) / rings
			var a: float = lerpf(0.02, TAU / 3.0 - 0.02, float(j) / fan)
			var r: float = maxf(k, 0.02) * R
			if raw:
				r *= 1.0 + (0.07 * sin(a * 7.0) + 0.05 * sin(a * 13.0 + 1.0)) * k
			var thick: float = 0.03 + 0.09 * (1.0 - k * k) + (0.0 if raw else 0.03 * (1.0 - fposmod(k * 4.0, 1.0)))
			return Vector3(cos(a) * r, sin(a) * r, thick * side)
		var tri := func(group: int, a: Vector3, b: Vector3, c: Vector3) -> void:
			st.set_smooth_group(group)
			for v: Vector3 in [a, b, c]:
				st.set_uv(Vector2(v.x, v.y))
				st.add_vertex(v)
		for side: float in [1.0, -1.0]:
			for i: int in rings:
				for j: int in fan:
					var a: Vector3 = at.call(i, j, side)
					var b: Vector3 = at.call(i + 1, j, side)
					var c: Vector3 = at.call(i + 1, j + 1, side)
					var e: Vector3 = at.call(i, j + 1, side)
					if side > 0.0:
						tri.call(0, a, c, b)
						tri.call(0, a, e, c)
					else:
						tri.call(1, a, b, c)
						tri.call(1, a, c, e)
		for j: int in fan:
			var a: Vector3 = at.call(rings, j, 1.0)
			var b: Vector3 = at.call(rings, j + 1, 1.0)
			var c: Vector3 = at.call(rings, j + 1, -1.0)
			var e: Vector3 = at.call(rings, j, -1.0)
			tri.call(2, a, b, c)
			tri.call(2, a, c, e)
		for i: int in rings:
			for j: int in [0, fan]:
				var a: Vector3 = at.call(i, j, 1.0)
				var b: Vector3 = at.call(i + 1, j, 1.0)
				var c: Vector3 = at.call(i + 1, j, -1.0)
				var e: Vector3 = at.call(i, j, -1.0)
				if j == 0:
					tri.call(3, a, b, c)
					tri.call(3, a, c, e)
				else:
					tri.call(4, a, c, b)
					tri.call(4, a, e, c)
		st.generate_normals()
		return st.commit()) as ArrayMesh


## "clear", "cloudy", or "dusty": how each of them looks before somebody has held it to the light.
static func glass(kind: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.metallic_specular = 0.8
	m.rim_enabled = true
	m.rim = 0.7
	match kind:
		"clear":
			m.albedo_color = Color(0.3, 0.74, 0.72, 0.55)
			m.roughness = 0.04
		"cloudy":
			m.albedo_color = Color(0.86, 0.88, 0.8, 0.9)
			m.roughness = 0.6
			m.rim = 0.2
		_:
			m.albedo_color = Color(0.42, 0.58, 0.5, 0.88)
			m.roughness = 0.35
	m.emission_enabled = true
	m.emission = WARM
	m.emission_energy_multiplier = 0.0
	return m


## A third with its middle at the origin, `size` times as large.
static func piece(kind: String, size: float, raw: bool) -> Node3D:
	var out := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = third(raw)
	mi.material_override = glass(kind)
	mi.position = -Vector3(cos(PI / 3.0), sin(PI / 3.0), 0) * R * 0.6
	var turn := Node3D.new()
	turn.rotation.z = -PI / 3.0 + PI * 0.5
	turn.scale = Vector3.ONE * size
	turn.add_child(mi)
	out.add_child(turn)
	return out


## The glass as the lightning left it: standing out of a low crust of melted sand, with the branches the
## bolt burnt into the ground.
static func find(kind: String, seed_: int) -> Node3D:
	var out := Node3D.new()
	var b := KitMesh.Builder.new(300 + seed_, {}, "repaired")
	b.add("paint:" + SAND, KitMesh.lathe(PackedVector3Array([Vector3(0.95, -0.12, 0), Vector3(0.72, 0.05, 0), Vector3(0.4, 0.14, 0), Vector3(0, 0.17, 0)]), 18), Transform3D(Basis().scaled(Vector3(1.0, 1.0, 0.72)), Vector3.ZERO))
	for k: int in 7:
		var a: float = TAU * k / 7.0 + b.rng.randf() * 0.5
		var s: float = b.rng.randf_range(0.09, 0.2)
		b.add("paint:#7d5a3c", KitMesh.pebble(k % 5), Transform3D(Basis(Vector3.UP, a * 3.0).scaled(Vector3.ONE * s), Vector3(cos(a) * 0.62, 0.02, sin(a) * 0.42)))
	# One long branch and a short one that leaves it, half sunk in the ground.
	var way: float = 0.6 + b.rng.randf() * 1.2
	var bolt := PackedVector3Array()
	for i: int in 9:
		bolt.append(Vector3(0.35 + i * 0.2, 0.05 - 0.008 * i, sin(i * 1.7 + seed_) * 0.1).rotated(Vector3.UP, way))
	b.tube("paint:#8d6a4a", bolt, 0.055, 7)
	var twig := PackedVector3Array()
	for i: int in 5:
		twig.append(bolt[4] + Vector3(i * 0.13, -0.012 * i, i * 0.12 + 0.03 * sin(i * 2.1)).rotated(Vector3.UP, way))
	b.tube("paint:#8d6a4a", twig, 0.04, 6)
	out.add_child(KitMesh.instance(b, "restored", false))
	var p: Node3D = piece(kind, 0.9, true)
	p.position = Vector3(0, 0.52, 0)
	p.rotation_degrees = Vector3(-24, seed_ * 47.0, 14 - 9 * (seed_ % 4))
	out.add_child(p)
	return out


static func straw(half: float, n: int = 90) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = KitMesh.cached("lens_straw:%.2f:%d" % [half, n], func() -> Resource:
		var b := KitMesh.Builder.new(41, {}, "repaired")
		for k: int in n:
			var at := Vector3(b.rng.randf_range(-half, half), b.rng.randf_range(-0.02, 0.07), b.rng.randf_range(-half, half))
			var a: float = b.rng.randf() * TAU
			var l: float = b.rng.randf_range(0.1, 0.22)
			var to := Vector3(cos(a) * l, b.rng.randf_range(-0.04, 0.09), sin(a) * l)
			b.rod(["paint:#d9b45c", "paint:#c79a42", "paint:#e6cb84"][k % 3], (at - to).clamp(Vector3(-half, -1, -half), Vector3(half, 1, half)), (at + to).clamp(Vector3(-half, -1, -half), Vector3(half, 1, half)), 0.011, 4)
		return b.commit()) as ArrayMesh
	KitMat.apply(mi, "repaired", false)
	return mi


## An old mirror for the back of the lamp, facing +Z.
static func mirror() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = KitMesh.cached("lens_mirror", func() -> Resource:
		var b := KitMesh.Builder.new(9, {}, "repaired")
		var dish := PackedVector3Array()
		for k: int in 9:
			var r: float = R * k / 8.0
			dish.append(Vector3(r, 0.2 * (r / R) * (r / R), 0))
		var back: PackedVector3Array = dish.duplicate()
		back.reverse()
		b.add("steel", KitMesh.lathe(back, 28), KitMesh.xf(Vector3.ZERO, Vector3(90, 0, 0)))
		for k: int in back.size():
			back[k].y -= 0.03
		back.reverse()
		b.add("paint:#6b5a44", KitMesh.lathe(back, 28), KitMesh.xf(Vector3.ZERO, Vector3(90, 0, 0)))
		return b.commit()) as ArrayMesh
	var tin := StandardMaterial3D.new()
	tin.albedo_color = Color(0.86, 0.88, 0.88)
	tin.metallic = 0.85
	tin.roughness = 0.22
	tin.cull_mode = BaseMaterial3D.CULL_DISABLED
	KitMat.apply(mi, "repaired", false)
	mi.set_surface_override_material(0, tin)
	return mi


# --- Light ------------------------------------------------------------------------------------------

## A soft cone along +Z. Its length and width are the shader's: reach, r0, r1.
static func beam() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = KitMesh.cached("lens_beam", func() -> Resource:
		var n: int = 36
		var v := PackedVector3Array()
		var nn := PackedVector3Array()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		for i: int in n + 1:
			var d := Vector3(cos(TAU * i / n), sin(TAU * i / n), 0)
			for e: int in 9:
				v.append(d)
				nn.append(d)
				uv.append(Vector2(float(i) / n, e / 8.0))
				if i < n and e < 8:
					var a: int = i * 9 + e
					idx.append_array([a, a + 1, a + 10, a, a + 10, a + 9])
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = nn
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return m) as ArrayMesh
	mi.material_override = shader(BEAM)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-14, -14, 0), Vector3(28, 28, 190))
	return mi


# --- The crank ----------------------------------------------------------------------------------------

## The deck on the raft's water side, with a rail on three sides. Its top is y 0, the capstan stands at the
## origin and the raft joins at +Z. `drive`: how far the shaft to the lighthouse runs.
static func deck(drive: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = KitMesh.cached("lens_deck:%.2f" % drive, func() -> Resource:
		var b := KitMesh.Builder.new(57, HubLandmarks.language(), "restored")
		var hx: float = DECK.x * 0.5
		var hz: float = DECK.z * 0.5
		var n: int = 13
		for k: int in n:
			var x: float = -hx + (k + 0.5) * DECK.x / n
			b.box(["paint:#8c6f4e", "paint:#7a5f43", "paint:#96795a"][k * 2 % 3], Vector3(DECK.x / n - 0.03, DECK.y, DECK.z), KitMesh.xf(Vector3(x, -DECK.y * 0.5, 0), Vector3(0, 0, b.rng.randf_range(-0.4, 0.4))), 0.025)
		b.box("dark_steel", Vector3(DECK.x - 0.3, 0.26, DECK.z - 0.2), KitMesh.xf(Vector3(0, -0.28, 0)), 0.04)
		for sx: float in [-1.0, 1.0]:
			b.rod("paint:#c8743a", Vector3(sx * (hx - 0.7), -0.72, -hz + 0.3), Vector3(sx * (hx - 0.7), -0.72, hz - 0.3), 0.42, 16)
			b.box("dark_steel", Vector3(0.12, 0.2, DECK.z), KitMesh.xf(Vector3(sx * hx, -0.1, 0)), 0.03)
			KitProps.railing(b, Transform3D.IDENTITY, Vector3(sx * (hx - 0.1), 0, -hz + 0.1), Vector3(sx * (hx - 0.1), 0, hz - 0.1), 0.85, "paint:rail", "restored")
		b.box("dark_steel", Vector3(DECK.x, 0.2, 0.12), KitMesh.xf(Vector3(0, -0.1, -hz)), 0.03)
		KitProps.railing(b, Transform3D.IDENTITY, Vector3(-hx + 0.1, 0, -hz + 0.1), Vector3(hx - 0.1, 0, -hz + 0.1), 0.85, "paint:rail", "restored")
		# The capstan's foot, and the drive that runs under a flat cover to the lighthouse.
		b.cyl("dark_steel", 0.66, 0.1, KitMesh.xf(Vector3.ZERO), 0.03, 24)
		b.add("paint:frame", KitMesh.lathe(PackedVector3Array([Vector3(0.5, 0.1, 1), Vector3(0.44, 0.2, 0), Vector3(0.3, 0.36, 0), Vector3(0.3, 0.6, 1), Vector3(0, 0.6, 0)]), 24))
		for k: int in 8:
			b.box("paint:pipe", Vector3(0.07, 0.34, 0.09), Transform3D(Basis(Vector3.UP, TAU * k / 8.0), Vector3.ZERO) * KitMesh.xf(Vector3(0, 0.3, 0.36)), 0.015)
		b.box("dark_steel", Vector3(0.36, 0.09, drive), KitMesh.xf(Vector3(0, 0.03, drive * 0.5 + 0.5)), 0.03)
		b.box("hazard", Vector3(0.42, 0.05, 0.12), KitMesh.xf(Vector3(0, 0.04, 0.95)), 0.01)
		return b.commit()) as ArrayMesh
	KitMat.apply(mi, "restored", true)
	return mi


## The part that Lumi walks round with: a head with four bars.
static func bars() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = KitMesh.cached("lens_bars", func() -> Resource:
		var b := KitMesh.Builder.new(58, HubLandmarks.language(), "restored")
		b.add("paint:accent", KitMesh.lathe(PackedVector3Array([Vector3(0, 0.6, 0), Vector3(0.36, 0.6, 1), Vector3(0.42, 0.66, 0), Vector3(0.42, 0.86, 0), Vector3(0.36, 0.92, 1), Vector3(0, 0.95, 0)]), 24))
		for k: int in 4:
			var t := Transform3D(Basis(Vector3.UP, TAU * k / 4.0), Vector3(0, 0.76, 0))
			b.rod("paint:#8c6f4e", t * Vector3(0, 0, 0.3), t * Vector3(0, 0, LEVER), 0.05, 10)
			b.rod("paint:hazard", t * Vector3(0, 0, LEVER - 0.16), t * Vector3(0, 0, LEVER + 0.02), 0.062, 10)
		return b.commit()) as ArrayMesh
	KitMat.apply(mi, "restored", true)
	return mi


## On top of the crank: an arrow that shows where the light looks.
static func arrow() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = KitMesh.cached("lens_arrow", func() -> Resource:
		var b := KitMesh.Builder.new(59, HubLandmarks.language(), "restored")
		b.cyl("dark_steel", 0.3, 0.05, KitMesh.xf(Vector3(0, 0.94, 0)), 0.02, 24)
		b.box("trim:warm", Vector3(0.05, 0.02, 0.34), KitMesh.xf(Vector3(0, 1.0, 0.0)), 0.008)
		for s: float in [-1.0, 1.0]:
			b.box("trim:warm", Vector3(0.05, 0.02, 0.17), KitMesh.xf(Vector3(s * 0.05, 1.0, 0.13), Vector3(0, -45.0 * s, 0)), 0.008)
		return b.commit()) as ArrayMesh
	KitMat.apply(mi, "restored", true)
	return mi


# --- The marks ----------------------------------------------------------------------------------------

## A buoy, a rock with a lamp post, or an old boat, origin at the waterline. Child "Lamp": its light.
static func mark(kind: String) -> Node3D:
	var out := Node3D.new()
	var at := Vector3.ZERO
	var b := KitMesh.Builder.new(kind.hash() % 1000, HubLandmarks.language(), "restored")
	match kind:
		"buoy":
			b.add("paint:#b8432f", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.6, 0), Vector3(0.7, -0.5, 1), Vector3(1.15, -0.1, 0), Vector3(1.15, 0.3, 1), Vector3(0.95, 0.42, 1), Vector3(0, 0.5, 0)]), 28))
			b.add("paint:#e9e2d0", KitMesh.lathe(PackedVector3Array([Vector3(1.165, 0.02, 1), Vector3(1.165, 0.18, 1)]), 28))
			for k: int in 4:
				var a: float = TAU * k / 4.0 + PI * 0.25
				b.rod("paint:#b8432f", Vector3(cos(a) * 0.72, 0.42, sin(a) * 0.72), Vector3(cos(a) * 0.26, 2.5, sin(a) * 0.26), 0.05, 8)
				var c: float = a + PI * 0.5
				for h: float in [1.1, 1.8]:
					var r: float = lerpf(0.72, 0.26, (h - 0.42) / 2.08)
					b.rod("dark_steel", Vector3(cos(a) * r, h, sin(a) * r), Vector3(cos(c) * r, h, sin(c) * r), 0.03, 6)
			b.cyl("dark_steel", 0.4, 0.1, KitMesh.xf(Vector3(0, 2.48, 0)), 0.02, 16)
			at = Vector3(0, 2.8, 0)
		"rock":
			for k: int in 6:
				var a: float = TAU * k / 5.0
				var s: float = 1.9 if k == 5 else b.rng.randf_range(0.8, 1.35)
				var p := Vector3(cos(a) * 1.5, -0.35, sin(a) * 1.3) if k < 5 else Vector3(0, -0.4, 0)
				b.add("concrete", KitMesh.pebble(k), Transform3D(Basis(Vector3.UP, a * 2.3).scaled(Vector3(s, s * 1.25, s)), p))
			b.rod("dark_steel", Vector3(0, 0.6, 0), Vector3(0, 3.1, 0), 0.07, 10)
			for k: int in 3:
				var a: float = TAU * k / 3.0
				b.rod("dark_steel", Vector3(cos(a) * 0.6, 0.55, sin(a) * 0.6), Vector3(0, 1.8, 0), 0.035, 6)
			b.box("paint:#e9e2d0", Vector3(0.7, 0.5, 0.05), KitMesh.xf(Vector3(0, 2.45, 0.09)), 0.02)
			b.box("paint:#b8432f", Vector3(0.7, 0.16, 0.055), KitMesh.xf(Vector3(0, 2.45, 0.092)), 0.01)
			b.cyl("dark_steel", 0.22, 0.08, KitMesh.xf(Vector3(0, 3.08, 0)), 0.02, 14)
			at = Vector3(0, 3.38, 0)
		"boat":
			TideProps.add_mesh(b, "paint:#3f6a6c", TideProps.hull_mesh(6.4, 2.3, 1.15, 0.4, 1.7, 0.4), Transform3D(Basis(), Vector3(0, -0.12, 0)), 0)
			TideProps.add_mesh(b, "paint:#b8432f", TideProps.hull_mesh(6.4, 2.3, 1.15, 0.4, 1.7, 0.4), Transform3D(Basis(), Vector3(0, -0.12, 0)), 1)
			b.box("paint:#e9e2d0", Vector3(1.4, 1.15, 1.7), KitMesh.xf(Vector3(0, 1.55, -1.1)), 0.09, 2)
			b.box("paint:#b8432f", Vector3(1.65, 0.12, 2.0), KitMesh.xf(Vector3(0, 2.18, -1.1)), 0.04)
			for s: float in [-1.0, 1.0]:
				b.box("glass", Vector3(0.03, 0.42, 1.1), KitMesh.xf(Vector3(s * 0.71, 1.72, -1.1)), 0.01)
			b.box("glass", Vector3(1.0, 0.42, 0.03), KitMesh.xf(Vector3(0, 1.72, -0.24)), 0.01)
			b.rod("paint:#8c6f4e", Vector3(0, 1.0, 0.7), Vector3(0, 4.3, 0.7), 0.06, 10)
			b.rod("paint:#8c6f4e", Vector3(0, 1.75, 0.65), Vector3(0, 1.95, -0.3), 0.04, 6)
			b.rod("dark_steel", Vector3(0, 4.2, 0.7), Vector3(0, 1.35, 3.0), 0.012, 5)
			b.rod("dark_steel", Vector3(0, 4.2, 0.7), Vector3(0, 2.2, -2.0), 0.012, 5)
			at = Vector3(0, 4.5, 0.7)
	b.cyl("paint:frame", 0.17, 0.06, KitMesh.xf(at + Vector3(0, 0.2, 0)), 0.02, 14)
	out.add_child(KitMesh.instance(b, "restored", false))
	var lamp := MeshInstance3D.new()
	lamp.name = "Lamp"
	var ball := CapsuleMesh.new()
	ball.radius = 0.15
	ball.height = 0.42
	lamp.mesh = ball
	lamp.material_override = lamp_glass(kind)
	lamp.position = at
	var glow: MeshInstance3D = quad(GLOW, Vector2(4.6, 4.6))
	glow.name = "Glow"
	(glow.material_override as ShaderMaterial).set_shader_parameter("color", LAMPS[kind])
	lamp.add_child(glow)
	out.add_child(lamp)
	return out


const LAMPS: Dictionary = {"buoy": Color(0.45, 1.0, 0.62), "rock": Color(1.0, 0.68, 0.32), "boat": Color(1.0, 0.92, 0.74)}


static func lamp_glass(kind: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = (LAMPS[kind] as Color).darkened(0.45)
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = LAMPS[kind]
	m.emission_energy_multiplier = 0.0
	return m

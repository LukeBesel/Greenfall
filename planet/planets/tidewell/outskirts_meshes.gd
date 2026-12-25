extends RefCounted
## [tw-sea] The meshes of Tidewell's outskirts (outskirts_plan.gd names the kinds): one ArrayMesh
## per kind, look and state, built with the art kit (KitMesh / KitMat, the same painted timber and
## steel as the bases in sites.gd / tide_props.gd) with its materials baked into the surfaces, so
## each goes straight into a MultiMesh. y = 0 is the ground (land kinds) or the waterline (water
## kinds); +Z is the front. Ruin: kit state "broken" (rust, faded paint), parts missing or fallen.
## Restored: kit state "restored", whole, lamps lit, nets and salt back.

const Plan := preload("res://planet/planets/tidewell/outskirts_plan.gd")

const Coast := preload("res://planet/planets/tidewell/outskirts_coast.gd")
const Rocks := preload("res://planet/planets/tidewell/outskirts_rocks.gd")
const KIT_CODE: ShaderInclude = preload("res://art/kit/kit_surface.gdshaderinc")

const TIMBER := Coast.WOOD
const TIMBER_D := Coast.WOOD_D
const TIMBER_GREY := Coast.WOOD_GREY
const ROPE := Coast.ROPE
## [boards restored, boards as a ruin, roof restored, roof as a ruin] per shack look.
const SHACKS: Array = [
	["wood:#d8d2c2", "wood:#b9b1a1", "paint:#8c3d33", "rusty"],
	["wood:#4a4643", "wood:#5a544d", "paint:#7b8688", "rusty"],
	["wood:#7fa0ac", "wood:#7f8d8e", "paint:#7b8688", "paint:#6b7274"],
	["wood:#b98a4e", "wood:#8f7d63", "paint:#4f6470", "rusty"],
	["wood:#a9574a", "wood:#85645a", "paint:#7b8688", "paint:#75695f"],
]
const HULLS: Array[String] = ["paint:#5d8794", "paint:#d6d0c2", "paint:#b4653c"]
const ANTIFOUL := "paint:#a3301f"


## Far pieces are built with this builder: the same parts as plain boxes and five-sided rods
## (a bevelled kit box is 40-odd triangles, a plain one 12), sticks and small fittings left out.
class Lite:
	extends KitMesh.Builder

	func box(key: String, size: Vector3, t: Transform3D = Transform3D.IDENTITY, _bevel: float = -1.0, _seg: int = 1) -> void:
		var hi: float = maxf(size.x, maxf(size.y, size.z))
		var mid: float = size.x + size.y + size.z - hi - minf(size.x, minf(size.y, size.z))
		if hi < 0.5 or mid < 0.12:
			return
		add(key, KitMesh._prim("twsea_box_%s" % size, Coast.plain_box.bind(size)), t)

	func cyl(key: String, radius: float, height: float, t: Transform3D = Transform3D.IDENTITY, _bevel: float = -1.0, _sides: int = 16) -> void:
		if maxf(radius * 2.0, height) < 0.5:
			return
		add(key, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 1), Vector3(radius, 0, 1), Vector3(radius, height, 1), Vector3(0, height, 1)]), 6), t)

	func rod(key: String, a: Vector3, b: Vector3, radius: float, _sides: int = 8) -> void:
		var d: Vector3 = b - a
		var l: float = d.length()
		if l < 0.8 or radius < 0.04:
			return
		add(key, KitMesh.lathe(PackedVector3Array([Vector3(radius, 0, 1), Vector3(radius, l, 1), Vector3(0, l, 1)]), 4), KitMesh.look_y(a, d))

	func tube(key: String, pts: PackedVector3Array, radius: float, _sides: int = 8, _bend: float = 0.0) -> void:
		var r: float = maxf(radius, 0.05)
		for i: int in pts.size() - 1:
			var d: Vector3 = pts[i + 1] - pts[i]
			add(key, KitMesh.lathe(PackedVector3Array([Vector3(r, 0, 1), Vector3(r, d.length(), 1)]), 3), KitMesh.look_y(pts[i], d))


static func build(kind: int, variant: int, restored: bool, far: bool = false) -> ArrayMesh:
	if kind == Plan.K_TRACK:
		return _track(restored)
	if kind == Plan.K_BUOY:
		return _buoy(restored, far)
	match kind:
		Plan.K_STACK: return Rocks.stack(variant, restored, far)
		Plan.K_SKERRY: return Rocks.skerry(variant, restored, far)
		Plan.K_ROCKS: return Rocks.boulders(variant, restored, far)
		Plan.K_MARRAM: return Coast.marram(variant, restored, far)
	var pal: Dictionary = {"main": "white", "accent": "sky"}
	var st: String = "restored" if restored else "broken"
	var b: KitMesh.Builder = Lite.new(7001 + kind * 31 + variant * 7, pal, st) if far else KitMesh.Builder.new(7001 + kind * 31 + variant * 7, pal, st)
	if far:
		b.set_meta("lite", true)
	match kind:
		Plan.K_SEAMARK: Coast.seamark(b, variant, restored)
		Plan.K_PONTOON: Coast.pontoon(b, restored)
		Plan.K_MARK: Coast.mark(b, variant, restored)
		Plan.K_RIBS: Coast.ribs(b, variant, restored)
		Plan.K_DRIFT: Coast.drift(b, variant, restored)
		Plan.K_FENCE: Coast.fence(b, variant, restored)
		Plan.K_POTS: Coast.pots(b, variant, restored)
		Plan.K_POST: _post(b, restored)
		Plan.K_DOLPHIN: _dolphin(b, variant, restored)
		Plan.K_SHACK: _shack(b, variant, restored)
		Plan.K_SHED: _shed(b, restored)
		Plan.K_RACK: _rack(b, variant, restored)
		Plan.K_SALTPAN: _saltpan(b, restored)
		Plan.K_MANGROVE: _mangrove(b, variant, restored)
		Plan.K_BOAT: _boat(b, variant, restored)
		Plan.K_WORKBOAT: _workboat(b, variant, restored)
		Plan.K_PIER: _jetty(b, 2.2, Plan.SIZE[Plan.K_PIER].z, restored, false)
		Plan.K_CAUSEWAY: _jetty(b, 2.8, Plan.SIZE[Plan.K_CAUSEWAY].z, restored, true)
		Plan.K_RIG: _rig(b, restored)
		Plan.K_WRECK: _wreck(b)
		Plan.K_FLOATS: _floats(b, restored)
	return _bake(b, restored)


## The builder's mesh with the kit materials of its state set on the surfaces (a MultiMesh has no
## per-surface overrides).
static func _bake(b: KitMesh.Builder, restored: bool) -> ArrayMesh:
	var m: ArrayMesh = b.commit()
	var state: String = "restored" if restored else "broken"
	for s: int in m.get_surface_count():
		m.surface_set_material(s, _turned(KitMat.for_key(m.surface_get_name(s), state, restored), restored))
	return m


## The kit's surface shader works out its light in fragment(), where MODEL_MATRIX leaves out the
## turn of a MultiMesh's instance: every piece here was lit as if it stood at the pole, unturned.
## The same shader with that turn carried over from vertex(), and a ruin's paint gone in thin
## streaks and at the edges, not in blots. RIDE and WET go in with it, so what floats and what is wet
## costs no shader and no draw of its own.
static var _kit_shader: Shader
static var _turned_mats: Dictionary = {}
static var _skinned_mats: Dictionary = {}

const RIDE_VARS: String = """varying mat3 to_world;
varying flat float in_sea;   // 1 stands in the sea, 0.5 floats on it, 0 on land
varying flat float lap;      // 0..1: how high the water stands at this piece now
varying flat float splashed; // 1 as a wave has just gone over, 0 dry again
uniform bool skin_on = false;  // a scanned model: base_alb / base_nrm / base_arm laid on by its own UVs
"""
## INSTANCE_CUSTOM (outskirts_field.gd _custom_of; all 0 on a mesh that is no MultiMesh): r how freely the
## piece rides the waves (0 stands fast), g its own beat, b in_sea, a 1 for a line of floats, each on
## its own water, with the stakes at its ends fast in the bed.
const RIDE: String = """
	float beat = INSTANCE_CUSTOM.g * 6.2831853;
	in_sea = INSTANCE_CUSTOM.b;
	lap = 0.5 + 0.3 * sin(TIME * 0.8 + beat) + 0.2 * sin(TIME * 0.47 + beat * 1.7);
	float since = fract(TIME / 17.0 + INSTANCE_CUSTOM.g);
	splashed = smoothstep(0.0, 0.02, since) * (1.0 - smoothstep(0.12, 0.85, since));
	float free = INSTANCE_CUSTOM.r;
	if (free > 0.0) {
		if (INSTANCE_CUSTOM.a > 0.5) {
			VERTEX.y += sin(TIME * 0.9 + VERTEX.z * 0.8 + beat) * 0.05 * free * (1.0 - smoothstep(4.95, 5.3, abs(VERTEX.z)));
		} else {
			float roll = 0.045 * free * sin(TIME * 0.67 + beat * 2.3);
			float pitch = 0.012 * free * sin(TIME * 0.53 + beat * 1.3);
			mat3 ride = mat3(vec3(cos(roll), sin(roll), 0.0), vec3(-sin(roll), cos(roll), 0.0), vec3(0.0, 0.0, 1.0))
				* mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(pitch), sin(pitch)), vec3(0.0, -sin(pitch), cos(pitch)));
			VERTEX = ride * VERTEX;
			VERTEX.y += (0.6 * sin(TIME * 0.8 + beat) + 0.4 * sin(TIME * 1.13 + beat * 1.7)) * 0.05 * free;
			NORMAL = ride * NORMAL;
			to_world = to_world * ride;
		}
	}
}"""
## What the sea does to timber and steel: weed below the waterline, a dark wet edge that rises and
## falls, and boards along a pier's sides that a wave has wetted and that dry again.
const WET: String = """	if (in_sea > 0.0) {
		float rag = (big - 0.5) * 0.14;
		float weed = (1.0 - smoothstep(0.0, 0.22, opos.y + rag)) * in_sea;
		float soaked = 1.0 - smoothstep(0.08 + 0.16 * lap, 0.18 + 0.16 * lap, opos.y + rag);
		soaked = max(soaked, splashed * step(0.9, in_sea) * (1.0 - smoothstep(0.62, 0.8, opos.y)) * smoothstep(0.5, 1.0, abs(opos.x) + (big - 0.5) * 0.9));
		alb = max(mix(alb, alb * vec3(0.5, 0.56, 0.42), weed * 0.7) * (1.0 - 0.4 * soaked), vec3(0.03));
		rough = mix(rough, 0.36, soaked * 0.8);
	}
"""
## A scanned model under the same shader, so that it can ride too: its pictures by its own UVs, the
## bumps by the turn of the UVs over the surface (the light copy of a model has no tangents).
const SKIN: String = """	if (skin_on) {
		vec3 nv = normalize(NORMAL);
		vec3 px = dFdx(VERTEX);
		vec3 py = dFdy(VERTEX);
		vec2 ux = dFdx(vgrain);
		vec2 uy = dFdy(vgrain);
		vec3 a1 = cross(py, nv);
		vec3 a2 = cross(nv, px);
		float side = sign(dot(px, a1));
		vec3 tu = (a1 * ux.x + a2 * uy.x) * side;
		vec3 tv = (a1 * ux.y + a2 * uy.y) * side;
		float unit = inversesqrt(max(max(dot(tu, tu), dot(tv, tv)), 1e-12));
		vec2 bump = texture(base_nrm, vgrain).xy * 2.0 - 1.0;
		vec3 arm = texture(base_arm, vgrain).rgb;
		float soaked = in_sea > 0.0 ? 1.0 - smoothstep(0.06 + 0.12 * lap, 0.14 + 0.12 * lap, opos.y) : 0.0;
		NORMAL = normalize(nv * sqrt(max(1.0 - dot(bump, bump), 0.05)) + (tu * bump.x - tv * bump.y) * unit);
		ALBEDO = texture(base_alb, vgrain).rgb * base_tint.rgb * (1.0 - 0.4 * soaked);
		ROUGHNESS = clamp(mix(arm.g, 0.36, soaked * 0.8), 0.32, 1.0);
		METALLIC = arm.b * base_metallic;
		AO = mix(1.0, arm.r, ao_strength);
	} else {
"""


static func kit_shader() -> Shader:
	if _kit_shader == null:
		var code: String = ("shader_type spatial;\n" + KIT_CODE.code).replace("\r\n", "\n")
		code = code.replace("void vertex() {", RIDE_VARS + "void vertex() {\n\tto_world = mat3(MODEL_MATRIX);")
		code = code.replace("\tvgrain = UV;\n}", "\tvgrain = UV;" + RIDE)
		code = code.replace("void fragment() {\n", "void fragment() {\n" + SKIN)
		code = code.replace("(MODEL_MATRIX * vec4(on, 0.0))", "vec4(to_world * on, 0.0)")
		code = code.replace("\tALBEDO = clamp(alb, 0.0, 1.0);", WET + "\tALBEDO = clamp(alb, 0.0, 1.0);")
		_kit_shader = Shader.new()
		_kit_shader.code = code.strip_edges(false, true) + "\n}\n"
	return _kit_shader


## A scanned model's own material under kit_shader(); null if it has not the three pictures.
static func _skinned(m: Material) -> ShaderMaterial:
	var from := m as BaseMaterial3D
	if from == null or from.albedo_texture == null or from.normal_texture == null or from.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return null
	var arm: Texture2D = from.orm_texture if from is ORMMaterial3D else from.roughness_texture
	if arm == null:
		return null
	if not _skinned_mats.has(m):
		var t := ShaderMaterial.new()
		t.shader = kit_shader()
		t.set_shader_parameter("skin_on", true)
		t.set_shader_parameter("base_alb", from.albedo_texture)
		t.set_shader_parameter("base_nrm", from.normal_texture)
		t.set_shader_parameter("base_arm", arm)
		t.set_shader_parameter("base_tint", from.albedo_color)
		t.set_shader_parameter("base_metallic", from.metallic)
		t.set_shader_parameter("ao_strength", 1.0 if from is ORMMaterial3D or from.ao_texture != null else 0.0)
		_skinned_mats[m] = t
	return _skinned_mats[m]


## Surface s of a mesh with every triangle turned to face the other way.
static func _inside_out(src: Mesh, s: int) -> ArrayMesh:
	var a: Array = src.surface_get_arrays(s)
	var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx := PackedInt32Array()
	if a[Mesh.ARRAY_INDEX] != null:
		idx = a[Mesh.ARRAY_INDEX]
	if idx.is_empty():
		idx = PackedInt32Array(range(at.size()))
	for i: int in range(0, idx.size(), 3):
		var k: int = idx[i + 1]
		idx[i + 1] = idx[i + 2]
		idx[i + 2] = k
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i: int in n.size():
		n[i] = -n[i]
	var turned: Array = []
	turned.resize(Mesh.ARRAY_MAX)
	turned[Mesh.ARRAY_VERTEX] = at
	turned[Mesh.ARRAY_NORMAL] = n
	turned[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_TEX_UV]
	turned[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, turned)
	return out


static func _turned(m: Material, restored: bool) -> Material:
	var sm := m as ShaderMaterial
	if sm == null or sm.shader != KitMat.SHADER:
		return m
	if not _turned_mats.has(m):
		var t: ShaderMaterial = sm.duplicate()
		t.shader = kit_shader()
		if not restored:
			t.set_shader_parameter("patch_wear", 0.2)
			t.set_shader_parameter("edge_wear", 0.6)
		if sm.resource_name.begins_with("rusty"):  # old brown rust, not fresh orange
			t.set_shader_parameter("rust", 0.55)
			t.set_shader_parameter("base_tint", Color(0.5, 0.43, 0.4))
		_turned_mats[m] = t
	return _turned_mats[m]


static func X(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


# --- Routes --------------------------------------------------------------------------------

## One strip of the causeway track along +Z, a unit long (scaled to its length per instance): a
## boardwalk of weathered boards between two timber kerbs (outskirts_track.gdshader), skirts down the sides so it bridges a dip.
static func _track(restored: bool) -> ArrayMesh:
	var hw: float = 1.3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deck := Color(1, 1, 1, 1)  # alpha: outskirts_track.gdshader's boards / kerbs
	var kerb := Color(1, 1, 1, 0)
	var parts: Array = [[-hw + 0.14, hw - 0.14, 0.0, deck], [-hw, -hw + 0.14, 0.05, kerb], [hw - 0.14, hw, 0.05, kerb]]
	for pt: Array in parts:
		var x0: float = pt[0]
		var x1: float = pt[1]
		var y: float = pt[2]
		st.set_color(pt[3])
		st.set_normal(Vector3.UP)
		for v: Vector3 in [Vector3(x0, y, 0), Vector3(x1, y, 0), Vector3(x1, y, 1), Vector3(x0, y, 0), Vector3(x1, y, 1), Vector3(x0, y, 1)]:
			st.add_vertex(v)
		if y > 0.0:
			for sx: float in [x0, x1]:
				var out: float = -1.0 if sx == x0 else 1.0
				st.set_normal(Vector3(out, 0, 0))
				var q: Array = [Vector3(sx, y, 0), Vector3(sx, -0.7, 0), Vector3(sx, -0.7, 1), Vector3(sx, y, 0), Vector3(sx, -0.7, 1), Vector3(sx, y, 1)]
				if out > 0.0:
					q = [q[0], q[2], q[1], q[3], q[5], q[4]]
				for v2: Vector3 in q:
					st.add_vertex(v2)
	var m: ArrayMesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://planet/planets/tidewell/outskirts_track.gdshader")
	mat.set_shader_parameter("tint", Color(0.62, 0.55, 0.46) if restored else Color(0.44, 0.4, 0.36))
	mat.set_shader_parameter("missing", 0.0 if restored else 0.09)
	m.surface_set_material(0, mat)
	return m


## The channel buoy: the scanned ocean buoy (art/vendor/polyhaven), riding the water (RIDE).
static func _buoy(restored: bool, far: bool = false) -> ArrayMesh:
	if AssetLib.has_model("ocean_buoy"):
		var src: Mesh = AssetLib.model_mesh_lite("ocean_buoy", 180 if far else 700)
		var aabb: AABB = AssetLib.model_aabb("ocean_buoy")
		if src != null and src.get_surface_count() > 0 and aabb.size.y > 0.01:
			var k: float = 2.3 / aabb.size.y
			var xf := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * k), Vector3(0, -aabb.position.y * k - 0.5, 0))
			var out := ArrayMesh.new()
			for s: int in src.get_surface_count():
				var skin: ShaderMaterial = _skinned(src.surface_get_material(s))
				var st := SurfaceTool.new()
				st.append_from(src, s, xf)
				# kit_shader() leaves out what faces away: a model meant to be seen from both sides gets its inside.
				if skin != null and (src.surface_get_material(s) as BaseMaterial3D).cull_mode == BaseMaterial3D.CULL_DISABLED:
					st.append_from(_inside_out(src, s), 0, xf)
				st.commit(out)
				out.surface_set_material(out.get_surface_count() - 1, skin if skin != null else src.surface_get_material(s))
			return out
	var b := KitMesh.Builder.new(11, {}, "restored" if restored else "broken")
	b.cyl("paint:red", 0.55, 0.7, X(Vector3(0, -0.3, 0)), 0.2, 14)
	b.cyl("paint:red", 0.12, 1.5, X(Vector3(0, 0.4, 0)), 0.02, 8)
	b.cyl("paint:white", 0.2, 0.25, X(Vector3(0, 1.9, 0)), 0.05, 8)
	return _bake(b, restored)


## A way post beside the track: a timber post on a cairn with two boards pointing along the way.
static func _post(b: KitMesh.Builder, restored: bool) -> void:
	var lean: Vector3 = Vector3.ZERO if restored else Vector3(5, 0, -4)
	var t: Transform3D = X(Vector3.ZERO, lean)
	b.box(TIMBER_D, Vector3(0.16, 3.2, 0.16), t * X(Vector3(0, 1.0, 0)), 0.02)
	b.box("wood:#d8d2c2", Vector3(0.06, 0.24, 0.95), t * X(Vector3(0.11, 2.25, 0.3)), 0.015)
	b.box("paint:sky", Vector3(0.065, 0.24, 0.2), t * X(Vector3(0.11, 2.25, 0.68)), 0.015)
	if restored:
		b.box("wood:#d8d2c2", Vector3(0.06, 0.24, 0.95), t * X(Vector3(-0.11, 1.92, -0.3)), 0.015)
		b.box("paint:red", Vector3(0.065, 0.24, 0.2), t * X(Vector3(-0.11, 1.92, -0.68)), 0.015)
		b.cyl("paint:slate", 0.1, 0.06, t * X(Vector3(0, 2.6, 0)), 0.01, 8)
		b.cyl("trim:warm", 0.07, 0.14, t * X(Vector3(0, 2.66, 0)), 0.02, 8)
		b.cyl("paint:slate", 0.12, 0.04, t * X(Vector3(0, 2.8, 0)), 0.01, 8)
	else:
		b.box("wood:#d8d2c2", Vector3(0.06, 0.24, 0.95), t * X(Vector3(-0.11, 1.7, -0.22), Vector3(38, 0, 0)), 0.015)
	for k: int in 7:  # the cairn (a kit pebble is about a metre across)
		var a: float = TAU * k / 7.0 + 0.4
		var r: float = 0.24 + 0.08 * (k % 2)
		b.add("concrete", KitMesh.pebble(k % 3), Transform3D(Basis(Vector3.UP, a * 2.0).scaled(Vector3.ONE * (0.2 + 0.06 * (k % 3))), Vector3(cos(a) * r, 0.02, sin(a) * r)))
	for k2: int in 3:
		var a2: float = TAU * k2 / 3.0
		b.add("concrete", KitMesh.pebble(k2), Transform3D(Basis(Vector3.UP, a2).scaled(Vector3.ONE * 0.2), Vector3(cos(a2) * 0.13, 0.2, sin(a2) * 0.13)))


## A pile marker in the channel: three piles lashed at the head, a top mark (0 red square,
## 1 green diamond), a lamp once restored.
static func _dolphin(b: KitMesh.Builder, variant: int, restored: bool) -> void:
	var head := Vector3(0, 2.7, 0)
	for k: int in 3:
		var a: float = TAU * k / 3.0 + 0.3
		b.rod(TIMBER_D if restored else TIMBER_GREY, Vector3(cos(a) * 0.62, -1.6, sin(a) * 0.62), head + Vector3(cos(a) * 0.1, 0.35, sin(a) * 0.1), 0.11, 8)
	b.cyl(ROPE, 0.25, 0.22, X(Vector3(0, 2.5, 0)), 0.04, 10)
	b.box(TIMBER_D, Vector3(0.1, 1.2, 0.1), X(Vector3(0, 3.5, 0)), 0.015)
	var mark: String = "paint:red" if variant == 0 else "paint:#2f8a55"
	b.box(mark, Vector3(0.62, 0.62, 0.05), X(Vector3(0, 3.75, 0.08), Vector3(0, 0, 0.0 if variant == 0 else 45.0)), 0.02)
	b.box(mark, Vector3(0.05, 0.62, 0.62), X(Vector3(0.08, 3.75, 0), Vector3(0.0 if variant == 0 else 45.0, 0, 0)), 0.02)
	if restored:
		b.cyl("trim:warm" if variant == 0 else "trim:green", 0.07, 0.14, X(Vector3(0, 4.12, 0)), 0.02, 8)
	else:
		b.rod(ROPE, Vector3(0.2, 2.5, 0.1), Vector3(0.5, 0.3, 0.3), 0.025, 5)


# --- Land ----------------------------------------------------------------------------------

static func _stilts(b: KitMesh.Builder, hw: float, hd: float, top: float, key: String) -> void:
	for sx: float in [-1.0, 0.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.rod(key, Vector3(sx * hw, -2.6, sz * hd), Vector3(sx * hw, top, sz * hd), 0.09, 8)
	for sz2: float in [-1.0, 1.0]:
		b.rod(key, Vector3(-hw, -0.1, sz2 * hd), Vector3(0, top - 0.1, sz2 * hd), 0.045, 6)
		b.rod(key, Vector3(hw, -0.1, sz2 * hd), Vector3(0, top - 0.1, sz2 * hd), 0.045, 6)


## A fishing shack on stilts: a cabin of upright boards with a porch toward +Z under waved iron.
## 0 whitewashed, 1 tarred with a wall half gone, 2 blue, 3 a store with a one-way roof and a stove
## pipe, 4 red with its porch roofed over.
static func _shack(b: KitMesh.Builder, variant: int, restored: bool) -> void:
	var look: Array = SHACKS[variant % SHACKS.size()]
	var wall: String = look[0 if restored else 1]
	var roof: String = look[2 if restored else 3]
	var trim: String = Coast.LIME if variant != 0 else "wood:#6f8c92"
	var fy: float = 0.9
	var t: Transform3D = X(Vector3.ZERO, Vector3.ZERO if restored else Vector3(0.8, 0, [2.0, 3.0, -1.6, 1.2, -2.6][variant % 5]))
	_stilts(b, 2.0, 1.7, fy, TIMBER_D)
	for sz: float in [-1.7, 0.0, 1.7]:
		b.box(TIMBER_D, Vector3(4.4, 0.16, 0.12), t * X(Vector3(0, fy - 0.12, sz)), 0.015)
	var n_deck: int = 1 if far_build(b) else 20
	for k: int in n_deck:
		if not restored and k in [3, 12]:
			continue
		Coast.board(b, TIMBER if k % 4 != 1 else TIMBER_GREY, Vector3(4.4 / n_deck - 0.012, 0.05, 3.8 + 0.05 * (k % 3)), t * X(Vector3(4.4 * ((k + 0.5) / n_deck - 0.5), fy, 0)))
	var cw: float = 3.6
	var cd: float = 2.6
	var cz: float = -0.5
	var wh: float = 2.15
	var y0: float = fy + 0.03
	var fz: float = cz + cd * 0.5
	var gone: float = 0.0 if restored else 0.07
	var one_way: bool = variant == 3
	var rise: float = 0.95 if not one_way else 0.75
	# The side walls' boards end under the roof: a gable, or one slope with its high side behind.
	var left_top: Callable = Coast.gable_top(cd, wh, rise)
	var right_top: Callable = left_top
	if one_way:
		left_top = func(x: float) -> float: return wh + rise * (0.5 - x / cd)
		right_top = func(x: float) -> float: return wh + rise * (0.5 + x / cd)
	if restored or variant != 1:  # dark behind the gaps
		b.box("paint:#1b1a19", Vector3(cw - 0.2, wh - 0.1, cd - 0.2), t * X(Vector3(0, y0 + wh * 0.5, cz)), 0.02)
	Coast.boards(b, wall, cw, wh + (rise if one_way else 0.0), t * X(Vector3(0, y0, cz - cd * 0.5), Vector3(0, 180, 0)), gone, Callable(), variant)
	Coast.boards(b, wall, cd, wh, t * X(Vector3(-cw * 0.5, y0, cz), Vector3(0, -90, 0)), gone, left_top, variant + 1)
	if restored or variant != 1:
		Coast.boards(b, wall, cd, wh, t * X(Vector3(cw * 0.5, y0, cz), Vector3(0, 90, 0)), gone, right_top, variant + 2)
	else:  # the side wall has gone: studs, a rail and the lower boards are left
		Coast.boards(b, wall, cd, 0.8, t * X(Vector3(cw * 0.5, y0, cz), Vector3(0, 90, 0)), 0.2, Callable(), 3)
		for k2: int in 4:
			b.box(TIMBER_D, Vector3(0.09, wh, 0.09), t * X(Vector3(cw * 0.5, y0 + wh * 0.5, cz - 1.2 + 0.8 * k2)), 0.01)
		b.box(TIMBER_D, Vector3(0.08, 0.1, cd), t * X(Vector3(cw * 0.5, y0 + 1.35, cz)), 0.01)
		Coast.board(b, TIMBER_GREY, Vector3(1.3, 0.05, 0.5), t * X(Vector3(0.9, y0 + 0.95, cz - 0.9)))  # a shelf inside
	# The front, round a door and a window.
	var flip: float = -1.0 if variant in [2, 4] else 1.0
	var dx: float = -0.35 * flip
	Coast.boards(b, wall, cw * 0.5 + dx * flip - 0.45, wh, t * X(Vector3(-flip * (cw * 0.5 - (cw * 0.5 + dx * flip - 0.45) * 0.5), y0, fz)), gone, Callable(), variant + 3)
	Coast.boards(b, wall, cw * 0.5 - dx * flip - 0.45, wh, t * X(Vector3(flip * (cw * 0.5 - (cw * 0.5 - dx * flip - 0.45) * 0.5), y0, fz)), gone, Callable(), variant + 4)
	Coast.board(b, wall, Vector3(0.92, 0.3, 0.035), t * X(Vector3(dx, y0 + wh - 0.15, fz)))
	for sx: float in [-1.0, 1.0]:
		Coast.board(b, trim, Vector3(0.09, 1.95, 0.07), t * X(Vector3(dx + sx * 0.47, y0 + 0.97, fz + 0.02)))
		for sz2: float in [-1.0, 1.0]:
			Coast.board(b, trim, Vector3(0.11, wh, 0.11), t * X(Vector3(sx * cw * 0.5, y0 + wh * 0.5, cz + sz2 * cd * 0.5)))
	Coast.board(b, trim, Vector3(1.05, 0.1, 0.08), t * X(Vector3(dx, y0 + 1.95, fz + 0.02)))
	var swing: float = 0.0 if restored else -flip * 48.0
	var hinge: Transform3D = t * X(Vector3(dx - flip * 0.42, y0 + 0.02, fz + 0.04), Vector3(0, swing, 0))
	Coast.boards(b, "wood:#5d7f86" if variant != 2 else "wood:#d8d2c2", 0.84, 1.84, hinge * X(Vector3(flip * 0.42, 0, 0)), 0.0, Callable(), 8)
	for dy: float in [0.35, 1.5]:
		Coast.board(b, TIMBER_D, Vector3(0.8, 0.1, 0.03), hinge * X(Vector3(flip * 0.42, dy, 0.035)))
	b.box("dark_steel", Vector3(0.04, 0.14, 0.06), hinge * X(Vector3(flip * 0.76, 0.95, 0.05)), 0.01)
	Coast.window(b, 0.74, 0.6, t * X(Vector3(1.05 * flip, y0 + 1.32, fz + 0.035)), restored, not restored and variant in [0, 3, 4])
	Coast.window(b, 0.6, 0.5, t * X(Vector3(-cw * 0.5 - 0.035, y0 + 1.35, cz + 0.2), Vector3(0, -90, 0)), restored)
	# The roof.
	var top: Transform3D = t * X(Vector3(0, y0 + wh, cz))
	if one_way:
		var run: float = cd + 0.7
		var pitch: float = rad_to_deg(atan2(rise, cd))
		var n: int = 4
		for k: int in n:
			if not restored and k == 2:
				continue
			Coast.sheet(b, roof, (cw + 0.5) / n + 0.05, run / cos(deg_to_rad(pitch)), top * X(Vector3((cw + 0.5) * ((k + 0.5) / n - 0.5), rise * 0.5 + 0.06, 0), Vector3(pitch, 0, 0)))
		for k: int in 4:
			b.box(TIMBER_D, Vector3(0.07, 0.1, run - 0.1), top * X(Vector3(cw * (k / 3.0 - 0.5), rise * 0.5 - 0.02, 0), Vector3(pitch, 0, 0)), 0.01)
		b.cyl("rusty", 0.09, 1.9, top * X(Vector3(1.1, 0.0, -0.6), Vector3(0, 0, 0 if restored else 7)), 0.02, 8)
		b.cyl("rusty", 0.16, 0.1, top * X(Vector3(1.1 if restored else 0.87, 1.92, -0.6)), 0.03, 8)
	else:
		Coast.gable_roof(b, roof, cw, cd, rise, top, [] if restored else [[[1, 3]], [[1, 2], [1, 3], [0, 0]], [[0, 1]], [], [[1, 0]]][variant % 5])
		if not restored and variant in [0, 1]:
			Coast.sheet(b, roof, 1.0, 1.75, X(Vector3(2.62, 0.55, 0.9), Vector3(0, 15, 63)))
	if variant == 4:  # the porch has its own roof
		for sx: float in [-2.05, 2.05]:
			b.box(TIMBER_D, Vector3(0.1, 1.85, 0.1), t * X(Vector3(sx, y0 + 0.92, 1.8)), 0.01)
		b.box(TIMBER_D, Vector3(4.3, 0.12, 0.1), t * X(Vector3(0, y0 + 1.86, 1.8)), 0.01)
		for k: int in 4:
			if not restored and k == 2:
				continue
			Coast.sheet(b, roof, 1.13, 1.42, t * X(Vector3(-1.62 + 1.08 * k, y0 + 1.96, 1.4), Vector3(9, 0, 0)))
	# Rail, steps, and what stands about on a porch.
	var pz: float = 1.85
	for px: float in [-2.1, -0.85, 0.75, 2.1]:
		b.box(TIMBER_D, Vector3(0.08, 0.95, 0.08), t * X(Vector3(px, y0 + 0.47, pz)), 0.01)
	Coast.board(b, TIMBER, Vector3(1.35, 0.06, 0.1), t * X(Vector3(-1.5, y0 + 0.95, pz)))
	Coast.board(b, TIMBER, Vector3(1.25, 0.05, 0.08), t * X(Vector3(-1.5, y0 + 0.5, pz)))
	if restored:
		Coast.board(b, TIMBER, Vector3(1.45, 0.06, 0.1), t * X(Vector3(1.42, y0 + 0.95, pz)))
		Coast.board(b, TIMBER, Vector3(1.35, 0.05, 0.08), t * X(Vector3(1.42, y0 + 0.5, pz)))
		Coast.board(b, trim, Vector3(0.9, 0.2, 0.22), t * X(Vector3(1.05 * flip, y0 + 0.86, fz + 0.18)))  # a window box
		for k7: int in 3:
			KitProps.bush(b, t * X(Vector3(1.05 * flip - 0.27 + 0.27 * k7, y0 + 0.96, fz + 0.18)), 0.16)
	else:
		Coast.board(b, TIMBER, Vector3(1.45, 0.06, 0.1), t * X(Vector3(1.45, y0 + 0.55, pz + 0.05), Vector3(0, 0, -32)))
	match variant:
		0:
			KitProps.crate(b, t * X(Vector3(-1.5, y0 + 0.02, 1.35), Vector3(0, 12, 0)), Vector3(0.6, 0.4, 0.45), "wood:#a98a5c")
		1, 3:
			b.cyl("paint:#5d7f86", 0.26, 0.75, t * X(Vector3(-1.55, y0 + 0.02, 1.35)), 0.03, 10)
			b.add(ROPE, KitMesh.lathe(PackedVector3Array([Vector3(0.14, 0.0, 0), Vector3(0.26, 0.05, 1), Vector3(0.14, 0.1, 0)]), 10), t * X(Vector3(1.6, y0 + 0.03, 1.4)))
		2:
			for k9: int in 3:
				b.cyl("paint:#c9603a" if k9 != 1 else "paint:#d6d0c2", 0.12, 0.3, t * X(Vector3(1.62 - 0.16 * k9, y0 + 1.5 - 0.28 * (k9 % 2), fz + 0.12)), 0.05, 8)
	for k8: int in 13:  # on past the porch's own level: where the ground falls away the lowest one hung in the air
		Coast.board(b, TIMBER, Vector3(1.0, 0.055, 0.28), X(Vector3(0, fy - 0.24 - 0.26 * k8, 2.05 + 0.3 * k8)))
	for sx2: float in [-0.5, 0.5]:
		b.rod(TIMBER_D, Vector3(sx2, fy, 1.9), Vector3(sx2, -2.6, 5.72), 0.045, 6)


static func far_build(b: KitMesh.Builder) -> bool:
	return b is Lite


## A boat shed: six posts, waved iron on rafters, side boards with gaps, open to +Z with a skiff
## on trestles inside.
static func _shed(b: KitMesh.Builder, restored: bool) -> void:
	var hw: float = 2.6
	var hd: float = 3.6
	var eave: float = 2.7
	for sx: float in [-1.0, 1.0]:
		for kz: int in 3:
			b.box(TIMBER_D, Vector3(0.18, eave + 2.4, 0.18), X(Vector3(sx * hw, eave * 0.5 - 1.2, -hd + hd * kz)), 0.02)
			if kz < 2 and not far_build(b):
				b.rod(TIMBER_D, Vector3(sx * hw, eave - 0.8, -hd + hd * kz), Vector3(sx * hw, eave, -hd + hd * kz + 0.75), 0.05, 5)
		b.box(TIMBER, Vector3(0.12, 0.16, hd * 2.0 + 0.3), X(Vector3(sx * hw, eave, 0)), 0.02)
		for kb: int in 6:  # side boards, each bay its own lengths
			for bay: int in 2:
				var r: float = fposmod(sin(kb * 7.1 + bay * 3.7 + sx) * 4375.85, 1.0)
				if not restored and r < 0.28:
					continue
				Coast.board(b, TIMBER if r < 0.7 else TIMBER_GREY, Vector3(0.04, 0.3, hd + 0.02), X(Vector3(sx * (hw + 0.1), 0.22 + 0.34 * kb, hd * (bay - 0.5)), Vector3((r - 0.5) * (3.0 if not restored else 0.6), 0, 0)))
	for kb2: int in 7:
		if not restored and kb2 in [2, 5]:
			continue
		Coast.board(b, TIMBER if kb2 % 3 != 0 else TIMBER_GREY, Vector3(hw * 2.0, 0.3, 0.04), X(Vector3(0, 0.22 + 0.34 * kb2, -hd - 0.1)))
	# The roof turned so its ridge runs along Z.
	Coast.gable_roof(b, "paint:#7b8688" if restored else "rusty", hd * 2.0, hw * 2.0, 1.1, X(Vector3(0, eave + 0.05, 0), Vector3(0, 90, 0)), [] if restored else [[1, 1], [1, 5], [0, 3]], 0.35)
	for kt: int in 3:
		b.box(TIMBER_D, Vector3(hw * 2.0, 0.1, 0.1), X(Vector3(0, eave, -hd + hd * kt)), 0.01)
	# The skiff on trestles.
	for tz: float in [-1.3, 1.3]:
		b.box(TIMBER, Vector3(1.9, 0.12, 0.14), X(Vector3(0, 0.62, tz)), 0.015)
		for sx3: float in [-0.8, 0.8]:
			b.rod(TIMBER, Vector3(sx3 * 1.4, -1.6, tz), Vector3(sx3, 0.62, tz), 0.05, 6)
	var hull: Mesh = _hull(b, TideProps.hull_mesh(4.6, 1.6, 0.75, 0.3, 1.2, 0.14))
	var hx: Transform3D = X(Vector3(0, 0.68, 0), Vector3(0, 0, 0.0 if restored else 9.0))
	TideProps.add_mesh(b, HULLS[2], hull, hx, 0)
	TideProps.add_mesh(b, ANTIFOUL, hull, hx, 1)
	if restored:
		b.cyl("trim:warm", 0.08, 0.12, X(Vector3(0, eave - 0.22, hd - 0.1)), 0.02, 8)
		b.cyl("paint:slate", 0.16, 0.05, X(Vector3(0, eave - 0.1, hd - 0.1)), 0.01, 8)
		KitProps.crate(b, X(Vector3(-1.9, 0, -2.6)), Vector3(0.9, 0.7, 0.9), "wood:#a98a5c")
	else:
		Coast.sheet(b, "rusty", 1.05, 2.1, X(Vector3(3.5, 0.2, 1.4), Vector3(6, 30, 9)))


## A drying rack: two A-frames and rails; 0 split fish on lines, 1 a net hung to dry.
static func _rack(b: KitMesh.Builder, variant: int, restored: bool) -> void:
	var hx: float = 1.9
	var top: float = 2.0
	var fallen: bool = not restored
	for sx: float in [-1.0, 1.0]:
		if fallen and sx > 0.0:
			b.rod(TIMBER_GREY, Vector3(hx - 0.3, 0.06, -0.5), Vector3(hx + 0.5, 0.1, 1.6), 0.05, 6)
			b.rod(TIMBER_GREY, Vector3(hx - 0.9, 0.06, 0.4), Vector3(hx + 0.9, 0.08, -0.3), 0.05, 6)
			continue
		for sz: float in [-1.0, 1.0]:
			b.rod(TIMBER_D if restored else TIMBER_GREY, Vector3(sx * hx, -0.4, sz * 0.5), Vector3(sx * hx, top + 0.12, -sz * 0.06), 0.05, 6)
		b.cyl(ROPE, 0.08, 0.1, X(Vector3(sx * hx, top - 0.06, 0)), 0.02, 8)
	var far_y: float = 0.25 if fallen else top
	var far_x: float = hx + (0.25 if fallen else 0.0)
	for kr: int in 3:
		var y: float = top - 0.55 * kr
		var z: float = (0.14 * kr) * (1.0 if kr % 2 == 0 else -1.0)
		if fallen and kr == 2:
			continue
		b.rod(TIMBER if restored else TIMBER_GREY, Vector3(-hx - 0.2, y, z), Vector3(far_x, far_y - (0.0 if not fallen else 0.1 * kr), z + (0.3 * kr if fallen else 0.0)), 0.035, 6)
	if not restored:
		if variant == 1:  # rags of the net
			for kn: int in 4:
				b.rod(ROPE, Vector3(-hx + 0.3 + 0.35 * kn, top - 0.05, 0), Vector3(-hx + 0.4 + 0.3 * kn, top - 0.8 - 0.2 * (kn % 2), 0.05), 0.012, 4)
		return
	if variant == 0:
		for kf: int in 9:
			var fx: float = -hx + 0.35 + 0.4 * kf
			b.rod(ROPE, Vector3(fx, top, 0), Vector3(fx, top - 0.16, 0), 0.008, 4)
			b.box("paint:#c9b79a", Vector3(0.16, 0.42, 0.03), X(Vector3(fx, top - 0.37, 0), Vector3(0, 12.0 * (kf % 3 - 1), 0)), 0.012)
		for kf2: int in 7:
			var fx2: float = -hx + 0.6 + 0.45 * kf2
			b.box("paint:#b9a384", Vector3(0.14, 0.36, 0.03), X(Vector3(fx2, top - 0.55 - 0.3, 0.14), Vector3(0, 10.0 * (kf2 % 3 - 1), 0)), 0.012)
	else:
		for kn2: int in 15:  # the net: hanging cords and cross twine, weighted along the hem
			var nx: float = -hx + 0.2 + 0.25 * kn2
			b.rod("paint:#3f7f78", Vector3(nx, top, 0), Vector3(nx + 0.05, 0.5, 0.28), 0.01, 4)
		for kn3: int in 5:
			var f: float = (kn3 + 1) / 6.0
			b.rod("paint:#3f7f78", Vector3(-hx + 0.2, top - 1.5 * f, 0.28 * f), Vector3(hx - 0.3, top - 1.5 * f, 0.28 * f), 0.01, 4)
		for kn4: int in 6:
			b.cyl("paint:orange", 0.07, 0.1, X(Vector3(-hx + 0.4 + 0.62 * kn4, 0.42, 0.28)), 0.03, 8)


## A salt pan: a low clay kerb round a shallow floor, a sluice board; dry sludge as a ruin, white
## salt raked into cones once restored.
static func _saltpan(b: KitMesh.Builder, restored: bool) -> void:
	var hw: float = 4.5
	var hd: float = 3.5
	var kerb: String = TIMBER if restored else TIMBER_GREY
	for sz: float in [-1.0, 1.0]:
		b.box(kerb, Vector3(hw * 2.0, 0.9, 0.14), X(Vector3(0, -0.2, sz * (hd - 0.07))), 0.02)
		for kp: int in 6:
			b.box(TIMBER_D, Vector3(0.12, 1.0, 0.12), X(Vector3(-hw + 0.3 + (hw * 2.0 - 0.6) * kp / 5.0, -0.12, sz * (hd + 0.06))), 0.015)
	for sx: float in [-1.0, 1.0]:
		b.box(kerb, Vector3(0.14, 0.9, hd * 2.0 - 0.28), X(Vector3(sx * (hw - 0.07), -0.2, 0)), 0.02)
		for kp2: int in 4:
			b.box(TIMBER_D, Vector3(0.12, 1.0, 0.12), X(Vector3(sx * (hw + 0.06), -0.12, -hd + 1.2 + (hd * 2.0 - 2.4) * kp2 / 3.0)), 0.015)
	b.box("snow" if restored else "concrete", Vector3(hw * 2.0 - 0.28, 0.5, hd * 2.0 - 0.28), X(Vector3(0, -0.16 if restored else -0.2, 0)), 0.01)
	b.box(TIMBER_D, Vector3(0.9, 0.5, 0.07), X(Vector3(1.6, 0.12, hd - 0.02)), 0.01)  # the sluice board
	if restored:
		var cone := PackedVector3Array([Vector3(0.62, 0, 1), Vector3(0.3, 0.3, 1), Vector3(0.06, 0.46, 1), Vector3(0, 0.47, 1)])
		for p: Vector3 in [Vector3(-2.6, 0.08, -1.4), Vector3(-1.2, 0.08, -1.7), Vector3(0.3, 0.08, -1.5), Vector3(-2.4, 0.08, 0.9)]:
			b.add("snow", KitMesh.lathe(cone, 12), Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (0.8 + 0.25 * absf(sin(p.x * 3.0)))), p))
		b.rod(TIMBER, Vector3(2.4, 0.12, 0.4), Vector3(3.9, 0.5, 2.9), 0.025, 5)  # the rake against the kerb
		b.box(TIMBER, Vector3(0.6, 0.05, 0.08), X(Vector3(2.4, 0.11, 0.4), Vector3(0, 30, 0)), 0.01)
	else:
		# Dried out: a grey bed, a few lumps of sludge, a kerb board down.
		for cr: Array in [[-2.4, -1.2, 0.3], [0.6, 1.1, 1.9], [2.3, -1.6, 0.9], [-1.0, 1.9, 2.6], [-3.2, 1.4, 4.0]]:
			b.add("concrete", KitMesh.pebble(int(cr[2] * 3.0) % 3), Transform3D(Basis(Vector3.UP, float(cr[2])).scaled(Vector3(0.32, 0.2, 0.26)), Vector3(float(cr[0]), 0.08, float(cr[1]))))
		b.box(TIMBER_GREY, Vector3(2.2, 0.5, 0.1), X(Vector3(-2.2, 0.05, hd + 0.35), Vector3(62, 6, 0)), 0.02)


## A mangrove stand: a handful of small trees on arched prop roots; bare grey snags as a ruin.
static func _mangrove(b: KitMesh.Builder, variant: int, restored: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + variant
	var bark: String = "paint:#5c4836" if restored else "paint:#7d766c"
	var n: int = 5 if variant == 0 else 4
	for i: int in n:
		var a: float = TAU * i / n + rng.randf() * 0.8
		var d: float = 0.0 if i == 0 else rng.randf_range(0.9, 1.5)
		var o := Vector3(cos(a) * d, 0, sin(a) * d)
		var s: float = rng.randf_range(0.8, 1.25) * (1.15 if i == 0 else 1.0)
		var knot: Vector3 = o + Vector3(0, 1.0 * s, 0)
		var top: Vector3 = knot + Vector3(rng.randf_range(-0.3, 0.3), 1.5 * s, rng.randf_range(-0.3, 0.3))
		for k: int in 5:
			var ra: float = TAU * k / 5.0 + rng.randf() * 0.6
			var foot: Vector3 = o + Vector3(cos(ra), 0, sin(ra)) * 0.75 * s + Vector3(0, -0.7, 0)
			var knee: Vector3 = o + Vector3(cos(ra), 0, sin(ra)) * 0.55 * s + Vector3(0, 0.55 * s, 0)
			b.tube(bark, PackedVector3Array([foot, knee, knot]), 0.04 * s, 5, 0.3)
		b.rod(bark, knot, top, 0.075 * s, 6)
		for k2: int in 3:
			var ba: float = TAU * k2 / 3.0 + rng.randf()
			var tip: Vector3 = top + Vector3(cos(ba) * 0.7, rng.randf_range(0.25, 0.7), sin(ba) * 0.7) * s
			b.rod(bark, top.lerp(knot, 0.25 * k2), tip, 0.035 * s, 5)
			var leaf_r: float = rng.randf_range(0.55, 0.8) * s
			if restored and not b is Lite:
				KitProps.bush(b, Transform3D(Basis.IDENTITY, tip + Vector3(0, -0.5 * s, 0)), leaf_r)
		if restored:
			KitProps.bush(b, Transform3D(Basis.IDENTITY, top + Vector3(0, -0.2 * s, 0)), (1.1 if b is Lite else 0.85) * s)


# --- Boats ---------------------------------------------------------------------------------

## A skiff, waterline at y = 0: the lofted hull (TideProps.hull_mesh) with a coaming, thwarts,
## a foredeck cleat and an outboard.
static func _boat(b: KitMesh.Builder, variant: int, restored: bool) -> void:
	var hull: Mesh = _hull(b, TideProps.hull_mesh(4.8, 1.7, 0.78, 0.32, 1.3, 0.16))
	var hx: Transform3D = X(Vector3(0, -0.3, 0))
	TideProps.add_mesh(b, HULLS[variant % HULLS.size()], hull, hx, 0)
	TideProps.add_mesh(b, ANTIFOUL, hull, hx, 1)
	var dy: float = 0.46
	for sx: float in [-1.0, 1.0]:
		b.box(TIMBER, Vector3(0.07, 0.16, 2.6), X(Vector3(sx * 0.6, dy + 0.08, -0.7)), 0.015)
	b.box(TIMBER, Vector3(1.27, 0.16, 0.07), X(Vector3(0, dy + 0.08, 0.6)), 0.015)
	b.box(TIMBER, Vector3(1.27, 0.16, 0.07), X(Vector3(0, dy + 0.08, -2.0)), 0.015)
	b.box(TIMBER_D, Vector3(1.2, 0.05, 0.3), X(Vector3(0, dy + 0.15, -0.4)), 0.01)
	if restored:
		b.box(TIMBER_D, Vector3(1.2, 0.05, 0.3), X(Vector3(0, dy + 0.15, -1.4)), 0.01)
		b.rod(TIMBER, Vector3(-0.45, dy + 0.2, -1.9), Vector3(-0.4, dy + 0.24, 0.5), 0.03, 6)  # oars
		b.rod(TIMBER, Vector3(0.45, dy + 0.2, -1.9), Vector3(0.4, dy + 0.24, 0.5), 0.03, 6)
		b.cyl(ROPE, 0.2, 0.1, X(Vector3(0, dy + 0.02, 1.25)), 0.04, 10)
	b.box("dark_steel", Vector3(0.1, 0.06, 0.26), X(Vector3(0, dy + 0.04, 1.75)), 0.01)
	b.box("dark_steel", Vector3(0.3, 0.42, 0.26), X(Vector3(0, dy + 0.2, -2.5), Vector3(-8, 0, 0)), 0.04)
	b.box("dark_steel", Vector3(0.08, 0.75, 0.1), X(Vector3(0, dy - 0.3, -2.56)), 0.01)


## A work boat, waterline at y = 0: a 9 m hull, a wheelhouse aft, a mast and derrick, a winch.
static func _workboat(b: KitMesh.Builder, variant: int, restored: bool) -> void:
	var hull: Mesh = _hull(b, TideProps.hull_mesh(8.8, 3.0, 1.5, 0.62, 2.3, 0.4))
	var hx: Transform3D = X(Vector3(0, -0.6, 0))
	var col: String = "paint:navy" if variant == 0 else "paint:#2f6b5e"
	TideProps.add_mesh(b, col, hull, hx, 0)
	TideProps.add_mesh(b, ANTIFOUL, hull, hx, 1)
	var dy: float = 0.88
	b.box("paint:white", Vector3(2.1, 0.12, 8.2), X(Vector3(0, dy - 0.04, -0.2)), 0.02)  # the deck's wear strip (keeps it off pure hull colour)
	# Wheelhouse.
	var wz: float = -2.3
	b.box("paint:white", Vector3(2.0, 1.1, 2.1), X(Vector3(0, dy + 0.55, wz)), 0.04)
	b.box("paint:white", Vector3(2.0, 0.3, 2.1), X(Vector3(0, dy + 1.95, wz)), 0.04)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box("paint:white", Vector3(0.12, 0.72, 0.12), X(Vector3(sx * 0.94, dy + 1.45, wz + sz * 0.99)), 0.015)
	var pane: String = "trim:warm" if restored else "glass"
	b.box(pane, Vector3(1.7, 0.66, 0.03), X(Vector3(0, dy + 1.45, wz + 1.0)), 0.004)
	b.box("glass", Vector3(0.03, 0.66, 1.8), X(Vector3(-0.96, dy + 1.45, wz)), 0.004)
	b.box("glass", Vector3(0.03, 0.66, 1.8), X(Vector3(0.96, dy + 1.45, wz)), 0.004)
	b.box(col, Vector3(2.3, 0.1, 2.5), X(Vector3(0, dy + 2.15, wz + 0.1)), 0.03)
	b.cyl("dark_steel", 0.11, 0.9, X(Vector3(0.6, dy + 2.2, wz - 0.6)), 0.02, 8)
	# Mast, derrick boom, winch, hatch.
	var mast := Vector3(0, dy, 0.4)
	b.rod("paint:#f5b324", mast, mast + Vector3(0, 4.2, 0), 0.09, 8)
	var boom_tip: Vector3 = mast + (Vector3(0, 2.6, 3.0) if restored else Vector3(0.9, 0.5, 3.2))
	b.rod("paint:#f5b324", mast + Vector3(0, 0.9, 0), boom_tip, 0.065, 8)
	if restored:
		b.rod(ROPE, mast + Vector3(0, 4.1, 0), boom_tip, 0.015, 4)
		b.rod(ROPE, boom_tip, boom_tip + Vector3(0, -1.5, 0), 0.015, 4)
		b.cyl("trim:warm", 0.06, 0.1, X(mast + Vector3(0, 4.22, 0)), 0.02, 8)
	b.cyl("dark_steel", 0.28, 0.7, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.35, dy + 0.4, -0.7)), 0.03, 12)
	b.box("dark_steel", Vector3(0.9, 0.3, 0.5), X(Vector3(0, dy + 0.15, -0.7)), 0.03)
	b.box(TIMBER, Vector3(1.3, 0.2, 1.5), X(Vector3(0, dy + 0.1, 1.9)), 0.03)
	for sx2: float in [-1.0, 1.0]:  # bulwark rails
		_railing(b, Transform3D.IDENTITY, Vector3(sx2 * 1.2, dy, -1.0), Vector3(sx2 * 1.05, dy + 0.1, 2.6), 0.6, "paint:white", "restored" if restored else "broken")
	KitProps.crate(b, X(Vector3(-0.6, dy, 3.0), Vector3(0, 20, 0)), Vector3(0.7, 0.5, 0.7), "paint:orange")


## A pier or causeway along Z, centred, deck 0.55 m over the water: pile pairs, stringers, deck
## boards. As a ruin a quarter of the boards are gone and the far end (or the middle of a
## causeway) is down to its piles.
static func _jetty(b: KitMesh.Builder, w: float, len_m: float, restored: bool, causeway: bool) -> void:
	var hz: float = len_m * 0.5
	var dy: float = 0.55
	var hw: float = w * 0.5
	var bays: int = int(ceil(len_m / 2.8))
	var gap_a: float = hz - 2.6 if not causeway else -1.6
	var gap_b: float = hz + 1.0 if not causeway else 1.9
	var wood: String = TIMBER if restored else TIMBER_GREY
	for k: int in bays + 1:
		var z: float = -hz + len_m * k / bays
		var down: bool = not restored and z > gap_a - 0.2 and z < gap_b
		for sx: float in [-1.0, 1.0]:
			var lean: float = (0.25 if down and sx > 0.0 else 0.0)
			b.rod(TIMBER_D, Vector3(sx * (hw - 0.12), -1.8, z), Vector3(sx * (hw - 0.12) + lean, dy + (0.55 if k % 2 == 0 else 0.02) - (0.5 if down else 0.0), z + lean), 0.11, 8)
		if not down:
			b.box(TIMBER_D, Vector3(w + 0.1, 0.14, 0.16), X(Vector3(0, dy - 0.16, z)), 0.02)
	var n_boards: int = int(len_m / 0.27)
	for k2: int in n_boards:
		var z2: float = -hz + 0.14 + 0.27 * k2
		if not restored:
			if z2 > gap_a and z2 < gap_b:
				continue
			if (k2 * 7 + 3) % 9 == 0 or (k2 * 5) % 13 == 0:
				continue
		b.box(wood if k2 % 3 != 0 else TIMBER, Vector3(w, 0.055, 0.23), X(Vector3(0, dy, z2), Vector3(0, 0.0 if restored else 2.5 * ((k2 % 3) - 1), 0)), 0.01)
	for sx2: float in [-1.0, 1.0]:
		if restored:
			b.box(TIMBER_D, Vector3(0.12, 0.14, len_m), X(Vector3(sx2 * (hw - 0.45), dy - 0.1, 0)), 0.02)
		else:
			b.box(TIMBER_D, Vector3(0.12, 0.14, gap_a + hz), X(Vector3(sx2 * (hw - 0.45), dy - 0.1, (gap_a - hz) * 0.5)), 0.02)
			if causeway:
				b.box(TIMBER_D, Vector3(0.12, 0.14, hz - gap_b), X(Vector3(sx2 * (hw - 0.45), dy - 0.1, (gap_b + hz) * 0.5)), 0.02)
	# The shore end: a ramp board down to the bank.
	b.box(wood, Vector3(w * 0.8, 0.05, 1.3), X(Vector3(0, dy - 0.17, -hz - 0.55), Vector3(16, 0, 0)), 0.01)
	if causeway:
		b.box(wood, Vector3(w * 0.8, 0.05, 1.3), X(Vector3(0, dy - 0.17, hz + 0.55), Vector3(-16, 0, 0)), 0.01)
	if restored:
		for z3: float in ([-hz + 1.0, hz - 0.6] if not causeway else [-hz + 1.0, 0.0, hz - 1.0]):
			b.cyl("dark_steel", 0.11, 0.32, X(Vector3(hw - 0.3, dy + 0.03, z3)), 0.03, 10)
			b.cyl("dark_steel", 0.16, 0.07, X(Vector3(hw - 0.3, dy + 0.3, z3)), 0.02, 10)
		var lz: float = hz - 0.3 if not causeway else 0.0
		b.rod(TIMBER_D, Vector3(-hw + 0.15, dy, lz), Vector3(-hw + 0.15, dy + 2.4, lz), 0.05, 6)
		b.cyl("paint:slate", 0.14, 0.05, X(Vector3(-hw + 0.15, dy + 2.4, lz)), 0.01, 8)
		b.cyl("trim:warm", 0.07, 0.13, X(Vector3(-hw + 0.15, dy + 2.27, lz)), 0.02, 8)
		b.cyl(ROPE, 0.22, 0.1, X(Vector3(0.3, dy + 0.03, hz - 1.6 if not causeway else 3.0)), 0.04, 10)
	else:
		b.box(TIMBER_GREY, Vector3(w * 0.9, 0.055, 0.23), X(Vector3(0.3, 0.0, gap_a + 1.0), Vector3(6, 30, 14)), 0.01)  # boards adrift
		b.box(TIMBER_GREY, Vector3(w * 0.8, 0.055, 0.23), X(Vector3(-0.4, -0.01, gap_a + 1.9), Vector3(-4, -50, -8)), 0.01)


## A small dredging platform: four legs, a braced deck 4.4 m up, a cabin, a derrick and a ladder
## to the water.
static func _rig(b: KitMesh.Builder, restored: bool) -> void:
	var hw: float = 3.4
	var dy: float = 4.4
	var st: String = "restored" if restored else "broken"
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.cyl("paint:#f5b324", 0.34, dy + 3.4, X(Vector3(sx * hw, -2.2, sz * hw)), 0.04, 12)
			b.cyl("dark_steel", 0.46, 0.3, X(Vector3(sx * hw, dy - 0.6, sz * hw)), 0.05, 12)
	for sgn: float in [-1.0, 1.0]:
		for flip: int in 2:
			var y0: float = 0.5 if flip == 0 else dy - 0.7
			var y1: float = dy - 0.7 if flip == 0 else 0.5
			b.rod("steel", Vector3(-hw, y0, sgn * hw), Vector3(hw, y1, sgn * hw), 0.07, 6)
			b.rod("steel", Vector3(sgn * hw, y0, -hw), Vector3(sgn * hw, y1, hw), 0.07, 6)
	b.box("steel", Vector3(hw * 2.0 + 1.2, 0.35, hw * 2.0 + 1.2), X(Vector3(0, dy - 0.18, 0)), 0.04)
	b.box("hazard", Vector3(hw * 2.0 + 1.24, 0.12, hw * 2.0 + 1.24), X(Vector3(0, dy - 0.06, 0)), 0.02)
	b.box("dark_steel", Vector3(hw * 2.0 + 1.1, 0.04, hw * 2.0 + 1.1), X(Vector3(0, dy + 0.01, 0)), 0.01)
	# Cabin.
	var c := Vector3(-1.5, dy, -1.6)
	b.box("paint:main", Vector3(3.0, 2.3, 2.6), X(c + Vector3(0, 1.15, 0)), 0.06)
	b.box("paint:accent", Vector3(3.2, 0.14, 2.8), X(c + Vector3(0, 2.36, 0)), 0.03)
	b.box("paint:accent", Vector3(0.85, 1.8, 0.06), X(c + Vector3(0.7, 0.92, 1.31)), 0.015)
	b.box("trim:warm" if restored else "glass", Vector3(0.9, 0.55, 0.04), X(c + Vector3(-0.6, 1.45, 1.31)), 0.006)
	b.box("trim:warm" if restored else "glass", Vector3(0.04, 0.55, 1.2), X(c + Vector3(1.51, 1.45, 0)), 0.006)
	KitProps.tank(b, X(Vector3(2.2, dy, -2.2)), 0.75, 1.7, "paint:white", st)
	# Derrick: a post and a boom over the side, the hook hanging (down in the water as a ruin).
	var foot := Vector3(2.2, dy, 2.0)
	b.cyl("dark_steel", 0.45, 0.35, X(foot), 0.05, 12)
	b.rod("paint:#f5b324", foot, foot + Vector3(0, 3.4, 0), 0.16, 10)
	var tip: Vector3 = foot + (Vector3(2.6, 3.0, 2.6) if restored else Vector3(3.3, -0.9, 3.1))
	b.rod("paint:#f5b324", foot + Vector3(0, 1.0, 0), tip, 0.11, 8)
	if restored:
		b.rod("dark_steel", foot + Vector3(0, 3.35, 0), tip, 0.02, 4)
		b.rod("dark_steel", tip, tip + Vector3(0, -2.4, 0), 0.02, 4)
		b.box("dark_steel", Vector3(0.2, 0.3, 0.2), X(tip + Vector3(0, -2.5, 0)), 0.04)
		b.cyl("trim:red", 0.08, 0.14, X(foot + Vector3(0, 3.42, 0)), 0.02, 8)
	else:
		b.rod("dark_steel", foot + Vector3(0, 3.35, 0), foot + Vector3(0.8, 0.4, 0.9), 0.02, 4)
	# Rails round the deck (two sides gone as a ruin), a ladder down the front.
	var e: float = hw + 0.5
	var corners: Array[Vector3] = [Vector3(-e, dy, -e), Vector3(e, dy, -e), Vector3(e, dy, e), Vector3(-e, dy, e)]
	for k: int in 4:
		if not restored and k in [1, 2]:
			continue
		if k == 2:  # the gap for the ladder
			_railing(b, Transform3D.IDENTITY, corners[2], Vector3(0.6, dy, e), 1.0, "paint:rail", st)
			_railing(b, Transform3D.IDENTITY, Vector3(-0.6, dy, e), corners[3], 1.0, "paint:rail", st)
		else:
			_railing(b, Transform3D.IDENTITY, corners[k], corners[(k + 1) % 4], 1.0, "paint:rail", st)
	for sx2: float in [-0.25, 0.25]:
		b.rod("paint:rail", Vector3(sx2, -0.6, e + 0.12), Vector3(sx2, dy + 0.9, e + 0.12), 0.03, 6)
	for kr: int in 14:
		b.rod("paint:rail", Vector3(-0.25, -0.3 + 0.36 * kr, e + 0.12), Vector3(0.25, -0.3 + 0.36 * kr, e + 0.12), 0.018, 5)
	KitProps.crate(b, X(Vector3(0.6, dy, -0.2), Vector3(0, 15, 0)), Vector3(0.9, 0.7, 0.9), "paint:crate")
	KitProps.barrel(b, X(Vector3(0.2, dy, 2.6)), "paint:barrel", not restored)


## A coaster aground: a 15 m hull heeled over, a deckhouse and a funnel aft, the mast down.
static func _wreck(b: KitMesh.Builder) -> void:
	var hull: Mesh = _hull(b, TideProps.hull_mesh(15.0, 4.4, 2.5, 1.0, 3.6, 0.7))
	TideProps.add_mesh(b, "paint:navy", hull, Transform3D.IDENTITY, 0)
	TideProps.add_mesh(b, ANTIFOUL, hull, Transform3D.IDENTITY, 1)
	var dy: float = 2.5
	b.box("paint:white", Vector3(3.2, 2.2, 3.4), X(Vector3(0, dy + 1.1, -4.4)), 0.06)
	b.box("paint:white", Vector3(2.6, 1.6, 2.4), X(Vector3(0, dy + 3.0, -4.6)), 0.05)
	b.box("paint:#2a2d30", Vector3(2.3, 0.55, 0.05), X(Vector3(0, dy + 3.2, -3.39)), 0.006)
	for kx: int in 3:
		b.cyl("paint:#2a2d30", 0.2, 0.05, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-1.0 + 1.0 * kx, dy + 1.3, -2.69)), 0.01, 10)
	b.cyl("paint:red", 0.5, 1.9, X(Vector3(0, dy + 3.7, -5.2), Vector3(-6, 0, 0)), 0.05, 12)
	b.cyl("paint:#2a2d30", 0.53, 0.35, X(Vector3(0.0, dy + 5.4, -5.38), Vector3(-6, 0, 0)), 0.04, 12)
	b.box("steel", Vector3(2.6, 0.4, 3.2), X(Vector3(0, dy + 0.2, 0.2)), 0.04)  # hatch coaming
	b.box("paint:#6f7a80", Vector3(2.4, 0.08, 1.5), X(Vector3(0.3, dy + 0.5, -0.5), Vector3(0, 8, 14)), 0.02)
	b.rod("paint:#f5b324", Vector3(0, dy, 3.0), Vector3(0, dy + 1.6, 3.0), 0.14, 8)
	b.rod("paint:#f5b324", Vector3(0, dy + 1.5, 3.0), Vector3(3.8, dy + 0.3, 5.6), 0.1, 8)  # the mast, snapped over the side
	b.cyl("dark_steel", 0.3, 0.8, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.4, dy + 0.35, 5.2)), 0.03, 12)
	for sx: float in [-1.0, 1.0]:
		_railing(b, Transform3D.IDENTITY, Vector3(sx * 2.05, dy, -2.4), Vector3(sx * 1.9, dy + 0.2, 3.4), 0.9, "paint:white", "broken")


## A string of net floats along Z between two stakes, the head rope just under the water.
static func _floats(b: KitMesh.Builder, restored: bool) -> void:
	var hz: float = 6.0
	var n: int = 11
	var pts := PackedVector3Array()
	for k: int in n + 1:
		var f: float = float(k) / n
		pts.append(Vector3(sin(f * PI * 2.0) * 0.5, -0.03, -hz + 2.0 * hz * f))
	b.tube(ROPE, pts, 0.025, 5, 0.2)
	for k2: int in n + 1:
		if not restored and k2 in [3, 4, 8]:
			continue
		var col: String = ("paint:orange" if k2 % 2 == 0 else "paint:white") if restored else ("paint:#b08a62" if k2 % 2 == 0 else "paint:#a9a294")
		b.cyl(col, 0.2, 0.3, X(pts[k2] + Vector3(0, -0.12, 0), Vector3(0 if restored else 25 * (k2 % 3 - 1), 0, 0)), 0.09, 10)
	for sz: float in [-1.0, 1.0]:
		var lean: Vector3 = Vector3(0, 0, 0) if restored else Vector3(0.5 * sz, 0, 0.3)
		var foot := Vector3(0, -1.4, sz * hz)
		var head: Vector3 = Vector3(0, 1.9, sz * hz) + lean
		b.rod(TIMBER_D, foot, head, 0.045, 6)
		b.box("paint:red" if restored else "paint:#8a5a4c", Vector3(0.04, 0.3, 0.42), X(head + Vector3(0, -0.2, 0.22)), 0.008)


## Rails only on near pieces (a far piece keeps its outline without them).
static func _railing(b: KitMesh.Builder, t: Transform3D, a: Vector3, c: Vector3, height: float, key: String, state: String) -> void:
	if not b is Lite:
		KitProps.railing(b, t, a, c, height, key, state)


## A gable end as kit primitive arrays: a triangle `depth` wide (along Z) and `rise` high, `thick`
## through (along X), standing on y = 0.
static func _gable_prim(depth: float, rise: float, thick: float) -> Array:
	var hz: float = depth * 0.5
	var hx: float = thick * 0.5
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for sx: float in [-1.0, 1.0]:
		var base: int = v.size()
		for p: Vector3 in [Vector3(sx * hx, 0, -hz), Vector3(sx * hx, 0, hz), Vector3(sx * hx, rise, 0)]:
			v.append(p)
			n.append(Vector3(sx, 0, 0))
			c.append(Color(0.0, 1.0, 0.0))
			uv.append(Vector2(p.z, p.y))
		idx.append_array([base, base + 2, base + 1] if sx < 0.0 else [base, base + 1, base + 2])
	for sz: float in [-1.0, 1.0]:
		var nrm: Vector3 = Vector3(0, hz, sz * rise).normalized()
		var base2: int = v.size()
		for p2: Vector3 in [Vector3(-hx, 0, sz * hz), Vector3(hx, 0, sz * hz), Vector3(hx, rise, 0), Vector3(-hx, rise, 0)]:
			v.append(p2)
			n.append(nrm)
			c.append(Color(1.0, 1.0, 0.0))
			uv.append(Vector2(p2.x, p2.y))
		idx.append_array([base2, base2 + 1, base2 + 2, base2, base2 + 2, base2 + 3] if sz < 0.0 else [base2, base2 + 2, base2 + 1, base2, base2 + 3, base2 + 2])
	return [v, n, c, uv, idx]


## The hull for a builder: a far piece gets a lighter one (the lofted hull is 900 triangles and
## has no index, so it is indexed first for AssetLib.lite).
static var _lite_hulls: Dictionary = {}


static func _hull(b: KitMesh.Builder, full: ArrayMesh) -> Mesh:
	if not b is Lite:
		return full
	var id: int = full.get_instance_id()
	if not _lite_hulls.has(id):
		var st := SurfaceTool.new()
		st.create_from(full, 0)
		st.index()
		_lite_hulls[id] = [AssetLib.lite(st.commit(), 240), full]  # (the hull is kept so its id stays its own)
	return _lite_hulls[id][0]

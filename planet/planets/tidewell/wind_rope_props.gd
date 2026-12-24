extends RefCounted
## What is tied down before the big wind (wind_rope.gd): a fishing boat on trestles, a tarpaulin
## over a heaped ore hopper, a stack of ferry freight; the pegs round them, and the rope.
## Every thing stands on y = 0, long along Z. Its "Loose" child is what the wind gets hold of.
## height() is the top of a thing at a place: the rope is laid over it with over().

const TideProps := preload("res://planet/planets/tidewell/tide_props.gd")
const WOOD := "wood"
const WOOD_DARK := "wood_dark"
const WOOD_GREY := "wood_grey"
const CREAM := "paint:#f1e8d2"
const RED := "paint:#b8432f"
const FAR_M: float = 260.0

const POINTS: int = 32           # of a rope; the shader's array has the same length
const ROPE_R: float = 0.032
const TIE_Y: float = 0.5         # where the rope lies round a peg

# The boat.
const LIFT: float = 0.55         # its keel over the ground
const LONG: float = 4.8
const BEAM: float = 1.9
const DEPTH: float = 0.9
const BOW: float = 1.6
const SHEER: float = 0.4
const RAIL: float = 0.13
# The hopper: half its rim, the rim's height, how high the ore is heaped, how far the cloth hangs.
const RIM := Vector2(1.05, 1.6)
const RIM_Y: float = 1.12
const HEAP: float = 0.62
const HEM: float = 0.5
# The freight: [middle, size] of crates and [middle, radius, height] of barrels, from the pallet up.
const DECK: float = 0.24
const CRATES: Array = [
	[Vector3(-0.5, 0.0, -0.78), Vector3(0.92, 0.78, 0.94), 0], [Vector3(0.5, 0.0, -0.78), Vector3(0.92, 0.78, 0.94), 1],
	[Vector3(-0.42, 0.0, 0.3), Vector3(1.06, 0.62, 1.06), 2], [Vector3(-0.42, 0.62, 0.3), Vector3(0.94, 0.52, 0.8), 3],
	[Vector3(-0.08, 0.78, -0.78), Vector3(1.24, 0.6, 0.76), 4]]
const BARRELS: Array = [[Vector3(0.64, 0.0, 0.2), 0.33, 0.98], [Vector3(0.62, 0.0, 0.92), 0.33, 0.98]]
const LOOSE_FROM: float = 0.3    # what stands higher than this over the deck moves in the wind

const WOOD_CODE: String = "
shader_type spatial;
// Sawn timber: UV.x runs along the grain, UV.y across it, both in metres.
uniform vec3 tint : source_color = vec3(0.5, 0.36, 0.22);
varying float part;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.7, 289.3))) * 4375.85); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() { part = COLOR.b; }
void fragment() {
	vec2 p = UV + part * 17.0;
	float wave = n(p * vec2(1.6, 5.0)) * 0.08;
	float grain = n(vec2(p.x * 2.2, (p.y + wave) * 46.0));
	float fine = n(vec2(p.x * 7.0, (p.y + wave) * 150.0));
	float worn = n(p * vec2(1.1, 3.0) + 5.0);
	vec3 c = tint * (0.8 + 0.4 * part) * mix(0.68, 1.12, grain) * mix(0.86, 1.08, fine);
	c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.12, 1.08, 1.0), worn * 0.45);
	ALBEDO = c * mix(1.0, 1.25, COLOR.r * 0.5);
	AO = mix(0.55, 1.0, COLOR.g);
	ROUGHNESS = 0.88;
	SPECULAR = 0.25;
}"

const ROPE_CODE: String = "
shader_type spatial;
// Laid rope: three strands. bent: a straight tube (UV.x round, UV.y along, 0 to 1) that follows pts.
uniform bool bent = true;
uniform vec3 pts[32];
uniform vec3 side = vec3(1.0, 0.0, 0.0);
uniform float radius = 0.032;
varying float along;
void vertex() {
	along = UV.y;
	if (bent) {
		int i = int(UV.y * 31.0 + 0.5);
		along = 0.0;
		for (int k = 0; k < i; k++) { along += distance(pts[k], pts[k + 1]); }
		vec3 t = normalize(pts[min(i + 1, 31)] - pts[max(i - 1, 0)] + vec3(0.0, 1e-5, 0.0));
		vec3 u = normalize(cross(t, side));
		NORMAL = side * cos(UV.x * TAU) + u * sin(UV.x * TAU);
		VERTEX = pts[i] + NORMAL * radius;
	}
}
void fragment() {
	float turn = fract(UV.x * 3.0 + along * 7.5);
	float strand = sqrt(max(0.0, 1.0 - pow(abs(turn - 0.5) * 2.0, 2.0)));
	float fibre = fract(sin(dot(floor(vec2(UV.x * 40.0 - along * 60.0, along * 130.0)), vec2(12.9, 78.2))) * 4358.5);
	ALBEDO = vec3(0.6, 0.45, 0.24) * mix(0.3, 1.0, strand) * (0.86 + 0.2 * fibre);
	AO = mix(0.5, 1.0, strand);
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}"

const CLOTH_CODE: String = "
shader_type spatial;
render_mode cull_disabled;
// Canvas in the wind. COLOR.r: how freely it hangs (1 at the hem or the tip), UV in metres.
// rag: a strip tied at the origin; down_wind: where it blows to, in the mesh's own space.
uniform vec3 tint : source_color = vec3(0.3, 0.42, 0.4);
uniform bool rag = false;
uniform float loose = 1.0;
uniform float gust = 0.0;
uniform vec3 down_wind = vec3(0.0, 0.0, -1.0);
varying float free;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.7, 289.3))) * 4375.85); }
float n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	free = COLOR.r;
	if (rag) {
		vec3 across = normalize(cross(vec3(0.0, 1.0, 0.0), down_wind));
		float fall = mix(1.25, 0.12, gust);
		vec3 on = down_wind * cos(fall) - vec3(0.0, sin(fall), 0.0);
		float w = sin(TIME * 4.2 - UV.y * 9.0) * 0.05 * free * (0.5 + gust);
		VERTEX = on * UV.y + normalize(cross(on, across)) * UV.x + across * (w + 0.1);
		NORMAL = normalize(across - on * cos(TIME * 4.2 - UV.y * 9.0) * 0.45 * (0.5 + gust));
	} else {
		float swell = sin(TIME * 1.9 + UV.x * 2.1 + UV.y * 1.3);
		float ripple = sin(TIME * 4.6 - UV.y * 5.0 + UV.x * 3.0);
		float lift = loose * (0.02 + gust * (0.025 + 0.015 * swell));
		float flap = loose * free * free * (0.02 + gust * (0.09 + 0.07 * ripple));
		VERTEX += NORMAL * (lift + flap) + vec3(0.0, flap * 0.7, 0.0);
	}
}
void fragment() {
	vec2 weave = sin(UV * 420.0) * 0.5 + 0.5;
	float stain = n(UV * 1.7) * 0.6 + n(UV * 6.0) * 0.4;
	vec3 c = tint * mix(0.72, 1.12, stain) * (1.0 - 0.1 * (1.0 - weave.x * weave.y) * (1.0 - smoothstep(0.6, 2.0, fwidth(UV.x * 420.0) + fwidth(UV.y * 420.0))));
	if (!rag) { c = mix(c, tint * 0.55, smoothstep(0.9, 0.93, free) * (1.0 - smoothstep(0.96, 0.99, free))); }
	ALBEDO = c;
	if (rag) { EMISSION = c * 0.35; }  // to be found in the storm's grey light
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}"

static var _shaders: Dictionary = {}
static var _woods: Dictionary = {}
static var _still: ShaderMaterial
static var _tube: ArrayMesh


# --- Materials and small helpers ------------------------------------------------------------------

static func _material(code: String) -> ShaderMaterial:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	var mat := ShaderMaterial.new()
	mat.shader = _shaders[code]
	return mat


static func _wood(key: String) -> ShaderMaterial:
	if not _woods.has(key):
		var mat: ShaderMaterial = _material(WOOD_CODE)
		mat.set_shader_parameter("tint", {WOOD: Color("#8a6844"), WOOD_DARK: Color("#5a4230"), WOOD_GREY: Color("#8b8273")}[key])
		_woods[key] = mat
	return _woods[key]


static func _done(root: Node3D, b: KitMesh.Builder) -> void:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	for i: int in mesh.mesh.get_surface_count():
		var key: String = (mesh.mesh as ArrayMesh).surface_get_name(i)
		if key.begins_with(WOOD):
			mesh.set_surface_override_material(i, _wood(key))
	mesh.visibility_range_end = FAR_M
	root.add_child(mesh)


## A primitive in timber: the grain runs along its own axis `axis`.
static func _grained(b: KitMesh.Builder, key: String, prim: Array, axis: int, t: Transform3D) -> void:
	var v: PackedVector3Array = prim[KitMesh.ARR_V]
	var uv := PackedVector2Array()
	uv.resize(v.size())
	for i: int in v.size():
		uv[i] = Vector2(v[i][axis], v[i][(axis + 1) % 3] + v[i][(axis + 2) % 3])
	var own: Array = prim.duplicate()
	own[KitMesh.ARR_UV] = uv
	b.add(key, own, t)


static func _plank(b: KitMesh.Builder, key: String, size: Vector3, t: Transform3D, bevel: float = 0.012) -> void:
	_grained(b, key, KitMesh.bevel_box(size, bevel), size.max_axis_index(), t)


static func _pole(b: KitMesh.Builder, key: String, from: Vector3, to: Vector3, radius: float) -> void:
	_grained(b, key, KitMesh.bevel_cylinder(radius, from.distance_to(to), radius * 0.25, 10), 1, KitMesh.look_y(from, to - from))


## A squared beam between two points.
static func _beam(b: KitMesh.Builder, key: String, from: Vector3, to: Vector3, thick: float) -> void:
	_plank(b, key, Vector3(thick, from.distance_to(to), thick), KitMesh.look_y((from + to) * 0.5, to - from), 0.015)


# --- The things -----------------------------------------------------------------------------------

## {"root", "loose": Node3D (rocks round its origin), "cloth": ShaderMaterial or null}.
static func thing(what: String, index: int) -> Dictionary:
	var root := Node3D.new()
	var loose := Node3D.new()
	loose.name = "Loose"
	root.add_child(loose)
	var cloth: ShaderMaterial = null
	match what:
		"boat":
			_boat(root, loose, index)
		"hopper":
			_hopper(root, index)
			cloth = _tarpaulin(loose, index)
		_:
			_freight(root, loose, index)
	var half: Vector2 = half_size(what)
	var top: float = {"boat": 1.75, "hopper": 1.6}.get(what, 1.6)
	TideProps.solid_box(root, Vector3.ZERO, Basis(), Vector3(0, top * 0.5 - 0.2, 0), Vector3(half.x * 2.0, top + 0.4, half.y * 2.0), Vector3.ZERO, PhysLayers.WORLD)
	return {"root": root, "loose": loose, "cloth": cloth}


## Half of what Lumi has to walk round, across and along.
static func half_size(what: String) -> Vector2:
	match what:
		"boat": return Vector2(1.0, 2.35)
		"hopper": return Vector2(1.15, 1.7)
	return Vector2(1.06, 1.35)


## Where the pegs stand: from side to side, so that the rope crosses the thing every time.
static func pegs(what: String) -> PackedVector2Array:
	var n: int = 5 if what == "freight" else 6
	var from: float = {"boat": 1.75, "hopper": 1.45}.get(what, 1.25)
	var out := PackedVector2Array()
	for k: int in n:
		out.append(Vector2(2.45 if k % 2 == 0 else -2.45, lerpf(from, -from, float(k) / (n - 1))))
	return out


## The height of a thing's top at x, z, its outline grown by `room`; -INF beside it.
static func height(what: String, x: float, z: float, room: float) -> float:
	match what:
		"boat":
			if absf(z) > LONG * 0.5 + room:
				return -INF
			var in_z: float = clampf(z, -LONG * 0.5, LONG * 0.5)
			if absf(x) > _half_beam(in_z) + 0.04 + room:
				return -INF
			var y: float = LIFT + _deck(in_z) + RAIL + 0.03
			if absf(x) < 0.5 + room and absf(z - 1.02) < 0.5 + room:
				y = maxf(y, LIFT + _deck(1.02) + 0.52)
			return y + room
		"hopper":
			if absf(x) > RIM.x + 0.05 + room or absf(z) > RIM.y + 0.05 + room:
				return -INF
			return _heap(clampf(x, -RIM.x, RIM.x), clampf(z, -RIM.y, RIM.y)) + room
	var best: float = -INF
	for c: Array in CRATES:
		var at: Vector3 = c[0]
		var size: Vector3 = c[1]
		if absf(x - at.x) < size.x * 0.5 + 0.02 + room and absf(z - at.z) < size.z * 0.5 + 0.02 + room:
			best = maxf(best, DECK + at.y + size.y + room)
	for c: Array in BARRELS:
		var at: Vector3 = c[0]
		if Vector2(x - at.x, z - at.z).length() < float(c[1]) + 0.03 + room:
			best = maxf(best, DECK + at.y + float(c[2]) + room)
	return best


static func _half_beam(z: float) -> float:
	var u: float = clampf((z - LONG * 0.5 + BOW) / BOW, 0.0, 1.0)
	return BEAM * 0.5 * 1.03 * (sqrt(1.0 - u * u) * 0.96 + 0.04)


static func _deck(z: float) -> float:
	return DEPTH + SHEER * pow(z / LONG + 0.5, 2.2)


static func _heap(x: float, z: float) -> float:
	var fx: float = cos(x / RIM.x * PI * 0.5)
	var fz: float = cos(z / RIM.y * PI * 0.5)
	return RIM_Y + 0.03 + HEAP * pow(maxf(fx * fz, 0.0), 0.65) * (0.92 + 0.08 * sin(x * 5.0 + 1.0) * cos(z * 4.0))


static func _boat(root: Node3D, loose: Node3D, index: int) -> void:
	var b := KitMesh.Builder.new(5401 + index, {}, "restored")
	for z: float in [-1.25, 1.15]:
		_plank(b, WOOD_DARK, Vector3(2.1, 0.16, 0.18), KitMesh.xf(Vector3(0, LIFT - 0.08, z)))
		for s: float in [-1.0, 1.0]:
			for e: float in [-1.0, 1.0]:
				_beam(b, WOOD_GREY, Vector3(s * 0.74, LIFT - 0.05, z + e * 0.06), Vector3(s * 0.98, -1.0, z + e * 0.62), 0.1)
			_plank(b, WOOD_GREY, Vector3(0.06, 0.09, 0.62), KitMesh.xf(Vector3(s * 0.86, 0.2, z)))
			# The post beside the hull, with a padded wedge.
			_beam(b, WOOD_DARK, Vector3(s * 1.0, LIFT - 0.1, z), Vector3(s * 1.0, LIFT + 0.42, z), 0.09)
			b.box("rubber", Vector3(0.07, 0.24, 0.2), KitMesh.xf(Vector3(s * 0.94, LIFT + 0.36, z)), 0.02)
	_done(root, b)

	loose.position.y = LIFT
	b = KitMesh.Builder.new(5411 + index, {}, "restored")
	var paint: String = "paint:#2f6480" if index % 2 == 0 else "paint:#3b7257"
	var hull: Mesh = TideProps.hull_mesh(LONG, BEAM, DEPTH, 0.34, BOW, SHEER)
	TideProps.add_mesh(b, paint, hull, Transform3D.IDENTITY, 0)
	TideProps.add_mesh(b, "paint:#6e3329", hull, Transform3D.IDENTITY, 1)
	b.box("paint:#6e3329", Vector3(0.07, 0.14, 3.2), KitMesh.xf(Vector3(0, -0.0, -0.5)), 0.02)
	# Deck planks between the rails.
	for k: int in 9:
		var x: float = (k - 4) * 0.2
		var ahead: float = -LONG * 0.5
		while ahead < LONG * 0.5 - 0.1 and _half_beam(ahead) > absf(x) + 0.14:
			ahead += 0.05
		for q: int in 3:  # the deck rises to the bow, so a plank goes on in three lengths
			var z0: float = lerpf(-LONG * 0.5 + 0.06, ahead, q / 3.0)
			var z1: float = lerpf(-LONG * 0.5 + 0.06, ahead, (q + 1) / 3.0)
			var from := Vector3(x, _deck(z0) + 0.005, z0)
			var to := Vector3(x, _deck(z1) + 0.005, z1)
			_plank(b, WOOD, Vector3(0.188, 0.03, from.distance_to(to)), Transform3D(Basis.looking_at(from - to), (from + to) * 0.5), 0.006)
	# The rail all round, a board on edge under a cap.
	var steps: int = 22
	for s: float in [-1.0, 1.0]:
		var line := PackedVector3Array()
		for k: int in steps + 1:
			var z: float = LONG * 0.5 * sin(lerpf(-PI * 0.5, PI * 0.5, float(k) / steps))
			line.append(Vector3(s * _half_beam(z) * 0.985, _deck(z), z))
		for k: int in steps:
			var mid: Vector3 = (line[k] + line[k + 1]) * 0.5
			var way: Vector3 = line[k + 1] - line[k]
			var turn := Basis.looking_at(-way)
			b.box(CREAM, Vector3(0.04, RAIL, way.length() + 0.02), Transform3D(turn, mid + Vector3(0, RAIL * 0.5, 0)), 0.006)
			_plank(b, WOOD_DARK, Vector3(0.09, 0.035, way.length() + 0.03), Transform3D(turn, mid + Vector3(0, RAIL + 0.012, 0)), 0.01)
	var stern: float = -LONG * 0.5
	b.box(CREAM, Vector3(BEAM * 0.96, RAIL, 0.04), KitMesh.xf(Vector3(0, DEPTH + RAIL * 0.5, stern + 0.02)), 0.006)
	_plank(b, WOOD_DARK, Vector3(BEAM, 0.035, 0.09), KitMesh.xf(Vector3(0, DEPTH + RAIL + 0.012, stern + 0.02)))
	# A low cuddy with a hatch and a round window each side.
	var fore: float = _deck(1.02)
	b.box(CREAM, Vector3(0.92, 0.46, 0.9), KitMesh.xf(Vector3(0, fore + 0.23, 1.02)), 0.05)
	_plank(b, WOOD_DARK, Vector3(1.0, 0.05, 1.0), KitMesh.xf(Vector3(0, fore + 0.48, 1.02)), 0.02)
	_plank(b, WOOD, Vector3(0.44, 0.36, 0.03), KitMesh.xf(Vector3(0, fore + 0.2, 0.56)))
	for s: float in [-1.0, 1.0]:
		var out := Basis(Vector3.FORWARD, s * PI * 0.5)
		b.cyl("steel", 0.12, 0.025, Transform3D(out, Vector3(s * 0.455, fore + 0.25, 1.05)), 0.008, 14)
		b.cyl("glass", 0.09, 0.03, Transform3D(out, Vector3(s * 0.455, fore + 0.25, 1.05)), 0.004, 14)
	# Hatch, a fish crate, corks and a coiled line, two oars along the side.
	_plank(b, WOOD_DARK, Vector3(0.76, 0.09, 0.8), KitMesh.xf(Vector3(0, _deck(-0.35) + 0.05, -0.35)))
	for k: int in 4:
		_plank(b, WOOD, Vector3(0.17, 0.035, 0.74), KitMesh.xf(Vector3(-0.27 + 0.18 * k, _deck(-0.35) + 0.105, -0.35)), 0.008)
	_crate(b, KitMesh.xf(Vector3(-0.42, DEPTH + 0.03, -1.65), Vector3(0, 12, 0)), Vector3(0.6, 0.14, 0.42), WOOD_GREY, false)
	for k: int in 5:
		b.cyl("paint:#d0682f", 0.055, 0.09, KitMesh.xf(Vector3(-0.58 + 0.08 * k, DEPTH + 0.05, -1.62 + 0.06 * (k % 3)), Vector3(80, 50 * k, 0)), 0.02, 8)
	for s: int in 2:
		var x: float = 0.56 + 0.1 * s
		_pole(b, WOOD, Vector3(x, DEPTH + 0.06, -2.0), Vector3(x - 0.05, _deck(0.35) + 0.07, 0.35), 0.022)
		_plank(b, WOOD, Vector3(0.11, 0.022, 0.5), KitMesh.xf(Vector3(x, DEPTH + 0.06, -1.95)), 0.008)
	# Rudder on the transom.
	_plank(b, WOOD_DARK, Vector3(0.05, 0.85, 0.3), KitMesh.xf(Vector3(0, 0.55, stern - 0.18)))
	b.rod("dark_steel", Vector3(0, 0.12, stern - 0.04), Vector3(0, 1.05, stern - 0.04), 0.025, 6)
	_done(loose, b)


static func _crate(b: KitMesh.Builder, at: Transform3D, size: Vector3, key: String, lid: bool = true) -> void:
	var h: Vector3 = size * 0.5
	b.box("paint:#2b211a", Vector3(size.x - 0.07, size.y - 0.05 if lid else 0.02, size.z - 0.07), at * KitMesh.xf(Vector3(0, h.y - 0.01 if lid else 0.02, 0)), 0.004)
	var rows: int = maxi(1, roundi(size.y / 0.19))
	var tall: float = size.y / rows
	for k: int in rows:
		for s: float in [-1.0, 1.0]:
			_plank(b, key, Vector3(size.x - 0.02, tall - 0.018, 0.028), at * KitMesh.xf(Vector3(0, tall * (k + 0.5), s * (h.z - 0.03))), 0.006)
			_plank(b, key, Vector3(0.028, tall - 0.018, size.z - 0.02), at * KitMesh.xf(Vector3(s * (h.x - 0.03), tall * (k + 0.5), 0)), 0.006)
	if not lid:
		return
	var across: int = maxi(3, roundi(size.x / 0.2))
	for k: int in across:
		_plank(b, key, Vector3(size.x / across - 0.012, 0.03, size.z - 0.02), at * KitMesh.xf(Vector3(-h.x + size.x * (k + 0.5) / across, size.y - 0.016, 0)), 0.006)
	# Battens on the corners and a brace across the long sides.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_plank(b, WOOD_DARK, Vector3(0.1, size.y, 0.024), at * KitMesh.xf(Vector3(sx * (h.x - 0.055), h.y, sz * (h.z - 0.006))), 0.005)
			_plank(b, WOOD_DARK, Vector3(0.024, size.y, 0.1), at * KitMesh.xf(Vector3(sx * (h.x - 0.006), h.y, sz * (h.z - 0.055))), 0.005)
		var run := Vector2(size.x - 0.2, size.y - 0.06)
		_plank(b, WOOD_DARK, Vector3(run.length(), 0.08, 0.02), at * KitMesh.xf(Vector3(0, h.y, sx * (h.z - 0.008)), Vector3(0, 0, sx * rad_to_deg(run.angle()))), 0.005)


static func _barrel(b: KitMesh.Builder, at: Transform3D, r: float, tall: float, paint: String) -> void:
	b.cyl(paint, r - 0.012, tall, at, 0.03, 20)
	for y: float in [0.02, tall * 0.34, tall * 0.67, tall - 0.045]:
		b.cyl(paint, r, 0.035, at * KitMesh.xf(Vector3(0, y, 0)), 0.012, 20)
	b.cyl("dark_steel", 0.05, 0.03, at * KitMesh.xf(Vector3(r * 0.5, tall - 0.01, 0)), 0.008, 8)


static func _freight(root: Node3D, loose: Node3D, index: int) -> void:
	var b := KitMesh.Builder.new(5431 + index, {}, "repaired")
	for x: float in [-0.95, 0.0, 0.95]:
		_plank(b, WOOD_DARK, Vector3(0.12, 0.14, 2.6), KitMesh.xf(Vector3(x, DECK - 0.11, 0)))
		for z: float in [-1.1, 1.1]:  # blocks down to uneven ground
			_plank(b, WOOD_GREY, Vector3(0.2, 1.0, 0.24), KitMesh.xf(Vector3(x, DECK - 0.67, z)))
	for k: int in 12:
		_plank(b, WOOD_GREY, Vector3(2.12, 0.04, 0.19), KitMesh.xf(Vector3(0, DECK - 0.022, -1.21 + 0.22 * k)), 0.008)
	var top := KitMesh.Builder.new(5441 + index, {}, "repaired")
	var woods: Array[String] = [WOOD, WOOD_GREY, WOOD, WOOD_GREY, WOOD]
	# The upper crates tip a little over the edge the wind presses them against.
	loose.position = Vector3(0, DECK + 0.7, 0)
	for k: int in CRATES.size():
		var at: Vector3 = CRATES[k][0]
		var size: Vector3 = CRATES[k][1]
		var up: bool = at.y > LOOSE_FROM
		var into: KitMesh.Builder = top if up else b
		var put: Transform3D = KitMesh.xf(at - Vector3(0, 0.7, 0) if up else at + Vector3(0, DECK, 0))
		_crate(into, put, size, woods[(k + index) % woods.size()])
		if k in [0, 1, 4]:  # the ferry's mark: a blue plate with a cream stripe
			var face: float = -1.0 if k != 4 else 1.0
			into.box("paint:#2f5f86", Vector3(0.34, 0.22, 0.014), put * KitMesh.xf(Vector3(0.0, size.y * 0.5, face * (size.z * 0.5 + 0.012))), 0.004)
			into.box(CREAM, Vector3(0.34, 0.05, 0.018), put * KitMesh.xf(Vector3(0.0, size.y * 0.5, face * (size.z * 0.5 + 0.012))), 0.004)
	for k: int in BARRELS.size():
		_barrel(b, KitMesh.xf((BARRELS[k][0] as Vector3) + Vector3(0, DECK, 0)), BARRELS[k][1], BARRELS[k][2], RED if (k + index) % 2 == 0 else "paint:#c9973a")
	_done(root, b)
	_done(loose, top)


static func _hopper(root: Node3D, index: int) -> void:
	var b := KitMesh.Builder.new(5451 + index, {}, "repaired")
	var paint: String = "paint:#c08a35" if index % 2 == 0 else "paint:#4f7280"
	# A steel tub that narrows to its foot: four leaning walls with ribs, on a frame with skids.
	var foot := Vector2(RIM.x - 0.38, RIM.y - 0.45)
	var low: float = 0.36
	for s: float in [-1.0, 1.0]:
		for e: Array in [[Vector3(s * foot.x, low, 0), Vector3(s * RIM.x, RIM_Y, 0), RIM.y, Vector3.BACK], [Vector3(0, low, s * foot.y), Vector3(0, RIM_Y, s * RIM.y), RIM.x, Vector3.RIGHT]]:
			var a: Vector3 = e[0]
			var c: Vector3 = e[1]
			var along: Vector3 = e[3]
			var up: Vector3 = (c - a).normalized()
			var out: Vector3 = Vector3(a.x, 0, a.z).normalized()
			var face := Basis(along, up, along.cross(up))
			b.box(paint, Vector3(float(e[2]) * 2.0 - 0.1, a.distance_to(c), 0.05), Transform3D(face, (a + c) * 0.5), 0.012)
			var ribs: int = 5 if float(e[2]) > 1.3 else 3
			for k: int in ribs:
				var off: Vector3 = along * lerpf(-1.0, 1.0, float(k) / (ribs - 1)) * (float(e[2]) - 0.3)
				b.box(paint, Vector3(0.07, a.distance_to(c) - 0.04, 0.07), Transform3D(face, (a + c) * 0.5 + off + out * 0.05), 0.012)
	for s: float in [-1.0, 1.0]:
		b.box("dark_steel", Vector3(0.11, 0.09, RIM.y * 2.0 + 0.1), KitMesh.xf(Vector3(s * RIM.x, RIM_Y - 0.08, 0)), 0.02)
		b.box("dark_steel", Vector3(RIM.x * 2.0 + 0.1, 0.09, 0.11), KitMesh.xf(Vector3(0, RIM_Y - 0.08, s * RIM.y)), 0.02)
		b.box("dark_steel", Vector3(0.16, 0.18, RIM.y * 2.0 - 0.1), KitMesh.xf(Vector3(s * 0.72, 0.09, 0)), 0.03)
		for e: float in [-1.0, 1.0]:
			b.rod("dark_steel", Vector3(s * 0.72, -0.9, e * 1.2), Vector3(s * 0.72, 0.1, e * 1.2), 0.08, 8)
			b.rod("dark_steel", Vector3(s * 0.72, 0.1, e * 1.35), Vector3(s * (RIM.x - 0.06), RIM_Y - 0.1, e * (RIM.y - 0.08)), 0.055, 8)
	b.box("dark_steel", Vector3(1.3, 0.2, 2.2), KitMesh.xf(Vector3(0, 0.28, 0)), 0.03)
	# Ore that fell off it.
	for k: int in 13:
		var a: float = k * 2.4 + index
		var r: float = 1.15 + 0.35 * fposmod(k * 0.618, 1.0)
		var s: float = 0.05 + 0.07 * fposmod(k * 0.37, 1.0)
		b.add("paint:#6b4a3a" if k % 3 != 0 else "paint:#4a4540", KitMesh.pebble(k % 3), Transform3D(Basis.from_euler(Vector3(k, k * 2.0, 0)).scaled(Vector3(s, s * 0.8, s)), Vector3(cos(a) * r, s * 0.4, sin(a) * (r + 0.55))))
	_done(root, b)


## One sheet over the heap: it hangs over the rim all round, its corners the lowest.
static func _tarpaulin(loose: Node3D, index: int) -> ShaderMaterial:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx: int = 30
	var nz: int = 40
	for k: int in nz + 1:
		for i: int in nx + 1:
			var cx: float = lerpf(-RIM.x - HEM, RIM.x + HEM, float(i) / nx)
			var cz: float = lerpf(-RIM.y - HEM, RIM.y + HEM, float(k) / nz)
			var ox: float = maxf(absf(cx) - RIM.x - 0.05, 0.0)
			var oz: float = maxf(absf(cz) - RIM.y - 0.05, 0.0)
			var over_: float = maxf(ox, oz) + 0.35 * minf(ox, oz)
			var fold: float = sin((cz if ox > oz else cx) * 9.0 + index) * 0.05 * over_ / HEM
			var x: float = signf(cx) * (minf(absf(cx), RIM.x + 0.06) + ox * 0.12) + (signf(cx) * fold if ox > 0.0 else 0.0)
			var z: float = signf(cz) * (minf(absf(cz), RIM.y + 0.06) + oz * 0.12) + (signf(cz) * fold if oz > 0.0 else 0.0)
			var y: float = _heap(clampf(cx, -RIM.x, RIM.x), clampf(cz, -RIM.y, RIM.y)) - over_
			st.set_color(Color(clampf(maxf(ox, oz) / (HEM - 0.05), 0.0, 1.0), 0, 0))
			st.set_uv(Vector2(cx, cz))
			st.add_vertex(Vector3(x, y, z))
	for k: int in nz:
		for i: int in nx:
			var a: int = k * (nx + 1) + i
			for q: int in [a, a + 1, a + nx + 2, a, a + nx + 2, a + nx + 1]:
				st.add_index(q)
	st.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	var mat: ShaderMaterial = _material(CLOTH_CODE)
	mat.set_shader_parameter("tint", Color("#5d7467") if index % 2 == 0 else Color("#8a7550"))
	mesh.material_override = mat
	mesh.visibility_range_end = FAR_M
	loose.add_child(mesh)
	return mat


# --- Pegs, the rag and the rope -------------------------------------------------------------------

## A mooring post of oak with an iron band and a cross pin. y = 0 is the ground.
static func peg() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5461, {}, "repaired")
	_pole(b, WOOD_DARK, Vector3(0, -0.6, 0), Vector3(0, 0.74, 0), 0.085)
	b.cyl("dark_steel", 0.093, 0.05, KitMesh.xf(Vector3(0, 0.64, 0)), 0.01, 12)
	b.rod("dark_steel", Vector3(0, 0.585, -0.2), Vector3(0, 0.585, 0.2), 0.022, 6)
	b.cyl("dark_steel", 0.13, 0.03, KitMesh.xf(Vector3(0, 0.0, 0)), 0.01, 12)
	_done(root, b)
	return root


## The coloured rag on the peg that is next. Its material wants gust and down_wind.
static func rag() -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: int in 11:
		var f: float = k / 10.0
		for s: float in [-1.0, 1.0]:
			st.set_color(Color(f, 0, 0))
			st.set_uv(Vector2(s * lerpf(0.04, 0.13, minf(f * 3.0, 1.0)), f * 0.75))
			st.add_vertex(Vector3(s * 0.13, 0, f * 0.75))
	for k: int in 10:
		for q: int in [0, 1, 3, 0, 3, 2]:
			st.add_index(k * 2 + q)
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	mesh.custom_aabb = AABB(Vector3.ONE * -0.9, Vector3.ONE * 1.8)
	var mat: ShaderMaterial = _material(CLOTH_CODE)
	mat.set_shader_parameter("rag", true)
	mat.set_shader_parameter("tint", Color("#ee4a2c"))
	mesh.material_override = mat
	mesh.visibility_range_end = FAR_M
	return mesh


static func _rope_line(pts: PackedVector3Array) -> MeshInstance3D:
	if _still == null:
		_still = _material(ROPE_CODE)
		_still.set_shader_parameter("bent", false)
	var a: Array = KitMesh.sweep(pts, ROPE_R, 7)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = a[KitMesh.ARR_V]
	arrays[Mesh.ARRAY_NORMAL] = a[KitMesh.ARR_N]
	arrays[Mesh.ARRAY_TEX_UV] = a[KitMesh.ARR_UV]
	arrays[Mesh.ARRAY_INDEX] = a[KitMesh.ARR_I]
	var mesh := MeshInstance3D.new()
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.mesh = made
	mesh.material_override = _still
	mesh.visibility_range_end = FAR_M
	return mesh


## Two and a half turns round a peg.
static func turns() -> MeshInstance3D:
	var pts := PackedVector3Array()
	for k: int in 31:
		var a: float = TAU * 2.5 * k / 30.0
		pts.append(Vector3(cos(a) * 0.115, TIE_Y - 0.075 + 0.15 * k / 30.0, sin(a) * 0.115))
	return _rope_line(pts)


## The rest of the rope, coiled on the ground beside a peg.
static func coil() -> MeshInstance3D:
	var pts := PackedVector3Array([Vector3(0.1, TIE_Y - 0.05, 0.03), Vector3(0.2, 0.26, 0.06), Vector3(0.24, 0.08, 0.1)])
	for k: int in 57:
		var a: float = TAU * k / 14.0
		var r: float = 0.27 - 0.018 * (k / 14.0) + 0.012 * sin(k * 1.9)
		pts.append(Vector3(0.42 + cos(a + PI) * r, 0.04 + 0.05 * k / 14.0, 0.1 + sin(a + PI) * r))
	return _rope_line(pts)


## A length of rope that follows the points given to its material with lay().
static func rope() -> MeshInstance3D:
	if _tube == null:
		var sides: int = 7
		var v := PackedVector3Array()
		var nn := PackedVector3Array()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		for i: int in POINTS:
			for k: int in sides + 1:
				var a: float = TAU * k / sides
				v.append(Vector3(cos(a), sin(a), i))
				nn.append(Vector3(cos(a), sin(a), 0))
				uv.append(Vector2(float(k) / sides, float(i) / (POINTS - 1)))
				if i < POINTS - 1 and k < sides:
					var q: int = i * (sides + 1) + k
					idx.append_array([q, q + sides + 2, q + 1, q, q + sides + 1, q + sides + 2])
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = nn
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = idx
		_tube = ArrayMesh.new()
		_tube.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mesh := MeshInstance3D.new()
	mesh.mesh = _tube
	mesh.material_override = _material(ROPE_CODE)
	mesh.custom_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 5, 8))
	mesh.visibility_range_end = FAR_M
	return mesh


static func lay(mesh: MeshInstance3D, pts: PackedVector3Array) -> void:
	var mat: ShaderMaterial = mesh.material_override
	var on: Vector3 = pts[POINTS - 1] - pts[0]
	mat.set_shader_parameter("pts", pts)
	mat.set_shader_parameter("side", Vector3(on.z, 0, -on.x).normalized() if Vector2(on.x, on.z).length() > 0.01 else Vector3.RIGHT)


## A taut rope from a to b over a thing: straight where it hangs free, along the top where it
## touches. slack 0..1 lifts it off the thing a little and lets the free ends sag.
static func over(what: String, a: Vector3, b: Vector3, slack: float) -> PackedVector3Array:
	const FINE: int = 140
	var lift: float = 0.09 if what == "hopper" else 0.045  # the cloth swells more than a boat rocks
	var line := PackedVector2Array()  # what holds it up: x along, y height
	var far: float = Vector2(b.x - a.x, b.z - a.z).length()
	for i: int in FINE + 1:
		var f: float = float(i) / FINE
		var y: float = a.y if i == 0 else b.y
		if i > 0 and i < FINE:
			y = height(what, lerpf(a.x, b.x, f), lerpf(a.z, b.z, f), ROPE_R * 0.8)
			if y == -INF:
				continue
		var p := Vector2(f * far, y)
		while line.size() > 1 and (line[-1] - line[-2]).cross(p - line[-1]) >= 0.0:
			line.remove_at(line.size() - 1)
		line.append(p)
	# A round top gives many small bends: they are joined to a few, or the rope has too few points.
	var turned: float = 0.0
	for k: int in range(line.size() - 2, 0, -1):
		turned += absf((line[k] - line[k - 1]).angle_to(line[k + 1] - line[k]))
		if turned < 0.12:
			line.remove_at(k)
		else:
			turned = 0.0
	# The bends stay where they are, the other points go into the longest stretches.
	var cuts := PackedInt32Array()
	cuts.resize(line.size() - 1)
	cuts.fill(1)
	for k: int in POINTS - line.size():
		var most: int = 0
		for q: int in cuts.size():
			if line[q].distance_to(line[q + 1]) / cuts[q] > line[most].distance_to(line[most + 1]) / cuts[most]:
				most = q
		cuts[most] += 1
	var out := PackedVector3Array()
	for q: int in cuts.size():
		var span: float = line[q].distance_to(line[q + 1])
		for k: int in cuts[q]:
			var t: float = float(k) / cuts[q]
			var p: Vector2 = line[q].lerp(line[q + 1], t)
			var f: float = p.x / far
			var y: float = p.y + slack * (lift * minf(1.0, 5.0 * minf(f, 1.0 - f)) - 0.3 * span * t * (1.0 - t))
			var at := Vector3(lerpf(a.x, b.x, f), y, lerpf(a.z, b.z, f))
			at.y = maxf(y, height(what, at.x, at.z, ROPE_R * 0.8) + slack * lift)
			out.append(at)
	out.append(b)
	return out


# --- For the bench --------------------------------------------------------------------------------

## A thing with its pegs, `tied` of them roped.
static func scene(what: String, index: int, tied: int, slack: float) -> Node3D:
	var root := Node3D.new()
	var made: Dictionary = thing(what, index)
	root.add_child(made["root"])
	if made["cloth"] != null:
		(made["cloth"] as ShaderMaterial).set_shader_parameter("loose", slack)
		(made["cloth"] as ShaderMaterial).set_shader_parameter("gust", 1.0)
	var at: PackedVector2Array = pegs(what)
	for k: int in at.size():
		var p: Node3D = peg()
		p.position = Vector3(at[k].x, 0, at[k].y)
		root.add_child(p)
		if k <= tied:
			p.add_child(turns())
		if k == tied:
			p.add_child(coil())
		if k == tied + 1:
			var r: MeshInstance3D = rag()
			r.position.y = 0.68
			(r.material_override as ShaderMaterial).set_shader_parameter("gust", 0.6)
			p.add_child(r)
		if k > 0 and k <= tied:
			var line: MeshInstance3D = rope()
			root.add_child(line)
			lay(line, over(what, Vector3(at[k - 1].x, TIE_Y, at[k - 1].y), Vector3(at[k].x, TIE_Y, at[k].y), slack))
	return root

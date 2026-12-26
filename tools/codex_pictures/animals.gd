extends RefCounted
## The animals (data/fauna.json) and the photos Lumi takes of them (the pic_ and photo_ trinkets of
## data/events.json), for tools/codex_pictures.gd. An animal's Codex page is a calm portrait in the
## studio; its photo is another moment, outdoors, with the white edge of a print.
##
## Each shot builds a small set round the animal, in metres, facing +z, and says what the camera
## sees with _frame(). Everything but that frame stays hidden until the camera has measured it.
## An animal without a shot of its own gets _portrait() or _snap(), by its kind and where it lives.

const UP_AT: float = 100.0  # the plants take their up from the planet's middle (plants/flora.gdshader)
const WET: Array[String] = ["fish", "frog", "turtle", "seal", "duck", "driftbell", "longback", "skipper"]  # as Fauna._batch
const HOMES: Dictionary = {"city": "verdance", "wild": "verdance", "cradle_landing": "verdance", "dust_flats": "ochre", "wild_dust": "ochre",
	"sunken_city": "tidewell", "wild_coast": "tidewell", "frozen_port": "rime", "wild_frost": "rime", "foundry": "anvil", "coast": "verdance"}
const TONES: Dictionary = {"gull": "tidewell", "fish": "tidewell", "driftbell": "tidewell", "longback": "tidewell", "skipper": "ochre", "seal": "rime"}
## planet -> [sky high, sky low, land far, land near] behind a photo
const OUTDOORS: Dictionary = {
	"verdance": [Color("#7fa3b4"), Color("#d8dcc8"), Color("#8b9c78"), Color("#4c5f38")],
	"ochre": [Color("#a89a86"), Color("#e6cda4"), Color("#c09a6a"), Color("#8f6b43")],
	"tidewell": [Color("#6f979f"), Color("#cfdcd3"), Color("#7fa09c"), Color("#456a69")],
	"rime": [Color("#7d9ab8"), Color("#dbe4ea"), Color("#b4c5d4"), Color("#8fa5b8")],
	"anvil": [Color("#5d5458"), Color("#c79a78"), Color("#7a6058"), Color("#4c3f3c")],
}
const SEA_DEEP := Color("#2c6066")

const GROUND: String = "shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nor : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile;
uniform float reach;
uniform float soft;
uniform vec3 tint : source_color;
varying vec2 at;
void vertex() { at = VERTEX.xz; UV = at / tile; TANGENT = vec3(1.0, 0.0, 0.0); BINORMAL = vec3(0.0, 0.0, 1.0); }
void fragment() {
	ALBEDO = texture(tex, UV).rgb * tint;
	NORMAL_MAP = texture(nor, UV).rgb;
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
	float w = sin(at.x / reach * 9.0) * 0.04 + sin(at.y / reach * 13.0 + at.x / reach * 5.0) * 0.04;
	ALPHA = 1.0 - smoothstep(reach * soft, reach, length(at) * (1.0 + w));
}"
const WATER: String = "shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform vec3 deep : source_color;
uniform vec3 sky : source_color;
uniform float unit;
uniform float reach;
uniform float soft;
uniform float body;
uniform vec4 ring[4];
varying vec2 at;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float high(vec2 p) {
	vec2 q = p / unit;
	float h = noise(q * vec2(2.2, 3.6)) * 0.55 + noise(q * vec2(5.0, 8.0) + 7.0) * 0.28 + noise(q * vec2(11.0, 17.0) + 3.0) * 0.1;
	for (int i = 0; i < 4; i++) {
		if (ring[i].w > 0.0) {
			float d = length((p - ring[i].xy) * vec2(1.0, 1.0)) / ring[i].z;
			h += sin(d * 9.0) * exp(-d * 1.1) * smoothstep(0.15, 0.6, d) * ring[i].w;
		}
	}
	return h;
}
void vertex() { at = VERTEX.xz; }
void fragment() {
	float e = unit * 0.02;
	float h = high(at);
	vec3 n = normalize(vec3((h - high(at + vec2(e, 0.0))) / e, 0.0, (h - high(at + vec2(0.0, e))) / e) * unit * 0.045 + vec3(0.0, 1.0, 0.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	float edge = 1.0 - smoothstep(reach * soft, reach, length(at));
	ALBEDO = deep * 0.7;
	EMISSION = mix(deep * 0.25, sky * 0.6, clamp(f, 0.0, 1.0)) + sky * smoothstep(0.62, 0.95, h) * 0.05;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	ALPHA = clamp(body + f * 0.5, 0.0, 1.0) * edge;
}"
const BACK: String = "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
uniform vec3 high : source_color;
uniform vec3 low : source_color;
uniform vec3 far_land : source_color;
uniform vec3 near_land : source_color;
uniform float away;
uniform float horizon;
uniform float mode;
uniform float seed;
varying vec2 at;
float hash(float n) { return fract(sin(n * 91.7 + seed) * 43758.5453); }
void vertex() {
	vec4 p = PROJECTION_MATRIX * vec4(0.0, 0.0, -away, 1.0);
	at = VERTEX.xy * 2.0;
	POSITION = vec4(at.x * p.w, at.y * p.w * sign(PROJECTION_MATRIX[1][1]), p.z, p.w);
}
void fragment() {
	vec3 c;
	if (mode < 0.5) {
		float up = at.y - horizon;
		c = mix(low, high, smoothstep(0.0, 1.7, up));
		float hill = 0.16 + 0.10 * sin(at.x * 2.1 + seed) + 0.05 * sin(at.x * 5.3 + seed * 2.0);
		c = mix(c, mix(far_land, low, 0.35), 1.0 - smoothstep(hill - 0.07, hill + 0.09, up));
		c = mix(c, far_land, 1.0 - smoothstep(-0.02, 0.10, up - 0.03 * sin(at.x * 3.7 + seed * 3.0)));
		c = mix(c, near_land, 1.0 - smoothstep(-0.9, 0.02, up));
		for (int i = 0; i < 14; i++) {
			float k = float(i);
			vec2 q = vec2(hash(k) * 2.4 - 1.2, horizon + 0.05 + hash(k + 40.0) * 0.5);
			float r = 0.05 + 0.09 * hash(k + 80.0);
			float d = length((at - q) * vec2(1.333, 1.0));
			c += low * (1.0 - smoothstep(r * 0.8, r, d)) * 0.05 * hash(k + 120.0);
		}
	} else if (mode < 1.5) {
		c = mix(near_land, high, smoothstep(-1.1, 0.4, at.y));
		c = mix(c, low, smoothstep(0.1, 1.3, at.y) * 0.8);
		float a = at.x - 0.35 * (1.3 - at.y);
		float ray = pow(0.5 + 0.5 * sin(a * 7.0 + seed), 3.0) + 0.6 * pow(0.5 + 0.5 * sin(a * 17.0 + seed * 3.0), 4.0);
		c += low * ray * 0.10 * smoothstep(-0.9, 1.0, at.y);
	} else {
		vec2 sun = vec2(0.45, 0.62);
		float d = length((at - sun) * vec2(1.333, 1.0));
		c = mix(high, low, smoothstep(1.2, -1.2, at.y));
		c += vec3(1.0, 0.9, 0.7) * (exp(-d * 2.4) * 0.35 + (1.0 - smoothstep(0.10, 0.14, d)) * 0.8 * far_land.r);
	}
	ALBEDO = c;
}"
const LENS: String = "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
uniform vec4 wash : source_color;
uniform float edge;
uniform float dim;
varying vec2 at;
void vertex() { at = VERTEX.xy * 2.0; POSITION = vec4(at, 0.5, 1.0); }
void fragment() {
	vec2 e = (1.0 - abs(at)) * vec2(1.333, 1.0);
	float in_ = min(e.x, e.y);
	float print_ = edge > 0.0 ? 1.0 - smoothstep(edge - 0.003, edge + 0.003, in_) : 0.0;
	float dark = dim * smoothstep(0.75, 1.5, length(at)) + (edge > 0.0 ? 0.25 * (1.0 - smoothstep(edge, edge + 0.014, in_)) : 0.0);
	vec4 c = vec4(wash.rgb * (1.0 - dark), 1.0 - (1.0 - wash.a) * (1.0 - dark));
	c.rgb = c.a > 0.0 ? wash.rgb * wash.a * (1.0 - dark) / c.a : vec3(0.0);
	ALBEDO = mix(c.rgb, vec3(0.86, 0.85, 0.81), print_);
	ALPHA = mix(c.a, 1.0, print_);
}"
const SMEAR: String = "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, depth_test_disabled;
uniform sampler2D screen : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 by;
void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 0.5, 1.0); }
void fragment() {
	vec3 c = vec3(0.0);
	for (int i = 0; i < 24; i++) { c += texture(screen, SCREEN_UV + by * (float(i) / 23.0 - 0.5)).rgb; }
	ALBEDO = c / 24.0;
	ALPHA = 1.0;
}"

static var _stage: Node3D
static var _rigs: Array = []  # [rig, action, seconds, look, eyes closed]
static var _look: Dictionary = {}
static var _all: Dictionary = {}
static var _shaders: Dictionary = {}
static var _solid: bool = false  # the smeared photo reads the picture before anything see-through is drawn
static var _still: ShaderMaterial
static var _photo_: bool = false
static var _planet: String = ""
static var _w: float = 1.0  # the frame's width
static var _pitch: float = 8.0


static func keys() -> Array:
	var out: Array = FaunaRules.ids().map(func(id: String) -> String: return "animals:" + id)
	for t: Dictionary in Economy.read_json("res://data/events.json")["trinkets"]:
		if MuseumSmall.is_photo(str(t["id"])):
			out.append("trinket:" + str(t["id"]))
	return out


static func make(key: String) -> Node3D:
	var id: String = key.get_slice(":", 1)
	var visitor: String = id.trim_prefix("photo_") if id.begins_with("photo_") else ""
	_solid = visitor == "velvet_hare"
	_photo_ = key.begins_with("trinket:")
	var sp: String = id.trim_prefix("pic_")
	if visitor == "" and not _known(sp):
		return null
	var root := Node3D.new()
	root.position.y = UP_AT
	_stage = Node3D.new()
	_stage.visible = false
	root.add_child(_stage)
	_rigs = []
	_look = {"yaw": 0.0, "zoom": 1.28, "frames": 6}
	_planet = "verdance" if visitor != "" else _home(sp)
	if visitor != "":
		if not _visitor(visitor):
			root.free()
			return null
	elif not (_photo(sp) if _photo_ else _calm(sp)):
		if _photo_:
			_snap(sp)
		else:
			_portrait(sp)
	_look["planet"] = _planet
	_all[key] = _look
	root.ready.connect(_show.bind(root, _stage, _rigs))
	return root


static func look(key: String) -> Dictionary:
	return _all.get(key, {})


## Shows the set once the camera has measured the frame (tools/codex_pictures.gd waits two frames),
## and puts away the studio's own floor: every set brings its ground.
static func _show(root: Node3D, stage: Node3D, rigs: Array) -> void:
	for r: Array in rigs:
		var rig: FaunaRig = r[0]
		rig._blink_t = 99.0
		rig.play(r[1], 1.0, 0.0)
		rig.set_eyes_closed(r[4])
		rig.look(r[3].x, r[3].y)
		rig.advance(r[2])
		if rig.has_meta("moss"):
			_mossy(rig)
	for i: int in 3:
		await root.get_tree().process_frame
	stage.visible = true
	(root.get_node("Frame") as Node3D).visible = false
	for c: Node in root.get_parent().get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh is PlaneMesh:
			(c as MeshInstance3D).visible = false


## An animal some other file has added counts as soon as the game can draw it.
static func _known(sp: String) -> bool:
	return FaunaRig.available(sp) or sp in FaunaModels.IDS or sp + "_fly" in FaunaModels.IDS


static func _home(sp: String) -> String:
	if TONES.has(sp):
		return TONES[sp]
	var regs: Array = FaunaRules.def(sp).get("regions", [])
	for r: String in ["city", "wild", "cradle_landing"]:
		if r in regs:
			return "verdance"
	var planets: Dictionary = FaunaRules.cfg().get("planets", {})
	for r: Variant in regs:
		if HOMES.has(str(r)):
			return HOMES[str(r)]
		if PLANETS.has(str(r)):
			return str(r)
		for p: String in planets:
			if str(r) in (planets[p] as Dictionary).get("regions", []):
				return p
	return "verdance"


const PLANETS: Array[String] = ["verdance", "ochre", "tidewell", "rime", "anvil"]


# --- The set -----------------------------------------------------------------------------------

## What the camera sees: w metres across at the animal, its middle at (x, y), from pitch degrees above.
static func _frame(w: float, y: float, pitch: float, x: float = 0.0) -> void:
	_w = w
	_pitch = pitch
	_look["pitch"] = pitch
	var f := MeshInstance3D.new()
	f.name = "Frame"
	var m := BoxMesh.new()
	m.size = Vector3(w, w * 0.75, 0.001)
	f.mesh = m
	f.position = Vector3(x, y, 0)
	_stage.get_parent().add_child(f)


static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]


static func _sheet(code: String, size: float, priority: int, p: Dictionary, flat: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if flat:
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE * size
		mi.mesh = pm
	else:
		var qm := QuadMesh.new()
		mi.mesh = qm
		mi.extra_cull_margin = 16000.0
	var m := ShaderMaterial.new()
	m.shader = _shader(code.replace("depth_draw_never", "depth_draw_opaque").replace("	ALPHA = 1.0 - smoothstep(reach", "	float a = 1.0 - smoothstep(reach") if _solid and code != SMEAR and code != LENS else code)
	m.render_priority = priority
	for k: String in p:
		m.set_shader_parameter(k, p[k])
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(mi)
	return mi


## A round of real ground. In the studio it fades out near the animal, in a photo far behind it.
static func _ground(tex: String, tile: float, tint: Color = Color.WHITE, y: float = 0.0) -> void:
	var reach: float = _w * (3.4 if _photo_ else 1.15)
	var g := _sheet(GROUND, reach * 2.2, 2, {"tex": AssetLib.tex(tex, "diff"), "nor": AssetLib.tex(tex, "nor_gl"), "tile": tile, "tint": tint,
		"reach": reach, "soft": 0.35 if _photo_ else 0.45}, true)
	g.position.y = y


static func _water(y: float = 0.0, rings: Array = [], deep: Color = SEA_DEEP, body: float = 0.72) -> void:
	var reach: float = _w * (4.5 if _photo_ else 1.2)
	var r4: Array[Vector4] = []
	for i: int in 4:
		r4.append(rings[i] if i < rings.size() else Vector4.ZERO)
	var sky: Color = OUTDOORS[_planet][1] if _photo_ else Color("#9fb9bd")
	var w := _sheet(WATER, reach * 2.2, 4, {"deep": deep, "sky": sky, "unit": _w * 0.5, "reach": reach, "soft": 0.4, "body": body, "ring": r4}, true)
	w.position.y = y


## mode 0: land and sky, 1: under water, 2: looking up at the sky (sun: 1 = the sun is in it).
static func _back(mode: int = 0, sun: float = 0.0, cols: Array = []) -> void:
	var c: Array = cols if not cols.is_empty() else OUTDOORS[_planet]
	var h: float = _w * 0.75
	var r: float = Vector2(_w, h).length() * 0.5
	var horizon: float = tan(deg_to_rad(_pitch)) / tan(deg_to_rad(13.0))
	_sheet(BACK, 1.0, 1, {"high": c[0], "low": c[1], "far_land": Color(sun, sun, sun) if mode == 2 else c[2], "near_land": c[3],
		"away": h * 0.5 / tan(deg_to_rad(13.0)) + r * 11.0, "horizon": horizon, "mode": float(mode), "seed": float(absi(str(_stage.get_child_count()).hash()) % 100) + _w * 10.0}, false)


static func _lens(wash: Color = Color(0, 0, 0, 0), dim: float = 0.0) -> void:
	_sheet(LENS, 1.0, 100, {"wash": wash, "edge": 0.075 if _photo_ else 0.0, "dim": dim}, false)


static func _add(mi: Node3D, pos: Vector3, turn: Vector3, s: Vector3) -> void:
	mi.transform = Transform3D(Basis.from_euler(turn * (PI / 180.0)) * Basis.from_scale(s), pos)
	_stage.add_child(mi)


static func _thing(mesh: Mesh, pos: Vector3, turn: Vector3 = Vector3.ZERO, s: float = 1.0, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	_add(mi, pos, turn, Vector3.ONE * s)
	return mi


## A scanned model, standing on pos.y whatever its own origin.
static func _scan(id: String, pos: Vector3, turn: Vector3 = Vector3.ZERO, s: float = 1.0) -> MeshInstance3D:
	var m: Mesh = AssetLib.model_mesh(id)
	var b: AABB = (Transform3D(Basis.from_euler(turn * (PI / 180.0)), Vector3.ZERO) * m.get_aabb())
	return _thing(m, pos - Vector3(b.get_center().x, b.position.y, b.get_center().z) * s, turn, s)


static func _rock(part: String, pos: Vector3, yaw: float, s: float, tint: Color = Color(0.6, 0.6, 0.6)) -> void:
	var m: Mesh = AssetLib.model_part("namaqualand_rocks_01", "namaqualand_rocks_02_" + part)
	var mat := m.surface_get_material(0).duplicate() as BaseMaterial3D
	mat.albedo_color = tint
	_thing(m, pos, Vector3(0, yaw, 0), s, mat)


static func _can(id: String, pos: Vector3, turn: Vector3) -> void:
	_thing(load("res://assets/litter/%s.res" % id), pos, turn)


static func _slab(size: Vector3, pos: Vector3, tex: String, tint: Color = Color.WHITE, turn: Vector3 = Vector3.ZERO, tile: float = 1.0) -> void:
	_thing(ProcMesh.rounded_box(size, minf(size.x, minf(size.y, size.z)) * 0.12), pos, turn, 1.0, AssetLib.pbr_material(tex, 1.0 / tile, tint, true))


## A plant of the regrowth kit, h metres for each metre of its own.
static func _plant(nm: String, pos: Vector3, h: float, tint: Color = Color.WHITE, dry: float = 0.0, yaw: float = NAN) -> void:
	var rnd: float = fposmod(pos.x * 7.31 + pos.z * 3.77 + 0.37, 0.98)
	var mi := _many(FloraKit.mesh(nm), [Transform3D(Basis(Vector3.UP, rnd * TAU if is_nan(yaw) else deg_to_rad(yaw)).scaled(Vector3.ONE * h), pos)], [Color(tint.r, tint.g, tint.b, floorf(dry * 8.0) + rnd)], Color.WHITE)
	if _still == null:
		_still = FloraKit.material().duplicate()
		_still.set_shader_parameter("wind", 0.1)  # the same picture every time
	mi.material_override = _still


## Grass behind and beside the animal, and a little low grass before it.
static func _grass(r0: float, r1: float, n: int, h: float, seed_: int, dry: float = 0.0, front: float = 0.35, nm: String = "grass_a") -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	for i: int in n:
		var a: float = r.randf() * TAU
		var d: float = lerpf(r0, r1, sqrt(r.randf()))
		var p := Vector3(cos(a) * d * 1.25, 0, sin(a) * d)
		var k: float = r.randf_range(0.65, 1.15) * (front if p.z > -r0 * 0.3 and absf(p.x) < r1 * 0.8 else 1.0)
		if k > 0.02:
			_plant(nm, p, h * k, Color.WHITE, dry)


static func _many(mesh: Mesh, xfs: Array, customs: Array, tint: Color) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i: int in xfs.size():
		mm.set_instance_transform(i, xfs[i])
		mm.set_instance_color(i, tint)
		mm.set_instance_custom_data(i, customs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.extra_cull_margin = 20.0
	_stage.add_child(mi)
	return mi


# --- The animals, dressed as fauna/fauna.gd dresses them --------------------------------------

## turn: degrees; y = 0 looks into the camera, + to the right. o: s (size), phase, gait, look (head
## yaw, + to its left), nod (head, + down), coat, tail, tint, tuck (a leg part drawn up, for one-legged birds).
static func _animal(model: String, pos: Vector3, turn: Vector3, o: Dictionary = {}) -> MultiMeshInstance3D:
	var sp: String = model.trim_suffix("_fly").trim_suffix("_sit").trim_suffix("_curl").trim_suffix("_stag").trim_suffix("_tuck")
	var d: Dictionary = FaunaRules.def(sp)
	var mesh: Mesh = o.get("mesh", FaunaModels.mesh(model))
	if o.has("tuck"):
		mesh = _tucked(mesh, int(o["tuck"]))
	var s: float = float(d.get("scale", 1.0)) * float(o.get("s", 1.0))
	var b := Basis.from_euler((turn + Vector3(0, 180, 0)) * (PI / 180.0)) if turn.x == 0.0 and turn.z == 0.0 else Basis(Vector3.UP, deg_to_rad(turn.y + 180.0)) * Basis(Vector3.BACK, deg_to_rad(turn.z)) * Basis(Vector3.RIGHT, deg_to_rad(-turn.x))
	var rigged: bool = Fauna.is_rigged(mesh)
	if model == "rat" and not rigged:
		var bb: AABB = mesh.get_aabb()
		b = b * Basis(Vector3.UP, PI) * Basis.from_scale(Vector3.ONE * 0.42 / maxf(bb.size.x, bb.size.z))
	var c: Color = Fauna.pack_custom(float(o.get("phase", 0.0)), float(o.get("gait", 0.0)), float(o.get("look", 0.0)), float(o.get("nod", 0.0)), int(o.get("coat", 0)), float(o.get("tail", 0.0)))
	var mi := _many(mesh, [Transform3D(b.scaled(Vector3.ONE * s), pos)], [c], o.get("tint", Color.WHITE))
	if rigged:
		mi.material_override = _coat(sp, d)
		FaunaModels.dress(mi.material_override, mesh, model)
	return mi


static func _coat(sp: String, d: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/fauna.gdshader")
	var coats: Array = d.get("coats", ["#ffffff"])
	var pal := PackedVector3Array()
	for k: int in 8:
		var c: Color = Color.html(str(coats[k % coats.size()]))
		pal.append(Vector3(c.r, c.g, c.b))
	mat.set_shader_parameter("coats", pal)
	if sp in WET:
		mat.set_shader_parameter("fur_rim", 0.12)
		mat.set_shader_parameter("roughness_base", 0.72 if sp == "frog" else 0.5)
	return mat


## The mesh with one leg folded up under the body.
static func _tucked(mesh: Mesh, part: int) -> Mesh:
	var out := ArrayMesh.new()
	for s: int in mesh.get_surface_count():
		var arr: Array = mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var c: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
		for i: int in v.size():
			if int(c[i * 4 + 3] + 0.5) == part:
				var piv := Vector3(c[i * 4], c[i * 4 + 1], c[i * 4 + 2])
				var p: Vector3 = v[i] - piv
				v[i] = piv + Vector3(p.x, p.y * 0.22 - 0.01, p.z * 0.6 + p.y * 0.12)
		arr[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mesh.surface_get_format(s))
	return out


## A skinned animal (fauna/fauna_rig.gd) at a moment of one of its actions.
static func _rig(id: String, pos: Vector3, yaw: float, action: String, at: float = 0.4, o: Dictionary = {}) -> FaunaRig:
	var r: FaunaRig = FaunaRig.make(id)
	if id == "cat":
		r.set_coat(FaunaRig.CAT_COATS[int(o.get("coat", 0))])
	var s: float = float(FaunaRules.def("deer" if id == "stag" else id).get("scale", 1.0)) * float(o.get("s", 1.0))
	_add(r, pos, Vector3(0, yaw + 180.0, 0), Vector3.ONE * s)
	if o.has("dim"):
		_dim(r, o["dim"])
	_rigs.append([r, action, at, Vector2(float(o.get("look", 0.0)), float(o.get("nod", 0.0))), float(o.get("closed", 0.0))])
	return r


## The studio's lamps are strong: pale fur keeps its shading when it is drawn a little darker.
static func _dim(r: FaunaRig, by: Color) -> void:
	for m: ShaderMaterial in r._own:
		var code: String = m.shader.code
		if "vec3 alb = c *" in code:
			var k: String = "vec3(%f, %f, %f) * " % [by.r, by.g, by.b]
			m.shader = _shader(code.replace("vec3 alb = c *", "vec3 alb = c * " + k).replace("vec3 alb0 = bc *", "vec3 alb0 = bc * " + k))


## Fireflies as the game draws them: small added glows.
static func _glow(pos: Vector3, size: float, a: float, c0: Color = Color(1, 1, 0.8), c1: Color = Color(0.6, 1.0, 0.3), priority: int = 101) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(1, 1, 1, a)
	m.render_priority = priority
	var g := Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, Color(c1.r, c1.g, c1.b, 0))
	g.add_point(0.25, Color(c0.lerp(c1, 0.55), 0.8))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	m.albedo_texture = t
	var mi := _thing(q, pos, Vector3.ZERO, 1.0, m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _drops(at: Vector3, r: float, n: int, size: float, seed_: int) -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = seed_
	var m := Mats.glass(Color(0.75, 0.86, 0.88, 0.75), 0.05)
	m.render_priority = 5
	for i: int in n:
		var a: float = rr.randf() * TAU
		var up: float = rr.randf()
		var s := SphereMesh.new()
		s.radius = size * rr.randf_range(0.4, 1.0)
		s.height = s.radius * 2.6
		s.radial_segments = 10
		s.rings = 6
		_thing(s, at + Vector3(cos(a) * r * (0.35 + up * 0.8), r * up * rr.randf_range(0.5, 1.4), sin(a) * r * (0.35 + up * 0.6)), Vector3(0, 0, -rad_to_deg(cos(a)) * 0.5), 1.0, m)


# --- Sets used more than once -----------------------------------------------------------------

static func _meadow(h: float, seed_: int, dry: float = 0.0, n: int = 26) -> void:
	_ground("leafy_grass", _w * 0.9, Color(0.42, 0.5, 0.36).lerp(Color(0.8, 0.7, 0.5), dry))
	_grass(_w * 0.3, _w * (1.5 if _photo_ else 0.75), n, h, seed_, dry)
	if _photo_:
		_back()


static func _pavement(kerb_y: float = 0.0) -> void:
	_ground("concrete_pavement", 1.1, Color(0.6, 0.6, 0.58), kerb_y)


static func _snow() -> void:
	_ground("snow_02", _w * 1.4, Color(0.6, 0.62, 0.65))


static func _seabed() -> void:
	_ground("sand_01", _w * 1.2, Color(0.55, 0.75, 0.72), -_w * 0.44)


static func _under(high: Color = Color("#3f8288")) -> void:
	_back(1, 0.0, [high, Color("#b4dcd2"), high, Color("#173f47")])


static func _reeds(at: Vector3, n: int, h: float, seed_: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	for i: int in n:
		_plant("grass_b", at + Vector3(r.randf_range(-1, 1) * h * 0.7, 0, r.randf_range(-0.5, 0.5) * h * 0.6), h * r.randf_range(0.7, 1.1))


# --- An animal without a shot of its own ------------------------------------------------------

static func _span(sp: String) -> Vector2:
	var b: AABB = FaunaModels.mesh(sp if sp in FaunaModels.IDS or FaunaRig.available(sp) else sp + "_fly").get_aabb()
	return Vector2(maxf(b.size.z, b.size.x), b.size.y) * float(FaunaRules.def(sp).get("scale", 1.0))


static func _portrait(sp: String) -> void:
	_plain(sp, 48.0, 12.0)


static func _snap(sp: String) -> void:
	_plain(sp, -28.0, 4.0)
	_lens()


static func _plain(sp: String, turn: float, pitch: float) -> void:
	var d: Dictionary = FaunaRules.def(sp)
	var kind: String = str(d.get("kind", ""))
	var size: Vector2 = _span(sp)
	var model: String = sp if sp in FaunaModels.IDS and not (kind == "soarer" and sp + "_fly" in FaunaModels.IDS) else sp + "_fly"
	if model != sp and not FaunaRig.available(sp):
		var fb: AABB = FaunaModels.mesh(model).get_aabb()
		size = Vector2(maxf(fb.size.x, fb.size.z), fb.size.y) * float(d.get("scale", 1.0))
	var n: int = 5 if FaunaRules.is_group(kind) else 1
	var w: float = maxf(size.x * 1.15, size.y * 1.9) * (1.9 if n > 1 else 1.0)
	var flying: bool = kind == "soarer" or not sp in FaunaModels.IDS and not FaunaRig.available(sp)
	var under: bool = kind in ["school", "drift"]
	var wet: bool = str(d.get("where", "")) in ["water", "sea"] and not under
	_frame(w, 0.0 if flying or under else size.y * (0.35 if wet else 0.52), (-14.0 if _photo_ else 18.0) if flying else 2.0 if under else pitch)
	if flying:
		_back(2, 0.0, [OUTDOORS[_planet][0], OUTDOORS[_planet][1], Color.BLACK, Color.BLACK])
	elif under:
		_under()
		_seabed()
	elif wet:
		_water(0.0, [Vector4(0, 0, size.x * 0.5, 0.5)])
		if _photo_:
			_back()
	else:
		match _planet:
			"ochre": _ground("sand_01", w, Color(0.6, 0.56, 0.5))
			"rime": _snow()
			"anvil": _ground("dirt", w, Color(0.6, 0.55, 0.52))
			"tidewell": _ground("damp_sand", w)
			_: _meadow(size.y * 0.5, sp.hash())
		if _photo_ and _planet != "verdance":
			_back()
	if FaunaRig.available(sp):
		_rig(sp, Vector3.ZERO, turn, "Idle", 0.4, {"look": deg_to_rad(-turn * 0.5)})
		return
	for i: int in n:
		var at := Vector3.ZERO if n == 1 else Vector3(sin(i * 2.4) * w * 0.3, cos(i * 1.7) * w * 0.2, -absf(sin(i * 1.3)) * w * 0.3)
		_animal(model, at, Vector3(0, turn + i * 9.0, 0), {"phase": i * 1.3 + (0.6 if _photo_ else 0.0), "gait": 0.45 if flying or n > 1 else 0.0, "coat": i})


# --- The Codex's portraits --------------------------------------------------------------------

static func _calm(sp: String) -> bool:
	match sp:
		"cat":
			_frame(0.66, 0.36, 8.0)
			_pavement()
			_slab(Vector3(0.95, 0.15, 0.4), Vector3(0, 0.075, 0), "concrete_wall_008", Color(0.62, 0.62, 0.6), Vector3(0, 6, 0), 0.8)
			_plant("weed", Vector3(0.27, 0.0, 0.2), 0.14)
			_rig("cat", Vector3(0, 0.15, 0), 32, "Sit", 0.5, {"look": -0.3})
		"pigeon":
			_frame(0.38, 0.115, 12.0)
			_pavement()
			_crumbs(9, 0.16)
			_animal(sp, Vector3(-0.01, 0, 0), Vector3(0, 58, 0), {"look": -0.35})
		"sparrow":
			_frame(0.25, 0.09, 10.0)
			_pavement()
			_slab(Vector3(0.6, 0.05, 0.16), Vector3(0, 0.02, 0), "concrete_wall_008", Color(0.62, 0.62, 0.6), Vector3(0, -8, 0), 0.5)
			_animal(sp, Vector3(0, 0.045, 0), Vector3(0, 50, 0), {"look": -0.3})
		"rat":
			_frame(0.44, 0.1, 13.0)
			_ground("rubble", 0.6, Color(0.5, 0.48, 0.46))
			_scan("can_rusted", Vector3(-0.15, 0, -0.17), Vector3(0, 30, 90))
			_can("can_02", Vector3(0.19, 0, -0.02), Vector3(0, 40, 0))
			_can("can_03", Vector3(-0.2, 0, 0.08), Vector3(0, 110, 0))
			_animal(sp, Vector3(0.02, 0, 0.02), Vector3(0, 52, 0))
		"rabbit":
			_frame(0.5, 0.15, 9.0)
			_meadow(0.15, 3)
			_plant("flower_daisy", Vector3(-0.17, 0, -0.04), 0.13)
			_animal(sp, Vector3.ZERO, Vector3(0, 52, 0), {"look": -0.35})
		"deer":
			_frame(1.75, 0.66, 5.0, 0.05)
			_meadow(0.36, 8)
			_plant("bush_a", Vector3(-0.75, 0, -0.7), 0.5)
			_rig("deer", Vector3.ZERO, 58, "Idle", 0.5, {"look": -0.7})
		"fox":
			_frame(1.0, 0.3, 7.0)
			_meadow(0.2, 5)
			_plant("fern", Vector3(-0.42, 0, -0.35), 0.35)
			_rig("fox", Vector3.ZERO, 58, "Idle", 0.5, {"look": -0.6})
		"bee":
			_frame(0.3, 0.19, 9.0)
			_ground("leafy_grass", 0.4, Color(0.42, 0.5, 0.36))
			_grass(0.08, 0.3, 10, 0.12, 2)
			_plant("flower_aster", Vector3(0.0, 0, -0.01), 0.33, Color(0.75, 0.6, 0.95))
			_bees([Vector3(-0.075, 0.23, 0.05), Vector3(0.065, 0.25, 0.03), Vector3(0.02, 0.19, 0.1), Vector3(-0.03, 0.27, -0.03), Vector3(0.1, 0.17, 0.02)])
		"songbird":
			_frame(0.27, 0.13, 6.0)
			_ground("leafy_grass", 0.4, Color(0.42, 0.5, 0.36))
			_grass(0.1, 0.3, 9, 0.1, 6)
			_branch(0.07, 0.013)
			_animal(sp, Vector3(0, 0.083, 0), Vector3(0, 42, 0), {"look": -0.3, "nod": -0.15})
		"firefly":
			_frame(0.8, 0.27, 6.0)
			_meadow(0.3, 12)
			_plant("fern", Vector3(-0.25, 0, -0.15), 0.4)
			_plant("flower_umbel", Vector3(0.24, 0, -0.1), 0.34)
			for p: Array in [[Vector3(-0.2, 0.3, 0.1), 1.0], [Vector3(0.05, 0.4, 0.05), 0.9], [Vector3(0.22, 0.2, 0.15), 1.0], [Vector3(-0.05, 0.15, 0.2), 0.8], [Vector3(0.3, 0.45, -0.1), 0.5],
					[Vector3(-0.32, 0.47, -0.2), 0.45], [Vector3(0.12, 0.28, -0.3), 0.5], [Vector3(-0.12, 0.5, -0.3), 0.4]]:
				_firefly(p[0], p[1])
		"fish":
			_frame(0.62, 0.0, 3.0)
			_under()
			_seabed()
			_school([[Vector3(-0.02, 0.0, 0.05), 66], [Vector3(0.1, 0.12, -0.12), 70], [Vector3(-0.2, 0.1, -0.2), 60], [Vector3(0.14, -0.1, -0.05), 72], [Vector3(-0.16, -0.11, -0.12), 64], [Vector3(0.28, 0.03, -0.35), 68], [Vector3(-0.32, 0.0, -0.4), 62]])
			_plant("grass_b", Vector3(-0.24, -0.27, -0.2), 0.22)
			_plant("grass_b", Vector3(0.27, -0.27, -0.3), 0.18)
		"duck":
			_frame(0.62, 0.11, 10.0)
			_water(0.03, [Vector4(0, 0, 0.17, 0.5)])
			_reeds(Vector3(-0.33, 0, -0.42), 4, 0.36, 4)
			_animal(sp, Vector3.ZERO, Vector3(0, 60, 0), {"look": -0.4})
		"frog":
			_frame(0.3, 0.07, 14.0)
			_water(-0.006, [Vector4(0.02, 0.06, 0.06, 0.4)])
			_rock("b", Vector3(0, -0.035, 0.01), 20, 0.98, Color(0.42, 0.45, 0.42))
			_rock("d", Vector3(0.17, -0.04, -0.06), 80, 0.6, Color(0.4, 0.43, 0.4))
			_reeds(Vector3(-0.12, -0.02, -0.14), 5, 0.24, 2)
			_reeds(Vector3(0.16, -0.02, -0.16), 3, 0.2, 9)
			_animal(sp, Vector3(0, 0.04, 0.02), Vector3(0, 32, 0), {"tint": Color(1.3, 1.35, 1.2)})
		"lizard":
			_frame(0.4, 0.07, 20.0, -0.04)
			_ground("sand_01", 0.6, Color(0.6, 0.56, 0.5))
			_rock("a", Vector3(0.14, -0.02, -0.17), 70, 0.8)
			_plant("weed", Vector3(-0.17, 0, -0.13), 0.1, Color.WHITE, 0.9)
			_animal(sp, Vector3(0.03, 0, 0), Vector3(0, 48, 0), {"look": -0.3, "nod": -0.25, "phase": 0.7, "gait": 0.4})
		"fennec":
			_frame(0.72, 0.2, 8.0)
			_ground("sand_01", 0.9, Color(0.6, 0.56, 0.5))
			_plant("grass_b", Vector3(-0.27, 0, -0.2), 0.2, Color.WHITE, 1.0)
			_plant("grass_b", Vector3(0.3, 0, -0.26), 0.15, Color.WHITE, 1.0)
			_rig(sp, Vector3.ZERO, 45, "Idle", 0.5, {"look": -0.4, "dim": Color(0.66, 0.64, 0.62)})
		"seal":
			_frame(1.55, 0.3, 9.0)
			_ground("concrete_floor_worn_001", 1.4, Color(0.75, 0.8, 0.84))
			_animal(sp, Vector3.ZERO, Vector3(0, 52, 0), {"look": -0.4})
		"gull":
			_frame(0.66, 0.24, 7.0)
			_ground("concrete_floor_worn_001", 1.4, Color(0.75, 0.8, 0.8))
			_slab(Vector3(1.1, 0.1, 0.3), Vector3(0, 0.05, 0), "concrete_wall_008", Color(0.6, 0.62, 0.62), Vector3(0, -7, 0), 0.8)
			_animal(sp, Vector3(0, 0.1, 0), Vector3(0, 55, 0), {"look": -0.35, "tint": Color(0.84, 0.85, 0.87)})
		"arctic_fox":
			_frame(0.85, 0.24, 8.0)
			_snow()
			_rock("a", Vector3(-0.32, -0.04, -0.3), 20, 1.3, Color(0.5, 0.52, 0.58))
			_rig(sp, Vector3.ZERO, 45, "Idle", 0.5, {"look": -0.4, "dim": Color(0.5, 0.53, 0.57)})
		"heron":
			_frame(1.3, 0.5, 5.0, 0.08)
			_water(0.03, [Vector4(0, 0, 0.1, 0.6)])
			_reeds(Vector3(-0.42, 0, -0.4), 5, 0.5, 3)
			_animal(sp, Vector3.ZERO, Vector3(0, 62, 0), {"look": -0.3})
		"turtle":
			_frame(0.66, 0.06, 20.0)
			_water(0.035, [Vector4(0, 0, 0.2, 0.4)], Color("#2f6460"), 0.6)
			_animal(sp, Vector3.ZERO, Vector3(0, 42, 0), {"look": -0.25, "nod": -0.2, "phase": 0.9, "gait": 0.12, "tint": Color(1.4, 1.4, 1.3)})
		"crane":
			_frame(1.95, 0.12, 30.0, -0.1)
			_back(2, 0.0, [Color("#41718f"), Color("#93b4bf"), Color.BLACK, Color.BLACK])
			_animal("crane_fly", Vector3(0, 0, 0), Vector3(0, 38, 14), {"phase": 0.4, "gait": 0.3, "tail": 0.4, "tint": Color(0.86, 0.87, 0.9)})
		"glasswing":
			_frame(1.75, 0.12, 38.0)
			_back(2, 0.0, [Color("#41718f"), Color("#93b4bf"), Color.BLACK, Color.BLACK])
			_animal("glasswing_fly", Vector3(0, 0, 0), Vector3(0, 34, 12), {"phase": 0.4, "gait": 0.15, "tail": 0.5, "tint": Color(1.35, 1.35, 1.35)})
		"mossback":
			_frame(0.68, 0.17, 10.0)
			_meadow(0.15, 4)
			_plant("flower_daisy", Vector3(0.25, 0, -0.06), 0.14)
			_animal(sp, Vector3.ZERO, Vector3(0, 48, 0), {"look": -0.3, "tint": Color(1.25, 1.3, 1.2)})
		"skipper":
			_frame(0.3, 0.05, 16.0)
			_ground("damp_sand", 0.5, Color(0.85, 0.82, 0.78))
			_rock("d", Vector3(-0.13, -0.012, -0.12), 110, 0.5)
			_animal(sp, Vector3.ZERO, Vector3(0, 30, 0))
		"driftbell":
			_frame(0.72, 0.0, 1.0)
			_under()
			_bells([[Vector3(-0.02, 0.05, 0), 1.0], [Vector3(-0.42, 0.2, -0.6), 0.9], [Vector3(0.45, 0.17, -0.8), 1.0], [Vector3(0.4, -0.22, -0.4), 0.7]])
		"longback":
			_frame(5.2, 0.6, 8.0, 0.7)
			_water(0.0, [Vector4(2.2, 0.6, 1.0, 0.5), Vector4(-1.0, 0.4, 0.8, 0.4)], Color("#28545c"), 0.66)
			_animal(sp, Vector3(0, 0.2, 0), Vector3(3, 56, 0), {"tint": Color(1.5, 1.5, 1.5)})
			_spout(Vector3(1.75, 0.65, 1.15))
		_: return false
	_lens(Color(0.02, 0.03, 0.09, 0.62) if sp == "firefly" else Color(0, 0, 0, 0))
	return true


# --- Lumi's photos ----------------------------------------------------------------------------

static func _photo(sp: String) -> bool:
	var wash := Color(0, 0, 0, 0)
	match sp:
		"cat":  # asleep on a warm engine
			_frame(0.56, 0.6, 14.0)
			_back()
			_ground("worn_asphalt", 1.6, Color(0.8, 0.8, 0.8))
			_scan("portable_generator", Vector3(0, -0.13, 0), Vector3(0, 12, 0))
			_rig("cat", Vector3(0, 0.46, 0), 60, "Sleep", 0.8, {"closed": 1.0, "coat": 5})
		"pigeon":  # right up to the lens
			_frame(0.25, 0.125, 2.0, -0.01)
			_back()
			_pavement()
			_animal(sp, Vector3(-0.02, 0, 0), Vector3(0, 26, 10), {"look": -0.1, "nod": -0.1})
			_animal(sp, Vector3(-0.3, 0, -0.55), Vector3(0, 70, 0), {"nod": 0.9})
		"sparrow":  # an argument
			_frame(0.34, 0.11, 6.0)
			_back()
			_pavement()
			_slab(Vector3(0.9, 0.05, 0.16), Vector3(0, 0.02, 0), "concrete_wall_008", Color(0.62, 0.62, 0.6), Vector3(0, 3, 0), 0.5)
			_animal(sp, Vector3(-0.085, 0.045, 0), Vector3(0, 74, 0), {"nod": -0.3})
			_animal(sp, Vector3(0.085, 0.045, 0.01), Vector3(6, -70, 0), {"nod": 0.15, "s": 1.05})
		"rat":
			_frame(0.4, 0.12, 6.0)
			_back()
			_ground("rubble", 0.6, Color(0.5, 0.48, 0.46))
			_scan("old_tyre", Vector3(0.05, 0, -0.1), Vector3(90, 0, 0), 0.8)
			_animal(sp, Vector3(-0.02, 0.105, 0.0), Vector3(0, 28, 0), {"tint": Color.WHITE})
			_can("can_01", Vector3(-0.19, 0, 0.08), Vector3(0, 20, 0))
		"rabbit":  # eating the flower
			_frame(0.42, 0.15, 3.0)
			_meadow(0.16, 14)
			_plant("flower_daisy", Vector3(-0.105, 0, 0.1), 0.115)
			_plant("flower_poppy", Vector3(0.17, 0, -0.1), 0.17, Color(0.9, 0.3, 0.2))
			_animal(sp, Vector3(0.03, 0, 0), Vector3(0, -30, 0), {"look": 0.1, "nod": 0.5, "coat": 1})
		"deer":
			_frame(1.55, 0.52, 3.0, -0.12)
			_meadow(0.42, 21)
			_plant("tree_birch_0", Vector3(0.9, 0, -1.6), 1.0)
			_plant("bush_b", Vector3(-1.1, 0, -1.4), 0.7)
			_rig("stag", Vector3(0, 0, 0), -35, "Eating", 1.0)
		"fox":  # one step back
			_frame(0.92, 0.33, 2.0)
			_meadow(0.22, 31)
			_plant("bush_c", Vector3(0.7, 0, -1.0), 0.5)
			_rig("fox", Vector3.ZERO, 16, "Sit", 1.2, {"look": -0.15})
		"bee":
			_frame(0.15, 0.22, 4.0)
			_back()
			_plant("flower_poppy", Vector3(-0.005, 0, -0.02), 0.2, Color(0.92, 0.32, 0.2))
			_plant("flower_daisy", Vector3(0.12, 0, -0.2), 0.2)
			_plant("flower_daisy", Vector3(-0.15, 0, -0.3), 0.21)
			_animal(sp, Vector3(0.012, 0.225, 0.02), Vector3(-6, -48, 6), {"s": 1.6, "phase": 1.0, "gait": 0.7})
		"songbird":
			_frame(0.22, 0.13, 0.0)
			_back()
			_branch(0.07, 0.012)
			_plant("bush_a", Vector3(-0.3, -0.1, -0.8), 0.5)
			_animal(sp, Vector3(0, 0.08, 0), Vector3(14, -50, 0), {"look": 0.2, "nod": -0.45})
		"firefly":
			_frame(0.5, 0.3, 3.0)
			_meadow(0.34, 40)
			wash = Color(0.008, 0.012, 0.04, 0.88)
			for p: Array in [[Vector3(-0.12, 0.36, 0.1), 1.0], [Vector3(0.1, 0.28, 0.15), 1.0], [Vector3(0.02, 0.2, 0.05), 0.75], [Vector3(0.17, 0.42, -0.1), 0.6], [Vector3(-0.19, 0.2, -0.1), 0.6]]:
				_firefly(p[0], p[1], 0.45)
		"fish":  # nose to the lens
			_frame(0.36, 0.0, 0.0)
			_under(Color("#4c8a80"))
			_school([[Vector3(-0.02, 0.0, 0.12), 14], [Vector3(0.2, 0.1, -0.45), 100], [Vector3(-0.2, 0.09, -0.55), 95], [Vector3(0.1, -0.12, -0.6), 108], [Vector3(-0.28, -0.08, -0.7), 98], [Vector3(0.33, -0.02, -0.75), 104]], 0.6)
		"duck":  # dabbling
			_frame(0.6, 0.13, 5.0)
			_water(0.0, [Vector4(-0.05, 0, 0.12, 0.8), Vector4(0.1, 0.1, 0.1, 0.4)])
			_back()
			_reeds(Vector3(0.5, 0, -0.9), 5, 0.42, 14)
			_animal(sp, Vector3(-0.04, -0.03, 0), Vector3(74, 58, 0), {})
			_animal(sp, Vector3(0.2, -0.03, -0.5), Vector3(0, -52, 0), {"look": 0.5})
			_drops(Vector3(-0.04, 0.0, 0.02), 0.1, 9, 0.006, 5)
		"frog":  # plop
			_frame(0.36, 0.1, 5.0)
			_water(0.0, [Vector4(-0.11, 0.0, 0.05, 1.0)])
			_back()
			_reeds(Vector3(0.22, 0, -0.35), 5, 0.26, 4)
			_animal(sp, Vector3(0.0, 0.09, 0), Vector3(20, -60, 0), {"phase": -1.57, "gait": 0.9, "coat": 1, "tint": Color(1.35, 1.4, 1.2)})
			_drops(Vector3(-0.11, 0.0, 0.0), 0.05, 10, 0.004, 3)
		"lizard":
			_frame(0.32, 0.12, 5.0)
			_back()
			_ground("sand_01", 0.6, Color(0.6, 0.56, 0.5))
			_rock("b", Vector3(-0.02, -0.04, 0.02), 190, 1.75)
			_rock("c", Vector3(0.2, -0.01, -0.3), 60, 1.2)
			_animal(sp, Vector3(0.02, 0.09, 0.03), Vector3(0, -40, 0), {"look": 0.25, "nod": -0.3, "coat": 2})
		"fennec":
			_frame(0.6, 0.23, 2.0)
			_back()
			_ground("sand_01", 0.9, Color(0.6, 0.56, 0.5))
			_plant("grass_b", Vector3(0.24, 0, -0.3), 0.22, Color.WHITE, 1.0)
			_rig(sp, Vector3(0, 0, -0.05), 24, "Idle_2", 0.6, {"look": -0.75, "dim": Color(0.66, 0.64, 0.62)})
		"seal":  # doing nothing
			_frame(1.35, 0.25, 4.0)
			_back()
			_snow()
			_animal(sp, Vector3(0, -0.02, 0), Vector3(-4, -24, -14), {"look": 0.1, "nod": 0.45, "coat": 2})
			_animal(sp, Vector3(0.75, 0, -1.3), Vector3(0, 60, 0), {"s": 0.95})
		"gull":
			_frame(1.0, 0.1, -10.0, 0.06)
			_back(2)
			_animal("gull_fly", Vector3.ZERO, Vector3(8, -22, -10), {"phase": 0.5, "gait": 0.5, "tint": Color(0.86, 0.87, 0.9)})
		"arctic_fox":
			_frame(0.74, 0.22, 2.0)
			_back()
			_snow()
			_rig(sp, Vector3(0, 0, 0), -30, "Idle_2_HeadLow", 0.7, {"look": 0.3, "dim": Color(0.5, 0.53, 0.57)})
			_flakes(40)
		"heron":  # the strike
			_frame(1.15, 0.38, 4.0, -0.16)
			_water(0.03, [Vector4(-0.3, 0.1, 0.1, 0.9), Vector4(0.1, 0, 0.08, 0.5)])
			_back()
			_reeds(Vector3(0.7, 0, -1.2), 6, 0.6, 6)
			_animal(sp, Vector3(0.12, 0, 0), Vector3(10, -66, 0), {"nod": 1.15})
		"turtle":
			_frame(0.42, 0.05, 6.0)
			_water(0.03, [Vector4(0.0, 0.1, 0.12, 0.6)], Color("#2f6460"), 0.62)
			_back()
			_animal(sp, Vector3(0, 0, -0.05), Vector3(8, -12, 0), {"nod": -0.3, "look": 0.1, "phase": 2.0, "gait": 0.3, "tint": Color(1.5, 1.5, 1.35)})
		"crane":
			_frame(1.75, 0.0, -24.0)
			_back(2, 1.0)
			_animal("crane_fly", Vector3(-0.1, 0, 0), Vector3(6, -35, 14), {"phase": 5.6, "gait": 0.5})
			_animal("crane_fly", Vector3(1.6, 1.3, -5.5), Vector3(0, -40, 0), {"phase": 1.0, "gait": 0.5})
			_animal("crane_fly", Vector3(-2.4, 1.0, -7.5), Vector3(0, -40, 0), {"phase": 3.0, "gait": 0.5})
		"glasswing":
			_frame(1.75, 0.0, -34.0)
			_back(2, 1.0)
			_animal("glasswing_fly", Vector3(-0.1, -0.05, 0), Vector3(4, -30, 16), {"phase": 0.9, "gait": 0.25, "tail": 0.5})
			_animal("glasswing_fly", Vector3(1.4, 1.6, -4.0), Vector3(0, -80, -20), {"phase": 2.0, "gait": 0.2, "coat": 1})
		"mossback":
			_frame(0.7, 0.17, 5.0)
			_meadow(0.16, 52)
			_animal("mossback_tuck", Vector3(0.09, 0, -0.18), Vector3(0, -30, 0), {"coat": 1, "s": 1.05, "tint": Color(1.35, 1.4, 1.25)})
			_animal(sp, Vector3(-0.13, 0, 0.1), Vector3(0, 24, 0), {"s": 0.68, "look": -0.2, "nod": -0.25, "tint": Color(1.35, 1.4, 1.25)})
		"skipper":
			_frame(0.26, 0.045, 5.0)
			_back()
			_ground("damp_sand", 0.5, Color(0.85, 0.82, 0.78))
			_animal(sp, Vector3.ZERO, Vector3(0, -14, 0), {"phase": 1.2, "gait": 0.6, "coat": 2})
			_animal(sp, Vector3(-0.24, 0, -0.45), Vector3(0, 100, 0), {"phase": 0.5, "gait": 0.6})
			_animal(sp, Vector3(0.2, 0, -0.6), Vector3(0, 60, 0), {"phase": 2.5, "gait": 0.6})
		"driftbell":
			_frame(0.9, 0.05, -16.0)
			_under(Color("#4a9094"))
			_bells([[Vector3(-0.16, -0.02, 0.1), 1.0], [Vector3(0.22, 0.2, -0.15), 0.85], [Vector3(-0.35, 0.33, -0.6), 0.9], [Vector3(0.5, 0.45, -1.0), 1.0], [Vector3(0.05, 0.6, -1.4), 0.9], [Vector3(0.38, -0.2, -0.3), 0.7], [Vector3(-0.8, 0.15, -1.2), 1.0]])
		"longback":  # the flukes
			_frame(4.2, 0.6, 3.0)
			_water(0.0, [Vector4(0, 0.2, 0.7, 0.9)], Color("#28545c"), 0.8)
			_back()
			_animal(sp, Vector3(0.0, -0.75, -3.0), Vector3(20, 172, 0), {"phase": PI * 1.5, "gait": 0.95})
			_drops(Vector3(0, 0.1, 0), 0.8, 26, 0.03, 9)
		_: return false
	_lens(wash)
	return true


## The five rare visitors (systems/museum_small.gd VISITORS: a species and its tint).
static func _visitor(v: String) -> bool:
	if not MuseumSmall.VISITORS.has(v):
		return false
	var who: Array = MuseumSmall.VISITORS[v]
	var tint: Color = who[1]
	var smear := Vector2.ZERO
	var wash := Color(0, 0, 0, 0)
	match v:
		"glowtail_fox":
			_frame(0.95, 0.3, 3.0)
			_meadow(0.22, 61)
			_rig("fox", Vector3(0.05, 0, 0), -48, "Walk", 0.3, {"look": 0.7})
			wash = Color(0.03, 0.05, 0.12, 0.34)
			for i: int in 7:
				_glow(Vector3(0.24 + i * 0.03, 0.29 - absf(i - 3) * 0.012, -0.2), 0.26, 0.24, Color(0.7, 0.98, 1.0), Color(0.2, 0.75, 1.0))
		"moss_deer":
			_frame(1.15, 0.98, 2.0, -0.1)
			_meadow(0.4, 71)
			_rig("stag", Vector3(0.1, 0, 0), -38, "Idle", 0.6, {"look": 0.45}).set_meta("moss", true)
		"lantern_hedgehog":
			_frame(0.66, 0.15, 7.0, -0.03)
			_meadow(0.14, 81)
			_hedgehog(Vector3(0, 0, 0), -38, tint)
			_beetle(Vector3(-0.21, 0, 0.24), 40, 0.03)
			wash = Color(0.03, 0.04, 0.12, 0.3)
		"prism_heron":
			_frame(1.15, 0.48, 3.0)
			_planet = "tidewell"
			_water(0.03, [Vector4(0, 0, 0.1, 0.6)])
			_back()
			_animal(str(who[0]), Vector3.ZERO, Vector3(0, -58, 0), {"look": 0.3, "tint": tint, "tuck": 4})
			for i: int in 22:
				var a: float = deg_to_rad(-35.0 + i * 5.0)
				for k: int in 6:
					var c := Color.from_hsv(k * 0.15, 0.85, 1.0)
					_glow(Vector3(0.02 + cos(a) * (0.3 + k * 0.022), 0.42 + sin(a) * (0.3 + k * 0.022), -0.12), 0.055, 0.16 * sin(PI * (i + 0.5) / 22.0), c, c, 6)
		"velvet_hare":
			_frame(0.55, 0.17, 3.0)
			_meadow(0.14, 91)
			_animal(str(who[0]), Vector3(0, 0.05, 0), Vector3(-8, -58, 0), {"tint": tint, "phase": 1.6, "gait": 0.8, "look": 0.4})
			smear = Vector2(0.03, 0.006)
		_:
			return false
	if smear != Vector2.ZERO:
		_sheet(SMEAR, 1.0, 99, {"by": smear}, false)
	_lens(wash)
	return true


## Moss along the antlers, hanging a little, and two butterflies resting there.
static func _mossy(rig: FaunaRig) -> void:
	var bone: int = rig.skel.find_bone("head")
	var pose: Transform3D = rig.skel.global_transform * rig.skel.get_bone_global_pose(bone) * rig.skel.get_bone_global_rest(bone).affine_inverse()
	var rr := RandomNumberGenerator.new()
	rr.seed = 3
	var mats: Array[StandardMaterial3D] = []
	for c: Color in [Color(0.2, 0.29, 0.1), Color(0.28, 0.36, 0.13), Color(0.15, 0.23, 0.09)]:
		var m := AssetLib.pbr_material("leafy_grass", 12.0, c * 1.3, true)
		mats.append(m)
	var stage: Node3D = rig.get_parent()
	for mi: MeshInstance3D in rig.meshes:
		if not str(mi.name).begins_with("Antler"):
			continue
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var top := Vector3(0, -99, 0)
		for i: int in v.size():
			var p: Vector3 = pose * v[i]
			if p.y > top.y:
				top = p
		for k: int in 170:
			var p: Vector3 = pose * v[rr.randi() % v.size()]
			var ball := SphereMesh.new()
			ball.radius = rr.randf_range(0.004, 0.0085)
			ball.height = ball.radius * rr.randf_range(1.7, 3.0)
			ball.radial_segments = 10
			ball.rings = 6
			var b := MeshInstance3D.new()
			b.mesh = ball
			b.material_override = mats[k % 3]
			stage.add_child(b)
			b.global_position = p - Vector3(0, ball.height * 0.25, 0)
		_butterfly(stage, top - Vector3(0, 0.006, 0), 30.0 if str(mi.name).ends_with("-1") else -65.0)


static func _butterfly(stage: Node3D, at: Vector3, yaw: float) -> void:
	var b := FaunaMesh.new()
	b.ell(Vector3(0, 0.006, 0), Vector3(0.003, 0.003, 0.016), Color(0.12, 0.1, 0.09))
	for x: float in [-1.0, 1.0]:
		b.ell(Vector3(0.014 * x, 0.022, -0.008), Vector3(0.017, 0.001, 0.014), Color(0.93, 0.62, 0.2), 0.0, Vector3(0, 20 * x, 48 * x))
		b.ell(Vector3(0.011 * x, 0.018, 0.011), Vector3(0.012, 0.001, 0.011), Color(0.95, 0.78, 0.4), 0.0, Vector3(0, -20 * x, 48 * x))
	var mi := MeshInstance3D.new()
	mi.mesh = b.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	mi.material_override = m
	stage.add_child(mi)
	mi.global_position = at
	mi.rotation_degrees.y = yaw


## The hedgehog is the mossback under spines: one from every few points of its shell, the tips alight.
static func _hedgehog(pos: Vector3, yaw: float, tint: Color) -> void:
	_animal("mossback", pos, Vector3(0, yaw, 0), {"tint": Color(1.0, 0.92, 0.86) * tint, "look": -0.2, "nod": 0.1})
	var arr: Array = FaunaModels.mesh("mossback").surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var c: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var turn := Basis(Vector3.UP, deg_to_rad(yaw + 180.0))
	var used: Array[Vector3] = []
	var spine: Mesh = ProcMesh.cyl(0.0006, 0.0026, 0.04, 6)
	var tip: Mesh = ProcMesh.cyl(0.0003, 0.0012, 0.017, 6)
	var brown := StandardMaterial3D.new()
	brown.albedo_color = Color(0.2, 0.15, 0.11)
	brown.roughness = 0.6
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_color = Color("#ff9a1e")
	lit.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	lit.render_priority = 101
	for i: int in v.size():
		if int(c[i * 4 + 3] + 0.5) != 0 or v[i].y < 0.1 or n[i].y < 0.05 or used.any(func(u: Vector3) -> bool: return u.distance_to(v[i]) < 0.017):
			continue
		used.append(v[i])
		var d: Vector3 = (n[i] + Vector3(sin(i * 1.7) * 0.18, 0.1, 0.55 + sin(i * 2.9) * 0.15)).normalized()
		var b := turn * Basis(Quaternion(Vector3.UP, d))
		for k: int in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = spine if k == 0 else tip
			mi.material_override = brown if k == 0 else lit
			mi.transform = Transform3D(b, pos + turn * (v[i] + d * (0.016 if k == 0 else 0.036)))
			_stage.add_child(mi)
		if used.size() % 3 == 0:
			_glow(pos + turn * (v[i] + d * 0.05), 0.045, 0.22, Color(1.0, 0.7, 0.3), Color(1.0, 0.42, 0.05))


static func _beetle(pos: Vector3, yaw: float, length: float) -> void:
	var b: Node3D = (load("res://assets/critters/beetle/beetle_mid.glb") as PackedScene).instantiate()
	_add(b, pos, Vector3(0, yaw, 0), Vector3.ONE * length / 1.6)


# --- Small things -----------------------------------------------------------------------------

static func _crumbs(n: int, r: float) -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = 4
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.72, 0.56, 0.36)
	for i: int in n:
		var s: float = rr.randf_range(0.003, 0.007)
		_thing(ProcMesh.rounded_box(Vector3(s * 1.4, s, s), s * 0.3), Vector3(rr.randf_range(0.0, r), s * 0.4, rr.randf_range(-0.02, r * 0.7)), Vector3(0, rr.randf() * 360.0, 0), 1.0, m)


static func _branch(y: float, r: float) -> void:
	_scan("dead_tree_trunk", Vector3(0.05, y - r, 0), Vector3(0, 6, 0), r / 0.13)


static func _bees(at: Array) -> void:
	for i: int in at.size():
		_animal("bee", at[i], Vector3(0, [62.0, -58.0, 30.0, 110.0, -75.0][i % 5], 0), {"s": 1.6, "phase": 0.6 + i * 1.1, "gait": 0.8})


static func _firefly(p: Vector3, a: float, s: float = 1.0) -> void:
	_glow(p, 0.14 * s * (0.6 + 0.6 * a), a)


## The game's lake fish has its fins a finger's width off its body, which only shows this close:
## a tail stock and a fin's root for it, moving with the rest.
static func _fish_joins() -> Mesh:
	var b := FaunaMesh.new()
	b.rig(FaunaMesh.FLEX, Vector3(0, 0, -0.06))
	b.ell(Vector3(0, 0.001, 0.125), Vector3(0.012, 0.022, 0.05), Color(0.8, 0.8, 0.76), 0.7, Vector3.ZERO, 14, 10)
	for y: float in [-1.0, 1.0]:
		b.ell(Vector3(0, 0.024 * y, 0.185), Vector3(0.003, 0.014, 0.038), Color.WHITE, 1.0, Vector3(-42 * y, 0, 0), 12, 8)
	b.ell(Vector3(0, 0.05, 0.03), Vector3(0.0035, 0.016, 0.042), Color.WHITE, 1.0, Vector3(14, 0, 0), 12, 8)
	b.ell(Vector3(0, -0.044, 0.055), Vector3(0.003, 0.012, 0.022), Color.WHITE, 1.0, Vector3(-30, 0, 0), 12, 8)
	return b.commit()


static func _school(at: Array, gait: float = 0.35) -> void:
	for i: int in at.size():
		var o: Dictionary = {"phase": i * 1.9, "gait": gait, "coat": i, "s": 1.6 * (0.9 + 0.07 * (i % 3)), "tint": Color(1.35, 1.35, 1.35)}
		_animal("fish", at[i][0], Vector3(0, at[i][1], 0), o)
		o["mesh"] = _fish_joins()
		_animal("fish", at[i][0], Vector3(0, at[i][1], 0), o)


static func _bells(at: Array) -> void:
	for i: int in at.size():
		_animal("driftbell", at[i][0], Vector3(0, i * 77.0, 0), {"phase": 0.8 + i * 1.7, "gait": 0.5, "coat": i, "s": at[i][1]})


static func _spout(p: Vector3) -> void:
	for i: int in 9:
		_glow(p + Vector3(sin(i * 2.1) * 0.07 * i, i * 0.13, 0), 0.35 + i * 0.1, 0.22 - i * 0.017, Color(0.85, 0.92, 0.94), Color(0.6, 0.72, 0.76), 6)


static func _flakes(n: int) -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = 12
	for i: int in n:
		_glow(Vector3(rr.randf_range(-0.5, 0.5) * _w * 1.3, rr.randf_range(0.0, 1.1) * _w * 0.8, rr.randf_range(-0.6, 0.35) * _w), _w * rr.randf_range(0.01, 0.022), 0.8, Color(0.9, 0.95, 1.0), Color(0.8, 0.88, 1.0), 6)

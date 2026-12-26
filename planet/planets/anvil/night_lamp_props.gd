extends RefCounted
## What takes current in the night shift chapter (night_shift.gd): street lamps, lamp strings, lit
## windows, the pump and the dance hall's sign, and the materials that glow or are fired, glazed and
## tarred. Callers use night_props.gd, which hands these functions on.
##
## Models are drawn as you look at them (+X to the right, +Z towards you) and turned round once, in
## node() and part(): in the game -Z is the front of everything, of the named parts too.
## light_up(node, k) is the only way a lamp changes: k 0 dark, 1 full, between while it warms up.

const Yard := preload("res://planet/planets/anvil/rail_yard_props.gd")

const TURN := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1)), Vector3.ZERO)
const SEE_M: float = 300.0
const NEAR_M: float = 90.0        # small things: fuses, switches, handles
const STEPS: int = 32             # a lamp warms up over this many shared materials
const BULB := Color(1.0, 0.72, 0.4)
const LAMP_RANGE: float = 12.0
const LAMP_ENERGY: float = 4.5

## Fired, split, glazed and tarred things. Object space, so nothing needs UVs: dark and light are the two
## ends of the grain, grain its scale, cloudy how much of it shows, jitter how far whole pieces differ, edge how pale worn edges are.
const STUFF: Dictionary = {
	"slate": {"dark": "#24282c", "light": "#474f53", "grain": Vector3(1.6, 1.6, 1.6), "rough": 0.74, "jitter": 0.3, "edge": 0.05, "cloudy": 0.45},
	"slab": {"dark": "#262d2f", "light": "#3a4442", "grain": Vector3(0.4, 1.9, 0.4), "rough": 0.42, "jitter": 0.06, "edge": 0.22, "cloudy": 0.5},
	"copper": {"dark": "#7c4226", "light": "#b87448", "grain": Vector3(2.2, 2.2, 2.2), "rough": 0.38, "jitter": 0.12, "edge": 0.3, "metal": 0.6, "cloudy": 0.5},
	"brassrim": {"dark": "#6e5226", "light": "#b08a48", "grain": Vector3(1.8, 1.8, 1.8), "rough": 0.36, "jitter": 0.1, "edge": 0.25, "metal": 0.6, "cloudy": 0.4},
	"porcelain": {"dark": "#a89e8a", "light": "#d8d0bf", "grain": Vector3(1.4, 1.4, 1.4), "rough": 0.2, "jitter": 0.1, "edge": 0.0, "cloudy": 0.5},
	"glaze": {"dark": "#25110a", "light": "#4c2717", "grain": Vector3(1.4, 1.4, 1.4), "rough": 0.17, "jitter": 0.2, "edge": 0.1, "cloudy": 0.6},
	"ebonite": {"dark": "#14110f", "light": "#2b2522", "grain": Vector3(1.4, 1.4, 1.4), "rough": 0.3, "jitter": 0.05, "edge": 0.15, "cloudy": 0.5},
	"tar": {"dark": "#0f0c0a", "light": "#241e19", "grain": Vector3(2.4, 0.7, 2.4), "rough": 0.42, "jitter": 0.1, "edge": 0.05, "cloudy": 0.8},
	"pole": {"dark": "#1a1410", "light": "#3b2f25", "grain": Vector3(9.0, 0.3, 9.0), "rough": 0.8, "jitter": 0.12, "edge": 0.1, "cloudy": 0.75},
	"clay": {"dark": "#4b2a20", "light": "#7a4733", "grain": Vector3(1.5, 1.5, 1.5), "rough": 0.92, "jitter": 0.28, "edge": 0.0, "cloudy": 0.7},
	"lime": {"dark": "#7a7163", "light": "#a49b87", "grain": Vector3(0.7, 0.35, 0.7), "rough": 0.93, "jitter": 0.04, "edge": 0.05, "cloudy": 0.45},
	"dial": {"dark": "#bfb497", "light": "#d6ccb2", "grain": Vector3(1.0, 1.0, 1.0), "rough": 0.5, "jitter": 0.0, "edge": 0.0, "cloudy": 0.3},
}

const STUFF_CODE: String = "shader_type spatial;
uniform vec3 dark : source_color;
uniform vec3 light : source_color;
uniform vec3 grain = vec3(1.0);
uniform float rough = 0.7;
uniform float metal = 0.0;
uniform float jitter = 0.1;
uniform float edge = 0.1;
uniform float cloudy = 0.5;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 at;
varying vec3 way;
void vertex() {
	at = VERTEX;
	way = NORMAL;
}
void fragment() {
	vec3 w = pow(abs(normalize(way)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 p = at * grain + COLOR.b * vec3(7.1, 3.7, 5.3);
	float n = texture(cloud, p.zy).r * w.x + texture(cloud, p.xz).r * w.y + texture(cloud, p.xy).r * w.z;
	float fine = texture(cloud, (p.xy + p.zz) * 3.7).r;
	n = mix(0.5, mix(n, fine, 0.3), cloudy);
	vec3 c = mix(dark, light, smoothstep(0.1, 0.9, n));
	c *= 1.0 + (fract(COLOR.b * 13.7) - 0.5) * 2.0 * jitter;
	c = mix(c, light * 1.25, COLOR.r * edge);
	ALBEDO = c * mix(0.62, 1.0, COLOR.g);
	ROUGHNESS = clamp(rough + (0.5 - n) * 0.3, 0.08, 1.0);
	METALLIC = metal;
}"

## A bulb of milky glass: grey while dark, then brightest where one looks through its middle.
const BULB_CODE: String = "shader_type spatial;
uniform vec3 warm : source_color;
uniform float level = 0.0;
void fragment() {
	float mid = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(vec3(0.42, 0.4, 0.36), warm * 0.4, level);
	ROUGHNESS = 0.16;
	EMISSION = mix(warm, vec3(1.0, 0.84, 0.58), mid * mid * 0.6) * level * mix(0.75, 1.35, mid);
}"

## A window somebody lives behind. COLOR.b says who: how far the curtains are drawn and where the
## lamp hangs. Dark it is dusty glass; lit, the lamp hangs in the room, not in the pane.
const PANE_CODE: String = "shader_type spatial;
uniform vec3 warm : source_color;
uniform float level = 0.0;
varying float who;
void vertex() {
	who = COLOR.b;
}
void fragment() {
	vec2 p = vec2(UV.x, 1.0 - UV.y);
	float a = fract(who * 7.3);
	float b = fract(who * 17.9);
	float side = abs(p.x - 0.5) * 2.0;
	float drawn = mix(0.86, 0.45, a) + 0.05 * sin(p.y * 3.0 + who * 20.0);
	float cloth = smoothstep(drawn - 0.03, drawn + 0.03, side);
	float fold = 0.78 + 0.22 * sin(p.x * 64.0 + sin(p.y * 5.0) * 0.7);
	vec2 lamp = vec2(0.5 + (b - 0.5) * 0.3, 0.72);
	float room = 0.34 + 0.75 * exp(-3.2 * distance(p, lamp));
	float shine = mix(room, 0.4 * fold * (0.7 + 0.5 * room), cloth);
	vec3 tone = mix(warm, warm * vec3(1.0, 0.8, 0.62), cloth);
	vec3 dull = mix(vec3(0.03, 0.036, 0.04), vec3(0.17, 0.15, 0.125) * fold, cloth * 0.8);
	ALBEDO = mix(dull, tone * 0.12, level);
	ROUGHNESS = 0.14;
	SPECULAR = 0.6;
	EMISSION = tone * shine * level * 1.15;
}"

## The soft air round a lit bulb: each quad's four corners lie in its middle and are spread towards the
## camera here, COLOR.b of 2 m wide.
const HALO_CODE: String = "shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 warm : source_color;
uniform float level = 0.0;
void vertex() {
	vec4 mid = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	mid.xy += (UV - 0.5) * COLOR.b * 2.0;
	mid.z += 0.12;
	POSITION = PROJECTION_MATRIX * mid;
}
void fragment() {
	float d = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = warm * d * d * d * level * 0.55;
}"
const LIT: Array[String] = ["bulb", "pane", "halo"]

static var _mats: Dictionary = {}
static var _shaders: Dictionary = {}
static var _cloud: NoiseTexture2D
static var _who: int = 0


# --- Workshop --------------------------------------------------------------------------------

## Yard.node for this chapter: turns what was drawn to the viewer round to -Z.
static func node(b: KitMesh.Builder, root: Node3D, nm: String, look: String = "yard", see_m: float = SEE_M) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = turned(b).commit()
	mi.visibility_range_end = see_m
	var mesh: ArrayMesh = mi.mesh as ArrayMesh
	for s: int in mesh.get_surface_count():
		mi.set_surface_override_material(s, mat(mesh.surface_get_name(s), look))
	root.add_child(mi)
	return mi


static func turned(b: KitMesh.Builder) -> KitMesh.Builder:
	for key: String in b.surf:
		var s: Array = b.surf[key]
		var v: PackedVector3Array = s[0]
		var n: PackedVector3Array = s[1]
		s[0] = TURN * v
		s[1] = TURN * n
	return b


static func part(root: Node3D, nm: String, at: Vector3 = Vector3.ZERO) -> Node3D:
	return Yard.part(root, nm, TURN * at)


static func mat(key: String, look: String) -> Material:
	if STUFF.has(key):
		return _stuff(key)
	if key in LIT:
		return glow(key, 0.0)
	if key in ["wood", "beam"]:  # weathered boards and tarred beams, finer in the grain than the yard's
		if not _mats.has(key):
			var w: StandardMaterial3D = Yard._wood(Color(0.15, 0.122, 0.094), Color(0.3, 0.25, 0.195)) if key == "wood" else Yard._wood(Color(0.075, 0.06, 0.048), Color(0.165, 0.132, 0.105))
			w.uv1_scale = Vector3(8.0, 0.3, 1.0)
			_mats[key] = w
		return _mats[key]
	if key == "cable":
		if not _mats.has(key):
			var m := StandardMaterial3D.new()
			m.albedo_color = Color(0.035, 0.033, 0.032)
			m.roughness = 0.5
			m.metallic_specular = 0.4
			_mats[key] = m
		return _mats[key]
	return Yard.mat(key, look)


static func _shader(id: String, code: String) -> Shader:
	if not _shaders.has(id):
		var s := Shader.new()
		s.code = code
		_shaders[id] = s
	return _shaders[id]


static func _stuff(key: String) -> ShaderMaterial:
	if _mats.has(key):
		return _mats[key]
	if _cloud == null:
		_cloud = Yard._noise(0.02, Color.BLACK, Color.WHITE)
	var d: Dictionary = STUFF[key]
	var m := ShaderMaterial.new()
	m.shader = _shader("stuff", STUFF_CODE)
	m.set_shader_parameter("cloud", _cloud)
	for k: String in d:
		m.set_shader_parameter(k, Color.html(str(d[k])) if d[k] is String else d[k])
	_mats[key] = m
	return m


## The glowing materials are shared by all lamps of the same brightness.
static func glow(key: String, k: float) -> ShaderMaterial:
	var step: int = clampi(roundi(k * STEPS), 0, STEPS)
	var id: String = "%s:%d" % [key, step]
	if not _mats.has(id):
		var m := ShaderMaterial.new()
		m.shader = _shader(key, {"bulb": BULB_CODE, "pane": PANE_CODE, "halo": HALO_CODE}[key])
		m.set_shader_parameter("warm", BULB)
		m.set_shader_parameter("level", float(step) / STEPS)
		_mats[id] = m
	return _mats[id]


## A lamp's light, dark until light_up().
static func light(root: Node3D, at: Vector3, range_m: float, energy: float) -> OmniLight3D:
	var o: OmniLight3D = Yard.light(root, TURN * at, range_m, 0.0)
	o.light_color = BULB
	o.omni_attenuation = 1.2
	o.visible = false
	o.set_meta("full", energy)
	return o


## Every lit thing of the chapter: k 0 dark, 1 full. A thing with a "Lamp" of its own (the substation,
## the pump) lights only that, not what was hung into it.
static func light_up(thing: Node3D, k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	if thing.has_node("On") and thing.has_node("Off"):
		(thing.get_node("On") as Node3D).visible = k > 0.0
		(thing.get_node("Off") as Node3D).visible = k <= 0.0
	var from: Node3D = thing.get_node("Lamp") if thing.has_node("Lamp") else thing
	var all: Array[Node] = from.find_children("*", "VisualInstance3D", true, false)
	all.append(from)
	for n: Node in all:
		if n.has_meta("full"):
			var o: Light3D = n as Light3D
			o.light_energy = float(n.get_meta("full")) * k
			o.visible = k > 0.0
		elif n is MeshInstance3D:
			var mi: MeshInstance3D = n as MeshInstance3D
			for s: int in mi.mesh.get_surface_count():
				var key: String = (mi.mesh as ArrayMesh).surface_get_name(s)
				if key in LIT:
					mi.set_surface_override_material(s, glow(key, k))


static func halo(b: KitMesh.Builder, at: Vector3, wide: float) -> void:
	var idx := PackedInt32Array([0, 1, 2, 0, 2, 3])
	b.add("halo", [PackedVector3Array([at, at, at, at]), PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]), PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]),
		PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), idx], Transform3D.IDENTITY, wide * 0.5, 0.0)


## A bulb hanging from at, r its radius.
static func bulb(b: KitMesh.Builder, at: Vector3, r: float, sides: int = 10) -> void:
	b.add("bulb", KitMesh.lathe(PackedVector3Array([Vector3(0, -r * 2.5, 0), Vector3(r * 0.62, -r * 2.25, 0), Vector3(r, -r * 1.5, 0), Vector3(r * 0.8, -r * 0.8, 0), Vector3(r * 0.42, -r * 0.2, 0), Vector3(r * 0.4, 0, 0)]), sides), Yard.x(at))
	halo(b, at - Vector3(0, r * 1.5, 0), r * 9.0)


## An enamelled tin shade over t, r wide at its rim: painted outside, white within, a bulb in it.
static func shade(b: KitMesh.Builder, t: Transform3D, r: float, key: String = "paint:green", sides: int = 18) -> void:
	b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(r, 0, 1), Vector3(r * 0.97, r * 0.07, 1), Vector3(r * 0.72, r * 0.26, 0), Vector3(r * 0.3, r * 0.42, 0), Vector3(r * 0.24, r * 0.72, 0), Vector3(r * 0.14, r * 0.8, 1), Vector3(0, r * 0.8, 0)]), sides), t)
	b.add("porcelain", KitMesh.lathe(PackedVector3Array([Vector3(0, r * 0.36, 0), Vector3(r * 0.3, r * 0.36, 0), Vector3(r * 0.7, r * 0.22, 0), Vector3(r * 0.98, 0.0, 0)]), sides), t)
	bulb(b, t * Vector3(0, r * 0.3, 0), r * 0.21)


# --- The streets -----------------------------------------------------------------------------

## A cast iron post, 5 m tall, its swan neck and shade reach 0.85 m to the front.
static func street_lamp() -> Node3D:
	var root := Node3D.new()
	root.name = "StreetLamp"
	var b: KitMesh.Builder = Yard.builder(410)
	b.add("concrete", KitMesh.lathe(PackedVector3Array([Vector3(0.3, -0.25, 0), Vector3(0.29, 0.07, 1), Vector3(0.24, 0.09, 1), Vector3(0, 0.09, 0)]), 10))
	b.add("paint:black", KitMesh.lathe(PackedVector3Array([Vector3(0.19, 0.08, 1), Vector3(0.19, 0.16, 1), Vector3(0.135, 0.24, 0), Vector3(0.125, 0.82, 0), Vector3(0.15, 0.86, 1), Vector3(0.15, 0.92, 1), Vector3(0.085, 1.02, 0), Vector3(0.07, 1.12, 0)]), 12))
	b.add("paint:green_old", KitMesh.lathe(PackedVector3Array([Vector3(0.068, 1.08, 0), Vector3(0.055, 3.0, 0), Vector3(0.075, 3.02, 1), Vector3(0.075, 3.09, 1), Vector3(0.05, 3.12, 0), Vector3(0.042, 4.3, 0), Vector3(0.062, 4.32, 1), Vector3(0.062, 4.38, 1), Vector3(0.0, 4.4, 0)]), 10))
	b.tube("paint:green_old", PackedVector3Array([Vector3(0, 4.35, 0), Vector3(0, 4.72, 0.02), Vector3(0, 4.96, 0.2), Vector3(0, 5.02, 0.46), Vector3(0, 4.94, 0.72), Vector3(0, 4.76, 0.85), Vector3(0, 4.66, 0.86)]), 0.026, 8, 0.12)
	# A scroll of flat iron under the neck, the bar for the lamplighter's ladder
	b.tube("paint:black", PackedVector3Array([Vector3(0, 4.05, 0.04), Vector3(0, 4.3, 0.16), Vector3(0, 4.62, 0.2), Vector3(0, 4.86, 0.36), Vector3(0, 4.97, 0.54)]), 0.012, 5, 0.1)
	Yard.bar(b, "paint:black", Vector3(-0.3, 3.88, 0), Vector3(0.3, 3.88, 0), 0.014, 6)
	for s: float in [-1.0, 1.0]:
		b.add("paint:black", KitMesh.pebble(1), Transform3D(Basis().scaled(Vector3.ONE * 0.028), Vector3(s * 0.3, 3.88, 0)))
	shade(b, Yard.x(Vector3(0, 4.4, 0.86)), 0.34)
	# The little door in the foot, and the post's number plate
	Yard.box(b, "paint:green", Vector3(0.11, 0.36, 0.02), Yard.x(Vector3(0, 0.53, 0.128)), 0.006)
	b.add("steel", KitMesh.bolt(0.012, 0.012), Yard.x(Vector3(0.0, 0.64, 0.138), Vector3(90, 0, 0)))
	Yard.box(b, "paint:enamel", Vector3(0.13, 0.17, 0.008), Yard.x(Vector3(0, 1.9, 0.068)), 0.0)
	Yard.brush(b, "paint:ink", Yard.x(Vector3(0, 1.9, 0.072)), PackedVector2Array([Vector2(-0.02, 0.05), Vector2(0.012, 0.05), Vector2(-0.01, 0.0), Vector2(0.015, -0.03), Vector2(-0.02, -0.05)]), 0.016)
	node(b, root, "Post")
	# The shade throws it down: a pool on the ground, the wall behind lit up to the lamp's height
	var o := SpotLight3D.new()
	o.position = TURN * Vector3(0, 4.42, 0.88)
	o.rotation.x = -PI * 0.5 + 0.1
	o.spot_range = LAMP_RANGE
	o.spot_angle = 72.0
	o.spot_attenuation = 0.8
	o.spot_angle_attenuation = 0.7
	o.light_color = BULB
	o.light_energy = 0.0
	o.visible = false
	o.distance_fade_enabled = true
	o.distance_fade_begin = 90.0
	o.distance_fade_length = 30.0
	o.set_meta("full", LAMP_ENERGY)
	root.add_child(o)
	return root


## `n` lamps on a sagging wire along X, the origin in the middle between its two ends, at their height.
static func lamp_string(length: float, n: int) -> Node3D:
	var root := Node3D.new()
	root.name = "LampString"
	var b: KitMesh.Builder = Yard.builder(420 + n)
	var sag: float = length * 0.07
	var hang := func(u: float) -> Vector3: return Vector3((u - 0.5) * length, -sag * (1.0 - pow(u * 2.0 - 1.0, 2.0)), 0)
	var wire := PackedVector3Array()
	for k: int in 17:
		wire.append(hang.call(k / 16.0))
	b.tube("rubber", wire, 0.011, 4)
	for s: float in [0.0, 1.0]:
		var e: Vector3 = hang.call(s)
		b.add("porcelain", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.05, 0), Vector3(0.03, -0.04, 0), Vector3(0.022, 0, 0), Vector3(0.03, 0.04, 0), Vector3(0, 0.05, 0)]), 8), Yard.x(e, Vector3(0, 0, 90)))
	for k: int in n:
		var at: Vector3 = hang.call((k + 0.5) / n)
		Yard.bar(b, "rubber", at + Vector3(0, 0.012, 0), at + Vector3(0, -0.1, 0), 0.016, 6)
		b.add("tinware", KitMesh.lathe(PackedVector3Array([Vector3(0.1, -0.13, 1), Vector3(0.075, -0.1, 0), Vector3(0.025, -0.07, 0), Vector3(0, -0.06, 0)]), 10), Yard.x(at))
		bulb(b, at + Vector3(0, -0.1, 0), 0.042, 8)
	node(b, root, "Wire", "yard", 180.0)
	light(root, Vector3(0, -sag - 0.5, 0), maxf(length * 0.75, 7.0), 1.7)
	return root


## A window, w by h metres, its middle at the origin on the wall's face: hang it over an old one.
## No light of its own (a street has dozens); the pane glows.
static func window_glow(w: float, h: float) -> Node3D:
	var root := Node3D.new()
	root.name = "Window"
	_who += 1
	var b: KitMesh.Builder = Yard.builder(430 + _who % 8)
	b.add("pane", KitMesh.quad(Vector2(w - 0.08, h - 0.08)), Yard.x(Vector3(0, 0, 0.02)), fposmod(_who * 0.381966, 1.0), 0.0)
	for s: float in [-1.0, 1.0]:
		Yard.plank(b, Vector3(0.085, h, 0.08), Yard.x(Vector3(s * (w * 0.5 - 0.04), 0, 0.03)), "wood", 0.008)
		Yard.plank(b, Vector3(w, 0.085, 0.08), Yard.x(Vector3(0, s * (h * 0.5 - 0.04), 0.03)), "wood", 0.008)
	Yard.plank(b, Vector3(0.05, h - 0.1, 0.05), Yard.x(Vector3(0, 0, 0.04)), "wood", 0.0)
	Yard.plank(b, Vector3(w - 0.1, 0.045, 0.05), Yard.x(Vector3(0, h * 0.14, 0.04)), "wood", 0.0)
	Yard.box(b, "concrete", Vector3(w + 0.16, 0.07, 0.2), Yard.x(Vector3(0, -h * 0.5 - 0.03, 0.06)), 0.012)
	node(b, root, "Frame")
	return root


# --- The pump --------------------------------------------------------------------------------

## An electric motor behind, a belt to the pump's flywheel, a spout over a trough in front. "Wheel" turns
## about X (run_pump), "Stream" is the water, "Lamp" what light_up() lights.
static func pump() -> Node3D:
	var root := Node3D.new()
	root.name = "Pump"
	var b: KitMesh.Builder = Yard.builder(440)
	Yard.box(b, "concrete", Vector3(1.5, 0.5, 2.0), Yard.x(Vector3(0, -0.07, -0.35)), 0.03)
	# Pump: a cast column with a bonnet, the crank's bearings on it
	b.add("paint:green", KitMesh.lathe(PackedVector3Array([Vector3(0.25, 0.18, 1), Vector3(0.25, 0.23, 1), Vector3(0.15, 0.28, 0), Vector3(0.14, 0.72, 0), Vector3(0.2, 0.76, 1), Vector3(0.2, 0.83, 1), Vector3(0.17, 0.86, 0), Vector3(0.16, 1.2, 0), Vector3(0.12, 1.32, 0), Vector3(0.05, 1.38, 1), Vector3(0.05, 1.46, 1), Vector3(0, 1.47, 0)]), 16), Yard.x(Vector3(0.28, 0, 0)))
	for k: int in 6:
		var a: float = TAU * k / 6.0
		b.add("steel", KitMesh.bolt(0.018, 0.02), Yard.x(Vector3(0.28 + cos(a) * 0.215, 0.23, sin(a) * 0.215)))
	Yard.bar(b, "steel", Vector3(-0.34, 0.98, 0), Vector3(0.2, 0.98, 0), 0.028, 8)
	for q: float in [-0.42, 0.42]:
		Yard.bar(b, "paint:iron", Vector3(-0.32, 0.18, q), Vector3(-0.32, 0.98, 0), 0.03, 6)
	Yard.box(b, "paint:iron", Vector3(0.09, 0.14, 0.16), Yard.x(Vector3(-0.32, 0.98, 0)), 0.02)
	# Spout with its tap, bent over the trough
	b.tube("paint:green", PackedVector3Array([Vector3(0.28, 1.0, 0.1), Vector3(0.28, 1.02, 0.52), Vector3(0.28, 0.86, 0.68), Vector3(0.28, 0.76, 0.69)]), 0.05, 10, 0.16)
	b.add("brassrim", AnvilHubs.ring(0.045, 0.066, 0.0, 0.05, 12), Yard.x(Vector3(0.28, 0.73, 0.69)))
	b.add("brassrim", AnvilHubs.ring(0.05, 0.075, -0.03, 0.03, 12), Yard.x(Vector3(0.28, 1.01, 0.3), Vector3(90, 0, 0)))
	# Motor
	var m: Transform3D = Yard.x(Vector3(0.12, 0.45, -0.92), Vector3(0, 0, 90))
	b.add("paint:blue", KitMesh.lathe(PackedVector3Array([Vector3(0.0, -0.3, 0), Vector3(0.14, -0.29, 0), Vector3(0.21, -0.24, 1), Vector3(0.21, 0.24, 1), Vector3(0.14, 0.29, 0), Vector3(0.0, 0.3, 0)]), 16), m)
	for k: int in 9:
		var a: float = TAU * k / 12.0 - 0.3
		Yard.box(b, "paint:blue", Vector3(0.05, 0.4, 0.018), m * Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * 0.22, 0, -sin(a) * 0.22)), 0.0)
	for s: float in [-1.0, 1.0]:
		Yard.box(b, "paint:black", Vector3(0.09, 0.1, 0.46), Yard.x(Vector3(0.12 + s * 0.17, 0.22, -0.92)), 0.015)
	Yard.box(b, "paint:black", Vector3(0.16, 0.12, 0.14), Yard.x(Vector3(0.18, 0.69, -0.92)), 0.018)
	b.tube("rubber", PackedVector3Array([Vector3(0.18, 0.7, -0.98), Vector3(0.18, 0.72, -1.14), Vector3(0.24, 0.3, -1.22), Vector3(0.3, 0.1, -1.4), Vector3(0.3, -0.1, -1.5)]), 0.02, 6, 0.08)
	Yard.bar(b, "steel", Vector3(-0.3, 0.45, -0.92), Vector3(-0.1, 0.45, -0.92), 0.02, 8)
	b.add("dark_steel", KitMesh.bevel_cylinder(0.11, 0.12, 0.012, 14), Yard.x(Vector3(-0.1, 0.45, -0.92), Vector3(0, 0, 90)))
	_belt(b, -0.16, Vector2(-0.92, 0.45), 0.114, Vector2(0, 0.98), 0.404)
	# Trough of old planks in iron hoops
	for z: float in [0.5, 1.06]:
		for k: int in 2:
			Yard.plank(b, Vector3(1.16, 0.19, 0.04), Yard.x(Vector3(0.1, 0.14 + k * 0.195, z)), "wood")
	for s: float in [-1.0, 1.0]:
		Yard.plank(b, Vector3(0.04, 0.39, 0.54), Yard.x(Vector3(0.1 + s * 0.54, 0.237, 0.78)), "wood")
		for z: float in [0.474, 1.086]:
			Yard.box(b, "rusty", Vector3(0.05, 0.42, 0.012), Yard.x(Vector3(0.1 + s * 0.4, 0.24, z)), 0.0)
	Yard.plank(b, Vector3(1.1, 0.04, 0.54), Yard.x(Vector3(0.1, 0.07, 0.78)), "beam", 0.0)
	b.add("water", KitMesh.quad(Vector2(1.06, 0.54)), Yard.x(Vector3(0.1, 0.33, 0.78), Vector3(-90, 0, 0)))
	# The lamp's post
	Yard.plank(b, Vector3(0.09, 2.5, 0.09), Yard.x(Vector3(0.62, 1.1, -0.55)), "beam", 0.01)
	b.tube("paint:black", PackedVector3Array([Vector3(0.62, 2.2, -0.5), Vector3(0.62, 2.42, -0.3), Vector3(0.6, 2.46, 0.0), Vector3(0.6, 2.36, 0.1)]), 0.014, 6, 0.1)
	b.tube("rubber", PackedVector3Array([Vector3(0.68, 2.2, -0.5), Vector3(0.68, 0.7, -0.5), Vector3(0.3, 0.72, -0.86)]), 0.012, 5, 0.1)
	node(b, root, "Body")
	var lamp: Node3D = part(root, "Lamp", Vector3(0.6, 2.2, 0.1))
	var l: KitMesh.Builder = Yard.builder(441)
	shade(l, Transform3D.IDENTITY, 0.2, "paint:green", 14)
	node(l, lamp, "Shade")
	light(lamp, Vector3(0, -0.3, 0.1), 7.0, 1.8)
	var w: KitMesh.Builder = Yard.builder(442)
	var on_side := Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO)
	w.add("paint:oxide", AnvilHubs.ring(0.345, 0.4, -0.06, 0.06, 28), on_side)
	w.add("paint:oxide", AnvilHubs.ring(0.026, 0.075, -0.07, 0.07, 12), on_side)
	for k: int in 6:
		var a: float = TAU * k / 6.0
		Yard.bar(w, "paint:oxide", Vector3(0, cos(a) * 0.06, sin(a) * 0.06), Vector3(0, cos(a) * 0.36, sin(a) * 0.36), 0.02, 6)
	Yard.bar(w, "steel", Vector3(-0.05, 0.22, 0), Vector3(-0.14, 0.22, 0), 0.018, 7)
	node(w, part(root, "Wheel", Vector3(-0.16, 0.98, 0)), "Rim")
	var s: KitMesh.Builder = Yard.builder(443)
	s.add("falls", KitMesh.lathe(PackedVector3Array([Vector3(0.036, 0.33, 0), Vector3(0.028, 0.5, 0), Vector3(0.032, 0.62, 0), Vector3(0.042, 0.74, 0)]), 9), Yard.x(Vector3(0.28, 0, 0.69)))
	s.add("falls", AnvilOutskirts._ring(0.09, 0.012, 14), Yard.x(Vector3(0.28, 0.332, 0.69)))
	node(s, root, "Stream", "yard", NEAR_M).visible = false
	return root


## The pump at work: its wheel turned by `rad` in all, water while `flows`.
static func run_pump(pump_: Node3D, rad: float, flows: bool) -> void:
	(pump_.get_node("Wheel") as Node3D).rotation.x = fposmod(rad, TAU)
	(pump_.get_node("Stream") as Node3D).visible = flows


## A flat belt round two wheels in the plane x = px; centres as (z, y).
static func _belt(b: KitMesh.Builder, px: float, c0: Vector2, r0: float, c1: Vector2, r1: float) -> void:
	var d: Vector2 = c1 - c0
	var a: float = d.angle()
	var o: float = acos((r0 - r1) / d.length())
	var line := PackedVector2Array()
	for k: int in 9:
		var t: float = lerpf(a + o, a - o + TAU, k / 8.0)
		line.append(c0 + Vector2(cos(t), sin(t)) * r0)
	for k: int in 13:
		var t: float = lerpf(a - o, a + o, k / 12.0)
		line.append(c1 + Vector2(cos(t), sin(t)) * r1)
	line.append(line[0])
	var rows: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
	for p: Vector2 in line:
		rows[0].append(Vector3(px - 0.04, p.y, p.x))
		rows[1].append(Vector3(px + 0.04, p.y, p.x))
	b.add("leather", Yard.sheet(rows, 0.008, Vector3(px, (c0.y + c1.y) * 0.5, (c0.x + c1.x) * 0.5)))


# --- The dance hall --------------------------------------------------------------------------

## The painted board over the dance hall's door, 3.6 by 1.9 m, its middle at the origin on the wall's
## face. The lamps round its rim are in "On" and "Off"; light_up() shows one of them.
static func dance_hall_sign() -> Node3D:
	var root := Node3D.new()
	root.name = "DanceHallSign"
	var b: KitMesh.Builder = Yard.builder(450)
	b.add("paint:black", AnvilHubs.prism(_arch(1.8, 1.0), 0.06), Yard.x(Vector3(0, -0.95, 0.06)))
	b.add("paint:oxide", AnvilHubs.prism(_arch(1.72, 0.96), 0.03), Yard.x(Vector3(0, -0.91, 0.1)))
	for s: float in [-1.0, 1.0]:
		Yard.box(b, "dark_steel", Vector3(0.06, 1.0, 0.09), Yard.x(Vector3(s * 1.1, -0.3, 0.0)), 0.01)
	node(b, root, "Board")
	var d: KitMesh.Builder = Yard.builder(451)
	var f: Transform3D = Yard.x(Vector3(0, 0, 0.117))
	var line: PackedVector2Array = _arch(1.5, 0.86)
	for k: int in line.size():
		line[k].y -= 0.8
	line.append(line[0])
	Yard.brush(d, "paint:cream", f, line, 0.035)
	_dancers(d, f * Yard.x(Vector3(0, -0.72, 0)))
	for s: float in [-1.0, 1.0]:
		note(d, "paint:cream", f * Yard.x(Vector3(s * 0.98, -0.28 + 0.14 * s, 0), Vector3(0, 0, -8.0 * s)), 0.55, s > 0.0)
	node(d, root, "Picture", "drawn")
	var spots := PackedVector2Array(_arch(1.62, 0.92, 24))
	for lit: bool in [true, false]:
		var l: KitMesh.Builder = Yard.builder(452)
		for q: Vector2 in spots:
			var t: Transform3D = Yard.x(Vector3(q.x, q.y - 0.86, 0.115), Vector3(-90, 0, 0))
			l.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.045, 0, 1), Vector3(0.04, -0.025, 1), Vector3(0.0, -0.03, 0)]), 8), t)
			l.add("bulb", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.115, 0), Vector3(0.03, -0.1, 0), Vector3(0.046, -0.07, 0), Vector3(0.022, -0.025, 0)]), 8), t)
			halo(l, t * Vector3(0, -0.08, 0), 0.42)
		node(l, part(root, "On" if lit else "Off"), "Bulbs")
	light(root.get_node("On") as Node3D, Vector3(0, 0.0, 1.1), 9.0, 2.0)
	light_up(root, 0.0)
	return root


## Half width w, straight sides h high, a flat arch on top; from the lower left, the right way round.
static func _arch(w: float, h: float, around: int = 0) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(-w, 0), Vector2(w, 0), Vector2(w, h)])
	for k: int in range(1, 12):
		var u: float = 1.0 - k / 6.0
		out.append(Vector2(u * w, h + 0.9 * h * (1.0 - pow(absf(u), 2.4))))
	out.append(Vector2(-w, h))
	if around == 0:
		return out
	var ring := PackedVector2Array(out)
	ring.append(out[0])
	var total: float = 0.0
	for k: int in ring.size() - 1:
		total += ring[k].distance_to(ring[k + 1])
	var spots := PackedVector2Array()
	for q: int in around:
		var want: float = total * q / around
		for k: int in ring.size() - 1:
			var l: float = ring[k].distance_to(ring[k + 1])
			if want <= l:
				spots.append(ring[k].lerp(ring[k + 1], want / l))
				break
			want -= l
	return spots


## Two at a waltz, as a sign painter does them: a few flat shapes, feet at the origin, 1.3 m tall.
static func _dancers(b: KitMesh.Builder, t: Transform3D) -> void:
	var up: Transform3D = t * Yard.x(Vector3(0, 0, 0.003))
	# He: long coat, one arm out
	Yard.shape(b, "paint:ink", t, PackedVector2Array([Vector2(-0.12, 0.62), Vector2(0.0, 0.6), Vector2(-0.06, 0.3), Vector2(-0.16, 0.0), Vector2(-0.24, 0.0), Vector2(-0.18, 0.3)]))
	Yard.shape(b, "paint:ink", t, PackedVector2Array([Vector2(-0.14, 0.62), Vector2(-0.17, 0.3), Vector2(-0.36, 0.03), Vector2(-0.44, 0.05), Vector2(-0.3, 0.34), Vector2(-0.25, 0.62)]))
	Yard.shape(b, "paint:ink", t, PackedVector2Array([Vector2(-0.12, 0.76), Vector2(-0.02, 1.04), Vector2(-0.08, 1.1), Vector2(-0.2, 1.08), Vector2(-0.26, 0.9), Vector2(-0.28, 0.56), Vector2(0.0, 0.56)]))
	Yard.shape(b, "paint:cream", t, Yard.oval(Vector2(-0.07, 1.22), Vector2(0.075, 0.09), 0, 360, 12))
	Yard.shape(b, "paint:ink", up, Yard.oval(Vector2(-0.085, 1.25), Vector2(0.085, 0.075), 20, 210, 9))
	Yard.brush(b, "paint:ink", up, PackedVector2Array([Vector2(-0.12, 1.03), Vector2(0.12, 0.98), Vector2(0.38, 1.12)]), 0.06)
	# She: a wide skirt swung out behind her
	Yard.shape(b, "paint:ochre", up, PackedVector2Array([Vector2(0.14, 0.74), Vector2(0.22, 0.74), Vector2(0.34, 0.5), Vector2(0.6, 0.22), Vector2(0.56, 0.12), Vector2(0.36, 0.1), Vector2(0.14, 0.14), Vector2(0.03, 0.12), Vector2(0.06, 0.42)]))
	Yard.shape(b, "paint:ochre", up, PackedVector2Array([Vector2(0.12, 0.72), Vector2(0.23, 0.72), Vector2(0.25, 0.96), Vector2(0.17, 1.02), Vector2(0.08, 0.96)]))
	Yard.shape(b, "paint:cream", up, Yard.oval(Vector2(0.13, 1.13), Vector2(0.068, 0.082), 0, 360, 12))
	Yard.shape(b, "paint:clayred", up * Yard.x(Vector3(0, 0, 0.002)), Yard.oval(Vector2(0.16, 1.15), Vector2(0.085, 0.08), -80, 130, 9))
	Yard.brush(b, "paint:cream", up * Yard.x(Vector3(0, 0, 0.002)), PackedVector2Array([Vector2(0.2, 0.96), Vector2(0.3, 1.02), Vector2(0.4, 1.13)]), 0.04)
	Yard.brush(b, "paint:cream", up * Yard.x(Vector3(0, 0, 0.002)), PackedVector2Array([Vector2(0.12, 0.93), Vector2(-0.04, 0.9), Vector2(-0.16, 0.98)]), 0.038)
	for p: Vector2 in [Vector2(0.16, 0.06), Vector2(0.3, 0.05)]:
		Yard.brush(b, "paint:cream", t, PackedVector2Array([p + Vector2(0, 0.08), p, p + Vector2(-0.06, -0.03)]), 0.035)


## A note, h tall; two joined by a beam when `pair`.
static func note(b: KitMesh.Builder, key: String, t: Transform3D, h: float, pair: bool) -> void:
	var gap: float = h * 0.42
	for k: int in (2 if pair else 1):
		var o := Vector2((k - 0.5) * gap if pair else 0.0, k * h * 0.06)
		Yard.shape(b, key, t * Yard.x(Vector3(o.x, o.y - h * 0.38, 0), Vector3(0, 0, 22)), Yard.oval(Vector2.ZERO, Vector2(h * 0.17, h * 0.12), 0, 360, 12))
		Yard.brush(b, key, t, PackedVector2Array([o + Vector2(h * 0.14, -h * 0.35), o + Vector2(h * 0.145, h * 0.05), o + Vector2(h * 0.14, h * 0.46)]), h * 0.055)
	if pair:
		Yard.brush(b, key, t, PackedVector2Array([Vector2(-0.5 * gap + h * 0.14, h * 0.43), Vector2(0.5 * gap + h * 0.14, h * 0.49)]), h * 0.13)
	else:
		Yard.brush(b, key, t, PackedVector2Array([Vector2(h * 0.14, h * 0.44), Vector2(h * 0.3, h * 0.3), Vector2(h * 0.32, h * 0.12)]), h * 0.09)

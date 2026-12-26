extends WakeAct
## The landmark draws its first water: the pipe gurgles, spits rust, something that has sat in there
## for three hundred years looks out of the spout and flies, and then clear water comes: first over
## the ground, then turned into the trough where the landmark has one. The wet dries by itself.
## The spout and what came out of it stay.
##   "first"   what comes out: boot, duck, sock, bottle
##   "spout"   "neck" (a goose neck that turns on its pipe) or "arm" (a filler arm high on a tank);
##             by itself: arm on a water tower, neck elsewhere
##   "at"      [x, y, z] of the neck's or the arm's joint in the landmark's frame (metres, +z its
##             front, where the console is); "turn": degrees from its front the water goes, + to the right
##   "far"     metres from the joint to where the first water lands (neck: about 3, arm: about 4.5)
##   "bore"    the water's thickness (its radius, m); "main", "accent": paints
##   "dry_s"   how long the wet takes to dry

const STAYS: bool = true
const LONG_S: float = 7.6
const Kit := preload("res://planet/sites/wake/act_kit.gd")
const WATER := preload("res://planet/sites/wake/act_spray_water.gdshader")
const DROPS := preload("res://planet/sites/wake/act_spray_drops.gdshader")
const WET := preload("res://planet/sites/wake/act_spray_wet.gdshader")
const BOW := preload("res://planet/sites/wake/act_spray_bow.gdshader")

const G: float = 9.8
const STEPS: int = 200        # moments of the spout's past kept, over SPAN
const SPAN: float = 9.0
const SPIT: Array[float] = [1.05, 1.5]
const LOOK_AT: float = 1.95   # it looks out of the spout
const POP_AT: float = 2.5
const CLEAR_AT: float = 2.65
const TURN_S: float = 0.9
const NECK_UP: float = 3.05   # the neck's mouth above the landmark's ground
const NECK_OUT: float = 0.98
const ARM: float = 2.3
const FIRST: Dictionary = {   # model, its part, size, how it lies (degrees), its sound
	"boot": ["rubber_boots", "rubber_boots_dirty_l", 1.7, Vector3(0, 25, 0), "thud"],
	"duck": ["rubber_duck_toy", "rubber_duck_toy", 1.7, Vector3(0, 40, 0), "rubber_duck"],
	"bottle": ["wine_bottles_01", "wine_bottles_01_burgundy", 1.8, Vector3(90, 60, 0), "clink"],
	"sock": ["", "", 1.35, Vector3(90, 30, 0), ""],
}

var _f := Node3D.new()        # the landmark's frame; everything stands in it
var _node: HubLandmarkNode
var _kind: String = ""
var _arm: bool = false
var _joint := Vector3.ZERO
var _turn_at: float = 4.3     # it goes from the ground to the trough
var _stop_at: float = 6.35
var _turn: float = 0.0        # radians from +z to where the first water goes
var _to: float = 0.0          # and to the trough
var _trough: Dictionary = {}  # {at, r or size}: {} without one
var _far: float = 3.0
var _ground: float = 0.0
var _bore: float = 0.1
var _head: Node3D             # what turns
var _iron: Array[GeometryInstance3D] = []
var _mats: Array[ShaderMaterial] = []
var _wet: ShaderMaterial
var _pool: ShaderMaterial
var _bow: ShaderMaterial
var _wets: Array[Node3D] = []
var _thing: Node3D
var _path: Array[Transform3D] = []   # the thing's flight, 60 a second
var _said: Dictionary = {}
var _made: int = 0
var _got: float = 0.0         # seconds of water the ground and the trough have had
var _prop_read := preload("res://planet/sites/site_model_read.gd").new()


func begin() -> void:
	_set_up()
	for g: GeometryInstance3D in _iron:
		g.transparency = 1.0
	var model := str(_first()[0])
	if model != "":
		_prop_read.start(AssetLib.MODEL_DIR % [model, model])
	_pose(0.0)
	Kit.say(self, ["wake_gurgle", "ochre_pump"], _at(_joint), 0.82, -4.0)


func _exit_tree() -> void:
	_prop_read.discard(get_tree())


func seconds() -> float:
	return float(opt("seconds", LONG_S + (0.6 if _arm else 0.0)))


func rest() -> void:
	_set_up()
	_pose(SPAN)
	_make_thing()
	_thing.transform = _path[-1]


func _at(p: Vector3) -> Vector3:
	return _f.global_transform * p


func _first() -> Array:
	return FIRST.get(str(opt("first", "boot")), FIRST["boot"])


# --- Where things are ------------------------------------------------------------------------------

func _set_up() -> void:
	add_child(_f)
	_node = Kit.node_of(self)
	_kind = Kit.kind_of(self, _node)
	_f.global_transform = Kit.frame(self, _node)
	_arm = str(opt("spout", "arm" if _kind == "water_tower" else "neck")) == "arm"
	var out: float = (foot - _f.global_position).slide(up).length()  # the console from the axis
	var c: Dictionary = HubLandmarks.kind_cfg(_kind, purpose.planet if purpose else "")
	var turn: float = 45.0
	if _arm:
		_joint = Vector3(0, tall() * 0.45, maxf(out - 2.1, 1.2))
		turn = -42.0
		if _node and _kind == "water_tower":
			_joint = Vector3(0, float(c.get("height", 11.0)) - 1.7, 2.75)
			_trough = {"at": Vector3(0, 0.585, 2.7), "size": Vector2(1.3, 1.15)}
	elif _node and _kind == "windpump":  # on the high elbow of its pipe (HubLandmarks._windpump)
		var tank := Vector3(4.5, 0, 1.2)
		_joint = tank.normalized() * 2.3 + Vector3(0, 1.6, 0)
		turn = 16.0
		_trough = {"at": tank + Vector3(0, 1.17, 0), "r": 1.5}
	else:
		_joint = Vector3(3.0, 0.0, maxf(out - 1.4, 1.5))
	if _arm:  # its water is a second on the way down
		_turn_at = 3.8
		_stop_at = 6.6
	var at: Variant = opt("at", null)
	if at is Array and (at as Array).size() == 3:
		_joint = Vector3(float(at[0]), float(at[1]), float(at[2]))
		_trough = {}
	_turn = deg_to_rad(float(opt("turn", turn)))
	_to = _turn
	if not _trough.is_empty() and not _arm:
		var d: Vector3 = (_trough["at"] as Vector3) - _joint
		_to = atan2(d.x, d.z)
	elif not _trough.is_empty():
		_to = 0.0
	_far = float(opt("far", 4.6 if _arm else 3.1))
	_bore = float(opt("bore", 0.2 if _arm else 0.115))
	var lands: Vector3 = _joint + Vector3(sin(_turn), 0, cos(_turn)) * _far
	lands.y = 0.0
	_ground = _f.to_local(Kit.floor_at(self, _at(lands))).y
	_make_iron()
	_fly()


# --- What the spout does at a moment -------------------------------------------------------------

static func _ease(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)


## The mouth: where it is and, along -z, which way it points (in the landmark's frame).
func _mouth(s: float) -> Transform3D:
	var k: float = _ease(_turn_at, _turn_at + TURN_S, s) if not _trough.is_empty() else 0.0
	var yaw: float = lerp_angle(_turn, _to, k)
	if not _arm:
		var way := Vector3(sin(yaw), 0, cos(yaw))
		var p: Vector3 = _joint + way * NECK_OUT
		p.y = _neck_y() - 0.1
		return Transform3D(Basis.looking_at((way + Vector3.DOWN * 0.42).normalized()), p)
	yaw *= _ease(0.35, 1.0, s)
	var dir: Vector3 = Vector3(sin(yaw) * sin(_pitch(s)), -cos(_pitch(s)), cos(yaw) * sin(_pitch(s)))
	return Transform3D(Basis.looking_at(dir, Vector3(sin(yaw), 0.3, cos(yaw)).normalized()), _joint + dir * ARM)


## The arm hangs, comes up as the water comes, and sinks again.
func _pitch(s: float) -> float:
	var low: float = 3.0 if not _trough.is_empty() else 38.0
	var p: float = lerpf(3.0, 60.0, _ease(0.35, 1.05, s))
	p += 5.0 * _ease(CLEAR_AT, CLEAR_AT + 0.5, s)
	p = lerpf(p, low, _ease(_turn_at, _turn_at + TURN_S, s) if not _trough.is_empty() else 0.0)
	return deg_to_rad(lerpf(p, 3.0, _ease(_stop_at, _stop_at + 1.1, s)))


func _neck_y() -> float:
	return maxf(NECK_UP, _joint.y + 1.4)


## Speed (m/s), how much of the bore is full, and rust.
func _flow(s: float) -> Vector3:
	var much: float = 0.0
	var speed: float = 1.2
	for k: int in SPIT.size():
		var g: float = _ease(SPIT[k], SPIT[k] + 0.07, s) * (1.0 - _ease(SPIT[k] + 0.12 + 0.1 * k, SPIT[k] + 0.26 + 0.1 * k, s))
		if g > 0.0:
			much = g * 0.62
			speed = lerpf(0.7, _throw() * (0.5 + 0.14 * k), g)
	if s >= CLEAR_AT:
		var on: float = _ease(CLEAR_AT, CLEAR_AT + 0.45, s)
		much = on * (1.0 - 0.18 * _ease(_turn_at, _turn_at + TURN_S, s)) * (1.0 - _ease(_stop_at, _stop_at + 0.75, s))
		speed = _throw() * (0.45 + 0.55 * on) * (1.0 + 0.03 * sin(s * 7.0))
		if not _trough.is_empty():
			speed = lerpf(speed, _throw_in(), _ease(_turn_at, _turn_at + TURN_S, s))
		speed = lerpf(speed, 0.45, _ease(_stop_at, _stop_at + 0.75, s))
	return Vector3(speed, much, 1.0 - _ease(CLEAR_AT + 0.05, CLEAR_AT + 0.6, s))


## The speed that brings water from the mouth, as it points at `s`, `far` metres from the joint.
func _speed_for(s: float, far: float, y: float) -> float:
	var m: Transform3D = _mouth(s)
	var d: Vector3 = -m.basis.z
	var flat: float = Vector2(d.x, d.z).length()
	var go: float = far - Vector2(m.origin.x - _joint.x, m.origin.z - _joint.z).length()
	var fall: float = m.origin.y - y
	if flat < 0.05 or go <= 0.05:
		return 0.5
	# go = flat v s and fall = -d.y v s + G s^2 / 2, for v
	var time: float = sqrt(maxf(2.0 * (fall + d.y / flat * go) / G, 0.01))
	return clampf(go / (flat * time), 0.4, 9.0)


var _v_out: float = -1.0
var _v_in: float = -1.0

func _throw() -> float:
	if _v_out < 0.0:
		_v_out = _speed_for(_turn_at - 0.1, _far, _ground)
	return _v_out


func _throw_in() -> float:
	if _v_in < 0.0:
		var c: Vector3 = _trough["at"]
		_v_in = 0.5 if _arm else _speed_for(_turn_at + TURN_S, Vector2(c.x - _joint.x, c.z - _joint.z).length() + 0.1, c.y)
	return _v_in


func _in_trough(p: Vector3) -> bool:
	if _trough.is_empty():
		return false
	var d: Vector3 = p - (_trough["at"] as Vector3)
	if _trough.has("r"):
		return Vector2(d.x, d.z).length() < float(_trough["r"])
	var half: Vector2 = (_trough["size"] as Vector2) * 0.5
	return absf(d.x) < half.x and absf(d.z) < half.y


## Where water that leaves with this speed comes down: xyz, and w the seconds it takes.
func _landing(p: Vector3, v: Vector3) -> Vector4:
	for y: float in ([(_trough["at"] as Vector3).y, _ground] if not _trough.is_empty() else [_ground]):
		var s: float = (v.y + sqrt(maxf(v.y * v.y + 2.0 * G * (p.y - y), 0.0))) / G
		var q: Vector3 = p + v * s
		q.y = y
		if y == _ground or _in_trough(q):
			return Vector4(q.x, q.y, q.z, maxf(s, 0.05))
	return Vector4(p.x, _ground, p.z, 0.05)


# --- Iron ------------------------------------------------------------------------------------------

func _make_iron() -> void:
	var pal: Dictionary = Kit.palette(self, _kind)
	var b := KitMesh.Builder.new(site + 41, pal, "repaired")
	var h := KitMesh.Builder.new(site + 42, pal, "repaired")
	_head = Node3D.new()
	_head.name = "Spout"
	_f.add_child(_head)
	if _arm:
		_arm_iron(b, h)
	else:
		_neck_iron(b, h)
	_iron.append(Kit.part(b, "SpoutFoot", _f))
	_iron.append(Kit.part(h, "SpoutHead", _head))
	for g: GeometryInstance3D in _iron:
		g.visibility_range_end = 160.0


## A flared mouth at the origin, open toward -z.
static func _bell(b: KitMesh.Builder, r: float, t: Transform3D) -> void:
	var lip := PackedVector3Array([Vector3(r, -0.34, 0), Vector3(r * 1.06, -0.2, 0), Vector3(r * 1.3, -0.05, 0), Vector3(r * 1.42, 0.0, 1), Vector3(r * 1.34, 0.02, 1), Vector3(r * 1.12, -0.05, 0), Vector3(r * 0.92, -0.2, 0), Vector3(0, -0.22, 0)])
	b.add("paint:pipe", KitMesh.lathe(lip, 18), t * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO))


## The neck: a riser on the pipe (or on its own plinth), a collar it turns on, the bend, the mouth, a
## tap wheel.
func _neck_iron(b: KitMesh.Builder, h: KitMesh.Builder) -> void:
	var r: float = _bore * 1.35
	var y1: float = _neck_y()
	var collar: float = maxf(_joint.y + 0.45, 1.25)
	if _joint.y < 0.4:
		b.box("concrete", Vector3(0.8, 0.26, 0.8), KitMesh.xf(Vector3(_joint.x, _joint.y + 0.13, _joint.z)), 0.06)
		b.cyl("dark_steel", r * 1.9, 0.07, KitMesh.xf(Vector3(_joint.x, _joint.y + 0.26, _joint.z)), 0.015, 14)
		for k: int in 6:
			b.add("steel", KitMesh.bolt(0.03, 0.035), KitMesh.xf(Vector3(_joint.x, _joint.y + 0.33, _joint.z) + Basis(Vector3.UP, TAU * k / 6.0) * Vector3(r * 1.6, 0, 0)))
	b.rod("paint:pipe", _joint, Vector3(_joint.x, collar, _joint.z), r, 14)
	b.cyl("paint:frame", r * 1.5, 0.2, KitMesh.xf(Vector3(_joint.x, collar - 0.12, _joint.z)), 0.03, 16)
	b.cyl("dark_steel", r * 1.3, 0.05, KitMesh.xf(Vector3(_joint.x, collar + 0.08, _joint.z)), 0.012, 16)
	# The turning part, about its own upright; its front is +z.
	_head.position = Vector3(_joint.x, 0, _joint.z)
	var pts := PackedVector3Array([Vector3(0, collar + 0.1, 0), Vector3(0, y1 - 0.2, 0)])
	for k: int in range(1, 9):
		var a: float = PI * k / 9.0
		pts.append(Vector3(0, y1 - 0.2 + sin(a) * 0.42, 0.38 - cos(a) * 0.38))
	pts.append(Vector3(0, y1 + 0.04, NECK_OUT - 0.27))
	h.tube("paint:pipe", pts, r, 14)
	h.cyl("paint:accent", r * 1.35, 0.16, KitMesh.xf(Vector3(0, collar + 0.13, 0)), 0.03, 16)
	h.cyl("paint:accent", r * 1.28, 0.09, KitMesh.xf(Vector3(0, y1 - 0.34, 0)), 0.02, 16)
	_bell(h, r, Transform3D(Basis.looking_at((Vector3.BACK + Vector3.DOWN * 0.42).normalized()), Vector3(0, y1 - 0.1, NECK_OUT)))
	# The tap wheel, on the side away from the water.
	var wy: float = collar + 0.55
	h.rod("dark_steel", Vector3(0, wy, 0), Vector3(0, wy, -0.34), 0.03, 8)
	h.cyl("paint:frame", r * 1.4, 0.22, KitMesh.xf(Vector3(0, wy - 0.11, 0)), 0.04, 14)
	var ring := PackedVector3Array()
	for k: int in 19:
		ring.append(Vector3(cos(TAU * k / 18.0) * 0.2, wy + sin(TAU * k / 18.0) * 0.2, -0.34))
	h.tube("paint:accent", ring, 0.022, 7)
	for k: int in 3:
		var a: float = TAU * k / 6.0 + 0.3
		h.rod("paint:accent", Vector3(cos(a) * 0.2, wy + sin(a) * 0.2, -0.34), Vector3(-cos(a) * 0.2, wy - sin(a) * 0.2, -0.34), 0.014, 6)


## The filler arm: a feed from the riser out to a joint under the gallery, the arm that hangs from
## it with a counterweight behind.
func _arm_iron(b: KitMesh.Builder, h: KitMesh.Builder) -> void:
	var r: float = _bore * 1.1
	var y: float = _joint.y
	b.tube("paint:pipe", PackedVector3Array([Vector3(0, y, 0), _joint + Vector3(0, 0, -0.2)]), r, 14)
	b.cyl("paint:frame", 0.46, 0.5, KitMesh.xf(Vector3(0, y - 0.25, 0)), 0.05, 16)
	for z: float in [0.55, _joint.z - 0.5]:
		b.add("dark_steel", KitMesh.bevel_cylinder(r * 1.45, 0.09, 0.02, 14), KitMesh.look_y(Vector3(_joint.x, y, z), Vector3.BACK))
	b.box("paint:frame", Vector3(r * 3.4, r * 2.8, 0.34), KitMesh.xf(_joint + Vector3(0, 0, -0.16)), 0.06)
	_head.position = _joint
	# The arm runs along -z of the head, its weight behind.
	h.add("paint:accent", KitMesh.bevel_cylinder(r * 1.5, r * 3.3, 0.05, 18), Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(r * 1.65, 0, 0)))
	h.tube("paint:pipe", PackedVector3Array([Vector3(0, 0, 0), Vector3(0, 0, -ARM + 0.3)]), r, 14)
	for z: float in [0.55, 1.35]:
		h.add("paint:frame", KitMesh.bevel_cylinder(r * 1.35, 0.1, 0.02, 14), KitMesh.look_y(Vector3(0, 0, -z), Vector3.FORWARD))
	h.rod("paint:frame", Vector3(r * 1.9, 0, 0), Vector3(r * 1.9, 0.12, 0.85), 0.045, 8)
	h.box("paint:frame", Vector3(0.24, 0.34, 0.3), KitMesh.xf(Vector3(r * 1.9, 0.13, 0.95)), 0.05)
	h.rod("dark_steel", Vector3(0, r, -1.35), Vector3(r * 1.9, 0.1, 0.7), 0.015, 5)
	_bell(h, r, Transform3D(Basis.IDENTITY, Vector3(0, 0, -ARM)))


func _pose(s: float) -> void:
	var m: Transform3D = _mouth(s)
	if _arm:
		_head.basis = m.basis
	else:
		var way: Vector3 = m.origin - _head.position
		_head.basis = Basis(Vector3.UP, atan2(way.x, way.z))


# --- Water -----------------------------------------------------------------------------------------

func _make_water() -> void:
	var img := Image.create_empty(STEPS, 3, false, Image.FORMAT_RGBAF)
	for i: int in STEPS:
		var s: float = SPAN * i / (STEPS - 1)
		var m: Transform3D = _mouth(s)
		var f: Vector3 = _flow(s)
		var v: Vector3 = -m.basis.z * f.x
		var l: Vector4 = _landing(m.origin, v)
		img.set_pixel(i, 0, Color(m.origin.x, m.origin.y, m.origin.z, f.y))
		img.set_pixel(i, 1, Color(v.x, v.y, v.z, f.z))
		img.set_pixel(i, 2, Color(l.x, l.y, l.z, l.w))
	var past: ImageTexture = ImageTexture.create_from_image(img)
	var rope: ShaderMaterial = _mat(WATER, past)
	rope.set_shader_parameter("bore", _bore)
	_draw(_tube(), rope, "Water")
	var few: float = Settings.particle_scale()
	var kinds: Array[int] = [int(110 * few), int(140 * few), 9]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	mm.mesh = q
	mm.instance_count = kinds[0] + kinds[1] + kinds[2]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var n: int = 0
	for k: int in 3:
		for i: int in kinds[k]:
			mm.set_instance_transform(n, Transform3D.IDENTITY)
			mm.set_instance_custom_data(n, Color((i + rng.randf()) / kinds[k], rng.randf(), rng.randf(), k))
			n += 1
	var drops := MultiMeshInstance3D.new()
	drops.multimesh = mm
	drops.name = "Drops"
	var dm: ShaderMaterial = _mat(DROPS, past)
	dm.set_shader_parameter("size", 1.25 if _arm else 1.1)
	dm.render_priority = 1
	drops.material_override = dm
	_own(drops)
	_bow = _mat(BOW, past)
	_bow.render_priority = 1
	var card := QuadMesh.new()
	card.size = Vector2(3.4, 1.7) * (1.3 if _arm else 1.0)
	var bow: MeshInstance3D = _draw(card, _bow, "Bow")
	bow.position = _spot() + Vector3(0, card.size.y * 0.5 + 0.05, 0)


## Where the first water lands.
func _spot() -> Vector3:
	return _joint * Vector3(1, 0, 1) + Vector3(sin(_turn) * _far, _ground, cos(_turn) * _far)


func _mat(s: Shader, past: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = s
	m.set_shader_parameter("past", past)
	m.set_shader_parameter("span", SPAN)
	_mats.append(m)
	return m


func _draw(mesh: Mesh, m: Material, name_: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.name = name_
	_own(mi)
	return mi


func _own(g: GeometryInstance3D) -> void:
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.custom_aabb = AABB(Vector3(-9, -9, -9), Vector3(18, 24, 18))
	_f.add_child(g)
	_wets.append(g)


## The rope's tube: only its u and v matter, the shader bends it.
static func _tube() -> ArrayMesh:
	const ROUND: int = 10
	const LONG: int = 64
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for y: int in LONG + 1:
		for x: int in ROUND + 1:
			v.append(Vector3(0, -float(y) / LONG, 0))
			n.append(Vector3.RIGHT)
			uv.append(Vector2(float(x) / ROUND, float(y) / LONG))
			if y < LONG and x < ROUND:
				var a: int = y * (ROUND + 1) + x
				idx.append_array([a, a + 1, a + ROUND + 1, a + 1, a + ROUND + 2, a + ROUND + 1])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


# --- Wet -------------------------------------------------------------------------------------------

func _make_wet() -> void:
	var none := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBAF))
	_wet = _mat(WET, none)
	_wet.render_priority = -1
	_draw(_sheet(_spot(), 5.6, 14, true), _wet, "Wet")
	if _trough.is_empty():
		return
	_pool = _mat(WET, none)
	_pool.set_shader_parameter("basin", 1.0)
	_pool.set_shader_parameter("dry", 1.0)
	var c: Vector3 = _trough["at"]
	var size := Vector2(3.0, 3.0)
	if _trough.has("r"):
		_pool.set_shader_parameter("basin_r", float(_trough["r"]))
	else:
		size = _trough["size"]
	var m: Transform3D = _mouth(_turn_at + TURN_S)
	var l: Vector4 = _landing(m.origin, -m.basis.z * _throw_in())
	_pool.set_shader_parameter("hit", Vector2(l.x - c.x, l.z - c.z))
	_draw(_sheet(c, size.x, 1, false, size.y), _pool, "Basin")


## A flat sheet round a place, laid on the real ground when `lie`; UV2 is metres from its middle.
func _sheet(c: Vector3, wide: float, cells: int, lie: bool, deep: float = 0.0) -> ArrayMesh:
	if deep <= 0.0:
		deep = wide
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for z: int in cells + 1:
		for x: int in cells + 1:
			var o := Vector3((float(x) / cells - 0.5) * wide, 0, (float(z) / cells - 0.5) * deep)
			var p: Vector3 = c + o
			if lie:
				p = _f.to_local(Kit.floor_at(self, _at(p), 0.45)) + Vector3(0, 0.025, 0)
			v.append(p)
			n.append(Vector3.UP)
			uv.append(Vector2(o.x, o.z))
			if x < cells and z < cells:
				var a: int = z * (cells + 1) + x
				idx.append_array([a, a + 1, a + cells + 1, a + 1, a + cells + 2, a + cells + 1])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


# --- What was in the pipe ----------------------------------------------------------------------------

func _make_thing() -> void:
	var d: Array = _first()
	var mi := MeshInstance3D.new()
	if str(d[0]) == "":
		mi.mesh = _sock()
	else:
		mi.mesh = AssetLib.model_part(str(d[0]), str(d[1]))
	_thing = Node3D.new()
	_thing.name = "First"
	var box: AABB = mi.mesh.get_aabb()
	var s: float = float(d[2])
	mi.scale = Vector3.ONE * s
	mi.position = -box.get_center() * s
	mi.visibility_range_end = 90.0
	_thing.add_child(mi)
	_f.add_child(_thing)


## The thing's middle above the ground as it lies.
func _lies() -> float:
	match str(opt("first", "boot")):
		"duck": return 0.142 * 1.7
		"bottle": return 0.037 * 1.8
		"sock": return 0.045 * 1.35
	return 0.186 * 1.7


## Out of the mouth, past the wet, two bounces and still. Worked out before, so it can also just lie
## there when the base is built again.
func _fly() -> void:
	var m: Transform3D = _mouth(POP_AT)
	var way := Vector3(sin(_turn), 0, cos(_turn))
	var p: Vector3 = m.origin
	var end := Basis.from_euler((_first()[3] as Vector3) * PI / 180.0)
	end = Basis(Vector3.UP, _turn) * end
	var rest_y: float = _ground + _lies()
	var v: Vector3 = way + Vector3.UP * (1.1 if _arm else 1.9)
	var fall: float = (v.y + sqrt(v.y * v.y + 2.0 * G * maxf(p.y - rest_y, 0.1))) / G
	var go: float = _far + float(opt("past", 0.95)) - Vector2(p.x - _joint.x, p.z - _joint.z).length()
	v += way * (go / fall - 1.0)
	var start: Basis = m.basis * Basis(Vector3.RIGHT, PI * 0.5)
	var spin: Vector3 = way.cross(Vector3.UP).normalized() * -1.0
	var s: float = 0.0
	var turned: float = 0.0
	var hits: int = 0
	_path.clear()
	while _path.size() < 260 and hits < 4:
		_path.append(Transform3D(Basis(spin, turned) * start if hits == 0 else end, p))
		s += 1.0 / 60.0
		v.y -= G / 60.0
		p += v / 60.0
		turned += 7.5 / 60.0
		if p.y < rest_y and v.y < 0.0:
			hits += 1
			p.y = rest_y
			v = Vector3(v.x * 0.45, -v.y * 0.32, v.z * 0.45)
	# It rights itself over the first bounce, tipping past and back.
	var first: int = 0
	for i: int in _path.size():
		if _path[i].basis.is_equal_approx(end):
			first = i
			break
	var from := Quaternion((_path[maxi(first - 1, 0)].basis).orthonormalized())
	for i: int in range(first, _path.size()):
		var k: float = clampf(float(i - first) / 20.0, 0.0, 1.0)
		_path[i].basis = Basis(from.slerp(Quaternion(end), smoothstep(0.0, 1.0, k)))
		_path[i].origin.y += 0.1 * sin(k * PI)
	_path.append(Transform3D(end, Vector3(p.x, rest_y, p.z)))


## A long striped sock, knitted by somebody patient: a cuff, a leg, a heel and a toe. No scan of one
## in the game, so it is made here.
static func _sock() -> ArrayMesh:
	return KitMesh.cached("wake:sock", func() -> Resource:
		var mid := PackedVector3Array()
		var fat := PackedFloat32Array()
		for k: int in 34:
			var s: float = k / 33.0
			if s < 0.58:  # the leg, a little slack
				mid.append(Vector3(sin(s * 9.0) * 0.012, 0.46 - s * 0.62, 0))
			else:         # round the heel, along the foot
				var a: float = clampf((s - 0.58) / 0.16, 0.0, 1.0) * PI * 0.5
				mid.append(Vector3(sin(0.58 * 9.0) * 0.012, 0.1 - sin(a) * 0.07, (1.0 - cos(a)) * 0.07 + maxf(s - 0.74, 0.0) * 0.72))
			var r: float = 0.058 if s < 0.1 else (0.05 - 0.008 * sin(s * 7.0))
			r += 0.012 * exp(-pow((s - 0.66) / 0.06, 2.0))
			fat.append(r * sqrt(clampf((1.0 - s) / 0.09, 0.0, 1.0)))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const AROUND: int = 14
		var stripe: Array[Color] = [Color("a8402c"), Color("dccfae"), Color("2f5a5c"), Color("dccfae")]
		for k: int in mid.size():
			var t: Vector3 = (mid[mini(k + 1, mid.size() - 1)] - mid[maxi(k - 1, 0)]).normalized()
			var side := Vector3.RIGHT
			var out: Vector3 = side.cross(t).normalized()
			var s: float = k / 33.0
			var c: Color = stripe[0] if s < 0.1 or s > 0.9 or absf(s - 0.66) < 0.06 else stripe[(k / 2) % 4]
			for j: int in AROUND + 1:
				var a: float = TAU * j / AROUND
				var n: Vector3 = side * cos(a) * 0.62 + out * sin(a)  # worn flat
				st.set_color(c.srgb_to_linear() * (0.86 if j % 2 else 1.0))
				st.set_normal((side * cos(a) + out * sin(a) * 0.62).normalized())
				st.set_uv(Vector2(float(j) / AROUND, s))
				st.add_vertex(mid[k] + n * fat[k])
		for k: int in mid.size() - 1:
			for j: int in AROUND:
				var a: int = k * (AROUND + 1) + j
				for i: int in [a, a + 1, a + AROUND + 1, a + 1, a + AROUND + 2, a + AROUND + 1]:
					st.add_index(i)
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.95
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		st.set_material(m)
		return st.commit()) as ArrayMesh


# --- Playing it --------------------------------------------------------------------------------------

func step(dt: float) -> void:
	var clear: float = 1.0 - _ease(0.0, 0.7, t)
	if clear > 0.0 or _iron[0].transparency > 0.0:
		for g: GeometryInstance3D in _iron:
			g.transparency = clear
	_pose(t)
	if _made < 2:  # one a frame: the first water is a second away
		_made += 1
		if _made == 1:
			_make_water()
		else:
			_make_wet()
		return
	var sky: Dictionary = Kit.sky(self)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("t", t)
		Kit.light(m, sky)
	# The wet spreads as water arrives, not as it leaves.
	var m: Transform3D = _mouth(t)
	var lag: float = _landing(m.origin, -m.basis.z * maxf(_throw(), 0.5)).w
	var f: Vector3 = _flow(t - lag)
	var into: float = _ease(_turn_at + TURN_S * 0.45, _turn_at + TURN_S * 0.8, t - lag) if not _trough.is_empty() else 0.0
	_got += f.y * (1.0 - into) * dt
	_wet.set_shader_parameter("reach", 2.05 * (1.0 - exp(-_got * 1.5)))
	_wet.set_shader_parameter("falling", f.y * (1.0 - into))
	_bow.set_shader_parameter("mist", clampf(_got * 1.4, 0.0, 1.0) * (1.0 - _ease(_turn_at + 1.0, _stop_at + 0.6, t)))
	if _pool:
		_pool.set_shader_parameter("falling", f.y * into)
		_pool.set_shader_parameter("dry", 1.0 - minf(1.0, into * _ease(_turn_at + 0.5, _turn_at + 1.5, t)))
	_step_thing()
	_step_sound()
	if t >= seconds() and not _said.has("dry"):
		_said["dry"] = true
		_dry()


## It looks out, thinks about it, and goes.
func _step_thing() -> void:
	if t < LOOK_AT:
		return
	if _thing == null:
		_prop_read.take()
		_make_thing()
	if t < POP_AT:
		var m: Transform3D = _mouth(t)
		var out: float = -0.2 + 0.3 * _ease(LOOK_AT, LOOK_AT + 0.3, t) - 0.06 * _ease(POP_AT - 0.16, POP_AT, t)
		_thing.transform = Transform3D(m.basis * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.62, 1.05, 0.62)), m.origin - m.basis.z * out)
		return
	var i: float = (t - POP_AT) * 60.0
	var a: int = mini(int(i), _path.size() - 1)
	var x: Transform3D = _path[a].interpolate_with(_path[mini(a + 1, _path.size() - 1)], fposmod(i, 1.0))
	var full: float = lerpf(0.62, 1.0, _ease(0.0, 0.14, t - POP_AT))
	_thing.transform = Transform3D(x.basis * Basis.from_scale(Vector3(full, 2.0 - full if full < 1.0 else 1.0, full)), x.origin)


func _step_sound() -> void:
	if _once("lift", 0.4) and _arm:
		Kit.say(self, ["wake_arm", "groan"], _at(_joint), 1.35, -13.0)
	for k: int in SPIT.size():
		if _once("spit%d" % k, SPIT[k]):
			Kit.say(self, ["wake_spit", "engine_cough"], _at(_joint), 1.3 + 0.15 * k, -9.0)
	if _once("pop", POP_AT):
		Kit.say(self, ["wake_cork", "pop"], _at(_joint), 0.62, 0.0)
	if _once("water", CLEAR_AT + 0.1):
		Kit.say(self, ["wake_water", "ochre_stream"], _at(_spot()), 1.0, -2.0)
	if _once("land", POP_AT + _lands_s()) and str(_first()[4]) != "":
		Kit.say(self, ["wake_%s" % str(opt("first", "boot")), str(_first()[4])], _at(_path[-1].origin), 1.0, -5.0)


func _lands_s() -> float:
	for i: int in range(1, _path.size()):
		if _path[i].origin.y - _path[-1].origin.y < 0.06:
			return i / 60.0
	return 1.0


func _once(what: String, at: float) -> bool:
	if t < at or _said.has(what):
		return false
	_said[what] = true
	return true


## The act is over; the wet dries while Lumi goes on, then nothing of the water is left to draw.
func _dry() -> void:
	for g: Node3D in _wets:
		if g.name in [&"Water", &"Drops", &"Bow"]:
			g.queue_free()
	_wets = _wets.filter(func(g: Node3D) -> bool: return not g.is_queued_for_deletion())
	var s: float = float(opt("dry_s", 16.0))
	_wet.set_shader_parameter("falling", 0.0)
	var tw: Tween = create_tween()
	tw.tween_method(func(x: float) -> void:
		_wet.set_shader_parameter("dry", x)
		if _pool:
			_pool.set_shader_parameter("falling", 0.0)
			_pool.set_shader_parameter("dry", x), 0.0, 1.0, s)
	tw.tween_callback(func() -> void:
		for g: Node3D in _wets:
			g.queue_free()
		_wets.clear()
		_mats.clear())

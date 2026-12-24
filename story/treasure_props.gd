class_name TreasureProps
extends RefCounted
## The treasures' models (data/treasures.json "kind"), built from plain shapes in the game's
## palette: Settler warm white, graphite, one orange band, worn brass. Every builder returns a
## Node3D whose origin sits on the ground. They are drawn about twice real size so a child can
## see them from the play camera; the shelf (ui/treasure_shelf.gd) shows the same models.

const WHITE := Color(0.851, 0.824, 0.769)  # Settler livery #d9d2c4
const GRAPHITE := Color(0.2, 0.205, 0.215)
const ORANGE := Color(0.86, 0.42, 0.16)
const BRASS := Color(0.66, 0.53, 0.3)
const TIN := Color(0.6, 0.62, 0.6)
const WOOD := Color(0.42, 0.29, 0.18)
const SEED_GREEN := Color(0.36, 0.42, 0.24)  # olive, never lime

## The models, one file to a planet, and the small trinkets (story/things). Loaded when they are first asked for,
## never while this file itself is loading: each of them preloads it, and on the start's loader thread that
## sometimes waited for good, on the first picture. The start asks for them (autoload/FirstPicture.gd).
const THINGS: Array[String] = ["verdance", "ochre", "tidewell", "rime", "anvil", "trinkets_a", "trinkets_b"]
static var _things: Array = []


static func things() -> Array:
	if _things.is_empty():
		_things = THINGS.map(func(p: String) -> GDScript: return load("res://story/things/%s.gd" % p))
	return _things


static var _mats: Dictionary = {}


static func mat(col: Color, rough: float = 0.6, metal: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s_%.2f_%.2f" % [col.to_html(), rough, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic = metal
		_mats[key] = m
	return _mats[key]


## The models of what a planet's crew turns up (story/crew_finds.gd): planet/planets/<id>/find_props.gd
## with KINDS, build(kind) -> Node3D and height(kind). null for every other kind.
static func _crew_props(kind: String) -> GDScript:
	if not _finds_read:
		_finds_read = true
		for id: String in PlanetCfg.ids(true):
			var path: String = "res://planet/planets/%s/find_props.gd" % id
			if ResourceLoader.exists(path):
				_find_props.append(load(path))
	for props: GDScript in _find_props:
		if kind in props.get_script_constant_map()["KINDS"]:
			return props
	return null


static var _finds_read: bool = false
static var _find_props: Array[GDScript] = []


static func build(kind: String) -> Node3D:
	var props: GDScript = _crew_props(kind)
	if props != null:
		return props.call("build", kind)
	var root := Node3D.new()
	root.name = "Treasure_" + kind
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	if things().any(func(t: GDScript) -> bool: return t.call("build", kind, body)):
		root.set_meta("made", true)
		return root
	match kind:
		"tin_rocket": _tin_rocket(body)
		"seed_tin": _seed_tin(body)
		"work_whistle": _work_whistle(body)
		"hand_radio": _hand_radio(body)
		"ride_token": _ride_token(body)
		"harmonica": _harmonica(body)
		"lunch_tin": _lunch_tin(body)
		"shift_tally": _shift_tally(body)
		"dust_goggles": _dust_goggles(body)
		"keeper_log": _keeper_log(body)
		"oil_can": _oil_can(body)
		"headset": _headset(body)
		"thermos": _thermos(body)
		"mitten": _mitten(body)
		"pocket_thermometer": _pocket_thermometer(body)
		"approved_stamp": _approved_stamp(body)
		"adding_roll": _adding_roll(body)
		"name_plate": _name_plate(body)
		_: _part(body, _box(Vector3(0.2, 0.2, 0.2)), mat(WHITE), Vector3(0, 0.1, 0))
	for c: Node in body.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return root


## The model's rough height (m), for the glint and the shelf's framing.
static func height(kind: String) -> float:
	var props: GDScript = _crew_props(kind)
	if props != null:
		return props.call("height", kind)
	for t: GDScript in things():
		var h: float = t.call("height", kind)
		if h > 0.0:
			return h
	match kind:
		"tin_rocket": return 0.5
		"hand_radio": return 0.42
		"seed_tin": return 0.2
		"ride_token": return 0.2
		"cd": return 0.06
		"lunch_tin": return 0.2
		"oil_can": return 0.32
		"thermos": return 0.34
		"approved_stamp": return 0.2
		"headset": return 0.16
	return 0.12


static func _part(parent: Node3D, m: Mesh, material: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _cyl(r_top: float, r_bot: float, h: float, seg: int = 20) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _box(s: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = s
	return b


## A wind-up tin rocket standing on three fins: white body, one orange band, graphite nose and key.
static func _tin_rocket(b: Node3D) -> void:
	var tin: Material = mat(WHITE, 0.45, 0.35)
	_part(b, _cyl(0.07, 0.075, 0.28), tin, Vector3(0, 0.2, 0))
	_part(b, _cyl(0.0755, 0.0755, 0.05), mat(ORANGE, 0.5, 0.3), Vector3(0, 0.25, 0))
	_part(b, _cyl(0.0, 0.07, 0.14), mat(GRAPHITE, 0.4, 0.5), Vector3(0, 0.41, 0))
	_part(b, _cyl(0.05, 0.065, 0.04), mat(GRAPHITE, 0.5, 0.5), Vector3(0, 0.05, 0))
	for k: int in 3:
		var a: float = TAU * k / 3.0
		var fin := _part(b, _box(Vector3(0.012, 0.12, 0.08)), tin, Vector3(sin(a) * 0.085, 0.08, cos(a) * 0.085), Vector3(0, rad_to_deg(a), 0))
		fin.rotation.y = a
	# A porthole and the wind-up key on the side.
	_part(b, _cyl(0.022, 0.022, 0.01), mat(Color(0.25, 0.32, 0.36), 0.15, 0.2), Vector3(0, 0.3, 0.071), Vector3(90, 0, 0))
	_part(b, _cyl(0.006, 0.006, 0.05), mat(BRASS, 0.4, 0.7), Vector3(-0.095, 0.18, 0), Vector3(0, 0, 90))
	_part(b, _box(Vector3(0.008, 0.05, 0.035)), mat(BRASS, 0.4, 0.7), Vector3(-0.122, 0.18, 0))


## A round seed tin with an olive label band and a loose lid.
static func _seed_tin(b: Node3D) -> void:
	_part(b, _cyl(0.1, 0.1, 0.16), mat(TIN, 0.4, 0.6), Vector3(0, 0.08, 0))
	_part(b, _cyl(0.1005, 0.1005, 0.08), mat(SEED_GREEN, 0.75), Vector3(0, 0.08, 0))
	_part(b, _cyl(0.104, 0.104, 0.03), mat(TIN, 0.35, 0.65), Vector3(0.01, 0.17, 0), Vector3(0, 0, 4))
	_part(b, _box(Vector3(0.09, 0.05, 0.002)), mat(WHITE, 0.8), Vector3(0, 0.085, 0.101))


## A brass work whistle with its ring, lying on its side.
static func _work_whistle(b: Node3D) -> void:
	var brass: Material = mat(BRASS, 0.35, 0.8)
	_part(b, _cyl(0.035, 0.035, 0.2), brass, Vector3(0, 0.036, 0), Vector3(0, 0, 90))
	_part(b, _cyl(0.02, 0.03, 0.08), brass, Vector3(0.14, 0.036, 0), Vector3(0, 0, 90))
	_part(b, _box(Vector3(0.05, 0.012, 0.03)), mat(GRAPHITE, 0.6, 0.4), Vector3(0.02, 0.07, 0))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.018
	ring.outer_radius = 0.026
	_part(b, ring, brass, Vector3(-0.12, 0.03, 0), Vector3(0, 0, 90))


## A chunky hand radio standing up: graphite case, white face, orange push-to-talk, an antenna.
static func _hand_radio(b: Node3D) -> void:
	_part(b, _box(Vector3(0.14, 0.26, 0.07)), mat(GRAPHITE, 0.55, 0.2), Vector3(0, 0.13, 0))
	_part(b, _box(Vector3(0.11, 0.1, 0.004)), mat(WHITE, 0.6), Vector3(0, 0.17, 0.036))
	for k: int in 4:  # speaker slots
		_part(b, _box(Vector3(0.08, 0.008, 0.002)), mat(GRAPHITE, 0.9), Vector3(0, 0.145 + k * 0.016, 0.039))
	_part(b, _box(Vector3(0.012, 0.06, 0.04)), mat(ORANGE, 0.5), Vector3(-0.076, 0.15, 0))
	_part(b, _cyl(0.012, 0.012, 0.02), mat(GRAPHITE, 0.4, 0.4), Vector3(0.04, 0.27, 0))
	_part(b, _cyl(0.005, 0.008, 0.15), mat(GRAPHITE, 0.35, 0.6), Vector3(-0.04, 0.33, 0))
	_part(b, _box(Vector3(0.03, 0.012, 0.004)), mat(Color(0.95, 0.68, 0.26), 0.3), Vector3(0.03, 0.22, 0.037))  # channel window


## A brass ride token leaning on a little graphite stone, so its face reads from above.
static func _ride_token(b: Node3D) -> void:
	_part(b, _box(Vector3(0.14, 0.06, 0.08)), mat(Color(0.33, 0.31, 0.3), 0.9), Vector3(0, 0.03, -0.05), Vector3(0, 12, 0))
	var coin := Node3D.new()
	coin.position = Vector3(0, 0.09, 0.0)
	coin.rotation_degrees = Vector3(-62, 0, 0)
	b.add_child(coin)
	_part(coin, _cyl(0.085, 0.085, 0.014, 28), mat(BRASS, 0.35, 0.85), Vector3.ZERO, Vector3(90, 0, 0))
	_part(coin, _cyl(0.06, 0.06, 0.016, 28), mat(BRASS.darkened(0.18), 0.5, 0.8), Vector3.ZERO, Vector3(90, 0, 0))
	_part(coin, _cyl(0.012, 0.012, 0.018, 12), mat(GRAPHITE, 0.6, 0.3), Vector3.ZERO, Vector3(90, 0, 0))  # the hole


## A harmonica lying flat: tin covers, wooden comb, a row of holes.
static func _harmonica(b: Node3D) -> void:
	_part(b, _box(Vector3(0.26, 0.022, 0.07)), mat(WOOD, 0.7), Vector3(0, 0.034, 0))
	_part(b, _box(Vector3(0.27, 0.016, 0.075)), mat(TIN, 0.3, 0.75), Vector3(0, 0.054, 0))
	_part(b, _box(Vector3(0.27, 0.016, 0.075)), mat(TIN, 0.3, 0.75), Vector3(0, 0.014, 0))
	_part(b, _box(Vector3(0.18, 0.004, 0.02)), mat(ORANGE, 0.6), Vector3(0, 0.063, 0))
	for k: int in 10:
		_part(b, _box(Vector3(0.014, 0.012, 0.004)), mat(GRAPHITE, 0.9), Vector3(-0.108 + k * 0.024, 0.034, 0.036))


# --- Ochre: Sam Okafor, pit miner ----------------------------------------------------------

## A dented domed lunch tin, graphite with an orange stripe, wire handle up.
static func _lunch_tin(b: Node3D) -> void:
	_part(b, _box(Vector3(0.26, 0.1, 0.15)), mat(GRAPHITE, 0.55, 0.45), Vector3(0, 0.05, 0))
	var dome := _part(b, _cyl(0.075, 0.075, 0.26, 20), mat(GRAPHITE, 0.5, 0.45), Vector3(0, 0.1, 0), Vector3(0, 0, 90))
	dome.scale = Vector3(1, 1, 1)
	_part(b, _box(Vector3(0.262, 0.02, 0.152)), mat(ORANGE, 0.5, 0.3), Vector3(0, 0.07, 0))
	var ring := TorusMesh.new()
	ring.inner_radius = 0.045
	ring.outer_radius = 0.052
	_part(b, ring, mat(TIN, 0.35, 0.7), Vector3(0, 0.19, 0), Vector3(90, 0, 0))
	_part(b, _box(Vector3(0.03, 0.02, 0.01)), mat(BRASS, 0.4, 0.7), Vector3(0, 0.09, 0.077))  # the latch


## A brass shift tag with a stamped number, on a short loop of wire, lying flat.
static func _shift_tally(b: Node3D) -> void:
	_part(b, _cyl(0.07, 0.07, 0.012, 24), mat(BRASS, 0.35, 0.85), Vector3(0, 0.006, 0))
	_part(b, _box(Vector3(0.07, 0.004, 0.03)), mat(BRASS.darkened(0.3), 0.6, 0.7), Vector3(0, 0.013, 0.005))  # the stamped number
	var ring := TorusMesh.new()
	ring.inner_radius = 0.03
	ring.outer_radius = 0.036
	_part(b, ring, mat(TIN, 0.35, 0.7), Vector3(0, 0.006, -0.095))


## Dust goggles: two round lenses in graphite rims, an orange strap.
static func _dust_goggles(b: Node3D) -> void:
	for sx: float in [-0.06, 0.06]:
		_part(b, _cyl(0.05, 0.05, 0.04, 20), mat(GRAPHITE, 0.5, 0.4), Vector3(sx, 0.05, 0), Vector3(90, 0, 0))
		_part(b, _cyl(0.04, 0.04, 0.042, 20), mat(Color(0.35, 0.28, 0.16), 0.1, 0.3), Vector3(sx, 0.05, 0), Vector3(90, 0, 0))
	_part(b, _box(Vector3(0.03, 0.02, 0.02)), mat(GRAPHITE, 0.5, 0.4), Vector3(0, 0.05, 0))
	_part(b, _box(Vector3(0.36, 0.012, 0.03)), mat(ORANGE.darkened(0.2), 0.8), Vector3(0, 0.006, -0.06), Vector3(0, 8, 0))


# --- Tidewell: Ruth Penhale, keeper of the light and the radio --------------------------------

## A cloth-bound logbook lying shut, a ribbon marker out of it.
static func _keeper_log(b: Node3D) -> void:
	_part(b, _box(Vector3(0.24, 0.04, 0.3)), mat(Color(0.2, 0.27, 0.3), 0.85), Vector3(0, 0.02, 0))
	_part(b, _box(Vector3(0.225, 0.034, 0.29)), mat(Color(0.88, 0.85, 0.76), 0.9), Vector3(0.012, 0.02, 0))
	_part(b, _box(Vector3(0.02, 0.003, 0.08)), mat(ORANGE, 0.7), Vector3(0.05, 0.003, 0.18))
	_part(b, _box(Vector3(0.12, 0.002, 0.05)), mat(WHITE, 0.8), Vector3(0, 0.041, -0.06))  # the label


## A tall lamp oil can with a long thin spout.
static func _oil_can(b: Node3D) -> void:
	_part(b, _cyl(0.06, 0.09, 0.2, 20), mat(Color(0.55, 0.2, 0.14), 0.5, 0.5), Vector3(0, 0.1, 0))
	_part(b, _cyl(0.02, 0.06, 0.05, 16), mat(TIN, 0.35, 0.7), Vector3(0, 0.225, 0))
	_part(b, _cyl(0.006, 0.01, 0.16, 8), mat(TIN, 0.35, 0.7), Vector3(0.05, 0.28, 0), Vector3(0, 0, -35))
	_part(b, _box(Vector3(0.02, 0.1, 0.03)), mat(GRAPHITE, 0.6, 0.4), Vector3(-0.1, 0.14, 0))  # the handle


## A pair of radio headphones lying on their side, a coiled cord.
static func _headset(b: Node3D) -> void:
	for sx: float in [-0.09, 0.09]:
		_part(b, _cyl(0.05, 0.05, 0.04, 20), mat(GRAPHITE, 0.55, 0.3), Vector3(sx, 0.05, 0), Vector3(0, 0, 90))
		_part(b, _cyl(0.042, 0.042, 0.012, 20), mat(Color(0.3, 0.22, 0.15), 0.9), Vector3(sx * 0.78, 0.05, 0), Vector3(0, 0, 90))
	var band := TorusMesh.new()
	band.inner_radius = 0.085
	band.outer_radius = 0.097
	var bm := _part(b, band, mat(TIN, 0.35, 0.7), Vector3(0, 0.05, 0), Vector3(90, 0, 0))
	bm.scale = Vector3(1, 1, 0.9)
	_part(b, _box(Vector3(0.012, 0.012, 0.2)), mat(ORANGE.darkened(0.25), 0.8), Vector3(0.12, 0.006, 0.12), Vector3(0, 25, 0))


# --- Rime: Tomas Berg, driller ---------------------------------------------------------------

## A steel thermos standing, a graphite cup for a lid, one orange band.
static func _thermos(b: Node3D) -> void:
	_part(b, _cyl(0.055, 0.055, 0.26, 20), mat(TIN, 0.3, 0.8), Vector3(0, 0.13, 0))
	_part(b, _cyl(0.0555, 0.0555, 0.03, 20), mat(ORANGE, 0.5, 0.3), Vector3(0, 0.08, 0))
	_part(b, _cyl(0.06, 0.055, 0.08, 20), mat(GRAPHITE, 0.55, 0.3), Vector3(0, 0.3, 0))


## One knitted mitten lying flat: rust-red wool, a cream cuff and one cream band, the thumb out.
static func _mitten(b: Node3D) -> void:
	var wool: Material = mat(Color(0.55, 0.2, 0.15), 0.97)
	var cream: Material = mat(WHITE, 0.97)
	var flat := Node3D.new()
	flat.scale = Vector3(1.2, 0.42, 1)  # wool lies flat and wide
	flat.position = Vector3(0, 0.025, 0)
	b.add_child(flat)
	_part(flat, _cyl(0.058, 0.058, 0.13, 18), wool, Vector3(0, 0, -0.005), Vector3(90, 0, 0))  # the hand
	var tip := SphereMesh.new()
	tip.radius = 0.058
	tip.height = 0.116
	tip.radial_segments = 18
	tip.rings = 8
	_part(flat, tip, wool, Vector3(0, 0, 0.06))  # round finger end
	var thumb := CapsuleMesh.new()
	thumb.radius = 0.024
	thumb.height = 0.1
	thumb.radial_segments = 12
	_part(flat, thumb, wool, Vector3(0.05, 0, -0.005), Vector3(90, 42, 0))
	_part(flat, _cyl(0.0595, 0.0595, 0.018, 18), cream, Vector3(0, 0, 0.035), Vector3(90, 0, 0))  # the knitted band
	_part(flat, _cyl(0.06, 0.06, 0.05, 18), cream, Vector3(0, 0, -0.095), Vector3(90, 0, 0))  # cuff
	for z: float in [-0.08, -0.1]:
		_part(flat, _cyl(0.0612, 0.0612, 0.005, 18), mat(WHITE.darkened(0.12), 0.97), Vector3(0, 0, z), Vector3(90, 0, 0))  # rib


## A dial pocket thermometer lying face up: brass case and ring, cream face, one red needle.
static func _pocket_thermometer(b: Node3D) -> void:
	var brass: Material = mat(BRASS, 0.35, 0.85)
	_part(b, _cyl(0.068, 0.07, 0.022, 28), brass, Vector3(0, 0.011, 0))
	_part(b, _cyl(0.071, 0.071, 0.006, 28), mat(BRASS.darkened(0.15), 0.3, 0.9), Vector3(0, 0.022, 0))  # bezel
	_part(b, _cyl(0.058, 0.058, 0.004, 28), mat(WHITE, 0.7), Vector3(0, 0.024, 0))  # face
	for k: int in 9:
		var a: float = deg_to_rad(-120.0 + 30.0 * k)  # a 240 degree scale
		var d := Vector3(sin(a), 0, -cos(a))
		var tick := _part(b, _box(Vector3(0.003, 0.002, 0.012 if k % 2 == 0 else 0.007)), mat(GRAPHITE, 0.6), d * 0.046 + Vector3(0, 0.0265, 0))
		tick.rotation.y = -a
	var na: float = deg_to_rad(40.0)
	var nd := Vector3(sin(na), 0, -cos(na))
	var needle := _part(b, _box(Vector3(0.003, 0.002, 0.044)), mat(Color(0.62, 0.12, 0.08), 0.4), nd * 0.02 + Vector3(0, 0.028, 0))
	needle.rotation.y = -na
	_part(b, _cyl(0.006, 0.006, 0.004, 10), mat(GRAPHITE, 0.4, 0.5), Vector3(0, 0.029, 0))  # pin
	_part(b, _cyl(0.007, 0.007, 0.012, 10), brass, Vector3(0, 0.012, -0.075), Vector3(90, 0, 0))  # stem
	var ring := TorusMesh.new()
	ring.inner_radius = 0.011
	ring.outer_radius = 0.017
	ring.rings = 16
	ring.ring_segments = 8
	_part(b, ring, brass, Vector3(0, 0.012, -0.095))


# --- Anvil: Edwin Marsh, Accounts --------------------------------------------------------------

## An office rubber stamp: wooden knob, graphite base, red ink face.
static func _approved_stamp(b: Node3D) -> void:
	_part(b, _box(Vector3(0.14, 0.02, 0.07)), mat(Color(0.5, 0.12, 0.1), 0.8), Vector3(0, 0.01, 0))
	_part(b, _box(Vector3(0.15, 0.035, 0.08)), mat(GRAPHITE, 0.5, 0.4), Vector3(0, 0.037, 0))
	_part(b, _cyl(0.015, 0.02, 0.09, 12), mat(WOOD, 0.6), Vector3(0, 0.1, 0))
	_part(b, _cyl(0.035, 0.03, 0.05, 16), mat(WOOD, 0.6), Vector3(0, 0.16, 0))


## A roll of adding machine paper, a long tail of figures unrolled along the ground.
static func _adding_roll(b: Node3D) -> void:
	var paper: Material = mat(Color(0.92, 0.9, 0.84), 0.9)
	_part(b, _cyl(0.05, 0.05, 0.07, 20), paper, Vector3(0, 0.05, 0), Vector3(90, 0, 0))
	_part(b, _cyl(0.014, 0.014, 0.072, 10), mat(GRAPHITE, 0.6), Vector3(0, 0.05, 0), Vector3(90, 0, 0))
	_part(b, _box(Vector3(0.07, 0.002, 0.34)), paper, Vector3(0, 0.002, 0.2))
	for k: int in 7:  # rows of figures
		_part(b, _box(Vector3(0.04 + (k % 3) * 0.008, 0.001, 0.008)), mat(GRAPHITE, 0.9), Vector3(0.01, 0.0035, 0.08 + k * 0.04))


## A desk nameplate: a graphite wedge with a brass plate.
static func _name_plate(b: Node3D) -> void:
	var wedge := PrismMesh.new()
	wedge.size = Vector3(0.08, 0.06, 0.3)
	wedge.left_to_right = 0.5
	_part(b, wedge, mat(GRAPHITE, 0.5, 0.3), Vector3(0, 0.03, 0), Vector3(0, 90, 0))
	_part(b, _box(Vector3(0.26, 0.035, 0.004)), mat(BRASS, 0.3, 0.85), Vector3(0, 0.032, 0.021), Vector3(-34, 0, 0))
	_part(b, _box(Vector3(0.16, 0.008, 0.002)), mat(GRAPHITE, 0.8), Vector3(0, 0.033, 0.024), Vector3(-34, 0, 0))

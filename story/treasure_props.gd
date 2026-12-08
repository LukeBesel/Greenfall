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


static func build(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Treasure_" + kind
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	match kind:
		"tin_rocket": _tin_rocket(body)
		"seed_tin": _seed_tin(body)
		"work_whistle": _work_whistle(body)
		"hand_radio": _hand_radio(body)
		"ride_token": _ride_token(body)
		"harmonica": _harmonica(body)
		_: _part(body, _box(Vector3(0.2, 0.2, 0.2)), mat(WHITE), Vector3(0, 0.1, 0))
	for c: Node in body.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return root


## The model's rough height (m), for the glint and the shelf's framing.
static func height(kind: String) -> float:
	match kind:
		"tin_rocket": return 0.5
		"hand_radio": return 0.42
		"seed_tin": return 0.2
		"ride_token": return 0.2
		"cd": return 0.06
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

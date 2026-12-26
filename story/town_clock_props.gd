class_name TownClockProps
extends RefCounted
## The models of the old town clock (story/town_clock.gd): a street clock on a post, with a small round
## stage under its face where four figures turn, a bell over it and a rooster on top. Origin on the
## ground, front to +Z. clock(false) is how it was found: dull, dark and stopped. clock(true) is how it
## stays once all four are back: fresh paint, bright brass, a lit face and flowers round its foot.
## Moving parts are nodes of their own: Turn (the stage), Bell, Vane (points along its +Z), and under
## Front and Back the hands Hour and Minute.

const SLOTS: int = 4
const STAGE_Y: float = 1.36    # the stage floor: the figures stand on it
const SLOT_R: float = 0.34
const FACE_Y: float = 3.2
const FACE_R: float = 0.5
const BELL_Y: float = 4.12
const TOP_Y: float = 4.72      # where the rooster turns
const FOOT_R: float = 0.66
const FIGURE_H: float = 0.54   # none is taller than this

const DARK := Color(0.13, 0.12, 0.12)
const STONE := Color(0.55, 0.53, 0.49)
const BRASS := Color(0.78, 0.57, 0.26)
const CREAM := Color(0.93, 0.88, 0.75)
const RED := Color(0.68, 0.19, 0.14)
const BLUE := Color(0.2, 0.36, 0.55)
const SILVER := Color(0.72, 0.76, 0.82)
const LEAF := Color(0.23, 0.4, 0.2)
const PETALS: Array[Color] = [Color(0.9, 0.72, 0.3), Color(0.8, 0.33, 0.24), Color(0.93, 0.85, 0.72)]


static func _p(out: Array, m: Mesh, at: Vector3, c: Color, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> void:
	out.append(ProcMesh.part(m, ProcMesh.xf(at, rot, scl), c.srgb_to_linear()))  # vertex colours are linear


static func _rod(out: Array, a: Vector3, b: Vector3, r: float, c: Color) -> void:
	out.append(ProcMesh.part(ProcMesh.cyl(r, r, a.distance_to(b), 6), Transform3D(Basis(Quaternion(Vector3.UP, (b - a).normalized())), (a + b) * 0.5), c.srgb_to_linear()))


static func _add(to: Node3D, nm: String, parts: Array, rough: float, metal: float = 0.0) -> MeshInstance3D:
	var mi := EggProps.mesh(ProcMesh.merge(parts), EggProps.vc(rough, metal))
	mi.name = nm
	to.add_child(mi)
	return mi


static func _node(to: Node3D, nm: String, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = at
	to.add_child(n)
	return n


# --- The clock -----------------------------------------------------------------------------------

static func clock(awake: bool) -> Node3D:
	var n := Node3D.new()
	n.name = "Clock"
	var paint: Color = Color(0.1, 0.32, 0.28) if awake else Color(0.2, 0.23, 0.2)
	var trim: Color = BRASS if awake else Color(0.37, 0.28, 0.19)
	var stone: Color = STONE if awake else STONE.darkened(0.3)
	var body: Array = []
	var brass: Array = []
	# The foot, set deep enough for a kerb.
	_p(body, ProcMesh.cyl(0.6, FOOT_R, 0.5, 16), Vector3(0, 0.05, 0), stone)
	_p(body, ProcMesh.cyl(0.36, 0.5, 0.2, 16), Vector3(0, 0.4, 0), paint)
	_p(body, ProcMesh.cyl(0.14, 0.2, 0.8, 12), Vector3(0, 0.88, 0), paint)
	for y: float in [0.56, 1.14]:
		_p(brass, ProcMesh.torus(0.15, 0.225, 20, 8), Vector3(0, y, 0), trim)
	# The stage: a floor, four thin columns, a roof.
	_p(body, ProcMesh.cyl(0.6, 0.34, 0.16, 24), Vector3(0, STAGE_Y - 0.1, 0), paint)
	_p(brass, ProcMesh.torus(0.56, 0.63, 28, 8), Vector3(0, STAGE_Y - 0.02, 0), trim)
	for k: int in SLOTS:
		var a: float = TAU * (k + 0.5) / SLOTS
		_p(brass, ProcMesh.cyl(0.022, 0.022, 0.9, 8), Vector3(sin(a) * 0.55, STAGE_Y + 0.44, cos(a) * 0.55), trim)
	_p(body, ProcMesh.cyl(0.18, 0.68, 0.22, 24), Vector3(0, STAGE_Y + 0.99, 0), paint)
	_p(brass, ProcMesh.torus(0.62, 0.7, 28, 8), Vector3(0, STAGE_Y + 0.89, 0), trim)
	# The neck and the round case of the clock.
	_p(body, ProcMesh.cyl(0.1, 0.15, 0.3, 12), Vector3(0, 2.58, 0), paint)
	_p(body, ProcMesh.box(Vector3(0.56, 0.1, 0.36)), Vector3(0, 2.68, 0), paint)
	_p(body, ProcMesh.cyl(0.56, 0.56, 0.38, 32), Vector3(0, FACE_Y, 0), paint, Vector3(90, 0, 0))
	for z: float in [-0.19, 0.19]:
		_p(brass, ProcMesh.torus(0.49, 0.59, 32, 8), Vector3(0, FACE_Y, z), trim, Vector3(90, 0, 0))
	# The little bell house, its roof and the rooster's rod.
	_p(body, ProcMesh.box(Vector3(0.4, 0.07, 0.34)), Vector3(0, 3.78, 0), paint)
	for x: float in [-0.16, 0.16]:
		_p(brass, ProcMesh.cyl(0.02, 0.02, 0.44, 8), Vector3(x, 4.02, 0), trim)
	_p(body, ProcMesh.cyl(0.03, 0.3, 0.24, 12), Vector3(0, 4.35, 0), paint)
	_p(brass, ProcMesh.sphere(0.045, 10, 6), Vector3(0, 4.49, 0), trim)
	_p(brass, ProcMesh.cyl(0.013, 0.013, 0.3, 6), Vector3(0, 4.62, 0), trim)
	_add(n, "Body", body, 0.55 if awake else 0.9)
	_add(n, "Brass", brass, 0.32 if awake else 0.8, 0.55 if awake else 0.15)
	for back: bool in [false, true]:
		_face(n, back, awake)
	_bell(n, trim, awake)
	_vane(n, trim, awake)
	var turn := _node(n, "Turn", Vector3(0, STAGE_Y, 0))
	var plate: Array = []
	_p(plate, ProcMesh.cyl(0.5, 0.5, 0.03, 24), Vector3.ZERO, trim.darkened(0.25))
	_p(plate, ProcMesh.cyl(0.05, 0.05, 0.84, 10), Vector3(0, 0.43, 0), trim)
	for k: int in SLOTS:  # an empty peg shows that somebody is missing
		_p(plate, ProcMesh.cyl(0.018, 0.024, 0.09, 8), slot_at(k) + Vector3(0, 0.05, 0), trim)
	_add(turn, "Plate", plate, 0.4 if awake else 0.8, 0.4 if awake else 0.1)
	if awake:
		n.add_child(flowers())
	_solid(n)
	return n


## Where figure `k` stands on the stage (in Turn): 0 in front, the others follow as the stage turns.
static func slot_at(k: int) -> Vector3:
	var a: float = TAU * k / SLOTS
	return Vector3(sin(a) * SLOT_R, 0.0, cos(a) * SLOT_R)


## Solid for Lumi and the robots. Not on the ground's layer: a thin post would jerk the camera in.
static func _solid(n: Node3D) -> void:
	var sb := StaticBody3D.new()
	sb.name = "Solid"
	sb.collision_layer = PhysLayers.PROP
	sb.collision_mask = 0
	for d: Array in [[1.1, 1.3, 0.65], [1.24, 3.4, 3.0]]:  # the foot, and from the stage up
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = float(d[0]) * 0.5
		cy.height = float(d[1])
		cs.shape = cy
		cs.position.y = float(d[2])
		sb.add_child(cs)
	n.add_child(sb)


static func _face(n: Node3D, back: bool, awake: bool) -> void:
	var f := _node(n, "Back" if back else "Front", Vector3(0, FACE_Y, 0))
	f.rotation.y = PI if back else 0.0
	var disc := ProcMesh.cyl(FACE_R, FACE_R, 0.02, 32)
	var dial: MeshInstance3D
	if awake:
		dial = EggProps.mesh(disc, Mats.lamp(Color(1.0, 0.86, 0.6), 0.55), Vector3(0, 0, 0.195), Vector3(90, 0, 0))
	else:
		var dull: Array = []
		_p(dull, disc, Vector3.ZERO, CREAM.darkened(0.35))
		dial = EggProps.mesh(ProcMesh.merge(dull), EggProps.vc(0.9), Vector3(0, 0, 0.195), Vector3(90, 0, 0))
	dial.name = "Dial"
	dial.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.add_child(dial)
	var marks: Array = []
	for h: int in 12:
		var a: float = TAU * h / 12.0
		var big: bool = h % 3 == 0
		_p(marks, ProcMesh.box(Vector3(0.05 if big else 0.024, 0.12 if big else 0.07, 0.012)), Vector3(sin(a) * 0.41, cos(a) * 0.41, 0.21), DARK, Vector3(0, 0, -rad_to_deg(a)))
	_add(f, "Marks", marks, 0.7).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for d: Array in [["Hour", 0.27, 0.05, 0.222], ["Minute", 0.4, 0.032, 0.236]]:
		var hand := _node(f, str(d[0]), Vector3(0, 0, float(d[3])))
		var h: Array = []
		_p(h, ProcMesh.box(Vector3(float(d[2]), float(d[1]), 0.01)), Vector3(0, float(d[1]) * 0.5 - 0.04, 0), DARK)
		_p(h, ProcMesh.cyl(0.035, 0.035, 0.014, 10), Vector3.ZERO, DARK, Vector3(90, 0, 0))
		_add(hand, "Hand", h, 0.6).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _bell(n: Node3D, trim: Color, awake: bool) -> void:
	var bell := _node(n, "Bell", Vector3(0, BELL_Y, 0))  # it swings from its crown
	var b: Array = []
	_p(b, ProcMesh.sphere(0.03, 8, 5), Vector3(0, -0.01, 0), trim)
	_p(b, ProcMesh.cyl(0.05, 0.095, 0.15, 16), Vector3(0, -0.1, 0), trim)
	_p(b, ProcMesh.cyl(0.095, 0.135, 0.05, 16), Vector3(0, -0.2, 0), trim)
	_p(b, ProcMesh.sphere(0.028, 8, 5), Vector3(0, -0.235, 0), DARK)
	_add(bell, "Shell", b, 0.28 if awake else 0.8, 0.6 if awake else 0.15)


## A rooster over an arrow. Both look along +Z.
static func _vane(n: Node3D, trim: Color, awake: bool) -> void:
	var vane := _node(n, "Vane", Vector3(0, TOP_Y, 0))
	var v: Array = []
	_rod(v, Vector3(0, 0, -0.42), Vector3(0, 0, 0.5), 0.014, trim)
	_p(v, ProcMesh.cyl(0.0, 0.07, 0.18, 8), Vector3(0, 0, 0.56), trim, Vector3(90, 0, 0))
	for s: float in [-1.0, 1.0]:
		_p(v, ProcMesh.box(Vector3(0.008, 0.15, 0.14)), Vector3(0, 0.05 * s, -0.42), trim, Vector3(35.0 * s, 0, 0))
	var bird := TownEveningProps.cloth(PackedVector2Array([Vector2(-0.05, 0.0), Vector2(0.08, 0.0), Vector2(0.17, 0.1), Vector2(0.2, 0.22),
		Vector2(0.24, 0.28), Vector2(0.32, 0.29), Vector2(0.25, 0.34), Vector2(0.24, 0.41), Vector2(0.19, 0.38), Vector2(0.15, 0.44), Vector2(0.12, 0.37),
		Vector2(0.08, 0.28), Vector2(0.0, 0.21), Vector2(-0.1, 0.22), Vector2(-0.16, 0.36), Vector2(-0.27, 0.4), Vector2(-0.33, 0.28), Vector2(-0.28, 0.14), Vector2(-0.16, 0.05)]))
	_p(v, bird, Vector3(0, 0.02, 0), RED if awake else RED.darkened(0.35), Vector3(0, -90, 0), Vector3(1.15, 1.15, 1.0))
	_add(vane, "Rooster", v, 0.5, 0.3)


## A ring of small flowers round the foot: what grows there once the clock runs.
static func flowers() -> MeshInstance3D:
	var p: Array = []
	for k: int in 14:
		var a: float = TAU * k / 14.0 + 0.13 * sin(k * 2.3)
		var r: float = FOOT_R + 0.13 + 0.05 * cos(k * 1.7)
		var h: float = 0.2 + 0.06 * sin(k * 3.1)
		var at := Vector3(sin(a) * r, 0.0, cos(a) * r)
		_rod(p, at, at + Vector3(0, h, 0), 0.009, LEAF)
		for s: float in [-1.0, 1.0]:
			_p(p, ProcMesh.sphere(0.05, 6, 4), at + Vector3(0.045 * s, 0.06, 0.02), LEAF, Vector3(0, 40.0 * k, 28.0 * s), Vector3(1.0, 0.25, 0.5))
		_p(p, ProcMesh.sphere(0.055, 8, 5), at + Vector3(0, h, 0), PETALS[k % PETALS.size()], Vector3(14.0 * sin(k), 0, 12.0 * cos(k)), Vector3(1.0, 0.4, 1.0))
		_p(p, ProcMesh.sphere(0.022, 6, 4), at + Vector3(0, h + 0.018, 0), BRASS)
	var mi := EggProps.mesh(ProcMesh.merge(p), EggProps.vc(0.85))
	mi.name = "Flowers"
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# --- The four figures ----------------------------------------------------------------------------

## A figure on its little round foot. Origin under the foot, front to +Z.
static func figure(id: String) -> Node3D:
	var n := Node3D.new()
	n.name = "Figure_" + id
	var p: Array = []
	_p(p, ProcMesh.cyl(0.115, 0.13, 0.03, 16), Vector3(0, 0.015, 0), BRASS)
	match id:
		"milk": _milk(p)
		"sun": _sun(p)
		"kettle": _kettle(p)
		"moon": _moon(p)
	_add(n, "Paint", p, 0.42, 0.1).visibility_range_end = 60.0
	return n


static func _milk(p: Array) -> void:
	_p(p, ProcMesh.cyl(0.095, 0.1, 0.24, 16), Vector3(0, 0.15, 0), CREAM)
	_p(p, ProcMesh.cyl(0.05, 0.095, 0.1, 16), Vector3(0, 0.32, 0), CREAM)
	_p(p, ProcMesh.cyl(0.048, 0.05, 0.08, 14), Vector3(0, 0.41, 0), CREAM)
	_p(p, ProcMesh.cyl(0.056, 0.056, 0.035, 14), Vector3(0, 0.465, 0), RED)
	_p(p, ProcMesh.cyl(0.101, 0.103, 0.075, 16), Vector3(0, 0.16, 0), BLUE)


static func _sun(p: Array) -> void:
	_p(p, ProcMesh.cyl(0.018, 0.022, 0.16, 8), Vector3(0, 0.1, 0), BRASS)
	var mid := Vector3(0, 0.3, 0)
	var gold := Color(0.92, 0.66, 0.2)
	_p(p, ProcMesh.cyl(0.13, 0.13, 0.05, 24), mid, gold, Vector3(90, 0, 0))
	for k: int in 12:
		var a: float = TAU * k / 12.0
		var tall: float = 0.1 if k % 2 == 0 else 0.065
		_p(p, ProcMesh.cyl(0.0, 0.032, tall, 6), mid + Vector3(sin(a), cos(a), 0) * (0.12 + tall * 0.5), gold.darkened(0.08), Vector3(0, 0, -rad_to_deg(a)))
	for side: float in [-1.0, 1.0]:  # it smiles to both sides
		for x: float in [-0.045, 0.045]:
			_p(p, ProcMesh.sphere(0.014, 8, 5), mid + Vector3(x, 0.03, 0.027 * side), DARK)
			_p(p, ProcMesh.sphere(0.018, 8, 5), mid + Vector3(x * 1.6, -0.015, 0.022 * side), RED, Vector3.ZERO, Vector3(1, 0.7, 0.5))
		for k: int in 5:
			var a: float = lerpf(-0.95, 0.95, k / 4.0)
			_p(p, ProcMesh.sphere(0.009, 6, 4), mid + Vector3(sin(a) * 0.055, -cos(a) * 0.055, 0.027 * side), DARK)


static func _kettle(p: Array) -> void:
	var c := Vector3(0, 0.16, 0)
	_p(p, ProcMesh.sphere(0.15, 18, 10), c, RED, Vector3.ZERO, Vector3(1, 0.86, 1))
	_p(p, ProcMesh.cyl(0.07, 0.085, 0.03, 16), c + Vector3(0, 0.125, 0), CREAM)
	_p(p, ProcMesh.sphere(0.024, 8, 5), c + Vector3(0, 0.155, 0), DARK)
	_p(p, ProcMesh.cyl(0.02, 0.042, 0.16, 10), c + Vector3(0.17, 0.05, 0), RED, Vector3(0, 0, -48))
	_p(p, ProcMesh.torus(0.115, 0.14, 24, 8), c + Vector3(0, 0.15, 0), DARK, Vector3(90, 0, 0))  # the handle: its lower half is inside
	for k: int in 7:
		var a: float = TAU * k / 7.0
		_p(p, ProcMesh.sphere(0.018, 8, 5), c + Vector3(sin(a) * 0.143, 0.02, cos(a) * 0.143), CREAM)


static func _moon(p: Array) -> void:
	_p(p, ProcMesh.cyl(0.018, 0.022, 0.14, 8), Vector3(0, 0.09, 0), BRASS)
	var mid := Vector3(0.03, 0.3, 0)
	for k: int in 19:  # a sickle of beads, thick in the middle
		var u: float = k / 18.0
		var a: float = lerpf(deg_to_rad(38.0), deg_to_rad(322.0), u)
		_p(p, ProcMesh.sphere(0.018 + 0.05 * sin(u * PI), 12, 7), mid + Vector3(cos(a), sin(a), 0) * 0.14, SILVER, Vector3.ZERO, Vector3(1, 1, 0.7))
	for s: float in [-1.0, 1.0]:  # asleep
		_p(p, ProcMesh.box(Vector3(0.034, 0.008, 0.01)), Vector3(-0.1, 0.32, 0.048 * s), DARK, Vector3(0, 0, -12))
	_rod(p, Vector3(0.1, 0.4, 0), Vector3(0.1, 0.33, 0), 0.004, BRASS)
	for k: int in 2:
		_p(p, ProcMesh.box(Vector3(0.05, 0.05, 0.02)), Vector3(0.1, 0.3, 0), BRASS, Vector3(0, 0, 45.0 * k))

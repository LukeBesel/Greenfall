class_name RimeEvenings
extends EveningAct
## Four keepsakes from the crews of Rime. The bath duck and Tomas's
## plants stay where they are, and the tin and slate can still be found.
## TownEvenings supplies the invitation, the music box, the dance and the photo.

const Clockwork := preload("res://planet/planets/rime/closing_time.gd")
const Props := preload("res://story/town_evening_props.gd")
const AT := Vector3(0, 0, Props.TABLE_Z)
const PAINT := Color("#387476")
const INK := Color("#283a42")
const BRASS := Color("#d49748")
const YELLOW := Color("#f4c554")

var _flock: Node3D
var _flower: Node3D
var _lamp: Node3D
var _lid: Node3D
var _plate: Node3D
var _sun: Node3D
var _weight: Node3D


## Leave a view of the middle even with six guests. The camera is just beyond the last pair.
func place(k: int, _n: int) -> Array:
	var row: int = k >> 1
	var side: float = -1.0 if k % 2 == 0 else 1.0
	var p := Vector3(side * (1.55 + 0.45 * row), 0, -0.82 + 1.2 * row)
	return [p, AT + Vector3.BACK * 0.6 - p]


func trace(caption: String, colors: Array, robots: int) -> Node3D:
	var n := super.trace(caption, colors, robots)
	_dusk = Clockwork.new()
	_dusk.build(str(def["act"]))
	if TownEvenings.peek(eve.hub_index).get("done", false):
		_dusk.show_at(7.0, true)  # Continue with the finished sign, even without a party
	n.add_child(_dusk)
	return n


func party() -> Node3D:
	var n := Node3D.new()
	n.name = "Party"
	var p: Array = []
	match def["act"]:
		"ducks":
			_bath(n, p)
		"sunflower":
			_glasshouse(n, p)
		"tart":
			_supper(n, p)
		"sunrise":
			_hoist(n, p)
	var camera_at := Vector3(3.1, 1.0, 2.55)
	Props.camera(n, p, camera_at)
	# Wide feet under the tripod on the snow.
	for k: int in 3:
		var a: float = TAU * k / 3.0 + 0.5
		var foot := camera_at + Vector3(0.34 * cos(a), -1.035, 0.34 * sin(a))
		Props._p(p, ProcMesh.cyl(0.054, 0.085, 0.1, 8), foot, INK)
	n.add_child(Props._merged(p))
	return n


## Nothing starts until Lumi joins in. In particular, no shower of autumn leaves on the ice.
func begin() -> void:
	if is_instance_valid(_dusk):
		_dusk.show_at(0.0, Settings.reduced_motion)
	if def["act"] == "sunflower":
		(_lamp.get_node("Light") as Node3D).visible = true


## All four settle before the shared photograph and hold their last pose until packed up.
func step(delta: float, t: float, dance: float) -> void:
	super.step(delta, t, dance)
	if t < 0.0:
		return
	var calm: bool = Settings.reduced_motion
	var u: float = smoothstep(0.0, float(TownEvenings.cfg(eve.planet)["dance_s"]) - 3.0, t)
	match def["act"]:
		"ducks":
			_flock.rotation.y = u * TAU * (0.33 if calm else 1.0)
		"sunflower":
			_lamp.position.x = sin(u * TAU) * (0.24 if calm else 0.95)
			var to: Vector3 = _lamp.position - _flower.position
			_flower.rotation.y = atan2(to.x, to.z)
			_flower.rotation.x = lerpf(0.22, -atan2(to.y, Vector2(to.x, to.z).length()), smoothstep(0.0, 1.6, t))
		"tart":
			_lid.rotation.x = -1.78 * smoothstep(0.0, 2.6, t)
			if not calm:
				_plate.rotation.y = PI * smoothstep(0.3, 1.0, u)
		"sunrise":
			_sun.position.y = 0.62 + 1.42 * u
			_weight.position.y = 2.24 - 1.42 * u


## One draw per moving part. Fixed details share the camera's mesh.
static func _part(parent: Node3D, name_: String, parts: Array, at: Vector3) -> MeshInstance3D:
	var mi := Props._merged(parts)
	mi.name = name_
	mi.position = at
	parent.add_child(mi)
	return mi


static func _sides() -> int:
	return 10 if Settings.quality == Settings.Quality.LOW else 24


static func _table(p: Array) -> Vector3:
	for x: float in [-0.48, 0.48]:
		Props._p(p, ProcMesh.box(Vector3(0.35, 0.12, 0.84)), AT + Vector3(x, -0.04, 0), Props.WOOD)
	return Props.table(p, AT)


# Thaw Springs. A copper bath on skids. The smallest duck swims tail first.
func _bath(n: Node3D, p: Array) -> void:
	var sides: int = _sides()
	for x: float in [-0.48, 0.48]:
		Props._p(p, ProcMesh.box(Vector3(0.22, 0.24, 1.7)), AT + Vector3(x, 0.06, 0), Props.WOOD)
	Props._p(p, ProcMesh.cyl(0.92, 0.74, 0.5, sides), AT + Vector3.UP * 0.43, Color("#aa583a"))
	for y: float in [0.26, 0.61]:
		var r: float = 0.75 + (y - 0.18) * 0.36
		Props._p(p, ProcMesh.cyl(r + 0.01, r, 0.045, sides), AT + Vector3.UP * y, INK)
	Props._p(p, ProcMesh.cyl(0.94, 0.94, 0.05, sides), AT + Vector3.UP * 0.68, BRASS)
	Props._p(p, ProcMesh.cyl(0.86, 0.86, 0.02, sides), AT + Vector3.UP * 0.7, Color("#5da5ab"))
	EggProps.collider(n, Vector3(1.72, 0.73, 1.72), AT + Vector3.UP * 0.35)

	_flock = Node3D.new()
	_flock.name = "Ducklings"
	_flock.position = AT + Vector3.UP * 0.71
	n.add_child(_flock)
	var duck: Array = []
	var round_part := ProcMesh.sphere(0.14, sides, sides >> 1)
	Props._p(duck, round_part, Vector3(0, 0.07, 0), YELLOW, Vector3.ZERO, Vector3(1, 0.8, 1.45))
	Props._p(duck, round_part, Vector3(0, 0.23, 0.12), YELLOW, Vector3.ZERO, Vector3.ONE * 0.82)
	Props._p(duck, ProcMesh.box(Vector3(0.14, 0.045, 0.12)), Vector3(0, 0.21, 0.26), Props.RED)
	for s: float in [-1.0, 1.0]:
		Props._p(duck, ProcMesh.sphere(0.019, 6, 3), Vector3(0.082 * s, 0.26, 0.193), INK)
		Props._p(duck, round_part, Vector3(0.12 * s, 0.1, -0.04), BRASS, Vector3.ZERO, Vector3(0.28, 0.47, 0.78))
	var mesh := ProcMesh.merge(duck)
	for k: int in 3:
		var a: float = k * TAU / 3.0
		var d := EggProps.mesh(mesh, EggProps.vc(0.8), Vector3(sin(a), 0, cos(a)) * 0.55)
		d.rotation.y = a + (-PI * 0.5 if k == 2 else PI * 0.5)
		d.scale = Vector3.ONE * (1.15 - k * 0.22)
		_flock.add_child(d)


# Glasshouse Ridge. Tomas wrote that the sunflower tipped its pot over trying to follow the lamp.
func _glasshouse(n: Node3D, p: Array) -> void:
	var base: Vector3 = _table(p)
	var head := AT + Vector3(0, 1.62, -0.12)
	Props._p(p, ProcMesh.cyl(0.29, 0.23, 0.34, _sides()), base + Vector3.UP * 0.17, PAINT)
	Props._p(p, ProcMesh.cyl(0.31, 0.31, 0.06, _sides()), base + Vector3.UP * 0.33, BRASS)
	Props._rod(p, base + Vector3.UP * 0.34, head, 0.036, PAINT)
	for side: float in [-1.0, 1.0]:
		Props._p(p, ProcMesh.box(Vector3(0.25, 0.045, 0.14)), base + Vector3(side * 0.28, 0.02, 0), INK)
		Props._p(p, ProcMesh.cyl(0.055, 0.055, 0.06, 6), base + Vector3(side * 0.34, 0.07, 0), Props.STEEL)
		var foot := AT + Vector3(side * 1.16, -0.08, 0.69)
		Props._rod(p, foot, foot + Vector3.UP * 2.6, 0.04, Props.WOOD)
	Props._rod(p, AT + Vector3(-1.2, 2.48, 0.69), AT + Vector3(1.2, 2.48, 0.69), 0.023, INK)
	EggProps.collider(n, Vector3(1.6, 1.42, 0.76), AT + Vector3.UP * 0.7)
	for x: float in [-1.16, 1.16]:
		EggProps.collider(n, Vector3(0.12, 2.45, 0.12), AT + Vector3(x, 1.22, 0.69))

	var bloom: Array = []
	var petal := Props.cloth(PackedVector2Array([Vector2(-0.065, 0.1), Vector2(-0.08, 0.28),
		Vector2(0, 0.43), Vector2(0.08, 0.28), Vector2(0.065, 0.1)]))
	for k: int in 14:
		Props._p(bloom, petal, Vector3(0, 0, 0.018 * (k % 2)), YELLOW if k % 2 == 1 else BRASS, Vector3(0, 0, k * 360.0 / 14.0))
	Props._p(bloom, ProcMesh.cyl(0.18, 0.21, 0.1, _sides()), Vector3.ZERO, Color("#693d2a"), Vector3(90, 0, 0))
	for k: int in 7:
		var a: float = k * TAU / 7.0
		Props._p(bloom, ProcMesh.cyl(0.018, 0.018, 0.024, 6), Vector3(0.11 * sin(a), 0.11 * cos(a), 0.056), BRASS, Vector3(90, 0, 0))
	_flower = _part(n, "Sunflower", bloom, head)
	_flower.rotation.x = 0.22

	var shade: Array = []
	Props._rod(shade, Vector3(0, 0.08, 0), Vector3(0, 0.41, 0), 0.019, INK)
	Props._p(shade, ProcMesh.cyl(0.06, 0.19, 0.14, _sides()), Vector3.UP * 0.13, Props.RED)
	_lamp = _part(n, "Lamp", shade, AT + Vector3(0, 2.07, 0.69))
	var glow := EggProps.mesh(ProcMesh.sphere(0.1, _sides(), 6), Mats.lamp(Color(1.0, 0.72, 0.38), 1.1))
	glow.name = "Light"
	glow.visible = false
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp.add_child(glow)


# Cold Store. A hinged cover from a mess tin and a tart on a turntable.
func _supper(n: Node3D, p: Array) -> void:
	var top: Vector3 = _table(p)
	var sides: int = _sides()
	Props._p(p, ProcMesh.cyl(0.28, 0.32, 0.085, sides), top + Vector3.UP * 0.042, PAINT)
	var centre := top + Vector3.UP * 0.105
	var food: Array = []
	Props._p(food, ProcMesh.cyl(0.48, 0.43, 0.05, sides), Vector3.ZERO, Props.CREAM)
	Props._p(food, ProcMesh.cyl(0.41, 0.36, 0.09, sides), Vector3.UP * 0.07, Color("#b06232"))
	Props._p(food, ProcMesh.cyl(0.37, 0.37, 0.014, sides), Vector3.UP * 0.116, YELLOW)
	var peach := ProcMesh.sphere(0.11, sides, sides >> 1)
	for k: int in 8:
		var a: float = k * TAU / 8.0
		var q := Vector3(sin(a) * 0.25, 0.15, cos(a) * 0.25)
		Props._p(food, peach, q, Color("#ec8039"), Vector3.ZERO, Vector3(0.82, 0.63, 0.82))
		Props._p(food, ProcMesh.cyl(0.032, 0.038, 0.014, 8), q + Vector3.UP * 0.061, Props.RED)
	Props._p(food, peach, Vector3.UP * 0.17, Color("#f69747"))
	_plate = _part(n, "Tart", food, centre)

	var cover: Array = []
	var pivot := centre + Vector3(0, 0.03, -0.52)
	Props._rod(p, pivot + Vector3.LEFT * 0.12, pivot + Vector3.RIGHT * 0.12, 0.035, INK)
	Props._rod(p, top + Vector3(0, 0, -0.32), pivot, 0.04, PAINT)
	# Leave the underside open so the lid clears the peaches as it tilts.
	var rib := ProcMesh.box(Vector3(1.05 * tan(PI / sides), 0.32, 0.024))
	for k: int in sides:
		var a: float = k * TAU / sides
		var at := Vector3(0.52 * sin(a), 0.16, 0.52 + 0.52 * cos(a))
		Props._p(cover, rib, at, Props.STEEL, Vector3(0, rad_to_deg(a), 0))
	Props._p(cover, ProcMesh.cyl(0.53, 0.54, 0.036, sides), Vector3(0, 0.31, 0.52), INK)
	Props._p(cover, ProcMesh.cyl(0.09, 0.06, 0.11, sides), Vector3(0, 0.37, 0.52), Props.RED)
	_lid = _part(n, "Lid", cover, pivot)
	EggProps.collider(n, Vector3(1.6, 1.0, 1.05), AT + Vector3.UP * 0.49)


# North Shaft. The clerk's chalk marks count the loads in fives. The last drawing
# rides up between the guides while an iron weight comes down on the other side.
func _hoist(n: Node3D, p: Array) -> void:
	var board := AT + Vector3(0, 0.58, 0.19)
	Props._p(p, ProcMesh.box(Vector3(2.05, 1.22, 0.1)), board, Props.WOOD)
	Props._p(p, ProcMesh.box(Vector3(1.87, 1.04, 0.035)), board + Vector3.BACK * 0.06, INK)
	for group: int in 4:
		var start := board + Vector3(-0.8 + 0.44 * group, 0.14, 0.09)
		for k: int in 4:
			var a := start + Vector3.RIGHT * (0.084 * k)
			Props._rod(p, a, a + Vector3(0.02, 0.26, 0), 0.012, Props.CREAM)
		Props._rod(p, start + Vector3(-0.03, 0.05, 0.01), start + Vector3(0.31, 0.2, 0.01), 0.012, Props.CREAM)
	# The bell board records thirteen, six and four loads.
	for k: int in 3:
		var chalk := board + Vector3(-0.8 + 0.084 * k, -0.35, 0.09)
		Props._rod(p, chalk, chalk + Vector3(0.02, 0.26, 0), 0.012, Props.CREAM)
	for x: float in [-1.06, 1.06]:
		Props._rod(p, AT + Vector3(x, -0.08, 0), AT + Vector3(x, 2.94, 0), 0.075, Props.WOOD)
	Props._p(p, ProcMesh.box(Vector3(2.32, 0.14, 0.18)), AT + Vector3(0, 2.83, -0.1), PAINT)
	for x: float in [-0.16, 0.62]:
		Props._p(p, ProcMesh.cyl(0.12, 0.12, 0.09, _sides()), AT + Vector3(x, 2.8, 0.02), INK, Vector3(90, 0, 0))
		Props._p(p, ProcMesh.cyl(0.052, 0.052, 0.12, 6), AT + Vector3(x, 2.8, 0.04), BRASS, Vector3(90, 0, 0))
	Props._rod(p, AT + Vector3(-0.16, 2.92, 0.02), AT + Vector3(0.62, 2.92, 0.02), 0.016, Props.WOOD)
	for x: float in [-0.28, 0.74]:
		Props._rod(p, AT + Vector3(x, 0.16, 0.02), AT + Vector3(x, 2.8, 0.02), 0.016, Props.WOOD)
	EggProps.collider(n, Vector3(2.26, 1.2, 0.42), AT + Vector3(0, 0.58, 0.06))

	var face: Array = []
	Props._p(face, ProcMesh.cyl(0.31, 0.31, 0.06, _sides()), Vector3.ZERO, YELLOW, Vector3(90, 0, 0))
	for k: int in 11:
		var a: float = k * TAU / 11.0
		var dir := Vector3(sin(a), cos(a), 0)
		Props._rod(face, dir * 0.28, dir * (0.5 + 0.04 * (k % 3)), 0.033, BRASS)
	_sun = _part(n, "Sun", face, AT + Vector3(-0.28, 0.62, 0.06))
	var iron: Array = []
	Props._p(iron, ProcMesh.cyl(0.105, 0.135, 0.42, _sides()), Vector3.ZERO, INK)
	Props._p(iron, ProcMesh.cyl(0.13, 0.13, 0.06, _sides()), Vector3.ZERO, Props.RED)
	_weight = _part(n, "Weight", iron, AT + Vector3(0.74, 2.24, 0.02))

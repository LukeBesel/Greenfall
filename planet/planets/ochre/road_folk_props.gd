extends RefCounted
## What wants a lift on Ochre (planet/sites/road_folk_lifts.gd, data/planets/ochre/road_folk.json): a toy
## sailing boat in the desert and a weathervane down where no wind blows. Origin on the ground, front +Z.

const Shapes := preload("res://planet/sites/road_folk_props.gd")
const WOOD := Color(0.58, 0.40, 0.24)
const RED := Color(0.76, 0.24, 0.17)
const CREAM := Color(0.94, 0.89, 0.76)
const SEA := Color(0.18, 0.47, 0.60)
const IRON := Color(0.20, 0.21, 0.23)
const COPPER := Color(0.72, 0.42, 0.24)
const GREENED := Color(0.42, 0.62, 0.54)
const SUN := Color(0.90, 0.66, 0.26)


static func make(id: String, home: bool) -> Node3D:
	return _boat(home) if id == "boat" else _vane()


## home: the boat rocks as if it lay on the spring, the vane turns with every gust.
static func move(id: String, thing: Node3D, t: float, home: bool, calm: bool) -> void:
	if id == "boat":
		var body: Node3D = thing.get_node("Body")
		body.rotation = Vector3(0.05 * sin(t * 0.9), 0.0, 0.09 * sin(t * 1.4)) if home and not calm else Vector3.ZERO
	else:
		var arrow: Node3D = thing.get_node("Arrow")
		arrow.rotation.y = 0.5 + (1.1 * sin(t * 0.7) + 0.5 * sin(t * 1.9 + 1.0) if home and not calm else 0.0)


## Red below, cream above. Its sails are rolled up on the boom until there is water to be seen.
static func _boat(home: bool) -> Node3D:
	var n := Node3D.new()
	var parts: Array = [
		Shapes._p(ProcMesh.hemisphere(1.0, 20, 8), Vector3(0, 0.17, 0), RED, Vector3(180, 0, 0), Vector3(0.33, 0.12, 0.115)),
		Shapes._p(ProcMesh.cyl(1.0, 1.0, 1.0, 20), Vector3(0, 0.185, 0), CREAM, Vector3.ZERO, Vector3(0.335, 0.032, 0.12)),
		Shapes._p(ProcMesh.cyl(1.0, 1.0, 1.0, 20), Vector3(0, 0.204, 0), WOOD, Vector3.ZERO, Vector3(0.30, 0.01, 0.095)),
		Shapes._p(ProcMesh.rounded_box(Vector3(0.12, 0.06, 0.09), 0.015, 2), Vector3(-0.15, 0.235, 0), CREAM),
		Shapes._p(ProcMesh.cyl(0.009, 0.012, 0.66, 8), Vector3(0.03, 0.53, 0), WOOD.lightened(0.15)),
		Shapes._p(ProcMesh.cyl(0.007, 0.007, 0.29, 6), Vector3(-0.11, 0.30, 0), WOOD.lightened(0.15), Vector3(0, 0, 90)),
		Shapes._p(ProcMesh.box(Vector3(0.10, 0.045, 0.006)), Vector3(0.085, 0.835, 0), SEA)]
	if home:
		parts.append(Shapes._p(_sail(Vector2(0.26, 0.46), 1.0), Vector3(-0.11, 0.545, 0), CREAM))
		parts.append(Shapes._p(_sail(Vector2(0.20, 0.38), 0.0), Vector3(0.15, 0.46, 0), SEA.lightened(0.25)))
	else:
		parts.append(Shapes._p(ProcMesh.capsule(0.024, 0.27), Vector3(-0.115, 0.325, 0), CREAM, Vector3(0, 0, 90)))
	Shapes._node(n, "Body", parts, Vector3.ZERO, 0.55)
	var blocks: Array = []  # it was made to stand on a shelf
	for x: float in [-0.13, 0.13]:
		blocks.append(Shapes._p(ProcMesh.box(Vector3(0.045, 0.10, 0.17)), Vector3(x, 0.05, 0), WOOD.darkened(0.25)))
	Shapes._node(n, "Blocks", blocks, Vector3.ZERO, 0.85)
	return n


## A thin three-cornered cloth, its upright edge at the right (1) or the left (0).
static func _sail(size: Vector2, upright: float) -> PrismMesh:
	var m := PrismMesh.new()
	m.size = Vector3(size.x, size.y, 0.008)
	m.left_to_right = upright
	return m


## Copper gone green at the edges: a pole, four arms, and an arrow with the sun on it.
static func _vane() -> Node3D:
	var n := Node3D.new()
	var parts: Array = [
		Shapes._p(ProcMesh.cyl(0.15, 0.19, 0.06, 14), Vector3(0, 0.03, 0), IRON),
		Shapes._p(ProcMesh.cyl(0.016, 0.022, 0.80, 8), Vector3(0, 0.44, 0), IRON),
		Shapes._p(ProcMesh.sphere(0.04, 12, 8), Vector3(0, 0.60, 0), COPPER),
		Shapes._p(ProcMesh.sphere(0.028, 10, 6), Vector3(0, 0.845, 0), COPPER)]
	for k: int in 4:
		var a: float = PI * 0.5 * k + 0.35
		var out := Vector3(cos(a), 0, sin(a))
		parts.append(Shapes.rod(Vector3(0, 0.60, 0), Vector3(0, 0.60, 0) + out * 0.22, 0.008, IRON))
		parts.append(Shapes._p(ProcMesh.sphere(0.02, 8, 6), Vector3(0, 0.60, 0) + out * 0.225, GREENED))
	Shapes._node(n, "Pole", parts, Vector3.ZERO, 0.45, 0.35)
	var arrow: Array = [
		Shapes._p(ProcMesh.cyl(0.010, 0.010, 0.56, 8), Vector3.ZERO, COPPER, Vector3(0, 0, 90)),
		Shapes._p(_sail(Vector2(0.16, 0.13), 0.5), Vector3(0.33, 0, 0), COPPER, Vector3(0, 0, -90)),
		Shapes._p(ProcMesh.box(Vector3(0.13, 0.15, 0.008)), Vector3(-0.28, 0, 0), GREENED),
		Shapes._p(ProcMesh.cyl(0.075, 0.075, 0.014, 20), Vector3(0, 0.14, 0), SUN, Vector3(90, 0, 0))]
	for k: int in 8:
		var b: float = TAU * k / 8.0
		arrow.append(Shapes._p(ProcMesh.box(Vector3(0.05, 0.014, 0.008)), Vector3(cos(b) * 0.115, 0.14 + sin(b) * 0.115, 0), SUN, Vector3(0, 0, rad_to_deg(b))))
	Shapes._node(n, "Arrow", arrow, Vector3(0, 0.875, 0), 0.4, 0.4)
	return n

extends RefCounted
## What wants a lift on Tidewell (planet/sites/road_folk_lifts.gd, data/planets/tidewell/road_folk.json): an
## anchor without a ship and an old brass diving helmet. Origin on the ground, front +Z.

const Shapes := preload("res://planet/sites/road_folk_props.gd")
const IRON := Color(0.24, 0.29, 0.34)
const RUST := Color(0.58, 0.32, 0.19)
const ROPE := Color(0.84, 0.74, 0.54)
const RED := Color(0.80, 0.25, 0.17)
const BRASS := Color(0.84, 0.64, 0.28)
const COPPER := Color(0.70, 0.40, 0.23)
const GLASS := Color(0.07, 0.17, 0.20)
const WEED := Color(0.25, 0.44, 0.22)


static func make(id: String, home: bool) -> Node3D:
	return _anchor(home) if id == "anchor" else _helmet(home)


## home: the anchor flies a pennant, the helmet looks slowly from one end of the sea to the other.
static func move(id: String, thing: Node3D, t: float, home: bool, calm: bool) -> void:
	if not home:
		return
	if id == "anchor":
		var flag: Node3D = thing.get_node("Flag")
		flag.rotation.y = 0.2 + (0.4 * sin(t * 1.9) + 0.15 * sin(t * 4.3) if not calm else 0.0)
	else:
		var body: Node3D = thing.get_node("Body")
		body.rotation.y = 0.9 * sin(t * 0.35) if not calm else 0.0


## Upright in a coil of its own rope.
static func _anchor(home: bool) -> Node3D:
	var n := Node3D.new()
	var parts: Array = [
		Shapes.rod(Vector3(0, 0.10, 0), Vector3(0, 0.94, 0), 0.032, IRON),
		Shapes.rod(Vector3(-0.21, 0.80, 0), Vector3(0.21, 0.80, 0), 0.022, IRON),
		Shapes._p(ProcMesh.torus(0.045, 0.075, 18, 8), Vector3(0, 1.02, 0), RUST, Vector3(90, 0, 0))]
	for s: float in [-1.0, 1.0]:
		parts.append(Shapes._p(ProcMesh.sphere(0.036, 10, 6), Vector3(s * 0.21, 0.80, 0), RUST))
		parts.append(Shapes.rod(Vector3(0, 0.11, 0), Vector3(s * 0.15, 0.17, 0), 0.034, IRON))
		parts.append(Shapes.rod(Vector3(s * 0.15, 0.17, 0), Vector3(s * 0.23, 0.32, 0), 0.029, IRON))
		# The fluke: a broad point at the end of each arm.
		parts.append(Shapes._p(_point(Vector3(0.13, 0.16, 0.05)), Vector3(s * 0.24, 0.37, 0), RUST, Vector3(0, 0, s * -15.0)))
	Shapes._node(n, "Iron", parts, Vector3.ZERO, 0.6, 0.3)
	var coil: Array = []
	for k: int in 3:
		coil.append(Shapes._p(ProcMesh.torus(0.12 - 0.012 * k, 0.18 - 0.012 * k, 24, 8), Vector3(0.006 * (k % 2), 0.03 + 0.052 * k, 0), ROPE.darkened(0.05 * (k % 2))))
	Shapes._node(n, "Rope", coil, Vector3.ZERO, 0.95)
	if home:
		Shapes._node(n, "Flag", [
			Shapes._p(_point(Vector3(0.13, 0.28, 0.008)), Vector3(0.175, 0, 0), RED, Vector3(0, 0, -90))], Vector3(0, 0.89, 0), 0.8)
	return n


## A thin three-cornered piece, its point up.
static func _point(size: Vector3) -> PrismMesh:
	var m := PrismMesh.new()
	m.size = size
	return m


## Brass and copper, four round windows with nothing behind them. Weed still hangs on it while it waits.
static func _helmet(home: bool) -> Node3D:
	var n := Node3D.new()
	var mid := Vector3(0, 0.38, 0)
	var parts: Array = [
		Shapes._p(ProcMesh.cyl(0.24, 0.33, 0.14, 24), Vector3(0, 0.07, 0), COPPER),
		Shapes._p(ProcMesh.cyl(0.21, 0.21, 0.05, 24), Vector3(0, 0.16, 0), BRASS),
		Shapes._p(ProcMesh.sphere(0.25, 24, 14), mid, BRASS),
		Shapes._p(ProcMesh.cyl(0.03, 0.045, 0.07, 12), Vector3(0, 0.655, 0), COPPER),
		Shapes._p(ProcMesh.cyl(0.055, 0.055, 0.018, 12), Vector3(0, 0.695, 0), BRASS)]
	for k: int in 10:
		var a: float = TAU * k / 10.0
		parts.append(Shapes._p(ProcMesh.sphere(0.018, 8, 6), Vector3(cos(a) * 0.29, 0.085, sin(a) * 0.29), BRASS))
	for w: Array in [[0.0, 0.10], [90.0, 0.075], [-90.0, 0.075], [180.0, 0.075]]:
		var out := Vector3(sin(deg_to_rad(w[0])), 0, cos(deg_to_rad(w[0])))
		var r: float = w[1]
		var rim := mid + out * sqrt(0.25 * 0.25 - r * r)
		var turn := Vector3(90, w[0], 0)
		parts.append(Shapes._p(ProcMesh.cyl(r, r, 0.056, 20), rim, GLASS, turn))  # thick enough to hide the ball behind it
		parts.append(Shapes._p(ProcMesh.torus(r - 0.012, r + 0.022, 24, 8), rim + out * 0.012, COPPER, turn))
	for x: float in [-0.04, 0.0, 0.04]:  # bars before the front one
		parts.append(Shapes.rod(Vector3(x, 0.30, 0.262), Vector3(x, 0.46, 0.262), 0.006, BRASS))
	var body := Shapes._node(n, "Body", parts, Vector3.ZERO, 0.3 if home else 0.5, 0.45)
	if not home:
		var weed: Array = []
		for k: int in 4:
			var from := Vector3(0.10 + 0.035 * k, 0.60 - 0.035 * k, 0.05 + 0.02 * k)
			weed.append(Shapes.rod(from, from + Vector3(0.10 - 0.012 * k, -0.17 - 0.03 * (k % 2), 0.055), 0.011, WEED.lightened(0.08 * (k % 2))))
		Shapes._node(body, "Weed", weed, Vector3.ZERO, 0.9)
	return n

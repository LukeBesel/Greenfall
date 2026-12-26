extends RefCounted
## What wants a lift on Anvil (planet/sites/road_folk_lifts.gd, data/planets/anvil/road_folk.json): a workshop
## figure of nuts and bolts with a signal flag, and a fishing rod in a bucket. Origin on the ground, front +Z.

const Shapes := preload("res://planet/sites/road_folk_props.gd")
const STEEL := Color(0.62, 0.65, 0.68)
const DARK := Color(0.30, 0.32, 0.35)
const BRASS := Color(0.82, 0.62, 0.27)
const RED := Color(0.84, 0.22, 0.15)
const CREAM := Color(0.94, 0.90, 0.78)
const WOOD := Color(0.62, 0.42, 0.24)
const TIN := Color(0.52, 0.57, 0.60)
const WATER := Color(0.20, 0.52, 0.60)
const FLAG_DOWN: float = -1.9


static func make(id: String, home: bool) -> Node3D:
	return _bolts(home) if id == "bolts" else _rod(home)


## home: the figure lifts and lowers its flag for the trains, the float on the line swings over the bucket.
static func move(id: String, thing: Node3D, t: float, home: bool, calm: bool) -> void:
	if not home:
		return
	if id == "bolts":
		var arm: Node3D = thing.get_node("Arm")
		arm.rotation.z = -0.45 + 0.45 * sin(t * 1.3) if not calm else 0.0
	else:
		var line: Node3D = thing.get_node("Line")
		line.rotation.z = 0.10 * sin(t * 1.7) if not calm else 0.0


## No face: the head is a nut, the cap a washer with a bolt's head on it.
static func _bolts(home: bool) -> Node3D:
	var n := Node3D.new()
	var parts: Array = [
		Shapes._p(ProcMesh.cyl(0.12, 0.12, 0.08, 6), Vector3(0, 0.26, 0), DARK),
		Shapes._p(ProcMesh.cyl(0.15, 0.15, 0.022, 20), Vector3(0, 0.53, 0), STEEL),
		Shapes._p(ProcMesh.cyl(0.03, 0.03, 0.08, 10), Vector3(0, 0.57, 0), DARK),
		Shapes._p(ProcMesh.cyl(0.105, 0.105, 0.11, 6), Vector3(0, 0.655, 0), BRASS, Vector3(0, 30, 0)),
		Shapes._p(ProcMesh.cyl(0.135, 0.135, 0.014, 20), Vector3(0, 0.717, 0), DARK),
		Shapes._p(ProcMesh.cyl(0.075, 0.085, 0.06, 6), Vector3(0, 0.754, 0), RED)]
	_thread(parts, 0.0, 0.29, 0.52, 0.07)
	for s: float in [-1.0, 1.0]:
		parts.append(Shapes._p(ProcMesh.cyl(0.062, 0.062, 0.05, 6), Vector3(s * 0.075, 0.025, 0.01), DARK))
		_thread(parts, s * 0.075, 0.05, 0.23, 0.032)
	parts.append(Shapes.rod(Vector3(0.13, 0.52, 0), Vector3(0.21, 0.40, 0.02), 0.02, STEEL))
	parts.append(Shapes.rod(Vector3(0.21, 0.40, 0.02), Vector3(0.14, 0.28, 0.07), 0.02, STEEL))
	parts.append(Shapes._p(ProcMesh.cyl(0.034, 0.034, 0.03, 6), Vector3(0.14, 0.28, 0.07), BRASS))
	Shapes._node(n, "Body", parts, Vector3.ZERO, 0.4, 0.35)
	var arm := Shapes._node(n, "Arm", [
		Shapes.rod(Vector3.ZERO, Vector3(0.10, -0.03, 0.03), 0.02, STEEL),
		Shapes._p(ProcMesh.cyl(0.034, 0.034, 0.03, 6), Vector3(0.10, -0.03, 0.03), BRASS),
		Shapes.rod(Vector3(0.10, -0.11, 0.03), Vector3(0.10, 0.29, 0.03), 0.009, WOOD),
		Shapes._p(ProcMesh.box(Vector3(0.16, 0.11, 0.008)), Vector3(0.185, 0.235, 0.03), RED),
		Shapes._p(ProcMesh.box(Vector3(0.16, 0.03, 0.010)), Vector3(0.185, 0.235, 0.03), CREAM)], Vector3(-0.14, 0.52, 0), 0.5)
	arm.rotation = Vector3(0, PI, 0.0 if home else FLAG_DOWN)  # on the side away from its sign
	return n


## A bolt's thread standing at x, from y0 to y1.
static func _thread(parts: Array, x: float, y0: float, y1: float, r: float) -> void:
	parts.append(Shapes._p(ProcMesh.cyl(r, r, y1 - y0, 12), Vector3(x, (y0 + y1) * 0.5, 0), STEEL.darkened(0.25)))
	var turns: int = int((y1 - y0) / 0.026)
	for k: int in turns:
		parts.append(Shapes._p(ProcMesh.cyl(r + 0.004, r + 0.010, 0.012, 12), Vector3(x, y0 + (k + 0.5) * (y1 - y0) / turns, 0), STEEL))


## Stood in a tin bucket. There is water in the bucket once it is where it wants to be.
static func _rod(home: bool) -> Node3D:
	var n := Node3D.new()
	var parts: Array = [
		Shapes._p(ProcMesh.cyl(0.155, 0.12, 0.24, 20), Vector3(0.10, 0.12, 0), TIN),
		Shapes._p(ProcMesh.torus(0.148, 0.166, 24, 6), Vector3(0.10, 0.24, 0), TIN.lightened(0.15)),
		Shapes._p(ProcMesh.torus(0.134, 0.150, 24, 6), Vector3(0.10, 0.14, 0), TIN.darkened(0.2)),
		Shapes._p(ProcMesh.cyl(0.146, 0.146, 0.008, 20), Vector3(0.10, 0.238, 0), WATER if home else DARK.darkened(0.4)),
		# It leans away from its sign.
		Shapes.rod(Vector3(0.12, 0.10, 0), Vector3(0.04, 0.46, 0), 0.022, WOOD),
		Shapes.rod(Vector3(0.04, 0.46, 0), Vector3(-0.06, 0.82, 0), 0.012, RED),
		Shapes.rod(Vector3(-0.06, 0.82, 0), Vector3(-0.17, 1.02, 0), 0.008, RED),
		Shapes.rod(Vector3(-0.17, 1.02, 0), Vector3(-0.30, 1.10, 0), 0.005, RED),
		Shapes._p(ProcMesh.cyl(0.026, 0.026, 0.02, 12), Vector3(0.04, 0.46, 0), BRASS, Vector3(0, 0, 15)),
		Shapes._p(ProcMesh.cyl(0.05, 0.05, 0.045, 18), Vector3(0.055, 0.39, 0.04), BRASS, Vector3(90, 0, 0)),
		Shapes.rod(Vector3(0.055, 0.39, 0.07), Vector3(0.095, 0.42, 0.07), 0.007, DARK)]
	Shapes._node(n, "Rod", parts, Vector3.ZERO, 0.45, 0.2)
	Shapes._node(n, "Line", [
		Shapes.rod(Vector3.ZERO, Vector3(0, -0.46, 0), 0.0035, CREAM),
		Shapes._p(ProcMesh.sphere(0.036, 14, 8), Vector3(0, -0.50, 0), CREAM),
		Shapes._p(ProcMesh.hemisphere(0.0375, 14, 6), Vector3(0, -0.50, 0), RED),
		Shapes.rod(Vector3(0, -0.47, 0), Vector3(0, -0.44, 0), 0.007, DARK)], Vector3(-0.30, 1.10, 0), 0.4)
	return n

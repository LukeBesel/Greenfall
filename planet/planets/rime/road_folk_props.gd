extends RefCounted
## What wants a lift on Rime (planet/sites/road_folk_lifts.gd, data/planets/rime/road_folk.json): a beach ball
## that went flat in the cold and a tired snow shovel. Origin on the ground, front +Z.

const Shapes := preload("res://planet/sites/road_folk_props.gd")
const CREAM := Color(0.95, 0.92, 0.84)
const RED := Color(0.86, 0.27, 0.19)
const YELLOW := Color(0.95, 0.75, 0.24)
const BLUE := Color(0.16, 0.50, 0.70)
const WOOD := Color(0.60, 0.42, 0.25)
const DARK := Color(0.17, 0.18, 0.20)
const ORANGE := Color(0.90, 0.45, 0.14)
const SNOW := Color(0.93, 0.96, 0.99)
const CLAY := Color(0.72, 0.38, 0.24)
const SOIL := Color(0.21, 0.14, 0.10)
const BALL_R: float = 0.30
## What the cold left of its height.
const FLAT: float = 0.64


static func make(id: String, home: bool) -> Node3D:
	return _ball(home) if id == "ball" else _shovel(home)


## home: the ball rolls a little to and fro, the shovel sways in its pot like a flower.
static func move(id: String, thing: Node3D, t: float, home: bool, calm: bool) -> void:
	if not home:
		return
	var body: Node3D = thing.get_node("Body")
	if id == "ball":
		var a: float = 0.22 * sin(t * 0.8) if not calm else 0.0
		body.rotation.z = -a
		body.position.x = a * BALL_R
	else:
		body.rotation.z = 0.05 * sin(t * 0.9) if not calm else 0.0


static func _ball(home: bool) -> Node3D:
	var n := Node3D.new()
	var high: float = 1.0 if home else FLAT
	var lean := Vector3(38, 0, -16)
	var squash := Vector3(1.0 if home else 1.06, high, 1.0 if home else 1.06)
	var skin := ProcMesh.part(_gores(BALL_R, [RED, CREAM, YELLOW, CREAM, BLUE, CREAM]), ProcMesh.xf(Vector3.ZERO, lean, squash))
	skin["keep_colors"] = true
	var parts: Array = [skin]
	var pole := Basis.from_euler(lean * (PI / 180.0)).y  # a white button at each end
	for s: float in [-1.0, 1.0]:
		parts.append(Shapes._p(ProcMesh.sphere(0.05, 12, 6), pole * s * (BALL_R - 0.043) * squash, CREAM, Vector3.ZERO, Vector3(1, high, 1)))
	Shapes._node(n, "Body", parts, Vector3(0, BALL_R * high, 0), 0.35)
	return n


## A ball sewn from strips of different colours, their edges sharp.
static func _gores(r: float, cols: Array) -> Mesh:
	var from: Array = MeshData.plain(ProcMesh.sphere(r, 24, 12), 0)
	var pts: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = from[Mesh.ARRAY_NORMAL]
	var tris: PackedInt32Array = from[Mesh.ARRAY_INDEX]
	var out_p := PackedVector3Array()
	var out_n := PackedVector3Array()
	var out_c := PackedColorArray()
	for t: int in range(0, tris.size(), 3):
		var mid := pts[tris[t]] + pts[tris[t + 1]] + pts[tris[t + 2]]
		var strip: int = int(fposmod(atan2(mid.z, mid.x), TAU) / TAU * cols.size()) % cols.size()
		for k: int in 3:
			out_p.append(pts[tris[t + k]])
			out_n.append(nor[tris[t + k]])
			out_c.append(cols[strip])
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = out_p
	out[Mesh.ARRAY_NORMAL] = out_n
	out[Mesh.ARRAY_COLOR] = out_c
	return MeshData.of(out)


## Waiting: its blade in the snow. At home: handle first in a flowerpot, the blade on top like a blossom.
static func _shovel(home: bool) -> Node3D:
	var n := Node3D.new()
	var parts: Array = [
		Shapes.rod(Vector3(0, 0.30, -0.01), Vector3(0, 0.92, -0.01), 0.018, WOOD),
		Shapes.rod(Vector3(0, 0.92, -0.01), Vector3(-0.07, 1.0, -0.01), 0.014, DARK),
		Shapes.rod(Vector3(0, 0.92, -0.01), Vector3(0.07, 1.0, -0.01), 0.014, DARK),
		Shapes.rod(Vector3(-0.07, 1.0, -0.01), Vector3(0.07, 1.0, -0.01), 0.018, DARK),
		Shapes._p(ProcMesh.box(Vector3(0.42, 0.13, 0.014)), Vector3(0, 0.085, 0.022), ORANGE, Vector3(16, 0, 0)),
		Shapes._p(ProcMesh.box(Vector3(0.42, 0.14, 0.014)), Vector3(0, 0.215, 0.0), ORANGE),
		Shapes._p(ProcMesh.box(Vector3(0.42, 0.11, 0.014)), Vector3(0, 0.33, 0.016), ORANGE, Vector3(-18, 0, 0)),
		Shapes._p(ProcMesh.box(Vector3(0.43, 0.022, 0.018)), Vector3(0, 0.022, 0.040), DARK, Vector3(16, 0, 0))]
	for x: float in [-0.12, 0.0, 0.12]:  # the ribs that stiffen it
		parts.append(Shapes._p(ProcMesh.box(Vector3(0.016, 0.20, 0.016)), Vector3(x, 0.20, -0.012), ORANGE.darkened(0.2)))
	if not home:
		Shapes._node(n, "Body", parts, Vector3.ZERO, 0.5)
		Shapes._node(n, "Snow", [
			Shapes._p(ProcMesh.hemisphere(1.0, 16, 6), Vector3(0, 0.0, 0.0), SNOW, Vector3.ZERO, Vector3(0.30, 0.11, 0.20)),
			Shapes._p(ProcMesh.sphere(1.0, 12, 8), Vector3(-0.05, 0.19, 0.045), SNOW, Vector3.ZERO, Vector3(0.13, 0.085, 0.05)),
			Shapes._p(ProcMesh.sphere(1.0, 12, 8), Vector3(0.09, 0.15, 0.05), SNOW, Vector3.ZERO, Vector3(0.09, 0.065, 0.05))], Vector3.ZERO, 0.95)
		return n
	Shapes._node(n, "Pot", [
		Shapes._p(ProcMesh.cyl(0.15, 0.11, 0.19, 18), Vector3(0, 0.095, 0), CLAY),
		Shapes._p(ProcMesh.cyl(0.17, 0.165, 0.05, 18), Vector3(0, 0.205, 0), CLAY.lightened(0.08)),
		Shapes._p(ProcMesh.cyl(0.145, 0.145, 0.01, 18), Vector3(0, 0.228, 0), SOIL)], Vector3.ZERO, 0.9)
	var body := Node3D.new()  # it sways from where it is planted
	body.name = "Body"
	body.position = Vector3(0, 0.20, 0)
	n.add_child(body)
	var blade := Shapes._node(body, "Blade", parts, Vector3(0, 0.93, 0), 0.5)
	blade.rotation.z = PI
	return n

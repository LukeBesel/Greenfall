class_name LumiProps
extends Node3D
## What Lumi dances with: bits of trash out of the same models that lie about on the planets. They are
## only for show. Nothing is taken from the ground, sold or left behind: a prop swells up in his claws
## when a step needs it and shrinks away with the step.
## guitar: a fuel can, a plank and a crushed tin (or a wet floor sign, or a computer keyboard);
## partner: a wet floor sign; shakers: two rusty cans; mic: a spray can; baton: a bit of rod.

const GUITARS := 3
const POP_S := 0.22

var kind: String = ""
var _amt: float = 0.0
var _want: String = ""
var _guitar: int = -1
var _items: Array[Node3D] = []   # what is shown, [2nd one: in the left claw]
var _wood: StandardMaterial3D


## The prop for this step ("" = none). A different one waits until the old one is gone.
func ask(want: String) -> void:
	_want = want


func empty() -> bool:
	return kind == ""


## `model`: whose claws. Called every frame while he dances and until the last prop is gone.
func tick(delta: float, model: PatchModel) -> void:
	_amt = move_toward(_amt, 1.0 if kind == _want and kind != "" else 0.0, delta / POP_S)
	if kind != _want and _amt <= 0.0:
		_clear()
		if _want != "":
			_make(_want)
	if kind == "":
		return
	var e := _amt * (2.0 - _amt)
	e *= 1.0 + 0.35 * sin(PI * _amt)  # a little too big for a moment
	for i: int in _items.size():
		var item := _items[i]
		var at: Transform3D = item.get_meta("rest")
		match kind:
			"shakers", "mic", "baton":
				at = global_transform.affine_inverse() * model.grip(i == 0) * at
		item.transform = at * Transform3D(Basis.from_scale(Vector3.ONE * maxf(e, 0.001)), Vector3.ZERO)


func _clear() -> void:
	for n: Node3D in _items:
		n.queue_free()
	_items.clear()
	kind = ""


func _make(want: String) -> void:
	kind = want
	match want:
		"guitar":
			_guitar = (_guitar + 1) % GUITARS
			# Low on his right, the neck up and out to his left claw.
			var lie := Basis(Vector3(0, 0, 1), deg_to_rad(-19.0)) * Basis(Vector3(0, 1, 0), deg_to_rad(-3.0))
			_items = [_hang(_make_guitar(_guitar), Transform3D(lie, Vector3(0.13, 0.36, -0.275)))]
		"partner":
			_items = [_hang(_trash("WetFloorSign_01", Vector3.ONE * 0.95), Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 0.1, -0.44)))]
		"shakers":
			var tilt := Basis(Vector3.RIGHT, deg_to_rad(-70.0))
			_items = [_hang(_trash("can_rusted", Vector3.ONE * 0.95, true), Transform3D(tilt, Vector3(0, 0, -0.05))),
				_hang(_trash("can_rusted", Vector3.ONE * 0.95, true), Transform3D(tilt, Vector3(0, 0, -0.05)))]
		"mic":
			_items = [_hang(_trash("lubricant_spray", Vector3(1.35, 1.25, 1.35), true), Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-35.0)), Vector3(0, 0.04, -0.06)))]
		"baton":
			var rod := Node3D.new()
			_bar(rod, Vector3(0.012, 0.012, 0.3), Vector3(0, 0, -0.15), Mats.metal("steel"))
			_items = [_hang(rod, Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0, 0, -0.05)))]


func _hang(n: Node3D, rest: Transform3D) -> Node3D:
	n.set_meta("rest", rest)
	n.transform = rest * Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3.ZERO)
	add_child(n)
	return n


## A model out of the trash, standing on its foot at the holder's origin (or held by its middle).
func _trash(id: String, size: Vector3, by_middle: bool = false) -> Node3D:
	var n := Node3D.new()
	var m := MeshInstance3D.new()
	m.mesh = AssetLib.model_mesh_lite(id, 1500)
	var box := m.mesh.get_aabb()
	var c := box.get_center()
	m.scale = size
	m.position = -Vector3(c.x, c.y if by_middle else box.position.y, c.z) * size
	n.add_child(m)
	return n


func _bar(parent: Node3D, size: Vector3, at: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	m.mesh = ProcMesh.box(size)
	m.material_override = mat
	m.position = at
	parent.add_child(m)


## Lies along X: the body at the origin, the neck toward -X (his left), the strings facing -Z.
func _make_guitar(which: int) -> Node3D:
	var g := Node3D.new()
	if which == 2:
		var keys := MeshInstance3D.new()
		keys.mesh = JunkLooks.kit_mesh("keyboard", 0)
		if keys.mesh:
			var box := keys.mesh.get_aabb()
			var k := 0.78 / maxf(box.size.x, box.size.z)
			var b := Basis(Vector3.RIGHT, -PI * 0.5)
			if box.size.z > box.size.x:
				b = b * Basis(Vector3.UP, PI * 0.5)
			b = b.scaled(Vector3.ONE * k)
			keys.transform = Transform3D(b, Vector3(-0.2, 0, -0.01) - b * box.get_center())
			g.add_child(keys)
			return g
	if _wood == null:
		_wood = StandardMaterial3D.new()
		_wood.albedo_color = Color(0.3, 0.2, 0.12)
		_wood.roughness = 0.8
	var body := _trash("WetFloorSign_01" if which == 1 else "metal_jerrycan", Vector3(0.75, 0.62, 0.2) if which == 1 else Vector3(0.68, 0.72, 0.42), true)
	body.rotation.z = PI * 0.5
	g.add_child(body)
	var steel := Mats.metal("steel")
	_bar(g, Vector3(0.52, 0.042, 0.026), Vector3(-0.36, 0, -0.03), _wood)
	for i: int in 5:
		_bar(g, Vector3(0.006, 0.044, 0.004), Vector3(-0.2 - 0.085 * i, 0, -0.045), steel)
	for i: int in 3:
		_bar(g, Vector3(0.7, 0.003, 0.003), Vector3(-0.27, -0.012 + 0.012 * i, -0.05), steel)
	_bar(g, Vector3(0.025, 0.06, 0.02), Vector3(0.09, 0, -0.045), steel)
	var head := _trash("can_rusted", Vector3(0.6, 0.75, 0.4), true)
	head.position = Vector3(-0.65, 0, -0.02)
	head.rotation.z = PI * 0.5
	g.add_child(head)
	return g

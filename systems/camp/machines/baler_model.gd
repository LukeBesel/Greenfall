class_name BalerModel
extends RefCounted
## The Auto-baler's model (assets/yard/baler.glb, tools/yard_build/machines/baler.py): the fixed
## press, the press head and the safety gate as three parts, mounted by automation/auto_baler.gd
## under the same nodes the old code-built model used ("Body", "Platen/Head", "Gate/Bars").
## The baler only stands once it is built, so its lamps are lit from the start.

const GLB: String = "res://assets/yard/baler.glb"
## How far away (m) the near meshes are drawn: it is 4.3 m tall, a little more than a bench.
const NEAR_M: float = 40.0
## Where the picture sign hangs: on the stub over the gate's guide frame (the old model's spot).
const SIGN_Y: float = 4.17
const SIGN_Z: float = 0.55


## Everything that stands still, with the picture sign as a small kit node of its own.
static func body(parent: Node3D) -> MeshInstance3D:
	var node := _part(parent, "Body")
	var d: Dictionary = MachineArt.sign_def("baler")
	if bool(d.get("show", true)):
		var k := YardArt.Kit.new()
		MachineArt.put_sign(k, "baler", Vector3(0, SIGN_Y + float(d.get("size", MachineArt.SIGN_BASE)) * 0.5, SIGN_Z), Vector3.ZERO, true)
		var sign := k.mi(0.15, "Sign")
		node.add_child(sign)
		YardArt.set_powered(sign, true)
	return node


## The press head (origin: its underside), under the game's "Platen" node.
static func head(platen: Node3D) -> MeshInstance3D:
	return _part(platen, "Head")


## The safety gate, under the game's "Gate" node.
static func bars(gate: Node3D) -> MeshInstance3D:
	return _part(gate, "Bars")


static func _part(parent: Node3D, part: String) -> MeshInstance3D:
	var node := YardModels.machine(parent, GLB, part, NEAR_M)
	YardArt.set_powered(node, true)
	return node

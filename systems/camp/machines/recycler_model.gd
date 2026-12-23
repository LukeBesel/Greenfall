class_name RecyclerModel
extends RefCounted
## The Recycler's model (automation/recycler.gd): tools/yard_build/machines/recycler.py, mounted with
## YardModels.machine. Two parts: "Body" (everything that stands still) and "Drum" (one shredder
## drum round its own axis, along X). Looks only: the game's colliders, lights, glow window, beacon
## and ingots stay Recycler's.

const GLB: String = "res://assets/yard/recycler.glb"
## Where the picture sign's centre sits above its stalk (the stalk's top is at 1.6 m).
const SIGN_FOOT := Vector3(-0.2, 1.6, -0.8)


## The standing machine under `parent`, lit (a Recycler stands only once it is built), with the
## round picture sign on its stalk. The node is named "Body".
static func body(parent: Node3D) -> MeshInstance3D:
	var node := YardModels.machine(parent, GLB, "Body")
	var k := YardArt.Kit.new()
	var r: float = float(MachineArt.sign_def("recycler").get("size", MachineArt.SIGN_BASE)) * 0.5
	MachineArt.put_sign(k, "recycler", SIGN_FOOT + Vector3(0, r, 0), Vector3.ZERO, true)
	var sign_mi: MeshInstance3D = k.mi(0.15, "Sign")
	sign_mi.visibility_range_end = YardModels.MACHINE_NEAR_M
	node.add_child(sign_mi)
	YardArt.set_powered(node, true)
	return node


## One shredder drum under its pivot (the pivot turns round X). `turned`: half round its upright
## axis, so the two drums' cutters pass between each other and both bite downward.
static func drum(pivot: Node3D, turned: bool) -> MeshInstance3D:
	var node := YardModels.machine(pivot, GLB, "Drum")
	if turned:
		node.rotation.y = PI
	return node

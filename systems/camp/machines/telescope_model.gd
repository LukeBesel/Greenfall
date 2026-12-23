class_name TelescopeModel
extends RefCounted
## The Telescope's model (automation/telescope.gd): tools/yard_build/machines/telescope.py, mounted
## with YardModels.machine. Five parts: "Body" (everything that stands still), "DomeRing" (turns
## with the dome), "Shell" (one dome half round its hinge, mounted twice), "Lift" (the fork and the
## column, which rise with the tube) and "Tube" (the refractor round its pivot). Looks only: the
## solid, the label, the anchor and the motion stay Telescope's.

const GLB: String = "res://assets/yard/telescope.glb"
## How far away (m) the near meshes are drawn: a 3.1 m building, a little more than a machine.
const NEAR_M: float = 45.0
## Where the parts turn, in the model's frame (the same as in telescope.py).
const DOME_AT := Vector3(0, 1.53, 0)
const HINGE_X: float = 1.6
const PIVOT_AT := Vector3(0, 1.7, 0)


## Everything that stands still. The observatory only stands once it is built: its lamps are lit.
static func body(model: Node3D) -> MeshInstance3D:
	return _part(model, "Body")


## The ring under the dome, under the game's "Dome" node (it turns with the dome).
static func ring(dome: Node3D) -> MeshInstance3D:
	return _part(dome, "DomeRing")


## One dome half under its hinge node. `right`: the half on the +X side (the same mesh, turned half round).
static func shell(hinge: Node3D, right: bool) -> MeshInstance3D:
	var node := _part(hinge, "Shell")
	if right:
		node.rotation.y = PI
	return node


## The fork and the rising column, under a node at the tube's pivot that rises but does not tilt.
static func lift(at: Node3D) -> MeshInstance3D:
	return _part(at, "Lift")


## The refractor under the tube's pivot node.
static func tube(pivot: Node3D) -> MeshInstance3D:
	return _part(pivot, "Tube")


static func _part(parent: Node3D, part: String) -> MeshInstance3D:
	var node := YardModels.machine(parent, GLB, part, NEAR_M)
	YardArt.set_powered(node, true)
	return node

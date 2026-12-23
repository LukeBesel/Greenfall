class_name DepotPadModel
extends RefCounted
## The depot's weigh plate, scale post and dial hand (automation/depot.gd):
## tools/yard_build/machines/depot_pad.py, mounted with YardModels.machine. Looks only: the green
## deposit border, the post's solid, the "kg" label, the hand's swing and the lamp's power stay the
## game's (Depot, YardArt).

const GLB: String = "res://assets/yard/depot_pad.glb"
## The plate in the file is built for this radius (Depot.PAD_RADIUS); half its side is 0.95 of it.
const RADIUS: float = 1.7
## The dial's centre above the post's foot (YardArt.SCALE_DIAL_Y) and the small light over it.
const DIAL_Y: float = 1.45
const LIGHT_AT := Vector3(0, DIAL_Y + 0.42, 0.1)


## The weigh plate under `parent`, with the game's green deposit border on it, as YardArt.depot_pad.
static func plate(parent: Node3D, radius: float = RADIUS) -> MeshInstance3D:
	var node := YardModels.machine(parent, GLB, "Plate")
	var k: float = radius / RADIUS
	node.scale = Vector3(k, 1.0, k)
	var rim: MeshInstance3D = YardArt._deposit_border(radius * 1.9)
	rim.scale = Vector3(rim.scale.x / k, 1.0, rim.scale.z / k)
	node.add_child(rim)
	return node


## The scale post (origin at its foot, the dial facing +Z) with its amber lamp's light, dark until
## YardArt.set_powered(post, true).
static func scale_post(parent: Node3D) -> MeshInstance3D:
	var node := YardModels.machine(parent, GLB, "ScalePost")
	YardArt.kit_light(node, LIGHT_AT, YardArt.AMBER, 0.35, 1.6)
	return node


## The dial's hand, its origin on the pivot: the game turns it round Z.
static func needle(parent: Node3D) -> MeshInstance3D:
	return YardModels.machine(parent, GLB, "Needle")

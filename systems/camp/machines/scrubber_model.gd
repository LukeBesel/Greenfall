class_name ScrubberModel
extends RefCounted
## The Air Scrubber's model (the "air_scrubber" build, automation/hub.gd): assets/yard/scrubber.glb,
## built by tools/yard_build/machines/scrubber.py, mounted with YardModels.machine. Two parts:
## "Scrubber" (everything that stands still) and "Fan" (the rotor in the shroud on top, its shaft
## upright). Looks only: where a unit stands, its drop-in, the fan's pivot and its turning stay Hub's.

const GLB: String = "res://assets/yard/scrubber.glb"
## The fan's pivot over a unit's origin (Hub puts its fan node here).
const FAN_AT := Vector3(0, 1.95, 0)
## The small light in front of the control box's pilot lamp (where the old model had its light).
const LIGHT_AT := Vector3(0, 1.4, 0.9)


## The unit under `unit` (Hub's own node: it keeps its place and drop-in and draws nothing itself).
## Dark until YardArt.set_powered(unit, true).
static func mount(unit: MeshInstance3D) -> MeshInstance3D:
	var node := unit.get_node_or_null("Scrubber") as MeshInstance3D
	if node:
		return node
	unit.mesh = null
	unit.material_override = null
	node = YardModels.machine(unit, GLB, "Scrubber")
	YardArt.kit_light(node, LIGHT_AT, YardArt.AMBER, 0.2, 1.4)
	return node


## The rotor under Hub's fan pivot. The pivot lies on its back (rotation.x = -PI/2) and turns round
## its own Z, which is the world's upright: the rotor is stood back up inside it.
static func fan(pivot: Node3D) -> MeshInstance3D:
	var node := YardModels.machine(pivot, GLB, "Fan")
	node.rotation.x = PI * 0.5
	return node


## A whole unit on its own, lit, its rotor in place (the lineup and the shop's picture).
static func standalone() -> Node3D:
	var root := MeshInstance3D.new()
	root.name = "ScrubberUnit"
	mount(root)
	var pivot := Node3D.new()
	pivot.name = "FanPivot"
	pivot.position = FAN_AT
	pivot.rotation.x = -PI * 0.5
	root.add_child(pivot)
	fan(pivot)
	YardArt.set_powered(root, true)
	return root

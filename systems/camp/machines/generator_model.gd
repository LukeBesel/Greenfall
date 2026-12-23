class_name GeneratorModel
extends RefCounted
## The yard's generator (the "generator" build): assets/yard/generator.glb, built by
## tools/yard_build/machines/generator.py, mounted with YardModels.machine under the node the yard
## made for it (YardArt.dress_board). One part, "Generator": it only stands once it is built, and
## built means running. Looks only: the node, its place, its solid and when it shows stay the yard's.

const GLB: String = "res://assets/yard/generator.glb"
## The small status light in front of the control box's pilot lamp (where the old model had it).
const LIGHT_AT := Vector3(-0.8, 0.62, -0.1)


## The diesel set under `gen` (the yard's own node: it keeps its name, place and children and draws
## nothing itself). Dark until YardArt.set_powered(gen, true).
static func mount(gen: MeshInstance3D) -> MeshInstance3D:
	var node := gen.get_node_or_null("Generator") as MeshInstance3D
	if node:
		return node
	gen.mesh = null
	gen.material_override = null
	node = YardModels.machine(gen, GLB, "Generator")
	YardArt.kit_light(node, LIGHT_AT, YardArt.AMBER, 0.25, 0.9)
	return node

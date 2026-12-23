class_name RadioStandModel
extends RefCounted
## The CD player stand (systems/extras/radio.gd; the yard's "radio" build in planet/sites/yard_site.gd):
## assets/yard/radio_stand.glb, built by tools/yard_build/machines/radio_stand.py, mounted with
## YardModels.machine. One part, "Stand": the console the boombox stands on (top at y 0.7, front +X)
## and a speaker each side. Looks only: the radio, its place, its solid, its sounds and when it shows
## stay their owners'.

const GLB: String = "res://assets/yard/radio_stand.glb"
## The small glow in front of the deck's display (where the old model had its light).
const LIGHT_AT := Vector3(0.5, 0.55, -0.1)


## The stand under `parent`, as a node named "Stand". Dark until YardArt.set_powered(node, true).
static func mount(parent: Node3D) -> MeshInstance3D:
	var node := YardModels.machine(parent, GLB, "Stand")
	YardArt.kit_light(node, LIGHT_AT, YardArt.AMBER, 0.2, 1.0)
	return node

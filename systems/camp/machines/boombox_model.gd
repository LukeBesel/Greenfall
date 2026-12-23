class_name BoomboxModel
extends RefCounted
## The CD player on the music stand (systems/extras/radio.gd, the radio the player builds):
## assets/yard/boombox.glb, built by tools/yard_build/machines/boombox.py, mounted with
## YardModels.machine. Two parts: "Boombox" (the set: front +X, origin under its middle) and "Cone"
## (one driver at its own centre; Radio mounts it under each of its two speaker nodes and swells
## those with the beat). Looks only: the songs, the glowing strip and the beat stay Radio's.

const GLB: String = "res://assets/yard/boombox.glb"
const W: float = 0.78
const H: float = 0.38
const D: float = 0.26
## Where the two drivers sit on the set (Radio's speaker nodes), and the glowing strip's place.
const CONE_AT := Vector3(D * 0.5 + 0.012, H * 0.47, W * 0.31)
const DIAL_AT := Vector3(D * 0.5 + 0.012, H * 0.2, 0)
const DIAL_SIZE := Vector3(0.006, 0.035, 0.16)
## The strip's colour: the family's warm amber (the old one was cyan).
const DIAL_COLOR := Color(1.0, 0.62, 0.22)


## The set under `parent` (Radio's "_set"), lit.
static func body(parent: Node3D) -> MeshInstance3D:
	var node := YardModels.machine(parent, GLB, "Boombox")
	YardArt.set_powered(node, true)
	return node


## One driver under a speaker node.
static func cone(parent: Node3D) -> MeshInstance3D:
	return YardModels.machine(parent, GLB, "Cone")

class_name ShelterModel
extends RefCounted
## The lean-to over the landing yard's workbench (assets/yard/shelter.glb, built by
## tools/yard_build/machines/shelter.py). YardArt.dress_board mounts it on the nodes the yard makes
## (planet/sites/yard_site.gd, tools/yard_lineup.gd): Camp shows and hides those, and their
## colliders stay as they were. The posts, roof and back wall are one mesh under "frame"; the "roof"
## and "back" nodes keep their place (the back wall's body hangs under "back") and draw nothing.

const PATH: String = "res://assets/yard/shelter.glb"
const NEAR_M: float = 40.0
## Part of the file -> the yard's node that holds it.
const PARTS: Dictionary = {"Shelter": "frame", "ShelterSide": "side", "ShelterBulb": "bulb"}


## Puts the shelter's parts under the yard's nodes in `bits` (frame, side, bulb: any may be missing).
## Old-town work that stood before Lumi came: its lamps are lit whenever it shows.
static func mount(bits: Dictionary) -> void:
	await YardModels.fetch(PATH)
	for part: String in PARTS:
		var holder := bits.get(PARTS[part]) as Node3D
		if holder == null or holder.has_node(part):
			continue
		var node := YardModels.machine(holder, PATH, part, NEAR_M)
		if part == "ShelterBulb":
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # under the roof: its shadow is not seen
		YardArt.set_powered(node, true)

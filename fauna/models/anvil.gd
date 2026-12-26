extends RefCounted
## Anvil's own animal meshes, sculpted and painted by art/models/fauna/sculpt/anvil.py (the marked lizard:
## reptiles.py). The goat and its kid are skinned (cervids.py, on build_anvil_goat.py's bones) and not in this list.

const IDS: Array[String] = ["kestrel", "kestrel_fly", "jackdaw", "jackdaw_fly", "works_bat", "lantern_moth", "anvil_hare", "slag_toad", "lizard_marked"]


static func build(_id: String) -> Mesh:
	return null  # art/models/fauna/<id>_skin.glb

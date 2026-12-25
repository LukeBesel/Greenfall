extends RefCounted
## Anvil's own animal meshes, all sculpted in Blender (art/models/fauna/build_anvil.py). The goat and its
## kid are skinned (art/models/fauna/anvil_goat.glb, build_anvil_goat.py) and not in this list.

const IDS: Array[String] = ["kestrel", "kestrel_fly", "jackdaw", "jackdaw_fly", "works_bat", "lantern_moth", "anvil_hare", "slag_toad"]


static func build(_id: String) -> Mesh:
	return null  # art/models/fauna/<id>_parts.glb

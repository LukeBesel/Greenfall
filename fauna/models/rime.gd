extends RefCounted
## Rime's own animals, all sculpted: art/models/fauna/<id>_parts.glb, built in Blender by
## art/models/fauna/build_rime.py. Made ahead into built_rime.res: tools/bake_fauna.gd -- rime.
## _sit is the pose of a hare that looks round and of a ptarmigan asleep in its feathers.

const IDS: Array[String] = ["penguin", "penguin_chick", "snow_hare", "snow_hare_sit", "ptarmigan", "ptarmigan_fly", "ptarmigan_sit"]


static func build(_id: String) -> Mesh:
	return null

extends RefCounted
## Ochre's own animal models (data/planets/ochre/fauna.json). All of them are sculpted in Blender
## (art/models/fauna/build_ochre.py): the parts files are put together by FaunaModels.sculpted(). The
## gazelle is a skinned model (art/models/fauna/gazelle.glb), so it is not in this list.

const IDS: Array[String] = ["jerboa", "sandgrouse", "sandgrouse_fly", "tortoise", "tortoise_tuck", "kite_fly"]


static func build(_id: String) -> Mesh:
	return null

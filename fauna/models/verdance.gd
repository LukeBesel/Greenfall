extends RefCounted
## Verdance's own animal models (FaunaModels.OWN): all sculpted, art/models/fauna/<id>_parts.glb, built by
## art/models/fauna/build_verdance.py. duck_hen and duckling are the mallard's family ("young" in data/fauna.json).

const IDS: Array[String] = ["tawny_owl", "tawny_owl_fly", "hedgehog", "hedgehog_tuck", "duck_hen", "duckling"]


static func build(_id: String) -> Mesh:
	return null  # FaunaModels.sculpted() reads the parts

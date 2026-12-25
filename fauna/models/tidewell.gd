extends RefCounted
## Tidewell's own animals, sculpted in Blender (art/models/fauna/build_tidewell.py writes
## art/models/fauna/<id>_parts.glb). After a change: tools/bake_fauna.gd -- tidewell

const IDS: Array[String] = ["tern", "tern_fly", "tern_chick", "hooded_gull", "hooded_gull_fly", "oystercatcher", "oystercatcher_fly",
	"cormorant", "cormorant_fly", "cormorant_dry", "pelican", "pelican_fly", "flamingo", "flamingo_fly", "flamingo_rest", "flamingo_feed",
	"shore_crab", "sea_turtle", "dolphin", "eagle_ray", "reef_fish"]


## All of them are sculpted (null: FaunaModels.sculpted).
static func build(_id: String) -> Mesh:
	return null

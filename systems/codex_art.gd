class_name CodexArt
extends RefCounted
## The picture of everything Lumi can find, for the Codex and the collection: the game's own model in
## a small studio, rendered once by tools/codex_pictures.tscn into ui/pictures/codex/ so the game
## builds nothing for it. Keys are the Codex's ("animals:fox", "plants:fern") plus "egg:<id>" for
## a curiosity, "trinket:<id>", "treasure:<id>" for a keepsake, "relic:<id>" for a planet's relic and
## "exhibit:<id>" for a place in the Museum.

const DIR: String = "res://ui/pictures/codex/"
const SIZE := Vector2i(640, 480)


static func path(key: String) -> String:
	return DIR + key.replace(":", "_") + ".webp"


static func has(key: String) -> bool:
	return ResourceLoader.exists(path(_own(key)))


## null when there is none. The engine keeps a picture only while a screen holds it.
static func picture(key: String) -> Texture2D:
	var p: String = path(_own(key))
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


## A Museum place shows the picture of what stands on it; a set keeps one of its own.
static func _own(key: String) -> String:
	if not key.begins_with("exhibit:"):
		return key
	var id: String = key.trim_prefix("exhibit:")
	var x: Dictionary = Museum.exhibit(id)
	match str(x.get("kind", "")):
		"treasure": return "treasure:" + id
		"egg", "egg_parts": return "egg:" + str(x["ref"])
		"relic": return "relic:" + str(x["ref"])
	return key

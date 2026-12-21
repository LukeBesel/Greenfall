class_name ItemPicture
extends RefCounted
## [g7] The picture of the thing a screen sells: the real model, lit like the world, rendered once
## by tools/item_pictures.gd into ui/pictures/<id>.png (so the game builds nothing for it at run
## time). `for_row` maps a list row (ui/list_detail.gd) to its picture, or null: the screen then
## keeps its drawn icon.

const DIR: String = "res://ui/pictures/"
## Row id -> picture id where they differ.
const ALIAS: Dictionary = {"fabricator": "bot_fabricator", "launch_pad": "", "hub_level": ""}

static var _cache: Dictionary = {}


static func texture(id: String) -> Texture2D:
	if id == "":
		return null
	if not _cache.has(id):
		var path: String = DIR + id + ".png"
		_cache[id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _cache[id]


## The picture id of a row: its own `picture`, else its id without the list's prefix
## (build_scoopie, tier_scoopie, hb_locker), else Lumi for her own upgrades.
static func id_for(row: Dictionary) -> String:
	if row.has("picture"):
		return str(row["picture"])
	var id: String = str(row.get("id", ""))
	if ALIAS.has(id):
		return str(ALIAS[id])
	for pre: String in ["build_", "tier_", "hb_"]:
		if id.begins_with(pre):
			id = id.substr(pre.length())
			break
	if texture(id) != null:
		return id
	return "lumi" if str(row.get("cat", "")) == "lumi" else ""


static func for_row(row: Dictionary) -> Texture2D:
	return texture(id_for(row))

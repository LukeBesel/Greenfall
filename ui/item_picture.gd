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


## The picture id of a robot kind at an upgrade level: "scoopie" (Mk I), "scoopie_restored" (Mk II)...
static func robot(type_id: String, tier: int) -> String:
	var look := str(Economy.robot_tiers[clampi(tier, 0, Economy.robot_tiers.size() - 1)]["look"])
	return type_id if look == "salvage" else type_id + "_" + look


## [type, look] of a robot's picture id, [] for anything else.
static func _robot_of(id: String) -> Array:
	if Economy.robots.has(id):
		return [id, "salvage"]
	var cut := id.rfind("_")
	if cut > 0 and Economy.robots.has(id.left(cut)):
		for t: Dictionary in Economy.robot_tiers:
			if str(t["look"]) == id.substr(cut + 1):
				return [id.left(cut), id.substr(cut + 1)]
	return []


static func texture(id: String) -> Texture2D:
	if id == "":
		return null
	var bot := _robot_of(id)
	if not bot.is_empty() and RobotPicture.clothes(bot[0], bot[1]) != "" and DisplayServer.get_name() != "headless":
		return RobotPicture.texture(bot[0], bot[1])  # in the colours the Locker gave its kind
	if not _cache.has(id):
		var path: String = DIR + id + ".png"
		_cache[id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _cache[id]


## The picture id of a row: its own `picture`, else its id without the list's prefix
## (build_scoopie, tier_scoopie, hb_locker), else Lumi or Juno (glim) for their own upgrades.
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
	return {"lumi": "lumi", "glim": "glim"}.get(str(row.get("cat", "")), "")


static func for_row(row: Dictionary) -> Texture2D:
	return texture(id_for(row))

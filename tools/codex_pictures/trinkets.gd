extends RefCounted
## The small trinkets of data/events.json (not the animal photos), for tools/codex_pictures.gd.


static func keys() -> Array:
	var out: Array = []
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/events.json"))
	for t: Dictionary in data["trinkets"]:
		if not MuseumSmall.is_photo(str(t["id"])):
			out.append("trinket:" + str(t["id"]))
	return out


static func make(key: String) -> Node3D:
	return TreasureProps.build(key.get_slice(":", 1))


static func look(_key: String) -> Dictionary:
	return {"pitch": 22.0}

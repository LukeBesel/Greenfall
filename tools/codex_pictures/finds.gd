extends RefCounted
## Keepsakes, what people left at the later bases, curiosities, the planets' relics and the night
## ferry's kit, for tools/codex_pictures.gd.

const FieldRelics := preload("res://systems/field_relics.gd")


static func keys() -> Array:
	var out: Array = []
	for p: String in Treasures.planets():
		for d: Dictionary in Treasures.all(p):
			out.append("treasure:" + str(d["id"]))
	for e: Dictionary in Codex.egg_defs():
		out.append("egg:" + str(e["id"]))
	for x: Dictionary in Museum.exhibits():
		if str(x["kind"]) == "relic":
			out.append("relic:" + str(x["ref"]))
	for d: Dictionary in FieldRelics.catalog():
		out.append("relics:" + str(d["id"]))
	return out


static func make(key: String) -> Node3D:
	var id: String = key.get_slice(":", 1)
	match key.get_slice(":", 0):
		"treasure": return TreasureProps.build(str(Treasures.def(id)["kind"]))
		"egg": return EggProps.build(str(_egg(id).get("kind", id)), 0)
		"relic":
			var m := Museum.new()
			var n: Node3D = m._piece(Museum.exhibit(id), Vector2i(1, 1))
			m.free()
			return n
	var stand: Node3D = FieldRelics.model(id)  # on its pole and under its light in the world
	var item: Node3D = stand.get_node("Lens")
	stand.remove_child(item)
	stand.free()
	item.transform = Transform3D.IDENTITY
	return item


static func look(key: String) -> Dictionary:
	var id: String = key.get_slice(":", 1)
	match key.get_slice(":", 0):
		"treasure": return {"planet": Treasures.planet_of(id), "pitch": 24.0}
		"relic": return {"planet": str(Museum.exhibit(id)["planet"])}
		"egg":
			for p: String in ["ochre", "tidewell", "rime"]:
				if id in Museum.egg_ids(p):
					return {"planet": p}
	return {"planet": "verdance"}


static func _egg(id: String) -> Dictionary:
	for e: Dictionary in Codex.egg_defs():
		if str(e["id"]) == id:
			return e
	return {}

extends RefCounted
## Read only. A record can exist just because somebody looked up a score,
## a town finished off screen, or the crew picked a place to put a board.


static func seen(id: String, world: Node) -> bool:
	var f: Dictionary = GameState.flags
	match id:
		"yard_games":
			return _marked(f.get("yard_games"), ["told", "won", "master", "tries", "best"]) \
				or _any(f.get("games_won")) or _positive(GameState.stats.get("yard_games_won"))
		"races":
			return _marked(f.get("races"), ["won", "tries", "best"]) \
				or _positive(GameState.stats.get("races_won")) or _start_line(world)
		"weather":
			return _weather(world)
		"evenings":
			# A washing line at half clean is still a long way from a party.
			if _marked(f.get("town_evenings"), ["told", "done"]):
				return true
			var town := world.get_node_or_null("HubFrame/TownEvenings") as TownEvenings if world else null
			return town != null and _up(town.trace)
		"favours":
			return _asked(f) or _note(world)
	return false


static func _positive(v: Variant) -> bool:
	return (v is int or v is float) and v > 0


static func _any(v: Variant) -> bool:
	return v is Array and not v.is_empty()


static func _book(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


static func _marked(book: Variant, keys: Array) -> bool:
	for row: Variant in _book(book).values():
		if not row is Dictionary:
			continue
		for key: String in keys:
			var value: Variant = row.get(key)
			if key in ["best", "tries"]:
				if _positive(value):
					return true
			elif key in ["row", "steps"]:
				if _any(value):
					return true
			elif value is bool and value:
				return true
	return false


static func _up(prop: Variant) -> bool:
	return is_instance_valid(prop) and prop is Node3D and not prop.is_queued_for_deletion() \
		and prop.is_inside_tree() and prop.is_visible_in_tree()


static func _near(world: Node, prop: Variant, metres: float = 7.0) -> bool:
	if not _up(prop):
		return false
	var pilot := world.get("patch") as Node3D
	return is_instance_valid(pilot) and pilot.is_inside_tree() \
		and pilot.global_position.distance_to(prop.global_position) < metres


## Races._tend builds the start 300 m away, then checks its course within 60 m.
static func _start_line(world: Node) -> bool:
	var races := world.get_node_or_null("Races") as Races if world else null
	if races:
		for stand: Variant in races._stands.values():
			if _up(stand) and _near(world, stand.get_node_or_null("Line"), 60.0):
				return true
	return false


## The renderers already hide the layers and the drops in space. An
## announced storm or a saved forecast alone doesn't mean it was seen.
static func _weather(world: Node) -> bool:
	if not world:
		return false
	var rain := world.get_node_or_null("Rainfall") as Rainfall
	if rain and _up(rain.drops) and rain.drops.emitting:
		return true
	var air := PlanetWeather.of(world)
	if air and air.spell != "":
		for layer: Variant in air.layers.values():
			if _up(layer) and layer.amount > 0.01:
				return true
	return false


## A first call or a first move is enough, even after returning to a save.
static func _asked(f: Dictionary) -> bool:
	var tide := _book(_book(f.get("tw_fun")).get("favours"))
	if _marked(tide.get("favs"), ["begun", "read", "done"]) \
			or _marked(_book(f.get("anvil_fun")).get("favours"), ["called", "begun", "done"]) \
			or _marked(f.get("rime_fun_favours"), ["row", "done"]) \
			or _marked(f.get("verdance_favours"), ["steps", "done"]):
		return true
	for site: int in range(2, 8):  # Ochre saves its row when the note is read.
		if _any(f.get("ochre_favour_%d" % site)):
			return true
	return false


## These hosts load on demand. A home clock can have the very same node name.
static func _note(world: Node) -> bool:
	if not world:
		return false
	if _near(world, world.get_node_or_null("TideFun/Favours/Board")):
		return true
	var anvil := world.get_node_or_null("AnvilFun/Favours")
	if anvil and _near(world, anvil.get("bench")):
		return true
	var rime := world.get_node_or_null("RimeFun/Fun_favours")
	if rime:
		var anchors: Variant = rime.get("_anchors")
		if _book(rime.get("_told")).get(rime.get("_key")) == true \
				or (anchors is Array and anchors.size() > 3 and _near(world, anchors[3])):
			return true
	var hub := world.get_node_or_null("HubFrame/PlanetHub")
	if not _up(hub) or not hub.has_method("aside"):
		return false
	if hub.get("_introduced") == true or _near(world, hub.get_node_or_null("Note")):
		return true
	var places: Variant = hub.get("_anchors")
	return places is Array and places.size() == 4 and _near(world, places[0])

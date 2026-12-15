extends RefCounted

const PAINT := ["copper", "midnight", "rosegold"]


static func missing() -> String:
	for id: String in PAINT:
		if not LumiStyle.swatch_unlocked(id):
			return id
	return ""


# Call once per unique eligible first-clean. One persistent pickup per world.
static func place(state: Dictionary, cell: int) -> String:
	if not LockerCabinet.owned() or cell < 0 or state.has("paint_drop"):
		return ""
	var id := missing()
	if id.is_empty():
		return ""
	var previous := int(state.get("paint_search", 0))
	state.paint_search = previous + 1
	if state.paint_search not in [3, 14, 40] and previous < 40:
		return ""
	state.paint_drop = {"cell": cell, "id": id}
	return id


# Caller verifies actual proximity and interaction at the saved world position.
static func take(state: Dictionary, cell: int, player: bool) -> String:
	var drop: Dictionary = state.get("paint_drop", {})
	if not player or cell < 0 or drop.get("cell") != cell:
		return ""
	var id := str(drop.get("id", ""))
	if id not in PAINT:
		return ""
	state.erase("paint_drop")
	if LumiStyle.swatch_unlocked(id):
		id = missing()
	if not id.is_empty():
		var earned: Array = GameState.flags.get("style_earned", [])
		earned.append(LumiStyle.key_of("swatch", id))
		GameState.flags.style_earned = earned
	return id

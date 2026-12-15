extends RefCounted
## F138. Who owns a placed paint find (F136) when Lumi and a crew clean its host tile at
## the same moment, or a crew gets there first. Not wired.
##
## State is one small dictionary that survives JSON (a save): {"taken": {id: true},
## "lying": {id: tile}}.
##   - The host tile comes clean with Lumi there: he takes the find at once.
##   - It comes clean without him (a crew out of his sight): the find is not lost and not
##     given blind. It lies on its tile until he walks there.
##   - Every call may be repeated (the same tile reported twice in a frame, a report after
##     a reload): a find is taken once, and a taken find never lies.
## The calls return the ids taken by that call; award() turns one into a paint.

const Sampler := preload("res://systems/fable/f136/paint_sampler.gd")


static func fresh() -> Dictionary:
	return {"taken": {}, "lying": {}}


## hosts: {tile: slot} from the F136 plan. Returns the find ids Lumi takes now.
static func host_cleaned(state: Dictionary, hosts: Dictionary, tile: int, lumi_there: bool) -> Array[String]:
	var out: Array[String] = []
	if not hosts.has(tile):
		return out
	var id := Sampler.find_id(tile)
	if state["taken"].has(id):
		return out
	if lumi_there:
		state["lying"].erase(id)
		state["taken"][id] = true
		out.append(id)
	else:
		state["lying"][id] = tile
	return out


## Lumi stands on `tile` (or within reach of it): he takes what lies there.
static func lumi_at(state: Dictionary, tile: int) -> Array[String]:
	var out: Array[String] = []
	for id: String in (state["lying"] as Dictionary).keys():
		if int(state["lying"][id]) == tile:
			state["lying"].erase(id)
			if not state["taken"].has(id):
				state["taken"][id] = true
				out.append(id)
	return out


## The paint a taken find gives, added to `owned` ({paint: true}). "" when he has them all.
static func award(hosts: Dictionary, id: String, owned: Dictionary) -> String:
	var tile := int(id.trim_prefix("paint:"))
	var paint := Sampler.paint_for(int(hosts.get(tile, 0)), owned)
	if paint != "":
		owned[paint] = true
	return paint


## "" when the state is sound, else what is wrong.
static func audit(state: Dictionary, hosts: Dictionary, cleaned: Dictionary) -> String:
	for id: String in state["lying"]:
		if state["taken"].has(id):
			return "%s is both taken and lying" % id
	for tile: int in hosts:
		var id := Sampler.find_id(tile)
		if cleaned.has(tile) and not state["taken"].has(id) and not state["lying"].has(id):
			return "%s: host tile is clean but the find is neither taken nor lying (lost)" % id
		if not cleaned.has(tile) and (state["taken"].has(id) or state["lying"].has(id)):
			return "%s: given before its tile was cleaned" % id
	return ""

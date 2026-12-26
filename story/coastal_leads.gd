extends RefCounted
## Extra choices for the existing card on Ochre and Tidewell. The shared
## reader checks the story step and tries a revealed find if these return empty.
## Ask the current visit's actors. Never spawn one or open a new save row.

static func title(row: Dictionary, world: Node, frame: HubFrame, sites: OrbitSites) -> String:
	var here := frame.hub
	if sites == null or sites.purpose == null or sites.purpose.site != here or int(row.get("site", -1)) != here:
		return ""
	var planet := sites.purpose.planet
	if not HubPlan.is_home(planet, here) and not HubPlan.woken(here):
		return ""
	var lumi := world.get("patch") as Patch
	if lumi == null or lumi.cine_hold or lumi.hands_busy or lumi.has_meta("aboard") or not lumi.carried.is_empty() \
			or (sites.sled != null and sites.sled.mounted) or Races.on_screen(world):
		return ""
	if row.has("lift"):
		if row.get("after_find", false) and not Treasures.is_kept(row["find"]):
			return ""
		return _lift(world, sites, row["lift"])
	if planet == "ochre":
		if row.has("game"):
			var game := _game(world, here, row["game"])
			if game != "":
				return game
		if row.get("favour", false):
			# aside() checks today's floor, the note, all stands and the saved job.
			var host := frame.node("PlanetHub")
			if host != null and not host.is_queued_for_deletion() and host.has_method("aside"):
				return str(host.call("aside"))
	elif planet == "tidewell" and row.get("chess", false):
		return _chess(world, sites)
	return ""


static func _up(prop: Variant) -> bool:
	return is_instance_valid(prop) and prop is Node3D and not prop.is_queued_for_deletion() and prop.is_visible_in_tree()


static func _book(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


## Waiting things and delivered ones share an id. A crate left behind is
## a separate prop. RoadFolkLifts.kept() creates a record, so only read it.
static func _lift(world: Node, sites: OrbitSites, id: String) -> String:
	var orbit := world.get("orbit") as SliceOrbit
	if orbit == null or orbit.sites != sites or sites.sm == null:
		return ""
	var lifts := orbit.get_node_or_null("RoadFolk")
	if not _up(lifts) or lifts.get("orbit") != orbit or lifts.get("planet") != sites.purpose.planet or lifts.get("sm") != sites.sm \
			or lifts.get("registry") == null or lifts.get("registry") != world.get("interactables"):
		return ""
	var state := _book(_book(GameState.flags.get("road_lifts")).get(id))
	var item := _book(_book(lifts.get("folk")).get(id))
	var live := _book(_book(lifts.get("live")).get(id))
	if state.get("s") != 0 or item.get("from") != sites.purpose.site or live.has("leaving") or not _up(live.get("node")):
		return ""
	return str(TranslationServer.translate(item["prompt"])).trim_prefix("E ").strip_edges()


static func _game(world: Node, here: int, id: String) -> String:
	var games := YardGames.of(world)
	if not _up(games) or games.world != world or games.planet != "ochre" or games.lumi != world.get("patch") \
			or games.busy() or YardGames.won(id) or not _up(games._boards.get(id)):
		return ""
	var d := games.def_of(id)
	# A standing board can survive new litter between the board's polls.
	if d.get("site") != here or not games.offered(d) or d.get("_left") != 0 \
			or not world.get("field") is SphereField or games.trash_left(d) != 0:
		return ""
	return TranslationServer.translate(d["name"])


## Only the installed chess part knows whether a bottle has reached this
## shore. A pending move plays when Lumi approaches the board (PLAY_M).
static func _chess(world: Node, sites: OrbitSites) -> String:
	var fun := world.get_node_or_null("TideFun")
	var here := sites.purpose.site
	if not _up(fun) or fun.get("world") != world or not fun.get("ready_") or fun.get("purpose") != sites.purpose \
			or fun.get("_site") != here or sites.purpose.sites != sites or sites.purpose.sm == null or not fun.call("at_ease"):
		return ""
	var game := _book(fun.get("parts")).get("chess") as Node
	if not _up(game) or game.get("fun") != fun or game.get("id") != "chess" or game.call("on_now") \
			or not _up(game.get("table")) or not game.call("begun"):
		return ""
	# Once placed, the board has read mine(). Don't create it for an old save.
	var saved: Variant = _book(GameState.flags.get("tw_fun")).get("chess")
	if not saved is Dictionary or not saved.get("found", []) is Array or game.call("mated"):
		return ""
	if game.get("_from") == here and game.get("_ashore") and not game.get("_opened") \
			and _up(game.get("bottle")) and game.call("due", here):
		return TranslationServer.translate("open the bottle")
	var found: Array = game.call("found")
	if found.is_empty() or int(game.call("shown")) < found.size():
		return str(game.call("_board_words"))
	return ""

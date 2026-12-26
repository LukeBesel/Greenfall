extends RefCounted
## One small optional line on the goal card during long cleaning goals. On Verdance,
## a yard game or a race Lumi has not won yet. The goal, its beam and its progress stay as they are.
## Later worlds use only live, ready activities. Shown by ui/objective_card.gd. The line
## moves on to the next one every TURN_S.

const GOALS: Array[String] = ["pct_17", "pct_21", "pct_25"]
const TURN_S: float = 240.0
const LOOK_MS: int = 2000

var _text: String = ""
var _at: int = -LOOK_MS
var _locale: String = ""
var _sample_ms: int = -1
var _focus: int = -1
var _front_ms: int = 0


## The play clock stops for pause and loading. Drop any gap across a focus
## change too, even if the card wasn't being polled while the window was away.
func _now_ms() -> int:
	var played: int = roundi(float(GameState.stats.get("time_played", 0.0)) * 1000.0)
	if _focus == InputGuard.focus_epoch and _sample_ms >= 0 and played >= _sample_ms:
		_front_ms += played - _sample_ms
	else:
		_at = -LOOK_MS
	_focus = InputGuard.focus_epoch
	_sample_ms = played
	return _front_ms


## The line for this step, "" when there is none.
func line(def: Dictionary, world: Node) -> String:
	if InputGuard.away or not is_instance_valid(world):
		_sample_ms = -1
		return ""
	var now := _now_ms()
	var planet := PlanetCfg.current_or()
	if planet in ["ochre", "tidewell", "rime", "anvil"]:
		_at = -LOOK_MS
		return _later(def, world, planet, int(now / (TURN_S * 1000.0)))
	if str(def.get("id", "")) not in GOALS or Races.on_screen(world):
		_at = -LOOK_MS
		return ""
	var locale: String = TranslationServer.get_locale()
	if now - _at >= LOOK_MS or locale != _locale:
		_at = now
		_locale = locale
		_text = words(pick(open_now(world), int(now / (TURN_S * 1000.0))))
	return _text


## What is there to play and not won: [{"name", "site", "left": hexes of its ground still under trash}].
static func open_now(world: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var games: YardGames = YardGames.of(world)
	if games != null:
		for d: Dictionary in games.defs:
			if not YardGames.won(d["id"]) and games.offered(d):
				out.append({"name": d["name"], "site": int(d["site"]), "left": games.trash_left(d)})
	var races := world.get_node_or_null("Races") as Races
	if races != null:
		for d: Dictionary in races.defs:
			if not Races.won(d["id"]) and races.offered(d):
				out.append({"name": d["name"], "site": int(d["course"]["site"]), "left": races.trash_left(d)})
	return out


## The one to name: by turns among those that can start, else the one with the least ground to clear.
static func pick(list: Array[Dictionary], turn: int) -> Dictionary:
	var ready: Array[Dictionary] = list.filter(func(d: Dictionary) -> bool: return d["left"] == 0)
	if not ready.is_empty():
		return ready[turn % ready.size()]
	var best: Dictionary = {}
	for d: Dictionary in list:
		if best.is_empty() or d["left"] < best["left"]:
			best = d
	return best


static func words(d: Dictionary) -> String:
	if d.is_empty():
		return ""
	var title: String = TranslationServer.translate(d["name"])
	var town: String = HubPlan.hub_name("verdance", d["site"])
	if int(d["left"]) == 0:
		return TranslationServer.translate("Optional: %s at %s") % [title, town]
	return TranslationServer.translate("Optional: clear the ground for %s at %s. Hexes left: %d") % [title, town, d["left"]]


## The same line for later worlds. HubFrame follows the nearest live base. Only race
## starts can also stand outside it. Recheck live props on the card's poll so a pickup,
## a landing or a finished job cannot leave the old suggestion on screen.
static func _later(def: Dictionary, world: Node, planet: String, turn: int) -> String:
	if def.get("type") != "planet_pct" or def.has("_survey_stop") or def.has("_survey_point") \
			or def.has("_launch_work") or def.has("_visit") or def.has("_yard_clean") or def.has("trail"):
		return ""
	if Loader.active or world.get("building") == true or world.get("launching") == true \
			or StoryScene.busy(world) or Races.on_screen(world) or Surprises.holds(world):
		return ""
	var frame := world.get_node_or_null("HubFrame") as HubFrame
	if frame == null or frame._switching or frame._pinned:
		return ""
	var here := frame.hub
	var sites := OrbitSites.of(world)
	if sites != null and sites.hop != null and sites.hop.flying:
		return ""
	var pilot := world.get("patch") as Patch
	if not is_instance_valid(pilot) or pilot.cine_hold or not pilot.carried.is_empty():
		return ""
	var aboard := pilot.has_meta("aboard")
	if aboard and planet != "tidewell":
		return ""
	var evening := frame.node("TownEvenings") as TownEvenings
	if evening != null and evening.dance_t >= 0.0:
		return ""
	var favours: Node
	if planet == "rime":
		favours = world.get_node_or_null("RimeFun/Fun_favours")
		if favours != null and is_instance_valid(favours.get("_load")):
			return ""
	elif planet == "tidewell":
		favours = world.get_node_or_null("TideFun/Favours")
		var play := favours.get("_play") as Node if favours != null else null
		if play != null and play.call("carries"):
			return ""
	var titles: Array[String] = []
	if not aboard and here >= 0:
		if not HubPlan.is_home(planet, here) and not HubPlan.woken(here):
			return ""  # waking this base, including its own job, comes first
		if evening != null and evening.planet == planet and evening.hub_index == here \
				and evening.def.has("prompt") and TownEvenings.waiting(here) \
				and _up(evening.party) and _up(evening._anchor) \
				and not TownEvenings.stormy() and not evening._planet_moment():
			titles.append(str(TranslationServer.translate(evening.def["prompt"])).trim_prefix("E ").strip_edges())
		var favour := _favour(world, frame, planet, favours)
		if favour != "":
			titles.append(favour)
		for key: String in ["Treasures", "CrewFinds"]:
			var finds := frame.node(key) as Treasures
			if finds != null and finds.planet == planet and finds.hub_index == here:
				_finds(finds, titles)
		_loose_discs(world, planet, here, titles)
	var place := _races(world, planet, here, aboard, titles)
	if titles.is_empty():
		return ""
	var town := HubPlan.hub_name(planet, place)
	if town == "":
		return ""
	return TranslationServer.translate("Optional: %s at %s") % [titles[turn % titles.size()], town]


static func _up(prop: Variant) -> bool:
	return is_instance_valid(prop) and prop is Node3D and not prop.is_queued_for_deletion() and prop.is_visible_in_tree()


## The course has to exist for this seed, and the board and course must both be ready.
## Each of these worlds has one race base. A start there comes after anything nearer.
static func _races(world: Node, planet: String, here: int, aboard: bool, titles: Array[String]) -> int:
	var races := world.get_node_or_null("Races") as Races
	if races == null or races.planet != planet or races._stands.is_empty():
		return here
	if aboard and not races._aboard():
		return here
	var records: Variant = GameState.flags.get("races")
	for d: Dictionary in races.defs:
		var site := int(d["course"]["site"])
		if (site != here and not titles.is_empty()) or (d["ride"] == "boat") != aboard:
			continue
		var stand: Variant = races._stands.get(d["id"])
		if not _up(stand) or not _up(stand.get_node_or_null("Board")) \
				or int(d.get("_left", 0)) > 0 or not races.offered(d):
			continue
		# won() would make an empty save entry for an untouched course.
		if records is Dictionary and records.has(d["id"]) and Races.won(d["id"]):
			continue
		if races.trash_left(d) > 0:
			continue
		here = site
		titles.append(str(TranslationServer.translate(d["name"])))
	return here


## Use this save's actual placement, including the CD allocated to this site.
static func _finds(finds: Treasures, titles: Array[String]) -> void:
	for e: Dictionary in finds.placed:
		var d: Dictionary = e["def"]
		if int(d.get("site", finds.hub_index)) != finds.hub_index or e.get("taken", false) \
				or not _up(e["node"]) or Treasures.is_kept(e["id"]) or not finds._shown(e):
			continue
		if d.has("cd"):
			if Tunes.has_file(d["cd"]):
				titles.append(TranslationServer.translate("CD “%s”") % Tunes.title(d["cd"]))
		else:
			titles.append(str(TranslationServer.translate(d["name"])))


## Rubble drops live outside the frame. Do not reveal a scratched disc's identity.
static func _loose_discs(world: Node, planet: String, here: int, titles: Array[String]) -> void:
	var music := world.get("music") as MusicHooks
	var cds := music.get_node_or_null("CdFinds") as CdFinds if music else null
	if cds == null or cds._discs.is_empty() or not Tunes.first_cd_found():
		return
	var field := world.get("field") as HexField
	var pending: Variant = Tunes.st().get("pending")
	if field == null or not pending is Dictionary:
		return
	for id: String in cds._discs:
		var spot: Variant = pending.get(id)
		if not spot is Dictionary:
			continue
		if spot.get("planet") != planet or int(spot.get("hub", -1)) != here or spot.get("first", false) \
				or not _up(cds._discs[id]) or cds._offered.has(id):
			continue
		var h := int(spot.get("hex", -1))
		if h < 0 or h >= field.hex_count() or not field.is_clean(h):
			continue
		var song := id.trim_prefix("s:")
		if Tunes.has_file(song) and not Tunes.is_found(song) and not Tunes.is_secret(song):
			titles.append(TranslationServer.translate("Find a CD") if id.begins_with("s:") \
					else TranslationServer.translate("CD “%s”") % Tunes.title(song))


## Ask the installed activities. Never offer a saved note in a yard where its board,
## pennant or bench has not yet been placed. The planet scripts are loaded on demand.
static func _favour(world: Node, frame: HubFrame, planet: String, activity: Node) -> String:
	var site := frame.hub
	match planet:
		"tidewell":
			if activity == null or not GameState.flags.get("tw_harbour_answered", false) \
					or not _up(activity.get("_board")) or activity.call("elsewhere"):
				return ""
			var fun := activity.get_parent()
			if fun.get("_site") != site or not is_instance_valid(fun.get("purpose")) or fun.call("site") != site:
				return ""
			var key: String = activity.call("at_site", site)
			if key == "" or activity.call("is_done", key):
				return ""
		"rime":
			if activity == null or activity.get("_site") != site or activity.call("_done") \
					or not activity.call("_available"):
				return ""
			var anchors: Array = activity.get("_anchors")
			if anchors.size() <= 3 or not _up(anchors[3]):  # favours.gd NOTE
				return ""
		"anvil":
			var fun := AnvilFun.of(world)
			var part := fun.parts.get("favours") as FunPart if fun else null
			if part == null or fun.purpose == null or OrbitSites.of(world) == null or not _up(part.get("bench")) \
					or not part.call("_enabled", site, part.get("_visit")):
				return ""
		_:
			# A planet's own hub may supply a localized title while its favour is playable.
			var host := frame.node("PlanetHub")
			if host != null and not host.is_queued_for_deletion() and host.has_method("aside"):
				return host.call("aside")
			return ""
	return TranslationServer.translate("A favour for the crew")

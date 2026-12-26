extends RefCounted
## One small optional line during long cleans or at the end of a Rime visit. On Verdance,
## a yard game or a race Lumi has not won yet. The goal, its beam and its progress stay as they are.
## Later worlds use only live, ready activities. Shown by ui/objective_card.gd. The line
## moves on to the next one every TURN_S. After the story a quiet card can briefly
## point home to the first drawing or to a distant favour once every ten minutes.

const CoastalLeads := preload("res://story/coastal_leads.gd")
const OchreRules := preload("res://planet/planets/ochre/favours/favour_rules.gd")
const PROJECT := -2  # A short turn of its own. Favour sites start at 0, -1 means no active line.
const FAR_GAP_MS := 600_000
const FAR_SHOW_MS := 20_000
const GOALS: Array[String] = ["pct_17", "pct_21", "pct_25"]
const TURN_S: float = 240.0
const LOOK_MS: int = 2000

static var _leads_by_planet: Dictionary = {}

var _text: String = ""
var _at: int = -LOOK_MS
var _locale: String = ""
var _sample_ms: int = -1
var _focus: int = -1
var _front_ms: int = 0
var _far_site := -1
var _far_planet := ""
var _project_planet := ""
var _far_at := -FAR_GAP_MS
var _far_poll := -LOOK_MS
var _verdance_jobs: Dictionary = {}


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
	# Any interruption retires this suggestion without refunding the cooldown.
	var previous := _far_site
	_far_site = -1
	if InputGuard.away or not is_instance_valid(world):
		_sample_ms = -1
		return ""
	var now := _now_ms()
	var planet := PlanetCfg.current_or()
	var turn := int(now / (TURN_S * 1000.0))
	if planet in ["ochre", "tidewell", "rime", "anvil"]:
		_at = -LOOK_MS
	elif str(def.get("id", "")) not in GOALS or Races.on_screen(world):
		_at = -LOOK_MS
		return ""
	else:
		var locale: String = TranslationServer.get_locale()
		if now - _at >= LOOK_MS or locale != _locale:
			_at = now
			_locale = locale
			_text = words(pick(open_now(world), turn))
		if _text != "" or planet != "verdance":
			return _text
	var fallback := Callable()
	var age := now - _far_at
	if not def.has("_home_route"):
		if age >= FAR_GAP_MS and now - _far_poll >= LOOK_MS:
			fallback = _far.bind(-1)
		elif previous != -1 and planet == _far_planet and age < FAR_SHOW_MS:
			fallback = _far.bind(previous)
	if planet == "verdance" and not fallback.is_valid():
		return ""
	return _later(def, world, planet, turn, fallback)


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
static func _later(def: Dictionary, world: Node, planet: String, turn: int, fallback: Callable = Callable()) -> String:
	var cleaning: bool = def.get("type") == "planet_pct"
	var visit: bool = def.get("_planet") == planet and planet != "verdance" and not def.has("_goal")
	if (not cleaning and not visit) or def.has("_survey_stop") or def.has("_survey_point") \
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
	if visit:
		var lead := "" if aboard else _local_lead(def, world, frame, sites, planet, favours)
		if lead != "" or not cleaning:
			return lead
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
	if titles.is_empty() and fallback.is_valid() and here >= 0 and not aboard:
		return fallback.call(world, planet, here, favours)
	if titles.is_empty() or planet == "verdance":  # Verdance keeps its own games and races above.
		return ""
	var town := HubPlan.hub_name(planet, place)
	if town == "":
		return ""
	return TranslationServer.translate("Optional: %s at %s") % [titles[turn % titles.size()], town]


## Read the actual card, even if Lumi woke a base early. Do not push a step,
## set a flag or aim the beam. A flight can stay on the card until he takes it.
static func _local_lead(def: Dictionary, world: Node, frame: HubFrame, sites: OrbitSites, planet: String, favours: Node = null) -> String:
	var story := world.get("objectives") as Objectives
	if story == null or story.step < 0 or story.step >= story.chain.size():
		return ""
	var current: Dictionary = story.chain[story.step]
	var id := str(def.get("id", ""))
	if id == "" or current.get("id") != id or current.has("trail") or def.has("_home_route") or def.has("_supply_upgrade"):
		return ""
	var here := frame.hub
	if here < 0 or sites == null or sites.purpose == null or sites.purpose.planet != planet \
			or sites.purpose.site != here or sites.purpose.title_node() != null:
		return ""
	# The same flight ID can occur on four different planets. At the lake
	# the same site even has two visits. Hold the index by planet and step.
	if not _leads_by_planet.has(planet):
		var index := {}
		for item: Dictionary in PlanetFiles.read(planet, "leads.json").get("leads", []):
			for key: String in item["steps"]:
				index[key] = item
		_leads_by_planet[planet] = index
	var row: Dictionary = _leads_by_planet[planet].get(id, {})
	if int(row.get("site", -1)) != here:
		return ""
	if not HubPlan.is_home(planet, here) and not HubPlan.woken(here):
		return ""
	var titles: Array[String] = []
	if planet == "anvil" and row.has("machine"):
		var prompt := _anvil_control(world, here, str(row["machine"]))
		if prompt != "":
			titles.append(prompt)
	elif planet in ["ochre", "tidewell"]:
		if (sites.sled != null and sites.sled.mounted) or (world.get("patch") as Patch).hands_busy:
			return ""
		var title := CoastalLeads.title(row, world, frame, sites)
		if title != "":
			titles.append(title)
	# What is there to do comes before what lies there to find.
	for what: String in row.get("first", []):
		if titles.is_empty():
			var title := _old_tv(frame, here) if what == "tv" else _favour(world, frame, planet, favours)
			if title != "":
				titles.append(title)
	if titles.is_empty() and row.has("find"):
		var finds := frame.node("Treasures") as Treasures
		if finds != null and not finds.is_queued_for_deletion() and finds.planet == planet \
				and finds.hub_index == here and finds.world == world:
			_finds(finds, titles, row["find"])
	elif titles.is_empty() and row.has("race"):
		if sites.sled == null or not sites.sled.mounted:
			_races(world, planet, here, false, titles, row["race"])
	elif titles.is_empty() and planet == "rime" and row.get("job") == "beds":
		var jobs := sites.purpose.jobs
		if is_instance_valid(jobs) and jobs.get("_site") == here and jobs.get("_laying_out") == false:
			var task: Dictionary = jobs.get("_step")
			var game := jobs.get("game") as Node3D
			if task.get("id") == "beds" and _up(game) and _up(game.get("_bench")) and game.call("all_done"):
				titles.append(str(TranslationServer.translate(task["diary"]["prompt"])))
	if titles.is_empty():
		return ""
	return TranslationServer.translate("Optional: %s at %s") % [titles[0], HubPlan.hub_name(planet, here)]


## The old TV of this base, while its film was never watched.
static func _old_tv(frame: HubFrame, here: int) -> String:
	var host := frame.node(VisionTvs.HOST_KEY) as VisionTvs
	if host == null or host.is_queued_for_deletion() or host.hub_index != here or not _up(host.tv) or VisionTvs.is_found(host.vision_id):
		return ""
	return str(TranslationServer.translate("E   Tune in the old TV")).trim_prefix("E ").strip_edges()


## Inspect the same handles used by machines_a and machines_b. Their state()
## and kept() accessors create save entries, even for a player just passing by.
static func _anvil_control(world: Node, site: int, key: String) -> String:
	var fun := AnvilFun.of(world)
	if not _up(fun) or fun.world != world or fun.site != site or key not in ["machines_a", "machines_b"]:
		return ""
	var part := fun.parts.get(key) as FunPart
	if not _up(part) or part.fun != fun:
		return ""
	var saved: Variant = GameState.flags.get(AnvilFun.FLAG)
	var book: Variant = saved.get(key) if saved is Dictionary else null
	var entry: Variant = book.get(str(site)) if book is Dictionary else null
	var row: Dictionary = AnvilFun.data(key).get("sites", {}).get(str(site), {})
	if row.is_empty():
		return ""
	if key == "machines_a":
		if part.get("_site") != site or part.get("busy") or not _up(part.get("_stand")):
			return ""
		if entry != null and entry != 0:
			return ""
	else:
		var rig := part.get("rig") as Node3D
		if not _up(rig) or rig.get("site") != site or rig.get("busy") or not _up(rig.get("stand")):
			return ""
		if entry is Dictionary and (entry.get("n", 0) != 0 or entry.has("paid")):
			return ""
		# The lever is accessible from the yard. The bell works only on deck.
		if row.has("bell"):
			for handle: Dictionary in rig.get("handles"):
				var enabled: Callable = handle["enabled"]
				if handle["prompt"] == "bell" and _up(handle["node"]) and enabled.is_valid() and enabled.call():
					return TranslationServer.translate(row["bell"]["prompt"])
	return TranslationServer.translate(row["prompt"])


## Distant prefabs unload between flights. Check the actual site plan and
## the world's job records. Never call a helper that creates a new save row.
func _far(world: Node, planet: String, here: int, activity: Node, previous: int) -> String:
	var story := world.get("objectives") as Objectives
	if story == null or story.chain.is_empty() or story.step < story.chain.size():
		return ""  # Story steps can also be percentage cards. done() includes the later goals.
	var sites := OrbitSites.of(world)
	if sites == null or not is_instance_valid(sites.sm) or sites.sm.planet_id != planet:
		return ""
	if not world.is_inside_tree() or world.get_tree().get_first_node_in_group(&"town_favour_busy") != null:
		return ""
	if (sites.purpose != null and sites.purpose.title_node() != null) or (sites.sled != null and sites.sled.mounted):
		return ""
	# Use one quiet turn per visit. Recheck the price while it is up, without
	# swapping in a favour mid-turn or displacing one already on the card.
	if previous == PROJECT or (previous == -1 and _project_planet != planet):
		var offer := _project(world, planet)
		if offer != "":
			_far_site = PROJECT
			_far_planet = planet
			if previous == -1:
				_project_planet = planet
				_far_at = _front_ms
			return offer
		if previous == PROJECT:
			return ""
	match planet:
		"tidewell":
			if activity == null or GameState.flags.get("tw_harbour_answered") != true:
				return ""
		"rime":
			if activity == null or not activity.call("_available"):
				return ""
		"anvil":
			var fun := AnvilFun.of(world)
			var part := fun.parts.get("favours") as FunPart if fun else null
			if part == null or not part.call("after_story"):
				return ""
	if previous < 0:
		_far_poll = _front_ms
	for hub: Dictionary in HubPlan.entries(planet):
		var site := int(hub["site"])
		if site < 0 or site == here or site >= sites.sm.sites.size() or (previous >= 0 and site != previous):
			continue
		if not HubPlan.woken(site) or not _waiting(planet, hub, activity):
			continue
		var town := HubPlan.hub_name(planet, site)
		if town.is_empty():
			continue
		_far_site = site
		_far_planet = planet
		if previous < 0:
			_far_at = _front_ms
		return TranslationServer.translate("Optional: %s at %s") % [TranslationServer.translate("A favour for the crew"), town]
	return ""


## Only the first drawing on the home pad. Rime's story already builds the
## Ice Run, which is a different drawing. Leave later stages to the player.
static func _project(world: Node, planet: String) -> String:
	var late := LateWorks.of(world)
	if not _up(late) or late.world != world or late.filming or not late._films.is_empty():
		return ""
	var drawings := LateWorks.defs(planet)
	var built: Variant = GameState.flags.get(LateWorks.FLAG)
	# The live board has opened the works. Avoid creating state on a stale board.
	if drawings.is_empty() or not built is Dictionary or (built.is_empty() and GameState.flags.get(LateWorks.OPEN) != true):
		return ""
	var first: Dictionary = drawings[0]
	var id := str(first["id"])
	if not late.works.has(id) or not _up(late._boards.get(id)) or LateWorks.stage(id) != 0 or not LateWorks.offered(id):
		return ""
	if not GameState.currencies.has("cubes") or not GameState.can_afford_all(LateWorks.cost(id)):
		return ""
	var town := HubPlan.hub_name(planet, int(first["base"]))
	if town.is_empty():
		return ""
	var build: String = TranslationServer.translate("Build %s") % TranslationServer.translate(first["name"])
	return TranslationServer.translate("Optional: %s at %s") % [build, town]


func _waiting(planet: String, hub: Dictionary, activity: Node) -> bool:
	var site := int(hub["site"])
	match planet:
		"verdance":
			if _verdance_jobs.is_empty():
				_verdance_jobs = Economy.read_json(FavourIndex.VERDANCE.DATA).get("favours", {})
			var job: Dictionary = _verdance_jobs.get(hub["id"], {})
			if job.is_empty():
				return false
			var saved := FavourIndex.VERDANCE.record(GameState.flags, job)
			return not FavourIndex.VERDANCE.choices(job, saved).is_empty()
		"ochre":
			if site not in OchreRules.JOBS:
				return false
			var row: Array = OchreRules.read(site, GameState.flags.get("ochre_favour_%d" % site))
			return not OchreRules.done(site, row)
		"tidewell":
			var key: String = activity.call("at_site", site)
			var sea: Dictionary = FavourIndex._book(GameState.flags.get("tw_fun"))
			var notes: Dictionary = FavourIndex._book(sea.get("favours"))
			# Give the island that already called priority over undiscovered notes.
			if key == "" or notes.get("open", "") not in ["", key]:
				return false
			return not FavourIndex._done(FavourIndex._book(notes.get("favs")), key)
		"rime":
			var note: String = activity.call("_at", site)
			var state: Dictionary = activity.get("state")
			return note != "" and not FavourIndex._done(state, note)
		"anvil":
			var works: Dictionary = FavourIndex._book(GameState.flags.get(AnvilFun.FLAG))
			return site in FavourIndex.ANVIL.SITES and not FavourIndex._done(FavourIndex._book(works.get("favours")), str(site))
	return false


static func _up(prop: Variant) -> bool:
	return is_instance_valid(prop) and prop is Node3D and not prop.is_queued_for_deletion() and prop.is_visible_in_tree()


## The course has to exist for this seed, and the board and course must both be ready.
## Each of these worlds has one race base. A start there comes after anything nearer.
static func _races(world: Node, planet: String, here: int, aboard: bool, titles: Array[String], foot_id: String = "") -> int:
	var races := world.get_node_or_null("Races") as Races
	if races == null or races.planet != planet or races._stands.is_empty():
		return here
	if aboard and not races._aboard():
		return here
	var records: Variant = GameState.flags.get("races")
	for d: Dictionary in races.defs:
		var site := int(d["course"]["site"])
		if foot_id != "" and (site != here or d["id"] != foot_id or d["ride"] != "foot"):
			continue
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
static func _finds(finds: Treasures, titles: Array[String], only: String = "") -> void:
	for e: Dictionary in finds.placed:
		if only != "" and e["id"] != only:
			continue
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

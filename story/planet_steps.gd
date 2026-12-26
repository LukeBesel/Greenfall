class_name PlanetSteps
extends RefCounted
## [v7planet] The card's hub steps per planet (docs/NEW_PLANET.md, "The card's hub steps").
## data/objectives.json and data/goals.json are one list for the game, written for Verdance's six
## stations (hub_fly_N, hub_wake_N, rocket_tier_N). A planet whose data/planets.json says
## "hub_steps": "generated" (the "_default"; Verdance says "shared") gets its own instead, made
## from its hubs[] here, so a planet with 2 or 8 hubs never leaves the card waiting for a hub that
## does not exist:
##   for each main-path hub k = 2..main_path (hub_defaults.main_path, in hubs[] order):
##     rocket_tier_T   when the rocket in use cannot keep k hubs (data/rockets.json tiers[].hubs)
##     hub_fly_k       hubs_seen >= k-1   why: the hub's `reason`, else its line in the
##                     planet's story.json, else the hub's `desc`
##     hub_wake_k      hubs_woken >= k-1  "Wake station k of N"
## They take the place of the shared hub steps in the objective chain (where the first one stood),
## and the shared hub goals are left out of the goal chain. "shared" (Verdance) changes nothing.

const KEYS: Array[String] = ["hubs_seen", "hubs_woken", "rocket_tier"]
const PREFIXES: Array[String] = ["hub_fly_", "hub_wake_", "rocket_tier_"]
const ROMAN: Array[String] = ["", "I", "II", "III", "IV", "V", "VI", "VII"]


## The planet the card is for: the globe's.
static func planet() -> String:
	return PlanetCfg.current_or("verdance")


## Keepsakes and CDs found on this planet, for a step or goal of its own that counts them ("Find
## Sam's lunch tin", "Find a CD on Ochre"). The stats count the whole collection, which travels with
## Lumi (LockerItems), so those steps were met on landing. -1: read the stat (Verdance, other keys).
static func finds_here(key: String) -> int:
	var p := planet()
	if p == "verdance" or not PlanetCfg.has(p):
		return -1
	match key:
		"treasures_found":
			return Treasures.found_on(p)
		"cds_found":
			if not Tunes.first_cd_found():
				return 1000  # the hidden CDs only show once Lumi owns the first one (Verdance's): never wait for them
			# The first CD can hold a song of another planet, but it was picked up at the Verdance pad.
			return Tunes.found().filter(func(id: Variant) -> bool: return Tunes.where_found(str(id)) == p).size()
		"crew_found":  # what the robots turned up while they cleaned (crew_finds.gd)
			return Treasures.crew_tally(p).x
		"others_found":  # what other people left at the later bases
			return Treasures.others_tally(p).x
	return -1


## A card may count the whole set but name one object or one base. Look up the current
## route id (Objectives._follow_route), never the translated label or a fixed step number.
## CDs are assigned to bases at load time, one per base, according to the tracks present.
const CARD_KEEPSAKES := {
	"ochre_sam_1": "lunch_tin", "ochre_sam_2": "shift_tally", "ochre_sam_3": "dust_goggles",
	"tw_keepsake": "keeper_log", "tw_keepsake2": "oil_can", "tw_keepsake3": "headset",
	"rime_keepsake": "thermos",
	"anvil_stamp": "approved_stamp", "anvil_roll": "adding_roll", "anvil_edwin": "name_plate",
}
const CARD_CD_BASES := {"tw_cd": "ore_barge", "rime_cd": "thaw_springs", "anvil_disc": "tipple_junction"}


static func _reachable_find(p: String, d: Dictionary) -> bool:
	var site := int(d.get("site", 0))
	return not Treasures.is_kept(str(d["id"])) and (HubPlan.is_home(p, site) or HubPlan.woken(site) or HubPlan.seen(site))


## The local beam and the rocket must agree. If the named find was collected early,
## another member of the set can still finish the count. Keep that fallback for old
## routes, missing tracks, inaccessible bases and cards asking for the whole set.
static func _requested_find(key: String) -> Dictionary:
	var ids: Array = GameState.flags.get("route_ids", [])
	var step := int(GameState.flags.get("objective_step", 0))
	if step < 0 or step >= ids.size():
		return {}
	var card := str(ids[step])
	var p := planet()
	if key == "treasures_found" and CARD_KEEPSAKES.has(card):
		for d: Dictionary in Treasures.list(p):
			if d["id"] == CARD_KEEPSAKES[card] and _reachable_find(p, d):
				return d
	elif key == "cds_found" and CARD_CD_BASES.has(card):
		for d: Dictionary in Treasures.cds(p):
			if HubPlan.entry(p, int(d["site"])).get("id") == CARD_CD_BASES[card] and _reachable_find(p, d):
				return d
	return {}


## Where the requested find lies, or the nearest eligible one for a general request.
## Return null for a different base so the card can point to the rocket.
static func find_spot(world: Node, key: String) -> Variant:
	var sites: OrbitSites = OrbitSites.of(world)
	if sites == null or not is_instance_valid(sites.so) or not is_instance_valid(sites.so.hub_frame):
		return null
	var patch: Node3D = world.get("patch") as Node3D
	if patch == null:
		return null
	var finds: Treasures = sites.so.hub_frame.node("Treasures") as Treasures
	if finds == null:
		return null
	var requested := _requested_find(key)
	var best: Variant = null
	var best_d: float = INF
	for e: Dictionary in finds.placed:
		if not requested.is_empty() and e["id"] != requested["id"]:
			continue
		if not leads_to(key, e["def"]) or bool(e.get("taken", false)) \
				or not is_instance_valid(e["node"]) or Treasures.is_kept(str(e["id"])):
			continue
		var at: Vector3 = (e["node"] as Node3D).global_position
		var d: float = patch.global_position.distance_to(at)
		if d < best_d:
			best_d = d
			best = at
	return best


## Whether a step that asks for `key` counts this find: "Find Sam's lunch tin" never leads to what
## somebody else left at the same base.
static func leads_to(key: String, def: Dictionary) -> bool:
	if key == "cds_found" or def.has("cd"):
		return key == "cds_found" and def.has("cd")
	return Treasures.list(planet()).any(func(d: Dictionary) -> bool: return d["id"] == def["id"])


## The base where the next missing keepsake or CD of this planet lies, for a step that asks for one while
## Lumi is somewhere else. Prefer the named find, then list order at a known base. -1: none.
static func find_site(key: String) -> int:
	var requested := _requested_find(key)
	if not requested.is_empty():
		return int(requested["site"])
	var p := planet()
	var all: Array = Treasures.cds(p) if key == "cds_found" else Treasures.list(p)
	for d: Dictionary in all:
		if _reachable_find(p, d):
			return int(d.get("site", 0))
	return -1


## Work of the planet's own on the card (a route step with "trail": Ochre's lamp roads). The node that
## runs it is in the group "planet_trail" and answers for the step: trail_target(def), where the marker
## stands (null: nowhere), and trail_site(def), the base to fly to first (-1: none).
static func trail(world: Node) -> Node:
	return world.get_tree().get_first_node_in_group("planet_trail") if world != null and world.is_inside_tree() else null


static func trail_target(world: Node, def: Dictionary) -> Dictionary:
	var node: Node = trail(world)
	var at: Variant = node.call("trail_target", def) if node != null else null
	return {"to": "place" if at is Vector3 else "", "pos": at, "row": []}


static func trail_site(world: Node, def: Dictionary) -> int:
	var node: Node = trail(world) if def.has("trail") else null
	return int(node.call("trail_site", def)) if node != null else -1


## [planet-guide] The card's extra help (crew tips, planet-wide markers, side bases, return offers,
## funded actions, pay shown on the card). On for every planet unless its planet.json says
## "features": {"guidance": false}. What only belongs to Verdance's own story asks for its id.
static func guided(p: String = "") -> bool:
	return PlanetCfg.has_feature(p if p != "" else planet(), "guidance")


static func generated(p: String) -> bool:
	return str(PlanetCfg.value(p, "hub_steps", "generated")) == "generated" and HubPlan.has_plan(p)


static func is_hub_step(d: Dictionary) -> bool:
	var id: String = str(d.get("id", ""))
	for pre: String in PREFIXES:
		if id.begins_with(pre):
			return true
	return str(d.get("type", "stat")) == "stat" and KEYS.has(str(d.get("key", "")))


## The planet's own hub steps, in card order.
static func steps_for(p: String) -> Array:
	var out: Array = []
	var total: int = HubPlan.main_total(p)
	var tier: int = 1
	var k: int = 1
	for e: Dictionary in HubPlan.entries(p):
		if HubPlan.is_home(p, int(e["site"])) or not HubPlan.is_main(p, int(e["site"])):
			continue
		k += 1
		while tier < RocketTiers.max_tier() and RocketTiers.hub_limit(tier) < k:
			tier += 1
			out.append({"id": "rocket_tier_%d" % tier, "type": "stat", "key": "rocket_tier", "target": tier,
				"text": "Upgrade the rocket to Mk %s" % (ROMAN[tier] if tier < ROMAN.size() else str(tier)),
				"why": _by_planet(p, "rocket_tier_%d" % tier), "_planet": p})
		out.append({"id": "hub_fly_%d" % k, "type": "stat", "key": "hubs_seen", "target": k - 1,
			"text": "Fly to the next base", "why": _fly_why(p, e, k), "_planet": p})
		out.append({"id": "hub_wake_%d" % k, "type": "stat", "key": "hubs_woken", "target": k - 1,
			"text": TranslationServer.translate("Wake base %d of %d") % [k, total],
			"why": _by_planet(p, "hub_wake_%d" % k), "_planet": p})
	return out


## The story objectives with the planet's hub steps in place of the shared ones.
static func objectives(chain: Array, p: String = "") -> Array:
	var pl: String = p if p != "" else planet()
	var mine: Dictionary = own_chain(pl)
	if mine.get("objectives") is Array:  # [planet-tidewell] the planet's own card chain
		return expand_own(mine["objectives"], pl)
	if not generated(pl):
		return chain
	var out: Array = []
	var at: int = -1
	for d: Variant in chain:
		if d is Dictionary and is_hub_step(d):
			if at < 0:
				at = out.size()
			continue
		out.append(d)
	if at < 0:
		at = out.size()
	var own: Array = steps_for(pl)
	for i: int in own.size():
		out.insert(at + i, own[i])
	return out


## The goal chain without the shared hub steps (the planet's own are on the objective chain).
static func goals(chain: Array, p: String = "") -> Array:
	var pl: String = p if p != "" else planet()
	var own: Dictionary = own_chain(pl)
	if own.get("goals") is Array:  # [planet-tidewell] the planet's own goals after its story steps
		return (own["goals"] as Array).duplicate(true)
	if not generated(pl):
		return chain
	return chain.filter(func(d: Variant) -> bool: return not (d is Dictionary and is_hub_step(d)))


## The planet's own line for a generated step: "steps": {"hub_wake_3": {"why": "..."}} in
## data/planets/<id>/story.json ("" when none: the shared by-prefix line is used).
static func _by_planet(p: String, id: String) -> String:
	var steps: Dictionary = PlanetFiles.read(p, "story.json").get("steps", {})
	return str((steps.get(id, {}) as Dictionary).get("why", ""))


static func _fly_why(p: String, e: Dictionary, k: int) -> String:
	if str(e.get("reason", "")) != "":
		return str(e["reason"])
	var r: String = _by_planet(p, "hub_fly_%d" % k)
	return r if r != "" else str(e.get("desc", ""))


# --- [planet-tidewell] A planet's own card chain ------------------------------------------------
## A planet with a data/planets/<id>/route.json gets its own card instead of Verdance's (whose first steps teach the bin, the scoop and the bench again).
## The file holds "objectives" (the story steps, same shape as data/objectives.json) and optionally
## "goals" (the goal card after them, same shape as data/goals.json; left out = the shared goals
## minus the shared hub steps). In "objectives" an entry {"hub": k} stands for hub k's generated
## steps (a rocket upgrade when the rocket cannot keep k hubs, hub_fly_k, hub_wake_k); {"hubs":
## "rest"} for every main-path hub not placed yet. Without the file nothing changes.
## A step may carry its own "hint": the card shows it once the player has stood still on the step for
## a while (Objectives._nudge_tick), or while the step waits (wait_flag, needs_bench). A goal may
## carry its own "why". A planet_pct step with bases still to come after it also offers the flight
## to the next one ("_flights", set here).
static func own_chain(p: String) -> Dictionary:
	return PlanetFiles.read(p, "route.json")


## The own chain's objectives with the {"hub": k} / {"hubs": "rest"} markers filled in.
static func expand_own(list: Array, p: String) -> Array:
	var by_hub: Dictionary = {}  # k -> [steps]
	var order: Array[int] = []
	var cur: int = 0
	for d: Dictionary in steps_for(p):
		var id: String = str(d.get("id", ""))
		if id.begins_with("hub_fly_"):
			cur = int(id.trim_prefix("hub_fly_"))
		var k: int = cur if not id.begins_with("rocket_tier_") else cur + 1
		if not by_hub.has(k):
			by_hub[k] = []
			order.append(k)
		(by_hub[k] as Array).append(d)
	var out: Array = []
	var used: Dictionary = {}
	for d: Variant in list:
		if not d is Dictionary:
			continue
		var e: Dictionary = d
		if e.has("hub"):
			var k: int = int(e["hub"])
			if by_hub.has(k) and not used.has(k):
				out.append_array(by_hub[k])
				used[k] = true
			continue
		if e.has("hubs"):
			for k2: int in order:
				if not used.has(k2):
					out.append_array(by_hub[k2])
					used[k2] = true
			continue
		var c: Dictionary = e.duplicate(true)
		c["_planet"] = p
		out.append(c)
	var more := false
	for i: int in range(out.size() - 1, -1, -1):
		if more and out[i].get("type") == "planet_pct":
			out[i]["_flights"] = true
		more = more or is_hub_step(out[i])
	return out

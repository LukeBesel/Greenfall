class_name Homeward
extends RefCounted
## [home] Homeward: the campaign across the Verdance system (data/homeward.json, docs/DECISIONS.md).
## Five fixed planets in a set order: Verdance (world 0) and four that were strip-mined and left
## under its trash. Each is a world in the Cradle Mode profile (its own save slot) that restores
## like Verdance. The rocket's interplanetary drive (Mk V Orbital, Mk VI Interplanetary) opens them;
## once every planet is restored, the Mk VII Homeward rocket is built at Verdance's Landing Yard,
## Lumi plants the last seed and launches up to the Cradle: the true ending (story/homecoming.gd).
##
## State lives in the profile (CradleMode.profile["homeward"], read and written only through
## CradleMode's profile API, so worlds2's save slots carry it):
##   pct      {planet id: best restoration 0..1}     drive   interplanetary drive tier (0, 5, 6, 7)
##   relics   [relic ids]                            picks   unspent Heirloom picks (one per restored planet)
##   answered the Cradle answered at Verdance        launched / done  the home launch / the ending played
##   beats    [story milestones and pending radio lines]
## Pure helpers (tests): planet_pct, system_pct, can_reach, drive_blocker.

const Settlement := preload("res://systems/settlement.gd")  # [x007] settlement receipts
## Rocket targets below this are planets (-100 - planet index); HOME is the launch to the Cradle.
const PLANET_BASE: int = -100
const HOME: int = -200
## The crew can finish Verdance during boarding. Keep earning the record
## and showing the title separate so the flight cannot eat the moment.
const ORBIT_LOG := "verdance_first_orbit"
const GREEN_LOG := "verdance_lights"
const GREEN_SHOWN := "verdance_lights_seen"
const SYSTEM_VOICE_DUE := "five_worlds_voice_pending"

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = PlanetFiles.homeward()
	return _cfg


static func planets() -> Array:
	return cfg().get("planets", [])


static func planet_def(k: int) -> Dictionary:
	var ps: Array = planets()
	return ps[k] if k >= 0 and k < ps.size() else {}


## [v7play] Release gate: a planet the release has not built yet stays closed. data/homeward.json
## planets[k].open (default true); false keeps it on the map with the "closed" line, no launch
## goes there and the goals that need it leave the chain (closed.hide_goals). Dev: --open-planets.
static func planet_open(k: int) -> bool:
	if DevHooks.has("open-planets"):
		return true
	if DevHooks.has("close-planets") and k > 0:  # [planets] tests and dev: a one-planet release (every planet after Verdance shut)
		return false
	return bool(planet_def(k).get("open", true))


## [v7play] True while the planet after the current one is closed (the release ends here for now).
static func next_closed() -> bool:
	var k: int = current_planet()
	return k >= 0 and k + 1 < planets().size() and not planet_open(k + 1)


## [end] The game ends on this planet: the next one is closed, so the way onward never opens here.
## Instead of the exit beat, the system map and the drive, the six stations call the Cradle home
## (systems/homeward_director.gd "The ending"). With --open-planets the campaign runs as before.
static func ends_here() -> bool:
	return next_closed()


## [end] The ending is on offer: the planet's leave gate is open (on Verdance: six stations awake)
## and the end card has not been closed yet. From here the card says "Go home", the finale plays at
## the home base and the end card follows; after it, free play.
static func ending_open() -> bool:
	return ends_here() and StoryArc.leave_open(current_planet()) and not GameState.flags.get(ToBeContinued.seen_flag(), false)


## [v7play] data/homeward.json "closed": the map line, WREN's lines and the goals hidden meanwhile.
static func closed_cfg() -> Dictionary:
	return cfg().get("closed", {})


## [v7play] Builds that have nothing to do while the next planet is closed (closed.hide_builds: the
## Telescope watches crews on other worlds). One already built stays.
static func hidden_builds() -> Array:
	return closed_cfg().get("hide_builds", []) if next_closed() else []


## [v7play] A goal that needs the next planet, hidden while that planet is closed.
## [planets] Also the goals the round game has nothing for yet (data/homeward.json later.goals: the old
## flat-world Ark and Heirloom goals, and the long "restore N planets" ones that would hold the
## card for hours), with every planet open.
static func goal_hidden(id: String) -> bool:
	if id in (later_cfg().get("goals", []) as Array):
		return true
	return next_closed() and id in (closed_cfg().get("hide_goals", []) as Array)


## [planets] data/homeward.json "later": goals and achievements kept out of the game while it has
## nothing that completes them (they stay in the data for saves and Steam).
static func later_cfg() -> Dictionary:
	return cfg().get("later", {})


static func planet_index(id: String) -> int:
	var ps: Array = planets()
	for i: int in ps.size():
		if str(ps[i]["id"]) == id:
			return i
	return -1


static func planet_name(k: int) -> String:
	return TranslationServer.translate(str(planet_def(k).get("name", "?")))


static func relic_def(id: String) -> Dictionary:
	return (cfg().get("relics", {}) as Dictionary).get(id, {})


static func drive_defs() -> Array:
	return cfg().get("drive", [])


static func drive_def(t: int) -> Dictionary:
	for d: Dictionary in drive_defs():
		if int(d["tier"]) == t:
			return d
	return {}


# --- Profile state ----------------------------------------------------------------------------

static func state() -> Dictionary:
	var p: Dictionary = CradleMode._p()
	var v: Variant = p.get("homeward")
	if not (v is Dictionary):
		v = {}
		p["homeward"] = v
	var s: Dictionary = v
	if not s.has("drive"):  # same shape as a loaded profile (sanitize), so saves round-trip exactly
		var full: Dictionary = sanitize(s)
		for k: String in full:
			if not s.has(k):
				s[k] = full[k]
	return s


## Only absorb floating point noise when combining a saved ratio and a
## projected gain. The older 0.0001 tolerance could span several cells.
const SHARE_EPS := 1e-10


## A loaded profile's homeward dict, cleaned (numbers back to ints after JSON).
static func sanitize(d: Variant) -> Dictionary:
	var out: Dictionary = {"pct": {}, "beats": [], "relics": [], "techs": [], "whole_cells": true}
	if not (d is Dictionary):
		return out
	var src: Dictionary = d
	var legacy := not bool(src.get("whole_cells", false))
	for k: Variant in src.get("pct", {}):
		var credit := clampf(float(src["pct"][k]), 0.0, 1.0)
		if legacy:
			# Preserve a previously charted destination even if the player
			# never flew there. Spotting it alone is not a chart.
			var mark := leave_pct(planet_index(str(k)))
			if mark > 0.0 and credit >= mark - 0.0001:
				credit = maxf(credit, mark)
		(out["pct"] as Dictionary)[str(k)] = credit
	out["seen"] = []  # [sysmap2] planet ids spotted early by the telescope
	for x: Variant in src.get("seen", []):
		(out["seen"] as Array).append(str(x))
	for k: String in ["beats", "relics", "techs"]:  # [pace2] techs: tools found on later planets
		for x: Variant in src.get(k, []):
			(out[k] as Array).append(str(x))
	# Older profiles can predate tool records. A completed planet can never raise its
	# best again, so recover its tools here without replaying the restoration rewards.
	for pid: String in out["pct"]:
		var source: int = planet_index(pid)
		if source >= 0 and planet_open(source):
			_grant_tools(pid, float(out["pct"][pid]), out["techs"], legacy)
	# A planet's way onward can wait for its story as well, and for more than the 15% every planet once
	# asked (leave_story_told). A save from before that rule keeps a way that was open. "ways": the planets asked.
	out["ways"] = []
	for x: Variant in src.get("ways", []):
		(out["ways"] as Array).append(str(x))
	for k: int in range(1, planets().size()):
		var id := str(planet_def(k).get("id", ""))
		if str(leave_def(k).get("story", "")) == "" or id in (out["ways"] as Array):
			continue
		(out["ways"] as Array).append(id)
		if float((out["pct"] as Dictionary).get(id, 0.0)) >= OLD_LEAVE - SHARE_EPS:
			(out["beats"] as Array).append(way_kept_beat(k))
	out["drive"] = int(src.get("drive", 0))
	out["rocket_tier"] = int(src.get("rocket_tier", 1))
	out["picks"] = int(src.get("picks", 0))
	out["parcels"] = WorldParcels.sanitize(src.get("parcels"))
	if src.has("flights"):
		out["flights"] = int(src["flights"])
	for k: String in ["answered", "launched", "done"]:
		out[k] = bool(src.get(k, false))
	return out


static func save() -> void:
	CradleMode.save_profile()


static func drive() -> int:
	return int(state().get("drive", 0))


## The rocket's interplanetary drive tier for the ship model's look: 0 (district hops only, Mk I-IV
## look from RocketTiers), 5 Orbital, 6 Interplanetary, 7 Homeward. Stable API for the "ship" helper.
static func drive_tier() -> int:
	return drive()


static func answered() -> bool:
	return bool(state().get("answered", false))


## A first departure opens the system when the Orbital drive becomes available.
## Previously visited worlds keep their return routes, even at zero local cleanup.
static func system_open() -> bool:
	if ends_here() and current_planet() == 0:  # [end] one planet: no system map, no "Other planets"
		return false
	if current_planet() > 0 or world_of(1) >= 0 or drive() >= 5 or (answered() and not first_repair_route()):
		return true
	var d5: Dictionary = drive_def(5)
	return not d5.is_empty() and progress_blocker(d5) == ""


## [pace2] "" when a drive tier's progress gates hold, including Verdance's repairs.
## requires_planet_pct [k, pct]: planet k restored to pct; requires_other_pct: any planet other
## than Verdance restored to pct (its chart). For Mk VII, drive_blocker
## also checks the full home meters and all five completed surveys.
static func progress_blocker(nd: Dictionary) -> String:
	var pp: Variant = nd.get("requires_planet_pct")
	if pp is Array and (pp as Array).size() >= 2:
		var k: int = int(pp[0])
		var need: float = float(pp[1])
		if leave_pct(k) > 0.0:
			return departure_blocker(k)
		# [pace2] or a base that far along there. [v6pace] Owner note 58: leaving a planet is not tied
		# to cleaning it. Each planet names its own leave gate (planets[k].leave.base_level); the
		# drive's or_base_level is the fallback.
		var ob: int = leave_base_level(k, int(nd.get("or_base_level", 0)))
		var base_ok: bool = ob > 0 and current_planet() == k and (int(GameState.world.get("hub_level", 1)) >= ob or Frontiers.bases_at_level(ob) > 0)
		var lh: Vector2i = leave_hubs(k)  # [v6pace] or that many hubs restored there (owner note 61)
		if lh.x > 0:
			base_ok = current_planet() == k and hubs_at_level(lh.y) >= lh.x
		# [v6pace] leave.pct_opens false (Verdance): only the stations open the way (the story gate),
		# so the drive can't come before the sixth station from the Bloom Core %.
		var pct_ok: bool = stored_pct(k) >= need - 0.0001 and (lh.x <= 0 or leave_pct_opens(k))
		if not pct_ok and not base_ok:
			if lh.x > 0:
				return TranslationServer.translate("Get %d old bases on %s to level %d (%d so far)") % [lh.x, planet_name(k), lh.y, hubs_at_level(lh.y) if current_planet() == k else 0]
			if ob > 0:
				return TranslationServer.translate("Restore %s to %d%% (%d%%) or get a base to level %d") % [planet_name(k), int(round(need * 100.0)), int(floor(stored_pct(k) * 100.0)), ob]
			return TranslationServer.translate("Restore %s to %d%% (%d%%)") % [planet_name(k), int(round(need * 100.0)), int(floor(stored_pct(k) * 100.0))]
	if nd.has("requires_other_pct"):
		var need2: float = float(nd["requires_other_pct"])
		var best: float = 0.0
		for k2: int in range(1, planets().size()):
			best = maxf(best, stored_pct(k2))
		if best < need2 - 0.0001:
			return TranslationServer.translate("Restore another planet to %d%% (best %d%%)") % [int(round(need2 * 100.0)), int(floor(best * 100.0))]
	return ""


## [v6pace] The base level on planet k that opens the way onward (data/homeward.json
## planets[k].leave.base_level), or `fallback` when the planet names none.
static func leave_base_level(k: int, fallback: int = 0) -> int:
	var lv: Variant = leave_def(k)
	return int((lv as Dictionary).get("base_level", fallback)) if lv is Dictionary else fallback


## [planets] Planet k's leave gate (data/homeward.json planets[k].leave). While the planet after it
## is shut (a one-planet release: "open": false, or --close-planets) its leave.closed block is the
## gate instead: on Verdance the six stations that call the Cradle home, as before the planets opened.
static func leave_def(k: int) -> Dictionary:
	var lv: Variant = planet_def(k).get("leave", {})
	if not (lv is Dictionary):
		return {}
	var cl: Variant = (lv as Dictionary).get("closed", null)
	if cl is Dictionary and k >= 0 and k + 1 < planets().size() and not planet_open(k + 1):
		return cl
	return lv


## [v6pace] Whether planet k's drive also opens from its restoration % (requires_planet_pct) when the
## planet names a stations gate (planets[k].leave.pct_opens, default true).
static func leave_pct_opens(k: int) -> bool:
	var lv: Variant = leave_def(k)
	return bool((lv as Dictionary).get("pct_opens", true)) if lv is Dictionary else true


## [v6pace] (hubs, level): planet k's leave gate by hubs restored (planets[k].leave.hubs hubs at
## leave.hub_level or better), (0, 0) when it names none.
static func leave_hubs(k: int) -> Vector2i:
	var lv: Variant = leave_def(k)
	if not (lv is Dictionary) or int((lv as Dictionary).get("hubs", 0)) <= 0:
		return Vector2i.ZERO
	return Vector2i(int((lv as Dictionary)["hubs"]), int((lv as Dictionary).get("hub_level", 2)))


## [planets] Planet k's clean share that opens the way onward (data/homeward.json planets[k].leave.pct,
## the HUD planet %: SiteManager.planet_fraction), 0 when the planet names none (old gates apply).
static func leave_pct(k: int) -> float:
	var lv: Variant = leave_def(k)
	return float((lv as Dictionary).get("pct", 0.0)) if lv is Dictionary else 0.0


## [planets] True once planet k is clean enough to move on (its leave.pct reached on planet_clean).
## Keep legacy chart credit: once planet k's exit beat has played (its gift is in the meters and
## WREN announced the next chart), a later, higher leave.pct does not close the way again. Verdance
## keeps its own gate (its beat can be marked silently on old saves, and its repairs still apply).
static func leave_ready(k: int) -> bool:
	var need: float = leave_pct(k)
	if need <= 0.0:
		return false
	return (clean_share(k) >= need - SHARE_EPS and leave_story_told(k)) or (k > 0 and (beat_done(StoryArc.exit_beat(k)) or beat_done(way_kept_beat(k))))


## A later planet can name the card's step its way onward belongs to (planets[k].leave.story), as
## Verdance waits for its bases and the rocket's repair: its clean share opens the way once the card
## has come that far. HomewardDirector marks it, so it also holds while Lumi is on another planet. A planet
## he left before that rule has no mark: its save says where its card stands.
static func leave_story_told(k: int) -> bool:
	if str(leave_def(k).get("story", "")) == "" or beat_done(leave_story_beat(k)) or beat_done(StoryArc.exit_beat(k)) or beat_done(way_kept_beat(k)):
		return true
	var wi := world_of(k) if k != current_planet() else -1
	return wi >= 0 and bool(RemoteProgress.snapshot(CradleMode.worlds()[wi]).get("way_told", false))


## Planet k's way onward was open before it asked for its story (sanitize): it stays open.
const OLD_LEAVE: float = 0.15


static func way_kept_beat(k: int) -> String:
	return "%s_way_kept" % str(planet_def(k).get("id", ""))


static func leave_story_beat(k: int) -> String:
	return "%s_way" % str(planet_def(k).get("id", ""))


## Fresh Verdance globes require the five workshop receipts. Older saves may
## have only aggregate counts. Never check local towns on another planet.
static func first_repair_route() -> bool:
	return bool(GameState.flags.get("verdance_repair_route", false)) and current_planet() == 0 \
		and world_of(1) < 0 and drive() < 5


## The HUD percentage is one requirement. WREN, the drive and the map must also
## wait for the actual towns and fittings, regardless of the order of arrival.
static func repair_blocker() -> String:
	if not first_repair_route():
		return ""
	for e: Dictionary in HubPlan.entries("verdance"):
		var site := int(e["site"])
		if site == 0 or not HubPlan.is_main("verdance", site):
			continue
		var piece := str((e.get("piece", {}) as Dictionary).get("id", ""))
		if not HubPlan.woken(site) or (piece != "" and not GameState.flags.get("rocket_piece_" + piece, false)) \
				or (piece == "plates" and GameState.flags.get("rocket_frame_bent", false)):
			return TranslationServer.translate("Wake the %s (%s)") % [HubPlan.landmark_name("verdance", site), HubPlan.hub_name("verdance", site)]
		if piece == "repair" and not Hub.rocket_built():
			return TranslationServer.translate("Build the rocket") + " · " + HubPlan.hub_name("verdance", site)
	return ""


static func departure_blocker(k: int) -> String:
	if not leave_ready(k):
		return leave_text(k)
	return repair_blocker() if k == 0 else ""


## Use the same credit for the map, telescope and gates as store_current.
## Later tools can raise it without losing restoration earned on an older save.
static func clean_share(k: int) -> float:
	return maxf(stored_pct(k), minf(cap_for(k), planet_clean(k)))


## Only mark an estimate where parked work actually raised the shown
## percentage. The active globe always has a live survey.
static func projected(k: int) -> bool:
	if k < 0 or k == current_planet():
		return false
	var wi := world_of(k)
	if wi < 0:
		return false
	var w: Dictionary = CradleMode.worlds()[wi]
	if RemoteProgress.estimate_gain(w) <= 0.0:
		return false
	var base := maxf(stored_pct(k), minf(cap_for(k), RemoteProgress.saved_pct(w)))
	return clean_share(k) > base + SHARE_EPS


## [planets] "Clean 15% of base areas (13% now)": the one line the gate shows while it is shut.
static func leave_text(k: int) -> String:
	if clean_share(k) >= leave_pct(k) - SHARE_EPS and not leave_story_told(k):
		return planet_name(k) + " · " + TranslationServer.translate("Clean enough. Follow the card to find the way on.")
	# Match leave_ready even when a saved share is just below the threshold.
	var progress := floori((clean_share(k) + SHARE_EPS) * 100.0)
	return planet_name(k) + " · " + TranslationServer.translate("Clean %d%% of base areas (%d%% now)") % [roundi(leave_pct(k) * 100.0), progress]


## Hubs of the world Lumi is on at base level `l` or better: the round planet's sites
## (SiteManager.levels, the start hub's from its Hub), else the flat districts.
static func hubs_at_level(l: int) -> int:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var os_: OrbitSites = OrbitSites.of(tree.current_scene) if tree and tree.current_scene else null
	if os_ == null or os_.sm == null:
		return Frontiers.bases_at_level(l)
	var n: int = 0
	for i: int in os_.sm.levels.size():
		var lv: int = int(GameState.world.get("hub_level", 1)) if i == 0 else os_.sm.levels[i]
		if lv >= l and (i == 0 or os_.sm.built[i] != 0):
			n += 1
	return n


static func done() -> bool:
	return bool(state().get("done", false))


static func picks() -> int:
	return int(state().get("picks", 0))


static func relics() -> Array:
	return state()["relics"]


# --- [pace2] Tech from later planets (return trips) -------------------------------------------

static func techs() -> Array:
	var s: Dictionary = state()
	if not (s.get("techs") is Array):
		s["techs"] = []
	return s["techs"]


static func has_tech(id: String) -> bool:
	return id in techs() or DevHooks.has("all-tech")


static func tech_defs() -> Array:
	return cfg().get("tech", [])


static func tech_def(id: String) -> Dictionary:
	for t: Dictionary in tech_defs():
		if str(t.get("id", "")) == id:
			return t
	return {}


static func tech_name(id: String) -> String:
	return TranslationServer.translate(str(tech_def(id).get("name", id)))


## Locked research and the last restoration goal use the same threshold
## as the maps. A checked-off tool is already in the hold.
static func tech_hint(id: String) -> String:
	if not has_tech(id):
		return StoryArc.tool_goal(id)
	var pid: String = str(tech_def(id).get("planet", ""))
	var pname: String = pid
	for k: int in planets().size():
		if str(planet_def(k).get("id", "")) == pid:
			pname = planet_name(k)
	return TranslationServer.translate("Needs %s: found on %s") % [tech_name(id), pname]


## [end] A tech whose source planet is closed in this release can't be found: it caps nothing, and
## the research that needs it is left out of the tree (Research.hidden).
static func tech_closed(id: String) -> bool:
	var k: int = planet_index(str(tech_def(id).get("planet", "")))
	return k >= 0 and not planet_open(k)


## Highest restoration planet k can reach with the tech found so far (1.0 = no cap).
static func cap_for(k: int) -> float:
	var cap: float = 1.0
	for pair: Variant in planet_def(k).get("needs_tech", []):
		if pair is Array and (pair as Array).size() >= 2 and not has_tech(str(pair[0])) and not tech_closed(str(pair[0])):
			cap = minf(cap, float(pair[1]))
	return cap


## The tech still missing for planet k's next step (its lowest cap), or "".
static func blocking_tech(k: int) -> String:
	var best: String = ""
	var cap: float = 2.0
	for pair: Variant in planet_def(k).get("needs_tech", []):
		if pair is Array and (pair as Array).size() >= 2 and not has_tech(str(pair[0])) and not tech_closed(str(pair[0])) and float(pair[1]) < cap:
			cap = float(pair[1])
			best = str(pair[0])
	return best


## Grants the tech found on planet k once its restoration reaches each tech's `at`. Returns new ids.
static func grant_techs(k: int) -> Array[String]:
	return _grant_tools(str(planet_def(k).get("id", "")), stored_pct(k), techs())


static func _grant_tools(pid: String, fraction: float, owned: Array, legacy: bool = false) -> Array[String]:
	var out: Array[String] = []
	var slack := 0.0001 if legacy else SHARE_EPS
	for t: Dictionary in tech_defs():
		var id: String = str(t.get("id", ""))
		if str(t.get("planet", "")) == pid and not (id in owned) and fraction >= float(t.get("at", 0.25)) - slack:
			owned.append(id)
			out.append(id)
	return out


static func beat_done(key: String) -> bool:
	return key in (state()["beats"] as Array)


static func mark_beat(key: String) -> void:
	if not beat_done(key):
		(state()["beats"] as Array).append(key)
		save()


## The last seed is in the ground. Verdance's own save knows (flags.home_last_seed); the beat tells
## the other planets, whose flags are their own.
const SEED_BEAT := "home_last_seed"


static func seed_planted() -> bool:
	return bool(GameState.flags.get("home_last_seed", false)) if current_planet() == 0 else beat_done(SEED_BEAT)


static func stored_pct(k: int) -> float:
	return float((state()["pct"] as Dictionary).get(str(planet_def(k).get("id", "")), 0.0))


## The system planet the player is on (-1 on a "beyond the system" Cradle Mode world).
static func current_planet() -> int:
	var w: Dictionary = CradleMode.current_world()
	if w.has("planet"):  # worlds2's key: the planet id ("ochre"); an int index is read too
		var v: Variant = w["planet"]
		return planet_index(str(v)) if v is String else int(v)
	return 0 if int(w.get("index", 0)) == 0 else -1


static func _planet_of(w: Dictionary) -> int:
	if not w.has("planet"):
		return -1
	var v: Variant = w["planet"]
	return planet_index(str(v)) if v is String else int(v)


## Profile world index of planet k, or -1 if not visited yet.
static func world_of(k: int) -> int:
	var ws: Array = CradleMode.worlds()
	for i: int in ws.size():
		var w: Dictionary = ws[i]
		if (k == 0 and int(w.get("index", -1)) == 0) or _planet_of(w) == k:
			return i
	return -1


# --- Restoration (pure) -----------------------------------------------------------------------

## Restoration 0..1 of a non-Verdance planet from its numbers.
static func planet_pct(def: Dictionary, thriving: int, bases_l5: int, start_share: float) -> float:
	var w: Dictionary = cfg().get("weights", {})
	var p: float = float(w.get("thriving", 0.5)) * minf(1.0, float(thriving) / maxf(1.0, float(def.get("thriving", 100))))
	p += float(w.get("bases", 0.3)) * minf(1.0, float(bases_l5) / maxf(1.0, float(def.get("bases", 1))))
	p += float(w.get("start", 0.2)) * minf(1.0, start_share / maxf(0.01, float(cfg().get("start_ratio", 0.6))))
	return clampf(p, 0.0, 1.0)


## Mean restoration of the whole system from per-planet values.
static func system_pct_of(values: Array) -> float:
	var n: int = maxi(1, planets().size())
	var t: float = 0.0
	for v: Variant in values:
		t += clampf(float(v), 0.0, 1.0)
	return t / n


static func system_pct() -> float:
	var vals: Array = []
	for k: int in planets().size():
		vals.append(stored_pct(k))
	return system_pct_of(vals)


static func restored(k: int) -> bool:
	return stored_pct(k) >= 1.0


## The system average can round up while one planet is still short.
static func all_restored() -> bool:
	for k: int in planets().size():
		if not restored(k):
			return false
	return true


## Live restoration of the current world, if it is a system planet: the HUD's planet % (owner's
## design, Dec 8: the % that matters is the one the HUD shows, SiteManager.planet_fraction over
## every hub region), on every planet, Verdance too (it was the Bloom Core charge, flags.core_charge,
## which now only drives the Bloom Core's own ring and beats). With no globe up (tests, loading)
## there is nothing new to measure: the stored value. store_current keeps the best (never drops)
## and caps it at cap_for (needs_tech) as before.
static func measure_current() -> float:
	var k: int = current_planet()
	if k < 0:
		return 0.0
	var f: float = hud_fraction(false)
	return f if f >= 0.0 else stored_pct(k)


## Tests: the walked globe's planet % (>= 0) without a globe; -1 = read the real one.
static var hud_override: float = -1.0
static var _hud_val: float = -1.0
static var _hud_ms: int = 0
static var _hud_sm: int = 0  # the SiteManager it was read from (instance id)


## [away] The HUD's planet % (0..1) of the globe Lumi walks (OrbitSites.planet_fraction), or -1 with
## no globe up. `cached`: the value from the last 0.25 s on the same globe (it walks every hub-region
## cell: a few ms on Anvil, so callers that ask every frame share one walk).
static func hud_fraction(cached: bool = true) -> float:
	if hud_override >= 0.0:
		return hud_override
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var os_: OrbitSites = OrbitSites.of(tree.current_scene) if tree and tree.current_scene else null
	if os_ == null or os_.sm == null:
		return -1.0
	var now: int = Time.get_ticks_msec()
	var id: int = os_.sm.get_instance_id()
	if cached and _hud_sm == id and _hud_val >= 0.0 and now - _hud_ms < 250:
		return _hud_val
	_hud_val = clampf(os_.planet_fraction(), 0.0, 1.0)
	_hud_ms = now
	_hud_sm = id
	return _hud_val


## [away] How clean planet k is (0..1), as the HUD's planet % counts it: live on the planet Lumi
## walks; on another visited planet the % its save holds plus what its crews have cleaned since
## (RemoteProgress.estimate_gain: play time only); an older save without those numbers starts
## from the stored % instead; 0 for a planet not visited yet. The leave gate and the system map
## read this; the stored % (stored_pct) is the best value kept for relics, techs and the system %.
static func planet_clean(k: int) -> float:
	if k < 0 or k >= planets().size():
		return 0.0
	if k == current_planet():
		var f: float = hud_fraction()
		return f if f >= 0.0 else stored_pct(k)
	var wi: int = world_of(k)
	if wi < 0:
		return 0.0
	var w: Dictionary = CradleMode.worlds()[wi]
	var base: float = RemoteProgress.saved_pct(w)
	if base < 0.0:
		base = stored_pct(k)
	return clampf(base + RemoteProgress.estimate_gain(w), 0.0, 1.0)


## Raises the stored value of the current planet (never lowers). Returns planets newly restored.
static func store_current(v: float) -> Array[int]:
	var out: Array[int] = []
	var k: int = current_planet()
	if k < 0:
		return out
	var id: String = str(planet_def(k).get("id", ""))
	var old: float = stored_pct(k)
	var now: float = maxf(old, minf(clampf(v, 0.0, 1.0), cap_for(k)))  # [pace2] capped until later-planet tech
	if now <= old:
		return out
	(state()["pct"] as Dictionary)[id] = now
	for tid: String in grant_techs(k):  # [pace2]
		EventBus.toast.emit(TranslationServer.translate("New tech: %s. %s") % [tech_name(tid), TranslationServer.translate(str(tech_def(tid).get("desc", "")))], "story")
	if old < 1.0 and now >= 1.0:
		if k == 0 and not ends_here() and not beat_done(GREEN_LOG):
			(state()["beats"] as Array).append(GREEN_LOG)
		# Save the last report with the earned survey. Loading a completed
		# profile or viewing a crew forecast never queues a new transmission.
		if not ends_here() and not done() and drive() < 7 and all_restored() and not beat_done(SYSTEM_VOICE_DUE):
			(state()["beats"] as Array).append(SYSTEM_VOICE_DUE)
		out.append(k)
		var relic: String = str(planet_def(k).get("relic", ""))
		var had_relic: bool = relic in relics()
		if relic != "" and not had_relic:
			relics().append(relic)
		# Legacy profiles could already hold a relic at 99.99%. Do not
		# award a second pick for finishing those last few cells.
		if k > 0 and not had_relic:
			state()["picks"] = picks() + 1
	mirror_stats()
	save()
	return out


## Profile numbers copied into this world's stats (goals, achievements and designs read them).
static func mirror_stats() -> void:
	GameState.stats["system_pct"] = float(int(floor(system_pct() * 100.0 + 0.0001)))
	var n: int = 0
	for k: int in planets().size():
		if restored(k):
			n += 1
	GameState.stats["planets_restored"] = float(n)
	GameState.stats["relics_found"] = float(relics().size())
	GameState.stats["drive_tier"] = float(drive())
	var visited: int = 0
	for k: int in planets().size():
		if world_of(k) >= 0:
			visited += 1
	GameState.stats["planets_visited"] = float(visited)
	if state().has("flights"):
		GameState.stats["planet_flights"] = maxf(float(GameState.stats.get("planet_flights", 0.0)), float(state()["flights"]))
	if done():
		GameState.stats["homecoming"] = 1.0


# --- Reach ------------------------------------------------------------------------------------

## Whether planet k has its chart: the previous planet is restored to chart_at (pure).
static func charted(k: int, pcts: Array) -> bool:
	if k <= 0:
		return true
	# [v7play] planets[k-1].leave.chart "leave": the way to planet k is charted once k-1's own exit beat
	# has played (on Verdance: six stations awake; Signal Heights gives the star chart), not only at
	# chart_at. Verdance's % is its Bloom Core charge, which is not tied to the stations.
	if leave_pct(k - 1) > 0.0:  # [planets] the previous planet's clean share charts the way (pcts = planet_clean)
		# A chart earned under an older, lower gate stays earned (leave_ready).
		return (float(pcts[k - 1]) >= leave_pct(k - 1) - SHARE_EPS and leave_story_told(k - 1)) or (k > 1 and (beat_done(StoryArc.exit_beat(k - 1)) or beat_done(way_kept_beat(k - 1))))
	var lv: Variant = leave_def(k - 1)
	if lv is Dictionary and str((lv as Dictionary).get("chart", "")) == "leave" and beat_done(StoryArc.exit_beat(k - 1)):
		return true
	return float(pcts[k - 1]) >= float(cfg().get("chart_at", 0.5)) - 0.0001


## "" if the drive and charts reach planet k (pure given values).
static func reach_blocker(k: int, drive_t: int, pcts: Array) -> String:
	var d: Dictionary = planet_def(k)
	if d.is_empty():
		return "unknown"
	if drive_t < int(d.get("nav", 0)):
		return TranslationServer.translate("Needs the %s drive") % TranslationServer.translate(str(drive_def(int(d.get("nav", 5))).get("name", "")))
	if not charted(k, pcts):
		if leave_pct(k - 1) > 0.0:  # [planets]
			return leave_text(k - 1)
		return TranslationServer.translate("No chart yet: restore %s to %d%%") % [planet_name(k - 1), int(round(float(cfg().get("chart_at", 0.5)) * 100.0))]
	return ""


## Per planet, the larger of the stored % and the live clean share ([planets] planet_clean: the HUD %
## here, the save's % plus the away crews' estimate elsewhere).
static func pct_list() -> Array:
	var out: Array = []
	for k: int in planets().size():
		out.append(clean_share(k))
	return out


static func can_reach(k: int) -> bool:
	return flight_blocker(k) == ""


## Already visited planets keep their routes even if a restored save has a
## lower local clean share. New destinations need a chart and a working ship.
static func flight_blocker(k: int) -> String:
	if k >= 0 and world_of(k) >= 0:
		return ""
	if k > 0 and CradleMode.index_held(str(planet_def(k).get("id", ""))):  # [O123]
		return TranslationServer.translate("A save of %s is still on this computer but is not linked to this profile") % planet_name(k)
	if k > 0 and first_repair_route():
		var why := departure_blocker(0)
		if why != "":
			return why
	return reach_blocker(k, drive(), pct_list())


# --- [sysmap2] Discovery ------------------------------------------------------------------------
# Planets are found strictly in campaign order (data/homeward.json). Planet k shows on the system
# map once planet k-1 is discovered and either reaches discover_at, was spotted by the telescope
# (state "seen", see spot()) or Lumi has been to k. Unlocked (travel allowed) = discovered and
# reach_blocker() clear (the chart at chart_at and the drive tier).

## Pure: is planet k discovered, given per-planet restoration, the spotted ids and visited flags.
static func discovered_of(k: int, pcts: Array, seen: Array, visited: Array) -> bool:
	if k <= 0:
		return true
	if k >= planets().size() or not discovered_of(k - 1, pcts, seen, visited):
		return false
	if k < visited.size() and bool(visited[k]):
		return true
	if str(planet_def(k).get("id", "")) in seen:
		return true
	var at: float = float(cfg().get("discover_at", 0.25))
	if leave_pct(k - 1) > 0.0:  # [planets] found when the planet before it opens the way
		at = minf(at, leave_pct(k - 1))
		if k > 1 and beat_done(StoryArc.exit_beat(k - 1)):  # a legacy chart stays found (charted)
			return true
	return float(pcts[k - 1]) >= at - SHARE_EPS


static func _visited_list() -> Array:
	var out: Array = []
	for k: int in planets().size():
		out.append(k == current_planet() or world_of(k) >= 0)
	return out


static func discovered(k: int) -> bool:
	var seen: Array = state().get("seen", [])
	if k == 1 and first_repair_route() and str(planet_def(k)["id"]) not in seen and departure_blocker(0) != "":
		return false
	return discovered_of(k, pct_list(), seen, _visited_list())


## Travel allowed: discovered, charted and the drive reaches it (or Lumi is already there).
static func unlocked(k: int) -> bool:
	return k == current_planet() or (discovered(k) and can_reach(k))


## How many planets are discovered (they always form a prefix of the campaign order).
static func discovered_count() -> int:
	var n: int = 0
	while n < planets().size() and discovered(n):
		n += 1
	return n


## The telescope spotted planet k. Only the next undiscovered planet in order can be spotted.
## Returns true if this revealed it.
static func spot(k: int) -> bool:
	if k <= 0 or k >= planets().size() or discovered(k) or k != discovered_count():
		return false
	(state()["seen"] as Array).append(str(planet_def(k).get("id", "")))
	save()
	return true


# --- Drive upgrades ---------------------------------------------------------------------------

static func next_drive() -> Dictionary:
	if ends_here():  # [end] no drive is sold where the game ends: there is nowhere to fly to
		return {}
	var t: int = drive()
	for d: Dictionary in drive_defs():
		if int(d["tier"]) > t:
			return d
	return {}


## Cost keys are currency ids (cubes, parts).
static func _cur(k: String) -> String:
	return k


static func cost_ok(cost: Dictionary) -> bool:
	for k: String in cost:
		if not GameState.can_afford(_cur(k), BigNum.from_float(float(cost[k]))):
			return false
	return true


## "" if the next drive tier can be built here and now, else why not (translated).
static func drive_blocker(at_home_site: bool = false) -> String:
	var nd: Dictionary = next_drive()
	if nd.is_empty():
		return TranslationServer.translate("The Homeward rocket is built")
	var flag: String = str(nd.get("requires_flag", ""))
	if flag == "cradle_answered" and not answered():
		return TranslationServer.translate("The Cradle has to answer first (Cradle Returns)")
	var pb: String = progress_blocker(nd)  # [pace2]
	if pb != "":
		return pb
	if bool(nd.get("requires_home", false)) and not StoryArc.full():  # [v7arc] fuel and power for home
		return TranslationServer.translate("Needs full fuel and power. %s") % StoryArc.meter_text()
	if relics().size() < int(nd.get("requires_relics", 0)):
		return TranslationServer.translate("Needs %d planet relics (%d)") % [int(nd["requires_relics"]), relics().size()]
	var required: float = float(nd.get("requires_system", 0.0))
	if required >= 1.0:
		if not all_restored():
			return StoryArc.route_hint()
	elif system_pct() < required - 0.0001:
		return TranslationServer.translate("Restore every planet first (%d%%)") % int(floor(system_pct() * 100.0))
	if bool(nd.get("home_only", false)) and not at_home_site:
		return TranslationServer.translate("Build it at Verdance's Landing Yard")
	if not cost_ok(nd.get("cost", {})):
		var need := Currencies.need_text(nd.cost, true)
		if not need.is_empty():
			return need
		return TranslationServer.translate("Not enough %s or Parts") % Currencies.local_unit()
	return ""


static func buy_drive(at_home_site: bool = false) -> bool:
	if drive_blocker(at_home_site) != "":
		return false
	var nd: Dictionary = next_drive()
	if nd.is_empty():
		return false
	var tier := int(nd["tier"])
	var cost: Dictionary = nd.get("cost", {})
	if CradleMode.persist and not cost.is_empty():
		if not _pay_drive(tier, cost):
			return false
	else:
		_spend_drive(tier, cost)
	state()["drive"] = tier
	mirror_stats()
	save()
	EventBus.toast.emit(TranslationServer.translate("Rocket drive built: %s.") % TranslationServer.translate(str(nd["name"])), "story")
	return true


static func _spend_drive(tier: int, cost: Dictionary) -> void:
	for k: String in cost:
		GameState.spend(_cur(k), BigNum.from_float(float(cost[k])))
	GameState.inc_stat("drive_upgrades")
	GameState.stats["drive_tier"] = float(tier)


## The price lives in a world, the drive in its profile. Stage only a unique
## token there until the world has saved the payment and upgrade together.
## An interruption on either side of that write is resolved in load_profile.
static func _pay_drive(tier: int, cost: Dictionary) -> bool:
	if current_planet() < 0 or SaveManager.slot != int(CradleMode.current_world().get("slot", -1)):
		return false
	SaveManager.finish_write()
	var token := Crypto.new().generate_random_bytes(16).hex_encode()
	CradleMode.profile["pending_drive"] = token
	if token.is_empty() or not CradleMode.save_profile():
		CradleMode.profile.erase("pending_drive")
		return false
	var funds := GameState.currencies.duplicate()
	var carry: Variant = GameState.flags.get("whole_carry")
	if carry is Dictionary:
		carry = carry.duplicate()
	var old := GameState.stats.duplicate()
	var previous: Variant = GameState.flags.get("drive_payment")
	GameState.flags["drive_payment"] = token
	var staged: Variant = Settlement.stage_drive(tier, token, cost)  # [x007] world half of the receipt
	_spend_drive(tier, cost)
	var paid := SaveManager.save_game()
	CradleMode.profile.erase("pending_drive")
	if paid:
		Settlement.commit_drive()  # [x007] profile half, published with the tier by buy_drive's save()
		# Keep the receipt: the world can still load its older .bak (a damaged newest slot file).
		CradleMode.profile[PAID_DRIVE] = {"tier": tier, "slot": SaveManager.slot, "token": token, "cost": cost.duplicate()}
		return true
	Settlement.unstage_drive(staged)
	# A refused write must not spend a balance or count a refund as income.
	if carry == null:
		GameState.flags.erase("whole_carry")
	else:
		GameState.flags["whole_carry"] = carry
	if previous == null:
		GameState.flags.erase("drive_payment")
	else:
		GameState.flags["drive_payment"] = previous
	for key: String in ["drive_tier", "drive_upgrades"]:
		if old.has(key):
			GameState.stats[key] = old[key]
		else:
			GameState.stats.erase(key)
	for k: String in cost:
		var id := _cur(k)
		GameState.currencies[id] = funds[id]
		EventBus.currency_changed.emit(id, funds[id])
	return false


const PAID_DRIVE := "paid_drive"


## A world that loads a checkpoint from before the last drive payment (load_game's .bak fallback)
## pays that price again: the profile keeps the drive either way. Call before the shared Parts
## wallet is restored, which replaces the world's Parts with the newer receipt when it applies.
static func settle_paid_drive() -> void:
	var r: Variant = CradleMode.profile.get(PAID_DRIVE)
	if not (r is Dictionary) or int(r.get("slot", -1)) != SaveManager.slot or drive() < int(r.get("tier", 99)):
		return
	if GameState.flags.get("drive_payment") == r.get("token") or not (r.get("cost") is Dictionary):
		return
	for k: String in r.cost:
		var id := _cur(k)
		var have := GameState.get_currency(id)
		var price := BigNum.from_float(float(r.cost[k]))
		GameState.spend(id, price if have.gte(price) else have)
	GameState.flags["drive_payment"] = r.token
	GameState.stats["drive_tier"] = float(r.tier)
	GameState.inc_stat("drive_upgrades")


static func cost_text(cost: Dictionary) -> String:
	var bits: Array[String] = []
	for k: String in cost:
		bits.append(L10nFmt.amount(k, float(cost[k]), false))
	return "  ".join(bits)


# --- Travel -----------------------------------------------------------------------------------

## [orbC] What Lumi brings to planet k (data/homeward.json planets[k].arrival): the tools and
## bots of the planets before it, so each bigger planet starts further along and never plays
## slower than Verdance. No robot is there before the player has built one (Lucas, 26 Dec 2026). Keys (all optional): research_tier (grants every research below that
## tier), crews (robot types whose upgrades from earlier planets count here), robot_tier {type: Mk index
## the first one built has}, cubes, parts,
## seeds (also unlocks seeds).
static func arrival_kit(k: int) -> Dictionary:
	return (planet_def(k).get("arrival", {}) as Dictionary).duplicate(true) if k > 0 else {}


## Existing saves contribute their fleet levels the next time Lumi leaves.
## Keep a snapshot on that planet's record, without reading any other slot.
static func archive_crew_upgrades(w: Dictionary, upgrades: Dictionary = GameState.upgrades) -> void:
	if current_planet() < 0:
		return
	var types: Array = Economy.robot_cfg.get("arrival_upgrades", {}).get("robots", [])
	var levels: Dictionary = {}
	for id: String in upgrades:
		var def: Dictionary = Economy.upgrade_defs.get(id, {})
		if def.get("robot", "") in types and int(upgrades[id]) > 0:
			levels[id] = int(upgrades[id])
	if not levels.is_empty():
		w["crew_upgrades"] = levels


## Only the destination's "crews" keep their upgrades from earlier planets. Take the best previous level, never a sum across planets.
static func arrival_upgrades(k: int) -> Dictionary:
	var cfg_: Dictionary = Economy.robot_cfg.get("arrival_upgrades", {})
	var cap := int(cfg_.get("levels", {}).get(str(planet_def(k).get("id", "")), 0))
	var levels: Dictionary = {}
	if k <= 0 or cap <= 0:
		return levels
	var bots: Array = arrival_kit(k).get("crews", [])
	for earlier: int in k:
		var wi := world_of(earlier)
		if wi < 0:
			continue
		var saved: Variant = CradleMode.worlds()[wi].get("crew_upgrades")
		if not (saved is Dictionary):
			continue
		for id: String in saved:
			var def: Dictionary = Economy.upgrade_defs.get(id, {})
			var bot := str(def.get("robot", ""))
			if bot not in bots or bot not in cfg_.get("robots", []):
				continue
			var limit := Economy.upgrade_max(id)
			var level := mini(int(saved[id]), mini(cap, limit - 1) if limit > 0 else cap)
			if level > int(levels.get(id, 0)):
				levels[id] = level
	return levels


static func apply_arrival(k: int) -> Dictionary:
	var kit := arrival_kit(k)
	if kit.is_empty() or GameState.flags.has("arrival_crew_levels"):
		return {}
	# Applying real Bot Bay levels keeps the local and away work rates in
	# sync. No purchase events or extra robots. The receipt belongs to this
	# save slot and guards the whole package against a repeated arrival.
	var levels := arrival_upgrades(k)
	var carried: Dictionary = {}
	for id: String in levels:
		var gain := int(levels[id]) - GameState.level_of(id)
		if gain > 0:
			GameState.upgrades[id] = levels[id]
			carried[id] = gain
	GameState.flags["arrival_crew_levels"] = carried
	return apply_kit(kit)


static func apply_kit(a: Dictionary) -> Dictionary:
	if a.is_empty():
		return a
	if float(a.get("cubes", 0.0)) > 0.0:
		GameState.add_currency("cubes", BigNum.from_float(float(a["cubes"])))
	if float(a.get("parts", 0.0)) > 0.0:
		GameState.add_currency("parts", BigNum.from_float(float(a["parts"])))
	if float(a.get("seeds", 0.0)) > 0.0:
		GameState.add_currency("seeds", BigNum.from_float(float(a["seeds"])))
		GameState.flags["seeds_unlocked"] = true
	var tier: int = int(a.get("research_tier", 0))
	if tier > 0:
		for rid: String in Research.ids():
			if int(Research.def(rid).get("tier", 0)) < tier and not Research.has(rid):
				Research.grant(rid)
	var bots: Array = (GameState.flags.get("late_start_robots", []) as Array).duplicate()
	bots.append_array(a.get("robots", []))
	if not bots.is_empty():
		GameState.flags["late_start_robots"] = bots
	var rt: Dictionary = a.get("robot_tier", {})
	for t: String in rt:
		GameState.flags["tier_" + t] = maxi(int(GameState.flags.get("tier_" + t, 0)), int(rt[t]))
	return a


## Creates planet k's world record (fixed seed, name, type, modifiers) in the profile.
## slot >= 0: list an existing slot file (CradleMode.restore_orphan, O122).
static func make_planet_world(k: int, slot: int = -1) -> Dictionary:
	var d: Dictionary = planet_def(k)
	var w: Dictionary = CradleMode._add_world(slot)
	w["seed"] = int(d.get("seed", 1))
	w["name"] = str(d.get("name", "?"))
	w["type"] = str(d.get("type", "rust_world"))
	w["modifiers"] = (d.get("mods", []) as Array).duplicate()
	w["planet"] = str(d.get("id", ""))  # worlds2 reads this id for the planet's look and sky
	return w


## Flies to planet k (after the rocket's launch): saves this world, then loads or starts planet k.
## The rocket arrival plays there.
static func travel_to_planet(k: int, tree: SceneTree) -> bool:
	if not first_launch_allowed(k):
		return false
	var cargo: Variant = GameState.flags.get("patch_cargo")
	var wi: int = world_of(k)
	# Capture the stamped departure, before the old world's crew and tower
	# flags are swapped out. A visit, dev flight or failed purchase is not a first.
	var debut := k == 1 and wi < 0 and current_planet() == 0 and drive() >= 5 \
		and stored_pct(0) >= leave_pct(0) and HubPlan.restored_main("verdance") >= HubPlan.main_total("verdance")
	if wi >= 0:
		if not CradleMode.switch_world(wi, tree):
			return false
	elif CradleMode.index_held(str(planet_def(k).get("id", ""))):
		return false  # [O123] this planet's own save may still be on disk, unlinked
	else:
		CradleMode.bank()
		if tree:
			SaveManager.save_game()
		CradleMode.CampaignParts.leave_in_memory()
		var carry: Dictionary = CradleMode._carry_flags()
		carry["rocket_tier"] = maxi(int(GameState.flags.get("rocket_tier", 1)), 1)
		make_planet_world(k)
		if debut and not beat_done(ORBIT_LOG):
			(state()["beats"] as Array).append(ORBIT_LOG)
		CradleMode.profile["current"] = CradleMode.worlds().size() - 1
		CradleMode.apply_current()
		CradleMode.prepare_new_world_state(carry)
		CradleMode.save_profile()
		print("[home] new planet %d %s seed=%d" % [k, planet_def(k).get("name", "?"), int(planet_def(k).get("seed", 0))])
		CradleMode._change_scene(tree)
	# Counted for the whole journey: the stat of the world that is landed on only knew the flights to it.
	state()["flights"] = maxi(int(state().get("flights", 0)), int(GameState.stats.get("planet_flights", 0))) + 1
	GameState.stats["planet_flights"] = float(state()["flights"])
	CradleMode.save_profile()
	queue_rocket_arrival(k, debut)
	if cargo != null:
		GameState.flags["patch_cargo"] = cargo
	return true


## The paid launch is in the profile before Ochre has a checkpoint. If the
## game closes in between, either the rocket or the world picker can retry it.
static func queue_rocket_arrival(k: int, debut: bool = false) -> void:
	GameState.flags["arrived_from_rocket"] = true
	GameState.flags["home_arrived_planet"] = k
	var pending := k == 1 and CradleMode.persist and beat_done(ORBIT_LOG) \
		and not CradleMode.current_world().has("last_unix") and not SaveManager.has_save() \
		and not beat_done("ochre_arrive") and not Achievements.is_unlocked("home_landed")
	if debut or pending:
		GameState.flags["home_first_orbit"] = true
	else:
		GameState.flags.erase("home_first_orbit")


## Direct launch requests check the map rules before takeoff and at the save
## handoff. Dev tours intentionally jump straight to another world.
static func first_launch_allowed(k: int) -> bool:
	if k < 0 or k >= planets().size() or k == current_planet():
		return false
	if current_planet() != 0 or not GameState.flags.get("verdance_repair_route", false) \
			or world_of(1) >= 0 or DevHooks.has("orbit-planet-hop") or DevHooks.has("soak-planet"):
		return true
	return planet_open(k) and discovered(k) and can_reach(k)


## The Homeward complex is at Verdance's Landing Yard on the globe.
static func at_home_site(world: Node) -> bool:
	if current_planet() != 0 or world == null:
		return false
	var sites: OrbitSites = OrbitSites.of(world)
	if sites:
		return sites.sm != null and sites.sm.nearest == 0 and sites.sm.planet_id == str(planet_def(0)["id"])
	return Frontiers.world_kind(world) == str(cfg().get("homeward_frontier", "cradle_returns"))


## [qa] This release ends on Verdance (the next planet closed, data/homeward.json "closed"): the
## Cradle's answer and the Seed Ark it opens talk of the other planets and the Mk V drive, so the
## Verdance Bloom milestone that plays them waits (systems/bloom.gd; tests/test_bloom_closed_release.gd).
static func finale_closed() -> bool:
	return current_planet() == 0 and next_closed() and not answered() and not done()


## Bloom.play_finale hook: before the home launch the Cradle Returns finale becomes "The Cradle
## Answers" (story/cradle_answers.gd). True when the original finale must not play.
static func redirect_finale(world: Node, force: bool) -> bool:
	if force and DevHooks.has("bloom-finale"):
		return false
	if ends_here():  # [end] the game ends here: the Cradle comes home (story/bloom_finale.gd)
		return false
	if current_planet() < 0:
		return false  # beyond the system: every world keeps its own finale
	if done():  # the true ending was seen: the old finale and its credits came again on each of the five
		return true
	if finale_closed():  # [qa] this release ends on Verdance: no film about the other planets
		print("[home] the Cradle's answer waits: the next planet is closed in this release")
		return true
	if not answered() and current_planet() == 0:
		var c := CradleAnswers.new()
		c.world = world
		world.add_child(c)
		c.play()
	return true


## Heirloom picks (one per restored planet) replace Starseeds as the way to grow Heirlooms.
static func use_pick() -> bool:
	if picks() <= 0:
		return false
	state()["picks"] = picks() - 1
	save()
	return true

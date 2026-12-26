class_name Objectives
extends Node
## [onboard] Why Lumi cleans, and what to do next: the first-minutes story objectives.
## Right after the intro WREN, the Cradle's caretaker AI, sends one last crackly message
## (data/objectives.json "brief"): the pod and relay are down, bale junk to power the old base,
## build a signal tower so she can reach him. Then she is silent until the tower stands
## (story/signal_tower.gd, Wren's signal gate). The card carries the reasons from there.
## Then one objective at a time shows on the HUD card (ui/objective_card.gd) with a one-line why.
## Objectives that target a hex outline it on the ground (story/objective_hex.gd) with its % clean
## and, for the last few pieces, point at what is left (TutorialMarker).
## Persisted in GameState.flags: objective_step, onboard_brief.

signal changed(index: int)
signal completed(index: int)
## [clarity] The calm nudge: the step stood still for NUDGE_S of play. The card unfolds its why
## line again (ui/objective_card.gd) and the beam swells once. No toast, no sound, no WREN.
signal nudged

const PATH: String = "res://data/objectives.json"
const LaunchJobs := preload("res://story/launch_jobs.gd")
const REFRESH_S: float = 0.25
## The card waits this long after a completion before the next objective slides in.
const NEXT_DELAY_S: float = 1.5
## The last pieces of a target hex get the amber pointer once this much is clean.
const POINT_AT: float = 0.7

var world: Node
var chain: Array = []
var brief_lines: Array = []
var wren_brief: Array = []  ## [v2guide] WREN's briefing once the tower carries him
var step: int = 0
var _river_id: String = ""
var _west_scale := {}
var _survey: SiteManager
var _yard_cells := {}
var survey_work := Vector2i.ZERO
var survey_yard := -1  # A local cleanup card only counts land inside this base.
var survey_target := 0.0  # Juno reads the current card without recalculating routes per frame.
var _survey_all := false
var _funding := false
var _first_clear_only := false
var _survey_counts := Vector2i.ZERO
var _survey_earned := 0.0
var _survey_at := -100000
var _survey_route := preload("res://story/survey_route.gd").new()
var _local_sweep := preload("res://systems/glim/glim_sweep.gd").new()
var _away_hexes: Dictionary = {}  # local step id -> distinct clean cells outside the first-clean ledger
var revealed: bool = false
var target_hex: int = -1
var outline: ObjectiveHex
var focus_outline: ObjectiveHex  ## the hex Lumi stands in: a dimmer laser border, no label
var waypoint: Waypoint
var _t: float = 0.0
var _hold: float = 0.0
var _dev_cleaned: bool = false


## [onboard2] Objectives added in front of "power" (see _ready's save migration).
const EARLY_ADDED: int = 4


func _ready() -> void:
	EventBus.upgrade_bought.connect(_on_upgrade_bought)  # [v1guide] the bale how-to
	EventBus.currency_changed.connect(_on_parts_changed)
	var cfg: Dictionary = Economy.read_json(PATH)
	chain = PlanetSteps.objectives(cfg.get("objectives", []))  # [v7planet] a planet's own hub steps (story/planet_steps.gd); Verdance's as they are
	brief_lines = (cfg.get("brief", {}) as Dictionary).get("lines", [])
	wren_brief = (cfg.get("wren_brief", {}) as Dictionary).get("lines", [])  # [v2guide]
	step = int(GameState.flags.get("objective_step", 0))
	_saved_hex = int(GameState.flags.get("outlined_hex", -1))
	_place_old_step()  # [oldsaves] before the migrations below, which then have nothing left to do
	# [onboard2] Four early objectives (bin, Scoop Size, Compartment, Baler) were put in front: a save
	# from before keeps its place in the chain; a save that never sold a bale starts at them.
	if not GameState.flags.has("objectives_v2"):
		if GameState.flags.has("objective_step") and (step > 0 or int(GameState.stats.get("cubes_cashed", 0)) > 0):
			step += EARLY_ADDED
			GameState.flags["objective_step"] = step
		GameState.flags["objectives_v2"] = true
	_drop_zone_step()  # [v8bot]
	_late_rocket_steps()  # [v10pace]
	_drop_planting_steps()  # [v13goals]
	_journey_steps()  # [journey]
	_uncount_grant()  # [v9b]
	_follow_route()  # [planet-guide]
	if DevHooks.has("objective"):  # dev: jump to objective N (shots)
		step = clampi(int(DevHooks.get_f("objective", 0.0)), 0, chain.size())
		GameState.flags["objective_step"] = step
		GameState.flags["onboard_brief"] = true
		GameState.flags["tutorial_step"] = Tutorial.STEPS.size()  # [v1guide] past the checklist: the waypoint shows
	outline = ObjectiveHex.new()
	outline.world = world
	add_child(outline)
	focus_outline = ObjectiveHex.new()
	focus_outline.world = world
	focus_outline.strength = 0.5
	add_child(focus_outline)
	waypoint = Waypoint.new()
	waypoint.world = world
	# [beam] The pause menu pauses the tree: a paused beam kept its last frame on screen behind the
	# menu. Running always, it sees the menu (world.any_modal_open) and fades like for any other.
	waypoint.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(waypoint)
	if not GameState.flags.get("onboard_brief", false) and _veteran():
		GameState.flags["onboard_brief"] = true  # an older save: no brief, no toasts for the backlog
	if GameState.flags.get("onboard_brief", false):
		revealed = true
		_catch_up()
	else:
		_brief_when_built()


## [planet-guide] A planet with its own route (data/planets/<id>/route.json) saves the route's step
## ids beside the step number, so its steps can be added, moved or dropped freely. When the route has
## changed since the save, the card goes back to the first step that is neither met nor done before
## (_catch_up, without rewards). A save from before the ids knows only what it has met.
## [oldsaves] Verdance's list keeps its ids too: a later build can change it, and this one reads a save
## of a later build, by the ids. Its saves from before that (no ids) stand where their number says.
func _follow_route() -> void:
	var own: bool = PlanetSteps.own_chain(PlanetSteps.planet()).get("objectives") is Array
	var ids: Array = chain.map(func(d: Dictionary) -> String: return str(d.get("id", "")))
	var old: Array = GameState.flags.get("route_ids", [])
	# [oldsaves] The bases can change places without any step changing its id ("hub_wake_8" is another base then).
	var sites: String = ",".join(HubPlan.entries(PlanetSteps.planet()).map(func(e: Dictionary) -> String: return str(int(e["site"]))))
	if old == ids and str(GameState.flags.get("route_sites", "")) == sites:
		return
	GameState.flags["route_sites"] = sites
	if old.is_empty() and not own:
		GameState.flags["route_ids"] = ids
		return
	var passed: Array = GameState.flags.get("route_done", [])
	for id: Variant in old.slice(0, step):
		if id not in passed:
			passed.append(id)
	# A step that joined the route later ("joined") is not worth a way back: a save that has already done
	# the next old step after it goes on from where it is.
	for i: int in chain.size():
		if not (chain[i] as Dictionary).get("joined", false) or ids[i] in passed:
			continue
		for j: int in range(i + 1, chain.size()):
			if not (chain[j] as Dictionary).get("joined", false):
				if ids[j] in passed:
					passed.append(ids[i])
				break
	GameState.flags["route_done"] = passed
	GameState.flags["route_ids"] = ids
	step = 0


## A step the player finished before the route changed. It is not asked for twice.
## [oldsaves] A base's own steps go by the base (awake or not), not by the number it had in the old order.
func _done_before(def: Dictionary) -> bool:
	if HubPlan.story_progress(def) >= 0:
		return false
	return str(def.get("id", "")) in (GameState.flags.get("route_done", []) as Array)


## [oldsaves] A Verdance save from any older order of the story steps: its number is read against
## every order of its time at once (story/old_orders.gd). Sets all the marks of the steps below.
func _place_old_step() -> void:
	var fl: Dictionary = GameState.flags
	if not fl.has("objective_step") or OldOrders.of(fl).is_empty():
		return
	var ids: Array[String] = []
	for d: Variant in chain:
		ids.append(str((d as Dictionary).get("id", "")))
	if not ids.has("shuttle"):
		return  # another planet's own chain (_follow_route)
	if fl.has("objectives_v2") or step > 0 or int(GameState.stats.get("cubes_cashed", 0)) > 0:
		step = OldOrders.place(step, fl, ids)  # (one that never sold a bale starts at the first steps)
	if step < ids.find("shuttle") and not Hub.rocket_built():
		fl.erase("shuttle_plans")  # as _journey_steps: the lift coil is earned on the new route
	for mark: String in ["objectives_v2", "objectives_v3", "objectives_v4", "objectives_v5", "objectives_journey"]:
		fl[mark] = true
	fl["objective_step"] = step


## [v8bot] Owner: a Scoopie just goes and cleans on its own, so the story no longer asks the
## player to paint it a zone. The "zone" step stood right before "hex2"; a save from before that
## sits on it (now "hex2": the step is skipped) or past it (one step fewer in front: step - 1).
func _drop_zone_step() -> void:
	if GameState.flags.has("objectives_v3"):
		return
	GameState.flags["objectives_v3"] = true
	if not GameState.flags.has("objective_step"):
		return
	# [v13goals] The save's step is in the order of its own day (ORDER_V3, which _late_rocket_steps then
	# maps on): "hex2" is not in today's chain any more.
	var at: int = ORDER_V3.find("hex2")
	if at >= 0 and step > at:
		step -= 1
		GameState.flags["objective_step"] = step


## [v10pace] Owner (playtest 3): the rocket came "wayyy to early". The steps after the first seed
## were reordered (a second robot, the Haul Bug and ten clean hexes come before the new "Build the
## shuttle" step, and only then the first flight). A save from before keeps its place by step id:
## it goes to the earliest step of the new order that it had not finished in the old order, so
## nothing it still has to do is skipped (steps it has already met complete themselves as usual).
## A rocket that stood but never flew is gone until the shuttle is built; one that flew is kept
## (GameState.orbit.rocket_owned, YardBuilds.built("shuttle")).
const ORDER_V3: Array[String] = ["dump3", "compartment", "scoop_size", "baler", "power", "tower", "glim", "hex", "bench2", "robot",
	"hex2", "hex3", "seed", "hub_fly_2", "hub_wake_2", "hex10", "base2", "hub_fly_3", "hub_wake_3", "haul", "tower2", "research1",
	"hex20", "rocket_tier_2", "base3", "hub_fly_4", "hub_wake_4"]


func _late_rocket_steps() -> void:
	if GameState.flags.has("objectives_v4"):
		return
	GameState.flags["objectives_v4"] = true
	if not GameState.flags.has("objective_step"):
		return
	var ids: Array[String] = []
	for d: Variant in chain:
		ids.append(str((d as Dictionary).get("id", "")))
	if not ids.has("shuttle"):
		return  # another planet's own chain
	step = remap_step(step, ORDER_V3, ids)
	GameState.flags["objective_step"] = step
	GameState.flags["objectives_v5"] = true  # [v13goals] mapped straight onto today's chain
	GameState.flags["objectives_journey"] = true  # [journey] (today's chain already has the walk)


## [v13goals] Owner, 26 Nov: the player only cleans and the goal line is simpler. "Plant the first
## seed" is gone, and so are "Buy Scoop Size" (the bench's second upgrade card in a row), "Clean 2
## hexes" (the same action as "Clean 3 hexes" right after it) and "Look at the map" (a step that
## only explained a key). A save from before keeps its place by step id, as in _late_rocket_steps.
const ORDER_V4: Array[String] = ["dump3", "compartment", "scoop_size", "baler", "power", "tower", "glim", "hex", "bench2", "robot",
	"hex2", "hex3", "seed", "robot2", "haul", "hex10", "map", "base2", "shuttle", "hub_fly_2", "hub_wake_2", "hub_fly_3", "hub_wake_3",
	"tower2", "research1", "hex20", "rocket_tier_2", "base3", "hub_fly_4", "hub_wake_4"]


func _drop_planting_steps() -> void:
	if GameState.flags.has("objectives_v5"):
		return
	GameState.flags["objectives_v5"] = true
	if not GameState.flags.has("objective_step"):
		return
	var ids: Array[String] = []
	for d: Variant in chain:
		ids.append(str((d as Dictionary).get("id", "")))
	if not ids.has("shuttle") or ids.has("seed"):
		return  # another planet's own chain, or the planting chain
	step = remap_step(step, ORDER_V4, ids)
	GameState.flags["objective_step"] = step
	GameState.flags["objectives_journey"] = true  # [journey] mapped straight onto today's chain, walk included


## [journey] Owner, 8 Dec: Lumi walks to the second base and builds the first rocket there, so
## "shuttle" moved from before hub_fly_2 (then a flight) to after hub_wake_2. A save from before
## keeps its place by step id (remap_step): the old order is this chain with "shuttle" back in front
## of hub_fly_2. A rocket it already built stays built, and its step completes itself when it comes.
func _journey_steps() -> void:
	if GameState.flags.has("objectives_journey"):
		return
	GameState.flags["objectives_journey"] = true
	if not GameState.flags.has("objective_step"):
		return
	var now: Array[String] = []
	for d: Variant in chain:
		now.append(str((d as Dictionary).get("id", "")))
	if not now.has("shuttle") or not now.has("hub_fly_2"):
		return  # another planet's own chain
	var before: Array[String] = now.duplicate()
	before.erase("shuttle")
	before.insert(before.find("hub_fly_2"), "shuttle")
	step = remap_step(step, before, now)
	if step < now.find("shuttle") and not Hub.rocket_built():
		GameState.flags.erase("shuttle_plans")  # earn the lift coil on the new route
	GameState.flags["objective_step"] = step


## The step in `now` (ids, new order) for a save at `old_step` of `before` (ids, old order): the
## earliest new position of any step the save had not finished; past the end when all were done.
static func remap_step(old_step: int, before: Array[String], now: Array[String]) -> int:
	if old_step >= before.size():
		return now.size() + (old_step - before.size())
	var out: int = now.size()
	for i: int in range(maxi(old_step, 0), before.size()):
		var at: int = now.find(before[i])
		if at >= 0:
			out = mini(out, at)
	return out


## [v9b] The Bot Bay's Salvage Logic used to count as a finished research project, so "Finish a
## research project" completed itself. A save still before that step gets the count back down by one
## (once), so the step waits for a real project.
func _uncount_grant() -> void:
	if GameState.flags.has("research_grant_v9"):
		return
	GameState.flags["research_grant_v9"] = true
	var at: int = -1
	for i: int in chain.size():
		if str((chain[i] as Dictionary).get("id", "")) == "research1":
			at = i
	var n: float = float(GameState.stats.get("research_done", 0.0))
	if at >= 0 and step <= at and n >= 1.0 and Research.has("salvage_logic") and BenchTiers.tier() >= 2:
		GameState.stats["research_done"] = n - 1.0


## A save from before the objectives existed (or well past them).
func _veteran() -> bool:
	return int(GameState.stats.get("cubes_cashed", 0)) >= 3 or int(GameState.flags.get("tutorial_step", 0)) >= Tutorial.STEPS.size()


## Completes, silently, every objective that already holds (loading a save).
## [chapters] The chapters passed on the way count as seen: a load never plays a chapter's moment.
func _catch_up() -> void:
	while step < chain.size() and (_done_before(chain[step]) or value_of(chain[step]) >= target_of(chain[step])):
		# The scale banks the third sale before the card's next refresh. If
		# saved in that interval, finish the active lesson in play so complete()
		# can pay its Perfect once. Leave older backlogs silent.
		if chain[step].get("id") == "power" and step == int(GameState.flags.get("objective_step", -1)):
			var g := goals()
			var bonus := g.first_perfect_index() if g else -1
			if bonus >= 0 and g.value_of(bonus) >= g.target_of(bonus):
				break
		step += 1
	GameState.flags["objective_step"] = step
	_see_chapters(_chapter_here())
	# On Continue the HUD binds before our first process tick. Restore
	# the return route before an unfinished starter sale takes its place.
	if step >= chain.size() and Homeward.drive() >= 5 and (Homeward.current_planet() == 0 or Goals.can_revisit(Homeward.current_planet())):
		_refresh_route()


## The brief waits for the end of the opening film. The world makes this card before its Intro
## (scenes/slice_orbit.gd), so whether a film is coming is only known once the world is built: asked
## in _ready, WREN briefed the player during loading and talked over the film's title.
func _brief_when_built() -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	while is_inside_tree() and world != null and world.get("building") == true:
		await get_tree().process_frame
	var intro: Intro = (world.get("intro") if world else null) as Intro
	if intro != null and (intro.busy() or intro.should_play()):
		intro.finished.connect(_after_intro.bind(intro))
	else:
		_brief_after(2.0)


func _after_intro(intro: Intro) -> void:
	if intro.brief_spoken >= brief_lines.size():
		_reveal()
	else:
		_brief_after(1.2, intro.brief_spoken)


func _brief_after(delay: float, heard := 0) -> void:
	if not is_inside_tree():
		return
	get_tree().create_timer(delay).timeout.connect(_play_brief.bind(heard))


## WREN's plan, then the card. The card shows when his last line starts (or after a while).
func _play_brief(heard := 0) -> void:
	if revealed:
		return
	var w: Wren = _wren()
	if w == null or heard >= brief_lines.size() or w.awake():
		_reveal()
		return
	# In the film the camera is still on the broken bench. During play the
	# checklist owns the repair and Lumi can already be scooping by this line.
	var last := tr("Earn cubes at the bin for a signal tower. I'll guide you [glitch]ho—[/glitch]")
	# [intro3] Not CONNECT_ONE_SHOT: that dropped the handler on the first line, so the card only
	# came after the 30 s fallback.
	var on_line := func(text: String, _st: int) -> void:
		if text == last:
			_reveal()
	w.line_started.connect(on_line)
	changed.connect(func(_s: int) -> void:
		if w.line_started.is_connected(on_line):
			w.line_started.disconnect(on_line), CONNECT_ONE_SHOT)
	for i: int in range(heard, brief_lines.size()):
		w.speak(last if i == brief_lines.size() - 1 else tr(str(brief_lines[i])), 0, true)
	get_tree().create_timer(30.0).timeout.connect(_reveal)


## The player asks for the goals (Juno's Goals page) while WREN is still explaining: the card comes now.
func show_now() -> void:
	var tut := world.get("tutorial") as Tutorial if world else null
	if tut == null or tut.done():
		_reveal()


func _reveal() -> void:
	if revealed:
		return
	# Marked with her last line, not as the brief is queued: a game closed in those seconds came
	# back with the card alone and WREN's first words gone for good.
	GameState.flags["onboard_brief"] = true
	revealed = true
	_catch_up()
	changed.emit(step)


func _wren() -> Wren:
	var w: Variant = world.get("wren") if world else null
	return w as Wren if w is Wren else null


# --- State ------------------------------------------------------------------------------------

func done() -> bool:
	return _visiting_yard < 0 and _home_route.is_empty() and step >= chain.size() and _goal_index() < 0


# --- [v1guide] One goal timeline ---------------------------------------------------------------
# Owner 2026-11-08: ONE list of goals. The story objectives come first; after them the goal chain
# (data/goals.json) continues on the same card, one step at a time. Goals that already hold when a
# step finishes are folded into it (their rewards paid with it), so nothing completes on its own
# in the background.

func goals() -> Goals:
	return world.get("goals") as Goals if world else null


## The goal chain index on the card once the story objectives are done (-1: none / not yet).
func _goal_index(fold_earned: bool = false) -> int:
	var g: Goals = goals()
	if g == null or step < chain.size():
		return -1
	if not chain.is_empty() and chain.back().get("id") == "hub_wake_4":
		return g.verdance_card_index(fold_earned)
	var c: Array[int] = g.current()
	return c[0] if not c.is_empty() else -1


## A position on the timeline that changes with every finished step (the card's fade key).
func position() -> int:
	if _visiting_yard >= 0:
		return ENDING_POS + 10 + _visiting_yard
	if _trip_first():
		return ENDING_POS + WorldParcels.CARD_POS
	if not _home_route.is_empty():
		return ENDING_POS + 1 + ["home_return", "home_drive_7", "home_last_seed", "home_launch", "return_yard"].find(_home_route["id"])
	var g: Goals = goals()
	return step + (g.done_count() if g else 0) + (ENDING_POS if _ending_now() else 0) + (MuseumGuide.CARD_POS if MuseumGuide.offer else 0) \
		+ (WorldParcels.CARD_POS if WorldParcels.offer else 0)


## [end] The last step: the ending is on offer and WREN has called Lumi home (Homeward.ending_open,
## flags.ending_called: six stations awake, the end card not yet closed), so the card says "Go
## home" (data/homeward.json closed.home_step) whatever else is left, with the beam on the home
## base. A goal that already holds finishes first (the sixth station's own "Wake base 6 of 6").
## The step never completes by itself: the finale and the end card take over when Lumi is there
## (systems/homeward_director.gd "The ending"), and then the goal chain comes back.
const ENDING_POS: int = 100000
var _ending_was: bool = false
var _home_route: Dictionary = {}
var _visiting_yard := -1
const RETURN_INVITE_MS := 25000
var return_invite_until_ms := 0


## WREN's departure line is temporary. Keep the first reachable onward
## flight on the card until touchdown, even after Continue. Verdance has
## its own drive purchase and boarding lessons.
static func _onward_flight() -> Dictionary:
	var here := Homeward.current_planet()
	var dest := here + 1
	if here < 1 or dest >= Homeward.planets().size() or Homeward.done() or Homeward.ends_here():
		return {}
	if Homeward.world_of(dest) >= 0 or Homeward.beat_done(StoryArc.exit_beat(dest)):
		return {}
	if not Homeward.leave_ready(here) or not Homeward.unlocked(dest):
		return {}
	var destination_name := Homeward.planet_name(dest)
	return {"id": "onward_flight", "_onward": dest, "type": "ending", "_ending": true, "_home_route": true,
		"text": TranslationServer.translate("Fly to %s") % destination_name,
		"desc": "%s  ›  %s  ›  %s" % [TranslationServer.translate("Rocket"), TranslationServer.translate("Other planets"), destination_name]}


## After the first round trip the goals left on Verdance include optional
## challenges. The final restoration must not wait for a shard or a pet.
## An unfinished survey keeps its turn and the last seed always takes precedence.
func _refresh_route() -> void:
	var settled := step >= chain.size()
	var gi := _goal_index() if settled else -1
	var k := Homeward.current_planet()
	var back: bool = settled and (Goals.can_revisit(k) if k > 0 else Homeward.drive() >= 5 and k == 0 \
		and "home_land_1" in GameState.flags.get("goals_done", []))
	var pending: Dictionary = goals().chain[gi] if back and gi >= 0 else {}
	var survey := Goals.is_return(str(pending.get("id", "")))
	# Only Verdance's list has optional challenges to leave behind.
	var local_done: bool = settled and (gi < 0 or (k == 0 and back and not survey))
	var route := _onward_flight() if settled else {}
	if route.is_empty():
		route = home_route(Homeward.drive() >= 6 and Homeward.at_home_site(world), local_done)
	var visit := -1
	if back and pending.get("key") != "drive_tier" and Goals.can_revisit(k) \
			and (route.is_empty() or route.get("type") == "planet_pct"):
		var sites := OrbitSites.of(world)
		var here := sites.purpose.site if sites and sites.purpose else -1
		var planet := PlanetSteps.planet()
		if here > 0 and not HubPlan.is_main(planet, here) and not HubPlan.woken(here) \
				and HubPlan.listed(planet, here) and not sites.purpose.current_step(here).is_empty():
			visit = here
			route = {}
			if not sites.purpose.woke.is_connected(_on_yard_woken):
				sites.purpose.woke.connect(_on_yard_woken)
		elif not survey and route.is_empty():
			route = _return_trip() if k == 0 else {}
			if route.is_empty():
				route = _return_yard(gi)
	elif not settled and yard_survey(chain[step]):
		# A pilot can work ahead of 10% or choose the extra towns before
		# 15%. Keep the real survey step, so crossing either threshold,
		# leaving the town or paying its repair retires the local job.
		var sites := OrbitSites.of(world)
		var hp := sites.purpose if sites else null
		if hp and hp.planet == PlanetSteps.planet() and hp.site > 0 and not HubPlan.woken(hp.site) \
				and HubPlan.listed(hp.planet, hp.site) and not hp.current_step(hp.site).is_empty() \
				and value_of(chain[step]) < target_of(chain[step]):
			visit = hp.site
	elif settled and not back and pending_drive(gi):
		# [last-tenth] The card named this town as something to do before the drive (FreePlay.meanwhile).
		var sites := OrbitSites.of(world)
		var hp := sites.purpose if sites else null
		if hp and hp.site > 0 and hp.site == FreePlay.next_town(hp.planet) and not hp.current_step(hp.site).is_empty():
			visit = hp.site
			if not hp.woke.is_connected(_on_yard_woken):
				hp.woke.connect(_on_yard_woken)
	elif settled and k > 0 and gi >= 0 and (goals().chain[gi] as Dictionary).get("type") == "planet_pct":
		# A first stay on a later planet: "Clean 100%" leads to a side base (Anvil's Old Smelt) that still
		# sleeps. No crew rides there until it wakes, so the card says how to wake it.
		var sites := OrbitSites.of(world)
		var hp := sites.purpose if sites else null
		if hp and hp.planet == PlanetSteps.planet() and hp.site > 0 and not HubPlan.is_main(hp.planet, hp.site) and not HubPlan.woken(hp.site) \
				and HubPlan.listed(hp.planet, hp.site) and not hp.current_step(hp.site).is_empty():
			visit = hp.site
			if not hp.woke.is_connected(_on_yard_woken):
				hp.woke.connect(_on_yard_woken)
	if route != _home_route or visit != _visiting_yard:
		# The crew can move the next restoration mark while Lumi is
		# mid-block. Let _pick_hex recheck the existing outline.
		var same_survey: bool = route.get("type") == "planet_pct" and _home_route.get("type") == "planet_pct"
		_home_route = route
		_visiting_yard = visit
		if not same_survey:
			_set_hex(-1)
		changed.emit(step)


func pending_drive(gi: int) -> bool:
	return gi >= 0 and str(goals().chain[gi].get("id", "")) == "home_drive_5"


## The local step disappears on payment. Switch the card and beam together
## before the next frame can expose an unrelated starter goal.
func _on_yard_woken(site: int) -> void:
	if site != _visiting_yard:
		return
	_refresh_route()
	situation = situation_hint()
	if waypoint:
		waypoint.set_target(null if guide_off() else waypoint_target())


## The pilot may have handed sales to a Haul Bug before the tenth bale.
## Keep that starter goal payable, but use Juno's real flight choices for
## the card after a paid survey. Continue rebuilds the offer from the pad.
func _return_yard(gi: int) -> Dictionary:
	var k := Homeward.current_planet()
	if k > 0:  # another planet's own goals come first, then a base to wake, then its land
		if gi >= 0:
			return {}
		var trip := _return_flight(gi)
		return trip if not trip.is_empty() else _land_work(k)
	var job: Dictionary = GameState.flags.get("verdance_return_job", {})
	var paid := str(job.get("id", ""))
	if not Goals.is_return(paid) or paid not in GameState.flags.get("goals_done", []):
		return {}
	var all_awake := HubPlan.next_site("verdance") < 0
	# Only a starter goal can yield to a flight. Once every pad is
	# staffed, keep showing the land target even with no challenges left.
	if not all_awake and gi >= 0 and gi >= goals()._route_start:
		return {}
	# _fold_front pays unseen goals quietly. A goal that already stood
	# on the card needs its turn back to collect the reward.
	if gi >= 0 and (not all_awake or gi == _goal_seen) and goals().value_of(gi) >= goals().target_of(gi):
		return {}
	if all_awake:
		var cap := Homeward.cap_for(0)
		var share := Homeward.clean_share(0)
		if share >= cap - Homeward.SHARE_EPS or StoryArc.full():
			return {}
		if Homeward.drive() == 5 and Homeward.progress_blocker(Homeward.drive_def(6)).is_empty():
			return {}
		var mark := mini(roundi(cap * 100.0), (floori((share + Homeward.SHARE_EPS) * 20.0) + 1) * 5)
		var survey := {"id": "home_restore", "type": "planet_pct", "_home_route": true, "target": mark / 100.0,
			"text": tr("Clean Verdance to %d%%") % mark, "desc": StoryArc.verdance_return_hint()}
		# Ochre is already a return flight. A staffed yard can keep clearing
		# while Lumi earns its drill, before the first ceiling forces the trip.
		var fleet := world.get("fleet") as SphereFleet if world else null
		var sites := OrbitSites.of(world)
		if fleet and sites and sites.purpose and sites.rocket_spot and sites.rocket_unlocked() \
				and sites.purpose.site == sites.rocket_site() and Homeward.blocking_tech(0) == "deep_drill" \
				and fleet.crew_size("clean") > 0:
			survey["_drill_option"] = StoryArc.tool_goal("deep_drill")
		return survey
	return _return_flight(gi)


## The side base Juno would fly to next, as the card's step ({} when there is none).
func _return_flight(gi: int) -> Dictionary:
	var juno := GlimDirector.of(world)
	var stop := juno.guide.return_stop(world, true) if juno else {}
	if stop.is_empty():
		return {}
	var town := str(stop.name)
	var resume := HubPlan.seen(int(stop.site))
	var flight := {"id": "return_yard", "type": "ending", "_ending": true, "_home_route": true,
		"_survey_stop": town, "text": tr("Back to %s") % town if resume else tr("Fly to %s") % town,
		"desc": str(stop.get("state", "")) if resume else tr("We could fly to %s and start a crew there.") % town}
	if gi >= 0:
		flight["_goal"] = gi
	return flight


## A full land survey can still be capped. Follow the order in which the
## planets open: each planet's tool raises Verdance's limit in turn.
static func _return_trip() -> Dictionary:
	var trip := StoryArc.verdance_trip()
	if trip.is_empty():
		return {}
	var title := str(trip.title)
	var path := "%s  ›  %s" % [TranslationServer.translate("Other planets"), Homeward.planet_name(int(trip.source))]
	var price: Dictionary = Homeward.next_drive().get("cost", {}) if trip.needs_drive else {}
	return {"id": "home_restore", "type": "ending", "_ending": true, "_home_route": true,
		"text": title, "desc": path, "_tool_trip": price}


## The campaign finale follows the same profile checks as the system map.
## Keep optional jobs and the saved chapter index intact for free play.
static func home_route(at_yard: bool, local_done: bool = false) -> Dictionary:
	if Homeward.drive() < 6 or Homeward.done() or Homeward.ends_here():
		return {}
	if Homeward.drive() < 7:
		for k: int in Homeward.planets().size():
			if not Homeward.restored(k):
				var here := Homeward.current_planet()
				if not local_done or here < 0:
					return {}
				if not StoryArc.full():
					# Away crews can open a gate while Lumi is elsewhere. Once this world
					# is finished, send her to collect that gift.
					# [O237] Also once nothing is left to clean here (at the tool cap): a gift
					# whose gate a later threshold raised still needs a visit to that world.
					var spent := Homeward.restored(here) or Homeward.stored_pct(here) >= Homeward.cap_for(here) - Homeward.SHARE_EPS
					var owed := StoryArc.owed_gift(here) if here > 0 and spent else -1
					if owed < 0:
						return {}
					return {"id": "home_restore", "type": "ending", "_ending": true, "_home_route": true,
						"text": TranslationServer.translate("Fly to %s") % Homeward.planet_name(owed),
						"desc": StoryArc.gives_text(owed)}
				return _land_work(here)
	var id := "home_drive_7"
	var title := "Build the Homeward rocket"  # l10n
	if not at_yard:
		id = "home_return"
		title = "Return to Landing Yard on Verdance"  # l10n
	elif Homeward.drive() >= 7:
		if GameState.flags.get("home_last_seed", false):
			id = "home_launch"
			title = "Launch home"  # l10n
		else:
			id = "home_last_seed"
			title = "Plant the last seed"  # l10n
	return {"id": id, "type": "ending", "_ending": true, "_home_route": true,
		"text": title, "desc": StoryArc.route_hint()}


## The land goal of a planet whose own steps are done: the next five percent, or the trip for the
## tool that lifts its limit.
static func _land_work(here: int) -> Dictionary:
	# The local story can end at 15%. A return visit still
	# needs a land target until the planet is finished.
	var work := {"id": "home_restore", "_home_route": true}
	var cap := Homeward.cap_for(here)
	var share := Homeward.clean_share(here)
	if share < cap - Homeward.SHARE_EPS:
		work["type"] = "planet_pct"
		# Give the compact card a reachable milestone even when the
		# remaining survey spans most of the planet.
		var mark := mini(roundi(cap * 100.0), (floori(share * 20.0 + 0.000001) + 1) * 5)
		work["target"] = mark / 100.0
		work["text"] = TranslationServer.translate("Clean %d%% of %s (%d%% now)") % [mark, Homeward.planet_name(here), floori(share * 100.0 + 1e-8)]
		work["desc"] = TranslationServer.translate("Restore %s to %d%% (%d%%)") % [Homeward.planet_name(here), roundi(cap * 100.0), floori(share * 100.0 + 1e-8)]
	else:
		work["type"] = "ending"
		work["_ending"] = true
		var needs_tool := cap < 1.0 and not Homeward.restored(here)
		var tool := Homeward.blocking_tech(here) if needs_tool else ""
		var next := Homeward.planet_index(str(Homeward.tech_def(tool).planet)) if needs_tool else StoryArc.next_unfinished()
		work["text"] = TranslationServer.translate("Fly to %s") % Homeward.planet_name(next)
		work["desc"] = Homeward.tech_hint(tool) if needs_tool else StoryArc.route_hint()
	return work


func _ending_now() -> bool:
	if not GameState.flags.get("ending_called", false) or GameState.flags.get("bloom_finale_seen", false) or not Homeward.ending_open():
		return false  # (the flags first: this runs every frame for the card)
	var gi: int = _goal_index()
	return gi < 0 or goals().value_of(gi) < goals().target_of(gi)


static func ending_step() -> Dictionary:
	var hs: Dictionary = Homeward.closed_cfg().get("home_step", {})
	return {"id": "ending_home", "type": "ending", "_ending": true, "text": str(hs.get("text", "")), "desc": str(hs.get("desc", ""))}


## A story step that is also one of the planet's goals ("goal" in route.json) pays that goal as it ends.
## The text of the reward, "" without one.
func _pay_goal(id: String) -> String:
	var g: Goals = goals()
	if id == "" or g == null:
		return ""
	for i: int in g.chain.size():
		if str(g.chain[i].get("id", "")) == id and not g.is_done(i):
			var was: bool = g.quiet
			var pays: Dictionary = g.reward_of(i)
			g.quiet = true
			g.complete(i)
			g.quiet = was
			return GoalsPanel.reward_text(pays, 1.0)
	return ""


## Quietly completes every goal that already holds; "" or "  +N cubes" for the notice.
func _fold_goals() -> String:
	var g: Goals = goals()
	if g == null:
		return ""
	var r: Dictionary = g.absorb()
	var txt: String = GoalsPanel.reward_text(r, 1.0) if not r.is_empty() else ""
	return ("    " + txt) if txt != "" else ""


## The card, Bay, trail and Juno all ask for the same quote in a frame.
## Check purchases immediately, then survey a waiting pile at most once.
var _partner_frame: int = -1
var _partner_driver := false


func _driver_as_partner() -> bool:
	var fleet := world.get("fleet") as SphereFleet if world else null
	if not fleet or fleet.robot_total() != 1:
		return false
	if not is_inside_tree():
		return BenchBots.driver_as_partner(fleet)
	var frame := Engine.get_process_frames()
	if frame != _partner_frame:
		_partner_frame = frame
		_partner_driver = BenchBots.driver_as_partner(fleet)
	return _partner_driver


## A trip Lumi just said yes to (story/world_parcels.gd) goes before the way on to the next planet and the
## land work of a finished one, never before the last way home.
func _trip_first() -> bool:
	return WorldParcels.offer and not _home_route.is_empty() \
		and str(_home_route.get("id", "")) not in ["home_return", "home_drive_7", "home_last_seed", "home_launch"]


## The step on the card ({} when there is none: not revealed yet, or all done). A goal step is a
## copy of its goals.json entry with "_goal" (its index) and its reward as the why line.
func current() -> Dictionary:
	if not revealed:
		return {}
	if _trip_first():
		return WorldParcels.step()
	if not _home_route.is_empty():
		var home := _survey_route.task(_home_route, world)
		if home.has("_drill_option"):
			# A crew can finish the last local block between route refreshes.
			# Leave the next-stop directions alone when the marker changes.
			home = home.duplicate()
			if int(home.get("_survey_cell", -1)) >= 0 and not home.has("_survey_stop"):
				home["desc"] += "\n" + home["_drill_option"]
			else:
				home.erase("_drill_option")
		return home
	if _ending_now():  # [end]
		return ending_step()
	if WorldParcels.offer:  # a trip Lumi said yes to (story/world_parcels.gd)
		return WorldParcels.step()
	if MuseumGuide.offer:  # optional, and only for a while (systems/museum_guide.gd)
		return MuseumGuide.step()
	# A pilot can land before the next flight objective. Use the same
	# local work list as the main towns only while Lumi chooses to stay.
	if _visiting_yard >= 0:
		var visit := {"id": "visit_%d" % _visiting_yard, "key": "hubs_woken", "type": "stat",
			"_visit": true, "text": tr("Wake %s") % HubPlan.hub_name(PlanetSteps.planet(), _visiting_yard)}
		var local := _far_step(visit)
		if not local.is_empty():
			return _far_card(visit, local)
	if step < chain.size():
		if chain[step].get("type") == "robot" and world and world.get("fleet") is SphereFleet:
			var sites := OrbitSites.of(world)
			var here := sites.purpose.site if sites and sites.purpose else 0
			var site_key := str(here)
			var order: Dictionary = (world.fleet as SphereFleet).bay_orders().get(site_key, {})
			if not order.is_empty() and chain[step].get("key") in ["any", order.type]:
				return _order_card(chain[step], order, site_key)
			if chain[step].has("_planet") and chain[step].get("key") == "any":
				var hiring: Dictionary = chain[step].duplicate()
				if here < 0:
					hiring["_await_yard"] = true
					hiring["desc"] = tr("Build a robot at the Bot Bay. Come back to release it.")
					return hiring
				if here > 0 and not BotBay.built(site_key):
					hiring["_bay_plot"] = here
					hiring["_yard_price"] = FarYard.cost(PlanetSteps.planet(), "bot_bay")
					hiring["desc"] = tr("Build the Bot Bay on the marked spot.")
					if parts_only_short(hiring._yard_price):
						hiring["desc"] = tr("Find Parts in trash to build the Bot Bay.")
					elif not GameState.can_afford_all(hiring._yard_price):
						hiring["desc"] = tr("Carry bales to the scale by the bin for %s.") % Currencies.local_unit(PlanetSteps.planet())
				else:
					hiring["desc"] = tr("Build a robot at the Bot Bay. Come back to release it.")
				return hiring
		if chain[step].get("id") == "shuttle" and ShuttleBuild.building and world:
			var build := world.get_node_or_null("ShuttleBuild") as ShuttleBuild
			if build:
				var assembly: Dictionary = chain[step].duplicate()
				assembly["_assembly"] = build.progress()
				assembly["text"] = tr("Rocket")
				assembly["desc"] = tr("Building.")
				return assembly
		if chain[step].get("id") == "power" and chain[step].get("key") == "cubes_cashed":
			return _sale_lesson(chain[step])
		if chain[step].get("type") == "hub_level" and away_rocket() is Vector3 and not (field_bench() is Vector3) and not _field_bench_pending():
			var home := OrbitSites.of(world)
			var trip: Dictionary = chain[step].duplicate()
			trip["desc"] = tr("Fly to %s. Open Upgrades at the workbench.") % HubPlan.hub_name(home.purpose.planet, 0)
			return trip
		# Keep a named robot (Tidewell's Dredger) as the saved step while its workshop is missing.
		if chain[step].has("_planet") and chain[step].get("type") == "robot" and not BotBay.built():
			var sites: OrbitSites = OrbitSites.of(world)
			if not sites or not sites.purpose or sites.purpose.site <= 0:
				var bay: Dictionary = chain[step].duplicate()
				bay["needs_bench"] = 2
				bay["text"] = tr("Build the Bot Bay")
				bay["short"] = bay["text"]
				var blocker: String = BenchTiers.block_reason(world)
				if not blocker.is_empty():
					bay["_bay_action"] = "unlock"
					bay["desc"] = blocker
					bay["hint"] = blocker
					bay["_yard_price"] = {}
				return bay
		if chain[step].get("id") in ["tower", "glim", "haul", "base2"]:
			var pilot := _patch()
			if pilot and not pilot.carried.is_empty():
				var cost := _price_for(chain[step])
				# A locked driver has no quote. Keep the plans objective until then.
				if not cost.is_empty() and not parts_only_short(cost):
					return _sell_card(chain[step], pilot.carried.size())
		if chain[step].get("id") == "bench2" and chain[step].get("type") == "bench" and BenchTiers.tier() < 2:
			return _bay_card(chain[step])
		if chain[step].get("id") == "robot" and chain[step].get("key") == "any":
			return _bay_card(chain[step])
		if crew_lesson(chain[step]):
			return _first_crew_card(chain[step])
		if chain[step].get("id") == "robot2" and chain[step].get("key") == "any":
			if not _driver_as_partner():
				return _bay_card(chain[step])
			# The quote changes, but either robot still completes the saved step.
			var partner: Dictionary = chain[step].duplicate()
			partner["_partner"] = "haulbug"
			partner["desc"] = tr("Add a Haul Bug here to carry the crew’s bales to the bin.")
			return _bay_card(partner)
		if chain[step].get("id") == "research1" and not Research.active_id().is_empty():
			# The bench now offers to cancel the project. Show its live clock
			# and give Lumi something to do until the work finishes.
			var running: Dictionary = chain[step].duplicate()
			running["_research_active"] = true
			running["desc"] = tr("Research is running. Help clear the next hex.")
			return running
		var fd: Dictionary = _far_step(chain[step])
		if not fd.is_empty():  # [v13goals] at the far base: the card says what to do there now
			return _far_card((chain[step] as Dictionary).duplicate(), fd)
		if _survey_route.surveys(chain[step], PlanetSteps.planet()):  # O037: the last cells can lie past the 14-ring beam
			var whole := _survey_route.task(_travel_step(chain[step]).duplicate(), world)
			if int(whole.get("_survey_cell", -1)) >= 0 or whole.has("_survey_stop"):
				return whole
		return _travel_step(chain[step])
	var gi: int = _goal_index()
	if gi < 0:
		return {}
	var g: Goals = goals()
	var d: Dictionary = (g.chain[gi] as Dictionary).duplicate()
	d["_goal"] = gi
	if d.has("pay_least"):
		d["reward"] = g.reward_of(gi)
	# The last two Verdance bases are goals, but need the same live
	# instructions for each machine and crew member as the first three.
	var task := _far_step(d)
	if not task.is_empty():
		return _far_card(d, task)
	var rw: String = GoalsPanel.reward_text(g.reward_of(gi), 1.0)
	d["desc"] = (tr("Reward: %s") % rw) if rw != "" else ""
	if d.get("type") == "tier" and world.get("fleet") is Fleet:
		d["_tier_offer"] = BenchBots.tier_offer(world.get("fleet"), d)
	var why: String = str(d["why"]) if d.has("why") else goal_reason(d)  # [v6story] the in-world reason first, then the reward
	if d.get("key") == "shards_found" and _shard_rocket() is Vector3:
		var home := HubPlan.hub_name(PlanetSteps.planet(), 0)
		why = tr("Back to %s") % home if home != "" else tr("Go to the rocket on the pad. Home is first on its list.")
	if d.get("type") == "planet_pct" or d["id"] == "home_drive_5":
		var job := _launch_work(str(d["id"]))
		if not job.is_empty():
			d["_launch_work"] = job
			why = job["why"]
			# The completion bonus belongs to the drive, not the request.
			if job.has("price") and job.get("cue", "") in ["request", "claim"]:
				d["desc"] = ""
	if d["id"] in ["home_drive_5", "home_land_1"] and not d.has("_launch_work"):  # [last-tenth] what to do while the drive waits
		d["_meanwhile"] = FreePlay.meanwhile(world)
		if d["_meanwhile"] != "":
			why = TranslationServer.translate(why) + "\n" + d["_meanwhile"]
	if why != "":
		d["desc"] = TranslationServer.translate(why) + ("\n" + str(d["desc"]) if str(d["desc"]) != "" else "")
	var route := _survey_route.task(d, world)
	if d.id == "pct_25" and route.get("_launch_work", {}).get("cue") == "funded" and int(route.get("_survey_cell", -1)) >= 0:
		_survey_keepsake(route)
	elif d.id in ["pct_17", "pct_21"]:
		_survey_break(route)
	return route


## [slowspots] From the last base to 15% there was half an hour of cleaning with nothing to find.
## Past 8% the card leads to this town's old TV if Lumi has not watched it yet, past 11.5% to a
## keepsake still buried here. Both are optional: after BREAK_S the card goes back to the survey.
const BREAK_TV_PCT: float = 0.08
const BREAK_FIND_PCT: float = 0.115
const BREAK_S: float = 150.0
var _break_t: Dictionary = {}  # seconds each has been on the card, by cue

func _survey_break(route: Dictionary) -> void:
	# A robot waiting in its Bay, an offer or a trip to another base comes first.
	if _hold > 0.0 or route.has("_survey_stop") or route.has("_survey_point") \
			or route.get("_launch_work", {}).get("cue", "") not in ["full_bales", "parts", "fund_drive", "funded", "assembling"]:
		return
	var sites := OrbitSites.of(world)
	var p := _patch()
	if not sites or not sites.so or not sites.so.hub_frame or not p or not p.carried.is_empty():
		return
	var share := sites.planet_fraction()
	if share >= BREAK_TV_PCT and float(_break_t.get("vision", 0.0)) < BREAK_S:
		var host := sites.so.hub_frame.node(VisionTvs.HOST_KEY) as VisionTvs
		if host and host.hub_index == sites.purpose.site and is_instance_valid(host.tv) and host.tv.is_inside_tree() \
				and not VisionTvs.is_found(host.vision_id):
			var line := tr("E   Tune in the old TV").trim_prefix("E ").strip_edges()
			route["_survey_point"] = host.tv.global_position
			route.erase("_survey_cell")
			route["desc"] = line
			route["_launch_work"] = {"cue": "vision", "why": line}
			return
	if share >= BREAK_FIND_PCT and float(_break_t.get("keepsake", 0.0)) < BREAK_S:
		_survey_keepsake(route, true)


## One of the remaining survey blocks may hold a keepsake. The live yard
## owns its spot, reveal and pickup. Working elsewhere declines the hint.
var _keepsake_hex := -1
var _keepsake_passed := false


func _survey_keepsake(route: Dictionary, patient: bool = false) -> void:
	var sites := OrbitSites.of(world)
	var frame := sites.so.hub_frame
	if _keepsake_passed or _hold > 0.0 or not frame or frame.hub < 0 or frame.hub >= sites.sm.regions.size() \
			or frame.hub != sites.purpose.site:
		return
	var finds := frame.node("Treasures") as Treasures
	if not finds or finds.hub_index != frame.hub or finds.planet != "verdance":
		return
	var f := world.get("field") as SphereField
	var p := _patch()
	for entry: Dictionary in finds.placed:
		var item: Dictionary = entry["def"]
		if item.has("cd") or item.get("reveal") != "clean" or item.get("site") != frame.hub \
				or entry.get("taken", false) or not is_instance_valid(entry.node) or Treasures.is_kept(entry.id):
			continue
		var h := int(entry.hex)
		var prop := entry.node as Node3D
		if not prop.is_inside_tree() or prop.is_queued_for_deletion() \
				or not sites.sm.counts_for_pct(h, sites.sm.all_regions_count()) or h not in sites.sm.regions[frame.hub] \
				or f.locked.has(h) or f.is_water(h) or f.hex_hub[h] != 0:
			continue
		var distance := p.global_position.distance_to(prop.global_position)
		if not patient and p._scoop_busy > 0.0 and p.focus_hex() != h and distance > 2.0 * f.hex_size:
			if _keepsake_hex == h:
				_keepsake_passed = true
			return
		var line: String
		if f.is_clean(h):
			# Only follow the recent reveal within glint range. Once the
			# real button appears it takes over, even if Lumi walks past.
			if _keepsake_hex != h or not prop.is_visible_in_tree() or distance > float(Treasures.cfg().glint_m):
				return
			var prompt := finds._prompt(entry)
			if p.prompt == prompt:
				_keepsake_passed = not patient
				return
			route["_survey_point"] = prop.global_position
			line = prompt.trim_prefix("E ").strip_edges()
		else:
			if not f.cells.is_dirty(h) or (target_hex != h and _hex_ok(target_hex)):
				return
			if f.materialized[h] == 0 and Pace.lift_class() < Pace.SIZE_LARGE:
				return  # At lower Lift, wait until we can check the actual pieces.
			if not Pace.hex_clearable(f, h):
				return
			_keepsake_hex = h
			route["_survey_cell"] = h
			route["_buried"] = true
			line = tr("Keepsake nearby: %s. %s") % [tr(str(item.name)), tr(str(item.hint))]
		route["desc"] = line
		route["_launch_work"] = {"cue": "keepsake", "why": line}
		return


## A voluntary stop between the second and third sales. Once one
## tool is fitted the other can wait. Never redirect the street marker.
static func sale_tools(task: Dictionary) -> Array[String]:
	var offers: Array[String] = []
	if task.get("id") != "power" or PlanetCfg.current != "verdance" or not Pace.baler_unlocked():
		return offers
	if int(GameState.stats.get("cubes_cashed", 0)) != 2:
		return offers
	for id: String in ["carry_stack", "compactor_pressure"]:
		if GameState.level_of(id) > 0:
			return []
		if Economy.is_unlocked(id) and GameState.can_afford("cubes", Economy.upgrade_cost(id)):
			offers.append(id)
	return offers


## The sale count remains the only requirement. Give credit for a Perfect
## as soon as it leaves the hatch, even before anyone carries it home.
func _sale_lesson(def: Dictionary) -> Dictionary:
	var pilot := _patch()
	# A held scoop starts the next load at ejection. The hatch still
	# accepts pickup but discards another press until it closes.
	var guide_bale := pilot != null and (pilot.compartment.reserved_fill() <= 0.0001 \
		or (pilot._cubing > 0.0 and pilot._cube_spawned))
	if guide_bale and not pilot.carried.is_empty():
		return _sell_card(def, pilot.carried.size())
	var g := goals()
	var offer := g.first_perfect_index() if g else -1
	if offer < 0 or g.target_of(offer) != 1.0 or Pace.automatic_press():
		return def
	var bonus := int(g.reward_of(offer).get("cubes", 0))
	var sales := int(target_of(def))
	var left := sales - int(value_of(def))
	if bonus <= 0 or left <= 0:
		return def
	var card := def.duplicate()
	var perfect := g.value_of(offer) >= g.target_of(offer)
	# Follow the live prompt.
	if guide_bale and pilot.prompt == "pick_up":
		card["desc"] = tr("Perfect! {interact} to pick up. Burn the rest for +%d cubes.") % bonus if perfect \
			else tr("Pick up with {interact}. Carry the bale to the scale.")
	elif not perfect:
		card["desc"] = tr("Press {cube} on the check. One Perfect adds %d cubes after %d bales.") % [bonus, sales]
	elif left == 1:
		card["desc"] = tr("Perfect! {cube} to bale. Burn one more for +%d cubes.") % bonus
	else:
		card["desc"] = tr("Perfect! {cube} to bale. Burn the rest for +%d cubes.") % bonus
	return card


## Optional hires share the cleanup card. Quote the missing whole units
## beside the robot name, keeping the full bill at the Bot Bay.
func _hire_gap(def: Dictionary, model: String, price: Dictionary, tip: String = "") -> Dictionary:
	var gap := {}
	for id: String in Currencies.IDS:
		var missing := Currencies.missing(id, float(price.get(id, 0.0)))
		if missing > 0.0:
			gap[id] = missing
	if gap.is_empty():
		return def
	var card := def.duplicate()
	card["_hire_gap"] = gap
	card["_hire_name"] = model
	var line := model + "  ·  " + tr("need %s") % Currencies.cost_text(gap, 1.0, true)
	card["desc"] = tip + "\n" + line if not tip.is_empty() else line
	return card


## A "clean N hexes" step that can also suggest the next hire: Verdance's two, and another planet's own.
static func crew_lesson(def: Dictionary) -> bool:
	return def.get("id") in ["hex3", "hex10"] or (def.has("_planet") and def.get("key") == "hexes_cleaned" and PlanetSteps.guided(def["_planet"]))


## Another planet's own base level or rocket upgrade: the bills Verdance's last two bases save for.
static func base_bill(d: Dictionary) -> bool:
	return d.has("_planet") and PlanetSteps.guided(d["_planet"]) and (d.get("type") == "hub_level" or d.get("key") == "rocket_tier")


## "Carry bales to the scale by the bin for cubes." in this planet's own money.
static func sell_tip() -> String:
	if Currencies.local_is_cubes():
		return TranslationServer.translate("Carry bales to the scale by the bin for cubes.")
	return TranslationServer.translate("Carry bales to the scale by the bin for %s.") % Currencies.local_unit()


## Offer the next useful hire without changing the cleanup counter,
## route or price. The player can finish the blocks first.
func _first_crew_card(def: Dictionary) -> Dictionary:
	var fleet := world.get("fleet") as SphereFleet if world else null
	if not fleet or not fleet.crew or not BotBay.built() \
			or fleet.here_hub() != fleet.crew.hub_cell or fleet.count("scoopie") == 0:
		return def
	var why := ""
	if fleet.crew_size("haul") > 0:
		why = tr("Your crew can clean and burn bales without you.")
	elif def.get("id") != "hex3":
		# Keep the cleanup target. The Bay is an option, even if Juno's
		# one-time line has passed or subtitles were disabled on a reload.
		if not Research.robot_unlocked("haulbug"):
			return def
		if fleet.can_build("haulbug"):
			var offer := def.duplicate()
			offer["_haul_offer"] = true
			offer["desc"] = tr("A Haul Bug from the Bot Bay can carry your bales too.")
			return offer
		# Keep the optional driver's quote off the ten-block progress bar.
		# A manual scan can help with the final Parts before the hire step.
		var cubes := fleet.build_cost("haulbug")
		var parts := fleet.build_parts("haulbug")
		var funded := GameState.can_afford("cubes", cubes)
		var short_parts := not GameState.can_afford("parts", parts)
		if (not funded or short_parts) and fleet.crew_size("clean") > 0 \
				and fleet.join_crew("haulbug") != "" and value_of(def) < target_of(def):
			var bill := {"cubes": cubes.to_float(), "parts": parts.to_float()}
			if not funded:
				var tip := tr("Carry bales to the scale while your crew cleans.")
				if short_parts and HexSalvage.per_hex() > 0:
					tip = tr("Clean new hexes for Parts. Burn bales for cubes.") if Currencies.local_is_cubes() \
						else tr("Clean new hexes for Parts.") + " " + sell_tip()
				return _hire_gap(def, tr("Haul Bug"), bill, tip)
			# The optional scanner detour is useful only once the sales are done.
			var parts_tip := tr("Clean new hexes for Parts.") if HexSalvage.per_hex() > 0 else ""
			var saving := _hire_gap(def, tr("Haul Bug"), bill, parts_tip)
			saving["_haul_price"] = bill
			return saving
		if short_parts and HexSalvage.per_hex() > 0:
			why = tr("Clean new hexes for Parts.")
		elif not funded:
			why = tr("Carry bales to the scale while your crew cleans.")
		else:
			return def
	elif fleet.robot_total() > 1:
		why = tr("Carry bales to the scale while your crew cleans.")
	elif fleet.can_build("scoopie"):
		var offer := def.duplicate()
		offer["_scoopie_offer"] = true
		offer["desc"] = tr("You can build a second Scoopie at the Bot Bay now.")
		return offer
	elif fleet.join_crew("scoopie") != "" and value_of(def) < target_of(def):
		var bill := {"cubes": fleet.build_cost("scoopie").to_float(), "parts": fleet.build_parts("scoopie").to_float()}
		var tip := ""
		if Currencies.missing("cubes", bill.cubes) > 0.0:
			tip = tr("Carry bales to the scale by the bin for cubes.")
		elif HexSalvage.per_hex() > 0:
			tip = tr("Clean new hexes for Parts.")
		return _hire_gap(def, tr("Scoopie"), bill, tip)
	else:
		return def
	var card := def.duplicate()
	card["desc"] = why
	return card


## Interact drops a bale before opening either bench. Keep the same bill
## and selected row until the last bale has actually left Lumi's hands.
func _sell_card(def: Dictionary, count: int) -> Dictionary:
	var task := def.duplicate()
	task["_bay_action"] = "sell"
	task["desc"] = home_delivery(count)
	return task


## The starter kit can be spent on other upgrades before hiring. Keep the
## real bill on the card and lead a loaded player to the scale first.
func _bay_card(def: Dictionary) -> Dictionary:
	var building: bool = def.get("id") == "bench2"
	var why := BenchTiers.block_reason(world) if building else ""
	var action := "unlock"
	if why.is_empty():
		var cost := BenchTiers.next_cost() if building else _price_for(def)
		var funded := GameState.can_afford_all(cost)
		var unload := funded and not cost.is_empty()
		action = "save"
		var pilot := _patch()
		if pilot and not pilot.carried.is_empty() and (unload or not GameState.can_afford_all({"cubes": cost.get("cubes", 0)})):
			return _sell_card(def, pilot.carried.size())
		elif funded:
			return def
		elif GameState.can_afford_all({"parts": cost.get("parts", 0)}):
			why = tr("Carry bales to the scale by the bin for cubes.")
		elif metal_available():
			why = tr("Scoop up scrap metal for Parts.") if parts_only_short(cost) else tr("Scoop metal for Parts. Burn bales for cubes.")
		else:
			why = tr("Clean new hexes for Parts.") if parts_only_short(cost) else tr("Clean new hexes for Parts. Burn bales for cubes.")
	var task := def.duplicate()
	task["_bay_action"] = action
	task["desc"] = why
	return task


## After the six repairs, offer work the player can do while the bases
## clean. Buying a robot stays optional. The percentage and goal id do not
## change, so a crew can still finish the step on its own or across Continue.
func _launch_work(id: String) -> Dictionary:
	if id not in ["pct_17", "pct_21", "pct_25", "home_drive_5"] or Homeward.current_planet() != 0 or Homeward.drive() >= 5:
		return {}
	if HubPlan.restored_main("verdance") < HubPlan.main_total("verdance"):
		return {}
	var drive := Homeward.next_drive()
	if id == "home_drive_5" and Homeward.progress_blocker(drive) != "":
		return {}
	var drive_cost: Dictionary = drive.get("cost", {})
	var sites := OrbitSites.of(world)
	var fleet := world.get("fleet") as SphereFleet if world else null
	var i := sites.purpose.site if sites and sites.purpose else -1
	var bay := BotBay.built() if i == 0 else i > 0 and FarYard.is_built(i, "bot_bay")
	# A survey can still advance during an optional hire. Keep its meter
	# and cleanup marker until release, without quoting a second purchase.
	if bay and fleet and id != "home_drive_5":
		var order: Dictionary = fleet.bay_orders().get(str(i), {})
		if not order.is_empty() and Economy.robots.has(order.get("type")):
			var status := _order_card({}, order, str(i))
			if status.has("_assembly"):
				return {"cue": "assembling", "why": status.text + "  ·  " + tr("Keep cleaning.")}
			return {"cue": "release", "why": status.desc, "bay": "build_" + str(order.type), "site": str(i)}
	if Homeward.cost_ok(drive_cost):
		if id == "home_drive_5":
			return {}
		var bench := i == 0 or (i > 0 and FarYard.is_built(i, "bench"))
		var extra := LaunchJobs.funded(world, id, drive_cost, bench, bay, fleet)
		if not extra.is_empty():
			return extra
		return {"why": tr("The drive is covered. Help your crew clean the next hex."), "cue": "funded"}
	if id in ["pct_25", "home_drive_5"] or _drive_almost_paid(drive_cost):
		var work := _drive_work(drive_cost, i, fleet, bay, id == "home_drive_5")
		work["price"] = drive_cost
		return work
	if bay and fleet and fleet.here_hub() >= 0:
		var spare := _spare_drive_parts(drive_cost)
		var cleaners := fleet.crew_size("clean")
		if cleaners > 0 and fleet.crew_size("haul") == 0 and fleet.can_build("haulbug") \
				and fleet.build_parts("haulbug").to_float() <= spare:
			return {"why": tr("A Haul Bug from the Bot Bay can carry your bales too."), "bay": "build_haulbug",
				"upgrade_cost": {"cubes": fleet.build_cost("haulbug").to_float(), "parts": fleet.build_parts("haulbug").to_float()}}
		if id == "pct_17" and cleaners == 1 and fleet.can_build("scoopie") \
				and fleet.build_parts("scoopie").to_float() <= spare:
			return {"why": tr("Add a Scoopie at the %s Bot Bay.") % HubPlan.hub_name("verdance", i), "bay": "build_scoopie",
				"upgrade_cost": {"cubes": fleet.build_cost("scoopie").to_float(), "parts": fleet.build_parts("scoopie").to_float()}}
		if id == "pct_21":
			for model: String in ["scoopie", "haulbug"]:
				if fleet.count(model) == 0 or fleet.tier_of(model) != 0:
					continue
				var upgrade := fleet.tier_requirements(model)
				if upgrade.get("ok", false) and upgrade.parts.to_float() <= spare:
					var why := tr("Upgrade every Scoopie to clean faster.") if model == "scoopie" else tr("Upgrade every Haul Bug for faster deliveries.")
					return {"why": why, "bay": "tier_" + model,
						"upgrade_cost": {"cubes": upgrade.cost.to_float(), "parts": upgrade.parts.to_float()}}
	return {"why": tr("Press bales at 90–100% full for more cubes."), "cue": "full_bales"}


## Reserve the launch Parts throughout the survey. Once the last tenth
## of the cube bill is in reach, stick to sales and completed requests.
static func _drive_almost_paid(cost: Dictionary) -> bool:
	return GameState.get_currency("cubes").to_float() >= float(cost.get("cubes", 0.0)) * 0.9


static func _spare_drive_parts(cost: Dictionary) -> float:
	return Currencies.have_units(GameState.get_currency("parts").to_float()) - float(cost.get("parts", 0.0))


## The crews can reach 15% before Stack Works wakes. Keep the drive as the
## goal. Offer a small local improvement only while there's time to benefit
## from it, never spending the Parts set aside for the flight.
func _drive_work(cost: Dictionary, site: int, fleet: SphereFleet, bay: bool, launch_ready: bool) -> Dictionary:
	if parts_only_short(cost):
		if site == 0 or (site > 0 and FarYard.is_built(site, "bench")):
			var claim := LaunchJobs.board_job(world.get("contracts") as Contracts, true, "parts")
			if not claim.is_empty():
				return claim
		return {"why": tr("Clean new hexes for Parts."), "cue": "parts"}
	var sell := {"why": tr("Burn full bales to pay for the Orbital drive."), "cue": "fund_drive"}
	if site < 0:
		return sell
	var bench := site == 0 or FarYard.is_built(site, "bench")
	var pilot := _patch()
	var by_bench := false
	var in_yard := true
	if pilot and pilot.is_inside_tree():
		var at: Variant = field_bench() if site > 0 else _bench_pos()
		if not at is Vector3:
			return sell
		var distance := pilot.global_position.distance_to(at)
		by_bench = distance < SliceOrbit.BENCH_RANGE
		in_yard = distance <= 18.0
	var almost_paid := _drive_almost_paid(cost)
	# Keep a paying request visible in the field. Near the finish a
	# sale beats a long task, but an earned claim is still worth collecting.
	if bench:
		var job := LaunchJobs.board_job(world.get("contracts") as Contracts, true, "cubes")
		if not job.is_empty() and (not almost_paid or job.get("requests", false)):
			return job
	var spare := _spare_drive_parts(cost)
	# A skipped shopping suggestion should not follow Lumi down the street.
	if not in_yard or almost_paid or spare < 0.0 or not fleet or fleet.here_hub() < 0:
		return sell
	var cash := GameState.get_currency("cubes").to_float()
	var budget := minf(float(cost.get("cubes", 0.0)) * 0.01, cash * 0.1)
	# The workbench cannot hire a hauler. Leave its own rows available
	# even to a player who has chosen to carry every bale by hand.
	if bay and not by_bench and fleet.crew_size("clean") > 0 and fleet.crew_size("haul") == 0 and fleet.can_build("haulbug") \
			and fleet.build_cost("haulbug").to_float() <= budget and fleet.build_parts("haulbug").to_float() <= spare:
		return {"why": tr("A Haul Bug from the Bot Bay can carry your bales too."), "bay": "build_haulbug"}
	if not bench:
		return sell
	if launch_ready and LaunchJobs.can_build_board(world):
		var price := BenchTiers.next_cost()
		if float(price.get("cubes", 0)) <= budget and float(price.get("parts", 0)) <= spare:
			return {"why": tr("Build the Request Board at the workbench to earn cubes."), "bench": "bench_tier"}
	for tool: String in ["compartment_size", "multi_lock"]:
		var needed := 2 if tool == "compartment_size" else 1
		if GameState.level_of(tool) < needed and Economy.is_unlocked(tool) and Economy.upgrade_cost(tool).to_float() <= budget:
			var label := tr(str(Economy.upgrade_defs[tool]["name"]))
			return {"why": tr("Upgrade %s at the workbench while your crew cleans.") % label, "bench": tool}
	return sell


## [v6story] Owner item 60: every goal says why. The English reason line for a goals.json entry
## (data/story_reasons.json goal_reasons): by id, else by kind ("type:key"), else by type, else the default.
static var _reasons: Dictionary = {}
static func goal_reason(g: Dictionary) -> String:
	if g.get("_tier_offer", {}).get("saving", false):
		return TranslationServer.translate("Keep the drive fund. Earn a little more for Mk II.")
	if _reasons.is_empty():
		_reasons = (Economy.read_json("res://data/story_reasons.json") as Dictionary).get("goal_reasons", {})
	var by_id: Dictionary = _reasons.get("by_id", {})
	var by_kind: Dictionary = _reasons.get("by_kind", {})
	var by_type: Dictionary = _reasons.get("by_type", {})
	var typ: String = str(g.get("type", "stat"))
	var kind: String = "%s:%s" % [typ, str(g.get("key", ""))]
	if not g.has("_planet") and by_id.has(str(g.get("id", ""))):
		return str(by_id[str(g.get("id", ""))])
	var by_prefix: Dictionary = _reasons.get("by_prefix", {})
	for pre: String in by_prefix:
		if str(g.get("id", "")).begins_with(pre):
			return str(by_prefix[pre])
	if by_kind.has(kind):
		return str(by_kind[kind])
	return str(by_type.get(typ, _reasons.get("default", "")))


func target_of(def: Dictionary) -> float:
	if def.has("_goal") and goals():
		return goals().target_of(int(def["_goal"]))
	return float(def.get("target", 1))


## The crew returns after _ready's save catch-up. Its land enters HexLevels
## directly, without first-clean events. Read that work once, including on
## Continue, without replaying the bonus, Parts or lifetime stats.
func restore_away_hexes(sm: SiteManager) -> void:
	_away_hexes.clear()
	if sm == null or sm.cells == null or sm.regions.is_empty():
		return
	var paid: Dictionary = GameState.orbit.get("hexes_paid", {})
	for i: int in range(step, chain.size()):
		var d: Dictionary = chain[i]
		var id := str(d.get("id", ""))
		if d.get("key") != "hexes_cleaned" or d.get("_planet") != sm.planet_id:
			continue
		var home := not chain.slice(0, i).any(PlanetSteps.is_hub_step)  # before the first flight: the landing yard's
		var counts := sm.region_counts(0) if home else sm.planet_counts()
		if counts.x == 0:
			continue
		# A fully cleared landing in an older save can predate tracking
		# individual crew cells. An empty region never qualifies.
		if counts.x == counts.y and HubPlan.seen(0):
			_away_hexes[id] = {"complete": true}
			continue
		var ids := PackedStringArray()
		# The landing yard can include ground already clear on arrival.
		# Its saved baseline limits additions, with paid local cells removed.
		var base := maxi(0, int(HubPlan.peek(0).get("base", 0))) if home else 0
		var room := maxi(0, counts.x - base)
		var limit := int(d["target"])
		var region: Variant = sm.regions[0]
		if not home:
			region = sm._region_of  # every surveyed cell once, including overlapping yards
		var all_regions := sm.all_regions_count()
		for c: int in region:
			if sm.cells.is_dirty(c) or not sm.counts_for_pct(c, all_regions):
				continue
			var key := str(c)
			if paid.has(key):
				room = maxi(0, room - 1)
			elif sm.cells.level[c] > 0 and ids.size() < limit:
				ids.append(key)
				if ids.size() >= limit and base == 0:
					break
		if ids.size() > room:
			ids.resize(room)
		if not ids.is_empty():
			_away_hexes[id] = {"ids": ids}
	# A save between a clean and the card refresh can reach a hire in
	# _ready(), before the paid crew exists. Recheck it before showing the Bay.
	if revealed and step < chain.size() and (_away_hexes.has(chain[step]["id"]) \
			or chain[step].get("type") == "robot"):
		var prior := step
		_catch_up()
		if step != prior:
			changed.emit(step)


func _cleanup_progress(def: Dictionary, live: float) -> float:
	var crew: Dictionary = _away_hexes.get(def.get("id", ""), {})
	if crew.is_empty():
		return live
	if crew.get("complete", false):
		return maxf(live, target_of(def))
	var paid: Dictionary = GameState.orbit.get("hexes_paid", {})
	# If an away cell picked up fresh litter and was cleaned again, it
	# now belongs to the live stat. Only add disjoint, identified work.
	var count := 0
	for key: String in crew["ids"]:
		if not paid.has(key):
			count += 1
	return maxf(live, minf(live, paid.size()) + count)


func value_of(def: Dictionary) -> float:
	if def.has("_visit"):
		return 0.0  # The landmark pays its own gift. Never complete a stored goal here.
	# Local job changes are resolved by _travel_step. They must not complete
	# the saved walk itself, even on a profile that scouted Garden Row early.
	if def.get("type", "") == "river":
		return 0.0
	if def.get("id", "") == "hub_fly_2" and Bellford.crossing_due() and not Hub.rocket_built():
		return 0.0
	if def.has("_goal") and goals():
		return goals().value_of(int(def["_goal"]))
	var key: String = str(def.get("key", ""))
	match str(def.get("type", "stat")):
		"stat":
			# The rocket travels with Lumi. A tier bought elsewhere may have
			# no purchase stat on this world, even back on Verdance.
			if key == "rocket_tier":
				return maxf(RocketTiers.tier(), float(GameState.stats.get(key, 0.0)))
			if key in ["hubs_seen", "hubs_woken"]:
				var named := HubPlan.story_progress(def)
				if named >= 0:
					return float(named)
			# An early Baler closes the loose bin. Keep the lifetime stats honest.
			if def.get("id", "") == "dump3" and not Pace.dump_allowed():
				return target_of(def)
			var here := PlanetSteps.finds_here(key)
			var v: Variant = here if here >= 0 else GameState.stats.get(key, 0.0)
			var live := float(v) if (v is float or v is int) else 0.0
			return _cleanup_progress(def, live) if key == "hexes_cleaned" else live
		"robot":
			var fl: Node = world.get("fleet") if world else null
			if fl == null:
				return 0.0
			return float(fl.call("robot_total")) if key == "any" else float(fl.call("count", key))  # [v3qa] globe crews count
		"zone":
			return float(Goals.zone_hex_count())
		"hub_level":
			return float(GameState.world.get("hub_level", 1))
		"flag":
			return 1.0 if GameState.flags.get(key, false) else 0.0
		"core":
			return float(GameState.flags.get("core_charge", 0.0))
		"tower":
			return float(SignalTower.tier())
		"upgrade":  # [onboard2] an upgrade's level (Scoop Size, Compartment, the Baler)
			return float(GameState.level_of(key))
		"bench":  # [v1guide] the workbench's tier (ui/bench_tiers.gd)
			return float(BenchTiers.tier())
		"build":  # [v10pace] a build that stands (data/builds.json id): the shuttle
			return 1.0 if HubBuilds.is_built(world, key) else 0.0
		"planet_pct":  # [missions] the HUD's planet %, 0..1
			return Goals.planet_pct(world)
	return 0.0


## [v6pace] The English why line of a story step: its own desc, else (the hub, wake and rocket steps,
## which carry none) its reason from data/story_reasons.json, the same line the goal steps show.
static func step_why(def: Dictionary) -> String:
	if def.get("id", "") == "dump3" and def.has("hint") and GameState.level_of("compartment_size") > 0:
		return str(def["hint"])
	var d: String = str(def.get("desc", ""))
	if d != "" or def.has("_goal"):
		return d
	if str(def.get("why", "")) != "":  # [v7planet] a generated hub step's own reason (story/planet_steps.gd)
		return str(def["why"])
	var r: String = goal_reason(def)
	return "" if r == str(_reasons.get("default", "")) else r


## [v6pace] WREN's lines as a story step starts: its own, else (a step with no desc) its story reason.
static func step_lines(def: Dictionary) -> Array:
	var ls: Array = def.get("lines", [])
	if ls.is_empty() and not def.has("desc") and step_why(def) != "":
		return [step_why(def)]
	return ls


## Card text for an objective: [title, why]. The why is the "hint" until its wait_flag is set.
static func task_title(def: Dictionary, full: bool = true) -> String:
	# Travel and restoration survey only the land around bases. Juno also
	# reports wilderness, so "Clean the planet" implies the wrong target.
	# A routed stop temporarily owns both the compact and expanded title.
	if def.get("type") == "planet_pct" and not def.has("_survey_stop"):
		var share := float(def.get("target", 0.0))
		if share > 0.0 and share <= 1.0:
			return TranslationServer.translate("Clean %d%% of base areas") % roundi(share * 100.0)
	var t: String = str(def.get("text", ""))
	if not full and def.has("short"):
		t = str(def["short"])
	return glyphs(TranslationServer.translate(t))


static func texts(def: Dictionary) -> Array[String]:
	var why: String = step_why(def)
	var wf: String = str(def.get("wait_flag", ""))
	if wf != "" and not GameState.flags.get(wf, false) and def.has("hint"):
		why = str(def["hint"])
	if bench_short(def) and def.has("hint"):  # [v9b] the tab it needs isn't on the bench yet
		why = str(def["hint"])
	return [task_title(def), glyphs(TranslationServer.translate(why))]


## [v1guide] "{cube}" style action names in a why line become the current key glyph ([C], [X]...).
static func glyphs(text: String) -> String:
	var i: int = text.find("{")
	while i >= 0:
		var j: int = text.find("}", i)
		if j < 0:
			break
		var act: String = text.substr(i + 1, j - i - 1)
		if not InputMap.has_action(act):
			i = text.find("{", j)
			continue
		var g: String = "[%s]" % (Settings.bale_prompt() if act == "cube" else Settings.glyph(act))
		text = text.substr(0, i) + g + text.substr(j + 1)
		i = text.find("{", i + g.length())
	return text


## [v9b] The step needs a workbench tier (data: needs_bench) the bench doesn't have yet.
static func bench_short(def: Dictionary) -> bool:
	return int(def.get("needs_bench", 0)) > BenchTiers.tier()


## Progress of the current objective: [0..1 or -1 for none, label]. Hex objectives show the target
## hex's % clean; counts show "1 / 3".
## [v7play] Stat keys whose target is an ordinal (the Nth station, tier N), not a count to fill.
const ORDINAL_KEYS: Array[String] = ["hubs_woken", "hubs_seen", "drive_tier", "rocket_tier"]


## The survey is deliberately narrower than the lifetime first-clean stat.
## Show the number of surveyed land hexes needed to cross this exact mark.
static func survey_progress(counts: Vector2i, target: float, expanded: bool) -> Array:
	var share := minf(target, float(counts.x) / maxf(1.0, float(counts.y)))
	# A Verdance cell advances the survey by about 0.011%. Always round
	# down, so the cell before the milestone still looks unfinished.
	var pct := floorf(share * 10000.0 + 1e-8) / 100.0
	var text := "%.2f%% / %d%%" % [pct, roundi(target * 100.0)]
	if expanded and counts.y > 0:
		var need := ceili(target * counts.y - 1e-9)
		text = "%.2f%%  ·  %d / %d" % [pct, mini(counts.x, need), need]
	return [share / maxf(target, 0.0001), text]


## Survey milestones where an early visit can count for a later story step.
static func yard_survey(def: Dictionary) -> bool:
	# A visit can straddle a milestone. Keep guiding the local repair even
	# when the final stretch no longer advertises optional flights.
	return def.get("type") == "planet_pct" and def.has("_planet")


## A percent step with more bases after it on the planet's own route (PlanetSteps.expand_own).
static func offers_survey_flight(def: Dictionary) -> bool:
	return def.get("_flights", false)


## Keep Juno's optional invitation and the rocket's default button together.
## The survey itself still tracks cleaned land and points to nearby work.
func survey_stop() -> int:
	var planet := PlanetSteps.planet()
	var sites := OrbitSites.of(world)
	if not sites or not sites.purpose or sites.purpose.planet != planet or not sites.rocket_unlocked():
		return -1
	var here := sites.purpose.site
	if here < 0 or here != sites.rocket_site() or (here > 0 and not HubPlan.woken(here)):
		return -1
	var next := HubPlan.next_site(planet)
	if next <= 0 or HubPlan.at_limit(planet) or not HubPlan.listed(planet, next):
		return -1
	return next


## Follow a named flight or the card's "Back to" repair after a supply
## trip. A visited town remains open even at the ship's supply limit.
func flight_destination(def: Dictionary) -> String:
	if offers_survey_flight(def):
		var stop := survey_stop()
		return HubPlan.hub_name(PlanetSteps.planet(), stop) if stop > 0 else ""
	if WorldParcels.flight_site(def) >= 0:
		return HubPlan.hub_name(PlanetSteps.planet(), WorldParcels.flight_site(def))
	if def.has("trail"):
		var stop := PlanetSteps.trail_site(world, def)
		return HubPlan.hub_name(PlanetSteps.planet(), stop) if stop >= 0 else ""
	var sid := str(def.get("id", ""))
	var repair: bool = sid.begins_with("hub_wake_") and def.get("key") == "hubs_woken"
	var planet := PlanetSteps.planet()
	if planet == "verdance":
		if not repair and sid not in ["hub_fly_4", "hub_fly_5", "hub_fly_6"]:
			return ""
	elif def.get("_planet") != planet or not (repair or (sid.begins_with("hub_fly_") and def.get("key") == "hubs_seen")):
		return ""
	if def.has("_supply_upgrade") or not (Hub.rocket_built() or GameState.orbit.get("rocket_owned", false)):
		return ""
	var site := plan_site(int(sid.get_slice("_", 2)))
	if site <= 0 or HubPlan.woken(site):
		return ""
	if repair:
		var sites := OrbitSites.of(world)
		if not sites or not _other_base(def, sites) or not HubPlan.seen(site) or situation_to == "home":
			return ""
	elif HubPlan.seen(site) or HubPlan.at_limit(planet):
		return ""
	return HubPlan.hub_name(planet, site)


func progress(expanded: bool = false, def: Dictionary = {}) -> Array:
	if def.is_empty():
		def = current()
	if def.is_empty() or def.has("_ending") or def.get("_bay_action") == "unlock":
		return [-1.0, ""]
	if def.has("_assembly"):
		return [def._assembly, "%d%%" % floori(100.0 * def._assembly)]
	if def.has("_bay_order"):
		# Ready to collect. The parent town's milestone isn't a robot count.
		return [-1.0, ""]
	if def.has("_research_active"):
		return [Research.progress(), tr("%s left") % Research.time_text(Research.remaining())]
	if def.get("type", "") == "river":
		if def.bank == "repair":
			return [-1.0, ""]
		var n: int = def.have
		var needed: int = def.need
		var work := _block_work(def.bank) if n < needed else 0.0
		return [minf(1.0, (n + work) / needed), "%d / %d" % [n, needed]]
	if walking(def):  # [journey] the way to the next base, counted down
		var left: float = walk_left_m(def)
		if left >= 0.0:
			var whole: float = maxf(float(GameState.flags.get("walk_from_m", left)), left)
			GameState.flags["walk_from_m"] = whole
			return [clampf(1.0 - left / maxf(whole, 1.0), 0.0, 1.0), dist_text(left)]
	if def.get("id") == "hub_wake_2":
		# A supply trip leaves the first walk complete. Count down the
		# return distance until the local Windpump job takes over.
		var back := walk_left_m(def)
		if back >= 0.0:
			return [-1.0, dist_text(back)]
	if def.get("hex", false):
		var f: float = hex_fraction()
		return [f, "%d%%" % int(floor(f * 100.0))] if f > 0.0 or target_hex >= 0 else [0.0, ""]
	var wf: String = str(def.get("wait_flag", ""))
	if wf != "" and not GameState.flags.get(wf, false):
		# [v9b] Waiting for plans that arrive by themselves (the Haul Bug's): a bar that fills while
		# they come, so the card shows something moving (it had no number at all).
		var sp: float = Research.story_progress(wf, world) if Research.exists(wf) else -1.0
		return [sp, "%d%%" % int(floor(sp * 100.0))] if sp >= 0.0 else [-1.0, ""]
	if bench_short(def):  # [v9b] saving up for the bench tier the step needs (the Research Desk)
		var bn: float = float(BenchTiers.next_cost().get("cubes", 0.0))
		if bn > 0.0 and BenchTiers.block_reason(world) == "":
			var bh: float = minf(GameState.get_currency("cubes").to_float(), bn)
			return [bh / bn, "%s / %s" % [Currencies.have_text(bh), Settings.fmt(BigNum.from_float(bn))]]
	if str(def.get("type", "")) == "bench" and BenchTiers.tier() < int(def.get("target", 2)):  # [v1guide] saving up: cubes toward the tier
		var need: float = float(BenchTiers.next_cost().get("cubes", 0.0))
		if need > 0.0:
			var have: float = minf(GameState.get_currency("cubes").to_float(), need)
			return [have / need, "%s / %s" % [Currencies.have_text(have), Settings.fmt(BigNum.from_float(need))]]
	var fs: Dictionary = _far_step(def)
	if not fs.is_empty() and int(fs.get("need", 0)) > 0:  # [v13goals] the far base's own count (clean N hexes, repair an outpost)
		var fn: int = int(fs["need"])
		var fh: int = mini(int(fs["have"]), fn)
		if fs.get("outpost", {}).has("hex"):
			return [float(fh) / fn, "%d%% / %d%%" % [fh, fn]]
		var partial := 0.0
		if fs.has("clean_yard") and fh < fn:
			# Only a block inside this yard's survey earns the next tick.
			var sm := OrbitSites.of(world).sm
			var yard := int(fs.clean_yard)
			if sm and yard >= 0 and yard < sm.regions.size():
				partial = _block_work("", sm.regions[yard])
		return [(fh + partial) / fn, "%d / %d" % [fh, fn]]
	var tgt: float = target_of(def)
	if def.get("type") == "planet_pct":
		# The HUD redraws every frame. Walk the regions once per refresh.
		var now := Time.get_ticks_msec()
		if now - _survey_at >= 250:
			var sites := OrbitSites.of(world)
			_survey_counts = sites.sm.live_counts() if sites and sites.sm else Vector2i.ZERO
			var share := float(_survey_counts.x) / maxi(1, _survey_counts.y)
			_survey_earned = Goals.earned_departure(sites.sm, share) if sites and sites.sm else share
			_survey_at = now
		if _survey_earned >= tgt and _survey_counts.x < ceili(tgt * _survey_counts.y - 1e-9):
			# An earned gate may outlast its original cells. Do not invent
			# a live hex count to describe a historical achievement.
			return [1.0, "%.2f%% / %d%%" % [tgt * 100.0, roundi(tgt * 100.0)]]
		return survey_progress(_survey_counts, tgt, expanded)
	var v: float = minf(value_of(def), tgt)
	if v < tgt and crew_lesson(def) and def.get("key") == "hexes_cleaned":
		return [(v + _block_work()) / tgt, "%d / %d" % [int(v), int(tgt)]]
	if v < tgt and str(def.get("type", "")) in ["stat", "robot", "hub_level", "upgrade", "tower", "flag", "build"]:
		# [v6pace] Saving up for the step's price: cubes toward it, a number that goes up (owner: a
		# visible goal with a number at all times). Once it's covered, the step's own count again.
		var pc: Dictionary = _step_price()
		var need_c: float = float(pc.get("cubes", 0.0))
		var have_c: float = GameState.get_currency("cubes").to_float()
		if need_c > 0.0 and have_c < need_c:
			return [have_c / need_c, "%s / %s" % [Currencies.have_text(have_c), Settings.fmt(BigNum.from_float(need_c))]]
	# The number of towns awake is not repair progress. On a return
	# trip, count down to the same boarding spot as the guide.
	if v < tgt and def.get("key") == "hubs_woken" and not flight_destination(def).is_empty():
		var spot := OrbitSites.of(world).rocket_spot
		if is_instance_valid(spot) and spot.is_visible_in_tree():
			return [-1.0, _pad_range(tr("Rocket"), spot.global_position, OrbitSites.BOARDING_RADIUS)]
		return [-1.0, ""]
	if def.get("key") == "hubs_seen" and v >= tgt and str(def.get("id", "")).begins_with("hub_fly_"):
		# Arrival precedes the DONE card by one refresh. There was only one flight.
		return [1.0, ""]
	if v < tgt and def.get("key") == "hubs_seen":
		var stop := flight_destination(def)
		if not stop.is_empty():
			return [-1.0, stop]
	if v < tgt and def.get("id") == "hub_fly_3" and Hub.rocket_built():
		var os := OrbitSites.of(world) if world else null
		var destination := plan_site(3)
		if os and os.sm and destination > 0 and HubHop.first_diversion(os.sm.planet_id, os.rocket_site(), destination):
			return [-1.0, HubPlan.hub_name(os.sm.planet_id, destination)]
	if v < tgt and def.has("far_pad") and GameState.can_afford_all(YardBuilds.def("shuttle").get("cost", {})):
		# The coil is fitted where we found it, even after walking home.
		# Once funded, give the same pad as Juno instead of an empty bar.
		return [-1.0, _rocket_pad_label(def)]
	if str(def.get("type", "")) == "core":
		return [v / maxf(tgt, 0.0001), "%d%%" % int(floor(v * 100.0))]
	if v < tgt and str(def.get("key", "")) in ORDINAL_KEYS and not _step_price().is_empty():
		# [v7play] One action left (wake this station, build this drive): its target is a station or tier
		# number, so "Wake station 6 of 6 [4 / 5]" and "Build the Mk V drive [0 / 5]" read wrong. Price covered: full bar, no count.
		return [1.0, ""]
	return [v / maxf(tgt, 0.0001), ("%d / %d" % [int(v), int(tgt)]) if tgt > 1.0 else ""]


func _order_card(def: Dictionary, order: Dictionary, site: String) -> Dictionary:
	var waiting := def.duplicate()
	var model := tr(str(Economy.robots[order.type].name))
	waiting["_bay_order"] = order.type
	waiting["_bay_site"] = site
	if order.left > 0.0:
		waiting["_assembly"] = 1.0 - float(order.left) / SphereFleet.ASSEMBLY_SECONDS
		waiting["text"] = "%s · %ds" % [model, ceili(float(order.left))]
		waiting["desc"] = tr("Keep cleaning. Come back when your robot is ready.")
	else:
		waiting["text"] = tr("Release %s") % model
		waiting["desc"] = tr("%s ready! Release it at the Bot Bay.") % model
	waiting["short"] = waiting["text"]
	return waiting


func _far_card(def: Dictionary, task: Dictionary) -> Dictionary:
	if task.has("bay_order"):
		return _order_card(def, task.bay_order, task.site)
	def["desc"] = task["text"]
	if task.has("clean_yard"):
		def["_yard_clean"] = Vector2i(task.have, task.need)
		def["_yard_site"] = task.clean_yard
	if task.has("outpost"):
		def["_outpost"] = task["outpost"]
	if task.has("price"):
		# Use the same local bill for the words, price chips and trail. A
		# machine's marked spot can only be used once this bill is covered.
		def["_yard_price"] = task["price"]
		if not GameState.can_afford_all(task["price"]):
			def["desc"] = task["saving"]
	if task.has("offer") and GameState.can_afford_all(task.get("price", {})):
		def["_yard_offer"] = task.offer
	if task.get("upgrade", false):
		def["_supply_upgrade"] = true
		def["text"] = tr("Upgrade the rocket first")
		def["short"] = def["text"]
	return def


static var _count_tail := RegEx.create_from_string("\\s*[:：]\\s*\\d+ / \\d+$")  # ": 3 / 8" at the end of a line


## [v13goals] Far-bases helper: "Wake base N of 6" said nothing while its hexes were cleaned. On a
## wake step, standing at that far base before it is woken: {text, have, need} of the base's current
## step (HubPurpose.step_text: "Dig the landmark out. Clean hexes here: 3 / 8", the outpost, the
## wake and its price), else {}.
func _far_step(def: Dictionary) -> Dictionary:
	var key := str(def.get("key", ""))
	if key not in ["hubs_woken", "hubs_seen"] or world == null:
		return {}
	var os_: OrbitSites = OrbitSites.of(world)
	if os_ == null or os_.purpose == null:
		return {}
	var hp: HubPurpose = os_.purpose
	var sid := str(def.get("id", ""))
	if def.has("_visit") and hp.site != _visiting_yard:
		return {}
	if key == "hubs_seen":
		# Optional stops can fill a tier earlier than the normal story order.
		if (hp.planet == "verdance" or def.get("_planet") == hp.planet) and sid.begins_with("hub_fly_") and Hub.rocket_built():
			var target := plan_site(int(sid.get_slice("_", 2)))
			if target > 0 and not HubPlan.seen(target) and not HubPlan.woken(target) and hp.needs_supply_upgrade(target):
				return {"text": hp.limit_text(), "upgrade": true}
		return {}
	if _other_base(def, os_):
		var target := plan_site(int(sid.get_slice("_", 2)))
		var town := HubPlan.hub_name(hp.planet, target)
		# The beam can lead to the parked rocket instead. Say so.
		if _back_point(def, os_) != os_.sm.pad_xf(target).origin:
			return {"text": tr("Next stop, %s. Pick it at the rocket.") % town}
		return {"text": (tr("Back to %s") if HubPlan.seen(target) else tr("Next stop, %s.")) % town}
	if hp.site <= 0 or HubPlan.woken(hp.site):
		return {}
	var st: Dictionary = hp.current_step(hp.site)
	if st.is_empty():
		return {}
	# Keep an unpaid wake on the same local bill as the earlier builds.
	# A recent Lift warning must leave a loaded player headed to the scale.
	if st["do"] == "wake" and not hp.needs_supply_upgrade(hp.site):
		var cost := HubPlan.wake_cost(hp.planet)
		if not GameState.can_afford_all(cost):
			var saving := tr("Save up for %s.") % HubPlan.landmark_name(hp.planet, hp.site)
			var yard := FarYard.of(world)
			var scale: Depot = yard.depot(hp.site) if yard and yard.site() == hp.site else null
			if is_instance_valid(scale) and scale.is_visible_in_tree() and scale.is_physics_processing() \
					and Pace.baler_unlocked() and GameState.can_afford_all({"parts": cost.get("parts", 0)}):
				if hp.planet != "verdance":
					saving = tr("Carry bales to the scale by the bin for %s.") % Currencies.local_unit(hp.planet)
				else:
					saving = tr("Carry bales to the scale by the bin for cubes.")
			return {"text": hp.step_text(hp.site, st), "price": cost, "saving": saving}
	var need: int = int(st.get("need", 0)) if str(st.get("do", "")) in ["clean", "outposts"] else 0
	var txt: String = hp.step_text(hp.site, st)
	if st["do"] == "outposts":
		var ruin := hp.outpost_focus()
		if ruin.has("hex"):
			return {"text": tr("Clean the hex with the ruined outpost."), "outpost": ruin, "have": ruin["have"], "need": ruin["need"]}
		if ruin.has("price"):
			var repair := {"text": tr("Repair a ruined outpost.") if need == 1 else txt, "outpost": ruin,
				"have": int(st["have"]), "need": need, "price": ruin["price"], "saving": tr("Save up to repair the outpost.")}
			if PlanetSteps.guided(hp.planet) and need == 1:
				repair["offer"] = tr("Repair outpost")
			return repair
	if st["do"] == "job":  # the marker goes from spot to spot; a hex in the way is cleared first
		var spot := hp.job_focus()
		var in_way := spot.has("hex")
		var said := _count_tail.sub(str(spot.get("text", txt)), "")  # the bar has the count
		return {"text": said, "outpost": spot,
			"have": int(spot["have"] if in_way else st["have"]), "need": int(spot["need"] if in_way else st["need"])}
	if st["do"] == "build" and st["id"] == FarYard.BIN:  # free: no bill, no saving up
		return {"text": txt}
	if st["do"] == "build":
		var machine := str(st["id"])
		var build := {"text": txt, "price": FarYard.cost(hp.planet, machine),
			"saving": tr("Save up for %s.") % FarYard.title(machine)}
		if PlanetSteps.guided(hp.planet):
			build["offer"] = tr("Build %s") % FarYard.title(machine)
		return build
	if st["do"] == "wake" and PlanetSteps.guided(hp.planet) and not hp.needs_supply_upgrade(hp.site):
		return {"text": txt, "offer": tr("Wake %s") % HubPlan.landmark_name(hp.planet, hp.site)}
	if st["do"] == "robot" and world.get("fleet") is Fleet:
		if world.fleet is SphereFleet:
			var paid: Dictionary = (world.fleet as SphereFleet).bay_orders().get(str(hp.site), {})
			if not paid.is_empty():
				return {"bay_order": paid, "site": str(hp.site)}
		var hire := BenchBots.local_hire_offer(world.get("fleet"), hp.planet)
		if not hire.is_empty():
			var order := {"text": txt, "saving": tr("Save up for a robot at this base."), "price": hire.price}
			if PlanetSteps.guided(hp.planet):
				order["offer"] = tr("Bot Bay") + "  ·  " + tr(str(Economy.robots[hire.id].name))
			return order
	if str(st.get("do", "")) == "clean":  # the count is the card's own: one plain line
		var town := HubPlan.hub_name(hp.planet, hp.site)
		if need > 1 and not town.is_empty():
			txt = tr("Clean %d hexes near %s.") % [need, town]
		else:
			txt = tr_n("Clean %d hex first.", "Clean %d hexes first.", need) % need
		return {"text": txt, "have": int(st.get("have", 0)), "need": need, "clean_yard": hp.site}
	return {"text": txt, "have": int(st.get("have", 0)), "need": need,
		"upgrade": st.get("do", "") == "wake" and hp.needs_supply_upgrade(hp.site)}


## Paint the next segment while Lumi works. The saved count still advances
## only on a whole clear. River objectives also restrict this to one bank.
func _block_work(bank: String = "", region: Variant = null) -> float:
	if world == null or (bank != "" and not Bellford.active()):
		return 0.0
	var f := world.get("field") as HexField
	if f == null:
		return 0.0
	var best := _block_piece(f, target_hex, bank) if region == null or target_hex in region else 0.0
	var pilot := world.get("patch") as Patch
	var focus := pilot.focus_hex() if pilot else -1
	if focus != target_hex and (region == null or focus in region):
		best = maxf(best, _block_piece(f, focus, bank))
	return best


func _block_piece(f: HexField, h: int, bank: String) -> float:
	if h < 0 or h >= f.hex_count() or f.is_clean(h) or f.is_water(h) or f.hex_hub[h] != 0:
		return 0.0
	if f.hex_total[h] <= 0.0 or (bank != "" and not Bellford.inst.can_outline(h, bank == "east")):
		return 0.0
	return clampf(f.removed_fraction(h) / maxf(f.clean_threshold, 0.01), 0.0, 0.999)


## [clarity] The bar of a "clean a hex" step. The step is done when ANY hex is clean, so the bar is
## the hex nearest to done of the two the player can be working on: the outlined one and the one
## Lumi stands in (it showed the outlined hex only: cleaning the hex next to it finished the step
## with the bar at a third).
func hex_fraction() -> float:
	if world == null or world.get("field") == null:
		return 0.0
	var f: HexField = world.field
	var best: float = f.removed_fraction(target_hex) if target_hex >= 0 and target_hex < f.hex_count() else 0.0
	var p: Patch = world.get("patch") as Patch
	var fh: int = p.focus_hex() if p else -1
	if fh >= 0 and fh != target_hex and fh < f.hex_count() and f.hex_hub[fh] == 0 and not f.is_water(fh) and not f.is_clean(fh):
		best = maxf(best, f.removed_fraction(fh))
	return best


# --- Frame ------------------------------------------------------------------------------------

## The Recycler or crew can cover the last Part between guide updates.
## Retire the Parts hint before the HUD draws and refresh the beam this frame.
func _on_parts_changed(id: String, balance: BigNum) -> void:
	if id != "parts" or situation_kind != "part":
		return
	var need := float(_step_price().get("parts", 0.0))
	if need > 0.0 and balance.to_float() >= need:
		situation = ""
		situation_kind = ""
		_t = 0.0


func _process(delta: float) -> void:
	if world == null:
		return
	way_left_s = maxf(0.0, way_left_s - delta)
	_update_focus()
	var gl: Goals = goals()
	if gl and not gl.driven:
		gl.driven = true  # [v1guide] the card drives the goals: one step at a time
	if not revealed:
		# [v9a] Goal audit: before the card shows (WREN's brief), the restart checklist runs and its
		# beam must follow it; the waypoint was only refreshed after the reveal, so it stayed on the
		# bench while the checklist said "Empty your chest into the trash bin".
		_t -= delta
		if _t <= 0.0:
			_t = REFRESH_S
			waypoint.set_target(null if guide_off() else marker_target())
		return
	_narrate()  # [v2guide]
	_full_float_t = maxf(0.0, _full_float_t - delta)
	_bale_reminder(delta)
	_hold = maxf(0.0, _hold - delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = REFRESH_S
	var ht: int = Hitch.t()
	_refresh()
	Hitch.mark("objective refresh", ht)


func _refresh() -> void:
	_refresh_route()
	if _hold <= 0.0 and _fold_front():  # [clarity] goals that already hold never come up on the card
		changed.emit(step)
	var def: Dictionary = current()
	_set_survey(def)
	var river_id: String = def.get("id", "") if def.get("type", "") == "river" else ""
	if river_id != _river_id:
		# A fast repair can finish while Juno is still at the controls.
		if not _river_id.is_empty() and is_instance_valid(Subtitles.current):
			Subtitles.current.dismiss_guide(_river_id)
			if _river_id == "wend_west":
				Subtitles.current.dismiss_guide("wend_west/haul")
		_river_id = river_id
		_bank_t = 0.0
		_set_hex(-1)
		changed.emit(step)
	if def.has("_ending") != _ending_was:  # [end] the last step came up, or the end card closed: the card follows
		_ending_was = def.has("_ending")
		changed.emit(step)
	if def.has("_assembly"):
		# Both rockets and manual hires have paid assembly periods.
		_set_hex(-1)
		situation = ""
		waypoint.set_target(null)
		return
	_nudge_tick(REFRESH_S, def)
	_lost_tick(REFRESH_S, def)
	_tip_tick(REFRESH_S, def)
	var sf: String = str(def.get("sets_flag", ""))  # [v10pace] a step that opens something as it starts (the Shuttle build)
	if sf != "" and _hold <= 0.0 and not GameState.flags.get(sf, false):
		GameState.flags[sf] = true
	situation = situation_hint(REFRESH_S)  # [v3clear]
	if situation == "" and _stuck_on != "" and _stuck_on == str(def.get("id", "")):
		situation = stuck_hint(def)
	_walk_beats(def)  # [journey]
	if def.is_empty() or (_hold > 0.0 and not _keep_survey_hex(def)):
		_set_hex(-1)
	waypoint.set_target(null if guide_off() else marker_target())
	if def.is_empty() or _hold > 0.0:
		return
	if def.has("_ending"):  # [end] nothing to count or outline: the beam and the director do the rest
		_set_hex(-1)
		return
	if value_of(def) >= target_of(def):
		if def.has("_home_route"):
			_set_hex(-1)  # Homeward records the survey. No extra mission reward.
			return
		complete()
		return
	if def.has("_goal"):
		_goal_seen = int(def["_goal"])  # it stood on the card unmet: finishing it is the player's doing
	if def.get("_outpost", {}).has("hex"):
		# Keep the beam on the sign. Only this hex counts for its repair.
		_set_hex(int(def["_outpost"]["hex"]))
	elif def.get("_buried", false):
		# Follow the survey marker until the matching pieces stream in.
		var spot := int(def["_survey_cell"])
		_set_hex(spot if _hex_ok(spot) else -1)
	elif def.get("id") == "ochre_depot":
		# Keep looking for a finishable block even while the bench is suggested.
		_set_hex(_pick_hex(true))
	elif def.get("hex", false) or str(step_target(def).get("to", "")) == "hex":  # [v1guide] every step on dirty ground gets its hex
		_set_hex(_pick_hex())
		if DevHooks.has("objective-clean") and target_hex >= 0 and not _dev_cleaned:  # dev: part-clean it
			_dev_cleaned = true
			_dev_clean(clampf(DevHooks.get_f("objective-clean", 0.4), 0.0, 0.95))
	else:
		_set_hex(-1)


func complete() -> void:
	if done():
		return
	press_bonus = 0
	if step >= chain.size():
		_complete_goal()
		return
	var i: int = step
	var ch0: int = chapter()  # [chapters]
	step += 1
	# An optional hire already working on these blocks counts immediately.
	# Don't point back to the Bay or play a second completion on the next tick.
	if step < chain.size() and chain[i].get("id") in ["hex3", "hex10"] \
			and chain[step].get("id") in ["robot2", "haul"] and value_of(chain[step]) >= target_of(chain[step]):
		step += 1
	while step < chain.size() and _done_before(chain[step]):
		step += 1
	if offers_survey_flight(chain[i]) or chain[i].has("trail"):  # after a planet's own chapter too: a base may have been woken before its turn
		# Early flights and repairs already had their moment and their gift.
		# Resume at the first unpaid step, just as Continue would.
		while step < chain.size() and PlanetSteps.is_hub_step(chain[step]) and value_of(chain[step]) >= target_of(chain[step]):
			step += 1
	if step < chain.size() and chain[step].has("trail") and value_of(chain[step]) >= target_of(chain[step]):
		# A chapter that is left out (a save from before it, a sea no boat can sail) counts as done long
		# before the card comes to it: it is passed at once, its steps don't come up one after the other.
		while step < chain.size() and value_of(chain[step]) >= target_of(chain[step]):
			step += 1
	GameState.flags["objective_step"] = step
	if DevHooks.has("autoplay"):  # pacing log
		print("[onboard] objective %s done at %.1f min" % [str(chain[i].get("id", "")), float(GameState.stats.get("time_played", 0.0)) / 60.0])
	_hold = NEXT_DELAY_S
	_set_hex(-1)
	var paid: String = ""
	for k: int in range(i, step):  # one that held already was passed on the way
		if chain[k].has("goal") and value_of(chain[k]) >= target_of(chain[k]):
			paid = _pay_goal(str(chain[k]["goal"]))
	_fold_goals()  # [v1guide] goals that already hold ride along (paid, without a word)
	if chain[i].get("id") == "power" and goals() != null:
		press_bonus = goals().fold_first_perfect()
	if step >= chain.size():
		_fold_front()  # [clarity] the story is done: the goals it already covered don't come up one by one
	# [clarity] The card is the message: it turns green, says DONE, and the next step slides in. The
	# "Objective complete · <title>  +N cubes" toast repeated the card on every step change (the
	# first four steps each fold a goal in, so it came every time, on top of the Baler's and the
	# tower's own lines). The folded cubes are paid; the counter shows them.
	if Time.get_ticks_msec() >= quiet_until_ms:  # a moment with its own sound (a base waking) keeps to that one
		chimes += 1
		Audio.play_turn("chime", 1.2, -8.0)  # [sound] takes its turn with the stingers
	last_notice = ""
	var turn: String = _chapter_turn(ch0)  # [chapters] the chapter that ends says so, once (the step itself stays quiet)
	# The rocket just rose on the pad. Let WREN introduce the climb
	# without leaving a launch announcement queued for the crash site.
	var launch: bool = chain[i].get("id") == "shuttle" and chain[i].has("far_pad")
	if turn != "" and not launch:
		last_notice = turn
		var hud: Variant = world.get("hud") if world else null
		if hud != null and (hud as Object).has_method("notify"):
			hud.call("notify", turn, "goal")
	elif paid != "":
		last_notice = tr("Goal complete  ·  %s") % (task_title(chain[i]) + "    " + paid)
		var bar: Variant = world.get("hud") if world else null
		if bar != null and (bar as Object).has_method("notify"):
			bar.call("notify", last_notice, "goal")
	completed.emit(i)
	clear_receipt = null
	if not done() and is_inside_tree():
		get_tree().create_timer(NEXT_DELAY_S).timeout.connect(func() -> void:
			changed.emit(step))  # [v2guide] WREN's line for the step: _narrate
	else:
		changed.emit(step)


## Only live during completed.emit. The visible card can acknowledge the
## survey payment so the same receipt needn't queue behind Juno's next line.
var survey_payment: Dictionary = {}


## [v1guide] A goal step is done: pay it (Goals.complete), fold in the ones that already hold, and
## bring the next step after the beat.
func _complete_goal() -> void:
	var gi: int = _goal_index()
	var g: Goals = goals()
	if gi < 0 or g == null:
		return
	var text: String = task_title(g.chain[gi])  # the card's own words
	var rw: String = GoalsPanel.reward_text(g.reward_of(gi), 1.0)
	var ch0: int = chapter()  # [chapters]
	# The Big Wheel and Tall Stack are goal steps. Their wake already
	# announces the repair. Keep its sting and still pay the goal in full.
	var wake: bool = g.chain[gi].get("key") == "hubs_woken" and Time.get_ticks_msec() < quiet_until_ms
	var was_quiet := g.quiet
	if wake:
		g.quiet = true
	g.complete(gi)
	g.quiet = was_quiet
	if _goal_seen == gi and Goals.is_return(str(g.chain[gi].id)):
		# Offer the next stop only after an earned survey, never on Continue.
		return_invite_until_ms = Time.get_ticks_msec() + RETURN_INVITE_MS
	if g.chain[gi].get("id") == "pct_21" and Homeward.first_repair_route():
		# This is the 13% goal. A load that folds an old goal skips the cue.
		StoryArc.preview_leave(0, _wren())
	var pay_on_card: bool = _goal_seen == gi and g.chain[gi].get("type") == "planet_pct" and rw != "" and PlanetSteps.guided()
	var next_survey := ""
	if _goal_seen == gi and target_hex >= 0:
		next_survey = {"pct_17": "pct_21", "pct_21": "pct_25"}.get(g.chain[gi].id, "")
	_goal_seen = -1
	_fold_front()  # [clarity] the goals behind it that already hold: paid quietly, never shown as a row of "Goal complete"
	if DevHooks.has("autoplay"):
		print("[onboard] goal %s done at %.1f min" % [str(g.chain[gi].get("id", "")), float(GameState.stats.get("time_played", 0.0)) / 60.0])
	_hold = NEXT_DELAY_S
	var upcoming := current() if not next_survey.is_empty() else {}
	if next_survey.is_empty() or upcoming.get("id") != next_survey or not _keep_survey_hex(upcoming):
		_set_hex(-1)
	var turn := _chapter_turn(ch0)
	last_notice = "" if wake else Chapters.with_done(tr("Goal complete  ·  %s") % text + (("    " + rw) if rw != "" else ""), turn)
	if pay_on_card:
		# WREN has the radio for the flight briefing. Put the chapter
		# handoff on the same card as the payment when it fits.
		survey_payment = {"id": g.chain[gi].id, "reward": g.reward_of(gi), "chapter": turn, "shown": false}
	completed.emit(step)
	if survey_payment.get("shown", false):
		last_notice = ""
	survey_payment = {}
	var hud: Variant = world.get("hud") if world else null
	if last_notice != "" and hud != null and (hud as Object).has_method("notify"):
		hud.call("notify", last_notice, "goal")
	if is_inside_tree():
		get_tree().create_timer(NEXT_DELAY_S).timeout.connect(func() -> void: changed.emit(step))
	else:
		changed.emit(step)


## [clarity] The goal that stood on the card unmet (-1: none yet). A goal that already holds when
## it comes up was not seen: it is folded in quietly (_fold_front).
var _goal_seen: int = -1
## [clarity] Until this tick (ms) a finished step plays no chime of its own (HubPurpose.wake: the
## base's sting is the one sound of that moment).
static var quiet_until_ms: int = 0


## [clarity] Owner: "far too many messages at once". Once the story steps are done, every goal
## that already held came up on the card for a moment and completed with a toast, a coin and a
## chime, one every 1.5 s (a dozen in a row in a normal game). Now the goals at the front of the
## chain that already hold are paid without a toast or a sound and never reach the card: the card
## goes straight to the first goal that is still to do. True when it folded any.
func _fold_front() -> bool:
	var g: Goals = goals()
	if g == null or step < chain.size():
		return false
	var any: bool = false
	var was: bool = g.quiet
	g.quiet = true
	while true:
		var i := _goal_index(true)
		if i < 0 or i == _goal_seen or g.value_of(i) < g.target_of(i):
			break
		if DevHooks.has("autoplay"):
			print("[onboard] goal %s folded in at %.1f min" % [str(g.chain[i].get("id", "")), float(GameState.stats.get("time_played", 0.0)) / 60.0])
		g.complete(i)
		any = true
	g.quiet = was
	return any


# --- [clarity] The calm nudge --------------------------------------------------------------------
# Nothing told a player who had stopped: the card's why line folds away after a few seconds and
# never came back. When the step has stood still for NUDGE_S of play (no progress on it, nothing
# picked up, pressed, sold or emptied; time in menus, films and while a message is up not counted)
# the card unfolds its why again and the beam swells once. At most once per NUDGE_GAP_S.

const NUDGE_S: float = 50.0
const NUDGE_GAP_S: float = 120.0
## With a strong guide (Settings.guide_level) it comes sooner.
const NUDGE_STRONG_S: float = 30.0
const NUDGE_STRONG_GAP_S: float = 60.0

var nudges: int = 0
var chimes: int = 0  ## finished steps that played their chime (tests)
var _nudge_t: float = 0.0
var _nudge_gap: float = 0.0
var _nudge_sig: String = ""
var _stuck_on: String = ""  ## the route step whose own "hint" is on the card since a nudge


## What counts as doing something for the step: its place on the timeline, its count, and Lumi's
## own work (trash picked up, bales pressed and sold, the chest emptied, what he carries).
func nudge_signature(def: Dictionary) -> String:
	var p: Patch = _patch()
	var st: Dictionary = GameState.stats
	var load: int = int(p.compartment.fill) if p and p.compartment else 0
	var bales: int = p.carried.size() if p else 0
	return "%d|%s|%d|%d|%d|%d|%d|%d" % [position(), str(progress(false, def)[1]), int(st.get("junk_scooped", 0)), int(st.get("cubes_made", 0)),
		int(st.get("cubes_cashed", 0)), int(st.get("junk_dumps", 0)), load, bales]


## Play time only: not in a menu, a film or a flight, and not while a message is on the bar.
func _nudge_paused() -> bool:
	if world == null or _hold > 0.0:
		return true
	if world.has_method("any_modal_open") and bool(world.call("any_modal_open")):
		return true
	if world.get("launching") == true:
		return true
	var intro: Variant = world.get("intro")
	if intro is Intro and (intro as Intro).busy():
		return true
	var s: Subtitles = Subtitles.current
	return s != null and is_instance_valid(s) and s.current_text() != ""


func _nudge_tick(dt: float, def: Dictionary) -> void:
	_nudge_gap = maxf(0.0, _nudge_gap - dt)
	if def.is_empty():
		_nudge_t = 0.0
		return
	var sig: String = nudge_signature(def)
	if sig != _nudge_sig:
		_nudge_sig = sig
		_nudge_t = 0.0
		return
	if _nudge_paused():
		return
	_nudge_t += dt
	var strong := Settings.guide_level == Access.Guide.STRONG
	if _nudge_t >= (NUDGE_STRONG_S if strong else NUDGE_S) and _nudge_gap <= 0.0:
		_nudge_t = 0.0
		_nudge_gap = NUDGE_STRONG_GAP_S if strong else NUDGE_GAP_S
		nudges += 1
		if strong or _has_route_hint(def):
			_stuck_on = str(def.get("id", ""))
		if waypoint:
			waypoint.pulse()
		nudged.emit()


static func _has_route_hint(def: Dictionary) -> bool:
	return def.has("_planet") and def.has("hint") and PlanetSteps.guided()


## The line on the card once the player has stood still on a step: the step's own hint. A strong guide
## has one for every step. (A hint that belongs to a wait or to a missing desk is on the card already,
## and is wrong once that is over; dump3's is a reason, not a direction.)
func stuck_hint(def: Dictionary) -> String:
	if _has_route_hint(def):
		return glyphs(tr(str(def["hint"])))
	if Settings.guide_level != Access.Guide.STRONG:
		return ""
	if def.has("hint") and not def.has("wait_flag") and not def.has("needs_bench") and def.get("id") != "dump3":
		return glyphs(tr(str(def["hint"])))
	if marker_target() is Vector3:
		return tr("Follow the amber marker.")
	return ask_tip()


## How to ask Juno, or "" while his button has no key.
static func ask_tip() -> String:
	var key := Settings.glyph("open_juno")
	return "" if key == "—" else TranslationServer.translate("Press %s and choose Show me the way.") % key


# --- Lost but busy ---------------------------------------------------------------------------------
# The nudge above starts over with every piece of trash, so a player who cleans happily in the wrong
# place never heard a word. This looks at the step alone: its place, its count, what its price still
# needs, and whether Lumi has come nearer to the marker. When none of them has moved for LOST_S of
# play, Juno says the task once more and names "Show me the way" (GlimDirector.say_lost).

const LOST_S: float = 300.0
const LOST_STRONG_S: float = 180.0
const LOST_GAP_S: float = 600.0
const LOST_LOOK_S: float = 1.0
## Coming this much nearer to the marker counts as getting on.
const LOST_NEARER_M: float = 3.0
## Standing still for longer than this is not busy: the nudge above has that case.
const LOST_IDLE_S: float = 20.0

var lost_tips: int = 0
var _lost_t: float = 0.0
var _lost_gap: float = 0.0
var _lost_look: float = 0.0
var _lost_sig: String = ""
var _lost_mark: Variant = null
var _lost_near: float = INF
var _lost_at := Vector3.INF
var _lost_idle: float = 0.0


## What counts as getting on with the step. Trash only does where any trash is the job.
func lost_signature(def: Dictionary) -> String:
	var pr: Array = progress(false, def)
	var out := "%d|%s|%s|%.2f" % [position(), str(def.get("id", "")), str(pr[1]), float(pr[0])]
	var price: Dictionary = Currencies.fold(step_price(def))
	for id: String in Currencies.IDS:
		var need := float(price.get(id, 0.0))
		if need > 0.0:
			out += "|%d" % floori(minf(GameState.get_currency(id).to_float(), need))
	if _free_cleaning(def):
		out += "|%d" % int(GameState.stats.get("junk_scooped", 0))
	elif def.get("type") == "planet_pct" or def.has("_survey_cell") or def.has("bank") or def.has("_outpost") or def.has("_yard_clean"):
		# A big hex can take longer than LOST_S, and the count only moves once it is clean.
		var f := world.get("field") as HexField if world else null
		if f and target_hex >= 0 and target_hex < f.hex_count():
			out += "|%d:%d" % [target_hex, floori(f.removed_fraction(target_hex) * 20.0)]
	return out


static func _free_cleaning(def: Dictionary) -> bool:
	if def.has("_survey_cell") or def.has("bank") or def.has("_outpost") or def.has("_yard_clean"):
		return false
	return str(def.get("key", "")) in ["hexes_cleaned", "junk_scooped"] or bool(def.get("hex", false))


func _lost_tick(dt: float, def: Dictionary) -> void:
	_lost_gap = maxf(0.0, _lost_gap - dt)
	_lost_look += dt
	if _lost_look < LOST_LOOK_S:
		return
	var passed := _lost_look
	_lost_look = 0.0
	if def.is_empty() or def.has("_ending") or Settings.guide_level == Access.Guide.OFF:
		_lost_t = 0.0
		return
	# The restart checklist has its own directions, and a step without a place (a wait, "pet a cat") has no way to show.
	var wait := str(def.get("wait_flag", ""))
	var waits: bool = def.has("_research_active") or (wait != "" and not GameState.flags.get(wait, false))
	if _checklist_active() or waits or str(step_target(def).get("to", "")) == "":
		_lost_t = 0.0
		return
	if _nudge_paused() or ShuttleBuild.building or guide_off():
		return
	var p := _patch()
	if p and p.is_inside_tree():
		_lost_idle += passed
		if not _lost_at.is_finite() or p.global_position.distance_to(_lost_at) > 1.0:
			_lost_at = p.global_position
			_lost_idle = 0.0
		var mark: Variant = waypoint_target()
		if mark is Vector3:
			var left := OrbitUp.ground_dist(p.global_position, mark)
			if not _lost_mark is Vector3 or (mark as Vector3).distance_to(_lost_mark) > LOST_NEARER_M:
				_lost_near = left  # another place: measured from here
			elif left < _lost_near - LOST_NEARER_M:
				_lost_near = left
				_lost_t = 0.0
		_lost_mark = mark
	var sig := lost_signature(def)
	if sig != _lost_sig:
		_lost_sig = sig
		_lost_t = 0.0
		return
	if _lost_idle < LOST_IDLE_S:
		_lost_t += passed
	if _lost_t < (LOST_STRONG_S if Settings.guide_level == Access.Guide.STRONG else LOST_S) or _lost_gap > 0.0:
		return
	var juno := GlimDirector.of(world)
	if juno and juno.say_lost():  # else the bar is busy, or Juno is not up yet: the next look asks again
		_lost_t = 0.0
		_lost_gap = LOST_GAP_S
		lost_tips += 1


# --- The target hex -----------------------------------------------------------------------------

func _hex_ok(h: int, lift: int = -1) -> bool:
	var f: HexField = world.field
	# [v9c] A hex whose pieces aren't laid yet looked finishable to Pace.hex_clearable (no pieces, so
	# nothing too heavy): the card could outline a far hex a third full of junk over Lumi's lift.
	var mz: Variant = f.get("materialized")
	if mz is PackedByteArray and h >= 0 and h < (mz as PackedByteArray).size() and (mz as PackedByteArray)[h] == 0:
		return false
	return h >= 0 and h < f.hex_count() and _bank_allows(h) and not f.is_clean(h) and f.hex_hub[h] == 0 and not f.is_water(h) and not f.locked.has(h) and Pace.hex_clearable(f, h, lift)


## The hex to finish: kept while it is unfinished, so the outline doesn't flicker as Lumi walks.
## Moves to the hex Lumi is working on once that one is clearly further along, or when Lumi has
## wandered off; otherwise the most-cleared unfinished hex near him.
var _none_near: bool = false  # [v9c] _pick_hex looked 6 rings out and found no finishable hex
## Laid blocks within 6 rings that only a stronger Lift can finish, counted while none can be outlined.
## A walk into Garden Row with Lift level 1 stops at such ground, 200 m short of the pad's light blocks
## (data/start_area.json station_radius_m): "Clean 1 hex first" stood there with no outline.
var _heavy_near: int = 0
const HEAVY_BLOCKS := 12


## When a crew reaches 10% or 13% elsewhere, keep Lumi's unfinished block
## through the completion beat. Never select new work until the beat ends.
func _keep_survey_hex(def: Dictionary) -> bool:
	if target_hex < 0 or not _survey or def.get("id") not in ["pct_21", "pct_25"] \
			or int(def.get("_survey_cell", -1)) < 0 or def.get("_launch_work", {}).get("cue") == "claim" \
			or step_target(def).get("to") != "hex" or not situation_target().is_empty():
		return false
	var f := world.get("field") as SphereField
	var p := _patch()
	return f != null and p != null and _hex_ok(target_hex) and f.cells.is_dirty(target_hex) \
		and f.removed_fraction(target_hex) > 0.0 and OrbitUp.ground_dist(p.global_position, f.hex_center(target_hex)) <= f.hex_size * 6.0


## Prefer the regions that advance the current percentage. The separate
## selling hint can still lead to ordinary trash when saving for the drive.
func _set_survey(def: Dictionary) -> void:
	var yard := int(def.get("_yard_site", -1))
	var yard_changed := yard != survey_yard
	if yard_changed:
		survey_yard = yard
		_yard_cells.clear()
		if yard >= 0:
			var local_sites := OrbitSites.of(world)
			if local_sites and local_sites.sm and yard < local_sites.sm.regions.size():
				# Match region_counts, including cells shared by adjacent regions.
				for cell in local_sites.sm.regions[yard]:
					_yard_cells[cell] = true
	survey_work = def.get("_yard_clean", Vector2i.ZERO)
	var sites := OrbitSites.of(world) if def.get("type") == "planet_pct" else null
	var sm := sites.sm if sites else null
	var funding: bool = def.get("_launch_work", {}).get("cue", "") in ["full_bales", "parts", "fund_drive"] \
		or (def.get("id") == "home_drive_5" and def.has("_survey_cell"))
	var first_clear: bool = def.get("id") == "home_drive_5" and def.get("_launch_work", {}).get("cue") == "parts"
	survey_target = float(def.get("target", 0.0)) if sm and not funding else 0.0
	if not yard_changed and sm == _survey and funding == _funding and first_clear == _first_clear_only:
		return
	# A milestone payout can cover the drive. During the beat, _refresh
	# checks whether the same survey still wants this block.
	if yard_changed or sm != _survey or _hold <= 0.0:
		_set_hex(-1)
	_survey = sm
	_survey_all = sm.all_regions_count() if sm else false
	_funding = funding
	_first_clear_only = first_clear
	_survey_at = -100000
	_trash_t = -100000
	_far_t = -100000
	_none_near = false


## The card and the two optional pickup assists agree on the last quarter.
func finishing_yard_hex() -> int:
	if survey_yard < 0 or target_hex < 0 or not _yard_cells.has(target_hex) or not world:
		return -1
	var field := world.get("field") as HexField
	if not field or target_hex >= field.hex_count() or field.is_clean(target_hex):
		return -1
	if field.hex_total[target_hex] <= 0.0 or field.removed_fraction(target_hex) < 0.75:
		return -1
	return target_hex


func _bank_allows(h: int) -> bool:
	if not _yard_cells.is_empty() and not _yard_cells.has(h):
		return false
	if _first_clear_only and GameState.orbit.get("hexes_paid", {}).has(str(h)):
		return false
	if _survey and not _survey.counts_for_pct(h, _survey_all):
		return false
	if _river_id == "" or not Bellford.active():
		return true
	var town: Bellford = Bellford.inst
	return town.can_outline(h, _river_id == "wend_east")


## Just off the west ramp, one of the remaining blocks can open a short
## return route for the loaded crew. Its repair is always optional.
func _scale_on_return(at: Vector3, reach: float) -> Dictionary:
	if not Bellford.active() or not Bellford.bridge_fixed() or not Bellford.inst.bridge:
		return {}
	var ramp := Bellford.inst.bridge.global_position
	if at.distance_to(ramp) > Bellford.EXIT_RADIUS + 3.0 * GlobeSpec.HEX_M:
		return {}
	var posts := world.get("outposts") as Outposts
	var fleet := world.get("fleet") as SphereFleet
	if not posts or posts.hub_index != 0 or posts.building or not fleet or not fleet.crew:
		return {}
	var crew := fleet.crew
	var home := crew.hub_cell
	if not crew.crossing or not crew.short_haul.get(home, false) or fleet.here_hub() != home or fleet.crew_size("haul") == 0:
		return {}
	var field := world.get("field") as HexField
	var current_scale := Outposts.nearest_depot(world, ramp)
	var limit := minf(reach, ramp.distance_to(current_scale.global_position)) if current_scale else reach
	for i: int in mini(posts.items.size(), posts.spots.size()):
		if posts.level_of(i) != 0 or posts.items[i].busy:
			continue
		var h := int(posts.spots[i]["hex"])
		var point := field.hex_center(h)
		if point.distance_to(ramp) >= limit or point.distance_to(at) > reach or not _hex_ok(h):
			continue
		var price := posts.repair_cost(i)
		if not Hub.can_pay(price) or not crew.can_haul(home, h):
			continue
		for bale: Dictionary in crew.bales:
			var cell := int(bale.cell)
			if bale.get("claimed", "") == "" and crew.crossing.east.has(cell) and crew.can_haul(home, cell):
				return {"hex": h, "price": price}
	return {}


var _depot_blocked := false
## The hex outlined when the game was saved: Continue outlines it again, not a neighbour. -1 once used.
var _saved_hex: int = -1


func _pick_hex(check_depot: bool = false) -> int:
	_depot_blocked = false
	_heavy_near = 0
	var f: HexField = world.field
	var p: Patch = world.patch
	if f == null or p == null:
		return -1
	var at: Vector3 = p.global_position
	var fh: int = p.focus_hex()
	var h: int = target_hex
	if h < 0 and _saved_hex >= 0:
		h = _saved_hex
		_saved_hex = -1
	if _hex_ok(h):
		if fh != h and _hex_ok(fh) and f.removed_fraction(fh) > f.removed_fraction(h) + 0.15:
			h = fh
		elif OrbitUp.ground_dist(at, f.hex_center(h)) > f.hex_size * 6.0:  # [orbB] along the ground
			h = -1
	else:
		h = -1
	if h < 0:
		if _hex_ok(fh):
			h = fh
		else:
			var best: float = -INF
			for hid: int in f.hexes_near(at, 2):
				if not _hex_ok(hid):
					continue
				var score: float = f.removed_fraction(hid) - f.hex_center(hid).distance_to(at) * 0.01
				if score > best:
					best = score
					h = hid
			if h < 0:  # [v9c] a far station's pad stands in its town: its junk starts 4+ hexes out, so look wider (nearest first)
				var bd: float = INF
				var lay: int = -1  # the nearest candidate whose pieces aren't laid yet
				var lay_d: float = INF
				var mz: Variant = f.get("materialized")
				for hid: int in f.hexes_near(at, 6):
					var dd: float = OrbitUp.ground_dist(at, f.hex_center(hid))
					if mz is PackedByteArray and (mz as PackedByteArray)[hid] == 0:
						if dd < lay_d and _bank_allows(hid) and not f.is_clean(hid) and f.hex_hub[hid] == 0 and not f.is_water(hid) and not f.locked.has(hid):
							lay_d = dd
							lay = hid
						continue
					if dd >= bd:  # [perf] only a nearer hex can win: test it (Pace.hex_clearable walks its pieces) only then
						continue
					if not _hex_ok(hid):
						# A block still streaming is not evidence for buying a tool.
						if check_depot and not _depot_blocked and _hex_ok(hid, Pace.SIZE_LARGE) and not Pace.hex_clearable(f, hid, Pace.SIZE_MEDIUM):
							_depot_blocked = true
						if h < 0 and _heavy_near < HEAVY_BLOCKS and _hex_ok(hid, Pace.SIZE_LARGE):
							_heavy_near += 1
						continue
					bd = dd
					h = hid
				_none_near = h < 0 and lay < 0 and not _survey and not _funding  # a cleared yard is not a Lift problem
				if h < 0 and lay >= 0 and f.has_method("materialize_step"):
					f.call("materialize_step", lay, 2500)  # lay it a little each refresh: then it can be judged
	if _river_id == "wend_west" and target_hex < 0 and h >= 0 and f.removed_fraction(h) <= 0.0 \
			and p.carried.is_empty() and situation_target().is_empty():
		_west_scale = _scale_on_return(at, f.hex_size * 6.0)
		h = int(_west_scale.get("hex", h))
	return h


## [v9d] How far the cleaning steps look for a hex Lumi can finish when the near rings are clean.
const HEX_FAR_RINGS: int = 14
## [v9d] A cleaning step's outlined hex also gets the beam once it is this far or off screen.
const HEX_BEAM_M: float = 15.0


var _far_h: int = -1
var _far_t: int = -100000


## [v9d] The nearest dirty hex in reach of the hub that Lumi can finish with his Lift (searched
## every 2 s, out to HEX_FAR_RINGS; a hex whose pieces aren't laid yet is laid a little at a time
## so it can be judged), or -1 when there is none.
func _far_hex(p: Patch, f: HexField) -> int:
	if _far_h >= 0 and _hex_ok(_far_h):
		if Time.get_ticks_msec() - _far_t < 2000:
			return _far_h
	elif Time.get_ticks_msec() - _far_t < 2000:
		return -1
	_far_t = Time.get_ticks_msec()
	_far_h = -1
	var at: Vector3 = p.global_position
	var bd: float = INF
	var lay: int = -1
	var lay_d: float = INF
	var mz: Variant = f.get("materialized")
	for hid: int in f.hexes_near(at, HEX_FAR_RINGS):
		if f.is_clean(hid) or f.hex_hub[hid] != 0 or f.is_water(hid) or f.locked.has(hid) or not _bank_allows(hid):
			continue
		var dd: float = OrbitUp.ground_dist(at, f.hex_center(hid))
		if mz is PackedByteArray and (mz as PackedByteArray)[hid] == 0:
			if dd < lay_d:
				lay_d = dd
				lay = hid
			continue
		if dd < bd and _hex_ok(hid):
			bd = dd
			_far_h = hid
	if lay >= 0 and lay_d < bd and f.has_method("materialize_step"):
		f.call("materialize_step", lay, 2500)  # nearer but not laid: judge it soon
	return _far_h


func _beam_cell_active(f: HexField, h: int) -> bool:
	return h >= 0 and h < f.hex_count() and not f.is_clean(h) and not f.locked.has(h)


## [v9d] The outlined hex's centre when it needs the beam too (far, or not on screen), else null.
func hex_beam() -> Variant:
	var p: Patch = world.get("patch") as Patch if world else null
	var f: HexField = world.get("field") as HexField if world else null
	if p == null or f == null:
		return null
	if not _beam_cell_active(f, target_hex):  # nothing near to outline: beam to the nearest hex Lumi can finish
		var fh: int = _far_hex(p, f)
		return f.hex_center(fh) if fh >= 0 else null
	var c: Vector3 = f.hex_center(target_hex)
	if OrbitUp.ground_dist(p.global_position, c) > HEX_BEAM_M:
		return c
	var cam: Camera3D = p.get_viewport().get_camera_3d() if p.is_inside_tree() else null
	if cam and (cam.is_position_behind(c) or not p.get_viewport().get_visible_rect().has_point(cam.unproject_position(c))):
		return c
	return null


var _trash_h: int = -1
var _trash_t: int = -100000


## [clarity] A cleaning step with no beam: hex_beam() is null when no hex in reach can be FINISHED
## with Lumi's Lift (heavy junk in every one), yet their small pieces are what he should go and
## pick up. When no piece he can lift lies within EMPTY_R (the card says "Nothing to pick up here.
## Walk to more trash."), the beam stands on the nearest hex that holds one. Null while trash is
## in reach or when no eligible block remains nearby or in the active repair area.
func trash_beam() -> Variant:
	var p: Patch = _patch()
	var f: HexField = world.get("field") as HexField if world else null
	if p == null or f == null:
		return null
	var survey := _survey if not _funding else null
	if _all_heavy():  # loose scrap here is no way on: the town's light blocks are
		var light := _light_near(f, p.global_position)
		if light >= 0:
			return f.hex_center(light)
	if ((not survey and _yard_cells.is_empty()) or _beam_cell_active(f, target_hex)) and Pace.liftable_near(f, p.global_position, EMPTY_R):
		_trash_h = -1
		_trash_t = -100000
		return null
	var now: int = Time.get_ticks_msec()
	if now - _trash_t < 2000:
		if _trash_h < 0:
			return null
		# A bot can finish the indicated block between scans.
		if _beam_cell_active(f, _trash_h):
			return f.hex_center(_trash_h)
	_trash_t = now
	_trash_h = nearest_trash_hex(f, p.global_position, HEX_FAR_RINGS, survey, _yard_cells)
	if _trash_h < 0 and not _yard_cells.is_empty():
		# The repair area extends beyond the nearby search. Guide to the
		# remaining work without streaming distant pieces just for a beam.
		_trash_h = _trash_in(f, p.global_position, _yard_cells.keys(), survey, _yard_cells, false)
	elif _trash_h < 0 and not survey and str(current().get("id", "")).begins_with("tower"):  # it only waits for money
		_trash_h = _next_dirt(f, p.global_position)
	return f.hex_center(_trash_h) if _trash_h >= 0 else null


## Clean ground as far as the search above looks: a step that only needs money ("Boost the signal
## tower") had no arrow at all there. The nearest dirty block beyond, looked for in growing circles.
## -1 while something dirty lies inside the first one (too heavy for his Lift: the card says so).
const FAR_DIRT_RINGS: Array[int] = [HEX_FAR_RINGS, 28, 56, 112]
var _dirt_h: int = -1
var _dirt_t: int = -100000


func _next_dirt(f: HexField, at: Vector3) -> int:
	var now := Time.get_ticks_msec()
	if now - _dirt_t < 10000 and (_dirt_h < 0 or _beam_cell_active(f, _dirt_h)):
		return _dirt_h  # a wide look costs some milliseconds
	_dirt_t = now
	_dirt_h = -1
	for rings: int in FAR_DIRT_RINGS:
		var dirty: Array = f.hexes_near(at, rings).filter(func(h: int) -> bool:
			return not f.is_clean(h) and f.hex_hub[h] == 0 and not f.is_water(h) and not f.locked.has(h) and _bank_allows(h))
		if dirty.is_empty():
			continue
		if rings > HEX_FAR_RINGS:
			_dirt_h = _trash_in(f, at, dirty, null, {}, false)
		break
	return _dirt_h


func _all_heavy() -> bool:
	return target_hex < 0 and _heavy_near >= HEAVY_BLOCKS and not _survey and not _funding


## The nearest dirty block that is laid without anything heavy (the start's and every pad's), if it is in
## the same town. Known from its cell alone, so it can be named before its pieces are there.
const LIGHT_REACH_M := 500.0
var _light_h: int = -1
var _light_t: int = -100000


## _light_hex, looked up twice a second: the beam asks every frame.
func _light_near(f: HexField, at: Vector3) -> int:
	var now := Time.get_ticks_msec()
	if now - _light_t >= 500 or (_light_h >= 0 and f.is_clean(_light_h)):
		_light_t = now
		_light_h = _light_hex(f, at)
	return _light_h


func _light_hex(f: HexField, at: Vector3) -> int:
	var best := -1
	var near := LIGHT_REACH_M
	for list: String in ["small_only", "lift1_only"]:
		var cells: Variant = f.get(list)
		if not cells is Dictionary or (list == "lift1_only" and Pace.lift_class() < Pace.SIZE_MEDIUM):
			continue
		for h: int in cells:
			if f.is_clean(h) or f.hex_hub[h] != 0 or f.is_water(h) or f.locked.has(h) or not _bank_allows(h):
				continue
			var d := OrbitUp.ground_dist(at, f.hex_center(h))
			if d < near:
				near = d
				best = h
	return best


## The nearest dirty land hex within `rings` of `at` that holds a piece Lumi can lift now (-1: none).
static func nearest_trash_hex(f: HexField, at: Vector3, rings: int, survey: SiteManager = null, yard_cells: Dictionary = {}) -> int:
	return _trash_in(f, at, f.hexes_near(at, rings), survey, yard_cells, true)


static func _trash_in(f: HexField, at: Vector3, candidates: Array, survey: SiteManager, yard_cells: Dictionary, stream: bool) -> int:
	var best: int = -1
	var bd: float = INF
	var lay: int = -1  # the nearest dirty hex whose pieces aren't laid yet (far ground on the globe)
	var lay_d: float = INF
	var mz: Variant = f.get("materialized")
	var all_regions := survey.all_regions_count() if survey else false
	for hid: int in candidates:
		if not yard_cells.is_empty() and not yard_cells.has(hid):
			continue
		if survey and not survey.counts_for_pct(hid, all_regions):
			continue
		if hid < 0 or hid >= f.hex_pieces.size() or f.is_clean(hid) or f.hex_hub[hid] != 0 or f.is_water(hid) or f.locked.has(hid):
			continue
		var dd: float = OrbitUp.ground_dist(at, f.hex_center(hid))
		if mz is PackedByteArray and hid < (mz as PackedByteArray).size() and (mz as PackedByteArray)[hid] == 0:
			if dd < lay_d:
				lay_d = dd
				lay = hid
			continue
		if dd >= bd:
			continue
		for pid: int in f.hex_pieces[hid]:
			if f.piece_alive[pid] == 1 and Pace.can_lift(f, pid):
				bd = dd
				best = hid
				break
	if stream and lay >= 0 and lay_d < bd and f.has_method("materialize_step"):
		f.call("materialize_step", lay, 2500)  # nearer but not laid: judged on a later look
	return best if best >= 0 else lay  # dirty ground not laid yet is still a place with trash


func _set_hex(h: int) -> void:
	target_hex = h
	GameState.flags["outlined_hex"] = h
	if not _west_scale.is_empty() and h != _west_scale.hex:
		_west_scale = {}
	if h >= 0:
		_none_near = false
		_heavy_near = 0
	if outline:
		outline.set_hex(-1 if _checklist_active() else h)


# --- Focus outline and waypoint ------------------------------------------------------------------

## The checklist already directs Lumi to a bench, a piece or the bin.
## Leave the underlying story target alone for progress and Continue.
func _checklist_active() -> bool:
	var tut := world.get("tutorial") as Tutorial if world else null
	return tut != null and not tut.done()


## The hex Lumi is standing in gets a soft laser border while it still has junk (not the
## objective's hex: that one has its own, brighter one).
func _update_focus() -> void:
	var p: Patch = world.get("patch") as Patch
	var f: HexField = world.get("field") as HexField
	if p == null or f == null or focus_outline == null:
		return
	var h: int = p.focus_hex()
	var ok: bool = h >= 0 and h < f.hex_count() and f.hex_hub[h] == 0 and not f.is_clean(h) and not f.is_water(h)
	focus_outline.set_hex(h if ok and h != target_hex and not _checklist_active() else -1)


## [v1guide] Every step guides the player (owner 2026-11-08): where the beam and trail point, and
## which workbench row opens. {"to": "bench" | "depot" | "hex" | "place" | "", "pos": Vector3 or
## null, "row": [tab, row id] or []}. "hex" = the nearest dirty hex (outlined too).
const BENCH_STATS: Array[String] = ["upgrades_bought", "robots_built", "research_done", "builder_full_custom", "builder_parts_fitted",
	"decor_placed", "decor_kinds", "decor_charm_best", "greenhouses_built", "water_tanks", "heaters_placed", "drive_tier", "robots_retired", "radio_plays"]
## [v9d] Goal stats done at a yard build: the beam stands on it (they pointed at the bench before).
## [O075] A robot retires from the Locker's builder (its Retire button), once the nursery stands
## (Nursery.retire_block_reason): the nursery itself has no E, and the beam on it led nowhere.
const YARD_STATS: Dictionary = {"radio_plays": "radio", "robots_retired": "locker", "builder_parts_fitted": "locker", "builder_full_custom": "locker"}
const DEPOT_STATS: Array[String] = ["cubes_cashed", "junk_dumps"]
const HEX_STATS: Array[String] = ["hexes_cleaned", "junk_scooped", "cubes_made", "perfect_cubes", "hexes_restored", "hexes_thawed",
	"plants_planted", "plants_bloomed", "garden_stipend", "eggs_found", "cats_petted"]
## [clarity] Goal stats with no place to walk to (a cat, a perfect bale, clean air, curiosities,
## decorations set down in Garden Mode): no beam and no hex outline. They outlined a dirty hex or
## pointed at the bench, which said "clean this" / "buy here" for a goal that is neither; the
## card's why line says how.
## [beam] "Robots press N bales": the robots do it wherever they work; the beam stood on the scale.
const NO_PLACE_STATS: Array[String] = ["robot_bales", "cats_petted", "perfect_cubes", "air_filtered", "eggs_found", "decor_placed", "decor_kinds",
	"decor_charm_best", "heirloom_levels", "ark_bridge_opened", "worlds_seeded"]  # [o071] menu actions (Pause > Ark Bridge): a dirty hex can't advance them


## Mixed blocks across the Wend contain fridges. Offer Lift II while Lumi
## is still by the Workshop and can cover every missing level.
## After that, suggest more capacity for the dense blocks across the bridge.
func _river_tool() -> String:
	if not world.has_method("near_bench") or not world.call("near_bench"):
		return ""
	var lift_left := Pace.SIZE_LARGE - GameState.level_of(Pace.UP_LIFT)
	if lift_left > 0 and Pace.lift_class() < Pace.SIZE_LARGE:
		return Pace.UP_LIFT if Economy.is_unlocked(Pace.UP_LIFT) and Economy.max_affordable(Pace.UP_LIFT) >= lift_left else ""
	# Once heavy items are covered, a larger scoop makes a difference in
	# the dense blocks across the bridge. Keep the exact repair cost safe.
	var left := 2 - GameState.level_of(Pace.UP_SCOOP_SIZE)
	if left > 0 and Economy.is_unlocked(Pace.UP_SCOOP_SIZE) and Economy.max_affordable(Pace.UP_SCOOP_SIZE) >= left:
		var cubes := Economy.cost_for_n(Pace.UP_SCOOP_SIZE, left).to_float()
		if LaunchJobs.spare(Bellford.inst.cost(), {"cubes": cubes}):
			return Pace.UP_SCOOP_SIZE
	return ""


## The first pit is heavy enough that only the crew can finish many blocks.
## Offer the bench only while the full upgrade is affordable and useful.
func _depot_lift(def: Dictionary) -> bool:
	if not _depot_blocked or target_hex >= 0 or def.get("id") != "ochre_depot" or Pace.lift_class() >= Pace.SIZE_LARGE:
		return false
	var left := Pace.SIZE_LARGE - GameState.level_of(Pace.UP_LIFT)
	return left > 0 and Camp.bench_ok() and Economy.is_unlocked(Pace.UP_LIFT) and Economy.max_affordable(Pace.UP_LIFT) >= left


func depot_tip() -> String:
	var crew := world.get("fleet") as SphereFleet if world else null
	if crew and crew.crew_size("clean") > 0:
		return tr("Let your crew lift heavy trash or buy Lift Strength II at the workbench.")
	return tr("Too heavy. Buy Lift Strength at the workbench.")


func step_target(def: Dictionary) -> Dictionary:
	if def.has("_await_yard"):
		return {"to": "", "row": []}
	if def.has("_bay_plot"):
		var local_yard := FarYard.of(world)
		if not GameState.can_afford_all(def._yard_price):
			var scale := local_yard.depot(def._bay_plot) if local_yard else null
			if scale and not parts_only_short(def._yard_price):
				return {"to": "place", "row": [], "pos": scale.global_position}
			return _resolve({"to": "hex", "row": []})
		return {"to": "place", "row": [], "pos": local_yard.spot_point(def._bay_plot, "bot_bay") if local_yard else null}
	if def.has("_bay_order") and not def.has("_assembly"):
		var bay := BotBay.of(world, str(def._bay_site))
		return {"to": "place", "row": ["bots", "build_" + str(def._bay_order)],
			"pos": bay.stand_point() if bay else null}
	if def.has("_assembly"):
		return {"to": "", "row": []}
	if _depot_lift(def):
		return _resolve({"to": "bench", "row": ["patch", Pace.UP_LIFT]})
	if def.get("type", "") == "river" and Bellford.active() and world != null:
		var pilot := world.get("patch") as Patch
		if pilot:
			var crew_job: Dictionary = def.get("_launch_work", {})
			if crew_job.get("cue") == "release" and not Bellford.on_east(pilot.global_position):
				var bay := BotBay.of(world, "0")
				return {"to": "place", "row": ["bots", crew_job.bay], "pos": bay.stand_point() if bay else null}
			var crossing := Bellford.inst.crossing_target(def, pilot.global_position)
			if crew_job.has("bay"):  # across the river the card tells of the robot, the beam stays on the block
				crossing["row"] = ["bots", crew_job.bay]
				return crossing
			if crew_job.has("bench"):
				crossing["row"] = ["patch", crew_job.bench]
				return crossing
			if def.get("id") == "wend_approach" and crossing.get("to") == "hex":
				var tool := _river_tool()
				if not tool.is_empty():
					crossing["row"] = ["patch", tool]
			elif def.get("id") == "wend_west" and crossing.get("to") == "hex" and not _west_scale.is_empty() \
					and target_hex == _west_scale.hex and Hub.can_pay(_west_scale.price):
				crossing["scale_cost"] = _west_scale.price
			return crossing
	var out: Dictionary = {"to": "", "row": []}
	if def.is_empty():
		return out
	if def.has("_parcel") and is_instance_valid(WorldParcels.here):
		var spot: Variant = WorldParcels.here.target()
		if spot is Vector3:
			return {"to": "place", "pos": spot, "row": []}
	if def.has("_survey_point"):
		return {"to": "place", "pos": _survey_route.leg(world, def["_survey_point"]), "row": []}
	if def.has("_home_route"):
		if def.get("type") == "planet_pct":
			return {"to": "hex", "row": []}
		var director := HomewardDirector.of(world)
		if def["id"] in ["home_last_seed", "home_launch"] and director and is_instance_valid(director._bed):
			return {"to": "place", "pos": director._bed.global_position, "row": []}
		var sites := OrbitSites.of(world)
		if sites and sites.rocket_spot and sites.rocket_spot.visible:
			return {"to": "place", "pos": sites.rocket_spot.global_position, "row": []}
		# Continue can load the pilot before the town holding the rocket.
		if sites and sites.purpose:
			var pad: Variant = sites.purpose.goal_target("rocket")
			if pad is Vector3:
				return {"to": "place", "pos": pad, "row": []}
		return out
	if def.has("_museum"):
		return _resolve({"to": "bench", "row": ["build", "museum"]})
	if def.has("_ending"):  # [end] home: the rocket from a far base, else the home base's tower
		var ar: Variant = away_rocket()
		return {"to": "place", "pos": ar if ar is Vector3 else HomewardDirector.ending_spot(world), "row": []}
	var p: Patch = world.get("patch") as Patch if world else null
	var key: String = str(def.get("key", ""))
	var typ: String = str(def.get("type", "stat"))
	if def.has("trail"):  # the planet's own node knows where (Ochre's lamp roads)
		return PlanetSteps.trail_target(world, def)
	if def.get("_supply_upgrade", false):
		return _resolve(_earn_first(def, {"to": "bench", "row": ["patch", "rocket_tier"]}))
	# An optional stop preselects one affordable row. Keep the ground
	# marker on cleanup and let the rocket take over as soon as it's paid for.
	if def.has("_launch_work"):
		var job: Dictionary = def["_launch_work"]
		if job.get("cue") == "release":
			var ready_bay := BotBay.of(world, job.site)
			return {"to": "place", "row": ["bots", job.bay], "pos": ready_bay.stand_point() if ready_bay else null}
		out["to"] = "hex"
		if job.has("bay"):
			out["row"] = ["bots", job["bay"]]
		elif job.has("bench"):
			out["row"] = ["patch", job["bench"]]
		elif job.has("research"):
			out["row"] = ["research", job["research"]]
		elif job.get("requests", false):
			out["row"] = ["contracts", "claim"]
			if def.get("id") == "home_drive_5":
				out["to"] = "bench"  # an earned reward can cover the remaining bill
		return _resolve(out)
	if def.has("_depot_row"):  # "Before you go: build the Depot": the beam goes where the words send him
		return _resolve({"to": "bench", "row": ["patch", "hub_level"]})
	var arc: Variant = _arc_beam(def, key)  # [v7play] station and drive steps: the rocket or the landmark
	if arc is Vector3:
		return _resolve({"to": "place", "pos": arc, "row": []})
	if arc is String:  # saving up for it: out to the junk
		return _resolve({"to": str(arc), "row": []})
	if not def.has("_goal") and not def.has("_planet"):  # Verdance has individual step targets
		match str(def.get("id", "")):
			"dump3":  # a full-ish chest: to the bin; else out to the junk
				out["to"] = "bin" if p and p.compartment.fill >= p.capacity() * 0.5 else "hex"
			"compartment", "scoop_size", "baler":  # to the bench once affordable; else earn
				var aff: bool = GameState.can_afford("cubes", Economy.upgrade_cost(key))
				out = {"to": "bench" if aff else "hex", "row": ["patch", key]}
			"power":
				out["to"] = "depot" if p and not p.carried.is_empty() else "hex"
			"tower", "tower2":
				out["row"] = ["patch", "signal_tower"] if SignalTower.tier() == 0 else ["patch", "hb_signal_tower"]
				var aff2: bool = GameState.can_afford_all(SignalTower.next_cost())
				out["to"] = "bench" if aff2 else ("depot" if p and not p.carried.is_empty() else "hex")
			"glim":  # [v4calm] item 43: the Repair Glim build once it's affordable; else earn
				var aff3: bool = GameState.can_afford_all(YardBuilds.def("glim").get("cost", {}))
				out = {"to": "bench" if aff3 else ("depot" if p and not p.carried.is_empty() else "hex"), "row": ["patch", "glim"]}
			"hex", "hex2", "hex3", "hex10", "hex20":  # [v3clear] hex2, hex10, hex20 [v8bot] no "zone" step
				out["to"] = "hex"
			"bench2":  # [v10pace] the Bot Bay is a build of its own
				out = {"to": "bench" if BenchTiers.block_reason(world) == "" and GameState.can_afford_all(BenchTiers.next_cost()) else "hex", "row": ["patch", "bot_bay"]}
			"robot", "robot2":
				out = {"to": "bench", "row": ["bots", "build_" + str(def._partner) if def.has("_partner") else ""]}
			"map":  # [v10pace] item 109: a key press, nothing to walk to
				out["to"] = ""
			"shuttle":  # [v10pace] to the bench once it can be paid; else earn
				out = {"to": "bench" if GameState.can_afford_all(YardBuilds.def("shuttle").get("cost", {})) else "hex", "row": ["patch", "shuttle"]}
				var pad_at: Variant = far_pad_point(def)  # [journey] built on a far base's pad: its marked spot
				if pad_at is Vector3:
					out = {"to": "place", "pos": pad_at, "row": []} if GameState.can_afford_all(YardBuilds.def("shuttle").get("cost", {})) else {"to": "hex", "row": []}
			"haul":  # [v4bots] waits for the Haul Bug plans (Research.check_story): clean meanwhile
				out = {"to": "bench", "row": ["bots", "build_haulbug"]} if Research.robot_unlocked("haulbug") else {"to": "hex", "row": []}
			"research1":  # [v3clear]
				if def.has("_research_active"):
					out = {"to": "hex", "row": []}
				elif bench_short(def):  # [v9b] the Research Desk first (the tab isn't there yet): its row; earn while short
					out = {"to": "bench" if GameState.can_afford_all(BenchTiers.next_cost()) else "hex", "row": ["patch", "bench_tier"]}
				else:
					out = {"to": "bench", "row": ["research", ""]}
			"base2", "base3":
				out = {"to": "bench", "row": ["patch", "hub_level"]}
			"rocket_tier_2", "rocket_tier_3":  # [v9c] the bench opens on the rocket's row (it opened on nothing)
				out = {"to": "bench", "row": ["patch", "rocket_tier"]}
			"seed":
				if GameState.flags.get("seed_signal", false) and not GameState.flags.get("seeds_unlocked", false):
					out = {"to": "place", "pos": (world.first_seed as FirstSeed).tin_point() if world.get("first_seed") != null else FirstSeed.GREENHOUSE_POS, "row": []}  # [orbB] [v4grow] on the tin
				elif GameState.flags.get("seeds_unlocked", false) and int(GameState.stats.get("plants_planted", 0)) == 0 and world.get("first_seed") != null:
					out = {"to": "place", "pos": (world.first_seed as FirstSeed).bed_point(), "row": []}  # [v8seed] the beacon on the greenhouse beds
				elif GameState.flags.get("seeds_unlocked", false):
					out["to"] = ""  # [v4grow] planting goes on clean ground: no dirty-hex outline, no beam
				else:
					out["to"] = "hex"
			_:
				out["to"] = "bench"
		return _resolve(_earn_first(def, out))
	match typ:
		"upgrade":
			out = {"to": "bench", "row": ["patch", key]}
		"tower":  # another planet's own first mast: the workbench, as on Verdance ("bench" with a short purse goes out to earn)
			out = {"to": "bench", "row": ["patch", "signal_tower" if SignalTower.tier() == 0 else "hb_signal_tower"]}
		"robot":
			# The step that asks for the planet's own robot (Tidewell's Dredger, Rime's Frost Plow).
			var own: String = key if PlanetRobots.planet_of(key) == PlanetSteps.planet() else ""
			if own != "" and bench_short(def):
				# A new planet has no tower yet: the Bay's first blocker is bought at the bench too.
				var no_tower := SignalTower.tier() < 1
				out = {"to": "bench" if no_tower or BenchTiers.block_reason(world).is_empty() else "hex", "row": ["patch", "signal_tower" if no_tower else "bot_bay"]}
			else:
				out = {"to": "bench", "row": ["bots", "build_" + own if own != "" else ""]}
		"tier":
			var offer: Dictionary = def.get("_tier_offer", {})
			out = {"to": "hex" if offer.get("saving", false) else "bench", "row": offer.get("row", ["bots", ""])}
		"research":
			out = {"to": "bench", "row": ["research", key]}
		"bench":  # a later planet's own bench tier, and a machine its card names (Rime's telescope)
			out = {"to": "bench", "row": ["patch", "bench_tier"]}
		"build":
			out = {"to": "bench", "row": ["patch", key]}
		"hub_level", "bases_l5", "frontier_base":
			out = {"to": "bench", "row": ["patch", "hub_level"]}
			if str(def.get("hub", "")) == "second":
				out = _second_base_target(int(def.get("target", 3)))
		"districts":  # [v5play] "Launch the rocket onward": the beam stands on the rocket (base level 5 builds it)
			var so: Variant = world.get("orbit")
			var spot: Variant = (so as SliceOrbit).sites.rocket_spot if so is SliceOrbit and (so as SliceOrbit).sites != null else null
			if spot is Node3D and (spot as Node3D).visible:
				out = {"to": "place", "pos": (spot as Node3D).global_position, "row": []}
			else:
				out = {"to": "bench", "row": ["patch", "hub_level"]}
		"earned":
			out["to"] = "depot" if p and not p.carried.is_empty() else "hex"
		"hex_level":  # [v9d] growing needs CLEAN ground: the beam on a clean hex still below the level (the dirty-hex outline said "clean")
			out = _grow_target(int(def.get("key", 2)))
		"zone", "frontier_growing", "planet_pct":  # [missions] the planet %: out to the nearest dirty hex
			out["to"] = "hex"
		"flag":
			if key == "seeds_unlocked" and world.get("first_seed") != null:
				out = {"to": "place", "pos": (world.first_seed as FirstSeed).greenhouse_point(), "row": []}
			elif key == "seen_deer":  # [clarity] a deer is met, not walked to
				out["to"] = ""
			elif def.get("at", "") == "tower":  # done with E at the home base's signal tower (Tidewell's last step)
				out = _tower_target()
			else:
				out["to"] = "hex"
		"stat":
			if key == "rocket_tier":  # [v9c] "Upgrade the rocket to Mk III": to the bench, on the rocket's row (no beam before)
				out = {"to": "bench", "row": ["patch", "rocket_tier"]}
			elif key == "air_filtered" and int(GameState.world.get("hub_scrubbers", 0)) == 0 and HubBuilds.listed(world, "air_scrubber"):
				out = {"to": "bench", "row": ["build", "air_scrubber"]}  # nothing filters the air until one stands
			elif key in NO_PLACE_STATS:  # [clarity]
				out["to"] = ""
			elif key == "junk_dumps":  # [v2guide] the chest goes into the bin's body, not onto the scale
				out["to"] = "bin" if p and not p.compartment.is_empty() else "hex"
			elif key in GROW_STATS:  # [v9d]
				out = _grow_target(HexLevels.MAX_LEVEL)
			elif key in YARD_STATS and (key != "robots_retired" or YardBuilds.built("nursery")) and _yard_point(str(YARD_STATS[key])) is Vector3:  # [v9d] the radio, nursery and locker stand in the yard, not at the bench
				out = {"to": "place", "pos": _yard_point(str(YARD_STATS[key])), "row": []}
			elif key == "bales_recycled":  # [beam] at the Recycler's feed plate (it stood on the scale), else build one
				var stn: Stations = Stations.of(world)
				if stn and stn.recycler and stn.recycler.is_inside_tree():
					out = {"to": "place", "pos": stn.recycler.to_global(Recycler.PAD_LOCAL), "row": []}
				else:
					# Its plans come from research, and only then is it on the Build list.
					out = {"to": "bench", "row": ["patch", "recycler"] if Research.has("recycler") else ["research", "recycler"]}
			elif key in ["research_done", "contracts_done"] and bench_short(def) and PlanetSteps.planet() != "verdance":  # the desk or the board first
				out = {"to": "bench", "row": ["patch", "bench_tier"]}
			elif key == "contracts_done" and PlanetSteps.planet() != "verdance":  # filled by cleaning, claimed on the board
				out = {"to": "bench" if _request_ready() else "hex", "row": ["contracts", "claim"]}
			elif key in DEPOT_STATS:
				out["to"] = "depot" if key != "cubes_cashed" or (p and not p.carried.is_empty()) else "hex"
			elif key in BENCH_STATS:
				out = {"to": "bench", "row": ["research", ""] if key == "research_done" else (["bots", ""] if key == "robots_built" else [])}
			elif key == "shards_found":
				var pad: Variant = _shard_rocket()
				if pad is Vector3:
					return {"to": "place", "pos": pad, "row": [], "fly_home": true}
				var sh: Variant = world.get("shards")
				var wp: Variant = (sh as ShardSystem).waypoint(p.global_position).get("pos", null) if sh is ShardSystem and p else null
				out = {"to": "place" if wp is Vector3 else "hex", "pos": wp, "row": []}
			elif key in ["treasures_found", "cds_found"] and PlanetSteps.finds_here(key) >= 0:  # [tw-finds]
				var find: Variant = PlanetSteps.find_spot(world, key)
				if find == null:
					find = _find_rocket(key)
				out = {"to": "place", "pos": find, "row": []} if find is Vector3 else {"to": "", "pos": null, "row": []}
			# [v2guide] #37: no beam on parts (they turn up in the junk)
			else:
				out["to"] = "hex"
		_:
			out["to"] = "hex"
	return _resolve(_earn_first(def, out))


## A finished request waits on the board.
static func _request_ready() -> bool:
	return Contracts.slots().any(func(slot: Variant) -> bool:
		return slot is Dictionary and str((slot as Dictionary).get("state", "")) == "done")


## [beam] A step paid at the bench (or the Bot Bay) whose price can't be paid yet: the beam goes out
## to the junk to earn it, the bench row stays the step's (the card's chips say what is missing).
## "Rebuild the base to level 2", the rocket's Mk II and the goals' upgrades, base levels and robots
## pointed at the bench while it could only say no; the early steps already did this one by one.
func _earn_first(def: Dictionary, out: Dictionary) -> Dictionary:
	if def.get("_bay_action") == "sell":
		out["to"] = "depot"
		return out
	if str(out.get("to", "")) != "bench" or def.is_empty() or str(def.get("id", "")) != str(current().get("id", "")):
		return out
	var pr: Dictionary = _step_price()
	if not pr.is_empty() and not GameState.can_afford_all(pr):
		out["to"] = "hex"
	return out


## [beam] "Fix up the new base to level N": a far base grows by cleaning its own ground
## (HubPurpose._update_levels), not at the home bench, where the beam stood. At a woken far base
## still below N: its hexes; anywhere else: the rocket there.
func _second_base_target(level: int) -> Dictionary:
	var os_: OrbitSites = OrbitSites.of(world) if world else null
	if os_ == null or os_.purpose == null:
		return {"to": "hex", "row": []}
	var site: int = os_.purpose.site
	if site > 0 and HubPlan.woken(site) and site < os_.sm.levels.size() and os_.sm.levels[site] < level:
		return {"to": "hex", "row": []}
	var r: Variant = away_rocket() if away_rocket() is Vector3 else os_.purpose.goal_target("rocket")
	return {"to": "place", "pos": r, "row": []} if r is Vector3 else {"to": "hex", "row": []}


## [v9d] Planting goals: the nearest clean land hex whose level is still under `below` (a place
## for the beam), else "hex" (nothing clean yet: clean one first).
const GROW_STATS: Array[String] = ["plants_planted", "plants_bloomed", "garden_stipend", "hexes_restored"]
func _grow_target(below: int) -> Dictionary:
	var hl: HexLevels = world.get("hex_levels") as HexLevels if world else null
	var p: Patch = world.get("patch") as Patch if world else null
	var f: HexField = world.get("field") as HexField if world else null
	if hl == null or p == null or f == null:
		return {"to": "hex", "row": []}
	var best: int = -1
	var bd: float = INF
	for h: Variant in hl.levels:
		var hid: int = int(h)
		var lv: int = int(hl.levels[h])
		if lv < 1 or lv >= below or hid < 0 or hid >= f.hex_count() or f.is_water(hid):
			continue
		var d: float = f.hex_center(hid).distance_squared_to(p.global_position)
		if d < bd:
			bd = d
			best = hid
	if best < 0:
		return {"to": "hex", "row": []}
	return {"to": "place", "pos": f.hex_center(best), "row": []}


## [v9d] A yard anchor's spot on the globe (SliceOrbit.yard_point), or null off the globe / not built.
func _yard_point(anchor: String) -> Variant:
	var so: Variant = world.get("orbit") if world else null
	if not (so is SliceOrbit) or not YardBuilds.built(anchor):
		return null
	var at: Vector3 = (so as SliceOrbit).yard_point(anchor)
	if at == Vector3.ZERO:
		return null
	# [O075] The build's own E spot when one is in reach of its anchor: the anchor stands inside the
	# build's collider, and the beam moved off it to open ground 2.4 m from the Locker's E spot (reach
	# 2.2): standing at the beam, E offered nothing.
	var ia: Interactables = world.get("interactables") as Interactables
	var e: Dictionary = ia.nearest(at) if ia else {}
	return (e["node"] as Node3D).global_position if not e.is_empty() else at


func _resolve(t: Dictionary) -> Dictionary:
	var row: Array = t.get("row", [])
	if str(t.get("to", "")) == "bench" and not row.is_empty() and str(row[0]) in UpgradesScreen.SOLO_TABS:
		var bay: Variant = bay_point()  # [v10pace] robots are built at the Bot Bay, not at the bench
		if bay is Vector3:
			t["to"] = "place"
			t["pos"] = bay
			return t
	match str(t.get("to", "")):
		"bench":
			t["pos"] = _bench_pos()
			var fb: Variant = field_bench()  # [v6pace] at a woken far base: its field bench by the pad
			if fb is Vector3:
				t["pos"] = fb
			elif _field_bench_pending():
				t["to"] = ""
				t["pos"] = null
			elif _near_yard() > 0:
				t["pos"] = _way_back()
			elif away_rocket() is Vector3:  # at a far base with no bench: the rocket home
				t["pos"] = away_rocket()
				t["fly_home"] = true
		"depot":
			t["pos"] = _depot_pos()
		"bin":  # [v2guide]
			t["pos"] = bin_point(world)
		"hex":  # [v2guide] #37: cleaning a hex needs no beam (the hex outline shows it)
			t["pos"] = null
	return t



## [v10pace] The Bot Bay nearest to Lumi that stands (its E spot), else null.
func bay_point() -> Variant:
	if world == null or not world.is_inside_tree():
		return null
	var p: Patch = world.get("patch") as Patch
	var best: Variant = null
	var bd: float = INF
	for n: Node in world.get_tree().get_nodes_in_group("bot_bay"):
		var b: BotBay = n as BotBay
		if b == null or not b.visible:
			continue
		var at: Vector3 = b.stand_point()
		var d: float = at.distance_to(p.global_position) if p else 0.0
		if d < bd:
			bd = d
			best = at
	return best


## The workbench row the current step asks for ([] when none).
func bench_row() -> Array:
	return step_target(current()).get("row", [])


## Juno follows the same destination as the objective card, including a
## temporary stop to unload. A nearby outlined hex needs no distant beacon
## but is still a useful place for the little bot to point.
func guide_target() -> Variant:
	var asked := way_shown()  # before Juno is up, and during the restart checklist, only on request
	if guide_off() or _hold > 0.0 or not (asked or (revealed and Glim.is_found())):
		return null
	if world.has_method("any_modal_open") and world.call("any_modal_open"):
		return null
	var tut := world.get("tutorial") as Tutorial
	if tut and not tut.done():
		return waypoint_target() if asked else null
	var def := current()
	# Progress can reach the target before the card's next refresh.
	if def.is_empty() or (not def.has("_ending") and value_of(def) >= target_of(def)):
		return null
	var dest: Variant = waypoint_target()
	if dest is Vector3:
		return dest
	var more := asked or Settings.guide_level == Access.Guide.STRONG
	if _local_count_work(def) and not more:
		return null
	if target_hex >= 0 and step_target(def).get("to") == "hex" and world.get("field") is HexField and _hex_ok(target_hex):
		var spot: Variant = _local_sweep.point(world, target_hex)
		if spot is Vector3 or not more:
			return spot
	return marker_target() if more else null


## "Show me the way" (Juno's bar, GlimDirector.ask_way): for this long the trail is longer, the badge
## stays beside the compass, and there is always somewhere to point.
const WAY_S: float = 20.0
var way_left_s: float = 0.0


func way_shown() -> bool:
	return way_left_s > 0.0


func show_way() -> void:
	show_now()
	way_left_s = WAY_S
	_t = 0.0  # the marker takes its place on the next frame
	if waypoint:
		waypoint.pulse()


## Where the marker stands. waypoint_target(), and where that has no place: with a strong guide the
## cleaning on the spot too, and after "Show me the way" also the nearest trash, then home.
func marker_target() -> Variant:
	var at: Variant = waypoint_target()
	var asked := way_shown()
	if at is Vector3 or not (asked or Settings.guide_level == Access.Guide.STRONG):
		return at
	if ShuttleBuild.building or _patch() == null:
		return null
	var tut := world.get("tutorial") as Tutorial
	if tut and not tut.done():
		return null
	var def := current()
	if not def.is_empty() and str(step_target(def).get("to", "")) == "hex":
		var f := world.get("field") as HexField
		if f and _beam_cell_active(f, target_hex):
			return _bank_safe(f.hex_center(target_hex))
		at = hex_beam()
		if at == null:
			at = trash_beam()
		if at == null and f and Pace.liftable_near(f, _patch().global_position, EMPTY_R):
			return null  # the work lies all round Lumi: home would lead away from it
	if at == null and asked:
		at = trash_beam()
		if at == null:
			at = home_pos()
	return _bank_safe(at)


## Any tile counts on aggregate cleanup jobs. Don't redirect a player already
## working beside liftable trash. Named surveys and first lessons keep their cues.
func _local_count_work(def: Dictionary) -> bool:
	if def.get("key") != "hexes_cleaned" or target_of(def) <= 1 or def.has("_survey_cell") or def.has("bank"):
		return false
	var p := _patch()
	var f := world.get("field") as HexField
	return p != null and f != null and Pace.liftable_near(f, p.global_position, EMPTY_R)


## A short gesture within the current outline has no separate turn marker.
func is_local_sweep(point: Variant) -> bool:
	return point is Vector3 and target_hex >= 0 and target_hex == _local_sweep._cell and point == _local_sweep._spot


## The amber marker points to the current step.
## [v2guide] One card, one beacon: while the restart checklist runs, its step is the card's text
## (ui/goals_panel.gd) and the beacon stands on that step's target.
func waypoint_target() -> Variant:
	if ShuttleBuild.building or world == null or world.get("patch") == null:
		return null
	var tut: Tutorial = world.get("tutorial") as Tutorial
	if tut and not tut.done():  # #37: only places (bench, bin), never pieces
		var tt: Dictionary = tut.target()
		return tt.get("pos", null) if str(tt.get("kind", "")) in ["bench", "pad"] else null
	var sit: Array = situation_target()
	if not sit.is_empty():
		# Follow the selected scale, including a working outpost. Hand
		# deliveries from the east bank need the ramp before the scale.
		if situation_to == "depot":
			return _bank_safe(sit[0], true)
		return _bank_safe(sit[0])
	var def := current()
	var stt: Dictionary = step_target(def)
	var pos: Variant = stt.get("pos", null)
	if pos == null and str(stt.get("to", "")) == "hex" and not (is_lost() and needs_home()):
		if def.has("_survey_cell"):
			var h := int(def["_survey_cell"])
			if h < 0:
				return null
			var outlined := _hex_ok(target_hex)
			var goal := (world.get("field") as HexField).hex_center(target_hex if outlined else h)
			var leg := _survey_route.leg(world, goal)
			if not outlined or leg != goal:
				return leg
		if _local_count_work(def):
			return null
		pos = hex_beam()  # [v9d] a cleaning step always points somewhere: the outlined hex, when far or off screen
		if pos == null:
			pos = trash_beam()  # [clarity] nothing to pick up round Lumi and no hex to finish: the nearest place with trash he can take
	if pos == null and is_lost() and needs_home():  # [v3clear] lost on the way home: the beam stands on home (a place, owner #37)
		pos = _way_back()  # [v6pace] from a far base home is a rocket hop
	elif def.get("type", "") == "river":
		return pos  # Bellford.crossing_target already chose the dry leg.
	return _bank_safe(pos)


## Any place across the Wend at home: the ramp (or, with the bridge down, the dry
## way round to its controls), never a straight line over the water. Hand
## deliveries from the east bank also keep the bank's own dry bends.
func _bank_safe(pos: Variant, same_bank := false) -> Variant:
	if not pos is Vector3 or not Bellford.active():
		return pos
	var sites := OrbitSites.of(world)
	if sites and sites.purpose and sites.purpose.hud_site() != 0:
		return pos
	var pilot := world.get("patch") as Patch
	# With the bridge down every leg is checked: past the river's end the
	# half-plane calls both sides "west" with the water still between.
	if not same_bank and Bellford.bridge_fixed() and (pilot == null or Bellford.on_east(pilot.global_position) == Bellford.on_east(pos)):
		return pos
	return Bellford.bank_leg(world, pos)


## [beam] Owner, 8 Dec: the beam points only when there is a mission to walk to. Nothing to walk
## to while the rocket flies or is about to (its list open, the launch), while the finale, the
## credits or the end card are up: the beam stood in the sky through the flight and over the list.
## (Menus, the bench and the map: Waypoint itself hides through world.any_modal_open and the HUD.)
func guide_off() -> bool:
	if world == null:
		return true
	var os_: OrbitSites = OrbitSites.of(world)
	if _rocket_busy(os_):
		return true
	if world.get("launching") == true or BloomFinale.playing:
		return true
	var hd: HomewardDirector = HomewardDirector.of(world)
	if hd and hd.tbc and hd.tbc.is_open:
		return true
	if CreditsRoll.playing > 0:
		for n: Node in world.get_children():
			if n is CreditsRoll:
				return true
	return false


## [v10guide] Critic 5 (the trail ran to the next dirty hex while the card said "Carry your bale
## to the scale"; after Continue the beam stood on the bench): when the card's situation line names
## a place, the beam stands there: [pos], or [] when the line names no place and the step's own
## target holds. Away from home with a rocket, a place at home is reached by the rocket.
func situation_target() -> Array:
	if situation == "" or situation_to == "":
		return []
	# [beam] "Too heavy. Buy Lift Strength at the workbench.": the bench only when the next Lift can be paid;
	# else the step's own target holds (it sent a player with no cubes to a bench that says no).
	if situation_to == "bench" and not GameState.can_afford("cubes", Economy.upgrade_cost("lift_strength")):
		return []
	match situation_to:
		"home":
			return [_way_back()]
		"bin", "depot":
			# [v10base] Every far base has its own bin and scale (FarYard): the line names them, so
			# the beam stands on them, not on the rocket home.
			var fy: FarYard = FarYard.of(world)
			if situation_to == "depot":
				var scale := Outposts.nearer_player_scale(world, fy)
				if scale:
					return [scale.global_position]
			var fi: int = fy.site() if fy else -1
			if fi > 0 and fy.bin_waits(fi):
				return [fy.spot_point(fi, FarYard.BIN)]
			if fi > 0 and fy.depot(fi) != null and fy.depot(fi).is_inside_tree():
				return [fy.depot(fi).bin_world() if situation_to == "bin" else fy.depot(fi).global_position]
			if _near_yard() > 0:
				return [_way_back()]
			if away_rocket() is Vector3:
				return [away_rocket()]
	return [_resolve({"to": situation_to, "row": []}).get("pos", null)]


## [v6pace] The field bench of the woken far base Lumi is at (it works like the home one), else null.
func field_bench() -> Variant:
	var os_: OrbitSites = OrbitSites.of(world) if world else null
	if os_ == null or os_.purpose == null:
		return null
	return os_.purpose.bench_point()


## Continue restores Lumi before the hub and its yard finish their first
## polls. Wait for a paid bench instead of marking home or its rocket.
func _field_bench_pending() -> bool:
	var sites := OrbitSites.of(world)
	var pilot := _patch()
	if not sites or not sites.purpose or not sites.sm or not pilot or not pilot.is_inside_tree():
		return false
	# The nearest-site cache can still say home. Use HubFrame's actual
	# arrival radius. Home is first, and a live field bench skips this check.
	var at := pilot.global_position
	for i: int in sites.sm.sites.size():
		var xf: Variant = sites.sm.sites[i].get("transform")
		if xf is Transform3D and OrbitUp.ground_dist(at, xf.origin) < HubFrame.WAKE_M:
			return i > 0 and FarYard.is_built(i, "bench") and not HubPlan.is_home(sites.sm.planet_id, i)
	return false


## [v6pace] The rocket's spot while Lumi is at another hub than home (the way home is a hop, not a
## walk), else null.
func away_rocket() -> Variant:
	if OrbitSites.grounded():
		return null  # a wreck is no way home
	var os_: OrbitSites = OrbitSites.of(world) if world else null
	if os_ == null or os_.purpose == null or os_.purpose.site <= 0 or os_.rocket_spot == null or not os_.rocket_spot.visible:
		return null
	return os_.rocket_spot.global_position


## Lumi can stroll out of a far base's range (HubFrame.SLEEP_M). Its bench, bin and scale are still
## the nearest ones: the card sent him home on foot instead, 2.5 km from Gantry Works. The base to
## walk back to while he is between bases, -1 when Landing Yard is nearer or no such yard stands.
## Also at a far base he walked to that has no bench yet, with the rocket parked elsewhere.
func _near_yard() -> int:
	var sites := OrbitSites.of(world) if world else null
	var pilot := _patch()
	if not sites or not sites.purpose or not sites.sm or sites.purpose.site == 0 or not pilot or not pilot.is_inside_tree():
		return -1
	if sites.purpose.site > 0 and (FarYard.is_built(sites.purpose.site, "bench") or away_rocket() is Vector3):
		return -1
	var best := -1
	var bd := INF
	for i: int in sites.sm.sites.size():
		if not sites.sm.sites[i].get("transform") is Transform3D or (i > 0 and not FarYard.is_built(i, "bench")):
			continue
		var d := OrbitUp.ground_dist(pilot.global_position, sites.sm.pad_xf(i).origin)
		if d < bd:
			bd = d
			best = i
	return best if best > 0 else -1


## Where a trip back to a bench, bin or scale leads: the rocket at a far base, the far base he just left, or home.
func _way_back() -> Variant:
	if away_rocket() is Vector3:
		return away_rocket()
	var yard := _near_yard()
	return OrbitSites.of(world).sm.pad_xf(yard).origin if yard > 0 else home_pos()


## The home base's signal tower; from another base the rocket, which flies there.
func _tower_target() -> Dictionary:
	var at: Variant = away_rocket()
	var sites := OrbitSites.of(world)
	if at == null and (sites == null or sites.purpose == null or sites.purpose.site <= 0):  # -1: between bases, at Tidewell's landing for one
		var tower: Node3D = world.get_node_or_null("SignalTower") as Node3D
		at = tower.global_position if tower else null
	return {"to": "place" if at is Vector3 else "", "pos": at, "row": []}


## The recorders are all near the starting yard. Only recommend a hop
## when the ship is actually here; Lumi can walk to another site too.
func _shard_rocket() -> Variant:
	var sites := OrbitSites.of(world)
	if sites and sites.purpose and sites.rocket_site() == sites.purpose.site:
		return away_rocket()
	return null


## The rocket, for a find the card asks for that lies at another base than this one, else null.
func _find_rocket(key: String) -> Variant:
	var sites := OrbitSites.of(world)
	if sites == null or sites.purpose == null or sites.rocket_spot == null or not sites.rocket_spot.visible:
		return null
	var site := PlanetSteps.find_site(key)
	if site < 0 or site == sites.purpose.site or sites.rocket_site() != sites.purpose.site or OrbitSites.grounded():
		return null
	return sites.rocket_spot.global_position


func _bench_pos() -> Variant:
	if world.has_method("bench_pos"):  # [orbB] the globe's bench anchor too
		return world.call("bench_pos")
	var sc: Script = world.get_script() as Script
	return sc.get_script_constant_map().get("BOARD_POS", null) if sc else null


## [v2guide] The trash bin's body (the depot's chute), where the chest is emptied.
static func bin_point(w: Node) -> Variant:
	var fy: FarYard = FarYard.of(w)  # [v10base] at a far base: that base's own bin
	var fb: Variant = fy.bin_point() if fy else null
	if fb is Vector3:
		return fb
	var d: Variant = w.get("depot") if w else null
	if d is Node3D and (d as Node3D).has_method("bin_world"):
		return (d as Node3D).call("bin_world")
	return (d as Node3D).global_position if d is Node3D else null


func _depot_pos() -> Variant:
	var d: Variant = world.get("depot")
	return (d as Node3D).global_position if d is Node3D else null


# --- [v2guide] WREN narrates the journey ----------------------------------------------------------
# Owner 2026-11-08 playtest 2 #34: once the signal tower carries him, WREN says who he is and the
# plan home (wren_brief), then gives one line (lines[0]) as each new story step starts. At most one
# line per step (flags.wren_steps), nothing while a modal is open (Wren holds its queue then too),
# and nothing before the tower (no backlog of step lines).

func _narrate() -> void:
	if not _home_route.is_empty():
		return
	var w: Wren = _wren()
	if _hold > 0.0:
		return
	if w == null or not w.awake():
		_chapter_due = -1  # [chapters] she can't be heard yet: the card's label marks the new chapter alone
		return
	if world.has_method("any_modal_open") and bool(world.call("any_modal_open")):
		return
	if not GameState.flags.get("wren_briefed", false) and not _brief_queued:
		# [bughunt] Marked as she says the last line, not here: the lines wait behind her wake line,
		# and a game closed in those seconds came back with the briefing gone for good.
		_brief_queued = true
		# Firing the pod remotely is part of the first signal check. The existing
		# briefing flag handles repeats. No new item or save gate is required.
		var cue := Callable()
		if PlanetSteps.planet() == "verdance" and world.has_meta("orbit_pod"):
			var site: Variant = world.get_meta("orbit_pod")
			if is_instance_valid(site) and site is CrashSite and not GameState.flags.get("rocket_piece_repair", false):
				cue = (site as CrashSite).test_lift
		var last: int = wren_brief.size() - 1
		for i: int in wren_brief.size():
			w.speak(tr(str(wren_brief[i])), w.stage(), false, Callable(), _brief_said.bind(cue if i == 0 else Callable(), i == last))
		if last < 0:
			GameState.flags["wren_briefed"] = true
		return
	_say_chapter(w)  # [chapters] a new chapter's line comes before its first step's
	if step >= chain.size():
		return
	var said: Array = GameState.flags.get("wren_steps", [])
	# The bank jobs borrow the saved walk step. Keep their keys separate so
	# the Windpump reveal waits for the moment Lumi can leave Bellford.
	var id: String = _river_id if _river_id != "" else str(chain[step].get("id", ""))
	if id in said or _lines_queued.has(id):
		return
	var def: Dictionary = _travel_step(chain[step])
	if def.get("id", "") != id:
		return  # The next card refresh will pick up the changed bank.
	if value_of(def) >= target_of(def):  # finishing right now (the tower that woke her): no line
		return
	# Let the banks and repairs finish their announcements. A Continue
	# before WREN gets through still needs the reason to leave the yard.
	var coast_walk := id == "hub_fly_2" and def.has("walk_to")
	var handoff := coast_walk or id == "tower2" or id == "shuttle"
	if handoff:
		if w.queued() > 0 or (is_instance_valid(Subtitles.current) and Subtitles.current.is_busy("toast:story")):
			return
		if id == "tower2" and not GameState.can_afford_all(SignalTower.next_cost()):
			return  # Juno and the marker point to work until we can pay.
	# Keep radio scenes and flight discoveries with WREN. Once the repair is
	# bought Juno handles the practical instructions, after the wake-up scene.
	var companion := bool(GameState.flags.get("glim_repaired", false)) and GlimDirector.of(world) != null
	var wf: String = str(def.get("wait_flag", ""))
	var ls: Array = step_lines(def)
	# [v13goals] a station step's why is on the card already: WREN does not read it out again (the wake was a burst)
	# [clarity] The step waits for plans that come by themselves (the Haul Bug's): the card says
	# "Keep cleaning. WREN is looking for Haul Bug plans." His step line said "Build one at the
	# Bot Bay" in the same seconds, which can't be done yet. She says so when the plans arrive
	# (systems/research.gd), once.
	if (companion and not def.get("radio", false) and id not in ["tower2", "shuttle", "hub_fly_2"]) \
			or ((def.get("lines", []) as Array).is_empty() and str(def.get("key", "")) in ["hubs_seen", "hubs_woken", "rocket_tier"]) \
			or (wf != "" and not GameState.flags.get(wf, false)) or ls.is_empty():
		if not handoff:
			_mark_narrated(id)  # nothing to say for this step
		return
	if not handoff:
		# [bughunt] Marked as she says it (the cue below), not as it is queued: a game closed while
		# the line waited for its turn lost it. Queued once a session meanwhile.
		_lines_queued[id] = true
	if not ls.is_empty():
		if coast_walk:
			var crew := _walk_crew()
			if crew and not crew.hub_robots(crew.hub_cell).is_empty():
				# Juno gives walking controls instead of WREN's second line.
				ls = ls.duplicate()
				ls[0] = tr("The Windpump has a spare lift coil. Your crew can keep working here.")
		# [v6story] dropped unsaid if the step is already done when her turn comes
		# [v10pace] a story beat (say_all: why Lumi flies on) speaks every line of the step
		for li: int in (ls.size() if bool(def.get("say_all", false)) and not companion else 1):
			w.speak(tr(str(ls[li])), w.stage(), false, func() -> bool:
				# A purchase or repair can beat the next card refresh.
				return step < chain.size() and str(_travel_step(chain[step]).get("id", "")) == id \
					and value_of(def) < target_of(def) \
					and (id != "tower2" or GameState.can_afford_all(SignalTower.next_cost())),
				_mark_narrated.bind(id) if li == 0 else Callable())


## [bughunt] This session's queued briefing and step lines (runtime only: a Continue asks again).
var _brief_queued: bool = false
var _lines_queued: Dictionary = {}


## A briefing line is being said: its own cue, and after the last one the briefing is behind us.
func _brief_said(cue: Callable, last: bool) -> void:
	if cue.is_valid():
		cue.call()
	if last:
		GameState.flags["wren_briefed"] = true


func _mark_narrated(id: String) -> void:
	var said: Array = GameState.flags.get("wren_steps", [])
	if id not in said:
		said.append(id)
	GameState.flags["wren_steps"] = said


# --- [chapters] The journey in chapters ------------------------------------------------------------
# The card says which part of the journey Lumi is in (data/chapters.json, story/chapters.gd). When a
# step finishes in play and the next one starts a chapter not reached before, that is the chapter's
# one quiet moment: the finished chapter's done line ends the completion notice (no toast of its
# own), and once the next step shows WREN says the new chapter's line, once. flags.chapters_seen
# keeps it from repeating; a load (_catch_up) marks the chapters it passes as seen and plays nothing.

## The chapter whose WREN line is due when the next step shows (runtime only: a reload plays nothing).
var _chapter_due: int = -1
## The last completion notice (with a chapter's done line): the clarity log reads it.
var last_notice: String = ""
var clear_receipt: BigNum  # payouts of the first block and of the one that ends "Clean 5 hexes", never reconstructed on Continue
var press_bonus := 0  # shown in place of DONE on the same card for this handoff


## The card's chain as ids (Chapters places a step by its id).
func _chain_ids() -> Array:
	var out: Array = []
	for d: Variant in chain:
		out.append(str((d as Dictionary).get("id", "")))
	return out


## The chapter of the step on the card (-1: none on this planet, or the goal chain isn't up yet).
func _chapter_here() -> int:
	if Chapters.list().is_empty():
		return -1
	if step < chain.size():
		return Chapters.of_step(step, _chain_ids())
	var g: Goals = goals()
	if g == null:
		return -1
	var gi: int = _goal_index()
	return Chapters.of_goal(str((g.chain[gi] as Dictionary).get("id", "")) if gi >= 0 else "", _chain_ids())


## The chapter the card is in: the current step's, never one before a chapter already reached.
func chapter() -> int:
	return maxi(_chapter_here(), Chapters.highest(GameState.flags.get("chapters_seen", [])))


## "Chapter 3 · The first crew", or "" on a planet without chapters.
func chapter_label() -> String:
	# On an early visit keep the underlying survey visible in expanded
	# Goals, in the chapter's place, while the card tracks this town's local work.
	if _visiting_yard > 0 and step < chain.size() and yard_survey(chain[step]):
		return task_title(chain[step])
	return Chapters.label(chapter()) if _home_route.is_empty() else ""


## Both parts of a later planet's way onward, from its first step until it opens ("" elsewhere): the
## share to clean and the chapter it waits for (planets[k].leave.story). Nobody should reach 15% and
## wonder why the way stays shut.
static func way_label() -> String:
	var k := Homeward.current_planet()
	var step_id := str(Homeward.leave_def(k).get("story", "")) if k > 0 else ""
	if step_id == "" or Homeward.leave_ready(k):  # open already on an older save: the map says so too
		return ""
	var pid := str(Homeward.planet_def(k)["id"])
	var ids := Chapters.story_ids(pid)
	var at := Chapters.of_step(ids.find(step_id), ids, pid)
	if at < 0:
		return ""
	return TranslationServer.translate("The way on opens at %d%% clean (%d%% now) and chapter %d of the story.") % [
		roundi(Homeward.leave_pct(k) * 100.0), floori((Homeward.clean_share(k) + Homeward.SHARE_EPS) * 100.0), Chapters.number(at)]


## Marks chapters 0..upto as seen, quietly.
func _see_chapters(upto: int) -> void:
	if upto < 0:
		return
	var seen: Array = GameState.flags.get("chapters_seen", [])
	for k: int in upto + 1:
		var id: String = str(Chapters.entry(k).get("id", ""))
		if id != "" and not id in seen:
			seen.append(id)
	GameState.flags["chapters_seen"] = seen


## After a step completes in play (`before` = the chapter it was in): when the card's next step
## starts a chapter not reached before, marks it seen, makes its WREN line due and returns the
## finished chapter's done line (translated). "" otherwise.
func _chapter_turn(before: int) -> String:
	var now: int = _chapter_here()
	if now < 0 or now <= before:
		return ""
	var id: String = str(Chapters.entry(now).get("id", ""))
	if id in (GameState.flags.get("chapters_seen", []) as Array):
		return ""
	_see_chapters(now)
	_chapter_due = now
	if DevHooks.has("autoplay"):  # pacing log
		print("[onboard] chapter %d starts at %.1f min: %s" % [Chapters.number(now), float(GameState.stats.get("time_played", 0.0)) / 60.0, Chapters.label(now)])
	return Chapters.done_text(before) if before >= 0 else ""


## WREN's line for the chapter that just started, once; dropped if the chapter has passed by the
## time her turn comes.
func _say_chapter(w: Wren) -> void:
	if _chapter_due < 0:
		return
	var c: int = _chapter_due
	# These three moments are Verdance's story. Other planets may reuse the ids.
	var moment: String = str(Chapters.entry(c).get("id", "")) if PlanetSteps.planet() == "verdance" else ""
	var handoff: bool = moment == "quarter"
	# Speech outranks a toast. Wait for the last part of the thruster
	# repair before WREN explains where the crews need help.
	if handoff and is_instance_valid(Subtitles.current) and Subtitles.current.is_busy("toast:story"):
		return
	_chapter_due = -1
	if moment == "by_air" and (HubPlan.seen(plan_site(3)) or HubPlan.woken(plan_site(3))):
		return  # A player who already scouted Gantry won't make the first orbit attempt.
	if moment == "off_ground" and HomewardDirector.of(world):
		return  # The departure scene already names Ochre and its mirrors.
	var l: String = Chapters.line(c)
	if l != "":
		var first_step := step
		var line := tr(l)
		if handoff:
			if Homeward.leave_pct(0) <= 0.0 or Homeward.leave_ready(0):
				return
			line = line.format({"pct": "%d%%" % roundi(Homeward.leave_pct(0) * 100.0)})
		var climb: bool = moment == "by_air"
		w.speak(line, w.stage(), false, func() -> bool:
			if climb:
				var sites := OrbitSites.of(world)
				if sites and sites.hop and sites.hop.flying and sites.hop._divert:
					return false  # An immediate takeoff can beat the invitation.
			return chapter() == c and step == first_step and (not handoff or not Homeward.leave_ready(0)))


# --- [v1guide] How to make a bale -----------------------------------------------------------------

## Owner 2026-11-08 #21: after the Baler there was no word on how to make a bale.
static func bale_howto() -> String:
	return TranslationServer.translate("Baler fitted. Fill your chest, then press [%s] to make a bale.") % Settings.bale_prompt()


func _on_upgrade_bought(id: String, lv: int) -> void:
	if id != Pace.UP_BALER or lv < 1 or GameState.flags.get("bale_howto", false):
		return
	GameState.flags["bale_howto"] = true
	# [clarity] One instruction, said once. In the story's order the next card ("Burn 3 bales")
	# says how to press a bale in its why line, so the toast said it a second time in the same
	# seconds. It still comes when the Baler is bought out of order (the card then says something else).
	if card_says_bale_key():
		return
	EventBus.toast.emit(bale_howto(), "hint")


## True when the card on screen after the Baler step names the bale key ({cube}) in its why line.
func card_says_bale_key() -> bool:
	if not revealed or step >= chain.size():
		return false
	var at: int = step
	if str((chain[at] as Dictionary).get("type", "")) == "upgrade" and str((chain[at] as Dictionary).get("key", "")) == Pace.UP_BALER:
		at += 1  # the Baler step itself is finishing with this purchase
	return at < chain.size() and "{cube}" in step_why(chain[at])


var _bale_nag_t: float = 0.0


## Until the first bale is pressed: a full chest with the Baler gets the key over Lumi's head.
func _bale_reminder(delta: float) -> void:
	_bale_nag_t -= delta
	if _bale_nag_t > 0.0 or int(GameState.stats.get("cubes_made", 0)) > 0:
		return
	var p: Patch = world.get("patch") as Patch
	if p == null or p.compartment == null or p.compartment.fill < p.capacity() * 0.95 or not Pace.baler_unlocked():
		return
	_bale_nag_t = 9.0
	_float_full(p, tr("Your chest is full. Press [%s] to make a bale.") % Settings.bale_prompt())


## [clarity] Seconds until "Your chest is full" may float over Lumi again. The reminder above and
## situation_hint both floated it, on the same frame when the chest filled: two texts stacked.
const FULL_FLOAT_GAP_S: float = 8.0
var _full_float_t: float = 0.0
var full_floats: int = 0


## The one "chest is full" text over Lumi's head. False when one is still up, or the scoop's own
## line about it (Pace.press_hint).
func _float_full(p: Node3D, line: String) -> bool:
	if _full_float_t > 0.0 or Pace.line_showing(Pace.press_line_at):
		return false
	_full_float_t = FULL_FLOAT_GAP_S
	Pace.full_line_at = Time.get_ticks_msec()
	full_floats += 1
	Vfx.float_text(p.global_position + OrbitUp.up(p.global_position) * 2.0, line, Color(1.0, 0.86, 0.45), 0.55, 0.6)
	return true


## Whoever has pressed this many bales knows what a full chest wants: the words over Lumi came again every
## few seconds for the whole game. The sound, the chest's own bar and the card still say it.
const BALES_LEARNT: int = 12


## The moment the chest fills: words over Lumi and a sound. press: the bale key empties it.
func _full_cue(p: Node3D, line: String, press: bool) -> void:
	if press and int(GameState.stats.get("cubes_made", 0)) >= BALES_LEARNT:
		if _full_float_t > 0.0:
			return
		_full_float_t = FULL_FLOAT_GAP_S
	elif not _float_full(p, line):
		return
	Audio.play("ding", 0.8, -8.0)


# --- Dev ---------------------------------------------------------------------------------------

func _dev_clean(frac: float) -> void:
	var f: HexField = world.field
	var pids: PackedInt32Array = f.hex_pieces[target_hex]
	var n: int = int(pids.size() * frac)
	for k: int in n:
		if f.piece_alive[pids[k]] == 1 and world.has_method("collect_piece"):
			world.call("collect_piece", pids[k])


# --- [v3clear] One clear next thing (owner item 41) -------------------------------------------------
# A short line for the card's "why" slot when the player's situation says what to do better than
# the step does: a full chest, a piece too heavy, not enough cubes for the step, nothing to pick up
# nearby, or being lost. "" when the step's own line is the right one.

## Lumi is this far (along the ground) from home before the card points the way back.
const LOST_M: float = 80.0
## No liftable piece within this many metres (away from home) = nothing to pick up here.
const EMPTY_R: float = 14.0
## ...for this long before the card says so.
const EMPTY_S: float = 6.0
## A "too heavy" pulse stays on the card this long (ms).
const HEAVY_MS: int = 6000

var situation: String = ""
## [v9d] The situation line is only the step's price ("Need N more cubes..."): the card shows chips instead.
var situation_price: bool = false
## [v9d] The picture beside the situation line: chest, bale, lock (too heavy), house, scoop.
var situation_kind: String = ""
## Bales sold before "Carry your bale to the scale by the bin." stops being said at home.
const BALE_LINE_SALES: float = 3.0
## The specific pickup Juno just offered can come after many hand sales.
## Only that one trip should interrupt cleanup, even in a pile of bales.
var offered_bale: JunkCube
var _took_offer := false
## [v10guide] Critic 5: the place the situation line names, so the beam, the trail and the card
## agree: "bin", "depot" (the scale), "bench", "home", or "" (the line names no place, e.g. "press
## the key for a bale": the beam stays on the step's own target).
var situation_to: String = ""
var _empty_t: float = 0.0
var _was_full: bool = false


func _patch() -> Patch:
	return world.get("patch") as Patch if world else null


## Continue has already rebuilt the stack. Do not replay the pickup
## invitation or hold on to the bale if Lumi puts it down immediately.
func resume_delivery(bale: JunkCube) -> void:
	offered_bale = bale
	_took_offer = true


func _delivering_offer(p: Patch) -> bool:
	if not is_instance_valid(offered_bale):
		return false
	if offered_bale in p.carried:
		_took_offer = true
		return true
	# The player put it down, picked another one or went back to scooping.
	if _took_offer or not p.carried.is_empty() or p.pickup_target() != offered_bale:
		offered_bale = null
		_took_offer = false
		if is_instance_valid(Subtitles.current):
			Subtitles.current.dismiss_guide("crew_bale")
	return false


func home_pos() -> Variant:
	var b: Variant = bin_point(world)
	return b if b is Vector3 else _bench_pos()


## A full chest only needs the bin while Lumi still dumps loose trash.
## Pressing a bale in the field keeps the guide on the current block.
func needs_home() -> bool:
	var p: Patch = _patch()
	if p == null or OrbitSites.grounded():  # Gantry Works has its own bin, scale and bench
		return false
	if not p.carried.is_empty() or (p.compartment and p.compartment.fill >= p.capacity() * 0.98 and Pace.dump_allowed()):
		return true
	var target := step_target(current())
	return target.get("fly_home", false) or target.get("to", "") in ["bench", "bin", "depot"]


func is_lost() -> bool:
	var p: Patch = _patch()
	var h: Variant = home_pos()
	return p != null and h is Vector3 and OrbitUp.ground_dist(p.global_position, h) > LOST_M


## [v9d] The current step's price ({} when it has none): the objective card shows it as chips.
func step_price(shown: Dictionary = {}) -> Dictionary:
	# Use the price of the actual job or model selected for this card,
	# without running all the crew checks again.
	if shown.has("_tool_trip") or shown.get("type") == "planet_pct" or shown.has("_launch_work") or shown.has("_tier_offer") or shown.get("id") == "robot2":
		return _price_for(shown)
	return _step_price()


## The bench item the current step wants, when its price can't be paid yet: {cubes: n, ...}.
func _step_price() -> Dictionary:
	return _price_for(current())


func _price_for(def: Dictionary) -> Dictionary:
	if def.has("_await_yard") or def.has("_assembly") or def.has("_bay_order"):
		return {}
	if def.get("bank", "") == "repair" and Bellford.active():
		return Bellford.inst.cost()
	if def.is_empty():
		return {}
	if def.has("_launch_work"):
		return def["_launch_work"].get("price", {})
	if def.has("_tier_offer"):
		return def["_tier_offer"].get("price", {})
	if def.has("_tool_trip"):
		return def["_tool_trip"].duplicate()
	if def.has("_yard_price"):
		return def["_yard_price"].duplicate()
	var typ: String = str(def.get("type", ""))
	var key: String = str(def.get("_partner", def.get("key", "")))
	if typ == "upgrade" and Economy.upgrade_defs.has(key) and GameState.level_of(key) < int(def.get("target", 1)):
		return {"cubes": Economy.upgrade_cost(key).to_float()}
	if typ == "bench" and BenchTiers.tier() < int(def.get("target", 2)) and BenchTiers.block_reason(world) == "":
		return BenchTiers.next_cost()
	if bench_short(def) and BenchTiers.block_reason(world) == "":  # [v9b] the tier the step needs
		return BenchTiers.next_cost()
	if typ == "tower" and SignalTower.tier() < int(def.get("target", 1)):
		return SignalTower.next_cost()
	if typ == "build" and value_of(def) < 1.0:  # [v10pace] the shuttle's price on the card
		return (HubBuilds.entry(world, key).get("cost", {}) as Dictionary).duplicate()
	# [v9a] "Repair Glim" (80 cubes, 10 Parts) is a flag step: it showed no price, no count and no
	# "Need N more parts" while the player saved up, only where to buy it and the hex outline.
	if typ == "flag" and key == "glim_repaired" and not GameState.flags.get(key, false):
		return (YardBuilds.def("glim").get("cost", {}) as Dictionary).duplicate()
	# [v5play] Base levels and robots cost cubes and parts: say what is still missing for them too
	# (the "Rebuild the base" steps gave no hint while the parts were short).
	if typ == "hub_level" and world != null and world.get("hub") is Hub:
		var hub: Hub = world.get("hub")
		if hub.level < int(def.get("target", 2)):
			return (hub.level_def(hub.level + 1).get("cost", {}) as Dictionary).duplicate()
	if typ == "stat" and world != null and value_of(def) < target_of(def):
		if def.get("_supply_upgrade", false):
			return (RocketTiers.next_def().get("cost", {}) as Dictionary).duplicate()
		var os2: OrbitSites = OrbitSites.of(world) if key == "hubs_woken" else null
		if os2 and _other_base(def, os2):
			return {}
		if os2 and os2.purpose and os2.purpose.site > 0:  # [v10base] its build step: the machine's price
			var bst: Dictionary = os2.purpose.current_step(os2.purpose.site)
			if bst.get("do") in ["clean", "outposts", "job"] or bst.get("id") == FarYard.BIN:  # the repair bill appears as a yard price once the hex is clear
				return {}
			if bst.get("do") == "wake":
				return HubPlan.wake_cost(os2.purpose.planet)
		var arc: Dictionary = arc_price(world, key)  # [v6pace] the hub, wake, rocket and drive steps
		if not arc.is_empty():
			return arc
	if typ == "robot" and key == "any" and world != null and world.get("fleet") is Fleet:
		# [v6pace] "Build your first robot": the price of the first robot the bench can build, so the
		# card says how many Parts are still missing (a bot run waited 20 min on it with no hint).
		var fa: Fleet = world.get("fleet")
		if fa.robot_total() < int(def.get("target", 1)):
			for rid: String in Economy.robots:
				if Research.robot_unlocked(rid) and PlanetRobots.allowed_here(rid):  # [planets]
					return {"cubes": fa.build_cost(rid).to_float(), "parts": fa.build_parts(rid).to_float()}
	if typ == "robot" and world != null and world.get("fleet") is Fleet and Economy.robots.has(key) and Research.robot_unlocked(key):
		var fl: Fleet = world.get("fleet")
		if fl.count(key) < int(def.get("target", 1)):
			return {"cubes": fl.build_cost(key).to_float(), "parts": fl.build_parts(key).to_float()}
	return {}


## Lumi can walk to another base and leave the rocket kilometres behind.
## Send him on foot only when a land path to the named base is shorter
## than the straight line to the rocket, so the beam never asks for more
## walking than the rocket does. Each pair of pads is searched once.
const BACK_EXPAND := 12000
var _back_walks: Dictionary = {}  # "from:to" cells -> metres on foot (-1: none found)


func _back_point(def: Dictionary, sites: OrbitSites) -> Variant:
	var pad := sites.sm.pad_xf(plan_site(int(str(def.get("id", "")).get_slice("_", 2)))).origin
	if not sites.rocket_unlocked():
		return pad
	var ship: Variant = sites.purpose.goal_target("rocket")
	if not (ship is Vector3):
		return ship
	return pad if _walk_beats_ship(_back_start(sites), pad, ship) else ship


## Where that walk begins: the pad of the base Lumi stands in, else his own place out on the land.
## The place is taken anew every BACK_STEP_M, so the way is not searched again at every step.
const BACK_STEP_M := 150.0
var _back_from := Vector3.ZERO


func _back_start(sites: OrbitSites) -> Vector3:
	var here := sites.purpose.site
	if here >= 0 and here < sites.sm.sites.size():
		_back_from = Vector3.ZERO
		return sites.sm.pad_xf(here).origin
	var lumi := _patch()
	if lumi == null:
		return _back_from
	var at := lumi.global_position
	if _back_from == Vector3.ZERO or _back_from.distance_to(at) > BACK_STEP_M:
		_back_from = at
	return _back_from


func _walk_beats_ship(start: Vector3, pad: Vector3, ship: Vector3) -> bool:
	if Bellford.active() and Bellford.on_east(start) != Bellford.on_east(pad):
		return false
	var limit := OrbitUp.ground_dist(start, ship)
	if OrbitUp.ground_dist(start, pad) >= limit:
		return false
	var walk := _walk_m(start, pad)
	return walk >= 0.0 and walk < limit


func _walk_m(a: Vector3, b: Vector3) -> float:
	var field := world.get("field") as SphereField if world else null
	if field == null or field.grid == null:
		return -1.0
	var from := field.hex_at_exact(a)
	var to := field.hex_at_exact(b)
	if from < 0 or to < 0:
		return -1.0
	var key := "%d:%d" % [from, to]
	if not _back_walks.has(key):
		var hover := world.has_meta("hover_water")
		var path := SpherePath.astar_grid(field.grid, from, to, func(c: int) -> bool: return hover or not field.is_water(c), BACK_EXPAND)
		var m := -1.0 if path.is_empty() else 0.0
		for k: int in range(1, path.size()):
			m += field.hex_center(path[k - 1]).distance_to(field.hex_center(path[k]))
		_back_walks[key] = m
	return float(_back_walks[key])


## The main route names a station. While visiting a different town
## show the path back, without charging for the local machines.
func _other_base(def: Dictionary, sites: OrbitSites) -> bool:
	if not sites.purpose or not sites.sm:
		return false
	# An early visit to OH-7 can precede the 10% survey. Once the named
	# repair is current, a sale trip back to the mirrors is still free.
	if sites.sm.planet_id != "verdance" and def.get("_planet") != sites.sm.planet_id:
		return false
	var sid := str(def.get("id", ""))
	if not sid.begins_with("hub_wake_"):
		return false
	var target := plan_site(int(sid.get_slice("_", 2)))
	if target <= 0 or target >= sites.sm.sites.size() or sites.purpose.site == target:
		return false
	# On Continue the player is already in the yard while HubFrame is
	# still building it. Don't send them to the rocket for a return trip.
	var pilot := _patch()
	if is_instance_valid(pilot) and pilot.is_inside_tree():
		var frame: Transform3D = sites.sm.sites[target]["transform"]
		if frame.origin.distance_to(pilot.global_position) < HubFrame.WAKE_M:
			return false
	return true


## [v7play] The beam for the planet's arc steps (HubPurpose.goal_target was written for this but
## never called, so "Fly to the next station" and "Wake station N" pointed at the home bench, even
## from a far station): fly / the drive -> the parked rocket once the price is covered (else "hex":
## go and earn); wake -> the landmark of the far station Lumi is at, else the rocket. Null when the
## step is not one of these or there is nothing to point at.
func _arc_beam(def: Dictionary, key: String) -> Variant:
	if walking(def):  # [journey] on foot: the beam stands on that base's pad
		return walk_point(def)
	var sid: String = str(def.get("id", ""))
	var kind: String = ""
	if key == "hubs_woken" or sid.begins_with("hub_wake_"):
		kind = "landmark"
	elif key in ["hubs_seen", "planets_visited", "drive_tier"] or sid.begins_with("hub_fly_"):
		kind = "rocket"
	if kind == "":
		return null
	var os_: OrbitSites = OrbitSites.of(world) if world else null
	if os_ == null or os_.purpose == null:
		return null
	if kind == "landmark" and _other_base(def, os_):
		return _back_point(def, os_)
	if kind == "landmark" and os_.purpose.site <= 0 and not Hub.rocket_built():
		# [playtest] Out past the edge of the base Lumi walked to (Garden Row: no rocket yet), the beam
		# found no landmark and no rocket, the step fell back to the home bench and the card said
		# "Head home: follow the beam to the tall smoke", 1.6 km from the base it asks to wake.
		var ns: int = HubPlan.next_site(os_.purpose.planet)
		if ns > 0 and os_.sm != null and ns < os_.sm.sites.size():
			return os_.sm.pad_xf(ns).origin
	if kind == "landmark":
		# [v9c] At the far station, the beam follows its own chain: while it asks for clean hexes
		# the hex to clean is outlined (the beam stood on the landmark, which the hexes don't need);
		# while it asks for an outpost the beam stands on the ruined outpost; then on the landmark.
		var st: String = str(os_.purpose.current_step(os_.purpose.site).get("do", "")) if os_.purpose.site > 0 else ""
		if st == "clean":
			return "hex"
		if st == "job":
			return def.get("_outpost", {}).get("pos", "")
		if st in ["outposts", "build", "robot"]:
			if def.has("_yard_price") and not GameState.can_afford_all(def["_yard_price"]):
				return "hex"
			if st == "outposts":
				return def.get("_outpost", {}).get("pos", "hex")
			var bt: Variant = os_.purpose.build_target()
			# On Continue a paid-up job can be ready before the yard's
			# physical spot. A nearby dirty block would lead Lumi away.
			return bt if bt is Vector3 else ""
		var lm: Variant = os_.purpose.goal_target("landmark")
		if lm is Vector3:
			# [beam] Short of the wake's price the landmark refuses E: go and earn first, as every
			# other step with a price does (the beam stood on the landmark with the card saying
			# "Need N more cubes").
			var wp: Dictionary = _step_price()
			if not wp.is_empty() and not GameState.can_afford_all(wp):
				return "hex"
			return lm
	var price: Dictionary = _step_price()
	if not price.is_empty() and not GameState.can_afford_all(price):
		return "hex"
	return os_.purpose.goal_target("rocket")


## [v6pace] What a step of the planet's arc costs, by the stat it counts: the next far hub's wake
## (hubs_seen, hubs_woken; the next rocket tier first when this one can't keep another hub), the next
## rocket tier (rocket_tier), the next drive (drive_tier). {} before the rocket stands on the pad.
static func arc_price(w: Node, key: String) -> Dictionary:
	if key == "drive_tier":
		if Homeward.progress_blocker(Homeward.next_drive()) == "":
			return (Homeward.next_drive().get("cost", {}) as Dictionary).duplicate()
		return {}
	if not key in ["hubs_seen", "hubs_woken", "rocket_tier"]:
		return {}
	var os_: OrbitSites = OrbitSites.of(w)
	if os_ == null or os_.sm == null or not os_.rocket_unlocked():
		return {}
	var nf: int = 0
	for i: int in range(1, os_.sm.built.size()):
		nf += 1 if os_.sm.built[i] != 0 else 0
	if key == "rocket_tier" or nf + 2 > RocketTiers.hub_limit():
		return (RocketTiers.next_def().get("cost", {}) as Dictionary).duplicate()
	if key == "hubs_seen":  # the rocket's list shows the fare, and a short wallet still flies; the wake's price shows on the wake step
		return {}
	return Hub.far_cost(nf)


## [clarity] True when a price lacks parts and nothing else (the cubes are there).
static func parts_only_short(price: Dictionary) -> bool:
	var fp: Dictionary = Currencies.fold(price)
	var parts_short: bool = false
	for cid: String in Currencies.IDS:
		var need: float = float(fp.get(cid, 0.0))
		if need <= GameState.get_currency(cid).to_float() + 0.001:
			continue
		if cid != "parts":
			return false
		parts_short = true
	return parts_short


## While the home crew earns the Workshop and Garden Row costs, show one
## action Lumi can take now. The trail stays on the cleanup, never a loose part.
func _crew_parts_hint(p: Patch, f: HexField, only_parts: bool) -> String:
	if f == null or not p.carried.is_empty():
		return ""
	var fleet := world.get("fleet") as SphereFleet
	if fleet and fleet.crew:
		for bot: Dictionary in fleet.crew.units:
			if bot["mode"] in ["to_bale", "to_depot"]:
				if metal_available():
					return tr("Scoop metal for Parts while the crew burns bales.")
				break
	if only_parts and metal_available():
		return tr("Scoop up scrap metal for Parts.")
	if target_hex >= 0 and HexSalvage.per_hex() > 0.0 and not GameState.orbit.get("hexes_paid", {}).has(str(target_hex)) and _hex_ok(target_hex):
		return tr("Clean new hexes for Parts.")
	return ""


## Juno's cue and the card agree on whether nearby metal can pay Parts.
## The card can be read several times in a frame. Query the field once.
const METAL_HOLD_S: float = 30.0
var _metal_frame: int = -1
var _metal_since: float = -1.0
var _metal_available: bool = false


func metal_available() -> bool:
	if not is_inside_tree():
		return _metal_near()
	var frame := Engine.get_process_frames()
	if frame != _metal_frame:
		_metal_frame = frame
		var near := _metal_near()
		var now := float(GameState.stats.get("time_played", 0.0))
		# The nearest scrap comes and goes with every scoop, and a bale in hand or a full chest hides
		# it. The card swapped between two ways to earn Parts every few seconds: one answer now holds.
		if near != _metal_available and not _hands_busy() and (_metal_since < 0.0 or now < _metal_since or now - _metal_since >= METAL_HOLD_S):
			_metal_available = near
			_metal_since = now
	return _metal_available



## Lumi cannot scoop right now: that says nothing about the scrap around him.
func _hands_busy() -> bool:
	var p := _patch()
	return p != null and (not p.carried.is_empty() or p.compartment == null or not p.compartment.can_accept(p.capacity()))


## Match the materials actually paid by Slice.salvage_materials.
func _salvage_metal() -> int:
	var hub := world.get("hub") as Hub
	var metal: Dictionary = hub.data.get("materials", {}).get("metal", {}) if hub else {}
	if metal.get("id") != "parts" or float(metal.get("per_unit", 0.0)) <= 0.0:
		return -1
	return Economy.junk_ids.find("metal")


## Keep Juno's one-time lesson and the manual scan on the same jobs.
static func parts_scan_job(task: Dictionary) -> bool:
	return task.has("_haul_price") or task.get("id") in ["bench2", "haul", "base2", "wend_repair"] \
		or (task.has("_planet") and task.get("type") in ["tower", "robot", "hub_level"])


## Only the Workshop can use both salvage and sales at the same time.
func parts_metal() -> int:
	if not PlanetSteps.guided():
		return -1
	var task := current()
	var job := str(task.get("id", ""))
	if not parts_scan_job(task):
		return -1
	if job == "bench2" and task.get("_bay_action") != "save":
		return -1
	if job == "haul" and not Research.robot_unlocked("haulbug"):
		return -1
	var price: Dictionary = task["_haul_price"] if task.has("_haul_price") else _price_for(task)
	if job != "base2" and not parts_only_short(price):
		return -1
	var p := _patch()
	if not p or p._cubing > 0.0 or not p.carried.is_empty() or not p.compartment or not p.compartment.can_accept(p.capacity()):
		return -1
	if p.prompt == "pick_up":
		return -1
	var need := float(price.get("parts", 0))
	return _salvage_metal() if not GameState.can_afford("parts", BigNum.from_float(need)) else -1


func _metal_near() -> bool:
	var p := _patch()
	if not p or not p.carried.is_empty() or not p.compartment or not p.compartment.can_accept(p.capacity()):
		return false
	var f := world.get("field") as HexField
	var kind := _salvage_metal()
	if not f or kind < 0:
		return false
	var lift := Pace.lift_class()
	for pid: int in f.pieces_within(p.global_position, EMPTY_R):
		if pid < f.piece_type.size() and f.piece_alive[pid] == 1 and f.piece_type[pid] == kind \
				and not f.locked.has(f.piece_hex[pid]) and Pace.can_lift(f, pid, lift):
			return true
	return false


## The first two trips after the optional upgrade can teach stacking
## in the existing delivery line. The scale is still the destination.
func home_delivery(count: int) -> String:
	if count > 1:
		return tr("Carry bales to the scale by the bin for cubes.")
	var sold := int(GameState.stats.get("cubes_cashed", 0))
	if sold >= 2 and sold < 5 and GameState.level_of("carry_stack") > 0:
		var pilot := _patch()
		var depot := world.get("depot") as Depot if world else null
		if pilot and pilot.carry_cap() > count and not (depot and depot.pad_contains(pilot.global_position)):
			return tr("Stack another bale or take this one to the scale.")
	return tr("Carry your bale to the scale by the bin.")


## Whether the yard Lumi is at (the home one between bases) still needs its trash bin built.
func bin_waits() -> bool:
	var yard: FarYard = FarYard.of(world)
	if yard and yard.site() > 0:
		return yard.bin_waits(yard.site())
	var d: Depot = world.get("depot") as Depot if world else null
	return d != null and not d.standing


func _carry_line(yard: FarYard, far: bool) -> String:
	situation_to = "depot"
	if bin_waits():
		return tr("Build the trash bin first. Its scale takes your bales.")
	if Outposts.nearer_player_scale(world, yard):
		return tr("Carry your bale onto the outpost scale.")
	if yard and yard.site() > 0:
		return tr("Carry your bale to the scale by this base's bin.")
	if far:
		if _near_yard() > 0:
			return tr("Carry your bale on to %s. It has a scale.") % HubPlan.hub_name(PlanetSteps.planet(), _near_yard())
		return tr("Carry your bale home: the scale is under the tall smoke.")
	var pilot := _patch()
	return home_delivery(pilot.carried.size() if pilot else 1)


func situation_hint(dt: float = 0.0) -> String:
	situation_price = false
	situation_to = ""
	if not _home_route.is_empty():
		situation_kind = ""
		return ""
	var p: Patch = _patch()
	if p == null or p.compartment == null:
		return ""
	if _delivering_offer(p):
		situation_kind = "bale"
		return _carry_line(FarYard.of(world), false)
	var f: HexField = world.get("field") as HexField
	var cap: float = p.capacity()
	var full: bool = p.compartment.fill >= cap * 0.98 and cap > 0.0
	var press: bool = Pace.baler_unlocked() and not Pace.dump_allowed()
	var full_line: String = (tr("Your chest is full. Press [%s] to make a bale.") % Settings.bale_prompt()) if press \
		else tr("Your chest is full. Build the trash bin to empty it.") if bin_waits() \
		else tr("Your chest is full. Bring it to the bin.")
	if full and not _was_full:  # the moment it fills: say it over Lumi too, with a sound
		_bale_nag_t = maxf(_bale_nag_t, 9.0)
		_full_cue(p, full_line, press)
	_was_full = full
	var far: bool = is_lost()
	# A heavy scrap sighting beside the scale must not send a loaded
	# player to the bench. Use the same scale as the hand delivery cue.
	if not full and not p.carried.is_empty() and current().get("_bay_action") == "sell":
		situation_kind = "bale"
		return _carry_line(FarYard.of(world), far)
	# [v9a] Goal audit (clarity read-through): on a step with a price (Glim, the Bot Bay, the first
	# robot, a base level) the line flipped every few seconds between "Need N more cubes" and the
	# chest / bale line as Lumi worked. The price is what blocks the step: it wins. (Lumi still
	# hears "Your chest is full" over his head the moment it fills.)
	# [v9d] The objective card shows the price as cost chips (never as this sentence), so the chest /
	# bale line can take the hint slot without flipping; the price sentence is the last resort.
	situation_kind = "lock"
	# [main] Aiming at a piece that is too heavy is the thing in front of the player right now: for
	# those few seconds it comes before the step's price (v9b's "Needs Lift N" met v9a's price rule).
	if Time.get_ticks_msec() - Pace.heavy_at < HEAVY_MS and Pace.heavy_at > 0 and Pace.lift_class() < maxi(Pace.heavy_need, 1):
		var active := current()
		# Roadside scrap can still be in the hint window on arrival. Before
		# the local bench stands, its upgrade would send Lumi all the way home.
		var local_job := active.has("_yard_clean") or active.has("_yard_price")
		var keep_job := active.has("_yard_offer") or (local_job and (full or not p.carried.is_empty() or not field_bench() is Vector3))
		var trip: bool = active.get("key") == "hubs_seen" or active.has("far_pad") or _walk_site(active) >= 0
		if _depot_lift(active):
			if not full and p.carried.is_empty():
				return depot_tip()
		# Roadside scrap still shows its Lift requirement. Keep the marker
		# on a ready trip, including the walk and the funded launch pad.
		elif not keep_job and not (trip and step_target(active).get("to") == "place"):
			situation_to = "bench"
			if Camp.bench_missing() and not field_bench() is Vector3:
				return tr("Build the workbench on its marked spot first.")
			return Pace.heavy_line() if Pace.heavy_need > 0 else tr("Too heavy. Buy Lift Strength at the workbench.")
	var price: Dictionary = _step_price()
	var short: bool = not price.is_empty() and not GameState.can_afford_all(price)
	situation_kind = "chest"
	# [v10base] Play-tester item 4: at a far base the bin and scale are that base's own (FarYard),
	# not home's under the tall smoke.
	var fy: FarYard = FarYard.of(world)
	var far_base: bool = fy != null and fy.site() > 0
	var walk_to: String = walk_name(current())  # [journey] on the way: the next base has a bin and a scale
	if full and walk_to != "":
		situation_to = ""
		return full_line if press else tr("Your chest is full. %s has a bin too.") % walk_to
	if not p.carried.is_empty() and walk_to != "":
		situation_kind = "bale"
		situation_to = ""
		return tr("Carry your bale on to %s. It has a scale.") % walk_to
	if full:
		situation_to = "" if press else "bin"  # pressing a bale is done where Lumi stands: the step's target holds
		if far and not press and not bin_waits():
			return tr("Chest full. Follow the amber marker to this base's bin.") if far_base else tr("Your chest is full. Head home: the bin is under the tall smoke.")
		return full_line
	situation_kind = "bale"
	if not p.carried.is_empty():
		# At home the line and its beam are a lesson, not a refrain: after BALE_LINE_SALES bales
		# sold the player knows where the scale is, and the card and the beam stay on the step
		# (they flipped to the scale on every bale for the whole game: 4 beam moves a minute).
		if far_base or far or float(GameState.stats.get("cubes_cashed", 0.0)) < BALE_LINE_SALES:
			return _carry_line(fy, far)
		situation_kind = ""
	# A later planet's workbench is not built yet: the step that needs it says so first.
	if not far and Camp.bench_missing() and str(step_target(current()).get("to", "")) == "bench":
		situation_kind = "house"
		situation_to = "bench"
		return tr("Build the workbench on its marked spot first.")
	# [v9c] At a far station with no hex the card can outline (none finishable with this Lift): say so.
	# [o145] _none_near only means no finishable hex within 6 rings. Dirty ground further out (the
	# last block of a far base the crew nearly cleaned, often not laid yet) is a walk, not a Lift
	# problem: while trash_beam() still has a place with trash, keep that beam and say nothing.
	# Unless a whole neighbourhood is laid and none of it can be finished, nor any light block of this town.
	var all_heavy: bool = _all_heavy() and _light_near(f, p.global_position) < 0
	if target_hex < 0 and (_none_near or all_heavy) and str(step_target(current()).get("to", "")) == "hex" and Pace.lift_class() < Pace.SIZE_LARGE \
			and (field_bench() is Vector3 or away_rocket() is Vector3 or _bench_pos() is Vector3) and _hold <= 0.0 and (all_heavy or trash_beam() == null):
		situation_kind = "lock"
		situation_to = "bench"
		# [h4] The first line on a new planet sent Lumi to a workbench that was not built yet.
		if not far and Camp.bench_missing() and not field_bench() is Vector3:
			return tr("Build the workbench on its marked spot first.")
		return tr("Too heavy. Buy Lift Strength at the workbench.")
	if short:
		var only_parts := parts_only_short(price)
		if f and PlanetCfg.current_or("verdance") == "verdance" and float(price.get("parts", 0.0)) > GameState.get_currency("parts").to_float() + 0.001:
			var task := current()
			var job := str(task.get("id", ""))
			var launch: Dictionary = task.get("_launch_work", {})
			if launch.get("cue") in ["claim", "fund_trip"]:
				situation_kind = "part"
				return ""  # The card already names the reward or next yard.
			if job == "bench2":
				situation_kind = "part"
				return ""  # the Bot Bay's own live instructions already cover this
			if only_parts or job in ["base2", "hub_wake_2"]:
				situation_kind = "part"
				return _crew_parts_hint(p, f, only_parts)
		if only_parts and f and PlanetSteps.guided():
			var near := _crew_parts_hint(p, f, true)
			if near != "":
				situation_kind = "part"
				return near
		if only_parts:
			# [clarity] Cubes covered, parts missing: the chips say how many, nothing said HOW to get
			# parts (a full autoplay stood 45 min on "Build a Haul Bug  parts 24 / 40"). The card says it.
			situation_kind = "part"
			return tr("Scoop electronics and metal to find Parts.")
		situation_price = true
		situation_kind = ""
		return ListDetail.short_text(price)
	situation_kind = "house"
	var bench_here: bool = field_bench() is Vector3 and str(step_target(current()).get("to", "")) == "bench"  # [v6pace]
	if far and needs_home() and not bench_here:
		situation_to = "home"
		if away_rocket() is Vector3:
			return tr("Go to the rocket on the pad. Home is first on its list.")  # [v6pace] a far base: fly home
		if _near_yard() > 0:
			return tr("Back to %s") % HubPlan.hub_name(PlanetSteps.planet(), _near_yard())
		return tr("Follow the amber marker home to the tall smoke.")
	situation_kind = "scoop"
	if f != null and _can_nudge_scoop(p.global_position):
		if Pace.liftable_near(f, p.global_position, EMPTY_R):
			_empty_t = 0.0
		else:
			_empty_t += dt
		if _empty_t >= EMPTY_S:
			return tr("Nothing to pick up here. Walk to more trash.")
	else:
		_empty_t = 0.0
	return ""


static func _rocket_busy(sites: OrbitSites) -> bool:
	return sites != null and ((sites.hop and sites.hop.flying) or (sites.picker and sites.picker.is_open))


## Landing pads are known before the yard machines stream in.
func _can_nudge_scoop(at: Vector3) -> bool:
	var home: Variant = home_pos()
	if home is Vector3 and OrbitUp.ground_dist(at, home) < 25.0:
		return false
	var sites := OrbitSites.of(world)
	# Crossing empty land during a hop must not build up the idle timer
	# and replace the destination on the first frame after touchdown.
	if _rocket_busy(sites) or (world != null and world.get("launching") == true):
		return false
	if sites and sites.purpose and sites.sm:
		var i := sites.purpose.site
		if i > 0 and i < sites.sm.sites.size() and OrbitUp.ground_dist(at, sites.sm.pad_xf(i).origin) < 25.0:
			return false
	var d := current()
	if d.get("trail", "") == "mail" and d.get("part", "") != "grove":
		return false  # at the wheel of the mail boat nobody looks for something to pick up
	return not d.has("_yard_price") and str(step_target(d).get("to", "")) in ["hex", ""]


# --- [journey] The walk to the next base --------------------------------------------------------

## The site of the hub a step names by its plan order (walk_to, far_pad), -1 without one.
func plan_site(order: int) -> int:
	var pid: String = PlanetCfg.current_or("verdance")
	for e: Dictionary in HubPlan.entries(pid):
		if int(e.get("order", 0)) == order:
			return int(e.get("site", -1))
	return -1


## A visit home for supplies can put Lumi back on the road after the
## first walk is complete. Keep its directions without replaying WREN or
## replacing the Windpump job. Once in a yard, local deliveries take over.
func _walk_site(def: Dictionary) -> int:
	if def.has("walk_to"):
		return plan_site(int(def.walk_to))
	var pad: bool = def.get("id") == "shuttle" and def.get("far_pad") == 2
	if not pad and def.get("id") != "hub_wake_2":
		return -1
	var sites := OrbitSites.of(world)
	if not sites or not sites.sm or sites.sm.planet_id != "verdance" or not sites.purpose \
			or sites.purpose.site > 0 or sites.rocket_unlocked():
		return -1
	var i := plan_site(2)
	if i <= 0 or i >= sites.sm.sites.size() or not HubPlan.seen(i) or value_of(def) >= target_of(def):
		return -1
	if pad and not GameState.can_afford_all(YardBuilds.def("shuttle").get("cost", {})):
		return -1
	return i


## Where the walk of step `def` ends (the base's rocket pad), else null.
func walk_point(def: Dictionary) -> Variant:
	var i := _walk_site(def)
	if i <= 0:
		return null
	if def.has("far_pad"):
		return far_pad_point(def)
	var os_ := OrbitSites.of(world)
	if os_ == null or os_.sm == null or i >= os_.sm.sites.size():
		return null
	return os_.sm.pad_xf(i).origin


## Metres along the ground from Lumi to the end of the walk (-1: no walk, or nothing to measure).
func walk_left_m(def: Dictionary) -> float:
	var at: Variant = walk_point(def)
	var p: Patch = _patch()
	if not (at is Vector3) or p == null:
		return -1.0
	return OrbitUp.ground_dist(p.global_position, at as Vector3)


## A save from before the coastal walk may already own a rocket. Use the
## same ship check as the marker, without rewriting the shared objective data.
const GARDEN_FLIGHT := "Fly to Garden Row"  # l10n
const GARDEN_RADIO := "Take your rocket to Garden Row. The Windpump has a spare lift coil."  # l10n


func _travel_step(def: Dictionary) -> Dictionary:
	# The local beam still offers cleaning. Keep the other option readable
	# after Juno's one-time flight invitation fades or a save is reloaded.
	if offers_survey_flight(def):
		var town := flight_destination(def)
		if not town.is_empty():
			var survey := def.duplicate()
			survey["desc"] = tr("Clean here or fly to %s to wake another base.") % town
			return survey
	if not def.has("walk_to") or def.get("id", "") != "hub_fly_2":
		return def
	var os_: OrbitSites = OrbitSites.of(world)
	if os_ == null or not os_.rocket_unlocked():
		if Bellford.crossing_due() and not Hub.rocket_built():
			return _bank_crew(Bellford.inst.crossing_task())
		return _depot_first(def)
	var flight := def.duplicate()
	flight["text"] = GARDEN_FLIGHT
	flight["short"] = GARDEN_FLIGHT
	flight["lines"] = [GARDEN_RADIO]
	flight.erase("walk_to")
	return flight


## [slowspots] "Clean the west bank" took 20 minutes for a player who had passed over the early crew
## tips, and its card never brought them back. After BANK_TIP_S on one bank the card offers the next
## robot the Bay can build (or says Parts are what is missing). A robot already ordered shows its
## clock, then the way to the Bay. The beam stays on the cleaning except for a finished robot.
const BANK_TIP_S: float = 150.0
const BANK_ORDER_S: float = 20.0  # the bank's own first line comes before the robot's clock
var _bank_t: float = 0.0

func _bank_crew(task: Dictionary) -> Dictionary:
	var fleet := world.get("fleet") as SphereFleet if world else null
	if task.get("bank", "") not in ["west", "east"] or fleet == null or _bank_t < BANK_ORDER_S or not BotBay.built():
		return task
	var order: Dictionary = fleet.bay_orders().get("0", {})
	if not order.is_empty() and Economy.robots.has(order.get("type")):
		var status := _order_card({}, order, "0")
		if status.has("_assembly"):
			task["_launch_work"] = {"cue": "assembling", "why": status.text + "  ·  " + tr("Keep cleaning.")}
		else:
			task["_launch_work"] = {"cue": "release", "why": status.desc, "bay": "build_" + str(order.type), "site": "0"}
	elif not _depot_price().is_empty():
		task["_launch_work"] = {"bench": "hub_level", "upgrade_cost": _depot_price(), "why": tr(DEPOT_LINE)}
	elif _bank_t >= BANK_TIP_S:
		var model := "haulbug" if fleet.crew_size("haul") == 0 and fleet.crew_size("clean") > 0 else "scoopie"
		var price := {"cubes": fleet.build_cost(model).to_float(), "parts": fleet.build_parts(model).to_float()}
		var kept: Dictionary = {} if Bellford.bridge_fixed() else Bellford.inst.cost()
		if fleet.can_build(model) and LaunchJobs.spare(kept, price):
			task["_launch_work"] = {"bay": "build_" + model, "upgrade_cost": price,
				"why": tr("A Haul Bug from the Bot Bay can carry your bales too.") if model == "haulbug" \
					else tr("Add a Scoopie at the %s Bot Bay.") % HubPlan.hub_name("verdance", 0)}
		elif task.bank == "west" and parts_only_short(price):
			task["_launch_work"] = {"cue": "parts", "why": tr("Find Parts in trash on the west bank.")}
	if task.has("_launch_work"):
		task["desc"] = task["_launch_work"]["why"]
	return task


## [late] From the bridge to Garden Row nothing was bought for 8 to 15 minutes in every logged full
## game, with the Depot's price in the purse for much of it: its own step only comes three bases later. Once
## the bridge is open the card offers it while it can be paid, on the east bank and before the long
## walk (the yard is on the way): before the walk the beam goes to the workbench, on the east bank it
## stays on the cleaning. The step ticks itself off later.
## Under "Clean the east bank" it is an extra, so it says what he can do and not where to click.
const DEPOT_LINE := "At the workbench you can now build Landing Yard's Depot."  # l10n
## Under the title "Walk to Garden Row" the line above read like another step's.
const DEPOT_FIRST := "You can build Landing Yard's Depot at the workbench before you go."  # l10n
const DEPOT_NEAR_M: float = 260.0  # of the workbench: past that the walk has begun
const DEPOT_EAST_M: float = 450.0  # across the Wend: 260 m lies at the bridge's far end, where the words came and went

func _depot_price() -> Dictionary:
	var hub := world.get("hub") as Hub if world else null
	if hub == null or hub.level != 2 or not Bellford.active() or not Bellford.bridge_fixed() or not Camp.bench_ok():
		return {}
	var price: Dictionary = hub.level_def(3).get("cost", {})
	return price if not price.is_empty() and GameState.can_afford_all(price) else {}


func _depot_first(def: Dictionary) -> Dictionary:
	if value_of(def) >= target_of(def) or _depot_price().is_empty():
		return def
	var pilot := world.get("patch") as Node3D
	var bench: Variant = _bench_pos()
	if pilot == null or not bench is Vector3:
		return def
	if pilot.global_position.distance_to(bench) > (DEPOT_EAST_M if Bellford.on_east(pilot.global_position) else DEPOT_NEAR_M):
		return def
	var out := def.duplicate()
	out["desc"] = tr(DEPOT_FIRST)
	out["_depot_row"] = true
	return out


## How long the bank or the optional stop has been on the card (play time only).
func _tip_tick(dt: float, def: Dictionary) -> void:
	if def.get("type", "") != "river":
		_bank_t = 0.0
	elif not _nudge_paused():
		_bank_t += dt
	var cue: String = def.get("_launch_work", {}).get("cue", "")
	if cue in ["vision", "keepsake"] and not _nudge_paused():
		_break_t[cue] = float(_break_t.get(cue, 0.0)) + dt


## Whether step `def` is a walk now: it has walk_to, is not done, and no rocket stands (a save from
## before the walk built its rocket at home: that one flies, as it did).
func walking(def: Dictionary) -> bool:
	if not def.has("walk_to") or value_of(def) >= target_of(def):
		return false
	var os_: OrbitSites = OrbitSites.of(world) if world else null
	return os_ == null or not os_.rocket_unlocked()


## The name of the base the current step walks to ("" when the step is not a walk, or it is done).
func walk_name(def: Dictionary) -> String:
	if def.has("walk_to") and not walking(def):
		return ""
	var i := _walk_site(def)
	return HubPlan.hub_name(PlanetCfg.current_or("verdance"), i) if i > 0 else ""


## The marked rocket spot on the far pad a build step names (far_pad), else null.
func far_pad_point(def: Dictionary) -> Variant:
	if not def.has("far_pad"):
		return null
	var fy: FarYard = FarYard.of(world) if world else null
	var i: int = plan_site(int(def.get("far_pad", -1)))
	if i <= 0:
		return null
	if fy:
		var e: Variant = fy.spot_point(i, FarYard.ROCKET)
		if e is Vector3:
			return e
	var os_: OrbitSites = OrbitSites.of(world) if world else null
	return os_.sm.pad_xf(i).origin if os_ and os_.sm and i < os_.sm.sites.size() else null


func _rocket_pad_label(def: Dictionary) -> String:
	var site := plan_site(int(def.far_pad))
	if site <= 0:
		return ""
	var place := HubPlan.hub_name(PlanetCfg.current_or("verdance"), site)
	var at: Variant = far_pad_point(def)
	return _pad_range(place, at, 4.0) if at is Vector3 else place


func _pad_range(place: String, at: Vector3, radius: float) -> String:
	var p := _patch()
	if p == null:
		return place
	var left := OrbitUp.ground_dist(p.global_position, at)
	if left < radius:
		return place  # the interaction prompt takes over here
	var distance := dist_text(left) if left >= 100.0 else tr("%d m") % roundi(left)
	return place + "  ·  " + distance


## Compare just the home crew's own sales and completed blocks. Continue
## starts a fresh sample so work done before leaving never earns a report.
var _exploration_hint_for := ""


## On the long walk, five nearby finds used to ask Lumi to turn away from
## the same destination. Teach both lights once. Interaction and rewards
## still work at every stop, even if the player passes the first one.
func discovery_hint(usual: String) -> String:
	var def := current()
	if not walking(def):
		return usual
	var destination := walk_name(def)
	if destination.is_empty():
		return usual
	if _exploration_hint_for == destination:
		return ""
	_exploration_hint_for = destination
	return tr("Follow the gold light to %s. Other lights are optional.") % destination


var _walk_start := Vector2(-1.0, -1.0)


func _walk_crew() -> SphereCrew:
	var fleet := world.get("fleet") as SphereFleet if world else null
	return fleet.crew if fleet and fleet.crew and fleet.crew.hub_cell >= 0 else null


func _walk_work() -> Vector2:
	var crew := _walk_crew()
	if not crew:
		return Vector2(-1.0, -1.0)
	var work: Dictionary = crew.hub_log.get(crew.hub_cell, {})
	return Vector2(float(work.get("cubes", 0)), float(work.get("cells", 0)))


## WREN checks in halfway and once more when the sea comes into view.
func _walk_beats(def: Dictionary) -> void:
	if not walking(def):
		return
	var left: float = walk_left_m(def)
	var whole: float = float(GameState.flags.get("walk_from_m", -1.0))
	var w: Wren = _wren()
	if left < 0.0 or whole <= 0.0 or w == null or not w.awake():
		return
	var half := "walk_half_%d" % int(def.walk_to)
	if left < float(JourneyGround.cfg().get("sea_seen_m", 420.0)):
		Once.take(half)  # A late Continue at the shore has passed the halfway point.
		if Once.take("walk_sea_%d" % int(def.walk_to)):
			w.say("walk_sea", 1.0, true)
		return
	if _walk_start.x < 0.0:
		_walk_start = _walk_work()
	if left < whole * 0.5 and Once.take(half):
		var work := _walk_work()
		if _walk_start.x >= 0.0 and work.x > _walk_start.x:
			w.speak(tr("Halfway, Lumi. Your crew burned a load back home."), w.stage())
		elif _walk_start.y >= 0.0 and work.y > _walk_start.y:
			w.say("walk_half", 1.0, true)
		else:
			w.speak(tr("Halfway, Lumi. I can still hear you."), w.stage())


## "1.4 km" / "350 m": a distance as the card shows it.
static func dist_text(m: float) -> String:
	if m >= 1000.0:
		return TranslationServer.translate("%.1f km") % (m / 1000.0)
	return TranslationServer.translate("%d m") % int(roundf(m / 10.0) * 10.0)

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
## Also explains the part detector's signal the first time it matters.
## Persisted in GameState.flags: objective_step, onboard_brief, signal_explained.

signal changed(index: int)
signal completed(index: int)
## [clarity] The calm nudge: the step stood still for NUDGE_S of play. The card unfolds its why
## line again (ui/objective_card.gd) and the beam swells once. No toast, no sound, no WREN.
signal nudged

const PATH: String = "res://data/objectives.json"
const REFRESH_S: float = 0.25
## The card waits this long after a completion before the next objective slides in.
const NEXT_DELAY_S: float = 1.5
## The last pieces of a target hex get the amber pointer once this much is clean.
const POINT_AT: float = 0.7

var world: Node
var chain: Array = []
var brief_lines: Array = []
var wren_brief: Array = []  ## [v2guide] WREN's briefing once the tower carries her
var step: int = 0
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
	var cfg: Dictionary = Economy.read_json(PATH)
	chain = PlanetSteps.objectives(cfg.get("objectives", []))  # [v7planet] a planet's own hub steps (story/planet_steps.gd); Verdance's as they are
	step = int(GameState.flags.get("objective_step", 0))
	_bellford_steps()  # [flow] before the chain is cut to the save's flow
	chain = flow_chain(chain, walk_flow(), PlanetSteps.planet())
	brief_lines = (cfg.get("brief", {}) as Dictionary).get("lines", [])
	wren_brief = (cfg.get("wren_brief", {}) as Dictionary).get("lines", [])  # [v2guide]
	step = int(GameState.flags.get("objective_step", 0))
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
	if DevHooks.has("objective"):  # dev: jump to objective N (shots)
		step = clampi(int(DevHooks.get_f("objective", 0.0)), 0, chain.size())
		GameState.flags["objective_step"] = step
		GameState.flags["onboard_brief"] = true
		GameState.flags["tutorial_step"] = Tutorial.STEPS.size()  # [v1guide] past the checklist: the waypoint shows
	if DevHooks.has("near-part"):  # dev: start a few metres from a buried part (signal shots)
		_dev_near_part.call_deferred()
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
		var intro: Variant = world.get("intro") if world else null
		if intro is Intro and (intro as Intro).should_play():
			# [intro3] The intro plays the brief at the crash itself; afterwards only the card shows
			# (or the brief plays here if the intro was skipped before it).
			(intro as Intro).finished.connect(func() -> void:
				if (intro as Intro).brief_played:
					_reveal()
				else:
					_brief_after(1.2))
		else:
			_brief_after(2.0)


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
	GameState.flags["objectives_bellford"] = true  # [flow] and the river city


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
	GameState.flags["objectives_bellford"] = true  # [flow] river city included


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
	GameState.flags["objective_step"] = step
	GameState.flags["objectives_bellford"] = true  # [flow] mapped onto today's chain, river city included


## [flow] Lucas, 8 Dec: the start city is Bellford, split by the river Wend. After base2 the card asks
## for the near bank, the bridge and both banks; the rocket is built on the home pad and its first
## flight crashes at Garden Row (it was: walk to Garden Row, build the rocket there). The chain as it
## was on the main line before this (ORDER_JOURNEY). A save still at base2 or before goes on in the
## new order (remapped by id); a save already past base2 keeps the walk (flags.walk_flow: the chain
## is cut back to it by flow_chain, the rocket is still built on Garden Row's pad).
const ORDER_JOURNEY: Array[String] = ["dump3", "compartment", "baler", "power", "tower", "glim", "hex", "bench2", "robot",
	"hex3", "robot2", "hex10", "haul", "base2", "hub_fly_2", "hub_wake_2", "shuttle", "hub_fly_3", "hub_wake_3", "tower2",
	"research1", "hex20", "rocket_tier_2", "base3", "hub_fly_4", "hub_wake_4"]


func _bellford_steps() -> void:
	if GameState.flags.has("objectives_bellford"):
		return
	var now: Array[String] = []
	for d: Variant in chain:
		now.append(str((d as Dictionary).get("id", "")))
	if not now.has("bank_west"):
		return  # another planet's own chain: decided when the save is next on Verdance
	GameState.flags["objectives_bellford"] = true
	if not GameState.flags.has("objective_step"):
		return  # a new game
	if not GameState.flags.has("objectives_journey"):
		return  # an older save: the older migrations map it straight onto today's chain
	if step > ORDER_JOURNEY.find("base2"):
		GameState.flags["walk_flow"] = true
		return
	step = remap_step(step, ORDER_JOURNEY, now)
	GameState.flags["objective_step"] = step


## [flow] Whether this save plays the old walk to Garden Row (see _bellford_steps).
static func walk_flow() -> bool:
	return bool(GameState.flags.get("walk_flow", false))


## [flow] The chain for a save: on the old walk, steps marked flow "bellford" are left out and each
## step's walk_flow fields are put back (hub_fly_2 the walk, the rocket on Garden Row's pad after
## its wake); off Verdance the river city's steps are left out too (no Wend there).
static func flow_chain(src: Array, walk: bool, planet_id: String) -> Array:
	var out: Array = []
	for d: Variant in src:
		if not (d is Dictionary):
			out.append(d)
			continue
		var def: Dictionary = d
		if str(def.get("flow", "")) == "bellford" and (walk or planet_id != "verdance"):
			continue
		if walk and def.get("walk_flow") is Dictionary:
			def = def.duplicate(true)
			def.merge(def["walk_flow"] as Dictionary, true)
			for k: Variant in def.get("_drop", []):  # fields the walk never had (the launch's desc)
				def.erase(k)
			def.erase("_drop")
			def.erase("crash")
			def.erase("walk_flow")
		elif not walk and planet_id != "verdance" and def.has("crash"):
			def = def.duplicate(true)
			def.erase("crash")
		out.append(def)
	if walk:  # the rocket after Garden Row's wake, as on the walk
		var ids: Array[String] = []
		for d2: Variant in out:
			ids.append(str((d2 as Dictionary).get("id", "")) if d2 is Dictionary else "")
		var si: int = ids.find("shuttle")
		var wi: int = ids.find("hub_wake_2")
		if si >= 0 and wi > si:
			var sd: Variant = out[si]
			out.remove_at(si)
			out.insert(wi, sd)
	return out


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
	while step < chain.size() and value_of(chain[step]) >= target_of(chain[step]):
		step += 1
	GameState.flags["objective_step"] = step
	_see_chapters(_chapter_here())


func _brief_after(delay: float) -> void:
	if not is_inside_tree():
		return
	get_tree().create_timer(delay).timeout.connect(_play_brief)


## WREN's plan, then the card. The card shows when her last line starts (or after a while).
func _play_brief() -> void:
	if revealed:
		return
	GameState.flags["onboard_brief"] = true
	var w: Wren = _wren()
	if w == null or brief_lines.is_empty():
		_reveal()
		return
	var last: String = tr(str(brief_lines[-1]))
	# [intro3] Not CONNECT_ONE_SHOT: that dropped the handler on the first line, so the card only
	# came after the 30 s fallback.
	var on_line := func(text: String, _st: int) -> void:
		if text == last:
			_reveal()
	w.line_started.connect(on_line)
	changed.connect(func(_s: int) -> void:
		if w.line_started.is_connected(on_line):
			w.line_started.disconnect(on_line), CONNECT_ONE_SHOT)
	for l: Variant in brief_lines:
		w.speak(tr(str(l)), 0, true)  # her last message: crackly (stage 0), and it gets through
	get_tree().create_timer(30.0).timeout.connect(_reveal)


func _reveal() -> void:
	if revealed:
		return
	revealed = true
	_catch_up()
	changed.emit(step)


func _wren() -> Wren:
	var w: Variant = world.get("wren") if world else null
	return w as Wren if w is Wren else null


# --- State ------------------------------------------------------------------------------------

func done() -> bool:
	return step >= chain.size() and _goal_index() < 0


# --- [v1guide] One goal timeline ---------------------------------------------------------------
# Owner 2026-11-08: ONE list of goals. The story objectives come first; after them the goal chain
# (data/goals.json) continues on the same card, one step at a time. Goals that already hold when a
# step finishes are folded into it (their rewards paid with it), so nothing completes on its own
# in the background.

func goals() -> Goals:
	return world.get("goals") as Goals if world else null


## The goal chain index on the card once the story objectives are done (-1: none / not yet).
func _goal_index() -> int:
	var g: Goals = goals()
	if g == null or step < chain.size():
		return -1
	var c: Array[int] = g.current()
	return c[0] if not c.is_empty() else -1


## A position on the timeline that changes with every finished step (the card's fade key).
func position() -> int:
	var g: Goals = goals()
	return step + (g.done_count() if g else 0) + (ENDING_POS if _ending_now() else 0)


## [end] The last step: the ending is on offer and WREN has called Lumi home (Homeward.ending_open,
## flags.ending_called: six stations awake, the end card not yet closed), so the card says "Go
## home" (data/homeward.json closed.home_step) whatever else is left, with the beam on the home
## base. A goal that already holds finishes first (the sixth station's own "Wake base 6 of 6").
## The step never completes by itself: the finale and the end card take over when Lumi is there
## (systems/homeward_director.gd "The ending"), and then the goal chain comes back.
const ENDING_POS: int = 100000
var _ending_was: bool = false
func _ending_now() -> bool:
	if not GameState.flags.get("ending_called", false) or GameState.flags.get("bloom_finale_seen", false) or not Homeward.ending_open():
		return false  # (the flags first: this runs every frame for the card)
	var gi: int = _goal_index()
	return gi < 0 or goals().value_of(gi) < goals().target_of(gi)


static func ending_step() -> Dictionary:
	var hs: Dictionary = Homeward.closed_cfg().get("home_step", {})
	return {"id": "ending_home", "type": "ending", "_ending": true, "text": str(hs.get("text", "")), "desc": str(hs.get("desc", ""))}


## Quietly completes every goal that already holds; "" or "  +N cubes" for the notice.
func _fold_goals() -> String:
	var g: Goals = goals()
	if g == null:
		return ""
	var r: Dictionary = g.absorb()
	var txt: String = GoalsPanel.reward_text(r, 1.0) if not r.is_empty() else ""
	return ("    " + txt) if txt != "" else ""


## The step on the card ({} when there is none: not revealed yet, or all done). A goal step is a
## copy of its goals.json entry with "_goal" (its index) and its reward as the why line.
func current() -> Dictionary:
	if not revealed:
		return {}
	if _ending_now():  # [end]
		return ending_step()
	if step < chain.size():
		var fd: Dictionary = _far_step(chain[step])
		if not fd.is_empty():  # [v13goals] at the far base: the card says what to do there now
			var dd: Dictionary = (chain[step] as Dictionary).duplicate()
			dd["desc"] = fd["text"]
			return dd
		return chain[step]
	var gi: int = _goal_index()
	if gi < 0:
		return {}
	var g: Goals = goals()
	var d: Dictionary = (g.chain[gi] as Dictionary).duplicate()
	d["_goal"] = gi
	var rw: String = GoalsPanel.reward_text(g.reward_of(gi), 1.0)
	d["desc"] = (tr("Reward: %s") % rw) if rw != "" else ""
	var why: String = goal_reason(d)  # [v6story] the in-world reason first, then the reward
	if why != "":
		d["desc"] = TranslationServer.translate(why) + ("\n" + str(d["desc"]) if str(d["desc"]) != "" else "")
	return d


## [v6story] Owner item 60: every goal says why. The English reason line for a goals.json entry
## (data/story_reasons.json goal_reasons): by id, else by kind ("type:key"), else by type, else the default.
static var _reasons: Dictionary = {}
static func goal_reason(g: Dictionary) -> String:
	if _reasons.is_empty():
		_reasons = (Economy.read_json("res://data/story_reasons.json") as Dictionary).get("goal_reasons", {})
	var by_id: Dictionary = _reasons.get("by_id", {})
	var by_kind: Dictionary = _reasons.get("by_kind", {})
	var by_type: Dictionary = _reasons.get("by_type", {})
	var typ: String = str(g.get("type", "stat"))
	var kind: String = "%s:%s" % [typ, str(g.get("key", ""))]
	if by_id.has(str(g.get("id", ""))):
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
	if str(def.get("type", "")) == "bank" and Bellford.river_here():  # [flow] data/bellford.json's own shares
		return Bellford.bank_goal(str(def.get("key", "both")))
	return float(def.get("target", 1))


func value_of(def: Dictionary) -> float:
	if def.has("_goal") and goals():
		return goals().value_of(int(def["_goal"]))
	var key: String = str(def.get("key", ""))
	match str(def.get("type", "stat")):
		"stat":
			var v: Variant = GameState.stats.get(key, 0.0)
			return float(v) if (v is float or v is int) else 0.0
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
			if key.begins_with("bellford_") and not Bellford.river_here():
				return 1.0  # [flow] a globe with no Wend: nothing to cross
			return 1.0 if GameState.flags.get(key, false) else 0.0
		"bank":  # [flow] a Bellford bank's cleaned share (west, east, both = the lower)
			if not Bellford.river_here():
				return target_of(def)
			if key == "both" and GameState.flags.get(Bellford.FLAG_BANKS, false):
				return target_of(def)  # both reached the goal once: it stays done
			return Bellford.bank_value(key)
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
static func texts(def: Dictionary) -> Array[String]:
	var why: String = step_why(def)
	var wf: String = str(def.get("wait_flag", ""))
	if wf != "" and not GameState.flags.get(wf, false) and def.has("hint"):
		why = str(def["hint"])
	if bench_short(def) and def.has("hint"):  # [v9b] the tab it needs isn't on the bench yet
		why = str(def["hint"])
	return [TranslationServer.translate(str(def.get("text", ""))), glyphs(TranslationServer.translate(why))]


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
		var g: String = "[%s]" % Settings.glyph(act)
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


func progress() -> Array:
	var def: Dictionary = current()
	if def.is_empty() or def.has("_ending"):  # [end] "Go home" counts nothing
		return [-1.0, ""]
	if walking(def):  # [journey] the way to the next base, counted down
		var left: float = walk_left_m(def)
		if left >= 0.0:
			var whole: float = maxf(float(GameState.flags.get("walk_from_m", left)), left)
			GameState.flags["walk_from_m"] = whole
			return [clampf(1.0 - left / maxf(whole, 1.0), 0.0, 1.0), dist_text(left)]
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
		return [float(fh) / float(fn), "%d / %d" % [fh, fn]]
	var tgt: float = target_of(def)
	var v: float = minf(value_of(def), tgt)
	if v < tgt and str(def.get("type", "")) in ["stat", "robot", "hub_level", "upgrade", "tower", "flag", "build"]:
		# [v6pace] Saving up for the step's price: cubes toward it, a number that goes up (owner: a
		# visible goal with a number at all times). Once it's covered, the step's own count again.
		var pc: Dictionary = _step_price()
		var need_c: float = float(pc.get("cubes", 0.0))
		var have_c: float = GameState.get_currency("cubes").to_float()
		if need_c > 0.0 and have_c < need_c:
			return [have_c / need_c, "%s / %s" % [Currencies.have_text(have_c), Settings.fmt(BigNum.from_float(need_c))]]
	if str(def.get("type", "")) == "core":
		return [v / maxf(tgt, 0.0001), "%d%%" % int(floor(v * 100.0))]
	if str(def.get("type", "")) == "bank":  # [flow] the bank's clean share toward its mark: "12% / 20%"
		return [v / maxf(tgt, 0.0001), "%d%% / %d%%" % [int(floor(v * 100.0)), int(round(tgt * 100.0))]]
	if str(def.get("type", "")) == "planet_pct":  # [missions] "17% / 21%": the HUD's own number toward the mark
		return [v / maxf(tgt, 0.0001), "%d%% / %d%%" % [int(floor(v * 100.0)), int(round(tgt * 100.0))]]
	if v < tgt and str(def.get("key", "")) in ORDINAL_KEYS and not _step_price().is_empty():
		# [v7play] One action left (wake this station, build this drive): its target is a station or tier
		# number, so "Wake station 6 of 6 [4 / 5]" and "Build the Mk V drive [0 / 5]" read wrong. Price covered: full bar, no count.
		return [1.0, ""]
	return [v / maxf(tgt, 0.0001), ("%d / %d" % [int(v), int(tgt)]) if tgt > 1.0 else ""]


## [v13goals] Far-bases helper: "Wake base N of 6" said nothing while its hexes were cleaned. On a
## wake step, standing at that far base before it is woken: {text, have, need} of the base's current
## step (HubPurpose.step_text: "Dig the landmark out. Clean hexes here: 3 / 8", the outpost, the
## wake and its price), else {}.
func _far_step(def: Dictionary) -> Dictionary:
	if str(def.get("key", "")) != "hubs_woken" or world == null:
		return {}
	var os_: OrbitSites = OrbitSites.of(world)
	if os_ == null or os_.purpose == null or os_.purpose.site <= 0 or HubPlan.woken(os_.purpose.site):
		return {}
	var hp: HubPurpose = os_.purpose
	var st: Dictionary = hp.current_step(hp.site)
	if st.is_empty():
		return {}
	var need: int = int(st.get("need", 0)) if str(st.get("do", "")) in ["clean", "outposts"] else 0
	var txt: String = hp.step_text(hp.site, st)
	if str(st.get("do", "")) == "clean":  # the count is the card's own: one plain line
		txt = tr("Clean the hexes round this base.")  # [guide] one sentence, two lines on the card; the wake line comes with the wake step
	return {"text": txt, "have": int(st.get("have", 0)), "need": need}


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

func _process(delta: float) -> void:
	if world == null:
		return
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
			waypoint.set_target(null if guide_off() else waypoint_target())
		return
	_explain_signal()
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
	if _hold <= 0.0 and _fold_front():  # [clarity] goals that already hold never come up on the card
		changed.emit(step)
	var def: Dictionary = current()
	if def.has("_ending") != _ending_was:  # [end] the last step came up, or the end card closed: the card follows
		_ending_was = def.has("_ending")
		changed.emit(step)
	_nudge_tick(REFRESH_S, def)
	var sf: String = str(def.get("sets_flag", ""))  # [v10pace] a step that opens something as it starts (the Shuttle build)
	if sf != "" and _hold <= 0.0 and not GameState.flags.get(sf, false):
		GameState.flags[sf] = true
	situation = situation_hint(REFRESH_S)  # [v3clear]
	_walk_beats(def)  # [journey]
	waypoint.set_target(null if guide_off() else waypoint_target())
	if def.is_empty() or _hold > 0.0:
		_set_hex(-1)
		return
	if def.has("_ending"):  # [end] nothing to count or outline: the beam and the director do the rest
		_set_hex(-1)
		return
	if value_of(def) >= target_of(def):
		complete()
		return
	if def.has("_goal"):
		_goal_seen = int(def["_goal"])  # it stood on the card unmet: finishing it is the player's doing
	if def.get("hex", false) or str(step_target(def).get("to", "")) == "hex":  # [v1guide] every step on dirty ground gets its hex
		_set_hex(_pick_hex())
		if DevHooks.has("objective-clean") and target_hex >= 0 and not _dev_cleaned:  # dev: part-clean it
			_dev_cleaned = true
			_dev_clean(clampf(DevHooks.get_f("objective-clean", 0.4), 0.0, 0.95))
	else:
		_set_hex(-1)


func complete() -> void:
	if done():
		return
	if step >= chain.size():
		_complete_goal()
		return
	var i: int = step
	var ch0: int = chapter()  # [chapters]
	step += 1
	GameState.flags["objective_step"] = step
	if DevHooks.has("autoplay"):  # pacing log
		print("[onboard] objective %s done at %.1f min" % [str(chain[i].get("id", "")), float(GameState.stats.get("time_played", 0.0)) / 60.0])
	_hold = NEXT_DELAY_S
	_set_hex(-1)
	_fold_goals()  # [v1guide] goals that already hold ride along (paid, without a word)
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
	if turn != "":
		last_notice = turn
		var hud: Variant = world.get("hud") if world else null
		if hud != null and (hud as Object).has_method("notify"):
			hud.call("notify", turn, "goal")
	completed.emit(i)
	if not done() and is_inside_tree():
		get_tree().create_timer(NEXT_DELAY_S).timeout.connect(func() -> void:
			changed.emit(step))  # [v2guide] WREN's line for the step: _narrate
	else:
		changed.emit(step)


## [v1guide] A goal step is done: pay it (Goals.complete), fold in the ones that already hold, and
## bring the next step after the beat.
func _complete_goal() -> void:
	var gi: int = _goal_index()
	var g: Goals = goals()
	if gi < 0 or g == null:
		return
	var text: String = tr(str(g.chain[gi].get("text", "")))
	var rw: String = GoalsPanel.reward_text(g.reward_of(gi), 1.0)
	var ch0: int = chapter()  # [chapters]
	g.complete(gi)
	_goal_seen = -1
	_fold_front()  # [clarity] the goals behind it that already hold: paid quietly, never shown as a row of "Goal complete"
	var folded: String = ""  # [v5play] a goal step pays itself only
	if DevHooks.has("autoplay"):
		print("[onboard] goal %s done at %.1f min" % [str(g.chain[gi].get("id", "")), float(GameState.stats.get("time_played", 0.0)) / 60.0])
	_hold = NEXT_DELAY_S
	_set_hex(-1)
	last_notice = Chapters.with_done(tr("Goal complete  ·  %s") % text + (("    " + rw) if rw != "" else "") + folded, _chapter_turn(ch0))  # [chapters]
	var hud: Variant = world.get("hud") if world else null
	if hud != null and (hud as Object).has_method("notify"):
		hud.call("notify", last_notice, "goal")
	completed.emit(step)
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
		var c: Array[int] = g.current()
		if c.is_empty() or c[0] == _goal_seen or g.value_of(c[0]) < g.target_of(c[0]):
			break
		if DevHooks.has("autoplay"):
			print("[onboard] goal %s folded in at %.1f min" % [str(g.chain[c[0]].get("id", "")), float(GameState.stats.get("time_played", 0.0)) / 60.0])
		g.complete(c[0])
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

var nudges: int = 0
var chimes: int = 0  ## finished steps that played their chime (tests)
var _nudge_t: float = 0.0
var _nudge_gap: float = 0.0
var _nudge_sig: String = ""


## What counts as doing something for the step: its place on the timeline, its count, and Lumi's
## own work (trash picked up, bales pressed and sold, the chest emptied, what he carries).
func nudge_signature(def: Dictionary) -> String:
	var p: Patch = _patch()
	var st: Dictionary = GameState.stats
	var load: int = int(p.compartment.fill) if p and p.compartment else 0
	var bales: int = p.carried.size() if p else 0
	return "%d|%s|%d|%d|%d|%d|%d|%d" % [position(), str(progress()[1]), int(st.get("junk_scooped", 0)), int(st.get("cubes_made", 0)),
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
	if _nudge_t >= NUDGE_S and _nudge_gap <= 0.0:
		_nudge_t = 0.0
		_nudge_gap = NUDGE_GAP_S
		nudges += 1
		if waypoint:
			waypoint.pulse()
		nudged.emit()


# --- The target hex -----------------------------------------------------------------------------

func _hex_ok(h: int) -> bool:
	var f: HexField = world.field
	# [v9c] A hex whose pieces aren't laid yet looked finishable to Pace.hex_clearable (no pieces, so
	# nothing too heavy): the card could outline a far hex a third full of junk over Lumi's lift.
	var mz: Variant = f.get("materialized")
	if mz is PackedByteArray and h >= 0 and h < (mz as PackedByteArray).size() and (mz as PackedByteArray)[h] == 0:
		return false
	if h >= 0 and not _bank_ok(h):
		return false
	return h >= 0 and h < f.hex_count() and not f.is_clean(h) and f.hex_hub[h] == 0 and not f.is_water(h) and not f.locked.has(h) and Pace.hex_clearable(f, h)  # [v2feel] clearable now


## [flow] On a bank step the hex to outline is on the bank still short (any hex otherwise).
var _bank_need: String = ""
var _bank_need_f: int = -1


func _bank_ok(h: int) -> bool:
	if _bank_need_f != Engine.get_process_frames():  # once a frame: hexes are judged in loops
		_bank_need_f = Engine.get_process_frames()
		_bank_need = ""
		if Bellford.active() and step < chain.size():
			var def: Dictionary = chain[step]
			if str(def.get("type", "")) == "bank":
				_bank_need = Bellford.bank_short(str(def.get("key", "both")))
	return _bank_need == "" or Bellford.cell_on(h, _bank_need)


## The hex to finish: kept while it is unfinished, so the outline doesn't flicker as Lumi walks.
## Moves to the hex Lumi is working on once that one is clearly further along, or when Lumi has
## wandered off; otherwise the most-cleared unfinished hex near him.
var _none_near: bool = false  # [v9c] _pick_hex looked 6 rings out and found no finishable hex


func _pick_hex() -> int:
	var f: HexField = world.field
	var p: Patch = world.patch
	if f == null or p == null:
		return -1
	var at: Vector3 = p.global_position
	var fh: int = p.focus_hex()
	var h: int = target_hex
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
						if dd < lay_d and not f.is_clean(hid) and f.hex_hub[hid] == 0 and not f.is_water(hid) and not f.locked.has(hid):
							lay_d = dd
							lay = hid
						continue
					if dd >= bd:  # [perf] only a nearer hex can win: test it (Pace.hex_clearable walks its pieces) only then
						continue
					if not _hex_ok(hid):
						continue
					bd = dd
					h = hid
				_none_near = h < 0 and lay < 0  # every hex round here is laid and none can be finished now
				if h < 0 and lay >= 0 and f.has_method("materialize_step"):
					f.call("materialize_step", lay, 2500)  # lay it a little each refresh: then it can be judged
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
		if f.is_clean(hid) or f.hex_hub[hid] != 0 or f.is_water(hid) or f.locked.has(hid):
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


## [v9d] The outlined hex's centre when it needs the beam too (far, or not on screen), else null.
func hex_beam() -> Variant:
	var p: Patch = world.get("patch") as Patch if world else null
	var f: HexField = world.get("field") as HexField if world else null
	if p == null or f == null:
		return null
	if target_hex < 0 or target_hex >= f.hex_count():  # nothing near to outline: beam to the nearest hex Lumi can finish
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
## in reach (picking up here needs no beam) or when there is none out to HEX_FAR_RINGS.
func trash_beam() -> Variant:
	var p: Patch = _patch()
	var f: HexField = world.get("field") as HexField if world else null
	if p == null or f == null:
		return null
	if Pace.liftable_near(f, p.global_position, EMPTY_R):
		_trash_h = -1
		_trash_t = -100000
		return null
	var now: int = Time.get_ticks_msec()
	if now - _trash_t < 2000:
		return f.hex_center(_trash_h) if _trash_h >= 0 else null
	_trash_t = now
	_trash_h = nearest_trash_hex(f, p.global_position, HEX_FAR_RINGS)
	return f.hex_center(_trash_h) if _trash_h >= 0 else null


## The nearest dirty land hex within `rings` of `at` that holds a piece Lumi can lift now (-1: none).
static func nearest_trash_hex(f: HexField, at: Vector3, rings: int) -> int:
	var best: int = -1
	var bd: float = INF
	var lay: int = -1  # the nearest dirty hex whose pieces aren't laid yet (far ground on the globe)
	var lay_d: float = INF
	var mz: Variant = f.get("materialized")
	for hid: int in f.hexes_near(at, rings):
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
	if lay >= 0 and lay_d < bd and f.has_method("materialize_step"):
		f.call("materialize_step", lay, 2500)  # nearer but not laid: judged on a later look
	return best if best >= 0 else lay  # dirty ground not laid yet is still a place with trash


func _set_hex(h: int) -> void:
	target_hex = h
	if h >= 0:
		_none_near = false
	if outline:
		outline.set_hex(h)


# --- Focus outline and waypoint ------------------------------------------------------------------

## The hex Lumi is standing in gets a soft laser border while it still has junk (not the
## objective's hex: that one has its own, brighter one).
func _update_focus() -> void:
	var p: Patch = world.get("patch") as Patch
	var f: HexField = world.get("field") as HexField
	if p == null or f == null or focus_outline == null:
		return
	var h: int = p.focus_hex()
	var ok: bool = h >= 0 and h < f.hex_count() and f.hex_hub[h] == 0 and not f.is_clean(h) and not f.is_water(h)
	focus_outline.set_hex(h if ok and h != target_hex else -1)


## [v1guide] Every step guides the player (owner 2026-11-08): where the beam and trail point, and
## which workbench row opens. {"to": "bench" | "depot" | "hex" | "place" | "", "pos": Vector3 or
## null, "row": [tab, row id] or []}. "hex" = the nearest dirty hex (outlined too).
const BENCH_STATS: Array[String] = ["upgrades_bought", "robots_built", "research_done", "builder_full_custom", "builder_parts_fitted",
	"decor_placed", "decor_kinds", "decor_charm_best", "greenhouses_built", "water_tanks", "heaters_placed", "drive_tier", "robots_retired", "radio_plays"]
## [v9d] Goal stats done at a yard build: the beam stands on it (they pointed at the bench before).
const YARD_STATS: Dictionary = {"radio_plays": "radio", "robots_retired": "nursery", "builder_parts_fitted": "locker", "builder_full_custom": "locker"}
const DEPOT_STATS: Array[String] = ["cubes_cashed", "junk_dumps"]
const HEX_STATS: Array[String] = ["hexes_cleaned", "junk_scooped", "cubes_made", "perfect_cubes", "hexes_restored", "hexes_thawed",
	"plants_planted", "plants_bloomed", "garden_stipend", "eggs_found", "cats_petted"]
## [clarity] Goal stats with no place to walk to (a cat, a perfect bale, clean air, curiosities,
## decorations set down in Garden Mode): no beam and no hex outline. They outlined a dirty hex or
## pointed at the bench, which said "clean this" / "buy here" for a goal that is neither; the
## card's why line says how.
## [beam] "Robots press N bales": the robots do it wherever they work; the beam stood on the scale.
const NO_PLACE_STATS: Array[String] = ["robot_bales", "cats_petted", "perfect_cubes", "air_filtered", "eggs_found", "decor_placed", "decor_kinds",
	"decor_charm_best", "heirloom_levels"]


func step_target(def: Dictionary) -> Dictionary:
	var out: Dictionary = {"to": "", "row": []}
	if def.is_empty():
		return out
	if def.has("_ending"):  # [end] home: the rocket from a far base, else the home base's tower
		var ar: Variant = away_rocket()
		return {"to": "place", "pos": ar if ar is Vector3 else HomewardDirector.ending_spot(world), "row": []}
	var p: Patch = world.get("patch") as Patch if world else null
	var key: String = str(def.get("key", ""))
	var typ: String = str(def.get("type", "stat"))
	var arc: Variant = _arc_beam(def, key)  # [v7play] station and drive steps: the rocket or the landmark
	if arc is Vector3:
		return _resolve({"to": "place", "pos": arc, "row": []})
	if arc is String:  # saving up for it: out to the junk
		return _resolve({"to": str(arc), "row": []})
	if not def.has("_goal"):  # the story objectives
		match str(def.get("id", "")):
			"dump3":  # a full-ish chest: to the bin; else out to the junk
				out["to"] = "bin" if p and p.compartment.fill >= p.capacity() * 0.5 else "hex"
			"compartment", "scoop_size", "baler":  # to the bench once affordable; else earn
				var aff: bool = GameState.can_afford("cubes", Economy.upgrade_cost(key))
				out = {"to": "bench" if aff else "hex", "row": ["patch", key]}
			"power":
				out["to"] = "depot" if p and not p.carried.is_empty() else "hex"
			"tower", "tower2":
				out["row"] = ["build", "signal_tower"] if SignalTower.tier() == 0 else ["patch", "hb_signal_tower"]
				var aff2: bool = GameState.can_afford_all(SignalTower.next_cost())
				out["to"] = "bench" if aff2 else ("depot" if p and not p.carried.is_empty() else "hex")
			"glim":  # [v4calm] item 43: the Repair Glim build once it's affordable; else earn
				var aff3: bool = GameState.can_afford_all(YardBuilds.def("glim").get("cost", {}))
				out = {"to": "bench" if aff3 else ("depot" if p and not p.carried.is_empty() else "hex"), "row": ["build", "glim"]}
			"hex", "hex2", "hex3", "hex10", "hex20":  # [v3clear] hex2, hex10, hex20 [v8bot] no "zone" step
				out["to"] = "hex"
			"bench2":  # [v10pace] the Bot Bay is a build of its own (Build tab)
				out = {"to": "bench" if BenchTiers.block_reason(world) == "" and GameState.can_afford_all(BenchTiers.next_cost()) else "hex", "row": ["build", "bot_bay"]}
			"robot", "robot2":
				out = {"to": "bench", "row": ["bots", ""]}
			"map":  # [v10pace] item 109: a key press, nothing to walk to
				out["to"] = ""
			"shuttle":  # [v10pace] to the bench once it can be paid; else earn
				out = {"to": "bench" if GameState.can_afford_all(YardBuilds.def("shuttle").get("cost", {})) else "hex", "row": ["build", "shuttle"]}
				var pad_at: Variant = far_pad_point(def)  # [journey] built on a far base's pad: its marked spot
				if pad_at is Vector3:
					out = {"to": "place", "pos": pad_at, "row": []} if GameState.can_afford_all(YardBuilds.def("shuttle").get("cost", {})) else {"to": "hex", "row": []}
			"bank_west", "banks":  # [flow] the bank still short: across the bridge first when it is the other one
				out["to"] = "hex"
				var need: String = Bellford.bank_short(key) if Bellford.active() else ""
				if need == "east" and p != null and not Bellford.on_east(p.global_position):
					var ends: Array[Vector3] = Bellford.bridge_ends()
					if not ends.is_empty():
						var v: Variant = Bellford.via(p.global_position, ends[1] + (ends[1] - ends[0]).normalized() * 20.0)
						out = {"to": "place", "pos": v if v is Vector3 else ends[1], "row": []}
				elif need == "west" and p != null and Bellford.on_east(p.global_position):
					var ends2: Array[Vector3] = Bellford.bridge_ends()
					if not ends2.is_empty():
						var v2: Variant = Bellford.via(p.global_position, ends2[0])
						out = {"to": "place", "pos": v2 if v2 is Vector3 else ends2[0], "row": []}
			"bridge":  # [flow] the repair spot once the Parts are there (and the near bank is clean), else earn
				var bf: Bellford = Bellford.inst if Bellford.active() else null
				if bf != null and GameState.can_afford_all(bf.cost()) and Bellford.share("west") >= bf.west_needed():
					out = {"to": "place", "pos": Bellford.repair_spot(), "row": []}
				else:
					out["to"] = "hex"
			"repair":  # [flow] the wreck once its parts and price are there; Garden Row's landmark before its wake
				var ar2: Variant = away_rocket()
				if CrashRocket.repair_blocker() == "" and ar2 is Vector3:
					out = {"to": "place", "pos": ar2, "row": []}
				else:
					out["to"] = "hex"
			"haul":  # [v4bots] waits for the Haul Bug plans (Research.check_story): clean meanwhile
				out = {"to": "bench", "row": ["bots", "build_haulbug"]} if Research.robot_unlocked("haulbug") else {"to": "hex", "row": []}
			"research1":  # [v3clear]
				out = {"to": "bench", "row": ["research", ""]}
				if bench_short(def):  # [v9b] the Research Desk first (the tab isn't there yet): its row; earn while short
					out = {"to": "bench" if GameState.can_afford_all(BenchTiers.next_cost()) else "hex", "row": ["patch", "bench_tier"]}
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
		"robot", "tier":
			out = {"to": "bench", "row": ["bots", ""]}
		"research":
			out = {"to": "bench", "row": ["research", key]}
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
			else:
				out["to"] = "hex"
		"stat":
			if key == "rocket_tier":  # [v9c] "Upgrade the rocket to Mk III": to the bench, on the rocket's row (no beam before)
				out = {"to": "bench", "row": ["patch", "rocket_tier"]}
			elif key in NO_PLACE_STATS:  # [clarity]
				out["to"] = ""
			elif key == "junk_dumps":  # [v2guide] the chest goes into the bin's body, not onto the scale
				out["to"] = "bin" if p and not p.compartment.is_empty() else "hex"
			elif key in GROW_STATS:  # [v9d]
				out = _grow_target(HexLevels.MAX_LEVEL)
			elif key in YARD_STATS and _yard_point(str(YARD_STATS[key])) is Vector3:  # [v9d] the radio, nursery and locker stand in the yard, not at the bench
				out = {"to": "place", "pos": _yard_point(str(YARD_STATS[key])), "row": []}
			elif key == "bales_recycled":  # [beam] at the Recycler's feed plate (it stood on the scale), else build one
				var stn: Stations = Stations.of(world)
				if stn and stn.recycler and stn.recycler.is_inside_tree():
					out = {"to": "place", "pos": stn.recycler.to_global(Recycler.PAD_LOCAL), "row": []}
				else:
					out = {"to": "bench", "row": ["build", "recycler"]}
			elif key in DEPOT_STATS:
				out["to"] = "depot" if key != "cubes_cashed" or (p and not p.carried.is_empty()) else "hex"
			elif key in BENCH_STATS:
				out = {"to": "bench", "row": ["research", ""] if key == "research_done" else (["bots", ""] if key == "robots_built" else [])}
			elif key == "shards_found":
				var sh: Variant = world.get("shards")
				var wp: Variant = (sh as ShardSystem).waypoint(p.global_position).get("pos", null) if sh is ShardSystem and p else null
				out = {"to": "place" if wp is Vector3 else "hex", "pos": wp, "row": []}
			# [v2guide] #37: no beam on parts (the detector's signal finds them)
			else:
				out["to"] = "hex"
		_:
			out["to"] = "hex"
	return _resolve(_earn_first(def, out))


## [beam] A step paid at the bench (or the Bot Bay) whose price can't be paid yet: the beam goes out
## to the junk to earn it, the bench row stays the step's (the card's chips say what is missing).
## "Rebuild the base to level 2", the rocket's Mk II and the goals' upgrades, base levels and robots
## pointed at the bench while it could only say no; the early steps already did this one by one.
func _earn_first(def: Dictionary, out: Dictionary) -> Dictionary:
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
	return at if at != Vector3.ZERO else null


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


## Where the purple beam points: the current step's target (null while the restart checklist runs:
## it has its own marker).
## [v2guide] One card, one beacon: while the restart checklist runs, its step is the card's text
## (ui/goals_panel.gd) and the beacon stands on that step's target.
func waypoint_target() -> Variant:
	if world == null or world.get("patch") == null:
		return null
	var tut: Tutorial = world.get("tutorial") as Tutorial
	if tut and not tut.done():  # #37: only places (bench, bin), never pieces
		var tt: Dictionary = tut.target()
		return tt.get("pos", null) if str(tt.get("kind", "")) in ["bench", "pad"] else null
	var sit: Array = situation_target()
	if not sit.is_empty():
		return sit[0]
	var stt: Dictionary = step_target(current())
	var pos: Variant = stt.get("pos", null)
	if pos == null and str(stt.get("to", "")) == "hex" and not (is_lost() and needs_home()):
		pos = hex_beam()  # [v9d] a cleaning step always points somewhere: the outlined hex, when far or off screen
		if pos == null:
			pos = trash_beam()  # [clarity] nothing to pick up round Lumi and no hex to finish: the nearest place with trash he can take
	if pos == null and is_lost() and needs_home():  # [v3clear] lost on the way home: the beam stands on home (a place, owner #37)
		pos = away_rocket() if away_rocket() is Vector3 else home_pos()  # [v6pace] from a far base home is a rocket hop
	return pos


## [beam] Owner, 8 Dec: the beam points only when there is a mission to walk to. Nothing to walk
## to while the rocket flies or is about to (its list open, the launch), while the finale, the
## credits or the end card are up: the beam stood in the sky through the flight and over the list.
## (Menus, the bench and the map: Waypoint itself hides through world.any_modal_open and the HUD.)
func guide_off() -> bool:
	if world == null:
		return true
	var os_: OrbitSites = OrbitSites.of(world)
	if os_ and ((os_.hop and os_.hop.flying) or (os_.picker and os_.picker.is_open)):
		return true
	if world.get("launching") == true or BloomFinale.playing:
		return true
	var hd: HomewardDirector = HomewardDirector.of(world)
	if hd and hd.tbc and hd.tbc.is_open:
		return true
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
			return [away_rocket() if away_rocket() is Vector3 else home_pos()]
		"bin", "depot":
			# [v10base] Every far base has its own bin and scale (FarYard): the line names them, so
			# the beam stands on them, not on the rocket home.
			var fy: FarYard = FarYard.of(world)
			var fi: int = fy.site() if fy else -1
			if fi > 0 and fy.depot(fi) != null and fy.depot(fi).is_inside_tree():
				return [fy.depot(fi).bin_world() if situation_to == "bin" else fy.depot(fi).global_position]
			if away_rocket() is Vector3:
				return [away_rocket()]
	return [_resolve({"to": situation_to, "row": []}).get("pos", null)]


## [v6pace] The field bench of the woken far base Lumi is at (it works like the home one), else null.
func field_bench() -> Variant:
	var os_: OrbitSites = OrbitSites.of(world) if world else null
	if os_ == null or os_.purpose == null:
		return null
	return os_.purpose.bench_point()


## [v6pace] The rocket's spot while Lumi is at another hub than home (the way home is a hop, not a
## walk), else null.
func away_rocket() -> Variant:
	var os_: OrbitSites = OrbitSites.of(world) if world else null
	if os_ == null or os_.purpose == null or os_.purpose.site <= 0 or os_.rocket_spot == null or not os_.rocket_spot.visible:
		return null
	return os_.rocket_spot.global_position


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
# Owner 2026-11-08 playtest 2 #34: once the signal tower carries her, WREN says who she is and the
# plan home (wren_brief), then gives one line (lines[0]) as each new story step starts. At most one
# line per step (flags.wren_steps), nothing while a modal is open (Wren holds its queue then too),
# and nothing before the tower (no backlog of step lines).

func _narrate() -> void:
	var w: Wren = _wren()
	if _hold > 0.0:
		return
	if w == null or not w.awake():
		_chapter_due = -1  # [chapters] she can't be heard yet: the card's label marks the new chapter alone
		return
	if world.has_method("any_modal_open") and bool(world.call("any_modal_open")):
		return
	if not GameState.flags.get("wren_briefed", false):
		GameState.flags["wren_briefed"] = true
		for l: Variant in wren_brief:
			w.speak(tr(str(l)), w.stage())
		return
	_say_chapter(w)  # [chapters] a new chapter's line comes before its first step's
	if step >= chain.size():
		return
	var def: Dictionary = chain[step]
	if value_of(def) >= target_of(def):  # finishing right now (the tower that woke her): no line
		return
	var said: Array = GameState.flags.get("wren_steps", [])
	var id: String = str(def.get("id", ""))
	if id in said:
		return
	said.append(id)
	GameState.flags["wren_steps"] = said
	if (def.get("lines", []) as Array).is_empty() and str(def.get("key", "")) in ["hubs_seen", "hubs_woken", "rocket_tier"]:
		return  # [v13goals] a station step's why is on the card already: WREN does not read it out again (the wake was a burst)
	var wf: String = str(def.get("wait_flag", ""))
	if wf != "" and not GameState.flags.get(wf, false):
		# [clarity] The step waits for plans that come by themselves (the Haul Bug's): the card says
		# "Keep cleaning. WREN is looking for Haul Bug plans." Her step line said "Build one at the
		# Bot Bay" in the same seconds, which can't be done yet. She says so when the plans arrive
		# (systems/research.gd), once.
		return
	var ls: Array = step_lines(def)
	if not ls.is_empty():
		# [v6story] dropped unsaid if the step is already done when her turn comes
		# [v10pace] a story beat (say_all: why Lumi flies on) speaks every line of the step
		for li: int in (ls.size() if bool(def.get("say_all", false)) else 1):
			w.speak(tr(str(ls[li])), w.stage(), false, func() -> bool:
				return step < chain.size() and str(chain[step].get("id", "")) == id)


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
	return Chapters.label(chapter())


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
	_chapter_due = -1
	var l: String = Chapters.line(c)
	if l != "":
		w.speak(tr(l), w.stage(), false, func() -> bool: return chapter() == c)


# --- [v1guide] How to make a bale -----------------------------------------------------------------

## Owner 2026-11-08 #21: after the Baler there was no word on how to make a bale.
static func bale_howto() -> String:
	return TranslationServer.translate("Baler fitted. Fill your chest, then press [%s] to make a bale.") % Settings.glyph("cube")


func _on_upgrade_bought(id: String, lv: int) -> void:
	if id != Pace.UP_BALER or lv < 1 or GameState.flags.get("bale_howto", false):
		return
	GameState.flags["bale_howto"] = true
	# [clarity] One instruction, said once. In the story's order the next card ("Sell 3 bales")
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
	if _bale_nag_t > 0.0 or not Pace.baler_unlocked() or int(GameState.stats.get("cubes_made", 0)) > 0:
		return
	var p: Patch = world.get("patch") as Patch
	if p == null or p.compartment == null or p.compartment.fill < p.capacity() * 0.95:
		return
	_bale_nag_t = 9.0
	_float_full(p, tr("Your chest is full. Press [%s] to make a bale.") % Settings.glyph("cube"))


## [clarity] Seconds until "Your chest is full" may float over Lumi again. The reminder above and
## situation_hint both floated it, on the same frame when the chest filled: two texts stacked.
const FULL_FLOAT_GAP_S: float = 8.0
var _full_float_t: float = 0.0
var full_floats: int = 0


## The one "chest is full" text over Lumi's head. False when one is still up.
func _float_full(p: Node3D, line: String) -> bool:
	if _full_float_t > 0.0:
		return false
	_full_float_t = FULL_FLOAT_GAP_S
	full_floats += 1
	Vfx.float_text(p.global_position + OrbitUp.up(p.global_position) * 2.0, line, Color(1.0, 0.86, 0.45), 0.55, 0.6)
	return true


# --- The part detector -------------------------------------------------------------------------

## The first time the detector picks up a buried part (after the restart checklist), WREN says
## what the beeping and the HUD's BURIED PART reading mean.
func _explain_signal() -> void:
	if GameState.flags.get("signal_explained", false):
		return
	var p: Patch = world.patch
	if p == null or p.detector == null or not PartDetector.active() or p.detector.target < 0 or p.detector.strength < 0.15:
		return
	GameState.flags["signal_explained"] = true
	var w: Wren = _wren()
	if w and w.awake():  # [qafix] WREN only gets through once a tower is up; otherwise the toast says it
		w.speak(tr("A robot part is buried nearby. Follow the BURIED PART reading. It beeps when you stand on it."), 1)  # [v4calm] the lamp is quiet now
	else:  # [qafix] QA P1 #2: one line, not WREN and a toast saying the same thing
		EventBus.toast.emit(tr("A robot part is buried nearby. Walk toward it. When it beeps, dig."), "hint")


# --- Dev ---------------------------------------------------------------------------------------

func _dev_clean(frac: float) -> void:
	var f: HexField = world.field
	var pids: PackedInt32Array = f.hex_pieces[target_hex]
	var n: int = int(pids.size() * frac)
	for k: int in n:
		if f.piece_alive[pids[k]] == 1 and world.has_method("collect_piece"):
			world.call("collect_piece", pids[k])


func _dev_near_part() -> void:
	var f: HexField = world.field
	var p: Patch = world.patch
	var best: int = -1
	var bd: float = INF
	for i: int in f.part_pos.size():
		if f.part_found[i] == 0:
			var d: float = f.part_pos[i].distance_to(p.global_position)
			if d < bd:
				bd = d
				best = i
	if best >= 0:
		var to: Vector3 = f.part_pos[best]
		var dir: Vector3 = (p.global_position - to) * Vector3(1, 0, 1)
		dir = dir.normalized() if dir.length() > 0.1 else Vector3.BACK
		p.global_position = Vector3(to.x, p.global_position.y, to.z) + dir * 6.0
		p.look_at(Vector3(to.x, p.global_position.y, to.z), Vector3.UP)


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
## [v10guide] Critic 5: the place the situation line names, so the beam, the trail and the card
## agree: "bin", "depot" (the scale), "bench", "home", or "" (the line names no place, e.g. "press
## the key for a bale": the beam stays on the step's own target).
var situation_to: String = ""
var _empty_t: float = 0.0
var _was_full: bool = false


func _patch() -> Patch:
	return world.get("patch") as Patch if world else null


func home_pos() -> Variant:
	var b: Variant = bin_point(world)
	return b if b is Vector3 else _bench_pos()


## Lumi has to get home for what comes next: a full chest, bales on his back, or a step at the base.
func needs_home() -> bool:
	var p: Patch = _patch()
	if p == null:
		return false
	if not p.carried.is_empty() or (p.compartment and p.compartment.fill >= p.capacity() * 0.98):
		return true
	var to: String = str(step_target(current()).get("to", ""))
	return to in ["bench", "bin", "depot"]


func is_lost() -> bool:
	var p: Patch = _patch()
	var h: Variant = home_pos()
	return p != null and h is Vector3 and OrbitUp.ground_dist(p.global_position, h) > LOST_M


## [v9d] The current step's price ({} when it has none): the objective card shows it as chips.
func step_price() -> Dictionary:
	return _step_price()


## The bench item the current step wants, when its price can't be paid yet: {cubes: n, ...}.
func _step_price() -> Dictionary:
	var def: Dictionary = current()
	if def.is_empty():
		return {}
	var typ: String = str(def.get("type", ""))
	var key: String = str(def.get("key", ""))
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
	# "Need N more parts" while the player saved up, only "Build tab" and the hex outline.
	if typ == "flag" and key == "glim_repaired" and not GameState.flags.get(key, false):
		return (YardBuilds.def("glim").get("cost", {}) as Dictionary).duplicate()
	if typ == "flag" and key == Bellford.FLAG_FIXED and Bellford.active() and not Bellford.bridge_fixed():  # [flow]
		return (Bellford.inst.cost() as Dictionary).duplicate()
	if typ == "flag" and key == CrashRocket.FLAG_REPAIRED and CrashRocket.wrecked():  # [flow] the patch
		return CrashRocket.repair_cost()
	if def.has("crash"):  # [flow] the first flight costs nothing
		return {}
	# [v5play] Base levels and robots cost cubes and parts: say what is still missing for them too
	# (the "Rebuild the base" steps gave no hint while the parts were short).
	if typ == "hub_level" and world != null and world.get("hub") is Hub:
		var hub: Hub = world.get("hub")
		if hub.level < int(def.get("target", 2)):
			return (hub.level_def(hub.level + 1).get("cost", {}) as Dictionary).duplicate()
	if typ == "stat" and world != null and value_of(def) < target_of(def):
		# [v9c] At a far station on its outpost step, the price to show is the outpost's repair (it
		# showed the wake's: "Need 42 more parts" while the outpost asked for 26).
		var os2: OrbitSites = OrbitSites.of(world) if key == "hubs_woken" else null
		if os2 and os2.purpose and os2.purpose.site > 0 and str(os2.purpose.current_step(os2.purpose.site).get("do", "")) == "outposts":
			var opm: Variant = world.get("outposts")
			if opm is Outposts and (opm as Outposts).hub_index == os2.purpose.site:
				return (opm as Outposts).repair_cost(0).duplicate()
		if os2 and os2.purpose and os2.purpose.site > 0:  # [v10base] its build step: the machine's price
			var bst: Dictionary = os2.purpose.current_step(os2.purpose.site)
			if str(bst.get("do", "")) == "build":
				return FarYard.cost(os2.purpose.planet, str(bst.get("id", "bench"))).duplicate()
			if str(bst.get("do", "")) == "robot" and world.get("fleet") is Fleet:  # the first robot the bay can build
				var fl2: Fleet = world.get("fleet") as Fleet
				for rid: String in Economy.robot_order:
					if Research.robot_unlocked(rid):
						return {"cubes": fl2.build_cost(rid).to_float(), "parts": fl2.build_parts(rid).to_float()}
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
	elif key == "hubs_seen" or sid.begins_with("hub_fly_") or key == "drive_tier":
		kind = "rocket"
	if kind == "":
		return null
	var os_: OrbitSites = OrbitSites.of(world) if world else null
	if os_ == null or os_.purpose == null:
		return null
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
		if st == "outposts":
			var op: Variant = os_.purpose.outpost_target()
			return op if op is Vector3 else "hex"
		if st == "build" or st == "robot":  # [v10base] the base's marked build spot (its price is the card's), then its Bot Bay
			var bt: Variant = os_.purpose.build_target()
			return bt if bt is Vector3 else "hex"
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
	if key == "hubs_seen":  # the flight is free: the wake's price shows on the wake step, where it is paid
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


func situation_hint(dt: float = 0.0) -> String:
	situation_price = false
	situation_to = ""
	var p: Patch = _patch()
	if p == null or p.compartment == null:
		return ""
	var f: HexField = world.get("field") as HexField
	var cap: float = p.capacity()
	var full: bool = p.compartment.fill >= cap * 0.98 and cap > 0.0
	var press: bool = Pace.baler_unlocked() and not Pace.dump_allowed()
	var full_line: String = (tr("Your chest is full. Press [%s] to make a bale.") % Settings.glyph("cube")) if press \
		else tr("Your chest is full. Bring it to the bin.")
	if full and not _was_full:  # the moment it fills: say it over Lumi too, with a sound
		_bale_nag_t = maxf(_bale_nag_t, 9.0)
		if _float_full(p, full_line):
			Audio.play("ding", 0.8, -8.0)
	_was_full = full
	var far: bool = is_lost()
	# [v9a] Goal audit (clarity read-through): on a step with a price (Glim, the Bot Bay, the first
	# robot, a base level) the line flipped every few seconds between "Need N more cubes" and the
	# chest / bale line as Lumi worked. The price is what blocks the step: it wins. (Lumi still
	# hears "Your chest is full" over his head the moment it fills.)
	# [v9d] The objective card shows the price as cost chips (never as this sentence), so the chest /
	# bale line can take the hint slot without flipping; the price sentence is the last resort.
	situation_kind = "lock"
	# [main] Aiming at a piece that is too heavy is the thing in front of the player right now: for
	# those few seconds it comes before the step's price (v9b's "Needs Lift N" met v9a's price rule).
	if Time.get_ticks_msec() - Pace.heavy_at < HEAVY_MS and Pace.heavy_at > 0:
		situation_to = "bench"
		return Pace.heavy_line() if Pace.heavy_need > 0 else tr("Too heavy. Buy Lift Strength at the workbench.")  # [v9b] which Lift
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
		if far and not press:
			return tr("Your chest is full. Follow the beam to this base's bin.") if far_base else tr("Your chest is full. Head home: the bin is under the tall smoke.")
		return full_line
	situation_kind = "bale"
	if not p.carried.is_empty():
		if far_base:
			situation_to = "depot"
			return tr("Carry your bale to this base's scale by its bin.")
		if far:
			situation_to = "depot"
			return tr("Carry your bale home: the scale is under the tall smoke.")
		# At home the line and its beam are a lesson, not a refrain: after BALE_LINE_SALES bales
		# sold the player knows where the scale is, and the card and the beam stay on the step
		# (they flipped to the scale on every bale for the whole game: 4 beam moves a minute).
		if float(GameState.stats.get("cubes_cashed", 0.0)) < BALE_LINE_SALES:
			situation_to = "depot"
			return tr("Carry your bale to the scale by the bin.")
		situation_kind = ""
	# [v9c] At a far station with no hex the card can outline (none finishable with this Lift): say so.
	if target_hex < 0 and _none_near and str(step_target(current()).get("to", "")) == "hex" and Pace.lift_class() < Pace.SIZE_LARGE \
			and (field_bench() is Vector3 or away_rocket() is Vector3) and _hold <= 0.0:
		situation_kind = "lock"
		situation_to = "bench"
		return tr("Too heavy. Buy Lift Strength at the workbench.")
	if short:
		if parts_only_short(price):
			# [clarity] Cubes covered, parts missing: the chips say how many, nothing said HOW to get
			# parts (a full autoplay stood 45 min on "Build a Haul Bug  parts 24 / 40"). The card says it.
			situation_kind = "part"
			return tr("Dig up parts, or find them in trash.")
		situation_price = true
		situation_kind = ""
		return ListDetail.short_text(price)
	situation_kind = "house"
	var bench_here: bool = field_bench() is Vector3 and str(step_target(current()).get("to", "")) == "bench"  # [v6pace]
	if far and needs_home() and not bench_here:
		situation_to = "home"
		if away_rocket() is Vector3:
			return tr("The rocket waits on the pad. Home is first on its list.")  # [v6pace] a far base: fly home
		return tr("Head home: follow the beam to the tall smoke.")
	situation_kind = "scoop"
	# Nothing to pick up nearby (away from home, on a cleaning step)
	var home: Variant = home_pos()
	var at_home: bool = home is Vector3 and OrbitUp.ground_dist(p.global_position, home) < 25.0
	if f != null and not at_home and str(step_target(current()).get("to", "")) in ["hex", ""]:
		if Pace.liftable_near(f, p.global_position, EMPTY_R):
			_empty_t = 0.0
		else:
			_empty_t += dt
		if _empty_t >= EMPTY_S:
			return tr("Nothing to pick up here. Walk to more trash.")
	else:
		_empty_t = 0.0
	return ""


# --- [journey] The walk to the next base --------------------------------------------------------

## The site of the hub a step names by its plan order (walk_to, far_pad), -1 without one.
func plan_site(order: int) -> int:
	var pid: String = PlanetCfg.current_or("verdance")
	for e: Dictionary in HubPlan.entries(pid):
		if int(e.get("order", 0)) == order:
			return int(e.get("site", -1))
	return -1


## Where the walk of step `def` ends (the base's rocket pad), else null.
func walk_point(def: Dictionary) -> Variant:
	var os_: OrbitSites = OrbitSites.of(world) if world else null
	var i: int = plan_site(int(def.get("walk_to", -1)))
	if os_ == null or os_.sm == null or i <= 0 or i >= os_.sm.sites.size():
		return null
	return os_.sm.pad_xf(i).origin


## Metres along the ground from Lumi to the end of the walk (-1: no walk, or nothing to measure).
func walk_left_m(def: Dictionary) -> float:
	var at: Variant = walk_point(def)
	var p: Patch = _patch()
	if not (at is Vector3) or p == null:
		return -1.0
	return OrbitUp.ground_dist(p.global_position, at as Vector3)


## Whether step `def` is a walk now: it has walk_to, is not done, and no rocket stands (a save from
## before the walk built its rocket at home: that one flies, as it did).
func walking(def: Dictionary) -> bool:
	if not def.has("walk_to") or value_of(def) >= target_of(def):
		return false
	var os_: OrbitSites = OrbitSites.of(world) if world else null
	return os_ == null or not os_.rocket_unlocked()


## The name of the base the current step walks to ("" when the step is not a walk, or it is done).
func walk_name(def: Dictionary) -> String:
	if not walking(def):
		return ""
	var i: int = plan_site(int(def.get("walk_to", -1)))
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


## [journey] WREN twice on the long walk, once each: halfway, and when the sea comes into view
## (data/wren_lines.json walk_half, walk_sea). Nothing else talks over the walk.
func _walk_beats(def: Dictionary) -> void:
	if not walking(def):
		return
	var left: float = walk_left_m(def)
	var whole: float = float(GameState.flags.get("walk_from_m", -1.0))
	var w: Wren = _wren()
	if left < 0.0 or whole <= 0.0 or w == null or not w.awake():
		return
	if left < whole * 0.5 and Once.take("walk_half_%d" % int(def.get("walk_to", 0))):
		w.say("walk_half", 1.0, true)
	elif left < float(JourneyGround.cfg().get("sea_seen_m", 420.0)) and Once.take("walk_sea_%d" % int(def.get("walk_to", 0))):
		w.say("walk_sea", 1.0, true)


## "1.4 km" / "350 m": a distance as the card shows it.
static func dist_text(m: float) -> String:
	if m >= 1000.0:
		return TranslationServer.translate("%.1f km") % (m / 1000.0)
	return TranslationServer.translate("%d m") % int(roundf(m / 10.0) * 10.0)

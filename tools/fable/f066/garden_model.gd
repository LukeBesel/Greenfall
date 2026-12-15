extends RefCounted
## F066. A story-state model of the Garden Row stretch of Verdance: the walk, the Windpump wake
## (the lift coil), the rocket on the Garden Row pad, the first flight that fails on the way to
## Gantry Works, and the frame repair there. Every state change goes through the game's own code
## (HubPurpose._enter / use_landmark / wake, HubPlan, FarYard.build_rocket, HubHop.first_diversion,
## RocketTiers.upgrade, Objectives.value_of / complete / migrations / _catch_up, GameState.to_dict /
## from_dict). What has no code path without a scene is mirrored here and marked MIRROR.
## search() walks every order of the player's actions breadth-first, with and without a Continue
## between an action and the next card refresh, and audits each state.

const PLANET := "verdance"
const HOME := 0
const GARDEN := 9
const GANTRY := 7
const NEXT_MAIN := 8  # Signal Heights, order 4
const SIDE := 5       # Bus Depot, optional
## The bases the search moves between. Tests drop NEXT_MAIN to stay short.
var sites: Array[int] = [HOME, GARDEN, GANTRY, NEXT_MAIN, SIDE]
const REGION := 10    # dirty land hexes in every modelled region


## The real HubPurpose with its sensors fed by the model and its screen work turned off.
class Yard extends HubPurpose:
	var local: Dictionary = {}  # site -> {clean, robots, outposts}

	func _ready() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func _exit_tree() -> void:
		pass

	func _refresh() -> void:
		pass

	func show_title(_i: int, _first: bool = false) -> void:
		pass

	func _present_title(_i: int, _first: bool, _renewed: bool, _report: String = "") -> void:
		pass

	func clean_cells(_i: int) -> int:
		return 0

	func of_site(i: int) -> Dictionary:
		if not local.has(i):
			local[i] = {"clean": 0, "robots": 0, "outposts": 0}
		return local[i]

	func _local_counts(i: int) -> Vector2i:
		if not HubPlan.peek(i).has("base"):
			return Vector2i(0, -1)
		var c := int(of_site(i).clean)
		return Vector2i(c, REGION - c)

	func crew_summary(i: int) -> Dictionary:
		return {"robots": int(of_site(i).robots)}

	func _outposts_here(i: int) -> int:
		return int(of_site(i).outposts)


var yard: Yard
var rockets: FarYard
var story: Objectives
var at: int = HOME           # where Lumi stands
var ledger: Dictionary = {}  # audit counters that are not in the save
var chain_ids: Array[String] = []
## "game": HubHop.first_diversion as it is. "proposed": the candidate in docs/fable/F066.md.
var divert_rule := "game"
## Tests plant a fault here to prove the audit sees it: "double_gift", "lose_coil", "recount".
var planted := ""
## false: the landing list is kept as the game keeps it (Array.has on a list that JSON turned into
## floats, so a base is listed again after every Continue). true: the proposed integer comparison.
var fix_flown := false
## false: no Continue branch in the search (a model on top can check Continue another way).
var branch_continue := true


func _init() -> void:
	for d: Dictionary in Economy.read_json(Objectives.PATH)["objectives"]:
		chain_ids.append(str(d["id"]))


func idx(id: String) -> int:
	return chain_ids.find(id)


func free_nodes() -> void:
	if is_instance_valid(yard) and is_instance_valid(yard.sm):
		yard.sm.free()
	for n: Variant in [yard, rockets, story]:
		if is_instance_valid(n):
			(n as Node).free()


func _fresh_nodes(local: Dictionary) -> void:
	free_nodes()
	yard = Yard.new()
	yard.planet = PLANET
	yard.sm = SiteManager.new()
	for i: int in 10:
		yard.sm.sites.append({"cell": i})
	yard.sm.built.resize(10)
	yard.sm.levels.resize(10)
	yard.sm.levels.fill(1)
	yard.sm.prefabs.resize(10)
	yard.local = local.duplicate(true)
	yard.site = at
	yard._apply_saved()
	rockets = FarYard.new()
	rockets.planet = PLANET
	story = Objectives.new()
	story.chain = Economy.read_json(Objectives.PATH)["objectives"]
	story.revealed = true
	story.step = int(GameState.flags.get("objective_step", 0))


# --- Start states ------------------------------------------------------------------------------

## `step_id`: the card's step. `legacy_rocket`: a save from before the walk, its rocket on the home pad.
func start(step_id: String, legacy_rocket: bool = false, cubes: float = 1.0e9, parts: float = 1.0e7) -> void:
	GameState.new_game()
	HubPlan.active_planet = PLANET
	Research.reload()
	GameState.flags = {"objective_step": idx(step_id), "objectives_journey": true, "objectives_v2": true,
		"objectives_v3": true, "objectives_v4": true, "objectives_v5": true, "research_grant_v9": true}
	GameState.world = {"hub_level": 2}
	GameState.orbit = {"schema": 1}
	GameState.currencies.clear()
	GameState.add_all({"cubes": cubes, "parts": parts})
	if legacy_rocket:
		GameState.flags["yard_global"] = {"shuttle": true}
		GameState.orbit["rocket_site"] = HOME
	at = HOME
	ledger = {"pay": [], "gifts": {}, "diversions": 0, "seen_inc": {}, "woke_inc": {}, "max_step": idx(step_id),
		"coil": false, "legacy": legacy_rocket}
	_fresh_nodes({})


# --- Snapshots (the search) and Continue ------------------------------------------------------

func snapshot() -> Dictionary:
	return {"save": GameState.to_dict().duplicate(true), "research": Research.state().duplicate(true),
		"at": at, "local": yard.local.duplicate(true), "ledger": ledger.duplicate(true)}


func restore(s: Dictionary) -> void:
	GameState.from_dict((s.save as Dictionary).duplicate(true))
	var st := Research.state()
	st.clear()
	st.merge((s.research as Dictionary).duplicate(true))
	HubPlan.active_planet = PLANET
	at = int(s.at)
	ledger = (s.ledger as Dictionary).duplicate(true)
	_fresh_nodes(s.local)


## What tells two states apart. Money is ample and audited through the ledger, so it stays out.
func key() -> String:
	var f := GameState.flags
	var o := GameState.orbit
	var parts: Array = [at, int(f.get("objective_step", 0)), f.get("shuttle_plans", false), f.get("rocket_frame_bent", false),
		int(f.get("rocket_tier", 1)), int(f.get("rocket_pieces", 0)), Hub.rocket_built(), o.get("rocket_owned", false),
		int(o.get("rocket_site", -1)), int(GameState.stats.get("hubs_seen", 0)), int(GameState.stats.get("hubs_woken", 0)),
		int(ledger.diversions), str(ledger.get("gantry_by", "")), flew_to(GANTRY)]
	for i: int in sites:
		var st := HubPlan.peek(i)
		var l: Dictionary = yard.local.get(i, {})
		parts.append([st.get("seen", false), st.get("woken", false), FarYard.is_built(i, "bench"), FarYard.is_built(i, "bot_bay"),
			int(l.get("clean", 0)), int(l.get("robots", 0)), int(l.get("outposts", 0))])
	return str(parts)


## Save, quit, Continue: the save dictionary through JSON text and back, then the load path of the
## story (the flag-gated migrations and _catch_up) and of the bases (_apply_saved).
func do_continue() -> void:
	var text := JSON.stringify(GameState.to_dict())
	var research := JSON.stringify(Research.state())
	GameState.from_dict(JSON.parse_string(text))
	var st := Research.state()
	st.clear()
	st.merge(JSON.parse_string(research))
	HubPlan.active_planet = PLANET
	_fresh_nodes(yard.local)
	story._drop_zone_step()
	story._late_rocket_steps()
	story._drop_planting_steps()
	story._journey_steps()
	story._uncount_grant()
	story._catch_up()
	if planted == "lose_coil":
		GameState.flags.erase("rocket_piece_repair")
	if planted == "recount" and HubPlan.woken(GARDEN):
		GameState.inc_stat("hubs_woken")


# --- The card ---------------------------------------------------------------------------------

func step_id() -> String:
	return chain_ids[story.step] if story.step < chain_ids.size() else "(goals)"


## MIRROR of Objectives._refresh for a chain step: a step that opens something sets its flag, a step
## whose count holds completes. Runs until the card rests (the game does this every 0.25 s).
func tick() -> void:
	for n: int in 12:
		if story.step >= story.chain.size():
			return
		var def := story._travel_step(story.chain[story.step])
		var sf := str(def.get("sets_flag", ""))
		if sf != "" and not GameState.flags.get(sf, false):
			GameState.flags[sf] = true
		if story.value_of(def) < story.target_of(def):
			return
		story._hold = 0.0
		story.complete()
		story._hold = 0.0


# --- The player's actions ---------------------------------------------------------------------

## Whether the rocket has landed at `site`, read the way a loaded save needs (JSON numbers are floats).
func flew_to(site: int) -> bool:
	for h: Variant in GameState.orbit.get("hubs_flown", []):
		if int(h) == site:
			return true
	return false


func rocket_usable() -> bool:
	# MIRROR of OrbitSites.rocket_unlocked (the home base is past data/hub.json rocket.level).
	return bool(GameState.orbit.get("rocket_owned", false)) or Hub.rocket_open(int(GameState.world.get("hub_level", 1)))


func rocket_site() -> int:
	return int(GameState.orbit.get("rocket_site", 0))


## MIRROR of OrbitSites.destinations: listed bases other than the pad, unvisited ones locked at the
## rocket's supply limit.
func can_fly(to: int) -> bool:
	if not rocket_usable() or at != rocket_site() or to == at or not HubPlan.listed(PLANET, to):
		return false
	if not HubPlan.is_home(PLANET, to) and not HubPlan.woken(to) and not HubPlan.seen(to) and HubPlan.at_limit(PLANET):
		return false
	return true


func actions() -> Array[String]:
	var out: Array[String] = []
	for s: int in sites:
		if s != at:
			out.append("walk:%d" % s)
			if can_fly(s):
				out.append("fly:%d" % s)
	if at != HOME and not HubPlan.woken(at) and HubPlan.seen(at):
		var d := yard.current_step(at)
		if str(d.get("do", "")) == "wake":
			if not yard.needs_supply_upgrade(at):  # else the landmark only says "Upgrade the rocket"
				out.append("wake")
		elif not d.is_empty():
			out.append("work")
	if FarYard.rocket_wanted(PLANET, at):
		out.append("rocket")
	if at == HOME and story.step < idx("hub_fly_2"):
		out.append("story")
	if RocketTiers.blocker() == "" and RocketTiers.tier() < 3:
		out.append("upgrade")
	return out


## What action `a` should do to the purse, from the game's own price and gift tables.
func expected_pay(a: String) -> Dictionary:
	var out := {"cubes": 0.0, "parts": 0.0}
	var bill: Dictionary = {}
	var gift: Dictionary = {}
	match a.get_slice(":", 0):
		"wake":
			bill = HubPlan.wake_cost(PLANET)
			gift = HubPlan.entry(PLANET, at).get("gift", {})
		"rocket":
			bill = YardBuilds.def("shuttle").get("cost", {})
		"upgrade":
			bill = RocketTiers.next_def().get("cost", {})
	for k: String in out:
		out[k] = float(gift.get(k, 0.0)) - float(bill.get(k, 0.0))
	return out


func act(a: String) -> void:
	var before := _counts()
	var due := expected_pay(a)
	var kind := a.get_slice(":", 0)
	var to := int(a.get_slice(":", 1)) if a.contains(":") else -1
	match kind:
		"walk":
			at = to
			yard.site = to
			yard._enter(to, false)
			if to == GANTRY and str(ledger.get("gantry_by", "")) == "":
				ledger["gantry_by"] = "walk"
		"fly":
			var from := at
			var divert := HubHop.first_diversion(PLANET, from, to) if divert_rule == "game" else proposed_diversion(from, to)
			if to == GANTRY and str(ledger.get("gantry_by", "")) == "":
				ledger["gantry_by"] = "failed flight" if divert else ("flight before the coil" if not HubPlan.woken(GARDEN) else "flight")
			# MIRROR of HubHop.hop_with's landing and OrbitSites' hopped handler.
			if divert:
				GameState.flags["rocket_frame_bent"] = true
				GameState.flags["wren_gantry"] = 1
				ledger.diversions = int(ledger.diversions) + 1
			GameState.orbit["rocket_site"] = to
			GameState.orbit["rocket_owned"] = true
			var flown: Array = GameState.orbit.get("hubs_flown", [])
			if not (flew_to(to) if fix_flown else flown.has(to)):
				flown.append(to)
			GameState.orbit["hubs_flown"] = flown
			at = to
			yard._on_hopped(to)
		"work":
			# Every local step before the wake, in the chain's order (one action keeps the search small).
			for n: int in 12:
				var d := yard.current_step(at)
				var l := yard.of_site(at)
				match str(d.get("do", "")):
					"clean":
						l.clean = int(d.need)
					"build":
						FarYard.mark_built(at, str(d.id))
					"robot":
						l.robots = int(d.need)
					"outposts":
						l.outposts = int(d.need)
					_:
						break
		"wake":
			var site := at
			yard.use_landmark()
			if planted == "double_gift" and site == GARDEN:
				HubPlan.grant(HubPlan.entry(PLANET, site).get("gift", {}))
			if site == GANTRY and str(ledger.get("gantry_woke", "")) == "":
				ledger["gantry_woke"] = "bent" if int(ledger.diversions) > 0 else "never flown at"
		"rocket":
			rockets.build_rocket(at)
		"upgrade":
			RocketTiers.upgrade()
		"story":
			# MIRROR: the home steps before the walk get done (their counts are not modelled).
			story.step = idx("hub_fly_2")
			GameState.flags["objective_step"] = story.step
	_ledger(a, before, due)


func _counts() -> Dictionary:
	return {"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float(),
		"seen": int(GameState.stats.get("hubs_seen", 0)), "woken": int(GameState.stats.get("hubs_woken", 0))}


func _ledger(a: String, before: Dictionary, due: Dictionary) -> void:
	var now := _counts()
	for k: String in due:
		if absf(float(now[k]) - float(before[k]) - float(due[k])) > 0.5:
			(ledger.pay as Array).append("'%s' at site %d moved %s by %.0f, its price and gift say %.0f" % [a, at, k, float(now[k]) - float(before[k]), float(due[k])])
	if now.cubes > before.cubes + 0.5 or now.parts > before.parts + 0.5:
		var k := "%s@%d" % [a.get_slice(":", 0), at]
		ledger.gifts[k] = int(ledger.gifts.get(k, 0)) + 1
	if now.seen > before.seen:
		ledger.seen_inc[str(at)] = int(ledger.seen_inc.get(str(at), 0)) + now.seen - before.seen
	if now.woken > before.woken:
		ledger.woke_inc[str(at)] = int(ledger.woke_inc.get(str(at), 0)) + now.woken - before.woken


# --- The audit --------------------------------------------------------------------------------

## Faults of the state the model is in ([] when all holds). Call after tick().
func audit() -> Array[String]:
	var bad: Array[String] = []
	var f := GameState.flags
	var far_seen := 0
	var far_woken := 0
	var pieces := 0
	for e: Dictionary in HubPlan.entries(PLANET):
		var i := int(e["site"])
		if i == HOME:
			continue
		far_seen += int(HubPlan.seen(i))
		far_woken += int(HubPlan.woken(i))
		if HubPlan.woken(i) and e.has("piece"):
			pieces += 1
		if HubPlan.woken(i) and not HubPlan.seen(i):
			bad.append("site %d is awake but was never recorded as visited" % i)
	if int(GameState.stats.get("hubs_seen", 0)) != far_seen:
		bad.append("hubs_seen counts %d for %d visited bases" % [int(GameState.stats.get("hubs_seen", 0)), far_seen])
	if int(GameState.stats.get("hubs_woken", 0)) != far_woken:
		bad.append("hubs_woken counts %d for %d woken bases" % [int(GameState.stats.get("hubs_woken", 0)), far_woken])
	if int(f.get("rocket_pieces", 0)) != pieces:
		bad.append("rocket_pieces is %d for %d woken piece bases" % [int(f.get("rocket_pieces", 0)), pieces])
	# The lift coil: given by the Windpump, once, and kept.
	var coil := bool(f.get("rocket_piece_repair", false))
	if coil != HubPlan.woken(GARDEN):
		bad.append("the lift coil flag (%s) does not match the Windpump (%s)" % [coil, HubPlan.woken(GARDEN)])
	if bool(ledger.coil) and not coil:
		bad.append("the lift coil was earned and then lost")
	ledger.coil = bool(ledger.coil) or coil
	# One reward per base, one count per visit and per wake.
	for k: String in ledger.gifts:
		if int(ledger.gifts[k]) > 1 or not k.begins_with("wake@"):
			bad.append("money came in %d time(s) from '%s'" % [int(ledger.gifts[k]), k])
	for line: String in ledger.pay:
		bad.append(line)
	for k: String in ledger.seen_inc:
		if int(ledger.seen_inc[k]) > 1:
			bad.append("site %s counted %d visits" % [k, int(ledger.seen_inc[k])])
	for k: String in ledger.woke_inc:
		if int(ledger.woke_inc[k]) > 1:
			bad.append("site %s counted %d wakes" % [k, int(ledger.woke_inc[k])])
	var landed := {}
	for h: Variant in GameState.orbit.get("hubs_flown", []):
		if landed.has(int(h)):
			bad.append("the landing list (orbit.hubs_flown) names a base twice")
			break
		landed[int(h)] = true
	# Story order.
	if story.step < int(ledger.max_step):
		bad.append("the card went back from step %d to %d" % [int(ledger.max_step), story.step])
	ledger.max_step = maxi(int(ledger.max_step), story.step)
	if int(f.get("objective_step", story.step)) != story.step:
		bad.append("the saved step %d is not the card's step %d" % [int(f.get("objective_step", -1)), story.step])
	if int(ledger.diversions) > 1:
		bad.append("the failed flight happened %d times" % int(ledger.diversions))
	if bool(f.get("rocket_frame_bent", false)) and HubPlan.woken(GANTRY):
		bad.append("the frame is still bent after Gantry Works woke")
	if Hub.rocket_built() and not bool(ledger.legacy) and not HubPlan.woken(GARDEN):
		bad.append("a rocket stands before the Windpump gave its coil")
	if FarYard.rocket_wanted(PLANET, GARDEN) and not HubPlan.woken(GARDEN):
		bad.append("the Garden Row pad asks for the rocket before the coil is recovered")
	var sid := step_id()
	if sid == "shuttle" and not HubPlan.woken(GARDEN) and not Hub.rocket_built():
		bad.append("the card says 'Build the rocket' before the coil is recovered")
	if sid in ["hub_fly_3", "hub_wake_3"] and not Hub.rocket_built():
		bad.append("the card is on '%s' and no rocket was ever built" % sid)
	# Return travel: with Lumi at his rocket, home and every visited base stay on the list.
	if rocket_usable() and at == rocket_site():
		for s: int in sites:
			if s != at and (s == HOME or HubPlan.seen(s) or HubPlan.woken(s)) and not can_fly(s):
				bad.append("the rocket at %d does not list the visited base %d" % [at, s])
	return bad


## The stretch is over: the frame is repaired at Gantry Works and the card is past its wake.
func finished() -> bool:
	return HubPlan.woken(GARDEN) and HubPlan.woken(GANTRY) and story.step > idx("hub_wake_3")


## A model on top can run a heavier check once per new state ("" when it holds).
func new_state_fault() -> String:
	return ""


## Soft facts of a finished run, for the report.
func outcome() -> String:
	if int(ledger.diversions) == 1:
		return "failed flight played"
	return "failed flight never played: first reached Gantry Works by %s" % str(ledger.get("gantry_by", "?"))


## CANDIDATE for HubHop.first_diversion (not live; docs/fable/F066.md): a walk into Gantry Works no
## longer cancels the first flight's failure. The frame's own record and the landing list keep it a
## one-off, and a frame already reinforced at the Gantry Crane flies clean.
func proposed_diversion(from: int, to: int) -> bool:
	if from == to or HubPlan.woken(to) or bool(GameState.flags.get("rocket_frame_bent", false)) \
			or flew_to(to):
		return false
	var launch_base := FarYard.rocket_base(PLANET)
	return launch_base >= 0 and HubPlan.woken(launch_base) and HubPlan.entry(PLANET, to).get("id", "") == "gantry_works"


# --- The search -------------------------------------------------------------------------------

## Breadth-first over every action order from the model's current state. Each action is tried twice:
## followed by the card refresh, and followed by Continue and then the refresh.
## Returns {states, edges, faults: [{trace, faults}], dead: [trace], outcomes: {text: [count, trace]}}.
func search(max_states: int = 60000, stop_at_fault: bool = false) -> Dictionary:
	tick()
	var first := snapshot()
	var seen := {key(): 0}
	var snaps: Array = [first]
	var traces: Array = [PackedStringArray()]
	var kids: Array = [[]]
	var done: Array = [finished()]
	var faults: Array = []
	var fault_kinds := {}
	var outcomes := {}
	var edges := 0
	for b: String in audit():
		faults.append({"trace": PackedStringArray(), "faults": [b]})
	var head := 0
	while head < snaps.size() and snaps.size() < max_states and not (stop_at_fault and not faults.is_empty()):
		var s: Dictionary = snaps[head]
		restore(s)
		var acts := actions() if not done[head] else ([] as Array[String])
		for a: String in acts:
			for with_continue: bool in ([false, true] if branch_continue else [false]):
				restore(s)
				act(a)
				if with_continue:
					do_continue()
				tick()
				edges += 1
				var bad := audit()
				var tr := (traces[head] as PackedStringArray).duplicate()
				tr.append(a + ("+continue" if with_continue else ""))
				for b: String in bad:
					if not fault_kinds.has(b):
						fault_kinds[b] = true
						faults.append({"trace": tr, "faults": [b]})
				var k := key()
				if not seen.has(k):
					seen[k] = snaps.size()
					snaps.append(snapshot())
					traces.append(tr)
					kids.append([])
					done.append(finished())
					var nf := new_state_fault()
					if nf != "" and not fault_kinds.has(nf):
						fault_kinds[nf] = true
						faults.append({"trace": tr, "faults": [nf]})
					if done[done.size() - 1]:
						var o := outcome()
						if not outcomes.has(o):
							outcomes[o] = [0, tr]
						outcomes[o][0] += 1
				(kids[head] as Array).append(seen[k])
		head += 1
		if head % 2000 == 0:
			print("[f066] ... %d expanded, %d found" % [head, snaps.size()])
	# Liveness: a state from which no order of actions reaches the end of the stretch.
	var alive: Array = done.duplicate()
	var changed := true
	while changed:
		changed = false
		for i: int in range(snaps.size() - 1, -1, -1):
			if alive[i]:
				continue
			for c: int in kids[i]:
				if alive[c]:
					alive[i] = true
					changed = true
					break
	var dead: Array = []
	for i: int in snaps.size():
		if not alive[i] and head >= snaps.size():
			dead.append(traces[i])
	return {"states": snaps.size(), "edges": edges, "faults": faults, "dead": dead, "outcomes": outcomes,
		"complete": head >= snaps.size()}

extends GutTest
## O001 · Campaign reachability: an exhaustive search over the five-planet
## departure, tool (research cap), rocket drive and wallet gates, driven only
## by production predicates (Homeward, StoryArc, SystemMap.launch_blocker).
##
## Abstract state: the planet Lumi stands on, the physical clean share of each
## planet (a breakpoint lattice), plus the real Homeward profile state that the
## production calls themselves write (stored pct, tools, beats, drive, relics,
## visited worlds). Actions:
##   clean  raise the current planet's live HUD share to the next breakpoint,
##          then do what HomewardDirector.record_survey does with it
##          (Homeward.store_current, exit beat when StoryArc.leave_open).
##   drive  Homeward.buy_drive(at_home_site = on Verdance) when drive_blocker is "".
##   fly    SystemMap.launch_blocker(null, k) == "" then switch the profile's
##          current world (a new world record on first arrival) and re-survey.
## Goal: Mk VII built while standing on Verdance (home_ready only adds the
## last-seed bed, which has no gate past drive >= 7).
## Every reachable state must still reach the goal (no softlock).
##
## Blind spots (deliberate, recorded in docs/opus/O001.md): the Verdance
## workshop repair route (verdance_repair_route false, covered by
## test_planets_gate), rocket_status on the launching world (w == null),
## crews cleaning while Lumi is away (conservative: only presence counts),
## and whether the HUD share can physically reach each breakpoint (O031).

const BASE_LEVELS: Array[float] = [0.0, 0.15, 0.25, 0.5, 1.0]
var LEVELS: Array[float] = BASE_LEVELS.duplicate()
const RICH: float = 1e15

var _profile: Dictionary
var _flags: Dictionary
var _cur: Dictionary
var _orbit: Dictionary
var _stats: Dictionary
var _persist: bool
var _cfg: Dictionary


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_flags = GameState.flags.duplicate(true)
	_cur = GameState.currencies.duplicate(true)
	_orbit = GameState.orbit
	_stats = GameState.stats.duplicate(true)
	_persist = CradleMode.persist
	_cfg = Homeward.cfg().duplicate(true)
	GameState.orbit = {}
	CradleMode.persist = false
	Homeward.hud_override = -1.0


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.flags = _flags
	GameState.currencies = _cur
	GameState.orbit = _orbit
	GameState.stats = _stats
	CradleMode.persist = _persist
	Homeward._cfg = _cfg
	Homeward.hud_override = -1.0
	LEVELS = BASE_LEVELS.duplicate()


# --- model plumbing ------------------------------------------------------------------------

func _fresh_node() -> Dictionary:
	var p := CradleMode.default_profile()
	p["worlds"][0]["index"] = 0
	return {"profile": p, "a": [0, 0, 0, 0, 0], "path": []}


func _load(node: Dictionary) -> void:
	CradleMode.profile = (node["profile"] as Dictionary).duplicate(true)
	GameState.flags = {"verdance_repair_route": false}
	GameState.currencies["cubes"] = BigNum.from_float(RICH)
	GameState.currencies["parts"] = BigNum.from_float(RICH)
	var k := Homeward.current_planet()
	Homeward.hud_override = LEVELS[int(node["a"][k])]


func _save(prev: Dictionary, a: Array, step: String) -> Dictionary:
	var path: Array = (prev["path"] as Array).duplicate()
	path.append(step)
	return {"profile": CradleMode.profile.duplicate(true), "a": a.duplicate(), "path": path}


func _key(node: Dictionary) -> String:
	_load(node)
	var s := Homeward.state()
	var techs: Array = (s["techs"] as Array).duplicate()
	techs.sort()
	var beats: Array = []
	for b: String in s["beats"]:
		if b.ends_with("_exit"):
			beats.append(b)
	beats.sort()
	var pct: Array = []
	var vis: Array = []
	for k: int in Homeward.planets().size():
		pct.append(snappedf(Homeward.stored_pct(k), 0.0001))
		vis.append(Homeward.world_of(k) >= 0)
	return "%d|%s|%d|%s|%s|%s|%s" % [Homeward.current_planet(), str(node["a"]), Homeward.drive(), str(techs), str(beats), str(pct), str(vis)]


## What HomewardDirector.record_survey does with a survey reading, minus UI.
func _survey() -> void:
	var k := Homeward.current_planet()
	Homeward.store_current(Homeward.hud_fraction(false))
	if not Homeward.beat_done(StoryArc.exit_beat(k)) and StoryArc.leave_open(k):
		Homeward.mark_beat(StoryArc.exit_beat(k))


func _arrive(k: int) -> void:
	var wi := Homeward.world_of(k)
	if wi < 0:
		var ws: Array = CradleMode.worlds()
		ws.append({"index": ws.size(), "planet": str(Homeward.planet_def(k)["id"]), "slot": 100 + ws.size()})
		wi = ws.size() - 1
	CradleMode.profile["current"] = wi


func _successors(node: Dictionary) -> Array:
	var out: Array = []
	_load(node)
	var k := Homeward.current_planet()
	# clean: next breakpoint on this planet
	var ai: int = int(node["a"][k])
	if ai + 1 < LEVELS.size():
		var a: Array = (node["a"] as Array).duplicate()
		a[k] = ai + 1
		_load(node)
		Homeward.hud_override = LEVELS[ai + 1]
		_survey()
		out.append(_save(node, a, "clean %s to %d%%" % [Homeward.planet_def(k)["id"], roundi(LEVELS[ai + 1] * 100)]))
	# drive
	_load(node)
	if Homeward.drive_blocker(k == 0) == "" and Homeward.buy_drive(k == 0):
		out.append(_save(node, node["a"], "build drive Mk %d on %s" % [Homeward.drive(), Homeward.planet_def(k)["id"]]))
	# fly
	for d: int in Homeward.planets().size():
		_load(node)
		if d == k or SystemMap.launch_blocker(null, d) != "":
			continue
		_arrive(d)
		Homeward.hud_override = LEVELS[int(node["a"][d])]
		_survey()
		out.append(_save(node, node["a"], "fly to %s" % Homeward.planet_def(d)["id"]))
	return out


func _is_goal(node: Dictionary) -> bool:
	_load(node)
	return Homeward.drive() >= 7 and Homeward.current_planet() == 0


## BFS. Returns {reached, goal_key, nodes, edges, dead (reachable states that
## cannot reach the goal), witness path}.
func _search(limit: int = 60000) -> Dictionary:
	var start := _fresh_node()
	var seen: Dictionary = {_key(start): start}
	var order: Array[String] = [_key(start)]
	var succ: Dictionary = {}
	var queue: Array = [start]
	var goal_keys: Array[String] = []
	var first_goal: Dictionary = {}
	while not queue.is_empty() and seen.size() < limit:
		var n: Dictionary = queue.pop_front()
		var nk := _key(n)
		succ[nk] = []
		if _is_goal(n):
			goal_keys.append(nk)
			if first_goal.is_empty():
				first_goal = n
			continue
		for m: Dictionary in _successors(n):
			var mk := _key(m)
			(succ[nk] as Array).append(mk)
			if not seen.has(mk):
				seen[mk] = m
				order.append(mk)
				queue.append(m)
	# reverse reachability to the goal
	var pred: Dictionary = {}
	for a: String in succ:
		for b: String in succ[a]:
			if not pred.has(b):
				pred[b] = []
			(pred[b] as Array).append(a)
	var good: Dictionary = {}
	var stack: Array = goal_keys.duplicate()
	while not stack.is_empty():
		var x: String = stack.pop_back()
		if good.has(x):
			continue
		good[x] = true
		for y: String in pred.get(x, []):
			stack.append(y)
	var dead: Array = []
	for x: String in order:
		if not good.has(x) and succ.has(x):
			dead.append(x)
	return {"nodes": seen.size(), "complete": queue.is_empty(), "goals": goal_keys.size(), "dead": dead,
		"seen": seen, "witness": first_goal.get("path", []), "succ": succ}


## The shortest path into a dead region (a softlock witness), or [].
func _dead_witness(r: Dictionary) -> Array:
	var best: Array = []
	for x: String in r["dead"]:
		var succs: Array = r["succ"][x]
		# a terminal dead state (no successors outside the dead set) is the clearest witness
		var p: Array = (r["seen"][x] as Dictionary)["path"]
		if best.is_empty() or p.size() < best.size():
			best = p
	return best


# --- tests ---------------------------------------------------------------------------------

func test_every_reachable_gate_state_can_still_finish_the_campaign() -> void:
	var r := _search()
	gut.p("[O001] states %d, complete %s, goal states %d, dead states %d" % [r.nodes, r.complete, r.goals, (r.dead as Array).size()])
	gut.p("[O001] shortest legal witness (%d steps): %s" % [(r.witness as Array).size(), " -> ".join(r.witness)])
	assert_true(r.complete, "the search covered the whole reachable lattice")
	assert_gt(int(r.goals), 0, "Mk VII can be built at home")
	if not (r.dead as Array).is_empty():
		gut.p("[O001] first softlock witness: %s" % " -> ".join(_dead_witness(r)))
		for x: String in (r.dead as Array).slice(0, 8):
			gut.p("[O001] dead: %s" % x)
	assert_eq((r.dead as Array).size(), 0, "no reachable softlock")


func test_the_witness_restores_every_world_before_mk_vii() -> void:
	var r := _search()
	var n: Dictionary = (r.seen as Dictionary).values().filter(func(v: Dictionary) -> bool: return _is_goal(v)).front()
	_load(n)
	assert_true(Homeward.all_restored(), "Mk VII implies five restored worlds")
	assert_true(StoryArc.full(), "and full fuel and power")
	for k: int in Homeward.planets().size():
		assert_almost_eq(Homeward.stored_pct(k), 1.0, 0.00001, "%s stored at 100%%" % Homeward.planet_name(k))


## Oracle teeth: an injected cyclic tool requirement (Rime capped below its own
## exit gate by Anvil's Heat Core, while Anvil is only charted from Rime) must be
## reported as a softlock.
func test_search_reports_an_injected_cycle() -> void:
	var c: Dictionary = Homeward.cfg().duplicate(true)
	for p: Dictionary in c["planets"]:
		if p["id"] == "rime":
			p["needs_tech"] = [["heat_core", 0.1]]
	Homeward._cfg = c
	var r := _search()
	gut.p("[O001] injected cycle: states %d, goals %d, dead %d" % [r.nodes, r.goals, (r.dead as Array).size()])
	assert_eq(int(r.goals), 0, "Mk VII is unreachable with the cycle")
	assert_gt((r.dead as Array).size(), 0, "dead states are found")


## Codex may raise later exit gates "toward 50%". The search shows the real
## ceiling: a planet's exit gate must sit at or below the restoration it can
## reach with tools from planets before it (its lowest needs_tech cap whose tool
## comes from a later world). Expected safe ceilings on this data: Verdance 68%
## (Deep Drill), Ochre 75% (Tide Pump), Tidewell 75% (Cryo Beacon), Rime 80% (Heat Core).
func _with_gates(gates: Dictionary) -> Dictionary:
	var c: Dictionary = _cfg.duplicate(true)
	for p: Dictionary in c["planets"]:
		if gates.has(p["id"]):
			(p["leave"] as Dictionary)["pct"] = float(gates[p["id"]])
	Homeward._cfg = c
	LEVELS = BASE_LEVELS.duplicate()
	for v: float in gates.values():
		if not (v in LEVELS):
			LEVELS.append(v)
	LEVELS.sort()
	return _search()


func test_later_exit_gates_at_50_percent_still_finish() -> void:
	var r := _with_gates({"ochre": 0.5, "tidewell": 0.5, "rime": 0.5})
	gut.p("[O001] gates 50%%: states %d, goals %d, dead %d" % [r.nodes, r.goals, (r.dead as Array).size()])
	assert_gt(int(r.goals), 0)
	assert_eq((r.dead as Array).size(), 0)


func test_exit_gate_ceilings_match_the_tool_caps() -> void:
	var ceilings := {"verdance": 0.68, "ochre": 0.75, "tidewell": 0.75, "rime": 0.8}
	for id: String in ceilings:
		var at: float = ceilings[id]
		var ok := _with_gates({id: at})
		var over := _with_gates({id: at + 0.01})
		gut.p("[O001] %s exit at %d%%: goals %d dead %d | at %d%%: goals %d dead %d" % [id, roundi(at * 100), ok.goals, (ok.dead as Array).size(), roundi(at * 100) + 1, over.goals, (over.dead as Array).size()])
		assert_gt(int(ok.goals), 0, id + " finishes with its exit at the cap")
		assert_eq(int(over.goals), 0, id + " exit above its cap is a softlock")


## Finding O001-F1. Completion needs a landing on every world after Anvil's Heat
## Core (stored % only rises on the world Lumi stands on; every earlier world is
## capped by heat_core). The map already credits a remote world its crews have
## finished (clean_share), but the card's route hint reads stored_pct and names
## the old capped number with no instruction to land there. Verdance alone has
## the special case ("Return to Landing Yard on Verdance").
func _late_profile() -> Dictionary:
	CradleMode.profile = CradleMode.default_profile()
	var ws: Array = CradleMode.worlds()
	for k: int in range(1, 5):
		ws.append({"index": k, "planet": str(Homeward.planet_def(k)["id"]), "slot": 100 + k})
	CradleMode.profile["current"] = 4
	var s := Homeward.state()
	s["drive"] = 6
	s["techs"] = ["deep_drill", "tide_pump", "cryo_beacon", "heat_core"]
	s["pct"] = {"verdance": 1.0, "ochre": 1.0, "tidewell": 1.0, "rime": 0.8, "anvil": 1.0}
	for k: int in 5:
		Homeward.mark_beat(StoryArc.exit_beat(k))
	Homeward.hud_override = 1.0
	return ws[3]


func test_f1_route_hint_reproduces_capped_number_for_a_finished_remote_world() -> void:
	var rime := _late_profile()
	RemoteProgress.sample = {"world": rime, "snap": {"globe": true, "share": 1.0, "pct_n": 1}}
	assert_true(StoryArc.full())
	assert_eq(StoryArc.next_unfinished(), 3)
	assert_almost_eq(Homeward.clean_share(3), 1.0, 0.0001, "the map shows Rime finished")
	var hint := StoryArc.route_hint()
	RemoteProgress.sample = {}
	gut.p("[O001-F1] map: Rime %d%% | card: %s" % [roundi(Homeward.clean_share(3) * 100), hint])
	assert_string_contains(hint, "80%", "reproduced: the card still says 80%")
	assert_false(hint.contains(tr("Fly to %s") % Homeward.planet_name(3)), "reproduced: no instruction to land")

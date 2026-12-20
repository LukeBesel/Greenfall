extends GutTest
## O131 · Search current gate histories for shortest finishable tool routes versus O069.
##
## Fixture on production predicates and mutators only (the O069 pattern, opus/O069-6762a034):
## Homeward.store_current (survey record, caps, tool grants, relics), StoryArc.leave_open + exit
## beats (as HomewardDirector.record_survey), SystemMap.launch_blocker (w = null),
## Homeward.progress_blocker (Mk V / Mk VI gates), Homeward.drive_blocker(true) (Mk VII),
## Objectives.home_route / StoryArc.next_unfinished (the card). Profile in memory only.
##
## Two gate tables: the pinned data of 6762a034 (leave 15/15/15/15) and Codex's local departure
## targets 15/25/35/45 (OPUS_REPLY 81878d3), set only in Homeward's in-memory copy of
## data/homeward.json (the O132 technique) and put back after each test. Nothing is written to disk.
##
## Families:
##   S  exhaustive search from a fresh profile: every route (planet order and how far each world
##      is cleaned on each visit, levels {land, gate, 25% tool, cap, 100%}) to "Mk VII buyable at the
##      Landing Yard". Minimum flights, every optimal flight order, and the least cleaning before
##      the Heat Core on an optimal route.
##   G  gate histories: each earlier world left at a legal level {its gate, the 25% tool, its cap
##      at the time} on the way out, Anvil cleaned to 25% then finished. From there: the search's
##      optimum, the production card, and O069's proposed picker.

const PINNED: Array[float] = [0.15, 0.15, 0.15, 0.15]
const CODEX: Array[float] = [0.15, 0.25, 0.35, 0.45]

var _keep: Array
var _profile: Dictionary
var _pinned_leave: Array = []
var _land: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]


func before_each() -> void:
	_keep = [GameState.flags.duplicate(true), GameState.stats.duplicate(true), GameState.world, GameState.districts, GameState.current_hub,
		CradleMode.persist, Homeward.hud_override, GameState.currencies, PlanetCfg.current, RemoteProgress.sample]
	_profile = CradleMode.profile.duplicate(true)
	CradleMode.persist = false
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	PlanetCfg.current = "verdance"
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.current_hub = 0
	Homeward.hud_override = -1.0
	RemoteProgress.sample = {}
	_pinned_leave = []
	for k: int in 4:
		_pinned_leave.append(float((Homeward.planets()[k]["leave"] as Dictionary)["pct"]))


func after_each() -> void:
	_set_table(_pinned_leave)
	CradleMode.profile = _profile
	GameState.flags = _keep[0]
	GameState.stats = _keep[1]
	GameState.world = _keep[2]
	GameState.districts = _keep[3]
	GameState.current_hub = _keep[4]
	CradleMode.persist = _keep[5]
	Homeward.hud_override = _keep[6]
	GameState.currencies = _keep[7]
	PlanetCfg.current = _keep[8]
	RemoteProgress.sample = _keep[9]


func _set_table(t: Array) -> void:
	for k: int in 4:
		(Homeward.planets()[k]["leave"] as Dictionary)["pct"] = float(t[k])


# --- Model ---------------------------------------------------------------------------------------

func _fresh() -> void:
	CradleMode.profile = CradleMode.default_profile()
	_land = [0.0, 0.0, 0.0, 0.0, 0.0]
	CradleMode.profile["current"] = 0


## Lumi on planet k, the survey runs: stored credit rises to the land share (capped), exit beat once
## the way onward is open (HomewardDirector.record_survey).
func _survey(k: int) -> void:
	CradleMode.profile["current"] = k
	Homeward.store_current(_land[k])
	if k < 4 and not Homeward.beat_done(StoryArc.exit_beat(k)) and StoryArc.leave_open(k):
		Homeward.mark_beat(StoryArc.exit_beat(k))


## Buy the drive a flight to k needs when its production gate allows (the wallet is not modelled:
## O063/test_launch_affordability cover prices). Then the real launch check. "" = flight legal.
func _try_fly(k: int) -> String:
	var nav := int(Homeward.planet_def(k).get("nav", 0))
	while Homeward.drive() < nav:
		var pb := Homeward.progress_blocker(Homeward.drive_def(Homeward.drive() + 1 if Homeward.drive() >= 5 else 5))
		if pb != "":
			return pb
		Homeward.state()["drive"] = Homeward.drive() + 1 if Homeward.drive() >= 5 else 5
	var why := SystemMap.launch_blocker(null, k)
	if why != "":
		return why
	if Homeward.world_of(k) < 0:
		Homeward.make_planet_world(k)
	_survey(k)
	return ""


func _goal() -> bool:
	return Homeward.current_planet() == 0 and Homeward.drive() >= 6 and Homeward.drive_blocker(true) == ""


func _levels(k: int) -> Array[float]:
	var out: Array[float] = []
	var cap := Homeward.cap_for(k)
	var cand: Array[float] = [_land[k], 0.25, cap, 1.0]
	if k < 4:
		cand.append(Homeward.leave_pct(k))
	if k == 2:
		cand.append(float(Homeward.drive_def(6).get("requires_planet_pct", [2, 0.15])[1]))
	if k == 0:
		cand.append(float(Homeward.drive_def(5).get("requires_planet_pct", [0, 0.15])[1]))
	for v: float in cand:
		if v >= _land[k] - 1e-9 and v <= cap + 1e-9 and not out.has(snappedf(v, 0.0001)):
			out.append(snappedf(v, 0.0001))
	out.sort()
	return out


func _snap() -> Dictionary:
	return {"p": CradleMode.profile.duplicate(true), "l": _land.duplicate()}


func _restore(s: Dictionary) -> void:
	CradleMode.profile = (s.p as Dictionary).duplicate(true)
	_land.assign(s.l)


func _key() -> String:
	var st := Homeward.state()
	var techs: Array = []
	for id: String in ["deep_drill", "tide_pump", "cryo_beacon", "heat_core"]:
		techs.append(1 if Homeward.has_tech(id) else 0)
	var beats: Array = []
	for k: int in 4:
		beats.append(1 if Homeward.beat_done(StoryArc.exit_beat(k)) else 0)
	var worlds: Array = []
	for k: int in 5:
		worlds.append(1 if Homeward.world_of(k) >= 0 else 0)
	return "%d|%s|%s|%s|%s|%d|%s" % [Homeward.current_planet(), _land, techs, beats, worlds, int(st.get("drive", 0)), _stored()]


func _stored() -> Array:
	var out: Array = []
	for k: int in 5:
		out.append(snappedf(Homeward.stored_pct(k), 0.0001))
	return out


## Breadth-first over flights. One move = clean the current world to a level, then fly (or, on
## Verdance, stop at the goal). Returns {min: flights, orders: {order string: n}, routes: n,
## least_pre_heat: least sum of land cleaned before the Heat Core on an optimal route, example}.
## Starts from the current fixture state (Lumi on Homeward.current_planet()).
func _search(max_flights: int = 12) -> Dictionary:
	var start := _snap()
	var frontier: Array = [{"s": start, "route": [], "pre": 0.0}]
	var seen := {}
	var found: Array = []
	for depth: int in max_flights + 1:
		var next: Array = []
		for node: Dictionary in frontier:
			_restore(node.s)
			var here := Homeward.current_planet()
			for lv: float in _levels(here):
				_restore(node.s)
				var pre: float = float(node.pre)
				if not Homeward.has_tech("heat_core"):
					pre += lv - _land[here]
				_land[here] = maxf(_land[here], lv)
				_survey(here)
				var route: Array = (node.route as Array).duplicate()
				if _goal():
					found.append({"route": route + [[here, lv]], "pre": pre})
					continue
				var after_clean := _snap()
				for k: int in 5:
					if k == here:
						continue
					_restore(after_clean)
					if _try_fly(k) != "":
						continue
					var key := _key()
					var r2 := route + [[here, lv]]
					if seen.has(key) and float(seen[key]) <= pre + 1e-9:
						continue
					seen[key] = pre
					next.append({"s": _snap(), "route": r2, "pre": pre})
		if not found.is_empty():
			var orders := {}
			var least := INF
			var ex: Array = []
			for f: Dictionary in found:
				var o: Array = []
				for step: Array in f.route:
					if o.is_empty() or o[-1] != step[0]:
						o.append(step[0])
				var ks := str(o)
				orders[ks] = int(orders.get(ks, 0)) + 1
				if float(f.pre) < least:
					least = float(f.pre)
					ex = f.route
			_restore(start)
			return {"min": depth, "orders": orders, "routes": found.size(), "least_pre_heat": least, "example": ex}
		frontier = next
	_restore(start)
	return {"min": -1}


func _flight_target(card: Dictionary) -> int:
	for k: int in Homeward.planets().size():
		if str(card.get("text", "")) == tr("Fly to %s") % Homeward.planet_name(k):
			return k
	return -1


## O069's proposed picker (docs/opus/O069.md F2): an unfinished world every tool already lifts,
## lowest credit first, Verdance last; otherwise the production choice.
func _ready_next() -> int:
	var ready := -1
	for k: int in range(1, Homeward.planets().size()):
		if not Homeward.restored(k) and Homeward.cap_for(k) >= 1.0 \
				and (ready < 0 or Homeward.stored_pct(k) < Homeward.stored_pct(ready)):
			ready = k
	return ready if ready >= 0 else StoryArc.next_unfinished()


## Follow the card (O069 _follow): planet_pct cards are cleaned to their target (to 100% when
## uncapped), "Fly to X" flies. Returns {flights: [..], error}.
func _follow(proposed: bool) -> Dictionary:
	var out := {"flights": [], "error": ""}
	for step in 300:
		var here := Homeward.current_planet()
		var card := Objectives.home_route(Homeward.at_home_site(null) or here == 0, true)
		if card.is_empty():
			out.error = "no card on %s" % Homeward.planet_name(here)
			return out
		if card.get("type") == "planet_pct":
			var target := float(card.target)
			_land[here] = 1.0 if Homeward.cap_for(here) >= 1.0 else maxf(_land[here], target)
			_survey(here)
			continue
		var id := str(card.get("id", ""))
		if id == "home_drive_7":
			if not _goal():
				out.error = "Mk VII card but drive_blocker '%s'" % Homeward.drive_blocker(true)
			return out
		var dest := 0 if id == "home_return" else _flight_target(card)
		if proposed and dest >= 0 and dest == StoryArc.next_unfinished():
			dest = _ready_next()
		if dest < 0 or dest == here:
			if id == "home_return" and here == 0:
				return out
			out.error = "unusable card on %s: %s" % [Homeward.planet_name(here), card.get("text", "")]
			return out
		var why := _try_fly(dest)
		if why != "":
			out.error = "card flies to %s but '%s'" % [Homeward.planet_name(dest), why]
			return out
		(out.flights as Array).append(dest)
	out.error = "no end"
	return out


## Forward campaign V,O,T,R,A leaving world k at `leave[k]` (clamped into [gate, cap]); Anvil to 25%.
## Returns "" or why it is illegal.
func _gate_history(leave: Array) -> String:
	_fresh()
	for k: int in 5:
		if k > 0:
			var why := _try_fly(k)
			if why != "":
				return "fly %d: %s" % [k, why]
		_land[k] = minf(float(leave[k]), Homeward.cap_for(k))
		_survey(k)
	return ""


# --- S: exhaustive search from a fresh profile ---------------------------------------------------

func _run_s(table: Array, label: String) -> Dictionary:
	_set_table(table)
	_fresh()
	_survey(0)
	var res := _search(10)
	gut.p("[o131] S %s: min flights %d, optimal routes %d, flight orders %s, least cleaning before Heat Core %.2f (sum of shares), example %s" % [
		label, int(res.min), int(res.get("routes", 0)), res.get("orders", {}), float(res.get("least_pre_heat", -1.0)), res.get("example", [])])
	return res


func test_s_fresh_profile_minimum_route_pinned() -> void:
	var res := _run_s(PINNED, "pinned")
	assert_eq(int(res.min), 8, "every finishable route needs 4 flights out and 4 returns")
	for o: String in (res.orders as Dictionary).keys():
		assert_true(o.begins_with("[0, 1, 2, 3, 4"), "the way out is forced: " + o)
		assert_true(o.ends_with(", 0]"), "Mk VII is bought on Verdance: " + o)


func test_s_fresh_profile_minimum_route_codex_gates() -> void:
	var res := _run_s(CODEX, "codex 15/25/35/45")
	assert_eq(int(res.min), 8)
	for o: String in (res.orders as Dictionary).keys():
		assert_true(o.begins_with("[0, 1, 2, 3, 4"), o)
		assert_true(o.ends_with(", 0]"), o)


# --- G: gate histories, card vs optimum vs O069 picker -------------------------------------------

func _run_g(table: Array, label: String) -> Dictionary:
	_set_table(table)
	var opts: Array = []
	for k: int in 4:
		var g: float = float(table[k])
		var o: Array[float] = [g]
		if 0.25 > g + 1e-9:
			o.append(0.25)
		o.append(1.0)  # clamped to the cap at the time ("clean as far as the tools allow")
		opts.append(o)
	var stats := {"n": 0, "illegal": 0, "prod": {}, "picker": {}, "opt": {}, "prod_err": 0, "picker_err": 0, "worst": []}
	for a: float in opts[0]:
		for b: float in opts[1]:
			for c: float in opts[2]:
				for d: float in opts[3]:
					var leave := [a, b, c, d, 0.25]
					if _gate_history(leave) != "":
						stats.illegal += 1
						continue
					stats.n += 1
					# Anvil finished first (free: no flight), as in O069.
					_land[4] = 1.0
					_survey(4)
					var at := _snap()
					var opt := _search(8)
					var o_min: int = int(opt.min)
					stats.opt[o_min] = int(stats.opt.get(o_min, 0)) + 1
					_restore(at)
					var p := _follow(false)
					if p.error != "":
						stats.prod_err += 1
						gut.p("[o131] G %s prod error leave %s: %s" % [label, leave, p.error])
					var pe: int = (p.flights as Array).size() - o_min
					stats.prod[pe] = int(stats.prod.get(pe, 0)) + 1
					if pe > 0 and (stats.worst as Array).size() < 6:
						(stats.worst as Array).append("leave %s stored %s -> card %s vs optimal orders %s" % [leave, _stored_at(at), p.flights, (opt.orders as Dictionary).keys()])
					_restore(at)
					var q := _follow(true)
					if q.error != "":
						stats.picker_err += 1
						gut.p("[o131] G %s picker error leave %s: %s" % [label, leave, q.error])
					var qe: int = (q.flights as Array).size() - o_min
					stats.picker[qe] = int(stats.picker.get(qe, 0)) + 1
	gut.p("[o131] G %s: histories %d (illegal %d); optimum flights after Anvil %s; production card extra flights %s (errors %d); O069 picker extra %s (errors %d)" % [
		label, stats.n, stats.illegal, stats.opt, stats.prod, stats.prod_err, stats.picker, stats.picker_err])
	for w: String in stats.worst:
		gut.p("[o131]   " + w)
	return stats


func _stored_at(s: Dictionary) -> Array:
	var keep := _snap()
	_restore(s)
	var out := _stored()
	_restore(keep)
	return out


func test_g_gate_histories_pinned() -> void:
	var st := _run_g(PINNED, "pinned")
	assert_eq(int(st.illegal), 0)
	assert_eq((st.opt as Dictionary).keys(), [4], "after Anvil the optimum is always 4 returns")
	assert_eq(int(st.prod_err), 0)
	assert_eq(int(st.picker_err), 0)
	assert_eq((st.picker as Dictionary).keys(), [0], "O069 picker is optimal on every pinned gate history")


func test_g_gate_histories_codex_gates() -> void:
	var st := _run_g(CODEX, "codex 15/25/35/45")
	assert_eq(int(st.illegal), 0)
	assert_eq((st.opt as Dictionary).keys(), [4])
	assert_eq(int(st.prod_err), 0)
	assert_eq(int(st.picker_err), 0)
	assert_eq((st.picker as Dictionary).keys(), [0], "O069 picker is optimal on every Codex-gate history")


## Guard: the override never reaches the file on disk.
func test_override_is_memory_only() -> void:
	_set_table(CODEX)
	assert_almost_eq(Homeward.leave_pct(3), 0.45, 1e-9)
	var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/homeward.json"))
	for k: int in 4:
		assert_almost_eq(float(disk.planets[k].leave.pct), 0.15, 1e-9)

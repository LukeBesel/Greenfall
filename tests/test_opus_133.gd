extends GutTest
## O133 · Interrupt a queued remote chart with a second unlock and verify both meters once.
##
## A planet's chart beat (its exit beat: WREN's leave toast, its fuel and power in the home meters,
## StoryArc.given) lives in HomewardDirector's in-memory queue (record_survey -> _queue "exit" ->
## _pump when _quiet -> _exit_beat). This suite drives the real director with a stub world and
## searches every ordering (bounded BFS) of: the gate crossing on the planet Lumi stands on, an
## away-crew crossing on another visited planet, the system map or a modal held open, boarding
## (launching + the pad survey) with a successful or failed lift-off, landing on another planet
## (Homeward.travel_to_planet + a fresh director, as the scene change does), a drive purchase
## (Homeward.buy_drive + HomewardDirector.on_drive_built), a profile save/reload (fresh director,
## profile round trip) and the 3 s survey tick. Production calls only; the profile stays in memory.
##
## Fixtures (not play): live globe share via Homeward.hud_override; an away-crew crossing is the
## stored share raised to the gate (the predicates read the same clean_share either way); the
## rocket/map scene is not built (SystemMap.launch_blocker(null, k)); wallets are funded at purchase.
##
## Oracles per step: DOUBLE (a planet's leave line or meter toast twice), LOST (a credited exit
## beat disappears), METER (home meter != independent ledger of credited gifts, or decreases),
## WRONG (a leave line for a planet whose gate is shut), INCOHERENT (a gift credited while the next
## planet is not charted), UNPAID (Lumi has landed on planet k for the first time and, settled and
## quiet, planet k-1's gift is still missing: O063 D1), STALE (a planet's chart line heard after
## the planet it charts was already visited), OWED (settled and quiet, a visited planet's gate is
## open but its gift is not in the meters: deferred to the next landing there).

const DEPTH := 6
const KINDS := ["DOUBLE", "LOST", "METER", "WRONG", "INCOHERENT", "UNPAID", "STALE", "OWED"]
const STRUCTURAL := ["DOUBLE", "LOST", "METER", "WRONG", "INCOHERENT"]

var _keep: Array
var _profile: Dictionary
var _save: Dictionary
var _slot: int
var _cfg: Dictionary
var _said: Array[String] = []


class StoryBag extends Node:
	var wren: Wren
	var doc_view: Node
	var goals: Goals
	var field: Dictionary
	var objectives: Objectives
	var orbit: SliceOrbit
	var launching := false
	var modal := false

	func any_modal_open() -> bool:
		return modal


## One replay of an action path. Everything a step needs lives here.
class Run:
	var d: HomewardDirector
	var bag: StoryBag
	var map: SystemMap
	var live := 0.0
	var heard := {}  # planet -> leave lines heard
	var meters := 0  # meter toasts
	var ledger := Vector2i.ZERO
	var credited := {}
	var visited_at_hear := {}
	var arrived_first := -1
	var hits: Array[String] = []


func _listen(t: String, _kind: String) -> void:
	_said.append(t)


func before_all() -> void:
	_cfg = Homeward._cfg.duplicate(true)


func after_all() -> void:
	Homeward._cfg = _cfg


func before_each() -> void:
	_keep = [CradleMode.persist, Homeward.hud_override, Subtitles.current, GameState._income_log.duplicate(), PlanetCfg.current]
	_profile = CradleMode.profile.duplicate(true)
	_save = GameState.to_dict()
	_slot = SaveManager.slot
	EventBus.toast.connect(_listen)


func after_each() -> void:
	EventBus.toast.disconnect(_listen)
	CradleMode.profile = _profile
	GameState.from_dict(_save)
	SaveManager.slot = _slot
	CradleMode.persist = _keep[0]
	Homeward.hud_override = _keep[1]
	Subtitles.current = _keep[2]
	GameState._income_log = _keep[3]
	PlanetCfg.current = _keep[4]
	Homeward._cfg = _cfg.duplicate(true)


func _reset() -> void:
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	GameState._income_log = []
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.current_hub = 0
	Homeward.hud_override = -1.0
	Subtitles.current = null
	_said.clear()


func _gate(k: int) -> float:
	return Homeward.leave_pct(k)


func _pct(k: int, v: float) -> void:
	(Homeward.state()["pct"] as Dictionary)[str(Homeward.planet_def(k)["id"])] = v


func _stand(k: int) -> void:
	CradleMode.profile["current"] = Homeward.world_of(k)
	CradleMode.apply_current()
	PlanetCfg.current = str(Homeward.planet_def(k)["id"])


func _new_director(r: Run) -> void:
	r.bag = autofree(StoryBag.new())
	r.bag.wren = autofree(Wren.new())
	r.map = autofree(SystemMap.new())
	r.d = HomewardDirector.new()
	r.d.name = "HomewardDirector"
	r.bag.add_child(r.d)  # HomewardDirector.of(world), as attach() does (no tree: no _ready/_process)
	r.d.world = r.bag
	r.d.map = r.map


## Start states. "tide": on Tidewell just below its gate (Verdance, Ochre given, Mk V).
## "legacy": on Verdance with Mk VI; Tidewell and Rime visited but both below their gates and
## owed (a mixed legacy history: visited planets keep their routes). "ochre": on Ochre just below
## its gate, nothing beyond visited.
func _start(name: String) -> Run:
	_reset()
	var r := Run.new()
	Homeward.state()["drive"] = 5
	Homeward.mark_beat(StoryArc.exit_beat(0))
	_pct(0, maxf(0.15, _gate(0)))
	GameState.flags["verdance_repair_route"] = false
	var here := 0
	match name:
		"verdance":
			Homeward.state()["drive"] = 0
			(Homeward.state()["beats"] as Array).erase(StoryArc.exit_beat(0))
			_pct(0, _gate(0) - 0.01)
		"ochre":
			Homeward.make_planet_world(1)
			_pct(1, _gate(1) - 0.01)
			here = 1
		"tide":
			Homeward.make_planet_world(1)
			Homeward.make_planet_world(2)
			_pct(1, _gate(1))
			Homeward.mark_beat(StoryArc.exit_beat(1))
			_pct(2, _gate(2) - 0.01)
			here = 2
		"legacy":
			Homeward.make_planet_world(1)
			Homeward.make_planet_world(2)
			Homeward.make_planet_world(3)
			Homeward.state()["drive"] = 6
			_pct(1, _gate(1))
			Homeward.mark_beat(StoryArc.exit_beat(1))
			_pct(2, _gate(2) - 0.01)
			_pct(3, _gate(3) - 0.01)
			here = 0
	_stand(here)
	r.live = Homeward.stored_pct(here)
	Homeward.hud_override = r.live
	_new_director(r)
	for k: int in 4:
		r.visited_at_hear[k] = Homeward.world_of(k) >= 0
	for k: int in 5:
		if StoryArc.given(k):
			r.credited[k] = true
			r.ledger += StoryArc.gives(k)
	return r


func _actions() -> Array[String]:
	var out: Array[String] = ["cross", "tick", "map", "modal", "buy", "reload"]
	for k: int in 4:
		out.append("remote:%d" % k)
		out.append("fly:%d" % k)
		out.append("abort:%d" % k)
	return out


func _settle(r: Run) -> void:
	for i: int in 4:
		r.d._pump()


## Applies one action. Returns false when it is not legal in this state.
func _step(r: Run, a: String) -> bool:
	var here := Homeward.current_planet()
	var name := a.get_slice(":", 0)
	var k := int(a.get_slice(":", 1)) if ":" in a else -1
	match name:
		"cross":
			if r.live >= _gate(here) - Homeward.SHARE_EPS or _gate(here) <= 0.0:
				return false
			r.live = _gate(here)
			Homeward.hud_override = r.live
			r.d.record_survey(r.live)  # _check_departure's early checkpoint
		"tick":
			r.d.record_survey(r.live)  # the 3 s survey
		"map":
			r.map.is_open = not r.map.is_open
		"modal":
			r.bag.modal = not r.bag.modal
		"remote":
			if k == here or Homeward.world_of(k) < 0 or _gate(k) <= 0.0 or Homeward.stored_pct(k) >= _gate(k) - Homeward.SHARE_EPS:
				return false
			_pct(k, _gate(k))
		"buy":
			if Homeward.next_drive().is_empty():
				return false
			GameState.currencies = {"cubes": BigNum.from_float(1e15), "parts": BigNum.from_float(1e9)}
			if Homeward.drive_blocker() != "" or not Homeward.buy_drive():
				return false
			HomewardDirector.on_drive_built(r.bag, r.map.is_open)
		"reload":
			CradleMode.profile = str_to_var(var_to_str(CradleMode.profile))
			CradleMode.apply_current()
			_new_director(r)
		"fly", "abort":
			if k == here or SystemMap.launch_blocker(null, k) != "" or r.bag.launching:
				return false
			r.bag.launching = true
			r.d.record_survey(r.live)  # OrbitSites._begin_launch's pad survey
			if name == "abort":  # hop.depart_with failed: the scene stays
				r.bag.launching = false
				return true
			var first := Homeward.world_of(k) < 0
			if not Homeward.travel_to_planet(k, null):
				return false
			_stand(k)
			r.live = Homeward.stored_pct(k)
			Homeward.hud_override = r.live
			_new_director(r)
			r.d.check_soon()
			r.d.record_survey(r.live)  # the landing survey
			r.arrived_first = k if first else -1
			return true
		_:
			return false
	r.arrived_first = -1
	return true


func _hit(r: Run, kind: String) -> void:
	if not (kind in r.hits):
		r.hits.append(kind)


func _audit(r: Run, seen_from: int, settled: bool = false) -> void:
	var leave := {}
	for k: int in 4:
		leave[tr(str(Homeward.leave_def(k).get("toast", "")))] = k
	for i: int in range(seen_from, _said.size()):
		var t: String = _said[i]
		if leave.has(t):
			var k: int = leave[t]
			r.heard[k] = int(r.heard.get(k, 0)) + 1
			if int(r.heard[k]) > 1:
				_hit(r, "DOUBLE")
			if not StoryArc.leave_open(k):
				_hit(r, "WRONG")
			if bool(r.visited_at_hear.get(k + 1, false)):  # visited before this step
				_hit(r, "STALE")
		elif t.begins_with(StoryArc.format_meter(Vector2i.ZERO).get_slice(":", 0)):
			r.meters += 1
	for k: int in 4:
		r.visited_at_hear[k] = Homeward.world_of(k) >= 0
	for k: int in 5:
		var g := StoryArc.given(k)
		if r.credited.has(k) and not g:
			_hit(r, "LOST")
		if g and not r.credited.has(k):
			r.credited[k] = true
			r.ledger += StoryArc.gives(k)
		if g and k + 1 < 4 and not Homeward.charted(k + 1, Homeward.pct_list()):
			_hit(r, "INCOHERENT")
	if StoryArc.meter() != r.ledger:
		_hit(r, "METER")
	var quiet := not r.bag.launching and not r.bag.modal and not r.map.is_open
	if quiet:
		var f := r.arrived_first
		if f > 0 and Homeward.world_of(f) >= 0 and not StoryArc.given(f - 1):
			_hit(r, "UNPAID")
		for k: int in range(1, 4):
			if settled and Homeward.world_of(k) >= 0 and StoryArc.leave_open(k) and not StoryArc.given(k):
				_hit(r, "OWED")


func _key(r: Run) -> String:
	var pcts: Array = []
	var vis: Array = []
	for k: int in 4:
		pcts.append(snappedf(Homeward.stored_pct(k), 0.001))
		vis.append(Homeward.world_of(k) >= 0)
	var beats: Array = []
	for k: int in 5:
		beats.append(Homeward.beat_done(StoryArc.exit_beat(k)))
	var heard: Array = []
	for k: int in 4:
		heard.append(mini(int(r.heard.get(k, 0)), 2))
	return var_to_str([Homeward.current_planet(), vis, pcts, snappedf(r.live, 0.001), Homeward.drive(), beats,
		r.d._queue, r.map.is_open, r.bag.modal, r.bag.launching, heard, r.visited_at_hear, r.arrived_first, _sorted(r.hits)])


func _sorted(a: Array) -> Array:
	var b := a.duplicate()
	b.sort()
	return b


## Replays `path` from `start`; returns [legal, hits, key].
func _replay(start: String, path: Array) -> Array:
	var r := _start(start)
	_said.clear()
	for a: String in path:
		var from := _said.size()
		if not _step(r, a):
			return [false, [], ""]
		_audit(r, from)
	var key := _key(r)
	# Settle the final state (close holds, pump) and audit again: the quiet end of the story.
	var from2 := _said.size()
	r.map.is_open = false
	r.bag.modal = false
	r.d.record_survey(r.live)
	_settle(r)
	_audit(r, from2, true)
	return [true, r.hits, key]


## Bounded BFS over action paths; minimal witness per violation kind.
func _search(start: String) -> Dictionary:
	var counts := {}
	var witness := {}
	for kind: String in KINDS:
		counts[kind] = 0
	var seen := {}
	var frontier: Array = [[]]
	var nodes := 0
	var layers: Array = []
	var depth_max := int(OS.get_environment("O133_DEPTH")) if OS.get_environment("O133_DEPTH") != "" else DEPTH
	for depth: int in depth_max:
		var next: Array = []
		for path: Array in frontier:
			for a: String in _actions():
				var p: Array = path.duplicate()
				p.append(a)
				var res := _replay(start, p)
				if not res[0]:
					continue
				var key: String = res[2]
				if seen.has(key):
					continue
				seen[key] = true
				nodes += 1
				for kind: String in res[1]:
					counts[kind] = int(counts[kind]) + 1
					if not witness.has(kind):
						witness[kind] = p
				next.append(p)
		layers.append(next.size())
		frontier = next
	_reset()
	return {"nodes": nodes, "counts": counts, "witness": witness, "layers": layers}


func _report(tag: String, res: Dictionary) -> void:
	gut.p("[o133] %s: %d states (new per depth %s); %s" % [tag, int(res["nodes"]), str(res["layers"]), str(res["counts"])])
	for kind: String in res["witness"]:
		gut.p("[o133]   %s minimal: %s" % [kind, " ".join(res["witness"][kind])])


func _structural_clean(res: Dictionary) -> void:
	for kind: String in STRUCTURAL:
		assert_eq(int(res["counts"][kind]), 0, "%s: %s" % [kind, str(res["witness"].get(kind, []))])


func test_data_is_what_the_search_assumes() -> void:
	for k: int in 4:
		assert_gt(_gate(k), 0.0, "planet %d has a share gate" % k)
		assert_ne(str(Homeward.leave_def(k).get("toast", "")), "")
		assert_ne(StoryArc.gives(k), Vector2i.ZERO)
	assert_true(Homeward.planet_open(3))


func test_search_from_tidewell() -> void:
	var res := _search("tide")
	_report("tide (pinned gates)", res)
	_structural_clean(res)
	assert_gt(int(res["nodes"]), 100)


## Verdance below its gate, no drive: the first chart (Ochre) against Mk V, map, reload, launch.
func test_search_from_verdance() -> void:
	var res := _search("verdance")
	_report("verdance (pinned gates)", res)
	_structural_clean(res)
	assert_gt(int(res["nodes"]), 20)


func test_search_from_ochre() -> void:
	var res := _search("ochre")
	_report("ochre (pinned gates)", res)
	_structural_clean(res)
	assert_gt(int(res["nodes"]), 100)


func test_search_legacy_two_remote_charts() -> void:
	var res := _search("legacy")
	_report("legacy (pinned gates)", res)
	_structural_clean(res)
	assert_gt(int(res["nodes"]), 100)


## Codex's local departure targets 15/25/35/45 % (isolated in-memory fixture; shared data untouched).
func test_search_local_targets_15_25_35_45() -> void:
	var targets := [0.15, 0.25, 0.35, 0.45]
	for k: int in 4:
		var lv: Dictionary = Homeward.planets()[k]["leave"]
		lv["pct"] = targets[k]
	for dd: Dictionary in Homeward.drive_defs():
		var req: Variant = dd.get("requires_planet_pct")
		if req is Array and (req as Array).size() >= 2 and int(req[0]) < 4:
			req[1] = targets[int(req[0])]
	assert_almost_eq(Homeward.leave_pct(2), 0.35, 1e-9)
	for start: String in ["tide", "legacy"]:
		var res := _search(start)
		_report("%s (15/25/35/45)" % start, res)
		_structural_clean(res)



## Replays a path and returns the run state for direct assertions (no final settle).
func _play(start: String, path: Array) -> Run:
	var r := _start(start)
	_said.clear()
	for a: String in path:
		var from := _said.size()
		assert_true(_step(r, a), "legal: %s in %s" % [a, str(path)])
		_audit(r, from)
	return r


func _fixed() -> bool:
	var probe := HomewardDirector.new()
	var yes := probe.has_method("_owed_exits")  # O063's diff (2a05eb75 locally)
	probe.free()
	return yes


func _lines_of(k: int) -> int:
	return _said.count(tr(str(Homeward.leave_def(k)["toast"])))


## Minimal (BFS) repro 1: Tidewell's chart beat is queued behind the open system map; the second
## unlock (Mk VI bought from the map) and the launch to Rime follow before any quiet moment.
## Base: Rime is reached with Tidewell's fuel and power missing (UNPAID), and the chart line plays
## stale when Lumi lands back on Tidewell. O063: credited once, silently, on Rime (Rime visited).
func test_repro_chart_behind_map_then_drive_then_launch() -> void:
	var m0 := StoryArc.meter()
	var r := _play("tide", ["map", "cross", "buy"])
	assert_eq(r.d._queue, ["exit"] as Array[String], "the chart waits behind the map")
	assert_eq(Homeward.drive(), 6)
	assert_eq(SystemMap.launch_blocker(null, 3), "")
	m0 = StoryArc.meter()
	assert_true(_step(r, "fly:3"))
	_settle(r)
	if _fixed():
		assert_true(StoryArc.given(2), "O063: Tidewell credited on Rime")
		assert_eq(StoryArc.meter(), m0 + StoryArc.gives(2))
		assert_eq(_lines_of(2), 0, "silent: Rime is already visited")
	else:
		gut.p("[o133] repro 1 base: on Rime, Tidewell given=%s meter %s" % [StoryArc.given(2), StoryArc.meter_text()])
		assert_false(StoryArc.given(2), "base: Tidewell's gift is missing on Rime")
		assert_eq(StoryArc.meter(), m0)
	var m1 := StoryArc.meter()
	assert_true(_step(r, "fly:2"))
	_settle(r)
	assert_true(StoryArc.given(2), "paid by the Tidewell landing at the latest")
	assert_eq(StoryArc.meter(), m0 + StoryArc.gives(2), "exactly once")
	assert_eq(_lines_of(2), 0 if _fixed() else 1, "base says 'We have the chart for Rime' after Rime")
	assert_true(_step(r, "reload"))
	assert_true(_step(r, "tick"))
	_settle(r)
	assert_eq(StoryArc.meter(), m0 + StoryArc.gives(2), "a reload pays nothing twice")
	assert_eq(_lines_of(2), 0 if _fixed() else 1)
	assert_ne(m1, Vector2i(-1, -1))


## Minimal repro 2 (one step shorter): Ochre's chart behind the map, launch to Tidewell at once.
func test_repro_chart_behind_map_then_launch() -> void:
	var r := _play("ochre", ["map", "cross"])
	var m0 := StoryArc.meter()
	assert_eq(r.d._queue, ["exit"] as Array[String])
	assert_true(_step(r, "fly:2"))
	_settle(r)
	assert_eq(StoryArc.given(1), _fixed(), "base loses Ochre's gift at boarding; O063 pays it on Tidewell")
	assert_eq(StoryArc.meter(), m0 + (StoryArc.gives(1) if _fixed() else Vector2i.ZERO))


## Two away-crew charts owed at once (mixed legacy history: Tidewell and Rime visited, both below
## their gates, Lumi on Verdance), interrupted by the map, a reload and a modal. Each meter is paid
## exactly once; Tidewell's (stale: Rime visited) silently, Rime's with its line.
func test_two_remote_charts_interrupted_pay_once() -> void:
	var m0 := StoryArc.gives(0) + StoryArc.gives(1)  # Verdance and Ochre in the legacy start
	var r := _play("legacy", ["remote:2", "map", "tick", "remote:3", "tick", "reload", "modal", "tick"])
	# Held by the map, then a reload (queue gone), then a modal: Rime's line has not played anywhere.
	assert_eq(_lines_of(3), 0)
	assert_false(StoryArc.given(3), "Rime's chart is still pending behind the modal")
	assert_eq(StoryArc.given(2), _fixed(), "O063 credits the stale Tidewell chart silently even behind the map")
	assert_true(_step(r, "modal"))
	assert_true(_step(r, "tick"))
	_settle(r)
	assert_true(_step(r, "reload"))
	assert_true(_step(r, "tick"))
	_settle(r)
	if _fixed():
		assert_true(StoryArc.given(2) and StoryArc.given(3))
		assert_eq(StoryArc.meter(), m0 + StoryArc.gives(2) + StoryArc.gives(3), "both meters, once")
		assert_eq(_lines_of(2), 0, "Tidewell's chart is stale (Rime visited): silent")
		assert_eq(_lines_of(3), 1, "Rime's chart line once")
	else:
		gut.p("[o133] two remote charts on base: given T=%s R=%s, meter %s" % [StoryArc.given(2), StoryArc.given(3), StoryArc.meter_text()])
		assert_eq(StoryArc.meter(), m0, "base: neither is paid until Lumi lands there")
	assert_true(_step(r, "fly:2"))
	_settle(r)
	assert_true(_step(r, "fly:3"))
	_settle(r)
	assert_eq(StoryArc.meter(), m0 + StoryArc.gives(2) + StoryArc.gives(3), "after both landings: exactly once each")
	assert_eq(_lines_of(3), 1, "Rime's line once")
	assert_eq(_lines_of(2), 0 if _fixed() else 1)

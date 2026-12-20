extends GutTest
## O132 · Mix old earned charts with new departure thresholds and missing exit beats.
##
## A legacy profile earned its charts (exit beats, stored %) under the pinned leave gates of
## 6762a034 (data/homeward.json planets[k].leave.pct = 15% on Verdance, Ochre, Tidewell, Rime).
## Codex's local targets are 15/25/35/45%. This fixture evaluates both tables on the same saves.
##
## Threshold override (no shared data is edited): Homeward.cfg() caches data/homeward.json in a
## static dictionary. _set_table() writes planets[k].leave.pct into that in-memory cache only, and
## after_each() puts the pinned values back. Every production predicate (leave_pct, leave_ready,
## charted, discovered_of, departure_blocker, progress_blocker, sanitize's legacy migration) reads
## leave_pct through that cache, so it sees the override exactly as it would see a data change.
##
## Production calls only: Homeward.sanitize (load path, legacy and whole-cell saves),
## Homeward.store_current / StoryArc.leave_open (as HomewardDirector.record_survey marks the exit
## beat), SystemMap.launch_blocker(null, k), Homeward.discovered, Homeward.progress_blocker (Mk V/VI),
## Homeward.drive_blocker(true) (Mk VII), StoryArc.meter / given / next_unfinished / route_hint,
## Objectives._onward_flight (compact card's "Fly to X"), Objectives.home_route.

const PINNED: Array[float] = [0.15, 0.15, 0.15, 0.15]
const NEW: Array[float] = [0.15, 0.25, 0.35, 0.45]
## Stored credit around every threshold of both tables.
const CREDIT: Array[float] = [0.10, 0.1499, 0.15, 0.20, 0.2499, 0.25, 0.30, 0.3499, 0.35, 0.40, 0.4499, 0.45, 0.60]
## Reduced grid for the full cross product over four worlds.
const CROSS: Array[float] = [0.1499, 0.15, 0.30, 0.45]

## Set by the proposed-patch run (env O132_EXPECT_FIXED=1): the defect assertions flip.
var _expect_fixed := OS.get_environment("O132_EXPECT_FIXED") == "1"

var _keep: Array
var _profile: Dictionary
var _pinned_leave: Array = []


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


## In-memory override of the leave gates (see the header). Never written to disk.
func _set_table(t: Array) -> void:
	for k: int in 4:
		(Homeward.planets()[k]["leave"] as Dictionary)["pct"] = float(t[k])


# --- Saves ---------------------------------------------------------------------------------------

## A raw saved homeward dict (as JSON would hold it) plus the visited prefix and current planet.
## save = {pct: [5], beats: [bool x5], visited: n (planets 0..n-1 have worlds), current: k,
##         drive: int, legacy: bool (whole_cells false)}
func _raw(save: Dictionary) -> Dictionary:
	var pct := {}
	var beats: Array = []
	for k: int in 5:
		var id := str(Homeward.planet_def(k).id)
		if float(save.pct[k]) > 0.0:
			pct[id] = float(save.pct[k])
		if bool(save.beats[k]):
			beats.append(StoryArc.exit_beat(k))
	var techs: Array = []
	# Tools already earned in the original play (pinned at 25% on their source).
	for t: Dictionary in Homeward.tech_defs():
		var src := Homeward.planet_index(str(t.planet))
		if float(save.pct[src]) >= float(t.at) - 1e-9:
			techs.append(str(t.id))
	var raw := {"pct": pct, "beats": beats, "relics": [], "techs": techs, "drive": int(save.drive), "seen": []}
	if not bool(save.legacy):
		raw["whole_cells"] = true
	return raw


## Loads `save` under the active table: the profile load path (Homeward.sanitize) then worlds.
func _load(save: Dictionary) -> void:
	CradleMode.profile = CradleMode.default_profile()
	var raw := _raw(save)
	for k: int in range(1, int(save.visited)):
		Homeward.make_planet_world(k)
	CradleMode.profile["homeward"] = Homeward.sanitize(JSON.parse_string(JSON.stringify(raw)))
	CradleMode.profile["current"] = Homeward.world_of(int(save.current))


## Everything the player can see or do in this state.
func _observe() -> Dictionary:
	var o := {}
	var launch: Array = []
	var disc: Array = []
	for k: int in 5:
		launch.append(SystemMap.launch_blocker(null, k))
		disc.append(Homeward.discovered(k))
	o.launch = launch
	o.disc = disc
	o.meter = StoryArc.meter()
	o.given = StoryArc.given_ids()
	var onward := Objectives._onward_flight()
	o.onward = int(onward.get("_onward", -1))
	o.next = StoryArc.next_unfinished()
	o.hint = StoryArc.route_hint()
	o.mk5 = Homeward.progress_blocker(Homeward.drive_def(5)) if Homeward.drive() < 5 else ""
	o.mk6 = Homeward.progress_blocker(Homeward.drive_def(6)) if Homeward.drive() < 6 else ""
	return o


## Lumi on planet k and the periodic survey: store the land share, the exit beat once the way
## onward is open (HomewardDirector.record_survey; the "exit" queue entry plays via _exit_beat).
func _survey(k: int, land: float) -> void:
	Homeward.store_current(land)
	if not Homeward.beat_done(StoryArc.exit_beat(k)) and StoryArc.leave_open(k):
		Homeward.mark_beat(StoryArc.exit_beat(k))


## Greedy fixpoint from the loaded state (every predicate is monotone in credit, tools and beats,
## so cleaning each landed world to its cap and flying to any legal world that still has something
## to give reaches the maximal state). Returns {ok, why, flights, meter_max, beat_dups}.
func _reach_mk7() -> Dictionary:
	var out := {"ok": false, "why": "", "flights": 0, "meter_max": Vector2i.ZERO, "beat_dups": 0}
	for step in 60:
		var here := Homeward.current_planet()
		_survey(here, 1.0)
		var m := StoryArc.meter()
		out.meter_max = Vector2i(maxi(out.meter_max.x, m.x), maxi(out.meter_max.y, m.y))
		for d: int in [5, 6]:
			if Homeward.drive() == d - 1 and Homeward.progress_blocker(Homeward.drive_def(d)) == "":
				Homeward.state()["drive"] = d
		# A destination that still has something to give: a new world first, else a visited world
		# whose cap is above its credit or whose exit beat is owed (no ping-pong between capped worlds).
		var dest := -1
		for pass_new: bool in [true, false]:
			for k: int in 5:
				if dest >= 0 or k == here or SystemMap.launch_blocker(null, k) != "":
					continue
				var fresh := Homeward.world_of(k) < 0
				var grows := Homeward.cap_for(k) > Homeward.stored_pct(k) + 1e-9
				if (fresh if pass_new else (grows or not StoryArc.given(k))):
					dest = k
		if dest < 0:
			break
		if Homeward.world_of(dest) < 0:
			Homeward.make_planet_world(dest)
		CradleMode.profile["current"] = Homeward.world_of(dest)
		out.flights += 1
	var beats: Array = Homeward.state()["beats"]
	var uniq := {}
	for b: Variant in beats:
		uniq[b] = true
	out.beat_dups = beats.size() - uniq.size()
	if Homeward.current_planet() != 0:
		var why0 := SystemMap.launch_blocker(null, 0)
		if why0 != "":
			out.why = "cannot fly home: " + why0
			return out
		CradleMode.profile["current"] = 0
		out.flights += 1
	var why := Homeward.drive_blocker(true)
	out.ok = why == ""
	out.why = why
	return out


func _eval(save: Dictionary, table: Array) -> Dictionary:
	_set_table(table)
	_load(save)
	var o := _observe()
	o.stored = []
	for k: int in 5:
		o.stored.append(Homeward.stored_pct(k))
	var r := _reach_mk7()
	o.mk7 = r
	return o


# --- Enumeration ----------------------------------------------------------------------------------

## Family P: the frontier world j (0..3) at every credit of CREDIT, its exit beat given or missing,
## the next world visited or not; earlier worlds legacy-earned at 60% with their beats; current
## planet Verdance, j or j+1; drive at the legal minimum or Mk VI; legacy and whole-cell saves.
func _family_p() -> Array:
	var saves: Array = []
	for j: int in 4:
		for c: float in CREDIT:
			for beat: bool in [true, false]:
				for nxt: bool in [false, true]:
					var visited := j + 2 if nxt else j + 1
					var currents := {0: true, j: true}
					if nxt:
						currents[j + 1] = true
					var need_drive := 5 if visited > 1 or j > 0 else 5
					if visited > 3:
						need_drive = 6
					var drives := {need_drive: true, 6: true}
					for cur: int in currents:
						for dr: int in drives:
							for legacy: bool in [true, false]:
								var pct := [0.0, 0.0, 0.0, 0.0, 0.0]
								var beats := [false, false, false, false, false]
								for i: int in j:
									pct[i] = 0.60
									beats[i] = true
								pct[j] = c
								beats[j] = beat
								if nxt:
									pct[j + 1] = 0.10
								saves.append({"pct": pct, "beats": beats, "visited": visited, "current": cur,
									"drive": dr, "legacy": legacy, "family": "P", "j": j})
	return saves


## Family X: all five worlds visited (a legacy campaign that reached Anvil), every combination of
## CROSS credit and beat given/missing on Verdance..Rime (pinned-legal only: 7^4 = 2401), Anvil at
## 25% (Heat Core) with its own beat missing, current planet Verdance or Anvil, legacy save.
func _family_x() -> Array:
	var saves: Array = []
	var n := CROSS.size()
	for code: int in int(pow(n * 2, 4)):
		var pct := [0.0, 0.0, 0.0, 0.0, 0.25]
		var beats := [false, false, false, false, false]
		var c := code
		for k: int in 4:
			pct[k] = CROSS[c % n]
			c /= n
			beats[k] = c % 2 == 1
			c /= 2
		var cand := {"pct": pct, "beats": beats}
		if not _pinned_legal(cand):
			continue  # family P covers the synthetic (beat below its gate) shapes
		for cur: int in [0, 4]:
			saves.append({"pct": pct, "beats": beats, "visited": 5, "current": cur, "drive": 6,
				"legacy": true, "family": "X", "j": -1})
	return saves


## Whether the pinned table could have produced this save (an exit beat needs its gate open at
## the time; a visited next world needs the chart, possibly from away crews: stored may lag).
func _pinned_legal(s: Dictionary) -> bool:
	for k: int in 4:
		# sanitize's legacy slack: a pre-whole-cell save within 0.0001 of the gate counted as open.
		var slack := 0.0001 if bool(s.get("legacy", false)) else 1e-9
		if bool(s.beats[k]) and float(s.pct[k]) < PINNED[k] - slack:
			return false
	return true


func _classify(s: Dictionary, p: Dictionary, n: Dictionary) -> Array[String]:
	var bad: Array[String] = []
	for k: int in range(1, 5):
		var unvisited := k >= int(s.visited)
		# L1: legacy chart credit lost: the save earned (and was paid) the way onward from k-1,
		# the pinned game lets it launch, the new table refuses.
		if unvisited and bool(s.beats[k - 1]) and p.launch[k] == "" and n.launch[k] != "":
			bad.append("L1 chart lost %d->%d" % [k - 1, k])
		# Reverse: new table launches where pinned did not (credit invented).
		if unvisited and p.launch[k] != "" and n.launch[k] == "" and int(s.current) != k:
			bad.append("L0 chart invented %d" % k)
	# L2: Mk VI (Tidewell's gate) lost although tidewell_exit was paid.
	if Homeward.drive_def(6) and int(s.drive) == 5 and bool(s.beats[2]) and p.mk6 == "" and n.mk6 != "":
		bad.append("L2 Mk VI lost")
	for o: Dictionary in [p, n]:
		var tag := "pinned" if o == p else "new"
		# S1: the compact card offers a flight the map refuses.
		if o.onward >= 0 and o.launch[o.onward] != "":
			bad.append("S1 %s card Fly to %d but '%s'" % [tag, o.onward, o.launch[o.onward]])
		# M1: meters exceed the distinct gifts or the need (double pay).
		var m: Vector2i = o.meter
		if m != StoryArc.meter_of(o.given):
			bad.append("M1 %s meter %s" % [tag, m])
		var mm: Vector2i = o.mk7.meter_max
		if mm.x > StoryArc.need().x or mm.y > StoryArc.need().y:
			bad.append("M1 %s meter max %s" % [tag, o.mk7.meter_max])
		if int(o.mk7.beat_dups) > 0:
			bad.append("M2 %s duplicated beat" % tag)
		# R1 / B1: Mk VII unreachable, a missing exit beat never replayed.
		if not bool(o.mk7.ok):
			bad.append("R1 %s Mk VII: %s" % [tag, o.mk7.why])
	return bad


func _run(saves: Array) -> Dictionary:
	var counts := {}
	var first := {}
	var legal := 0
	for s: Dictionary in saves:
		var p := _eval(s, PINNED)
		var n := _eval(s, NEW)
		var leg := _pinned_legal(s)
		if leg:
			legal += 1
		for b: String in _classify(s, p, n):
			var key := b.get_slice(" ", 0) + (" " if leg else " synthetic ")
			counts[key] = int(counts.get(key, 0)) + 1
			if b.begins_with("L") and leg:
				var detail := "%s | %s cur %d drive %d" % [b, "legacy" if bool(s.legacy) else "whole", int(s.current), int(s.drive)]
				counts[detail] = int(counts.get(detail, 0)) + 1
			if not first.has(key) or _weight(s) < _weight(first[key].save):
				first[key] = {"save": s, "why": b, "pinned": _brief(p), "new": _brief(n)}
	return {"n": saves.size(), "legal": legal, "counts": counts, "first": first}


## Smaller = simpler counterexample (fewer visited worlds, Verdance current, whole-cell save).
func _weight(s: Dictionary) -> float:
	var w := float(s.visited) * 10.0 + float(s.current) + (0.5 if bool(s.legacy) else 0.0) + float(s.drive - 5)
	for k: int in 5:
		w += float(s.pct[k])
	return w


func _brief(o: Dictionary) -> Dictionary:
	return {"launch": o.launch, "disc": o.disc, "meter": o.meter, "onward": o.onward, "next": o.next,
		"mk6": o.mk6, "stored": o.stored, "mk7": o.mk7.ok, "mk7_why": o.mk7.why}


# --- Tests -----------------------------------------------------------------------------------------

func test_override_reaches_production_predicates() -> void:
	_set_table(NEW)
	assert_almost_eq(Homeward.leave_pct(1), 0.25, 1e-9)
	assert_almost_eq(Homeward.leave_pct(3), 0.45, 1e-9)
	_set_table(PINNED)
	assert_almost_eq(Homeward.leave_pct(2), 0.15, 1e-9)
	# The data file itself is untouched.
	var disk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/homeward.json"))
	for k: int in 4:
		assert_almost_eq(float(disk.planets[k].leave.pct), 0.15, 1e-9, "data/homeward.json planet %d" % k)


func test_pinned_table_has_no_defects() -> void:
	# Control: the pinned table against itself finds nothing (teeth for the classifier).
	var saves := _family_p()
	var bad := 0
	for s: Dictionary in saves:
		if not _pinned_legal(s):
			continue
		var p := _eval(s, PINNED)
		for b: String in _classify(s, p, p):
			bad += 1
			if bad <= 3:
				gut.p("pinned control: %s %s" % [b, s])
	assert_eq(bad, 0, "pinned vs pinned on %d saves" % saves.size())


func test_family_p_frontier() -> void:
	var r := _run(_family_p())
	gut.p("P: %d saves (%d pinned-legal) counts %s" % [r.n, r.legal, r.counts])
	for key: String in r.first:
		gut.p("P minimal %s: %s" % [key, r.first[key]])
	var lost := int(r.counts.get("L1 ", 0)) + int(r.counts.get("L2 ", 0))
	if _expect_fixed:
		assert_eq(lost, 0, "legacy chart credit kept")
	else:
		assert_gt(lost, 0, "F1 reproduced: legacy chart credit lost under 15/25/35/45")
	for key: String in ["S1 ", "M1 ", "M2 ", "R1 ", "L0 "]:
		assert_eq(int(r.counts.get(key, 0)), 0, key + "on pinned-legal saves")


func test_family_x_cross_product() -> void:
	var r := _run(_family_x())
	gut.p("X: %d saves (%d pinned-legal) counts %s" % [r.n, r.legal, r.counts])
	for key: String in r.first:
		gut.p("X minimal %s: %s" % [key, r.first[key]])
	for key: String in ["S1 ", "M1 ", "M2 ", "R1 ", "L0 ", "L1 ", "L2 "]:
		assert_eq(int(r.counts.get(key, 0)), 0, key + "on pinned-legal saves")


## Minimal repro F1: Ochre left at 20% under the pinned gate (ochre_exit played: fuel 1, power 3,
## "Tidewell is open"), Tidewell never visited. Under 15/25/35/45 the map refuses Tidewell.
func test_minimal_repro_chart_lost() -> void:
	var s := {"pct": [0.60, 0.20, 0.0, 0.0, 0.0], "beats": [true, true, false, false, false], "visited": 2,
		"current": 1, "drive": 5, "legacy": false}
	var p := _eval(s, PINNED)
	assert_eq(p.launch[2], "", "pinned: Tidewell launchable")
	var n := _eval(s, NEW)
	gut.p("new table: Tidewell launch '%s', gives '%s', meter %s, onward %d" % [n.launch[2], StoryArc.gives_text(1), n.meter, n.onward])
	assert_eq(n.meter, Vector2i(3, 5), "the Ochre gift stays paid either way (no double pay, no loss)")
	if _expect_fixed:
		assert_eq(n.launch[2], "", "legacy chart kept")
		assert_eq(n.onward, 2, "card: Fly to Tidewell")
	else:
		assert_ne(n.launch[2], "", "F1: legacy chart lost")
		assert_eq(n.onward, -1, "no onward card")


## Minimal repro F2: Tidewell left at 20% with tidewell_exit played, Mk VI not bought.
func test_minimal_repro_mk6_lost() -> void:
	var s := {"pct": [0.60, 0.60, 0.20, 0.0, 0.0], "beats": [true, true, true, false, false], "visited": 3,
		"current": 2, "drive": 5, "legacy": false}
	var p := _eval(s, PINNED)
	assert_eq(p.mk6, "", "pinned: Mk VI buyable")
	var n := _eval(s, NEW)
	gut.p("new table: Mk VI '%s'" % n.mk6)
	if _expect_fixed:
		assert_eq(n.mk6, "", "legacy Mk VI gate kept")
	else:
		assert_ne(n.mk6, "", "F2: Mk VI gate re-closed")


## A missing exit beat is replayed on the next survey of that world under either table, exactly once.
func test_missing_beat_replays_once() -> void:
	for table: Array in [PINNED, NEW]:
		for k: int in range(1, 4):
			var pct := [0.60, 0.60, 0.60, 0.60, 0.0]
			var beats := [true, true, true, true, false]
			beats[k] = false
			pct[k] = 0.10
			var s := {"pct": pct, "beats": beats, "visited": 4, "current": k, "drive": 6, "legacy": true}
			_set_table(table)
			_load(s)
			var m0 := StoryArc.meter()
			_survey(k, float(table[k]) - 0.001)
			assert_eq(StoryArc.meter(), m0, "below the gate: no gift (%d, %s)" % [k, table])
			_survey(k, float(table[k]))
			assert_eq(StoryArc.meter(), m0 + StoryArc.gives(k), "at the gate: one gift (%d, %s)" % [k, table])
			_survey(k, 0.70)
			assert_eq(StoryArc.meter(), m0 + StoryArc.gives(k), "no second gift (%d)" % k)

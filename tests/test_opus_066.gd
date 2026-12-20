extends GutTest
## O066 · Rime departure and immediate return; first Anvil research costs.
## Fixture on production predicates. The real flights are tools/opus/o066
## (Rime -> Anvil -> Rime with HomewardDirector.launch_planet; see docs/opus/O066.md).

var _profile: Dictionary
var _gs: Dictionary
var _persist: bool
var _planet: String
var _income: Array


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_gs = GameState.to_dict()
	_income = GameState._income_log.duplicate()
	_persist = CradleMode.persist
	_planet = PlanetCfg.current
	CradleMode.persist = false
	Homeward.hud_override = -1.0


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.from_dict(_gs)
	GameState._income_log = _income
	CradleMode.persist = _persist
	PlanetCfg.current = _planet
	Homeward.hud_override = -1.0


## A first landing on planet k, every earlier world left just past its gate
## (Homeward.travel_to_planet's order for an unvisited planet, as test_opus_005).
func _first_landing(k: int) -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	var s := Homeward.state()
	for j: int in k:
		s["pct"][str(Homeward.planet_def(j)["id"])] = Homeward.leave_pct(j)
	s["drive"] = int(Homeward.planet_def(k).get("nav", 0))
	for j: int in range(1, k):
		var w := Homeward.make_planet_world(j)
		w["slot"] = 100 + j
	var carry := CradleMode._carry_flags()
	carry["rocket_tier"] = 1
	Homeward.make_planet_world(k)
	CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	PlanetCfg.current = str(Homeward.planet_def(k)["id"])
	CradleMode.prepare_new_world_state(carry)
	Homeward.queue_rocket_arrival(k)


func _open(lines: PackedStringArray) -> Array:
	var open: Array = []
	for id: String in Research.shown_ids():
		if Research.has(id):
			continue
		var why := Research.reason(id)
		lines.append("%s t%d %.0f: %s" % [id, int(Research.def(id).get("tier", 0)), Research.cost(id).to_float(), why if why != "" else "OK"])
		if why == "":
			open.append([Research.cost(id).to_float(), id])
	open.sort()
	return open


func test_first_anvil_research_is_affordable_on_landing_and_every_lock_names_its_way() -> void:
	for k: int in [3, 4]:
		_first_landing(k)
		var pid := str(Homeward.planet_def(k)["id"])
		var money := GameState.get_currency("cubes").to_float()
		var lines: PackedStringArray = []
		var open := _open(lines)
		gut.p("[O066] %s first landing: money %.0f, research done %d, shown %d (done %d): %s" % [pid, money,
			Research.done_list().size(), Research.shown_ids().size(), Research.shown_done(), " | ".join(lines)])
		assert_false(open.is_empty(), "%s: some research can start on landing" % pid)
		if open.is_empty():
			continue
		var first: float = float(open[0][0])
		var n_afford := 0
		var spend := money
		for o: Array in open:
			if float(o[0]) <= spend:
				spend -= float(o[0])
				n_afford += 1
		gut.p("[O066] %s cheapest open %s at %.0f (%.1f%% of the arrival money); the arrival money buys %d of %d open nodes" % [pid, str(open[0][1]), first, 100.0 * first / money, n_afford, open.size()])
		assert_lte(first, money, "%s: the first research costs no more than the arrival money" % pid)
		# Every locked node says how to open it: a prerequisite, or a tool from a named planet.
		for id: String in Research.shown_ids():
			var why := Research.reason(id)
			if Research.has(id) or why == "":
				continue
			var ok := why.begins_with("Needs ") or why.begins_with("Earn ") or why == "Already queued"
			assert_true(ok, "%s %s: '%s'" % [pid, id, why])
			assert_false(why.begins_with("Needs base level"), "%s %s gated by base level" % [pid, id])


func test_anvil_research_tier_grant_covers_every_rime_node() -> void:
	_first_landing(3)
	var rime_open: Array[String] = []
	for id: String in Research.ids():
		if not Research.has(id) and not Research.is_story(id):
			rime_open.append(id)
	_first_landing(4)
	var paid_twice: Array[String] = []
	var still_open: Array[String] = []
	for id: String in rime_open:
		if Research.has(id):
			paid_twice.append(id)
		else:
			still_open.append(id)
	gut.p("[O066] open on Rime at landing: %d; granted free on Anvil's landing: %s" % [rime_open.size(), str(paid_twice)])
	assert_eq(paid_twice.size() + still_open.size(), rime_open.size())
	for id: String in paid_twice:
		assert_lt(int(Research.def(id).get("tier", 0)), 5, "%s comes with Anvil's research_tier 5" % id)


## Immediate return: the Rime record's away seconds after a short Anvil stay.
## Real-run values (tools/opus/o066): 8.9 s and 14.2 s (12 s stays), 152.3 / 152.7 s (150 s stays).
func test_immediate_return_claims() -> void:
	var cases := [[8.9, false], [14.2, false], [119.9, false], [120.0, true], [152.7, true]]
	for c: Array in cases:
		var w := {"away_s": float(c[0])}
		var claim := RemoteProgress.landing_claim(w, 0)
		gut.p("[O066] Rime away %.1f s -> claim %s" % [float(c[0]), str(claim)])
		assert_eq(not claim.is_empty(), bool(c[1]), "%.1f s" % float(c[0]))
	# Ten immediate round trips of 14.2 s: 142 s of Rime crew time is played elsewhere and
	# none of it is ever paid, because arrive() erases away_s with each short claim.
	var played := 0.0
	var paid := 0.0
	for i: int in 10:
		var w := {"away_s": 14.2}
		played += 14.2
		var claim := RemoteProgress.landing_claim(w, i)
		paid += float(claim.get("seconds", 0.0))
	gut.p("[O066] 10 immediate returns: %.1f s away, %.1f s paid" % [played, paid])
	assert_eq(paid, 0.0, "O021 F1 (min_away_s erases short stays) holds for Rime round trips")

extends GutTest
## O069 · Complete Anvil with each earlier planet partially clean in turn. Verify the next
## reachable return and the final tool (Heat Core, Anvil at 25%).
##
## Fixture on production predicates and mutators only: Homeward.store_current (the survey record,
## caps and tool grants), StoryArc.leave_open / exit beats (as HomewardDirector.record_survey),
## Objectives.home_route (the card's route), StoryArc.next_unfinished / route_hint,
## SystemMap.launch_blocker (w = null), Homeward.unlocked, Homeward.drive_blocker (Mk VII).
## Each earlier planet has two numbers: its LAND share (what the HUD would read on landing) and its
## stored credit (the best survey record, capped by missing tools). The profile is in memory only.
##
## Families:
##   A "in turn": one earlier planet partial at several land levels, the others fully restored
##     where the tools allow it; Anvil is completed last.
##   B grid: every earlier planet at a land level from LEVELS (5^4 = 625 histories), no revisit
##     before Anvil is completed (the earlier planets keep their pre-Heat-Core caps).
##   C away crews: Ochre left below its gate, its crews reach 15% while Lumi is elsewhere
##     (RemoteProgress on a synthetic globe snapshot), so Ochre's exit beat never plays.

const LEVELS: Array[float] = [0.15, 0.20, 0.25, 0.60, 1.0]

var _keep: Array
var _profile: Dictionary
## Land share per planet (index 0..4): what the HUD reads on landing there.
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


func after_each() -> void:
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


# --- Model ---------------------------------------------------------------------------------------

## Lumi stands on planet k and the periodic survey runs (HomewardDirector.record_survey): the
## stored credit rises to the land share (capped by the tools) and the exit beat plays once the
## way onward is open.
func _land_on(k: int) -> Array[int]:
	CradleMode.profile["current"] = k
	var got := Homeward.store_current(_land[k])
	if not Homeward.beat_done(StoryArc.exit_beat(k)) and StoryArc.leave_open(k):
		Homeward.mark_beat(StoryArc.exit_beat(k))
	return got


## A legal campaign: Verdance -> Ochre -> Tidewell -> Rime -> Anvil, each earlier planet cleaned to
## `first[k]` on the way out. Mk V is bought on Verdance, Mk VI on Tidewell (its gates are checked).
## Anvil is then cleaned to 25% (the Heat Core). With `revisit`, Lumi returns to each earlier planet
## once (Rime, Tidewell, Ochre, Verdance) and its land rises to `second[k]` before Anvil is finished.
## Returns "" or why the history is not legal.
func _history(first: Array, second: Array = [], revisit: bool = false) -> String:
	CradleMode.profile = CradleMode.default_profile()
	_land = [0.0, 0.0, 0.0, 0.0, 0.0]
	for k: int in 4:
		if k > 0:
			if Homeward.drive() < int(Homeward.planet_def(k).get("nav", 0)):
				Homeward.state()["drive"] = int(Homeward.planet_def(k).get("nav", 0))
			var why := SystemMap.launch_blocker(null, k)
			if why != "":
				return "launch %d: %s" % [k, why]
			Homeward.make_planet_world(k)
		_land[k] = float(first[k])
		_land_on(k)
		if k == 0 and Homeward.progress_blocker(Homeward.drive_def(5)) != "":
			return "Mk V: " + Homeward.progress_blocker(Homeward.drive_def(5))
		if k == 2 and Homeward.progress_blocker(Homeward.drive_def(6)) != "":
			return "Mk VI: " + Homeward.progress_blocker(Homeward.drive_def(6))
	var why4 := SystemMap.launch_blocker(null, 4)
	if why4 != "":
		return "launch 4: " + why4
	Homeward.make_planet_world(4)
	_land[4] = 0.25
	_land_on(4)
	if revisit:
		for k: int in [3, 2, 1, 0]:
			_land[k] = maxf(_land[k], float(second[k]))
			_land_on(k)
	return ""


## Complete Anvil: Lumi on Anvil, the survey reads 100%.
func _complete_anvil() -> Array[int]:
	_land[4] = 1.0
	return _land_on(4)


func _flight_target(card: Dictionary) -> int:
	for k: int in Homeward.planets().size():
		if str(card.get("text", "")) == tr("Fly to %s") % Homeward.planet_name(k):
			return k
	return -1


## Follows the card from Anvil to the Mk VII drive. On a planet_pct card the crews clean the land to
## the target (one step per planet: the land jumps to the card's own target until 100%). Returns
## {flights: [planet order], wasted: [flights that changed no stored credit], error: ""}.
## The picker proposed in docs/opus/O069.md (F2): an unfinished world that every tool already lifts
## (cap 1.0) can be finished in one visit, Verdance last; else the old lowest-credit world.
func _ready_next() -> int:
	var ready := -1
	for k: int in range(1, Homeward.planets().size()):
		if not Homeward.restored(k) and Homeward.cap_for(k) >= 1.0 \
				and (ready < 0 or Homeward.stored_pct(k) < Homeward.stored_pct(ready)):
			ready = k
	return ready if ready >= 0 else StoryArc.next_unfinished()


func _follow(proposed: bool = false) -> Dictionary:
	var out := {"flights": [], "wasted": [], "error": ""}
	var progressed := true
	for step in 200:
		var here := Homeward.current_planet()
		var card := Objectives.home_route(Homeward.at_home_site(null) or here == 0, true)
		if card.is_empty():
			out.error = "no route card on %s (meters %s)" % [Homeward.planet_name(here), StoryArc.meter_text()]
			return out
		if card.get("type") == "planet_pct":
			var target := float(card.target)
			var before := Homeward.stored_pct(here)
			if target <= before + 1e-9 or target > Homeward.cap_for(here) + 1e-9:
				out.error = "card target %.3f on %s (stored %.3f, cap %.3f)" % [target, Homeward.planet_name(here), before, Homeward.cap_for(here)]
				return out
			_land[here] = 1.0 if target >= 1.0 - 1e-9 else maxf(_land[here], target)
			# The crews finish the planet in one stretch when nothing caps it.
			if Homeward.cap_for(here) >= 1.0:
				_land[here] = 1.0
			_land_on(here)
			progressed = true
			continue
		var id := str(card.get("id", ""))
		if id == "home_drive_7":
			if here != 0:
				out.error = "Mk VII card away from Verdance"
			return out
		var dest := 0 if id == "home_return" else _flight_target(card)
		if proposed and dest >= 0 and dest == StoryArc.next_unfinished():
			dest = _ready_next()
		if dest < 0 or dest == here:
			if id == "home_return" and here == 0:
				# Already on Verdance: walk to the Landing Yard.
				var at_yard := Objectives.home_route(true, true)
				if str(at_yard.get("id", "")) != "home_drive_7":
					out.error = "at the yard: " + str(at_yard)
				return out
			out.error = "unusable card on %s: %s" % [Homeward.planet_name(here), card]
			return out
		var why := SystemMap.launch_blocker(null, dest)
		if why != "":
			out.error = "card points to %s but launch says '%s'" % [Homeward.planet_name(dest), why]
			return out
		if not progressed:
			(out.wasted as Array).append(here)
		(out.flights as Array).append(dest)
		var before_dest := Homeward.stored_pct(dest)
		_land_on(dest)
		progressed = Homeward.stored_pct(dest) > before_dest + 1e-9
	out.error = "no end after 200 steps"
	return out


func _caps() -> Array:
	var out: Array = []
	for k: int in 5:
		out.append(Homeward.cap_for(k))
	return out


func _stored() -> Array:
	var out: Array = []
	for k: int in 5:
		out.append(snappedf(Homeward.stored_pct(k), 0.0001))
	return out


# --- A: one earlier planet partial, in turn ---------------------------------------------------

func test_a_each_earlier_planet_partial_in_turn() -> void:
	var cases := 0
	for j: int in 4:
		var levels: Array[float] = [0.15, 0.20, 0.25, 0.50]
		for pair: Variant in Homeward.planet_def(j).get("needs_tech", []):
			levels.append(float(pair[1]))
			levels.append(float(pair[1]) + 0.01)
		levels.append(0.99)
		for lj: float in levels:
			var first: Array = [1.0, 1.0, 1.0, 1.0]
			var second: Array = [1.0, 1.0, 1.0, 1.0]
			first[j] = lj
			second[j] = lj
			var why := _history(first, second, true)
			assert_eq(why, "", "history j=%d land %.2f" % [j, lj])
			if why != "":
				continue
			assert_true(Homeward.has_tech("heat_core"), "Heat Core at Anvil 25%")
			var picks_before := Homeward.picks()
			var got := _complete_anvil()
			assert_eq(got, [4] as Array[int], "Anvil restored once (j=%d %.2f)" % [j, lj])
			assert_true("anvil_ingot" in Homeward.relics())
			assert_eq(Homeward.picks(), picks_before + 1)
			assert_true(StoryArc.full(), "meters full: every exit beat played on the way (j=%d %.2f) %s" % [j, lj, StoryArc.meter_text()])
			var next := StoryArc.next_unfinished()
			var card := Objectives.home_route(false, true)
			var dest := _flight_target(card)
			assert_ne(next, 4)
			assert_eq(dest, next, "card on Anvil flies to the next unfinished world (j=%d %.2f): %s" % [j, lj, card])
			assert_eq(SystemMap.launch_blocker(null, dest), "", "that return is reachable")
			# The world the card names can make progress on landing (no wasted return).
			assert_gt(Homeward.cap_for(dest), Homeward.stored_pct(dest) + 1e-9, "progress possible on %s" % Homeward.planet_name(dest))
			var at_anvil := [_stored(), _caps(), Homeward.techs().duplicate()]
			var res := _follow()
			assert_eq(res.error, "", "follow j=%d %.2f" % [j, lj])
			assert_eq((res.wasted as Array).size(), 0, "no wasted return j=%d %.2f flights %s" % [j, lj, res.flights])
			assert_true(Homeward.all_restored(), "all restored j=%d %.2f" % [j, lj])
			CradleMode.profile["current"] = 0
			assert_eq(Homeward.drive_blocker(true), "", "Mk VII buyable at the Landing Yard")
			cases += 1
			gut.p("[o069] A j=%s land %.2f: after Anvil stored %s caps %s techs %s -> flights %s" % [
				Homeward.planet_def(j).id, lj, at_anvil[0], at_anvil[1], at_anvil[2], res.flights])
	gut.p("[o069] A cases: %d" % cases)


# --- B: every earlier planet partial (grid), Anvil completed with no revisit ----------------------

func test_b_grid_all_partial_then_complete_anvil() -> void:
	var n := 0
	var bad := 0
	var flights_hist := {}
	var dest_hist := {}
	var no_cryo := 0
	var illegal := 0
	var extra_hist := {}
	var alt_hist := {}
	var alt_bad := 0
	var extra_shown := 0
	for a: float in LEVELS:
		for b: float in LEVELS:
			for c: float in LEVELS:
				for d: float in LEVELS:
					var why := _history([a, b, c, d])
					if why != "":
						illegal += 1
						continue
					_complete_anvil()
					n += 1
					var ok := Homeward.has_tech("heat_core") and Homeward.restored(4) and StoryArc.full()
					if not Homeward.has_tech("cryo_beacon"):
						no_cryo += 1
					var next := StoryArc.next_unfinished()
					var card := Objectives.home_route(false, true)
					var dest := _flight_target(card)
					ok = ok and dest == next and SystemMap.launch_blocker(null, dest) == "" \
						and Homeward.cap_for(dest) > Homeward.stored_pct(dest) + 1e-9
					var first_dest := dest
					# Fewest flights: each unfinished earlier world once, latest first (every tool
					# comes from a later world), then Verdance (last, or for Mk VII).
					var least := 1
					for k: int in range(1, 4):
						if not Homeward.restored(k):
							least += 1
					var at_anvil := _stored()
					var saved_profile := CradleMode.profile.duplicate(true)
					var saved_land := _land.duplicate()
					var alt := _follow(true)
					var alt_extra := (alt.flights as Array).size() - least
					alt_hist[alt_extra] = int(alt_hist.get(alt_extra, 0)) + 1
					if alt.error != "" or not Homeward.all_restored():
						alt_bad += 1
					CradleMode.profile = saved_profile
					_land = saved_land
					var res := _follow()
					ok = ok and res.error == "" and (res.wasted as Array).is_empty() and Homeward.all_restored()
					CradleMode.profile["current"] = 0
					ok = ok and Homeward.drive_blocker(true) == ""
					var nf := (res.flights as Array).size()
					flights_hist[nf] = int(flights_hist.get(nf, 0)) + 1
					var extra := nf - least
					extra_hist[extra] = int(extra_hist.get(extra, 0)) + 1
					if extra > 0 and extra_shown < 3:
						extra_shown += 1
						gut.p("[o069] B extra flights: land %s, stored at Anvil %s, card order %s, least %d" % [[a, b, c, d], at_anvil, res.flights, least])
					dest_hist[first_dest] = int(dest_hist.get(first_dest, 0)) + 1
					if not ok:
						bad += 1
						if bad <= 5:
							gut.p("[o069] B FAIL land %s: card %s res %s stored %s" % [[a, b, c, d], card, res, _stored()])
	gut.p("[o069] B histories %d (illegal %d), first return after Anvil %s, flights to Mk VII %s, extra flights over the fewest %s, without Cryo Beacon %d" % [
		n, illegal, dest_hist, flights_hist, extra_hist, no_cryo])
	gut.p("[o069] B with the proposed picker: extra flights %s, failures %d" % [alt_hist, alt_bad])
	assert_eq(alt_bad, 0)
	assert_eq(alt_hist.keys(), [0], "proposed picker: every history reaches Mk VII in the fewest flights")
	assert_eq(illegal, 0)
	assert_eq(n, 625)
	assert_eq(bad, 0, "every history: card names a reachable unfinished world, no wasted flight, Mk VII at the end")


# --- C: away crews chart the next world, the earlier exit beat never plays ------------------------

## A synthetic save snapshot for Ochre (RemoteProgress.globe_snapshot's own format): the save held
## `saved` of its counted land; one Scoopie works a region holding the rest of the gate's cells.
func _ochre_snapshot(saved: float) -> Dictionary:
	var n := 10000
	var od := {"planet_id": "ochre",
		"robots": {"robots": [{"type": "scoopie", "tier": 1, "hub": 7}, {"type": "scoopie", "tier": 1, "hub": 7}]},
		"crew_regions": {"pct": [int(saved * n), n], "hubs": {"7": [400000.0, 0.0, 2000, 400000.0, [], []]}}}
	return RemoteProgress.globe_snapshot({}, od, CradleMode.worlds()[1])


func test_c_remote_gate_skips_ochre_exit_beat_and_the_card_after_anvil_has_no_destination() -> void:
	CradleMode.profile = CradleMode.default_profile()
	_land = [0.0, 0.0, 0.0, 0.0, 0.0]
	_land[0] = 1.0
	_land_on(0)
	Homeward.state()["drive"] = 5
	assert_eq(SystemMap.launch_blocker(null, 1), "")
	Homeward.make_planet_world(1)
	_land[1] = 0.145  # Lumi leaves Ochre below its 15% gate (O005: returning at once is allowed)
	_land_on(1)
	assert_false(Homeward.beat_done(StoryArc.exit_beat(1)))
	CradleMode.profile["current"] = 0
	_land_on(0)
	assert_ne(SystemMap.launch_blocker(null, 2), "", "Tidewell is not charted yet")
	# Ochre's crews keep working while Lumi plays on Verdance.
	var w: Dictionary = CradleMode.worlds()[1]
	RemoteProgress.sample = {"world": w, "snap": _ochre_snapshot(0.145)}
	RemoteProgress.add_away(w, 21600.0)
	RemoteProgress.sample["world"] = w
	var share := Homeward.clean_share(1)
	gut.p("[o069] C Ochre stored %.3f, saved %.3f, crew estimate +%.3f, clean share %.3f" % [
		Homeward.stored_pct(1), RemoteProgress.saved_pct(w), RemoteProgress.estimate_gain(w), share])
	assert_gte(share, Homeward.leave_pct(1), "the away crews reach Ochre's gate")
	assert_eq(SystemMap.launch_blocker(null, 2), "", "Tidewell charted from Verdance without landing on Ochre")
	Homeward.make_planet_world(2)
	_land[2] = 0.25
	_land_on(2)
	Homeward.state()["drive"] = 6
	assert_eq(Homeward.progress_blocker(Homeward.drive_def(6)), "")
	assert_eq(SystemMap.launch_blocker(null, 3), "")
	Homeward.make_planet_world(3)
	_land[3] = 0.25
	_land_on(3)
	assert_eq(SystemMap.launch_blocker(null, 4), "")
	Homeward.make_planet_world(4)
	_land[4] = 0.25
	_land_on(4)
	assert_true(Homeward.has_tech("heat_core"))
	_complete_anvil()
	assert_true(Homeward.restored(4))
	assert_false(Homeward.beat_done(StoryArc.exit_beat(1)), "Ochre's exit beat never played")
	assert_false(StoryArc.full(), "Ochre's fuel 1 and power 3 are missing: " + StoryArc.meter_text())
	var card := Objectives.home_route(false, true)
	gut.p("[o069] C after Anvil: meters '%s', card %s, route_hint '%s', Mk VII '%s'" % [
		StoryArc.meter_text(), card, StoryArc.route_hint(), Homeward.drive_blocker(false)])
	# F1: the card after the final tool names no destination although every earlier planet is
	# unfinished and Ochre's landing alone would fill the meters.
	assert_true(card.is_empty() or _flight_target(card) == 1, "base: no card (F1); patched: Fly to Ochre")
	gut.p("[o069] C F1 %s" % ("REPRODUCED: no route card after the final tool" if card.is_empty() else "fixed: " + str(card.text)))
	var owed := -1
	for k: int in 4:
		if Homeward.world_of(k) >= 0 and not StoryArc.given(k) and StoryArc.leave_open(k):
			owed = k
	assert_eq(owed, 1, "the owed gift is Ochre's and its gate already reads open")
	# Landing on Ochre (the next reachable return) plays the beat and the route comes back.
	RemoteProgress.sample = {}
	_land[1] = share
	_land_on(1)
	assert_true(StoryArc.full(), "landing on Ochre fills the meters")
	var after := Objectives.home_route(false, true)
	assert_false(after.is_empty())
	gut.p("[o069] C after landing on Ochre: card %s" % after)

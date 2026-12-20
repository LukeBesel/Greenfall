extends GutTest
## O070 · Replay a full return circuit after the final tool (Heat Core, Anvil 25%). Record the
## time saved, the new access and the remaining compulsory flights. Model helpers are the same as
## tests/test_opus_069.gd (O069), copied so the file stands alone.
##
## Fixture on production predicates and mutators only: Homeward.store_current (the survey record,
## caps and tool grants), StoryArc.leave_open / exit beats (as HomewardDirector.record_survey),
## Objectives.home_route (the card's route), StoryArc.next_unfinished / route_hint,
## SystemMap.launch_blocker (w = null), Homeward.unlocked, Homeward.drive_blocker (Mk VII).
## Each earlier planet has two numbers: its LAND share (what the HUD would read on landing) and its
## stored credit (the best survey record, capped by missing tools). The profile is in memory only.
##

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



const GATED := ["dune_charts", "pump_works", "thermal_lance", "ark_beacon"]


func _grant_with_prereqs(id: String) -> void:
	for r: Variant in Research.def(id).get("requires", []):
		if str(r) != id:
			_grant_with_prereqs(str(r))
	if id not in GATED:
		Research.grant(id)


func _access() -> Dictionary:
	var out := {"caps": _caps()}
	for id: String in GATED:
		out[id] = Research.status(id)
	return out


# --- New access: what each tool, and the final one, opens -----------------------------------------

func test_new_access_per_tool_in_campaign_order() -> void:
	CradleMode.profile = CradleMode.default_profile()
	_land = [1.0, 1.0, 1.0, 1.0, 0.0]
	Homeward.state()["drive"] = 6
	for k: int in range(1, 5):
		Homeward.make_planet_world(k)
	for id: String in GATED:
		_grant_with_prereqs(id)
	var rows: Array = []
	CradleMode.profile["current"] = 0
	rows.append(["start", _access()])
	# Lumi cleans each world to 15% on the way out (no tool yet), then each source reaches 25%.
	for k: int in 4:
		_land[k] = 0.15
		_land_on(k)
	rows.append(["all at 15%", _access()])
	for k: int in range(1, 5):
		_land[k] = 0.25
		_land_on(k)
		rows.append(["%s 25%% -> %s" % [Homeward.planet_def(k).id, Homeward.techs()[-1] if not Homeward.techs().is_empty() else "-"], _access()])
	for r: Array in rows:
		gut.p("[o070] access %s: %s" % [r[0], r[1]])
	var before: Dictionary = rows[-2][1]
	var after: Dictionary = rows[-1][1]
	assert_true(Homeward.has_tech("heat_core"), "the final tool")
	assert_eq(after.caps, [1.0, 1.0, 1.0, 1.0, 1.0], "no cap left after the final tool")
	assert_eq(before.caps, [0.9, 0.9, 0.9, 0.8, 1.0], "what the Heat Core still held")
	assert_eq(before.thermal_lance, "locked")
	assert_eq(after.thermal_lance, "available", "the only research the final tool opens")
	for id: String in ["dune_charts", "pump_works", "ark_beacon"]:
		assert_eq(after[id], before[id], "%s does not depend on the final tool" % id)
	# Restoration share the final tool lets each earlier world add (cap after - cap before).
	var gain: Array = []
	for k: int in 5:
		gain.append(snappedf(float(after.caps[k]) - float(before.caps[k]), 0.001))
	gut.p("[o070] the Heat Core adds this much restorable share per world: %s" % [gain])


# --- Remaining compulsory flights after the final tool ---------------------------------------------

func test_compulsory_flights_after_the_final_tool() -> void:
	var hist := {}
	var record_only := {}
	var n := 0
	for a: float in LEVELS:
		for b: float in LEVELS:
			for c: float in LEVELS:
				for d: float in LEVELS:
					assert_eq(_history([a, b, c, d]), "")
					_complete_anvil()
					n += 1
					var unrestored := 0
					var only_record := 0
					for k: int in 4:
						if not Homeward.restored(k):
							unrestored += 1
							if _land[k] >= 1.0:
								only_record += 1
					# Verdance always gets a landing: Mk VII is built at its Landing Yard.
					var compulsory := unrestored + (0 if not Homeward.restored(0) else 1)
					hist[compulsory] = int(hist.get(compulsory, 0)) + 1
					record_only[only_record] = int(record_only.get(only_record, 0)) + 1
	gut.p("[o070] 625 histories after Anvil: compulsory landings %s; of them landings with the land already 100%% (record only) %s" % [hist, record_only])
	assert_eq(n, 625)
	assert_false(hist.has(0), "no history finishes without another flight")


## The extreme: every earlier world's crews finished its land while Lumi was on Anvil. The map
## shows 100% (clean_share), yet no world is restored until Lumi lands there.
func test_crews_finished_everything_still_four_landings() -> void:
	assert_eq(_history([0.15, 0.15, 0.15, 0.15]), "")
	_complete_anvil()
	var remote := 0
	for k: int in 4:
		var w: Dictionary = CradleMode.worlds()[k]
		var od := {"planet_id": str(Homeward.planet_def(k).id), "robots": {"robots": []},
			"crew_regions": {"pct": [1000, 1000], "hubs": {}}}
		RemoteProgress.sample = {"world": w, "snap": RemoteProgress.globe_snapshot({}, od, w)}
		var share := Homeward.clean_share(k)
		var shown := Homeward.planet_clean(k)
		gut.p("[o070] %s: saved land 100%%, map share %.3f, stored %.3f, cap %.2f, restored %s" % [
			Homeward.planet_def(k).id, share, Homeward.stored_pct(k), Homeward.cap_for(k), Homeward.restored(k)])
		assert_eq(shown, 1.0)
		assert_false(Homeward.restored(k), "a finished remote world still needs a landing")
		remote += 1
		RemoteProgress.sample = {}
	assert_eq(remote, 4)
	# Each landing records 100% at once (all caps lifted), so the circuit is exactly four flights.
	var flights := 0
	for k: int in [3, 2, 1, 0]:
		_land[k] = 1.0
		_land_on(k)
		flights += 1
		assert_true(Homeward.restored(k))
	assert_true(Homeward.all_restored())
	assert_eq(Homeward.drive_blocker(true), "")
	assert_eq(flights, 4)

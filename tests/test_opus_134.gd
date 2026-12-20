extends GutTest
## O134 · Compare the compact card, the map and launch legality when two worlds finish remotely
## together while Lumi is on a third world.
##
## Fixture on production statics only (pattern of tests/test_opus_069.gd):
##   card    Objectives.home_route(at_yard, true)          (the compact objective card)
##   hint    StoryArc.route_hint / next_unfinished        (the expanded explanation, the card's desc)
##   map     Homeward.discovered / clean_share / projected / restored, SystemMap.launch_blocker(null, k)
##   launch  SystemMap.launch_blocker (what HomewardDirector.launch_planet checks), Homeward.drive_blocker
## Two remote worlds get a crew snapshot in RemoteProgress.globe_snapshot's own format, read through
## the production snapshot cache (a placeholder slot file in the isolated user:// dir so has_save holds;
## the file content is never parsed). Their crews work CAP_S of away time, so the estimate reaches the
## chosen end share at the same observation time. Deterministic, no seeds.
##
## Thresholds: the pinned data/homeward.json leave gates (15% each) and Codex's local 15/25/35/45
## fixture (in-memory copy of Homeward's config; shared data untouched).

const N := 10000  # counted cells per synthetic globe
const ANVIL_BEAT := 0.5  # Anvil has no leave gate: its exit beat is chart_at

var _keep: Array
var _profile: Dictionary
var _cfg_keep: Dictionary
var _files: Array[String] = []


func before_all() -> void:
	_cfg_keep = Homeward.cfg()


func after_all() -> void:
	Homeward._cfg = _cfg_keep
	for p: String in _files:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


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
	Homeward._cfg = _cfg_keep
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()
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


# --- Fixture ---------------------------------------------------------------------------------

## Codex's local departure targets (OPUS_REPLY 81878d3): Verdance 15, Ochre 25, Tidewell 35, Rime 45.
func _use_thresholds(codex: bool) -> void:
	Homeward._cfg = _cfg_keep
	if not codex:
		return
	var c: Dictionary = _cfg_keep.duplicate(true)
	var pcts := [0.15, 0.25, 0.35, 0.45]
	for k: int in 4:
		((c["planets"] as Array)[k]["leave"] as Dictionary)["pct"] = pcts[k]
	Homeward._cfg = c


## The share at which planet k's exit beat plays (its leave gate; Anvil: chart_at).
func _gate(k: int) -> float:
	return Homeward.leave_pct(k) if Homeward.leave_pct(k) > 0.0 else ANVIL_BEAT


## A level symbol -> share (before tool caps).
func _level(k: int, sym: String) -> float:
	match sym:
		"below":
			return _gate(k) - 0.005 if k < 4 else 0.20  # Anvil below its tool: no Heat Core
		"gate":
			return _gate(k)
		"mid":
			return maxf(_gate(k), 0.30)
		"full":
			return 1.0
	return float(sym)


## Remote end symbol -> share the crews reach.
func _remote_end(k: int, sym: String) -> float:
	match sym:
		"gate":
			return _gate(k)
		"one_short":
			return 1.0 - 1.0 / N
		"full":
			return 1.0
	return float(sym)


## Placeholder slot file so SaveManager.has_save(slot) holds; RemoteProgress.snapshot then reads
## the primed cache entry (same path and mtime), never the file.
func _slot_file(slot: int) -> String:
	var p: String = SaveManager.slot_path(slot)
	if not (p in _files):
		assert_false(FileAccess.file_exists(p), "isolated user dir: no real save at " + p)
		DirAccess.make_dir_recursive_absolute(p.get_base_dir())
		var f := FileAccess.open(p, FileAccess.WRITE)
		f.store_string("o134 placeholder")
		f.close()
		_files.append(p)
	return p


func _prime_remote(k: int, saved: float, end_share: float) -> void:
	var w: Dictionary = CradleMode.worlds()[Homeward.world_of(k)]
	var ok := roundi(saved * N)
	var dirty := maxi(0, roundi(end_share * N) - ok)
	var robots: Array = []
	for i in 24:
		robots.append({"type": "scoopie", "tier": 3, "hub": 7})
	var od := {"planet_id": str(Homeward.planet_def(k).id), "robots": {"robots": robots},
		"crew_regions": {"pct": [ok, N], "hubs": {"7": [float(dirty) * 200.0, 0.0, dirty, float(dirty) * 200.0, [], []]}}}
	var snap := RemoteProgress.globe_snapshot({}, od, w)
	var slot := int(w.slot)
	var p := _slot_file(slot)
	RemoteProgress._snaps[slot] = {"path": p, "mtime": FileAccess.get_modified_time(p), "snap": snap}
	w["away_s"] = RemoteProgress.CAP_S


## Builds a late-campaign profile (drive Mk VI, every world visited): stored credit per world from
## `lv` (resolved Anvil -> Verdance so tool caps apply in source order), exit beats paid where the
## stored credit reached the gate, Lumi on `c` (HUD = its stored credit), remote crews on `remote`
## ({k: end symbol}). Returns "" or why the history is impossible.
func _build(lv: Array, c: int, remote: Dictionary) -> String:
	CradleMode.profile = CradleMode.default_profile()
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()
	for k: int in range(1, 5):
		Homeward.make_planet_world(k)
	var s := Homeward.state()
	s["drive"] = 6
	for k: int in [4, 3, 2, 1, 0]:
		var v := minf(_level(k, str(lv[k])), Homeward.cap_for(k))
		(s["pct"] as Dictionary)[str(Homeward.planet_def(k).id)] = v
		Homeward._grant_tools(str(Homeward.planet_def(k).id), v, Homeward.techs())
		if v >= _gate(k) - 1e-9:
			Homeward.mark_beat(StoryArc.exit_beat(k))
		if v >= 1.0:
			var relic := str(Homeward.planet_def(k).get("relic", ""))
			if relic != "":
				Homeward.relics().append(relic)
	# Mk VI needs Tidewell's gate on record (it was bought there).
	if Homeward.stored_pct(2) < _gate(2) - 1e-9:
		return "Mk VI without Tidewell's gate"
	CradleMode.profile["current"] = Homeward.world_of(c)
	Homeward.hud_override = Homeward.stored_pct(c)
	for k: int in remote:
		_prime_remote(k, Homeward.stored_pct(k), _remote_end(k, str(remote[k])))
	return ""


func _flight_target(card: Dictionary) -> int:
	for k: int in Homeward.planets().size():
		if str(card.get("text", "")) == tr("Fly to %s") % Homeward.planet_name(k):
			return k
	return -1


## The world and % the expanded hint quotes ("Restore every planet. %s is %d%% clean."), or [-1, -1].
func _hint_quote(hint: String) -> Array:
	for k: int in Homeward.planets().size():
		for p in 101:
			if hint == tr("Restore every planet. %s is %d%% clean.") % [Homeward.planet_name(k), p]:
				return [k, p]
	return [-1, -1]


## What landing on k would do: the arrival's survey reads the crews' estimate (clean_share), the
## exit beat plays when the gate reads open. Returns true if anything changed (credit or gift).
func _would_progress(k: int) -> bool:
	return Homeward.cap_for(k) > Homeward.stored_pct(k) + 1e-9 and Homeward.clean_share(k) > Homeward.stored_pct(k) + 1e-9 \
		or not StoryArc.given(k) and StoryArc.leave_open(k) \
		or Homeward.clean_share(k) < Homeward.cap_for(k) - 1e-9  # unfinished land there to clean


func _land_on(k: int) -> void:
	var share := Homeward.clean_share(k)
	CradleMode.profile["current"] = Homeward.world_of(k)
	var w: Dictionary = CradleMode.worlds()[Homeward.world_of(k)]
	w["away_s"] = 0.0
	RemoteProgress._snaps.erase(int(w.slot))
	Homeward.hud_override = share
	Homeward.store_current(share)
	if not Homeward.beat_done(StoryArc.exit_beat(k)) and StoryArc.leave_open(k):
		Homeward.mark_beat(StoryArc.exit_beat(k))


## One observation of all four surfaces. Returns the disagreements found (codes) and a record.
func _observe(c: int) -> Dictionary:
	var at_yard := c == 0
	var card := Objectives.home_route(at_yard, true)
	var hint := StoryArc.route_hint()
	var next := StoryArc.next_unfinished()
	var dest := _flight_target(card)
	var codes: Array[String] = []
	var rec := {"card": str(card.get("text", "")), "hint": hint, "next": next, "dest": dest}
	var progress_somewhere := false
	for k: int in 5:
		if k != c and Homeward.world_of(k) >= 0 and not Homeward.restored(k) and _would_progress(k):
			progress_somewhere = true
	if card.is_empty():
		if not Homeward.all_restored() and progress_somewhere:
			var owed := false
			for k: int in 5:
				if not StoryArc.given(k) and StoryArc.leave_open(k):
					owed = true
			codes.append("E4_empty_card_owed_gift" if owed else "E4_empty_card")
		return {"codes": codes, "rec": rec}
	if str(card.get("type", "")) == "planet_pct":
		if float(card.target) > Homeward.cap_for(c) + 1e-9:
			codes.append("E0_card_target_over_cap")
		return {"codes": codes, "rec": rec}
	if dest < 0:
		return {"codes": codes, "rec": rec}  # home_return / home_drive_7
	if dest == c:
		codes.append("E2_fly_to_here")
	var why := SystemMap.launch_blocker(null, dest)
	if why != "":
		codes.append("E1_card_flight_refused")
	if not _would_progress(dest):
		codes.append("E3_flight_without_progress")
	# Expanded hint vs map for the world the hint names.
	var q := _hint_quote(hint)
	if int(q[0]) >= 0:
		var k := int(q[0])
		var map_pct := floori(Homeward.clean_share(k) * 100.0 + 1e-8)  # map/telescope: the HUD % with the crews
		if int(q[1]) != map_pct:
			codes.append("E6_hint_pct_vs_map")
			if Homeward.clean_share(k) >= Homeward.cap_for(k) - Homeward.SHARE_EPS:
				codes.append("E7_map_shows_done_hint_shows_partial")
		var tool_card := str(card.get("desc", "")) != hint
		if k != dest:
			# A tool card's desc is the tool hint; the map's home panel still shows route_hint.
			codes.append("E5t_tool_card_vs_map_hint_world" if tool_card else "E5_hint_world_vs_card")
	# Mk VII blocker on Verdance repeats the hint.
	if c == 0 and Homeward.drive_blocker(true) != hint and not Homeward.all_restored():
		codes.append("E9_drive_blocker_vs_hint")
	rec["map_dest"] = [Homeward.clean_share(dest), Homeward.stored_pct(dest), Homeward.projected(dest), Homeward.restored(dest)]
	return {"codes": codes, "rec": rec}


## Follow the card to the end (each planet_pct card: the land rises to the target; each flight: land).
func _follow(c: int) -> String:
	var here := c
	for step in 60:
		var card := Objectives.home_route(here == 0, true)
		if card.is_empty():
			return "empty:" + Homeward.planet_name(here)
		if card.get("type") == "planet_pct":
			var t := float(card.target)
			var v := 1.0 if Homeward.cap_for(here) >= 1.0 else t
			Homeward.hud_override = maxf(Homeward.hud_override, v)
			Homeward.store_current(Homeward.hud_override)
			if not Homeward.beat_done(StoryArc.exit_beat(here)) and StoryArc.leave_open(here):
				Homeward.mark_beat(StoryArc.exit_beat(here))
			continue
		var id := str(card.get("id", ""))
		if id == "home_drive_7":
			return "" if here == 0 and Homeward.drive_blocker(true) == "" or here == 0 else "mk7 off Verdance"
		var dest := 0 if id == "home_return" else _flight_target(card)
		if id == "home_return" and here == 0:
			return "" if str(Objectives.home_route(true, true).get("id", "")) == "home_drive_7" else "yard"
		if dest < 0 or dest == here:
			return "unusable:" + str(card.get("text", ""))
		if SystemMap.launch_blocker(null, dest) != "":
			return "refused:" + Homeward.planet_name(dest)
		_land_on(dest)
		here = dest
	return "loop"


# --- The enumeration -------------------------------------------------------------------------

const S_LEVELS: Array[String] = ["below", "gate", "mid"]       # remote worlds' stored credit when Lumi left
const R_ENDS: Array[String] = ["gate", "one_short", "full"]     # where their crews get to
const O_LEVELS: Array[String] = ["gate", "full"]                # the other worlds
const C_LEVELS: Array[String] = ["gate", "full"]                # Lumi's world (partial / done to its cap)


func _run(codex: bool) -> Dictionary:
	_use_thresholds(codex)
	var stats := {"cases": 0, "illegal": 0, "card_fly": 0, "card_pct": 0, "card_empty": 0, "card_home": 0, "codes": {}, "follow": {}}
	var examples := {}
	for c: int in 5:
		for a: int in 5:
			for b: int in range(a + 1, 5):
				if a == c or b == c:
					continue
				var others: Array[int] = []
				for k: int in 5:
					if k != a and k != b and k != c:
						others.append(k)
				for sa: String in S_LEVELS:
					for ra: String in R_ENDS:
						if _remote_end(a, ra) <= _level(a, sa) + 1e-9:
							continue
						for sb: String in S_LEVELS:
							for rb: String in R_ENDS:
								if _remote_end(b, rb) <= _level(b, sb) + 1e-9:
									continue
								for o0: String in O_LEVELS:
									for o1: String in O_LEVELS:
										for cl: String in C_LEVELS:
											var lv: Array = ["", "", "", "", ""]
											lv[a] = sa
											lv[b] = sb
											lv[c] = cl
											lv[others[0]] = o0
											lv[others[1]] = o1
											var why := _build(lv, c, {a: ra, b: rb})
											if why != "":
												stats.illegal += 1
												continue
											stats.cases += 1
											var o := _observe(c)
											var rec: Dictionary = o.rec
											if rec.card == "":
												stats.card_empty += 1
											elif int(rec.dest) >= 0:
												stats.card_fly += 1
											elif rec.card.begins_with(tr("Clean %d%% of %s (%d%% now)").split("%")[0]):
												stats.card_pct += 1
											else:
												stats.card_home += 1
											for code: String in o.codes:
												stats.codes[code] = int(stats.codes.get(code, 0)) + 1
												if not examples.has(code):
													examples[code] = "c=%d a=%d(%s->%s) b=%d(%s->%s) lv=%s stored=%s share=%s caps=%s techs=%s rec=%s" % [
														c, a, sa, ra, b, sb, rb, lv, _vals(Homeward.stored_pct), _vals(Homeward.clean_share),
														_vals(Homeward.cap_for), Homeward.techs(), rec]
											var f := _follow(c)
											var fk := f.get_slice(":", 0)
											stats.follow[fk] = int(stats.follow.get(fk, 0)) + 1
											if f != "" and not examples.has("follow_" + fk):
												examples["follow_" + fk] = "c=%d lv=%s remote a=%d %s b=%d %s -> %s" % [c, lv, a, ra, b, rb, f]
	stats["examples"] = examples
	return stats


func _vals(fn: Callable) -> Array:
	var out: Array = []
	for k: int in 5:
		out.append(snappedf(float(fn.call(k)), 0.0001))
	return out


func _report(tag: String, st: Dictionary) -> void:
	gut.p("[o134] %s cases %d (illegal %d): card fly %d, pct %d, home %d, empty %d; codes %s; follow %s" % [
		tag, st.cases, st.illegal, st.card_fly, st.card_pct, st.card_home, st.card_empty, st.codes, st.follow])
	for k: String in (st.examples as Dictionary):
		gut.p("[o134] %s example %s: %s" % [tag, k, st.examples[k]])


func test_pinned_thresholds() -> void:
	var st := _run(false)
	_report("pinned", st)
	assert_gt(int(st.cases), 0)
	# Hard invariants: a card never names a refused flight or Lumi's own world, every chain ends.
	assert_eq(int((st.codes as Dictionary).get("E1_card_flight_refused", 0)), 0)
	assert_eq(int((st.codes as Dictionary).get("E2_fly_to_here", 0)), 0)
	assert_eq(int((st.codes as Dictionary).get("E0_card_target_over_cap", 0)), 0)
	assert_false((st.follow as Dictionary).has("refused"))
	assert_false((st.follow as Dictionary).has("loop"))


func test_codex_15_25_35_45_fixture() -> void:
	var st := _run(true)
	_report("codex", st)
	assert_gt(int(st.cases), 0)
	assert_eq(int((st.codes as Dictionary).get("E1_card_flight_refused", 0)), 0)
	assert_eq(int((st.codes as Dictionary).get("E2_fly_to_here", 0)), 0)
	assert_eq(int((st.codes as Dictionary).get("E0_card_target_over_cap", 0)), 0)
	assert_false((st.follow as Dictionary).has("refused"))
	assert_false((st.follow as Dictionary).has("loop"))


## Probe: the synthetic crews really reach the chosen end share through the production estimate.
func test_remote_estimate_reaches_end_share() -> void:
	_use_thresholds(false)
	assert_eq(_build(["full", "gate", "gate", "gate", "full"], 4, {1: "full", 2: "one_short"}), "")
	assert_almost_eq(Homeward.planet_clean(1), 1.0, 1e-9)
	assert_almost_eq(Homeward.planet_clean(2), 1.0 - 1.0 / N, 1e-9)
	assert_true(Homeward.projected(1))
	assert_false(Homeward.restored(1), "remote 100% is not a restoration until Lumi lands")


## Minimal repro (D1): Lumi on Verdance at its 68% cap, Ochre and Tidewell left at their 15% gates
## (gifts paid), both crews reach their 75% tool caps while she is away. The card says "Fly to
## Ochre"; its explanation (route_hint, also the Mk VII blocker) quotes the stored 15% while the
## system map's bar, label and telescope read the crews' ~75%. Verdance already has this rule
## (route_hint uses clean_share for a remote Verdance); the other worlds do not.
func test_d1_hint_quotes_stored_credit_while_map_shows_remote_finish() -> void:
	_use_thresholds(false)
	assert_eq(_build(["full", "gate", "gate", "gate", "gate"], 0, {1: "full", 2: "full"}), "")
	var card := Objectives.home_route(true, true)
	assert_eq(str(card.get("text", "")), tr("Fly to %s") % Homeward.planet_name(1))
	assert_eq(SystemMap.launch_blocker(null, 1), "", "the flight is legal")
	assert_almost_eq(Homeward.clean_share(1), 0.75, 1e-9, "map: Ochre at its cap with the crews")
	assert_almost_eq(Homeward.clean_share(2), 0.75, 1e-9, "map: Tidewell at its cap with the crews")
	assert_true(Homeward.projected(1) and Homeward.projected(2))
	var hint := StoryArc.route_hint()
	var named := _hint_quote(hint)
	assert_gte(int(named[0]), 0, hint)
	var stored_line := tr("Restore every planet. %s is %d%% clean.") % [Homeward.planet_name(1), 15]
	assert_eq(Homeward.drive_blocker(true), hint, "Mk VII blocker repeats the hint")
	gut.p("[o134] D1 %s: card '%s', hint '%s', map Ochre ~%d%% Tidewell ~%d%%" % [
		"REPRODUCED" if int(named[1]) != floori(Homeward.clean_share(int(named[0])) * 100.0 + 1e-8) else "fixed", card.text, hint,
		floori(Homeward.clean_share(1) * 100.0), floori(Homeward.clean_share(2) * 100.0)])
	# Landing on Ochre records the crews' work: the stored credit catches up with the map.
	_land_on(1)
	assert_almost_eq(Homeward.stored_pct(1), 0.75, 1e-9)

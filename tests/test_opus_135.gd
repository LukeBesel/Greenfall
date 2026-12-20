extends GutTest
## O135 · Cycles in return instructions when gear was earned on a rolled-back world.
##
## Two save layers hold the campaign: the profile (profile.save: stored credit per planet, tools,
## relics, picks, exit beats, drive tier, world records) and one world slot per planet
## (slot_N.save: the globe's cells, hence the HUD land share, local money and flags). Each file
## falls back to its own .bak independently (SaveManager.load_game / read_save / read_world), so
## two mismatches are producible on this SHA:
##   A  world behind profile: the newest slot file is unreadable and its .bak (the previous
##      autosave, <= 60 s older) loads, or the slot is missing and the planet restarts fresh
##      (O012: "fresh Ochre over a good copy"). The profile keeps every tool, beat and credit.
##   B  profile behind worlds: profile.save is unreadable and profile.save.bak (one profile write
##      older) loads while every slot keeps its newest file.
## Deeper rollbacks (a player restoring an old slot by hand) are a superset of A and are run too.
##
## Fixture on production statics only (as tests/test_opus_069.gd on opus/O069-6762a034):
## Homeward.store_current (credit, caps, tool grants, relic, pick) + StoryArc.leave_open exit beat
## (as HomewardDirector.record_survey), Objectives.home_route (the card), SystemMap.launch_blocker,
## Homeward.progress_blocker / drive_blocker, StoryArc.route_hint / verdance_trip_hint /
## local_tool_goal / verdance_return_hint. The HUD land share of the planet Lumi stands on is fed
## through Homeward.hud_override, so clean_share/planet_clean read the rolled-back globe as the
## game would. The profile is in memory only, except the save-layer tests at the end, which use the
## real SaveManager files in the isolated user:// of the test run.

const HISTORIES: Array = [
	[0.15, 0.15, 0.15, 0.15],
	[0.25, 0.25, 0.25, 0.25],
	[0.6, 0.6, 0.6, 0.6],
	[1.0, 1.0, 1.0, 1.0],
	[0.2, 0.6, 0.15, 1.0],
	[1.0, 0.25, 0.6, 0.15],
]
const STEP := 0.05

var _keep: Array
var _profile: Dictionary
var _land: Array = [0.0, 0.0, 0.0, 0.0, 0.0]
var _grants: Dictionary = {}  # tool id -> times granted during one run (store_current returns)
var _log: Dictionary = {}


func before_each() -> void:
	_keep = [GameState.flags.duplicate(true), GameState.stats.duplicate(true), GameState.world, GameState.districts, GameState.current_hub,
		CradleMode.persist, Homeward.hud_override, GameState.currencies, PlanetCfg.current, RemoteProgress.sample,
		CradleMode.path_override, SaveManager.slot, GameState.upgrades.duplicate(true)]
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
	CradleMode.path_override = _keep[10]
	SaveManager.slot = _keep[11]
	GameState.upgrades = _keep[12]


# --- Model -----------------------------------------------------------------------------------

## Lumi is on planet k; the periodic survey reads the globe's HUD share (record_survey).
func _land_on(k: int) -> void:
	CradleMode.profile["current"] = Homeward.world_of(k)
	Homeward.hud_override = float(_land[k])
	var before := Homeward.techs().duplicate()
	Homeward.store_current(float(_land[k]))
	for t: Variant in Homeward.techs():
		if not (t in before):
			_grants[t] = int(_grants.get(t, 0)) + 1
	if not Homeward.beat_done(StoryArc.exit_beat(k)) and StoryArc.leave_open(k):
		Homeward.mark_beat(StoryArc.exit_beat(k))


func _here() -> int:
	return Homeward.current_planet()


## A legal campaign script V -> O -> T -> R -> A: each earlier planet cleaned to first[k] in STEP
## survey steps, Mk V after Verdance, Mk VI after Tidewell, Anvil to 25% (Heat Core) then 100%.
func _script(first: Array) -> Array:
	var out: Array = []
	for k: int in 5:
		var top: float = 1.0 if k == 4 else float(first[k])
		var x := STEP
		while x < top - 1e-9:
			out.append({"k": k, "land": x})
			x += STEP
		out.append({"k": k, "land": top})
		if k == 0:
			out.append({"drive": 5})
		if k == 2:
			out.append({"drive": 6})
	return out


func _stored() -> Array:
	var out: Array = []
	for k: int in 5:
		out.append(snappedf(Homeward.stored_pct(k), 0.0001))
	return out


func _flight_target(card: Dictionary) -> int:
	for k: int in Homeward.planets().size():
		if str(card.get("text", "")) == tr("Fly to %s") % Homeward.planet_name(k):
			return k
	return -1


func _fly(dest: int) -> String:
	var why := SystemMap.launch_blocker(null, dest)
	if why != "":
		return why
	if Homeward.world_of(dest) < 0:
		Homeward.make_planet_world(dest)
	_land_on(dest)
	return ""


## Every hint the maps, memo and card can show. None may ask for a tool already in the hold.
func _owned_tool_asks(card: Dictionary) -> Array:
	var texts: Array = [str(card.get("text", "")), str(card.get("desc", "")), StoryArc.route_hint(),
		StoryArc.verdance_trip_hint(), StoryArc.verdance_return_hint()]
	for k: int in 5:
		texts.append(StoryArc.local_tool_goal(k))
	var bad: Array = []
	for t: Variant in Homeward.techs():
		var ask := StoryArc.tool_goal(str(t))
		for s: Variant in texts:
			if ask != "" and str(s).contains(ask):
				bad.append("%s in '%s'" % [t, s])
	return bad


## Ledger invariants checked after every step.
func _ledger() -> String:
	var s: Dictionary = Homeward.state()
	for key: String in ["techs", "relics", "beats"]:
		var arr: Array = s[key]
		var seen := {}
		for x: Variant in arr:
			if seen.has(x):
				return "duplicate %s %s" % [key, x]
			seen[x] = true
	var restored := 0
	for k: int in range(1, 5):
		if Homeward.restored(k):
			restored += 1
	if Homeward.picks() != restored:
		return "picks %d for %d restored later worlds" % [Homeward.picks(), restored]
	var m := StoryArc.meter()
	var n := StoryArc.need()
	if m.x > n.x or m.y > n.y:
		return "meters over need %s" % m
	for t: Variant in _grants:
		if int(_grants[t]) > 1:
			return "tool %s granted %d times" % [t, _grants[t]]
	return ""


## Plays on from the current state: the remaining script events from `si`, then the route card
## (O069's follower with the live HUD), to the Mk VII card at the Landing Yard.
## Returns {error, kind, flights, wasted, stall, mismatch, steps}.
## kind: "" ok, "f1" (O069 F1: no card while a gift is owed), "cycle", "empty", "blocked",
## "owned", "ledger", "mk7".
func _play(script: Array, si: int, rec: Array = [], record: bool = false) -> Dictionary:
	var out := {"error": "", "kind": "", "flights": [], "wasted": 0, "stall": 0.0, "mismatch": 0, "steps": 0}
	_land_on(_here())
	if record:
		rec.append(_cp(si))
	# Script phase.
	for i: int in range(si, script.size()):
		var e: Dictionary = script[i]
		if e.has("drive"):
			var t := int(e.drive)
			if Homeward.drive() < t:
				var pb := Homeward.progress_blocker(Homeward.drive_def(t))
				if pb != "":
					return _bad(out, "blocked", "Mk %d: %s" % [t, pb])
				Homeward.state()["drive"] = t
		else:
			var k := int(e.k)
			if _here() != k:
				var why := _fly(k)
				if why != "":
					return _bad(out, "blocked", "script flight to %s: %s" % [Homeward.planet_name(k), why])
				(out.flights as Array).append(k)
			_land[k] = maxf(float(_land[k]), float(e.land))
			_land_on(k)
		var bad := _ledger()
		if bad != "":
			return _bad(out, "ledger", bad)
		if record:
			rec.append(_cp(i + 1))
	# Card phase.
	var seen := {}
	var progressed := true
	for step in 120:
		out.steps = int(out.steps) + 1
		var here := _here()
		var key := str([here, _stored(), _land, Homeward.techs().size(), Homeward.state()["beats"].size(), Homeward.drive()])
		if seen.has(key):
			return _bad(out, "cycle", "state repeats after %s" % [out.flights])
		seen[key] = true
		var card := Objectives.home_route(Homeward.at_home_site(null) or here == 0, true)
		var owned := _owned_tool_asks(card)
		if not owned.is_empty():
			return _bad(out, "owned", str(owned))
		if card.is_empty():
			var owes := false
			for k: int in 5:
				if Homeward.world_of(k) >= 0 and not StoryArc.given(k) and StoryArc.leave_open(k):
					owes = true
			return _bad(out, "f1" if owes and not StoryArc.full() else "empty",
				"no card on %s (%s) stored %s" % [Homeward.planet_name(here), StoryArc.meter_text(), _stored()])
		if card.get("type") == "planet_pct":
			var target := float(card.target)
			var before := Homeward.stored_pct(here)
			if target <= Homeward.clean_share(here) + 1e-9 or target > Homeward.cap_for(here) + 1e-9:
				return _bad(out, "empty", "card target %.3f on %s (stored %.3f, cap %.3f)" % [target, Homeward.planet_name(here), before, Homeward.cap_for(here)])
			var hud := floori(float(_land[here]) * 100.0 + 1e-8)
			if not str(card.text).ends_with("(%d%% now)" % hud):
				out.mismatch = int(out.mismatch) + 1
			var from := float(_land[here])
			_land[here] = 1.0 if target >= 1.0 - 1e-9 or Homeward.cap_for(here) >= 1.0 else maxf(from, target)
			_land_on(here)
			# Land the crews cleaned that raised no credit (re-cleaning below the stored best).
			out.stall = float(out.stall) + maxf(0.0, minf(float(_land[here]), before) - from)
			progressed = true
			var bad := _ledger()
			if bad != "":
				return _bad(out, "ledger", bad)
			if record:
				rec.append(_cp(script.size()))
			continue
		var id := str(card.get("id", ""))
		if id == "home_drive_7":
			if here != 0:
				return _bad(out, "mk7", "Mk VII card away from Verdance")
			if Homeward.drive_blocker(true) != "":
				return _bad(out, "mk7", "Mk VII: " + Homeward.drive_blocker(true))
			return out
		var dest := 0 if id == "home_return" else _flight_target(card)
		if dest < 0 or dest == here:
			if id == "home_return" and here == 0:
				if str(Objectives.home_route(true, true).get("id", "")) != "home_drive_7":
					return _bad(out, "empty", "at the yard: %s" % Objectives.home_route(true, true))
				if Homeward.drive_blocker(true) != "":
					return _bad(out, "mk7", "Mk VII: " + Homeward.drive_blocker(true))
				return out
			return _bad(out, "empty", "unusable card on %s: %s" % [Homeward.planet_name(here), card])
		if not progressed:
			out.wasted = int(out.wasted) + 1
		var before_dest := Homeward.stored_pct(dest)
		var why := _fly(dest)
		if why != "":
			return _bad(out, "blocked", "card points to %s but launch says '%s'" % [Homeward.planet_name(dest), why])
		(out.flights as Array).append(dest)
		progressed = Homeward.stored_pct(dest) > before_dest + 1e-9
		var bad2 := _ledger()
		if bad2 != "":
			return _bad(out, "ledger", bad2)
		if record:
			rec.append(_cp(script.size()))
	return _bad(out, "cycle", "no end after 120 card steps")


func _bad(out: Dictionary, kind: String, why: String) -> Dictionary:
	out.kind = kind
	out.error = why
	return out


func _cp(si: int) -> Dictionary:
	return {"p": CradleMode.profile.duplicate(true), "land": _land.duplicate(), "si": si}


## Runs history h from a new profile and returns its checkpoints (each a profile/land state
## after one survey, drive purchase or card step) and the baseline result.
func _baseline(first: Array) -> Dictionary:
	CradleMode.profile = CradleMode.default_profile()
	_land = [0.0, 0.0, 0.0, 0.0, 0.0]
	_grants = {}
	var rec: Array = []
	var res := _play(_script(first), 0, rec, true)
	return {"rec": rec, "res": res, "script": _script(first)}


func _restore(cp: Dictionary) -> void:
	CradleMode.profile = (cp.p as Dictionary).duplicate(true)
	_land = (cp.land as Array).duplicate()
	_grants = {}


func _tally(kind: String, res: Dictionary, label: String) -> void:
	var by: Dictionary = _log.get(kind, {})
	var key: String = res.kind if res.kind != "" else "ok"
	by[key] = int(by.get(key, 0)) + 1
	_log[kind] = by
	if res.kind != "" and res.kind != "f1":
		var ex: Array = _log.get(kind + ":ex", [])
		if ex.size() < 6:
			ex.append("%s -> %s: %s" % [label, res.kind, res.error])
		_log[kind + ":ex"] = ex


# --- Baselines --------------------------------------------------------------------------------

func test_baselines_reach_mk7() -> void:
	for h: Array in HISTORIES:
		var b := _baseline(h)
		gut.p("[o135] baseline %s: %d checkpoints, %s flights %s wasted %d" % [h, (b.rec as Array).size(), b.res.kind, b.res.flights, b.res.wasted])
		assert_eq(b.res.kind, "", "baseline %s: %s" % [h, b.res.error])


# --- A: world behind profile ------------------------------------------------------------------

## For every checkpoint j of every history and every visited planet k, k's globe rolls back to
## (a) its land at the previous checkpoint where it changed (one autosave: producible via .bak),
## (b) 0 (slot missing, the planet restarts: producible, O012), (c) its first recorded land
## (a hand-restored old slot: superset). Lumi continues where the profile says.
func test_a_world_rolled_back_under_a_newer_profile() -> void:
	var total := 0
	var stall_max := 0.0
	var mism := 0
	var extra := {}
	for h: Array in HISTORIES:
		var b := _baseline(h)
		var rec: Array = b.rec
		for j: int in range(1, rec.size()):
			var cp: Dictionary = rec[j]
			for k: int in 5:
				var lj := float((cp.land as Array)[k])
				if lj <= 0.0:
					continue
				var prev := -1.0
				var first := -1.0
				for i: int in range(j - 1, -1, -1):
					var li := float((rec[i].land as Array)[k])
					if prev < 0.0 and li < lj - 1e-9:
						prev = li
					if li > 0.0:
						first = li
				var cases: Dictionary = {"bak": prev, "fresh": 0.0, "deep": first}
				for mode: String in cases:
					var roll := float(cases[mode])
					if roll < 0.0 or roll >= lj - 1e-9:
						continue
					_restore(cp)
					_land[k] = roll
					var res := _play(b.script, int(cp.si), [])
					res.erase("x")
					total += 1
					_tally("A-" + mode, res, "%s j=%d %s %.2f->%.2f" % [h, j, Homeward.planet_def(k).id, lj, roll])
					stall_max = maxf(stall_max, float(res.stall))
					mism += int(res.mismatch)
					if res.kind == "":
						# Compare with the same checkpoint played on without the rollback.
						_restore(cp)
						var base := _play(b.script, int(cp.si), [])
						var d := (res.flights as Array).size() - (base.flights as Array).size()
						extra[d] = int(extra.get(d, 0)) + 1
	gut.p("[o135] A runs %d: %s" % [total, {"bak": _log.get("A-bak"), "fresh": _log.get("A-fresh"), "deep": _log.get("A-deep")}])
	for m: String in ["bak", "fresh", "deep"]:
		for e: Variant in _log.get("A-%s:ex" % m, []):
			gut.p("[o135]   A-%s %s" % [m, e])
	gut.p("[o135] A extra flights vs no rollback %s; most re-cleaned land with no credit %.2f; card '(N%% now)' != HUD %d times" % [extra, stall_max, mism])
	for m: String in ["bak", "fresh", "deep"]:
		var by: Dictionary = _log.get("A-" + m, {})
		for kind: String in by:
			assert_true(kind in ["ok", "f1"], "A-%s: %d runs end in %s" % [m, by[kind], kind])
	assert_eq(extra.keys().filter(func(x: int) -> bool: return x > 0), [], "a world rollback never adds a flight")


# --- B: profile behind worlds -----------------------------------------------------------------

## The profile falls back d writes (d = 1 producible via profile.save.bak; 2 and 5 superset) while
## every globe keeps its newest land. A planet the older profile has no record of restarts fresh
## (_next_slot skips the orphaned slot file). Lumi continues on the older profile's planet.
func test_b_profile_rolled_back_under_newer_worlds() -> void:
	var total := 0
	var regrants := 0
	var repaid := 0
	for h: Array in HISTORIES:
		var b := _baseline(h)
		var rec: Array = b.rec
		for j: int in range(1, rec.size()):
			for d: int in [1, 2, 5]:
				if j - d < 0:
					continue
				var old: Dictionary = rec[j - d]
				var cp: Dictionary = rec[j]
				_restore(old)
				_land = (cp.land as Array).duplicate()
				for k: int in 5:
					if Homeward.world_of(k) < 0:
						_land[k] = 0.0
				var lost := 0
				for t: Variant in (cp.p.homeward.techs as Array):
					if not (t in Homeward.techs()):
						lost += 1
				# The player replays the plan from where the older profile stood (land only rises,
				# so replayed surveys on newer globes are no-ops until they pass the stored best).
				var si := int(old.si)
				var drive_j := int(cp.p.homeward.drive)
				if Homeward.drive() < drive_j:
					if d == 1:
						# CradleMode.load_profile: the .bak written just before the payment holds the
						# pending token that the paid world confirms (tests/test_campaign_parts.gd).
						Homeward.state()["drive"] = drive_j
					else:
						# No token survives a deeper rollback: the player buys the drive again.
						repaid += 1
				var res := _play(b.script, si, [])
				regrants += lost if res.kind == "" else 0
				total += 1
				_tally("B-%d" % d, res, "%s j=%d d=%d" % [h, j, d])
	gut.p("[o135] B runs %d: %s (tools lost by the rollback and earned again: %d; drives bought twice after a deep rollback: %d)" % [total, {"d1": _log.get("B-1"), "d2": _log.get("B-2"), "d5": _log.get("B-5")}, regrants, repaid])
	for d: int in [1, 2, 5]:
		for e: Variant in _log.get("B-%d:ex" % d, []):
			gut.p("[o135]   B-%d %s" % [d, e])
	for d: int in [1, 2, 5]:
		var by: Dictionary = _log.get("B-%d" % d, {})
		for kind: String in by:
			assert_true(kind in ["ok", "f1"], "B-%d: %d runs end in %s" % [d, by[kind], kind])


# --- C: a drive paid on a world that then loads its backup (real save files) -----------------

const Parts := preload("res://systems/campaign_parts.gd")
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]


## Same isolated folder harness as tests/test_campaign_parts.gd (SaveManager.dev_dir per run).
func _files_up() -> Array:
	SaveManager.finish_write()
	var st := {}
	for key: String in STATE:
		st[key] = GameState.get(key)
	var prev := [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Loader.active, Homeward.hud_override, st]
	SaveManager.dev_dir = "test_opus_135_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	GameState._income_log = []
	GameState._crew_sales = []
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()
	return prev


func _files_down(prev: Array) -> void:
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	var dir := SaveManager.profile_dir(1)
	if DirAccess.dir_exists_absolute(dir):
		for f: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))
		DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
	SaveManager.dev_dir = prev[0]
	SaveManager.profile_slot = prev[1]
	SaveManager.slot = prev[2]
	CradleMode.profile = prev[3]
	CradleMode.persist = prev[4]
	CradleMode.path_override = prev[5]
	Loader.active = prev[6]
	Homeward.hud_override = prev[7]
	for key: String in STATE:
		GameState.set(key, prev[8][key])
	Research.reload()


## Continue after the newest slot file was damaged: load_game falls back to slot.bak.
func _continue_after_damage() -> void:
	var f := FileAccess.open(SaveManager.slot_path(), FileAccess.WRITE)
	f.store_string("not a save")
	f = null
	CradleMode.reload_for_profile()
	GameState.new_game()
	assert_true(SaveManager.load_game(), "the backup loads")


func test_c_drive_paid_then_world_backup_loads_keeps_the_drive_and_the_money() -> void:
	var prev := _files_up()
	Homeward.hud_override = Homeward.leave_pct(0)
	var cost: Dictionary = Homeward.next_drive()["cost"]
	GameState.add_currency("cubes", BigNum.from_float(float(cost.cubes) + 100.0))
	GameState.add_currency("parts", BigNum.from_float(float(cost.parts) + 7.0))
	assert_eq(Homeward.drive_blocker(), "")
	assert_true(SaveManager.save_game(false), "an ordinary autosave before the purchase")
	assert_true(Homeward.buy_drive())
	var paid_cubes := GameState.get_currency("cubes").to_float()
	var paid_parts := GameState.get_currency("parts").to_float()
	_continue_after_damage()
	var cubes := GameState.get_currency("cubes").to_float()
	var parts := GameState.get_currency("parts").to_float()
	gut.p("[o135] C Mk V on Verdance: after paying cubes %.0f parts %.0f; after the backup loads: drive %d, cubes %.0f parts %.0f, stats.drive_tier %s, drive_payment %s" % [
		paid_cubes, paid_parts, Homeward.drive(), cubes, parts, GameState.stats.get("drive_tier"), GameState.flags.has("drive_payment")])
	assert_eq(Homeward.drive(), 5, "the profile keeps the drive")
	var settled := cubes <= paid_cubes + 0.5 and parts <= paid_parts + 0.5
	gut.p("[o135] C %s" % ("fixed: the price is charged again" if settled else "REPRODUCED: drive kept and its price back (cubes +%.0f, parts +%.0f)" % [cubes - paid_cubes, parts - paid_parts]))
	assert_true(settled, "a world backup older than the payment must not refund the drive")
	_files_down(prev)

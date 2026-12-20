extends GutTest
## [opus O156] Displayed vs payable cleanup after terrain ownership changes at rounding thresholds.
##
## Real production calls: SiteManager.live_counts/planet_fraction/_clear_cell, SphereCells survey
## bookkeeping, HomewardDirector._check_departure/_process/record_survey, Homeward.store_current/
## leave_ready/leave_text/clean_share, Goals.planet_pct (earned_departure), Objectives.progress,
## HUD.fmt_small_pct, CradleMode profile JSON round trip.
## Fixture: a one-region SiteManager over a bare SphereCells (no terrain, no prefab), the director
## rig of tests/test_homeward.gd. The independent ledger is plain GDScript ints kept by this file.
##
## Ownership changes driven (each is the exact write sequence of its production path):
##   F  : SiteManager._clear_footprints  -> before_footprints.emit(), then _clear_cell on CLEAN cells
##   FD : SiteManager._clear_footprints  -> before_footprints.emit(), then _clear_cell on DIRTY cells
##   P  : SiteManager.probe_cells        -> _clear_cell on DIRTY cells, no signal (it skips clean ones)
##   R  : OrbitPlanet.refill_far_pads    -> hub ground back to dirty junk on a legacy load (+ refresh_all)

const KINDS := ["F", "FD", "P", "R"]

var _keep: Array = []
var _profile: Dictionary
var _cfg_keep: Dictionary
var rows: Array = []  # mismatch rows for the report


func before_each() -> void:
	_keep = [GameState.currencies.duplicate(), GameState.flags.duplicate(true), GameState.stats.duplicate(true), GameState.world,
		GameState.districts, GameState.current_hub]
	_profile = CradleMode.profile.duplicate(true)
	_cfg_keep = Homeward.cfg().duplicate(true)
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.current_hub = 0
	DevHooks.args["open-planets"] = true


func after_each() -> void:
	DevHooks.args.erase("open-planets")
	Homeward.hud_override = -1.0
	Homeward._cfg = _cfg_keep
	CradleMode.profile = _profile
	GameState.currencies = _keep[0]
	GameState.flags = _keep[1]
	GameState.stats = _keep[2]
	GameState.world = _keep[3]
	GameState.districts = _keep[4]
	GameState.current_hub = _keep[5]


func _director() -> HomewardDirector:
	var yard: LandingWorld = add_child_autofree(LandingWorld.new())
	yard.add_child(yard.orbit)
	yard.add_child(yard.interactables)
	var sites: OrbitSites = autofree(OrbitSites.new())
	yard.orbit.sites = sites
	sites.sm = autofree(SiteManager.new())
	sites.sm.planet_id = "verdance"
	sites.purpose = HubPurpose.new()
	sites.purpose.planet = "verdance"
	yard.add_child(sites.purpose)
	sites.purpose.set_process(false)
	sites.purpose._build_ui()
	yard.wren = Wren.new()
	yard.wren.world = yard
	yard.add_child(yard.wren)
	yard.wren.set_process(false)
	var show := HomewardDirector.new()
	show.world = yard
	yard.add_child(show)
	show.set_process(false)
	GameState.flags["signal_tower"] = 2
	Homeward.mark_beat(StoryArc.exit_beat(0))
	return show


## Isolated fixture threshold (Codex: local targets 15/25/35/45 only in a fixture).
func _set_gate(g: float) -> void:
	Homeward._cfg = _cfg_keep.duplicate(true)
	(Homeward._cfg["planets"][0]["leave"] as Dictionary)["pct"] = g
	(Homeward._cfg["planets"][0]["leave"] as Dictionary).erase("closed")


## One case. Returns {} when every surface agrees with the independent ledger, else a row.
## n: counted cells before the change, c: clean among them, k: cells changing owner,
## hub0: hub cells present before (R needs them), check: whether the periodic survey ran before the change.
func _case(show: HomewardDirector, gate: float, n: int, c: int, kind: String, k: int, check: bool) -> Dictionary:
	var sm := OrbitSites.of(show.world).sm
	sm.globe = autofree(OrbitPlanet.new()) if sm.globe == null else sm.globe
	(Homeward.state()["pct"] as Dictionary).erase("verdance")
	Homeward.hud_override = -1.0
	var hub0: int = k if kind == "R" else 0
	var total: int = n + hub0
	sm.cells = SphereCells.new(total)
	sm.built = PackedByteArray([1])
	sm._region_of = {}
	sm._reg_cells = PackedInt32Array()
	for i: int in total:
		sm._region_of[i] = 0
	# Layout: [0, c) clean (player-paid), [c, n) dirty, [n, n+hub0) hub ground.
	var paid := {}
	for i: int in total:
		if i < c:
			sm.cells.set_junk(i, 0.0)
			paid[i] = true
		elif i < n:
			sm.cells.set_junk(i, 0.8)
		else:
			sm.cells.set_junk(i, 0.0)
			sm.cells.set_flag(i, SphereCells.F_HUB)
	sm.cells.refresh_all()
	show._seen_revision = -1
	show._watch_departure()
	var need: int = ceili(gate * n - 1e-9)
	# The ledger: best survey a checkpoint saw, from our own ints.
	var best: float = 0.0
	show._process(0.01)  # _check_departure: records iff it sees the gate crossed
	if c >= need:
		best = float(c) / n
	if check:
		Homeward.hud_override = sm.planet_fraction()  # the fixture globe is not the tree's current scene
		show._t = HomewardDirector.CHECK_S
		show._process(0.01)
		Homeward.hud_override = -1.0
		best = maxf(best, float(c) / n)
	# The change.
	var lc: int = c
	var ln: int = n
	match kind:
		"F":
			sm.before_footprints.emit()
			if c >= need:
				best = maxf(best, float(c) / n)
			for j: int in mini(k, c):
				sm._clear_cell(c - 1 - j)
				lc -= 1
				ln -= 1
		"FD":
			sm.before_footprints.emit()
			if c >= need:
				best = maxf(best, float(c) / n)
			for j: int in mini(k, n - c):
				sm._clear_cell(c + j)
				ln -= 1
		"P":
			for j: int in mini(k, n - c):
				sm._clear_cell(c + j)
				ln -= 1
		"R":
			for j: int in hub0:
				var cell: int = n + j
				sm.cells.flags[cell] &= ~SphereCells.F_HUB
				sm.cells.state[cell] = 0
				sm.cells.junk[cell] = 0.8
				ln += 1
			sm.cells.refresh_all()
	# A frame later (the director polls every frame), then the profile through JSON (Continue).
	show._process(0.01)
	var live_need: int = ceili(gate * ln - 1e-9)
	if lc >= live_need and ln > 0:
		best = maxf(best, float(lc) / ln)
	CradleMode.profile = CradleMode.from_dict(JSON.parse_string(JSON.stringify(CradleMode.to_dict())))
	var live: float = sm.planet_fraction()
	Homeward.hud_override = live
	var counts := sm.live_counts()
	var exp_open: bool = best >= gate - Homeward.SHARE_EPS
	var got_open: bool = Homeward.leave_ready(0)
	var card: float = Goals.planet_pct(show.world)
	var hud_txt: String = HUD.fmt_small_pct(live * 100.0)
	var hud_open: bool = float(hud_txt) >= gate * 100.0 - 1e-6
	var shut_txt: String = Homeward.leave_text(0) if not got_open else ""
	var row := {}
	var why: Array = []
	if counts != Vector2i(lc, ln):
		why.append("counts %s != ledger (%d, %d)" % [counts, lc, ln])
	if got_open != exp_open:
		why.append("gate %s, ledger best %.6f" % [got_open, best])
	if (card >= gate - Homeward.SHARE_EPS) != got_open:
		why.append("card %.6f vs gate %s" % [card, got_open])
	if hud_open != got_open:
		why.append("HUD %s%% vs gate %s" % [hud_txt, got_open])
	if not got_open and shut_txt.contains("(%d%% now)" % roundi(gate * 100.0)):
		why.append("shut gate prints its own threshold: " + shut_txt)
	# Payable: every cell that counts as clean in the survey was paid by the player (hexes_paid)
	var unpaid_clean: int = 0
	for i: int in sm.cells.n:
		if sm.counts_for_pct(i, sm.all_regions_count()) and not sm.cells.is_dirty(i) and not paid.has(i):
			unpaid_clean += 1
	if unpaid_clean > 0:
		why.append("unpaid clean %d" % unpaid_clean)
	if not why.is_empty():
		row = {"gate": gate, "n": n, "c": c, "need": need, "kind": kind, "k": k, "check": check,
			"live": live, "hud": hud_txt, "card": card, "open": got_open, "why": why,
			"free_pct": live - float(c) / n}
	return row


func _sweep(gates: Array, ns: Array, ks: Array) -> Dictionary:
	var show := _director()
	var tally := {"cases": 0, "rows": 0, "by": {}}
	for g: float in gates:
		_set_gate(g)
		for n: int in ns:
			var need: int = ceili(g * n - 1e-9)
			for c: int in [need - 1, need, need + 1]:
				if c < 1 or c >= n:
					continue
				for kind: String in KINDS:
					for k: int in ks:
						for check: bool in [false, true]:
							var r := _case(show, g, n, c, kind, k, check)
							tally.cases += 1
							if not r.is_empty():
								tally.rows += 1
								var key: String = "%s/%s" % [kind, " & ".join((r.why as Array).map(func(s: String) -> String: return s.split(" ")[0]))]
								tally.by[key] = int(tally.by.get(key, 0)) + 1
								if rows.size() < 4000:
									rows.append(r)
	return tally


## Every surface vs the ledger at the pinned gate (0.15) and the fixture gates 0.25/0.35/0.45.
func test_ownership_matrix() -> void:
	var ns: Array = []
	for n: int in range(41, 2200, 97):
		ns.append(n)
	ns.append_array([20, 100, 2000, 8726])
	var t := _sweep([Homeward.leave_pct(0), 0.25, 0.35, 0.45], ns, [1, 2, 5])
	gut.p("O156 matrix: %d cases, %d mismatch rows" % [t.cases, t.rows])
	for key: String in t.by:
		gut.p("  %s: %d" % [key, t.by[key]])
	# Print the worst HUD gap and one sample per class.
	var seen := {}
	var worst := {}
	for r: Dictionary in rows:
		var key: String = "%s/%s" % [r.kind, str(r.why)]
		if (r.why as Array).size() > 0 and String((r.why as Array)[0]).begins_with("HUD"):
			if worst.is_empty() or float(r.live) < float(worst.live) - 0.0 and float(r.gate) == float(worst.gate):
				worst = r
		var cls: String = r.kind + "/" + String((r.why as Array)[0]).split(" ")[0]
		if not seen.has(cls):
			seen[cls] = true
			gut.p("  sample %s" % str(r))
	if not worst.is_empty():
		gut.p("  lowest HUD reading with the gate open: %s" % str(worst))
	# Hard invariants (anything but the known HUD display class fails the test).
	var hard: int = 0
	for r: Dictionary in rows:
		for w: String in r.why:
			if not w.begins_with("HUD"):
				hard += 1
	assert_eq(hard, 0, "gate, card, counts, shut text and payable ledger agree with the independent ledger")
	assert_gt(t.cases, 3000)
	# Pins the base display: after clean land goes under a building (F) or a legacy load gives hub
	# ground its junk back (R), the HUD reads the live share below the gate while gate and card say open.
	var hud_rows: int = rows.filter(func(r: Dictionary) -> bool: return String((r.why as Array)[0]).begins_with("HUD")).size()
	gut.p("O156 HUD-below-open-gate rows: %d" % hud_rows)
	assert_true(hud_rows > 0, "base 6762a034: HUD shows live ground (Goals.earned_departure is not applied to it)")


## Free survey credit: a building over dirty land raises the % with nothing cleaned or paid.
## Quantify how many dirty cells under buildings open the gate one cell early, per fixture.
func test_dirty_footprint_opens_gate_without_cleanup() -> void:
	var show := _director()
	_set_gate(Homeward.leave_pct(0))
	var n: int = 8726  # Verdance's counted cells on 6762a034 (test_planets_gate)
	var need: int = ceili(0.15 * n - 1e-9)
	var c: int = need - 1
	# Smallest k of dirty cells turned to hub ground that opens the gate with c clean cells.
	var k_open: int = -1
	for k: int in range(1, 20):
		var r := _case(show, 0.15, n, c, "FD", k, true)
		if Homeward.leave_ready(0):
			k_open = k
			break
	gut.p("O156 Verdance N=%d need=%d: %d dirty cells under buildings open the gate with %d cleaned" % [n, need, k_open, c])
	var k_exp: int = -1
	for k: int in range(1, 20):
		if ceili(0.15 * (n - k) - 1e-9) <= c:
			k_exp = k
			break
	assert_eq(k_open, k_exp, "the gate opens exactly when the shrunk denominator needs no more cells")


class LandingWorld extends Node3D:
	var launching := false
	var patch: Node3D
	var wren: Wren
	var orbit := SliceOrbit.new()
	var interactables := Interactables.new()

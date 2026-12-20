extends GutTest
## O004 · Departure exactly one hex below, at and above each planet's exit
## threshold. For every planet with a gate and a bounded sweep of survey
## denominators N, with c cleared cells for c = need-1, need, need+1
## (need = the first count that opens the gate), compare every surface that
## reads the threshold, all through production calls:
##   gate     Homeward.leave_ready, departure_blocker / leave_text "(N% now)"
##   card     Objectives.survey_progress (both card forms)
##   HUD/map  HUD.fmt_small_pct, TelescopeView._percent_number
##   rocket   Homeward.progress_blocker for the drive that this gate opens,
##            SystemMap.launch_blocker(null, k + 1) with that drive bought
##   persist  Homeward.store_current, the profile through JSON.stringify/parse
##            and Homeward.sanitize (as CradleMode loads it), then charted(k+1)
##            and discovered(k+1) from the next planet.
## Expected: every surface says "open" exactly when c >= need and no surface
## shows the target percentage while the gate is shut.

const N_MIN := 1000
const N_MAX := 60000
const N_STEP := 7

var _profile: Dictionary
var _persist: bool
var _flags: Dictionary


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_persist = CradleMode.persist
	_flags = GameState.flags.duplicate(true)
	CradleMode.persist = false
	GameState.flags = {"verdance_repair_route": false}


func after_each() -> void:
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	GameState.flags = _flags
	Homeward.hud_override = -1.0


func _setup(k: int) -> void:
	CradleMode.profile = CradleMode.default_profile()
	var ws: Array = CradleMode.worlds()
	for j: int in range(1, k + 1):
		ws.append({"index": j, "planet": str(Homeward.planet_def(j)["id"]), "slot": 100 + j})
	CradleMode.profile["current"] = k
	var s := Homeward.state()
	# Every earlier planet is past its own gate, with every tool that lifts caps.
	for j: int in k:
		s["pct"][str(Homeward.planet_def(j)["id"])] = 1.0
	s["techs"] = ["deep_drill", "tide_pump", "cryo_beacon", "heat_core"]
	s["drive"] = maxi(5 if k >= 1 else 0, 6 if k >= 3 else 0)


## The drive tier whose progress gate is planet k's exit (Mk V: Verdance, Mk VI: Tidewell), or 0.
func _drive_for(k: int) -> int:
	for d: Dictionary in Homeward.drive_defs():
		var pp: Variant = d.get("requires_planet_pct")
		if pp is Array and int(pp[0]) == k:
			return int(d["tier"])
	return 0


func _check(k: int, n: int, c: int, need: int, fails: Array) -> void:
	_setup(k)
	var g := Homeward.leave_pct(k)
	var share := float(c) / float(n)
	var open := c >= need
	var gp := roundi(g * 100.0)
	var tag := "%s N=%d c=%d need=%d" % [Homeward.planet_def(k)["id"], n, c, need]
	Homeward.hud_override = share
	if Homeward.leave_ready(k) != open:
		fails.append(tag + " leave_ready")
	var why := Homeward.departure_blocker(k)
	if (why == "") != open:
		fails.append(tag + " departure_blocker '%s'" % why)
	if not open and why.contains("(%d%% now)" % gp):
		fails.append(tag + " shut gate says %d%% now" % gp)
	var card: Array = Objectives.survey_progress(Vector2i(c, n), g, false)
	var card_x: Array = Objectives.survey_progress(Vector2i(c, n), g, true)
	var shown := "%d.00%%" % gp
	if str(card[1]).begins_with(shown) != open or str(card_x[1]).begins_with(shown) != open:
		fails.append(tag + " card '%s' / '%s'" % [card[1], card_x[1]])
	if not str(card_x[1]).ends_with("/ %d" % need):
		fails.append(tag + " card count '%s'" % card_x[1])
	var hud := HUD.fmt_small_pct(share * 100.0)
	if (float(hud) >= float(gp)) != open:
		fails.append(tag + " HUD " + hud)
	if (int(TelescopeView._percent_number(share, false, false)) >= gp) != open:
		fails.append(tag + " telescope " + TelescopeView._percent_number(share, false, false))
	var tier := _drive_for(k)
	if tier > 0:
		var pb := Homeward.progress_blocker(Homeward.drive_def(tier))
		if (pb == "") != open:
			fails.append(tag + " drive Mk %d blocker '%s'" % [tier, pb])
		Homeward.state()["drive"] = tier
	if k + 1 < Homeward.planets().size():
		var lb := SystemMap.launch_blocker(null, k + 1)
		if (lb == "") != open:
			fails.append(tag + " launch to next '%s'" % lb)
	# Persist: survey, save the profile as text, load it, stand on the next planet.
	Homeward.store_current(share)
	var text := JSON.stringify(CradleMode.to_dict())
	var back: Dictionary = JSON.parse_string(text)
	back["homeward"] = Homeward.sanitize(back.get("homeward", {}))
	CradleMode.profile = back
	if k + 1 < Homeward.planets().size():
		var ws: Array = CradleMode.worlds()
		ws.append({"index": ws.size(), "planet": str(Homeward.planet_def(k + 1)["id"]), "slot": 200})
		CradleMode.profile["current"] = ws.size() - 1
		Homeward.hud_override = 0.0
		var pcts := Homeward.pct_list()
		if Homeward.charted(k + 1, pcts) != open:
			fails.append(tag + " charted after reload (stored %.17f)" % Homeward.stored_pct(k))
		if open and Homeward.stored_pct(k) < g - Homeward.SHARE_EPS:
			fails.append(tag + " stored below gate after reload %.17f" % Homeward.stored_pct(k))


func test_one_hex_below_at_and_above_every_gate() -> void:
	var fails: Array = []
	var cases := 0
	for k: int in Homeward.planets().size():
		var g := Homeward.leave_pct(k)
		if g <= 0.0:
			continue
		var n := N_MIN
		while n <= N_MAX:
			var need := 0
			while float(need) / float(n) < g - Homeward.SHARE_EPS:
				need += 1
			for c: int in [need - 1, need, need + 1]:
				_check(k, n, c, need, fails)
				cases += 1
			n += N_STEP
	gut.p("[O004] %d cases over %d planets, N %d..%d step %d: %d mismatches" % [cases, 4, N_MIN, N_MAX, N_STEP, fails.size()])
	for f: String in fails.slice(0, 20):
		gut.p("[O004] " + f)
	assert_eq(fails.size(), 0)


## Exact ties: denominators where gate * N is a whole number (the share equals
## the gate exactly) must open on that cell and not one before.
func test_exact_ties_open_on_the_cell() -> void:
	var fails: Array = []
	for k: int in 4:
		for n: int in [20, 100, 2000, 8720, 20000, 40000]:
			var need := roundi(Homeward.leave_pct(k) * n)
			_check(k, n, need - 1, need, fails)
			_check(k, n, need, need, fails)
	for f: String in fails:
		gut.p("[O004] tie " + f)
	assert_eq(fails.size(), 0)


## Oracle teeth: calling the cell before the gate "open" must be caught.
func test_checker_catches_a_wrong_threshold() -> void:
	var fails: Array = []
	_check(0, 8726, 1308, 1308, fails)
	gut.p("[O004] teeth: %d mismatches, e.g. %s" % [fails.size(), fails[0] if not fails.is_empty() else ""])
	assert_gt(fails.size(), 3)

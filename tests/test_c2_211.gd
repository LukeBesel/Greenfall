extends "res://tools/claude2/c211/econ_fixture.gd"
## C211-C215 Economy strategy search (Claude 2, Fable 5.2 lane). See docs/claude2/C211.md.

func _crew_rows(scoopies: int, s_tier: int, haulers: int, h_tier: int = 0) -> Array:
	var out: Array = []
	for i: int in scoopies:
		out.append(["scoopie", s_tier, 0])
	for i: int in haulers:
		out.append(["haulbug", h_tier, 0])
	return out


## DOE: crew income response on Tidewell (real grid) to crew size, Mk tier, fleet upgrades and
## woken far yards. 30 simulated minutes each after a 5 minute warm-up; prints one line per case.
func test_m1_crew_doe() -> void:
	var cases: Array = [
		# label, scoopies, s_tier, haulers, n_far, upgrades
		["kit", 3, 1, 2, 0, {}],
		["kit n1", 3, 1, 2, 1, {}],
		["kit n3", 3, 1, 2, 3, {}],
		["1 MkI", 1, 0, 1, 0, {}],
		["3 MkI", 3, 0, 1, 0, {}],
		["6 MkII 2h", 6, 1, 2, 0, {}],
		["9 MkII 2h", 9, 1, 2, 0, {}],
		["9 MkII 4h", 9, 1, 4, 0, {}],
		["3 MkIV", 3, 3, 2, 0, {}],
		["kit rate8", 3, 1, 2, 0, {"bot_scoopie_scoop_rate": 8}],
		["kit eff10", 3, 1, 2, 0, {"bot_scoopie_efficiency": 10}],
		["kit cap8", 3, 1, 2, 0, {"bot_scoopie_capacity": 8}],
		["kit spd8", 3, 1, 2, 0, {"bot_scoopie_speed": 8}],
		["kit all8 n1", 3, 1, 2, 1, {"bot_scoopie_scoop_rate": 8, "bot_scoopie_efficiency": 8, "bot_scoopie_capacity": 8, "bot_scoopie_speed": 8}],
		["9 MkIV 4h all8 n2", 9, 3, 4, 2, {"bot_scoopie_scoop_rate": 8, "bot_scoopie_efficiency": 8, "bot_scoopie_capacity": 8, "bot_scoopie_speed": 8}],
	]
	for c: Array in cases:
		make(2, int(c[4]), _crew_rows(int(c[1]), int(c[2]), int(c[3])), {"upgrades": c[5]})
		advance(300.0)
		var h0 := hexes()
		var c0 := earned("cubes")
		advance(1800.0)
		var dh := hexes() - h0
		var dc := earned("cubes") - c0
		print("[c211] doe %s | s=%d tier=%d h=%d far=%d trade=%.4f up=%s | hex/min %.3f money/min %.2f money/hex %.2f bales_waiting=%d" % [
			c[0], c[1], c[2], c[3], c[4], Hub.trade_mult(), str(c[5]), dh / 30.0, dc / 30.0, dc / maxf(dh, 1.0), _crew.bales.size()])
		assert_gt(dh, 0)
		_teardown_case()


const ALL8 := {"bot_scoopie_scoop_rate": 8, "bot_scoopie_efficiency": 8, "bot_scoopie_capacity": 8, "bot_scoopie_speed": 8}


func _unsold() -> float:
	var v := 0.0
	for b: Dictionary in _crew.bales:
		v += float(b.get("value", 0.0))
	for u: Dictionary in _crew.units:
		for x: Variant in u["carry"]:
			v += float(x)
	return v


func _region_line(tag: String) -> void:
	var sizes: Array = []
	for i: int in _sites.regions.size():
		var dirty := 0
		for c: int in _sites.regions[i]:
			dirty += 1 if _crew.cells.is_dirty(c) else 0
		sizes.append("%d/%d" % [dirty, _sites.regions[i].size()])
	print("[c211] regions %s dirty/size %s counted=%s" % [tag, str(sizes), str(_sites.planet_counts())])


## Finder DOE: Parts per minute of one Parts Finder (the only Parts a robot ever earns) against
## Mk tier, Search speed level, woken far yards and a competing cleaning crew.
func test_m2_finder_doe() -> void:
	var cases: Array = [
		# label, planet k, far, finder tier, search level, scoopies (Mk II)
		["V t0", 0, 0, 0, 0, 0], ["V t0 far5", 0, 5, 0, 0, 0], ["V t0 far5 +18 scoopie", 0, 5, 0, 0, 18],
		["T t0", 2, 0, 0, 0, 0], ["T t0 +3 scoopie", 2, 0, 0, 0, 3], ["T t0 far1", 2, 1, 0, 0, 0], ["T t0 far3", 2, 3, 0, 0, 0], ["T t0 far5", 2, 5, 0, 0, 0],
		["T t0 s5", 2, 0, 0, 5, 0], ["T t1", 2, 0, 1, 0, 0], ["T t3", 2, 0, 3, 0, 0], ["T t3 s5", 2, 0, 3, 5, 0], ["T t3 s5 far1", 2, 1, 3, 5, 0],
	]
	for c: Array in cases:
		var crew: Array = [["finder", int(c[3]), 0]]
		for i: int in int(c[5]):
			crew.append(["scoopie", 1, 0])
		if int(c[5]) > 0:
			crew.append(["haulbug", 0, 0])
		make(int(c[1]), int(c[2]), crew, {"upgrades": {"bot_finder_work_rate": int(c[4])}})
		advance(120.0)
		var p0 := earned("parts")
		var s0 := _crew.searched.size()
		advance(1800.0)
		var finds := _crew.searched.size() - s0
		print("[c211] finder %s | far=%d tier=%d search=%d scoopies=%d work_rate=%.2f | Parts/min %.2f finds/min %.3f s/find %.1f Parts/find %.1f" % [
			c[0], c[2], c[3], c[4], c[5], Economy.robot_stat("finder", "work_rate", int(c[3])), (earned("parts") - p0) / 30.0, finds / 30.0, 1800.0 / maxf(finds, 1.0), (earned("parts") - p0) / maxf(finds, 1.0)])
		assert_gt(finds, 0)
		_teardown_case()


## Per-planet crew constants: hex value split into the trade-free hex bonus S and the bale value B
## (money/hex = S + B x trade), from the same crew at 0 and 1 woken far yards; region sizes.
func test_m3_planet_constants() -> void:
	for k: int in 5:
		var rows: Array = []
		for far: int in [0, 1]:
			make(k, far, _crew_rows(3, 1, 4))
			if far == 0:
				_region_line(str(Homeward.planet_def(k)["id"]))
			advance(300.0)
			var h0 := hexes()
			var c0 := earned("cubes") + _unsold() * Hub.trade_mult()
			advance(1500.0)
			var dh := float(hexes() - h0)
			var dv := earned("cubes") + _unsold() * Hub.trade_mult() - c0
			rows.append([Hub.trade_mult(), dv / dh, dh / 25.0])
			_teardown_case()
		var b := (float(rows[1][1]) - float(rows[0][1])) / (float(rows[1][0]) - float(rows[0][0]))
		var s := float(rows[0][1]) - b * float(rows[0][0])
		print("[c211] planet %s | S=%.2f B=%.2f | value/hex far0 %.2f far1 %.2f | hex/min 3 MkII %.3f %.3f" % [Homeward.planet_def(k)["id"], s, b, rows[0][1], rows[1][1], rows[0][2], rows[1][2]])
		assert_gt(b, 0.0)


## Exhaustion: what a strong crew can ever earn on Tidewell with 0 and with 1 far yard woken.
func test_m4_region_exhaustion() -> void:
	for far: int in [0, 1]:
		make(2, far, _crew_rows(9, 3, 6), {"upgrades": ALL8})
		_region_line("tidewell far%d start" % far)
		var last := -1
		var t := 0
		while t < 16 and hexes() != last:
			last = hexes()
			advance(1800.0)
			t += 1
			print("[c211] exhaust far=%d t=%.1fh hexes=%d money=%.0f unsold=%.0f pct=%.4f" % [far, t * 0.5, hexes(), earned("cubes"), _unsold() * Hub.trade_mult(), float(_sites.planet_counts().x) / float(_sites.planet_counts().y)])
		_region_line("tidewell far%d end" % far)
		assert_gt(hexes(), 0)
		_teardown_case()


## Value per hex against Bale quality level and Mk tier (haulers plentiful, unsold bales counted),
## and hauling throughput against hauler count.
func test_m5_quality_and_haul() -> void:
	var cases: Array = [
		# label, scoopies, s_tier, haulers, h_tier, upgrades
		["q MkI e0", 3, 0, 4, 0, {}], ["q MkII e0", 3, 1, 4, 0, {}], ["q MkII e10", 3, 1, 4, 0, {"bot_scoopie_efficiency": 10}], ["q MkII e20", 3, 1, 4, 0, {"bot_scoopie_efficiency": 20}],
		["q MkIII e0", 3, 2, 4, 0, {}], ["q MkIV e0", 3, 3, 4, 0, {}], ["q MkIV e20", 3, 3, 4, 0, {"bot_scoopie_efficiency": 20}],
		["r MkII r15", 3, 1, 4, 0, {"bot_scoopie_scoop_rate": 15}], ["r MkIV r15", 3, 3, 4, 0, {"bot_scoopie_scoop_rate": 15}],
		["h 9MkIV r8 1h", 9, 3, 1, 0, {"bot_scoopie_scoop_rate": 8}], ["h 9MkIV r8 2h", 9, 3, 2, 0, {"bot_scoopie_scoop_rate": 8}],
		["h 9MkIV r8 4h", 9, 3, 4, 0, {"bot_scoopie_scoop_rate": 8}], ["h 9MkIV r8 9h", 9, 3, 9, 0, {"bot_scoopie_scoop_rate": 8}],
		["h 9MkIV r8 2h carry5 spd8", 9, 3, 2, 0, {"bot_scoopie_scoop_rate": 8, "bot_haulbug_carry": 5, "bot_haulbug_speed": 8}],
	]
	for c: Array in cases:
		make(2, 0, _crew_rows(int(c[1]), int(c[2]), int(c[3]), int(c[4])), {"upgrades": c[5]})
		advance(300.0)
		var h0 := hexes()
		var c0 := earned("cubes")
		var u0 := _unsold() * Hub.trade_mult()
		advance(1500.0)
		var dh := float(hexes() - h0)
		var dc := earned("cubes") - c0
		var du := _unsold() * Hub.trade_mult() - u0
		print("[c211] qh %s | hex/min %.3f sold/min %.2f unsold growth/min %.2f value/hex %.2f eff=%.2f" % [c[0], dh / 25.0, dc / 25.0, du / 25.0, (dc + du) / maxf(dh, 1.0), Economy.robot_stat("scoopie", "efficiency", int(c[2]))])
		assert_gt(dh, 0.0)
		_teardown_case()


# ---------------------------------------------------------------------------------------------
# C213 / C215: purchase paths on a fresh Tidewell landing to the Mk VI drive (1.2M money + 500
# Parts + 15% clean). SIMULATED RESULT: forced fresh-landing state (arrival kit and wallet from
# data/homeward.json), production crew simulation and prices, Lumi modelled at O028's floor rate.

const ROBOT_ACTIONS := ["wake", "hire:scoopie", "hire:haulbug", "hire:finder", "tier:scoopie", "tier:haulbug",
	"up:bot_scoopie_scoop_rate", "up:bot_scoopie_efficiency", "up:bot_scoopie_capacity", "up:bot_scoopie_speed",
	"up:bot_haulbug_carry", "up:bot_haulbug_speed", "up:bot_finder_work_rate", "base"]
const STEP_CAP_MIN := 600
var _cap_min := STEP_CAP_MIN  ## simulated minutes stepped before the rest is extrapolated


func _fresh_tidewell() -> void:
	var a := Homeward.arrival_kit(2)
	make(2, 0, kit(2), {"start_pct": 0.0, "cubes": float(a["cubes"]), "parts": float(a["parts"])})


func _pct() -> float:
	var c := _sites.planet_counts()
	return float(c.x) / float(c.y)


func _drive_ready() -> bool:
	var cost := price("drive")
	return not cost.is_empty() and Hub.can_pay(cost) and _pct() >= 0.15


## Runs one path. `plan` = purchases bought strictly in order, each as soon as it is affordable
## (an entry that is not offered is skipped); `novice` = instead buy the cheapest offered robot
## action whenever one is affordable. Returns a result row; the drive is bought through
## Homeward.buy_drive when money, Parts and the 15% gate are all met.
func _run_path(label: String, plan: Array, novice: bool = false) -> Dictionary:
	_fresh_tidewell()
	var queue := plan.duplicate()
	var minutes := 0
	var idle := 0
	var last_hex := -1
	var bought_drive := false
	var extrapolated := 0.0
	var money_min := -1  # first simulated minute at which the drive's money and Parts are both in the wallet
	var idle_min := -1   # minute after which the crew cleaned nothing more
	var need: Dictionary = price("drive")
	while minutes < _cap_min:
		if money_min < 0 and (novice or queue.is_empty()) and Hub.can_pay(need):
			money_min = minutes
		if _drive_ready():
			bought_drive = buy("drive")
			break
		if money_min >= 0 and idle >= 30:
			break  # paid for, but the gate is short and the crew has nothing left to clean
		if novice:
			var best := ""
			var best_cost := INF
			for act: String in ROBOT_ACTIONS:
				var c: Dictionary = price(act)
				if not c.is_empty() and Hub.can_pay(c) and float(c.get("cubes", 0.0)) < best_cost:
					best = act
					best_cost = float(c.get("cubes", 0.0))
			if best != "":
				buy(best)
		else:
			while not queue.is_empty():
				var c: Dictionary = price(str(queue[0]))
				if c.is_empty():
					queue.pop_front()
				elif Hub.can_pay(c) and buy(str(queue[0])):
					queue.pop_front()
				else:
					break
		advance(60.0, lumi(2))
		minutes += 1
		idle = idle + 1 if hexes() == last_hex else 0
		if idle == 30:
			idle_min = minutes - 30
		last_hex = hexes()
		if not novice and queue.is_empty() and idle >= 30:
			break  # crew has nothing left to clean and nothing left to buy: only Lumi earns now
	assert_ledger(label)
	if not bought_drive and money_min < 0:
		var l: Dictionary = lumi(2)
		var m_money := maxf(0.0, float(need["cubes"]) - bal("cubes")) / (float(l["cpm_x1"]) * Hub.trade_mult())
		var m_parts := maxf(0.0, float(need["parts"]) - bal("parts")) / float(l["ppm"])
		extrapolated = maxf(m_money, m_parts)
	var buys: Array = []
	for e: Dictionary in _log:
		buys.append("%s@%dm" % [e["what"], int(float(e["t"]) / 60.0)])
	if money_min < 0:
		money_min = minutes + int(ceilf(extrapolated))
	var gate_short := maxi(0, ceili(0.15 * float(_sites.planet_counts().y)) - _sites.planet_counts().x)
	var row := {"label": label, "minutes": minutes, "drive": bought_drive, "extra_min": extrapolated, "total_h": money_min / 60.0, "gate_short": gate_short, "idle_min": idle_min,
		"pct": _pct(), "hexes": hexes(), "money": bal("cubes"), "parts": bal("parts"), "spent": _spent.duplicate(), "trade": Hub.trade_mult(), "n_buys": _log.size()}
	print("[c211] path %s | drive=%s stepped=%dmin extrapolated=%.0fmin paid_for_at=%.1fh crew_idle_from=%dmin gate_short_hexes=%d | far=%d trade=%.3f pct=%.4f hexes=%d money=%.0f parts=%.0f spent=%.0f/%.0f buys=%d" % [
		label, str(bought_drive), minutes, extrapolated, row["total_h"], idle_min, gate_short, Hub.far_restored(), Hub.trade_mult(), _pct(), hexes(), bal("cubes"), bal("parts"), _spent["cubes"], _spent["parts"], _log.size()])
	print("[c211] path %s purchases: %s" % [label, ", ".join(buys.slice(0, 60))])
	_teardown_case()
	return row


func _wakes(n: int) -> Array:
	var out: Array = []
	for i: int in n:
		out.append("wake")
	return out


## C213: first Mk VI with 0 optional base wakes against 1 (and 2..5 for the optimum).
func test_c213_wakes_to_mk_vi() -> void:
	_fresh_tidewell()
	var quotes: Array = []
	for act: String in ROBOT_ACTIONS + ["drive"]:
		quotes.append("%s=%s" % [act, str(price(act))])
	print("[c211] fresh Tidewell quotes: %s | wallet %.0f/%.0f trade %.4f crew cap %d" % ["; ".join(quotes), bal("cubes"), bal("parts"), Hub.trade_mult(), Fleet.crew_cap_at(4)])
	_teardown_case()
	var rows: Array = []
	for n: int in 6:
		rows.append(_run_path("wakes%d" % n, _wakes(n)))
	assert_gt(float(rows[0]["total_h"]), float(rows[1]["total_h"]), "one wake reaches Mk VI sooner than none")


## C215: cheapest feasible path found by a plan grid (replayed to the real drive purchase), and
## one greedy novice path.
func _rep(action: String, n: int) -> Array:
	var out: Array = []
	for i: int in n:
		out.append(action)
	return out


func test_c215_cheapest_and_novice() -> void:
	_cap_min = 900
	var packs := {
		"none": [],
		"rate6": _rep("up:bot_scoopie_scoop_rate", 6),
		"scoop3": _rep("hire:scoopie", 3),
		"scoop3+rate6+haul2": _rep("hire:scoopie", 3) + _rep("up:bot_scoopie_scoop_rate", 6) + _rep("hire:haulbug", 2),
	}
	var best: Dictionary = {}
	for n: int in [4, 5]:
		for p: String in packs:
			var row := _run_path("wakes%d+%s" % [n, p], _wakes(n) + packs[p])
			if bool(row["drive"]) and (best.is_empty() or int(row["minutes"]) < int(best["minutes"])):
				best = row
	if not best.is_empty():
		print("[c211] fastest of grid: %s drive bought at %d min, spent %s" % [best["label"], best["minutes"], str(best["spent"])])
	var nov := _run_path("novice", [], true)
	_cap_min = STEP_CAP_MIN
	assert_gt(int(nov["n_buys"]), 0)
	assert_false(best.is_empty(), "at least one grid plan bought the Mk VI drive inside 15 simulated hours")


## C212: return of every robot purchase on the Tidewell kit crew. Each option is bought through the
## production purchase calls with a large forced wallet (so its full cumulative price is charged
## and recorded), then 25 simulated minutes are measured after a 5 minute warm-up. Gain = money
## sold plus the growth in unsold bale value, against the same crew with nothing bought.
## SIMULATED RESULT. An option is "dominated" when another option costs no more and gains more.
func test_c212_dominated_robot_purchases() -> void:
	var options: Array = [
		["nothing", []],
		["Scoop rate x4", _rep("up:bot_scoopie_scoop_rate", 4)], ["Bale quality x4", _rep("up:bot_scoopie_efficiency", 4)],
		["Load x4", _rep("up:bot_scoopie_capacity", 4)], ["Speed x4", _rep("up:bot_scoopie_speed", 4)],
		["Hauler carry x4", _rep("up:bot_haulbug_carry", 4)], ["Hauler speed x4", _rep("up:bot_haulbug_speed", 4)],
		["1 scoopie", ["hire:scoopie"]], ["2 scoopies", _rep("hire:scoopie", 2)], ["1 hauler", ["hire:haulbug"]],
		["Hauler Mk II", ["tier:haulbug"]], ["Scoopie Mk III", ["tier:scoopie"]], ["1 wake", ["wake"]],
	]
	for far: int in [0, 3]:
		var base := 0.0
		var rows: Array = []
		for o: Array in options:
			make(2, far, kit(2), {"cubes": 1.0e7, "parts": 1.0e5})
			for act: String in o[1]:
				assert_true(buy(act), "%s bought (%s)" % [act, o[0]])
			var cost_c := float(_spent["cubes"])
			var cost_p := float(_spent["parts"])
			advance(300.0)
			var h0 := hexes()
			var v0 := earned("cubes") + _unsold() * Hub.trade_mult()
			advance(1500.0)
			var rate := (earned("cubes") + _unsold() * Hub.trade_mult() - v0) / 25.0
			if str(o[0]) == "nothing":
				base = rate
			rows.append([str(o[0]), cost_c, cost_p, rate - base, (hexes() - h0) / 25.0])
			assert_ledger(str(o[0]))
			_teardown_case()
		for r: Array in rows:
			var dominated_by := ""
			for q: Array in rows:
				if q[0] != r[0] and r[0] != "nothing" and float(q[1]) <= float(r[1]) and float(q[2]) <= float(r[2]) and float(q[3]) > float(r[3]):
					dominated_by = str(q[0])
					break
			print("[c211] c212 far=%d %s | cost %.0f money %.0f Parts | gain %.1f money/min (base %.1f) hex/min %.2f | payback %.0f min | dominated by: %s" % [
				far, r[0], r[1], r[2], r[3], base, r[4], float(r[1]) / maxf(float(r[3]), 0.001) if r[0] != "nothing" else 0.0, dominated_by if dominated_by != "" else "-"])
		assert_gt(base, 0.0)


## C212: Bale Pressure (compactor_pressure) prices and stat from production code, and whether it
## changes what a robot crew earns (forced level 10 against 0 on the kit crew).
func test_c212_bale_pressure() -> void:
	var total := float(Economy.upgrade_cost("baler", 0).to_float())
	var line: Array = ["baler=%.0f" % total]
	for lv: int in 12:
		total += Economy.upgrade_cost("compactor_pressure", lv).to_float()
		line.append("L%d=%.0f (sum %.0f)" % [lv + 1, Economy.upgrade_cost("compactor_pressure", lv).to_float(), total])
	print("[c211] bale pressure prices: %s" % ", ".join(line))
	var vals: Array = []
	for lv: int in [0, 10]:
		make(2, 0, kit(2), {"upgrades": {"baler": 1, "compactor_pressure": lv}})
		var mult := float(Economy.stat("cube_value_mult"))
		advance(300.0)
		var h0 := hexes()
		var v0 := earned("cubes") + _unsold() * Hub.trade_mult()
		advance(900.0)
		vals.append((earned("cubes") + _unsold() * Hub.trade_mult() - v0) / maxf(float(hexes() - h0), 1.0))
		print("[c211] bale pressure L%d: cube_value_mult=%.3f robot crew value/hex %.2f" % [lv, mult, vals[-1]])
		_teardown_case()
	assert_gt(float(vals[0]), 0.0)


## C211/C215: order search. The same purchases as the fastest grid plan, in other orders.
func test_c215_orderings() -> void:
	_cap_min = 900
	var crew: Array = _rep("hire:scoopie", 3) + _rep("up:bot_scoopie_scoop_rate", 6) + _rep("hire:haulbug", 2)
	var crew_light: Array = _rep("hire:scoopie", 3) + _rep("up:bot_scoopie_scoop_rate", 6)
	var plans := {
		"crew first, 4 wakes": crew + _wakes(4),
		"2 wakes, crew, 2 wakes": _wakes(2) + crew + _wakes(2),
		"3 wakes, crew, 1 wake": _wakes(3) + crew + _wakes(1),
		"3 wakes, scoop3+rate6, 1 wake": _wakes(3) + crew_light + _wakes(1),
		"3 wakes, 5 scoopies, rate10, 2 haulers, 1 wake": _wakes(3) + _rep("hire:scoopie", 5) + _rep("up:bot_scoopie_scoop_rate", 10) + _rep("hire:haulbug", 2) + _wakes(1),
	}
	var best: Dictionary = {}
	for p: String in plans:
		var row := _run_path(p, plans[p])
		if bool(row["drive"]) and (best.is_empty() or int(row["minutes"]) < int(best["minutes"])):
			best = row
	_cap_min = STEP_CAP_MIN
	assert_false(best.is_empty(), "an ordering bought the drive")
	print("[c211] fastest ordering: %s drive bought at %d min, spent %s" % [best["label"], best["minutes"], str(best["spent"])])

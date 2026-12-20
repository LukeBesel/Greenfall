extends GutTest
## O109 (docs/opus/O109.md): abnormal but valid high balances against the real wallet
## (GameState.can_afford / spend / settle_order / _change_balance), the real price formulas
## (Economy.upgrade_cost / cost_for_n / max_affordable / buy_upgrade, Hub.far_cost, HubPlan.wake_cost,
## BotFabricator.robot_cost, Hub.scrubber_cost), the real display helpers (Currencies.have_text /
## amount_text / cost_text / exact_text / missing, L10nFmt.amount, HubPanel.cost_text) and the real save
## writer (GameState.to_dict -> SaveManager.write_dict -> read_dict -> GameState.from_dict).
##
## test_now_*  : facts that hold on base 6762a034 (pass on base).
## test_defect_*: the O109 counterexamples, asserted as they are on base (they flip when the
##               proposed diff in docs/opus/O109.md is applied; see _patched()).

const BALANCES: Array[float] = [
	1.0e6, 1.0e6 - 0.5, 1.0e9, 2147483647.0, 2147483648.0, 2147483649.0, 4294967296.0,
	1.0e12 + 0.25, 123456789.987654, 9.0e13 + 0.5, 1.0e14, 2.5e14, 9.99e14,
]

var _keep: Dictionary = {}


func before_each() -> void:
	_keep = {"cur": GameState.currencies.duplicate(true), "stats": GameState.stats.duplicate(true),
		"flags": GameState.flags.duplicate(true), "world": GameState.world.duplicate(true),
		"upgrades": GameState.upgrades.duplicate(true), "fmt": Settings.number_format,
		"planet": PlanetCfg.current}
	Settings.number_format = BigNum.Format.SHORT
	PlanetCfg.current = "verdance"


func after_each() -> void:
	GameState.currencies = _keep.cur
	GameState.stats = _keep.stats
	GameState.flags = _keep.flags
	GameState.world = _keep.world
	GameState.upgrades = _keep.upgrades
	Settings.number_format = _keep.fmt
	PlanetCfg.current = _keep.planet


## The proposed diff (docs/opus/O109.md) marks each hunk "[O109]".
func _patched_display() -> bool:
	return FileAccess.get_file_as_string("res://core/currencies.gd").contains("[O109]")


func _patched_wallet() -> bool:
	return FileAccess.get_file_as_string("res://autoload/GameState.gd").contains("[O109]")


func _patched_save() -> bool:
	return FileAccess.get_file_as_string("res://autoload/SaveManager.gd").contains("[O109]")


## What every production reader does with a BigNum balance (have_units / snap_amount): the raw
## mantissa x 10^e product is not an exact integer (2.03 x 100 = 203.00000000000003).
func _units(v: float) -> float:
	return Currencies.snap_amount(v)


## Same money: the same whole units and a fraction equal to the double precision of the balance.
func _same(got: float, want: float) -> bool:
	return Currencies.have_units(got) == Currencies.have_units(want) \
		and absf(got - want) <= maxf(absf(want), 1.0) * 4.0e-15


func _put(id: String, v: float) -> void:
	GameState.currencies[id] = BigNum.from_float(v)
	if id == "parts":
		GameState.flags["whole_carry"] = {}


func _bal(id: String = "cubes") -> float:
	return GameState.get_currency(id).to_float()


# --- (a) price scaling ---------------------------------------------------------------------------

func test_now_every_upgrade_price_is_finite_whole_positive_and_monotone_to_its_cap() -> void:
	var checked := 0
	var worst_noise := 0.0
	for id: String in Economy.upgrade_defs:
		var cap: int = Economy.upgrade_max(id)
		var top: int = cap if cap > 0 else 60
		var prev := 0.0
		for lv: int in range(0, top + 1):
			var c: BigNum = Economy.upgrade_cost(id, lv)
			var v := c.to_float()
			assert_false(is_nan(v) or is_inf(v), "%s lv %d finite" % [id, lv])
			assert_gt(v, 0.0, "%s lv %d positive" % [id, lv])
			assert_eq(_units(v), roundf(v), "%s lv %d whole (%s)" % [id, lv, str(v)])
			worst_noise = maxf(worst_noise, absf(v - roundf(v)))
			if lv > 0 and not (lv == 1 and Economy.upgrade_defs[id].has("first_cost")):
				assert_true(v >= prev, "%s lv %d monotone %s >= %s" % [id, lv, str(v), str(prev)])
			prev = v
			checked += 1
	gut.p("O109 upgrade quotes checked: %d, largest raw distance from a whole number %s (snapped away)" % [checked, str(worst_noise)])
	assert_lt(worst_noise, 1.0e-6)


## Latent: cost_at switches formula at level 300 and drops the fractional part of the exponent,
## so the quote falls. No production upgrade has a cap >= 300 on 6762a034 (largest cap: 30).
func test_now_cost_at_drops_at_level_300_but_no_cap_reaches_it() -> void:
	var worst_cap := 0
	for id: String in Economy.upgrade_defs:
		worst_cap = maxi(worst_cap, Economy.upgrade_max(id))
		assert_gt(Economy.upgrade_max(id), 0, "%s has a finite cap (max_affordable room would be 1000)" % id)
	assert_lt(worst_cap, 300)
	var a := Economy.cost_at(55.0, 1.6, 299)
	var b := Economy.cost_at(55.0, 1.6, 300)
	gut.p("O109 cost_at(55,1.6,299)=%s  300=%s" % [a, b])
	assert_true(b.lt(a), "latent non-monotone step at level 300")
	# Never NaN/negative even far beyond: BigNum clamps INF.
	var far := Economy.cost_at(55.0, 1.6, 100000)
	assert_false(is_nan(far.mantissa))
	assert_gt(far.mantissa, 0.0)


func test_now_other_price_formulas_stay_whole_and_finite_far_past_play() -> void:
	for n: int in [0, 1, 2, 3, 4, 5, 8, 12, 20, 40]:
		var c: Dictionary = Hub.far_cost(n)
		for k: String in c:
			var v := float(c[k])
			assert_false(is_nan(v) or is_inf(v), "far_cost %d %s" % [n, k])
			assert_gt(v, 0.0)
	for t: String in Economy.robots:
		for pid: String in ["verdance", "tidewell", "rime"]:
			var rc: Dictionary = BotFabricator.robot_cost(t, pid)
			for k: String in rc:
				assert_eq(float(rc[k]), roundf(float(rc[k])), "robot_cost %s %s %s" % [t, pid, k])


# --- (c) exact subtraction ------------------------------------------------------------------------

func test_now_whole_prices_subtract_exactly_below_2_5e14() -> void:
	var prices: Array[float] = [1.0, 7.0, 999.0, 1500.0, 150000.0, 1208001.0, 3.0e8]
	var cases := 0
	for b: float in BALANCES:
		if b >= 2.5e14:
			continue
		for p: float in prices:
			if p > b:
				continue
			_put("cubes", b)
			assert_true(GameState.spend("cubes", BigNum.from_float(p)))
			assert_true(_same(_bal(), b - p), "cubes %s - %s = %s" % [str(b), str(p), String.num(_bal(), 4)])
			_put("cubes", b)
			assert_true(GameState.settle_order({"cubes": p}))
			assert_true(_same(_bal(), b - p), "settle %s - %s = %s" % [str(b), str(p), String.num(_bal(), 4)])
			cases += 1
	gut.p("O109 exact subtraction cases: %d" % cases)


func test_now_parts_stay_whole_at_2_pow_31_and_2_pow_49() -> void:
	for b: float in [2147483647.0, 2147483648.0, 562949953421312.0, 1.0e14]:
		_put("parts", b)
		GameState.add_currency("parts", BigNum.from_float(0.5))
		assert_eq(Currencies.have_units(_bal("parts")), b, "half a part carried at %s: %s" % [str(b), String.num(_bal("parts"), 3)])
		GameState.add_currency("parts", BigNum.from_float(0.5))
		assert_eq(Currencies.have_units(_bal("parts")), b + 1.0, "carry completes a part at %s: %s" % [str(b), String.num(_bal("parts"), 3)])
		assert_true(GameState.spend("parts", BigNum.from_float(30.0)))
		assert_eq(Currencies.have_units(_bal("parts")), b - 29.0, "%s - 30: %s" % [str(b + 1.0), String.num(_bal("parts"), 3)])


## 2^53 - 1 Parts: past 1e15 the whole-unit carry is skipped (BigNum path). Record what happens.
func test_now_parts_at_2_pow_53_minus_one() -> void:
	var b := 9007199254740991.0
	_put("parts", b)
	GameState.add_currency("parts", BigNum.from_float(0.5))
	var after_half := _bal("parts")
	assert_true(GameState.spend("parts", BigNum.from_float(30.0)))
	var after_spend := _bal("parts")
	gut.p("O109 parts 2^53-1: +0.5 -> %s ; -30 -> %s (want %s)" % [String.num(after_half, 1), String.num(after_spend, 1), String.num(b - 30.0, 1)])
	assert_true(absf(after_spend - (b - 30.0)) <= 16.0, "within one mantissa step of 2^53 - 31")
	assert_true(after_spend >= 0.0)


## Beyond 1e15 the wallet switches to BigNum mantissa arithmetic: a price under about
## balance x 1.1e-16 is not subtracted at all, and BigNum.add ignores anything 17+ orders smaller.
func test_now_purchases_become_free_past_float_precision() -> void:
	var rows: Array[String] = []
	for pair: Array in [[1.0e15, 1.0], [1.0e16, 1.0], [1.0e19, 1000.0], [1.0e20, 150000.0], [1.0e33, 1.0e15]]:
		_put("cubes", pair[0])
		var before := GameState.get_currency("cubes").copy()
		assert_true(GameState.spend("cubes", BigNum.from_float(pair[1])))
		var after := GameState.get_currency("cubes")
		var free := after.compare(before) == 0
		rows.append("%s - %s: %s" % [str(pair[0]), str(pair[1]), "FREE" if free else "charged"])
	gut.p("O109 precision tail: " + "; ".join(rows))
	_put("cubes", 1.0e20)
	assert_true(GameState.spend("cubes", BigNum.from_float(150000.0)))
	assert_eq(GameState.get_currency("cubes").compare(BigNum.from_float(1.0e20)), 0, "1e20 - 150000 leaves 1e20")


# --- (b) affordability versus what the player is told ----------------------------------------------

## can_afford() compares with a relative tolerance (BigNum.COMPARE_EPS = 4e-15 of the larger value).
## Above 2.5e14 that tolerance exceeds one whole unit, so a short wallet passes the gate and the
## debit floors at zero: up to ~4 units are given away per purchase, while the UI says "need N".
func test_defect_relative_tolerance_affords_a_whole_unit_short_above_2_5e14() -> void:
	var rows: Array[String] = []
	var first_gift := -1.0
	for b: float in [1.0e12, 1.0e14, 2.4e14, 2.6e14, 5.0e14, 9.99e14]:
		for short: float in [1.0, 2.0, 3.0]:
			_put("cubes", b)
			var price := b + short
			var ok := GameState.can_afford("cubes", BigNum.from_float(price))
			var need := Currencies.missing("cubes", price)
			if ok:
				assert_true(GameState.spend("cubes", BigNum.from_float(price)))
				rows.append("bal %s price +%d: AFFORDED, UI says need %s, wallet after %s" % [str(b), int(short), str(need), str(_bal())])
				if first_gift < 0.0:
					first_gift = b
			if b < 2.4e14:
				assert_false(ok, "exact below 2.4e14: %s +%d" % [str(b), int(short)])
	gut.p("O109 tolerance: " + "; ".join(rows))
	if _patched_wallet():
		assert_eq(first_gift, -1.0, "patched: never affordable while short")
	else:
		assert_eq(first_gift, 2.6e14, "base: first gift at 2.6e14 (+1 short)")
	# Minimal counterexample (base): 260e12 cubes, price 260e12 + 1.
	_put("cubes", 2.6e14)
	var afford := GameState.can_afford("cubes", BigNum.from_float(2.6e14 + 1.0))
	var missing := Currencies.missing("cubes", 2.6e14 + 1.0)
	assert_eq(missing, 1.0, "the UI asks for one more")
	assert_eq(afford, not _patched_wallet(), "base gate says affordable")


## A price shown in the compact (SHORT) number format is rounded to nearest, so it can read lower
## than it is; a balance shown compact can read higher. HubPanel.cost_text (Telescope, trash bin
## upgrade prompt) prints both in one line: "1.5K cubes (have 1.5K)" while the purchase is refused.
func test_defect_compact_price_and_balance_read_the_same_while_short() -> void:
	_put("cubes", 1499.0)
	var line := HubPanel.cost_text({"cubes": 1500.0})
	gut.p("O109 HubPanel.cost_text 1500 with 1499: " + line)
	assert_false(GameState.can_afford_all({"cubes": 1500.0}))
	_put("cubes", 5999.0)
	var tele := HubPanel.cost_text({"cubes": 6000, "parts": 0})
	gut.p("O109 HubPanel.cost_text 6000 with 5999: " + tele)
	_put("cubes", 1231000.0)
	var under := Currencies.cost_text({"cubes": 1234567.0})
	var have := Currencies.have_text(_bal())
	gut.p("O109 cost_text 1234567 = %s ; have 1231000 = %s ; amount_text = %s" % [under, have, Currencies.amount_text("cubes", 1234567.0)])
	if _patched_display():
		_put("cubes", 1499.0)
		assert_eq(HubPanel.cost_text({"cubes": 1500.0}), "1.5K cubes (have 1\u00a0499)")
		assert_eq(Currencies.cost_text({"cubes": 1234567.0}), "1.24M cubes", "price never under-read")
	else:
		assert_eq(line, "1.5K cubes (have 1.5K)")
		assert_eq(under, "1.23M cubes", "price 1 234 567 reads 1.23M (under-read)")
		assert_eq(have, "1.23M")


## Every price shown compact must read >= the real price, every balance shown compact <= the real
## balance... at least whenever the two are printed together. Sweep the boundaries.
func test_now_compact_have_never_exceeds_exact_have_digits_in_workbench() -> void:
	for b: float in BALANCES:
		var units := Currencies.have_units(b)
		var digits := Currencies.exact_text(b).replace("\u00a0", "")
		if units < 1.0e15:
			assert_eq(digits, str(int(units)), "exact_text %s" % str(b))
		assert_true(units <= b + 1.0e-6 * maxf(b, 1.0), "have_units never above balance %s" % str(b))


# --- save round trip ------------------------------------------------------------------------------

func _roundtrip(path: String, cubes: float) -> BigNum:
	_put("cubes", cubes)
	assert_true(SaveManager.write_dict(path, GameState.to_dict()))
	var back := SaveManager.read_dict(path)
	return BigNum.from_serialized((back.get("currencies", {}) as Dictionary).get("cubes"))


## JSON.stringify(d) without full_precision writes 15 significant digits. The BigNum mantissa
## needs up to 17. Whole units survive below 1e15 only while nothing sits in the 16th digit:
## a fractional balance of 1e13+ can come back a whole unit higher, and a whole balance of
## 1e15+ comes back a few units lower. compare() hides both (COMPARE_EPS).
func test_defect_save_writer_drops_the_16th_significant_digit() -> void:
	var path := "user://o109_roundtrip.save"
	var rows: Array[String] = []
	var unit_changes := 0
	for b: float in BALANCES + [12345678901234.96, 99999999999999.97, 1.0e15 + 2.0, 9007199254740993.0, 0.1 + 0.2, 1234567.000000001]:
		var before := BigNum.from_float(b)
		var c := _roundtrip(path, b)
		var u0 := Currencies.have_units(before.to_float())
		var u1 := Currencies.have_units(c.to_float())
		if c.mantissa != before.mantissa or c.exponent != before.exponent:
			rows.append("%s: %s -> %s (whole units %s -> %s)" % [String.num(b, 4), str(before.serialize()), str(c.serialize()), String.num(u0, 0), String.num(u1, 0)])
		if u0 != u1:
			unit_changes += 1
	gut.p("O109 save digit changes: " + "; ".join(rows))
	# Minimal counterexamples on base.
	var gain := Currencies.have_units(_roundtrip(path, 12345678901234.96).to_float()) - 12345678901234.0
	var loss := Currencies.have_units(_roundtrip(path, 1.0e15 + 2.0).to_float()) - (1.0e15 + 2.0)
	gut.p("O109 save: 12 345 678 901 234.96 gains %s whole unit(s); 1e15 + 2 changes by %s" % [str(gain), str(loss)])
	if _patched_save():
		assert_eq(rows.size(), 0, "patched: every mantissa bit kept")
		assert_eq(gain, 0.0)
		assert_eq(loss, 0.0)
	else:
		assert_eq(gain, 1.0, "base: a 0.96 fraction becomes a whole unit")
		assert_eq(loss, -2.0, "base: 1e15 + 2 loads as 1e15")
		assert_gt(unit_changes, 0)
	# Below 1e13 with whole balances nothing visible moves on either side.
	for b: float in [1.0e6, 1.0e9, 2147483647.0, 2147483649.0, 4294967296.0, 1.0e12]:
		assert_eq(Currencies.have_units(_roundtrip(path, b).to_float()), b, "whole %s survives" % str(b))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path + ".bak"))


# --- real data: every fixed price as the compact format shows it ------------------------------------

func _walk_costs(v: Variant, where: String, out: Array) -> void:
	if v is Dictionary:
		for k: Variant in v:
			var sub: Variant = v[k]
			if str(k) in ["cost", "price", "cost_override", "reserve"] and sub is Dictionary:
				var cubes: Variant = (sub as Dictionary).get("cubes")
				var parts: Variant = (sub as Dictionary).get("parts")
				for pair: Array in [["cubes", cubes], ["parts", parts]]:
					if pair[1] is float or pair[1] is int:
						out.append([where + "." + str(k), pair[0], float(pair[1])])
			_walk_costs(sub, where + "." + str(k), out)
	elif v is Array:
		for i: int in (v as Array).size():
			_walk_costs(v[i], "%s[%d]" % [where, i], out)


func _compact_value(txt: String) -> float:
	var num := txt.get_slice(" ", 0)
	var mult := 1.0
	for pair: Array in [["K", 1.0e3], ["M", 1.0e6], ["B", 1.0e9], ["T", 1.0e12]]:
		if num.ends_with(pair[0]):
			mult = pair[1]
			num = num.trim_suffix(pair[0])
	return num.to_float() * mult


func test_defect_compact_price_badges_under_read_real_data_prices() -> void:
	var prices: Array = []
	var dir := DirAccess.open("res://data")
	for f: String in dir.get_files():
		if f.ends_with(".json"):
			_walk_costs(Economy.read_json("res://data/" + f), f.get_basename(), prices)
	for id: String in Economy.upgrade_defs:
		for lv: int in range(0, Economy.upgrade_max(id) + 1):
			prices.append(["upgrades.%s lv%d" % [id, lv], "cubes", Economy.upgrade_cost(id, lv).to_float()])
	var under: Array[String] = []
	for row: Array in prices:
		var v := Currencies.price_units(float(row[2]))
		var txt := Currencies.cost_text({row[1]: v})
		if txt == "":
			continue
		if _compact_value(txt) < v - 1.0e-6:
			under.append("%s %s %s reads \"%s\"" % [row[0], row[1], String.num(v, 0), txt])
	gut.p("O109 compact under-reads (%d of %d prices): %s" % [under.size(), prices.size(), "; ".join(under.slice(0, 12))])
	if _patched_display():
		assert_eq(under.size(), 0)
	else:
		assert_gt(under.size(), 0, "base: some real prices read lower in the compact format")


# --- bulk buy at a large balance -------------------------------------------------------------------

func test_now_buy_max_at_large_balances_debits_exactly_the_quoted_bill() -> void:
	var tried := 0
	for id: String in Economy.upgrade_defs:
		if not Economy.is_unlocked(id) or Economy.is_maxed(id):
			continue
		for b: float in [1.0e9, 2147483649.0, 1.0e12 + 0.25, 9.0e13 + 0.5]:
			GameState.upgrades[id] = 0
			_put("cubes", b)
			var n := Economy.max_affordable(id)
			var bill := Economy.cost_for_n(id, n).to_float()
			var got := Economy.buy_upgrade(id, 0)
			assert_eq(got, n, "%s at %s" % [id, str(b)])
			assert_true(_same(_bal(), b - bill), "%s at %s: debit equals the quoted bill (%s)" % [id, str(b), String.num(_bal(), 4)])
			tried += 1
		GameState.upgrades[id] = 0
	gut.p("O109 bulk buys at large balances: %d" % tried)
	assert_gt(tried, 0)

extends GutTest
## O171 · Worst-case recoverable purchases immediately before each required drive.
##
## Required drives on base 6762a034: Mk V (Verdance, 1.2M cubes + 300 Parts) and Mk VI
## (bought anywhere after Tidewell 15%, 1.2M local money + 500 shared Parts). O028
## (opus/O028-6762a034) already measured recovery from an EMPTY wallet. This file targets the
## boundary O028 left as an unrun lead: a one-time purchase that keeps spending after it is
## bought. The only such purchase is the Bot Fabricator. Off Verdance it has no reserve,
## no drive reserve and no protect toggle, so a running line takes every shared Part
## that Lumi brings in and competes with the far-base wakes that O028 found to be the
## fastest way to Mk VI.
##
## Evidence kinds:
## - Production calls: BotFabricator.tick / _pay_robot / reserve_for / robot_cost, Hub.far_cost,
##   Homeward.drive_def, GameState.settle_order and the real wallet.
## - Fixture income (labelled): Lumi's real-game floor and the kit crew's salt per far-base
##   count, both measured by O028 on this SHA (opus/O028-6762a034, docs/opus/O028.md).

const STEP_S: float = 1.0
## O028 real-game Lumi floor on Tidewell at trade 1 (salt/min) and Parts/min.
const LUMI_SALT_T1: float = 44.6
const LUMI_PARTS: float = 4.55
## O028 fixture: kit crew salt/min at 0..5 woken far yards (4 interpolated geometrically).
const CREW_SALT: Array[float] = [53.0, 96.0, 241.0, 753.0, 2576.0, 8809.0]
## The Tidewell fleet cap measured by O023 (fleet cap grid on the real globe).
const TIDEWELL_CAP: int = 165
const KIT_FLEET: int = 5

var _flags: Dictionary
var _upgrades: Dictionary
var _profile: Dictionary
var _stats: Dictionary
var _cur: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_upgrades = GameState.upgrades.duplicate()
	_profile = CradleMode.profile.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = {}
	for id: String in ["cubes", "parts"]:
		_cur[id] = GameState.get_currency(id).to_float()


func after_each() -> void:
	GameState.flags = _flags
	GameState.upgrades = _upgrades
	CradleMode.profile = _profile
	GameState.stats = _stats
	for id: String in _cur:
		GameState.currencies[id] = BigNum.from_float(float(_cur[id]))


func _give(money: float, parts: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(money)
	GameState.currencies["parts"] = BigNum.from_float(parts)


func _money() -> float:
	return GameState.get_currency("cubes").to_float()


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


## A real BotFabricator node for `pid` with a counting spawn adapter (no globe).
func _line(pid: String, fleet: Array, cap: int) -> BotFabricator:
	var f := BotFabricator.new()
	add_child_autofree(f)
	f.planet_id = pid
	f.set_process(false)
	var st := BotFabricator.state(pid)
	st["built"] = true
	st["paused"] = false
	st["made"] = {}
	st["queue"] = []
	st["cur"] = ""
	st["t"] = 0.0
	st["mix"] = (BotFabricator.settings(pid).get("default_mix", {"scoopie": 3, "haulbug": 1}) as Dictionary).duplicate()
	f.cap = cap
	f.only_types = ["scoopie", "haulbug"]
	f.count_fn = func() -> int: return int(fleet[0])
	f.spawn_fn = func(_t: String, _tier: int) -> bool:
		fleet[0] = int(fleet[0]) + 1
		return true
	return f


func _trade(n: int) -> float:
	# Hub.trade_mult() = sell_growth^n / pace (automation/hub.gd:149), Tidewell uses the hub.json default.
	var c: Dictionary = Hub.far_cfg()
	return pow(float(c.get("sell_growth", 3.5)), float(n)) / maxf(0.05, float(c.get("pace", 1.0)))


func _crew_salt(n: int) -> float:
	return CREW_SALT[mini(n, CREW_SALT.size() - 1)]


## Runs one Tidewell stay from the given wallet until Mk VI is affordable or `max_min` passes.
## line: "none" (never built), "running" (the default after build off Verdance), "paused".
## wake: wake the next far yard at Hub.far_cost(n) whenever affordable (O028's fastest route).
## robot_pay: salt/min each line-made Scoopie adds at trade x1 (0 = conservative, no extra crew pay).
func _stay(line: String, money: float, parts: float, wake: bool, robot_pay: float, max_min: float) -> Dictionary:
	_give(money, parts)
	var fleet: Array = [KIT_FLEET]
	var fab: BotFabricator = null
	if line != "none":
		fab = _line("tidewell", fleet, TIDEWELL_CAP)
		if line == "paused":
			BotFabricator.state("tidewell")["paused"] = true
	var mk6: Dictionary = Homeward.drive_def(6).get("cost", {})
	var need_money := float(mk6.get("cubes", 0.0))
	var need_parts := float(mk6.get("parts", 0.0))
	var n := 0
	var t := 0.0
	var wakes: Array = []
	var line_parts := 0.0
	var line_money := 0.0
	var min_parts := parts
	var earned_parts := 0.0
	var scoopies_made := 0
	var last_made := 0
	while t < max_min * 60.0:
		if _money() >= need_money and _parts() >= need_parts:
			break
		var tr := _trade(n)
		var salt_min := LUMI_SALT_T1 * tr + _crew_salt(n) + robot_pay * tr * float(scoopies_made)
		var p0 := _parts()
		var m0 := _money()
		GameState.currencies["cubes"] = BigNum.from_float(m0 + salt_min * STEP_S / 60.0)
		GameState.currencies["parts"] = BigNum.from_float(p0 + LUMI_PARTS * STEP_S / 60.0)
		earned_parts += LUMI_PARTS * STEP_S / 60.0
		if wake and n < 5:
			var wc: Dictionary = Hub.far_cost(n)
			if Hub.can_pay(wc) and Hub.pay(wc):
				n += 1
				wakes.append(snappedf(t / 60.0, 0.1))
		if fab:
			var pb := _parts()
			var mb := _money()
			fab.tick(STEP_S)
			var dp := pb - _parts()
			if dp > 0.0:
				line_parts += dp
				line_money += mb - _money()
			var made: Dictionary = BotFabricator.state("tidewell").get("made", {})
			var total := 0
			for k: String in made:
				total += int(made[k])
			if total != last_made:
				scoopies_made = int(made.get("scoopie", 0))
				last_made = total
		min_parts = minf(min_parts, _parts())
		t += STEP_S
	var done := _money() >= need_money and _parts() >= need_parts
	return {"done": done, "min": snappedf(t / 60.0, 0.1), "wakes": wakes, "far": n,
		"line_parts": line_parts, "line_money": line_money, "fleet": int(fleet[0]),
		"parts": _parts(), "min_parts": min_parts, "earned_parts": earned_parts,
		"status": fab.status if fab else ""}


func test_a_only_the_fabricator_spends_after_purchase_and_it_has_no_reserve_off_verdance() -> void:
	# Mk V and Mk VI prices as the game reads them.
	var mk5: Dictionary = Homeward.drive_def(5).get("cost", {})
	var mk6: Dictionary = Homeward.drive_def(6).get("cost", {})
	assert_eq(float(mk5.get("parts", 0)), 300.0)
	assert_eq(float(mk6.get("parts", 0)), 500.0)
	# Off Verdance the line has no reserve at all: reserve_for is empty, so protect is a no-op
	# (and ui/fabricator_panel.gd builds no reserve row when reserve() is empty).
	for pid: String in ["ochre", "tidewell", "rime", "anvil"]:
		assert_true(BotFabricator.reserve_for(null, pid).is_empty(), pid + " has no Fabricator reserve")
		assert_false(BotFabricator.saving_for_drive(pid), pid + " never saves for a drive")
		var sc := BotFabricator.robot_cost("scoopie", pid)
		assert_eq(float(sc.parts), 11.0, pid + " Scoopie Parts on the line")
		assert_eq(float(BotFabricator.settings(pid).build_s), 30.0)
	# Verdance: the drive reserve exists, but only once the fuel piece is in and drive < 5.
	GameState.flags["rocket_piece_fuel"] = true
	CradleMode.profile["homeward"] = {"drive": 0}
	var keep := BotFabricator.reserve_for(null, "verdance")
	gut.p("[o171] verdance reserve with fuel piece: %s" % keep)
	assert_eq(float(keep.get("parts", 0)), 300.0)
	assert_eq(float(keep.get("cubes", 0)), 1200000.0)


func test_b_protected_toggle_is_a_no_op_on_tidewell() -> void:
	var fleet: Array = [KIT_FLEET]
	var fab := _line("tidewell", fleet, TIDEWELL_CAP)
	fab.set_protected_funds(true)
	var bill := fab._required("scoopie")
	assert_eq(float(bill.parts), 11.0, "protected Tidewell line still asks only the robot's price")
	# Exactly the Mk VI Parts in the wallet (the Tidewell kit gives 500, O028) and salt for robots.
	_give(5000.0, 500.0)
	for i: int in 600:  # 10 minutes, no income
		fab.tick(1.0)
	gut.p("[o171] 10 min, no income, protected=on: Parts 500 -> %.0f, salt 5000 -> %.0f, fleet %d, status '%s'" % [
		_parts(), _money(), int(fleet[0]), fab.status])
	assert_lt(_parts(), 500.0, "the line spent the drive's Parts")
	assert_eq(int(fleet[0]) - KIT_FLEET, 20, "one robot per 30 s")


func test_c_verdance_reserve_holds_mk5_parts_only_while_protected() -> void:
	GameState.flags["rocket_piece_fuel"] = true
	CradleMode.profile["homeward"] = {"drive": 0}
	for protect: bool in [true, false]:
		var fleet: Array = [10]
		var fab := _line("verdance", fleet, 98)
		fab.set_protected_funds(protect)
		_give(1200000.0 + 3000.0, 300.0 + 60.0)
		for i: int in 1200:
			fab.tick(1.0)
		gut.p("[o171] verdance protect=%s: 20 min no income, Parts 360 -> %.0f, cubes -> %.0f, made %d" % [
			protect, _parts(), _money(), int(fleet[0]) - 10])
		if protect:
			assert_true(_parts() >= 300.0 and _money() >= 1200000.0, "reserve keeps Mk V affordable")
		else:
			assert_lt(_parts(), 300.0, "unprotected line can spend the Mk V Parts")


func test_d_running_line_vs_paused_before_mk6() -> void:
	# Worst recoverable state just before Mk VI, measured on the production line:
	# after the arrival kit (5,000 salt, 500 Parts) the player builds the Fabricator
	# (Tidewell price 8,000 salt + 300 Parts). Start from the post-build wallet with the
	# kit Parts left over: 0 salt, 200 Parts.
	var cost := BotFabricator.cost("tidewell")
	assert_eq(float(cost.parts), 300.0)
	var rows: Array = []
	for robot_pay: float in [0.0, 17.7]:  # 17.7 = 53 salt/min / 3 kit Scoopies (O028)
		for line: String in ["none", "paused", "running"]:
			var r := _stay(line, 0.0, 200.0, true, robot_pay, 24.0 * 60.0)
			rows.append([robot_pay, line, r])
			gut.p("[o171] mk6 robot_pay=%.1f line=%s done=%s at %.1f min, wakes %s, far %d, line spent %.0f Parts + %.0f salt, fleet %d, min Parts %.1f, status '%s'" % [
				robot_pay, line, r.done, r.min, r.wakes, r.far, r.line_parts, r.line_money, r.fleet, r.min_parts, r.status])
	for row: Array in rows:
		var r: Dictionary = row[2]
		assert_true(r.done or row[1] == "running", "paused or absent line reaches Mk VI within 24 h")
	# The running line delays Mk VI against the paused line in both income bounds.
	for i: int in [0, 3]:
		var paused: Dictionary = rows[i + 1][2]
		var running: Dictionary = rows[i + 2][2]
		assert_gt(float(running.min), float(paused.min), "the running line is slower")
		assert_true(float(running.line_parts) > 500.0, "the line took more Parts than Mk VI costs")


func test_e_pausing_recovers_within_parts_floor() -> void:
	# Recovery check: from a drained running line, pausing restores Lumi's Parts rate at once.
	var r := _stay("running", 0.0, 200.0, true, 0.0, 120.0)
	var fleet: Array = [r.fleet]
	BotFabricator.state("tidewell")["paused"] = true
	var p0 := _parts()
	var fab := _line("tidewell", fleet, TIDEWELL_CAP)
	BotFabricator.state("tidewell")["paused"] = true
	for i: int in 600:
		GameState.currencies["parts"] = BigNum.from_float(_parts() + LUMI_PARTS / 60.0)
		fab.tick(1.0)
	assert_almost_eq(_parts() - p0, LUMI_PARTS * 10.0, 0.01, "paused line takes nothing")
	assert_eq(fab.status, "Paused.")


func test_f_proposed_drive_hold_keeps_mk6_parts_once_money_is_in() -> void:
	# The O171.md diff adds BotFabricator.drive_hold. On base 6762a034 it is absent, so this
	# records the base behaviour (the line spends the drive's Parts) and checks the fix when present.
	CradleMode.profile["homeward"] = {"drive": 5}
	assert_eq(int(Homeward.next_drive().get("tier", 0)), 6)
	var fleet: Array = [KIT_FLEET]
	var fab := _line("tidewell", fleet, TIDEWELL_CAP)
	_give(1250000.0, 600.0)
	for i: int in 600:
		fab.tick(1.0)
	gut.p("[o171] drive money in hand, 10 min, Parts 600 -> %.0f, salt -> %.0f, made %d, has drive_hold=%s" % [
		_parts(), _money(), int(fleet[0]) - KIT_FLEET, fab.has_method("drive_hold")])
	if fab.has_method("drive_hold"):
		assert_true(_parts() >= 500.0 and _money() >= 1200000.0, "the hold keeps Mk VI affordable")
		# Below the drive's money the line runs as before (it is the salt engine, see O171.md).
		_give(100000.0, 600.0)
		var before := int(fleet[0])
		for i: int in 120:
			fab.tick(1.0)
		assert_gt(int(fleet[0]), before, "line still builds while the drive money is short")
	else:
		assert_lt(_parts(), 500.0, "base: the line takes Mk VI's Parts even with the money in hand")

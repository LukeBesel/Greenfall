extends GutTest
## F019: the real Bot Fabricator pay rule under protected funds, the drive reserve and an
## unprotected line, and the actions that clear each block. Wallet values are fixtures; every
## recovery is a switch the player has or income, never a grant.

const Fab := preload("res://robots/fabricator/bot_fabricator.gd")
const Rules := preload("res://systems/fable/f019/lock_rules.gd")
const HW := preload("res://systems/homeward.gd")

var _snap: Dictionary
var fab: Node


func before_each() -> void:
	_snap = GameState.to_dict()
	GameState.flags.erase("fabricator")
	GameState.flags.erase("rocket_piece_fuel")
	GameState.flags.erase("rocket_piece_plates")
	fab = Fab.new()
	fab.planet_id = "verdance"
	Fab.state("verdance")["built"] = true
	fab.set_protected_funds(true)


func after_each() -> void:
	fab.free()
	GameState.from_dict(_snap)


func _wallet(cubes: float, parts: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(cubes)
	GameState.currencies["parts"] = BigNum.from_float(parts)


func _have(id: String) -> float:
	return GameState.get_currency(id).to_float()


func test_reserve_starves_the_line_and_unprotect_clears_it() -> void:
	var keep: Dictionary = fab.reserve()
	var price: Dictionary = Fab.robot_cost("scoopie", "verdance")
	_wallet(float(keep.cubes) + float(price.cubes) - 1.0, float(keep.parts) + float(price.parts))
	var d: Dictionary = Rules.diagnose(fab, "scoopie")
	assert_true(d.blocked)
	assert_eq(d.why, "reserve")
	assert_almost_eq(float(d.short.cubes), 1.0, 0.001, "one cube short of price plus reserve")
	assert_false(fab._pay_robot("scoopie"), "the real rule refuses")
	assert_has(d.actions, Rules.A_UNPROTECT)
	fab.set_protected_funds(false)
	assert_false(Rules.diagnose(fab, "scoopie").blocked)
	var before: float = _have("cubes")
	assert_true(fab._pay_robot("scoopie"), "and pays once protection is off")
	assert_almost_eq(before - _have("cubes"), float(price.cubes), 0.001, "exactly the robot's price leaves the wallet")


func test_earning_one_more_cube_also_clears_it() -> void:
	var keep: Dictionary = fab.reserve()
	var price: Dictionary = Fab.robot_cost("scoopie", "verdance")
	_wallet(float(keep.cubes) + float(price.cubes) - 1.0, float(keep.parts) + float(price.parts))
	assert_false(fab._pay_robot("scoopie"))
	_wallet(float(keep.cubes) + float(price.cubes), float(keep.parts) + float(price.parts))
	assert_true(fab._pay_robot("scoopie"), "protection stays on; the surplus pays")
	assert_almost_eq(_have("cubes"), float(keep.cubes), 0.001, "the reserve itself is untouched")


func test_thrusters_raise_the_reserve_to_the_drive_price() -> void:
	var before: Dictionary = fab.reserve()
	GameState.flags["rocket_piece_fuel"] = true
	if HW.drive() >= 5:
		pending("this profile already owns the Mk V drive")
		return
	var after: Dictionary = fab.reserve()
	var drive: Dictionary = HW.drive_def(5).cost
	assert_eq(float(after.cubes), float(drive.cubes), "reserve is now the drive's cubes")
	assert_gt(float(after.cubes), float(before.cubes) * 50.0, "a jump of well over fifty times")
	# A wallet that ran the line a second ago no longer does.
	_wallet(float(before.cubes) * 10.0, 5000.0)
	GameState.flags.erase("rocket_piece_fuel")
	assert_false(Rules.diagnose(fab, "scoopie").blocked, "ran before the thrusters")
	GameState.flags["rocket_piece_fuel"] = true
	var d: Dictionary = Rules.diagnose(fab, "scoopie")
	assert_true(d.blocked)
	assert_eq(d.why, "drive reserve")
	assert_false(fab._pay_robot("scoopie"))
	assert_has(d.actions, Rules.A_UNPROTECT)
	assert_has(d.actions, Rules.A_BUY_DRIVE)


func test_unprotected_line_spends_the_drive_money_and_protection_stops_it() -> void:
	GameState.flags["rocket_piece_fuel"] = true
	var drive: Dictionary = HW.drive_def(5).cost
	_wallet(float(drive.cubes), float(drive.parts))
	assert_true(GameState.can_afford_all(drive), "the drive is affordable")
	fab.set_protected_funds(false)
	var warn: Dictionary = Rules.bill_after_robot(fab, "scoopie", drive)
	assert_false(warn.affordable_after, "the helper sees it coming")
	assert_has(warn.actions, Rules.A_PROTECT)
	assert_true(fab._pay_robot("scoopie"), "an unprotected line pays for a robot anyway")
	assert_false(GameState.can_afford_all(drive), "and the drive is out of reach again")
	fab.set_protected_funds(true)
	assert_false(fab._pay_robot("scoopie"), "protection stops the next one")
	var price: Dictionary = Fab.robot_cost("scoopie", "verdance")
	assert_almost_eq(float(drive.cubes) - _have("cubes"), float(price.cubes), 0.001, "the gap is one robot, no more")


func test_short_of_the_price_itself_only_income_helps() -> void:
	_wallet(10.0, 0.0)
	var d: Dictionary = Rules.diagnose(fab, "scoopie")
	assert_eq(d.why, "price")
	assert_eq(d.actions, [Rules.A_EARN])
	fab.set_protected_funds(false)
	assert_false(fab._pay_robot("scoopie"), "no switch pays for a robot he cannot afford")


func test_diagnose_changes_nothing() -> void:
	_wallet(5000.0, 500.0)
	var before: String = JSON.stringify(GameState.flags) + str(_have("cubes")) + str(_have("parts"))
	Rules.diagnose(fab, "scoopie")
	Rules.bill_after_robot(fab, "haulbug", HW.drive_def(5).cost)
	assert_eq(JSON.stringify(GameState.flags) + str(_have("cubes")) + str(_have("parts")), before)

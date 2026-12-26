extends GutTest
## The observer sees wallet movements, never quoted costs or rejected orders.

const Meter := preload("res://tools/parts_log.gd")


class Recorder extends "res://tools/parts_log.gd":
	var rows: Array[Dictionary] = []

	func _report(row: Dictionary) -> void:
		rows.append(row)


var _wallet: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _orbit: Dictionary
var _log: Recorder


func before_each() -> void:
	_wallet = GameState.currencies
	_flags = GameState.flags
	_stats = GameState.stats
	_orbit = GameState.orbit
	GameState.currencies = {"cubes": BigNum.from_float(20.0), "parts": BigNum.from_float(10.0)}
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {}
	_log = Recorder.new()
	add_child_autofree(_log)


func after_each() -> void:
	GameState.currencies = _wallet
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.orbit = _orbit


func _advance(seconds: float) -> void:
	for i: int in roundi(GameState.SIM_HZ * seconds):
		_log._tick(1.0 / GameState.SIM_HZ)


func _reconcile(row: Dictionary) -> void:
	var paid := 0.0
	var spent := 0.0
	for amount: float in row["in"].values():
		paid += amount
	for amount: float in row["out"].values():
		spent += amount
	assert_eq(paid, row["earned"])
	assert_eq(spent, row["spent"])
	assert_eq(paid - spent, float(row["balance"]) - float(row["open"]))
	assert_eq(row["balance"], roundf(GameState.get_currency("parts").to_float()))


func test_whole_wallet_orders_failed_purchase_and_refund_in_one_minute() -> void:
	var clear := HexSalvage.pay()
	assert_gt(clear, 0)
	GameState.add_currency("parts", BigNum.from_float(0.25))
	GameState.add_currency("parts", BigNum.from_float(0.75))
	assert_false(GameState.spend_all({"parts": 99999}))
	assert_true(GameState.spend_all({"parts": 2}))
	var price := {"cubes": 5, "parts": 3}
	assert_true(GameState.settle_order(price))
	assert_true(GameState.settle_order(price, true))
	_advance(59.9)
	assert_eq(_log.rows.size(), 0)
	_advance(0.1)
	assert_eq(_log.rows.size(), 1)
	var row := _log.rows[0]
	_reconcile(row)
	assert_eq(row["open"], 10.0)
	assert_eq(row["earned"], float(clear + 4))
	assert_eq(row["spent"], 5.0)
	if not get_stack().is_empty():
		assert_eq(row["in"].get("first_clear", 0.0), float(clear))
	_advance(60.0)
	assert_eq(_log.rows.size(), 2)
	_reconcile(_log.rows[1])
	assert_eq(_log.rows[1]["open"], row["balance"])
	assert_eq(_log.rows[1]["earned"], 0.0)
	assert_eq(_log.rows[1]["spent"], 0.0)


func test_time_at_full_store_and_load_and_new_game_boundaries() -> void:
	_advance(30.0)
	GameState.add_currency("parts", BigNum.from_float(1000000.0))
	assert_lt(RobotParts.scoop_share(), 1.0)
	_advance(30.0)
	assert_eq(_log.rows[0]["minutes_above"], 0.5)
	_advance(60.0)
	assert_eq(_log.rows[1]["minutes_above"], 1.5)
	_advance(15.0)
	GameState.currencies["parts"] = BigNum.from_float(30.0)
	_log._restart()  # game_loaded: do not count the previous slot's money
	_advance(60.0)
	var loaded := _log.rows[2]
	_reconcile(loaded)
	assert_eq(loaded["minute"], 1)
	assert_eq(loaded["open"], 30.0)
	assert_eq(loaded["minutes_above"], 0.0)
	GameState.currencies = {"parts": BigNum.zero()}
	GameState.add_currency("parts", BigNum.from_float(5.0))
	_advance(60.0)
	_reconcile(_log.rows[3])
	assert_eq(_log.rows[3]["minute"], 1)
	assert_eq(_log.rows[3]["earned"], 5.0)


func test_receipt_helpers_keep_the_callers_reason() -> void:
	var receipt := {"source": "res://systems/settlement.gd", "function": "pay_parts_once"}
	var salvage := {"source": "res://systems/robot_parts.gd", "function": "salvage"}
	var pay := {"source": "res://automation/hub.gd", "function": "pay"}
	assert_eq(Meter._reason([receipt, {"source": "res://robots/sphere/sphere_crew.gd", "function": "_work"}]), "finder")
	assert_eq(Meter._reason([salvage, {"source": "res://player/patch.gd", "function": "_pay_scoop_part"}]), "scoop_find")
	assert_eq(Meter._reason([pay, {"source": "res://automation/trash_bin.gd", "function": "upgrade"}]), "automation/trash_bin.upgrade")
	assert_eq(Meter._reason([]), "unattributed")

extends Node
## --parts-log only. Observe *booked* Parts, including fractional carry becoming
## whole, failed purchases paying nothing and orders reversing in the same tick.
## No extra data on the wallet, save, or any of the payment hot paths.

var _per_minute := roundi(60.0 * GameState.SIM_HZ)
var _wallet: Dictionary
var _planet: String
var _minute := 0
var _ticks := 0
var _above := 0
var _open := 0.0
var _last := 0.0
var _in: Dictionary = {}
var _out: Dictionary = {}


func _ready() -> void:
	_restart()
	EventBus.game_loaded.connect(_restart)
	EventBus.currency_changed.connect(_changed)
	EventBus.sim_tick.connect(_tick)


func _balance() -> float:
	var amount: BigNum = GameState.currencies.get(Currencies.PARTS)
	return roundf(amount.to_float()) if amount != null else 0.0


func _restart() -> void:
	_wallet = GameState.currencies
	_planet = PlanetCfg.current
	_minute = 0
	_ticks = 0
	_above = 0
	_open = _balance()
	_last = _open
	_in = {}
	_out = {}


func _check_world() -> void:
	# new_game replaces the dictionary even on a fresh start on the same planet.
	if _planet != PlanetCfg.current or not is_same(_wallet, GameState.currencies):
		_restart()


func _changed(currency: String, _amount: BigNum) -> void:
	if currency != Currencies.PARTS:
		return
	# A first receipt can precede even the first tick of new_game. It starts
	# empty. A load rebases to its restored balance on game_loaded instead.
	if not is_same(_wallet, GameState.currencies):
		_restart()
		_open = 0.0
		_last = 0.0
	else:
		_check_world()
	var now := _balance()
	if now != _last:
		_book(now, _reason(get_stack()))


func _book(now: float, reason: String) -> void:
	var bucket := _in if now > _last else _out
	bucket[reason] = float(bucket.get(reason, 0.0)) + absf(now - _last)
	_last = now


static func _total(bucket: Dictionary) -> float:
	var sum := 0.0
	for value: float in bucket.values():
		sum += value
	return sum


func _tick(_dt: float) -> void:
	_check_world()
	# Keep direct wallet writes visible and separate from receipts.
	var now := _balance()
	if now != _last:
		_book(now, "direct_write")
	_ticks += 1
	if RobotParts.scoop_share() < 1.0:
		_above += 1
	if _ticks < _per_minute:
		return
	_ticks = 0
	_minute += 1
	_report({"planet": _planet, "slot": SaveManager.slot, "minute": _minute,
			"open": _open, "in": _in, "out": _out, "earned": _total(_in),
			"spent": _total(_out), "balance": _last, "minutes_above": float(_above) / _per_minute})
	_open = _last
	_in = {}
	_out = {}


func _report(row: Dictionary) -> void:
	print("[parts-log] ", JSON.stringify(row))


## currency_changed is synchronous. Walk out through common payment helpers
## to the gameplay caller. Use method names, never changing source line numbers.
## A new payer gets its own file.method label without needing a logging hook.
static func _reason(frames: Array) -> String:
	for frame: Dictionary in frames:
		var path := str(frame.get("source", "")).trim_prefix("res://")
		var fn := str(frame.get("function", ""))
		if path in ["", "tools/parts_log.gd", "autoload/GameState.gd"]:
			continue
		var key := path.get_basename() + "." + fn
		match key:
			"automation/hub.pay", "systems/settlement.pay_parts_once", "systems/robot_parts.salvage":
				continue
			"scenes/slice.salvage_materials": return "scoop_material"
			"player/patch._pay_scoop_part": return "scoop_find"
			"robots/sphere/sphere_crew._work": return "finder"
			"automation/recycler.recycle": return "recycler"
			"systems/hex_salvage.pay": return "first_clear"
			"story/goals.complete": return "goals"
			"planet/sites/hub_plan.grant", "planet/sites/hub_purpose.wake": return "wakes"
			"systems/contracts.claim", "systems/contracts._grant_step": return "requests"
		return key
	return "unattributed"

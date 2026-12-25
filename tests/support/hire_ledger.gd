extends RefCounted
## A reference ledger for automatic hires on one planet's Bot Fabricator. For tests only: the game
## never loads it. Used by test_fable_001, test_robots_every_planet and tools/fable/f001/interleave.gd.
##
## It listens to what the real line reports (EventBus.fabricator_order_paid,
## EventBus.fabricator_order_refunded, BotFabricator.robot_made) and is told
## about everything else that moves the wallet (income, manual purchases).
## check() then compares the real wallet and the saved order with what those
## events add up to. It holds no game state of its own and changes none.
##
## The rules it checks:
##   R1  every paid order ends as exactly one robot or exactly one refund,
##       or is the one order still on the table
##   R2  the wallet equals start + income - manual spending - paid + refunded,
##       so no payment was taken in part, twice, or hidden by the zero floor
##   R3  the saved receipt (state.paid) is the price of the order on the table
##   R4  with protected funds on, the wallet still holds the whole reserve
##       right after each automatic payment
##   R5  an automatic delivery never takes the fleet past the cap
##   R6  no balance goes below zero
##   R7  the fleet grew by the robots hired by hand plus the robots delivered,
##       so no robot came for free and none was paid for and lost
##
## Use: var ledger := HireLedger.new(); ledger.watch(fab); ... ledger.check()

const IDS: Array[String] = ["cubes", "parts"]
const EPS := 1e-6

var fab: BotFabricator
var expected: Dictionary = {}
var paid_orders: int = 0
var refunds: int = 0
var robots: int = 0
var open_price: Dictionary = {}
var open_type: String = ""
var made_at_start: int = 0
var fleet_at_start: int = -1
var hires: int = 0
var faults: Array[String] = []
## Returns the fleet's size. Set by the caller when the fab's own count_fn is not enough.
var fleet_fn: Callable


func watch(target: BotFabricator) -> void:
	unwatch()
	fab = target
	if expected.is_empty():
		for id: String in IDS:
			expected[id] = GameState.get_currency(id).to_float()
		made_at_start = fab.built_count()
		fleet_at_start = _fleet()
		var st := BotFabricator.state(fab.planet_id)
		open_type = str(st.get("cur", ""))
		if open_type != "":
			# An order paid before the ledger opened is still owed one robot or one refund.
			paid_orders = 1
			open_price = (st.get("paid", {}) as Dictionary).duplicate()
	EventBus.currency_changed.connect(_on_money)
	EventBus.fabricator_order_paid.connect(_on_paid)
	EventBus.fabricator_order_refunded.connect(_on_refunded)
	fab.robot_made.connect(_on_made)


func unwatch() -> void:
	if EventBus.currency_changed.is_connected(_on_money):
		EventBus.currency_changed.disconnect(_on_money)
	if EventBus.fabricator_order_paid.is_connected(_on_paid):
		EventBus.fabricator_order_paid.disconnect(_on_paid)
	if EventBus.fabricator_order_refunded.is_connected(_on_refunded):
		EventBus.fabricator_order_refunded.disconnect(_on_refunded)
	if is_instance_valid(fab) and fab.robot_made.is_connected(_on_made):
		fab.robot_made.disconnect(_on_made)


## Money that reached the wallet from anything but the Fabricator.
func income(amounts: Dictionary) -> void:
	for id: String in amounts:
		expected[id] = float(expected.get(id, 0.0)) + float(amounts[id])


## A robot the player hired by hand joined the fleet. Its price goes through manual().
func hire() -> void:
	hires += 1


## Money the player spent by hand (a Bay hire, an upgrade).
func manual(amounts: Dictionary) -> void:
	for id: String in amounts:
		expected[id] = float(expected.get(id, 0.0)) - float(amounts[id])


func _fleet() -> int:
	return int(fleet_fn.call()) if fleet_fn.is_valid() else fab.fleet_size()


## The balance signal comes first, the order's own signal after it. Read the
## saved order when the balance moves, so the books are right at that moment
## too and the order's signal only confirms them.
func _on_money(_id: String, _amount: BigNum) -> void:
	if not BotFabricator.local_orders(fab.planet_id):
		return
	var st := BotFabricator.state(fab.planet_id)
	var cur := str(st.get("cur", ""))
	if cur != "" and open_type == "" and st.has("paid"):
		_early["paid"] = true
		_book_paid(cur, st.paid)
	elif cur == "" and open_type != "":
		if fab.built_count() - made_at_start > robots:
			_early["made"] = true
			_book_made(open_type)
		else:
			_early["refunded"] = true
			_book_refunded(open_type, open_price.duplicate())


var _early: Dictionary = {}


func _book_paid(type_id: String, price: Dictionary) -> void:
	if open_type != "":
		faults.append("R1 a second order (%s) was paid while %s was still on the table" % [type_id, open_type])
	paid_orders += 1
	open_type = type_id
	open_price = price.duplicate()
	manual(price)
	for id: String in IDS:
		var have := GameState.get_currency(id).to_float()
		if absf(have - float(expected[id])) > EPS:
			faults.append("R2 after paying for %s the wallet holds %s %s, the ledger %s" % [type_id, have, id, expected[id]])
	if fab.protected_funds():
		var keep := fab.reserve()
		for id: String in keep:
			var have := GameState.get_currency(id).to_float()
			if have + EPS < float(keep[id]):
				faults.append("R4 paying for %s left %s %s, under the reserve of %s" % [type_id, have, id, keep[id]])


func _on_paid(type_id: String, price: Dictionary) -> void:
	if not _early.erase("paid"):
		_book_paid(type_id, price)
	elif open_type != type_id:
		faults.append("R1 the paid signal names %s, the saved order is '%s'" % [type_id, open_type])


func _on_refunded(type_id: String, price: Dictionary) -> void:
	if not _early.erase("refunded"):
		_book_refunded(type_id, price)


func _book_refunded(type_id: String, price: Dictionary) -> void:
	if open_type != type_id:
		faults.append("R1 refund for %s, but the order on the table was '%s'" % [type_id, open_type])
	for id: String in IDS:
		if absf(float(price.get(id, 0.0)) - float(open_price.get(id, 0.0))) > EPS:
			faults.append("R1 refund of %s %s for an order that paid %s" % [price.get(id, 0.0), id, open_price.get(id, 0.0)])
	refunds += 1
	open_type = ""
	open_price = {}
	income(price)


func _on_made(type_id: String) -> void:
	if not _early.erase("made"):
		_book_made(type_id)


func _book_made(type_id: String) -> void:
	if open_type != type_id:
		faults.append("R1 a %s was delivered, but the order on the table was '%s'" % [type_id, open_type])
	robots += 1
	open_type = ""
	open_price = {}
	if BotFabricator.local_orders(fab.planet_id) and fab.cap > 0 and _fleet() > fab.cap:
		faults.append("R5 a delivery took the fleet to %d, past the cap of %d" % [_fleet(), fab.cap])


## Everything wrong right now, as sentences. Empty means the books balance.
func check() -> Array[String]:
	var out: Array[String] = faults.duplicate()
	var st := BotFabricator.state(fab.planet_id)
	var cur := str(st.get("cur", ""))
	var open := 1 if cur != "" else 0
	if paid_orders != robots + refunds + open:
		out.append("R1 %d paid orders became %d robots, %d refunds and %d on the table" % [paid_orders, robots, refunds, open])
	if fab.built_count() - made_at_start != robots:
		out.append("R1 the save counts %d built robots, %d were delivered" % [fab.built_count() - made_at_start, robots])
	if cur != open_type:
		out.append("R3 the save holds order '%s', the ledger '%s'" % [cur, open_type])
	if BotFabricator.local_orders(fab.planet_id):
		if cur != "":
			var receipt: Dictionary = st.get("paid", {})
			for id: String in IDS:
				if absf(float(receipt.get(id, 0.0)) - float(open_price.get(id, 0.0))) > EPS:
					out.append("R3 the receipt says %s %s, the payment was %s" % [receipt.get(id, 0.0), id, open_price.get(id, 0.0)])
		elif st.has("paid"):
			out.append("R3 a receipt is left over with no order on the table")
	if fleet_at_start >= 0 and _fleet() != fleet_at_start + hires + robots:
		out.append("R7 the fleet is %d: %d at the start, %d hired by hand, %d delivered" % [_fleet(), fleet_at_start, hires, robots])
	for id: String in IDS:
		var have := GameState.get_currency(id).to_float()
		if have < -EPS:
			out.append("R6 %s is %s" % [id, have])
		if absf(have - float(expected[id])) > EPS:
			out.append("R2 the wallet holds %s %s, the ledger %s" % [have, id, expected[id]])
	return out

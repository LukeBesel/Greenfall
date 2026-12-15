extends "res://tools/fable/f071/mode_replay.gd"
## F075: the Bot Fabricator's line and a working, earning crew in one world.
##
## The F071 replay supplies the real SphereCrew on seeded junk, selling bales into the
## real wallet. This adds the real BotFabricator on Verdance rules (receipts, refunds,
## the reserve), wired as BotFabricator._wire does on the globe, and F001's HireLedger
## as the referee. Each frame runs the crew and the line in a chosen order, tells the
## ledger what the crew earned, and then checks what only the pair can get wrong:
##
##   W1  the line holds no paid order while the fleet is full (the money would be
##       parked for nothing while the crew's own hires wait);
##   W2  the line is not idle while it has room, work, and the wallet covers what the
##       current reserve setting asks for (one step of grace: the step that delivers a
##       robot starts the next order on the following step);
##   W3  a payment never happens while the wallet is short of that requirement;
##   W4  the crew keeps earning whatever the line is waiting for.

const HireLedger := preload("res://systems/fable/f001/hire_ledger.gd")
const PID := "verdance"
const TYPES: Array[String] = ["scoopie", "haulbug"]

var fab: BotFabricator
var ledger: HireLedger
var line_first := false
var faults: Array[String] = []
var seconds_by_status: Dictionary = {}
var earned_by_status: Dictionary = {}
var payments: Array[Dictionary] = []
var _last_income := 0.0
var _idle_steps := 0


func attach(cap: int, protected: bool, p_line_first: bool) -> void:
	line_first = p_line_first
	GameState.flags.erase("fabricator")
	fab = BotFabricator.new()
	host.add_child(fab)
	fab.set_process(false)
	fab.planet_id = PID
	fab.cap = cap
	fab.only_types = TYPES
	var sites: Array = [{"cell": HOME}]
	fab.count_fn = func() -> int: return crew.robots().size()
	fab.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, sites, t, tier)
	fab.work_fn = func(t: String) -> bool: return crew.can_employ(sites, t)
	fab._survey_crew = crew
	var st := BotFabricator.state(PID)
	st["built"] = true
	st["paused"] = false
	fab.set_protected_funds(protected)
	ledger = HireLedger.new()
	ledger.watch(fab)
	EventBus.fabricator_order_paid.connect(_on_paid)


func close() -> void:
	EventBus.fabricator_order_paid.disconnect(_on_paid)
	ledger.unwatch()
	fab.free()
	super.close()


func wallet(id: String = "cubes") -> float:
	return GameState.get_currency(id).to_float()


func _on_paid(type_id: String, price: Dictionary) -> void:
	# The wallet now holds what was there minus the price. W3: before paying it must
	# have covered the price plus, when protected, the whole reserve.
	var keep: Dictionary = fab.reserve() if fab.protected_funds() else {}
	for id: String in price:
		if wallet(id) + 1e-6 < float(keep.get(id, 0.0)):
			faults.append("W3 %.1f s: paid for a %s leaving %.2f %s, under the %s kept back" % [t, type_id, wallet(id), id, keep.get(id, 0.0)])
	payments.append({"t": t, "type": type_id, "left": wallet(), "protected": fab.protected_funds()})


func frame() -> void:
	if line_first:
		_line()
		_crew()
	else:
		_crew()
		_line()
	var s := fab.status if fab.status != "" else "(none)"
	seconds_by_status[s] = float(seconds_by_status.get(s, 0.0)) + FRAME
	earned_by_status[s] = float(earned_by_status.get(s, 0.0)) + _last_income


func _crew() -> void:
	var before := wallet()
	super.frame()
	_last_income = wallet() - before
	if _last_income != 0.0:
		ledger.income({"cubes": _last_income})


func _line() -> void:
	fab.tick(FRAME)
	var st := BotFabricator.state(PID)
	var cur := str(st.get("cur", ""))
	var full := fab.fleet_size() >= fab.cap
	if cur != "" and full:
		faults.append("W1 %.1f s: a paid %s sits on the table with the fleet full (%d of %d)" % [t, cur, fab.fleet_size(), fab.cap])
	var idle := false
	if cur == "" and not full and not fab.paused() and fab.status != "Waiting for work.":
		var next := fab._order(st, TYPES)
		idle = next != "" and GameState.can_afford_all(fab._required(next))
		if idle and _idle_steps >= 1:
			faults.append("W2 %.1f s: room, work and money for a %s, but the line says '%s'" % [t, next, fab.status])
	_idle_steps = _idle_steps + 1 if idle else 0


# --- What the player does between frames ------------------------------------------------------

## A purchase (or a reward) that leaves the wallet `margin` cubes short of what the line
## needs for its next robot, so the crew's next sale decides.
func leave_short(margin: float) -> void:
	var st := BotFabricator.state(PID)
	var next := fab._order(st, TYPES)
	if next == "":
		next = "scoopie"
	var need := fab._required(next)
	for id: String in need:
		var target := float(need[id]) - (margin if id == "cubes" else 0.0)
		var diff := target - wallet(id)
		if diff > 0.0:
			GameState.add_currency(id, BigNum.from_float(diff))
			ledger.income({id: diff})
		elif diff < 0.0:
			GameState.spend(id, BigNum.from_float(-diff))
			ledger.manual({id: -diff})


func set_protected(on: bool) -> void:
	fab.set_protected_funds(on)


## A robot bought by hand at the Bay: price, worker, then the Bay's own settle call
## (SphereFleet._roll_out).
func hire_by_hand(type_id: String) -> bool:
	if fab.fleet_size() >= fab.cap:
		return false
	var price := {"cubes": float(Economy.robots[type_id].get("cost", 100)), "parts": float(Economy.robots[type_id].get("parts", 30))}
	if not GameState.can_afford_all(price):
		return false
	GameState.spend_all(price)
	ledger.manual(price)
	crew.spawn(type_id, 0, crew.depot_of(crew.hub_cell), HOME)
	ledger.hire()
	fab.refund_full_order()
	return true


func pause(on: bool) -> void:
	fab.set_paused(on)


## Continue: the line's saved state goes through a file and comes back.
func resave() -> void:
	GameState.flags["fabricator"] = JSON.parse_string(JSON.stringify(GameState.flags["fabricator"]))


func all_faults() -> Array[String]:
	var out: Array[String] = faults.duplicate()
	out.append_array(ledger.check())
	return out

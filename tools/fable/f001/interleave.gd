extends RefCounted
## F001. Drives the real BotFabricator (Verdance rules) through every order of
## ticks, manual hires, income, starting, pausing, Build next requests, the
## reserve switch and Continue, and audits each step with the hire ledger.
##
## The fleet is a counter: the line only ever asks "how many robots" and
## "deliver one". Manual hires copy what SphereFleet.build does to the line:
## pay, add the robot, then call refund_full_order(). Continue is the save's
## JSON round trip of GameState.flags.fabricator into a new BotFabricator node.
##
## Two searches:
##   sweep(depth)         every sequence of OPS of that length, from every START
##   sweep_hooks(depth)   the same, with one more action fired from inside each
##                        signal the line emits while it works (re-entrancy)
## Both return {runs, steps, faults: [{start, ops, at, hook, why}]}, shortest first.

const HireLedger := preload("res://systems/fable/f001/hire_ledger.gd")

const PLANET := "verdance"
const CAP := 3
const OPS: Array[String] = ["tick_s", "tick_b", "manual", "income", "start", "pause", "request", "protect", "continue"]
const STARTS: Array[String] = ["new_table", "last_slot", "mid_build", "request_exact", "legacy_order", "full_paused"]
## Actions a signal listener could take while the line is in the middle of a tick.
const HOOK_ACTS: Array[String] = ["income", "pause", "start", "refund", "manual", "save"]
const MANUAL := {"cubes": 100.0, "parts": 10.0}

var host: Node
var fab: BotFabricator
var ledger: HireLedger
var fleet: int = 0
var delivered: int = 0

## Also fire a hook once the crew has the robot, before the line clears the order.
var hook_after_spawn := false

var _fires: int = 0
var _inject_at: int = -1
var _inject_act: String = ""
var _inject_point: String = ""
var _snapshot: Dictionary = {}
var _keep: Dictionary = {}


func _init(parent: Node) -> void:
	host = parent


## Saves the parts of GameState a run touches. Call restore_game() when done.
func hold_game() -> void:
	_keep = {"flags": GameState.flags.duplicate(true), "stats": GameState.stats.duplicate(true), "cur": {}}
	for id: String in HireLedger.IDS:
		_keep.cur[id] = GameState.get_currency(id).to_float()


func restore_game() -> void:
	_drop()
	GameState.flags = _keep.flags
	GameState.stats = _keep.stats
	for id: String in _keep.cur:
		GameState.currencies[id] = BigNum.from_float(float(_keep.cur[id]))


func _give(amounts: Dictionary) -> void:
	for id: String in HireLedger.IDS:
		GameState.currencies[id] = BigNum.from_float(float(amounts.get(id, 0.0)))


func _sum(parts: Array) -> Dictionary:
	var out := {}
	for d: Dictionary in parts:
		for id: String in d:
			out[id] = float(out.get(id, 0.0)) + float(d[id])
	return out


func _new_fab() -> void:
	if is_instance_valid(fab):
		fab.free()
	fab = BotFabricator.new()
	fab.set_process(false)
	fab.planet_id = PLANET
	fab.cap = CAP
	fab.only_types = ["scoopie", "haulbug"]
	fab.count_fn = func() -> int: return fleet
	fab.spawn_fn = _spawn
	host.add_child(fab)


func _spawn(_type: String, _tier: int) -> bool:
	_hook("spawn")
	fleet += 1
	delivered += 1
	if hook_after_spawn:
		_hook("spawned")
	return true


func _drop() -> void:
	if ledger:
		ledger.unwatch()
		ledger = null
	if EventBus.currency_changed.is_connected(_on_money):
		EventBus.currency_changed.disconnect(_on_money)
		EventBus.fabricator_order_paid.disconnect(_on_order)
		EventBus.fabricator_order_refunded.disconnect(_on_refund)
	if is_instance_valid(fab):
		fab.free()
	fab = null


func begin(start: String) -> void:
	_drop()
	fleet = 0
	delivered = 0
	_fires = 0
	_snapshot = {}
	GameState.flags.erase("fabricator")
	GameState.flags.erase("whole_carry")
	_new_fab()
	var st := BotFabricator.state(PLANET)
	st["built"] = true
	st["paused"] = false
	st["protected"] = true
	st["mix"] = {"scoopie": 2, "haulbug": 1}
	var keep := fab.reserve()
	var scoopie := BotFabricator.robot_cost("scoopie", PLANET)
	var driver := BotFabricator.robot_cost("haulbug", PLANET)
	match start:
		"new_table":  # as BotFabricator.build() leaves it, one worker affordable above the reserve
			st["paused"] = true
			st["show_controls"] = true
			_give(_sum([keep, scoopie]))
		"last_slot":
			fleet = CAP - 1
			_give(_sum([keep, scoopie, driver]))
		"mid_build":
			_give(_sum([keep, scoopie, scoopie]))
			fab.tick(fab.build_seconds() * 0.5)
		"request_exact":  # an unprotected Build next request with exactly its price in the wallet
			st["protected"] = false
			st["mix"] = {}
			fab.prioritize("haulbug")
			_give(driver)
		"legacy_order":  # a save from before receipts: an order on the table, no "paid", no reserve switch
			st.erase("protected")
			st["cur"] = "scoopie"
			st["t"] = 0.5
			_give(_sum([scoopie]))
		"full_paused":  # a paid order, the line paused, one slot left
			fleet = CAP - 1
			_give(_sum([keep, scoopie]))
			fab.tick(1.0)
			fab.set_paused(true)
	ledger = HireLedger.new()
	ledger.fleet_fn = func() -> int: return fleet
	ledger.watch(fab)
	fleet_hooks()  # after the ledger: an injected action finds the books already written


func fleet_hooks() -> void:
	if not EventBus.currency_changed.is_connected(_on_money):
		EventBus.currency_changed.connect(_on_money)
		EventBus.fabricator_order_paid.connect(_on_order)
		EventBus.fabricator_order_refunded.connect(_on_refund)
	if not fab.robot_made.is_connected(_on_made):
		fab.robot_made.connect(_on_made)


func _on_money(_id: String, _amount: BigNum) -> void:
	_hook("money")


func _on_order(_t: String, _p: Dictionary) -> void:
	_hook("paid")


func _on_refund(_t: String, _p: Dictionary) -> void:
	_hook("refunded")


func _on_made(_t: String) -> void:
	_hook("made")


var _in_hook := false


func _hook(point: String) -> void:
	if _in_hook:
		return
	var n := _fires
	_fires += 1
	if n != _inject_at:
		return
	_inject_point = point
	_in_hook = true
	var act := _inject_act
	if act == "manual" and point in ["spawn", "spawned"]:
		# A hire from inside the crew's own spawn call is the crew adding two robots at once.
		# What reaches the line from it is the settle call, so that is what is tried here.
		act = "refund"
	match act:
		"refund":
			fab.refund_full_order()
		"save":
			_snapshot = snapshot()
		_:
			apply(act)
	_in_hook = false


## What a save holds, and what the ledger believed at that moment.
func snapshot() -> Dictionary:
	var wallet := {}
	for id: String in HireLedger.IDS:
		wallet[id] = GameState.get_currency(id).to_float()
	return {"fab": JSON.stringify(GameState.flags.fabricator), "wallet": wallet, "fleet": fleet,
		"carry": (GameState.flags.get("whole_carry", {}) as Dictionary).duplicate(),
		"expected": ledger.expected.duplicate(), "paid": ledger.paid_orders, "refunds": ledger.refunds,
		"robots": ledger.robots, "hires": ledger.hires, "fleet0": ledger.fleet_at_start, "open_type": ledger.open_type, "open_price": ledger.open_price.duplicate(),
		"made0": ledger.made_at_start, "early": {}}


## Continue from a snapshot taken at any moment: a new node, the saved wallet and fleet.
func resume(snap: Dictionary) -> void:
	var old := ledger
	_drop()
	GameState.flags["fabricator"] = JSON.parse_string(snap.fab)
	GameState.flags["whole_carry"] = (snap.carry as Dictionary).duplicate()
	_give(snap.wallet)
	fleet = int(snap.fleet)
	_new_fab()
	ledger = HireLedger.new()
	ledger.fleet_fn = func() -> int: return fleet
	ledger.expected = (snap.expected as Dictionary).duplicate()
	ledger.paid_orders = int(snap.paid)
	ledger.refunds = int(snap.refunds)
	ledger.robots = int(snap.robots)
	ledger.open_type = str(snap.open_type)
	ledger.open_price = (snap.open_price as Dictionary).duplicate()
	ledger.made_at_start = int(snap.made0)
	ledger.hires = int(snap.hires)
	ledger.fleet_at_start = int(snap.fleet0)
	ledger._early = (snap.early as Dictionary).duplicate()
	if old:
		ledger.faults = old.faults.duplicate()
	ledger.watch(fab)
	fleet_hooks()


func apply(op: String) -> void:
	match op:
		"tick_s":
			fab.tick(1.0)
		"tick_b":
			fab.tick(fab.build_seconds())
		"manual":
			# SphereFleet.build: pay, add the worker, let the line settle a stranded order.
			# The player's own payment is not the line's to keep whole: no injection inside it.
			if fleet < CAP + 1 and GameState.can_afford_all(MANUAL):
				var outer := _in_hook
				_in_hook = true
				GameState.spend_all(MANUAL)
				ledger.manual(MANUAL)
				ledger.hire()
				fleet += 1
				_in_hook = outer
				fab.refund_full_order()
		"income":
			var pay := BotFabricator.robot_cost("scoopie", PLANET)
			var outer := _in_hook
			_in_hook = true
			GameState.add_all(pay)
			ledger.income(pay)
			_in_hook = outer
		"start":
			fab.set_paused(false)
		"pause":
			fab.set_paused(true)
		"request":
			fab.prioritize("haulbug")
		"protect":
			fab.set_protected_funds(not fab.protected_funds())
		"continue":
			resume(snapshot())


## One run. Returns the first fault as {at, why} or {} when the books balance throughout.
func run(start: String, ops: Array, inject_at: int = -1, inject_act: String = "") -> Dictionary:
	_inject_at = -1
	begin(start)
	_inject_at = inject_at
	_inject_act = inject_act
	_inject_point = ""
	_fires = 0
	for i: int in ops.size():
		apply(ops[i])
		var wrong := ledger.check()
		if not wrong.is_empty():
			return {"at": i, "why": wrong[0], "hook": _inject_point}
	if not _snapshot.is_empty():
		# A save taken inside a signal: Continue from it and let the line run on.
		var snap := _snapshot
		_snapshot = {}
		_inject_at = -1
		resume(snap)
		for op: String in ["start", "tick_b", "tick_b", "tick_b"]:
			apply(op)
			var wrong := ledger.check()
			if not wrong.is_empty():
				return {"at": ops.size(), "why": "after Continue from a save inside '%s': %s" % [_inject_point, wrong[0]], "hook": _inject_point}
	return {}


func _sequence(n: int, depth: int) -> Array:
	var ops := []
	for _i: int in depth:
		ops.append(OPS[n % OPS.size()])
		n /= OPS.size()
	return ops


func sweep(depth: int, starts: Array = STARTS) -> Dictionary:
	var out := {"runs": 0, "steps": 0, "faults": []}
	for d: int in range(1, depth + 1):
		var total := int(pow(OPS.size(), d))
		for start: String in starts:
			for n: int in total:
				var ops := _sequence(n, d)
				var fault := run(start, ops)
				out.runs += 1
				out.steps += d
				if not fault.is_empty():
					fault["start"] = start
					fault["ops"] = ops.slice(0, int(fault.at) + 1)
					out.faults.append(fault)
		if not out.faults.is_empty():
			break  # the shortest failing sequences are the useful ones
	return out


## Every sequence again, once per signal it fires and per action a listener could take there.
func sweep_hooks(depth: int, acts: Array = HOOK_ACTS, starts: Array = STARTS) -> Dictionary:
	var out := {"runs": 0, "steps": 0, "points": {}, "faults": []}
	for d: int in range(1, depth + 1):
		var total := int(pow(OPS.size(), d))
		for start: String in starts:
			for n: int in total:
				var ops := _sequence(n, d)
				run(start, ops)
				var fires := _fires
				for k: int in fires:
					for act: String in acts:
						var fault := run(start, ops, k, act)
						out.runs += 1
						out.steps += d
						if _inject_point != "":
							out.points[_inject_point] = int(out.points.get(_inject_point, 0)) + 1
						if not fault.is_empty():
							fault["start"] = start
							fault["ops"] = ops.slice(0, mini(int(fault.at) + 1, ops.size()))
							fault["act"] = act
							out.faults.append(fault)
		if not out.faults.is_empty():
			break
	return out


## Faults grouped by cause, each with its shortest example.
static func summary(result: Dictionary) -> Array:
	var seen := {}
	for f: Dictionary in result.faults:
		var why := str(f.why)
		var key := "%s|%s|%s" % [f.get("act", ""), f.get("hook", ""), why.substr(0, why.find(" ", 3))]
		if not seen.has(key):
			seen[key] = {"n": 0, "first": f}
		seen[key].n += 1
	return seen.values()

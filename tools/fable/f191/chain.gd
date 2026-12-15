extends RefCounted
## F191. The real BotFabricator (Verdance rules) in a closed production chain: the robots it
## delivers earn the money for the next ones. Cleaners earn nothing without drivers and drivers
## nothing without cleaners, so the two halves of the mix fund each other.
##
## Real: BotFabricator (payment, reserve, refund, upgrade, delivery), GameState wallet and flags,
## Hub level prices, Homeward drive prices, the F001 hire ledger.
## Stand-ins: the fleet is two counters and income is RATE x min(cleaners, DRIVER_SERVES x
## drivers) cubes a second. Continue is the JSON round trip of flags.fabricator into a new node.
##
## sweep(depth) runs every order of OPS of that length from every START and checks after each
## step: the ledger's rules R1-R7, at most one payment and one delivery per tick, the fleet
## never past the cap by a delivery, the protected reserve whole after every automatic payment,
## and an arm upgrade leaving the order on the table untouched.

const HireLedger := preload("res://systems/fable/f001/hire_ledger.gd")
const Guard := preload("res://systems/fable/f191/chain_guard.gd")

const PLANET := "verdance"
const OPS: Array[String] = ["tick_s", "tick_b", "burst", "flood", "arm", "bot_tier", "reserve", "protect", "pause", "manual", "continue"]
const STARTS: Array[String] = ["seed_pair", "last_slot", "mid_build", "depot_due"]
const MANUAL := {"cubes": 100.0, "parts": 10.0}
const RATE := 6.0  # cubes a second per working cleaner (stand-in)
const DRIVER_SERVES := 3.0
const PARTS_SHARE := 0.02


class World extends Node:
	var hub: Hub
	var launching := false


var host: Node
var world: World
var fab: BotFabricator
var ledger: HireLedger
var cap: int = 4
var fleet := {"scoopie": 1, "haulbug": 1}
var regime: int = 0
var rate: float = RATE
var faults: Array[String] = []
var pays_in_op: int = 0
var made_in_op: int = 0
var tiers_delivered: Array[int] = []
var _keep: Dictionary = {}
var _carry_c := 0.0
var _carry_p := 0.0


func _init(parent: Node) -> void:
	host = parent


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


func fleet_size() -> int:
	return int(fleet.scoopie) + int(fleet.haulbug)


func wallet(id: String) -> float:
	return GameState.get_currency(id).to_float()


func _give(amounts: Dictionary) -> void:
	for id: String in HireLedger.IDS:
		GameState.currencies[id] = BigNum.from_float(float(amounts.get(id, 0.0)))


static func sum(parts: Array) -> Dictionary:
	var out := {}
	for d: Dictionary in parts:
		for id: String in d:
			out[id] = float(out.get(id, 0.0)) + float(d[id])
	return out


func _new_fab() -> void:
	if is_instance_valid(fab):
		fab.free()
	if not is_instance_valid(world):
		world = World.new()
		world.hub = Hub.new()
		world.hub.data = Economy.read_json("res://data/hub.json")
		host.add_child(world)
	fab = BotFabricator.new()
	fab.set_process(false)
	fab.planet_id = PLANET
	fab.world = world
	fab.cap = cap
	fab.only_types = ["scoopie", "haulbug"]
	fab.count_fn = fleet_size
	fab.spawn_fn = _spawn
	host.add_child(fab)
	fab.robot_made.connect(_on_made)


func _spawn(type_id: String, tier: int) -> bool:
	fleet[type_id] = int(fleet[type_id]) + 1
	tiers_delivered.append(tier)
	return true


func _on_made(_t: String) -> void:
	made_in_op += 1


func _on_paid(type_id: String, _price: Dictionary) -> void:
	pays_in_op += 1
	if fab.protected_funds():
		var keep := fab.reserve()
		for id: String in keep:
			if wallet(id) + 0.01 < float(keep[id]):
				faults.append("C2 paying for %s left %s %s, under the reserve of %s (regime %d)" % [type_id, wallet(id), id, keep[id], regime])


func _drop() -> void:
	if ledger:
		ledger.unwatch()
		ledger = null
	if EventBus.fabricator_order_paid.is_connected(_on_paid):
		EventBus.fabricator_order_paid.disconnect(_on_paid)
	if is_instance_valid(fab):
		fab.free()
	fab = null
	if is_instance_valid(world):
		world.hub.free()
		world.free()
	world = null


## 0: the fixed reserve. 1: the Depot is due (plates fitted, Landing Yard level 2).
## 2: the orbital drive is due (fuel fitted).
func set_regime(r: int) -> void:
	regime = r
	GameState.flags.erase("rocket_piece_plates")
	GameState.flags.erase("rocket_piece_fuel")
	world.hub.level = 1
	if r == 1:
		GameState.flags["rocket_piece_plates"] = true
		world.hub.level = 2
	elif r == 2:
		GameState.flags["rocket_piece_fuel"] = true


func begin(start: String) -> void:
	_drop()
	fleet = {"scoopie": 1, "haulbug": 1}
	faults = []
	tiers_delivered = []
	_carry_c = 0.0
	_carry_p = 0.0
	GameState.flags.erase("fabricator")
	GameState.flags.erase("whole_carry")
	GameState.flags.erase("tier_scoopie")
	GameState.flags.erase("homeward")
	_new_fab()
	set_regime(0)
	var st := BotFabricator.state(PLANET)
	st["built"] = true
	st["paused"] = false
	st["protected"] = true
	st["mix"] = {"scoopie": 2, "haulbug": 1}
	var scoopie := BotFabricator.robot_cost("scoopie", PLANET)
	match start:
		"seed_pair":  # one cleaner, one driver, the reserve and one robot in the wallet
			_give(sum([fab.reserve(), scoopie]))
		"last_slot":
			fleet.scoopie = cap - 2
			_give(sum([fab.reserve(), scoopie, scoopie]))
		"mid_build":
			_give(sum([fab.reserve(), scoopie, scoopie]))
			fab.tick(fab.build_seconds() * 0.5)
		"depot_due":  # the bigger reserve is in force and exactly covered
			set_regime(1)
			_give(sum([fab.reserve(), scoopie]))
	ledger = HireLedger.new()
	ledger.fleet_fn = fleet_size
	ledger.watch(fab)
	EventBus.fabricator_order_paid.connect(_on_paid)


## What the chain earns in `seconds` with the fleet as it stands.
func earnings(seconds: float) -> Dictionary:
	var working := minf(float(fleet.scoopie), DRIVER_SERVES * float(fleet.haulbug))
	# Whole cubes and Parts only; the fractions carry to the next call.
	_carry_c += rate * working * seconds
	_carry_p += rate * working * seconds * PARTS_SHARE
	var out := {"cubes": floorf(_carry_c), "parts": floorf(_carry_p)}
	_carry_c -= float(out.cubes)
	_carry_p -= float(out.parts)
	return out


func _earn(amounts: Dictionary) -> void:
	GameState.add_all(amounts)
	ledger.income(amounts)


func _tick(seconds: float) -> void:
	_earn(earnings(seconds))
	pays_in_op = 0
	made_in_op = 0
	fab.tick(seconds)
	if pays_in_op > 1:
		faults.append("C1 one tick paid for %d robots" % pays_in_op)
	if made_in_op > 1:
		faults.append("C1 one tick delivered %d robots" % made_in_op)


func apply(op: String) -> void:
	match op:
		"tick_s":
			_tick(1.0)
		"tick_b":
			_tick(fab.build_seconds())
		"burst":  # one robot's price lands at once
			_earn(BotFabricator.robot_cost("scoopie", PLANET))
		"flood":  # a sale worth twenty robots and the largest reserve
			var one := BotFabricator.robot_cost("haulbug", PLANET)
			_earn({"cubes": float(one.cubes) * 20.0 + 300000.0, "parts": float(one.parts) * 20.0 + 2000.0})
		"arm":
			var st := BotFabricator.state(PLANET)
			var before := [str(st.get("cur", "")), float(st.get("t", 0.0)), JSON.stringify(st.get("paid", {})), fab.level()]
			var price := fab.upgrade_cost()
			if fab.upgrade():
				ledger.manual(price)
				if fab.level() != int(before[3]) + 1:
					faults.append("C4 one arm purchase moved the level from %d to %d" % [before[3], fab.level()])
			if str(st.get("cur", "")) != before[0] or float(st.get("t", 0.0)) != before[1] or JSON.stringify(st.get("paid", {})) != before[2]:
				faults.append("C4 an arm purchase changed the order on the table")
		"bot_tier":
			GameState.flags["tier_scoopie"] = mini(3, int(GameState.flags.get("tier_scoopie", 0)) + 1)
		"reserve":
			set_regime((regime + 1) % 3)
		"protect":
			fab.set_protected_funds(not fab.protected_funds())
		"pause":
			fab.set_paused(not fab.paused())
		"manual":
			# A paid Bot Bay robot may go one over the limit (Lucas, 15 Dec).
			if fleet_size() < cap + 1 and GameState.can_afford_all(MANUAL):
				GameState.spend_all(MANUAL)
				ledger.manual(MANUAL)
				ledger.hire()
				fleet.scoopie = int(fleet.scoopie) + 1
				fab.refund_full_order()
		"continue":
			_continue()
	if fab.fleet_size() > cap + 1:
		faults.append("C3 the fleet is %d, the cap %d" % [fab.fleet_size(), cap])


func _continue() -> void:
	var old := ledger
	var saved := JSON.stringify(GameState.flags.fabricator)
	var keep_faults := faults.duplicate()
	old.unwatch()
	GameState.flags["fabricator"] = JSON.parse_string(saved)
	_new_fab()
	ledger = HireLedger.new()
	ledger.fleet_fn = fleet_size
	for k: String in ["expected", "open_price", "_early"]:
		ledger.set(k, (old.get(k) as Dictionary).duplicate())
	for k: String in ["paid_orders", "refunds", "robots", "open_type", "made_at_start", "hires", "fleet_at_start"]:
		ledger.set(k, old.get(k))
	ledger.faults = old.faults.duplicate()
	ledger.watch(fab)
	faults = keep_faults


## One run: the first fault as {at, why}, or {}.
func run(start: String, ops: Array) -> Dictionary:
	begin(start)
	for i: int in ops.size():
		apply(str(ops[i]))
		var bad: Array[String] = faults.duplicate()
		bad.append_array(ledger.check())
		if not bad.is_empty():
			return {"at": i, "why": bad[0]}
	return {}


func sweep(depth: int, starts: Array = STARTS, ops: Array = OPS) -> Dictionary:
	var out := {"runs": 0, "steps": 0, "faults": []}
	var idx: Array[int] = []
	idx.resize(depth)
	for start: String in starts:
		idx.fill(0)
		while true:
			var seq: Array = []
			for k: int in idx:
				seq.append(ops[k])
			var res := run(start, seq)
			out.runs += 1
			out.steps += depth
			if not res.is_empty() and (out.faults as Array).size() < 20:
				(out.faults as Array).append({"start": start, "ops": seq.slice(0, int(res.at) + 1), "why": res.why})
			var p := depth - 1
			while p >= 0:
				idx[p] += 1
				if idx[p] < ops.size():
					break
				idx[p] = 0
				p -= 1
			if p < 0:
				break
	return out


## The closed chain for `seconds` at step `dt`: nothing but its own earnings and `bursts`
## ({second: amounts}). `guard_woken` >= 0 runs the line through the F191 guard for that many
## bases already woken. Returns what happened, second by second totals.
func campaign(seconds: float, dt: float, opts: Dictionary = {}) -> Dictionary:
	cap = int(opts.get("cap", 12))
	rate = float(opts.get("rate", RATE))
	begin("seed_pair")
	if opts.has("regime"):
		set_regime(int(opts.regime))
	_give(opts.get("wallet", {"cubes": 0.0, "parts": 0.0}))
	ledger.expected = {"cubes": wallet("cubes"), "parts": wallet("parts")}
	var woken := int(opts.get("guard_woken", -1))
	var latched := bool(opts.get("latched", false))
	var wake: Dictionary = Hub.far_cost(int(opts.get("wake_n", 0)))
	var bursts: Dictionary = opts.get("bursts", {})
	var out := {"seconds": seconds, "made": 0, "full_at_s": -1.0, "wake_affordable_at_s": -1.0, "wake_lost_again": 0, "wake_out_of_reach_s": 0.0,
		"faults": [], "max_made_in_tick": 0, "arm_bought_at_s": []}
	var t := 0.0
	var could := false
	while t < seconds:
		for at: float in bursts:
			if at >= t and at < t + dt:
				_earn(bursts[at])
		if woken >= 0:
			# The guard in front of the line: hold a start the per-base reserve does not cover.
			var st := BotFabricator.state(PLANET)
			var next := fab.upcoming(1)
			var hold := str(st.get("cur", "")) == "" and not next.is_empty() and not (Guard.may_start_latched(fab, next[0], woken) if latched else Guard.may_start(fab, next[0], woken))
			if hold:
				_earn(earnings(dt))
				fab.set_paused(true)
				fab.tick(dt)
				fab.set_paused(false)
			else:
				_tick(dt)
		else:
			_tick(dt)
		if bool(opts.get("buy_arms", false)) and not fab.upgrade_cost().is_empty():
			var price := fab.upgrade_cost()
			if fab.upgrade():
				ledger.manual(price)
				(out.arm_bought_at_s as Array).append(t)
		out.max_made_in_tick = maxi(int(out.max_made_in_tick), made_in_op)
		var can := GameState.can_afford_all(wake)
		if can and float(out.wake_affordable_at_s) < 0.0:
			out.wake_affordable_at_s = t
		if could and not can:
			out.wake_lost_again += 1
		if not can and float(out.wake_affordable_at_s) >= 0.0:
			out.wake_out_of_reach_s += dt
		could = can
		if fleet_size() >= cap and float(out.full_at_s) < 0.0:
			out.full_at_s = t
		t += dt
	out.made = fab.built_count()
	out.faults = faults.duplicate()
	(out.faults as Array).append_array(ledger.check())
	out["fleet"] = fleet.duplicate()
	out["wallet"] = {"cubes": wallet("cubes"), "parts": wallet("parts")}
	return out

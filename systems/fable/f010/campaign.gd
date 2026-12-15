extends RefCounted
## F010: a long random Fabricator campaign checked against a reference ledger.
##
## A real Verdance line (real wallet, reserve, prices, crew deliveries) is driven by a
## seeded list of operations: ticks of several lengths, income, pause, requests and
## cancels, arm upgrades, reserve on and off, manual hires at the fleet limit, local work
## running out and coming back, robot types unlocking and locking, mix changes and
## Continue (JSON round trip into a new node). After every operation the reference
## ledger, built only from the line's public events, must agree with the wallet, the
## crew and the saved order. A failing list is shrunk to the shortest that still fails.
##
## In-memory state only. The caller snapshots and restores GameState.

const TYPES: Array[String] = ["scoopie", "haulbug", "skimmer", "multibot"]
const TICKS: Array[float] = [0.5, 5.0, 40.0, 121.0]
const CUBES: Array[float] = [100.0, 500.0, 5000.0, 20000.0]
const PARTS: Array[float] = [10.0, 60.0, 400.0]
const CAP := 7

var grid: SphereGrid
var terrain: SphereTerrain
var host: Node
var crew: SphereCrew
var fab: BotFabricator
var sites: Array = [{"cell": 100}, {"cell": 3000}]
var work := {}
var allowed: Array[String] = []
# Reference ledger, from events only.
var want := {"cubes": 0.0, "parts": 0.0}
var paid := 0
var delivered := 0
var refunded := 0
var manual := 0
var start_crew := 0
var open_price := {}
var open_type := ""
var last_event := ""
var faults: Array[String] = []
var _paid_cb: Callable
## Coverage of one run: how often each path was really taken.
var seen := {"paid": 0, "made": 0, "refund": 0, "continue_open": 0, "upgrade": 0, "request_ok": 0, "hire": 0, "waited_for_claims": 0}
var _refund_cb: Callable


func _init(p_grid: SphereGrid, p_terrain: SphereTerrain, p_host: Node) -> void:
	grid = p_grid
	terrain = p_terrain
	host = p_host


static func make_ops(rng_seed: int, count: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var ops: Array = []
	for i: int in count:
		var roll := rng.randi() % 100
		if roll < 28:
			ops.append(["tick", TICKS[rng.randi() % TICKS.size()]])
		elif roll < 34:
			ops.append(["crew", 1 + rng.randi() % 3])
		elif roll < 48:
			ops.append(["income", CUBES[rng.randi() % CUBES.size()], PARTS[rng.randi() % PARTS.size()]])
		elif roll < 54:
			ops.append(["pause", rng.randi() % 2 == 0])
		elif roll < 62:
			ops.append(["request", TYPES[rng.randi() % TYPES.size()]])
		elif roll < 66:
			ops.append(["cancel"])
		elif roll < 70:
			ops.append(["upgrade"])
		elif roll < 74:
			ops.append(["protect", rng.randi() % 2 == 0])
		elif roll < 80:
			ops.append(["hire", TYPES[rng.randi() % 2]])
		elif roll < 87:
			ops.append(["work", TYPES[rng.randi() % TYPES.size()], rng.randi() % 3 != 0])
		elif roll < 92:
			ops.append(["unlock", TYPES[rng.randi() % TYPES.size()], rng.randi() % 3 != 0])
		elif roll < 96:
			ops.append(["mix", rng.randi() % 4, rng.randi() % 4])
		else:
			ops.append(["continue"])
	return ops


func _attach() -> void:
	fab = BotFabricator.new()
	host.add_child(fab)
	fab.planet_id = "verdance"
	fab.set_process(false)
	fab.cap = CAP
	fab.only_types = allowed
	fab.count_fn = func() -> int: return crew.robots().size()
	fab.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, sites, t, tier)
	fab.work_fn = func(t: String) -> bool: return bool(work.get(t, true))
	fab._survey_crew = crew
	fab.sites_open_fn = func() -> int: return sites.size()
	fab.robot_made.connect(func(t: String) -> void:
		delivered += 1
		if t != open_type:
			faults.append("D delivered %s, the paid order was %s" % [t, open_type])
		open_type = ""
		open_price = {}
		last_event = "made")


func start() -> void:
	GameState.flags = {}
	GameState.stats = {}
	GameState.upgrades = {}
	GameState._income_log = []
	var cells := SphereCells.new(grid.cell_count())
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	crew = SphereCrew.new()
	crew.visuals = false
	host.add_child(crew)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	crew.spawn("scoopie", 0, 100, 100)
	start_crew = crew.robots().size()
	allowed = ["scoopie", "haulbug"]
	work = {}
	var st := BotFabricator.state("verdance")
	st["built"] = true
	st["protected"] = true
	st["mix"] = {"scoopie": 2, "haulbug": 1}
	_attach()
	var keep := fab.reserve()
	want = {"cubes": float(keep.cubes) + 600.0, "parts": float(keep.parts) + 80.0}
	GameState.currencies = {"cubes": BigNum.from_float(want.cubes), "parts": BigNum.from_float(want.parts)}
	_paid_cb = func(model: String, price: Dictionary) -> void:
		paid += 1
		if open_type != "":
			faults.append("O paid for %s while %s is still in assembly" % [model, open_type])
		open_type = model
		open_price = price.duplicate()
		for id: String in price:
			want[id] = float(want.get(id, 0.0)) - float(price[id])
		var quote := BotFabricator.robot_cost(model, "verdance")
		for id: String in quote:
			if not is_equal_approx(float(quote[id]), float(price.get(id, 0.0))):
				faults.append("W paid %s %s for a %s quoted at %s" % [price.get(id, 0.0), id, model, quote[id]])
		if not allowed.has(model):
			faults.append("A paid for %s, which is not unlocked" % model)
		last_event = "paid"
	_refund_cb = func(robot: String, back: Dictionary) -> void:
		refunded += 1
		if robot != open_type:
			faults.append("O refunded %s, the open order was %s" % [robot, open_type])
		for id: String in back:
			want[id] = float(want.get(id, 0.0)) + float(back[id])
			if not is_equal_approx(float(back[id]), float(open_price.get(id, 0.0))):
				faults.append("W refund of %s %s differs from the %s paid" % [back[id], id, open_price.get(id, 0.0)])
		open_type = ""
		open_price = {}
		last_event = "refund"
	EventBus.fabricator_order_paid.connect(_paid_cb)
	EventBus.fabricator_order_refunded.connect(_refund_cb)


func stop() -> void:
	EventBus.fabricator_order_paid.disconnect(_paid_cb)
	EventBus.fabricator_order_refunded.disconnect(_refund_cb)
	fab.free()
	crew.free()


func apply(op: Array) -> void:
	var st := BotFabricator.state("verdance")
	var t0 := float(st.get("t", 0.0))
	var cur0 := str(st.get("cur", ""))
	var was_paused := fab.paused()
	var q0: Array = fab.queue()
	var protected0 := fab.protected_funds()
	var keep0 := fab.reserve()
	var work0 := work.duplicate()
	last_event = ""
	var paid0 := paid
	match str(op[0]):
		"tick":
			fab.tick(float(op[1]))
		"crew":
			# The crew's own clock: new arrivals take their first job, drivers settle.
			# What the crew sells in that time is income, booked like any other.
			var had := {"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float()}
			for i: int in int(op[1]) * 4:
				crew.tick(0.25)
			for id: String in had:
				want[id] = float(want[id]) + GameState.get_currency(id).to_float() - float(had[id])
		"income":
			GameState.add_currency("cubes", BigNum.from_float(float(op[1])))
			GameState.add_currency("parts", BigNum.from_float(float(op[2])))
			want.cubes += float(op[1])
			want.parts += float(op[2])
		"pause":
			fab.set_paused(bool(op[1]))
		"request":
			if fab.prioritize(str(op[1])):
				seen.request_ok += 1
		"cancel":
			fab.cancel_priority()
		"upgrade":
			var price := fab.upgrade_cost()
			if fab.upgrade():
				seen.upgrade += 1
				for id: String in price:
					want[id] = float(want.get(id, 0.0)) - float(price[id])
		"protect":
			fab.set_protected_funds(bool(op[1]))
		"hire":
			if crew.robots().size() < CAP:
				crew.spawn(str(op[1]), 0, 100, 100)
				manual += 1
				seen.hire += 1
				fab.refund_full_order()
		"work":
			work[str(op[1])] = bool(op[2])
		"unlock":
			if bool(op[2]):
				if not allowed.has(str(op[1])):
					allowed.append(str(op[1]))
			elif allowed.size() > 1:
				allowed.erase(str(op[1]))
		"mix":
			fab.set_mix({"scoopie": int(op[1]), "haulbug": int(op[2])})
		"continue":
			if cur0 != "":
				seen.continue_open += 1
			GameState.flags["fabricator"] = JSON.parse_string(JSON.stringify(GameState.flags["fabricator"]))
			fab.free()
			_attach()
			st = BotFabricator.state("verdance")
			if str(st.get("cur", "")) != cur0 or not is_equal_approx(float(st.get("t", 0.0)), t0):
				faults.append("S Continue changed the order: %s %.3f -> %s %.3f" % [cur0, t0, st.get("cur", ""), float(st.get("t", 0.0))])
	_check(op, st, cur0, t0, was_paused, q0, paid0, protected0, keep0, work0)


func _check(op: Array, st: Dictionary, cur0: String, t0: float, was_paused: bool, q0: Array, paid0: int,
		protected0: bool, keep0: Dictionary, work0: Dictionary) -> void:
	var cur := str(st.get("cur", ""))
	var t := float(st.get("t", 0.0))
	if str(op[0]) == "tick" and fab.status == "Waiting for work." and crew.claims_pending():
		seen.waited_for_claims += 1
	for id: String in ["cubes", "parts"]:
		var have := GameState.get_currency(id).to_float()
		if absf(have - float(want[id])) > 0.01:
			faults.append("W wallet %s is %.2f, the ledger says %.2f" % [id, have, float(want[id])])
		if have < -1e-6:
			faults.append("W wallet %s below zero" % id)
	var open := 1 if cur != "" else 0
	if paid - delivered - refunded != open:
		faults.append("O paid %d - delivered %d - refunded %d != open %d" % [paid, delivered, refunded, open])
	if cur != open_type:
		faults.append("O the line holds '%s', the ledger's open order is '%s'" % [cur, open_type])
	if crew.robots().size() != start_crew + delivered + manual:
		faults.append("N crew %d != start %d + delivered %d + hired %d" % [crew.robots().size(), start_crew, delivered, manual])
	if fab.built_count() != delivered:
		faults.append("M the line counts %d built, the ledger %d" % [fab.built_count(), delivered])
	if crew.robots().size() > CAP:
		faults.append("C crew %d over the limit %d" % [crew.robots().size(), CAP])
	if t < -1e-6 or t > 1.0 + 1e-6:
		faults.append("T progress %.3f out of range" % t)
	if was_paused and str(op[0]) == "tick" and cur == cur0 and t > t0 + 1e-9:
		faults.append("P progress moved while paused")
	if was_paused and str(op[0]) == "tick" and paid > paid0:
		faults.append("P paid while paused")
	if cur == cur0 and cur != "" and t < t0 - 1e-9:
		faults.append("T progress of %s went back from %.3f to %.3f after %s" % [cur, t0, t, op[0]])
	if paid > paid0 and str(op[0]) == "tick":
		if protected0:
			for id: String in keep0:
				if GameState.get_currency(id).to_float() < float(keep0[id]) - 0.01:
					faults.append("R payment for %s went into the %s reserve" % [open_type if open_type != "" else "a robot", id])
		var was_request := not q0.is_empty() and str(q0[0]) == (cur if cur != "" else str(q0[0]))
		var bought := cur if cur != "" else (str(q0[0]) if not q0.is_empty() else "")
		if not was_request and bought != "" and not bool(work0.get(bought, true)):
			faults.append("A automatic %s paid with no work for it" % bought)
	# A request leaves the queue only when paid, cancelled, or its type is locked again.
	var q: Array = fab.queue()
	if not q0.is_empty() and q.is_empty() and str(op[0]) not in ["cancel", "continue"]:
		var head := str(q0[0])
		if not (paid > paid0) and allowed.has(head):
			faults.append("Q the request for %s vanished after %s" % [head, op[0]])


## Runs a list; returns {index, fault} of the first fault, or {index: -1}.
func run(ops: Array) -> Dictionary:
	start()
	var out := {"index": -1, "fault": ""}
	for i: int in ops.size():
		apply(ops[i])
		if not faults.is_empty():
			out = {"index": i, "fault": faults[0]}
			break
	seen.paid = paid
	seen.made = delivered
	seen.refund = refunded
	out["seen"] = seen
	stop()
	return out


## Shortest list that still gives a fault with the same code letter (delta debugging).
static func shrink(p_grid: SphereGrid, p_terrain: SphereTerrain, p_host: Node, ops: Array, code: String) -> Array:
	var fails := func(list: Array) -> bool:
		var r: Dictionary = new(p_grid, p_terrain, p_host).run(list)
		return int(r.index) >= 0 and str(r.fault).begins_with(code)
	var best := ops.duplicate()
	var chunk := maxi(1, best.size() / 2)
	while chunk >= 1:
		var i := 0
		var cut := false
		while i < best.size():
			var trial := best.slice(0, i) + best.slice(i + chunk)
			if trial.size() < best.size() and fails.call(trial):
				best = trial
				cut = true
			else:
				i += chunk
		if not cut or chunk == 1:
			chunk = chunk / 2 if chunk > 1 else (1 if cut else 0)
	return best

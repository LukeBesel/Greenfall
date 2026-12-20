extends RefCounted
## [O244] Seeded operation fuzz for the Verdance Bot Fabricator's priority order ("Build next")
## while a paid job is in assembly, against an independent ledger. Real BotFabricator and a real
## SphereCrew (far records) on the level-5 test globe, two open bases.
##
## Operations (seeded): tick the line and the crew by 0.5-130 s; prioritize a type; cancel the
## priority; pause / resume; switch the reserve ("Keep in reserve") on and off; income; an outside
## purchase; a manual hire at the Bay (then refund_full_order, as the Bay does); Continue (the
## fabricator flags and crew go through JSON into a new BotFabricator node).
##
## Ledger checks after every operation:
##   L1 wallet = start + income - outside spending - paid orders + refunds (cubes and parts);
##   L2 every paid order is delivered once or refunded once; at most one order in assembly;
##   L3 an accepted priority request is the next order paid unless it was cancelled;
##   L4 a request is never paid twice, and paying it clears it from the queue;
##   L5 the line never delivers past the cap; a delivery is a robot of the paid type;
##   L6 while a request waits behind a paid order, the paid order keeps its type and progress.

var parent: Node
var grid: SphereGrid
var terrain: SphereTerrain
var crew: SphereCrew
var fab: BotFabricator
var sites: Array = [{"cell": 100}, {"cell": 3000}]
var rng := RandomNumberGenerator.new()
var ops: Array[String] = []
var faults: Array[String] = []
var fab_script: GDScript = null  # a test can swap in a broken line to prove the ledger catches it

var wallet := {"cubes": 0.0, "parts": 0.0}
var paid_n := 0
var refunded_n := 0
var delivered_n := 0
var outstanding: Array = []  # [type, price] paid, not yet delivered or refunded
var request := ""  # accepted priority request not yet paid ("" none)
var requests_ok := 0
var requests_paid := 0
var requests_cancelled := 0
var paid_while_busy := 0  # requests accepted while another order was in assembly
var max_wait := 0.0
var _req_since := -1.0
var t := 0.0
var continues := 0
var _cb_paid: Callable
var _cb_refund: Callable


func build(p_parent: Node, g: SphereGrid, ter: SphereTerrain, run_seed: int) -> void:
	parent = p_parent
	grid = g
	terrain = ter
	rng.seed = run_seed
	GameState.flags.erase("fabricator")
	GameState.orbit["hub_plan"] = {"1": {"woken": true}}
	GameState.orbit["bot_bays"] = {"1": true}
	crew = _new_crew()
	_new_fab()
	var st := BotFabricator.state("verdance")
	st["built"] = true
	st["paused"] = false
	st["protected"] = rng.randf() < 0.5
	st["mix"] = {"scoopie": 2, "haulbug": 1}
	_set_wallet(rng.randf_range(0.0, 20000.0), float(rng.randi_range(0, 600)))
	_cb_paid = func(model: String, price: Dictionary) -> void:
		paid_n += 1
		outstanding.append([model, price.duplicate()])
		wallet.cubes -= float(price.get("cubes", 0.0))
		wallet.parts -= float(price.get("parts", 0.0))
		if request != "":
			if model != request:
				faults.append("L3 t=%.1f paid %s while %s was requested" % [t, model, request])
			else:
				requests_paid += 1
				max_wait = maxf(max_wait, t - _req_since)
			request = ""
	_cb_refund = func(model: String, price: Dictionary) -> void:
		refunded_n += 1
		wallet.cubes += float(price.get("cubes", 0.0))
		wallet.parts += float(price.get("parts", 0.0))
		var i := _find_out(model)
		if i < 0:
			faults.append("L2 t=%.1f refund of %s that was not outstanding" % [t, model])
		else:
			outstanding.remove_at(i)
	EventBus.fabricator_order_paid.connect(_cb_paid)
	EventBus.fabricator_order_refunded.connect(_cb_refund)


func finish() -> void:
	EventBus.fabricator_order_paid.disconnect(_cb_paid)
	EventBus.fabricator_order_refunded.disconnect(_cb_refund)
	fab.free()
	crew.free()


func _new_crew() -> SphereCrew:
	var cells := SphereCells.new(grid.cell_count())
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	var c := SphereCrew.new()
	c.visuals = false
	parent.add_child(c)
	c.setup(grid, cells, null, surface, SphereSwarm.new(surface))
	c.hub_cell = 100
	c.depot_cell = 100
	c.hubs = PackedInt32Array([100, 3000])
	return c


func _new_fab() -> void:
	fab = (fab_script.new() if fab_script != null else BotFabricator.new()) as BotFabricator
	parent.add_child(fab)
	fab.planet_id = "verdance"
	fab.set_process(false)
	fab.cap = 24
	fab.only_types = ["scoopie", "haulbug"]
	fab.count_fn = func() -> int: return crew.robots().size()
	fab.spawn_fn = func(type_id: String, tier: int) -> bool:
		return BotFabricator.spawn_on_globe(crew, fab.delivery_sites(sites), type_id, tier)
	fab.robot_made.connect(_on_made)


func _on_made(model: String) -> void:
	delivered_n += 1
	var i := _find_out(model)
	if i < 0:
		faults.append("L5 t=%.1f delivered %s without a paid order of that type (outstanding %s)" % [t, model, str(outstanding)])
	else:
		outstanding.remove_at(i)
	if crew.robots().size() > fab.cap:
		faults.append("L5 t=%.1f fleet %d over cap %d" % [t, crew.robots().size(), fab.cap])


func _find_out(model: String) -> int:
	for i: int in outstanding.size():
		if str(outstanding[i][0]) == model:
			return i
	return -1


func _set_wallet(c: float, p: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(c)
	GameState.currencies["parts"] = BigNum.from_float(p)
	wallet.cubes = c
	wallet.parts = p


func _busy() -> bool:
	return str(BotFabricator.state("verdance").get("cur", "")) != ""


func step() -> void:
	var r := rng.randi_range(0, 99)
	var st := BotFabricator.state("verdance")
	var cur_before := str(st.get("cur", ""))
	var t_before := float(st.get("t", 0.0))
	var op := ""
	if r < 40:
		var dt: float = [0.5, 5.0, 30.0, 61.0, 130.0][rng.randi_range(0, 4)]
		op = "tick %.1f" % dt
		t += dt
		fab.tick(dt)
		var c0 := GameState.get_currency("cubes").to_float()
		var p0 := GameState.get_currency("parts").to_float()
		crew.tick(dt)  # the crew's own sales are income, booked from the wallet's change
		wallet.cubes += GameState.get_currency("cubes").to_float() - c0
		wallet.parts += GameState.get_currency("parts").to_float() - p0
	elif r < 55:
		var ty: String = ["scoopie", "haulbug"][rng.randi_range(0, 1)]
		var busy := _busy()
		var ok := fab.prioritize(ty)
		op = "prioritize %s -> %s" % [ty, ok]
		if ok:
			if request != "":
				faults.append("L4 t=%.1f a second request (%s) accepted while %s waits" % [t, ty, request])
			request = ty
			requests_ok += 1
			_req_since = t
			if busy:
				paid_while_busy += 1
	elif r < 62:
		var ok2 := fab.cancel_priority()
		op = "cancel -> %s" % ok2
		if ok2 and request != "":
			request = ""
			requests_cancelled += 1
	elif r < 68:
		fab.set_paused(not fab.paused())
		op = "paused %s" % fab.paused()
	elif r < 73:
		fab.set_protected_funds(not fab.protected_funds())
		op = "protected %s" % fab.protected_funds()
	elif r < 85:
		var dc := rng.randf_range(0.0, 4000.0)
		var dp := float(rng.randi_range(0, 80))  # Parts are whole
		GameState.add_currency("cubes", BigNum.from_float(dc))
		GameState.add_currency("parts", BigNum.from_float(dp))
		wallet.cubes += dc
		wallet.parts += dp
		op = "income %.0f %.0f" % [dc, dp]
	elif r < 90:
		var sc := rng.randf_range(0.0, 6000.0)
		var sp := float(rng.randi_range(0, 150))
		if GameState.spend_all({"cubes": sc, "parts": sp}):
			wallet.cubes -= sc
			wallet.parts -= sp
			op = "outside spend %.0f %.0f" % [sc, sp]
		else:
			op = "outside spend refused"
	elif r < 93:
		if crew.robots().size() < fab.cap:
			crew.spawn("scoopie", 0, 100, 100)
			fab.refund_full_order()  # the Bay settles a stranded order before it refreshes
			op = "manual hire"
		else:
			op = "manual hire refused (full)"
	else:
		_continue()
		op = "continue"
	ops.append(op)
	# L6: a request waiting behind the paid order never changes that order.
	if cur_before != "" and request != "" and not op.begins_with("tick") and op != "continue" and op != "manual hire":
		var st2 := BotFabricator.state("verdance")
		if str(st2.get("cur", "")) != cur_before or absf(float(st2.get("t", 0.0)) - t_before) > 1e-9:
			faults.append("L6 t=%.1f %s changed the paid %s (%.2f -> %s %.2f)" % [t, op, cur_before, t_before, st2.get("cur", ""), float(st2.get("t", 0.0))])
	_check(op)


func _continue() -> void:
	continues += 1
	var flags: Variant = JSON.parse_string(JSON.stringify(GameState.flags["fabricator"]))
	var crew_d: Variant = JSON.parse_string(JSON.stringify(crew.to_dict()))
	fab.robot_made.disconnect(_on_made)
	fab.free()
	var old := crew
	crew = _new_crew()
	old.free()
	crew.from_dict(_fix(crew_d))
	GameState.flags["fabricator"] = flags
	_new_fab()


## JSON turns ints into floats; SphereCrew.from_dict casts what it needs.
func _fix(d: Variant) -> Dictionary:
	return d as Dictionary


func _check(op: String) -> void:
	var c := GameState.get_currency("cubes").to_float()
	var p := GameState.get_currency("parts").to_float()
	if absf(c - float(wallet.cubes)) > 0.01 or absf(p - float(wallet.parts)) > 0.01:
		faults.append("L1 t=%.1f after %s wallet %.2f/%.2f, ledger %.2f/%.2f" % [t, op, c, p, wallet.cubes, wallet.parts])
		wallet.cubes = c
		wallet.parts = p
	if outstanding.size() > 1:
		faults.append("L2 t=%.1f %d orders outstanding" % [t, outstanding.size()])
	var st := BotFabricator.state("verdance")
	var cur := str(st.get("cur", ""))
	if (cur != "") != (outstanding.size() == 1):
		faults.append("L2 t=%.1f after %s cur '%s' but ledger outstanding %s" % [t, op, cur, str(outstanding)])
	elif cur != "" and str(outstanding[0][0]) != cur:
		faults.append("L2 t=%.1f cur %s but ledger paid %s" % [t, cur, outstanding[0][0]])
	var q: Array = st.get("queue", [])
	if request != "" and (q.is_empty() or str(q[0]) != request):
		faults.append("L3 t=%.1f after %s request %s missing from queue %s" % [t, op, request, str(q)])
	if request == "" and not q.is_empty():
		faults.append("L4 t=%.1f after %s queue %s without a request" % [t, op, str(q)])


func row() -> Dictionary:
	return {"ops": ops.size(), "paid": paid_n, "refunded": refunded_n, "delivered": delivered_n, "requests": requests_ok,
		"requests_paid": requests_paid, "requests_cancelled": requests_cancelled, "busy_requests": paid_while_busy,
		"max_wait_s": max_wait, "continues": continues, "faults": faults.size(), "fleet": crew.robots().size()}

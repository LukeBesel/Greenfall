extends "res://tools/fable/f104/bay_rig.gd"
## F105 rig. The F104 yard (real crew, fleet, Bay) plus the real automatic
## builder (BotFabricator, Verdance rules) delivering to the same yard.

const Berth := preload("res://systems/fable/f105/berth_policy.gd")

var fab: BotFabricator
var line_refunds: int = 0


func add_line(cap: int) -> void:
	GameState.flags.erase("fabricator")
	fab = BotFabricator.new()
	fab.name = "BotFabricator"  # SphereFleet._roll_out looks it up by name
	fab.world = yard
	fab.planet_id = "verdance"
	fab.set_process(false)
	yard.add_child(fab)
	var st := BotFabricator.state("verdance")
	st["built"] = true
	st["paused"] = false
	st["mix"] = {"scoopie": 1}
	fab.cap = cap
	fab.only_types = ["scoopie"]
	fab.count_fn = func() -> int: return crew.robots().size()
	var sites := [{"cell": crew.hub_cell}]
	fab.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, sites, t, tier)
	line_refunds = 0


func _on_line_refund(_robot: String, _paid: Dictionary) -> void:
	line_refunds += 1


func local_free() -> int:
	return maxi(0, fleet.crew_cap() - fleet.crew_size("clean"))


## One absence. The player pays for a Scoopie at t = 0, walks off, and presses
## Release at `return_s` (never, if that is past `horizon_s`).
## Returns the outcome and the measures the report uses.
func run(mode: Berth.Mode, cap: int, return_s: float, horizon_s: float = 1800.0, start_robots: int = 1, lease_s: float = 120.0, dt: float = 0.5) -> Dictionary:
	reset(400.0)
	add_line(cap)
	if not EventBus.fabricator_order_refunded.is_connected(_on_line_refund):
		EventBus.fabricator_order_refunded.connect(_on_line_refund)
	for i: int in start_robots:
		crew.spawn("scoopie", 0, crew.hub_cell, crew.hub_cell, "Start-%d" % i, "clean", Vector3.ZERO)
	var policy := Berth.new()
	policy.mode = mode
	policy.lease_s = lease_s
	var wallet0 := GameState.get_currency("cubes").to_float()
	assert(fleet.start_order(bay, "scoopie"))
	var manual_paid := float(order().paid.cubes)
	var out := {"manual_paid": manual_paid, "mode": Berth.label(mode), "paid_robot": "waiting", "stall_s": 0.0, "robot_min": 0.0,
		"over_local": 0, "over_planet": 0, "deadlock": false, "ready_idle_s": 0.0, "first_full_s": -1.0}
	var t := 0.0
	while t < horizon_s:
		var ready := not order().is_empty() and float(order().left) <= 0.0
		var may := policy.line_may_run(fleet, fab.fleet_size(), fab.cap, local_free())
		if may:
			fab.tick(dt)
		else:
			out.stall_s += dt
		# A deadlock: the line sleeps and nothing but the player's own press can
		# wake it, while the player is away waiting for the crew.
		var stuck := Berth.has_cycle(policy.waits(not may, ready, t < return_s))
		fleet.advance_orders(dt)
		policy.observe(fleet, dt)
		ready = not order().is_empty() and float(order().left) <= 0.0
		if ready and (mode == Berth.Mode.AUTO or t >= return_s):
			if not may and mode != Berth.Mode.AUTO:
				out.deadlock = true  # only the return woke the line
			out.paid_robot = policy.release(fleet, bay, "scoopie")
		elif ready:
			out.ready_idle_s += dt
		var n := crew.robots().size()
		out.robot_min += n * dt / 60.0
		out.over_local = maxi(out.over_local, fleet.crew_size("clean") - fleet.crew_cap())
		out.over_planet = maxi(out.over_planet, n - fab.cap)
		if out.first_full_s < 0.0 and n >= fab.cap:
			out.first_full_s = t
		t += dt
		if t >= horizon_s and stuck:
			out.deadlock = true  # still asleep when the run ends
	out["robots"] = crew.robots().size()
	out["line_refunds"] = line_refunds
	out["cubes_spent"] = wallet0 - GameState.get_currency("cubes").to_float()
	out["line_built"] = fab.built_count()
	return out

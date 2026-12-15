extends Node
## Run: godot --headless --path . res://tools/fable/f191/chain.tscn -- --no-steam [--f191-depth=N]
const Chain := preload("res://tools/fable/f191/chain.gd")


func _ready() -> void:
	var c := Chain.new(self)
	c.hold_game()
	c.begin("seed_pair")
	for r: int in 3:
		c.set_regime(r)
		print("[f191] reserve regime %d: %s" % [r, c.fab.reserve()])
	for n: int in 10:
		print("[f191] wake %d costs %s" % [n, Hub.far_cost(n)])
	var depth := int(DevHooks.get_f("f191-depth", 4.0))
	if DevHooks.has("f191-quick"):
		depth = 1
	var t0 := Time.get_ticks_msec()
	var s := c.sweep(depth)
	print("[f191] sweep depth %d: %d runs, %d steps, %d faults, %d ms" % [depth, s.runs, s.steps, (s.faults as Array).size(), Time.get_ticks_msec() - t0])
	for f: Dictionary in s.faults:
		print("[f191]   ", f)
	print("[f191] prices: scoopie %s, haulbug %s, real Verdance cap %d" % [BotFabricator.robot_cost("scoopie", "verdance"), BotFabricator.robot_cost("haulbug", "verdance"), BotFabricator.cap_for_cells(163842)])
	for dt: float in [0.25, 1.0, 30.0, 600.0]:
		var r := c.campaign(6.0 * 3600.0, dt, {"cap": 12})
		print("[f191] chain dt %s: %s" % [dt, r])
	for rate: float in [6.0, 0.5]:
		for n: int in [3, 4, 5]:
			var wake: Dictionary = Hub.far_cost(n)
			for policy: String in ["game", "wake as reserve", "latch"]:
				var o := {"cap": 98, "rate": rate, "wake_n": n, "guard_woken": -1 if policy == "game" else n, "latched": policy == "latch"}
				if rate < 1.0:
					o["bursts"] = {600.0: wake}  # one big sale that exactly pays for the wake
				var r := c.campaign(12.0 * 3600.0, 1.0, o)
				print("[f191] rate %.1f, wake %d, %s: wake affordable at %.0f s, lost again %d times, fleet full at %.0f s, made %d, faults %s" % [rate, n, policy, r.wake_affordable_at_s, r.wake_lost_again, r.full_at_s, r.made, r.faults])
	# Parts are plentiful, cubes trickle in, and one sale pays exactly for the next wake.
	for n: int in [3, 4]:
		for policy: String in ["game", "wake as reserve", "latch"]:
			var o := {"cap": 98, "rate": 0.5, "wake_n": n, "guard_woken": -1 if policy == "game" else n, "latched": policy == "latch",
				"wallet": {"cubes": 0.0, "parts": 5000.0}, "bursts": {600.0: {"cubes": float(Hub.far_cost(n).cubes)}}}
			var r := c.campaign(4.0 * 3600.0, 1.0, o)
			print("[f191] parts-rich, wake %d, %s: wake affordable at %.0f s, lost again %d times, out of reach for %.0f s after that, made %d, faults %s" % [n, policy, r.wake_affordable_at_s, r.wake_lost_again, r.wake_out_of_reach_s, r.made, r.faults])
	c.restore_game()
	get_tree().quit()

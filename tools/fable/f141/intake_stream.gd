extends RefCounted
## F141. Seeded bale arrivals for the intake queue prototype, in the game's own sizes:
## manual throws one at a time, as fast as the bin feeds off Lumi's back (TrashBin.feed_interval),
## and Haul Bug loads that arrive as a whole fork at once (SphereRobotKinds.bale_limit), each bale
## worth what a Scoopie of that tier presses (CrewRate.units_value of a full hopper).

const Queue := preload("res://systems/fable/f141/intake_queue.gd")


static func crew_bale(tier: int) -> Dictionary:
	var units: float = Economy.robot_stat("scoopie", "capacity", tier)
	if units <= 0.0:
		units = 12.0
	return {"grams": int(round(units * 1000.0)), "value": CrewRate.units_value([{"type": "scoopie", "tier": tier}], units)}


## Arrivals for `seconds`: {ms -> [bales]}. `manual_every_ms` <= 0 means no manual throws;
## a convoy of `haulers` Haul Bugs of `tier` each unload every `trip_ms`, spread over the trip.
static func arrivals(rng: RandomNumberGenerator, seconds: float, manual_every_ms: int, haulers: int, tier: int, trip_ms: int, tick_ms: int = 50) -> Dictionary:
	var out: Dictionary = {}
	var total: int = int(seconds * 1000.0)
	var n: int = 0
	if manual_every_ms > 0:
		var t: int = rng.randi_range(0, manual_every_ms)
		while t < total:
			var at: int = (t / tick_ms) * tick_ms
			var grams: int = rng.randi_range(4000, 12000)
			_add(out, at, {"id": "m%05d" % n, "grams": grams, "value": snappedf(grams / 1000.0 * rng.randf_range(0.8, 3.5), 0.01), "source": Queue.MANUAL})
			n += 1
			# Lumi throws in bursts: a chest of 3 to 8 bales, then a walk.
			t += manual_every_ms if n % rng.randi_range(3, 8) != 0 else rng.randi_range(4000, 15000)
	var fork: int = SphereRobotKinds.bale_limit("haulbug", tier)
	var bale: Dictionary = crew_bale(tier)
	for h: int in haulers:
		var t: int = (trip_ms * h) / maxi(haulers, 1) + rng.randi_range(0, 400)
		while t < total:
			var at: int = (t / tick_ms) * tick_ms
			for k: int in fork:
				_add(out, at, {"id": "a%02d_%07d_%02d" % [h, at, k], "grams": int(bale["grams"]), "value": float(bale["value"]), "source": Queue.AUTO})
			t += trip_ms + rng.randi_range(-300, 300)
	return out


static func _add(out: Dictionary, at: int, bale: Dictionary) -> void:
	if not out.has(at):
		out[at] = []
	out[at].append(bale)

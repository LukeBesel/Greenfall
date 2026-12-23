class_name CrewRate
extends RefCounted
## How fast robots work, as plain numbers: junk units a second per robot and what a unit is worth.
## Used by the crews that work while the game runs: far crews on the round planet
## (robots/sphere/sphere_crew.gd) and the crews of other planets (systems/remote_progress.gd).
## Nothing here reads a clock. Owner item 110: robots only work while the game is running, so
## no rate for a closed game exists; time that passes with the game off counts for nothing.

const AVG_VALUE_PER_UNIT: float = 0.75


## Junk units one cleaner robot takes per second while it works: seconds per piece = travel +
## pick, roughly 0.9 units of junk per piece.
static func unit_rate(type_id: String, tier: int, levels: Variant = null) -> float:
	return Economy.robot_stat(type_id, "scoop_rate", tier, 0.0, levels) * 0.35 * 0.9


static func _efficiency(r: Dictionary) -> float:
	if r.has("efficiency"):
		return float(r["efficiency"])
	return Economy.robot_stat(str(r.get("type", "scoopie")), "efficiency", int(r.get("tier", 0)))


## One robot of a parked crew as the away maths reads it (the estimate from a save and the landing
## that pays it): a planter or a waterer tends, it does no away cleaning (SphereCrew.to_dict saves
## the same 0), so what the map says is what landing pays.
static func away_robot(type_id: String, tier: int, role: String) -> Dictionary:
	var r := {"type": type_id, "tier": tier, "role": role}
	if SphereRobotKinds.role_of(type_id, role) in CrewTending.ROLES:
		r["unit_rate"] = 0.0
	return r


## Cleaners work in parallel until the region runs out. Weight each one's
## bale quality by its share of the pickup rate, even for the last partial load.
static func _production(robots: Array) -> Dictionary:
	var total_rate := 0.0
	var value_rate := 0.0
	var hauling := false
	for r: Dictionary in robots:
		var type_id := str(r.get("type", ""))
		if SphereRobotKinds.role_of(type_id, str(r.get("role", ""))) == "haul":
			hauling = true
			continue
		var rate := float(r["unit_rate"]) if r.has("unit_rate") else unit_rate(type_id, int(r.get("tier", 0)))
		if rate <= 0.0:
			continue
		total_rate += rate
		value_rate += rate * AVG_VALUE_PER_UNIT * _efficiency(r)
	return {"rate": total_rate, "per_unit": value_rate / total_rate if total_rate > 0.0 else 0.0, "hauling": hauling}


## A local bale uses the cleaner that pressed it. A fleet uses the same mix as away work.
static func units_value(robots: Array, units: float) -> float:
	if robots.size() == 1:
		return units * AVG_VALUE_PER_UNIT * _efficiency(robots[0])
	return units * float(_production(robots)["per_unit"])


## What a fleet [{type, tier}] bales in `play_s` seconds of play at `pace` (1 = the full rate),
## never more than `junk_left` units. Haulers carry, they don't clean. With no hauler the bales
## wait at the base (waiting_value); Lumi cashes them in all the same.
## Returns {seconds, units, cubes, waiting_value}.
static func fleet_work(robots: Array, play_s: float, junk_left: float = INF, pace: float = 1.0) -> Dictionary:
	var t: float = maxf(play_s, 0.0)
	var production := _production(robots)
	var units := minf(float(production.rate) * t * maxf(pace, 0.0), maxf(junk_left, 0.0))
	var value := units * float(production.per_unit)
	return {"seconds": t, "units": units, "cubes": value if production.hauling else 0.0, "waiting_value": 0.0 if production.hauling else value}

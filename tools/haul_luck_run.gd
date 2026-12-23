extends RefCounted
## One wait of tools/haul_luck_sim.gd. In a file of its own: the autoloads are up when it loads.


## (minutes until `missing` Parts are there, Parts from finds). Pieces come evenly, as many as give
## `finds_min` finds a minute at the chance of metal and electronics scooped five to one.
static func wait(missing: float, finds_min: float, steady_min: float, floor_on: bool) -> Vector2:
	GameState.flags.erase(HaulLuck.SINCE)
	var metal := Patch.scoop_part_chance("metal")
	var gear := Patch.scoop_part_chance("electronics")
	var step_s := 60.0 * (metal * 5.0 + gear) / 6.0 / finds_min
	var t := 0.0
	var have := 0.0
	var found := 0.0
	while have < missing:
		t += step_s
		have += steady_min * step_s / 60.0
		var owed := HaulLuck.owed(floor_on, t)
		if not owed and randf() >= (gear if randi() % 6 == 0 else metal):
			continue
		var r := Patch.roll_rarity()
		if owed:
			r = maxi(r, HaulLuck.least())
			HaulLuck.paid(t)
		have += RobotParts.value(r)
		found += RobotParts.value(r)
	return Vector2(t / 60.0, found)

extends "res://tests/test_bellford_crew.gd"


func test_shore_orders_with_bridge_down(seconds: float = use_parameters([0.25, 0.5, 1.0])) -> void:
	GameState.flags.erase(Bellford.FLAG_FIXED)
	var bank := crew.crossing.west_end
	var water: Array[int] = []
	for c in globe.grid.cells_around(bank, 3):
		if globe.cells.state[c] == 5 and water.size() < 3:
			water.append(c)
	assert_eq(water.size(), 3)
	if water.size() < 3:
		return
	var land := crew.spawn("scoopie", 0, bank, home)
	var boat := crew.spawn("skimmer", 0, water[0], home)
	var driver := crew.spawn("haulbug", 0, home, home)
	globe.cells.state[bank] = 0
	for c in water + [bank]:
		globe.cells.junk[c] = 0.1
		crew.set_zone_cell("skim", c, true)
		crew.set_zone_cell("clean", c, true)
	crew.prune_zones()
	var escaped := false
	var previous := -1
	var before := -1
	var reversals := 0
	var done := -1.0
	for i in int(360.0 / seconds):
		crew.run_far(seconds, seconds)
		for unit in [land, driver]:
			if town.east_cells.has(crew.unit_cell(unit)):
				escaped = true
		var now := crew.unit_cell(boat)
		if now != previous:
			reversals += int(now == before)
			before = previous
			previous = now
		crew.prune_zones()
		if not globe.cells.is_dirty(bank) and water.all(func(c: int) -> bool: return not crew.water_dirty(c)):
			done = (i + 1) * seconds
			break
	print("F220 step=", seconds, " seconds=", done, " reversals=", reversals, " escaped=", escaped, " zones=", crew.zones)
	assert_false(escaped)
	assert_true(globe.cells.is_dirty(target))
	assert_gt(done, 0.0)
	assert_true(crew.zones.is_empty())
	for c in water:
		globe.cells.junk[c] = 0.0

extends RefCounted
## F014. A crew on a bare globe: `scoopies` cleaners and `drivers` Haul Bugs
## of given Mk tiers, with the only junk in a band that starts `ring` hexes
## from the scale (cleaners take the nearest first). Everything that moves is the game's own SphereCrew.run_far. The
## caller owns GameState (sales go through SphereCrew.cash).

const HOME := 100
const HEX_M := 17.35


static func config(overrides: Dictionary = {}) -> Dictionary:
	var c := {
		"scoopies": 2, "drivers": 1, "scoopie_tier": 0, "driver_tier": 0,
		## Hexes between the scale and the junk, and how many rings of it.
		"ring": 2, "band": 3,
		"warm_s": 180.0, "measure_s": 480.0, "seed": 1,
	}
	c.merge(overrides, true)
	return c


static func run(host: Node, overrides: Dictionary = {}) -> Dictionary:
	var c := config(overrides)
	seed(int(c["seed"]) * 7919 + 17)
	var grid := SphereGrid.for_hex_size(5, 10.0)
	var cells := SphereCells.new(grid.cell_count())
	var surface := SphereSurface.new(grid.radius_m)
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(cell: int) -> Vector3: return grid.centers[cell]
	var crew := SphereCrew.new()
	crew.visuals = false
	host.add_child(crew)
	crew.setup(grid, cells, null, surface)
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	var home := grid.centers[HOME]
	var first := int(c["ring"])
	var last := first + int(c["band"]) - 1
	# A lone hub works four rings in this fixture. The game widens the
	# region with the planet; widen it here to reach the band.
	crew.rings = maxi(crew.rings, last + 1)
	var junk_cells := 0
	for cell: int in grid.cells_around(HOME, crew.rings + 3):
		var rings := int(round(home.angle_to(grid.centers[cell]) * grid.radius_m / HEX_M))
		if rings >= first and rings <= last:
			junk_cells += 1
			continue
		cells.set_junk(cell, 0.0)
		cells.set_state(cell, 1)
	var work: int = grid.cells_around(HOME, first)[-1]
	for i: int in int(c["scoopies"]):
		crew.spawn("scoopie", int(c["scoopie_tier"]), work, HOME)
	for i: int in int(c["drivers"]):
		crew.spawn("haulbug", int(c["driver_tier"]), HOME, HOME)
	var tally := func() -> Dictionary:
		var t := {"pressed": 0.0, "hauled": 0.0, "cells": 0.0, "sold": crew.cashed, "queue": crew.bales.size()}
		for u: Dictionary in crew.units:
			t["pressed"] += float(u["log"].get("bales", 0.0))
			t["hauled"] += float(u["log"].get("hauled", 0.0))
			t["cells"] += float(u["log"].get("cells", 0.0))
		return t
	crew.run_far(float(c["warm_s"]), 0.5)
	var a: Dictionary = tally.call()
	var idle := {"scoopie": 0.0, "haulbug": 0.0}
	var left := float(c["measure_s"])
	var queue_s := 0.0
	while left > 0.0:
		crew.run_far(2.0, 0.5)
		left -= 2.0
		queue_s += crew.bales.size() * 2.0
		for u: Dictionary in crew.units:
			if str(u["mode"]) == "idle":
				idle[str(u["type"])] += 2.0
	var b: Dictionary = tally.call()
	var minutes := float(c["measure_s"]) / 60.0
	var dirty := 0
	for cell: int in grid.cells_around(HOME, crew.rings + 3):
		dirty += 1 if cells.is_dirty(cell) else 0
	var value := 0.0
	for bale: Dictionary in crew.bales:
		value += float(bale["value"])
	var out := c.duplicate()
	out.merge({
		"metres": (first + 0.5) * HEX_M, "junk_cells": junk_cells, "dirty_left": dirty,
		"pressed_min": (b["pressed"] - a["pressed"]) / minutes,
		"hauled_min": (b["hauled"] - a["hauled"]) / minutes,
		"sold_min": (b["sold"] - a["sold"]) / minutes,
		"cells_hour": (b["cells"] - a["cells"]) / minutes * 60.0,
		"queue_start": a["queue"], "queue_end": b["queue"],
		"queue_growth_min": (float(b["queue"]) - float(a["queue"])) / minutes,
		"queue_avg": queue_s / float(c["measure_s"]),
		"bale_value": value / maxf(crew.bales.size(), 1.0),
		"idle_scoopie": float(idle["scoopie"]) / maxf(float(c["measure_s"]) * int(c["scoopies"]), 1.0),
		"idle_driver": float(idle["haulbug"]) / maxf(float(c["measure_s"]) * int(c["drivers"]), 1.0),
		"rings": crew.rings,
	}, true)
	crew.queue_free()
	return out

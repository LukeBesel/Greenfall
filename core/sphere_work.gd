class_name SphereWork
extends RefCounted
## [orbC] Robots' work on a round planet, per hub region and by cell id: the region's cells, how
## much junk a cell holds, and the one way a cell's junk is written (write_cell). Far crews
## (robots/sphere/sphere_crew.gd) use it every tick. catch_up() turns play time a crew worked
## unwatched on ANOTHER planet into cleaned cells when Lumi lands there (systems/remote_progress.gd).
## Nothing here reads the system clock: time with the game closed never counts (owner item 110).
##
## A globe cell holds UNITS_PER_CELL units of junk when untouched: SphereField.FULL_PIECES pieces
## at CrewRate's ~0.9 units per piece.

const UNITS_PER_CELL: float = SphereField.FULL_PIECES * 0.9
## A lake hex's floating junk (SphereField.FLOAT_PIECES floaters): Skimmers' work.
const UNITS_PER_WATER_CELL: float = SphereField.FLOAT_PIECES * 0.9
## Hub region on Verdance (163,842 cells, 10 hubs): 16 rings, ~820 cells, ~280 m across. Other
## planets scale it with their area per hub (region_rings), since planets differ in size and hub
## count (docs/DECISIONS.md "Planets differ in size"). Hex size stays 10 m everywhere, so
## UNITS_PER_CELL and the per-robot rates do not change; bigger planets go faster only through
## their bots and tools (Economy stats, which CrewRate.unit_rate reads).
const REGION_RINGS: int = 16
const REF_CELLS_PER_HUB: float = 163842.0 / 10.0
## A planet's hub count: data/planets.json `globe` (GlobeSpec).
static func hub_count(planet_id: String) -> int:
	return int(GlobeSpec.of(planet_id)["hub_count"])


## Rings of a hub region on a planet of `cell_count` cells with `hubs` hubs: the region keeps the
## same share of each hub's ground as on Verdance, so its radius grows with sqrt(area per hub).
static func region_rings(cell_count: int, hubs: int) -> int:
	var per_hub: float = float(cell_count) / float(maxi(hubs, 1))
	return maxi(4, roundi(REGION_RINGS * sqrt(per_hub / REF_CELLS_PER_HUB)))


## region_rings for a planet id on this grid.
static func rings_for(grid: SphereGrid, planet_id: String) -> int:
	return region_rings(grid.cell_count(), hub_count(planet_id))


## Cells of the hub region, in ring order (nearest the hub first), water excluded.
static func region(grid: SphereGrid, cells: SphereCells, hub: int, rings: int = REGION_RINGS) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c: int in grid.cells_around(hub, rings):
		if cells.state[c] != 5:
			out.append(c)
	return out


## The hub region's lake cells (Skimmers' ground), nearest the hub first.
static func region_water(grid: SphereGrid, cells: SphereCells, hub: int, rings: int = REGION_RINGS) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c: int in grid.cells_around(hub, rings):
		if cells.state[c] == 5:
			out.append(c)
	return out


static func _dirty(cells: SphereCells, c: int) -> bool:
	return cells.is_dirty(c) or (cells.state[c] == 5 and cells.junk[c] > SphereCells.CLEAN_LEFT)


static func _upc(cells: SphereCells, c: int) -> float:
	return UNITS_PER_WATER_CELL if cells.state[c] == 5 else UNITS_PER_CELL


## Junk units left in a list of cells (land, or a lake's floaters).
static func units_left(cells: SphereCells, list: PackedInt32Array) -> float:
	var u: float = 0.0
	for c: int in list:
		if _dirty(cells, c):
			u += cells.junk[c] * _upc(cells, c)
	return u


## Write a cell's remaining junk (0..1) everywhere it lives: SphereCells (ground texture, far
## shell), and the SphereField ledger, removing pieces if the cell is materialized. Returns the
## removed piece ids (callers with a junk view hide them).
static func write_cell(cells: SphereCells, field: SphereField, c: int, left: float) -> PackedInt32Array:
	var gone := PackedInt32Array()
	left = clampf(left, 0.0, 1.0)
	if SphereCells.clean_left(left):  # [v2feel] the shared clean rule (95% cleared sweeps the rest)
		left = 0.0  # SphereCells.is_dirty's threshold: a crumb is a clean cell
	if field != null and field.materialized[c] == 1:
		var was_clean: bool = field.hex_clean[c] == 1
		gone = field.reduce_to(c, left)
		# HexField counts every flip. The globe tracks land only, just as in
		# SphereCrew's visible piece work and when rebuilding a saved field.
		if not was_clean and field.hex_clean[c] == 1 and (field.hex_water[c] == 1 or field.hex_hub[c] == 1):
			field.cleaned_count -= 1
		var real_left: float = 1.0 - field.removed_fraction(c) if field.hex_clean[c] == 0 else 0.0
		cells.set_junk(c, real_left if left > 0.0 else 0.0)
	else:
		cells.set_junk(c, left)
		if field != null and field.materialized[c] == 0:
			field.hex_left[c] = cells.junk[c]
			field.hex_total[c] = 1.0
	if (left <= 0.0 or not cells.is_dirty(c)) and cells.state[c] == 0:
		cells.set_state(c, 1)
	sync_clean(cells, field, c)
	return gone


## The one rule for "this hex is now clean" in the ledger, the same one SphereField uses when a
## save loads: not dirty any more (land junk <= SphereCells.CLEAN_LEFT, or a lake's floaters gone) -> hex_clean, and
## counted in cleaned_count unless it is hub ground or a lake. Returns true if it just turned clean.
## Keeps the live count identical to the count after a reload.
static func sync_clean(cells: SphereCells, field: SphereField, c: int) -> bool:
	if field == null or field.hex_clean[c] == 1 or field.cell_dirty(c):
		return false
	field.hex_clean[c] = 1
	if field.hex_hub[c] == 0 and field.hex_water[c] == 0:
		field.cleaned_count += 1
	field.clear_junk_landmark(c)  # Codex audit #11: stoves, barrels... go with the junk
	return true


## Take `units` of junk from the region, nearest dirty cell first. Returns {units, cells (cleaned
## fully), touched (PackedInt32Array), pieces (removed piece ids)}.
static func take_units(cells: SphereCells, field: SphereField, list: PackedInt32Array, units: float) -> Dictionary:
	# A packed array read from a Dictionary is a value. Build each list locally before storing it.
	var touched := PackedInt32Array()
	var pieces := PackedInt32Array()
	var cleaned: int = 0
	var budget: float = units
	for c: int in list:
		if budget <= 1e-6:
			break
		if not _dirty(cells, c):
			continue
		var upc: float = _upc(cells, c)
		var have: float = cells.junk[c] * upc
		var take: float = minf(have, budget)
		budget -= take
		var left: float = (have - take) / upc
		pieces.append_array(write_cell(cells, field, c, left))
		touched.append(c)
		if not _dirty(cells, c):
			cleaned += 1
	return {"units": units - budget, "cells": cleaned, "touched": touched, "pieces": pieces}


## A planet's crews catch up on `play_s` seconds of play they worked unwatched, at `pace` of the
## full rate. `hubs` = [{cell, robots: [{type, tier}], rings?}]; rings default to the planet's
## region size (rings_for). Each hub's fleet bales CrewRate.fleet_work() over its own region's junk
## and the region's cells are cleaned by those units. Returns {seconds, units, cubes,
## waiting_value, cells, cleaned_land (newly clean land IDs), pieces, hubs (per-hub results)}.
## Does NOT add currency.
static func catch_up(grid: SphereGrid, cells: SphereCells, field: SphereField, hubs: Array, play_s: float, planet_id: String = "verdance", pace: float = 1.0) -> Dictionary:
	var def_rings: int = rings_for(grid, planet_id)
	var cleaned_land := PackedInt32Array()
	var pieces := PackedInt32Array()
	var total: Dictionary = {"seconds": maxf(play_s, 0.0), "units": 0.0, "cubes": 0.0, "waiting_value": 0.0,
		"cells": 0, "hubs": []}
	for h: Dictionary in hubs:
		var rings: int = int(h.get("rings", def_rings))
		var list: PackedInt32Array = h["land_cells"] if h.has("land_cells") else region(grid, cells, int(h["cell"]), rings)
		var sp: Array = split_roles(h.get("robots", []))
		var land: Array = sp[0]
		var skim: Array = sp[1]
		var res: Dictionary = CrewRate.fleet_work(land, play_s, units_left(cells, list), pace)
		var took: Dictionary = take_units(cells, field, list, float(res["units"]))
		pieces.append_array(took["pieces"])
		for c: int in took["touched"]:
			if not cells.is_dirty(c):
				cleaned_land.append(c)
		if not skim.is_empty():
			var wl: PackedInt32Array = region_water(grid, cells, int(h["cell"]), rings)
			var wres: Dictionary = CrewRate.fleet_work(skim, play_s, units_left(cells, wl), pace)
			var wt: Dictionary = take_units(cells, field, wl, float(wres["units"]))
			for k: String in ["units", "cubes", "waiting_value"]:
				res[k] = float(res[k]) + float(wres[k])
			took["cells"] = int(took["cells"]) + int(wt["cells"])
			pieces.append_array(wt["pieces"])
		res["cells"] = took["cells"]
		res["hub"] = int(h["cell"])
		for k: String in ["units", "cubes", "waiting_value"]:
			total[k] = float(total[k]) + float(res[k])
		total["cells"] = int(total["cells"]) + int(took["cells"])
		(total["hubs"] as Array).append(res)
	total["cleaned_land"] = cleaned_land
	total["pieces"] = pieces
	return total


## Skimmers work a region's lakes, everyone else its land: same maths, own junk caps. Haulers serve
## both. Returns [land robots, lake robots].
static func split_roles(robots: Array) -> Array:
	var land: Array = []
	var skim: Array = []
	for r: Dictionary in robots:
		var role := SphereRobotKinds.role_of(str(r.get("type", "")), str(r.get("role", "")))
		if role == "skim":
			skim.append(r)
		else:
			land.append(r)
			if role == "haul":
				skim.append(r)
	return [land, skim]


## [away] How many points clean_steps keeps per hub.
const STEPS: int = 10


## [away] The land units a crew must take from its region `list` (nearest the hub first, as
## take_units does) before each tenth of the region's dirty cells that count for the planet %
## (`counts`: cell -> bool) has turned clean: STEPS budgets, the i-th one cleaning
## ceil(dirty x (i + 1) / STEPS) of them. A cell turns clean at CLEAN_LEFT left (write_cell), so
## half-scooped cells near the hub go first and cheap. [] when none is dirty.
static func clean_steps(cells: SphereCells, list: PackedInt32Array, counts: Callable) -> Array:
	return land_summary(cells, list, counts)["steps"]


## Follow take_units' actual order. Each run stores the zero-based index of
## a counted cell and the cumulative budget at which it becomes clean.
## Untouched neighbours need another full cell's work each. Partly cleared
## cells and work outside the survey can change that interval.
static func land_summary(cells: SphereCells, list: PackedInt32Array, counts: Callable) -> Dictionary:
	var flips := PackedFloat32Array()
	var runs := []
	var last := 0.0
	var counted := 0.0
	var cum: float = 0.0
	for c: int in list:
		if not cells.is_dirty(c):
			continue
		var have := cells.junk[c] * UNITS_PER_CELL
		if counts.call(c):
			var threshold := cum + maxf(0.0, have - SphereCells.CLEAN_LEFT * UNITS_PER_CELL)
			if flips.is_empty() or absf(threshold - last - UNITS_PER_CELL) > 0.000001:
				runs.append(flips.size())
				runs.append(threshold)
			last = threshold
			flips.append(threshold)
			counted += have
		cum += have
	var steps := []
	if not flips.is_empty():
		for i: int in STEPS:
			steps.append(snappedf(flips[step_cells(flips.size(), i) - 1], 0.01))
	return {"land_units": cum, "dirty": flips.size(), "dirty_units": counted, "steps": steps, "runs": runs}


## Counted cells clean at clean_steps' i-th budget.
static func step_cells(dirty: int, i: int) -> int:
	return clampi(ceili(float(dirty) * float(i + 1) / float(STEPS)), 1, dirty)


## [away] Counted cells a crew has cleaned after taking `units` from its region: clean_steps'
## budgets, straight lines between them. Without steps (an older save): in proportion to the dirty
## cells' junk. Never more than `dirty`.
static func cells_for_units(units: float, dirty: int, dirty_units: float, steps: Array) -> float:
	if dirty <= 0 or units <= 0.0:
		return 0.0
	if steps.size() != STEPS:
		return float(dirty) * minf(1.0, units / dirty_units) if dirty_units > 0.0 else 0.0
	var u0: float = 0.0
	var c0: float = 0.0
	for i: int in STEPS:
		var u1: float = float(steps[i])
		var c1: float = float(step_cells(dirty, i))
		if units < u1:
			return c0 + (c1 - c0) * (units - u0) / maxf(u1 - u0, 0.000001)
		u0 = u1
		c0 = c1
	return float(dirty)


## Each hub finishes whole cells independently. An old save has at most
## ten samples, so round down its interpolation before adding another hub.
static func completed_cells(h: Dictionary, units: float) -> int:
	var dirty := int(h.get("dirty", 0))
	if units <= 0.0 or dirty <= 0:
		return 0
	var runs: Array = h.get("runs", []) if h.get("runs") is Array else []
	if runs.is_empty() or runs.size() % 2 != 0:
		return floori(cells_for_units(units, dirty, float(h.get("dirty_units", 0.0)),
				h.get("steps", []) if h.get("steps") is Array else []))
	var done := 0
	for i: int in range(0, runs.size(), 2):
		var start := int(runs[i])
		var left := units - float(runs[i + 1])
		if left < 0.0:
			return mini(done, start)
		done = start + 1 + floori(left / UNITS_PER_CELL)
	return mini(done, dirty)


## [away] catch_up()'s maths on a planet that is not loaded: no grid, no cells, only the numbers its
## save keeps per hub (OrbitCrews.region_summary). `hubs` = [{cell, robots, land_units, water_units,
## dirty, dirty_units, steps, runs}]: the crew region's land and lake junk, and its dirty cells that count
## for the planet % with their junk and clean_steps. Returns {seconds, units, cubes, waiting_value,
## cells (whole counted cells cleaned)}. Pure.
static func estimate(hubs: Array, play_s: float, pace: float = 1.0) -> Dictionary:
	var total: Dictionary = {"seconds": maxf(play_s, 0.0), "units": 0.0, "cubes": 0.0, "waiting_value": 0.0, "cells": 0.0}
	for h: Dictionary in hubs:
		var sp: Array = split_roles(h.get("robots", []))
		var res: Dictionary = CrewRate.fleet_work(sp[0], play_s, float(h.get("land_units", 0.0)), pace)
		total["cells"] = float(total["cells"]) + completed_cells(h, float(res["units"]))
		if not (sp[1] as Array).is_empty():
			var wres: Dictionary = CrewRate.fleet_work(sp[1], play_s, float(h.get("water_units", 0.0)), pace)
			for k: String in ["units", "cubes", "waiting_value"]:
				res[k] = float(res[k]) + float(wres[k])
		for k: String in ["units", "cubes", "waiting_value"]:
			total[k] = float(total[k]) + float(res[k])
	return total

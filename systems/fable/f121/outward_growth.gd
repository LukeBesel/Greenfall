extends RefCounted
## [F121] What SiteManager.grow() reaches, as a rule that can be checked: the green that spreads
## outward from a yard whose own survey is more than half clean. Domain code only, not wired in.
##
## The game's rule (planet/sites/site_manager.gd grow): a built yard's reach grows by
## GROW_M_PER_MIN x thrive metres a minute up to GROW_MAX_M past the survey, and a dirty land hex
## that the reach passes, and that is in no yard's survey, is restored without work.
##
## Two things differ between that rule and what grow() does on the real globe (docs/fable/F121.md):
## 1. grow() only looks when the reach crosses an 8 m line, and then only at the hexes between the
##    reach one call ago and the reach now. A call adds about 0.2 m, so it sweeps a 0.2 m sliver
##    every 8 m and misses the rest: `swept()` below is the whole band since the last look.
## 2. "In no yard's survey" does not know about sections. The two Bellford banks reach past the
##    home survey, so the reach restores bank hexes, the East Bank's before the bridge is repaired.
##    `protected` below is the set a caller wants left alone (the banks).

## Dirty land hexes between two reaches of the yard at `pad_cell`, that no survey owns and that are
## not protected. r_in: the survey's own radius in metres (SiteManager: REGION_RINGS x 17.3).
static func swept(grid: SphereGrid, cells: SphereCells, pad_cell: int, r_in: float, from_m: float, to_m: float,
		owned: Dictionary, protected: Dictionary = {}) -> PackedInt32Array:
	var out := PackedInt32Array()
	if to_m <= from_m:
		return out
	# One distance decides the band (from <= d < to), so bands that meet never share a hex and
	# never leave one out. cells_within is only the shortlist, asked a hex wider.
	for c: int in grid.cells_within(grid.centers[pad_cell], r_in + to_m + GlobeSpec.HEX_M, pad_cell):
		if owned.has(c) or protected.has(c) or cells.state[c] == 5 or not cells.is_dirty(c):
			continue
		var d: float = grid.distance_m(c, pad_cell)
		if d < r_in + from_m or d >= r_in + to_m:
			continue
		out.append(c)
	return out


## The reach after `seconds` at a steady thrive (0..1), as grow() adds it up.
static func reach_after(seconds: float, thrive: float, start_m: float = 0.0) -> float:
	return minf(SiteManager.GROW_MAX_M, start_m + SiteManager.GROW_M_PER_MIN * thrive * seconds / 60.0)

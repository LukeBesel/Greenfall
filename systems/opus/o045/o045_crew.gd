class_name O045Crew
extends SphereCrew
## [O045] "Closest water to its base first" for Skimmers, for the probe only. Nothing in the game
## uses it. Lucas (15 Dec, answering F114): a Skimmer serves the water closest to the base it
## spawned at; far ponds do not come first. Today the first pick from the Bay is the nearest water,
## but every later pick is the water nearest the boat, so a boat works its way out along a shore
## or across a lake while water beside its base is still free.
##
## The rule is O044's city-outward selection (F023's band rule) applied to the skim role at every
## base: after the plain search has picked, find the innermost ring round the Skimmer's own base
## with free floating junk in its region. A pick more than `band` rings outside it is swapped for
## the free water nearest the boat within the band (the crew's own search: claims, skips, the
## boat's own route). Nothing there keeps the pick. Painted water and hiring previews are untouched.

var band: int = 2
const OUTWARD_STEP_M := 17.35  # one hex ring, as region_m() counts it

var moves: int = 0


func _claim_in(from: int, hub: int, lim: float, role: String, who: String, zone: Dictionary, avoid: Dictionary = {}, bank_goal: bool = false) -> int:
	var pick := super(from, hub, lim, role, who, zone, avoid, bank_goal)
	if pick < 0 or band < 0 or role != "skim" or who == "" or not zone.is_empty() or not avoid.is_empty():
		return pick
	var free := {}
	var inner := 1 << 30
	for c: int in grid.cells_around(hub, int(lim / OUTWARD_STEP_M) + 1):
		if water_dirty(c) and grid.distance_m(c, hub) < lim and (c == pick or not _claimed.has(c)) and float(_skip.get(c, -1.0)) < _t:
			var r := roundi(grid.distance_m(c, hub) / OUTWARD_STEP_M)
			free[c] = r
			inner = mini(inner, r)
	if free.is_empty() or roundi(grid.distance_m(pick, hub) / OUTWARD_STEP_M) <= inner + band:
		return pick
	var near := {}
	for c: int in free:
		if int(free[c]) <= inner + band:
			near[c] = true
	release(pick)
	var better := super(from, hub, lim, role, who, near)
	if better >= 0:
		moves += 1
		return better
	_claimed[pick] = who
	return pick

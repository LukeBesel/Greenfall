extends RefCounted
## F217: reads a crew's waiting loads and says whether a bank is starving
## (a load nobody is coming for has waited far longer than loads usually
## do) or growing without limit (more land than leave). It also holds the
## two small rules the report proposes: an age credit for a driver's choice
## and "is this boat's bank full". It changes nothing in the crew.
##
## Not wired. Call observe() every few seconds with the game clock.

var crew: SphereCrew
var hub := -1
## A load is starving once it has waited this long and at least `ratio`
## times the median wait of the loads picked up in the window.
var starve_s := 300.0
var ratio := 4.0
var window_s := 600.0

var _first := {}                 # bale id -> clock when first seen
var _cell := {}                  # bale id -> bank cell
var _waits: Array[Vector2] = []  # (clock picked, seconds waited)
var _counts: Array[Vector2] = [] # (clock, loads waiting)
var _now := 0.0


func attach(p_crew: SphereCrew, p_hub: int) -> RefCounted:
	crew = p_crew
	hub = p_hub
	return self


func observe(now: float) -> void:
	_now = now
	var here := {}
	for b: Dictionary in crew.bales:
		if not crew.can_haul(hub, int(b["cell"])):
			continue
		var id := int(b["id"])
		here[id] = true
		if not _first.has(id):
			_first[id] = now
			_cell[id] = int(b["cell"])
	for id: int in _first.keys():
		if not here.has(id):
			_waits.append(Vector2(now, now - float(_first[id])))
			_first.erase(id)
			_cell.erase(id)
	_counts.append(Vector2(now, float(here.size())))
	while _counts.size() > 2 and _counts[1].x < now - window_s:
		_counts.remove_at(0)
	while not _waits.is_empty() and _waits[0].x < now - window_s:
		_waits.remove_at(0)


func waiting() -> int:
	return _first.size()


func median_wait() -> float:
	if _waits.is_empty():
		return 0.0
	var w: Array[float] = []
	for v: Vector2 in _waits:
		w.append(v.y)
	w.sort()
	return w[w.size() / 2]


## Loads nobody has claimed that have waited past the rule above, oldest first:
## [{id, cell, waited_s}].
func starving() -> Array[Dictionary]:
	var limit := maxf(starve_s, ratio * median_wait())
	var out: Array[Dictionary] = []
	for b: Dictionary in crew.bales:
		var id := int(b["id"])
		if not _first.has(id) or str(b.get("claimed", "")) != "":
			continue
		var waited := _now - float(_first[id])
		if waited >= limit:
			out.append({"id": id, "cell": int(_cell[id]), "waited_s": waited})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["waited_s"]) > float(b["waited_s"]))
	return out


## Loads a minute the waiting pile changed by over the window (least squares).
func growth_per_min() -> float:
	var n := _counts.size()
	if n < 3 or _counts[-1].x - _counts[0].x < 60.0:
		return 0.0
	var mx := 0.0
	var my := 0.0
	for v: Vector2 in _counts:
		mx += v.x
		my += v.y
	mx /= n
	my /= n
	var sxy := 0.0
	var sxx := 0.0
	for v: Vector2 in _counts:
		sxy += (v.x - mx) * (v.y - my)
		sxx += (v.x - mx) * (v.x - mx)
	return sxy / sxx * 60.0 if sxx > 0.0 else 0.0


## "full" (a load already shares a spot with another), "starving", "growing"
## (at least `floor_loads` wait and the pile rose by `grow_min` loads a minute
## over a full window) or "ok". The first that applies.
func state(grow_min: float = 0.5, floor_loads: int = 12) -> String:
	if shared(crew) > 0:
		return "full"
	if not starving().is_empty():
		return "starving"
	if waiting() >= floor_loads and _counts.size() >= 3 and _counts[-1].x - _counts[0].x >= window_s * 0.9 \
			and growth_per_min() >= grow_min:
		return "growing"
	return "ok"


## Loads lying within half a metre of an earlier one.
static func shared(p_crew: SphereCrew) -> int:
	var n := 0
	var seen := {}
	for b: Dictionary in p_crew.bales:
		var d: Vector3 = b.get("dir", p_crew.grid.centers[int(b["cell"])])
		var key := Vector3i((d * p_crew.surface.radius * 2.0).round())
		if seen.has(key):
			n += 1
		seen[key] = true
	return n


# --- The two proposed rules ----------------------------------------------------------------

## Metres to take off a driver's score for a waiting load: one step for every
## load pressed after it, up to `cap_m`. Uses the crew's own running load
## number, which Continue keeps in order.
static func age_credit(newest_id: int, bale_id: int, step_m: float = 1.0, cap_m: float = 60.0) -> float:
	return minf(float(maxi(newest_id - bale_id, 0)) * step_m, cap_m)


## True when a boat over `source` has no free spot left on its bank
## (`limit` 0), or when `limit` loads already lie on that bank.
static func bank_full(p_crew: SphereCrew, source: int, p_hub: int, limit: int = 0) -> bool:
	var anchor: Vector3 = p_crew._shore_of(source, p_hub)
	if limit > 0:
		var around := p_crew.grid.cells_around(p_crew.grid.cell_at(anchor), 2)
		var n := 0
		for b: Dictionary in p_crew.bales:
			if int(b["cell"]) in around:
				n += 1
				if n >= limit:
					return true
		return false
	return p_crew._shore_slot(source, p_hub).is_equal_approx(anchor)

extends RefCounted
## F107 prototype, not wired into the game. Who answers a newly painted
## cleaning order, and when.
##
## On the base every cleaner of the hub is called the moment paint is added:
## each drops the tile it holds, started or not, and the first in the roster
## to think takes the order. The rest search again and mostly walk back to
## the tile they dropped. This picks the answerers instead, one per new tile
## at most:
##
## - a cleaner that has only claimed a tile (driving, "go") or stands idle
##   answers at once;
## - a cleaner that has started a tile ("work", its current load) finishes
##   it first when that takes no longer than `finish_s`, else it leaves now
##   and the started tile is listed in `stranded` for the next free cleaner;
## - a cleaner that is unloading, baling or saying hello is left alone.
##
## The answerer is the one that reaches the tile soonest, counting the time
## it still spends on a tile it finishes first. Everyone else keeps working.
##
## Use: call before_paint() before the set_zone_cell() calls of one brush
## stroke and after_paint(new_cells) after them, in the same frame; call
## after_tick() after every crew.tick().

const Self := preload("res://systems/fable/f107/order_response.gd")

var crew: SphereCrew
## A started tile is finished first when it needs no more than this.
var finish_s := 20.0

var answered := 0
var finished_first := 0
var left_started := 0
var kept_working := 0
## Started tiles an answerer left: cell -> junk left when it went.
var stranded := {}
## Upper bound, in seconds, on answerer latency promised at the last paint.
var last_bound_s := 0.0

var _marks := {}  # roster slot -> the sweep marks it had before the paint
var _pending := {}  # roster slot -> cells it answers after its tile


func attach(p_crew: SphereCrew) -> Self:
	crew = p_crew
	return self


# --- Pure choices ----------------------------------------------------------------------------------

## "free" between tiles, "claim" driving to a tile it has not touched, "load"
## on a tile it has started, "busy" otherwise (unloading, baling, hello).
static func state_of(c: SphereCrew, u: Dictionary) -> String:
	if str(u["role"]) != "clean":
		return "busy"
	match str(u["mode"]):
		"idle":
			return "free" if (u["carry"] as Array).is_empty() else "busy"
		"go":
			return "claim"
		"work":
			return "load"
	return "busy"


## Seconds until `u` is done with the tile it has started.
static func finish_time_s(c: SphereCrew, u: Dictionary) -> float:
	var job := int(u["job"])
	if job < 0:
		return 0.0
	return c.junk_left(job) * c.units_per(job) / maxf(CrewRate.unit_rate(str(u["type"]), int(u["tier"])), 0.001)


static func travel_s(c: SphereCrew, u: Dictionary, cell: int) -> float:
	var from := c.unit_cell(u)
	if str(u["mode"]) == "work" and int(u["job"]) >= 0:
		from = int(u["job"])
	return c.grid.distance_m(from, cell) / maxf(float((u["rec"] as Dictionary).get("speed", 1.6)), 0.1)


## One answer per cell: [{cell, unit, state, wait_s, eta_s}], soonest first.
## `wait_s` is the time before the cleaner turns toward the order: 0, or the
## rest of a tile it finishes first.
static func plan(c: SphereCrew, hub: int, new_cells: Array, p_finish_s: float) -> Array:
	var taken := {}
	var out: Array = []
	var cells_left: Array = []
	for cell: int in new_cells:
		if c.cells.is_dirty(cell) and not c._claimed.has(cell):
			cells_left.append(cell)
	var limit := c.zone_count("clean", hub)
	while not cells_left.is_empty() and (limit <= 0 or out.size() < limit):
		var best := {}
		for u: Dictionary in c.units:
			if int(u["hub"]) != hub or taken.has(int(u["slot"])):
				continue
			var st := state_of(c, u)
			if st == "busy" or float(u["hopper"]) >= c._capacity(u):
				continue
			var wait := 0.0
			if st == "load":
				var rest := finish_time_s(c, u)
				if rest <= p_finish_s:
					wait = rest
			for cell: int in cells_left:
				var eta := wait + travel_s(c, u, cell)
				if best.is_empty() or eta < float(best["eta_s"]) - 0.001 or (absf(eta - float(best["eta_s"])) <= 0.001 and int(u["slot"]) < int((best["unit"] as Dictionary)["slot"])):
					best = {"cell": cell, "unit": u, "state": st, "wait_s": wait, "eta_s": eta}
		if best.is_empty():
			break
		taken[int((best["unit"] as Dictionary)["slot"])] = true
		cells_left.erase(int(best["cell"]))
		out.append(best)
	return out


# --- Driving a live crew --------------------------------------------------------------------------

## Remember who was sweeping: set_zone_cell() frees every sweeper of the hub.
func before_paint() -> void:
	_marks.clear()
	for u: Dictionary in crew.units:
		var keep := {}
		for k: String in ["sweep_near", "sweep_area", "stay_at", "last_local", "return_to_orders"]:
			if u.has(k):
				keep[k] = u[k]
		_marks[int(u["slot"])] = keep


func after_paint(new_cells: Array) -> Array:
	var hubs := {}
	for u: Dictionary in crew.units:
		if str(u["role"]) == "clean":
			hubs[int(u["hub"])] = true
	var all: Array = []
	last_bound_s = 0.0
	for hub: int in hubs:
		var mine: Array = []
		for cell: int in new_cells:
			if crew.zone_for("clean", hub).has(cell):
				mine.append(cell)
		if mine.is_empty():
			continue
		var answers := plan(crew, hub, mine, finish_s)
		var chosen := {}
		for a: Dictionary in answers:
			chosen[int((a["unit"] as Dictionary)["slot"])] = a
			last_bound_s = maxf(last_bound_s, float(a["wait_s"]))
		for u: Dictionary in crew.units:
			if str(u["role"]) != "clean" or int(u["hub"]) != hub:
				continue
			var slot := int(u["slot"])
			if chosen.has(slot):
				_answer(u, chosen[slot])
			else:
				# Not picked: it keeps its tile and its sweep. Marked as
				# already called so the crew's next assignment leaves it be.
				for k: String in _marks.get(slot, {}):
					u[k] = _marks[slot][k]
				u["called"] = true
				kept_working += 1
		all.append_array(answers)
	# The crew answers a stroke by its added cells; they are answered here.
	crew._paint_added.erase("clean")
	_marks.clear()
	return all


func _answer(u: Dictionary, a: Dictionary) -> void:
	answered += 1
	u["called"] = true
	if str(a["state"]) == "load" and float(a["wait_s"]) > 0.0:
		_pending[int(u["slot"])] = int(a["cell"])
		finished_first += 1
		return
	if str(a["state"]) == "load":
		left_started += 1
		stranded[int(u["job"])] = crew.junk_left(int(u["job"]))
	_go(u, int(a["cell"]))


func _go(u: Dictionary, cell: int) -> void:
	if crew._claimed.has(cell) or not crew.cells.is_dirty(cell):
		return  # taken or cleaned meanwhile: the crew's own search goes on
	if int(u["job"]) >= 0:
		crew._drop_job(u)
	crew._leave_patch(u)
	crew._claimed[cell] = u["name"]
	u["job"] = cell
	u["idle"] = ""
	crew._route_to(u, cell, "go")


func after_tick() -> void:
	for slot: int in _pending.keys():
		var u: Dictionary = crew.units[slot]
		if str(u["mode"]) == "work":
			continue
		var cell := int(_pending[slot])
		_pending.erase(slot)
		if str(u["mode"]) in ["idle", "go"] and float(u["hopper"]) < crew._capacity(u):
			_go(u, cell)
	for cell: int in stranded.keys():
		if not crew.cells.is_dirty(cell) or crew._claimed.has(cell):
			stranded.erase(cell)

extends RefCounted
## [F110] PROTOTYPE, not wired into the game. Driven from outside the crew: call after_tick()
## after SphereCrew.tick().
##
## A painted order on Bellford's far bank cannot be reached while the bridge is down; the crew
## rightly cleans what it can reach instead. When the bridge is repaired nothing tells the crew:
## each cleaner finishes the tile it is on (up to a whole tile, about two and a half minutes for a
## Mk I) before it looks at the order again. A NEW painted order, by contrast, calls every cleaner
## off its tile at once (SphereCrew._assign_zones / _answer_call).
##
## On the tick the bridge flag turns true, this treats the open order as newly callable:
##   "all"   every called cleaner not already on the order answers as it would a new order
##           (its tile is dropped, its hopper kept) - the game's own "work here first means now";
##   "free"  only cleaners that have not started their tile (driving or idle) are turned; one
##           that is working finishes first.
## It also forgets what the crew cached while the bank was closed (empty searches, the retry
## clock, skipped tiles of the order), so an idle crew looks again on this tick and not at its
## next retry. It runs once per repair: no polling, no repeated searches.
##
## Waiting without a loop. While the bridge is down and the only open paint is on the far bank, an
## idle cleaner searches again every 0.6 to 1.0 s (up to three floods of the region each time, and
## the crew's memory of an empty search is not used while a painted order exists). park_s > 0
## stretches that retry to park_s for cleaners that have just found nothing; the repair, any new
## paint and any change to the zone wake them on the same tick. Other new work on the near bank is
## then noticed after at most park_s.
## It uses the crew's own _answer_call and records only. Nothing is saved.

var crew: SphereCrew
var mode: String = "all"
var park_s: float = 10.0
var recalls: int = 0
var parked: int = 0  # times a retry was stretched
var _zone_size: int = -1
var repairs_seen: int = 0
var _was_fixed: bool = false


func attach(p_crew: SphereCrew) -> RefCounted:
	crew = p_crew
	_was_fixed = Bellford.bridge_fixed()
	return self


## Open, unclaimed order tiles that the repair has just made reachable for the home crew.
static func newly_reachable(c: SphereCrew) -> Dictionary:
	var out: Dictionary = {}
	if c.crossing == null:
		return out
	var zone: Dictionary = c.zone_for("clean", c.hub_cell)
	for cell: int in zone:
		if c.crossing.east.has(cell) and c.cells.is_dirty(cell) and not c._claimed.has(cell):
			out[cell] = true
	return out


## True while the bridge is down and every open painted tile of the home crew is on the far bank.
static func order_out_of_reach(c: SphereCrew) -> bool:
	if c.crossing == null or Bellford.bridge_fixed():
		return false
	var any: bool = false
	var zone: Dictionary = c.zone_for("clean", c.hub_cell)
	for cell: int in zone:
		if not c.cells.is_dirty(cell):
			continue
		if not c.crossing.east.has(cell):
			return false
		any = true
	return any


func _park_or_wake() -> void:
	var zone: Dictionary = crew.zone_for("clean", crew.hub_cell)
	var changed: bool = zone.size() != _zone_size
	_zone_size = zone.size()
	var wait: bool = park_s > 0.0 and order_out_of_reach(crew)
	for u: Dictionary in crew.units:
		if str(u["role"]) != "clean" or int(u["hub"]) != crew.hub_cell or int(u["job"]) >= 0 or str(u["mode"]) != "idle":
			continue
		if changed:
			if u.has("f110_until"):
				u.erase("f110_until")
				u["rescan"] = 0.0
			continue
		if not wait:
			u.erase("f110_until")
			continue
		if crew._t < float(u.get("f110_until", -1.0)) - 0.01:
			continue  # parked: its long retry is still running
		# It has just searched and found nothing (a fresh retry of 0.6 to 1.0 s): stretch it.
		if str(u["idle"]) != "" and float(u["rescan"]) > 0.0 and float(u["rescan"]) <= 1.0:
			u["rescan"] = park_s
			u["f110_until"] = crew._t + park_s
			parked += 1


func after_tick() -> void:
	var fixed: bool = Bellford.bridge_fixed()
	if fixed == _was_fixed:
		_park_or_wake()
		return
	_was_fixed = fixed
	if not fixed or crew.crossing == null:
		return
	repairs_seen += 1
	var open: Dictionary = newly_reachable(crew)
	if open.is_empty():
		return
	# What the crew remembered about a closed bank.
	crew._empty_work.erase(crew.hub_cell)
	crew._home_retry = 0.0
	for cell: int in open:
		crew._skip.erase(cell)
	for u: Dictionary in crew.units:
		if u.has("f110_until"):
			u.erase("f110_until")
			u["rescan"] = 0.0
	var zone: Dictionary = crew.zone_for("clean", crew.hub_cell)
	var left: int = open.size()
	# Nearest first, so the tiles go to the cleaners that get there soonest.
	var team: Array = []
	for u: Dictionary in crew.units:
		if str(u["role"]) != "clean" or int(u["hub"]) != crew.hub_cell or not crew.is_called(u):
			continue
		if zone.has(int(u["job"])) or crew.crossing.cut_off(crew.land_cell(crew.unit_cell(u))):
			continue
		team.append(u)
	team.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da: float = crew.zone_dist_m(a, open, false)
		var db: float = crew.zone_dist_m(b, open, false)
		return da < db or (da == db and int(a["slot"]) < int(b["slot"])))
	for u: Dictionary in team:
		if left <= 0:
			break  # one cleaner per open tile: the rest keep what they are doing
		if mode == "free" and str(u["mode"]) == "work":
			continue
		crew._answer_call(u, zone)
		recalls += 1
		left -= 1

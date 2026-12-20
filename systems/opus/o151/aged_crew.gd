extends "res://systems/opus/o151/o041_crew.gd"
## O151 prototype, not wired into the game. Painted orders are served nearest-first
## (SphereCrew._free_target walks outward from the robot), so while new paint keeps
## arriving closer to the crew, an older order can wait until the player stops painting.
## This keeps nearest-first and adds one bound: once the oldest open painted tile has
## waited age_bound_s, a cleaner looking for paint searches only the tiles painted within
## age_window_s of that oldest one (that order), still nearest-first inside it.
## Built on the O041 crew (its sweep bound is what frees sweepers for paint at all).

## An order may be overtaken by newer, nearer paint for at most this long.
var age_bound_s: float = 180.0
## Tiles painted this close in time to the oldest open tile count as the same order.
var age_window_s: float = 30.0
var _painted_at: Dictionary = {}  # cell -> crew time when painted


func set_zone_cell(role: String, cell: int, on: bool) -> void:
	if role == "clean":
		if on and not _painted_at.has(cell):
			_painted_at[cell] = _t
		elif not on:
			_painted_at.erase(cell)
	super.set_zone_cell(role, cell, on)


func _claim_in(from: int, hub: int, lim: float, role: String, who: String, zone: Dictionary, avoid: Dictionary = {}, bank_goal: bool = false) -> int:
	if role == "clean" and zone.size() > 1 and not bank_goal:
		var oldest := INF
		for c: int in zone:
			if _painted_at.has(c) and not _claimed.has(c) and not avoid.has(c) and cells.is_dirty(c):
				oldest = minf(oldest, float(_painted_at[c]))
		if oldest < INF and _t - oldest >= age_bound_s:
			var due: Dictionary = {}
			for c: int in zone:
				if float(_painted_at.get(c, INF)) <= oldest + age_window_s:
					due[c] = true
			var got := super._claim_in(from, hub, lim, role, who, due, avoid, bank_goal)
			if got >= 0:
				return got
	return super._claim_in(from, hub, lim, role, who, zone, avoid, bank_goal)

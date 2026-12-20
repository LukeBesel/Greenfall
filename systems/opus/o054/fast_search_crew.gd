extends "res://systems/opus/o054/counting_crew.gd"
## O054 candidate: SphereCrew._free_target with the same visiting order and the
## same tests, minus two per-neighbour costs that grow with an empty yard:
##   - `seen` was a new Dictionary per search; here a stamped PackedInt32Array
##     reused across searches (the pattern SpherePath already uses);
##   - `grid.distance_m(j, hub) < lim` (an angle_to per neighbour) is answered
##     from a lazily filled per-(hub, lim) byte mask, written by that same
##     expression, so boundary cells compare exactly as before.
## Everything else is a line-for-line copy of the production body at 6762a03.

var _o54_seen := PackedInt32Array()
var _o54_gen := 0
var _o54_inside: Dictionary = {}  # Vector2(hub, lim) -> PackedByteArray: 0 unknown, 1 inside, 2 outside


func _o54_mask_for(hub: int, lim: float) -> PackedByteArray:
	var key := Vector2(hub, lim)
	if not _o54_inside.has(key):
		var m := PackedByteArray()
		m.resize(grid.cell_count())
		_o54_inside[key] = m
	return _o54_inside[key]


func _target_impl(from: int, hub: int, lim: float, role: String, zone: Dictionary, avoid: Dictionary, bank_goal: bool, assigning: bool) -> int:
	var key := Vector2(hub, lim)
	_o54_mask = _o54_mask_for(hub, lim)
	_o54_inside.erase(key)  # sole owner while searching: no copy-on-write per search
	var out := _scan(from, hub, lim, role, zone, avoid, bank_goal, assigning)
	_o54_inside[key] = _o54_mask
	return out


var _o54_mask := PackedByteArray()


func _scan(from: int, hub: int, lim: float, role: String, zone: Dictionary, avoid: Dictionary, bank_goal: bool, assigning: bool) -> int:
	var home := crossing != null and hub == hub_cell and role != "skim"
	var closed := home and not Bellford.bridge_fixed()
	var survey := _survey_for(hub) if role == "clean" and lim == region_m() else {}
	var share := role in ["clean", "skim"] and zone.is_empty() and avoid.is_empty() and not bank_goal \
		and not closed and lim == region_m() and (hub == hub_cell or hubs.has(hub))
	var repeatable := share and not home
	var prefer_survey := assigning and share and not survey.is_empty()
	if share and _empty_work.has(hub):
		var yard: Dictionary = _empty_work[hub]
		if float(yard["radius"]) == lim and yard.has(role):
			if float(yard[role]) > _t:
				return -1
			if repeatable and yard.has(role + "_cells") and _still_empty(yard, role, from):
				_rest_search(hub, role, lim)
				return -1
	var roads: Dictionary = {}
	var saw_water := false
	if zone.is_empty() and grid.distance_m(from, hub) >= lim and not survey.has(from) and not (home and crossing.includes(from)):
		from = hub
	# --- candidate: stamped visited set and cached region test ---
	var n := grid.cell_count()
	if _o54_seen.size() != n:
		_o54_seen.resize(n)
		_o54_seen.fill(0)
		_o54_gen = 0
	_o54_gen += 1
	if _o54_gen >= 2147483000:
		_o54_seen.fill(0)
		_o54_gen = 1
	var gen := _o54_gen
	var no_zone := zone.is_empty()
	var check_bank := home and crossing != null
	# ---
	var area := PackedInt32Array()
	_o54_seen[from] = gen
	var front := PackedInt32Array([from])
	var steps: int = 0
	var depth := 0
	var best := -1
	var cost := INF
	while not front.is_empty() and steps < 4000:
		if repeatable:
			area.append_array(front)
		var nxt := PackedInt32Array()
		for c: int in front:
			steps += 1
			if (closed and crossing.east.has(c)) or (bank_goal and cells.state[c] == 5):
				continue
			if role in ["clean", "find"] and cells.state[c] == 5:
				saw_water = true
			if (no_zone or zone.has(c)) and not avoid.has(c) and not _claimed.has(c) and float(_skip.get(c, -1.0)) < _t and wants(role, c):
				if saw_water and not roads.has(c):
					roads = haul_land(hub, c)
				if roads.is_empty() or roads.has(c) or not _local_cell(hub, c, lim, survey):
					if not bank_goal:
						if not prefer_survey or (survey.has(c) and not cells.has_flag(c, SphereCells.F_HUB)):
							return c
						if best < 0:
							if HubPlan.next_site(planet_id) >= 0:
								return c
							best = c
					elif not cells.has_flag(c, SphereCells.F_HUB):
						var score := float(depth) + 3.0 * junk_left(c)
						if score < cost or (score == cost and blocked.has(best) and not blocked.has(c)):
							best = c
							cost = score
			var base := c * SphereGrid.MAX_N
			for k: int in grid.nbr_count[c]:
				var j: int = grid.nbr[base + k]
				if _o54_seen[j] == gen:
					continue
				_o54_seen[j] = gen
				var m := _o54_mask[j]
				if m == 0:
					m = 1 if grid.distance_m(j, hub) < lim else 2
					_o54_mask[j] = m
				if m == 1 or survey.has(j) or zone.has(j) or (check_bank and crossing.includes(j)):
					nxt.append(j)
		front = nxt
		depth += 1
		if depth >= cost:
			break
	if best < 0 and share and front.is_empty():
		_rest_search(hub, role, lim)
		if repeatable:
			_empty_work[hub][role + "_cells"] = area
	return best

extends SphereCrew
## [O239 copy] Verbatim from opus/O041-6762a034 @ 40635e0 except paths (and no class_name), so
## the O239 suite runs on 6762a034 without O041 integrated.
## O041 prototype, not wired into the game. SphereCrew with the fixes of
## docs/opus/O041.md applied as overrides, so tests can run the same seed on
## both. The production diff is in the report; these copies follow it.
##  1. _find_job: a sweep that ends inside _find_job runs _assign_zones(); when
##     that call pins the robot to a single painted tile (order() claims it and
##     sets u.job), keep that job. The base code went on to claim_dirty() and
##     overwrote u.job, leaving the tile claimed by nobody's job for good.
##  2. _claim_beside: a cleaner sweeping unpainted ground beside a patch leaves
##     for open paint after sweep_bound_s (default 90 s) plus the tile it is on,
##     and owes that ground: owed cells are served before new sweeps and before
##     ordinary work once no paint is open, so no area is abandoned.

## A cleaner sweeping unpainted ground beside a painted patch answers open
## paint elsewhere after at most this long (plus the tile it is on).
var sweep_bound_s: float = 90.0
## Ground beside a patch that a bounded sweeper left for paint: hub -> {cell: true}.
var _owed: Dictionary = {}


func _find_job(u: Dictionary) -> bool:
	_first_jobs.erase(u.slot)
	var role: String = u["role"]
	var here: int = unit_cell(u)
	# Failed routes hide a job from the whole crew. A home robot stranded
	# across the broken bridge must wait with its load before trying any.
	if crossing and role != "skim" and int(u["hub"]) == hub_cell and crossing.cut_off(land_cell(here)):
		u["idle"] = "no path"
		return false
	if role == "haul":
		if u["type"] == "multibot" and float(u["hopper"]) > 0.0:
			_drop_bale(u)  # a partial load from its previous job
		return _find_haul(u, here)
	# A saved Multibot may have changed jobs with cargo on board. Deliver that
	# load once before resuming its assigned work, without claiming new bales.
	if not (u["carry"] as Array).is_empty():
		return _deliver_load(u)
	if role in ["clean", "skim"] and float(u["hopper"]) >= _capacity(u):
		_drop_bale(u)
	if role == "water" and float(u.get("water", _tank(u))) < WATER_PER_CELL:
		return _go_refill(u, here)
	if role == "plant" and spend_seeds and not GameState.can_afford("seeds", BigNum.from_float(1.0)):
		u["idle"] = "out of seeds"
		return false
	var c := -1
	if role == "clean" and (u.has("sweep_near") or u.has("stay_at")):
		c = _claim_beside(u, here)
		if c < 0 and _assign_dirty:
			# Its sweep just ended. Let the painted zones call it before it
			# claims, or it starts toward unpainted ground for one beat.
			_assign_zones()
			if int(u["job"]) >= 0:
				return true  # a single pinned tile called it: order() routed and claimed it
	if c < 0 and role == "clean" and _owed.has(int(u["hub"])) and not (is_called(u) and _open_paint(zone_for("clean", int(u["hub"])))):
		var debt := _owed_cells(int(u["hub"]))
		if not debt.is_empty():
			c = _claim_in(here, int(u["hub"]), region_m(), "clean", str(u["name"]), debt)
	if c < 0:
		c = claim_dirty(here, int(u["hub"]), rings, role, str(u["name"]), is_called(u))
	if c < 0:
		if role in ["clean", "skim"] and float(u["hopper"]) > 0.0:
			_drop_bale(u)  # nothing left: bale what it has so the haulers can take it
		# Between cleaning jobs a Multibot can take a load to its own scale.
		# Keep the assignment so a new sweep takes priority after delivery.
		if role == "clean" and u["type"] == "multibot" and not bales.is_empty() and _find_haul(u, here):
			return true
		u["idle"] = {"clean": "zone clean", "plant": "nothing to plant", "water": "nothing to water", "skim": "no lake junk"}.get(role, "idle")
		if role == "clean" and _island_junk(int(u["hub"])):
			u["idle"] = "islands"
		if zone_strict(role) and is_called(u) and not zone_for(role, int(u["hub"])).is_empty():
			u["idle"] = "zone done"  # [v6crew] its painted zone is finished (work may wait outside it)
		return false
	u["job"] = c
	u["idle"] = ""
	return _route_to(u, c, "go")


func _claim_beside(u: Dictionary, here: int) -> int:
	var hub := int(u.hub)
	var who := str(u.name)
	var lim := region_m()
	var area: Dictionary = u.get("sweep_area", {})
	if u.has("sweep_near") and not u.has("sweep_t"):
		u["sweep_t"] = _t  # the proposed diff sets this in _completed_patch
	if u.has("stay_at"):
		var patch := _patch_at(int(u["stay_at"]))
		if patch.is_empty():
			u.erase("stay_at")  # erased by the player before it finished
		else:
			var rest := _claim_in(here, hub, lim, "clean", who, patch["cells"])
			if rest >= 0:
				return rest
			area = patch["area"]
	if not area.is_empty():
		var zone := zone_for("clean", hub)
		var orders := {}
		for c: int in area:
			if zone.has(c):
				orders[c] = true
		if not orders.is_empty():
			var painted := _claim_in(here, hub, lim, "clean", who, orders)
			if painted >= 0:
				return painted
		if u.has("return_to_orders") and _open_paint(zone):
			_leave_patch(u)
			return -1
		if _t - float(u.get("sweep_t", _t)) >= sweep_bound_s and _open_paint(zone):
			_owe(hub, area, zone)  # someone comes back for it once the paint is done
			_leave_patch(u)
			return -1
		var debt := _owed_cells(hub)
		if not debt.is_empty():
			var back := _claim_in(here, hub, lim, "clean", who, debt, zone)
			if back >= 0:
				return back
		var c2 := _claim_in(here, hub, lim, "clean", who, area, zone)
		if c2 >= 0:
			if not u.has("sweep_t"):
				u["sweep_t"] = _t  # first unpainted pickup: the bound starts
			if u.has("last_local"):
				u.erase("last_local")
				u["return_to_orders"] = true
			return c2
	_leave_patch(u)
	return -1


func _leave_patch(u: Dictionary) -> void:
	u.erase("stay_at")
	u.erase("sweep_area")
	u.erase("last_local")
	u.erase("return_to_orders")
	u.erase("sweep_t")
	if u.has("sweep_near"):
		u.erase("sweep_near")
		_assign_dirty = true  # the painted zones may call it again


func _owe(hub: int, area: Dictionary, zone: Dictionary) -> void:
	if not _owed.has(hub):
		_owed[hub] = {}
	for c: int in area:
		if cells.is_dirty(c) and not zone.has(c):
			_owed[hub][c] = true


func _owed_cells(hub: int) -> Dictionary:
	if not _owed.has(hub):
		return {}
	var d: Dictionary = _owed[hub]
	for c: int in d.keys():
		if not cells.is_dirty(c):
			d.erase(c)
	if d.is_empty():
		_owed.erase(hub)
	return d

extends SphereCrew
## O239 planted fault: SphereCrew._find_job of 6762a034 with the F036 guard removed (the crew
## before F036). A home robot stranded on the east bank while the bridge is down tries every
## route again; each failure hides a west job from the whole crew (_skip). Not wired into the game.

func _find_job(u: Dictionary) -> bool:
	_first_jobs.erase(u.slot)
	var role: String = u["role"]
	var here: int = unit_cell(u)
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



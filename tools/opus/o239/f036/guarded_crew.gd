extends SphereCrew
## [O239 copy] Verbatim from fable/verdance-F036-96cf7d7 @ b709506e except res:// paths.
## [F036] PENDING INTEGRATION, not live. The proposed change to SphereCrew._find_job
## (docs/fable/F036.md) as an override, so the real crew can be run with it before Codex wires it
## into robots/sphere/sphere_crew.gd. The rule itself is BellfordRoute.cut_off.


func _find_job(u: Dictionary) -> bool:
	if crossing != null and str(u["role"]) != "skim" and int(u["hub"]) == hub_cell \
			and crossing.cut_off(land_cell(unit_cell(u))):
		# A failed route marks its target for every robot (_skip). From the wrong bank every
		# route fails, so this robot must not try: it waits for the bridge with its load.
		_first_jobs.erase(u.slot)
		u["idle"] = "no path"
		return false
	return super(u)

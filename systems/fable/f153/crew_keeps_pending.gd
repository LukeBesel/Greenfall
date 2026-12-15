extends SphereCrew
## F153 candidate, not wired into the game: the crew saves which painted hexes still owed work
## when the save was written, instead of working that out again from what is dirty on load.
## A save without the list loads exactly as today.


func to_dict() -> Dictionary:
	var d := super()
	d["pending_area"] = _pending_area.keys()
	return d


func from_dict(d: Dictionary) -> void:
	super(d)
	var painted: Dictionary = zones.get("clean", {})
	for c: Variant in d.get("pending_area", []):
		if painted.has(int(c)):
			_pending_area[int(c)] = true

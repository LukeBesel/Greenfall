extends SphereCrew
## O239 planted fault: a Continue empties the load of a home robot left on the
## east bank (F036's "lost" kind). Not wired into the game.


func from_dict(d: Dictionary) -> void:
	super(d)
	if crossing == null:
		return
	for u: Dictionary in units:
		if int(u["hub"]) == hub_cell and crossing.east.has(land_cell(unit_cell(u))):
			u["carry"] = []

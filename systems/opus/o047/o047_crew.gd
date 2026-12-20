extends SphereCrew
## O047 prototype (tests only, never in startup): SphereCrew with the two
## fixes proposed in docs/opus/O047.md. The production diff adds a `manual`
## argument to order(); a subclass cannot change that signature, so this
## prototype marks the internal single-tile pin with _pinning instead.

var _pinning := false


func order(u: Dictionary, cell: int) -> void:
	super.order(u, cell)
	if int(u.job) == cell and not _pinning:
		u["ordered"] = cell  # the player's own dispatch


func _answer_call(u: Dictionary, z: Dictionary) -> void:
	if not str(u["mode"]) in ["go", "work", "idle"]:
		return
	if int(u["job"]) >= 0 and z.has(int(u["job"])):
		return
	# D2: a new stroke never cancels the player's own dispatch outside the zone.
	if int(u["job"]) >= 0 and not z.is_empty() and int(u.get("ordered", -1)) == int(u["job"]):
		return
	if z.size() == 1 and u.role == "clean" and u.carry.is_empty():
		var cell := int(z.keys()[0])
		if wants("clean", cell) and not _claimed.has(cell):
			_pinning = true
			order(u, cell)
			_pinning = false
			if u.job == cell:
				return
	if int(u["job"]) >= 0:
		_drop_job(u)
	u["pid"] = -1
	u["rescan"] = 0.0


func _drop_job(u: Dictionary) -> void:
	u.erase("ordered")
	super._drop_job(u)


func _finish_job(u: Dictionary) -> void:
	u.erase("ordered")
	super._finish_job(u)


func set_zone_cell(role: String, cell: int, on: bool) -> void:
	var had := (zones.get(role, {}) as Dictionary).has(cell)
	super.set_zone_cell(role, cell, on)
	if on or not had:
		return
	# D1: a called robot still driving to an erased tile answers the rest of
	# its zone, so the requested count stays on the paint.
	for u: Dictionary in units:
		if int(u["job"]) == cell and str(u["role"]) == role and is_called(u) and str(u["mode"]) == "go" \
				and int(u.get("ordered", -1)) != cell and not zone_for(role, int(u["hub"])).is_empty():
			_drop_job(u)
			u["pid"] = -1
			u["rescan"] = 0.0

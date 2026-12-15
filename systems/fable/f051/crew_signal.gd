extends RefCounted
## [F051] Reads a live SphereCrew into the plain lists SignalQuery takes. Read-only: it never
## writes to the crew. This is the one place that knows the crew's field names.

const SignalMask := preload("res://systems/fable/f051/signal_mask.gd")


## Workers, near (a real bot) and far (a record) alike. The id is the roster slot the save keeps.
static func units(crew: SphereCrew) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u: Dictionary in crew.robots():
		out.append({"id": "unit:%d" % int(u.get("slot", out.size())), "dir": crew.unit_dir(u), "name": str(u["name"]),
			"type": str(u["type"]), "role": str(u["role"]), "mode": str(u["mode"]), "hub": int(u["hub"]), "job": int(u["job"])})
	return out


## Painted Command cells, one per role and cell.
static func targets(crew: SphereCrew) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var roles: Array = crew.zones.keys()
	roles.sort()
	for role: Variant in roles:
		var cells: Array = (crew.zones[role] as Dictionary).keys()
		cells.sort()
		for c: Variant in cells:
			out.append({"id": "%s:%d" % [str(role), int(c)], "dir": crew.grid.centers[int(c)], "cell": int(c), "role": str(role)})
	return out


## Loose bales waiting for a hauler.
static func bales(crew: SphereCrew) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for b: Dictionary in crew.bales:
		var d: Vector3 = b.get("dir", crew.grid.centers[int(b["cell"])])
		out.append({"id": "bale:%d" % int(b["id"]), "dir": d, "value": float(b.get("value", 0.0))})
	return out


## A mask with one source where the crew's focus (Lumi) stands, at an earned level.
static func lumi_mask(crew: SphereCrew, level: int, ladder_m: Array[float] = SignalMask.PROPOSED_LADDER_M) -> SignalMask:
	var m := SignalMask.new(crew.grid, ladder_m)
	if crew.focus != null and is_instance_valid(crew.focus) and crew.focus.global_position.length_squared() > 1e-9:
		m.add_level_source(crew.focus.global_position, level)
	return m

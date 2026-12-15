extends RefCounted
## [F050] What is wrong (if anything) with a base's shore pile, read from a live SphereCrew.
## Tells a full shore (every net slot taken: SphereCrew._shore_slot falls back to its anchor and
## bales share a spot) from bales no driver can ever fetch (no land way to the scale), and both
## from a base that simply has too few drivers. Read-only: nothing in the crew is changed.

const SphereCrewScript := preload("res://robots/sphere/sphere_crew.gd")

const OK := "ok"
const NO_DRIVERS := "no drivers"
const BACKLOG := "backlog"          # drivers working, pile growing or steady, slots still free
const STORAGE_FULL := "storage full"  # bales share a spot: the waterfront has no free slot
const CUT_OFF := "cut off"          # bales wait that no land way joins to the scale


static func read(crew: SphereCrewScript, hub: int) -> Dictionary:
	var drivers := 0
	var busy := 0
	var no_path := 0
	for u: Dictionary in crew.units:
		if int(u["hub"]) != hub or str(u["role"]) != "haul":
			continue
		drivers += 1
		if str(u["mode"]) in ["to_bale", "to_depot"] or not (u["carry"] as Array).is_empty():
			busy += 1
		elif str(u["idle"]) == "no path":
			no_path += 1
	var waiting := 0
	var unreachable := 0
	var spots: Array[Vector3] = []
	var stacked := 0
	for b: Dictionary in crew.bales:
		var c := int(b["cell"])
		if crew.hubs.size() > 1 and crew.nearest_hub(crew.grid.centers[c]) != hub and not crew.can_haul(hub, c):
			continue  # another base's pile
		waiting += 1
		if not crew.can_haul(hub, c):
			unreachable += 1
		var d: Vector3 = b.get("dir", crew.grid.centers[c])
		for o: Vector3 in spots:
			if o.distance_to(d) * crew.surface.radius < SphereCrewScript.SHORE_GAP_M - 0.01:
				stacked += 1
				break
		spots.append(d)
	var state := OK
	if unreachable > 0 or (no_path > 0 and no_path == drivers and waiting > 0):
		state = CUT_OFF
	elif stacked > 0:
		state = STORAGE_FULL
	elif waiting > 0 and drivers == 0:
		state = NO_DRIVERS
	elif waiting > 0:
		state = BACKLOG
	return {"state": state, "waiting": waiting, "stacked": stacked, "unreachable": unreachable,
		"drivers": drivers, "busy": busy, "no_path": no_path}

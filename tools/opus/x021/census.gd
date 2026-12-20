extends RefCounted
## [X021] Independent reachability census of crew robots (no production rescue code is used).
## A robot is STRANDED when it is not a Skimmer and, from the land under it, no walk over dry hexes
## (Bellford's east bank shut while the bridge is down) reaches its base's scale hex.
## Extra flags: water (stands on a lake hex), inside (inside a building circle), far (beyond its
## base's haul_land reach, O027 D1), prod (production haul_land says reachable).

const CAP: int = 200000


static func flood_reach(crew: SphereCrew, from: int, goal: int, hub: int) -> Dictionary:
	var cells: SphereCells = crew.cells
	var grid: SphereGrid = crew.grid
	var home: bool = crew.crossing != null and hub == crew.hub_cell
	var fixed: bool = Bellford.bridge_fixed() if home else true
	var seen: Dictionary = {from: true}
	var q: PackedInt32Array = PackedInt32Array([from])
	var i: int = 0
	while i < q.size() and q.size() < CAP:
		var c: int = q[i]
		i += 1
		if c == goal:
			return {"reach": true, "n": seen.size()}
		if home and fixed:
			var other: int = -1
			if c == crew.crossing.west_end:
				other = crew.crossing.east_end
			elif c == crew.crossing.east_end:
				other = crew.crossing.west_end
			if other >= 0 and not seen.has(other):
				seen[other] = true
				q.append(other)
		for k: int in grid.nbr_count[c]:
			var nb: int = grid.nbr[c * SphereGrid.MAX_N + k]
			if seen.has(nb) or cells.state[nb] == 5:
				continue
			if home and crew.crossing.east.has(nb) != crew.crossing.east.has(c) and crew.crossing.crosses(c, nb):
				continue  # the Wend: only the deck joins the banks
			seen[nb] = true
			q.append(nb)
	return {"reach": i < q.size(), "n": seen.size()}


static func land_of(crew: SphereCrew, c: int) -> int:
	# Nearest dry hex within 12 rings (the crew's own SHORE_RINGS), independent of land_cell.
	if crew.cells.state[c] != 5:
		return c
	for k: int in crew.grid.cells_around(c, 12):
		if crew.cells.state[k] != 5:
			return k
	return c


static func one(crew: SphereCrew, name: String, type: String, role: String, hub: int, d: Vector3) -> Dictionary:
	var c: int = crew.grid.cell_at(d)
	var land: int = land_of(crew, c)
	var goal: int = land_of(crew, crew.depot_of(hub))
	var r: Dictionary = {"reach": true, "n": 0}
	var cut: bool = crew.crossing != null and hub == crew.hub_cell and crew.crossing.east.has(land) and not Bellford.bridge_fixed()
	if role != "skim":
		r = flood_reach(crew, land, goal, hub)
		if cut:
			r = {"reach": false, "n": 0}  # F036: a home robot on the east bank waits for the bridge, never walks round
	var water: bool = crew.cells.state[c] == 5
	var inside: bool = false
	var in_key: String = ""
	for key: Variant in crew._site_obs:
		for ob: Array in crew._site_obs[key]:
			if d.angle_to(ob[0]) * crew.surface.radius < float(ob[1]):
				inside = true
				in_key = "%s r=%.1f c=%s n=%d" % [str(key), float(ob[1]), str(ob[0]), (crew._site_obs[key] as Array).size()]
	var east: bool = crew.crossing != null and hub == crew.hub_cell and crew.crossing.east.has(land)
	var prod: bool = role == "skim" or crew.haul_land(hub, land).has(land)
	var dist: float = d.angle_to(crew.grid.centers[crew.depot_of(hub)]) * crew.surface.radius
	var why: PackedStringArray = []
	if role != "skim" and not r["reach"]:
		why.append("east_bank_bridge_down" if east and not Bellford.bridge_fixed() else ("deep_water" if crew.cells.state[land] == 5 else "islet"))
	if inside:
		why.append("inside_building")
	if role != "skim" and r["reach"] and not prod:
		why.append("past_reach")
	return {"name": name, "type": type, "role": role, "hub": hub, "cell": c, "water": water, "inside": inside, "east": east,
		"reach": r["reach"], "pocket": r["n"] if not r["reach"] else -1, "prod": prod, "m_from_base": roundi(dist),
		"stranded": role != "skim" and not r["reach"], "flags": ",".join(why), "in": in_key}


static func live(crew: SphereCrew) -> Array:
	var out: Array = []
	for u: Dictionary in crew.units:
		out.append(one(crew, str(u["name"]), str(u["type"]), str(u["role"]), int(u["hub"]), crew.unit_dir(u)))
	return out


## Saved records of a planet whose globe is loaded fresh (same grid and lakes; no buildings).
static func saved(crew: SphereCrew, robots: Array) -> Array:
	var out: Array = []
	for r: Dictionary in robots:
		var dv: Array = r.get("dir", [0, 1, 0])
		var d := Vector3(float(dv[0]), float(dv[1]), float(dv[2])).normalized()
		var role: String = SphereRobotKinds.saved_role(r)
		out.append(one(crew, str(r.get("name", "")), str(r.get("type", "")), role, int(r.get("hub", crew.hub_cell)), d))
	return out

extends RefCounted
## Finished yards can lend an idle worker. On a manual flight the origin
## still owns the worker until the rocket actually lands.


static func _open(sm: SiteManager, i: int) -> bool:
	if i < 0 or i >= sm.sites.size() or i >= sm.built.size() or sm.built[i] == 0:
		return false
	if i == 0:
		return BotBay.built()
	return HubPlan.woken(i) and FarYard.is_built(i, "bot_bay")


## Bases whose Bot Bay is open: the yards a worker can ride between.
static func open_bases(sites: Node) -> int:
	var sm := sites.get("sm") as SiteManager if sites else null
	var n := 0
	if sm:
		for i: int in sm.sites.size():
			n += int(_open(sm, i))
	return n


static func _room(fleet: SphereFleet, hub: int, role: String) -> bool:
	var left := fleet.crew_cap()
	for u: Dictionary in fleet.crew.units:
		if u.hub == hub and u.role == role:
			left -= 1
	return left > 0


static func _dirty(crew: SphereCrew, hub: int, region: PackedInt32Array) -> bool:
	var survey := crew._survey_for(hub)
	for c: int in region:
		if crew.is_claimed(c) or not crew.wants("clean", c):
			continue
		if crew._local_cell(hub, c, crew.region_m(), survey) and crew.haul_land(hub, c).has(c):
			return true
	return false


static func _fleet(sites: Node) -> SphereFleet:
	var so: SliceOrbit = sites.get("so")
	if not so or not so.w or not so.crews:
		return null
	var fleet := so.w.get("fleet") as SphereFleet
	return fleet if fleet and fleet.crew and fleet.crew == so.crews.crew else null


## At most one candidate per job. A robot between trips, a cleaner with a
## partial hopper and a temporarily stalled worker all keep their jobs.
## Keep the live worker on its button. Two paid workers can share a name.
static func options(sites: Node, from_i: int, to_i: int, automatic: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sm := sites.get("sm") as SiteManager
	if not sm or from_i == to_i or not _open(sm, from_i) or not _open(sm, to_i):
		return out
	var counts := sm.region_counts(from_i)
	if counts.y == 0 or counts.x != counts.y:
		return out
	var fleet := _fleet(sites)
	if not fleet:
		return out
	var crew := fleet.crew
	var src := int(sm.sites[from_i].cell)
	var dst := int(sm.sites[to_i].cell)
	var checked := {}
	for u: Dictionary in crew.units:
		if u.hub != src or u.mode != "idle" or u.job >= 0 or u.bale >= 0 or u.hopper > 0.0 or not u.carry.is_empty():
			continue
		if automatic and crew.is_called(u):
			continue  # A painted zone keeps the workers Lumi called to it.
		var role := str(u.role)
		# Bellford's banks extend beyond the finished survey. The remaining
		# islands need Lumi's jets, so an idle cleaner can ride to another yard.
		var islands: bool = from_i == 0 and crew.planet_id == "verdance" and u.idle == "islands"
		var ready: bool = role == "clean" and (u.idle == "zone clean" or islands)
		if checked.has(role) or not (ready or (role == "haul" and u.idle == "no bales")):
			continue
		checked[role] = true
		if not _room(fleet, dst, role):
			continue
		if role == "haul":
			if crew.bales_waiting(src, 1) > 0 or crew.bales_waiting(dst, 1) == 0:
				continue
		elif to_i >= sm.regions.size() or not _dirty(crew, dst, sm.regions[to_i]):
			continue
		out.append(u)
		if checked.size() >= 2:
			break
	return out


## On an automatic dispatch, leave each job staffed at its original yard.
## Compare the remaining work per worker after the move. Only the winning
## worker moves, so the next dispatch sees the new crew and any new claims.
static func redeploy(sites: Node) -> Dictionary:
	var sm := sites.get("sm") as SiteManager if sites else null
	# [planet-features] "crew_shuttle": on every planet unless its data switches it off.
	if not sm or not BotFabricator.feature(sm.planet_id, "crew_shuttle"):
		return {}
	var fleet := _fleet(sites)
	if not fleet or fleet.crew.planet_id != sm.planet_id:
		return {}
	var crew := fleet.crew
	var staff := {}
	for u: Dictionary in crew.units:
		var team: Dictionary = staff.get(u.hub, {})
		team[u.role] = int(team.get(u.role, 0)) + 1
		staff[u.hub] = team
	var sources: Array[int] = []
	var remaining := {}
	for i: int in sm.sites.size():
		if not _open(sm, i):
			continue
		var count := sm.region_counts(i)
		if count.x < count.y:
			remaining[i] = count.y - count.x
		elif count.y > 0:
			var team: Dictionary = staff.get(int(sm.sites[i].cell), {})
			if team.get("clean", 0) > 1 or team.get("haul", 0) > 1:
				sources.append(i)
	if sources.is_empty():
		return {}
	var best := 0.0
	var worker := {}
	var origin := -1
	var destination := -1
	for to_i: int in remaining:
		var dst := int(sm.sites[to_i].cell)
		var team: Dictionary = staff.get(dst, {})
		var workload := {"clean": float(remaining[to_i]) / (1 + int(team.get("clean", 0))),
			"haul": float(crew.bales_waiting(dst)) / (1 + int(team.get("haul", 0)))}
		for from_i: int in sources:
			if maxf(workload.clean, workload.haul) <= best:
				break
			var source: Dictionary = staff[int(sm.sites[from_i].cell)]
			for u: Dictionary in options(sites, from_i, to_i, true):
				if source[u.role] > 1 and workload[u.role] > best:
					best = workload[u.role]
					worker = u
					origin = from_i
					destination = to_i
	if worker.is_empty():
		return {}
	crew.transfer(worker, int(sm.sites[destination].cell))
	return {"from": origin, "site": destination, "type": worker.type, "name": worker.name,
		"slot": worker.slot, "hub": worker.hub}


## Plain Fly is still the way to visit a finished yard. Its existing
## status says when an idle robot could help on the return flight.
static func offer(sites: Node, from_i: int, row: Dictionary) -> void:
	if row.has("locked"):
		return
	var to_i := int(row["site"])
	var seats := options(sites, from_i, to_i)
	if not seats.is_empty():
		row["rides"] = seats
	elif str(row.get("robots", "")) != "" and not options(sites, to_i, from_i).is_empty():
		row["pickup"] = true
		row["robots"] = "%s · %s" % [row["robots"], TranslationServer.translate("Pick up a robot here")]


## Recheck the live list on click. Only the deliberately chosen worker
## pauses. Its mode is transient and is never serialized.
static func board(sites: Node, from_i: int, to_i: int, worker: Dictionary) -> Dictionary:
	for u: Dictionary in options(sites, from_i, to_i):
		if is_same(u, worker):
			u.mode = "passenger"
			return u
	return {}


static func finish(sites: Node, from_i: int, to_i: int, u: Dictionary, landed: bool) -> bool:
	if u.get("mode") != "passenger":
		return false
	u.mode = "idle"
	u.rescan = 0.0
	var sm := sites.get("sm") as SiteManager
	if not landed or not sm or not _open(sm, to_i) or from_i < 0 or from_i >= sm.sites.size() or u.hub != sm.sites[from_i].cell:
		return false
	var fleet := _fleet(sites)
	var dst := int(sm.sites[to_i].cell)
	if not fleet or not _room(fleet, dst, str(u.role)):
		return false
	if not fleet.crew.units.any(func(member: Dictionary) -> bool: return is_same(member, u)):
		return false
	fleet.crew.transfer(u, dst)
	return true

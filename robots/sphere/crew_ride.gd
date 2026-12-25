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


## The counted dirty blocks this base's cleaners can walk to: x all of them, y those nobody works on yet.
static func _reachable(crew: SphereCrew, hub: int, region: PackedInt32Array) -> Vector2i:
	var survey := crew._survey_for(hub)
	var out := Vector2i.ZERO
	for c: int in region:
		if not crew.wants("clean", c) or crew.cells.has_flag(c, SphereCells.F_HUB):
			continue
		if crew._local_cell(hub, c, crew.region_m(), survey) and crew.haul_land(hub, c).has(c):
			out.x += 1
			out.y += 0 if crew.is_claimed(c) else 1
	return out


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
		if crew.waits(u):
			continue  # Lumi is on his way to help it: it stays where the marker shows it.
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
	var ride := next_ride(sites)
	if ride.is_empty():
		return {}
	var worker: Dictionary = ride.unit
	var sm := sites.get("sm") as SiteManager
	_fleet(sites).crew.transfer(worker, int(sm.sites[int(ride.to)].cell))
	return {"from": ride.from, "site": ride.to, "type": worker.type, "name": worker.name,
		"slot": worker.slot, "hub": worker.hub}


## Who would ride next, and where to: {unit, from, to}, or {} when nobody is spare. Moves nobody.
static func next_ride(sites: Node) -> Dictionary:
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
	return {"unit": worker, "from": origin, "to": destination}


## [last-tenth] Near the end of a planet (data/robots.json "move_on") nobody has to sort out crews by
## hand. Once the ground a base's crew can reach is clean, its cleaners ride to the base with the most ground left per
## cleaner, however far, and its haulers follow the bales. They stop sweeping streets outside the
## survey for it. Water robots, planters and waterers stay, and so do robots Lumi can see,
## robots called to painted ground and anything that carries a load. The rocket carries them, so
## islands are no obstacle. The crew limit only holds back buying: nobody new is hired here.
## The Parts Finder does not wait for the end of the planet (_finder_moves_on).
## Returns the moves of cleaners and haulers: [{from, to, unit}].
static func move_on(sites: Node) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var sm := sites.get("sm") as SiteManager if sites else null
	var rule: Dictionary = Economy.robot_cfg.get("move_on", {})
	if not sm or rule.is_empty() or not BotFabricator.feature(sm.planet_id, "crew_shuttle"):
		return out
	var fleet := _fleet(sites)
	if not fleet or fleet.crew.planet_id != sm.planet_id:
		return out
	_finder_moves_on(sites, sm, fleet.crew)
	var share := sm.planet_fraction()
	if share < float(rule.get("from_share", 0.9)) or share >= 1.0:
		return out
	var crew := fleet.crew
	var done := {}  # hub cell -> its site
	var goals := {}  # site -> {cell, left: {role: work}, team: {role: robots}}
	for i: int in sm.sites.size():
		if not _open(sm, i):
			continue
		var count := sm.region_counts(i)
		var cell := int(sm.sites[i].cell)
		if count.y == 0:
			continue
		var todo := Vector2i.ZERO if count.x == count.y else _reachable(crew, cell, sm.regions[i])
		if todo.x == 0:  # clean, or what is left lies on islets that only Lumi gets to
			done[cell] = i
		elif todo.y > 0:
			goals[i] = {"cell": cell, "left": {"clean": todo.x, "haul": crew.bales_waiting(cell)}, "team": {"clean": 0, "haul": 0}}
	if done.is_empty() or goals.is_empty():
		return out
	for u: Dictionary in crew.units:
		for i: int in goals:
			if int(u.hub) == int(goals[i].cell) and goals[i].team.has(u.role):
				goals[i].team[u.role] += 1
	var all_regions := sm.all_regions_count()
	# A few at a time: the crowd leaves in a stream, and a big fleet costs no frame.
	var most := maxi(2, ceili(crew.units.size() / float(rule.get("waves", 20))))
	for u: Dictionary in crew.units:
		if out.size() >= most:
			break
		if not done.has(int(u.hub)) or not _can_leave(sm, crew, u, all_regions):
			continue
		var best := -1
		var most_left := 1.0  # never more robots than blocks or bales
		for i: int in goals:
			var each := float(goals[i].left[u.role]) / (1 + int(goals[i].team[u.role]))
			if each >= most_left:
				most_left = each
				best = i
		if best < 0:
			continue
		var from := int(done[int(u.hub)])
		goals[best].team[u.role] += 1
		crew.transfer(u, int(goals[best].cell))
		out.append({"from": from, "to": best, "unit": u})
	return out


## A planet has one Parts Finder for all its bases, and a second one is not sold. After the last hex its
## own base can reach it stood there for good, so it rides to the open base with the most trash that
## nobody has searched yet. It never leaves in front of Lumi. Said once per planet, as for the crews.
static func _finder_moves_on(sites: Node, sm: SiteManager, crew: SphereCrew) -> void:
	for u: Dictionary in crew.units:
		if u.role != "find" or u.bot != null or u.mode != "idle" or crew.waits(u) or _searchable(crew, int(u.hub)):
			continue
		var left: Array[Vector2i] = []  # x hexes to search, y the site
		var from := -1
		for i: int in mini(sm.sites.size(), sm.regions.size()):
			if int(sm.sites[i].cell) == int(u.hub):
				from = i
			elif _open(sm, i):
				var n := 0
				for c: int in sm.regions[i]:
					n += int(crew.wants("find", c))
				if n > 0:
					left.append(Vector2i(n, i))
		left.sort()
		left.reverse()
		for goal: Vector2i in left:
			var hub := int(sm.sites[goal.y].cell)
			if not _searchable(crew, hub):
				continue
			crew.transfer(u, hub)
			var said: Dictionary = GameState.flags.get("finder_moves_on", {})
			if from >= 0 and not said.has(sm.planet_id):
				said[sm.planet_id] = true
				GameState.flags["finder_moves_on"] = said
				EventBus.toast.emit(TranslationServer.translate("The Parts Finder has searched all the trash at %s, so it rides to %s. From now on it goes where there is more to search.")
					% [sites.call("site_name", from), sites.call("site_name", goal.y)], "crew_parts")
			break


## Whether a finder of this base still has a hex to search: the same look it takes itself.
static func _searchable(crew: SphereCrew, hub: int) -> bool:
	return crew._free_target(hub, hub, crew.region_m(), "find") >= 0


static func _can_leave(sm: SiteManager, crew: SphereCrew, u: Dictionary, all_regions: bool) -> bool:
	if u.bot != null or u.mode == "passenger" or not u.carry.is_empty() or crew.is_called(u) or crew.waits(u):
		return false
	match str(u.role):
		"clean":  # a neighbour's ground still counts: that job is finished first
			return int(u.job) < 0 or not sm.counts_for_pct(int(u.job), all_regions)
		"haul":
			return int(u.bale) < 0 and crew.bales_waiting(int(u.hub), 1) == 0
	return false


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

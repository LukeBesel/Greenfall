extends RefCounted
## F007: a demand estimator for the next automatic robot.
##
## A fixed mix (2 Scoopies to 1 Haul Bug) buys the same crew for a yard whose trash is
## beside the scale and for one whose trash is ten rings out. This reads the live crew
## instead and prices each choice in bales per second:
##   - what the cleaners at a yard press (those with a job or ground left),
##   - what its drivers can carry, from the real distance to the pile and their fork size,
##   - the loose pile nobody is fetching, less what idle drivers will take at once,
##   - loads already claimed or on a fork (in flight: counted as handled),
##   - a yard at its crew limit, which can take no delivery.
## It reads SphereCrew through public calls only and changes nothing.
##
## Not wired into the game. Proposed integration: docs/fable/F007.md.

## Seconds a driver spends per bale besides the drive (stop, lift, set down at the scale).
## Calibrated on the arena: one Haul Bug beside a 5-ring yard moves 1 bale per 10 s.
const HANDLING_S := 5.0
## A loose pile the present drivers clear within this long needs no extra driver.
const PILE_OK_S := 600.0
## Hauling within this share of the supply is balanced: no driver for a rounding gap.
const SLACK := 0.15
## Used until a cleaner has pressed its first bales here.
const DEFAULT_BALE_S := 30.0
const DEFAULT_CELL_S := 150.0
## A cleaner should have at least this much work left at its yard to be worth a delivery.
const PAYBACK_S := 900.0


## One row per site: what the yard has, makes and can move.
static func survey(crew: SphereCrew, sites: Array, limits: Dictionary = {}) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var by_hub := {}
	for s: Dictionary in sites:
		var h := int(s.cell)
		var row := {"hub": h, "cleaners": 0, "producing": 0, "drivers": 0, "idle_drivers": 0, "waiting": 0, "claimed": 0,
			"carried": 0, "fork": 0, "supply": 0.0, "haul": 0.0, "per_driver": 0.0, "per_cleaner": 0.0, "open_clean": false,
			"full": false, "haul_m": 0.0, "dirty": 0, "cell_s": DEFAULT_CELL_S}
		by_hub[h] = row
		rows.append(row)
	var claimed_by := {}
	for b: Dictionary in crew.bales:
		if str(b.get("claimed", "")) != "":
			claimed_by[str(b.claimed)] = int(claimed_by.get(str(b.claimed), 0)) + 1
	var driver_speed := {}
	for u: Dictionary in crew.robots():
		var h := int(u.hub)
		if not by_hub.has(h):
			continue
		var row: Dictionary = by_hub[h]
		if str(u.role) == "haul":
			row.drivers += 1
			var limit := SphereRobotKinds.bale_limit(str(u.type), int(u.tier))
			row.fork += limit
			row.carried += (u.carry as Array).size()
			row.claimed += int(claimed_by.get(str(u.name), 0))
			if str(u.mode) == "idle" and int(u.bale) < 0 and (u.carry as Array).is_empty():
				row.idle_drivers += 1
			driver_speed[h] = float(driver_speed.get(h, 0.0)) + SphereRobotKinds.speed(str(u.type), int(u.tier))
		elif str(u.role) in ["clean", "skim"]:
			row.cleaners += 1
			if float(u.hopper) > 0.0 or int(u.job) >= 0:
				row.producing += 1
				row.supply += 1.0 / _bale_seconds(u)
			var history: Dictionary = u.get("log", {})
			if float(history.get("cells", 0.0)) >= 2.0 and float(history.get("bales", 0.0)) >= 2.0:
				row.cell_s = _bale_seconds(u) * float(history.bales) / float(history.cells)
	for row: Dictionary in rows:
		var h := int(row.hub)
		var depot := crew.depot_of(h)
		# Mean distance from the scale to the loose pile, else to the working cleaners.
		var dist := 0.0
		var n := 0
		for b: Dictionary in crew.bales:
			if str(b.get("claimed", "")) == "" and crew.can_pick_up_bale(h, int(b.cell)):
				row.waiting += 1
				dist += crew.grid.distance_m(depot, int(b.cell))
				n += 1
		if n == 0:
			for u: Dictionary in crew.robots():
				if int(u.hub) == h and str(u.role) != "haul":
					dist += crew.grid.distance_m(depot, crew.unit_cell(u))
					n += 1
		row.haul_m = dist / float(n) if n > 0 else crew.region_m() * 0.5
		var speed := float(driver_speed.get(h, 0.0)) / float(row.drivers) if row.drivers > 0 else SphereRobotKinds.speed("haulbug", int(GameState.flags.get("tier_haulbug", 0)))
		var fork := float(row.fork) / float(row.drivers) if row.drivers > 0 else float(SphereRobotKinds.bale_limit("haulbug", int(GameState.flags.get("tier_haulbug", 0))))
		var trip_s := 2.0 * float(row.haul_m) / maxf(speed, 0.1) + fork * HANDLING_S
		row.per_driver = fork / trip_s
		row.haul = float(row.drivers) * float(row.per_driver)
		row.per_cleaner = float(row.supply) / float(row.producing) if row.producing > 0 else 1.0 / DEFAULT_BALE_S
		row.open_clean = crew.can_employ_at(h, "clean", false, true)
		if row.open_clean:
			for c: int in crew.grid.cells_around(h, crew.rings):
				if crew.cells.is_dirty(c):
					row.dirty += 1
		row.full = limits.has(h) and int(row.cleaners) + int(row.drivers) >= int(limits[h])
	return rows


## Seconds between bales for one cleaner, from its own record when it has one.
static func _bale_seconds(u: Dictionary) -> float:
	var history: Dictionary = u.get("log", {})
	var pressed := float(history.get("bales", 0.0))
	var rate := CrewRate.unit_rate(str(u.type), int(u.tier))
	if pressed >= 2.0 and rate > 0.0:
		return maxf(5.0, float(history.get("junk", 0.0)) / pressed / rate)
	return DEFAULT_BALE_S


## What one more robot of each role would add at a yard, in bales per second reaching the scale.
static func gains(row: Dictionary) -> Dictionary:
	if bool(row.full):
		return {"haul": 0.0, "clean": 0.0}
	# Bales that idle drivers take at once are not a pile.
	var pile := maxf(0.0, float(row.waiting) - float(row.idle_drivers) * float(row.fork) / maxf(1.0, float(row.drivers)))
	# A steady shortage (cleaners press more than drivers move) or a stock the spare
	# capacity cannot clear in time. A pile is a one-off: it is spread over PILE_OK_S.
	var need: float = float(row.supply) + pile / PILE_OK_S
	var short: float = need - float(row.haul)
	var haul_gain := 0.0
	if short > float(row.haul) * SLACK or (int(row.drivers) == 0 and need > 0.0):
		haul_gain = minf(float(row.per_driver), short)
	var clean_gain := 0.0
	if bool(row.open_clean):
		var spare: float = float(row.haul) - need
		if int(row.cleaners) == 0:
			clean_gain = float(row.per_cleaner)  # a yard starts with a cleaner; its bales keep
		elif spare > 0.0:
			clean_gain = minf(float(row.per_cleaner), spare)
		elif haul_gain == 0.0:
			clean_gain = float(row.per_cleaner) * 0.05  # balanced with ground left: grow, the driver follows
		# Ground the present crew will finish soon is no reason for another cleaner.
		var left_s: float = float(row.dirty) * float(row.cell_s) / float(int(row.cleaners) + 1)
		if left_s < PAYBACK_S:
			clean_gain = 0.0
	return {"haul": haul_gain, "clean": clean_gain}


## The next robot to build: {type, hub, gain, role}. type "" means wait: no yard has work for one more.
## A delivery goes where BotFabricator.dispatch_target sends it, so each type is priced at
## that yard, not at the yard that needs it most.
## `cleaner` and `driver` name the types to build for each role (they must be in `allowed`).
static func choose(crew: SphereCrew, sites: Array, allowed: Array[String], limits: Dictionary = {},
		cleaner: String = "scoopie", driver: String = "haulbug") -> Dictionary:
	var best := {"type": "", "hub": -1, "gain": 0.0, "role": ""}
	var rows := {}
	for row: Dictionary in survey(crew, sites, limits):
		rows[int(row.hub)] = row
	for pair: Array in [[driver, "haul"], [cleaner, "clean"]]:
		var kind: String = pair[0]
		if not allowed.has(kind):
			continue
		var hub := int(BotFabricator.dispatch_target(crew, sites, kind).hub)
		if not rows.has(hub):
			continue
		var gain := float(gains(rows[hub])[pair[1]])
		if gain > float(best.gain) + 1e-9:
			best = {"type": kind, "hub": hub, "gain": gain, "role": pair[1]}
	return best

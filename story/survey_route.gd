extends RefCounted
## Planet surveys can outlast the 14-ring pickup search. Use the same
## counted ground as the map without loading distant pieces or changing jobs.

enum Route { RESTORE, DEPART, SELL, PARTS }

var _cells_id := -1
var _revision := -1
var _here := -1
var _ship := -1
var _tier := -1
var _block := -1
var _stop := -1
var _route := Route.RESTORE
var _lift := -1
var _checked_left := -1.0
var _bale: JunkCube
var _whole := false  # O037: a 100% step marks any counted block; crews or a better Lift can finish heavy junk
var _next_scan := 0


## A block with one large piece can still supply plenty of saleable scrap.
## Recheck the selected block when its pieces load or a crew takes a bite.
func _usable(field: SphereField, h: int) -> bool:
	if _route == Route.PARTS and GameState.orbit.get("hexes_paid", {}).has(str(h)):
		return false
	if field.materialized[h] == 0:
		return true
	if h == _block and _checked_left == field.hex_left[h]:
		return true
	if _route != Route.SELL:
		return Pace.hex_clearable(field, h, _lift)
	for pid: int in field.hex_pieces[h]:
		if field.piece_alive[pid] == 1 and Pace.can_lift(field, pid, _lift):
			return true
	return false


func _closest(sm: SiteManager, i: int, field: SphereField, at: Vector3, outside := false) -> int:
	var all_regions := sm.all_regions_count()
	var nearest := -1
	var best := INF
	var region: PackedInt32Array = sm.regions[i]
	if outside:
		region = sm.grid.cells_around(int(sm.sites[i]["cell"]), SiteManager.REGION_RINGS + 3)
	for h: int in region:
		if not sm.cells.is_dirty(h) or field.locked.has(h) or field.hex_hub[h] != 0:
			continue
		if not outside and not sm.counts_for_pct(h, all_regions):
			continue
		var d := at.distance_squared_to(sm.grid.centers[h])
		if d < best and _usable(field, h):
			nearest = h
			best = d
	return nearest


## The HUD follows the nearest town, even on a walk with the rocket left behind.
## Keep the final survey's small set of dirty blocks across those changes. Scan
## the map's yard regions once per survey revision, never the full globe.
var _remaining: Array[Vector2i] = []  # (cell, yard), retaining both approaches to shared cells
var _from := -1
var _locks := -1
var _hover := false
var _retry_at := 0
const WALK_EXPANSIONS := 768  # bounded like the short walks in Juno’s guide, with room for a whole yard


func _index_remaining(sm: SiteManager) -> void:
	_remaining.clear()
	var all_regions := sm.all_regions_count()
	for i: int in sm.regions.size():
		var count := sm.region_counts(i)
		if count.x == count.y:
			continue
		for h: int in sm.regions[i]:
			if sm.cells.is_dirty(h) and sm.counts_for_pct(h, all_regions):
				_remaining.append(Vector2i(h, i))


## Walk from Lumi or from the arrival pad. Tidewell's hover and the repaired
## bridge can cross water. The waypoint still places the beam on open ground.
func _can_walk(field: SphereField, start: int, goal: int) -> bool:
	if _hover:
		return true
	var land := func(h: int) -> bool:
		return not field.is_water(h) or Bellford.deck_at(field.hex_center(h))
	# Search out from the target so a marooned block fails at its own shore.
	return not SpherePath.astar_grid(field.grid, goal, start, land, WALK_EXPANSIONS).is_empty()


## Compare actual work across yards. The rocket menu always puts Home first.
func _last_block(sites: OrbitSites, field: SphereField, at: Vector3) -> void:
	var sm := sites.sm
	var choices: Array[Vector2] = []  # (squared chord distance, index into _remaining)
	var centers := sm.grid.centers
	for k: int in _remaining.size():
		var h := _remaining[k].x
		if not field.locked.has(h) and field.hex_hub[h] == 0 and not field.is_water(h):
			choices.append(Vector2(at.distance_squared_to(centers[h]), k))
	choices.sort()
	var flights := {}
	var can_fly := _ship >= 0 and not OrbitSites.grounded()
	var checked := false
	for rank: Vector2 in choices:
		var pair := _remaining[int(rank.y)]
		var h := pair.x
		var i := pair.y
		if i != _here and i != _ship:
			if not checked and can_fly:
				for row: Dictionary in sites.destinations():
					if not row.has("locked"):
						flights[int(row.site)] = true
				checked = true
			if can_fly and not flights.has(i):
				continue
		# Within the streamed area walk straight to the block. Farther out,
		# prefer the rocket. If the work is where we left it, walk back to a
		# known town instead of offering a flight to the pad holding the ship.
		var walk := i == _here or sm.grid.distance_m(_from, h) <= SiteManager.FREE_R
		if not walk and not flights.has(i) and (i == 0 or HubPlan.seen(i) or HubPlan.woken(i)):
			walk = true
		if walk and _can_walk(field, _from, h):
			_block = h
			return
		if i != _here and flights.has(i) and _can_walk(field, int(sm.sites[i].cell), h):
			_block = h
			_stop = i
			return


## The HUD, Juno and the map can all ask during the same tick. A crew can
## finish the last block at any time, including before a return landing.
func _choose(sites: OrbitSites, field: SphereField, p: Patch, route: Route) -> void:
	var at := p.global_position.normalized()
	var sm := sites.sm
	var here := sites.purpose.hud_site()
	var ship := sites.rocket_site() if sites.rocket_unlocked() else -1
	var tier := RocketTiers.tier()
	var lift := Pace.lift_class()
	var same := _cells_id == sm.cells.get_instance_id() and _here == here and _ship == ship and _tier == tier
	if _whole:
		var origin := sm.grid.cell_at(at)
		var hover := p.can_hover_water()
		var now := Time.get_ticks_msec()
		var changed := _cells_id != sm.cells.get_instance_id() or _revision != sm.cells.survey_revision
		if same and not changed and _from == origin and _locks == field.locked.size() and _hover == hover:
			if _block >= 0 and _stop < 0 and not field.locked.has(_block):
				return
			if now < _retry_at and (_block < 0 or not field.locked.has(_block)):
				return  # share menu lookups, but a flight can open without another cleanup
		if changed:
			_index_remaining(sm)
		_from = origin
		_hover = hover
		_locks = field.locked.size()
		_retry_at = now + 1000
	elif same and _lift == lift and _route == route:
		var valid: bool = _block >= 0 and sm.cells.is_dirty(_block) and not field.locked.has(_block) and _usable(field, _block)
		if _revision == sm.cells.survey_revision and (_block < 0 or valid):
			if valid and field.materialized[_block] == 1:
				_checked_left = field.hex_left[_block]
			return
		if valid and (_stop < 0 or route != Route.RESTORE):
			_revision = sm.cells.survey_revision
			return  # A different block changed. Keep the local marker steady.
	_cells_id = sm.cells.get_instance_id()
	_revision = sm.cells.survey_revision
	_here = here
	_ship = ship
	_tier = tier
	_route = route
	_lift = lift
	_checked_left = -1.0
	_stop = -1
	if _whole:
		_block = -1
		_last_block(sites, field, at)
		return
	_block = _closest(sm, here, field, at)
	if _block >= 0:
		return
	# A pilot saving for the drive needs a free ride to a working yard.
	if ship == here:
		for row: Dictionary in sites.destinations():
			var i := int(row.site)
			if row.has("locked") or (route != Route.RESTORE and i != 0 and not HubPlan.woken(i)):
				continue
			_block = _closest(sm, i, field, at)
			if _block >= 0:
				_stop = i
				return
	# The outskirts still pay, even if every staffed yard is spotless.
	# They never count towards the restoration or return surveys.
	if route in [Route.SELL, Route.PARTS]:
		_block = _closest(sm, here, field, at, true)


## A flight can wait while there's a sale on the ground. Only look for
## nearby, physical bales when the yard is out of useful scrap.
func _loose(world: Node, bale: JunkCube, at: Vector3) -> bool:
	return is_instance_valid(bale) and not bale.is_queued_for_deletion() and not bale.carried and not bale.claimed \
		and not bale.get_meta("reserved", false) and not bale.value.is_zero() and world.is_ancestor_of(bale) \
		and bale.is_visible_in_tree() and at.distance_squared_to(bale.global_position) < 16.0 * 16.0


func _sale_here(world: Node, p: Patch) -> Variant:
	var yard := FarYard.of(world) if _here > 0 else null
	if _here > 0 and not yard:
		return null
	var scale: Depot = yard.depot(_here) if yard else world.get("depot") as Depot
	if not is_instance_valid(scale) or not scale.is_visible_in_tree() or scale.is_queued_for_deletion() \
			or scale.global_position.distance_to(p.global_position) > FarYard.NEAR_BIN_M:
		return null
	if not p.carried.is_empty():
		return scale.global_position
	var at := p.global_position
	var now := Time.get_ticks_msec()
	if now < _next_scan:
		return _bale.global_position if is_instance_valid(_bale) and _loose(world, _bale, at) else null
	_bale = null
	_next_scan = now + 300
	var bench: Variant = world.call("bench_pos") if world.has_method("bench_pos") else null
	var best := INF
	for n: Node in p.get_tree().get_nodes_in_group("junk_cube"):
		var cube := n as JunkCube
		if not _loose(world, cube, at) or scale.pad_contains(cube.global_position):
			continue
		# At the bench, Interact opens the shop first.
		if bench is Vector3 and cube.global_position.distance_to(bench) < SliceOrbit.BENCH_RANGE:
			continue
		var d := at.distance_squared_to(cube.global_position)
		if d < best:
			best = d
			_bale = cube
	return _bale.global_position if _bale else null


## A planet_pct step that asks for every counted cell (the last world's "Finish cleaning").
static func finishes_planet(d: Dictionary) -> bool:
	return d.get("type") == "planet_pct" and float(d.get("target", 0.0)) >= 1.0


## Which percent steps get the planet-wide marker. Verdance's milestones have their own launch work.
## [planet-guide] On another planet every one does: past the last block near a base, the marker leads
## to the rocket and the next base with work.
static func surveys(d: Dictionary, planet: String) -> bool:
	if d.get("type") != "planet_pct":
		return false
	var id := str(d.get("id", ""))
	if finishes_planet(d):
		return true
	if planet != "verdance":
		return PlanetSteps.guided(planet)
	return id == "home_restore" or Goals.is_return(id)


func task(d: Dictionary, world: Node) -> Dictionary:
	var id := str(d.get("id", ""))
	var job: Dictionary = d.get("_launch_work", {})
	var route := Route.RESTORE
	if job.get("local_signal", false) or job.get("cue") == "release":
		return d
	if id == "home_drive_5" and job.has("price") and job.get("cue", "") != "claim":
		route = Route.PARTS if job.get("cue") == "parts" else Route.SELL
	elif id in ["pct_17", "pct_21", "pct_25"] and not job.is_empty():
		route = Route.DEPART
	elif d.get("type") != "planet_pct":
		return d
	var sites := OrbitSites.of(world)
	# O037: a step that finishes the planet (target 1.0, e.g. anvil_restore) gets the same
	# planet-wide marker on every world: its last block can lie past the 14-ring beam search.
	if not sites or not sites.purpose or not sites.sm:
		return d
	var fits := surveys(d, sites.sm.planet_id) if route == Route.RESTORE else sites.sm.planet_id == "verdance"
	if not fits:
		return d
	var field := world.get("field") as SphereField
	var p := world.get("patch") as Patch
	if not field or not p or not p.is_inside_tree() or not sites.sm.cells or sites.sm.regions.is_empty():
		return d
	if route != Route.RESTORE and p._cubing > 0.0:
		return d
	if route in [Route.DEPART, Route.PARTS] and (not p.carried.is_empty() or p.prompt == "pick_up"):
		return d
	var out := d.duplicate()
	if _whole != (route == Route.RESTORE and finishes_planet(d)):
		_whole = not _whole
		_cells_id = -1  # choose again under the other rule
	if route in [Route.RESTORE, Route.DEPART]:
		out["_survey_cell"] = -1
		var counts := sites.sm.live_counts()
		if counts.x >= ceili(float(d.target) * counts.y - 1e-9):
			return out
	_choose(sites, field, p, route)
	if route == Route.SELL and (_stop >= 0 or _block < 0):
		var sale: Variant = _sale_here(world, p)
		if sale is Vector3 or not p.carried.is_empty() or p.prompt == "pick_up" or _stop < 0:
			var tip := tr("Carry bales to the scale by the bin for cubes.") if sale is Vector3 else tr("Burn full bales to pay for the Orbital drive.")
			if sale is Vector3:
				out["_survey_point"] = sale
			out["desc"] = tip
			out["_launch_work"] = {"why": tip, "cue": "fund_drive", "price": job["price"]}
			return out
	if _stop < 0:
		if route in [Route.RESTORE, Route.DEPART] or _block >= 0:
			out["_survey_cell"] = _block
		return out
	var pad: Variant = sites.purpose.goal_target("rocket")
	if pad is Vector3:
		var name := sites.site_name(_stop)
		out["_survey_stop"] = name
		out["_survey_point"] = pad
		if route != Route.RESTORE:
			var hint := tr("Fly to %s for more trash to burn.") % name if route == Route.SELL \
				else tr("Next stop, %s. Pick it at the rocket.") % name
			if route == Route.PARTS:
				hint += " " + tr("Clean new hexes for Parts.")
			out["desc"] = hint
			out["_launch_work"] = {"why": hint, "cue": "fund_trip", "price": job.get("price", {})}
			return out
		out["short"] = tr("NEXT STOP") + "  ·  " + name
		out["text"] = tr("Next stop, %s. Pick it at the rocket.") % name
	return out


## Walking from either bank uses the repaired deck. A block on the near
## side of the river can still require a turn around a bend.
func leg(world: Node, goal: Vector3) -> Vector3:
	return Bellford.bank_leg(world, goal) if _here == 0 else goal

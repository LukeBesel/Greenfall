class_name SphereCrew
extends Node3D
## [orbC] The robot crew on a round planet (phase C). Near robots are real SphereBots; far robots
## are records. One brain runs both, so a robot behaves the same whether you watch it or not:
## - Jobs by cell id: claim_dirty() (nearest dirty cell of the hub region, or of the painted zone),
##   route() (SpherePath.astar_grid, water blocked except for skimmers), work_cell() (writes
##   SphereCells and the SphereField ledger through SphereWork.write_cell).
## - Work rate: CrewRate.unit_rate() (core/crew_rate.gd), the same per-robot maths near and far. It
##   runs on the frame delta only: a paused or closed game does no work (owner item 110).
## - Far crews: past DEMOTE_M from the focus (Lumi) a robot is demoted to a record and moved by
##   SphereCrewSim.advance (exact great-circle steps, no nodes); it is promoted back inside PROMOTE_M.
## - Every working near robot registers a streamer centre with its own small near ring, so its
##   cell's junk is real (materialized pieces) while Lumi is near.
## Roles: clean (Scoopie, Multibot) works dirty cells and drops bales when its hopper is full;
## haul (Haul Bug) carries bales to the depot cell and cashes them; plant (Seedling) plants clean
## cells (1 seed each); water (Drip) waters planted cells; skim (Skimmer) waits for lake junk.

signal cell_cleaned(cell: int)
signal area_finished(count: int)
signal cell_worked(cell: int)
signal bale_cashed(value: float)
signal hub_bale_cashed(hub: int, value: float)
signal reporting

const BellfordRoute := preload("res://robots/sphere/bellford_route.gd")
const Settlement := preload("res://systems/settlement.gd")  # [x018] one-shot Parts receipts
const SaveNumbers := preload("res://core/save_numbers.gd")
var crossing: BellfordRoute
var _haul_bridge_open := false
var _yard_drive := preload("res://robots/sphere/yard_drive.gd").new()

const DEMOTE_M: float = 320.0
const PROMOTE_M: float = 260.0
const STALL_S: float = 8.0
const SKIP_S: float = 30.0
const RING_M: float = 18.0
const ARRIVE_M: float = 2.5
const PASS_M: float = 4.0
const PASS_TIGHT_M: float = 2.5  # beside a building: past a parked robot's separation, short of cutting its corner
const LOG_KEYS: Array[String] = ["junk", "bales", "hauled", "cells", "planted", "watered", "dumps", "refills", "idle_s", "stall_s", "unstuck"]

var grid: SphereGrid
var cells: SphereCells
var field: SphereField
var surface: SphereSurface
var swarm: SphereSwarm
var streamer: SphereStreamer
var junk_view: Node  # hide_piece(pid)
var focus: Node3D  # Lumi (null: every robot is far)
var hub_cell: int = -1
var depot_cell: int = -1
## Hub region size in rings: scales with the planet's area per hub (SphereWork.rings_for).
var rings: int = SphereWork.REGION_RINGS
var planet_id: String = "verdance"
var visuals: bool = true
## Seconds between far-crew steps (records are cheap; a step can be any length).
var far_every: float = 0.25
## [X005] Far robots take turns: split by roster slot into this many groups, one group every
## far_every / far_turns seconds, so no frame steps the whole far crew (F094, O251). Each robot
## still steps about once per far_every and is handed all the time since its own last step.
var far_turns: int = 4
## [X005] Past this many far robots per turn, more turns (up to FAR_TURNS_MAX). 0: fixed far_turns.
var far_per_turn: int = 240
## A far cleaner on a tile with no real pieces is stepped when its tile or hopper is due to
## finish, and at least this often (_far_work_wait). far_every or less: every far step, as before.
var far_work_every: float = 2.0
const FAR_WORK_CREW: int = 500
const FAR_WORK_MAX_S: float = 8.0
const FAR_TURNS_MAX := 16
var units: Array[Dictionary] = []
var bales: Array[Dictionary] = []  # {id, cell, value, claimed}
## Painted Command zones: role -> {cell: true}. Empty = the whole hub region.
var zones: Dictionary = {}
var _pending_area: Dictionary = {}  # Only real work should trigger a completion cue.
## A cleaner goes on within this many rings of the painted patch it worked.
const STAY_RINGS: int = 2
## A cleaner sweeping unpainted ground beside a painted patch answers open
## paint elsewhere after at most this long (plus the tile it is on).
var sweep_bound_s: float = 90.0
## Ground beside a patch that a bounded sweeper left for paint: hub -> {cell: true}.
## Served before ordinary work once no paint is open, oldest area first.
var _owed: Dictionary = {}
var _patches: Dictionary = {}  # painted clean cell -> {cells, area} of its edge-connected patch
var cashed: float = 0.0
var depots: Dictionary = {}  # hub cell -> depot cell
## Exact drop-off points (unit directions) per hub cell, e.g. the Depot's spot on the start pad.
var depot_points: Dictionary = {}
var spend_seeds: bool = true
## Near budget: at most this many real SphereBots; past it the farthest near robots are records
## too (a Fabricator fleet of hundreds stays cheap even right around Lumi).
var max_near: int = 48
## Dev: the terrain, so the report can recount cleaned hexes the way a reload does.
var terrain_for_recount: SphereTerrain
var _touched: Dictionary = {}  # dev: cells the crew wrote
## Robot looks (owner: designed per type at the Locker, worn by every robot of that type, the
## Fabricator's included). Every globe robot that becomes real is dressed by dress(): the equipped
## livery (systems/liveries.gd, as on the flat fleet) and then each hook here, called as
## hook.call(body: Node3D, visual: Node3D, type_id: String, tier: int). The Locker's per-type
## design registers itself with SphereCrew.dress_hooks.append(...).
static var dress_hooks: Array[Callable] = []

## [v6crew] Every hub site's cell on this globe (set by the slice). A robot belongs to one hub:
## it cleans that hub's region, its haulers fetch bales there and unload at that hub's drop point.
var hubs: PackedInt32Array = PackedInt32Array()
## [v6crew] What each hub's crew did since Lumi last stood there: hub -> {cells, cubes, bales, t}.
var hub_log: Dictionary = {}
## [v6crew] Seconds a newly built robot spends on its hello (roll out, look around) before work.
const HELLO_S: float = 3.4
const HELLO_ROLL_M: float = 3.2
## [v6crew] Haulers only fetch bales this far past their hub region, and only use a scale this near.
const HAUL_REACH_M: float = 600.0
## [v6crew] hub -> true while bales pile up there for want of Haul Bugs (CrewTalk.needs_hauler, 1 Hz).
var short_haul: Dictionary = {}
var _talk_t: float = 0.0
var _zone_hub: Dictionary = {}  # [v6crew] "role|hub" -> {cell: true}: the painted cells in that hub's region
## Older saves have one limit per job. A local choice overrides that
## default for "role|hub" only. Zero explicitly calls the whole local crew.
var zone_n: Dictionary = {}
var _paint_added: Dictionary = {}
var _assign_dirty: bool = true
var _assign_t: float = 0.0
const ASSIGN_EVERY_S: float = 0.4
## [v8bot] Robots ranked by travel distance to a zone: only this many past n are routed (the rest by
## straight distance), so a Fabricator fleet stays cheap.
const ASSIGN_ROUTE_EXTRA: int = 4
const NO_ZONE_ROUTE_M := 100000.0

var _claimed: Dictionary = {}  # cell -> unit name
## Roster slots awaiting their first job search on arrival or Continue.
## A shuttle passenger greets the yard before looking for work.
var _first_jobs := {}
## A completed search with no free job is shared by the waiting workers at
## that hub. One deadline per job type. A clear yard also keeps its exact
## land IDs until the next sweep, so only local changes wake the island check.
var _empty_work: Dictionary = {}
## Far robots that found nothing several times in a row: hub -> {slot: unit}. They look less and less
## often, and at once when something near their base becomes work (_wake). Late in a planet hundreds of
## them looked every second, which was half of a slow computer's time.
var _waiting: Dictionary = {}
const LOOK_REST_S: float = 16.0  # the longest a robot or a base goes without a look
const LOOK_REST_HAUL_S: float = 4.0  # bales are given back in many ways, so a driver looks more often
const NO_WORK: Array[String] = ["zone clean", "nothing to plant", "nothing to water", "no lake junk", "no bales"]
var _skim_hint: Dictionary = {}  # hub -> last floating pickup in a hiring preview
var _home_blocks: Dictionary = {}
var _home_retry := 0.0
var _surveys: Dictionary = {}  # woken Verdance hub -> exact survey cells, including the perimeter
var _left: Dictionary = {}  # cell -> work target (junk left 0..1) while robots work it
var _skip: Dictionary = {}  # cell -> time it may be claimed again
var _bale_seq: int = 0
var _far_acc: float = 0.0
var _far_next: int = 0  # [X005] the group whose turn is next
var _far_due: int = 0  # [X005] groups due this frame, from _far_first on
var _far_first: int = 0
var _far_k: int = 1  # [X005] groups in the current round
var _t: float = 0.0
var _next_delivery_fx := 0.0
var _report_done: bool = false
var _names: int = 0
var _near_n: int = 0
var _near_list: Array[Dictionary] = []  # the robots with a body, in roster order (_promote, _demote)
var _trade_at: float = 0.0  # when to look again whether a robot without a body is closer (_trade_bodies)
var _far_groups: Array[Array] = []  # this round's far groups: the roster by slot % _far_k
var _far_groups_n: int = 0
## Site buildings (SphereObstacles): key -> circles [[dir, radius_m], ...]; cells under them.
var _site_obs: Dictionary = {}
var _steer_only: Dictionary = {}  # keys of _site_obs that close no hex (set_obstacles close_hexes false)
var _yard_walls := {}  # hub cell -> obstacle lookup independent of Lumi's position
var blocked: Dictionary = {}  # cell -> true
## Near bales as real JunkCubes (only with visuals).
var bale_view: SphereBales
var tending := CrewTending.new(self)  # planting and watering, step by step
var _obs_t: float = 0.0
var _evict: bool = false  # new buildings: move robots that stand inside one out (once)
const OBSTACLE_RANGE_M: float = 500.0


## [v3qa] The crew in play (Goals.zone_hex_count reads its painted zones: the "Send your robot to
## work" step never finished on the globe, its zones aren't in GameState.world.orders).
static var active: SphereCrew = null


## [v3qa] Cells painted into any role's zone.
func zone_cells() -> Dictionary:
	var out: Dictionary = {}
	for r: Variant in zones:
		for c: Variant in (zones[r] as Dictionary):
			out[int(c)] = true
	return out


func _exit_tree() -> void:
	_yard_drive.close()
	if active == self:
		active = null


func setup(p_grid: SphereGrid, p_cells: SphereCells, p_field: SphereField, p_surface: SphereSurface, p_swarm: SphereSwarm = null, p_streamer: SphereStreamer = null, p_planet: String = "verdance") -> void:
	active = self  # [v3qa]
	planet_id = p_planet
	rings = SphereWork.rings_for(p_grid, p_planet)
	if get_node_or_null("BotSolids") == null:
		var solids := BotSolids.new()
		solids.name = "BotSolids"
		solids.crew = self
		add_child(solids)
	if visuals and bale_view == null:
		bale_view = SphereBales.new()
		bale_view.name = "Bales"
		bale_view.crew = self
		add_child(bale_view)
	grid = p_grid
	if cells != null and cells.cell_changed.is_connected(_work_changed):
		cells.cell_changed.disconnect(_work_changed)
	_empty_work.clear()
	_waiting.clear()
	_inside.clear()  # yard discs belong to one grid
	_skim_hint.clear()
	_surveys.clear()
	_home_blocks.clear()
	_home_retry = 0.0
	_land.clear()
	_frontiers.clear()
	_islands.clear()
	cells = p_cells
	cells.cell_changed.connect(_work_changed)
	field = p_field
	surface = p_surface
	swarm = p_swarm
	streamer = p_streamer


## Only inland Bellford has the two-bank assignment. Saved older layouts keep their region.
func set_banks(shore_version: int, town: Bellford) -> void:
	_empty_work.erase(hub_cell)
	_wake(hub_cell)
	_home_blocks.clear()
	_home_retry = 0.0
	if shore_version >= 5 and town != null and town.bridge != null:
		_forget_roads(hub_cell)
		crossing = BellfordRoute.new(grid, hub_cell, town)


# --- Spawning, queries ----------------------------------------------------------------------

var _smart_for: String = "?"
var _smart: bool = false


var _ground_for: String = "?"
var _ground: float = 1.0
var _late_for: String = "?"
## A heap a robot took a piece from is stacked again at once near Lumi. Further off it waits for the pieces
## taken in the meantime, so three robots on one heap don't have it laid three times: hex -> when.
const RESTACK_NEAR_M: float = 30.0
const RESTACK_S: float = 0.5
var _restack: Dictionary = {}
var _late_until: int = 0
var _late: float = 1.0
var _late_seen: float = 1.0
var _late_unseen: float = 1.0
static var _late_cfg: Dictionary = {}


## How fast a cleaner works on this planet's ground, of its own rate: a planet's "crew_work" (1 when
## it names none, as on Verdance and Ochre). Frost, deep water and heavy scrap slow the robots made
## elsewhere; the planet's own robot (Frost Plow, Dredger, Scrap Cutter) is built for it and is not.
func ground_pace(type_id: String) -> float:
	if _ground_for != planet_id:
		_ground_for = planet_id
		_ground = clampf(float(PlanetCfg.value(planet_id, "crew_work", 1.0)), 0.1, 1.0)
	return 1.0 if _ground == 1.0 or PlanetRobots.planet_of(type_id) == planet_id else _ground


## A crew's speed by how clean its planet is (data/crew_pace.json): 1 on Verdance. On a later planet
## the big crews out of sight start slow, so the story and Lumi carry the way to the next planet, and
## work faster once it is open. One more robot helps in full at any time. This is the pace of the bases
## and of trips away.
func late_pace() -> float:
	_read_late()
	return _late


## The pace of one robot: its own in Lumi's sight ("pace"), else "unseen". Most of a robot's time goes
## into the way from hex to hex, which no pace changes, so nothing seems to change as Lumi comes near.
func late_pace_of(u: Dictionary) -> float:
	_read_late()
	return _late_seen if u.get("bot") != null else _late_unseen


func _read_late() -> void:
	# Twice a second: the share clean moves slowly, and every working robot asks each frame.
	var now := Time.get_ticks_msec()
	if _late_for == planet_id and now < _late_until:
		return
	_late_until = now + 500
	_late_for = planet_id
	var clean := Homeward.stored_pct(Homeward.planet_index(planet_id))
	_late = late_pace_at(planet_id, clean)
	_late_seen = late_pace_at(planet_id, clean, "pace")
	_late_unseen = late_pace_at(planet_id, clean, "unseen")


## The points of a later planet's pace, by share clean: "way" until its way onward is open, "after"
## from then on. From its planet.json "late_work", or data/crew_pace.json "planets", or the shared ones.
static func late_points(pid: String) -> Array:
	if pid == "verdance" or not PlanetCfg.has(pid):
		return []
	if _late_cfg.is_empty():
		_late_cfg = Economy.read_json("res://data/crew_pace.json")
	var own: Dictionary = (_late_cfg["planets"] as Dictionary).get(pid, _late_cfg["late_work"])
	own = PlanetCfg.value(pid, "late_work", own)
	return own["after" if Homeward.beat_done("%s_exit" % pid) else "way"]


## `key`: "pace" (robots in sight), "unseen" (robots out of sight) or "away" (bases and trips away).
static func late_pace_at(pid: String, clean: float, key: String = "away") -> float:
	var points := late_points(pid)
	if points.is_empty():
		return 1.0
	var last: Dictionary = points[0]
	for p: Dictionary in points:
		if clean < float(p["at"]):
			var from: float = float(last["at"])
			return lerpf(float(last[key]), float(p[key]), clampf((clean - from) / maxf(float(p["at"]) - from, 0.0001), 0.0, 1.0))
		last = p
	return float(last[key])


func work_rate(type_id: String, tier: int) -> float:
	return CrewRate.unit_rate(type_id, tier) * ground_pace(type_id) * late_pace()


## A robot as the landing counts its time away: at the same rate to_dict() saves for the map, with this
## planet's pace in it. At its bare rate the landing paid more than the map had promised.
func away_robot(u: Dictionary) -> Dictionary:
	var r := CrewRate.away_robot(u["type"], u["tier"], u["role"])
	if not r.has("unit_rate"):
		r["unit_rate"] = work_rate(u["type"], u["tier"])
	return r


## [planet-features] "crew_smarts": the crew habits first made for Verdance (names that never
## repeat, a driver checking its bale is still there, Scoopies brushing their lane, deliveries
## that look at each yard's open work). On every planet unless its planet.json says
## "features": {"crew_smarts": false}. Bellford's crossing and islands stay Verdance's own.
func smart() -> bool:
	if _smart_for != planet_id:
		_smart_for = planet_id
		_smart = PlanetCfg.has_feature(planet_id, "crew_smarts")
	return _smart

## The Bay rolls a name and the Fabricator counts workers. A collision
## advances only the suffix, leaving the next roll and roster slot alone.
## Explicit names (including repeats in old saves) bypass this check.
func generated_name(stem: String, serial: int, padded := false) -> String:
	var pattern := "%s-%02d" if padded else "%s-%d"
	var candidate := pattern % [stem, serial]
	if not smart():
		return candidate
	var used := {}
	for u: Dictionary in units:
		used[u["name"]] = true
	while used.has(candidate):
		serial += 1
		candidate = pattern % [stem, serial]
	return candidate


## Assign a Multibot's job before the robot joins the crew or gets its role badge.
func spawn(type_id: String, tier: int, cell: int, hub: int = -1, p_name: String = "", assigned: String = "", start_dir: Vector3 = Vector3.ZERO) -> Dictionary:
	if p_name == "":
		p_name = generated_name(Fleet.NAMES[_names % Fleet.NAMES.size()], _names)
	_names += 1
	var d: Vector3 = _free_spot(start_dir if start_dir != Vector3.ZERO else grid.centers[cell])
	var u: Dictionary = {"name": p_name, "type": type_id, "tier": tier, "role": SphereRobotKinds.role_of(type_id, assigned),
		"hub": hub if hub >= 0 else hub_cell, "hopper": 0.0, "carry": [], "mode": "idle", "job": -1, "bale": -1,
		"work_t": 0.0, "bot": null, "rec": {"dir": d, "heading": SphereMath.any_perpendicular(d), "goal": Vector3.ZERO,
		"path": [], "speed": SphereRobotKinds.speed(type_id, tier), "cell": cell}, "stall_best": INF, "stall_t": 0.0,
		"idle": "", "rescan": 0.0, "log": {}}
	for k: String in LOG_KEYS:
		u["log"][k] = 0.0
	# Transfers keep the same roster entry. Continue spawns every saved
	# worker in order, so its slot is stable even when two names match.
	u["slot"] = units.size()
	u["far_t"] = _t  # [X005] crew time of this robot's last far step (not saved)
	units.append(u)
	_first_jobs[u.slot] = true
	_assign_dirty = true  # [v8bot] a new robot may be one of a zone's nearest
	if _room_for(_focus_dist(d)):
		_promote(u)
	return u


func robots() -> Array[Dictionary]:
	return units


func count(type_id: String) -> int:
	var n: int = 0
	for u: Dictionary in units:
		if u["type"] == type_id:
			n += 1
	return n


func near_count() -> int:
	return _near_n


func is_near(u: Dictionary) -> bool:
	return u["bot"] != null


func unit_dir(u: Dictionary) -> Vector3:
	return (u["bot"] as SphereBot).dir if u["bot"] != null else (u["rec"] as Dictionary)["dir"]


func unit_cell(u: Dictionary) -> int:
	var hint: int = int((u["rec"] as Dictionary).get("cell", 0))
	var c: int = grid.cell_at_from(unit_dir(u), hint)
	(u["rec"] as Dictionary)["cell"] = c
	return c


func _has_goal(u: Dictionary) -> bool:
	if u["bot"] != null:
		return (u["bot"] as SphereBot).has_goal()
	return (u["rec"] as Dictionary).get("goal", Vector3.ZERO) != Vector3.ZERO


func _go(u: Dictionary, cell_path: PackedInt32Array) -> void:
	var dirs: Array[Vector3] = []
	var by_road: bool = crossing != null and str(u["role"]) != "skim"
	if by_road and crossing.on_deck(unit_dir(u)):
		# Saves store the current direction, not a stale route. Finish the crossing on reload.
		dirs.append(crossing.lanes[cell_path[0]][1])
	for i: int in range(1, cell_path.size()):
		if by_road and crossing.lanes.has(cell_path[i]) and crossing.lanes.has(cell_path[i - 1]):
			for ramp: Vector3 in crossing.lanes[cell_path[i]]:
				dirs.append(ramp)
		dirs.append(grid.centers[cell_path[i]])
	if dirs.is_empty():
		dirs.append(grid.centers[cell_path[cell_path.size() - 1]])
	if u["bot"] != null:
		var b: SphereBot = u["bot"]
		var on: Dictionary = {}
		for c: int in cell_path:
			on[c] = true
		u["path_cells"] = on
		b.go_via(pull_path(b.dir, dirs, on, str(u["role"])))
	else:
		var r: Dictionary = u["rec"]
		r["goal"] = dirs.pop_front()
		r["path"] = dirs
	u["stall_best"] = INF
	u["stall_t"] = 0.0


# --- [v6crew] Straight runs: string-pulling the hex path ------------------------------------------
# A* over hexes goes centre to centre, so a run that isn't along a hex axis zig-zags (60 degree
# kinks every 17 m), and the last hop to a bale beside a cell centre doubled back. A near robot
# now skips every waypoint it can reach in a straight line over open ground (cells on its own
# path, or passable ones, and clear of building circles), so Haul Bugs drive in long straight runs.

const PULL_STEP_M: float = 4.0
const PULL_LOOKAHEAD: int = 10
const PULL_CLEAR_M: float = 1.1


## Waypoints (unit directions) with the ones a straight run can skip removed; the last is kept.
func pull_path(from: Vector3, dirs: Array[Vector3], on: Dictionary, role: String) -> Array[Vector3]:
	if dirs.size() < 2:
		return dirs
	var out: Array[Vector3] = []
	var at: Vector3 = from
	var i: int = 0
	while i < dirs.size():
		var j: int = mini(dirs.size() - 1, i + PULL_LOOKAHEAD)
		if crossing != null:
			for k: int in range(i, j):
				if crossing.ramps.has(dirs[k]):
					j = k
					break
		while j > i and not clear_run(at, dirs[j], on, role):
			j -= 1
		out.append(dirs[j])
		at = dirs[j]
		i = j + 1
	return out


## True when a robot can drive straight from `a` to `b` (unit directions).
func clear_run(a: Vector3, b: Vector3, on: Dictionary, role: String) -> bool:
	var len_m: float = a.angle_to(b) * surface.radius
	if len_m < 0.5:
		return true
	var n: int = maxi(2, ceili(len_m / PULL_STEP_M))
	var hint: int = grid.cell_at(a)
	for k: int in range(1, n):
		var p: Vector3 = a.slerp(b, float(k) / float(n)).normalized()
		hint = grid.cell_at_from(p, hint)
		if not on.has(hint):
			if blocked.has(hint) or (role != "skim" and cells.state[hint] == 5):
				return false
	return _clear_of_walls(a, b, len_m)


func _clear_of_walls(a: Vector3, b: Vector3, len_m: float, walls: SphereSwarm = null, clearance: float = PULL_CLEAR_M) -> bool:
	if walls == null:
		walls = swarm
	var obs: Array = walls.obstacles_near(a.slerp(b, 0.5).normalized(), len_m * 0.5 + 6.0) if walls != null else []
	for o: Array in obs:  # exact distance from each prop's centre to the run (small kit included)
		if arc_dist_m(a, b, o[0]) < float(o[1]) + clearance:
			return false
	return true


## A building over a hex centre can close a whole block to A*, even with
## a street beside it. Check the actual walls and a dry lane one metre
## either side. A failed check leaves the full land route in place.
func _dry_street(a: Vector3, b: Vector3, walls: SphereSwarm = null) -> bool:
	var len_m := a.angle_to(b) * surface.radius
	if not _clear_of_walls(a, b, len_m, walls):
		return false
	var side := a.cross(b).normalized() / surface.radius
	var n := maxi(1, ceili(len_m))
	var c := grid.cell_at(a)
	for i: int in n + 1:
		var p := a.lerp(b, float(i) / n)
		c = grid.walk(p, c)
		if cells.state[c] == 5 or cells.state[grid.walk(p + side, c)] == 5 or cells.state[grid.walk(p - side, c)] == 5:
			return false
	return true


## Only try this on conspicuous detours in a visible town, after path
## pulling. Test the straight street, then bends half a hex or a hex out.
func _haul_street(b: SphereBot, d: Vector3) -> void:
	if b.path.size() < 2 or swarm == null or swarm.obstacles.is_empty():
		return
	var direct := b.dir.angle_to(d) * surface.radius
	if direct > LOCAL_ROUTE_M or b.distance_to_goal() < 2.0 * direct + GlobeSpec.HEX_M:
		return
	if _dry_street(b.dir, d):
		b.go_via([d])
		return
	var side := b.dir.cross(d).normalized() / surface.radius
	for metres: float in [8.0, -8.0, 16.0, -16.0]:
		for t: float in [0.5, 1.0 / 3.0, 2.0 / 3.0]:
			var turn := (b.dir.lerp(d, t) + side * metres).normalized()
			if _dry_street(b.dir, turn) and _dry_street(turn, d):
				b.go_via([turn, d])
				return


## A distant driver queued for a pile can otherwise drive back to the
## centre of the same block before every pickup. Skip only that one
## waypoint, checking the actual walls even after Lumi leaves town.
func _short_haul(rec: Dictionary) -> void:
	var at: Vector3 = rec["dir"]
	var via: Vector3 = rec["goal"]
	var end: Vector3 = rec["path"][0]
	var direct := at.angle_to(end) * surface.radius
	if direct > 25.0 or (at.angle_to(via) + via.angle_to(end)) * surface.radius <= direct + 0.25:
		return
	if crossing.ramps.has(via) or crossing.ramps.has(end) or crossing.on_deck(at) or crossing.on_deck(end):
		return
	var walls := _walls_at(hub_cell)
	if not walls.obstacles.is_empty() and _dry_street(at, end, walls):
		rec["goal"] = end
		(rec["path"] as Array).clear()


## The two streets beside Bellford's yard run between blocks whose centres
## can all be closed to the hex search. Only replace a big detour on the
## yard end of the route. Keep both deck waypoints and the far bank intact.
func _yard_street(u: Dictionary) -> void:
	var bot: SphereBot = u["bot"]
	var tail: Array = bot.path if bot else u["rec"]["path"]
	if not _site_obs.has("site0"):
		return
	if tail.size() < 2:
		if bot == null and tail.size() == 1 and u["mode"] in ["to_bale", "to_depot"]:
			_short_haul(u["rec"])
		return
	var at := unit_dir(u)
	var yard := grid.centers[hub_cell]
	var returning := yard.angle_to(tail.back()) * surface.radius < CityLayout.PITCH
	if returning == (yard.angle_to(at) * surface.radius < CityLayout.PITCH):
		return  # only one endpoint should be beside the yard
	var path: Array[Vector3] = [at, bot.goal if bot else u["rec"]["goal"]]
	path.append_array(tail)
	if returning:
		path.reverse()
	var length := 0.0
	var n := 0
	while n + 1 < path.size():
		length += path[n].angle_to(path[n + 1]) * surface.radius
		n += 1
		if crossing.ramps.has(path[n]):
			break
	var a := path[0]
	var b := path[n]
	if length < 1.5 * a.angle_to(b) * surface.radius + GlobeSpec.HEX_M:
		return
	var geo := BellfordRiver.frame(yard, surface.radius)
	var end := BellfordRiver.to_site(geo, b)
	if absf(end.x) < CityLayout.PITCH * 2.0 or absf(end.x) < absf(end.y):
		return
	# A distant crew has no local avoidance list. Keep the same wall and
	# shoreline checks for both bodies and records, even when Lumi leaves.
	var walls := _walls_at(hub_cell)
	if walls.obstacles.is_empty():
		return
	var lane := CityLayout.PITCH * 0.5 if end.y >= 0.0 else -CityLayout.PITCH * 0.5
	var edge := VerdanceSite.START_EXTENT + CityLayout.PITCH
	var turn := BellfordRiver.to_dir(geo, Vector2(clampf(end.x, -edge, edge), lane))
	if not _dry_street(turn, b, walls):
		return
	for x: float in [0.0, BellfordRiver.to_site(geo, a).x, signf(end.x) * CityLayout.PITCH * 0.5]:
		var entry := BellfordRiver.to_dir(geo, Vector2(x, lane))
		if not _dry_street(a, entry, walls) or not _dry_street(entry, turn, walls):
			continue
		if (a.angle_to(entry) + entry.angle_to(turn) + turn.angle_to(b)) * surface.radius >= length - GlobeSpec.HEX_M:
			continue
		var via: Array[Vector3] = [a, entry, turn]
		via.append_array(path.slice(n))
		if returning:
			via.reverse()
		via.pop_front()
		if bot:
			bot.go_via(via)
		else:
			u["rec"]["goal"] = via.pop_front()
			u["rec"]["path"] = via
		return


## Distance in metres from point `p` to the great-circle arc a-b (all unit directions).
func arc_dist_m(a: Vector3, b: Vector3, p: Vector3) -> float:
	# The chord between two street corners 144 m apart runs 1.4 m below
	# Verdance's surface. A small post directly on the road could look clear.
	var normal := a.cross(b).normalized()
	if a.cross(p).dot(normal) <= 0.0 or p.cross(b).dot(normal) <= 0.0:
		return minf(a.angle_to(p), b.angle_to(p)) * surface.radius
	return asin(minf(1.0, absf(p.dot(normal)))) * surface.radius


# --- [orbC] Stations, outposts and water on the globe (ORBIT_PARITY) -------------------------

const WATER_PER_CELL: float = 4.0
## Set by the slice: puts a JunkCube into the world (haulers unloading on the conveyor).
var add_cube_fn: Callable
## The world (outposts, stations, depot).
var world: Node


func _tank(u: Dictionary) -> float:
	var t: float = _stat(str(u["type"]), "tank", int(u["tier"]))
	return t if t > 0.0 else 20.0


func _baler() -> Node:
	var st: Stations = Stations.of(self)
	return st.baler if st != null else null


## The hopper is full: tip it into the auto-baler when one stands within its service range (near
## robots, as the flat Stations.claim_dump), else drop a bale here. True if it left for the baler.
func _hopper_full(u: Dictionary) -> bool:
	var bl: Node = _baler()
	if bl != null and u["bot"] != null and str(u["role"]) == "clean":
		var st: Stations = Stations.of(self)
		var rng: float = float(st.def("auto_baler").get("service_range", 34.0))
		var p: Vector3 = (u["bot"] as SphereBot).global_position
		if p.distance_to((bl as Node3D).global_position) <= rng and bl.call("can_accept", float(u["hopper"])):
			_drop_job(u)
			var dp: Vector3 = bl.call("dump_point")
			if _route_to(u, grid.cell_at(dp), "to_baler"):
				_append_goal(u, surface.up_at(dp))
				return true
	if _bank_full(u):
		_drop_job(u)
		u["idle"] = "bank full"
		return true
	_drop_bale(u)
	return false


## Junk units as baler contents (type -> volume), mixed by the junk types' weights.
func _hopper_contents(units: float) -> Dictionary:
	var out: Dictionary = {}
	var wsum: float = 0.0
	for id: String in Economy.junk_ids:
		wsum += float(Economy.junk_types[id].get("weight", 1.0))
	for id: String in Economy.junk_ids:
		out[id] = units * float(Economy.junk_types[id].get("weight", 1.0)) / maxf(wsum, 0.001)
	return out


## Where a hauler unloads: the nearest working scale (the Depot or an outpost's, as the flat
## Outposts.nearest_depot), and for a near hauler the conveyor's hopper when Stations.haul_drop
## says it is closer. Returns a unit direction; sets u["drop"].
## [v14qa] The conveyor's hopper (world) when a Haul Bug stands within reach of it, else ZERO (the
## bales are then sold as at the Depot: never dropped loose on the pad).
const HOPPER_REACH_M: float = 5.0


static func conveyor_drop_point(bot: Variant) -> Vector3:
	if not (bot is Node3D) or not is_instance_valid(bot):
		return Vector3.ZERO
	var st: Stations = Stations.of(bot as Node3D)
	if st == null or st.conveyor == null or not is_instance_valid(st.conveyor):
		return Vector3.ZERO
	var hp: Vector3 = st.conveyor._g(st.conveyor.hopper_pos())
	return hp if (bot as Node3D).global_position.distance_to(hp) < HOPPER_REACH_M else Vector3.ZERO


## The hopper pad holds four bales lying side by side (it is 1.8 m square, a bale 0.6 m).
const HOPPER_SLOTS: Array[Vector2] = [Vector2(-0.42, -0.42), Vector2(0.42, -0.42), Vector2(-0.42, 0.42), Vector2(0.42, 0.42)]
const HOPPER_SLOT_CLEAR_M: float = 0.5


## The free spots (world) on the conveyor's hopper pad for a Haul Bug in reach of it: at most
## `n`, none where a bale lies already. A load used to be stacked in one column, 0.7 m apart: 7
## bales stood 4.7 m high (9 after the carry upgrades: 7.5 m, `[bales] WARN 9 bales in the air` in
## a soak), fell off the pad, lay round it, became the crew's again and were fetched and stacked
## again while 43 bales waited at base 1.
static func conveyor_drop_spots(bot: Variant, n: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if n <= 0 or conveyor_drop_point(bot) == Vector3.ZERO:
		return out
	var cv: Conveyor = Stations.of(bot as Node3D).conveyor
	var lying: Array[Vector3] = []
	for c: Node in cv.get_tree().get_nodes_in_group("junk_cube"):
		var jc: JunkCube = c as JunkCube
		if jc != null and not jc.carried and not jc.claimed and not jc.is_queued_for_deletion() and cv.pad_contains(jc.global_position):
			lying.append(cv._l(jc.global_position))
	for s: Vector2 in HOPPER_SLOTS:
		if out.size() >= n:
			break
		var lp: Vector3 = cv.hopper_pos() + Vector3(s.x, 0.5, s.y)
		var free: bool = true
		for q: Vector3 in lying:
			if Vector2(q.x - lp.x, q.z - lp.z).length() < HOPPER_SLOT_CLEAR_M:
				free = false
				break
		if free:
			out.append(cv._g(lp))
	return out


## The world keeps the first bin. Later towns have a separate local pad.
func _yard_scale(hub: int) -> Depot:
	if not world:
		return null
	if hub == hub_cell:
		var home := world.get("depot") as Depot
		return home if home and home.standing else null
	var yard := FarYard.of(world)
	return yard.depot(hubs.find(hub)) if yard else null


func _local_posts(hub: int) -> Outposts:
	var posts := world.get("outposts") as Outposts if world else null
	if posts and posts.hub_index == (0 if hub == hub_cell else hubs.find(hub)):
		return posts
	return null


func _nearest_scale(hub: int, here: Vector3) -> Depot:
	var best := _yard_scale(hub)
	var posts := _local_posts(hub)
	if not posts:
		return best
	var pad := surface.up_at(best.global_position) if best else drop_dir(hub)
	var distance := minf(here.angle_to(pad), HAUL_REACH_M / surface.radius)
	for post: Outpost in posts.items:
		if not post.working():
			continue
		var station := surface.up_at(post.scale_depot.global_position)
		var angle := here.angle_to(station)
		if angle < distance and can_haul(hub, grid.cell_at(station)):
			best = post.scale_depot
			distance = angle
	return best


func _haul_target(u: Dictionary) -> Vector3:
	var hub := int(u["hub"])
	var depot := _nearest_scale(hub, unit_dir(u))
	var d := surface.up_at(depot.global_position) if depot else drop_dir(hub)
	u["drop"] = "outpost" if depot and depot.get_parent() is Outpost else ""
	if u["bot"] != null:
		var to: Vector3 = Stations.haul_drop(u["bot"], surface.ground(d))
		if to.distance_to(surface.ground(d)) > 0.5:
			u["drop"] = "conveyor"
			return surface.up_at(to)
	return _drop_spot_at(u, d)


## Refill a Drip's tank: the nearest of the barrel by the Depot, a working outpost's drum and a
## clean lake within a few rings (the flat WaterNet's sources).
func _go_refill(u: Dictionary, here: int) -> bool:
	var me: Vector3 = unit_dir(u)
	var best := Vector3.ZERO
	var best_d: float = INF
	var cands: Array[Vector3] = []
	var dp: Vector3 = depot_points.get(int(u["hub"]), Vector3.ZERO)
	if dp != Vector3.ZERO:
		cands.append(dp)
	if world != null and world.get("outposts") is Outposts:
		for p: Dictionary in (world.get("outposts") as Outposts).refill_points():
			cands.append(surface.up_at(p["pos"]))
	for c: int in grid.cells_around(here, 6):
		if cells.state[c] == 5 and not water_dirty(c):
			cands.append(_shore_of(c))
			break
	for c2: Vector3 in cands:
		var dd: float = me.angle_to(c2)
		if dd < best_d:
			best_d = dd
			best = c2
	if best == Vector3.ZERO:
		u["idle"] = "no water"
		return false
	if _route_to(u, grid.cell_at(best), "to_refill"):
		_append_goal(u, best)
		return true
	return false


## A hauler's own spot by the depot (a ring DROP_RING_M out, one slot per hauler of the hub), clear of
## buildings, so several Haul Bugs unloading at once don't jostle on one point.
func _drop_spot(u: Dictionary) -> Vector3:
	return _drop_spot_at(u, depot_points.get(int(u["hub"]), Vector3.ZERO))


const DROP_SLOTS: int = 6
## [v6crew] Bales and drop spots keep this far off a building circle: a robot dodges at its body
## radius (0.7 m), so a target nearer than that had the seek and the dodge fighting (a wobble).
const HAUL_CLEAR_M: float = 0.95
## A drop spot keeps more room: a hauler parks there, turns and drives off again.
const DROP_CLEAR_M: float = 1.8
const DROP_RING_M: float = 3.4
const OUTER_DROP_RING_M := DROP_RING_M + 1.8


## A hub frame can go to sleep or its scale can be rebuilt during the drive.
## Only a working station at the actual unloading spot can take this load.
func _outpost_at_drop(u: Dictionary) -> Depot:
	var posts := _local_posts(int(u["hub"]))
	if posts:
		var here := unit_dir(u)
		for post: Outpost in posts.items:
			if post.working():
				var pad := surface.up_at(post.scale_depot.global_position)
				if here.angle_to(pad) * surface.radius <= OUTER_DROP_RING_M + ARRIVE_M:
					return post.scale_depot
	return null


func _drop_spot_at(u: Dictionary, dp: Vector3) -> Vector3:
	if dp == Vector3.ZERO:
		return Vector3.ZERO
	# [v6crew] one slot per hauler of the hub (by its place in the crew, not a name hash that let two
	# share a slot), DROP_RING_M out so neighbouring slots are more than a body length apart
	var k: int = 0
	var n: int = 0
	for o: Dictionary in units:
		if str(o["role"]) == "haul" and int(o["hub"]) == int(u["hub"]):
			if is_same(o, u):
				k = n
			n += 1
	var slot: float = (float(k % DROP_SLOTS) + (0.5 if k >= DROP_SLOTS else 0.0)) / float(DROP_SLOTS) * TAU
	var base: Vector3 = SphereMath.any_perpendicular(dp)
	var first: Vector3 = SphereMath.advance(dp, base.rotated(dp, slot), DROP_RING_M / surface.radius)[0]
	if swarm == null or not _inside_building(first, DROP_CLEAR_M):
		return first
	# A prop (a bin, the hopper) stands on this slot: the nearest clear spot round the ring, then
	# a ring further out. (Sliding in toward the Depot left it pressed against the prop.)
	for ring_m: float in [DROP_RING_M, OUTER_DROP_RING_M]:
		for i: int in range(1, 13):
			var a: float = slot + float((i + 1) / 2) * (TAU / 12.0) * (1.0 if i % 2 == 1 else -1.0)
			var at: Vector3 = SphereMath.advance(dp, base.rotated(dp, a), ring_m / surface.radius)[0]
			if not _inside_building(at, DROP_CLEAR_M):
				return at
	return surface.up_at(_approach(surface.ground(first), surface.ground(dp), HAUL_CLEAR_M))


## One more waypoint at the end of the current route (a point inside the last cell).
func _append_goal(u: Dictionary, d: Vector3) -> void:
	if d == Vector3.ZERO:
		return
	if u["bot"] != null:
		var b: SphereBot = u["bot"]
		if b.has_goal():
			# [v6crew] the end point beside a cell centre: pull again so the last hop doesn't double back
			var all: Array[Vector3] = [b.goal]
			all.append_array(b.path)
			all.append(d)
			b.go_via(pull_path(b.dir, all, u.get("path_cells", {}), str(u["role"])))
			if u["role"] == "haul" and int(u["hub"]) != hub_cell and PlanetCfg.uses_towns(planet_id):
				_haul_street(b, d)
		else:
			b.goal = d
	else:
		var r: Dictionary = u["rec"]
		if r.get("goal", Vector3.ZERO) != Vector3.ZERO:
			(r["path"] as Array).append(d)
		else:
			r["goal"] = d
	if crossing != null and u["role"] == "haul" and int(u["hub"]) == hub_cell:
		_yard_street(u)


func _stop(u: Dictionary) -> void:
	if u["bot"] != null:
		var b: SphereBot = u["bot"]
		b.goal = Vector3.ZERO
		b.path.clear()
	else:
		(u["rec"] as Dictionary)["goal"] = Vector3.ZERO
		(u["rec"] as Dictionary)["path"] = []


## A new order and a saved one use the same yard limits, including the route home for bales.
func dispatch_reaches(job: String, hub: int, cell: int, survey: Dictionary) -> bool:
	return _local_cell(hub, cell, region_m() + 60.0, survey) and (job != "clean" or can_haul(hub, cell))


## Preflight before releasing the current job, its progress or its claim.
## `manual` (the player's dispatch): a new stroke on its zone does not cancel it.
func order(u: Dictionary, cell: int, manual: bool = true) -> void:
	if waits(u):
		return
	if cell < 0 or cell >= grid.cell_count() or _claimed.has(cell) or int(u.job) == cell:
		return
	if u.role == "find" and not wants("find", cell):
		return
	var hub := int(u["hub"])
	if u["role"] == "clean" and _local_cell(hub, cell, region_m(), _survey_for(hub)) and not haul_land(hub, cell).has(cell):
		return  # land_cell can redirect a floating bale to shore, never a cleaner's work
	var path := _route_from_worker(u, cell)
	if path.is_empty() or path[-1] != cell:
		return  # A shore fallback is not a route to the selected block.
	_drop_job(u)
	_leave_patch(u)  # a direct order ends a sweep beside an earlier patch
	_first_jobs.erase(u.slot)
	if u.role != "find":
		_claimed[cell] = u["name"]
	u["job"] = cell
	if manual:
		u["ordered"] = cell
	_go(u, path)
	u["mode"] = "go"


# --- [v6crew] Hubs, the hello, hub readouts ----------------------------------------------------

## The hub site nearest a spot on the planet (the crew's own hub when no list is set).
func nearest_hub(d: Vector3) -> int:
	var best: int = hub_cell
	var ba: float = INF
	for h: int in hubs:
		var a: float = grid.centers[h].angle_to(d)
		if a < ba:
			ba = a
			best = h
	return best


## Region radius in metres (claim_dirty's limit).
func region_m() -> float:
	return (rings + 0.5) * 17.35


## Where a hub's haulers unload: its registered drop point, else its depot cell's centre.
func drop_dir(hub: int) -> Vector3:
	var d: Vector3 = depot_points.get(hub, Vector3.ZERO)
	return d if d != Vector3.ZERO else grid.centers[depot_of(hub)]


## A newly built robot says hello: it rolls out of the Bot Bay, looks left and right, then starts
## on the nearest dirty hex by itself (no Command view needed).
func greet(u: Dictionary, exit_dir: Vector3 = Vector3.ZERO) -> void:
	_drop_job(u)
	_first_jobs[u.slot] = true
	u["mode"] = "hello"
	u["work_t"] = 0.0
	u["idle"] = ""
	if u["bot"] != null:
		var b: SphereBot = u["bot"]
		var away := exit_dir if exit_dir != Vector3.ZERO else b.dir - grid.centers[int(u["hub"])]
		var out := SphereMath.tangent_dir(away, b.dir, b.heading)
		var to: Vector3 = _free_spot(SphereMath.advance(b.dir, out, HELLO_ROLL_M / surface.radius)[0])
		b.heading = SphereMath.tangent_dir(to - b.dir, b.dir, b.heading)
		b.go_to_point(surface.ground(to))
		if visuals and is_inside_tree():  # a ring of its job's colour where it rolls out
			Vfx.ring(b.global_position + b.dir * 0.15, 1.8, BotBadge.role_color(str(u["role"])), 0.9)


func _hello(u: Dictionary, dt: float) -> void:
	u["work_t"] = float(u["work_t"]) + dt
	var t: float = float(u["work_t"])
	var b: SphereBot = u["bot"]
	if b == null or t >= HELLO_S:
		if b != null:
			b.look_turn = 0.0
		u["mode"] = "idle"
		u["rescan"] = 0.0
		return
	# Roll out first; once stopped (or after 1.6 s) look left, then right, then go.
	if t > 1.6 or not b.has_goal():
		b.goal = Vector3.ZERO
		b.path.clear()
		var k: float = clampf((t - 1.6) / (HELLO_S - 1.6), 0.0, 1.0)
		b.look_turn = sin(k * TAU) * 1.5


## The painted cells of `role` that lie in `hub`'s region (a zone belongs to the hub it is in).
func zone_for(role: String, hub: int) -> Dictionary:
	var all: Dictionary = zones.get(role, {})
	if all.is_empty():
		return all
	var key: String = "%s|%d" % [role, hub]
	if not _zone_hub.has(key):
		var z: Dictionary = {}
		var lim: float = region_m() + 60.0
		for c: Variant in all:
			if _zone_reaches(hub, int(c), lim):
				z[int(c)] = true
		_zone_hub[key] = z
	return _zone_hub[key]


## Whether painted cell `c` belongs to `hub` (zone_for's rule for one cell).
func _zone_reaches(hub: int, c: int, lim: float = -1.0) -> bool:
	if lim < 0.0:
		lim = region_m() + 60.0
	return hubs.size() <= 1 or grid.distance_m(c, hub) < lim or (crossing != null and hub == hub_cell and crossing.includes(c))


## Planting and watering keep to a painted zone (seeds and water cost something). Cleaning and
## skimming treat it as "here first": once the zone is clean they go on around the hub, so a robot
## never stands idle while there is work in reach.
## While the ground greens by itself they cost nothing, so planters and waterers go on too.
func zone_strict(role: String) -> bool:
	return role in CrewTending.ROLES and not tending.live()


## The work a robot is doing now: its job, or cleaning while a planter or waterer has none.
static func task(u: Dictionary) -> String:
	return str(u.get("task", u["role"]))


## Gives a Multibot another job. "" when done, else the reason ("only": its type has one job,
## "busy": it is stuck, on a ride or has bales on its forks).
func set_job(u: Dictionary, job: String) -> String:
	if str(Economy.robots.get(str(u["type"]), {}).get("role", "")) != "any" or job not in SphereRobotKinds.JOBS:
		return "only"
	if waits(u) or u["mode"] == "passenger" or not (u.get("carry", []) as Array).is_empty():
		return "busy"
	if str(u["role"]) == job:
		return ""
	_drop_job(u)
	_leave_patch(u)
	if float(u["hopper"]) > 0.0:
		_drop_bale(u)
	u["pid"] = -1
	u["role"] = job
	u["called"] = false
	u["idle"] = ""
	u["rescan"] = 0.0
	_assign_dirty = true
	if u["bot"] != null:
		var bd := (u["bot"] as SphereBot).get_node_or_null("Badge") as BotBadge
		if bd != null:
			bd.set_role(job)
	return ""


func _hub_log(hub: int) -> Dictionary:
	if not hub_log.has(hub):
		hub_log[hub] = {"cells": 0.0, "cubes": 0.0, "bales": 0.0, "t": 0.0}
	return hub_log[hub]


## A hub's crew in numbers and one line for menus (the rocket picker's "3 robots working here"):
## {robots, working, idle, hexes_per_hour, bales_waiting, needs_hauler, text, log}. `hub` is the
## hub site's cell (globe.sites[i]["cell"]).
func hub_summary(hub: int) -> Dictionary:
	return CrewTalk.hub_summary(self, hub)


## Robots that belong to a hub.
func hub_robots(hub: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u: Dictionary in units:
		if int(u["hub"]) == hub:
			out.append(u)
	return out


## Bales this base can actually collect. The repaired bridge extends Bellford's
## usual reach. A nearby island may still need a different base. Only the
## hiring advice stops at its threshold. The Bay displays the full count.
func bales_waiting(hub: int, enough: int = 0) -> int:
	var n: int = 0
	for b: Dictionary in hub_bales(hub):
		if str(b.get("claimed", "")) != "":
			continue  # A Haul Bug is already on its way.
		if can_pick_up_bale(hub, int(b["cell"])):
			# Lumi or a scale can take the last bale between visual syncs.
			# The Fabricator checks this count before paying for a driver.
			if bale_view and not bale_view.still_owned(int(b.get("id", -1))):
				continue
			n += 1
			if n == enough:
				break
	return n


## Before a yard has a driver, Lumi's bales may still be loose. Only
## count these for advice. Orders and dispatch use the crew ledger.
func first_driver_waiting(hub: int, enough: int = 0) -> int:
	var waiting := bales_waiting(hub, enough)
	if (enough > 0 and waiting >= enough) or not smart() or not bale_view:
		return waiting
	var staffed := hub == hub_cell
	for u: Dictionary in units:
		if u["hub"] != hub:
			continue
		if SphereBales.available_to_haul(u):
			return waiting
		staffed = true
	if not staffed:
		return waiting
	return waiting + bale_view.loose_at_yard(hub, maxi(0, enough - waiting))


func claims_pending() -> bool:
	return not _first_jobs.is_empty()


## The Fabricator supplies only the sites it can ship to. A Multibot
## joins a crew without a driver as its first hauler. Elsewhere it can
## clean and take waiting bales between jobs.
func can_employ(sites: Array, type_id: String) -> bool:
	var role := SphereRobotKinds.role_of(type_id)
	var multi := type_id == "multibot"
	for site: Dictionary in sites:
		var hub := int(site.cell)
		var job := role
		if multi:
			for u: Dictionary in units:
				if u.hub != hub:
					continue
				if u.role == "haul":
					job = role
					break
				job = "haul"
		if can_employ_at(hub, job, multi, true):
			return true
	return false


## Check an open job without disturbing the crew's reservations. A driver
## can meet a cleaner finishing its last load, even before the bale drops.
## For a paid delivery, even a single bale makes a better destination
## than a smaller crew with nothing left. A new purchase needs more work.
func can_employ_at(hub: int, job: String, multi: bool = false, hiring: bool = false) -> bool:
	if job == "skim" and not multi:
		# The objective card can ask every frame. Recheck the last pickup
		# first, including its reservation, before searching the whole yard.
		var cell := _free_target(int(_skim_hint.get(hub, hub)), hub, region_m(), job)
		if cell >= 0:
			_skim_hint[hub] = cell
		return cell >= 0
	if job != "haul" and not multi:
		return _free_target(hub, hub, region_m(), job) >= 0
	var sources := {}
	var producing := false
	var drivers := 0
	var idle := 0
	for u: Dictionary in units:
		if u.hub != hub:
			continue
		# A Multibot between sweeps can take one waiting bale without
		# changing its cleaning assignment or filling a driver slot.
		if SphereBales.available_to_haul(u) and u.mode == "idle" and u.bale < 0 and u.carry.is_empty():
			idle += 1
		if u.role == "haul":
			drivers += 1
		elif u.role in ["clean", "skim"]:
			if u.hopper > 0.0 or (u.job >= 0 and wants(u.role, u.job)):
				producing = true
			sources[u.role] = true
	# A waiting driver can take the last bale. Do not pay for another
	# simply because a cleaner still has its final block or partial load.
	var covered := idle if hiring else 0
	if bales_waiting(hub, covered + 1) > covered:
		return true
	if job != "haul":
		return _free_target(hub, hub, region_m(), job) >= 0
	if producing and (not hiring or drivers == 0):
		return true
	for role: String in sources:
		if _free_target(hub, hub, region_m(), role) >= 0:
			return true
	return false


## Moves a robot to another hub at once (the rocket carried it): it stands by that hub's drop
## point, says hello and cleans around there from now on.
func transfer(u: Dictionary, hub: int) -> void:
	_drop_job(u)
	if u["bot"] != null:
		_demote(u)
	var slot: float = float(absi(hash(str(u["name"]))) % 8) / 8.0 * TAU
	var dd: Vector3 = drop_dir(hub)
	var at: Vector3 = _free_spot(SphereMath.advance(dd, SphereMath.any_perpendicular(dd).rotated(dd, slot), 4.0 / surface.radius)[0])
	u["hub"] = hub
	_assign_dirty = true  # [v8bot]
	var rec: Dictionary = u["rec"]
	rec["dir"] = at
	rec["heading"] = SphereMath.any_perpendicular(at)
	rec["cell"] = grid.cell_at(at)
	rec["goal"] = Vector3.ZERO
	rec["path"] = []
	if _room_for(_focus_dist(at)):
		_promote(u)
	greet(u)


## Moves up to `n` robots of `type_id` ("" = any type) from one hub to another. Returns how many.
func transfer_some(from_hub: int, to_hub: int, n: int, type_id: String = "") -> int:
	var moved: int = 0
	for u: Dictionary in hub_robots(from_hub):
		if moved >= n:
			break
		if type_id == "" or str(u["type"]) == type_id:
			transfer(u, to_hub)
			moved += 1
	return moved


# --- Graph: jobs by cell id -----------------------------------------------------------------

## Next dirty cell for a robot at `from` working for `hub` (BFS outward, so nearest first),
## inside the hub region (or the role's painted zone). -1 if none.
## [v8bot] `use_zone` false (a robot the zone did not call): its painted cells are left to the
## called robots while there is other work; with nothing else in reach they are taken too.
func claim_dirty(from: int, hub: int, p_rings: int = -1, role: String = "clean", who: String = "", use_zone: bool = true) -> int:
	var zone: Dictionary = zone_for(role, hub)  # [v6crew] the zone cells of this robot's own hub
	var lim: float = ((p_rings if p_rings >= 0 else rings) + 0.5) * 17.35
	var bellford := crossing != null and hub == hub_cell and role == "clean"
	# No available painted work means nothing to prioritize or avoid.
	# Leave the saved brush intact for the moment a painted job reopens.
	if not bellford and role == "clean" and not zone.is_empty() and not _open_paint(zone):
		zone = {}
	if bellford and planet_id == "verdance" and lim == region_m() and Bellford.bridge_fixed() \
			and (_t >= _home_retry or not zone.is_empty()) and HubPlan.next_site(planet_id) < 0:
		# A saved brush stroke outlives its last pickup. Called cleaners
		# get first choice of live orders. Others leave those cells free.
		if not zone.is_empty():
			if not _open_paint(zone):
				zone = {}
			elif use_zone:
				var painted := _claim_in(from, hub, lim, role, who, zone)
				if painted >= 0:
					return painted
				zone = {}
		if _t >= _home_retry:
			var block := _home_target(from, lim, who, zone)
			if block >= 0:
				return block
	if bellford and zone.is_empty():
		var bank := crossing.preferred()
		if not bank.is_empty():
			var start := crossing.search_from(from, bank, cells.state[from] == 5)
			var pick := _claim_in(start, hub, lim, role, who, bank, {}, true)
			if pick >= 0:
				return pick
	if not use_zone and not zone.is_empty():
		var oc: int = _claim_in(from, hub, lim, role, who, {}, zone)
		return oc if oc >= 0 else _claim_in(from, hub, lim, role, who, {})
	if not zone.is_empty() and not zone_strict(role):  # [v6crew] "here first": zone, then the region
		var zc: int = _claim_in(from, hub, lim, role, who, zone)
		if zc >= 0:
			return zc
		zone = {}
	if zone.is_empty() and role in ["clean", "skim"]:
		# Finish what was started first. A call, order, transfer or stall can take a robot off a hex
		# part way through. Nothing else returns to it before the nearest-first search does.
		var started := _started_cells(hub, lim, role)
		if not started.is_empty():
			var resume := _claim_in(from, hub, lim, role, who, started)
			if resume >= 0:
				return resume
	return _claim_in(from, hub, lim, role, who, zone)


## Unclaimed hexes in `hub`'s region that a robot left part way through (work_cell's targets).
func _started_cells(hub: int, lim: float, role: String) -> Dictionary:
	var out := {}
	for c: int in _left:
		if not _claimed.has(c) and grid.distance_m(c, hub) < lim and wants(role, c):
			out[c] = true
	return out


## Skip a search for a finished or fully claimed order.
func _open_paint(zone: Dictionary) -> bool:
	for c: int in zone:
		if cells.is_dirty(c) and not _claimed.has(c) and float(_skip.get(c, -1.0)) < _t and not _paint_waits(c):
			return true
	return false


## Painted trash with no land way from any base it belongs to: an island, or the far bank while the
## bridge is down. It keeps its paint but holds no order open and calls nobody. It is work again as
## soon as a road reaches it. haul_land remembers each base's roads, so this is a lookup.
func _paint_waits(c: int) -> bool:
	if not cells.is_dirty(c):
		return false
	if hubs.is_empty():
		return not haul_land(hub_cell, c).has(c)
	for hub: int in hubs:
		if _zone_reaches(hub, c) and haul_land(hub, c).has(c):
			return false
	return true


## This is a priority within the existing road network. Preserve the
## ordinary Bellford search for paid work outside the survey afterwards.
func _home_target(from: int, lim: float, who: String, avoid: Dictionary) -> int:
	if _home_blocks.is_empty():
		for c: int in grid.cells_around(hub_cell, SiteManager.REGION_RINGS):
			if not cells.has_flag(c, SphereCells.F_HUB) and _local_cell(hub_cell, c, lim, {}):
				_home_blocks[c] = true
	if not _home_blocks.is_empty():
		var start := from if _home_blocks.has(from) else hub_cell
		var pick := _claim_in(start, hub_cell, lim, "clean", who, _home_blocks, avoid)
		if pick >= 0:
			return pick
	# Only a full search can speak for the whole crew. An uncalled
	# cleaner may have skipped a painted block that is still available.
	if avoid.is_empty():
		_home_retry = _t + 10.0
	return -1


## Match OrbitCrews._land_rings after a landmark wakes. A distance disc
## misses the corners of the survey and can include uncounted streets.
## Keep the ordinary range too. Bellford uses its own two-bank routes.
func _survey_for(hub: int) -> Dictionary:
	if (hub == hub_cell and crossing != null) or rings >= SiteManager.REGION_RINGS:
		return {}
	if not _surveys.has(hub):
		var site := hubs.find(hub)
		if site < 0 or (site > 0 and not HubPlan.woken(site)):
			return {}
		var survey := {}
		for c: int in grid.cells_around(hub, SiteManager.REGION_RINGS):
			survey[c] = true
		_surveys[hub] = survey
		# A crew may have exhausted the smaller search just before waking.
		_empty_work.erase(hub)
		_wake(hub)
		_islands.erase(hub)
	return _surveys[hub]


func _local_cell(hub: int, c: int, lim: float, survey: Dictionary) -> bool:
	return grid.distance_m(c, hub) < lim or survey.has(c) or (crossing != null and hub == hub_cell and crossing.includes(c))


## A new target or a released claim wakes the right yard immediately. A
## cleaner still working its hex cannot offer that hex to another robot.
func _work_changed(c: int) -> void:
	if (_empty_work.is_empty() and _waiting.is_empty()) or _claimed.has(c):
		return
	var role := "clean" if cells.is_dirty(c) else ("skim" if water_dirty(c) else tending.may_want(c))
	if role == "":
		return
	for hub: int in _empty_work:
		var yard: Dictionary = _empty_work[hub]
		# The island check also covers the outer ring beyond the search
		# disc. A streaming flag on a different base cannot invalidate it.
		if role == "clean" and yard.has("clear_land") and (yard["clear_land"] as PackedInt32Array).has(c):
			yard.erase("clear_land")
		var survey: Dictionary = _surveys.get(hub, {}) if role == "clean" else {}
		if yard.has(role) and _local_cell(hub, c, float(yard["radius"]), survey):
			yard.erase(role)
			yard.erase(role + "_n")
	for hub: int in _waiting.keys():
		if _local_cell(hub, c, region_m(), _surveys.get(hub, {})):
			_wake(hub)


## Nothing to do again. A robot in sight looks once a second as ever, a far one after its third try in
## vain waits longer each time.
func _look_later(u: Dictionary) -> void:
	u["rescan"] = 0.6 + randf() * 0.4
	var tries: int = int(u.get("tries", 0)) + 1
	u["tries"] = tries
	if u["bot"] != null or tries <= 3 or not str(u["idle"]) in NO_WORK:
		return
	var most: float = LOOK_REST_HAUL_S if str(u["role"]) == "haul" else LOOK_REST_S
	u["rescan"] = minf(pow(2.0, mini(tries, 8) - 3), most) * (0.8 + randf() * 0.4)
	(_waiting.get_or_add(int(u["hub"]), {}) as Dictionary)[u.get("slot", 0)] = u


## Something to do near this base: who waits there looks again within a second.
func _wake(hub: int) -> void:
	if not _waiting.has(hub):
		return
	for u: Dictionary in (_waiting[hub] as Dictionary).values():
		u["rescan"] = minf(float(u["rescan"]), randf())
		u["tries"] = 1
	_waiting.erase(hub)


func _rest_search(hub: int, role: String, lim: float) -> void:
	# Stagger fallback checks for bulk terrain changes across far ticks.
	# A temporarily unreachable target must get its usual retry first.
	# Each look in vain is followed by a longer rest: _work_changed ends it when something turns up.
	var tries: int = int((_empty_work.get(hub, {}) as Dictionary).get(role + "_n", 0))
	if role in CrewTending.ROLES and tending.unsure():
		tries = 0
	var until := _t + minf(2.0 * pow(2.0, mini(tries, 6)), LOOK_REST_S) + float(maxi(0, hubs.find(hub))) * far_every
	for c: int in _skip.keys():
		if float(_skip[c]) >= _t:
			until = minf(until, float(_skip[c]))
		else:
			_skip.erase(c)  # over: it stayed for the rest of the session, one for every hex ever given up on
	if not _empty_work.has(hub) or float(_empty_work[hub]["radius"]) != lim:
		_empty_work[hub] = {"radius": lim}
	if role == "clean":
		_empty_work[hub].erase("clear_land")
	_empty_work[hub][role] = until
	_empty_work[hub][role + "_n"] = tries + 1


## At the usual retry, recheck the cells reached by the last complete
## flood. Empty streets need no new distance or neighbour checks. Even
## one possible job restores the normal nearest-first route and claims.
func _still_empty(yard: Dictionary, role: String, start: int) -> bool:
	var area: PackedInt32Array = yard[role + "_cells"]
	if not area.has(start):
		return false
	for c: int in area:
		if wants(role, c):
			return false
	return true


func _claim_in(from: int, hub: int, lim: float, role: String, who: String, zone: Dictionary, avoid: Dictionary = {}, bank_goal: bool = false) -> int:
	if role == "clean" and zone.size() > 1 and not bank_goal:
		var due := _overdue_order(zone, avoid)
		if not due.is_empty():
			var first := _free_target(from, hub, lim, role, due, avoid, bank_goal, true)
			if first >= 0:
				_claimed[first] = who
				return first
	var target := _free_target(from, hub, lim, role, zone, avoid, bank_goal, true)
	if target >= 0 and role != "find":
		_claimed[target] = who
		if _empty_work.has(hub):
			(_empty_work[hub] as Dictionary).erase(role + "_n")
	if target >= 0 and role == "skim" and skim_band >= 0 and who != "" and zone.is_empty() and avoid.is_empty():
		return _skim_near_base(from, hub, lim, who, target)
	return target
## [O151] The tiles of the oldest open order once it has waited ORDER_AGE_BOUND_S, else {}.
func _overdue_order(zone: Dictionary, avoid: Dictionary) -> Dictionary:
	var oldest := INF
	for c: int in zone:
		if not _painted_at.has(c):
			_painted_at[c] = _t  # painted before a load
		if not _claimed.has(c) and not avoid.has(c) and cells.is_dirty(c) and not _paint_waits(c):
			oldest = minf(oldest, float(_painted_at[c]))
	if oldest == INF or _t - oldest < ORDER_AGE_BOUND_S:
		return {}
	var due: Dictionary = {}
	for c: int in zone:
		if float(_painted_at[c]) <= oldest + ORDER_AGE_WINDOW_S:
			due[c] = true
	return due




## [O045] A Skimmer serves the water closest to the base it spawned at (Lucas, 15 Dec). The plain
## search takes the water nearest the boat, so a boat works its way out along a shore or across a
## lake while water beside its base is still free. A pick more than `skim_band` rings outside the
## innermost ring of free floating junk round its own base is swapped for the free water nearest
## the boat within that band; nothing there keeps the pick. Painted water is untouched. -1: off.
var skim_band: int = 2
const SKIM_STEP_M := 17.35  # one hex ring, as region_m() counts it


func _skim_near_base(from: int, hub: int, lim: float, who: String, pick: int) -> int:
	var free := {}
	var inner := 1 << 30
	for c: int in grid.cells_around(hub, int(lim / SKIM_STEP_M) + 1):
		if water_dirty(c) and grid.distance_m(c, hub) < lim and (c == pick or not _claimed.has(c)) and float(_skip.get(c, -1.0)) < _t:
			var r := roundi(grid.distance_m(c, hub) / SKIM_STEP_M)
			free[c] = r
			inner = mini(inner, r)
	if free.is_empty() or roundi(grid.distance_m(pick, hub) / SKIM_STEP_M) <= inner + skim_band:
		return pick
	var band := {}
	for c: int in free:
		if int(free[c]) <= inner + skim_band:
			band[c] = true
	release(pick)
	var better := _claim_in(from, hub, lim, "skim", who, band)
	if better >= 0:
		return better
	_claimed[pick] = who
	return pick


## A search's visited set: one stamp per cell, reused (as SpherePath's buffers).
var _seen_stamp := PackedInt32Array()
var _seen_gen := 0
## Vector2(hub, lim) -> per cell 0 unknown, 1 inside the yard disc, 2 outside. Filled by the
## same distance test the search used before, so boundary cells compare exactly as they did.
var _inside: Dictionary = {}


## Hiring probes and real workers share the route and empty-search caches.
## Only the worker actually claims the result.
func _free_target(from: int, hub: int, lim: float, role: String, zone: Dictionary = {}, avoid: Dictionary = {}, bank_goal: bool = false, assigning: bool = false) -> int:
	var home := crossing != null and hub == hub_cell and role != "skim"
	var closed := home and not Bellford.bridge_fixed()
	var survey := _survey_for(hub) if role == "clean" and lim == region_m() else {}
	# Only a full, unrestricted sweep can answer for another robot.
	# A broken bridge limits the search to the west bank.
	var share := (role in ["clean", "skim"] or (role in CrewTending.ROLES and tending.live())) and zone.is_empty() and avoid.is_empty() and not bank_goal \
		and not closed and lim == region_m() and (hub == hub_cell or hubs.has(hub))
	var repeatable := share and not home
	var prefer_survey := assigning and share and not survey.is_empty()
	if share and _empty_work.has(hub):
		var yard: Dictionary = _empty_work[hub]
		if float(yard["radius"]) == lim and yard.has(role):
			if float(yard[role]) > _t:
				return -1
			if repeatable and yard.has(role + "_cells") and _still_empty(yard, role, from):
				_rest_search(hub, role, lim)
				return -1
	var roads: Dictionary = {}
	var saw_water := false
	if zone.is_empty() and grid.distance_m(from, hub) >= lim and not survey.has(from) and not (home and crossing.includes(from)):
		from = hub  # outside its region (just built, or ordered away): search from the hub
	var n := grid.cell_count()
	if _seen_stamp.size() != n:
		_seen_stamp.resize(n)
		_seen_stamp.fill(0)
		_seen_gen = 0
	_seen_gen += 1
	if _seen_gen >= 2147483000:
		_seen_stamp.fill(0)
		_seen_gen = 1
	var gen := _seen_gen
	var key := Vector2(hub, lim)
	var inside: PackedByteArray = _inside.get(key, PackedByteArray())
	_inside.erase(key)  # sole owner while searching: no copy on write
	if inside.size() != n:
		inside.resize(n)
		inside.fill(0)
	var area := PackedInt32Array()
	_seen_stamp[from] = gen
	var front := PackedInt32Array([from])
	# [O027] Ground cleaners search the land joined to them first. A lake crossed hex by hex
	# was "nearest" while the road round it ran hundreds of metres (Ochre hub 5: bales 250 m
	# out, one Haul Bug at half its rate). Ground across water still comes, after that land.
	var wet := PackedInt32Array()
	var steps: int = 0
	var depth := 0
	var best := -1
	var cost := INF
	while not front.is_empty() and steps < 4000:
		if repeatable:
			# The seen set also contains the unsearched ring outside the yard.
			area.append_array(front)
		var nxt := PackedInt32Array()
		for c: int in front:
			steps += 1
			if (closed and crossing.east.has(c)) or (bank_goal and cells.state[c] == 5):
				continue
			# A nearest-first search can look through water. Once it reaches a
			# shore, limit ground pickups to land linked to the base's scale.
			# Otherwise a group of islands can keep winning every route retry.
			if role != "skim" and cells.state[c] == 5:
				saw_water = true
			if (zone.is_empty() or zone.has(c)) and not avoid.has(c) and not _claimed.has(c) and float(_skip.get(c, -1.0)) < _t and wants(role, c):
				if saw_water and not roads.has(c):
					roads = haul_land(hub, c)
				var local := _local_cell(hub, c, lim, survey)
				# [O027] Painted ground past this base's haul reach (a patch running out of the
				# region): its bales would lie where no Haul Bug of this base may collect them.
				# can_haul also takes the shore beside a lone hex in a lake; a cleaner needs the hex.
				if role == "clean" and not local and not (can_haul(hub, c) and haul_land(hub, c).has(c)):
					pass
				elif roads.is_empty() or roads.has(c) or not local:
					if not bank_goal:
						# The pickup radius also reaches beyond the counted streets.
						# When all yards are awake, keep the nearest extra job in
						# hand while looking for a reachable survey job. Probes and
						# player orders still take the first suitable pickup.
						if not prefer_survey or (survey.has(c) and not cells.has_flag(c, SphereCells.F_HUB)):
							_inside[key] = inside
							return c
						if best < 0:
							if HubPlan.next_site(planet_id) >= 0:
								_inside[key] = inside
								return c
							best = c
					# An unfinished block Lumi left nearby can take seconds
					# instead of a full sweep. Look at most two rings farther.
					elif not cells.has_flag(c, SphereCells.F_HUB):
						var score := float(depth) + 3.0 * junk_left(c)
						if score < cost or (score == cost and blocked.has(best) and not blocked.has(c)):
							best = c
							cost = score
			var base := c * SphereGrid.MAX_N
			for k: int in grid.nbr_count[c]:
				var j: int = grid.nbr[base + k]
				if _seen_stamp[j] == gen:
					continue
				_seen_stamp[j] = gen
				var m := inside[j]
				if m == 0:
					m = 1 if grid.distance_m(j, hub) < lim else 2
					inside[j] = m
				if m == 1 or survey.has(j) or zone.has(j) or (home and crossing.includes(j)):
					if role in ["clean", "plant", "water"] and cells.state[j] == 5 and cells.state[c] != 5:
						wet.append(j)
					else:
						nxt.append(j)
		front = nxt
		if front.is_empty() and not wet.is_empty():
			front = wet
			wet = PackedInt32Array()
		depth += 1
		if depth >= cost:
			break
	_inside[key] = inside
	if best < 0 and share and front.is_empty():
		_rest_search(hub, role, lim)
		if repeatable:
			_empty_work[hub][role + "_cells"] = area
	return best


## Is `c` work for `role`? (lake junk for skimmers is a SphereField feature still to come)
var searched: Dictionary = {}


func wants(role: String, c: int) -> bool:
	if role in CrewTending.ROLES and tending.live():
		return tending.wants(role, c)
	match role:
		"find":
			return cells.is_dirty(c) and not searched.has(c)
		"plant":
			return cells.state[c] == 1 and not cells.has_flag(c, SphereCells.F_SITE)
		"water":
			return cells.state[c] == 2
		"skim":
			return water_dirty(c)
	return cells.is_dirty(c)


## Floating junk on a lake hex (SphereField: water cells with junk left).
func water_dirty(c: int) -> bool:
	return cells.state[c] == 5 and cells.junk[c] > SphereCells.CLEAN_LEFT  # [v2feel]


## Junk units in an untouched cell: a land hex, or a lake hex's floaters.
func units_per(c: int) -> float:
	return SphereWork.UNITS_PER_WATER_CELL if cells.state[c] == 5 else SphereWork.UNITS_PER_CELL


func route(from: int, to: int, role: String = "clean") -> PackedInt32Array:
	if role != "skim":  # [v14qa] a bale lying on a lake hex, or a robot that stepped onto one: route from / to the nearest shore
		from = land_cell(from)
		to = land_cell(to)
		if crossing != null and crossing.crosses(from, to):
			if not Bellford.bridge_fixed():
				return PackedInt32Array()
			var eastward := crossing.east.has(to)
			var approach := _land_route(from, crossing.west_end if eastward else crossing.east_end, role)
			var exit := _land_route(crossing.east_end if eastward else crossing.west_end, to, role)
			if approach.is_empty() or exit.is_empty():
				return PackedInt32Array()
			approach.append_array(exit)
			return approach
	return _land_route(from, to, role)


## A local job is usually only a few streets away. Try the same A* for a
## short distance before flooding an entire yard to check connectivity.
const LOCAL_ROUTE_M: float = 125.0
const LOCAL_EXPANSIONS: int = 32


func _strict_path(from: int, to: int, pass_fn: Callable, budget: int) -> PackedInt32Array:
	var rt := Hitch.t()
	var path := SpherePath.astar_grid(grid, from, to, pass_fn, budget)
	Hitch.mark("crew route", rt)
	return path


func _land_route(from: int, to: int, role: String) -> PackedInt32Array:
	if from == to:
		return PackedInt32Array([to])
	var pass_fn: Callable = func(c: int) -> bool: return cells.state[c] != 5 and not blocked.has(c)
	if role == "skim":
		pass_fn = func(c: int) -> bool: return not blocked.has(c)  # skimmers float: lakes and shore alike
	# [v5play] In a town the cells under buildings and street kit cut the cell graph into pockets
	# (a hex is 17 m, a street 8): a Haul Bug that had walked into one found no way to the Depot
	# and every hauler stood "idle: no path" for the rest of the game (301 bales waiting at
	# 144 min). When the strict route fails, route over land through the blocked cells: near
	# robots still steer round the walls themselves (SphereSwarm), far ones have no bodies.
	var key: int = from * grid.cell_count() + to
	if _loose_to.size() > 400:
		_loose_to.clear()
	if float(_loose_to.get(key, -1.0)) < _t:
		if role != "skim" and not _pocket.has(from) and not _pocket.has(to) and grid.distance_m(from, to) < LOCAL_ROUTE_M:
			var local := _strict_path(from, to, pass_fn, LOCAL_EXPANSIONS)
			if not local.is_empty():
				return local
		# A short search can run out of budget in front of a wall. Only a
		# full search may mark the route as needing a looser path.
		if role == "skim" or _strict_way(from, to):
			var strict := _strict_path(from, to, pass_fn, 6000)
			if not strict.is_empty():
				return strict
			_loose_to[key] = _t + LOOSE_S
	var loose_fn: Callable = func(c: int) -> bool: return cells.state[c] != 5
	if role == "skim":
		loose_fn = func(_c: int) -> bool: return true
	var lt: int = Hitch.t()
	var loose: PackedInt32Array = SpherePath.astar_grid(grid, from, to, loose_fn, 6000)
	Hitch.mark("crew route (loose)", lt)
	return loose


## [g11] The pockets the blocked cells cut the land into (see route). Two hexes in different pockets have
## no strict route, and finding that out by searching cost 6000 hexes each time: single frames of
## 30-130 ms, 19 in 150 s on a 104-minute save with five Haul Bugs.
## Asking floods from both hexes in turns and stops where the floods meet, or when one of them has
## nowhere left to go: that one is a whole pocket, and is kept here until the buildings change.
## Flooding the open land round a yard to its end read thousands of hexes in one frame (17 ms).
var _pocket: Dictionary = {}  # cell -> pocket number (whole pockets only)
var _pocket_n: int = 0
var _pocket_blocked: int = -1


func _fresh_pockets() -> void:
	if _pocket_blocked != blocked.size():
		_pocket.clear()
		_pocket_blocked = blocked.size()


## The open hexes a route can leave from or end in at `c`: itself, or for a blocked or lake hex
## (a route may start and end on one) the open ones round it.
func _doors(c: int) -> PackedInt32Array:
	if cells.state[c] != 5 and not blocked.has(c):
		return PackedInt32Array([c])
	var out := PackedInt32Array()
	for k: int in grid.nbr_count[c]:
		var nb: int = grid.nbr[c * SphereGrid.MAX_N + k]
		if cells.state[nb] != 5 and not blocked.has(nb):
			out.append(nb)
	return out


## False when no strict route can join the two hexes (they lie in different pockets).
func _strict_way(from: int, to: int) -> bool:
	for k: int in grid.nbr_count[from]:
		if grid.nbr[from * SphereGrid.MAX_N + k] == to:
			return true
	_fresh_pockets()
	var goals: PackedInt32Array = _doors(to)
	for a: int in _doors(from):
		for b: int in goals:
			if _joined(a, b):
				return true
	return false


## Whether two open hexes lie in one pocket.
func _joined(a: int, b: int) -> bool:
	if a == b:
		return true
	if _pocket.has(a) or _pocket.has(b):
		return _pocket.get(a, -1) == _pocket.get(b, -2)
	var o: Vector3 = grid.centers[nearest_hub(grid.centers[a])]
	# The land round the yard, wide enough for both hexes.
	var near: float = cos(minf(PI, maxf((maxf(region_m(), 600.0) + 600.0) / surface.radius,
			maxf(o.angle_to(grid.centers[a]), o.angle_to(grid.centers[b])) + 0.01)))
	var side: Dictionary = {a: 0, b: 1}
	var qs: Array[PackedInt32Array] = [PackedInt32Array([a]), PackedInt32Array([b])]
	var at: Array[int] = [0, 0]
	while true:
		for s: int in 2:
			if at[s] >= qs[s].size():
				_pocket_n += 1
				for c: int in qs[s]:
					_pocket[c] = _pocket_n
				return false
			var cur: int = qs[s][at[s]]
			at[s] += 1
			for k: int in grid.nbr_count[cur]:
				var nb: int = grid.nbr[cur * SphereGrid.MAX_N + k]
				if side.has(nb):
					if side[nb] != s:
						return true
					continue
				if cells.state[nb] == 5 or blocked.has(nb) or o.dot(grid.centers[nb]) < near:
					continue
				side[nb] = s
				qs[s].append(nb)
	return false


## [v5play] Targets the strict route failed for: routed loosely until then (no second failing search).
const LOOSE_S: float = 30.0
var _loose_to: Dictionary = {}


func _real_left(c: int) -> float:
	if field != null and field.materialized[c] == 1:
		return 1.0 - field.removed_fraction(c) if field.hex_clean[c] == 0 else 0.0
	return cells.junk[c] if cells.is_dirty(c) or water_dirty(c) else 0.0


func junk_left(c: int) -> float:
	var real: float = _real_left(c)
	if not _left.has(c):
		return real
	if real <= 0.0:
		return 0.0
	# Work target, less anything someone else (Lumi) took since the crew's last write.
	var a: Array = _left[c]
	return clampf(float(a[0]) - maxf(0.0, float(a[1]) - real), 0.0, 1.0)


## Robots work in small steps; a materialized cell loses whole pieces, so the work target is the
## account (the pieces follow it, a piece ahead or behind) - otherwise a step smaller than one
## piece would never add up, and a big piece would lose junk nobody baled.
## Return the fraction swept for free on a final physical pickup, or
## -1 for ongoing work and distant cells without individual pieces.
func work_cell(c: int, left: float) -> float:
	_touched[c] = true
	var was_dirty: bool = cells.is_dirty(c) or water_dirty(c)
	var physical := field != null and field.materialized[c] == 1 and field.hex_clean[c] == 0
	var before := field.hex_left[c] if physical else 0.0
	var gone: PackedInt32Array = SphereWork.write_cell(cells, field, c, left)
	var swept := -1.0
	if physical and field.hex_clean[c] == 1 and field.hex_total[c] > 0.0:
		# reduce_to lists the pieces actually collected. sweep_cell also
		# hides the last crumbs, which do not belong in the hopper.
		for pid: int in gone:
			before -= field.piece_vol[pid]
		swept = maxf(0.0, before / field.hex_total[c])
	if left > SphereCells.CLEAN_LEFT and (cells.is_dirty(c) or water_dirty(c)):  # [v2feel]
		_left[c] = [left, _real_left(c)]
	else:
		_left.erase(c)
	if junk_view != null and not gone.is_empty():
		for pid: int in gone:
			junk_view.call("hide_piece", pid)
		if junk_view.has_method("refresh_hex"):
			junk_view.call("refresh_hex", c)
	cell_worked.emit(c)
	if was_dirty and not (cells.is_dirty(c) or water_dirty(c)):
		cell_cleaned.emit(c)
	return swept


func is_claimed(c: int) -> bool:
	return _claimed.has(c)


func release(c: int) -> void:
	if _claimed.erase(c):
		_work_changed(c)


# --- Command zones ----------------------------------------------------------------------------

# --- Buildings ------------------------------------------------------------------------------

## The solid shapes of a site (or any building group) under `key`: routes and claims avoid the
## cells under them, near robots steer round them. Pass [] to clear.
## `close_hexes` false: small things in open ground (a garden statue). Robots steer round them the
## same, but they close no hex to routes: one statue near a hex's middle shut the whole 17 m hex.
func set_obstacles(key: Variant, circles: Array, close_hexes: bool = true) -> void:
	_yard_drive.invalidate()
	_yard_walls.clear()
	if circles.is_empty():
		_site_obs.erase(key)
		_steer_only.erase(key)
	else:
		_site_obs[key] = circles
		if close_hexes:
			_steer_only.erase(key)
		else:
			_steer_only[key] = true
	var before := blocked.duplicate()
	blocked.clear()
	for k: Variant in _site_obs:
		if _steer_only.has(k):
			continue
		for c: int in SphereObstacles.blocked_cells(grid, _site_obs[k], -2.0):  # inflated: routes keep 2 m off walls
			blocked[c] = true
	for shore: ShoreField in _shores.values():
		shore.find_banks()  # no load lands in a new building
	_pocket.clear()  # [g11] the buildings changed
	_obs_t = INF  # refresh the swarm's list on the next tick
	_evict = true
	# A route planned before this building may lead through it. pull_path
	# reads the swarm's walls, so rebuild them first, then re-plan.
	var fresh := {}
	for c: int in blocked:
		if not before.has(c):
			fresh[c] = true
	_refresh_swarm_obstacles(0.0)
	_replan_through(fresh, circles)


const REPLAN_STEP_M := 3.0


## Re-plan every moving robot whose remaining way crosses a newly blocked cell
## or a new circle, to the same final point. Its job, claim, bale and cargo
## stay. No new route (walled in): keep the old one; steering and the stall
## check still apply.
func _replan_through(fresh: Dictionary, circles: Array) -> void:
	if fresh.is_empty() and circles.is_empty():
		return
	for u: Dictionary in units:
		if not str(u["mode"]) in ["go", "to_bale", "to_depot", "to_baler", "to_refill"]:
			continue
		var pts := _way_left(u)
		if pts.size() < 2:
			continue
		if not _way_hits(pts, fresh, circles, (u["bot"] as SphereBot).body_radius if u["bot"] != null else 0.7):
			continue
		var end: Vector3 = pts[-1]
		if _in_circles(end, circles):
			continue  # the destination itself is walled: a new route ends there too
		var c := grid.cell_at(end)
		var path := _route_from_worker(u, c)
		if path.is_empty() or path[-1] != c:
			continue
		_go(u, path)
		if end.angle_to(grid.centers[c]) * surface.radius > 0.3:
			_append_goal(u, end)


func _in_circles(d: Vector3, circles: Array) -> bool:
	for ob: Array in circles:
		if d.angle_to(ob[0]) * surface.radius < float(ob[1]):
			return true
	return false


func _way_left(u: Dictionary) -> Array[Vector3]:
	var pts: Array[Vector3] = [unit_dir(u)]
	var b: SphereBot = u["bot"]
	if b != null:
		if b.goal != Vector3.ZERO:
			pts.append(b.goal)
		pts.append_array(b.path)
	else:
		var r: Dictionary = u["rec"]
		if r.get("goal", Vector3.ZERO) != Vector3.ZERO:
			pts.append(r["goal"])
		for p: Variant in r.get("path", []):
			pts.append(p)
	return pts


## Small machines block no hex (a hex is 17 m): test the swept body against
## the new circles too.
func _way_hits(pts: Array[Vector3], fresh: Dictionary, circles: Array, body: float) -> bool:
	var hint := grid.cell_at(pts[0])
	for i: int in range(1, pts.size()):
		var a := pts[i - 1]
		var b := pts[i]
		var n := maxi(1, int(ceil(a.angle_to(b) * surface.radius / REPLAN_STEP_M)))
		for k: int in n + 1:
			var p := a.slerp(b, float(k) / float(n)).normalized()
			hint = grid.cell_at_from(p, hint)
			if fresh.has(hint):
				return true
			for ob: Array in circles:
				if p.angle_to(ob[0]) * surface.radius < float(ob[1]) + body + 0.3:
					return true
	return false


## A far delivery must still respect the buildings around its pickup.
## Build an index only for the yards that need one.
func _walls_at(hub: int) -> SphereSwarm:
	if not _yard_walls.has(hub):
		var walls := SphereSwarm.new(surface)
		for group: Array in _site_obs.values():
			if grid.centers[hub].angle_to(group[0][0]) * surface.radius <= OBSTACLE_RANGE_M:
				walls.obstacles.append_array(group)
		_yard_walls[hub] = walls
	return _yard_walls[hub]


## Near robots only meet the buildings of sites close to Lumi (avoidance is linear in obstacles).
func _refresh_swarm_obstacles(delta: float) -> void:
	_obs_t += delta
	if swarm == null or _obs_t < 2.0:
		return
	_obs_t = 0.0
	var list: Array = []
	var fd: Vector3 = surface.up_at(focus.global_position) if focus != null and is_instance_valid(focus) else Vector3.ZERO
	for k: Variant in _site_obs:
		var circ: Array = _site_obs[k]
		if circ.is_empty():
			continue
		if fd != Vector3.ZERO and fd.angle_to((circ[0] as Array)[0]) * surface.radius > OBSTACLE_RANGE_M:
			continue
		list.append_array(circ)
	swarm.obstacles = list
	if _evict:
		_evict = false
		for u: Dictionary in units:
			var d: Vector3 = unit_dir(u)
			if not _inside_building(d):
				continue
			var q: Vector3 = _free_spot(d)
			(u["rec"] as Dictionary)["dir"] = q
			if u["bot"] != null:
				var b: SphereBot = u["bot"]
				b.dir = q
				b.goal = Vector3.ZERO
				b.path.clear()
			if str(u["mode"]) != "idle":
				_drop_job(u)


## [O151] Painted tiles are served nearest-first. Once the oldest open painted tile has waited
## ORDER_AGE_BOUND_S, a cleaner looking for paint takes that order first (tiles painted within
## ORDER_AGE_WINDOW_S of it), still nearest-first inside it, so newer, nearer paint cannot
## overtake an order without bound. Paint times are not saved: a load starts every tile's clock.
const ORDER_AGE_BOUND_S: float = 600.0
const ORDER_AGE_WINDOW_S: float = 30.0
var _painted_at: Dictionary = {}  # cell -> _t when painted ("clean" zone)


func set_zone_cell(role: String, cell: int, on: bool) -> void:
	if (zones.get(role, {}) as Dictionary).has(cell) == on:
		return  # A held brush can sample the same cell every frame.
	if role == "clean":
		if on:
			_painted_at[cell] = _t
		else:
			_painted_at.erase(cell)
	_zone_hub.clear()  # [v6crew]
	_patches.clear()
	_assign_dirty = true  # [v8bot]
	if not zones.has(role):
		zones[role] = {}
	if on:
		if role == "clean" and cells != null and cells.is_dirty(cell):
			_pending_area[cell] = true
			for u: Dictionary in units:
				if (u.has("sweep_near") or u.has("stay_at")) and (nearest_hub(grid.centers[cell]) == int(u.hub) or _zone_reaches(int(u.hub), cell)):
					_leave_patch(u)
		(zones[role] as Dictionary)[cell] = true
		if not _paint_added.has(role):
			_paint_added[role] = {}
		_paint_added[role][cell] = true
	else:
		(zones[role] as Dictionary).erase(cell)
		if role == "clean":
			_pending_area.erase(cell)
		# A called robot still driving to an erased tile answers the rest of
		# its zone, so the requested count stays on the paint.
		for u: Dictionary in units:
			if int(u["job"]) == cell and str(u["role"]) == role and is_called(u) and str(u["mode"]) == "go" \
					and int(u.get("ordered", -1)) != cell and not zone_for(role, int(u["hub"])).is_empty():
				_drop_job(u)
				u["pid"] = -1
				u["rescan"] = 0.0


## [zones-clear] Is painted cell `c` finished for `role`? Past its stage, not merely "no work yet":
## a water zone painted on ground still being planted (or a plant zone on junk) keeps its paint
## until that ground reaches the role's step and the robot has done it.
func zone_cell_done(role: String, c: int) -> bool:
	if role in CrewTending.ROLES and tending.live():
		return tending.cell_done(role, c)
	var s: int = cells.state[c]
	match role:
		"plant":
			return s >= 2 or (s == 1 and cells.has_flag(c, SphereCells.F_SITE))  # lakes (5) are never planted
		"water":
			return s >= 3 or cells.has_flag(c, SphereCells.F_SITE)
		"skim":
			return not water_dirty(c)
	return not cells.is_dirty(c)


## Keep clean connectors in the order until its last edge-connected
## neighbour finishes. The overlay can show their restored borders meanwhile.
## Hexes no robot can reach do not hold it open: they stay painted and wait (_paint_waits).
func _completed_patch(seed: int, z: Dictionary, seen: Dictionary) -> int:
	if seen.has(seed) or not z.has(seed):
		return 0
	var patch: Array[int] = [seed]
	seen[seed] = true
	var done := true
	var waiting := {}
	var i := 0
	while i < patch.size():
		var cell := patch[i]
		i += 1
		if not zone_cell_done("clean", cell):
			if _paint_waits(cell):
				waiting[cell] = true
			else:
				done = false
		for nb: int in grid.neighbors(cell):
			if z.has(nb) and not seen.has(nb):
				seen[nb] = true
				patch.append(nb)
	if not done:
		return 0
	if not waiting.is_empty():
		patch = patch.filter(func(c: int) -> bool: return not waiting.has(c))
	var worked := false
	for cell: int in patch:
		if _pending_area.erase(cell):
			worked = true
		z.erase(cell)
		if _paint_added.has("clean"):
			_paint_added["clean"].erase(cell)
	if not worked:
		return patch.size()
	# Include early finishers in the split. A cleaner whose own
	# tile finished early is part of the group, wherever it stands now.
	var beside := _cells_beside(patch)
	var groups := {}
	for u: Dictionary in units:
		if u.role == "clean" and (int(u.job) in patch or int(u.get("stay_at", -1)) in patch or (int(u.job) < 0 and unit_cell(u) in patch)):
			u["sweep_near"] = true
			u["sweep_area"] = beside
			u.erase("stay_at")
			if not u.has("sweep_t"):
				u["sweep_t"] = _t  # an earlier sweep beside the unfinished patch keeps its clock
			if not groups.has(u.hub):
				groups[u.hub] = []
			(groups[u.hub] as Array).append(u)
	_zone_hub.clear()
	# A second painted island deserves a response before every neighbour is clean.
	# Free up to half the group for normal dispatch. A lone cleaner gets one
	# local pickup before it can be called back.
	for hub: int in groups:
		var zone := zone_for("clean", hub)
		if not _open_paint(zone):
			continue
		var group: Array = groups[hub]
		if group.size() == 1:
			group[0]["last_local"] = true
			continue
		var limit := zone_count("clean", hub)
		var slots := group.size() >> 1
		if limit > 0:
			slots = mini(slots, limit)
		for index: int in slots:
			_leave_patch(group[index])
	_patches.clear()
	_assign_dirty = true
	area_finished.emit(patch.size())
	return patch.size()


## Every cell within STAY_RINGS of a patch, the patch included.
func _cells_beside(patch: Array) -> Dictionary:
	var out := {}
	for c: int in patch:
		for n: int in grid.cells_around(c, STAY_RINGS):
			out[n] = true
	return out


## The edge-connected painted patch that holds `cell`: {cells, area}. Empty
## once the paint is gone. Cached until the paint changes.
func _patch_at(cell: int) -> Dictionary:
	var z: Dictionary = zones.get("clean", {})
	if not z.has(cell):
		return {}
	if not _patches.has(cell):
		var members: Array[int] = [cell]
		var seen := {cell: true}
		var i := 0
		while i < members.size():
			for nb: int in grid.neighbors(members[i]):
				if z.has(nb) and not seen.has(nb):
					seen[nb] = true
					members.append(nb)
			i += 1
		var rec := {"cells": seen, "area": _cells_beside(members)}
		for c: int in members:
			_patches[c] = rec
	return _patches[cell]


func _leave_patch(u: Dictionary) -> void:
	u.erase("stay_at")
	u.erase("sweep_area")
	u.erase("last_local")
	u.erase("return_to_orders")
	u.erase("sweep_t")
	if u.has("sweep_near"):
		u.erase("sweep_near")
		_assign_dirty = true  # the painted zones may call it again


## Work for a cleaner that belongs beside a painted patch. First the rest of
## that patch, then painted orders within STAY_RINGS of it, then unpainted
## ground there. -1 once all of that is taken or clean: the cleaner is then
## free for distant orders.
func _claim_beside(u: Dictionary, here: int) -> int:
	var hub := int(u.hub)
	var who := str(u.name)
	var lim := region_m()
	var area: Dictionary = u.get("sweep_area", {})
	if u.has("stay_at"):
		var patch := _patch_at(int(u["stay_at"]))
		if patch.is_empty():
			u.erase("stay_at")  # erased by the player before it finished
		else:
			var rest := _claim_in(here, hub, lim, "clean", who, patch["cells"])
			if rest >= 0:
				return rest
			area = patch["area"]
	if not area.is_empty():
		var zone := zone_for("clean", hub)
		var orders := {}
		for c: int in area:
			if zone.has(c):
				orders[c] = true
		if not orders.is_empty():
			var painted := _claim_in(here, hub, lim, "clean", who, orders)
			if painted >= 0:
				return painted
		if u.has("return_to_orders") and _open_paint(zone):
			_leave_patch(u)
			return -1
		if _t - float(u.get("sweep_t", _t)) >= sweep_bound_s and _open_paint(zone):
			_owe(hub, area, zone)  # someone comes back for it once the paint is done
			_leave_patch(u)
			return -1
		var debt := _owed_cells(hub)
		if not debt.is_empty():
			var back := _claim_in(here, hub, lim, "clean", who, debt, zone)
			if back >= 0:
				return back
		var c2 := _claim_in(here, hub, lim, "clean", who, area, zone)
		if c2 >= 0:
			if not u.has("sweep_t"):
				u["sweep_t"] = _t  # first unpainted pickup: the bound starts
			if u.has("last_local"):
				u.erase("last_local")
				u["return_to_orders"] = true
			return c2
	_leave_patch(u)
	return -1


func _owe(hub: int, area: Dictionary, zone: Dictionary) -> void:
	if not _owed.has(hub):
		_owed[hub] = {}
	for c: int in area:
		if cells.is_dirty(c) and not zone.has(c):
			_owed[hub][c] = true


## The owed ground of `hub` that is still dirty (pruned as it goes).
func _owed_cells(hub: int) -> Dictionary:
	if not _owed.has(hub):
		return {}
	var d: Dictionary = _owed[hub]
	for c: int in d.keys():
		if not cells.is_dirty(c):
			d.erase(c)
	if d.is_empty():
		_owed.erase(hub)
	return d


## [zones-clear] Drops finished cells from every painted zone and clears a zone once it is empty, so
## Plant/Water robots (zone_strict) go back to work around their hub instead of sitting "zone done".
## Returns how many cells were dropped. Runs about once a second from tick().
func prune_zones() -> int:
	if cells == null:
		return 0
	var dropped := 0
	for role: String in zones.keys():
		var z: Dictionary = zones[role]
		var seen := {}
		for c: int in z.keys():
			if role == "clean" and c >= 0 and c < cells.state.size():
				if not seen.has(c) and zone_cell_done(role, c):
					dropped += _completed_patch(c, z, seen)
				continue
			if c >= 0 and c < cells.state.size() and zone_cell_done(role, c):
				z.erase(c)
				if _paint_added.has(role):
					(_paint_added[role] as Dictionary).erase(c)
				dropped += 1
		if z.is_empty():
			clear_zone(role)
	if dropped > 0:
		_zone_hub.clear()
		_patches.clear()
		_assign_dirty = true
	return dropped


func clear_zone(role: String) -> void:
	_zone_hub.clear()  # [v6crew]
	_patches.clear()
	_assign_dirty = true  # [v8bot]
	zones.erase(role)
	if role == "clean":
		_pending_area.clear()
	_paint_added.erase(role)


## [v8bot] How many robots of `role` a painted zone calls (0 = all of them).
func zone_count(role: String, hub: int = -1) -> int:
	var count := int(zone_n.get(role, 0))
	return int(zone_n.get("%s|%d" % [role, hub], count)) if hub >= 0 else count


## [v8bot] Sets how many robots of `role` a zone calls; n <= 0 = all.
func set_zone_count(role: String, n: int, hub: int = -1) -> void:
	var key := "%s|%d" % [role, hub] if hub >= 0 else role
	var fallback := zone_count(role) if hub >= 0 else 0
	n = maxi(n, 0)
	if n == zone_count(role, hub):
		return
	if n == fallback:
		zone_n.erase(key)
	else:
		zone_n[key] = n
	# Changing the requested crew size overrides any automatic local sweep.
	if role == "clean":
		for u: Dictionary in units:
			if u.role == role and (hub < 0 or u.hub == hub):
				_leave_patch(u)
	_assign_dirty = true


## [v8bot] Whether the painted zone of its job (at its hub) called this robot.
func is_called(u: Dictionary) -> bool:
	return bool(u.get("called", false))


## [v8bot] The robots of `role` at `hub` and what the zone's called ones are doing:
## {total, called, coming, working} (coming: on the way to a zone cell; working: on one).
func zone_crew(role: String, hub: int) -> Dictionary:
	var z: Dictionary = zone_for(role, hub)
	var out: Dictionary = {"total": 0, "called": 0, "coming": 0, "working": 0}
	for u: Dictionary in units:
		if int(u["hub"]) != hub or str(u["role"]) != role or waits(u):
			continue
		out["total"] = int(out["total"]) + 1
		if not is_called(u):
			continue
		out["called"] = int(out["called"]) + 1
		if z.has(int(u["job"])):
			if str(u["mode"]) == "work":
				out["working"] = int(out["working"]) + 1
			else:
				out["coming"] = int(out["coming"]) + 1
	return out


## [v8bot] Travel distance (m) from a robot to the nearest cell of zone `z`: the hex route's length
## when `routed`, else the straight distance.
func zone_dist_m(u: Dictionary, z: Dictionary, routed: bool = true) -> float:
	var here: int = unit_cell(u)
	var best: int = -1
	var bd: float = INF
	for c: Variant in z:
		var d: float = grid.distance_m(here, int(c))
		if d < bd:
			bd = d
			best = int(c)
	if best < 0 or not routed or here == best:
		return bd
	var p: PackedInt32Array = route(here, best, str(u["role"]))
	if p.is_empty():
		return bd + NO_ZONE_ROUTE_M  # no way there: last
	var m: float = 0.0
	for i: int in range(1, p.size()):
		m += grid.distance_m(p[i - 1], p[i])
	return m


## [v8bot] Picks the robots each painted zone calls: per job and hub, the zone_count nearest by
## travel (all of them when the count is 0 or as large as the crew). A robot newly called leaves a
## job outside the zone at once ("work here first" means now, not after its current hex).
func _assign_zones() -> void:
	_assign_dirty = false
	var was: Dictionary = {}
	var groups: Dictionary = {}  # "role|hub" -> [units]
	for u: Dictionary in units:
		was[u["name"]] = is_called(u)
		u["called"] = false
		if waits(u):
			continue
		var r: String = str(u["role"])
		if r == "clean" and u.has("sweep_near"):
			continue
		if not zones.has(r) or (zones[r] as Dictionary).is_empty():
			continue
		var k: String = "%s|%d" % [r, int(u["hub"])]
		if not groups.has(k):
			groups[k] = []
		(groups[k] as Array).append(u)
	for k: String in groups:
		var r2: String = k.get_slice("|", 0)
		var hub := int(k.get_slice("|", 1))
		var z: Dictionary = zone_for(r2, hub)
		if r2 == "clean":
			z = _reachable_paint(z)
		if z.is_empty():
			continue
		# A full erase and repaint can happen between two crew ticks.
		# Redirect a returning worker only if a new cell is in its yard.
		var repainted := false
		for c: int in _paint_added.get(r2, {}):
			if z.has(c):
				repainted = true
				break
		var cand: Array = groups[k]
		var n: int = zone_count(r2, hub)
		if n > 0 and n < cand.size():
			var scored: Array = []
			for u2: Dictionary in cand:
				scored.append([zone_dist_m(u2, z, false), u2])
			scored.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
			var top: int = mini(scored.size(), n + ASSIGN_ROUTE_EXTRA)
			for i: int in top:
				scored[i][0] = zone_dist_m(scored[i][1], z, true)
			var head: Array = scored.slice(0, top)
			head.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
			cand = []
			for i: int in n:
				cand.append(head[i][1])
		for u3: Dictionary in cand:
			u3["called"] = true
			if repainted or not bool(was.get(u3["name"], false)):
				_answer_call(u3, z)
		# Lowering the count also releases the actual job held by a
		# dismissed worker. Otherwise the card says "one" while the other
		# two are still headed there and blocking its claims. An uncalled
		# cleaner can help again only when no outside work is left.
		for prior: Dictionary in groups[k]:
			if not is_called(prior) and bool(was.get(prior["name"], false)) and z.has(int(prior["job"])):
				_answer_call(prior, {})
	_paint_added.clear()


## `z` without the hexes that wait for a road, so they call nobody off other work.
func _reachable_paint(z: Dictionary) -> Dictionary:
	var out := {}
	for c: int in z:
		if not _paint_waits(c):
			out[c] = true
	return out


## [v8bot] A robot just called to zone `z`: a job outside it is dropped (its hopper is kept), so it
## heads for the zone on its next think.
func _answer_call(u: Dictionary, z: Dictionary) -> void:
	if not str(u["mode"]) in ["go", "work", "idle"]:
		return  # hello, carrying, refilling: it comes when that is done
	if int(u["job"]) >= 0 and z.has(int(u["job"])):
		return
	# The player's own dispatch outside the zone finishes first.
	if int(u["job"]) >= 0 and not z.is_empty() and int(u.get("ordered", -1)) == int(u["job"]):
		return
	# A single deliberate pin is an exact destination. Recheck the actual
	# path even if a previous autonomous search deferred that block.
	if z.size() == 1 and u.role == "clean" and u.carry.is_empty():
		var cell := int(z.keys()[0])
		if wants("clean", cell) and not _claimed.has(cell):
			order(u, cell, false)
			if u.job == cell:
				return
	if int(u["job"]) >= 0:
		_drop_job(u)
	u["pid"] = -1
	u["rescan"] = 0.0


# --- Loop -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	# StoryPause freezes time without pausing the tree. A Haul Bug already
	# at the scale can unload in _think() without taking another step.
	if Engine.time_scale <= 0.0:
		return
	var ht: int = Hitch.t()
	tick(delta)
	_maybe_report()
	Hitch.mark("crew", ht)


# A temporary stop, never a saved job or a pathfinding failure.
var rescue: Dictionary = {}
var rescue_due := 600.0
var _rescue_hub := -1
var _rescue_until := 0.0


func _shore_ground(c: int) -> String:
	if c < 0 or cells.state[c] == 5:
		return ""
	var mud := false
	for n: int in grid.neighbors(c):
		if cells.state[n] == 5:
			return "sand"
		for inland: int in grid.neighbors(n):
			if cells.state[inland] == 5:
				mud = true
	return "mud" if mud else ""


func _cleaners_at(hub: int) -> int:
	var count := 0
	for worker: Dictionary in units:
		if worker.role == "clean" and worker.hub == hub:
			count += 1
	return count


## The robot with the hiccups (systems/events.gd): it stands still until Lumi comes or it passes.
var hiccup: Dictionary = {}


func start_hiccup(u: Dictionary) -> void:
	_drop_job(u)
	u["mode"] = "idle"
	hiccup = u
	_assign_dirty = true


func end_hiccup() -> void:
	if hiccup.is_empty():
		return
	hiccup["rescan"] = 0.0
	hiccup = {}
	_assign_dirty = true


## Whether this robot stands still for Lumi (stuck in the mud, or the hiccups).
func waits(u: Dictionary) -> bool:
	return is_same(u, rescue) or is_same(u, hiccup)


func _check_rescue() -> void:
	if not rescue.is_empty():
		var active: bool = units.any(func(u: Dictionary) -> bool: return is_same(u, rescue)) and rescue.hub == _rescue_hub and rescue.mode == "idle"
		var distance := _focus_dist(unit_dir(rescue)) if active else INF
		if distance > 4 and distance <= 180 and _t < _rescue_until and _cleaners_at(_rescue_hub) >= 2:
			return
		var rescued_name := str(rescue.name)
		rescue = {}
		_assign_dirty = true
		rescue_due = _t + 1200.0
		if distance <= 4:
			GameState.inc_stat("robots_rescued")
			EventBus.toast.emit(tr("%s is free! Back to work.") % rescued_name, "reward")
		return
	if _t < rescue_due:
		return
	rescue_due = _t + 30.0
	for u: Dictionary in units:
		if u.role != "clean" or u.mode != "work" or u.has("sweep_near"):
			continue
		var distance := _focus_dist(unit_dir(u))
		if distance < 25 or distance > 55 or _cleaners_at(u.hub) < 2:
			continue
		var c := unit_cell(u)
		if c != u.job or not cells.is_dirty(c):
			continue
		var ground := _shore_ground(c)
		if ground.is_empty():
			continue
		rescue = u
		_rescue_hub = u.hub
		_rescue_until = _t + 240.0
		_drop_job(u)
		_assign_dirty = true
		var message := tr("%s is stuck in sand! Press {open_juno}, choose Robots and walk to Help.") if ground == "sand" else tr("%s is stuck in mud! Press {open_juno}, choose Robots and walk to Help.")
		EventBus.toast.emit(Tutorial.glyphs(message % u.name), "info")
		return


## [O208] Job searches (_find_job: a claim, an A* route and a string-pulled path) near robots may
## start in one tick.
## A finished painted patch frees its whole group at once (sweep_near); 35 searches in one tick
## were a 70-110 ms frame. The rest look on the next ticks (4 a tick clears 35 in 9 frames, about 0.15 s).
const FINDS_PER_TICK: int = 4
var _finds_left: int = FINDS_PER_TICK


## A robot stat for this tick. Economy.robot_stat builds the stat's name and runs it through the
## upgrades, research, designs, heirlooms and base boosts every time, and a cleaner at work asked
## five times a frame: half of what a robot near Lumi cost. Nothing changes a stat in the middle
## of a tick, so inside one each (type, stat, tier) is worked out once. Outside a tick (tests,
## screens) every call asks Economy, as before.
var _stat_memo: Dictionary = {}
var _stat_tick: bool = false


func _stat(type_id: String, stat_id: String, tier: int) -> float:
	if not _stat_tick:
		return Economy.robot_stat(type_id, stat_id, tier)
	# Robots of one tier share the lookup tables. A cache hit needs no
	# temporary [type, tier] key or empty default dictionary.
	if not _stat_memo.has(tier):
		_stat_memo[tier] = {}
	var stats: Dictionary = _stat_memo[tier]
	if not stats.has(stat_id):
		stats[stat_id] = {}
	var row: Dictionary = stats[stat_id]
	var v: Variant = row.get(type_id)
	if v == null:
		v = Economy.robot_stat(type_id, stat_id, tier)
		row[type_id] = v
	return v


## CrewRate.unit_rate and SphereRobotKinds.stat_speed, by way of _stat.
func _unit_rate(u: Dictionary) -> float:
	return _stat(str(u["type"]), "scoop_rate", int(u["tier"])) * 0.35 * 0.9 * ground_pace(str(u["type"])) * late_pace_of(u)


func _stat_speed(u: Dictionary) -> float:
	var v: float = _stat(str(u["type"]), "speed", int(u["tier"]))
	return v if v > 0.0 else 1.6


## One crew step: near robots think every frame (their SphereBots move themselves), far robots
## are stepped every far_every seconds; demotion and promotion with hysteresis.
func tick(delta: float) -> void:
	# After the pad save, the outgoing world's receipts can no longer be saved.
	# Continue restores deliveries before the loading screen has faded.
	if Loader.active or (world and world.get("launching") == true):
		return
	_t += delta
	_stat_memo.clear()
	_stat_tick = true
	_tick(delta)
	_stat_tick = false


func _tick(delta: float) -> void:
	_finds_left = FINDS_PER_TICK
	_talk_t -= delta
	if _talk_t <= 0.0:  # [v6crew]
		_talk_t = 1.0
		short_haul.clear()
		for u: Dictionary in units:
			if not short_haul.has(int(u["hub"])):
				short_haul[int(u["hub"])] = CrewTalk.needs_hauler(self, int(u["hub"]))
		if world and visuals and (not rescue.is_empty() or GameState.flags.get("glim_repaired", false)):
			_check_rescue()
		prune_zones()  # [zones-clear] finished paint drops out; an empty zone clears
	if _assign_dirty and _t >= _assign_t:  # [v8bot]
		_assign_t = _t + ASSIGN_EVERY_S
		_assign_zones()
	_refresh_swarm_obstacles(delta)
	_trade_bodies(delta)
	_far_turn(delta)
	if not _restack.is_empty():
		_refresh_one_pile()
	# Keep the pair snapshot when either job is active.
	if not rescue.is_empty() or not hiccup.is_empty():
		# A robot waiting for Lumi's help does nothing but come into view and leave it.
		for w: Dictionary in [rescue, hiccup]:
			if w.is_empty():
				continue
			var with_body: bool = w["bot"] != null
			if not with_body and _room_for(_focus_dist(unit_dir(w))):
				_promote(w)
			elif with_body and _focus_dist(unit_dir(w)) > DEMOTE_M:
				_demote(w)
	# Near robots, in roster order. A frame only touches them and the far group whose turn it
	# is: walking the whole roster every frame cost 2.6 ms with 3,000 robots.
	for u: Dictionary in _near_list.duplicate():
		if waits(u):
			continue
		if _focus_dist(unit_dir(u)) > DEMOTE_M:
			_demote(u)
		else:
			(u["bot"] as SphereBot).charge = Outposts.charge_mult(u["bot"], world, delta)
			_think(u, delta)
			_float(u, delta)
			_update_centre(u)
	if _far_due > 0 and (_far_first == 0 or _far_groups.size() != _far_k or _far_groups_n != units.size()):
		_group_far()
	for turn: int in _far_due:
		for u: Dictionary in _far_groups[(_far_first + turn) % _far_k]:
			if u["bot"] != null or waits(u):
				continue
			# A far cleaner in the middle of a tile waits for its next event (_far_work_wait): its own
			# clock keeps the time, so the next step hands it all of it.
			if _t < float(u.get("work_due", 0.0)) and u["mode"] == "work" and int(u["job"]) == int(u["work_job"]) \
					and not (_near_n < max_near and _focus_dist(unit_dir(u)) < PROMOTE_M):
				continue
			var far_dt: float = _t - float(u.get("far_t", _t - far_every))
			u["far_t"] = _t
			if far_dt <= 0.0:
				continue
			SphereCrewSim.advance(u["rec"], far_dt, surface.radius)
			_think(u, far_dt)
			if _focus_dist(unit_dir(u)) < PROMOTE_M and near_count() < max_near and not _coming.has(u["slot"]):
				_coming[u["slot"]] = u
	_next_body()
	_enforce_budget()
	if visuals and is_inside_tree():
		_yard_drive.update(self)


## One pile per frame, in the order it was requested. Finish iterating
## before erasing the cell or letting the view queue more work.
func _refresh_one_pile() -> void:
	var due := -1
	for cell: int in _restack:
		if _t >= float(_restack[cell]):
			due = cell
			break
	if due >= 0:
		_restack.erase(due)
		if junk_view != null:
			junk_view.call("refresh_hex", due)


## [X005] Which far groups step this frame: _far_due groups from _far_first (0: none). A round of
## _far_k turns spans far_every (or _far_k frames if longer), so at 60 fps one group a frame; a
## long frame steps every group that came due in it (all of them past far_every, as before).
## The group count is set at the start of a round from the far crew's size.
func _far_turn(delta: float) -> void:
	if _far_next == 0:
		_far_k = maxi(1, far_turns)
		if far_per_turn > 0:
			_far_k = clampi(ceili(float(units.size() - _near_n) / float(far_per_turn)), _far_k, maxi(_far_k, FAR_TURNS_MAX))
	_far_acc += delta
	var turn: float = far_every / float(_far_k)
	_far_first = _far_next
	_far_due = mini(_far_k, int(_far_acc / turn))
	if _far_due == 0:
		return
	_far_acc = 0.0  # as before: the remainder is not carried (each robot's own clock keeps its time)
	_far_next = (_far_next + _far_due) % _far_k


## The roster split into this round's far groups by slot. A robot built during a round joins at
## the next one; its own clock hands it the time it waited.
func _group_far() -> void:
	_far_groups.clear()
	for i: int in _far_k:
		_far_groups.append([])
	for u: Dictionary in units:
		(_far_groups[int(u.get("slot", 0)) % _far_k] as Array).append(u)
	_far_groups_n = units.size()


## Robots with a body, in roster order.
func near_units() -> Array[Dictionary]:
	return _near_list


## Manually advance every robot as a far record (dev and tests: a crew with no frame loop).
func run_far(seconds: float, step_s: float = 1.0) -> void:
	var left: float = seconds
	while left > 0.0:
		var dt: float = minf(step_s, left)
		left -= dt
		_t += dt
		for u: Dictionary in units:
			if u["bot"] == null:
				SphereCrewSim.advance(u["rec"], dt, surface.radius)
				_think(u, dt)
	for u: Dictionary in units:
		u["far_t"] = _t  # [X005] run_far already handed this time on


## Far robots Lumi has come close to, waiting for a body: slot -> unit.
var _coming: Dictionary = {}


## A body costs about 2 ms, and landing beside a big crew asked for a dozen in one frame (22 ms).
## So one robot a frame gets its body; the others go on as far ones until their turn.
func _next_body() -> void:
	while not _coming.is_empty():
		# A stale queue may drain in one frame. Copying all remaining
		# keys for each discarded slot made that case quadratic.
		var key: Variant = null
		for slot: Variant in _coming:
			key = slot
			break
		var u: Dictionary = _coming[key]
		_coming.erase(key)
		if u["bot"] == null and near_count() < max_near and _focus_dist(unit_dir(u)) < PROMOTE_M and _in_roster(u):
			_promote(u)
			return


func _in_roster(u: Dictionary) -> bool:
	for v: Dictionary in units:
		if is_same(u, v):
			return true
	return false


## Demote the farthest near robots while there are more than max_near.
func _enforce_budget() -> void:
	if _near_n <= max_near:
		return
	var near: Array[Dictionary] = []
	for u: Dictionary in units:
		if u["bot"] != null:
			near.append(u)
	near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _focus_dist(unit_dir(a)) > _focus_dist(unit_dir(b)))
	for i: int in near.size() - max_near:
		_demote(near[i])


## How much closer (m) a robot must be to take a body over from another one. Without it two robots
## at the same distance would trade for ever.
const TRADE_M: float = 20.0
const TRADE_EVERY_S: float = 1.0
## While Lumi walks a robot nearer than this never gives its body up: it would vanish in plain sight.
const TRADE_FAR_M: float = 80.0


## Whether a robot `dist` m from Lumi gets a body. With every body taken the farthest robot gives
## its own up for one clearly closer. They went to whoever came first and stayed there: in a crew
## past max_near a robot just hired, or stuck and waiting for Lumi's help, could not be seen.
## `least`: how far away (m) that farthest robot has to be.
func _room_for(dist: float, least: float = 0.0) -> bool:
	if dist >= PROMOTE_M:
		return false
	if near_count() < max_near:
		return true
	var far: Dictionary = {}
	var most: float = maxf(dist + TRADE_M, least)
	for u: Dictionary in _near_list:
		if is_same(u, rescue) or is_same(u, hiccup) or str(u["mode"]) in ["hello", "passenger"]:
			continue
		var d: float = _focus_dist(unit_dir(u))
		if d > most:
			most = d
			far = u
	if far.is_empty():
		return false
	_demote(far)
	return true


## Lumi walks and robots drive, so with every body taken look now and then whether the closest
## robot without one is closer than the farthest with one. One trade at a time (a body costs about
## 2 ms); while there are more to make, the next look comes sooner.
func _trade_bodies(delta: float) -> void:
	if _t < _trade_at or _near_list.is_empty() or _near_n < max_near or _near_n >= units.size() \
			or focus == null or not is_instance_valid(focus):
		return
	_trade_at = _t + TRADE_EVERY_S
	var here: Vector3 = surface.up_at(focus.global_position)
	var best: Dictionary = {}
	var closest: float = cos(minf(PROMOTE_M / surface.radius, PI))
	for u: Dictionary in units:
		if u["bot"] != null or is_same(u, rescue) or is_same(u, hiccup):
			continue
		var d: float = here.dot((u["rec"] as Dictionary)["dir"])
		if d > closest:
			closest = d
			best = u
	if best.is_empty() or not _room_for(_focus_dist(unit_dir(best)), TRADE_FAR_M):
		return
	_trade_at = _t + 0.25
	# The time since its last far step is still its own (_far_work_wait: up to 8 s). This frame's
	# share comes with the near robots right after.
	var dt: float = _t - delta - float(best.get("far_t", _t))
	if dt > 0.0:
		SphereCrewSim.advance(best["rec"], dt, surface.radius)
		_think(best, dt)
	_promote(best)


func _focus_dist(d: Vector3) -> float:
	if focus == null or not is_instance_valid(focus):
		return INF
	return surface.up_at(focus.global_position).angle_to(d) * surface.radius


func _promote(u: Dictionary) -> void:
	var rec: Dictionary = u["rec"]
	var b := SphereBot.new()
	if u["role"] != "skim":
		b.crossing = crossing
	b.name = "Bot_%s" % u["name"]
	add_child(b)
	b.setup(surface, rec["dir"], rec.get("heading", Vector3.ZERO))
	b.from_record(rec)
	if visuals:
		var look := "salvage"
		if not Economy.robot_tiers.is_empty():
			var tier := clampi(int(u["tier"]), 0, Economy.robot_tiers.size() - 1)
			look = str(Economy.robot_tiers[tier].get("look", "salvage"))
		b.add_visual(str(u["type"]), look, "%s/%d" % [u["name"], int(u["slot"])])
	SphereRobotKinds.apply(b, str(u["type"]), int(u["tier"]))
	dress(b, str(u["type"]), int(u["tier"]))
	b.kind = str(u["type"])
	b.hull = BotHull.size_of(b.kind)
	b.swarm = swarm
	if swarm:
		swarm.add(b)
	if visuals:  # [v6crew] the state light
		var bd := BotBadge.new()
		bd.name = "Badge"
		b.add_child(bd)
		bd.setup(str(u["role"]), BotBadge.top_of(b.visual) + 0.22, int(u["tier"]), str(u["type"]))
		var lf := BotLife.new()  # how it carries itself: looks at Lumi, nods, rests (visual only)
		lf.name = "Life"
		b.add_child(lf)
		lf.setup(self, u)
		var ch := BotCharacter.new()  # its own habits and found thing (visual only)
		ch.name = "Character"
		b.add_child(ch)
		ch.setup(self, u)
	u["bot"] = b
	u["rescan"] = minf(float(u["rescan"]), 1.0)  # in sight: it no longer waits long between two looks
	_float(u, 0.0)
	u.erase("spd0")
	_near_n += 1
	var at: int = _near_list.size()
	while at > 0 and int(_near_list[at - 1].get("slot", 0)) > int(u.get("slot", 0)):
		at -= 1
	_near_list.insert(at, u)
	SphereBales.dress_cargo(b, (u["carry"] as Array).size(), u.get("manual_info", {}))
	_show_hopper(u)
	u["stall_best"] = INF
	u["stall_t"] = 0.0


## Same looks as a workbench-built robot of this type (see dress_hooks).
static func dress(b: Node3D, type_id: String, tier: int) -> void:
	var want: String = Liveries.equipped()
	var cur: Node = b.get_node_or_null(Liveries.NODE_NAME)
	if cur and str(cur.get_meta("livery", "")) != want:
		b.remove_child(cur)
		cur.queue_free()
		cur = null
	if cur == null and want != "":
		var n: Node3D = Liveries.build(want)
		if n:
			b.add_child(n)
	var vis: Node3D = b.get("visual") as Node3D if "visual" in b else null
	for h: Callable in dress_hooks:
		if h.is_valid():
			h.call(b, vis, type_id, tier)


func _demote(u: Dictionary) -> void:
	u.erase("brush_from")
	var b: SphereBot = u["bot"]
	_yard_drive.forget(b)
	_yard_drive.leave(u, b)
	var keep_cell: int = int((u["rec"] as Dictionary).get("cell", 0))
	# The visible sweep slows for each pickup. Far work is by cell, so the
	# temporary lane speed must never become the drive speed between jobs.
	if u.has("spd0"):
		b.speed = float(u["spd0"])
		u.erase("spd0")
	u["rec"] = SphereCrewSim.demote(b)
	(u["rec"] as Dictionary)["cell"] = keep_cell
	u["bot"] = null
	u.erase("work_due")
	u["far_t"] = _t  # [X005] it thought every frame while near; far time starts now
	_near_n -= 1
	for i: int in _near_list.size():
		if is_same(_near_list[i], u):
			_near_list.remove_at(i)
			break
	if streamer:
		streamer.remove_centre("bot:" + str(u["name"]))


## A boat rides on the water it is over and on the bank when it lands.
func _float(u: Dictionary, delta: float) -> void:
	if str(u["type"]) in SphereRobotKinds.AFLOAT:
		var b: SphereBot = u["bot"]
		SphereRobotKinds.float_on(b, cells.state[unit_cell(u)] == 5, delta)


func _update_centre(u: Dictionary) -> void:
	if streamer == null:
		return
	var key: String = "bot:" + str(u["name"])
	if u["mode"] == "work" or u["mode"] == "go":
		streamer.set_centre(key, (u["bot"] as SphereBot).global_position, SphereStreamer.BODY, RING_M)
	else:
		streamer.remove_centre(key)


# --- The brain (near and far alike) ----------------------------------------------------------

func _think(u: Dictionary, dt: float) -> void:
	var b: SphereBot = u["bot"]
	# Lumi can finish a robot's target while it drives there or sweeps.
	# Keep its hopper and move on without reporting another completed hex.
	var job: int = int(u["job"])
	if job >= 0 and task(u) in ["clean", "skim"] and not (cells.is_dirty(job) or water_dirty(job)):
		_settle_pieces(u, job)  # O046: pay pieces it removed ahead of its account
		_close_paint(u, job)
		_drop_job(u)
		u["rescan"] = 0.0
		if b != null:
			b.stop_m = 0.5
	if b:
		b.working = u["mode"] == "work"
		if u["mode"] != "hello":  # called away in the middle of its look round it went on spinning
			b.look_turn = 0.0
		if u.has("spd0") and u["mode"] != "work":  # [g11] off the lane: its own speed again
			b.speed = float(u["spd0"])
			u.erase("spd0")
		var bd: BotBadge = b.get_node_or_null("Badge") as BotBadge
		if bd != null:  # [v6crew]
			bd.set_state(CrewTalk.state(self, u))
			if str(u["role"]) == "water":
				var rv: RobotVisual = b.visual as RobotVisual
				bd.set_spray(u["mode"] == "work" and task(u) == "water" and not b.has_goal(), rv.nozzle_point if rv != null else Vector3(0, 0.7, -0.55))
				if rv != null:
					rv.set_fill(clampf(float(u.get("water", _tank(u))) / maxf(_tank(u), 0.1), 0.0, 1.0))
		# Piece work: the stand points are outside the walls, so only the last couple of metres skip
		# building avoidance (it would keep a robot off a piece lying against a wall).
		b.avoid_static = not b.working or b.distance_to_goal() > 2.5
		_yard_drive.guide(u, b, dt)
	match str(u["mode"]):
		"passenger":
			return  # Reserved for this flight. Still at the departure yard in the launch save.
		"go", "to_bale", "to_depot", "to_baler", "to_refill":
			if _has_goal(u):
				# A cell is 17 m across: close to its centre counts (another robot may be parked
				# right on it, and separation would keep this one circling).
				if b != null and not b.path.is_empty():
					var wd: float = b.dir.angle_to(b.goal) * surface.radius
					# The clock belongs to one waypoint. The body also takes the next one itself
					# (a corner, or the end of the bridge lane) without resetting it.
					if u.get("wp_goal", Vector3.ZERO) != b.goal:
						u["wp_goal"] = b.goal
						u["wp_best"] = INF
						u["wp_t"] = 0.0
					# Orbit breaker: a waypoint that gets no closer for 3 s (steering round a wall
					# or a parked robot) is passed; the next one leads on.
					if wd < float(u.get("wp_best", INF)) - 0.3:
						u["wp_best"] = wd
						u["wp_t"] = 0.0
					else:
						u["wp_t"] = float(u.get("wp_t", 0.0)) + dt
					# Closely spaced turns already advance in SphereBot.step.
					# Applying the hex pass distance too would skip a second bend.
					var fine := b.goal.angle_to(b.path[0]) * surface.radius < 0.8
					if (crossing == null or not crossing.ramps.has(b.goal)) and ((not fine and wd < _pass_m(b.goal)) or float(u["wp_t"]) > 3.0):
						b.goal = b.path.pop_front()  # waypoints are cell centres: pass near, a bot may sit on one
						u["wp_best"] = INF
						u["wp_t"] = 0.0
				if b != null and b.path.is_empty() and b.distance_to_goal() < ARRIVE_M + (0.0 if b.held_t < 0.25 else HELD_REACH_M):
					_stop(u)
				else:
					_check_stall(u, dt)
					return
			_arrive(u)
		"work":
			_work(u, dt)
		"hello":  # [v6crew]
			_hello(u, dt)
		"refill":
			u["work_t"] = float(u["work_t"]) + dt
			var tank: float = _tank(u)
			if float(u["work_t"]) * maxf(_stat(str(u["type"]), "refill_rate", int(u["tier"])), 1.0) >= tank:
				u["water"] = tank
				u["log"]["refills"] = float(u["log"].get("refills", 0.0)) + 1.0
				u["mode"] = "idle"
				u["rescan"] = 0.0
		_:
			u["rescan"] = float(u["rescan"]) - dt
			# [O208] A near robot over this tick's budget looks next tick (far records and run_far
			# are stepped once a second or by tests, and stay unlimited).
			if float(u["rescan"]) > 0.0 or (b != null and _finds_left <= 0):
				u["log"]["idle_s"] = float(u["log"]["idle_s"]) + dt
				return
			if b != null:
				_finds_left -= 1
			if _find_job(u):
				u["tries"] = 0
			else:
				u["log"]["idle_s"] = float(u["log"]["idle_s"]) + dt
				_look_later(u)


func _find_job(u: Dictionary) -> bool:
	_first_jobs.erase(u.slot)
	u.erase("task")
	var role: String = u["role"]
	var here: int = unit_cell(u)
	# Failed routes hide a job from the whole crew. A home robot stranded
	# across the broken bridge must wait with its load before trying any.
	if crossing and role != "skim" and int(u["hub"]) == hub_cell and crossing.cut_off(land_cell(here)):
		u["idle"] = "no path"
		return false
	if role == "haul":
		if u["type"] == "multibot" and float(u["hopper"]) > 0.0:
			_drop_bale(u)  # a partial load from its previous job
		return _find_haul(u, here)
	# A saved Multibot may have changed jobs with cargo on board. Deliver that
	# load once before resuming its assigned work, without claiming new bales.
	if not (u["carry"] as Array).is_empty():
		return _deliver_load(u)
	if role in ["clean", "skim"] and float(u["hopper"]) >= _capacity(u):
		if _bank_full(u):
			u["idle"] = "bank full"
			return false
		_drop_bale(u)
	if role in CrewTending.ROLES and tending.live():
		return _find_tending(u, here)
	if role == "water" and float(u.get("water", _tank(u))) < WATER_PER_CELL:
		return _go_refill(u, here)
	if role == "plant" and spend_seeds and not GameState.can_afford("seeds", BigNum.from_float(1.0)):
		u["idle"] = "out of seeds"
		return false
	var c := -1
	if role == "clean" and (u.has("sweep_near") or u.has("stay_at")):
		c = _claim_beside(u, here)
		if c < 0 and _assign_dirty:
			# Its sweep just ended. Let the painted zones call it before it
			# claims, or it starts toward unpainted ground for one beat.
			_assign_zones()
			if int(u["job"]) >= 0:
				return true  # a single pinned tile called it: order() routed and claimed it
	if c < 0 and role == "clean" and _owed.has(int(u["hub"])) and not (is_called(u) and _open_paint(zone_for("clean", int(u["hub"])))):
		var debt := _owed_cells(int(u["hub"]))
		if not debt.is_empty():
			c = _claim_in(here, int(u["hub"]), region_m(), "clean", str(u["name"]), debt)
	if c < 0:
		c = claim_dirty(here, int(u["hub"]), rings, role, str(u["name"]), is_called(u))
	if c < 0:
		if _bank_full(u):
			u["idle"] = "bank full"
			return false
		if role in ["clean", "skim"] and float(u["hopper"]) > 0.0:
			_drop_bale(u)  # nothing left: bale what it has so the haulers can take it
		# Between cleaning jobs a Multibot can take a load to its own scale.
		# Keep the assignment so a new sweep takes priority after delivery.
		if role == "clean" and u["type"] == "multibot" and not bales.is_empty() and _find_haul(u, here):
			return true
		u["idle"] = {"clean": "zone clean", "plant": "nothing to plant", "water": "nothing to water", "skim": "no lake junk"}.get(role, "idle")
		if role == "clean" and _island_junk(int(u["hub"])):
			u["idle"] = "islands"
		if zone_strict(role) and is_called(u) and not zone_for(role, int(u["hub"])).is_empty():
			u["idle"] = "zone done"  # [v6crew] its painted zone is finished (work may wait outside it)
		return false
	u["job"] = c
	u["idle"] = ""
	return _route_to(u, c, "go")


## A planter's or waterer's next hex. With none in reach (or no way to water) it cleans, slowly, so
## it is never idle beside dirty ground.
func _find_tending(u: Dictionary, here: int) -> bool:
	var role: String = u["role"]
	var hub := int(u["hub"])
	var c := -1
	if not tending.resting(role, hub):
		c = claim_dirty(here, hub, rings, role, str(u["name"]), is_called(u))
		if c < 0:
			tending.rest(role, hub)
	if c >= 0:
		if float(u["hopper"]) > 0.0:
			_drop_bale(u)  # what it picked up while helping
		if role == "water" and float(u.get("water", _tank(u))) < WATER_PER_CELL:
			release(c)
			if _go_refill(u, here):
				return true
		else:
			u["job"] = c
			u["idle"] = ""
			if _route_to(u, c, "go"):
				return true
		tending.rest(role, hub)  # no way there or no water: help out before the next try
	if float(u["hopper"]) >= _capacity(u):
		_drop_bale(u)
	c = claim_dirty(here, hub, rings, "clean", str(u["name"]), false)
	if c >= 0:
		u["job"] = c
		u["idle"] = ""
		if _route_to(u, c, "go"):
			u["task"] = "clean"
			return true
		return false
	if float(u["hopper"]) > 0.0:
		_drop_bale(u)
	u["idle"] = "nothing to plant" if role == "plant" else "nothing to water"
	return false


func _route_from_worker(u: Dictionary, c: int) -> PackedInt32Array:
	var here: int = unit_cell(u)
	if crossing != null and u["role"] != "skim" and crossing.on_deck(unit_dir(u)):
		here = crossing.east_end if crossing.east.has(c) else crossing.west_end
	return route(here, c, str(u["role"]))


func _route_to(u: Dictionary, c: int, mode: String) -> bool:
	var p := _route_from_worker(u, c)
	if p.is_empty():
		if DevHooks.has("crew-debug"):  # [v5play]
			var here := unit_cell(u)
			var nb_ok: int = 0
			for o: int in grid.neighbors(here):
				nb_ok += 1 if cells.state[o] != 5 and not blocked.has(o) else 0
			var nb_ok2: int = 0
			for o2: int in grid.neighbors(c):
				nb_ok2 += 1 if cells.state[o2] != 5 and not blocked.has(o2) else 0
			print("[crew] no path: %s %s %s from cell %d (state %d blocked %s, %d open nbrs) to cell %d (state %d blocked %s, %d open nbrs) %.0f m" % [u["name"], u["role"], mode,
				here, cells.state[here], blocked.has(here), nb_ok, c, cells.state[c], blocked.has(c), nb_ok2, grid.distance_m(here, c)])
		_skip[c] = _t + SKIP_S
		if mode == "go":
			if u.role != "find":
				release(c)
			u["job"] = -1
		u["mode"] = "idle"
		u["idle"] = "no path"
		return false
	_go(u, p)
	u["mode"] = mode
	return true


func _arrive(u: Dictionary) -> void:
	match str(u["mode"]):
		"go":
			u["mode"] = "work"
			u["work_t"] = 0.0
		"to_bale":
			var bi: int = _bale_index(int(u["bale"]))
			if bi >= 0:
				var id := int(bales[bi]["id"])
				var source: JunkCube = bale_view.cube_of(id) if bale_view else null
				# In a crowded yard a bale can roll beyond the forks after
				# dispatch, even between two updates of its street record.
				if smart() and bale_view and bale_view.still_owned(id):
					var at: Vector3 = surface.up_at(source.global_position) if source else bales[bi].get("dir", Vector3.ZERO)
					if at != Vector3.ZERO and unit_dir(u).angle_to(at) * surface.radius > ARRIVE_M:
						bales[bi]["dir"] = at
						bales[bi]["cell"] = grid.cell_at(at)
						_drop_job(u)
						u["rescan"] = 0.0
						return
				if bale_view == null or bale_view.take(id):
					# Lumi's adopted bales already include the home bin's rate.
					# Keep their bare prices in case a different scale takes them.
					var slot := str((u["carry"] as Array).size())
					if bales[bi].has("raw"):
						var raw: Dictionary = u.get("manual_raw", {})
						raw[slot] = bales[bi]["raw"]
						u["manual_raw"] = raw
					# A conveyor can put it back into the world. Crew colours
					# share the display data, never the manual price.
					if not bales[bi].has("raw") or bales[bi].has("info"):
						var details: Dictionary = u.get("manual_info", {})
						if bales[bi].has("raw"):
							details[slot] = JunkCube.saved_info(bales[bi]["info"])
						else:
							details[slot] = {"crew_tint": SphereBales.crew_tint(bales[bi])}
						u["manual_info"] = details
					(u["carry"] as Array).append(float(bales[bi]["value"]))
					if u["bot"]:
						SphereBales.collect(u["bot"], (u["carry"] as Array).size(), source, SphereBales.appearance_of(bales[bi]))
				_unlist_bale(bales[bi])
				bales.remove_at(bi)
			u["bale"] = -1
			u["mode"] = "idle"
			u["rescan"] = 0.0
		"to_depot":
			var outpost: bool = u.get("drop") == "outpost"
			var depot := _outpost_at_drop(u) if outpost else _yard_scale(int(u["hub"]))
			var arrived := not outpost or depot != null
			if u.get("drop") != "conveyor" and not outpost:
				var pad := surface.up_at(depot.global_position) if depot else drop_dir(int(u["hub"]))
				arrived = unit_dir(u).angle_to(pad) * surface.radius <= OUTER_DROP_RING_M + ARRIVE_M
			if not arrived:
				u["mode"] = "idle"  # keep the cargo and choose a live scale next tick
				u["rescan"] = 0.0
				return
			var cargo: Array = u["carry"]
			var manual: Dictionary = u.get("manual_raw", {})
			u["log"]["hauled"] = float(u["log"]["hauled"]) + cargo.size()
			var spots: Array[Vector3] = []
			if str(u.get("drop", "")) == "conveyor" and add_cube_fn.is_valid():
				spots = conveyor_drop_spots(u["bot"], cargo.size())
			# Real bales onto the conveyor's hopper; the belt carries them to the Depot.
			# [v14qa] ON the hopper's pad (the belt takes only what lies there): they were dropped
			# where the Haul Bug stopped, a step short of it, beside the Depot, where nothing picks
			# a loose bale up (38 on the home pad by 91 bot minutes, travel helper's soak).
			# Side by side, as many as the pad has room for; the rest of the load is sold as at
			# the Depot (see conveyor_drop_spots).
			for k: int in spots.size():
				var x := float(manual.get(str(k), cargo[k]))
				var saved: Dictionary = u.get("manual_info", {}).get(str(k), {})
				var info := SphereBales.cargo_info(saved, k)
				var cube := JunkCube.create(BigNum.from_float(x), info)
				cube.set_meta("crew_delivery", true)  # the scale shows the receipt when the belt actually delivers it
				add_cube_fn.call(cube)
				cube.global_position = spots[k]
			var rest: float = 0.0
			var weighed := 0.0
			var lumis := 0  # Lumi's own bales weighed on a scale
			for k: int in range(spots.size(), cargo.size()):
				if depot and (outpost or manual.has(str(k))):
					weighed += float(manual.get(str(k), cargo[k]))
					if manual.has(str(k)):
						lumis += 1
				else:
					rest += float(cargo[k])
			if depot and rest + weighed > 0.0:
				weighed *= depot.sell_factor()
				depot.cashed += cargo.size() - spots.size()
				if lumis > 0 and _card_sells_bales():
					GameState.inc_stat("cubes_cashed", lumis)
				if outpost:
					GameState.inc_stat("outpost_bales", cargo.size())
				if u["bot"] and u.get("drop") != "conveyor":
					SphereBales.release_to_scale(u["bot"], depot)
			cargo.clear()
			u.erase("manual_raw")
			u.erase("manual_info")
			u["drop"] = ""
			SphereBales.dress_cargo(u["bot"], 0)
			u["mode"] = "idle"
			u["rescan"] = 0.0
			cash(rest, int(u["hub"]), u["bot"], weighed)
		"to_baler":
			var bl: Node = _baler()
			if bl != null and float(u["hopper"]) > 0.0 and bl.call("can_accept", float(u["hopper"])):
				var from: Vector3 = (u["bot"] as SphereBot).global_position if u["bot"] != null else surface.ground(unit_dir(u))
				bl.call("accept", _hopper_contents(float(u["hopper"])), from + surface.up_at(from) * 0.8)
				u["log"]["dumps"] = float(u["log"].get("dumps", 0.0)) + 1.0
				GameState.inc_stat("robot_dumps")
				u["hopper"] = 0.0
				_show_hopper(u)
			elif float(u["hopper"]) > 0.0:
				_drop_bale(u)  # the baler filled up meanwhile
			u["mode"] = "idle"
			u["rescan"] = 0.0
		"to_refill":
			u["mode"] = "refill"
			u["work_t"] = 0.0


func _work(u: Dictionary, dt: float) -> void:
	var c: int = int(u["job"])
	var role: String = task(u)
	if c < 0:
		u["mode"] = "idle"
		return
	if role != str(u["role"]) and tending.has_work(u):  # helping out: back to its own job
		_settle_pieces(u, c)
		_leave_patch(u)
		_drop_job(u)
		u["pid"] = -1
		u["rescan"] = 0.0
		return
	if role in CrewTending.ROLES and tending.live():
		tending.work(u, role, dt)
		return
	if role == "find":
		if not wants(role, c):
			_finish_job(u)
			return
		u.work_t += dt * _stat("finder", "work_rate", int(u.tier))
		if u.work_t >= 15.0:
			# Mark before wallet signals. A synchronous save must not repeat this find.
			searched[c] = true
			_finish_job(u)
			# One specialist serves every yard. Scale with local bases, never lifetime stats.
			# [O030] No Verdance-sized cap: far-hub Parts prices keep growing x1.4 per hub on
			# the 8-20 hub planets, so the find keeps pace with the bases woken here.
			var yield_parts := 2.0 * (1 + Hub.far_restored())
			Settlement.pay_parts_once("finder:%d" % c, yield_parts)  # [x018] one receipt per searched cell
		return
	if role == "plant" or role == "water":
		var rate: float = maxf(_stat(str(u["type"]), "work_rate", int(u["tier"])), 0.1)
		u["work_t"] = float(u["work_t"]) + dt * rate
		if float(u["work_t"]) < 3.0:
			return
		if role == "plant" and cells.state[c] == 1:
			if not spend_seeds or GameState.spend("seeds", BigNum.from_float(1.0)):
				cells.set_state(c, 2)
				u["log"]["planted"] = float(u["log"]["planted"]) + 1.0
		elif role == "water" and cells.state[c] == 2:
			cells.set_state(c, 3)
			u["water"] = maxf(0.0, float(u.get("water", _tank(u))) - WATER_PER_CELL)
			u["log"]["watered"] = float(u["log"]["watered"]) + 1.0
		cell_worked.emit(c)
		_finish_job(u)
		return
	if u["bot"] != null and field != null and field.materialized[c] == 1 and field.hex_clean[c] == 0:
		_work_pieces(u, c, dt)
		return
	var upc: float = units_per(c)
	var have: float = junk_left(c) * upc
	var take: float = minf(have, _unit_rate(u) * dt)
	var swept := work_cell(c, (have - take) / upc)
	if swept >= 0.0:
		# A large final piece can finish the hex ahead of the fractional
		# clock. Credit it once before retiring the claim.
		take = maxf(0.0, have - swept * upc)
	u["hopper"] = float(u["hopper"]) + take
	_show_hopper(u)
	u["log"]["junk"] = float(u["log"]["junk"]) + take
	if not (cells.is_dirty(c) or water_dirty(c)):
		_cell_done(u)
		_finish_job(u)
	if float(u["hopper"]) >= _capacity(u):
		_hopper_full(u)
	_far_work_wait(u, c)


## A record on a tile with no real pieces only changes anything when the tile is done or its
## hopper is full, so that is when it is stepped next (at the latest after far_work_every, which
## keeps the tile's level on the map moving). The work is linear in time and the step is handed
## all the time since the last one, so the tile and the hopper end up where 0.25 s steps put them.
## Each step writes the cell and wakes everything that listens to it (about 0.1 ms), which is
## what a crew of thousands could not pay four times a second per robot.
func _far_work_wait(u: Dictionary, c: int) -> void:
	u.erase("work_due")
	if far_work_every <= far_every or u["bot"] != null or u["mode"] != "work" or int(u["job"]) != c:
		return
	if field != null and field.materialized[c] == 1:
		return  # real pieces lie here (Lumi is near): they go one by one, as before
	var rate: float = _unit_rate(u)
	if rate <= 0.0:
		return
	# The tile is done once only a crumb is left (SphereCells.CLEAN_LEFT), not at zero.
	var left: float = maxf(0.0, junk_left(c) - SphereCells.CLEAN_LEFT) * units_per(c)
	# Small crews keep far_work_every; past FAR_WORK_CREW far robots the tiles in between are
	# written less often, so the writes per second stop growing with the crew.
	var every: float = clampf(far_work_every * float(units.size() - _near_n) / float(FAR_WORK_CREW), far_work_every, maxf(far_work_every, FAR_WORK_MAX_S))
	var wait: float = minf(every, minf(left, _capacity(u) - float(u["hopper"])) / rate)
	if wait > far_every:
		u["work_due"] = _t + wait
		u["work_job"] = c


## A near robot on a hex with real pieces: it drives to the nearest piece, scoops it (the arm
## animates while `working`) and takes it whole, at the same CrewRate.unit_rate as everywhere else
## (work time accrues while it drives, as in the flat game's rate: travel + pick).
const REACH_M: float = 1.1
const HELD_REACH_M: float = 2.6
const PIECE_GIVEUP_S: float = 6.0


## Far simulation removes whole pieces for fractional work. On the first
## visible step settle the difference once, excluding anything Lumi took
## since the last write. Clear the ledger before any cargo listeners run.
## O046: the balance is signed. Far work can also be paid ahead of the
## pieces (a piece still lying is already in the hopper); the near sweep would
## pay that piece again, so the robot gives the prepaid part back.
func _settle_pieces(u: Dictionary, c: int) -> void:
	if not _left.has(c):
		return
	var a: Array = _left[c]
	var owed := (float(a[0]) - float(a[1])) * units_per(c)
	_left.erase(c)
	if owed == 0.0:
		return
	var hop: float = float(u["hopper"])
	var d: float = owed if owed > 0.0 else -minf(-owed, hop)
	u["hopper"] = hop + d
	u["log"]["junk"] = maxf(0.0, float(u["log"]["junk"]) + d)
	_show_hopper(u)


func _work_pieces(u: Dictionary, c: int, dt: float) -> void:
	_settle_pieces(u, c)
	if float(u["hopper"]) >= _capacity(u):
		_hopper_full(u)
		return
	var b: SphereBot = u["bot"]
	var pid: int = int(u.get("pid", -1))
	if pid < 0 or field.piece_alive[pid] == 0 or field.piece_hex[pid] != c:
		var sw: Dictionary = _sweep_of(u, c, b.global_position)
		pid = _next_piece(c, sw)
		u["pid"] = pid
		u["piece_t"] = 0.0
		if pid < 0:
			work_cell(c, 0.0)  # nothing left to see: settle the hex clean
			_cell_done(u)
			_finish_job(u)
			return
		b.stop_m = SWEEP_STOP_M
		u["reach_at"] = _lane_stand(c, sw, field.piece_pos[pid], b.global_position)
		b.go_to_point(u["reach_at"])
	var per_unit: float = units_per(c) / maxf(field.hex_total[c], 0.001)
	var units: float = field.piece_vol[pid] * per_unit
	u["acc"] = minf(float(u.get("acc", 0.0)) + _unit_rate(u) * dt, units * 2.0)
	u["piece_t"] = float(u.get("piece_t", 0.0)) + dt
	var at: Vector3 = u.get("reach_at", field.piece_pos[pid])
	# A robot that a heap or a crate holds back reaches over it.
	var near: bool = b.global_position.distance_to(at) <= REACH_M + (0.4 if b.held_t < 0.25 else HELD_REACH_M)
	# [g11] One steady crawl along the lane: as fast as gets it to the next piece when the scoop is
	# ready for it (it used to dash to each piece at full speed and stand there waiting).
	if not u.has("spd0"):
		u["spd0"] = b.speed
	var ready_s: float = maxf(units - float(u["acc"]), 0.0) / maxf(_unit_rate(u), 0.001)
	# On the lane the pace is the scoop's (an upgraded scoop takes pieces faster), not the calm top
	# speed of the drive between hexes: capped there too, a Mk IV crew cleaned 18 hexes for 23.
	b.speed = clampf(b.global_position.distance_to(at) / maxf(ready_s, 0.2), SWEEP_MIN_SPEED, maxf(float(u["spd0"]), _stat_speed(u)))
	if not near and float(u["piece_t"]) < PIECE_GIVEUP_S:
		if not b.has_goal():
			b.go_to_point(at)
		return
	if float(u["acc"]) < units:
		return
	u["acc"] = float(u["acc"]) - units
	_touched[c] = true
	var pickup := field.piece_pos[pid]
	var was_dirty: bool = cells.is_dirty(c) or water_dirty(c)
	field.remove_piece(pid)  # SphereField counts land flips only (the load rule)
	if junk_view != null:
		junk_view.call("hide_piece", pid)
		if junk_view.has_method("refresh_hex"):
			if _focus_dist(unit_dir(u)) < RESTACK_NEAR_M:
				junk_view.call("refresh_hex", c)
			elif not _restack.has(c):
				_restack[c] = _t + RESTACK_S
	var left: float = 1.0 - field.removed_fraction(c) if field.hex_clean[c] == 0 else 0.0
	SphereWork.write_cell(cells, field, c, left)
	cell_worked.emit(c)
	u["pid"] = -1
	u["hopper"] = float(u["hopper"]) + units
	_show_hopper(u, pickup)
	if smart() and u["type"] == "scoopie":
		_brush_lane(u, c, at, pickup, near)
	u["log"]["junk"] = float(u["log"]["junk"]) + units
	if not (cells.is_dirty(c) or water_dirty(c)):
		if was_dirty:
			cell_cleaned.emit(c)
		_cell_done(u)
		b.stop_m = 0.5
		_finish_job(u)
	# The final pickup can also send this robot to a baler. Settle the
	# completed hex before that trip replaces the job.
	if float(u["hopper"]) >= _capacity(u):
		_hopper_full(u)


## Join two real pickups along the lane centre. A timeout, a reach round a
## wall or an invisible body breaks the strip. This point only lives for
## the current job, like the sweep direction, and never enters the save.
func _brush_lane(u: Dictionary, c: int, at: Vector3, pickup: Vector3, near: bool) -> void:
	var trail := CleanTrail.live
	var b: SphereBot = u["bot"]
	var prev: Vector3 = u.get("brush_from", Vector3.ZERO)
	u.erase("brush_from")
	if not near or not trail or not b.visual or not b.visual.is_visible_in_tree() or not trail.covers_pickup(field, at):
		return
	var cam := b.get_viewport().get_camera_3d()
	if cam and not cam.is_position_in_frustum(at):
		return
	var xy := _hex_xy(c, at)
	if absf(xy.x - _hex_xy(c, pickup).x) > 0.25 or grid.cell_at_from(at, c) != c:
		return
	u["brush_from"] = at
	if prev == Vector3.ZERO or not trail.covers_pickup(field, prev) or lane_of(_hex_xy(c, prev).y) != lane_of(xy.y):
		return
	var gap := prev.distance_to(at)
	if gap > 0.3 and gap <= 1.5 * LANE_M and _dry_street(surface.up_at(prev), surface.up_at(at)):
		var radius := LANE_M * 0.45
		CleanTrail.sweep(prev, at, radius)
		var litter := world.get("litter") as SphereLitter if is_instance_valid(world) else null
		if litter and litter.sfield == field:
			litter.sweep_lane(prev, at, radius)


## Where to stand to scoop a piece at `p` (robot at `from`): the piece itself, or the first spot
## clear of the buildings on the way back toward the robot (the arm reaches in; the robot never
## drives into a wall).
func _approach(p: Vector3, from: Vector3, margin: float = 0.35) -> Vector3:
	if swarm == null:
		return p
	var d: Vector3 = surface.up_at(p)
	var back: Vector3 = surface.up_at(from)
	var total: float = d.angle_to(back) * surface.radius
	var k: float = 0.0
	while _inside_building(d, margin) and k < total:
		k += 0.5
		d = SphereMath.slerp_safe(surface.up_at(p), back, clampf(k / maxf(total, 0.01), 0.0, 1.0))
	return surface.ground(d)


## How close a waypoint must be before the next one: generous in the open (a robot may sit on a
## cell centre), tight next to a building (so corners are not cut through the wall).
func _pass_m(wp: Vector3) -> float:
	if swarm != null and not swarm.obstacles_near(wp, 2.5).is_empty():
		return PASS_TIGHT_M
	return PASS_M


## `d`, or the nearest spot clear of buildings (a robot never starts inside a wall).
func _free_spot(d: Vector3) -> Vector3:
	if swarm == null or not _inside_building(d):
		return d
	for ring_m: float in [3.0, 5.0, 8.0, 12.0, 17.0]:
		for k: int in 12:
			var side: Vector3 = SphereMath.any_perpendicular(d).rotated(d, float(k) / 12.0 * TAU)
			var q: Vector3 = SphereMath.advance(d, side, ring_m / surface.radius)[0]
			if not _inside_building(q):
				return q
	return d


## Whether a Haul Bug can drive up to a bale lying at `d`: the spot itself, or a spot within its
## reach of the bale (ARRIVE_M), is clear of the buildings. A bale Lumi put down in a nook between
## buildings was taken for the crew's, and a Haul Bug stood 10 m from it, stalled, again and again
## ("[soak] WARN robot Piston-50 (haulbug) stuck ... mode to_bale").
const HAUL_STAND_M: float = 2.0


func hauler_can_reach(d: Vector3) -> bool:
	var walls := swarm
	if not _site_obs.is_empty() and _focus_dist(d) > SphereBales.NEAR_M:
		var hub := nearest_hub(d)
		if hub >= 0:
			walls = _walls_at(hub)
	if walls == null or not _inside_building(d, HAUL_CLEAR_M, walls):
		return true
	for k: int in 8:
		var side: Vector3 = SphereMath.any_perpendicular(d).rotated(d, float(k) / 8.0 * TAU)
		if not _inside_building(SphereMath.advance(d, side, HAUL_STAND_M / surface.radius)[0], HAUL_CLEAR_M, walls):
			return true
	return false


func _inside_building(d: Vector3, margin: float = 0.35, walls: SphereSwarm = null) -> bool:
	if walls == null:
		walls = swarm
	for ob: Array in walls.obstacles_near(d, margin + 0.05):
		if d.angle_to(ob[0]) * surface.radius < float(ob[1]) + margin:
			return true
	return false


## [g11] A Scoopie mows its hex in straight lanes (LANE_M apart, there and back), so the clean
## ground grows behind it as one strip after another. It used to take whichever piece was nearest:
## a zig-zag of short dashes (13 steering reversals a robot-minute, 8000 degrees of turning per
## 100 m, --bot-motion) that left the hex speckled until the very end.
const LANE_M: float = 2.0
const SWEEP_STOP_M: float = 0.35
const SWEEP_MIN_SPEED: float = 0.45
## A lane's stand point keeps this far off a building's circle (the body is 0.35 m).
const LANE_WALL_M: float = 0.5


## The lanes of hex `c` for robot `u`: laid along the hex's east axis, starting on the side and at
## the end the robot stands nearest to when it begins ({c, sx, sy}).
func _sweep_of(u: Dictionary, c: int, from: Vector3) -> Dictionary:
	var sw: Dictionary = u.get("sweep", {})
	if int(sw.get("c", -1)) == c:
		return sw
	var xy: Vector2 = _hex_xy(c, from)
	sw = {"c": c, "sx": -1.0 if xy.x > 0.0 else 1.0, "sy": -1.0 if xy.y > 0.0 else 1.0}
	u["sweep"] = sw
	return sw


## A world point in hex `c`'s own metres (x east, y south of its centre).
func _hex_xy(c: int, p: Vector3) -> Vector2:
	var o: Vector3 = grid.centers[c]
	var fr: Basis = SphereGrid.frame(o)
	var rel: Vector3 = surface.up_at(p) - o
	return Vector2(rel.dot(fr.x), rel.dot(fr.z)) * surface.radius


static func lane_of(y: float) -> int:
	return int(floor((y + 40.0) / LANE_M))


## Where a piece comes in the sweep (lower first): lane by lane, each lane the other way.
static func sweep_key(xy: Vector2, sw: Dictionary) -> float:
	var lane: int = lane_of(xy.y * float(sw["sy"]))
	var x: float = xy.x * float(sw["sx"])
	return float(lane) * 1000.0 + (x if lane % 2 == 0 else -x)


func _next_piece(c: int, sw: Dictionary) -> int:
	var best: int = -1
	var bk: float = INF
	# _hex_xy() and sweep_key() in one: asked for every piece of the hex each time one is taken, the calls and
	# the hex's axes made anew for each were most of what a cleaner near Lumi cost.
	var o: Vector3 = grid.centers[c]
	var fr: Basis = SphereGrid.frame(o)
	var ex: Vector3 = fr.x * float(sw["sx"])
	var ez: Vector3 = fr.z * float(sw["sy"])
	var mid: Vector3 = surface.center
	var r: float = surface.radius
	for pid: int in field.pieces_in(c):
		if field.piece_alive[pid] == 0:
			continue
		var rel: Vector3 = (field.piece_pos[pid] - mid).normalized() - o
		var lane: int = floori((rel.dot(ez) * r + 40.0) / LANE_M)
		var x: float = rel.dot(ex) * r
		var k: float = lane * 1000.0 + (x if lane % 2 == 0 else -x)
		if k < bk:
			bk = k
			best = pid
	return best


## Where the robot stands for a piece: on its lane's middle line, level with the piece (the arm
## reaches the half lane to either side), so it drives the lane straight.
func _lane_stand(c: int, sw: Dictionary, p: Vector3, from: Vector3 = Vector3.ZERO) -> Vector3:
	var xy: Vector2 = _hex_xy(c, p)
	var sy: float = float(sw["sy"])
	var y: float = ((float(lane_of(xy.y * sy)) + 0.5) * LANE_M - 40.0) * sy
	var o: Vector3 = grid.centers[c]
	var fr: Basis = SphereGrid.frame(o)
	var at: Vector3 = (o + (fr.x * xy.x + fr.z * y) / surface.radius).normalized()
	if swarm == null or from == Vector3.ZERO or not _inside_building(at, LANE_WALL_M):
		return surface.ground(at)
	# A wall stands on the lane there: the last clear spot on the lane line on the robot's side (it
	# stays on its line and the arm reaches in), not a spot slid sideways toward the robot.
	var fx: float = _hex_xy(c, from).x
	var step: float = 0.5 * signf(fx - xy.x) if absf(fx - xy.x) > 0.01 else 0.5
	for k: int in range(1, 17):
		var q: Vector3 = (o + (fr.x * (xy.x + step * k) + fr.z * y) / surface.radius).normalized()
		if not _inside_building(q, LANE_WALL_M):
			return surface.ground(q)
	return _approach(surface.ground(at), from)


func _nearest_piece(c: int, from: Vector3) -> int:
	var best: int = -1
	var bd: float = INF
	for pid: int in field.pieces_in(c):
		if field.piece_alive[pid] == 0:
			continue
		var d: float = from.distance_squared_to(field.piece_pos[pid])
		if d < bd:
			bd = d
			best = pid
	return best


## [v6crew] A robot finished a hex: its own log and its hub's.
func _cell_done(u: Dictionary) -> void:
	u["log"]["cells"] = float(u["log"]["cells"]) + 1.0
	var hl: Dictionary = _hub_log(int(u["hub"]))
	hl["cells"] = float(hl["cells"]) + 1.0


## A cleaner's painted tile is finished, by itself or by Lumi. It now belongs
## beside that patch. Close the patch here, before the cleaner looks for its
## next job, so it cannot leave for a distant order in between.
func _close_paint(u: Dictionary, cell: int) -> void:
	if not zones.has("clean") or not zones["clean"].has(cell) or u.get("role") != "clean":
		return
	u["stay_at"] = cell
	_completed_patch(cell, zones["clean"], {})
	if zones["clean"].is_empty():
		clear_zone("clean")


func _finish_job(u: Dictionary) -> void:
	_close_paint(u, int(u.job))
	u.erase("brush_from")
	u.erase("ordered")
	if u.has("tend_key"):
		u.erase("tend_key")
		if u["bot"] != null:
			(u["bot"] as SphereBot).stop_m = 0.5
	if u.role != "find":
		release(int(u["job"]))
	u["job"] = -1
	u["mode"] = "idle"
	u["rescan"] = 0.0


func _drop_job(u: Dictionary) -> void:
	u.erase("task")
	u.erase("brush_from")
	u.erase("ordered")
	if u.has("tend_key"):
		u.erase("tend_key")
		if u["bot"] != null:
			(u["bot"] as SphereBot).stop_m = 0.5
	if int(u["job"]) >= 0 and u.role != "find":
		release(int(u["job"]))
	u["job"] = -1
	var bi: int = _bale_index(int(u["bale"]))
	if bi >= 0:
		bales[bi]["claimed"] = ""
	u["bale"] = -1
	_stop(u)
	u["mode"] = "idle"


## Near robots only (records move exactly): no progress toward the goal for STALL_S seconds =
## stuck. Drop the job, skip that cell for a while and try another.
func _check_stall(u: Dictionary, dt: float) -> void:
	if u["bot"] == null:
		return
	var d: float = (u["bot"] as SphereBot).distance_to_goal()
	if d < float(u["stall_best"]) - 0.5:
		u["stall_best"] = d
		u["stall_t"] = 0.0
		return
	u["stall_t"] = float(u["stall_t"]) + dt
	if float(u["stall_t"]) < STALL_S:
		return
	if DevHooks.has("crew-debug"):  # [g11] what a stalled robot was after, and what stood in its way
		var sb: SphereBot = u["bot"]
		var wall_m: float = INF
		for ob: Array in (swarm.obstacles_near(sb.dir, 6.0) if swarm != null else []):
			wall_m = minf(wall_m, sb.dir.angle_to(ob[0]) * surface.radius - float(ob[1]))
		var bot_m: float = INF
		for o: Dictionary in units:
			if not is_same(o, u) and o["bot"] != null:
				bot_m = minf(bot_m, (o["bot"] as SphereBot).dir.angle_to(sb.dir) * surface.radius)
		var fin: Vector3 = sb.path[sb.path.size() - 1] if not sb.path.is_empty() else sb.goal
		var fin_wall: float = INF
		for ob2: Array in (swarm.obstacles_near(fin, 6.0) if swarm != null and fin != Vector3.ZERO else []):
			fin_wall = minf(fin_wall, fin.angle_to(ob2[0]) * surface.radius - float(ob2[1]))
		print("[crew] stall: %s %s %s cell %d, %.1f m to the next point (%d more), end %.1f m off, nearest wall %.1f m, nearest robot %.1f m, end to wall %.1f m, drop %s, job %d bale %d" % [
			u["name"], u["role"], u["mode"], unit_cell(u), sb.distance_to_goal(), sb.path.size(), sb.dir.angle_to(fin) * surface.radius if fin != Vector3.ZERO else -1.0,
			wall_m, bot_m, fin_wall, str(u.get("drop", "")), int(u["job"]), int(u["bale"])])
		print("[crew] stall2: speed %.2f moving %.2f turn %.2f stop_m %.2f aim angle %.2f working %s avoid %s" % [sb.speed, sb.moving_speed, sb.turn_rate, sb.stop_m,
			sb.heading.signed_angle_to(SphereMath.heading_to(sb.dir, sb.goal, sb.heading), sb.dir) if sb.has_goal() else 0.0, sb.working, sb.avoid_static])
	u["log"]["stall_s"] = float(u["log"]["stall_s"]) + float(u["stall_t"])
	u["log"]["unstuck"] = float(u["log"]["unstuck"]) + 1.0
	u["unstuck_at"] = _t  # [v7play] is_stuck: only a recent escape counts
	if int(u["job"]) >= 0:
		_skip[int(u["job"])] = _t + SKIP_S
	# A Haul Bug that cannot get to its bale leaves that hex's bales for a while, as after a
	# failed route (_find_haul): it had no job cell to skip, took the same bale again at once
	# and stood by it for good ("[soak] WARN robot Rivet-42 (haulbug) stuck at cell 100362 mode
	# to_bale", every minute for 10 minutes, while other bales waited).
	var bi: int = _bale_index(int(u["bale"]))
	if bi >= 0 and str(u["mode"]) == "to_bale":
		_skip[int(bales[bi]["cell"])] = _t + SKIP_S
	var unload := str(u["mode"]) == "to_bale" and not (u["carry"] as Array).is_empty()
	_drop_job(u)
	u["stall_t"] = 0.0
	# Several pickups can share one blocked ramp. Their cooldowns can
	# expire in rotation while a loaded driver keeps trying to top up.
	if unload:
		_deliver_load(u)


# --- Bales and hauling ---------------------------------------------------------------------

func _capacity(u: Dictionary) -> float:
	var c: float = _stat(str(u["type"]), "capacity", int(u["tier"]))
	return c if c > 0.0 else 12.0


## Only a near body has a visible hopper. Streaming and restoring a robot
## set the level immediately. Only a fresh pickup supplies a place to lift from.
func _show_hopper(u: Dictionary, source: Variant = null) -> void:
	var b: SphereBot = u["bot"]
	if b != null and b.visual is RobotVisual:
		(b.visual as RobotVisual).set_hopper(float(u["hopper"]) / _capacity(u), source)


func _drop_bale(u: Dictionary) -> void:
	var units_in: float = float(u["hopper"])
	if units_in <= 0.0:
		return
	u["hopper"] = 0.0
	_show_hopper(u)
	_bale_seq += 1
	var value: float = CrewRate.units_value([{"type": u["type"], "tier": u["tier"]}], units_in)
	# Dropped beside the robot (a little to its side, so a crew's bales don't stack in one spot).
	var d: Vector3 = unit_dir(u)
	var side: Vector3 = SphereMath.any_perpendicular(d).rotated(d, randf() * TAU)
	var at: Vector3 = SphereMath.advance(d, side, 0.9 / surface.radius)[0]
	if swarm != null and _inside_building(at, HAUL_CLEAR_M):  # [v6crew] clear of a hauler's dodge zone
		at = surface.up_at(_approach(surface.ground(at), surface.ground(d), HAUL_CLEAR_M))
	var drop: int = grid.cell_at(at)
	var hub: int = int(u["hub"])
	if u["role"] == "skim":
		at = _shore_slot(grid.cell_at(d), hub)
	elif cells.state[drop] == 5:
		at = _shore_of(drop, hub)
	var cell := grid.cell_at(at)
	bales.append({"id": _bale_seq, "cell": cell, "dir": at, "value": value, "units": units_in, "claimed": "",
		"info": SphereBales.bale_info(units_in, cell)})
	_wake(int(u["hub"]))
	u["log"]["bales"] = float(u["log"]["bales"]) + 1.0
	_hub_log(int(u["hub"]))["bales"] = float(_hub_log(int(u["hub"]))["bales"]) + 1.0  # [v6crew]
	GameState.inc_stat("robot_bales")  # [v6pace] the goal "Robots press 20 bales": the flat Robot wrote it, crews never did


## Nearest land cell centre to a lake cell (BFS, a few rings), or the cell itself.
## [v14qa] c, or for a lake cell the nearest open land cell within 4 rings (c if none). From about
## 68 bot minutes the home Haul Bugs stood "no path" for good (33-44 bales waiting at base 1 by
## 88 min, main and v10base): bales Lumi pressed over a lake (Hover Jets) lay on lake cells, and a
## Haul Bug that drove up to one stood on a lake cell itself; a land route can neither end nor
## start there. The last stretch to the bale is the bale's own spot (_append_goal), as before.
## An island counts as lake here too (_no_land_way): at 77 bot minutes of a soak both home Haul
## Bugs went for a bale on a land hex with lake on every side, found no path ("[crew] no path ...
## to cell 25185 (state 1 blocked false, 0 open nbrs)"), and tried it again every few seconds for
## the rest of the run while 46 bales waited at base 1.
func land_cell(c: int) -> int:
	if c < 0 or not _no_land_way(c):
		return c
	for k: int in grid.cells_around(c, SHORE_RINGS):
		if not blocked.has(k) and not _no_land_way(k):
			return k
	return c


## How far (hexes) a shore is looked for from a lake hex. It was 4: a Skimmer in the middle of a
## wider lake pressed its bale onto the water, where no route ends ("[crew] no path: ... to cell
## 100200 (state 5 blocked false, 0 open nbrs)", four such bales at 100 bot minutes, tried by both
## home Haul Bugs every half minute).
const SHORE_RINGS: int = 12


## A lake cell, or a land cell with lake on every side: no land route starts or ends there.
func _no_land_way(c: int) -> bool:
	if cells.state[c] == 5:
		return true
	for o: int in grid.neighbors(c):
		if cells.state[o] != 5:
			return false
	return true


## [g11] The land a base's Haul Bugs can drive to: every hex joined to its scale over land (the
## graph of route()'s last resort), out to past its reach. Worked out once per base: lakes do not
## move. A bale on any other land (a far shore, a bigger island: Lumi presses bales anywhere with
## the Hover Jets) was picked every half minute by every idle Haul Bug, and each pick ran two
## searches of 6000 hexes that both failed: frames of 90-156 ms, 38 of them in 150 s on a
## 104-minute save, and 20 "[crew] no path" lines to five such bales.
var _land: Dictionary = {}  # hub -> {cell: true}
var _frontiers: Dictionary = {}  # hub -> pending road search, until the whole area is known
var _islands: Dictionary = {}  # hub -> land cut off by water
var _shores: Dictionary = {}  # hub -> ShoreField: the bank each water hex lands its loads on


func _forget_roads(hub: int) -> void:
	_land.erase(hub)
	_frontiers.erase(hub)
	_islands.erase(hub)
	_shores.erase(hub)
	_assign_dirty = true  # painted ground may have gained or lost its road


func _check_bridge(hub: int) -> void:
	if crossing != null and hub == hub_cell and _haul_bridge_open != Bellford.bridge_fixed():
		_haul_bridge_open = Bellford.bridge_fixed()
		_forget_roads(hub)


## Once a cleaner runs out of jobs, check the whole area. A search along
## roads never visits the small islands beyond Bellford's normal ring.
func _island_junk(hub: int) -> bool:
	var home := crossing != null and hub == hub_cell
	_check_bridge(hub)
	if not _islands.has(hub):
		var yard: Dictionary = _empty_work.get(hub, {})
		var resting := float(yard.get("clean", -1.0)) > _t
		if resting and yard.has("clear_land"):
			return false
		var land := SphereWork.region(grid, cells, hub, SiteManager.REGION_RINGS if _surveys.has(hub) else rings)
		if home:
			land = crossing.region(land)
		elif resting and not _land.has(hub) and SphereWork.units_left(cells, land) == 0.0:
			# The whole region is clean. No need to survey a 900 m road
			# network for an island hint until work changes or we rescan.
			yard["clear_land"] = land
			return false
		_islands[hub] = filter_land(hub, land, false)
	for c: int in _islands[hub]:
		if cells.is_dirty(c):
			return true
	return false


## Preserve the order of a saved work region. A cell outside the known
## roads can still be reached by a long detour around the lake.
func filter_land(hub: int, land: PackedInt32Array, connected: bool = true) -> PackedInt32Array:
	var out := PackedInt32Array()
	var roads := {}
	for c: int in land:
		if not roads.has(c):
			roads = haul_land(hub, c)
		if roads.has(c) == connected:
			out.append(c)
	return out


## Continue the same breadth-first search per base. An ordinary pickup
## needs just its own cell. An island, or a caller asking for the complete
## map, still explores every possible land route. Never stop mid-junction.
func haul_land(hub: int, target: int = -1) -> Dictionary:
	_check_bridge(hub)
	if not _land.has(hub):
		var start := land_cell(depot_of(hub))
		_land[hub] = {start: true}
		_frontiers[hub] = {"queue": PackedInt32Array([start]), "head": 0}
	var seen: Dictionary = _land[hub]
	if seen.has(target) or not _frontiers.has(hub):
		return seen
	var pending: Dictionary = _frontiers[hub]
	var q: PackedInt32Array = pending["queue"]
	var home := crossing != null and hub == hub_cell
	var lim: float = (maxf(region_m(), 600.0) + 300.0) / surface.radius
	var o: Vector3 = grid.centers[hub]
	var i: int = pending["head"]
	while i < q.size() and not seen.has(target):
		var c: int = q[i]
		i += 1
		if home and _haul_bridge_open and c == crossing.west_end and not seen.has(crossing.east_end):
			seen[crossing.east_end] = true
			q.append(crossing.east_end)
		for k: int in grid.nbr_count[c]:
			var nb: int = grid.nbr[c * SphereGrid.MAX_N + k]
			if seen.has(nb) or cells.state[nb] == 5 or o.angle_to(grid.centers[nb]) > lim:
				continue
			if home and not _haul_bridge_open and crossing.east.has(nb):
				continue
			seen[nb] = true
			q.append(nb)
	if i == q.size():
		_frontiers.erase(hub)
	else:
		pending["head"] = i
	return seen


## A stalled pickup waits for a retry. Hiring and dispatch must see the
## same available loads as a driver looking for its next job.
func can_pick_up_bale(hub: int, cell: int) -> bool:
	return float(_skip.get(cell, -1.0)) < _t and can_haul(hub, cell)


## A bale in the measured bank neighbourhood belongs to Bellford's haulers too.
func can_haul(hub: int, cell: int) -> bool:
	var home := crossing != null and hub == hub_cell and crossing.includes(cell)
	if not home and hubs.size() > 1 and grid.distance_m(cell, hub) > region_m() + 60.0 and not _survey_for(hub).has(cell):
		return false
	var land := land_cell(cell)
	return haul_land(hub, land).has(land)


## Net loads share slots even when a different boat presses the next bale.
## Sample the bank normal from neighbouring water cells so the line turns
## with the shore. The actual bale list is the reservation list, also on load.
const SHORE_GAP_M := 1.85


func _shore_slot(source: int, hub: int) -> Vector3:
	var anchor := _shore_anchor(source, hub)
	var slot := _free_shore_slot(anchor, hub)
	return slot if slot != Vector3.ZERO else anchor


## The bank a load from `source` belongs on. Bellford has two, so there the road counts too.
func _shore_anchor(source: int, hub: int) -> Vector3:
	if crossing != null and hub == hub_cell and cells.state[source] == 5:
		_check_bridge(hub)
		if not _shores.has(hub):
			_shores[hub] = ShoreField.new(self, hub)
		var bank := (_shores[hub] as ShoreField).bank(source)
		if bank >= 0:
			return grid.centers[bank]
	return _shore_of(source, hub)


## Land where a load may lie for a driver of `hub`.
func shore_usable(c: int, hub: int) -> bool:
	if blocked.has(c) or _no_land_way(c):
		return false
	if crossing and (c == crossing.west_end or c == crossing.east_end):
		return false
	return can_haul(hub, c)


## A boat keeps its load while other loads fill every spot on its bank: they would lie on one
## point. A bank no driver can use, or one too small for any spot, never holds a boat up.
func _bank_full(u: Dictionary) -> bool:
	if str(u["role"]) != "skim" or float(u["hopper"]) <= 0.0 or bales.is_empty():
		return false
	var hub := int(u["hub"])
	var anchor := _shore_anchor(unit_cell(u), hub)
	var bank := grid.cell_at(anchor)
	if not can_haul(hub, bank) or _free_shore_slot(anchor, hub) != Vector3.ZERO:
		return false
	var near := grid.cells_around(bank, 2)
	for bale: Dictionary in bales:
		if int(bale["cell"]) in near:
			return true
	return false


## A free spot on the bank round `anchor`, or ZERO when every one is taken.
func _free_shore_slot(anchor: Vector3, hub: int) -> Vector3:
	var start := grid.cell_at(anchor)
	var walls := _walls_at(hub) if not _site_obs.is_empty() else swarm
	var candidates := grid.cells_around(start, 2)
	var occupied: Array[Vector3] = []
	for bale: Dictionary in bales:
		if int(bale["cell"]) in candidates:
			occupied.append(bale.get("dir", grid.centers[int(bale["cell"])]))
	# Exhaust the waterfront first. If every spot is occupied, move
	# inland one bale at a time, keeping the same distance between rows.
	for row: int in 3:
		for c: int in candidates:
			if not shore_usable(c, hub):
				continue
			var land := grid.centers[c]
			var toward := Vector3.ZERO
			var width := INF
			for nb: int in grid.neighbors(c):
				if cells.state[nb] == 5:
					toward += grid.centers[nb].slide(land)
					width = minf(width, grid.distance_m(c, nb))
			if width == INF:
				if row == 0:
					continue
				width = grid.distance_m(c, grid.neighbors(c)[0])
				toward = anchor.slide(land)
			if toward.length_squared() < 1e-12:
				toward = SphereMath.any_perpendicular(land)
			toward = toward.normalized()
			var along := land.cross(toward).normalized()
			for i: int in [0, 1, -1, 2, -2]:
				var offset := toward * (width * 0.16 - float(row) * SHORE_GAP_M) + along * (float(i) * SHORE_GAP_M)
				if offset.length() > width * 0.42:
					continue
				var slot: Vector3 = SphereMath.advance(land, offset.normalized(), offset.length() / surface.radius)[0]
				if grid.cell_at(slot) != c or (walls != null and _inside_building(slot, HAUL_CLEAR_M, walls)):
					continue
				if crossing and crossing.on_deck(slot):
					continue
				var free := true
				for other: Vector3 in occupied:
					if slot.distance_to(other) * surface.radius < SHORE_GAP_M - 0.01:
						free = false
						break
				if free:
					return slot
	return Vector3.ZERO


## A skimmer needs a shore connected to its own scale. Two neighbouring
## land cells on an island can pass _no_land_way and still strand a bale.
func _shore_of(c: int, hub: int = -1) -> Vector3:
	for k: int in grid.cells_around(c, SHORE_RINGS):
		if not blocked.has(k) and not _no_land_way(k) and (hub < 0 or can_haul(hub, k)):
			return grid.centers[k]
	# Tidewell's open water can be wider than the local search. Reuse the
	# scale's cached road network instead of flooding across the ocean.
	if hub >= 0:
		var best: int = -1
		var nearest: float = INF
		for k: int in haul_land(hub):
			var dist: float = grid.centers[c].distance_squared_to(grid.centers[k])
			if dist < nearest and not blocked.has(k) and not _no_land_way(k) and can_haul(hub, k):
				nearest = dist
				best = k
		if best >= 0:
			return grid.centers[best]
	return grid.centers[c]


## Lumi or a machine took this bale first. Release its driver on that
## handoff rather than searching the entire queue every movement tick.
func bale_taken(bale: Dictionary) -> void:
	for i: int in bales.size():  # this very bale, not one that looks the same
		if is_same(bales[i], bale):
			_unlist_bale(bale)
			bales.remove_at(i)
			break
	if str(bale.get("claimed", "")) == "":
		return
	for u: Dictionary in units:
		if u["mode"] != "to_bale" or int(u["bale"]) != int(bale["id"]):
			continue
		# Finish a crossing to shore, but release a pickup that ended
		# on the deck itself so the driver can turn back immediately.
		if crossing != null and crossing.on_deck(unit_dir(u)) and (u["carry"] as Array).is_empty():
			if not crossing.on_deck(bale.get("dir", Vector3.ZERO)):
				return
		_drop_job(u)
		u["rescan"] = 0.0
		return


func _bale_index(id: int) -> int:
	for i: int in bales.size():
		if int(bales[i]["id"]) == id:
			return i
	return -1


## [v6crew] How good a bale is to fetch next (lower is better, metres). Nearest first, but
## - with bales aboard, the detour off the way home counts, not the distance (no zig-zag back
##   out to a bale behind it while the drop point is ahead);
## - a bale right by one another Haul Bug is already going for costs more (they spread out
##   instead of driving in a bunch to the same pile).
const SPREAD_M: float = 14.0
const SPREAD_COST_M: float = 25.0


func _haul_score(u: Dictionary, here: int, bale: Dictionary, aboard: int, taken: Array[Vector3]) -> float:
	var bc: int = int(bale["cell"])
	# A visible driver can be a full street away from its cell centre.
	# Far records still follow their cell-centre route.
	var bot: SphereBot = u.get("bot")
	var me: Vector3 = bot.dir if bot else grid.centers[here]
	var bd: Vector3 = bale.get("dir", grid.centers[bc])
	var hub := int(u["hub"])
	var road: bool = crossing != null and hub == hub_cell
	var s: float = crossing.distance_m(here, me, bc, bd) if road else me.angle_to(bd) * surface.radius
	if aboard > 0:
		var home: Vector3 = drop_dir(hub)
		var in_reach := bot != null and s < ARRIVE_M
		# Finish the east-bank pile before making the long crossing.
		if road and s <= SPREAD_M and crossing.east.has(here) and crossing.east.has(bc):
			s -= SPREAD_COST_M
		if in_reach:
			# No driving required. Take this before a zero-detour pickup
			# farther along the road, still respecting the other drivers.
			s -= ARRIVE_M
		elif road:
			s += crossing.distance_m(bc, bd, hub, home) - crossing.distance_m(here, me, hub, home)
		else:
			s = s + bd.angle_to(home) * surface.radius - me.angle_to(home) * surface.radius
	for t: Vector3 in taken:
		if t.angle_to(bd) * surface.radius < SPREAD_M:
			s += SPREAD_COST_M
			break
	return s


## Keep a second driver selling locally. With that cover, the lead can
## cross halfway through the usual four trips for a big east-bank backlog.
## Delivered count, crew order and queue order all survive Continue.
const EAST_LOAD_INTERVAL := 4
const EAST_BACKLOG_LOADS := 4
enum EastTrip { LOCAL, FULL_PILE, OLDER_STREET }


func _east_trip(u: Dictionary, here: int, cap: int) -> EastTrip:
	if crossing == null or int(u["hub"]) != hub_cell or str(u["role"]) != "haul" or bales.size() <= cap:
		return EastTrip.LOCAL
	var delivered := int(u["log"]["hauled"])
	var cycle := EAST_LOAD_INTERVAL * cap
	var regular := delivered % cycle >= cycle - cap
	if not regular and (delivered % (2 * cap) < cap or bales.size() < EAST_BACKLOG_LOADS * cap):
		return EastTrip.LOCAL
	if not Bellford.bridge_fixed() or not crossing.crosses(here, crossing.east_end):
		return EastTrip.LOCAL
	var lead := false
	for driver: Dictionary in units:
		if int(driver["hub"]) != hub_cell or str(driver["role"]) != "haul":
			continue
		if lead:
			return EastTrip.OLDER_STREET if regular else EastTrip.FULL_PILE
		if not is_same(driver, u):
			return EastTrip.LOCAL
		lead = true
	# A solo driver still skips alternate turns.
	if lead and regular and delivered % (2 * cycle) < cycle:
		return EastTrip.OLDER_STREET
	return EastTrip.LOCAL


## Waiting bales by base, so a driver looks through its own yard's pile and not the planet's
## (thousands of bales with hundreds of drivers was 17 ms a search). A base's list holds every
## bale it might fetch and every one lying beside such a bale, in the order of `bales`; the exact
## rules (can_pick_up_bale, the spread between drivers) are still applied to each. The lists
## follow `bales` by themselves: new bales are at its end, a removal goes through _unlist_bale
## (one that did not shows in the count or the last bale), and every list is filled afresh
## every BALE_LIST_REFRESH_S. Piles up to BALE_LIST_FROM are read whole, as before.
var _hub_bales: Dictionary = {}  # hub -> Array[Dictionary]
var _hub_bales_key: Array = []
var _hub_bales_n: int = 0
var _hub_bales_last: Dictionary = {}  # the last bale listed
const BALE_LIST_FROM: int = 200
var _hub_bales_t: Dictionary = {}  # hub -> crew time its list was last filled from `bales`
var bale_lists: bool = true  # false: every search reads the whole of `bales`, as before (the bench's control)
const BALE_LIST_REFRESH_S: float = 10.0
const BALE_LIST_MARGIN_M: float = 60.0  # past can_haul's reach: the spread and a bale that rolled


func hub_bales(hub: int) -> Array:
	# A pile this small is read whole, exactly as before.
	if not bale_lists or bales.size() <= BALE_LIST_FROM:
		_hub_bales.clear()
		_hub_bales_n = 0
		return bales
	var key: Array = [hubs.size(), _surveys.size(), rings, crossing != null, hub_cell]
	if key != _hub_bales_key or _hub_bales_n > bales.size() or _hub_bales.is_empty():
		_hub_bales_key = key
		_hub_bales.clear()
		_hub_bales_n = bales.size()
		_hub_bales_last = bales[-1]
	elif _hub_bales_n < bales.size() or not is_same(_hub_bales_last, bales[-1]):
		# Appended since the last look: everything after the last bale listed. If that bale is
		# not where the count says (something was removed as well), start again.
		if _hub_bales_n > 0 and is_same(bales[_hub_bales_n - 1], _hub_bales_last):
			for i: int in range(_hub_bales_n, bales.size()):
				_list_bale(bales[i])
		else:
			_hub_bales.clear()
		_hub_bales_n = bales.size()
		_hub_bales_last = bales[-1]
	if _t - float(_hub_bales_t.get(hub, _t)) > BALE_LIST_REFRESH_S:
		_hub_bales.erase(hub)  # a bale that rolled a long way since it was listed
	if not _hub_bales.has(hub):
		# A base nobody asked about yet (or after a rebuild): fill its list from every bale.
		_hub_bales_t[hub] = _t + fmod(float(hub), BALE_LIST_REFRESH_S)  # not every base in one frame
		var list: Array[Dictionary] = []
		for b: Dictionary in bales:
			if _bale_in_reach(hub, int(b["cell"])):
				list.append(b)
		_hub_bales[hub] = list
	return _hub_bales[hub]


func _list_bale(b: Dictionary) -> void:
	for hub: int in _hub_bales:
		if _bale_in_reach(hub, int(b["cell"])):
			(_hub_bales[hub] as Array).append(b)


## Every removal from `bales` goes through here, so the lists lose the same bale.
func _unlist_bale(b: Dictionary) -> void:
	if _hub_bales.is_empty():
		return
	_hub_bales_n -= 1
	if is_same(b, _hub_bales_last):
		if bales.size() < 2 or not is_same(bales[-1], b):
			_hub_bales.clear()  # the marker is lost: the next look starts again
			return
		_hub_bales_last = bales[-2]
	for hub: int in _hub_bales:
		var list: Array = _hub_bales[hub]
		for i: int in list.size():
			if is_same(list[i], b):
				list.remove_at(i)
				break


## can_haul's reach and a margin, without its land test. Never narrower than can_haul.
func _bale_in_reach(hub: int, cell: int) -> bool:
	if hubs.size() <= 1 or grid.distance_m(cell, hub) <= region_m() + 60.0 + BALE_LIST_MARGIN_M:
		return true
	if crossing != null and hub == hub_cell:
		for c: int in grid.cells_around(cell, 3):
			if crossing.includes(c):
				return true
	var survey: Dictionary = _surveys.get(hub, {})
	if not survey.is_empty():
		for c: int in grid.cells_around(cell, 3):
			if survey.has(c):
				return true
	return false


func _find_haul(u: Dictionary, here: int) -> bool:
	var carry: Array = u["carry"]
	var cap := SphereRobotKinds.bale_limit(str(u["type"]), int(u["tier"]))
	var best: int = -1
	var best_d: float = INF
	var pile: Array = bales  # this base's waiting bales, in queue order
	if carry.size() < cap:
		# Beside a working scale, finish this pile and unload before
		# driving to another block, even with space left on the fork.
		var nearby_pad := Vector3.ZERO
		var at := unit_dir(u)
		if not carry.is_empty():
			var depot := _nearest_scale(int(u["hub"]), at)
			if depot:
				var pad := surface.up_at(depot.global_position)
				if at.angle_to(pad) * surface.radius <= SPREAD_M:
					nearby_pad = pad
		var trip := _east_trip(u, here, cap) if carry.is_empty() else EastTrip.LOCAL
		var east_due := trip != EastTrip.LOCAL
		var east_piles := {}
		var oldest_east := -1
		var first_on_bank := Vector2i(-1, -1)
		var bank_count := Vector2i.ZERO
		var oldest_street := -1
		var before_best := -1
		var taken: Array[Vector3] = []  # [v6crew] bales other Haul Bugs are going for
		pile = hub_bales(int(u["hub"]))
		for o: Dictionary in pile:
			if str(o["claimed"]) != "" and str(o["claimed"]) != str(u["name"]):
				if east_due and crossing.east.has(int(o["cell"])):
					east_due = false
				taken.append(o.get("dir", grid.centers[int(o["cell"])]))
		for i: int in pile.size():
			if str(pile[i]["claimed"]) != "":
				continue
			var bc := int(pile[i]["cell"])
			if not can_pick_up_bale(int(u["hub"]), bc):
				continue
			if nearby_pad != Vector3.ZERO:
				var bd: Vector3 = pile[i].get("dir", grid.centers[bc])
				if minf(nearby_pad.angle_to(bd), at.angle_to(bd)) * surface.radius > SPREAD_M:
					continue
			# Even a distant driver can target a bale beside Lumi before the next display sync.
			if bale_view and not bale_view.still_owned(int(pile[i]["id"])):
				continue
			# Count eligible bales by hex during the ordinary route search.
			# Each pair holds the first queue position and the available count.
			if east_due and crossing.east.has(bc):
				var heap: Vector2i = east_piles.get(bc, Vector2i(i, 0))
				heap.y += 1
				east_piles[bc] = heap
				if heap.y == cap and (oldest_east < 0 or heap.x < oldest_east):
					oldest_east = heap.x
			var d: float = _haul_score(u, here, pile[i], carry.size(), taken)
			if d < best_d:
				best_d = d
				best = i
				before_best = oldest_street
			# Cleaners leave just one or two bales per block. If two loads
			# on one bank predate the nearest job, start at the oldest one.
			# Only the first pickup changes. Loaded forks still work home.
			if east_due and crossing.includes(bc):
				var bank := int(crossing.east.has(bc))
				if first_on_bank[bank] < 0:
					first_on_bank[bank] = i
				bank_count[bank] += 1
				if bank_count[bank] == 2 * cap and (oldest_street < 0 or first_on_bank[bank] < oldest_street):
					oldest_street = first_on_bank[bank]
		# The extra crossing needs four eligible loads and a full, older
		# pile. Small scattered jobs stay on the ordinary rotation.
		var enough := trip == EastTrip.OLDER_STREET or bank_count.y >= EAST_BACKLOG_LOADS * cap
		if enough and oldest_east >= 0 and oldest_east < best and not crossing.east.has(int(pile[best]["cell"])):
			best = oldest_east
		elif trip == EastTrip.OLDER_STREET and before_best >= 0:
			best = before_best
	if best >= 0:
		pile[best]["claimed"] = u["name"]
		u["bale"] = int(pile[best]["id"])
		if _route_pickup(u, here, pile[best]):
			return true
		pile[best]["claimed"] = ""
		u["bale"] = -1
		if carry.is_empty():
			return false
	if not carry.is_empty():
		return _deliver_load(u)
	# Continue forgets the old route, and Lumi can take the last deck bale.
	# Roll clear of the ramp while idle so a new pickup can interrupt the trip.
	if crossing != null and u["role"] == "haul" and not _has_goal(u) and crossing.on_deck(unit_dir(u)):
		_go(u, PackedInt32Array([crossing.west_end]))
		_append_goal(u, _bridge_parking(u))
	u["idle"] = "no bales"
	return false


## Park on the west approach. Reserve the ends of other idle routes too:
## distant drivers arrive exactly on their goals and cannot shuffle apart.
func _bridge_parking(u: Dictionary) -> Vector3:
	var ramp: Vector3 = crossing.lanes[crossing.west_end][1]
	var bridge := crossing.town.bridge
	var taken: Array[Vector3] = []
	for other: Dictionary in units:
		if is_same(other, u) or other.mode != "idle":
			continue
		var bot: SphereBot = other.bot
		var tail: Array = bot.path if bot else other.rec.path
		var goal: Vector3 = bot.goal if bot else other.rec.goal
		if not tail.is_empty():
			goal = tail.back()
		taken.append(goal if goal != Vector3.ZERO else unit_dir(other))
	var walls := _walls_at(hub_cell)
	var back := BellfordBridge.RAMP_M
	while back <= BellfordBridge.APPROACH_M:
		for side: float in [-1.0, 1.0]:
			var spot := bridge.to_global(Vector3(-back, 0.0, side * (bridge.width * 0.5 - HAUL_CLEAR_M))).normalized()
			if taken.any(func(d: Vector3) -> bool: return d.angle_to(spot) * surface.radius < DROP_CLEAR_M):
				continue
			if _dry_street(ramp, spot, walls):
				return spot
		back += 2.5
	# If both shoulders fill, use the same individual slots as the depot.
	return _drop_spot_at(u, bridge.to_global(Vector3.LEFT * BellfordBridge.APPROACH_M * 0.5).normalized())


## A bale left halfway across the Wend belongs to the deck, not the nearest shore.
## Enter by the hauler's own ramp, or stay on the bridge between two pickups.
func _route_pickup(u: Dictionary, here: int, bale: Dictionary) -> bool:
	var at: Vector3 = bale.get("dir", Vector3.ZERO)
	if crossing != null and crossing.on_deck(at):
		if crossing.on_deck(unit_dir(u)):
			_stop(u)
			u["mode"] = "to_bale"
			u["stall_best"] = INF
			u["stall_t"] = 0.0
		else:
			var east := crossing.east.has(here)
			var approach := crossing.east_end if east else crossing.west_end
			if not _route_to(u, approach, "to_bale"):
				return false
			var lane: Array = crossing.lanes[crossing.west_end if east else crossing.east_end]
			_append_goal(u, lane[0])
	elif not _route_to(u, int(bale["cell"]), "to_bale"):
		return false
	_append_goal(u, at)
	return true


func _deliver_load(u: Dictionary) -> bool:
	var drop: Vector3 = _haul_target(u)
	if not _route_to(u, grid.cell_at(drop), "to_depot"):
		return false
	_append_goal(u, drop)
	return true


## Where a hub's haulers cash bales: the start hub's depot, or a hub's own cell (each hub site
## gets its depot anchor in phase D: set depots[hub]).
func depot_of(hub: int) -> int:
	if depots.has(hub):
		return int(depots[hub])
	if hub == hub_cell and depot_cell >= 0:
		return depot_cell
	return hub


## [O061] The card asks Lumi to sell bales (Tidewell "Burn three bales for Salt", which lands with
## two Haul Bugs that adopt his bales after 3 s): his own bales a Haul Bug weighs for him count
## for it. Any other time an automatic sale stays out of the manual count (stats.cubes_cashed).
func _card_sells_bales() -> bool:
	var ob: Variant = world.get("objectives") if is_instance_valid(world) else null
	if not (ob is Object and (ob as Object).has_method("current")):
		return false
	var step: Dictionary = (ob as Object).call("current")
	return step.get("type") == "stat" and step.get("key") == "cubes_cashed"


## Record the final price in the yard's shift. A conveyor's scale handles
## its own wallet credit and receipt when the bale actually reaches it.
func record_sale(hub: int, paid: float) -> void:
	cashed += paid
	var shift := _hub_log(hub)
	shift["cubes"] = float(shift["cubes"]) + paid


func cash(value: float, hub: int = -1, bot: Node3D = null, weighed: float = 0.0) -> void:
	# Receipts from a physical scale already include the restored towns' trade multiplier.
	value = Currencies.crew_pay(value * Hub.trade_mult() + weighed)
	if value <= 0.0:
		return
	var sale_hub: int = hub if hub >= 0 else hub_cell
	record_sale(sale_hub, value)
	GameState.add_crew_sale(BigNum.from_float(value))
	hub_bale_cashed.emit(sale_hub, value)
	bale_cashed.emit(value)
	# Distant crews have no body. Never fire cube_cashed here: that awards Lumi bale XP.
	if not visuals or _t < _next_delivery_fx or not is_instance_valid(bot) or not is_instance_valid(focus):
		return
	if not bot.is_visible_in_tree() or bot.global_position.distance_squared_to(focus.global_position) > 20.0 * 20.0:
		return
	var at := bot.global_position + OrbitUp.up(bot.global_position) * 0.65
	if FeelFx.crew_sale(at, value):
		_next_delivery_fx = _t + 4.0


# --- Status, report, save ------------------------------------------------------------------

func status_text(u: Dictionary) -> String:
	match str(u["mode"]):
		"go":
			return "heading to hex %d" % int(u["job"])
		"work":
			return {"find": "searching", "plant": "planting", "water": "watering", "skim": "skimming"}.get(task(u), "cleaning") + " hex %d" % int(u["job"])
		"to_bale":
			return "fetching a bale"
		"to_depot":
			return "hauling %d bales" % (u["carry"] as Array).size()
		"to_baler":
			return "tipping into the baler"
		"to_refill", "refill":
			return "refilling"
	return "idle: %s" % (str(u["idle"]) if str(u["idle"]) != "" else "waiting")


## A robot is stuck if it is stalled right now, or got stuck more than twice.
## [v7play] Stuck now: stalled half the stall time, or freed from a stall in the last STUCK_RECENT_S.
## (It used to count escapes over the robot's whole life, so a robot with 3 old escapes showed
## "needs help" in the Command view, and in the soak, for the rest of the game.)
const STUCK_RECENT_S: float = 30.0
func is_stuck(u: Dictionary) -> bool:
	return float(u["stall_t"]) >= STALL_S * 0.5 or _t - float(u.get("unstuck_at", -1.0e9)) < STUCK_RECENT_S


func stuck_count() -> int:
	var n: int = 0
	for u: Dictionary in units:
		if is_stuck(u):
			n += 1
	return n


func cells_cleaned() -> int:
	var n: int = 0
	for u: Dictionary in units:
		n += int(u["log"]["cells"])
	return n


func _maybe_report() -> void:
	if _report_done or not (DevHooks.has("bot-report") or DevHooks.has("robots") or DevHooks.has("orbit-far-crew") or DevHooks.has("fabricator-build")) or not DevHooks.has("quit-after"):
		return
	if DevHooks._elapsed >= DevHooks.get_f("quit-after", 5.0) - 1.0:
		_report_done = true
		reporting.emit()
		print_report()


func print_report() -> void:
	print("[bots] ---- robot report (%d robots, %d near, %d far, %d hexes cleaned, %d bales waiting, %.0f cubes cashed) ----" % [
		units.size(), near_count(), units.size() - near_count(), cells_cleaned(), bales.size(), cashed])
	for u: Dictionary in units:
		var parts: PackedStringArray = []
		for k: String in LOG_KEYS:
			if k != "stall_s" and k != "idle_s" and float(u["log"][k]) > 0.0:
				parts.append("%s=%s" % [k, str(snappedf(float(u["log"][k]), 0.1))])
		print("[bots] %-12s %-9s Mk%d %-4s %5.0fm | %s | %s | stalled %.0fs | idle %.0fs" % [u["name"], u["type"], int(u["tier"]) + 1, "near" if is_near(u) else "far",
			_focus_dist(unit_dir(u)) if focus else -1.0, ", ".join(parts), status_text(u), float(u["log"]["stall_s"]), float(u["log"]["idle_s"])])
	if field != null and terrain_for_recount != null:  # live ledger vs what a reload would count
		var re := SphereField.new(grid, terrain_for_recount, cells, 7)
		print("[bots] field cleaned live %d, recount from cells %d %s" % [field.cleaned_count, re.cleaned_count, "PASS" if re.cleaned_count == field.cleaned_count else "FAIL"])
		if re.cleaned_count != field.cleaned_count:
			var odd: PackedStringArray = []
			for i: int in field.hex_clean.size():
				if re.hex_clean[i] != field.hex_clean[i] and re.hex_hub[i] == 0 and re.hex_water[i] == 0:
					odd.append("%d(live=%d reload=%d junk=%.3f st=%d mat=%d worked=%s)" % [i, field.hex_clean[i], re.hex_clean[i], cells.junk[i], cells.state[i], field.materialized[i], str(_touched.has(i))])
			print("[bots] mismatched hexes: %s" % ", ".join(odd.slice(0, 8)))
	var stuck: int = stuck_count()
	print("[bots] stuck=%d %s" % [stuck, "PASS" if stuck == 0 else "FAIL"])


## Saved as directions on the planet (never flat x/z) plus the job state.
func to_dict() -> Dictionary:
	var list: Array = []
	var rates: Dictionary = {}  # type -> {tier: [work rate, efficiency]}: worked out once, not for each of 3,000 robots
	for u: Dictionary in units:
		var by_tier: Dictionary = rates.get_or_add(u["type"], {})
		if not by_tier.has(u["tier"]):
			by_tier[u["tier"]] = [work_rate(u["type"], u["tier"]), Economy.robot_stat(u["type"], "efficiency", u["tier"])]
		var rec: Dictionary = (u["bot"] as SphereBot).to_record() if u["bot"] != null else u["rec"]
		var d: Vector3 = rec["dir"]
		var h: Vector3 = rec.get("heading", Vector3.ZERO)
		# Store each planet's effective rates for the telescope. Live robots
		# recalculate them after loading the planet's own research.
		list.append({"name": u["name"], "type": u["type"], "tier": u["tier"], "hub": u["hub"], "dir": [d.x, d.y, d.z],
			"role": u["role"], "unit_rate": 0.0 if u["role"] in CrewTending.ROLES else by_tier[u["tier"]][0],
			"efficiency": by_tier[u["tier"]][1],
			"heading": [h.x, h.y, h.z], "hopper": u["hopper"], "carry": (u["carry"] as Array).duplicate(), "log": (u["log"] as Dictionary).duplicate()})
		if u.has("ordered") and u["ordered"] == u["job"] and u["mode"] in ["go", "work"]:
			list[-1]["ordered"] = u["ordered"]  # keep the player's target, rebuild the route on Continue
		if u.has("water"):
			list[-1]["water"] = u["water"]
		if u.has("manual_raw"):
			list[-1]["manual_raw"] = (u["manual_raw"] as Dictionary).duplicate()
		if u.has("manual_info"):
			list[-1]["manual_info"] = (u["manual_info"] as Dictionary).duplicate(true)
		if u.has("later_type"):
			list[-1]["later_type"] = u["later_type"]
	var bl: Array = []
	for b: Dictionary in bales:
		if bale_view != null and not bale_view.still_owned(int(b["id"])):
			continue  # Lumi or a machine took it since the last visual sync.
		var bd: Vector3 = b.get("dir", grid.centers[int(b["cell"])])
		var bd_rec: Dictionary = {"cell": b["cell"], "dir": [bd.x, bd.y, bd.z], "value": b["value"], "units": b.get("units", 0.0)}
		if b.has("raw"):  # [v4bots] one of Lumi's bales (SphereBales.adopt): his cube's own value
			bd_rec["raw"] = b["raw"]
			if b.has("info"):
				bd_rec["info"] = JunkCube.saved_info(b["info"])
		elif b.has("info") or b.has("crew_tint"):  # it may have rolled into a different cell
			bd_rec["crew_tint"] = SphereBales.crew_tint(b)
		bl.append(bd_rec)
	var zd: Dictionary = {}  # [v3qa] painted Command zones survive a reload
	for r: Variant in zones:
		zd[str(r)] = (zones[r] as Dictionary).keys()
	# A manual pickup can beat the next zone poll. Only queue cells
	# already finished at save time. Dirty ones rearm on load as usual.
	var finished: Array[int] = []
	for c: int in _pending_area:
		if cells != null and not cells.is_dirty(c):
			finished.append(c)
	var hl: Dictionary = {}  # [v6crew] what each hub's crew did since Lumi last stood there
	for h: Variant in hub_log:
		hl[str(h)] = (hub_log[h] as Dictionary).duplicate(true)
	# [O108] The work account of cells in progress (work_cell): whole pieces run a little ahead of
	# or behind it, and a new scene that starts from the pieces loses or repeats that difference.
	var wl: Dictionary = {}
	for c: Variant in _left:
		wl[str(c)] = (_left[c] as Array).duplicate()
	return {"v": 1, "searched": searched.keys(), "robots": list, "bales": bl, "cashed": cashed, "zones": zd, "finished_area": finished, "zone_n": zone_n.duplicate(), "hub_log": hl, "work_left": wl, "tended": tending.to_dict()}  # [v8bot] zone_n


func from_dict(d: Dictionary) -> void:
	for u: Dictionary in units:
		if u["bot"] != null:
			_demote(u)
	units.clear()
	_near_list.clear()
	_far_groups.clear()  # no record of the old roster is stepped again
	tending.from_dict(d.get("tended"))
	searched.clear()
	for cell: Variant in d.get("searched", []):
		if (cell is int or cell is float) and int(cell) >= 0 and int(cell) < grid.cell_count():
			searched[int(cell)] = true
	bales.clear()
	_claimed.clear()
	_first_jobs.clear()
	_empty_work.clear()
	_waiting.clear()
	_skim_hint.clear()
	_left.clear()
	var wl: Variant = d.get("work_left", {})
	if wl is Dictionary:
		for k: Variant in wl:
			var a: Variant = (wl as Dictionary)[k]
			if str(k).is_valid_int() and int(k) >= 0 and int(k) < grid.cell_count() and a is Array and (a as Array).size() == 2:
				_left[int(k)] = [float(a[0]), float(a[1])]
	# One empty number in an older or damaged save must not cost every robot and bale after it.
	var empty: int = SaveNumbers.fill(d.get("bales"))
	var orders: Dictionary = {}
	for r: Dictionary in d.get("robots", []):
		var target: Variant = r.get("ordered")  # before fill: a null order must never become cell zero
		empty += SaveNumbers.fill(r)
		var dv: Array = r.get("dir", [0, 1, 0])
		var dir := Vector3(float(dv[0]), float(dv[1]), float(dv[2])).normalized()
		if dir == Vector3.ZERO:
			dir = grid.centers[clampi(int(r.get("hub", hub_cell)), 0, grid.cell_count() - 1)]
		# [oldsaves] A type only a later build knows works as a Scoopie here and is itself again there.
		var stype: String = str(r.get("later_type", r["type"]))
		var rtype: String = stype if Economy.robots.has(stype) else "scoopie"  # [v13goals] a retired type (Seedling, Drip) cleans
		var u: Dictionary = spawn(rtype, int(r.get("tier", 0)), grid.cell_at(dir), int(r.get("hub", hub_cell)),
			str(r.get("name", "")), SphereRobotKinds.saved_role(r))
		if not bool(r.get("placed", true)):  # [oldsaves] from a flat district (OrbitMigrate.crew)
			dir = _free_spot(dir)
		var hv: Array = r.get("heading", [0, 0, 0])
		if rtype != stype:
			u["later_type"] = stype
		var rec: Dictionary = u["rec"]
		rec["dir"] = dir
		rec["heading"] = SphereMath.tangent_dir(Vector3(float(hv[0]), float(hv[1]), float(hv[2])), dir)
		if u["bot"] != null:
			(u["bot"] as SphereBot).from_record(rec)
		u["hopper"] = float(r.get("hopper", 0.0))
		if r.has("water"):
			u["water"] = clampf(float(r["water"]), 0.0, _tank(u))
		_show_hopper(u)
		u["carry"] = (r.get("carry", []) as Array).duplicate()
		if r.get("manual_raw") is Dictionary and not (u["carry"] as Array).is_empty():
			u["manual_raw"] = (r["manual_raw"] as Dictionary).duplicate()
		if r.get("manual_info") is Dictionary and not (u["carry"] as Array).is_empty():
			u["manual_info"] = (r["manual_info"] as Dictionary).duplicate(true)
		SphereBales.dress_cargo(u["bot"], (u["carry"] as Array).size(), u.get("manual_info", {}))
		var lg: Dictionary = r.get("log", {})
		for k: String in LOG_KEYS:
			u["log"][k] = float(lg.get(k, 0.0))
		if (target is int or target is float) and target >= 0 and target < grid.cell_count() and target == int(target):
			if stype == rtype and r.get("role") == u["role"]:
				orders[u["slot"]] = int(target)
	if empty > 0:
		push_warning("[save] %d empty numbers in the crew are read as 0" % empty)
	for b: Dictionary in d.get("bales", []):
		_bale_seq += 1
		var dv: Array = b.get("dir", [])
		var c: int = int(b["cell"])
		var bd: Vector3 = Vector3(float(dv[0]), float(dv[1]), float(dv[2])).normalized() if dv.size() == 3 else grid.centers[c]
		# Older net loads could be saved in open water. Only recover a crew
		# bale here. A raw value identifies a cube Lumi placed himself.
		if not b.has("raw") and cells.state[c] == 5:
			bd = _shore_of(c, nearest_hub(bd))
			c = grid.cell_at(bd)
		bales.append({"id": _bale_seq, "cell": c, "dir": bd, "value": float(b["value"]), "units": float(b.get("units", 0.0)), "claimed": ""})
		if b.has("raw"):
			bales[-1]["raw"] = float(b["raw"])
			if b.get("info") is Dictionary:
				bales[-1]["info"] = JunkCube.restored_info(b["info"])
			elif float(b.get("units", 0.0)) > 0.0:
				# Older adopted bales recorded the volume but no grade or material.
				var volume := float(b["units"])
				bales[-1]["info"] = JunkCube.restored_info({"volume": volume, "fill": clampf(volume / 12.0, 0.4, 1.0)})
		else:
			# Distant bales need only a swatch until a physical cube is built.
			bales[-1]["crew_tint"] = SphereBales.crew_tint(b)
	cashed = float(d.get("cashed", 0.0))
	hub_log.clear()  # [v6crew]
	var hld: Dictionary = d.get("hub_log", {})
	for h: Variant in hld:
		var e: Dictionary = _hub_log(int(str(h)))
		for k: Variant in (hld[h] as Dictionary):
			if k == "pending_clean":
				if hld[h][k] is Dictionary:
					e[k] = hld[h][k].duplicate()
			else:
				e[str(k)] = float(hld[h][k])
	zones.clear()  # [v3qa]
	_pending_area.clear()
	_zone_hub.clear()  # [v6crew]
	_patches.clear()
	_paint_added.clear()
	zone_n.clear()  # [v8bot]
	var zn: Dictionary = d.get("zone_n", {})
	for r: Variant in zn:
		if int(zn[r]) > 0 or (int(zn[r]) == 0 and "|" in str(r)):
			zone_n[str(r)] = int(zn[r])
	_assign_dirty = true
	var zd: Dictionary = d.get("zones", {})
	for r: Variant in zd:
		var z: Dictionary = {}
		for c: Variant in zd[r]:
			if cells != null and (int(c) < 0 or int(c) >= cells.state.size()):
				continue
			z[int(c)] = true
			if str(r) == "clean" and cells != null and cells.is_dirty(int(c)):
				_pending_area[int(c)] = true
		zones[str(r)] = z
	var finished: Variant = d.get("finished_area", [])
	if finished is Array:
		for c: Variant in finished:
			if (c is int or c is float) and (zones.get("clean", {}) as Dictionary).has(int(c)):
				_pending_area[int(c)] = true
	# The roster and paint are complete. Recheck work and let order() take the claim only
	# after it finds a fresh route from this worker's saved position.
	for slot: int in orders:
		var worker: Dictionary = units[slot]
		var cell: int = orders[slot]
		var job: String = worker["role"]
		var hub: int = worker["hub"]
		if hub < 0 or hub >= grid.cell_count() or job == "haul" or not (worker["carry"] as Array).is_empty():
			continue
		if not wants(job, cell) or is_claimed(cell):
			continue
		if dispatch_reaches(job, hub, cell, _survey_for(hub) if job == "clean" else {}):
			order(worker, cell)

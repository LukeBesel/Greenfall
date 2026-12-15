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
signal cell_worked(cell: int)
signal bale_cashed(value: float)
signal reporting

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
var units: Array[Dictionary] = []
var bales: Array[Dictionary] = []  # {id, cell, value, claimed}
## Painted Command zones: role -> {cell: true}. Empty = the whole hub region.
var zones: Dictionary = {}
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
## [v8bot] How many robots of a job a painted zone calls: role -> n (absent = all of them). The n
## robots of that job nearest the zone by travel ("called", u["called"]) go there first; the rest
## keep working on their own and leave the zone to them. Saved with the zones.
var zone_n: Dictionary = {}
var _assign_dirty: bool = true
var _assign_t: float = 0.0
const ASSIGN_EVERY_S: float = 0.4
## [v8bot] Robots ranked by travel distance to a zone: only this many past n are routed (the rest by
## straight distance), so a Fabricator fleet stays cheap.
const ASSIGN_ROUTE_EXTRA: int = 4

var _claimed: Dictionary = {}  # cell -> unit name
var _left: Dictionary = {}  # cell -> work target (junk left 0..1) while robots work it
var _skip: Dictionary = {}  # cell -> time it may be claimed again
var _bale_seq: int = 0
var _far_acc: float = 0.0
var _t: float = 0.0
var _report_done: bool = false
var _names: int = 0
var _near_n: int = 0
## Site buildings (SphereObstacles): key -> circles [[dir, radius_m], ...]; cells under them.
var _site_obs: Dictionary = {}
var blocked: Dictionary = {}  # cell -> true
## Near bales as real JunkCubes (only with visuals).
var bale_view: SphereBales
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
	if active == self:
		active = null


func setup(p_grid: SphereGrid, p_cells: SphereCells, p_field: SphereField, p_surface: SphereSurface, p_swarm: SphereSwarm = null, p_streamer: SphereStreamer = null, p_planet: String = "verdance") -> void:
	active = self  # [v3qa]
	planet_id = p_planet
	rings = SphereWork.rings_for(p_grid, p_planet)
	if visuals and bale_view == null:
		bale_view = SphereBales.new()
		bale_view.name = "Bales"
		bale_view.crew = self
		add_child(bale_view)
	grid = p_grid
	cells = p_cells
	field = p_field
	surface = p_surface
	swarm = p_swarm
	streamer = p_streamer


# --- Spawning, queries ----------------------------------------------------------------------

## A new robot of `type_id` on `cell` (its hub = `hub`, default the crew's). Returns its unit.
func spawn(type_id: String, tier: int, cell: int, hub: int = -1, p_name: String = "") -> Dictionary:
	if p_name == "":
		p_name = "%s-%d" % [Fleet.NAMES[_names % Fleet.NAMES.size()], _names]
	_names += 1
	var d: Vector3 = _free_spot(grid.centers[cell])
	var u: Dictionary = {"name": p_name, "type": type_id, "tier": tier, "role": SphereRobotKinds.role_of(type_id),
		"hub": hub if hub >= 0 else hub_cell, "hopper": 0.0, "carry": [], "mode": "idle", "job": -1, "bale": -1,
		"work_t": 0.0, "bot": null, "rec": {"dir": d, "heading": SphereMath.any_perpendicular(d), "goal": Vector3.ZERO,
		"path": [], "speed": SphereRobotKinds.speed(type_id, tier), "cell": cell}, "stall_best": INF, "stall_t": 0.0,
		"idle": "", "rescan": 0.0, "log": {}}
	for k: String in LOG_KEYS:
		u["log"][k] = 0.0
	units.append(u)
	_assign_dirty = true  # [v8bot] a new robot may be one of a zone's nearest
	if _focus_dist(d) < PROMOTE_M and near_count() < max_near:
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
	var over: Array = _bridge_split(cell_path)  # [flow] [before, ends, after] when it crosses the Wend
	if not over.is_empty():
		dirs.append_array(over[0])
		dirs.append_array(over[1])
		dirs.append_array(over[2])
	else:
		for i: int in range(1, cell_path.size()):
			dirs.append(grid.centers[cell_path[i]])
	if dirs.is_empty():
		dirs.append(grid.centers[cell_path[cell_path.size() - 1]])
	if u["bot"] != null:
		var b: SphereBot = u["bot"]
		var on: Dictionary = {}
		for c: int in cell_path:
			if not Bellford.crossing(c):  # [flow] no straight run cuts over the river beside the deck
				on[c] = true
		u["path_cells"] = on
		if not over.is_empty():  # [flow] straight runs up to the bridge, its two ends kept, straight runs after
			var ends: Array[Vector3] = over[1]
			var lead: Array[Vector3] = over[0]
			lead = lead.duplicate()
			lead.append(ends[0])
			var way: Array[Vector3] = pull_path(b.dir, lead, on, str(u["role"]))
			way.append(ends[1])
			var rest: Array[Vector3] = over[2]
			if not rest.is_empty():
				way.append_array(pull_path(ends[1], rest, on, str(u["role"])))
			b.go_via(way)
		else:
			b.go_via(pull_path(b.dir, dirs, on, str(u["role"])))
	else:
		var r: Dictionary = u["rec"]
		r["goal"] = dirs.pop_front()
		r["path"] = dirs
	u["stall_best"] = INF
	u["stall_t"] = 0.0


## [flow] A hex path over the fixed Wend Bridge: [waypoints before it, [near end, far end],
## waypoints after it] (unit directions), so a robot drives onto the deck at one end and off at the
## other instead of through the river hexes' centres beside it. [] when the path does not cross.
func _bridge_split(cell_path: PackedInt32Array) -> Array:
	if Bellford.inst == null or not Bellford.bridge_fixed():
		return []
	var i0: int = -1
	var i1: int = -1
	for i: int in cell_path.size():
		if Bellford.crossing(cell_path[i]):
			if i0 < 0:
				i0 = i
			i1 = i
	if i0 < 0:
		return []
	var ends: Array[Vector3] = Bellford.bridge_ends()
	var from_east: bool = Bellford.on_east(grid.centers[cell_path[maxi(i0 - 1, 0)]] * surface.radius)
	var near: Vector3 = (ends[1] if from_east else ends[0]).normalized()
	var far: Vector3 = (ends[0] if from_east else ends[1]).normalized()
	var before: Array[Vector3] = []
	for i: int in range(1, i0):
		before.append(grid.centers[cell_path[i]])
	var after: Array[Vector3] = []
	for i: int in range(i1 + 1, cell_path.size()):
		after.append(grid.centers[cell_path[i]])
	var ends2: Array[Vector3] = [near, far]
	return [before, ends2, after]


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
	var obs: Array = swarm.obstacles_near(a.slerp(b, 0.5).normalized(), len_m * 0.5 + 6.0) if swarm != null else []
	var n: int = maxi(2, ceili(len_m / PULL_STEP_M))
	var hint: int = grid.cell_at(a)
	for k: int in range(1, n):
		var p: Vector3 = a.slerp(b, float(k) / float(n)).normalized()
		hint = grid.cell_at_from(p, hint)
		if not on.has(hint):
			if blocked.has(hint) or (role != "skim" and cells.state[hint] == 5):
				return false
	for o: Array in obs:  # exact distance from each prop's centre to the run (small kit included)
		if arc_dist_m(a, b, o[0]) < float(o[1]) + PULL_CLEAR_M:
			return false
	return true


## Distance in metres from point `p` to the great-circle arc a-b (all unit directions).
func arc_dist_m(a: Vector3, b: Vector3, p: Vector3) -> float:
	# Chords are the arcs to well under a centimetre over a few hundred metres on a 1.8 km planet.
	var ab: Vector3 = (b - a) * surface.radius
	var ap: Vector3 = (p - a) * surface.radius
	var l2: float = ab.length_squared()
	var t: float = clampf(ap.dot(ab) / l2, 0.0, 1.0) if l2 > 1e-6 else 0.0
	return (ap - ab * t).length()


# --- [orbC] Stations, outposts and water on the globe (ORBIT_PARITY) -------------------------

const WATER_PER_CELL: float = 4.0
## Set by the slice: puts a JunkCube into the world (haulers unloading on the conveyor).
var add_cube_fn: Callable
## The world (outposts, stations, depot).
var world: Node


func _tank(u: Dictionary) -> float:
	var t: float = Economy.robot_stat(str(u["type"]), "tank", int(u["tier"]))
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


func _haul_target(u: Dictionary) -> Vector3:
	u["drop"] = ""
	var d: Vector3 = drop_dir(int(u["hub"]))  # [v6crew] its own hub's drop point
	var here: Vector3 = surface.ground(unit_dir(u))
	if world != null and world.get("outposts") is Outposts:
		var dp: Depot = Outposts.nearest_depot(world, here)
		# [v6crew] only a scale in reach: the start Depot is no use to a crew at another hub
		if dp != null and surface.up_at(dp.global_position).angle_to(unit_dir(u)) * surface.radius < HAUL_REACH_M:
			d = surface.up_at(dp.global_position)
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
	for ring_m: float in [DROP_RING_M, DROP_RING_M + 1.8]:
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
		else:
			b.goal = d
	else:
		var r: Dictionary = u["rec"]
		if r.get("goal", Vector3.ZERO) != Vector3.ZERO:
			(r["path"] as Array).append(d)
		else:
			r["goal"] = d


func _stop(u: Dictionary) -> void:
	if u["bot"] != null:
		var b: SphereBot = u["bot"]
		b.goal = Vector3.ZERO
		b.path.clear()
	else:
		(u["rec"] as Dictionary)["goal"] = Vector3.ZERO
		(u["rec"] as Dictionary)["path"] = []


## Direct order (Command view): drop the current job and work `cell` next.
func order(u: Dictionary, cell: int) -> void:
	_drop_job(u)
	_claimed[cell] = u["name"]
	u["job"] = cell
	_route_to(u, cell, "go")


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
func greet(u: Dictionary) -> void:
	_drop_job(u)
	u["mode"] = "hello"
	u["work_t"] = 0.0
	u["idle"] = ""
	if u["bot"] != null:
		var b: SphereBot = u["bot"]
		var out: Vector3 = SphereMath.tangent_dir(b.dir - grid.centers[int(u["hub"])], b.dir, b.heading)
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
			if hubs.size() <= 1 or grid.distance_m(int(c), hub) < lim:
				z[int(c)] = true
		_zone_hub[key] = z
	return _zone_hub[key]


## Planting and watering keep to a painted zone (seeds and water cost something). Cleaning and
## skimming treat it as "here first": once the zone is clean they go on around the hub, so a robot
## never stands idle while there is work in reach.
static func zone_strict(role: String) -> bool:
	return role == "plant" or role == "water"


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


## Bales lying in a hub's region with nobody coming for them.
func bales_waiting(hub: int) -> int:
	var n: int = 0
	var lim: float = region_m() + 60.0
	for b: Dictionary in bales:
		if hubs.size() <= 1 or grid.distance_m(int(b["cell"]), hub) < lim:
			n += 1
	return n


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
	rec["cell"] = grid.cell_at(at)
	rec["goal"] = Vector3.ZERO
	rec["path"] = []
	if _focus_dist(at) < PROMOTE_M and near_count() < max_near:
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
	if not use_zone and not zone.is_empty():
		var oc: int = _claim_in(from, hub, lim, role, who, {}, zone)
		return oc if oc >= 0 else _claim_in(from, hub, lim, role, who, {})
	if not zone.is_empty() and not zone_strict(role):  # [v6crew] "here first": zone, then the region
		var zc: int = _claim_in(from, hub, lim, role, who, zone)
		if zc >= 0:
			return zc
		zone = {}
	return _claim_in(from, hub, lim, role, who, zone)


func _claim_in(from: int, hub: int, lim: float, role: String, who: String, zone: Dictionary, avoid: Dictionary = {}) -> int:
	# [flow] Bridge fixed, the east bank still short of its share: half the cleaners cross the Wend.
	if role != "skim" and role != "plant" and role != "water" and Bellford.crew_east() and (who.hash() & 1) == 0:
		var e: int = _claim_scan(from, hub, lim, role, who, zone, avoid, true)
		if e >= 0:
			return e
	return _claim_scan(from, hub, lim, role, who, zone, avoid, false)


func _claim_scan(from: int, hub: int, lim: float, role: String, who: String, zone: Dictionary, avoid: Dictionary, east_only: bool) -> int:
	if zone.is_empty() and grid.distance_m(from, hub) >= lim:
		from = hub  # outside its region (just built, or ordered away): search from the hub
	var seen: Dictionary = {from: true}
	var front := PackedInt32Array([from])
	var steps: int = 0
	while not front.is_empty() and steps < 4000:
		var nxt := PackedInt32Array()
		for c: int in front:
			steps += 1
			if (zone.is_empty() or zone.has(c)) and not avoid.has(c) and not _claimed.has(c) and float(_skip.get(c, -1.0)) < _t and wants(role, c) \
					and (role == "skim" or not Bellford.cut_off(c)) and (not east_only or Bellford.cell_on(c, "east")):  # [flow] the east bank waits for the bridge
				_claimed[c] = who
				return c
			for k: int in grid.nbr_count[c]:
				var j: int = grid.nbr[c * SphereGrid.MAX_N + k]
				if seen.has(j):
					continue
				seen[j] = true
				if grid.distance_m(j, hub) < lim or zone.has(j):
					nxt.append(j)
		front = nxt
	return -1


## Is `c` work for `role`? (lake junk for skimmers is a SphereField feature still to come)
func wants(role: String, c: int) -> bool:
	match role:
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
	if from == to:
		return PackedInt32Array([to])
	var pass_fn: Callable = func(c: int) -> bool: return (cells.state[c] != 5 or Bellford.crossing(c)) and not blocked.has(c)  # [flow] the fixed bridge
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
	if float(_loose_to.get(key, -1.0)) < _t and (role == "skim" or _strict_way(from, to)):
		var rt: int = Hitch.t()
		var strict: PackedInt32Array = SpherePath.astar_grid(grid, from, to, pass_fn, 6000)
		Hitch.mark("crew route", rt)
		if not strict.is_empty():
			return strict
		_loose_to[key] = _t + LOOSE_S
	var loose_fn: Callable = func(c: int) -> bool: return cells.state[c] != 5 or Bellford.crossing(c)
	if role == "skim":
		loose_fn = func(_c: int) -> bool: return true
	var lt: int = Hitch.t()
	var loose: PackedInt32Array = SpherePath.astar_grid(grid, from, to, loose_fn, 6000)
	Hitch.mark("crew route (loose)", lt)
	return loose


## [g11] The pockets the blocked cells cut the land into (see route): a number per open land hex,
## flooded on demand and kept until the buildings change. Two hexes in different pockets have no
## strict route, and finding that out by searching cost 6000 hexes each time: single frames of
## 30-130 ms, 19 in 150 s on a 104-minute save with five Haul Bugs.
var _pocket: Dictionary = {}  # cell -> pocket number
var _pocket_n: int = 0
var _pocket_blocked: int = -1
var _pocket_bridge: bool = false


func _pocket_of(c: int) -> int:
	if _pocket_blocked != blocked.size() or _pocket_bridge != Bellford.bridge_fixed():
		_pocket.clear()
		_pocket_blocked = blocked.size()
		_pocket_bridge = Bellford.bridge_fixed()  # [flow] the fixed bridge joins the two banks' pockets
	if (cells.state[c] == 5 and not Bellford.crossing(c)) or blocked.has(c):
		return -1
	if _pocket.has(c):
		return int(_pocket[c])
	_pocket_n += 1
	_pocket[c] = _pocket_n
	var o: Vector3 = grid.centers[nearest_hub(grid.centers[c])]
	var lim: float = (maxf(region_m(), 600.0) + 600.0) / surface.radius
	var q: PackedInt32Array = PackedInt32Array([c])
	var i: int = 0
	while i < q.size():
		var cur: int = q[i]
		i += 1
		for k: int in grid.nbr_count[cur]:
			var nb: int = grid.nbr[cur * SphereGrid.MAX_N + k]
			if _pocket.has(nb) or (cells.state[nb] == 5 and not Bellford.crossing(nb)) or blocked.has(nb) or o.angle_to(grid.centers[nb]) > lim:
				continue
			_pocket[nb] = _pocket_n
			q.append(nb)
	return _pocket_n


## The pockets a route can leave from or end in at `c`: its own, or for a blocked or lake hex
## (a route may start and end on one) those of the open hexes round it.
func _pockets_at(c: int) -> Array[int]:
	var out: Array[int] = []
	var own: int = _pocket_of(c)
	if own >= 0:
		out.append(own)
		return out
	for k: int in grid.nbr_count[c]:
		var id: int = _pocket_of(grid.nbr[c * SphereGrid.MAX_N + k])
		if id >= 0 and not out.has(id):
			out.append(id)
	return out


## False when no strict route can join the two hexes (they lie in different pockets).
func _strict_way(from: int, to: int) -> bool:
	for k: int in grid.nbr_count[from]:
		if grid.nbr[from * SphereGrid.MAX_N + k] == to:
			return true
	var a: Array[int] = _pockets_at(from)
	for id: int in _pockets_at(to):
		if a.has(id):
			return true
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
func work_cell(c: int, left: float) -> void:
	_touched[c] = true
	var was_dirty: bool = cells.is_dirty(c) or water_dirty(c)
	var gone: PackedInt32Array = SphereWork.write_cell(cells, field, c, left)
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


func release(c: int) -> void:
	_claimed.erase(c)


# --- Command zones ----------------------------------------------------------------------------

# --- Buildings ------------------------------------------------------------------------------

## The solid shapes of a site (or any building group) under `key`: routes and claims avoid the
## cells under them, near robots steer round them. Pass [] to clear.
func set_obstacles(key: Variant, circles: Array) -> void:
	if circles.is_empty():
		_site_obs.erase(key)
	else:
		_site_obs[key] = circles
	blocked.clear()
	for k: Variant in _site_obs:
		for c: int in SphereObstacles.blocked_cells(grid, _site_obs[k], -2.0):  # inflated: routes keep 2 m off walls
			blocked[c] = true
	_pocket.clear()  # [g11] the buildings changed
	_obs_t = INF  # refresh the swarm's list on the next tick
	_evict = true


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


func set_zone_cell(role: String, cell: int, on: bool) -> void:
	_zone_hub.clear()  # [v6crew]
	_assign_dirty = true  # [v8bot]
	if not zones.has(role):
		zones[role] = {}
	if on:
		(zones[role] as Dictionary)[cell] = true
	else:
		(zones[role] as Dictionary).erase(cell)


func clear_zone(role: String) -> void:
	_zone_hub.clear()  # [v6crew]
	_assign_dirty = true  # [v8bot]
	zones.erase(role)


## [v8bot] How many robots of `role` a painted zone calls (0 = all of them).
func zone_count(role: String) -> int:
	return int(zone_n.get(role, 0))


## [v8bot] Sets how many robots of `role` a zone calls; n <= 0 = all.
func set_zone_count(role: String, n: int) -> void:
	if n <= 0:
		zone_n.erase(role)
	else:
		zone_n[role] = n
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
		if int(u["hub"]) != hub or str(u["role"]) != role:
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
		return bd + 100000.0  # no way there: last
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
		var r: String = str(u["role"])
		if not zones.has(r) or (zones[r] as Dictionary).is_empty():
			continue
		var k: String = "%s|%d" % [r, int(u["hub"])]
		if not groups.has(k):
			groups[k] = []
		(groups[k] as Array).append(u)
	for k: String in groups:
		var r2: String = k.get_slice("|", 0)
		var z: Dictionary = zone_for(r2, int(k.get_slice("|", 1)))
		if z.is_empty():
			continue
		var cand: Array = groups[k]
		var n: int = zone_count(r2)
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
			if not bool(was.get(u3["name"], false)):
				_answer_call(u3, z)


## [v8bot] A robot just called to zone `z`: a job outside it is dropped (its hopper is kept), so it
## heads for the zone on its next think.
func _answer_call(u: Dictionary, z: Dictionary) -> void:
	if not str(u["mode"]) in ["go", "work", "idle"]:
		return  # hello, carrying, refilling: it comes when that is done
	if int(u["job"]) >= 0 and z.has(int(u["job"])):
		return
	if int(u["job"]) >= 0:
		_drop_job(u)
	u["pid"] = -1
	u["rescan"] = 0.0


# --- Loop -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var ht: int = Hitch.t()
	tick(delta)
	_maybe_report()
	Hitch.mark("crew", ht)


## One crew step: near robots think every frame (their SphereBots move themselves), far robots
## are stepped every far_every seconds; demotion and promotion with hysteresis.
func tick(delta: float) -> void:
	_t += delta
	_talk_t -= delta
	if _talk_t <= 0.0:  # [v6crew]
		_talk_t = 1.0
		short_haul.clear()
		for u: Dictionary in units:
			if not short_haul.has(int(u["hub"])):
				short_haul[int(u["hub"])] = CrewTalk.needs_hauler(self, int(u["hub"]))
	if _assign_dirty and _t >= _assign_t:  # [v8bot]
		_assign_t = _t + ASSIGN_EVERY_S
		_assign_zones()
	_refresh_swarm_obstacles(delta)
	_far_acc += delta
	var far_step: bool = _far_acc >= far_every
	var far_dt: float = _far_acc
	if far_step:
		_far_acc = 0.0
	for u: Dictionary in units:
		var near: bool = u["bot"] != null
		if near:
			var d: float = _focus_dist(unit_dir(u))
			if d > DEMOTE_M:
				_demote(u)
				near = false
			else:
				_think(u, delta)
				_update_centre(u)
				continue
		if not far_step:
			continue
		SphereCrewSim.advance(u["rec"], far_dt, surface.radius)
		_think(u, far_dt)
		if _focus_dist(unit_dir(u)) < PROMOTE_M and near_count() < max_near:
			_promote(u)
	_enforce_budget()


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


func _focus_dist(d: Vector3) -> float:
	if focus == null or not is_instance_valid(focus):
		return INF
	return surface.up_at(focus.global_position).angle_to(d) * surface.radius


func _promote(u: Dictionary) -> void:
	var rec: Dictionary = u["rec"]
	var b := SphereBot.new()
	b.name = "Bot_%s" % u["name"]
	add_child(b)
	b.setup(surface, rec["dir"], rec.get("heading", Vector3.ZERO))
	b.from_record(rec)
	if visuals:
		b.add_visual(str(u["type"]), str(Economy.robot_tiers[clampi(int(u["tier"]), 0, Economy.robot_tiers.size() - 1)].get("look", "salvage")) if not Economy.robot_tiers.is_empty() else "salvage")
	SphereRobotKinds.apply(b, str(u["type"]), int(u["tier"]))
	dress(b, str(u["type"]), int(u["tier"]))
	b.swarm = swarm
	if swarm:
		swarm.add(b)
	if visuals:  # [v6crew] the state light
		var bd := BotBadge.new()
		bd.name = "Badge"
		b.add_child(bd)
		bd.setup(str(u["role"]), BotBadge.top_of(b.visual) + 0.22, int(u["tier"]))
		var lf := BotLife.new()  # how it carries itself: looks at Lumi, nods, rests (visual only)
		lf.name = "Life"
		b.add_child(lf)
		lf.setup(self, u)
	u["bot"] = b
	u.erase("spd0")
	_near_n += 1
	SphereBales.dress_cargo(b, (u["carry"] as Array).size())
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
	var b: SphereBot = u["bot"]
	var keep_cell: int = int((u["rec"] as Dictionary).get("cell", 0))
	u["rec"] = SphereCrewSim.demote(b)
	(u["rec"] as Dictionary)["cell"] = keep_cell
	u["bot"] = null
	_near_n -= 1
	if streamer:
		streamer.remove_centre("bot:" + str(u["name"]))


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
	if b:
		b.working = u["mode"] == "work"
		if u.has("spd0") and u["mode"] != "work":  # [g11] off the lane: its own speed again
			b.speed = float(u["spd0"])
			u.erase("spd0")
		var bd: BotBadge = b.get_node_or_null("Badge") as BotBadge
		if bd != null:  # [v6crew]
			bd.set_state(CrewTalk.state(self, u))
			if str(u["role"]) == "water":
				var rv: RobotVisual = b.visual as RobotVisual
				bd.set_spray(u["mode"] == "work", rv.nozzle_point if rv != null else Vector3(0, 0.7, -0.55))
				if rv != null:
					rv.set_fill(clampf(float(u.get("water", _tank(u))) / maxf(_tank(u), 0.1), 0.0, 1.0))
		# Piece work: the stand points are outside the walls, so only the last couple of metres skip
		# building avoidance (it would keep a robot off a piece lying against a wall).
		b.avoid_static = not b.working or b.distance_to_goal() > 2.5
	match str(u["mode"]):
		"go", "to_bale", "to_depot", "to_baler", "to_refill":
			if _has_goal(u):
				# A cell is 17 m across: close to its centre counts (another robot may be parked
				# right on it, and separation would keep this one circling).
				if b != null and not b.path.is_empty():
					var wd: float = b.dir.angle_to(b.goal) * surface.radius
					# Orbit breaker: a waypoint that gets no closer for 3 s (steering round a wall
					# or a parked robot) is passed; the next one leads on.
					if wd < float(u.get("wp_best", INF)) - 0.3:
						u["wp_best"] = wd
						u["wp_t"] = 0.0
					else:
						u["wp_t"] = float(u.get("wp_t", 0.0)) + dt
					if wd < _pass_m(b.goal) or float(u["wp_t"]) > 3.0:
						b.goal = b.path.pop_front()  # waypoints are cell centres: pass near, a bot may sit on one
						u["wp_best"] = INF
						u["wp_t"] = 0.0
				if b != null and b.path.is_empty() and b.distance_to_goal() < ARRIVE_M:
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
			if float(u["work_t"]) * maxf(Economy.robot_stat(str(u["type"]), "refill_rate", int(u["tier"])), 1.0) >= tank:
				u["water"] = tank
				u["log"]["refills"] = float(u["log"].get("refills", 0.0)) + 1.0
				u["mode"] = "idle"
				u["rescan"] = 0.0
		_:
			u["rescan"] = float(u["rescan"]) - dt
			if float(u["rescan"]) > 0.0:
				u["log"]["idle_s"] = float(u["log"]["idle_s"]) + dt
				return
			if not _find_job(u):
				u["log"]["idle_s"] = float(u["log"]["idle_s"]) + dt
				u["rescan"] = 0.6 + randf() * 0.4


func _find_job(u: Dictionary) -> bool:
	var role: String = u["role"]
	var here: int = unit_cell(u)
	if role == "haul":
		return _find_haul(u, here)
	if role == "clean" and float(u["hopper"]) >= _capacity(u):
		_drop_bale(u)
	if role == "water" and float(u.get("water", _tank(u))) < WATER_PER_CELL:
		return _go_refill(u, here)
	if role == "plant" and spend_seeds and not GameState.can_afford("seeds", BigNum.from_float(1.0)):
		u["idle"] = "out of seeds"
		return false
	var c: int = claim_dirty(here, int(u["hub"]), rings, role, str(u["name"]), is_called(u))  # [v8bot] only called robots take the zone first
	if c < 0:
		if role == "clean" and float(u["hopper"]) > 0.0:
			_drop_bale(u)  # nothing left: bale what it has so the haulers can take it
		u["idle"] = {"clean": "zone clean", "plant": "nothing to plant", "water": "nothing to water", "skim": "no lake junk"}.get(role, "idle")
		if zone_strict(role) and is_called(u) and not zone_for(role, int(u["hub"])).is_empty():
			u["idle"] = "zone done"  # [v6crew] its painted zone is finished (work may wait outside it)
		return false
	u["job"] = c
	u["idle"] = ""
	return _route_to(u, c, "go")


func _route_to(u: Dictionary, c: int, mode: String) -> bool:
	var here: int = unit_cell(u)
	var p: PackedInt32Array = route(here, c, str(u["role"]))
	if p.is_empty():
		if DevHooks.has("crew-debug"):  # [v5play]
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
				(u["carry"] as Array).append(float(bales[bi]["value"]))
				if bale_view:
					bale_view.take(int(bales[bi]["id"]))
				bales.remove_at(bi)
			u["bale"] = -1
			SphereBales.dress_cargo(u["bot"], (u["carry"] as Array).size())
			u["mode"] = "idle"
			u["rescan"] = 0.0
		"to_depot":
			u["log"]["hauled"] = float(u["log"]["hauled"]) + (u["carry"] as Array).size()
			var spots: Array[Vector3] = []
			if str(u.get("drop", "")) == "conveyor" and add_cube_fn.is_valid():
				spots = conveyor_drop_spots(u["bot"], (u["carry"] as Array).size())
			# Real bales onto the conveyor's hopper; the belt carries them to the Depot.
			# [v14qa] ON the hopper's pad (the belt takes only what lies there): they were dropped
			# where the Haul Bug stopped, a step short of it, beside the Depot, where nothing picks
			# a loose bale up (38 on the home pad by 91 bot minutes, travel helper's soak).
			# Side by side, as many as the pad has room for; the rest of the load is sold as at
			# the Depot (see conveyor_drop_spots).
			for k: int in spots.size():
				var x: float = (u["carry"] as Array)[k]
				var cube := JunkCube.create(BigNum.from_float(x), SphereBales.bale_info(10.0))
				add_cube_fn.call(cube)
				cube.global_position = spots[k]
			var rest: float = 0.0
			for k: int in range(spots.size(), (u["carry"] as Array).size()):
				rest += float((u["carry"] as Array)[k])
			cash(rest, int(u["hub"]))
			(u["carry"] as Array).clear()
			u["drop"] = ""
			SphereBales.dress_cargo(u["bot"], 0)
			u["mode"] = "idle"
			u["rescan"] = 0.0
		"to_baler":
			var bl: Node = _baler()
			if bl != null and float(u["hopper"]) > 0.0 and bl.call("can_accept", float(u["hopper"])):
				var from: Vector3 = (u["bot"] as SphereBot).global_position if u["bot"] != null else surface.ground(unit_dir(u))
				bl.call("accept", _hopper_contents(float(u["hopper"])), from + surface.up_at(from) * 0.8)
				u["log"]["dumps"] = float(u["log"].get("dumps", 0.0)) + 1.0
				GameState.inc_stat("robot_dumps")
				u["hopper"] = 0.0
			elif float(u["hopper"]) > 0.0:
				_drop_bale(u)  # the baler filled up meanwhile
			u["mode"] = "idle"
			u["rescan"] = 0.0
		"to_refill":
			u["mode"] = "refill"
			u["work_t"] = 0.0


func _work(u: Dictionary, dt: float) -> void:
	var c: int = int(u["job"])
	var role: String = u["role"]
	if c < 0:
		u["mode"] = "idle"
		return
	if role == "plant" or role == "water":
		var rate: float = maxf(Economy.robot_stat(str(u["type"]), "work_rate", int(u["tier"])), 0.1)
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
	var take: float = minf(have, CrewRate.unit_rate(str(u["type"]), int(u["tier"])) * dt)
	work_cell(c, (have - take) / upc)
	u["hopper"] = float(u["hopper"]) + take
	u["log"]["junk"] = float(u["log"]["junk"]) + take
	if float(u["hopper"]) >= _capacity(u) and _hopper_full(u):
		return
	if not (cells.is_dirty(c) or water_dirty(c)):
		_cell_done(u)
		_finish_job(u)


## A near robot on a hex with real pieces: it drives to the nearest piece, scoops it (the arm
## animates while `working`) and takes it whole, at the same CrewRate.unit_rate as everywhere else
## (work time accrues while it drives, as in the flat game's rate: travel + pick).
const REACH_M: float = 1.1
const PIECE_GIVEUP_S: float = 6.0


func _work_pieces(u: Dictionary, c: int, dt: float) -> void:
	_left.erase(c)  # the pieces are the account here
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
	u["acc"] = minf(float(u.get("acc", 0.0)) + CrewRate.unit_rate(str(u["type"]), int(u["tier"])) * dt, units * 2.0)
	u["piece_t"] = float(u.get("piece_t", 0.0)) + dt
	var at: Vector3 = u.get("reach_at", field.piece_pos[pid])
	var near: bool = b.global_position.distance_to(at) <= REACH_M + 0.4
	# [g11] One steady crawl along the lane: as fast as gets it to the next piece when the scoop is
	# ready for it (it used to dash to each piece at full speed and stand there waiting).
	if not u.has("spd0"):
		u["spd0"] = b.speed
	var ready_s: float = maxf(units - float(u["acc"]), 0.0) / maxf(CrewRate.unit_rate(str(u["type"]), int(u["tier"])), 0.001)
	# On the lane the pace is the scoop's (an upgraded scoop takes pieces faster), not the calm top
	# speed of the drive between hexes: capped there too, a Mk IV crew cleaned 18 hexes for 23.
	b.speed = clampf(b.global_position.distance_to(at) / maxf(ready_s, 0.2), SWEEP_MIN_SPEED, maxf(float(u["spd0"]), SphereRobotKinds.stat_speed(str(u["type"]), int(u["tier"]))))
	if not near and float(u["piece_t"]) < PIECE_GIVEUP_S:
		if not b.has_goal():
			b.go_to_point(at)
		return
	if float(u["acc"]) < units:
		return
	u["acc"] = float(u["acc"]) - units
	_touched[c] = true
	var was_dirty: bool = cells.is_dirty(c) or water_dirty(c)
	if field.remove_piece(pid) and (field.hex_hub[c] == 1 or field.hex_water[c] == 1):
		field.cleaned_count -= 1  # HexField counts every hex; the globe's load rule skips hub ground and lakes
	if junk_view != null:
		junk_view.call("hide_piece", pid)
		if junk_view.has_method("refresh_hex"):
			junk_view.call("refresh_hex", c)
	var left: float = 1.0 - field.removed_fraction(c) if field.hex_clean[c] == 0 else 0.0
	SphereWork.write_cell(cells, field, c, left)
	cell_worked.emit(c)
	u["pid"] = -1
	u["hopper"] = float(u["hopper"]) + units
	u["log"]["junk"] = float(u["log"]["junk"]) + units
	if float(u["hopper"]) >= _capacity(u) and _hopper_full(u):
		return
	if not (cells.is_dirty(c) or water_dirty(c)):
		if was_dirty:
			cell_cleaned.emit(c)
		_cell_done(u)
		b.stop_m = 0.5
		_finish_job(u)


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
	if swarm == null or not _inside_building(d, HAUL_CLEAR_M):
		return true
	for k: int in 8:
		var side: Vector3 = SphereMath.any_perpendicular(d).rotated(d, float(k) / 8.0 * TAU)
		if not _inside_building(SphereMath.advance(d, side, HAUL_STAND_M / surface.radius)[0], HAUL_CLEAR_M):
			return true
	return false


func _inside_building(d: Vector3, margin: float = 0.35) -> bool:
	for ob: Array in swarm.obstacles_near(d, margin + 0.05):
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
	for pid: int in field.pieces_in(c):
		if field.piece_alive[pid] == 0:
			continue
		var k: float = sweep_key(_hex_xy(c, field.piece_pos[pid]), sw)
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


func _finish_job(u: Dictionary) -> void:
	release(int(u["job"]))
	u["job"] = -1
	u["mode"] = "idle"
	u["rescan"] = 0.0


func _drop_job(u: Dictionary) -> void:
	if int(u["job"]) >= 0:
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
	_drop_job(u)
	u["stall_t"] = 0.0


# --- Bales and hauling ---------------------------------------------------------------------

func _capacity(u: Dictionary) -> float:
	var c: float = Economy.robot_stat(str(u["type"]), "capacity", int(u["tier"]))
	return c if c > 0.0 else 12.0


func _drop_bale(u: Dictionary) -> void:
	var units_in: float = float(u["hopper"])
	if units_in <= 0.0:
		return
	u["hopper"] = 0.0
	_bale_seq += 1
	var value: float = CrewRate.units_value([{"type": u["type"], "tier": u["tier"]}], units_in)
	# Dropped beside the robot (a little to its side, so a crew's bales don't stack in one spot).
	var d: Vector3 = unit_dir(u)
	var side: Vector3 = SphereMath.any_perpendicular(d).rotated(d, randf() * TAU)
	var at: Vector3 = SphereMath.advance(d, side, 0.9 / surface.radius)[0]
	if swarm != null and _inside_building(at, HAUL_CLEAR_M):  # [v6crew] clear of a hauler's dodge zone
		at = surface.up_at(_approach(surface.ground(at), surface.ground(d), HAUL_CLEAR_M))
	if cells.state[grid.cell_at(at)] == 5:  # a Skimmer's bale goes on the nearest shore
		at = _shore_of(grid.cell_at(at))
	bales.append({"id": _bale_seq, "cell": grid.cell_at(at), "dir": at, "value": value, "units": units_in, "claimed": "",
		"info": SphereBales.bale_info(units_in)})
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


func haul_land(hub: int) -> Dictionary:
	if _land.has(hub):
		return _land[hub]
	var start: int = land_cell(depot_of(hub))
	var seen: Dictionary = {start: true}
	var q: PackedInt32Array = PackedInt32Array([start])
	var lim: float = (maxf(region_m(), 600.0) + 300.0) / surface.radius
	var o: Vector3 = grid.centers[hub]
	var i: int = 0
	while i < q.size():
		var c: int = q[i]
		i += 1
		for k: int in grid.nbr_count[c]:
			var nb: int = grid.nbr[c * SphereGrid.MAX_N + k]
			if seen.has(nb) or cells.state[nb] == 5 or o.angle_to(grid.centers[nb]) > lim:
				continue
			seen[nb] = true
			q.append(nb)
	_land[hub] = seen
	return seen


## Where a Skimmer's bale goes: the nearest shore a Haul Bug can drive to (not an island).
func _shore_of(c: int) -> Vector3:
	for k: int in grid.cells_around(c, SHORE_RINGS):
		if not blocked.has(k) and not _no_land_way(k):
			return grid.centers[k]
	return grid.centers[c]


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
	var me: Vector3 = grid.centers[here]
	var bd: Vector3 = bale.get("dir", grid.centers[bc])
	var s: float = me.angle_to(bd) * surface.radius
	if aboard > 0:
		var home: Vector3 = drop_dir(int(u["hub"]))
		s = s + bd.angle_to(home) * surface.radius - me.angle_to(home) * surface.radius
	for t: Vector3 in taken:
		if t.angle_to(bd) * surface.radius < SPREAD_M:
			s += SPREAD_COST_M
			break
	return s


func _find_haul(u: Dictionary, here: int) -> bool:
	var carry: Array = u["carry"]
	var cap: int = maxi(1, int(Economy.robot_stat(str(u["type"]), "carry", int(u["tier"])) * SphereRobotKinds.load_mult(str(u["type"]), int(u["tier"]))))  # [g11] speed past the calm top is load
	var best: int = -1
	var best_d: float = INF
	if carry.size() < cap:
		var reach: float = region_m() + 60.0
		var taken: Array[Vector3] = []  # [v6crew] bales other Haul Bugs are going for
		for o: Dictionary in bales:
			if str(o["claimed"]) != "" and str(o["claimed"]) != str(u["name"]):
				taken.append(o.get("dir", grid.centers[int(o["cell"])]))
		for i: int in bales.size():
			if str(bales[i]["claimed"]) != "":
				continue
			if hubs.size() > 1 and grid.distance_m(int(bales[i]["cell"]), int(u["hub"])) > reach:
				continue  # [v6crew] another hub's bale: its own haulers take it
			if float(_skip.get(int(bales[i]["cell"]), -1.0)) >= _t:
				continue  # [v5play] no way there just now: the next bale, not the same one for ever
			if not haul_land(int(u["hub"])).has(land_cell(int(bales[i]["cell"]))):
				continue  # [g11] on land its scale is not joined to: no search (see haul_land)
			var d: float = _haul_score(u, here, bales[i], carry.size(), taken)
			if d < best_d:
				best_d = d
				best = i
	if best >= 0:
		bales[best]["claimed"] = u["name"]
		u["bale"] = int(bales[best]["id"])
		if _route_to(u, int(bales[best]["cell"]), "to_bale"):
			_append_goal(u, bales[best].get("dir", Vector3.ZERO))  # right up to the bale
			return true
		bales[best]["claimed"] = ""
		u["bale"] = -1
		return false
	if not carry.is_empty():
		var drop: Vector3 = _haul_target(u)
		if _route_to(u, grid.cell_at(drop), "to_depot"):
			_append_goal(u, drop)
			return true
		return false
	u["idle"] = "no bales"
	return false


## Where a hub's haulers cash bales: the start hub's depot, or a hub's own cell (each hub site
## gets its depot anchor in phase D: set depots[hub]).
func depot_of(hub: int) -> int:
	if depots.has(hub):
		return int(depots[hub])
	if hub == hub_cell and depot_cell >= 0:
		return depot_cell
	return hub


func cash(value: float, hub: int = -1) -> void:
	if value <= 0.0:
		return
	value *= Hub.trade_mult()  # [v6pace] restored far hubs
	cashed += value
	var hl: Dictionary = _hub_log(hub if hub >= 0 else hub_cell)  # [v6crew]
	hl["cubes"] = float(hl["cubes"]) + value
	GameState.add_currency("cubes", BigNum.from_float(value))
	bale_cashed.emit(value)


# --- Status, report, save ------------------------------------------------------------------

func status_text(u: Dictionary) -> String:
	match str(u["mode"]):
		"go":
			return "heading to hex %d" % int(u["job"])
		"work":
			return {"plant": "planting", "water": "watering", "skim": "skimming"}.get(str(u["role"]), "cleaning") + " hex %d" % int(u["job"])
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
	for u: Dictionary in units:
		var rec: Dictionary = (u["bot"] as SphereBot).to_record() if u["bot"] != null else u["rec"]
		var d: Vector3 = rec["dir"]
		var h: Vector3 = rec.get("heading", Vector3.ZERO)
		list.append({"name": u["name"], "type": u["type"], "tier": u["tier"], "hub": u["hub"], "dir": [d.x, d.y, d.z],
			"heading": [h.x, h.y, h.z], "hopper": u["hopper"], "carry": (u["carry"] as Array).duplicate(), "log": (u["log"] as Dictionary).duplicate()})
	var bl: Array = []
	for b: Dictionary in bales:
		var bd: Vector3 = b.get("dir", grid.centers[int(b["cell"])])
		var bd_rec: Dictionary = {"cell": b["cell"], "dir": [bd.x, bd.y, bd.z], "value": b["value"], "units": b.get("units", 0.0)}
		if b.has("raw"):  # [v4bots] one of Lumi's bales (SphereBales.adopt): his cube's own value
			bd_rec["raw"] = b["raw"]
		bl.append(bd_rec)
	var zd: Dictionary = {}  # [v3qa] painted Command zones survive a reload
	for r: Variant in zones:
		zd[str(r)] = (zones[r] as Dictionary).keys()
	var hl: Dictionary = {}  # [v6crew] what each hub's crew did since Lumi last stood there
	for h: Variant in hub_log:
		hl[str(h)] = (hub_log[h] as Dictionary).duplicate()
	return {"v": 1, "robots": list, "bales": bl, "cashed": cashed, "zones": zd, "zone_n": zone_n.duplicate(), "hub_log": hl}  # [v8bot] zone_n


func from_dict(d: Dictionary) -> void:
	for u: Dictionary in units:
		if u["bot"] != null:
			_demote(u)
	units.clear()
	bales.clear()
	_claimed.clear()
	for r: Dictionary in d.get("robots", []):
		var dv: Array = r.get("dir", [0, 1, 0])
		var dir := Vector3(float(dv[0]), float(dv[1]), float(dv[2])).normalized()
		var rtype: String = str(r["type"]) if Economy.robots.has(str(r["type"])) else "scoopie"  # [v13goals] a retired type (Seedling, Drip) cleans
		var u: Dictionary = spawn(rtype, int(r.get("tier", 0)), grid.cell_at(dir), int(r.get("hub", hub_cell)), str(r.get("name", "")))
		var hv: Array = r.get("heading", [0, 0, 0])
		var rec: Dictionary = u["rec"]
		rec["dir"] = dir
		rec["heading"] = SphereMath.tangent_dir(Vector3(float(hv[0]), float(hv[1]), float(hv[2])), dir)
		if u["bot"] != null:
			(u["bot"] as SphereBot).from_record(rec)
		u["hopper"] = float(r.get("hopper", 0.0))
		u["carry"] = (r.get("carry", []) as Array).duplicate()
		var lg: Dictionary = r.get("log", {})
		for k: String in LOG_KEYS:
			u["log"][k] = float(lg.get(k, 0.0))
	for b: Dictionary in d.get("bales", []):
		_bale_seq += 1
		var dv: Array = b.get("dir", [])
		var bd: Vector3 = Vector3(float(dv[0]), float(dv[1]), float(dv[2])).normalized() if dv.size() == 3 else grid.centers[int(b["cell"])]
		bales.append({"id": _bale_seq, "cell": int(b["cell"]), "dir": bd, "value": float(b["value"]), "units": float(b.get("units", 0.0)), "claimed": ""})
		if b.has("raw"):
			bales[-1]["raw"] = float(b["raw"])
	cashed = float(d.get("cashed", 0.0))
	hub_log.clear()  # [v6crew]
	var hld: Dictionary = d.get("hub_log", {})
	for h: Variant in hld:
		var e: Dictionary = _hub_log(int(str(h)))
		for k: Variant in (hld[h] as Dictionary):
			e[str(k)] = float(hld[h][k])
	zones.clear()  # [v3qa]
	_zone_hub.clear()  # [v6crew]
	zone_n.clear()  # [v8bot]
	var zn: Dictionary = d.get("zone_n", {})
	for r: Variant in zn:
		if int(zn[r]) > 0:
			zone_n[str(r)] = int(zn[r])
	_assign_dirty = true
	var zd: Dictionary = d.get("zones", {})
	for r: Variant in zd:
		var z: Dictionary = {}
		for c: Variant in zd[r]:
			z[int(c)] = true
		zones[str(r)] = z

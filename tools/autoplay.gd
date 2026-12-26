class_name AutoplayBot
extends InputSource
## Playtest bot that plays like a sensible human through the first couple of hours:
##   - cleans one focus hex at a time (the nearest unfinished one), bales near the Perfect band,
##     sells bales (until Haul Bugs take over);
##   - shops at the workbench: goal-unblocking upgrades first, then robots ([ui2] Parts + cubes;
##     Parts for the next base level are kept unless the robot can't wait), base levels, stations,
##     research, cheap upgrades;
##   - [v8bot] paints no Command zones (robots work on their own, as a player's do); with
##     --autoplay-zones it paints them (cleaners to the frontier, planters/waterers to the garden);
##   - picks up the seed tin, plants one hex at a time, waters by hand until Drips take over,
##     places Water Tanks, reads memory shards.
## Writes a timeline to screenshots/autoplay_report.json on exit (goal completions, hex level-ups,
## robots, research, base levels, gaps > 3 min with no goal and no new purchase). Run:
##   godot --headless --path . -- --fresh --autoplay --time-scale=8 --quit-after=950
## Research and the rocket's cells run on the play clock (stats.time_played), so a time-scaled run
## sees them at the same pace a player would.

const BENCH_POS := Vector3(-3.6, 0, 2.2)
const BENCH_STAND := Vector3(-1.4, 0, 2.2)
const WATER_STAND := Vector3(2.0, 0, 3.0)
const AT_BASE_R: float = 7.5
const GAP_S: float = 180.0
const SNAPSHOT_S: float = 60.0
## Research order a planner would follow: unlock the planting/watering robots first.
const RESEARCH_PRIORITY: Array[String] = ["salvage_logic", "soil_survey", "water_testing", "field_notebook", "scoop_beam",
	"hardy_weeds", "seedling_blueprint", "big_tanks", "drip_blueprint", "wild_mint", "pollinator_survey", "conveyor", "wide_beam",
	"auto_baler", "recycler", "bigger_hopper", "auto_sort", "haul_routes", "spray_heads", "bale_tuning", "multibot_blueprint",
	"rocket_cargo", "silt_filters", "pump_lines", "irrigation", "dune_charts", "field_magnet", "tractor_beam", "dew_condensers",
	"thermal_lance", "pump_works", "ark_beacon", "hedgerows", "evergreens", "dune_fences", "cold_hardy_seeds", "heat_pumps"]
## [beat] From here on the bot saves Data for the next priority node instead of spending it on side nodes.
const RESEARCH_SAVE_FROM: String = "rocket_cargo"

var world: Node
var _move := Vector3.ZERO
var _scoop: bool = false
var _cube: bool = false
var _interact: bool = false
var _dt: float = 0.0
var _cooldown: float = 0.0
var _stuck_timer: float = 0.0
var _shore_blocks: int = 0  # [v4bots] escapes with water straight ahead (no Hover Jets yet)
var _escape_side: float = 1.0  # [pace2]
var _trap_pos: Vector3 = Vector3.INF
var _trap_t: float = 0.0
var _traps: int = 0
var _last_pos := Vector3.ZERO
var _report: Dictionary = {}
var _log: Array = []
var _timeline: Array = []
var _log_timer: float = 0.0
var _pct_quit: bool = false  # [orbC] --quit-at-pct fired
var _ignore_piece: Dictionary = {}
var _skip_hex: Dictionary = {}
var _target_piece: int = -1
var _focus_hex: int = -1
var _plant_hex: int = -1
var _task: String = ""
var _task_t: float = 0.0
var _mgmt_t: float = 0.0
var _bench_trip: bool = false
var _last_bench_t: float = -999.0
var _refilling: bool = false
var _goals_hooked: bool = false
var _hub_level_seen: int = 1
var _goal_times: Array[float] = []
var _progress_times: Array[float] = []
var _research_idle_s: float = 0.0
var _research_idle_run: float = 0.0
var _research_idle_max: float = 0.0
var _research_starved_s: float = 0.0
var _parts_bought: int = 0
var _water_target: int = -1
var _stall_check_t: float = 0.0
var _escape_t: float = 0.0
var _escape_dir := Vector3.ZERO
var _watch_pos := Vector3.ZERO
var _watch_t: float = 0.0
var _escapes: int = 0
var _bench_fails: int = 0
var _remote_shops: int = 0
var _skip_shard: Dictionary = {}
var _shard_t: Dictionary = {}
var _stopping: bool = false
var _start_t: float = 0.0


func _init(p_world: Node) -> void:
	world = p_world
	var pw := PauseWatch.new()  # [qafix] a paused tree never stalls the bot (tools/pause_watch.gd)
	pw.world = p_world
	p_world.add_child.call_deferred(pw)
	_start_t = float(GameState.stats.get("time_played", 0.0))
	_hook(EventBus.cube_made, func(_i: Dictionary) -> void: _mark("first_cube_s"))
	_hook(EventBus.cube_cashed, func(_v: BigNum, _p: Vector3) -> void:
		_mark("first_cashin_s")
		_pace_cashed())  # [pace]
	_hook(EventBus.upgrade_bought, func(id: String, lv: int) -> void:
		_mark("first_upgrade_s")
		_pace_bought(id, lv)  # [pace]
		_progress()
		_log.append({"t": _now(), "event": "upgrade", "id": id, "level": lv}))
	_hook(EventBus.hex_cleaned, func(h: int, _p: Vector3, _b: BigNum) -> void:
		_mark("first_hex_s")
		_event("hex_clean", {"hex": h, "n": world.field.cleaned_count}))
	_hook(EventBus.hex_level_changed, func(h: int, lv: int) -> void:
		_mark("first_hexlv_%d_s" % lv)
		_event("hex_level", {"hex": h, "level": lv}))
	_hook(EventBus.robot_built, func(n: String) -> void:
		_mark("first_robot_s")
		_progress()
		var r: Robot = world.fleet.find_robot(n) if world.fleet else null
		var tid: String = r.type_id if r else "?"
		if r == null and world.fleet is SphereFleet:  # [v3qa] globe crews: the unit by name
			for u: Dictionary in (world.fleet as SphereFleet).crew.robots():
				if str(u["name"]) == n:
					tid = str(u["type"])
		_mark("first_%s_s" % tid)
		_event("robot", {"type": tid, "name": n, "fleet": world.fleet.robot_total() if world.fleet else 0}))
	_hook(EventBus.research_completed, func(id: String) -> void:
		_mark("first_research_s")
		_event("research", {"id": id}))
	_hook(EventBus.part_found, func(t: int, r: int) -> void: _event("part", {"type": t, "rarity": r, "parts": snappedf(GameState.get_currency("parts").to_float(), 1.0)}))
	world.tree_exiting.connect(write_report)
	world.tree_exiting.connect(_unhook)  # [beat] rocket travel reloads the scene: drop the old bot's hooks


var _hooks: Array = []


func _hook(sig: Signal, f: Callable) -> void:
	sig.connect(f)
	_hooks.append([sig, f])


func _unhook() -> void:
	for h: Array in _hooks:
		if (h[0] as Signal).is_connected(h[1]):
			(h[0] as Signal).disconnect(h[1])
	_hooks.clear()


func _now() -> float:
	return snappedf(float(GameState.stats.get("time_played", 0.0)), 0.1)


func _mark(key: String) -> void:
	if not _report.has(key):
		_report[key] = _now()
		print("[Autoplay] %s at %.1fs" % [key, _report[key]])
		AutoplayCampaign.mark(key, _now())
		if DevHooks.get_s("stop-at", "") == key:
			_stop_run("stop-at " + key)


## Ends a staged run: save (with --save-dir), write the report, quit.
func _stop_run(why: String) -> void:
	print("[Autoplay] stopping: %s at %.1f min" % [why, _now() / 60.0])
	SaveManager.save_game()
	write_report()
	world.get_tree().quit()


func _event(kind: String, data: Dictionary = {}) -> void:
	var e: Dictionary = {"t": _now(), "kind": kind}
	e.merge(data)
	_timeline.append(e)
	if kind != "part":
		print("[Autoplay] %6.1f min  %s %s" % [_now() / 60.0, kind, JSON.stringify(data)])


func _progress() -> void:
	_progress_times.append(_now())


func get_world_move(_cam_yaw: float) -> Vector3:
	return _move


func scoop_held() -> bool:
	return _scoop


func cube_pressed() -> bool:
	var c: bool = _cube
	_cube = false
	return c


func interact_pressed() -> bool:
	var i: bool = _interact
	_interact = false
	return i


func jump_pressed() -> bool:
	var j: bool = _jump
	_jump = false
	return j


func jump_held() -> bool:
	return true


# --- Movement --------------------------------------------------------------------------

## Trash is solid (Lucas, 23 Dec 2026): where a heap or a big piece stops him he hops onto it, as a
## player does. After HOPS hops that got him nowhere the sidesteps below take over for a while.
const HOPS: int = 4
const HOP_WAIT_S: float = 0.5
const SCOOP_WAIT_S: float = 2.5
var _jump: bool = false
var _leaps: int = 0
var _leap_t: float = 0.0
var _leap_from := Vector3.ZERO


func _leap_trash(p: Patch, delta: float) -> void:
	if _move.length() < 0.2 or p.global_position.distance_to(_leap_from) > 0.6:
		_leap_from = p.global_position
		_leap_t = 0.0
		_leaps = 0
		return
	_leap_t += delta
	if _leaps >= HOPS:
		if _leap_t > 6.0:
			_leaps = 0
		return
	# With the scoop at a piece he waits longer: it may just be a big one.
	if _leap_t >= (SCOOP_WAIT_S if _scoop else HOP_WAIT_S) and JunkSolids.ahead(p, _move):
		_leap_t = 0.0
		_leaps += 1
		_jump = true



var _detour_t: float = 0.0
var _detour := Vector3.ZERO
var _progress_pos := Vector3.ZERO
var _progress_t: float = 0.0


## [orbB] On the globe moves are world vectors along the ground (Patch projects them on local up).
var world_space: bool = false
var _play_area := PackedInt32Array()


## [orbB] The hexes the bot plays: the whole field on the flat game; on the globe (164k+ cells) the
## start hub's region, the cells that count for planet % (SiteManager.REGION_RINGS rings).
func _hexes() -> Variant:
	var f: HexField = world.field
	if not (f is SphereField):
		return f.hex_count()
	if _play_area.is_empty():
		var sf: SphereField = f
		var so: Variant = world.get("orbit")
		var hub: int = (so as SliceOrbit).globe.start_cell() if so else sf.grid.cell_at(world.patch.global_position)
		_play_area = sf.grid.cells_around(hub, SiteManager.REGION_RINGS)
	return _play_area


func _go(p: Patch, target: Vector3, stop_dist: float = 0.3) -> float:
	var past_wall: Vector3 = _round_wall(p, target, stop_dist)
	if past_wall != Vector3.ZERO:
		_go_raw(p, past_wall, 0.3)
		return maxf(target.distance_to(p.global_position), stop_dist + 1.0)
	var orb: Variant = world.get("orbit")  # [orbD] on a globe hub site: round its buildings along the streets
	if orb is SliceOrbit and (orb as SliceOrbit).globe.site_manager:
		var via: Vector3 = (orb as SliceOrbit).globe.site_manager.detour(p.global_position, target)
		if via.distance_to(target) > 0.5:
			_go_raw(p, via, 1.0)
			return maxf(target.distance_to(p.global_position), stop_dist + 1.0)
	var round_gh: Vector3 = _round_greenhouse(p, target)  # [v5play]
	if round_gh != Vector3.ZERO:
		_go_raw(p, round_gh, 1.0)
		return maxf(target.distance_to(p.global_position), stop_dist + 1.0)
	return _go_raw(p, target, stop_dist)


## Walks at a far base: no nearer for four seconds means a wall in between (Slagback's terraces), so
## look round for the way as on the walk to the second base. ZERO while the straight line will do.
const FAR_TASKS: Array[String] = ["far_walk", "far_build", "far_robot", "far_job", "outpost", "landmark", "tower", "wend_repair"]
var _round_path: Array[Vector3] = []
var _round_to: Vector3 = Vector3.ZERO
var _round_best: float = INF
var _round_t: float = 0.0
func _round_wall(p: Patch, target: Vector3, stop_dist: float) -> Vector3:
	if not _at_far() or not _task in FAR_TASKS:
		return Vector3.ZERO
	var left: float = target.distance_to(p.global_position)
	if target.distance_to(_round_to) > 2.0 or left <= stop_dist:
		_round_to = target
		_round_path.clear()
		_round_best = INF
	while not _round_path.is_empty() and _round_path[0].distance_to(p.global_position) < 0.8:
		_round_path.pop_front()
		_round_best = INF
	if not _round_path.is_empty() and _now() - _round_t < 30.0:
		return _round_path[0]
	if left < _round_best - 0.5:
		_round_best = left
		_round_t = _now()
	elif _now() - _round_t > 4.0:
		_round_t = _now()
		_round_path = WalkJourney._plan_path(world.get("orbit") as SliceOrbit, p, target)
	return Vector3.ZERO


## [v5play] The First Seed greenhouse stands by the yard's south-east corner, on the bot's way
## between the bench and the fields: every "stuck escape" of a 105-minute run was against it. A
## player walks round what he sees; so does the bot now: a point beside the greenhouse when the
## straight line to the target crosses it (ZERO when it doesn't, or the target is inside).
const GH_AVOID_M: float = 7.0
func _round_greenhouse(p: Patch, target: Vector3) -> Vector3:
	var fs: Variant = world.get("first_seed")
	if not world_space or not (fs is FirstSeed):
		return Vector3.ZERO
	var c: Vector3 = (fs as FirstSeed).greenhouse_point()
	var a: Vector3 = p.global_position
	if target.distance_to(c) < GH_AVOID_M + 0.5:
		return Vector3.ZERO
	var ab: Vector3 = target - a
	var t: float = clampf((c - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	var near: Vector3 = a + ab * t
	if near.distance_to(c) >= GH_AVOID_M or t <= 0.0:
		return Vector3.ZERO
	var out: Vector3 = near - c
	var u: Vector3 = c.normalized()
	out -= u * out.dot(u)
	if out.length() < 0.05:
		out = ab.cross(u)
	return c + out.normalized() * (GH_AVOID_M + 1.5)


func _go_raw(p: Patch, target: Vector3, stop_dist: float = 0.3) -> float:
	var d: Vector3 = target - p.global_position
	if JunkCube.planet_radius > 0.0:  # [orbB] round planet: drop the local-up part
		var u: Vector3 = p.global_position.normalized()
		d -= u * d.dot(u)
	else:
		d.y = 0.0
	var dist: float = d.length()
	_move = d.normalized() * clampf(dist / 1.5, 0.35, 1.0) if dist > stop_dist else Vector3.ZERO
	# Obstacle unstick: no progress for a while -> sidestep around it.
	if _detour_t > 0.0:
		_move = (_detour + d.normalized() * 0.3).normalized()
	elif dist > stop_dist + 0.5:
		if p.global_position.distance_to(_progress_pos) > 0.5:
			_progress_pos = p.global_position
			_progress_t = 0.0
		elif _progress_t > 1.2:
			var side := (Vector3(d.z, 0, -d.x) if JunkCube.planet_radius <= 0.0 else d.cross(p.global_position.normalized())).normalized() * (1.0 if randf() < 0.5 else -1.0)  # [orbB]
			_detour = side
			_detour_t = 1.4
			_progress_t = 0.0
	return dist


func _set_task(t: String) -> void:
	if t != _task:
		_task = t
		_task_t = 0.0


# --- Main loop -------------------------------------------------------------------------

func update(delta: float) -> void:
	var p: Patch = world.patch
	if p == null:
		return
	_dt = delta
	if DevHooks.has("game-minutes") and _now() >= DevHooks.get_f("game-minutes", 60.0) * 60.0 and not _stopping:
		_stopping = true
		_stop_run("game-minutes")
		return
	_hook_goals()
	if DevHooks.has("probe") and not _report.has("probed"):
		_report["probed"] = true
		for h: int in _hexes():
			print("[probe] hex %d hub=%d water=%d pieces=%d vol=%.0f slots=%d dist=%.0f" % [h, world.field.hex_hub[h], int(world.field.is_water(h)), world.field.hex_pieces[h].size(), world.field.hex_total[h], (world.garden.hex_slots.get(h, PackedInt32Array()) as PackedInt32Array).size(), world.field.hex_center(h).length()])
	_cooldown -= delta
	_detour_t -= delta
	_progress_t += delta
	_task_t += delta
	_scoop = false
	_move = Vector3.ZERO
	_log_timer += delta
	_mgmt_t += delta
	if _log_timer >= SNAPSHOT_S:
		_log_timer = 0.0
		_snapshot()
	if _mgmt_t >= 1.0:
		var ht: int = Hitch.t()
		_track_research(_mgmt_t)
		_mgmt_t = 0.0
		_manage(p)
		Hitch.mark("autoplay manage", ht)
	if _arc(p):  # [v6pace] rocket in flight / the planet's exit / a walk at a far base
		_free_walk(p, delta)
		return
	if world.first_seed and world.first_seed.get("_active"):
		return  # the seed-tin cinematic
	if p._cubing > 0.0:
		return
	if _escape_t > 0.0:
		_escape_t -= delta
		_move = _escape_dir
		return
	if not (_do_find(p) or _do_tin(p) or (not _find_busy and _do_bench(p)) or _do_shard(p) or _do_dump(p) or _do_deliver(p) or _do_pickup(p) or _do_pet(p) or _do_garden(p)):
		_do_clean(p)
	_leap_trash(p, delta)
	_watch_stuck(p, delta)


## Wedged against something for a long time while trying to move: back off in a random direction.
## A walk to a job at a far base frees itself like any other: without this the bot pushed at a heap
## between it and an outpost until the base's time was up.
func _free_walk(p: Patch, delta: float) -> void:
	if not _task in FAR_TASKS:
		return
	if _escape_t > 0.0:
		_escape_t -= delta
		_move = _escape_dir
		return
	_leap_trash(p, delta)
	_watch_stuck(p, delta)


func _watch_stuck(p: Patch, delta: float) -> void:
	# [pace2] Last resort: boxed in for 90 s (heaps or props all round): hop back to the yard, as a
	# player would call for help, and log the spot so the world can be checked for traps.
	if _move.length() >= 0.2:
		if p.global_position.distance_to(_trap_pos) > 2.5:
			_trap_pos = p.global_position
			_trap_t = 0.0
		else:
			_trap_t += delta
			if _trap_t > 90.0:
				_trap_t = 0.0
				_traps += 1
				_report["bot_traps"] = _report.get("bot_traps", []) + [[snappedf(_now() / 60.0, 0.1), str(p.global_position.snapped(Vector3.ONE * 0.1)), _task]]
				print("[bot-trap] t=%.1f task=%s pos=%s: back to the yard" % [_now() / 60.0, _task, str(p.global_position)])
				var os_t: OrbitSites = OrbitSites.of(world)
				if _at_far() and os_t != null and os_t.rocket_spot != null and p.has_method("place_on_sphere"):
					# [v6pace] at a station: back to its pad (the home yard broke the station's chain)
					var rs: Vector3 = os_t.rocket_spot.global_position
					p.place_on_sphere(rs + rs.normalized() * 0.3, p.forward())
					_far_given_up[_focus_hex] = true
					_focus_hex = -1
				elif world.get("orbit") != null and p.has_method("place_on_sphere"):  # [v1guide] the globe's yard
					p.place_on_sphere(_bench_at() + _bench_at().normalized() * 0.3, p.forward())
				else:
					p.global_position = BENCH_STAND + Vector3(0, 0.3, 1.5)
				p.velocity = Vector3.ZERO
				_target_piece = -1
				_set_task("")
				return
	if _move.length() < 0.2:
		_watch_t = 0.0
		_watch_pos = p.global_position
		return
	_watch_t += delta
	if p.global_position.distance_to(_watch_pos) > 1.0:
		_watch_t = 0.0
		_watch_pos = p.global_position
	elif _watch_t > 6.0:
		_watch_t = 0.0
		_escapes += 1
		if DevHooks.has("bot-debug"):  # [v5play] every escape: where (start-site metres) and against what
			print("[bot-esc2] t=%.1f task=%s local=%s what=%s" % [_now() / 60.0, _task, str(_local_m(p.global_position)), _blocker(p)])
		if _target_piece >= 0 and DevHooks.has("bot-debug"):
			var f: HexField = world.field
			print("[bot-esc] t=%.1f task=%s pos=%s piece=%d at %s size=%d embed=%.2f" % [_now() / 60.0, _task, str(p.global_position), _target_piece, str(f.piece_pos[_target_piece]), Pace.piece_size(f, _target_piece), f.piece_embed[_target_piece] if _target_piece < f.piece_embed.size() else -1.0])
		if p.has_method("can_hover_water") and not p.can_hover_water():  # [v4bots] a lake in the way (item 54)
			var ahead: Vector3 = p.global_position + (_move - p.up() * _move.dot(p.up())).normalized() * 1.5
			if p.call("_water_at", ahead):
				_shore_blocks += 1
				_report["shore_blocks"] = _shore_blocks
				if _shore_blocks <= 12:
					print("[bot-shore] t=%.1f task=%s pos=%s: a lake in the way" % [_now() / 60.0, _task, str(p.global_position.snappedf(0.1))])
		# [pace2] Sidestep around the obstacle (perpendicular to where we were heading, alternating
		# sides, a little backwards) instead of a random direction that often points back into it.
		var head: Vector3 = Vector3(_move.x, 0, _move.z).normalized()
		_escape_side = -_escape_side
		_escape_dir = (Vector3(head.z, 0, -head.x) * _escape_side - head * 0.35).normalized()
		if world_space:  # [v5play] on the globe "sideways" is along the ground, not world XZ
			head = (_move - p.up() * _move.dot(p.up())).normalized()
			_escape_dir = (head.cross(p.up()) * _escape_side - head * 0.35).normalized()
		_escape_t = 1.6 + 0.4 * float(_escapes % 3)
		if _target_piece >= 0 and _escapes % 2 == 0:
			_ignore_piece[_target_piece] = true
		_target_piece = -1


## [v5play] Start-site metres (x east, z south; the same as --orbit-spawn=x,z) of a world point.
func _local_m(pos: Vector3) -> Vector2:
	var so: Variant = world.get("orbit")
	if not (so is SliceOrbit):
		return Vector2(pos.x, pos.z)
	var g: OrbitPlanet = (so as SliceOrbit).globe
	var u: Vector3 = g.grid.centers[g.start_cell()]
	var east: Vector3 = Vector3.UP.cross(u).normalized()
	var south: Vector3 = u.cross(east).normalized() * -1.0
	var d: Vector3 = pos.normalized()
	var a: float = acos(clampf(d.dot(u), -1.0, 1.0))
	var t: Vector3 = d - u * d.dot(u)
	if t.length() < 0.000001:
		return Vector2.ZERO
	t = t.normalized() * a * g.grid.radius_m
	return Vector2(t.dot(east), t.dot(south)).snappedf(0.1)


## [v5play] What Lumi is pushing against: the solids his box touches a little way ahead.
func _blocker(p: Patch) -> String:
	var space: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.3, 0.9, 1.3)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = 0xFFFFFFFF
	q.exclude = [p.get_rid()]
	var fwd: Vector3 = (_move - p.up() * _move.dot(p.up())).normalized()
	q.transform = Transform3D(p.global_basis, p.global_position + p.up() * 0.6 + fwd * 0.5)
	var names: PackedStringArray = []
	for hit: Dictionary in space.intersect_shape(q, 6):
		var co: Object = hit.get("collider")
		if co is Node:
			var path: String = str((co as Node).get_path())
			names.append(path.right(90))
	var here: int = world.field.hex_at(p.global_position)
	return "%s water=%s/%s hex=%d" % [str(names), str(world.field.is_water(here)) if here >= 0 else "?", str(p.call("_water_at", p.global_position + fwd * 1.5)) if p.has_method("_water_at") else "?", here]


func _hook_goals() -> void:
	if _goals_hooked or world.get("goals") == null:
		return
	_goals_hooked = true
	(world.goals as Goals).completed.connect(func(i: int) -> void:
		var g: Dictionary = world.goals.chain[i]
		_goal_times.append(_now())
		_progress()
		_event("goal", {"id": str(g["id"]), "n": world.goals.done_count()}))


func _haulers() -> int:
	return world.fleet.count("haulbug") if world.fleet else 0


func _at_base(p: Patch) -> bool:
	var home: Vector3 = world.call("bench_pos") if world.get("orbit") != null and world.has_method("bench_pos") else BENCH_POS  # [v6pace] the home yard, not a field bench
	return p.global_position.distance_to(home) < AT_BASE_R


## [v1guide] The workbench: the flat BENCH_POS, or the globe's bench anchor (the bot used to walk to
## the flat spot on the globe for 60 s and then shop "remotely", which slowed every globe run).
func _bench_at() -> Vector3:
	var os_: OrbitSites = OrbitSites.of(world)
	if os_ and os_.purpose and os_.purpose.bench_point() is Vector3:  # [v6pace] a woken far base's field bench
		return os_.purpose.bench_point()
	return world.call("bench_pos") if world.get("orbit") != null and world.has_method("bench_pos") else BENCH_POS


## [v6pace] At a far base with no bench of its own: the bench waits until the hop home (v6qa saw
## the bot stand 4+ min at Garden Row walking at the home bench).
## [v10base] With its own Workbench (FarYard) the bot shops there when it is near the pad, as a
## player passing by, and never walks across the town for it: from an outpost 150 m out its
## straight-line walk met the town's buildings, was trapped 90 s, put back on the pad, walked out
## again and never cleaned the outpost (station 3's chain stood 21 bot minutes on the outpost).
const FAR_BENCH_TRIP_M: float = 30.0


func _bench_unreachable() -> bool:
	var os_: OrbitSites = OrbitSites.of(world)
	if os_ == null or os_.purpose == null:
		return false
	if os_.purpose.site <= 0:
		# [playtest] Out past a far base's edge on its errand (or on the walk there): home's bench is a
		# flight or a 1.6 km walk away, not a shopping trip (the bot cleaning past Garden Row's edge
		# for parts walked home for the bench, and the base's robot step waited 20 bot minutes).
		return _hop_state != 0
	var bp: Variant = os_.purpose.bench_point()
	return not (bp is Vector3) or world.patch.global_position.distance_to(bp) > FAR_BENCH_TRIP_M


## [v4bots] Where the can refills (anywhere in the hub hex, Patch._handle_tools): the flat
## WATER_STAND, or by the globe's bench. The globe used the flat point, a spot near the planet's
## centre: the bot walked off in a fixed direction (it waded through lakes until item 54).
func _water_at() -> Vector3:
	return _bench_at() if world.get("orbit") != null and world.has_method("bench_pos") else WATER_STAND


# --- Patch tasks -------------------------------------------------------------------------

## The Settler seed tin in the greenhouse, once enough hexes are clean.
func _do_tin(p: Patch) -> bool:
	if _at_far():
		return false  # [v6pace] the seed tin is in the home greenhouse
	var fs: FirstSeed = world.first_seed
	if fs == null or not fs.ready_to_find() or fs._tin == null or not fs._tin.visible:
		return false
	if not p.carried.is_empty():
		return false  # deliver first (interact would drop the bale)
	_set_task("tin")
	var tin: Vector3 = fs._tin.global_position
	var stand: Vector3 = tin + Vector3(1.3, 0, 0)
	_go(p, stand, 0.25)
	if fs.near_tin(p.global_position) and _cooldown <= 0.0:
		_interact = true
		_cooldown = 1.0
	return true


func _do_bench(p: Patch) -> bool:
	if not _bench_trip or _bench_unreachable():
		return false
	if p.global_position.distance_to(_bench_at()) < 3.0:  # [v1guide]
		_bench_trip = false
		var cp: Camp = Camp.of(world)  # [camp] fix the broken bench first (the player presses E once)
		if cp and not Camp.bench_ok():
			cp.repair_now()
		_manage(p)
		return false
	_set_task("bench")
	if world.get("orbit") != null:  # [v1guide] the globe's bench: walk up to it
		_go(p, _bench_at(), 2.2)
	else:
		_go(p, BENCH_STAND, 0.4)
	if _task_t > 60.0:
		# Can't get there: count it, and shop anyway (the sim must not stall on pathing).
		_bench_trip = false
		_bench_fails += 1
		_remote_shops += 1
		_last_bench_t = _now()
		_shop(_shopping_list())
	return true


## [tw-finds] A later planet's keepsakes and CDs: its card can ask for one, and waits for it. One that
## shows is fetched when it is near or when the card asks; one under the trash gets its hex cleaned
## first, when the card asks or at a far base (the bot does not fly back for a CD).
func _do_find(p: Patch) -> bool:
	_find_busy = false
	if PlanetSteps.finds_here("treasures_found") < 0:
		return false
	var asked: String = _card_key()
	# The find the card asks for lies at another base: fly there with the rocket, and home again after it.
	var os2: OrbitSites = OrbitSites.of(world)
	if os2 != null and os2.purpose != null and _hop_state == 0 and os2.rocket_unlocked() and _now() > _find_fly_t:
		var to: int = PlanetSteps.find_site(asked) if asked in ["treasures_found", "cds_found"] else (0 if _find_trip else -1)
		if to >= 0 and to != os2.purpose.site:
			_find_fly_t = _now() + 15.0
			if to == os2.rocket_site():  # the rocket stands there already: he strayed off the base's ground
				_find_back(p, os2, "off the base")
				return true
			_find_trip = to != 0
			_find_near = 0.0
			_focus_hex = -1
			_target_piece = -1
			print("[arc] %.1f min  flying to site %d for a find (card %s)" % [_now() / 60.0, to, asked])
			os2.hop_to(to)
			return true
	if not p.carried.is_empty():
		return false
	for key: String in ["treasures_found", "cds_found"]:
		var spot: Variant = PlanetSteps.find_spot(world, key)
		if key == asked and spot is Vector3 and float(_find_t.get(spot, 0.0)) > 90.0:
			_find_t[spot] = float(_find_t[spot]) + _dt  # the card still waits for it: another go after two minutes
			if float(_find_t[spot]) > 210.0:
				_find_t.erase(spot)
		if not (spot is Vector3) or float(_find_t.get(spot, 0.0)) > 90.0:
			continue
		var h: int = world.field.hex_at(spot)
		if h >= 0 and not world.field.is_clean(h):
			var off: float = world.field.hex_center(h).distance_to(p.global_position)
			if key == asked and off > 14.0:
				_skip_hex.erase(h)  # skipped from afar (its pieces only load near Lumi): worth a look up close
			if (key == asked or (_at_far() and off < 14.0)) and not _skip_hex.has(h) and not _far_given_up.has(h):
				_focus_hex = h
				if key == asked and off > 12.0 and float(_find_t.get(h, 0.0)) < 150.0:  # walk over first
					_find_t[h] = float(_find_t.get(h, 0.0)) + _dt
					_far_cells[h] = true
					_set_task("find")
					_go(p, world.field.hex_center(h), 3.0)
					return true
				if key == asked and off > 12.0:  # it could not get there
					_find_t.erase(h)
					_find_back(p, os2, "%.0f m short of the find" % off)
					return true
				_far_cells[h] = true  # kept by _far_focus too
				if key == asked:
					_find_near += _dt
					_find_busy = _find_near < 300.0
			elif key == asked and _find_trip and os2.purpose.site > 0:
				# Its hex is set aside for a while: clean beside it, not on the home base's ground far away.
				_find_rest += _dt
				if _find_rest > 45.0:
					_find_rest = 0.0
					_skip_hex.erase(h)
					_far_given_up.erase(h)
				_hop_to = os2.purpose.site
				return _far_work(p, os2)
			continue
		if key != asked and p.global_position.distance_to(spot) > 40.0:
			continue
		_find_t[spot] = float(_find_t.get(spot, 0.0)) + _dt  # out of reach: a person would give up on it
		_set_task("find")
		if _go(p, spot, 1.2) < 2.2 and _cooldown <= 0.0:
			_interact = true
			_cooldown = 1.0
		return true
	return false


## Back to the rocket's pad for another go, as when boxed in (_watch_stuck).
func _find_back(p: Patch, sites: OrbitSites, why: String) -> void:
	print("[bot-trap] t=%.1f task=find pos=%s, %s: back to the pad" % [_now() / 60.0, str(p.global_position), why])
	var pad: Vector3 = sites.sm.pad_xf(sites.rocket_site()).origin
	p.place_on_sphere(pad + pad.normalized() * 0.3, p.forward())
	_focus_hex = -1
	_target_piece = -1
	_far_cells.clear()


var _find_rest: float = 0.0
var _find_near: float = 0.0
var _find_busy: bool = false  # clearing the find's hex: no trip to the bench between (he turned back and forth)
var _find_t: Dictionary = {}
var _find_fly_t: float = 0.0
var _find_trip: bool = false


func _do_shard(p: Patch) -> bool:
	var sh: ShardSystem = world.shards
	if sh == null or sh._visible.is_empty() or not p.carried.is_empty():
		return false
	var best: Node3D = null
	var best_d: float = 30.0
	for hid: int in sh._visible:
		var n: Node3D = sh._visible[hid]
		if _skip_shard.has(n):
			continue
		var d: float = n.global_position.distance_to(p.global_position)
		if d < best_d:
			best_d = d
			best = n
	if best == null:
		return false
	if _skip_shard.has(best):
		return false
	_shard_t[best] = float(_shard_t.get(best, 0.0)) + _dt
	if float(_shard_t[best]) > 40.0:
		_skip_shard[best] = true  # can't reach it: a person would give up on it
		return false
	_set_task("shard")
	_go(p, best.global_position, 0.6)
	if sh.nearby(p.global_position) >= 0 and _cooldown <= 0.0 and p.nearest_loose_cube() == null:
		_interact = true
		_cooldown = 1.0
		# The document pauses the tree; a human reads it and closes it.
		world.get_tree().create_timer(0.8, true).timeout.connect(func() -> void:
			if world.doc_view and world.doc_view.is_open:
				world.doc_view.close_doc())
	return true


var _pet_t: float = 0.0


## [wild] Pet a stray cat once (the "Pet a stray cat" goal), like a person would when one is near.
func _do_pet(p: Patch) -> bool:
	if float(GameState.stats.get("cats_petted", 0.0)) >= 1.0 or _pet_t > 30.0 or not p.carried.is_empty():
		return false
	var fa: Fauna = world.get("fauna") as Fauna
	if fa == null:
		return false
	var best: Fauna.Animal = null
	for a: Fauna.Animal in fa.animals:
		if a.kind == "cat" and a.state != Fauna.St.LEAVE and a.pos.distance_to(p.global_position) < 15.0:
			if best == null or a.pos.distance_to(p.global_position) < best.pos.distance_to(p.global_position):
				best = a
	if best == null:
		return false
	_pet_t += _dt
	_set_task("pet")
	_go(p, best.pos, 1.0)
	if best.pos.distance_to(p.global_position) < 1.6 and _cooldown <= 0.0 and p.nearest_loose_cube() == null:
		_interact = true
		_cooldown = 1.0
	return true


func _do_deliver(p: Patch) -> bool:
	if p.carried.is_empty():
		return false
	if _at_far():
		_drop_all(p)  # [v6pace] at a far station: put the stack down and keep working
		return false
	var full: bool = p.carried.size() >= p.carry_cap()
	var feed: Variant = _feed_recycler()
	if feed is Vector3:
		if not full and _nearest_loose(p) != null and _task_t < 60.0:
			return false
		_set_task("recycle")
		if _task_t > 60.0:  # _go is a straight line; a person walks round the yard's machines
			print("[bot-trap] t=%.1f task=recycle: could not walk to the Recycler, set down on its plate" % (_now() / 60.0))
			p.place_on_sphere((feed as Vector3) + (feed as Vector3).normalized() * 0.5, p.forward())
			_task_t = 0.0
			return true
		_go(p, feed, 0.4)
		return true
	if _haulers() > 0:
		# Haul Bugs take bales; set the stack down and get back to work.
		_drop_all(p)
		return false
	if not full and _nearest_loose(p) != null:
		return false
	_set_task("deliver")
	_go(p, world.depot.global_position, 0.6)
	return true


## [pace] Before the Baler: roll to the trash bin (or the scale pad) when the chest is full, or
## when there is nothing left to scoop.
func _do_dump(p: Patch) -> bool:
	if _at_far():
		return false  # [v6pace] at a far station: nothing to take home to
	if not Pace.dump_allowed() or p.compartment.is_empty() or not p.carried.is_empty():
		return false
	var full: bool = p.compartment.ratio(p.capacity()) >= 0.85
	if not full and not (_task == "idle" or _task == "dump"):
		return false
	_set_task("dump")
	var bin: Node3D = Pace.trash_bin(p.get_tree(), world.depot.global_position)
	_go(p, bin.global_position if bin else world.depot.global_position, 0.6)
	if not Camp.bin_ok() and Camp.of(world) and p.global_position.distance_to(world.depot.global_position) < Depot.SPOT_REACH:
		Camp.of(world).build_bin()
	if _task_t > 60.0:
		_set_task("")
		return false
	return true


var _pace_cash_n: int = 0


func _pace_cashed() -> void:
	_pace_cash_n += 1
	if _pace_cash_n == 2:
		_report["pace_upgrades_at_2nd_bale"] = int(GameState.stats.get("upgrades_bought", 0))
		_report["pace_affordable_at_2nd_bale"] = _pace_affordable()
		_report["pace_cubes_at_2nd_bale"] = GameState.get_currency("cubes").to_float()


## Distinct upgrades the purse could buy one level of right now.
func _pace_affordable() -> int:
	var n: int = 0
	for id: String in Economy.upgrade_order:
		if Economy.upgrade_defs[id].get("tab", "") == "patch" and Economy.is_unlocked(id) and not Economy.is_maxed(id) and GameState.can_afford("cubes", Economy.upgrade_cost(id)):
			n += 1
	return n


func _pace_bought(id: String, lv: int) -> void:
	match id:
		Pace.UP_BALER:
			_mark("baler_s")
		Pace.UP_LIFT:
			_mark("lift_%d_s" % lv)
			_skip_hex.clear()  # heavy pieces are fair game now
			_ignore_piece.clear()
		"hover_jets":  # [v4bots]
			_mark("hover_jets_s")
		"auto_compactor":
			_mark("auto_compactor_s")


## The next slow-start unlock worth buying now ("" = none): the Baler first, then Lift Strength.
func _pace_upgrade() -> String:
	for id: String in [Pace.UP_BALER, Pace.UP_LIFT]:
		if Economy.upgrade_defs.has(id) and Economy.is_unlocked(id) and not Economy.is_maxed(id):
			if GameState.can_afford("cubes", Economy.upgrade_cost(id)):
				return id
			if id == Pace.UP_BALER:
				return ""  # save for the Baler
	return ""


## [pace] The helper / automation research a planner works toward once the base allows it.
func _pace_research_next() -> String:
	for id: String in ["salvage_logic", "conveyor", "auto_baler"]:
		if not Research.exists(id) or Research.has(id) or Research.is_active(id) or Research.is_queued(id):
			continue
		if Research.status(id) != "available":
			return ""
		var mb: int = int(Research.def(id).get("min_base_level", 0))
		if int(GameState.world.get("hub_level", 1)) < mb:
			return ""
		return id
	# [pace2] Once base 3 is up, the garden chain (Pollinator Survey = the garden taking off).
	if int(GameState.world.get("hub_level", 1)) >= 3:
		for id: String in PACE_GARDEN_CHAIN:
			if not Research.exists(id) or Research.has(id) or Research.is_active(id) or Research.is_queued(id):
				continue
			return id if Research.status(id) == "available" else ""
	return ""


const PACE_GARDEN_CHAIN: Array[String] = ["soil_survey", "hardy_weeds", "wild_mint", "pollinator_survey"]


func _drop_all(p: Patch) -> void:
	var guard: int = 0
	while not p.carried.is_empty() and guard < 12:
		p.place_top_cube()
		guard += 1


func _do_pickup(p: Patch) -> bool:
	if _at_far():
		return false  # [v6pace] at a far station: nothing to take home to
	if (_haulers() > 0 and not _feed_recycler() is Vector3) or p.carried.size() >= p.carry_cap():
		return false
	var loose: JunkCube = _nearest_loose(p)
	if loose == null:
		return false
	_set_task("pickup")
	if _task_t > 30.0:
		# [g11] A bale E does not pick up (it lay in the workbench's reach: the prompt there is "Open
		# the workbench"): the bot pressed E at it for 88 bot minutes of a soak and nothing else.
		# Leave that bale, and say so: a player cannot pick it up from there either.
		print("[bot-trap] pickup: E never took the bale at %s (prompt '%s'); left lying" % [str(loose.global_position.snapped(Vector3.ONE * 0.1)), str(world.call("interact_prompt", p)) if world.has_method("interact_prompt") else "?"])
		_no_pickup[loose.get_instance_id()] = true
		_set_task("")
		return false
	var dist: float = _go(p, loose.global_position, 0.9)
	if dist < 1.5 and _cooldown <= 0.0:
		_interact = true
		_cooldown = 0.4
	return true


# --- Garden --------------------------------------------------------------------------

func _land(h: int) -> bool:
	return world.field.hex_hub[h] == 0 and not world.field.is_water(h)


func _hex_planted(g: Garden, h: int) -> Vector2i:
	if g.sparse and world.field.is_clean(h):
		g.ensure_hex(h)  # [v3clear] the globe's garden makes a clean cell's slots on demand
	var planted: int = 0
	var ids: PackedInt32Array = g.hex_slots.get(h, PackedInt32Array())
	var total: int = 0
	for s: int in ids:
		if g.slot_species[s] >= 0:
			planted += 1
			total += 1
		elif g.plantable(s):
			total += 1  # [beat] frontier rules (cold, flood): only slots that can take a seed
	return Vector2i(planted, total)


## The hex to plant: keep filling the one already started, else the clean hex nearest the base.
func _pick_plant_hex(g: Garden) -> int:
	if _plant_hex >= 0:
		var pc0: Vector2i = _hex_planted(g, _plant_hex)
		if pc0.x < pc0.y:
			return _plant_hex
	var best: int = -1
	var best_s: float = INF
	var pad: Array[int] = AutoplayCampaign.pad_hexes(world)
	for h: int in _hexes():
		if not _land(h) or not world.field.is_clean(h):
			continue
		var pc: Vector2i = _hex_planted(g, h)
		if pc.y == 0 or pc.x >= pc.y:
			continue
		var s: float = world.field.hex_center(h).length() - (100.0 if pc.x > 0 else 0.0) - (500.0 if h in pad else 0.0)
		if s < best_s:
			best_s = s
			best = h
	_plant_hex = best
	return best


func _drips() -> int:
	if world.fleet == null:
		return 0
	var n: int = world.fleet.count("drip")
	for r: Robot in world.fleet.robots():
		if r.type_id == "multibot" and r.job == "water":
			n += 1
	return n


## Thirstiest planted slot Patch should water (none once Drips cover the garden).
func _thirsty_slot(g: Garden, p: Patch) -> int:
	var drips: int = _drips()
	var best: int = -1
	var best_score: float = INF
	var dry: int = 0
	var planted: int = 0
	var limit: float = 25.0 if drips == 0 else 0.0
	for s: int in g.slot_species.size():
		if g.slot_species[s] < 0:
			continue
		planted += 1
		var w: float = g.slot_water[s]
		if w <= 0.0:
			dry += 1
		if w > limit:
			continue
		var sc: float = w * 2.0 + g.slot_pos[s].distance_to(p.global_position)
		if sc < best_score:
			best_score = sc
			best = s
	@warning_ignore("integer_division")
	if drips > 0 and (_pick_focus(p) >= 0 or dry < maxi(4, planted / 5)):
		return -1  # the Drips have it in hand (Patch keeps cleaning while there is junk)
	return best


func _do_garden(p: Patch) -> bool:
	if _at_far():
		return false  # [v6pace] at a far station: nothing to take home to
	var g: Garden = world.garden
	if g == null or not g.unlocked():
		return false
	if _parts_short():
		return false  # [v6pace] the card says "Dig up parts and salvage junk": a player goes scooping (a run watered 25 min with the card stuck on Parts)
	var cap: float = p.water_cap()
	# Refill the can at the base barrel (anywhere in the hub hex).
	if _refilling:
		if p.water >= cap - 0.5:
			_refilling = false
		else:
			_set_task("refill")
			if DevHooks.has("bot-debug") and _task_t > 20.0 and int(_task_t * 10.0) % 100 == 0:  # [v5play]
				var hh: int = world.field.hex_at(p.global_position)
				print("[bot-refill] %.0f s: water %.1f / %.1f at hex %d hub flag %d local %s" % [_task_t, p.water, cap, hh, world.field.hex_hub[hh] if hh >= 0 else -1, str(_local_m(p.global_position))])
			_go(p, _water_at(), 2.5)  # [v5play] the can fills anywhere in the hub hex: no need to bump the bench
			return true
	if _water_target >= 0 and (g.slot_species[_water_target] < 0 or g.slot_water[_water_target] > 50.0):
		_water_target = -1
	if _water_target < 0:
		_water_target = _thirsty_slot(g, p)
	if _water_target >= 0:
		if p.water < 1.5:
			_refilling = true
			return true
		_set_task("water")
		p.set_tool(Patch.Tool.WATER)
		var d: float = _go(p, g.slot_pos[_water_target], 1.0)
		if d < 1.8:
			_scoop = true
			_move = Vector3.ZERO
		if _task_t > 30.0:
			_water_target = -1
			_task_t = 0.0
		return true
	if GameState.get_currency("seeds").to_float() >= 1.0:
		var fs8: FirstSeed = world.get("first_seed") as FirstSeed  # [v8seed] the first seed goes where the card says: a greenhouse bed
		if fs8 and int(GameState.stats.get("plants_planted", 0)) == 0 and not fs8.bed_slots.is_empty():
			var bs: int = fs8.bed_slots[0]
			if g.slot_species[bs] < 0 and not _ignore_piece.has(-10 - bs):
				_set_task("plant")
				p.set_tool(Patch.Tool.PLANT)
				var db: float = _go(p, g.slot_pos[bs], 0.9)
				if db < 1.6:
					_scoop = true
					_move = Vector3.ZERO
				if _task_t > 25.0:  # can't get there: plant on a clean hex as before
					_ignore_piece[-10 - bs] = true
					_task_t = 0.0
				return true
		var h: int = _pick_plant_hex(g)
		if h >= 0:
			var best: int = -1
			var best_d: float = INF
			for s: int in g.hex_slots[h]:
				if g.slot_species[s] >= 0 or _ignore_piece.has(-10 - s) or not g.plantable(s):
					continue
				var d2: float = g.slot_pos[s].distance_to(p.global_position)
				if d2 < best_d:
					best_d = d2
					best = s
			if best >= 0:
				_set_task("plant")
				p.set_tool(Patch.Tool.PLANT)
				var dd: float = _go(p, g.slot_pos[best], 0.9)
				if dd < 1.6:
					_scoop = true
					_move = Vector3.ZERO
				if _task_t > 15.0:
					_ignore_piece[-10 - best] = true
					_task_t = 0.0
				return true
	return false


# --- Cleaning --------------------------------------------------------------------------

## The unfinished hex to work: keep the current one until it flips; else the started or nearest one.
func _pick_focus(p: Patch) -> int:
	var f: HexField = world.field
	if _focus_hex >= 0 and not f.is_clean(_focus_hex) and not _skip_hex.has(_focus_hex):
		return _focus_hex
	var best: int = -1
	var best_s: float = INF
	for h: int in _hexes():
		if not _land(h) or f.is_clean(h) or _skip_hex.has(h) or f.locked.has(h):
			continue
		var c: Vector3 = f.hex_center(h)
		var s: float = c.length() + 0.6 * c.distance_to(p.global_position) - 25.0 * f.removed_fraction(h)
		if s < best_s:
			best_s = s
			best = h
	if best < 0 and not _skip_hex.is_empty():
		for k: Variant in _skip_hex.keys():
			if int(k) >= 0:
				_skip_hex.erase(k)
	_focus_hex = best
	return best


func _do_clean(p: Patch) -> void:
	if p.tool != Patch.Tool.SCOOP:
		p.set_tool(Patch.Tool.SCOOP)
	var cap: float = p.capacity()
	if p.compartment.ratio(cap) >= 0.9 and p.compartment.pending <= 0.0:
		_cube = Pace.baler_unlocked()  # [pace] no Baler: _do_dump empties the chest at the bin
		return
	if Pace.press_ready(p, world.field):  # [orbC] nothing near fits: press now, don't wait under 90% forever
		_cube = true
		return
	if p.compartment.fill + p.compartment.pending >= cap * 0.9:
		return  # wait for in-flight pieces to land
	var field: HexField = world.field
	var h: int = _pick_focus(p)
	if h < 0 and _thaw_ice(p):
		return
	if h < 0:
		_set_task("idle")
		if not p.compartment.is_empty() and Pace.baler_unlocked():  # [pace]
			_cube = true
		elif p.global_position.distance_to(_water_at()) > 4.0:
			_go(p, _water_at(), 1.0)
		return
	_set_task("clean")
	if _target_piece < 0 or field.piece_alive[_target_piece] == 0 or field.piece_hex[_target_piece] != h:
		_target_piece = _nearest_piece_in(p, h)
		_stall_check_t = 0.0
	if _target_piece < 0:
		if DevHooks.has("bot-debug") and _at_far():  # [v6pace] what is left in a cell the bot gives up on
			var alive: int = 0
			var heavy: int = 0
			var ign: int = 0
			for pid: int in field.hex_pieces[h]:
				if field.piece_alive[pid] == 0:
					continue
				alive += 1
				if _ignore_piece.has(pid):
					ign += 1
				elif not Pace.can_lift(field, pid):
					heavy += 1
			print("[bot-skip] %.1f min  cell %d  removed %.2f  alive %d  too heavy %d  given up (out of reach) %d" % [_now() / 60.0, h, field.removed_fraction(h), alive, heavy, ign])
		_skip_hex[h] = true
		_focus_hex = -1
		return
	var tp: Vector3 = field.piece_pos[_target_piece]
	var dist2: float = _go(p, tp, 0.8)
	if dist2 < p.stat("scoop_reach") + 0.5:
		_scoop = true
		_move *= 0.6
	# Unstick: if not moving for a while, give up on this piece.
	if p.global_position.distance_to(_last_pos) < 0.02 and dist2 > 1.2:
		_stuck_timer += _dt
		if _stuck_timer > 1.5:
			_ignore_piece[_target_piece] = true
			_target_piece = -1
			_stuck_timer = 0.0
	else:
		_stuck_timer = 0.0
	# The same piece for a long time without it disappearing: skip it.
	_stall_check_t += _dt
	if _stall_check_t > 15.0 and _target_piece >= 0:
		_ignore_piece[_target_piece] = true
		_target_piece = -1
		_stall_check_t = 0.0
	_last_pos = p.global_position


## [beat] Frozen Port: nothing loose left to clean, so stand at the nearest iced hex and hold the
## beam on it (it thaws; heaters do the rest).
func _thaw_ice(p: Patch) -> bool:
	var f: HexField = world.field
	var best: int = -1
	var best_d: float = INF
	for h: Variant in f.locked:
		var d: float = f.hex_center(int(h)).distance_to(p.global_position)
		if d < best_d:
			best_d = d
			best = int(h)
	if best < 0:
		return false
	_set_task("thaw")
	var c: Vector3 = f.hex_center(best)
	var to_c: Vector3 = c - p.global_position
	to_c.y = 0.0
	if to_c.length() > f.hex_size * 0.6:
		_go(p, c, f.hex_size * 0.5)
	else:
		_move = to_c.normalized() * 0.05
	_scoop = true
	return true


func _nearest_piece_in(p: Patch, h: int) -> int:
	var field: HexField = world.field
	var best: int = -1
	var best_d: float = INF
	for pid: int in field.hex_pieces[h]:
		if field.piece_alive[pid] == 0 or _ignore_piece.has(pid) or not Pace.can_lift(field, pid):  # [pace] Lift Strength
			continue
		var d: float = field.piece_pos[pid].distance_squared_to(p.global_position)
		if d < best_d:
			best_d = d
			best = pid
	return best


var _no_pickup: Dictionary = {}  # [g11] bales E did not pick up (instance id)


func _nearest_loose(p: Patch) -> JunkCube:
	var best: JunkCube = null
	var best_d: float = 14.0
	for n: Node in p.get_tree().get_nodes_in_group("junk_cube"):
		var c: JunkCube = n
		if c.carried or c.claimed or Stations.on_feeder(c) or _no_pickup.has(c.get_instance_id()):
			continue
		if world.depot.pad_contains(c.global_position):
			continue
		var d: float = c.global_position.distance_to(p.global_position)
		if d < best_d:
			best_d = d
			best = c
	return best


# --- Management (the workbench, Command view, research) ----------------------------------

var _card_seen: String = ""


## [v6pace] The pacing log: one `[card]` line each time the objective card moves to a new step.
func _log_card(d: Dictionary) -> void:
	var id: String = str(d.get("id", ""))
	if id == _card_seen or id == "":
		return
	_card_seen = id
	var c: Dictionary = _card_cost()
	print("[card] %.1f min  %s  \"%s\"%s  cubes=%.0f earned=%.0f  %s" % [_now() / 60.0, id, str(d.get("text", "")),
		("  price %s" % str(c)) if not c.is_empty() else "", GameState.get_currency("cubes").to_float(),
		BigNum.from_serialized(GameState.stats.get("cubes_earned_total", [0.0, 0])).to_float(), _planet_line()])


## [v6pace] "planet 3.2% hubs 1 hexes 24 plants 12 base 2": the HUD's planet %, the hubs that count
## for it, and the garden, for the pacing table.
func _planet_line() -> String:
	var os_: OrbitSites = OrbitSites.of(world)
	var pct: float = os_.planet_fraction() * 100.0 if os_ else -1.0
	var hubs: int = 1
	if os_ and os_.sm:
		hubs = 0
		for b: int in os_.sm.built:
			hubs += 1 if b != 0 else 0
	return "planet %.1f%% hubs %d hexes %d plants %d base %d income %.0f/min robots %d" % [pct, hubs, int(world.field.cleaned_count),
		int(GameState.stats.get("plants_planted", 0)), int(GameState.world.get("hub_level", 1)), GameState.income_rate() * 60.0,
		int(world.fleet.robot_total()) if world.get("fleet") != null else 0]


var _hop_state: int = 0  # 0 home, 1 flying out, 2 at the far hub, 3 flying back, [journey] 4 walking out, 5 at the far hub saving for the rocket
var _hop_t: float = 0.0
var _exit_done: bool = false
var _hop_to: int = -1
var _walk_path: Array[Vector3] = []  # [journey] a way round, as WalkJourney finds one when the bot snags
var _walk_best: float = INF
var _walk_still_t: float = 0.0
var _walk_snags: int = 0
var _far_picked_up: bool = false
var _price_trip: bool = false
var _price_wait: float = 0.0
var _far_wait: float = 0.0


func _far_restored(os_: OrbitSites) -> int:
	var n: int = 0
	for i: int in range(1, os_.sm.built.size()):
		n += 1 if os_.sm.built[i] != 0 else 0
	return n


## The sleeping base the card names as the next stop of a "clean the planet" goal, or -1.
func _side_stop(ob: Objectives, os_: OrbitSites) -> int:
	if ob == null or os_.sm.planet_id == "verdance":
		return -1
	var named: String = str(ob.current().get("_survey_stop", ""))
	for i: int in range(1, os_.sm.built.size() if named != "" else 0):
		if os_.sm.built[i] == 0 and os_.site_name(i) == named:
			return i
	return -1


## Follow the west-bank beam around the river. Its next waypoint need not be
## the controls, so only press where the player would get the repair prompt.
func _repair_wend(p: Patch, os_: OrbitSites, card: Dictionary) -> bool:
	if not Bellford.crossing_due() or Bellford.bridge_fixed():
		return false
	var town := Bellford.inst
	if town.so != os_.so or town.so.w != world or not town._registered or not town._can_repair():
		return false  # short of Parts: leave the normal gathering round in charge
	var anchor := town.bridge.repair_anchor
	if not is_instance_valid(anchor) or not anchor.is_inside_tree():
		return false
	if p._cubing > 0.0 or p.cine_hold:
		return true
	_set_task("wend_repair")
	_focus_hex = -1
	_target_piece = -1
	if Bellford.at_repair_controls(p):
		_escape_t = 0.0
		if _cooldown <= 0.0:
			_interact = true
			_cooldown = 1.0
		return true
	var target: Variant = town.crossing_target(card, p.global_position).get("pos")
	if not target is Vector3:
		return false
	_trail_go(p, os_, target, 0.4)
	return true


## [v6pace] The arc's steps past the base levels, as the card asks for them: the rocket hop to a
## second hub (and back: the bot's yard is the start hub), the planet's drive, the launch onward.
## Returns true while the bot should stand still (in flight, or looking round the far hub).
func _arc(p: Patch) -> bool:
	var os_: OrbitSites = OrbitSites.of(world)
	if os_ == null or os_.sm == null or _exit_done:
		return _exit_done
	if os_.hop.flying or world.get("launching") == true:
		return true
	if not _far_picked_up and os_.purpose != null:  # a save made at a far base: carry on with that base
		_far_wait += _dt
		var here: int = os_.purpose.site  # known a moment after the load
		_far_picked_up = here > 0 or _hop_state != 0 or _far_wait > 20.0
		if _hop_state == 0 and here > 0 and os_.sm.built[here] == 0:
			_hop_state = 2
			_hop_to = here
			_hop_t = _now()
			print("[arc] %.1f min  carries on at site %d" % [_now() / 60.0, here])
	var ob: Objectives = world.get("objectives") as Objectives
	var d: Dictionary = ob.current() if ob else {}
	if _hop_state == 0 and d.get("id") == "wend_repair":
		_bench_trip = false
		return _repair_wend(p, os_, d)
	if _hop_state == 0 and _do_job(p, os_, d):
		return true
	match _hop_state:
		4:  # [journey] the walk to the second base (the card's beam), as a player follows it
			if os_.purpose != null and os_.purpose.site == _hop_to:
				_hop_state = 2
				print("[arc] %.1f min  landed at site %d (walked %.1f min)" % [_now() / 60.0, _hop_to, (_now() - _hop_t) / 60.0])
				_mark("landed_%d_s" % (_far_restored(os_) + 2))
				_hop_t = _now()
				return true
			_set_task("walk_base")
			var pad4: Vector3 = os_.sm.pad_xf(_hop_to).origin
			var left4: float = OrbitUp.ground_dist(p.global_position, pad4)
			if left4 < _walk_best - 0.3:
				_walk_best = left4
				_walk_still_t = _now()
			elif _walk_still_t <= 0.0:
				_walk_still_t = _now()
			var so4: SliceOrbit = world.get("orbit") as SliceOrbit
			if _now() - _walk_still_t > 3.0 and so4 != null:  # snagged on a fence or a building: look round for the way, as a player does
				_walk_still_t = _now()
				_walk_snags += 1
				_walk_path = WalkJourney._plan_path(so4, p, pad4)
				if _walk_snags % 5 == 0:
					print("[arc] %.1f min  walk snag %d at %.0f m left (%s)" % [_now() / 60.0, _walk_snags, left4, "way round" if not _walk_path.is_empty() else "no way round"])
			while not _walk_path.is_empty() and _walk_path[0].distance_to(p.global_position) < 0.8:
				_walk_path.pop_front()
			if not _walk_path.is_empty():
				_go_raw(p, _walk_path[0], 0.3)
			else:
				_go(p, pad4, 3.0)
			return true
		5:  # [journey] the first rocket, built on this base's pad once it can be paid; then home by it
			var fy5: FarYard = FarYard.of(world)
			if Hub.rocket_built():
				if ShuttleBuild.building or _now() - _hop_t < 2.0:
					return true
				print("[arc] %.1f min  flying home from site %d" % [_now() / 60.0, _hop_to])
				_hop_state = 3
				_hop_t = _now()
				os_.hop_to(0)
				return true
			var spot: Variant = fy5.spot_point(_hop_to, FarYard.ROCKET) if fy5 else null
			if spot is Vector3 and FarYard.rocket_wanted(os_.sm.planet_id, _hop_to) and GameState.can_afford_all(YardBuilds.def("shuttle").get("cost", {})):
				if p.global_position.distance_to(spot) > 2.5 and _task_t < 60.0:
					_set_task("far_build")
					_go(p, spot, 1.0)
					return true
				if fy5.build_rocket(_hop_to):
					_event("build", {"id": "shuttle"})
					_mark("shuttle_s")
					print("[arc] %.1f min  rocket built on site %d's pad  %s  cubes=%.0f" % [_now() / 60.0, _hop_to, _planet_line(), GameState.get_currency("cubes").to_float()])
					_hop_t = _now()
				return true
			_far_focus(p, os_)  # earn its price here: clean this base's ground
			if _focus_hex >= 0 and world.field.hex_center(_focus_hex).distance_to(p.global_position) > 12.0:
				_set_task("far_walk")
				_go(p, world.field.hex_center(_focus_hex), 3.0)
				return true
			return false
		1:
			if _now() - _hop_t < 3.0:
				return true
			_hop_state = 2
			_hop_t = _now()
			print("[arc] %.1f min  landed at site %d" % [_now() / 60.0, _hop_to])
			if not _crew_trip:
				_mark("landed_%d_s" % (_far_restored(os_) + 2))  # [v7play] --stop-at=landed_N_s: at a far hub, not woken yet
			return true
		2 when _crew_trip:
			return _man_base(p, os_)
		2:
			# [v6pace] The station's own chain (v6hubs: clean N hexes here, repair an outpost, wake the
			# landmark), done the way a player does it, so the time per station is measured. Capped at
			# --far-chain-max game seconds (default 2700; a stuck chain is logged and woken anyway).
			# --far-dwell=S keeps the old stand-in: wait S seconds and wake.
			if _price_trip:  # out for the next base's price, not for this base's chain
				if _now() - _hop_t > 1500.0 or Hub.can_pay(Hub.far_cost(_far_restored(os_))):
					print("[arc] %.1f min  has the next base's price  parts=%.0f" % [_now() / 60.0, GameState.get_currency("parts").to_float()])
					_price_trip = false
					_hop_state = 3
					_hop_t = _now()
					os_.hop_to(0)
					return true
				return _far_work(p, os_)
			if DevHooks.has("far-dwell"):
				if _now() - _hop_t < DevHooks.get_f("far-dwell", 240.0):
					return true
			elif os_.purpose != null and _now() - _hop_t < DevHooks.get_f("far-chain-max", 2700.0):
				var stp: String = str(os_.purpose.current_step(_hop_to).get("do", ""))
				if stp == "clean":
					_set_far_step("clean")
					_far_focus(p, os_)  # the station counts only its own region's land, not its town ground
					if _focus_hex >= 0:
						# No progress on this cell for a minute (a wall, a lake, pieces out of reach): another one.
						var rf: float = world.field.removed_fraction(_focus_hex)
						if _focus_hex != _far_prog_hex or rf > _far_prog_rf + 0.02:
							_far_prog_hex = _focus_hex
							_far_prog_rf = rf
							_far_prog_t = _now()
						elif _now() - _far_prog_t > 60.0:
							_far_given_up[_focus_hex] = true
							_focus_hex = -1
							return true
					if _focus_hex >= 0 and world.field.hex_center(_focus_hex).distance_to(p.global_position) > 12.0:
						_set_task("far_walk")  # its pieces only load near Lumi: walk over first
						_go(p, world.field.hex_center(_focus_hex), 3.0)
						return true
					if DevHooks.has("bot-debug") and int(_now()) % 30 == 0:
						var cs_: Dictionary = os_.purpose.current_step(_hop_to)
						print("[bot-far] %.1f min  clean %d / %d  focus %d removed %.2f  skip %d  task %s  dist %.1f" % [_now() / 60.0, int(cs_.get("have", 0)), int(cs_.get("need", 0)), _focus_hex,
							world.field.removed_fraction(_focus_hex) if _focus_hex >= 0 else -1.0, _skip_hex.size(), _task, world.field.hex_center(_focus_hex).distance_to(p.global_position) if _focus_hex >= 0 else -1.0])
					return false  # play here: clean those hexes (bales stay where they are pressed)
				if stp == "outposts":
					_set_far_step("outposts")
					return _do_far_outpost(p)
				if stp == "job":
					_set_far_step("job")
					return _do_far_job(p, os_.purpose)
				if stp == "build":  # [v10base] the base's marked build spot: walk there, pay, build
					_set_far_step("build")
					var fy: FarYard = FarYard.of(world)
					var bid: String = str(os_.purpose.current_step(_hop_to).get("id", "bench"))
					var bt: Variant = fy.spot_point(_hop_to, bid) if fy else null
					if fy and bid == FarYard.BIN and not bt is Vector3:
						return true  # the yard is still being laid out
					if bt is Vector3 and GameState.can_afford_all(FarYard.cost(os_.purpose.planet, bid)):
						if p.global_position.distance_to(bt) > 2.0 and _task_t < 60.0:
							_set_task("far_build")
							_go(p, bt, 1.0)
							return true
						fy.build(_hop_to, bid)
						return true
					return _far_work(p, os_)  # earn its price here
				if stp == "robot":  # the base's first robot: walk to its Bot Bay, pay, build
					_set_far_step("robot")
					var bay: BotBay = BotBay.of(world, str(_hop_to))
					var fl: Fleet = world.get("fleet") as Fleet
					var order: Dictionary = (fl as SphereFleet).bay_orders().get(str(_hop_to), {}) if fl is SphereFleet else {}
					if not order.is_empty() and float(order["left"]) > 0.0:
						return _far_work(p, os_)  # paid: clean here while the Bay builds it
					var rid: String = str(order.get("type", os_.purpose.current_step(_hop_to).get("kind", "")))
					for r: String in Economy.robot_order if rid == "" else []:
						if Research.robot_unlocked(r):
							rid = r
							break
					if bay != null and fl != null and rid != "" and (not order.is_empty() or fl.build_block_reason(rid) == ""):
						if p.global_position.distance_to(bay.stand_point()) > 2.5 and _task_t < 60.0:
							_set_task("far_robot")
							_go(p, bay.stand_point(), 1.0)
							return true
						return hire(fl, bay, rid)
					return _far_work(p, os_)  # earn its price here
				if stp == "wake":
					_set_far_step("wake")
					# [playtest] Earn the wake's price here first, as for a build: a wake it couldn't pay
					# failed and the bot went on as if woken (at Garden Row: on to the rocket step, which
					# only comes after the wake, so it cleaned there for the rest of the run).
					if not HubPlan.at_limit(os_.purpose.planet) and not GameState.can_afford_all(HubPlan.wake_cost(os_.purpose.planet)):
						return _far_work(p, os_)
					var lm: Dictionary = os_.purpose.landmark(_hop_to)
					if not lm.is_empty() and p.global_position.distance_to(lm["pos"]) > 9.0 and _task_t < 60.0:
						_set_task("landmark")
						_go(p, lm["pos"], 2.0)
						return true
			elif os_.purpose != null and not HubPlan.woken(_hop_to):
				print("[arc] %.1f min  station %d chain not done in time (step %s): woken anyway" % [_now() / 60.0, _hop_to, str(os_.purpose.current_step(_hop_to).get("do", ""))])
			var n0: int = _far_restored(os_)
			var ok: bool = false
			if os_.purpose != null:
				ok = os_.purpose.wake(_hop_to)
			elif _hop_to > 0 and os_.sm.built[_hop_to] == 0 and Hub.pay(Hub.far_cost(n0)):
				os_.sm.set_level(_hop_to, Hub.far_level())
				os_.sm.set_built(_hop_to)
				ok = true
			if ok:
				_progress()
				_mark("hub_%d_s" % (n0 + 2))
			print("[arc] %.1f min  station chain %s" % [_now() / 60.0, _far_steps_line()])
			_far_steps = {}
			print("[arc] %.1f min  hub %d %s (site %d)  x%.1f sales  %s  cubes=%.0f earned=%.0f" % [_now() / 60.0, n0 + 2, "restored" if ok else "NOT restored", _hop_to, Hub.trade_mult(), _planet_line(),
				GameState.get_currency("cubes").to_float(), BigNum.from_serialized(GameState.stats.get("cubes_earned_total", [0.0, 0])).to_float()])
			if not Hub.rocket_built() and FarYard.rocket_base(os_.sm.planet_id) == _hop_to:  # [journey] no rocket yet: it is built here
				_hop_state = 5
				_hop_t = _now()
				return true
			_hop_state = 3
			_hop_t = _now()
			os_.hop_to(0)
			return true
		3:
			if _now() - _hop_t < 3.0:
				return true
			_hop_state = 0
			# [v10base] The station's last cell (an outpost's, cleaned to 90%) is not "clean": kept as the
			# focus, the bot walked from base 1's yard at a piece 1.7 km away and into the Bot Bay.
			_focus_hex = -1
			_target_piece = -1
			print("[arc] %.1f min  back at the start hub" % (_now() / 60.0))
			return false
	if d.get("at", "") == "tower" and (os_.purpose.site == 0 or os_.purpose.site < 0 and OrbitUp.ground_dist(p.global_position, os_.sm.pad_xf(0).origin) < JOB_WALK_M):  # a card step done with E at the home signal tower
		var mast: Node3D = world.get_node_or_null("SignalTower") as Node3D
		if mast != null and p_ok(p) and p.carried.is_empty():
			_set_task("tower")
			if _go(p, mast.global_position, 1.4) < 2.1 and _cooldown <= 0.0:
				_interact = true
				_cooldown = 1.0
			return true
	if d.has("_ending") and Homeward.ending_open() and p_ok(p):
		# [playtest] "Go home": walk to the card's beam (the home base's signal tower) and wait there, as a
		# player does; the finale starts once Lumi is within HomewardDirector.HOME_R of it. The bench
		# and the bin are 18-23 m from the tower: the bot's own rounds never brought it close enough.
		var es: Variant = HomewardDirector.ending_spot(world)
		if es is Vector3 and os_.purpose.site == 0:
			if OrbitUp.ground_dist(p.global_position, es) > HomewardDirector.HOME_R * 0.5:
				_set_task("go_home")
				_go(p, es, 2.0)
			return true
	# The next hub: once the rocket stands on the pad and the restore is paid for. The card's own
	# price comes first unless the hub is the cheaper of the two (a player takes the near win).
	var nf: int = _far_restored(os_)
	var fc: Dictionary = Hub.far_cost(nf)
	var cc: Dictionary = _card_cost()
	var arc_turn: bool = _saving_arc  # the card asks for a hub or a rocket tier (_card_cost -> _arc_cost)
	var ck: String = _card_key()
	var want_hub: bool = ck in HUB_KEYS
	if os_.rocket_unlocked() and (ck == "rocket_tier" or (want_hub and nf + 2 > RocketTiers.hub_limit())):
		# The rocket's next tier (it reaches the next hub).
		if _at_base(p) and RocketTiers.blocker() == "" and RocketTiers.upgrade():
			_progress()
			_mark("rocket_tier_%d_s" % RocketTiers.tier())
			print("[arc] %.1f min  rocket Mk %d  %s  cubes=%.0f earned=%.0f" % [_now() / 60.0, RocketTiers.tier(), _planet_line(),
				GameState.get_currency("cubes").to_float(), BigNum.from_serialized(GameState.stats.get("cubes_earned_total", [0.0, 0])).to_float()])
		return false
	if ob and ob.walking(d) and _hop_state == 0:  # [journey] the card says walk: off to that base on foot
		_hop_to = ob.plan_site(int(d.get("walk_to", 2)))
		if _hop_to > 0:
			_hop_state = 4
			_walk_best = INF
			_walk_still_t = 0.0
			_walk_path.clear()
			_hop_t = _now()
			_focus_hex = -1
			_target_piece = -1
			print("[arc] %.1f min  walking to site %d (%.0f m)" % [_now() / 60.0, _hop_to, ob.walk_left_m(d)])
			return true
	if not want_hub and os_.sm.planet_id != "verdance" and _hop_state == 0 and not ShuttleBuild.building and os_.rocket_unlocked() and _at_base(p) and not _card_at_home():
		var idle: int = _base_without_crew(os_)
		if idle > 0:
			_crew_trip = true
			_hop_state = 1
			_hop_t = _now()
			_hop_to = idle
			_focus_hex = -1
			_event("launch", {"to": idle, "why": "home is clean, this base has no crew"})
			os_.hop_to(idle)
			return true
	# Paid for and nothing in his hands: walk home and fly. A round between two heaps just outside the
	# yard kept him from the pad for an hour on Ochre, with ten times the price in his pocket.
	if want_hub and arc_turn and _hop_state == 0 and os_.rocket_unlocked() and not ShuttleBuild.building and p_ok(p) \
			and not _at_base(p) and Hub.can_pay(fc) and nf + 2 <= RocketTiers.hub_limit():
		# Ninety seconds at most, then two minutes of the usual round, which knows ways out of corners.
		if _now() - _fly_home_t > 210.0:
			_fly_home_t = _now()
		if _now() - _fly_home_t < 90.0:
			_set_task("fly_home")
			_go(p, _bench_at(), 2.0)
			return true
	if want_hub and os_.rocket_unlocked() and not ShuttleBuild.building and p_ok(p) and _at_base(p) and Hub.can_pay(fc) \
			and arc_turn:  # [v10pace] not while the shuttle is still going up on the pad (a player's E is off then)
		var to: int = HubPlan.next_site(os_.sm.planet_id) if os_.purpose != null else -1
		if to < 0:
			for e: Dictionary in os_.destinations():
				if os_.sm.built[int(e["site"])] == 0:
					to = int(e["site"])
					break
		if to > 0:
			_hop_state = 1
			_hop_t = _now()
			_hop_to = to
			_event("launch", {"to": _hop_to})
			os_.hop_to(_hop_to)
			_mark.call_deferred("hop_%d_s" % (nf + 2))  # [v7play] --stop-at=hop_N_s: save and quit mid-flight
			return true
	# The card's NEXT STOP is a base that still sleeps (a side base near the end of a planet): fly there and wake it, as the card asks.
	var stop: int = _side_stop(ob, os_)
	if stop > 0 and not want_hub and _hop_state == 0 and os_.rocket_unlocked() and not ShuttleBuild.building and Hub.can_pay(fc):
		if not _at_base(p):
			_go(p, os_.sm.pad_xf(0).origin, 3.0)
			return true
		_hop_state = 1
		_hop_t = _now()
		_hop_to = stop
		_focus_hex = -1
		print("[arc] %.1f min  off to site %d, the card's next stop  %s" % [_now() / 60.0, stop, _planet_line()])
		os_.hop_to(stop)
		return true
	# Nothing left to clean at home and the next base's price still short (mostly Parts, which Lumi finds in
	# the trash): off to the newest base, whose ground is still full of it.
	_price_wait = _price_wait + _dt if want_hub and _task == "idle" and not Hub.can_pay(fc) else 0.0
	if _price_wait > 20.0 and _hop_state == 0 and os_.rocket_unlocked() and not ShuttleBuild.building:
		var dirty: int = 0
		for e: Dictionary in HubPlan.entries(os_.sm.planet_id):
			if int(e["site"]) > 0 and os_.sm.built[int(e["site"])] != 0:
				dirty = int(e["site"])
		if dirty > 0:
			if not _at_base(p):
				_go(p, os_.sm.pad_xf(0).origin, 3.0)
				return true
			_price_wait = 0.0
			_price_trip = true
			_hop_state = 1
			_hop_t = _now()
			_hop_to = dirty
			_focus_hex = -1
			print("[arc] %.1f min  home is clean: off to site %d for the next base's price  parts=%.0f" % [_now() / 60.0, dirty, GameState.get_currency("parts").to_float()])
			os_.hop_to(dirty)
			return true
	if str(d.get("key", "")) == "drive_tier" and Homeward.drive() < int(d.get("target", 5)) and Homeward.drive_blocker(false) == "":
		if Homeward.buy_drive(false):
			HomewardDirector.on_drive_built(world)
			_mark("drive_%d_s" % Homeward.drive())
			print("[arc] %.1f min  built the Mk V drive  %s" % [_now() / 60.0, _planet_line()])
	if Homeward.ends_here() and GameState.flags.get(ToBeContinued.seen_flag(), false) and not DevHooks.has("past-exit"):
		# [end] The game ends on this planet (data/homeward.json "open"): the finale has played and the
		# end card is closed. That is the end of the pacing run; free play follows.
		if not _report.has("ending_s"):
			_mark("ending_s")
		if _now() - float(_report.get("ending_s", _now())) > 60.0:
			print("[arc] %.1f min  the ending played: Verdance is home  %s" % [_now() / 60.0, _planet_line()])
			_stopping = true
			_stop_run("ending played (one planet)")
			return true
	if str(d.get("key", "")) == "planets_landed" and Homeward.drive() >= 5 and SystemMap.launch_blocker(world, 1) != "" and not DevHooks.has("past-exit"):
		# [v6pace] The drive is the planet's leave point. If the launch itself stays blocked (the next
		# planet's reach, the rocket's state), say why and end the pacing run with its report.
		if _now() - float(_report.get("drive_5_s", _now())) > 120.0:
			print("[arc] %.1f min  launch blocked after the drive: %s" % [_now() / 60.0, SystemMap.launch_blocker(world, 1)])
			_stopping = true
			_stop_run("drive-built")
			return true
	if str(d.get("key", "")) == "planets_landed" and Homeward.drive() >= 5 and SystemMap.launch_blocker(world, 1) == "":
		_exit_done = true
		_mark("planet_exit_s")
		print("[arc] %.1f min  PLANET EXIT: launch onward  %s  earned=%.0f" % [_now() / 60.0, _planet_line(),
			BigNum.from_serialized(GameState.stats.get("cubes_earned_total", [0.0, 0])).to_float()])
		if not DevHooks.has("past-exit"):  # the pacing run ends where the planet's arc ends
			_stopping = true
			_stop_run("planet-exit")
		else:
			HomewardDirector.launch_planet(world, 1)
		return true
	return false


func _manage(p: Patch) -> void:
	var ob := world.get("objectives") as Objectives
	var card: Dictionary = ob.current() if ob else {}
	_log_card(card)
	_paint_zones()
	_campaign(p)
	if world.get("hub") != null and int(world.hub.level) != _hub_level_seen:
		_hub_level_seen = int(world.hub.level)
		_mark("base_%d_s" % _hub_level_seen)
		_progress()
		_event("base", {"level": _hub_level_seen})
	if Homeward.beat_done(StoryArc.exit_beat(0)):  # [v7play] --stop-at=exit_beat_s: just after the exit beat
		_mark("exit_beat_s")
	# The base can spend the last Parts on an upgrade before the walk starts.
	if card.get("id") == "wend_repair":
		return
	var want: Dictionary = _shopping_list()
	if not _at_base(p):
		# Head back when something worth the walk is affordable.
		if want.get("trip", false) and _now() - _last_bench_t > 20.0:
			_bench_trip = true
		return
	_last_bench_t = _now()
	var cp: Camp = Camp.of(world)  # [v3clear] at the bench a person repairs it first (the checklist's step 1)
	if cp and not Camp.bench_ok():
		cp.repair_now()
	_shop(want)


## [beat] The whole-game layer: frontier chores and rocket trips (tools/autoplay_campaign.gd).
func _campaign(_p: Patch) -> void:
	if world.get("launching") == true:
		return
	var kid: String = AutoplayCampaign.frontier_kid(world)
	if kid != "":
		_mark("arrive_%s_s" % kid)
		if int(world.hub.level) >= 5:
			_mark("%s_base5_s" % kid)
	for b: Variant in CoreCharge.beats_done():
		_mark("core_%d_s" % int(b))
	if GameState.flags.get("seeds_unlocked", false):
		_mark("seed_tin_s")
	if Research.has("pollinator_survey"):
		_mark("garden_takes_off_s")
	if GameState.flags.get("cradle_returned", false):
		_mark("cradle_complete_s")
	if GameState.flags.get("bloom_finale_seen", false):
		_mark("finale_done_s")
	if int(GameState.stats.get("ark_waves", 0)) > 0:
		_mark("ark_wave_1_s")
	var ob: Objectives = world.get("objectives") as Objectives
	if ob != null and PlanetSteps.planet() != "verdance" and ob.step < ob.chain.size():
		return  # a later planet's story first: no trip to another planet in the middle of it
	var home: String = AutoplayHome.step(world)  # [home] the system campaign: planets, Homeward rocket, the ending
	if home != "":
		if home != "wait" and home != "ending":
			_event("home", {"what": home})
		return
	if not Homeward.done() and Homeward.current_planet() > 0 and DevHooks.has("home-ff"):
		return  # [home] fast-forwarded planets: no district hops
	var late: String = AutoplayLate.step(world)  # [late] post-game: decorate, Heirlooms, seed a new world
	if late != "":
		_event("late", {"what": late})
		if late == "seed new world":
			return
	if _now() < 30.0 or DevHooks.has("no-travel") or world.get("orbit") != null:  # [v5play] the globe's hops are OrbitSites' (the flat launch is refused there)
		return  # settle in after landing
	var to: int = AutoplayCampaign.next_hub(world)
	if to >= 0 and world.rocket_status() == "" and p_ok(_p):
		_event("launch", {"from": int(world.hub_index), "to": to, "kind": world.planet.frontier_kind(to)})
		AutoplayCampaign.mark("launch_%d_s" % GameState.districts.size(), _now())
		world._launch(to)


## Not carrying, not pressing a bale: a calm moment to board.
func p_ok(p: Patch) -> bool:
	return p.carried.is_empty() and p._cubing <= 0.0


## What a player would want to do at the bench right now. trip = worth walking back for.
func _shopping_list() -> Dictionary:
	var out: Dictionary = {"trip": false, "reserve": 0.0}
	var cubes: float = GameState.get_currency("cubes").to_float()
	var robot: String = _next_robot()
	out["robot"] = robot
	if robot != "":
		var cost: float = world.fleet.build_cost(robot).to_float()
		out["robot_cost"] = cost
		out["reserve"] = cost
		if _home_order().is_empty() and cubes >= cost and GameState.can_afford("parts", world.fleet.build_parts(robot)):  # [ui2]
			out["trip"] = true  # not while the Bay is busy: it builds one at a time
	if _home_order().get("left", 1.0) <= 0.0:
		out["trip"] = true  # a finished robot waits in the Bay
	var hub: Hub = world.hub
	var nxt: Dictionary = hub.level_def(hub.level + 1)
	if not nxt.is_empty():
		var c: Dictionary = nxt.get("cost", {})
		var mats_ok: bool = true
		for k: String in c:
			if k != "cubes" and not GameState.can_afford(k, BigNum.from_float(float(c[k]))):
				mats_ok = false
		if mats_ok:
			# Materials are in: save the cubes for the base (a person sees "needs N cubes" and saves).
			var hc: float = float(c.get("cubes", 0.0))
			out["hub_save"] = hc
			out["reserve"] = maxf(float(out["reserve"]), hc)
			if Hub.can_pay(c):
				out["trip"] = true
	if _research_pick() != "" or _request_ready() >= 0 or _card_trip():
		out["trip"] = true
	var st: Stations = Stations.of(world)
	if st:
		for id: String in ["conveyor", "auto_baler", "recycler"]:
			if st.block_reason(id) == "":
				out["trip"] = true
	if _pace_upgrade() != "":
		out["trip"] = true  # [pace]
	var up: String = _best_upgrade(float(out["reserve"]), float(out.get("hub_save", 0.0)) <= 0.0)
	if up != "" and (_goal_upgrade() != "" or Economy.upgrade_cost(up).to_float() * 3.0 < cubes):
		out["trip"] = true
	return out


## Hires as a player does: pay at the Bot Bay, wait out its minute, come back and release. One robot
## per Bay at a time. The bot shops every second, so building directly filled a yard in seconds.
## Only a flat district, which has no Bay orders, still builds at once. True when something happened.
static func hire(fleet: Fleet, bay: BotBay, type_id: String, at: Vector3 = Vector3.ZERO) -> bool:
	var sf := fleet as SphereFleet
	if sf == null:
		return fleet.build(type_id, at) != null
	if bay == null:
		return false
	var order: Dictionary = sf.bay_orders().get(bay.key, {})
	if order.is_empty():
		return sf.start_order(bay, type_id)
	return float(order["left"]) <= 0.0 and sf.release_order(bay, str(order["type"]))


## [rime] A finished request on the board (its slot) while the card asks for filled requests; -1: none.
func _request_ready() -> int:
	if _card_key() != "contracts_done" or not BenchTiers.tab_open("contracts") or not world.get("contracts") is Contracts:
		return -1
	for i: int in Contracts.slots().size():
		if str(Contracts.slots()[i].get("state", "")) == "done":
			return i
	return -1


## [rime] The card's machine can be built, or its flight paid: a person walks in for it at once (the bot
## only flew when some other errand had brought it to its bench).
func _card_trip() -> bool:
	if _card_type() == "build":
		return HubBuilds.listed(world, _card_key()) and str(HubBuilds.entry(world, _card_key())["reason"]) == ""
	if not _card_key() in HUB_KEYS or _hop_state != 0:
		return false
	var os_: OrbitSites = OrbitSites.of(world)
	return os_ != null and os_.sm != null and os_.rocket_unlocked() and Hub.can_pay(_card_cost())


## [rime] The card's step is being done at the home base right now (a robot in its Bay, or one, a build or a
## tower tier that is paid for): no trip to crew another base first. Each took five minutes, a plow a visit.
func _card_at_home() -> bool:
	match _card_type():
		"robot":
			if _card_key() == "any":  # any robot will do: the Bay's own choice of a machine comes from the crew round
				return not _home_order().is_empty()
			return not _home_order().is_empty() or (world.fleet != null and world.fleet.build_block_reason(_card_key()) == "")
		"build":
			return _card_trip()
		"tower":
			return Hub.can_pay(_card_cost())
	return false


## [rime] The Recycler's feed plate while the card asks for recycled bales: the stack goes there and not to
## the scale, Haul Bugs or not. null: no such step, or no Recycler yet.
func _feed_recycler() -> Variant:
	if _card_key() != "bales_recycled" or _at_far():
		return null
	var st: Stations = Stations.of(world)
	if st == null or st.recycler == null or not st.recycler.is_inside_tree():
		return null
	return st.recycler.to_global(Recycler.PAD_LOCAL)


func _home_order() -> Dictionary:
	var sf := world.get("fleet") as SphereFleet
	return sf.bay_orders().get(BotBay.HOME, {}) if sf else {}


func _release_ready() -> void:
	var order := _home_order()
	if not order.is_empty() and float(order["left"]) <= 0.0:
		hire(world.fleet, BotBay.of(world), str(order["type"]))


## The last planet's Museum: once it costs ten minutes' income or less, a person who wants it buys nothing else.
func _saving_for_museum() -> bool:
	if not DevHooks.has("whole-game") or DevHooks.has("whole-game-minutes") or Homeward.current_planet() != Homeward.planets().size() - 1 or not Museum.unlocked() or Museum.built():
		return false
	var short: float = float(Museum.cost().get("cubes", 0.0)) - GameState.get_currency("cubes").to_float()
	return short <= GameState.income_rate() * 600.0


func _shop(want: Dictionary) -> void:
	if _saving_for_museum():
		return
	var fleet: Fleet = world.fleet
	# 0) [onboard] The Signal Tower: the first tier right away (WREN), later tiers with the base level.
	var tower: SignalTower = world.get_node_or_null("SignalTower") as SignalTower
	if tower and SignalTower.tier() < mini(SignalTower.max_tier(), maxi(1, int(GameState.world.get("hub_level", 1)))) \
			and GameState.can_afford_all(SignalTower.next_cost(), 1.5) and (_card_type() == "tower" or _card_spare(float(SignalTower.next_cost().get("cubes", 0.0)), float(SignalTower.next_cost().get("parts", 0.0)))):
		GameState.spend_all(SignalTower.next_cost())
		tower.raise()
		_event("signal_tower", {"tier": SignalTower.tier()})
	# 0b) [v1guide] The workbench tiers (ui/bench_tiers.gd): the Bots / Research / Requests tabs only
	# open by upgrading the bench, so a player buys the next tier as soon as it's offered and paid.
	if BenchTiers.can_buy(world) and (_card_type() == "bench" or _card_spare(float(BenchTiers.next_cost().get("cubes", 0.0)), float(BenchTiers.next_cost().get("parts", 0.0)))) and BenchTiers.buy(world):
		_progress()
		_event("bench_tier", {"tier": BenchTiers.tier()})
	# 0c) [v1guide] The story objective's upgrade (Compartment, Scoop Size, the Baler): what the card asks for.
	var obj: Objectives = world.get("objectives") as Objectives
	if obj and str(obj.current().get("type", "")) == "upgrade":
		var oid: String = str(obj.current().get("key", ""))
		if Economy.upgrade_defs.has(oid) and Economy.is_unlocked(oid) and not Economy.is_maxed(oid) and GameState.can_afford("cubes", Economy.upgrade_cost(oid)):
			Economy.buy_upgrade(oid, 1)
	# 1) Research ([money] cubes from the research fund, see _research_ok).
	var guard: int = 0
	var rid: String = _research_pick()
	while rid != "" and guard < 4:
		var rc: float = Research.cost(rid).to_float()
		if not Research.start(rid):
			break
		GameState.inc_stat("bot_research_spent", rc)
		_progress()
		_event("research_start", {"id": rid})
		rid = _research_pick()
		guard += 1
	# 2) Goal-unblocking upgrades.
	var gu: String = _goal_upgrade()
	if gu != "":
		Economy.buy_upgrade(gu, 1)
	# 2b) [pace] The slow-start unlocks (Baler, Lift Strength) before anything else.
	var pu: String = _pace_upgrade()
	if pu != "":
		Economy.buy_upgrade(pu, 1)
	# 2b2) [v4calm] Repair Glim (the workbench Build entry) as soon as it's listed and paid for.
	if HubBuilds.listed(world, GlimDirector.BUILD_ID) and str(HubBuilds.entry(world, GlimDirector.BUILD_ID)["reason"]) == "" \
			and HubBuilds.build(world, GlimDirector.BUILD_ID):
		_event("build", {"id": "glim"})
		_mark("glim_repair_s")
	# 2b3) [v10pace] The shuttle once WREN has asked for it and it is paid for; the
	# card's "Look at the map" step (a key press for a person: tools/walk_home.gd plays it).
	if HubBuilds.listed(world, "shuttle") and str(HubBuilds.entry(world, "shuttle")["reason"]) == "" and HubBuilds.build(world, "shuttle"):
		_event("build", {"id": "shuttle"})
		_mark("shuttle_s")
		_progress()
	var ob_m: Objectives = world.get("objectives") as Objectives
	if ob_m and str(ob_m.current().get("key", "")) == "map_seen":
		GameState.flags["map_seen"] = true
	# 2b4) [rime] The machine a "build" step names (Rime's Telescope), and the finished requests a "Fill N
	# requests" step waits for: a person claims them on the board. Without it the card stood there for good.
	if _card_type() == "build":
		var card_build: String = _card_key()
		if HubBuilds.listed(world, card_build) and str(HubBuilds.entry(world, card_build)["reason"]) == "" and HubBuilds.build(world, card_build):
			_event("build", {"id": card_build})
			_progress()
	var claim: int = _request_ready()
	while claim >= 0:
		var what: String = str(Contracts.slots()[claim].get("tpl", ""))
		(world.get("contracts") as Contracts).claim(claim)
		_event("request", {"tpl": what, "done": int(GameState.stats.get("contracts_done", 0))})
		_progress()
		claim = _request_ready()
	# 2c) [buddy] Glim's Lantern and Hex Scanner when affordable (1.5x margin: never starves the core loop).
	for gid: String in ["light", "scan"]:
		if Glim.block_reason(gid) == "" and GameState.can_afford_all(Glim.next_cost(gid), 1.5) and _card_spare(float(Glim.next_cost(gid).get("cubes", 0.0)), float(Glim.next_cost(gid).get("parts", 0.0))) and Glim.buy(gid):
			var gd: GlimDirector = GlimDirector.of(world)
			if gd:
				gd.refresh()
			_event("glim_" + gid, {"tier": Glim.tier(gid)})
	# Keep the current yard's bill covered before buying Verdance's optional builder.
	# Later worlds can wait for their cheaper automatic hires.
	var fab_wait: bool = false
	if HubBuilds.listed(world, "bot_fabricator") and not BotFabricator.built(world):
		var pid := BotFabricator.planet_of(world)
		var bill := BotFabricator.cost(pid)
		var spare := pid != "verdance" or _card_spare(float(bill.cubes), float(bill.parts))
		if spare and str(HubBuilds.entry(world, "bot_fabricator")["reason"]) == "" and HubBuilds.build(world, "bot_fabricator"):
			_event("build", {"id": "bot_fabricator"})
			_mark("fabricator_s")
			_progress()
		else:
			fab_wait = pid != "verdance"
	_fabricator_mix(world)
	_release_ready()
	# 3) Robots ([ui2] Parts + cubes; keep the next base level's Parts unless the robot can't wait).
	var robot: String = str(want.get("robot", "")) if fleet != null and BenchTiers.tab_open("bots") else ""  # [orbB] no Fleet on the globe yet (orbC)  # [v1guide] the Bots tab is open
	if robot != "":
		var hub_save: float = float(want.get("hub_save", 0.0))
		var spare: float = GameState.get_currency("cubes").to_float() - float(want.get("robot_cost", 0.0))
		var must: bool = _robot_goal(robot) or _essential(robot)
		if not _robot_goal(robot) and not _card_spare(float(want.get("robot_cost", 0.0)), fleet.build_parts(robot).to_float()):
			robot = ""  # [v6pace] the card's price comes first
		if fab_wait and not must:
			robot = ""  # [orbC] saving for the Fabricator
		var ok: bool = hub_save <= 0.0 or spare >= hub_save or must
		ok = ok and robot != "" and (must or hub_save <= 0.0 or _mats_spare({"parts": fleet.build_parts(robot).to_float()}, false))
		if robot != "" and ok and fleet.can_build(robot):
			var at: Vector3 = world.upgrades.build_at.call() if world.upgrades.build_at.is_valid() else BENCH_STAND
			var bay: BotBay = BotBay.of(world)  # [v10pace] robots roll out of the Bot Bay
			if bay and bay.visible:
				at = bay.build_point()
			hire(fleet, bay, robot, at)
	for t: String in (Economy.robot_order if fleet != null and BenchTiers.tab_open("bots") else []):  # [orbB] [v1guide]
		var treq: Dictionary = fleet.tier_requirements(t)
		var keep_cubes: float = float(want.get("hub_save", 0.0)) * 0.5  # [ui2] a tier keeps half the base's cubes
		if fleet.count(t) > 0 and treq.get("ok", false) and (_card_type() == "tier" or _card_spare((treq["cost"] as BigNum).to_float(), (treq["parts"] as BigNum).to_float())) and _mats_spare({"parts": (treq["parts"] as BigNum).to_float()}, false) \
				and GameState.get_currency("cubes").to_float() - (treq["cost"] as BigNum).to_float() >= keep_cubes:
			if fleet.upgrade_tier(t):
				_progress()
				_event("tier", {"type": t, "tier": fleet.tier_of(t)})
	# 3b) [beat] The Builder tab, when a builder goal is up.
	if _stat_goal("builder_parts_fitted") or _stat_goal("builder_full_custom") or _stat_goal("builder_presets"):
		var tk: String = AutoplayCampaign.tinker(world)
		if tk != "":
			_progress()
			_event("builder", {"what": tk})
	# 4) Base level (logged by _manage on the next tick). [v1guide] Not while the card asks for the
	# workbench's next tier: a player saves for what the step says.
	if not (obj and str(obj.current().get("type", "")) == "bench" and BenchTiers.block_reason(world) == ""):
		world.hub.upgrade()
	# 5) Stations once researched.
	var st: Stations = Stations.of(world)
	if st:
		for id: String in ["conveyor", "recycler", "auto_baler"]:
			var force: bool = id == "recycler" or (id == "conveyor" and (Research.has("recycler") or Research.is_active("recycler") or Research.is_queued("recycler")))
			if st.block_reason(id) != "" or not _mats_spare(st.def(id).get("cost", {}), force):
				continue
			var stc: Dictionary = st.def(id).get("cost", {})
			if not _card_spare(float(stc.get("cubes", 0.0)), float(stc.get("parts", 0.0))):
				continue  # [v6pace]
			if st.build(id):
				_mark("first_station_s")  # [pace]
				_mark("first_%s_s" % id)
				_progress()
				_event("station", {"id": id})
		# Recycle every 2nd bale while the next base level is short of materials, else none.
		if st.recycler:
			var want_n: int = 2 if _hub_mats_short() or _card_key() == "bales_recycled" else 4
			var g2: int = 0
			while st.route_n != want_n and g2 < 8:
				st.cycle_route()
				g2 += 1
		# [v5play] frontier_pos() is Stations-local (on the globe that is far from world space): the
		# bot moved the baler every second, 40 cubes a time, and never saved a cube after the Auto-Baler.
		if st.baler and st.baler.idle() and st.to_local(st.baler.global_position).distance_to(st.frontier_pos()) > 25.0:
			st.relocate_baler()
	# 6) Water tanks near planted hexes far from the barrel.
	_place_tanks()
	# 7) Upgrades: cheapest useful one, keeping the reserve for the next robot/base level.
	var reserve: float = float(want.get("reserve", 0.0))
	var leak: bool = float(want.get("hub_save", 0.0)) <= 0.0
	if robot == "" or fleet.can_build(robot):
		reserve = float(want.get("hub_save", 0.0))
	var prn: String = _pace_research_next()
	if prn != "":
		reserve = maxf(reserve, Research.cost(prn).to_float())  # [pace]
	if not Pace.baler_unlocked() and Economy.is_unlocked(Pace.UP_BALER):
		reserve = maxf(reserve, Economy.upgrade_cost(Pace.UP_BALER).to_float())  # [pace] a person saves for the Baler
	if not BenchTiers.next_def().is_empty() and BenchTiers.block_reason(world) == "":
		reserve = maxf(reserve, float(BenchTiers.next_cost().get("cubes", 0.0)))  # [v1guide] a person saves for the next bench tier
	if HubBuilds.listed(world, "bot_fabricator") and not BotFabricator.built(world):
		reserve = maxf(reserve, float(BotFabricator.cost(BotFabricator.planet_of(world)).get("cubes", 0)))  # [orbC] a person saves for the Fabricator
	var fab_now: BotFabricator = BotFabricator.of(world)
	if fab_now != null and fab_now.fleet_size() < fab_now.cap_now():
		reserve = maxf(reserve, float(BotFabricator.robot_cost("scoopie", fab_now.planet_id)["cubes"]))  # [orbC] keep the line running
	guard = 0
	while guard < 20:
		guard += 1
		var up: String = _best_upgrade(reserve, leak)
		if up == "" or Economy.buy_upgrade(up, 1) == 0:
			break
	# 8) Air scrubbers when rich.
	var sd: Dictionary = world.hub.scrubber_def()
	var sc: float = float(sd.get("cost", {}).get("cubes", 1e9)) * world.hub.scrubber_cost_mult()
	var air_goal: bool = _stat_goal("air_filtered") and world.hub.scrubbers == 0
	if world.hub.level >= HubBuilds.base_level("air_scrubber") and (air_goal or (GameState.get_currency("cubes").to_float() > sc * 3.0 + reserve and _card_spare(sc))):
		if world.hub.build_scrubber():
			_progress()
			_event("scrubber", {"n": world.hub.scrubbers})
	# 9) Compost press when seeds run short. [camp2] It is a Hub build now: build it once offered.
	if HubBuilds.listed(world, "composter") and str(HubBuilds.entry(world, "composter")["reason"]) == "":
		if HubBuilds.build(world, "composter"):
			_event("build", {"id": "composter"})
	var cp: Composter = world.get("composter")
	if cp and cp.active() and cp.level < cp.max_level() and GameState.get_currency("seeds").to_float() < 10.0:
		if cp.upgrade_cost().to_float() <= GameState.get_currency("cubes").to_float() * 0.25 and _card_spare(cp.upgrade_cost().to_float()):
			cp.interact()
			_progress()
			_event("composter", {"level": cp.level})


## [orbC] The Fabricator's mix: cleaners and haulers, plus planters and waterers once researched
## (Thriving hexes are half of a planet's restoration).
static func _fabricator_mix(world: Node) -> void:
	var fab: BotFabricator = BotFabricator.of(world)
	if fab == null:
		return
	if fab.planet_id == "verdance":
		# Start the paid line with the player's saved recipe and reserve.
		if fab.paused():
			fab.set_paused(false)
		return
	var want: Dictionary = {"scoopie": 3, "haulbug": 1}
	var ok: Array[String] = BotFabricator.types()
	var seeds: float = GameState.get_currency("seeds").to_float()
	if ok.has("seedling"):
		want["seedling"] = 3 if seeds > 100.0 else 1  # seeds piling up: more planters
	if ok.has("drip"):
		want["drip"] = 2
	if seeds > 100.0:
		want["scoopie"] = 2
	if fab.mix() != want:
		fab.set_mix(want)
	if fab.paused() and BotFabricator.local_orders(fab.planet_id):
		fab.set_paused(false)  # [planet-features] a new table starts paused on every planet
	if GameState.can_afford_all(fab.upgrade_cost(), 1.5):
		fab.upgrade()


## Materials the next base level still needs (cubes ignored).
func _hub_need() -> Dictionary:
	var nxt: Dictionary = world.hub.level_def(world.hub.level + 1)
	return nxt.get("cost", {}) if not nxt.is_empty() else {}


func _hub_mats_short() -> bool:
	var c: Dictionary = _hub_need()
	for k: String in c:
		if k != "cubes" and not GameState.can_afford(k, BigNum.from_float(float(c[k]))):
			return true
	return false


## True if paying `cost` leaves enough materials for the next base level (or `force`).
func _mats_spare(cost: Dictionary, force: bool) -> bool:
	if force:
		return true
	var need: Dictionary = _hub_need()
	for k: String in cost:
		if k == "cubes":
			continue
		var have: float = GameState.get_currency(k).to_float()
		if have - float(cost[k]) < float(need.get(k, 0.0)):
			return false
	return true


# --- [v6pace] The bot follows the card ----------------------------------------------------------
# A player sees ONE step on the objective card. The bot used to peek at the three next goals of
# the hidden chain, and to save for a base level only once its Parts were in: with the card on
# "Rebuild the base to level 3" it kept buying research, stations and robot tiers and hovered at
# 5-7K cubes for 40 minutes. Now: only the card's goal counts as "a goal", and while the card
# asks for something with a price, nothing optional is bought unless the price stays covered.

## Goal chain indices the player can see: the one on the card (none while a story step is up).
func _card_goals() -> Array[int]:
	var out: Array[int] = []
	var gl: Goals = world.get("goals")
	if gl == null:
		return out
	var ob: Objectives = world.get("objectives") as Objectives
	if ob == null or not gl.driven:
		return gl.current()
	var d: Dictionary = ob.current()
	if d.has("_goal"):
		out.append(int(d["_goal"]))
	return out


func _card_type() -> String:
	var ob: Objectives = world.get("objectives") as Objectives
	return str(ob.current().get("type", "")) if ob else ""


## [v6pace] Far-station chain: when each step started (game s), for the [arc] line.
var _far_steps: Dictionary = {}


func _set_far_step(step: String) -> void:
	if not _far_steps.has(step):
		_far_steps[step] = _now()


func _far_steps_line() -> String:
	var parts: Array[String] = ["landed %.1f" % (_hop_t / 60.0)]
	for k: String in ["clean", "build", "robot", "outposts", "job", "wake"]:
		if _far_steps.has(k):
			parts.append("%s from %.1f" % [k, float(_far_steps[k]) / 60.0])
	return ", ".join(parts)


## Work of the planet's own (a step with "trail": Ochre's lamp roads): fly to the base it starts from,
## follow the card's marker, clean the hex it waits for, press E at the end. When the card then asks
## for something at home, fly there: a job ends kilometres away.
const JOB_HEX_S: float = 150.0
const JOB_WALK_M: float = 450.0  # so near home it walks
var _job_trip: bool = false
var _job_fly_t: float = 0.0
var _job_hex: int = -1
var _job_hex_t: float = 0.0


func _do_job(p: Patch, os_: OrbitSites, d: Dictionary) -> bool:
	if not d.has("trail"):
		if not _job_trip or os_.purpose == null:
			return false
		if os_.purpose.site == 0 or OrbitUp.ground_dist(p.global_position, os_.sm.pad_xf(0).origin) < 120.0:
			_job_trip = false
			return false
		if OrbitUp.ground_dist(p.global_position, os_.sm.pad_xf(0).origin) < JOB_WALK_M:
			return false  # no flight to where he is already: the card's step walks there
		return _job_fly(os_, 0)
	var job: Node = PlanetSteps.trail(world)
	if job == null or (p._cubing > 0.0 and p.can_process()):  # (in a seat the ram waits)
		return job != null
	_job_trip = true
	var stop: int = PlanetSteps.trail_site(world, d)
	if stop >= 0:
		return _job_fly(os_, stop)
	_drop_all(p)
	var hex: int = int(job.call("trail_hex", d))
	if hex >= 0:
		if hex != _job_hex:
			_job_hex = hex
			_job_hex_t = 0.0
		_job_hex_t += _dt
		if _job_hex_t < JOB_HEX_S:
			_skip_hex.erase(hex)
			_focus_hex = hex
			var centre: Vector3 = world.field.hex_center(hex)
			if _target_piece < 0 and centre.distance_to(p.global_position) > 9.0:  # its pieces only load near Lumi
				_set_task("job")
				_go(p, centre, 3.0)
			else:
				_do_clean(p)
			return true
		if _job_hex_t - _dt < JOB_HEX_S:
			print("[bot] %.1f min  gave up on hex %d of the job after %.0f s (clean %.2f)" % [_now() / 60.0, hex, JOB_HEX_S, world.field.removed_fraction(hex)])
			if job.has_method("skip_hex"):
				job.call("skip_hex", d)
	if job.has_method("trail_play") and bool(job.call("trail_play", d, _dt)):  # at the controls of one of Anvil's machines
		_set_task("trail")
		return true
	# A puzzle's next move is not on the player's marker, so a chapter may tell the test player apart:
	# trail_bot(def) -> {"pos", "near" (m), "press"}, {} for "wait".
	var hint: Dictionary = job.call("trail_bot", d) if job.has_method("trail_bot") else {"pos": PlanetSteps.trail_target(world, d)["pos"]}
	var to: Variant = hint.get("pos")
	if not to is Vector3:
		return true
	_set_task("trail")
	if job.has_method("trail_way"):  # aboard Tidewell's mail boat: along its lane, not across the islands
		var way: Variant = job.call("trail_way", d)
		if way is Vector3 and way != to:
			_go_raw(p, way, 0.5)
			return true
	# A side moment has its things close together: right up to the mark, or E means the one beside it.
	# And never stop farther off than the chapter asks for (Rime's blocks of ice: 0.3 m).
	var near: float = float(hint.get("near", 2.2))
	if _trail_go(p, os_, to, 0.4 if str(d["trail"]) == "moment" else minf(1.2, near * 0.8)) < near and bool(hint.get("press", job.call("trail_press", d))) and _cooldown <= 0.0:
		_interact = true
		_cooldown = 1.0
	return true


## Straight to the mark; after three seconds without getting nearer (a building of the base in the
## way), look round for the way, as on the walk to the second base.
func _trail_go(p: Patch, os_: OrbitSites, to: Vector3, stop: float = 1.2) -> float:
	var left: float = OrbitUp.ground_dist(p.global_position, to)
	if to != _trail_to or left < _walk_best - 0.3:
		if to != _trail_to:
			_walk_path.clear()
			_trail_snags = 0
			_trail_shut.clear()
		_trail_to = to
		_walk_best = left
		_walk_still_t = _now()
	elif _now() - _walk_still_t > 3.0:
		_walk_still_t = _now()
		_trail_snags += 1
		_trail_mark_t = _now()
		# Still no nearer after two looks: a wall longer than the look, so look further round, twice.
		_walk_path = WalkJourney._plan_over(os_.so, p, to, 41 if _trail_snags <= 2 else (90 if _trail_snags <= 4 else 170), _trail_shut)
	while not _walk_path.is_empty() and _walk_path[0].distance_to(p.global_position) < 0.8:
		_walk_path.pop_front()
		_trail_mark_t = _now()
	if _walk_path.is_empty():
		_go(p, to, stop)
	elif _now() - _trail_mark_t > 2.5:  # caught on the way round (a kerb the look missed): look again from here, not that way
		_trail_shut.append(_walk_path[0])
		_walk_path.clear()
	else:
		_walk_still_t = maxf(_walk_still_t, _now() - 1.5)  # on the way round: it may lead away first
		_go_raw(p, _walk_path[0], 0.3)
	return left


var _trail_to := Vector3.ZERO
var _trail_snags: int = 0
var _trail_shut: Array[Vector3] = []  # places on the way to this mark where it was caught
var _trail_mark_t: float = 0.0  # when the last mark of the way round was reached


func _job_fly(os_: OrbitSites, to: int) -> bool:
	if _now() > _job_fly_t:
		_job_fly_t = _now() + 15.0
		_focus_hex = -1
		_target_piece = -1
		print("[arc] %.1f min  flying to site %d for the job (card %s)" % [_now() / 60.0, to, _card_key()])
		os_.hop_to(to)
	return true


## Work at the far base Lumi is at while its next step waits for money or a robot. The normal rounds
## only know the home base's ground: they walked the bot off to the far side of the planet.
func _far_work(p: Patch, os_: OrbitSites) -> bool:
	_far_focus(p, os_)
	if _focus_hex < 0:
		return false
	var off: float = world.field.hex_center(_focus_hex).distance_to(p.global_position)
	if off <= 12.0:
		_far_walk_hex = -1
		return false
	# No nearer for a minute (a quarry wall in between): another cell, as in the "clean" step.
	if _focus_hex != _far_walk_hex or off < _far_walk_left - 2.0:
		_far_walk_hex = _focus_hex
		_far_walk_left = off
		_far_walk_t = _now()
	elif _now() - _far_walk_t > 60.0:
		print("[arc] %.1f min  another cell: %d stays %.0f m away" % [_now() / 60.0, _focus_hex, off])
		_far_given_up[_focus_hex] = true
		_focus_hex = -1
		_far_walk_hex = -1
		return true
	_set_task("far_walk")
	_go(p, world.field.hex_center(_focus_hex), 3.0)
	return true


## [v6pace] Aim the cleaning at the nearest dirty cell the station counts (its region, not water,
## not town ground: HubPurpose.clean_cells).
func _far_focus(p: Patch, os_: OrbitSites) -> void:
	var f: HexField = world.field
	if _focus_hex >= 0 and _far_cells.has(_focus_hex) and not f.is_clean(_focus_hex) and not _skip_hex.has(_focus_hex) and not _far_given_up.has(_focus_hex):
		return
	var cs: SphereCells = os_.sm.cells
	var best: int = -1
	var best_d: float = INF
	_far_cells.clear()
	for c: int in os_.sm.regions[_hop_to]:
		if cs.state[c] == 5 or (cs.flags[c] & SphereCells.F_HUB) != 0 or not cs.is_dirty(c):
			continue
		_far_cells[c] = true
		if _far_given_up.has(c):
			continue
		if _skip_hex.has(c) and f.hex_center(c).distance_to(p.global_position) > 14.0:
			_skip_hex.erase(c)  # skipped from afar (nothing loaded yet): worth a look up close
		if _skip_hex.has(c):
			continue
		var d: float = f.hex_center(c).distance_to(p.global_position)
		if d < best_d:
			best_d = d
			best = c
	if best >= 0:
		_focus_hex = best


var _far_cells: Dictionary = {}
var _far_given_up: Dictionary = {}
var _far_prog_hex: int = -1
var _far_prog_rf: float = 0.0
var _far_prog_t: float = 0.0
var _far_walk_hex: int = -1  # the cell _far_work walks to, the least metres left to it and when that was
var _far_walk_left: float = 0.0
var _far_walk_t: float = 0.0


const BASE_CREW: Array[String] = ["scoopie", "haulbug", "scoopie", "scoopie"]
var _crew_trip: bool = false  # flying to, or working at, a woken base to give it a crew
var _crew_done: Dictionary = {}


func _crew_at(os_: OrbitSites, i: int) -> int:
	var n: int = 0
	for u: Dictionary in os_.so.crews.crew.units:
		n += 1 if int(u["hub"]) == int(os_.sm.sites[i]["cell"]) else 0
	return n


## Once the ground round the home base is clean: the first woken base with work left and no full crew,
## or -1. A player goes where there is still trash; the bot stood idle at home instead.
func _base_without_crew(os_: OrbitSites) -> int:
	var home: Vector2i = os_.sm.region_counts(0)
	if home.x < home.y * 0.98:
		return -1
	for i: int in range(1, os_.sm.built.size()):
		if os_.sm.built[i] == 0 or _crew_done.has(i) or _crew_at(os_, i) >= BASE_CREW.size():
			continue
		var c: Vector2i = os_.sm.region_counts(i)
		if c.x < c.y:
			return i
	return -1


## At a woken base: its Bot Bay, then its robots one after the other, each paid with what is there, and
## clean its ground while they are built. Home again once the crew stands or its ground is clean.
func _man_base(p: Patch, os_: OrbitSites) -> bool:
	var c: Vector2i = os_.sm.region_counts(_hop_to)
	var n: int = _crew_at(os_, _hop_to)
	if n >= BASE_CREW.size() or c.x >= c.y:
		print("[arc] %.1f min  base %d: a crew of %d, %d of %d cells clean, %.1f min there" % [_now() / 60.0, _hop_to, n, c.x, c.y, (_now() - _hop_t) / 60.0])
		_crew_done[_hop_to] = true
		_crew_trip = false
		_hop_state = 3
		_hop_t = _now()
		os_.hop_to(0)
		return true
	var fy: FarYard = FarYard.of(world)
	for id: String in ["bench", "bot_bay"]:
		if fy == null or FarYard.is_built(_hop_to, id):
			continue
		var at: Variant = fy.spot_point(_hop_to, id)
		if at is Vector3 and GameState.can_afford_all(FarYard.cost(os_.sm.planet_id, id)):
			if p.global_position.distance_to(at) > 2.0 and _task_t < 60.0:
				_set_task("far_build")
				_go(p, at, 1.0)
				return true
			fy.build(_hop_to, id)
			return true
		break  # earn its price here first
	var bay: BotBay = BotBay.of(world, str(_hop_to)) if FarYard.is_built(_hop_to, "bot_bay") else null
	var fl := world.get("fleet") as SphereFleet
	if bay != null and fl != null:
		var order: Dictionary = fl.bay_orders().get(str(_hop_to), {})
		var rid: String = str(order.get("type", BASE_CREW[n]))
		if (order.is_empty() and fl.build_block_reason(rid) == "") or (not order.is_empty() and float(order["left"]) <= 0.0):
			if p.global_position.distance_to(bay.stand_point()) > 2.5 and _task_t < 60.0:
				_set_task("far_robot")
				_go(p, bay.stand_point(), 1.0)
				return true
			if hire(fl, bay, rid):
				return true
	_far_focus(p, os_)
	if _focus_hex >= 0 and world.field.hex_center(_focus_hex).distance_to(p.global_position) > 12.0:
		_set_task("far_walk")
		_go(p, world.field.hex_center(_focus_hex), 3.0)
		return true
	return false


## True while the bot is at a far station (its tasks that lead home are off there).
func _at_far() -> bool:
	return _hop_state == 2


## [v6pace] Where outpost k stands in the world (its spot is in the hub frame's local space).
func _outpost_at(ops: Outposts, k: int) -> Vector3:
	if k < ops.items.size() and is_instance_valid(ops.items[k]):
		return ops.items[k].pad_world()
	return ops.to_global(ops.spots[k]["pos"])


## The base's own job: clear the hex when one is in the way, walk to the spot, use it.
func _do_far_job(p: Patch, hp: HubPurpose) -> bool:
	if world.doc_view and world.doc_view.is_open:
		world.doc_view.close_doc()  # a page of a letter: read
		return true
	if p.has_meta("aboard") and hp.jobs != null:  # at a crane's lever he stands still; the hook does the going
		_set_task("lever")
		hp.jobs.call("use_focus")
		return true
	var spot: Dictionary = hp.job_focus()
	if spot.is_empty():
		return true
	var at: Vector3 = spot["pos"]
	var away: float = p.global_position.distance_to(at)
	if at != _job_at:
		_job_at = at
		_job_t = _now()
		_job_best = away
		_job_near_t = _now()
		_job_path.clear()
	var near: float = 3.2 if spot.has("dock") else 2.2  # how close E reaches it
	var walks: bool = away > (12.0 if spot.has("hex") else near)  # else he is at work on its hex
	if away < _job_best - 1.0:
		_job_best = away
		_job_near_t = _now()
	elif walks and _now() - _job_near_t > 10.0:  # a deck or a building in between: look for the way round
		_job_near_t = _now()
		_job_best = away
		# Far enough to see past a quarry's terraces: half-metre steps, the spot itself inside the search.
		_job_path = WalkJourney._plan_path(world.get("orbit") as SliceOrbit, p, at, clampi(ceili(away * 2.0) + 24, 41, 130))
	if walks and DevHooks.has("bot-debug") and _now() - _job_said > 20.0:
		_job_said = _now()
		var held: Array[String] = []
		for q: int in p.get_slide_collision_count():
			var by: Object = p.get_slide_collision(q).get_collider()
			held.append(str((by as Node).get_path()).right(70) if by is Node else str(by))
		print("[bot-far] %.1f min  job: %.1f m left, way round %d marks to %.1f m from it, touches %s" % [_now() / 60.0, away, _job_path.size(),
			_job_path[-1].distance_to(at) if not _job_path.is_empty() else -1.0, held])
	while not _job_path.is_empty() and _job_path[0].distance_to(p.global_position) < 0.9:
		_job_path.pop_front()
		_job_near_t = _now()
	if not _job_path.is_empty() and walks:
		_set_task("far_job")
		_go_raw(p, _job_path[0], 0.3)
		return true
	if away > 12.0:
		_set_task("far_job")
		_go(p, at, 1.5)
		return true
	if spot.has("hex"):
		_focus_hex = int(spot["hex"])
		_skip_hex.erase(_focus_hex)
		return false
	if away > near and _now() - _job_t < 240.0:
		_set_task("far_job")
		_go(p, at, 1.0)
		return true
	if away > near:
		print("[arc] %.1f min  job spot not reached, %.1f m away: used anyway" % [_now() / 60.0, away])
	hp.jobs.call("use_focus")
	return true


var _job_at := Vector3.ZERO
var _job_t: float = 0.0
var _job_best: float = 0.0
var _job_near_t: float = 0.0
var _job_said: float = 0.0
var _job_path: Array[Vector3] = []


## [v6pace] The station's "repair an outpost" step: clear the outpost's hex, walk up, repair (E).
## Returns true while it is handling it; false lets the normal cleaning run (on the outpost's hex).
func _do_far_outpost(p: Patch) -> bool:
	var op: Variant = world.get("outposts")
	if not (op is Outposts):
		return true
	var ops: Outposts = op
	var best: int = -1
	var best_d: float = INF
	for k: int in ops.spots.size():
		if ops.level_of(k) >= 1:
			continue
		var d: float = p.global_position.distance_to(_outpost_at(ops, k))
		if d < best_d:
			best_d = d
			best = k
	if best < 0:
		return true
	if best_d > 12.0:  # its hex only loads near Lumi: walk over first
		_set_task("outpost")
		_go(p, _outpost_at(ops, best), 2.5)
		return true
	var why: String = ops.repair_block(best)
	if DevHooks.has("bot-debug") and int(_now()) % 30 == 0:
		print("[bot-outpost] %.1f min  spot %d of %d  hub_index %d  at %.1f m  clean %.2f of %.2f  block '%s'  focus %d" % [_now() / 60.0, best, ops.spots.size(), ops.hub_index, best_d, ops.clean_fraction(best), ops.clean_needed(), why, _focus_hex])
	if ops.clean_fraction(best) < ops.clean_needed():
		_focus_hex = int(ops.spots[best]["hex"])
		_skip_hex.erase(_focus_hex)
		return false
	if best_d > 4.0:
		_set_task("outpost")
		_go(p, _outpost_at(ops, best), 2.5)
		return true
	if why == "":
		ops.repair(best)
	return true


## [v6pace] The card's price wants Parts that Lumi doesn't have.
func _parts_short() -> bool:
	var c: Dictionary = _card_cost()
	return float(c.get("parts", 0.0)) > GameState.get_currency("parts").to_float()


## What the card's step costs right now ({} when it has no price or is already paid for).
func _card_cost() -> Dictionary:
	var ob: Objectives = world.get("objectives") as Objectives
	if ob == null:
		return {}
	var c: Dictionary = ob._step_price()
	if not c.is_empty():
		_saving_arc = _card_key() in HUB_KEYS or _card_key() == "rocket_tier"  # [v6pace] the card prices the arc now (Objectives.arc_price)
		return c
	var d: Dictionary = ob.current()
	var key: String = str(d.get("key", ""))
	match str(d.get("type", "")):
		"research":
			if Research.exists(key) and not Research.has(key) and not Research.is_active(key) and not Research.is_queued(key):
				return {"cubes": Research.cost(key).to_float()}
		"stat":
			if key == "drive_tier" and Homeward.drive() < int(d.get("target", 5)) and Homeward.progress_blocker(Homeward.next_drive()) == "":
				return (Homeward.next_drive().get("cost", {}) as Dictionary).duplicate()
	return _arc_cost()


var _saving_arc: bool = false
var _fly_home_t: float = -1000.0  # when he last set off home for a flight he can pay


## The next step of the hub chain once the rocket stands on the pad: the rocket tier that reaches
## the next hub, or that hub's restore. {} when there is none (no rocket yet, all hubs in).
func _arc_cost() -> Dictionary:
	_saving_arc = false
	var os_: OrbitSites = OrbitSites.of(world)
	if os_ == null or os_.sm == null or not os_.rocket_unlocked():
		return {}
	var nf: int = _far_restored(os_)
	var key: String = _card_key()
	if key == "rocket_tier" or (key in HUB_KEYS and nf + 2 > RocketTiers.hub_limit()):
		_saving_arc = true
		return (RocketTiers.next_def().get("cost", {}) as Dictionary).duplicate()
	if key in HUB_KEYS:
		_saving_arc = true
		return Hub.far_cost(nf)
	return {}


## The stats the card's hub steps read (data/objectives.json hub_fly_N, hub_wake_N).
const HUB_KEYS: Array[String] = ["hubs_seen", "hubs_woken"]


func _card_key() -> String:
	var ob: Objectives = world.get("objectives") as Objectives
	return str(ob.current().get("key", "")) if ob else ""


## True if an optional purchase leaves the card's price covered (always, when it has none).
func _card_spare(cubes_cost: float, parts_cost: float = 0.0) -> bool:
	var c: Dictionary = _card_cost()
	if c.is_empty():
		return true
	if _saving_arc and cubes_cost <= float(c.get("cubes", 0.0)) * 0.03:
		return true  # the hub chain: a purchase that is cheap next to the hub's price doesn't wait ([v6pace] 3%: at 10% a run spent 31 min of 47K/min income on small buys and never saved the 200K)
	if GameState.get_currency("cubes").to_float() - cubes_cost < float(c.get("cubes", 0.0)):
		return false
	return parts_cost <= 0.0 or GameState.get_currency("parts").to_float() - parts_cost >= float(c.get("parts", 0.0))


func _goal_upgrade() -> String:
	var gl: Goals = world.get("goals")
	if gl == null:
		return ""
	for i: int in _card_goals():
		var g: Dictionary = gl.chain[i]
		match str(g.get("type", "")):
			"upgrade":
				var id: String = str(g["key"])
				if Economy.upgrade_defs.has(id) and Economy.is_unlocked(id) and not Economy.is_maxed(id) and GameState.can_afford("cubes", Economy.upgrade_cost(id)):
					return id
			"stat":
				if str(g.get("key", "")) == "upgrades_bought":
					var c: String = _best_upgrade(0.0)
					if c != "":
						return c
	return ""


## [pace2] Research an on-screen goal needs right now (a robot's blueprint, a "Research X" goal),
## walking back through its prerequisites; "" when none can start.
func _goal_research() -> String:
	var gl: Goals = world.get("goals")
	if gl == null:
		return ""
	for i: int in _card_goals():
		var g: Dictionary = gl.chain[i]
		var want: String = ""
		match str(g.get("type", "")):
			"robot":
				if not Research.robot_unlocked(str(g["key"])):
					want = Research.robot_requirement(str(g["key"]))
			"research":
				want = str(g.get("key", ""))
		var guard: int = 0
		while want != "" and Research.exists(want) and not Research.has(want) and guard < 8:
			guard += 1
			if Research.is_active(want) or Research.is_queued(want):
				break
			if Research.status(want) == "available":
				if Research.can_start(want):
					return want
				break
			var nxt: String = ""
			for r: String in Research.requires(want):
				if not Research.has(r):
					nxt = r
					break
			want = nxt
	return ""


const CLEANING_UPGRADES: Array[String] = ["compartment_size", "scoop_width", "carry_stack", "compactor_pressure", "scoop_speed",
	"auto_compactor", "magnet_arm", "belt_speed", "baler_speed", "recycler_yield", "laser_reach", "multi_lock"]


func _useful_upgrade(id: String) -> bool:
	var u: Dictionary = Economy.upgrade_defs[id]
	var cleaning_over: bool = _land_left_frac() < 0.04
	if u.has("robot"):
		var rt: String = str(u["robot"])
		if cleaning_over and (rt in ["scoopie", "haulbug"] or (rt == "skimmer" and not _lake_dirty())):
			return false
		return world.get("fleet") != null and world.fleet.count(rt) > 0  # [orbB] no Fleet on the globe yet
	if cleaning_over and id in CLEANING_UPGRADES:
		return false
	var st: Stations = Stations.of(world)
	match id:
		"carry_stack":
			return _haulers() == 0
		"belt_speed":
			return st != null and st.conveyor != null
		"baler_speed":
			return st != null and st.baler != null
		"recycler_yield":
			return st != null and st.recycler != null
	return true


## Robots a person would buy even while saving for the base: the garden's waterers, the lake's
## Skimmer, and the first of each kind.
func _essential(type_id: String) -> bool:
	var fleet: Fleet = world.fleet
	if fleet.count(type_id) == 0:
		# [v4bots] The Skimmer's plans come mid-save for base 2 (Research story_unlocks): the card
		# says base 2, so the bot saves first, as a player following it would.
		return type_id != "skimmer" or int(GameState.world.get("hub_level", 1)) >= 2
	match type_id:
		"drip":
			return _drips() < (world.hex_levels.count_at_least(2) if world.get("hex_levels") else 0)
		"skimmer":
			return _lake_dirty()
		"scoopie":  # [beat] a small cleaning crew is worth more than saving a few minutes for the base
			return fleet.count("scoopie") < 3 and _land_left_frac() > 0.2
		"haulbug":
			return fleet.count("haulbug") * 2 < fleet.count("scoopie")
	return false


func _stat_goal(key: String) -> bool:
	var gl: Goals = world.get("goals")
	if gl == null:
		return false
	for i: int in _card_goals():
		if str(gl.chain[i].get("key", "")) == key:
			return true
	return false


func _robot_goal(type_id: String) -> bool:
	var ob: Objectives = world.get("objectives") as Objectives  # [v1guide] the timeline's current step
	if ob:
		var od: Dictionary = ob.current()
		if str(od.get("type", "")) == "robot" and str(od.get("key", "")) in [type_id, "any"]:
			return true
	var gl: Goals = world.get("goals")
	if gl == null:
		return false
	for i: int in _card_goals():
		var g: Dictionary = gl.chain[i]
		if str(g.get("type", "")) == "robot" and str(g.get("key", "")) == type_id:
			return true
	return false


## Cheapest useful upgrade affordable while keeping `reserve` cubes (or, with leak, under 15% of the purse).
func _best_upgrade(reserve: float, leak: bool = true) -> String:
	var cubes: float = GameState.get_currency("cubes").to_float()
	# [v4bots] Stopped at a shore (the one-time hint): Hover Jets first, as a player would.
	if GameState.flags.get("shore_hint", false) and Economy.is_unlocked("hover_jets") and not Economy.is_maxed("hover_jets") \
			and Economy.upgrade_cost("hover_jets").to_float() <= cubes:
		return "hover_jets"
	var best: String = ""
	var best_c: float = INF
	for id: String in Economy.upgrade_order:
		if not Economy.is_unlocked(id) or Economy.is_maxed(id) or not _useful_upgrade(id):
			continue
		var c: float = Economy.upgrade_cost(id).to_float()
		if c < best_c:
			best_c = c
			best = id
	if best == "" or best_c > cubes:
		return ""
	if not _card_spare(best_c):
		# [v6pace] saving for the card's price; the card's own upgrade is bought in _shop 0c.
		var cd: Dictionary = (world.get("objectives") as Objectives).current() if world.get("objectives") else {}
		if not (str(cd.get("type", "")) == "stat" and str(cd.get("key", "")) == "upgrades_bought"):
			return ""
	if cubes - best_c >= reserve or (leak and best_c <= cubes * 0.15):
		return best
	return ""


## The robot to work toward next (research done, crew room), or "".
func _next_robot() -> String:
	var fleet: Fleet = world.fleet
	if fleet == null:
		return ""
	var seeds_on: bool = world.garden != null and world.garden.unlocked()
	var scoop: int = fleet.count("scoopie")
	var haul: int = fleet.count("haulbug")
	var gardens: int = world.hex_levels.count_at_least(2) if world.get("hex_levels") else 0
	var order: Array[String] = []
	# Nearly all land junk gone: no more cleaners or haulers (the lake still wants a Skimmer).
	var late: bool = _land_left_frac() < 0.12
	var saving: bool = not _hub_need().is_empty() and not _hub_mats_short()
	# A planet's own robot (Ochre's Dune Roller, Rime's Frost Plow...) when the card asks for it by name:
	# without this the bot never built one and the planet's card stood on that step for the rest of the run.
	var ob_r: Objectives = world.get("objectives") as Objectives
	var od_r: Dictionary = ob_r.current() if ob_r else {}
	if str(od_r.get("type", "")) == "robot" and str(od_r.get("key", "any")) != "any" and fleet.count(str(od_r["key"])) < int(od_r.get("target", 1)):
		order.append(str(od_r["key"]))
	if AutoplayCampaign.frontier_kid(world) == "sunken_city" and _lake_dirty() and fleet.count("skimmer") < 14:
		order.append("skimmer")  # [beat] the flooded city is skimmed, not scooped
	if seeds_on and _drips() < maxi(1, gardens):
		order.append("drip")
	if scoop == 0:
		order.append("scoopie")
	if haul * 2 < scoop:
		order.append("haulbug")
	if seeds_on and fleet.count("seedling") == 0 and GameState.get_currency("seeds").to_float() > 8.0:
		order.append("seedling")
	order.append("scoopie")
	if scoop >= 2 and fleet.count("skimmer") == 0 and _lake_dirty():
		order.append("skimmer")
	if seeds_on:
		order.append("drip")
	order.append("multibot")
	if haul < scoop:
		order.append("haulbug")
	for t: String in order:
		if not Research.robot_unlocked(t) or fleet.join_crew(t) == "":
			continue
		if late and (t == "scoopie" or (t == "haulbug" and haul > 0)):
			continue
		if saving and not _essential(t) and not _robot_goal(t):
			continue  # saving for the base: only the robots that can't wait
		return t
	return ""


var _land_left: float = 0.0  # kept for the tick: _manage() asks dozens of times, over every hex
var _land_left_tick: int = -1


## Share of the land junk volume still on the ground.
func _land_left_frac() -> float:
	if _land_left_tick == Engine.get_physics_frames():
		return _land_left
	_land_left_tick = Engine.get_physics_frames()
	var f: HexField = world.field
	var left: float = 0.0
	var total: float = 0.0
	for h: int in _hexes():
		if _land(h):
			total += f.hex_total[h]
			if not f.is_clean(h):
				left += f.hex_left[h]
	_land_left = left / maxf(total, 1.0)
	return _land_left


func _lake_dirty() -> bool:
	var f: HexField = world.field
	for h: int in _hexes():
		if f.is_water(h) and not f.is_clean(h):
			return true
	return false


## [money] Research costs cubes now. The bot treats the field-note cubes (the old Data income)
## as its research fund, like a player who spends the research share on research (so research and
## the base levels pace as they did with Data); it also starts research when it is rich.
func _research_ok(id: String) -> bool:
	var c: float = Research.cost(id).to_float()
	if not _card_spare(c):
		return false  # [v6pace] the card asks for something with a price: save for it
	if (id in ["salvage_logic", "conveyor", "auto_baler"] or id in PACE_GARDEN_CHAIN) and GameState.get_currency("cubes").to_float() >= c:
		return true  # [pace] the helper and automation unlocks come before saving for base 3
	var fund: float = float(GameState.stats.get("notes_cubes", 0.0)) + float(GameState.stats.get("wildlife_cubes", 0.0)) - float(GameState.stats.get("bot_research_spent", 0.0))
	return c <= fund or GameState.get_currency("cubes").to_float() > maxf(c * 4.0, _research_reserve())


## Cubes the bot keeps for the next base level / robot before dipping into them for research.
func _research_reserve() -> float:
	var nxt: Dictionary = world.hub.level_def(world.hub.level + 1) if world.get("hub") != null else {}
	if world.get("hub") != null and int(world.hub.level) >= 2:
		# [pace2] mid game: a player researches with spare cubes instead of hoarding 1.5x the next base
		return float(nxt.get("cost", {}).get("cubes", 0.0)) * 0.5 + 1000.0
	return float(nxt.get("cost", {}).get("cubes", 0.0)) * 1.5 + 2000.0


func _research_pick() -> String:
	if not BenchTiers.tab_open("research"):  # [v1guide] the Research tab opens with the workbench's Mk III
		return ""
	if not Research.active().is_empty() and Research.queue().size() >= Research.max_queue():
		return ""
	var saving: bool = false
	var gr: String = _goal_research()  # [pace2] the goal on screen first
	if gr != "":
		return gr
	var need: String = _pace_research_next()  # [pace] save for the helper / automation unlock
	if need != "":
		return need if _research_ok(need) and Research.can_start(need) else ""
	var prio: Array[String] = AutoplayCampaign.research_first(world)
	prio.append_array(RESEARCH_PRIORITY)
	for id: String in prio:
		if Research.exists(id) and Research.can_start(id) and _research_ok(id):
			return id
		if id == RESEARCH_SAVE_FROM:
			saving = true
		if saving and Research.exists(id) and Research.status(id) == "available":
			return ""  # [beat] critical-path node open but not affordable yet: save Data for it
	var best: String = ""
	var best_c: float = INF
	for id: String in Research.ids():
		if Research.can_start(id) and _research_ok(id) and Research.cost(id).to_float() < best_c:
			best_c = Research.cost(id).to_float()
			best = id
	return best


## Research bookkeeping: idle time (nothing running) and starved time (idle, nodes open, no Data).
func _track_research(dt: float) -> void:
	if Research.active().is_empty():
		_research_idle_s += dt
		_research_idle_run += dt
		_research_idle_max = maxf(_research_idle_max, _research_idle_run)
		var any_open: bool = false
		for id: String in Research.ids():
			if Research.status(id) == "available":
				any_open = true
				break
		if any_open:
			_research_starved_s += dt
	else:
		_research_idle_run = 0.0


## Command zones: cleaners to the frontier, planters and waterers to the garden.
## [v8bot] Only with --autoplay-zones: the game no longer asks for zones (owner: a Scoopie just
## goes and cleans), so the pacing run plays like a player who never opens the Command view.
func _paint_zones() -> void:
	var fleet: Fleet = world.fleet
	if fleet == null:
		return
	# Land clean: Multibots on the clean crew go water the garden (Allocation board).
	if _land_left_frac() <= 0.0 and world.garden and world.garden.unlocked():
		var a: Dictionary = fleet.allocation()
		if int(a.get("clean", 0)) > 0 and fleet.move_job("clean", "water"):
			_event("allocate", {"from": "clean", "to": "water"})
	if not DevHooks.has("autoplay-zones"):
		return
	var f: HexField = world.field
	var cleaners: int = fleet.crew_size("clean") if fleet is SphereFleet else fleet.robots_with_role("clean").size()  # [v3qa] globe crew
	var want_n: int = clampi(2 + cleaners, 3, 6)
	if cleaners == 0:
		return
	var cand: Array = []
	for h: int in _hexes():
		if _land(h) and not f.is_clean(h) and h != _focus_hex:
			cand.append(h)
	var o: Vector3 = world.depot.global_position if f is SphereField and world.get("depot") != null else Vector3.ZERO  # [v3qa] the globe's centre is the planet's
	cand.sort_custom(func(a: int, b: int) -> bool: return f.hex_center(a).distance_to(o) - 8.0 * f.removed_fraction(a) < f.hex_center(b).distance_to(o) - 8.0 * f.removed_fraction(b))
	_set_zone("clean", cand.slice(0, want_n))
	var g: Garden = world.garden
	if g == null or not g.unlocked():
		return
	var garden: Array = []
	for h: int in _hexes():
		if _land(h) and f.is_clean(h) and _hex_planted(g, h).x > 0:
			garden.append(h)
	if _drips() > 0:
		_set_zone("water", garden)
	if fleet.robots_with_role("plant").size() > 0:
		var pz: Array = garden.duplicate()
		var ph: int = _pick_plant_hex(g)
		if ph >= 0 and not pz.has(ph):
			pz.append(ph)
		_set_zone("plant", pz)


func _set_zone(key: String, hexes: Array) -> void:
	var fleet: Fleet = world.fleet
	if fleet is SphereFleet:  # [v3qa] the globe crew's painted zones (what Command view B paints)
		var crew: SphereCrew = (fleet as SphereFleet).crew
		var had: Dictionary = (crew.zones.get(key, {}) as Dictionary).duplicate()
		var ch: bool = false
		for c: Variant in had:
			if not hexes.has(int(c)):
				crew.set_zone_cell(key, int(c), false)
				ch = true
		for h: Variant in hexes:
			if not had.has(int(h)):
				crew.set_zone_cell(key, int(h), true)
				ch = true
		if ch:
			_log.append({"t": _now(), "event": "zone", "key": key, "hexes": hexes})
		return
	var cur: Array = (fleet.order(key, false)["zone"] as Array).duplicate()
	var changed: bool = false
	for h: Variant in cur:
		if not hexes.has(int(h)):
			fleet.toggle_zone_hex(key, false, int(h), false)
			changed = true
	for h: Variant in hexes:
		if not cur.has(int(h)):
			fleet.toggle_zone_hex(key, false, int(h), true)
			changed = true
	if changed:
		_log.append({"t": _now(), "event": "zone", "key": key, "hexes": hexes})


func _place_tanks() -> void:
	var fleet: Fleet = world.fleet
	if _drips() == 0 or fleet.water_net == null:
		return
	var wn: WaterNet = fleet.water_net
	if wn.tanks.size() >= int(WaterNet.cfg().get("max", 6)):
		return
	var g: Garden = world.garden
	var f: HexField = world.field
	for h: int in _hexes():
		if not _land(h) or not f.is_clean(h) or _hex_planted(g, h).x == 0:
			continue
		var c: Vector3 = f.hex_center(h)
		var near: Dictionary = wn.nearest_refill(c)
		if not near.is_empty():  # [beat] no refill point at all (Dust Flats dry well): place one
			var np: Vector3 = near["pos"]
			if Vector2(np.x - c.x, np.z - c.z).length() < 14.0:
				continue
		if wn.tank_cost().to_float() * 2.0 > GameState.get_currency("cubes").to_float() or not _card_spare(wn.tank_cost().to_float()):
			return
		for off: Vector3 in [Vector3.ZERO, Vector3(2, 0, 0), Vector3(-2, 0, 0), Vector3(0, 0, 2), Vector3(0, 0, -2), Vector3(3, 0, 3)]:
			if wn.place_block_reason(c + off) == "" and wn.place_tank(c + off):
				_progress()
				_event("tank", {"hex": h, "n": wn.tanks.size()})
				return


# --- Report ---------------------------------------------------------------------------

## [beat] Robots that report busy work but haven't moved for three snapshots (3 game-min).
var _bot_pos: Dictionary = {}
var _bot_still: Dictionary = {}
var _stuck_bots: Dictionary = {}


func _robot_health() -> Dictionary:
	var counts: Dictionary = {}
	var fl: Fleet = world.fleet
	if fl == null:
		return counts
	var re := RegEx.create_from_string("[0-9]+")
	for r: Robot in fl.robots():
		var st: String = re.sub(r.status_text(), "#", true)
		counts[st] = int(counts.get(st, 0)) + 1
		var busy: bool = not (st.begins_with("idle") or st.begins_with("parked") or st.begins_with("waiting") or st.contains("nothing left") or st.contains("is clean") or st.contains("out of seeds") or st.contains("zone clean") or st.begins_with("looking for"))
		var last: Vector3 = _bot_pos.get(r.robot_name, Vector3.INF)
		if busy and last != Vector3.INF and last.distance_to(r.global_position) < 0.5:
			_bot_still[r.robot_name] = int(_bot_still.get(r.robot_name, 0)) + 1
			if int(_bot_still[r.robot_name]) >= 3 and not _stuck_bots.has(r.robot_name):
				_stuck_bots[r.robot_name] = "%s %s at %s" % [r.type_id, st, str(r.global_position.snappedf(0.1))]
				print("[Autoplay] STUCK robot %s: %s" % [r.robot_name, _stuck_bots[r.robot_name]])
		else:
			_bot_still[r.robot_name] = 0
		_bot_pos[r.robot_name] = r.global_position
	return counts


func _snapshot() -> void:
	var fl: Fleet = world.fleet
	var types: Dictionary = {}
	if fl:
		for r: Robot in fl.robots():
			types[r.type_id] = int(types.get(r.type_id, 0)) + 1
	var hl: HexLevels = world.get("hex_levels")
	var lv: Array = []
	if hl:
		for l: int in range(1, 6):
			lv.append(hl.count_at_least(l))
	var ngoals: int = world.goals.done_count() if world.get("goals") else 0
	_log.append({"t": _now(), "pos": [snappedf(world.patch.global_position.x, 0.1), snappedf(world.patch.global_position.z, 0.1)], "escapes": _escapes, "remote_shops": _remote_shops, "cubes": snappedf(GameState.get_currency("cubes").to_float(), 1.0),
		"rate": snappedf(GameState.income_rate(), 0.01), "earned": snappedf(BigNum.from_serialized(GameState.stats.get("cubes_earned_total", [0.0, 0])).to_float(), 1.0), "parts_cur": snappedf(GameState.get_currency("parts").to_float(), 0.1),  # [money]
		"parts": snappedf(GameState.get_currency("parts").to_float(), 1.0),
		"hexes": world.field.cleaned_count, "hex_levels": lv, "robots": types, "hub": int(world.hub.level),
		"task": _task, "research": Research.active_id(), "upgrades": int(GameState.stats.get("upgrades_bought", 0)),
		"bots": _robot_health(), "goals": ngoals, "stats": _stat_pick(["research_done", "plants_bloomed", "garden_stipend", "air_filtered", "robots_built", "robot_bales", "bales_recycled", "plants_planted"]),
		"planet": str(Homeward.planet_def(Homeward.current_planet()).get("id", "")), "pct": snappedf(Homeward.measure_current(), 0.001)})  # [orbC] planet restoration
	var pk: int = Homeward.current_planet()  # [orbC] pacing marks: 25% / 50% of each planet
	if pk >= 0:
		var pid: String = str(Homeward.planet_def(pk).get("id", ""))
		var pct: float = Homeward.measure_current()
		for th: int in [25, 50, 75]:
			if pct * 100.0 >= th:
				AutoplayCampaign.mark("pct%d_%s_s" % [th, pid], _now())
		# Staged pacing runs: --quit-at-pct=50 saves and stops once this planet is that restored.
		if DevHooks.has("quit-at-pct") and pct * 100.0 >= DevHooks.get_f("quit-at-pct", 50.0) and not _pct_quit:
			_pct_quit = true
			print("[autoplay] %s at %.0f%% after %.1f game min (campaign %.1f min): saving and quitting" % [pid, pct * 100.0, _now() / 60.0,
				float(GameState.stats.get("time_played", 0.0)) / 60.0])
			write_report()
			SaveManager.save_game()
			world.get_tree().quit()
	print("[Autoplay] %5.1f min cubes=%d rate=%.2f/s partscur=%.0f parts=%d hexes=%d lv=%s robots=%s hub=%d task=%s goals=%d research=%s pos=%s esc=%d" % [_now() / 60.0,  # [money]
		int(GameState.get_currency("cubes").to_float()), GameState.income_rate(), GameState.get_currency("parts").to_float(),
		GameState.parts.size(),
		world.field.cleaned_count, str(lv), str(types), int(world.hub.level), _task, ngoals, Research.active_id(), str(world.patch.global_position.snappedf(0.1)), _escapes])


func _stat_pick(keys: Array) -> Dictionary:
	var out: Dictionary = {}
	for k: String in keys:
		out[k] = snappedf(float(GameState.stats.get(k, 0.0)), 1.0)
	return out


func _gaps(times: Array[float], end_t: float) -> Array:
	var out: Array = []
	var prev: float = _start_t  # [beat] this scene's start (continued saves and rocket trips)
	var ts: Array[float] = times.duplicate()
	ts.sort()
	ts.append(end_t)
	for t: float in ts:
		if t - prev > GAP_S:
			out.append([snappedf(prev / 60.0, 0.1), snappedf(t / 60.0, 0.1), snappedf((t - prev) / 60.0, 0.1)])
		prev = maxf(prev, t)
	return out


func write_report() -> void:
	var end_t: float = _now()
	_report["game_time_s"] = end_t
	_report["game_time_min"] = snappedf(end_t / 60.0, 0.1)
	_report["cubes"] = GameState.get_currency("cubes").to_float()
	_report["earned_total"] = BigNum.from_serialized(GameState.stats.get("cubes_earned_total", [0.0, 0])).to_float()
	_report["cubes_made"] = GameState.stats.get("cubes_made", 0)
	_report["perfect_cubes"] = GameState.stats.get("perfect_cubes", 0)
	_report["hexes_cleaned"] = world.field.cleaned_count
	_report["junk_hexes"] = world.field.junk_hex_count
	_report["upgrades"] = GameState.upgrades.duplicate()
	var next_goals: Array = []
	if world.get("goals"):
		_report["goals_done"] = world.goals.done_count()
		_report["goals_total"] = world.goals.chain.size()
		for i: int in world.goals.current():
			next_goals.append(str(world.goals.chain[i]["id"]))
	_report["next_goals"] = next_goals
	_report["research_done"] = Research.done_list().duplicate()
	_report["research_idle_s"] = snappedf(_research_idle_s, 1.0)
	_report["research_idle_max_s"] = snappedf(_research_idle_max, 1.0)
	_report["research_starved_s"] = snappedf(_research_starved_s, 1.0)
	_report["parts_bought"] = _parts_bought
	_report["stuck_escapes"] = _escapes
	_report["fell_through"] = GameState.stats.get("fell_through", 0)
	_report["cubes_fell"] = GameState.stats.get("cubes_fell", 0)  # [beat]
	_report["stuck_robots"] = _stuck_bots
	_report["remote_shops"] = _remote_shops
	_report["parts_found"] = GameState.stats.get("parts_found", 0)
	_report["hub_level"] = int(world.hub.level)
	var types: Dictionary = {}
	if world.fleet:
		for r: Robot in world.fleet.robots():
			types[r.type_id] = int(types.get(r.type_id, 0)) + 1
	_report["robots"] = types
	# Gaps: stretches > 3 min with no goal completed; and with no goal and nothing new bought.
	_report["goal_gaps_min"] = _gaps(_goal_times, end_t)
	var both: Array[float] = _goal_times.duplicate()
	both.append_array(_progress_times)
	_report["dead_gaps_min"] = _gaps(both, end_t)
	_report["timeline"] = _timeline
	_report["log"] = _log
	_report["ignored_pieces"] = _ignore_piece.size()
	_report["campaign_min"] = AutoplayCampaign.timeline_min()  # [beat] milestones across stages
	_report["district"] = str(world.get("district_name"))
	var path: String = ProjectSettings.globalize_path("res://screenshots/autoplay_report.json")
	if DevHooks.get_s("save-dir", "") != "":  # [orbC] parallel staged runs keep their own report
		path = path.replace(".json", "_%s.json" % DevHooks.get_s("save-dir", "").validate_filename())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_report, "  "))
	var summary: Dictionary = _report.duplicate()
	summary.erase("timeline")
	summary.erase("log")
	print("[Autoplay] report: ", JSON.stringify(summary))

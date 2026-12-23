extends Node3D
## The islands' work before the big wind (wind_run.gd). When Lumi comes to an island that is not
## ready yet, its work is laid out on open ground near the pad, once and for good, and the jobs are
## done one after another: wind_rope.gd, wind_shutters.gd, wind_flame.gd, wind_chair.gd. A job:
##   setup(run, site, id, spec, at) - id: the prefix of its unit ids ("0:k"), spec: its row of
##     wind_run.json, at: Array[Transform3D] on the ground, y up, -z the way the wind blows;
##     one place for rope things each and for a lamp each, one for a hut or a chair
##   focus() -> {"pos", "way"}: where E is due next
## Saved: state.places[site] = [[[x, y, z] unit direction ..] per job].

const FILES: Dictionary = {"rope": "wind_rope.gd", "shutters": "wind_shutters.gd", "flame": "wind_flame.gd", "chair": "wind_chair.gd"}
const DIR: String = "res://planet/planets/tidewell/"
const POLL_S: float = 0.4
const RING_M: float = 5.0
const SHORE_M: float = 3.0
const DRY_M: float = 0.14
const LOOK_USEC: int = 5000

var run: Node3D
var jobs: Array[Node3D] = []
var site: int = -1
var _wait: float = 0.0
var _laying: bool = false


func _init() -> void:
	name = "WindWork"


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _laying:
		return
	_wait = POLL_S
	var here: int = run.purpose().site
	if here != site:
		_leave()
		site = here
	if jobs.is_empty() and site > 0 and not run.row(site).is_empty() and (run.phase() in ["ready", "watch", "shore", "lamp", "over"]):
		var p: SitePrefab = run.purpose().sm.prefab(site)
		if p != null and p.is_built:
			_arrive()


func _leave() -> void:
	for j: Node3D in jobs:
		j.queue_free()
	jobs.clear()


func _arrive() -> void:
	_laying = true
	var at: int = site
	var places: Dictionary = run.state["places"]
	if not places.has(str(at)):
		var found: Array = await _plan(at)
		places[str(at)] = found
		run.save()
	if run.purpose().site == at:
		var row: Dictionary = run.row(at)
		for i: int in (row["work"] as Array).size():
			_put(at, i, row["work"][i], places[str(at)][i])
	_laying = false


func _put(at: int, i: int, spec: Dictionary, dirs: Array) -> void:
	var job: Node3D = (load(DIR + str(FILES[spec["do"]])) as GDScript).new()
	add_child(job)
	var frames: Array[Transform3D] = []
	for v: Array in dirs:
		frames.append(frame_at(Vector3(v[0], v[1], v[2])))
	job.call("setup", run, at, str(i), spec, frames)
	jobs.append(job)


## On the ground (or the base's deck) at a direction, y up, -z down the wind.
func frame_at(dir: Vector3) -> Transform3D:
	var up: Vector3 = dir.normalized()
	var on: Vector3 = (run.sky.call("wind_dir", up * run.mail.lane.radius) as Vector3).slide(up).normalized()
	return Transform3D(SphereMath.basis_from_up_fwd(up, on), terrain().ground(up))


func terrain() -> SphereTerrain:
	return (run.world().get("orbit").get("globe") as OrbitPlanet).terrain


## Places round the pad, the nearest first: free of buildings, level, off the water, with room round
## each and between them; hexes that are clean already come first.
func _plan(at: int) -> Array:
	var cfg: Dictionary = run.cfg
	var grid: SphereGrid = run.mail.lane.grid
	var cells: SphereCells = run.mail.lane.cells
	var reach: TargetReach = TargetReach.for_field(run.world().get("field") as SphereField)
	var pad: Transform3D = run.purpose().sm.pad_xf(at)
	var up: Vector3 = pad.origin.normalized()
	var side: Vector3 = pad.basis.x.slide(up).normalized()
	var spots: Array = []  # [cost, dir]
	var m: float = float(cfg["near"])
	while m < float(cfg["far"]):
		var n: int = int(TAU * m / RING_M)
		for k: int in n:
			var dir: Vector3 = (up + side.rotated(up, TAU * k / n) * m / grid.radius_m).normalized()
			var c: int = grid.cell_at_exact(dir * grid.radius_m)
			if cells.state[c] != run.mail.lane.WATER:
				spots.append([m + (60.0 if cells.is_dirty(c) else 0.0), dir])
		m += RING_M
	spots.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Array = []
	var took: Array = []  # [dir, room]
	for spec: Dictionary in run.row(at)["work"]:
		var room: float = float(cfg["room"][spec["do"]])
		var want: int = int(spec["n"]) if spec["do"] in ["rope", "flame"] else 1
		var mine: Array = []
		var on_beach: bool = spec["do"] in ["shutters", "chair"]  # these find the base's own beach under them
		for loose: float in [1.0, 0.7, 0.45]:  # a crowded island: a little closer
			var t0: int = Time.get_ticks_usec()
			for e: Array in spots:
				if mine.size() >= want:
					break
				if Time.get_ticks_usec() - t0 > LOOK_USEC:
					await get_tree().process_frame
					t0 = Time.get_ticks_usec()
				var dir: Vector3 = e[1]
				if not _dry(at, dir, on_beach):
					continue
				if spec["do"] == "flame" and not mine.is_empty() and not _in_step(dir, mine[-1], float(cfg["gap"]), loose, grid.radius_m):
					continue
				if _clear(dir, room * loose, took, reach, grid.radius_m):
					mine.append([dir.x, dir.y, dir.z])
					took.append([dir, room * loose])
			if mine.size() >= want:
				break
		if mine.size() < want:
			push_warning("[tw-wind] site %d: %d of %d places for %s" % [at, mine.size(), want, spec["do"]])
			while mine.size() < want:  # never a chapter that cannot end: the last places share one
				mine.append(mine[-1] if not mine.is_empty() else [up.x + side.x * 0.02, up.y + side.y * 0.02, up.z + side.z * 0.02])
		out.append(mine)
	return out


## Off the sea a base draws round itself, which the globe's cells know nothing of.
func _dry(at: int, dir: Vector3, on_beach: bool) -> bool:
	for n: Node in run.purpose().sm.prefab(at).find_children("TideSite_*", "", true, false):
		var isle: TideSite = n as TideSite
		if isle == null:
			continue
		var p: Vector3 = isle.to_local(terrain().ground(dir))
		if Vector2(p.x, p.z).length() < isle.radius + SHORE_M and not (on_beach and isle.bed_at(p.x, p.z).x > DRY_M):
			return false
	return true


## The next lamp lies a walk away from the last one, not across the island.
func _in_step(dir: Vector3, last: Array, gap: float, loose: float, r: float) -> bool:
	var d: float = dir.angle_to(Vector3(last[0], last[1], last[2])) * r
	return d > gap * loose and d < gap * 2.2 / loose


func _clear(dir: Vector3, room: float, took: Array, reach: TargetReach, r: float) -> bool:
	for t: Array in took:
		if dir.angle_to(t[0]) * r < room + float(t[1]) + 1.0:
			return false
	if not reach.is_free(dir):
		return false
	var solids: Callable = run.mail.lane.solids  # what stands between the bases (outskirts_field.gd)
	if solids.is_valid():
		for s: Array in solids.call(dir, room + 12.0):
			if dir.angle_to(s[0]) * r < float(s[1]) + room:
				return false
	var on: Vector3 = SphereGrid.frame(dir).z
	var low: float = INF
	var high: float = -INF
	for k: int in 8:
		var p: Vector3 = (dir + on.rotated(dir, TAU * k / 8.0) * room / r).normalized()
		if not reach.is_free(p):
			return false
		var h: float = terrain().ground(p).length()
		low = minf(low, h)
		high = maxf(high, h)
	return high - low < room * 0.35 and reach.reach(terrain().ground(dir)) == ""


# --- For the card ---------------------------------------------------------------------------------

## The job in hand: the first with something left.
func job_now() -> int:
	var row: Dictionary = run.row(site)
	if row.is_empty() or jobs.is_empty():
		return -1
	for i: int in jobs.size():
		for k: int in int(row["work"][i]["n"]):
			if not run.unit_done(site, "%d:%d" % [i, k]):
				return i
	return -1


func is_now(job: String) -> bool:
	return str(job_now()) == job


func focus() -> Dictionary:
	var i: int = job_now()
	if i < 0 or run.is_ready(site):
		return {}
	var f: Dictionary = jobs[i].call("focus")
	if not f.get("pos") is Vector3:
		return f
	var c: int = run.mail.lane.grid.cell_at_exact(f["pos"])
	var field: HexField = run.world().get("field") as HexField
	f["hex"] = c if field != null and not field.is_clean(c) else -1
	return f

class_name SphereSwarm
extends RefCounted
## [smove] Neighbour lookup for SphereBots plus static obstacles. A coarse bucket grid on the
## unit cube (direction -> face cell) keeps it O(n) for a few hundred nearby bots; far bots are
## records in SphereCrewSim, not here.

var surface: SphereSurface
var bots: Array[SphereBot] = []
## Static obstacles: [[unit dir, radius_m], ...] (rocks, buildings, Lumi).
var obstacles: Array = []
## Lumi as the robots meet him, [unit dir, radius_m]: empty while he is away (in a film, a rocket). `lumi_at` is
## where he is in any case. `ground`: bodies that are floor, no wall (BotSolids fills all three).
var lumi: Array = []
var lumi_at := Vector3.ZERO
var lumi_pos := Vector3.ZERO
var ground: Array[RID] = []
## The trash heaps round Lumi, as obstacles are ([dir, radius_m]). A new list each time one changes.
var heaps: Array = []
var bucket_m: float = 16.0
var _buckets: Dictionary = {}
var _frame: int = -1


func _init(p_surface: SphereSurface) -> void:
	surface = p_surface


func add(b: SphereBot) -> void:
	bots.append(b)
	b.swarm = self


func remove(b: SphereBot) -> void:
	bots.erase(b)
	_nearby.erase(b)
	if b.swarm == self:
		b.swarm = null


func _key(d: Vector3) -> Vector3i:
	var s: float = surface.radius / bucket_m
	return Vector3i(floori(d.x * s), floori(d.y * s), floori(d.z * s))


func _rebuild() -> void:
	var f: int = Engine.get_process_frames()
	if f == _frame:
		return
	_frame = f
	_buckets.clear()
	for b: SphereBot in bots:
		var k: Vector3i = _key(b.dir)
		if not _buckets.has(k):
			_buckets[k] = []
		(_buckets[k] as Array).append(b)


## How far a robot may have driven since this frame's buckets were filled (m).
const DRIVEN_M: float = 2.0


## [orbC] The other bots within `radius_m` (bucketed; the exact distance is tested here): the bots
## themselves, as their heading and speed matter for avoidance.
## [perf] A match is within radius_m along each axis too, so only the buckets that far away are
## looked up, about 11 of the 27 round it for the 8 m every robot asks for, and in the same order.
func neighbor_bots(me: SphereBot, radius_m: float) -> Array[SphereBot]:
	_rebuild()
	var out: Array[SphereBot] = []
	var d: Vector3 = me.dir
	var k: Vector3i = _key(d)
	var lim: float = radius_m / surface.radius
	var s: float = surface.radius / bucket_m
	var reach: float = (radius_m + DRIVEN_M) / bucket_m
	var y0: int = maxi(floori(d.y * s - reach), k.y - 1)
	var y1: int = mini(floori(d.y * s + reach), k.y + 1)
	var z0: int = maxi(floori(d.z * s - reach), k.z - 1)
	var z1: int = mini(floori(d.z * s + reach), k.z + 1)
	for x: int in range(maxi(floori(d.x * s - reach), k.x - 1), mini(floori(d.x * s + reach), k.x + 1) + 1):
		for y: int in range(y0, y1 + 1):
			for z: int in range(z0, z1 + 1):
				var arr: Variant = _buckets.get(Vector3i(x, y, z))
				if arr == null:
					continue
				for b: SphereBot in arr:
					if b != me and d.angle_to(b.dir) < lim:
						out.append(b)
	return out


## [perf] Late game every near robot asks this each frame over a few hundred building circles (the
## crew's list for the sites near Lumi): ~30 linear scans a frame. Past OBS_LINEAR obstacles the
## list is bucketed (rebuilt when the crew hands over a new list, every 2 s) and only the
## buckets within reach are tested, with the same test, in list order: the same answer.
const OBS_LINEAR: int = 48
const OBS_BUCKET_M: float = 24.0
var _obs_src: Array = []
var _obs_n: int = -1
var _obs_buckets: Dictionary = {}  # Vector3i -> PackedInt32Array of indices into obstacles
var _obs_rmax: float = 0.0


## A robot asks about the same waypoint every frame until it gets there: the last answers are kept
## until the crew hands over a new list. Callers only read them.
const KEPT_ANSWERS: int = 256
var _answers: Dictionary = {}  # Vector4(direction, radius) -> the obstacles
var _answers_src: Array = []
var _answers_n: int = -1


func obstacles_near(d: Vector3, radius_m: float) -> Array:
	if not is_same(_answers_src, obstacles) or _answers_n != obstacles.size() or _answers.size() >= KEPT_ANSWERS:
		_answers_src = obstacles
		_answers_n = obstacles.size()
		_answers.clear()
	var key := Vector4(d.x, d.y, d.z, radius_m)
	var known: Variant = _answers.get(key)
	if known == null:
		known = _find_near(d, radius_m)
		_answers[key] = known
	return known


func _find_near(d: Vector3, radius_m: float) -> Array:
	var out: Array = []
	var lim: float = radius_m / surface.radius
	if obstacles.size() <= OBS_LINEAR or d.length_squared() < 1e-12:
		for o: Array in obstacles:
			if d.angle_to(o[0]) < lim + float(o[1]) / surface.radius:
				out.append(o)
		return out
	if not is_same(_obs_src, obstacles) or _obs_n != obstacles.size():
		_index_obstacles()
	# A match is closer than radius_m + its own radius along the ground, so within that straight
	# line too: each axis of the bucket key differs by at most reach / bucket + 1.
	var s: float = surface.radius / OBS_BUCKET_M
	var dn: Vector3 = d.normalized()  # the key is the direction's (the test itself takes d as given)
	var k: Vector3i = Vector3i(floori(dn.x * s), floori(dn.y * s), floori(dn.z * s))
	var n: int = floori((radius_m + _obs_rmax) / OBS_BUCKET_M) + 1
	var idx := PackedInt32Array()
	for dx: int in range(-n, n + 1):
		for dy: int in range(-n, n + 1):
			for dz: int in range(-n, n + 1):
				var arr: Variant = _obs_buckets.get(k + Vector3i(dx, dy, dz))
				if arr != null:
					idx.append_array(arr)
	idx.sort()
	for i: int in idx:
		var o: Array = obstacles[i]
		if d.angle_to(o[0]) < lim + float(o[1]) / surface.radius:
			out.append(o)
	return out


## The same answer for a robot that asks every frame: what is round it is looked up a little wider
## and kept until it has driven that margin, or the crew hands over a new list.
const NEARBY_M: float = 12.0
const NEARBY_MARGIN_M: float = 3.0
var _nearby: Dictionary = {}  # SphereBot -> [direction it was looked up from, the obstacles]
var _nearby_src: Array = []
var _nearby_n: int = -1


func obstacles_round(me: SphereBot, radius_m: float) -> Array:
	if radius_m > NEARBY_M or obstacles.size() <= OBS_LINEAR:
		return obstacles_near(me.dir, radius_m)
	if not is_same(_nearby_src, obstacles) or _nearby_n != obstacles.size():
		_nearby_src = obstacles
		_nearby_n = obstacles.size()
		_nearby.clear()
	var kept: Array = _nearby.get(me, [])
	if kept.is_empty() or me.dir.distance_to(kept[0]) * surface.radius > NEARBY_MARGIN_M * 0.9:
		kept = [me.dir, obstacles_near(me.dir, NEARBY_M + NEARBY_MARGIN_M)]
		_nearby[me] = kept
	var lim: float = radius_m / surface.radius
	var out: Array = []
	for o: Array in kept[1]:
		if me.dir.angle_to(o[0]) < lim + float(o[1]) / surface.radius:
			out.append(o)
	return out


func _index_obstacles() -> void:
	_obs_src = obstacles
	_obs_n = obstacles.size()
	_obs_buckets = {}
	_obs_rmax = 0.0
	var s: float = surface.radius / OBS_BUCKET_M
	for i: int in obstacles.size():
		var o: Array = obstacles[i]
		var od: Vector3 = (o[0] as Vector3).normalized()
		_obs_rmax = maxf(_obs_rmax, float(o[1]))
		var k: Vector3i = Vector3i(floori(od.x * s), floori(od.y * s), floori(od.z * s))
		var pa: PackedInt32Array = _obs_buckets.get(k, PackedInt32Array())
		pa.append(i)
		_obs_buckets[k] = pa

class_name SphereSwarm
extends RefCounted
## [smove] Neighbour lookup for SphereBots plus static obstacles. A coarse bucket grid on the
## unit cube (direction -> face cell) keeps it O(n) for a few hundred nearby bots; far bots are
## records in SphereCrewSim, not here.

var surface: SphereSurface
var bots: Array[SphereBot] = []
## Static obstacles: [[unit dir, radius_m], ...] (rocks, buildings, Lumi).
var obstacles: Array = []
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


## Unit directions of other bots within `radius_m` (bucketed; exact distance filtered later).
func neighbors(me: SphereBot, radius_m: float) -> Array:
	_rebuild()
	var out: Array = []
	var k: Vector3i = _key(me.dir)
	var lim: float = radius_m / surface.radius
	for dx: int in [-1, 0, 1]:
		for dy: int in [-1, 0, 1]:
			for dz: int in [-1, 0, 1]:
				var arr: Variant = _buckets.get(k + Vector3i(dx, dy, dz))
				if arr == null:
					continue
				for b: SphereBot in arr:
					if b != me and me.dir.angle_to(b.dir) < lim:
						out.append(b.dir)
	return out


## [orbC] Like neighbors(), but the bots themselves (their heading and speed matter for avoidance).
func neighbor_bots(me: SphereBot, radius_m: float) -> Array[SphereBot]:
	_rebuild()
	var out: Array[SphereBot] = []
	var k: Vector3i = _key(me.dir)
	var lim: float = radius_m / surface.radius
	for dx: int in [-1, 0, 1]:
		for dy: int in [-1, 0, 1]:
			for dz: int in [-1, 0, 1]:
				var arr: Variant = _buckets.get(k + Vector3i(dx, dy, dz))
				if arr == null:
					continue
				for b: SphereBot in arr:
					if b != me and me.dir.angle_to(b.dir) < lim:
						out.append(b)
	return out


func obstacles_near(d: Vector3, radius_m: float) -> Array:
	var out: Array = []
	var lim: float = radius_m / surface.radius
	if obstacles.size() < OB_INDEX_MIN or d.length_squared() < 1e-12:
		for o: Array in obstacles:
			if d.angle_to(o[0]) < lim + float(o[1]) / surface.radius:
				out.append(o)
		return out
	# [frame-cpu] Only the obstacles filed in the buckets round `d` are tested (the same test, in
	# list order, so the same answer): each robot asked this of every building circle near Lumi
	# every frame (~0.1 ms a call late in the game).
	_ob_index()
	var q: Vector3 = d.normalized() * surface.radius
	var r: float = radius_m + OB_PAD_M
	var lo := Vector3i(floori((q.x - r) / bucket_m), floori((q.y - r) / bucket_m), floori((q.z - r) / bucket_m))
	var hi := Vector3i(floori((q.x + r) / bucket_m), floori((q.y + r) / bucket_m), floori((q.z + r) / bucket_m))
	if (hi.x - lo.x + 1) * (hi.y - lo.y + 1) * (hi.z - lo.z + 1) > obstacles.size():  # a long query: the plain walk is cheaper
		for o: Array in obstacles:
			if d.angle_to(o[0]) < lim + float(o[1]) / surface.radius:
				out.append(o)
		return out
	var cand: Array = []
	for x: int in range(lo.x, hi.x + 1):
		for y: int in range(lo.y, hi.y + 1):
			for z: int in range(lo.z, hi.z + 1):
				var arr: Variant = _ob_buckets.get(Vector3i(x, y, z))
				if arr != null:
					cand.append_array(arr)
	if cand.is_empty():
		return out
	cand.sort()
	var last: int = -1
	for i: int in cand:
		if i == last:
			continue
		last = i
		var o: Array = obstacles[i]
		if d.angle_to(o[0]) < lim + float(o[1]) / surface.radius:
			out.append(o)
	return out


## [frame-cpu] Below this many obstacles the plain walk is as cheap as the buckets.
const OB_INDEX_MIN: int = 32
## Slack (m) on both boxes, far above float error: a circle is filed in every bucket its box
## (centre on the sphere, half-size its radius) touches, a query reads every bucket its box (half-size
## its radius) touches. Two circles closer along the ground than the sum of their radii are closer
## in a straight line too, so their boxes overlap and share a bucket: nothing in range is missed.
const OB_PAD_M: float = 1.0
var _ob_src: Array = []
var _ob_n: int = -1
var _ob_key := Vector2.ZERO
var _ob_buckets: Dictionary = {}  # Vector3i -> Array of obstacle indices


## Files the obstacle circles into buckets of bucket_m; made again when the list changes. SphereCrew
## sets a new list every 2 s, mostly of the same circles: then the buckets are kept.
func _ob_index() -> void:
	var key := Vector2(bucket_m, surface.radius)
	if is_same(_ob_src, obstacles) and _ob_n == obstacles.size() and _ob_key == key:
		return
	if _ob_n == obstacles.size() and _ob_key == key:
		var same: bool = true
		for i: int in _ob_n:
			if not is_same(_ob_src[i], obstacles[i]):
				same = false
				break
		if same:
			_ob_src = obstacles
			return
	_ob_src = obstacles
	_ob_n = obstacles.size()
	_ob_key = key
	_ob_buckets.clear()
	for i: int in obstacles.size():
		var o: Array = obstacles[i]
		var p: Vector3 = (o[0] as Vector3).normalized() * surface.radius
		var r: float = float(o[1]) + OB_PAD_M
		for x: int in range(floori((p.x - r) / bucket_m), floori((p.x + r) / bucket_m) + 1):
			for y: int in range(floori((p.y - r) / bucket_m), floori((p.y + r) / bucket_m) + 1):
				for z: int in range(floori((p.z - r) / bucket_m), floori((p.z + r) / bucket_m) + 1):
					var k := Vector3i(x, y, z)
					if not _ob_buckets.has(k):
						_ob_buckets[k] = []
					(_ob_buckets[k] as Array).append(i)

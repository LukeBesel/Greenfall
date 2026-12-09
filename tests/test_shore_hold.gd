extends GutTest
## [lake] A key held at the water's edge. Lumi stood dead beside the lake with a key held (the
## Mac build's walk_opening_spots step, about every second run): flush against the waterline next
## to a corner of the lake, the key's way cut the corner's tip. The shore rule looks 2 cm ahead at
## the nearest and called the way free; his first step from rest is 1 mm, into the tip; he was put
## back with no speed, and that happened again on every tick of the held key.
## These play the per-tick rule of player/patch.gd `_move` (shore_clamp_at, a motor that eases
## his speed, shore_settle) on drawn shores.

const DT: float = 1.0 / 120.0
const SPEED: float = 4.6
const ACCEL: float = 15.0
const PROBE: float = 0.9 + SPEED * DT * 4.0

var _wet_ticks: int = 0
var _still_ticks: int = 0
var _path: float = 0.0


## Holds the key `raw` (length 1) for `secs` from `pos` with ground speed `hv`: where he ends.
func _hold(pos: Vector3, raw: Vector3, secs: float, water: Callable, hv: Vector3 = Vector3.ZERO) -> Vector3:
	_wet_ticks = 0
	_still_ticks = 0
	_path = 0.0
	for i: int in int(round(secs / DT)):
		var way: Vector3 = Patch.shore_clamp_at(pos, Vector3.UP, raw, PROBE, water)
		hv = hv.move_toward(way * SPEED, ACCEL * DT)
		var to: Vector3 = pos + hv * DT
		if bool(water.call(to)):
			var r: Array = Patch.shore_settle(pos, to, hv, Vector3.UP, way, water)
			to = r[0]
			hv = r[1]
		if bool(water.call(to)):
			_wet_ticks += 1
		if way.length() > 0.01 and to.distance_to(pos) < 1e-6:
			_still_ticks += 1
		_path += to.distance_to(pos)
		pos = to
	return pos


# The lake fills the corner x > 0, z > 0: its tip is at the origin. He stands half a millimetre
# from the edge x = 0, 8 mm from the tip, and the key points past the tip (a little into the lake's
# side): the way is in the water from 2 mm to 8 mm ahead and on land from there on.
func test_a_key_past_a_corner_tip_moves_him() -> void:
	var lake: Callable = func(p: Vector3) -> bool: return p.x > 0.0 and p.z > 0.0
	var from := Vector3(-0.0005, 0.0, 0.008)
	var key: Vector3 = Vector3(0.29, 0.0, -0.96).normalized()
	assert_false(bool(lake.call(from)), "(set-up) he stands on land")
	assert_true(bool(lake.call(from + key * 0.005)), "(set-up) the corner's tip is in the key's way")
	assert_eq(Patch.shore_clamp_at(from, Vector3.UP, key, PROBE, lake), key, "(set-up) the shore rule calls the key's way free")
	var end: Vector3 = _hold(from, key, 0.8, lake)
	assert_eq(_wet_ticks, 0, "never in the lake")
	assert_gt(end.distance_to(from), 1.5, "the key held 0.8 s takes him on (he stood dead: under 1 cm)")
	assert_eq(_still_ticks, 0, "no tick with a free way and no step")


# The same corner from every side: wherever he stands on its edges, whichever of 16 ways the key
# points, a free way is a way he goes.
func test_no_dead_spot_round_a_corner() -> void:
	var lake: Callable = func(p: Vector3) -> bool: return p.x > 0.0 and p.z > 0.0
	var dead: Array[String] = []
	for along: float in [0.002, 0.008, 0.015, 0.03, 0.1]:
		for off: float in [0.0002, 0.0005, 0.002, 0.01]:
			for from: Vector3 in [Vector3(-off, 0.0, along), Vector3(along, 0.0, -off), Vector3(-off, 0.0, -off)]:
				for k: int in 16:
					var key: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 16.0)
					var free: float = Patch.shore_clamp_at(from, Vector3.UP, key, PROBE, lake).length()
					var end: Vector3 = _hold(from, key, 0.8, lake)
					if _wet_ticks > 0:
						dead.append("WET from %s key %d" % [str(from), k])
					elif free > 0.05 and _path < 0.25 * SPEED * free * 0.8:
						dead.append("from (%.4f, %.4f) key %d: free %.2f, went %.3f m" % [from.x, from.z, k, free, _path])
	assert_eq(dead.size(), 0, "dead or wet pushes round a lake corner: %s" % ", ".join(dead.slice(0, 6)))


# Speed that points into the lake (a boost let go, a turn still easing) with the key along the
# shore: he keeps going along the shore instead of stopping dead at the waterline every tick.
func test_speed_into_the_lake_slides_along_it() -> void:
	var lake: Callable = func(p: Vector3) -> bool: return p.x > 1.0
	var from := Vector3(0.99, 0.0, 0.0)
	var end: Vector3 = _hold(from, Vector3(0.0, 0.0, -1.0), 0.8, lake, Vector3(4.0, 0.0, -1.0))
	assert_eq(_wet_ticks, 0, "never in the lake")
	assert_eq(_still_ticks, 0, "no tick stood still")
	assert_gt(from.z - end.z, 2.0, "0.8 s along the shore: on his way (%.2f m)" % (from.z - end.z))


# No way at all (the key straight into the lake, speed into it): he stops on land.
func test_no_way_still_stops_on_land() -> void:
	var lake: Callable = func(p: Vector3) -> bool: return p.x > 1.0
	var end: Vector3 = _hold(Vector3(0.99, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), 0.8, lake, Vector3(6.0, 0.0, 0.0))
	assert_eq(_wet_ticks, 0, "never in the lake")
	assert_lt(end.x, 1.0, "on land")
	assert_lt(_path, 0.5, "he stays by the water (straight in is +-85 degrees of crawl at the most)")

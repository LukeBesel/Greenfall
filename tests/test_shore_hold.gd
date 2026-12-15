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
var _allowed: float = 0.0  # what the rule let him go, tick by tick (m)
var _flips: int = 0        # the slide changed sides
var _late_path: float = 0.0  # the last second: ground covered
var _late_from := Vector3.ZERO
var _wet_cells: Dictionary = {}


## Holds the key `raw` (length 1) for `secs` from `pos` with ground speed `hv`: where he ends.
## `held` true = the game's rule for a held key (Patch.shore_way, with its memory); false = the
## rule asked afresh on every tick (Patch.shore_clamp_at), as it was. `shove` = something else
## moves him that far on every tick (a collider he overlaps, a steep bank).
func _hold(pos: Vector3, raw: Vector3, secs: float, water: Callable, hv: Vector3 = Vector3.ZERO, held: bool = true, shove: Vector3 = Vector3.ZERO) -> Vector3:
	_wet_ticks = 0
	_still_ticks = 0
	_path = 0.0
	_allowed = 0.0
	_flips = 0
	_late_path = 0.0
	var state: Dictionary = {}
	var side: int = 0
	var n: int = int(round(secs / DT))
	for i: int in n:
		var way: Vector3 = Patch.shore_way(state, pos, Vector3.UP, raw, PROBE, water) if held else Patch.shore_clamp_at(pos, Vector3.UP, raw, PROBE, water)
		if way.length() > 0.001 and not way.is_equal_approx(raw):
			var s: int = 1 if raw.cross(way).y > 0.0 else -1
			if s == -side:
				_flips += 1
			side = s
		hv = hv.move_toward(way * SPEED, ACCEL * DT)
		var to: Vector3 = pos + hv * DT + shove
		if bool(water.call(to)):
			var r: Array = Patch.shore_settle(pos, to, hv, Vector3.UP, way, water, DT)
			to = r[0]
			hv = r[1]
		if bool(water.call(to)):
			_wet_ticks += 1
		if way.length() > 0.01 and to.distance_to(pos) < 1e-6:
			_still_ticks += 1
		_path += to.distance_to(pos)
		_allowed += way.length() * SPEED * DT
		if i == n - 120:
			_late_from = to
		if i >= n - 120:
			_late_path += to.distance_to(pos)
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
# points, he goes at least half of what the rule lets him go (he starts from rest).
func test_no_dead_spot_round_a_corner() -> void:
	var lake: Callable = func(p: Vector3) -> bool: return p.x > 0.0 and p.z > 0.0
	var dead: Array[String] = []
	for along: float in [0.002, 0.008, 0.015, 0.03, 0.1]:
		for off: float in [0.0002, 0.0005, 0.002, 0.01]:
			for from: Vector3 in [Vector3(-off, 0.0, along), Vector3(along, 0.0, -off), Vector3(-off, 0.0, -off)]:
				for k: int in 16:
					var key: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 16.0)
					_hold(from, key, 0.8, lake)
					if _wet_ticks > 0:
						dead.append("WET from %s key %d" % [str(from), k])
					elif _still_ticks > 0 or (_allowed > 0.05 and _path < 0.5 * _allowed):
						dead.append("from (%.4f, %.4f) key %d: the rule let him go %.3f m, he went %.3f m, %d ticks stood still" % [from.x, from.z, k, _allowed, _path, _still_ticks])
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


# Something shoves him into the lake on every tick (in play: a collider he overlapped on a steep
# bank moved him 0.5 m a tick). Put back with no speed he never left; now he walks out of it.
func test_shoved_into_the_lake_he_walks_out() -> void:
	var lake: Callable = func(p: Vector3) -> bool: return p.x > 1.0
	var from := Vector3(0.9, 0.0, 0.0)
	var end: Vector3 = _hold(from, Vector3(0.0, 0.0, -1.0), 0.8, lake, Vector3.ZERO, true, Vector3(0.5, 0.0, 0.0))
	assert_eq(_wet_ticks, 0, "never in the lake")
	assert_eq(_still_ticks, 0, "no tick stood still")
	assert_gt(from.z - end.z, 2.0, "0.8 s along the shore: on his way (%.2f m)" % (from.z - end.z))


# --- A bend of a six-sided shoreline --------------------------------------------------------------

## The lake as the game has it: whole hexes (4 m to a corner, pointy side to z) of a flat grid.
func _hex_lake(p: Vector3) -> bool:
	var x: float = (sqrt(3.0) / 3.0 * p.x - 1.0 / 3.0 * p.z) / 4.0
	var z: float = (2.0 / 3.0 * p.z) / 4.0
	var y: float = -x - z
	var rx: float = round(x)
	var ry: float = round(y)
	var rz: float = round(z)
	if absf(rx - x) > absf(ry - y) and absf(rx - x) > absf(rz - z):
		rx = -ry - rz
	elif absf(ry - y) <= absf(rz - z):
		rz = -rx - ry
	return _wet_cells.has(Vector2i(int(rx), int(rz)))


# Two lake hexes with a notch of land between them, the key held into the notch. Asked afresh on
# every tick the rule swapped +85 and -85 degrees every few centimetres: he shuffled on the spot
# (6 cm gone in 1.5 s of the 60 cm the rule let him). With its memory the rule picks a side and
# keeps it, and where both sides end in water he stands.
func test_no_shuffle_in_a_bend_of_the_shore() -> void:
	var cases: Array = [
		[[Vector2i(-1, 0), Vector2i(0, -1)], Vector3(-2.492, 0.0, -2.327), Vector3(-0.4633, 0.0, -0.8862)],
		[[Vector2i(1, 0), Vector2i(0, 0), Vector2i(0, 1)], Vector3(7.707, 0.0, 4.024), Vector3(-0.7341, 0.0, -0.6791)],
		[[Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(-1, 1)], Vector3(-3.083, 0.0, 1.243), Vector3(-0.9802, 0.0, 0.1981)],
	]
	for c: Array in cases:
		_wet_cells.clear()
		for cell: Vector2i in c[0]:
			_wet_cells[cell] = true
		var from: Vector3 = c[1]
		var key: Vector3 = (c[2] as Vector3).normalized()
		assert_false(_hex_lake(from), "(set-up) he stands on land")
		_hold(from, key, 3.0, _hex_lake, Vector3.ZERO, false)
		assert_gt(_flips, 5, "(set-up) asked afresh on every tick the slide swaps sides again and again at %s (%d times in 3 s)" % [str(from), _flips])
		var end: Vector3 = _hold(from, key, 3.0, _hex_lake)
		assert_eq(_wet_ticks, 0, "never in the lake")
		assert_lt(_flips, 3, "a held key keeps its side at %s (swapped %d times in 3 s)" % [str(from), _flips])
		var net: float = end.distance_to(_late_from)
		assert_true(_late_path < 0.01 or net > 0.6 * _late_path, "the last second at %s he stands or he goes, no shuffle: %.3f m of ground for %.3f m gone" % [str(from), _late_path, net])


# Between two lake hexes, the key held at the notch: one side ends in water, then the other, a
# stride apart. He stands there (no walking to and fro), and a key turned another way sets him off.
func test_a_pocket_of_the_shore() -> void:
	_wet_cells = {Vector2i(-1, -1): true, Vector2i(-1, 0): true}
	var state: Dictionary = {}
	var pos := Vector3(-0.865, 0.0, -3.641)
	var key: Vector3 = Vector3(-0.9679, 0.0, 0.2512).normalized()
	var hv := Vector3.ZERO
	var late: float = 0.0
	for i: int in 600:
		var way: Vector3 = Patch.shore_way(state, pos, Vector3.UP, key, PROBE, _hex_lake)
		hv = hv.move_toward(way * SPEED, ACCEL * DT)
		var to: Vector3 = pos + hv * DT
		if _hex_lake(to):
			var r: Array = Patch.shore_settle(pos, to, hv, Vector3.UP, way, _hex_lake, DT)
			to = r[0]
			hv = r[1]
		assert_false(_hex_lake(to), "never in the lake")
		if i >= 480:
			late += to.distance_to(pos)
		pos = to
	assert_true(bool(state.get("pocket", false)), "(set-up) held at the notch for 5 s he is in a pocket of the shore")
	assert_lt(late, 0.01, "he stands there (%.3f m in the last second)" % late)
	assert_eq(Patch.shore_way(state, pos, Vector3.UP, key, PROBE, _hex_lake), Vector3.ZERO, "the same key: he stands")
	var across: Vector3 = key.rotated(Vector3.UP, deg_to_rad(60.0))
	var out: Vector3 = Patch.shore_way(state, pos, Vector3.UP, across, PROBE, _hex_lake)
	assert_eq(out, Patch.shore_way({}, pos, Vector3.UP, across, PROBE, _hex_lake), "a key 60 degrees round: the rule starts afresh")
	var back: Vector3 = -key
	assert_eq(Patch.shore_way(state, pos, Vector3.UP, back, PROBE, _hex_lake), back, "the key away from the lake: straight off")


func test_only_a_sustained_push_uses_the_hover_jets_lesson() -> void:
	var p := Patch.new()
	autofree(p)
	var flags := GameState.flags
	GameState.flags = {}
	for i: int in 3:
		p._shore_hint(true, 0.16)
		p._shore_hint(false, DT)
	assert_false(GameState.flags.has("shore_hint"), "separate glancing contacts do not accumulate")
	p._shore_hint(true, 0.3)
	assert_false(GameState.flags.has("shore_hint"))
	p._shore_hint(true, 0.11)
	assert_true(GameState.flags.has("shore_hint"), "a held direction into the lake still explains Hover Jets")
	GameState.flags = flags

extends RefCounted
## [late works] The Hanging Gardens' plan: heights, columns, terrace edges and lamps, in metres. The hall runs
## along Z (17.5 the gate, -21 the fan); the old pouring channel comes down its middle.

const F0 := 0.7    ## the hall's floor
const L1 := 4.5    ## first terrace
const L2 := 8.3
const L3 := 12.1
const L4 := 15.9   ## the roof terrace
const LEVELS: Array[float] = [F0, L1, L2, L3, L4]
const COLS: Array[float] = [15.0, 8.0, 1.0, -6.0, -13.0, -20.0]
const X := 9.5       ## the columns
const HALF := 10.0   ## the terraces' half width
const BACK := -20.4
const FRONT: Array[float] = [17.9, 11.5, 7.3, 1.6, -5.4]
const RAMP_IN := 10.0
const RAMP_OUT := 12.9
const COL_TOP := 13.4
const FAN := Vector3(0, 19.25, -20.75)
const FAN_R := 3.95
const POOL_Y := 1.55
const HEAD := Vector3(0, 13.05, -12.9)    ## the pouring channel's floor, top end
const TAIL := Vector3(0, 2.1, 10.4)
const CRANE_Z := 12.7

## The well in each terrace where the channel comes through: half width, from z, to z (stage 1 has no bridge yet).
const WELL: Array = [[], [1.7, -1.6, 8.4], [1.7, -9.0, 3.7], [1.7, -12.4, -1.6], [2.9, -16.0, -9.5]]

## [side, from, to]: the four ramps, each with its foot and head.
const RAMPS: Array = [
	[1.0, Vector2(14.0, F0), Vector2(5.6, L1), 1],
	[-1.0, Vector2(2.4, L1), Vector2(-6.0, L2), 2],
	[1.0, Vector2(-8.9, L2), Vector2(-17.3, L3), 2],
	[-1.0, Vector2(-17.3, L3), Vector2(-8.9, L4), 3],
]
## [side, z0, z1, y, the end that is closed (z), stage]
const LANDINGS: Array = [
	[1.0, 2.4, 5.6, L1, 2.4, 1], [-1.0, 2.4, 5.6, L1, 5.6, 1],
	[-1.0, -8.9, -6.0, L2, -8.9, 2], [1.0, -8.9, -6.0, L2, -6.0, 2],
	[1.0, -20.4, -17.3, L3, -20.4, 2], [-1.0, -20.4, -17.3, L3, -20.4, 3],
	[-1.0, -8.9, -5.9, L4, -5.9, 3],
]


static func channel_y(z: float) -> float:
	return lerpf(HEAD.y, TAIL.y, (z - HEAD.z) / (TAIL.z - HEAD.z))


## Every open edge of the terraces: a, b, the way out, trough or rail only, how long the green hangs, from and to
## which stage.
static func edges() -> Array:
	var out: Array = []
	var add := func(a: Vector3, b: Vector3, n: Vector3, trough: bool, hang: float, since: int, until: int = 3) -> void:
		out.append([a, b, n, trough, hang, since, until])
	for lv: int in range(1, 5):
		var y: float = LEVELS[lv]
		var f: float = FRONT[lv]
		var since: int = [0, 1, 2, 2, 3][lv]
		var w: Array = WELL[lv]
		var back: float = BACK if lv < 4 else -19.5
		var mid: float = [0.0, 2.6, 2.4, 2.8, 3.4][lv]   # rail only in the middle: the lookout
		for s: float in [-1.0, 1.0]:
			add.call(Vector3(s * 9.95, y, f), Vector3(s * mid, y, f), Vector3.BACK, true, [0.0, 2.3, 3.0, 3.2, 3.0][lv], since)
			if lv == 1:
				add.call(Vector3(s * mid, y, f), Vector3(s * w[0], y, f), Vector3.BACK, false, 0.0, 1)
				add.call(Vector3(s * w[0], y, w[2]), Vector3(s * w[0], y, f), Vector3(-s, 0, 0), false, 0.0, 1, 1)
			add.call(Vector3(s * w[0], y, w[1]), Vector3(s * w[0], y, w[2]), Vector3(-s, 0, 0), true, 1.7 if lv < 4 else 2.4, since)
		var c: float = float(w[0]) if lv == 1 else mid
		add.call(Vector3(-c, y, f), Vector3(c, y, f), Vector3.BACK, false, 0.0, maxi(since, 2))
		add.call(Vector3(-w[0], y, w[2]), Vector3(w[0], y, w[2]), Vector3.FORWARD, false, 0.0, maxi(since, 2))
		if lv == 3:  # the channel's head stands here
			for s: float in [-1.0, 1.0]:
				add.call(Vector3(s * 0.85, y, w[1]), Vector3(s * w[0], y, w[1]), Vector3.BACK, false, 0.0, 2)
		else:
			add.call(Vector3(-w[0], y, w[1]), Vector3(w[0], y, w[1]), Vector3.BACK, false, 0.0, since)
		add.call(Vector3(-9.95, y, back), Vector3(9.95, y, back), Vector3.FORWARD, true, 2.8, since)
		# The long sides, open where a landing joins; short green over a ramp.
		for s: float in [-1.0, 1.0]:
			var gaps: Array = []
			for l: Array in LANDINGS:
				if l[0] == s and is_equal_approx(l[3], y):
					gaps.append([l[1], l[2], l[5]])
			var from: float = back
			for g: Array in gaps:
				if int(g[2]) > since:   # closed until its ramp comes
					add.call(Vector3(s * HALF, y, g[0]), Vector3(s * HALF, y, g[1]), Vector3(s, 0, 0), true, 2.2, since, int(g[2]) - 1)
				if g[0] - from > 0.8:
					add.call(Vector3(s * HALF, y, from), Vector3(s * HALF, y, g[0]), Vector3(s, 0, 0), true, 1.9 if _clear(s, y, (from + g[0]) * 0.5) else 0.45, since)
				from = g[1]
			if f - from > 0.8:
				add.call(Vector3(s * HALF, y, from), Vector3(s * HALF, y, f), Vector3(s, 0, 0), true, 2.4 if _clear(s, y, (from + f) * 0.5) else 0.45, since)
	return out


## No ramp close under this side edge.
static func _clear(s: float, y: float, z: float) -> bool:
	for r: Array in RAMPS:
		var a: Vector2 = r[1]
		var b: Vector2 = r[2]
		if r[0] == s and z < maxf(a.x, b.x) + 0.5 and z > minf(a.x, b.x) - 0.5 and minf(a.y, b.y) < y and maxf(a.y, b.y) > y - 1.0:
			return false
	return true


## Beds on the hall's floor: x0, z0, x1, z1.
static func beds() -> Array:
	var out: Array = []
	for s: float in [-1.0, 1.0]:
		for z: Vector2 in [Vector2(9.0, 13.3), Vector2(2.0, 7.0), Vector2(-5.0, 0.0), Vector2(-12.0, -7.0)]:
			out.append([minf(s * 5.2, s * 8.3), z.x, maxf(s * 5.2, s * 8.3), z.y])
	out.append([-13.2, 5.8, -10.5, 14.2])
	out.append([-13.2, -20.6, -10.7, -4.0])
	out.append([10.7, -20.6, 13.2, 1.6])
	return out


## [place, reach, kind, from stage]. Kinds: 0 hung from a beam, 1 on a post, 2 on a wall, 3 light only (a furnace door),
## 4 on a pole from the floor.
static func lamps(stage: int) -> Array:
	var out: Array = []
	for s: float in [-1.0, 1.0]:
		out.append([Vector3(s * 9.5, 4.6, 15.75), 8.0, 2, 1])
		out.append([Vector3(s * 4.0, 1.99, 18.1), 5.5, 1, 1])
		for z: float in [4.2, -3.6, -11.0]:
			out.append([Vector3(s * 3.4, 3.3, z), 8.5, 0, 1])
		out.append([Vector3(s * 13.0, 3.2, -11.0), 8.5, 4, 1])
		out.append([Vector3(s * 10.6, 3.2, -21.0), 8.5, 4, 1])
		out.append([Vector3(s * 4.6, 11.2, 15.75), 8.0, 2, 1])
		if stage == 1:
			out.append([Vector3(s * 9.5, 9.6, 8.75), 9.0, 2, 1])
			out.append([Vector3(s * 9.5, 9.6, -5.25), 9.0, 2, 1])
	if stage >= 2:
		for s: float in [-1.0, 1.0]:
			out.append([Vector3(s * 5.6, 7.1, 3.6), 8.5, 0, 2])
			out.append([Vector3(s * 5.6, 7.1, -9.0), 8.5, 0, 2])
			out.append([Vector3(s * 5.6, 10.9, -2.6), 8.5, 0, 2])
			out.append([Vector3(s * 5.6, 10.9, -11.5), 8.5, 0, 2])
			out.append([Vector3(s * 9.5, 13.95, 1.0), 7.5, 1, 2])
	if stage == 2:
		for s: float in [-1.0, 1.0]:
			out.append([Vector3(s * 9.5, 13.95, -13.0), 7.5, 1, 2])
	if stage == 1:
		for z: float in [4.0, -9.0]:
			out.append([Vector3(0, 12.6, z), 9.5, 3, 1])
	if stage < 3:
		for s: float in [-1.0, 1.0]:
			out.append([Vector3(s * 5.0, 9.9, -20.25), 9.0, 2, stage])
	if stage >= 3:
		for s: float in [-1.0, 1.0]:
			out.append([Vector3(s * 2.6, 13.6, -21.9), 8.0, 3, 3])
			out.append([Vector3(s * 3.4, 17.9, -5.7), 7.5, 1, 3])
			out.append([Vector3(s * 9.3, 17.9, -12.6), 7.5, 1, 3])
			out.append([Vector3(s * 5.4, 17.6, -19.3), 8.0, 1, 3])
		for lv: int in 3:
			out.append([Vector3(0, LEVELS[lv] + 1.2, -14.6), 7.5, 3, 3])
	return out


## Trees on the roof terrace, in big ladles: place, size, tint.
static func trees() -> Array:
	return [[Vector3(-6.3, L4, -12.2), 1.3, 0], [Vector3(7.0, L4, -8.2), 0.85, 1], [Vector3(7.3, L4, -13.2), 1.05, 2], [Vector3(-6.2, L4, -17.2), 1.05, 1],
		[Vector3(7.3, L4, -17.7), 0.95, 0], [Vector3(-4.7, L4, -7.0), 0.72, 2]]


## Ladles hanging on chains: where the hook's beam is, the rim's place, radius, from stage.
static func hanging() -> Array:
	return [
		[Vector3(0, 11.2, CRANE_Z), 7.1, 1.5, 2],
		[Vector3(-5.9, 12.0, 15.0), 8.3, 0.95, 2], [Vector3(5.9, 12.0, 15.0), 7.3, 0.95, 2],
		[Vector3(-3.1, 12.0, 15.0), 9.7, 0.7, 2], [Vector3(3.1, 12.0, 15.0), 10.0, 0.7, 2],
		[Vector3(-11.7, 10.9, 11.5), 6.3, 0.9, 2], [Vector3(-11.7, 10.9, 4.5), 8.4, 0.75, 2], [Vector3(11.7, 10.9, 8.0), 7.7, 0.85, 2],
		[Vector3(-6.4, 10.9, 8.9), 7.0, 0.8, 2], [Vector3(6.4, 10.9, 9.2), 8.0, 0.8, 2],
	]

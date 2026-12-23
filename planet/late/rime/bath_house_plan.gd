extends RefCounted
## [late works] Where everything of the Warm House stands (house space: metres, floor of the hall at y = 0, the
## ground about 0.7 under it, +Z the yard). The hall is front left, three terraces climb the right side and the
## back, the upper house stands on the highest.

const HALL := Rect2(-13.0, -4.0, 17.0, 16.0)      ## x, z: the hall's walls
const HALL_Z := 4.0                               ## its ridge
const HALL_X := -4.5
const PLINTH := Rect2(-14.4, -5.6, 19.6, 19.6)
const EAVE := 3.5
const RIDGE := 9.8
const DEPTH := 9.9                                ## from the ridge to the eaves
const HALF := 9.8                                 ## half the hall's roof along the ridge

const PORCH_X := -4.5
const PORCH_EAVE := 3.55
const PORCH_RIDGE := 7.3
const PORCH_D := 4.3
const PORCH_END := 16.3

const EAST := 15.7                                ## the terraces' outer edge
const T1 := Rect2(5.2, 3.5, 10.5, 10.5)
const T2 := Rect2(5.2, -7.0, 10.5, 10.5)
const T3 := Rect2(-14.4, -20.6, 30.1, 13.6)
const Y2 := 1.8
const Y3 := 4.6
const WALK_X := 13.75                             ## the covered walk's middle
const WALK_HALF := 1.3
const STAIR1 := 7.1                               ## z where the first covered stairs start
const RUN2 := 5.5                                 ## the second stairs' length, from z = -7 back

const UPPER := Vector3(-4.0, 4.6, -14.0)          ## the upper house's middle
const UPPER_HALF := Vector2(7.5, 4.8)

const POOLS: Dictionary = {  # middle, half sizes, floor height, the ground its paving covers (x0, z0, x1, z1)
	"hall": [Vector3(-4.5, 0, 3.6), Vector2(5.0, 3.8), [-13.0, -4.0, 4.0, 12.0]],
	"t1": [Vector3(8.9, 0, 9.0), Vector2(3.15, 3.7), [5.2, 3.5, 12.4, 14.0]],
	"t2": [Vector3(8.8, 1.8, -3.2), Vector2(3.05, 3.5), [5.2, -7.0, 12.4, 3.5]],
	"t3": [Vector3(8.7, 4.6, -12.6), Vector2(3.0, 5.6), [4.4, -20.6, 12.4, -7.0]],
}
const DEEP := 0.4                                 ## the pools' floor under the paving


## How far the pool's rim is from its middle, along an angle (cos to +X, sin to +Z).
static func rim(id: String, a: float) -> float:
	var h: Vector2 = POOLS[id][1]
	var cx: float = cos(a)
	var cz: float = sin(a)
	if id == "hall":  # a rectangle with round corners
		return pow(pow(absf(cx) / h.x, 5.0) + pow(absf(cz) / h.y, 5.0), -0.2)
	var r: float = pow(pow(absf(cx) / h.x, 2.4) + pow(absf(cz) / h.y, 2.4), -1.0 / 2.4)
	var o: float = {"t1": 0.4, "t2": 2.1, "t3": 4.0}[id]
	r *= 1.0 + 0.055 * sin(a * 3.0 + o) + 0.035 * sin(a * 5.0 + o * 2.0) - 0.04
	var c: Vector3 = POOLS[id][0]
	if id == "t2" and cz < 0.0:   # flat against the wall the water comes down
		r = minf(r, (-6.86 - c.z) / cz)
	if id == "t3" and cz > 0.0:   # flat along the edge it falls from
		r = minf(r, (-7.55 - c.z) / cz)
	return r


static func at(id: String, a: float, out: float, y: float) -> Vector3:
	var c: Vector3 = POOLS[id][0]
	var r: float = maxf(0.0, rim(id, a) + out)
	return Vector3(c.x + cos(a) * r, c.y + y, c.z + sin(a) * r)


## Where the ray along an angle leaves the pool's paving.
static func edge(id: String, a: float) -> Vector3:
	var c: Vector3 = POOLS[id][0]
	var b: Array = POOLS[id][2]
	var cx: float = cos(a)
	var cz: float = sin(a)
	var r: float = 1000.0
	if absf(cx) > 1e-5:
		r = minf(r, ((float(b[2]) if cx > 0.0 else float(b[0])) - c.x) / cx)
	if absf(cz) > 1e-5:
		r = minf(r, ((float(b[3]) if cz > 0.0 else float(b[1])) - c.z) / cz)
	return Vector3(c.x + cx * r, c.y, c.z + cz * r)


## Angles round a pool, with the four corners of its paving among them.
static func angles(id: String, count: int) -> PackedFloat32Array:
	var c: Vector3 = POOLS[id][0]
	var b: Array = POOLS[id][2]
	var out := PackedFloat32Array()
	for i: int in count:
		out.append(TAU * i / count)
	for q: Vector2 in [Vector2(b[0], b[1]), Vector2(b[2], b[1]), Vector2(b[2], b[3]), Vector2(b[0], b[3])]:
		out.append(fposmod(atan2(q.y - c.z, q.x - c.x), TAU))
	out.sort()
	out.append(out[0] + TAU)
	return out


## The hall roof's front slope: z at a height.
static func hall_front(y: float) -> float:
	return HALL_Z + DEPTH * (1.0 - pow(clampf((y - EAVE) / (RIDGE - EAVE), 0.0, 1.0), 1.0 / 1.17))

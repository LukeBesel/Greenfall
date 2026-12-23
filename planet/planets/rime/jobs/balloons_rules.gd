extends RefCounted
## The rules of the weather balloons (balloons.gd) without the world, for the job and its test.

const STAGES: PackedStringArray = ["fill", "box", "tie", "wind", "go", "fly", "read"]


## What comes after a stage. Only a flight with "wind" stops to look at the streamers.
static func next_stage(stage: String, flight: Dictionary) -> String:
	var i: int = STAGES.find(stage) + 1
	if i < STAGES.size() and STAGES[i] == "wind" and not bool(flight.get("wind", false)):
		i += 1
	return STAGES[mini(i, STAGES.size() - 1)]


## How fast the balloon drifts on (m/s) with Lumi `behind` metres behind the ribbon's end: it lets him
## come close, hurries off when he is right under it, and stands still from `follow_m` on.
static func pace(behind: float, step: Dictionary) -> float:
	var lead: float = float(step["lead_m"])
	var far: float = float(step["follow_m"])
	var v: float = float(step["speed"])
	if behind < lead * 0.6:
		return v * lerpf(1.35, 1.0, behind / (lead * 0.6))
	return v * (1.0 - smoothstep(lead, far, behind))


## The flight's stops in order: [[fraction, kind], ..]. kind: "snag" (E), "coil" (walk round), "look".
static func stops(flight: Dictionary) -> Array:
	var out: Array = []
	var snags: Array = flight.get("snags", [])
	for i: int in snags.size():
		out.append([float(snags[i]), "snag" if i == 0 else "coil"])
	if flight.has("look"):
		out.append([float(flight["look"]), "look"])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out


## Lumi walked `angle` (radians) round the pole. coil: {"left": turns still on it, "wrong": turns walked
## the wrong way}. The wrong way winds a little on, never more than `most`.
static func walk_round(coil: Dictionary, angle: float, most: float) -> void:
	var left: float = float(coil["left"]) - angle / TAU
	coil["left"] = clampf(left, 0.0, most + 0.35)
	if angle < 0.0:
		coil["wrong"] = float(coil["wrong"]) - angle / TAU


## A smooth way through the points, a point about every `gap` metres.
static func smooth(points: PackedVector3Array, gap: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n: int = points.size()
	for i: int in n - 1:
		var a: Vector3 = points[maxi(i - 1, 0)]
		var d: Vector3 = points[mini(i + 2, n - 1)]
		var parts: int = maxi(int(points[i].distance_to(points[i + 1]) / gap), 1)
		for k: int in parts:
			out.append(points[i].cubic_interpolate(points[i + 1], a, d, float(k) / parts))
	out.append(points[n - 1])
	return out


static func length_of(points: PackedVector3Array) -> float:
	var m: float = 0.0
	for i: int in points.size() - 1:
		m += points[i].distance_to(points[i + 1])
	return m

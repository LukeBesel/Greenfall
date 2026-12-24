extends RefCounted
## [late] The turning half of the Great Orrery: five riveted girders on drums round the pillar, each with a
## planet at one end and a cast weight at the other, and the moons on their bent rods. An arm is made along
## +Z with its origin on the pillar's axis at its drum. Heights and reaches are chosen so that no planet,
## moon or weight ever meets another arm (the numbers beside each arm), and all pass over 11 m.

const Geo := preload("great_orrery_geo.gd")
const Parts := preload("great_orrery_parts.gd")

## y: the drum. reach: to the ball's middle. lift: how far the girder climbs to its end. at: the ball's middle
## over the drum. tail: to the weight. turn: seconds for one round (minus: the other way). phase: where it
## starts. moons: [orbit, height over the ball's middle, radius, colour, seconds a round].
const ARMS: Array[Dictionary] = [
	{"id": "tidewell", "stage": 3, "y": 14.0, "reach": 17.8, "lift": -0.5, "at": 4.05, "r": 3.5, "tail": 6.6, "turn": 330.0, "phase": 62.0, "deep": 2.3,
		"moons": [[4.9, 0.6, 0.6, "#d9d3c4", 75.0]]},                               # 12.4 to 23.3 out, 14.5 to 22 up
	{"id": "verdance", "stage": 3, "y": 19.5, "reach": 9.6, "lift": 0.0, "at": 3.2, "r": 2.4, "tail": 5.6, "turn": -210.0, "phase": 292.0, "deep": 1.9,
		"moons": [[3.35, 0.9, 0.45, "#c9c2b0", 52.0]]},                             # 5.8 to 13.4 out, 20.3 to 25.4 up
	{"id": "ochre", "stage": 3, "y": 27.0, "reach": 17.4, "lift": 2.0, "at": 6.1, "r": 2.9, "tail": 6.0, "turn": 280.0, "phase": 250.0, "deep": 2.0,
		"moons": [[4.0, 0.9, 0.5, "#c98a5a", 58.0], [4.6, -0.7, 0.34, "#8d5a48", -83.0]]},  # 12.5 to 22.3 out, 30.2 to 36.5 up
	{"id": "rime", "stage": 4, "y": 44.3, "reach": 16.6, "lift": 0.7, "at": -2.7, "r": 2.3, "tail": 6.2, "turn": -360.0, "phase": 118.0, "deep": 1.6, "hang": true,
		"moons": [[3.4, -0.6, 0.5, "#a9c7dc", 66.0]]},                              # 13 to 20.3 out, 38.9 to 46 up
	{"id": "anvil", "stage": 4, "y": 47.7, "reach": 10.4, "lift": 0.6, "at": 3.5, "r": 2.1, "tail": 4.8, "turn": 240.0, "phase": 332.0, "deep": 1.45,
		"moons": [[3.1, 0.6, 0.42, "#b0482a", 47.0]]},
]


static func girder(b: Geo, a: Dictionary, low: bool) -> void:
	var hr: float = Parts.shaft_r(a["y"]) + 0.36
	var deep: float = a["deep"]
	var sd: int = 16 if low else 28
	# The drum: a toothed wheel over and under, a band between.
	var hh: float = deep * 0.5 + 0.1
	b.ring("iron:plate", PackedVector3Array([Vector3(hr - 0.5, -hh, 0), Vector3(hr, -hh, 1), Vector3(hr, hh, 1), Vector3(hr - 0.5, hh, 0)]), 0.0, 360.0, sd)
	for sg: float in [-1.0, 1.0]:
		b.gear("iron:red", hr + 0.62, hr + 0.3, 30 if hr > 2.0 else 20, 0.3, hr - 0.5, 0, 0.0, Geo.flat_at(sg * hh))
	_half(b, hr - 0.15, a["reach"], a["lift"], deep, 0.8, 1.0 if hr > 2.0 else 0.8, Transform3D.IDENTITY, low)
	_half(b, hr - 0.15, a["tail"], 0.0, deep, deep * 0.62, 1.0 if hr > 2.0 else 0.8, Geo.turn(180.0), low)
	# The weight: cast discs on the tail's end.
	var wr: float = deep * 0.62
	var lie: Transform3D = Geo.turn(180.0) * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0, a["tail"]))
	for k: int in 3:
		b.drum("iron:red", wr * [0.86, 1.0, 0.86][k], -0.95 + k * 0.62, -0.95 + k * 0.62 + 0.56, 20, lie, 0.09)
	b.drum("iron:bare", wr * 0.34, -1.1, 1.2, 12, lie)
	_seat(b, a)


## One side of the girder, along +Z from r0 to r1: two flanges with a web of flat bars and gussets.
static func _half(b: Geo, r0: float, r1: float, lift: float, d0: float, d1: float, wide: float, t: Transform3D, low: bool) -> void:
	var bays: int = maxi(int(round((r1 - r0) / 1.55)), 2)
	var top := PackedVector4Array()
	var bot := PackedVector4Array()
	var w := func(u: float) -> float: return lerpf(wide, wide * 0.72, u)
	for i: int in bays + 1:
		var u: float = float(i) / bays
		var y: float = lift * u * u * (3.0 - 2.0 * u)
		var d: float = lerpf(d0, d1, u)
		var z: float = lerpf(r0, r1, u)
		top.append(Vector4(z, y + d * 0.5, w.call(u), 0.24))
		bot.append(Vector4(z, y - d * 0.5, w.call(u), 0.24))
	b.curve_bar("iron:dark", top, 0.0, 0.05, t)
	b.curve_bar("iron:dark", bot, 0.0, 0.05, t)
	for sx: float in [-1.0, 1.0]:
		for i: int in bays + 1:
			var x: float = sx * (top[i].z * 0.5 - 0.15)
			var p := Vector3(x, bot[i].y, bot[i].x)
			var q := Vector3(x, top[i].y, top[i].x)
			var out: Vector3 = t.basis * Vector3(sx, 0, 0)
			b.beam("iron:plate", t * p, t * q, 0.26, 0.12, out)
			if i < bays:
				var q2 := Vector3(sx * (top[i + 1].z * 0.5 - 0.15), top[i + 1].y, top[i + 1].x)
				var p2 := Vector3(q2.x, bot[i + 1].y, bot[i + 1].x)
				if i == 0 or i == bays - 1:  # the ends are closed with plate
					b.add("iron:plate", Geo.sheet(t * p, t * p2, t * q2, t * q, out))
				elif i % 2 == 0:
					b.beam("iron:plate", t * p, t * q2, 0.3, 0.1, out)
				else:
					b.beam("iron:plate", t * q, t * p2, 0.3, 0.1, out)
			if low:
				continue
			for e: Vector3 in [p, q]:
				var c: Vector3 = e + Vector3(sx * 0.08, 0.2 if e == p else -0.2, 0)
				b.cube("iron:dark", Vector3(0.06, 0.42, 0.72), t * KitMesh.xf(c))
				for k: float in [-0.22, 0.22]:
					b.add("iron:bare", Geo.rivet(0.06), KitMesh.look_y(t * (c + Vector3(sx * 0.03, 0, k)), out))
	if low:
		return
	# Rivets along both flanges, seen from above and from the ground.
	var n: int = int((r1 - r0) / 0.75)
	for i: int in n:
		var s: float = (i + 0.5) / n * bays
		var k: int = mini(int(s), bays - 1)
		for sg: float in [-1.0, 1.0]:
			var line: PackedVector4Array = top if sg > 0.0 else bot
			var p: Vector4 = line[k].lerp(line[k + 1], s - k)
			for sx: float in [-1.0, 1.0]:
				b.add("iron:bare", Geo.rivet(0.07), KitMesh.look_y(t * Vector3(sx * p.z * 0.3, p.y + sg * 0.12, p.x), Vector3(0, sg, 0)))


## The cup the planet sits in, or hangs from, and the boss at its other pole.
static func _seat(b: Geo, a: Dictionary) -> void:
	var r: float = a["r"]
	var hang: bool = a.get("hang", false)
	var sg: float = -1.0 if hang else 1.0
	var t := Transform3D(Basis(Vector3.BACK, PI) if hang else Basis.IDENTITY, Vector3(0, a["at"], a["reach"]))
	var foot: float = (float(a["lift"]) + sg * 0.3 - float(a["at"])) * sg  # the girder's end, seen from the ball
	b.ring("iron:dark", PackedVector3Array([Vector3(0.85, foot, 0), Vector3(0.85, foot + 0.22, 1), Vector3(0.75, foot + 0.3, 1), Vector3(0.6, minf(foot + 0.5, -r - 0.12), 0), Vector3(r * 0.52, -r * 0.9, 1),
		Vector3(r * 0.56, -r * 0.83, 1), Vector3(r * 0.5, -r * 0.82, 0)]), 0.0, 360.0, 24, t)
	b.ring("iron:bare", PackedVector3Array([Vector3(r * 0.24, r * 0.965, 0), Vector3(r * 0.24, r + 0.08, 1), Vector3(r * 0.2, r + 0.14, 1), Vector3(0.16, r + 0.2, 0), Vector3(0.12, r + 0.42, 1), Vector3(0, r + 0.46, 0)]), 0.0, 360.0, 16, t)


## A moon on its bent rod, from the ball's free pole; origin in the ball's middle.
static func moon(b: Geo, a: Dictionary, m: Array, i: int) -> void:
	var r: float = a["r"]
	var sg: float = -1.0 if a.get("hang", false) else 1.0
	var y: float = sg * (r + 0.24 + i * 0.12)
	var o: float = m[0]
	var h: float = m[1]
	var pts := PackedVector3Array([Vector3(0, y, -0.7), Vector3(0, y, o * 0.62), Vector3(0, lerpf(y, h, 0.12), o * 0.86), Vector3(0, lerpf(y, h, 0.4), o), Vector3(0, h, o)])
	for k: int in 4:
		b.bar("iron:bare", pts[k], pts[k + 1], 0.13, 6)
	b.drum("iron:red", 0.2, -0.25, 0.25, 10, Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, y, -0.8)), 0.04)
	b.add("iron:" + str(m[3]), KitMesh.lathe(_ball_profile(m[2]), 16), KitMesh.xf(Vector3(0, h, o)))
	b.drum("iron:dark", float(m[2]) * 0.4, float(m[2]) * 0.9 * sg - 0.08, float(m[2]) * 0.9 * sg + 0.08, 10, KitMesh.xf(Vector3(0, h, o)), 0.03)


static func _ball_profile(r: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k: int in 11:
		var a: float = PI * (k / 10.0 - 0.5)
		out.append(Vector3(maxf(cos(a) * r, 0.0), sin(a) * r, 0))
	return out

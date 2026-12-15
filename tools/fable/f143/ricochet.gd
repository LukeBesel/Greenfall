extends RefCounted
## F143. Exact bouncing-bale paths for intake fixtures.
##
## A bale is a point at its centre under gravity, bouncing on the ground (its centre stops at
## `half` above the pad's plane) and optionally on one wall (x = wall_x). Bounce times are solved
## exactly, so the position at any time does not depend on a step size: the same throw can then
## be sampled at 30, 60 or 120 frames a second and at any phase, as a physics engine would show
## it to Depot._physics_process.

const G := 9.8


static func config(o: Dictionary = {}) -> Dictionary:
	var c := {"from": Vector3(-6, 1.2, 0), "vel": Vector3(6, 4, 0), "half": 0.25, "bounce": 0.45, "grip": 0.7,
		"wall_x": INF, "wall_bounce": 0.5, "seconds": 5.0}
	c.merge(o, true)
	return c


## The flight as pieces: [{t0, t1, p, v}] (ballistic from p with v during t0..t1), plus the
## ground contacts [{t, at}] and where it comes to rest.
static func flight(o: Dictionary = {}) -> Dictionary:
	var c := config(o)
	var p: Vector3 = c["from"]
	var v: Vector3 = c["vel"]
	var t: float = 0.0
	var half: float = float(c["half"])
	var pieces: Array = []
	var contacts: Array = []
	var end: float = float(c["seconds"])
	var resting := false
	for guard: int in 200:
		if t >= end:
			break
		if resting:
			pieces.append({"t0": t, "t1": end, "p": p, "v": Vector3.ZERO, "rest": true})
			break
		# Time to the ground: p.y + v.y s - G s^2 / 2 = half.
		var a: float = -0.5 * G
		var disc: float = v.y * v.y - 4.0 * a * (p.y - half)
		var s_ground: float = (-v.y - sqrt(maxf(disc, 0.0))) / (2.0 * a)
		var s_wall: float = INF
		var wall: float = float(c["wall_x"])
		if wall != INF and absf(v.x) > 1e-9:
			var s: float = (wall - p.x) / v.x
			if s > 1e-6:
				s_wall = s
		var s_next: float = minf(minf(s_ground, s_wall), end - t)
		pieces.append({"t0": t, "t1": t + s_next, "p": p, "v": v, "rest": false})
		var np: Vector3 = p + v * s_next + Vector3(0, -0.5 * G * s_next * s_next, 0)
		var nv: Vector3 = v + Vector3(0, -G * s_next, 0)
		t += s_next
		p = np
		if s_next == s_wall:
			v = Vector3(-nv.x * float(c["wall_bounce"]), nv.y, nv.z)
		elif s_next == s_ground:
			p.y = half
			contacts.append({"t": t, "at": p})
			v = Vector3(nv.x * float(c["grip"]), -nv.y * float(c["bounce"]), nv.z * float(c["grip"]))
			if v.y < 0.6:
				resting = true
				contacts.append({"t": t, "at": p, "rest": true})
		else:
			v = nv
	return {"pieces": pieces, "contacts": contacts, "rest": p}


static func at(f: Dictionary, t: float) -> Vector3:
	for piece: Dictionary in f["pieces"]:
		if t <= float(piece["t1"]) or piece == (f["pieces"] as Array).back():
			if bool(piece["rest"]):
				return piece["p"]
			var s: float = clampf(t, float(piece["t0"]), float(piece["t1"])) - float(piece["t0"])
			return (piece["p"] as Vector3) + (piece["v"] as Vector3) * s + Vector3(0, -0.5 * G * s * s, 0)
	return f["rest"]


## What a physics engine running at `hz`, whose first frame falls `phase` (0..1 of a frame)
## after the throw, shows of the flight: one position per frame.
static func frames(f: Dictionary, hz: float, phase: float, seconds: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var t: float = phase / hz
	while t <= seconds:
		out.append(at(f, t))
		t += 1.0 / hz
	return out


## What the throw really did, from the exact path, for a plate of `radius` whose intake keeps
## `rim` from the edge and catches up to `catch_y`:
##   "in"    it touched the ground (or stopped) inside the inner plate
##   "rim"   its nearest ground touch is in the rim band (radius - rim .. radius + rim): either answer is fair
##   "skim"  no touch on the plate, but it passed over the inner plate below catch_y
##   "over"  it passed over the plate only above catch_y
##   "away"  it never came over the plate
static func verdict(f: Dictionary, radius: float, rim: float, catch_y: float) -> String:
	var nearest: float = INF
	for c: Dictionary in f["contacts"]:
		nearest = minf(nearest, Vector2((c["at"] as Vector3).x, (c["at"] as Vector3).z).length())
	if nearest <= radius - rim:
		return "in"
	if nearest <= radius + rim:
		return "rim"
	var over := false
	var low := false
	var last: float = float(((f["pieces"] as Array).back() as Dictionary)["t1"])
	var t: float = 0.0
	while t <= last:
		var p: Vector3 = at(f, t)
		var h: float = Vector2(p.x, p.z).length()
		if h <= radius:
			over = true
		if h <= radius - rim and p.y <= catch_y:
			low = true
		t += 0.0005
	return "skim" if low else ("over" if over else "away")

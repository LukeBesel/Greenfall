extends "res://planet/planets/ochre/fun/ochre_fun_events_base.gd"
## A haul truck's wheel comes over the sand by itself. It has right of way and does not use it: if Lumi
## is in front it stops, rolls back half a metre, and waits for him. In the end it lies down, turning
## like a dropped coin. Sometimes a small one hurries after it; sometimes it is a cable drum.

const STEP_M: float = 1.5
const PACE: float = 3.4
const STOP_M: float = 4.0
const POLITE_S: float = 7.0
const LAND_S: float = 3.4

var _path := PackedVector3Array()   # the ground under it, STEP_M apart
var _rough := PackedFloat32Array()  # how high it has to climb over what lies there
var _wheels: Array[Dictionary] = []


static func about() -> Dictionary:
	return {"secs": 48.0, "near": Vector2(5.0, 8.0), "clear": 0.0, "day": false, "robots": 0}


## A way across, past `at`, side on to Lumi: [points, rough] or [] when there is none.
## `free`: Callable(dir) -> float: metres to climb there, below 0 = no way.
static func find_way(land: OchreHinter, xf: Transform3D, seed_v: int, free: Callable) -> Array:
	for tries: int in 6:
		var side: float = 1.0 if (seed_v + tries) % 2 == 0 else -1.0
		var yaw: float = [0.0, 0.25, -0.25, 0.5, -0.5, 0.75][tries]
		var along: Vector3 = xf.basis.x.rotated(xf.basis.y, yaw) * side
		var across: Vector3 = xf.basis.z.rotated(xf.basis.y, yaw)
		var pts := PackedVector3Array()
		var rough := PackedFloat32Array()
		var heaps: int = 0
		for i: int in 37:
			var s: float = (i - 20) * STEP_M
			var p: Vector3 = xf.origin + along * s - across * (s * s) * 0.004
			var climb: float = free.call(p.normalized())
			if climb < 0.0:
				if i < 24:
					pts.clear()
					rough.clear()
					continue  # it may come from nearer
				break
			heaps += 1 if climb > 0.0 else 0
			pts.append(land.mesh_ground(p.normalized()))
			rough.append(climb)
		if pts.size() >= 18 and heaps <= pts.size() * 0.45:
			return [pts, rough]
	return []


func play() -> void:
	var way: Array = find_way(host.all.land, at, turn, Callable(host, "climb_at"))
	if way.is_empty():
		finish()
		return
	_path = way[0]
	_rough = way[1]
	var kind: int = turn % 3
	if kind == 2:
		_add("drum", 0.965, 0.4, 0.0, 1.0)
	else:
		_add("wheel", 1.5, 0.5, 0.0, 1.0)
	if kind == 1:
		_add("wheel_small", 0.62, 0.18, -9.0, 1.35)
	sound(_path[0], "wheel_roll", "groan", 0.8, -10.0)


func _add(what: String, r: float, half_w: float, from: float, pace: float) -> void:
	var n: Node3D = Props.make(what)
	add_child(n)
	n.top_level = true
	_wheels.append({"node": n, "r": r, "half_w": half_w, "s": from, "v": PACE * pace, "pace": PACE * pace, "roll": 0.0, "wait": 0.0, "end": length() - (2.5 if from == 0.0 else 6.5),
		"down": -1.0, "climb": 0.0, "side": 0.0, "body": false})
	_pose(_wheels[-1], 0.0)


func length() -> float:
	return (_path.size() - 1) * STEP_M


func step(dt: float) -> void:
	if once("line", 4.0):
		say_new(_lines())
	var all_down: bool = true
	for w: Dictionary in _wheels:
		_roll(w, dt)
		all_down = all_down and float(w["down"]) > LAND_S
	if all_down:
		leftover = true
		finish()


func _roll(w: Dictionary, dt: float) -> void:
	if float(w["down"]) >= 0.0:
		w["down"] = float(w["down"]) + dt
		_pose(w, dt)
		return
	var s: float = w["s"]
	var want: float = w["pace"]
	var left: float = float(w["end"]) - s
	want = minf(want, 0.4 + left * 0.8)
	var here: Vector3 = _at(s)
	var ahead: Vector3 = _at(s + 1.0) - here
	var him: Vector3 = lumi() - here
	var on: float = him.dot(ahead.normalized())
	var off: float = (him - ahead.normalized() * on).slide(here.normalized()).length()
	var gap: float = float(w["r"]) + STOP_M - 1.0
	if s > 1.0 and on > -0.5 and on < gap + 2.0 and off < float(w["r"]) * 0.6 + 1.2 and float(w["wait"]) < POLITE_S:
		# After you. It rocks back a little and stands.
		want = 0.0 if on > gap * 0.75 or float(w["wait"]) > 1.0 else -0.7
		if absf(float(w["v"])) < 0.3:
			if float(w["wait"]) == 0.0:
				sound(here, "wheel_stop", "thud", 1.3, -12.0)
				say_new(_lines_stop())
				join()
			w["wait"] = float(w["wait"]) + dt
	elif float(w["wait"]) >= POLITE_S:
		w["side"] = lerpf(float(w["side"]), 3.4, 1.0 - exp(-dt * 0.9))  # then round him
	w["v"] = move_toward(float(w["v"]), want, dt * (5.0 if want < float(w["v"]) else 1.6))
	w["s"] = s + float(w["v"]) * dt
	w["roll"] = float(w["roll"]) + float(w["v"]) * dt / float(w["r"])
	if float(w["s"]) >= float(w["end"]) - 0.4:
		w["down"] = 0.0
		sound(here, "wheel_fall", "clunk", 0.6, -8.0)
	_pose(w, dt)


func _at(s: float) -> Vector3:
	var f: float = clampf(s / STEP_M, 0.0, _path.size() - 1.001)
	var i: int = int(f)
	var p: Vector3 = _path[i].lerp(_path[i + 1], f - i)
	if s < 0.0:  # the small one starts behind the first point
		p += (_path[0] - _path[1]).normalized() * -s
		p = host.all.land.mesh_ground(p.normalized())
	return p


func _pose(w: Dictionary, dt: float) -> void:
	var s: float = w["s"]
	var here: Vector3 = _at(s)
	var n: Vector3 = here.normalized()
	var fwd: Vector3 = (_at(s + 0.8) - _at(s - 0.8)).slide(n).normalized()
	var x: Vector3 = n.cross(fwd).normalized()
	here += x * float(w["side"])
	var i: int = clampi(int(roundf(s / STEP_M)), 0, _rough.size() - 1)
	w["climb"] = lerpf(float(w["climb"]), _rough[i], 1.0 - exp(-dt * 6.0)) if dt > 0.0 else _rough[i]
	var r: float = w["r"]
	var node: Node3D = w["node"]
	var lie: float = 0.0
	var spin: float = 0.0
	if float(w["down"]) >= 0.0:
		# A dropped coin: it leans over and runs round its own rim, faster and lower.
		var k: float = clampf(float(w["down"]) / LAND_S, 0.0, 1.0)
		lie = lerpf(0.0, PI * 0.5, 1.0 - pow(1.0 - k, 1.7))
		lie += sin(k * 34.0) * 0.07 * k * (1.0 - k) * 4.0
		spin = 5.5 * k * k + 0.8 * k
		if k >= 1.0 and not bool(w["body"]):
			_lain(w, here, n)
	else:
		lie = 0.04 * sin(s * 0.9)
	# The rim touches the ground at `here`; the middle stands r over it, along the leaning wheel.
	var turned := Basis(n, spin) * Basis(x, n, x.cross(n).normalized())
	var lean: Basis = turned * Basis(Vector3.BACK, lie)
	var half_w: float = float(w["half_w"])
	var mid: Vector3 = here + turned.y * (cos(lie) * r + sin(lie) * half_w) + lean.y.slide(n) * r * (1.0 - lie / (PI * 0.5))
	node.global_transform = Transform3D(lean * Basis(Vector3.RIGHT, float(w["roll"])), mid + n * float(w["climb"]))


## It lies. Lumi can bump into it now, if he does not stand in its place.
func _lain(w: Dictionary, here: Vector3, n: Vector3) -> void:
	w["body"] = true
	var r: float = w["r"]
	Vfx.burst("dust", here, FxPalette.dust(0.45), minf(r, 1.4))
	sound(here, "wheel_thud", "thud", 0.7 if r > 1.0 else 1.2, -6.0)
	if lumi().distance_to(here) > r + 0.9:
		var xf := Transform3D(Basis(n.cross(Vector3.RIGHT).normalized(), n, n.cross(Vector3.RIGHT).normalized().cross(n)), here)
		var body: StaticBody3D = host.solid(xf, Vector3(r * 1.5, minf(r * 0.6, 0.9), r * 1.5))
		body.reparent(self)


func _lines() -> Array[Array]:
	return [
		[{"lumi": tr("Somewhere a truck is missing a wheel.")}, {"juno": tr("Somewhere a wheel is missing a truck.")}],
		[{"juno": tr("There are two of them now.")}],
		[{"lumi": tr("Nobody is driving it.")}, {"juno": tr("It drives better than most.")}],
	]


func _lines_stop() -> Array[Array]:
	return [
		[{"juno": tr("It stopped for you. Say thank you.")}],
		[{"lumi": tr("After you.")}, {"juno": tr("It says after you.")}],
	]

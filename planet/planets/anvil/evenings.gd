class_name AnvilEvenings
extends EveningAct
## Four keepsakes from Anvil's old shifts, put back to use by the new crew.
## The little machines stay by the photo, in the pose they reached before the
## shutter went off. TownEvenings owns the invitation, music, weather and save.

const Props := preload("res://story/town_evening_props.gd")
const IRON := Color(0.27, 0.29, 0.31)
const COPPER := Color(0.8, 0.43, 0.24)
const ENAMEL := Color(0.19, 0.53, 0.54)
const SUN := Color(0.96, 0.69, 0.22)
const INK := Color(0.12, 0.17, 0.21)
const SILVER := Color(0.8, 0.84, 0.82)
const PHOTO := Vector3(1.96, 1.34, -1.02)
const RIG_Z: float = -0.82
const END_S: float = 7.0  # still for the group photo at 7.8

var _last: float = -1.0


## Four guests fit on the yard apron. Keep a path between the two rows
## for Lumi, with the machine and the picture at the back.
func rooms() -> Array[Rect2]:
	return [Rect2(-2.08, -1.32, 4.6, 3.22)]


func in_trace(at: Vector2) -> bool:
	return absf(at.y - RIG_Z) < 1.55 and at.x > -2.55 and at.x < 3.65


func trace(caption: String, colors: Array, robots: int) -> Node3D:
	var n := Node3D.new()
	n.name = "Trace"
	var p: Array = []
	n.add_child(Props.frame(p, PHOTO, caption, colors, robots))
	EggProps.collider(n, Vector3(1.06, 1.73, 0.14), Vector3(PHOTO.x, 0.865, PHOTO.z))
	match str(def["act"]):
		"catch":
			_basin(n, p)
		"umbrellas":
			_rain_barrel(n, p)
		"eggs":
			_firebox(n, p)
		"bird":
			_pipe(n, p)
	_piece(n, "Stand", p, Vector3.ZERO)
	_pose(n, END_S if TownEvenings.peek(eve.hub_index).get("done", false) else 0.0)
	return n


func party() -> Node3D:
	var n := Node3D.new()
	n.name = "Party"
	var p: Array = []
	Props.camera(n, p, Vector3(-0.56, 1.0, 1.52))
	_piece(n, "Camera", p, Vector3.ZERO)
	return n


func use_at() -> Vector3:
	return Vector3(0, 0.85, 0.18)


func place(k: int, _n: int) -> Array:
	var side: float = -1.0 if k % 2 == 0 else 1.0
	var h := Vector3(side * 1.32, 0, 0.06) if k < 2 else Vector3(side * 1.54, 0, 1.31)
	var front: bool = def["act"] == "umbrellas" or Settings.reduced_motion or eve.dance_t >= END_S or eve._flashed
	var face := Vector3(0, 0, 2.9 if front else RIG_Z)
	return [h, face - h]


func dress(holder: Node3D, rv: RobotVisual, k: int) -> void:
	if def["act"] != "umbrellas":
		super(holder, rv, k)
		return
	var flags: Array = TownEvenings.cfg(eve.planet)["flags"]
	var c := Color(str(flags[k % flags.size()]))
	var stem: Array = []
	Props._rod(stem, Vector3(0, -0.025, 0), Vector3(0, 0.48, 0), 0.018, IRON)
	Props._p(stem, ProcMesh.cyl(0.06, 0.09, 0.05, 8), Vector3.ZERO, c)
	var top := Props.crown(rv)
	_piece(holder, "Stem", stem, top)
	var shade := _umbrella(holder, top + Vector3(0, 0.48, 0), c)
	if k == 2:  # dress counts from one
		shade.rotation.x = PI
	# A guest can arrive one frame after Lumi starts the dance.
	_open(shade, 1.0 if eve.dance_t >= END_S or eve._flashed else 0.0)


func begin() -> void:
	_last = 0.0


func step(_delta: float, t: float, _dance: float) -> void:
	if _last < 0.0:
		return
	# Even a single long frame can cross the end of the dance.
	var now: float = END_S if t < 0.0 else minf(t, END_S)
	_pose(eve.trace, now)
	match str(def["act"]):
		"catch":
			_cue(now, 1.4, "sweep", 0.9)
		"umbrellas":
			_dance(now)
			_cue(now, 0.4, "sweep", 1.2)
		"eggs":
			_cue(now, 1.5, "thud", 1.25)
			_cue(now, 3.2, "thud", 1.15)
			_cue(now, 6.1, "thud", 1.05)
		"bird":
			_cue(now, 0.6, "click", 1.2)
	# Spectators turn to the camera just before the shutter. Keep the
	# new heading when TownEvenings takes over their idle pose again.
	if now >= 6.1 and def["act"] != "umbrellas" and not Settings.reduced_motion:
		for h: Node3D in eve.robots:
			var yaw: float = atan2(h.position.x, h.position.z - 2.9)
			h.rotation.y = lerp_angle(h.rotation.y, yaw, smoothstep(6.1, END_S, now))
			if now >= END_S:
				h.set_meta("yaw", yaw)
	_last = -1.0 if now >= END_S else now


func _cue(now: float, at: float, what: String, pitch: float) -> void:
	if _last < at and now >= at and now - at < 0.4:
		Audio.play_at(what, eve.trace.to_global(Vector3(0, 1.25, RIG_Z)), pitch, -9.0)


func _pose(n: Node3D, t: float) -> void:
	match str(def["act"]):
		"catch":
			_reel(n, t)
		"eggs":
			_flip(n, t)
		"bird":
			_bow(n, t)


## A single painted mesh for everything moving on one pivot.
static func _piece(parent: Node3D, title: String, p: Array, at: Vector3) -> MeshInstance3D:
	var m := Props._merged(p, 0.7)
	m.name = title
	m.position = at
	parent.add_child(m)
	return m


## A painted drum with rolled rims and a seam along the front.
static func _drum(p: Array, r: float, h: float, paint: Color) -> void:
	var sides: int = 10 if Settings.quality == Settings.Quality.LOW else 20
	Props._p(p, ProcMesh.cyl(r, r, h, sides), Vector3(0, h * 0.5, RIG_Z), paint)
	for y: float in [0.07, h - 0.07]:
		Props._p(p, ProcMesh.cyl(r + 0.024, r + 0.024, 0.07, sides), Vector3(0, y, RIG_Z), IRON)
	Props._p(p, ProcMesh.box(Vector3(0.08, h - 0.2, 0.05)), Vector3(0, h * 0.5, RIG_Z + r), paint.darkened(0.24))
	for i: int in 4:
		Props._p(p, ProcMesh.sphere(0.021, 6, 4), Vector3(0, 0.18 + (h - 0.36) * i / 3.0, RIG_Z + r + 0.025), SILVER)


# Stillwater Towers. A line from the gantry, a soup spoon with a fork for a tail.

const TIP_Y: float = 2.82


func _basin(n: Node3D, p: Array) -> void:
	var tank := Vector3(0, 0.5, RIG_Z)
	Props._p(p, ProcMesh.box(Vector3(1.82, 1.0, 0.8)), tank, ENAMEL)
	for y: float in [0.1, 0.88, 1.0]:
		Props._p(p, ProcMesh.box(Vector3(1.88, 0.065, 0.86)), Vector3(0, y, RIG_Z), IRON)
	Props._p(p, ProcMesh.box(Vector3(1.78, 0.02, 0.76)), Vector3(0, 1.03, RIG_Z), Color(0.34, 0.63, 0.74))
	for x: float in [-0.09, 0.09]:  # basin II
		Props._p(p, ProcMesh.box(Vector3(0.065, 0.36, 0.02)), Vector3(x, 0.51, RIG_Z + 0.4), Props.CREAM)
	var mast := Vector3(-1.0, TIP_Y, RIG_Z)
	Props._rod(p, mast, Vector3(-1.0, -0.05, RIG_Z), 0.085, IRON)
	Props._rod(p, mast, mast + Vector3(1.15, 0, 0), 0.06, IRON)
	Props._rod(p, mast - Vector3(0, 0.52, 0), mast + Vector3(0.46, 0, 0), 0.042, COPPER)
	Props._p(p, ProcMesh.cyl(0.11, 0.11, 0.12, 12), Vector3(0, TIP_Y, RIG_Z), SUN, Vector3(90, 0, 0))
	var crank: Array = []
	Props._p(crank, ProcMesh.cyl(0.22, 0.22, 0.14, 16), Vector3.ZERO, COPPER, Vector3(90, 0, 0))
	Props._rod(crank, Vector3(0, 0, 0.09), Vector3(0.29, 0, 0.09), 0.039, IRON)
	Props._rod(crank, Vector3(0.29, 0, 0.09), Vector3(0.29, 0, 0.26), 0.043, Props.RED)
	_piece(n, "Crank", crank, Vector3(-1, 1.45, RIG_Z + 0.13))
	var line: Array = []
	Props._rod(line, Vector3.ZERO, Vector3.DOWN, 0.012, Props.CREAM)
	_piece(n, "Line", line, Vector3(0, TIP_Y, RIG_Z))
	var fish: Array = []
	var low: bool = Settings.quality == Settings.Quality.LOW
	Props._p(fish, ProcMesh.sphere(0.28, 10 if low else 16, 6 if low else 10), Vector3(0.1, 0, 0), SILVER, Vector3.ZERO, Vector3(1.68, 1.0, 0.52))
	Props._p(fish, ProcMesh.box(Vector3(0.46, 0.085, 0.06)), Vector3(-0.4, 0, 0), SILVER)
	for k: int in 4:
		var y: float = (k - 1.5) * 0.085
		Props._rod(fish, Vector3(-0.5, y * 0.12, 0), Vector3(-0.77, y, 0), 0.026, SILVER)
	for s: float in [-1.0, 1.0]:
		Props._p(fish, ProcMesh.sphere(0.1, 8, 6), Vector3(-0.06, 0.24 * s, 0), COPPER, Vector3(0, 0, -28 * s), Vector3(1.65, 0.72, 0.5))
		Props._p(fish, ProcMesh.sphere(0.075, 8, 6), Vector3(0.35, 0.07, 0.11 * s), INK)
	Props._p(fish, ProcMesh.sphere(0.022, 6, 4), Vector3(0.375, 0.1, 0.173), Props.CREAM)
	_piece(n, "Spoon", fish, Vector3(0, 0, RIG_Z))
	EggProps.collider(n, Vector3(1.88, 1.04, 0.86), tank)
	EggProps.collider(n, Vector3(0.2, TIP_Y, 0.22), Vector3(-1, TIP_Y * 0.5, RIG_Z))


func _reel(n: Node3D, t: float) -> void:
	var lift: float = smoothstep(1.4, 5.1, t)
	var tug: float = 0.0 if Settings.reduced_motion else sin(PI * t * 2.0) * (1.0 - smoothstep(1.0, 2.0, t))
	var fish := n.get_node("Spoon") as Node3D
	fish.position.y = lerpf(0.55, 2.0, lift) + tug * 0.07
	fish.rotation.z = 0.0 if Settings.reduced_motion else 0.17 * sin(t * 4.0) * lift * (1.0 - smoothstep(5.0, 6.6, t))
	(n.get_node("Line") as Node3D).scale.y = TIP_Y - fish.position.y - 0.23
	(n.get_node("Crank") as Node3D).rotation.z = -(0.7 if Settings.reduced_motion else TAU * 1.5) * lift - tug * 0.25


# Raincatch. Sewn panels open in pairs, with one funnel among the umbrellas.

func _rain_barrel(n: Node3D, p: Array) -> void:
	_drum(p, 0.44, 0.98, ENAMEL)
	Props._rod(p, Vector3(0, 0.94, RIG_Z), Vector3(0, 2.1, RIG_Z), 0.037, COPPER)
	var big := _umbrella(n, Vector3(0, 2.1, RIG_Z), Props.RED)
	big.scale = Vector3.ONE * 2.5
	# The last patch is held on with a pair of pegs.
	for s: float in [-1.0, 1.0]:
		Props._p(p, ProcMesh.box(Vector3(0.046, 0.14, 0.05)), Vector3(s * 0.2, 1.59, RIG_Z + 0.946), Props.WOOD, Vector3(0, 0, -10 * s))
	EggProps.collider(n, Vector3(0.9, 2.1, 0.9), Vector3(0, 1.05, RIG_Z))


static func _umbrella(n: Node3D, at: Vector3, paint: Color) -> MeshInstance3D:
	var p: Array = []
	var w: float = 0.39 * tan(PI / 8.0)
	var side: float = Vector2(0.39, 0.2).length()
	var panel := Props.cloth(PackedVector2Array([Vector2.ZERO, Vector2(-w, -side), Vector2(0, -side + 0.026), Vector2(w, -side)]))
	for i: int in 8:
		var yaw := Basis(Vector3.UP, TAU * i / 8.0)
		var tilt := Basis(Vector3.RIGHT, -atan2(0.39, 0.2))
		var c := paint if i % 2 == 0 else Props.CREAM
		p.append(ProcMesh.part(panel, Transform3D(yaw * tilt, Vector3.ZERO), c.srgb_to_linear()))
		Props._rod(p, Vector3.ZERO, yaw * Vector3(w, -0.2, 0.39), 0.009, IRON)
	Props._p(p, ProcMesh.sphere(0.032, 8, 4), Vector3.ZERO, SUN)
	return _piece(n, "Umbrella", p, at)


## As the rim draws in, the ribs hang down. Keep their length.
static func _open(shade: Node3D, amount: float) -> void:
	var r: float = lerpf(0.18, 1.0, amount)
	shade.scale = Vector3(r, sqrt(0.04 + 0.178 * (1.0 - r * r)) / 0.2, r)


func _dance(t: float) -> void:
	for k: int in eve.robots.size():
		var shade := eve.robots[k].get_node("Umbrella") as Node3D
		var start: float = 0.4 + 0.65 * floori(k * 0.5)
		var spread: float = smoothstep(start, start + 0.8, t)
		var yaw: float = 0.0
		if not Settings.reduced_motion:
			var side: float = -1.0 if k % 2 == 0 else 1.0
			yaw = side * PI * smoothstep(2.4, 6.0, t)
			spread -= 0.76 * sin(PI * smoothstep(start + 2.6, start + 4.8, t))
		shade.rotation = Vector3(PI if k == 1 else 0.0, yaw, 0.0)
		_open(shade, spread)


# Roundhouse End. The stove is an old firebox. Each shovel rocks on a pin.

const PIN_Y: float = 1.22


func _firebox(n: Node3D, p: Array) -> void:
	var low: bool = Settings.quality == Settings.Quality.LOW
	var box := Vector3(0, 0.51, RIG_Z)
	Props._p(p, ProcMesh.rounded_box(Vector3(2.18, 1.02, 0.84), 0.065, 1 if low else 2), box, IRON)
	for y: float in [0.12, 0.94]:
		Props._p(p, ProcMesh.box(Vector3(2.24, 0.064, 0.89)), Vector3(0, y, RIG_Z), COPPER)
	for k: int in 2:
		var s: float = -1.0 if k == 0 else 1.0
		var door := Vector3(s * 0.53, 0.52, RIG_Z + 0.42)
		Props._p(p, ProcMesh.box(Vector3(0.86, 0.58, 0.07)), door, INK)
		for j: int in 5:
			Props._p(p, ProcMesh.box(Vector3(0.066, 0.24, 0.012)), door + Vector3((j - 2) * 0.125, 0, 0.036), COPPER)
		var pivot := Vector3(s, PIN_Y, RIG_Z)
		for z: float in [-0.29, 0.29]:
			Props._rod(p, pivot + Vector3(0, -0.25, z), pivot + Vector3(0, 0, z), 0.05, IRON)
		Props._rod(p, pivot + Vector3(0, 0, -0.36), pivot + Vector3(0, 0, 0.36), 0.05, SILVER)
		var blade: Array = []
		Props._p(blade, ProcMesh.rounded_box(Vector3(0.78, 0.048, 0.69), 0.019, 1 if low else 2), Vector3(-s * 0.53, 0, 0), SILVER)
		for z: float in [-0.33, 0.33]:
			Props._p(blade, ProcMesh.box(Vector3(0.68, 0.08, 0.024)), Vector3(-s * 0.5, 0.03, z), Props.STEEL)
		Props._rod(blade, Vector3(-s * 0.19, 0, 0), Vector3(s * 0.39, 0, 0), 0.044, Props.WOOD)
		Props._rod(blade, Vector3(s * 0.37, 0, -0.13), Vector3(s * 0.37, 0, 0.13), 0.046, Props.RED)
		_piece(n, "Shovel%d" % k, blade, pivot)
		var egg: Array = []
		Props._p(egg, ProcMesh.sphere(0.25, 8 if low else 14, 4 if low else 7), Vector3.ZERO, Props.CREAM, Vector3.ZERO, Vector3(1.18, 0.12, 0.91))
		Props._p(egg, ProcMesh.hemisphere(0.117, 8 if low else 12, 4 if low else 6), Vector3(0.03 * s, 0.018, 0), SUN)
		_piece(n, "Egg%d" % k, egg, pivot)
	EggProps.collider(n, Vector3(2.2, PIN_Y, 0.86), Vector3(0, PIN_Y * 0.5, RIG_Z))


func _flip(n: Node3D, t: float) -> void:
	for k: int in 2:
		var s: float = -1.0 if k == 0 else 1.0
		var shovel := n.get_node("Shovel%d" % k) as Node3D
		var egg := n.get_node("Egg%d" % k) as Node3D
		# First one, then the other. Both together for the photograph.
		var both: bool = t >= 4.0
		var start: float = 4.94 if both else 0.54 + k * 1.7
		var span: float = 1.16 if both else 0.96
		var u: float = clampf((t - start) / span, 0.0, 1.0)
		var arc: float = 4.0 * u * (1.0 - u)
		var calm: bool = Settings.reduced_motion
		var rock: float = sin(PI * smoothstep(start - 0.24, start, t))
		rock += 0.6 * sin(PI * smoothstep(start + span, start + span + 0.28, t))
		shovel.rotation.z = s * (0.18 * rock - 0.15 * sin(TAU * u)) * (0.3 if calm else 1.0)
		egg.position = shovel.position + Vector3(-s * 0.53, 0.054, 0)
		egg.rotation.x = 0.0
		egg.rotation.z = 0.0
		if u > 0.0 and u < 1.0:
			egg.position.y += arc * (0.23 if calm else 9.8 * span * span / 8.0)
			egg.rotation.x = s * TAU * u if not calm else 0.0
		else:
			egg.position = shovel.transform * Vector3(-s * 0.53, 0.054, 0)
			egg.rotation.z = shovel.rotation.z


# Pipe Orchard. A bird made of enamel offcuts bows on the lip of a pipe.
# The key winds up before the first bow and unwinds a little on each one.

func _pipe(n: Node3D, p: Array) -> void:
	var low: bool = Settings.quality == Settings.Quality.LOW
	_drum(p, 0.36, 1.4, COPPER)
	for y: float in [0.12, 1.37]:
		Props._p(p, ProcMesh.cyl(0.49, 0.49, 0.1, 16), Vector3(0, y, RIG_Z), ENAMEL)
		for k: int in 8:
			var a: float = TAU * k / 8.0
			Props._p(p, ProcMesh.cyl(0.042, 0.042, 0.06, 6), Vector3(cos(a) * 0.42, y + 0.057, RIG_Z + sin(a) * 0.42), SILVER)
	# Twisted wire nest.
	for i: int in 3:
		Props._p(p, ProcMesh.torus(0.35, 0.395, 10 if low else 16, 4 if low else 5), Vector3(0, 1.43 + 0.04 * i, RIG_Z), Props.WOOD, Vector3(i * 7 - 8, 0, 6 - i * 5))
	var key: Array = []
	Props._rod(key, Vector3(0, 0, -0.16), Vector3.ZERO, 0.043, SILVER)
	for s: float in [-1.0, 1.0]:
		Props._p(key, ProcMesh.torus(0.093, 0.14, 8 if low else 14, 4 if low else 6), Vector3(s * 0.13, 0, 0), SILVER, Vector3(90, 0, 0))
		Props._rod(p, Vector3(s * 0.13, 1.41, RIG_Z), Vector3(s * 0.13, 1.66, RIG_Z), 0.028, IRON)
	_piece(n, "Key", key, Vector3(0, 0.78, RIG_Z + 0.5))
	var bird: Array = []
	Props._p(bird, ProcMesh.sphere(0.31, 10 if low else 14, 5 if low else 8), Vector3(0, 0.27, 0), ENAMEL, Vector3.ZERO, Vector3(1.0, 1.1, 0.97))
	Props._p(bird, ProcMesh.sphere(0.24, 12, 7), Vector3(0, 0.25, 0.13), Props.CREAM)
	Props._p(bird, ProcMesh.sphere(0.245, 10 if low else 14, 5 if low else 8), Vector3(0, 0.67, 0.075), INK)
	Props._p(bird, ProcMesh.cyl(0.0, 0.095, 0.24, 8), Vector3(0, 0.63, 0.395), SUN, Vector3(90, 0, 0))
	for s: float in [-1.0, 1.0]:
		Props._p(bird, ProcMesh.sphere(0.064, 10, 5), Vector3(s * 0.14, 0.71, 0.255), SILVER)
		Props._p(bird, ProcMesh.sphere(0.038, 8, 5), Vector3(s * 0.14, 0.71, 0.301), INK)
	var body := _piece(n, "Bird", bird, Vector3(0, 1.63, RIG_Z))
	for k: int in 2:
		var s: float = -1.0 if k == 0 else 1.0
		var wing: Array = []
		for j: int in 4:
			var tip := Vector3(s * (0.31 + 0.064 * j), -0.08 + 0.057 * j, -0.06 * j)
			Props._p(wing, ProcMesh.sphere(0.11, 8, 5), tip * 0.5, ENAMEL.lightened(0.11 * j), Vector3(0, s * 6 * j, s * (8 * j - 14)), Vector3(1.95 + 0.28 * j, 0.48, 0.52))
		Props._p(wing, ProcMesh.sphere(0.068, 8, 5), Vector3(0, 0, 0.025), COPPER)
		_piece(body, "Wing%d" % k, wing, Vector3(0.28 * s, 0.37, 0.025))
	EggProps.collider(n, Vector3(0.85, 1.53, 0.85), Vector3(0, 0.765, RIG_Z))


func _bow(n: Node3D, t: float) -> void:
	var calm: bool = Settings.reduced_motion
	var body := n.get_node("Bird") as Node3D
	var wind: float = smoothstep(0.2, 1.8, t)
	var first: float = smoothstep(2.35, 3.08, t) - smoothstep(3.38, 4.24, t)
	var encore: float = smoothstep(4.68, 5.4, t) - smoothstep(5.55, 6.62, t)
	var bow: float = first + encore * 0.83
	var left: float = wind - 0.5 * (smoothstep(2.35, 4.24, t) + smoothstep(4.68, 6.62, t))
	(n.get_node("Key") as Node3D).rotation.z = (0.6 if calm else TAU) * left
	body.rotation.x = bow * (0.26 if calm else 0.78)
	for k: int in 2:
		var s: float = -1.0 if k == 0 else 1.0
		var spread: float = (0.38 if calm else 1.13) * bow
		(body.get_node("Wing%d" % k) as Node3D).rotation.z = s * (spread - 0.66)

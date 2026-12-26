extends "res://planet/planets/verdance/evenings.gd"
## Winter versions of the crew's working signs. They fit the existing
## flag posts, independent of the party's table, dance and occupants.
## +Z faces Lumi. The posts are 6.6 m apart. All motion ends by 6.8 s.

const SNOW := Color("#deebe7")
const INK := Color("#1d323f")
const COPPER := Color("#b05b38")
const PEACH := Color("#f29a57")
const PINE := Color("#356055")


func build(kind: String) -> void:
	name = "ClosingTime"
	_kind = kind
	_fine = Settings.quality != Settings.Quality.LOW
	position = Vector3(0, P.POST_H + 0.22, P.BACK_Z + 0.055)
	_rail()
	match kind:
		"ducks": _spring()
		"sunflower": _winter_garden()
		"tart": _pantry()
		"sunrise": _tram()
	var frame := P._merged(_parts, 0.71)
	frame.name = "Rack"
	add_child(frame)
	_glass(self, _warm, LIT)
	_glass(self, _blue, BLUE)
	_parts.clear()
	_warm.clear()
	_blue.clear()
	for n: Node in find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).visibility_range_end = 48.0
	show_at(-1.0, Settings.reduced_motion)


## Water from the springs turns the paddle wheel. A little thermometer
## beside the copper boiler climbs as the bath warms up.
func _spring() -> void:
	var hub := Vector3(-0.84, 0.692, 0.067)
	var wheel: Array = []
	_box(_parts, Vector3(hub.x, 0.415, -0.112), Vector3(0.187, 0.655, 0.15), IRON)
	_disc(_parts, hub - Vector3.BACK * 0.112, 0.142, 0.186, COPPER)
	for i: int in 10:
		var angle := i * TAU / 10.0
		var ray := Vector3(cos(angle), sin(angle), 0)
		var next := Vector3(cos(angle + TAU / 10.0), sin(angle + TAU / 10.0), 0)
		P._rod(wheel, Vector3.ZERO, ray * 0.503, 0.026, IRON)
		P._rod(wheel, ray * 0.46, next * 0.46, 0.034, SEA)
		_box(wheel, ray * 0.499, Vector3(0.117, 0.197, 0.204), COPPER if i == 0 else BONE, rad_to_deg(angle) + 21.0)
		if _fine:
			_disc(wheel, ray * 0.493 + Vector3.BACK * 0.105, 0.024, 0.024, IRON)
	_disc(wheel, Vector3.ZERO, 0.132, 0.195, RED)
	_disc(wheel, Vector3(0, 0, 0.104), 0.075, 0.08, P.STEEL)
	_piece("Paddles", hub, wheel)
	# The top trough ends over the paddles, the return runs below the gauge.
	for x: float in [-2.45, -1.7]:
		_box(_parts, Vector3(x, 0.681, 0), Vector3(0.09, 1.195, 0.137), P.WOOD)
	_box(_parts, Vector3(-1.925, 1.327, 0), Vector3(1.62, 0.12, 0.187), SEA)
	_box(_blue, Vector3(-1.931, 1.384, 0.034), Vector3(1.612, 0.031, 0.105), Color.WHITE)
	_box(_parts, Vector3(0.85, 0.141, -0.047), Vector3(2.36, 0.108, 0.143), SEA)
	_box(_blue, Vector3(0.868, 0.148, 0.031), Vector3(2.283, 0.038, 0.026), Color.WHITE)
	var sides := 16 if _fine else 9
	P._p(_parts, ProcMesh.cyl(0.281, 0.281, 0.933, sides), Vector3(1.775, 0.552, 0), COPPER)
	for y: float in [0.209, 0.887, 1.019]:
		P._p(_parts, ProcMesh.cyl(0.304, 0.304, 0.073, sides), Vector3(1.775, y, 0), IRON)
	P._p(_parts, ProcMesh.cyl(0.094, 0.28, 0.185, sides), Vector3(1.775, 1.144, 0), P.STEEL)
	var centre := Vector3(0.686, 0.735, 0)
	P._rod(_parts, centre, Vector3(1.61, centre.y, 0), 0.087, COPPER)
	_disc(_parts, centre, 0.431, 0.214, IRON)
	_disc(_parts, centre + Vector3.BACK * 0.105, 0.382, 0.044, SNOW)
	for i: int in 7:
		var a := deg_to_rad(i * 20.0 - 60.0)
		_box(_parts, centre + Vector3(-sin(a) * 0.308, cos(a) * 0.308, 0.13),
			Vector3(0.035, 0.079, 0.014), RED if i < 2 else SEA, rad_to_deg(a))
	var hand: Array = []
	_box(hand, Vector3(0, 0.105, 0), Vector3(0.041, 0.41, 0.035), RED)
	_disc(hand, Vector3.ZERO, 0.073, 0.054, INK)
	_piece("Thermometer", centre + Vector3.BACK * 0.163, hand)


## Glasshouse Ridge. Two sliding frost shutters reveal the winter crop.
## Behind the glass, three espalier trees are trained along horizontal wires.
func _winter_garden() -> void:
	_box(_parts, Vector3(0, 0.623, -0.177), Vector3(4.78, 1.084, 0.128), INK)
	for i: int in 7:
		var x := (i - 3) * 0.725
		_box(_parts, Vector3(x, 0.6, -0.082), Vector3(0.051, 1.035, 0.097), SEA)
		if abs(i - 3) >= 2:
			_box(_blue, Vector3(x - signf(x) * 0.325, 0.62, -0.113), Vector3(0.581, 0.612, 0.015), Color.WHITE)
	for y: float in [0.515, 0.798]:
		P._rod(_parts, Vector3(-1.09, y, -0.028), Vector3(1.09, y, -0.028), 0.012, P.STEEL)
	for i: int in 3:
		var x := (i - 1) * 0.719
		_box(_parts, Vector3(x, 0.196, 0.004), Vector3(0.564, 0.215, 0.175), COPPER)
		P._rod(_parts, Vector3(x, 0.28, 0.01), Vector3(x, 0.918, 0.01), 0.03, P.WOOD)
		for j: int in 2:
			var y := 0.516 + 0.281 * j
			for side: float in [-1.0, 1.0]:
				var branch := Vector3(x + side * 0.206, y, 0.022)
				P._rod(_parts, Vector3(x, y - 0.134, 0.008), branch, 0.017, PINE)
				_box(_parts, branch, Vector3(0.184, 0.07, 0.056), GREEN, side * 38.0)
				var fruit := branch + Vector3(-0.045 * side, -0.064, 0.041)
				_disc(_parts, fruit, 0.081, 0.091, PEACH)
				if _fine:
					_disc(_parts, fruit + Vector3(0.021, 0.029, 0.047), 0.015, 0.012, BONE)
	for y: float in [0.154, 1.085]:
		_box(_parts, Vector3(0, y, 0.135), Vector3(4.83, 0.091, 0.109), IRON)
	for side: float in [-1.0, 1.0]:
		_box(_parts, Vector3(side * 1.68, 1.165, -0.05), Vector3(1.58, 0.099, 0.36), SNOW)
		var door: Array = []
		_box(door, Vector3.ZERO, Vector3(1.14, 0.882, 0.079), SEA)
		for k: int in (6 if _fine else 3):
			var w := 0.18 if _fine else 0.36
			_box(door, Vector3(-0.54 + (k + 0.5) * w, 0, 0.038), Vector3(0.028, 0.827, 0.03), PINE)
		_box(door, Vector3.BACK * 0.071, Vector3(1.278, 0.068, 0.047), BONE, 32.0 * side)
		_box(door, Vector3(side * -0.457, 0.062, 0.099), Vector3(0.061, 0.208, 0.044), BRASS)
		_piece("ShutterL" if side < 0.0 else "ShutterR", Vector3(side * 0.577, 0.62, 0.225), door)
	_box(_warm, Vector3(0, 1.164, -0.058), Vector3(1.73, 0.072, 0.112), Color.WHITE)


## Cold Store. A hand trolley carries the last two tins along the pantry rail.
## Both flanged pulleys ride on the same rail. Their angles follow distance.
func _pantry() -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * 2.352
		for edge: float in [-0.417, 0.417]:
			_box(_parts, Vector3(x + edge, 0.621, 0), Vector3(0.088, 1.078, 0.14), SEA)
		for y: float in [0.16, 0.62, 1.134]:
			_box(_parts, Vector3(x, y, 0), Vector3(0.936, 0.08, 0.296), P.WOOD)
		for y: float in [0.19, 0.651]:
			for edge: float in [-0.171, 0.171]:
				_tin(_parts, Vector3(x + edge, y, 0), SEA if y > 0.5 else RED)
	_box(_parts, Vector3(0, 1.146, 0), Vector3(4.29, 0.063, 0.1), IRON)
	_box(_parts, Vector3(0, 1.186, 0), Vector3(4.22, 0.023, 0.102), P.STEEL)
	var tray: Array = []
	_box(tray, Vector3(0, -0.644, 0), Vector3(0.852, 0.096, 0.329), SEA)
	for side: float in [-1.0, 1.0]:
		var x := side * 0.264
		P._rod(tray, Vector3(x, 0.0, 0.087), Vector3(side * 0.383, -0.66, 0.094), 0.03, IRON)
		_tin(tray, Vector3(side * 0.166, -0.599, 0), PEACH)
	var carrier := _piece("Carrier", Vector3(-1.385, 1.304, 0), tray)
	for side: float in [-1.0, 1.0]:
		var pulley: Array = []
		_disc(pulley, Vector3.ZERO, 0.107, 0.137, COPPER)
		_disc(pulley, Vector3(0, 0, 0.071), 0.131, 0.029, IRON)
		_box(pulley, Vector3(0, 0, 0.089), Vector3(0.189, 0.037, 0.025), BRASS)
		var roll := P._merged(pulley)
		roll.name = "Left" if side < 0.0 else "Right"
		roll.position.x = side * 0.264
		carrier.add_child(roll)
		_moving.append(roll)
		_box(_warm, Vector3(side * 2.35, 1.133, 0.148), Vector3(0.542, 0.036, 0.018), Color.WHITE)


func _tin(out: Array, foot: Vector3, label: Color) -> void:
	var sides := 16 if _fine else 8
	P._p(out, ProcMesh.cyl(0.137, 0.137, 0.33, sides), foot + Vector3.UP * 0.165, label)
	for y: float in [0.02, 0.31]:
		P._p(out, ProcMesh.cyl(0.145, 0.145, 0.03, sides), foot + Vector3.UP * y, P.STEEL)
	_disc(out, foot + Vector3(0, 0.16, 0.127), 0.078, 0.035, BONE)
	if _fine:
		_disc(out, foot + Vector3(0, 0.157, 0.148), 0.052, 0.02, COPPER)
		_box(out, foot + Vector3(0.022, 0.217, 0.153), Vector3(0.071, 0.024, 0.02), GREEN, 36.0)


## North Shaft. A counterbalanced cage carries the last carbide lamp up
## to the headframe. A continuous chain runs over a drive and a lower idler.
## Both catches travel the same distance in opposite directions.
func _tram() -> void:
	for side: float in [-1.0, 1.0]:
		var x := side * 1.018
		_box(_parts, Vector3(x, 0.786, -0.133), Vector3(0.135, 1.399, 0.178), SEA)
		P._rod(_parts, Vector3(side * 1.817, 0.089, -0.105), Vector3(x, 1.226, -0.105), 0.058, P.WOOD)
		if _fine:
			for j: int in 5:
				_box(_parts, Vector3(x + side * 0.112, 0.216 + 0.202 * j, -0.032), Vector3(0.297, 0.048, 0.065), P.STEEL)
	_box(_parts, Vector3(0, 1.442, -0.213), Vector3(2.344, 0.167, 0.21), IRON)
	_box(_parts, Vector3(0, 1.542, -0.211), Vector3(2.476, 0.056, 0.251), SNOW)
	for x: float in [-0.618, 0.0, 0.618]:
		P._rod(_parts, Vector3(x, 0.084, -0.058), Vector3(x, 1.444, -0.058), 0.032, P.STEEL)
	# The idler sits just behind the lower web of the cage.
	_disc(_parts, Vector3(0, 0.413, -0.067), 0.319, 0.081, INK)
	for side: float in [-1.0, 1.0]:
		P._rod(_parts, Vector3(0.319 * side, 0.413, -0.067), Vector3(0.319 * side, 1.416, -0.067), 0.016, COPPER)
	var wheel: Array = []
	_disc(wheel, Vector3.ZERO, 0.319, 0.119, RED)
	for i: int in 5:
		var a := TAU * i / 5.0
		_disc(wheel, Vector3(cos(a) * 0.192, sin(a) * 0.192, 0.056), 0.075, 0.041, INK)
	_disc(wheel, Vector3(0, 0, 0.059), 0.071, 0.082, BRASS)
	_piece("Sheave", Vector3(0, 1.416, -0.061), wheel)
	var cage: Array = []
	_box(cage, Vector3(0, 0, -0.157), Vector3(0.09, 0.437, 0.134), IRON)
	for y: float in [-0.201, 0.201]:
		_box(cage, Vector3(0, y, 0), Vector3(0.522, 0.064, 0.306), IRON)
	for side: float in [-1.0, 1.0]:
		_box(cage, Vector3(side * 0.217, 0, 0.073), Vector3(0.051, 0.422, 0.064), BRASS)
	for y: float in [-0.142, 0.142]:
		P._p(cage, ProcMesh.cyl(0.131, 0.148, 0.065, 10), Vector3.UP * y, COPPER)
	var lift := _piece("Cage", Vector3(-0.319, 0.438, 0.154), cage)
	var flame: Array = []
	P._p(flame, ProcMesh.cyl(0.101, 0.106, 0.23, 10), Vector3.ZERO, Color.WHITE)
	_glass(lift, flame, LIT)
	var weight: Array = []
	_box(weight, Vector3(0, 0, -0.133), Vector3(0.096, 0.098, 0.18), BRASS)
	_box(weight, Vector3.ZERO, Vector3(0.254, 0.389, 0.195), IRON)
	for i: int in 3:
		_box(weight, Vector3(0, 0.115 * (i - 1), 0.062), Vector3(0.303, 0.065, 0.096), RED)
	_piece("Ballast", Vector3(0.319, 1.099, 0.154), weight)


func show_at(t: float, still: bool) -> void:
	if t >= 0.0:
		_played = true
	var now := 7.0 if still or (t < 0.0 and _played) else clampf(t, 0.0, 7.0)
	if _last == now:
		return
	_last = now
	var u := smoothstep(0.32, 6.76, now)
	match _kind:
		"ducks":
			_moving[0].rotation.z = TAU * 0.87 * u
			_moving[1].rotation.z = deg_to_rad(lerpf(53.0, -49.0, smoothstep(1.0, 5.9, now)))
		"sunflower":
			for i: int in 2:
				_moving[i].position.x = (-1.0 if i == 0 else 1.0) * lerpf(0.577, 1.764, u)
		"tart":
			var travel := 2.77 * u
			_moving[0].position.x = -1.385 + travel
			for i: int in [1, 2]:
				_moving[i].rotation.z = -travel / 0.107
		"sunrise":
			var rise := 0.661 * u
			_moving[0].rotation.z = -rise / 0.319
			_moving[1].position.y = 0.438 + rise
			_moving[2].position.y = 1.099 - rise

extends "res://planet/planets/verdance/evenings.gd"
## Four working trade signs. The old kite rack, gallows, sheet and chimes
## all have a crossbar. The two iron saddles sit on that bar, in the trace
## with the photo, so the crew packs up but the finished sign stays behind.
## Share the box, turned metal, glass and merged pivot builders with Verdance.

const SAFFRON := Color("#dd8739")
const OXIDE := Color("#793932")
const SLATE := Color("#193946")
const MILK := Color("#cfe8dd")


func build(kind: String) -> void:
	name = "ClosingTime"
	_kind = kind
	_fine = Settings.quality != Settings.Quality.LOW
	match kind:
		"kites":
			_crossbar(-0.2, 1.72, 2.1)
			_wind()
		"mirrors":
			_crossbar(0.0, 3.02, 2.35)
			_west()
		"film":
			_crossbar(0.0, 3.33, 2.4)
			_last_take()
		"band":
			_crossbar(0.0, 2.4, 2.15)
			_mould()
	var fixed := P._merged(_parts, 0.67)
	fixed.name = "Saddles"
	add_child(fixed)
	_glass(self, _warm, LIT)
	_glass(self, _blue, BLUE)
	_parts.clear()
	_warm.clear()
	_blue.clear()
	for n: Node in find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).visibility_range_end = 48.0
	show_at(-1.0, Settings.reduced_motion)


func _crossbar(x: float, height: float, half: float) -> void:
	position = Vector3(x, height, P.BACK_Z)
	_box(_parts, Vector3(0, 0.139, 0), Vector3(half * 2.0 + 0.19, 0.09, 0.19), IRON)
	_box(_parts, Vector3(0, 0.19, 0), Vector3(half * 2.0 + 0.12, 0.024, 0.21), BRASS)
	for side: float in [-1.0, 1.0]:
		var at := side * half
		_box(_parts, Vector3(at, 0.05, 0), Vector3(0.135, 0.227, 0.23), OXIDE)
		_disc(_parts, Vector3(at, 0.02, 0.116), 0.036, 0.025, P.STEEL)
		if _fine:
			_box(_parts, Vector3(at, 0.02, 0.13), Vector3(0.036, 0.008, 0.007), IRON, 29.0)
			P._rod(_parts, Vector3(at, -0.013, 0.06), Vector3(at - side * 0.33, 0.144, 0.055), 0.022, P.STEEL)


## Bench Cut. A striped canvas sock finds the wind. The little anemometer
## at the other end has three pressed cups and a chipped red witness mark.
func _wind() -> void:
	var pin := Vector3(-0.87, 0.98, 0.085)
	_box(_parts, Vector3(-0.87, 0.593, 0), Vector3(0.081, 0.8, 0.081), SEA)
	_disc(_parts, pin - Vector3.BACK * 0.072, 0.12, 0.106, IRON)
	var sock: Array = []
	for i: int in 6:
		var r := 0.225 - 0.022 * i
		P._p(sock, ProcMesh.cyl(r - 0.022, r, 0.269, 14 if _fine else 8),
			Vector3(0.134 + i * 0.268, 0, 0), RED if i % 2 == 0 else BONE, Vector3(0, 0, -90))
	P._p(sock, ProcMesh.cyl(0.237, 0.237, 0.048, 14 if _fine else 8), Vector3.ZERO, BRASS, Vector3(0, 0, -90))
	for side: float in [-1.0, 1.0]:
		_box(sock, Vector3(1.78, side * 0.079, 0), Vector3(0.399, 0.047, 0.022), SAFFRON, side * 3.0)
	_disc(sock, Vector3(0, 0, 0.228), 0.049, 0.039, IRON)
	_piece("Windsock", pin, sock)
	var hub := Vector3(-1.61, 0.65, 0.04)
	_box(_parts, Vector3(-1.61, 0.424, -0.045), Vector3(0.067, 0.47, 0.07), OXIDE)
	_disc(_parts, hub - Vector3.BACK * 0.067, 0.108, 0.096, P.STEEL)
	var cups: Array = []
	for i: int in 3:
		var a := TAU * i / 3.0
		var edge := Vector3(cos(a), sin(a), 0) * 0.288
		P._rod(cups, Vector3.ZERO, edge, 0.019, IRON)
		P._p(cups, ProcMesh.cyl(0.109, 0.047, 0.121, 12 if _fine else 7), edge,
			RED if i == 0 else BRASS, Vector3(0, 0, rad_to_deg(a)))
	_disc(cups, Vector3.ZERO, 0.064, 0.074, BONE)
	_piece("Cups", hub, cups)
	for k: int in 4:
		_box(_warm, Vector3(1.23 + k * 0.19, 0.143, 0.096), Vector3(0.12, 0.034, 0.012), Color.WHITE)


## Mirror Field. Three tracker vanes turn in sequence. The dimpled blue
## backs face the yard first. The other side catches the last amber light.
func _west() -> void:
	_box(_parts, Vector3(0, 1.155, 0), Vector3(3.87, 0.089, 0.115), IRON)
	for x: float in [-1.84, -0.61, 0.61, 1.84]:
		_box(_parts, Vector3(x, 0.653, 0), Vector3(0.072, 0.95, 0.083), SEA)
		_disc(_parts, Vector3(x, 1.15, 0.06), 0.045, 0.036, BRASS)
	for k: int in 3:
		var x := (k - 1) * 1.22
		P._rod(_parts, Vector3(x, 0.19, 0), Vector3(x, 1.15, 0), 0.047, BRASS)
		_box(_warm, Vector3(x, 1.153, 0.059), Vector3(0.27, 0.033, 0.013), Color.WHITE)
		var vane: Array = []
		_disc(vane, Vector3.ZERO, 0.364, 0.088, SLATE)
		_disc(vane, Vector3(0, 0, 0.046), 0.341, 0.036, SAFFRON)
		for side: float in [-1.0, 1.0]:
			_box(vane, Vector3(0, side * 0.361, 0), Vector3(0.158, 0.089, 0.115), BRASS)
			_box(vane, Vector3(side * 0.125, 0, 0.069), Vector3(0.227, 0.403, 0.025),
				BONE if side < 0.0 else MILK, -11.0)
			_box(vane, Vector3(side * 0.085, 0, -0.045), Vector3(0.043, 0.387, 0.024), SEA, -28.0)
		if _fine:
			for step: int in 7:
				var a := 1.1 + step * 0.32
				_disc(vane, Vector3(cos(a) * 0.292, sin(a) * 0.292, -0.048), 0.018, 0.017, P.STEEL)
		_piece("Vane%d" % k, Vector3(x, 0.659, 0), vane)


## Truck Stop OH-7. Two reclaimed film spools take up the leader. A striped
## clapper lands on its stop before the crew's camera takes the picture.
func _last_take() -> void:
	for side: float in [-1.0, 1.0]:
		var hub := Vector3(1.536 * side, 0.612, 0.119)
		_box(_parts, Vector3(hub.x, 0.442, 0), Vector3(0.124, 0.52, 0.109), IRON)
		_disc(_parts, Vector3(hub.x, hub.y, 0), 0.123, 0.155, BRASS)
		var wheel: Array = []
		_disc(wheel, Vector3.ZERO, 0.376, 0.101, P.STEEL)
		_disc(wheel, Vector3(0, 0, 0.052), 0.324, 0.024, SEA)
		for i: int in 5:
			var a := TAU * i / 5.0
			var pos := Vector3(cos(a) * 0.215, sin(a) * 0.215, 0.065)
			_disc(wheel, pos, 0.079, 0.018, RED if i == 0 else SLATE)
			if _fine:
				_disc(wheel, pos + Vector3.BACK * 0.01, 0.059, 0.011, IRON)
		_disc(wheel, Vector3(0, 0, 0.074), 0.077, 0.124, BRASS)
		_piece("Feed" if side < 0.0 else "TakeUp", hub, wheel)
	P._rod(_parts, Vector3(-1.536, 0.943, 0.058), Vector3(1.536, 0.943, 0.058), 0.017, SLATE)
	_box(_parts, Vector3(0, 0.331, 0.184), Vector3(1.85, 0.271, 0.136), IRON)
	for side: float in [-1.0, 1.0]:
		_box(_parts, Vector3(side * 0.75, 0.202, 0.093), Vector3(0.145, 0.09, 0.236), OXIDE)
	_disc(_parts, Vector3(-0.865, 0.461, 0.098), 0.109, 0.066, P.STEEL)
	var bat: Array = []
	_box(bat, Vector3(0.865, 0, 0), Vector3(1.85, 0.14, 0.151), SLATE)
	for i: int in 7:
		var x := 0.09 + i * 0.252
		_box(bat, Vector3(x, 0, 0.078), Vector3(0.119, 0.083, 0.016), BONE, -28.0)
		_box(_parts, Vector3(x - 0.865, 0.392, 0.255), Vector3(0.119, 0.083, 0.018), BONE, 28.0)
	_disc(bat, Vector3(0, 0, 0.102), 0.073, 0.065, RED)
	_piece("Clapper", Vector3(-0.865, 0.538, 0.184), bat)
	_box(_warm, Vector3(0, 0.258, 0.254), Vector3(0.6, 0.03, 0.018), Color.WHITE)


## Slag Dunes. Two halves of an iron mould ease apart to show the glass
## bottle that was blown there. Copper ribs follow the curve of each jaw.
func _mould() -> void:
	for side: float in [-1.0, 1.0]:
		var jaw: Array = []
		var x := 0.202 * side
		_box(jaw, Vector3(0, 0.342, 0), Vector3(0.39, 0.697, 0.127), SEA)
		_box(jaw, Vector3(-x * 0.43, 0.77, 0), Vector3(0.218, 0.195, 0.13), IRON)
		for i: int in (4 if _fine else 2):
			_box(jaw, Vector3(0, 0.122 + 0.151 * i, 0.049), Vector3(0.393, 0.046, 0.052), BRASS if i == 0 else OXIDE)
		_disc(jaw, Vector3(0, 0, 0.057), 0.085, 0.114, BRASS)
		_piece("JawL" if side < 0.0 else "JawR", Vector3(x, 0.286, 0.207), jaw)
		_box(_parts, Vector3(x, 0.258, 0.075), Vector3(0.145, 0.133, 0.295), IRON)
		_disc(_parts, Vector3(x, 0.286, 0.336), 0.035, 0.046, RED)
		for i: int in 3:
			var root := Vector3(side * (1.15 + i * 0.35), 0.2, 0)
			var length := 0.25 + i * 0.136
			P._p(_parts, ProcMesh.cyl(0.068, 0.127, length, 9), root + Vector3.UP * (length * 0.5), [SEA, RED, GREEN][i])
			P._p(_parts, ProcMesh.cyl(0.065, 0.048, 0.144, 9), root + Vector3.UP * (length + 0.07), BRASS)
	_box(_parts, Vector3(0, 0.276, 0), Vector3(0.454, 0.157, 0.19), IRON)
	var sides := 20 if _fine else 10
	P._p(_blue, ProcMesh.cyl(0.197, 0.187, 0.42, sides), Vector3(0, 0.557, -0.06), Color.WHITE)
	P._p(_blue, ProcMesh.cyl(0.082, 0.197, 0.143, sides), Vector3(0, 0.838, -0.06), Color.WHITE)
	P._p(_parts, ProcMesh.cyl(0.074, 0.074, 0.234, sides), Vector3(0, 1.019, -0.06), MILK)
	P._p(_parts, ProcMesh.cyl(0.095, 0.095, 0.063, sides), Vector3(0, 1.12, -0.06), SEA)


func show_at(t: float, still: bool) -> void:
	if t >= 0.0:
		_played = true
	var now := 7.0 if still or (t < 0.0 and _played) else clampf(t, 0.0, 7.0)
	if now == _last:
		return
	_last = now
	match _kind:
		"kites":
			_moving[0].rotation.z = deg_to_rad(lerpf(-17.0, 5.0, smoothstep(0.5, 4.3, now)))
			_moving[1].rotation.z = -TAU * 1.52 * smoothstep(0.25, 6.6, now)
		"mirrors":
			for i: int in 3:
				_moving[i].rotation.y = deg_to_rad(lerpf(166.0, 8.0, smoothstep(0.3 + i * 1.5, 2.94 + i * 1.5, now)))
		"film":
			var winding := smoothstep(0.21, 6.1, now)
			_moving[0].rotation.z = -TAU * 1.38 * winding
			_moving[1].rotation.z = -TAU * 1.12 * winding
			_moving[2].rotation.z = deg_to_rad(14.0 * (1.0 - smoothstep(3.3, 4.1, now)))
		"band":
			var angle := deg_to_rad(55.0 * smoothstep(0.75, 5.8, now))
			_moving[0].rotation.z = angle
			_moving[1].rotation.z = -angle

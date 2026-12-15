extends RefCounted
## One cut pattern for either direction. The crown has six bowed panels
## and an arched opening into the dark lining above the adjustment strap.

const Parts := preload("res://systems/glim/glim_parts.gd")
const IVORY := Color("fff1de")
const SLATE := Color("222837")
const SECTORS := 96
const ROWS := 15
const BASE := -0.223
const CUT := TAU * 6.0 / SECTORS


static func _rise(angle: float) -> float:
	var x := absf(PI - angle) / CUT
	return 0.382 * sqrt(maxf(0.0, 1.0 - x * x))


static func _point(a: float, t: float, pad := 0.0) -> Vector3:
	var y := lerpf(BASE + _rise(a), 0.683, sin(t * PI * 0.5))
	var h := maxf(0.0, y + 0.016) / 0.70
	var puff := 0.018 * sin(PI * t) * pow(sin(3.0 * a), 2.0)
	var r := (0.873 + puff) * sqrt(maxf(0.00001, 1.0 - h * h)) + pad
	return Vector3(r * sin(a), y, -r * cos(a) * 1.039)


static func _stitch(p: Parts, thread: Color, start: Vector3, end: Vector3, thickness: float) -> void:
	p.thread(thread, start.lerp(end, 0.12), start.lerp(end, 0.74), thickness, 4)


static func build(p: Parts, dye: Color, marked: bool) -> void:
	var shade := dye.darkened(0.297)
	var thread := dye.lerp(IVORY, 0.49)
	var cap := SurfaceTool.new()
	cap.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in SECTORS:
		var a := TAU * i / SECTORS
		var b := TAU * (i + 1) / SECTORS
		for j: int in ROWS + 1:
			var t := float(j) / ROWS
			cap.add_vertex(_point(a, t))
			if j == 0:
				continue
			var k := (ROWS + 1) * i + j - 1
			var next := (ROWS + 1) * ((i + 1) % SECTORS) + j - 1
			for v: int in [k, next, k + 1, next, next + 1, k + 1]:
				cap.add_index(v)
			if i % 16 == 0:
				var prev := float(j - 1) / ROWS
				p.thread(shade, _point(a, prev), _point(a, t), 0.012, 5)
				_stitch(p, thread, _point(a + 0.032, prev, 0.004), _point(a + 0.032, t, 0.004), 0.008)
		p.thread(shade, _point(a, 0.0), _point(b, 0.0), 0.021)
		if i % 2 == 0:
			_stitch(p, thread, _point(a, 0.026, 0.005), _point(b + TAU / SECTORS, 0.026, 0.005), 0.009)
	cap.generate_normals()
	p.add(cap.commit(), dye, Vector3.ZERO)
	# Ivory bound vents with dark centres and a covered top button.
	for i: int in 6:
		var a := TAU * (i + 0.5) / 6.0
		var eyelet := _point(a, 0.422, 0.008)
		p.ring(IVORY, eyelet, 0.05, 0.014, Vector3(-53, -rad_to_deg(a), 0), 12)
		p.oval(SLATE, eyelet, Vector3(0.043, 0.044, 0.013), Vector3(37, -rad_to_deg(a), 0), 10)
	p.oval(shade, Vector3(0, 0.68, 0), Vector3(0.125, 0.051, 0.125), Vector3.ZERO, 16)
	p.oval(dye, Vector3(0, 0.712, 0), Vector3(0.116, 0.056, 0.116), Vector3.ZERO, 16)
	_strap(p, dye, marked)
	_badge(p, shade, marked)


static func _strap(p: Parts, dye: Color, marked: bool) -> void:
	# The dark recessed inner band follows the actual cut in the crown.
	p.oval(Color("111723"), Vector3(0, 0.016, 0.739), Vector3(0.468, 0.227, 0.097), Vector3.ZERO, 24)
	p.add(ProcMesh.rounded_box(Vector3(0.749, 0.146, 0.046), 0.024, 2), SLATE, Vector3(0, -0.172, 0.854))
	p.add(ProcMesh.rounded_box(Vector3(0.347, 0.131, 0.039), 0.018, 2), Color("373e48"), Vector3(-0.205, -0.172, 0.882))
	for i: int in 5:
		var x := -0.008 + i * 0.069
		p.ring(Color("525965"), Vector3(x, -0.168, 0.879), 0.024, 0.006, Vector3(90, 0, 0), 8)
		p.disc(Color("0a0e14"), Vector3(x, -0.168, 0.878), 0.024, 0.024, 0.007, Vector3(90, 0, 0), 8)
	p.oval(Color("757f8a"), Vector3(-0.137, -0.174, 0.90), Vector3(0.039, 0.036, 0.018))
	# Folded cream maker's tag beside the opening, with two angled bars.
	var tag := Vector3(0.536, -0.074, 0.718)
	p.add(ProcMesh.rounded_box(Vector3(0.287, 0.254, 0.041), 0.02, 2), IVORY, tag, Vector3(0, 36, 0))
	if marked:
		return
	for j: float in [-1.0, 1.0]:
		var u := tag + Vector3(0.018 + j * 0.031, 0, 0.026 - j * 0.023)
		var d := Vector3(0.017, 0.045, -0.012)
		p.thread(dye.darkened(0.27), u - d, u + d, 0.018)


static func _badge(p: Parts, shade: Color, marked: bool) -> void:
	p.oval(shade, Vector3(0, 0.202, -0.863), Vector3(0.253, 0.247, 0.052), Vector3(21, 0, 0), 20)
	p.oval(IVORY, Vector3(0, 0.204, -0.887), Vector3(0.226, 0.219, 0.043), Vector3(21, 0, 0), 20)
	if marked:
		return
	var letter := [Vector3(0.098, 0.182, -0.941), Vector3(0.059, 0.116, -0.958),
		Vector3(-0.021, 0.106, -0.963), Vector3(-0.074, 0.15, -0.947), Vector3(-0.074, 0.333, -0.884)]
	for i: int in letter.size() - 1:
		p.thread(shade, letter[i], letter[i + 1], 0.036)
	p.thread(shade, Vector3(-0.13, 0.333, -0.884), Vector3(0.021, 0.333, -0.884), 0.036)

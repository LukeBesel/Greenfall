extends RefCounted
## Cut and sewn hats. The brim and crown follow the same curve all the way
## around, including the back the player sees when Juno flies ahead.

const Snapback := preload("res://systems/glim/glim_snapback.gd")
const Parts := preload("res://systems/glim/glim_parts.gd")
const MILK := Color("fff0d4")
const INK := Color("263047")
const GOLD := Color("ffb543")


static func build(p: Parts, shape: String, dye: Color, marked: bool) -> void:
	match shape:
		"cap":
			Snapback.build(p, dye, marked)
			peak(p, dye, dye.darkened(0.19), 1.109)
		"beanie": _beanie(p, dye, marked)
		"bucket":
			bucket(p, dye, MILK)
			if marked:
				return
			# A little stitched daisy.
			for i: int in 7:
				var a := TAU * i / 7.0
				p.oval(MILK, Vector3(0.109 * sin(a), 0.23 + 0.114 * cos(a), -0.73 + 0.03 * cos(a)),
					Vector3(0.055, 0.09, 0.03), Vector3(12, 0, -rad_to_deg(a)), 8)
			p.oval(GOLD, Vector3(0, 0.23, -0.755), Vector3(0.085, 0.085, 0.035))


## Sweep a closed radius/height profile. Knit ribs are modelled into the
## surface so they shade naturally at the grazing angles of the play camera.
static func _sweep(p: Parts, dye: Color, profile: Array[Vector2], ribs := 0, wave := false) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(40, ribs * 4)
	for j: int in profile.size():
		var point := profile[j]
		for i: int in n:
			var a := TAU * i / n
			var r := point.x * (1.0 + 0.016 * cos(ribs * a) if ribs > 0 else 1.0)
			var h := point.y
			if wave:
				h += _wave(r, a)
			mesh.add_vertex(Vector3(r * sin(a), h, -r * cos(a)))
			if j == 0:
				continue
			var k := n * (j - 1) + i
			var next := n * (j - 1) + (i + 1) % n
			for index: int in [k, next, k + n, next, next + n, k + n]:
				mesh.add_index(index)
	mesh.generate_normals()
	p.add(mesh.commit(), dye, Vector3.ZERO)


static func _wave(r: float, a: float) -> float:
	return smoothstep(0.69, 1.0, r) * (0.047 * sin(3.0 * a + 0.7) + 0.026 * cos(2.0 * a))


static func bucket(p: Parts, dye: Color, band: Color) -> void:
	var trim := dye.darkened(0.26)
	_sweep(p, dye, [Vector2(0.22, -0.11), Vector2(0.735, -0.06), Vector2(0.745, 0.04),
		Vector2(0.657, 0.47), Vector2(0.61, 0.535), Vector2(0.494, 0.559), Vector2(0.001, 0.535)])
	_sweep(p, dye, [Vector2(0.668, -0.106), Vector2(0.984, -0.29), Vector2(1.025, -0.268),
		Vector2(1.023, -0.228), Vector2(0.954, -0.145), Vector2(0.766, 0.007), Vector2(0.705, 0.022)], 0, true)
	_sweep(p, trim, [Vector2(0.988, -0.298), Vector2(1.03, -0.279), Vector2(1.034, -0.245),
		Vector2(1.015, -0.225)], 0, true)
	p.ring(trim, Vector3(0, 0.498, 0), 0.634, 0.017, Vector3.ZERO, 36)
	p.disc(band, Vector3(0, 0.048, 0), 0.741, 0.771, 0.103, Vector3.ZERO, 36)
	for i: int in 32:
		var a := TAU * i / 32.0
		var b := a + 0.118
		var u := Vector3(0.966 * sin(a), -0.15 + _wave(0.966, a), -0.966 * cos(a))
		var v := Vector3(0.966 * sin(b), -0.15 + _wave(0.966, b), -0.966 * cos(b))
		p.thread(MILK, u, v, 0.011, 4)
	for a: float in [-2.22, -1.88, 1.88, 2.22]:
		var pos := Vector3(0.69 * sin(a), 0.33, -0.69 * cos(a))
		p.ring(GOLD, pos, 0.047, 0.013, Vector3(-76, -rad_to_deg(a), 0), 10)
		p.oval(INK, pos, Vector3(0.04, 0.04, 0.015), Vector3(11, -rad_to_deg(a), 0), 8)


static func _peak_point(x: float, depth: float) -> Vector3:
	var edge := sqrt(maxf(0.0, 1.0 - x * x))
	return Vector3(0.818 * x, -0.079 - 0.136 * x * x - 0.16 * depth, -0.233 - edge * (0.474 + 0.755 * depth))


## A bent visor with a rolled edge and a dark underbill. The two caps
## share the pattern but have different trim and lengths.
static func peak(p: Parts, dye: Color, edge: Color, length := 1.0) -> void:
	var scale := Vector3(1.0, 1.0, length)
	var rim := Vector3.DOWN * 0.064
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in 25:
		var x := sin(PI * (i / 24.0 - 0.5))
		var base := _peak_point(x, 0.0) * scale
		var tip := _peak_point(x, 1.0) * scale
		for point: Vector3 in [base, tip, tip + rim, base + rim]:
			mesh.add_vertex(point)
		if i == 0:
			continue
		var k := (i - 1) * 4
		for j: int in 3:
			for offset: int in [0, 1, 4, 1, 5, 4]:
				mesh.add_index(k + j + offset)
		var last := sin(PI * ((i - 1) / 24.0 - 0.5))
		p.thread(edge, _peak_point(last, 1.0) * scale + rim * 0.65, tip + rim * 0.65, 0.036)
		if absf(x) < 0.95:
			var a := _peak_point(last, 0.8) * scale
			p.thread(dye.lerp(MILK, 0.56), a, a.lerp(_peak_point(x, 0.8) * scale, 0.56), 0.011, 4)
	mesh.generate_normals()
	p.add(mesh.commit(), dye, Vector3.ZERO)


static func _beanie(p: Parts, dye: Color, marked: bool) -> void:
	var shade := dye.darkened(0.216)
	_sweep(p, dye, [Vector2(0.811, -0.15), Vector2(0.814, 0.063), Vector2(0.765, 0.297),
		Vector2(0.632, 0.495), Vector2(0.477, 0.59), Vector2(0.27, 0.685), Vector2(0.001, 0.714)], 30)
	_sweep(p, shade, [Vector2(0.604, -0.192), Vector2(0.813, -0.208), Vector2(0.868, -0.163),
		Vector2(0.888, 0.067), Vector2(0.842, 0.14), Vector2(0.75, 0.15)], 36)
	_sweep(p, MILK, [Vector2(0.798, 0.204), Vector2(0.779, 0.305), Vector2(0.765, 0.319)], 30)
	p.ring(shade, Vector3(0, 0.37, 0), 0.711, 0.029, Vector3.ZERO, 36)
	# A thick wool puff with a scalloped outer edge and a tiny folded tag.
	var pom := Vector3(-0.128, 0.795, 0.038)
	p.oval(MILK, pom, Vector3.ONE * 0.255, Vector3.ZERO, 16)
	for i: int in 15:
		var y := 2.0 * (i + 0.5) / 15.0 - 1.0
		var r := sqrt(1.0 - y * y)
		var pos := Vector3(r * sin(2.4 * i), y, r * cos(2.4 * i)) * 0.188
		p.oval(MILK.lerp(dye, 0.16 * (i % 3)), pom + pos, Vector3.ONE * 0.104, Vector3.ZERO, 8)
	var tag := Vector3(-0.278, -0.044, -0.853)
	p.add(ProcMesh.rounded_box(Vector3(0.292, 0.258, 0.053), 0.04, 2), MILK, tag, Vector3(0, 18, 0))
	if marked:
		return
	# A stitched heart.
	for s: float in [-1.0, 1.0]:
		p.oval(Color("d73f53"), tag + Vector3(0.036 * s - 0.012, 0, -0.048 + 0.012 * s),
			Vector3(0.052, 0.09, 0.019), Vector3(0, 18, -33 * s), 10)

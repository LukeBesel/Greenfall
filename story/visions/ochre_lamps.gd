extends RefCounted
## Bench Cut, long ago (data/planets/ochre/visions.json "First shift"): the first pit before sunrise.
## The miners walk down the road that winds along the benches, a lamp each, past the board where
## every one of them has left a tag; the wind pump turns on the top bench; the first sun comes up.
## All light is worked out in one shader (art/shaders/visions/ochre_lamps_dawn.gdshader).

const DAWN := "res://art/shaders/visions/ochre_lamps_dawn.gdshader"
const TEXTURES: Array[String] = ["quarry_wall", "red_laterite_soil_stones"]
## [bed, volume dB, loops], as StorySfx.VISION_BEDS.
const BEDS: Array = [["v_wind", -7.0, true], ["ochre_lamps_shift", -5.0, false], ["ochre_lamps_song", -14.0, false]]


static func make() -> VisionScenes.Stage:
	return Set.new()


static func files() -> PackedStringArray:
	var out := PackedStringArray([DAWN, VisionKit.SKY, VisionKit.SHAFT])
	for t: String in TEXTURES:
		out.append(AssetLib.TEX_DIR % [t, t, "diff"])
	return out


# --- Sounds ----------------------------------------------------------------------------------------

static func bed(id: String, rng: RandomNumberGenerator) -> AudioStreamWAV:
	match id:
		"ochre_lamps_shift": return StorySfx.wav(_shift(rng))
		"ochre_lamps_song": return StorySfx.wav(_song(rng))
	return null


## Boots on gravel, near and then further down; the tag that was just hung up, ringing itself
## still; the pump's rod across the pit, once for every few blades.
static func _shift(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var b := StorySfx._buf(20.0)
	var rate: float = StorySfx.RATE
	for who: int in 5:
		var t: float = 0.1 + who * 0.13
		while t < 19.6:
			var amp: float = 0.12 * rng.randf_range(0.6, 1.0) * lerpf(1.0, 0.45, t / 20.0) / (1.0 + who * 0.6)
			var lp: float = 0.0
			var lp2: float = 0.0
			var k: float = rng.randf_range(0.16, 0.3)
			for i: int in int(0.13 * rate):
				var s: float = i / rate
				lp += (rng.randf_range(-1.0, 1.0) - lp) * k
				lp2 += (lp - lp2) * 0.05
				b[int(t * rate) + i] += (lp - lp2) * amp * (exp(-s * 55.0) + 0.5 * exp(-absf(s - 0.06) * 60.0)) * minf(s * 250.0, 1.0)
			t += 0.507 * rng.randf_range(0.94, 1.06)
	for k: int in 7:
		var amp: float = 0.05 * exp(-k * 0.45)
		for i: int in int(0.3 * rate):
			var s: float = i / rate
			b[int((0.35 + k * 0.62) * rate) + i] += (sin(TAU * 2730.0 * s) + 0.5 * sin(TAU * 4410.0 * s)) * exp(-s * 26.0) * minf(s * 700.0, 1.0) * amp
	for k: int in 6:
		var at: float = 1.6 + k * 3.27
		for i: int in int(0.9 * rate):
			var j: int = int(at * rate) + i
			if j >= b.size():
				break
			var s: float = i / rate
			b[j] += (sin(TAU * 172.0 * s) * exp(-s * 9.0) + 0.3 * sin(TAU * (610.0 + 35.0 * sin(s * 7.0)) * s) * pow(sin(PI * minf(s / 0.9, 1.0)), 2.0) * 0.25) * minf(s * 90.0, 1.0) * 0.07
	return b


## They sang on the way down: low voices far below, no words, one slow line and its answer,
## a little fuller when the sun comes.
static func _song(rng: RandomNumberGenerator) -> PackedFloat32Array:
	var half: float = StorySfx.RATE * 0.5  # low voices: every second sample is enough
	var a := PackedFloat32Array()
	a.resize(int(20.0 * half))
	# [first second, seconds, semitones from D3, how many voices]
	for note: Array in [
		[1.6, 1.5, 0, 2], [3.0, 0.9, 3, 2], [3.8, 2.3, 5, 3], [6.0, 1.0, 3, 2], [6.9, 2.6, -2, 3],
		[9.7, 1.4, 0, 3], [11.0, 0.9, 5, 3], [11.8, 2.2, 7, 4], [13.9, 1.1, 5, 3], [14.9, 4.6, 0, 4], [14.95, 4.6, 7, 3], [15.0, 4.5, -5, 3],
	]:
		var n: int = int(float(note[1]) * half * 1.12)
		var first: int = int(float(note[0]) * half)
		for v: int in int(note[3]):
			var f: float = 146.83 * pow(2.0, (float(note[2]) + rng.randf_range(-0.1, 0.1)) / 12.0) * (0.5 if v == 2 else 1.0)
			var late: int = int(rng.randf_range(0.0, 0.09) * half)
			var wob: float = rng.randf_range(4.2, 5.4)
			var ph: float = 0.0
			for i: int in n:
				var j: int = first + late + i
				if j >= a.size():
					break
				var u: float = float(i) / n
				ph += TAU * f * (1.0 + 0.004 * sin(TAU * wob * i / half)) / half
				a[j] += (sin(ph) + 0.55 * sin(ph * 2.0) + 0.3 * sin(ph * 3.0) + 0.1 * sin(ph * 4.0)) * minf(minf(u * 6.0, (1.0 - u) * 3.5), 1.0) * 0.05
	for e: int in [2031, 3517, 5821]:  # the pit's walls give it back
		for i: int in range(e, a.size()):
			a[i] += a[i - e] * 0.33
	var b := StorySfx._buf(20.0)
	for i: int in b.size():
		var x: float = i * 0.5
		var k: int = mini(int(x), a.size() - 2)
		b[i] = lerpf(a[k], a[k + 1], x - k) * (1.0 - smoothstep(19.0, 20.0, i / float(StorySfx.RATE)))
	return b


# --- The set ---------------------------------------------------------------------------------------

class Set extends VisionScenes.Stage:
	const C := Vector2(-12.0, -78.0)  # the pit's middle (x, z)
	const R0 := 60.0                  # the road's circle at the top
	const PITCH := 8.5                # how much narrower each bench is than the one above
	const DROP := 7.5                 # and how much lower
	const TURNS := 5
	const A0 := 0.3                   # where the road enters the pit, radians from south
	const YARD := 5.0                 # the ground round the pit, a step above the rim
	const YARD_R := 75.9
	const GAP := 3.0
	const SPEED := 1.25
	const COUNT := 318
	const FIRST := 872.0              # how far down the first of them is when the picture comes
	const BOARD := Vector3(-2.45, YARD, -2.3)
	const LANTERN := BOARD + Vector3(0.62, 2.02, 0.42)
	const SUN_AZ := -0.23

	var _mats: Array[ShaderMaterial] = []
	var _sky_mat: ShaderMaterial
	var _road: Array[Transform3D] = []  # the way down, every half metre from ROAD0
	var _road0: float = 0.0
	var _lane := PackedVector2Array()   # the way from the yard to the pit, every metre back from its start
	var _grid := PackedVector3Array()
	var _wheel: Node3D
	var _near: Array[MultiMeshInstance3D] = []
	var _far: MultiMeshInstance3D
	var _glow: MultiMeshInstance3D
	var _bodies: MultiMeshInstance3D
	var _tags: MultiMeshInstance3D
	var _hooks: Array[Vector3] = []
	var _stars: StandardMaterial3D

	func _init() -> void:
		super()
		_rng.seed = 303
		sun.visible = false  # the shader knows where it is
		sun.shadow_enabled = false
		env.fog_enabled = false
		env.background_color = Color(0.03, 0.03, 0.07)
		env.tonemap_exposure = 1.5
		env.adjustment_contrast = 1.02
		env.adjustment_saturation = 1.0
		env.glow_intensity = 0.8

	func steps() -> Array[Callable]:
		var out: Array[Callable] = [_sky, _stone, _way]
		for k: int in TURNS:
			out.append(_bench.bind(k))
		out.append(_upper_wall)
		for k: int in FINE_PARTS:
			out.append(_yard_part.bind(k))
		out.append_array([_yard_mesh.bind(0), _yard_mesh.bind(1), _yard_mesh.bind(2), _round, _land, _rocks, _pump, _pump_wheel, _board, _tag_step])
		for k: int in 4:
			out.append(_miners.bind(k))
		out.append_array([_miners_far, _lamps, _mist, _night])
		return out

	func _mat(mode: int) -> ShaderMaterial:
		var m := VisionKit.mat(DAWN, {"mode": mode, "tex_wall": AssetLib.tex("quarry_wall", "diff"), "tex_ground": AssetLib.tex("red_laterite_soil_stones", "diff"),
			"centre": C, "rim_r": R0 + 2.8, "lift": LIFT.y, "gap": GAP, "lantern": LIFT + LANTERN})
		_mats.append(m)
		return m

	# The road: a from 0 at the rim, one turn of the pit for every 2 PI.

	func _r_at(a: float) -> float:
		return R0 - PITCH * a / TAU

	## The pit is no perfect circle.
	func _wob(ph: float) -> float:
		return 1.6 * sin(ph * 2.0 + 0.8) + 0.9 * sin(ph * 3.0 + 2.0) + 0.35 * sin(ph * 7.0)

	func _at(ph: float, rad: float, y: float) -> Vector3:
		var q: float = rad + _wob(ph)
		return Vector3(C.x + q * sin(ph), y, C.y + q * cos(ph))

	func _metres(a: float) -> float:
		return R0 * a - PITCH * a * a / (2.0 * TAU)

	func _turn_at(s: float) -> float:
		return (R0 - sqrt(maxf(R0 * R0 - 2.0 * PITCH * s / TAU, 0.0))) * TAU / PITCH

	func _way() -> void:
		var p3: Vector3 = _at(A0, R0, 0.0)
		var on: Vector3 = _at(A0 + 0.02, R0, 0.0)
		var dir := Vector2(on.x - p3.x, on.z - p3.z).normalized()
		var d := Vector2(p3.x, p3.z)
		var c := d - dir * 9.0
		var a := Vector2(3.5, 6.0)
		var b := Vector2(3.1, -8.0)
		var last: Vector2 = d
		_lane.append(d)
		for i: int in range(1, 401):
			var p: Vector2 = d.bezier_interpolate(c, b, a, i / 400.0)
			if p.distance_to(last) >= 1.0:
				_lane.append(p)
				last = p
		_road0 = -float(_lane.size() - 2)
		var s: float = _road0
		while s < FIRST + 30.0:
			var p: Vector3 = _spot(s)
			var q: Vector3 = _spot(s + 0.4)
			_road.append(Transform3D(Basis(Vector3.UP, atan2(q.x - p.x, q.z - p.z)), p))
			s += 0.5

	func _spot(s: float) -> Vector3:
		if s >= 0.0:
			var a: float = _turn_at(s)
			return _at(A0 + a, _r_at(a), -DROP * a / TAU)
		var x: float = -s
		var i: int = mini(int(x), _lane.size() - 2)
		var p: Vector2 = _lane[i].lerp(_lane[i + 1], minf(x - i, 1.0))
		return Vector3(p.x, _lane_y(x), p.y)

	func _lane_y(back: float) -> float:
		return YARD * smoothstep(2.0, _lane.size() - 5.0, back)

	func _walker(s: float) -> Transform3D:
		var x: float = clampf((s - _road0) * 2.0, 0.0, _road.size() - 1.01)
		var i: int = int(x)
		var t: Transform3D = _road[i]
		t.origin = t.origin.lerp(_road[i + 1].origin, x - i)
		return t

	## Metres along the road of number i behind the first (0, -1, -2 ...); the shader lays its light by the same sum.
	func _place(i: int) -> float:
		return (i + 0.5 + 0.28 * sin(i * 2.4)) * GAP

	# The pit.

	## A sheet of ground from rows of points, cols to a row, its front the side that looks up.
	func _sheet(s: VisionKit.Soup, pts: PackedVector3Array, cols: int, col: PackedColorArray, uv: PackedVector2Array) -> void:
		var first: int = s.v.size()
		@warning_ignore("integer_division")
		var rows: int = pts.size() / cols
		s.v.append_array(pts)
		s.uv.append_array(uv)
		s.uv2.append_array(uv)
		s.c.append_array(col)
		for j: int in rows:
			for i: int in cols:
				var e: Vector3 = pts[j * cols + mini(i + 1, cols - 1)] - pts[j * cols + maxi(i - 1, 0)]
				var f: Vector3 = pts[mini(j + 1, rows - 1) * cols + i] - pts[maxi(j - 1, 0) * cols + i]
				var nn: Vector3 = e.cross(f)
				s.n.append(nn.normalized() if nn.y >= 0.0 else -nn.normalized())
		@warning_ignore("integer_division")
		var m: int = rows / 2 * cols
		var flip: bool = (pts[m] - pts[m - cols]).cross(pts[m - cols + 1] - pts[m - cols]).dot(s.n[first + m]) < 0.0
		for j: int in rows - 1:
			for i: int in cols - 1:
				var p: int = first + j * cols + i
				var q: int = p + cols
				s.idx.append_array([p, q, p + 1, p + 1, q, q + 1] if flip else [p, p + 1, q, p + 1, q + 1, q])

	const SEGS := 132

	## Loose rock lies against the foot of every wall.
	func _skirt(a: float) -> float:
		return 0.5 * smoothstep(0.8, 3.0, a)

	func _bench(k: int) -> void:
		var tread := PackedVector3Array()
		var tc := PackedColorArray()
		var tu := PackedVector2Array()
		var wall := PackedVector3Array()
		var wc := PackedColorArray()
		var wu := PackedVector2Array()
		for i: int in SEGS + 1:
			var a: float = TAU * (k + float(i) / SEGS) if k + i > 0 else -0.014  # a little under the yard's edge
			var ph: float = A0 + a
			var rad: float = _r_at(a)
			var y: float = -DROP * a / TAU
			var s: float = _metres(a)
			var j1: float = 0.35 * sin(a * 23.0) + 0.3 * sin(a * 57.0 + 1.0)
			var berm: float = 0.3 + 0.16 * sin(a * 41.0) + 0.14 * sin(a * 97.0 + 2.0)
			for q: Array in [[2.95, _skirt(a), lerpf(0.95, 0.45, _skirt(a) * 2.0)], [2.2, 0.06 * minf(k + i, 1.0), lerpf(1.0, 0.7, _skirt(a) * 2.0)], [0.0, 0.0, 1.0], [-1.9, 0.02, 1.0], [-2.3, berm, 1.0], [-2.75 + j1 * 0.4, 0.05, 1.0]]:
				tread.append(_at(ph, rad + float(q[0]), y + float(q[1])))
				tc.append(Color(0.0, float(q[2]), 0.0))
				tu.append(Vector2(s, float(q[0])))
			var s2: float = _metres(a + TAU)
			var j2: float = 0.5 * sin(a * 17.0 + 0.5) + 0.35 * sin(a * 47.0)
			for q: Array in [[-2.75 + j1 * 0.4, 0.05, 1.0], [-3.2 + j1 * 0.5, -DROP * 0.3, 0.9], [-4.3 + j2 * 0.6, -DROP * 0.52, 0.8], [-4.75 + j2 * 0.5, -DROP * 0.78, 0.6], [2.95 - PITCH, -DROP + 0.5, 0.4]]:
				wall.append(_at(ph, rad + float(q[0]), y + float(q[1])))
				wc.append(Color(1.0, float(q[2]), 0.0))
				wu.append(Vector2(s2, 3.0 + DROP + float(q[1])))
		var g := VisionKit.Soup.new()
		_sheet(g, tread, 6, tc, tu)
		_sheet(g, wall, 5, wc, wu)
		if k == TURNS - 1:
			var floor_ := PackedVector3Array()
			var fc := PackedColorArray()
			var fu := PackedVector2Array()
			for i: int in 41:
				for rr: float in [R0 - PITCH * (TURNS - 0.5), 0.1]:
					floor_.append(_at(TAU * i / 40.0, rr, -DROP * TURNS))
					fc.append(Color(0, 0.8, 0))
					fu.append(Vector2(0, 99))
			_sheet(g, floor_, 2, fc, fu)
		add_child(VisionKit.node(g.mesh(), _rock_mat))

	var _rock_mat: ShaderMaterial

	func _stone() -> void:
		_rock_mat = _mat(0)

	## Where the ground stops and the pit begins, by the angle round it.
	func _edge(ph: float) -> float:
		var a: float = fposmod(ph - A0, TAU)
		return _r_at(a) + 2.95 + 2.7 * a / TAU

	func _upper_wall() -> void:
		var wall := PackedVector3Array()
		var wc := PackedColorArray()
		var wu := PackedVector2Array()
		for i: int in SEGS + 1:
			var a: float = TAU * minf(float(i) / SEGS, 0.9999)
			var y: float = -DROP * a / TAU
			var e: float = _edge(A0 + a)
			for q: float in [0.0, 0.3, 0.65, 1.0]:
				wall.append(_at(A0 + a, lerpf(e, _r_at(a) + 2.95, q) + 0.4 * sin(a * 31.0 + q * 4.0) * q * (1.0 - q) * 4.0, lerpf(0.02, y + _skirt(a), q)))
				wc.append(Color(minf(a * 0.8, 1.0), 1.0 - 0.5 * q, 0.0))
				wu.append(Vector2(_metres(a), 3.0 + (1.0 - q) * -y))
		var g := VisionKit.Soup.new()
		_sheet(g, wall, 4, wc, wu)
		add_child(VisionKit.node(g.mesh(), _rock_mat))

	# The ground above it: fine where we stand, coarse the rest of the way round.

	const FINE_PARTS := 15
	const FINE_COLS := 10       # to a part
	const FINE_ROWS := 48
	const FINE_FROM := A0 - 0.62
	const FINE_TO := A0 + 0.58
	const FINE_R := 88.0

	## [height, metres along the road, metres away from it]
	func _ground_at(p: Vector3, rad: float) -> Vector3:
		var bump: float = 0.12 * sin(p.x * 1.3 + sin(p.z * 0.9)) + 0.1 * sin(p.z * 1.7 + p.x * 0.6)
		var step_: float = rad + 0.5 * sin(p.x * 0.55 + 1.0) + 0.25 * sin(p.x * 1.9)
		var y: float = YARD * smoothstep(YARD_R - 2.3, YARD_R, step_) + bump * smoothstep(0.0, 3.0, rad - 64.0)
		var along: float = 0.0
		var off: float = 99.0
		if p.z > -26.0 and p.x > -14.0 and p.x < 14.0:
			var best: float = 1e9
			var at := Vector2(p.x, p.z)
			for i: int in _lane.size():
				var d2: float = at.distance_squared_to(_lane[i])
				if d2 < best:
					best = d2
					along = i
			off = sqrt(best)
			y = lerpf(_lane_y(along), y, smoothstep(2.3, 4.6, off))
			var i: int = clampi(int(along), 1, _lane.size() - 2)
			along += (at - _lane[i]).dot((_lane[i + 1] - _lane[i - 1]).normalized()) * (1.0 if i == int(along) else 0.0)
		return Vector3(y, -along, off)

	func _yard_part(k: int) -> void:
		for i: int in FINE_COLS + (1 if k == FINE_PARTS - 1 else 0):
			var ph: float = lerpf(FINE_FROM, FINE_TO, float(k * FINE_COLS + i) / (FINE_PARTS * FINE_COLS))
			var e: float = _edge(ph)
			for j: int in FINE_ROWS:
				var rad: float = lerpf(e, FINE_R, float(j) / (FINE_ROWS - 1))
				var p: Vector3 = _at(ph, rad, 0.0)
				var g: Vector3 = _ground_at(p, rad)
				p.y = g.x * smoothstep(0.0, 0.8, rad - e)
				_grid.append(p)
				_lane_uv.append(Vector2(g.y, g.z))

	var _lane_uv := PackedVector2Array()

	func _yard_mesh(k: int) -> void:
		var from: int = k * 50
		var to: int = from + 51
		var pts: PackedVector3Array = _grid.slice(from * FINE_ROWS, to * FINE_ROWS)
		var uv: PackedVector2Array = _lane_uv.slice(from * FINE_ROWS, to * FINE_ROWS)
		var c := PackedColorArray()
		for i: int in pts.size():
			var up: float = absf(pts[mini(i + 1, pts.size() - 1)].y - pts[maxi(i - 1, 0)].y)
			c.append(Color(smoothstep(0.7, 1.5, up) if i % FINE_ROWS > 1 and i % FINE_ROWS < FINE_ROWS - 1 else 0.0, 1.0, 0.0))
		var g := VisionKit.Soup.new()
		_sheet(g, pts, FINE_ROWS, c, uv)
		add_child(VisionKit.node(g.mesh(), _rock_mat))

	func _round() -> void:
		var pts := PackedVector3Array()
		var c := PackedColorArray()
		var uv := PackedVector2Array()
		for i: int in 97:
			var ph: float = lerpf(FINE_TO, FINE_FROM + TAU, i / 96.0)
			var e: float = _edge(ph)
			for q: Array in [[e, 0.02, 0.0], [e + 0.8, 0.1, 0.0], [70.0, 0.0, 0.0], [72.6, 0.1, 0.0], [72.9, 0.4, 1.0], [74.2, 3.2, 1.0], [75.3, YARD - 0.1, 1.0], [YARD_R, YARD, 0.0], [FINE_R, YARD, 0.0]]:
				var rad: float = float(q[0]) + (0.6 * sin(ph * 19.0) + 0.4 * sin(ph * 43.0) if float(q[0]) > 71.0 and float(q[0]) < 80.0 else 0.0)
				pts.append(_at(ph, rad, float(q[1])))
				c.append(Color(float(q[2]), 1.0, 0.0))
				uv.append(Vector2(ph * 70.0, 99.0))
		var g := VisionKit.Soup.new()
		_sheet(g, pts, 9, c, uv)
		add_child(VisionKit.node(g.mesh(), _rock_mat))

	## The plain, and the flat hills at the end of it with a gap for the sun.
	func _land() -> void:
		var pts := PackedVector3Array()
		var c := PackedColorArray()
		var uv := PackedVector2Array()
		for i: int in 65:
			var ph: float = TAU * i / 64.0
			for q: Array in [[FINE_R - 0.4, -0.03], [110.0, 0.0], [170.0, 0.6], [300.0, 0.0], [600.0, -2.0], [1100.0, -6.0]]:
				pts.append(_at(ph, float(q[0]), YARD + float(q[1]) + (0.8 * sin(ph * 9.0 + float(q[0])) if float(q[0]) > 100.0 else 0.0)))
				c.append(Color(0, 1, 0))
				uv.append(Vector2(0, 99))
		var g := VisionKit.Soup.new()
		_sheet(g, pts, 6, c, uv)
		var hills := PackedVector3Array()
		var hc := PackedColorArray()
		var hu := PackedVector2Array()
		for i: int in 181:
			var az: float = lerpf(-1.15, 1.15, i / 180.0)
			var n: float = 0.5 + 0.5 * sin(az * 9.0 + 0.9) * cos(az * 4.3 + 0.4)
			var h: float = 5.0 + 24.0 * smoothstep(0.42, 0.5, n) + 15.0 * smoothstep(0.68, 0.74, n) + 0.7 * sin(az * 41.0)
			h = lerpf(h, 5.0, exp(-pow((az - SUN_AZ) / 0.085, 2.0)))
			for q: Vector2 in [Vector2(0, 0), Vector2(26, 0.55), Vector2(34, 1.0), Vector2(90, 1.0)]:
				var d: float = 820.0 + q.x + 30.0 * sin(az * 13.0)
				hills.append(Vector3(sin(az) * d, YARD - 5.0 + h * q.y, -cos(az) * d))
				hc.append(Color(1.0 if q.y < 0.9 else 0.3, 1, 0))
				hu.append(Vector2(az * 300.0, 99))
		_sheet(g, hills, 4, hc, hu)
		add_child(VisionKit.node(g.mesh(), _rock_mat))

	## A stone broken along flat faces.
	func _boulder(k: int) -> ArrayMesh:
		var sp := SphereMesh.new()
		sp.radial_segments = 9
		sp.rings = 5
		var arr: Array = sp.surface_get_arrays(0)
		var from: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var cuts: Array[Vector3] = []
		for i: int in 9:
			cuts.append(Vector3(r(-1, 1), r(-0.6, 1), r(-1, 1)).normalized() * r(0.55, 0.85))
		var s := VisionKit.Soup.new()
		for i: int in range(0, idx.size(), 3):
			var q: Array[Vector3] = []
			for e: int in 3:
				var p: Vector3 = from[idx[i + e]].normalized()
				for c: Vector3 in cuts:
					var over: float = p.dot(c.normalized()) - c.length()
					p -= c.normalized() * maxf(over, 0.0)
				q.append(p * Vector3(1.0, 0.7 + 0.15 * k, 0.9))
			var nn: Vector3 = (q[2] - q[0]).cross(q[1] - q[0])
			if nn.length_squared() > 1e-8:
				for p: Vector3 in q:
					s.idx.append(s.vert(p, nn.normalized(), Color.WHITE))
		return s.mesh()

	func _rocks() -> void:
		var m := _mat(3)
		for k: int in 2:
			var xfs: Array[Transform3D] = []
			for i: int in 60:
				var p: Vector3
				var s: float = r(0.25, 0.7)
				if i < 26:  # below the edge of the yard and beside the road
					var ph: float = r(A0 - 0.5, A0 + 0.4)
					var rad: float = r(70.0, 74.0) if i % 3 != 0 else YARD_R + r(0.1, 0.9)
					p = _at(ph, rad, 0.0)
					var g: Vector3 = _ground_at(p, rad)
					if g.z < 2.6 or Vector2(p.x - BOARD.x, p.z - BOARD.z).length() < 1.2:
						continue
					p.y = g.x - 0.1
					s *= 0.6 if i % 3 == 0 else 1.0
				else:  # fallen from the walls
					var a: float = r(0.8, TAU * 3.2)
					p = _at(A0 + a, _r_at(a) + r(1.7, 2.5), -DROP * a / TAU)
				xfs.append(Transform3D(Basis(Vector3.UP, r(0, TAU)).scaled(Vector3(1.2, 0.9, 1.0) * s), p))
			add_child(VisionKit.many(_boulder(k), m, xfs))

	# What people put there.

	func _rod(s: VisionKit.Soup, a: Vector3, b: Vector3, rad: float, col: Color, sides: int = 5, rad_b: float = -1.0) -> void:
		var d: Vector3 = (b - a).normalized()
		var x: Vector3 = d.cross(Vector3.RIGHT if absf(d.x) < 0.8 else Vector3.UP).normalized()
		var z: Vector3 = d.cross(x)
		var first: int = s.v.size()
		for i: int in sides:
			var t: float = TAU * i / sides
			var o: Vector3 = x * cos(t) + z * sin(t)
			s.vert(a + o * rad, o, col)
			s.vert(b + o * (rad if rad_b < 0.0 else rad_b), o, col)
		for i: int in sides:
			var p: int = first + i * 2
			var q: int = first + ((i + 1) % sides) * 2
			s._quad(p, q, q + 1, p + 1)

	func _box(s: VisionKit.Soup, xf: Transform3D, size: Vector3, col: Color) -> void:
		for ax: int in 3:
			for sd: float in [-1.0, 1.0]:
				var o := Vector3.ZERO
				o[ax] = sd
				var u := Vector3.ZERO
				u[(ax + 1) % 3] = 1.0
				var w := Vector3.ZERO
				w[(ax + 2) % 3] = 1.0
				var n: Vector3 = (xf.basis * o).normalized()
				var q: Array[int] = []
				for e: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					q.append(s.vert(xf * ((o + u * e.x + w * e.y) * size * 0.5), n, col))
				s._quad(q[0], q[1], q[2], q[3])

	const WHITE := Color(0.72, 0.68, 0.6, 0.0)
	const RED := Color(0.6, 0.2, 0.14, 0.0)
	const SLATE := Color(0.3, 0.31, 0.35, 0.0)
	const PUMP_H := 20.0
	var _things: ShaderMaterial
	var _pump_xf: Transform3D

	## The wind pump that still stands at Bench Cut (OchreLandmarks.wind_pump), when it was new.
	func _pump() -> void:
		_things = _mat(2)
		var foot: Vector3 = _at(2.32, 79.0, YARD)
		_pump_xf = Transform3D(Basis(Vector3.UP, atan2(-foot.x, -foot.z) - 0.42), foot)
		var s := VisionKit.Soup.new()
		var corner := func(i: int, y: float) -> Vector3:
			var w: float = lerpf(2.8, 0.5, y / PUMP_H)
			return Vector3(w if i % 4 == 1 or i % 4 == 2 else -w, y, w if i % 4 > 1 else -w)
		for i: int in 4:
			_rod(s, corner.call(i, 0.0), corner.call(i, PUMP_H), 0.17, WHITE, 5, 0.13)
			_box(s, Transform3D(Basis(), corner.call(i, 0.2)), Vector3(1.2, 0.8, 1.2), SLATE)
			for k: int in 6:
				var y0: float = PUMP_H * k / 6.0
				var y1: float = PUMP_H * (k + 1) / 6.0
				_rod(s, corner.call(i, y1), corner.call(i + 1, y1), 0.09, SLATE, 4)
				_rod(s, corner.call(i + (i + k) % 2, y0), corner.call(i + 1 - (i + k) % 2, y1), 0.07, SLATE, 4)
		_box(s, Transform3D(Basis(), Vector3(0, PUMP_H - 2.8, 0)), Vector3(3.2, 0.16, 3.2), SLATE)
		for i: int in 4:
			var a := Vector3(1.55 if i == 1 or i == 2 else -1.55, PUMP_H - 1.7, 1.55 if i > 1 else -1.55)
			var b := Vector3(a.x if i % 2 == 1 else -a.x, a.y, a.z if i % 2 == 0 else -a.z)
			_rod(s, a, b, 0.05, WHITE, 4)
			_rod(s, a, a - Vector3(0, 1.1, 0), 0.05, WHITE, 4)
		_box(s, Transform3D(Basis(), Vector3(0, PUMP_H + 0.4, 0.2)), Vector3(1.1, 1.0, 2.4), RED)
		_rod(s, Vector3(0, PUMP_H + 0.5, -0.7), Vector3(0, PUMP_H + 0.8, -6.2), 0.1, SLATE)
		_box(s, Transform3D(Basis(), Vector3(0, PUMP_H + 0.9, -7.0)), Vector3(0.1, 2.8, 3.2), WHITE)
		_box(s, Transform3D(Basis(), Vector3(0, PUMP_H + 0.9, -7.0)), Vector3(0.14, 0.6, 3.24), RED)
		_rod(s, Vector3(0, 0.0, 0), Vector3(0, PUMP_H, 0), 0.08, SLATE, 4)
		_rod(s, Vector3(0, 0.0, 0), Vector3(0, 1.8, 0), 0.6, RED, 10)
		# A hut and a water tank beside it.
		_box(s, Transform3D(Basis(Vector3.UP, 0.3), Vector3(-9.0, 1.5, 2.0)), Vector3(6.0, 3.0, 4.0), WHITE.darkened(0.3))
		_box(s, Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 0.12), Vector3(-9.0, 3.2, 2.0)), Vector3(6.8, 0.2, 5.0), RED.darkened(0.2))
		_rod(s, Vector3(6.5, 0, 1), Vector3(6.5, 2.8, 1), 2.6, WHITE.darkened(0.2), 14)
		_rod(s, Vector3(6.5, 2.8, 1), Vector3(6.5, 3.8, 1), 2.8, RED.darkened(0.2), 14, 0.1)
		var n := VisionKit.node(s.mesh(), _things)
		n.transform = _pump_xf
		add_child(n)

	func _pump_wheel() -> void:
		var s := VisionKit.Soup.new()
		var big: float = 5.4
		for k: int in 18:
			_box(s, Transform3D(Basis(Vector3.BACK, TAU * k / 18.0), Vector3.ZERO) * Transform3D(Basis(Vector3.UP, 0.5), Vector3(0, (1.3 + big) * 0.5, 0)), Vector3(1.05, big - 1.3, 0.06), WHITE if k % 6 != 0 else RED)
		for ring: float in [1.5, big - 0.4]:
			for k: int in 24:
				_rod(s, Vector3(cos(TAU * k / 24.0), sin(TAU * k / 24.0), 0) * ring, Vector3(cos(TAU * (k + 1) / 24.0), sin(TAU * (k + 1) / 24.0), 0) * ring, 0.07, SLATE, 4)
		_rod(s, Vector3(0, 0, -0.5), Vector3(0, 0, 0.3), 0.5, RED, 10, 0.25)
		_wheel = VisionKit.node(s.mesh(), _things)
		add_child(_wheel)

	const FRAME := Color(0.46, 0.39, 0.34, 0.0)
	const PLANK := Color(0.58, 0.49, 0.41, 0.0)
	const BRASS := Color(0.78, 0.58, 0.28, 1.0)

	func _board_xf() -> Transform3D:
		return Transform3D(Basis(Vector3.UP, 0.42), BOARD)

	## The shift board: a tag on every hook means someone is down there.
	func _board() -> void:
		var s := VisionKit.Soup.new()
		for sd: float in [-1.0, 1.0]:
			_box(s, Transform3D(Basis(), Vector3(sd * 0.86, 1.0, 0)), Vector3(0.1, 2.3, 0.1), FRAME)
		for k: int in 6:
			var tone: float = 0.12 * fposmod(k * 0.618, 1.0)
			_box(s, Transform3D(Basis(Vector3.BACK, 0.004 * sin(k * 2.0)), Vector3(0, 0.89 + k * 0.186, 0.0)), Vector3(1.64, 0.176, 0.035), PLANK.darkened(tone))
		_box(s, Transform3D(Basis(Vector3.RIGHT, 0.32), Vector3(0, 2.13, 0.08)), Vector3(2.1, 0.035, 0.5), FRAME.lightened(0.06))
		for j: int in 4:
			_box(s, Transform3D(Basis(), Vector3(0, 1.8 - j * 0.255, 0.028)), Vector3(1.6, 0.03, 0.025), FRAME.darkened(0.2))
			for i: int in 10:
				var h := Vector3(-0.7 + i * 0.1555, 1.8 - j * 0.255, 0.05)
				_rod(s, h - Vector3(0, 0, 0.02), h + Vector3(0, 0, 0.035), 0.006, SLATE, 4)
				if (i * 7 + j * 3) % 13 != 5:
					_hooks.append(h + Vector3(0, 0, 0.02))
		# What stands about under it: a water barrel, two crates, a pick and a shovel.
		_rod(s, Vector3(1.32, 0, -0.12), Vector3(1.32, 0.4, -0.12), 0.23, PLANK, 12, 0.27)
		_rod(s, Vector3(1.32, 0.4, -0.12), Vector3(1.32, 0.8, -0.12), 0.27, PLANK, 12, 0.23)
		_rod(s, Vector3(1.32, 0.8, -0.12), Vector3(1.32, 0.81, -0.12), 0.23, FRAME, 12, 0.002)
		for y: float in [0.12, 0.62]:
			_rod(s, Vector3(1.32, y, -0.12), Vector3(1.32, y + 0.05, -0.12), 0.272 - 0.02 * float(y < 0.3), SLATE, 12)
		for c: Array in [[Vector3(0.12, 0.17, 0.3), 0.2, 0.62], [Vector3(-0.38, 0.14, 0.42), -0.5, 0.5]]:
			var cx := Transform3D(Basis(Vector3.UP, float(c[1])), c[0])
			_box(s, cx, Vector3(float(c[2]), float(c[0].y) * 1.9, 0.36), PLANK.darkened(0.25))
			for e: float in [-1.0, 1.0]:
				_box(s, cx * Transform3D(Basis(), Vector3(e * float(c[2]) * 0.4, 0, 0)), Vector3(0.06, float(c[0].y) * 2.0, 0.39), FRAME)
		_rod(s, Vector3(0.98, 0.02, 0.34), Vector3(0.93, 1.25, 0.08), 0.017, PLANK, 6)
		_box(s, Transform3D(Basis(Vector3.BACK, 0.06), Vector3(0.93, 1.23, 0.09)), Vector3(0.5, 0.035, 0.03), SLATE)
		_rod(s, Vector3(0.74, 0.22, 0.3), Vector3(0.8, 1.3, 0.06), 0.015, PLANK, 6)
		_box(s, Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0.73, 0.14, 0.31)), Vector3(0.2, 0.27, 0.02), SLATE)
		# The arm the lantern hangs from.
		var l: Vector3 = _board_xf().affine_inverse() * LANTERN
		_rod(s, Vector3(0.86, 2.2, 0.0), Vector3(l.x, 2.3, l.z), 0.018, SLATE, 5)
		_rod(s, Vector3(l.x, 2.3, l.z), l + Vector3(0, 0.13, 0), 0.006, SLATE, 4)
		_rod(s, l + Vector3(0, 0.085, 0), l + Vector3(0, 0.135, 0), 0.07, SLATE, 10, 0.02)
		_rod(s, l - Vector3(0, 0.12, 0), l - Vector3(0, 0.08, 0), 0.065, SLATE, 10)
		for i: int in 4:
			var o := Vector3(cos(TAU * i / 4.0), 0, sin(TAU * i / 4.0)) * 0.058
			_rod(s, l + o - Vector3(0, 0.08, 0), l + o + Vector3(0, 0.09, 0), 0.005, SLATE, 4)
		var n := VisionKit.node(s.mesh(), _things)
		n.transform = _board_xf()
		add_child(n)

	func _tag_step() -> void:
		var s := VisionKit.Soup.new()  # a brass disc on a loop of wire, hung from the hook
		_rod(s, Vector3(0, -0.105, -0.004), Vector3(0, -0.105, 0.004), 0.052, BRASS, 16)
		for f: float in [-0.004, 0.004]:
			var mid: int = s.vert(Vector3(0, -0.105, f), Vector3(0, 0, signf(f)), BRASS)
			for i: int in 17:
				var a: float = TAU * i / 16.0
				s.vert(Vector3(cos(a) * 0.052, -0.105 + sin(a) * 0.052, f), Vector3(cos(a) * 0.35, sin(a) * 0.35, signf(f)).normalized(), BRASS)
			for i: int in 16:
				s._face(mid, mid + 1 + i, mid + 2 + i, Vector3(0, 0, f))
		_box(s, Transform3D(Basis(), Vector3(0, -0.108, 0.005)), Vector3(0.05, 0.02, 0.003), BRASS.darkened(0.45))
		for sd: float in [-1.0, 1.0]:
			_rod(s, Vector3(0, 0, 0), Vector3(sd * 0.014, -0.058, 0), 0.003, SLATE, 4)
		var xfs: Array[Transform3D] = []
		for h: Vector3 in _hooks:
			xfs.append(_board_xf() * Transform3D(Basis(), h))
		_tags = VisionKit.many(s.mesh(), _things, xfs)
		_tags.custom_aabb = AABB(BOARD - Vector3(2, 0, 2), Vector3(4, 3, 4))
		add_child(_tags)

	# The miners.

	const COATS: Array[Color] = [Color(0.4, 0.27, 0.17), Color(0.22, 0.27, 0.33), Color(0.45, 0.36, 0.24), Color(0.36, 0.19, 0.14)]
	const LOWS: Array[Color] = [Color(0.3, 0.29, 0.31), Color(0.38, 0.31, 0.25)]
	const HATS: Array[Color] = [Color(0.66, 0.5, 0.2), Color(0.6, 0.56, 0.48), Color(0.66, 0.5, 0.2), Color(0.5, 0.22, 0.14)]
	const NEAR := 44          # of them drawn whole: the last in the line, who pass close by
	var _folk_mat: ShaderMaterial

	func _folk_many(mesh: Mesh, n: int, gait: float = 0.34) -> MultiMeshInstance3D:
		if _folk_mat == null:
			_folk_mat = _mat(1)
		var xfs: Array[Transform3D] = []
		var cu := PackedColorArray()
		for i: int in n:
			xfs.append(Transform3D())
			cu.append(Color(r(0, TAU), gait * r(0.9, 1.1), _rng.randf(), 0.0))
		var mi := VisionKit.many(mesh, _folk_mat, xfs, cu)
		mi.custom_aabb = AABB(Vector3(-90, -45, -150), Vector3(170, 60, 170))
		add_child(mi)
		return mi

	## A settler with a miner's round hat: a dome and a brim on the head they already have.
	func _miner(k: int) -> ArrayMesh:
		var arr: Array = VisionKit.settler(1 if k == 3 else 0, COATS[k], LOWS[k % 2], HATS[k].darkened(0.2), 0.02).surface_get_arrays(0)
		var s := VisionKit.Soup.new()
		s.v = arr[Mesh.ARRAY_VERTEX]
		s.n = arr[Mesh.ARRAY_NORMAL]
		s.c = arr[Mesh.ARRAY_COLOR]
		s.uv = arr[Mesh.ARRAY_TEX_UV]
		s.uv2 = arr[Mesh.ARRAY_TEX_UV2]
		s.idx = arr[Mesh.ARRAY_INDEX]
		_rod(s, Vector3(0, 1.665, 0), Vector3(0, 1.69, 0), 0.148, HATS[k], 14, 0.122)
		_rod(s, Vector3(0, 1.69, 0), Vector3(0, 1.775, 0), 0.12, HATS[k], 12, 0.1)
		_rod(s, Vector3(0, 1.775, 0), Vector3(0, 1.82, 0), 0.1, HATS[k], 12, 0.004)
		return s.mesh()

	func _miners(k: int) -> void:
		@warning_ignore("integer_division")
		_near.append(_folk_many(_miner(k), NEAR / 4, 0.17 if k == 3 else 0.34))

	## The same people from the other side of the pit.
	func _miners_far() -> void:
		var s := VisionKit.Soup.new()
		var none := Vector2.ZERO
		s.loft([[Vector3(0, 0.82, 0), 0.17, 0.12], [Vector3(0, 1.3, 0), 0.19, 0.12], [Vector3(0, 1.5, 0), 0.07, 0.06]], Vector3.RIGHT, 5, none, none, 0.0, COATS[0], true)
		s.loft([[Vector3(0, 1.52, 0), 0.07, 0.08], [Vector3(0, 1.74, 0), 0.07, 0.08]], Vector3.RIGHT, 5, none, none, 0.0, HATS[0], true)
		for sd: float in [-1.0, 1.0]:
			s.loft([[Vector3(0.09 * sd, 0.9, 0), 0.08, 0.09], [Vector3(0.09 * sd, 0.02, 0), 0.05, 0.07]], Vector3.RIGHT, 4, Vector2(1.0 if sd < 0.0 else 2.0, 0.47), Vector2(0.9, 0), 0.0, LOWS[0], true)
		_far = _folk_many(s.mesh(), COUNT - NEAR)

	func _lamps() -> void:
		var xfs: Array[Transform3D] = []
		for i: int in COUNT + 1:
			xfs.append(Transform3D())
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.disable_fog = true
		m.albedo_color = Color(1.0, 0.55, 0.2) * 1.5
		m.albedo_texture = _halo()
		_glow = VisionKit.many(q, m, xfs)
		_glow.custom_aabb = AABB(Vector3(-90, -45, -150), Vector3(170, 60, 170))
		add_child(_glow)
		var c := CylinderMesh.new()
		c.top_radius = 0.035
		c.bottom_radius = 0.045
		c.height = 0.13
		c.radial_segments = 8
		c.rings = 1
		var bm := StandardMaterial3D.new()
		bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.albedo_color = Color(1.0, 0.68, 0.34) * 3.0
		_bodies = VisionKit.many(c, bm, xfs.slice(0, NEAR + 1))
		_bodies.custom_aabb = _glow.custom_aabb
		add_child(_bodies)

	## A small bright heart in a wide soft halo.
	func _halo() -> GradientTexture2D:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.09, 0.2, 0.5, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.24), Color(1, 1, 1, 0.06), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		return t

	# The air.

	func _mist() -> void:
		for i: int in 3:
			var m := VisionKit.mat(VisionKit.SHAFT, {"mode": 1, "color": Color(0.12, 0.17, 0.34, [0.75, 0.55, 0.35][i]), "speed": 0.012, "scale": 26.0, "seed": i * 0.37, "near_m": 20.0})
			add_child(VisionKit.card(Vector2(105 + i * 12, 105 + i * 12), m, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(C.x, -33.0 + i * 7.0, C.y))))

	func _sky() -> void:
		_sky_mat = VisionKit.mat(VisionKit.SKY, {"sun_size": 0.036, "sun_power": 5.0, "cloud": 0.55, "sun_col": Color(1.0, 0.62, 0.3), "sun2_col": Color(1.0, 0.36, 0.2), "sun2_dir": Vector3(-0.5, -0.09, -1.0)})
		add_child(VisionKit.dome(_sky_mat))

	func _night() -> void:
		var xfs: Array[Transform3D] = []
		for i: int in 90:
			var az: float = r(-0.9, 0.95)
			var el: float = r(0.13, 0.5)
			xfs.append(Transform3D(Basis.from_scale(Vector3.ONE * r(2.5, 6.5) * (1.6 if i % 11 == 0 else 1.0)), Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el)) * 1300.0))
		var q := QuadMesh.new()
		_stars = StandardMaterial3D.new()
		_stars.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_stars.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_stars.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_stars.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_stars.billboard_keep_scale = true
		_stars.albedo_texture = VisionScenes.soft_dot()
		add_child(VisionKit.many(q, _stars, xfs))

	func tick(t: float) -> void:
		var u: float = glide(t)
		var eye := Vector3(lerpf(-0.5, 0.1, u), YARD + lerpf(2.7, 3.5, u), lerpf(2.0, 1.5, u))
		view(eye, eye + Vector3(lerpf(0.0, -0.015, u), lerpf(-0.25, -0.215, u), -1.0), 52.0)
		var dawn: float = smoothstep(1.0, 22.5, t)
		var up: float = smoothstep(9.0, 21.5, t)
		var el: float = lerpf(-0.06, 0.009, up)  # the disc's middle, above the horizon
		for m: ShaderMaterial in _mats:
			m.set_shader_parameter("now", t)
			m.set_shader_parameter("dawn", dawn)
			m.set_shader_parameter("sun_t", lerpf(-0.05, 0.135, smoothstep(11.0, 22.5, t)))
			m.set_shader_parameter("walked", FIRST + t * SPEED)
		if _sky_mat:
			_sky_mat.set_shader_parameter("sun_dir", Vector3(sin(SUN_AZ), el, -cos(SUN_AZ)))
			_sky_mat.set_shader_parameter("sky_top", Color(0.05, 0.055, 0.17).lerp(Color(0.13, 0.13, 0.32), dawn))
			_sky_mat.set_shader_parameter("sky_mid", Color(0.2, 0.12, 0.29).lerp(Color(0.5, 0.29, 0.44), dawn))
			_sky_mat.set_shader_parameter("sky_low", Color(0.62, 0.27, 0.19).lerp(Color(1.0, 0.52, 0.27), dawn))
			_sky_mat.set_shader_parameter("cloud_lit", Color(0.42, 0.2, 0.28).lerp(Color(1.0, 0.5, 0.36), dawn))
			_sky_mat.set_shader_parameter("cloud_dark", Color(0.1, 0.08, 0.19).lerp(Color(0.32, 0.22, 0.38), dawn))
		if _stars:
			_stars.albedo_color = Color(0.8, 0.85, 1.0, 0.75 * (1.0 - smoothstep(2.0, 14.0, t)))
		if _wheel:
			_wheel.transform = _pump_xf * Transform3D(Basis(Vector3.BACK, t * 0.34), Vector3(0, PUMP_H + 0.5, 1.9))
		if _tags:
			for i: int in _hooks.size():
				var a: float = 0.035 * sin(t * 1.3 + _hooks[i].x * 3.0) * sin(t * 0.37 + i)
				if i == 16:  # the last one hung there still swings
					a += 0.6 * exp(-t * 0.28) * cos(t * 5.07)
				_tags.multimesh.set_instance_transform(i, _board_xf() * Transform3D(Basis(Vector3.BACK, a), _hooks[i]))
		if _bodies:
			_walk(t, eye)
			_rock_mat.set_shader_parameter("stand", _stand)

	var _stand := PackedVector4Array()  # who and what throws a shadow near us: x, z, half its width, its top

	func _walk(t: float, eye: Vector3) -> void:
		_stand.clear()
		for q: Vector3 in [Vector3(-0.62, 0.32, 2.15), Vector3(0.0, 0.34, 2.15), Vector3(0.62, 0.32, 2.15), Vector3(1.32, 0.26, 0.8)]:
			var p: Vector3 = _board_xf() * Vector3(q.x, 0, 0)
			_stand.append(Vector4(p.x, p.z, q.y, YARD + q.z))
		var hand := Vector3(0.27, 0.86, 0.12)
		var near: int = 0
		var far: int = 0
		for k: int in COUNT:
			var x: Transform3D = _walker(FIRST + t * SPEED + _place(-k))
			x.origin += x.basis.x * 0.45 * sin(-k * 1.7)
			var l: Vector3 = x * hand + Vector3(0, 0.02 * sin(t * 6.2 + k), 0)
			_glow.multimesh.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * (0.75 + 0.0125 * l.distance_to(eye))), l))
			if x.origin.z > -32.0 and x.origin.y > -0.6 and _stand.size() < 20:
				_stand.append(Vector4(x.origin.x, x.origin.z, 0.2, x.origin.y + 1.75))
			if k >= COUNT - NEAR:
				@warning_ignore("integer_division")
				_near[near % 4].multimesh.set_instance_transform(near / 4, x)
				_bodies.multimesh.set_instance_transform(near, Transform3D(x.basis, l))
				near += 1
			else:
				_far.multimesh.set_instance_transform(far, x)
				far += 1
		while _stand.size() < 20:
			_stand.append(Vector4(0, 0, 0, -99))
		_glow.multimesh.set_instance_transform(COUNT, Transform3D(Basis.from_scale(Vector3.ONE * 0.95), LANTERN))
		_bodies.multimesh.set_instance_transform(NEAR, Transform3D(Basis(), LANTERN))

extends RefCounted
## The things that lie at Rime's later bases (data/planets/rime/treasures.json "kind"), one to a base,
## Tomas's three keepsakes and the planet's relic: small models in worn, real materials. The origin
## is on the ground, the front faces +z. Shapes come from the few builders at the end of the file
## (a turned profile, a swept tube, a cut and bevelled slab, a bent strip of paper).

const TP := preload("res://story/treasure_props.gd")

const HEIGHTS: Dictionary = {
	"thermos": 0.32, "mitten": 0.27, "pocket_thermometer": 0.18, "rime_core": 0.35,
	"bite_bell": 0.23, "knitted_tongs": 0.36, "warm_drill_bit": 0.31, "coat_hanger": 0.36,
	"cold_recorder": 0.2, "stuck_saw": 0.42, "pipe_toast_rack": 0.25, "memo_spike": 0.28,
	"engine_bottle": 0.28, "saved_peaches": 0.17, "coffee_timer": 0.25, "road_draughts": 0.15,
	"last_slate": 0.27,
}

const RUST_WOOL := Color(0.40, 0.12, 0.09)
const CREAM := Color(0.71, 0.66, 0.55)
const PAPER := Color(0.70, 0.66, 0.55)
const INK := Color(0.16, 0.17, 0.2)
const RED_INK := Color(0.62, 0.13, 0.09)
const PINE := Color(0.52, 0.37, 0.23)
const DARK_WOOD := Color(0.34, 0.21, 0.13)
const ICE := Color(0.36, 0.55, 0.72, 0.42)

static var _made: Dictionary = {}  # materials and small pictures, made once


## Builds `kind` into `b`. False if it is not one of Rime's.
static func build(kind: String, b: Node3D) -> bool:
	match kind:
		"thermos": _thermos(b)
		"mitten": _mitten(b)
		"pocket_thermometer": _pocket_thermometer(b)
		"rime_core": _rime_core(b)
		"bite_bell": _bite_bell(b)
		"knitted_tongs": _knitted_tongs(b)
		"warm_drill_bit": _warm_drill_bit(b)
		"coat_hanger": _coat_hanger(b)
		"cold_recorder": _cold_recorder(b)
		"stuck_saw": _stuck_saw(b)
		"pipe_toast_rack": _pipe_toast_rack(b)
		"memo_spike": _memo_spike(b)
		"engine_bottle": _engine_bottle(b)
		"saved_peaches": _saved_peaches(b)
		"coffee_timer": _coffee_timer(b)
		"road_draughts": _road_draughts(b)
		"last_slate": _last_slate(b)
		_: return false
	return true


## Rough height in metres, 0 for a kind that is not here.
static func height(kind: String) -> float:
	return HEIGHTS.get(kind, 0.0)


# --- Tomas Berg, driller -------------------------------------------------------------------------

## A dented steel flask, its cup beside it: the coffee froze with the spoon standing in it.
static func _thermos(b: Node3D) -> void:
	var f := _group(b, Vector3(-0.035, 0, -0.02), Vector3(0, -20, 0))
	var body := _lathe([[0, 0], [0.05, 0], [0.056, 0.005], [0.056, 0.02], [0.054, 0.023], [0.054, 0.06], [0.054, 0.1], [0.054, 0.14], [0.054, 0.18], [0.054, 0.215], [0.051, 0.235], [0.044, 0.25], [0.041, 0.256], [0.041, 0.27], [0, 0.27]], 36)
	_painted(f, _dent(body, Vector3(0.03, 0.17, 0.045), 0.05, 0.013), Color(0.22, 0.33, 0.31), 0.66, 0.1, 2.0)
	for y: float in [0.052, 0.21]:
		TP._part(f, _lathe([[0.0538, -0.005], [0.0556, -0.004], [0.0556, 0.004], [0.0538, 0.005]], 36), _steel(), Vector3(0, y, 0))
	_painted(f, _lathe([[0.0535, 0], [0.0552, 0.001], [0.0552, 0.019], [0.0535, 0.02]], 36), TP.ORANGE, 0.72, 0.1, 5.0, Vector3(0, 0.068, 0))
	# The stopper, screwed in a little crooked.
	TP._part(f, _lathe([[0.036, 0], [0.036, 0.012], [0.04, 0.014], [0.04, 0.034], [0.036, 0.04], [0.014, 0.041], [0.012, 0.052], [0, 0.053]], 28), _grimy(TP.GRAPHITE, 0.6), Vector3(0, 0.267, 0), Vector3(0, 0, 3))
	TP._part(f, _tube([Vector3(-0.052, 0.21, 0), Vector3(-0.078, 0.205, 0), Vector3(-0.088, 0.18, 0), Vector3(-0.088, 0.1, 0), Vector3(-0.078, 0.062, 0), Vector3(-0.052, 0.054, 0)], 0.0055, 8, 4), _grimy(TP.GRAPHITE, 0.55), Vector3.ZERO)
	# The cup.
	var c := _group(b, Vector3(0.085, 0, 0.05), Vector3(0, -35, 0))
	TP._part(c, _lathe([[0, 0], [0.034, 0], [0.038, 0.004], [0.045, 0.066], [0.0465, 0.069], [0.044, 0.07], [0.0415, 0.067], [0.039, 0.03]], 30), _steel(), Vector3.ZERO)
	TP._part(c, _tube([Vector3(0.042, 0.056, 0), Vector3(0.063, 0.056, 0), Vector3(0.067, 0.036, 0), Vector3(0.057, 0.017, 0), Vector3(0.039, 0.016, 0)], 0.0036, 7, 4), _steel(), Vector3.ZERO)
	TP._part(c, _lathe([[0.0418, 0], [0.034, 0.004], [0.018, 0.009], [0, 0.011]], 26), _gloss(Color(0.13, 0.062, 0.03), 0.12), Vector3(0, 0.052, 0))
	var sp := _group(c, Vector3(-0.008, 0.055, 0), Vector3(6, 25, 17))
	TP._part(sp, _tube([Vector3(0, 0, 0), Vector3(0, 0.05, 0.001), Vector3(0, 0.085, 0.004), Vector3(0, 0.1, 0.007)], [Vector2(0.0032, 0.0018), Vector2(0.0034, 0.0018), Vector2(0.007, 0.0016), Vector2(0.004, 0.0012)], 8, 4), _steel(), Vector3.ZERO)


## One knitted mitten, frozen so stiff that it stands. The cord that held the pair ends in threads.
static func _mitten(b: Node3D) -> void:
	var m := _group(b, Vector3(-0.02, 0.0045, 0), Vector3(-5, 12, 3))
	var flake: Array[String] = ["...x...", ".x.x.x.", "..xxx..", "xxx.xxx", "..xxx..", ".x.x.x.", "...x..."]
	var hand := _knit("mitten", 42, 30, func(i: int, j: int) -> Color:
		if j in [6, 7, 17, 18]:
			return CREAM if (i + j) % 2 == 0 or j in [7, 17] else RUST_WOOL
		if j >= 9 and j < 16 and flake[j - 9][i % 7] == "x":
			return CREAM
		return RUST_WOOL)
	TP._part(m, _tube([Vector3(0, 0.055, 0), Vector3(0, 0.08, 0), Vector3(0, 0.12, 0), Vector3(0, 0.17, 0), Vector3(0, 0.21, 0), Vector3(-0.001, 0.24, 0), Vector3(-0.002, 0.258, 0), Vector3(-0.002, 0.266, 0)],
		[Vector2(0.046, 0.032), Vector2(0.052, 0.035), Vector2(0.06, 0.036), Vector2(0.061, 0.034), Vector2(0.055, 0.03), Vector2(0.04, 0.024), Vector2(0.022, 0.015), Vector2(0.006, 0.005)], 26, 2), hand, Vector3.ZERO)
	TP._part(m, _tube([Vector3(0.03, 0.085, 0.002), Vector3(0.055, 0.115, 0.004), Vector3(0.076, 0.143, 0.006), Vector3(0.088, 0.17, 0.006), Vector3(0.0925, 0.185, 0.006), Vector3(0.094, 0.191, 0.006)],
		[Vector2(0.023, 0.026), Vector2(0.023, 0.023), Vector2(0.022, 0.021), Vector2(0.019, 0.018), Vector2(0.012, 0.011), Vector2(0.003, 0.003)], 16, 2), _knit("thumb", 20, 14, func(_i: int, _j: int) -> Color: return RUST_WOOL), Vector3.ZERO)
	# The ribbed cuff: a row of soft ridges.
	var rib: Array = []
	for y: float in [0.0, 0.004, 0.03, 0.058, 0.066, 0.062]:
		var row := PackedVector3Array()
		var k: float = 0.93 if y == 0.0 or y == 0.066 else (0.8 if y == 0.062 else 1.0)
		for i: int in 73:
			var a: float = TAU * i / 72.0
			var r: float = 1.0 + 0.035 * cos(a * 18.0)
			row.append(Vector3(sin(a) * 0.055 * r * k, y, cos(a) * 0.041 * r * k))
		rib.append(row)
	TP._part(m, _skin(rib), _knit("cuff", 72, 14, func(_i: int, j: int) -> Color: return Color(0.33, 0.35, 0.36) if j in [9, 10] else CREAM), Vector3.ZERO)
	# A darn at the finger end, in the wrong colour.
	for k: int in 4:
		TP._part(m, _tube([Vector3(-0.028 + k * 0.007, 0.196, 0.0305), Vector3(-0.026 + k * 0.007, 0.206, 0.0315), Vector3(-0.025 + k * 0.007, 0.217, 0.0285)], 0.0021, 5, 2), _cloth(Color(0.24, 0.36, 0.44)), Vector3.ZERO)
	var cord: Array = [Vector3(-0.06, 0.05, 0.012), Vector3(-0.085, 0.035, 0.03), Vector3(-0.1, 0.006, 0.05), Vector3(-0.075, 0.005, 0.085), Vector3(-0.02, 0.005, 0.09), Vector3(0.03, 0.005, 0.075), Vector3(0.08, 0.005, 0.085)]
	TP._part(b, _tube(cord, 0.0042, 7, 5), _cord(CREAM.darkened(0.1), 16), Vector3.ZERO)
	for k: int in 5:
		var a: float = deg_to_rad(-50.0 + k * 25.0)
		TP._part(b, _tube([Vector3(0.079, 0.005, 0.085), Vector3(0.093 + 0.003 * (k % 2), 0.004, 0.085 + sin(a) * 0.009), Vector3(0.08 + cos(a) * 0.032, 0.002, 0.088 + sin(a) * 0.026)], 0.0012, 4, 3), _cloth(CREAM.darkened(0.1)), Vector3.ZERO)


## A brass dial thermometer standing on its open lid. A scratch on the glass ring marks 31; the
## needle lies at the other end.
static func _pocket_thermometer(b: Node3D) -> void:
	var brass: Material = _brass()
	var t := _group(b, Vector3(0, 0.082, 0.02), Vector3(68, 0, 0))
	TP._part(t, _lathe([[0, 0], [0.066, 0], [0.074, 0.005], [0.077, 0.012], [0.075, 0.02], [0.077, 0.023], [0.076, 0.028], [0.07, 0.031], [0.066, 0.028], [0.065, 0.024]], 44), brass, Vector3.ZERO)
	var dial: Texture2D = _picture("dial", 256, 256, PAPER.darkened(0.12), func(img: Image) -> void:
		for k: int in 41:
			var a: float = deg_to_rad(-130.0 + 6.5 * k)
			var d := Vector2(sin(a), -cos(a))
			var c := Vector2(128, 128)
			_ink(img, [c + d * (92.0 if k % 5 else 82.0), c + d * 106.0], 1.4 if k % 5 else 3.0, INK)
		for k: int in 12:  # the cold end is blue, the warm end red
			var a: float = deg_to_rad(-130.0 + 5.0 * k)
			var a2: float = deg_to_rad(75.0 + 5.0 * k)
			_ink(img, [Vector2(128, 128) + Vector2(sin(a), -cos(a)) * 72.0, Vector2(128, 128) + Vector2(sin(a + 0.09), -cos(a + 0.09)) * 72.0], 4.0, Color(0.24, 0.42, 0.55))
			_ink(img, [Vector2(128, 128) + Vector2(sin(a2), -cos(a2)) * 72.0, Vector2(128, 128) + Vector2(sin(a2 + 0.09), -cos(a2 + 0.09)) * 72.0], 4.0, Color(0.66, 0.22, 0.13))
		# Tomas's own mark, in pencil: 31, and a little wave under it.
		var lead := Color(0.20, 0.21, 0.26)
		_ink(img, [Vector2(180, 78), Vector2(203, 62)], 3.6, lead)
		_ink(img, [Vector2(190, 61), Vector2(203, 62), Vector2(199, 74)], 3.6, lead)
		_ink(img, [Vector2(138, 72), Vector2(152, 72), Vector2(145, 82), Vector2(153, 90), Vector2(147, 98), Vector2(137, 95)], 3.4, lead)
		_ink(img, [Vector2(161, 77), Vector2(168, 71), Vector2(167, 98)], 3.4, lead)
		_ink(img, [Vector2(134, 106), Vector2(141, 102), Vector2(148, 107), Vector2(155, 102), Vector2(162, 107), Vector2(169, 102)], 2.6, lead))
	var face := _lathe([[0.0665, 0], [0, 0.0001]], 40)
	TP._part(t, _flat_uv(face, 0.0665), _printed(dial, 0.75), Vector3(0, 0.0235, 0))
	var na: float = deg_to_rad(-112.0)
	var needle := _group(t, Vector3(0, 0.0262, 0), Vector3(0, -rad_to_deg(na), 0))
	TP._part(needle, _slab([[-0.0026, 0.012], [0.0026, 0.012], [0.0017, -0.03], [0.0, -0.051], [-0.0017, -0.03]], 0.0014, 0.0003), _gloss(RED_INK, 0.35), Vector3.ZERO, Vector3(90, 0, 0))
	TP._part(t, _lathe([[0.006, 0], [0.0055, 0.003], [0.003, 0.0045], [0, 0.0048]], 14), brass, Vector3(0, 0.0255, 0))
	TP._part(t, _lathe([[0.066, 0], [0.04, 0.0028], [0, 0.0042]], 32), _clear(Color(0.8, 0.9, 0.95, 0.1)), Vector3(0, 0.028, 0))
	TP._part(t, _lathe([[0.007, 0], [0.007, 0.01], [0.011, 0.012], [0.0115, 0.022], [0.009, 0.026], [0, 0.027]], 16), brass, Vector3(0, 0.014, -0.073), Vector3(-90, 0, 0))
	# The lid folds down behind and holds the dial up.
	var lid := _group(b, Vector3(0, 0.153, -0.015), Vector3(112, 0, 0))
	TP._part(lid, _lathe([[0, 0.004], [0.05, 0.003], [0.068, 0], [0.074, -0.004], [0.0755, -0.008], [0.0725, -0.008], [0.066, -0.004], [0.05, -0.0005], [0, 0.0005]], 40), brass, Vector3(0, 0, 0.0))
	for c: MeshInstance3D in lid.get_children():
		c.position = Vector3(0, 0, 0.074)
		c.rotation_degrees.z = 180.0
	TP._part(b, ProcMesh.cyl(0.006, 0.006, 0.03, 12), brass, Vector3(0, 0.15, -0.012), Vector3(0, 0, 90))
	# The chain.
	var links: Array = [Vector3(0.0, 0.17, -0.02), Vector3(0.022, 0.168, -0.028), Vector3(0.045, 0.15, -0.03), Vector3(0.062, 0.12, -0.026), Vector3(0.077, 0.085, -0.02), Vector3(0.09, 0.05, -0.012), Vector3(0.102, 0.016, 0.0), Vector3(0.112, 0.004, 0.035), Vector3(0.105, 0.004, 0.075), Vector3(0.07, 0.004, 0.098), Vector3(0.025, 0.004, 0.105)]
	var pts: PackedVector3Array = _curve(links, 3)
	var parts: Array = []
	for i: int in pts.size() - 1:
		var d: Vector3 = (pts[i + 1] - pts[i]).normalized()
		var bs := Basis(Quaternion(Vector3.RIGHT, d)) * Basis(Vector3.RIGHT, PI * 0.5 * (i % 2) + 0.4 * float(i > 18) * (0.5 - (i % 2)))
		parts.append(ProcMesh.part(ProcMesh.torus(0.0032, 0.0056, 9, 5), Transform3D(bs.scaled_local(Vector3(1.35, 1, 0.85)), (pts[i] + pts[i + 1]) * 0.5)))
	TP._part(b, ProcMesh.merge(parts), brass, Vector3.ZERO)


# --- The relic -----------------------------------------------------------------------------------

## A drilled core of clear blue ice on a worn brass dish: something warm glows in the middle of it,
## and it has begun to melt.
static func _rime_core(b: Node3D) -> void:
	var brass: Material = _brass()
	TP._part(b, _lathe([[0, 0], [0.084, 0], [0.09, 0.005], [0.09, 0.012], [0.08, 0.018], [0.04, 0.026], [0.024, 0.036], [0.02, 0.05], [0.027, 0.056], [0.027, 0.061], [0.02, 0.067], [0.03, 0.076], [0.07, 0.083], [0.093, 0.094], [0.098, 0.104], [0.095, 0.107], [0.09, 0.104], [0.068, 0.093], [0, 0.09]], 48), brass, Vector3.ZERO)
	for k: int in 3:
		var g := _group(b, Vector3(0, 0, 0), Vector3(0, 60.0 + 120.0 * k, 0))
		TP._part(g, _tube([Vector3(0, 0.1, 0.09), Vector3(0, 0.125, 0.099), Vector3(0, 0.15, 0.094), Vector3(0, 0.162, 0.085), Vector3(0, 0.172, 0.088)], [Vector2(0.008, 0.004), Vector2(0.007, 0.0036), Vector2(0.006, 0.0033), Vector2(0.007, 0.0035), Vector2(0.004, 0.003)], 9, 3), brass, Vector3.ZERO)
		TP._part(g, _lathe([[0.006, 0], [0.005, 0.003], [0, 0.0042]], 12), brass, Vector3(0, 0.114, 0.0985), Vector3(75, 0, 0))
	TP._part(b, _lathe([[0.088, 0], [0.06, 0.0012], [0, 0.0012]], 36), _clear(Color(0.45, 0.65, 0.72, 0.6)), Vector3(0, 0.1, 0))  # melt water
	# The core: the drill's faint rings round it, the top snapped off at a slant.
	var rows: Array = []
	var hts: Array = [0.0, 0.0, 0.006, 0.03, 0.033, 0.036, 0.07, 0.1, 0.103, 0.106, 0.14, 0.17, 0.2, 0.216, 0.223, 0.226, 0.22]
	var rad: Array = [0.0, 0.066, 0.072, 0.074, 0.0722, 0.074, 0.0742, 0.074, 0.0725, 0.074, 0.0738, 0.074, 0.0735, 0.0725, 0.067, 0.04, 0.0]
	for j: int in hts.size():
		var row := PackedVector3Array()
		for i: int in 33:
			var a: float = TAU * i / 32.0
			var top: float = clampf((float(hts[j]) - 0.14) / 0.08, 0.0, 1.0)
			var chip: float = (sin(a * 3.0 + 1.0) * 0.004 + sin(a * 7.0) * 0.0025) * top
			var r: float = float(rad[j])
			row.append(Vector3(sin(a) * r * 1.12, 0.101 + float(hts[j]) + top * sin(a + 0.7) * r * 0.3 + chip * r / 0.07, cos(a) * r * 1.12))
		rows.append(row)
	var core: Mesh = _skin(rows)
	# The warm heart, brightest in the middle.
	_haze(b, Vector3(0, 0.205, 0), Vector2(0.158, 0.215), "heart", [Color(1.0, 0.90, 0.62, 1.0), Color(1.0, 0.62, 0.22, 0.95), Color(0.95, 0.36, 0.10, 0.55), Color(0.85, 0.25, 0.10, 0.0)])
	# Cracks and a string of old air.
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var air: Array = []
	for k: int in 26:
		var a: float = rng.randf() * TAU
		var r: float = rng.randf_range(0.03, 0.062)
		air.append(ProcMesh.part(ProcMesh.sphere(rng.randf_range(0.0012, 0.0036), 7, 4), Transform3D(Basis(), Vector3(sin(a) * r, 0.12 + rng.randf() * 0.18, cos(a) * r))))
	TP._part(b, ProcMesh.merge(air), _clear(Color(0.80, 0.90, 0.95, 0.7), 0.08, 4), Vector3.ZERO)
	for c: Array in [[Vector3(0.022, 0.278, 0.03), Vector3(20, 30, 35), 0.034], [Vector3(-0.03, 0.14, 0.03), Vector3(-30, -20, 60), 0.03], [Vector3(0.03, 0.135, -0.01), Vector3(50, 40, -20), 0.028]]:
		var s: float = float(c[2])
		TP._part(b, _slab([[-s, -s * 0.3], [-s * 0.2, -s * 0.7], [s * 0.8, -s * 0.25], [s, s * 0.4], [s * 0.1, s * 0.75], [-s * 0.7, s * 0.4]], 0.0006, 0.0001), _clear(Color(0.78, 0.90, 0.96, 0.3), 0.08, 4), c[0], c[1])
	var ice := TP._part(b, core, _clear(Color(0.22, 0.52, 0.74, 0.46), 0.06, 2), Vector3.ZERO)
	ice.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# --- What the others left ------------------------------------------------------------------------

## A short ice fishing rod on its stand, a brass bell at the tip. The rod broke once: it is splinted
## with a pencil and tape.
static func _bite_bell(b: Node3D) -> void:
	TP._part(b, _block(0.4, 0.11, 0.02, 0.02, 0.003), _wood(PINE), Vector3(0, 0.01, 0), Vector3(-90, 0, 0))
	for x: float in [-0.15, 0.15]:
		TP._part(b, _lathe([[0.006, 0], [0.005, 0.002], [0, 0.003]], 10), _steel(), Vector3(x, 0.02, 0.034))
		TP._part(b, _lathe([[0.006, 0], [0.005, 0.002], [0, 0.003]], 10), _steel(), Vector3(x, 0.02, -0.034))
	# The notched post and the peg that holds the handle down.
	TP._part(b, _slab([[-0.022, 0], [0.022, 0], [0.017, 0.12], [0.021, 0.15], [0.009, 0.154], [0.003, 0.137], [-0.004, 0.137], [-0.009, 0.156], [-0.02, 0.15], [-0.016, 0.12]], 0.018, 0.002), _wood(PINE.darkened(0.15), true), Vector3(-0.03, 0.019, 0), Vector3(0, 90, 0))
	TP._part(b, _tube([Vector3(-0.155, 0.02, -0.014), Vector3(-0.155, 0.085, -0.014), Vector3(-0.155, 0.098, -0.004), Vector3(-0.155, 0.097, 0.012)], 0.0038, 7, 4), _steel(), Vector3.ZERO)
	var from := Vector3(-0.2, 0.066, 0)
	var dir: Vector3 = (Vector3(-0.03, 0.161, 0) - from).normalized()
	var tilt: float = rad_to_deg(atan2(dir.y, dir.x)) - 90.0
	TP._part(b, _lathe([[0, 0], [0.011, 0.001], [0.0135, 0.008], [0.012, 0.03], [0.014, 0.06], [0.011, 0.088], [0.007, 0.092]], 18), _cork(), from, Vector3(0, 0, tilt))
	TP._part(b, _tube([from + dir * 0.085, from + dir * 0.2, from + dir * 0.29 + Vector3(0.0, 0.0, 0), Vector3(0.1, 0.222, 0), Vector3(0.155, 0.221, 0), Vector3(0.185, 0.206, 0)], [0.0055, 0.005, 0.0042, 0.0035, 0.0028, 0.002], 8, 4), _gloss(Color(0.42, 0.1, 0.07), 0.3), Vector3.ZERO)
	# The splint.
	var sp: Vector3 = from + dir * 0.24 + Vector3(0, 0.0085, 0.002)
	TP._part(b, _lathe([[0.0, 0], [0.0045, 0.0], [0.0045, 0.065], [0.0012, 0.078], [0, 0.079]], 6, true), _grimy(Color(0.62, 0.43, 0.13), 0.5), sp - dir * 0.035, Vector3(0, 0, tilt))
	for k: float in [-0.022, 0.02]:
		TP._part(b, _lathe([[0.007, 0], [0.0108, 0.001], [0.011, 0.005], [0.0104, 0.009], [0.0112, 0.013], [0.007, 0.015]], 12), _cloth(Color(0.60, 0.58, 0.51)), sp + dir * k - Vector3(0, 0.004, 0.001), Vector3(0, 0, tilt)).scale = Vector3(1.15, 1, 0.85)
	# The reel.
	var reel := _group(b, from + dir * 0.115 + Vector3(0.006, -0.024, 0), Vector3(90, 0, 0))
	TP._part(reel, _lathe([[0, -0.012], [0.02, -0.012], [0.021, -0.01], [0.02, -0.008], [0.012, -0.007], [0.012, 0.007], [0.02, 0.008], [0.021, 0.01], [0.02, 0.012], [0, 0.012]], 24), _steel(), Vector3.ZERO)
	TP._part(reel, _lathe([[0.011, -0.007], [0.0165, -0.005], [0.0168, 0.005], [0.011, 0.007]], 20), _cord(Color(0.45, 0.62, 0.55), 1), Vector3.ZERO)
	TP._part(reel, _tube([Vector3(0, 0.012, 0), Vector3(0, 0.017, 0), Vector3(0.012, 0.018, 0.006), Vector3(0.014, 0.018, 0.007), Vector3(0.014, 0.03, 0.007)], 0.0025, 6, 2), _brass(), Vector3.ZERO)
	# The bell, and the line down to a hook stuck in the board.
	var bell := _group(b, Vector3(0.156, 0.219, 0), Vector3(0, 0, 7))
	TP._part(bell, ProcMesh.torus(0.004, 0.0066, 12, 6), _steel(), Vector3(0, -0.004, 0), Vector3(90, 0, 0))
	TP._part(bell, _lathe([[0.0035, -0.047], [0.0265, -0.053], [0.029, -0.0535], [0.0265, -0.047], [0.02, -0.035], [0.0175, -0.022], [0.012, -0.013], [0.004, -0.01], [0, -0.009]], 28), _brass(), Vector3.ZERO)
	TP._part(bell, ProcMesh.sphere(0.0065, 12, 7), _steel(), Vector3(0.004, -0.056, 0))
	TP._part(b, _tube([Vector3(0.185, 0.206, 0), Vector3(0.187, 0.12, 0.002), Vector3(0.183, 0.062, 0.006)], 0.0009, 4, 2), _gloss(Color(0.72, 0.82, 0.8), 0.3), Vector3.ZERO)
	TP._part(b, _lathe([[0, 0], [0.004, 0.003], [0.0085, 0.014], [0.0075, 0.022], [0.003, 0.03], [0, 0.031]], 14), _gloss(TP.ORANGE, 0.35), Vector3(0.1835, 0.066, 0.006))
	TP._part(b, _tube([Vector3(0.183, 0.066, 0.006), Vector3(0.182, 0.034, 0.008), Vector3(0.177, 0.021, 0.01), Vector3(0.168, 0.024, 0.01), Vector3(0.167, 0.033, 0.01)], 0.0014, 5, 3), _steel(), Vector3.ZERO)


## Ice tongs holding a block of clear ice. Their handles wear knitted sleeves.
static func _knitted_tongs(b: Node3D) -> void:
	_ice_block(b, Vector3(0.17, 0.13, 0.13), Vector3(0, 0, 0), 12.0)
	var steel: Material = _iron()
	var t := _group(b, Vector3(0, 0, 0), Vector3(0, -6, 0))
	for s: float in [-1.0, 1.0]:
		var z: float = 0.005 * s
		TP._part(t, _tube([Vector3(0.082 * s, 0.078, z), Vector3(0.1 * s, 0.088, z), Vector3(0.117 * s, 0.12, z), Vector3(0.108 * s, 0.165, z), Vector3(0.065 * s, 0.2, z), Vector3(0, 0.228, z), Vector3(-0.045 * s, 0.255, z), Vector3(-0.062 * s, 0.285, z)],
			[Vector2(0.001, 0.001), Vector2(0.006, 0.0045), Vector2(0.0075, 0.0048), Vector2(0.008, 0.0048), Vector2(0.0085, 0.0048), Vector2(0.0105, 0.0045), Vector2(0.0065, 0.0055), Vector2(0.006, 0.006)], 10, 4), steel, Vector3.ZERO)
		# The grip, a closed loop, in its sleeve.
		var loop: Array = [Vector3(-0.06 * s, 0.28, z), Vector3(-0.072 * s, 0.302, z), Vector3(-0.072 * s, 0.33, z), Vector3(-0.05 * s, 0.347, z), Vector3(-0.026 * s, 0.335, z), Vector3(-0.026 * s, 0.308, z), Vector3(-0.056 * s, 0.284, z)]
		TP._part(t, _tube(loop, 0.0055, 9, 5), steel, Vector3.ZERO)
		var wool := _knit("sleeve", 14, 40, func(_i: int, j: int) -> Color: return Color(0.56, 0.37, 0.11) if (j / 4) % 2 == 0 else Color(0.2, 0.3, 0.38))
		TP._part(t, _tube(loop.slice(1, 6), [0.0112, 0.0128, 0.0128, 0.0128, 0.0115], 14, 5), wool, Vector3.ZERO)
	TP._part(t, _lathe([[0.012, -0.013], [0.012, 0.012], [0.009, 0.015], [0, 0.016]], 20), _brass(), Vector3(0, 0.228, 0), Vector3(90, 0, 0))
	# One loose end of yarn nobody wove in.
	TP._part(t, _tube([Vector3(0.028, 0.306, 0.012), Vector3(0.016, 0.296, 0.022), Vector3(0.012, 0.276, 0.022), Vector3(0.02, 0.26, 0.018), Vector3(0.015, 0.246, 0.02)], 0.0017, 5, 4), _cloth(Color(0.56, 0.37, 0.11)), Vector3.ZERO)


## A worn three-cone drill bit with a carrying rope. The tag has a cup of tea drawn on it.
static func _warm_drill_bit(b: Node3D) -> void:
	var iron: Material = _iron()
	_painted(b, _lathe([[0, 0.075], [0.05, 0.078], [0.068, 0.095], [0.073, 0.12], [0.073, 0.148], [0.064, 0.166], [0.05, 0.176], [0.05, 0.19], [0.043, 0.196]], 36), Color(0.50, 0.20, 0.10), 0.57, 0.3, 4.0)
	var thread: Array = [[0.044, 0.195]]
	for k: int in 7:
		var y: float = 0.2 + k * 0.0085
		var r: float = 0.042 - k * 0.0018
		thread.append_array([[r - 0.0035, y], [r - 0.0035, y + 0.0022], [r, y + 0.0045], [r, y + 0.0062]])
	thread.append_array([[0.027, 0.262], [0.02, 0.263], [0.017, 0.259], [0.016, 0.2]])
	TP._part(b, _lathe(thread, 26), _steel(), Vector3.ZERO)
	var teeth: Array = []
	for k: int in 3:
		var g := _group(b, Vector3.ZERO, Vector3(0, 88.0 + 120.0 * k, 0))
		# The leg, and the cone it carries, pointing in and down.
		_painted(g, _slab([[-0.013, 0], [0.013, 0], [0.022, 0.012], [0.034, 0.05], [0.034, 0.075], [0.022, 0.092], [-0.022, 0.092], [-0.034, 0.075], [-0.034, 0.05], [-0.022, 0.012]], 0.022, 0.005), Color(0.50, 0.20, 0.10), 0.6, 0.35, 6.0 + k, Vector3(0, 0.045, 0.069), Vector3(-7, 0, 0))
		TP._part(g, ProcMesh.cyl(0.009, 0.009, 0.004, 14), _steel(), Vector3(0, 0.112, 0.0725), Vector3(83, 0, 0))
		var tip := _group(g, Vector3(0, 0.055, 0.06), Vector3(-112, 0, 0))
		tip.scale = Vector3.ONE * 1.14
		TP._part(tip, _lathe([[0, -0.004], [0.034, -0.004], [0.039, 0.002], [0.038, 0.011], [0.03, 0.017], [0.029, 0.027], [0.019, 0.033], [0.017, 0.042], [0.006, 0.05], [0, 0.051]], 20), iron, Vector3.ZERO)
		teeth.clear()
		for ring: Array in [[13, 0.0365, 0.006, 62.0], [10, 0.028, 0.0225, 55.0], [6, 0.0165, 0.038, 45.0]]:
			for i: int in int(ring[0]):
				var a: float = TAU * (i + k * 0.33) / float(ring[0])
				var bs := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, deg_to_rad(float(ring[3])))
				teeth.append(ProcMesh.part(_lathe([[0.0046, 0], [0.0038, 0.007], [0, 0.0094]], 6), Transform3D(bs, Vector3(sin(a) * float(ring[1]), float(ring[2]), cos(a) * float(ring[1])))))
		TP._part(tip, ProcMesh.merge(teeth), _steel(), Vector3.ZERO)
	# A rope to carry it by, and the tag.
	TP._part(b, _tube([Vector3(0.046, 0.185, 0.0), Vector3(0.035, 0.184, 0.038), Vector3(0, 0.183, 0.053), Vector3(-0.035, 0.184, 0.038), Vector3(-0.052, 0.185, 0), Vector3(-0.035, 0.184, -0.038), Vector3(0, 0.183, -0.053), Vector3(0.036, 0.184, -0.038), Vector3(0.052, 0.186, 0.004)], 0.0052, 8, 4), _cord(Color(0.66, 0.55, 0.38), 34), Vector3.ZERO)
	TP._part(b, _tube([Vector3(-0.052, 0.186, 0.002), Vector3(-0.066, 0.215, 0), Vector3(-0.058, 0.265, 0), Vector3(-0.02, 0.297, 0), Vector3(0.024, 0.297, 0), Vector3(0.06, 0.265, 0), Vector3(0.066, 0.215, 0), Vector3(0.052, 0.186, 0.002)], 0.0052, 8, 4), _cord(Color(0.66, 0.55, 0.38), 34), Vector3.ZERO)
	var mug: Texture2D = _picture("mug", 96, 128, Color(0.79, 0.70, 0.52), func(img: Image) -> void:
		_ink(img, [Vector2(26, 62), Vector2(30, 104), Vector2(60, 104), Vector2(64, 62), Vector2(26, 62)], 4.0, INK)
		_ink(img, [Vector2(64, 70), Vector2(76, 70), Vector2(78, 84), Vector2(63, 92)], 4.0, INK)
		for x: float in [36.0, 46.0, 56.0]:
			_ink(img, [Vector2(x, 54), Vector2(x - 4, 47), Vector2(x + 3, 40), Vector2(x - 1, 33)], 3.0, RED_INK))
	var tag := _group(b, Vector3(0.024, 0.178, 0.054), Vector3(-6, 22, -7))
	TP._part(tag, _slab([[-0.024, -0.068], [0.024, -0.068], [0.024, -0.014], [0.014, -0.002], [-0.014, -0.002], [-0.024, -0.014]], 0.0022, 0.0005), _printed(mug, 0.85), Vector3(0, 0, 0.024))
	TP._part(tag, ProcMesh.torus(0.0028, 0.0052, 12, 6), _brass(), Vector3(0, -0.0115, 0.0256), Vector3(90, 0, 0))
	TP._part(tag, _tube([Vector3(0, -0.0115, 0.026), Vector3(0.002, 0.003, 0.025), Vector3(0, 0.013, 0.012), Vector3(0, 0.01, 0)], 0.0013, 5, 3), _cloth(CREAM), Vector3.ZERO)


## A wooden hanger on its peg, off the greenhouse wall. Nothing on it but a spare button on a thread.
static func _coat_hanger(b: Node3D) -> void:
	var w := _group(b, Vector3(0, 0, -0.03), Vector3(-4, 0, 0))
	for k: int in 3:
		_painted(w, _block(0.112, [0.352, 0.336, 0.347][k], 0.016, 0.004, 0.002), Color(0.38, 0.50, 0.44), 0.62, 0.0, 3.0 + k * 2.3, Vector3((k - 1) * 0.1145, [0.18, 0.172, 0.1775][k], 0), Vector3.ZERO, _wood_map())
	TP._part(w, _block(0.37, 0.036, 0.014, 0.003, 0.003), _wood(PINE.darkened(0.25)), Vector3(0, 0.04, 0.0145))
	TP._part(w, _block(0.37, 0.042, 0.016, 0.004, 0.004), _wood(PINE), Vector3(0, 0.283, 0.0155))
	for x: float in [-0.12, 0.0, 0.12]:
		for y: float in [0.04, 0.283]:
			TP._part(w, _lathe([[0.0042, 0], [0.0036, 0.0015], [0, 0.002]], 10), _steel(), Vector3(x + (0.022 if x == 0.0 else 0.0), y, 0.0215 if y < 0.1 else 0.0235), Vector3(90, 0, 0))
	# Foot.
	TP._part(b, _block(0.38, 0.09, 0.016, 0.004, 0.003), _wood(PINE.darkened(0.25)), Vector3(0, 0.008, -0.012), Vector3(-90, 0, 0))
	# The peg, and the hanger on it.
	TP._part(w, _lathe([[0.013, 0], [0.013, 0.003], [0.0075, 0.006], [0.0065, 0.042], [0.011, 0.049], [0.012, 0.055], [0.008, 0.06], [0, 0.061]], 20), _wood(DARK_WOOD), Vector3(0, 0.29, 0.023), Vector3(80, 0, 0))
	var h := _group(w, Vector3(0, 0.301, 0.058), Vector3(0, 0, -5))
	TP._part(h, _tube([Vector3(-0.013, -0.006, 0), Vector3(-0.011, 0.007, 0), Vector3(0, 0.0125, 0), Vector3(0.012, 0.006, 0), Vector3(0.013, -0.007, 0), Vector3(0.004, -0.02, 0), Vector3(0, -0.032, 0), Vector3(0, -0.052, 0)], 0.0024, 8, 4), _steel(), Vector3.ZERO)
	var arch: Array = []
	for i: int in 25:
		var x: float = -1.0 + i / 12.0
		arch.append([x * 0.155, -0.05 - 0.062 * pow(absf(x), 1.55)])
	for i: int in range(24, -1, -1):
		var x: float = -1.0 + i / 12.0
		arch.append([x * 0.151, -0.074 - 0.058 * pow(absf(x), 1.7)])
	TP._part(h, _slab(arch, 0.018, 0.0045), _wood(Color(0.62, 0.37, 0.19)), Vector3.ZERO)
	TP._part(h, _tube([Vector3(-0.137, -0.112, 0), Vector3(0, -0.119, 0), Vector3(0.137, -0.112, 0)], 0.0042, 10, 3), _wood(Color(0.55, 0.32, 0.17)), Vector3.ZERO)
	# The button.
	TP._part(h, _tube([Vector3(0.06, -0.116, 0.004), Vector3(0.063, -0.135, 0.009), Vector3(0.0595, -0.158, 0.008)], 0.0011, 4, 3), _cloth(RUST_WOOL), Vector3.ZERO)
	var bt := _group(h, Vector3(0.0595, -0.172, 0.009), Vector3(90, 0, 14))
	TP._part(bt, _lathe([[0, -0.0025], [0.013, -0.0025], [0.0155, 0], [0.0145, 0.003], [0.0115, 0.0025], [0.01, 0.001], [0, 0.0008]], 24), _gloss(Color(0.2, 0.12, 0.07), 0.25), Vector3.ZERO)
	for k: int in 4:
		TP._part(bt, ProcMesh.cyl(0.0016, 0.0016, 0.001, 8), TP.mat(Color(0.03, 0.02, 0.02), 0.9), Vector3(0.0036 * (1 if k % 2 else -1), 0.0012, 0.0036 * (1 if k < 2 else -1)))


## A recorder for the cold: a clockwork drum and a pen. The line ran off the bottom of the chart, so
## more paper is taped on, down over the edge.
static func _cold_recorder(b: Node3D) -> void:
	TP._part(b, _block(0.32, 0.17, 0.024, 0.008, 0.004), _wood(DARK_WOOD), Vector3(0, 0.02, -0.01), Vector3(-90, 0, 0))
	TP._part(b, _block(0.29, 0.14, 0.012, 0.006, 0.003), _wood(DARK_WOOD.lightened(0.05)), Vector3(0, 0.037, -0.01), Vector3(-90, 0, 0))
	for x: float in [-0.135, 0.135]:
		for z: float in [-0.075, 0.055]:
			TP._part(b, _lathe([[0, 0], [0.01, 0], [0.013, 0.005], [0.011, 0.01]], 14), _brass(), Vector3(x, 0, z))
	var dc := Vector3(-0.062, 0.043, -0.01)
	TP._part(b, _lathe([[0, 0], [0.058, 0], [0.06, 0.003], [0.058, 0.007], [0.05, 0.008]], 36), _brass(), dc)
	TP._part(b, _lathe([[0.051, 0.12], [0.056, 0.121], [0.057, 0.125], [0.054, 0.129], [0.02, 0.131], [0.008, 0.132], [0.007, 0.145], [0.011, 0.147], [0.011, 0.156], [0.007, 0.159], [0, 0.16]], 36), _brass(), dc)
	var chart: Texture2D = _picture("chart", 256, 128, PAPER, func(img: Image) -> void:
		for k: int in 17:
			_ink(img, [Vector2(k * 16, 0), Vector2(k * 16, 128)], 1.0, Color(0.55, 0.66, 0.62))
		for k: int in 9:
			_ink(img, [Vector2(0, k * 16), Vector2(256, k * 16)], 1.0, Color(0.55, 0.66, 0.62))
		var line: Array = []
		for k: int in 33:
			line.append(Vector2(k * 4.1, 24.0 + 100.0 * pow(k / 32.0, 2.4) + sin(k * 1.9) * 4.0 * (1.0 - k / 40.0)))
		_ink(img, line, 3.0, RED_INK))
	var paper: Mesh = _lathe([[0.0512, 0.007], [0.0512, 0.121]], 36)
	TP._part(b, paper, _printed(chart, 0.9), dc, Vector3(0, 180, 0))
	# The taped-on sheet: down the drum, over the base and out on the ground.
	var run: Texture2D = _picture("chart_tail", 64, 256, PAPER.lightened(0.04), func(img: Image) -> void:
		for k: int in 5:
			_ink(img, [Vector2(k * 16, 0), Vector2(k * 16, 256)], 1.0, Color(0.55, 0.66, 0.62))
		for k: int in 17:
			_ink(img, [Vector2(0, k * 16), Vector2(64, k * 16)], 1.0, Color(0.55, 0.66, 0.62))
		_ink(img, [Vector2(30, 0), Vector2(31, 30), Vector2(28, 60), Vector2(33, 96), Vector2(30, 130), Vector2(34, 160), Vector2(36, 185), Vector2(35, 206)], 3.0, RED_INK))
	var tail := TP._part(b, _strip([Vector2(0.052, 0.078), Vector2(0.0545, 0.062), Vector2(0.0625, 0.052), Vector2(0.068, 0.0465), Vector2(0.076, 0.043), Vector2(0.081, 0.034), Vector2(0.084, 0.02), Vector2(0.091, 0.006), Vector2(0.108, 0.0015), Vector2(0.13, 0.002), Vector2(0.147, 0.007), Vector2(0.155, 0.017), Vector2(0.15, 0.026)], 0.058, 4), _printed(run, 0.9, true), Vector3(dc.x, 0, 0))
	tail.position.z = -0.0095
	for s: float in [-1.0, 1.0]:
		TP._part(b, _block(0.022, 0.012, 0.0008, 0.001, 0.0002), _clear(Color(0.85, 0.75, 0.45, 0.75), 0.4), Vector3(dc.x + s * 0.024, 0.121, 0.0435 - 0.0035), Vector3(0, s * 26, s * -9)).position.y = 0.122 - 0.044
	# The bellows that feel the cold, the posts, the pen arm.
	var bel: Array = [[0, 0], [0.026, 0.0]]
	for k: int in 6:
		bel.append_array([[0.03, 0.003 + k * 0.009], [0.03, 0.006 + k * 0.009], [0.021, 0.0095 + k * 0.009]])
	bel.append_array([[0.022, 0.06], [0.008, 0.062], [0.006, 0.075], [0, 0.076]])
	TP._part(b, _lathe(bel, 30), _brass(), Vector3(0.075, 0.043, -0.03))
	for z: float in [-0.012, 0.03]:
		TP._part(b, _lathe([[0.009, 0], [0.008, 0.004], [0.004, 0.007], [0.0035, 0.085], [0.006, 0.09], [0.0055, 0.098], [0, 0.101]], 14), _brass(), Vector3(0.122, 0.043, z))
	TP._part(b, EggProps.strut(Vector3(0.122, 0.118, -0.016), Vector3(0.122, 0.118, 0.034), 0.003, null).mesh, _steel(), Vector3(0.122, 0.118, 0.009), Vector3(90, 0, 0))
	TP._part(b, _tube([Vector3(0.075, 0.116, -0.03), Vector3(0.1, 0.122, -0.02), Vector3(0.122, 0.118, 0.012)], 0.0022, 6, 3), _steel(), Vector3.ZERO)
	TP._part(b, _tube([Vector3(0.13, 0.121, 0.02), Vector3(0.06, 0.108, 0.034), Vector3(0.0, 0.093, 0.046), Vector3(-0.043, 0.0845, 0.0475)], [0.003, 0.0022, 0.0018, 0.0014], 6, 4), _iron(), Vector3.ZERO)
	TP._part(b, _slab([[-0.005, 0.005], [0.005, 0.0045], [0.0, -0.008]], 0.004, 0.0008), _gloss(RED_INK, 0.3), Vector3(-0.044, 0.0835, 0.0465), Vector3(0, 12, 60))


## An ice saw standing in the block of ice that froze round it.
static func _stuck_saw(b: Node3D) -> void:
	var s := _group(b, Vector3(-0.012, 0.03, 0.0), Vector3(0, 12, -13))
	var blade: Array = [[0.026, 0.0]]
	blade.append([0.031, 0.29])
	blade.append([0.017, 0.305])
	blade.append([-0.017, 0.305])
	for k: int in 11:
		var y: float = 0.29 - k * 0.0262
		var w: float = 0.029 - k * 0.0004
		blade.append([-w, y])
		blade.append([-w - 0.016, y - 0.0215])
		blade.append([-w + 0.001, y - 0.0235])
	_painted(s, _slab(blade, 0.0055, 0.0012), Color(0.45, 0.47, 0.48), 0.54, 0.5, 9.0)
	# The tang and the two-handed grip, dark where the hands went.
	TP._part(s, _tube([Vector3(0, 0.29, 0), Vector3(0, 0.33, 0), Vector3(0, 0.362, 0)], [Vector2(0.016, 0.005), Vector2(0.0085, 0.0065), Vector2(0.008, 0.008)], 10, 3), _iron(), Vector3.ZERO)
	for y: float in [0.27, 0.288]:
		for z: float in [-1.0, 1.0]:
			TP._part(s, _lathe([[0.0048, 0], [0.004, 0.002], [0, 0.0028]], 10), _brass(), Vector3(0.003, y, 0.0027 * z), Vector3(90 * z, 0, 0))
	TP._part(s, _lathe([[0, -0.098], [0.011, -0.097], [0.0145, -0.09], [0.0135, -0.06], [0.0125, -0.03], [0.017, -0.015], [0.0175, 0.015], [0.0125, 0.03], [0.0135, 0.06], [0.0145, 0.09], [0.011, 0.097], [0, 0.098]], 20), _wood(Color(0.50, 0.32, 0.18), true), Vector3(0, 0.368, 0), Vector3(0, 0, 90))
	for x: float in [-0.02, 0.02]:
		TP._part(s, _lathe([[0.0165, -0.003], [0.0185, -0.002], [0.0185, 0.002], [0.0165, 0.003]], 20), _brass(), Vector3(x, 0.368, 0), Vector3(0, 0, 90))
	TP._part(s, _tube([Vector3(-0.042, 0.368, 0.013), Vector3(-0.052, 0.356, 0.017), Vector3(-0.05, 0.335, 0.015), Vector3(-0.056, 0.318, 0.018)], [Vector2(0.004, 0.002), Vector2(0.009, 0.0016), Vector2(0.011, 0.0014), Vector2(0.014, 0.001)], 8, 4), _cloth(Color(0.58, 0.16, 0.11)), Vector3.ZERO)
	TP._part(s, _lathe([[0.0135, -0.007], [0.0172, -0.005], [0.0172, 0.005], [0.0135, 0.007]], 18), _cloth(Color(0.58, 0.16, 0.11)), Vector3(-0.042, 0.368, 0), Vector3(0, 0, 90))
	_ice_block(b, Vector3(0.24, 0.13, 0.17), Vector3.ZERO, -6.0)
	# A rough collar where the water closed round the blade.
	TP._part(b, _blob(Vector3(0.056, 0.012, 0.024), 8, 0.3), _frost(), Vector3(0.012, 0.13, 0.0), Vector3(0, 12, 0))


## A toast rack bent from welding rod, on the bit of warm pipe it was made to fit.
static func _pipe_toast_rack(b: Node3D) -> void:
	var arch: Array = []
	for i: int in 21:
		var a: float = PI * i / 20.0
		arch.append([cos(a) * 0.125, sin(a) * 0.112])
	for i: int in range(20, -1, -1):
		var a: float = PI * i / 20.0
		arch.append([cos(a) * 0.107, sin(a) * 0.095])
	_painted(b, _slab(arch, 0.3, 0.003), Color(0.80, 0.42, 0.13), 0.56, 0.45, 12.0, Vector3.ZERO, Vector3(0, 90, 0))
	for x: float in [-0.118, 0.118]:  # the flange rings
		var ring: Array = []
		for i: int in 21:
			var a: float = PI * i / 20.0
			ring.append([cos(a) * 0.138, sin(a) * 0.126])
		for i: int in range(20, -1, -1):
			var a: float = PI * i / 20.0
			ring.append([cos(a) * 0.123, sin(a) * 0.11])
		_painted(b, _slab(ring, 0.018, 0.002), Color(0.35, 0.36, 0.37), 0.4, 0.5, 2.0 + x, Vector3(x, 0, 0), Vector3(0, 90, 0))
		for i: int in 4:
			var a: float = PI * (i + 0.5) / 4.0
			TP._part(b, _lathe([[0.0075, -0.012], [0.0075, 0.012], [0.006, 0.0135], [0, 0.0135]], 6, true), _iron(), Vector3(x, sin(a) * 0.1255 - 0.002, cos(a) * 0.137), Vector3(0, 0, -90 if x > 0 else 90)).position.x = x + 0.002 * signf(x)
	var rod: Material = _steel()
	var r := _group(b, Vector3(0, 0.112, 0), Vector3.ZERO)
	for z: float in [-0.05, 0.05]:
		var y: float = sqrt(maxf(0.0, 1.0 - pow(z / 0.125, 2.0))) * 0.112 - 0.112 + 0.004
		TP._part(r, _tube([Vector3(-0.092, y + 0.006, z), Vector3(-0.08, y, z), Vector3(0.08, y, z), Vector3(0.092, y + 0.006, z)], 0.0032, 7, 3), rod, Vector3.ZERO)
	for k: int in 5:
		var x: float = -0.07 + k * 0.035
		TP._part(r, _tube([Vector3(x, -0.006, 0.05), Vector3(x, 0.05, 0.053), Vector3(x, 0.085, 0.045), Vector3(x, 0.1, 0.02), Vector3(x, 0.1, -0.02), Vector3(x, 0.085, -0.045), Vector3(x, 0.05, -0.053), Vector3(x, -0.006, -0.05)], 0.0028, 7, 4), rod, Vector3.ZERO)
		for z: float in [-0.05, 0.05]:
			TP._part(r, ProcMesh.sphere(0.0052, 8, 5), _iron(), Vector3(x, -0.007, z))  # the weld
	TP._part(r, _tube([Vector3(-0.07, 0.101, 0), Vector3(-0.012, 0.102, 0), Vector3(-0.014, 0.122, 0), Vector3(0, 0.134, 0), Vector3(0.014, 0.122, 0), Vector3(0.012, 0.102, 0), Vector3(0.07, 0.101, 0)], 0.003, 7, 4), rod, Vector3.ZERO)
	# Two slices. One has a bite out of it.
	var slice: Array = [[-0.04, 0], [0.04, 0], [0.043, 0.006], [0.042, 0.046], [0.049, 0.057], [0.049, 0.07], [0.038, 0.08], [0.0, 0.083], [-0.038, 0.08], [-0.049, 0.07], [-0.049, 0.057], [-0.042, 0.046], [-0.043, 0.006]]
	var bitten: Array = [[-0.04, 0], [0.04, 0], [0.043, 0.006], [0.042, 0.04], [0.034, 0.041], [0.027, 0.046], [0.0255, 0.054], [0.017, 0.056], [0.012, 0.064], [0.014, 0.072], [0.009, 0.082], [-0.038, 0.08], [-0.049, 0.07], [-0.049, 0.057], [-0.042, 0.046], [-0.043, 0.006]]
	for t: Array in [[slice, -0.0175, 0.0], [bitten, 0.0525, 5.0]]:
		TP._part(r, _slab(t[0], 0.0135, 0.0025), _toast(), Vector3(float(t[1]), -0.001, 0), Vector3(0, 90, float(t[2]) * 0.0))
		for z: float in [-1.0, 1.0]:
			var inner: Array = (t[0] as Array).map(func(p: Array) -> Array: return [float(p[0]) * 0.86, 0.0415 + (float(p[1]) - 0.0415) * 0.86])
			TP._part(r, _slab(inner, 0.0008, 0.0002), _crumb(), Vector3(float(t[1]) + z * 0.0069, -0.001, 0), Vector3(0, 90, 0))


## A desk spike with years of memos on it, and the last one folded into an aeroplane.
static func _memo_spike(b: Node3D) -> void:
	_painted(b, _lathe([[0, 0], [0.068, 0], [0.074, 0.004], [0.074, 0.01], [0.066, 0.016], [0.03, 0.021], [0.012, 0.026], [0.006, 0.034]], 36), Color(0.17, 0.2, 0.2), 0.62, 0.2, 3.0)
	TP._part(b, _lathe([[0.0032, 0.02], [0.0032, 0.24], [0.0, 0.262]], 10), _steel(), Vector3.ZERO)
	var rng := RandomNumberGenerator.new()
	rng.seed = 900
	var sheets: Array = []
	var tints: Array[Color] = [PAPER, PAPER.darkened(0.08), PAPER.lightened(0.1), Color(0.66, 0.48, 0.40), Color(0.46, 0.55, 0.50), PAPER]
	var y: float = 0.034
	for k: int in 27:
		var bow: float = rng.randf_range(0.002, 0.007)
		var w: float = rng.randf_range(0.05, 0.057)
		var prof: Array = []
		for i: int in 7:
			var u: float = i / 6.0 * 2.0 - 1.0
			prof.append(Vector2(u * w * 1.3, u * u * bow - (0.003 * maxf(0.0, u) if k % 4 == 0 else 0.0)))
		sheets.append(ProcMesh.part(_strip(prof, w * 2.0, 1), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.34, 0.34) + (0.6 if k % 9 == 4 else 0.0)), Vector3(0, y, 0)), tints[rng.randi() % tints.size()].darkened(rng.randf() * 0.3)))
		y += 0.0036
	var stack: StandardMaterial3D = EggProps.vc(0.92).duplicate()
	stack.cull_mode = BaseMaterial3D.CULL_DISABLED
	TP._part(b, ProcMesh.merge(sheets), stack, Vector3.ZERO)
	var memo: Texture2D = _picture("memo", 128, 160, PAPER.lightened(0.06), func(img: Image) -> void:
		_ink(img, [Vector2(14, 16), Vector2(60, 16)], 5.0, INK)
		for k: int in 8:
			_ink(img, [Vector2(14, 36 + k * 11), Vector2(112 - (k * 37) % 34, 36 + k * 11)], 2.2, Color(0.38, 0.38, 0.42))
		_stamp(img, Vector2(92, 136), 18.0))
	var top: Array = []
	for i: int in 7:
		var u: float = i / 6.0 * 2.0 - 1.0
		top.append(Vector2(u * 0.074, u * u * 0.008))
	TP._part(b, _strip(top, 0.114, 1), _printed(memo, 0.9, true), Vector3(0, y, 0), Vector3(0, 9, 0))
	# The aeroplane: two wings and a keel, nose up, stuck on the point.
	var wing: Texture2D = _picture("wing", 128, 128, PAPER.lightened(0.06), func(img: Image) -> void:
		for k: int in 7:
			_ink(img, [Vector2(0, 30 + k * 14), Vector2(110 - (k * 29) % 40, 30 + k * 14)], 2.0, Color(0.38, 0.38, 0.42))
		_stamp(img, Vector2(62, 88), 19.0))
	var p := _group(b, Vector3(0, 0.243, 0.0), Vector3(-14, -48, -24))
	p.scale = Vector3.ONE * 1.25
	var nose := Vector3(0, 0, 0.105)
	for s: float in [-1.0, 1.0]:
		_fold(p, [nose, Vector3(0.004 * s, 0.006, -0.085), Vector3(0.074 * s, 0.021, -0.085)], wing)
		_fold(p, [nose, Vector3(0.004 * s, 0.006, -0.085), Vector3(0, -0.032, -0.072)], wing)
		_fold(p, [nose, Vector3(0.0045 * s, 0.0075, -0.03), Vector3(0.033 * s, 0.0145, -0.012)], null)  # the turned-in corner


## A knitted hot water bottle leaning on a snowcat's engine cylinder.
static func _engine_bottle(b: Node3D) -> void:
	var e := _group(b, Vector3(0.045, 0, -0.055), Vector3(0, 0, 0))
	TP._part(e, _block(0.15, 0.13, 0.018, 0.02, 0.003), _iron(), Vector3(0, 0.009, 0), Vector3(-90, 0, 0))
	for x: float in [-0.06, 0.06]:
		for z: float in [-0.05, 0.05]:
			TP._part(e, _lathe([[0.009, 0], [0.009, 0.007], [0.007, 0.009], [0, 0.009]], 6, true), _steel(), Vector3(x, 0.018, z))
	var fins: Array = [[0, 0.018], [0.05, 0.018], [0.05, 0.03]]
	for k: int in 8:
		var y: float = 0.036 + k * 0.0215
		var r: float = 0.068 + (0.006 if k > 4 else 0.0)
		fins.append_array([[0.043, y], [r, y + 0.001], [r + 0.0008, y + 0.0025], [r, y + 0.004], [0.043, y + 0.005]])
	fins.append_array([[0.043, 0.208], [0.058, 0.21], [0.058, 0.222], [0.05, 0.228], [0, 0.229]])
	TP._part(e, _lathe(fins, 28), _cast(), Vector3.ZERO)
	for k: int in 4:
		var a: float = TAU * (k + 0.5) / 4.0
		TP._part(e, _lathe([[0.007, 0], [0.007, 0.007], [0.0055, 0.0085], [0.0035, 0.009], [0.0035, 0.015], [0, 0.016]], 6, true), _steel(), Vector3(sin(a) * 0.043, 0.226, cos(a) * 0.043))
	TP._part(e, _lathe([[0.011, 0], [0.011, 0.01], [0.007, 0.012]], 6, true), _steel(), Vector3(0, 0.228, 0), Vector3(0, 0, 0))
	TP._part(e, _lathe([[0.0065, 0], [0.007, 0.012], [0.0058, 0.014], [0.0062, 0.018], [0.005, 0.02], [0.0055, 0.024], [0.004, 0.034], [0.0024, 0.036], [0.003, 0.042], [0, 0.0435]], 16), _gloss(CREAM, 0.2), Vector3(0, 0.239, 0))
	# The bottle in its cover.
	var g := _group(b, Vector3(0.0, 0.004, 0.077), Vector3(-15, 0, 2))
	var knit := _knit("bottle", 48, 40, func(i: int, j: int) -> Color:
		var row: int = j % 12
		if j < 4 or j > 36:
			return CREAM
		return CREAM if absi(i % 12 - 6) + absi(row - 6) in [5] or absi(i % 12 - 6) + absi(row - 6) == 0 else Color(0.21, 0.35, 0.31))
	var wide: Array = [Vector2(0.03, 0.006), Vector2(0.062, 0.015), Vector2(0.074, 0.022), Vector2(0.077, 0.026), Vector2(0.077, 0.027), Vector2(0.075, 0.025), Vector2(0.066, 0.021), Vector2(0.044, 0.017), Vector2(0.026, 0.016), Vector2(0.021, 0.0155)]
	var ys: Array = [0.0, 0.004, 0.018, 0.05, 0.1, 0.145, 0.172, 0.19, 0.2, 0.208]
	TP._part(g, _tube(ys.map(func(v: float) -> Vector3: return Vector3(0, v, 0)), wide, 28, 2), knit, Vector3.ZERO)
	TP._part(g, _tube([Vector3(0, 0.202, 0), Vector3(0, 0.21, 0), Vector3(0, 0.226, 0), Vector3(0, 0.237, 0), Vector3(0, 0.238, 0)], [Vector2(0.0235, 0.0175), Vector2(0.025, 0.019), Vector2(0.026, 0.02), Vector2(0.028, 0.022), Vector2(0.018, 0.013)], 24, 2), _knit("collar", 24, 6, func(_i: int, _j: int) -> Color: return CREAM), Vector3.ZERO)
	TP._part(g, _tube([Vector3(0, 0.225, 0), Vector3(0, 0.245, 0), Vector3(0, 0.254, 0), Vector3(0, 0.262, 0), Vector3(0, 0.264, 0)], [Vector2(0.016, 0.011), Vector2(0.017, 0.012), Vector2(0.026, 0.015), Vector2(0.027, 0.016), Vector2(0.014, 0.011)], 22, 2), _gloss(Color(0.52, 0.14, 0.1), 0.55), Vector3.ZERO)
	TP._part(g, _lathe([[0.0095, 0], [0.0095, 0.008], [0.0125, 0.009], [0.0125, 0.016], [0.009, 0.018], [0, 0.0185]], 16), _brass(), Vector3(0, 0.263, 0))
	TP._part(g, _tube([Vector3(-0.024, 0.205, 0.017), Vector3(0, 0.204, 0.0225), Vector3(0.024, 0.205, 0.017)], 0.0028, 6, 3), _cord(TP.ORANGE.darkened(0.15), 8), Vector3.ZERO)
	for s: float in [-1.0, 1.0]:  # the bow
		TP._part(g, _tube([Vector3(0, 0.204, 0.023), Vector3(0.012 * s, 0.212, 0.027), Vector3(0.026 * s, 0.208, 0.026), Vector3(0.022 * s, 0.198, 0.027), Vector3(0, 0.203, 0.024)], 0.0024, 6, 4), _cord(TP.ORANGE.darkened(0.15), 12), Vector3.ZERO)
		TP._part(g, _tube([Vector3(0, 0.203, 0.024), Vector3(0.009 * s, 0.188, 0.028), Vector3(0.013 * s, 0.163, 0.031)], 0.0024, 6, 3), _cord(TP.ORANGE.darkened(0.15), 10), Vector3.ZERO)


## A tin of peaches tied up like a present, the opener ready beside it.
static func _saved_peaches(b: Node3D) -> void:
	var t := _group(b, Vector3(-0.025, 0, -0.01), Vector3(0, 6, 0))
	TP._part(t, _lathe([[0, 0.003], [0.06, 0.003], [0.063, 0], [0.067, 0.001], [0.067, 0.005], [0.0645, 0.007], [0.0645, 0.02], [0.0635, 0.022], [0.0645, 0.024], [0.0645, 0.12], [0.0635, 0.122], [0.0645, 0.124], [0.0645, 0.137], [0.067, 0.139], [0.067, 0.143], [0.064, 0.144], [0.0625, 0.139], [0.054, 0.139], [0.052, 0.1405], [0.044, 0.1405], [0.042, 0.139], [0, 0.139]], 44), _steel(), Vector3.ZERO)
	var pic: Texture2D = _picture("peaches", 512, 128, Color(0.68, 0.61, 0.44), func(img: Image) -> void:
		for yb: float in [6.0, 121.0]:
			_ink(img, [Vector2(0, yb), Vector2(512, yb)], 9.0, Color(0.20, 0.36, 0.33))
		for c: Vector2 in [Vector2(128, 60), Vector2(384, 60)]:
			for q: Array in [[Vector2(-26, 2), 24.0], [Vector2(25, 4), 23.0]]:
				var at: Vector2 = c + (q[0] as Vector2)
				var r: float = q[1]
				_ink(img, [at, at], r * 2.0, Color(0.62, 0.24, 0.13))
				_ink(img, [at + Vector2(3, 3), at + Vector2(3, 3)], r * 1.6, Color(0.74, 0.41, 0.16))
				_ink(img, [at + Vector2(5, 5), at + Vector2(5, 5)], r * 0.9, Color(0.78, 0.52, 0.22))
				_ink(img, [at + Vector2(-2, -r * 0.8), at + Vector2(-8, 0), at + Vector2(-4, r * 0.7)], 2.4, Color(0.48, 0.16, 0.10))
			var cut: Vector2 = c + Vector2(0, 20)  # half a peach, its stone in
			_ink(img, [cut, cut], 51.0, Color(0.62, 0.24, 0.13))
			_ink(img, [cut, cut], 45.0, Color(0.80, 0.58, 0.22))
			_ink(img, [cut, cut], 25.0, Color(0.70, 0.33, 0.14))
			_ink(img, [cut + Vector2(0, -3), cut + Vector2(0, 3)], 15.0, Color(0.33, 0.16, 0.09))
			_ink(img, [cut + Vector2(-2, -6), cut + Vector2(1, 0), cut + Vector2(-1, 7)], 1.6, Color(0.52, 0.30, 0.17))
			for q: Array in [[Vector2(-4, -20), Vector2(-36, -37)], [Vector2(4, -20), Vector2(34, -38)]]:
				for k: int in 9:
					var f: float = k / 8.0
					var on: Vector2 = c + (q[0] as Vector2).lerp(q[1], f) + Vector2(0, -7.0 * sin(PI * f))
					_ink(img, [on, on], 3.0 + 13.0 * sin(PI * pow(f, 0.8)), Color(0.22, 0.34, 0.17))
				_ink(img, [c + q[0], c + ((q[0] as Vector2) + q[1]) * 0.5 + Vector2(0, -7), c + q[1]], 1.6, Color(0.45, 0.52, 0.28))
		# Pencil: one stroke for every special day it was not opened.
		for k: int in 9:
			var x: float = 190.0 + k * 7.0 + (6.0 if k > 4 else 0.0)
			if k == 4:
				_ink(img, [Vector2(186, 100), Vector2(216, 84)], 2.4, INK)
			else:
				_ink(img, [Vector2(x, 82), Vector2(x + 1.5, 102)], 2.4, INK))
	var lab := _lathe([[0.0648, 0.027], [0.0648, 0.117]], 44)
	TP._part(t, lab, _printed(pic, 0.7), Vector3.ZERO, Vector3(0, -80, 0))
	# String both ways, and a bow.
	var cord: Material = _cord(Color(0.70, 0.60, 0.42), 60)
	for turn: float in [0.0, 90.0]:
		TP._part(t, _tube([Vector3(0, 0.143, 0), Vector3(0.05, 0.1435, 0), Vector3(0.0665, 0.146, 0), Vector3(0.0692, 0.138, 0), Vector3(0.0668, 0.12, 0), Vector3(0.0668, 0.03, 0), Vector3(0.069, 0.004, 0)], 0.0021, 6, 3), cord, Vector3.ZERO, Vector3(0, turn - 12, 0))
		TP._part(t, _tube([Vector3(0, 0.143, 0), Vector3(0.05, 0.1435, 0), Vector3(0.0665, 0.146, 0), Vector3(0.0692, 0.138, 0), Vector3(0.0668, 0.12, 0), Vector3(0.0668, 0.03, 0), Vector3(0.069, 0.004, 0)], 0.0021, 6, 3), cord, Vector3.ZERO, Vector3(0, turn + 168, 0))
	var bow := _group(t, Vector3(0, 0.144, 0), Vector3(0, 28, 0))
	TP._part(bow, ProcMesh.sphere(0.0058, 10, 6), _cord(Color(0.70, 0.60, 0.42), 3), Vector3(0, 0.003, 0))
	for s: float in [-1.0, 1.0]:
		TP._part(bow, _tube([Vector3(0, 0.003, 0), Vector3(0.018 * s, 0.018, 0.004), Vector3(0.038 * s, 0.022, 0.004), Vector3(0.042 * s, 0.01, -0.002), Vector3(0.022 * s, 0.004, -0.004), Vector3(0, 0.003, 0)], 0.0021, 6, 4), _cord(Color(0.70, 0.60, 0.42), 24), Vector3.ZERO)
		TP._part(bow, _tube([Vector3(0, 0.003, 0), Vector3(0.012 * s, 0.004, 0.02), Vector3(0.024 * s, 0.002, 0.036), Vector3(0.03 * s, 0.003, 0.05)], 0.0021, 6, 4), _cord(Color(0.70, 0.60, 0.42), 20), Vector3.ZERO)
	# The opener.
	var o := _group(b, Vector3(0.095, 0, 0.055), Vector3(0, 62, 0))
	TP._part(o, _lathe([[0, -0.045], [0.0085, -0.044], [0.011, -0.036], [0.009, -0.015], [0.0105, 0.01], [0.0085, 0.032], [0.006, 0.036]], 18), _painted_wood(Color(0.55, 0.15, 0.1)), Vector3(0, 0.0112, 0), Vector3(0, 0, -90))
	TP._part(o, _lathe([[0.0072, 0], [0.0072, 0.008], [0.005, 0.009]], 16), _brass(), Vector3(0.03, 0.0112, 0), Vector3(0, 0, -90))
	TP._part(o, _slab([[0.034, -0.004], [0.062, -0.0055], [0.07, -0.0105], [0.078, -0.006], [0.082, 0.002], [0.088, 0.01], [0.091, 0.021], [0.083, 0.015], [0.074, 0.0065], [0.06, 0.0045], [0.034, 0.004]], 0.0032, 0.0007), _steel(), Vector3(0, 0.0112, 0), Vector3(0, 0, 0))


## A four-minute timer full of ground coffee. One of its posts is a teaspoon.
static func _coffee_timer(b: Node3D) -> void:
	var wood: Material = _wood(Color(0.46, 0.28, 0.16))
	for y: float in [0.0, 0.232]:
		TP._part(b, _lathe([[0, 0], [0.066, 0], [0.071, 0.004], [0.071, 0.009], [0.067, 0.012], [0.067, 0.015], [0.063, 0.019], [0, 0.019]], 40), wood, Vector3(0, y, 0), Vector3.ZERO)
	TP._part(b, _lathe([[0.034, 0], [0.034, 0.004], [0.03, 0.006], [0, 0.006]], 30), _brass(), Vector3(0, 0.018, 0))
	TP._part(b, _lathe([[0, 0], [0.03, 0], [0.034, 0.002], [0.034, 0.006]], 30), _brass(), Vector3(0, 0.226, 0))
	for k: int in 2:
		var a: float = deg_to_rad([-62.0, 178.0][k])
		TP._part(b, _lathe([[0.007, 0], [0.008, 0.008], [0.005, 0.014], [0.0045, 0.03], [0.0065, 0.06], [0.0075, 0.098], [0.0095, 0.104], [0.0095, 0.111], [0.0075, 0.117], [0.0065, 0.155], [0.0045, 0.185], [0.005, 0.201], [0.008, 0.207], [0.007, 0.215]], 16), wood, Vector3(sin(a) * 0.056, 0.018, cos(a) * 0.056))
	# The teaspoon, bowl up, wired on.
	var sa: float = deg_to_rad(58.0)
	var s := _group(b, Vector3(sin(sa) * 0.057, 0.0, cos(sa) * 0.057), Vector3(0, 58, 0))
	TP._part(s, _tube([Vector3(0, 0.017, 0), Vector3(0, 0.05, 0), Vector3(0, 0.1, 0.001), Vector3(0, 0.15, 0.001), Vector3(0, 0.168, 0.001), Vector3(0, 0.18, 0.0015), Vector3(0, 0.2, 0.002), Vector3(0, 0.218, 0.002), Vector3(0, 0.234, 0.001)],
		[Vector2(0.0085, 0.0018), Vector2(0.0072, 0.002), Vector2(0.0042, 0.0023), Vector2(0.0036, 0.0025), Vector2(0.006, 0.0027), Vector2(0.0145, 0.0036), Vector2(0.0185, 0.0046), Vector2(0.0165, 0.004), Vector2(0.007, 0.002)], 14, 4), _steel(), Vector3.ZERO)
	for y: float in [0.034, 0.04, 0.046]:
		TP._part(s, ProcMesh.torus(0.0062, 0.0082, 14, 5), _brass(), Vector3(0, y, 0), Vector3(4, 0, 5)).scale = Vector3(1.1, 1, 0.6)
	# Coffee below in a heap, a little still above, a thread falling.
	var coffee: Material = _grounds()
	TP._part(b, _lathe([[0, 0], [0.026, 0.0], [0.037, 0.009], [0.0408, 0.024], [0.0405, 0.034], [0.024, 0.045], [0.008, 0.054], [0, 0.056]], 28), coffee, Vector3(0, 0.0265, 0))
	TP._part(b, _lathe([[0.0022, 0.0], [0.006, 0.006], [0.019, 0.017], [0.029, 0.0275], [0.012, 0.024], [0, 0.021]], 24), coffee, Vector3(0, 0.127, 0))
	TP._part(b, ProcMesh.cyl(0.0011, 0.0011, 0.048, 6), coffee, Vector3(0, 0.106, 0))
	var half: Array = [[0.0, 0.0], [0.03, 0.001], [0.04, 0.01], [0.0432, 0.026], [0.0415, 0.044], [0.033, 0.062], [0.018, 0.079], [0.0075, 0.09], [0.0045, 0.1]]
	var glass: Array = half.duplicate()
	for i: int in range(half.size() - 2, -1, -1):
		glass.append([half[i][0], 0.201 - float(half[i][1])])
	TP._part(b, _lathe(glass, 36), _clear(Color(0.72, 0.86, 0.88, 0.2), 0.04, 1), Vector3(0, 0.0245, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	TP._part(b, _lathe([[0.0055, -0.005], [0.0085, -0.004], [0.0085, 0.004], [0.0055, 0.005]], 16), _cord(RUST_WOOL, 2), Vector3(0, 0.125, 0))


## Draughts on a cut-down fuel drum: nuts against bolts, and a game that is not over.
static func _road_draughts(b: Node3D) -> void:
	_painted(b, _lathe([[0, 0.004], [0.108, 0.004], [0.112, 0], [0.117, 0.002], [0.117, 0.008], [0.112, 0.011], [0.112, 0.036], [0.116, 0.042], [0.116, 0.048], [0.112, 0.054], [0.112, 0.1], [0.117, 0.103], [0.117, 0.11], [0.112, 0.112], [0.107, 0.107], [0, 0.107]], 40), Color(0.20, 0.38, 0.42), 0.6, 0.45, 7.0)
	_painted(b, _lathe([[0.1118, 0.066], [0.1128, 0.067], [0.1128, 0.087], [0.1118, 0.088]], 40), CREAM, 0.62, 0.3, 9.0)
	var bd := _group(b, Vector3(0, 0.107, 0), Vector3(0, 14, 0))
	TP._part(bd, _block(0.216, 0.216, 0.012, 0.004, 0.002), _wood(DARK_WOOD), Vector3(0, 0.006, 0), Vector3(-90, 0, 0))
	var pic: Texture2D = _picture("draughts", 192, 192, Color(0.60, 0.50, 0.34), func(img: Image) -> void:
		for i: int in 6:
			for j: int in 6:
				if (i + j) % 2 == 1:
					img.fill_rect(Rect2i(i * 32, j * 32, 32, 32), Color(0.30, 0.13, 0.09))
		for k: int in 7:
			_ink(img, [Vector2(k * 32, 0), Vector2(k * 32, 192)], 1.2, Color(0.14, 0.09, 0.06))
			_ink(img, [Vector2(0, k * 32), Vector2(192, k * 32)], 1.2, Color(0.14, 0.09, 0.06))
		_ink(img, [Vector2(118, 72), Vector2(118, 72)], 34.0, Color(0.45, 0.30, 0.18), 0.35))  # where a mug stood
	var q := QuadMesh.new()
	q.size = Vector2(0.19, 0.19)
	TP._part(bd, q, _printed(pic, 0.7), Vector3(0, 0.0125, 0), Vector3(-90, 0, 0))
	var nut := _lathe([[0.0068, 0], [0.0115, 0], [0.0125, 0.0012], [0.0125, 0.0088], [0.0115, 0.01], [0.0068, 0.01], [0.006, 0.008], [0.006, 0.001]], 6, true)
	var bolt := _lathe([[0, 0], [0.0112, 0], [0.0125, 0.0012], [0.0125, 0.0078], [0.0112, 0.009], [0.006, 0.009]], 6, true)
	var shank := _lathe([[0.0056, 0.008], [0.0056, 0.017], [0.0048, 0.018], [0.0056, 0.019], [0.0048, 0.0205], [0.0056, 0.0215], [0.0048, 0.023], [0.0056, 0.024], [0.0048, 0.0255], [0.004, 0.028], [0, 0.028]], 12)
	var at := func(i: int, j: int) -> Vector3: return Vector3((i - 2.5) * 0.19 / 6.0, 0.0127, (j - 2.5) * 0.19 / 6.0)
	for p: Array in [[1, 0, 8], [3, 0, 33], [5, 0, 12], [0, 1, 50], [4, 1, 22], [3, 2, 5]]:
		var g := _group(bd, at.call(p[0], p[1]), Vector3(0, float(p[2]), 0))
		TP._part(g, bolt, _iron(), Vector3.ZERO)
		TP._part(g, shank, _iron(), Vector3.ZERO)
	for p: Array in [[0, 5, 10], [2, 5, 41], [4, 5, 25], [1, 4, 3], [5, 4, 50], [4, 3, 18]]:
		TP._part(bd, nut, _brass(), at.call(p[0], p[1]), Vector3(0, float(p[2]), 0))
	TP._part(bd, nut, _brass(), (at.call(4, 3) as Vector3) + Vector3(0.0006, 0.0102, 0), Vector3(0, 41, 0))  # a king
	TP._part(b, _lathe([[0.0112, 0], [0.0125, 0.0012], [0.0125, 0.0078], [0.0112, 0.009], [0, 0.009]], 6, true), _iron(), Vector3(0.145, 0, 0.06), Vector3(0, 20, 0))  # one taken
	TP._part(b, nut, _brass(), Vector3(0.128, 0.0, 0.088), Vector3(0, 5, 0))


## A tally slate. The loads are counted down it in fives; then the counting stops and there is a sun.
static func _last_slate(b: Node3D) -> void:
	TP._part(b, _blob(Vector3(0.09, 0.075, 0.055), 17, 0.22, true), _rock(), Vector3(0.02, 0.062, -0.075))
	var s := _group(b, Vector3(0, 0.003, 0.028), Vector3(-19, 0, 0))
	var pic: Texture2D = _picture("slate", 192, 256, Color(0.15, 0.165, 0.18), func(img: Image) -> void:
		var chalk := Color(0.85, 0.86, 0.83)
		_ink(img, [Vector2(40, 200), Vector2(150, 120)], 60.0, Color(0.5, 0.52, 0.52), 0.1)  # rubbed out
		for r: int in 3:
			for g: int in 4:
				if r == 2 and g > 1:
					continue
				var o := Vector2(18 + g * 42, 18 + r * 32 + (g % 2) * 2)
				for k: int in 4:
					_ink(img, [o + Vector2(k * 7, 0), o + Vector2(k * 7 + 1.5, 21)], 2.6, chalk, 0.85)
				_ink(img, [o + Vector2(-5, 18), o + Vector2(28, 3)], 2.6, chalk, 0.85)
		var c := Vector2(98, 180)
		var ring: Array = []
		for k: int in 25:
			var a: float = TAU * k / 24.0
			ring.append(c + Vector2(cos(a), sin(a)) * (27.0 + sin(a * 2.0) * 1.8))
		_ink(img, ring, 4.2, Color(0.93, 0.76, 0.38), 0.95)
		for k: int in 11:
			var a: float = TAU * k / 11.0 + 0.1
			_ink(img, [c + Vector2(cos(a), sin(a)) * 37.0, c + Vector2(cos(a + 0.05), sin(a + 0.05)) * (52.0 + (k % 3) * 5.0)], 4.0, Color(0.93, 0.76, 0.38), 0.9))
	TP._part(s, _block(0.186, 0.236, 0.007, 0.003, 0.001), _grimy(Color(0.15, 0.165, 0.18), 0.8), Vector3(0, 0.137, 0))
	var q := QuadMesh.new()
	q.size = Vector2(0.176, 0.234)
	TP._part(s, q, _printed(pic, 0.9), Vector3(0, 0.137, 0.0039))
	for x: float in [-0.096, 0.096]:
		TP._part(s, _block(0.022, 0.274, 0.017, 0.004, 0.003), _wood(PINE, true), Vector3(x, 0.137, 0))
	for y: float in [0.013, 0.261]:
		TP._part(s, _block(0.208, 0.022, 0.0155, 0.003, 0.003), _wood(PINE), Vector3(0, y, 0))
		for x: float in [-0.096, 0.096]:
			for k: float in [-0.005, 0.005]:
				TP._part(s, _lathe([[0.0024, 0], [0.002, 0.0009], [0, 0.0012]], 8), _brass(), Vector3(x + k, y + k * 0.7, 0.0085), Vector3(90, 0, 0))
	# The chalk on its string.
	TP._part(s, _tube([Vector3(0.096, 0.262, 0.009), Vector3(0.099, 0.23, 0.0135), Vector3(0.104, 0.15, 0.013), Vector3(0.112, 0.08, 0.014), Vector3(0.118, 0.03, 0.022)], 0.0013, 5, 4), _cloth(CREAM), Vector3.ZERO)
	TP._part(b, _tube([Vector3(0.118, 0.03, 0.042), Vector3(0.121, 0.012, 0.056), Vector3(0.11, 0.0065, 0.07), Vector3(0.095, 0.0075, 0.078)], 0.0013, 5, 4), _cloth(CREAM), Vector3.ZERO)
	TP._part(b, _lathe([[0, 0], [0.006, 0.0006], [0.0072, 0.003], [0.0068, 0.034], [0.0045, 0.0385], [0, 0.04]], 14), _grimy(Color(0.93, 0.92, 0.88), 0.95), Vector3(0.1, 0.0072, 0.077), Vector3(0, 12, 90))
	TP._part(b, _lathe([[0, 0], [0.006, 0.0006], [0.0072, 0.003], [0.007, 0.014], [0.003, 0.017], [0, 0.0175]], 12), _grimy(Color(0.90, 0.72, 0.35), 0.95), Vector3(-0.03, 0.0072, 0.075), Vector3(0, -40, 90))


# --- Shared pieces -------------------------------------------------------------------------------

static func _group(parent: Node3D, pos: Vector3, rot_deg: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = rot_deg
	parent.add_child(n)
	return n


## A sawn block of lake ice standing on the ground: clear edges, a milky middle, a few cracks.
static func _ice_block(b: Node3D, size: Vector3, pos: Vector3, yaw: float) -> void:
	var g := _group(b, pos, Vector3(0, yaw, 0))
	_haze(g, Vector3(0, size.y * 0.47, 0), Vector2(size.x * 0.82, size.y * 0.95), "milk", [Color(0.78, 0.88, 0.92, 0.55), Color(0.72, 0.84, 0.90, 0.36), Color(0.7, 0.84, 0.9, 0.0)])
	for c: Array in [[Vector3(0.24, 0.62, 0.2), Vector3(15, 35, 30)], [Vector3(-0.26, 0.4, 0.22), Vector3(-25, -30, 70)], [Vector3(-0.1, 0.72, -0.1), Vector3(70, 20, 10)]]:
		var s: float = size.y * 0.24
		TP._part(g, _slab([[-s, -s * 0.3], [-s * 0.2, -s * 0.6], [s * 0.8, -s * 0.2], [s, s * 0.3], [s * 0.1, s * 0.7], [-s * 0.7, s * 0.4]], 0.0006, 0.0001), _clear(Color(0.80, 0.90, 0.95, 0.32), 0.08, 4), (c[0] as Vector3) * size, c[1])
	TP._part(g, _block(size.x, size.z, size.y, 0.008, 0.006), _clear(ICE, 0.1, 2), Vector3(0, size.y * 0.5, 0), Vector3(-90, 0, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## A lumpy ball (ice, frost, a rock). hard = broken faces instead of a soft skin.
static func _blob(size: Vector3, seed_: int, rough: float, hard: bool = false) -> Mesh:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = 0.9
	var rows: Array = []
	var rings: int = 9 if hard else 12
	var sides: int = 11 if hard else 18
	for j: int in rings + 1:
		var row := PackedVector3Array()
		var t: float = PI * j / rings
		for i: int in sides + 1:
			var a: float = TAU * (i % sides) / sides
			var d := Vector3(sin(t) * sin(a), -cos(t), sin(t) * cos(a))
			row.append(d * size * (1.0 + n.get_noise_3dv(d * 1.4) * rough * 2.2))
		rows.append(row)
	if hard:
		for row: PackedVector3Array in rows:
			for i: int in row.size():
				row[i].y = maxf(row[i].y, -0.062)
	return _skin(rows, hard)


static func _fold(p: Node3D, tri: Array, pic: Texture2D) -> void:
	var n: Vector3 = ((tri[1] as Vector3) - tri[0]).cross((tri[2] as Vector3) - tri[0]).normalized()
	var m: Material = _printed(pic, 0.9, true) if pic else _sheet_paper()
	TP._part(p, _solid(PackedVector3Array(tri), PackedVector3Array([n, n, n]), PackedVector2Array([Vector2(0.1, 0), Vector2(0, 1), Vector2(1, 1)]), PackedInt32Array([0, 1, 2])), m, Vector3.ZERO)


static func _stamp(img: Image, at: Vector2, r: float) -> void:
	var ring: Array = []
	for k: int in 21:
		ring.append(at + Vector2(cos(TAU * k / 20.0), sin(TAU * k / 20.0)) * r)
	_ink(img, ring, 3.2, RED_INK, 0.85)
	_ink(img, [at + Vector2(-r * 0.5, r * 0.3), at + Vector2(-r * 0.5, -r * 0.1), at + Vector2(0, -r * 0.5), at + Vector2(r * 0.5, -r * 0.1), at + Vector2(r * 0.5, r * 0.3), at + Vector2(-r * 0.5, r * 0.3)], 3.0, RED_INK, 0.85)


# --- Materials -----------------------------------------------------------------------------------

static func _keep(key: String, make: Callable) -> Variant:
	if not _made.has(key):
		_made[key] = make.call()
	return _made[key]


## Soft blotches and specks, light grey to white: laid over a plain colour it stops looking new.
static func _wear_map(freq: float = 0.035, low: float = 0.62, sx: int = 128, sy: int = 128, seed_: int = 3) -> Texture2D:
	return _keep("wear_%.3f_%.2f_%d_%d" % [freq, low, sx, sy], func() -> Texture2D:
		var n := FastNoiseLite.new()
		n.seed = seed_
		n.frequency = freq
		n.fractal_octaves = 5
		var img: Image = n.get_seamless_image(sx, sy)
		img.convert(Image.FORMAT_RGB8)
		img.resize(128, 128, Image.INTERPOLATE_CUBIC)
		var data: PackedByteArray = img.get_data()
		for i: int in data.size():
			data[i] = int(255.0 * lerpf(low, 1.0, smoothstep(0.2, 0.75, data[i] / 255.0)))
		img = Image.create_from_data(128, 128, false, Image.FORMAT_RGB8, data)
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img))


static func _wood_map(upright: bool = false) -> Texture2D:
	return _wear_map(0.22, 0.52, 128, 8) if upright else _wear_map(0.22, 0.52, 8, 128)


static func _worn(key: String, col: Color, rough: float, metal: float, map: Texture2D, scale: float) -> StandardMaterial3D:
	return _keep("m_%s_%s_%.2f" % [key, col.to_html(), rough], func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.albedo_texture = map
		m.roughness = rough
		m.metallic = metal
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
		return m)


static func _brass() -> Material:
	return _worn("brass", Color(0.74, 0.56, 0.30), 0.36, 0.75, _wear_map(0.05, 0.66), 8.0)


static func _steel() -> Material:
	return _worn("steel", Color(0.70, 0.71, 0.71), 0.36, 0.7, _wear_map(0.05, 0.76), 9.0)


static func _iron() -> Material:
	return _worn("iron", Color(0.33, 0.31, 0.30), 0.55, 0.55, _wear_map(0.05, 0.66), 9.0)


static func _cast() -> Material:
	return _worn("cast", Color(0.50, 0.51, 0.50), 0.55, 0.5, _wear_map(0.05, 0.76), 8.0)


static func _wood(col: Color, upright: bool = false) -> Material:
	return _worn("woody" if upright else "woodx", col.lightened(0.12), 0.68, 0.0, _wood_map(upright), 7.0)


static func _painted_wood(col: Color) -> Material:
	return _worn("pwood", col, 0.5, 0.0, _wear_map(0.05, 0.6), 14.0)


static func _grimy(col: Color, rough: float) -> Material:
	return _worn("grimy", col, rough, 0.0, _wear_map(0.05, 0.6), 9.0)


static func _cork() -> Material:
	return _worn("cork", Color(0.72, 0.52, 0.33), 0.92, 0.0, _wear_map(0.16, 0.4), 16.0)


static func _cloth(col: Color) -> Material:
	return _worn("cloth", col, 0.96, 0.0, _wear_map(0.2, 0.6), 22.0)


static func _grounds() -> Material:
	return _worn("grounds", Color(0.24, 0.13, 0.07), 0.95, 0.0, _wear_map(0.3, 0.3), 24.0)


static func _toast() -> Material:
	return _worn("toast", Color(0.50, 0.26, 0.10), 0.9, 0.0, _wear_map(0.08, 0.5), 14.0)


static func _crumb() -> Material:
	return _worn("crumb", Color(0.80, 0.56, 0.29), 0.95, 0.0, _wear_map(0.09, 0.42), 14.0)


static func _rock() -> Material:
	return _worn("rock", Color(0.42, 0.46, 0.50), 0.92, 0.0, _wear_map(0.06, 0.4), 6.0)


static func _frost() -> Material:
	return _worn("frost", Color(0.62, 0.71, 0.76), 0.8, 0.0, _wear_map(0.1, 0.6), 12.0)


static func _gloss(col: Color, rough: float) -> Material:
	return _worn("gloss", col, rough, 0.0, _wear_map(0.03, 0.78), 8.0)


static func _sheet_paper() -> Material:
	return _keep("sheet_paper", func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = PAPER.lightened(0.05)
		m.roughness = 0.92
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)


static func _clear(col: Color, rough: float = 0.08, late: int = 0) -> Material:
	return _keep("clear_%s_%.2f_%d" % [col.to_html(), rough, late], func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = rough
		m.metallic_specular = 0.8
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.render_priority = late
		if late == 2:  # ice: its edges catch the sky
			m.rim_enabled = true
			m.rim = 0.7
			m.rim_tint = 0.3
		return m)


## A soft glow or cloud inside clear ice: always faces the eye, fades from `cols` middle to edge.
static func _haze(b: Node3D, pos: Vector3, size: Vector2, key: String, cols: Array) -> void:
	var m: Material = _keep("haze_" + key, func() -> StandardMaterial3D:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y: int in 64:
			for x: int in 64:
				var t: float = minf(Vector2(x - 31.5, y - 31.5).length() / 32.0, 1.0) * (cols.size() - 1)
				var i: int = mini(int(t), cols.size() - 2)
				img.set_pixel(x, y, (cols[i] as Color).lerp(cols[i + 1], smoothstep(0.0, 1.0, t - i)))
		var k := StandardMaterial3D.new()
		k.albedo_texture = ImageTexture.create_from_image(img)
		k.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		k.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		k.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		k.billboard_keep_scale = true
		k.render_priority = 3
		return k)
	var q := QuadMesh.new()
	q.size = size
	TP._part(b, q, m, pos).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _printed(pic: Texture2D, rough: float, both_sides: bool = false) -> Material:
	return _keep("printed_%d_%s" % [pic.get_instance_id(), both_sides], func() -> StandardMaterial3D:
		var m := StandardMaterial3D.new()
		m.albedo_texture = pic
		m.roughness = rough
		if both_sides:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		return m)


## Twisted cord: slanted strands, `turns` of them along its length.
static func _cord(col: Color, turns: int) -> Material:
	return _keep("cord_%s_%d" % [col.to_html(), turns], func() -> StandardMaterial3D:
		var tex: Texture2D = _keep("cord_map", func() -> Texture2D:
			var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
			for y: int in 32:
				for x: int in 32:
					var v: float = lerpf(0.45, 1.0, pow(absf(sin(PI * (x + y) / 16.0)), 0.7))
					img.set_pixel(x, y, Color(v, v, v))
			img.generate_mipmaps()
			return ImageTexture.create_from_image(img))
		var m := StandardMaterial3D.new()
		m.albedo_color = col.lightened(0.1)
		m.albedo_texture = tex
		m.roughness = 0.95
		m.uv1_scale = Vector3(1, turns, 1)
		return m)


## Knitted wool, `cols` stitches round and `rows` up; col(i, j) is the colour of a stitch (0 = the start).
static func _knit(key: String, cols: int, rows: int, col: Callable) -> Material:
	return _keep("knit_" + key, func() -> StandardMaterial3D:
		const S: int = 12
		var tiles: Dictionary = {}
		var high := Image.create(S, S, false, Image.FORMAT_RGB8)
		for y: int in S:
			for x: int in S:
				high.set_pixel(x, y, Color.WHITE * _stitch(x, y, S))
		var img := Image.create(cols * S, rows * S, false, Image.FORMAT_RGB8)
		var bump := Image.create(cols * S, rows * S, false, Image.FORMAT_RGB8)
		for j: int in rows:
			for i: int in cols:
				var c: Color = col.call(i, j)
				if not tiles.has(c):
					var t := Image.create(S, S, false, Image.FORMAT_RGB8)
					for y: int in S:
						for x: int in S:
							t.set_pixel(x, y, c * lerpf(0.38, 1.12, _stitch(x, y, S)))
					tiles[c] = t
				var to := Vector2i(i * S, (rows - 1 - j) * S)
				img.blit_rect(tiles[c], Rect2i(0, 0, S, S), to)
				bump.blit_rect(high, Rect2i(0, 0, S, S), to)
		bump.bump_map_to_normal_map(3.0)
		img.generate_mipmaps()
		bump.generate_mipmaps()
		var m := StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.normal_enabled = true
		m.normal_texture = ImageTexture.create_from_image(bump)
		m.normal_scale = 0.8
		m.roughness = 0.97
		m.metallic_specular = 0.2
		return m)


## How high the yarn stands at a point of one V-shaped stitch, 0 to 1.
static func _stitch(x: int, y: int, size: int) -> float:
	var u: float = (x + 0.5) / size
	var v: float = (y + 0.5) / size
	var side: float = absf(u - 0.5)
	var across: float = 1.0 - pow(absf(side - 0.25) / 0.25, 2.2)
	var along: float = absf(sin(PI * fposmod(v + side * 1.1, 1.0)))
	return clampf(across, 0.0, 1.0) * lerpf(0.35, 1.0, along)


static func _picture(key: String, w: int, h: int, ground: Color, draw: Callable) -> Texture2D:
	return _keep("pic_" + key, func() -> Texture2D:
		var img := Image.create(w, h, false, Image.FORMAT_RGB8)
		img.fill(ground)
		draw.call(img)
		var n := FastNoiseLite.new()  # handled paper, not a clean print
		n.seed = w + h
		n.frequency = 0.02
		n.fractal_octaves = 4
		var spots: Image = n.get_image(w, h)
		spots.convert(Image.FORMAT_RGB8)
		var a: PackedByteArray = img.get_data()
		var s: PackedByteArray = spots.get_data()
		for i: int in a.size():
			a[i] = int(a[i] * (0.76 + 0.24 * minf(1.0, s[i] / 150.0)))
		img = Image.create_from_data(w, h, false, Image.FORMAT_RGB8, a)
		img.generate_mipmaps()
		return ImageTexture.create_from_image(img))


## Draws a line of the given width through pts (pixels). One point twice makes a dot.
static func _ink(img: Image, pts: Array, width: float, col: Color, strength: float = 1.0) -> void:
	var r: float = width * 0.5
	for k: int in pts.size() - 1:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var lo := Vector2i((a.min(b) - Vector2.ONE * (r + 1.0)).floor()).max(Vector2i.ZERO)
		var hi := Vector2i((a.max(b) + Vector2.ONE * (r + 1.0)).ceil()).min(img.get_size() - Vector2i.ONE)
		for y: int in range(lo.y, hi.y + 1):
			for x: int in range(lo.x, hi.x + 1):
				var p := Vector2(x + 0.5, y + 0.5)
				var d: float = p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))
				if d < r + 0.5:
					img.set_pixel(x, y, img.get_pixel(x, y).lerp(col, clampf(r + 0.5 - d, 0.0, 1.0) * strength))


## A part in the game's worn paint. The shader's chips are made for things of a few metres, so the
## mesh is built five times larger and the node shrinks it back.
static func _painted(parent: Node3D, m: Mesh, col: Color, coverage: float, rust: float, seed_: float, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, on_wood: Texture2D = null) -> MeshInstance3D:
	const BIG: float = 5.0
	var st := SurfaceTool.new()
	st.append_from(m, 0, Transform3D(Basis.from_scale(Vector3.ONE * BIG)))
	var key: String = "paint_%s_%.2f_%.2f_%.1f_%s" % [col.to_html(), coverage, rust, seed_, on_wood != null]
	var paint: ShaderMaterial = _keep(key, func() -> ShaderMaterial:
		var p: ShaderMaterial = Mats.worn_paint(col, coverage, rust, seed_, 0.25)
		p.set_shader_parameter("dust", 0.1)
		p.set_shader_parameter("grime_height", 0.3)
		if on_wood:
			for t: String in ["metal_alb", "rust_alb"]:
				p.set_shader_parameter(t, _keep("bare_wood", _bare_wood))
			p.set_shader_parameter("metallic_bare", 0.0)
		return p)
	var mi := TP._part(parent, st.commit(), paint, pos, rot_deg)
	mi.scale = Vector3.ONE / BIG
	return mi


static func _bare_wood() -> Texture2D:
	var img: Image = _wood_map(true).get_image()
	img.clear_mipmaps()
	var d: PackedByteArray = img.get_data()
	for i: int in range(0, d.size(), 3):
		d[i] = int(d[i] * 0.60)
		d[i + 1] = int(d[i + 1] * 0.45)
		d[i + 2] = int(d[i + 2] * 0.31)
	img = Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGB8, d)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


# --- Shapes --------------------------------------------------------------------------------------

## A mesh from points, normals and triangles; every triangle is turned to face its normals.
static func _solid(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array) -> ArrayMesh:
	var out := PackedInt32Array()
	for t: int in range(0, idx.size(), 3):
		var a: int = idx[t]
		var b: int = idx[t + 1]
		var c: int = idx[t + 2]
		var f: Vector3 = (v[b] - v[a]).cross(v[c] - v[a])
		if f.length_squared() < 1e-18:
			continue
		if f.dot(n[a] + n[b] + n[c]) > 0.0:
			out.append_array([a, c, b])
		else:
			out.append_array([a, b, c])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = out
	var raw := ArrayMesh.new()
	raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var st := SurfaceTool.new()
	st.create_from(raw, 0)
	st.generate_tangents()
	return st.commit()


## Turns a profile [[radius, y], ...] (from the bottom, up the outside) round the y axis. Corners
## sharper than 40 degrees stay sharp. flat = plain faces round it (a hex nut).
static func _lathe(profile: Array, seg: int = 24, flat: bool = false) -> ArrayMesh:
	var p := PackedVector2Array()
	for q: Array in profile:
		p.append(Vector2(q[0], q[1]))
	var dirs := PackedVector2Array()
	var far: float = 0.0
	var at := PackedFloat32Array([0.0])
	for k: int in p.size() - 1:
		var d: Vector2 = p[k + 1] - p[k]
		dirs.append(Vector2(d.y, -d.x).normalized())
		far += d.length()
		at.append(far)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for k: int in p.size() - 1:
		var n0: Vector2 = dirs[k]
		var n1: Vector2 = dirs[k]
		if k > 0 and dirs[k - 1].dot(dirs[k]) > 0.766:
			n0 = (dirs[k - 1] + dirs[k]).normalized()
		if k < dirs.size() - 1 and dirs[k + 1].dot(dirs[k]) > 0.766:
			n1 = (dirs[k + 1] + dirs[k]).normalized()
		for i: int in seg:
			var a0: float = TAU * i / seg
			var a1: float = TAU * (i + 1) / seg
			var base: int = v.size()
			for c: Array in [[a0, p[k], n0, at[k]], [a1, p[k], n0, at[k]], [a1, p[k + 1], n1, at[k + 1]], [a0, p[k + 1], n1, at[k + 1]]]:
				var a: float = c[0]
				var q: Vector2 = c[1]
				var m: Vector2 = c[2]
				var na: float = (a0 + a1) * 0.5 if flat else a
				v.append(Vector3(sin(a) * q.x, q.y, cos(a) * q.x))
				n.append(Vector3(sin(na) * m.x, m.y, cos(na) * m.x))
				uv.append(Vector2(a / TAU, 1.0 - float(c[3]) / far))
			idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	return _solid(v, n, uv, idx)


## A skin over rows of points (each row closed: its last point is its first). hard = flat faces.
static func _skin(rows: Array, hard: bool = false) -> ArrayMesh:
	var w: int = (rows[0] as PackedVector3Array).size()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var mids := PackedVector3Array()
	var far: float = 0.0
	var at := PackedFloat32Array()
	for j: int in rows.size():
		var mid := Vector3.ZERO
		for i: int in w - 1:
			mid += rows[j][i]
		mids.append(mid / (w - 1))
		if j > 0:
			far += (rows[j][0] as Vector3).distance_to(rows[j - 1][0])
		at.append(far)
	var face := func(j: int, i: int) -> Vector3:
		return ((rows[j + 1][i + 1] as Vector3) - rows[j][i]).cross((rows[j + 1][i] as Vector3) - rows[j][i + 1])
	var sum: float = 0.0
	for j: int in rows.size() - 1:
		for i: int in w - 1:
			sum += (face.call(j, i) as Vector3).dot((rows[j][i] as Vector3) + rows[j + 1][i + 1] - mids[j] - mids[j + 1])
	var out: float = signf(sum)
	if hard:
		for j: int in rows.size() - 1:
			for i: int in w - 1:
				for t: Array in [[[j, i], [j, i + 1], [j + 1, i + 1]], [[j, i], [j + 1, i + 1], [j + 1, i]]]:
					var a: Vector3 = rows[t[0][0]][t[0][1]]
					var b: Vector3 = rows[t[1][0]][t[1][1]]
					var c: Vector3 = rows[t[2][0]][t[2][1]]
					var f: Vector3 = (b - a).cross(c - a).normalized()
					if f.dot((a + b + c) / 3.0) < 0.0:
						f = -f
					for q: Vector3 in [a, b, c]:
						idx.append(v.size())
						v.append(q)
						n.append(f)
						uv.append(Vector2(q.x, q.y))
		return _solid(v, n, uv, idx)
	for j: int in rows.size():
		for i: int in w:
			var s := Vector3.ZERO
			for jj: int in [j - 1, j]:
				for ii: int in [i - 1, i]:
					if jj >= 0 and jj < rows.size() - 1:
						s += (face.call(jj, posmod(ii, w - 1)) as Vector3)
			v.append(rows[j][i])
			n.append((s * out).normalized() if s.length_squared() > 1e-20 else Vector3.UP)
			uv.append(Vector2(i / float(w - 1), 1.0 - at[j] / far))
	for j: int in rows.size() - 1:
		for i: int in w - 1:
			var a: int = j * w + i
			idx.append_array([a, a + 1, a + w + 1, a, a + w + 1, a + w])
	return _solid(v, n, uv, idx)


static func _curve(pts: Array, steps: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k: int in pts.size() - 1:
		var a: Vector3 = pts[maxi(k - 1, 0)]
		var d: Vector3 = pts[mini(k + 2, pts.size() - 1)]
		for s: int in steps:
			out.append((pts[k] as Vector3).cubic_interpolate(pts[k + 1], a, d, s / float(steps)))
	out.append(pts[-1])
	return out


## A tube through pts, smoothed. radius: one number, or one number / Vector2 (across, deep) a point.
static func _tube(pts: Array, radius: Variant, sides: int = 8, steps: int = 4) -> ArrayMesh:
	var line: PackedVector3Array = _curve(pts, steps)
	var rows: Array = []
	var first: Vector3 = (line[1] - line[0]).normalized()
	var x: Vector3 = Vector3.RIGHT if absf(first.x) < 0.9 else Vector3.FORWARD
	for k: int in line.size():
		var dir: Vector3 = (line[mini(k + 1, line.size() - 1)] - line[maxi(k - 1, 0)]).normalized()
		x = (x - dir * x.dot(dir)).normalized()
		var y: Vector3 = dir.cross(x)
		var r := Vector2.ONE
		if radius is Array:
			var t: float = k / float(steps)
			var i: int = mini(int(t), (radius as Array).size() - 1)
			r = _r2(radius[i]).lerp(_r2(radius[mini(i + 1, (radius as Array).size() - 1)]), t - i)
		else:
			r = _r2(radius)
		var row := PackedVector3Array()
		for i: int in sides + 1:
			var a: float = TAU * (i % sides) / sides
			row.append(line[k] + x * cos(a) * r.x + y * sin(a) * r.y)
		if k == 0:
			rows.append(_ring_at(line[0], sides))
		rows.append(row)
		if k == line.size() - 1:
			rows.append(_ring_at(line[k], sides))
	return _skin(rows)


static func _ring_at(p: Vector3, sides: int) -> PackedVector3Array:
	var row := PackedVector3Array()
	row.resize(sides + 1)
	row.fill(p)
	return row


static func _r2(r: Variant) -> Vector2:
	return r if r is Vector2 else Vector2.ONE * float(r)


## Cuts an outline [[x, y], ...] out of a sheet `depth` thick, the edges broken by `bevel`. Front +z.
static func _slab(outline: Array, depth: float, bevel: float) -> ArrayMesh:
	var p := PackedVector2Array()
	for q: Array in outline:
		p.append(Vector2(q[0], q[1]))
	var area: float = 0.0
	for i: int in p.size():
		area += p[i].cross(p[(i + 1) % p.size()])
	if area < 0.0:
		p.reverse()
	var c: int = p.size()
	var nrm := PackedVector2Array()
	for i: int in c:
		var d: Vector2 = p[(i + 1) % c] - p[i]
		nrm.append(Vector2(d.y, -d.x).normalized())
	var inset := PackedVector2Array()
	for i: int in c:
		var a: Vector2 = nrm[posmod(i - 1, c)]
		var b: Vector2 = nrm[i]
		inset.append(p[i] - (a + b) / maxf(1.0 + a.dot(b), 0.35) * bevel)
	var lo := p[0]
	var hi := p[0]
	for q: Vector2 in p:
		lo = lo.min(q)
		hi = hi.max(q)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var h: float = depth * 0.5
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(inset)
	for s: float in [1.0, -1.0]:
		var base: int = v.size()
		for q: Vector2 in inset:
			v.append(Vector3(q.x, q.y, h * s))
			n.append(Vector3(0, 0, s))
			uv.append(Vector2((q.x - lo.x) / (hi.x - lo.x), 1.0 - (q.y - lo.y) / (hi.y - lo.y)))
		for t: int in tris:
			idx.append(base + t)
	for i: int in c:
		var j: int = (i + 1) % c
		var before: Vector2 = nrm[posmod(i - 1, c)]
		var after: Vector2 = nrm[j]
		var n0: Vector2 = (before + nrm[i]).normalized() if before.dot(nrm[i]) > 0.8 else nrm[i]
		var n1: Vector2 = (after + nrm[i]).normalized() if after.dot(nrm[i]) > 0.8 else nrm[i]
		for band: Array in [[inset, h, p, h - bevel, 0.7], [p, h - bevel, p, bevel - h, 0.0], [p, bevel - h, inset, -h, -0.7]]:
			var base: int = v.size()
			var z: float = band[4]
			for k: Array in [[band[0], i, band[1], n0], [band[0], j, band[1], n1], [band[2], j, band[3], n1], [band[2], i, band[3], n0]]:
				var q: Vector2 = (k[0] as PackedVector2Array)[k[1]]
				var m: Vector2 = k[3]
				v.append(Vector3(q.x, q.y, k[2]))
				n.append(Vector3(m.x, m.y, z).normalized())
				uv.append(Vector2((q.x - lo.x) / (hi.x - lo.x), 1.0 - (q.y - lo.y) / (hi.y - lo.y)))
			idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	return _solid(v, n, uv, idx)


## A plank or plate, w by h and `depth` thick, its corners rounded by r.
static func _block(w: float, h: float, depth: float, r: float, bevel: float) -> ArrayMesh:
	r = maxf(r, bevel * 1.3)
	var out: Array = []
	for q: int in 4:
		var c := Vector2((w * 0.5 - r) * (1.0 if q in [0, 3] else -1.0), (h * 0.5 - r) * (1.0 if q < 2 else -1.0))
		for k: int in 4:
			var a: float = PI * 0.5 * (q + k / 3.0)
			out.append([c.x + cos(a) * r, c.y + sin(a) * r])
	return _slab(out, depth, bevel)


## A strip of paper `width` wide (along x) that follows a path of (z, y) points; needs a two-sided material.
static func _strip(path: Array, width: float, steps: int) -> ArrayMesh:
	var line: PackedVector3Array = _curve(path.map(func(p: Vector2) -> Vector3: return Vector3(0, p.y, p.x)), steps)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var c: int = line.size()
	for k: int in c:
		var d: Vector3 = (line[mini(k + 1, c - 1)] - line[maxi(k - 1, 0)]).normalized()
		for s: float in [-0.5, 0.5]:
			v.append(line[k] + Vector3(s * width, 0, 0))
			n.append(d.cross(Vector3.RIGHT))
			uv.append(Vector2(s + 0.5, k / float(c - 1)))
		if k > 0:
			var b: int = k * 2
			idx.append_array([b - 2, b - 1, b + 1, b - 2, b + 1, b])
	return _solid(v, n, uv, idx)


## Pushes a dent into a mesh at `at`.
static func _dent(m: ArrayMesh, at: Vector3, reach: float, deep: float) -> ArrayMesh:
	var arr: Array = m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	for i: int in v.size():
		var d: Vector3 = v[i] - at
		var t: float = d.length() / reach
		if t >= 1.0:
			continue
		var side: Vector3 = d.slide(n[i])
		var f: float = 1.0 - t * t
		v[i] -= n[i] * deep * f * f
		n[i] = (n[i] - side * (deep * 4.0 / (reach * reach) * f)).normalized()
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


## Lays a picture flat across a round face seen from above.
static func _flat_uv(m: ArrayMesh, r: float) -> ArrayMesh:
	var arr: Array = m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	for i: int in v.size():
		uv[i] = Vector2(0.5 + v[i].x / (2.0 * r), 0.5 + v[i].z / (2.0 * r))
	arr[Mesh.ARRAY_TEX_UV] = uv
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out

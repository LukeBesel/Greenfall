extends RefCounted
## The hats Lumi wins in the races and the yard games (data/races.json, data/yard_games.json, data/style_parts.json "head"), worn in the Locker's
## Head slot. Each sits on "head_top", looking along -Z like he does; y 0 is the top of his head.

const SIZE: float = 1.2
const TIN: String = "pad:#a9b3b7"
const NAVY := "pad:#24405e"
const CREAM := "pad:#f1e8d2"
const STRAW := "wood:#d8b56a"
const RED := "pad:#c8452f"
const LEATHER := "pad:#6b4128"
const KNIT := "pad:#2f8f9d"
const YELLOW := "paint:#eab13a"
const BRASS := "paint:#c4933a"


static func has(kind: String) -> bool:
	return kind.begins_with("hat_")


static func build(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "lumi_" + kind
	var b := KitMesh.Builder.new(6300 + absi(kind.hash() % 90), {}, "restored")
	match kind:
		"hat_captain": _captain(b)
		"hat_goggles": _goggles(b)
		"hat_straw": _straw(b)
		"hat_bobble": _bobble(b)
		"hat_hard": _hard(b)
		"hat_bucket": _bucket(b)
		"hat_propeller": _propeller(b)
		"hat_feelers": _feelers(b)
		"hat_gull": _gull(b)
		"hat_earmuffs": _earmuffs(b)
		"hat_bale": _bale(b)
	var m: MeshInstance3D = KitMesh.instance(b, "restored", true)
	m.layers = 1 | PatchModel.HERO_LAYER
	m.scale = Vector3.ONE * SIZE
	if kind == "hat_hard":
		m.position.y = 0.035
	root.add_child(m)
	return root


static func _turned(b: KitMesh.Builder, key: String, profile: Array, t: Transform3D = Transform3D.IDENTITY, sides: int = 28) -> void:
	var p := PackedVector3Array()
	for v: Vector2 in profile:
		p.append(Vector3(v.x, v.y, 0.3))
	b.add(key, KitMesh.lathe(p, sides), t)


## A flat piece bent round the head: a cap's peak. From `r0` to `r1`, over the angles a0 to a1.
static func _peak(b: KitMesh.Builder, key: String, r0: float, r1: float, y: float, dip: float, wide: float) -> void:
	for i: int in 11:
		var a: float = lerpf(-wide, wide, i / 10.0)
		var k: float = cos(a / wide * PI * 0.5)
		var out: float = lerpf(r0, r1, sqrt(maxf(k, 0.0)))
		var mid: float = (r0 + out) * 0.5
		var t := Transform3D(Basis(Vector3.UP, -a), Vector3.ZERO) * KitMesh.xf(Vector3(0, y - dip * 0.5, -mid), Vector3(rad_to_deg(-atan2(dip, r1 - r0)), 0, 0))
		b.box(key, Vector3(wide * out * 0.24, 0.012, maxf(out - r0, 0.01) + 0.02), t, 0.004)


static func _captain(b: KitMesh.Builder) -> void:
	var tilt := KitMesh.xf(Vector3(0, -0.02, 0.0), Vector3(4, 0, -4))
	_turned(b, NAVY, [Vector2(0.158, -0.035), Vector2(0.162, 0.0), Vector2(0.162, 0.045), Vector2(0.155, 0.05)], tilt)
	_turned(b, CREAM, [Vector2(0.158, 0.045), Vector2(0.2, 0.075), Vector2(0.215, 0.1), Vector2(0.205, 0.122), Vector2(0.15, 0.138), Vector2(0.0, 0.142)], tilt)
	_turned(b, BRASS, [Vector2(0.163, -0.002), Vector2(0.168, 0.002), Vector2(0.168, 0.012), Vector2(0.163, 0.016)], tilt)
	_peak(b, "pad:#1b2733", 0.14, 0.255, -0.02, 0.045, 1.05)
	# The badge: a small anchor.
	b.rod(BRASS, Vector3(0, 0.03, -0.172), Vector3(0, 0.092, -0.196), 0.007, 6)
	b.rod(BRASS, Vector3(-0.022, 0.078, -0.192), Vector3(0.022, 0.078, -0.192), 0.006, 6)
	for s: float in [-1.0, 1.0]:
		b.rod(BRASS, Vector3(0, 0.03, -0.174), Vector3(s * 0.03, 0.048, -0.176), 0.006, 6)


static func _goggles(b: KitMesh.Builder) -> void:
	_turned(b, LEATHER, [Vector2(0.0, 0.05), Vector2(0.07, 0.043), Vector2(0.13, 0.016), Vector2(0.172, -0.035), Vector2(0.186, -0.075), Vector2(0.18, -0.08)])
	b.box("pad:#3a2a20", Vector3(0.016, 0.012, 0.3), KitMesh.xf(Vector3(0, 0.043, 0.0)), 0.004)
	for s: float in [-1.0, 1.0]:  # two lenses pushed up on the brow
		var t := KitMesh.xf(Vector3(s * 0.062, 0.022, -0.158), Vector3(-62, s * -14.0, 0))
		b.cyl(BRASS, 0.055, 0.034, t, 0.01, 20)
		b.cyl("glass", 0.043, 0.012, t * KitMesh.xf(Vector3(0, 0.026, 0)), 0.004, 18)
		b.rod("pad:#3a2a20", Vector3(s * 0.112, 0.012, -0.14), Vector3(s * 0.182, -0.028, 0.0), 0.011, 6)
	b.rod(BRASS, Vector3(-0.02, 0.028, -0.168), Vector3(0.02, 0.028, -0.168), 0.009, 6)


static func _straw(b: KitMesh.Builder) -> void:
	var tilt := KitMesh.xf(Vector3(0, -0.02, 0.01), Vector3(-5, 0, 3))
	_turned(b, STRAW, [Vector2(0.14, -0.02), Vector2(0.3, -0.035), Vector2(0.335, -0.022), Vector2(0.33, -0.012), Vector2(0.17, 0.006), Vector2(0.158, 0.03), Vector2(0.145, 0.1), Vector2(0.1, 0.122), Vector2(0.0, 0.12)], tilt, 32)
	_turned(b, RED, [Vector2(0.166, 0.008), Vector2(0.17, 0.012), Vector2(0.158, 0.044), Vector2(0.152, 0.046)], tilt)
	for i: int in 5:  # loose straws at the edge
		var a: float = i * 1.31 + 0.4
		b.rod(STRAW, Vector3(cos(a) * 0.31, -0.035, sin(a) * 0.31), Vector3(cos(a + 0.09) * 0.37, -0.05 + 0.012 * (i % 3), sin(a + 0.09) * 0.37), 0.003, 4)


static func _bobble(b: KitMesh.Builder) -> void:
	_turned(b, KNIT, [Vector2(0.182, -0.03), Vector2(0.18, 0.02), Vector2(0.16, 0.07), Vector2(0.115, 0.115), Vector2(0.05, 0.14), Vector2(0.0, 0.143)])
	_turned(b, CREAM, [Vector2(0.181, 0.012), Vector2(0.185, 0.02), Vector2(0.177, 0.042), Vector2(0.17, 0.045)])
	for i: int in 26:  # the ribbed edge, turned up
		var a: float = TAU * i / 26.0
		b.rod(CREAM if i % 2 else "pad:#d9cdb2", Vector3(cos(a) * 0.192, -0.072, sin(a) * 0.192), Vector3(cos(a) * 0.19, -0.012, sin(a) * 0.19), 0.0235, 7)
	for i: int in 34:  # the bobble, a ball of wool
		var y: float = 1.0 - 2.0 * (i + 0.5) / 34.0
		var a: float = i * 2.39996
		var d := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		b.rod(RED, Vector3(0, 0.178, 0), Vector3(0, 0.178, 0) + d * 0.052, 0.013, 5)


static func _hard(b: KitMesh.Builder) -> void:
	_turned(b, YELLOW, [Vector2(0.178, -0.05), Vector2(0.204, -0.052), Vector2(0.206, -0.044), Vector2(0.182, -0.036), Vector2(0.176, 0.01), Vector2(0.15, 0.065), Vector2(0.09, 0.1), Vector2(0.0, 0.11)])
	_peak(b, YELLOW, 0.17, 0.268, -0.045, 0.018, 0.95)
	for x: float in [-0.055, 0.0, 0.055]:  # ribs over the top
		var rib := PackedVector3Array()
		for i: int in 9:
			var a: float = lerpf(0.35, PI - 0.35, i / 8.0)
			rib.append(Vector3(x, -0.045 + sin(a) * (0.158 - absf(x) * 0.35), cos(a) * 0.17))
		b.tube(YELLOW, rib, 0.011, 6)
	b.cyl("steel", 0.032, 0.03, KitMesh.xf(Vector3(0, 0.02, -0.178), Vector3(-80, 0, 0)), 0.008, 14)  # its lamp
	b.cyl("glass", 0.024, 0.012, KitMesh.xf(Vector3(0, 0.022, -0.2), Vector3(-80, 0, 0)), 0.003, 14)


## A tin pail upside down, a little askew, its handle hanging over the brow.
static func _bucket(b: KitMesh.Builder) -> void:
	var tilt := KitMesh.xf(Vector3(0, -0.045, 0.0), Vector3(-4, 0, 7))
	_turned(b, TIN, [Vector2(0.196, -0.012), Vector2(0.206, -0.004), Vector2(0.206, 0.008), Vector2(0.192, 0.012), Vector2(0.158, 0.2), Vector2(0.152, 0.212), Vector2(0.14, 0.212), Vector2(0.138, 0.2), Vector2(0.0, 0.198)], tilt, 32)
	_turned(b, "pad:#2f8f9d", [Vector2(0.186, 0.052), Vector2(0.1885, 0.054), Vector2(0.1775, 0.112), Vector2(0.175, 0.114)], tilt, 32)
	var bow := PackedVector3Array()
	for i: int in 15:
		var a: float = PI * i / 14.0
		bow.append(tilt * Vector3(cos(a) * 0.206, 0.012 - sin(a) * 0.012, -sin(a) * 0.232))
	b.tube(TIN, bow, 0.0065, 6)
	for s: float in [-1.0, 1.0]:
		b.cyl(TIN, 0.02, 0.014, tilt * KitMesh.xf(Vector3(s * 0.195, 0.014, 0), Vector3(0, 0, -90 * s)), 0.004, 10)


## A striped cap with a small propeller on top.
static func _propeller(b: KitMesh.Builder) -> void:
	var n: int = 6
	for i: int in n:  # its panels, every other one in a second colour
		var strip: Array[PackedVector3Array] = []
		for k: int in 5:
			var a: float = TAU * (i + k / 4.0) / n
			var rib := PackedVector3Array()
			for q: int in 6:
				var e: float = q / 5.0 * PI * 0.5
				rib.append(Vector3(cos(a) * cos(e) * 0.186, -0.05 + sin(e) * 0.152, sin(a) * cos(e) * 0.186))
			strip.append(rib)
		for k: int in 5:
			b.tube([RED, YELLOW, KNIT][i % 3], strip[k], 0.0235, 6)
	_peak(b, RED, 0.165, 0.262, -0.05, 0.03, 0.95)
	b.rod("steel", Vector3(0, 0.1, 0), Vector3(0, 0.185, 0), 0.009, 8)
	b.cyl(YELLOW, 0.02, 0.022, KitMesh.xf(Vector3(0, 0.188, 0)), 0.006, 12)
	for s: float in [-1.0, 1.0]:
		b.box(KNIT if s > 0.0 else RED, Vector3(0.125, 0.008, 0.042), KitMesh.xf(Vector3(s * 0.075, 0.19, 0), Vector3(s * 16.0, 24, 0)), 0.003)


## A band with two beetle feelers that end in little balls.
static func _feelers(b: KitMesh.Builder) -> void:
	var band := PackedVector3Array()
	for i: int in 17:
		var a: float = PI * i / 16.0
		band.append(Vector3(cos(a) * 0.2, -0.06 + sin(a) * 0.075, 0.0))
	b.tube(KNIT, band, 0.014, 8)
	for s: float in [-1.0, 1.0]:
		var stalk := PackedVector3Array()
		for i: int in 9:
			var t: float = i / 8.0
			stalk.append(Vector3(s * (0.075 + 0.1 * t * t), 0.005 + 0.2 * t, -0.07 * t * t))
		b.tube("steel", stalk, 0.008, 6)
		b.cyl(YELLOW, 0.032, 0.056, KitMesh.xf(Vector3(s * 0.177, 0.187, -0.072)), 0.026, 14)


## A small gull that has made itself at home on his head, looking ahead.
static func _gull(b: KitMesh.Builder) -> void:
	var white: String = "pad:#f1ede2"
	_blob(b, white, Vector3(0, 0.098, 0.0), Vector3(0.076, 0.072, 0.125), Vector3(10, 0, 0))
	_blob(b, white, Vector3(0, 0.158, -0.078), Vector3(0.044, 0.07, 0.044), Vector3(-14, 0, 0))
	_blob(b, white, Vector3(0, 0.212, -0.1), Vector3(0.05, 0.048, 0.054))
	_blob(b, YELLOW, Vector3(0, 0.205, -0.158), Vector3(0.013, 0.013, 0.034), Vector3(-8, 0, 0))
	_blob(b, "pad:#17130f", Vector3(0, 0.112, 0.15), Vector3(0.03, 0.012, 0.05), Vector3(8, 0, 0))  # the tip of its tail
	for s: float in [-1.0, 1.0]:
		_blob(b, "pad:#8e9aa3", Vector3(s * 0.062, 0.112, 0.03), Vector3(0.022, 0.05, 0.115), Vector3(8, s * 5.0, s * -10.0))
		_blob(b, "pad:#17130f", Vector3(s * 0.043, 0.222, -0.122), Vector3(0.008, 0.009, 0.009))
		b.rod(YELLOW, Vector3(s * 0.028, 0.05, 0.0), Vector3(s * 0.034, -0.01, -0.004), 0.007, 6)


## An egg shape, `r` its half sizes.
static func _blob(b: KitMesh.Builder, key: String, at: Vector3, r: Vector3, turn: Vector3 = Vector3.ZERO) -> void:
	var p: Array = []
	for i: int in 11:
		var a: float = PI * i / 10.0
		p.append(Vector2(sin(a), -cos(a)))
	var t: Transform3D = KitMesh.xf(at, turn)
	_turned(b, key, p, Transform3D(t.basis * Basis.from_scale(r), t.origin), 20)


## Two warm muffs on a band.
static func _earmuffs(b: KitMesh.Builder) -> void:
	var band := PackedVector3Array()
	for i: int in 21:
		var a: float = PI * i / 20.0
		band.append(Vector3(cos(a) * 0.212, -0.1 + sin(a) * 0.125, 0.0))
	b.tube(RED, band, 0.016, 8)
	for s: float in [-1.0, 1.0]:
		var side := KitMesh.xf(Vector3(s * 0.212, -0.115, 0.0), Vector3(0, 0, -90.0 * s))
		_blob(b, "pad:#f1ede2", side.origin, Vector3(0.04, 0.076, 0.076))


## A pressed bale, small enough to balance on his head.
static func _bale(b: KitMesh.Builder) -> void:
	var tilt := KitMesh.xf(Vector3(0, 0.1, 0), Vector3(0, 14, 3))
	b.box(TIN, Vector3(0.24, 0.19, 0.24), tilt, 0.022)
	for i: int in 9:
		var a: float = i * 2.4
		b.box([RED, YELLOW, KNIT, "pad:#2f8f9d"][i % 4], Vector3(0.07, 0.05, 0.246), tilt * KitMesh.xf(Vector3(sin(a) * 0.075, cos(a * 1.7) * 0.058, 0)), 0.006)
		b.box([KNIT, "pad:#8a5a9e", YELLOW, RED][i % 4], Vector3(0.246, 0.05, 0.07), tilt * KitMesh.xf(Vector3(0, cos(a * 1.3) * 0.058, sin(a) * 0.075)), 0.006)
	for x: float in [-0.065, 0.065]:
		b.box("pad:#17130f", Vector3(0.018, 0.197, 0.25), tilt * KitMesh.xf(Vector3(x, 0, 0)), 0.004)

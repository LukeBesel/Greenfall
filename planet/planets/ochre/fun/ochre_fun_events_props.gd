extends RefCounted
## What Ochre's events are made of (ochre_fun_events_*.gd): the mine's old automatic posts that come up
## out of the sand, wheels that roll by themselves, and small things. Kept once built.
## +Y up, front +Z, the origin on the ground; a wheel has its middle at the origin and its axle on X.

const TIN: String = "paint:#c9c2ae"
const RED: String = "paint:#a8372a"
const RIG: String = "paint:#d99a1c"
const INK := Color(0.16, 0.09, 0.07)
const POST_M: float = 3.4  # how far a post goes down

static var _kept: Dictionary = {}


## A new node with the kept mesh of `what` ("siren", "horn", "plunger", "charge", "pebble", "clock",
## "hand", "hand_small", "wheel", "wheel_small", "drum").
static func make(what: String) -> MeshInstance3D:
	if not _kept.has(what):
		# "restored": on parts this small the edge wear of the other states covers all the paint.
		var b := KitMesh.Builder.new(5200 + hash(what) % 90, OchreSites.KIT_PALETTE, "restored")
		_build(b, what)
		_kept[what] = KitMesh.instance(b, "restored", false)
	return (_kept[what] as MeshInstance3D).duplicate() as MeshInstance3D


static func names() -> PackedStringArray:
	return ["siren", "horn", "plunger", "charge", "pebble", "clock", "hand", "hand_small", "wheel", "wheel_small", "drum"]


## Builds one thing that is not there yet, so that none is built in the middle of play. False: all there.
static func warm() -> bool:
	for what: String in names():
		if not _kept.has(what):
			make(what).free()
			return true
	return false


## The kept nodes were never in the tree: let them go with the planet.
static func drop() -> void:
	for what: String in _kept:
		(_kept[what] as Node).free()
	_kept.clear()


static func label(parent: Node3D, text: String, xf: Transform3D, height: float, col: Color = INK) -> Label3D:
	OchreLandmarks.marking(parent, text, xf, height, col, 90.0)
	return parent.get_child(parent.get_child_count() - 1) as Label3D


static func _build(b: KitMesh.Builder, what: String) -> void:
	match what:
		"siren": _siren(b)
		"horn": _horn(b)
		"plunger": _plunger(b)
		"charge": _charge(b)
		"pebble": b.add("rock", OchreHinterProps._rock_prim(5), KitMesh.xf(Vector3(0, 0.04, 0)) * Transform3D(Basis.from_scale(Vector3(0.13, 0.1, 0.11)), Vector3.ZERO), 0.5, 0.0)
		"clock": _clock(b)
		"hand": b.box("paint:#2a1712", Vector3(0.05, 0.36, 0.014), KitMesh.xf(Vector3(0, 0.14, 0)), 0.004)
		"hand_small": b.box("paint:#2a1712", Vector3(0.065, 0.24, 0.014), KitMesh.xf(Vector3(0, 0.08, 0)), 0.004)
		"wheel": _wheel(b, 1.5, 1.0)
		"wheel_small": _wheel(b, 0.62, 0.36)
		"drum": _drum(b)


## The part every post shares: a collar in the sand and a mast that slides in it.
static func _mast(b: KitMesh.Builder, h: float) -> void:
	b.rod("dark_steel", Vector3(0, -POST_M, 0), Vector3(0, h * 0.55, 0), 0.1, 12)
	b.rod("steel", Vector3(0, h * 0.5, 0), Vector3(0, h, 0), 0.07, 12)
	b.cyl(RIG, 0.125, 0.09, KitMesh.xf(Vector3(0, h * 0.55 - 0.05, 0)), 0.015, 12)
	for k: int in 4:
		b.box("hazard", Vector3(0.21, 0.09, 0.21), KitMesh.xf(Vector3(0, 0.25, 0), Vector3(0, 22.5 * k, 0)), 0.01)


## The blasting notice: a number board under a tin hood.
static func _siren(b: KitMesh.Builder) -> void:
	_mast(b, 2.15)
	b.box("paint:#7c2a20", Vector3(1.02, 0.86, 0.2), KitMesh.xf(Vector3(0, 1.55, 0.02)), 0.04)
	b.box("paint:#2b2320", Vector3(0.86, 0.7, 0.03), KitMesh.xf(Vector3(0, 1.55, 0.125)), 0.01)
	b.box(TIN, Vector3(1.16, 0.035, 0.42), KitMesh.xf(Vector3(0, 2.03, 0.09), Vector3(12, 0, 0)), 0.01)
	for sx: float in [-0.44, 0.44]:
		for sy: float in [-0.35, 0.35]:
			b.add("steel", KitMesh.bolt(0.028, 0.03), KitMesh.xf(Vector3(sx, 1.55 + sy, 0.12), Vector3(90, 0, 0)))
	b.box("hazard", Vector3(1.02, 0.1, 0.03), KitMesh.xf(Vector3(0, 1.05, 0.06)), 0.005)
	# The cable down to the firing box.
	b.tube("rubber", PackedVector3Array([Vector3(0.3, 1.12, -0.05), Vector3(0.34, 0.8, -0.05), Vector3(0.16, 0.3, -0.05), Vector3(0.12, -0.2, 0)]), 0.018, 6, 0.1)


## Its horn: a tin trumpet on a hand siren's drum, pointing +Z, the pivot at the origin.
static func _horn(b: KitMesh.Builder) -> void:
	b.cyl("dark_steel", 0.05, 0.16, KitMesh.xf(Vector3(0, 0, 0)), 0.01, 10)
	b.cyl(RED, 0.16, 0.26, KitMesh.xf(Vector3(0, 0.28, -0.2), Vector3(90, 0, 0)), 0.03, 16)
	for k: int in 6:
		var a: float = TAU * k / 6.0
		b.box("paint:#1c1412", Vector3(0.05, 0.012, 0.12), KitMesh.xf(Vector3(cos(a) * 0.158, 0.28 + sin(a) * 0.158, -0.07), Vector3(0, 0, rad_to_deg(a) + 90.0)), 0.0)
	var bell := PackedVector3Array([Vector3(0.05, 0, 0), Vector3(0.065, 0.16, 0), Vector3(0.1, 0.32, 0), Vector3(0.17, 0.44, 0), Vector3(0.28, 0.53, 0), Vector3(0.29, 0.54, 0.6), Vector3(0.27, 0.535, 0), Vector3(0.155, 0.43, 0), Vector3(0.085, 0.31, 0), Vector3(0.05, 0.16, 0), Vector3(0.0, 0.14, 0)])
	b.add("paint:#cdb88e", KitMesh.lathe(bell, 22), KitMesh.xf(Vector3(0, 0.28, 0.04), Vector3(90, 0, 0)))
	# The crank that nobody turns any more.
	b.rod("steel", Vector3(0.12, 0.28, -0.1), Vector3(0.26, 0.28, -0.1), 0.014, 6)
	b.rod("steel", Vector3(0.26, 0.28, -0.1), Vector3(0.26, 0.42, -0.1), 0.014, 6)
	b.cyl("wood:#7a5636", 0.022, 0.1, KitMesh.xf(Vector3(0.26, 0.42, -0.1), Vector3(0, 0, -90)), 0.006, 8)


## The firing box's T-handle; its box is part of the charge's cable run.
static func _plunger(b: KitMesh.Builder) -> void:
	b.rod("steel", Vector3(0, 0, 0), Vector3(0, 0.36, 0), 0.018, 8)
	b.rod("wood:#7a5636", Vector3(-0.17, 0.36, 0), Vector3(0.17, 0.36, 0), 0.028, 8)


## The firing box at (0.95, 0), the cable along the sand, and the charge itself at (0, 2.6): a very
## small tin under a very large flag.
static func _charge(b: KitMesh.Builder) -> void:
	b.box("wood:#80603c", Vector3(0.36, 0.34, 0.3), KitMesh.xf(Vector3(0, 0.17, 0)), 0.02)
	b.box("dark_steel", Vector3(0.38, 0.03, 0.32), KitMesh.xf(Vector3(0, 0.31, 0)), 0.006)
	b.box("dark_steel", Vector3(0.38, 0.03, 0.32), KitMesh.xf(Vector3(0, 0.05, 0)), 0.006)
	b.cyl("dark_steel", 0.035, 0.05, KitMesh.xf(Vector3(0, 0.33, 0)), 0.006, 10)
	b.box(RED, Vector3(0.2, 0.1, 0.01), KitMesh.xf(Vector3(0, 0.18, 0.153)), 0.002)
	var far := Vector3(0.0, 0, 2.6)
	b.tube("rubber", PackedVector3Array([Vector3(0.0, 0.08, 0.16), Vector3(0.16, 0.015, 0.6), Vector3(-0.14, 0.02, 1.2), Vector3(0.12, 0.015, 1.9), far + Vector3(0, 0.03, -0.1)]), 0.013, 5, 0.25)
	b.cyl(RED, 0.05, 0.1, KitMesh.xf(far), 0.01, 12)
	b.cyl(TIN, 0.052, 0.014, KitMesh.xf(far + Vector3(0, 0.1, 0)), 0.004, 12)
	for k: int in 7:
		var a: float = TAU * k / 7.0
		b.add("rock", OchreHinterProps._rock_prim(3 + k % 4), KitMesh.xf(far + Vector3(cos(a), 0, sin(a)) * 0.3) * Transform3D(Basis(Vector3.UP, a * 2.3) * Basis.from_scale(Vector3(0.16, 0.12, 0.14)), Vector3.ZERO), 0.5, 0.0)
	var pole: Vector3 = far + Vector3(-0.42, 0, -0.1)
	b.rod("steel", pole, pole + Vector3(0.06, 1.35, 0), 0.016, 6)
	b.box("paint:#c23a26", Vector3(0.62, 0.42, 0.012), KitMesh.xf(pole + Vector3(0.37, 1.12, 0.01), Vector3(0, -6, -4)), 0.003)
	b.box("paint:#a93020", Vector3(0.24, 0.4, 0.012), KitMesh.xf(pole + Vector3(0.76, 1.09, 0.05), Vector3(0, -26, -7)), 0.003)


## The shift clock: a dial for two suns, three brass whistles, a board for one word.
static func _clock(b: KitMesh.Builder) -> void:
	_mast(b, 2.0)
	var c := Vector3(0, 2.35, 0)
	b.add("paint:#2f6f6c", KitMesh.bevel_cylinder(0.56, 0.2, 0.05, 32), KitMesh.xf(c + Vector3(0, 0, -0.1), Vector3(90, 0, 0)))
	b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.5, 0, 1), Vector3(0.55, 0.0, 1), Vector3(0.55, 0.035, 1), Vector3(0.5, 0.035, 1), Vector3(0.5, 0, 1)]), 32), KitMesh.xf(c + Vector3(0, 0, 0.1), Vector3(90, 0, 0)))
	b.add("paint:#e4dcc6", KitMesh.bevel_cylinder(0.5, 0.012, 0.002, 32), KitMesh.xf(c + Vector3(0, 0, 0.1), Vector3(90, 0, 0)))
	for k: int in 12:
		var a: float = TAU * k / 12.0
		var long: float = 0.11 if k % 3 == 0 else 0.06
		b.box("paint:#2a1712", Vector3(0.03 if k % 3 == 0 else 0.016, long, 0.006), KitMesh.xf(c + Vector3(sin(a), cos(a), 0) * (0.46 - long * 0.5) + Vector3(0, 0, 0.115), Vector3(0, 0, -rad_to_deg(a))), 0.0)
	# The two suns, where another clock has its maker's name.
	b.add("paint:#dd9a26", KitMesh.bevel_cylinder(0.07, 0.006, 0.001, 18), KitMesh.xf(c + Vector3(-0.05, 0.2, 0.113), Vector3(90, 0, 0)))
	b.add("paint:#b8482a", KitMesh.bevel_cylinder(0.04, 0.006, 0.001, 14), KitMesh.xf(c + Vector3(0.09, 0.17, 0.113), Vector3(90, 0, 0)))
	b.rod("dark_steel", Vector3(-0.2, 2.98, -0.04), Vector3(0.2, 2.98, -0.04), 0.03, 8)
	b.rod("dark_steel", Vector3(0, 2.86, -0.04), Vector3(0, 2.99, -0.04), 0.03, 8)
	for k: int in 3:
		var h: float = [0.3, 0.42, 0.24][k]
		var p := Vector3(-0.17 + 0.17 * k, 2.99, -0.04)
		b.cyl("paint:#b98a3a", 0.045, h, KitMesh.xf(p), 0.02, 12)
		b.box("paint:#1c1412", Vector3(0.05, 0.03, 0.02), KitMesh.xf(p + Vector3(0, h * 0.4, 0.04)), 0.0)
	b.box("paint:#7c2a20", Vector3(1.3, 0.4, 0.09), KitMesh.xf(Vector3(0, 1.5, 0.1)), 0.02)
	b.box("paint:#2b2320", Vector3(1.2, 0.3, 0.02), KitMesh.xf(Vector3(0, 1.5, 0.15)), 0.005)


## A tyre with its rim, radius r, half as wide as it is high.
static func _wheel(b: KitMesh.Builder, r: float, w: float) -> void:
	var t: Transform3D = KitMesh.xf(Vector3.ZERO, Vector3(0, 0, 90))
	var h: float = w * 0.5
	b.add("rubber", KitMesh.lathe(PackedVector3Array([Vector3(r, 0, 1), Vector3(r, h * 0.72, 1), Vector3(r * 0.95, h * 0.94, 1), Vector3(r * 0.8, h, 1), Vector3(r * 0.62, h * 0.92, 1),
		Vector3(r * 0.52, h * 0.74, 1), Vector3(r * 0.5, 0, 1), Vector3(r * 0.52, -h * 0.74, 1), Vector3(r * 0.62, -h * 0.92, 1), Vector3(r * 0.8, -h, 1), Vector3(r * 0.95, -h * 0.94, 1), Vector3(r, -h * 0.72, 1), Vector3(r, 0, 1)]), 32), t)
	var lugs: int = 18
	for k: int in lugs * 2:
		var side: float = -1.0 if k % 2 == 0 else 1.0
		var a: float = TAU * k * 0.5 / lugs
		b.box("rubber", Vector3(0.15 * r, 0.42 * w, 0.055 * r), t * KitMesh.xf(Vector3(cos(a) * r, side * h * 0.44, sin(a) * r), Vector3(0, -rad_to_deg(a) + 90.0, side * 16.0)), 0.0)
	for sy: float in [-1.0, 1.0]:
		# One side's rim is painted: it shows that the wheel turns.
		var rim: String = RIG if sy < 0.0 else TIN
		b.add(rim, KitMesh.lathe(PackedVector3Array([Vector3(r * 0.53, 0.0, 0.25), Vector3(r * 0.53, h * 0.72, 0.25), Vector3(r * 0.49, h * 0.78, 0.25), Vector3(r * 0.46, h * 0.7, 0.25), Vector3(r * 0.42, h * 0.3, 0.25), Vector3(r * 0.16, h * 0.42, 0.25), Vector3(r * 0.14, h * 0.52, 0.25), Vector3(0, h * 0.52, 0.25)]), 28), t * KitMesh.xf(Vector3.ZERO, Vector3(0, 0, 0.0 if sy > 0.0 else 180.0)))
		for k: int in 8:
			var a2: float = TAU * k / 8.0
			b.add("dark_steel", KitMesh.bolt(0.035 * r, 0.05 * r), t * KitMesh.xf(Vector3(cos(a2) * r * 0.26, sy * h * 0.36, sin(a2) * r * 0.26), Vector3(0.0 if sy > 0.0 else 180.0, 0, 0)))
		b.add("paint:#1c1412", KitMesh.bevel_cylinder(r * 0.07, h * 0.04, 0.001, 12), t * KitMesh.xf(Vector3(r * 0.36, sy * h * 0.35, 0)))


## A cable drum, empty: two wooden discs and a core.
static func _drum(b: KitMesh.Builder) -> void:
	var t: Transform3D = KitMesh.xf(Vector3.ZERO, Vector3(0, 0, 90))
	b.add("wood:#8a6a44", KitMesh.bevel_cylinder(0.42, 0.62, 0.01, 18), t * KitMesh.xf(Vector3(0, -0.31, 0)))
	for sy: float in [-1.0, 1.0]:
		b.add("wood:#9a784e", KitMesh.bevel_cylinder(0.95, 0.08, 0.012, 30), t * KitMesh.xf(Vector3(0, sy * 0.35 - 0.04, 0)))
		b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.94, -0.03, 1), Vector3(0.965, -0.03, 1), Vector3(0.965, 0.03, 1), Vector3(0.94, 0.03, 1), Vector3(0.94, -0.03, 1)]), 30), t * KitMesh.xf(Vector3(0, sy * 0.35, 0)))
		for k: int in 5:
			b.box("wood:#6f5233", Vector3(1.8 * [0.55, 0.9, 1.0, 0.9, 0.55][k], 0.012, 0.02), t * KitMesh.xf(Vector3(0, sy * 0.395, -0.62 + 0.31 * k)), 0.0)
		for k: int in 4:
			var a: float = TAU * k / 4.0 + 0.4
			b.add("dark_steel", KitMesh.bolt(0.04, 0.04), t * KitMesh.xf(Vector3(cos(a) * 0.3, sy * 0.395, sin(a) * 0.3), Vector3(0.0 if sy > 0.0 else 180.0, 0, 0)))
		b.add("paint:#1c1412", KitMesh.bevel_cylinder(0.09, 0.012, 0.001, 14), t * KitMesh.xf(Vector3(0, sy * 0.395, 0)))
	b.box(RED, Vector3(0.5, 0.016, 0.2), t * KitMesh.xf(Vector3(0.0, 0.396, 0.55), Vector3(0, 0, 0)), 0.0)

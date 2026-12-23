extends RefCounted
## What stands at the spots of the first two jobs on Anvil: the canteen's chairs at Furnace Row and
## the rail clocks at Tipple Junction. Hooked in by foundry_job_props.gd, which adds the glow to
## "trim:" parts. y = 0 is the ground, +Z looks at the pad (a dock's: at the landmark).

const IRON := "paint:#4a4744"
const IRON_DARK := "paint:#33312f"
const ACCENT := "paint:#e0592b"
const YELLOW := "paint:#e0a52e"
const TIMBER := "paint:#7d5b3f"
const TIMBER_DARK := "paint:#5d4330"
const CREAM := "paint:#e6dabd"
const SOIL := "paint:#3d2b20"
const ENAMEL := "paint:#3f6f8f"
const CHAIR := "paint:#6cc4b4"  # one paint for all: the canteen's own, and easy to see in red scrap
## Where the chairs go round the table: x, z and the way each one looks.
const PLACES: Array[Vector3] = [Vector3(-0.8, 0.95, PI), Vector3(0.8, -0.95, 0.0), Vector3(0.8, 0.95, PI), Vector3(-0.8, -0.95, 0.0), Vector3(-1.95, 0.0, PI * 0.5)]
const SIZE := Basis(Vector3(1.25, 0, 0), Vector3(0, 1.25, 0), Vector3(0, 0, 1.25))  # chairs and table: seen from Lumi's camera
const CLOCK_Y: float = 2.75
const RIGHT_TIME := Vector2(10.0, 10.0)  # ten past ten, on every clock that has been wound


## A canteen chair left out in the dirt, sunk in at a slant; taken, the marks it left.
static func chair_spot(b: KitMesh.Builder, index: int, taken: bool) -> void:
	var turn := Basis(Vector3.UP, 0.6 + index * 1.4)
	b.cyl(SOIL, 0.75, 0.03, Transform3D.IDENTITY, 0.01, 18)
	for k: int in 6:
		var a: float = TAU * k / 6.0 + index
		b.add(SOIL if k % 2 else "paint:#5a4a3c", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a * 1.7).scaled(Vector3(0.17, 0.09, 0.14)), Vector3(cos(a) * 0.78, 0.02, sin(a) * 0.74)))
	if taken:
		for leg: Vector2 in [Vector2(-0.24, -0.24), Vector2(0.24, -0.24), Vector2(-0.24, 0.24), Vector2(0.24, 0.24)]:
			b.cyl("paint:#20150f", 0.06, 0.012, Transform3D(turn, turn * Vector3(leg.x, 0.022, leg.y) * 1.25), 0.003, 10)
		return
	chair(b, Transform3D(turn * Basis(Vector3.BACK, 0.2) * Basis(Vector3.RIGHT, -0.12), Vector3(0, -0.07, 0)))


## A wooden canteen chair, 1.45 m high: a painted seat and back on timber legs. It looks along +Z.
static func chair(b: KitMesh.Builder, at: Transform3D) -> void:
	var t: Transform3D = at * Transform3D(SIZE, Vector3.ZERO)
	b.box(CHAIR, Vector3(0.62, 0.07, 0.6), t * KitMesh.xf(Vector3(0, 0.56, 0)), 0.02)
	for x: float in [-0.25, 0.25]:
		b.box(TIMBER, Vector3(0.075, 0.54, 0.075), t * KitMesh.xf(Vector3(x, 0.27, 0.24)), 0.01)
		b.box(TIMBER, Vector3(0.075, 1.16, 0.075), t * KitMesh.xf(Vector3(x, 0.58, -0.26)), 0.01)
		b.box(TIMBER_DARK, Vector3(0.045, 0.05, 0.46), t * KitMesh.xf(Vector3(x, 0.24, 0)), 0.008)
	b.box(TIMBER_DARK, Vector3(0.46, 0.05, 0.045), t * KitMesh.xf(Vector3(0, 0.3, 0.24)), 0.008)
	b.box(CHAIR, Vector3(0.6, 0.2, 0.05), t * KitMesh.xf(Vector3(0, 1.05, -0.26)), 0.02)
	b.box(CHAIR, Vector3(0.5, 0.1, 0.04), t * KitMesh.xf(Vector3(0, 0.8, -0.26)), 0.015)


## The canteen's long table. Each chair brought back stands at its place with a plate and a mug
## before it; with the last one the soup pot is on and the table lamp is lit.
static func table(b: KitMesh.Builder, brought: int) -> void:
	var at_size := Transform3D(SIZE, Vector3.ZERO)
	var full: bool = brought >= PLACES.size()
	for z: float in [-0.36, 0.0, 0.36]:
		b.box(TIMBER, Vector3(3.0, 0.08, 0.34), at_size * KitMesh.xf(Vector3(0, 0.86, z)), 0.012)
	for x: float in [-1.15, 1.15]:
		b.box(TIMBER_DARK, Vector3(0.12, 0.1, 0.96), at_size * KitMesh.xf(Vector3(x, 0.77, 0)), 0.01)
		for z: float in [-0.38, 0.38]:
			b.box(TIMBER_DARK, Vector3(0.12, 0.74, 0.12), at_size * KitMesh.xf(Vector3(x, 0.37, z)), 0.012)
	b.box(TIMBER_DARK, Vector3(2.3, 0.1, 0.08), at_size * KitMesh.xf(Vector3(0, 0.3, 0)), 0.01)
	b.box(ACCENT, Vector3(2.9, 0.012, 0.36), at_size * KitMesh.xf(Vector3(0, 0.906, 0)), 0.003)
	for k: int in mini(brought, PLACES.size()):
		var at := Vector3(PLACES[k].x, 0, PLACES[k].y)
		var look := Basis(Vector3.UP, PLACES[k].z)
		chair(b, Transform3D(look, SIZE * at))
		var plate: Vector3 = at + look * Vector3(0, 0.905, 0.63 if k < 4 else 0.68)
		b.cyl(CREAM, 0.17, 0.02, at_size * Transform3D(Basis(), plate), 0.006, 18)
		b.cyl(ENAMEL, 0.115, 0.024, at_size * Transform3D(Basis(), plate), 0.004, 18)
		b.cyl(ENAMEL, 0.055, 0.13, at_size * Transform3D(Basis(), plate + look * Vector3(0.27, 0, 0.02)), 0.01, 12)
	b.cyl(IRON_DARK, 0.09, 0.05, at_size * KitMesh.xf(Vector3(0.42, 0.91, 0)), 0.01, 14)
	b.cyl("trim:#ff9a2e" if full else "paint:#5d574d", 0.07, 0.2, at_size * KitMesh.xf(Vector3(0.42, 0.96, 0)), 0.02, 12)
	b.cyl(YELLOW, 0.085, 0.05, at_size * KitMesh.xf(Vector3(0.42, 1.16, 0)), 0.015, 14)
	if full:
		b.cyl(IRON, 0.2, 0.26, at_size * KitMesh.xf(Vector3(-0.1, 0.91, 0)), 0.03, 20)
		b.cyl(ENAMEL, 0.215, 0.035, at_size * KitMesh.xf(Vector3(-0.1, 1.17, 0)), 0.012, 20)
		b.cyl(YELLOW, 0.035, 0.06, at_size * KitMesh.xf(Vector3(-0.1, 1.2, 0)), 0.012, 10)
		for x: float in [-0.33, 0.13]:
			b.box(IRON_DARK, Vector3(0.1, 0.03, 0.12), at_size * KitMesh.xf(Vector3(x, 1.08, 0)), 0.01)


## A rail clock on its post, a face to either side. Run down, the dusty faces say what they said
## when they stopped and the case stands open; wound, the case is shut, the faces are lit and every
## clock says the same.
static func clock(b: KitMesh.Builder, index: int, wound: bool) -> void:
	b.box("concrete", Vector3(0.95, 0.18, 0.95), KitMesh.xf(Vector3(0, 0.09, 0)), 0.03)
	b.box(IRON, Vector3(0.56, 1.0, 0.46), KitMesh.xf(Vector3(0, 0.68, 0)), 0.03)
	b.box(ACCENT, Vector3(0.66, 0.1, 0.56), KitMesh.xf(Vector3(0, 1.2, 0)), 0.02)
	b.cyl(IRON, 0.085, 1.05, KitMesh.xf(Vector3(0, 1.22, 0)), 0.01, 12)
	# The case on the pad's side: its door, the works behind it and the winding key.
	b.box("paint:#1f1c1a", Vector3(0.4, 0.76, 0.02), KitMesh.xf(Vector3(0, 0.68, 0.232)), 0.004)
	if wound:
		b.box(ACCENT, Vector3(0.42, 0.78, 0.04), KitMesh.xf(Vector3(0, 0.68, 0.25)), 0.012)
		b.cyl(YELLOW, 0.05, 0.05, KitMesh.xf(Vector3(0, 0.74, 0.26), Vector3(90, 0, 0)), 0.01, 12)
		b.box(YELLOW, Vector3(0.06, 0.2, 0.035), KitMesh.xf(Vector3(0, 0.74, 0.33)), 0.012)
	else:
		b.box("rusty", Vector3(0.42, 0.78, 0.04), KitMesh.xf(Vector3(-0.34, 0.68, 0.4), Vector3(0, -62, 0)), 0.012)
		for wheel: Vector3 in [Vector3(-0.05, 0.84, 0.13), Vector3(0.08, 0.64, 0.1), Vector3(-0.06, 0.48, 0.08)]:
			b.cyl(YELLOW, wheel.z, 0.03, KitMesh.xf(Vector3(wheel.x, wheel.y, 0.238), Vector3(90, 0, 0)), 0.006, 14)
	b.cyl(ACCENT if wound else "paint:#7a4a38", 0.62, 0.36, KitMesh.xf(Vector3(0, CLOCK_Y, -0.18), Vector3(90, 0, 0)), 0.04, 32)
	b.cyl("trim:#ffa02e" if wound else "paint:#4d4843", 0.09, 0.16, KitMesh.xf(Vector3(0, CLOCK_Y + 0.6, 0)), 0.03, 12)
	var stopped := Vector2(fmod(2.0 + index * 3.0, 12.0), fmod(25.0 + index * 20.0, 60.0))
	for side: float in [0.0, PI]:
		_face(b, Transform3D(Basis(Vector3.UP, side), Vector3(0, CLOCK_Y, 0)), RIGHT_TIME if wound else stopped, wound)


static func _face(b: KitMesh.Builder, t: Transform3D, time: Vector2, clean: bool) -> void:
	b.cyl("trim:#c98638" if clean else "paint:#665d4f", 0.53, 0.03, t * KitMesh.xf(Vector3(0, 0, 0.17), Vector3(90, 0, 0)), 0.006, 32)
	for k: int in 12:
		var a: float = TAU * k / 12.0
		b.box(IRON_DARK, Vector3(0.05 if k % 3 == 0 else 0.028, 0.13 if k % 3 == 0 else 0.08, 0.012), t * Transform3D(Basis(Vector3.BACK, -a), Vector3(sin(a) * 0.43, cos(a) * 0.43, 0.203)), 0.002)
	var minute: float = TAU * time.y / 60.0
	var hour: float = TAU * (time.x + time.y / 60.0) / 12.0
	for hand: Vector3 in [Vector3(hour, 0.26, 0.07), Vector3(minute, 0.39, 0.045)]:
		b.box(IRON_DARK, Vector3(hand.z, hand.y + 0.08, 0.014), t * Transform3D(Basis(Vector3.BACK, -hand.x), Vector3(sin(hand.x), cos(hand.x), 0) * (hand.y * 0.5 - 0.04) + Vector3(0, 0, 0.214 if hand.y < 0.3 else 0.226)), 0.003)
	b.cyl(ACCENT if clean else IRON, 0.05, 0.03, t * KitMesh.xf(Vector3(0, 0, 0.21), Vector3(90, 0, 0)), 0.008, 14)

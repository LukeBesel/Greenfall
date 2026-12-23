extends RefCounted
## Every model of the Engine Nine chapter (engine_nine.gd). The engine, its wagons and the track are
## made here; what stands beside the rails is in rail_yard_props.gd and handed on at the end.
##
## Vehicles: origin in the middle at rail top height, -Z ahead, +Y up. "Front" and "Rear" are the
## coupler faces (their -Z looks away from the vehicle). meta "wheels": Array[Node3D] of wheelsets,
## each turned about its own X by metres / meta "wheel_r"; roll() does that.
## Beside the rails: y = 0 is the ground, rail tops are RAIL over it, -Z along the track.

const Yard := preload("res://planet/planets/anvil/rail_yard_props.gd")

const RAIL: float = Yard.RAIL
const KINDS: Array[String] = Yard.KINDS
const LEVER_RAD: float = Yard.LEVER_RAD
const ARM_GO_RAD: float = Yard.ARM_GO_RAD
const DOOR_RAD: float = Yard.DOOR_RAD
const ENGINE_LEN: float = 8.0
const WAGON_LEN: float = 6.4
const GAUGE: float = 1.44         # between the rails' inner faces
const COUPLER_Y: float = 0.72
const POT_BAYS: Array[float] = [-1.62, 0.0, 1.62]  # z of the pot wagon's bays, Load0 to Load2
const SEAT := Vector3(0, 1.3, 1.62)  # Lumi's soles, on the driver's box
const SEE_M: float = 420.0        # a train is seen from far off

const HEAD_X: float = GAUGE * 0.5 + 0.035  # the middle of a rail's head
const WHEEL_R: float = 0.44
const AXLE_Z: float = 1.5
const WAGON_WHEEL_R: float = 0.39
const WAGON_AXLE_Z: float = 1.35
const SLEEPER_M: float = 0.66
const TRACK_SEE_M: float = 220.0


## Turns a vehicle's wheels as if it had rolled `metres` (its place along the track will do).
static func roll(vehicle: Node3D, metres: float) -> void:
	var a: float = -fposmod(metres / float(vehicle.get_meta("wheel_r")), TAU)
	for w: Node3D in vehicle.get_meta("wheels"):
		w.rotation.x = a


## How full the water wagon is, 0 to 1: the green column in its gauge glasses.
static func set_level(wagon_: Node3D, k: float) -> void:
	var level: Node3D = wagon_.get_node("Level")
	level.scale.y = clampf(k, 0.01, 1.0)
	level.visible = k > 0.01


# --- Engine Nine -----------------------------------------------------------------------------

static func engine() -> Node3D:
	var root := Node3D.new()
	root.name = "EngineNine"
	var b: KitMesh.Builder = Yard.builder(9)
	_engine_frame(b)
	_hood(b)
	_deck_things(b)
	_cab(b)
	_controls(b)
	_drivers_things(b)
	Yard.node(b, root, "Body", "engine", SEE_M)
	_plough(root)
	_engine_lamps(root)
	_wheels(root, WHEEL_R, AXLE_Z, 28)
	_ends(root, ENGINE_LEN)
	Yard.part(root, "Seat", SEAT)
	Yard.part(root, "Look", Vector3(0, 2.35, -0.9))
	Yard.part(root, "Smoke", Vector3(0, 2.56, -2.36))
	Yard.part(root, "Shelf", Vector3(-0.62, 1.86, 0.72))  # the driver's book lies here
	return root


static func _ends(root: Node3D, length: float) -> void:
	Yard.part(root, "Front", Vector3(0, COUPLER_Y, -length * 0.5))
	Yard.part(root, "Rear", Vector3(0, COUPLER_Y, length * 0.5)).rotation.y = PI


## Two wheelsets: flanged tyre, spokes, a balance weight, a cream mark across tyre and rim so that
## the turning shows.
static func _wheels(root: Node3D, r: float, axle_z: float, sides: int) -> void:
	var b: KitMesh.Builder = Yard.builder(80 + sides)
	Yard.bar(b, "dark_steel", Vector3(-0.98, 0, 0), Vector3(0.98, 0, 0), 0.06, 10)
	for s: float in [-1.0, 1.0]:
		var t := Transform3D(Basis(Vector3.BACK, -PI * 0.5 * s), Vector3(s * (HEAD_X - 0.075), 0, 0))  # +Y points outwards
		b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(r - 0.075, 0.0, 0), Vector3(r + 0.03, 0.0, 1), Vector3(r + 0.03, 0.022, 1), Vector3(r + 0.004, 0.036, 0)]), sides), t)
		b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(r + 0.004, 0.036, 0), Vector3(r, 0.125, 0)]), sides), t)
		b.add("paint:black", KitMesh.lathe(PackedVector3Array([Vector3(r, 0.125, 1), Vector3(r - 0.05, 0.13, 1), Vector3(r - 0.075, 0.105, 0), Vector3(r - 0.075, 0.0, 1)]), sides), t)
		b.add("paint:oxide", KitMesh.lathe(PackedVector3Array([Vector3(0.12, 0.0, 0), Vector3(0.12, 0.13, 1), Vector3(0.085, 0.17, 1), Vector3(0, 0.17, 0)]), 12), t)
		var spokes: int = 8 if sides > 20 else 6
		for k: int in spokes:
			var spoke: Transform3D = t * Yard.x(Vector3.ZERO, Vector3(0, k * 360.0 / spokes, 0))
			Yard.box(b, "paint:oxide", Vector3(r - 0.15, 0.05, 0.055), spoke * Yard.x(Vector3((r + 0.03) * 0.5, 0.06, 0)), 0.012 if sides > 20 else 0.0)
		var weight: PackedVector2Array = Yard.oval(Vector2.ZERO, Vector2.ONE * (r - 0.07), 58.0, 122.0, 6)
		b.add("paint:oxide", AnvilHubs.prism(weight, 0.05), t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.085, 0)))
		Yard.box(b, "paint:cream", Vector3(0.075, 0.012, 0.05), t * Yard.x(Vector3(r - 0.034, 0.128, 0)), 0.004)
	var mesh: MeshInstance3D = Yard.node(b, root, "Wheels", "engine", SEE_M)
	root.remove_child(mesh)
	var sets: Array[Node3D] = []
	for z: float in [-axle_z, axle_z]:
		var axle: Node3D = Yard.part(root, "Wheels%d" % sets.size(), Vector3(0, r, z))
		axle.add_child(mesh.duplicate())
		sets.append(axle)
	mesh.free()
	root.set_meta("wheels", sets)
	root.set_meta("wheel_r", r)


## Axle boxes in their guides, each carried by a pair of coil springs, and the brake blocks.
static func _running_gear(b: KitMesh.Builder, r: float, axle_z: float, sill_y: float, fine: bool) -> void:
	for z: float in [-axle_z, axle_z]:
		for s: float in [-1.0, 1.0]:
			var c := Vector3(s * 0.99, r, z)
			Yard.box(b, "paint:black", Vector3(0.17, 0.25, 0.25), Yard.x(c), 0.03)
			Yard.bar(b, "paint:oxide", c + Vector3(s * 0.08, 0, 0), c + Vector3(s * 0.13, 0, 0), 0.09, 12 if fine else 9)
			b.add("steel", KitMesh.bolt(0.022, 0.02), Transform3D(Basis(Vector3.BACK, -PI * 0.5 * s), c + Vector3(s * 0.13, 0, 0)))
			Yard.box(b, "paint:black", Vector3(0.12, 0.05, 0.72), Yard.x(c - Vector3(0, 0.13, 0)), 0.012 if fine else 0.0)
			for q: float in [-1.0, 1.0]:
				Yard.box(b, "paint:black", Vector3(0.1, sill_y - r + 0.16, 0.04), Yard.x(Vector3(c.x, (sill_y + r - 0.12) * 0.5, z + q * 0.15)), 0.008 if fine else 0.0)
				var foot := Vector3(c.x, r - 0.105, z + q * 0.265)
				Yard.spring(b, "paint:ochre", foot, sill_y - foot.y, 0.062, 0.016, 4.5 if fine else 3.0, 5 if fine else 4)
				Yard.bar(b, "steel", foot, Vector3(foot.x, sill_y, foot.z), 0.018, 6)
				if not fine and q * z > 0.0:
					continue  # wagons are braked on the inner side only
				var shoe := Vector3(s * (HEAD_X + 0.0), r + 0.02, z + q * (r + 0.05))
				Yard.box(b, "rusty", Vector3(0.1, 0.24, 0.07), Yard.x(shoe, Vector3(q * 4.0, 0, 0)), 0.015 if fine else 0.0)
				Yard.bar(b, "paint:black", shoe, Vector3(shoe.x, sill_y + 0.05, shoe.z + q * 0.03), 0.022, 6)


## Side sills, beams, buffers, couplers: the same iron under every vehicle, half = half its length.
static func _chassis(b: KitMesh.Builder, half: float, sill_y: float, sill_h: float, beam: String) -> void:
	var fine: bool = half > 3.5
	var end: float = half - 0.52
	for s: float in [-1.0, 1.0]:
		Yard.box(b, "paint:black", Vector3(0.045, sill_h, end * 2.0), Yard.x(Vector3(s * 0.99, sill_y + sill_h * 0.5, 0)), 0.01)
		for y: float in [sill_y + 0.016, sill_y + sill_h - 0.016]:
			Yard.box(b, "paint:black", Vector3(0.12, 0.032, end * 2.0), Yard.x(Vector3(s * 1.03, y, 0)), 0.008 if fine else 0.0)
		Yard.rivets(b, "paint:black", Vector3(s * 1.012, sill_y + sill_h * 0.5, -end + 0.15), Vector3(s * 1.012, sill_y + sill_h * 0.5, end - 0.15), Vector3(s, 0, 0), 0.3 if fine else 0.55, 0.02)
	Yard.box(b, "paint:black", Vector3(1.9, 0.06, end * 1.9), Yard.x(Vector3(0, sill_y + sill_h - 0.06, 0)), 0.0)
	for f: float in [-1.0, 1.0]:
		var z: float = f * (end + 0.04)
		Yard.box(b, beam, Vector3(2.3, 0.4, 0.09), Yard.x(Vector3(0, 0.78, z)), 0.018)
		for y: float in [0.64, 0.92]:
			Yard.rivets(b, beam, Vector3(-1.07, y, z + f * 0.045), Vector3(1.07, y, z + f * 0.045), Vector3(0, 0, f), 0.214 if fine else 0.43, 0.018)
		var out := Basis(Vector3.RIGHT, PI * 0.5 * f)
		for s: float in [-1.0, 1.0]:
			var at := Vector3(s * 0.8, 0.8, z + f * 0.04)
			b.add("paint:black", KitMesh.lathe(PackedVector3Array([Vector3(0.17, 0, 1), Vector3(0.17, 0.03, 1), Vector3(0.115, 0.05, 0), Vector3(0.1, 0.24, 0), Vector3(0.115, 0.26, 1), Vector3(0.06, 0.26, 1)]), 14 if fine else 9), Transform3D(out, at))
			b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.055, 0.2, 0), Vector3(0.055, 0.36, 0)]), 10 if fine else 7), Transform3D(out, at))
			b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0.355, 0), Vector3(0.19, 0.375, 1), Vector3(0.2, 0.395, 1), Vector3(0.15, 0.42, 0), Vector3(0, 0.43, 0)]), 18 if fine else 12), Transform3D(out, at))
		# Pin and pocket coupler: a flared iron mouth, a link in it, the pin on its chain.
		var tip: float = f * half
		Yard.box(b, "paint:black", Vector3(0.15, 0.15, 0.36), Yard.x(Vector3(0, COUPLER_Y, tip - f * 0.3)), 0.02)
		Yard.box(b, "dark_steel", Vector3(0.3, 0.07, 0.17), Yard.x(Vector3(0, COUPLER_Y + 0.1, tip - f * 0.09)), 0.025)
		Yard.box(b, "dark_steel", Vector3(0.3, 0.07, 0.17), Yard.x(Vector3(0, COUPLER_Y - 0.1, tip - f * 0.09)), 0.025)
		for s: float in [-1.0, 1.0]:
			Yard.box(b, "dark_steel", Vector3(0.06, 0.2, 0.16), Yard.x(Vector3(s * 0.12, COUPLER_Y, tip - f * 0.095)), 0.02)
		Yard.bar(b, "steel", Vector3(0, COUPLER_Y - 0.15, tip - f * 0.08), Vector3(0, COUPLER_Y + 0.21, tip - f * 0.08), 0.022, 8)
		b.add("steel", AnvilOutskirts._ring(0.035, 0.008, 8 if fine else 5), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, COUPLER_Y + 0.24, tip - f * 0.08)))
		if fine:
			b.tube("dark_steel", PackedVector3Array([Vector3(0.02, COUPLER_Y + 0.21, tip - f * 0.09), Vector3(0.1, COUPLER_Y + 0.13, tip - f * 0.2), Vector3(0.16, COUPLER_Y + 0.2, z + f * 0.05)]), 0.007, 4)
		# Brake hose
		b.tube("rubber", PackedVector3Array([Vector3(0.36, 0.72, z + f * 0.05), Vector3(0.37, 0.66, z + f * 0.2), Vector3(0.36, 0.5, z + f * 0.27), Vector3(0.3, 0.42, z + f * 0.22)]), 0.024, 6 if fine else 4, 0.08 if fine else 0.0)
		b.add("brass", AnvilOutskirts.plain_cyl(0.034, 0.05, 8), Yard.x(Vector3(0.285, 0.4, z + f * 0.205), Vector3(-f * 28.0, 0, -52)))


static func _engine_frame(b: KitMesh.Builder) -> void:
	_chassis(b, 4.0, 0.62, 0.28, "paint:oxide")
	_running_gear(b, WHEEL_R, AXLE_Z, 0.62, true)
	Yard.box(b, "tread", Vector3(2.34, 0.045, 6.98), Yard.x(Vector3(0, 0.93, 0)), 0.012)
	for s: float in [-1.0, 1.0]:
		Yard.box(b, "paint:oxide", Vector3(0.02, 0.05, 6.9), Yard.x(Vector3(s * 1.175, 0.93, 0)), 0.006)
	# Battery boxes between the wheels, one lid from another engine, and the cables up into the hood.
	for s: float in [-1.0, 1.0]:
		Yard.box(b, "paint:green_old", Vector3(0.3, 0.4, 1.56), Yard.x(Vector3(s * 0.98, 0.4, 0)), 0.03)
		for k: int in 3:
			var key: String = "paint:primer" if s > 0.0 and k == 1 else "paint:green"
			var z: float = (k - 1) * 0.51
			Yard.box(b, key, Vector3(0.03, 0.31, 0.46), Yard.x(Vector3(s * 1.14, 0.4, z)), 0.01)
			Yard.box(b, "steel", Vector3(0.03, 0.09, 0.03), Yard.x(Vector3(s * 1.165, 0.47, z)), 0.008)
			for v: int in 3:
				Yard.box(b, "paint:black", Vector3(0.012, 0.014, 0.28), Yard.x(Vector3(s * 1.158, 0.3 + v * 0.045, z)), 0.004)
		Yard.box(b, "dark_steel", Vector3(0.34, 0.03, 1.62), Yard.x(Vector3(s * 0.98, 0.19, 0)), 0.008)
		b.tube("rubber", PackedVector3Array([Vector3(s * 1.0, 0.58, 0.7), Vector3(s * 1.09, 0.72, 0.86), Vector3(s * 1.09, 0.95, 0.94), Vector3(s * 0.9, 1.02, 0.6), Vector3(s * 0.71, 1.12, 0.42)]), 0.022, 6, 0.09)
		# Steps up to the cab
		for y: float in [0.2, 0.52]:
			Yard.plank(b, Vector3(0.24, 0.035, 0.46), Yard.x(Vector3(s * 1.13, y, 2.38)))
		for z: float in [2.16, 2.6]:
			Yard.box(b, "paint:black", Vector3(0.035, 0.76, 0.045), Yard.x(Vector3(s * 1.08, 0.54, z)), 0.008)
		# Sand pipe
		b.tube("dark_steel", PackedVector3Array([Vector3(s * 0.76, 0.9, -2.2), Vector3(s * 0.76, 0.5, -2.16), Vector3(s * 0.76, 0.12, -1.98)]), 0.02, 6, 0.1)


## The hood's outline, inset by `d` all round but at its foot.
static func _hood_row(d: float, z: float) -> PackedVector3Array:
	var w: float = 0.72 - d
	var top: float = 1.98 - d
	var r: float = 0.24
	var out := PackedVector3Array([Vector3(-w, 0.95, z), Vector3(-w, 1.35, z)])
	for k: int in 6:
		var a: float = PI - PI * 0.5 * k / 5.0
		out.append(Vector3(-w + r + cos(a) * r, top - r + sin(a) * r, z))
	out.append(Vector3(0, top + 0.02, z))
	for k: int in 6:
		var a: float = PI * 0.5 - PI * 0.5 * k / 5.0
		out.append(Vector3(w - r + cos(a) * r, top - r + sin(a) * r, z))
	out.append(Vector3(w, 1.35, z))
	out.append(Vector3(w, 0.95, z))
	return out


static func _hood(b: KitMesh.Builder) -> void:
	# One bent sheet in two lengths, the front rolled in round the nose.
	var rows: Array[PackedVector3Array] = []
	for k: int in 6:
		var a: float = PI * 0.5 * k / 5.0
		rows.append(_hood_row(0.15 * (1.0 - sin(a)), -3.06 + 0.15 * (1.0 - cos(a))))
	rows.append(_hood_row(0.0, -1.3))
	b.add("paint:green", Yard.sheet(rows, 0.02, Vector3(0, 1.4, -2.0)))
	var back: Array[PackedVector3Array] = [_hood_row(-0.012, -1.36), _hood_row(-0.012, 0.0), _hood_row(-0.012, 0.47)]
	b.add("paint:green", Yard.sheet(back, 0.02, Vector3(0, 1.4, -0.4)))
	var face := PackedVector2Array()
	for p: Vector3 in _hood_row(0.15, 0.0):
		face.append(Vector2(p.x, p.y))
	b.add("paint:green", AnvilHubs.prism(face, 0.03), Yard.x(Vector3(0, 0, -3.047)))
	for s: float in [-1.0, 1.0]:
		Yard.rivets(b, "paint:green", Vector3(s * 0.734, 1.0, -1.32), Vector3(s * 0.734, 1.72, -1.32), Vector3(s, 0, 0), 0.09)
		Yard.rivets(b, "paint:green", Vector3(s * 0.722, 1.0, -2.88), Vector3(s * 0.722, 1.0, -1.4), Vector3(s, 0, 0), 0.105)
		Yard.rivets(b, "paint:green", Vector3(s * 0.734, 1.0, -1.25), Vector3(s * 0.734, 1.0, 0.4), Vector3(s, 0, 0), 0.105)
		Yard.rivets(b, "paint:green", Vector3(s * 0.4, 2.005, -1.3), Vector3(s * 0.08, 2.012, -1.3), Vector3.UP, 0.09)
		Yard.box(b, "paint:black", Vector3(0.05, 0.05, 3.5), Yard.x(Vector3(s * 0.735, 0.965, -1.27)), 0.012)
		_hood_doors(b, s)
	_nose(b)
	# Resistor box: wire mesh over slats, warm air out of the short stack in front of it.
	Yard.box(b, "paint:green_old", Vector3(0.84, 0.13, 1.14), Yard.x(Vector3(0, 2.05, -0.62)), 0.02)
	Yard.box(b, "paint:black", Vector3(0.7, 0.02, 1.0), Yard.x(Vector3(0, 2.115, -0.62)), 0.005)
	for k: int in 11:
		Yard.box(b, "rusty" if k in [3, 4] else "paint:iron", Vector3(0.7, 0.03, 0.05), Yard.x(Vector3(0, 2.13, -1.07 + k * 0.09), Vector3(32, 0, 0)), 0.006)
	Yard.box(b, "paint:green_old", Vector3(0.05, 0.03, 1.02), Yard.x(Vector3(0, 2.15, -0.62)), 0.006)
	b.add("paint:black", KitMesh.lathe(PackedVector3Array([Vector3(0.21, 0, 1), Vector3(0.21, 0.03, 1), Vector3(0.13, 0.07, 0), Vector3(0.115, 0.36, 0), Vector3(0.15, 0.4, 1), Vector3(0.155, 0.47, 1), Vector3(0.12, 0.47, 1), Vector3(0.1, 0.2, 0), Vector3(0, 0.18, 0)]), 16), Yard.x(Vector3(0, 1.98, -2.36)))
	b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.127, 0.2, 0), Vector3(0.132, 0.215, 1), Vector3(0.126, 0.23, 0)]), 16), Yard.x(Vector3(0, 1.98, -2.36)))
	for k: int in 6:
		var a: float = TAU * k / 6.0
		b.add("steel", KitMesh.bolt(0.016, 0.018), Yard.x(Vector3(cos(a) * 0.18, 2.008, -2.36 + sin(a) * 0.18)))
	# A patch: thinner plate, too many rivets, painted with what was left in the tin.
	Yard.box(b, "paint:green_new", Vector3(0.46, 0.012, 0.42), Yard.x(Vector3(0.12, 2.006, -1.72), Vector3(0, 7, 0)), 0.004)
	for q: Array in [[Vector3(-0.2, 0, -0.18), Vector3(0.2, 0, -0.18)], [Vector3(-0.2, 0, 0.18), Vector3(0.2, 0, 0.18)]]:
		var t: Transform3D = Yard.x(Vector3(0.12, 2.012, -1.72), Vector3(0, 7, 0))
		Yard.rivets(b, "steel", t * (q[0] as Vector3), t * (q[1] as Vector3), Vector3.UP, 0.066, 0.012)
	# Bell on its bracket before the windows
	for s: float in [-1.0, 1.0]:
		Yard.bar(b, "paint:black", Vector3(s * 0.15, 1.99, 0.2), Vector3(s * 0.12, 2.3, 0.2), 0.016, 6)
	Yard.bar(b, "steel", Vector3(-0.14, 2.29, 0.2), Vector3(0.14, 2.29, 0.2), 0.014, 6)
	b.add("brass", KitMesh.lathe(PackedVector3Array([Vector3(0.0, 0.19, 0), Vector3(0.05, 0.18, 0), Vector3(0.07, 0.12, 0), Vector3(0.085, 0.05, 0), Vector3(0.12, 0.0, 1), Vector3(0.1, 0.0, 1), Vector3(0.06, 0.1, 0)]), 16), Yard.x(Vector3(0, 2.1, 0.2)))
	b.add("steel", KitMesh.pebble(1), Transform3D(Basis().scaled(Vector3.ONE * 0.028), Vector3(0, 2.08, 0.2)))


## Side doors: raised plates on strap hinges with louvres and a latch. One came off another engine.
static func _hood_doors(b: KitMesh.Builder, s: float) -> void:
	var turn := Basis(Vector3.UP, PI * 0.5 * s)  # +Z of a door looks outwards
	for k: int in 3:
		var z: float = -2.36 + k * 1.02 + (0.1 if k > 0 else 0.0)
		var t := Transform3D(turn, Vector3(s * (0.725 if k == 0 else 0.738), 1.37, z))
		var key: String = "paint:primer" if s < 0.0 and k == 2 else "paint:green"
		Yard.box(b, key, Vector3(0.9, 0.6, 0.024), t * Yard.x(Vector3(0, 0, 0.012)), 0.008)
		for q: float in [-0.3, 0.3]:
			Yard.box(b, "paint:black", Vector3(0.05, 0.2, 0.014), t * Yard.x(Vector3(q, 0.21, 0.029)), 0.004)
			Yard.bar(b, "steel", t * Vector3(q - 0.045, 0.312, 0.028), t * Vector3(q + 0.045, 0.312, 0.028), 0.016, 6)
			b.add("steel", KitMesh.bolt(0.012, 0.01), t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(q, 0.15, 0.035)))
		Yard.box(b, "steel", Vector3(0.035, 0.09, 0.02), t * Yard.x(Vector3(0.05, -0.235, 0.03), Vector3(0, 0, 24)), 0.006)
		Yard.rivets(b, key, t * Vector3(-0.42, -0.27, 0.024), t * Vector3(0.42, -0.27, 0.024), Vector3(s, 0, 0), 0.12, 0.012)
		if k == 1 and s < 0.0:
			# Rusted through once: a plate over it, four bolts
			Yard.box(b, "paint:green_new", Vector3(0.5, 0.3, 0.014), t * Yard.x(Vector3(-0.06, -0.02, 0.03), Vector3(0, 0, -3)), 0.004)
			for q: Vector2 in [Vector2(-0.28, -0.14), Vector2(0.16, -0.15), Vector2(0.16, 0.1), Vector2(-0.27, 0.11)]:
				b.add("steel", KitMesh.bolt(0.016, 0.014), t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(q.x, q.y, 0.036)))
			continue
		for v: int in 5:
			Yard.box(b, key, Vector3(0.56, 0.05, 0.02), t * Yard.x(Vector3(0, -0.15 + v * 0.066, 0.034), Vector3(28, 0, 0)), 0.006)
			Yard.box(b, "paint:ink", Vector3(0.55, 0.014, 0.012), t * Yard.x(Vector3(0, -0.182 + v * 0.066, 0.026)), 0.003)
	# Handrail along the hood on forged knobs
	var pts := PackedVector3Array([Vector3(s * 0.7, 1.8, -2.92), Vector3(s * 0.82, 1.8, -2.86), Vector3(s * 0.82, 1.8, 0.34)])
	b.tube("steel", pts, 0.018, 7, 0.05)
	for k: int in 4:
		Yard.bar(b, "steel", Vector3(s * 0.7, 1.78, -2.6 + k * 0.93), Vector3(s * 0.82, 1.8, -2.6 + k * 0.93), 0.013, 6)


## Grille and the pair of round lamps. Their light is in "Lamps".
static func _nose(b: KitMesh.Builder) -> void:
	Yard.box(b, "paint:black", Vector3(0.44, 0.66, 0.03), Yard.x(Vector3(0, 1.4, -3.07)), 0.01)
	for s: float in [-1.0, 1.0]:
		Yard.box(b, "paint:green_old", Vector3(0.05, 0.74, 0.07), Yard.x(Vector3(s * 0.23, 1.4, -3.09)), 0.015)
		Yard.box(b, "paint:green_old", Vector3(0.51, 0.05, 0.07), Yard.x(Vector3(0, 1.4 + s * 0.36, -3.09)), 0.015)
		Yard.rivets(b, "paint:green", Vector3(s * 0.5, 1.02, -3.062), Vector3(s * 0.5, 1.26, -3.062), Vector3.FORWARD, 0.08, 0.014)
		var c := Vector3(s * 0.42, 1.56, -3.06)
		var out := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), c)
		b.add("paint:green_old", KitMesh.lathe(PackedVector3Array([Vector3(0.09, 0.0, 0), Vector3(0.15, 0.05, 0), Vector3(0.172, 0.12, 0), Vector3(0.172, 0.2, 0)]), 20), out)
		b.add("brass", KitMesh.lathe(PackedVector3Array([Vector3(0.172, 0.18, 1), Vector3(0.19, 0.19, 1), Vector3(0.19, 0.235, 1), Vector3(0.165, 0.245, 1), Vector3(0.155, 0.225, 1)]), 22), out)
		b.add("tinware", KitMesh.lathe(PackedVector3Array([Vector3(0.158, 0.225, 0), Vector3(0.1, 0.15, 0), Vector3(0.03, 0.12, 0), Vector3(0, 0.12, 0)]), 18), out)
		b.add("glass", Yard.lens(0.158, 0.035), out * Yard.x(Vector3(0, 0.225, 0)))
		Yard.box(b, "paint:black", Vector3(0.05, 0.14, 0.08), Yard.x(c + Vector3(0, -0.21, -0.05), Vector3(-20, 0, 0)), 0.01)
	for k: int in 9:
		Yard.box(b, "paint:green" if k != 6 else "steel", Vector3(0.022, 0.64, 0.035), Yard.x(Vector3(-0.176 + k * 0.044, 1.4, -3.095), Vector3(0, 0, 3.0 if k == 6 else 0.0)), 0.006)
	Yard.nine(b, Yard.x(Vector3(0.44, 1.18, -3.062), Vector3(0, 180, 0)), 0.2)


## What lies on the running boards beside the hood.
static func _deck_things(b: KitMesh.Builder) -> void:
	# Tool chest, left
	var t: Transform3D = Yard.x(Vector3(-0.95, 0.955, -0.62))
	for k: int in 2:
		Yard.plank(b, Vector3(0.3, 0.13, 0.86), t * Yard.x(Vector3(0, 0.075 + k * 0.135, 0)))
	Yard.plank(b, Vector3(0.33, 0.035, 0.9), t * Yard.x(Vector3(0, 0.3, 0)))
	for z: float in [-0.3, 0.3]:
		Yard.box(b, "dark_steel", Vector3(0.345, 0.32, 0.04), t * Yard.x(Vector3(0, 0.163, z)), 0.006)
	Yard.box(b, "brass", Vector3(0.014, 0.07, 0.06), t * Yard.x(Vector3(-0.166, 0.25, 0)), 0.004)
	# Rolled sheet in two straps, right; a jack handle beside it
	b.add("canvas", KitMesh.bevel_cylinder(0.115, 1.25, 0.03, 12), Yard.x(Vector3(0.95, 1.07, -1.95), Vector3(90, 0, 0)))
	b.add("canvas", KitMesh.bevel_cylinder(0.05, 1.28, 0.02, 8), Yard.x(Vector3(0.9, 1.15, -1.97), Vector3(90, 0, 0)))
	for z: float in [-1.65, -1.05]:
		b.add("leather", AnvilHubs.ring(0.115, 0.126, 0, 0.045, 14), Yard.x(Vector3(0.95, 1.07, z), Vector3(90, 0, 0)))
	Yard.bar(b, "steel", Vector3(1.1, 0.975, -2.2), Vector3(1.09, 0.975, -0.6), 0.016, 6)
	# Oil can with a long spout, and the watering can that has no business on a works engine
	var oil: Transform3D = Yard.x(Vector3(-0.95, 0.955, -1.42), Vector3(0, 30, 0))
	b.add("brass", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.085, 0, 1), Vector3(0.085, 0.1, 0), Vector3(0.03, 0.19, 0), Vector3(0.022, 0.22, 1), Vector3(0, 0.22, 0)]), 12), oil)
	b.tube("brass", PackedVector3Array([oil * Vector3(0.05, 0.13, 0), oil * Vector3(0.14, 0.24, 0), oil * Vector3(0.26, 0.3, 0)]), 0.009, 5, 0.05)
	watering_can(b, Yard.x(Vector3(0.96, 0.955, -0.28), Vector3(0, -64, 0)))


static func watering_can(b: KitMesh.Builder, t: Transform3D) -> void:
	b.add("tinware", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.12, 0, 1), Vector3(0.115, 0.02, 0), Vector3(0.105, 0.22, 0), Vector3(0.112, 0.235, 1), Vector3(0.1, 0.235, 1), Vector3(0.095, 0.05, 0), Vector3(0, 0.05, 0)]), 16), t)
	b.tube("tinware", PackedVector3Array([t * Vector3(0.09, 0.06, 0), t * Vector3(0.2, 0.15, 0), t * Vector3(0.31, 0.3, 0)]), 0.017, 7, 0.06)
	b.add("tinware", KitMesh.lathe(PackedVector3Array([Vector3(0.015, 0, 0), Vector3(0.05, 0.05, 1), Vector3(0, 0.06, 0)]), 10), t * Transform3D(Basis(Vector3.BACK, -0.75), Vector3(0.3, 0.285, 0)))
	b.tube("tinware", PackedVector3Array([t * Vector3(0.08, 0.23, 0), t * Vector3(0.05, 0.35, 0), t * Vector3(-0.1, 0.34, 0), t * Vector3(-0.17, 0.2, 0), t * Vector3(-0.1, 0.06, 0)]), 0.011, 6, 0.08)


static func _cab(b: KitMesh.Builder) -> void:
	# Front wall with the two windows over the hood
	Yard.box(b, "paint:green", Vector3(2.02, 1.06, 0.035), Yard.x(Vector3(0, 1.48, 0.49)), 0.01)
	Yard.box(b, "paint:green", Vector3(2.02, 0.12, 0.05), Yard.x(Vector3(0, 2.86, 0.49)), 0.012)
	for s: float in [-1.0, 1.0]:
		var c := Vector3(s * 0.49, 2.41, 0.49)
		for q: float in [-1.0, 1.0]:
			Yard.plank(b, Vector3(0.07, 0.82, 0.06), Yard.x(c + Vector3(q * 0.405, 0, 0)))
			Yard.plank(b, Vector3(0.88, 0.065, 0.06), Yard.x(c + Vector3(0, q * 0.385, 0)))
		Yard.box(b, "glass", Vector3(0.76, 0.72, 0.008), Yard.x(c), 0.002)
		Yard.rivets(b, "paint:green", Vector3(s * 0.79, 1.02, 0.472), Vector3(s * 0.79, 1.94, 0.472), Vector3.FORWARD, 0.115)
	Yard.bar(b, "steel", Vector3(-0.49, 2.82, 0.44), Vector3(-0.38, 2.2, 0.445), 0.009, 5)  # wiper
	Yard.box(b, "rubber", Vector3(0.018, 0.4, 0.012), Yard.x(Vector3(-0.42, 2.3, 0.45), Vector3(0, 0, 10)), 0.003)
	# Posts
	for s: float in [-1.0, 1.0]:
		for z: float in [0.5, 2.46]:
			Yard.box(b, "paint:green", Vector3(0.075, 2.0, 0.012), Yard.x(Vector3(s * 0.985, 1.95, z + (0.03 if z > 1.0 else -0.03))), 0.004)
			Yard.box(b, "paint:green", Vector3(0.012, 2.0, 0.075), Yard.x(Vector3(s * 1.017, 1.95, z)), 0.004)
		Yard.box(b, "paint:green", Vector3(0.04, 0.09, 1.98), Yard.x(Vector3(s * 0.99, 2.9, 1.48)), 0.01)
		Yard.bar(b, "paint:green", Vector3(s * 0.99, 2.62, 0.52), Vector3(s * 0.99, 2.88, 0.8), 0.018, 6)
		Yard.bar(b, "paint:green", Vector3(s * 0.99, 2.62, 2.44), Vector3(s * 0.99, 2.88, 2.16), 0.018, 6)
		# Side sheet with the number, an arm rest of worn wood on it, the way in ahead of it
		Yard.box(b, "paint:green", Vector3(0.026, 0.8, 1.2), Yard.x(Vector3(s * 1.0, 1.36, 1.92)), 0.009)
		Yard.box(b, "paint:black", Vector3(0.036, 0.04, 1.2), Yard.x(Vector3(s * 1.004, 0.985, 1.92)), 0.008)
		Yard.plank(b, Vector3(0.12, 0.045, 1.24), Yard.x(Vector3(s * 1.0, 1.78, 1.92)))
		for z: float in [1.37, 2.47]:
			Yard.rivets(b, "paint:green", Vector3(s * 1.013, 1.04, z), Vector3(s * 1.013, 1.72, z), Vector3(s, 0, 0), 0.1)
		Yard.nine(b, Yard.x(Vector3(s * 1.0135, 1.37, 1.92), Vector3(0, 90.0 * s, 0)), 0.58)
		for z: float in [0.6, 1.3]:
			b.tube("steel", PackedVector3Array([Vector3(s * 1.02, 1.12, z), Vector3(s * 1.1, 1.14, z), Vector3(s * 1.1, 1.72, z), Vector3(s * 1.02, 1.74, z)]), 0.015, 6, 0.04)
	# Tail sheet, low enough to look over
	Yard.box(b, "paint:green", Vector3(2.0, 0.66, 0.026), Yard.x(Vector3(0, 1.29, 2.5)), 0.009)
	Yard.plank(b, Vector3(2.04, 0.045, 0.11), Yard.x(Vector3(0, 1.64, 2.5)))
	Yard.rivets(b, "paint:green", Vector3(-0.94, 1.03, 2.513), Vector3(0.94, 1.03, 2.513), Vector3.BACK, 0.117)
	Yard.rivets(b, "paint:green", Vector3(-0.94, 1.56, 2.513), Vector3(0.94, 1.56, 2.513), Vector3.BACK, 0.117)
	Yard.nine(b, Yard.x(Vector3(0.0, 1.3, 2.5135)), 0.44)
	Yard.box(b, "paint:primer", Vector3(0.4, 0.3, 0.012), Yard.x(Vector3(0.64, 1.26, 2.519), Vector3(0, 0, 4)), 0.004)
	for q: Vector2 in [Vector2(0.48, 1.13), Vector2(0.82, 1.15), Vector2(0.8, 1.4), Vector2(0.46, 1.38)]:
		b.add("steel", KitMesh.bolt(0.015, 0.013), Yard.x(Vector3(q.x, q.y, 2.525), Vector3(90, 0, 0)))
	b.add("paint:black", KitMesh.lathe(PackedVector3Array([Vector3(0.075, 0, 0), Vector3(0.085, 0.1, 1), Vector3(0.07, 0.1, 1)]), 14), Yard.x(Vector3(-0.78, 1.38, 2.51), Vector3(90, 0, 0)))
	b.add("paint:red", Yard.lens(0.07, 0.03), Yard.x(Vector3(-0.78, 1.38, 2.6), Vector3(90, 0, 0)))
	# Shelf behind the cab: a spare coupling link and a sack of potting soil
	Yard.plank(b, Vector3(1.9, 0.04, 0.5), Yard.x(Vector3(0, 0.975, 2.94)))
	var sack := Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, PI * 0.5 - 0.06) * Basis.from_scale(Vector3(0.62, 1.0, 1.0)), Vector3(0.78, 1.1, 2.93))
	b.add("canvas", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.1, 0.01, 1), Vector3(0.18, 0.1, 0), Vector3(0.19, 0.3, 0), Vector3(0.15, 0.44, 0), Vector3(0.045, 0.52, 0), Vector3(0.08, 0.6, 1), Vector3(0, 0.56, 0)]), 12), sack)
	b.add("rope", KitMesh.lathe(PackedVector3Array([Vector3(0.045, 0.5, 0), Vector3(0.062, 0.52, 0), Vector3(0.045, 0.54, 0)]), 9), sack)
	b.add("steel", AnvilOutskirts._ring(0.1, 0.018, 12), Transform3D(Basis.from_scale(Vector3(1, 1, 1.8)), Vector3(-0.42, 1.015, 2.94)))
	_roof(b)


static func _roof_row(z: float, lift: float = 0.0, half: float = 1.19) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k: int in 11:
		var u: float = -1.0 + 0.2 * k
		out.append(Vector3(u * half, 3.12 + lift - 0.19 * pow(absf(u * half / 1.19), 2.2), z))
	return out


## A bent roof of three lapped sheets: the middle one was replaced, one corner patched.
static func _roof(b: KitMesh.Builder) -> void:
	var inner := Vector3(0, 1.0, 1.5)
	b.add("paint:green_old", Yard.sheet([_roof_row(0.2), _roof_row(1.02)] as Array[PackedVector3Array], 0.018, inner))
	b.add("paint:slate", Yard.sheet([_roof_row(0.96, 0.016), _roof_row(1.84, 0.016)] as Array[PackedVector3Array], 0.018, inner))
	b.add("paint:green_old", Yard.sheet([_roof_row(1.78), _roof_row(2.56)] as Array[PackedVector3Array], 0.018, inner))
	for z: float in [0.99, 1.81]:
		for k: int in 15:
			var px: float = -1.1 + k * 0.157
			_stud(b, "steel" if k % 4 == 1 else "paint:green_old", Vector3(px, 3.138 - 0.19 * pow(absf(px / 1.19), 2.2), z), Vector3.UP, 0.015)
	var edge := PackedVector3Array()
	for q: Vector2 in [Vector2(-1.19, 0.2), Vector2(-1.19, 2.56)]:
		edge.append(Vector3(q.x, 2.925, q.y))
	b.tube("paint:black", edge, 0.02, 6)
	b.tube("paint:black", PackedVector3Array([edge[0] * Vector3(-1, 1, 1), edge[1] * Vector3(-1, 1, 1)]), 0.02, 6)
	for z: float in [0.7, 1.4, 2.1]:
		var bow: PackedVector3Array = _roof_row(z, -0.035, 1.0)
		b.tube("paint:cream", bow, 0.02, 5)
	# Patch over the driver's corner, tarred round its edge
	var t: Transform3D = Yard.x(Vector3(0.62, 3.088, 2.16), Vector3(0, 9, -11.5))
	Yard.box(b, "paint:ink", Vector3(0.58, 0.01, 0.46), t * Yard.x(Vector3(0, -0.004, 0)), 0.004)
	Yard.box(b, "rusty", Vector3(0.5, 0.014, 0.38), t, 0.004)
	for q: float in [-1.0, 1.0]:
		Yard.rivets(b, "steel", t * Vector3(-0.22, 0.006, q * 0.16), t * Vector3(0.22, 0.006, q * 0.16), Vector3.UP, 0.09, 0.012)
	# Turning cowl, and a flat box of moss he never scraped off
	b.add("paint:black", KitMesh.lathe(PackedVector3Array([Vector3(0.17, 0, 1), Vector3(0.17, 0.02, 1), Vector3(0.09, 0.03, 0), Vector3(0.09, 0.12, 0), Vector3(0.17, 0.13, 1), Vector3(0.15, 0.2, 0), Vector3(0.05, 0.25, 0), Vector3(0, 0.255, 0)]), 16), Yard.x(Vector3(-0.35, 3.095, 1.4)))
	# A rolled awning along the left edge, tied down
	b.add("canvas", KitMesh.bevel_cylinder(0.065, 1.9, 0.02, 10), Yard.x(Vector3(-0.93, 3.1, 0.42), Vector3(90, 0, 0)))
	for z: float in [0.7, 1.35, 2.0]:
		b.add("rope", AnvilHubs.ring(0.064, 0.078, 0, 0.02, 10), Yard.x(Vector3(-0.93, 3.1, z), Vector3(90, 0, 0)))


## The driver's place: box and cushion to stand on, controller, brake wheel, gauges.
static func _controls(b: KitMesh.Builder) -> void:
	for k: int in 6:
		Yard.plank(b, Vector3(1.9, 0.03, 0.31), Yard.x(Vector3(0, 0.965, 0.68 + k * 0.32)))
	for y: float in [1.04, 1.16]:
		Yard.plank(b, Vector3(0.86, 0.11, 0.03), Yard.x(Vector3(0, y, 1.27)))
		Yard.plank(b, Vector3(0.86, 0.11, 0.03), Yard.x(Vector3(0, y, 1.97)))
		for s: float in [-1.0, 1.0]:
			Yard.plank(b, Vector3(0.03, 0.11, 0.7), Yard.x(Vector3(s * 0.43, y, 1.62)))
	Yard.plank(b, Vector3(0.92, 0.03, 0.76), Yard.x(Vector3(0, 1.23, 1.62)))
	b.add("leather", KitMesh.bevel_box(Vector3(0.78, 0.06, 0.62), 0.026, 2), Yard.x(Vector3(0, 1.27, 1.62)))
	# Controller: an iron drum with a brass top and a handle worn bright
	var c: Transform3D = Yard.x(Vector3(-0.36, 0.95, 0.76))
	b.add("paint:black", KitMesh.lathe(PackedVector3Array([Vector3(0.18, 0, 1), Vector3(0.18, 0.04, 1), Vector3(0.14, 0.06, 0), Vector3(0.14, 0.92, 0), Vector3(0.17, 0.95, 1), Vector3(0.17, 1.0, 1)]), 16), c)
	b.add("brass", KitMesh.lathe(PackedVector3Array([Vector3(0.165, 1.0, 1), Vector3(0.15, 1.025, 1), Vector3(0, 1.03, 0)]), 16), c)
	Yard.bar(b, "steel", c * Vector3(0, 1.02, 0), c * Vector3(0, 1.1, 0), 0.026, 8)
	Yard.bar(b, "steel", c * Vector3(-0.03, 1.09, -0.01), c * Vector3(0.2, 1.09, 0.1), 0.016, 6)
	Yard.bar(b, "wood", c * Vector3(0.19, 1.08, 0.095), c * Vector3(0.19, 1.2, 0.095), 0.024, 8)
	# Brake wheel on its column
	Yard.bar(b, "paint:black", Vector3(0.42, 0.95, 0.8), Vector3(0.42, 1.95, 0.8), 0.028, 8)
	b.add("steel", AnvilOutskirts._ring(0.17, 0.015, 18), Yard.x(Vector3(0.42, 1.95, 0.8), Vector3(14, 0, 0)))
	for k: int in 3:
		var a: float = PI * k / 3.0
		var d := Vector3(cos(a), sin(a) * 0.24, sin(a)) * 0.17
		Yard.bar(b, "steel", Vector3(0.42, 1.95, 0.8) - d, Vector3(0.42, 1.95, 0.8) + d, 0.01, 5)
	# Three dials on a board, needles by hand
	Yard.plank(b, Vector3(0.62, 0.24, 0.03), Yard.x(Vector3(0.02, 1.84, 0.53)))
	for k: int in 3:
		var t: Transform3D = Yard.x(Vector3(-0.17 + k * 0.19, 1.85, 0.545), Vector3(90, 0, 0))
		b.add("brass", AnvilHubs.ring(0.066, 0.08, 0, 0.03, 16), t)
		b.add("paint:enamel", KitMesh.lathe(PackedVector3Array([Vector3(0.068, 0.012, 0), Vector3(0, 0.013, 0)]), 14), t)
		Yard.brush(b, "paint:ink", Yard.x(Vector3(-0.17 + k * 0.19, 1.85, 0.553)), PackedVector2Array([Vector2(0, -0.015), Vector2(-0.03 + k * 0.025, 0.045)]), 0.009)
	# The shelf for the book
	Yard.plank(b, Vector3(0.36, 0.025, 0.24), Yard.x(Vector3(-0.72, 1.83, 0.63)))
	for px: float in [-0.86, -0.58]:
		Yard.bar(b, "dark_steel", Vector3(px, 1.82, 0.72), Vector3(px, 1.68, 0.52), 0.008, 5)


## Signs that somebody lived with this engine: mug, clay pot, rag, a string of seed packets.
static func _drivers_things(b: KitMesh.Builder) -> void:
	# Tin mug on a hook of bent wire, left rear post, inside
	b.tube("steel", PackedVector3Array([Vector3(-0.98, 2.4, 2.4), Vector3(-0.93, 2.38, 2.38), Vector3(-0.92, 2.33, 2.38), Vector3(-0.945, 2.31, 2.38)]), 0.006, 5, 0.02)
	var mug: Transform3D = Yard.x(Vector3(-0.9, 2.2, 2.4), Vector3(8, 20, -14))
	b.add("tinware", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.055, 0, 1), Vector3(0.058, 0.11, 0), Vector3(0.062, 0.115, 1), Vector3(0.054, 0.115, 1), Vector3(0.05, 0.01, 0), Vector3(0, 0.01, 0)]), 14), mug)
	b.add("paint:navy", KitMesh.lathe(PackedVector3Array([Vector3(0.059, 0.108, 0), Vector3(0.0645, 0.116, 1), Vector3(0.059, 0.12, 0)]), 14), mug)
	b.tube("tinware", PackedVector3Array([mug * Vector3(-0.055, 0.09, 0), mug * Vector3(-0.1, 0.085, 0), mug * Vector3(-0.1, 0.03, 0), mug * Vector3(-0.055, 0.025, 0)]), 0.007, 5, 0.03)
	# The clay pot, on a bracket and well tied to the right rear post
	Yard.plank(b, Vector3(0.2, 0.025, 0.2), Yard.x(Vector3(1.0, 2.02, 2.6)))
	Yard.bar(b, "dark_steel", Vector3(1.0, 2.01, 2.68), Vector3(1.0, 1.86, 2.5), 0.009, 5)
	Yard.pot(b, Yard.x(Vector3(1.0, 2.033, 2.6)), 0.09, 0.15)
	for k: int in 3:
		var a: float = k * 2.1 + 0.5
		var tip := Vector3(1.0 + cos(a) * 0.09, 2.37 + k * 0.025, 2.6 + sin(a) * 0.09)
		Yard.bar(b, "bark", Vector3(1.0, 2.16, 2.6), tip, 0.005, 4)
		b.add("petal", KitMesh.pebble(k), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.034, 0.024, 0.034)), tip))
	Yard.lashing(b, Vector3(1.0, 2.07, 2.54), Vector2(0.1, 0.165), 3)
	# An oily rag over the tail sheet
	var rag: Array[PackedVector3Array] = []
	for i: int in 4:
		var px: float = -0.62 + i * 0.075
		rag.append(PackedVector3Array([Vector3(px, 1.44 - 0.03 * (i % 2), 2.43), Vector3(px, 1.62, 2.435), Vector3(px, 1.668, 2.47), Vector3(px, 1.67, 2.53), Vector3(px + 0.01, 1.62, 2.565), Vector3(px + 0.02, 1.36 + 0.04 * (i % 3), 2.56 + 0.012 * (i % 2))]))
	b.add("canvas", Yard.sheet(rag, 0.006, Vector3(-0.5, 1.4, 2.5)))


## The blade: plate bent hollow, two wings meeting in a prow, its lower edge ground bright.
static func _plough(root: Node3D) -> void:
	var b: KitMesh.Builder = Yard.builder(17)
	var wear := func(_i: float, j: float) -> float: return clampf(1.25 - j * 3.2, 0.0, 1.0)
	for s: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = []
		for i: int in 7:
			var u: float = i / 6.0
			var row := PackedVector3Array()
			var h: float = 0.42 + 0.17 * u + (0.02 * sin(u * 9.0) if s > 0.0 else 0.0)
			for k: int in 7:
				var f: float = k / 6.0
				var hollow: float = 0.17 * sin(f * PI * 0.62) - 0.11 * f * f
				row.append(Vector3(s * u * 1.32, 0.05 + f * h, -3.93 + u * 0.74 + hollow))
			rows.append(row)
		b.add("paint:oxide" if s < 0.0 else "paint:primer", Yard.sheet(rows, 0.022, Vector3(s * 0.6, 0.3, -2.0), wear))
		# Struts back to the frame, a riveted doubler along the wing
		for u: float in [0.3, 0.72]:
			Yard.bar(b, "paint:black", Vector3(s * u * 1.32, 0.3, -3.76 + u * 0.74), Vector3(s * u * 1.1, 0.62, -3.3), 0.032, 7)
		for u: float in [0.2, 0.5, 0.8]:
			Yard.rivets(b, "steel", Vector3(s * u * 1.32, 0.2, -3.852 + u * 0.74), Vector3(s * u * 1.32, 0.34, -3.838 + u * 0.74), Vector3(s * 0.5, 0, -1).normalized(), 0.14, 0.02)
	Yard.box(b, "steel", Vector3(0.07, 0.4, 0.05), Yard.x(Vector3(0, 0.25, -3.86), Vector3(-10, 0, 0)), 0.015)
	Yard.bar(b, "paint:black", Vector3(-1.1, 0.28, -3.2), Vector3(1.1, 0.28, -3.2), 0.035, 8)
	Yard.node(b, root, "Plough", "engine", SEE_M)


## Everything that is lit: both lenses, the beam, the bulb in the cab, the tail lamp.
static func _engine_lamps(root: Node3D) -> void:
	var lamps: Node3D = Yard.part(root, "Lamps")
	var b: KitMesh.Builder = Yard.builder(5)
	for s: float in [-1.0, 1.0]:
		b.add("trim:#ffdf9e", Yard.lens(0.15, 0.03), Yard.x(Vector3(s * 0.42, 1.56, -3.278), Vector3(-90, 0, 0)))
	b.add("trim:#ff1808", Yard.lens(0.074, 0.032), Yard.x(Vector3(-0.78, 1.38, 2.603), Vector3(90, 0, 0)))
	b.add("trim:#ffd08a", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.03, 0.02, 0), Vector3(0.035, 0.05, 0), Vector3(0.015, 0.09, 0), Vector3(0, 0.09, 0)]), 10), Yard.x(Vector3(0.12, 2.93, 0.95)))
	Yard.node(b, lamps, "Lenses", "engine", SEE_M)
	var beam := SpotLight3D.new()
	beam.name = "Beam"
	beam.position = Vector3(0, 1.56, -3.35)
	beam.rotation.x = -0.12
	beam.light_color = Yard.LAMP
	beam.light_energy = 22.0
	beam.spot_range = 45.0
	beam.spot_angle = 34.0
	beam.spot_attenuation = 0.8
	beam.shadow_enabled = false
	lamps.add_child(beam)
	Yard.light(lamps, Vector3(0.12, 2.72, 1.1), 2.6, 0.7)


# --- Wagons ----------------------------------------------------------------------------------

## A short four-wheeler. kind: soil (tipping V tub), water (tank), saplings (hooped crate), glass
## (racks like a roof), pots (low flat with three bays).
static func wagon(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Wagon_" + kind
	var b: KitMesh.Builder = Yard.builder(40 + KINDS.find(kind))
	var freight: Node3D = null
	_chassis(b, WAGON_LEN * 0.5, 0.56, 0.24, "paint:oxide" if kind != "pots" else "paint:iron")
	_running_gear(b, WAGON_WHEEL_R, WAGON_AXLE_Z, 0.56, false)
	if kind != "pots":
		freight = Yard.part(root, "Load")
	match kind:
		"soil":
			_soil_wagon(b, freight)
		"water":
			_water_wagon(b, freight, root)
		"saplings":
			_sapling_wagon(b, freight)
		"glass":
			_glass_wagon(b, freight)
		"pots":
			_pot_wagon(b, root)
	Yard.node(b, root, "Body", "wagon", SEE_M)
	_wheels(root, WAGON_WHEEL_R, WAGON_AXLE_Z, 18)
	_ends(root, WAGON_LEN)
	var signs: Node3D = Yard.part(root, "Sign")
	var at: Vector3 = SIGN_AT[kind]
	for s: float in [-1.0, 1.0]:
		var plate: Node3D = Yard.enamel_sign(kind)
		plate.name = "Left" if s < 0.0 else "Right"
		plate.position = at * Vector3(s, 1, s)
		plate.rotation.y = PI * 0.5 * s
		signs.add_child(plate)
	return root


## Where the picture hangs on the right side (the left side has it turned half round).
const SIGN_AT: Dictionary = {"soil": Vector3(1.17, 1.02, 1.62), "water": Vector3(1.17, 1.02, 1.95), "saplings": Vector3(1.15, 1.22, 1.6),
	"glass": Vector3(1.17, 1.02, 1.62), "pots": Vector3(1.17, 0.78, 0.0)}


## The plate's bracket: two flat bars from the sill.
static func _sign_bars(b: KitMesh.Builder, kind: String) -> void:
	var at: Vector3 = SIGN_AT[kind]
	for s: float in [-1.0, 1.0]:
		for q: float in [-0.14, 0.14]:
			Yard.box(b, "paint:black", Vector3(0.016, at.y - 0.5, 0.035), Yard.x(Vector3(s * (at.x - 0.028), (at.y + 0.2 + 0.7) * 0.5, s * at.z + q)), 0.004)


static func _stud(b: KitMesh.Builder, key: String, at: Vector3, n: Vector3, r: float) -> void:
	b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(r, 0, 1), Vector3(r * 0.72, r * 0.62, 1), Vector3(0, r * 0.8, 1)]), 5), KitMesh.look_y(at, n), -1.0, 0.0)


static func _deck(b: KitMesh.Builder, length: float, width: float) -> void:
	var n: int = roundi(length / 0.24)
	for k: int in n:
		Yard.plank(b, Vector3(width, 0.05, length / n - 0.012), Yard.x(Vector3(0, 0.825, -length * 0.5 + (k + 0.5) * length / n), Vector3(0, b.rng.randf_range(-0.4, 0.4), 0)), "wood", 0.0)


## A deep V tub on two rockers, its rim beaten wavy.
static func _soil_wagon(b: KitMesh.Builder, freight: Node3D) -> void:
	_sign_bars(b, "soil")
	var half: float = 2.0
	for s: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = []
		for i: int in 7:
			var z: float = -half + i * half / 3.0
			var dent: float = 0.025 * sin(i * 2.3 + s)
			rows.append(PackedVector3Array([Vector3(0, 0.98, z), Vector3(s * 0.12, 0.985, z), Vector3(s * 0.24, 1.06, z), Vector3(s * (0.68 + dent), 1.52, z), Vector3(s * (1.03 + dent), 1.9, z), Vector3(s * (1.07 + dent), 2.0, z)]))
		b.add("paint:ochre", Yard.sheet(rows, 0.025, Vector3(0, 1.9, 0)))
		b.tube("paint:ochre", PackedVector3Array([Vector3(s * 1.075, 2.0, -half - 0.02), Vector3(s * 1.095, 2.005, -0.7), Vector3(s * 1.06, 2.0, 0.5), Vector3(s * 1.075, 2.0, half + 0.02)]), 0.032, 7)
		for z: float in [-1.45, 0.0, 1.45]:
			Yard.box(b, "paint:ochre", Vector3(0.05, 1.12, 0.07), Yard.x(Vector3(s * 0.68, 1.485, z), Vector3(0, 0, -s * 42.6)), 0.012)
			Yard.rivets(b, "paint:ochre", Vector3(s * 0.33, 1.1, z + 0.07), Vector3(s * 1.0, 1.82, z + 0.07), Vector3(s * 0.73, -0.68, 0), 0.14)
	var gable := PackedVector2Array([Vector2(-0.2, 0.99), Vector2(0.2, 0.99), Vector2(1.06, 1.94), Vector2(1.07, 2.0), Vector2(0.5, 2.09), Vector2(-0.5, 2.09), Vector2(-1.07, 2.0), Vector2(-1.06, 1.94)])
	for f: float in [-1.0, 1.0]:
		b.add("paint:ochre", AnvilHubs.prism(gable, 0.035), Yard.x(Vector3(0, 0, f * half)))
		for px: float in [-0.36, 0.36]:
			Yard.box(b, "paint:ochre", Vector3(0.06, 0.86, 0.04), Yard.x(Vector3(px, 1.62, f * (half + 0.03))), 0.012)
		# Rocker under the tub, on a cast cradle with its stop pins
		b.add("paint:black", AnvilHubs.ring(0.4, 0.46, -0.04, 0.04, 18, 180.0), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.3, f * 1.62)))
		Yard.box(b, "paint:black", Vector3(1.5, 0.1, 0.16), Yard.x(Vector3(0, 0.82, f * 1.62)), 0.02)
		for s: float in [-1.0, 1.0]:
			Yard.bar(b, "paint:black", Vector3(s * 0.66, 0.82, f * 1.62), Vector3(s * 0.42, 1.2, f * 1.62), 0.035, 7)
		Yard.box(b, "steel", Vector3(0.05, 0.3, 0.05), Yard.x(Vector3(0.3, 1.02, f * (half + 0.06)), Vector3(0, 0, 30)), 0.01)
	Yard.box(b, "paint:green_new", Vector3(0.012, 0.42, 0.62), Yard.x(Vector3(0.66, 1.42, -0.72), Vector3(0, 0, -42.6)), 0.004)
	_deck(b, 0.7, 1.8)
	# Heaped soil with a few turned roots, a spade left standing in it
	var l: KitMesh.Builder = Yard.builder(61)
	var heap: Array[PackedVector3Array] = []
	for i: int in 11:
		var z: float = -1.96 + i * 0.392
		var row := PackedVector3Array()
		for k: int in 9:
			var u: float = -1.0 + k * 0.25
			var hump: float = (1.0 - u * u) * 0.5 * (0.55 + 0.45 * absf(sin(i * 0.9 + 0.6))) * clampf(minf(i, 10 - i) * 0.5 + 0.15, 0.0, 1.0)
			row.append(Vector3(u * 1.02, 1.9 + hump + (l.rng.randf_range(-0.035, 0.035) if absf(u) < 0.9 else 0.0), z))
		heap.append(row)
	l.add("soil", Yard.sheet(heap, 0.02, Vector3(0, 0.5, 0)))
	for k: int in 16:
		var p := Vector3(l.rng.randf_range(-0.7, 0.7), 0, l.rng.randf_range(-1.6, 1.6))
		p.y = 1.93 + (1.0 - p.x * p.x) * 0.36
		l.add("soil", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k * 1.3).scaled(Vector3.ONE * l.rng.randf_range(0.07, 0.15)), p))
	var spade: Transform3D = Yard.x(Vector3(0.24, 2.3, 0.75), Vector3(14, 30, -12))
	Yard.bar(l, "wood", spade * Vector3(0, 0, 0), spade * Vector3(0, 0.92, 0), 0.02, 6)
	Yard.bar(l, "wood", spade * Vector3(-0.07, 0.93, 0), spade * Vector3(0.07, 0.93, 0), 0.018, 6)
	Yard.box(l, "steel", Vector3(0.18, 0.26, 0.014), spade * Yard.x(Vector3(0, -0.02, 0)), 0.005)
	for q: Vector3 in [Vector3(-0.35, 2.24, -0.9), Vector3(0.3, 2.22, -1.3), Vector3(-0.2, 2.34, 1.1)]:
		KitProps.bush(l, Yard.x(q), 0.13)
	Yard.node(l, freight, "Soil", "wagon", SEE_M)


## A riveted boiler tank with a dome. The gauge glasses on both sides show how full it is.
static func _water_wagon(b: KitMesh.Builder, freight: Node3D, root: Node3D) -> void:
	_sign_bars(b, "water")
	_deck(b, 5.1, 2.1)
	var r: float = 0.86
	var c := Vector3(0, 1.74, 0)
	var along := Basis(Vector3.RIGHT, PI * 0.5)
	b.add("paint:slate", KitMesh.lathe(PackedVector3Array([Vector3(0, -2.36, 0), Vector3(0.45, -2.33, 0), Vector3(0.74, -2.22, 0), Vector3(r, -2.06, 1), Vector3(r, -2.0, 0), Vector3(r, -0.72, 0), Vector3(r, 0.72, 0), Vector3(r, 2.0, 0), Vector3(r, 2.06, 1), Vector3(0.74, 2.22, 0), Vector3(0.45, 2.33, 0), Vector3(0, 2.36, 0)]), 22), Transform3D(along, c))
	for z: float in [-2.04, -0.7, 0.7, 2.04]:
		b.add("paint:slate", AnvilHubs.ring(r - 0.01, r + 0.016, -0.07, 0.07, 20), Transform3D(along, c + Vector3(0, 0, z)))
		for k: int in 18:
			var a: float = TAU * k / 18.0
			var n := Vector3(cos(a), sin(a), 0)
			_stud(b, "paint:slate", c + n * (r + 0.014) + Vector3(0, 0, z), n, 0.018)
	for z: float in [-1.45, 1.45]:
		# Saddles of timber, a strap over the top drawn down with a bolt
		Yard.plank(b, Vector3(1.5, 0.22, 0.26), Yard.x(Vector3(0, 0.95, z)), "sleeper", 0.02)
		for s: float in [-1.0, 1.0]:
			Yard.plank(b, Vector3(0.42, 0.2, 0.24), Yard.x(Vector3(s * 0.62, 1.06, z), Vector3(0, 0, s * 42.0)), "sleeper", 0.02)
			Yard.bar(b, "steel", Vector3(s * (r + 0.02), 1.74, z), Vector3(s * 0.95, 0.84, z), 0.018, 6)
		b.add("paint:black", AnvilHubs.ring(r + 0.004, r + 0.022, -0.04, 0.04, 20, 180.0), Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), c + Vector3(0, 0, z)))
	# Dome, hatch thrown back, ladder and a walk
	b.add("paint:slate", KitMesh.lathe(PackedVector3Array([Vector3(0.48, 0, 1), Vector3(0.48, 0.05, 1), Vector3(0.4, 0.08, 0), Vector3(0.38, 0.34, 0), Vector3(0.41, 0.36, 1), Vector3(0.41, 0.42, 1), Vector3(0.31, 0.42, 1), Vector3(0.31, 0.1, 0)]), 16), Yard.x(Vector3(0, 2.52, 0)))
	for k: int in 7:
		var a: float = TAU * k / 7.0
		b.add("steel", KitMesh.bolt(0.018, 0.02), Yard.x(Vector3(cos(a) * 0.44, 2.57, sin(a) * 0.44)))
	b.add("paint:slate", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.4, 0, 1), Vector3(0.4, 0.03, 1), Vector3(0.2, 0.08, 0), Vector3(0, 0.09, 0)]), 14), Yard.x(Vector3(0, 3.27, -0.52), Vector3(-104, 0, 0)))
	Yard.box(b, "paint:black", Vector3(0.12, 0.05, 0.12), Yard.x(Vector3(0, 2.93, -0.43)), 0.01)
	for s: float in [-1.0, 1.0]:
		Yard.plank(b, Vector3(0.24, 0.035, 3.0), Yard.x(Vector3(s * 0.5, 2.52, 0)))
		for z: float in [-1.1, 1.1]:
			Yard.box(b, "paint:black", Vector3(0.2, 0.09, 0.05), Yard.x(Vector3(s * 0.5, 2.46, z)), 0.01)
	for z: float in [-2.42, 2.42]:
		for s: float in [-1.0, 1.0]:
			Yard.bar(b, "paint:black", Vector3(s * 0.2, 0.84, z), Vector3(s * 0.2, 2.44, z), 0.018, 6)
			Yard.bar(b, "paint:black", Vector3(s * 0.2, 2.44, z), Vector3(s * 0.2, 2.5, z * 0.82), 0.018, 6)
		for k: int in 6:
			Yard.bar(b, "steel", Vector3(-0.2, 1.06 + k * 0.26, z), Vector3(0.2, 1.06 + k * 0.26, z), 0.014, 6)
	# Tap and hose at the back, gauge glasses on the sides
	Yard.bar(b, "brass", Vector3(0.55, 1.18, 2.1), Vector3(0.55, 1.18, 2.4), 0.035, 8)
	b.add("paint:red", AnvilOutskirts._ring(0.065, 0.011, 10), Yard.x(Vector3(0.55, 1.29, 2.36)))
	Yard.bar(b, "brass", Vector3(0.55, 1.18, 2.36), Vector3(0.55, 1.29, 2.36), 0.012, 6)
	for s: float in [-1.0, 1.0]:
		var g := Vector3(s * (r + 0.13), 1.74, 0.0)
		for y: float in [-0.58, 0.58]:
			Yard.box(b, "brass", Vector3(0.14, 0.09, 0.15), Yard.x(g + Vector3(-s * 0.02, y, 0)), 0.02)
			Yard.bar(b, "brass", g + Vector3(0, y, 0), Vector3(s * 0.55, 1.74 + y * 1.0, 0), 0.03, 7)
		Yard.box(b, "paint:cream", Vector3(0.016, 1.06, 0.24), Yard.x(g - Vector3(s * 0.075, 0, 0)), 0.004)
		for k: int in 5:
			Yard.box(b, "paint:ink", Vector3(0.02, 0.014, 0.05), Yard.x(g + Vector3(-s * 0.073, -0.4 + k * 0.2, 0.085)), 0.003)
		Yard.bar(b, "glass", g + Vector3(0, -0.54, 0), g + Vector3(0, 0.54, 0), 0.07, 12)
	# "Level": the water in both glasses, scaled up from their foot (set_level)
	var level: Node3D = Yard.part(root, "Level", Vector3(0, 1.21, 0))
	var w: KitMesh.Builder = Yard.builder(62)
	for s: float in [-1.0, 1.0]:
		Yard.bar(w, "paint:sky", Vector3(s * (r + 0.13), 0, 0), Vector3(s * (r + 0.13), 1.06, 0), 0.056, 10)
	Yard.node(w, level, "Water", "drawn", SEE_M)
	# "Load": water up to the hatch, and the wet it leaves
	var l: KitMesh.Builder = Yard.builder(63)
	l.add("water", KitMesh.lathe(PackedVector3Array([Vector3(0.31, 0, 0), Vector3(0, 0.004, 0)]), 18), Yard.x(Vector3(0, 2.86, 0)))
	Yard.node(l, freight, "Brim", "wagon", 60.0)


## A slatted crate under four bent hoops, half its netting drawn back; young trees look out.
static func _sapling_wagon(b: KitMesh.Builder, freight: Node3D) -> void:
	_deck(b, 5.0, 2.14)
	for s: float in [-1.0, 1.0]:
		for z: float in [-2.42, -1.21, 0.0, 1.21, 2.42]:
			Yard.plank(b, Vector3(0.07, 0.78, 0.1), Yard.x(Vector3(s * 1.02, 1.2, z)), "wood", 0.0)
			Yard.box(b, "dark_steel", Vector3(0.1, 0.1, 0.13), Yard.x(Vector3(s * 1.02, 0.86, z)), 0.01)
		for k: int in 3:
			Yard.plank(b, Vector3(0.03, 0.15, 5.0), Yard.x(Vector3(s * 1.07, 0.96 + k * 0.24, 0), Vector3(b.rng.randf_range(-0.4, 0.4), 0, 0)), "wood", 0.0)
		for k: int in 3:
			Yard.plank(b, Vector3(2.04, 0.15, 0.03), Yard.x(Vector3(0, 0.96 + k * 0.24, s * 2.48)), "wood", 0.0)
	for i: int in 5:
		b.tube("paint:cream" if i != 3 else "rusty", _hoop(-2.42 + i * 1.21, 0.0), 0.024, 5)
	for a: Vector2 in [Vector2(-0.72, 2.5), Vector2(0.72, 2.5), Vector2(0, 2.78)]:
		Yard.bar(b, "paint:cream", Vector3(a.x, a.y - 0.0, -2.42), Vector3(a.x, a.y, 2.42), 0.014, 6)
	# Netting over the rear hoops, its front edge rolled and tied
	var net: Array[PackedVector3Array] = []
	for i: int in 5:
		net.append(_hoop(0.02 + i * 0.6, 0.03 - (0.035 if i % 2 == 1 else 0.0)))
	b.add("net", Yard.sheet(net, 0.006, Vector3(0, 1.0, 1.2)))
	b.tube("net", _hoop(-0.04, 0.045), 0.05, 5)
	for q: Vector3 in [Vector3(-0.9, 2.2, -0.04), Vector3(0.9, 2.2, -0.04), Vector3(0, 2.83, -0.04)]:
		b.add("rope", AnvilOutskirts._ring(0.056, 0.01, 8), Yard.x(q, Vector3(0, 0, 90)))
	var l: KitMesh.Builder = Yard.builder(64)
	for k: int in 6:
		var row: int = k % 2
		var at := Vector3((-0.5 if row == 0 else 0.5) + l.rng.randf_range(-0.12, 0.12), 0.85, -2.05 + k * 0.8)
		Yard.sapling(l, Yard.x(at, Vector3(l.rng.randf_range(-4, 4), k * 50.0, l.rng.randf_range(-4, 4))), (1.95 if k < 4 else 1.6) + l.rng.randf_range(-0.2, 0.1), true, 3)
	Yard.node(l, freight, "Trees", "wagon", SEE_M)


static func _hoop(z: float, out: float) -> PackedVector3Array:
	var p := PackedVector3Array([Vector3(-1.02 - out, 1.5, z)])
	for k: int in 9:
		var a: float = PI - PI * k / 8.0
		p.append(Vector3(cos(a) * (1.02 + out), 1.98 + sin(a) * (0.8 + out), z))
	p.append(Vector3(1.02 + out, 1.5, z))
	return p


## Two racks leaning together like a roof, big panes on both slopes.
static func _glass_wagon(b: KitMesh.Builder, freight: Node3D) -> void:
	_sign_bars(b, "glass")
	_deck(b, 5.0, 2.14)
	for z: float in [-2.2, -0.74, 0.74, 2.2]:
		for s: float in [-1.0, 1.0]:
			Yard.plank(b, Vector3(0.09, 2.16, 0.1), Yard.x(Vector3(s * 0.33, 1.88, z), Vector3(0, 0, s * 15.0)))
			Yard.box(b, "paint:blue", Vector3(0.34, 0.07, 0.09), Yard.x(Vector3(s * 0.82, 0.89, z), Vector3(0, 0, s * 14.0)), 0.012)
			Yard.box(b, "paint:blue", Vector3(0.05, 0.2, 0.09), Yard.x(Vector3(s * 0.99, 0.98, z)), 0.012)
		Yard.box(b, "paint:blue", Vector3(0.72, 0.09, 0.05), Yard.x(Vector3(0, 1.62, z + 0.07)), 0.012)
		Yard.box(b, "paint:blue", Vector3(0.36, 0.2, 0.14), Yard.x(Vector3(0, 2.9, z)), 0.02)
	Yard.plank(b, Vector3(0.12, 0.1, 4.8), Yard.x(Vector3(0, 3.02, 0)))
	for s: float in [-1.0, 1.0]:
		for y: float in [1.22, 2.2]:
			var px: float = s * (0.62 - (y - 0.85) * 0.268)
			Yard.plank(b, Vector3(0.04, 0.12, 4.7), Yard.x(Vector3(px + s * 0.012, y, 0), Vector3(0, 0, s * 15.0)))
		Yard.box(b, "leather", Vector3(0.34, 0.03, 4.6), Yard.x(Vector3(s * 0.82, 0.93, 0), Vector3(0, 0, s * 14.0)), 0.008)
	var l: KitMesh.Builder = Yard.builder(65)
	for s: float in [-1.0, 1.0]:
		var tilt := Vector3(0, 0, s * 15.0)
		for k: int in 3:
			var z: float = -1.52 + k * 1.52
			var h: float = 1.86 if (k + int(s)) % 2 == 0 else 1.66
			var mid := Vector3(s * (0.735 - h * 0.129), 0.95 + h * 0.483, z)
			for q: int in 2:
				Yard.box(l, "pane", Vector3(0.014, h - q * 0.12, 1.4 - q * 0.1), Yard.x(mid + Vector3(s * q * 0.05, -q * 0.05, 0), tilt), 0.004)
			for zz: float in [-0.69, 0.69]:
				Yard.box(l, "paint:slate", Vector3(0.03, h, 0.022), Yard.x(mid + Vector3(s * 0.012, 0, zz), tilt), 0.005)
			for y: float in [-0.5, 0.5]:
				Yard.box(l, "paint:slate", Vector3(0.03, 0.022, 1.4), Yard.x(mid + Vector3(s * 0.012 - s * y * h * 0.26, y * h * 0.966, 0), tilt), 0.005)
		for z: float in [-1.52, 0.0, 1.52]:
			# Straps down over the panes
			Yard.box(l, "leather", Vector3(0.012, 2.05, 0.06), Yard.x(Vector3(s * 0.605, 1.9, z), tilt), 0.003)
	Yard.node(l, freight, "Panes", "wagon", SEE_M)


## A low flat wagon: three bays between end boards, straw on the boards, pots set down by the loader.
static func _pot_wagon(b: KitMesh.Builder, root: Node3D) -> void:
	_deck(b, 5.0, 2.2)
	for z: float in [-2.46, -0.81, 0.81, 2.46]:
		for s: float in [-1.0, 1.0]:
			Yard.box(b, "paint:iron", Vector3(0.05, 0.42, 0.08), Yard.x(Vector3(s * 1.06, 1.02, z)), 0.01)
		Yard.plank(b, Vector3(2.1, 0.16, 0.05), Yard.x(Vector3(0, 0.95, z)))
		if absf(z) > 2.0:
			Yard.plank(b, Vector3(2.1, 0.16, 0.05), Yard.x(Vector3(0, 1.13, z)))
	for z: float in POT_BAYS:
		for k: int in 11:
			var a: float = b.rng.randf() * TAU
			var c := Vector3(b.rng.randf_range(-0.8, 0.8), 0.86, z + b.rng.randf_range(-0.6, 0.6))
			Yard.bar(b, "rope", c, c + Vector3(cos(a) * 0.2, 0.012, sin(a) * 0.2), 0.008, 3)
	for i: int in 3:
		var l: KitMesh.Builder = Yard.builder(70 + i)
		var at := Vector3(0, 0, POT_BAYS[i])
		pot_group(l, Yard.x(Vector3(0, 0.85, 0), Vector3(0, i * 75.0, 0)))
		Yard.node(l, Yard.part(root, "Load%d" % i, at), "Pots", "wagon", SEE_M)


## What the loader lifts: one tall pot and three smaller ones roped together, 1.4 m across.
static func pot_group(b: KitMesh.Builder, t: Transform3D) -> void:
	b.add("clay", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.22, 0, 1), Vector3(0.4, 0.4, 0), Vector3(0.42, 0.62, 0), Vector3(0.3, 0.88, 0), Vector3(0.27, 0.94, 0), Vector3(0.35, 1.0, 1), Vector3(0.35, 1.05, 1), Vector3(0.27, 1.04, 1), Vector3(0.24, 0.8, 0)]), 15), t * Yard.x(Vector3(-0.24, 0, -0.14)))
	b.add("clay_dark", AnvilHubs.ring(0.40, 0.432, 0.55, 0.62, 12), t * Yard.x(Vector3(-0.24, 0, -0.14)))
	Yard.pot(b, t * Yard.x(Vector3(0.38, 0, -0.22)), 0.33, 0.0, "clay_dark")
	Yard.pot(b, t * Yard.x(Vector3(0.18, 0, 0.42)), 0.29)
	Yard.pot(b, t * Yard.x(Vector3(-0.42, 0, 0.42)), 0.21, 0.0, "clay_dark")
	Yard.lashing(b, t * Vector3(0, 0.3, 0.02), Vector2(0.72, 0.64), 2, 0.014)


# --- Track -----------------------------------------------------------------------------------

## One length of track along `points` (rail top level, local) with `ups` away from the planet.
## mended 0: crept and rotten sleepers, weeds, rusted heads. 1: packed ballast, heads run bright.
static func piece(points: PackedVector3Array, ups: PackedVector3Array, mended: float, seed_v: int = 1) -> MeshInstance3D:
	var b: KitMesh.Builder = Yard.builder(seed_v)
	var n: int = points.size()
	var along := PackedFloat32Array([0.0])
	for i: int in range(1, n):
		along.append(along[i - 1] + points[i].distance_to(points[i - 1]))
	var total: float = along[n - 1]
	var at := func(m: float) -> Transform3D:
		var i: int = clampi(along.bsearch(m) - 1, 0, n - 2)
		var f: float = clampf((m - along[i]) / maxf(along[i + 1] - along[i], 0.001), 0.0, 1.0)
		var ahead: Vector3 = _tangent(points, i).slerp(_tangent(points, i + 1), f)
		return _frame(points[i].lerp(points[i + 1], f), ahead, ups[i].lerp(ups[i + 1], f))
	_rails(b, points, ups)
	var bed: Array[PackedVector3Array] = []
	var steps: int = maxi(2, roundi(total / 1.0))
	for k: int in steps + 1:
		var f: Transform3D = at.call(total * k / steps)
		# The ends keep one shape, so that pieces meet without a gap
		var rough: float = 0.0 if k == 0 or k == steps else lerpf(0.09, 0.035, mended)
		var row := PackedVector3Array()
		for q: Vector2 in BED:
			row.append(f * Vector3(q.x + b.rng.randf_range(-rough, rough) * 1.6, q.y + b.rng.randf_range(-rough, rough) * 0.6, 0))
		bed.append(row)
	b.add("ballast", _strip(bed))
	var count: int = maxi(1, roundi(total / SLEEPER_M))
	for k: int in count:
		var gone: bool = b.rng.randf() > mended + 0.88
		var f: Transform3D = at.call(total * (k + 0.5) / count)
		if gone:
			continue
		var crept: float = 1.0 - mended
		f *= Yard.x(Vector3(b.rng.randf_range(-0.05, 0.05) * (1.0 + crept), -0.215 - b.rng.randf() * 0.02 * crept, 0), Vector3(0, b.rng.randf_range(-1.0, 1.0) * (1.0 + crept * 3.0), 0))
		Yard.plank(b, Vector3(2.34, 0.12, 0.24), f, "sleeper", 0.0)
		for s: float in [-1.0, 1.0]:
			b.add("iron", AnvilOutskirts.plain_box(Vector3(0.3, 0.024, 0.17)), f * Yard.x(Vector3(s * HEAD_X, 0.07, 0)))
	for k: int in int(total * lerpf(4.5, 4.0, mended)):
		var f: Transform3D = at.call(b.rng.randf() * total)
		var side: float = 1.0 if b.rng.randf() < 0.5 else -1.0
		b.add("ballast", AnvilOutskirts.plain_box(Vector3.ONE), f * Transform3D(Basis.from_euler(Vector3(k * 1.3, k * 2.1, k * 0.7)) * Basis.from_scale(Vector3(0.12, 0.08, 0.1) * b.rng.randf_range(0.7, 1.4)), Vector3(side * b.rng.randf_range(1.2, 1.75), -0.27, 0)))
	var mi := MeshInstance3D.new()
	mi.name = "Track"
	mi.mesh = b.commit()
	mi.visibility_range_end = TRACK_SEE_M
	var mesh: ArrayMesh = mi.mesh as ArrayMesh
	for s: int in mesh.get_surface_count():
		var key: String = mesh.surface_get_name(s)
		mi.set_surface_override_material(s, _rail_mat(key, mended) if key in ["head", "web", "iron"] else Yard.mat(key, "yard"))
	return mi


## The bed's cross-section: well under the ground at its feet, so that rough land never shows a gap.
const BED: Array[Vector2] = [Vector2(-2.25, -0.75), Vector2(-1.72, -0.31), Vector2(-1.35, -0.2), Vector2(-0.4, -0.175), Vector2(0.4, -0.175), Vector2(1.35, -0.2), Vector2(1.72, -0.31), Vector2(2.25, -0.75)]
## A rail from its foot's outer corner over the head and down: x from the head's middle, y from its top.
const RAIL_CUT: Array[Vector2] = [Vector2(-0.075, -0.145), Vector2(-0.07, -0.128), Vector2(-0.014, -0.105), Vector2(-0.014, -0.045), Vector2(-0.035, -0.034), Vector2(-0.035, -0.006), Vector2(-0.026, 0.0),
	Vector2(0.026, 0.0), Vector2(0.035, -0.006), Vector2(0.035, -0.034), Vector2(0.014, -0.045), Vector2(0.014, -0.105), Vector2(0.07, -0.128), Vector2(0.075, -0.145)]
static var _rail_mats: Dictionary = {}


static func _tangent(points: PackedVector3Array, i: int) -> Vector3:
	return (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()


static func _frame(at: Vector3, ahead: Vector3, up: Vector3) -> Transform3D:
	var right: Vector3 = ahead.cross(up).normalized()
	return Transform3D(Basis(right, right.cross(ahead).normalized(), -ahead.normalized()), at)


static func _rails(b: KitMesh.Builder, points: PackedVector3Array, ups: PackedVector3Array) -> void:
	for s: float in [-1.0, 1.0]:
		for run: Array in [["web", 0, 5], ["head", 5, 8], ["web", 8, 13]]:
			var rows: Array[PackedVector3Array] = []
			for i: int in points.size():
				var f: Transform3D = _frame(points[i], _tangent(points, i), ups[i])
				var row := PackedVector3Array()
				for k: int in range(int(run[1]), int(run[2]) + 1):
					row.append(f * Vector3(s * HEAD_X + RAIL_CUT[k].x, RAIL_CUT[k].y, 0))
				rows.append(row)
			b.add(str(run[0]), _strip(rows))


## One-sided strip through rows of points running left to right (seen from above).
static func _strip(rows: Array[PackedVector3Array]) -> Array:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var w: int = rows[0].size()
	var last: int = rows.size() - 1
	for i: int in rows.size():
		for j: int in w:
			var dj: Vector3 = rows[i][mini(j + 1, w - 1)] - rows[i][maxi(j - 1, 0)]
			var di: Vector3 = rows[mini(i + 1, last)][j] - rows[maxi(i - 1, 0)][j]
			v.append(rows[i][j])
			nn.append(dj.cross(di).normalized())
			cc.append(Color(0.0, 1.0 if j > 0 and j < w - 1 else 0.7, 0.5))
			uv.append(Vector2(rows[i][j].x, rows[i][j].z))
	for i: int in last:
		for j: int in w - 1:
			var a: int = i * w + j
			KitMesh._emit_tri(idx, a, a + 1, a + w + 1, v[a], v[a + 1], v[a + w + 1], nn[a] + nn[a + w + 1])
			KitMesh._emit_tri(idx, a, a + w + 1, a + w, v[a], v[a + w + 1], v[a + w], nn[a] + nn[a + w + 1])
	return [v, nn, cc, uv, idx]


## Rusty iron, and the head's running face: brown when nothing has run for years, bright when mended.
static func _rail_mat(key: String, mended: float) -> Material:
	var bright: int = roundi(clampf(mended, 0.0, 1.0) * 3.0) if key == "head" else -1
	if _rail_mats.has(bright):
		return _rail_mats[bright]
	var m: StandardMaterial3D
	if bright < 0:
		m = AssetLib.pbr_material("rusty_metal_02", 0.9, Color(0.36, 0.25, 0.21), true)
		m.metallic = 0.25
		m.roughness = 0.9
	else:
		m = StandardMaterial3D.new()
		m.albedo_color = Color(0.24, 0.15, 0.11).lerp(Color(0.56, 0.54, 0.52), bright / 3.0)
		m.metallic = lerpf(0.35, 0.85, bright / 3.0)
		m.roughness = lerpf(0.9, 0.5, bright / 3.0)
	_rail_mats[bright] = m
	return m


# --- Beside the rails: rail_yard_props.gd ------------------------------------------------------

static func switch_stand() -> Node3D:
	return Yard.switch_stand()


static func set_switch(stand: Node3D, way: float) -> void:
	Yard.set_switch(stand, way)


static func buffer_stop() -> Node3D:
	return Yard.buffer_stop()


## "signal" is a word of the language, so the semaphore is signal_post().
static func signal_post() -> Node3D:
	return Yard.signal_post()


static func set_signal(post: Node3D, k: float) -> void:
	Yard.set_signal(post, k)


static func shed() -> Node3D:
	return Yard.shed()


static func fuse_box() -> Node3D:
	return Yard.fuse_box()


static func brake_wheel() -> Node3D:
	return Yard.brake_wheel()


static func waybill_board() -> Node3D:
	return Yard.waybill_board()


static func platform(length: float) -> Node3D:
	return Yard.platform(length)


static func loader() -> Node3D:
	var root: Node3D = Yard.loader()
	var b: KitMesh.Builder = Yard.builder(235)
	var pots: Node3D = Yard.part(root.get_node("Arm/Hook"), "Pots", Vector3(0, -1.6, 0))
	pot_group(b, Transform3D.IDENTITY)
	for k: int in 4:
		var a: float = PI * 0.25 + k * PI * 0.5
		b.tube("rope", PackedVector3Array([Vector3(0, 1.38, 0), Vector3(cos(a) * 0.62, 0.6, sin(a) * 0.56), Vector3(cos(a) * 0.5, 0.0, sin(a) * 0.46)]), 0.012, 4)
	Yard.node(b, pots, "Group", "wagon")
	pots.visible = false
	return root


static func set_hook(crane: Node3D, down: float) -> void:
	Yard.set_hook(crane, down)


static func water_crane() -> Node3D:
	return Yard.water_crane()


static func turntable(diameter: float) -> Node3D:
	return Yard.turntable(diameter)


static func garden_bed(kind: String) -> Node3D:
	return Yard.garden_bed(kind)


static func fallen_pipe() -> Node3D:
	return Yard.fallen_pipe()


static func book() -> Node3D:
	return Yard.book()


static func sign_plate(kind: String) -> Node3D:
	return Yard.enamel_sign(kind)

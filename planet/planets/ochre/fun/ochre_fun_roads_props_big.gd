extends RefCounted
## The six bigger things along the lamp roads (ochre_fun_roads_big.gd). Same rules as ochre_fun_roads_props.gd.

const P := preload("res://planet/planets/ochre/fun/ochre_fun_roads_props.gd")
const H := preload("res://planet/planets/ochre/ochre_hinter_props.gd")
const SCREEN := Color(1.0, 0.72, 0.38)


# --- The vending machine ---------------------------------------------------------------------------

static func vending(b: KitMesh.Builder) -> void:
	b.box("concrete", Vector3(1.6, 0.24, 1.3), P.X(Vector3(0, 0.0, 0)), 0.03)
	b.box(P.RED, Vector3(1.24, 1.98, 0.9), P.X(Vector3(0, 1.11, -0.05)), 0.06, 2)
	b.box("dark_steel", Vector3(1.16, 0.08, 0.84), P.X(Vector3(0, 0.15, -0.05)), 0.01)
	# The window, its three shelves of cans and the dark behind them.
	b.box("paint:#1c1814", Vector3(0.74, 1.06, 0.02), P.X(Vector3(-0.17, 1.38, 0.405)), 0.004)
	for y: int in 3:
		b.box("steel", Vector3(0.7, 0.02, 0.06), P.X(Vector3(-0.17, 0.95 + 0.33 * y, 0.43)), 0.004)
		for x: int in 5:
			if (x * 3 + y * 5) % 7 in [1, 4]:
				continue  # sold, long ago
			b.cyl(["paint:#2f7f7c", P.RIG, P.CREAM][(x + y) % 3], 0.045, 0.16, P.X(Vector3(-0.44 + 0.135 * x, 0.965 + 0.33 * y, 0.43)), 0.01, 10)
	b.box("steel", Vector3(0.82, 0.05, 0.05), P.X(Vector3(-0.17, 1.93, 0.42)), 0.01)
	b.box("steel", Vector3(0.82, 0.05, 0.05), P.X(Vector3(-0.17, 0.83, 0.42)), 0.01)
	for sx: float in [-0.57, 0.23]:
		b.box("steel", Vector3(0.04, 1.12, 0.05), P.X(Vector3(sx, 1.38, 0.42)), 0.01)
	# The coin side: a display, a slot, buttons, and the tray below.
	b.box("dark_steel", Vector3(0.3, 1.1, 0.03), P.X(Vector3(0.43, 1.38, 0.405)), 0.01)
	b.box("steel", Vector3(0.12, 0.16, 0.03), P.X(Vector3(0.43, 1.2, 0.425)), 0.01)
	b.box("paint:#1c1814", Vector3(0.014, 0.08, 0.012), P.X(Vector3(0.43, 1.21, 0.442)), 0.0)
	for k: int in 3:
		b.cyl([P.CREAM, P.RIG, "paint:#2f7f7c"][k], 0.026, 0.02, P.X(Vector3(0.36 + 0.07 * k, 1.0, 0.42), Vector3(90, 0, 0)), 0.004, 10)
	b.box("paint:#1c1814", Vector3(0.8, 0.26, 0.03), P.X(Vector3(-0.12, 0.5, 0.4)), 0.01)
	b.box("steel", Vector3(0.88, 0.04, 0.12), P.X(Vector3(-0.12, 0.35, 0.44)), 0.01)
	# A cap of painted tin with a dent in it, and a strip of shade some miner nailed on.
	b.box(P.CREAM, Vector3(1.16, 0.3, 0.06), P.X(Vector3(0, 2.25, 0.36), Vector3(-6, 0, 1.2)), 0.015)
	b.box("paint:#8fa39c", Vector3(1.7, 0.03, 1.2), P.X(Vector3(0, 2.46, 0.1), Vector3(8, 0, -1.5)), 0.008)
	for sx2: float in [-0.7, 0.7]:
		b.rod(P.TIMBER, Vector3(sx2, 0.0, -0.4), Vector3(sx2, 2.5, -0.4), 0.04, 6)
		b.rod(P.TIMBER, Vector3(sx2, 1.95, -0.4), Vector3(sx2, 2.36, 0.5), 0.025, 5)
	H._drift(b, Vector3(-0.5, 0, -0.75), Vector3(1.9, 0.32, 0.9), 0, 8)


static func display(b: KitMesh.Builder) -> void:
	b.box("dark_steel", Vector3(1.16, 0.44, 0.05), P.X(Vector3.ZERO), 0.012)
	b.box("paint:#17130e", Vector3(1.08, 0.36, 0.02), P.X(Vector3(0, 0, 0.022)), 0.004)


static func coin(b: KitMesh.Builder) -> void:
	b.cyl("paint:#c79a3a", 0.04, 0.012, P.X(Vector3(0, -0.04, 0), Vector3(90, 0, 0)), 0.003, 12)


static func can(b: KitMesh.Builder) -> void:
	b.cyl("paint:#2f7f7c", 0.055, 0.18, P.X(Vector3(0, -0.09, 0)), 0.012, 12)
	b.cyl("steel", 0.05, 0.008, P.X(Vector3(0, 0.09, 0)), 0.002, 12)


# --- The lunch table -------------------------------------------------------------------------------

const TOP_Y: float = 0.72
const SQ: float = 0.125


## A cable drum for a table, two crates to sit on, somebody's lunch and a board of draughts.
static func table(b: KitMesh.Builder) -> void:
	b.cyl(P.PLANK, 0.86, 0.07, P.X(Vector3(0, TOP_Y - 0.07, 0)), 0.02, 22)
	b.cyl(P.TIMBER, 0.36, TOP_Y - 0.1, P.X(Vector3.ZERO), 0.02, 16)
	b.cyl(P.PLANK, 0.8, 0.07, P.X(Vector3.ZERO), 0.02, 22)
	for k: int in 4:
		var a: float = TAU * k / 4.0 + 0.5
		b.add("dark_steel", KitMesh.bolt(0.04, 0.025), P.X(Vector3(cos(a) * 0.68, TOP_Y, sin(a) * 0.68)))
	for sx: float in [-1.0, 1.0]:
		KitProps.crate(b, P.X(Vector3(sx * 1.22, 0, 0.08 * sx), Vector3(0, 12.0 * sx, 0)), Vector3(0.5, 0.42, 0.52), "paint:#c8743a")
	b.box("paint:#6b7a3a", Vector3(0.44, 0.06, 0.46), P.X(Vector3(1.22, 0.45, 0.08), Vector3(0, 6, 0)), 0.025)
	# The board: its frame, then the dark squares.
	b.box(P.TIMBER, Vector3(SQ * 8 + 0.1, 0.035, SQ * 8 + 0.1), P.X(Vector3(0, TOP_Y + 0.017, 0)), 0.01)
	b.box("paint:#d9c49a", Vector3(SQ * 8, 0.01, SQ * 8), P.X(Vector3(0, TOP_Y + 0.036, 0)), 0.0)
	for r: int in 8:
		for c: int in 8:
			if (r + c) % 2 == 1:
				b.box("paint:#5a3a28", Vector3(SQ, 0.004, SQ), P.X(square(r, c) - Vector3(0, 0.001, 0)), 0.0)
	# Lunch: a tin, two enamel mugs, a crust nobody dared to finish.
	b.box("paint:#3b6f8a", Vector3(0.26, 0.11, 0.16), P.X(Vector3(-0.64, TOP_Y + 0.055, 0.18), Vector3(0, 62, 0)), 0.025)
	for m: Vector3 in [Vector3(0.63, TOP_Y, 0.24), Vector3(-0.6, TOP_Y, -0.28)]:
		b.add(P.CREAM, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.05, 0, 1), Vector3(0.052, 0.1, 1), Vector3(0.045, 0.1, 1), Vector3(0.042, 0.02, 0), Vector3(0, 0.02, 0)]), 12), P.X(m))
		b.tube(P.CREAM, PackedVector3Array([m + Vector3(0.05, 0.08, 0), m + Vector3(0.09, 0.07, 0), m + Vector3(0.09, 0.03, 0), m + Vector3(0.05, 0.02, 0)]), 0.008, 5, 0.01)
	b.box("paint:#a9764a", Vector3(0.11, 0.05, 0.07), P.X(Vector3(0.66, TOP_Y + 0.025, -0.16), Vector3(0, 30, 0)), 0.02)


static func square(r: int, c: int) -> Vector3:
	return Vector3((c - 3.5) * SQ, TOP_Y + 0.044, (r - 3.5) * SQ)


## Side 0 plays hex nuts, side 1 bottle caps.
static func piece(b: KitMesh.Builder, side: int) -> void:
	if side == 0:
		b.cyl("steel", 0.05, 0.035, P.X(Vector3.ZERO), 0.006, 6)
		b.cyl("paint:#1c1814", 0.024, 0.004, P.X(Vector3(0, 0.033, 0)), 0.0, 10)
	else:
		b.cyl(P.RED, 0.046, 0.022, P.X(Vector3.ZERO), 0.006, 14)
		b.cyl(P.CREAM, 0.03, 0.003, P.X(Vector3(0, 0.021, 0)), 0.0, 12)


static func card(b: KitMesh.Builder) -> void:
	b.box(P.CREAM, Vector3(0.42, 0.2, 0.008), P.X(Vector3(0, 0.095, 0.02), Vector3(-14, 0, 0)), 0.0)
	b.box(P.CREAM, Vector3(0.42, 0.2, 0.008), P.X(Vector3(0, 0.095, -0.028), Vector3(14, 0, 0)), 0.0)


# --- The weighbridge -------------------------------------------------------------------------------

const DECK := Vector2(3.6, 3.2)
const DIAL := Vector3(0.0, 2.15, -1.86)


## A steel deck set in the ground, and at its back a dial as big as Lumi on two posts.
static func scales(b: KitMesh.Builder) -> void:
	for sx: float in [-1.0, 1.0]:
		b.box("concrete", Vector3(0.24, 0.3, DECK.y + 0.4), P.X(Vector3(sx * (DECK.x * 0.5 + 0.13), -0.09, 0)), 0.03)
		b.box("hazard", Vector3(0.1, 0.62, 0.1), P.X(Vector3(sx * (DECK.x * 0.5 + 0.13), 0.33, DECK.y * 0.5 + 0.12)), 0.012)
		b.box("dark_steel", Vector3(0.12, 2.6, 0.12), P.X(Vector3(sx * 0.62, 1.1, DIAL.z - 0.06), Vector3(0, 0, sx * 1.4)), 0.012)
		b.box("concrete", Vector3(0.4, 0.3, 0.4), P.X(Vector3(sx * 0.62, 0.02, DIAL.z - 0.06)), 0.03)
	b.box("dark_steel", Vector3(1.6, 0.52, 0.14), P.X(Vector3(0, 1.08, DIAL.z)), 0.02)
	b.box("paint:#2b302e", Vector3(1.5, 0.43, 0.02), P.X(Vector3(0, 1.08, DIAL.z + 0.075)), 0.004)
	b.add(P.DOOR, KitMesh.bevel_cylinder(0.74, 0.18, 0.03, 28), P.X(DIAL + Vector3(0, 0, -0.1), Vector3(90, 0, 0)))
	b.add("paint:#e6dfd0", KitMesh.bevel_cylinder(0.65, 0.02, 0.004, 28), P.X(DIAL + Vector3(0, 0, 0.075), Vector3(90, 0, 0)))
	for k: int in 21:
		var a: float = deg_to_rad(dial_deg(k / 20.0))
		var big: bool = k % 5 == 0
		var len_: float = 0.12 if big else 0.06
		b.box("paint:#2a2420" if k < 16 else P.RED, Vector3(0.022 if big else 0.012, len_, 0.006), P.X(DIAL + Vector3(-sin(a), cos(a), 0) * (0.6 - len_ * 0.5) + Vector3(0, 0, 0.097), Vector3(0, 0, rad_to_deg(a))), 0.0)
	b.cyl("dark_steel", 0.05, 0.05, P.X(DIAL + Vector3(0, 0, 0.12), Vector3(90, 0, 0)), 0.01, 12)


## Where the needle stands for 0 to 1 (degrees from straight up, to the left).
static func dial_deg(v: float) -> float:
	return lerpf(130.0, -130.0, v)


static func deck(b: KitMesh.Builder) -> void:
	b.box("steel", Vector3(DECK.x, 0.1, DECK.y), P.X(Vector3(0, 0.0, 0)), 0.02)
	for k: int in 5:
		b.box("dark_steel", Vector3(DECK.x - 0.3, 0.012, 0.05), P.X(Vector3(0, 0.054, -1.2 + 0.6 * k)), 0.004)
	for sz: float in [-1.0, 1.0]:
		b.box("hazard", Vector3(DECK.x - 0.06, 0.012, 0.16), P.X(Vector3(0, 0.052, sz * (DECK.y * 0.5 - 0.12))), 0.003)


static func needle(b: KitMesh.Builder) -> void:
	b.box(P.RED, Vector3(0.035, 0.56, 0.012), P.X(Vector3(0, 0.22, 0)), 0.004)
	b.box(P.RED, Vector3(0.08, 0.12, 0.012), P.X(Vector3(0, -0.1, 0)), 0.004)


# --- The door --------------------------------------------------------------------------------------

const DOOR_W: float = 0.98


## All that is left of the storm shelter: a frame with its step, mat, bell and house number.
static func door_frame(b: KitMesh.Builder) -> void:
	for sx: float in [-1.0, 1.0]:
		b.box(P.TIMBER, Vector3(0.15, 2.5, 0.2), P.X(Vector3(sx * 0.58, 1.15, 0)), 0.015)
		b.rod(P.TIMBER, Vector3(sx * 0.58, 1.5, -0.08), Vector3(sx * 0.86, 0.0, -0.95), 0.04, 6)
	b.box(P.TIMBER, Vector3(1.46, 0.16, 0.24), P.X(Vector3(0, 2.34, 0)), 0.015)
	b.box("paint:#8fa39c", Vector3(1.7, 0.03, 0.62), P.X(Vector3(0, 2.5, 0.16), Vector3(14, 0, 0)), 0.008)
	b.box("concrete", Vector3(1.5, 0.16, 0.9), P.X(Vector3(0, 0.03, 0.22)), 0.03)
	b.box("paint:#6b5138", Vector3(0.86, 0.03, 0.46), P.X(Vector3(0, 0.125, 0.36), Vector3(0, 3, 0)), 0.008)
	for k: int in 3:
		b.box(P.RIG, Vector3(0.7, 0.006, 0.03), P.X(Vector3(0, 0.142, 0.24 + 0.12 * k), Vector3(0, 3, 0)), 0.0)
	b.box(P.CREAM, Vector3(0.2, 0.2, 0.02), P.X(Vector3(-0.58, 1.72, 0.11)), 0.006)
	b.add("paint:#c79a3a", KitMesh.lathe(PackedVector3Array([Vector3(0.09, 0, 1), Vector3(0.075, 0.03, 0), Vector3(0.05, 0.1, 0), Vector3(0, 0.12, 0)]), 12), P.X(Vector3(0.58, 1.76, 0.2)))
	b.rod("dark_steel", Vector3(0.58, 1.9, 0.08), Vector3(0.58, 1.88, 0.2), 0.012, 5)
	# One wall sheet and a corner of floor stayed with it.
	b.box("paint:#a9765a", Vector3(0.7, 1.5, 0.04), P.X(Vector3(-1.04, 0.7, -0.03), Vector3(0, 0, 4)), 0.01)
	H._drift(b, Vector3(-0.9, 0, -0.35), Vector3(1.8, 0.4, 1.2), 0, 8)


## Hung on its left edge: the origin is the hinge at the foot.
static func door_leaf(b: KitMesh.Builder) -> void:
	b.box(P.DOOR, Vector3(DOOR_W, 2.12, 0.06), P.X(Vector3(DOOR_W * 0.5, 1.18, 0)), 0.012)
	for y: float in [0.66, 1.7]:
		for face: float in [-1.0, 1.0]:
			b.box("paint:#26686a", Vector3(DOOR_W - 0.3, 0.76, 0.012), P.X(Vector3(DOOR_W * 0.5, y, face * 0.032)), 0.006)
	for face2: float in [-1.0, 1.0]:
		b.cyl("paint:#c79a3a", 0.036, 0.06, P.X(Vector3(DOOR_W - 0.1, 1.14, face2 * 0.03), Vector3(90.0 * face2, 0, 0)), 0.012, 10)
	b.box(P.CREAM, Vector3(0.46, 0.34, 0.006), P.X(Vector3(DOOR_W * 0.5, 1.66, -0.044), Vector3(0, 0, 2)), 0.0)


# --- The horn --------------------------------------------------------------------------------------

## Two truck horns on a trestle, their air bottle and a chain with a wooden grip.
static func horn(b: KitMesh.Builder) -> void:
	for sx: float in [-0.7, 0.7]:
		b.box(P.TIMBER, Vector3(0.12, 2.3, 0.12), P.X(Vector3(sx, 0.95, 0), Vector3(0, 0, sx * 4.0)), 0.014)
		b.rod(P.TIMBER, Vector3(sx, 1.3, 0), Vector3(sx, 0.0, -0.75), 0.045, 6)
		P._foot(b, Vector3(sx, 0, 0), 2)
	b.box(P.TIMBER, Vector3(1.9, 0.13, 0.15), P.X(Vector3(0, 2.05, 0)), 0.014)
	for k: int in 2:
		var l: float = 1.15 - 0.3 * k
		var t: Transform3D = P.X(Vector3(-0.2 + 0.42 * k, 2.26, -0.35), Vector3(82, 0, 0))
		b.add("paint:#c79a3a", KitMesh.lathe(PackedVector3Array([Vector3(0.045, 0, 1), Vector3(0.05, l * 0.55, 0), Vector3(0.085, l * 0.82, 0), Vector3(0.19, l, 1), Vector3(0.175, l - 0.01, 1), Vector3(0.05, l * 0.7, 0)]), 18), t)
		b.cyl("dark_steel", 0.085, 0.1, t * P.X(Vector3(0, -0.08, 0)), 0.02, 14)
		b.box("dark_steel", Vector3(0.09, 0.14, 0.06), P.X(Vector3(-0.2 + 0.42 * k, 2.17, 0.0)), 0.01)
	b.add(P.RED, KitMesh.bevel_cylinder(0.17, 0.66, 0.06, 16), P.X(Vector3(0.33, 0.42, -0.3), Vector3(0, 0, 90)))
	b.box("concrete", Vector3(0.8, 0.24, 0.42), P.X(Vector3(0.0, 0.1, -0.3)), 0.03)
	b.tube("rubber", PackedVector3Array([Vector3(0.33, 0.5, -0.3), Vector3(0.5, 1.0, -0.2), Vector3(0.5, 1.85, -0.12), Vector3(0.0, 2.2, -0.42)]), 0.022, 6, 0.15)
	b.box(P.CREAM, Vector3(1.06, 0.5, 0.03), P.X(Vector3(-0.02, 1.42, 0.08), Vector3(0, 0, -1.5)), 0.01)


static func horn_chain(b: KitMesh.Builder) -> void:
	for k: int in 12:
		b.box("steel", Vector3(0.034, 0.062, 0.012), P.X(Vector3(0, -0.03 - 0.056 * k, 0), Vector3(0, 90.0 * (k % 2), 0)), 0.004)
	b.cyl(P.RED, 0.035, 0.14, P.X(Vector3(0, -0.82, 0)), 0.014, 10)


# --- The skittle alley -----------------------------------------------------------------------------

const LANE := Vector2(2.6, 7.2)


static func lane(b: KitMesh.Builder) -> void:
	for k: int in 9:
		b.box(P.PLANK, Vector3(LANE.x, 0.08, LANE.y / 9.0 - 0.02), P.X(Vector3(0, 0.0, -LANE.y * 0.5 + (k + 0.5) * LANE.y / 9.0), Vector3(0, 0.6 * (k % 3 - 1), 0)), 0.01)
	for sx: float in [-1.0, 1.0]:
		b.rod("rusty", Vector3(sx * (LANE.x * 0.5 + 0.12), 0.08, -LANE.y * 0.5), Vector3(sx * (LANE.x * 0.5 + 0.12), 0.08, LANE.y * 0.5), 0.1, 10)
	b.box("paint:#a3372a", Vector3(LANE.x - 0.1, 0.01, 0.08), P.X(Vector3(0, 0.045, 2.4)), 0.0)
	# The back stop: a haul tyre's worth of sacks, so nothing rolls to the Flats.
	for k2: int in 5:
		b.box("paint:#b9a37e", Vector3(0.66, 0.26, 0.42), P.X(Vector3(-1.2 + 0.6 * k2, 0.13, -LANE.y * 0.5 - 0.34), Vector3(0, 7.0 * (k2 % 3 - 1), 0)), 0.09, 2)
	for k3: int in 4:
		b.box("paint:#a8916c", Vector3(0.66, 0.26, 0.42), P.X(Vector3(-0.9 + 0.6 * k3, 0.38, -LANE.y * 0.5 - 0.34), Vector3(0, -8.0 * (k3 % 3 - 1), 0)), 0.09, 2)
	# The slate.
	for sz: float in [-0.42, 0.42]:
		b.box(P.TIMBER, Vector3(0.09, 2.1, 0.09), P.X(Vector3(1.9 + sz, 0.8, 1.2)), 0.012)
	b.box(P.TIMBER, Vector3(1.12, 0.94, 0.04), P.X(Vector3(1.9, 1.38, 1.26)), 0.01)
	b.box("paint:#2b302e", Vector3(1.02, 0.84, 0.02), P.X(Vector3(1.9, 1.38, 1.285)), 0.004)


## Pins turned from drill rod sleeves; ten of them in the usual triangle, the point towards the player.
static func pin_at(k: int) -> Vector3:
	var row: int = 0
	var i: int = k
	while i > row:
		i -= row + 1
		row += 1
	return Vector3((i - row * 0.5) * 0.56, 0.04, -1.2 - 0.48 * row)


static func pin(b: KitMesh.Builder) -> void:
	b.add(P.CREAM, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.075, 0, 1), Vector3(0.115, 0.2, 0), Vector3(0.095, 0.38, 0), Vector3(0.05, 0.52, 0), Vector3(0.065, 0.62, 0), Vector3(0.045, 0.69, 0), Vector3(0, 0.71, 0)]), 14), P.X(Vector3.ZERO))
	b.add(P.RED, KitMesh.lathe(PackedVector3Array([Vector3(0.062, 0.475, 1), Vector3(0.056, 0.53, 1)]), 14), P.X(Vector3.ZERO))

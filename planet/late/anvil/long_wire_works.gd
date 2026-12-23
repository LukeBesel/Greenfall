extends RefCounted
## [late] What stands on the ground under The Long Wire (long_wire.gd): the old gantry crane the wire goes through, the
## furnace and its slag channel, the landing by the yard; for stage 2 their hearth, the embers; and all that is solid.
## They stand in a row along Z under the last run of the cable, at x = X0.

const Path := preload("long_wire_path.gd")
const Geo := preload("long_wire_mesh.gd")
const Root := preload("long_wire_root.gd")
const SLAG := preload("long_wire_slag.gdshader")
const EMBER := preload("long_wire_ember.gdshader")

const X0: float = 2.8
const CRANE_HALF := Vector2(6.4, 2.1)   # from the middle of the crane to its legs
const FURNACE_Z: float = -15.2
const CHANNEL := Vector2(-11.6, 13.2)   # z from, to
const BASIN_Z: float = 15.2
const BASIN_R: float = 2.7
const MELT_Y: float = 0.72
const LAND_Y: float = 0.42
const DECK := Vector2(25.6, 34.8)       # z from, to
const DECK_W: float = 5.4
const RAMP_L: float = 4.5
const RAMP_DEG: float = 18.0


static func _wire_main() -> GDScript:
	return load("res://planet/late/anvil/long_wire.gd")


static func build(g: Geo, f: Geo, parent: Node3D, root: Root, stage: int, low: bool) -> void:
	var w: GDScript = _wire_main()
	_crane(g, f, w)
	_furnace(g, f, w)
	_channel(g, w)
	_landing(g, f, w)
	_melt(parent, root, stage, low)


# --- the gantry crane -----------------------------------------------------------------------------------------

static func _crane(g: Geo, f: Geo, w: GDScript) -> void:
	var z: float = Path.CRANE_Z
	var top: float = 14.2
	var hx: float = CRANE_HALF.x
	var hz: float = CRANE_HALF.y
	for sx: float in [-1.0, 1.0]:
		g.paint = w.STONE  # the runway it once drove on
		g.at(Vector3(1.3, 1.9, 13.0), Vector3(X0 + sx * hx, -0.73, z), 0.05)
		g.paint = w.IRON
		g.at(Vector3(0.14, 0.18, 12.8), Vector3(X0 + sx * hx, 0.3, z))
		g.paint = w.YELLOW
		for sz: float in [-1.0, 1.0]:
			g.beam(Vector3(X0 + sx * hx, 0.95, z + sz * hz), Vector3(X0 + sx * (hx - 0.5), top, z + sz * 0.85), 0.6, 0.6)
			g.at(Vector3(0.75, 0.6, 1.7), Vector3(X0 + sx * hx, 0.75, z + sz * hz), 0.06)
			g.paint = w.IRON
			for q: float in [-0.45, 0.45]:
				g.drum(Vector3(X0 + sx * hx - 0.2, 0.62, z + sz * hz + q), Vector3(X0 + sx * hx + 0.2, 0.62, z + sz * hz + q), 0.3, 12)
			g.paint = w.HAZARD
			g.at(Vector3(0.78, 0.5, 0.16), Vector3(X0 + sx * hx, 0.78, z + sz * (hz + 0.9)))
			g.paint = w.YELLOW
		g.beam(Vector3(X0 + sx * hx, 1.3, z - hz), Vector3(X0 + sx * hx, 1.3, z + hz), 0.36, 0.42)
		g.beam(Vector3(X0 + sx * (hx - 0.22), 6.6, z - hz + 0.55), Vector3(X0 + sx * (hx - 0.22), 6.6, z + hz - 0.55), 0.3)
		for sz: float in [-1.0, 1.0]:
			g.beam(Vector3(X0 + sx * hx, 1.4, z - sz * hz), Vector3(X0 + sx * (hx - 0.22), 6.6, z + sz * (hz - 0.55)), 0.18)
			g.beam(Vector3(X0 + sx * (hx - 0.22), 6.7, z - sz * (hz - 0.55)), Vector3(X0 + sx * (hx - 0.45), top - 0.6, z + sz * 0.95), 0.18)
		# knees up into the girders
		g.beam(Vector3(X0 + sx * (hx - 0.35), 10.2, z - 1.15), Vector3(X0 + sx * (hx - 3.2), top - 0.1, z - 0.85), 0.26)
		g.beam(Vector3(X0 + sx * (hx - 0.35), 10.2, z + 1.15), Vector3(X0 + sx * (hx - 3.2), top - 0.1, z + 0.85), 0.26)
	for sz: float in [-1.0, 1.0]:  # two box girders, longer on the right for the ladle
		g.paint = w.YELLOW
		g.at(Vector3(17.6, 1.15, 0.5), Vector3(X0 + 0.6, top + 0.5, z + sz * 0.95), 0.05)
		g.paint = w.IRON
		g.at(Vector3(17.6, 0.1, 0.72), Vector3(X0 + 0.6, top + 1.12, z + sz * 0.95))
		g.at(Vector3(17.6, 0.1, 0.72), Vector3(X0 + 0.6, top - 0.1, z + sz * 0.95))
		for k: int in 9:
			g.at(Vector3(0.1, 1.05, 0.6), Vector3(X0 - 7.2 + k * 1.95, top + 0.5, z + sz * 0.95))
	g.paint = w.YELLOW
	for s: float in [-8.1, 9.3]:
		g.at(Vector3(0.4, 0.9, 2.2), Vector3(X0 + s, top + 0.5, z), 0.05)
	# The crab with its hoist, parked over the left leg, and an old ladle hanging clear of the wire.
	var cx: float = X0 - 5.2
	g.paint = w.OXIDE
	g.at(Vector3(2.6, 0.9, 2.5), Vector3(cx, top + 1.75, z), 0.08)
	g.paint = w.IRON
	g.drum(Vector3(cx - 0.9, top + 2.35, z), Vector3(cx + 0.9, top + 2.35, z), 0.5, 12)
	# The driver's cab under the right end.
	g.paint = w.OXIDE
	g.at(Vector3(1.9, 0.3, 2.0), Vector3(X0 + 8.0, top - 2.6, z), 0.05)
	g.at(Vector3(1.9, 0.9, 2.0), Vector3(X0 + 8.0, top - 2.1, z), 0.05)
	g.at(Vector3(2.1, 0.22, 2.2), Vector3(X0 + 8.0, top - 0.3, z), 0.05)
	f.paint = Color(0.5, 0.25, 0.09, 0.1)
	f.at(Vector3(1.7, 1.2, 1.8), Vector3(X0 + 8.0, top - 1.05, z))
	g.paint = w.IRON
	for sx: float in [-0.88, 0.88]:
		for sz: float in [-0.93, 0.0, 0.93]:
			g.beam(Vector3(X0 + 8.0 + sx, top - 1.7, z + sz), Vector3(X0 + 8.0 + sx, top - 0.3, z + sz), 0.12)
	# The shoe that holds the wire up under the girders.
	var c: Vector3 = Path.wire(_s_at(z)).origin
	w.shoe(g, Vector3(c.x, c.y, z - 0.95), Vector3(0, 0, 1), top - c.y)
	w.shoe(g, Vector3(c.x, Path.wire(_s_at(z + 0.95)).origin.y, z + 0.95), Vector3(0, 0, 1), top - c.y)


## Metres along the ride at which the last run passes z.
static func _s_at(z: float) -> float:
	var p: PackedVector3Array = Path.data()["pos"]
	for i: int in range(p.size() - 1, 0, -1):
		if p[i - 1].z <= z:
			return (i - 1 + inverse_lerp(p[i - 1].z, p[i].z, z)) * float(Path.data()["ds"])
	return 0.0


# --- the furnace, the channel, the basin -----------------------------------------------------------------------

static func _furnace(g: Geo, f: Geo, w: GDScript) -> void:
	var o := Vector3(X0, 0, FURNACE_Z)
	g.paint = w.STONE
	g.at(Vector3(7.6, 2.3, 7.4), o + Vector3(0, -0.65, 0), 0.1)
	g.paint = w.BRICK
	g.lathe(PackedVector3Array([Vector3(3.0, 0.4, 0), Vector3(3.05, 2.6, 0), Vector3(2.75, 4.2, 0), Vector3(2.1, 6.0, 0), Vector3(1.75, 6.6, 1), Vector3(1.3, 6.6, 1), Vector3(1.2, 6.2, 0)]), 24, Transform3D(Basis(), o))
	g.paint = w.IRON
	for q: Vector2 in [Vector2(0.8, 3.12), Vector2(2.5, 3.14), Vector2(4.1, 2.86), Vector2(5.9, 2.22)]:
		g.lathe(PackedVector3Array([Vector3(q.y - 0.2, 0, 0), Vector3(q.y, 0, 1), Vector3(q.y - 0.02, 0.26, 1), Vector3(q.y - 0.3, 0.26, 0)]), 24, Transform3D(Basis(), o + Vector3(0, q.x, 0)))
	for k: int in 8:
		var a: float = TAU * (k + 0.5) / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		g.beam(o + d * 3.12 + Vector3(0, 0.4, 0), o + d * 3.12 + Vector3(0, 2.6, 0), 0.24)
	# The tap hole on the yard's side, and a glow in the throat at the top.
	w._fire_mouth(g, f, Transform3D(Basis(), o + Vector3(0, 1.75, 3.15)), 1.1)
	f.paint = Color(1.0, 0.3, 0.05, 0.5)
	f.at(Vector3(1.7, 0.1, 1.7), o + Vector3(0, 6.25, 0))
	# Its flue on the right, high enough to be seen from the yard.
	var q := Vector3(X0 + 6.0, 0, FURNACE_Z - 0.4)
	g.paint = w.STONE
	g.at(Vector3(2.9, 2.6, 2.9), q + Vector3(0, -0.5, 0), 0.08)
	g.paint = w.BRICK
	g.lathe(PackedVector3Array([Vector3(1.2, 0.7, 0), Vector3(1.05, 4.0, 0), Vector3(0.8, 12.6, 0), Vector3(0.98, 12.9, 1), Vector3(0.98, 13.5, 1), Vector3(0.62, 13.5, 1), Vector3(0.6, 12.0, 0)]), 16, Transform3D(Basis(), q))
	g.paint = w.IRON
	for y: float in [4.0, 7.6, 11.0]:
		g.tube(PackedVector3Array([q + Vector3(0, y, 0), q + Vector3(0, y + 0.22, 0)]), 1.13 - y * 0.024, 1.13 - y * 0.024, 16)
	g.paint = w.OXIDE
	g.tube(PackedVector3Array([o + Vector3(1.6, 4.9, 0), o + Vector3(3.4, 5.3, -0.2), q + Vector3(-0.4, 5.3, 0)]), 0.55, 0.55, 12)


static func _channel(g: Geo, w: GDScript) -> void:
	var z0: float = CHANNEL.x
	var z1: float = CHANNEL.y
	var len_: float = z1 - z0
	var mid: float = (z0 + z1) * 0.5
	g.paint = w.STONE
	g.at(Vector3(3.5, 2.1, len_), Vector3(X0, -0.62, mid), 0.06)
	for sx: float in [-1.0, 1.0]:
		g.paint = w.BRICK
		g.at(Vector3(0.42, 0.7, len_), Vector3(X0 + sx * 1.32, 0.72, mid), 0.05)
		g.paint = w.IRON
		g.at(Vector3(0.1, 0.72, len_), Vector3(X0 + sx * 1.6, 0.74, mid))
		g.at(Vector3(0.6, 0.09, len_), Vector3(X0 + sx * 1.38, 1.11, mid))
		var n: int = 9
		for k: int in n:  # posts and two rails keep walkers off
			var z: float = lerpf(z0 + 0.15, z1 - 0.15, k / (n - 1.0))
			g.beam(Vector3(X0 + sx * 1.72, -0.2, z), Vector3(X0 + sx * 1.72, 2.0, z), 0.15)
		g.paint = w.YELLOW
		for y: float in [1.55, 1.98]:
			g.beam(Vector3(X0 + sx * 1.72, y, z0 + 0.1), Vector3(X0 + sx * 1.72, y, z1 - 0.1), 0.09)
	# The basin where it cools, and moulds with plates in them on both sides.
	var o := Vector3(X0, 0, BASIN_Z)
	g.paint = w.BRICK
	g.lathe(PackedVector3Array([Vector3(BASIN_R + 0.35, -1.7, 0), Vector3(BASIN_R + 0.35, 0.95, 1), Vector3(BASIN_R + 0.25, 1.08, 1), Vector3(BASIN_R - 0.2, 1.08, 1), Vector3(BASIN_R - 0.25, 0.4, 0)]), 28, Transform3D(Basis(), o))
	g.paint = w.IRON
	g.lathe(PackedVector3Array([Vector3(BASIN_R + 0.3, 0.55, 0), Vector3(BASIN_R + 0.42, 0.55, 1), Vector3(BASIN_R + 0.42, 0.8, 1), Vector3(BASIN_R + 0.3, 0.8, 0)]), 28, Transform3D(Basis(), o))
	for k: int in 12:
		var a: float = TAU * k / 12.0 - PI * 0.5
		if k != 0:
			g.paint = w.IRON
			g.beam(o + Vector3(cos(a), 0, sin(a)) * (BASIN_R + 0.42), o + Vector3(cos(a), 0, sin(a)) * (BASIN_R + 0.42) + Vector3(0, 2.0, 0), 0.15)
			if k < 11:
				var b: float = a + TAU / 12.0
				g.paint = w.YELLOW
				for y: float in [1.55, 1.98]:
					g.beam(o + Vector3(cos(a) * (BASIN_R + 0.42), y, sin(a) * (BASIN_R + 0.42)), o + Vector3(cos(b) * (BASIN_R + 0.42), y, sin(b) * (BASIN_R + 0.42)), 0.09)
	for sx: float in [-1.0, 1.0]:  # stacks of cast plates
		for k: int in 2:
			var p := Vector3(X0 + sx * 4.2, 0, -7.6 + k * 4.0)
			g.paint = w.TIMBER
			for q: float in [-0.8, 0.8]:
				g.at(Vector3(2.0, 0.9, 0.24), p + Vector3(0, -0.27, q))
			for y: int in (5 if k == 0 else 3):
				g.paint = w.RUST if y % 2 == 0 else w.IRON
				g.at(Vector3(1.8, 0.17, 2.2), p + Vector3(0.06 * sin(y * 2.0 + k), 0.28 + 0.2 * y, 0), 0.03, 0.05 * sin(y * 3.1 + sx))


static func _melt(parent: Node3D, root: Root, stage: int, low: bool) -> void:
	var s := Geo.new()
	var z0: float = CHANNEL.x - 0.5
	var z1: float = BASIN_Z - BASIN_R + 0.35
	s.quad(Vector3(X0 - 1.14, MELT_Y, z0), Vector3(X0 + 1.14, MELT_Y, z0), Vector3(X0 + 1.14, MELT_Y, z1), Vector3(X0 - 1.14, MELT_Y, z1), Vector3.UP,
		PackedVector2Array([Vector2(0, 0), Vector2(0, 1), Vector2(z1 - z0, 1), Vector2(z1 - z0, 0)]))
	var n: int = 24
	for k: int in n:
		var a := Vector2.from_angle(TAU * k / n) * (BASIN_R - 0.18)
		var b := Vector2.from_angle(TAU * (k + 1) / n) * (BASIN_R - 0.18)
		var c := Vector3(X0, MELT_Y + 0.01, BASIN_Z)
		var u := func(p: Vector2) -> Vector2: return Vector2(28.0 + p.y, 0.5 + p.x / (BASIN_R * 2.2))
		s.quad(c, c + Vector3(a.x, 0, a.y), c + Vector3(b.x, 0, b.y), c + Vector3(b.x, 0, b.y), Vector3.UP, PackedVector2Array([u.call(Vector2.ZERO), u.call(a), u.call(b), u.call(b)]))
	var m := ShaderMaterial.new()
	m.shader = SLAG
	m.set_shader_parameter("embers", 1.0 if stage == 2 else 0.0)
	root.night_mats.append(m)
	_wire_main()._shine(parent, s, m, "Slag")


# --- the landing -----------------------------------------------------------------------------------------------

## The top edge of the ramp, x right, z down along it.
static func _ramp() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, deg_to_rad(RAMP_DEG)), Vector3(X0, LAND_Y, DECK.y - 0.02))


static func _landing(g: Geo, f: Geo, w: GDScript) -> void:
	var mid: float = (DECK.x + DECK.y) * 0.5
	var len_: float = DECK.y - DECK.x
	g.paint = w.STONE
	g.at(Vector3(DECK_W, 3.0, len_), Vector3(X0, LAND_Y - 1.56, mid), 0.06)
	w._boards(g, Vector3(X0, LAND_Y, mid), DECK_W - 0.5, len_ - 0.2)
	var r: Transform3D = _ramp()
	g.paint = w.STONE
	g.box(Vector3(3.8, 1.6, RAMP_L), r * Transform3D(Basis(), Vector3(0, -0.86, RAMP_L * 0.5)), 0.04)
	w._boards(g, Vector3(0, 0, RAMP_L * 0.5), 3.5, RAMP_L - 0.1, r)
	for sx: float in [-1.0, 1.0]:
		g.paint = w.HAZARD
		g.at(Vector3(0.2, 0.2, len_), Vector3(X0 + sx * (DECK_W * 0.5 - 0.1), LAND_Y + 0.06, mid))
		g.paint = w.IRON
		g.box(Vector3(0.14, 0.22, RAMP_L), r * Transform3D(Basis(), Vector3(sx * 1.88, -0.03, RAMP_L * 0.5)))
		# The frame that takes the end of the cable: raking legs, a beam, stays back to two stone blocks.
		var foot := Vector3(X0 + sx * 3.5, -0.2, DECK.y - 0.5)
		var head := Vector3(X0 + sx * 1.7, 5.3, DECK.y - 0.5)
		g.paint = w.OXIDE
		g.beam(foot, head, 0.42)
		g.beam(head, Vector3(X0 + sx * 3.5, -0.1, DECK.y + 3.2), 0.24)
		w._footing(g, Vector3(foot.x, 0, foot.z), 1.1, 0.3)
		w._footing(g, Vector3(X0 + sx * 3.5, 0, DECK.y + 3.2), 1.3, 0.6)
		w._lamp(g, f, head + Vector3(0, 0.35, 0), 1.6)
		g.paint = w.CREAM
		w._rail(g, PackedVector3Array([Vector3(X0 + sx * 2.5, LAND_Y, DECK.x + 1.6), Vector3(X0 + sx * 2.5, LAND_Y, DECK.x + 3.9), Vector3(X0 + sx * 2.5, LAND_Y, DECK.x + 6.2), Vector3(X0 + sx * 2.5, LAND_Y, DECK.y - 1.0)]))
	g.paint = w.OXIDE
	g.beam(Vector3(X0 - 2.1, 5.25, DECK.y - 0.5), Vector3(X0 + 2.1, 5.25, DECK.y - 0.5), 0.42, 0.5)
	g.beam(Vector3(X0 - 2.35, 3.45, DECK.y - 0.5), Vector3(X0 + 2.35, 3.45, DECK.y - 0.5), 0.3, 0.36)
	g.beam(Vector3(X0 + 0.27, 3.45, DECK.y - 0.5), Vector3(X0 + 0.27, 5.2, DECK.y - 0.5), 0.2)
	g.beam(Vector3(X0 - 1.6, 5.0, DECK.y - 0.5), Vector3(X0 - 0.3, 3.6, DECK.y - 0.5), 0.14)
	g.beam(Vector3(X0 + 1.7, 5.0, DECK.y - 0.5), Vector3(X0 + 0.3, 3.6, DECK.y - 0.5), 0.14)
	# The last of the two cables, and a coil spring on it that he comes to rest against.
	var e: Vector3 = Path.wire(Path.length()).origin
	g.paint = w.IRON
	g.tube(PackedVector3Array([e, Vector3(X0, 3.45, DECK.y - 0.5)]), 0.075, 0.075, 6)
	g.tube(PackedVector3Array([e + Vector3(0.27, 0.9, 0), Vector3(X0 + 0.27, 4.35, DECK.y - 0.5)]), 0.055, 0.055, 5)
	g.paint = w.YELLOW
	var coil := PackedVector3Array()
	for k: int in 57:
		var a: float = TAU * k / 8.0
		coil.append(Vector3(X0 + cos(a) * 0.17, 3.45 + sin(a) * 0.17, lerpf(DECK.y - 0.66, END_COIL, k / 56.0)))
	g.tube(coil, 0.028, 0.028, 4)


const END_COIL: float = 33.35


# --- stage 2 --------------------------------------------------------------------------------------------------

## The furnace gets a tall iron hood with fire in its ring of mouths; the landing gets an arch of lamps.
static func dress(g: Geo, f: Geo) -> void:
	var w: GDScript = _wire_main()
	var o := Vector3(X0, 0, FURNACE_Z)
	for k: int in 7:  # small mouths round its waist
		var a: float = deg_to_rad(-135.0 + 45.0 * k)
		if absf(a) > 0.1:
			w._fire_mouth(g, f, Transform3D(Basis(Vector3.UP, a), o) * Transform3D(Basis(Vector3.RIGHT, -0.18), Vector3(0, 3.35, 2.93)), 0.52)
	for k: int in 11:
		var u: float = k / 10.0
		var p := Vector3(X0 + lerpf(-2.2, 2.2, u), 5.6 + sin(u * PI) * 0.9, DECK.y - 0.5)
		w._lamp(g, f, p, 1.0)
	g.paint = w.IRON
	var arch := PackedVector3Array()
	for k: int in 13:
		arch.append(Vector3(X0 + lerpf(-2.2, 2.2, k / 12.0), 5.58 + sin(k / 12.0 * PI) * 0.9, DECK.y - 0.5))
	g.tube(arch, 0.06, 0.06, 6)
	for sx: float in [-1.0, 1.0]:  # low lamps along the landing's edges
		for k: int in 4:
			w._lamp(g, f, Vector3(X0 + sx * 2.5, LAND_Y + 1.06, DECK.x + 1.6 + 2.2 * k), 0.8)


static func embers(parent: Node3D, root: Root, low: bool) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.17, 0.17)
	var n: int = 45 if low else 110
	var mi: MultiMeshInstance3D = _wire_main()._multi(parent, q, "Embers", n, true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i: int in n:
		var z: float = rng.randf_range(CHANNEL.x, BASIN_Z + 1.8)
		mi.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3(X0 + rng.randf_range(-1.0, 1.0), MELT_Y, z)))
		mi.multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 0))
	var m := ShaderMaterial.new()
	m.shader = EMBER
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(X0 - 3, 0, CHANNEL.x - 2), Vector3(6, 8, 34))
	root.night_mats.append(m)


# --- what stands solid ------------------------------------------------------------------------------------------

## Every footprint on the ground: [x, z, width, depth, height]. The colliders are made from it.
static func footprints() -> Array[PackedFloat32Array]:
	var w: GDScript = _wire_main()
	var o: Vector3 = Root.TOWER
	var out: Array[PackedFloat32Array] = [
		PackedFloat32Array([o.x, o.z, 6.9, 6.9, 5.0]),                        # the winch tower
		PackedFloat32Array([o.x - 4.5, o.z, 2.9, 4.3, 3.0]),                  # its drum
		PackedFloat32Array([o.x - 8.0, o.z - 2.0, 1.5, 1.5, 4.0]),            # its back stays
		PackedFloat32Array([o.x - 8.0, o.z + 2.0, 1.5, 1.5, 4.0]),
		PackedFloat32Array([X0, FURNACE_Z, 7.6, 7.4, 6.4]),                   # the furnace
		PackedFloat32Array([X0 + 6.0, FURNACE_Z - 0.4, 2.9, 2.9, 6.0]),       # its flue
		PackedFloat32Array([X0, (CHANNEL.x + CHANNEL.y) * 0.5, 3.6, CHANNEL.y - CHANNEL.x, 2.0]),
		PackedFloat32Array([X0, BASIN_Z, 6.3, 6.3, 2.0]),                     # the basin
	]
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			out.append(PackedFloat32Array([X0 + sx * CRANE_HALF.x, Path.CRANE_Z + sz * CRANE_HALF.y, 0.9, 1.9, 5.0]))
		for k: int in 2:
			out.append(PackedFloat32Array([X0 + sx * 4.2, -7.6 + k * 4.0, 2.0, 2.3, 1.2 if k == 0 else 0.8]))
		out.append(PackedFloat32Array([X0 + sx * 3.5, DECK.y - 0.5, 0.9, 0.9, 3.0]))
		out.append(PackedFloat32Array([X0 + sx * 3.5, DECK.y + 3.2, 1.3, 1.3, 1.6]))
	for p: Vector3 in w.PYLONS:
		out.append(PackedFloat32Array([p.x, p.y, 7.7, 7.7, 5.0]))
	return out


## Plain shapes in a mesh that no camera draws (SitePrefab.collision_for makes the collider from it).
static func solid(parent: Node3D, stage: int) -> void:
	var w: GDScript = _wire_main()
	var k := Geo.new()
	var o: Vector3 = Root.TOWER
	for q: PackedFloat32Array in footprints():
		var g: float = w.ground(q[0], q[1])
		var tower: bool = q[2] == 7.7
		if tower:  # a pylon: its four feet, and in stage 2 the furnace between them
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					k.at(Vector3(1.5, 6.5, 1.5), Vector3(q[0] + sx * 2.95, g + 1.75, q[1] + sz * 2.95))
				k.at(Vector3(0.6, 3.0, 0.6), Vector3(q[0] + 2.2 * sx, g, q[1] + 3.5))
			if stage == 2:
				k.at(Vector3(3.6, 7.0, 3.6), Vector3(q[0], g + 2.0, q[1]))
		else:
			k.at(Vector3(q[2], q[4] + 1.6, q[3]), Vector3(q[0], g + (q[4] - 1.6) * 0.5, q[1]))
	for sx: float in [-1.0, 1.0]:  # the crane's runways, a low step
		k.at(Vector3(1.3, 1.9, 13.0), Vector3(X0 + sx * CRANE_HALF.x, -0.73, Path.CRANE_Z))
	# The lift's pit, the deck up there with its rails.
	k.at(Vector3(3.4, 1.9, 3.0), Vector3(o.x, -0.89, Root.LIFT.z + 0.1))
	var y: float = Root.DECK_Y
	k.at(Vector3(7.0, 0.3, 7.0), o + Vector3(0, y - 0.15, 0))
	for r: Array in [[Vector2(-3.4, -3.4), Vector2(3.4, -3.4)], [Vector2(-3.4, -3.4), Vector2(-3.4, 3.4)], [Vector2(-3.4, 3.4), Vector2(3.4, 3.4)], [Vector2(3.4, -3.4), Vector2(3.4, 3.4)]]:
		var a: Vector2 = r[0]
		var b: Vector2 = r[1]
		k.at(Vector3(absf(b.x - a.x) + 0.08, 1.1, absf(b.y - a.y) + 0.08), o + Vector3((a.x + b.x) * 0.5, y + 0.55, (a.y + b.y) * 0.5))
	# The landing and its ramp.
	k.at(Vector3(DECK_W, 3.0, DECK.y - DECK.x), Vector3(X0, LAND_Y - 1.5, (DECK.x + DECK.y) * 0.5))
	k.box(Vector3(3.8, 1.6, RAMP_L), _ramp() * Transform3D(Basis(), Vector3(0, -0.8, RAMP_L * 0.5)))
	for sx: float in [-1.0, 1.0]:
		k.at(Vector3(0.1, 1.05, DECK.y - DECK.x - 2.6), Vector3(X0 + sx * 2.5, LAND_Y + 0.52, (DECK.x + DECK.y) * 0.5 + 0.3))
	var mi := MeshInstance3D.new()
	mi.name = "Solid"
	mi.mesh = k.commit()
	mi.layers = 0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

extends RefCounted
## Every model of the casting yard beside The Pour (home_light.gd, docs/planets/ANVIL_CHAPTERS.md). The yard's
## frame: +Y up, origin in the middle of the slab's top, 44 m along X, 30 m along Z, open towards +Z.
## Crane, ladle track and clutter are made in that frame; everything else stands on its own origin and
## faces +Z. Moving parts are nodes of their own; the helpers here move them, so the machines
## (cast_crane.gd, cast_furnace.gd, cast_ladle.gd) need no numbers of the models:
##   hang(crane, y, swing)             the hook's point at y over the ground, rope and all
##   set_heat(machine, k)              furnace, ladle, mould, ring: bath, lining, flame and lamp
##   set_metal(machine, metal)         what is in it
##   set_gauge(furnace, v, lo, hi)     needle and band, 0..1 of the scale
##   tilt(ladle, a)                    the bowl, its bath stays level
##   set_stream(stream, from, to, k)   the metal between them, k 0..1 how much
##   set_fill(mould, k)                how full
##   set_run(mould, gate, k)           metal in that gate's cup and runner while it is poured
##   set_quarters(mould, heat)         the four parts of ring 4, each its own share of the heat
##   set_vent(vent, k)                 its flap, 0 shut .. 1 open
##   set_slip(cover, k)                a tarpaulin pulled off, 0..1
##   set_mark(mark, near, good)        the hook's place on the ground
##   light_ring(ring, k, white), light_lamp(lamp, k), set_switch(mast, k)

const Kit := preload("res://planet/planets/anvil/cast_kit.gd")
const Rings := preload("res://planet/planets/anvil/cast_ring_props.gd")
const Fire := preload("res://planet/planets/anvil/cast_fire_props.gd")
const CLOTH: Shader = preload("res://planet/planets/anvil/cast_cloth.gdshader")
const SLAB: Shader = preload("res://planet/planets/anvil/cast_slab.gdshader")
const MARK: Shader = preload("res://planet/planets/anvil/cast_mark.gdshader")

const YARD := Vector2(44.0, 30.0)
const RAIL_Z: float = 9.0
const BRIDGE_X := Vector2(-18.6, 13.2)      # how far the bridge runs: its stops, and the mast
const PARK_X: float = -18.0                  # where it stands when nobody drives it
const TROLLEY_Z := Vector2(-7.2, 7.2)
const ROPE_TOP: float = 10.05               # the drum; the hook's point hangs between HOOK_Y.x and .y
const HOOK_Y := Vector2(0.5, 8.6)
const BLOCK_H: float = 1.05                 # hook's point to where the rope starts
const MAGNET_H: float = 1.15                # hook's point to the magnet's face
const CRATE_TOP: float = 1.32               # a crate's lifting plate, where the magnet takes it
const RACK_SLOTS: int = 4
const RACK_STEP: float = 2.0
const FURNACE_AT := Vector3(-3, 0, -4)
const MOULD_AT := Vector3(8, 0, 0)
const LADLE_Z: float = -4.2                 # the track, behind the moulds as seen from the open side
const MOUTH_Y: float = Fire.MOUTH_Y
const TRUNNION_Y: float = Fire.TRUNNION_Y
const TILT_MAX: float = Fire.TILT_MAX
const GATE_Z: float = Fire.GATE_Z
const FILL_DEEP: float = Fire.FILL_DEEP
const MOULD_R: Dictionary = Fire.MOULD_R
const LADLE_X := Vector2(-0.2, 10.4)        # -0.2 = under the furnace's spout


## n = 1..5, which of the five rings (RING_R); 0 = the metal's own.
static func ring(metal: String, n: int = 0) -> Node3D:
	return Rings.ring(metal, n)


static func mast() -> Node3D:
	return Rings.mast()


static func lamp() -> Node3D:
	return Rings.lamp()


static func furnace() -> Node3D:
	return Fire.furnace()


static func set_gauge(one: Node3D, v: float, lo: float, hi: float) -> void:
	Fire.set_gauge(one, v, lo, hi)


static func ladle() -> Node3D:
	return Fire.ladle()


static func tilt(one: Node3D, a: float) -> void:
	Fire.tilt(one, a)


static func ladle_track() -> Node3D:
	return Fire.ladle_track(LADLE_Z, LADLE_X.x - 1.0, LADLE_X.y + 2.1)


static func stream() -> Node3D:
	return Fire.stream()


static func set_stream(one: Node3D, from: Vector3, to: Vector3, k: float) -> void:
	Fire.set_stream(one, from, to, k)


static func mould(kind: String, metal: String = "") -> Node3D:
	return Fire.mould(kind, metal)


static func set_fill(one: Node3D, k: float) -> void:
	Fire.set_fill(one, k)


static func set_run(one: Node3D, i: int, k: float) -> void:
	Fire.set_run(one, i, k)


static func set_quarters(one: Node3D, heat: Vector4) -> void:
	Fire.set_quarters(one, heat)


static func vent() -> Node3D:
	return Fire.vent()


static func set_vent(one: Node3D, k: float) -> void:
	Fire.set_vent(one, k)


static func light_ring(one: Node3D, k: float, white: float = 0.0) -> void:
	Rings.light_ring(one, k, white)


static func light_lamp(one: Node3D, k: float) -> void:
	Rings.light_lamp(one, k)


static func set_switch(on: Node3D, k: float) -> void:
	Rings.set_switch(on, k)


static func set_heat(root: Node3D, k: float) -> void:
	Kit.set_heat(root, k)


static func set_metal(root: Node3D, metal: String) -> void:
	Kit.set_metal(root, metal)


# --- The floor -------------------------------------------------------------------------------------------

## The slab: its top is y = 0, its sides go 1.2 m into the ground.
static func yard_slab() -> Node3D:
	var root: Node3D = Kit.node("Slab")
	var b: KitMesh.Builder = Kit.builder(8000)
	b.add("cast:slab", Kit.chamfered(Vector3(YARD.x, 1.2, YARD.y), 0.06), Kit.at(Vector3(0, -0.6, 0)), 0.5, 0.0)
	var top: MeshInstance3D = Kit.commit(b, "Floor", root)
	top.set_surface_override_material(0, Kit.shader_mat(SLAB, {"conc_alb": AssetLib.tex("concrete_floor_worn_001", "diff"),
		"conc_nrm": AssetLib.tex("concrete_floor_worn_001", "nor_gl"), "conc_arm": AssetLib.tex("concrete_floor_worn_001", "arm")}))
	return root


## What lies about at the edges of a yard that is used: heaps, tools, bricks, lamps. Out of the way of all
## that moves: behind the rails and along the back.
static func clutter() -> Node3D:
	var root: Node3D = Kit.node("Clutter")
	var b: KitMesh.Builder = Kit.builder(8001)
	# Moulding sand and coke in bays of old sleepers, behind the back rail.
	for bay: Array in [[Vector3(5.6, 0, -12.4), "cast:sand", 1.25], [Vector3(10.4, 0, -12.4), "cast:coke", 1.05]]:
		var o: Vector3 = bay[0]
		for y: float in [0.13, 0.39, 0.65]:
			Kit.board(b, Vector3(4.2, 0.24, 0.22), Kit.at(o + Vector3(0, y, -1.7), Vector3(0, b.rng.randf_range(-1, 1), 0)))
			for x: float in [-2.1, 2.1]:
				Kit.board(b, Vector3(0.22, 0.24, 3.2), Kit.at(o + Vector3(x, y, -0.1), Vector3(0, b.rng.randf_range(-1, 1), 0)))
		Kit.heap(b, str(bay[1]), o + Vector3(0, 0, -0.1), Vector3(1.95, float(bay[2]), 1.6), int(o.x))
	for k: int in 14:   # coke that rolled off
		b.add("cast:coke", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k * 1.7).scaled(Vector3.ONE * b.rng.randf_range(0.06, 0.13)), Vector3(9.2 + b.rng.randf() * 2.6, 0, -10.75 + b.rng.randf() * 0.5)))
	_shovel(b, Vector3(7.9, 0, -10.9), Vector3(7.72, 1.25, -12.3))
	_shovel(b, Vector3(12.7, 0, -11.2), Vector3(12.62, 1.2, -12.2))
	_tool_rack(b, Vector3(0.6, 0, -12.6))
	_spare_flasks(b, Vector3(14.6, 0, -6.2))
	_brick_pallet(b, Vector3(-8.2, 0, -12.4), 0.12)
	_brick_pallet(b, Vector3(-10.1, 0, -12.7), -0.2)
	_barrow(b, Kit.at(Vector3(3.6, 0, -11.2), Vector3(0, 62, 0)))
	_bench(b, Vector3(14.6, 0, 11.6))
	for k: int in 5:
		KitProps.barrel(b, Kit.at(Vector3(-17.6 + (k % 3) * 0.72, 0, -12.8 + (k / 3) * 0.7), Vector3(0, k * 50, 0)), [Kit.RED, Kit.GREEN, Kit.IRON][k % 3])
	Kit.commit(b, "Things", root)
	for spot: Vector3 in [Vector3(-20.6, 0, -11.2), Vector3(16.2, 0, -11.6), Vector3(-20.6, 0, 11.2)]:
		_yard_lamp(root, spot)
	return root


static func _shovel(b: KitMesh.Builder, foot: Vector3, top: Vector3) -> void:
	var t: Transform3D = KitMesh.look_y(foot, top - foot)
	var l: float = foot.distance_to(top)
	Kit.board(b, Vector3(0.035, l - 0.3, 0.035), t * Kit.at(Vector3(0, l * 0.5 + 0.1, 0)))
	Kit.box(b, "steel", Vector3(0.24, 0.32, 0.014), t * Kit.at(Vector3(0, 0.16, 0.01), Vector3(6, 0, 0)), 0.004)
	Kit.board(b, Vector3(0.16, 0.034, 0.034), t * Kit.at(Vector3(0, l - 0.04, 0)))


## Skimmers, rammers and tapping rods leaning in their rack.
static func _tool_rack(b: KitMesh.Builder, o: Vector3) -> void:
	for x: float in [-1.5, 1.5]:
		Kit.board(b, Vector3(0.14, 1.9, 0.14), Kit.at(o + Vector3(x, 0.95, 0)))
		Kit.board(b, Vector3(0.1, 0.12, 1.1), Kit.at(o + Vector3(x, 0.06, 0.2)))
	for y: float in [0.5, 1.6]:
		Kit.board(b, Vector3(3.2, 0.14, 0.07), Kit.at(o + Vector3(0, y, 0.1)))
	for k: int in 7:
		var foot: Vector3 = o + Vector3(-1.2 + k * 0.4, 0, 0.62)
		var top: Vector3 = o + Vector3(-1.2 + k * 0.4 + 0.05 * sin(k * 2.1), 2.0 + 0.3 * sin(k * 1.3), 0.1)
		b.rod("cast:rust" if k % 3 else "dark_steel", foot, top, 0.018, 6)
		var tip: Transform3D = KitMesh.look_y(top, top - foot)
		match k % 3:
			0:
				b.cyl("dark_steel", 0.11, 0.03, tip * Kit.at(Vector3(0, 0.08, 0), Vector3(80, 0, 0)), 0.008, 12)
			1:
				b.cyl("steel", 0.06, 0.16, tip, 0.015, 10)
			_:
				Kit.box(b, "dark_steel", Vector3(0.3, 0.09, 0.02), tip, 0.005)


## Iron flask rings nobody needs today, leaning on each other.
static func _spare_flasks(b: KitMesh.Builder, o: Vector3) -> void:
	for k: int in 3:
		var r: float = 1.15 - k * 0.16
		var t: Transform3D = Kit.at(o + Vector3(0.25 * k, 0.2 + 0.36 * k, 0.08 * k), Vector3(2.0 * k, k * 25, 0))
		b.add("cast:rust", Kit.lathe(PackedVector3Array([Vector3(r - 0.04, -0.16, 1), Vector3(r + 0.07, -0.16, 1), Vector3(r + 0.07, -0.13, 1), Vector3(r, -0.12, 0), Vector3(r, 0.12, 0), Vector3(r + 0.07, 0.13, 1), Vector3(r + 0.07, 0.16, 1), Vector3(r - 0.04, 0.16, 1), Vector3(r - 0.04, -0.16, 1)]), 32), t)
		for q: int in 2:
			Kit.box(b, "dark_steel", Vector3(0.16, 0.12, 0.14), t * Kit.at(Vector3((r + 0.1) * (1 - 2 * q), 0, 0)), 0.02)


static func _brick_pallet(b: KitMesh.Builder, o: Vector3, turn: float) -> void:
	var t := Transform3D(Basis(Vector3.UP, turn), o)
	for z: float in [-0.42, 0.0, 0.42]:
		Kit.board(b, Vector3(1.3, 0.09, 0.12), t * Kit.at(Vector3(0, 0.045, z)))
	for k: int in 5:
		Kit.board(b, Vector3(0.2, 0.025, 1.08), t * Kit.at(Vector3(-0.54 + k * 0.27, 0.105, 0)))
	var a: Array = Kit.chamfered(Vector3(1.18, 0.8, 0.98), 0.01)
	b.add("cast:brick", a, t * Kit.at(Vector3(0, 0.52, 0)))
	for k: int in 6:
		Kit.box(b, "paint:#93502f", Vector3(0.23, 0.07, 0.11), t * Kit.at(Vector3(-0.4 + (k % 3) * 0.33, 0.955 + 0.07 * (k / 4), -0.2 + (k / 3) * 0.3), Vector3(0, k * 17, 0)), 0.008)


static func _barrow(b: KitMesh.Builder, t: Transform3D) -> void:
	var pan := PackedVector3Array([Vector3(0.34, 0, 1), Vector3(0.56, 0.32, 1), Vector3(0.53, 0.32, 1), Vector3(0.32, 0.03, 0), Vector3(0, 0.03, 0)])
	b.add("cast:rust", Kit.lathe(pan, 16), t * Transform3D(Basis.from_scale(Vector3(1.25, 1.0, 0.8)), Vector3(0.05, 0.42, 0)))
	Kit.heap(b, "cast:sand", t * Vector3(0.05, 0.66, 0), Vector3(0.6, 0.22, 0.38), 3)
	for z: float in [-0.26, 0.26]:
		Kit.board(b, Vector3(1.7, 0.05, 0.05), t * Kit.at(Vector3(-0.28, 0.42, z), Vector3(0, 6 * signf(z), -5)))
		b.rod(Kit.IRON, t * Vector3(-0.4, 0.42, z), t * Vector3(-0.46, 0, z * 1.1), 0.02, 6)
	b.cyl("rubber", 0.2, 0.08, t * Kit.at(Vector3(0.82, 0.2, -0.04), Vector3(90, 0, 0)), 0.03, 16)
	b.cyl("steel", 0.09, 0.1, t * Kit.at(Vector3(0.82, 0.2, -0.05), Vector3(90, 0, 0)), 0.01, 10)


static func _bench(b: KitMesh.Builder, o: Vector3) -> void:
	for k: int in 3:
		Kit.board(b, Vector3(2.4, 0.06, 0.24), Kit.at(o + Vector3(0, 0.8, -0.26 + k * 0.26)))
	for x: float in [-1.0, 1.0]:
		for z: float in [-0.28, 0.28]:
			Kit.board(b, Vector3(0.1, 0.77, 0.1), Kit.at(o + Vector3(x, 0.385, z)))
	Kit.board(b, Vector3(2.0, 0.05, 0.5), Kit.at(o + Vector3(0, 0.22, 0)))
	Kit.box(b, Kit.GREEN, Vector3(0.2, 0.2, 0.3), Kit.at(o + Vector3(0.75, 0.93, 0.18)), 0.03)
	Kit.box(b, "steel", Vector3(0.24, 0.12, 0.09), Kit.at(o + Vector3(0.75, 1.05, 0.3)), 0.01)
	b.rod("steel", o + Vector3(0.6, 0.94, 0.42), o + Vector3(0.9, 0.94, 0.42), 0.014, 6)
	b.cyl("cast:rust", 0.13, 0.24, Kit.at(o + Vector3(-0.7, 0.83, 0.1)), 0.01, 14)
	b.cyl(Kit.CREAM, 0.05, 0.09, Kit.at(o + Vector3(-0.35, 0.83, 0.2)), 0.008, 12)
	KitProps.crate(b, Kit.at(o + Vector3(-0.4, 0.245, 0), Vector3(0, 8, 0)), Vector3(0.6, 0.3, 0.4), Kit.RED)


## A swan-necked lamp on a post.
static func _yard_lamp(root: Node3D, o: Vector3) -> void:
	var b: KitMesh.Builder = Kit.builder(8002)
	var in_: float = -signf(o.z)
	b.cyl("concrete", 0.3, 0.3, Kit.at(Vector3(0, -0.02, 0)), 0.04, 12)
	b.rod(Kit.IRON, Vector3(0, 0.25, 0), Vector3(0, 5.0, 0), 0.065, 10)
	var neck := PackedVector3Array()
	for k: int in 9:
		var a: float = PI * k / 8.0
		neck.append(Vector3(0, 4.95 + sin(a) * 0.55, in_ * (0.45 - cos(a) * 0.45)))
	b.tube(Kit.IRON, neck, 0.035, 7)
	b.add(Kit.GREEN, Kit.lathe(PackedVector3Array([Vector3(0.36, 0, 1), Vector3(0.3, 0.1, 0), Vector3(0.1, 0.24, 0.4), Vector3(0.06, 0.36, 1), Vector3(0, 0.36, 0)]), 20), Kit.at(Vector3(0, 4.62, in_ * 0.9)))
	b.add("trim:#ffcf8a", Kit.lathe(PackedVector3Array([Vector3(0, -0.06, 0), Vector3(0.1, -0.02, 0), Vector3(0.12, 0.08, 0), Vector3(0, 0.12, 0)]), 12), Kit.at(Vector3(0, 4.62, in_ * 0.9)))
	var n: Node3D = Kit.frame("YardLamp", o, root)
	Kit.commit(b, "Post", n)
	Kit.light("Light", Vector3(0, 4.45, in_ * 0.9), Color(1.0, 0.78, 0.5), 2.6, 13.0, n)


## Where the hook hangs. Put it a finger over the ground; r = its radius.
static func land_mark(r: float = 0.9) -> Node3D:
	var root: Node3D = Kit.node("LandMark")
	var mi := MeshInstance3D.new()
	mi.name = "Mark"
	var q := PlaneMesh.new()
	q.size = Vector2(r, r) * 2.0
	mi.mesh = q
	mi.position.y = 0.03
	mi.material_override = Kit.shader_mat(MARK)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return root


static func set_mark(mark: Node3D, near: float, good: bool) -> void:
	var m: ShaderMaterial = (mark.get_node("Mark") as MeshInstance3D).material_override
	m.set_shader_parameter("near", clampf(near, 0.0, 1.0))
	m.set_shader_parameter("good", 1.0 if good else 0.0)


# --- The crane -------------------------------------------------------------------------------------------

## The gantry crane in the yard's frame. "Bridge" runs along X (BRIDGE_X), its "Trolley" along Z (TROLLEY_Z),
## the "Hook" hangs from that; its origin is where the ropes end, BLOCK_H over the hook's point. hang() moves it,
## or shift "Hook" and stretch "Rope" (it hangs from its origin to the Hook's). "Seat" is in the cab, facing -Z.
static func crane() -> Node3D:
	var root: Node3D = Kit.node("Crane")
	var b: KitMesh.Builder = Kit.builder(8010)
	for z: float in [-RAIL_Z, RAIL_Z]:
		Kit.box(b, "dark_steel", Vector3(36.9, 0.03, 0.3), Kit.at(Vector3(-2.75, 0.012, z)), 0.005)
		Kit.box(b, "cast:rust", Vector3(36.9, 0.1, 0.05), Kit.at(Vector3(-2.75, 0.07, z)), 0.01)
		Kit.box(b, "steel", Vector3(36.9, 0.05, 0.1), Kit.at(Vector3(-2.75, 0.135, z)), 0.012)
		for x: float in [-21.3, 15.75]:
			Kit.box(b, "hazard", Vector3(0.24, 0.62, 0.42), Kit.at(Vector3(x, 0.31, z)), 0.03)
			b.cyl("rubber", 0.13, 0.12, Kit.at(Vector3(x - 0.12 * signf(x), 0.47, z), Vector3(0, 0, 90 * signf(x))), 0.03, 12)
		for k: int in 18:
			Kit.box(b, "dark_steel", Vector3(0.14, 0.035, 0.24), Kit.at(Vector3(-20.6 + k * 2.1, 0.035, z)), 0.006)
	Kit.commit(b, "Rails", root)
	var bridge: Node3D = Kit.frame("Bridge", Vector3.ZERO, root)
	b = Kit.builder(8011)
	for s: float in [-1.0, 1.0]:
		_leg_frame(b, s)
	for s: float in [-1.0, 1.0]:
		_girder(b, 0.78 * s)
	for z: float in [-10.1, -9.0, 9.0, 10.1]:
		Kit.box(b, Kit.OCHRE, Vector3(1.4, 0.2, 0.18), Kit.at(Vector3(0, 9.42, z)), 0.02)
	# The walkway along the girder, with its rail; the current comes along a looped cable below it.
	Kit.box(b, "cast:tread", Vector3(0.62, 0.05, 20.2), Kit.at(Vector3(1.22, 9.98, 0)), 0.01)
	for k: int in 11:
		Kit.bar(b, Kit.IRON, Vector3(0.84, 9.5, -10.0 + k * 2.0), Vector3(1.46, 9.94, -10.0 + k * 2.0), 0.05, 0.05)
	KitProps.railing(b, Transform3D.IDENTITY, Vector3(1.5, 10.0, -10.0), Vector3(1.5, 10.0, 10.0), 0.95, Kit.OCHRE)
	b.rod("steel", Vector3(-1.1, 9.35, -9.8), Vector3(-1.1, 9.35, 9.8), 0.014, 5)
	for k: int in 10:
		var z: float = -9.6 + k * 1.92
		KitProps.cable(b, Transform3D.IDENTITY, Vector3(-1.1, 9.33, z), Vector3(-1.1, 9.33, z + 1.92), 0.32, 0.016)
	for z: float in [-9.8, 0.0, 9.8]:
		Kit.bar(b, Kit.IRON, Vector3(-0.8, 9.35, z), Vector3(-1.14, 9.35, z), 0.04, 0.04)
	# What it carries, in raised letters, and the maker's plate.
	for s: float in [-1.0, 1.0]:
		Kit.box(b, "paint:#2f3a36", Vector3(0.03, 0.56, 1.9), Kit.at(Vector3(0.9 * s, 9.72, 0)), 0.006)
		Kit.letters(b, Kit.CREAM, "10 t", 0.4, 0.012, Kit.at(Vector3(0.918 * s, 9.72, 0), Vector3(0, 90 * s, 0)))
	_cab(b)
	Kit.commit(b, "Frame", bridge)
	Kit.marker("Seat", Vector3(0, 1.56, 8.95), bridge)
	var trolley: Node3D = Kit.frame("Trolley", Vector3.ZERO, bridge)
	b = Kit.builder(8012)
	_trolley(b)
	Kit.commit(b, "Winch", trolley)
	var rope: Node3D = Kit.frame("Rope", Vector3(0, ROPE_TOP, 0), trolley)
	b = Kit.builder(8013)
	for x: float in [-0.17, 0.17]:
		for z: float in [-0.05, 0.05]:
			b.add("dark_steel", Kit.lathe(PackedVector3Array([Vector3(0.014, 0, 0), Vector3(0.014, 1, 0)]), 6), Kit.at(Vector3(x, -1, z)), 0.5, 0.0)
	Kit.commit(b, "Falls", rope)
	var hook: Node3D = Kit.frame("Hook", Vector3(0, ROPE_TOP - 0.4, 0), trolley)
	b = Kit.builder(8014)
	_block(b)
	Kit.commit(b, "Block", hook).position.y = -BLOCK_H
	hang(root, HOOK_Y.y)
	return root


## The hook's point at `y` over the ground; swing = how far the rope leans, radians along X and Z.
static func hang(one: Node3D, y: float, swing: Vector2 = Vector2.ZERO) -> void:
	var trolley: Node3D = one.get_node("Bridge/Trolley")
	var hook: Node3D = trolley.get_node("Hook")
	var rope: Node3D = trolley.get_node("Rope")
	var lean := Basis(Vector3.BACK, swing.x) * Basis(Vector3.RIGHT, -swing.y)
	var l: float = maxf(ROPE_TOP - y - BLOCK_H, 0.05)
	hook.transform = Transform3D(lean, Vector3(0, ROPE_TOP, 0) - lean.y * l)
	rope.transform = Transform3D(lean * Basis.from_scale(Vector3(1, l, 1)), Vector3(0, ROPE_TOP, 0))


## One end of the bridge: a sill on two wheel trucks and an A of box legs with ties.
static func _leg_frame(b: KitMesh.Builder, s: float) -> void:
	var z: float = RAIL_Z * s
	Kit.box(b, Kit.OCHRE, Vector3(4.5, 0.4, 0.3), Kit.at(Vector3(0, 0.76, z)), 0.03)
	for y: float in [0.55, 0.97]:
		Kit.box(b, Kit.OCHRE, Vector3(4.5, 0.035, 0.42), Kit.at(Vector3(0, y, z)), 0.008)
	for x: float in [-1.75, 1.75]:
		for dx: float in [-0.34, 0.34]:
			b.cyl("steel", 0.23, 0.12, Kit.at(Vector3(x + dx, 0.39, z - 0.06), Vector3(90, 0, 0)), 0.02, 20)
			b.cyl("steel", 0.27, 0.025, Kit.at(Vector3(x + dx, 0.39, z - 0.075), Vector3(90, 0, 0)), 0.008, 20)
			b.cyl("dark_steel", 0.08, 0.36, Kit.at(Vector3(x + dx, 0.39, z - 0.18), Vector3(90, 0, 0)), 0.02, 10)
		for dz: float in [-0.17, 0.17]:
			Kit.box(b, Kit.IRON, Vector3(1.1, 0.24, 0.03), Kit.at(Vector3(x, 0.45, z + dz)), 0.008)
		Kit.box(b, "hazard", Vector3(0.05, 0.3, 0.42), Kit.at(Vector3(x + 0.66 * signf(x), 0.42, z)), 0.01)
	Kit.box(b, Kit.GREEN, Vector3(0.5, 0.34, 0.36), Kit.at(Vector3(1.0, 1.15, z)), 0.04)      # the travel motor
	b.cyl(Kit.GREEN, 0.15, 0.42, Kit.at(Vector3(0.75, 1.17, z), Vector3(0, 0, 90)), 0.03, 14)
	for sx: float in [-1.0, 1.0]:
		var foot := Vector3(1.8 * sx, 0.95, z)
		var top := Vector3(0.78 * sx, 9.32, z)
		Kit.bar(b, Kit.OCHRE, foot, top, 0.3, 0.26)
		Kit.box(b, Kit.OCHRE, Vector3(0.6, 0.04, 0.42), Kit.at(Vector3(1.78 * sx, 1.0, z)), 0.008)
		for dy: float in [0.32, 0.68]:   # splice plates
			var p: Vector3 = foot.lerp(top, dy)
			var t: Transform3D = KitMesh.look_y(p, top - foot)
			for f: float in [-0.14, 0.14]:
				Kit.box(b, Kit.OCHRE, Vector3(0.26, 0.56, 0.02), t * Kit.at(Vector3(0, 0, f)), 0.004)
				for q: int in 6:
					Kit.rivet(b, t * Vector3(-0.09 + 0.18 * (q % 2), -0.2 + 0.2 * (q / 2), f * 1.07), t.basis.z * f)
		# A knee up to the girder.
		Kit.bar(b, Kit.OCHRE, foot.lerp(top, 0.78), Vector3(0.78 * sx, 9.32, z - 2.2 * s), 0.14, 0.12)
	for f: float in [0.42, 0.72]:
		var x: float = lerpf(1.8, 0.78, f)
		var y: float = lerpf(0.95, 9.32, f)
		Kit.bar(b, Kit.OCHRE, Vector3(-x, y, z), Vector3(x, y, z), 0.16, 0.12)
	Kit.angle_iron(b, Kit.OCHRE, Vector3(-1.33, 4.5, z), Vector3(1.05, 6.95, z), 0.09)
	Kit.angle_iron(b, Kit.OCHRE, Vector3(1.33, 4.5, z), Vector3(-1.05, 6.95, z), 0.09)
	Kit.box(b, Kit.OCHRE, Vector3(2.1, 0.22, 0.34), Kit.at(Vector3(0, 9.36, z)), 0.02)
	if s < 0.0:
		KitProps.ladder(b, Kit.at(Vector3(0, 1.0, z - 0.12), Vector3(0, 180, 0)), 9.0, Kit.IRON)


## A lattice girder along Z at x.
static func _girder(b: KitMesh.Builder, x: float) -> void:
	for y: float in [9.36, 10.1]:
		Kit.box(b, Kit.OCHRE, Vector3(0.2, 0.14, 20.4), Kit.at(Vector3(x, y, 0)), 0.02)
	Kit.box(b, "steel", Vector3(0.07, 0.06, 20.0), Kit.at(Vector3(x, 10.2, 0)), 0.012)
	var n: int = 14
	for k: int in n:
		var z0: float = -10.1 + 20.2 * k / n
		var z1: float = -10.1 + 20.2 * (k + 1) / n
		Kit.bar(b, Kit.OCHRE, Vector3(x, 9.38, z0 if k % 2 == 0 else z1), Vector3(x, 10.08, z1 if k % 2 == 0 else z0), 0.075, 0.06)
		Kit.box(b, Kit.OCHRE, Vector3(0.09, 0.68, 0.06), Kit.at(Vector3(x, 9.73, z0)), 0.01)
		Kit.box(b, Kit.OCHRE, Vector3(0.025, 0.26, 0.34), Kit.at(Vector3(x + 0.1 * signf(x), 10.02 if k % 2 == 0 else 9.46, z1)), 0.005)


## The driver's cab between the legs on the open side: open at the back, glazed in front and at the sides.
static func _cab(b: KitMesh.Builder) -> void:
	var y: float = 1.5
	for z: float in [8.1, 9.75]:
		Kit.bar(b, Kit.IRON, Vector3(-1.62, y - 0.12, z), Vector3(1.62, y - 0.12, z), 0.14, 0.1)
	for x: float in [-1.62, 1.62]:
		Kit.bar(b, Kit.IRON, Vector3(x, y - 0.12, 8.05), Vector3(x, y - 0.12, 9.8), 0.12, 0.1)
	Kit.box(b, "cast:tread", Vector3(1.9, 0.06, 1.95), Kit.at(Vector3(0, y + 0.02, 8.92)), 0.01)
	for x: float in [-0.9, 0.9]:
		for z: float in [8.0, 9.85]:
			Kit.box(b, Kit.GREEN, Vector3(0.09, 2.35, 0.09), Kit.at(Vector3(x, y + 1.2, z)), 0.012)
		Kit.box(b, Kit.GREEN, Vector3(0.05, 0.86, 1.8), Kit.at(Vector3(x, y + 0.47, 8.92)), 0.012)
		Kit.box(b, Kit.CREAM, Vector3(0.056, 0.1, 1.8), Kit.at(Vector3(x, y + 0.8, 8.92)), 0.006)
		Kit.box(b, Kit.GREEN, Vector3(0.07, 0.07, 1.8), Kit.at(Vector3(x, y + 1.62, 8.92)), 0.01)
		Kit.box(b, "glasshouse", Vector3(0.015, 0.68, 0.86), Kit.at(Vector3(x, y + 1.25, 8.48)), 0.003)
		Kit.box(b, Kit.GREEN, Vector3(0.06, 0.7, 0.05), Kit.at(Vector3(x, y + 1.25, 8.93)), 0.008)
	Kit.box(b, Kit.GREEN, Vector3(1.75, 0.72, 0.05), Kit.at(Vector3(0, y + 0.4, 8.0)), 0.012)
	Kit.box(b, Kit.GREEN, Vector3(1.75, 0.07, 0.07), Kit.at(Vector3(0, y + 1.7, 8.0)), 0.01)
	for x: float in [-0.44, 0.44]:
		Kit.box(b, "glasshouse", Vector3(0.82, 0.86, 0.015), Kit.at(Vector3(x, y + 1.22, 8.0)), 0.003)
	Kit.box(b, Kit.GREEN, Vector3(0.05, 0.95, 0.06), Kit.at(Vector3(0, y + 1.22, 8.0)), 0.008)
	# A shallow tin roof with a rain lip, short at the back so the driver is seen.
	for x: float in [-0.55, 0.55]:
		Kit.box(b, "cast:rust", Vector3(1.18, 0.035, 2.2), Kit.at(Vector3(x, y + 2.42, 8.85), Vector3(0, 0, -7 * signf(x))), 0.006)
	for k: int in 7:
		for x: float in [-0.55, 0.55]:
			Kit.box(b, "cast:rust", Vector3(1.16, 0.03, 0.05), Kit.at(Vector3(x, y + 2.45, 7.9 + k * 0.32), Vector3(0, 0, -7 * signf(x))), 0.008)
	Kit.box(b, Kit.GREEN, Vector3(1.9, 0.12, 0.08), Kit.at(Vector3(0, y + 2.33, 9.85)), 0.012)
	# The controls: two drum controllers with their cranks, a bell pull.
	for x: float in [-0.42, 0.42]:
		b.cyl(Kit.IRON, 0.16, 0.72, Kit.at(Vector3(x, y + 0.05, 8.28)), 0.03, 16)
		b.cyl("cast:bronze", 0.17, 0.04, Kit.at(Vector3(x, y + 0.77, 8.28)), 0.01, 16)
		b.rod("steel", Vector3(x, y + 0.8, 8.28), Vector3(x, y + 0.9, 8.28), 0.02, 6)
		Kit.box(b, "steel", Vector3(0.24, 0.025, 0.04), Kit.at(Vector3(x + 0.08, y + 0.9, 8.28), Vector3(0, 28 * signf(x), 0)), 0.006)
		b.rod(Kit.RED, Vector3(x + 0.17, y + 0.9, 8.23), Vector3(x + 0.17, y + 1.0, 8.23), 0.024, 8)
	KitProps.cable(b, Transform3D.IDENTITY, Vector3(-0.88, y + 0.85, 9.83), Vector3(0.88, y + 0.85, 9.83), 0.1, 0.012)
	# Steps up from the ground at the back.
	for x: float in [-0.3, 0.3]:
		Kit.bar(b, Kit.IRON, Vector3(x, 0.2, 10.3), Vector3(x, y + 0.02, 9.9), 0.05, 0.03)
	for k: int in 4:
		Kit.box(b, "dark_steel", Vector3(0.6, 0.03, 0.16), Kit.at(Vector3(0, 0.4 + k * 0.3, 10.24 - k * 0.092)), 0.006)


static func _trolley(b: KitMesh.Builder) -> void:
	for x: float in [-0.78, 0.78]:
		Kit.box(b, Kit.IRON, Vector3(0.16, 0.2, 1.7), Kit.at(Vector3(x, 10.46, 0)), 0.02)
		for z: float in [-0.6, 0.6]:
			b.cyl("steel", 0.15, 0.09, Kit.at(Vector3(x + 0.045, 10.38, z), Vector3(0, 0, 90)), 0.015, 16)
	for z: float in [-0.72, 0.72]:
		Kit.box(b, Kit.IRON, Vector3(1.6, 0.16, 0.12), Kit.at(Vector3(0, 10.48, z)), 0.015)
	b.cyl("dark_steel", 0.24, 1.0, Kit.at(Vector3(0.5, 10.78, 0), Vector3(0, 0, 90)), 0.02, 20)
	for k: int in 9:   # rope on the drum
		b.add("steel", Kit.lathe(PackedVector3Array([Vector3(0.24, -0.022, 0), Vector3(0.264, 0, 0.6), Vector3(0.24, 0.022, 0)]), 20), Kit.at(Vector3(-0.36 + k * 0.09, 10.78, 0), Vector3(0, 0, 90)))
	for x: float in [-0.56, 0.52]:
		b.cyl(Kit.IRON, 0.33, 0.05, Kit.at(Vector3(x + 0.05, 10.78, 0), Vector3(0, 0, 90)), 0.012, 20)
	Kit.box(b, Kit.GREEN, Vector3(0.36, 0.46, 0.5), Kit.at(Vector3(-0.76, 10.78, 0)), 0.05)
	b.cyl(Kit.GREEN, 0.19, 0.55, Kit.at(Vector3(-0.72, 10.76, 0.2), Vector3(90, 0, 0)), 0.03, 16)
	Kit.box(b, "cast:rust", Vector3(1.5, 0.03, 0.62), Kit.at(Vector3(0.02, 11.16, -0.28), Vector3(-16, 0, 0)), 0.006)
	Kit.box(b, "cast:rust", Vector3(1.5, 0.03, 0.62), Kit.at(Vector3(0.02, 11.16, 0.28), Vector3(16, 0, 0)), 0.006)
	for x: float in [-0.7, 0.72]:
		b.rod(Kit.IRON, Vector3(x, 10.5, -0.5), Vector3(x, 11.1, -0.45), 0.02, 5)
		b.rod(Kit.IRON, Vector3(x, 10.5, 0.5), Vector3(x, 11.1, 0.45), 0.02, 5)


## The hook block: two cheeks, sheaves, a swivel and a forged hook whose saddle is the origin.
static func _block(b: KitMesh.Builder) -> void:
	for z: float in [-0.13, 0.13]:
		Kit.box(b, Kit.OCHRE, Vector3(0.5, 0.5, 0.03), Kit.at(Vector3(0, 0.78, z)), 0.012)
		Kit.box(b, "hazard", Vector3(0.52, 0.12, 0.034), Kit.at(Vector3(0, 0.6, z)), 0.006)
	for x: float in [-0.14, 0.14]:
		b.cyl("steel", 0.17, 0.16, Kit.at(Vector3(x, 0.84, -0.08), Vector3(90, 0, 0)), 0.03, 18)
	Kit.box(b, "dark_steel", Vector3(0.3, 0.1, 0.24), Kit.at(Vector3(0, 0.5, 0)), 0.02)
	b.cyl("steel", 0.07, 0.14, Kit.at(Vector3(0, 0.34, 0)), 0.02, 12)
	var c := PackedVector3Array([Vector3(0, 0.36, 0), Vector3(0, 0.26, 0)])
	for k: int in 12:
		var a: float = lerpf(PI * 0.42, PI * 1.95, k / 11.0)
		c.append(Vector3(cos(a) * 0.12, 0.1 + sin(a) * 0.13, 0))
	b.tube("dark_steel", c, 0.034, 8)


## The lifting magnet, a child of the crane's "Hook": it hangs on the hook's point, its face MAGNET_H under that.
static func magnet() -> Node3D:
	var root: Node3D = Kit.node("Magnet")
	var b: KitMesh.Builder = Kit.builder(8020)
	var y: float = -MAGNET_H
	b.add(Kit.RED, Kit.lathe(PackedVector3Array([Vector3(0.2, y + 0.02, 0), Vector3(0.6, y + 0.02, 0.4), Vector3(0.62, y + 0.0, 1), Vector3(0.68, y + 0.0, 1), Vector3(0.7, y + 0.03, 1), Vector3(0.7, y + 0.17, 0), Vector3(0.66, y + 0.23, 1), Vector3(0.3, y + 0.3, 0), Vector3(0.26, y + 0.4, 1), Vector3(0, y + 0.4, 0)]), 32), Transform3D.IDENTITY)
	b.cyl("steel", 0.2, 0.05, Kit.at(Vector3(0, y, 0)), 0.01, 20)
	for k: int in 8:
		var a: float = TAU * k / 8.0
		var out := Vector3(cos(a), 0, sin(a))
		Kit.box(b, Kit.RED, Vector3(0.4, 0.1, 0.03), Transform3D(Basis(out, Vector3.UP, out.cross(Vector3.UP)) * Basis(Vector3.BACK, -0.17), out * 0.46 + Vector3(0, y + 0.28, 0)), 0.006)
		b.add("steel", KitMesh.bolt(0.03, 0.025), Kit.at(out * 0.62 + Vector3(0, y + 0.235, 0) + Vector3(cos(a + 0.4) - cos(a), 0, sin(a + 0.4) - sin(a)) * 0.6), -1.0, 0.0)
	for k: int in 3:
		var a: float = TAU * k / 3.0
		_chain(b, Vector3(cos(a) * 0.4, y + 0.34, sin(a) * 0.4), Vector3(0, 0.0, 0))
	Kit.box(b, "rubber", Vector3(0.14, 0.12, 0.12), Kit.at(Vector3(0.14, y + 0.44, 0.0)), 0.02)
	b.tube("rubber", PackedVector3Array([Vector3(0.14, y + 0.48, 0), Vector3(0.3, y + 0.8, 0.06), Vector3(0.26, 0.0, 0.1), Vector3(0.2, 0.5, 0.16)]), 0.018, 6, 0.2)
	Kit.commit(b, "Body", root).position.y = -BLOCK_H
	return root


static func _chain(b: KitMesh.Builder, a: Vector3, c: Vector3) -> void:
	var n: int = maxi(2, int(a.distance_to(c) / 0.13))
	for k: int in n:
		var t: Transform3D = KitMesh.look_y(a.lerp(c, (k + 0.5) / n), c - a)
		var turn: float = PI * 0.5 * (k % 2)
		for s: float in [-0.028, 0.028]:
			var off := Vector3(cos(turn) * s, 0, sin(turn) * s)
			b.add("dark_steel", Kit.lathe(PackedVector3Array([Vector3(0.0, -0.085, 1), Vector3(0.013, -0.07, 1), Vector3(0.013, 0.07, 1), Vector3(0.0, 0.085, 1)]), 5), t * Transform3D(Basis(), off), -1.0, 0.0)


# --- Crates ----------------------------------------------------------------------------------------------

## A slatted crate of one metal, 1.5 x 1.2 m, its sign on all four sides and an iron plate on top for the
## magnet (CRATE_TOP). sign = the picture painted on it, "" = the metal's own.
static func crate(metal: String, sign_of: String = "") -> Node3D:
	var root: Node3D = Kit.node("Crate_" + metal)
	var shown: String = metal if sign_of == "" else sign_of
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = KitMesh.cached("cast_crate:%s:%s" % [metal, shown], func() -> Resource:
		var b: KitMesh.Builder = Kit.builder(8100 + Kit.METALS.find(metal))
		_crate(b, metal, shown)
		return b.commit()) as Mesh
	KitMat.apply(mi)
	Kit.dress(mi)
	root.add_child(mi)
	return root


static func _crate(b: KitMesh.Builder, metal: String, shown: String) -> void:
	var s := Vector3(1.5, 0.86, 1.2)
	for z: float in [-0.4, 0.4]:
		Kit.board(b, Vector3(1.5, 0.1, 0.12), Kit.at(Vector3(0, 0.05, z)))
	Kit.board(b, Vector3(s.x - 0.06, 0.04, s.z - 0.06), Kit.at(Vector3(0, 0.12, 0)))
	for k: int in 4:
		var y: float = 0.2 + k * 0.205
		for sg: float in [-1.0, 1.0]:
			Kit.board(b, Vector3(s.x, 0.175, 0.03), Kit.at(Vector3(b.rng.randf_range(-0.012, 0.012), y, sg * (s.z * 0.5 - 0.015)), Vector3(0, 0, b.rng.randf_range(-0.7, 0.7))))
			Kit.board(b, Vector3(0.03, 0.175, s.z - 0.07), Kit.at(Vector3(sg * (s.x * 0.5 - 0.02), y, 0), Vector3(b.rng.randf_range(-0.7, 0.7), 0, 0)))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			Kit.board(b, Vector3(0.09, 0.84, 0.09), Kit.at(Vector3(x * (s.x * 0.5 - 0.08), 0.52, z * (s.z * 0.5 - 0.08))))
			Kit.box(b, "cast:rust", Vector3(0.12, 0.82, 0.012), Kit.at(Vector3(x * (s.x * 0.5 - 0.055), 0.5, z * (s.z * 0.5 + 0.006))), 0.003)
			Kit.box(b, "cast:rust", Vector3(0.012, 0.82, 0.12), Kit.at(Vector3(x * (s.x * 0.5 + 0.004), 0.5, z * (s.z * 0.5 - 0.055))), 0.003)
			for y: float in [0.2, 0.8]:
				Kit.rivet(b, Vector3(x * (s.x * 0.5 - 0.055), y, z * (s.z * 0.5 + 0.012)), Vector3(0, 0, z), 0.018)
	# The iron it is lifted by: four straps up from the sides to a plate.
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			Kit.bar(b, Kit.IRON, Vector3(x * 0.42, 0.9, z * 0.585), Vector3(x * 0.2, CRATE_TOP - 0.03, z * 0.16), 0.05, 0.016)
			Kit.bar(b, Kit.IRON, Vector3(x * 0.42, 0.1, z * 0.607), Vector3(x * 0.42, 0.91, z * 0.607), 0.05, 0.012)
	b.cyl("dark_steel", 0.25, 0.045, Kit.at(Vector3(0, CRATE_TOP - 0.045, 0)), 0.01, 20)
	_scrap(b, metal)
	for k: int in 4:
		var side: float = PI * 0.5 * k
		var out: float = s.z * 0.5 + 0.014 if k % 2 == 0 else s.x * 0.5 + 0.012
		_sign(b, shown, 0.66, Transform3D(Basis(Vector3.UP, side), Basis(Vector3.UP, side) * Vector3(0, 0.51, out)))


## What is in it, heaped to the rim.
static func _scrap(b: KitMesh.Builder, metal: String) -> void:
	var key: String = "cast:" + metal
	match metal:
		"tin":
			for k: int in 15:
				var row: int = k / 5
				b.add(key, Kit.chamfered(Vector3(0.24, 0.1, 0.92 - row * 0.1), 0.025), Kit.at(Vector3(-0.54 + (k % 5) * 0.27, 0.62 + row * 0.105, 0), Vector3(0, b.rng.randf_range(-3, 3), 0)))
			return
		"steel":
			for k: int in 6:
				var t: Transform3D = Kit.at(Vector3(0, 0.68 + 0.13 * (k / 3), -0.36 + (k % 3) * 0.34), Vector3(0, b.rng.randf_range(-4, 4), b.rng.randf_range(-3, 3)))
				b.add(key, Kit.chamfered(Vector3(1.24, 0.12, 0.02), 0.004), t)
				for y: float in [-0.06, 0.06]:
					b.add(key, Kit.chamfered(Vector3(1.24, 0.018, 0.15), 0.004), t * Kit.at(Vector3(0, y, 0)))
			return
		"cold":
			for k: int in 9:
				var t: Transform3D = Kit.at(Vector3(b.rng.randf_range(-0.05, 0.05), 0.66 + 0.12 * (k / 5), -0.44 + (k % 5) * 0.21 + 0.1 * (k / 5)), Vector3(0, b.rng.randf_range(-5, 5), 90))
				b.add(key, KitMesh.bevel_cylinder(0.085, 1.2, 0.01, 12), t * Kit.at(Vector3(0, -0.6, 0)))
				if k % 3 == 0:
					b.add(key, KitMesh.bevel_cylinder(0.13, 0.05, 0.01, 14), t * Kit.at(Vector3(0, 0.3, 0)))
			return
		"bronze":
			var bell := PackedVector3Array([Vector3(0.36, 0, 1), Vector3(0.38, 0.03, 1), Vector3(0.27, 0.16, 0), Vector3(0.21, 0.34, 0), Vector3(0.18, 0.42, 0.8), Vector3(0, 0.47, 0)])
			b.add(key, Kit.lathe(bell, 22), Kit.at(Vector3(-0.32, 0.68, 0.05), Vector3(64, 24, 0)))
			for k: int in 3:   # a ship's screw
				b.add(key, KitMesh.pebble(k), Kit.at(Vector3(0.36, 0.76, 0), Vector3(12, 120 * k, 14)) * Transform3D(Basis.from_scale(Vector3(0.17, 0.05, 0.34)), Vector3(0, 0, 0.2)))
			b.add(key, KitMesh.bevel_cylinder(0.1, 0.16, 0.02, 14), Kit.at(Vector3(0.36, 0.72, 0), Vector3(12, 0, 14)))
	for k: int in 26:
		var p := Vector3(b.rng.randf_range(-0.55, 0.55), 0, b.rng.randf_range(-0.4, 0.4))
		p.y = 0.66 + 0.13 * (1.0 - absf(p.x) / 0.6) * (1.0 - absf(p.z) / 0.5) + b.rng.randf_range(-0.04, 0.05)
		var t: Transform3D = Kit.at(p, Vector3(b.rng.randf_range(-32, 32), b.rng.randf() * 360.0, b.rng.randf_range(-32, 32)))
		match metal:
			"glass":
				b.add(key, Kit.lathe(PackedVector3Array([Vector3(0, -0.035, 0), Vector3(1.0, -0.035, 1), Vector3(1.0, 0.035, 1), Vector3(0, 0.035, 0)]), 3 + k % 3), t * Transform3D(Basis.from_scale(Vector3(0.13 + 0.09 * b.rng.randf(), 0.8, 0.22)), Vector3.ZERO))
			"copper":
				if k % 3 == 0:
					b.add(key, KitMesh.bevel_cylinder(0.035, 0.5, 0.005, 10), t * Kit.at(Vector3(0, 0, -0.25), Vector3(90, 0, 0)))
				else:
					b.add(key, Kit.lathe(PackedVector3Array([Vector3(0.3, -0.2, 1), Vector3(0.315, -0.2, 1), Vector3(0.315, 0.2, 1), Vector3(0.3, 0.2, 1), Vector3(0.3, -0.2, 1)]), 6, 70.0), t * Kit.at(Vector3(0, -0.22, 0), Vector3(90, 0, 0)) * Kit.at(Vector3(-0.24, 0, -0.17)))
			_:
				b.add(key, KitMesh.pebble(k % 4), t * Transform3D(Basis.from_scale(Vector3(0.16, 0.12, 0.13)), Vector3.ZERO))


static func _sign(b: KitMesh.Builder, metal: String, size: float, t: Transform3D) -> void:
	var a: Array = KitMesh.quad(Vector2(size, size)).duplicate(true)
	var uv: PackedVector2Array = a[KitMesh.ARR_UV]
	for i: int in uv.size():
		uv[i].x += 2.0 * maxi(Kit.METALS.find(metal), 0)
	a[KitMesh.ARR_UV] = uv
	Kit.box(b, Kit.IRON, Vector3(size + 0.02, size + 0.02, 0.012), t, 0.003)
	b.add("cast:sign", a, t * Kit.at(Vector3(0, 0, 0.0075)), 0.5, 0.0)


## A sign on its own, 0.8 m, for a wall or a post: its middle is the origin.
static func sign(metal: String) -> Node3D:
	var root: Node3D = Kit.node("Sign_" + metal)
	var b: KitMesh.Builder = Kit.builder(8101)
	_sign(b, metal, 0.8, Transform3D.IDENTITY)
	Kit.commit(b, "Board", root)
	return root


## Four low bays in a row along X on timber skids; "Slot0..3" is where a crate stands.
static func rack() -> Node3D:
	var root: Node3D = Kit.node("Rack")
	var b: KitMesh.Builder = Kit.builder(8110)
	var half: float = RACK_STEP * RACK_SLOTS * 0.5
	for z: float in [-0.42, 0.42]:
		Kit.box(b, Kit.IRON, Vector3(half * 2.0, 0.05, 0.16), Kit.at(Vector3(0, 0.2, z)), 0.008)
		Kit.box(b, Kit.IRON, Vector3(half * 2.0, 0.14, 0.03), Kit.at(Vector3(0, 0.12, z)), 0.006)
	for k: int in RACK_SLOTS + 1:
		var x: float = -half + k * RACK_STEP
		Kit.board(b, Vector3(0.2, 0.1, 1.5), Kit.at(Vector3(x, 0.05, 0)))
		for z: float in [-0.78, 0.78]:
			Kit.angle_iron(b, Kit.RED, Vector3(x - 0.03, 0.0, z), Vector3(x - 0.03, 0.74, z), 0.08)
			Kit.box(b, "dark_steel", Vector3(0.2, 0.02, 0.2), Kit.at(Vector3(x, 0.01, z)), 0.004)
			Kit.box(b, Kit.OCHRE, Vector3(0.1, 0.12, 0.1), Kit.at(Vector3(x + 0.01, 0.7, z + 0.03)), 0.01)
		Kit.box(b, Kit.RED, Vector3(0.05, 0.08, 1.56), Kit.at(Vector3(x, 0.42, 0)), 0.008)
	for k: int in RACK_SLOTS:
		Kit.marker("Slot%d" % k, Vector3(-half + (k + 0.5) * RACK_STEP, 0.225, 0), root)
	Kit.commit(b, "Frame", root)
	return root


# --- Tarpaulins ------------------------------------------------------------------------------------------

## The covers of the yard as it was left, each already in its place in the yard's frame: "crane" over the cab
## of the crane parked at PARK_X, "furnace", "mould" (or a mould's kind). set_slip() pulls one off into a heap.
static func cover(kind: String) -> Node3D:
	var root: Node3D = Kit.node("Cover_" + kind)
	match kind:
		"crane":
			root.position = Vector3(PARK_X, 0, 8.95)
			_drape(root, Vector3.ZERO, Vector2(1.27, 1.27), 4.34, 1.0, 0.8, Vector3(0, 0, 2.95), Vector2(1.5, 0.9), Color("#3d4438"), Color("#66664f"), 1.2)
		"furnace":
			root.position = FURNACE_AT
			_drape(root, Vector3.ZERO, Vector2(2.08, 2.08), 6.15, 0.9, 0.12, Vector3(0.2, 0, 4.4), Vector2(2.3, 1.3), Color("#4a3b2c"), Color("#6f634d"), 3.7)
			_drape(root, Vector3(2.75, 0, 2.05), Vector2(1.1, 0.42), 3.86, 1.1, 0.5, Vector3(3.6, 0, 4.0), Vector2(1.0, 0.7), Color("#3a4246"), Color("#5f6662"), 8.1)
		_:
			root.position = MOULD_AT
			var r: float = float(MOULD_R.get(kind, 1.5)) + 0.74
			_drape(root, Vector3.ZERO, Vector2(r, r), 1.1, 0.03, 0.1, Vector3(0, 0, r + 1.6), Vector2(1.7, 0.8), Color("#3d4438"), Color("#66664f"), 5.4)
	return root


static func set_slip(one: Node3D, k: float) -> void:
	for n: Node in one.get_children():
		if n is MeshInstance3D and n.name.begins_with("Cloth"):
			((n as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("slip", clampf(k, 0.0, 1.0))
		elif n is Node3D and n.name.begins_with("Ties"):
			(n as Node3D).visible = k < 0.02


## Canvas over something about half.x by half.y (radii) and `top` high, down to `hem`; `sq` 0 = round, 1 = boxy.
## It falls straight from the edge into folds. When it is pulled off it lies at `heap`, `heap_size` wide.
static func _drape(root: Node3D, mid: Vector3, half: Vector2, top: float, hem: float, sq: float, heap: Vector3, heap_size: Vector2, dye: Color, faded: Color, seed_v: float) -> void:
	var around: int = 88
	var down: int = 20
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var crown: int = 7                       # rings that lie on top
	for j: int in down + 1:
		for i: int in around + 1:
			var a: float = TAU * (i % around) / around
			var c := Vector2(cos(a), sin(a))
			var boxy: float = 1.0 / pow(pow(absf(c.x), 6.0) + pow(absf(c.y), 6.0), 1.0 / 6.0)
			var edge: Vector2 = c * half * lerpf(1.0, boxy, sq)
			var p := Vector3.ZERO
			# Folds: broad ones that split into two, deeper the further it hangs.
			var fold: float = 0.6 * sin(a * 7.0 + seed_v) + 0.4 * sin(a * 16.0 + seed_v * 2.3 + sin(a * 3.0)) + 0.25 * sin(a * 29.0 + seed_v)
			if j <= crown:
				var k: float = float(j) / crown
				var sag: float = 0.1 * sin(a * 3.0 + seed_v) * k + 0.05 * sin(a * 8.0 + seed_v) * k * k
				sag *= 1.6 * (1.0 - k * k)   # level at the edge, or the cloth folds under itself there
				p = Vector3(edge.x * k, top - 0.2 * pow(k, 3.0) * minf(1.0, top) + sag * minf(1.0, top) * 0.8, edge.y * k)
			else:
				var k: float = float(j - crown) / (down - crown)
				var out: float = 1.0 + 0.05 * k + fold * lerpf(0.015, 0.085, k) * minf(1.0, (top - hem) * 0.5 + 0.3)
				# A rope is drawn round it two thirds down.
				out -= 0.05 * exp(-pow((k - 0.62) * 9.0, 2.0)) * (1.0 if top > 2.0 else 0.0)
				var low: float = hem + 0.13 * sin(a * 5.0 + seed_v) + 0.06 * sin(a * 13.0)
				p = Vector3(edge.x * out, lerpf(top - 0.2 * minf(1.0, top), maxf(low, 0.02), k), edge.y * out)
			v.append(mid + p)
			uv.append(Vector2(float(i) / around, float(j) / down))
			var h: float = sqrt(float(j) / down)
			uv2.append(Vector2(heap.x + c.x * h * heap_size.x * (1.0 + 0.2 * sin(a * 3.0 + seed_v)), heap.z + c.y * h * heap_size.y * (1.0 + 0.16 * sin(a * 5.0))))
	for j: int in down:
		for i: int in around:
			var o: int = j * (around + 1) + i
			idx.append_array([o, o + around + 2, o + 1, o, o + around + 1, o + around + 2])
	var st := SurfaceTool.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	arrays[Mesh.ARRAY_INDEX] = idx
	st.create_from_arrays(arrays)
	st.generate_normals()
	var n: int = root.get_child_count()
	var mi := MeshInstance3D.new()
	mi.name = "Cloth%d" % n
	mi.mesh = st.commit()
	mi.custom_aabb = (mi.mesh as ArrayMesh).get_aabb().merge(AABB(heap - Vector3(heap_size.x, 0, heap_size.y) * 1.3, Vector3(heap_size.x * 2.6, 0.9, heap_size.y * 2.6)))
	mi.set_surface_override_material(0, Kit.shader_mat(CLOTH, {"dye": dye, "faded": faded, "hem_y": hem}))
	root.add_child(mi)
	if top < 2.0:
		return
	var b: KitMesh.Builder = Kit.builder(8400 + n)
	var y: float = lerpf(top - 0.2, hem, 0.62)
	var rope := PackedVector3Array()
	for i: int in 65:
		var a: float = TAU * (i % 64) / 64.0
		var c := Vector2(cos(a), sin(a))
		var boxy: float = 1.0 / pow(pow(absf(c.x), 6.0) + pow(absf(c.y), 6.0), 1.0 / 6.0)
		var e: Vector2 = c * half * lerpf(1.0, boxy, sq) * 1.055
		rope.append(mid + Vector3(e.x, y + 0.05 * sin(a * 2.0 + seed_v), e.y))
	b.tube("paint:#8d7a58", rope, 0.018, 6)
	b.rod("paint:#8d7a58", rope[14], rope[14] + Vector3(0.05, -0.5, 0.06), 0.016, 5)
	b.rod("paint:#8d7a58", rope[14], rope[14] + Vector3(-0.06, -0.38, 0.07), 0.016, 5)
	Kit.commit(b, "Ties%d" % n, root)

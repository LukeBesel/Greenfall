extends RefCounted
## The things that lie at Anvil's later bases (data/planets/anvil/treasures.json "kind"), one to a base,
## with Edwin Marsh's three keepsakes and the planet's relic: small models built from plain shapes, like
## story/treasure_props.gd. The origin is on the ground, the front faces +z.
## They are drawn ten times too big in a node scaled down (U): at that size the building kit's worn
## paint, rust and timber (art/kit) have the right grain for a thing you can hold.

const TP := preload("res://story/treasure_props.gd")
const U: float = 0.1
const PAPER := Color(0.86, 0.82, 0.72)
const INK := Color(0.12, 0.12, 0.14)
const RED_INK := Color(0.62, 0.1, 0.08)
const RUST := "paint:#56341f"  # brown scale, with the kit's own rust where it has flaked
const TWINE := Color(0.62, 0.52, 0.36)

const HEIGHTS: Dictionary = {
	"approved_stamp": 0.22, "adding_roll": 0.22, "name_plate": 0.1, "anvil_ingot": 0.3,
	"flat_spoon": 0.28, "winch_bell": 0.38, "basin_line": 0.3, "depth_stick": 0.45, "wheel_tooth": 0.26,
	"rain_umbrella": 0.39, "wrong_teapot": 0.22, "wheel_chock": 0.2, "egg_shovel": 0.15, "slag_mirror": 0.31,
	"pipe_nest": 0.3, "tin_phone": 0.16, "steel_bow": 0.19, "plumb_bob": 0.31, "last_match": 0.09,
	"no_hands_clock": 0.4, "sunday_hat": 0.27,
}


static var _mats: Dictionary = {}
static var _wear: Texture2D
static var _made: Dictionary = {}


## Builds `kind` into `b`. False if it is not one of Anvil's.
static func build(kind: String, b: Node3D) -> bool:
	if not HEIGHTS.has(kind):
		return false
	if not _made.has(kind):
		var made := Node3D.new()
		_shape(kind, made)
		_made[kind] = _weld(made)
		made.free()
	var n := Node3D.new()
	n.scale = Vector3.ONE * U
	b.add_child(n)
	for part: Array in _made[kind]:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.material_override = part[1]
		for i: int in (part[2] as Array).size():
			mi.set_surface_override_material(i, part[2][i])
		n.add_child(mi)
	return true


static func _shape(kind: String, n: Node3D) -> void:
	match kind:
		"approved_stamp": _approved_stamp(n)
		"adding_roll": _adding_roll(n)
		"name_plate": _name_plate(n)
		"anvil_ingot": _anvil_ingot(n)
		"flat_spoon": _flat_spoon(n)
		"winch_bell": _winch_bell(n)
		"basin_line": _basin_line(n)
		"depth_stick": _depth_stick(n)
		"wheel_tooth": _wheel_tooth(n)
		"rain_umbrella": _rain_umbrella(n)
		"wrong_teapot": _wrong_teapot(n)
		"wheel_chock": _wheel_chock(n)
		"egg_shovel": _egg_shovel(n)
		"slag_mirror": _slag_mirror(n)
		"pipe_nest": _pipe_nest(n)
		"tin_phone": _tin_phone(n)
		"steel_bow": _steel_bow(n)
		"plumb_bob": _plumb_bob(n)
		"last_match": _last_match(n)
		"no_hands_clock": _no_hands_clock(n)
		"sunday_hat": _sunday_hat(n)


## One mesh for each material, kept for the next time the thing is shown: [mesh, material, the kit's own materials].
static func _weld(n: Node3D) -> Array:
	var out: Array = []
	var by_mat: Dictionary = {}
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = c
		var t: Transform3D = mi.transform
		var p: Node = mi.get_parent()
		while p != n:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		if mi.material_override == null:  # the kit's: grime and grain are set out from its own origin
			var st: Array = mi.mesh.surface_get_arrays(0) if mi.mesh.get_surface_count() == 1 else []
			var whole := ArrayMesh.new()
			for i: int in mi.mesh.get_surface_count():
				var a: Array = st if not st.is_empty() else mi.mesh.surface_get_arrays(i)
				a[Mesh.ARRAY_VERTEX] = t * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
				a[Mesh.ARRAY_NORMAL] = Transform3D(t.basis.orthonormalized(), Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)
				whole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			out.append([whole, null, range(mi.mesh.get_surface_count()).map(func(i: int) -> Material: return mi.get_active_material(i))])
			continue
		if not by_mat.has(mi.material_override):
			by_mat[mi.material_override] = []
		by_mat[mi.material_override].append(ProcMesh.part(mi.mesh, t).merged({"keep_colors": true}))
	for m: Material in by_mat:
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ProcMesh.merged_arrays(by_mat[m]))
		out.append([mesh, m, []])
	return out


## Rough height in metres, 0 for a kind that is not here.
static func height(kind: String) -> float:
	return float(HEIGHTS.get(kind, 0.0))


# --- Edwin Marsh, Accounts -----------------------------------------------------------------------

## The stamp stands on a pile of forms beside its last print. The knob is worn pale where his palm went.
static func _approved_stamp(n: Node3D) -> void:
	var turns: Array[float] = [-7.0, 4.0, -2.0, 6.0]
	for k: int in 4:
		_add(n, KitMesh.bevel_box(Vector3(3.3, 0.05, 2.5), 0.012), _m(PAPER.darkened(0.05 * (3 - k)), 0.92), _x(Vector3(0.05 * (k % 2), 0.026 + k * 0.053, 0), Vector3(0, turns[k], 0)))
	var form := _group(n, _x(Vector3(0.05, 0.215, 0), Vector3(0, 6, 0)))
	var ink: Material = _m(INK.lightened(0.2), 0.9)
	for k: int in 7:  # the lines he never read
		_add(form, KitMesh.bevel_box(Vector3(1.25 - 0.3 * (k % 3), 0.006, 0.05), 0.001), ink, _x(Vector3(-0.8 - 0.15 * (k % 3), 0, -0.9 + k * 0.26)))
	var red: Material = _m(RED_INK, 0.85)
	var mark := _group(form, _x(Vector3(-0.72, 0.006, 0.35), Vector3(0, 12, 0)))
	_add(mark, KitMesh.bevel_box(Vector3(1.24, 0.006, 0.05), 0.001), red, _x(Vector3(0, 0, -0.36)))
	_add(mark, KitMesh.bevel_box(Vector3(1.24, 0.006, 0.05), 0.001), red, _x(Vector3(0, 0, 0.36)))
	for sx: float in [-0.62, 0.62]:
		_add(mark, KitMesh.bevel_box(Vector3(0.05, 0.006, 0.76), 0.001), red, _x(Vector3(sx, 0, 0)))
	_add(mark, _slab(_tick(0.5), 0.006, 0.001), red, _x(Vector3(0, 0, 0.02), Vector3(-90, 0, 0)))
	var b := _b("restored", 3)
	b.box("dark_steel", Vector3(1.5, 0.24, 0.9), _x(Vector3(0.75, 0.4, -0.25), Vector3(0, -14, 0)), 0.05, 2)
	b.box("paint:#57100d", Vector3(1.42, 0.09, 0.82), _x(Vector3(0.75, 0.262, -0.25), Vector3(0, -14, 0)), 0.02)
	_done(n, b)
	var w := Vector3(0.75, 0.5, -0.25)
	_add(n, KitMesh.lathe(_prof([[0.34, 0.0], [0.36, 0.06], [0.24, 0.16], [0.15, 0.36], [0.14, 0.62], [0.2, 0.8]]), 20), _m(Color(0.27, 0.14, 0.08), 0.42), _x(w))
	_add(n, KitMesh.lathe(_prof([[0.21, 0.78], [0.23, 0.82], [0.21, 0.87]]), 20), _m(TP.BRASS, 0.4, 0.7), _x(w))
	_add(n, KitMesh.lathe(_prof([[0.2, 0.86], [0.36, 0.97], [0.45, 1.14], [0.46, 1.27]]), 20), _m(Color(0.27, 0.14, 0.08), 0.42), _x(w))
	_add(n, KitMesh.lathe(_prof([[0.46, 1.27], [0.4, 1.47], [0.25, 1.6], [0.1, 1.65], [0.0, 1.655]]), 20), _m(Color(0.52, 0.34, 0.2), 0.3), _x(w))
	_add(n, KitMesh.bevel_box(Vector3(0.3, 0.012, 0.12), 0.003), _m(PAPER, 0.8), _x(w + Vector3(-0.12, -0.1, 0.47), Vector3(76, -14, 0)))


## A roll on its little stand, the paper run down over the front: four worlds and a line under them.
static func _adding_roll(n: Node3D) -> void:
	var b := _b("repaired", 5)
	b.box("paint:#3c4139", Vector3(1.7, 0.16, 1.7), _x(Vector3(0, 0.08, -0.6)), 0.05, 2)
	for sx: float in [-0.68, 0.68]:
		b.add("paint:#3c4139", _slab(PackedVector2Array([Vector2(-0.5, 0), Vector2(0.5, 0), Vector2(0.2, 1.05), Vector2(0.12, 1.4), Vector2(-0.12, 1.4), Vector2(-0.2, 1.05)]), 0.09, 0.025), _x(Vector3(sx, 0.14, -0.6), Vector3(0, 90, 0)))
		b.cyl("steel", 0.15, 0.08, _x(Vector3(sx + signf(sx) * 0.04, 1.3, -0.6), Vector3(0, 0, -90 * signf(sx))), 0.02, 14)
	b.rod("steel", Vector3(-0.7, 1.3, -0.6), Vector3(0.7, 1.3, -0.6), 0.07, 10)
	_done(n, b)
	var paper: Material = _m(PAPER, 0.92)
	var c := Vector3(0, 1.3, -0.6)
	_add(n, KitMesh.bevel_cylinder(0.86, 1.1, 0.02, 36), paper, _x(c + Vector3(-0.55, 0, 0), Vector3(0, 0, -90)))
	for k: int in 5:  # the edge of every turn
		_add(n, ProcMesh.torus(0.3 + k * 0.11, 0.312 + k * 0.11, 30, 4), _m(PAPER.darkened(0.28), 0.95), _x(c + Vector3(0.553, 0, 0), Vector3(0, 0, 90)))
	_add(n, KitMesh.bevel_cylinder(0.2, 1.12, 0.02, 18), _m(Color(0.36, 0.25, 0.17), 0.9), _x(c + Vector3(-0.56, 0, 0), Vector3(0, 0, -90)))
	var path := PackedVector3Array()
	for k: int in 7:
		var a: float = deg_to_rad(100.0 - k * 17.0)
		path.append(c + Vector3(0, sin(a), cos(a)) * 0.875)
	path.append_array([Vector3(0, 0.72, 0.34), Vector3(0, 0.3, 0.52), Vector3(0, 0.09, 0.78), Vector3(0, 0.03, 1.12), Vector3(0, 0.03, 1.7), Vector3(0, 0.03, 2.4), Vector3(0, 0.03, 3.5), Vector3(0, 0.07, 3.72), Vector3(0, 0.22, 3.86), Vector3(0, 0.4, 3.84), Vector3(0, 0.46, 3.7)])
	_add(n, _ribbon(_smooth(path), Vector3.RIGHT, 1.08, 0.014), paper)
	var ink: Material = _m(INK, 0.8)
	var rows: Array[String] = ["40 817", "36 204", "58 390", "71 566"]
	for k: int in 4:
		_figures(n, rows[k], 0.2, ink, _x(Vector3(0.42, 0.043, 1.4 + k * 0.27), Vector3(-90, 0, 0)))
	for z: float in [2.27, 2.31]:
		_add(n, KitMesh.bevel_box(Vector3(0.8, 0.008, 0.02), 0.001), ink, _x(Vector3(0, 0.041, z)))
	_figures(n, "206 977", 0.22, _m(RED_INK, 0.8), _x(Vector3(0.42, 0.043, 2.62), Vector3(-90, 0, 0)))
	_add(n, _slab(_tick(0.4), 0.008, 0.001), _m(Color(0.16, 0.24, 0.42), 0.8), _x(Vector3(0.2, 0.041, 3.0), Vector3(-90, 0, 0)))


## A walnut wedge with a brass plate, one screw not like the other, and a pencil used down to the end.
static func _name_plate(n: Node3D) -> void:
	var b := _b("restored", 8)
	b.add("wood:#5a3220", _slab(PackedVector2Array([Vector2(-0.62, 0), Vector2(0.62, 0), Vector2(0.62, 0.14), Vector2(0.02, 1.02), Vector2(-0.3, 1.02), Vector2(-0.62, 0.7)]), 3.9, 0.04), _x(Vector3.ZERO, Vector3(0, -90, 0)))
	_done(n, b)
	var lean: float = -34.3
	var plate := _group(n, _x(Vector3(0, 0.6, 0.355), Vector3(lean, 0, 0)))
	_add(plate, _slab(_round_rect(3.4, 0.74, 0.07), 0.05, 0.014), _m(Color(0.62, 0.47, 0.24), 0.36, 0.8))
	_add(plate, _slab(_round_rect(3.18, 0.54, 0.04), 0.052, 0.004), _m(Color(0.5, 0.37, 0.18), 0.5, 0.75))
	_figures(plate, "E. MARSH", 0.34, _m(INK, 0.6), _x(Vector3(0, -0.17, 0.028)), HORIZONTAL_ALIGNMENT_CENTER)
	for sx: float in [-1.52, 1.52]:
		var odd: bool = sx > 0.0
		_add(plate, KitMesh.bevel_cylinder(0.075, 0.04, 0.015, 12), _m(Color(0.5, 0.5, 0.5) if odd else TP.BRASS, 0.35, 0.8), _x(Vector3(sx, 0.0, 0.02), Vector3(90, 0, 0)))
		_add(plate, KitMesh.bevel_box(Vector3(0.12, 0.02, 0.012), 0.002), _m(INK, 0.8), _x(Vector3(sx, 0.0, 0.062), Vector3(0, 0, 35 if odd else -8)))
	# The pencil, on the desk in front of his name.
	var p := _group(n, _x(Vector3(-0.35, 0.105, 1.05), Vector3(0, 9, -90)))
	_add(p, KitMesh.lathe(_prof([[0.0, 0.0], [0.1, 0.0], [0.1, 1.05]]), 6), _m(Color(0.2, 0.33, 0.26), 0.45))
	_add(p, KitMesh.lathe(_prof([[0.1, 1.05], [0.035, 1.28]]), 6), _m(Color(0.72, 0.54, 0.35), 0.85))
	_add(p, KitMesh.lathe(_prof([[0.035, 1.28], [0.012, 1.36], [0.0, 1.36]]), 6), _m(INK, 0.5))
	_add(p, KitMesh.bevel_cylinder(0.108, 0.18, 0.012, 12), _m(TP.TIN, 0.4, 0.7), _x(Vector3(0, -0.12, 0)))
	_add(p, KitMesh.bevel_cylinder(0.095, 0.1, 0.04, 12), _m(Color(0.6, 0.33, 0.3), 0.95), _x(Vector3(0, -0.2, 0)))


# --- The relic -------------------------------------------------------------------------------------

## The foundry's last ingot: a plain steel ring on edge in a dark block, a seed stamped in its band.
static func _anvil_ingot(n: Node3D) -> void:
	var b := _b("restored", 11)
	b.box("wood:#3a241a", Vector3(3.0, 0.42, 1.7), _x(Vector3(0, 0.21, 0)), 0.07, 2)
	b.box("wood:#2f1d15", Vector3(2.5, 0.2, 1.3), _x(Vector3(0, 0.5, 0)), 0.05, 2)
	_done(n, b)
	var steel: Material = _m(Color(0.6, 0.61, 0.63), 0.4, 0.75)
	var ring := _group(n, _x(Vector3(0, 1.72, 0), Vector3(0, -9, 0)))
	var w: float = 0.42
	# The band lies in the ring's own xy plane turned on edge: its axis is x.
	_add(ring, KitMesh.lathe(_prof([[1.0, -w + 0.05], [1.05, -w], [1.2, -w], [1.27, -w + 0.07], [1.29, -0.2], [1.29, 0.2], [1.27, w - 0.07], [1.2, w], [1.05, w], [1.0, w - 0.05], [0.98, 0.0], [1.0, -w + 0.05]]), 56), steel, _x(Vector3.ZERO, Vector3(0, 0, 90)))
	var seed_at := _group(ring, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-16)), Vector3.ZERO))
	var outline := PackedVector2Array()
	for k: int in 20:
		var a: float = TAU * k / 20.0
		outline.append(Vector2(sin(a) * 0.17 * (1.0 - 0.5 * cos(a)), cos(a) * 0.3))
	_add(seed_at, _slab(outline, 0.05, 0.02, 1.28), _m(Color(0.4, 0.41, 0.43), 0.5, 0.7), _x(Vector3(0, 0, 1.275)))
	var inner := PackedVector2Array()
	for p: Vector2 in outline:
		inner.append(p * 0.76)
	_add(seed_at, _slab(inner, 0.06, 0.005), _m(Color(0.13, 0.13, 0.14), 0.7, 0.4), _x(Vector3(0, 0, 1.274)))
	_add(seed_at, KitMesh.bevel_box(Vector3(0.018, 0.34, 0.02), 0.004), _m(Color(0.42, 0.43, 0.45), 0.45, 0.7), _x(Vector3(0.01, -0.01, 1.3), Vector3(0, 0, 4)))
	# Two brass pins hold it, and the block keeps a little scale from the last pour.
	for sz: float in [-0.52, 0.52]:
		_add(n, KitMesh.bevel_cylinder(0.05, 0.12, 0.02, 10), _m(Color(0.34, 0.34, 0.35), 0.5, 0.7), _x(Vector3(sz * 1.9, 0.59, 0.42)))
	for k: int in 4:
		_add(n, KitMesh.pebble(k), _m(Color(0.12, 0.12, 0.13), 0.5, 0.4), Transform3D(Basis(Vector3.UP, k * 1.3).scaled(Vector3.ONE * (0.07 + 0.02 * (k % 2))), Vector3(-0.75 + k * 0.13, 0.62, 0.35 - 0.1 * (k % 2))))


# --- What people left at the later bases ----------------------------------------------------------

## A soup spoon the ore train ran over, leaning on a sawn piece of the rail it lay on.
static func _flat_spoon(n: Node3D) -> void:
	var rail := PackedVector2Array([Vector2(-0.72, 0), Vector2(0.72, 0), Vector2(0.72, 0.13), Vector2(0.2, 0.3), Vector2(0.12, 0.42), Vector2(0.12, 0.95), Vector2(0.34, 1.08), Vector2(0.36, 1.36), Vector2(0.28, 1.43), Vector2(-0.28, 1.43), Vector2(-0.36, 1.36), Vector2(-0.34, 1.08), Vector2(-0.12, 0.95), Vector2(-0.12, 0.42), Vector2(-0.2, 0.3), Vector2(-0.72, 0.13)])
	var b := _b("broken", 21)
	b.add(RUST, _slab(rail, 3.4, 0.03), _x(Vector3(0.1, 0, -0.75), Vector3(0, 90, 0)))
	_done(n, b)
	_add(n, KitMesh.bevel_box(Vector3(3.36, 0.03, 0.44), 0.01), _m(Color(0.56, 0.56, 0.57), 0.32, 0.75), _x(Vector3(0.1, 1.43, -0.75)))
	var spoon := PackedVector2Array()
	for k: int in 26:  # the bowl, squashed wide, its rim split twice
		var a: float = deg_to_rad(76.0 - k * 332.0 / 25.0)
		var r: float = 1.0 + 0.025 * sin(k * 1.3) - (0.17 if k == 7 or k == 18 else 0.0)
		spoon.append(Vector2(cos(a) * 0.72, sin(a) * 0.9) * r)
	spoon.append_array([Vector2(-0.13, 1.1), Vector2(-0.12, 1.9), Vector2(-0.2, 2.5), Vector2(-0.36, 2.95), Vector2(-0.3, 3.18), Vector2(-0.06, 3.1), Vector2(0.03, 3.24), Vector2(0.3, 3.16), Vector2(0.36, 2.9), Vector2(0.2, 2.45), Vector2(0.13, 1.9), Vector2(0.15, 1.1)])
	var s := _group(n, _x(Vector3(-0.75, 0.62, 0.36), Vector3(-26, 0, -48)))
	var tin: Material = _m(Color(0.7, 0.7, 0.68), 0.28, 0.75)
	_add(s, _slab(spoon, 0.045, 0.014), tin)
	_add(s, _slab(_oval(0.46, 0.6, 22), 0.05, 0.004), _m(Color(0.55, 0.55, 0.54), 0.42, 0.7))
	for k: int in 3:  # the wheel's edge went over it three times
		_add(s, KitMesh.bevel_box(Vector3(0.9 - k * 0.3, 0.025, 0.052), 0.004), _m(Color(0.36, 0.35, 0.34), 0.5, 0.6), _x(Vector3(0.02, 0.25 - k * 0.24, 0), Vector3(0, 0, 14)))
	_add(s, _slab(_oval(0.12, 0.22, 14), 0.056, 0.006), _m(Color(0.5, 0.5, 0.49), 0.45, 0.7), _x(Vector3(0.02, 2.75, 0)))
	_ground(n, s)


## The winchman's bell on a stub of post, one knot in its rope for each ring, the code scratched beside it.
static func _winch_bell(n: Node3D) -> void:
	var b := _b("repaired", 31)
	b.box("wood:#6f5138", Vector3(0.62, 3.6, 0.62), _x(Vector3(-0.85, 1.9, 0)), 0.05, 1)
	b.box("paint:#33302d", Vector3(1.9, 0.14, 1.5), _x(Vector3(-0.45, 0.07, 0)), 0.03)
	for c: Vector2 in [Vector2(-1.25, 0.6), Vector2(0.35, 0.6), Vector2(-1.25, -0.6), Vector2(0.35, -0.6)]:
		b.add("steel", KitMesh.bolt(0.1, 0.09), _x(Vector3(c.x, 0.14, c.y)))
	b.box("paint:#6e2e1b", Vector3(0.1, 1.2, 0.4), _x(Vector3(-0.5, 2.95, 0)), 0.02)
	b.box("paint:#6e2e1b", Vector3(1.7, 0.12, 0.36), _x(Vector3(0.3, 3.5, 0)), 0.03)
	b.add("paint:#6e2e1b", _slab(PackedVector2Array([Vector2(0, 0), Vector2(0.16, 0), Vector2(1.05, 0.95), Vector2(1.05, 1.08), Vector2(0.9, 1.08), Vector2(0, 0.14)]), 0.1, 0.02), _x(Vector3(-0.46, 2.4, 0)))
	for y: float in [2.55, 3.3]:
		b.add("steel", KitMesh.bolt(0.08, 0.07), _x(Vector3(-0.45, y, 0.1), Vector3(0, 0, -90)))
	b.box("paint:#aca490", Vector3(0.52, 1.5, 0.02), _x(Vector3(-0.85, 1.55, 0.315)), 0.005)
	_done(n, b)
	for row: int in 4:
		for k: int in row + 1:
			_add(n, KitMesh.bevel_box(Vector3(0.045, 0.2 + 0.02 * ((k + row) % 2), 0.015), 0.004), _m(RED_INK if row == 3 else INK, 0.9), _x(Vector3(-1.01 + k * 0.1, 2.08 - row * 0.34, 0.33), Vector3(0, 0, 5 - 4 * ((k + row) % 3))))
	var at := Vector3(0.7, 3.42, 0)
	var bell := _group(n, _x(at, Vector3(0, 0, 5)))
	var bronze: Material = _m(Color(0.47, 0.36, 0.2), 0.42, 0.7)
	_add(bell, ProcMesh.torus(0.07, 0.13, 14, 8), _m(TP.GRAPHITE, 0.5, 0.6), _x(Vector3(0, -0.06, 0), Vector3(90, 0, 0)))
	_add(bell, KitMesh.lathe(_prof([[0.9, -1.36], [0.92, -1.3], [0.82, -1.18], [0.66, -0.95], [0.57, -0.65], [0.53, -0.42], [0.42, -0.27], [0.2, -0.2], [0.13, -0.17], [0.0, -0.16]]), 28), bronze)
	_add(bell, KitMesh.lathe(_prof([[0.45, -0.4], [0.55, -0.9], [0.8, -1.28], [0.9, -1.36]]), 28), _m(Color(0.2, 0.15, 0.09), 0.8, 0.3))
	_add(bell, ProcMesh.torus(0.72, 0.79, 28, 6), _m(Color(0.36, 0.42, 0.33), 0.7, 0.4), _x(Vector3(0, -1.1, 0)))
	_add(bell, ProcMesh.torus(0.51, 0.57, 28, 6), bronze, _x(Vector3(0, -0.5, 0)))
	_add(bell, ProcMesh.sphere(0.17, 14, 8), _m(TP.GRAPHITE, 0.5, 0.6), _x(Vector3(-0.1, -1.36, 0)))
	var rope: Material = _m(TWINE, 0.97)
	var path := PackedVector3Array([Vector3(0.6, 2.0, 0), Vector3(0.62, 1.4, 0.02), Vector3(0.6, 0.6, 0.05), Vector3(0.66, 0.22, 0.15), Vector3(0.95, 0.07, 0.4)])
	for k: int in 12:
		var a: float = -0.6 + k * 0.62
		path.append(Vector3(0.95 + sin(a) * (0.42 - k * 0.012) - 0.1, 0.07 + 0.012 * k, 0.75 - cos(a) * 0.36))
	_add(n, KitMesh.sweep(_smooth(path), 0.055, 6), rope)
	for k: int in 4:
		_add(n, ProcMesh.sphere(0.12, 10, 6), _m(RED_INK.lightened(0.1), 0.95) if k == 3 else rope, _x(Vector3(0.62, 1.72 - k * 0.32, 0.02 + 0.007 * k), Vector3(20 * k, 0, 30)))


## A hand line on a wooden winder, a float gone pale on one side and an iron nut for a sinker.
static func _basin_line(n: Node3D) -> void:
	var b := _b("repaired", 41)
	var w := _x(Vector3(0, 0, -0.35), Vector3(-9, 0, 0))
	for sx: float in [-0.8, 0.8]:
		b.add("wood:#8b6a48", _slab(PackedVector2Array([Vector2(-0.17, 0), Vector2(0.17, 0), Vector2(0.2, 0.7), Vector2(0.12, 1.0), Vector2(0.12, 1.9), Vector2(0.2, 2.2), Vector2(0.16, 2.95), Vector2(-0.16, 2.95), Vector2(-0.2, 2.2), Vector2(-0.12, 1.9), Vector2(-0.12, 1.0), Vector2(-0.2, 0.7)]), 0.26, 0.04), w * _x(Vector3(sx, 0, 0)))
	for y: float in [0.82, 2.08]:
		b.rod("wood:#77583a", w * Vector3(-0.8, y, 0), w * Vector3(0.8, y, 0), 0.1, 10)
	_done(n, b)
	for k: int in 12:  # the line, wound the long way over both bars
		var x: float = -0.5 + k * 0.09
		var loop := PackedVector3Array()
		for j: int in 13:
			var a: float = TAU * j / 12.0
			loop.append(Vector3(x + 0.05 * sin(a), 1.45 + cos(a) * 0.72, sin(a) * (0.15 + 0.015 * (k % 3))))
		_add(n, KitMesh.sweep(loop, 0.034, 5), _m(Color(0.36, 0.42, 0.36).darkened(0.12 * (k % 3)), 0.8), w)
	for k: int in 9:  # nine years, one notch for each
		_add(n, KitMesh.bevel_box(Vector3(0.2 if k < 8 else 0.13, 0.03, 0.02), 0.005), _m(Color(0.17, 0.11, 0.07), 0.9), w * _x(Vector3(0.8, 2.8 - k * 0.075 - (0.0 if k < 5 else 0.05), 0.13)))
	var line: Material = _m(Color(0.36, 0.42, 0.36), 0.8)
	_add(n, KitMesh.sweep(PackedVector3Array([Vector3(0.42, 0.9, -0.36), Vector3(0.5, 0.4, -0.12), Vector3(0.7, 0.06, 0.45), Vector3(0.85, 0.04, 0.85), Vector3(0.5, 0.04, 1.2), Vector3(0.1, 0.05, 1.15), Vector3(-0.1, 0.2, 1.0), Vector3(-0.22, 0.32, 0.9)]), 0.028, 5, 0.1), line)
	var f := _group(n, _x(Vector3(-0.62, 0.36, 0.75), Vector3(0, 28, 68)))
	_add(f, KitMesh.lathe(_prof([[0.0, -0.62], [0.05, -0.6], [0.06, -0.4], [0.24, -0.28], [0.35, -0.02]]), 20), _m(Color(0.82, 0.79, 0.7), 0.45))
	_add(f, KitMesh.lathe(_prof([[0.352, -0.03], [0.357, 0.0], [0.352, 0.04]]), 20), _m(INK, 0.5))
	_add(f, KitMesh.lathe(_prof([[0.35, 0.03], [0.3, 0.2], [0.12, 0.38], [0.06, 0.42], [0.05, 0.85], [0.0, 0.87]]), 20), _m(Color(0.66, 0.17, 0.1), 0.42))
	var hex := PackedVector2Array()
	for k: int in 6:
		hex.append(Vector2(cos(TAU * k / 6.0), sin(TAU * k / 6.0)) * 0.36)
	var nut := _b("broken", 43)
	nut.add(RUST, _slab(hex, 0.3, 0.05), _x(Vector3(0.95, 0.155, 1.15), Vector3(90, 15, 0)))
	_done(n, nut)
	_add(n, KitMesh.bevel_cylinder(0.19, 0.02, 0.004, 18), _m(INK, 0.9), _x(Vector3(0.95, 0.3, 1.15)))
	_add(n, KitMesh.sweep(PackedVector3Array([Vector3(0.85, 0.05, 0.8), Vector3(0.95, 0.34, 0.76), Vector3(0.95, 0.36, 1.1), Vector3(0.95, 0.2, 1.16)]), 0.028, 5, 0.1), line)


## A painted depth stick still standing in the mud it was last pushed into, now dry and cracked.
static func _depth_stick(n: Node3D) -> void:
	var mud: Material = _m(Color(0.36, 0.27, 0.2), 0.97)
	_add(n, _lump(Vector3(1.55, 0.3, 1.2), 4), _m(Color(0.2, 0.145, 0.11), 1.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var at: Array[Vector2] = [Vector2(-0.95, 0.35), Vector2(-0.35, 0.72), Vector2(0.4, 0.68), Vector2(1.0, 0.25), Vector2(0.85, -0.45), Vector2(0.1, -0.72), Vector2(-0.7, -0.45), Vector2(-0.3, 0.05), Vector2(0.38, 0.0)]
	for p: Vector2 in at:
		var poly := PackedVector2Array()
		for k: int in 7:
			var a: float = TAU * k / 7.0
			poly.append(Vector2(cos(a), sin(a)) * rng.randf_range(0.29, 0.42))
		var up: float = 0.27 - 0.14 * p.length_squared() * 0.7
		_add(n, _slab(poly, 0.12, 0.03), mud, _x(Vector3(p.x, up, p.y), Vector3(-90 + p.y * 16.0, 0, 0)) * _x(Vector3.ZERO, Vector3(0, p.x * -9.0, rng.randf() * 60.0)))
	var s := _x(Vector3(0.05, 0.1, 0), Vector3(0, 0, -5))
	var b := _b("repaired", 51)
	for k: int in 8:
		b.cyl("paint:#b6b09e" if k % 2 == 0 else "paint:#3b3f41", 0.19, 0.52, s * _x(Vector3(0, 0.1 + k * 0.52, 0)), 0.012, 14)
	b.cyl("paint:#5a5a57", 0.21, 0.22, s * _x(Vector3(0, 4.2, 0)), 0.05, 14)
	b.cyl("paint:#842618", 0.197, 0.3, s * _x(Vector3(0, 3.32, 0)), 0.01, 14)
	_done(n, b)
	for k: int in 3:  # string for Tuesday
		_add(n, ProcMesh.torus(0.17, 0.245, 16, 6), _m(TWINE, 0.97), s * _x(Vector3(0, 2.02 + k * 0.06, 0), Vector3(3 - 3 * k, 0, 2)))
	_add(n, KitMesh.sweep(PackedVector3Array([Vector3(0.18, 2.05, 0.1), Vector3(0.34, 1.95, 0.16), Vector3(0.38, 1.6, 0.2)]), 0.03, 5, 0.1), _m(TWINE, 0.97), s)
	_add(n, KitMesh.bevel_cylinder(0.194, 0.42, 0.01, 14), _m(Color(0.33, 0.25, 0.18), 0.97), s * _x(Vector3(0, 0.14, 0)))  # where he got it wet himself
	for k: int in 5:  # the marks between
		_add(n, KitMesh.bevel_box(Vector3(0.12, 0.03, 0.012), 0.003), _m(RED_INK, 0.8), s * _x(Vector3(0, 0.88 + k * 0.52, 0.19)))


## A steel tooth off the bucket wheel, lying in state on a striped pillow.
static func _wheel_tooth(n: Node3D) -> void:
	var rows: Array = []
	var cols: int = 24
	for i: int in 17:
		var v: float = i / 16.0 * 2.0 - 1.0
		var top := PackedVector3Array()
		for j: int in cols + 1:
			var u: float = j / float(cols) * 2.0 - 1.0
			top.append(_pillow(u, v, 1.0))
		rows.append(top)
	var tick := func(_i: int, j: int) -> Color:
		return [Color(0.76, 0.71, 0.6), Color(0.76, 0.71, 0.6), Color(0.23, 0.3, 0.41)][j % 3]
	_add(n, _grid(rows, false, Vector3.UP, tick), EggProps.vc(0.95))
	var low: Array = []
	for i: int in 9:
		var bot := PackedVector3Array()
		for j: int in 13:
			bot.append(_pillow(j / 6.0 - 1.0, i / 4.0 - 1.0, -1.0))
		low.append(bot)
	_add(n, _grid(low, false, Vector3.DOWN), _m(Color(0.6, 0.55, 0.46), 0.95))
	var seam := PackedVector3Array()
	for k: int in 49:
		var a: float = k * 4.0 / 48.0
		var side: int = int(a) % 4
		var t: float = fmod(a, 1.0) * 2.0 - 1.0
		seam.append(_pillow_edge(side, t))
	_add(n, KitMesh.sweep(seam, 0.045, 6), _m(Color(0.23, 0.3, 0.41), 0.95))
	var tooth := _group(n, _x(Vector3(0.05, 1.42, 0.05), Vector3(-24, 10, 13)))
	var b := _b("broken", 61)
	b.add(RUST, _slab(PackedVector2Array([Vector2(-0.62, -0.95), Vector2(-0.24, -1.0), Vector2(-0.2, -0.42), Vector2(0.2, -0.42), Vector2(0.24, -1.0), Vector2(0.62, -0.95), Vector2(0.68, -0.1), Vector2(0.6, 0.35), Vector2(-0.6, 0.35), Vector2(-0.68, -0.1)]), 0.72, 0.1), Transform3D.IDENTITY)
	_done(tooth, b)
	# The working end is worn bright and has a piece out of it.
	var tip: Array = []
	for q: Array in [[0.33, 0.6, 0.35], [0.6, 0.57, 0.31], [0.95, 0.5, 0.2], [1.22, 0.43, 0.1], [1.3, 0.38, 0.05]]:
		var r := PackedVector3Array()
		var e := Vector2(q[1], q[2])
		for c: Vector2 in [Vector2(-1, -0.8), Vector2(-0.88, -1), Vector2(0.88, -1), Vector2(1, -0.8), Vector2(1, 0.8), Vector2(0.88, 1), Vector2(-0.88, 1), Vector2(-1, 0.8)]:
			r.append(Vector3(c.x * e.x, float(q[0]) - (0.17 if c.x > 0.5 and float(q[0]) > 1.1 else 0.0), c.y * e.y))
		tip.append(r)
	var cap := PackedVector3Array()
	for c: Vector3 in tip[-1]:
		cap.append(Vector3(c.x * 0.3, c.y + 0.01, 0))
	tip.append(cap)
	_add(tooth, _grid(tip, true), _m(Color(0.52, 0.52, 0.52), 0.34, 0.75))
	_add(tooth, KitMesh.bevel_cylinder(0.17, 0.75, 0.03, 16), _m(Color(0.09, 0.08, 0.08), 0.9), _x(Vector3(0, -0.12, -0.375), Vector3(90, 0, 0)))
	_add(tooth, ProcMesh.torus(0.16, 0.23, 18, 6), _m(Color(0.33, 0.26, 0.2), 0.7, 0.5), _x(Vector3(0, -0.12, 0.365), Vector3(90, 0, 0)))


static func _pillow(u: float, v: float, side: float) -> Vector3:
	var puff: float = pow(maxf(0.0, (1.0 - pow(absf(u), 3.0)) * (1.0 - pow(absf(v), 3.0))), 0.55)
	var dip: float = 0.3 * exp(-((u - 0.02) * (u - 0.02) * 4.0 + v * v * 4.0)) if side > 0.0 else 0.0
	var pinch: float = 1.0 - 0.09 * (1.0 - u * u) * v * v
	var pinch2: float = 1.0 - 0.09 * (1.0 - v * v) * u * u
	var fold: float = 0.035 * sin(u * 9.0 + v * 4.0) * puff
	return Vector3(u * 1.75 * pinch2, 0.5 + side * (puff * 0.5 - (dip + fold if side > 0.0 else 0.0)), v * 1.25 * pinch)


static func _pillow_edge(side: int, t: float) -> Vector3:
	match side:
		0: return _pillow(t, -1.0, 1.0)
		1: return _pillow(1.0, t, 1.0)
		2: return _pillow(-t, 1.0, 1.0)
	return _pillow(-1.0, -t, 1.0)


## An umbrella opened the wrong way up in an old paint tin, with the rain still in it.
static func _rain_umbrella(n: Node3D) -> void:
	var b := _b("repaired", 71)
	b.add("paint:#636e6b", KitMesh.lathe(_prof([[0.0, 0.0], [0.62, 0.0], [0.65, 0.05], [0.63, 0.1], [0.63, 0.86], [0.67, 0.9], [0.67, 0.96], [0.58, 0.96], [0.56, 0.5], [0.0, 0.5]]), 24))
	b.add("steel", KitMesh.sweep(PackedVector3Array([Vector3(-0.66, 0.78, 0.05), Vector3(-0.6, 0.4, 0.5), Vector3(0, 0.22, 0.74), Vector3(0.6, 0.4, 0.5), Vector3(0.66, 0.78, 0.05)]), 0.03, 6, 0.2))
	_done(n, b)
	_add(n, _slab(PackedVector2Array([Vector2(-0.3, 0.28), Vector2(-0.12, 0.33), Vector2(0.2, 0.3), Vector2(0.3, 0.18), Vector2(0.26, -0.1), Vector2(0.1, -0.2), Vector2(0.06, -0.42), Vector2(-0.02, -0.18), Vector2(-0.25, -0.12)]), 0.02, 0.004), _m(Color(0.52, 0.24, 0.14), 0.6), _x(Vector3(0.22, 0.75, 0.6), Vector3(0, 20, 0)))
	var c := _group(n, _x(Vector3(0, 0.88, 0), Vector3(3, 0, -4)))
	var gores: int = 8
	var per: int = 4
	var rows: Array = []
	for i: int in 9:
		var t: float = i / 8.0
		var ring := PackedVector3Array()
		for j: int in gores * per + 1:
			var g: float = fmod(j / float(per), 1.0)
			var a: float = TAU * j / float(gores * per)
			var slack: float = sin(g * PI)
			var r: float = 0.04 + 2.1 * sin(t * 1.35) / sin(1.35) * (1.0 - 0.13 * slack * t * t)
			ring.append(Vector3(cos(a) * r, 0.02 + 1.12 * (1.0 - cos(t * 1.35)) / (1.0 - cos(1.35)) + 0.06 * slack * t, sin(a) * r))
		rows.append(ring)
	var cloth := func(_i: int, j: int) -> Color:
		return Color(0.33, 0.45, 0.5) if (j / per) % 2 == 0 else Color(0.38, 0.5, 0.54)
	var fabric := EggProps.vc(0.9).duplicate() as StandardMaterial3D
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(c, _grid(rows, false, Vector3.UP, cloth), fabric)
	# One gore was mended with somebody's shirt.
	var patch: Array = []
	for i: int in 4:
		var line := PackedVector3Array()
		for j: int in 3:
			line.append((rows[5 + i] as PackedVector3Array)[9 + j] + Vector3(-0.02, -0.035, -0.02))
		patch.append(line)
	var shirt := _m(Color(0.66, 0.3, 0.2), 0.95).duplicate() as StandardMaterial3D
	shirt.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(c, _grid(patch, false, Vector3.DOWN), shirt)
	var steel: Material = _m(Color(0.5, 0.5, 0.5), 0.4, 0.75)
	for k: int in gores:
		var rib := PackedVector3Array()
		for i: int in 9:
			rib.append((rows[i] as PackedVector3Array)[k * per] + Vector3(0, 0.03, 0))
		_add(c, KitMesh.sweep(rib, 0.024, 5), steel)
		_add(c, ProcMesh.sphere(0.055, 8, 5), steel, _x(rib[8]))
		_add(c, KitMesh.sweep(PackedVector3Array([Vector3(0, 1.1, 0), rib[4]]), 0.018, 4), steel)
	_add(c, KitMesh.bevel_cylinder(0.09, 0.22, 0.02, 12), steel, _x(Vector3(0, 1.0, 0)))
	_add(c, KitMesh.bevel_cylinder(0.05, 0.5, 0.01, 10), steel, _x(Vector3(0, -0.42, 0)))
	_add(c, KitMesh.bevel_cylinder(0.05, 2.2, 0.01, 10), _m(Color(0.33, 0.21, 0.13), 0.6), _x(Vector3(0, 0.05, 0)))
	var hook := PackedVector3Array([Vector3(0, 2.1, 0), Vector3(0, 2.6, 0)])
	for k: int in 9:
		var a: float = PI - k * PI / 8.0
		hook.append(Vector3(0.26 + cos(a) * 0.26, 2.68 + sin(a) * 0.26, 0))
	hook.append(Vector3(0.52, 2.52, 0))
	_add(c, KitMesh.sweep(hook, 0.085, 10), _m(Color(0.42, 0.22, 0.11), 0.35))
	_add(c, KitMesh.bevel_cylinder(0.095, 0.1, 0.02, 12), _m(TP.BRASS, 0.4, 0.7), _x(Vector3(0, 2.1, 0)))
	_add(n, KitMesh.lathe(_prof([[1.2, 0.0], [0.0, 0.004]]), 28), Mats.glass(Color(0.3, 0.42, 0.46, 0.62), 0.04), _x(Vector3(0.03, 1.23, 0)))
	for q: Vector3 in [Vector3(0.6, 1.24, 0.45), Vector3(-0.55, 1.24, 0.35)]:  # the last drops
		_add(n, ProcMesh.torus(0.1, 0.115, 18, 4), Mats.glass(Color(0.75, 0.85, 0.9, 0.6), 0.05), _x(q))


## A round first teapot: thumb marks, glaze run too far, and the spout under the handle.
static func _wrong_teapot(n: Node3D) -> void:
	var clay: Material = _m(Color(0.56, 0.31, 0.2), 0.85)
	var glaze: Material = _m(Color(0.76, 0.72, 0.6), 0.16)
	var blue: Material = _m(Color(0.16, 0.26, 0.36), 0.14)
	var p := _group(n, _x(Vector3(-0.3, 0, 0), Vector3(0, -8, 0)))
	var wob: Array = []
	var prof: Array = [[0.0, 0.0], [0.6, 0.0], [0.66, 0.05], [0.62, 0.12], [0.86, 0.3], [1.04, 0.62], [1.08, 0.92], [1.0, 1.24], [0.78, 1.5], [0.6, 1.58], [0.56, 1.64], [0.5, 1.64], [0.48, 1.5]]
	for q: Array in prof:
		wob.append(_ring(float(q[0]), float(q[1]), 32, 0.02 if float(q[0]) > 0.7 else 0.0))
	_add(p, _grid(wob, true), clay)
	var coat: Array = []
	for i: int in 17:
		var r := PackedVector3Array()
		for j: int in 48:
			var a: float = TAU * j / 48.0
			var drip: float = 0.62 + 0.1 * sin(a * 3.0 + 1.0) + 0.07 * sin(a * 7.0) - 0.3 * pow(maxf(0.0, sin(a * 4.0 + 0.5)), 8.0) - 0.22 * pow(maxf(0.0, sin(a * 5.0 + 2.0)), 10.0)
			var y: float = lerpf(drip, 1.585, i / 16.0)
			var rr: float = _along(prof, y) + (0.035 if i > 0 else 0.003)
			rr *= 1.0 + 0.02 * sin(a * 2.0 + y * 3.0)
			r.append(Vector3(cos(a) * rr, y, sin(a) * rr))
		coat.append(r)
	_add(p, _grid(coat, true), glaze)
	_add(p, KitMesh.lathe(_prof([[0.6, 1.6], [0.66, 1.63], [0.62, 1.7], [0.4, 1.83], [0.16, 1.9], [0.12, 1.96]]), 26), blue, _x(Vector3(0.02, 0, 0), Vector3(0, 0, -1.5)))
	_add(p, ProcMesh.sphere(0.19, 14, 9), blue, _x(Vector3(-0.03, 2.08, 0), Vector3(0, 0, 12), Vector3(1.1, 0.85, 1)))
	# Both on the same side.
	var spout: Array = []
	for q: Array in [[0.8, 0.42, 0.33, 10.0], [1.1, 0.5, 0.27, 25.0], [1.4, 0.68, 0.21, 45.0], [1.62, 0.95, 0.165, 58.0], [1.78, 1.24, 0.14, 55.0], [1.9, 1.4, 0.15, 48.0], [1.89, 1.385, 0.1, 48.0], [1.76, 1.2, 0.09, 55.0]]:
		var dir := Vector3(cos(deg_to_rad(q[3])), sin(deg_to_rad(q[3])), 0)
		var up := Vector3(-dir.y, dir.x, 0)
		var r := PackedVector3Array()
		for j: int in 14:
			var a: float = TAU * j / 14.0
			r.append(Vector3(q[0], q[1], 0) + (up * cos(a) + Vector3.BACK * sin(a)) * float(q[2]))
		spout.append(r)
	_add(p, _grid(spout, true), glaze)
	var handle := PackedVector3Array()
	for k: int in 13:
		var a: float = deg_to_rad(150.0 - k * 19.0)
		handle.append(Vector3(1.0 + cos(a) * 0.5, 1.52 + sin(a) * 0.42, 0))
	_add(p, KitMesh.sweep(handle, 0.12, 10), blue)
	for q: Vector3 in [Vector3(0.62, 1.62, 0), Vector3(0.96, 1.16, 0)]:
		_add(p, ProcMesh.sphere(0.19, 10, 7), blue, _x(q, Vector3.ZERO, Vector3(1, 0.8, 1)))
	for k: int in 3:  # the thumb that pressed them on
		_add(p, ProcMesh.sphere(0.1, 10, 6), _m(Color(0.4, 0.21, 0.13), 0.9), _x(Vector3(sin(0.1 + k * 0.3) * 0.9, 0.36 + 0.02 * k, cos(0.1 + k * 0.3) * 0.9), Vector3(30, rad_to_deg(0.1 + k * 0.3), 0), Vector3(1, 1.3, 0.25)))


## A brakeman's chock: a hollow worn by one wheel, an iron shoe, a rope and a red rag.
static func _wheel_chock(n: Node3D) -> void:
	var side := PackedVector2Array([Vector2(-1.55, 0), Vector2(1.45, 0), Vector2(1.45, 1.42), Vector2(0.95, 1.42)])
	for k: int in 9:  # cut to the wheel
		var t: float = k / 8.0
		side.append(Vector2(lerpf(0.86, -1.55, t), 0.16 + 1.2 * pow(1.0 - t, 1.9)))
	var b := _b("broken", 91)
	b.add("wood:#7a5a3c", _slab(side, 1.3, 0.05), _x(Vector3.ZERO))
	b.box(RUST, Vector3(0.36, 0.07, 1.36), _x(Vector3(-1.3, 0.21, 0), Vector3(0, 0, 7)), 0.02)
	b.box(RUST, Vector3(0.09, 1.0, 1.36), _x(Vector3(1.46, 0.62, 0)), 0.02)
	for z: float in [-0.68, 0.68]:
		b.box(RUST, Vector3(1.2, 0.26, 0.06), _x(Vector3(0.9, 0.42, z)), 0.015)
		for px: float in [0.5, 1.1]:
			b.add("steel", KitMesh.bolt(0.1, 0.09), _x(Vector3(px, 0.42, z + 0.03 * signf(z)), Vector3(90 * signf(z), 0, 0)))
	_done(n, b)
	var white: Material = _m(Color(0.8, 0.77, 0.68), 0.9)
	for a: float in [42.0, -42.0]:  # leave it alone
		_add(n, KitMesh.bevel_box(Vector3(0.56, 0.11, 0.014), 0.004), white, _x(Vector3(0.78, 0.86, 0.652), Vector3(0, 0, a)))
	for k: int in 3:  # the flange's bites
		_add(n, KitMesh.bevel_box(Vector3(0.34 - 0.06 * k, 0.03, 0.12), 0.012), _m(Color(0.16, 0.11, 0.08), 0.8), _x(Vector3(-0.1 - k * 0.42, 0.72 - 0.2 * k + 0.02 * k * k, 0.18 - 0.03 * k), Vector3(0, 6, 40 - 9 * k)))
	var rope := PackedVector3Array()
	for k: int in 15:
		var a: float = PI * k / 14.0
		rope.append(Vector3(1.2 + 0.1 * sin(a) + 0.55 * pow(sin(a), 3.0), 1.38 + 0.62 * sin(a) - 0.25 * pow(sin(a), 6.0), cos(a) * 0.36))
	_add(n, KitMesh.sweep(rope, 0.075, 8), _m(TWINE, 0.97))
	for z: float in [-0.36, 0.36]:
		_add(n, KitMesh.bevel_cylinder(0.13, 0.04, 0.012, 14), _m(INK, 0.8, 0.3), _x(Vector3(1.2, 1.4, z)))
	var rag := _m(Color(0.6, 0.14, 0.09), 0.95).duplicate() as StandardMaterial3D
	rag.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(n, ProcMesh.sphere(0.14, 10, 7), rag, _x(Vector3(1.5, 1.86, 0.2), Vector3(20, 0, 30), Vector3(1.1, 0.8, 1)))
	for s: Array in [[Vector3(1.5, 1.86, 0.24), Vector3(1.38, 1.62, 0.55), Vector3(1.42, 1.25, 0.78), Vector3(1.32, 0.86, 0.83)], [Vector3(1.52, 1.86, 0.24), Vector3(1.66, 1.68, 0.5), Vector3(1.72, 1.4, 0.68), Vector3(1.86, 1.12, 0.7)]]:
		var tail: Array = []
		for i: int in 4:
			var c: Vector3 = s[i]
			var w: float = 0.07 + 0.075 * i
			tail.append(PackedVector3Array([c + Vector3(-w, 0.03, 0), c + Vector3(-w * 0.3, 0, 0.06), c + Vector3(w * 0.4, 0.02, -0.03), c + Vector3(w, -0.06 * (i % 2), 0.05)]))
		_add(n, _grid(tail, false, Vector3.BACK), rag)


## A stoker's shovel, its blade burnt black round two eggs, a fork wired to the shaft.
static func _egg_shovel(n: Node3D) -> void:
	var s := _group(n, _x(Vector3(-0.2, 0.0, 0.35), Vector3(9, 62, 0)))
	var top: Array = []
	var under: Array = []
	for i: int in 9:
		var t: float = i / 8.0  # from the lip to the back
		var a := PackedVector3Array()
		var u := PackedVector3Array()
		for j: int in 13:
			var x: float = j / 12.0 * 2.0 - 1.0
			var y: float = 0.03 + 0.38 * pow(absf(x), 7.0) * smoothstep(0.0, 0.5, t) + 0.5 * pow(t, 7.0) + 0.02 * sin(j * 1.7 + i)
			var p := Vector3(x * (0.98 - 0.1 * t) * (1.0 if i > 0 else 0.93), y, 1.1 - 2.2 * t)
			a.append(p + Vector3(0, 0.05, 0))
			u.append(p)
		top.append(a)
		under.append(u)
	var black: Material = _m(Color(0.105, 0.1, 0.1), 0.55, 0.4)
	_add(s, _grid(top, false, Vector3.UP), black)
	_add(s, _grid(under, false, Vector3.DOWN), _m(Color(0.22, 0.17, 0.14), 0.8, 0.4))
	var rim := PackedVector3Array()
	for i: int in range(8, -1, -1):
		rim.append((top[i] as PackedVector3Array)[0] - Vector3(0, 0.025, 0))
	rim.append_array(top[0])
	for i: int in 9:
		rim.append((top[i] as PackedVector3Array)[12] - Vector3(0, 0.025, 0))
	_add(s, KitMesh.sweep(rim, 0.035, 6), _m(Color(0.42, 0.41, 0.4), 0.4, 0.7))
	for k: int in 2:  # breakfast, a long time ago
		var c := Vector3(-0.42 + k * 0.82, 0.1, 0.32 - k * 0.52)
		var white := PackedVector2Array()
		var edge := PackedVector2Array()
		for j: int in 26:
			var a: float = TAU * j / 26.0
			var r: float = 0.36 + 0.045 * sin(a * 3.0 + k * 2.0) + 0.025 * sin(a * 5.0 + k)
			white.append(Vector2(cos(a), sin(a)) * r)
			edge.append(Vector2(cos(a), sin(a)) * (r + 0.04))
		_add(s, _slab(edge, 0.03, 0.006), _m(Color(0.27, 0.17, 0.1), 0.8), _x(c, Vector3(-90, 0, 0)))
		_add(s, _slab(white, 0.036, 0.006), _m(Color(0.47, 0.43, 0.36), 0.85), _x(c + Vector3(0, 0.004, 0), Vector3(-90, 0, 0)))
		_add(s, KitMesh.bevel_cylinder(0.17, 0.008, 0.003, 20), _m(Color(0.46, 0.29, 0.12), 0.8), _x(c + Vector3(0.04, 0.02, 0.03)))
	var b := _b("repaired", 101)
	b.rod("paint:#45443f", Vector3(0, 0.26, -0.85), Vector3(0, 0.42, -1.7), 0.16, 12)
	b.rod("wood:#83603f", Vector3(0, 0.4, -1.6), Vector3(0, 0.62, -3.4), 0.12, 12)
	b.rod("wood:#83603f", Vector3(-0.42, 0.66, -3.72), Vector3(0.42, 0.66, -3.72), 0.11, 12)
	for sx: float in [-1.0, 1.0]:
		b.rod("steel", Vector3(sx * 0.06, 0.6, -3.25), Vector3(sx * 0.4, 0.66, -3.74), 0.06, 8)
	for z: float in [-1.15, -1.45]:
		b.add("steel", KitMesh.bolt(0.06, 0.06), _x(Vector3(0, 0.45 - (z + 1.45) * 0.18, z)))
	_done(s, b)
	var tin: Material = _m(Color(0.66, 0.66, 0.64), 0.32, 0.7)
	var f := _group(s, _x(Vector3(0.0, 0.62, -2.75), Vector3(-7, 0, 0)))
	_add(f, KitMesh.bevel_box(Vector3(0.13, 0.04, 0.95), 0.012), tin, _x(Vector3(0, 0, -0.05)))
	_add(f, KitMesh.bevel_box(Vector3(0.3, 0.04, 0.24), 0.012), tin, _x(Vector3(0, 0, 0.5)))
	for k: int in 4:
		_add(f, KitMesh.bevel_box(Vector3(0.036, 0.034, 0.44), 0.01), tin, _x(Vector3(-0.129 + k * 0.086, 0.02, 0.78), Vector3(-6 if k != 3 else -16, 0, 0)))
	for z: float in [-0.38, 0.12]:
		for k: int in 3:
			_add(s, ProcMesh.torus(0.145, 0.175, 14, 5), _m(Color(0.5, 0.33, 0.2), 0.45, 0.6), _x(Vector3(0, 0.56 - 0.12 * (z + 0.38) + 0.01, -2.75 + z + k * 0.045), Vector3(83, 0, 0), Vector3(1, 1, 1.12)))
	for k: int in 5:  # coal it lies on
		_add(n, KitMesh.pebble(k), _m(Color(0.06, 0.06, 0.065), 0.35, 0.2), Transform3D(Basis(Vector3.UP, k * 1.1).scaled(Vector3(0.3, 0.26, 0.28) * (1.0 - 0.1 * k)), Vector3(-2.55 + 0.34 * k, 0.16, -1.25 + 0.42 * sin(k * 2.0))))
	_ground(n, s)


## A piece of black slag glass, polished on one face only, set in a bent strap with a bound handle.
static func _slag_mirror(n: Node3D) -> void:
	var m := _group(n, _x(Vector3(0, 0.12, 0.25), Vector3(-17, 0, 6)))
	var out := PackedVector2Array()
	for k: int in 36:
		var a: float = TAU * k / 36.0
		out.append(Vector2(cos(a) * 0.95, sin(a) * 1.12) * (1.0 + 0.03 * sin(a * 3.0 + 0.6) + 0.02 * sin(a * 7.0)))
	var glass: Material = _m(Color(0.035, 0.045, 0.05), 0.07, 0.35)
	var c := Vector3(0, 2.0, 0)
	_add(m, _slab(out, 0.2, 0.1), glass, _x(c))
	var face: Array = []
	for i: int in 9:
		var r := PackedVector3Array()
		for p: Vector2 in out:
			r.append(Vector3(p.x, p.y, 0) * (0.86 * i / 8.0) + c + Vector3(0, 0, 0.102))
		face.append(r)
	var plate: Array = _grid(face, true)
	var cols: PackedColorArray = plate[2]
	for i: int in cols.size():  # a dark room, and the light from its door
		var q: Vector3 = plate[0][i] - c
		cols[i] = Color(0.004, 0.007, 0.009).lerp(Color(0.2, 0.26, 0.28), smoothstep(0.5, 0.0, absf(q.x * 0.8 - q.y * 0.6 + 0.12)) * smoothstep(-1.2, 1.1, q.y))
	plate[2] = cols
	var polish := EggProps.vc(0.08).duplicate() as StandardMaterial3D
	polish.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(m, plate, polish)
	# The back is as it broke.
	for k: int in 6:
		_add(m, KitMesh.pebble(k % 4), _m(Color(0.05, 0.06, 0.065), 0.2, 0.3), Transform3D(Basis(Vector3.FORWARD, k * 1.1).scaled(Vector3(0.55, 0.5, 0.2)), c + Vector3(cos(k * 1.05) * 0.5, sin(k * 1.05) * 0.6, -0.12)))
	# Pale bands of slag caught in the glass, and one bubble.
	for k: int in 3:
		var band := PackedVector3Array()
		for j: int in 9:
			var t: float = j / 8.0 * 2.0 - 1.0
			band.append(c + Vector3(t * (0.62 - 0.1 * k), -0.35 + k * 0.14 + t * 0.34 + 0.07 * sin(t * 3.0 + k), 0.104))
		_add(m, _ribbon(band, Vector3(0.3, -0.9, 0).normalized(), 0.05 - 0.012 * k, 0.006), _m(Color(0.26, 0.36, 0.37), 0.12))
	var b := _b("repaired", 111)
	var strap := PackedVector3Array()
	for k: int in 37:
		var p: Vector2 = out[k % 36] * 1.02
		strap.append(Vector3(p.x, p.y, 0) + c)
	b.add(RUST, _ribbon(strap, Vector3.BACK, 0.26, 0.05))
	b.box(RUST, Vector3(0.34, 0.5, 0.12), _x(Vector3(0, 0.76, 0)), 0.03)
	b.rod("wood:#5b3d28", Vector3(0, 0.0, 0), Vector3(0, 0.74, 0), 0.15, 12)
	_done(m, b)
	for a: float in [0.0, 90.0, 180.0]:
		var d := Vector3(cos(deg_to_rad(a)), sin(deg_to_rad(a)), 0)
		_add(m, KitMesh.bevel_box(Vector3(0.16, 0.2, 0.34), 0.04), _m(Color(0.36, 0.27, 0.21), 0.6, 0.5), _x(c + Vector3(d.x * 0.95, d.y * 1.1, 0), Vector3(0, 0, a)))
	for k: int in 7:
		_add(m, ProcMesh.torus(0.13, 0.21, 14, 6), _m(Color(0.33, 0.2, 0.12).darkened(0.08 * (k % 2)), 0.8), _x(Vector3(0, 0.08 + k * 0.085, 0), Vector3(4, 0, 3)))
	# A wire foot at the back, and the rag with the last of the grit.
	_add(m, KitMesh.sweep(PackedVector3Array([Vector3(-0.4, 1.4, -0.12), Vector3(-0.55, 0.42, -1.05), Vector3(0.55, 0.42, -1.05), Vector3(0.4, 1.4, -0.12)]), 0.04, 6, 0.15), _m(Color(0.4, 0.38, 0.36), 0.5, 0.6))
	var rag: Array = []
	for i: int in 8:
		var r := PackedVector3Array()
		for j: int in 10:
			var x: float = j / 9.0 * 2.0 - 1.0
			var z: float = i / 7.0 * 2.0 - 1.0
			r.append(Vector3(0.95 + x * 0.62 + 0.05 * sin(z * 5.0), 0.03 + 0.2 * pow(maxf(0.0, sin(x * 4.0 + z * 2.0)) * maxf(0.0, 1.0 - x * x * 0.8 - z * z * 0.8), 0.8), 0.85 + z * 0.42 + 0.06 * sin(x * 6.0)))
		rag.append(r)
	var cloth := _m(Color(0.4, 0.3, 0.24), 0.97).duplicate() as StandardMaterial3D
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(n, _grid(rag, false, Vector3.UP), cloth)
	_ground(n, m)


## A pipe elbow with its valve wired shut, a nest in its mouth and two empty eggshells.
static func _pipe_nest(n: Node3D) -> void:
	var b := _b("repaired", 121)
	b.cyl("paint:#4a5854", 0.92, 0.2, _x(Vector3.ZERO), 0.03, 24)
	for k: int in 6:
		var a: float = TAU * k / 6.0 + 0.3
		b.add("steel", KitMesh.bolt(0.11, 0.1), _x(Vector3(cos(a) * 0.76, 0.2, sin(a) * 0.76)))
	var path := PackedVector3Array([Vector3(0, 0.15, -0.35), Vector3(0, 1.05, -0.35)])
	for k: int in 7:
		var a: float = deg_to_rad(k * 90.0 / 6.0)
		path.append(Vector3(0, 1.2 + sin(a) * 0.85, 0.5 - cos(a) * 0.85))
	b.add("paint:#4a5854", KitMesh.sweep(path, 0.6, 22))
	b.add("paint:#4a5854", KitMesh.lathe(_prof([[0.6, -0.26], [0.6, -0.02], [0.95, 0.0], [0.97, 0.03], [0.97, 0.17], [0.94, 0.2], [0.58, 0.2], [0.55, 0.16], [0.55, 0.0]]), 26), _x(Vector3(0, 2.05, 0.7), Vector3(90, 0, 0)))
	for k: int in 6:
		var a: float = TAU * k / 6.0 + 0.5
		b.add("steel", KitMesh.bolt(0.1, 0.09), _x(Vector3(cos(a) * 0.77, 2.05 + sin(a) * 0.77, 0.9), Vector3(90, 0, 0)))
	b.rod("dark_steel", Vector3(0.45, 0.85, -0.35), Vector3(1.15, 0.85, -0.35), 0.13, 12)
	b.add("paint:#822e1b", _prim(ProcMesh.torus(0.42, 0.56, 24, 8)), _x(Vector3(1.12, 0.85, -0.35), Vector3(0, 0, 90)))
	for k: int in 4:
		var a: float = TAU * k / 4.0 + 0.4
		b.rod("paint:#822e1b", Vector3(1.12, 0.85, -0.35), Vector3(1.12, 0.85 + sin(a) * 0.46, -0.35 + cos(a) * 0.46), 0.055, 6)
	_done(n, b)
	for k: int in 3:  # wired shut, in case the foreman looked
		_add(n, ProcMesh.torus(0.3, 0.34, 20, 5), _m(Color(0.55, 0.36, 0.22), 0.45, 0.6), _x(Vector3(0.9 + 0.05 * k, 1.05, -0.3), Vector3(20 + 12 * k, 0, 62), Vector3(1, 1, 0.8)))
	_add(n, KitMesh.lathe(_prof([[0.56, 0.0], [0.0, -0.3]]), 20), _m(Color(0.04, 0.035, 0.03), 1.0), _x(Vector3(0, 2.05, 0.8), Vector3(90, 0, 0)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var straw: Array[Color] = [Color(0.45, 0.34, 0.2), Color(0.33, 0.23, 0.14), Color(0.58, 0.47, 0.28), Color(0.26, 0.19, 0.13)]
	var c := Vector3(0, 1.78, 0.98)
	_add(n, _lump(Vector3(0.52, 0.2, 0.4), 9), _m(Color(0.23, 0.165, 0.11), 1.0), _x(c + Vector3(0, -0.2, 0)))
	for k: int in 40:
		var a: float = rng.randf() * TAU
		var e: float = rng.randf_range(0.7, 1.05)
		var y: float = rng.randf_range(-0.16, 0.14)
		var p := c + Vector3(cos(a) * 0.5 * e, y, sin(a) * 0.4 * e)
		var d := Vector3(-sin(a) * 0.5, rng.randf_range(-0.12, 0.2), cos(a) * 0.4).normalized().rotated(Vector3.UP, rng.randf_range(-0.5, 0.5))
		var l: float = rng.randf_range(0.2, 0.42)
		_add(n, KitMesh.sweep(PackedVector3Array([p - d * l, p + Vector3(cos(a), 0, sin(a)) * 0.04, p + d * l]), rng.randf_range(0.014, 0.026), 4), _m(straw[k % 4], 0.95))
	for k: int in 2:
		var egg := _group(n, _x(c + Vector3(-0.17 + k * 0.33, 0.1, 0.08 - 0.1 * k), Vector3(-20 + 50 * k, 30, 28 - 70 * k), Vector3.ONE * 1.25))
		var shell := _m(Color(0.56, 0.68, 0.66), 0.6).duplicate() as StandardMaterial3D
		shell.cull_mode = BaseMaterial3D.CULL_DISABLED
		var half: Array = []
		for i: int in 6:
			var a: float = i * 0.32
			var r := PackedVector3Array()
			for j: int in 14:
				var th: float = TAU * j / 14.0
				r.append(Vector3(cos(th) * sin(a) * 0.16, -cos(a) * 0.19 + (0.05 * (j % 2) if i == 5 else 0.0), sin(th) * sin(a) * 0.16))
			half.append(r)
		_add(egg, _grid(half, true), shell)
		for j: int in 5:
			_add(egg, ProcMesh.sphere(0.014, 5, 3), _m(Color(0.25, 0.2, 0.16), 0.8), _x(Vector3(cos(j * 1.5) * 0.14, -0.06 - 0.02 * (j % 3), sin(j * 1.5) * 0.14)))
	# One feather, left behind.
	var fe: Array = []
	for i: int in 7:
		var t: float = i / 6.0
		var w: float = 0.12 * sin(minf(t * 1.15 + 0.08, 1.0) * PI)
		var q := Vector3(0.38 + t * 0.55, 1.84 - 0.1 * t * t + 0.12 * t, 1.3 + 0.1 * t)
		fe.append(PackedVector3Array([q + Vector3(0.02, w, 0.03), q, q + Vector3(-0.02, -w, 0.03)]))
	var down := _m(Color(0.72, 0.7, 0.66), 0.9).duplicate() as StandardMaterial3D
	down.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(n, _grid(fe, false, Vector3.BACK), down)


## Two tins and one string, long enough for two chimneys. One stands, one is held out to listen.
static func _tin_phone(n: Node3D) -> void:
	var a := _group(n, _x(Vector3(-0.95, 0, -0.6), Vector3(0, 20, 0)))
	var c := _group(n, _x(Vector3(0.85, 0.63, -0.45), Vector3(74, -10, 0)))
	var paint: Array[String] = ["paint:#813721", "paint:#32505b"]
	for k: int in 2:
		var t: Node3D = [a, c][k]
		var b := _b("repaired", 131 + k)
		_add(t, KitMesh.lathe(_prof([[0.0, 0.05], [0.52, 0.05], [0.55, 0.0], [0.6, 0.0], [0.6, 0.06], [0.565, 0.1], [0.565, 0.3], [0.585, 0.34], [0.565, 0.38]]), 26), _m(TP.TIN, 0.45, 0.6))
		b.add(paint[k], KitMesh.lathe(_prof([[0.57, 0.38], [0.572, 0.4], [0.572, 1.12], [0.57, 1.14]]), 26))
		_add(t, KitMesh.lathe(_prof([[0.565, 1.14], [0.585, 1.18], [0.565, 1.22], [0.565, 1.4], [0.6, 1.43], [0.6, 1.49], [0.55, 1.5], [0.53, 1.45]]), 26), _m(TP.TIN, 0.45, 0.6))
		_add(t, KitMesh.lathe(_prof([[0.53, 1.46], [0.53, 0.1], [0.0, 0.1]]), 26), _m(Color(0.42, 0.37, 0.3), 0.6, 0.45))
		_done(t, b)
		for j: int in k + 1:  # chimney one, chimney two
			var x: float = 0.0 if k == 0 else -0.13 + j * 0.26
			var at := _x(Vector3.ZERO, Vector3(0, rad_to_deg(x / 0.57) + (0.0 if k == 0 else 128.0), 0))
			_add(t, KitMesh.bevel_box(Vector3(0.13, 0.42, 0.012), 0.003), _m(PAPER, 0.85), at * _x(Vector3(0, 0.7, 0.572)))
			_add(t, KitMesh.bevel_box(Vector3(0.2, 0.06, 0.012), 0.003), _m(PAPER, 0.85), at * _x(Vector3(0, 0.93, 0.572)))
	var twine: Material = _m(TWINE.lightened(0.1), 0.97)
	# The string leaves each tin through its floor.
	_add(a, ProcMesh.sphere(0.09, 9, 6), twine, _x(Vector3(0.0, 0.16, 0)))
	_add(c, ProcMesh.sphere(0.09, 9, 6), twine, _x(Vector3(0.0, 0.16, 0)))
	_add(c, ProcMesh.sphere(0.07, 9, 6), twine, _x(Vector3(0.0, 0.0, 0)))
	var from: Vector3 = c.transform * Vector3(0, 0.02, 0)
	var line := PackedVector3Array([from, from + c.transform.basis * Vector3(0, -0.25, 0)])
	line.append_array([Vector3(1.0, 0.12, -1.0), Vector3(0.5, 0.05, -1.1), Vector3(0.02, 0.05, -0.8), Vector3(-0.1, 0.05, 0.1), Vector3(-0.5, 0.05, 0.6)])
	for k: int in 22:  # a loose coil in front
		var th: float = PI + k * 0.68
		line.append(Vector3(-0.1 + cos(th) * (0.68 - 0.01 * k), 0.05 + 0.007 * k, 1.15 + sin(th) * (0.46 - 0.008 * k)))
	line.append_array([Vector3(-1.0, 0.1, 0.9), Vector3(-1.1, 0.05, 0.2), Vector3(-1.0, 0.05, -0.1)])
	_add(n, KitMesh.sweep(_smooth(line), 0.034, 5), twine)
	_ground(n, c)


## A parcel in brown paper tied with steel strip from the mill: the bow is blue where it was heated.
static func _steel_bow(n: Node3D) -> void:
	var g := _group(n, _x(Vector3.ZERO, Vector3(0, -14, 0)))
	var brown := _m(Color(0.5, 0.37, 0.24), 0.9)
	var s := Vector3(2.7, 1.25, 1.95)
	_add(g, KitMesh.bevel_box(s, 0.05, 2), brown, _x(Vector3(0, s.y * 0.5, 0)))
	for sx: float in [-1.0, 1.0]:  # folded ends
		_add(g, _slab(PackedVector2Array([Vector2(-0.93, 0.58), Vector2(0.93, 0.58), Vector2(0.12, -0.28), Vector2(-0.12, -0.28)]), 0.03, 0.01), _m(Color(0.45, 0.33, 0.21), 0.9), _x(Vector3(sx * (s.x * 0.5 + 0.012), 0.63, 0), Vector3(0, 90 * sx, 0)))
	for q: Vector3 in [Vector3(-0.9, 1.255, 0.35), Vector3(0.75, 1.255, -0.5)]:  # creases
		_add(g, KitMesh.bevel_box(Vector3(0.7, 0.008, 0.02), 0.002), _m(Color(0.4, 0.29, 0.18), 0.9), _x(q, Vector3(0, 35, 0)))
	var steel: Material = _m(Color(0.5, 0.52, 0.55), 0.26, 0.8)
	var blue: Material = _m(Color(0.2, 0.28, 0.42), 0.22, 0.75)
	var straw: Material = _m(Color(0.5, 0.4, 0.26), 0.25, 0.75)
	var w: float = 0.36
	_add(g, KitMesh.bevel_box(Vector3(s.x + 0.06, 0.02, w), 0.006), steel, _x(Vector3(0, s.y + 0.012, 0)))
	_add(g, KitMesh.bevel_box(Vector3(w, 0.02, s.z + 0.06), 0.006), steel, _x(Vector3(0, s.y + 0.03, 0)))
	for sg: float in [-1.0, 1.0]:
		_add(g, KitMesh.bevel_box(Vector3(0.02, s.y, w), 0.006), steel, _x(Vector3(sg * (s.x * 0.5 + 0.035), s.y * 0.5 + 0.02, 0)))
		_add(g, KitMesh.bevel_box(Vector3(w, s.y, 0.02), 0.006), steel, _x(Vector3(0, s.y * 0.5 + 0.03, sg * (s.z * 0.5 + 0.02))))
	var top: float = s.y + 0.05
	for L: Array in [[18.0, 1.15, 0.62, blue], [198.0, 1.05, 0.66, blue], [68.0, 0.78, 0.44, straw], [248.0, 0.8, 0.46, straw]]:
		var loop := PackedVector3Array()
		for k: int in 17:
			var t: float = k / 16.0
			var a: float = t * TAU
			loop.append(Vector3(float(L[1]) * 0.5 * (1.0 - cos(a)), 0.1 + float(L[2]) * 0.5 * (1.0 - cos(a)) * 0.55 - sin(a) * float(L[2]) * 0.5 * sin(t * PI), 0))
		_add(g, _ribbon(loop, Vector3.BACK, w * 0.94, 0.02), L[3], _x(Vector3(0, top, 0), Vector3(0, L[0], 0)))
	for T: Array in [[-28.0, steel], [140.0, steel]]:
		var t := _group(g, _x(Vector3(0, top, 0), Vector3(0, T[0], 0)))
		var tail := PackedVector3Array([Vector3(0, 0.08, 0), Vector3(0.35, 0.14, 0), Vector3(0.7, 0.05, 0), Vector3(0.98, 0.05, 0), Vector3(1.18, 0.12, 0), Vector3(1.4, 0.13, 0)])
		_add(t, _ribbon(tail, Vector3.BACK, w * 0.9, 0.02), T[1])
		_add(t, _slab(PackedVector2Array([Vector2(0, -w * 0.45), Vector2(0.28, -w * 0.45), Vector2(0.1, 0), Vector2(0.28, w * 0.45), Vector2(0, w * 0.45)]), 0.02, 0.004), T[1], _x(Vector3(1.39, 0.13, 0), Vector3(-90, 0, 0)))
	_add(g, KitMesh.bevel_box(Vector3(0.42, 0.3, 0.44), 0.09, 2), blue, _x(Vector3(0, top + 0.17, 0), Vector3(0, 18, 0)))
	for k: int in 4:  # where the pliers bit
		_add(g, KitMesh.bevel_box(Vector3(0.02, 0.2, 0.02), 0.004), _m(INK, 0.6, 0.4), _x(Vector3(-0.1 + k * 0.06, top + 0.17, 0.235), Vector3(0, 18, 8)))


## A heavy plumb bob, nose down in the piece of paving it hit, its line come down after it.
static func _plumb_bob(n: Node3D) -> void:
	var b := _b("broken", 141)
	b.add("concrete", _slab(PackedVector2Array([Vector2(-1.5, -0.7), Vector2(-0.3, -1.15), Vector2(1.0, -1.0), Vector2(1.6, -0.1), Vector2(1.15, 0.95), Vector2(-0.2, 1.2), Vector2(-1.3, 0.75)]), 0.46, 0.06), _x(Vector3(0, 0.23, 0), Vector3(-90, 0, 0)))
	_done(n, b)
	var dark: Material = _m(Color(0.15, 0.14, 0.13), 1.0)
	for k: int in 6:  # cracks
		var a: float = k * 1.05 + 0.3
		var p := PackedVector3Array([Vector3(cos(a) * 0.25, 0.462, sin(a) * 0.25), Vector3(cos(a + 0.2) * 0.55, 0.463, sin(a + 0.2) * 0.5), Vector3(cos(a - 0.05) * (0.85 + 0.12 * (k % 3)), 0.462, sin(a - 0.05) * (0.8 + 0.1 * (k % 2)))])
		_add(n, _ribbon(p, Vector3(-sin(a), 0, cos(a)), 0.05, 0.006), dark)
	_add(n, KitMesh.bevel_cylinder(0.36, 0.012, 0.003, 12), dark, _x(Vector3(0, 0.455, 0)))
	for k: int in 9:
		var a: float = TAU * k / 9.0
		_add(n, KitMesh.pebble(k % 4), _m(Color(0.46, 0.44, 0.41), 0.95), Transform3D(Basis(Vector3.UP, a).scaled(Vector3(0.17, 0.12, 0.13) * (0.7 + 0.2 * (k % 3))), Vector3(cos(a) * 0.42, 0.49, sin(a) * 0.42)))
	var bob := _group(n, _x(Vector3(0, 0.34, 0), Vector3(5, 0, -11)))
	var brass := _m(Color(0.55, 0.42, 0.22), 0.36, 0.75)
	_add(bob, KitMesh.lathe(_prof([[0.0, 0.0], [0.06, 0.05], [0.24, 0.62]]), 24), _m(Color(0.5, 0.5, 0.5), 0.35, 0.8))
	_add(bob, KitMesh.lathe(_prof([[0.24, 0.62], [0.27, 0.64], [0.4, 1.14], [0.47, 1.5], [0.46, 1.74], [0.37, 1.9], [0.22, 1.98]]), 28), brass)
	for y: float in [1.46, 1.54]:
		_add(bob, ProcMesh.torus(0.445, 0.485, 28, 5), _m(Color(0.3, 0.22, 0.11), 0.6, 0.6), _x(Vector3(0, y, 0)))
	_add(bob, KitMesh.lathe(_prof([[0.2, 1.97], [0.24, 2.0], [0.24, 2.1], [0.2, 2.14], [0.13, 2.16], [0.13, 2.3], [0.0, 2.32]]), 18), _m(Color(0.45, 0.34, 0.18), 0.42, 0.75))
	_add(bob, KitMesh.bevel_box(Vector3(0.2, 0.3, 0.02), 0.006), _m(Color(0.34, 0.26, 0.14), 0.7, 0.5), _x(Vector3(0.11, 1.12, 0.38), Vector3(15, 16, 20)))  # a dent
	var cord: Material = _m(Color(0.66, 0.3, 0.17), 0.95)
	_add(bob, ProcMesh.sphere(0.1, 9, 6), cord, _x(Vector3(0, 2.36, 0)))
	var top: Vector3 = bob.transform * Vector3(0, 2.36, 0)
	var line := PackedVector3Array([top, top + Vector3(0.1, 0.35, 0.05), top + Vector3(0.4, 0.4, 0.15), top + Vector3(0.68, 0.0, 0.3), Vector3(1.12, 1.3, 0.5), Vector3(1.05, 0.75, 0.55), Vector3(0.95, 0.52, 0.62)])
	for k: int in 14:
		var a: float = -0.6 + k * 0.72
		line.append(Vector3(0.62 + cos(a) * 0.33, 0.5 + 0.008 * k, 0.62 + sin(a) * 0.24))
	line.append_array([Vector3(-0.2, 0.5, 0.95), Vector3(-0.55, 0.5, 0.8), Vector3(-0.9, 0.55, 0.45)])
	_add(n, KitMesh.sweep(_smooth(line), 0.035, 5), cord)
	# The reel, still nearly full.
	var r := _b("repaired", 143)
	var rx := _x(Vector3(-1.0, 0.82, 0.1), Vector3(0, 35, 0))
	for z: float in [-0.2, 0.17]:
		r.cyl("wood:#7d5b3f", 0.36, 0.06, rx * _x(Vector3(0, 0, z), Vector3(90, 0, 0)) * _x(Vector3(0, -0.03, 0)), 0.015, 20)
	r.rod("steel", rx * Vector3(0, 0, -0.32), rx * Vector3(0, 0, 0.34), 0.07, 8)
	_done(n, r)
	for k: int in 5:
		_add(n, ProcMesh.torus(0.17, 0.27, 18, 6), cord, rx * _x(Vector3(0, 0, -0.13 + k * 0.06), Vector3(90, 0, 0)))


## A big box of matches pulled open. There is one left.
static func _last_match(n: Node3D) -> void:
	var g := _group(n, _x(Vector3(0, 0, 0), Vector3(0, -12, 0)))
	var card: Material = _m(Color(0.2, 0.27, 0.33), 0.88)
	var raw: Material = _m(Color(0.56, 0.45, 0.32), 0.95)
	var w: float = 1.75
	var h: float = 0.72
	var l: float = 2.7
	# The sleeve: four thin walls, lying along x, open at both ends.
	for y: float in [0.03, h - 0.03]:
		_add(g, KitMesh.bevel_box(Vector3(l, 0.05, w), 0.015), card, _x(Vector3(-0.55, y, 0)))
	for z: float in [-1.0, 1.0]:
		_add(g, KitMesh.bevel_box(Vector3(l, h - 0.02, 0.05), 0.015), card, _x(Vector3(-0.55, h * 0.5, z * (w * 0.5 - 0.025))))
		_add(g, KitMesh.bevel_box(Vector3(l - 0.14, h - 0.2, 0.012), 0.003), _m(Color(0.25, 0.13, 0.1), 0.98), _x(Vector3(-0.55, h * 0.5, z * (w * 0.5 + 0.003))))
	for k: int in 9:  # struck a good many times
		_add(g, KitMesh.bevel_box(Vector3(0.5 + 0.12 * (k % 3), 0.016, 0.006), 0.002), _m(Color(0.56, 0.45, 0.36), 0.95), _x(Vector3(-1.55 + k * 0.24, 0.24 + 0.05 * ((k * 3) % 5), w * 0.5 + 0.01), Vector3(0, 0, 7 - 5 * (k % 3))))
	# The picture on the lid: a lantern under a thin moon.
	var pic := _group(g, _x(Vector3(-0.55, h - 0.002, 0), Vector3(-90, 0, 0)))
	_add(pic, _slab(_round_rect(l - 0.2, w - 0.2, 0.05), 0.008, 0.002), _m(Color(0.74, 0.68, 0.53), 0.9))
	_add(pic, _slab(_round_rect(l - 0.32, w - 0.32, 0.03), 0.012, 0.002), _m(Color(0.13, 0.19, 0.26), 0.88))
	var warm: Material = _m(Color(0.8, 0.55, 0.22), 0.85)
	var cream: Material = _m(Color(0.76, 0.7, 0.56), 0.88)
	_add(pic, _slab(PackedVector2Array([Vector2(-0.24, -0.4), Vector2(0.24, -0.4), Vector2(0.3, 0.12), Vector2(-0.3, 0.12)]), 0.018, 0.002), warm, _x(Vector3(-0.3, 0, 0)))
	_add(pic, _slab(PackedVector2Array([Vector2(-0.36, 0.12), Vector2(0.36, 0.12), Vector2(0.12, 0.34), Vector2(-0.12, 0.34)]), 0.02, 0.002), cream, _x(Vector3(-0.3, 0, 0)))
	_add(pic, _slab(PackedVector2Array([Vector2(-0.32, -0.52), Vector2(0.32, -0.52), Vector2(0.28, -0.4), Vector2(-0.28, -0.4)]), 0.02, 0.002), cream, _x(Vector3(-0.3, 0, 0)))
	_add(pic, _slab(PackedVector2Array([Vector2(-0.018, -0.4), Vector2(0.018, -0.4), Vector2(0.018, 0.12), Vector2(-0.018, 0.12)]), 0.022, 0.001), cream, _x(Vector3(-0.3, 0, 0)))
	_add(pic, ProcMesh.torus(0.1, 0.13, 16, 4), cream, _x(Vector3(-0.3, 0.42, 0.006), Vector3(90, 0, 0), Vector3(1, 0.2, 1)))
	var moon := PackedVector2Array()
	for k: int in 11:
		var a: float = deg_to_rad(-80.0 + k * 16.0)
		moon.append(Vector2(cos(a), sin(a)) * 0.26)
	for k: int in 9:
		var a: float = deg_to_rad(64.0 - k * 16.0)
		moon.append(Vector2(-0.12 + cos(a) * 0.29, sin(a) * 0.27))
	_add(pic, _slab(moon, 0.018, 0.001), cream, _x(Vector3(0.62, 0.25, 0)))
	for q: Vector2 in [Vector2(0.35, -0.35), Vector2(0.85, -0.2), Vector2(-0.95, 0.4), Vector2(-0.85, -0.3), Vector2(0.2, 0.48)]:
		_add(pic, _slab(_oval(0.025, 0.025, 6), 0.018, 0.001), cream, _x(Vector3(q.x, q.y, 0)))
	# The tray, a third of the way out and empty but for one.
	var t := _group(g, _x(Vector3(0.85, 0.07, 0)))
	_add(t, KitMesh.bevel_box(Vector3(2.4, 0.05, w - 0.16), 0.012), _m(Color(0.66, 0.56, 0.42), 0.95), _x(Vector3(0, 0.025, 0)))
	for z: float in [-1.0, 1.0]:
		_add(t, KitMesh.bevel_box(Vector3(2.4, 0.52, 0.045), 0.015), raw, _x(Vector3(0, 0.27, z * (w * 0.5 - 0.1))))
	_add(t, KitMesh.bevel_box(Vector3(0.045, 0.52, w - 0.16), 0.015), raw, _x(Vector3(1.18, 0.27, 0)))
	var m := _group(t, _x(Vector3(0.18, 0.31, -0.12), Vector3(0, -24, 17)))
	_add(m, KitMesh.bevel_box(Vector3(1.75, 0.1, 0.1), 0.012), _m(Color(0.72, 0.58, 0.38), 0.85), _x(Vector3(0.4, 0, 0)))
	var head: Array = []
	for q: Array in [[1.16, 0.0], [1.17, 0.07], [1.24, 0.105], [1.34, 0.115], [1.44, 0.085], [1.49, 0.03], [1.5, 0.0]]:
		var r := PackedVector3Array()
		for j: int in 12:
			var a: float = TAU * j / 12.0
			r.append(Vector3(q[0], cos(a) * float(q[1]), sin(a) * float(q[1])))
		head.append(r)
	_add(m, _grid(head, true), _m(Color(0.58, 0.12, 0.08), 0.7))


## The works clock from the casting floor. Someone took its hands; you can see where they used to be.
static func _no_hands_clock(n: Node3D) -> void:
	var c := Vector3(0, 2.08, 0)
	var face := _x(c, Vector3(90, 0, 0))
	var b := _b("repaired", 151)
	b.add("paint:#64281c", KitMesh.lathe(_prof([[0.0, -0.75], [1.5, -0.75], [1.62, -0.68], [1.68, -0.5], [1.68, 0.06]]), 40), face)
	b.add("paint:#64281c", KitMesh.lathe(_prof([[1.68, 0.02], [1.86, 0.06], [1.9, 0.12], [1.88, 0.24], [1.76, 0.32], [1.64, 0.3], [1.6, 0.2], [1.6, 0.05]]), 44), face)
	for sx: float in [-1.0, 1.0]:  # cast feet
		b.add("paint:#33302d", _slab(PackedVector2Array([Vector2(-0.3, 0), Vector2(0.36, 0), Vector2(0.36, 0.14), Vector2(0.16, 0.24), Vector2(0.02, 0.62), Vector2(-0.3, 0.42)]), 0.95, 0.04), _x(Vector3(sx * 0.98, 0, -0.25), Vector3(0, 0 if sx > 0 else 180, 0)))
	b.box("paint:#64281c", Vector3(0.8, 0.22, 0.6), _x(Vector3(0, 3.86, -0.3)), 0.05)
	for k: int in 4:
		var a: float = TAU * k / 4.0 + PI * 0.25
		b.add("steel", KitMesh.bolt(0.08, 0.07), _x(c + Vector3(cos(a) * 1.76, sin(a) * 1.76, 0.3), Vector3(90, 0, 0)))
	_done(n, b)
	var f := _group(n, _x(c + Vector3(0, 0, 0.08)))
	_add(f, KitMesh.lathe(_prof([[1.62, 0.0], [1.2, 0.015], [0.0, 0.02]]), 40), _m(Color(0.66, 0.6, 0.47), 0.75), _x(Vector3.ZERO, Vector3(90, 0, 0)))
	var ink: Material = _m(INK, 0.75)
	for k: int in 60:
		var a: float = TAU * k / 60.0
		var d := Vector3(sin(a), cos(a), 0)
		if k % 5 == 0:
			var big: bool = k % 15 == 0
			_add(f, KitMesh.bevel_box(Vector3(0.13 if big else 0.08, 0.34 if big else 0.24, 0.012), 0.003), ink, _x(d * (1.2 if big else 1.25) + Vector3(0, 0, 0.018), Vector3(0, 0, -rad_to_deg(a))))
		else:
			_add(f, _slab(PackedVector2Array([Vector2(-0.011, -0.04), Vector2(0.011, -0.04), Vector2(0.011, 0.04), Vector2(-0.011, 0.04)]), 0.012, 0.0), ink, _x(d * 1.42 + Vector3(0, 0, 0.012), Vector3(0, 0, -rad_to_deg(a))))
	# Clean paint where the hands lay for years: five to twelve.
	var clean: Material = _m(Color(0.85, 0.8, 0.66), 0.7)
	_add(f, _slab(PackedVector2Array([Vector2(-0.05, -0.25), Vector2(0.05, -0.25), Vector2(0.075, 0.75), Vector2(0, 1.02), Vector2(-0.075, 0.75)]), 0.01, 0.002), clean, _x(Vector3(0, 0, 0.022), Vector3(0, 0, 30)))
	_add(f, _slab(PackedVector2Array([Vector2(-0.08, -0.2), Vector2(0.08, -0.2), Vector2(0.12, 0.46), Vector2(0, 0.76), Vector2(-0.12, 0.46)]), 0.01, 0.002), clean, _x(Vector3(0, 0, 0.022), Vector3(0, 0, 2.5)))
	_add(f, KitMesh.bevel_cylinder(0.17, 0.05, 0.02, 20), _m(Color(0.5, 0.39, 0.2), 0.42, 0.75), _x(Vector3(0, 0, 0.02), Vector3(90, 0, 0)))
	_add(f, KitMesh.bevel_cylinder(0.065, 0.24, 0.015, 14), _m(Color(0.52, 0.52, 0.52), 0.35, 0.8), _x(Vector3(0, 0, 0.03), Vector3(90, 0, 0)))
	_add(f, KitMesh.bevel_cylinder(0.05, 0.02, 0.006, 12), _m(INK, 0.9), _x(Vector3(0, -0.75, 0.018), Vector3(90, 0, 0)))  # the winding hole
	for k: int in 7:  # soot under the rim
		_add(f, _slab(_oval(0.2 + 0.05 * (k % 3), 0.07 + 0.02 * (k % 2), 12), 0.004, 0.001), _m(Color(0.52, 0.46, 0.36), 0.9), _x(Vector3(sin(-1.0 + k * 0.33) * 1.45, cos(-1.0 + k * 0.33) * 1.45, 0.009), Vector3(0, 0, rad_to_deg(1.0 - k * 0.33))))


## A smelter's hard hat with the half brick that found it, and a green shoot in the crack.
static func _sunday_hat(n: Node3D) -> void:
	var h := _group(n, _x(Vector3(0, 0.06, 0), Vector3(0, -24, 0)))
	var out: Array = []
	var inn: Array = []
	for i: int in 13:
		var t: float = i / 12.0
		var a := PackedVector3Array()
		var u := PackedVector3Array()
		for j: int in 40:
			var th: float = TAU * j / 40.0
			var p: Vector3 = _dome(t, th)
			a.append(p)
			u.append(p * 0.96)
		out.append(a)
		inn.append(u)
	var b := _b("repaired", 161)
	b.add("paint:#a06e22", _masked(_grid(out, true), 0.62))
	var brim: Array = []
	for q: Array in [[1.0, 0.14, 0.0], [1.06, 0.12, 0.0], [1.14, 0.05, 0.14], [1.16, 0.02, 0.2], [1.15, -0.02, 0.2], [1.05, 0.03, 0.1], [0.97, 0.08, 0.0]]:
		var r := PackedVector3Array()
		for j: int in 40:
			var th: float = TAU * j / 40.0
			var peak: float = pow(maxf(0.0, sin(th)), 2.0) * float(q[2]) * 2.2
			r.append(Vector3(cos(th) * 1.18 * float(q[0]), float(q[1]) - peak * 0.12, sin(th) * (1.42 * float(q[0]) + peak)))
		brim.append(r)
	b.add("paint:#a06e22", _masked(_grid(brim, true), 0.85))
	b.box("paint:#33302d", Vector3(0.42, 0.34, 0.08), _x(Vector3(0, 0.72, 1.36), Vector3(-22, 0, 0)), 0.02)
	_done(h, b)
	_add(h, ProcMesh.torus(0.09, 0.13, 14, 5), _m(Color(0.5, 0.5, 0.5), 0.4, 0.7), _x(Vector3(0, 0.76, 1.42), Vector3(68, 0, 0)))
	for k: int in 3:  # shifts, counted on the side
		_add(h, KitMesh.bevel_box(Vector3(0.02, 0.24, 0.05), 0.006), _m(Color(0.8, 0.76, 0.66), 0.8), _x(Vector3(-1.1 + 0.02 * k, 0.55, 0.15 - k * 0.13), Vector3(0, 0, -17)))
	var strap := PackedVector3Array([Vector3(1.12, 0.2, 0.3), Vector3(1.32, 0.04, 0.5), Vector3(1.6, 0.0, 0.9), Vector3(1.45, 0.0, 1.45), Vector3(1.0, 0.0, 1.85), Vector3(0.75, 0.0, 2.0)])
	_add(h, _ribbon(_smooth(strap), Vector3(0.6, 0.0, 0.75).normalized(), 0.17, 0.03), _m(Color(0.26, 0.17, 0.11), 0.75))
	_add(h, ProcMesh.torus(0.09, 0.13, 4, 5), _m(Color(0.5, 0.5, 0.5), 0.4, 0.7), _x(Vector3(1.1, 0.03, 1.77), Vector3(0, 40, 0)))
	# The brick sits in the dent it made.
	var brick := _group(h, _x(Vector3(0.32, 1.36, 0.28), Vector3(-9, 24, -17)))
	var clay := AssetLib.pbr_material("terrain_red_01", 0.35, Color(0.95, 0.62, 0.52), true)
	clay.metallic = 0.0
	_add(brick, _slab(PackedVector2Array([Vector2(-0.62, -0.3), Vector2(0.45, -0.3), Vector2(0.6, -0.16), Vector2(0.5, 0.0), Vector2(0.62, 0.14), Vector2(0.4, 0.3), Vector2(-0.62, 0.3)]), 0.62, 0.05), clay)
	_add(brick, KitMesh.bevel_box(Vector3(0.8, 0.06, 0.5), 0.02), _m(Color(0.58, 0.55, 0.5), 0.97), _x(Vector3(-0.15, 0.31, 0.0), Vector3(0, 4, 0)))
	for k: int in 5:  # cracks run out from under it
		var a: float = 0.4 + k * 1.2
		var line := PackedVector3Array()
		for j: int in 4:
			var r: float = 0.42 + j * (0.13 + 0.03 * (k % 2))
			var q := Vector2(0.3 + cos(a + 0.12 * (j % 2)) * r, 0.25 + sin(a + 0.12 * (j % 2)) * r)
			line.append(_dome(acos(minf(1.0, Vector2(q.x / 1.18, q.y / 1.42).length())) / (PI * 0.5), atan2(q.y / 1.42, q.x / 1.18)) + Vector3(0, 0.012, 0))
		_add(h, KitMesh.sweep(line, 0.016, 4), _m(Color(0.12, 0.09, 0.07), 0.9))
	var stem := PackedVector3Array([Vector3(-0.2, 1.4, 0.25), Vector3(-0.32, 1.75, 0.3), Vector3(-0.28, 2.1, 0.36), Vector3(-0.4, 2.42, 0.42)])
	_add(h, KitMesh.sweep(_smooth(stem), 0.024, 5), _m(Color(0.33, 0.42, 0.2), 0.8))
	for L: Array in [[0.9, 120.0, 0.3], [1.5, -30.0, 0.34], [2.2, 160.0, 0.3], [2.75, 20.0, 0.24], [3.0, 100.0, 0.2]]:
		var at: Vector3 = stem[int(L[0])].lerp(stem[mini(3, int(L[0]) + 1)], fmod(L[0], 1.0))
		_add(h, _leaf(float(L[2]) * 1.35), _green(), _x(at, Vector3(12, L[1], 28)))


## A point of the hat's shell: t from the rim (0) to the crown (1), th round it. Three ridges and one dent.
static func _dome(t: float, th: float) -> Vector3:
	var e: float = cos(t * PI * 0.5)
	var p := Vector3(cos(th) * 1.18 * e, 0.12 + sin(t * PI * 0.5) * 1.42, sin(th) * 1.42 * e)
	p.y += exp(-pow(p.x / 0.17, 2.0)) * 0.09 * smoothstep(0.15, 0.5, t)
	for s: float in [-0.5, 0.5]:
		p.y += exp(-pow((p.x - s) / 0.12, 2.0)) * 0.05 * smoothstep(0.2, 0.55, t) * smoothstep(1.4, 0.8, absf(p.z))
	var d: float = Vector2(p.x - 0.3, p.z - 0.25).length()
	p.y -= 0.5 * exp(-d * d * 3.2) * smoothstep(0.2, 0.7, t)
	return p


# --- Shapes ----------------------------------------------------------------------------------------

static func _x(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)) * Basis.from_scale(scl), pos)


static func _group(n: Node3D, t: Transform3D) -> Node3D:
	var g := Node3D.new()
	g.transform = t
	n.add_child(g)
	return g


## A builder with the kit's worn paint, timber and rust; _done puts what was built into n.
static func _b(state: String, seed_: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, {}, state)


static func _done(n: Node3D, b: KitMesh.Builder) -> void:
	n.add_child(KitMesh.instance(b, b.state, true))


## Adds a mesh, or the arrays of one of the kit's shapes.
static func _add(n: Node3D, shape: Variant, m: Material, t: Transform3D = Transform3D.IDENTITY) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shape if shape is Mesh else _mesh(shape)
	mi.material_override = m
	mi.transform = t
	n.add_child(mi)
	return mi


static func _mesh(prim: Array) -> ArrayMesh:
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = prim[0]
	a[Mesh.ARRAY_NORMAL] = prim[1]
	a[Mesh.ARRAY_COLOR] = prim[2]
	a[Mesh.ARRAY_TEX_UV] = prim[3]
	a[Mesh.ARRAY_INDEX] = prim[4]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## Moves g up or down until its lowest point stands on the ground.
static func _ground(n: Node3D, g: Node3D) -> void:
	var low: float = INF
	for c: Node in g.find_children("*", "MeshInstance3D", true, false):
		var t: Transform3D = Transform3D.IDENTITY
		var p: Node = c
		while p != n:
			t = (p as Node3D).transform * t
			p = p.get_parent()
		for v: Vector3 in (c as MeshInstance3D).mesh.get_faces():
			low = minf(low, (t * v).y)
	g.position.y -= low


static func _prof(points: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for p: Array in points:
		out.append(Vector3(p[0], p[1], 0.6))
	return out


## The arrays of an engine mesh, for the builder.
static func _prim(m: Mesh) -> Array:
	var a: Array = m.surface_get_arrays(0)
	var c := PackedColorArray()
	c.resize((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	c.fill(Color(0.6, 1.0, 0.5))
	return [a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], c, a[Mesh.ARRAY_TEX_UV], a[Mesh.ARRAY_INDEX]]


## The same edge mask all over, so the paint chips anywhere.
static func _masked(prim: Array, mask: float) -> Array:
	var c: PackedColorArray = prim[2]
	for i: int in c.size():
		c[i] = Color(mask, 1.0, 0.5)
	return [prim[0], prim[1], c, prim[3], prim[4]]


## One flat-shaded or smooth quad into the arrays.
static func _quad(o: Array, p: Array, nn: Array, mask: Array, col: Color = Color(0, 1, 0.5)) -> void:
	var v: PackedVector3Array = o[0]
	var base: int = v.size()
	for k: int in 4:
		v.append(p[k])
		o[1].append(nn[k])
		o[2].append(Color(mask[k], col.g, col.b) if col == Color(0, 1, 0.5) else col)
		o[3].append(Vector2(p[k].x, p[k].y))
	o[0] = v
	var mid: Vector3 = (nn[0] + nn[1] + nn[2] + nn[3]) * 0.25
	var idx: PackedInt32Array = o[4]
	for t: Array in [[0, 1, 2], [0, 2, 3]]:
		if ((p[t[1]] - p[t[0]]) as Vector3).cross(p[t[2]] - p[t[0]]).length_squared() > 1e-14:
			KitMesh._emit_tri(idx, base + t[0], base + t[1], base + t[2], p[t[0]], p[t[1]], p[t[2]], mid)
	o[4] = idx


static func _empty() -> Array:
	return [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(), PackedInt32Array()]


## An outline (in xy, any shape) cut from a plate, its edges bevelled; curve > 0 bends it round a
## drum of that radius lying along x.
static func _slab(poly: PackedVector2Array, depth: float, bevel: float, curve: float = 0.0) -> Array:
	var pts: PackedVector2Array = poly.duplicate()
	if Geometry2D.is_polygon_clockwise(pts):
		pts.reverse()
	var n: int = pts.size()
	var side: PackedVector2Array = []
	for k: int in n:
		var e: Vector2 = (pts[(k + 1) % n] - pts[k]).normalized()
		side.append(Vector2(e.y, -e.x))
	if side[0].dot(pts[0] - pts[n / 2]) < 0.0 and Geometry2D.is_point_in_polygon((pts[0] + pts[1]) * 0.5 + side[0] * 0.001, pts):
		for k: int in n:
			side[k] = -side[k]
	var inner := PackedVector2Array()
	for k: int in n:
		var m: Vector2 = side[k] + side[(k + n - 1) % n]
		m = m.normalized() / maxf(0.45, sqrt(maxf(0.0, (1.0 + side[k].dot(side[(k + n - 1) % n])) * 0.5)))
		inner.append(pts[k] - m * bevel)
	var o: Array = _empty()
	var h: float = depth * 0.5
	var at := func(p: Vector2, z: float) -> Vector3:
		return Vector3(p.x, p.y, z + (sqrt(maxf(0.0, curve * curve - p.y * p.y)) - curve if curve > 0.0 else 0.0))
	for k: int in n:
		var j: int = (k + 1) % n
		var na: Vector2 = side[k]
		var nb: Vector2 = side[k]
		if side[(k + n - 1) % n].dot(side[k]) > 0.8:
			na = (side[(k + n - 1) % n] + side[k]).normalized()
		if side[j].dot(side[k]) > 0.8:
			nb = (side[j] + side[k]).normalized()
		var a3 := Vector3(na.x, na.y, 0)
		var b3 := Vector3(nb.x, nb.y, 0)
		_quad(o, [at.call(pts[k], -h + bevel), at.call(pts[j], -h + bevel), at.call(pts[j], h - bevel), at.call(pts[k], h - bevel)], [a3, b3, b3, a3], [0.7, 0.7, 0.7, 0.7])
		if bevel <= 0.0:
			continue
		for s: float in [-1.0, 1.0]:
			var ra: Vector3 = (a3 + Vector3(0, 0, s)).normalized()
			var rb: Vector3 = (b3 + Vector3(0, 0, s)).normalized()
			_quad(o, [at.call(pts[k], s * (h - bevel)), at.call(pts[j], s * (h - bevel)), at.call(inner[j], s * h), at.call(inner[k], s * h)], [ra, rb, rb, ra], [1.0, 1.0, 1.0, 1.0])
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(inner)
	for s: float in [-1.0, 1.0]:
		var v: PackedVector3Array = o[0]
		var base: int = v.size()
		for p: Vector2 in inner:
			v.append(at.call(p, s * h))
			o[1].append(Vector3(0, 0, s))
			o[2].append(Color(0.25, 1, 0.5))
			o[3].append(p)
		o[0] = v
		var idx: PackedInt32Array = o[4]
		for t: int in range(0, tris.size(), 3):
			KitMesh._emit_tri(idx, base + tris[t], base + tris[t + 1], base + tris[t + 2], v[base + tris[t]], v[base + tris[t + 1]], v[base + tris[t + 2]], Vector3(0, 0, s))
		o[4] = idx
	return o


## A smooth skin over rows of points. wrap closes each row into a ring and the skin faces outward;
## otherwise it faces `toward`. tint(row, column) gives each patch its own colour.
static func _grid(rows: Array, wrap: bool, toward: Vector3 = Vector3.ZERO, tint: Callable = Callable()) -> Array:
	var nr: int = rows.size()
	var nc: int = (rows[0] as PackedVector3Array).size()
	var acc: Array = []
	var mid := Vector3.ZERO
	for r: PackedVector3Array in rows:
		var z := PackedVector3Array()
		z.resize(nc)
		acc.append(z)
		for p: Vector3 in r:
			mid += p / float(nr * nc)
	var cols: int = nc if wrap else nc - 1
	var facing: float = 0.0
	for i: int in nr - 1:
		for j: int in cols:
			var k: int = (j + 1) % nc
			var a: Vector3 = rows[i][j]
			var b: Vector3 = rows[i][k]
			var c: Vector3 = rows[i + 1][k]
			var d: Vector3 = rows[i + 1][j]
			var f: Vector3 = (c - a).cross(d - b)
			if wrap:
				# Outward from the middle of its own ring, so a bent tube comes out right too.
				var ring := Vector3.ZERO
				for q: Vector3 in rows[i]:
					ring += q / float(nc)
				facing += f.dot((a + b) * 0.5 - ring)
			else:
				facing += f.dot(toward)
			for w: Array in [[i, j], [i, k], [i + 1, k], [i + 1, j]]:
				var line: PackedVector3Array = acc[w[0]]
				line[w[1]] += f
				acc[w[0]] = line
	var turn: float = 1.0 if facing >= 0.0 else -1.0
	for i: int in nr:
		var line: PackedVector3Array = acc[i]
		var span: float = 0.0
		var sum := Vector3.ZERO
		for j: int in nc:
			span = maxf(span, (rows[i][j] as Vector3).distance_to(rows[i][0]))
			sum += line[j]
		for j: int in nc:
			line[j] = ((sum if span < 0.0005 else line[j]) * turn).normalized()
		acc[i] = line
	var o: Array = _empty()
	for i: int in nr - 1:
		for j: int in cols:
			var k: int = (j + 1) % nc
			var c: Color = Color(0, 1, 0.5)
			if tint.is_valid():
				c = _muted(tint.call(i, j)).srgb_to_linear()
			_quad(o, [rows[i][j], rows[i][k], rows[i + 1][k], rows[i + 1][j]], [acc[i][j], acc[i][k], acc[i + 1][k], acc[i + 1][j]], [0.0, 0.0, 0.0, 0.0], c)
	return o


## A flat strip along a path: across = the direction of its width.
static func _ribbon(path: PackedVector3Array, across: Vector3, wide: float, thick: float) -> Array:
	var o: Array = _empty()
	var up: PackedVector3Array = []
	for i: int in path.size():
		var d: Vector3 = path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
		up.append(d.cross(across).normalized())
	var s: Vector3 = across * wide * 0.5
	for i: int in path.size() - 1:
		var a: Vector3 = path[i]
		var b: Vector3 = path[i + 1]
		var ua: Vector3 = up[i] * thick * 0.5
		var ub: Vector3 = up[i + 1] * thick * 0.5
		for g: float in [-1.0, 1.0]:
			_quad(o, [a - s + ua * g, a + s + ua * g, b + s + ub * g, b - s + ub * g], [up[i] * g, up[i] * g, up[i + 1] * g, up[i + 1] * g], [0.5, 0.5, 0.5, 0.5])
			_quad(o, [a + s * g - ua, a + s * g + ua, b + s * g + ub, b + s * g - ub], [across * g, across * g, across * g, across * g], [1.0, 1.0, 1.0, 1.0])
	for e: int in [0, path.size() - 1]:
		var f: Vector3 = (path[1] - path[0]) * -1.0 if e == 0 else path[-1] - path[-2]
		f = f.normalized()
		var u: Vector3 = up[e] * thick * 0.5
		_quad(o, [path[e] - s - u, path[e] + s - u, path[e] + s + u, path[e] - s + u], [f, f, f, f], [1.0, 1.0, 1.0, 1.0])
	return o


## The same path with its corners rounded.
static func _smooth(p: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i: int in p.size() - 1:
		for k: int in 4:
			out.append(p[i].cubic_interpolate(p[i + 1], p[maxi(i - 1, 0)], p[mini(i + 2, p.size() - 1)], k / 4.0))
	out.append(p[-1])
	return out


static func _oval(rx: float, ry: float, sides: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k: int in sides:
		out.append(Vector2(cos(TAU * k / sides) * rx, sin(TAU * k / sides) * ry))
	return out


static func _round_rect(w: float, h: float, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q: int in 4:
		var c := Vector2((w * 0.5 - r) * (1.0 if q in [0, 3] else -1.0), (h * 0.5 - r) * (1.0 if q < 2 else -1.0))
		for k: int in 4:
			var a: float = (q + k / 3.0) * PI * 0.5
			out.append(c + Vector2(cos(a), sin(a)) * r)
	return out


## A tick, s across.
static func _tick(s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Vector2 in [Vector2(-0.5, 0.05), Vector2(-0.38, 0.17), Vector2(-0.14, -0.1), Vector2(0.4, 0.55), Vector2(0.52, 0.45), Vector2(-0.13, -0.36)]:
		out.append(p * s)
	return out


## Printed figures, h high, standing on t's origin and facing +z.
static func _figures(n: Node3D, text: String, h: float, m: Material, t: Transform3D, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_RIGHT) -> void:
	var tm := TextMesh.new()
	tm.text = text
	tm.font_size = 32
	tm.pixel_size = h / 23.0
	tm.depth = 0.0
	tm.curve_step = 5.0
	tm.horizontal_alignment = align
	tm.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_add(n, tm, m, t)


## A ring of points round y, a little out of true by `wobble`.
static func _ring(r: float, y: float, sides: int, wobble: float = 0.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	for j: int in sides:
		var a: float = TAU * j / sides
		var q: float = r * (1.0 + wobble * sin(a * 2.0 + y * 3.0))
		out.append(Vector3(cos(a) * q, y, sin(a) * q))
	return out


## The outside radius of a profile at height y.
static func _along(prof: Array, y: float) -> float:
	for i: int in prof.size() - 1:
		if y >= prof[i][1] and y <= prof[i + 1][1] and prof[i + 1][1] > prof[i][1]:
			return lerpf(prof[i][0], prof[i + 1][0], (y - prof[i][1]) / (prof[i + 1][1] - prof[i][1]))
	return prof[-1][0]


## A low uneven heap of the given half width, height and half depth.
static func _lump(size: Vector3, seed_: int) -> Array:
	var rows: Array = []
	for i: int in 6:
		var t: float = i / 5.0 * PI * 0.5
		var r := PackedVector3Array()
		for j: int in 20:
			var a: float = TAU * j / 20.0
			var w: float = 1.0 + 0.07 * sin(a * 3.0 + seed_) + 0.05 * sin(a * 5.0 + seed_ * 2.0)
			r.append(Vector3(cos(a) * cos(t) * w * size.x, sin(t) * size.y, sin(a) * cos(t) * w * size.z))
		rows.append(r)
	return _grid(rows, true)


## A leaf lying along +x from its stalk, folded a little down the middle.
static func _leaf(l: float) -> Array:
	var rows: Array = []
	for i: int in 6:
		var t: float = i / 5.0
		var w: float = l * 0.34 * sin(pow(t, 0.75) * PI)
		var y: float = l * (0.25 * t - 0.3 * t * t)
		rows.append(PackedVector3Array([Vector3(t * l, y + w * 0.4, -w), Vector3(t * l, y, 0), Vector3(t * l, y + w * 0.4, w)]))
	return _grid(rows, false, Vector3.UP)


## A muted colour with handling in it: smudges, fine scratches and grain, so nothing is one flat tone.
static func _m(col: Color, rough: float = 0.6, metal: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s_%.2f_%.2f" % [col.to_html(), rough, metal]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = _muted(col) if metal < 0.3 else col.darkened(0.3)
		m.roughness = minf(1.0, rough * 1.12)
		m.metallic = metal * 0.62  # the shelf and the picture tool have no sky for it to mirror
		m.albedo_texture = _worn()
		m.roughness_texture = _worn()
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.42
		_mats[key] = m
	return _mats[key]


static func _muted(col: Color) -> Color:
	var g: float = col.get_luminance()
	return col.lerp(Color(g, g * 0.97, g * 0.92), 0.14).darkened(0.16)


static func _worn() -> Texture2D:
	if _wear == null:
		var blot := FastNoiseLite.new()
		blot.seed = 5
		blot.frequency = 0.012
		blot.fractal_octaves = 5
		var fine := FastNoiseLite.new()
		fine.seed = 9
		fine.frequency = 0.21
		var a: Image = blot.get_seamless_image(256, 256)
		var b: Image = fine.get_seamless_image(256, 256)
		var out := Image.create(256, 256, false, Image.FORMAT_RGB8)
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		for y: int in 256:
			for x: int in 256:
				var v: float = 0.86 + 0.16 * smoothstep(0.25, 0.65, a.get_pixel(x, y).r) - 0.09 * b.get_pixel(x, y).r
				out.set_pixel(x, y, Color(v, v, v))
		for k: int in 60:  # scratches
			var p := Vector2(rng.randf() * 256.0, rng.randf() * 256.0)
			var d: Vector2 = Vector2.from_angle(rng.randf() * TAU)
			var v: float = 1.0 if k % 3 == 0 else 0.76
			for i: int in rng.randi_range(8, 46):
				var q := Vector2i(p + d * i)
				out.set_pixel(posmod(q.x, 256), posmod(q.y, 256), Color(v, v, v))
		out.generate_mipmaps()
		_wear = ImageTexture.create_from_image(out)
	return _wear


static func _green() -> Material:
	var m := _m(Color(0.34, 0.46, 0.2), 0.7).duplicate() as StandardMaterial3D
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

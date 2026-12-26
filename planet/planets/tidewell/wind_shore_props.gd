extends RefCounted
## What the sea leaves on the beach after the big wind (wind_shore.gd): the drift line of kelp and
## shells, the wet sand, and the six finds. y = 0 is the ground, -Z the sea, +Z the land.
## A find is built standing; lying() says how it lies in the sand before Lumi has seen to it.
## Kelp, shells, cloth and brass have surfaces of their own: the kit's paint lies on metal.

const TideProps := preload("res://planet/planets/tidewell/tide_props.gd")
const TIMBER := "paint:#8f6a47"
const TIMBER_DARK := "paint:#664a33"
const ROPE := "soft:rope"
const CREAM := "paint:#f1e8d2"
const RED := "paint:#b5432f"
const FAR_M: float = 130.0
const PIECES: int = 3            # a find's drift line is built in pieces
const LANTERN_TOP: float = 0.6   # the lantern hangs from here

## name -> [colour, roughness, metallic]
const SOFT: Dictionary = {
	"kelp": [Color("#3d3a1c"), 0.5, 0.0],
	"kelp_dry": [Color("#5a4a26"), 0.7, 0.0],
	"weed": [Color("#3f4a26"), 0.55, 0.0],
	"driftwood": [Color("#8d8374"), 0.95, 0.0],
	"shell": [Color("#e6d5bf"), 0.45, 0.0],
	"shell_pink": [Color("#cf9c86"), 0.45, 0.0],
	"rope": [Color("#a08a60"), 0.95, 0.0],
	"cloth": [Color("#e9e2d0"), 0.95, 0.0],
	"cloth_blue": [Color("#4b7fa0"), 0.95, 0.0],
	"oilskin": [Color("#b58a34"), 0.42, 0.0],
	"paper": [Color("#eee6d0"), 0.95, 0.0],
	"ink": [Color("#5a6070"), 0.95, 0.0],
	"cover": [Color("#23364a"), 0.7, 0.0],
	"brass": [Color("#b98f45"), 0.34, 0.75],
	"enamel": [Color("#e8e6dc"), 0.22, 0.0],
	"enamel_rim": [Color("#2f5f86"), 0.22, 0.0],
	"crab": [Color("#b4532c"), 0.42, 0.0],
	"crab_dark": [Color("#7e341f"), 0.45, 0.0],
	"crab_pale": [Color("#dfa77c"), 0.45, 0.0],
	"eye": [Color("#0b0a0a"), 0.1, 0.0],
	"flame": [Color("#ffb35c"), 1.0, 0.0],
	"straw": [Color("#c9ad66"), 0.95, 0.0],
}

static var _mats: Dictionary = {}


static func _soft(name_: String) -> StandardMaterial3D:
	if not _mats.has(name_):
		var m := StandardMaterial3D.new()
		m.albedo_color = SOFT[name_][0]
		m.roughness = SOFT[name_][1]
		m.metallic = SOFT[name_][2]
		m.metallic_specular = 0.4
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if name_ == "flame":
			m.emission_enabled = true
			m.emission = Color(1.0, 0.5, 0.14)
			m.emission_energy_multiplier = 2.4
		_mats[name_] = m
	return _mats[name_]


static func _done(parent: Node3D, b: KitMesh.Builder, far_m: float = FAR_M) -> MeshInstance3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = far_m
	for i: int in mesh.mesh.get_surface_count():
		var key: String = (mesh.mesh as ArrayMesh).surface_get_name(i)
		if key.begins_with("soft:"):
			mesh.set_surface_override_material(i, _soft(key.trim_prefix("soft:")))
		elif key == "sand":
			mesh.set_surface_override_material(i, sand())
	parent.add_child(mesh)
	return mesh


static func sand() -> StandardMaterial3D:
	if not _mats.has("sand"):
		var m: StandardMaterial3D = AssetLib.pbr_material("sand_01", 0.25, Color(0.9, 0.85, 0.77), true)
		m.metallic = 0.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats["sand"] = m
	return _mats["sand"]


## A thin surface: at(u, v) gives its points, u and v from 0 to 1.
static func _sheet(nu: int, nv: int, at: Callable) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j: int in nv + 1:
		for i: int in nu + 1:
			var q := Vector2(float(i) / nu, float(j) / nv)
			var du: Vector3 = at.call(minf(q.x + 0.02, 1.0), q.y) - at.call(maxf(q.x - 0.02, 0.0), q.y)
			var dv: Vector3 = at.call(q.x, minf(q.y + 0.02, 1.0)) - at.call(q.x, maxf(q.y - 0.02, 0.0))
			v.append(at.call(q.x, q.y))
			var nrm: Vector3 = dv.cross(du)
			n.append(nrm.normalized() if nrm.length() > 1e-9 else Vector3.UP)
			c.append(Color(0, 1, 0.5))
			uv.append(q)
	for j: int in nv:
		for i: int in nu:
			var a: int = j * (nu + 1) + i
			idx.append_array(PackedInt32Array([a, a + 1, a + nu + 2, a, a + nu + 2, a + nu + 1]))
	return [v, n, c, uv, idx]


# --- The drift line ---------------------------------------------------------------------------------

## One blade of kelp on the sand: it winds, and its edges curl.
static func _blade(b: KitMesh.Builder, key: String, foot: Vector3, dir: float, length: float, width: float, seed_: float) -> void:
	b.add(key, _sheet(3, 9, func(u: float, v: float) -> Vector3:
		var turn: float = dir + 0.55 * sin(v * 4.0 + seed_)
		var on := Vector3(cos(turn), 0, sin(turn))
		var side := Vector3(-on.z, 0, on.x)
		var w: float = width * sin(PI * clampf(v * 0.93 + 0.07, 0.0, 1.0)) * (0.8 + 0.2 * sin(v * 19.0 + seed_))
		var lift: float = 0.015 + 0.018 * absf(sin(v * 9.0 + seed_ * 2.0)) + 0.03 * sin(v * 24.0 + u * 5.0) * absf(u - 0.5) * 2.0
		return foot + on * length * v + side * (u - 0.5) * w + Vector3(0, lift, 0)))


static func _kelp(b: KitMesh.Builder, at: Vector3, size: float, rng: RandomNumberGenerator) -> void:
	var n: int = rng.randi_range(5, 7)
	var way: float = rng.randf_range(-0.5, 0.5) + (PI if rng.randf() < 0.5 else 0.0)
	for k: int in n:
		var key: String = ["soft:kelp", "soft:kelp", "soft:kelp_dry", "soft:weed"][rng.randi() % 4]
		_blade(b, key, at + Vector3(rng.randf_range(-0.12, 0.12), 0.012 * k, rng.randf_range(-0.1, 0.1)) * size, way + rng.randf_range(-1.1, 1.1), rng.randf_range(0.6, 1.35) * size, rng.randf_range(0.15, 0.27) * size, rng.randf() * TAU)
	for k: int in 5:  # its bladders
		b.add("soft:kelp_dry", KitMesh.pebble(k % 3), Transform3D(Basis().scaled(Vector3.ONE * rng.randf_range(0.03, 0.05)), at + Vector3(rng.randf_range(-0.4, 0.4), 0.05, rng.randf_range(-0.25, 0.25)) * size))


static func _scallop(b: KitMesh.Builder, key: String, t: Transform3D, r: float) -> void:
	b.add(key, _sheet(18, 5, func(u: float, v: float) -> Vector3:
		var a: float = lerpf(-1.2, 1.2, u)
		var rr: float = r * v * (1.0 + 0.06 * cos(u * TAU * 9.0) * v) * (1.0 - 0.13 * absf(a) * v)
		return Vector3(sin(a) * rr, r * 0.42 * sin(PI * minf(v * 0.93 + 0.05, 1.0)) * (0.55 + 0.45 * cos(a)) + r * 0.03 * cos(u * TAU * 9.0) * v, cos(a) * rr - r * 0.5)), t)


static func _whelk(b: KitMesh.Builder, t: Transform3D, r: float) -> void:
	var turns := PackedVector3Array([Vector3(0, 0, 0), Vector3(r * 0.35, 0.05 * r, 0)])
	for k: int in 5:
		var f: float = 1.0 - k / 5.5
		turns.append(Vector3(r * f, r * (0.55 + 0.46 * k), 0.4))
		turns.append(Vector3(r * f * 0.76, r * (0.84 + 0.46 * k), 0))
	turns.append(Vector3(0, r * 3.1, 0))
	b.add("soft:shell", KitMesh.lathe(turns, 12), t)


## A stretch of the drift line along X, `length` metres. rise(x, z) -> the ground's height there,
## tide(x) -> how far down the beach the line runs.
static func drift(index: int, length: float = 9.0, rise: Callable = Callable(), tide: Callable = Callable()) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(6100 + index, {}, "restored")
	var rng := RandomNumberGenerator.new()
	rng.seed = 6100 + index
	var on := func(x: float, z: float) -> Vector3:
		return Vector3(x, float(rise.call(x, z)) if rise.is_valid() else 0.0, z)
	var line := func(x: float) -> float: return (float(tide.call(x)) if tide.is_valid() else -1.15) + 0.2 * sin(x * 0.8 + index)
	var clumps: int = maxi(1, roundi(length * 0.9))
	for k: int in clumps:
		var x: float = lerpf(-0.5, 0.5, (k + rng.randf_range(0.2, 0.8)) / clumps) * length
		_kelp(b, on.call(x, float(line.call(x)) + rng.randf_range(-0.2, 0.2)), rng.randf_range(0.6, 1.0), rng)
	for k: int in ceili(length * 2.5):
		var x: float = rng.randf_range(-0.5, 0.5) * length
		var at: Vector3 = on.call(x, float(line.call(x)) + rng.randf_range(-0.6, 0.75))
		var lie := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.2, 0.2)))
		if k % 4 == 3:
			_whelk(b, Transform3D(lie * Basis(Vector3.RIGHT, 1.5), at + Vector3(0, 0.035, 0)), rng.randf_range(0.035, 0.05))
		else:
			_scallop(b, "soft:shell" if k % 3 != 0 else "soft:shell_pink", Transform3D(lie, at + Vector3(0, 0.004, 0)), rng.randf_range(0.07, 0.12))
	if index % PIECES == 1:
		var a: Vector3 = on.call(0.3 * length, float(line.call(0.3 * length)) + 0.45)
		b.tube("soft:driftwood", PackedVector3Array([a + Vector3(-0.7, 0.03, 0.16), a + Vector3(-0.25, 0.075, 0.02), a + Vector3(0.2, 0.07, -0.05), a + Vector3(0.6, 0.12, -0.2)]), 0.05, 7, 0.5)
		b.tube("soft:driftwood", PackedVector3Array([a + Vector3(0.0, 0.07, 0.0), a + Vector3(0.2, 0.14, 0.14), a + Vector3(0.34, 0.24, 0.33)]), 0.026, 6, 0.5)
	_done(root, b)
	return root


## The sea has been up to here: a dark wet stretch that ends softly.
static func wet_sand(size: Vector2, rise: Callable = Callable()) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx: int = 18
	var nz: int = 10
	for j: int in nz + 1:
		for i: int in nx + 1:
			var q := Vector2(float(i) / nx * 2.0 - 1.0, float(j) / nz * 2.0 - 1.0)
			var p := Vector2(q.x * size.x * 0.5, q.y * size.y * 0.5)
			var edge: float = q.length() + 0.09 * sin(q.x * 11.0) * absf(q.y)
			st.set_color(Color(1, 1, 1, 0.62 * smoothstep(1.0, 0.55, edge)))
			st.set_uv(p * 0.5)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(p.x, (float(rise.call(p.x, p.y)) if rise.is_valid() else 0.0) + 0.025, p.y))
	for j: int in nz:
		for i: int in nx:
			var a: int = j * (nx + 1) + i
			for k: int in [a, a + 1, a + nx + 2, a, a + nx + 2, a + nx + 1]:
				st.add_index(k)
	st.generate_tangents()
	if not _mats.has("wet"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = AssetLib.tex("damp_sand", "diff")
		m.albedo_color = Color(0.62, 0.55, 0.46)
		m.vertex_color_use_as_albedo = true
		m.normal_enabled = true
		m.normal_texture = AssetLib.tex("damp_sand", "nor_gl")
		m.normal_scale = 0.5
		m.roughness = 0.24
		m.metallic_specular = 0.6
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mats["wet"] = m
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	mesh.material_override = _mats["wet"]
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visibility_range_end = FAR_M
	var root := Node3D.new()
	root.add_child(mesh)
	return root


## The sand washed up against a find; it stays as a dent's rim.
static func heap(size: float) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(6190, {}, "restored")
	b.add("sand", _sheet(20, 7, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var r: float = size * 1.25 * v * (1.0 + 0.13 * sin(a * 2.0 + 0.7) + 0.06 * sin(a * 5.0))
		return Vector3(cos(a) * r * 1.15, size * 0.24 * (1.0 - v * v) * (1.0 - v * v) * (1.0 + 0.3 * sin(a * 3.0) * v) - 0.05 * v, sin(a) * r)))
	_done(root, b).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## A soft light on what lies there; wind_shore.gd lets it breathe.
static func glint() -> MeshInstance3D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.12, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1, 0.97, 0.86, 1), Color(1, 0.93, 0.74, 0.55), Color(1, 0.88, 0.62, 0.14), Color(1, 0.85, 0.6, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = tex
	m.disable_receive_shadows = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.9
	var mesh := MeshInstance3D.new()
	mesh.mesh = quad
	mesh.material_override = m
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.visibility_range_end = FAR_M
	return mesh


# --- The finds ----------------------------------------------------------------------------------------

## How a find lies in the sand before Lumi lifts it out.
static func lying(kind: String) -> Transform3D:
	match kind:
		"crate": return KitMesh.xf(Vector3(0, -0.17, 0), Vector3(16, 24, -24))
		"boat": return KitMesh.xf(Vector3(0.05, 0.05, 0), Vector3(8, 40, 74))
		"boots": return KitMesh.xf(Vector3(0, -0.04, 0), Vector3(0, 15, 0))
		"cup": return KitMesh.xf(Vector3(0, -0.02, 0), Vector3(0, 30, 0))
		"log": return KitMesh.xf(Vector3(0, 0.0, 0), Vector3(-24, 35, 10))
	return KitMesh.xf(Vector3(-0.06, 0.05, 0.02), Vector3(-14, 25, 66))


## The sand round it, in metres.
static func heap_m(kind: String) -> float:
	return {"crate": 0.85, "boat": 0.5, "boots": 0.42, "cup": 0.34, "log": 0.42}.get(kind, 0.42)


## A find, standing. Its moving pieces are children by name: Lid, Boot0 and Boot1, Cup, Crab, Shut
## and Open, Flame.
static func find(kind: String) -> Node3D:
	match kind:
		"crate": return crate()
		"boat": return boat()
		"boots": return boots()
		"cup": return cup()
		"log": return log_book()
	return lantern(0.0)


## A crate of tea, still nailed shut; under the lid the tins stand in their straw.
static func crate() -> Node3D:
	var root := Node3D.new()
	var box := MeshInstance3D.new()
	box.mesh = AssetLib.model_part("wooden_crate_02", "wooden_crate_02_crate")
	box.visibility_range_end = FAR_M
	root.add_child(box)
	var lid := MeshInstance3D.new()
	lid.name = "Lid"
	lid.mesh = AssetLib.model_part("wooden_crate_02", "wooden_crate_02_lid")
	lid.position = Vector3(0, 0.4205, 0)
	lid.visibility_range_end = FAR_M
	root.add_child(lid)
	var b := KitMesh.Builder.new(6200, {}, "restored")
	for k: int in 8:
		var at := Vector3(-0.1 if k % 2 == 0 else 0.1, 0.12, -0.36 + 0.24 * floorf(k / 2.0))
		b.box(["paint:#2f6f5f", "paint:#a8432f", "paint:#2f4f7f"][k % 3], Vector3(0.17, 0.24, 0.19), KitMesh.xf(at + Vector3(0, 0.12, 0), Vector3(0, (k * 37) % 9 - 4, 0)), 0.02)
		b.cyl("soft:brass", 0.06, 0.03, KitMesh.xf(at + Vector3(0, 0.24, 0)), 0.01, 12)
		b.box("soft:paper", Vector3(0.175, 0.09, 0.12), KitMesh.xf(at + Vector3(0, 0.12, 0), Vector3(0, (k * 37) % 9 - 4, 0)), 0.002)
	for k: int in 40:
		var a: float = k * 2.4
		var p := Vector3(sin(k * 5.1) * 0.13, 0.27 + 0.012 * (k % 4), sin(k * 1.7) * 0.4)
		b.rod("soft:straw", p, p + Vector3(cos(a) * 0.12, 0.02 * sin(k * 3.0), sin(a) * 0.12), 0.005, 4)
	_done(root, b)
	return root


static func boat() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(6210, {}, "repaired")
	var hull: Mesh = TideProps.hull_mesh(3.7, 1.35, 0.72, 0.3, 1.5, 0.26)
	var t: Transform3D = Transform3D(Basis().scaled(Vector3.ONE * 0.22), Vector3.ZERO)
	TideProps.add_mesh(b, RED, hull, t, 0)
	TideProps.add_mesh(b, CREAM, hull, t, 1)
	b.box(TIMBER, Vector3(0.2, 0.02, 0.34), KitMesh.xf(Vector3(0, 0.165, -0.09)), 0.005)
	b.box("paint:#2f5f86", Vector3(0.13, 0.09, 0.12), KitMesh.xf(Vector3(0, 0.215, -0.17)), 0.012)
	b.box(CREAM, Vector3(0.16, 0.018, 0.15), KitMesh.xf(Vector3(0, 0.268, -0.17)), 0.006)
	b.cyl("soft:rope", 0.026, 0.05, KitMesh.xf(Vector3(0, 0.277, -0.17)), 0.008, 8)  # a cork for a funnel
	b.box(TIMBER_DARK, Vector3(0.012, 0.1, 0.09), KitMesh.xf(Vector3(0, 0.06, -0.43), Vector3(8, 0, 0)), 0.003)
	# The mast is a wooden spoon's handle, the sail a dish towel.
	var foot := Vector3(0, 0.16, 0.05)
	b.rod(TIMBER, foot, foot + Vector3(0, 0.66, 0), 0.013, 7)
	b.rod(TIMBER, foot + Vector3(0, 0.1, 0.0), foot + Vector3(0.05, 0.1, -0.4), 0.009, 6)
	for s: int in 5:
		b.add("soft:cloth" if s % 2 == 0 else "soft:cloth_blue", _sheet(4, 2, func(u: float, v: float) -> Vector3:
			var h: float = (s + v) / 5.0
			var back: float = u * (1.0 - h)
			return foot + Vector3(0.05 * back + 0.07 * sin(PI * u) * (1.0 - h), 0.11 + 0.52 * h, -0.4 * back)))
	b.tube("soft:rope", PackedVector3Array([foot + Vector3(0, 0.64, 0), Vector3(0, 0.23, 0.4)]), 0.004, 4, 0.0)
	b.box(RED, Vector3(0.004, 0.05, 0.11), KitMesh.xf(foot + Vector3(0, 0.63, -0.06)), 0.001)
	# Pim's letter, rolled up in the bow.
	b.rod("soft:paper", Vector3(-0.07, 0.2, 0.22), Vector3(0.07, 0.2, 0.24), 0.022, 9)
	b.rod(RED, Vector3(-0.008, 0.2, 0.23), Vector3(0.008, 0.2, 0.2302), 0.024, 9)
	_done(root, b)
	return root


## Two rubber boots, and both are left ones.
static func boots() -> Node3D:
	var root := Node3D.new()
	for k: int in 2:
		var boot := MeshInstance3D.new()
		boot.name = "Boot%d" % k
		boot.mesh = AssetLib.model_part("rubber_boots", "rubber_boots_dirty_l" if k == 0 else "rubber_boots_l")
		boot.visibility_range_end = FAR_M
		boot.transform = boot_xf(k, false)
		root.add_child(boot)
	return root


## Standing side by side, or stuck in the sand up to the shaft.
static func boot_xf(k: int, stuck: bool) -> Transform3D:
	var size := Basis().scaled(Vector3.ONE * 1.5)
	if stuck:
		return Transform3D(Basis.from_euler(Vector3([-0.5, 0.35][k], [0.2, 1.9][k], [0.35, -0.3][k])) * size, Vector3([-0.17, 0.2][k], [-0.24, -0.29][k], [0.02, -0.08][k]))
	return Transform3D(Basis(Vector3.UP, [0.1, -0.04][k]) * size, Vector3([-0.1, 0.1][k], 0.03, 0))


## A tin cup upside down, and who lives in it.
static func cup() -> Node3D:
	var root := Node3D.new()
	var who: Node3D = crab()
	who.name = "Crab"
	root.add_child(who)
	var tin := Node3D.new()
	tin.name = "Cup"
	tin.transform = cup_xf(true)
	root.add_child(tin)
	var b := KitMesh.Builder.new(6220, {}, "restored")
	b.add("soft:enamel", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.12, 0, 0), Vector3(0.135, 0.014, 0), Vector3(0.142, 0.25, 0), Vector3(0.136, 0.25, 0), Vector3(0.128, 0.02, 0), Vector3(0, 0.015, 0)]), 22))
	b.add("soft:enamel_rim", KitMesh.lathe(PackedVector3Array([Vector3(0.134, 0.244, 0), Vector3(0.148, 0.246, 0), Vector3(0.149, 0.256, 0), Vector3(0.134, 0.257, 0)]), 22))
	b.tube("soft:enamel", PackedVector3Array([Vector3(0.138, 0.2, 0), Vector3(0.21, 0.2, 0), Vector3(0.225, 0.14, 0), Vector3(0.2, 0.08, 0), Vector3(0.136, 0.06, 0)]), 0.012, 7, 0.6)
	b.add("soft:ink", KitMesh.pebble(1), KitMesh.xf(Vector3(-0.125, 0.09, 0.06), Vector3(0, 0, 90)) * Transform3D(Basis().scaled(Vector3(0.022, 0.006, 0.018))))  # chipped
	_done(tin, b)
	return root


## Over the crab, or set down on the sand beside it.
static func cup_xf(worn: bool) -> Transform3D:
	return KitMesh.xf(Vector3(0.0, 0.36, 0.0), Vector3(174, 0, 9)) if worn else KitMesh.xf(Vector3(0.12, 0.0, 0.42), Vector3(0, 40, 0))


## A shore crab as wide as a cup. Its legs are the children Legs0 (left) and Legs1.
static func crab() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(6230, {}, "restored")
	# The shell: broad, flat, its front edge toothed.
	b.add("soft:crab", _sheet(28, 8, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		var front: float = maxf(-sin(a), 0.0)
		var r: float = v * (1.0 + 0.035 * front * sin(a * 16.0))
		return Vector3(cos(a) * r * (0.17 + 0.02 * front), 0.1 + 0.06 * sqrt(maxf(1.0 - v * v, 0.0)) + 0.006 * sin(cos(a) * r * 9.0) * cos(sin(a) * r * 8.0), sin(a) * r * 0.12)))
	b.add("soft:crab_pale", _sheet(20, 4, func(u: float, v: float) -> Vector3:
		var a: float = u * TAU
		return Vector3(cos(a) * v * 0.17, 0.1 - 0.04 * sqrt(maxf(1.0 - v * v, 0.0)), sin(a) * v * 0.12)))
	for s: float in [-1.0, 1.0]:
		b.rod("soft:crab_dark", Vector3(s * 0.045, 0.12, -0.11), Vector3(s * 0.05, 0.165, -0.125), 0.008, 6)
		b.add("soft:eye", KitMesh.pebble(1), Transform3D(Basis().scaled(Vector3.ONE * 0.016), Vector3(s * 0.05, 0.16, -0.126)))
		# A claw: arm, hand, two fingers.
		var elbow := Vector3(s * 0.21, 0.1, -0.11)
		var hand := Vector3(s * 0.16, 0.1, -0.21)
		b.rod("soft:crab", Vector3(s * 0.13, 0.1, -0.07), elbow, 0.022, 7)
		b.add("soft:crab", KitMesh.pebble(2), KitMesh.xf(hand + Vector3(0, -0.02, 0.01), Vector3(0, s * 25.0, 0)) * Transform3D(Basis().scaled(Vector3(0.042, 0.065, 0.062))))
		b.rod("soft:crab", elbow, hand, 0.02, 7)
		for q: float in [-1.0, 1.0]:
			b.tube("soft:crab_pale", PackedVector3Array([hand + Vector3(q * 0.018, 0, -0.045), hand + Vector3(q * 0.032 - s * 0.01, 0, -0.085), hand + Vector3(q * 0.006 - s * 0.02, 0, -0.118)]), 0.0105, 5, 0.5)
	_done(root, b)
	for side: int in 2:
		var s: float = -1.0 if side == 0 else 1.0
		var legs := Node3D.new()
		legs.name = "Legs%d" % side
		root.add_child(legs)
		var l := KitMesh.Builder.new(6231 + side, {}, "restored")
		for k: int in 4:
			var z: float = -0.05 + 0.045 * k
			var out: float = -0.35 + 0.33 * k
			var hip := Vector3(s * 0.14, 0.1, z)
			var knee: Vector3 = hip + Vector3(s * 0.11, 0.06, out * 0.09)
			var shin: Vector3 = knee + Vector3(s * 0.08, -0.08, out * 0.08)
			l.rod("soft:crab", hip, knee, 0.016, 6)
			l.rod("soft:crab_dark", knee, shin, 0.012, 6)
			l.tube("soft:crab_pale", PackedVector3Array([shin, shin + Vector3(s * 0.02, -0.085, out * 0.03)]), 0.007, 5, 0.0)
		_done(legs, l)
	return root


## Ruth's log book: a packet of oilskin tied with string; unwrapped it lies open on its cloth.
static func log_book() -> Node3D:
	var root := Node3D.new()
	var shut := Node3D.new()
	shut.name = "Shut"
	root.add_child(shut)
	var b := KitMesh.Builder.new(6240, {}, "restored")
	b.box("soft:oilskin", Vector3(0.44, 0.13, 0.34), KitMesh.xf(Vector3(0, 0.08, 0)), 0.045, 3)
	for s: float in [-1.0, 1.0]:  # the folded ends
		b.box("soft:oilskin", Vector3(0.02, 0.1, 0.2), KitMesh.xf(Vector3(s * 0.222, 0.085, 0), Vector3(0, 0, s * 9.0)), 0.008)
		b.box("soft:oilskin", Vector3(0.18, 0.02, 0.32), KitMesh.xf(Vector3(s * 0.1, 0.147, 0), Vector3(0, s * 3.0, s * 2.0)), 0.009)
	for e: Array in [[Vector3(0.464, 0.156, 0.03), 0.0], [Vector3(0.36, 0.156, 0.03), 90.0]]:
		var half: float = (e[0] as Vector3).x * 0.5
		var ring := PackedVector3Array([Vector3(-half, 0.01, 0), Vector3(-half, 0.15, 0), Vector3(-half + 0.03, 0.166, 0), Vector3(half - 0.03, 0.166, 0), Vector3(half, 0.15, 0), Vector3(half, 0.01, 0)])
		b.tube("soft:rope", KitMesh.xf(Vector3.ZERO, Vector3(0, e[1], 0)) * ring, 0.009, 6, 0.3)
	for s: float in [-1.0, 1.0]:
		b.tube("soft:rope", PackedVector3Array([Vector3(0, 0.17, 0), Vector3(s * 0.05, 0.2, 0.03), Vector3(s * 0.09, 0.175, 0.05), Vector3(s * 0.03, 0.17, 0.01)]), 0.007, 5, 0.6)
	_done(shut, b)
	var open := Node3D.new()
	open.name = "Open"
	open.visible = false
	root.add_child(open)
	var o := KitMesh.Builder.new(6241, {}, "restored")
	o.add("soft:oilskin", _sheet(14, 14, func(u: float, v: float) -> Vector3:
		var p := Vector2(u - 0.5, v - 0.5)
		return Vector3(p.x * 0.82, 0.015 + 0.012 * sin(u * 13.0) * sin(v * 11.0) + 0.55 * pow(maxf(p.length() - 0.42, 0.0), 1.4), p.y * 0.66)))
	for s: float in [-1.0, 1.0]:
		o.box("soft:cover", Vector3(0.25, 0.014, 0.33), KitMesh.xf(Vector3(s * 0.125, 0.045, 0), Vector3(0, 0, s * 4.0)), 0.004)
		o.add("soft:paper", _sheet(8, 1, func(u: float, v: float) -> Vector3:
			return Vector3(s * (0.004 + 0.23 * u), 0.054 + 0.045 * sin(PI * minf(u * 0.8 + 0.14, 1.0)), (v - 0.5) * 0.3)))
		for k: int in 9:
			var short: float = 0.62 if k % 4 == 3 else 1.0
			o.add("soft:ink", _sheet(6, 1, func(u: float, v: float) -> Vector3:
				var w: float = 0.12 + 0.72 * (u if s > 0.0 else 1.0 - u) * short
				if s < 0.0:
					w = 0.88 - 0.72 * u * short
				return Vector3(s * (0.004 + 0.23 * w), 0.0555 + 0.045 * sin(PI * minf(w * 0.8 + 0.14, 1.0)), -0.115 + 0.028 * k + (v - 0.5) * 0.0055)))
	o.box("soft:brass", Vector3(0.03, 0.008, 0.02), KitMesh.xf(Vector3(0, 0.07, -0.155)), 0.002)
	_done(open, o)
	return root


## Ruth's storm lantern: a red tank, a glass between wire guards, a brass burner and a tall handle.
static func lantern(lit: float = 0.0) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(6250, {}, "repaired")
	b.add(RED, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.112, 0, 0), Vector3(0.124, 0.012, 0.5), Vector3(0.124, 0.06, 0), Vector3(0.108, 0.082, 0.3), Vector3(0.06, 0.098, 0), Vector3(0, 0.1, 0)]), 26))
	b.cyl("soft:brass", 0.022, 0.018, KitMesh.xf(Vector3(0.075, 0.09, 0.03)), 0.004, 10)  # the filler cap
	b.add("soft:brass", KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0.095, 0), Vector3(0.058, 0.1, 0), Vector3(0.058, 0.122, 0.4), Vector3(0.074, 0.13, 0), Vector3(0.074, 0.138, 0), Vector3(0.02, 0.152, 0), Vector3(0, 0.152, 0)]), 20))
	b.rod("soft:brass", Vector3(0.05, 0.115, 0), Vector3(0.115, 0.115, 0), 0.004, 5)  # the wick's wheel
	b.cyl("soft:brass", 0.015, 0.007, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(0.112, 0.115, 0)), 0.002, 10)
	b.add(RED, KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0.3, 0), Vector3(0.1, 0.302, 0.6), Vector3(0.096, 0.316, 0), Vector3(0.062, 0.334, 0), Vector3(0.058, 0.372, 0.3), Vector3(0.074, 0.378, 0.5), Vector3(0.05, 0.404, 0), Vector3(0, 0.412, 0)]), 24))
	for s: float in [-1.0, 1.0]:
		b.tube(RED, PackedVector3Array([Vector3(s * 0.108, 0.05, 0), Vector3(s * 0.142, 0.085, 0), Vector3(s * 0.142, 0.31, 0), Vector3(s * 0.115, 0.358, 0), Vector3(s * 0.058, 0.36, 0)]), 0.0125, 8, 0.35)
	for y: float in [0.185, 0.25]:
		var ring := PackedVector3Array()
		for k: int in 21:
			ring.append(Vector3(cos(TAU * k / 20.0) * 0.097, y, sin(TAU * k / 20.0) * 0.097))
		b.tube("dark_steel", ring, 0.0035, 5, 0.0)
	for k: int in 4:
		var a: float = TAU * (k + 0.5) / 4.0
		var side := Vector3(cos(a), 0, sin(a))
		b.tube("dark_steel", PackedVector3Array([side * 0.07 + Vector3(0, 0.135, 0), side * 0.097 + Vector3(0, 0.185, 0), side * 0.097 + Vector3(0, 0.25, 0), side * 0.082 + Vector3(0, 0.303, 0)]), 0.0035, 5, 0.3)
	var bail := PackedVector3Array()
	for k: int in 13:
		var a: float = PI * k / 12.0
		bail.append(Vector3(cos(a) * 0.146, 0.3 + sin(a) * (LANTERN_TOP - 0.3), 0))
	b.tube("dark_steel", bail, 0.006, 6, 0.0)
	_done(root, b)
	var pane := KitMesh.Builder.new(6251, {}, "restored")
	pane.add("glasshouse", KitMesh.lathe(PackedVector3Array([Vector3(0.056, 0.135, 0), Vector3(0.076, 0.165, 0), Vector3(0.084, 0.215, 0), Vector3(0.072, 0.27, 0), Vector3(0.054, 0.303, 0)]), 20))
	var glass: MeshInstance3D = _done(root, pane, 60.0)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.set_surface_override_material(0, KitMat.glasshouse("restored"))
	var flame := Node3D.new()
	flame.name = "Flame"
	flame.position = Vector3(0, 0.15, 0)
	root.add_child(flame)
	var f := KitMesh.Builder.new(6252, {}, "restored")
	f.add("soft:flame", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.018, 0.01, 0), Vector3(0.026, 0.035, 0), Vector3(0.017, 0.07, 0), Vector3(0.006, 0.1, 0), Vector3(0, 0.115, 0)]), 10))
	_done(flame, f)
	var glow: MeshInstance3D = glint()
	glow.name = "Glow"
	glow.position = Vector3(0, 0.05, 0)
	glow.visibility_range_end = 700.0
	(glow.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.78, 0.45)
	flame.add_child(glow)
	var lamp := OmniLight3D.new()
	lamp.name = "Light"
	lamp.light_color = Color(1.0, 0.7, 0.38)
	lamp.omni_range = 6.5
	lamp.shadow_enabled = false
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 60.0
	lamp.position = Vector3(0, 0.08, 0)
	flame.add_child(lamp)
	light(root, lit)
	return root


## The lantern's flame, 0 (out) to 1.
static func light(it: Node3D, amount: float) -> void:
	var flame: Node3D = it.get_node("Flame")
	flame.visible = amount > 0.01
	flame.scale = Vector3.ONE * maxf(amount, 0.01)
	(flame.get_node("Light") as OmniLight3D).light_energy = 0.9 * amount


## Half in the sand.
static func lay(it: Node3D, kind: String) -> void:
	it.transform = lying(kind)
	if kind == "boots":
		for k: int in 2:
			(it.get_node("Boot%d" % k) as Node3D).transform = boot_xf(k, true)


## As Lumi leaves it.
static func rest(it: Node3D, kind: String) -> void:
	it.transform = Transform3D(Basis(Vector3.UP, 0.4), Vector3(0, 0.05, 0))
	match kind:
		"crate": (it.get_node("Lid") as Node3D).transform = lid_xf()
		"cup":
			(it.get_node("Cup") as Node3D).transform = cup_xf(false)
			(it.get_node("Crab") as Node3D).visible = false
		"log":
			(it.get_node("Shut") as Node3D).visible = false
			(it.get_node("Open") as Node3D).visible = true


## The crate's lid leans on its side.
static func lid_xf() -> Transform3D:
	return KitMesh.xf(Vector3(0.38, 0.2, 0.04), Vector3(0, 4, -66))

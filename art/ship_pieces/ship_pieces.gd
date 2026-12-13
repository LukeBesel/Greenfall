class_name ShipPieces
extends RefCounted
## [pieces] The rocket pieces Lumi fits to the ship town by town, and the hull's condition after the
## failed first hop (ShipModel.set_look). Called from ShipModel.build() through dress(); everything
## is built from solid bevelled shapes in the shuttle's own materials (art/shaders/shuttle_*.gdshader,
## whose vertex colour carries AO / edge wear / cavity / dirt or heat), and the plates, patches and
## straps are cast onto the real hull triangles so they lie on its curve.
##   thrusters: two heavy engine nacelles on the wing roots, raw metal with factory-red housings.
##   plates:    fresh riveted plates (crane-yard grey-blue) over the patched sides and spine.
##   cell:      a power-cell canister in a cradle on the spine, one soft glow window.
##   fuel:      twin drop tanks under the wings with orange hazard bands.
##   chart:     a guidance dome and a mast with a small dish on top behind the canopy.
##   WRECK:     sooty paint, the right wing tip bent down, canopy popped, gear folded under, a panel
##              hanging off, a thin smoke wisp from the engines.
##   PATCHED:   the same Mk I made flyable: mismatched riveted repair plates, tape, ratchet straps.
## Preview and the all-combination check: tools/ship_pieces_lineup.tscn.

const RED := Color(0.56, 0.12, 0.09)
const FRESH := Color(0.62, 0.68, 0.71)
const HAZARD := Color(0.95, 0.44, 0.08)
const PRIMER := Color(0.5, 0.27, 0.19)
const TAPE := Color(0.55, 0.55, 0.52)
const STRAP := Color(0.78, 0.6, 0.16)
const SOOT := Color(0.05, 0.045, 0.04)
## Materials on the metal shader, whose vertex alpha is heat rather than dirt.
const METAL_KEYS: Array[String] = ["steel", "raw", "thruster"]

static var _tri_cache: Dictionary = {}   # key -> PackedVector3Array (ship space)
static var _grid_cache: Dictionary = {}  # key -> {cells, tris, axis}
static var _mesh_cache: Dictionary = {}  # key -> Mesh
static var _dome: Array = []             # unit rivet head [verts, normals]


# --- entry -------------------------------------------------------------------------------------

static func dress(s: ShipModel) -> void:
	_add_mats(s)
	if s.condition == ShipModel.COND_WRECK:
		_wreck(s)
	elif s.condition == ShipModel.COND_PATCHED:
		_patched(s)
	if s.pieces.is_empty():
		return
	var holder := Node3D.new()
	holder.name = "Pieces"
	s.add_child(holder)
	for id: String in ShipModel.PIECES:
		if not (id in s.pieces):
			continue
		var k := Kit.new(s)
		match id:
			"thrusters": _thrusters(s, k)
			"plates": _plates(s, k)
			"cell": _cell(s, k)
			"fuel": _fuel(s, k)
			"chart": _chart(s, k)
		var n: Node3D = k.finish(holder, id)
		s._piece_nodes[id] = n


static func _add_mats(s: ShipModel) -> void:
	var m: Dictionary = s._mats
	var wear: float = 0.55
	m["red"] = s._paint(RED, 0.5, wear, 0.8)
	(m["red"] as ShaderMaterial).set_shader_parameter("clearcoat_amt", 0.15)
	m["fresh"] = s._paint(FRESH, 0.4, 0.25, 0.25)
	(m["fresh"] as ShaderMaterial).set_shader_parameter("clearcoat_amt", 0.35)
	(m["fresh"] as ShaderMaterial).set_shader_parameter("primer_color", Color(0.36, 0.4, 0.42))
	m["hazard"] = s._paint(HAZARD, 0.5, 0.6, 0.8)
	m["primer"] = s._paint(PRIMER, 0.75, 0.4, 0.9)
	(m["primer"] as ShaderMaterial).set_shader_parameter("clearcoat_amt", 0.0)
	(m["primer"] as ShaderMaterial).set_shader_parameter("primer_color", Color(0.42, 0.24, 0.16))
	m["tape"] = s._paint(TAPE, 0.6, 0.0, 0.7)
	(m["tape"] as ShaderMaterial).set_shader_parameter("clearcoat_amt", 0.0)
	(m["tape"] as ShaderMaterial).set_shader_parameter("metallic", 0.3)
	m["strap"] = s._paint(STRAP, 0.85, 0.0, 1.0)
	(m["strap"] as ShaderMaterial).set_shader_parameter("clearcoat_amt", 0.0)
	var raw := ShaderMaterial.new()  # bare plate stock: a little warmer and duller than the ship's steel
	raw.shader = ShipModel.METAL
	raw.set_shader_parameter("metal_color", Color(0.5, 0.49, 0.47))
	raw.set_shader_parameter("roughness", 0.55)
	m["raw"] = raw
	var smoked := StandardMaterial3D.new()
	smoked.albedo_color = Color(0.07, 0.1, 0.11, 0.78)
	smoked.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoked.roughness = 0.08
	smoked.metallic = 0.5
	smoked.metallic_specular = 0.9
	m["smoked"] = smoked
	m["cellglow"] = s._glow(s._glow_col, 1.3)


# --- conditions --------------------------------------------------------------------------------

static func _wreck(s: ShipModel) -> void:
	# Soot and scorching over everything painted; the metal goes dull and dark.
	for key: String in ["paint", "panel", "accent", "patch", "red", "fresh", "hazard"]:
		var pm: ShaderMaterial = s._mats.get(key)
		if pm == null:
			continue
		var c: Color = pm.get_shader_parameter("paint_color")
		pm.set_shader_parameter("paint_color", c.darkened(0.38))
		pm.set_shader_parameter("grime", 1.5)
		pm.set_shader_parameter("grime_color", SOOT)
		pm.set_shader_parameter("edge_wear", 1.0)
		pm.set_shader_parameter("clearcoat_amt", 0.0)
	s._steel.set_shader_parameter("metal_color", Color(0.36, 0.35, 0.35))
	s._steel.set_shader_parameter("roughness", 0.6)
	var glass: StandardMaterial3D = s._mats["glass"]
	glass.albedo_color = Color(0.22, 0.24, 0.23, 0.72)
	glass.roughness = 0.45
	(s._mats["glow"] as StandardMaterial3D).set_meta("base", 0.15)  # the line lights are dead
	# The right wing tip bent down (and everything standing on it).
	_bend_tips(s)
	# Canopy popped off its latch and skewed on the hinge.
	s._canopy_bias = Vector3(-0.42, 0.06, 0.16)
	# Gear folded under the hull by the impact: one side right up, the other half.
	for leg: Node3D in s._legs:
		var full: float = float(leg.get_meta("angle", 1.45))
		var x: float = leg.position.x
		s._leg_bias[leg] = full * (0.9 if x < -0.1 else (0.55 if x > 0.1 else 0.8))
	# A side panel torn loose and hanging by a corner, the dark bay behind it, a cable out of it.
	var k := Kit.new(s)
	var hole: Dictionary = _side_box(s, -1.0, -0.62, 1.48, 0.32, 0.2)
	k.plate(hole, "dark", 0.002, 0.004, 0.0)
	for i: int in 3:
		var hz: float = -0.62 + (float(i) - 1.0) * 0.2
		var hp: Dictionary = _cast_side(s, -1.0, 1.48, hz)
		if not hp.is_empty():
			k.box(Vector3(0.025, 0.36, 0.025), "steel", hp["p"] + (hp["n"] as Vector3) * 0.006, _basis_n(hp["n"]), 0.006)
	var panel_kit := Kit.new(s)
	var pnl: Dictionary = _side_box(s, -1.0, -0.62, 1.48, 0.33, 0.21)
	panel_kit.plate(pnl, "paint", 0.006, 0.012, 0.025)
	# Hinged at its top-front corner: swing it down and out.
	var ch: Dictionary = _cast_side(s, -1.0, 1.48 + 0.21, -0.62 + 0.33)
	var corner: Vector3 = ch["p"] if not ch.is_empty() else Vector3(-0.95, 1.69, -0.29)
	var hang: Node3D = panel_kit.finish(s, "HangingPanel", corner)
	hang.basis = Basis(Vector3(0, 0, 1), -0.55) * Basis(Vector3(1, 0, 0), -0.6)
	var cab: Dictionary = _cast_side(s, -1.0, 1.4, -0.5)
	if not cab.is_empty():
		var a: Vector3 = cab["p"]
		k.tube([a, a + Vector3(-0.12, -0.12, 0.05), a + Vector3(-0.16, -0.38, 0.12)], 0.014, "dark")
	k.finish(s, "WreckBits")
	_smoke(s)


static func _patched(s: ShipModel) -> void:
	var k := Kit.new(s)
	var f: float = s._front
	# Mismatched riveted repair plates: another craft's teal, red primer, bare stock.
	k.plate(_side_box(s, -1.0, -0.6, 1.5, 0.36, 0.25), "patch", 0.008, 0.01, 0.05)
	k.plate(_side_box(s, 1.0, -1.15, 1.62, 0.28, 0.2, 0.12), "primer", 0.008, 0.01, 0.05)
	k.plate(_side_box(s, 1.0, 0.15, 1.42, 0.22, 0.17, -0.08), "raw", 0.008, 0.008, 0.05)
	k.plate(_side_box(s, -1.0, 0.25 + f, 1.62, 0.2, 0.15, 0.1), "raw", 0.008, 0.008, 0.05)
	k.plate(_top_box(s, 0.0, -1.0, 0.3, 0.3, 0.06), "primer", 0.008, 0.01, 0.05)
	# The bent wing tip cut off and replaced by a primer-red section, rivets along the joint.
	var tip_x: float = 2.55 if s.tier < 2 else (3.05 if s.tier < 6 else 4.7)
	k.plate(_wing_box(s, tip_x + 0.38, -1.25, 0.3, 0.55, 0.0), "primer", 0.006, 0.01, 0.055)
	# Tape over the cracks round the canopy and the nose.
	k.plate(_side_box(s, 1.0, 1.5 + f, 1.42, 0.16, 0.025, 0.5), "tape", 0.004, 0.003, 0.0)
	k.plate(_side_box(s, 1.0, 1.5 + f, 1.42, 0.16, 0.025, -0.5), "tape", 0.004, 0.003, 0.0)
	k.plate(_side_box(s, -1.0, 2.1 + f, 1.2, 0.13, 0.025, 0.3), "tape", 0.004, 0.003, 0.0)
	# Ratchet straps over the top of the hull (gone once the fresh plates are fitted).
	if not ("plates" in s.pieces):
		for z: float in [-0.25, -1.3]:
			_strap(s, k, z)
	k.finish(s, "Repairs")


static func _bend_tips(s: ShipModel) -> void:
	var names: Array[String] = ["wing", "wing_ext", "wing_big", "eng_tip"]
	var x0: float = 2.15 if s.tier < 2 else (2.7 if s.tier < 6 else 4.3)
	var piv := Vector3(x0, 1.0, 0.0)
	var bend := Basis(Vector3(0, 0, 1), -0.78) * Basis(Vector3(1, 0, 0), 0.14)
	for c: Node in s.get_children():
		if c is MeshInstance3D and str(c.name) in names:
			var mi: MeshInstance3D = c
			var key: String = "bent:%s:%.2f" % [mi.name, x0]
			if not _mesh_cache.has(key):
				_mesh_cache[key] = _bent(mi.mesh, piv, bend)
			var keep: Array[Material] = []
			for i: int in mi.mesh.get_surface_count():
				keep.append(mi.get_surface_override_material(i))
			mi.mesh = _mesh_cache[key]
			for i: int in keep.size():
				mi.set_surface_override_material(i, keep[i])
		elif c is Node3D and str(c.name).begins_with("eng_tip_bell") and (c as Node3D).position.x > x0:
			var b: Node3D = c
			b.transform = Transform3D(bend, piv) * Transform3D(Basis.IDENTITY, -piv) * b.transform


static func _bent(src: Mesh, piv: Vector3, bend: Basis) -> ArrayMesh:
	var out := ArrayMesh.new()
	for si: int in src.get_surface_count():
		var arr: Array = src.surface_get_arrays(si)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for i: int in v.size():
			if v[i].x <= piv.x:
				continue
			var w: float = clampf((v[i].x - piv.x) / 0.25, 0.0, 1.0)
			var b: Basis = Basis.IDENTITY.slerp(bend, w) if w < 1.0 else bend
			# a little crumple along the fold
			var cr: float = sin(v[i].z * 23.0) * 0.012 * (1.0 - absf(w * 2.0 - 1.0))
			v[i] = piv + b * (v[i] - piv) + Vector3(0, cr, 0)
			if nn.size() > i:
				nn[i] = (b * nn[i]).normalized()
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = nn
		arr[Mesh.ARRAY_TANGENT] = null
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(si, src.surface_get_material(si))
	return out


static func _strap(s: ShipModel, k: Kit, z: float) -> void:
	var pts: Array = []
	var nrm: Array = []
	var ctr := Vector3(0, 1.45, z)
	var steps: int = 22
	for i: int in steps + 1:
		var a: float = lerpf(0.32, PI - 0.32, float(i) / steps)
		var d := Vector3(cos(a), sin(a), 0.0)
		var h: Dictionary = _cast(s, "hull", ctr + d * 3.0, -d)
		if h.is_empty():
			continue
		pts.append(h["p"])
		nrm.append(h["n"])
	if pts.size() < 4:
		return
	k.band(pts, nrm, 0.085, 0.006, 0.008, "strap")
	# Ratchet buckle and hooks at both ends.
	for e: int in [0, pts.size() - 1]:
		var n: Vector3 = nrm[e]
		k.box(Vector3(0.09, 0.05, 0.11), "steel", (pts[e] as Vector3) + n * 0.03, _basis_n(n), 0.01)
	var mid: int = pts.size() / 3
	k.box(Vector3(0.12, 0.045, 0.1), "trim", (pts[mid] as Vector3) + (nrm[mid] as Vector3) * 0.03, _basis_n(nrm[mid]), 0.012)


static func _smoke(s: ShipModel) -> void:
	var p := CPUParticles3D.new()
	p.name = "Smoke"
	p.amount = 9
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.local_coords = false
	p.direction = Vector3(0, 1, 0)
	p.spread = 8.0
	p.initial_velocity_min = 0.12
	p.initial_velocity_max = 0.2
	p.gravity = Vector3(0.05, 0.16, 0.0)
	p.damping_min = 0.02
	p.damping_max = 0.05
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.08
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.0
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.35))
	sc.add_point(Vector2(1.0, 1.6))
	p.scale_amount_curve = sc
	var g := Gradient.new()
	g.set_color(0, Color(0.32, 0.3, 0.28, 0.0))
	g.add_point(0.12, Color(0.3, 0.28, 0.26, 0.32))
	g.add_point(0.6, Color(0.42, 0.4, 0.38, 0.16))
	g.set_color(g.get_point_count() - 1, Color(0.5, 0.48, 0.46, 0.0))
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gt := GradientTexture2D.new()
	var rg := Gradient.new()
	rg.set_color(0, Color(1, 1, 1, 1))
	rg.add_point(0.55, Color(1, 1, 1, 0.45))
	rg.set_color(rg.get_point_count() - 1, Color(1, 1, 1, 0))
	gt.gradient = rg
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 64
	gt.height = 64
	m.albedo_texture = gt
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.position = Vector3(0.31, 1.45, -3.05)
	s.add_child(p)


# --- pieces ------------------------------------------------------------------------------------

## Heavy engines: a nacelle on each wing root behind the lift fan, raw metal with red housings.
static func _thrusters(s: ShipModel, k: Kit) -> void:
	var nx: float = 1.6 if s.tier < 5 else 1.74
	var r: float = 0.25
	var z0: float = -1.45   # front of the housing
	var z1: float = -2.85   # back of the housing, where the bell starts
	var main_len: float = [0.0, 0.42, 0.42, 0.5, 0.55, 0.6, 0.65, 0.75][s.tier]
	k.origin = Vector3(0, 1.4, -2.2)
	for sx: float in [1.0, -1.0]:
		var top: Dictionary = _cast(s, "wing", Vector3(sx * nx, 4.0, (z0 + z1) * 0.5), Vector3.DOWN)
		var wy: float = (top["p"] as Vector3).y if not top.is_empty() else 1.12
		var cy: float = wy + 0.05 + r
		var c := Vector3(sx * nx, cy, 0.0)
		# Housing: a fat red can with a raw-metal intake lip and a ribbed collar at the back.
		var prof: Array = [
			[0.0, 0.0, 0.0], [r * 0.62, 0.0, 0.2], [r * 0.8, 0.02, 0.8], [r * 0.88, 0.06, 0.8], [r * 0.96, 0.16, 0.3],
			[r, 0.3, 0.0], [r, (z0 - z1) - 0.2, 0.0], [r * 0.97, (z0 - z1) - 0.06, 0.6], [r * 0.9, (z0 - z1), 0.6], [0.0, (z0 - z1), 0.0]]
		k.lathe(prof, 20, "red", Transform3D(Basis(Vector3(1, 0, 0), -PI * 0.5), c + Vector3(0, 0, z0)), 0.6)
		# Raw intake lip and the dark intake.
		k.lathe([[r * 0.6, -0.04, 0.0], [r * 0.82, -0.02, 0.9], [r * 0.86, 0.06, 0.9], [r * 0.82, 0.12, 0.0]], 20, "steel",
			Transform3D(Basis(Vector3(1, 0, 0), -PI * 0.5), c + Vector3(0, 0, z0)), 0.0)
		k.lathe([[0.0, 0.0, 0.0], [r * 0.62, 0.0, 0.0], [r * 0.62, 0.05, 0.0], [0.0, 0.05, 0.0]], 16, "dark",
			Transform3D(Basis(Vector3(1, 0, 0), -PI * 0.5), c + Vector3(0, 0, z0 - 0.0)), 0.0)
		# Seam bands: two raw steel clamp rings round the can.
		for zz: float in [z0 - 0.45, z1 + 0.32]:
			k.lathe([[r + 0.004, -0.03, 0.4], [r + 0.018, -0.02, 0.9], [r + 0.018, 0.02, 0.9], [r + 0.004, 0.03, 0.4]], 20, "steel",
				Transform3D(Basis(Vector3(1, 0, 0), -PI * 0.5), c + Vector3(0, 0, zz)), 0.0)
		# The bell: raw metal, heat stained toward the lip.
		var bl: float = 0.5
		var bell: Array = [[r * 0.55, 0.0, 0.3], [r * 0.6, 0.06, 0.0], [r * 0.72, 0.22, 0.0], [r * 0.9, 0.38, 0.0], [r * 1.02, bl, 0.6], [r * 0.96, bl, 0.6], [r * 0.84, 0.38, 0.0], [r * 0.5, 0.12, 0.0]]
		k.lathe(bell, 22, "steel", Transform3D(Basis(Vector3(1, 0, 0), -PI * 0.5), c + Vector3(0, 0, z1)), 0.0, true)
		k.lathe([[0.0, 0.1, 0.0], [r * 0.5, 0.1, 0.0], [r * 0.82, 0.4, 0.0], [r * 0.92, bl - 0.01, 0.0]], 18, "thruster",
			Transform3D(Basis(Vector3(1, 0, 0), -PI * 0.5), c + Vector3(0, 0, z1)), 0.0)
		# Pylon down to the wing: a bevelled block with bolt plates.
		var ph: float = cy - wy
		k.box(Vector3(0.16, ph + 0.04, 0.9), "panel", Vector3(sx * nx, wy + ph * 0.5 - 0.01, (z0 + z1) * 0.5 - 0.05), Basis.IDENTITY, 0.025)
		k.box(Vector3(0.34, 0.03, 1.05), "steel", Vector3(sx * nx, wy + 0.01, (z0 + z1) * 0.5 - 0.05), Basis.IDENTITY, 0.01)
		# A feed pipe from the hull into the housing's flank.
		var hx: float = sx * (nx - r * 0.9)
		k.tube([Vector3(sx * 0.9, cy - 0.02, -2.35), Vector3(sx * 1.15, cy + 0.04, -2.3), Vector3(hx, cy + 0.02, -2.25)], 0.035, "steel")
		var rp := RocketPlume.new()
		rp.radius = r * 0.92
		rp.scale_len = main_len
		rp.use_light = false
		rp.rotation_degrees = Vector3(90, 0, 0)
		k.extra(rp, c + Vector3(0, 0, z1 - bl + 0.02))
		s._boosters.append(rp)


## Fresh plates from the crane yard: three on each flank and two over the spine, riveted.
static func _plates(s: ShipModel, k: Kit) -> void:
	k.origin = Vector3(0, 1.7, -0.5)
	for sx: float in [1.0, -1.0]:
		for i: int in 3:
			var zc: float = -1.22 + float(i) * 0.6
			k.plate(_side_box(s, sx, zc, 1.5, 0.285, 0.27), "fresh", 0.022, 0.014, 0.065)
	for i: int in 2:
		k.plate(_top_box(s, 0.0, -1.2 + float(i) * 0.66, 0.34, 0.31), "fresh", 0.024, 0.014, 0.065)


## A power cell lying in a cradle on the spine with one glow window.
static func _cell(s: ShipModel, k: Kit) -> void:
	var zc: float = -0.82
	var top: Dictionary = _cast(s, "hull", Vector3(0, 5.0, zc), Vector3.DOWN)
	var hy: float = (top["p"] as Vector3).y if not top.is_empty() else 2.2
	var r: float = 0.2
	var ln: float = 0.95
	var cy: float = hy + r + 0.1
	var c := Vector3(0, cy, zc)
	k.origin = c
	var along := Basis(Vector3(1, 0, 0), PI * 0.5)  # lathe +Y along ship +Z
	var h: float = ln * 0.5
	# Body: graphite can with domed steel end caps.
	k.lathe([[r * 0.98, 0.0, 0.0], [r, 0.03, 0.4], [r, ln - 0.03, 0.4], [r * 0.98, ln, 0.0]], 24, "trim",
		Transform3D(along, c + Vector3(0, 0, -h)), 0.0)
	for e: float in [-1.0, 1.0]:
		var cap: Array = [[r + 0.02, 0.0, 0.3], [r + 0.025, 0.02, 0.9], [r + 0.025, 0.09, 0.9], [r * 0.92, 0.11, 0.6], [r * 0.7, 0.15, 0.2], [r * 0.35, 0.175, 0.0], [0.0, 0.18, 0.0]]
		var b: Basis = along if e > 0.0 else Basis(Vector3(1, 0, 0), -PI * 0.5)
		k.lathe(cap, 24, "steel", Transform3D(b, c + Vector3(0, 0, e * (h - 0.06))), 0.0)
	# Window strip along the top: the glow behind three steel bars, a raw frame round it.
	var wl: float = ln * 0.5
	for sx: float in [1.0, -1.0]:
		# tipped 35 degrees up from the flank so it reads from above and from the side
		var b: Basis = Basis(Vector3(0, 0, 1), -sx * (PI * 0.5 - 0.6))
		var o: Vector3 = b * Vector3(0, r, 0)
		k.box(Vector3(0.11, 0.03, wl), "cellglow", c + o * 0.985, b, 0.01)
		k.box(Vector3(0.17, 0.024, wl + 0.07), "steel", c + o * 1.01, b, 0.008, Vector3(0.11, 0.0, wl))
		for i: int in 2:
			k.box(Vector3(0.13, 0.014, 0.016), "steel", c + o * 1.065 + Vector3(0, 0, (float(i) - 0.5) * wl * 0.5), b, 0.004)
	# Hoop clamps and the cradle saddles bolted to the spine.
	for zz: float in [-h + 0.16, h - 0.16]:
		k.lathe([[r + 0.004, -0.03, 0.3], [r + 0.02, -0.022, 0.9], [r + 0.02, 0.022, 0.9], [r + 0.004, 0.03, 0.3]], 24, "steel",
			Transform3D(along, c + Vector3(0, 0, zz)), 0.0)
		var sh: Dictionary = _cast(s, "hull", Vector3(0, 5.0, zc + zz), Vector3.DOWN)
		var sy: float = (sh["p"] as Vector3).y if not sh.is_empty() else hy
		var bh: float = cy - sy
		k.box(Vector3(0.36, bh, 0.08), "panel", Vector3(0, sy + bh * 0.5 - 0.02, zc + zz), Basis.IDENTITY, 0.015)
	# A fat lead into the hull from the rear cap.
	k.tube([c + Vector3(0.08, 0.0, -h - 0.12), c + Vector3(0.14, -0.12, -h - 0.24), Vector3(0.16, hy + 0.01, zc - h - 0.3)], 0.025, "dark")


## Twin fuel tanks saddled on the wings outboard of the lift fans, orange hazard bands.
static func _fuel(s: ShipModel, k: Kit) -> void:
	var tx: float = 2.6 if s.tier < 6 else 3.5
	var r: float = 0.2
	var ln: float = 1.55
	var zc: float = -1.3
	k.origin = Vector3(0, 1.4, zc)
	var along := Basis(Vector3(1, 0, 0), PI * 0.5)
	for sx: float in [1.0, -1.0]:
		var wys: Array[float] = []
		for e: float in [-1.0, 1.0]:
			var top: Dictionary = _cast(s, "wing", Vector3(sx * tx, 4.0, zc + e * 0.45), Vector3.DOWN)
			wys.append((top["p"] as Vector3).y if not top.is_empty() else 1.1)
		var cy: float = maxf(wys[0], wys[1]) + 0.09 + r
		var c := Vector3(sx * tx, cy, zc)
		var h: float = ln * 0.5
		# Tank: rounded nose, straight body, rounded tail; panel grey.
		var prof: Array = [[0.0, 0.0, 0.0], [r * 0.45, 0.012, 0.0], [r * 0.75, 0.05, 0.0], [r * 0.93, 0.12, 0.2], [r, 0.22, 0.0],
			[r, ln - 0.2, 0.0], [r * 0.93, ln - 0.11, 0.2], [r * 0.72, ln - 0.04, 0.0], [r * 0.4, ln - 0.01, 0.0], [0.0, ln, 0.0]]
		k.lathe(prof, 22, "panel", Transform3D(Basis(Vector3(1, 0, 0), -PI * 0.5), c + Vector3(0, 0, h)), 0.5)
		# Hazard bands near each end and a raw weld seam in the middle.
		for zz: float in [h - 0.4, -h + 0.4]:
			k.lathe([[r + 0.002, -0.07, 0.2], [r + 0.008, -0.064, 0.6], [r + 0.008, 0.064, 0.6], [r + 0.002, 0.07, 0.2]], 22, "hazard",
				Transform3D(along, c + Vector3(0, 0, zz)), 0.5)
		k.lathe([[r + 0.001, -0.012, 0.2], [r + 0.006, 0.0, 0.8], [r + 0.001, 0.012, 0.2]], 22, "steel",
			Transform3D(along, c + Vector3(0, 0, 0.0)), 0.0)
		# Filler cap on top.
		k.lathe([[0.0, 0.0, 0.0], [0.05, 0.0, 0.3], [0.05, 0.035, 0.9], [0.034, 0.045, 0.4], [0.0, 0.045, 0.0]], 10, "steel",
			Transform3D(Basis.IDENTITY, c + Vector3(0, r - 0.012, 0.3)), 0.0)
		# Saddles with strap hoops, bolted to the wing; a feed line in toward the hull.
		for i: int in 2:
			var e2: float = -1.0 if i == 0 else 1.0
			var zz2: float = zc + e2 * 0.45
			var wy: float = wys[i]
			var bh: float = cy - wy
			k.box(Vector3(0.3, bh, 0.1), "trim", Vector3(sx * tx, wy + bh * 0.5 - 0.01, zz2), Basis.IDENTITY, 0.015)
			k.lathe([[r + 0.003, -0.025, 0.3], [r + 0.016, -0.018, 0.9], [r + 0.016, 0.018, 0.9], [r + 0.003, 0.025, 0.3]], 22, "steel",
				Transform3D(along, Vector3(sx * tx, cy, zz2)), 0.0)
		var fz: float = zc - h + 0.25
		var fwy: float = wys[0]
		k.tube([c + Vector3(-sx * r * 0.8, -r * 0.4, -h + 0.25), Vector3(sx * (tx - r - 0.1), fwy + 0.05, fz), Vector3(sx * 2.05, fwy + 0.05, fz)], 0.022, "steel")


## Guidance gear behind the canopy: a smoked dome on a plinth, a mast with a small dish.
static func _chart(s: ShipModel, k: Kit) -> void:
	var zc: float = 0.5 + s._front
	if s.tier >= 7:
		zc = 2.42 + 0.0  # ahead of the seed vault, just behind the shifted canopy
	var top: Dictionary = _cast(s, "hull", Vector3(0, 5.0, zc), Vector3.DOWN)
	var hy: float = (top["p"] as Vector3).y if not top.is_empty() else 2.2
	var base := Vector3(0, hy, zc)
	k.origin = base + Vector3(0, 0.2, 0)
	# Plinth: two bevelled steps, panel grey with a raw-metal trim.
	k.box(Vector3(0.46, 0.1, 0.56), "panel", base + Vector3(0, 0.03, 0), Basis.IDENTITY, 0.03)
	k.box(Vector3(0.36, 0.05, 0.42), "trim", base + Vector3(0, 0.1, 0.02), Basis.IDENTITY, 0.015)
	# Dome: steel ring and smoked glass, a dark sensor head inside.
	var dc: Vector3 = base + Vector3(0, 0.12, 0.06)
	k.lathe([[0.17, 0.0, 0.3], [0.175, 0.01, 0.9], [0.175, 0.04, 0.9], [0.16, 0.05, 0.3], [0.0, 0.05, 0.0]], 24, "steel", Transform3D(Basis.IDENTITY, dc), 0.0)
	var dome: Array = []
	for i: int in 7:
		var a: float = float(i) / 6.0 * PI * 0.5
		dome.append([0.15 * cos(a), 0.05 + 0.15 * sin(a), 0.0])
	k.lathe(dome, 24, "smoked", Transform3D(Basis.IDENTITY, dc), 0.0)
	k.box(Vector3(0.1, 0.07, 0.08), "trim", dc + Vector3(0, 0.1, 0.02), Basis.IDENTITY, 0.02)
	# Mast at the back of the plinth, a dish on a yoke tipped up and forward, a whip on top.
	var mb: Vector3 = base + Vector3(0.0, 0.12, -0.2)
	k.lathe([[0.03, 0.0, 0.0], [0.03, 0.5, 0.2], [0.024, 0.52, 0.5], [0.0, 0.52, 0.0]], 10, "steel", Transform3D(Basis.IDENTITY, mb), 0.0)
	k.lathe([[0.055, 0.0, 0.3], [0.055, 0.04, 0.8], [0.03, 0.06, 0.2]], 12, "trim", Transform3D(Basis.IDENTITY, mb), 0.0)
	var dish_c: Vector3 = mb + Vector3(0, 0.5, 0.02)
	var tilt := Basis(Vector3(0, 1, 0), 0.5) * Basis(Vector3(1, 0, 0), 1.05)
	var dish: Array = [[0.0, 0.0, 0.0], [0.05, 0.004, 0.0], [0.1, 0.018, 0.0], [0.14, 0.04, 0.4], [0.15, 0.055, 0.9], [0.145, 0.06, 0.9], [0.13, 0.05, 0.3], [0.09, 0.028, 0.0], [0.04, 0.012, 0.0], [0.0, 0.008, 0.0]]
	# Only the reflector and feed turn. The cradle and mast stay bolted to the plinth.
	var head := Kit.new(s)
	var mount := Transform3D(tilt.scaled(Vector3.ONE * 1.35), dish_c)
	head.lathe(dish, 22, "trim", mount, 0.4)
	head.lathe([[0.008, 0.0, 0.0], [0.008, 0.12, 0.0], [0.018, 0.13, 0.5], [0.0, 0.14, 0.0]], 8, "steel", mount, 0.0)
	s._guide_dish = head.finish(null, "Dish", dish_c)
	k.extra(s._guide_dish, dish_c)
	k.box(Vector3(0.07, 0.05, 0.05), "trim", dish_c + Vector3(0, -0.02, 0), Basis.IDENTITY, 0.01)
	k.lathe([[0.006, 0.0, 0.0], [0.004, 0.42, 0.0], [0.0, 0.43, 0.0]], 6, "trim", Transform3D(Basis.IDENTITY, mb + Vector3(0.0, 0.52, 0.0)), 0.0)
	k.lathe([[0.0, 0.0, 0.0], [0.016, 0.0, 0.0], [0.016, 0.03, 0.0], [0.0, 0.03, 0.0]], 8, "lamp", Transform3D(Basis.IDENTITY, mb + Vector3(0.0, 0.94, 0.0)), 0.0)


# --- regions on the hull -------------------------------------------------------------------------

## A box on the hull's flank (side sx = +1 / -1) centred at (y, z), cast along -x / +x. `roll` turns it in its plane.
static func _side_box(s: ShipModel, sx: float, z: float, y: float, hz: float, hy: float, roll: float = 0.0) -> Dictionary:
	var dir := Vector3(-sx, 0, 0)
	var u := Vector3(0, 0, 1).rotated(dir, roll)
	var v := Vector3(0, 1, 0).rotated(dir, roll)
	return {"s": s, "set": "hull", "c": Vector3(sx * 3.0, y, z), "dir": dir, "u": u, "v": v, "hu": hz, "hv": hy}


static func _top_box(s: ShipModel, x: float, z: float, hx: float, hz: float, roll: float = 0.0) -> Dictionary:
	var dir := Vector3.DOWN
	return {"s": s, "set": "hull", "c": Vector3(x, 5.0, z), "dir": dir, "u": Vector3(1, 0, 0).rotated(dir, roll), "v": Vector3(0, 0, 1).rotated(dir, roll), "hu": hx, "hv": hz}


static func _wing_box(s: ShipModel, x: float, z: float, hx: float, hz: float, roll: float = 0.0) -> Dictionary:
	var d: Dictionary = _top_box(s, x, z, hx, hz, roll)
	d["set"] = "wing"
	return d


static func _cast_side(s: ShipModel, sx: float, y: float, z: float) -> Dictionary:
	return _cast(s, "hull", Vector3(sx * 3.0, y, z), Vector3(-sx, 0, 0))


static func _basis_n(n: Vector3) -> Basis:
	## A basis whose +Y is n (for boxes standing on a surface).
	var y: Vector3 = n.normalized()
	var x: Vector3 = Vector3(0, 0, 1).cross(y)
	if x.length() < 0.1:
		x = Vector3(1, 0, 0)
	x = x.normalized()
	return Basis(x, y, x.cross(y))


# --- ray casting against the ship's own triangles ------------------------------------------------

static func _set_names(s: ShipModel, set_name: String) -> Array[String]:
	var want: PackedStringArray = ShipTiers.parts_for(s.tier)
	var out: Array[String] = []
	var pool: Array = ["hull_rear", "hull_front", "hull_mid"] if set_name == "hull" else ["wing", "wing_ext", "wing_big"]
	for n: String in pool:
		if n in want:
			out.append(n)
	return out


static func _tris(s: ShipModel, set_name: String) -> PackedVector3Array:
	var names: Array[String] = _set_names(s, set_name)
	var key: String = "%s@%.2f" % [",".join(names), s._front]
	if _tri_cache.has(key):
		return _tri_cache[key]
	var out := PackedVector3Array()
	for n: String in names:
		var mesh: Mesh = ShipModel._parts[n]["mesh"]
		var pos: Vector3 = ShipModel._parts[n]["pos"]
		if n in ShipModel.FRONT_PARTS:
			pos.z += s._front
		for si: int in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: Variant = arr[Mesh.ARRAY_INDEX]
			if idx == null:
				for i: int in v.size():
					out.append(v[i] + pos)
			else:
				for i: int in (idx as PackedInt32Array):
					out.append(v[i] + pos)
	_tri_cache[key] = out
	return out


const CELL: float = 0.1


static func _grid(s: ShipModel, set_name: String, axis: int) -> Dictionary:
	var names: Array[String] = _set_names(s, set_name)
	var key: String = "%s@%.2f#%d" % [",".join(names), s._front, axis]
	if _grid_cache.has(key):
		return _grid_cache[key]
	var tris: PackedVector3Array = _tris(s, set_name)
	var cells: Dictionary = {}
	var a1: int = (axis + 1) % 3
	var a2: int = (axis + 2) % 3
	for t: int in range(0, tris.size(), 3):
		var p0: Vector3 = tris[t]
		var p1: Vector3 = tris[t + 1]
		var p2: Vector3 = tris[t + 2]
		var lo1: int = floori(minf(p0[a1], minf(p1[a1], p2[a1])) / CELL)
		var hi1: int = floori(maxf(p0[a1], maxf(p1[a1], p2[a1])) / CELL)
		var lo2: int = floori(minf(p0[a2], minf(p1[a2], p2[a2])) / CELL)
		var hi2: int = floori(maxf(p0[a2], maxf(p1[a2], p2[a2])) / CELL)
		for i: int in range(lo1, hi1 + 1):
			for j: int in range(lo2, hi2 + 1):
				var ck := Vector2i(i, j)
				if not cells.has(ck):
					cells[ck] = PackedInt32Array()
				var arr: PackedInt32Array = cells[ck]
				arr.append(t)
				cells[ck] = arr
	var g: Dictionary = {"cells": cells, "tris": tris, "a1": a1, "a2": a2}
	_grid_cache[key] = g
	return g


## First hit of a ray on a triangle set: {p, n} (n faces back along the ray), or {} on a miss.
static func _cast(s: ShipModel, set_name: String, from: Vector3, dir: Vector3) -> Dictionary:
	var axis: int = -1
	for a: int in 3:
		if absf(dir[a]) > 0.999:
			axis = a
	var tris: PackedVector3Array
	var cand: PackedInt32Array
	if axis >= 0:
		var g: Dictionary = _grid(s, set_name, axis)
		tris = g["tris"]
		var ck := Vector2i(floori(from[int(g["a1"])] / CELL), floori(from[int(g["a2"])] / CELL))
		cand = (g["cells"] as Dictionary).get(ck, PackedInt32Array())
	else:
		# Off-axis rays (straps) only run in the XY plane: test the triangles crossing this z.
		tris = _tris(s, set_name)
		var zkey: String = "z:%s@%.2f:%.2f" % [set_name, s._front, from.z]
		if not _mesh_cache.has(zkey):
			var sel := PackedInt32Array()
			for t: int in range(0, tris.size(), 3):
				var zl: float = minf(tris[t].z, minf(tris[t + 1].z, tris[t + 2].z))
				var zh: float = maxf(tris[t].z, maxf(tris[t + 1].z, tris[t + 2].z))
				if zl <= from.z and zh >= from.z:
					sel.append(t)
			_mesh_cache[zkey] = sel
		cand = _mesh_cache[zkey]
	var best: float = INF
	var out: Dictionary = {}
	for t: int in cand:
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, dir, tris[t], tris[t + 1], tris[t + 2])
		if hit == null:
			continue
		var d: float = (hit as Vector3 - from).dot(dir)
		if d < best:
			best = d
			var n: Vector3 = (tris[t + 1] - tris[t]).cross(tris[t + 2] - tris[t]).normalized()
			if n.dot(dir) > 0.0:
				n = -n
			out = {"p": hit, "n": n}
	return out


# --- mesh kit --------------------------------------------------------------------------------------

## Collects shapes per material and makes one MeshInstance3D per material under a Node3D.
class Kit:
	var ship: ShipModel
	var origin: Vector3 = Vector3.ZERO
	var _parts: Dictionary = {}   # material key -> Array of ProcMesh parts
	var _extras: Array = []        # [Node3D, ship-space position]

	func _init(s: ShipModel) -> void:
		ship = s

	func add(mat: String, mesh: Mesh, xf: Transform3D = Transform3D.IDENTITY) -> void:
		if not _parts.has(mat):
			_parts[mat] = []
		(_parts[mat] as Array).append({"mesh": mesh, "xform": xf, "keep_colors": true})

	func extra(n: Node3D, pos: Vector3) -> void:
		_extras.append([n, pos])

	## Bevelled box (size, material, centre, basis, bevel). `hole` (x, _, z) leaves a frame: four bars.
	func box(size: Vector3, mat: String, pos: Vector3, b: Basis, bevel: float, hole: Vector3 = Vector3.ZERO) -> void:
		if hole != Vector3.ZERO:
			var wx: float = (size.x - hole.x) * 0.5
			var wz: float = (size.z - hole.z) * 0.5
			for sx: float in [-1.0, 1.0]:
				box(Vector3(wx, size.y, size.z), mat, pos + b * Vector3(sx * (hole.x + wx) * 0.5, 0, 0), b, bevel)
				box(Vector3(hole.x, size.y, wz), mat, pos + b * Vector3(0, 0, sx * (hole.z + wz) * 0.5), b, bevel)
			return
		var metal: bool = mat in ShipPieces.METAL_KEYS
		var key: String = "box:%.3f,%.3f,%.3f,%.3f,%s" % [size.x, size.y, size.z, bevel, metal]
		if not ShipPieces._mesh_cache.has(key):
			ShipPieces._mesh_cache[key] = ShipPieces._recolor_box(ProcMesh.rounded_box(size, bevel, 2), metal)
		add(mat, ShipPieces._mesh_cache[key], Transform3D(b, pos))

	## Surface of revolution about +Y: profile rows [r, y, edge]. `dirt` 0..1 (paint) or heat (metal).
	func lathe(prof: Array, segs: int, mat: String, xf: Transform3D, dirt: float, heat_ramp: bool = false) -> void:
		add(mat, ShipPieces._lathe(prof, segs, dirt, heat_ramp), xf)

	## A round tube through points.
	func tube(pts: Array, r: float, mat: String) -> void:
		for i: int in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var d: Vector3 = b - a
			var y: Vector3 = d.normalized()
			var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
			var bs := Basis(x, y, x.cross(y) * -1.0)
			if bs.determinant() < 0.0:
				bs = Basis(-x, y, x.cross(y) * -1.0)
			var ext: float = r * 0.9 if i < pts.size() - 2 else 0.0
			add(mat, ShipPieces._lathe([[0.0, 0.0, 0.0], [r, 0.0, 0.0], [r, d.length() + ext, 0.0], [0.0, d.length() + ext, 0.0]], 8, 0.4, false), Transform3D(bs, a))

	## A plate cast on the hull (region from ShipPieces._side_box/_top_box): lift above the surface,
	## thickness, rivet inset (0 = none).
	func plate(r: Dictionary, mat: String, lift: float, th: float, rivets: float) -> void:
		var res: Array = ShipPieces._plate_mesh(r, lift, th, rivets)
		if res.is_empty():
			return
		add(mat, res[0])
		if res[1] != null:
			add("steel" if mat != "raw" else "raw", res[1])

	## A flat band laid through surface points (straps).
	func band(pts: Array, nrm: Array, w: float, lift: float, th: float, mat: String) -> void:
		add(mat, ShipPieces._band(pts, nrm, w, lift, th))

	func finish(parent: Node3D, name: String, at: Variant = null) -> Node3D:
		var n := Node3D.new()
		n.name = name
		var o: Vector3 = origin if at == null else (at as Vector3)
		n.position = o
		if parent:
			parent.add_child(n)
		for mat: String in _parts:
			var parts: Array = _parts[mat]
			for p: Dictionary in parts:
				var xf: Transform3D = p["xform"]
				p["xform"] = Transform3D(xf.basis, xf.origin - o)
			var mi := MeshInstance3D.new()
			mi.name = mat
			mi.mesh = ProcMesh.merge(parts)
			mi.material_override = ship._mats.get(mat, ship._mats["panel"])
			if mat in ["cellglow", "lamp", "smoked", "tape"]:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(mi)
		for e: Array in _extras:
			var en: Node3D = e[0]
			en.position = (e[1] as Vector3) - o
			n.add_child(en)
		return n


static func _recolor_box(m: ArrayMesh, metal: bool) -> ArrayMesh:
	var arr: Array = m.surface_get_arrays(0)
	var nn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var vv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray()
	cols.resize(nn.size())
	for i: int in nn.size():
		var n: Vector3 = nn[i]
		var mx: float = maxf(absf(n.x), maxf(absf(n.y), absf(n.z)))
		var edge: float = clampf((1.0 - mx) * 3.5, 0.0, 1.0)
		# alpha: dirt on paint (more low down), heat on metal (none)
		cols[i] = Color(lerpf(0.75, 1.0, clampf(n.y * 0.5 + 0.5, 0.0, 1.0)), edge, 0.0, 0.0 if metal else clampf(0.5 - vv[i].y * 2.0, 0.1, 0.8))
	arr[Mesh.ARRAY_COLOR] = cols
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


static func _lathe(prof: Array, segs: int, dirt: float, heat_ramp: bool) -> ArrayMesh:
	var key: String = "lathe:%s:%d:%.2f:%s" % [str(prof), segs, dirt, heat_ramp]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var n: int = prof.size()
	var p2: Array[Vector2] = []
	for row: Array in prof:
		p2.append(Vector2(float(row[0]), float(row[1])))
	var ymin: float = INF
	var ymax: float = -INF
	for q: Vector2 in p2:
		ymin = minf(ymin, q.y)
		ymax = maxf(ymax, q.y)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Each profile segment is its own ring band with flat-ish normals so bevels read crisp.
	for i: int in n - 1:
		var a: Vector2 = p2[i]
		var b: Vector2 = p2[i + 1]
		var e: Vector2 = b - a
		if e.length() < 0.00001:
			continue
		var nrm2 := Vector2(e.y, -e.x).normalized()  # outward for a profile going up the outside
		var ea: float = float(prof[i][2])
		var eb: float = float(prof[i + 1][2])
		for sgi: int in segs:
			var t0: float = TAU * float(sgi) / segs
			var t1: float = TAU * float(sgi + 1) / segs
			var c0 := Vector3(cos(t0), 0, sin(t0))
			var c1 := Vector3(cos(t1), 0, sin(t1))
			var v00: Vector3 = c0 * a.x + Vector3(0, a.y, 0)
			var v01: Vector3 = c1 * a.x + Vector3(0, a.y, 0)
			var v10: Vector3 = c0 * b.x + Vector3(0, b.y, 0)
			var v11: Vector3 = c1 * b.x + Vector3(0, b.y, 0)
			var n0: Vector3 = (c0 * nrm2.x + Vector3(0, nrm2.y, 0)).normalized()
			var n1: Vector3 = (c1 * nrm2.x + Vector3(0, nrm2.y, 0)).normalized()
			var ha: float = clampf((a.y - ymin) / maxf(ymax - ymin, 0.001), 0.0, 1.0)
			var hb: float = clampf((b.y - ymin) / maxf(ymax - ymin, 0.001), 0.0, 1.0)
			var ca := Color(1.0, ea, 0.0, (ha * ha * 0.75 if heat_ramp else dirt))
			var cb := Color(1.0, eb, 0.0, (hb * hb * 0.75 if heat_ramp else dirt))
			_tri(st, [v00, v10, v11], [n0, n0, n1], [ca, cb, cb])
			_tri(st, [v00, v11, v01], [n0, n1, n1], [ca, cb, ca])
	var m: ArrayMesh = st.commit()
	_mesh_cache[key] = m
	return m


## Adds a triangle wound clockwise as seen from the side its normals face (Godot's front face).
static func _tri(st: SurfaceTool, v: Array, n: Array, c: Array) -> void:
	var face: Vector3 = ((v[1] as Vector3) - (v[0] as Vector3)).cross((v[2] as Vector3) - (v[0] as Vector3))
	var avg: Vector3 = (n[0] as Vector3) + (n[1] as Vector3) + (n[2] as Vector3)
	var order: Array = [0, 1, 2] if face.dot(avg) < 0.0 else [0, 2, 1]
	for o: int in order:
		st.set_color(c[o])
		st.set_normal(n[o])
		st.add_vertex(v[o])


## A plate cast onto the hull: [plate mesh, rivet mesh or null], or [] when it misses the hull.
static func _plate_mesh(r: Dictionary, lift: float, th: float, rivets: float) -> Array:
	var s: ShipModel = r["s"]
	var key: String = "plate:%s:%s:%s:%s:%s:%.2f:%.2f:%.3f:%.3f:%.3f:%s" % [r["set"], r["c"], r["dir"], r["u"], r["v"], r["hu"], r["hv"], lift, th, rivets, ",".join(_set_names(s, r["set"])) + str(s._front)]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var c: Vector3 = r["c"]
	var dir: Vector3 = r["dir"]
	var u: Vector3 = r["u"]
	var v: Vector3 = r["v"]
	var hu: float = r["hu"]
	var hv: float = r["hv"]
	var bev: float = minf(0.012, th * 0.9)
	var us: PackedFloat32Array = _steps(hu, bev, 0.07)
	var vs: PackedFloat32Array = _steps(hv, bev, 0.07)
	var nu: int = us.size()
	var nv: int = vs.size()
	var P: Array = []
	var N: Array = []
	var ok: int = 0
	for j: int in nv:
		for i: int in nu:
			var h: Dictionary = _cast(s, r["set"], c + u * us[i] + v * vs[j], dir)
			if h.is_empty():
				P.append(null)
				N.append(null)
			else:
				P.append(h["p"])
				N.append(h["n"])
				ok += 1
	if ok < nu * nv * 0.6:
		_mesh_cache[key] = []
		return []
	# Fill misses from the nearest hit in the row/column (by plane offset).
	for j: int in nv:
		for i: int in nu:
			if P[j * nu + i] != null:
				continue
			var best: int = -1
			var bd: int = 9999
			for jj: int in nv:
				for ii: int in nu:
					if P[jj * nu + ii] != null and absi(ii - i) + absi(jj - j) < bd:
						bd = absi(ii - i) + absi(jj - j)
						best = jj * nu + ii
			var bi: int = best % nu
			var bj: int = best / nu
			P[j * nu + i] = (P[best] as Vector3) + u * (us[i] - us[bi]) + v * (vs[j] - vs[bj])
			N[j * nu + i] = N[best]
	# Smooth normals over neighbours (the hull is faceted).
	var SN: Array = []
	for j: int in nv:
		for i: int in nu:
			var acc := Vector3.ZERO
			for dj: int in [-1, 0, 1]:
				for di: int in [-1, 0, 1]:
					var ii2: int = clampi(i + di, 0, nu - 1)
					var jj2: int = clampi(j + dj, 0, nv - 1)
					acc += N[jj2 * nu + ii2]
			SN.append(acc.normalized())
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top: Array = []
	var tn: Array = []
	var tc: Array = []
	for j: int in nv:
		for i: int in nu:
			var k: int = j * nu + i
			var border: bool = i == 0 or j == 0 or i == nu - 1 or j == nv - 1
			var n: Vector3 = SN[k]
			var out_dir: Vector3 = (u * signf(us[i]) * float(i == 0 or i == nu - 1) + v * signf(vs[j]) * float(j == 0 or j == nv - 1)).normalized()
			var d: float = lift + (th * 0.3 if border else th)
			top.append((P[k] as Vector3) + n * d)
			tn.append((n + out_dir * 0.9).normalized() if border else n)
			tc.append(Color(0.95, 0.9 if border else 0.0, 0.0, 0.25))
	for j: int in nv - 1:
		for i: int in nu - 1:
			var a: int = j * nu + i
			var b: int = a + 1
			var cc: int = a + nu + 1
			var d2: int = a + nu
			_tri(st, [top[a], top[b], top[cc]], [tn[a], tn[b], tn[cc]], [tc[a], tc[b], tc[cc]])
			_tri(st, [top[a], top[cc], top[d2]], [tn[a], tn[cc], tn[d2]], [tc[a], tc[cc], tc[d2]])
	# Skirt: from the bevelled rim down into the hull.
	var ring: Array[int] = []
	for i: int in nu:
		ring.append(i)
	for j: int in range(1, nv):
		ring.append(j * nu + nu - 1)
	for i: int in range(nu - 2, -1, -1):
		ring.append((nv - 1) * nu + i)
	for j: int in range(nv - 2, 0, -1):
		ring.append(j * nu)
	for q: int in ring.size():
		var a: int = ring[q]
		var b: int = ring[(q + 1) % ring.size()]
		var ab: Vector3 = (P[a] as Vector3) + (SN[a] as Vector3) * (lift * 0.2 - 0.004)
		var bb: Vector3 = (P[b] as Vector3) + (SN[b] as Vector3) * (lift * 0.2 - 0.004)
		var ctr: Vector3 = c + dir * 3.0
		var sideways: Vector3 = (((top[a] as Vector3) + (top[b] as Vector3)) * 0.5 - _proj_center(P, nu, nv)).normalized()
		var on: Vector3 = (sideways - (SN[a] as Vector3) * sideways.dot(SN[a])).normalized()
		var col := Color(0.6, 0.6, 0.3, 0.6)
		_tri(st, [top[a], top[b], bb], [on, on, on], [col, col, col])
		_tri(st, [top[a], bb, ab], [on, on, on], [col, col, col])
	var mesh: ArrayMesh = st.commit()
	var rmesh: ArrayMesh = null
	if rivets > 0.0:
		rmesh = _rivets(s, r, P, SN, us, vs, nu, nv, lift + th, rivets)
	var res: Array = [mesh, rmesh]
	_mesh_cache[key] = res
	return res


static func _proj_center(P: Array, nu: int, nv: int) -> Vector3:
	return P[(nv / 2) * nu + nu / 2]


## Grid steps across -h..h with a narrow bevel row at each edge.
static func _steps(h: float, bev: float, cell: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.append(-h)
	var inner: float = h - bev
	var n: int = maxi(1, ceili(inner * 2.0 / cell))
	for i: int in n + 1:
		out.append(lerpf(-inner, inner, float(i) / n))
	out.append(h)
	return out


static func _rivets(s: ShipModel, r: Dictionary, P: Array, SN: Array, us: PackedFloat32Array, vs: PackedFloat32Array, nu: int, nv: int, h: float, inset: float) -> ArrayMesh:
	if _dome.is_empty():
		var dm: SphereMesh = ProcMesh.hemisphere(0.011, 6, 2)
		var arr: Array = dm.get_mesh_arrays()
		var vv := PackedVector3Array()
		var nn := PackedVector3Array()
		var ia: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i: int in ia:
			vv.append((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)[i])
			nn.append((arr[Mesh.ARRAY_NORMAL] as PackedVector3Array)[i])
		_dome = [vv, nn]
	var hu: float = r["hu"]
	var hv: float = r["hv"]
	var spots: Array = []  # [i_float, j_float] in plate coords (metres)
	var step: float = 0.085
	for side: int in 4:
		var horiz: bool = side < 2
		var len_: float = (hu - inset) * 2.0 if horiz else (hv - inset) * 2.0
		var cnt: int = maxi(2, roundi(len_ / step) + 1)
		for q: int in cnt:
			var t: float = lerpf(-1.0, 1.0, float(q) / (cnt - 1))
			if horiz:
				spots.append(Vector2(t * (hu - inset), (hv - inset) * (1.0 if side == 0 else -1.0)))
			elif q > 0 and q < cnt - 1:
				spots.append(Vector2((hu - inset) * (1.0 if side == 2 else -1.0), t * (hv - inset)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dv: PackedVector3Array = _dome[0]
	var dn: PackedVector3Array = _dome[1]
	for sp: Vector2 in spots:
		var i: int = _nearest(us, sp.x)
		var j: int = _nearest(vs, sp.y)
		var k: int = j * nu + i
		var n: Vector3 = SN[k]
		var p: Vector3 = (P[k] as Vector3) + (r["u"] as Vector3) * (sp.x - us[i]) + (r["v"] as Vector3) * (sp.y - vs[j]) + n * (h - 0.004)
		var b: Basis = _basis_n(n)
		var col := Color(0.9, 0.7, 0.0, 0.0)
		for t: int in range(0, dv.size(), 3):
			_tri(st, [p + b * dv[t], p + b * dv[t + 1], p + b * dv[t + 2]], [b * dn[t], b * dn[t + 1], b * dn[t + 2]], [col, col, col])
	return st.commit()


static func _nearest(arr: PackedFloat32Array, x: float) -> int:
	var best: int = 0
	for i: int in arr.size():
		if absf(arr[i] - x) < absf(arr[best] - x):
			best = i
	return best


static func _band(pts: Array, nrm: Array, w: float, lift: float, th: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col := Color(0.9, 0.3, 0.0, 0.6)
	var side := Vector3(0, 0, 1)
	for i: int in pts.size() - 1:
		var a: Vector3 = (pts[i] as Vector3) + (nrm[i] as Vector3) * (lift + th)
		var b: Vector3 = (pts[i + 1] as Vector3) + (nrm[i + 1] as Vector3) * (lift + th)
		var na: Vector3 = nrm[i]
		var nb: Vector3 = nrm[i + 1]
		var a0: Vector3 = a - side * w * 0.5
		var a1: Vector3 = a + side * w * 0.5
		var b0: Vector3 = b - side * w * 0.5
		var b1: Vector3 = b + side * w * 0.5
		_tri(st, [a0, b0, b1], [na, nb, nb], [col, col, col])
		_tri(st, [a0, b1, a1], [na, nb, na], [col, col, col])
		for e: float in [-1.0, 1.0]:
			var off: Vector3 = side * w * 0.5 * e
			var dn: Vector3 = side * e
			_tri(st, [a + off, b + off, b + off - nb * th * 1.6], [dn, dn, dn], [col, col, col])
			_tri(st, [a + off, b + off - nb * th * 1.6, a + off - na * th * 1.6], [dn, dn, dn], [col, col, col])
	return st.commit()

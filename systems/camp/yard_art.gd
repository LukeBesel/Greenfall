class_name YardArt
extends RefCounted
## [yard] Art for the start yard and the Hub builds (owner: "Moon Sweepers hub quality": chunky,
## colourful, bevelled, greebled, nicely lit). Local helpers until the shared kit (art/kit/**,
## docs/ART_KIT.md) lands on main; then the shapes and materials here move onto it.
##
## Everything is built with a Kit: bevelled boxes and cylinders, bolts, vents, pipes and hazard
## stripes, collected per material into ONE MeshInstance3D with a few surfaces:
##   paint   systems/camp/yard_paint.gdshader; vertex colour = paint, alpha 0 = bare metal;
##           `wear` 0..1 adds rust, chips and faded paint (broken builds ~0.7, fresh ~0.12)
##   hazard  the same shader with diagonal stripes (vertex colour + near-black)
##   glow    systems/camp/yard_glow.gdshader: lenses, LEDs and screens; dark until powered
##   glass   dark glass
## Powered state: YardArt.set_powered(node, on) lights every glow surface and every small light
## made by a Kit under `node`. When you land nothing glows: a build lights up only when it is
## built (and, for lamps, powered).
##
## Models (all positions in the node's local frame, origin on the ground):
##   dress_board(world, bits)   restyles the lean-to, workbench, yard lamp and generator in place
##                              (scenes/slice.gd _build_board makes the nodes; names/paths stay)
##   bench_state(bench, ok, animate)   broken (rusty, pegboard slumped, drawer hanging, dark) or fixed
##   bin_body(level) -> {root, size, mouth_y, ram}   the trash bin by level (automation/depot.gd)
##   depot_pad(radius) / depot_scale(...)            the weigh plate and the dial post


# Palette [art-bases]: docs/ART_DIRECTION.md sections 2 and 4. Everything the Settlers built wears
# one livery: shell white, graphite, ONE service-orange band. TEAL / TEAL_D are kept as names for
# "body" and "structure": the body is the shell white a step darker (so a panel still reads on it),
# the structure graphite. ENAMEL / ENAMEL_D are the old town's chipped teal: the workbench, its
# lean-to and the street lamps only. Yellow is hazard paint. The old red, green, olive and blue
# are warm greys now: no machine has a colour of its own. Alpha 0 = bare metal.
const TEAL := Color(0.74, 0.71, 0.66)
const TEAL_D := Color(0.17, 0.18, 0.19)
const ENAMEL := Color(0.435, 0.56, 0.52)
const ENAMEL_D := Color(0.29, 0.38, 0.36)
const ORANGE := Color(0.85, 0.47, 0.17)
const YELLOW := Color(0.72, 0.6, 0.23)
const CREAM := Color(0.85, 0.82, 0.77)
const RED := Color(0.4, 0.31, 0.27)
const GREEN := Color(0.4, 0.41, 0.39)
const OLIVE := Color(0.37, 0.37, 0.33)
const BLUE := Color(0.33, 0.35, 0.38)
const WOOD := Color(0.29, 0.235, 0.19)
const DARK := Color(0.17, 0.18, 0.19)
const RUBBER := Color(0.07, 0.07, 0.08)
const STEEL := Color(0.66, 0.68, 0.7, 0.0)
const GUNMETAL := Color(0.3, 0.32, 0.35, 0.0)
const BRASS := Color(0.6, 0.57, 0.5, 0.0)
# Lights: warm white for work light and lamps, amber for "you can use this / busy". No green lamps
# on machines and no cyan (Lumi's colour): MINT and CYAN are kept as names and are warm whites.
const WARM := Color(1.0, 0.79, 0.54)
const AMBER := Color(1.0, 0.7, 0.26)
const MINT := Color(1.0, 0.86, 0.66)
const CYAN := Color(0.3, 0.235, 0.15)  # screens and light strips: a dim warm glow, never a white slab
const StreetLantern := preload("res://planet/street_lantern.gd")

static var _mesh_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}


# --- Wear -> kit state ------------------------------------------------------------------------------

## Kit state for a wear value: >= 0.5 broken, >= 0.08 repaired, else restored (art/kit, docs/ART_KIT.md).
static func state_for(wear: float) -> String:
	# [art-bases] 0.14: what the player builds new (Bot Bay, Locker, bins; wear 0.12) is "restored": clean
	# paint, light edge wear, dirt from the ground. At "repaired" the shell white drew brown rust blots
	# on every edge (art review A3-2, A3-4). The old town's things (lamps, lean-to; 0.15) stay "repaired".
	return "broken" if wear >= 0.5 else ("repaired" if wear >= 0.14 else "restored")


# --- Meshes ---------------------------------------------------------------------------------------

## [art-bases] Boxes and pins thinner than this (m) are drawn without bevels (Kit.box, Kit.cyl).
const THIN_M: float = 0.05
static var _plain_cache: Dictionary = {}


## A plain box as a kit primitive ([verts, normals, colours, uvs, indices]; 24 vertices, 12 triangles):
## hard edges, a light edge mask so paint still chips a little, the kit's bottom-up occlusion.
static func plain_box(size: Vector3) -> Array:
	var key: String = "%.3f,%.3f,%.3f" % [size.x, size.y, size.z]
	if _plain_cache.has(key):
		return _plain_cache[key]
	var h: Vector3 = size * 0.5
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for f: Array in [[0, 1.0, 2, 1], [0, -1.0, 2, 1], [1, 1.0, 0, 2], [1, -1.0, 0, 2], [2, 1.0, 0, 1], [2, -1.0, 0, 1]]:
		var na: int = f[0]
		var sg: float = f[1]
		var ua: int = f[2]
		var va: int = f[3]
		var fn := Vector3.ZERO
		fn[na] = sg
		var base: int = v.size()
		for c: Array in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
			var p := Vector3.ZERO
			p[na] = h[na] * sg
			p[ua] = h[ua] * float(c[0])
			p[va] = h[va] * float(c[1])
			v.append(p)
			nn.append(fn)
			cc.append(Color(0.3, lerpf(0.5, 1.0, clampf((p.y + h.y) / minf(size.y, 1.2), 0.0, 1.0)), 0.5, 1.0))
			uv.append(Vector2(p[ua], p[va]))
		# wind each face so its front is along fn
		var e1: Vector3 = v[base + 1] - v[base]
		var e2: Vector3 = v[base + 2] - v[base]
		# Godot's front faces are clockwise: cross(e1, e2) points away from the viewer on a front face
		if e1.cross(e2).dot(fn) < 0.0:
			idx.append_array(PackedInt32Array([base, base + 1, base + 2, base, base + 2, base + 3]))
		else:
			idx.append_array(PackedInt32Array([base, base + 2, base + 1, base, base + 3, base + 2]))
	_plain_cache[key] = [v, nn, cc, uv, idx]
	return _plain_cache[key]


## Bevelled box (smooth chamfered edges), cached by size.
static func bbox(size: Vector3, bev: float) -> Mesh:
	var key: String = "b%.3f_%.3f_%.3f_%.3f" % [size.x, size.y, size.z, bev]
	if not _mesh_cache.has(key):
		_mesh_cache[key] = ProcMesh.rounded_box(size, maxf(bev, 0.002), 1)
	return _mesh_cache[key]


# --- The Kit builder --------------------------------------------------------------------------------

class Kit:
	extends RefCounted
	## Thin adapter over the shared kit's KitMesh.Builder (art/kit/kit_mesh.gd): the yard models
	## keep their colour-based calls, the kit gives the shaders (edge wear, baked AO, grime, rust
	## per state), trims, decals and one draw call per material.
	var b := KitMesh.Builder.new(17, {}, "repaired")
	var lights: Array = []  # [pos, color, energy, range]
	var lantern := false
	var sign_post := false
	var _stack: Array[Transform3D] = [Transform3D.IDENTITY]

	func push(xf: Transform3D) -> void:
		_stack.append(_stack.back() * xf)

	func pop() -> void:
		if _stack.size() > 1:
			_stack.pop_back()

	func _t(xf: Transform3D) -> Transform3D:
		return _stack.back() * xf

	## The kit key for one of the palette colours (alpha 0 = bare metal).
	static func key_of(col: Color, key: String) -> String:
		match key:
			"glow":
				return "trim:#" + Color(col.r, col.g, col.b).to_html(false)
			"hazard", "glass", "concrete", "rusty", "rubber", "dirt", "leaves", "foliage":
				return key
			"pad":  # [v7look] upholstery (KitMat.pad)
				return "pad:#" + Color(col.r, col.g, col.b).to_html(false)
		if col.a < 0.5:
			return "steel" if col.get_luminance() > 0.45 else "dark_steel"
		if col.is_equal_approx(YardArt.RUBBER):
			return "rubber"
		return "paint:#" + Color(col.r, col.g, col.b).to_html(false)

	func _add_key(key: String, col: Color) -> String:
		var k: String = key_of(col, key)
		if k == "hazard":
			b.palette["hazard"] = "#" + Color(col.r, col.g, col.b).to_html(false)
		return k

	## Bevelled box. bev < 0 = auto (about a fifth of the thinnest side, at most 4 cm).
	## [art-bases] A box thinner than THIN_M is a plain 12-triangle box: its bevel is under a centimetre,
	## nobody sees it from the play camera, and the kit's bevel box is 108 triangles whatever its size
	## (the workbench was 22k triangles against a budget of 12k, most of it in strips, plates and tags).
	func box(size: Vector3, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, bev: float = -1.0, key: String = "paint") -> void:
		var thin: float = minf(size.x, minf(size.y, size.z))
		if thin <= YardArt.THIN_M and key != "glass":
			b.add(_add_key(key, col), YardArt.plain_box(size), _t(ProcMesh.xf(pos, rot)))
			return
		var bv: float = bev if bev >= 0.0 else minf(0.04, thin * 0.2)
		b.box(_add_key(key, col), size, _t(ProcMesh.xf(pos, rot)), bv)

	## Bevelled cylinder centred on pos (Y axis before `rot`); r_top tapers it.
	func cyl(r: float, h: float, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, bev: float = -1.0, segs: int = 14, key: String = "paint", r_top: float = -1.0) -> void:
		var bv: float = bev if bev >= 0.0 else minf(0.03, minf(r, h) * 0.2)
		var t: Transform3D = _t(ProcMesh.xf(pos, rot)) * Transform3D(Basis(), Vector3(0, -h * 0.5, 0))
		var k: String = _add_key(key, col)
		if r <= YardArt.THIN_M and (r_top < 0.0 or absf(r_top - r) <= 0.002):  # [art-bases] a thin pin: no bevel rings, 8 sides at most
			var pp := PackedVector3Array([Vector3(0, 0, 1), Vector3(r, 0, 1), Vector3(r, h, 1), Vector3(0, h, 1)])
			b.add(k, KitMesh.lathe(pp, mini(segs, 8)), t)
			return
		if r_top >= 0.0 and absf(r_top - r) > 0.002:
			var p := PackedVector3Array([Vector3(0, 0, 1), Vector3(r, 0, 1), Vector3(r_top, h, 1), Vector3(0, h, 1)])
			b.add(k, KitMesh.lathe(p, segs), t)
		else:
			b.cyl(k, r, h, t, bv, segs)

	func hazard(size: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO, col: Color = YardArt.YELLOW) -> void:
		box(size, pos, col, rot, -1.0, "hazard")

	func glow_box(size: Vector3, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO) -> void:
		box(size, pos, col, rot, minf(0.012, minf(size.x, minf(size.y, size.z)) * 0.3), "glow")

	func glow_cyl(r: float, h: float, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, segs: int = 14) -> void:
		cyl(r, h, pos, col, rot, minf(0.01, minf(r, h) * 0.3), segs, "glow")

	## An atlas decal (art/kit/decals: arrow, chevrons, warn, power, logo, num_01.., label_*) on a
	## face looking along +Z after `rot`.
	func decal(nm: String, size: Vector2, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
		b.decal(nm, size, _t(ProcMesh.xf(pos, rot)))

	## A rounded mound (soil heaps, domes): radius r, height h, base centred on pos.
	func dome(r: float, h: float, pos: Vector3, key: String = "dirt", col: Color = Color.WHITE) -> void:
		var p := PackedVector3Array([Vector3(0, 0, 1)])
		for i: int in 7:
			var a: float = PI * 0.5 * float(i) / 6.0
			p.append(Vector3(cos(a) * r, sin(a) * h, 1))
		b.add(_add_key(key, col), KitMesh.lathe(p, 14), _t(Transform3D(Basis(), pos)))

	## A small light that only shines when the build is powered (YardArt.set_powered).
	func light(pos: Vector3, col: Color, energy: float, rng: float) -> void:
		lights.append([_stack.back() * pos, col, energy, rng])

	## A hex bolt head standing out of a face with outward normal `nrm`.
	func bolt(pos: Vector3, nrm: Vector3, col: Color = YardArt.STEEL, r: float = 0.022) -> void:
		var n: Vector3 = nrm.normalized()
		b.add(key_of(col, "paint"), KitMesh.bolt(r, r * 0.9), _t(KitMesh.look_y(pos, n)))  # [art-bases] the kit's cheap domed head (was a bevelled cylinder, 72 triangles a bolt)

	## Bolts at the four corners of a rectangle: centre c, half-extents along u and v, face normal n.
	func bolts4(c: Vector3, u: Vector3, v: Vector3, n: Vector3, col: Color = YardArt.STEEL, r: float = 0.022) -> void:
		for su: float in [-1.0, 1.0]:
			for sv: float in [-1.0, 1.0]:
				bolt(c + u * su + v * sv, n, col, r)

	## A panel on a face: back plate, a slightly smaller raised inset, corner bolts. The panel lies
	## in the local XY plane facing +Z before `rot`.
	func panel(w: float, h: float, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, inset_col: Color = Color(-1, 0, 0), t: float = 0.04) -> void:
		push(ProcMesh.xf(pos, rot))
		box(Vector3(w, h, t), Vector3.ZERO, col)
		var ic: Color = inset_col if inset_col.r >= 0.0 else col.lightened(0.08)
		box(Vector3(w - 0.12, h - 0.12, t * 0.6), Vector3(0, 0, t * 0.45), ic, Vector3.ZERO, 0.012)
		bolts4(Vector3(0, 0, t * 0.5), Vector3(w * 0.5 - 0.035, 0, 0), Vector3(0, h * 0.5 - 0.035, 0), Vector3.BACK, YardArt.STEEL, 0.016)
		pop()

	## A louvred vent facing +Z before `rot`.
	func vent(w: float, h: float, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, slats: int = 5) -> void:
		push(ProcMesh.xf(pos, rot))
		box(Vector3(w, h, 0.03), Vector3.ZERO, YardArt.DARK)
		box(Vector3(w + 0.04, 0.04, 0.05), Vector3(0, h * 0.5, 0.01), col)
		box(Vector3(w + 0.04, 0.04, 0.05), Vector3(0, -h * 0.5, 0.01), col)
		box(Vector3(0.04, h, 0.05), Vector3(w * 0.5, 0, 0.01), col)
		box(Vector3(0.04, h, 0.05), Vector3(-w * 0.5, 0, 0.01), col)
		for i: int in slats:
			var y: float = lerpf(-h * 0.5 + h / (slats * 2.0), h * 0.5 - h / (slats * 2.0), float(i) / maxf(1.0, slats - 1))
			box(Vector3(w - 0.03, h / slats * 0.55, 0.018), Vector3(0, y, 0.02), col.darkened(0.25), Vector3(-35, 0, 0), 0.005)
		pop()

	## A straight pipe from a to b with flange collars at both ends.
	func pipe(a: Vector3, e: Vector3, r: float, col: Color, flanges: bool = true, key: String = "paint") -> void:
		var pa: Vector3 = _stack.back() * a
		var pe: Vector3 = _stack.back() * e
		var d: Vector3 = pe - pa
		if d.length() < 0.001:
			return
		b.rod(key_of(col, key), pa, pe, r, 10)
		if flanges:
			var dn: Vector3 = d.normalized()
			var fl := PackedVector3Array([Vector3(0, 0, 1), Vector3(r * 1.45, 0, 1), Vector3(r * 1.45, 0.05, 1), Vector3(0, 0.05, 1)])
			for p: Vector3 in [pa + dn * 0.005, pe - dn * 0.055]:
				b.add("steel", KitMesh.lathe(fl, 8), KitMesh.look_y(p, dn))  # [art-bases] a plain collar (the bevelled one was ~200 triangles)

	## A sagging cable through points (rubber unless coloured).
	func cable(pts: Array, r: float = 0.025, col: Color = YardArt.RUBBER) -> void:
		var pv := PackedVector3Array()
		for p: Vector3 in pts:
			pv.append(_stack.back() * p)
		b.tube(key_of(col, "paint"), pv, r, 8, 0.4)

	## A ring (torus) of radius r in the local XY plane before `rot`: hand wheels, cage hoops, coils.
	func ring(r: float, tube_r: float, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, segs: int = 18) -> void:
		var t: Transform3D = _t(ProcMesh.xf(pos, rot))
		var pv := PackedVector3Array()
		for i: int in segs + 1:
			var a: float = TAU * float(i) / float(segs)
			pv.append(t * Vector3(cos(a) * r, sin(a) * r, 0))
		b.tube(key_of(col, "paint"), pv, tube_r, 6, 0.0)

	## An upright H-section post standing on `base`: two flanges facing +-Z and a web.
	func hpost(base: Vector3, h: float, w: float, col: Color) -> void:
		for s: float in [-1.0, 1.0]:
			box(Vector3(w, h, 0.016), base + Vector3(0, h * 0.5, s * (w * 0.5 - 0.008)), col, Vector3.ZERO, 0.004)
		box(Vector3(0.014, h, w - 0.03), base + Vector3(0, h * 0.5, 0), col, Vector3.ZERO, 0.003)

	## An I-beam along X centred on `c`: two flanges and a web.
	func ibeam_x(c: Vector3, length: float, hgt: float, wid: float, col: Color) -> void:
		for s: float in [-1.0, 1.0]:
			box(Vector3(length, 0.016, wid), c + Vector3(0, s * (hgt * 0.5 - 0.008), 0), col, Vector3.ZERO, 0.004)
		box(Vector3(length, hgt - 0.03, 0.014), c, col, Vector3.ZERO, 0.003)

	## An I-beam along Z centred on `c`.
	func ibeam_z(c: Vector3, length: float, hgt: float, wid: float, col: Color) -> void:
		for s: float in [-1.0, 1.0]:
			box(Vector3(wid, 0.016, length), c + Vector3(0, s * (hgt * 0.5 - 0.008), 0), col, Vector3.ZERO, 0.004)
		box(Vector3(0.014, hgt - 0.03, length), c, col, Vector3.ZERO, 0.003)

	## A corrugated sheet lying flat (size = across the ribs, along them), ribs along local Z.
	func corrugated(size: Vector2, pos: Vector3, col: Color, rot: Vector3 = Vector3.ZERO, pitch: float = 0.09) -> void:
		push(ProcMesh.xf(pos, rot))
		box(Vector3(size.x, 0.008, size.y), Vector3.ZERO, col, Vector3.ZERO, 0.002)
		var n: int = maxi(1, int(size.x / pitch))
		for i: int in n:
			box(Vector3(pitch * 0.5, 0.02, size.y), Vector3(-size.x * 0.5 + (float(i) + 0.5) * size.x / float(n), 0.012, 0), col, Vector3.ZERO, 0.008)
		pop()

	## A corrugated wall sheet standing in the YZ plane (hgt up, length along Z), ribs upright, both faces.
	func corrugated_wall(hgt: float, length: float, pos: Vector3, col: Color, pitch: float = 0.1) -> void:
		box(Vector3(0.008, hgt, length), pos, col, Vector3.ZERO, 0.002)
		var n: int = maxi(1, int(length / pitch))
		for i: int in n:
			box(Vector3(0.04, hgt, pitch * 0.5), pos + Vector3(0, 0, -length * 0.5 + (float(i) + 0.5) * length / float(n)), col, Vector3.ZERO, 0.01)

	## A flat bar from a to e lying against a face with outward normal `nrm`.
	func strap(a: Vector3, e: Vector3, width: float, col: Color, nrm: Vector3) -> void:
		var y: Vector3 = (e - a).normalized()
		var z: Vector3 = (nrm - y * nrm.dot(y)).normalized()
		var x: Vector3 = y.cross(z)
		b.box(key_of(col, "paint"), Vector3(width, a.distance_to(e), 0.01), _t(Transform3D(Basis(x, y, z), (a + e) * 0.5)), 0.003)

	## A hanging chain from a down to e (alternating flat links).
	func chain(a: Vector3, e: Vector3) -> void:
		var n: int = maxi(1, int(a.distance_to(e) / 0.042))
		for i: int in n:
			var p: Vector3 = a.lerp(e, (float(i) + 0.5) / float(n))
			box(Vector3(0.03, 0.05, 0.008) if i % 2 == 0 else Vector3(0.008, 0.05, 0.03), p, YardArt.STEEL, Vector3.ZERO, 0.003)

	## Builds the MeshInstance3D. `wear` picks the kit state (YardArt.state_for); unpowered.
	func mi(wear: float = 0.15, name: String = "") -> MeshInstance3D:
		var m := MeshInstance3D.new()
		if name != "":
			m.name = name
		into(m, wear)
		return m

	## Puts the mesh into an existing MeshInstance3D (keeps its name, transform and children).
	func into(m: MeshInstance3D, wear: float = 0.15) -> void:
		var st: String = YardArt.state_for(wear)
		b.state = st
		m.mesh = b.commit()
		m.material_override = null
		if lantern:
			m.mesh.set_meta("yard_lantern", true)
		# Only individual posts can pass between the eye and Lumi. Keep
		# pictures on machines and the surrounding kit intact.
		if lantern or sign_post:
			m.add_to_group(&"yard_sight_post")
		YardArt._finish(m, st, false)
		m.set_meta("kit_state", st)
		m.set_meta("kit_powered", false)
		# The perf track's budget: on Low (also the Compatibility fallback: 8 omnis a mesh) a machine
		# keeps only its pool light (LOW_KEEP_E and up: the bench's lantern, the Bot Bay's strip lamp);
		# its small status lights are glow only.
		var low: bool = Settings.quality == Settings.Quality.LOW
		for l: Array in lights:
			if low and float(l[2]) < YardArt.LOW_KEEP_E:
				continue
			var ol := OmniLight3D.new()
			ol.position = l[0]
			ol.light_color = l[1]
			YardArt.night_light(ol, float(l[2]) * YardArt.KIT_LIGHT_X)
			ol.omni_range = l[3]
			ol.omni_attenuation = 1.2
			ol.shadow_enabled = false
			ol.visible = false
			ol.set_meta("yard_light", true)
			m.add_child(ol)


# --- Night light ------------------------------------------------------------------------------------

## [art-bases] The yard's lamps and machine lights at night. Rendered by night (tools/base_shots.sh)
## the old energies (lamps 2.6, machine lights 0.2-0.9) left no pool on the moonlit pad at all: a
## base was a dark shape with lit lenses. Now each light has a night energy that gives a warm pool
## (docs/ART_DIRECTION.md 5: "pools of warm light at every lamp, bench and base"), and is turned
## down to DAY_K of it while the sun is up where it stands, so the pools do not show at noon.
## [art-bases] Energies for the light track's night grade (exposure 1.78, a cool fill and a moon; open
## ground at 46-56): a pool must read as WARM against cool, not as brighter white. Their numbers for
## a machine's lamp: colour #ffc98a, an omni of 1.2-1.8 at 4-6 m, attenuation 1.2. A lantern 3.5 m
## up a post needs about three times that to put the same light on the ground.
## The beat of a base coming alive when its workbench is fixed (the sound track times its cue to it):
## from the bench snapping upright, FIX_DARK_S of dark, then PowerFx.STUTTER (0.65 s: on 0.06, off
## 0.12, dim 0.05, off 0.30, on 0.04, dim 0.08), steady light from 1.15 s.
const FIX_DARK_S: float = 0.5
static var events: YardLight = YardLight.new()


class YardLight:
	extends RefCounted
	@warning_ignore("unused_signal")
	signal bench_lit(bench: Node3D)
	@warning_ignore("unused_signal")
	signal bench_pose(bench: Node3D, upright: bool)


const NIGHT_GROUP: StringName = &"yard_night_light"
const POOL := Color(1.0, 0.79, 0.54)
const LAMP_ENERGY: float = 5.0
const LANTERN_E: float = 1.8
const KIT_LIGHT_X: float = 2.0
const LOW_KEEP_E: float = 0.5
const DAY_K: float = 0.12


static func night_light(l: Light3D, energy: float) -> void:
	l.set_meta("night_e", energy)
	l.light_energy = energy
	# The perf track's budget for local lights: no shadows, gone by 48 m (a fade from 40 m).
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 40.0
	l.distance_fade_length = 8.0
	if not l.is_in_group(NIGHT_GROUP):
		l.add_to_group(NIGHT_GROUP)


## Sets every night light for the sun's direction (`to_sun`: unit vector toward the sun, world space).
## On the globe "up" at a light is away from the planet's centre. Cheap: a few dozen lights.
static func drive_night_lights(tree: SceneTree, to_sun: Vector3) -> void:
	for n: Node in tree.get_nodes_in_group(NIGHT_GROUP):
		var l: Light3D = n as Light3D
		if l == null or not l.is_inside_tree() or not l.visible:
			continue
		var at: Vector3 = l.global_position
		var up: Vector3 = at.normalized() if at.length() > 500.0 else Vector3.UP
		var night: float = smoothstep(0.22, -0.04, to_sun.dot(up))
		l.light_energy = float(l.get_meta("night_e", l.light_energy)) * lerpf(DAY_K, 1.0, night)


# --- States ---------------------------------------------------------------------------------------

## Keep the yard glass on the existing trim surface through repairs and flicker.
## Other kit lights retain their usual material, including the workbench.
static func _finish(part: MeshInstance3D, state: String, on: bool) -> void:
	KitMat.apply(part, state, on)
	if not part.mesh or not part.mesh.has_meta("yard_lantern"):
		return
	var mesh := part.mesh as ArrayMesh
	var live := on and state != "broken"
	var lens := "bay_glass_on" if live else "bay_glass_off"
	if not _mat_cache.has(lens):
		var glass := ShaderMaterial.new()
		glass.shader = preload("res://art/shaders/street_glass.gdshader")
		glass.set_shader_parameter("drum_center", LAMP_GLASS_Y)
		glass.set_shader_parameter("power", 1.0 if live else 0.0)
		glass.set_shader_parameter("energy", 1.55)
		_mat_cache[lens] = glass
	part.set_surface_override_material(mesh.surface_find_by_name("trim"), _mat_cache[lens])
	if state == "repaired":
		part.set_surface_override_material(mesh.surface_find_by_name("paint"), StreetLantern.enamel())


## Lights (or kills) every trim and Kit light under `root` (never lit while broken).
static func set_powered(root: Node, on: bool) -> void:
	if root == null:
		return
	if root is MeshInstance3D and root.has_meta("kit_state"):
		var st: String = str(root.get_meta("kit_state"))
		_finish(root as MeshInstance3D, st, on)
		root.set_meta("kit_powered", on)
	if root is Light3D and root.has_meta("yard_light"):
		(root as Light3D).visible = on
	if root is Node3D and root.has_meta("yard_shaft"):  # [art4b] a lit lantern's shaft of light
		(root as Node3D).visible = on
	for c: Node in root.get_children():
		set_powered(c, on)


## The "it comes back on" moment for a Kit build (world3's stutter, planet/power_fx.gd): after
## `delay` s a spark, a few stutters, then steady light.
## quiet: no spark and no "clunk" of its own (the workbench's beat has one sound: Audio "bench_on").
static func flicker_on(host: Node, node: Node, delay: float = 0.0, quiet: bool = false) -> void:
	if host == null or node == null:
		return
	set_powered(node, false)
	var tw: Tween = host.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void:
		if quiet:
			return
		if node is Node3D and (node as Node3D).is_inside_tree():
			Vfx.burst("sparkle", (node as Node3D).global_position + Vector3(0, 1.0, 0), Color(1.0, 0.85, 0.5), 0.4)
		Audio.play("clunk", randf_range(1.6, 2.0), -14.0))
	for s: Array in PowerFx.STUTTER:
		var on: bool = float(s[0]) > 0.5
		tw.tween_callback(func() -> void:
			if is_instance_valid(node):
				set_powered(node, on))
		if float(s[1]) > 0.0:
			tw.tween_interval(float(s[1]))


## Re-paints every Kit mesh under `root` at a new wear (broken -> repaired): a new kit state.
static func set_wear(root: Node, wear: float) -> void:
	if root == null:
		return
	if root is MeshInstance3D and root.has_meta("kit_state"):
		var st: String = state_for(wear)
		root.set_meta("kit_state", st)
		_finish(root as MeshInstance3D, st, bool(root.get_meta("kit_powered", false)))
	for c: Node in root.get_children():
		set_wear(c, wear)


## A solid box for a build (PROP layer: Lumi, robots and bales stop; the camera arm doesn't).
static func solid(parent: Node3D, size: Vector3, pos: Vector3, nm: String = "Solid") -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = nm
	sb.collision_layer = PhysLayers.PROP
	var cs := CollisionShape3D.new()
	cs.shape = PropColliders.box_shape(size)
	cs.position = pos
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


# --- The lean-to, workbench, yard lamp and generator ---------------------------------------------

## Restyles the yard pieces scenes/slice.gd _build_board made, in place: same nodes, names,
## transforms and colliders (camp.gd and the slice's ruin pass keep driving them).
static func dress_board(bits: Dictionary, world: Node3D = null) -> void:
	var frame: MeshInstance3D = bits.get("frame") as MeshInstance3D
	if frame:
		shack_frame().into(frame, 0.2)
		_shack_clutter(frame)
	var roof: MeshInstance3D = bits.get("roof") as MeshInstance3D
	if roof:
		shack_roof().into(roof, 0.2)
	var back: MeshInstance3D = bits.get("back") as MeshInstance3D
	if back:
		shack_back().into(back, 0.18)
		set_powered(back, true)  # only shows once the lean-to is built
	var side: MeshInstance3D = bits.get("side") as MeshInstance3D
	if side:
		shack_side().into(side, 0.2)
	var bulb: MeshInstance3D = bits.get("bulb") as MeshInstance3D
	if bulb:
		shack_bulb().into(bulb, 0.15)
		set_powered(bulb, true)  # shown only while the lean-to's lamp is on
	var bench: Node3D = bits.get("bench") as Node3D
	if bench and bench.get_child_count() > 0 and bench.get_child(0) is MeshInstance3D:
		dress_bench(bench)
	var sl: MeshInstance3D = bits.get("street_lamp") as MeshInstance3D
	if sl:
		street_lamp().into(sl, 0.15)
		var lt: Light3D = bits.get("street_light") as Light3D
		if lt:
			lt.position.y = LAMP_HEAD_Y - 0.12
			lt.position.y = LAMP_HEAD_Y - 0.3  # under the lantern's base ring (it threw a round shadow straight down)
			night_light(lt, LAMP_ENERGY)
			var follow := func() -> void: set_powered(sl, lt.visible)
			lt.visibility_changed.connect(follow)
			follow.call()
	var gen: MeshInstance3D = bits.get("generator") as MeshInstance3D
	if gen:
		# Out from under the lean-to's open side (it hid the bench), panel and cable toward the shack.
		gen.position = Vector3(-5.2, 0.0, -0.7)
		gen.rotation_degrees = Vector3(0, 90, 0)
		generator().into(gen, 0.15)
		set_powered(gen, true)  # it only shows once built: built = running
		solid(gen, Vector3(1.45, 1.1, 0.85), Vector3(0, 0.55, 0), "GeneratorBody")
	if world and world.is_inside_tree():
		var feet: Array = []
		for key: String in ["generator", "street_lamp"]:
			var n: Node3D = bits.get(key) as Node3D
			if n:
				feet.append(n.global_position)
		var dp: Node3D = world.get("depot") as Node3D
		if dp:
			feet.append(dp.global_position)
			feet.append(dp.global_position + Vector3(0, 0, -2.7))
		var fr: Node3D = bits.get("frame") as Node3D
		dress_ground(world, fr.get_parent() as Node3D if fr else null, 8.5, feet)


# Lean-to (shack-local: opens toward +Z, back wall at z -1.15, posts at x +-1.6).
static func shack_frame() -> Kit:
	# [art4b] An old quayside lean-to: riveted H-section posts on bolted base plates, I-beam ring
	# beams with gusset plates, angle-iron braces, a life ring and a coil of rope on the posts; and
	# what was added later: a conduit and cable tray along the back beam, a junction box with its LED.
	var k := Kit.new()
	var patch := Color(0.6, 0.6, 0.56)
	for p: Vector3 in [Vector3(-1.6, 0, -1.1), Vector3(1.6, 0, -1.1), Vector3(-1.6, 0, 1.0), Vector3(1.6, 0, 1.0)]:
		var hgt: float = 2.5 if p.z < 0 else 2.1
		k.box(Vector3(0.34, 0.03, 0.34), p + Vector3(0, 0.015, 0), GUNMETAL, Vector3.ZERO, 0.006)  # base plate
		k.bolts4(p + Vector3(0, 0.03, 0), Vector3(0.13, 0, 0), Vector3(0, 0, 0.13), Vector3.UP, STEEL, 0.016)
		k.hpost(p, hgt, 0.16, ENAMEL)
		k.box(Vector3(0.22, 0.02, 0.22), p + Vector3(0, hgt + 0.01, 0), GUNMETAL, Vector3.ZERO, 0.004)  # cap plate
		for s: float in [-1.0, 1.0]:  # stiffener gussets at the foot
			k.box(Vector3(0.012, 0.16, 0.1), p + Vector3(s * 0.05, 0.11, 0), ENAMEL_D, Vector3.ZERO, 0.003)
		if p.z > 0:
			k.hazard(Vector3(0.17, 0.4, 0.022), p + Vector3(0, 0.55, 0.082))
	# Ring beams (I-sections) and the sloping side rafters.
	k.ibeam_x(Vector3(0, 2.42, -1.1), 3.5, 0.16, 0.12, ENAMEL)
	k.ibeam_x(Vector3(0, 2.02, 1.0), 3.5, 0.16, 0.12, ENAMEL)
	var slope: float = rad_to_deg(atan2(0.4, 2.1))
	for x: float in [-1.6, 1.6]:
		k.box(Vector3(0.1, 0.14, 2.2), Vector3(x, 2.24, -0.05), ENAMEL, Vector3(-slope, 0, 0), 0.008)
		k.box(Vector3(0.14, 0.014, 2.2), Vector3(x, 2.31, -0.05), ENAMEL_D, Vector3(-slope, 0, 0), 0.003)
		# Knee braces: angle iron with gusset plates and bolts at both ends.
		k.box(Vector3(0.05, 0.62, 0.012), Vector3(x, 2.05, -0.82), ENAMEL_D, Vector3(45, 0, 0), 0.003)
		k.box(Vector3(0.012, 0.62, 0.05), Vector3(x + 0.02 * signf(x), 2.05, -0.82), ENAMEL_D, Vector3(45, 0, 0), 0.003)
		k.box(Vector3(0.05, 0.62, 0.012), Vector3(x, 1.68, 0.74), ENAMEL_D, Vector3(-45, 0, 0), 0.003)
		for g: Vector3 in [Vector3(x, 2.26, -1.02), Vector3(x, 1.86, 0.93)]:
			k.box(Vector3(0.014, 0.2, 0.2), g + Vector3(0.07 * signf(x), 0, 0), GUNMETAL, Vector3.ZERO, 0.003)
			k.bolts4(g + Vector3(0.078 * signf(x), 0, 0), Vector3(0, 0.06, 0), Vector3(0, 0, 0.06), Vector3(signf(x), 0, 0), STEEL, 0.01)
	for x: float in [-1.35, 1.35]:
		k.box(Vector3(0.6, 0.05, 0.012), Vector3(x, 1.8, 1.0), ENAMEL_D, Vector3(0, 0, 45.0 if x > 0 else -45.0), 0.003)
	for x: float in [-1.2, -0.4, 0.4, 1.2]:  # beam rivets
		k.bolt(Vector3(x, 2.02, 1.062), Vector3.BACK, STEEL, 0.012)
		k.bolt(Vector3(x, 2.42, -1.038), Vector3.BACK, STEEL, 0.012)
	# A welded repair on the front-left post, a life ring and a rope coil (it stood on a harbour).
	k.box(Vector3(0.18, 0.3, 0.012), Vector3(-1.6, 1.2, 1.087), patch, Vector3(0, 0, 3), 0.003)
	k.bolts4(Vector3(-1.6, 1.2, 1.094), Vector3(0.07, 0, 0), Vector3(0, 0.12, 0), Vector3.BACK, GUNMETAL, 0.01)
	k.ring(0.24, 0.05, Vector3(1.6, 1.45, 1.13), CREAM)
	for a: int in 4:
		var d := Vector3(cos(a * PI * 0.5 + 0.78), sin(a * PI * 0.5 + 0.78), 0) * 0.24
		k.box(Vector3(0.11, 0.13, 0.11), Vector3(1.6, 1.45, 1.13) + d, ORANGE, Vector3(0, 0, rad_to_deg(a * PI * 0.5 + 0.78)), 0.03)
	k.box(Vector3(0.03, 0.05, 0.06), Vector3(1.6, 1.72, 1.1), GUNMETAL, Vector3.ZERO, 0.008)
	for i: int in 3:
		k.ring(0.15 - i * 0.012, 0.022, Vector3(-1.72, 1.5 - i * 0.012, 0.98 + i * 0.03), WOOD.lightened(0.15), Vector3(0, 90, 0), 14)
	k.box(Vector3(0.05, 0.03, 0.05), Vector3(-1.7, 1.66, 1.0), GUNMETAL, Vector3.ZERO, 0.006)
	# Later fit: a cable tray on the back beam, a conduit up the back-left post, a junction box.
	k.box(Vector3(3.0, 0.012, 0.1), Vector3(0, 2.29, -0.98), GUNMETAL, Vector3.ZERO, 0.003)
	k.box(Vector3(3.0, 0.04, 0.008), Vector3(0, 2.31, -0.93), GUNMETAL, Vector3.ZERO, 0.002)
	k.cable([Vector3(-1.45, 2.31, -0.98), Vector3(-0.5, 2.315, -0.975), Vector3(0.6, 2.31, -0.985), Vector3(1.45, 2.315, -0.98)], 0.016)
	k.cable([Vector3(-1.4, 2.32, -0.95), Vector3(0.0, 2.325, -0.96), Vector3(0.9, 2.32, -0.95), Vector3(1.0, 2.2, -0.6), Vector3(0.6, 2.18, -0.42)], 0.011, ORANGE)
	k.pipe(Vector3(-1.48, 0.1, -1.0), Vector3(-1.48, 2.28, -1.0), 0.022, GUNMETAL, false)
	for y: float in [0.5, 1.7]:
		k.box(Vector3(0.07, 0.02, 0.06), Vector3(-1.48, y, -1.0), STEEL, Vector3.ZERO, 0.004)
	k.box(Vector3(0.16, 0.22, 0.09), Vector3(-1.45, 1.3, -0.96), CREAM, Vector3.ZERO, 0.012)
	k.box(Vector3(0.12, 0.16, 0.008), Vector3(-1.45, 1.29, -0.912), CREAM.darkened(0.12), Vector3.ZERO, 0.002)
	k.glow_box(Vector3(0.025, 0.025, 0.012), Vector3(-1.41, 1.385, -0.91), MINT)
	return k


static func shack_roof() -> Kit:
	# [art4b] Corrugated sheets from three different jobs (galvanised, old teal, a primer-red patch),
	# lapped and screwed to purlins, a steel edge flashing, a gutter with a downpipe stub; on top a
	# solar panel on a tilt frame with its cable, and a small dish (the yard's first bit of the future).
	var k := Kit.new()
	var galv := Color(0.56, 0.58, 0.58)
	for z: float in [-1.05, 0.0, 1.05]:  # purlins under the sheets
		k.box(Vector3(3.7, 0.07, 0.05), Vector3(0, -0.035, z), ENAMEL_D, Vector3.ZERO, 0.006)
	k.corrugated(Vector2(1.34, 2.66), Vector3(-1.22, 0.02, 0), galv)
	k.corrugated(Vector2(1.34, 2.7), Vector3(0.0, 0.034, 0.02), ENAMEL_D.lightened(0.12))
	k.corrugated(Vector2(1.34, 2.66), Vector3(1.22, 0.02, 0), galv.darkened(0.08))
	k.corrugated(Vector2(0.72, 0.9), Vector3(0.98, 0.05, 0.62), Color(0.5, 0.25, 0.18), Vector3(0, 3, 0))  # the patch sheet
	for x: float in [-1.7, -0.75, 0.0, 0.75, 1.7]:  # roofing screws on the purlin lines
		for z: float in [-1.05, 0.0, 1.05]:
			k.bolt(Vector3(x, 0.056, z), Vector3.UP, STEEL, 0.011)
	k.box(Vector3(3.92, 0.09, 0.03), Vector3(0, 0.0, 1.36), GUNMETAL, Vector3.ZERO, 0.006)  # edge flashing
	k.box(Vector3(3.92, 0.09, 0.03), Vector3(0, 0.0, -1.36), GUNMETAL, Vector3.ZERO, 0.006)
	k.box(Vector3(0.03, 0.09, 2.74), Vector3(1.94, 0.0, 0), GUNMETAL, Vector3.ZERO, 0.006)
	k.box(Vector3(0.03, 0.09, 2.74), Vector3(-1.94, 0.0, 0), GUNMETAL, Vector3.ZERO, 0.006)
	k.pipe(Vector3(-1.9, -0.07, 1.44), Vector3(1.9, -0.07, 1.44), 0.05, GUNMETAL, false)  # gutter
	for x: float in [-1.2, 0.0, 1.2]:
		k.box(Vector3(0.03, 0.1, 0.07), Vector3(x, -0.04, 1.41), STEEL, Vector3.ZERO, 0.004)
	k.pipe(Vector3(1.86, -0.08, 1.44), Vector3(1.86, -0.5, 1.4), 0.035, GUNMETAL, false)
	# Solar panel on a tilt frame (dark glass in an alloy frame) and its cable over the edge.
	k.push(ProcMesh.xf(Vector3(-0.72, 0.2, -0.25), Vector3(14, 0, 0)))
	k.box(Vector3(1.3, 0.035, 0.86), Vector3.ZERO, STEEL, Vector3.ZERO, 0.006)
	k.box(Vector3(1.24, 0.012, 0.8), Vector3(0, 0.02, 0), Color(0.08, 0.12, 0.2), Vector3.ZERO, 0.003, "glass")
	for i: int in 3:
		k.box(Vector3(0.012, 0.016, 0.8), Vector3(-0.31 + i * 0.31, 0.022, 0), STEEL, Vector3.ZERO, 0.002)
	k.pop()
	for x: float in [-1.25, -0.2]:
		k.box(Vector3(0.03, 0.2, 0.03), Vector3(x, 0.14, -0.62), GUNMETAL, Vector3.ZERO, 0.004)
		k.box(Vector3(0.03, 0.06, 0.03), Vector3(x, 0.08, 0.12), GUNMETAL, Vector3.ZERO, 0.004)
	k.cable([Vector3(-0.1, 0.16, -0.3), Vector3(0.3, 0.07, -0.6), Vector3(0.9, 0.07, -1.1), Vector3(1.3, 0.05, -1.4), Vector3(1.32, -0.2, -1.42)], 0.012)
	# Mast with a small dish and a whip, a red lamp at its tip.
	k.cyl(0.05, 0.1, Vector3(1.45, 0.09, -0.95), GUNMETAL)
	k.cyl(0.014, 0.8, Vector3(1.45, 0.5, -0.95), STEEL, Vector3.ZERO, 0.004, 6)
	k.push(ProcMesh.xf(Vector3(1.45, 0.6, -0.95), Vector3(-60, 35, 0)))
	k.cyl(0.02, 0.1, Vector3(0, -0.02, 0), GUNMETAL, Vector3.ZERO, 0.004, 6)
	k.cyl(0.2, 0.025, Vector3(0, 0.05, 0), CREAM, Vector3.ZERO, 0.008, 16, "paint", 0.06)
	k.pipe(Vector3(0, 0.05, 0), Vector3(0, 0.2, 0), 0.006, STEEL, false)
	k.pop()
	k.glow_cyl(0.022, 0.035, Vector3(1.45, 0.92, -0.95), RED)
	return k


static func shack_back() -> Kit:
	# [art4b] The back wall (centred, 3.3 x 2.3): three bays of sheet in an angle-iron frame, none of
	# them the same age: old enamel panels with a porthole, a teal sheet with an extractor fan and a
	# hinged hatch, and a patched bay that carries the new kit: a wall console and a hose reel.
	var k := Kit.new()
	var patch := Color(0.6, 0.6, 0.56)
	var tones: Array = [CREAM, ENAMEL_D.lightened(0.1), CREAM.darkened(0.12)]
	for i: int in 3:
		var x: float = -1.1 + i * 1.1
		k.box(Vector3(1.04, 2.2, 0.025), Vector3(x, 0, 0), tones[i], Vector3.ZERO, 0.004)
		k.box(Vector3(1.04, 2.2, 0.012), Vector3(x, 0, -0.025), ENAMEL_D, Vector3.ZERO, 0.003)  # the outside face
		for y: float in [-0.55, 0.3]:  # pressed swages across each sheet
			k.box(Vector3(0.96, 0.03, 0.012), Vector3(x, y, 0.016), (tones[i] as Color).darkened(0.08), Vector3.ZERO, 0.004)
		for sx: float in [-0.47, 0.47]:  # rivets down the edges
			for j: int in 6:
				k.bolt(Vector3(x + sx, -0.95 + j * 0.38, 0.0125), Vector3.BACK, STEEL, 0.009)
	for x: float in [-1.65, -0.55, 0.55, 1.65]:  # frame: angle-iron uprights, a mid rail, a kick rail
		k.box(Vector3(0.07, 2.3, 0.07), Vector3(x, 0, 0.0), ENAMEL, Vector3.ZERO, 0.006)
	k.box(Vector3(3.4, 0.06, 0.08), Vector3(0, 1.12, 0), ENAMEL, Vector3.ZERO, 0.006)
	k.box(Vector3(3.4, 0.05, 0.06), Vector3(0, -0.2, 0.01), ENAMEL, Vector3.ZERO, 0.006)
	k.box(Vector3(3.4, 0.12, 0.08), Vector3(0, -1.08, 0), ENAMEL_D, Vector3.ZERO, 0.008)
	k.hazard(Vector3(3.3, 0.08, 0.012), Vector3(0, -0.96, 0.044))
	# Left bay: a brass-rimmed porthole.
	k.cyl(0.2, 0.05, Vector3(-1.1, 0.72, 0.03), BRASS, Vector3(90, 0, 0), 0.012, 18)
	k.glow_cyl(0.15, 0.03, Vector3(-1.1, 0.72, 0.045), Color(0.55, 0.75, 0.95), Vector3(90, 0, 0), 18)
	for a: int in 8:
		k.bolt(Vector3(-1.1, 0.72, 0.055) + Vector3(cos(a * TAU / 8), sin(a * TAU / 8), 0) * 0.175, Vector3.BACK, GUNMETAL, 0.011)
	# Middle bay: an extractor fan in a round cowl, a hinged inspection hatch below it.
	k.cyl(0.25, 0.07, Vector3(0.0, 0.7, 0.04), GUNMETAL, Vector3(90, 0, 0), 0.012, 18)
	k.cyl(0.21, 0.05, Vector3(0.0, 0.7, 0.055), DARK, Vector3(90, 0, 0), 0.008, 18)
	for a: int in 5:
		k.box(Vector3(0.05, 0.18, 0.012), Vector3(0.0, 0.7, 0.085) + Vector3(cos(a * TAU / 5), sin(a * TAU / 5), 0) * 0.105, STEEL, Vector3(22, 0, rad_to_deg(a * TAU / 5) + 90), 0.004)
	k.cyl(0.045, 0.04, Vector3(0.0, 0.7, 0.095), ENAMEL, Vector3(90, 0, 0), 0.01, 10)
	for a: int in 3:
		k.box(Vector3(0.012, 0.46, 0.01), Vector3(0.0, 0.7, 0.105), DARK, Vector3(0, 0, a * 60.0), 0.002)  # finger guard
	k.box(Vector3(0.5, 0.44, 0.018), Vector3(0.0, -0.62, 0.026), ENAMEL_D, Vector3(0, 0, 0), 0.005)
	for y: float in [-0.78, -0.46]:
		k.cyl(0.014, 0.08, Vector3(-0.26, y, 0.036), GUNMETAL, Vector3.ZERO, 0.003, 8)  # hatch hinges
	k.box(Vector3(0.03, 0.09, 0.03), Vector3(0.2, -0.62, 0.045), STEEL, Vector3.ZERO, 0.006)
	k.decal("warn", Vector2(0.14, 0.14), Vector3(-0.08, -0.52, 0.038))
	# Right bay: a riveted patch, the wall console (a dark glass slab, lit once powered), a hose reel.
	k.box(Vector3(0.5, 0.36, 0.012), Vector3(1.22, -0.62, 0.02), patch, Vector3(0, 0, -2), 0.003)
	k.bolts4(Vector3(1.22, -0.62, 0.027), Vector3(0.22, 0, 0), Vector3(0, 0.15, 0), Vector3.BACK, GUNMETAL, 0.011)
	k.box(Vector3(0.52, 0.36, 0.06), Vector3(1.1, 0.72, 0.045), DARK, Vector3.ZERO, 0.014)
	k.glow_box(Vector3(0.44, 0.26, 0.01), Vector3(1.1, 0.74, 0.078), MINT)
	for i: int in 3:
		k.glow_box(Vector3(0.03, 0.02, 0.01), Vector3(0.92 + i * 0.06, 0.575, 0.078), [MINT, AMBER, CYAN][i])
	k.cable([Vector3(1.1, 0.54, 0.05), Vector3(1.12, 0.3, 0.06), Vector3(1.3, 0.1, 0.05), Vector3(1.5, -0.3, 0.05), Vector3(1.52, -1.0, 0.06)], 0.014)
	k.cyl(0.05, 0.1, Vector3(0.82, 0.1, 0.07), GUNMETAL, Vector3(90, 0, 0), 0.01, 10)
	for i: int in 3:
		k.ring(0.17 - i * 0.02, 0.022, Vector3(0.82, 0.1, 0.06 + i * 0.03), ORANGE)
	k.cyl(0.2, 0.012, Vector3(0.82, 0.1, 0.035), ENAMEL_D, Vector3(90, 0, 0), 0.004, 16)
	k.cable([Vector3(0.98, 0.04, 0.09), Vector3(1.0, -0.3, 0.1), Vector3(0.95, -0.55, 0.12)], 0.02, ORANGE)
	k.cyl(0.022, 0.07, Vector3(0.95, -0.6, 0.12), BRASS, Vector3.ZERO, 0.005, 8)
	return k


static func shack_side() -> Kit:
	# [art4b] The half wall on the open side: a corrugated sheet in an angle frame, a hinged shutter
	# propped open, the maker's plate.
	var k := Kit.new()
	k.corrugated_wall(1.6, 1.4, Vector3.ZERO, ENAMEL_D.lightened(0.06))
	for z: float in [-0.71, 0.71]:
		k.box(Vector3(0.06, 1.62, 0.05), Vector3(0, 0, z), ENAMEL, Vector3.ZERO, 0.006)
	k.box(Vector3(0.07, 0.06, 1.46), Vector3(0, 0.82, 0), ENAMEL, Vector3.ZERO, 0.006)
	k.box(Vector3(0.07, 0.08, 1.46), Vector3(0, -0.78, 0), ENAMEL_D, Vector3.ZERO, 0.008)
	k.hazard(Vector3(0.014, 0.1, 1.4), Vector3(0.04, -0.7, 0))
	k.box(Vector3(0.02, 0.5, 0.6), Vector3(-0.1, 0.42, 0.2), CREAM.darkened(0.1), Vector3(0, 0, 24), 0.005)  # shutter, propped open
	for z: float in [0.0, 0.4]:
		k.cyl(0.014, 0.08, Vector3(-0.03, 0.66, z), GUNMETAL, Vector3(90, 0, 0), 0.003, 8)
	k.pipe(Vector3(-0.04, 0.2, 0.45), Vector3(-0.2, 0.26, 0.45), 0.008, STEEL, false)
	k.decal("logo", Vector2(0.42, 0.42), Vector3(-0.045, -0.2, -0.2), Vector3(0, -90, 0))
	k.decal("label_hub", Vector2(0.6, 0.15), Vector3(-0.045, -0.52, -0.2), Vector3(0, -90, 0))
	return k


static func shack_bulb() -> Kit:
	# [art4b] A caged work lamp on a conduit drop.
	var k := Kit.new()
	k.cyl(0.014, 0.18, Vector3(0, 0.17, 0), GUNMETAL, Vector3.ZERO, 0.004, 8)
	k.cyl(0.14, 0.07, Vector3(0, 0.06, 0), ENAMEL_D, Vector3.ZERO, 0.012, 16, "paint", 0.04)
	k.glow_cyl(0.06, 0.09, Vector3(0, -0.02, 0), WARM)
	for a: int in 6:
		var d := Vector3(cos(a * TAU / 6.0), 0, sin(a * TAU / 6.0)) * 0.085
		k.pipe(d + Vector3(0, 0.03, 0), d + Vector3(0, -0.09, 0), 0.006, DARK, false)
	k.ring(0.085, 0.006, Vector3(0, -0.09, 0), DARK, Vector3(90, 0, 0), 12)
	return k


## Crates, a barrel, a cable drum and a potted sprout tucked round the lean-to (children of the
## frame, so they come and go with the build). Visual only, small, against the walls.
static func _shack_clutter(frame: Node3D) -> void:
	var k := Kit.new()
	# Barrel outside the back-right corner.
	k.cyl(0.26, 0.78, Vector3(2.05, 0.39, -0.95), BLUE)
	for y: float in [0.16, 0.62]:
		k.cyl(0.272, 0.05, Vector3(2.05, y, -0.95), GUNMETAL)
	k.cyl(0.04, 0.03, Vector3(2.12, 0.79, -0.9), STEEL)
	# Two stacked crates beside it.
	k.box(Vector3(0.55, 0.42, 0.45), Vector3(2.12, 0.21, -0.25), ORANGE)
	k.box(Vector3(0.57, 0.06, 0.47), Vector3(2.12, 0.33, -0.25), DARK)
	k.box(Vector3(0.42, 0.34, 0.36), Vector3(2.08, 0.59, -0.28), CREAM, Vector3(0, 12, 0))
	# A cable drum on its side at the left front post.
	k.push(ProcMesh.xf(Vector3(-2.0, 0.28, 0.75), Vector3(90, 0, 15)))
	k.cyl(0.28, 0.05, Vector3(0, 0.16, 0), WOOD)
	k.cyl(0.28, 0.05, Vector3(0, -0.16, 0), WOOD)
	k.cyl(0.17, 0.28, Vector3.ZERO, RED)
	k.pop()
	# A sprout in a bucket by the right front post (cosy, lived-in).
	k.cyl(0.13, 0.22, Vector3(1.86, 0.11, 1.2), YELLOW, Vector3.ZERO, -1.0, 14, "paint", 0.16)
	k.cyl(0.14, 0.03, Vector3(1.86, 0.205, 1.2), DARK)
	for a: int in 5:
		k.box(Vector3(0.05, 0.16, 0.012), Vector3(1.86, 0.3, 1.2) + Vector3(cos(a * 1.3), 0, sin(a * 1.3)) * 0.04, GREEN, Vector3(rad_to_deg(sin(a * 1.3)) * 0.5, rad_to_deg(a * 1.3), rad_to_deg(cos(a * 1.3)) * 0.5), 0.005)
	frame.add_child(k.mi(0.25, "Clutter"))


# Workbench (bench-local: front +Z, top surface at y 0.95). Child 0 of the bench keeps the body;
# the slumped pegboard and the drawer are children of it (camp.gd treats the bench's other direct
# MeshInstance3D children as its tools).
static func dress_bench(bench: Node3D) -> void:
	var body: MeshInstance3D = bench.get_child(0)
	bench_body().into(body, 0.15)
	var upper: MeshInstance3D = bench_upper().mi(0.15, "Upper")
	body.add_child(upper)
	var drawer: MeshInstance3D = bench_drawer().mi(0.15, "Drawer")
	drawer.position = Vector3(-0.65, 0.54, 0.0)
	body.add_child(drawer)
	var scraps: MeshInstance3D = bench_scraps().mi(0.6, "Scraps")
	body.add_child(scraps)
	body.set_meta("yard_bench", true)
	# [art-bases] The Settlers' storm lantern on the bench top. Owner's rule: nothing works when you land,
	# only what you fix or build. So it is dark while the bench is broken and comes on, with the
	# stutter of a lamp finding power, the moment Lumi fixes the bench: the lamp coming on is the
	# reward for step 1, and from then on the bench stands in a warm pool at night. A child of the
	# body, so bench_state's set_powered(body, ok) drives it with the bench's other lights.
	if body.get_node_or_null("Lantern") == null:
		body.add_child(bench_lantern().mi(0.15, "Lantern"))


## The storm lantern that stands on the workbench (bench-local; the top is at y 0.96).
static func bench_lantern(at: Vector3 = Vector3(-0.98, 0.96, 0.22)) -> Kit:
	var k := Kit.new()
	k.cyl(0.075, 0.05, at + Vector3(0, 0.025, 0), TEAL_D, Vector3.ZERO, 0.012, 12)
	k.glow_cyl(0.05, 0.13, at + Vector3(0, 0.115, 0), WARM, Vector3.ZERO, 10)
	for a: int in 4:
		var d := Vector3(cos(a * PI * 0.5 + 0.4), 0, sin(a * PI * 0.5 + 0.4)) * 0.062
		k.pipe(at + d + Vector3(0, 0.05, 0), at + d + Vector3(0, 0.185, 0), 0.006, TEAL_D, false)
	k.cyl(0.08, 0.035, at + Vector3(0, 0.2, 0), TEAL_D, Vector3.ZERO, 0.012, 12, "paint", 0.05)
	k.ring(0.05, 0.006, at + Vector3(0, 0.26, 0), STEEL, Vector3.ZERO, 10)
	k.light(at + Vector3(0.3, 0.55, 0.45), POOL, LANTERN_E / KIT_LIGHT_X, 5.0)
	return k


## [art-bases] A far base's workbench: the Settlers' field bench in their livery (shell white, graphite,
## one service-orange band), with its storm lantern. It replaces hub_purpose's stand-in (raw orange
## and dark boxes with a glowing teal screen). Footprint 1.7 x 0.9 m, top at 0.93 m, back board to
## 1.68 m: inside the collider the stand-in had. Origin on the ground, front +Z. Dark until powered.
static func field_bench() -> Kit:
	var k := Kit.new()
	for z: float in [-0.36, 0.36]:  # skids
		k.box(Vector3(1.7, 0.08, 0.12), Vector3(0, 0.04, z), TEAL_D, Vector3.ZERO, 0.02)
	k.box(Vector3(1.5, 0.74, 0.7), Vector3(0, 0.47, 0), CREAM, Vector3.ZERO, 0.04)  # cabinet
	k.box(Vector3(1.52, 0.07, 0.012), Vector3(0, 0.775, 0.352), ORANGE)  # the one orange band
	for x: float in [-0.37, 0.37]:  # two drawers you could pull
		k.box(Vector3(0.64, 0.42, 0.02), Vector3(x, 0.42, 0.352), TEAL, Vector3.ZERO, 0.008)
		k.box(Vector3(0.26, 0.03, 0.035), Vector3(x, 0.52, 0.375), STEEL, Vector3.ZERO, 0.01)
		k.bolts4(Vector3(x, 0.42, 0.363), Vector3(0.28, 0, 0), Vector3(0, 0.17, 0), Vector3.BACK, STEEL, 0.012)
	k.box(Vector3(1.7, 0.07, 0.9), Vector3(0, 0.895, 0), TEAL_D, Vector3.ZERO, 0.02)  # work top
	k.box(Vector3(0.6, 0.012, 0.44), Vector3(0.35, 0.936, 0.1), STEEL)  # wear plate
	for x: float in [-0.78, 0.78]:  # back board on two posts
		k.box(Vector3(0.06, 0.78, 0.06), Vector3(x, 1.3, -0.4), TEAL_D, Vector3.ZERO, 0.012)
	k.box(Vector3(1.5, 0.56, 0.045), Vector3(0, 1.38, -0.4), CREAM, Vector3.ZERO, 0.012)
	k.box(Vector3(0.66, 0.38, 0.03), Vector3(0.32, 1.4, -0.37), DARK, Vector3.ZERO, 0.01)  # the screen, dark glass
	k.glow_box(Vector3(0.5, 0.025, 0.01), Vector3(0.32, 1.27, -0.352), CYAN)
	k.box(Vector3(0.05, 0.3, 0.014), Vector3(-0.5, 1.4, -0.372), STEEL, Vector3(0, 0, 12))  # a spanner and a driver on pegs
	k.box(Vector3(0.03, 0.26, 0.014), Vector3(-0.34, 1.38, -0.372), STEEL)
	k.cyl(0.035, 0.09, Vector3(-0.34, 1.21, -0.365), ORANGE.darkened(0.35), Vector3.ZERO, 0.008, 8)
	k.box(Vector3(0.22, 0.16, 0.26), Vector3(0.62, 1.01, -0.18), TEAL, Vector3.ZERO, 0.03)  # parts box on the top
	return k


static func bench_body() -> Kit:
	# [art4] An old steel shop bench (owner's world target): two teal pedestals, drawers on the
	# left and a cupboard on the right, a plank top in a steel angle frame with a wear plate, a
	# vice, a big hand wheel on a stand, a rag over the edge; and what Lumi added: a power cell on
	# the shelf between the pedestals and a thin status strip under the top (dark until fixed).
	var k := Kit.new()
	var top := Color(0.42, 0.3, 0.19)
	var patch := Color(0.6, 0.6, 0.56)
	k.box(Vector3(2.3, 0.07, 0.86), Vector3(0, 0.915, 0), top, Vector3.ZERO, 0.012)
	for i: int in 4:  # plank joints
		k.box(Vector3(2.26, 0.006, 0.008), Vector3(0, 0.951, -0.3 + i * 0.2), top.darkened(0.5), Vector3.ZERO, 0.002)
	k.box(Vector3(2.34, 0.09, 0.03), Vector3(0, 0.9, 0.44), GUNMETAL, Vector3.ZERO, 0.006)  # steel angle round the top
	k.box(Vector3(2.34, 0.09, 0.03), Vector3(0, 0.9, -0.44), GUNMETAL, Vector3.ZERO, 0.006)
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(0.03, 0.09, 0.88), Vector3(sx * 1.16, 0.9, 0), GUNMETAL, Vector3.ZERO, 0.006)
		for z: float in [-0.3, 0.0, 0.3]:
			k.bolt(Vector3(sx * 1.177, 0.9, z), Vector3(sx, 0, 0), STEEL, 0.012)
	k.box(Vector3(0.62, 0.012, 0.5), Vector3(0.5, 0.955, 0.12), STEEL, Vector3.ZERO, 0.004)  # wear plate
	k.bolts4(Vector3(0.5, 0.961, 0.12), Vector3(0.27, 0, 0), Vector3(0, 0, 0.21), Vector3.UP, GUNMETAL, 0.012)
	# Left pedestal: three drawers (the middle one is its own part and hangs out while broken).
	k.box(Vector3(0.9, 0.74, 0.78), Vector3(-0.65, 0.51, 0), ENAMEL, Vector3.ZERO, 0.018)
	for y: float in [0.35, 0.73]:
		k.box(Vector3(0.8, 0.165, 0.03), Vector3(-0.65, y, 0.395), ENAMEL.lightened(0.06), Vector3.ZERO, 0.008)
		k.box(Vector3(0.3, 0.022, 0.03), Vector3(-0.65, y + 0.03, 0.425), STEEL, Vector3.ZERO, 0.007)
		for hx: float in [-0.14, 0.14]:
			k.box(Vector3(0.02, 0.022, 0.03), Vector3(-0.65 + hx, y + 0.03, 0.41), GUNMETAL, Vector3.ZERO, 0.004)
		k.box(Vector3(0.1, 0.045, 0.008), Vector3(-0.4, y - 0.03, 0.412), CREAM, Vector3.ZERO, 0.002)  # label holder
	k.box(Vector3(0.8, 0.165, 0.02), Vector3(-0.65, 0.54, 0.37), DARK, Vector3.ZERO, 0.004)  # the middle drawer's dark mouth
	# Right pedestal: a cupboard with a louvred door and a riveted patch plate (a hand repair).
	k.box(Vector3(0.84, 0.74, 0.78), Vector3(0.68, 0.51, 0), ENAMEL, Vector3.ZERO, 0.018)
	k.box(Vector3(0.74, 0.64, 0.03), Vector3(0.68, 0.51, 0.395), ENAMEL.lightened(0.05), Vector3(0, -2.5, 0), 0.008)
	k.vent(0.44, 0.16, Vector3(0.68, 0.3, 0.413), ENAMEL_D, Vector3(0, -2.5, 0), 4)
	k.box(Vector3(0.3, 0.2, 0.012), Vector3(0.56, 0.66, 0.416), patch, Vector3(0, -2.5, 3), 0.003)
	k.bolts4(Vector3(0.56, 0.66, 0.423), Vector3(0.13, 0, 0), Vector3(0, 0.08, 0), Vector3.BACK, GUNMETAL, 0.011)
	k.box(Vector3(0.03, 0.14, 0.035), Vector3(0.38, 0.52, 0.425), STEEL, Vector3.ZERO, 0.008)  # door handle
	for y: float in [0.28, 0.74]:
		k.cyl(0.016, 0.09, Vector3(1.06, y, 0.4), GUNMETAL, Vector3.ZERO, 0.004, 8)  # hinges
	for x: float in [-1.04, -0.26, 0.32, 1.04]:  # feet with rubber pads
		for z: float in [-0.32, 0.32]:
			k.box(Vector3(0.06, 0.14, 0.06), Vector3(x, 0.08, z), GUNMETAL, Vector3.ZERO, 0.008)
			k.box(Vector3(0.1, 0.025, 0.1), Vector3(x, 0.0125, z), RUBBER, Vector3.ZERO, 0.006)
	# Between the pedestals: back panel, apron, a shelf with the power cell Lumi wired in.
	k.box(Vector3(0.5, 0.7, 0.025), Vector3(0.02, 0.52, -0.37), ENAMEL_D, Vector3.ZERO, 0.006)
	k.box(Vector3(2.2, 0.06, 0.03), Vector3(0, 0.855, 0.39), ENAMEL_D, Vector3.ZERO, 0.008)
	k.box(Vector3(0.5, 0.03, 0.7), Vector3(0.02, 0.3, 0), ENAMEL_D, Vector3.ZERO, 0.008)
	k.box(Vector3(0.3, 0.24, 0.34), Vector3(0.02, 0.435, -0.05), DARK, Vector3.ZERO, 0.03)
	for x: float in [-0.13, 0.17]:
		k.box(Vector3(0.03, 0.26, 0.36), Vector3(x, 0.435, -0.05), GUNMETAL, Vector3.ZERO, 0.006)
	k.glow_box(Vector3(0.16, 0.03, 0.012), Vector3(0.02, 0.5, 0.125), CYAN)
	k.glow_box(Vector3(0.03, 0.03, 0.012), Vector3(-0.07, 0.4, 0.125), MINT)
	k.cable([Vector3(0.1, 0.55, -0.1), Vector3(0.22, 0.7, -0.25), Vector3(0.2, 0.86, -0.36)], 0.014)
	k.glow_box(Vector3(0.5, 0.014, 0.01), Vector3(0.02, 0.84, 0.408), CYAN)  # status strip under the top
	# A bench vice at the right front corner (cast iron, a bright screw).
	k.box(Vector3(0.2, 0.05, 0.22), Vector3(0.98, 0.975, 0.28), DARK, Vector3.ZERO, 0.012)
	k.box(Vector3(0.14, 0.1, 0.16), Vector3(0.98, 1.05, 0.25), GUNMETAL, Vector3.ZERO, 0.02)
	k.box(Vector3(0.19, 0.12, 0.04), Vector3(0.98, 1.09, 0.4), DARK, Vector3.ZERO, 0.012)
	k.box(Vector3(0.19, 0.12, 0.04), Vector3(0.98, 1.09, 0.31), DARK, Vector3.ZERO, 0.012)
	k.cyl(0.016, 0.26, Vector3(0.98, 1.04, 0.47), STEEL, Vector3(90, 0, 0), 0.004, 8)
	k.cyl(0.009, 0.24, Vector3(0.98, 1.04, 0.59), STEEL, Vector3(0, 0, 80), 0.003, 6)
	# The big hand wheel on its stand, left rear of the top.
	var wc := Vector3(-0.72, 1.44, -0.16)
	k.box(Vector3(0.22, 0.03, 0.16), Vector3(wc.x, 0.965, wc.z - 0.03), GUNMETAL, Vector3.ZERO, 0.008)
	k.box(Vector3(0.07, 0.5, 0.05), Vector3(wc.x, 1.21, wc.z - 0.05), GUNMETAL, Vector3.ZERO, 0.012)
	k.cyl(0.03, 0.14, wc + Vector3(0, 0, -0.01), STEEL, Vector3(90, 0, 0), 0.006, 10)
	k.cyl(0.075, 0.07, wc + Vector3(0, 0, 0.04), BRASS, Vector3(90, 0, 0), 0.015, 14)
	k.ring(0.34, 0.03, wc + Vector3(0, 0, 0.04), top.lightened(0.08))
	k.ring(0.22, 0.012, wc + Vector3(0, 0, 0.04), BRASS)
	for a: int in 8:
		var d := Vector3(cos(a * TAU / 8.0), sin(a * TAU / 8.0), 0)
		k.pipe(wc + Vector3(0, 0, 0.04) + d * 0.06, wc + Vector3(0, 0, 0.04) + d * 0.43, 0.017, top.lightened(0.08), false)
		k.cyl(0.026, 0.07, wc + Vector3(0, 0, 0.04) + d * 0.455, top.darkened(0.15), Vector3(0, 0, rad_to_deg(atan2(d.y, d.x)) - 90.0), 0.01, 8)
	# A rag over the front edge, a mug, an oil can, a coil of wire.
	var rag := Color(0.66, 0.62, 0.52)
	k.box(Vector3(0.3, 0.014, 0.24), Vector3(0.05, 0.958, 0.33), rag, Vector3(0, 8, 0), 0.005, "pad")
	k.box(Vector3(0.3, 0.26, 0.014), Vector3(0.068, 0.83, 0.466), rag, Vector3(3, 8, 2), 0.005, "pad")
	k.box(Vector3(0.12, 0.1, 0.014), Vector3(0.16, 0.7, 0.472), rag.darkened(0.12), Vector3(3, 8, -6), 0.005, "pad")
	k.cyl(0.045, 0.1, Vector3(-0.22, 1.0, 0.22), CREAM, Vector3.ZERO, 0.012, 12)
	k.box(Vector3(0.016, 0.06, 0.05), Vector3(-0.16, 1.0, 0.22), CREAM, Vector3.ZERO, 0.006)
	k.cyl(0.06, 0.09, Vector3(0.2, 0.995, -0.2), RED.darkened(0.2), Vector3.ZERO, 0.02, 12, "paint", 0.03)
	k.pipe(Vector3(0.2, 1.03, -0.2), Vector3(0.34, 1.12, -0.2), 0.008, STEEL, false)
	k.ring(0.08, 0.018, Vector3(-0.2, 0.972, -0.18), DARK, Vector3(90, 0, 0))
	# Cable from the top down the back to the floor.
	k.cable([Vector3(0.9, 0.95, -0.42), Vector3(1.0, 0.7, -0.44), Vector3(1.14, 0.2, -0.44), Vector3(1.3, 0.03, -0.3)], 0.018)
	return k


## The pegboard, its shelf, the desk lamp and a little monitor (powered once the bench is fixed).
static func bench_upper() -> Kit:
	var k := Kit.new()
	for x: float in [-1.05, 1.05]:
		k.box(Vector3(0.08, 0.92, 0.08), Vector3(x, 1.4, -0.38), ENAMEL)
	k.box(Vector3(2.06, 0.64, 0.04), Vector3(0, 1.38, -0.4), ENAMEL_D)
	for i: int in 9:  # peg holes as tiny dark studs
		for j: int in 3:
			k.box(Vector3(0.025, 0.025, 0.01), Vector3(-0.9 + i * 0.225, 1.2 + j * 0.18, -0.375), DARK, Vector3.ZERO, 0.004)
	# Tools on the pegboard: wrench, hammer, saw, a coil of wire.
	k.box(Vector3(0.05, 0.36, 0.02), Vector3(-0.3, 1.4, -0.36), STEEL, Vector3(0, 0, 18), 0.008)
	k.cyl(0.05, 0.02, Vector3(-0.355, 1.57, -0.36), STEEL, Vector3(90, 0, 0), 0.005, 8)
	k.box(Vector3(0.04, 0.32, 0.03), Vector3(0.0, 1.38, -0.36), WOOD, Vector3.ZERO, 0.01)
	k.box(Vector3(0.16, 0.06, 0.05), Vector3(0.0, 1.55, -0.355), GUNMETAL, Vector3.ZERO, 0.012)
	k.box(Vector3(0.36, 0.12, 0.01), Vector3(0.36, 1.32, -0.37), STEEL, Vector3(0, 0, -8), 0.004)
	k.box(Vector3(0.1, 0.1, 0.04), Vector3(0.18, 1.34, -0.36), RED, Vector3(0, 0, -8), 0.012)
	k.cyl(0.09, 0.05, Vector3(0.75, 1.4, -0.36), BRASS, Vector3(90, 0, 0), 0.015, 14)
	k.cyl(0.05, 0.055, Vector3(0.75, 1.4, -0.36), DARK, Vector3(90, 0, 0), 0.01, 10)
	# Parts bins.
	for i: int in 2:
		k.box(Vector3(0.18, 0.1, 0.12), Vector3(-0.2 + i * 0.2, 1.14, -0.32), [CREAM, GUNMETAL][i], Vector3.ZERO, 0.015)
	# Top shelf with jars.
	k.box(Vector3(2.12, 0.04, 0.22), Vector3(0, 1.82, -0.32), ENAMEL)
	for i: int in 5:
		k.cyl(0.045, 0.1, Vector3(-0.85 + i * 0.16, 1.89, -0.3), [CREAM, GUNMETAL, CREAM, DARK, BRASS][i], Vector3.ZERO, 0.01, 10)
	# Monitor on the shelf.
	k.box(Vector3(0.46, 0.3, 0.05), Vector3(0.55, 2.0, -0.3), DARK, Vector3.ZERO, 0.012)
	# Reuse the glow box's twelve triangles for a dark instrument face
	# and five strokes of the scope trace. Power follows the lamp.
	var face := Vector3(0.55, 2, -0.271)
	k.b.add("paint:#142429", KitMesh.quad(Vector2(0.40, 0.24)), Transform3D(Basis.IDENTITY, face))
	var trace := PackedVector2Array([Vector2(-0.166, 0), Vector2(-0.075, 0), Vector2(-0.036, 0.061),
		Vector2(0.016, -0.061), Vector2(0.056, 0), Vector2(0.166, 0)])
	for i: int in trace.size() - 1:
		var stroke := trace[i + 1] - trace[i]
		var mid := trace[i] + stroke * 0.5
		var xf := Transform3D(Basis(Vector3.BACK, stroke.angle()), face + Vector3(mid.x, mid.y, 0.005))
		k.b.add("trim:#702a07", KitMesh.quad(Vector2(stroke.length() + 0.012, 0.024)), xf, 0.5)
	k.box(Vector3(0.1, 0.04, 0.08), Vector3(0.55, 1.86, -0.32), DARK)
	# Desk lamp clamped to the right post.
	k.pipe(Vector3(1.0, 1.75, -0.36), Vector3(0.82, 1.92, 0.0), 0.014, GUNMETAL, false)
	k.pipe(Vector3(0.82, 1.92, 0.0), Vector3(0.68, 1.62, 0.14), 0.014, GUNMETAL, false)
	k.cyl(0.035, 0.05, Vector3(0.82, 1.92, 0.0), GUNMETAL, Vector3(0, 0, 90))
	k.cyl(0.1, 0.12, Vector3(0.68, 1.58, 0.14), ENAMEL_D, Vector3(25, 0, 0), -1.0, 14, "paint", 0.035)
	k.glow_cyl(0.065, 0.02, Vector3(0.68, 1.52, 0.17), WARM, Vector3(25, 0, 0))
	k.light(Vector3(0.62, 1.35, 0.2), WARM, 0.7, 1.8)
	return k


static func bench_drawer() -> Kit:
	var k := Kit.new()
	k.box(Vector3(0.8, 0.165, 0.03), Vector3(0, 0, 0.395), ENAMEL.lightened(0.06), Vector3.ZERO, 0.008)
	k.box(Vector3(0.3, 0.022, 0.03), Vector3(0, 0.03, 0.425), STEEL, Vector3.ZERO, 0.007)
	for hx: float in [-0.14, 0.14]:
		k.box(Vector3(0.02, 0.022, 0.03), Vector3(hx, 0.03, 0.41), GUNMETAL, Vector3.ZERO, 0.004)
	k.box(Vector3(0.74, 0.13, 0.56), Vector3(0, -0.005, 0.1), DARK.lightened(0.1), Vector3.ZERO, 0.01)
	k.box(Vector3(0.2, 0.05, 0.3), Vector3(-0.15, 0.07, 0.12), GUNMETAL, Vector3(0, 20, 0), 0.01)  # tools left in it
	k.cyl(0.02, 0.3, Vector3(0.15, 0.075, 0.1), ORANGE, Vector3(90, 30, 0), 0.006, 8)
	return k


## Bits that only lie about while the bench is broken: a torn-off panel, a spring, loose wire.
static func bench_scraps() -> Kit:
	var k := Kit.new()
	k.box(Vector3(0.54, 0.02, 0.4), Vector3(0.2, 0.012, 0.75), ENAMEL_D, Vector3(4, 25, 3), 0.008)
	k.box(Vector3(0.3, 0.02, 0.22), Vector3(-0.5, 0.012, 0.8), ORANGE, Vector3(0, -40, 5), 0.008)
	k.cable([Vector3(0.95, 0.88, 0.42), Vector3(1.05, 0.6, 0.55), Vector3(1.0, 0.25, 0.62), Vector3(0.8, 0.02, 0.75)], 0.012, RED)
	k.cable([Vector3(0.9, 0.86, 0.4), Vector3(0.95, 0.5, 0.48), Vector3(1.1, 0.02, 0.6)], 0.012, YELLOW)
	return k


## Broken: rusty, the pegboard has slumped back against the wall, the middle drawer hangs out,
## scraps on the floor, everything dark. Fixed: clean paint, all in place, lamp and screen lit.
static func bench_state(bench: Node3D, ok: bool, animate: bool) -> void:
	if bench == null or bench.get_child_count() == 0:
		return
	var body: Node = bench.get_child(0)
	if not body.has_meta("yard_bench"):
		return
	var upper: Node3D = body.get_node_or_null("Upper") as Node3D
	var drawer: Node3D = body.get_node_or_null("Drawer") as Node3D
	var scraps: Node3D = body.get_node_or_null("Scraps") as Node3D
	var up_xf: Transform3D = Transform3D.IDENTITY if ok else Transform3D(Basis.from_euler(Vector3(-0.32, 0.04, 0.1)), Vector3(0.1, -0.42, -0.2))
	var dr_xf := Transform3D(Basis(), Vector3(-0.65, 0.54, 0.0)) if ok else Transform3D(Basis.from_euler(Vector3(0.5, 0.0, 0.22)), Vector3(-0.62, 0.42, 0.34))
	set_wear(body, 0.15 if ok else 0.72)  # [art-bases] old-town furniture Lumi mended: "repaired" (used), not a new machine
	set_powered(body, ok)
	# Ground contact follows silent setup and repairs too. Only animated
	# repairs trigger the light and sound cue below.
	if not body.has_meta("bench_upright") or body.get_meta("bench_upright") != ok:
		body.set_meta("bench_upright", ok)
		events.bench_pose.emit(bench, ok)
	if ok and animate and body.is_inside_tree():  # the fix: the lantern stutters on (YardArt.flicker_on)
		flicker_on(body, body.get_node_or_null("Lantern"), FIX_DARK_S, true)
		events.bench_lit.emit(bench)  # the base comes alive on the same beat (YardSite: the bin bay's lamp)
	if scraps:
		scraps.visible = not ok
	for pair: Array in [[upper, up_xf], [drawer, dr_xf]]:
		var n: Node3D = pair[0]
		if n == null:
			continue
		if animate and n.is_inside_tree():
			n.create_tween().tween_property(n, "transform", pair[1], 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			n.transform = pair[1]


# Yard street lamp (local: base at the origin, light under the head).
const LAMP_HEAD_Y: float = 3.62
const LAMP_GLASS_Y: float = LAMP_HEAD_Y + 0.01
const SHAFT_SHADER: Shader = preload("res://systems/camp/yard_shaft.gdshader")
static var _shaft_mat: ShaderMaterial
static var _shaft_mesh: CylinderMesh


## [art4b] The warm shaft of light over a lit lantern (a child of the lamp's mesh: YardArt.set_powered
## shows and hides it with the lamp). One shared mesh and material; no light, no shadow, no collider.
static func lamp_shaft(height: float = 4.5) -> MeshInstance3D:
	if _shaft_mat == null:
		_shaft_mat = ShaderMaterial.new()
		_shaft_mat.shader = SHAFT_SHADER
		_shaft_mat.set_shader_parameter("height", height)
		_shaft_mesh = CylinderMesh.new()
		_shaft_mesh.top_radius = 0.62
		_shaft_mesh.bottom_radius = 0.2
		_shaft_mesh.height = height
		_shaft_mesh.radial_segments = 14
		_shaft_mesh.rings = 1
		_shaft_mesh.cap_top = false
		_shaft_mesh.cap_bottom = false
	var m := MeshInstance3D.new()
	m.name = "Shaft"
	m.mesh = _shaft_mesh
	m.material_override = _shaft_mat
	m.position = Vector3(0, LAMP_HEAD_Y + 0.25 + height * 0.5, 0)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visible = false
	m.set_meta("yard_shaft", true)
	m.set_meta("no_collide", true)
	return m


static func street_lamp() -> Kit:
	# [art4] An old cast post with a caged lantern (the light sits under the head, on the post's
	# axis, as before), and a small relay box and antenna strapped on later.
	var k := Kit.new()
	k.lantern = true
	k.cyl(0.3, 0.1, Vector3(0, 0.05, 0), DARK, Vector3.ZERO, 0.02, 8)
	k.cyl(0.2, 0.34, Vector3(0, 0.27, 0), ENAMEL_D, Vector3.ZERO, 0.03, 8, "paint", 0.12)
	for a: int in 8:
		k.bolt(Vector3(cos(a * TAU / 8 + 0.39) * 0.25, 0.105, sin(a * TAU / 8 + 0.39) * 0.25), Vector3.UP)
	k.hazard(Vector3(0.17, 0.36, 0.17), Vector3(0, 0.64, 0))
	k.cyl(0.07, 2.9, Vector3(0, 1.95, 0), ENAMEL_D, Vector3.ZERO, 0.012, 12, "paint", 0.052)
	for y: float in [0.86, 2.2, 3.36]:
		k.cyl(0.085, 0.05, Vector3(0, y, 0), GUNMETAL, Vector3.ZERO, 0.012, 12)
	# Relay box with its status LED, a strap round the post, a stub antenna.
	k.box(Vector3(0.18, 0.28, 0.12), Vector3(0, 1.35, 0.11), CREAM, Vector3.ZERO, 0.02)
	k.box(Vector3(0.13, 0.19, 0.012), Vector3(0, 1.33, 0.175), CREAM.darkened(0.12), Vector3.ZERO, 0.004)
	k.glow_box(Vector3(0.025, 0.025, 0.015), Vector3(0.05, 1.455, 0.172), MINT)
	k.cyl(0.075, 0.03, Vector3(0, 1.42, 0), STEEL, Vector3.ZERO, 0.006, 12)
	k.cyl(0.075, 0.03, Vector3(0, 1.27, 0), STEEL, Vector3.ZERO, 0.006, 12)
	k.pipe(Vector3(0.06, 1.48, 0.1), Vector3(0.06, 1.9, 0.1), 0.006, STEEL, false)
	k.cable([Vector3(0, 1.22, 0.12), Vector3(0.02, 0.8, 0.09), Vector3(0.05, 0.4, 0.12), Vector3(0.2, 0.05, 0.22)], 0.012)
	# Head: a bracket collar, the lantern's base ring, a glass drum in a cage of bars, a vented cap.
	k.cyl(0.1, 0.1, Vector3(0, 3.45, 0), GUNMETAL, Vector3.ZERO, 0.02, 12)
	k.cyl(0.2, 0.04, Vector3(0, LAMP_HEAD_Y - 0.13, 0), ENAMEL_D, Vector3.ZERO, 0.012, 16)
	k.glow_cyl(0.15, 0.24, Vector3(0, LAMP_GLASS_Y, 0), Color(1.0, 0.72, 0.35), Vector3.ZERO, 14)
	for a: int in 6:
		var d := Vector3(cos(a * TAU / 6.0), 0, sin(a * TAU / 6.0)) * 0.18
		k.pipe(d + Vector3(0, LAMP_HEAD_Y - 0.12, 0), d + Vector3(0, LAMP_HEAD_Y + 0.15, 0), 0.009, DARK, false)
	k.ring(0.18, 0.009, Vector3(0, LAMP_GLASS_Y, 0), DARK, Vector3(90, 0, 0))
	k.cyl(0.27, 0.1, Vector3(0, LAMP_HEAD_Y + 0.2, 0), ENAMEL_D, Vector3.ZERO, 0.02, 16, "paint", 0.1)
	k.cyl(0.09, 0.06, Vector3(0, LAMP_HEAD_Y + 0.28, 0), GUNMETAL, Vector3.ZERO, 0.015, 10)
	k.cyl(0.03, 0.06, Vector3(0, LAMP_HEAD_Y + 0.34, 0), BRASS, Vector3.ZERO, 0.01, 8)
	return k


# Generator (local: skid on the ground, long side along X).
static func generator() -> Kit:
	# [art4b] An old harbour diesel set on an I-beam skid, kept running by hand: the engine block
	# with its finned head half under a hinged cowl, the alternator drum, a radiator and fan guard
	# at the +X end, a strapped fuel tank, a lagged exhaust with a rain flap, rubber hoses; and the
	# new part: a power cell banded to the frame and feeding the old control box (LEDs dark until it runs).
	var k := Kit.new()
	var patch := Color(0.6, 0.6, 0.56)
	for z: float in [-0.32, 0.32]:  # skid: two I-beams, lifting eyes, cross members
		k.ibeam_x(Vector3(0, 0.07, z), 1.44, 0.14, 0.1, DARK)
		for x: float in [-0.64, 0.64]:
			k.ring(0.035, 0.012, Vector3(x, 0.17, z), GUNMETAL, Vector3.ZERO, 10)
	for x: float in [-0.5, 0.1, 0.6]:
		k.box(Vector3(0.06, 0.05, 0.66), Vector3(x, 0.115, 0), GUNMETAL, Vector3.ZERO, 0.006)
	k.hazard(Vector3(0.22, 0.1, 0.012), Vector3(0.6, 0.07, 0.376))
	k.hazard(Vector3(0.22, 0.1, 0.012), Vector3(-0.6, 0.07, 0.376))
	# Engine block and head (bare cast iron), the sump, the finned head, injector lines.
	k.box(Vector3(0.52, 0.36, 0.4), Vector3(0.12, 0.36, 0), GUNMETAL, Vector3.ZERO, 0.03)
	k.box(Vector3(0.44, 0.08, 0.32), Vector3(0.12, 0.17, 0), DARK, Vector3.ZERO, 0.02)
	k.box(Vector3(0.5, 0.14, 0.3), Vector3(0.12, 0.61, 0), GUNMETAL, Vector3.ZERO, 0.02)
	for i: int in 7:
		k.box(Vector3(0.016, 0.16, 0.34), Vector3(-0.09 + i * 0.07, 0.61, 0), DARK, Vector3.ZERO, 0.004)
	for i: int in 3:
		k.pipe(Vector3(-0.02 + i * 0.14, 0.69, 0.1), Vector3(-0.02 + i * 0.14, 0.76, 0.17), 0.008, BRASS, false)
		k.bolt(Vector3(-0.02 + i * 0.14, 0.69, -0.08), Vector3.UP, STEEL, 0.016)
	k.cyl(0.06, 0.12, Vector3(0.12, 0.42, 0.24), ORANGE, Vector3(90, 0, 0), 0.015, 12)  # oil filter
	# A hinged cowl over the far side of the engine, propped a hand's width open.
	k.push(ProcMesh.xf(Vector3(0.12, 0.72, -0.2), Vector3(-16, 0, 0)))
	k.box(Vector3(0.6, 0.016, 0.3), Vector3(0, 0, 0.13), TEAL, Vector3.ZERO, 0.004)
	k.box(Vector3(0.6, 0.36, 0.016), Vector3(0, -0.18, -0.02), TEAL, Vector3.ZERO, 0.004)
	k.pop()
	k.vent(0.4, 0.2, Vector3(0.12, 0.5, -0.275), TEAL_D, Vector3(-16, 180, 0), 4)
	for x: float in [-0.12, 0.36]:
		k.cyl(0.014, 0.07, Vector3(x, 0.725, -0.2), GUNMETAL, Vector3(0, 0, 90), 0.003, 8)
	k.box(Vector3(0.2, 0.14, 0.012), Vector3(0.24, 0.36, 0.208), patch, Vector3(0, 0, 4), 0.003)  # a gasket-plate repair
	k.bolts4(Vector3(0.24, 0.36, 0.215), Vector3(0.08, 0, 0), Vector3(0, 0.05, 0), Vector3.BACK, STEEL, 0.01)
	# Alternator drum on the -X end of the crank, its terminal box.
	k.cyl(0.19, 0.3, Vector3(-0.3, 0.38, 0), TEAL, Vector3(0, 0, 90), 0.03, 16)
	for x: float in [-0.42, -0.18]:
		k.cyl(0.2, 0.025, Vector3(x, 0.38, 0), GUNMETAL, Vector3(0, 0, 90), 0.006, 16)
	k.box(Vector3(0.16, 0.08, 0.14), Vector3(-0.3, 0.6, 0), DARK, Vector3.ZERO, 0.012)
	# Radiator with a wire fan guard at the +X end, top hose back to the head.
	k.box(Vector3(0.08, 0.52, 0.56), Vector3(0.6, 0.46, 0), GUNMETAL, Vector3.ZERO, 0.012)
	for i: int in 9:
		k.box(Vector3(0.012, 0.44, 0.022), Vector3(0.645, 0.46, -0.22 + i * 0.055), DARK, Vector3.ZERO, 0.003)
	k.ring(0.2, 0.008, Vector3(0.655, 0.46, 0), STEEL, Vector3(0, 90, 0), 16)
	k.ring(0.1, 0.008, Vector3(0.655, 0.46, 0), STEEL, Vector3(0, 90, 0), 12)
	k.cyl(0.03, 0.03, Vector3(0.6, 0.74, 0.12), BRASS, Vector3.ZERO, 0.008, 8)
	k.cable([Vector3(0.56, 0.66, -0.12), Vector3(0.48, 0.72, -0.1), Vector3(0.4, 0.66, -0.06)], 0.024)
	k.cable([Vector3(0.56, 0.26, 0.14), Vector3(0.48, 0.22, 0.2), Vector3(0.36, 0.28, 0.2)], 0.022)
	# Fuel tank on a saddle above the alternator: straps, a brass cap, a sight tube, a fuel line.
	k.cyl(0.15, 0.56, Vector3(-0.22, 0.88, 0), CREAM, Vector3(0, 0, 90), 0.04, 16)
	for x: float in [-0.38, -0.06]:
		k.cyl(0.156, 0.03, Vector3(x, 0.88, 0), GUNMETAL, Vector3(0, 0, 90), 0.005, 16)
		k.box(Vector3(0.04, 0.2, 0.3), Vector3(x, 0.72, 0), GUNMETAL, Vector3.ZERO, 0.008)
	k.cyl(0.04, 0.04, Vector3(-0.1, 1.04, 0), BRASS, Vector3.ZERO, 0.01, 10)
	k.pipe(Vector3(-0.5, 0.8, 0.1), Vector3(-0.5, 0.96, 0.1), 0.008, STEEL, false)
	k.cable([Vector3(0.05, 0.8, 0.05), Vector3(0.14, 0.76, 0.14), Vector3(0.2, 0.7, 0.16)], 0.01, BRASS)
	k.decal("warn", Vector2(0.12, 0.12), Vector3(-0.22, 0.88, 0.152))
	# Tube frame, dented, with a bolted splint on one upright.
	for z: float in [-0.36, 0.36]:
		k.pipe(Vector3(-0.62, 0.14, z), Vector3(-0.62, 1.16, z), 0.022, GUNMETAL, false)
		k.pipe(Vector3(0.68, 0.14, z), Vector3(0.68, 1.16, z), 0.022, GUNMETAL, false)
		k.pipe(Vector3(-0.62, 1.16, z), Vector3(0.68, 1.16, z), 0.022, GUNMETAL, false)
	k.pipe(Vector3(-0.62, 1.16, -0.36), Vector3(-0.62, 1.16, 0.36), 0.022, GUNMETAL, false)
	k.pipe(Vector3(0.68, 1.16, -0.36), Vector3(0.68, 1.16, 0.36), 0.022, GUNMETAL, false)
	k.box(Vector3(0.05, 0.3, 0.012), Vector3(0.68, 0.7, 0.385), patch, Vector3.ZERO, 0.003)
	for y: float in [0.58, 0.82]:
		k.cyl(0.03, 0.02, Vector3(0.68, y, 0.36), STEEL, Vector3.ZERO, 0.004, 10)
	# Control box at the -X end: an old enamel cabinet, a dial, a breaker lever, LEDs.
	k.box(Vector3(0.1, 0.46, 0.5), Vector3(-0.56, 0.5, 0), CREAM, Vector3.ZERO, 0.014)
	k.box(Vector3(0.012, 0.4, 0.44), Vector3(-0.614, 0.5, 0), CREAM.darkened(0.1), Vector3.ZERO, 0.003)
	for z: float in [-0.19, 0.19]:
		k.cyl(0.012, 0.06, Vector3(-0.6, 0.68, z), GUNMETAL, Vector3(90, 0, 0), 0.003, 8)
	k.cyl(0.075, 0.02, Vector3(-0.622, 0.6, 0.11), BRASS, Vector3(0, 0, 90), 0.006, 16)
	k.cyl(0.062, 0.022, Vector3(-0.625, 0.6, 0.11), Color(0.9, 0.88, 0.8), Vector3(0, 0, 90), 0.004, 16)
	k.box(Vector3(0.008, 0.05, 0.01), Vector3(-0.638, 0.615, 0.12), RED, Vector3(30, 0, 0), 0.002)
	k.glow_box(Vector3(0.014, 0.03, 0.03), Vector3(-0.622, 0.62, -0.06), MINT)
	k.glow_box(Vector3(0.014, 0.03, 0.03), Vector3(-0.622, 0.62, -0.13), AMBER)
	k.box(Vector3(0.03, 0.06, 0.1), Vector3(-0.63, 0.4, -0.1), DARK, Vector3.ZERO, 0.008)
	k.box(Vector3(0.05, 0.1, 0.025), Vector3(-0.66, 0.44, -0.1), RED, Vector3(0, 0, 25), 0.008)  # breaker lever
	k.decal("power", Vector2(0.12, 0.12), Vector3(-0.622, 0.4, 0.12), Vector3(0, -90, 0))
	# Exhaust: a lagged riser, a muffler, a rain flap.
	k.pipe(Vector3(0.36, 0.6, -0.14), Vector3(0.5, 0.9, -0.2), 0.03, DARK, false)
	k.pipe(Vector3(0.5, 0.9, -0.2), Vector3(0.5, 1.46, -0.2), 0.032, DARK, false)
	k.cyl(0.07, 0.3, Vector3(0.5, 1.1, -0.2), GUNMETAL, Vector3.ZERO, 0.02, 12)
	k.box(Vector3(0.09, 0.008, 0.09), Vector3(0.5, 1.48, -0.19), GUNMETAL, Vector3(25, 0, 0), 0.002)
	# The new part: a power cell banded to the frame, its thick cable into the control box.
	k.box(Vector3(0.3, 0.2, 0.2), Vector3(0.2, 0.98, 0.16), DARK, Vector3.ZERO, 0.03)
	for x: float in [0.1, 0.3]:
		k.box(Vector3(0.025, 0.22, 0.22), Vector3(x, 0.98, 0.16), STEEL, Vector3.ZERO, 0.004)
	k.glow_box(Vector3(0.14, 0.03, 0.01), Vector3(0.2, 1.0, 0.262), CYAN)
	k.glow_box(Vector3(0.025, 0.025, 0.01), Vector3(0.1, 0.94, 0.262), MINT)
	k.cable([Vector3(0.05, 0.98, 0.16), Vector3(-0.2, 1.1, 0.22), Vector3(-0.5, 0.9, 0.26), Vector3(-0.56, 0.72, 0.2)], 0.02, ORANGE)
	# Power cable off toward the lean-to.
	k.cable([Vector3(-0.6, 0.3, 0.2), Vector3(-0.75, 0.16, 0.3), Vector3(-0.95, 0.03, 0.35), Vector3(-1.5, 0.03, 0.6)], 0.028)
	k.light(Vector3(-0.8, 0.62, -0.1), MINT, 0.25, 0.9)
	return k


# --- The trash bin (automation/depot.gd) ------------------------------------------------------------

## The bin's body for a level: {root: Node3D, size: Vector3 (collider), mouth_y, ram (Node3D or
## null), fill: [pos, scale] for the junk heap}. L1 a dented, rusty wheelie bin with its lid
## flopped open; L2 a fresh green skip; L3 ribs, rail and an amber beacon; L4 a compactor frame
## and ram; L5 a clean white smart shell with a thin cyan seam.
static func bin_body(l: int) -> Dictionary:
	if l <= 1:
		return _wheelie()
	return _skip(l)


static func _wheelie() -> Dictionary:
	# [art4] An old steel tipping bin on castors: dented, chipped dark green paint, a welded patch,
	# its lid thrown back; and the tech bolted on later: a sensor pod on a bracket with its cable
	# (dark: nothing is lit until the yard has power).
	var k := Kit.new()
	var col: Color = ENAMEL_D  # [art-bases] the dented bin found at landing is old-town street furniture
	var patch := Color(0.6, 0.6, 0.56)
	var w: float = 0.86
	var d: float = 0.92
	k.box(Vector3(w * 0.86, 0.06, d * 0.86), Vector3(0, 0.2, 0), GUNMETAL, Vector3.ZERO, 0.012)  # chassis
	for i: int in 3:  # the hopper flares toward the top
		var f: float = 0.88 + 0.06 * i
		k.box(Vector3(w * f, 0.33, d * f), Vector3(0, 0.39 + i * 0.3, 0), col, Vector3.ZERO, 0.02)
	for s: float in [-1.0, 1.0]:  # pressed ribs on the sides, stiffeners front and back
		for z: float in [-0.25, 0.0, 0.25]:
			k.box(Vector3(0.03, 0.8, 0.07), Vector3(s * (w * 0.5 + 0.005), 0.66, z), col.darkened(0.12), Vector3(0, 0, -s * 3.0), 0.01)
		for x: float in [-0.24, 0.24]:
			k.box(Vector3(0.07, 0.8, 0.03), Vector3(x, 0.66, s * (d * 0.5 + 0.005)), col.darkened(0.12), Vector3(s * 3.0, 0, 0), 0.01)
	k.box(Vector3(w + 0.1, 0.05, d + 0.1), Vector3(0, 1.15, 0), GUNMETAL, Vector3.ZERO, 0.012)  # rolled rim, worn bare
	k.hazard(Vector3(w + 0.06, 0.08, 0.02), Vector3(0, 1.07, d * 0.5 + 0.045))
	k.box(Vector3(0.36, 0.28, 0.05), Vector3(0.15, 0.6, d * 0.5 - 0.005), col.darkened(0.3), Vector3(-9, 11, 7), 0.02)  # the dent
	k.box(Vector3(0.3, 0.24, 0.012), Vector3(-0.2, 0.74, d * 0.5 + 0.02), patch, Vector3(3, 0, -4), 0.003)  # welded patch
	k.bolts4(Vector3(-0.2, 0.74, d * 0.5 + 0.028), Vector3(0.12, 0, 0), Vector3(0, 0.09, 0), Vector3.BACK, GUNMETAL, 0.012)
	k.decal("label_scrap", Vector2(0.46, 0.115), Vector3(0.06, 0.4, d * 0.5 * 0.9 + 0.006))
	# Lid thrown back over its hinge bar.
	k.pipe(Vector3(-w * 0.46, 1.19, -d * 0.5 - 0.05), Vector3(w * 0.46, 1.19, -d * 0.5 - 0.05), 0.022, GUNMETAL, false)
	k.push(ProcMesh.xf(Vector3(0, 1.19, -d * 0.5 - 0.06), Vector3(-116, 0, 4)))
	k.box(Vector3(w + 0.1, 0.025, d + 0.04), Vector3(0, 0, d * 0.5 + 0.03), col.lightened(0.03), Vector3.ZERO, 0.008)
	for x: float in [-0.25, 0.25]:
		k.box(Vector3(0.06, 0.03, d * 0.8), Vector3(x, 0.025, d * 0.5 + 0.03), col.darkened(0.12), Vector3.ZERO, 0.008)
	k.box(Vector3(0.24, 0.03, 0.05), Vector3(0, 0.03, d + 0.02), STEEL, Vector3.ZERO, 0.008)  # lid handle
	k.pop()
	# Tow bar and four castors.
	for s: float in [-1.0, 1.0]:
		k.pipe(Vector3(s * 0.2, 0.2, d * 0.42), Vector3(s * 0.2, 0.5, d * 0.5 + 0.16), 0.018, GUNMETAL, false)
	k.pipe(Vector3(-0.2, 0.5, d * 0.5 + 0.16), Vector3(0.2, 0.5, d * 0.5 + 0.16), 0.02, STEEL, false)
	for x: float in [-w * 0.36, w * 0.36]:
		for z: float in [-d * 0.36, d * 0.36]:
			k.box(Vector3(0.07, 0.07, 0.1), Vector3(x, 0.14, z), GUNMETAL, Vector3.ZERO, 0.01)
			k.cyl(0.085, 0.05, Vector3(x, 0.085, z), RUBBER, Vector3(0, 0, 90), 0.015, 12)
			k.cyl(0.035, 0.06, Vector3(x, 0.085, z), STEEL, Vector3(0, 0, 90), 0.008, 8)
	# The sensor pod: a later fit on a bracket at the rim, its cable tied down the side.
	k.box(Vector3(0.04, 0.34, 0.04), Vector3(w * 0.5 + 0.04, 1.3, d * 0.3), GUNMETAL, Vector3.ZERO, 0.008)
	k.box(Vector3(0.15, 0.11, 0.13), Vector3(w * 0.5 + 0.0, 1.5, d * 0.3), CREAM, Vector3(0, 0, 12), 0.025)
	k.box(Vector3(0.012, 0.07, 0.09), Vector3(w * 0.5 - 0.075, 1.485, d * 0.3), DARK, Vector3(0, 0, 12), 0.004, "glass")
	k.glow_box(Vector3(0.02, 0.02, 0.02), Vector3(w * 0.5 + 0.03, 1.565, d * 0.3 + 0.03), MINT)
	k.cable([Vector3(w * 0.5 + 0.06, 1.44, d * 0.3), Vector3(w * 0.5 + 0.07, 1.0, d * 0.22), Vector3(w * 0.5 + 0.03, 0.5, d * 0.1), Vector3(w * 0.42, 0.24, 0.0)], 0.012)
	# Junk that missed: a crushed can and a bag at the foot.
	k.cyl(0.04, 0.06, Vector3(0.5, 0.03, 0.62), RED.darkened(0.15), Vector3(90, 30, 0), 0.01, 8)
	k.box(Vector3(0.26, 0.22, 0.24), Vector3(-0.6, 0.11, 0.44), DARK.lightened(0.05), Vector3(0, 20, 8), 0.08)
	var root := Node3D.new()
	root.name = "Wheelie"
	root.rotation = Vector3(0.0, 0.18, deg_to_rad(-2.0))  # a little crooked
	root.add_child(k.mi(0.72, "Body"))
	return {"root": root, "size": Vector3(w + 0.1, 1.25, d + 0.1), "mouth_y": 1.43, "ram": null,
		"fill": [Vector3(0, 1.12, 0), Vector3(0.4, 0.3, 0.42)]}


static func _skip(l: int) -> Dictionary:
	var smart: bool = l >= 5
	var body_col: Color = CREAM if smart else TEAL  # [art-bases] Settler livery (was a green skip)
	var trim: Color = TEAL if smart else YELLOW
	var k := Kit.new()
	var w: float = 2.6
	var d: float = 1.6
	var h: float = 1.25
	for z: float in [-0.5, 0.5]:  # skids
		k.box(Vector3(w * 0.84, 0.1, 0.16), Vector3(0, 0.05, z), DARK)
	k.box(Vector3(w * 0.8, 0.1, d - 0.04), Vector3(0, 0.13, 0), body_col.darkened(0.25))
	# Stepped trapezoid front and back walls, sloped ends.
	for i: int in 3:
		var bw: float = w * (0.86 + 0.07 * i)
		var y: float = 0.15 + h / 3.0 * (i + 0.5)
		for s: float in [-1.0, 1.0]:
			k.box(Vector3(bw, h / 3.0 + 0.02, 0.08), Vector3(0, y, s * d * 0.5), body_col, Vector3.ZERO, 0.025)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.08, h * 1.06, d), Vector3(s * w * 0.45, h * 0.5 + 0.12, 0), body_col.darkened(0.08), Vector3(0, 0, -s * 12.0), 0.03)
		k.hazard(Vector3(0.1, 0.2, d + 0.02), Vector3(s * (w * 0.45 + 0.13), h * 0.98, 0), Vector3(0, 0, -s * 12.0), trim)
		for z: float in [-0.5, 0.5]:  # lifting lugs
			k.cyl(0.08, 0.1, Vector3(s * (w * 0.5 + 0.02), h * 0.7, z), GUNMETAL, Vector3(0, 0, 90), 0.02, 10)
			k.cyl(0.035, 0.18, Vector3(s * (w * 0.5 + 0.04), h * 0.7, z), STEEL, Vector3(0, 0, 90), 0.008, 8)
	var rib_sides: Array = [1.0, -1.0] if l >= 3 else [1.0]
	for s: float in rib_sides:
		for x: float in [-0.9, 0.0, 0.9]:
			k.box(Vector3(0.1, h, 0.08), Vector3(x, h * 0.5 + 0.15, s * (d * 0.5 + 0.05)), body_col.darkened(0.12), Vector3.ZERO, 0.025)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(w + 0.1, 0.1, 0.14), Vector3(0, h + 0.17, s * (d * 0.5 + 0.03)), trim if l >= 3 else body_col.darkened(0.18), Vector3.ZERO, 0.03)
	for x: float in [-1.15, -0.45, 0.45, 1.15]:
		k.bolt(Vector3(x, h + 0.17, d * 0.5 + 0.1), Vector3.BACK)
	k.decal("label_scrap", Vector2(0.7, 0.18), Vector3(-0.45, h * 0.66, d * 0.5 + 0.045))
	k.decal("warn", Vector2(0.26, 0.26), Vector3(0.45, h * 0.66, d * 0.5 + 0.045))
	k.decal("num_0%d" % mini(l, 6), Vector2(0.22, 0.22), Vector3(-0.45, h * 0.36, d * 0.5 + 0.045))
	var top: float = h
	if l == 3 or l == 4:
		k.cyl(0.09, 0.08, Vector3(w * 0.5 - 0.15, h + 0.26, d * 0.5 - 0.1), DARK, Vector3.ZERO, 0.02, 12)
		k.glow_cyl(0.07, 0.12, Vector3(w * 0.5 - 0.15, h + 0.36, d * 0.5 - 0.1), AMBER, Vector3.ZERO, 12)
		k.cyl(0.075, 0.03, Vector3(w * 0.5 - 0.15, h + 0.435, d * 0.5 - 0.1), DARK, Vector3.ZERO, 0.01, 12)
	var ram_node: Node3D = null
	if l >= 4:
		var col_c: Color = CREAM if smart else TEAL_D
		for s: float in [-1.0, 1.0]:
			var x: float = s * (w * 0.5 + 0.12)
			k.box(Vector3(0.36, 0.08, 0.36), Vector3(x, 0.04, -0.1), GUNMETAL)
			k.box(Vector3(0.17, 2.5, 0.22), Vector3(x, 1.25, -0.1), col_c)
			k.hazard(Vector3(0.18, 0.5, 0.23), Vector3(x, 0.45, -0.1), Vector3.ZERO, trim)
			k.bolts4(Vector3(x, 0.08, -0.1), Vector3(0.13, 0, 0), Vector3(0, 0, 0.13), Vector3.UP)
		k.box(Vector3(w + 0.5, 0.24, 0.3), Vector3(0, 2.5, -0.1), col_c)
		k.box(Vector3(w + 0.3, 0.06, 0.32), Vector3(0, 2.62, -0.1), trim)
		k.cyl(0.12, 0.5, Vector3(0, 2.15, -0.1), GUNMETAL, Vector3.ZERO, 0.03, 14)
		k.pipe(Vector3(0.16, 2.35, -0.1), Vector3(0.16, 2.0, -0.1), 0.02, RUBBER, false)
		var rk := Kit.new()
		rk.box(Vector3(w * 0.7, 0.12, d * 0.6), Vector3.ZERO, Color(0.85, 0.87, 0.88) if smart else YELLOW, Vector3.ZERO, 0.035)
		rk.hazard(Vector3(w * 0.7 + 0.01, 0.05, 0.05), Vector3(0, 0, d * 0.3), Vector3.ZERO, trim)
		rk.cyl(0.05, 0.8, Vector3(0, 0.42, 0), STEEL, Vector3.ZERO, 0.01, 12)
		rk.bolts4(Vector3(0, 0.06, 0), Vector3(w * 0.3, 0, 0), Vector3(0, 0, d * 0.24), Vector3.UP)
		ram_node = rk.mi(0.1 if smart else 0.3, "Ram")
		ram_node.position = Vector3(0, 1.95, -0.1)
		top = 2.6
	if smart:
		k.glow_box(Vector3(w + 0.02, 0.03, 0.02), Vector3(0, h - 0.14, d * 0.5 + 0.1), CYAN)
		k.box(Vector3(0.44, 0.3, 0.06), Vector3(0.45, h * 0.32, d * 0.5 + 0.06), DARK)
		k.glow_box(Vector3(0.36, 0.22, 0.02), Vector3(0.45, h * 0.32, d * 0.5 + 0.095), CYAN)
		k.cyl(0.1, 0.08, Vector3(0, 2.7, -0.1), CREAM, Vector3.ZERO, 0.03, 14)
		k.glow_cyl(0.06, 0.04, Vector3(0, 2.76, -0.1), CYAN, Vector3.ZERO, 12)
	var root := Node3D.new()
	root.name = "Skip"
	var body: MeshInstance3D = k.mi(0.05 if smart else (0.32 if l == 2 else 0.2), "Body")
	root.add_child(body)
	if ram_node:
		root.add_child(ram_node)
	set_powered(root, true)
	return {"root": root, "size": Vector3(w, top + 0.2 if l >= 4 else h + 0.2, d), "mouth_y": h + 0.4, "ram": ram_node,
		"fill": [Vector3(0, h * 0.55, 0), Vector3(1.15, 0.5, 0.7)]}


## A guidance mark, independent of the scale's power. Draw the glow with the stripe
## so the green rim also reads in daylight and without a bloom pass on Low.
static var _deposit_rim: PlaneMesh


static func _deposit_border(side: float) -> MeshInstance3D:
	if _deposit_rim == null:
		var mat := ShaderMaterial.new()
		mat.shader = Shader.new()
		mat.shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
void fragment() {
	vec2 p = abs(UV - vec2(0.5)) * 1.2;
	float d = abs(max(p.x, p.y) - 0.47);
	float aa = clamp(fwidth(d), 0.001, 0.02);
	float core = 1.0 - smoothstep(0.017 - aa, 0.017 + aa, d);
	float halo = exp(-d * d * 420.0);
	ALBEDO = mix(vec3(0.01, 0.9, 0.09), vec3(0.19, 1.0, 0.35), core);
	ALPHA = max(core, 0.66 * halo);
}
"""
		_deposit_rim = PlaneMesh.new()
		_deposit_rim.size = Vector2.ONE * 1.2
		_deposit_rim.material = mat
	var rim := MeshInstance3D.new()
	rim.name = "DepositBorder"
	rim.mesh = _deposit_rim
	rim.scale = Vector3(side, 1.0, side)
	rim.position.y = 0.112  # just above the four corner bumpers
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rim.set_meta("no_collide", true)
	return rim


## The weigh plate (radius = half its width): tread panels, a drain grate, hazard border, bumpers.
## Stays under 10 cm so bales and robots roll over it.
static func depot_pad(radius: float) -> MeshInstance3D:
	var k := Kit.new()
	var s: float = radius * 1.9
	k.box(Vector3(s, 0.07, s), Vector3(0, 0.035, 0), GUNMETAL, Vector3.ZERO, 0.02)  # [art4] a steel weigh plate, not pale paint
	var q: float = s * 0.5 - 0.22
	for ix: float in [-1.0, 1.0]:
		for iz: float in [-1.0, 1.0]:
			var c := Vector3(ix * q * 0.5 + ix * 0.04, 0.075, iz * q * 0.5 + iz * 0.04)
			k.box(Vector3(q - 0.06, 0.02, q - 0.06), c, GUNMETAL, Vector3.ZERO, 0.008)
			for t: int in 5:  # tread bars
				k.box(Vector3(q - 0.2, 0.016, 0.05), c + Vector3(0, 0.014, -q * 0.36 + t * q * 0.18), STEEL, Vector3(0, 45.0 * ix * iz, 0), 0.008)
			k.bolts4(c + Vector3(0, 0.01, 0), Vector3(q * 0.5 - 0.07, 0, 0), Vector3(0, 0, q * 0.5 - 0.07), Vector3.UP, STEEL, 0.018)
	k.box(Vector3(0.5, 0.02, 0.5), Vector3(0, 0.075, 0), DARK, Vector3.ZERO, 0.008)  # drain grate
	for t: int in 5:
		k.box(Vector3(0.42, 0.02, 0.03), Vector3(0, 0.085, -0.16 + t * 0.08), GUNMETAL, Vector3.ZERO, 0.005)
	for r: int in 4:  # hazard border
		k.push(Transform3D(Basis(Vector3.UP, r * PI * 0.5), Vector3.ZERO))
		k.hazard(Vector3(s - 0.3, 0.025, 0.14), Vector3(0, 0.075, s * 0.5 - 0.1))
		k.box(Vector3(0.24, 0.09, 0.24), Vector3(s * 0.5 - 0.1, 0.06, s * 0.5 - 0.1), YELLOW, Vector3.ZERO, 0.03)  # corner bumper
		k.pop()
	k.decal("chevrons", Vector2(1.0, 0.32), Vector3(0, 0.09, -s * 0.5 + 0.38), Vector3(-90, 0, 0))
	k.decal("arrow", Vector2(0.5, 0.5), Vector3(0, 0.09, s * 0.5 - 0.5), Vector3(-90, 180, 0))
	var m: MeshInstance3D = k.mi(0.35, "Plate")
	m.add_child(_deposit_border(s))
	return m


## The scale post beside the plate: a teal column with a cream dial cabinet and an amber lamp
## (lit from bin level 2: the dented bin is just a bin). Origin at the post's foot.
const SCALE_DIAL_Y: float = 1.45


static func depot_scale() -> MeshInstance3D:
	var k := Kit.new()
	k.box(Vector3(0.34, 0.06, 0.34), Vector3(0, 0.03, 0), GUNMETAL)
	k.bolts4(Vector3(0, 0.06, 0), Vector3(0.12, 0, 0), Vector3(0, 0, 0.12), Vector3.UP)
	k.box(Vector3(0.14, 1.24, 0.14), Vector3(0, 0.64, 0), TEAL)
	k.hazard(Vector3(0.15, 0.3, 0.15), Vector3(0, 0.3, 0))
	k.box(Vector3(0.54, 0.54, 0.18), Vector3(0, SCALE_DIAL_Y, 0), CREAM, Vector3.ZERO, 0.05)
	k.box(Vector3(0.58, 0.07, 0.2), Vector3(0, SCALE_DIAL_Y - 0.28, 0), TEAL_D, Vector3.ZERO, 0.025)
	k.cyl(0.21, 0.04, Vector3(0, SCALE_DIAL_Y, 0.09), BRASS, Vector3(90, 0, 0), 0.012, 24)
	k.cyl(0.18, 0.03, Vector3(0, SCALE_DIAL_Y, 0.1), Color(0.97, 0.96, 0.92), Vector3(90, 0, 0), 0.006, 24)
	for t: int in 9:
		var a: float = lerpf(-2.2, 2.2, t / 8.0)
		k.box(Vector3(0.012, 0.035, 0.01), Vector3(sin(a) * 0.145, SCALE_DIAL_Y + cos(a) * 0.145, 0.118), DARK, Vector3(0, 0, -rad_to_deg(a)), 0.002)
	k.cyl(0.02, 0.02, Vector3(0, SCALE_DIAL_Y, 0.125), DARK, Vector3(90, 0, 0), 0.005, 8)
	k.cyl(0.08, 0.06, Vector3(0, SCALE_DIAL_Y + 0.3, 0), DARK, Vector3.ZERO, 0.015, 12)
	k.glow_cyl(0.06, 0.08, Vector3(0, SCALE_DIAL_Y + 0.37, 0), AMBER, Vector3.ZERO, 12)
	k.light(Vector3(0, SCALE_DIAL_Y + 0.42, 0.1), AMBER, 0.35, 1.6)
	k.cable([Vector3(0.0, 1.2, -0.08), Vector3(0.0, 0.6, -0.1), Vector3(-0.05, 0.03, -0.25), Vector3(-0.4, 0.03, -0.5)], 0.02)
	return k.mi(0.3, "ScalePost")


# --- Yard ground ------------------------------------------------------------------------------------

## The yard is never a flat slab (owner): street_dressing's flat painted YardSlab is hidden and a
## kit ground patch (KitMesh.ground_patch: concrete plates with seams and cracks, kerbs, drains,
## a dirt skirt, grit, tufts; painted bays once restored) covers the 17 x 17 m yard instead,
## sunk so the plate tops sit ~2 cm proud (bales and bases don't sink in). On top: a cracked
## footing under the lean-to/bench, and grit and tufts drifted round the feet of things.
## The patch follows the hub level (YardArt.ground_for_level): repaired, then restored from L3.
const GROUND_SINK: float = 0.055
const GROUND_PALETTE: Dictionary = {"main": "cream", "accent": "teal"}  # Verdance (docs/ART_KIT.md)


static func dress_ground(world: Node3D, shack: Node3D, half: float = 8.5, feet: Array = []) -> Node3D:
	var root := Node3D.new()
	root.name = "YardGround"
	world.add_child(root)
	_hide_slab(world)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7151
	var k := Kit.new()
	var conc := Color(0.66, 0.64, 0.6)
	if shack:  # footing under the lean-to/bench (in the shack's frame), split by a crack
		k.push(world.global_transform.affine_inverse() * shack.global_transform)
		k.box(Vector3(2.0, 0.06, 2.9), Vector3(-0.92, 0.03, -0.05), conc, Vector3(0, 0, 0.3), 0.015, "concrete")
		k.box(Vector3(1.78, 0.06, 2.9), Vector3(1.0, 0.03, -0.05), conc.darkened(0.06), Vector3(0, 0, -0.4), 0.015, "concrete")
		k.box(Vector3(3.9, 0.1, 0.16), Vector3(0, 0.05, -1.42), conc.darkened(0.12), Vector3.ZERO, 0.03, "concrete")
		feet.append(shack.global_position)
		k.pop()
	var footing: MeshInstance3D = k.mi(0.3, "Footing")
	footing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(footing)
	root.add_child(_grit(rng, half, feet))
	root.add_child(_tufts(rng, half, feet))
	var hub: Node = world.get("hub") as Node
	ground_for_level(world, int(hub.get("level")) if hub else int(GameState.world.get("hub_level", 1)), half)
	return root


## Swaps the yard's kit ground patch for the hub level (cached by the kit, so cheap).
static func ground_for_level(world: Node, level: int, half: float = 8.5) -> void:
	var root: Node3D = world.get_node_or_null("YardGround") as Node3D if world else null
	if root == null:
		return
	var st: String = "restored" if level >= 3 else "repaired"
	var old: Node = root.get_node_or_null("KitGroundPatch")
	if old and str(old.get_meta("kit_state", "")) == st:
		return
	if old:
		root.remove_child(old)
		old.queue_free()
	var patch: Node3D = KitMesh.ground_patch(Vector2(half * 2.0, half * 2.0), st, 31, {"palette": GROUND_PALETTE})
	patch.name = "KitGroundPatch"
	patch.position.y = -GROUND_SINK
	patch.set_meta("kit_state", st)
	var plates: MeshInstance3D = patch.get_node_or_null("Plates") as MeshInstance3D
	if plates and plates.mesh:  # drain covers read as black holes from above: light steel instead
		for i: int in plates.mesh.get_surface_count():
			if (plates.mesh as ArrayMesh).surface_get_name(i) == "dark_steel":
				plates.set_surface_override_material(i, KitMat.steel(st, false))
	root.add_child(patch)
	_hide_slab(world)


static func _hide_slab(world: Node) -> void:
	var dressing: Node = world.get("dressing") as Node if world else null
	if dressing:
		for n: Node in dressing.find_children("YardSlab", "", true, false):
			(n as Node3D).visible = false


## Pebbles and grit: drifted along the kerb and round the feet of things, a light sprinkle elsewhere.
static func _grit(rng: RandomNumberGenerator, half: float, feet: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = bbox(Vector3(1, 0.6, 0.8), 0.25)
	var n: int = 500
	mm.instance_count = n
	for i: int in n:
		var p: Vector3 = _scatter_point(rng, half, feet, 0.15)
		var s: float = rng.randf_range(0.03, 0.09) * (1.8 if rng.randf() < 0.1 else 1.0)
		var b := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)).scaled(Vector3.ONE * s)
		mm.set_instance_transform(i, Transform3D(b, p + Vector3(0, s * 0.2, 0)))
		var g: float = rng.randf_range(0.32, 0.62)
		mm.set_instance_color(i, Color(g * rng.randf_range(1.0, 1.15), g, g * rng.randf_range(0.85, 1.0)))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Grit"
	mi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.92
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Dry grass tufts: in corners, along the kerb and against the footings.
static func _tufts(rng: RandomNumberGenerator, half: float, feet: Array) -> MultiMeshInstance3D:
	var parts: Array = []
	for b: int in 9:
		var a: float = b * TAU / 9.0 + rng.randf_range(-0.2, 0.2)
		var h: float = rng.randf_range(0.2, 0.42)
		var lean: float = rng.randf_range(12.0, 32.0)
		var col: Color = Color(0.45, 0.58, 0.24).lerp(Color(0.72, 0.66, 0.36), rng.randf())
		parts.append(ProcMesh.part(bbox(Vector3(0.035, h, 0.01), 0.004),
			Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, deg_to_rad(lean)), Vector3(cos(a), 0, sin(a)) * 0.03 + Vector3(0, h * 0.45, 0)), col))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = ProcMesh.merge(parts)
	var n: int = 120
	mm.instance_count = n
	var last := Vector3.ZERO
	for i: int in n:
		var p: Vector3 = _scatter_point(rng, half, feet, 0.2) if i % 3 == 0 else last + Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
		last = p
		var s: float = rng.randf_range(0.6, 1.4)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s)), p))
		var g: float = rng.randf_range(0.75, 1.1)
		mm.set_instance_color(i, Color(g, g, g))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Tufts"
	mi.multimesh = mm
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	return mi


## A point that prefers the yard's edge band and the feet of things (edge_bias = share at edges).
static func _scatter_point(rng: RandomNumberGenerator, half: float, feet: Array, edge_bias: float) -> Vector3:
	var r: float = rng.randf()
	if r < edge_bias:
		var t: float = rng.randf_range(-half, half)
		var inset: float = 0.15 + absf(rng.randfn(0.0, 0.35))
		match rng.randi() % 4:
			0:
				return Vector3(t, 0.012, -half + inset)
			1:
				return Vector3(half - inset, 0.012, t)
			2:
				return Vector3(t, 0.012, half - inset)
			_:
				return Vector3(-half + inset, 0.012, t)
	if r < edge_bias + 0.3 and not feet.is_empty():
		var f: Vector3 = feet[rng.randi() % feet.size()]
		var a: float = rng.randf() * TAU
		var d: float = rng.randf_range(0.6, 1.8)
		return Vector3(f.x + cos(a) * d, 0.012, f.z + sin(a) * d)
	return Vector3(rng.randf_range(-half, half), 0.012, rng.randf_range(-half, half))


# --- The Locker (systems/camp/locker_cabinet.gd; ui6 owns the gameplay) ------------------------------

## Local: front +Z, origin on the ground. About 1.2 x 2.3 x 0.7 m.
static func locker() -> Kit:
	var k := Kit.new()
	k.box(Vector3(1.3, 0.14, 0.74), Vector3(0, 0.07, 0), DARK)  # plinth
	k.hazard(Vector3(1.31, 0.06, 0.745), Vector3(0, 0.09, 0))
	k.box(Vector3(1.2, 2.0, 0.66), Vector3(0, 1.14, -0.02), TEAL, Vector3.ZERO, 0.06)
	k.box(Vector3(1.28, 0.12, 0.72), Vector3(0, 2.18, -0.02), TEAL_D, Vector3.ZERO, 0.04)  # crown
	k.box(Vector3(1.22, 0.07, 0.012), Vector3(0, 2.07, 0.318), ORANGE, Vector3.ZERO, 0.004)  # [art-bases] the Locker's one service-orange band, under the crown
	for s: float in [-1.0, 1.0]:
		var x: float = s * 0.29
		k.box(Vector3(0.54, 1.82, 0.05), Vector3(x, 1.12, 0.32), CREAM, Vector3.ZERO, 0.03)
		k.box(Vector3(0.44, 0.6, 0.02), Vector3(x, 0.62, 0.35), CREAM.darkened(0.06), Vector3.ZERO, 0.01)  # lower inset
		k.vent(0.36, 0.26, Vector3(x, 1.72, 0.345), CREAM.darkened(0.12), Vector3.ZERO, 4)
		k.box(Vector3(0.04, 0.26, 0.05), Vector3(-s * 0.04 + x - s * 0.18, 1.12, 0.37), STEEL, Vector3.ZERO, 0.015)  # handle
		k.box(Vector3(0.16, 0.06, 0.012), Vector3(x, 1.38, 0.352), TEAL_D, Vector3.ZERO, 0.005)  # name tag
		for y: float in [0.4, 1.85]:  # hinges
			k.box(Vector3(0.04, 0.1, 0.04), Vector3(s * 0.57, y, 0.33), GUNMETAL, Vector3.ZERO, 0.01)
		k.bolts4(Vector3(x, 1.12, 0.35), Vector3(0.23, 0, 0), Vector3(0, 0.86, 0), Vector3.BACK, STEEL, 0.014)
	k.glow_box(Vector3(0.018, 1.7, 0.018), Vector3(0, 1.12, 0.36), CYAN)  # status seam
	k.box(Vector3(0.3, 0.12, 0.06), Vector3(0, 1.94, 0.33), DARK, Vector3.ZERO, 0.02)  # little screen
	k.glow_box(Vector3(0.24, 0.06, 0.02), Vector3(0, 1.94, 0.36), CYAN)
	k.decal("logo", Vector2(0.22, 0.22), Vector3(0.5, 2.18, 0.33))
	# Helmet on top, coat hooks with a scarf on the side: someone's personal corner.
	k.cyl(0.2, 0.18, Vector3(0.25, 2.33, -0.05), CREAM, Vector3(0, 0, 0), 0.08, 16)
	k.box(Vector3(0.34, 0.03, 0.2), Vector3(0.25, 2.26, 0.12), TEAL_D, Vector3(-8, 0, 0), 0.01)
	k.glow_cyl(0.035, 0.03, Vector3(0.25, 2.38, 0.14), WARM, Vector3(70, 0, 0), 10)
	k.box(Vector3(0.05, 0.05, 0.5), Vector3(-0.62, 1.6, -0.02), GUNMETAL, Vector3.ZERO, 0.012)
	for z: float in [-0.15, 0.15]:
		k.cyl(0.015, 0.1, Vector3(-0.67, 1.6, z), STEEL, Vector3(0, 0, 90), 0.004, 6)
	k.box(Vector3(0.03, 0.6, 0.14), Vector3(-0.68, 1.3, -0.15), RED, Vector3(0, 0, 4), 0.012)
	k.hazard(Vector3(0.03, 0.08, 0.14), Vector3(-0.685, 1.06, -0.15), Vector3(0, 0, 4), CREAM)
	k.cable([Vector3(0.5, 2.24, -0.3), Vector3(0.62, 1.4, -0.36), Vector3(0.66, 0.2, -0.36), Vector3(0.9, 0.03, -0.3)], 0.02)
	k.light(Vector3(0, 1.4, 0.7), WARM, 0.25, 1.8)
	return k



# --- Compost press (plants/composter.gd) ---------------------------------------------------------------

## {body, drum, head} Kits. Local: front -Z; bins on the left, the seed press on the right with its
## drum at (1.0, 1.1, 0) and stamping head at (1.0, 1.15, -0.55) (their own nodes animate).
static func composter() -> Dictionary:
	var k := Kit.new()
	k.box(Vector3(2.95, 0.08, 1.05), Vector3(0.05, 0.04, 0), GUNMETAL)
	k.hazard(Vector3(2.95, 0.05, 0.07), Vector3(0.05, 0.06, -0.5))
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for bx: float in [-0.9, 0.05]:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				k.box(Vector3(0.09, 0.74, 0.09), Vector3(bx + sx * 0.42, 0.45, sz * 0.42), TEAL_D)
				k.box(Vector3(0.12, 0.04, 0.12), Vector3(bx + sx * 0.42, 0.83, sz * 0.42), TEAL)
		for y: float in [0.22, 0.44, 0.66]:
			for sz: float in [-1.0, 1.0]:
				k.box(Vector3(0.78, 0.15, 0.05), Vector3(bx, y, sz * 0.42), WOOD.darkened(rng.randf_range(0.0, 0.25)), Vector3(0, 0, rng.randf_range(-1.5, 1.5)), 0.02)
			for sx: float in [-1.0, 1.0]:
				k.box(Vector3(0.05, 0.15, 0.78), Vector3(bx + sx * 0.42, y, 0), WOOD.darkened(rng.randf_range(0.0, 0.25)), Vector3(rng.randf_range(-1.5, 1.5), 0, 0), 0.02)
		k.dome(0.38, 0.28, Vector3(bx, 0.5, 0))
		for q: int in 4:
			var a: float = rng.randf() * TAU
			k.box(Vector3(0.04, 0.1, 0.012), Vector3(bx + cos(a) * 0.15, 0.8, sin(a) * 0.15), GREEN, Vector3(rng.randf_range(-25, 25), rng.randf() * 180, 0), 0.004)
	# The press cabinet.
	k.box(Vector3(0.9, 1.0, 0.8), Vector3(1.0, 0.58, 0), GREEN, Vector3.ZERO, 0.06)
	k.box(Vector3(0.96, 0.06, 0.86), Vector3(1.0, 1.1, 0), CREAM, Vector3.ZERO, 0.025)
	k.hazard(Vector3(0.92, 0.1, 0.82), Vector3(1.0, 0.18, 0))
	k.vent(0.42, 0.34, Vector3(1.455, 0.6, 0.05), GREEN.darkened(0.2), Vector3(0, 90, 0), 4)
	k.decal("label_seeds", Vector2(0.56, 0.14), Vector3(1.0, 0.95, -0.405), Vector3(0, 180, 0))
	k.bolts4(Vector3(1.0, 0.58, -0.405), Vector3(0.4, 0, 0), Vector3(0, 0.44, 0), Vector3.FORWARD)
	for z: float in [-0.4, 0.4]:
		k.box(Vector3(0.14, 0.36, 0.06), Vector3(1.0, 1.24, z), GUNMETAL)
	# Press arm over the seed tray, the tray, the chimney, the status lamp housing.
	k.box(Vector3(0.12, 0.6, 0.12), Vector3(1.38, 1.38, -0.42), GUNMETAL)
	k.box(Vector3(0.6, 0.1, 0.3), Vector3(1.12, 1.66, -0.55), CREAM)
	k.cyl(0.08, 0.26, Vector3(1.0, 1.5, -0.55), GUNMETAL, Vector3.ZERO, 0.02, 12)
	k.box(Vector3(0.56, 0.1, 0.44), Vector3(1.0, 0.55, -0.62), ORANGE)
	for q: int in 9:
		k.box(Vector3(0.05, 0.03, 0.05), Vector3(0.82 + (q % 3) * 0.17 + rng.randf_range(-0.03, 0.03), 0.615, -0.76 + int(q / 3) * 0.12), YELLOW, Vector3(0, rng.randf() * 90, 0), 0.012)
	k.pipe(Vector3(1.3, 1.1, 0.25), Vector3(1.3, 1.7, 0.25), 0.07, GUNMETAL, true)
	k.cyl(0.1, 0.06, Vector3(1.3, 1.76, 0.25), DARK, Vector3.ZERO, 0.02, 12)
	k.cyl(0.075, 0.06, Vector3(0.65, 0.85, -0.42), DARK, Vector3(90, 0, 0), 0.015, 12)
	# Garden clutter: a sack, a leaning spade, a watering can.
	k.box(Vector3(0.42, 0.3, 0.3), Vector3(1.8, 0.15, -0.2), CREAM.darkened(0.08), Vector3(0, 25, 4), 0.1)
	k.box(Vector3(0.04, 0.95, 0.04), Vector3(-1.48, 0.48, 0.3), WOOD, Vector3(0, 0, -12), 0.012)
	k.box(Vector3(0.2, 0.26, 0.03), Vector3(-1.39, 0.1, 0.3), GUNMETAL, Vector3(0, 0, -12), 0.012)
	k.cyl(0.12, 0.24, Vector3(-1.5, 0.12, -0.5), TEAL, Vector3.ZERO, 0.03, 14)
	k.pipe(Vector3(-1.4, 0.12, -0.5), Vector3(-1.22, 0.3, -0.5), 0.02, TEAL, false)
	# [v6yard] The picture sign (a sprout) on a stalk over the bins: data/machine_art.json.
	k.box(Vector3(0.07, 0.62, 0.07), Vector3(-0.42, 1.14, 0.47), TEAL, Vector3.ZERO, 0.015)
	MachineArt.put_sign(k, "composter", Vector3(-0.42, 1.45 + float(MachineArt.sign_def("composter").get("size", 0.72)) * 0.5, 0.47), Vector3(0, 180, 0), true)
	var d := Kit.new()  # drum (axis along Z)
	d.cyl(0.25, 0.7, Vector3.ZERO, GUNMETAL, Vector3(90, 0, 0), 0.03, 16)
	for z: float in [-0.33, 0.33]:
		d.cyl(0.265, 0.05, Vector3(0, 0, z), ORANGE, Vector3(90, 0, 0), 0.012, 16)
	for i: int in 4:
		var a: float = TAU * i / 4.0
		d.box(Vector3(0.04, 0.12, 0.62), Vector3(cos(a) * 0.25, sin(a) * 0.25, 0), GREEN, Vector3(0, 0, rad_to_deg(a)), 0.012)
	var h := Kit.new()  # stamping head
	h.box(Vector3(0.4, 0.1, 0.3), Vector3.ZERO, STEEL)
	h.cyl(0.04, 0.36, Vector3(0, 0.22, 0), STEEL, Vector3.ZERO, 0.01, 10)
	h.hazard(Vector3(0.41, 0.03, 0.31), Vector3(0, -0.03, 0))
	return {"body": k, "drum": d, "head": h}


# --- CD player stand (systems/extras/radio.gd) ------------------------------------------------------

## The console the boombox sits on (top at y 0.7) with a speaker stack each side. Front +X.
static func radio_stand() -> Kit:
	var k := Kit.new()
	k.box(Vector3(0.74, 0.08, 0.94), Vector3(0, 0.04, 0), DARK, Vector3.ZERO, 0.03)
	k.hazard(Vector3(0.75, 0.04, 0.95), Vector3(0, 0.07, 0))
	k.box(Vector3(0.64, 0.6, 0.84), Vector3(0, 0.39, 0), TEAL, Vector3.ZERO, 0.06)
	k.box(Vector3(0.72, 0.06, 0.92), Vector3(0, 0.67, 0), CREAM, Vector3.ZERO, 0.03)  # top at 0.7 (the boombox)
	# Front (+X): a cream fascia with a disc slot, a lit display, a grille and a shelf of CDs.
	k.box(Vector3(0.04, 0.5, 0.74), Vector3(0.32, 0.39, 0), CREAM, Vector3.ZERO, 0.02)
	k.box(Vector3(0.02, 0.025, 0.24), Vector3(0.345, 0.58, -0.16), DARK, Vector3.ZERO, 0.008)  # disc slot
	k.cyl(0.018, 0.02, Vector3(0.345, 0.58, 0.04), RED, Vector3(0, 0, 90), 0.005, 10)  # eject
	k.box(Vector3(0.02, 0.09, 0.26), Vector3(0.345, 0.47, -0.16), DARK, Vector3.ZERO, 0.01)
	k.glow_box(Vector3(0.012, 0.06, 0.22), Vector3(0.355, 0.47, -0.16), CYAN)  # display
	k.box(Vector3(0.02, 0.2, 0.24), Vector3(0.345, 0.47, 0.2), DARK, Vector3.ZERO, 0.01)
	k.decal("grille", Vector2(0.22, 0.18), Vector3(0.357, 0.47, 0.2), Vector3(0, 90, 0))
	for i: int in 3:
		k.cyl(0.02, 0.03, Vector3(0.35, 0.33, -0.22 + i * 0.07), [ORANGE, CREAM, CREAM][i], Vector3(0, 0, 90), 0.006, 10)
	k.box(Vector3(0.16, 0.03, 0.66), Vector3(0.27, 0.2, 0), TEAL_D, Vector3.ZERO, 0.01)  # CD shelf
	for i: int in 10:
		k.box(Vector3(0.12, 0.13, 0.018), Vector3(0.28, 0.28, -0.27 + i * 0.03), [RED, YELLOW, BLUE, CREAM, GREEN, ORANGE][i % 6], Vector3(0, 0, -6 if i == 6 else 0), 0.004)
	# Back: vent and bolts (it is seen from the yard too).
	k.vent(0.4, 0.24, Vector3(-0.325, 0.42, 0), TEAL_D, Vector3(0, -90, 0), 4)
	k.bolts4(Vector3(-0.325, 0.39, 0), Vector3(0, 0, 0.36), Vector3(0, 0.24, 0), Vector3.LEFT)
	k.light(Vector3(0.5, 0.55, -0.1), CYAN, 0.2, 1.0)
	for s: float in [-1.0, 1.0]:
		var z: float = s * 0.74
		k.push(Transform3D(Basis(Vector3.UP, deg_to_rad(s * -12.0)), Vector3(0, 0, z)))
		k.box(Vector3(0.44, 0.08, 0.44), Vector3(0, 0.04, 0), DARK, Vector3.ZERO, 0.03)
		k.box(Vector3(0.38, 0.92, 0.38), Vector3(0, 0.54, 0), DARK.lightened(0.1), Vector3.ZERO, 0.05)
		k.box(Vector3(0.03, 0.86, 0.32), Vector3(0.19, 0.54, 0), TEAL, Vector3.ZERO, 0.015)  # front baffle
		for y: float in [0.34, 0.76]:
			k.cyl(0.13, 0.03, Vector3(0.21, y, 0), STEEL, Vector3(0, 0, 90), 0.008, 18)
			k.cyl(0.11, 0.03, Vector3(0.22, y, 0), RUBBER, Vector3(0, 0, 90), 0.008, 18)
			k.cyl(0.035, 0.03, Vector3(0.23, y, 0), ORANGE, Vector3(0, 0, 90), 0.006, 10)
		k.decal("grille", Vector2(0.24, 0.12), Vector3(0.207, 0.55, 0), Vector3(0, 90, 0))
		k.vent(0.24, 0.3, Vector3(-0.195, 0.6, 0), DARK, Vector3(0, -90, 0), 4)
		k.box(Vector3(0.42, 0.06, 0.42), Vector3(0, 1.02, 0), ORANGE, Vector3.ZERO, 0.02)
		k.pop()
	k.cable([Vector3(-0.3, 0.6, -0.2), Vector3(-0.32, 0.3, -0.45), Vector3(-0.2, 0.03, -0.6), Vector3(-0.1, 0.5, -0.72)], 0.014)
	k.cable([Vector3(-0.3, 0.6, 0.2), Vector3(-0.32, 0.3, 0.45), Vector3(-0.2, 0.03, 0.6), Vector3(-0.1, 0.5, 0.72)], 0.014)
	return k


# --- Robot nursery (systems/extras/nursery.gd) -------------------------------------------------------

## The garden's hard parts: a soil bed (grass via nursery_grass), segmented concrete kerbs with a
## gap on the yard side (+z), a little charging shelter at the back and a plaque post. size = SIZE.
static func nursery(size: Vector2) -> Kit:
	var k := Kit.new()
	var hx: float = size.x * 0.5
	var hz: float = size.y * 0.5
	k.box(Vector3(size.x, 0.06, size.y), Vector3(0, 0.02, 0), Color.WHITE, Vector3.ZERO, 0.01, "dirt")  # top ~5 cm: above the yard plates
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var kerb := func(a: Vector3, e: Vector3) -> void:
		var d: Vector3 = e - a
		var n: int = maxi(1, int(round(d.length() / 0.6)))
		for i: int in n:
			var c: Vector3 = a + d * ((i + 0.5) / n)
			k.box(Vector3(d.length() / n - 0.03, 0.18, 0.14), c + Vector3(0, 0.09, 0), Color.WHITE, Vector3(rng.randf_range(-1.5, 1.5), rad_to_deg(atan2(-d.z, d.x)) + rng.randf_range(-1.5, 1.5), 0), 0.035, "concrete")
	kerb.call(Vector3(-hx, 0, -hz), Vector3(hx, 0, -hz))
	kerb.call(Vector3(-hx, 0, -hz), Vector3(-hx, 0, hz))
	kerb.call(Vector3(hx, 0, -hz), Vector3(hx, 0, hz))
	kerb.call(Vector3(-hx, 0, hz), Vector3(-hx + size.x * 0.36, 0, hz))
	kerb.call(Vector3(hx - size.x * 0.36, 0, hz), Vector3(hx, 0, hz))
	# Charging shelter at the back-right: two posts, a teal roof, a cream back, a pad that glows.
	k.push(Transform3D(Basis(), Vector3(hx - 0.85, 0, -hz + 0.55)))
	for x: float in [-0.55, 0.55]:
		k.box(Vector3(0.08, 1.15, 0.08), Vector3(x, 0.58, 0.3), TEAL_D)
	k.box(Vector3(1.24, 1.2, 0.06), Vector3(0, 0.62, -0.32), CREAM)
	k.box(Vector3(1.4, 0.07, 0.86), Vector3(0, 1.2, 0), TEAL, Vector3(-8, 0, 0), 0.025)
	k.box(Vector3(1.44, 0.1, 0.06), Vector3(0, 1.23, 0.43), ORANGE, Vector3(-8, 0, 0), 0.02)
	k.cyl(0.42, 0.05, Vector3(0, 0.045, 0), GUNMETAL, Vector3.ZERO, 0.015, 20)
	k.glow_cyl(0.34, 0.012, Vector3(0, 0.074, 0), WARM, Vector3.ZERO, 20)
	k.box(Vector3(0.24, 0.3, 0.1), Vector3(0.35, 0.75, -0.26), DARK)
	k.glow_box(Vector3(0.05, 0.05, 0.02), Vector3(0.35, 0.82, -0.205), MINT)
	k.decal("power", Vector2(0.14, 0.14), Vector3(0.35, 0.66, -0.205))
	k.light(Vector3(0, 0.6, 0.1), WARM, 0.35, 1.6)
	k.pop()
	# Plaque post by the gap (the sign text stays a flat Label3D on it).
	k.box(Vector3(0.08, 1.0, 0.08), Vector3(hx - 0.45, 0.5, hz - 0.2), WOOD)
	k.box(Vector3(0.96, 0.4, 0.06), Vector3(hx - 0.45, 1.0, hz - 0.2), CREAM, Vector3.ZERO, 0.02)
	k.box(Vector3(1.0, 0.05, 0.08), Vector3(hx - 0.45, 1.22, hz - 0.2), TEAL, Vector3.ZERO, 0.015)
	# Watering can.
	k.cyl(0.1, 0.18, Vector3(-hx + 0.5, 0.09, hz - 0.5), TEAL)
	k.pipe(Vector3(-hx + 0.58, 0.1, hz - 0.5), Vector3(-hx + 0.74, 0.25, hz - 0.5), 0.018, TEAL, false)
	return k


## Dense grass for the nursery bed (MultiMesh of kit-coloured tufts inside a rect).
static func nursery_grass(size: Vector2) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 512
	var mi: MultiMeshInstance3D = _tufts(rng, 1.0, [])
	var mm: MultiMesh = mi.multimesh
	mm.instance_count = 260
	for i: int in mm.instance_count:
		var p := Vector3(rng.randf_range(-size.x * 0.47, size.x * 0.47), 0.05, rng.randf_range(-size.y * 0.47, size.y * 0.47))
		var s: float = rng.randf_range(0.7, 1.3)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.6, 1.0), s)), p))
		var g: float = rng.randf_range(0.8, 1.1)
		mm.set_instance_color(i, Color(g * 0.8, g, g * 0.7))
	mi.name = "Grass"
	return mi


# --- Signal tower (story/signal_tower.gd) ------------------------------------------------------------

## A kit lattice mast per tier (1-4; tier 0 is not shown): concrete plinth, a cream equipment
## cabinet with LEDs, four tapering legs braced every section, dishes, a railed platform, a halo
## ring and whips, and at Mk IV a beacon dome and solar panels. Returns {kit, tip (Vector3)}.
static func signal_tower(t: int) -> Dictionary:
	# [art4b] An old harbour signal mast per tier (1-4; tier 0 is not shown): a stone-and-concrete
	# plinth, four angle-iron legs with riveted gussets and flat-bar bracing, a caged ladder, a
	# grated platform, a horn and signal lamps from its first life; and what was bolted on to reach
	# WREN: dishes, a flat array panel, a cable bundle clamped up one leg, a cabinet with a power cell.
	# Returns {kit, tip (Vector3)}.
	var k := Kit.new()
	var patch := Color(0.6, 0.6, 0.56)
	var h: float = [3.0, 3.0, 4.2, 5.4, 6.6][clampi(t, 0, 4)]
	k.box(Vector3(1.3, 0.24, 1.3), Vector3(0, 0.12, 0), Color.WHITE, Vector3.ZERO, 0.04, "concrete")
	k.box(Vector3(1.36, 0.05, 1.36), Vector3(0, 0.03, 0), Color.WHITE, Vector3.ZERO, 0.015, "concrete")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(Vector3(0.24, 0.025, 0.24), Vector3(sx * 0.42, 0.252, sz * 0.42), GUNMETAL, Vector3.ZERO, 0.005)
			k.bolts4(Vector3(sx * 0.42, 0.265, sz * 0.42), Vector3(0.085, 0, 0), Vector3(0, 0, 0.085), Vector3.UP, STEEL, 0.016)
	var base_y: float = 0.265
	var leg := func(y: float) -> float: return lerpf(0.42, 0.14, clampf((y - base_y) / h, 0.0, 1.0))
	# Legs: angle iron (two flats at a right angle), tapering in.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var a := Vector3(sx * 0.42, base_y, sz * 0.42)
			var e := Vector3(sx * 0.14, base_y + h, sz * 0.14)
			var mid: Vector3 = (a + e) * 0.5
			var tilt_x: float = rad_to_deg(atan2(-(e.z - a.z), h))
			var tilt_z: float = rad_to_deg(atan2(e.x - a.x, h))
			var ln: float = a.distance_to(e)
			k.box(Vector3(0.09, ln, 0.014), mid + Vector3(0, 0, sz * 0.038), TEAL, Vector3(-tilt_x, 0, -tilt_z), 0.004)
			k.box(Vector3(0.014, ln, 0.09), mid + Vector3(sx * 0.038, 0, 0), TEAL, Vector3(-tilt_x, 0, -tilt_z), 0.004)
	var sections: int = int(round(h / 0.9))
	for i: int in sections:
		var y0: float = base_y + h * float(i) / sections
		var y1: float = base_y + h * float(i + 1) / sections
		var a0: float = leg.call(y0)
		var a1: float = leg.call(y1)
		for side: int in 4:
			var bs := Basis(Vector3.UP, side * PI * 0.5)
			var p0: Vector3 = bs * Vector3(-a0, y0, a0 + 0.045)
			var p1: Vector3 = bs * Vector3(a1, y1, a1 + 0.045)
			var q0: Vector3 = bs * Vector3(a0, y0, a0 + 0.045)
			var q1: Vector3 = bs * Vector3(-a1, y1, a1 + 0.045)
			k.strap(p0, p1, 0.045, CREAM.darkened(0.1), bs.z)
			if (i + side) % 2 == 0:
				k.strap(q0, q1, 0.045, CREAM.darkened(0.16), bs.z)
			k.strap(bs * Vector3(-a1, y1, a1 + 0.05), bs * Vector3(a1, y1, a1 + 0.05), 0.06, TEAL_D, bs.z)
			# gusset plates with rivets where the bracing meets the legs
			for g: Vector3 in [bs * Vector3(a1 if (i + side) % 2 == 0 else -a1, y1, a1 + 0.052)]:
				k.box(Vector3(0.13, 0.13, 0.01), g, GUNMETAL, Vector3(0, side * 90.0, 0), 0.003)
	# A splinted leg (a hand repair) low on the back-left.
	k.box(Vector3(0.012, 0.5, 0.11), Vector3(-0.44, 0.9, -0.36), patch, Vector3(4, 0, 4), 0.003)
	for y: float in [0.72, 0.9, 1.08]:
		k.bolt(Vector3(-0.447, y, -0.36 + (y - 0.9) * 0.07), Vector3.LEFT, STEEL, 0.012)
	# Ladder up the back face, hooped from 1.6 m.
	var lz := func(y: float) -> float:
		var l: float = leg.call(y)
		return -l - 0.09
	var ltop: float = base_y + h * (0.66 if t >= 2 else 0.9)
	var lz0: float = lz.call(base_y + 0.1)
	var lz1: float = lz.call(ltop)
	for sx: float in [-0.13, 0.13]:
		k.pipe(Vector3(sx, base_y + 0.1, lz0), Vector3(sx, ltop, lz1), 0.012, GUNMETAL, false)
	var rungs: int = int((ltop - base_y - 0.2) / 0.34)
	for i: int in rungs:
		var y: float = base_y + 0.25 + i * 0.34
		var rz: float = lz.call(y)
		k.pipe(Vector3(-0.13, y, rz), Vector3(0.13, y, rz), 0.009, STEEL, false)
	for i: int in int((ltop - 1.7) / 0.95) + 1:
		var y: float = 1.7 + i * 0.95
		if y < ltop:
			var hz: float = lz.call(y)
			k.ring(0.2, 0.008, Vector3(0, y, hz - 0.17), GUNMETAL, Vector3(90, 0, 0), 12)
	# Equipment cabinet at the foot: an old electrical cupboard with a hinged door, a patch, a power cell beside it.
	k.box(Vector3(0.5, 0.74, 0.3), Vector3(0.0, 0.63, 0.52), TEAL, Vector3.ZERO, 0.014)
	k.box(Vector3(0.56, 0.03, 0.36), Vector3(0.0, 1.015, 0.52), TEAL_D, Vector3(4, 0, 0), 0.006)  # drip cap
	k.box(Vector3(0.44, 0.66, 0.014), Vector3(0.0, 0.63, 0.675), TEAL.lightened(0.05), Vector3.ZERO, 0.004)
	for y: float in [0.4, 0.86]:
		k.cyl(0.012, 0.08, Vector3(-0.23, y, 0.675), GUNMETAL, Vector3.ZERO, 0.003, 8)
	k.box(Vector3(0.025, 0.09, 0.025), Vector3(0.17, 0.63, 0.69), STEEL, Vector3.ZERO, 0.005)
	k.vent(0.26, 0.12, Vector3(-0.02, 0.42, 0.684), TEAL_D, Vector3.ZERO, 3)
	k.box(Vector3(0.16, 0.12, 0.01), Vector3(0.08, 0.84, 0.684), patch, Vector3(0, 0, -3), 0.003)
	k.decal("power", Vector2(0.1, 0.1), Vector3(-0.12, 0.84, 0.686))
	for i: int in 3:
		k.glow_box(Vector3(0.025, 0.025, 0.012), Vector3(-0.17 + i * 0.05, 0.95, 0.684), [MINT, MINT, AMBER][i])
	k.box(Vector3(0.2, 0.3, 0.2), Vector3(0.4, 0.41, 0.5), DARK, Vector3.ZERO, 0.03)
	for y: float in [0.33, 0.49]:
		k.box(Vector3(0.22, 0.025, 0.22), Vector3(0.4, y, 0.5), STEEL, Vector3.ZERO, 0.004)
	k.glow_box(Vector3(0.1, 0.03, 0.01), Vector3(0.4, 0.41, 0.602), CYAN)
	k.cable([Vector3(0.34, 0.5, 0.5), Vector3(0.3, 0.7, 0.5), Vector3(0.25, 0.8, 0.5)], 0.014, ORANGE)
	# The cable bundle clamped up the front-right leg.
	var c0 := Vector3(0.2, 1.0, 0.44)
	var c1 := Vector3(0.14 + 0.03, base_y + h * 0.95, 0.14 + 0.03)
	k.cable([c0, c0.lerp(c1, 0.15) + Vector3(0.12, 0, 0.0), c0.lerp(c1, 0.5) + Vector3(0.03, 0, 0.03), c1], 0.02)
	k.cable([c0 + Vector3(0.04, 0, 0), c0.lerp(c1, 0.2) + Vector3(0.15, 0, 0.02), c0.lerp(c1, 0.55) + Vector3(0.06, 0, 0.03), c1 + Vector3(0.02, -0.2, 0)], 0.012, ORANGE)
	for f: float in [0.3, 0.55, 0.8]:
		k.box(Vector3(0.09, 0.03, 0.09), c0.lerp(c1, f) + Vector3(0.04, 0, 0.03), STEEL, Vector3.ZERO, 0.005)
	k.hazard(Vector3(1.32, 0.05, 1.32), Vector3(0, 0.215, 0))
	# [v6yard] The picture sign (a mast and its waves) on the cabinet: data/machine_art.json.
	var sg: float = float(MachineArt.sign_def("signal_tower").get("size", 0.62))
	k.box(Vector3(0.05, 0.2, 0.05), Vector3(0, 1.1, 0.56), GUNMETAL, Vector3.ZERO, 0.008)
	MachineArt.put_sign(k, "signal_tower", Vector3(0, 1.18 + sg * 0.5, 0.56), Vector3.ZERO, true)
	var tip_y: float = base_y + h
	k.box(Vector3(0.36, 0.03, 0.36), Vector3(0, tip_y, 0), GUNMETAL, Vector3.ZERO, 0.006)  # head plate
	k.cyl(0.07, 0.3, Vector3(0, tip_y + 0.15, 0), GUNMETAL, Vector3.ZERO, 0.015, 10)
	# From its first life: a harbour horn and a pair of signal lamps under the head.
	k.push(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, tip_y - 0.3, 0)))
	k.box(Vector3(0.05, 0.05, 0.3), Vector3(0, 0, 0.2), GUNMETAL, Vector3.ZERO, 0.008)
	k.cyl(0.05, 0.3, Vector3(0, 0.02, 0.48), CREAM.darkened(0.15), Vector3(80, 0, 0), 0.008, 12, "paint", 0.16)
	k.cyl(0.05, 0.1, Vector3(0, 0, 0.3), DARK, Vector3(90, 0, 0), 0.012, 10)
	k.pop()
	for s: float in [-1.0, 1.0]:
		k.cyl(0.06, 0.1, Vector3(s * 0.2, tip_y - 0.12, 0.2), TEAL_D, Vector3.ZERO, 0.012, 10)
		k.glow_cyl(0.05, 0.03, Vector3(s * 0.2, tip_y - 0.185, 0.2), AMBER if s > 0 else MINT, Vector3.ZERO, 10)
	# Dishes: tier 1 low, tier 2 higher on the other side (pressed dishes on yokes, a feed horn each).
	var dish := func(y: float, yaw: float, r: float) -> void:
		k.push(Transform3D(Basis(Vector3.UP, yaw), Vector3(0, y, 0)))
		k.box(Vector3(0.05, 0.05, 0.4), Vector3(0, 0, 0.28), GUNMETAL, Vector3.ZERO, 0.008)
		k.box(Vector3(0.16, 0.16, 0.012), Vector3(0, 0, 0.1), GUNMETAL, Vector3.ZERO, 0.003)
		k.push(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-72.0)), Vector3(0, 0, 0.5)))
		for s: float in [-1.0, 1.0]:
			k.box(Vector3(0.02, 0.05, r * 0.9), Vector3(s * r * 0.5, -0.04, 0), GUNMETAL, Vector3.ZERO, 0.004)  # yoke
		k.cyl(r * 0.3, r * 0.22, Vector3(0, -r * 0.08, 0), CREAM.darkened(0.08), Vector3.ZERO, 0.012, 18, "paint", r)
		k.ring(r, 0.012, Vector3(0, r * 0.04, 0), STEEL, Vector3(90, 0, 0), 18)
		for a: int in 3:
			var d := Vector3(cos(a * TAU / 3.0), 0, sin(a * TAU / 3.0)) * r * 0.85
			k.pipe(d + Vector3(0, 0.03, 0), Vector3(0, r * 0.72, 0), 0.007, STEEL, false)
		k.cyl(0.035, 0.07, Vector3(0, r * 0.74, 0), DARK, Vector3.ZERO, 0.008, 8)
		k.pop()
		k.pop()
	if t >= 1:
		dish.call(base_y + h * 0.55, 0.0, 0.48)
	if t >= 2:
		dish.call(base_y + h * 0.8, PI * 0.85, 0.4)
		var py: float = base_y + h * 0.66
		var pleg: float = leg.call(py)
		var pa: float = pleg + 0.24
		k.box(Vector3(pa * 2.0, 0.025, pa * 2.0), Vector3(0, py, 0), GUNMETAL, Vector3.ZERO, 0.005)  # grated platform
		for i: int in 6:
			k.box(Vector3(pa * 2.0 - 0.06, 0.008, 0.02), Vector3(0, py + 0.016, lerpf(-pa + 0.06, pa - 0.06, i / 5.0)), DARK, Vector3.ZERO, 0.002)
		for side: int in 4:
			var bs2 := Basis(Vector3.UP, side * PI * 0.5)
			k.pipe(bs2 * Vector3(-pa, py + 0.42, pa), bs2 * Vector3(pa, py + 0.42, pa), 0.014, YELLOW, false)
			k.pipe(bs2 * Vector3(-pa, py + 0.22, pa), bs2 * Vector3(pa, py + 0.22, pa), 0.01, GUNMETAL, false)
			k.pipe(bs2 * Vector3(pa, py, pa), bs2 * Vector3(pa, py + 0.42, pa), 0.014, YELLOW, false)
			k.strap(bs2 * Vector3(-pa, py + 0.05, pa + 0.004), bs2 * Vector3(pa, py + 0.05, pa + 0.004), 0.08, GUNMETAL, bs2.z)  # toe board
		# a flat array panel on the platform rail: dark glass, a thin lit edge
		k.push(Transform3D(Basis(Vector3.UP, -PI * 0.25), Vector3(0, py + 0.75, 0)))
		k.box(Vector3(0.04, 0.5, 0.04), Vector3(0, -0.25, pa * 1.2), GUNMETAL, Vector3.ZERO, 0.006)
		k.box(Vector3(0.5, 0.62, 0.04), Vector3(0, 0.1, pa * 1.2 + 0.03), DARK, Vector3.ZERO, 0.012)
		k.box(Vector3(0.44, 0.56, 0.008), Vector3(0, 0.1, pa * 1.2 + 0.052), Color(0.06, 0.09, 0.12), Vector3.ZERO, 0.002, "glass")
		k.glow_box(Vector3(0.44, 0.012, 0.01), Vector3(0, -0.2, pa * 1.2 + 0.053), CYAN)
		k.pop()
	if t >= 3:
		k.ring(0.5, 0.014, Vector3(0, tip_y - 0.36, 0), GUNMETAL, Vector3(90, 0, 0), 24)
		for a: int in 4:
			var d2 := Vector3(cos(a * PI * 0.5 + 0.78), 0, sin(a * PI * 0.5 + 0.78))
			k.pipe(d2 * 0.16 + Vector3(0, tip_y - 0.36, 0), d2 * 0.5 + Vector3(0, tip_y - 0.36, 0), 0.01, GUNMETAL, false)
		k.glow_cyl(0.52, 0.016, Vector3(0, tip_y - 0.335, 0), CYAN, Vector3.ZERO, 24)
		for a: int in 3:
			var d3 := Vector3(cos(a * TAU / 3.0), 0, sin(a * TAU / 3.0))
			k.pipe(Vector3(0, tip_y - 0.1, 0) + d3 * 0.12, Vector3(0, tip_y + 0.8, 0) + d3 * 0.22, 0.014, STEEL, false)
			k.cyl(0.03, 0.08, Vector3(0, tip_y - 0.06, 0) + d3 * 0.125, DARK, Vector3.ZERO, 0.006, 8)
	if t >= 4:
		k.cyl(0.16, 0.18, Vector3(0, tip_y + 0.36, 0), CREAM, Vector3.ZERO, 0.05, 14)
		k.cyl(0.17, 0.03, Vector3(0, tip_y + 0.28, 0), BRASS, Vector3.ZERO, 0.006, 14)
		for s: float in [-1.0, 1.0]:
			k.push(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-25.0)), Vector3(s * 0.62, 0.5, -0.55)))
			k.box(Vector3(0.5, 0.03, 0.4), Vector3.ZERO, STEEL, Vector3.ZERO, 0.005)
			k.decal("solar_cells", Vector2(0.46, 0.36), Vector3(0, 0.02, 0), Vector3(-90, 0, 0))
			k.pop()
			k.pipe(Vector3(s * 0.62, 0.26, -0.5), Vector3(s * 0.62, 0.45, -0.5), 0.016, GUNMETAL, false)
	k.light(Vector3(0, tip_y - 0.3, 0.4), CYAN, 0.3, 2.0)
	return {"kit": k, "tip": Vector3(0, tip_y + (0.5 if t >= 4 else 0.3), 0)}


# --- Kitify: older procedural builds onto the kit -----------------------------------------------------

static var _kitify_cache: Dictionary = {}


## Re-meshes every raw BoxMesh / CylinderMesh under `root` as a kit-bevelled mesh with the kit
## surface shader (edge wear, baked AO, grime per `state`), keeping each node, transform and
## animation. Paint colours come from the old material (worn_paint `paint_color`, albedo);
## metals become steel / dark steel. Lamps (emissive), glass (transparent) and textured parts are
## left as they are. Safe to call again: converted meshes are skipped.
static func kitify(root: Node, state: String = "repaired") -> void:
	if root == null:
		return
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		_kitify_one(n as MeshInstance3D, state)
	if root is MeshInstance3D:
		_kitify_one(root as MeshInstance3D, state)


static func _kitify_one(mi: MeshInstance3D, state: String) -> void:
	if mi.has_meta("kitified") or mi.mesh == null:
		return
	var key: String = _kit_key_for(mi.material_override)
	if key == "":
		return
	var mesh: Mesh = mi.mesh
	var ck: String
	var prim: Array = []
	if mesh is BoxMesh:
		var sz: Vector3 = (mesh as BoxMesh).size
		ck = "b%s|%s" % [str(sz), key]
		if not _kitify_cache.has(ck):
			prim = [sz]
	elif mesh is CylinderMesh:
		var cm := mesh as CylinderMesh
		ck = "c%.3f,%.3f,%.3f,%d|%s" % [cm.top_radius, cm.bottom_radius, cm.height, cm.radial_segments, key]
		if not _kitify_cache.has(ck):
			prim = [cm]
	else:
		return
	if not _kitify_cache.has(ck):
		var b := KitMesh.Builder.new(3, {}, state)
		if prim[0] is Vector3:
			var sz2: Vector3 = prim[0]
			b.box(key, sz2, Transform3D.IDENTITY, clampf(minf(sz2.x, minf(sz2.y, sz2.z)) * 0.2, 0.003, 0.04))
		else:
			var c: CylinderMesh = prim[0]
			var t := Transform3D(Basis(), Vector3(0, -c.height * 0.5, 0))
			var sides: int = clampi(c.radial_segments, 6, 20)
			if absf(c.top_radius - c.bottom_radius) < 0.002:
				b.cyl(key, c.top_radius, c.height, t, minf(0.03, minf(c.top_radius, c.height) * 0.2), sides)
			else:
				var p := PackedVector3Array([Vector3(0, 0, 1), Vector3(c.bottom_radius, 0, 1), Vector3(c.top_radius, c.height, 1), Vector3(0, c.height, 1)])
				b.add(key, KitMesh.lathe(p, sides), t)
		_kitify_cache[ck] = b.commit()
	mi.mesh = _kitify_cache[ck]
	mi.material_override = null
	KitMat.apply(mi, state, true)
	mi.set_meta("kitified", true)


static func _kit_key_for(m: Material) -> String:
	if m is ShaderMaterial:
		var sm := m as ShaderMaterial
		var pc: Variant = sm.get_shader_parameter("paint_color")
		if pc is Color:
			var c: Color = pc
			return "paint:#" + Color(c.r, c.g, c.b).to_html(false)
		return ""
	if m is StandardMaterial3D:
		var st := m as StandardMaterial3D
		if st.emission_enabled or st.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return ""
		if st.metallic > 0.5:
			return "steel" if st.albedo_color.get_luminance() > 0.45 else "dark_steel"
		if st.albedo_texture != null:
			return ""
		if st.albedo_color.get_luminance() < 0.08 and st.roughness > 0.8:
			return "rubber"
		var a: Color = st.albedo_color
		return "paint:#" + Color(a.r, a.g, a.b).to_html(false)
	return ""


# --- Air scrubber (automation/hub.gd) -----------------------------------------------------------------

## One scrubber unit (origin on the ground, ~1.3 x 1.9 x 1.3): skid, cream body on teal corner
## posts, filter cartridges, louvres, an intake shroud on top (the fan node spins in it), down
## pipes, status LEDs.
static func scrubber() -> Kit:
	var k := Kit.new()
	k.box(Vector3(1.45, 0.1, 1.45), Vector3(0, 0.05, 0), DARK)
	k.hazard(Vector3(1.46, 0.05, 1.46), Vector3(0, 0.08, 0))
	k.box(Vector3(1.16, 1.5, 1.16), Vector3(0, 0.88, 0), CREAM, Vector3.ZERO, 0.06)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			k.box(Vector3(0.14, 1.66, 0.14), Vector3(sx * 0.58, 0.9, sz * 0.58), TEAL)
	k.box(Vector3(1.3, 0.1, 1.3), Vector3(0, 1.66, 0), TEAL_D, Vector3.ZERO, 0.03)
	k.cyl(0.58, 0.16, Vector3(0, 1.79, 0), GUNMETAL, Vector3.ZERO, 0.03, 20)
	k.cyl(0.5, 0.04, Vector3(0, 1.9, 0), DARK, Vector3.ZERO, 0.01, 20)
	for side: int in 2:  # filter cartridges on +x and -x faces
		var s: float = 1.0 if side == 0 else -1.0
		for y: float in [0.55, 0.95, 1.35]:
			k.cyl(0.14, 0.9, Vector3(s * 0.62, y, 0), CREAM.darkened(0.12), Vector3(90, 0, 0), 0.03, 14)
			for z: float in [-0.45, 0.45]:
				k.cyl(0.155, 0.05, Vector3(s * 0.62, y, z), ORANGE, Vector3(90, 0, 0), 0.012, 14)
	k.vent(0.7, 0.5, Vector3(0, 1.0, 0.585), TEAL_D, Vector3.ZERO, 5)
	k.vent(0.7, 0.5, Vector3(0, 1.0, -0.585), TEAL_D, Vector3(0, 180, 0), 5)
	k.decal("grille", Vector2(0.4, 0.2), Vector3(0, 0.5, 0.585))
	for i: int in 3:
		k.glow_box(Vector3(0.04, 0.04, 0.02), Vector3(-0.15 + i * 0.1, 1.45, 0.59), [MINT, MINT, CYAN][i])
	k.pipe(Vector3(0.45, 1.6, -0.62), Vector3(0.45, 0.12, -0.62), 0.05, GUNMETAL, true)
	k.pipe(Vector3(0.45, 0.12, -0.62), Vector3(0.45, 0.12, -0.9), 0.05, GUNMETAL, true)
	k.light(Vector3(0, 1.4, 0.9), CYAN, 0.2, 1.4)
	return k


# --- Observatory annex (automation/telescope.gd; the dome itself is kitified) -------------------------

## Kit dressing round the observatory (model-local: door at +Z): entrance steps with a hazard nose,
## a utility box with LEDs and a pipe into the drum, a little dish, crates.
static func observatory_dress() -> Kit:
	var k := Kit.new()
	k.box(Vector3(1.3, 0.1, 0.6), Vector3(0, 0.05, 2.45), Color.WHITE, Vector3.ZERO, 0.03, "concrete")
	k.hazard(Vector3(1.3, 0.04, 0.08), Vector3(0, 0.11, 2.72))
	for x: float in [-0.75, 0.75]:
		k.box(Vector3(0.12, 0.7, 0.12), Vector3(x, 0.35, 2.4), TEAL)
		k.glow_box(Vector3(0.06, 0.06, 0.02), Vector3(x, 0.66, 2.465), WARM)
	k.push(Transform3D(Basis(Vector3.UP, deg_to_rad(-55.0)), Vector3.ZERO))
	k.box(Vector3(0.6, 0.9, 0.5), Vector3(0, 0.45, 2.1), CREAM, Vector3.ZERO, 0.04)
	k.box(Vector3(0.66, 0.06, 0.56), Vector3(0, 0.92, 2.1), TEAL, Vector3.ZERO, 0.02)
	k.vent(0.36, 0.24, Vector3(0, 0.4, 2.355), CREAM.darkened(0.15), Vector3.ZERO, 3)
	k.decal("power", Vector2(0.12, 0.12), Vector3(0.18, 0.72, 2.355))
	for i: int in 3:
		k.glow_box(Vector3(0.03, 0.03, 0.02), Vector3(-0.15 + i * 0.06, 0.74, 2.36), [MINT, CYAN, MINT][i])
	k.pipe(Vector3(0, 0.95, 2.0), Vector3(0, 1.2, 1.75), 0.04, GUNMETAL, true)
	k.pop()
	k.push(Transform3D(Basis(Vector3.UP, deg_to_rad(130.0)), Vector3.ZERO))
	k.box(Vector3(0.5, 0.4, 0.5), Vector3(0, 0.2, 2.2), ORANGE)
	k.box(Vector3(0.4, 0.34, 0.4), Vector3(0.05, 0.57, 2.18), CREAM, Vector3(0, 15, 0))
	k.cyl(0.24, 0.7, Vector3(0.7, 0.35, 2.0), BLUE)
	k.pop()
	return k


# --- Museum hall (systems/museum.gd; the hall's own boxes are kitified) -------------------------------

## Kit dressing for the 14 x 9 m pavilion (hall-local: front edge at z 0, back wall at z -9):
## entrance steps, column bases and capitals, a teal roof fascia with skylights and vents, wall
## pilasters, logo banners, planters and lamp posts at the front.
static func museum_dress(w: float = 14.0, d: float = 9.0) -> Kit:
	var k := Kit.new()
	for i: int in 2:
		k.box(Vector3(5.0 - i * 0.6, 0.12, 0.5), Vector3(0, 0.06 + i * 0.12, 0.45 - i * 0.25), Color.WHITE, Vector3.ZERO, 0.03, "concrete")
	k.hazard(Vector3(5.0, 0.03, 0.06), Vector3(0, 0.13, 0.68))
	for s: float in [-1.0, 1.0]:
		var cx: float = s * (w * 0.5 - 0.3)
		k.cyl(0.27, 0.22, Vector3(cx, 0.36, -0.3), TEAL, Vector3.ZERO, 0.04, 16)
		k.cyl(0.27, 0.16, Vector3(cx, 3.37, -0.3), TEAL, Vector3.ZERO, 0.04, 16)
		k.cyl(0.18, 0.05, Vector3(cx, 2.6, -0.3), ORANGE, Vector3.ZERO, 0.012, 14)
		k.glow_box(Vector3(0.05, 0.4, 0.02), Vector3(cx, 1.8, -0.14), WARM)
	# Pilasters and banners on the back wall's inner face.
	for i: int in 7:
		var x: float = -w * 0.5 + 1.0 + i * (w - 2.0) / 6.0
		k.box(Vector3(0.24, 3.1, 0.08), Vector3(x, 1.8, -d + 0.34), CREAM.darkened(0.04), Vector3.ZERO, 0.03)
	for x: float in [-4.6, 4.6]:
		k.box(Vector3(1.4, 0.06, 0.06), Vector3(x, 3.0, -d + 0.4), GUNMETAL, Vector3.ZERO, 0.015)
		k.box(Vector3(1.2, 1.7, 0.02), Vector3(x, 2.1, -d + 0.4), TEAL, Vector3.ZERO, 0.006)
		k.decal("logo", Vector2(0.9, 0.9), Vector3(x, 2.25, -d + 0.42))
	# Front: planters with bushes and two lamp posts.
	for s: float in [-1.0, 1.0]:
		KitProps.planter(k.b, k._t(ProcMesh.xf(Vector3(s * 4.2, 0.0, 1.2))), 2.2, "restored")
		KitProps.lamp_post(k.b, k._t(ProcMesh.xf(Vector3(s * 7.4, 0.0, 1.0))), 3.6, "restored")
	return k


## The roof lifts out of the way of the follow camera when Lumi steps inside.
static func museum_roof(w: float, d: float) -> Kit:
	var k := Kit.new()
	# Roof fascia, skylights and vents.
	for z: float in [0.42, -d - 0.42]:
		k.box(Vector3(w + 0.9, 0.26, 0.08), Vector3(0, 3.55, z), TEAL, Vector3.ZERO, 0.025)
	for x: float in [-(w * 0.5 + 0.42), w * 0.5 + 0.42]:
		k.box(Vector3(0.08, 0.26, d + 0.9), Vector3(x, 3.55, -d * 0.5), TEAL, Vector3.ZERO, 0.025)
	for x: float in [-4.0, 0.0, 4.0]:
		k.box(Vector3(2.4, 0.16, 1.4), Vector3(x, 3.74, -d * 0.5), GUNMETAL, Vector3.ZERO, 0.03)
		k.box(Vector3(2.2, 0.06, 1.2), Vector3(x, 3.84, -d * 0.5), Color.WHITE, Vector3.ZERO, 0.01, "glass")
	for x: float in [-6.0, 6.0]:
		k.vent(0.7, 0.4, Vector3(x, 3.86, -d + 1.0), GUNMETAL, Vector3(-90, 0, 0), 4)
	return k


# --- Bot Fabricator (systems/camp/fabricator_model.gd) -------------------------------------------------

static func fabricator_shell() -> Kit:
	var k := Kit.new()
	k.box(Vector3(4.6, 0.22, 3.4), Vector3(0, 0.11, -0.3), Color.WHITE, Vector3.ZERO, 0.05, "concrete")
	k.hazard(Vector3(4.62, 0.06, 3.42), Vector3(0, 0.2, -0.3))
	k.box(Vector3(2.4, 0.04, 2.2), Vector3(0, 0.24, -0.4), GUNMETAL, Vector3.ZERO, 0.015)  # bay floor
	for s: float in [-1.0, 1.0]:  # bay walls
		k.box(Vector3(0.3, 2.5, 2.4), Vector3(s * 1.45, 1.47, -0.4), CREAM, Vector3.ZERO, 0.06)
		k.panel(1.9, 1.9, Vector3(s * 1.61, 1.45, -0.4), CREAM.darkened(0.05), Vector3(0, s * 90.0, 0), Color(-1, 0, 0), 0.04)
		k.hazard(Vector3(0.32, 0.3, 0.06), Vector3(s * 1.45, 0.4, 0.82))
		k.box(Vector3(0.36, 0.1, 2.5), Vector3(s * 1.45, 2.75, -0.4), TEAL, Vector3.ZERO, 0.03)
	k.box(Vector3(3.2, 2.5, 0.2), Vector3(0, 1.47, -1.6), TEAL_D, Vector3.ZERO, 0.05)  # back wall
	for x: float in [-0.8, 0.0, 0.8]:
		k.box(Vector3(0.08, 2.3, 0.06), Vector3(x, 1.45, -1.48), TEAL, Vector3.ZERO, 0.02)
	k.decal("logo", Vector2(0.7, 0.7), Vector3(-0.4, 1.9, -1.45))
	k.vent(0.6, 0.4, Vector3(0.45, 0.9, -1.48), TEAL, Vector3.ZERO, 4)
	# Gantry over the bay: two rails and a trolley with a hoist.
	for z: float in [-1.3, 0.6]:
		k.box(Vector3(3.2, 0.16, 0.16), Vector3(0, 2.86, z), YELLOW, Vector3.ZERO, 0.03)
	k.box(Vector3(0.5, 0.18, 2.1), Vector3(-0.3, 2.86, -0.35), GUNMETAL, Vector3.ZERO, 0.03)
	k.box(Vector3(0.3, 0.2, 0.3), Vector3(-0.3, 2.7, -0.4), ORANGE, Vector3.ZERO, 0.04)
	k.pipe(Vector3(-0.3, 2.6, -0.4), Vector3(-0.3, 2.0, -0.4), 0.015, STEEL, false)
	k.box(Vector3(0.24, 0.06, 0.24), Vector3(-0.3, 1.97, -0.4), GUNMETAL, Vector3.ZERO, 0.015)
	# [v6yard] The picture sign (a robot's head) over the bay mouth: data/machine_art.json.
	var sg: float = float(MachineArt.sign_def("fabricator").get("size", 0.8))
	for x: float in [-0.14, 0.14]:
		k.box(Vector3(0.05, 0.2, 0.05), Vector3(x, 3.02, 0.6), GUNMETAL, Vector3.ZERO, 0.012)
	MachineArt.put_sign(k, "fabricator", Vector3(0, 3.06 + sg * 0.5, 0.6), Vector3.ZERO, true)
	# Status beacon on top.
	k.cyl(0.12, 0.1, Vector3(1.45, 2.85, 0.7), DARK, Vector3.ZERO, 0.02, 12)
	k.glow_cyl(0.09, 0.12, Vector3(1.45, 2.95, 0.7), MINT, Vector3.ZERO, 12)
	# Out-conveyor from the bay mouth to the front.
	k.push(Transform3D(Basis(), Vector3(0, 0, 0.9)))
	for x: float in [-0.5, 0.5]:
		k.box(Vector3(0.1, 0.18, 2.2), Vector3(x, 0.42, 1.0), YELLOW, Vector3.ZERO, 0.03)
		for z: float in [0.2, 1.8]:
			k.box(Vector3(0.08, 0.34, 0.08), Vector3(x, 0.17, z), GUNMETAL)
	k.box(Vector3(0.9, 0.04, 2.2), Vector3(0, 0.48, 1.0), RUBBER, Vector3.ZERO, 0.01)
	for i: int in 8:
		k.cyl(0.05, 0.92, Vector3(0, 0.44, 0.05 + i * 0.27), STEEL, Vector3(0, 0, 90), 0.01, 10)
	k.decal("chevrons", Vector2(0.7, 0.24), Vector3(0, 0.505, 1.6), Vector3(-90, 0, 0))
	k.pop()
	# Console on the right, parts bins on the left, pipes on the back.
	k.box(Vector3(0.6, 1.0, 0.5), Vector3(1.95, 0.72, 0.5), CREAM, Vector3.ZERO, 0.04)
	k.box(Vector3(0.62, 0.3, 0.52), Vector3(1.95, 1.3, 0.42), TEAL, Vector3(-25, 0, 0), 0.03)
	k.glow_box(Vector3(0.44, 0.2, 0.02), Vector3(1.95, 1.33, 0.67), CYAN, Vector3(-25, 0, 0))
	for i: int in 3:
		k.glow_box(Vector3(0.04, 0.04, 0.02), Vector3(1.8 + i * 0.12, 0.95, 0.755), [MINT, AMBER, MINT][i])
	for i: int in 3:
		for j: int in 2:
			k.box(Vector3(0.36, 0.22, 0.4), Vector3(-1.95, 0.36 + j * 0.24, 0.6 - i * 0.42), [CREAM, GUNMETAL, TEAL_D][(i + j) % 3], Vector3.ZERO, 0.03)
	k.pipe(Vector3(-1.3, 0.25, -1.75), Vector3(-1.3, 2.4, -1.75), 0.07, GUNMETAL, true)
	k.pipe(Vector3(-1.3, 2.4, -1.75), Vector3(1.3, 2.4, -1.75), 0.07, GUNMETAL, true)
	k.cable([Vector3(1.95, 0.3, 0.25), Vector3(1.7, 0.25, -0.2), Vector3(1.3, 0.26, -0.6)], 0.025)
	return k


# --- Bot Bay (systems/camp/bot_bay.gd) ---------------------------------------------------------------

## [v10pace] The yard's robot assembly bay: a small open booth (front +Z, about 3.2 x 2.6 m). A
## hazard-edged plinth, cream side walls, a teal back wall with tool racks, a yellow gantry with a
## hoist, a console with a lit screen, parts bins, and the robot picture sign on top.
static func bot_bay() -> Kit:
	# [art4b] The robot assembly bay: an old quayside boat shed taken over as a workshop (front +Z,
	# about 3.2 x 2.6 m; walls, back and console stand where their colliders are). Steel portal
	# frames, corrugated side walls on angle frames with a window each, a planked back wall with a
	# tool board, a roller-shutter drum over the mouth, an I-beam runway with a chain hoist; and
	# the new kit: a folded assembly arm on the back wall, light strips up the door posts, a
	# console with a glass slab screen, a power cell and cable trunking.
	var k := Kit.new()
	var patch := Color(0.6, 0.6, 0.56)
	var galv := Color(0.56, 0.58, 0.58)
	k.box(Vector3(3.2, 0.18, 2.6), Vector3(0, 0.09, -0.1), Color.WHITE, Vector3.ZERO, 0.04, "concrete")
	k.hazard(Vector3(3.22, 0.05, 2.62), Vector3(0, 0.165, -0.1))
	k.box(Vector3(2.1, 0.02, 1.9), Vector3(0, 0.2, 0.0), GUNMETAL, Vector3.ZERO, 0.005)  # checker floor plate
	for i: int in 5:
		k.box(Vector3(2.0, 0.008, 0.02), Vector3(0, 0.212, -0.8 + i * 0.4), DARK, Vector3.ZERO, 0.002)
	k.bolts4(Vector3(0, 0.21, 0), Vector3(0.98, 0, 0), Vector3(0, 0, 0.88), Vector3.UP, STEEL, 0.014)
	k.decal("chevrons", Vector2(0.8, 0.26), Vector3(0, 0.225, 0.95), Vector3(-90, 0, 0))
	for s: float in [-1.0, 1.0]:  # side walls: portal posts front and back, sheet between, a window
		for z: float in [-1.1, 0.7]:
			k.hpost(Vector3(s * 1.3, 0.18, z), 2.28, 0.16, TEAL)
			k.box(Vector3(0.26, 0.025, 0.26), Vector3(s * 1.3, 0.193, z), GUNMETAL, Vector3.ZERO, 0.005)
		k.corrugated_wall(2.2, 1.66, Vector3(s * 1.38, 1.3, -0.2), galv if s < 0 else CREAM.darkened(0.08), 0.14)
		k.box(Vector3(0.04, 2.2, 1.66), Vector3(s * 1.22, 1.3, -0.2), CREAM.darkened(0.18), Vector3.ZERO, 0.006)  # inner lining
		k.box(Vector3(0.12, 0.06, 1.8), Vector3(s * 1.3, 2.43, -0.2), TEAL, Vector3.ZERO, 0.008)  # eaves rail
		k.box(Vector3(0.1, 0.05, 1.7), Vector3(s * 1.3, 1.1, -0.2), TEAL_D, Vector3.ZERO, 0.006)  # mid rail
		k.box(Vector3(0.05, 0.5, 0.6), Vector3(s * 1.4, 1.62, -0.25), TEAL, Vector3.ZERO, 0.008)  # window frame
		k.box(Vector3(0.02, 0.42, 0.52), Vector3(s * 1.425, 1.62, -0.25), Color(0.06, 0.1, 0.13), Vector3.ZERO, 0.004, "glass")
		k.box(Vector3(0.03, 0.42, 0.025), Vector3(s * 1.43, 1.62, -0.25), TEAL, Vector3.ZERO, 0.004)
		k.hazard(Vector3(0.18, 0.3, 0.014), Vector3(s * 1.3, 0.38, 0.787))
		k.glow_box(Vector3(0.025, 1.5, 0.02), Vector3(s * 1.2, 1.35, 0.76), CYAN)  # door-post light strip
		k.box(Vector3(0.05, 1.56, 0.03), Vector3(s * 1.2, 1.35, 0.745), DARK, Vector3.ZERO, 0.006)
		for y: float in [0.6, 1.3, 2.0]:  # rivets on the outer flange
			k.bolt(Vector3(s * 1.385, y, 0.7), Vector3(s, 0, 0), STEEL, 0.011)
			k.bolt(Vector3(s * 1.385, y, -1.1), Vector3(s, 0, 0), STEEL, 0.011)
	k.box(Vector3(0.44, 0.3, 0.012), Vector3(-1.435, 0.7, 0.2), patch, Vector3(4, 0, 0), 0.003)  # a patched sheet
	k.bolts4(Vector3(-1.443, 0.7, 0.2), Vector3(0, 0.12, 0), Vector3(0, 0, 0.19), Vector3.LEFT, GUNMETAL, 0.011)
	# Back wall: planks in a steel frame, a tool board, a vent, the folded assembly arm.
	k.box(Vector3(2.9, 2.2, 0.08), Vector3(0, 1.28, -1.14), TEAL_D, Vector3.ZERO, 0.01)
	for i: int in 7:
		k.box(Vector3(2.44, 0.28, 0.03), Vector3(0, 0.36 + i * 0.3, -1.085), WOOD.darkened(0.12 + 0.05 * (i % 3)), Vector3.ZERO, 0.006)
	for x: float in [-1.2, 0.0, 1.2]:
		k.box(Vector3(0.06, 2.1, 0.05), Vector3(x, 1.26, -1.06), TEAL, Vector3.ZERO, 0.006)
	k.box(Vector3(0.9, 0.6, 0.02), Vector3(-0.62, 1.5, -1.055), TEAL_D.lightened(0.08), Vector3.ZERO, 0.004)  # tool board
	k.box(Vector3(0.04, 0.34, 0.016), Vector3(-0.9, 1.5, -1.04), STEEL, Vector3(0, 0, 14), 0.004)
	k.cyl(0.045, 0.016, Vector3(-0.94, 1.66, -1.04), STEEL, Vector3(90, 0, 0), 0.004, 8)
	k.box(Vector3(0.03, 0.3, 0.02), Vector3(-0.66, 1.48, -1.04), WOOD, Vector3.ZERO, 0.006)
	k.box(Vector3(0.13, 0.05, 0.04), Vector3(-0.66, 1.64, -1.035), GUNMETAL, Vector3.ZERO, 0.008)
	k.ring(0.1, 0.016, Vector3(-0.38, 1.5, -1.035), STEEL)
	k.vent(0.44, 0.28, Vector3(0.75, 0.62, -1.066), TEAL_D, Vector3.ZERO, 4)
	k.decal("logo", Vector2(0.4, 0.4), Vector3(0.0, 2.05, -1.066))
	# the arm, folded on its wall bracket: shoulder, two links with a hose, a gripper
	k.box(Vector3(0.24, 0.24, 0.1), Vector3(0.62, 1.7, -1.03), GUNMETAL, Vector3.ZERO, 0.02)
	k.cyl(0.085, 0.14, Vector3(0.62, 1.7, -0.93), DARK, Vector3(90, 0, 0), 0.02, 12)
	k.box(Vector3(0.09, 0.56, 0.09), Vector3(0.75, 1.47, -0.9), CREAM, Vector3(0, 0, 28), 0.02)
	k.cyl(0.065, 0.13, Vector3(0.88, 1.23, -0.9), DARK, Vector3(90, 0, 0), 0.015, 12)
	k.box(Vector3(0.075, 0.46, 0.075), Vector3(0.74, 1.1, -0.9), CREAM, Vector3(0, 0, -36), 0.016)
	k.cyl(0.045, 0.08, Vector3(0.6, 0.93, -0.9), GUNMETAL, Vector3(0, 0, -36), 0.01, 10)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.02, 0.1, 0.035), Vector3(0.57 + s * 0.035, 0.86, -0.9), STEEL, Vector3(0, 0, -36 + s * 14.0), 0.005)
	k.cable([Vector3(0.66, 1.62, -0.86), Vector3(0.86, 1.42, -0.83), Vector3(0.92, 1.2, -0.84), Vector3(0.7, 1.02, -0.85)], 0.014)
	k.glow_box(Vector3(0.025, 0.025, 0.012), Vector3(0.62, 1.78, -0.975), WARM)
	# Roof: three bows with a sheet, the roller-shutter drum over the mouth with two slats showing.
	for z: float in [-1.1, -0.2, 0.7]:
		k.ibeam_x(Vector3(0, 2.5, z), 2.76, 0.12, 0.1, TEAL)
	k.corrugated(Vector2(2.96, 2.0), Vector3(0, 2.585, -0.2), galv.darkened(0.06), Vector3.ZERO, 0.18)
	k.cyl(0.13, 2.5, Vector3(0, 2.36, 0.74), TEAL_D, Vector3(0, 0, 90), 0.02, 12)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.03, 0.34, 0.3), Vector3(s * 1.26, 2.36, 0.76), TEAL_D, Vector3.ZERO, 0.008)
	for i: int in 2:
		k.box(Vector3(2.44, 0.085, 0.016), Vector3(0, 2.18 - i * 0.09, 0.84), ORANGE, Vector3.ZERO, 0.004)  # [art-bases] the bay's one service-orange band: the shutter's two slats
	k.box(Vector3(2.44, 0.03, 0.03), Vector3(0, 2.05, 0.84), GUNMETAL, Vector3.ZERO, 0.006)
	# Runway beam and chain hoist over the pad.
	k.ibeam_z(Vector3(0, 2.38, -0.2), 1.76, 0.12, 0.09, TEAL_D)
	k.box(Vector3(0.2, 0.1, 0.24), Vector3(0, 2.28, 0.0), GUNMETAL, Vector3.ZERO, 0.015)
	for s: float in [-1.0, 1.0]:
		k.cyl(0.035, 0.03, Vector3(s * 0.07, 2.36, 0.0), STEEL, Vector3(0, 0, 90), 0.006, 10)
	k.box(Vector3(0.17, 0.2, 0.17), Vector3(0, 2.14, 0.0), CREAM, Vector3.ZERO, 0.03)
	k.chain(Vector3(0, 2.04, 0.0), Vector3(0, 1.72, 0.0))
	k.chain(Vector3(0.07, 2.08, 0.05), Vector3(0.07, 1.4, 0.05))
	k.box(Vector3(0.06, 0.08, 0.04), Vector3(0, 1.68, 0.0), GUNMETAL, Vector3.ZERO, 0.012)
	k.ring(0.04, 0.012, Vector3(0, 1.61, 0.0), STEEL, Vector3.ZERO, 10)
	# The picture sign (a robot's head) over the bay mouth: data/machine_art.json signs.bot_bay.
	var sg: float = float(MachineArt.sign_def("bot_bay").get("size", 0.8))
	for x: float in [-0.14, 0.14]:
		k.box(Vector3(0.04, 0.24, 0.04), Vector3(x, 2.7, 0.5), GUNMETAL, Vector3.ZERO, 0.008)
	MachineArt.put_sign(k, "bot_bay", Vector3(0, 2.76 + sg * 0.5, 0.5), Vector3.ZERO, true)
	k.cyl(0.09, 0.06, Vector3(1.3, 2.5, 0.6), DARK, Vector3.ZERO, 0.012, 12)
	k.glow_cyl(0.065, 0.11, Vector3(1.3, 2.585, 0.6), MINT, Vector3.ZERO, 12)
	for a: int in 4:
		var d := Vector3(cos(a * PI * 0.5), 0, sin(a * PI * 0.5)) * 0.08
		k.pipe(Vector3(1.3, 2.53, 0.6) + d, Vector3(1.3, 2.66, 0.6) + d, 0.005, DARK, false)
	# Console by the right post (the E spot): an old control desk with a new glass slab on an arm.
	k.box(Vector3(0.5, 0.86, 0.42), Vector3(1.28, 0.61, 1.0), TEAL, Vector3.ZERO, 0.014)
	k.box(Vector3(0.44, 0.5, 0.014), Vector3(1.28, 0.5, 1.214), TEAL.lightened(0.05), Vector3.ZERO, 0.004)
	for y: float in [0.34, 0.66]:
		k.cyl(0.011, 0.07, Vector3(1.05, y, 1.214), GUNMETAL, Vector3.ZERO, 0.003, 8)
	k.box(Vector3(0.52, 0.05, 0.46), Vector3(1.28, 1.06, 0.98), GUNMETAL, Vector3(-12, 0, 0), 0.008)
	k.cyl(0.03, 0.03, Vector3(1.14, 1.1, 1.08), RED, Vector3(-12, 0, 0), 0.008, 10)
	k.box(Vector3(0.03, 0.06, 0.03), Vector3(1.42, 1.115, 1.06), STEEL, Vector3(-30, 0, 0), 0.006)
	k.pipe(Vector3(1.28, 1.08, 0.86), Vector3(1.28, 1.32, 0.82), 0.014, GUNMETAL, false)
	k.box(Vector3(0.44, 0.27, 0.03), Vector3(1.28, 1.4, 0.84), DARK, Vector3(-18, 0, 0), 0.01)
	k.glow_box(Vector3(0.38, 0.21, 0.01), Vector3(1.28, 1.404, 0.857), CYAN, Vector3(-18, 0, 0))
	for i: int in 3:
		k.glow_box(Vector3(0.035, 0.035, 0.012), Vector3(1.16 + i * 0.12, 0.85, 1.214), [MINT, AMBER, MINT][i])
	# Parts crates by the left post, a power cell, cable trunking along the floor.
	for i: int in 2:
		for j: int in 2:
			k.box(Vector3(0.34, 0.22, 0.38), Vector3(-1.3, 0.3 + j * 0.24, 1.02 - i * 0.02 * j), [CREAM, GUNMETAL, TEAL_D][(i + j) % 3], Vector3(0, 4.0 * j, 0), 0.016)
	k.box(Vector3(0.05, 0.03, 0.4), Vector3(-1.3, 0.66, 1.02), DARK, Vector3.ZERO, 0.006)
	k.pipe(Vector3(-1.15, 0.2, -1.22), Vector3(-1.15, 2.1, -1.22), 0.045, GUNMETAL, true)
	k.box(Vector3(0.28, 0.34, 0.2), Vector3(0.95, 0.38, -0.9), DARK, Vector3.ZERO, 0.03)
	for y: float in [0.28, 0.48]:
		k.box(Vector3(0.3, 0.025, 0.22), Vector3(0.95, y, -0.9), STEEL, Vector3.ZERO, 0.004)
	k.glow_box(Vector3(0.14, 0.03, 0.01), Vector3(0.95, 0.38, -0.798), CYAN)
	k.box(Vector3(0.06, 0.03, 1.7), Vector3(1.08, 0.215, -0.1), DARK, Vector3.ZERO, 0.008)
	k.cable([Vector3(1.28, 0.25, 0.8), Vector3(1.12, 0.24, 0.72), Vector3(1.08, 0.24, 0.6)], 0.02)
	# [art-bases] The bay is where every robot is made: it is lit inside (a strip lamp under the middle
	# roof bow, on whenever the bay has power) and a rack on the left wall holds the parts robots are
	# made of: two wheels, two shell domes, a drive unit. So the mouth is never a dark hole and you
	# can tell what comes out of it.
	k.box(Vector3(1.0, 0.05, 0.14), Vector3(0, 2.41, -0.5), TEAL_D, Vector3.ZERO, 0.01)
	k.glow_box(Vector3(0.9, 0.02, 0.09), Vector3(0, 2.38, -0.5), WARM)
	k.light(Vector3(0, 2.1, -0.3), WARM, 0.55, 3.8)
	for y: float in [0.82, 1.42]:
		k.box(Vector3(0.26, 0.03, 1.3), Vector3(-1.07, y, -0.35), TEAL_D, Vector3.ZERO, 0.006)
	for z: float in [-0.72, -0.36]:
		k.cyl(0.15, 0.1, Vector3(-1.07, 0.985, z), RUBBER, Vector3(0, 0, 90), 0.03, 12)
		k.cyl(0.07, 0.11, Vector3(-1.07, 0.985, z), STEEL, Vector3(0, 0, 90), 0.0, 8)
	k.box(Vector3(0.2, 0.2, 0.3), Vector3(-1.07, 0.935, 0.02), TEAL_D, Vector3.ZERO, 0.03)
	k.cyl(0.05, 0.06, Vector3(-1.07, 0.935, 0.2), STEEL, Vector3(90, 0, 0), 0.01, 10)
	for z: float in [-0.7, -0.22]:
		k.dome(0.17, 0.2, Vector3(-1.07, 1.435, z), "paint", CREAM)
	k.light(Vector3(0, 1.9, 0.9), WARM, 0.3, 2.2)
	return k


## The Bot Bay's round pad and its ring of lights: lit only while a robot is being put together.
static func bot_bay_pad() -> Kit:
	var k := Kit.new()
	k.cyl(0.62, 0.06, Vector3(0, 0.25, 0.0), GUNMETAL, Vector3.ZERO, 0.02, 24)
	for i: int in 18:
		var a: float = TAU * i / 18.0
		k.glow_box(Vector3(0.11, 0.02, 0.035), Vector3(cos(a) * 0.54, 0.285, sin(a) * 0.54), CYAN, Vector3(0, -rad_to_deg(a) + 90.0, 0))
	k.light(Vector3(0, 1.4, 0.1), CYAN, 0.9, 3.2)
	return k


## The bay pad, its ring and light: lit only while a bot is being built.
static func fabricator_bay() -> Kit:
	var k := Kit.new()
	k.cyl(0.7, 0.06, Vector3(-0.3, 0.29, -0.4), GUNMETAL, Vector3.ZERO, 0.02, 24)
	for i: int in 20:  # a thin ring of lights round the pad (not a lit disc)
		var a: float = TAU * i / 20.0
		k.glow_box(Vector3(0.12, 0.02, 0.035), Vector3(-0.3 + cos(a) * 0.62, 0.325, -0.4 + sin(a) * 0.62), CYAN, Vector3(0, -rad_to_deg(a) + 90.0, 0))
	for s: float in [-1.0, 1.0]:
		k.glow_box(Vector3(0.03, 1.8, 0.03), Vector3(s * 1.28, 1.4, 0.75), CYAN)
	k.light(Vector3(-0.3, 1.6, -0.2), CYAN, 0.9, 3.5)
	return k


## The fabricator arm's parts (each sits on its own node): "base" turret, "upper" arm, "fore" arm.
static func arm_part(part: String) -> Kit:
	var k := Kit.new()
	match part:
		"base":
			k.cyl(0.28, 0.12, Vector3(0, 0.06, 0), GUNMETAL, Vector3.ZERO, 0.03, 16)
			k.cyl(0.2, 0.3, Vector3(0, 0.27, 0), ORANGE, Vector3.ZERO, 0.04, 16)
			k.cyl(0.13, 0.26, Vector3(0, 0.42, 0), DARK, Vector3(90, 0, 0), 0.03, 14)
		"upper":
			k.box(Vector3(0.16, 0.9, 0.16), Vector3(0, 0.45, 0), ORANGE, Vector3.ZERO, 0.04)
			k.pipe(Vector3(0.1, 0.1, 0.06), Vector3(0.1, 0.8, 0.06), 0.02, RUBBER, false)
			k.cyl(0.11, 0.22, Vector3(0, 0.9, 0), DARK, Vector3(90, 0, 0), 0.03, 14)
		_:
			k.box(Vector3(0.13, 0.7, 0.13), Vector3(0, 0.35, 0), ORANGE, Vector3.ZERO, 0.035)
			k.cyl(0.08, 0.1, Vector3(0, 0.74, 0), GUNMETAL, Vector3.ZERO, 0.02, 12)
			for s: float in [-1.0, 1.0]:
				k.box(Vector3(0.03, 0.16, 0.06), Vector3(s * 0.06, 0.86, 0), STEEL, Vector3(0, 0, s * -12.0), 0.01)
			k.glow_box(Vector3(0.03, 0.03, 0.02), Vector3(0, 0.6, 0.07), WARM)
	return k

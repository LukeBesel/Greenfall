class_name AnvilHubs
extends RefCounted
## [anvil-bases] Anvil's extra hub prefabs, so the planet's 20 bases are not all the same foundry
## yard. Each is a different kind of industrial place with its own silhouette from the air:
##   rolling_mill    a long saw-tooth mill shed, coil stacks on cradles, a portal gantry crane
##   slag_quarry     a horseshoe of terraced slag tips, a tipping rail on a trestle with ladle
##                   pot cars, dumped pots, a frozen slag tongue, a brick winch house and incline
##   rail_depot      ore wagons on four sidings, a water tower, a sand tower, a signal gantry,
##                   a turntable and a three-stall brick roundhouse
##   cooling_towers  squat hyperboloid cooling towers on raked legs over basins, big pipes to a
##                   brick pump house, a transformer yard
##   furnace_row     a workers' town: terraced brick houses on a street, the canteen with its
##                   sign, a little square with the anvil monument, lamps and benches
##   ore_dock        a canal between quay walls with ore barges, a ship loader on rails, hopper
##                   bins on a conveyor, a bucket-wheel reclaimer on its ore stockpile
## Built like AnvilSites._foundry_yard: the shared art kit (KitMesh builders, KitBuilding), a few
## named nodes per hub (one surface per material), trash / edge ring / ground cover from
## AnvilSites, KitBatch + PropBatch merged by the caller. Every hub keeps a 12 m clear core round
## the origin (the hub's own depot, bench, door and rocket pad), and leaves ways in and out.
## Stage 1 is a trashed ruin (rust, soot, broken roofs, junk); restoration clears it, cools the
## slag, greens the ground; stage 4-5 adds roof and wall gardens and thin warm light lines.
## opts {"seed": int} or {"hub_index": int} turns the whole yard to a heading of its own.

const Batch = PropBatch.Batch
const IDS: Array[String] = ["rolling_mill", "slag_quarry", "rail_depot", "cooling_towers", "furnace_row", "ore_dock"]
## Each of bases 2 to 7 has its own paint: crane blue, winch amber, signal red, verdigris, foundry
## red, ivory.
const DEFAULT_ACCENT: Dictionary = {"rolling_mill": "#2f62a0", "slag_quarry": "#e0a21e", "rail_depot": "#b02a22",
	"cooling_towers": "#2f8f86", "furnace_row": "#c4461c", "ore_dock": "#e2dac4"}
## Front doors on the workers' row.
const DOORS: Array[String] = ["#7a2e22", "#2f4f5a", "#4d5a2a", "#8a6a2a", "#5a3a4a", "#3a3a3a"]

## [anvil-looks] Bases 11 to 20: each a design of its own in place of the prefab its
## data/planets.json entry names (keyed by the hub's id, AnvilSites passes opts.hub). Each has its
## own centrepiece, landmark name and accent paint, so no two bases on Anvil read as one place:
##   switchback_yard  a brick bank climbed by a three-leg zig-zag track, a signal box at its foot
##   raincatch        tall rain funnels on single stems over a bank of settling basins
##   kiln_street      three brick bottle kilns on a cobbled street, a drying shed, one short row
##   bucket_bend      a canal bending round the yard, the bucket wheel reaching over it, a
##                    bucket elevator up to the ore bins
##   twin_flues       two matched stacks joined by a high bridge over a brick boiler house, an
##                    open casting floor of ingot moulds
##   ribbon_mill      a barrel-vault mill, steel strip looping up a tall tower and out in a ribbon
##   blackglass_cut   a straight cut between slag banks, its north wall a face of black glass,
##                    cut blocks and a derrick
##   roundhouse_end   the roundhouse itself: eight stalls round the turntable, the end of the line
##   pipe_orchard     rows of standpipes branching like trees under an overhead trellis, the old
##                    manifold in the middle
##   lantern_court    brick homes on three sides of a court, strings of lanterns, a great lamp
const LOOKS: Dictionary = {
	"switchback_yard": {"prefab": "rail_depot", "accent": "#d0661e", "landmark": "Signal Box"},
	"raincatch": {"prefab": "cooling_towers", "accent": "#4a7f93", "landmark": "Great Funnel"},
	"kiln_street": {"prefab": "furnace_row", "accent": "#b5532e", "landmark": "Bottle Kilns"},
	"bucket_bend": {"prefab": "ore_dock", "accent": "#5d6b2e", "landmark": "Bucket Wheel"},
	"twin_flues": {"prefab": "foundry_yard", "accent": "#a8321c", "landmark": "Flue Bridge"},
	"ribbon_mill": {"prefab": "rolling_mill", "accent": "#8fa3ad", "landmark": "Looping Tower"},
	"blackglass_cut": {"prefab": "slag_quarry", "accent": "#6a4a7a", "landmark": "Glass Face"},
	"roundhouse_end": {"prefab": "rail_depot", "accent": "#2f5d4e", "landmark": "Roundhouse"},
	"pipe_orchard": {"prefab": "cooling_towers", "accent": "#d9a441", "landmark": "Manifold Tree"},
	"lantern_court": {"prefab": "furnace_row", "accent": "#7a2e3a", "landmark": "Great Lantern"},
}

static var _mats: Dictionary = {}


## How this base differs from another of the same prefab.
class Var:
	extends RefCounted
	var varied: bool = false
	var seed_v: int = 0
	var rng := RandomNumberGenerator.new()
	var accent: String = "#c4461c"
	var yaw: float = 0.0
	var alt: int = 0


static func variation(site_id: String, opts: Dictionary) -> Var:
	var v := Var.new()
	if opts.has("seed") or opts.has("hub_index"):
		v.varied = true
		v.seed_v = int(opts["seed"]) if opts.has("seed") else int(opts["hub_index"]) * 7919 + 101
		v.rng.seed = hash(site_id) ^ (v.seed_v * 2654435761)
		v.rng.randi()  # keeps every base's heading what it was in older saves
		v.yaw = v.rng.randf() * TAU
	else:
		v.rng.seed = hash(site_id)
	# [anvil-looks] Every base keeps its own paint and layout; only its heading turns. [anvil-old] So do
	# bases 2 to 7: each of their prefabs is one base now, and its landmark spot is placed for it.
	v.seed_v = 0
	v.alt = 0
	v.accent = str((LOOKS[site_id] as Dictionary)["accent"]) if LOOKS.has(site_id) else str(DEFAULT_ACCENT.get(site_id, "#c4461c"))
	return v


static func has(site_id: String) -> bool:
	return site_id in IDS or LOOKS.has(site_id)


## [anvil-looks] The design a base builds: its own (LOOKS) when the hub's id names one and the
## prefab it stands in for matches (or the id is asked for directly, as the preview does), else "".
static func look_id(site_id: String, opts: Dictionary) -> String:
	if LOOKS.has(site_id):
		return site_id
	var hub: Variant = opts.get("hub", {})
	var id: String = str((hub as Dictionary).get("id", "")) if hub is Dictionary else ""
	if LOOKS.has(id) and str((LOOKS[id] as Dictionary)["prefab"]) == site_id:
		return id
	return ""


## The hub's build steps (each a short piece of work, so build_async can yield between them).
static func steps(site_id: String, kit: AnvilEnv, root: Node3D, stage: int, restoration: float, opts: Dictionary = {}) -> Array[Callable]:
	var v: Var = variation(site_id, opts)
	match site_id:
		"rolling_mill":
			return _rolling_mill(kit, root, stage, restoration, v)
		"slag_quarry":
			return _slag_quarry(kit, root, stage, restoration, v)
		"rail_depot":
			return _rail_depot(kit, root, stage, restoration, v)
		"cooling_towers":
			return _cooling_towers(kit, root, stage, restoration, v)
		"furnace_row":
			return _furnace_row(kit, root, stage, restoration, v)
		"ore_dock":
			return _ore_dock(kit, root, stage, restoration, v)
		"switchback_yard":
			return _switchback_yard(kit, root, stage, restoration, v)
		"raincatch":
			return _raincatch(kit, root, stage, restoration, v)
		"kiln_street":
			return _kiln_street(kit, root, stage, restoration, v)
		"bucket_bend":
			return _bucket_bend(kit, root, stage, restoration, v)
		"twin_flues":
			return _twin_flues(kit, root, stage, restoration, v)
		"ribbon_mill":
			return _ribbon_mill(kit, root, stage, restoration, v)
		"blackglass_cut":
			return _blackglass_cut(kit, root, stage, restoration, v)
		"roundhouse_end":
			return _roundhouse_end(kit, root, stage, restoration, v)
		"pipe_orchard":
			return _pipe_orchard(kit, root, stage, restoration, v)
		"lantern_court":
			return _lantern_court(kit, root, stage, restoration, v)
	return []


# --- Shared ------------------------------------------------------------------------------------

static func x(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot_deg)


static func _pal(base: Dictionary, v: Var) -> Dictionary:
	var p: Dictionary = base.duplicate()
	p["accent"] = v.accent
	p["crate"] = v.accent
	return p


static func _b(stage: int, seed_v: int, palette: Dictionary) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_v, palette, AnvilKit.kit_state(stage))


## Materials the kit has no key for (brick, roofing, water...): builder parts under these keys
## get them after KitMat has dressed the rest (node()).
static func mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: Material
	match key:
		"brick":
			m = AssetLib.pbr_material("red_brick", 0.5, Color(0.76, 0.5, 0.41), true)  # [anvil-bases2] was a pale salmon (0.92, 0.7, 0.6)
		"brick_soot":
			m = AssetLib.pbr_material("red_brick", 0.5, Color(0.5, 0.36, 0.31), true)
		"roofing":
			m = AssetLib.pbr_material("corrugated_iron", 0.35, Color(0.95, 0.8, 0.7), true)
		"roofing_soot":
			m = AssetLib.pbr_material("rusted_shutter", 0.35, Color(0.62, 0.46, 0.4), true)
		"slate":
			m = AssetLib.pbr_material("painted_metal_shutter", 0.7, Color(0.36, 0.36, 0.4), true)
		"slate_soot":
			m = AssetLib.pbr_material("painted_metal_shutter", 0.7, Color(0.22, 0.2, 0.2), true)
		"cobble":
			m = AssetLib.pbr_material("brick_wall_02", 0.45, Color(0.62, 0.52, 0.48), true)
		"cobble_soot":
			m = AssetLib.pbr_material("brick_wall_02", 0.45, Color(0.42, 0.32, 0.28), true)
		"cinder":  # [anvil-bases2] dark ballast and cinder floors
			m = AssetLib.pbr_material("brick_wall_02", 0.4, Color(0.3, 0.26, 0.25), true)
		"cinder_soot":
			m = AssetLib.pbr_material("brick_wall_02", 0.4, Color(0.24, 0.19, 0.17), true)
		"iron":  # dark cast iron
			m = AssetLib.pbr_material("rusty_metal_03", 0.5, Color(0.34, 0.3, 0.3), true)
		"iron_soot":
			m = AssetLib.pbr_material("rusty_metal_03", 0.5, Color(0.3, 0.23, 0.2), true)
		"oxide":  # oxide-red plate
			m = AssetLib.pbr_material("rusty_metal_02", 0.5, Color(0.62, 0.3, 0.2), true)
		"oxide_soot":
			m = AssetLib.pbr_material("rusty_metal_02", 0.5, Color(0.5, 0.25, 0.17), true)
		"blackglass", "blackglass_soot":
			# Slag cooled to glass: dark, a hard clear shine once the soot is off it, with the ripples and
			# bands it froze in (one plain colour read as a cut-out against the bank).
			var g := AssetLib.pbr_material("quarry_wall", 0.22, Color(0.2, 0.18, 0.26) if key == "blackglass" else Color(0.34, 0.26, 0.23), true)
			g.metallic = 0.0
			g.metallic_texture = null
			g.roughness_texture = null
			g.roughness = 0.34 if key == "blackglass" else 0.55
			g.normal_scale = 0.55 if key == "blackglass" else 0.9
			g.metallic_specular = 0.45
			g.vertex_color_use_as_albedo = true
			g.cull_mode = BaseMaterial3D.CULL_DISABLED
			m = g
		"water", "water_soot":
			var w := StandardMaterial3D.new()
			w.albedo_color = Color(0.16, 0.3, 0.29, 0.86) if key == "water" else Color(0.09, 0.06, 0.04, 0.95)
			w.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			w.roughness = 0.06 if key == "water" else 0.35
			w.metallic = 0.15
			w.render_priority = -1
			m = w
	_mats[key] = m
	return m


## Commits a builder like AnvilKit.node, then puts the brick / roofing / water materials on
## their surfaces (sooted variants while ruined).
static func node(b: KitMesh.Builder, root: Node3D, nm: String, powered: bool) -> MeshInstance3D:
	var mi: MeshInstance3D = AnvilKit.node(b, root, nm, powered)
	AnvilReclaimer.mount_all(b, root, powered)
	var am: ArrayMesh = mi.mesh as ArrayMesh
	var soot: bool = b.state == "broken"
	for s: int in am.get_surface_count():
		var k: String = am.surface_get_name(s)
		if k in ["brick", "roofing", "slate", "cobble", "water", "cinder", "iron", "oxide"]:
			mi.set_surface_override_material(s, mat(k + ("_soot" if soot else "")))
		elif k == "rusty" or (k == "paint" and soot):
			mi.set_surface_override_material(s, weathered(k, b.state, mi.get_surface_override_material(s)))
		elif k == "concrete":
			mi.set_surface_override_material(s, dusty_concrete(b.state, mi.get_surface_override_material(s)))
	return mi


## The kit's concrete comes out near black under Anvil's low sun, with no grain left on a tower or a
## plinth: a paler copy with a larger, deeper grain (the kit itself is untouched).
static func dusty_concrete(state: String, src: Material) -> Material:
	var ck: String = "dusty_concrete:" + state
	if _mats.has(ck):
		return _mats[ck]
	var sm: ShaderMaterial = src as ShaderMaterial
	if sm == null:
		return src
	var m: ShaderMaterial = sm.duplicate()
	m.set_shader_parameter("base_tint", Color(1.0, 0.91, 0.82))
	m.set_shader_parameter("tex_scale", 0.27)
	m.set_shader_parameter("base_normal_strength", 1.3)
	_mats[ck] = m
	return m


## [anvil-bases2] The kit's worn paint chips to a pale plate and its rust is a pale orange: under
## Anvil's light a ruined base read cream. Anvil's own wear: ruined paint keeps its colour under
## soot and chips to dark iron, rusty parts are oxide red over dark iron. Copies of the kit's
## materials (one per key and state), so the kit itself is untouched.
static func weathered(key: String, state: String, src: Material) -> Material:
	var ck: String = "weathered:%s:%s" % [key, state]
	if _mats.has(ck):
		return _mats[ck]
	var sm: ShaderMaterial = src as ShaderMaterial
	if sm == null:
		return src
	var m: ShaderMaterial = sm.duplicate()
	m.set_shader_parameter("base_tint", Color(0.36, 0.3, 0.28))
	m.set_shader_parameter("base_metallic", 0.35)
	if key == "rusty":
		m.set_shader_parameter("paint_amount", 1.0)
		m.set_shader_parameter("paint_color", Color(0.36, 0.14, 0.08) if state == "broken" else Color(0.42, 0.17, 0.1))
		m.set_shader_parameter("paint_roughness", 0.9)
		m.set_shader_parameter("paint_saturation", 0.0)
		m.set_shader_parameter("edge_wear", 0.6)
		m.set_shader_parameter("patch_wear", 0.5)
		m.set_shader_parameter("rust", 0.15)
		m.set_shader_parameter("fade", 0.0)
		m.set_shader_parameter("dust", 0.3)
	else:
		m.set_shader_parameter("rust", 0.2)
		m.set_shader_parameter("fade", 0.18)
		m.set_shader_parameter("dust", 0.4)
		m.set_shader_parameter("patch_wear", 0.45)
	_mats[ck] = m
	return m


## [anvil-bases2] A flat themed floor (cinder, cobbles, plates): its own node, under 0.9 m tall, so
## it draws but is never a wall (SitePrefab only makes colliders for meshes 0.9 m tall or more).
static func floor_node(root: Node3D, stage: int, seed_v: int, pal: Dictionary, nm: String, fill: Callable) -> void:
	var b := _b(stage, seed_v, pal)
	fill.call(b)
	var mi: MeshInstance3D = node(b, root, nm, false)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Extruded polygon (x, y) along z (depth centred on 0), flat shaded, with the kit's vertex data
## (edge mask on the rims, AO at the bottom). Cached.
static func prism(poly: PackedVector2Array, depth: float) -> Array:
	var key: String = "anvprism:%d:%.3f" % [str(poly).hash(), depth]
	return KitMesh._prim(key, func() -> Array: return _prism(poly, depth))


static func _prism(poly: PackedVector2Array, depth: float) -> Array:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cc := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var n: int = poly.size()
	var cen := Vector2.ZERO
	var ymin: float = INF
	for p: Vector2 in poly:
		cen += p / n
		ymin = minf(ymin, p.y)
	var hz: float = depth * 0.5
	var ao := func(y: float) -> float: return lerpf(0.55, 1.0, clampf((y - ymin) / 1.2, 0.0, 1.0))
	for sgn: float in [-1.0, 1.0]:
		var base: int = v.size()
		var nrm := Vector3(0, 0, sgn)
		for p: Vector2 in poly:
			v.append(Vector3(p.x, p.y, hz * sgn))
			nn.append(nrm)
			cc.append(Color(0.0, ao.call(p.y), 0.5))
			uv.append(p)
		for k: int in range(1, n - 1):
			KitMesh._emit_tri(idx, base, base + k, base + k + 1, v[base], v[base + k], v[base + k + 1], nrm)
	for k: int in n:
		var a: Vector2 = poly[k]
		var c: Vector2 = poly[(k + 1) % n]
		var e: Vector2 = c - a
		var n2 := Vector2(e.y, -e.x).normalized()
		if n2.dot((a + c) * 0.5 - cen) < 0.0:
			n2 = -n2
		var nrm3 := Vector3(n2.x, n2.y, 0)
		var base2: int = v.size()
		var l: float = e.length()
		# The worn edge is a strip at each end. With only the four corners every point of a side was "edge",
		# so a ruined wagon lost all its paint and stood there black.
		var rim: float = minf(0.12, hz * 0.4)
		for zz: float in [-hz, -hz + rim, hz - rim, hz]:
			for p2: Vector2 in [a, c]:
				v.append(Vector3(p2.x, p2.y, zz))
				nn.append(nrm3)
				cc.append(Color(1.0 if absf(zz) > hz - 0.001 else 0.0, ao.call(p2.y), 0.5))
				uv.append(Vector2((l if p2 == c else 0.0) + zz, p2.y))
		for q: int in [0, 2, 4]:
			var i0: int = base2 + q
			KitMesh._emit_tri(idx, i0, i0 + 1, i0 + 3, v[i0], v[i0 + 1], v[i0 + 3], nrm3)
			KitMesh._emit_tri(idx, i0, i0 + 3, i0 + 2, v[i0], v[i0 + 3], v[i0 + 2], nrm3)
	return [v, nn, cc, uv, idx]


## A ring band (lathe) between radii r0..r1 and heights y0..y1, optionally a partial arc.
static func ring(r0: float, r1: float, y0: float, y1: float, sides: int = 32, arc_deg: float = 360.0) -> Array:
	return KitMesh.lathe(PackedVector3Array([Vector3(r1, y0, 1), Vector3(r1, y1, 1), Vector3(r0, y1, 1), Vector3(r0, y0, 1), Vector3(r1, y0, 1)]), sides, arc_deg)


## Turns the lathe arc's start (+X) to angle a0 (radians, x = cos, z = sin) about c.
static func arc_xf(c: Vector3, a0: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -a0), c)


## Ground, core apron, edge ring, trash and plants for a hub: the shared dressing, as steps.
static func _dressing(kit: AnvilEnv, root: Node3D, stage: int, r: float, seed_v: int, keep_r: float = 13.0, trash_n: int = 700) -> Array[Callable]:
	var out: Array[Callable] = []
	out.append(func() -> void: AnvilSites.edge_ring(kit, root, 46.0, r, 1500 + seed_v))
	out.append(func() -> void: AnvilSites.trash(kit, root, 46.0, keep_r, trash_n, r, 500 + seed_v))
	out.append(func() -> void: AnvilSites.ground_cover(kit, root, 46.0, keep_r, r, 600 + seed_v))
	return out


static func _ground(kit: AnvilEnv, root: Node3D, stage: int, seed_v: int, apron: Vector2, apron_at: Vector3 = Vector3(0, 0, -1)) -> void:
	AnvilSites.ground_patch(kit, root, 48.0, seed_v)
	AnvilSites._kit_patch(root, apron, stage, seed_v % 50 + 3, apron_at)


static func _lamps(b: KitMesh.Builder, at: Array) -> void:
	for p: Vector3 in at:
		KitProps.lamp_post(b, x(p, Vector3(0, b.rng.randf_range(0, 360), 0)), 5.5, b.state)


## Restored touch: a planter with a thin warm light line along its front.
static func _planter_line(b: KitMesh.Builder, t: Transform3D, length: float) -> void:
	KitProps.planter(b, t, length, "restored")
	b.add("trim:warm", KitMesh.bevel_box(Vector3(length * 0.9, 0.04, 0.04), 0.01), t * x(Vector3(0, 0.36, 0.37)))


## A vertical garden panel on a wall: a planted mat with a sill (restored).
static func _wall_garden(b: KitMesh.Builder, t: Transform3D, w: float, h: float) -> void:
	b.box("dark_steel", Vector3(w + 0.1, 0.12, 0.3), t * x(Vector3(0, 0.06, 0.12)), 0.02)
	AnvilKit.planting(b, Vector3(w, h, 0.22), t * x(Vector3(0, h * 0.5 + 0.1, 0.11)))
	for k: int in int(w / 0.8):
		KitProps.bush(b, t * x(Vector3(-w * 0.5 + 0.4 + k * 0.8, h * b.rng.randf_range(0.2, 0.9), 0.22)), b.rng.randf_range(0.2, 0.34))


## A brick building: walls, plinth, windows (boarded or dark when ruined, warm when powered),
## a door, and a gable roof along local x (or a flat roof with a parapet).
static func brick_block(b: KitMesh.Builder, t: Transform3D, size: Vector3, opts: Dictionary = {}) -> void:
	var st: String = b.state
	var broken: bool = st == "broken"
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	b.box("concrete", Vector3(w + 0.3, 0.5, d + 0.3), t * x(Vector3(0, 0.25, 0)), 0.05)
	b.box("brick", Vector3(w, h - 0.5, d), t * x(Vector3(0, 0.5 + (h - 0.5) * 0.5, 0)), 0.03)
	# string course and eaves band
	b.box("concrete", Vector3(w + 0.12, 0.18, d + 0.12), t * x(Vector3(0, h - 0.09, 0)), 0.03)
	var roof: String = str(opts.get("roof", "gable"))
	var roof_key: String = str(opts.get("roof_key", "slate"))
	var hole: bool = bool(opts.get("roof_hole", false))
	if roof == "gable":
		var rise: float = float(opts.get("rise", d * 0.42))
		var poly := PackedVector2Array([Vector2(-d * 0.5 - 0.35, -0.1), Vector2(d * 0.5 + 0.35, -0.1), Vector2(0, rise)])
		if hole and broken:
			# Fallen in: the rafters show, a slope of slates is left on one side.
			var half := PackedVector2Array([Vector2(-d * 0.5 - 0.35, -0.1), Vector2(0, -0.1), Vector2(0, rise)])
			b.add(roof_key, prism(half, w + 0.3), t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, h, 0)))
			for k: int in int(w / 0.9):
				var px: float = -w * 0.5 + 0.45 + k * 0.9
				b.rod("rusty", t * Vector3(px, h, d * 0.5), t * Vector3(px, h + rise - 0.1, 0), 0.06, 4)
			b.rod("rusty", t * Vector3(-w * 0.5, h + rise - 0.1, 0), t * Vector3(w * 0.5, h + rise - 0.1, 0), 0.09, 5)
		else:
			b.add(roof_key, prism(poly, w + 0.3), t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, h, 0)))
		# gable ends in brick
		var gab := PackedVector2Array([Vector2(-d * 0.5, 0), Vector2(d * 0.5, 0), Vector2(0, rise - 0.3)])
		for sx: float in [-1.0, 1.0]:
			b.add("brick", prism(gab, 0.3), t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(sx * (w * 0.5 - 0.15), h, 0)))
	else:
		b.box(roof_key, Vector3(w - 0.2, 0.2, d - 0.2), t * x(Vector3(0, h - 0.05, 0)), 0.03)
		for sz: float in [-1.0, 1.0]:
			b.box("brick", Vector3(w + 0.1, 0.7, 0.3), t * x(Vector3(0, h + 0.35, sz * (d * 0.5 - 0.1))), 0.03)
		for sx: float in [-1.0, 1.0]:
			b.box("brick", Vector3(0.3, 0.7, d), t * x(Vector3(sx * (w * 0.5 - 0.1), h + 0.35, 0)), 0.03)
	# windows on the front (+z) and back
	var win: Vector2 = opts.get("win", Vector2(1.1, 1.5))
	var rows: Array = opts.get("win_rows", [h * 0.55])
	var nwin: int = int(opts.get("win_n", maxi(1, int(w / 2.6))))
	var door_at: float = float(opts.get("door", 0.0))
	var door_key: String = str(opts.get("door_key", "paint:accent"))
	for side: float in [1.0, -1.0] if bool(opts.get("back_windows", true)) else [1.0]:
		for ry: float in rows:
			for k: int in nwin:
				var wx: float = -w * 0.5 + w * (k + 0.5) / nwin
				if side > 0 and ry - win.y * 0.5 - 0.12 < 3.01 and absf(wx - door_at) < 0.9 + win.x * 0.5 and opts.has("door"):
					continue
				window(b, t * x(Vector3(wx, ry, side * d * 0.5), Vector3(0, 0 if side > 0 else 180, 0)), win, broken and b.rng.randf() < 0.45)
	if opts.has("door"):
		var dt: Transform3D = t * x(Vector3(door_at, 0.5, d * 0.5))
		for step: int in 3:
			var depth := 1.05 - step * 0.32
			b.box("concrete", Vector3(1.5, 0.17, depth), dt * x(Vector3(0, -0.42 + step * 0.167, depth * 0.5)), 0.02)
		b.box("dark_steel", Vector3(1.25, 2.3, 0.1), dt * x(Vector3(0, 1.15, 0.02)), 0.02)
		b.box(door_key if not broken or b.rng.randf() < 0.5 else "rusty", Vector3(1.0, 2.1, 0.08), dt * x(Vector3(0, 1.05, 0.06)), 0.02)
		b.box("concrete", Vector3(1.5, 0.22, 0.2), dt * x(Vector3(0, 2.4, 0.08)), 0.03)


## A sash window: concrete sill and lintel, a frame, glass (or boards when ruined).
static func window(b: KitMesh.Builder, t: Transform3D, size: Vector2, boarded: bool) -> void:
	b.box("concrete", Vector3(size.x + 0.3, 0.12, 0.22), t * x(Vector3(0, -size.y * 0.5 - 0.06, 0.06)), 0.02)
	b.box("concrete", Vector3(size.x + 0.3, 0.2, 0.1), t * x(Vector3(0, size.y * 0.5 + 0.1, 0.02)), 0.02)
	b.box("paint:main", Vector3(size.x, size.y, 0.06), t * x(Vector3(0, 0, 0.0)), 0.015)
	if boarded:
		for k: int in 3:
			b.box("rusty", Vector3(size.x + 0.2, 0.22, 0.05), t * x(Vector3(0, -size.y * 0.3 + k * size.y * 0.3, 0.06), Vector3(0, 0, b.rng.randf_range(-12, 12))), 0.01)
	else:
		b.add("sash", KitMesh.quad(size - Vector2(0.14, 0.14)), t * x(Vector3(0, 0, 0.05)))
		b.box("paint:main", Vector3(size.x - 0.1, 0.06, 0.06), t * x(Vector3(0, 0, 0.05)), 0.01)


static func _cyl_x(r: float, l: float) -> Transform3D:
	## A +Y primitive laid along +X (start at the origin).
	return Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO)


# --- rolling_mill ------------------------------------------------------------------------------

## A long mill shed with a saw-tooth roof: panel walls, door openings with lintels, glazed north
## lights, missing teeth and panels when ruined, a planted roof and an eaves light when restored.
static func saw_shed(b: KitMesh.Builder, t: Transform3D, length: float, width: float, wall_h: float, teeth: int, doors: Array) -> void:
	var st: String = b.state
	var broken: bool = st == "broken"
	var restored: bool = st == "restored"
	var hl: float = length * 0.5
	var hw: float = width * 0.5
	b.box("concrete", Vector3(length + 0.8, 0.6, width + 0.8), t * x(Vector3(0, 0.3, 0)), 0.08)
	var opts: Dictionary = {"panel": Vector2(2.4, 1.6), "bolts": false, "missing": 0.16 if broken else 0.0, "tilt": 1.0 if broken else 0.0,
		"patch": 0.18 if st == "repaired" else 0.0, "key": "paint:main", "key2": "paint:accent", "depth": 0.14}
	for side: float in [-1.0, 1.0]:
		var segs: Array = [[-hl, hl]]
		if side > 0.0:
			segs = []
			var x0: float = -hl
			for dx: float in doors:
				segs.append([x0, dx - 3.5])
				x0 = dx + 3.5
			segs.append([x0, hl])
		for sg: Array in segs:
			var w: float = float(sg[1]) - float(sg[0])
			if w < 0.5:
				continue
			var wt: Transform3D = t * x(Vector3(float(sg[1]) if side < 0.0 else float(sg[0]), 0.6, side * hw), Vector3(0, 180 if side < 0.0 else 0, 0))
			KitMesh.panel_wall(b, w, wall_h, wt, opts)
	for ex: float in [-1.0, 1.0]:
		var et: Transform3D = t * x(Vector3(ex * hl, 0.6, ex * hw), Vector3(0, 90 * ex, 0))
		KitMesh.panel_wall(b, width, wall_h, et, opts)
	# Door openings: lintel girder, hazard posts, a roller shutter half up (fallen when ruined).
	for dx: float in doors:
		b.box("dark_steel", Vector3(7.4, 1.0, 0.5), t * x(Vector3(dx, wall_h + 0.1, hw)), 0.05)
		for sx: float in [-1.0, 1.0]:
			b.box("hazard", Vector3(0.45, wall_h - 0.4, 0.45), t * x(Vector3(dx + sx * 3.5, 0.6 + (wall_h - 0.4) * 0.5, hw)), 0.05)
		if broken:
			b.box("rusty", Vector3(6.4, 0.12, 3.0), t * x(Vector3(dx, 0.75, hw + 1.6), Vector3(4, 8, 3)), 0.02)
		else:
			b.box("paint:accent", Vector3(6.6, 2.2, 0.16), t * x(Vector3(dx, wall_h - 1.2, hw - 0.05)), 0.03)
	# Saw teeth: a sloped roof prism per bay, glazing on the steep face, steel mullions.
	var bay: float = length / teeth
	var rise: float = 3.4
	var tooth := PackedVector2Array([Vector2(0, 0), Vector2(bay, 0), Vector2(bay, rise)])
	var slope_len: float = Vector2(bay, rise).length()
	var ang: float = atan2(rise, bay)
	var y0: float = wall_h + 0.6
	var roof_key: String = "roofing"
	for k: int in teeth:
		var x0: float = -hl + k * bay
		var gone: bool = broken and (k % 4 == 2 or b.rng.randf() < 0.15)
		if gone:
			for zz: float in [-hw, -hw * 0.33, hw * 0.33, hw]:
				b.rod("rusty", t * Vector3(x0, y0, zz), t * Vector3(x0 + bay, y0 + rise, zz), 0.1, 5)
			b.rod("rusty", t * Vector3(x0 + bay, y0 + rise, -hw), t * Vector3(x0 + bay, y0 + rise, hw), 0.12, 5)
			b.rod("rusty", t * Vector3(x0 + bay, y0, -hw), t * Vector3(x0 + bay, y0 + rise, -hw), 0.12, 5)
			continue
		b.add(roof_key, prism(tooth, width + 0.3), t * Transform3D(Basis(), Vector3(x0, y0, 0)))
		var gt: Transform3D = t * x(Vector3(x0 + bay + 0.06, y0 + rise * 0.5, 0))
		for m: int in int(width / 2.0) + 1:
			b.box("dark_steel", Vector3(0.12, rise, 0.12), gt * x(Vector3(0, 0, -hw + m * width / int(width / 2.0))), 0.02)
		if not broken or b.rng.randf() < 0.4:
			b.box("glass", Vector3(0.05, rise - 0.3, width - 0.4), gt, 0.01)
		b.box("dark_steel", Vector3(0.3, 0.3, width + 0.4), t * x(Vector3(x0 + bay, y0 + rise + 0.1, 0)), 0.04)
		if restored:
			var mid := Vector3(x0 + bay * 0.5, y0 + rise * 0.5, 0)
			var n := Vector3(-sin(ang), cos(ang), 0)
			AnvilKit.planting(b, Vector3(slope_len * 0.86, 0.22, width - 1.0), t * Transform3D(Basis(Vector3.BACK, ang), mid + n * 0.12))
	# Eaves gutters, downpipes.
	for side2: float in [-1.0, 1.0]:
		b.box("dark_steel", Vector3(length + 0.4, 0.22, 0.3), t * x(Vector3(0, y0 - 0.05, side2 * (hw + 0.3))), 0.03)
		for k2: int in 4:
			var px: float = -hl + 2.0 + k2 * (length - 4.0) / 3.0
			b.rod("dark_steel", t * Vector3(px, y0, side2 * (hw + 0.35)), t * Vector3(px, 0.7, side2 * (hw + 0.35)), 0.09, 6)
		if restored:
			b.add("trim:warm", KitMesh.bevel_box(Vector3(length - 0.6, 0.05, 0.05), 0.01), t * x(Vector3(0, y0 - 0.35, side2 * (hw + 0.2))))


## A steel coil lying on its side on a cradle (axis along local x).
static func coil(b: KitMesh.Builder, t: Transform3D, r: float, w: float, key: String) -> void:
	var ax: Transform3D = t * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-w * 0.5, r + 0.15, 0))
	b.add(key, KitMesh.bevel_cylinder(r, w, 0.05, 22), ax)
	b.add("dark_steel", KitMesh.bevel_cylinder(r * 0.38, w + 0.04, 0.02, 14), ax * x(Vector3(0, -0.02, 0)))
	b.add("paint:accent", KitMesh.bevel_cylinder(r + 0.015, 0.07, 0.01, 22), ax * x(Vector3(0, w * 0.5 - 0.035, 0)))
	b.box("dark_steel", Vector3(w * 0.8, 0.3, r * 1.3), t * x(Vector3(0, 0.15, 0)), 0.03)


## A portal gantry crane on two ground rails: A-frame legs on bogies, twin box girders, a trolley,
## the hook block on its ropes, an operator's cab. c on the ground, span across local x.
static func gantry(b: KitMesh.Builder, c: Vector3, span: float, h: float, yaw: float, rail_len: float, hook_y: float, sc: float = 1.0) -> void:
	# [anvil-old] sc scales the whole crane (its members with it); span, h, rail_len and hook_y are in crane metres.
	var bs := Basis(Vector3.UP, yaw)
	var st: String = b.state
	var t := Transform3D(bs.scaled(Vector3.ONE * sc), c)
	for sx: float in [-1.0, 1.0]:
		var lx: float = sx * span * 0.5
		# rails (the whole run) on a concrete strip
		b.box("concrete", Vector3(1.2, 0.2, rail_len), t * x(Vector3(lx, 0.1, 0)), 0.04)
		b.box("steel", Vector3(0.2, 0.16, rail_len), t * x(Vector3(lx, 0.28, 0)), 0.02)
		# bogie sill with wheels
		b.box("paint:accent", Vector3(1.0, 0.9, 7.0), t * x(Vector3(lx, 1.0, 0)), 0.08)
		for wz: float in [-2.6, -1.4, 1.4, 2.6]:
			b.add("dark_steel", KitMesh.bevel_cylinder(0.42, 0.5, 0.05, 14), t * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(lx - 0.25, 0.5, wz)))
		for dz: float in [-3.0, 3.0]:
			b.rod("paint:accent", t * Vector3(lx, 1.4, dz), t * Vector3(lx, h, dz * 0.25), 0.42 * sc, 10)
		b.box("paint:accent", Vector3(0.5, 0.5, 4.2), t * x(Vector3(lx, h * 0.45, 0)), 0.06)
		b.box("hazard", Vector3(1.04, 0.5, 0.6), t * x(Vector3(lx, 1.0, 3.3)), 0.03)
		b.box("hazard", Vector3(1.04, 0.5, 0.6), t * x(Vector3(lx, 1.0, -3.3)), 0.03)
	for gz: float in [-0.9, 0.9]:
		b.box("paint:accent", Vector3(span + 5.0, 1.5, 0.7), t * x(Vector3(0, h + 0.75, gz)), 0.08)
		b.box("steel", Vector3(span + 4.6, 0.14, 0.18), t * x(Vector3(0, h + 1.57, gz)), 0.02)
		KitProps.railing(b, t, Vector3(-span * 0.5 - 2.3, h + 1.5, gz * 1.35), Vector3(span * 0.5 + 2.3, h + 1.5, gz * 1.35), 0.8, "paint:rail", st)
	b.box("hazard", Vector3(0.4, 1.5, 2.5), t * x(Vector3(span * 0.5 + 2.5, h + 0.75, 0)), 0.04)
	b.box("hazard", Vector3(0.4, 1.5, 2.5), t * x(Vector3(-span * 0.5 - 2.5, h + 0.75, 0)), 0.04)
	var tx: float = -span * 0.1
	b.box("paint:main", Vector3(3.0, 1.5, 2.6), t * x(Vector3(tx, h + 2.4, 0)), 0.1)
	b.add("paint:accent", KitMesh.bevel_cylinder(0.75, 2.8, 0.05, 16), t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(tx, h + 3.4, -1.4)))
	for dx: float in [-0.5, 0.5]:
		b.rod("rubber", t * Vector3(tx + dx, h - 0.1, 0), t * Vector3(tx + dx * 0.7, hook_y + 0.9, 0), 0.05 * sc, 5)
	b.box("hazard", Vector3(1.6, 0.9, 0.8), t * x(Vector3(tx, hook_y + 0.45, 0)), 0.06)
	# The coil on the hook: carried when the crane works, dropped under it when ruined.
	var cr: float = 1.7
	var broken: bool = st == "broken"
	var ct: Transform3D = t * (x(Vector3(tx + 0.6, 0.0, 1.2), Vector3(0, 24, 0)) if broken else x(Vector3(tx, hook_y - cr * 2.0 - 0.75, 0)))
	coil(b, ct, cr, 2.3, "rusty" if broken else "steel")
	if not broken:
		for sx2: float in [-1.0, 1.0]:
			b.box("hazard", Vector3(0.24, cr + 1.1, 0.5), t * x(Vector3(tx + sx2 * 1.4, hook_y - cr * 0.5 - 0.4, 0)), 0.03)
			b.box("hazard", Vector3(0.7, 0.24, 0.5), t * x(Vector3(tx + sx2 * 1.15, hook_y - cr - 0.75, 0)), 0.03)
		b.box("hazard", Vector3(3.1, 0.3, 0.6), t * x(Vector3(tx, hook_y - 0.1, 0)), 0.03)
	var cab: Transform3D = t * x(Vector3(-span * 0.5 + 2.2, h - 1.4, 1.6))
	b.box("paint:main", Vector3(2.6, 2.2, 2.0), cab, 0.08)
	b.box("glass", Vector3(2.3, 1.1, 0.06), cab * x(Vector3(0, 0.25, 1.02)), 0.01)
	b.box("glass", Vector3(0.06, 1.1, 1.7), cab * x(Vector3(-1.32, 0.25, 0)), 0.01)
	if st == "restored":
		for gz2: float in [-1.0, 1.0]:
			b.add("trim:warm", KitMesh.bevel_box(Vector3(span + 4.6, 0.09, 0.09), 0.02), t * x(Vector3(0, h - 0.06, gz2 * 1.2)))
			AnvilKit.planting(b, Vector3(span * 0.8, 0.5, 0.45), t * x(Vector3(0, h + 1.5, gz2 * 1.55)))
	if not broken:
		b.lights.append({"pos": t * Vector3(tx, h - 1.0, 0), "color": KitMat.GLOW["warm"], "range": 18.0, "energy": 1.6})


static func _rolling_mill(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, v: Var) -> Array[Callable]:
	var r: float = AnvilSites.eff(stage, restoration)
	var pw: bool = stage >= 2
	var st: String = AnvilKit.kit_state(stage)
	var pal: Dictionary = _pal(AnvilKit.FOUNDRY, v)
	var steps: Array[Callable] = []
	steps.append(func() -> void:
		_ground(kit, root, stage, 111, Vector2(26, 22))
		_mark(root, Vector3(14.6, 0, 1.0), Vector3(28.0, 22.5, 2.0))
		floor_node(root, stage, 119, pal, "MillFloor", func(fb: KitMesh.Builder) -> void:
			fb.box("cinder", Vector3(19.0, 0.1, 40.0), x(Vector3(28.0, 0.0, 2.0)), 0.02)
			fb.box("cinder", Vector3(46.0, 0.1, 4.6), x(Vector3(-12.0, 0.0, -17.8)), 0.02)))
	# The mill shed along the north side: the yard's long saw-tooth silhouette.
	steps.append(func() -> void:
		var b := _b(stage, 112 + v.seed_v, pal)
		var length: float = 62.0 if v.alt != 1 else 54.0
		saw_shed(b, x(Vector3(-3, 0, -29), Vector3(0, 0, 0)), length, 17.0, 7.5, 10 if v.alt != 1 else 9, [-14.0, 12.0])
		# Roller table out of the east door to the coil yard.
		for k: int in 9:
			var rx: float = 12.0 + (k % 3 - 1) * 0.0
			var rz: float = -19.5 + k * 1.1
			b.add("steel" if not st == "broken" else "rusty", KitMesh.bevel_cylinder(0.22, 4.2, 0.03, 10), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(rx - 2.1, 0.95, rz)))
		b.box("dark_steel", Vector3(0.4, 0.8, 10.5), x(Vector3(12.0 - 2.3, 0.4, -15.0)), 0.04)
		b.box("dark_steel", Vector3(0.4, 0.8, 10.5), x(Vector3(12.0 + 2.3, 0.4, -15.0)), 0.04)
		# A short mill stack at the west end and a cooling bed hood.
		AnvilKit.stack(b, x(Vector3(-40, 0, -18)), 24.0, 1.8, 9 + v.alt)
		KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(-38.2, 7.0, -18), Vector3(-36.0, 7.0, -22.0), Vector3(-34.5, 7.0, -24.0)]), 0.55)
		node(b, root, "MillShed", pw))
	# The coil yard: rows of coils on cradles under a portal gantry crane.
	steps.append(func() -> void:
		var b := _b(stage, 113 + v.seed_v, pal)
		var rng := RandomNumberGenerator.new()
		rng.seed = 113 + v.seed_v
		var yard := Vector3(28, 0, 2)
		for row: int in 4:
			for k: int in 6:
				if rng.randf() < (0.3 if st == "broken" else 0.12) or (k in [2, 3] and row in [1, 2]):
					continue  # the crane's own coil hangs over the middle
				var p: Vector3 = yard + Vector3(-5.4 + row * 3.6, 0, -13.0 + k * 4.6)
				var key: String = "rusty" if st == "broken" and rng.randf() < 0.7 else "steel"
				coil(b, x(p, Vector3(0, rng.randf_range(-4, 4), 0)), rng.randf_range(0.85, 1.1), rng.randf_range(1.2, 1.6), key)
				if row % 2 == 1 and k % 2 == 0 and rng.randf() < 0.6:
					coil(b, x(p + Vector3(0, 1.5, 1.8)), 0.8, 1.2, key)
		if st == "broken":
			# Coils rolled loose across the yard.
			for k2: int in 4:
				var q := Vector3(rng.randf_range(14, 34), 0, rng.randf_range(10, 20))
				coil(b, x(q, Vector3(0, rng.randf_range(0, 180), 0)), 1.0, 1.4, "rusty")
		# [anvil-old] The Gantry Crane is the yard's landmark: half as big again, its hook over the coils.
		gantry(b, yard, 14.0, 12.0, 0.0, 25.0, 8.4, 1.5)
		_clutter_spots(b, [Vector3(-14, 0, 14), Vector3(-20, 0, -8), Vector3(8, 0, 20), Vector3(-6, 0, 22)], [Vector3(-13, 0, 9), Vector3(14, 0, -12)])
		if st == "restored":
			for k3: int in 3:
				_planter_line(b, x(Vector3(-18 + k3 * 7.0, 0, -17.0)), 3.2)
			_wall_garden(b, x(Vector3(-24, 0.6, -20.35)), 5.0, 4.5)
			_wall_garden(b, x(Vector3(2, 0.6, -20.35)), 5.0, 4.5)
		node(b, root, "CoilYard", pw))
	steps.append(func() -> void:
		AnvilKit.building(root, "module_medium", stage, 114, _pal(AnvilKit.HABITAT, v), Vector3(-30, 0, 8), 75.0, 1.1)
		AnvilKit.building(root, "tank_farm", stage, 115, pal, Vector3(-26, 0, 28), 160.0 + v.alt * 20.0, 1.0)
		if stage >= 3:
			AnvilKit.building(root, "dome", stage, 116, _pal(AnvilKit.HABITAT, v), Vector3(10, 0, 30), 200.0, 1.0)
		if stage >= 4:
			AnvilKit.building(root, "greenhouse", stage, 117, _pal(AnvilKit.HABITAT, v), Vector3(36, 0, 26), -60.0, 0.95)
		var hb := _b(stage, 118, AnvilKit.LEDGER)
		AnvilKit.hauler(hb, Transform3D(Basis(Vector3.UP, 0.4 + v.alt), Vector3(-12, 0, 32)))
		AnvilKit.node(hb, root, "Hauler", pw))
	steps.append_array(_dressing(kit, root, stage, r, 11))
	return steps


## Crates, barrels, debris and lamps (like AnvilSites._clutter).
static func _clutter_spots(b: KitMesh.Builder, spots: Array, lamps: Array) -> void:
	AnvilSites._clutter(b, spots, lamps)


# --- slag_quarry -------------------------------------------------------------------------------

const QUARRY_ARC_DEG := 232.0
const WINCH_AT := Vector3(-24.0, 0.0, -5.0)  # the winding tower's foot; the winch house stands south of it

## A horseshoe of terraced slag tips round c, open towards `open_dir` (radians, x = cos, z = sin):
## profile [[radius, height], ...] from the pit floor out; the ends taper to the ground.
static func terraces_mesh(profile: Array, arc: float, seed_v: int) -> ArrayMesh:
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	nz.frequency = 0.08
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var na: int = 84
	var np: int = profile.size()
	for j: int in na + 1:
		var u: float = float(j) / na
		var a: float = -arc * 0.5 + arc * u
		var taper: float = smoothstep(0.0, 0.16, u) * smoothstep(1.0, 0.84, u)
		for i: int in np:
			var pr: Array = profile[i]
			var rr: float = float(pr[0]) * (1.0 + nz.get_noise_1d(a * 30.0 + i * 7.0) * 0.04)
			var hh: float = float(pr[1]) * taper
			if i > 0 and i < np - 1:
				hh += nz.get_noise_2d(a * 40.0, float(i) * 13.0) * 0.35 * taper
			st.set_uv(Vector2(a * rr, hh))
			st.add_vertex(Vector3(sin(a) * rr, hh - 0.25, -cos(a) * rr))
	for j: int in na:
		for i: int in np - 1:
			var a0: int = j * np + i
			var b0: int = (j + 1) * np + i
			# Godot uses clockwise faces. The top must support a walker and cast shadows.
			for idx: int in [a0, a0 + 1, b0, a0 + 1, b0 + 1, b0]:
				st.add_index(idx)
	st.generate_normals()
	return st.commit()


## Follow the same vertices and diagonals as the quarry wall. Sink the rim
## into the rock so the spill never hangs over a lower bench like a shelf.
static func slag_spill(terraces: Mesh, rows: int) -> ArrayMesh:
	# SurfaceTool reorders vertices when rebuilding normals. Read the first
	# corner of each quad in the original triangle order.
	var points := terraces.get_faces()
	var sectors := points.size() / (6 * (rows - 1))
	var mid := roundi(sectors * (0.5 + 58.0 / QUARRY_ARC_DEG))
	# At its rim the spill leans as the rock round it does, or it shows as a patch with straight edges.
	var rock: Array = terraces.surface_get_arrays(0)
	var rock_n: Dictionary = {}
	for k: int in rock[Mesh.ARRAY_VERTEX].size():
		rock_n[Vector3i((rock[Mesh.ARRAY_VERTEX][k] * 100.0).round())] = rock[Mesh.ARRAY_NORMAL][k]
	var at := PackedVector3Array()
	var lean := PackedVector3Array()
	var own := PackedFloat32Array()
	var idx := PackedInt32Array()
	# First eight radii span the pit floor through the lip of the top bench.
	for j in range(-5, 6):
		for i in 8:
			var p := points[((mid + j) * (rows - 1) + i) * 6]
			lean.append(rock_n.get(Vector3i((p * 100.0).round()), Vector3.ZERO))
			var drift := 0.65 * sin(i * 1.4)
			var width := lerpf(4.8, 2.4, i / 7.0)
			var bulge := 1.0 - smoothstep(0.2, width, absf(j - drift))
			var edge := i == 0 or i == 7 or absi(j) == 5
			p.y += -0.14 if edge else -0.12 + bulge * (0.58 + 0.16 * sin(3.7 * j + i))
			at.append(p)
			own.append(0.0 if edge else smoothstep(0.15, 0.8, bulge))
	for j in 10:
		for i in 7:
			var a := j * 8 + i
			idx.append_array([a, a + 1, a + 8, a + 1, a + 9, a + 8])
	var normals := PackedVector3Array()
	normals.resize(at.size())
	for k: int in range(0, idx.size(), 3):
		var n: Vector3 = (at[idx[k + 2]] - at[idx[k]]).cross(at[idx[k + 1]] - at[idx[k]])
		for c: int in 3:
			normals[idx[k + c]] += n
	for k: int in at.size():
		normals[k] = lean[k].lerp(normals[k].normalized(), maxf(own[k], 0.01)).normalized()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = at
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


## A ladle (slag pot) car: a short bogie frame with the pot in its trunnion cradle.
static func pot_car(b: KitMesh.Builder, t: Transform3D, tilt: float) -> void:
	b.box("dark_steel", Vector3(4.4, 0.5, 2.2), t * x(Vector3(0, 0.9, 0)), 0.06)
	for wx: float in [-1.5, 1.5]:
		for sz: float in [-1.0, 1.0]:
			b.add("dark_steel", KitMesh.bevel_cylinder(0.42, 0.22, 0.04, 12), t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(wx, 0.45, sz * 0.95)))
	for sz2: float in [-1.0, 1.0]:
		b.box("paint:accent", Vector3(0.5, 2.4, 0.3), t * x(Vector3(0, 2.2, sz2 * 1.2)), 0.04)
	AnvilKit.pot(b, t * Transform3D(Basis(Vector3.FORWARD, tilt) * Basis.from_scale(Vector3.ONE * 0.48), Vector3(0, 1.25 + absf(sin(tilt)) * 0.9, 0)))


## A brick winch house with its big drum and rope out through the front.
static func winch_house(b: KitMesh.Builder, t: Transform3D) -> void:
	brick_block(b, t, Vector3(11.0, 7.0, 8.0), {"roof": "gable", "roof_key": "roofing", "rise": 3.2, "door": -3.6, "win_n": 3, "win_rows": [3.6], "win": Vector2(1.3, 2.4), "roof_hole": true})
	# The gable toward the yard: a tall loading door under a hoist beam, a round window over it.
	var gt: Transform3D = t * x(Vector3(-5.5, 0, 0), Vector3(0, -90, 0))
	b.box("paint:accent" if b.state != "broken" else "rusty", Vector3(3.0, 4.0, 0.16), gt * x(Vector3(0, 2.5, 0.06)), 0.03)
	b.box("dark_steel", Vector3(3.5, 0.3, 0.3), gt * x(Vector3(0, 4.65, 0.1)), 0.03)
	b.box("dark_steel", Vector3(0.3, 0.35, 2.4), gt * x(Vector3(0, 6.1, 1.1)), 0.03)
	var rw: Transform3D = gt * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 7.9, -0.02))
	b.add("concrete", KitMesh.bevel_cylinder(1.15, 0.14, 0.03, 20), rw)
	b.add("trim:warm" if b.state != "broken" else "dark_steel", KitMesh.bevel_cylinder(0.85, 0.2, 0.02, 20), rw)
	if b.state == "restored":
		for sx0: float in [-1.0, 1.0]:
			_wall_garden(b, gt * x(Vector3(sx0 * 2.9, 0.5, 0.02)), 1.7, 4.6)
	var drum: Transform3D = t * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(1.4, 2.5, 6.4))
	b.add("dark_steel", KitMesh.bevel_cylinder(1.7, 3.6, 0.1, 22), drum * x(Vector3(0, -1.8, 0)))
	for e: float in [-2.0, 1.7]:
		b.add("paint:accent", KitMesh.bevel_cylinder(2.2, 0.3, 0.05, 24), drum * x(Vector3(0, e, 0)))
	for sx: float in [-1.0, 1.0]:
		b.box("dark_steel", Vector3(0.6, 2.8, 1.2), t * x(Vector3(1.4 + sx * 2.5, 1.4, 6.4)), 0.05)
	b.box("concrete", Vector3(6.6, 0.4, 4.4), t * x(Vector3(1.4, 0.2, 6.2)), 0.05)


## [anvil-old] A spoked sheave wheel, its axle along local x, centred on t.
static func sheave(b: KitMesh.Builder, t: Transform3D, r: float, key: String) -> void:
	var wt: Transform3D = t * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO)
	b.add(key, ring(r - 0.34, r, -0.24, 0.24, 36), wt)
	b.add("dark_steel", KitMesh.bevel_cylinder(0.5, 1.5, 0.05, 12), wt * x(Vector3(0, -0.75, 0)))
	for k: int in 8:
		var a: float = TAU * k / 8.0
		b.rod(key, t * Vector3(0, cos(a) * 0.4, sin(a) * 0.4), t * Vector3(0, cos(a) * (r - 0.2), sin(a) * (r - 0.2)), 0.11, 6)


## [anvil-old] The winding tower over the winch house: four raked lattice legs, a deck, two spoked
## sheaves on it under a little roof, two back stays to the winch side (+z). Ruined: one wheel has
## come off and leans against the foot, the roof is gone.
static func headframe(b: KitMesh.Builder, c: Vector3, h: float) -> void:
	var st: String = b.state
	var broken: bool = st == "broken"
	var w0: float = 3.3
	var w1: float = 1.9
	var at := func(sx: float, sz: float, y: float) -> Vector3:
		var w: float = lerpf(w0, w1, y / h)
		return c + Vector3(sx * w, y, sz * w)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.rod("paint:accent", at.call(sx, sz, 0.5), at.call(sx, sz, h), 0.3, 8)
			b.box("concrete", Vector3(1.6, 1.0, 1.6), x(at.call(sx, sz, 0.0) + Vector3(0, 0.5, 0)), 0.1)
	var tiers: int = 5
	for k: int in tiers:
		var y0: float = 1.0 + (h - 1.0) * k / tiers
		var y1: float = 1.0 + (h - 1.0) * (k + 1) / tiers
		for q: Array in [[-1.0, -1.0, 1.0, -1.0], [1.0, -1.0, 1.0, 1.0], [1.0, 1.0, -1.0, 1.0], [-1.0, 1.0, -1.0, -1.0]]:
			b.rod("paint:accent", at.call(q[0], q[1], y1), at.call(q[2], q[3], y1), 0.15, 6)
			if k > 0:  # the bottom bay is open: walk through under the tower
				b.rod("dark_steel", at.call(q[0], q[1], y0), at.call(q[2], q[3], y1), 0.09, 5)
				b.rod("dark_steel", at.call(q[2], q[3], y0), at.call(q[0], q[1], y1), 0.09, 5)
	b.box("dark_steel", Vector3(6.4, 0.25, 6.4), x(c + Vector3(0, h, 0)), 0.04)
	for f: int in 4:
		var bs := Transform3D(Basis(Vector3.UP, f * PI * 0.5), c + Vector3(0, h + 0.12, 0))
		KitProps.railing(b, bs, Vector3(-3.1, 0, 3.1), Vector3(3.1, 0, 3.1), 1.0, "paint:rail", st)
	var wr: float = 3.4
	var wy: float = h + wr + 0.4
	for sx2: float in [-1.0, 1.0]:
		if broken and sx2 > 0.0:
			sheave(b, Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 0.35), c + Vector3(5.6, wr - 0.2, 1.0)), wr, "rusty")
		else:
			sheave(b, x(c + Vector3(sx2 * 1.1, wy, 0)), wr, "paint:accent")
		for dz: float in [-1.6, 1.6]:
			b.rod("dark_steel", c + Vector3(sx2 * 2.0, h, dz), c + Vector3(sx2 * 2.0, wy, 0), 0.16, 6)
		b.rod("paint:accent", c + Vector3(sx2 * 1.9, h - 0.4, 1.9), c + Vector3(sx2 * 4.4, 0.4, 10.0), 0.26, 8)
		b.box("concrete", Vector3(1.6, 0.8, 1.6), x(c + Vector3(sx2 * 4.4, 0.4, 10.0)), 0.1)
	if not broken:
		b.add("roofing", prism(PackedVector2Array([Vector2(-4.4, 0), Vector2(4.4, 0), Vector2(0, 1.7)]), 5.6), x(c + Vector3(0, wy + wr + 0.5, 0), Vector3(0, 90, 0)))
		for sx3: float in [-2.4, 2.4]:
			for sz3: float in [-3.0, 3.0]:
				b.rod("paint:accent", c + Vector3(sx3, h, sz3), c + Vector3(sx3, wy + wr + 0.5, sz3), 0.13, 6)
		b.lights.append({"pos": c + Vector3(0, h - 1.5, 0), "color": KitMat.GLOW["warm"], "range": 16.0, "energy": 1.8})
	if st == "restored":
		for f2: int in 4:
			b.add("trim:warm", KitMesh.bevel_box(Vector3(6.2, 0.1, 0.1), 0.02), Transform3D(Basis(Vector3.UP, f2 * PI * 0.5), c + Vector3(0, h - 0.2, 0)) * x(Vector3(0, 0, 3.22)))
		for sx4: float in [-1.0, 1.0]:
			AnvilKit.planting(b, Vector3(0.7, h * 0.4, 0.7), x(c + Vector3(sx4 * 2.9, h * 0.24, 2.9)))


static func _slag_quarry(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, v: Var) -> Array[Callable]:
	var r: float = AnvilSites.eff(stage, restoration)
	var pw: bool = stage >= 2
	var st: String = AnvilKit.kit_state(stage)
	var pal: Dictionary = _pal(AnvilKit.FOUNDRY, v)
	var heat: float = 1.0 - 0.95 * smoothstep(0.1, 0.8, r)
	var c := Vector3(0, 0, -22)
	var top_h: float = 8.5 if v.alt != 3 else 10.5
	var prof: Array = [[9.0, 0.0], [10.5, 0.6], [11.6, top_h * 0.33], [15.2, top_h * 0.36], [16.4, top_h * 0.66], [19.8, top_h * 0.7], [21.2, top_h], [25.5, top_h * 1.02], [29.0, top_h * 0.55], [33.0, 0.4], [34.5, 0.0]]
	var steps: Array[Callable] = []
	root.set_meta("no_trash", {"at": c, "arc": deg_to_rad(QUARRY_ARC_DEG), "from": 10.0, "to": 33.5, "pool_at": c + Vector3(0, 0, -1.0), "pool": Vector2(9.0, 7.2)})
	steps.append(func() -> void:
		_ground(kit, root, stage, 222, Vector2(24, 20), Vector3(0, 0, 2))
		_mark(root, WINCH_AT + Vector3(7.0, 0, 6.5), WINCH_AT + Vector3(0, 27.0, 0))
		floor_node(root, stage, 229, pal, "WinchFloor", func(fb: KitMesh.Builder) -> void:
			fb.box("cinder", Vector3(15.0, 0.1, 24.0), x(Vector3(-24.0, 0.0, 1.0)), 0.02)))
	# The terraced tips.
	steps.append(func() -> void:
		var mi := MeshInstance3D.new()
		mi.name = "Terraces"
		mi.mesh = terraces_mesh(prof, deg_to_rad(QUARRY_ARC_DEG), 220 + v.seed_v)
		var m: ShaderMaterial = kit._terrain_material(0.75)
		m.set_shader_parameter("strata", 1.0)
		m.set_shader_parameter("ember", 0.55 * heat)
		m.set_shader_parameter("restore", r * 0.85)
		mi.material_override = m
		mi.position = c
		mi.set_meta("arc", deg_to_rad(QUARRY_ARC_DEG))
		mi.set_meta("benches", [[13.4, top_h * 0.345], [18.1, top_h * 0.68], [23.2, top_h * 1.01]])
		mi.add_to_group("anvil_terraces")  # goats live up on it (fauna/planets/anvil_life.gd)
		root.add_child(mi)
		# The pit floor: a slag pool (molten when ruined, a cooled crust then a pond's dark glass).
		var pool := MeshInstance3D.new()
		pool.name = "SlagPool"
		pool.mesh = AnvilSites.lava_pool_mesh(7.0, 5.2, 221)
		pool.position = c + Vector3(0, 0.08, -1.0)
		pool.material_override = AnvilSites.lava_material(heat)
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool.set_meta("round", true)
		pool.add_to_group("anvil_hot")  # animals keep off it
		AnvilSites.lava_bank(kit, pool, 7.0, 5.2, 221)
		root.add_child(pool))
	# The tipping rail: a trestle from the east up onto the top terrace, pot cars at its end, one
	# tipped, its slag tongue frozen down the terrace faces.
	steps.append(func() -> void:
		var b := _b(stage, 223 + v.seed_v, pal)
		var a_end: float = deg_to_rad(62.0)
		var top: Vector3 = c + Vector3(sin(a_end) * 23.0, top_h, -cos(a_end) * 23.0)
		var foot := Vector3(44, 0, 6)
		var d: Vector3 = Vector3(top.x - foot.x, 0, top.z - foot.z)
		var n: int = 7
		for k: int in n + 1:
			var tt: float = float(k) / n
			var p: Vector3 = foot.lerp(Vector3(top.x, 0, top.z), tt)
			var hh: float = top_h * tt
			if hh > 0.6:
				var side: Vector3 = Vector3(-d.z, 0, d.x).normalized()
				for sx: float in [-1.0, 1.0]:
					b.rod("dark_steel" if st != "broken" else "rusty", p + side * sx * 2.2, p + side * sx * 1.0 + Vector3(0, hh, 0), 0.2, 6)
				b.rod("paint:main", p + side * -1.6 + Vector3(0, hh * 0.5, 0), p + side * 1.6 + Vector3(0, hh * 0.5, 0), 0.09, 5)
				b.box("concrete", Vector3(5.4, 0.4, 0.9), Transform3D(Basis(Vector3.UP, atan2(d.x, d.z) + PI * 0.5), p + Vector3(0, 0.2, 0)), 0.05)
		# deck and rails
		var deck_a: Vector3 = foot + Vector3(0, 0.3, 0)
		var deck_b: Vector3 = top + Vector3(0, 0.3, 0) + (Vector3(top.x, 0, top.z) - foot).normalized() * 3.0
		var dd: Vector3 = deck_b - deck_a
		var basis := Basis.looking_at(dd.normalized(), Vector3.UP)
		b.box("dark_steel", Vector3(2.6, 0.35, dd.length()), Transform3D(basis, (deck_a + deck_b) * 0.5), 0.04)
		var side2: Vector3 = basis.x
		for sx2: float in [-0.65, 0.65]:
			b.rod("steel", deck_a + side2 * sx2 + Vector3(0, 0.25, 0), deck_b + side2 * sx2 + Vector3(0, 0.25, 0), 0.07, 5)
		var fw: Vector3 = (Vector3(top.x, 0, top.z) - foot).normalized()
		var yaw: float = atan2(fw.x, fw.z) + PI * 0.5
		pot_car(b, Transform3D(Basis(Vector3.UP, yaw), top + fw * 1.6 + Vector3(0, 0.45, 0)), 1.9 if st == "broken" else 0.6)
		pot_car(b, Transform3D(Basis(Vector3.UP, yaw), top - fw * 3.5 + Vector3(0, 0.1, 0) - Vector3(0, top_h * 3.5 / 23.0, 0)), 0.0)
		# Dumped pots on the pit floor and the yard: tipped over, half sunk.
		var rng := RandomNumberGenerator.new()
		rng.seed = 224 + v.seed_v
		for k2: int in 4:
			var a2: float = rng.randf_range(-1.6, 1.6)
			var rr: float = rng.randf_range(4.0, 8.0) if k2 < 2 else rng.randf_range(17.0, 26.0)
			var pp: Vector3 = c + Vector3(sin(a2) * rr, 0, -cos(a2) * rr) if k2 < 2 else [Vector3(-38, 0, 12), Vector3(-17, 0, 25)][k2 - 2]
			var tilt: float = rng.randf_range(1.2, 1.7)
			AnvilKit.pot(b, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, tilt) * Basis.from_scale(Vector3.ONE * 0.55), pp + Vector3(0, 1.7, 0)))
		# [anvil-old] The winch house, its winding tower and the incline up the west terraces with a skip.
		var wh: Vector3 = WINCH_AT + Vector3(0, 0, 14.0)
		winch_house(b, x(wh, Vector3(0, 180, 0)))
		headframe(b, WINCH_AT, 18.0)
		var a3: float = deg_to_rad(-70.0)
		var inc_top: Vector3 = c + Vector3(sin(a3) * 23.5, top_h + 0.2, -cos(a3) * 23.5)
		var inc_foot: Vector3 = c + Vector3(sin(a3) * 9.5, 0.2, -cos(a3) * 9.5)
		var side3: Vector3 = Vector3(inc_top.z - inc_foot.z, 0, -(inc_top.x - inc_foot.x)).normalized()
		for sx3: float in [-0.7, 0.7]:
			b.rod("steel", inc_foot + side3 * sx3 + Vector3(0, 0.3, 0), inc_top + side3 * sx3 + Vector3(0, 0.3, 0), 0.08, 5)
		var skip_at: Vector3 = inc_foot.lerp(inc_top, 0.35 if st != "broken" else 0.05)
		b.box("paint:accent" if st != "broken" else "rusty", Vector3(1.8, 1.3, 2.4), Transform3D(Basis.looking_at((inc_top - inc_foot).normalized(), Vector3.UP), skip_at + Vector3(0, 1.0, 0)), 0.08)
		# The ropes: from the drum up over the sheaves, down to the top of the incline.
		for rk: int in 2:
			var rx: float = WINCH_AT.x - 1.1 + rk * 2.2
			if st == "broken" and rk == 1:
				continue  # that wheel has come down
			b.rod("rubber", Vector3(rx, 3.6, wh.z - 6.4), Vector3(rx, 22.6, WINCH_AT.z + 3.2), 0.07, 5)
			b.rod("rubber", Vector3(rx, 24.6, WINCH_AT.z - 1.6), inc_top + Vector3(0, 0.8, 0), 0.07, 5)
		if st == "restored":
			for k4: int in 6:
				var a4: float = deg_to_rad(-80.0 + k4 * 30.0)
				var rr4: float = 13.4
				KitProps.planter(b, Transform3D(Basis(Vector3.UP, -a4), c + Vector3(sin(a4) * rr4, top_h * 0.36 - 0.25, -cos(a4) * rr4)), 3.0, "restored")
		_clutter_spots(b, [Vector3(18, 0, 14), Vector3(-16, 0, 16), Vector3(24, 0, 22), Vector3(-6, 0, 24)], [Vector3(12, 0, 10), Vector3(-12, 0, 10)])
		node(b, root, "Quarry", pw))
	# The frozen slag tongue down the terrace from the tipped pot; slag heaps at the foot.
	steps.append(func() -> void:
		var sb := Batch.new()
		var wall := root.get_node("Terraces") as MeshInstance3D
		sb.add(slag_spill(wall.mesh, prof.size()), wall.transform, kit.slag_mat)
		for k2: int in 4:  # a fifth lay against the foot of the wall and stood out from it, black and shiny
			var a2: float = deg_to_rad(110.0 + k2 * 34.0)
			sb.add(AnvilProps.slag_mesh(240 + k2), Transform3D(Basis(Vector3.UP, a2) * Basis.from_scale(Vector3(4.5, 2.2 + (k2 % 3), 3.5)), Vector3(cos(a2) * 34.0, -0.2, sin(a2) * 30.0 + 6.0)), kit.slag_mat if k2 % 2 == 0 else kit.mat("ridge"))
		sb.flush(root))
	steps.append(func() -> void:
		AnvilKit.building(root, "machine_housing", stage, 225, pal, Vector3(30, 0, 22), -130.0, 1.15)
		AnvilKit.building(root, "module_small", stage, 226, _pal(AnvilKit.HABITAT, v), Vector3(-30, 0, 20), 60.0 + v.alt * 15.0, 1.1)
		if stage >= 3:
			AnvilKit.building(root, "dome", stage, 227, _pal(AnvilKit.HABITAT, v), Vector3(8, 0, 32), 160.0, 1.0)
		if stage >= 4:
			AnvilSites.turbine(root, stage, c + Vector3(-sin(0.5) * 23.0, top_h - 0.3, -cos(0.5) * 23.0), 1.5, 5))
	steps.append_array(_dressing(kit, root, stage, r, 22))
	return steps


# --- rail_depot --------------------------------------------------------------------------------

## A hopper ore wagon along local x: sloped-sided body with ribs, chassis, two bogies, couplers,
## an ore heap when loaded. Derailed (tilted) when `off`.
static func wagon(b: KitMesh.Builder, t: Transform3D, loaded: bool, off: bool, key: String) -> void:
	var tt: Transform3D = t * (x(Vector3(0, 0.15, 0.4), Vector3(0, 0, 0)) * Transform3D(Basis(Vector3.RIGHT, 0.22), Vector3.ZERO) if off else Transform3D.IDENTITY)
	var body := PackedVector2Array([Vector2(-1.1, 0.0), Vector2(1.1, 0.0), Vector2(1.55, 2.0), Vector2(-1.55, 2.0)])
	b.add(key, prism(body, 7.6), tt * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 1.3, 0)))
	b.box("dark_steel", Vector3(8.6, 0.45, 2.0), tt * x(Vector3(0, 1.05, 0)), 0.05)
	for k: int in 5:
		for sz: float in [-1.0, 1.0]:
			b.box("dark_steel", Vector3(0.18, 2.0, 0.14), tt * Transform3D(Basis(Vector3.RIGHT, -0.22 * sz), Vector3(-3.0 + k * 1.5, 2.3, sz * 1.36)), 0.02)
	for bx: float in [-2.9, 2.9]:
		b.box("dark_steel", Vector3(2.2, 0.5, 1.7), tt * x(Vector3(bx, 0.65, 0)), 0.05)
		for wx: float in [-0.7, 0.7]:
			for sz2: float in [-0.72, 0.72]:
				b.add("dark_steel", KitMesh.bevel_cylinder(0.42, 0.14, 0.03, 12), tt * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(bx + wx, 0.45, sz2)))
	for ex: float in [-1.0, 1.0]:
		b.box("hazard", Vector3(0.3, 0.35, 1.6), tt * x(Vector3(ex * 4.35, 1.05, 0)), 0.03)
	# Guard rails along both sides, out as far as the body leans: without them Lumi walked in under it,
	# where no camera can see him. Thin square pipes: boxes with rounded edges cost a third of a wagon.
	for sz3: float in [-1.0, 1.0]:
		var out: float = 1.89 if off and sz3 > 0.0 else 1.54  # any further and the walk beside it is too narrow for him
		var raised: bool = off and sz3 < 0.0  # a derailed one's other side: he would pass below them
		var pipe := func(from: Vector3, to: Vector3) -> void:
			b.rod("dark_steel", tt * from, tt * to, 0.059, 4)
		for y: float in ([-0.2, 0.3, 0.8] if raised else [0.45, 0.85]):
			pipe.call(Vector3(-4.65, y, sz3 * out), Vector3(4.65, y, sz3 * out))  # past the ends: he slipped in between two wagons
		for k2: int in 4:
			var px: float = -3.6 + k2 * 2.4
			pipe.call(Vector3(px, -0.2 if raised else 0.4, sz3 * (out - 0.06)), Vector3(px, 0.9, sz3 * (out - 0.06)))
			pipe.call(Vector3(px, 0.9, sz3 * 0.95), Vector3(px, 0.9, sz3 * out))
	if loaded:
		b.add("rusty", KitMesh.pebble(3), tt * Transform3D(Basis.from_scale(Vector3(3.4, 0.8, 1.3)), Vector3(0, 3.0, 0)))


## A water tower: four raked legs with X braces, a banded tank with a conical cap, a ladder and
## a swinging spout arm.
static func water_tower(b: KitMesh.Builder, c: Vector3, h: float) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.rod("paint:main", c + Vector3(sx * 3.4, 0.4, sz * 3.4), c + Vector3(sx * 2.3, h, sz * 2.3), 0.28, 8)
			b.box("concrete", Vector3(1.4, 0.8, 1.4), x(c + Vector3(sx * 3.4, 0.4, sz * 3.4)), 0.1)
	for tier: int in 2:
		var y0: float = 1.0 + tier * h * 0.45
		var y1: float = y0 + h * 0.42
		var f0: float = lerpf(3.4, 2.3, y0 / h)
		var f1: float = lerpf(3.4, 2.3, y1 / h)
		for face: int in 4:
			var a: float = face * PI * 0.5
			var bs := Basis(Vector3.UP, a)
			b.rod("dark_steel", c + bs * Vector3(-f0, y0, f0), c + bs * Vector3(f1, y1, f1), 0.06, 5)
			b.rod("dark_steel", c + bs * Vector3(f0, y0, f0), c + bs * Vector3(-f1, y1, f1), 0.06, 5)
	var tank := PackedVector3Array([Vector3(0, -0.8, 0), Vector3(2.0, -0.6, 0), Vector3(3.7, 0.2, 1), Vector3(3.7, 5.2, 0), Vector3(3.95, 5.3, 1), Vector3(3.95, 5.5, 1), Vector3(0.4, 7.0, 0), Vector3(0, 7.05, 0)])
	b.add("paint:main", KitMesh.lathe(tank, 28), x(c + Vector3(0, h + 0.8, 0)))
	for k: int in 3:
		b.add("paint:accent", KitMesh.bevel_cylinder(3.76, 0.22, 0.03, 28), x(c + Vector3(0, h + 1.6 + k * 1.7, 0)))
	KitProps.ladder(b, x(c + Vector3(0, 0.3, 3.75)), h + 6.0)
	KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([c + Vector3(3.6, h + 2.0, 0), c + Vector3(6.0, h + 1.0, 0), c + Vector3(7.0, h - 1.5, 0)]), 0.3)
	KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([c + Vector3(0, h + 0.2, 0), c + Vector3(0, 1.0, 0), c + Vector3(0, 0.6, -2.5)]), 0.35)


## The sand tower: a tall corrugated shaft with a top hopper and a chute over the track.
static func sand_tower(b: KitMesh.Builder, t: Transform3D, h: float) -> void:
	b.box("concrete", Vector3(4.4, 0.6, 4.4), t * x(Vector3(0, 0.3, 0)), 0.06)
	b.box("roofing", Vector3(3.2, h, 3.2), t * x(Vector3(0, 0.6 + h * 0.5, 0)), 0.04)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box("dark_steel", Vector3(0.3, h, 0.3), t * x(Vector3(sx * 1.65, 0.6 + h * 0.5, sz * 1.65)), 0.03)
	var hop := PackedVector3Array([Vector3(0.6, 0, 0), Vector3(3.4, 2.4, 1), Vector3(3.4, 4.2, 1), Vector3(3.1, 4.4, 1), Vector3(0, 4.4, 0)])
	b.add("paint:accent", KitMesh.lathe(hop, 4), t * Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, h + 0.4, 0)))
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(2.4, 0, 1), Vector3(0.2, 1.4, 0)]), 4), t * Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, h + 4.8, 0)))
	KitProps.pipe_run(b, t, PackedVector3Array([Vector3(1.6, h - 1.0, 0), Vector3(4.0, h - 2.5, 0), Vector3(5.6, 5.0, 0)]), 0.25, "paint:pipe")
	KitProps.ladder(b, t * x(Vector3(0, 0.6, 1.7)), h)


## A signal gantry across the tracks: two lattice masts, a truss girder, signal heads.
static func signal_gantry(b: KitMesh.Builder, a: Vector3, c: Vector3, h: float, heads: Array) -> void:
	var d: Vector3 = c - a
	var side: Vector3 = Vector3(-d.z, 0, d.x).normalized() * 0.5
	for p: Vector3 in [a, c]:
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				b.rod("paint:main", p + Vector3(sx * 0.45, 0.3, sy * 0.45), p + Vector3(sx * 0.35, h, sy * 0.35), 0.08, 5)
		for k: int in 5:
			var y0: float = 0.6 + k * (h - 0.6) / 5.0
			b.rod("dark_steel", p + Vector3(-0.42, y0, 0.42), p + Vector3(0.42, y0 + (h - 0.6) / 5.0, 0.42), 0.04, 4)
			b.rod("dark_steel", p + Vector3(-0.42, y0, -0.42), p + Vector3(0.42, y0 + (h - 0.6) / 5.0, -0.42), 0.04, 4)
		b.box("concrete", Vector3(1.6, 0.5, 1.6), x(p + Vector3(0, 0.25, 0)), 0.06)
	for sy2: float in [0.0, 1.2]:
		for sx2: float in [-1.0, 1.0]:
			b.rod("paint:accent", a + side * sx2 + Vector3(0, h + sy2, 0), c + side * sx2 + Vector3(0, h + sy2, 0), 0.1, 6)
	var n: int = int(d.length() / 1.3)
	for k2: int in n:
		var p0: Vector3 = a.lerp(c, float(k2) / n)
		var p1: Vector3 = a.lerp(c, float(k2 + 1) / n)
		b.rod("dark_steel", p0 + Vector3(0, h, 0), p1 + Vector3(0, h + 1.2, 0), 0.04, 4)
	b.box("dark_steel", Vector3(0.8, 0.12, d.length()), Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), (a + c) * 0.5 + Vector3(0, h - 0.1, 0)), 0.02)
	var lit: bool = b.state != "broken"
	for f: float in heads:
		var p2: Vector3 = a.lerp(c, f) + Vector3(0, h - 0.3, 0)
		var ht := Transform3D(Basis.looking_at(Vector3(-d.z, 0, d.x).normalized(), Vector3.UP), p2)
		b.box("dark_steel", Vector3(0.7, 1.7, 0.5), ht * x(Vector3(0, -0.85, 0)), 0.06)
		b.box("dark_steel", Vector3(0.9, 0.1, 0.4), ht * x(Vector3(0, -0.4, 0.3)), 0.02)
		b.add("trim:red" if lit else "dark_steel", KitMesh.bevel_cylinder(0.17, 0.08, 0.02, 10), ht * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.55, 0.27)))
		b.add("trim:warm" if lit else "dark_steel", KitMesh.bevel_cylinder(0.17, 0.08, 0.02, 10), ht * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -1.15, 0.27)))


## [anvil-old] The junction's signal tower at the gantry's yard end: a lattice mast with three pairs
## of big enamelled arms facing the yard (+z), lamps at their pivots, a lookout deck at the top.
## Ruined: the arms droop and one is gone; mended: they stand level; restored: raised to clear.
static func signal_tower(b: KitMesh.Builder, c: Vector3, h: float) -> void:
	var st: String = b.state
	var broken: bool = st == "broken"
	var w0: float = 1.05
	var w1: float = 0.7
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.rod("paint:main", c + Vector3(sx * w0, 0.4, sz * w0), c + Vector3(sx * w1, h, sz * w1), 0.17, 6)
	b.box("concrete", Vector3(2.9, 0.7, 2.9), x(c + Vector3(0, 0.35, 0)), 0.08)
	var tiers: int = 9
	for k: int in tiers:
		var y0: float = 0.7 + k * (h - 0.7) / tiers
		var y1: float = 0.7 + (k + 1) * (h - 0.7) / tiers
		var f0: float = lerpf(w0, w1, y0 / h)
		var f1: float = lerpf(w0, w1, y1 / h)
		for f: int in 4:
			var bs := Basis(Vector3.UP, f * PI * 0.5)
			b.rod("dark_steel", c + bs * Vector3(-f0 if k % 2 else f0, y0, f0), c + bs * Vector3(f1 if k % 2 else -f1, y1, f1), 0.07, 5)
			b.rod("dark_steel", c + bs * Vector3(-f1, y1, f1), c + bs * Vector3(f1, y1, f1), 0.06, 5)
	b.box("dark_steel", Vector3(3.4, 0.2, 3.4), x(c + Vector3(0, h, 0)), 0.04)
	for f3: int in 4:
		KitProps.railing(b, Transform3D(Basis(Vector3.UP, f3 * PI * 0.5), c + Vector3(0, h + 0.1, 0)), Vector3(-1.6, 0, 1.6), Vector3(1.6, 0, 1.6), 1.0, "paint:rail", st)
	b.add("paint:accent", KitMesh.lathe(PackedVector3Array([Vector3(1.5, 0, 1), Vector3(1.5, 0.15, 1), Vector3(0.15, 1.5, 0), Vector3(0.1, 2.6, 0), Vector3(0, 2.6, 0)]), 4), x(c + Vector3(0, h + 2.4, 0), Vector3(0, 45, 0)))
	for cx: float in [-0.95, 0.95]:
		for cz: float in [-0.95, 0.95]:
			b.rod("paint:main", c + Vector3(cx, h, cz), c + Vector3(cx, h + 2.5, cz), 0.09, 5)
	b.box("trim:warm" if not broken else "dark_steel", Vector3(0.9, 1.3, 0.9), x(c + Vector3(0, h + 1.1, 0)), 0.06)
	KitProps.ladder(b, x(c + Vector3(0, 0.7, -w0 - 0.1), Vector3(0, 180, 0)), h - 0.8)
	# The arms: enamelled boards with a pale stripe, on brackets clear of the lattice.
	for tier: int in 3:
		var ay: float = h - 2.6 - tier * 4.2
		for sx2: float in [-1.0, 1.0]:
			if broken and tier == 1 and sx2 > 0.0:
				continue
			var ang: float = (-58.0 + tier * 14.0) if broken else (28.0 if st == "restored" else 0.0)
			var piv := Vector3(sx2 * 1.25, ay, 1.35)
			b.rod("dark_steel", c + Vector3(sx2 * 0.7, ay, 0.7), c + piv, 0.12, 6)
			var arm: Transform3D = Transform3D(Basis(Vector3.BACK, deg_to_rad(ang) * sx2), c + piv)
			b.box("paint:accent", Vector3(6.6, 1.5, 0.14), arm * x(Vector3(sx2 * 3.4, 0, 0)), 0.03)
			b.box("paint:#efe6d2", Vector3(1.0, 1.52, 0.16), arm * x(Vector3(sx2 * 5.2, 0, 0)), 0.02)
			b.add("dark_steel", KitMesh.bevel_cylinder(0.78, 0.3, 0.04, 14), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + piv + Vector3(0, 0, -0.1)))
			b.add("dark_steel" if broken else ("trim:green" if st == "restored" else "trim:red"), KitMesh.bevel_cylinder(0.55, 0.12, 0.03, 14), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), c + piv + Vector3(0, 0, 0.22)))
	if not broken:
		b.lights.append({"pos": c + Vector3(0, h + 1.2, 0), "color": KitMat.GLOW["warm"], "range": 16.0, "energy": 1.8})
	if st == "restored":
		AnvilKit.planting(b, Vector3(1.9, h * 0.3, 1.9), x(c + Vector3(0, h * 0.17 + 0.7, 0)))


## The turntable pit with its girder bridge, and a brick roundhouse of `stalls` bays on its far
## side (an arc building: back wall, lean roof, piers and arched heads, doors).
static func turntable_roundhouse(b: KitMesh.Builder, c: Vector3, face: float, stalls: int, r_in: float = 12.0, r_out: float = 27.0, grand: bool = false, wall_h: float = 6.0) -> void:
	var st: String = b.state
	var broken: bool = st == "broken"
	b.add("concrete", ring(8.2, 8.9, -0.05, 0.25, 40), x(c))
	b.add("dark_steel", ring(7.4, 7.7, 0.0, 0.18, 40), x(c))
	b.add("dirt", KitMesh.bevel_cylinder(8.2, 0.05, 0.01, 40), x(c + Vector3(0, -0.02, 0)))
	var bt := Transform3D(Basis(Vector3.UP, face + 0.5), c)
	b.box("paint:accent", Vector3(16.6, 0.9, 2.6), bt * x(Vector3(0, 0.55, 0)), 0.08)
	for sz: float in [-0.65, 0.65]:
		b.box("steel", Vector3(16.6, 0.14, 0.14), bt * x(Vector3(0, 1.08, sz)), 0.02)
	b.cyl("dark_steel", 1.0, 0.9, x(c + Vector3(0, 0.1, 0)), 0.08, 16)
	for ex: float in [-1.0, 1.0]:
		b.box("hazard", Vector3(0.4, 1.1, 2.8), bt * x(Vector3(ex * 8.4, 0.55, 0)), 0.03)
	# Roundhouse behind: stalls round `face` + PI (the side away from the yard).
	var step: float = deg_to_rad(17.0)
	var a0: float = face + PI - step * stalls * 0.5
	var arc_deg: float = rad_to_deg(step * stalls)
	var xf: Transform3D = arc_xf(c, a0)
	b.add("brick", ring(r_out, r_out + 0.6, 0.0, wall_h, 24, arc_deg), xf)
	b.add("concrete", ring(r_out - 0.1, r_out + 0.75, wall_h, wall_h + 0.25, 24, arc_deg), xf)
	b.add("brick", ring(r_in - 0.3, r_in + 0.4, 4.7 if grand else wall_h - 1.2, wall_h + 0.9, 24, arc_deg), xf)
	var roof_prof := PackedVector3Array([Vector3(r_in - 0.6, wall_h + 0.9, 1), Vector3(r_in - 0.6, wall_h + 1.15, 1), Vector3(r_out + 1.0, wall_h + 0.2, 1), Vector3(r_out + 1.0, wall_h - 0.05, 1), Vector3(r_in - 0.6, wall_h + 0.9, 1)])
	var roof_key: String = "roofing"
	if broken:
		# Half the roof is gone: only the first stalls keep theirs.
		b.add(roof_key, KitMesh.lathe(roof_prof, 12, arc_deg * 0.45), xf)
		for k: int in 6:
			var ak: float = a0 + step * stalls * (0.5 + k * 0.08)
			b.rod("rusty", c + Vector3(cos(ak) * r_in, wall_h + 0.95, sin(ak) * r_in), c + Vector3(cos(ak) * r_out, wall_h + 0.1, sin(ak) * r_out), 0.1, 5)
	else:
		b.add(roof_key, KitMesh.lathe(roof_prof, 24, arc_deg), xf)
	for k2: int in stalls + 1:
		var ak2: float = a0 + step * k2
		var dir := Vector3(cos(ak2), 0, sin(ak2))
		b.box("brick", Vector3(1.2, wall_h + 0.9, 1.2), Transform3D(Basis(Vector3.UP, -ak2), c + dir * r_in + Vector3(0, (wall_h + 0.9) * 0.5, 0)), 0.04)
		if k2 == 0 or k2 == stalls:
			b.box("brick", Vector3(r_out - r_in, wall_h, 0.6), Transform3D(Basis(Vector3.UP, -ak2), c + dir * (r_in + r_out) * 0.5 + Vector3(0, wall_h * 0.5, 0)), 0.04)
	for k3: int in stalls:
		var ak3: float = a0 + step * (k3 + 0.5)
		var dir3 := Vector3(cos(ak3), 0, sin(ak3))
		var dt := Transform3D(Basis(Vector3.UP, -ak3 + PI * 0.5), c + dir3 * (r_in + 0.2))
		# Doors: folded open, one hanging, one fallen when ruined.
		for sx: float in [-1.0, 1.0]:
			if broken and k3 == 1 and sx > 0.0:
				b.box("rusty", Vector3(1.6, 0.12, 4.4), dt * x(Vector3(sx * 0.9, 0.2, -2.6), Vector3(0, 8, 0)), 0.02)
				continue
			b.box("paint:accent", Vector3(0.12, 4.4, 1.6), dt * x(Vector3(sx * 1.8, 2.3, -0.9), Vector3(0, sx * (10.0 if broken else 25.0), 0)), 0.02)
		# Track into the stall.
		for sx2: float in [-0.62, 0.62]:
			b.rod("steel", c + dir3 * 8.4 + Vector3(-dir3.z, 0, dir3.x) * sx2 + Vector3(0, 0.2, 0), c + dir3 * (r_out - 1.0) + Vector3(-dir3.z, 0, dir3.x) * sx2 + Vector3(0, 0.2, 0), 0.06, 5)
		b.decal("num_0%d" % (k3 % 6 + 1), Vector2(1.0, 1.0), Transform3D(Basis(Vector3.UP, -ak3 - PI * 0.5), c + dir3 * (r_in - 0.32) + Vector3(0, wall_h - 0.5, 0)))
		# smoke vents on the roof
		var vr: float = lerpf(r_in, r_out, 0.4)
		if not broken or k3 < 1:
			b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.5, 0, 1), Vector3(0.45, 2.0, 0), Vector3(0.9, 2.1, 1), Vector3(0.9, 2.3, 1), Vector3(0, 2.6, 0)]), 8), Transform3D(Basis.from_scale(Vector3.ONE * (1.9 if grand else 1.0)), c + dir3 * vr + Vector3(0, wall_h + 0.55, 0)))
	if grand:
		# [anvil-looks] Roundhouse End: a glazed monitor along the roof, a planted outer roof and
		# a warm line under the eaves once restored.
		var m0: float = lerpf(r_in, r_out, 0.62)
		var m1: float = lerpf(r_in, r_out, 0.8)
		var my: float = wall_h + 0.45
		var marc: float = arc_deg * (0.45 if broken else 1.0)
		b.add("paint:main", ring(m0, m1, my, my + 2.2, 24, marc), xf)
		b.add("glass", ring(m0 - 0.04, m0, my + 0.45, my + 1.9, 24, marc), xf)
		b.add("roofing", ring(m0 - 0.6, m1 + 0.6, my + 2.2, my + 2.42, 24, marc), xf)
		if st == "restored":
			b.add("planting", ring(m1 + 0.9, r_out + 0.6, wall_h + 0.2, wall_h + 0.42, 24, arc_deg), xf)
			b.add("trim:warm", ring(r_in - 0.66, r_in - 0.6, wall_h + 0.72, wall_h + 0.78, 24, arc_deg), xf)


## A small diesel shunter along local x: chassis, long hood with grilles, cab, stack, wheels.
static func shunter(b: KitMesh.Builder, t: Transform3D) -> void:
	b.box("dark_steel", Vector3(9.0, 0.6, 2.6), t * x(Vector3(0, 1.1, 0)), 0.06)
	b.box("paint:accent", Vector3(5.2, 2.0, 2.0), t * x(Vector3(-1.4, 2.4, 0)), 0.18)
	b.box("paint:accent", Vector3(2.4, 2.9, 2.6), t * x(Vector3(2.6, 2.85, 0)), 0.12)
	b.box("dark_steel", Vector3(2.7, 0.2, 2.8), t * x(Vector3(2.6, 4.35, 0)), 0.05)
	for sz: float in [-1.0, 1.0]:
		b.box("glass", Vector3(1.6, 0.9, 0.06), t * x(Vector3(2.6, 3.4, sz * 1.31)), 0.01)
	b.box("glass", Vector3(0.06, 0.9, 2.0), t * x(Vector3(3.82, 3.4, 0)), 0.01)
	b.decal("grille", Vector2(1.6, 1.2), t * x(Vector3(-4.0, 2.4, 0), Vector3(0, -90, 0)))
	b.cyl("dark_steel", 0.2, 0.8, t * x(Vector3(-2.4, 3.4, 0)), 0.02, 10)
	for wx: float in [-3.2, -2.0, 2.0, 3.2]:
		for sz2: float in [-0.75, 0.75]:
			b.add("dark_steel", KitMesh.bevel_cylinder(0.5, 0.16, 0.04, 12), t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(wx, 0.55, sz2)))
	for ex: float in [-1.0, 1.0]:
		b.box("hazard", Vector3(0.3, 0.5, 2.6), t * x(Vector3(ex * 4.6, 1.1, 0)), 0.03)
	KitProps.railing(b, t, Vector3(-4.2, 1.4, 1.2), Vector3(1.3, 1.4, 1.2), 0.9, "paint:rail", b.state)


static func _rail_depot(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, v: Var) -> Array[Callable]:
	var r: float = AnvilSites.eff(stage, restoration)
	var pw: bool = stage >= 2
	var st: String = AnvilKit.kit_state(stage)
	var pal: Dictionary = _pal(AnvilKit.FOUNDRY, v)
	var tracks: Array[float] = [-17.0, -21.5, -26.0, -30.5]
	var steps: Array[Callable] = []
	steps.append(func() -> void:
		_ground(kit, root, stage, 333, Vector2(24, 20), Vector3(0, 0, 1))
		_mark(root, Vector3(3.4, 0, -13.5), Vector3(8.0, 26.5, -13.9)))
	# Sidings: four tracks along the north side, a ladder of points to a lead at the west.
	steps.append(func() -> void:
		var b := _b(stage, 334 + v.seed_v, pal)
		var bb := Batch.new()
		AnvilProps.add_box(bb, Vector3(0, -0.05, -23.75), Vector3(80.0, 0.3, 18.0), kit.mat("ballast"))
		bb.flush(root)
		for k: int in tracks.size():
			var x0: float = -26.0 + k * 3.5
			AnvilKit.track(b, Vector3(x0, 0, tracks[k]), Vector3(41, 0, tracks[k]))
			if k > 0:
				AnvilKit.track(b, Vector3(x0 - 4.0, 0, tracks[k - 1]), Vector3(x0 + 0.5, 0, tracks[k]))
		AnvilKit.track(b, Vector3(-42, 0, tracks[0] + 5.0), Vector3(-26.0, 0, tracks[0]))
		for k2: int in tracks.size():
			b.box("hazard", Vector3(0.6, 1.0, 2.2), x(Vector3(41.5, 0.5, tracks[k2])), 0.05)
		node(b, root, "Sidings", pw))
	# Wagons on the sidings: some loaded, some derailed and rusted when ruined, a shunter.
	steps.append(func() -> void:
		var b := _b(stage, 335 + v.seed_v, pal)
		var rng := RandomNumberGenerator.new()
		rng.seed = 335 + v.seed_v
		for k: int in tracks.size():
			var n: int = [3, 4, 2, 4][(k + v.alt) % 4]
			var start: float = rng.randf_range(-16.0, -4.0) + k * 3.0
			for q: int in n:
				var wx: float = start + q * 9.4
				if wx > 36.0:
					break
				var off: bool = st == "broken" and rng.randf() < 0.22
				var key: String = "rusty" if st == "broken" and rng.randf() < 0.5 else ("paint:accent" if q % 2 == 0 else "paint:main")
				wagon(b, x(Vector3(wx, 0.2, tracks[k])), rng.randf() < 0.65, off, key)
		shunter(b, x(Vector3(-20.0 + v.alt * 2.0, 0.2, tracks[0]), Vector3(0, 0, -6 if st == "broken" else 0)))
		node(b, root, "Wagons", pw))
	# Water tower, sand tower, signal gantry.
	steps.append(func() -> void:
		var b := _b(stage, 336 + v.seed_v, pal)
		var wt := Vector3(32, 0, -6) if v.alt % 2 == 0 else Vector3(30, 0, 14)
		water_tower(b, wt, 13.0)
		sand_tower(b, x(Vector3(20, 0, -36.5), Vector3(0, 180, 0)), 13.0)
		# [anvil-old] The Signal Gantry is the yard's landmark: a taller bridge over the four tracks, the
		# junction's signal tower with its big arms standing at the yard end of it.
		signal_gantry(b, Vector3(8, 0, -14.4), Vector3(8, 0, -34.2), 10.5, [0.15, 0.38, 0.6, 0.83])
		signal_tower(b, Vector3(8, 0, -13.9), 22.0)
		_clutter_spots(b, [Vector3(14, 0, 12), Vector3(-6, 0, 20), Vector3(20, 0, 22), Vector3(4, 0, 26)], [Vector3(12, 0, -11), Vector3(-14, 0, 10)])
		if st == "restored":
			_planter_line(b, x(Vector3(-4, 0, -13.2)), 4.0)
			_planter_line(b, x(Vector3(18, 0, -13.2)), 4.0)
			KitProps.solar_panel(b, x(Vector3(40, 0, 8), Vector3(0, -90, 0)), Vector2(3.0, 1.8), st, 1.2)
			KitProps.solar_panel(b, x(Vector3(40, 0, 12), Vector3(0, -90, 0)), Vector2(3.0, 1.8), st, 1.2)
		node(b, root, "Depot", pw))
	# Turntable and roundhouse in the south-west.
	steps.append(func() -> void:
		var b := _b(stage, 337 + v.seed_v, pal)
		var tc := Vector3(-22, 0, 16)
		turntable_roundhouse(b, tc, atan2(-tc.z, -tc.x), 4 if v.alt != 3 else 3)
		# Lead from the turntable out to the yard.
		var dir: Vector3 = -tc.normalized()
		var side := Vector3(-dir.z, 0, dir.x)
		for sx: float in [-0.62, 0.62]:
			b.rod("steel", tc + dir * 8.4 + side * sx + Vector3(0, 0.2, 0), tc + dir * 12.0 + side * sx + Vector3(0, 0.2, 0), 0.06, 5)
		if st == "restored":
			_wall_garden(b, Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), tc - dir * 27.6), 6.0, 4.5)
		node(b, root, "Roundhouse", pw))
	steps.append(func() -> void:
		AnvilKit.building(root, "module_medium", stage, 338, _pal(AnvilKit.HABITAT, v), Vector3(28, 0, 24), -150.0, 1.05)
		if stage >= 3:
			AnvilKit.building(root, "dome", stage, 339, _pal(AnvilKit.HABITAT, v), Vector3(4, 0, 32), 180.0, 1.0)
		if stage >= 4:
			AnvilSites.turbine(root, stage, Vector3(-40, 0, -6), 1.6, 6))
	steps.append_array(_dressing(kit, root, stage, r, 33))
	return steps


# --- cooling_towers ----------------------------------------------------------------------------

## A hyperboloid cooling tower: raked legs, a ring beam, a thin shell narrowing to the throat
## and flaring to the lip (inside surface too), the basin; a bite out of the lip when ruined,
## planted bands and a warm lip line when restored.
static func cooling_tower(b: KitMesh.Builder, c: Vector3, h: float, rb: float, bite: bool) -> void:
	var st: String = b.state
	var restored: bool = st == "restored"
	var leg_h: float = 3.4
	var rw: float = rb * 0.62
	var rt: float = rb * 0.7
	var yw: float = h * 0.78
	var rad := func(y: float) -> float:
		if y < yw:
			var f: float = (yw - y) / (yw - leg_h)
			return rw + (rb - rw) * f * f
		var g: float = (y - yw) / (h - yw)
		return rw + (rt - rw) * g * g
	var outer := PackedVector3Array()
	var inner := PackedVector3Array()
	var n: int = 14
	for k: int in n + 1:
		var y: float = lerpf(leg_h, h, float(k) / n)
		outer.append(Vector3(rad.call(y), y, 1.0 if k == 0 or k == n else 0.0))
		inner.append(Vector3(rad.call(y) - 0.4, y, 1.0 if k == 0 or k == n else 0.0))
	inner.reverse()
	var prof := PackedVector3Array()
	prof.append_array(outer)
	prof.append_array(inner)
	prof.append(outer[0])
	var t := x(c)
	if bite:
		# Split the shell: full below 0.72 h, a broken arc above.
		var lo := PackedVector3Array()
		var hi := PackedVector3Array()
		var cut: float = h * 0.72
		for k2: int in n + 1:
			var y2: float = lerpf(leg_h, h, float(k2) / n)
			if y2 <= cut + 0.01:
				lo.append(Vector3(rad.call(y2), y2, 0))
			if y2 >= cut - (h - leg_h) / n:
				hi.append(Vector3(rad.call(y2), y2, 0))
		var lo_p := PackedVector3Array(lo)
		var lo_i := PackedVector3Array()
		for q: Vector3 in lo:
			lo_i.append(Vector3(q.x - 0.4, q.y, q.z))
		lo_i.reverse()
		lo_p.append_array(lo_i)
		lo_p.append(lo[0])
		b.add("concrete", KitMesh.lathe(lo_p, 40), t)
		var hi_p := PackedVector3Array(hi)
		var hi_i := PackedVector3Array()
		for q2: Vector3 in hi:
			hi_i.append(Vector3(q2.x - 0.4, q2.y, q2.z))
		hi_i.reverse()
		hi_p.append_array(hi_i)
		hi_p.append(hi[0])
		b.add("concrete", KitMesh.lathe(hi_p, 32, 285.0), t * Transform3D(Basis(Vector3.UP, 0.4), Vector3.ZERO))
	else:
		b.add("concrete", KitMesh.lathe(prof, 40), t)
	# [anvil-old] Two broad painted bands under the lip: the towers read as a set from the air.
	if not bite:
		for bd: Array in [[0.80, 0.90], [0.70, 0.735]]:
			var bp := PackedVector3Array()
			for k5: int in 4:
				var by: float = h * lerpf(bd[0], bd[1], k5 / 3.0)
				bp.append(Vector3(rad.call(by) + 0.05, by, 1.0 if k5 == 0 or k5 == 3 else 0.0))
			b.add("paint:accent", KitMesh.lathe(bp, 40), t)
	# The shell was poured in lifts between wind ribs: without them it is a smooth plastic vase.
	var rib_top: float = h * (0.66 if bite else 0.69)
	for lift: int in 8:
		var ly: float = lerpf(leg_h + 1.0, rib_top, lift / 7.0)
		var lr: float = rad.call(ly)
		b.add("concrete", ring(lr - 0.1, lr + 0.07, ly - 0.07, ly + 0.07, 40), t)
	for rib: int in 28:
		var ra: float = TAU * rib / 28.0
		var rd := Vector3(cos(ra), 0, sin(ra))
		for sg: int in 5:
			var y0: float = lerpf(leg_h, rib_top, sg / 5.0)
			var y1: float = lerpf(leg_h, rib_top, (sg + 1) / 5.0)
			b.rod("concrete", c + rd * float(rad.call(y0)) + Vector3(0, y0, 0), c + rd * float(rad.call(y1)) + Vector3(0, y1, 0), 0.12, 4)
	# Ring beam and raked legs in V pairs.
	b.add("concrete", ring(rb - 0.5, rb + 0.25, leg_h - 0.5, leg_h + 0.2, 40), t)
	var legs: int = 18
	for k3: int in legs:
		var a: float = TAU * k3 / legs
		var a1: float = TAU * (k3 + 0.5) / legs
		var top := Vector3(cos(a1) * (rb - 0.1), leg_h - 0.4, sin(a1) * (rb - 0.1))
		b.rod("concrete", c + Vector3(cos(a) * (rb + 0.4), 0.0, sin(a) * (rb + 0.4)), c + top, 0.26, 6)
		var a2: float = TAU * (k3 + 1) / legs
		b.rod("concrete", c + Vector3(cos(a2) * (rb + 0.4), 0.0, sin(a2) * (rb + 0.4)), c + top, 0.26, 6)
	# Basin kerb (low, with gaps) and the water / sludge.
	b.add("concrete", ring(rb + 1.4, rb + 2.0, -0.1, 0.45, 40, 330.0), t * Transform3D(Basis(Vector3.UP, 0.3), Vector3.ZERO))
	b.add("water", KitMesh.bevel_cylinder(rb + 1.5, 0.05, 0.01, 40), x(c + Vector3(0, 0.12, 0)))
	# Three diameters span six attachment points. Stop inside the wall.
	for k4: int in 3:
		var a4: float = TAU * k4 / 6.0
		b.rod("dark_steel", c + Vector3(cos(a4) * (rw - 0.25), yw, sin(a4) * (rw - 0.4)), c + Vector3(cos(a4 + PI) * (rw - 0.25), yw, sin(a4 + PI) * (rw - 0.4)), 0.12, 5)
	KitProps.ladder(b, Transform3D(Basis(Vector3.UP, 0.0), c + Vector3(0, 0.0, rb + 0.35)), leg_h)
	if restored:
		for yb: float in [h * 0.32, h * 0.52]:
			b.add("planting", KitMesh.lathe(PackedVector3Array([Vector3(rad.call(yb) + 0.02, yb, 1), Vector3(rad.call(yb) + 0.3, yb + 0.3, 0), Vector3(rad.call(yb + 2.6) + 0.3, yb + 2.3, 0), Vector3(rad.call(yb + 2.6) + 0.02, yb + 2.6, 1)]), 36), t)
		b.add("trim:warm", ring(rad.call(h - 0.6) - 0.08, rt + 0.1, h - 0.6, h - 0.52, 40), t)


## Two independent spans. Keep the approach between the gateposts clear.
static func switchyard_rail(b: KitMesh.Builder, centre: Vector3) -> void:
	for side: float in [-1.0, 1.0]:
		for i: int in 3:
			var foot := centre + Vector3(side * (3.0 + 3.0 * i), 0, 0)
			b.box("concrete", Vector3(0.38, 0.58, 0.38), x(foot + Vector3.UP * 0.05), 0.025)
			b.rod("dark_steel", foot + Vector3.UP * 0.3, foot + Vector3.UP * 2.0, 0.055, 6)
			if i == 0:
				b.rod("paint:rail", foot + Vector3.UP * 1.86, foot + Vector3.UP * 2.03, 0.058, 6)
			if i < 2:
				for height: float in [0.8, 1.8]:
					var joint := foot + Vector3.UP * height
					b.rod("steel", joint, joint + Vector3.RIGHT * (side * 3.0), 0.035, 6)


## [anvil-old] The pump house's standpipe: an eight-sided brick tower with stone courses, a big hand
## wheel on its yard face, a glazed lantern and a copper cap (its cap has fallen when ruined).
static func standpipe_tower(b: KitMesh.Builder, c: Vector3, h: float) -> void:
	var st: String = b.state
	var broken: bool = st == "broken"
	var t := x(c, Vector3(0, 22.5, 0))
	var r0: float = 2.7
	var r1: float = 2.15
	b.add("concrete", KitMesh.bevel_cylinder(r0 + 0.45, 1.0, 0.1, 8), t)
	b.add("brick", KitMesh.lathe(PackedVector3Array([Vector3(r0, 0.9, 1), Vector3(r1, h, 1), Vector3(0, h, 0)]), 8), t)
	for k: int in 3:
		var y: float = h * (0.36 + 0.3 * k)
		b.add("concrete", KitMesh.bevel_cylinder(lerpf(r0, r1, y / h) + 0.16, 0.45, 0.05, 8), t * x(Vector3(0, y, 0)))
	b.add("concrete", KitMesh.bevel_cylinder(r1 + 0.65, 0.5, 0.08, 8), t * x(Vector3(0, h - 0.1, 0)))
	# Tall slit windows up the yard face, the hand wheel under them.
	for k2: int in 2:
		var wy: float = h * (0.52 + 0.3 * k2)
		b.box("trim:warm" if not broken else "dark_steel", Vector3(0.6, 2.4, 0.12), x(c + Vector3(0, wy, lerpf(r0, r1, wy / h) * 0.924 + 0.02)), 0.03)
	var wh := Transform3D(Basis(Vector3.UP, -PI * 0.5), c + Vector3(0, 4.6, r0 + 0.35))
	sheave(b, wh, 2.0, "paint:#c4461c" if not broken else "rusty")
	# The lantern and its cap.
	for k3: int in 8:
		var a: float = TAU * k3 / 8.0
		b.rod("paint:main", t * Vector3(cos(a) * (r1 - 0.1), h, sin(a) * (r1 - 0.1)), t * Vector3(cos(a) * (r1 - 0.1), h + 2.6, sin(a) * (r1 - 0.1)), 0.13, 6)
	var cap := PackedVector3Array([Vector3(r1 + 0.7, 0, 1), Vector3(r1 + 0.7, 0.25, 1), Vector3(r1 * 0.8, 1.7, 0), Vector3(0.35, 3.0, 0), Vector3(0.2, 4.2, 0), Vector3(0, 4.25, 0)])
	if broken:
		b.add("rusty", KitMesh.lathe(cap, 8), Transform3D(Basis(Vector3.BACK, 2.5), c + Vector3(4.6, 2.3, -2.6)))
		b.add("dark_steel", KitMesh.bevel_cylinder(r1 + 0.1, 0.2, 0.03, 8), t * x(Vector3(0, h + 2.6, 0)))
	else:
		b.add("paint:accent", KitMesh.lathe(cap, 8), t * x(Vector3(0, h + 2.6, 0)))
		b.add("trim:warm", KitMesh.bevel_cylinder(r1 - 0.7, 2.2, 0.05, 8), t * x(Vector3(0, h + 0.3, 0)))
		b.lights.append({"pos": c + Vector3(0, h + 1.4, 0), "color": KitMat.GLOW["warm"], "range": 20.0, "energy": 2.2})
	if st == "restored":
		AnvilKit.planting(b, Vector3(2.0, h * 0.55, 0.4), x(c + Vector3(-r0 * 0.86, h * 0.32, r0 * 0.42), Vector3(0, -45, 0)))


static func _cooling_towers(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, v: Var) -> Array[Callable]:
	var r: float = AnvilSites.eff(stage, restoration)
	var pw: bool = stage >= 2
	var st: String = AnvilKit.kit_state(stage)
	var pal: Dictionary = _pal(AnvilKit.FOUNDRY, v)
	var towers: Array = [[Vector3(-24, 0, -24.5), 30.0, 10.0], [Vector3(8, 0, -35), 35.0, 11.0], [Vector3(33, 0, -14), 27.0, 9.0]]
	var pump := Vector3(-3.5, 0, -17.2)
	var steps: Array[Callable] = []
	steps.append(func() -> void:
		_ground(kit, root, stage, 444, Vector2(24, 20), Vector3(0, 0, 2))
		_mark(root, Vector3(9.6, 0, -12.6), Vector3(6.4, 25.0, -16.9)))
	steps.append(func() -> void:
		var b := _b(stage, 445 + v.seed_v, pal)
		for k: int in towers.size():
			var tw: Array = towers[k]
			cooling_tower(b, tw[0], float(tw[1]), float(tw[2]), st == "broken" and k == (v.alt + 1) % towers.size())
		node(b, root, "Towers", pw))
	# Pipes from each tower to the brick pump house, a transformer yard, the switch house.
	steps.append(func() -> void:
		var b := _b(stage, 446 + v.seed_v, pal)
		brick_block(b, Transform3D(Basis(Vector3.UP, 0.0), pump), Vector3(13.0, 9.0, 6.6), {"roof": "gable", "roof_key": "slate", "rise": 3.6, "door": 0.0, "win_rows": [5.2], "win": Vector2(1.5, 4.4), "win_n": 4, "roof_hole": true})
		standpipe_tower(b, Vector3(6.4, 0, -16.9), 19.0)
		for k: int in towers.size():
			var tw: Array = towers[k]
			var tc: Vector3 = tw[0]
			var rb: float = float(tw[2])
			var dir: Vector3 = (pump - tc).normalized()
			# [anvil-old] High enough to walk under: at knee height the pipes shut in the ground behind.
			var a: Vector3 = tc + dir * (rb + 2.4) + Vector3(0, 2.7, 0)
			var e: Vector3 = pump + Vector3(-dir.x * 4.0, 3.2, -3.2 if tc.z < pump.z else 3.2)
			var mid: Vector3 = Vector3(a.x, 3.2, e.z + (a.z - e.z) * 0.5)
			if k == 2:  # the east tower feeds the standpipe's side, over the outflow, clear of the hand wheel
				mid = Vector3(a.x - 2.4, 5.2, -16.4)
				e = Vector3(8.4, 5.2, -16.4)
			KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([tc + dir * (rb - 1.0) + Vector3(0, 2.7, 0), a, mid, e]), 0.8, "paint:accent")
			b.box("concrete", Vector3(0.7, 2.0, 0.7), x(a * Vector3(1, 0, 1) + Vector3(0, 1.0, 0)), 0.05)
		# Outflow pipe to the east on posts, going to ground past the yard.
		KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(8.4, 3.0, -17.6), Vector3(15.0, 3.0, -17.6), Vector3(21.0, 3.0, -5.0), Vector3(41, 0.6, 2)]), 0.6, "paint:accent")
		for op: Vector3 in [Vector3(14.4, 0, -17.6), Vector3(20.6, 0, -6.0), Vector3(29.0, 0, -2.2)]:
			b.box("concrete", Vector3(0.7, 0.6, 0.7), x(op + Vector3(0, 0.3, 0)), 0.05)
			b.rod("dark_steel", op + Vector3(0, 0.4, 0), op + Vector3(0, 2.4 if op.x < 25.0 else 1.6, 0), 0.14, 6)
		# Transformer yard: plinths, tanks with fins, insulators, a low fence with a gate gap.
		var ty := Vector3(26, 0, 14)
		for k2: int in 3:
			var p: Vector3 = ty + Vector3(-5.0 + k2 * 5.0, 0, 0)
			b.box("concrete", Vector3(3.4, 0.5, 2.6), x(p + Vector3(0, 0.25, 0)), 0.05)
			b.box("paint:main", Vector3(2.4, 2.6, 1.6), x(p + Vector3(0, 1.8, 0)), 0.08)
			# Tie the cooling fins into upper and lower headers. The lid
			# overhangs the casing so the seam catches low afternoon light.
			b.box("dark_steel", Vector3(2.52, 0.12, 1.76), x(p + Vector3(0, 3.06, 0)), 0.025)
			for y: float in [0.76, 2.64]:
				b.rod("steel", p + Vector3(-1.12, y, 0.9), p + Vector3(1.12, y, 0.9), 0.09, 8)
			for f: int in 6:
				b.box("dark_steel", Vector3(0.06, 2.0, 0.5), x(p + Vector3(-1.0 + f * 0.4, 1.7, 1.02)), 0.01)
			for q: int in 3:
				b.add("paint:accent", KitMesh.lathe(PackedVector3Array([Vector3(0.18, 0, 1), Vector3(0.3, 0.1, 1), Vector3(0.2, 0.3, 1), Vector3(0.3, 0.5, 1), Vector3(0.2, 0.7, 1), Vector3(0.3, 0.9, 1), Vector3(0.06, 1.2, 0)]), 8), x(p + Vector3(-0.7 + q * 0.7, 3.1, 0)))
			KitProps.cable(b, Transform3D.IDENTITY, p + Vector3(0, 4.3, 0), p + Vector3(5.0, 4.3, 0) if k2 < 2 else pump + Vector3(4.0, 6.0, 0), 0.6, 0.04)
		switchyard_rail(b, ty + Vector3(0, 0, 4))
		_clutter_spots(b, [Vector3(-16, 0, 14), Vector3(10, 0, 22), Vector3(-24, 0, 4), Vector3(-8, 0, 24)], [Vector3(-12, 0, 9), Vector3(13, 0, -9)])
		if st == "restored":
			_wall_garden(b, Transform3D(Basis(), pump + Vector3(-3.3, 0.5, 3.35)), 2.6, 2.2)
			_wall_garden(b, Transform3D(Basis(), pump + Vector3(3.3, 0.5, 3.35)), 2.6, 2.2)
			_planter_line(b, x(Vector3(-20, 0, 12), Vector3(0, 30, 0)), 3.6)
		node(b, root, "PumpWorks", pw))
	steps.append(func() -> void:
		AnvilKit.building(root, "tank_farm", stage, 447, pal, Vector3(-32, 0, 10), 70.0 + v.alt * 30.0, 1.0)
		AnvilKit.building(root, "module_small", stage, 448, _pal(AnvilKit.HABITAT, v), Vector3(14, 0, 30), 190.0, 1.1)
		if stage >= 3:
			AnvilKit.building(root, "dome", stage, 449, _pal(AnvilKit.HABITAT, v), Vector3(-14, 0, 32), 150.0, 1.0)
		if stage >= 4:
			AnvilKit.building(root, "greenhouse", stage, 450, _pal(AnvilKit.HABITAT, v), Vector3(36, 0, -38 + 46), -90.0, 0.95))
	steps.append_array(_dressing(kit, root, stage, r, 44))
	return steps


# --- furnace_row -------------------------------------------------------------------------------

## A terrace of n brick workers' houses along local x (fronts to +z): party-wall chimneys, a
## slate roof per house (fallen in on some when ruined), coloured front doors, back yards with
## low walls and a privy; window boxes and climbing green when restored.
static func terrace_row(b: KitMesh.Builder, t: Transform3D, n: int, w: float, rng: RandomNumberGenerator, collapsed: int) -> void:
	var st: String = b.state
	var broken: bool = st == "broken"
	var restored: bool = st == "restored"
	var d: float = 7.5
	var h: float = 6.2
	var x0: float = -n * w * 0.5
	for k: int in n:
		var cx: float = x0 + (k + 0.5) * w
		var ht: Transform3D = t * x(Vector3(cx, 0, 0))
		if broken and k == collapsed:
			# A house that fell in: the ground storey's stumps and a brick heap.
			b.box("brick", Vector3(w, 2.4, 0.4), ht * x(Vector3(0, 1.2, d * 0.5 - 0.2)), 0.03)
			b.box("brick", Vector3(0.4, 3.6, d), ht * x(Vector3(-w * 0.5 + 0.2, 1.8, 0)), 0.03)
			b.add("brick", KitMesh.pebble(k % 4), ht * Transform3D(Basis.from_scale(Vector3(w * 0.55, 1.8, d * 0.45)), Vector3(0, 0, -0.5)))
			for q: int in 4:
				b.rod("rusty", ht * Vector3(rng.randf_range(-2, 2), 0.3, rng.randf_range(-2, 2)), ht * Vector3(rng.randf_range(-3, 3), rng.randf_range(1.5, 3.0), rng.randf_range(-3, 3)), 0.08, 4)
			continue
		var door_x: float = -w * 0.25 if k % 2 == 0 else w * 0.25
		var door_key: String = "paint:" + DOORS[(k * 5 + rng.randi()) % DOORS.size()]
		brick_block(b, ht, Vector3(w, h, d), {"roof": "gable", "roof_key": "slate", "rise": 2.6, "door": door_x, "door_key": door_key,
			"win_rows": [1.7, 4.4], "win": Vector2(1.0, 1.35), "win_n": 2, "roof_hole": broken and rng.randf() < 0.4, "back_windows": true})
		# Chimney stack on the party wall, with pots.
		if k < n - 1 or n == 1:
			var cht: Transform3D = ht * x(Vector3(w * 0.5, h + 1.6, -0.6))
			b.box("brick", Vector3(0.9, 3.6, 1.6), cht, 0.03)
			b.box("concrete", Vector3(1.05, 0.2, 1.75), cht * x(Vector3(0, 1.8, 0)), 0.02)
			AnvilKit.lip(b, cht * Vector3(0, 2.5, 0))
			for pz: float in [-0.4, 0.4]:
				if broken and rng.randf() < 0.4:
					continue
				b.cyl("rusty" if broken else "paint:#8a4a32", 0.16, 0.6, cht * x(Vector3(0, 1.9, pz)), 0.02, 8)
		# Back yard: low walls with a gap to the lane, a privy.
		var yt: Transform3D = ht * x(Vector3(0, 0, -d * 0.5))
		b.box("brick", Vector3(0.3, 1.5, 4.6), yt * x(Vector3(w * 0.5 - 0.15, 0.75, -2.3)), 0.03)
		b.box("brick", Vector3(w * 0.55, 1.5, 0.3), yt * x(Vector3(-w * 0.22, 0.75, -4.6)), 0.03)
		if k % 2 == 1:
			# [anvil-bases2] The privy stands in the walled corner: by the gap it shut the yard in
			# (the neighbour's wall on one side, 1 m left to squeeze through on the other).
			b.box("brick", Vector3(1.4, 2.2, 1.4), yt * x(Vector3(-w * 0.5 + 0.95, 1.1, -3.7)), 0.03)
			b.box("roofing", Vector3(1.7, 0.12, 1.7), yt * x(Vector3(-w * 0.5 + 0.95, 2.25, -3.7), Vector3(8, 0, 0)), 0.02)
		if restored:
			for wx: float in [-w * 0.25, w * 0.25]:
				var bt: Transform3D = ht * x(Vector3(wx, 3.62, d * 0.5 + 0.18))
				b.box("paint:" + DOORS[(k + 2) % DOORS.size()], Vector3(1.1, 0.26, 0.3), bt, 0.03)
				for f: int in 3:
					KitProps.bush(b, bt * x(Vector3(-0.35 + f * 0.35, 0.12, 0)), 0.17)
			if k % 3 == 1:
				AnvilKit.planting(b, Vector3(1.6, 4.4, 0.25), ht * x(Vector3(w * 0.5 - 0.9, 2.6, d * 0.5 + 0.12)))
			b.add("trim:warm", KitMesh.bevel_box(Vector3(w - 0.3, 0.04, 0.04), 0.01), ht * x(Vector3(0, h - 0.3, d * 0.5 + 0.12)))


## The canteen: a long single-storey brick hall with tall windows, a flat roof and parapet, an
## awning, a chimney, the big Canteen Sign standing over its roof.
static func canteen(b: KitMesh.Builder, root: Node3D, t: Transform3D, sign_text: String) -> void:
	var st: String = b.state
	var broken: bool = st == "broken"
	brick_block(b, t, Vector3(15.0, 5.6, 9.0), {"roof": "flat", "roof_key": "concrete", "door": 0.0, "door_key": "paint:accent", "win_rows": [2.7], "win": Vector2(1.6, 2.4), "win_n": 5})
	# Anchor the canopy above the window lintels. The bent one sags
	# farther at the lip, but its wall rail still bears on the masonry.
	var awning := t * x(Vector3(0, 4.28, 4.47), Vector3(24 if broken else 14, 0, 0))
	var metal := "rusty" if broken else "paint:accent"
	b.box(metal, Vector3(13.0, 0.12, 2.4), awning * x(Vector3(0, 0, 1.2)), 0.03)
	b.box("dark_steel", Vector3(13.1, 0.16, 0.09), awning * x(Vector3(0, -0.04, 2.4)), 0.01)
	# Wall plates sit on the piers between windows. Tie each diagonal
	# to the underside of its rafter in both the ruined and rebuilt yard.
	for sx: float in [-4.5, -1.5, 1.5, 4.5]:
		b.box("dark_steel", Vector3(0.16, 1.55, 0.1), t * x(Vector3(sx, 3.52, 4.54)), 0.01)
		b.box("dark_steel", Vector3(0.10, 0.11, 2.37), awning * x(Vector3(sx, -0.1, 1.2)))
		b.rod("dark_steel", t * Vector3(sx, 2.84, 4.55), awning * Vector3(sx, -0.1, 2.16), 0.05, 6)
	b.box("brick", Vector3(1.2, 4.0, 1.2), t * x(Vector3(-6.4, 7.0, -3.0)), 0.03)
	b.cyl("dark_steel", 0.25, 1.0, t * x(Vector3(-6.4, 9.0, -3.0)), 0.03, 10)
	# [anvil-old] The Canteen Sign: a board as wide as the hall on a braced frame over the roof, big
	# lit letters both ways, an enamel mug steaming on top. Ruined: it leans, dark, the mug is down.
	var lean: float = -7.0 if broken else 0.0
	var sg: Transform3D = t * x(Vector3(0, 10.2, 2.6), Vector3(0, 0, lean))
	b.box("paint:#2b2523", Vector3(15.6, 3.6, 0.4), sg, 0.08)
	for ey: float in [-1.0, 1.0]:
		b.box("paint:accent", Vector3(16.2, 0.34, 0.6), sg * x(Vector3(0, ey * 1.95, 0)), 0.04)
		b.box("paint:accent", Vector3(0.34, 4.2, 0.6), sg * x(Vector3(ey * 7.95, 0, 0)), 0.04)
	for px: float in [-6.6, -2.2, 2.2, 6.6]:
		b.rod("dark_steel", t * Vector3(px, 5.5, 2.6), sg * Vector3(px, 1.9, -0.32), 0.17, 6)
		b.rod("dark_steel", t * Vector3(px, 5.6, -2.2), sg * Vector3(px, 1.2, -0.32), 0.12, 6)
		b.rod("dark_steel", t * Vector3(px, 5.7, 2.5), sg * Vector3(px + (4.4 if px < 6.0 else -4.4), -1.9, -0.3), 0.07, 5)
	# The mug.
	var mt: Transform3D = t * (x(Vector3(5.0, 7.3, -1.6), Vector3(84, 30, 0)) if broken else x(Vector3(0, 12.35, 2.6)))
	b.add("paint:#efe6d2", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(1.5, 0, 1), Vector3(1.7, 0.25, 0), Vector3(1.75, 3.1, 0), Vector3(1.95, 3.2, 1), Vector3(1.95, 3.4, 1), Vector3(1.6, 3.4, 1), Vector3(1.55, 2.9, 0), Vector3(0, 2.9, 0)]), 28), mt)
	b.add("paint:accent", KitMesh.bevel_cylinder(1.97, 0.3, 0.04, 28), mt * x(Vector3(0, 3.12, 0)))
	b.add("paint:accent", KitMesh.bevel_cylinder(1.8, 0.55, 0.04, 28), mt * x(Vector3(0, 1.3, 0)))
	var ear := PackedVector3Array()
	for k: int in 11:
		var ea: float = -PI * 0.5 + PI * k / 10.0
		ear.append(mt * Vector3(1.65 + cos(ea) * 1.15, 1.75 + sin(ea) * 1.0, 0))
	b.tube("paint:accent", ear, 0.24, 8)
	if not broken:
		for k2: int in 3:
			var steam := PackedVector3Array()
			for q: int in 9:
				steam.append(mt * Vector3(-0.85 + k2 * 0.85 + sin(q * 0.9 + k2) * 0.28, 3.7 + q * (0.26 + 0.06 * (k2 % 2)), 0))
			b.tube("trim:warm", steam, 0.11, 6)
		for ez: float in [-1.0, 1.0]:
			for ey2: float in [-1.0, 1.0]:
				b.add("trim:warm", KitMesh.bevel_box(Vector3(15.0, 0.1, 0.1), 0.02), sg * x(Vector3(0, ey2 * 1.6, ez * 0.24)))
		b.lights.append({"pos": t * Vector3(0, 9.6, 6.5), "color": KitMat.GLOW["warm"], "range": 17.0, "energy": 2.2})
	for side: float in [1.0, -1.0]:
		var l := Label3D.new()
		l.name = "CanteenSign" if side > 0.0 else "CanteenSignBack"
		l.text = sign_text
		l.font_size = 128
		l.outline_size = 0
		l.pixel_size = 0.0215
		l.modulate = Color(1.0, 0.84, 0.52) if not broken else Color(0.42, 0.34, 0.28, 0.8)
		l.shaded = broken
		l.double_sided = false
		l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
		l.transform = sg * x(Vector3(0, 0, 0.23 * side), Vector3(0, 0.0 if side > 0.0 else 180.0, 0))
		l.visibility_range_end = 220.0
		root.add_child(l)


## The square's monument: an anvil on a stepped plinth.
static func anvil_monument(b: KitMesh.Builder, t: Transform3D) -> void:
	b.box("concrete", Vector3(4.4, 0.4, 4.4), t * x(Vector3(0, 0.2, 0)), 0.05)
	b.box("concrete", Vector3(3.2, 0.5, 3.2), t * x(Vector3(0, 0.65, 0)), 0.05)
	b.box("concrete", Vector3(1.8, 1.6, 1.8), t * x(Vector3(0, 1.7, 0)), 0.05)
	var at: Transform3D = t * x(Vector3(0, 2.5, 0))
	b.box("dark_steel", Vector3(1.6, 0.4, 1.1), at * x(Vector3(0, 0.2, 0)), 0.06)
	b.box("dark_steel", Vector3(0.8, 0.8, 0.7), at * x(Vector3(0, 0.8, 0)), 0.06)
	b.box("dark_steel", Vector3(2.4, 0.5, 0.95), at * x(Vector3(-0.2, 1.45, 0)), 0.06)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.38, 0, 0), Vector3(0.3, 0.6, 0), Vector3(0.05, 1.3, 1), Vector3(0, 1.32, 0)]), 10), at * Transform3D(Basis(Vector3.FORWARD, -PI * 0.5), Vector3(1.0, 1.45, 0)))
	b.decal("logo", Vector2(1.0, 1.0), t * x(Vector3(0, 1.7, 0.91)))


static func _furnace_row(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, v: Var) -> Array[Callable]:
	var r: float = AnvilSites.eff(stage, restoration)
	var pw: bool = stage >= 2
	var st: String = AnvilKit.kit_state(stage)
	var pal: Dictionary = _pal(AnvilKit.FOUNDRY, v)
	pal["main"] = "#d8c9a8"  # cream window frames and boards
	var steps: Array[Callable] = []
	steps.append(func() -> void:
		_ground(kit, root, stage, 555, Vector2(26, 22), Vector3(0, 0, 0))
		_mark(root, Vector3(16.6, 0, 3.2), Vector3(23.4, 17.0, 2.0))
		# Cobbled street along the north row, a lane along the west row.
		var cb := _b(stage, 556, pal)
		cb.box("cobble", Vector3(58.0, 0.12, 6.0), x(Vector3(-2, 0.0, -17.0)), 0.02)
		cb.box("cobble", Vector3(6.0, 0.12, 30.0), x(Vector3(-17.0, 0.0, 6.0)), 0.02)
		cb.box("concrete", Vector3(58.0, 0.2, 0.3), x(Vector3(-2, 0.06, -14.0)), 0.02)
		cb.box("cobble", Vector3(8.0, 0.12, 26.0), x(Vector3(17.5, 0.0, 1.0)), 0.02)  # [anvil-old] the canteen's forecourt
		node(cb, root, "Street", pw))
	# The north row: two blocks of houses with an alley between.
	steps.append(func() -> void:
		var b := _b(stage, 557 + v.seed_v, pal)
		var rng := RandomNumberGenerator.new()
		rng.seed = 557 + v.seed_v
		terrace_row(b, x(Vector3(-17.0, 0, -24.0)), 4, 6.0, rng, 2 if v.alt != 2 else 0)
		terrace_row(b, x(Vector3(13.0, 0, -24.0)), 4 if v.alt != 1 else 3, 6.0, rng, -1 if v.alt != 3 else 1)
		node(b, root, "RowNorth", pw))
	# The west row facing the lane, the canteen on the east side of the square.
	steps.append(func() -> void:
		var b := _b(stage, 558 + v.seed_v, pal)
		var rng := RandomNumberGenerator.new()
		rng.seed = 558 + v.seed_v
		terrace_row(b, x(Vector3(-25.0, 0, 9.0), Vector3(0, 90, 0)), 5 if v.alt != 2 else 4, 6.0, rng, 3)
		canteen(b, root, x(Vector3(26.0, 0, 2.0), Vector3(0, -90, 0)), "CANTEEN")
		node(b, root, "RowWest", pw))
	# The square: the anvil monument, benches, lamps, a washing line, a tree pit or two.
	steps.append(func() -> void:
		var b := _b(stage, 559 + v.seed_v, pal)
		anvil_monument(b, x(Vector3(13.5, 0, -13.5), Vector3(0, -45, 0)))
		for k: int in 3:
			var bp: Vector3 = [Vector3(17, 0, -9), Vector3(9, 0, -17.8), Vector3(18.5, 0, 11)][k]
			b.box("paint:accent" if st != "broken" else "rusty", Vector3(2.0, 0.12, 0.6), x(bp + Vector3(0, 0.5, 0), Vector3(0, 45 * k, 0)), 0.03)
			for sx: float in [-0.8, 0.8]:
				b.box("dark_steel", Vector3(0.1, 0.5, 0.5), x(bp + Vector3(0, 0.25, 0), Vector3(0, 45 * k, 0)) * x(Vector3(sx, 0, 0)), 0.02)
		_lamps(b, [Vector3(-8, 0, -14.6), Vector3(8, 0, -14.6), Vector3(-14.6, 0, 6.0), Vector3(16.0, 0, 16.0)])
		if st != "broken":
			var la := Vector3(-20.0, 0, -31.0)
			var lb := Vector3(-4.0, 0, -31.0)
			for p: Vector3 in [la, lb]:
				b.rod("dark_steel", p, p + Vector3(0, 3.2, 0), 0.06, 5)
			KitProps.cable(b, Transform3D.IDENTITY, la + Vector3(0, 3.1, 0), lb + Vector3(0, 3.1, 0), 0.5, 0.02)
			for k2: int in 7:
				var f: float = 0.12 + k2 * 0.12
				var cp: Vector3 = la.lerp(lb, f) + Vector3(0, 3.1 - 0.5 * 4.0 * f * (1.0 - f) - 0.45, 0)
				b.box("paint:" + ["#e8e0cc", "#a8c0c8", "#d8a890", "#c8c890"][k2 % 4], Vector3(0.7, 0.8, 0.03), x(cp), 0.01)
		_clutter_spots(b, [Vector3(-10, 0, 22), Vector3(4, 0, 26), Vector3(30, 0, 18), Vector3(-30, 0, -12)], [])
		if st == "restored":
			for k3: int in 3:
				_planter_line(b, x(Vector3(-4.0 + k3 * 8.0, 0, -13.2)), 3.0)
			_planter_line(b, x(Vector3(19.5, 0, -4.0), Vector3(0, 90, 0)), 3.6)
		node(b, root, "Square", pw))
	steps.append(func() -> void:
		AnvilKit.building(root, "tank_farm", stage, 560, pal, Vector3(30, 0, -26), -20.0 + v.alt * 25.0, 0.9)
		if stage >= 3:
			AnvilKit.building(root, "dome", stage, 561, _pal(AnvilKit.HABITAT, v), Vector3(6, 0, 32), 200.0, 0.95)
		if stage >= 4:
			AnvilKit.building(root, "greenhouse", stage, 562, _pal(AnvilKit.HABITAT, v), Vector3(-12, 0, 32), 180.0, 0.9)
		var sb := Batch.new()
		sb.add(AnvilProps.slag_mesh(563), Transform3D(Basis(Vector3.UP, 0.7) * Basis.from_scale(Vector3(7.0, 3.2, 5.5)), Vector3(36, -0.2, -8)), kit.slag_mat)
		sb.flush(root))
	steps.append_array(_dressing(kit, root, stage, r, 55, 13.0, 620))
	return steps


# --- ore_dock ----------------------------------------------------------------------------------

## An ore barge along local x: a raked hull with a coaming, hold and ore heap; a planted barge
## when `garden`.
static func barge(b: KitMesh.Builder, t: Transform3D, garden: bool, key: String) -> void:
	var hull := PackedVector2Array([Vector2(-2.6, 0.0), Vector2(2.6, 0.0), Vector2(3.3, 2.4), Vector2(-3.3, 2.4)])
	b.add(key, prism(hull, 16.0), t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO))
	for ex: float in [-1.0, 1.0]:
		var bow := PackedVector2Array([Vector2(0, 0.6), Vector2(2.2, 2.4), Vector2(0, 2.4)])
		b.add(key, prism(bow, 6.6), t * Transform3D(Basis(Vector3.UP, 0.0 if ex > 0.0 else PI), Vector3(ex * 8.0, 0, 0)))
	b.box("dark_steel", Vector3(16.4, 0.3, 6.8), t * x(Vector3(0, 2.5, 0)), 0.04)
	b.box("dark_steel", Vector3(12.0, 0.6, 4.6), t * x(Vector3(0, 2.7, 0)), 0.04)
	b.box("dirt" if garden else "rusty", Vector3(11.6, 0.1, 4.2), t * x(Vector3(0, 2.98, 0)), 0.02)
	if garden:
		for k: int in 9:
			KitProps.bush(b, t * x(Vector3(-5.0 + k * 1.25, 3.0, b.rng.randf_range(-1.2, 1.2))), b.rng.randf_range(0.4, 0.6))
	else:
		b.add("rusty", KitMesh.pebble(1), t * Transform3D(Basis.from_scale(Vector3(5.0, 1.4, 1.9)), Vector3(0, 2.8, 0)))
	for k2: int in 4:
		b.cyl("dark_steel", 0.18, 0.4, t * x(Vector3(-6.0 + k2 * 4.0, 2.65, 3.2)), 0.03, 8)
	b.decal("num_0%d" % (1 + b.rng.randi() % 6), Vector2(1.2, 1.2), t * x(Vector3(5.0, 1.5, 3.0)))


## An elevated hopper bin: square bin, pyramid bottom, four legs with braces, a chute.
static func hopper(b: KitMesh.Builder, t: Transform3D) -> void:
	var h: float = 6.0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.rod("paint:main", t * Vector3(sx * 2.0, 0.2, sz * 2.0), t * Vector3(sx * 1.8, h + 2.0, sz * 1.8), 0.2, 6)
			b.box("concrete", Vector3(0.9, 0.5, 0.9), t * x(Vector3(sx * 2.0, 0.25, sz * 2.0)), 0.05)
		b.rod("dark_steel", t * Vector3(sx * 1.95, 1.0, -1.95), t * Vector3(sx * 1.85, h * 0.7, 1.85), 0.06, 4)
	b.add("paint:accent", KitMesh.lathe(PackedVector3Array([Vector3(0.45, 0, 0), Vector3(3.2, 2.2, 1), Vector3(3.2, 5.4, 1), Vector3(3.35, 5.5, 1), Vector3(3.35, 5.7, 1), Vector3(0, 5.7, 0)]), 4), t * Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0, h - 1.0, 0)))
	b.box("dark_steel", Vector3(0.8, 1.2, 0.8), t * x(Vector3(0, h - 1.5, 0)), 0.04)
	b.decal("num_0%d" % (1 + b.rng.randi() % 6), Vector2(1.6, 1.6), t * x(Vector3(0, h + 3.2, 2.28)))


## A bucket-wheel reclaimer (AnvilReclaimer: crawlers, a machine house, a lattice boom out to the
## wheel of buckets, a counterweight and a mast), with the stays that hold the boom at `boom_pitch`.
static func bucket_wheel(b: KitMesh.Builder, t: Transform3D, boom_pitch: float) -> void:
	AnvilReclaimer.add(b, t, boom_pitch)
	var mast := Vector3(-1.5, 12.9, 0)
	var boom := Transform3D(Basis(Vector3.BACK, boom_pitch), AnvilReclaimer.HINGE)
	for side: float in [-0.5, 0.5]:
		b.rod("steel", t * (mast + Vector3(0, 0, side * 0.5)), t * (boom * Vector3(15.0, 0.75, side)), 0.045, 5)
		b.rod("steel", t * (mast + Vector3(0, 0, side * 0.5)), t * (boom * Vector3(8.8, 0.9, side)), 0.045, 5)


## Each pair of wheels runs along X. Keep both rails just below the
## walker's step height and inside the apron on the land side of the wall.
static func loader_running_gear(b: KitMesh.Builder, t: Transform3D) -> void:
	for z: float in [-3.4, 3.4]:
		b.box("steel", Vector3(40.0, 0.16, 0.2), t * x(Vector3(0, 0.08, z)), 0.02)
		b.box("dark_steel", Vector3(7.2, 0.54, 0.82), t * x(Vector3(0, 0.95, z)), 0.05)
		for axle: float in [-2.6, 2.6]:
			var hub := Vector3(axle, 0.48, z)
			b.rod("dark_steel", t * (hub - Vector3.BACK * 0.18), t * (hub + Vector3.BACK * 0.18), 0.32, 12)
			# A bearing plate on each side carries the axle up to the girder.
			for side: float in [-1.0, 1.0]:
				b.box("paint:accent", Vector3(0.50, 0.62, 0.10), t * x(hub + Vector3(0, 0.18, side * 0.24)), 0.035)
			b.rod("steel", t * (hub - Vector3.BACK * 0.32), t * (hub + Vector3.BACK * 0.32), 0.12, 8)


## A rail-mounted ship loader: a portal on two quay rails, a boom out over the canal with its
## belt, a telescopic chute down to the hold, a ladder and an operator's cab.
static func ship_loader(b: KitMesh.Builder, t: Transform3D, reach: float) -> void:
	# [anvil-old] The yard's landmark: a tall portal, the boom slung from a mast, a counterweight.
	var st: String = b.state
	var broken: bool = st == "broken"
	loader_running_gear(b, t)
	var ph: float = 15.0  # the portal's top
	for sz: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			b.rod("paint:accent", t * Vector3(sx * 2.6, 1.1, sz * 3.4), t * Vector3(sx * 1.9, ph, sz * 2.0), 0.42, 8)
		b.rod("paint:accent", t * Vector3(-2.3, ph * 0.5, sz * 2.7), t * Vector3(2.3, ph * 0.5, sz * 2.7), 0.2, 6)
		b.rod("dark_steel", t * Vector3(-2.2, ph * 0.5, sz * 2.7), t * Vector3(1.9, ph, sz * 2.0), 0.11, 5)
		b.rod("dark_steel", t * Vector3(2.2, ph * 0.5, sz * 2.7), t * Vector3(-1.9, ph, sz * 2.0), 0.11, 5)
	for sx3: float in [-1.0, 1.0]:
		b.rod("paint:accent", t * Vector3(sx3 * 2.25, ph * 0.5, -2.7), t * Vector3(sx3 * 2.25, ph * 0.5, 2.7), 0.2, 6)
	b.box("dark_steel", Vector3(6.6, 0.3, 7.4), t * x(Vector3(0, ph + 0.15, 0)), 0.05)
	b.box("paint:accent", Vector3(5.4, 3.4, 6.0), t * x(Vector3(0, ph + 2.0, 0.4)), 0.12)
	b.box("paint:#b5432a", Vector3(5.5, 0.6, 6.1), t * x(Vector3(0, ph + 3.0, 0.4)), 0.05)
	b.box("dark_steel", Vector3(5.8, 0.25, 6.4), t * x(Vector3(0, ph + 3.8, 0.4)), 0.05)
	b.box("glass", Vector3(4.6, 1.2, 0.06), t * x(Vector3(0, ph + 1.8, -2.63)), 0.01)
	# The boom: from the machine house out over the canal, dipping when its stay has parted.
	var a := Vector3(0, ph + 0.6, -2.6)
	var tilt: float = -0.16 if broken else 0.1
	var e: Vector3 = a + Vector3(0, sin(tilt), -cos(tilt)) * reach
	var up2: float = 1.9
	for sx2: float in [-1.0, 1.0]:
		var off := Vector3(sx2 * 1.0, 0, 0)
		b.rod("paint:accent", t * (a + off), t * (e + off), 0.2, 6)
		b.rod("paint:accent", t * (a + off + Vector3(0, up2, 0)), t * (e + off + Vector3(0, up2 * 0.6, 0)), 0.17, 6)
		var bays: int = ceili(reach / 1.9)
		for k: int in bays + 1:
			var f: float = float(k) / bays
			var low: Vector3 = a.lerp(e, f) + off
			var high: Vector3 = low + Vector3(0, lerpf(up2, up2 * 0.6, f), 0)
			b.rod("dark_steel", t * low, t * high, 0.07, 5)
			if sx2 < 0.0:
				b.rod("dark_steel", t * low, t * (low + Vector3(2.0, 0, 0)), 0.07, 5)
			if k < bays:
				b.rod("dark_steel", t * low, t * (a.lerp(e, float(k + 1) / bays) + off + Vector3(0, lerpf(up2, up2 * 0.6, float(k + 1) / bays), 0)), 0.06, 5)
	b.box("rubber", Vector3(1.4, 0.12, reach), t * Transform3D(Basis(Vector3.RIGHT, tilt), a.lerp(e, 0.5) + Vector3(0, 0.45, 0)), 0.02)
	b.box("hazard", Vector3(2.6, 1.5, 0.4), t * x(e + Vector3(0, 0.6, -0.1)), 0.04)
	# The telescopic chute down to the hold.
	var chute: Vector3 = e + Vector3(0, 0, 0.9)
	b.cyl("paint:#b5432a", 0.95, 2.6, t * x(chute - Vector3(0, 2.4, 0)), 0.06, 14)
	b.cyl("dark_steel", 0.75, 4.4, t * x(chute - Vector3(0, 6.2, 0)), 0.05, 14)
	if not broken:
		b.cyl("dark_steel", 0.58, 3.2, t * x(chute - Vector3(0, 9.0, 0)), 0.05, 14)
	# Mast, stays and the counterweight arm on the yard side.
	var mast := Vector3(0, ph + 12.0, 1.6)
	for sx4: float in [-1.0, 1.0]:
		b.rod("paint:accent", t * Vector3(sx4 * 2.2, ph + 3.8, -1.0), t * (mast + Vector3(sx4 * 0.4, 0, 0)), 0.26, 8)
		b.rod("paint:accent", t * Vector3(sx4 * 2.2, ph + 3.8, 3.2), t * (mast + Vector3(sx4 * 0.4, 0, 0)), 0.2, 8)
		b.rod("paint:accent", t * Vector3(sx4 * 0.9, ph + 1.2, 3.2), t * Vector3(sx4 * 0.9, ph + 2.0, 6.0), 0.2, 6)
		b.rod("steel", t * (mast + Vector3(sx4 * 0.4, 0, 0)), t * Vector3(sx4 * 0.9, ph + 2.4, 5.9), 0.08, 5)
		b.rod("steel", t * (mast + Vector3(sx4 * 0.4, 0, 0)), t * (a.lerp(e, 0.5) + Vector3(sx4 * 1.0, up2 * 0.8, 0)), 0.08, 5)
		if not broken:
			b.rod("steel", t * (mast + Vector3(sx4 * 0.4, 0, 0)), t * (e + Vector3(sx4 * 1.0, up2 * 0.6, 0.4)), 0.08, 5)
		elif sx4 > 0.0:
			b.rod("rubber", t * (mast + Vector3(0.4, 0, 0)), t * Vector3(1.6, ph + 4.2, -3.6), 0.07, 5)
	b.box("concrete", Vector3(3.4, 2.8, 2.6), t * x(Vector3(0, ph + 1.6, 6.0)), 0.1)
	b.box("hazard", Vector3(3.44, 0.5, 2.64), t * x(Vector3(0, ph + 2.6, 6.0)), 0.04)
	b.add("dark_steel", KitMesh.bevel_cylinder(0.7, 1.3, 0.05, 14), t * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), mast + Vector3(-0.65, 0, 0)))
	b.box("dark_steel", Vector3(0.62, ph - 1.4, 0.12), t * x(Vector3(1.5, ph * 0.5 + 0.3, 3.4)), 0.02)
	KitProps.ladder(b, t * x(Vector3(1.5, 1.18, 3.46)), ph - 1.2)
	b.box("dark_steel", Vector3(1.6, 0.16, 1.4), t * x(Vector3(1.5, ph - 0.05, 3.6)), 0.03)
	if not broken:
		b.lights.append({"pos": t * (e + Vector3(0, -1.5, 1.5)), "color": KitMat.GLOW["warm"], "range": 16.0, "energy": 1.8})
	if st == "restored":
		for sx5: float in [-1.0, 1.0]:
			b.add("trim:warm", KitMesh.bevel_box(Vector3(0.09, 0.09, reach - 0.6), 0.02), t * Transform3D(Basis(Vector3.RIGHT, tilt), a.lerp(e, 0.5) + Vector3(sx5 * 1.2, -0.1, 0)))
			AnvilKit.planting(b, Vector3(0.8, ph * 0.42, 0.8), t * x(Vector3(sx5 * 2.45, ph * 0.26, 3.05)))


static func _ore_dock(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, v: Var) -> Array[Callable]:
	var r: float = AnvilSites.eff(stage, restoration)
	var pw: bool = stage >= 2
	var st: String = AnvilKit.kit_state(stage)
	var pal: Dictionary = _pal(AnvilKit.FOUNDRY, v)
	var zc: float = -29.0  # canal centre line
	var cw: float = 11.0  # canal width between the walls
	var wet: bool = r > 0.45
	var steps: Array[Callable] = []
	steps.append(func() -> void:
		_ground(kit, root, stage, 666, Vector2(24, 20), Vector3(0, 0, 2))
		_mark(root, Vector3(-9.4, 0, -11.4), Vector3(-6.0, 27.0, -18.0))
		floor_node(root, stage, 675, pal, "QuayFloor", func(fb: KitMesh.Builder) -> void:
			fb.box("cinder", Vector3(84.0, 0.1, 8.6), x(Vector3(0.0, 0.0, -18.2)), 0.02)))
	# The canal: quay walls with copings and bollards, the bed (silt, or water when restored),
	# stairs down at both ends.
	steps.append(func() -> void:
		var b := _b(stage, 667 + v.seed_v, pal)
		var len_: float = 88.0
		for sz: float in [-1.0, 1.0]:
			var wz: float = zc + sz * (cw * 0.5 + 0.5)
			b.box("concrete", Vector3(len_, 1.6, 1.0), x(Vector3(0, 0.8, wz)), 0.04)
			b.box("concrete", Vector3(len_ + 0.2, 0.25, 1.4), x(Vector3(0, 1.72, wz)), 0.04)
			for k: int in 9:
				b.cyl("dark_steel", 0.26, 0.6, x(Vector3(-40.0 + k * 10.0, 1.85, wz + sz * 0.2)), 0.04, 10)
			if st == "restored":
				b.add("trim:warm", KitMesh.bevel_box(Vector3(len_ - 1.0, 0.04, 0.04), 0.01), x(Vector3(0, 1.7, wz - sz * 0.72)))
		var wy: float = 1.05 if wet else 0.35
		b.box("water", Vector3(len_, 0.1, cw + 0.2), x(Vector3(0, wy, zc)), 0.01)
		if not wet:
			# [anvil-bases2] The dry bed stands 0.4 m over the ground: a silt ramp at each open end,
			# so walking out of the canal is a slope and not a step.
			for ex: float in [-1.0, 1.0]:
				b.add("water", prism(PackedVector2Array([Vector2(0, -0.05), Vector2(3.2, -0.05), Vector2(0, wy + 0.05)]), cw), Transform3D(Basis(Vector3.UP, 0.0 if ex > 0.0 else PI), Vector3(ex * len_ * 0.5, 0, zc)))
		node(b, root, "Canal", pw))
	# Barges: stranded and listing on the silt when ruined, afloat when restored, one a garden.
	steps.append(func() -> void:
		var b := _b(stage, 668 + v.seed_v, pal)
		var bx: Array = [-24.0, 4.0, 26.0] if v.alt % 2 == 0 else [-16.0, 14.0]
		for k: int in bx.size():
			var fy: float = -0.2 if wet else 0.1
			var roll: float = 0.0 if wet else [0.12, -0.07, 0.04][k % 3]
			var key: String = "rusty" if st == "broken" and k % 2 == 0 else ("paint:#3d6b63" if k % 2 == 0 else "paint:#a8452a")
			# [anvil-bases2] Stranded barges lie hard against a quay wall: 0.8 m off the middle left
			# a strip between hull and wall that Lumi could not leave (48 points, the checks pass).
			var off: float = 0.8 if wet else 2.3
			barge(b, Transform3D(Basis(Vector3.RIGHT, roll) * Basis(Vector3.UP, 0.02 * (k - 1)), Vector3(bx[k], fy, zc + (off if k % 2 else -off))), st == "restored" and k == 1, key)
		node(b, root, "Barges", pw))
	# The ship loader on the south quay, hoppers along a conveyor, the bucket wheel on its pile.
	steps.append(func() -> void:
		var b := _b(stage, 669 + v.seed_v, pal)
		var lx: float = -6.0 if v.alt != 2 else 12.0
		ship_loader(b, x(Vector3(lx, 0, -19.0)), 11.0)
		for k: int in 3:
			hopper(b, x(Vector3(16.0 + k * 8.0, 0, -15.5)))
		AnvilKit.truss(b, Vector3(14.0, 0, -18.5), Vector3(40.0, 0, -18.5), 9.5)
		AnvilKit.truss(b, Vector3(lx + 3.0, 0, -16.0), Vector3(13.0, 0, -16.0), 6.5)
		bucket_wheel(b, Transform3D(Basis(Vector3.UP, deg_to_rad(-160.0 + v.alt * 8.0)), Vector3(-22.0, 0, 18.0)), deg_to_rad(-8.0))
		_clutter_spots(b, [Vector3(14, 0, 10), Vector3(-6, 0, 22), Vector3(22, 0, 20), Vector3(-30, 0, -8)], [Vector3(-13, 0, -10), Vector3(13, 0, 8)])
		if st == "restored":
			for k2: int in 3:
				# Seat each planter on the coping between bollards, clear of the rail.
				_planter_line(b, x(Vector3(-35.0 + k2 * 10.0, 1.845, zc + cw * 0.5 + 0.5)), 4.0)
		node(b, root, "Dock", pw))
	# Ore stockpiles: long ridges under the reclaimer and by the hoppers.
	steps.append(func() -> void:
		var sb := Batch.new()
		var left: float = 1.0 - clampf(r * 0.9, 0.0, 0.7)
		for k: int in 4:
			var p := Vector3(-34.0 + k * 6.5, -0.3, 22.0 + (k % 2) * 1.5)
			sb.add(AnvilProps.slag_mesh(670 + k), Transform3D(Basis(Vector3.UP, 0.1 * k) * Basis.from_scale(Vector3(5.5, 4.2 * left, 6.0)), p), kit.mat("ore") if k % 2 == 0 else kit.mat("rust_heap"))
		for k2: int in 2:
			sb.add(AnvilProps.slag_mesh(680 + k2), Transform3D(Basis(Vector3.UP, 1.4) * Basis.from_scale(Vector3(4.0, 3.0 * left, 5.0)), Vector3(28.0 + k2 * 7.0, -0.3, 2.0)), kit.mat("rust_heap"))
		sb.flush(root)
		AnvilKit.building(root, "machine_housing", stage, 671, pal, Vector3(34, 0, 18), -100.0, 1.1)
		AnvilKit.building(root, "module_small", stage, 672, _pal(AnvilKit.HABITAT, v), Vector3(-34, 0, -8), 80.0, 1.05)
		if stage >= 3:
			AnvilKit.building(root, "dome", stage, 673, _pal(AnvilKit.HABITAT, v), Vector3(10, 0, 32), 180.0, 1.0)
		if stage >= 4:
			AnvilSites.turbine(root, stage, Vector3(38, 0, -40), 1.5, 7))
	steps.append_array(_dressing(kit, root, stage, r, 66))
	return steps


# === [anvil-looks] Bases 11 to 20: designs of their own ========================================

## Where the base's landmark stands (site-local: `pos` on open ground beside it, `top` its
## crown), read by HubPurpose like the landmark sites' own.
static func _mark(root: Node3D, pos: Vector3, top: Vector3) -> void:
	root.set_meta("landmark", {"pos": pos, "top": top})


## The habitat pieces every base grows as it levels: a crew module from the start, a dome at
## stage 3, a greenhouse and a wind turbine at stage 4. at = [module, dome, greenhouse, turbine],
## each [Vector3, yaw_deg].
static func _growth(root: Node3D, stage: int, v: Var, seed_v: int, at: Array, module: String = "module_medium") -> void:
	var hab: Dictionary = _pal(AnvilKit.HABITAT, v)
	AnvilKit.building(root, module, stage, seed_v, hab, at[0][0], float(at[0][1]), 1.08)
	if stage >= 3:
		AnvilKit.building(root, "dome", stage, seed_v + 1, hab, at[1][0], float(at[1][1]), 1.0)
	if stage >= 4:
		AnvilKit.building(root, "greenhouse", stage, seed_v + 2, hab, at[2][0], float(at[2][1]), 0.95)
		AnvilSites.turbine(root, stage, at[3][0], 1.6, seed_v % 7)


static func _steps_head(kit: AnvilEnv, root: Node3D, stage: int, seed_v: int, mark_pos: Vector3, mark_top: Vector3) -> Callable:
	return func() -> void:
		_ground(kit, root, stage, seed_v, Vector2(24, 20), Vector3(0, 0, 1))
		_mark(root, mark_pos, mark_top)


# --- switchback_yard ---------------------------------------------------------------------------

## A semaphore signal: a post with a ladder rung or two, the arm (level = stop, raised = clear),
## its lamp.
static func semaphore(b: KitMesh.Builder, p: Vector3, h: float, yaw: float, clear: bool) -> void:
	var broken: bool = b.state == "broken"
	var t := Transform3D(Basis(Vector3.UP, yaw), p)
	b.box("concrete", Vector3(0.7, 0.4, 0.7), t * x(Vector3(0, 0.2, 0)), 0.05)
	b.rod("paint:main", p + Vector3(0, 0.3, 0), p + Vector3(0, h, 0), 0.11, 8)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.16, 0, 1), Vector3(0.03, 0.5, 0), Vector3(0, 0.5, 0)]), 6), t * x(Vector3(0, h, 0)))
	var ang: float = (-70.0 if broken else (38.0 if clear else 0.0))
	var arm: Transform3D = t * x(Vector3(0, h - 0.7, 0.14), Vector3(0, 0, ang))
	b.box("paint:accent" if not broken else "rusty", Vector3(1.7, 0.3, 0.05), arm * x(Vector3(0.75, 0, 0)), 0.01)
	b.box("paint:#e8e0cc", Vector3(0.22, 0.31, 0.055), arm * x(Vector3(1.2, 0, 0)), 0.01)
	b.box("dark_steel", Vector3(0.3, 0.42, 0.22), t * x(Vector3(-0.3, h - 0.75, 0.14)), 0.03)
	b.add("trim:red" if not clear and not broken else ("trim:green" if not broken else "dark_steel"), KitMesh.bevel_cylinder(0.09, 0.06, 0.01, 8), t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.3, h - 0.75, 0.27)))


## The signal box: a brick base, a glazed cabin on top under a hipped roof, outside stairs.
static func signal_box(b: KitMesh.Builder, t: Transform3D) -> void:
	var st: String = b.state
	var broken: bool = st == "broken"
	brick_block(b, t, Vector3(6.4, 4.4, 4.4), {"roof": "flat", "roof_key": "concrete", "door": -1.9, "win_n": 3, "win_rows": [2.6], "win": Vector2(0.9, 1.2), "back_windows": false})
	var cy: float = 4.4
	b.box("paint:main", Vector3(7.2, 0.9, 5.2), t * x(Vector3(0, cy + 0.45, 0)), 0.05)
	b.box("paint:main", Vector3(7.2, 0.35, 5.2), t * x(Vector3(0, cy + 2.5, 0)), 0.05)
	b.box("paint:accent", Vector3(7.3, 0.14, 5.3), t * x(Vector3(0, cy + 0.92, 0)), 0.03)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box("paint:main", Vector3(0.3, 1.5, 0.3), t * x(Vector3(sx * 3.45, cy + 1.65, sz * 2.45)), 0.03)
	for k: int in 5:
		var mx: float = -2.3 + k * 1.15
		for sz2: float in [-1.0, 1.0]:
			b.box("paint:main", Vector3(0.1, 1.4, 0.1), t * x(Vector3(mx, cy + 1.6, sz2 * 2.52)), 0.01)
	if not broken:
		for sz3: float in [-1.0, 1.0]:
			b.box("glass", Vector3(6.7, 1.35, 0.05), t * x(Vector3(0, cy + 1.62, sz3 * 2.5)), 0.01)
		for sx2: float in [-1.0, 1.0]:
			b.box("glass", Vector3(0.05, 1.35, 4.7), t * x(Vector3(sx2 * 3.5, cy + 1.62, 0)), 0.01)
	else:
		for k2: int in 4:
			b.box("rusty", Vector3(1.5, 0.22, 0.05), t * x(Vector3(-2.4 + k2 * 1.6, cy + 1.4 + (k2 % 2) * 0.4, 2.55), Vector3(0, 0, b.rng.randf_range(-14, 14))), 0.01)
	# Hipped roof (a four-sided lathe stretched to the cabin's plan), a stove pipe.
	var roof := PackedVector3Array([Vector3(5.7, 0.0, 1), Vector3(5.7, 0.12, 1), Vector3(0.5, 1.9, 0), Vector3(0, 1.9, 0)])
	b.add("slate", KitMesh.lathe(roof, 4), t * Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 0.74)) * Basis(Vector3.UP, PI * 0.25), Vector3(0, cy + 2.66, 0)))
	b.cyl("dark_steel", 0.14, 1.6, t * x(Vector3(2.0, cy + 3.2, -1.0)), 0.02, 8)
	# Outside stairs up the east end to a landing.
	KitProps.stairs(b, t * x(Vector3(4.3, 0, -2.2)), cy + 0.4, 4.2, 1.0, "paint:rail", st)
	b.box("dark_steel", Vector3(1.3, 0.1, 1.2), t * x(Vector3(4.25, cy + 0.38, 2.6)), 0.02)
	if st == "restored":
		b.add("trim:warm", KitMesh.bevel_box(Vector3(7.0, 0.05, 0.05), 0.01), t * x(Vector3(0, cy + 2.3, 2.63)))
		for k3: int in 3:
			var wb: Transform3D = t * x(Vector3(-2.2 + k3 * 2.2, cy + 0.98, 2.72))
			b.box("paint:accent", Vector3(1.3, 0.24, 0.3), wb, 0.03)
			for f: int in 3:
				KitProps.bush(b, wb * x(Vector3(-0.4 + f * 0.4, 0.12, 0)), 0.18)


static func _switchback_yard(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, v: Var) -> Array[Callable]:
	var r: float = AnvilSites.eff(stage, restoration)
	var pw: bool = stage >= 2
	var st: String = AnvilKit.kit_state(stage)
	var pal: Dictionary = _pal(AnvilKit.FOUNDRY, v)
	# The three legs of the climb: [x0, y0, x1, y1, z] (x0 < x1 in every leg).
	# [anvil-bases2] The bank stands half as high again (5.5, 10.5 and 15 m).
	var h1: float = 5.5
	var h2: float = 10.5
	var h3: float = 15.0
	var legs: Array = [[-34.0, 0.0, 28.0, h1, -19.5], [-28.0, h2, 28.0, h1, -24.5], [-28.0, h2, 26.0, h3, -29.5]]
	var steps: Array[Callable] = [_steps_head(kit, root, stage, 1111, Vector3(14.6, 0, -7.6), Vector3(22.0, 12.0, -10.0))]
	steps.append(func() -> void:
		floor_node(root, stage, 1110, pal, "Ballast", func(fb: KitMesh.Builder) -> void:
			fb.box("cinder", Vector3(70.0, 0.1, 4.6), x(Vector3(-2.0, 0.0, -14.6)), 0.02)
			fb.box("cinder", Vector3(31.0, 0.1, 11.0), x(Vector3(28.5, 0.0, 19.2)), 0.02)
			fb.box("cinder", Vector3(13.0, 0.1, 9.0), x(Vector3(-37.0, 0.0, -8.0), Vector3(0, 30, 0)), 0.02)))
	# The bank: three inclined brick legs, a flat reversing stub at each turn.
	steps.append(func() -> void:
		var b := _b(stage, 1112, pal)
		for lg: Array in legs:
			var x0: float = lg[0]
			var x1: float = lg[2]
			var y0: float = lg[1]
			var y1: float = lg[3]
			var wall := PackedVector2Array([Vector2(x0, -0.3), Vector2(x1, -0.3), Vector2(x1, y1), Vector2(x0, y0)])
			if y0 < 0.05:
				wall = PackedVector2Array([Vector2(x0, -0.3), Vector2(x1, -0.3), Vector2(x1, y1)])
			b.add("brick", prism(wall, 5.0), x(Vector3(0, 0, float(lg[4]))))
			var bed := PackedVector2Array([Vector2(x0, y0 - 0.05), Vector2(x1, y1 - 0.05), Vector2(x1, y1 + 0.14), Vector2(x0, y0 + 0.14)])
			b.add("concrete", prism(bed, 4.4), x(Vector3(0, 0, float(lg[4]))))
			AnvilKit.track(b, Vector3(x0, y0 + 0.14, float(lg[4])), Vector3(x1, y1 + 0.14, float(lg[4])))
		# East stub (legs 1 and 2 meet at 3 m), west stub (legs 2 and 3 at 6 m), the top landing.
		var stubs: Array = [[Vector3(34.0, 0, -22.0), Vector3(12.0, h1, 10.0)], [Vector3(-33.0, 0, -27.0), Vector3(10.0, h2, 10.0)], [Vector3(31.0, 0, -29.5), Vector3(10.0, h3, 5.0)]]
		for sb: Array in stubs:
			var sp: Vector3 = sb[0]
			var ss: Vector3 = sb[1]
			b.box("brick", Vector3(ss.x, ss.y + 0.3, ss.z), x(sp + Vector3(0, ss.y * 0.5 - 0.15, 0)), 0.04)
			b.box("concrete", Vector3(ss.x + 0.3, 0.2, ss.z + 0.3), x(sp + Vector3(0, ss.y + 0.05, 0)), 0.04)
		AnvilKit.track(b, Vector3(28, h1 + 0.16, -19.5), Vector3(35, h1 + 0.16, -22.0))
		AnvilKit.track(b, Vector3(28, h1 + 0.16, -24.5), Vector3(35, h1 + 0.16, -22.0))
		AnvilKit.track(b, Vector3(35, h1 + 0.16, -22.0), Vector3(39, h1 + 0.16, -22.0))
		AnvilKit.track(b, Vector3(-34, h2 + 0.16, -27.0), Vector3(-28, h2 + 0.16, -24.5))
		AnvilKit.track(b, Vector3(-34, h2 + 0.16, -27.0), Vector3(-28, h2 + 0.16, -29.5))
		AnvilKit.track(b, Vector3(-37.2, h2 + 0.16, -27.0), Vector3(-34, h2 + 0.16, -27.0))
		AnvilKit.track(b, Vector3(26, h3 + 0.16, -29.5), Vector3(35, h3 + 0.16, -29.5))
		AnvilKit.track(b, Vector3(-44, 0, -13.0), Vector3(-34, 0.1, -19.5))
		for bf: Vector3 in [Vector3(39.4, h1 + 0.7, -22.0), Vector3(-37.6, h2 + 0.7, -27.0), Vector3(35.4, h3 + 0.7, -29.5)]:
			b.box("hazard", Vector3(0.6, 1.0, 2.2), x(bf), 0.05)
		# Brick piers buttress the long first leg.
		for k: int in 6:
			var px: float = -20.0 + k * 9.0
			var ph: float = h1 * (px + 34.0) / 62.0
			b.box("brick", Vector3(1.0, ph + 0.2, 0.7), x(Vector3(px, ph * 0.5 - 0.1, -16.8)), 0.03)
			b.box("concrete", Vector3(1.2, 0.18, 0.9), x(Vector3(px, ph + 0.05, -16.8)), 0.03)
		node(b, root, "Switchback", pw))
	# Wagons strung up the climb, the shunter on the east stub, one wagon over the edge when ruined.
	steps.append(func() -> void:
		var b := _b(stage, 1113, pal)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1113
		var places: Array = [[0, 0.28], [0, 0.43], [0, 0.72], [1, 0.3], [1, 0.47], [1, 0.64], [2, 0.38], [2, 0.55], [2, 0.86]]
		for k: int in places.size():
			var lg: Array = legs[int(places[k][0])]
			var f: float = places[k][1]
			if st == "broken" and k == 4:
				wagon(b, Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 1.35), Vector3(-24.0, 1.5, -14.4)), false, false, "rusty")
				continue
			var p := Vector3(lerpf(lg[0], lg[2], f), lerpf(lg[1], lg[3], f) + 0.34, float(lg[4]))
			var pitch: float = atan((float(lg[3]) - float(lg[1])) / (float(lg[2]) - float(lg[0])))
			var key: String = "rusty" if st == "broken" and rng.randf() < 0.55 else ("paint:accent" if k % 2 == 0 else "paint:main")
			wagon(b, Transform3D(Basis(Vector3.BACK, pitch), p), rng.randf() < 0.6, false, key)
		shunter(b, x(Vector3(34.5, h1 + 0.36, -22.0), Vector3(0, 0, -5 if st == "broken" else 0)))
		node(b, root, "Wagons", pw))
	# The signal box at the foot of the bank, semaphores at each turn, two short sidings.
	steps.append(func() -> void:
		var b := _b(stage, 1114, pal)
		signal_box(b, Transform3D(Basis.from_scale(Vector3.ONE * 1.4), Vector3(22.0, 0, -10.0)))
		semaphore(b, Vector3(30.5, h1 + 0.2, -17.6), 6.5, 0.0, false)
		semaphore(b, Vector3(-30.0, h2 + 0.2, -22.6), 6.5, PI, true)
		semaphore(b, Vector3(27.0, h3 + 0.2, -31.6), 6.0, 0.0, false)
		semaphore(b, Vector3(-36.0, 0, -12.0), 7.5, PI, true)
		water_tower(b, Vector3(-37.0, 0, -4.0), 13.0)
		for k: int in 2:
			var tz: float = 17.0 + k * 4.5
			AnvilKit.track(b, Vector3(15.0 + k * 3.0, 0, tz), Vector3(41.0, 0, tz))
			b.box("hazard", Vector3(0.6, 1.0, 2.2), x(Vector3(41.5, 0.5, tz)), 0.05)
		wagon(b, x(Vector3(24.0, 0.2, 17.0)), true, false, "paint:main" if st != "broken" else "rusty")
		wagon(b, x(Vector3(33.4, 0.2, 17.0)), false, st == "broken", "paint:accent")
		wagon(b, x(Vector3(30.0, 0.2, 21.5)), true, false, "paint:accent" if st != "broken" else "rusty")
		_clutter_spots(b, [Vector3(-14, 0, 14), Vector3(-6, 0, 22), Vector3(8, 0, 24), Vector3(-22, 0, -8)], [Vector3(12.5, 0, -12.5), Vector3(-14, 0, 10)])
		if st == "restored":
			_planter_line(b, x(Vector3(-10, 0, -15.6)), 4.0)
			_planter_line(b, x(Vector3(2, 0, -15.6)), 4.0)
			for k2: int in 4:
				_wall_garden(b, x(Vector3(-4.0 + k2 * 8.0, 0.0, -16.95)), 3.0, 2.0 + k2 * 0.7)
		node(b, root, "Depot", pw))
	steps.append(func() -> void:
		_growth(root, stage, v, 1115, [[Vector3(-29, 0, 10), 70.0], [Vector3(-8, 0, 32), 180.0], [Vector3(-30, 0, 26), 130.0], [Vector3(40, 0, 2), 0.0]]))
	steps.append_array(_dressing(kit, root, stage, r, 111))
	return steps


# --- roundhouse_end ----------------------------------------------------------------------------

static func _roundhouse_end(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, v: Var) -> Array[Callable]:
	var r: float = AnvilSites.eff(stage, restoration)
	var pw: bool = stage >= 2
	var st: String = AnvilKit.kit_state(stage)
	var pal: Dictionary = _pal(AnvilKit.FOUNDRY, v)
	var tc := Vector3(0, 0, -22.5)
	var face: float = PI * 0.5
	var steps: Array[Callable] = [_steps_head(kit, root, stage, 1811, Vector3(10.5, 0, -13.5), Vector3(0, 12.5, -38.0))]
	# The roundhouse: eight stalls in an arc behind the turntable, the yard's whole north side.
	steps.append(func() -> void:
		var b := _b(stage, 1812, pal)
		turntable_roundhouse(b, tc, face, 8, 11.5, 22.5, true, 8.6)
		var bt := Transform3D(Basis(Vector3.UP, face + 0.5), tc)
		shunter(b, bt * x(Vector3(0.5, 1.02, 0), Vector3(0, 0, -4 if st == "broken" else 0)))
		node(b, root, "Roundhouse", pw))
	# The end of the line: one track in from the east to the pit, a stub to the buffer under the
	# water tower.
	steps.append(func() -> void:
		var b := _b(stage, 1813, pal)
		var edge: Vector3 = tc + Vector3(cos(0.35), 0, sin(0.35)) * 9.0
		AnvilKit.track(b, Vector3(44, 0, -8.0), edge)
		AnvilKit.track(b, Vector3(38, 0, -9.0), Vector3(33.0, 0, 14.0))
		b.box("hazard", Vector3(2.2, 1.0, 0.6), x(Vector3(32.9, 0.5, 14.6), Vector3(0, -12, 0)), 0.05)
		b.box("dark_steel", Vector3(2.6, 1.3, 0.3), x(Vector3(32.8, 0.65, 15.0), Vector3(0, -12, 0)), 0.04)
		water_tower(b, Vector3(25.0, 0, 9.0), 16.0)
		# [anvil-bases2] The coaling tower over the stub, the engines' ash road and stored wagons
		# on a fan of tracks west of the pit.
		sand_tower(b, x(Vector3(-27.0, 0, -8.5), Vector3(0, 90, 0)), 15.0)
		var fan: Array = [[188.0, Vector3(-44.0, 0, -27.0)], [166.0, Vector3(-43.0, 0, -9.0)]]
		for fi: int in fan.size():
			var fa: float = deg_to_rad(float(fan[fi][0]))
			var f0: Vector3 = tc + Vector3(cos(fa), 0, sin(fa)) * 9.0
			var f1: Vector3 = fan[fi][1]
			AnvilKit.track(b, f0, f1)
			var fd: Vector3 = (f1 - f0).normalized()
			var fy2: float = rad_to_deg(atan2(-fd.z, fd.x))
			for wq: int in 2:
				if fi == 1 and wq == 1:
					continue
				wagon(b, x(f0.lerp(f1, 0.42 + wq * 0.3) + Vector3(0, 0.2, 0), Vector3(0, fy2, 0)), wq == 0, st == "broken" and fi == 0 and wq == 1, "rusty" if st == "broken" and wq == 0 else ("paint:accent" if (fi + wq) % 2 == 0 else "paint:main"))
		var yaw: float = rad_to_deg(atan2(5.0, 23.0)) + 90.0
		wagon(b, x(Vector3(35.6, 0.2, 2.0), Vector3(0, yaw, 0)), true, st == "broken", "rusty" if st == "broken" else "paint:accent")
		# Coal stage: a low brick bunker with a heap, by the stub.
		b.box("brick", Vector3(7.0, 1.6, 0.5), x(Vector3(40.0, 0.8, 16.0)), 0.03)
		b.box("brick", Vector3(0.5, 1.6, 5.0), x(Vector3(43.3, 0.8, 18.5)), 0.03)
		b.add("rubber", KitMesh.pebble(2), Transform3D(Basis.from_scale(Vector3(3.2, 1.3, 2.2)), Vector3(40.0, 0.0, 18.6)))
		semaphore(b, Vector3(41.0, 0, -5.0), 6.5, PI * 0.5, st != "broken")
		_clutter_spots(b, [Vector3(-16, 0, 12), Vector3(-6, 0, 22), Vector3(12, 0, 22), Vector3(18, 0, -6)], [Vector3(-12.5, 0, -11), Vector3(13, 0, 9)])
		if st == "restored":
			_planter_line(b, x(Vector3(-17, 0, -13.2), Vector3(0, 24, 0)), 3.6)
			_planter_line(b, x(Vector3(17, 0, -13.2), Vector3(0, -24, 0)), 3.6)
		node(b, root, "LineEnd", pw))
	steps.append(func() -> void:
		_growth(root, stage, v, 1815, [[Vector3(-30, 0, 9), 80.0], [Vector3(-12, 0, 32), 170.0], [Vector3(10, 0, 33), 190.0], [Vector3(-41, 0, 20), 0.0]]))
	steps.append(func() -> void:
		floor_node(root, stage, 1816, pal, "AshRoad", func(fb: KitMesh.Builder) -> void:
			fb.add("cinder", ring(8.9, 11.2, 0.0, 0.1, 40), x(tc))
			fb.box("cinder", Vector3(36.0, 0.1, 9.0), x(Vector3(-27.0, 0.0, -17.0), Vector3(0, -14, 0)), 0.02)
			fb.box("cinder", Vector3(30.0, 0.1, 5.0), x(Vector3(27.0, 0.0, -11.0), Vector3(0, 23, 0)), 0.02)
			fb.box("cinder", Vector3(8.0, 0.1, 26.0), x(Vector3(35.0, 0.0, 4.0), Vector3(0, -12, 0)), 0.02)))
	steps.append_array(_dressing(kit, root, stage, r, 181))
	return steps


# --- raincatch ---------------------------------------------------------------------------------

## A rain funnel: a wide sheet-metal bowl on one stem with three struts and a down pipe.
## mode 0 whole, 1 a bite out of the bowl, 2 toppled on its rim (ruined only).
static func rain_funnel(b: KitMesh.Builder, c: Vector3, h: float, rr: float, mode: int, yaw: float = 0.0) -> void:
	var restored: bool = b.state == "restored"
	var r0: float = maxf(0.6, rr * 0.11)
	var neck: float = h - rr * 1.0
	var outer := PackedVector3Array([Vector3(r0 * 1.7, 0.5, 1), Vector3(r0, 1.4, 0), Vector3(r0, neck, 0)])
	var inner := PackedVector3Array()
	for k: int in range(1, 8):
		var f: float = k / 7.0
		var rad: float = r0 + (rr - r0) * pow(f, 1.45)
		var y: float = neck + (h - neck) * f
		outer.append(Vector3(rad, y, 1.0 if k == 7 else 0.0))
		if k >= 2:
			inner.append(Vector3(rad - 0.22, y + 0.1 * (1.0 - f), 1.0 if k == 7 else 0.0))
	inner.reverse()
	var prof := PackedVector3Array(outer)
	prof.append_array(inner)
	prof.append(Vector3(0, inner[inner.size() - 1].y - 0.15, 0))
	var t := Transform3D(Basis(Vector3.UP, yaw), c)
	if mode == 2:
		t = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, PI * 0.5 - asin(clampf(rr * 0.92 / h, 0.0, 1.0))), c + Vector3(0, 0.5, 0))
		b.add("rusty", KitMesh.lathe(prof, 28), t)
		b.box("concrete", Vector3(2.6, 0.8, 2.6), x(c + Vector3(0, 0.3, 0), Vector3(6, yaw, 9)), 0.08)
		return
	b.box("concrete", Vector3(r0 * 4.4, 0.6, r0 * 4.4), t * x(Vector3(0, 0.3, 0)), 0.08)
	b.add("paint:main", KitMesh.lathe(prof, 32, 290.0 if mode == 1 else 360.0), t)
	b.add("paint:accent", ring(rr - 0.02, rr + 0.12, h - 0.5, h - 0.05, 32, 290.0 if mode == 1 else 360.0), t)
	for k2: int in 3:
		var a: float = TAU * k2 / 3.0 + 0.5
		var d := Vector3(cos(a), 0, sin(a))
		b.rod("dark_steel", t * (d * rr * 0.55 + Vector3(0, 0.3, 0)), t * (d * r0 + Vector3(0, h * 0.5, 0)), 0.16, 6)
		b.box("concrete", Vector3(1.0, 0.5, 1.0), t * x(d * rr * 0.55 + Vector3(0, 0.25, 0)), 0.05)
		# Ribs under the bowl.
		b.rod("dark_steel", t * (d * r0 + Vector3(0, neck, 0)), t * (d * (rr * 0.72) + Vector3(0, neck + (h - neck) * 0.6, 0)), 0.1, 5)
	b.rod("paint:pipe", t * Vector3(r0 + 0.25, neck - 0.3, 0), t * Vector3(r0 + 0.25, 0.9, 0), 0.2, 8)
	KitProps.ladder(b, t * x(Vector3(0, 0.6, r0 + 0.05)), neck - 0.8)
	if restored:
		# A planter round the foot, a warm line under the rim.
		for k3: int in 3:
			var a3: float = TAU * k3 / 3.0 + 0.5 + PI / 3.0
			KitProps.planter(b, t * Transform3D(Basis(Vector3.UP, -a3 + PI * 0.5), Vector3(cos(a3), 0, sin(a3)) * (r0 * 2.2 + 1.0)), 2.2, "restored")
		b.add("trim:warm", ring(rr + 0.12, rr + 0.2, h - 0.2, h - 0.12, 32), t)


## A bank of n open settling basins in a row along local x, a weir between each, a catwalk
## along the back; full when `wet`.
static func settling_bank(b: KitMesh.Builder, t: Transform3D, n: int, wet: bool) -> void:
	var st: String = b.state
	var w: float = 8.4
	var d: float = 6.4
	var x0: float = -n * w * 0.5
	for k: int in n:
		var cx: float = x0 + (k + 0.5) * w
		var wall_h: float = 1.5 - k * 0.2
		for sz: float in [-1.0, 1.0]:
			b.box("concrete", Vector3(w, wall_h, 0.45), t * x(Vector3(cx, wall_h * 0.5, sz * d * 0.5)), 0.04)
		b.box("concrete", Vector3(0.45, wall_h, d), t * x(Vector3(cx - w * 0.5 + 0.22, wall_h * 0.5, 0)), 0.04)
		if k == n - 1:
			b.box("concrete", Vector3(0.45, wall_h, d), t * x(Vector3(cx + w * 0.5 - 0.22, wall_h * 0.5, 0)), 0.04)
		else:
			b.box("dark_steel", Vector3(0.2, 0.5, 1.6), t * x(Vector3(cx + w * 0.5, wall_h - 0.2, 0)), 0.02)
		b.box("water", Vector3(w - 0.6, 0.08, d - 0.5), t * x(Vector3(cx, (wall_h - 0.35) if wet else 0.14, 0)), 0.01)
		if st == "restored":
			KitProps.planter(b, t * x(Vector3(cx, wall_h, d * 0.5)), 3.0, "restored")
	# Catwalk on posts along the back wall, a feed pipe along the front.
	b.box("dark_steel", Vector3(n * w, 0.08, 1.0), t * x(Vector3(0, 1.75, -d * 0.5 - 0.6)), 0.02)
	for k2: int in n + 1:
		b.rod("dark_steel", t * Vector3(x0 + k2 * w, 0.0, -d * 0.5 - 0.6), t * Vector3(x0 + k2 * w, 1.72, -d * 0.5 - 0.6), 0.07, 6)
	KitProps.railing(b, t, Vector3(x0, 1.8, -d * 0.5 - 1.05), Vector3(-x0, 1.8, -d * 0.5 - 1.05), 0.95, "paint:rail", st)
	if st == "restored":
		b.add("trim:warm", KitMesh.bevel_box(Vector3(n * w - 1.0, 0.04, 0.04), 0.01), t * x(Vector3(0, 1.66, -d * 0.5 - 0.1)))


static func _raincatch(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, v: Var) -> Array[Callable]:
	var r: float = AnvilSites.eff(stage, restoration)
	var pw: bool = stage >= 2
	var st: String = AnvilKit.kit_state(stage)
	var pal: Dictionary = _pal(AnvilKit.FOUNDRY, v)
	pal["main"] = "#59646a"  # weathered galvanised sheet
	var wet: bool = r > 0.45
	var steps: Array[Callable] = [_steps_head(kit, root, stage, 1211, Vector3(4.0, 0, -17.0), Vector3(4.0, 27.0, -29.0))]
	steps.append(func() -> void:
		var b := _b(stage, 1212, pal)
		rain_funnel(b, Vector3(4, 0, -29), 27.0, 12.5, 0, 0.4)
		rain_funnel(b, Vector3(-20, 0, -22), 19.0, 8.4, 1 if st == "broken" else 0, 2.2)
		rain_funnel(b, Vector3(27, 0, -17), 15.0, 7.0, 0, 1.1)
		rain_funnel(b, Vector3(-34, 0, 2), 12.0, 5.6, 2 if st == "broken" else 0, 2.6)
		node(b, root, "Funnels", pw))
	# [anvil-bases2] The round cistern the west funnels drain to: a brimming disc from the air.
	steps.append(func() -> void:
		var b := _b(stage, 1216, pal)
		var cs := Vector3(-22.0, 0, 9.0)
		b.add("concrete", ring(6.0, 6.6, 0.0, 1.5, 32), x(cs))
		b.add("paint:accent", ring(5.9, 6.7, 1.5, 1.68, 32), x(cs))
		b.add("water", KitMesh.bevel_cylinder(6.05, 0.08, 0.01, 32), x(cs + Vector3(0, 1.15 if wet else 0.2, 0)))
		for k: int in 8:
			var a: float = TAU * k / 8.0
			b.box("concrete", Vector3(0.7, 1.7, 0.9), Transform3D(Basis(Vector3.UP, -a), cs + Vector3(cos(a), 0, sin(a)) * 6.75 + Vector3(0, 0.85, 0)), 0.05)
		KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(-32.4, 1.1, 2.9), Vector3(-29.5, 1.1, 5.5), Vector3(-27.9, 1.9, 7.2)]), 0.4)
		KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(-19.4, 1.1, -20.3), Vector3(-19.0, 1.1, -4.0), Vector3(-20.3, 1.9, 2.7)]), 0.4)
		if st == "restored":
			b.add("trim:warm", ring(6.7, 6.76, 1.5, 1.56, 32), x(cs))
		node(b, root, "Cistern", pw))
	# The basins the funnels drain to, the valve house, the pipes between.
	steps.append(func() -> void:
		var b := _b(stage, 1213, pal)
		settling_bank(b, x(Vector3(30, 0, 11), Vector3(0, 90, 0)), 4, wet)
		var vh := Vector3(-9, 0, -18)
		brick_block(b, x(vh), Vector3(6.0, 4.0, 4.6), {"roof": "gable", "roof_key": "slate", "door": 1.4, "win_n": 2, "win_rows": [2.4], "win": Vector2(1.0, 1.3), "roof_hole": true})
		b.add("paint:accent", ring(0.62, 0.74, 0.0, 0.08, 14), x(vh + Vector3(-1.4, 1.5, 2.5), Vector3(90, 0, 0)))
		b.rod("dark_steel", vh + Vector3(-1.4, 1.5, 2.3), vh + Vector3(-1.4, 1.5, 2.62), 0.06, 6)
		KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(-13.6, 1.1, -22), Vector3(-13.0, 1.1, -19.0), Vector3(-12.0, 1.1, -18.5)]), 0.4)
		KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(-6, 1.1, -19.0), Vector3(-1.0, 1.1, -24.0), Vector3(2.6, 1.1, -28.2)]), 0.4)
		KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(5.6, 1.1, -28.4), Vector3(18.0, 1.1, -24.0), Vector3(30.5, 1.1, -9.0), Vector3(30.5, 1.1, -6.2)]), 0.5)
		KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(27.6, 1.1, -16.2), Vector3(29.6, 1.1, -11.0)]), 0.35)
		# Rain butts in a row by the west funnel.
		for k: int in 3:
			KitProps.tank(b, x(Vector3(-36.0 + k * 3.4, 0, 16.0 + k * 1.2)), 1.3, 3.2, "paint:accent" if k != 1 else "paint:main", st)
		_clutter_spots(b, [Vector3(-13, 0, 17), Vector3(10, 0, 22), Vector3(-24, 0, -8), Vector3(-6, 0, 24)], [Vector3(-12, 0, 9), Vector3(13, 0, -9)])
		if st == "restored":
			_wall_garden(b, x(vh + Vector3(-1.3, 0.5, 2.35)), 2.2, 2.6)
			_planter_line(b, x(Vector3(16, 0, -14), Vector3(0, -40, 0)), 3.6)
		node(b, root, "Basins", pw))
	steps.append(func() -> void:
		_growth(root, stage, v, 1215, [[Vector3(-28, 0, 26), 50.0], [Vector3(-10, 0, 33), 160.0], [Vector3(10, 0, 33), 190.0], [Vector3(-40, 0, -12), 0.0]], "module_small"))
	steps.append_array(_dressing(kit, root, stage, r, 121))
	return steps


# --- pipe_orchard ------------------------------------------------------------------------------

## A standpipe grown like a tree: a flanged trunk, three or four branch pipes with an elbow up
## to a capped end. Snapped to a stump with the trunk on the ground when `fallen`. Restored:
## each branch carries a crown of leaves.
static func pipe_tree(b: KitMesh.Builder, c: Vector3, h: float, rng: RandomNumberGenerator, fallen: bool) -> void:
	var st: String = b.state
	var key: String = "rusty" if st == "broken" and rng.randf() < 0.6 else "paint:main"
	# [anvil-bases2] Trunks and branches near twice as thick: at 0.24 m they were hairlines from the air.
	b.cyl("concrete", 0.95, 0.3, x(c + Vector3(0, 0.0, 0)), 0.05, 10)
	b.cyl("dark_steel", 0.66, 0.16, x(c + Vector3(0, 0.3, 0)), 0.02, 10)
	if fallen:
		var a0: float = rng.randf() * TAU
		var d0 := Vector3(cos(a0), 0, sin(a0))
		b.rod(key, c + Vector3(0, 0.3, 0), c + Vector3(0, 1.5, 0), 0.42, 8)
		b.rod("rusty", c + d0 * 1.1 + Vector3(0, 0.42, 0), c + d0 * (h - 0.6) + Vector3(0, 0.46, 0), 0.42, 8)
		return
	b.rod(key, c + Vector3(0, 0.3, 0), c + Vector3(0, h, 0), 0.42, 8)
	b.cyl("dark_steel", 0.58, 0.16, x(c + Vector3(0, h * 0.45, 0)), 0.02, 10)
	b.cyl("paint:accent", 0.56, 0.2, x(c + Vector3(0, h - 0.08, 0)), 0.03, 10)
	# A hand wheel on the trunk.
	var wa: float = rng.randf() * TAU
	b.add("paint:accent", ring(0.3, 0.4, 0.0, 0.06, 10), Transform3D(Basis(Vector3.UP, wa) * Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(0, 1.25, 0) + Basis(Vector3.UP, wa) * Vector3(0, 0, 0.5)))
	var n: int = 3 + rng.randi() % 2
	var base: float = rng.randf() * TAU
	for k: int in n:
		var a: float = base + TAU * k / n + rng.randf_range(-0.3, 0.3)
		var d := Vector3(cos(a), 0, sin(a))
		var y: float = h * (0.5 + 0.13 * k) + rng.randf_range(-0.2, 0.2)
		var out: float = rng.randf_range(1.9, 3.0)
		var p1: Vector3 = c + d * out + Vector3(0, y + 0.8, 0)
		var p2: Vector3 = p1 + Vector3(0, rng.randf_range(0.9, 1.7), 0)
		b.rod(key, c + Vector3(0, y, 0), p1, 0.22, 6)
		b.rod(key, p1 - Vector3(0, 0.15, 0), p2, 0.22, 6)
		b.cyl("paint:accent", 0.32, 0.14, x(p2), 0.02, 8)
		if st == "restored":
			KitProps.bush(b, x(p2 + Vector3(0, 0.05, 0)), rng.randf_range(1.5, 2.1))
	if st == "restored":
		KitProps.bush(b, x(c + Vector3(0, h, 0)), rng.randf_range(1.8, 2.4))


## The old manifold: a thick riser on an octagonal plinth, three tiers of branch pipes with
## elbows and blank flanges, hand wheels round its foot. The orchard's biggest tree.
static func manifold_tree(b: KitMesh.Builder, c: Vector3, h: float) -> void:
	var st: String = b.state
	var key: String = "rusty" if st == "broken" else "paint:main"
	var s: float = h / 13.5  # [anvil-bases2] girth and reach grow with the height
	b.add("concrete", KitMesh.bevel_cylinder(3.0 * s, 0.7, 0.12, 8), x(c))
	var trunk := PackedVector3Array([Vector3(1.25 * s, 0.7, 1), Vector3(1.25 * s, 1.0, 1), Vector3(0.85 * s, 1.25, 0), Vector3(0.8 * s, h * 0.6, 0), Vector3(0.62 * s, h, 0), Vector3(0, h + 0.3, 0)])
	b.add(key, KitMesh.lathe(trunk, 16), x(c))
	for fy: float in [2.6, h * 0.38, h * 0.62, h * 0.84]:
		b.add("dark_steel", KitMesh.bevel_cylinder(1.08 * s, 0.2 * s, 0.03, 16), x(c + Vector3(0, fy, 0)))
	var tiers: Array = [[h * 0.4, 5.2 * s, 0.34 * s, 6], [h * 0.64, 4.0 * s, 0.28 * s, 6], [h * 0.86, 2.8 * s, 0.22 * s, 5]]
	for ti: int in tiers.size():
		var tr: Array = tiers[ti]
		var n: int = tr[3]
		for k: int in n:
			if st == "broken" and (k + ti) % 4 == 1:
				continue
			var a: float = TAU * k / n + ti * 0.5
			var d := Vector3(cos(a), 0, sin(a))
			var p0: Vector3 = c + Vector3(0, float(tr[0]), 0)
			var p1: Vector3 = c + d * float(tr[1]) + Vector3(0, float(tr[0]) + 0.8, 0)
			var p2: Vector3 = p1 + Vector3(0, (1.6 - ti * 0.3) * s, 0)
			b.rod(key, p0, p1, float(tr[2]), 8)
			b.rod(key, p1 - Vector3(0, 0.2, 0), p2, float(tr[2]), 8)
			b.cyl("paint:accent", float(tr[2]) + 0.14, 0.16, x(p2), 0.03, 10)
			b.cyl("dark_steel", float(tr[2]) + 0.1, 0.14, x(c + d * (float(tr[1]) * 0.5) + Vector3(0, float(tr[0]) + 0.33, 0)), 0.02, 8)
			if st == "restored":
				KitProps.bush(b, x(p2 + Vector3(0, 0.1, 0)), (1.9 - ti * 0.3) * s)
	for k2: int in 3:
		var a2: float = TAU * k2 / 3.0 + 0.9
		var wt := Transform3D(Basis(Vector3.UP, -a2 + PI * 0.5) * Basis(Vector3.RIGHT, PI * 0.5), c + Vector3(cos(a2) * 1.45 * s, 1.9, sin(a2) * 1.45 * s))
		b.add("paint:accent", ring(0.5, 0.6, 0.0, 0.08, 14), wt)
		b.rod("dark_steel", c + Vector3(cos(a2) * 0.9 * s, 1.9, sin(a2) * 0.9 * s), c + Vector3(cos(a2) * 1.5 * s, 1.9, sin(a2) * 1.5 * s), 0.06, 6)
	KitProps.ladder(b, x(c + Vector3(0, 0.7, 0.9 * s)), h * 0.4 - 0.7)
	if st == "restored":
		KitProps.bush(b, x(c + Vector3(0, h + 0.2, 0)), 2.4 * s)
		b.add("trim:warm", ring(0.9 * s, 0.9 * s + 0.08, 3.2, 3.28, 16), x(c))
		b.lights.append({"pos": c + Vector3(1.6, 3.4, 1.6), "color": KitMat.GLOW["warm"], "range": 12.0, "energy": 1.6})


static func _pipe_orchard(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, v: Var) -> Array[Callable]:
	var r: float = AnvilSites.eff(stage, restoration)
	var pw: bool = stage >= 2
	var st: String = AnvilKit.kit_state(stage)
	var pal: Dictionary = _pal(AnvilKit.FOUNDRY, v)
	pal["main"] = "#6f7f78"  # verdigris-grey pipe paint
	var mt := Vector3(0, 0, -24)
	var steps: Array[Callable] = [_steps_head(kit, root, stage, 1911, Vector3(0, 0, -16.0), mt + Vector3(0, 22.0, 0))]
	# The orchard rows: three along the north, two down the west, an overhead trellis pipe along
	# every row.
	var rows: Array = []
	for z: float in [-19.0, -26.5, -34.0]:
		var row: Array = []
		for kx: int in 8:
			var px: float = -29.0 + kx * 8.3
			if absf(px) < 8.0 and z > -30.0:
				continue
			row.append(Vector3(px, 0, z))
		rows.append(row)
	for px2: float in [-23.5, -31.5]:
		var row2: Array = []
		for kz: int in 4:
			row2.append(Vector3(px2, 0, -9.0 + kz * 8.0))
		rows.append(row2)
	# [anvil-bases2] A tree pit of dark cinders under every standpipe: the rows read as an orchard
	# from the air even before anything is green.
	steps.append(func() -> void:
		floor_node(root, stage, 1916, pal, "TreePits", func(fb: KitMesh.Builder) -> void:
			for row: Array in rows:
				for p: Vector3 in row:
					fb.add("cinder", KitMesh.bevel_cylinder(2.6, 0.1, 0.02, 12), x(p))
			fb.add("cinder", KitMesh.bevel_cylinder(7.4, 0.1, 0.02, 24), x(mt))))
	for half: int in 2:
		steps.append(func() -> void:
			var b := _b(stage, 1912 + half, pal)
			var rng := RandomNumberGenerator.new()
			rng.seed = 1912 + half
			for ri: int in rows.size():
				if (ri < 2) != (half == 0):
					continue
				var row: Array = rows[ri]
				var tops: Array = []
				for p: Vector3 in row:
					var fallen: bool = st == "broken" and rng.randf() < 0.22
					var h: float = rng.randf_range(7.4, 9.4)
					pipe_tree(b, p, h, rng, fallen)
					tops.append(Vector3.INF if fallen else p + Vector3(0, 7.0, 0))
				for k: int in tops.size() - 1:
					var a: Vector3 = tops[k]
					var c: Vector3 = tops[k + 1]
					if not a.is_finite() or not c.is_finite() or a.distance_to(c) > 9.0:
						continue
					b.rod("paint:pipe" if st != "broken" else "rusty", a, c, 0.17, 6)
					if st == "restored" and (k + ri) % 2 == 0:
						var mid: Vector3 = (a + c) * 0.5
						var dirv: Vector3 = (c - a).normalized()
						AnvilKit.planting(b, Vector3(a.distance_to(c) * 0.7, 0.55, 0.4), Transform3D(Basis(Vector3.UP, atan2(-dirv.z, dirv.x)), mid - Vector3(0, 0.32, 0)))
						b.add("trim:warm", KitMesh.bevel_box(Vector3(a.distance_to(c) * 0.6, 0.035, 0.035), 0.01), Transform3D(Basis(Vector3.UP, atan2(-dirv.z, dirv.x)), mid - Vector3(0, 0.64, 0)))
			node(b, root, "Orchard%d" % half, pw))
	steps.append(func() -> void:
		var b := _b(stage, 1914, pal)
		manifold_tree(b, mt, 21.5)
		# [anvil-bases2] The header: twin mains on trestles along the north side, high enough to
		# walk under, and the big receiver tank by the pump hut.
		for sx2: float in [-1.0, 1.0]:
			var ha := Vector3(sx2 * 6.0, 4.2, -39.2)
			var hb := Vector3(sx2 * 37.0, 4.2, -37.0)
			b.rod("oxide", ha, hb, 0.55, 10)
			b.rod("paint:main" if st != "broken" else "rusty", ha + Vector3(0, 0.1, 1.5), hb + Vector3(0, 0.1, 1.5), 0.38, 8)
			b.rod("oxide", mt + Vector3(sx2 * 1.2, 4.2, -1.0), ha, 0.55, 10)
			for kq: int in 5:
				var tp: Vector3 = ha.lerp(hb, kq / 4.0)
				for tz: float in [-0.9, 2.3]:
					b.rod("dark_steel", Vector3(tp.x, 0.0, tp.z + tz), Vector3(tp.x, 3.6, tp.z + tz), 0.12, 6)
					b.box("concrete", Vector3(0.7, 0.4, 0.7), x(Vector3(tp.x, 0.2, tp.z + tz)), 0.05)
				b.box("dark_steel", Vector3(0.3, 0.3, 3.8), x(Vector3(tp.x, 3.55, tp.z + 0.7)), 0.03)
		KitProps.tank(b, x(Vector3(33.5, 0, -3.5)), 2.9, 8.5, "paint:main", st)
		# Two feed mains leave the manifold north, out of the yard.
		for sx: float in [-1.0, 1.0]:
			KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([mt + Vector3(sx * 1.0, 1.6, -0.8), mt + Vector3(sx * 2.4, 0.7, -3.4), mt + Vector3(sx * 3.0, 0.7, -5.0), mt + Vector3(sx * 4.0, 0.2, -20.0)]), 0.42)
		# The pump hut and its header tank on the east side.
		var hut := Vector3(27, 0, 6)
		brick_block(b, x(hut, Vector3(0, -90, 0)), Vector3(5.6, 3.6, 4.4), {"roof": "gable", "roof_key": "roofing", "door": 1.2, "win_n": 2, "win_rows": [2.2], "win": Vector2(0.9, 1.2), "roof_hole": true})
		KitProps.tank(b, x(Vector3(28, 0, 13.5)), 1.7, 4.6, "paint:accent", st)
		KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(28, 1.0, 11.6), Vector3(28, 1.0, 8.4)]), 0.25)
		# Fruit crates and a ladder left against a tree.
		_clutter_spots(b, [Vector3(-15, 0, 13), Vector3(10, 0, 21), Vector3(18, 0, -10), Vector3(-6, 0, 24)], [Vector3(-12, 0, -11), Vector3(13, 0, 9)])
		KitProps.ladder(b, x(Vector3(-20.5, 0, -18.2), Vector3(-14, 90, 0)), 5.6)
		if st == "restored":
			_planter_line(b, x(Vector3(-9, 0, -14.2)), 3.6)
			_planter_line(b, x(Vector3(9, 0, -14.2)), 3.6)
		node(b, root, "Manifold", pw))
	steps.append(func() -> void:
		_growth(root, stage, v, 1915, [[Vector3(-28, 0, 27), 55.0], [Vector3(8, 0, 32), 180.0], [Vector3(30, 0, 26), -60.0], [Vector3(40, 0, -10), 0.0]], "module_small"))
	steps.append_array(_dressing(kit, root, stage, r, 191))
	return steps


# --- kiln_street -------------------------------------------------------------------------------

## A brick bottle kiln: a round base with fire mouths, a shoulder drawn in to a tall neck with
## a corbelled lip, iron bands. Ruined, `fallen` leaves it broken off at the shoulder.
static func bottle_kiln(b: KitMesh.Builder, c: Vector3, h: float, rb: float, fallen: bool, yaw: float = 0.0) -> void:
	var st: String = b.state
	var rn: float = rb * 0.34
	var rad := func(y: float) -> float:
		var f: float = smoothstep(h * 0.28, h * 0.74, y)
		return lerpf(rb, rn, f)
	var prof := PackedVector3Array([Vector3(rb + 0.35, 0.0, 1), Vector3(rb + 0.35, 0.7, 1), Vector3(rb, 0.75, 1)])
	var top: float = h * 0.5 if fallen else h
	var n: int = 12
	for k: int in n + 1:
		var y: float = lerpf(0.8, top - (0.0 if fallen else 0.6), float(k) / n)
		prof.append(Vector3(rad.call(y), y, 0))
	if fallen:
		prof.append(Vector3(rad.call(top) - 0.5, top, 1))
		prof.append(Vector3(rad.call(top) - 0.5, top - 1.5, 0))
	else:
		prof.append(Vector3(rn + 0.22, h - 0.6, 1))
		prof.append(Vector3(rn + 0.22, h, 1))
		prof.append(Vector3(rn - 0.3, h, 1))
		prof.append(Vector3(rn - 0.3, h - 2.0, 0))
	var t := Transform3D(Basis(Vector3.UP, yaw), c)
	b.add("brick", KitMesh.lathe(prof, 24, 300.0 if fallen else 360.0), t)
	for by: float in [h * 0.14, h * 0.26, h * 0.42]:
		var br: float = rad.call(by)
		b.add("dark_steel", ring(br - 0.02, br + 0.07, by, by + 0.22, 24, 300.0 if fallen else 360.0), t)
	if not fallen:
		var ny: float = h * 0.8
		b.add("dark_steel", ring(rn - 0.02, rn + 0.07, ny, ny + 0.2, 16), t)
	# Fire mouths round the base, the wicket (door) at the front.
	var lit: bool = st != "broken" and not fallen
	for k2: int in 7:
		var a: float = TAU * (k2 + 0.5) / 8.0 + PI * 0.5 + TAU / 16.0
		var mt := t * Transform3D(Basis(Vector3.UP, -a + PI * 0.5), Vector3(cos(a), 0, sin(a)) * (rb + 0.02))
		b.box("concrete", Vector3(1.3, 0.22, 0.3), mt * x(Vector3(0, 1.75, 0.0)), 0.03)
		b.box("dark_steel", Vector3(0.9, 1.0, 0.16), mt * x(Vector3(0, 1.15, 0.0)), 0.02)
		if lit and k2 % 2 == 0:
			b.add("trim:warm", KitMesh.bevel_box(Vector3(0.5, 0.28, 0.04), 0.01), mt * x(Vector3(0, 1.0, 0.1)))
	var wk := t * x(Vector3(0, 0, rb + 0.02))
	b.box("concrete", Vector3(2.0, 0.3, 0.4), wk * x(Vector3(0, 2.75, 0)), 0.03)
	b.box("dark_steel" if st != "broken" else "rusty", Vector3(1.5, 2.6, 0.2), wk * x(Vector3(0, 1.3, 0)), 0.03)
	if fallen:
		for q: int in 5:
			b.add("brick", KitMesh.pebble(q % 4), t * Transform3D(Basis(Vector3.UP, q * 1.3) * Basis.from_scale(Vector3(2.2, 1.0, 1.7) * b.rng.randf_range(0.6, 1.1)), Vector3(cos(q * 1.1 - 0.6) * (rb + 1.5), 0.0, sin(q * 1.1 - 0.6) * (rb + 1.5))))
	elif st == "restored":
		var y0: float = h * 0.3
		b.add("planting", KitMesh.lathe(PackedVector3Array([Vector3(rad.call(y0) + 0.03, y0, 1), Vector3(rad.call(y0) + 0.24, y0 + 0.2, 0), Vector3(rad.call(y0 + 1.0) + 0.24, y0 + 0.9, 0), Vector3(rad.call(y0 + 1.0) + 0.03, y0 + 1.0, 1)]), 24, 150.0), t * Transform3D(Basis(Vector3.UP, 0.6), Vector3.ZERO))
		b.add("trim:warm", ring(rn + 0.22, rn + 0.29, h - 0.7, h - 0.63, 16), t)


## An open drying shed along local z: posts, a corrugated gable roof, racks of stacked brick.
static func drying_shed(b: KitMesh.Builder, t: Transform3D, length: float) -> void:
	var st: String = b.state
	var broken: bool = st == "broken"
	var hw: float = 3.4
	var n: int = int(length / 4.4)
	for k: int in n + 1:
		var z: float = -length * 0.5 + k * length / n
		for sx: float in [-1.0, 1.0]:
			var lean: float = b.rng.randf_range(-0.3, 0.3) if broken else 0.0
			b.box("concrete", Vector3(0.6, 0.4, 0.6), t * x(Vector3(sx * hw, 0.2, z)), 0.04)
			b.rod("paint:main" if not broken else "rusty", t * Vector3(sx * hw, 0.3, z), t * Vector3(sx * hw + lean, 3.9, z), 0.14, 6)
		b.rod("dark_steel", t * Vector3(-hw, 3.9, z), t * Vector3(hw, 3.9, z), 0.09, 5)
	var gable := PackedVector2Array([Vector2(-hw - 0.5, 0.0), Vector2(hw + 0.5, 0.0), Vector2(0, 1.7)])
	if broken:
		b.add("roofing", prism(gable, length * 0.45), t * x(Vector3(0, 3.95, -length * 0.26)))
		for k2: int in 4:
			b.rod("rusty", t * Vector3(-hw, 3.95, length * 0.1 + k2 * 2.0), t * Vector3(0, 5.6, length * 0.1 + k2 * 2.0), 0.07, 4)
		b.rod("rusty", t * Vector3(0, 5.6, 0), t * Vector3(0, 5.6, length * 0.48), 0.09, 5)
	else:
		b.add("roofing", prism(gable, length + 0.6), t * x(Vector3(0, 3.95, 0)))
	# Brick stacks on boards under the roof.
	for k3: int in n * 2:
		var z2: float = -length * 0.5 + 1.4 + k3 * (length - 2.8) / maxf(1.0, n * 2 - 1)
		for sx2: float in [-1.0, 1.0]:
			if b.rng.randf() < (0.45 if broken else 0.15):
				continue
			var hgt: float = b.rng.randf_range(0.7, 1.7)
			b.box("dark_steel", Vector3(1.9, 0.1, 1.3), t * x(Vector3(sx2 * 1.5, 0.05, z2)), 0.02)
			b.box("brick", Vector3(1.7, hgt, 1.1), t * x(Vector3(sx2 * 1.5, 0.1 + hgt * 0.5, z2), Vector3(0, b.rng.randf_range(-5, 5), 0)), 0.03)
	if st == "restored":
		b.add("trim:warm", KitMesh.bevel_box(Vector3(0.04, 0.04, length - 0.6), 0.01), t * x(Vector3(hw, 3.7, 0)))


static func _kiln_street(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, v: Var) -> Array[Callable]:
	var r: float = AnvilSites.eff(stage, restoration)
	var pw: bool = stage >= 2
	var st: String = AnvilKit.kit_state(stage)
	var pal: Dictionary = _pal(AnvilKit.FOUNDRY, v)
	pal["main"] = "#d8c9a8"
	var steps: Array[Callable] = []
	steps.append(func() -> void:
		_ground(kit, root, stage, 1311, Vector2(26, 22), Vector3(0, 0, 0))
		_mark(root, Vector3(-7.0, 0, -17.0), Vector3(-7.0, 24.0, -29.5))
		var cb := _b(stage, 1312, pal)
		cb.box("cobble", Vector3(64.0, 0.12, 6.4), x(Vector3(-2, 0.0, -18.0)), 0.02)
		cb.box("cobble", Vector3(6.0, 0.12, 32.0), x(Vector3(20.5, 0.0, 1.0)), 0.02)
		cb.box("concrete", Vector3(64.0, 0.2, 0.3), x(Vector3(-2, 0.06, -14.7)), 0.02)
		node(cb, root, "Street", pw))
	# The three kilns along the street.
	steps.append(func() -> void:
		var b := _b(stage, 1313, pal)
		bottle_kiln(b, Vector3(-24.5, 0, -28.5), 19.0, 5.6, false, 0.0)
		bottle_kiln(b, Vector3(-7, 0, -29.5), 24.0, 6.6, false, 0.0)
		bottle_kiln(b, Vector3(10.5, 0, -28), 17.0, 5.2, st == "broken", 0.3)
		# [anvil-bases2] The works chimney behind the drying shed: square brick, banded, a
		# corbelled head (broken off short when ruined).
		var ch := Vector3(-37.0, 0, -11.0)
		var chh: float = 15.0 if st == "broken" else 26.0
		b.box("brick", Vector3(4.2, 3.0, 4.2), x(ch + Vector3(0, 1.5, 0)), 0.05)
		b.add("brick", KitMesh.lathe(PackedVector3Array([Vector3(2.3, 3.0, 1), Vector3(1.55, chh, 1), Vector3(1.1, chh, 1), Vector3(1.1, chh - 2.0, 0)]), 4), Transform3D(Basis(Vector3.UP, PI * 0.25), ch))
		for fy: float in [0.3, 0.55, 0.8]:
			if fy * 26.0 < chh - 1.0:
				var cr: float = lerpf(2.3, 1.55, (fy * 26.0 - 3.0) / (26.0 - 3.0)) + 0.06
				b.add("iron", KitMesh.lathe(PackedVector3Array([Vector3(cr, 0, 1), Vector3(cr, 0.3, 1), Vector3(cr - 0.1, 0.3, 1), Vector3(cr - 0.1, 0, 1), Vector3(cr, 0, 1)]), 4), Transform3D(Basis(Vector3.UP, PI * 0.25), ch + Vector3(0, fy * 26.0, 0)))
		if st != "broken":
			b.add("brick", KitMesh.lathe(PackedVector3Array([Vector3(1.55, 0, 1), Vector3(1.95, 0.7, 1), Vector3(1.95, 1.3, 1), Vector3(1.2, 1.3, 1)]), 4), Transform3D(Basis(Vector3.UP, PI * 0.25), ch + Vector3(0, chh - 1.3, 0)))
		else:
			for q: int in 4:
				b.add("brick", KitMesh.pebble(q), Transform3D(Basis(Vector3.UP, q * 1.7) * Basis.from_scale(Vector3(2.4, 1.1, 1.8)), ch + Vector3(cos(q * 1.5) * 4.2, 0.0, sin(q * 1.5) * 4.2 + 1.0)))
		node(b, root, "Kilns", pw))
	steps.append(func() -> void:
		floor_node(root, stage, 1317, pal, "BrickYard", func(fb: KitMesh.Builder) -> void:
			fb.box("cinder", Vector3(13.0, 0.1, 30.0), x(Vector3(-27.0, 0.0, 5.0)), 0.02)
			fb.box("cobble", Vector3(60.0, 0.1, 9.0), x(Vector3(-4.0, 0.0, -25.5)), 0.02)))
	# The potters' row down the east lane, the drying shed on the west side.
	steps.append(func() -> void:
		var b := _b(stage, 1314, pal)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1314
		terrace_row(b, x(Vector3(28.0, 0, 3.0), Vector3(0, -90, 0)), 4, 6.0, rng, 1)
		drying_shed(b, x(Vector3(-27.0, 0, 5.0)), 22.0)
		node(b, root, "Row", pw))
	steps.append(func() -> void:
		var b := _b(stage, 1315, pal)
		# Saggars and pots stacked by the kilns, a hand cart, lamps on the street.
		for k: int in 6:
			var sp: Vector3 = [Vector3(-16.2, 0, -22.3), Vector3(-15.0, 0, -23.4), Vector3(1.6, 0, -22.6), Vector3(2.8, 0, -23.6), Vector3(18.3, 0, -23.5), Vector3(-33.0, 0, -21.5)][k]
			for q: int in 1 + (k * 7) % 3:
				b.cyl("paint:#b98a62" if st != "broken" else "rusty", 0.42, 0.34, x(sp + Vector3(0, q * 0.35, 0)), 0.04, 10)
		_lamps(b, [Vector3(-16, 0, -14.9), Vector3(2, 0, -14.9), Vector3(17.2, 0, -8.0), Vector3(17.2, 0, 12.0)])
		_clutter_spots(b, [Vector3(-10, 0, 22), Vector3(6, 0, 26), Vector3(-18, 0, 20)], [])
		if st != "broken":
			# Washing strung across the lane's back yards.
			var la := Vector3(38.5, 0, -6.0)
			var lb := Vector3(38.5, 0, 10.0)
			for p: Vector3 in [la, lb]:
				b.rod("dark_steel", p, p + Vector3(0, 3.2, 0), 0.06, 5)
			KitProps.cable(b, Transform3D.IDENTITY, la + Vector3(0, 3.1, 0), lb + Vector3(0, 3.1, 0), 0.5, 0.02)
			for k2: int in 7:
				var f: float = 0.12 + k2 * 0.12
				var cp: Vector3 = la.lerp(lb, f) + Vector3(0, 3.1 - 0.5 * 4.0 * f * (1.0 - f) - 0.45, 0)
				b.box("paint:" + ["#e8e0cc", "#a8c0c8", "#d8a890", "#c8c890"][k2 % 4], Vector3(0.03, 0.8, 0.7), x(cp), 0.01)
		if st == "restored":
			for k3: int in 3:
				_planter_line(b, x(Vector3(-15.5 + k3 * 9.0, 0, -14.2)), 3.0)
			_planter_line(b, x(Vector3(16.9, 0, 2.0), Vector3(0, 90, 0)), 3.6)
		node(b, root, "Yard", pw))
	steps.append(func() -> void:
		_growth(root, stage, v, 1316, [[Vector3(-8, 0, 31), 175.0], [Vector3(10, 0, 32), 200.0], [Vector3(-30, 0, 27), 130.0], [Vector3(38, 0, -24), 0.0]], "module_small"))
	steps.append_array(_dressing(kit, root, stage, r, 131, 13.0, 620))
	return steps


# --- lantern_court -----------------------------------------------------------------------------

## Deep amber: the kit's warm trim washes out to white on panes this big in daylight.
const LANTERN_GLOW: String = "trim:#9a3e0a"


## A hanging lantern at p (its top): cap, a warm pane box, a base plate. Dark when ruined.
static func lantern(b: KitMesh.Builder, p: Vector3, s: float) -> void:
	var broken: bool = b.state == "broken"
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.27, 0, 1), Vector3(0.05, 0.17, 0), Vector3(0, 0.17, 0)]), 4), Transform3D(Basis.from_scale(Vector3.ONE * s), p - Vector3(0, 0.17 * s, 0)))
	b.box("rusty" if broken else LANTERN_GLOW, Vector3(0.24, 0.3, 0.24) * s, x(p - Vector3(0, 0.34 * s, 0)), 0.02 * s)
	b.box("dark_steel", Vector3(0.3, 0.04, 0.3) * s, x(p - Vector3(0, 0.51 * s, 0)), 0.01)


## The court's great lamp: a stepped plinth, a cast column, four bracket lanterns and a big
## glazed head under a little roof.
static func great_lantern(b: KitMesh.Builder, c: Vector3, sc: float = 1.0) -> void:
	# [anvil-old] The head is a room of light now: 5 m across on a taller column, glowing panes behind
	# iron bars, so it is the first thing seen from the air.
	var st: String = b.state
	var broken: bool = st == "broken"
	var t := Transform3D(Basis.from_scale(Vector3.ONE * sc), c)
	b.add("concrete", KitMesh.bevel_cylinder(2.6, 0.35, 0.06, 8), t)
	b.add("concrete", KitMesh.bevel_cylinder(1.9, 0.35, 0.06, 8), t * x(Vector3(0, 0.35, 0)))
	b.add("concrete", KitMesh.bevel_cylinder(1.2, 0.9, 0.08, 8), t * x(Vector3(0, 0.7, 0)))
	var hy: float = 8.4
	var col := PackedVector3Array([Vector3(0.8, 1.6, 1), Vector3(0.8, 1.9, 1), Vector3(0.52, 2.2, 0), Vector3(0.48, 3.0, 0), Vector3(0.6, 3.15, 1), Vector3(0.6, 3.3, 1), Vector3(0.42, 3.5, 0), Vector3(0.36, 7.0, 0), Vector3(0.6, 7.6, 0), Vector3(1.5, hy, 1), Vector3(0, hy, 0)])
	b.add("paint:accent", KitMesh.lathe(col, 12), t)
	for k: int in 4:
		var a: float = k * PI * 0.5 + PI * 0.25
		var d := Vector3(cos(a), 0, sin(a))
		var tip: Vector3 = t * (d * 2.3 + Vector3(0, 6.2, 0))
		b.rod("paint:accent", t * Vector3(0, 5.0, 0), tip, 0.09 * sc, 6)
		b.rod("paint:accent", t * Vector3(0, 6.5, 0), tip, 0.06 * sc, 6)
		if not (broken and k == 2):
			lantern(b, tip - Vector3(0, 0.05, 0), 2.3 * sc)
	# The head: a glowing six-sided room flaring upward, iron ribs and rings, a pitched cap, a finial.
	var hh: float = 3.6
	var r0: float = 1.25
	var r1: float = 1.75
	b.add("dark_steel", KitMesh.bevel_cylinder(r0 + 0.3, 0.22, 0.04, 6), t * x(Vector3(0, hy, 0)))
	var glow := PackedVector3Array([Vector3(0, 0, 0), Vector3(r0, 0, 1), Vector3(r1, hh, 1), Vector3(0, hh, 0)])
	if broken:
		# Dark panes, two of them out: the cold wick frame shows.
		b.add("dark_steel", KitMesh.bevel_cylinder(0.35, 2.4, 0.05, 6), t * x(Vector3(0, hy + 0.3, 0)))
		b.add("rusty", KitMesh.lathe(PackedVector3Array([Vector3(r0, 0, 1), Vector3(r1, hh, 1), Vector3(r1 - 0.06, hh, 1), Vector3(r0 - 0.06, 0, 1)]), 4, 240.0), t * x(Vector3(0, hy + 0.2, 0)))
	else:
		b.add(LANTERN_GLOW, KitMesh.lathe(glow, 6), t * x(Vector3(0, hy + 0.2, 0)))
	for k2: int in 6:
		var a2: float = TAU * k2 / 6.0
		var d2 := Vector3(cos(a2), 0, sin(a2))
		b.rod("dark_steel", t * (d2 * (r0 + 0.06) + Vector3(0, hy + 0.1, 0)), t * (d2 * (r1 + 0.06) + Vector3(0, hy + hh + 0.3, 0)), 0.09 * sc, 6)
	for f: float in [0.36, 0.7]:
		var rr: float = lerpf(r0, r1, f)
		b.add("dark_steel", ring(rr - 0.05, rr + 0.09, hy + 0.2 + hh * f - 0.05, hy + 0.2 + hh * f + 0.05, 6), t)
	var cap := PackedVector3Array([Vector3(r1 + 0.65, 0, 1), Vector3(r1 + 0.65, 0.16, 1), Vector3(r1 * 0.6, 1.1, 0), Vector3(0.45, 1.5, 0), Vector3(0.4, 2.0, 1), Vector3(0.16, 2.2, 0), Vector3(0.1, 3.2, 0), Vector3(0, 3.2, 0)])
	b.add("paint:accent", KitMesh.lathe(cap, 6), t * (x(Vector3(0.35, hy + hh + 0.1, 0), Vector3(0, 0, -13)) if broken else x(Vector3(0, hy + hh + 0.25, 0))))
	if not broken:
		b.lights.append({"pos": t * Vector3(0, hy - 0.6, 0) + Vector3(-3.0, 0, 3.0) * sc, "color": KitMat.GLOW["warm"], "range": 26.0 * sc, "energy": 4.2})
	if st == "restored":
		for k3: int in 3:  # none on the north side: the row's doors open there
			var a3: float = k3 * PI * 0.5
			KitProps.planter(b, Transform3D(Basis(Vector3.UP, -a3 + PI * 0.5), c + Vector3(cos(a3), 0, sin(a3)) * (3.2 * sc)), 2.2, "restored")


static func _lantern_court(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, v: Var) -> Array[Callable]:
	var r: float = AnvilSites.eff(stage, restoration)
	var pw: bool = stage >= 2
	var st: String = AnvilKit.kit_state(stage)
	var pal: Dictionary = _pal(AnvilKit.FOUNDRY, v)
	pal["main"] = "#d8c9a8"
	pal["pole"] = "#2e2a2c"
	var gl := Vector3(15.5, 0, -15.0)
	var steps: Array[Callable] = []
	steps.append(func() -> void:
		_ground(kit, root, stage, 2011, Vector2(26, 24), Vector3(0, 0, 0))
		_mark(root, gl + Vector3(-4.6, 0, 4.6), gl + Vector3(0, 22.0, 0))
		# The court's paving: three cobbled sides round the open yard.
		var cb := _b(stage, 2012, pal)
		cb.box("cobble", Vector3(46.0, 0.12, 6.0), x(Vector3(0, 0.0, -17.3)), 0.02)
		cb.box("cobble", Vector3(6.0, 0.12, 36.0), x(Vector3(-20.0, 0.0, 3.7)), 0.02)
		cb.box("cobble", Vector3(6.0, 0.12, 36.0), x(Vector3(20.0, 0.0, 3.7)), 0.02)
		node(cb, root, "Court", pw))
	# Homes on three sides: north, west and east rows, alleys at the corners, the south open.
	steps.append(func() -> void:
		var b := _b(stage, 2013, pal)
		var rng := RandomNumberGenerator.new()
		rng.seed = 2013
		terrace_row(b, x(Vector3(0.0, 0, -24.5)), 6, 6.0, rng, 4)
		node(b, root, "RowNorth", pw))
	steps.append(func() -> void:
		var b := _b(stage, 2014, pal)
		var rng := RandomNumberGenerator.new()
		rng.seed = 2014
		terrace_row(b, x(Vector3(-27.5, 0, 4.0), Vector3(0, 90, 0)), 5, 6.0, rng, 1)
		terrace_row(b, x(Vector3(27.5, 0, 4.0), Vector3(0, -90, 0)), 5, 6.0, rng, -1)
		node(b, root, "RowSides", pw))
	# The lantern strings round the court, the great lamp, the gate on the south side.
	steps.append(func() -> void:
		var b := _b(stage, 2015, pal)
		var posts: Array[Vector3] = []
		for k: int in 8:
			var a: float = deg_to_rad(22.5 + 45.0 * k)
			posts.append(Vector3(cos(a) * 17.0, 0, sin(a) * 17.0))
		for k2: int in 8:
			var p: Vector3 = posts[k2]
			b.box("concrete", Vector3(0.55, 0.35, 0.55), x(p + Vector3(0, 0.17, 0)), 0.05)
			b.rod("paint:pole", p + Vector3(0, 0.3, 0), p + Vector3(0, 6.4, 0), 0.12, 8)
			b.cyl("paint:accent", 0.2, 0.16, x(p + Vector3(0, 6.4, 0)), 0.02, 8)
			if st != "broken" and k2 % 2 == 0:
				b.lights.append({"pos": p + Vector3(0, 4.4, 0), "color": KitMat.GLOW["warm"], "range": 9.0, "energy": 1.1})
			var q: Vector3 = posts[(k2 + 1) % 8]
			var top_a: Vector3 = p + Vector3(0, 6.3, 0)
			var top_b: Vector3 = q + Vector3(0, 6.3, 0)
			if k2 == 1:
				continue  # the south span stays open: the way in under the gate
			if st == "broken" and k2 % 3 == 0:
				# A cut string: it hangs from one post to the ground.
				KitProps.cable(b, Transform3D.IDENTITY, top_a, p.lerp(q, 0.3) + Vector3(0, 0.1, 0), 0.4, 0.02)
				lantern(b, p.lerp(q, 0.34) + Vector3(0, 0.62, 0), 1.0)
				continue
			KitProps.cable(b, Transform3D.IDENTITY, top_a, top_b, 0.9, 0.02)
			for j: int in 4:
				var f: float = 0.2 + j * 0.2
				lantern(b, top_a.lerp(top_b, f) - Vector3(0, 0.9 * 4.0 * f * (1.0 - f) + 0.02, 0), 2.3)
		great_lantern(b, gl, 1.6)
		# The gate: two brick piers, an iron arch between them, a lantern under its crown.
		for sx: float in [-1.0, 1.0]:
			b.box("brick", Vector3(1.3, 4.0, 1.3), x(Vector3(sx * 5.2, 2.0, 23.0)), 0.04)
			b.box("concrete", Vector3(1.6, 0.3, 1.6), x(Vector3(sx * 5.2, 4.15, 23.0)), 0.04)
			b.box("brick", Vector3(5.0, 1.5, 0.4), x(Vector3(sx * 8.3, 0.75, 23.0)), 0.03)
		var arch := PackedVector3Array()
		for k3: int in 13:
			var a3: float = PI * k3 / 12.0
			arch.append(Vector3(cos(a3) * 5.2, 4.3 + sin(a3) * 2.2, 23.0))
		b.tube("paint:accent", arch, 0.09, 6)
		b.tube("paint:accent", PackedVector3Array([Vector3(-5.2, 4.3, 23.0), Vector3(5.2, 4.3, 23.0)]), 0.06, 6)
		lantern(b, Vector3(0, 6.45, 23.0), 2.0)
		if st != "broken":
			b.lights.append({"pos": Vector3(0, 5.2, 23.0), "color": KitMat.GLOW["warm"], "range": 9.0, "energy": 1.2})
		# The hand pump in the corner, benches under the strings.
		var hp := Vector3(-15.0, 0, -15.0)
		b.add("concrete", KitMesh.bevel_cylinder(1.3, 0.3, 0.05, 8), x(hp))
		b.cyl("paint:accent" if st != "broken" else "rusty", 0.14, 1.5, x(hp + Vector3(0, 0.3, 0)), 0.03, 8)
		b.rod("dark_steel", hp + Vector3(0, 1.7, 0), hp + Vector3(0.9, 2.1, 0), 0.04, 5)
		b.rod("paint:accent", hp + Vector3(0, 1.3, 0), hp + Vector3(-0.45, 1.15, 0), 0.06, 6)
		for k4: int in 4:
			var bp: Vector3 = [Vector3(-8, 0, -15.6), Vector3(7, 0, -15.6), Vector3(-17.4, 0, 4), Vector3(17.4, 0, 6)][k4]
			var by: float = 0.0 if k4 < 2 else 90.0
			b.box("paint:accent" if st != "broken" else "rusty", Vector3(2.0, 0.12, 0.6), x(bp + Vector3(0, 0.5, 0), Vector3(0, by, 0)), 0.03)
			for sx2: float in [-0.8, 0.8]:
				b.box("dark_steel", Vector3(0.1, 0.5, 0.5), x(bp + Vector3(0, 0.25, 0), Vector3(0, by, 0)) * x(Vector3(sx2, 0, 0)), 0.02)
		_clutter_spots(b, [Vector3(-12, 0, 27), Vector3(13, 0, 28)], [])
		if st == "restored":
			for k5: int in 2:
				_planter_line(b, x(Vector3(-17.2, 0, -6.0 + k5 * 16.0), Vector3(0, 90, 0)), 3.2)
				_planter_line(b, x(Vector3(17.2, 0, -4.0 + k5 * 16.0), Vector3(0, -90, 0)), 3.2)
		node(b, root, "Lanterns", pw))
	steps.append(func() -> void:
		_growth(root, stage, v, 2016, [[Vector3(-16, 0, 34), 165.0], [Vector3(16, 0, 34), 200.0], [Vector3(0, 0, 38), 180.0], [Vector3(-40, 0, 24), 0.0]], "module_small"))
	steps.append_array(_dressing(kit, root, stage, r, 201, 13.0, 620))
	return steps


# --- bucket_bend -------------------------------------------------------------------------------

## A bucket elevator from `foot` up to `head`: twin chords with ties, a chain of buckets, a
## trestle under the middle.
static func bucket_elevator(b: KitMesh.Builder, foot: Vector3, head: Vector3) -> void:
	var broken: bool = b.state == "broken"
	var d: Vector3 = head - foot
	var side: Vector3 = Vector3(-d.z, 0, d.x).normalized() * 0.75
	for s: float in [-1.0, 1.0]:
		b.rod("paint:main", foot + side * s, head + side * s, 0.13, 6)
		b.rod("paint:main", foot + side * s + Vector3(0, 1.3, 0), head + side * s + Vector3(0, 1.3, 0), 0.09, 6)
	var n: int = int(d.length() / 1.5)
	for k: int in n:
		var p: Vector3 = foot + d * ((k + 0.5) / n)
		b.rod("dark_steel", p - side, p + side, 0.05, 5)
		b.rod("dark_steel", p - side, p + side * 0.0 + Vector3(0, 1.3, 0) - side, 0.04, 4)
		b.rod("dark_steel", p + side, p + Vector3(0, 1.3, 0) + side, 0.04, 4)
		if broken and k % 3 == 1:
			continue
		b.box(("hazard" if k % 2 == 0 else "paint:accent") if not broken else "rusty", Vector3(0.95, 0.6, 0.8), Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), p + Vector3(0, 0.62, 0)), 0.06)
	for f: float in [0.4, 0.75]:
		var m: Vector3 = foot + d * f
		for s2: float in [-1.0, 1.0]:
			b.rod("paint:main", Vector3(m.x, 0.2, m.z) + side * s2 * 2.4, m + side * s2, 0.16, 6)
			b.box("concrete", Vector3(0.9, 0.5, 0.9), x(Vector3(m.x, 0.25, m.z) + side * s2 * 2.4), 0.05)
		b.rod("dark_steel", Vector3(m.x, m.y * 0.5, m.z) - side * 1.7, Vector3(m.x, m.y * 0.5, m.z) + side * 1.7, 0.06, 5)
	b.box("paint:accent", Vector3(2.4, 2.0, 2.4), Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), head + Vector3(0, 1.0, 0)), 0.1)
	b.box("dark_steel", Vector3(2.0, 1.0, 2.0), Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), foot + Vector3(0, 0.6, 0)), 0.08)


static func _bucket_bend(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, v: Var) -> Array[Callable]:
	var r: float = AnvilSites.eff(stage, restoration)
	var pw: bool = stage >= 2
	var st: String = AnvilKit.kit_state(stage)
	var pal: Dictionary = _pal(AnvilKit.FOUNDRY, v)
	var cc := Vector3(4, 0, 4)  # the bend's centre
	var rc: float = 33.0  # centre line radius
	var hw: float = 6.0  # [anvil-bases2] was 4.5: the water is what reads from the air
	var a0: float = deg_to_rad(150.0)
	var arc: float = 140.0
	var wet: bool = r > 0.45
	var at := func(deg: float, rad: float) -> Vector3:
		return cc + Vector3(cos(deg_to_rad(deg)), 0, sin(deg_to_rad(deg))) * rad
	var steps: Array[Callable] = [_steps_head(kit, root, stage, 1411, Vector3(-13.5, 0, 10.0), Vector3(-28.5, 15.0, 9.7))]
	# The canal's bend: two curved quay walls with copings and bollards, lock gates at the ends.
	steps.append(func() -> void:
		var b := _b(stage, 1412, pal)
		var xf: Transform3D = arc_xf(cc, a0)
		for rr: float in [rc - hw - 1.0, rc + hw]:
			b.add("concrete", ring(rr, rr + 1.0, 0.0, 1.6, 44, arc), xf)
			b.add("concrete", ring(rr - 0.2, rr + 1.2, 1.6, 1.85, 44, arc), xf)
		for k: int in 12:
			var deg: float = 155.0 + k * 11.8
			b.cyl("dark_steel", 0.26, 0.6, x(at.call(deg, rc - hw - 0.5) + Vector3(0, 1.85, 0)), 0.04, 10)
		var wy: float = 1.05 if wet else 0.35
		b.add("water", ring(rc - hw, rc + hw, wy, wy + 0.1, 44, arc), xf)
		for deg2: float in [150.0, 290.0]:
			var a: float = deg_to_rad(deg2)
			var gt := Transform3D(Basis(Vector3.UP, -a), at.call(deg2, rc))
			b.box("dark_steel" if st != "broken" else "rusty", Vector3(hw * 2.0 + 2.0, 2.1, 0.5), gt * x(Vector3(0, 1.05, 0)), 0.05)
			b.box("paint:accent", Vector3(hw * 2.0 + 2.4, 0.2, 1.1), gt * x(Vector3(0, 2.2, 0)), 0.03)
			KitProps.railing(b, gt, Vector3(-hw - 1.0, 2.3, 0.45), Vector3(hw + 1.0, 2.3, 0.45), 0.95, "paint:rail", st)
		if st == "restored":
			b.add("trim:warm", ring(rc - hw - 0.04, rc - hw + 0.02, 1.68, 1.73, 44, arc), xf)
		node(b, root, "Canal", pw))
	# Barges nose to tail round the bend.
	steps.append(func() -> void:
		var b := _b(stage, 1413, pal)
		var degs: Array = [204.0, 246.0]
		for k: int in degs.size():
			var a: float = deg_to_rad(float(degs[k]))
			var fy: float = -0.2 if wet else 0.1
			var roll: float = 0.0 if wet else [0.1, -0.06][k]
			var key: String = "rusty" if st == "broken" and k != 1 else "paint:accent"
			barge(b, Transform3D(Basis(Vector3.UP, -a - PI * 0.5) * Basis(Vector3.RIGHT, roll), at.call(float(degs[k]), rc - 0.2) + Vector3(0, fy, 0)), st == "restored" and k == 1, key)
		node(b, root, "Barges", pw))
	# The bucket wheel on the inside of the bend, its boom over the water.
	steps.append(func() -> void:
		var b := _b(stage, 1414, pal)
		# [anvil-bases2] Half as big again and brought round to the south-west of the yard, where
		# its boom swings out over the bend's first reach (it stood small by the north quay).
		bucket_wheel(b, Transform3D(Basis(Vector3.UP, deg_to_rad(159.8)).scaled(Vector3.ONE * 1.5), Vector3(-4.6, 0, 18.5)), deg_to_rad(3.0 if st != "broken" else -3.0))
		node(b, root, "Wheel", pw))
	# The bucket elevator from the quay up to the ore bins, the stockpiles.
	steps.append(func() -> void:
		var b := _b(stage, 1415, pal)
		var foot: Vector3 = at.call(284.0, rc - hw - 3.2)
		var head := Vector3(26.5, 14.5, -13.0)
		bucket_elevator(b, foot + Vector3(0, 0.4, 0), head)
		hopper(b, x(Vector3(27.5, 0, -12.0), Vector3(0, 35, 0)))
		hopper(b, x(Vector3(33.0, 0, -4.5), Vector3(0, 35, 0)))
		AnvilKit.truss(b, Vector3(28.5, 0, -10.0), Vector3(36.0, 0, 1.0), 10.0)
		_clutter_spots(b, [Vector3(14, 0, 12), Vector3(-15, 0, -8), Vector3(22, 0, 20)], [Vector3(13.5, 0, -8), Vector3(12, 0, 10)])
		if st == "restored":
			for k: int in 3:
				var deg: float = 190.0 + k * 34.0
				_planter_line(b, Transform3D(Basis(Vector3.UP, -deg_to_rad(deg) - PI * 0.5), at.call(deg, rc - hw - 0.5) + Vector3(0, 1.845, 0)), 3.6)
		node(b, root, "Bins", pw))
	steps.append(func() -> void:
		var sb := Batch.new()
		var left: float = 1.0 - clampf(r * 0.9, 0.0, 0.7)
		for k: int in 3:
			sb.add(AnvilProps.slag_mesh(1470 + k), Transform3D(Basis(Vector3.UP, 0.5 * k) * Basis.from_scale(Vector3(6.4, 6.0 * left + 0.8, 5.6)), Vector3(31.0 + k * 3.6, -0.3, 6.0 + k * 6.0)), kit.mat("ore") if k % 2 == 0 else kit.mat("rust_heap"))
		sb.flush(root)
		AnvilKit.building(root, "machine_housing", stage, 1416, pal, Vector3(30, 0, 26), -120.0, 1.05)
		_growth(root, stage, v, 1417, [[Vector3(4, 0, 31), 180.0], [Vector3(-12, 0, 32), 165.0], [Vector3(16, 0, 34), 190.0], [Vector3(40, 0, -18), 0.0]], "module_small"))
	steps.append_array(_dressing(kit, root, stage, r, 141))
	return steps


# --- twin_flues --------------------------------------------------------------------------------

static func _twin_flues(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, v: Var) -> Array[Callable]:
	var r: float = AnvilSites.eff(stage, restoration)
	var pw: bool = stage >= 2
	var st: String = AnvilKit.kit_state(stage)
	var broken: bool = st == "broken"
	var pal: Dictionary = _pal(AnvilKit.FOUNDRY, v)
	var sx0: float = 9.5
	var sz: float = -35.5
	var sh: float = 42.0
	var sr: float = 2.9
	var by: float = 27.0
	var steps: Array[Callable] = [_steps_head(kit, root, stage, 1511, Vector3(0, 0, -16.5), Vector3(0, by + 1.0, sz))]
	# The pair: two matched stacks, the bridge between them high up.
	steps.append(func() -> void:
		var b := _b(stage, 1512, pal)
		AnvilKit.stack(b, x(Vector3(-sx0, 0, sz)), sh, sr, 15)
		node(b, root, "FlueWest", pw))
	steps.append(func() -> void:
		var b := _b(stage, 1513, pal)
		AnvilKit.stack(b, x(Vector3(sx0, 0, sz), Vector3(0, 180, 0)), sh, sr, 15)
		node(b, root, "FlueEast", pw))
	steps.append(func() -> void:
		var b := _b(stage, 1514, pal)
		var rr: float = lerpf(sr, sr * 0.8, by / sh)
		for s: float in [-1.0, 1.0]:
			var sc := Vector3(s * sx0, 0, sz)
			b.add("dark_steel", ring(rr - 0.05, rr + 1.3, by - 0.25, by, 20), x(sc))
			b.add("paint:accent", ring(rr - 0.05, rr + 0.2, by - 1.4, by - 1.0, 20), x(sc))
			# Half the span from each stack: they meet in the middle, or sag apart when ruined.
			var inner: float = sx0 - rr - 1.0
			var droop: float = (16.0 if s < 0.0 else 7.0) if broken else 0.0
			var ht := Transform3D(Basis(Vector3.BACK, deg_to_rad(droop) * -s), Vector3(s * (sx0 - rr - 1.0), by, sz))
			var hl: float = inner + (0.0 if not broken else -0.8)
			b.box("dark_steel", Vector3(hl, 0.22, 1.7), ht * x(Vector3(-s * hl * 0.5, -0.11, 0)), 0.03)
			for z2: float in [-0.8, 0.8]:
				b.box("paint:accent", Vector3(hl, 0.5, 0.14), ht * x(Vector3(-s * hl * 0.5, -0.5, z2)), 0.03)
				KitProps.railing(b, ht, Vector3(0, 0, z2), Vector3(-s * hl, 0, z2), 1.0, "paint:rail", st)
			for k: int in 3:
				var px: float = -s * hl * (k + 0.5) / 3.0
				b.rod("dark_steel", ht * Vector3(px - s * hl / 6.0, -0.5, 0.8), ht * Vector3(px + s * hl / 6.0, -2.4 * (1.0 - (k + 0.5) / 3.0) - 0.5, 0.8), 0.06, 5)
				b.rod("dark_steel", ht * Vector3(px - s * hl / 6.0, -0.5, -0.8), ht * Vector3(px + s * hl / 6.0, -2.4 * (1.0 - (k + 0.5) / 3.0) - 0.5, -0.8), 0.06, 5)
			b.rod("paint:accent", sc + Vector3(-s * rr, by - 3.2, 0.8), ht * Vector3(-s * hl * 0.6, -0.6, 0.8), 0.1, 6)
			b.rod("paint:accent", sc + Vector3(-s * rr, by - 3.2, -0.8), ht * Vector3(-s * hl * 0.6, -0.6, -0.8), 0.1, 6)
			if st == "restored":
				b.add("trim:warm", KitMesh.bevel_box(Vector3(hl - 0.4, 0.05, 0.05), 0.01), ht * x(Vector3(-s * hl * 0.5, -0.78, 0.9)))
				for k2: int in 2:
					KitProps.bush(b, ht * x(Vector3(-s * hl * (0.3 + k2 * 0.4), -0.8, 0.95)), 0.6)
		node(b, root, "FlueBridge", pw))
	# The brick boiler house in front, a breeching duct from its back to each stack.
	steps.append(func() -> void:
		var b := _b(stage, 1515, pal)
		var bh := Vector3(0, 0, -24.5)
		brick_block(b, x(bh), Vector3(27.0, 8.0, 8.6), {"roof": "gable", "roof_key": "roofing", "rise": 3.0, "door": 0.0, "win_rows": [4.7], "win": Vector2(1.5, 3.2), "win_n": 8, "roof_hole": true, "back_windows": false})
		for s: float in [-1.0, 1.0]:
			var a := bh + Vector3(s * sx0, 6.2, -4.0)
			var c := Vector3(s * sx0, 8.4, sz + sr - 0.2)
			b.rod("paint:main", a, c, 1.05, 12)
			b.add("dark_steel", KitMesh.bevel_cylinder(1.25, 0.3, 0.04, 12), KitMesh.look_y(a.lerp(c, 0.5), c - a))
			b.box("concrete", Vector3(2.6, 5.0, 1.0), x(a.lerp(c, 0.45) * Vector3(1, 0, 1) + Vector3(0, 2.5, 0)), 0.06)
		# Roof ventilators and the doorway's hoist beam.
		for k: int in 4:
			b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.55, 0, 1), Vector3(0.5, 1.2, 0), Vector3(0.95, 1.3, 1), Vector3(0.95, 1.5, 1), Vector3(0, 1.8, 0)]), 8), x(bh + Vector3(-9.0 + k * 6.0, 10.4, 0)))
		if st == "restored":
			_wall_garden(b, x(bh + Vector3(-10.1, 0.5, 4.35)), 3.0, 3.0)
			_wall_garden(b, x(bh + Vector3(10.1, 0.5, 4.35)), 3.0, 3.0)
			for k2: int in 4:
				_planter_line(b, x(Vector3([-10.5, -5.5, 5.5, 10.5][k2], 0, -19.3)), 3.2)
		node(b, root, "BoilerHouse", pw))
	# The open casting floor on the east side: rows of ingot moulds under a ladle crane, the
	# charge bays on the west.
	steps.append(func() -> void:
		var b := _b(stage, 1516, pal)
		var cf := Vector3(26, 0, 2)
		b.box("concrete", Vector3(15.0, 0.24, 22.0), x(cf + Vector3(0, 0.02, 0)), 0.04)
		for row: int in 3:
			for k: int in 7:
				var mp: Vector3 = cf + Vector3(-4.2 + row * 4.2, 0.14, -8.4 + k * 2.8)
				b.box("dark_steel", Vector3(2.2, 0.5, 1.0), x(mp + Vector3(0, 0.25, 0)), 0.05)
				if (row + k) % 3 != 0 or not broken:
					b.box("rusty" if broken or (row * 3 + k) % 4 == 0 else "steel", Vector3(1.8, 0.24, 0.62), x(mp + Vector3(0, 0.52, 0)), 0.04)
		AnvilKit.crane(b, cf + Vector3(0, 0, -1.0), 16.0, 11.0, 0.0)
		for k2: int in 2:
			var pp: Vector3 = cf + Vector3(4.0 - k2 * 9.0, 0, 13.5)
			var tilt: float = 1.4 if broken and k2 == 0 else 0.0
			AnvilKit.pot(b, Transform3D(Basis(Vector3.UP, k2 * 1.3) * Basis(Vector3.RIGHT, tilt) * Basis.from_scale(Vector3.ONE * 0.5), pp + Vector3(0, 0.3 + (1.4 if tilt > 1.0 else 0.0), 0)))
		# Charge bays: three concrete pens open to the yard.
		for k3: int in 4:
			b.box("concrete", Vector3(7.0, 2.6, 0.5), x(Vector3(-30.0, 1.3, -6.0 + k3 * 7.0)), 0.04)
		b.box("concrete", Vector3(0.5, 2.6, 21.5), x(Vector3(-33.4, 1.3, 4.5)), 0.04)
		_clutter_spots(b, [Vector3(-14, 0, 14), Vector3(-6, 0, 22), Vector3(10, 0, 22), Vector3(15, 0, -13)], [Vector3(-13, 0, -12), Vector3(13.5, 0, 12)])
		node(b, root, "CastingFloor", pw))
	steps.append(func() -> void:
		var sb := Batch.new()
		var left: float = 1.0 - clampf(r * 0.9, 0.0, 0.75)
		for k: int in 3:
			sb.add(AnvilProps.slag_mesh(1580 + k), Transform3D(Basis(Vector3.UP, 0.7 * k) * Basis.from_scale(Vector3(2.6, 2.4 * left + 0.3, 2.6)), Vector3(-29.6, -0.2, -2.5 + k * 7.0)), [kit.mat("ore"), kit.mat("rust_heap"), kit.slag_mat][k])
		sb.flush(root)
		_growth(root, stage, v, 1517, [[Vector3(-12, 0, 31), 170.0], [Vector3(10, 0, 32), 195.0], [Vector3(-32, 0, 26), 130.0], [Vector3(-40, 0, -16), 0.0]]))
	steps.append_array(_dressing(kit, root, stage, r, 151))
	return steps


# --- ribbon_mill -------------------------------------------------------------------------------

## A strip of steel hung from a to c (a ribbon of flat segments on a sag).
static func ribbon(b: KitMesh.Builder, a: Vector3, c: Vector3, sag: float, w: float, key: String, n: int = 10) -> void:
	var prev: Vector3 = a
	for k: int in range(1, n + 1):
		var f: float = float(k) / n
		var p: Vector3 = a.lerp(c, f) - Vector3(0, sag * 4.0 * f * (1.0 - f), 0)
		var d: Vector3 = p - prev
		b.box(key, Vector3(w, 0.035, d.length() + 0.03), Transform3D(Basis.looking_at(d.normalized(), Vector3.UP), (p + prev) * 0.5), 0.0)
		prev = p


## A mill shed under a barrel vault along local x: low side walls, brick ends, steel ribs, a
## corrugated vault per bay (ribs only where it fell in).
static func vault_shed(b: KitMesh.Builder, t: Transform3D, length: float, rad: float, wall_h: float, bays: int, door_x: float) -> void:
	var st: String = b.state
	var broken: bool = st == "broken"
	var hl: float = length * 0.5
	var bay: float = length / bays
	var up := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))  # lathe axis along x, arc over the top
	b.box("concrete", Vector3(length + 0.6, 0.5, rad * 2.0 + 0.6), t * x(Vector3(0, 0.25, 0)), 0.06)
	b.box("paint:main", Vector3(length, wall_h - 0.5, 0.3), t * x(Vector3(0, 0.5 + (wall_h - 0.5) * 0.5, -rad + 0.15)), 0.03)
	for sg: Array in [[-hl, door_x - 3.2], [door_x + 3.2, hl]]:
		var w: float = float(sg[1]) - float(sg[0])
		b.box("paint:main", Vector3(w, wall_h - 0.5, 0.3), t * x(Vector3((float(sg[0]) + float(sg[1])) * 0.5, 0.5 + (wall_h - 0.5) * 0.5, rad - 0.15)), 0.03)
	b.box("dark_steel", Vector3(7.0, 0.5, 0.45), t * x(Vector3(door_x, wall_h - 0.1, rad - 0.15)), 0.04)
	for sx: float in [-1.0, 1.0]:
		b.box("hazard", Vector3(0.4, wall_h - 0.6, 0.4), t * x(Vector3(door_x + sx * 3.2, 0.5 + (wall_h - 0.6) * 0.5, rad - 0.15)), 0.04)
	for sz: float in [-1.0, 1.0]:
		b.box("paint:accent", Vector3(length + 0.1, 0.3, 0.36), t * x(Vector3(0, wall_h - 0.15, sz * (rad - 0.15))), 0.03)
	var shell := PackedVector3Array([Vector3(rad, 0, 1), Vector3(rad, bay, 1), Vector3(rad - 0.1, bay, 1), Vector3(rad - 0.1, 0, 1), Vector3(rad, 0, 1)])
	for k: int in bays:
		var x0: float = -hl + k * bay
		var gone: bool = broken and (k == 1 or k == bays - 2)
		if not gone:
			b.add("roofing", KitMesh.lathe(shell, 14, 180.0), t * Transform3D(up, Vector3(x0, wall_h, 0)))
			if st == "restored" and k % 2 == 1:
				b.add("planting", ring(rad + 0.02, rad + 0.24, 0.6, bay - 0.6, 6, 50.0), t * Transform3D(up * Basis(Vector3.UP, -deg_to_rad(65.0)), Vector3(x0, wall_h, 0)))
	for k2: int in bays + 1:
		b.add("dark_steel", ring(rad - 0.16, rad + 0.14, -0.15, 0.15, 14, 180.0), t * Transform3D(up, Vector3(-hl + k2 * bay, wall_h, 0)))
	# Brick ends: a wall up to the springing, a half-round gable with a round window.
	var gab := PackedVector2Array()
	for k3: int in 13:
		var a: float = PI * k3 / 12.0
		gab.append(Vector2(cos(a) * (rad - 0.1), sin(a) * (rad - 0.1)))
	for ex: float in [-1.0, 1.0]:
		b.box("brick", Vector3(0.4, wall_h, rad * 2.0), t * x(Vector3(ex * (hl - 0.2), wall_h * 0.5, 0)), 0.03)
		b.add("brick", prism(gab, 0.4), t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(ex * (hl - 0.2), wall_h, 0)))
		b.add("paint:main", ring(1.3, 1.6, 0.0, 0.12, 16), t * Transform3D(Basis(Vector3.FORWARD, PI * 0.5 * ex), Vector3(ex * (hl + 0.02), wall_h + rad * 0.42, 0)))
		if not broken:
			b.add("glass", KitMesh.bevel_cylinder(1.3, 0.05, 0.01, 16), t * Transform3D(Basis(Vector3.FORWARD, PI * 0.5 * ex), Vector3(ex * (hl + 0.02), wall_h + rad * 0.42, 0)))
	if st == "restored":
		b.add("trim:warm", KitMesh.bevel_box(Vector3(length - 0.6, 0.05, 0.05), 0.01), t * x(Vector3(0, wall_h - 0.45, rad + 0.04)))


## The looping tower: a lattice tower with rolls top and bottom, the strip running up and down
## between them in loops (a few left hanging, the rest in a heap when ruined).
static func looping_tower(b: KitMesh.Builder, c: Vector3, h: float) -> void:
	var st: String = b.state
	var broken: bool = st == "broken"
	var hw: float = 2.3
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.rod("paint:accent", c + Vector3(sx * hw, 0.4, sz * hw), c + Vector3(sx * hw, h, sz * hw), 0.2, 8)
			b.box("concrete", Vector3(1.2, 0.6, 1.2), x(c + Vector3(sx * hw, 0.3, sz * hw)), 0.06)
	var tiers: int = 5
	for k: int in tiers:
		var y0: float = 0.6 + k * (h - 0.6) / tiers
		var y1: float = 0.6 + (k + 1) * (h - 0.6) / tiers
		for f: int in 4:
			var bs := Basis(Vector3.UP, f * PI * 0.5)
			b.rod("dark_steel", c + bs * Vector3(-hw, y0, hw), c + bs * Vector3(hw, y1, hw), 0.055, 5)
			b.rod("paint:main", c + bs * Vector3(-hw, y1, hw), c + bs * Vector3(hw, y1, hw), 0.09, 6)
	b.box("dark_steel", Vector3(hw * 2.0 + 1.8, 0.14, hw * 2.0 + 1.8), x(c + Vector3(0, h + 0.07, 0)), 0.03)
	for f2: int in 4:
		var bs2 := Basis(Vector3.UP, f2 * PI * 0.5)
		KitProps.railing(b, Transform3D(bs2, c), Vector3(-hw - 0.85, h + 0.14, hw + 0.85), Vector3(hw + 0.85, h + 0.14, hw + 0.85), 1.0, "paint:rail", st)
	b.box("paint:main", Vector3(2.2, 2.0, 2.2), x(c + Vector3(0, h + 1.15, -1.4)), 0.08)
	KitProps.ladder(b, x(c + Vector3(-hw - 0.05, 0.6, 0), Vector3(0, -90, 0)), h - 0.4)
	# Rolls (axes across the strip, along z) and the loops of strip along x.
	var lay := Basis(Vector3.RIGHT, PI * 0.5)
	var xs: Array[float] = [-1.5, -0.5, 0.5, 1.5]
	for rx: float in xs:
		b.add("steel", KitMesh.bevel_cylinder(0.42, 2.2, 0.04, 12), Transform3D(lay, c + Vector3(rx, h - 1.0, -1.1)))
		b.add("steel", KitMesh.bevel_cylinder(0.42, 2.2, 0.04, 12), Transform3D(lay, c + Vector3(rx + (0.5 if rx < 1.0 else 0.0), 2.2, -1.1)))
	var key: String = "rusty" if broken else "steel"
	var n_strip: int = 0
	for k2: int in 8:
		var px: float = -1.92 + k2 * 0.5 + (0.08 if k2 % 2 == 1 else 0.0)
		if broken and not k2 in [0, 1, 6]:
			continue
		var bot: float = 2.2 if not (broken and k2 == 6) else 9.0
		b.box(key, Vector3(0.035, h - 1.0 - bot, 1.5), x(c + Vector3(px, (h - 1.0 + bot) * 0.5, 0)), 0.0)
		n_strip += 1
	if broken:
		for q: int in 6:
			b.box("rusty", Vector3(1.5, 0.035, b.rng.randf_range(3.0, 6.0)), Transform3D(Basis(Vector3.UP, q * 1.1) * Basis(Vector3.RIGHT, b.rng.randf_range(-0.35, 0.35)), c + Vector3(b.rng.randf_range(-1.5, 1.5), 0.35 + q * 0.16, b.rng.randf_range(3.4, 6.5))), 0.0)
	if st == "restored":
		for sx2: float in [-1.0, 1.0]:
			AnvilKit.planting(b, Vector3(0.5, h * 0.42, 0.5), x(c + Vector3(sx2 * hw, h * 0.23, hw)))
		b.add("trim:warm", KitMesh.bevel_box(Vector3(hw * 2.0 + 1.6, 0.05, 0.05), 0.01), x(c + Vector3(0, h - 0.1, hw + 0.9)))
		b.lights.append({"pos": c + Vector3(0, 3.0, hw + 1.5), "color": KitMat.GLOW["warm"], "range": 12.0, "energy": 1.5})


static func _ribbon_mill(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, v: Var) -> Array[Callable]:
	var r: float = AnvilSites.eff(stage, restoration)
	var pw: bool = stage >= 2
	var st: String = AnvilKit.kit_state(stage)
	var broken: bool = st == "broken"
	var pal: Dictionary = _pal(AnvilKit.FOUNDRY, v)
	var lz: float = -29.0  # the strip line
	var tw := Vector3(13.0, 0, lz)
	var th: float = 29.0  # [anvil-bases2] was 21
	var rw: float = 2.3  # the strip's width (was 1.5)
	var steps: Array[Callable] = [_steps_head(kit, root, stage, 1611, Vector3(12.0, 0, -19.5), tw + Vector3(0, th + 2.0, 0))]
	steps.append(func() -> void:
		var b := _b(stage, 1612, pal)
		vault_shed(b, x(Vector3(-17.0, 0, lz)), 36.0, 8.6, 4.6, 6, 6.0)
		AnvilKit.stack(b, x(Vector3(-39.0, 0, -18.5)), 27.0, 1.9, 9)
		node(b, root, "MillShed", pw))
	# The strip line: out of the shed's east end, up the looping tower, out in a long ribbon to
	# the coiler.
	steps.append(func() -> void:
		var b := _b(stage, 1613, pal)
		looping_tower(b, tw, th)
		var key: String = "rusty" if broken else "steel"
		var lay := Basis(Vector3.RIGHT, PI * 0.5)
		# Entry: a pinch-roll stand between the shed and the tower.
		var es := Vector3(5.5, 0, lz)
		for sz: float in [-1.0, 1.0]:
			b.box("paint:main", Vector3(1.0, 3.2, 0.4), x(es + Vector3(0, 1.6, sz * 1.1)), 0.05)
		for ry: float in [2.1, 2.9]:
			b.add("steel", KitMesh.bevel_cylinder(0.36, 2.0, 0.04, 12), Transform3D(lay, es + Vector3(0, ry, -1.0)))
		ribbon(b, Vector3(1.2, 2.5, lz), es + Vector3(0, 2.5, 0), 0.1, rw, key, 3)
		ribbon(b, es + Vector3(0, 2.5, 0), tw + Vector3(-1.9, 2.6, 0), 0.25, rw, key, 4)
		# Exit: from the tower's top down to the tension stand, then onto the coiler.
		var xs := Vector3(28.0, 0, lz)
		for sz2: float in [-1.0, 1.0]:
			b.box("paint:main", Vector3(1.2, 4.4, 0.4), x(xs + Vector3(0, 2.2, sz2 * 1.1)), 0.05)
		b.add("steel", KitMesh.bevel_cylinder(0.4, 2.0, 0.04, 12), Transform3D(lay, xs + Vector3(0, 4.0, -1.0)))
		if broken:
			# The ribbon tore: one end hangs off the tower, the other lies across the stand.
			ribbon(b, tw + Vector3(2.0, th - 0.6, 0), tw + Vector3(5.5, 7.0, 0), -1.2, rw, key, 6)
			ribbon(b, Vector3(22.5, 0.3, lz + 0.6), xs + Vector3(0, 4.4, 0), -0.9, rw, key, 5)
		else:
			ribbon(b, tw + Vector3(2.0, th - 0.6, 0), xs + Vector3(0, 4.42, 0), 2.6, rw, key, 12)
		var cl := Vector3(32.5, 0, lz)
		if not broken:
			ribbon(b, xs + Vector3(0, 4.42, 0), cl + Vector3(-0.2, 3.0, 0), 0.15, rw, key, 3)
		b.box("paint:accent", Vector3(2.6, 1.6, 0.5), x(cl + Vector3(0, 0.8, -1.3)), 0.06)
		b.box("paint:accent", Vector3(2.6, 1.6, 0.5), x(cl + Vector3(0, 0.8, 1.3)), 0.06)
		b.add(key, KitMesh.bevel_cylinder(1.35, 1.6, 0.05, 20), Transform3D(lay, cl + Vector3(0, 1.75, -0.8)))
		b.add("dark_steel", KitMesh.bevel_cylinder(0.5, 2.9, 0.03, 12), Transform3D(lay, cl + Vector3(0, 1.75, -1.45)))
		# [anvil-bases2] The festoon: a second strand leaves the tower's head and swings down the
		# east side from mast to mast, a bright ribbon over the coil yard (torn down when ruined).
		var masts: Array = [Vector3(37.0, 19.0, -15.0), Vector3(38.5, 14.0, 3.0), Vector3(36.0, 9.0, 20.0)]
		var prev: Vector3 = tw + Vector3(1.0, th + 0.3, 2.0)
		for mi2: int in masts.size():
			var mp: Vector3 = masts[mi2]
			var foot := Vector3(mp.x, 0, mp.z)
			b.box("concrete", Vector3(1.6, 0.7, 1.6), x(foot + Vector3(0, 0.35, 0)), 0.08)
			b.rod("paint:accent", foot + Vector3(0, 0.6, 0), mp, 0.26, 8)
			b.rod("dark_steel", mp + Vector3(-2.0, -0.1, 0), mp + Vector3(2.0, -0.1, 0), 0.1, 6)
			b.add("steel", KitMesh.bevel_cylinder(0.4, rw + 1.5, 0.04, 12), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), mp + Vector3(-(rw + 1.5) * 0.5, 0.35, 0)))
			if not broken:
				ribbon(b, prev, mp + Vector3(0, 0.78, 0), 2.2 + mi2 * 0.5, rw + 1.0, "steel", 12)
			elif mi2 == 0:
				ribbon(b, prev, prev.lerp(mp, 0.3) + Vector3(0, -12.0, 0), -2.0, rw, "rusty", 6)
			else:
				ribbon(b, mp + Vector3(0, 0.78, 0), Vector3(mp.x - 1.0, 0.3, mp.z - 5.0), -1.5, rw, "rusty", 5)
			prev = mp + Vector3(0, 0.78, 0)
		node(b, root, "StripLine", pw))
	steps.append(func() -> void:
		floor_node(root, stage, 1617, pal, "MillFloor", func(fb: KitMesh.Builder) -> void:
			fb.box("cinder", Vector3(17.0, 0.1, 25.0), x(Vector3(27.5, 0.0, 4.0)), 0.02)
			fb.box("cinder", Vector3(40.0, 0.1, 5.0), x(Vector3(17.0, 0.0, -29.0)), 0.02)
			fb.box("cinder", Vector3(9.0, 0.1, 24.0), x(Vector3(-27.0, 0.0, 7.0)), 0.02)))
	# The ribbon yard: narrow coils of strip on racks, slit strip hung to cure on a drying frame.
	steps.append(func() -> void:
		var b := _b(stage, 1614, pal)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1614
		var yard := Vector3(27.0, 0, 4.0)
		for row: int in 3:
			for k: int in 7:
				if rng.randf() < (0.35 if broken else 0.1):
					continue
				var p: Vector3 = yard + Vector3(-4.5 + row * 4.5, 0, -9.0 + k * 3.0)
				var key: String = "rusty" if broken and rng.randf() < 0.7 else "steel"
				for q: int in 3:
					coil(b, x(p + Vector3(-1.0 + q * 1.0, 0, 0), Vector3(0, rng.randf_range(-3, 3), 0)), rng.randf_range(0.7, 0.95), 0.34, key)
		if broken:
			for k2: int in 3:
				coil(b, x(Vector3(rng.randf_range(15, 22), 0, rng.randf_range(12, 22)), Vector3(0, rng.randf_range(0, 180), 0)), 0.9, 0.34, "rusty")
		# The drying frame: two A-frames and a top rail, ribbons draped over it.
		var fa := Vector3(-27.0, 0, -2.0)
		var fb := Vector3(-27.0, 0, 16.0)
		for p2: Vector3 in [fa, fb, (fa + fb) * 0.5]:
			for sx: float in [-1.0, 1.0]:
				b.rod("paint:accent", p2 + Vector3(sx * 1.6, 0.2, 0), p2 + Vector3(0, 5.6, 0), 0.14, 6)
				b.box("concrete", Vector3(0.8, 0.4, 0.8), x(p2 + Vector3(sx * 1.6, 0.2, 0)), 0.05)
		b.rod("paint:main", fa + Vector3(0, 5.6, 0), fb + Vector3(0, 5.6, 0), 0.12, 8)
		for k3: int in 9:
			if broken and k3 % 3 != 0:
				continue
			var z: float = lerpf(fa.z + 1.0, fb.z - 1.0, k3 / 8.0)
			var len_: float = rng.randf_range(2.6, 4.6)
			var skey: String = "rusty" if broken else ("steel" if k3 % 3 != 1 else "paint:accent")
			for sx2: float in [-1.0, 1.0]:
				b.box(skey, Vector3(0.03, len_, 0.5), x(Vector3(fa.x + sx2 * 0.14, 5.6 - len_ * 0.5, z), Vector3(0, 0, sx2 * 2.0)), 0.0)
		_clutter_spots(b, [Vector3(-14, 0, 14), Vector3(-6, 0, 22), Vector3(8, 0, 21), Vector3(-19, 0, -9)], [Vector3(-13, 0, -12), Vector3(14, 0, 11)])
		if st == "restored":
			for k4: int in 3:
				_planter_line(b, x(Vector3(-24.0 + k4 * 7.0, 0, -19.0)), 3.2)
			_wall_garden(b, x(Vector3(-30.0, 0.5, -20.35)), 4.0, 3.4)
		node(b, root, "RibbonYard", pw))
	steps.append(func() -> void:
		AnvilKit.building(root, "tank_farm", stage, 1615, pal, Vector3(-30, 0, 28), 150.0, 0.95)
		_growth(root, stage, v, 1616, [[Vector3(-10, 0, 32), 170.0], [Vector3(10, 0, 32), 195.0], [Vector3(30, 0, 27), -60.0], [Vector3(-41, 0, 6), 0.0]]))
	steps.append_array(_dressing(kit, root, stage, r, 161))
	return steps


# --- blackglass_cut ----------------------------------------------------------------------------

## A straight slag bank along x (length l): cross-section prof [[p, y], ...] from the cut's
## floor (p = 0) outward along +z, tapering to the ground at both ends.
static func bank_mesh(l: float, prof: Array, seed_v: int) -> ArrayMesh:
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	nz.frequency = 0.09
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx: int = maxi(12, int(l / 1.4))
	var np: int = prof.size()
	for j: int in nx + 1:
		var u: float = float(j) / nx
		var px: float = -l * 0.5 + l * u
		var taper: float = smoothstep(0.0, 0.14, u) * smoothstep(1.0, 0.86, u)
		for i: int in np:
			var pr: Array = prof[i]
			var pp: float = float(pr[0]) + nz.get_noise_2d(px * 2.0, i * 9.0) * 0.5 * (1.0 if i > 1 else 0.3)
			var hh: float = float(pr[1]) * taper
			if i > 0 and i < np - 1:
				hh += nz.get_noise_2d(px * 3.0, 40.0 + i * 13.0) * 0.5 * taper
			st.set_uv(Vector2(px, hh))
			st.add_vertex(Vector3(px, hh - 0.25, pp))
	for j: int in nx:
		for i: int in np - 1:
			var a0: int = j * np + i
			var b0: int = (j + 1) * np + i
			for idx: int in [a0, b0, a0 + 1, a0 + 1, b0, b0 + 1]:
				st.add_index(idx)
	st.generate_normals()
	return st.commit()


## The glass face: a faceted sheet (flat shaded) l long and h high, leaning back by `lean`,
## its facets pushed out a little, its top edge broken.
static func glass_face_mesh(l: float, h: float, lean: float, seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var nx: int = int(l / 1.5)
	var ny: int = 8
	var grid: Array[Vector3] = []
	for j: int in nx + 1:
		var u: float = float(j) / nx
		var taper: float = smoothstep(0.0, 0.12, u) * smoothstep(1.0, 0.88, u)
		var top: float = h * taper * rng.randf_range(0.72, 1.0)
		for i: int in ny + 1:
			var f: float = float(i) / ny
			var y: float = top * f
			# Broad plates that step in and out, with small breaks across them.
			var plate: float = absf(sin(j * 0.71 + floorf(i / 3.0) * 2.3)) * 0.75
			var out: float = (plate + rng.randf_range(0.0, 0.38)) * (1.0 if i > 0 and i < ny else 0.3)
			grid.append(Vector3(-l * 0.5 + l * u + rng.randf_range(-0.42, 0.42) * (1.0 if j > 0 and j < nx else 0.0), y - 0.2, lean * f + out))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)  # glass breaks in flat faces: without this Godot rounds every edge
	for j: int in nx:
		for i: int in ny:
			var a: Vector3 = grid[j * (ny + 1) + i]
			var c: Vector3 = grid[(j + 1) * (ny + 1) + i]
			var d: Vector3 = grid[(j + 1) * (ny + 1) + i + 1]
			var e: Vector3 = grid[j * (ny + 1) + i + 1]
			# Clockwise from the cut, as Godot winds a front: a sheet is solid from its front only, and wound
			# the other way Lumi walked in through the glass and hung between it and the bank behind.
			var tris: Array = [a, d, c, a, e, d] if (i + j) % 2 == 0 else [a, e, c, c, e, d]
			for k: int in 6:
				if k % 3 == 0:  # every break its own shade: smoke, a little violet, a little rust
					var sh: float = rng.randf_range(0.42, 1.0)
					st.set_color(Color(sh, sh * rng.randf_range(0.82, 1.0), sh * rng.randf_range(0.78, 1.0)))
				st.add_vertex(tris[k])
	st.generate_normals()
	return st.commit()


## A shard of slag glass: a five-sided splinter with an off-centre point (flat shaded, unit
## height, about 0.5 across).
static func shard_mesh(variant: int) -> ArrayMesh:
	var key: String = "anvshard:%d" % variant
	if _mats.has(key):
		return _mats[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7700 + variant
	var base: Array[Vector3] = []
	var mid: Array[Vector3] = []
	for k: int in 5:
		var a: float = TAU * k / 5.0 + rng.randf_range(-0.3, 0.3)
		var rr: float = rng.randf_range(0.2, 0.32)
		base.append(Vector3(cos(a) * rr, -0.15, sin(a) * rr))
		mid.append(Vector3(cos(a) * rr * 0.8 + 0.05, rng.randf_range(0.45, 0.7), sin(a) * rr * 0.8))
	var tip := Vector3(rng.randf_range(-0.12, 0.16), 1.0, rng.randf_range(-0.1, 0.1))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)  # glass breaks in flat faces: without this Godot rounds every edge
	for k: int in 5:
		var k1: int = (k + 1) % 5
		for p: Vector3 in [base[k], mid[k], base[k1], base[k1], mid[k], mid[k1], mid[k], tip, mid[k1]]:
			st.add_vertex(p)
	st.generate_normals()
	var m: ArrayMesh = st.commit()
	_mats[key] = m
	return m


static func _blackglass_cut(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, v: Var) -> Array[Callable]:
	var r: float = AnvilSites.eff(stage, restoration)
	var pw: bool = stage >= 2
	var st: String = AnvilKit.kit_state(stage)
	var broken: bool = st == "broken"
	var pal: Dictionary = _pal(AnvilKit.FOUNDRY, v)
	var heat: float = 1.0 - 0.95 * smoothstep(0.1, 0.8, r)
	var zc: float = -27.0  # the cut's centre line
	var glass: Material = mat("blackglass_soot" if broken else "blackglass")
	var steps: Array[Callable] = [_steps_head(kit, root, stage, 1711, Vector3(0, 0, -17.0), Vector3(0, 14.5, -34.0))]
	# The cut: a high north bank and a low south bank (in two halves, the way in between them),
	# the slag run along its floor.
	steps.append(func() -> void:
		var m: ShaderMaterial = kit._terrain_material(0.75)
		m.set_shader_parameter("strata", 1.0)
		m.set_shader_parameter("ember", 0.4 * heat)
		m.set_shader_parameter("restore", r * 0.85)
		var north := MeshInstance3D.new()
		north.name = "BankNorth"
		north.mesh = bank_mesh(72.0, [[0.0, 0.0], [0.8, 4.6], [1.6, 9.2], [2.4, 13.4], [5.5, 14.0], [9.0, 8.5], [12.5, 3.0], [15.0, 0.0]], 1712)
		north.material_override = m
		north.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, zc - 4.5))
		root.add_child(north)
		for s: float in [-1.0, 1.0]:
			# [anvil-bases2] A floor of glass setts along the cut and in the cutters' yard.
			if s < 0.0:
				floor_node(root, stage, 1720, pal, "GlassFloor", func(fb: KitMesh.Builder) -> void:
					fb.box("cinder", Vector3(64.0, 0.1, 7.6), x(Vector3(0, 0.0, zc)), 0.02)
					fb.box("cinder", Vector3(10.0, 0.1, 9.0), x(Vector3(0, 0.0, zc + 8.0)), 0.02)
					fb.box("cinder", Vector3(16.0, 0.1, 20.0), x(Vector3(28.0, 0.0, 4.0)), 0.02))
			var south := MeshInstance3D.new()
			south.name = "BankSouth%d" % (0 if s < 0.0 else 1)
			south.mesh = bank_mesh(30.0, [[0.0, 0.0], [0.9, 2.4], [1.8, 4.2], [3.6, 4.4], [5.4, 2.2], [7.0, 0.0]], 1713 + int(s))
			south.material_override = m
			south.position = Vector3(s * 20.5, 0, zc + 4.5)
			root.add_child(south)
		var pts := PackedVector3Array()
		for k: int in 26:
			var t: float = float(k) / 25.0
			pts.append(Vector3(-30.0 + 60.0 * t, 0, zc + sin(t * 7.0) * 1.2))
		AnvilSites.lava_channel(kit, root, pts, 2.4, AnvilSites.lava_material(heat), 1714))
	# The glass face down the north wall, shards at its foot and along its crest.
	steps.append(func() -> void:
		var face := MeshInstance3D.new()
		face.name = "GlassFace"
		face.mesh = glass_face_mesh(62.0, 13.4, -2.3, 1715)  # [anvil-bases2] was 8.8 high
		face.material_override = glass
		face.position = Vector3(0, 0, zc - 4.15)
		root.add_child(face)
		var sb := Batch.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 1716
		var put := func(p: Vector3, hgt: float, lean_to: Vector3) -> void:
			var w: float = hgt * rng.randf_range(0.9, 1.5)
			var axis: Vector3 = Vector3(lean_to.z, 0, -lean_to.x).normalized() if lean_to.length() > 0.01 else Vector3.RIGHT
			var bs: Basis = Basis(axis, rng.randf_range(0.05, 0.45)) * Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(w, hgt, w))
			sb.add(shard_mesh(rng.randi() % 5), Transform3D(bs, p), glass)
		for k: int in 22:
			var px: float = -29.0 + k * 2.7 + rng.randf_range(-0.8, 0.8)
			put.call(Vector3(px, 0.0, zc - 3.6 + rng.randf_range(-0.4, 0.5)), rng.randf_range(1.6, 4.6), Vector3(0, 0, 1))
		for k2: int in 11:
			var px2: float = -26.0 + k2 * 5.2 + rng.randf_range(-1.0, 1.0)
			put.call(Vector3(px2, 13.2, zc - 8.0 + rng.randf_range(-1.0, 1.0)), rng.randf_range(3.4, 7.5), Vector3(0, 0, -1))
		for k3: int in 12:
			var s: float = -1.0 if k3 % 2 == 0 else 1.0
			var px3: float = s * rng.randf_range(7.0, 33.0)
			put.call(Vector3(px3, 0.0, zc + 3.7 + rng.randf_range(-0.3, 0.3)), rng.randf_range(0.9, 2.2), Vector3(0, 0, -1))
		# A cluster each side of the way in, like gateposts.
		for s2: float in [-1.0, 1.0]:
			for q: int in 4:
				put.call(Vector3(s2 * (5.6 + q * 0.9), 0.0, zc + 7.5 + q * 1.3), 5.4 - q * 1.0, Vector3(s2, 0, 0))
		# [anvil-bases2] Glass teeth round the yard's rim, in clusters with ways out between them.
		for cl: int in 6:
			var ca: float = deg_to_rad([14.0, 58.0, 82.0, 100.0, 122.0, 166.0][cl])
			for q2: int in 4:
				var aa: float = ca + (q2 - 1.5) * 0.045
				var rr2: float = 42.0 + rng.randf_range(-1.5, 1.5)
				put.call(Vector3(cos(aa) * rr2, 0.0, sin(aa) * rr2), rng.randf_range(2.6, 6.2), Vector3(cos(aa), 0, sin(aa)))
		# Cut blocks stacked by the derrick, one on the hook.
		var by := Vector3(27.0, 0, 6.0)
		for k4: int in 20:
			var bp: Vector3 = by + Vector3((k4 % 4) * 2.3 - 2.3, 0.95 + (k4 / 12) * 1.85, (k4 / 4 % 3) * 2.4)
			sb.add(AnvilProps.bevel_box(Vector3(2.0, 1.8, 2.1)), Transform3D(Basis(Vector3.UP, rng.randf_range(-0.08, 0.08)), bp), glass)
		if not broken:
			sb.add(AnvilProps.bevel_box(Vector3(2.0, 1.8, 2.1)), Transform3D(Basis(Vector3.UP, 0.4), Vector3(20.0, 5.3, 3.5)), glass)
		sb.flush(root))
	# The cutters' yard: a guyed derrick, a wire saw frame over a block, the winch hut.
	steps.append(func() -> void:
		var b := _b(stage, 1717, pal)
		var dk := Vector3(27.0, 0, -2.0)
		var mast_top: Vector3 = dk + Vector3(0, 19.0, 0)
		var boom_tip := Vector3(20.0, 15.0, 3.5) if not broken else Vector3(18.5, 2.2, 5.0)
		b.box("concrete", Vector3(2.4, 0.7, 2.4), x(dk + Vector3(0, 0.35, 0)), 0.08)
		b.rod("paint:accent", dk + Vector3(0, 0.6, 0), mast_top, 0.36, 8)
		b.rod("paint:accent" if not broken else "rusty", dk + Vector3(0, 1.4, 0), boom_tip, 0.28, 8)
		for g: Vector3 in [Vector3(38.0, 0.2, -8.0), Vector3(36.0, 0.2, 6.0), Vector3(20.0, 0.2, -11.0)]:
			b.rod("steel", mast_top, g, 0.04, 4)
			b.box("concrete", Vector3(1.0, 0.5, 1.0), x(g + Vector3(0, 0.1, 0)), 0.05)
		if not broken:
			b.rod("steel", mast_top, boom_tip, 0.04, 4)
			b.rod("rubber", boom_tip, Vector3(boom_tip.x, 6.3, boom_tip.z), 0.035, 4)
			b.box("hazard", Vector3(0.6, 0.5, 0.4), x(Vector3(boom_tip.x, 6.5, boom_tip.z)), 0.05)
		# Wire saw: two posts with wheels, a beam, the wire down through a block.
		var sw := Vector3(-27.0, 0, 6.0)
		for sz: float in [-1.0, 1.0]:
			b.box("paint:main", Vector3(0.5, 4.6, 0.5), x(sw + Vector3(0, 2.3, sz * 3.0)), 0.05)
			b.add("paint:accent", ring(0.7, 0.85, 0.0, 0.14, 16), Transform3D(Basis(Vector3.FORWARD, PI * 0.5), sw + Vector3(0.35, 3.9, sz * 3.0)))
		b.box("dark_steel", Vector3(0.4, 0.4, 6.6), x(sw + Vector3(0, 4.7, 0)), 0.04)
		if not broken:
			b.rod("steel", sw + Vector3(0.42, 3.2, -3.0), sw + Vector3(0.42, 3.2, 3.0), 0.02, 4)
		b.box("concrete", Vector3(2.6, 0.4, 3.4), x(sw + Vector3(0.4, 0.2, 0)), 0.05)
		brick_block(b, x(Vector3(30.0, 0, -12.0), Vector3(0, -90, 0)), Vector3(5.6, 3.4, 4.2), {"roof": "gable", "roof_key": "roofing", "door": 1.2, "win_n": 2, "win_rows": [2.1], "win": Vector2(0.9, 1.1), "roof_hole": true})
		_clutter_spots(b, [Vector3(-14, 0, 14), Vector3(-6, 0, 22), Vector3(10, 0, 22), Vector3(17, 0, 12)], [Vector3(-12.5, 0, -11.5), Vector3(12.5, 0, -11.5)])
		if st == "restored":
			for s: float in [-1.0, 1.0]:
				KitProps.planter(b, x(Vector3(s * 16.0, 4.05, zc + 7.6)), 3.2, "restored")
				KitProps.planter(b, x(Vector3(s * 26.0, 4.05, zc + 7.6)), 3.2, "restored")
				b.add("trim:warm", KitMesh.bevel_box(Vector3(16.0, 0.04, 0.04), 0.01), x(Vector3(s * 21.0, 4.2, zc + 8.4)))
		node(b, root, "CutYard", pw))
	steps.append(func() -> void:
		var sb := Batch.new()
		sb.add(AnvilProps.bevel_box(Vector3(2.0, 1.8, 2.6)), Transform3D(Basis(Vector3.UP, 0.05), Vector3(-26.6, 1.3, 6.0)), glass)
		sb.flush(root)
		AnvilKit.building(root, "machine_housing", stage, 1718, pal, Vector3(30, 0, 24), -130.0, 1.1)
		_growth(root, stage, v, 1719, [[Vector3(-30, 0, 22), 60.0], [Vector3(8, 0, 32), 160.0], [Vector3(-10, 0, 33), 175.0], [Vector3(-22.0, 13.4, zc - 9.0), 0.0]], "module_small"))
	steps.append_array(_dressing(kit, root, stage, r, 171))
	return steps

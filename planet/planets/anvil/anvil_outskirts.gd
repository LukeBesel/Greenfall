class_name AnvilOutskirts
extends RefCounted
## [anvil-outskirts] The foundry land between Anvil's bases: what the Ledger left behind on the
## way from one works to the next. Self-contained (reads the Anvil kit, edits nothing shared), so
## the game's layer for the globe (anvil_outskirts_field.gd, made by hook() below) uses it with four calls:
##
##   AnvilOutskirts.plan(dist_m, seed, base_r_a, base_r_b)   pure data: which piece goes where
##   AnvilOutskirts.place(a, b, entry, radius)               entry -> Transform3D (flat or globe)
##   AnvilOutskirts.build(parent, piece, seed, restoration, opts)   one piece as a Node3D
##   AnvilOutskirts.colliders(piece, seed, restoration)      its boxes, without making a node
## (and add() / lamp() for a layer that batches a patch of land itself).
##
## Pieces (local +Y up, long axis +X, the front faces +Z, origin on the ground):
##   ore_rail        24 m of ore line on a ballast bed, a milepost, a stack of spare sleepers
##   derailed_wagon  the same line with a hopper wagon off the rails and its spilled ore
##   pipeline        24 m of slurry main on three trestles
##   leaking_joint   the same main with a parted joint, a valve, a drip pool and a catch drum
##   concrete_road   24 m of cracked concrete slab road with a bent lamp
##   lorry_shell     the same road with a stripped flatbed lorry at the verge
##   pylon_row       two lattice pylons 24 m apart with sagging lines
##   slag_heap       a tipped slag heap with a tipping track on a ramp and a pot car
##   cottage_row     three brick workers' cottages with a washing line at the gable end
##   pump_shed       a brick pump shed piped to a water tank on a stand
##   scrap_yard      a sheet fence with a gate, a gate cabin and stacked scrap behind
##   settling_pond   a concrete settling pond, dry, with its inlet pipe and depth post
##   signal_box      a brick and glass signal cabin with outside stairs and a semaphore post
##   chimney_stump   the stump of a brick chimney and the length that fell
##   notice_board    the company notice board under its little roof
## The big and the wild ones, built in anvil_landmarks.gd: viaduct, gasholder, tall_stack, headframe,
## ore_bunker, ropeway (tall: they break the horizon), coke_ovens, steam_shovel, basalt_crag,
## lava_ridge, boulders. round_plan() puts them round every base, off the ways.
##
## State: restoration 0..1 is the mean cleanliness of the land round the piece. It is shown in
## three looks (band()): derelict (< 0.34: rust, soot, things fallen), mended (< 0.75: stood back
## up, patched, lichen starting) and restored (rust cleaned, lichen and red-leaf scrub, lamps
## lit). A caller rebuilds a piece only when band() changes.
##
## Cost: every piece is ONE MeshInstance3D of 1-17 surfaces (one per material) plus at most one
## small light when restored. Meshes are cached per (piece, look, far, seed % VARIANTS), so a
## hundred rail lengths share four meshes, and the materials are shared by every piece: a patch
## of land merged with PropBatch (add(), below) draws in about 15 calls however many pieces
## stand on it. opts {"far": true} drops bolts, braces, plants, glass and litter for distant
## copies. Worst variant, triangles near / far (preview: --outskirts-stats):
##                    derelict       mended         restored
##   ore_rail          596 /  166     866 /  166    1748 /  166
##   derailed_wagon   4798 /  342    4992 /  284    6762 /  308
##   pipeline         1268 /  236     918 /  236    1422 /  236
##   leaking_joint    2104 /  508    1708 /  540    3194 /  516
##   concrete_road    1872 /  304    2298 /  328    3474 /  376
##   lorry_shell      3376 /  628    4014 /  728    5870 /  764
##   pylon_row        2562 / 1090    2856 /  904    3640 /  968
##   slag_heap        4342 /  808    5164 /  808    7006 /  916
##   cottage_row      4350 /  268    4494 /  292    7884 /  292
##   pump_shed        5492 /  192    5142 /  192    5850 /  192
##   scrap_yard       4334 /  444    3696 /  444    3826 /  552
##   settling_pond    1272 /  148    1188 /  168    3036 /  148
##   signal_box       2440 /  258    2430 /  258    3000 /  258
##   chimney_stump     538 /  386     898 /  386    2160 /  418
##   notice_board      120 /  108     294 /  108     786 /  216
##   viaduct          4038 / 1612    4150 / 1568    7138 / 1892
##   gasholder       13766 / 3142   14222 / 3238   12406 / 2292
##   tall_stack       6634 / 2560    6850 / 2576    7070 / 2172
##   headframe        9460 / 2840    9498 / 2912    9868 / 2660
##   ore_bunker       2862 / 1108    3094 / 1100    5064 / 1044
##   ropeway          6236 / 2052    8010 / 2418    9514 / 2482
##   coke_ovens      11360 / 1940   11286 / 1778   15102 / 1758
##   steam_shovel     3176 / 1254    3300 / 1230    4772 / 1374
##   basalt_crag      6592 / 4496    6592 / 4496    8992 / 4496
##   lava_ridge       6508 / 2308    6508 / 2308    8236 / 2308
##   boulders         2244 / 1188    2532 / 1188    3300 / 1188
## Colliders are plain boxes: every gap between two boxes of a piece is either closed (they
## touch) or at least GAP_M wide, and no piece has a pocket (tests/test_anvil_outskirts.gd floods
## each piece's free space from outside). Rails, road slabs and pipes overhead have no box.

const PIECES: Array[String] = ["ore_rail", "derailed_wagon", "pipeline", "leaking_joint", "concrete_road",
	"lorry_shell", "pylon_row", "slag_heap", "cottage_row", "pump_shed", "scrap_yard", "settling_pond",
	"signal_box", "chimney_stump", "notice_board",
	# The big and the wild ones (anvil_landmarks.gd).
	"viaduct", "gasholder", "tall_stack", "headframe", "ore_bunker", "ropeway", "coke_ovens", "steam_shovel",
	"basalt_crag", "lava_ridge", "boulders"]
## Footprint (m along X, m along Z, centred on the origin): everything the piece draws that
## stands on the ground; junk keeps off it and the plan keeps footprints apart.
const SIZE: Dictionary = {
	"ore_rail": Vector2(24.0, 4.0), "derailed_wagon": Vector2(24.0, 9.0), "pipeline": Vector2(24.0, 3.4),
	"leaking_joint": Vector2(24.0, 5.0), "concrete_road": Vector2(24.0, 8.4), "lorry_shell": Vector2(24.0, 12.0),
	"pylon_row": Vector2(28.0, 6.0), "slag_heap": Vector2(27.0, 12.0), "cottage_row": Vector2(21.0, 14.0),
	"pump_shed": Vector2(12.0, 6.0), "scrap_yard": Vector2(23.0, 6.5), "settling_pond": Vector2(15.0, 10.0),
	"signal_box": Vector2(13.0, 7.0), "chimney_stump": Vector2(12.0, 5.6), "notice_board": Vector2(3.4, 1.6),
	"viaduct": Vector2(40.0, 7.0), "gasholder": Vector2(23.0, 23.0), "tall_stack": Vector2(24.0, 12.0),
	"headframe": Vector2(25.0, 11.5), "ore_bunker": Vector2(36.0, 9.5), "ropeway": Vector2(43.0, 6.5),
	"coke_ovens": Vector2(31.0, 13.6), "steam_shovel": Vector2(18.0, 8.0), "basalt_crag": Vector2(19.0, 13.0),
	"lava_ridge": Vector2(21.0, 9.0), "boulders": Vector2(8.0, 6.5),
}
## Pieces that tile end to end at LINE_STEP (their lane in the plan).
const LINE: Dictionary = {"ore_rail": "rail", "derailed_wagon": "rail", "pipeline": "pipe", "leaking_joint": "pipe",
	"concrete_road": "road", "lorry_shell": "road"}
const LINE_STEP: float = 24.0
## Triangle ceilings per piece, near and far (the test holds every look and variant to them).
## For scale: a hub yard is about 380k-440k triangles in about 70 draws (site_preview --anvil-stats).
const BUDGET: Dictionary = {
	"ore_rail": [1800, 250], "derailed_wagon": [7200, 450], "pipeline": [1600, 320], "leaking_joint": [3200, 650],
	"concrete_road": [3500, 450], "lorry_shell": [6000, 900], "pylon_row": [3900, 1200], "slag_heap": [7600, 2500],
	"cottage_row": [8000, 400], "pump_shed": [6200, 300], "scrap_yard": [4900, 650], "settling_pond": [3100, 250],
	"signal_box": [3300, 350], "chimney_stump": [2400, 600], "notice_board": [900, 300],
	"viaduct": [8200, 2000], "gasholder": [14400, 3400], "tall_stack": [7600, 2700], "headframe": [10300, 3000],
	"ore_bunker": [5600, 1200], "ropeway": [9700, 2600], "coke_ovens": [16200, 2100], "steam_shovel": [5000, 1500],
	"basalt_crag": [9500, 4500], "lava_ridge": [8700, 2500], "boulders": [3500, 1300],
}
const MAX_SURFACES: int = 17
const VARIANTS: int = 4
## Narrowest way a robot or Lumi is ever asked to use between two boxes (Hinterland's is 2.2).
const GAP_M: float = 2.4
## Boxes reach this far under the ground so a piece on a gentle slope has no gap beneath it.
const SINK_M: float = 1.3
## Rise across a footprint a placer should accept (footings and beds reach SINK_M down).
const MAX_SLOPE_M: float = 1.2
const DERELICT: int = 0
const MENDED: int = 1
const RESTORED: int = 2
## The foundry palette, quieter: oxblood and ochre in place of signal red and amber.
const OUT_PALETTE: Dictionary = {"main": "#5b4c44", "accent": "#8e3a2c", "pipe": "#a8782e", "rail": "#8a6a2a", "pole": "#3a3330",
	"crate": "#6d7a35", "barrel": "#8e3a2c", "trim_cool": "warm"}
## Anvil's palette if data/planets.json cannot be read (same numbers).
const PALETTE: Dictionary = {"dust": [0.56, 0.2, 0.1], "soot": [0.06, 0.05, 0.045], "lichen": [0.44, 0.54, 0.3],
	"redleaf": [0.62, 0.12, 0.1], "green": [0.3, 0.52, 0.2], "line": [1.0, 0.88, 0.7]}
const RUSTS: Array[String] = ["paint:main", "paint:accent", "paint:pipe", "paint:pole", "paint:rail"]
const OWN_KEYS: Array[String] = ["ballast", "slag", "mud", "road", "lichen", "redleaf", "cloth", "iron", "sheet", "basalt", "crust", "cast", "soot"]
const LAND_SHADER := preload("res://planet/planets/anvil/anvil_land.gdshader")
const HUB_KEYS: Array[String] = ["brick", "roofing", "slate", "cobble", "water"]

static var _cache: Dictionary = {}
static var _mats: Dictionary = {}


## What one built look of a piece is: its mesh (materials on the surfaces), boxes and lamp.
class Built:
	extends RefCounted
	var mesh: ArrayMesh
	var boxes: Array[Dictionary] = []
	var lights: Array[Dictionary] = []
	var tris: int = 0
	var surfaces: int = 0


## Working state while one piece is assembled.
class Ctx:
	extends RefCounted
	var b: KitMesh.Builder
	var rng := RandomNumberGenerator.new()
	var band: int = 0
	var far: bool = false
	var variant: int = 0
	var boxes: Array[Dictionary] = []
	var st: String = "broken"
	var derelict: bool = true
	var restored: bool = false

	## Light parts. The kit's bevelled box is 300 triangles and its rod 120: right for a hub's
	## hero pieces, too dear for a fence sheet or a sleeper repeated along a kilometre of line.
	## bx is a plain 12-triangle box unless `fine` (near copies only: the bevelled kit box).
	## Paint is long gone from the ironwork on derelict land. The kit's broken paint and rust both
	## read as pale cream under Anvil's suns, so structural paint becomes "iron" there: dark oxide.
	func pk(key: String) -> String:
		return "iron" if derelict and key in AnvilOutskirts.RUSTS else key

	func bx(key: String, size: Vector3, t: Transform3D = Transform3D.IDENTITY, bevel: float = -1.0, fine: bool = false) -> void:
		key = pk(key)
		if fine and not far:
			b.box(key, size, t, bevel)
		else:
			b.add(key, AnvilOutskirts.plain_box(size), t)

	func rod(key: String, a: Vector3, e: Vector3, radius: float, sides: int = 6) -> void:
		var d: Vector3 = e - a
		if d.length() < 0.001:
			return
		b.add(pk(key), AnvilOutskirts.plain_cyl(radius, d.length(), mini(sides, 4) if far else sides), KitMesh.look_y(a, d))

	## A cylinder standing on t's origin (axis +Y).
	func cyl(key: String, radius: float, height: float, t: Transform3D = Transform3D.IDENTITY, _bevel: float = 0.0, sides: int = 12) -> void:
		b.add(pk(key), AnvilOutskirts.plain_cyl(radius, height, mini(sides, 8) if far else sides), t)

	## A box collider: centre (x, z), size (along x, along z), height above ground, yaw (rad).
	func box(cx: float, cz: float, w: float, d: float, h: float, yaw: float = 0.0) -> void:
		boxes.append({"pos": Vector3(cx, (h - AnvilOutskirts.SINK_M) * 0.5, cz), "size": Vector3(w, h + AnvilOutskirts.SINK_M, d), "yaw": yaw})


# --- The interface --------------------------------------------------------------------------

## The look a restoration shows: 0 derelict, 1 mended, 2 restored.
static func band(restoration: float) -> int:
	return DERELICT if restoration < 0.34 else (MENDED if restoration < 0.75 else RESTORED)


static func has(piece: String) -> bool:
	return piece in PIECES


static func footprint(piece: String) -> Vector2:
	return SIZE.get(piece, Vector2(4, 4))


## One piece under `parent` at its origin. opts: far (bool, fewer triangles), colliders (bool,
## default true: a StaticBody3D "Colliders" on layer 1), lights (bool, default true: the one
## warm lamp of a restored piece), shadows (bool, default not far).
static func build(parent: Node3D, piece: String, seed_v: int, restoration: float, opts: Dictionary = {}) -> Node3D:
	var far: bool = bool(opts.get("far", false))
	var bt: Built = built(piece, seed_v, restoration, far)
	var root := Node3D.new()
	root.name = "Outskirts_" + piece
	root.set_meta("piece", piece)
	root.set_meta("band", band(restoration))
	root.set_meta("seed", seed_v)
	if parent:
		parent.add_child(root)
	if bt == null:
		return root
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = bt.mesh
	mi.set_meta("no_collide", true)  # its boxes are its collision (SitePrefab would trimesh it)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(opts.get("shadows", not far)) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	if bool(opts.get("lights", true)) and not far:
		for l: Dictionary in bt.lights:
			var o := OmniLight3D.new()
			o.position = l["pos"]
			o.light_color = l.get("color", Color(1.0, 0.8, 0.55))
			o.omni_range = float(l.get("range", 7.0))
			o.light_energy = float(l.get("energy", 1.2))
			o.shadow_enabled = false
			root.add_child(o)
	if bool(opts.get("colliders", true)) and not bt.boxes.is_empty():
		var body := StaticBody3D.new()
		body.name = "Colliders"
		root.add_child(body)
		for bx: Dictionary in bt.boxes:
			var cs := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = bx["size"]
			cs.shape = shape
			cs.transform = Transform3D(Basis(Vector3.UP, float(bx["yaw"])), bx["pos"])
			body.add_child(cs)
	return root


## For a batched patch of land: the piece as one bare MeshInstance3D at `xf` under `container`
## (no name, no children, materials on the mesh), which PropBatch.merge(container) folds into one
## mesh per material with its neighbours. The caller adds colliders() and lamp() itself.
static func add(container: Node3D, piece: String, seed_v: int, restoration: float, xf: Transform3D, far: bool = false) -> MeshInstance3D:
	var bt: Built = built(piece, seed_v, restoration, far)
	if bt == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = bt.mesh
	mi.transform = xf
	mi.set_meta("no_collide", true)
	container.add_child(mi)
	return mi


## The piece's one lamp when restored, in its own frame: {pos, color, range, energy}, or {}.
static func lamp(piece: String, seed_v: int, restoration: float) -> Dictionary:
	var bt: Built = built(piece, seed_v, restoration, false)
	return bt.lights[0] if bt and not bt.lights.is_empty() else {}


## The piece's boxes in its own frame: [{pos: Vector3 centre, size: Vector3, yaw: float}].
static func colliders(piece: String, seed_v: int, restoration: float) -> Array[Dictionary]:
	var bt: Built = built(piece, seed_v, restoration, true)
	return bt.boxes if bt else ([] as Array[Dictionary])


## The cached look (mesh with materials, boxes, lamp, counts). Null for an unknown piece.
static func built(piece: String, seed_v: int, restoration: float, far: bool = false) -> Built:
	if not has(piece):
		push_warning("AnvilOutskirts: unknown piece " + piece)
		return null
	var bd: int = band(restoration)
	var variant: int = absi(seed_v) % VARIANTS
	var key: String = "%s:%d:%d:%d" % [piece, bd, 1 if far else 0, variant]
	if _cache.has(key):
		return _cache[key]
	var c := Ctx.new()
	c.band = bd
	c.far = far
	c.variant = variant
	# Kit wear: broken while derelict, then "repaired" for good. Cleaned land is used and patched,
	# never factory new: restored adds growth and light, not gloss.
	c.st = "broken" if bd == DERELICT else "repaired"
	c.derelict = bd == DERELICT
	c.restored = bd == RESTORED
	c.rng.seed = hash(piece) ^ (variant * 2654435761 + 97)
	c.b = KitMesh.Builder.new(int(c.rng.seed & 0x7fffffff), OUT_PALETTE, c.st)
	if piece in AnvilLandmarks.PIECES:
		AnvilLandmarks.build(piece, c)
	else:
		Callable(AnvilOutskirts, "_p_" + piece).call(c)
	var bt := Built.new()
	bt.mesh = c.b.commit()
	bt.boxes = c.boxes
	bt.tris = c.b.tri_count()
	bt.surfaces = bt.mesh.get_surface_count()
	for s: int in bt.surfaces:
		var k: String = bt.mesh.surface_get_name(s)
		bt.mesh.surface_set_material(s, mat(k, c.derelict, c.restored) if (k in OWN_KEYS or k in HUB_KEYS) else KitMat.for_key(k, c.st, c.restored, c.b.palette))
	if c.restored and not c.b.lights.is_empty():
		var l: Dictionary = c.b.lights[0]
		var reach: Vector2 = lamp_reach((l["pos"] as Vector3).y)
		bt.lights.append({"pos": l["pos"], "color": pal("line"), "range": reach.x, "energy": reach.y})
	_cache[key] = bt
	return bt


## Range (m) and energy of a lamp whose light hangs `height` m up. The light has to arrive on the ground:
## 7 m at 1.1, right for a lamp over a door, left the road under a five metre post dark.
static func lamp_reach(height: float) -> Vector2:
	return Vector2(clampf(height * 2.5, 7.0, 13.0), clampf(height * height * 0.2, 1.1, 6.0))


## Whether that look's mesh is already made (built() would not have to build it).
static func is_built(piece: String, seed_v: int, restoration: float, far: bool = false) -> bool:
	return _cache.has("%s:%d:%d:%d" % [piece, band(restoration), 1 if far else 0, absi(seed_v) % VARIANTS])


static func clear_cache() -> void:
	_cache.clear()
	_mats.clear()


## {tris, surfaces, boxes, lights} of one look, for budgets and the preview's table.
static func cost(piece: String, seed_v: int, restoration: float, far: bool = false) -> Dictionary:
	var bt: Built = built(piece, seed_v, restoration, far)
	return {"tris": bt.tris, "surfaces": bt.surfaces, "boxes": bt.boxes.size(), "lights": bt.lights.size()} if bt else {}


static func pal(key: String) -> Color:
	var p: Dictionary = PlanetCfg.value("anvil", "palette", {}) if PlanetCfg.has("anvil") else {}
	var a: Array = p.get(key, PALETTE.get(key, [0.5, 0.5, 0.5]))
	return Color(float(a[0]), float(a[1]), float(a[2]))


## One material of anvil_land.gdshader over a Poly Haven texture set. look: uniforms by name.
static func _land(id: String, uv_scale: float, tint: Color, look: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LAND_SHADER
	m.set_shader_parameter("tex_diff", AssetLib.tex(id, "diff"))
	m.set_shader_parameter("tex_nor", AssetLib.tex(id, "nor_gl"))
	m.set_shader_parameter("tex_arm", AssetLib.tex(id, "arm"))
	m.set_shader_parameter("uv_scale", uv_scale)
	m.set_shader_parameter("tint", tint)
	for k: String in look:
		m.set_shader_parameter(k, look[k])
	return m


## Materials the kit has no key for. Sooted and streaked while derelict; lichen sits on what faces up
## once the land is restored.
static func mat(key: String, soot: bool, grown: bool = false) -> Material:
	var id: String = key + ("_soot" if soot else ("_grown" if grown else ""))
	if _mats.has(id):
		return _mats[id]
	var m: Material
	var st: float = 0.42 if soot else 0.24
	var fs: float = 0.45 if soot else 0.25
	var ds: float = 0.65 if soot else (0.12 if grown else 0.35)
	var mo: float = 0.75 if grown else (0.0 if soot else 0.2)
	match key:
		"brick":
			m = _land("red_brick", 0.5, Color(0.6, 0.43, 0.37) if soot else Color(0.8, 0.55, 0.46),
				{"flat_faces": true, "part_var": 0.22, "streaks": st, "foot_soot": fs, "dust_amt": ds, "moss_amt": mo})
		"roofing":
			m = _land("rusted_shutter", 0.35, Color(0.72, 0.55, 0.48), {"flat_faces": true, "turned": true, "part_var": 0.25, "streaks": st, "foot_soot": 0.0, "dust_amt": ds, "metal": 0.4}) if soot \
				else _land("corrugated_iron", 0.35, Color(0.62, 0.5, 0.43), {"flat_faces": true, "part_var": 0.2, "streaks": st, "foot_soot": 0.0, "dust_amt": ds, "moss_amt": mo * 0.5})
		"slate":
			m = _land("painted_metal_shutter", 0.7, Color(0.3, 0.28, 0.29) if soot else Color(0.38, 0.38, 0.42),
				{"flat_faces": true, "part_var": 0.22, "streaks": st, "foot_soot": 0.0, "dust_amt": ds, "moss_amt": mo})
		"sheet":
			# Fence sheet: old corrugated iron in every look (clean roofing read as new cream panels).
			m = _land("rusted_shutter", 0.35, Color(0.7, 0.56, 0.5), {"flat_faces": true, "turned": true, "part_var": 0.35, "streaks": 0.4, "foot_soot": fs, "dust_amt": ds, "metal": 0.4})
		"iron":
			m = _land("rusty_metal_02", 0.5, Color(0.46, 0.35, 0.3) if soot else Color(0.5, 0.4, 0.35),
				{"part_var": 0.4, "streaks": 0.4, "foot_soot": 0.35, "dust_amt": ds * 0.8, "metal": 0.25, "rough": 0.95})
		"cobble", "water":
			m = AnvilHubs.mat(key + ("_soot" if soot else ""))
		"ballast":
			m = AssetLib.pbr_material("rubble", 0.35, Color(0.4, 0.34, 0.31) if soot else Color(0.5, 0.46, 0.43), true)
		"slag":
			m = _land("quarry_wall", 0.22, Color(0.42, 0.36, 0.35) if soot else Color(0.52, 0.46, 0.44),
				{"part_var": 0.3, "streaks": 0.15, "foot_soot": 0.2, "dust_amt": ds * 0.7, "moss_amt": mo * 0.8})
		"basalt":
			m = _land("quarry_wall", 0.3, Color(0.4, 0.4, 0.44) if soot else Color(0.5, 0.5, 0.54),
				{"flat_faces": true, "part_var": 0.4, "streaks": 0.4, "foot_soot": 0.35, "dust_amt": ds, "moss_amt": mo * 1.2})
		"crust":
			# Basalt that has only just set: fine cracks still glow in it, less on mended land, none once restored.
			m = _land("quarry_wall", 0.3, Color(0.4, 0.4, 0.44) if soot else Color(0.5, 0.5, 0.54),
				{"flat_faces": true, "part_var": 0.4, "streaks": 0.4, "foot_soot": 0.35, "dust_amt": ds, "moss_amt": mo * 1.2,
				"crack": 1.0, "crack_glow": 0.6 if soot else (0.0 if grown else 0.22)})
		"cast":
			m = _land("dirty_concrete", 0.3, Color(0.52, 0.48, 0.45) if soot else Color(0.72, 0.69, 0.65),
				{"flat_faces": true, "part_var": 0.2, "streaks": st * 1.2, "foot_soot": fs, "dust_amt": ds, "moss_amt": mo})
		"road":
			m = _land("dirty_concrete", 0.22, Color(0.52, 0.47, 0.44) if soot else Color(0.7, 0.67, 0.63),
				{"flat_faces": true, "part_var": 0.3, "streaks": 0.1, "foot_soot": 0.0, "dust_amt": ds * 0.45, "moss_amt": mo * 0.6})
		"soot":
			# The dark behind an opening.
			var dk := StandardMaterial3D.new()
			dk.albedo_color = Color(0.018, 0.015, 0.014)
			dk.roughness = 1.0
			dk.metallic_specular = 0.1
			m = dk
		"mud":
			m = AssetLib.pbr_material("mud_cracked_dry_03", 0.3, Color(0.62, 0.5, 0.42).lerp(pal("dust"), 0.2), true)
		"road":
			m = AssetLib.pbr_material("dirty_concrete", 0.22, Color(0.62, 0.56, 0.52) if soot else Color(0.78, 0.75, 0.71), true)
		"lichen", "redleaf", "cloth":
			var s := StandardMaterial3D.new()
			s.roughness = 0.95
			if key == "lichen":
				s.albedo_color = pal("lichen").lerp(Color(0.45, 0.47, 0.4), 0.35).darkened(0.1)
			elif key == "redleaf":
				s.albedo_color = pal("redleaf").darkened(0.12)
				s.vertex_color_use_as_albedo = true
				s.cull_mode = BaseMaterial3D.CULL_DISABLED
				s.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
				s.backlight_enabled = true
				s.backlight = Color(0.16, 0.04, 0.03)
			else:
				s.albedo_color = Color(0.34, 0.3, 0.27) if soot else Color(0.8, 0.77, 0.7)
				s.cull_mode = BaseMaterial3D.CULL_DISABLED
			m = s
	_mats[id] = m
	return m


# --- Shared small parts ---------------------------------------------------------------------

static func x(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot_deg)


## A plain box in the kit's vertex format (position, normal, colour = edge mask / AO / seed, uv).
static func plain_box(size: Vector3) -> Array:
	return KitMesh._prim("anvout_box:%.3f,%.3f,%.3f" % [size.x, size.y, size.z], func() -> Array:
		var v := PackedVector3Array()
		var nn := PackedVector3Array()
		var cc := PackedColorArray()
		var uv := PackedVector2Array()
		var idx := PackedInt32Array()
		var h: Vector3 = size * 0.5
		for f: Array in [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.BACK, Vector3.UP], [Vector3.UP, Vector3.BACK, Vector3.RIGHT],
				[Vector3.DOWN, Vector3.RIGHT, Vector3.BACK], [Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]:
			var n: Vector3 = f[0]
			var u: Vector3 = f[1]
			var w: Vector3 = f[2]
			var base: int = v.size()
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var p: Vector3 = (n + u * q.x + w * q.y) * h
				v.append(p)
				nn.append(n)
				cc.append(Color(0.0, 0.82 if p.y < 0.0 else 1.0, 0.0))
				uv.append(Vector2(absf((u * h).dot(u)) * (q.x + 1.0), absf((w * h).dot(w)) * (q.y + 1.0)))
			for k: int in [0, 2, 1, 0, 3, 2]:
				idx.append(base + k)
		return [v, nn, cc, uv, idx])


## A plain capped cylinder (0..height along +Y): 4 triangles a side.
static func plain_cyl(radius: float, height: float, sides: int) -> Array:
	var e: float = 1.0 if radius < 0.1 else 0.0
	return KitMesh.lathe(PackedVector3Array([Vector3(0, 0, e), Vector3(radius, 0, 1), Vector3(radius, height, 1), Vector3(0, height, e)]), sides)


## A tipped heap (AnvilProps.slag_mesh) as builder parts: unit radius, about 0.9 high.
static func heap_prim(variant: int) -> Array:
	return KitMesh._prim("anvout_heap:%d" % variant, func() -> Array:
		var arr: Array = AnvilProps.slag_mesh(40 + variant).surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var cc := PackedColorArray()
		var uv := PackedVector2Array()
		cc.resize(v.size())
		uv.resize(v.size())
		for i: int in v.size():
			cc[i] = Color(0.0, clampf(0.55 + v[i].y, 0.0, 1.0), 0.0)
			uv[i] = Vector2(v[i].x, v[i].z)
		return [v, arr[Mesh.ARRAY_NORMAL], cc, uv, arr[Mesh.ARRAY_INDEX]])


## A concrete footing whose block reaches under the ground.
static func _footing(c: Ctx, at: Vector3, w: float, top: float = 0.35) -> void:
	c.bx("concrete", Vector3(w, top + 1.0, w), x(Vector3(at.x, (top - 1.0) * 0.5, at.z)), 0.06)


## Lichen: a flat crust on stone, concrete and old iron (mended and restored land).
static func _lichen(c: Ctx, t: Transform3D, r: float, n: int = 3) -> void:
	if c.derelict or c.far:
		return
	for k: int in n * 2 if c.restored else n:
		var o := Vector3(c.rng.randf_range(-r, r), 0.0, c.rng.randf_range(-r, r))
		var sc: float = c.rng.randf_range(0.18, 0.42)
		c.b.add("lichen", KitMesh.pebble(k % 4), t * Transform3D(Basis(Vector3.UP, c.rng.randf() * TAU) * Basis.from_scale(Vector3(sc, 0.04, sc * c.rng.randf_range(0.6, 1.0))), o), 0.5, 0.0)


## Red-leaf scrub (Anvil's own plant): low rosettes, a few in mended land, thick when restored.
static func _scrub(c: Ctx, t: Transform3D, r: float, n: int = 4, size: float = 0.5) -> void:
	if c.derelict or c.far:
		return
	for k: int in n if c.restored else maxi(1, n / 3):
		var o := Vector3(c.rng.randf_range(-r, r), 0.0, c.rng.randf_range(-r, r))
		var sc: float = size * c.rng.randf_range(0.9, 1.7) * (1.0 if c.restored else 0.6)
		c.b.add("redleaf" if k % 3 != 2 else "leaves", KitMesh._prim("planter_rosette", KitProps._rosette),
			t * Transform3D(Basis(Vector3.UP, c.rng.randf() * TAU).scaled(Vector3.ONE * sc), o), c.rng.randf_range(0.25, 0.45))


## A thin warm light line (restored only): the planet's "line" colour.
static func _line(c: Ctx, t: Transform3D, length: float) -> void:
	if c.restored:
		c.b.add("trim:warm", KitMesh.bevel_box(Vector3(length, 0.04, 0.04), 0.01), t)


## A wall lamp on a bracket; lit and casting when restored.
static func _wall_lamp(c: Ctx, t: Transform3D) -> void:
	c.bx("dark_steel", Vector3(0.1, 0.1, 0.5), t * x(Vector3(0, 0, 0.25)), 0.02)
	c.bx("dark_steel", Vector3(0.34, 0.12, 0.34), t * x(Vector3(0, -0.02, 0.5)), 0.04)
	c.bx("trim:warm", Vector3(0.24, 0.03, 0.24), t * x(Vector3(0, -0.09, 0.5)), 0.01)
	c.b.lights.append({"pos": t * Vector3(0, -0.5, 0.6)})


static func _ring(r: float, tube: float, sides: int = 14) -> Array:
	var p := PackedVector3Array()
	for k: int in 7:
		var a: float = TAU * k / 6.0
		p.append(Vector3(r + cos(a) * tube, sin(a) * tube, 0))
	return KitMesh.lathe(p, sides)


## Rails on sleepers from a to e (ground points; may climb).
static func _track(c: Ctx, a: Vector3, e: Vector3) -> void:
	var d: Vector3 = e - a
	var side := Vector3(-d.z, 0, d.x).normalized()
	var n: int = maxi(1, int(d.length() / (2.7 if c.far else 0.9)))
	var basis := Basis(side, Vector3.UP, side.cross(Vector3.UP))
	var jr := RandomNumberGenerator.new()  # its own, so the near and far copies still agree on the rest
	jr.seed = c.rng.seed + 7919
	for k: int in n:
		var sb: Basis = basis
		var at: Vector3 = a + d * ((k + 0.5) / n) + Vector3(0, 0.08, 0)
		if c.derelict and not c.far:
			# Nobody has packed this line for years: sleepers have crept, a few have rotted out.
			if jr.randf() < 0.07:
				continue
			sb = Basis(Vector3.UP, jr.randf_range(-0.07, 0.07)) * basis
			at += side * jr.randf_range(-0.09, 0.09) - Vector3(0, jr.randf_range(0.0, 0.05), 0)
		c.bx("concrete", Vector3(2.0, 0.16, 0.3), Transform3D(sb, at))
	for sx: float in [-0.62, 0.62]:
		c.rod("steel", a + side * sx + Vector3(0, 0.22, 0), e + side * sx + Vector3(0, 0.22, 0), 0.06, 6)


## A sash window facing +Z of t: sill, lintel, frame, glass (lit when the land is restored) or
## boards.
static func _window(c: Ctx, t: Transform3D, size: Vector2, boarded: bool) -> void:
	c.bx("paint:main", Vector3(size.x, size.y, 0.06), t)
	if c.far:
		return
	c.bx("concrete", Vector3(size.x + 0.3, 0.12, 0.22), t * x(Vector3(0, -size.y * 0.5 - 0.06, 0.06)))
	c.bx("concrete", Vector3(size.x + 0.3, 0.2, 0.1), t * x(Vector3(0, size.y * 0.5 + 0.1, 0.02)))
	if boarded:
		for k: int in 3:
			c.bx("iron", Vector3(size.x + 0.2, 0.22, 0.05), t * x(Vector3(0, -size.y * 0.3 + k * size.y * 0.3, 0.06), Vector3(0, 0, c.rng.randf_range(-12, 12))))
	else:
		c.b.add("sash", KitMesh.quad(size - Vector2(0.14, 0.14)), t * x(Vector3(0, 0, 0.05)))
		c.bx("paint:main", Vector3(size.x - 0.1, 0.06, 0.06), t * x(Vector3(0, 0, 0.05)))


## Fallen brick and wind-drifted slag along the foot of a wall (t: the middle of the wall's foot,
## +X along it, +Z away from it): what stops a building reading as a box set on the ground. Thick
## while derelict, swept to a few stones when mended, gone when restored.
static func _rubble(c: Ctx, t: Transform3D, length: float) -> void:
	if c.far or c.restored:
		return
	var n: int = int(length / (1.5 if c.derelict else 4.0))
	for k: int in n:
		var sc := Vector3(c.rng.randf_range(0.35, 0.95), c.rng.randf_range(0.14, 0.38), c.rng.randf_range(0.3, 0.6))
		var o := Vector3(c.rng.randf_range(-0.5, 0.5) * length, -0.04, c.rng.randf_range(0.05, 0.55))
		c.b.add("slag" if k % 3 != 0 else "brick", KitMesh.pebble(k % 4), t * Transform3D(Basis(Vector3.UP, c.rng.randf() * TAU) * Basis.from_scale(sc), o))


## A small brick building on t (front +Z): plinth, walls, a gable roof along x or a flat roof
## with a parapet, a door and windows on the front. opts: roof ("gable" | "flat"), roof_key,
## rise, hole (roof fallen in), door (x), door_key, win (Array of x), win_y, win_size, back (Array of x).
static func _hut(c: Ctx, t: Transform3D, size: Vector3, opts: Dictionary = {}) -> void:
	var b: KitMesh.Builder = c.b
	var w: float = size.x
	var h: float = size.y
	var d: float = size.z
	c.bx("concrete", Vector3(w + 0.3, 1.5, d + 0.3), t * x(Vector3(0, -0.25, 0)))
	c.bx("brick", Vector3(w, h - 0.5, d), t * x(Vector3(0, 0.5 + (h - 0.5) * 0.5, 0)))
	var roof_key: String = str(opts.get("roof_key", "slate"))
	if str(opts.get("roof", "gable")) == "gable":
		var rise: float = float(opts.get("rise", d * 0.4))
		var turn := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, h, 0))
		if not c.far:
			# Two slopes with an edge to them, a ridge and gutters; where the slates have gone, the laths
			# and the dark of the loft.
			c.bx("soot", Vector3(w - 0.4, 0.04, d - 0.4), t * x(Vector3(0, h + 0.03, 0)))
			AnvilLandmarks._pitched(c, t, Vector3(0, h - 0.12, 0), w + 0.36, d + 0.8, rise + 0.16, roof_key, bool(opts.get("hole", false)))
		else:
			b.add(roof_key, AnvilHubs.prism(PackedVector2Array([Vector2(-d * 0.5 - 0.35, -0.1), Vector2(d * 0.5 + 0.35, -0.1), Vector2(0, rise)]), w + 0.3), t * turn)
		var gab := PackedVector2Array([Vector2(-d * 0.5, 0), Vector2(d * 0.5, 0), Vector2(0, rise - 0.3)])
		for sx: float in [-1.0, 1.0]:
			b.add("brick", AnvilHubs.prism(gab, 0.3), t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(sx * (w * 0.5 - 0.15), h, 0)))
			if not c.far and d > 6.0:  # a round eye in the gable
				c.b.add("cast", AnvilLandKit.arch_ring(0.7, 0.35, 0.16, 0.1, 8), t * x(Vector3(sx * (w * 0.5 + 0.03), h + rise * 0.3, 0), Vector3(0, 90, 0)))
				c.bx("soot", Vector3(0.04, 0.34, 0.66), t * x(Vector3(sx * (w * 0.5 + 0.005), h + rise * 0.3 + 0.16, 0)))
				c.bx("cast", Vector3(0.12, 0.14, 1.05), t * x(Vector3(sx * (w * 0.5 + 0.03), h + rise * 0.3 - 0.06, 0)))
	elif str(opts.get("roof", "gable")) == "flat":
		c.bx(roof_key, Vector3(w - 0.2, 0.2, d - 0.2), t * x(Vector3(0, h - 0.05, 0)))
		for sz: float in [-1.0, 1.0]:
			c.bx("brick", Vector3(w + 0.1, 0.6, 0.3), t * x(Vector3(0, h + 0.3, sz * (d * 0.5 - 0.1))))
		for sx2: float in [-1.0, 1.0]:
			c.bx("brick", Vector3(0.3, 0.6, d - 0.4), t * x(Vector3(sx2 * (w * 0.5 - 0.1), h + 0.3, 0)))
		if not c.far:
			c.bx("concrete", Vector3(w + 0.24, 0.1, d + 0.24), t * x(Vector3(0, h + 0.65, 0)))
			c.bx("brick", Vector3(w - 0.5, 0.12, d - 0.5), t * x(Vector3(0, h + 0.62, 0)))
	# (After everything seeded above, on its own generator: the windows keep their boards.)
	var keep: int = c.rng.state
	_rubble(c, t * x(Vector3(0, 0, d * 0.5 + 0.15)), w)
	_rubble(c, t * x(Vector3(0, 0, -d * 0.5 - 0.15), Vector3(0, 180, 0)), w)
	_rubble(c, t * x(Vector3(w * 0.5 + 0.15, 0, 0), Vector3(0, 90, 0)), d)
	_rubble(c, t * x(Vector3(-w * 0.5 - 0.15, 0, 0), Vector3(0, -90, 0)), d)
	c.rng.state = keep
	var win_size: Vector2 = opts.get("win_size", Vector2(0.9, 1.1))
	var win_y: float = float(opts.get("win_y", h * 0.58))
	for wx: float in opts.get("win", []):
		_window(c, t * x(Vector3(wx, win_y, d * 0.5)), win_size, c.derelict and c.rng.randf() < 0.5)
	if not c.far:
		for wx2: float in opts.get("back", []):
			_window(c, t * x(Vector3(wx2, win_y, -d * 0.5), Vector3(0, 180, 0)), win_size, c.derelict and c.rng.randf() < 0.5)
	if opts.has("door"):
		var dt: Transform3D = t * x(Vector3(float(opts["door"]), 0.5, d * 0.5))
		var leaf: String = str(opts.get("door_key", "paint:accent"))
		c.bx("dark_steel", Vector3(1.25, 2.3, 0.1), dt * x(Vector3(0, 1.15, 0.02)))
		if c.derelict and c.rng.randf() < 0.5:
			# The door hangs open on one hinge.
			c.bx("iron", Vector3(1.0, 2.1, 0.06), dt * x(Vector3(-0.5, 1.05, 0.08), Vector3(0, -64, 3)) * x(Vector3(0.5, 0, 0)))
		else:
			c.bx(leaf if not c.derelict else "iron", Vector3(1.0, 2.1, 0.08), dt * x(Vector3(0, 1.05, 0.06)))
		if not c.far:
			c.bx("concrete", Vector3(1.5, 0.22, 0.2), dt * x(Vector3(0, 2.4, 0.08)))
			c.bx("concrete", Vector3(1.5, 1.2, 0.8), dt * x(Vector3(0, -0.62, 0.4)), 0.03, true)


## One workers' cottage of a row (two storeys, 7.5 m deep, front +Z): door and windows, a stack
## with pots on the party wall, a walled back yard with a privy. `fallen`: only stumps and a
## heap are left.
static func _cottage(c: Ctx, t: Transform3D, w: float, k: int, fallen: bool) -> void:
	var b: KitMesh.Builder = c.b
	var d: float = 7.5
	var h: float = 6.2
	if fallen:
		c.bx("brick", Vector3(w, 2.4, 0.4), t * x(Vector3(0, 1.2, d * 0.5 - 0.2)))
		c.bx("brick", Vector3(0.4, 3.6, d), t * x(Vector3(-w * 0.5 + 0.2, 1.8, 0)))
		c.bx("brick", Vector3(0.4, 1.6, d * 0.6), t * x(Vector3(w * 0.5 - 0.2, 0.8, -d * 0.2)))
		for q: int in 4:
			b.add("brick", KitMesh.pebble((k + q) % 4), t * Transform3D(Basis(Vector3.UP, q * 1.7) * Basis.from_scale(Vector3(w * c.rng.randf_range(0.22, 0.36), c.rng.randf_range(0.9, 1.9), d * 0.22)), Vector3(c.rng.randf_range(-1.0, 1.0), -0.1, -0.5 + (q - 1.5) * 1.3)))
		for q2: int in 4:
			c.rod("iron", t * Vector3(c.rng.randf_range(-2, 2), 0.3, c.rng.randf_range(-2, 2)), t * Vector3(c.rng.randf_range(-2.5, 2.5), c.rng.randf_range(1.5, 3.0), c.rng.randf_range(-3, 3)), 0.07, 4)
		return
	var door_x: float = -w * 0.25 if k % 2 == 0 else w * 0.25
	var door_key: String = "paint:" + AnvilHubs.DOORS[(k * 5 + c.variant) % AnvilHubs.DOORS.size()]
	_hut(c, t, Vector3(w, h, d), {"roof": "gable", "roof_key": "slate", "rise": 2.6, "door": door_x, "door_key": door_key,
		"win": [-door_x], "win_y": 1.75, "win_size": Vector2(1.0, 1.35), "back": [-w * 0.25, w * 0.25], "hole": c.derelict and (k + c.variant) % 3 == 1})
	if not c.far:
		for wx: float in [-w * 0.25, w * 0.25]:
			_window(c, t * x(Vector3(wx, 4.4, d * 0.5)), Vector2(1.0, 1.35), c.derelict and c.rng.randf() < 0.45)
			if c.restored:
				# Window boxes are back.
				var bt: Transform3D = t * x(Vector3(wx, 3.62, d * 0.5 + 0.18))
				c.bx("paint:" + AnvilHubs.DOORS[(k + 2) % AnvilHubs.DOORS.size()], Vector3(1.1, 0.26, 0.3), bt)
				KitProps.bush(b, bt * x(Vector3(-0.25, 0.12, 0)), 0.17)
				_scrub(c, bt * x(Vector3(0.25, 0.12, 0)), 0.05, 1, 0.2)
		_line(c, t * x(Vector3(0, h - 0.3, d * 0.5 + 0.03)), w - 0.4)
		# Behind: two more windows up, a string course, and the downpipe at the party wall.
		for wx2: float in [-w * 0.25, w * 0.25]:
			_window(c, t * x(Vector3(wx2, 4.4, -d * 0.5), Vector3(0, 180, 0)), Vector2(0.9, 1.2), c.derelict and c.rng.randf() < 0.45)
		for sz: float in [-1.0, 1.0]:
			c.bx("cast", Vector3(w, 0.16, 0.1), t * x(Vector3(0, 3.25, sz * (d * 0.5 + 0.02))))
			c.rod("iron" if c.derelict else "dark_steel", t * Vector3(w * 0.5 - 0.25, 0.6 if sz > 0.0 or not c.derelict else 2.6, sz * (d * 0.5 + 0.12)), t * Vector3(w * 0.5 - 0.25, h - 0.1, sz * (d * 0.5 + 0.12)), 0.06, 6)
	# The stack on the party wall.
	var cht: Transform3D = t * x(Vector3(w * 0.5, h + 1.6, -0.6))
	c.bx("brick", Vector3(0.9, 3.6, 1.6), cht)
	c.bx("concrete", Vector3(1.05, 0.2, 1.75), cht * x(Vector3(0, 1.8, 0)))
	for pz: float in [-0.4, 0.4]:
		if c.far or (c.derelict and c.rng.randf() < 0.4):
			continue
		c.cyl("iron" if c.derelict else "paint:#8a4a32", 0.16, 0.6, cht * x(Vector3(0, 1.9, pz)), 0.0, 8)
	# Back yard: walls (the collider closes it: nothing to walk into), a privy on every other.
	var yt: Transform3D = t * x(Vector3(0, 0, -d * 0.5))
	c.bx("brick", Vector3(0.3, 2.5, 4.6), yt * x(Vector3(w * 0.5 - 0.15, 0.25, -2.3)))
	c.bx("brick", Vector3(w, 2.5, 0.3), yt * x(Vector3(0, 0.25, -4.6)))
	if k % 2 == 1 and not c.far:
		c.bx("brick", Vector3(1.4, 2.2, 1.4), yt * x(Vector3(w * 0.5 - 1.0, 1.1, -3.7)))
		c.bx("roofing", Vector3(1.7, 0.1, 1.7), yt * x(Vector3(w * 0.5 - 1.0, 2.25, -3.7), Vector3(8, 0, 0)))


## Open-tread steel stairs climbing +Z of t by `run` to `height`, with a handrail each side.
static func _stairs(c: Ctx, t: Transform3D, height: float, run: float, w: float) -> void:
	var n: int = maxi(2, int(height / 0.24))
	var dz: float = run / n
	var dy: float = height / n
	for k: int in n:
		c.bx("dark_steel", Vector3(w, 0.05, dz + 0.04), t * x(Vector3(0, dy * (k + 1) - 0.03, dz * (k + 0.5))))
	var ang: float = atan2(height, run)
	var sl: float = sqrt(height * height + run * run)
	for sx: float in [-w * 0.5 - 0.04, w * 0.5 + 0.04]:
		c.bx("paint:rail", Vector3(0.07, 0.22, sl), t * Transform3D(Basis(Vector3.RIGHT, -ang), Vector3(sx, height * 0.5, run * 0.5)))
		if c.derelict and sx > 0:
			continue  # one handrail is gone
		c.rod("paint:rail", t * Vector3(sx, 1.0, 0.1), t * Vector3(sx, height + 0.95, run), 0.03, 4)
		for q: int in 4:
			var f: float = q / 3.0
			c.rod("paint:rail", t * Vector3(sx, height * f + 0.05, lerpf(0.1, run, f)), t * Vector3(sx, height * f + 0.98, lerpf(0.1, run, f)), 0.025, 4)


## A plain rung ladder up +Y of t, standing 0.15 m off its face (+Z).
static func _ladder(c: Ctx, t: Transform3D, height: float) -> void:
	for sx: float in [-0.22, 0.22]:
		c.rod("paint:rail", t * Vector3(sx, 0, 0.15), t * Vector3(sx, height + 0.7, 0.15), 0.025, 4)
	for k: int in int(height / 0.4):
		c.rod("steel", t * Vector3(-0.22, 0.4 * (k + 1), 0.15), t * Vector3(0.22, 0.4 * (k + 1), 0.15), 0.017, 4)


static func _barrel(c: Ctx, t: Transform3D, key: String, tipped: bool) -> void:
	var tt: Transform3D = t * x(Vector3(0, 0.3, 0), Vector3(0, 0, 90)) * x(Vector3(0, -0.45, 0)) if tipped else t
	c.cyl(key, 0.3, 0.9, tt, 0.0, 12)
	for y: float in [0.28, 0.6]:
		c.cyl(key, 0.318, 0.04, tt * x(Vector3(0, y, 0)), 0.0, 12)


## Loose scrap on the ground (derelict land): plates, lengths of pipe, an old tyre.
static func _litter(c: Ctx, t: Transform3D, radius: float, n: int) -> void:
	for k: int in n:
		var a: float = c.rng.randf() * TAU
		var dd: float = sqrt(c.rng.randf()) * radius
		var p := Vector3(cos(a) * dd, 0.03, sin(a) * dd)
		var rot := Vector3(c.rng.randf_range(-14, 14), c.rng.randf() * 180, c.rng.randf_range(-14, 14))
		match k % 4:
			0, 3:
				c.bx("iron" if k % 4 == 0 else "paint:main", Vector3(c.rng.randf_range(0.4, 1.2), 0.04, c.rng.randf_range(0.3, 0.8)), t * x(p, rot))
			1:
				c.cyl("iron", 0.08, c.rng.randf_range(0.6, 1.4), t * x(p + Vector3(0, 0.08, 0), Vector3(90, rot.y, 0)), 0.0, 6)
			2:
				c.b.add("rubber", _ring(0.36, 0.13, 10), t * x(p + Vector3(0, 0.12, 0), Vector3(rot.x * 0.5, 0, rot.z * 0.5)))


## A concrete planter trough with what grows on Anvil.
static func _planter(c: Ctx, t: Transform3D, length: float) -> void:
	c.bx("concrete", Vector3(length, 0.5, 0.7), t * x(Vector3(0, 0.25, 0)), 0.06, true)
	c.bx("dirt", Vector3(length - 0.14, 0.04, 0.56), t * x(Vector3(0, 0.5, 0)))
	KitProps.bush(c.b, t * x(Vector3(-length * 0.3, 0.5, 0)), 0.3)
	_scrub(c, t * x(Vector3(length * 0.12, 0.5, 0)), length * 0.25, 2, 0.34)


## The far copy of a hopper wagon: body, frame, bogies, load.
static func _wagon_lite(c: Ctx, t: Transform3D, loaded: bool) -> void:
	var body := PackedVector2Array([Vector2(-1.1, 0.0), Vector2(1.1, 0.0), Vector2(1.55, 2.0), Vector2(-1.55, 2.0)])
	c.b.add(c.pk("paint:accent"), AnvilHubs.prism(body, 7.6), t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 1.3, 0)))
	c.bx("dark_steel", Vector3(8.6, 0.45, 2.0), t * x(Vector3(0, 1.05, 0)))
	for bx: float in [-2.9, 2.9]:
		c.bx("dark_steel", Vector3(2.2, 0.8, 1.7), t * x(Vector3(bx, 0.5, 0)))
	if loaded:
		c.b.add("iron", KitMesh.pebble(3), t * Transform3D(Basis.from_scale(Vector3(3.4, 0.8, 1.3)), Vector3(0, 3.0, 0)))


static func _wagon(c: Ctx, t: Transform3D, loaded: bool, off: bool) -> void:
	if c.far:
		_wagon_lite(c, t * (x(Vector3(0, 0.15, 0.4)) * Transform3D(Basis(Vector3.RIGHT, 0.22), Vector3.ZERO) if off else Transform3D.IDENTITY), loaded)
	else:
		AnvilHubs.wagon(c.b, t, loaded, off, c.pk("paint:accent"))


## A slag pot car (after AnvilHubs.pot_car, in light parts): frame, wheels, trunnion posts and
## the pot, tipped by `tilt` rad.
static func _pot_car(c: Ctx, t: Transform3D, tilt: float) -> void:
	c.bx("dark_steel", Vector3(4.4, 0.5, 2.2), t * x(Vector3(0, 0.9, 0)), 0.06, true)
	for wx: float in [-1.5, 1.5]:
		for sz: float in [-1.0, 1.0]:
			c.cyl("dark_steel", 0.42, 0.22, t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(wx, 0.45, sz * 0.95 - 0.11)), 0.0, 10)
	for sz2: float in [-1.0, 1.0]:
		c.bx("paint:accent", Vector3(0.5, 2.4, 0.3), t * x(Vector3(0, 2.2, sz2 * 1.2)))
	var prof := PackedVector3Array([Vector3(0, 0, 0), Vector3(2.2, 0, 1), Vector3(2.4, 0.3, 0), Vector3(3.1, 5.6, 0), Vector3(3.5, 5.8, 1), Vector3(3.5, 6.2, 1), Vector3(2.9, 6.2, 1), Vector3(2.6, 1.0, 0)])
	var pt: Transform3D = t * Transform3D(Basis(Vector3.FORWARD, tilt) * Basis.from_scale(Vector3.ONE * 0.48), Vector3(0, 1.25 + absf(sin(tilt)) * 0.9, 0))
	c.b.add(c.pk("paint:main"), KitMesh.lathe(prof, 8 if c.far else 18), pt)
	c.cyl("paint:accent", 3.0, 0.6, pt * x(Vector3(0, 3.6, 0)), 0.0, 8 if c.far else 18)


## A works lamp on a post: the kit's lamp near, a pole and a head far.
static func _lamp(c: Ctx, t: Transform3D, height: float) -> void:
	if not c.far:
		KitProps.lamp_post(c.b, t, height, c.st)
		return
	c.rod("paint:pole", t * Vector3(0, 0, 0), t * Vector3(0, height, 0), 0.08, 4)
	c.bx("dark_steel", Vector3(0.42, 0.14, 1.0), t * x(Vector3(0, height, 0.4)))


# --- The ore line ---------------------------------------------------------------------------

static func _rail_bed(c: Ctx, length: float) -> void:
	var b: KitMesh.Builder = c.b
	var bed := PackedVector2Array([Vector2(-1.9, -1.1), Vector2(1.9, -1.1), Vector2(1.35, 0.2), Vector2(-1.35, 0.2)])
	b.add("ballast", AnvilHubs.prism(bed, length), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO))
	var h: float = length * 0.5
	_track(c, Vector3(-h, 0.2, 0), Vector3(h, 0.2, 0))
	_lichen(c, x(Vector3(0, 0.2, 1.5)), 5.0, 6)
	_scrub(c, x(Vector3(c.rng.randf_range(-8, 8), 0.0, 1.75)), 3.0, 5, 0.42)
	_scrub(c, x(Vector3(c.rng.randf_range(-8, 8), 0.0, -1.75)), 3.0, 4, 0.42)


static func _p_ore_rail(c: Ctx) -> void:
	var b: KitMesh.Builder = c.b
	_rail_bed(c, 24.0)
	# Milepost: a cast post with the line's number.
	var mx: float = -6.0 + c.variant * 3.0
	var mt: Transform3D = x(Vector3(mx, 0, 1.75), Vector3(0, 0, 9 if c.derelict else 0))
	c.bx("concrete", Vector3(0.3, 2.0, 0.22), mt * x(Vector3(0, 0.5, 0)), 0.04)
	c.bx("paint:#d9c7a8", Vector3(0.5, 0.5, 0.06), mt * x(Vector3(0, 1.2, 0.14)), 0.02)
	b.decal("num_0%d" % (1 + c.variant), Vector2(0.4, 0.4), mt * x(Vector3(0, 1.2, 0.17)))
	if c.far:
		return
	# Spare sleepers stacked by the line; scattered while derelict.
	var sx: float = 5.0 - c.variant * 2.0
	for k: int in 6:
		var row: int = k / 3
		var t: Transform3D = x(Vector3(sx + (k % 3) * 0.34 - 0.34, 0.1 + row * 0.18, -1.85), Vector3(0, 90, 0))
		if c.derelict:
			t = x(Vector3(sx + c.rng.randf_range(-1.6, 1.6), 0.09, -1.85 + c.rng.randf_range(-0.2, 0.25)), Vector3(c.rng.randf_range(-6, 6), c.rng.randf_range(0, 180), 0))
		c.bx("concrete", Vector3(0.3, 0.16, 2.0) if not c.derelict else Vector3(2.0, 0.16, 0.3), t, 0.04)
	if c.derelict:
		for k: int in 4:
			b.add("iron", KitMesh.pebble(k), x(Vector3(c.rng.randf_range(-10, 10), 0.2, c.rng.randf_range(-0.4, 0.4))) * Transform3D(Basis.from_scale(Vector3.ONE * c.rng.randf_range(0.18, 0.3)), Vector3.ZERO))


static func _p_derailed_wagon(c: Ctx) -> void:
	var b: KitMesh.Builder = c.b
	_rail_bed(c, 24.0)
	var wx: float = -3.0 + c.variant * 2.0
	if c.restored:
		# Back on the rails, kept as a planter: red-leaf where the ore rode.
		var wt: Transform3D = x(Vector3(wx, 0.22, 0))
		_wagon(c, wt, false, false)
		c.bx("dirt", Vector3(7.0, 0.12, 2.5), wt * x(Vector3(0, 3.2, 0)), 0.03)
		_scrub(c, wt * x(Vector3(0, 3.22, 0)), 1.0, 9, 0.55)
		_line(c, wt * x(Vector3(0, 1.32, 1.02)), 8.0)
		c.box(wx, 0.0, 9.2, 3.4, 3.6)
		return
	# Off the rails, slewed across the bed. Mended: jacked level on timber cribs, ready to lift.
	var yaw: float = 13.0
	var off := Vector3(wx, 0.05 if c.derelict else 0.5, 1.5)
	var wt2: Transform3D = x(off, Vector3(0, yaw, 0))
	_wagon(c, wt2, c.derelict and c.far, c.derelict)
	if c.derelict and not c.far:
		# The ore it still carries, slid to the low side.
		b.add("slag", AnvilLandKit.mound(c.variant), wt2 * Transform3D(Basis.from_scale(Vector3(3.7, 0.75, 1.42)), Vector3(0, 3.22, 0)) , 0.3, 0.0)
	if c.derelict:
		# The load went over the low side.
		for k: int in 3 if c.far else 6:
			b.add("iron", KitMesh.pebble(k % 4), wt2 * Transform3D(Basis(Vector3.UP, k * 1.3) * Basis.from_scale(Vector3(c.rng.randf_range(0.6, 1.3), c.rng.randf_range(0.4, 0.8), c.rng.randf_range(0.5, 1.0))), Vector3(-2.5 + k * 1.0, 0, 2.0 + c.rng.randf_range(0.0, 0.5))))
		# The rail it took with it.
		c.rod("steel", Vector3(wx - 4.0, 0.45, 0.62), Vector3(wx + 3.0, 0.3, 1.4), 0.06, 6)
	else:
		for bx: float in [-2.9, 2.9]:
			for k: int in 2:
				c.bx("concrete", Vector3(0.3, 0.2, 2.2), wt2 * x(Vector3(bx + (k - 0.5) * 0.9, -0.38 + 0.0, 0)), 0.04)
				c.bx("concrete", Vector3(2.0, 0.2, 0.3), wt2 * x(Vector3(bx, -0.18, (k - 0.5) * 1.4)), 0.04)
	c.box(wx, 1.5, 9.0, 3.4, 3.6, deg_to_rad(yaw))


# --- The slurry main ------------------------------------------------------------------------

const PIPE_Y: float = 3.75
const PIPE_R: float = 0.42


static func _trestle(c: Ctx, px: float, lean_deg: float = 0.0) -> void:
	var b: KitMesh.Builder = c.b
	var t: Transform3D = x(Vector3(px, 0, 0), Vector3(lean_deg, 0, 0))
	for sz: float in [-1.0, 1.0]:
		_footing(c, Vector3(px, 0, sz * 1.15), 0.7)
		c.rod("paint:main", t * Vector3(0, 0.3, sz * 1.15), t * Vector3(0, PIPE_Y - PIPE_R - 0.1, sz * 0.4), 0.1, 6)
	c.bx("paint:main", Vector3(0.24, 0.2, 1.5), t * x(Vector3(0, PIPE_Y - PIPE_R - 0.12, 0)), 0.03)
	if not c.far:
		c.rod("paint:main", t * Vector3(0, 0.5, -1.1), t * Vector3(0, 2.2, 0.72), 0.045, 5)
		c.rod("paint:main", t * Vector3(0, 0.5, 1.1), t * Vector3(0, 2.2, -0.72), 0.045, 5)
		_lichen(c, x(Vector3(px, 0.36, 1.15)), 0.3, 1)
	c.box(px, 0.0, 0.9, 3.0, PIPE_Y + PIPE_R)


static func _pipe(c: Ctx, x0: float, y0: float, x1: float, y1: float) -> void:
	var b: KitMesh.Builder = c.b
	b.tube(c.pk("paint:pipe"), PackedVector3Array([Vector3(x0, y0, 0), Vector3(x1, y1, 0)]), PIPE_R, 8 if c.far else 12)
	if c.far:
		return
	var n: int = int(absf(x1 - x0) / 6.0)
	for k: int in n + 1:
		var f: float = float(k) / maxf(n, 1)
		c.cyl("dark_steel", PIPE_R + 0.1, 0.14, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(lerpf(x0, x1, f) + 0.07, lerpf(y0, y1, f), 0)), 0.03, 12)


static func _pipe_extras(c: Ctx) -> void:
	var b: KitMesh.Builder = c.b
	if c.far:
		return
	# The steam tracer beside the main: lengths missing while derelict.
	for k: int in 3:
		if c.derelict and k == c.variant % 3:
			continue
		c.rod("steel", Vector3(-12.0 + k * 8.0 + 0.2, PIPE_Y - 0.2, 0.62), Vector3(-4.0 + k * 8.0 - 0.2, PIPE_Y - 0.2, 0.62), 0.07, 6)
	if c.derelict:
		# The tin lagging has come away: lengths of it still sit on the main, torn and curling off one side.
		for k: int in 4:
			var lx: float = -10.4 + k * 5.6 + c.rng.randf_range(-1.6, 1.6)
			c.b.add("sheet", AnvilLandKit.torn_shell(PIPE_R + 0.03, k + c.variant), Transform3D(Basis(Vector3.UP, PI if c.rng.randf() < 0.4 else 0.0) * Basis.from_scale(Vector3(c.rng.randf_range(1.3, 2.6), 1.0, 1.0)), Vector3(lx, PIPE_Y, 0)))
	_line(c, x(Vector3(0, PIPE_Y - PIPE_R - 0.26, 0.76)), 16.0)


static func _p_pipeline(c: Ctx) -> void:
	for px: float in [-8.0, 0.0, 8.0]:
		_trestle(c, px, 3.0 if c.derelict and px == 0.0 else 0.0)
	_pipe(c, -12.0, PIPE_Y, 12.0, PIPE_Y)
	_pipe_extras(c)
	_scrub(c, x(Vector3(c.rng.randf_range(-9, 9), 0, 0)), 1.4, 4, 0.45)


static func _p_leaking_joint(c: Ctx) -> void:
	var b: KitMesh.Builder = c.b
	for px: float in [-8.0, 0.0, 8.0]:
		_trestle(c, px)
	var jx: float = 3.6
	var drop: float = 0.34 if c.derelict else 0.0
	# The joint parted and one side dropped in its saddle.
	_pipe(c, -12.0, PIPE_Y, jx - 0.16, PIPE_Y - drop)
	_pipe(c, jx + 0.16, PIPE_Y, 12.0, PIPE_Y)
	_pipe_extras(c)
	for sx: float in [-1.0, 1.0]:
		c.cyl("dark_steel", PIPE_R + 0.2, 0.16, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(jx + sx * 0.24 + 0.08, PIPE_Y - (drop if sx < 0 else 0.0), 0)), 0.03, 8 if c.far else 14)
	if not c.derelict:
		# A bolted repair collar over the joint (new paint when restored).
		c.cyl("paint:accent" if c.restored else "steel", PIPE_R + 0.09, 0.9, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(jx + 0.45, PIPE_Y, 0)), 0.04, 14)
	# The isolating valve: stem and handwheel.
	var vx: float = jx + 1.5
	c.cyl("dark_steel", 0.12, 0.9, x(Vector3(vx, PIPE_Y + PIPE_R - 0.05, 0)), 0.02, 8)
	b.add("paint:accent", _ring(0.42, 0.045, 10 if c.far else 16), x(Vector3(vx, PIPE_Y + PIPE_R + 0.85, 0)))
	if not c.far:
		for k: int in 3:
			var a: float = PI * k / 3.0
			c.rod("paint:accent", Vector3(vx - cos(a) * 0.42, PIPE_Y + PIPE_R + 0.85, -sin(a) * 0.42), Vector3(vx + cos(a) * 0.42, PIPE_Y + PIPE_R + 0.85, sin(a) * 0.42), 0.025, 5)
	# What the leak left on the ground.
	var pool: Transform3D = x(Vector3(jx, 0.03, 0.3))
	if c.restored:
		# Years of drips made the one wet place for a kilometre: it grew.
		_lichen(c, pool, 1.9, 8)
		_scrub(c, pool, 1.7, 10, 0.55)
	else:
		var sc: float = 2.3 if c.derelict else 1.4
		b.add("water", AnvilLandKit.pool(c.variant), pool * Transform3D(Basis.from_scale(Vector3(sc, 1.0, sc * 0.72)), Vector3(0.1, 0.01, 0)))
		if not c.far:
			for k: int in 5:
				c.rod("iron", Vector3(jx + c.rng.randf_range(-0.3, 0.3), PIPE_Y - drop - PIPE_R + 0.05, c.rng.randf_range(-0.2, 0.2)), Vector3(jx + c.rng.randf_range(-0.3, 0.3), PIPE_Y - drop - PIPE_R - c.rng.randf_range(0.2, 0.7), c.rng.randf_range(-0.2, 0.2)), 0.025, 4)
			_lichen(c, pool, 1.6, 4)
	if not c.far:
		# The drum someone left under it.
		_barrel(c, x(Vector3(jx - 0.2, 0, 0.9)), "paint:barrel" if not c.derelict else "iron", false)
		if c.derelict:
			_barrel(c, x(Vector3(jx + 1.0, 0, 1.5), Vector3(0, 40, 0)), "iron", true)


# --- The works road -------------------------------------------------------------------------

static func _road(c: Ctx, length: float) -> void:
	var b: KitMesh.Builder = c.b
	var nx: int = int(length / 4.0)
	# The hardcore the slabs were laid on, down into the ground: on a rise or a dip the road
	# stands on its bed (the slabs alone are 0.44 m thick and showed daylight under their ends).
	b.add("ballast", AnvilHubs.prism(PackedVector2Array([Vector2(-3.5, -1.15), Vector2(3.5, -1.15), Vector2(2.95, -0.2), Vector2(-2.95, -0.2)]), length), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO))
	for k: int in nx:
		for sz: float in [-1.0, 1.0]:
			var p := Vector3(-length * 0.5 + 2.0 + k * 4.0, -0.12, sz * 1.31)
			var tilt := Vector3.ZERO
			if not c.restored and c.rng.randf() < (0.5 if c.derelict else 0.2):
				tilt = Vector3(c.rng.randf_range(-2.2, 2.2), 0, c.rng.randf_range(-1.6, 1.6))
				p.y -= 0.04
			if c.derelict and not c.far and c.rng.randf() < 0.28:
				# Broken across: two halves settled apart.
				for hx: float in [-1.0, 1.0]:
					c.bx("road", Vector3(1.86, 0.44, 2.54), x(p + Vector3(hx * 1.0, -0.03 * hx, 0), tilt + Vector3(0, c.rng.randf_range(-2, 2), hx * 1.6)), 0.03)
			else:
				c.bx("road", Vector3(3.9, 0.44, 2.54), x(p, tilt), 0.03)
	# Kerbs, with stones missing while derelict.
	var nk: int = int(length / 2.0)
	for k: int in nk:
		for sz: float in [-1.0, 1.0]:
			if (c.derelict and c.rng.randf() < 0.3) or (c.far and k % 2 == 1):
				continue
			c.bx("concrete", Vector3(1.92, 0.5, 0.26), x(Vector3(-length * 0.5 + 1.0 + k * 2.0, -0.07, sz * 2.78)), 0.04)
	if c.restored:
		# A faded centre line and green in every joint.
		for k: int in int(length / 6.0):
			c.bx("paint:#d9c7a8", Vector3(2.2, 0.012, 0.12), x(Vector3(-length * 0.5 + 3.0 + k * 6.0, 0.106, 0.0)), 0.004)
	if not c.derelict and not c.far:
		for k: int in nx - 1:
			_lichen(c, x(Vector3(-length * 0.5 + 4.0 + k * 4.0, 0.1, c.rng.randf_range(-1.8, 1.8))), 0.5, 2)
	_scrub(c, x(Vector3(c.rng.randf_range(-8, 8), 0, 3.3)), 3.0, 6, 0.42)
	_scrub(c, x(Vector3(c.rng.randf_range(-8, 8), 0, -3.3)), 3.0, 5, 0.42)


static func _road_lamp(c: Ctx, px: float) -> void:
	_lamp(c, x(Vector3(px, 0, 3.75), Vector3(0, 180, 0)), 5.0)
	c.box(px, 3.75, 0.7, 0.7, 5.0)


static func _p_concrete_road(c: Ctx) -> void:
	_road(c, 24.0)
	_road_lamp(c, -6.0 + c.variant * 4.0)
	if c.derelict and not c.far:
		_litter(c, x(Vector3(c.rng.randf_range(-6, 6), 0.1, c.rng.randf_range(-1.5, 1.5))), 2.2, 6)


static func _p_lorry_shell(c: Ctx) -> void:
	var b: KitMesh.Builder = c.b
	_road(c, 24.0)
	_road_lamp(c, 9.0)
	# A flatbed works lorry run onto the far verge and left. Local x = its length, cab at +x.
	var yaw: float = -7.0 + c.variant * 2.0
	var lx: float = -2.0 + c.variant * 1.5
	var lz: float = -3.6
	var nose: float = -4.5 if c.derelict else 0.0  # down on its front hubs
	var t: Transform3D = x(Vector3(lx, 0.0, lz), Vector3(0, yaw, nose))
	c.bx("dark_steel", Vector3(7.2, 0.34, 1.1), t * x(Vector3(0, 0.95, 0)), 0.04)
	# Cab and bonnet.
	var body: String = "paint:accent"
	c.bx(body, Vector3(1.7, 1.75, 2.3), t * x(Vector3(1.75, 2.0, 0)), 0.14, true)
	c.bx(body, Vector3(1.35, 0.95, 2.0), t * x(Vector3(3.15, 1.6, 0)), 0.14, true)
	c.bx("dark_steel", Vector3(0.12, 0.8, 1.7), t * x(Vector3(3.86, 1.55, 0)), 0.03)
	c.bx("dark_steel", Vector3(0.2, 0.22, 2.4), t * x(Vector3(3.95, 0.95, 0)), 0.05)
	if c.derelict:
		# Doors and glass gone: the dark cab, a rust panel where the door was.
		c.bx("rubber", Vector3(1.0, 1.0, 2.34), t * x(Vector3(1.75, 2.2, 0)), 0.02)
		c.bx("iron", Vector3(1.2, 1.1, 0.06), t * x(Vector3(0.4, 0.25, 1.9), Vector3(74, 12, 0)), 0.02)
	else:
		c.bx("glass", Vector3(0.06, 0.72, 1.9), t * x(Vector3(2.62, 2.42, 0)), 0.02)
		for sz: float in [-1.0, 1.0]:
			c.bx("glass", Vector3(0.9, 0.62, 0.05), t * x(Vector3(1.8, 2.42, sz * 1.16)), 0.02)
		for sz2: float in [-0.75, 0.75]:
			c.cyl("trim:warm" if c.restored else "steel", 0.13, 0.06, t * Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(3.95, 1.55, sz2)), 0.01, 10)
	# Flat bed with stake sides.
	c.bx("iron" if c.derelict else "paint:main", Vector3(4.5, 0.16, 2.4), t * x(Vector3(-1.3, 1.28, 0)), 0.03)
	c.bx("paint:main", Vector3(0.12, 1.0, 2.4), t * x(Vector3(0.9, 1.84, 0)), 0.03)
	if not c.far:
		for k: int in 5:
			for sz3: float in [-1.0, 1.0]:
				if c.derelict and c.rng.randf() < 0.4:
					continue
				c.bx("dark_steel", Vector3(0.08, 0.7, 0.06), t * x(Vector3(-3.3 + k * 1.0, 1.7, sz3 * 1.16)), 0.015)
	# Wheels: the fronts were taken; mended, it stands on blocks; restored, it rolls again.
	for wx: float in [2.9, -1.6, -2.75]:
		for sz4: float in [-1.0, 1.0]:
			var front: bool = wx > 0.0
			if front and not c.restored:
				c.cyl("iron", 0.2, 0.3, t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(wx, 0.55, sz4 * 1.0 - 0.15)), 0.04, 10)
				if not c.derelict:
					c.bx("concrete", Vector3(0.5, 0.44, 0.5), t * x(Vector3(wx, 0.22, sz4 * 0.8)), 0.04)
				continue
			c.cyl("rubber", 0.55, 0.36, t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(wx, 0.55, sz4 * 1.02 - 0.18)), 0.12, 10 if c.far else 16)
			if not c.far:
				c.cyl("dark_steel", 0.26, 0.38, t * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(wx, 0.55, sz4 * 1.02 - 0.19)), 0.04, 10)
	if c.restored:
		# Its last load: soil, and what grew in it.
		c.bx("dirt", Vector3(4.2, 0.3, 2.1), t * x(Vector3(-1.3, 1.5, 0)), 0.08)
		_scrub(c, t * x(Vector3(-1.3, 1.64, 0)), 0.9, 9, 0.5)
	elif not c.far:
		c.bx("paint:crate", Vector3(0.9, 0.7, 0.9), t * x(Vector3(-2.4, 1.71, 0.3), Vector3(0, 20, 0)), 0.05, true)
		if c.derelict:
			b.add("rubber", _ring(0.42, 0.14, 12), t * x(Vector3(4.6, 0.14, 1.9)))
	c.box(lx, lz, 8.4, 3.0, 3.0, deg_to_rad(yaw))


# --- Standing things ------------------------------------------------------------------------

static func _pylon(c: Ctx, px: float, lean_deg: float) -> Transform3D:
	var b: KitMesh.Builder = c.b
	var t: Transform3D = x(Vector3(px, 0, 0), Vector3(lean_deg, 0, 0))
	var foot: float = 1.35
	var waist: float = 0.38
	var hw: float = 10.5
	var top: float = 13.6
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_footing(c, Vector3(px + sx * foot, 0, sz * foot), 0.7, 0.4)
			c.rod("paint:main", t * Vector3(sx * foot, 0.3, sz * foot), t * Vector3(sx * waist, hw, sz * waist), 0.075, 5)
			c.rod("paint:main", t * Vector3(sx * waist, hw, sz * waist), t * Vector3(sx * 0.12, top, sz * 0.12), 0.05, 4)
	if not c.far:
		# Lattice: X bracing on the four faces, three panels up.
		for lv: int in 3:
			var y0: float = 0.6 + lv * 3.3
			var y1: float = y0 + 3.3
			var r0: float = lerpf(foot, waist, y0 / hw)
			var r1: float = lerpf(foot, waist, y1 / hw)
			for f: int in 4:
				var rot := Basis(Vector3.UP, PI * 0.5 * f)
				c.rod("paint:main", t * (rot * Vector3(-r0, y0, r0)), t * (rot * Vector3(r1, y1, r1)), 0.035, 4)
				c.rod("paint:main", t * (rot * Vector3(r0, y0, r0)), t * (rot * Vector3(-r1, y1, r1)), 0.035, 4)
				c.rod("paint:main", t * (rot * Vector3(-r1, y1, r1)), t * (rot * Vector3(r1, y1, r1)), 0.035, 4)
	# Cross arms (across the line: along z) with insulator strings.
	for arm: Array in [[10.4, 2.7], [12.2, 1.9]]:
		var ay: float = arm[0]
		var az: float = arm[1]
		c.bx("paint:main", Vector3(0.16, 0.16, az * 2.0), t * x(Vector3(0, ay, 0)), 0.03)
		for sz2: float in [-1.0, 1.0]:
			if not c.far:
				c.rod("paint:main", t * Vector3(0, ay + 0.9, 0), t * Vector3(0, ay + 0.08, sz2 * az), 0.03, 4)
			c.cyl("paint:#8a8f8c" if not c.derelict else "iron", 0.08, 0.6, t * x(Vector3(0, ay - 0.66, sz2 * (az - 0.1))), 0.02, 6)
	if c.restored:
		c.cyl("trim:warm", 0.09, 0.14, t * x(Vector3(0, top, 0)), 0.02, 8)
	if not c.far:
		b.decal("warn", Vector2(0.6, 0.6), x(Vector3(px, 1.6, foot * 0.88 + 0.1)))
		_lichen(c, x(Vector3(px, 0.41, foot)), 0.3, 2)
	c.box(px, 0.0, 3.4, 3.4, 12.0)
	return t


static func _p_pylon_row(c: Ctx) -> void:
	var b: KitMesh.Builder = c.b
	var ta: Transform3D = _pylon(c, -12.0, 0.0)
	var tb: Transform3D = _pylon(c, 12.0, 6.5 if c.derelict else (2.0 if c.band == MENDED else 0.0))
	var sag: float = [2.6, 1.9, 1.2][c.band]
	var k: int = 0
	for arm: Array in [[10.4, 2.7], [12.2, 1.9]]:
		for sz: float in [-1.0, 1.0]:
			var pa: Vector3 = ta * Vector3(0, float(arm[0]) - 0.66, sz * (float(arm[1]) - 0.1))
			var pb: Vector3 = tb * Vector3(0, float(arm[0]) - 0.66, sz * (float(arm[1]) - 0.1))
			if c.derelict and k == c.variant:
				# This one parted: it hangs from the standing pylon and lies along the ground.
				KitProps.cable(b, Transform3D.IDENTITY, pa, Vector3(pa.x + 3.4, 0.06, pa.z + sz * 0.8), -0.9, 0.03)
				b.tube("rubber", PackedVector3Array([Vector3(pa.x + 3.4, 0.06, pa.z + sz * 0.8), Vector3(pa.x + 7.5, 0.05, pa.z + sz * 1.8), Vector3(pa.x + 11.0, 0.05, pa.z + sz * 0.9)]), 0.03, 5)
			elif not (c.far and k % 2 == 1):
				KitProps.cable(b, Transform3D.IDENTITY, pa, pb, sag + 0.25 * k, 0.03)
			k += 1
	_scrub(c, x(Vector3(-12.0, 0, 0)), 1.1, 4, 0.45)
	_scrub(c, x(Vector3(12.0, 0, 0)), 1.1, 4, 0.45)


static func _p_slag_heap(c: Ctx) -> void:
	var b: KitMesh.Builder = c.b
	# The heap: tipped loads, lobe on lobe, to the right of the ramp.
	var hx: float = 5.5
	var lobes: Array = [[Vector3(0, -0.25, 0), Vector3(6.4, 5.0, 4.9)], [Vector3(-3.4, -0.2, 1.4), Vector3(4.2, 3.0, 3.4)]]
	for k: int in lobes.size():
		b.add("slag", AnvilLandKit.mound(k) if c.far else heap_prim((k + c.variant) % 3), Transform3D(Basis(Vector3.UP, 0.8 * k + c.variant) * Basis.from_scale(lobes[k][1]), Vector3(hx, 0, 0) + lobes[k][0]), 0.5, 0.0)
	# The tipping track: up a timber ramp to the crest.
	var a := Vector3(-13.0, 0.1, 0.0)
	var e := Vector3(1.6, 3.7, 0.0)
	_track(c, a, e)
	for k: int in 5:
		var f: float = (k + 1) / 5.0
		var p: Vector3 = a.lerp(e, f)
		for sz: float in [-1.0, 1.0]:
			c.rod("paint:main", Vector3(p.x, -0.8, sz * 1.25), Vector3(p.x, p.y, sz * 0.85), 0.09, 5)
		c.bx("paint:main", Vector3(0.2, 0.18, 2.1), x(Vector3(p.x, p.y - 0.05, 0)), 0.03)
		if not c.far and k > 0:
			c.rod("paint:main", Vector3(p.x, 0.2, -1.2), Vector3(p.x, p.y - 0.3, 0.9), 0.04, 4)
	for sz2: float in [-1.0, 1.0]:
		c.rod("paint:main", a + Vector3(0, 0.0, sz2 * 0.85), e + Vector3(0, -0.12, sz2 * 0.85), 0.08, 5)
	# The pot car at the crest: caught mid-tip; mended and restored it stands upright.
	var slope: float = rad_to_deg(atan2(e.y - a.y, e.x - a.x))
	var ct: Transform3D = x(a.lerp(e, 0.86) + Vector3(0, 0.22, 0), Vector3(0, 0, slope))
	_pot_car(c, ct, 0.95 if c.derelict else 0.0)
	if c.derelict and not c.far:
		# The last pour, frozen down the face.
		b.add("iron", KitMesh.pebble(1), Transform3D(Basis.from_scale(Vector3(1.6, 1.0, 1.2)), Vector3(3.0, 3.0, 0.4)))
	# Growth takes the cool side first.
	_lichen(c, x(Vector3(hx + 1.0, 2.0, 3.6), Vector3(-38, 0, 0)), 2.6, 9)
	_lichen(c, x(Vector3(hx - 3.6, 1.2, 3.6), Vector3(-34, 0, 0)), 1.8, 5)
	_scrub(c, x(Vector3(hx, 0, 5.2)), 4.5, 9, 0.6)
	_scrub(c, x(Vector3(hx + 6.4, 0, 0)), 1.6, 4, 0.55)
	if c.restored:
		_scrub(c, x(Vector3(hx + 0.3, 4.2, 0.2)), 0.9, 4, 0.6)
		_line(c, x(Vector3(-5.8, 1.9, 0.98), Vector3(0, 0, slope)), 9.0)
	# One solid: the ramp and the heap touch, nothing can be walked into.
	c.box(-5.8, 0.0, 14.6, 2.8, 4.2)
	c.box(hx, 0.0, 13.6, 10.4, 3.2)


static func _p_cottage_row(c: Ctx) -> void:
	var b: KitMesh.Builder = c.b
	var n: int = 3
	var w: float = 5.4
	var rowt: Transform3D = x(Vector3(-1.6, 0, 2.2))
	if c.far:
		# Far: the row as walls, one roof and the stacks.
		c.bx("brick", Vector3(n * w, 6.2, 7.5), rowt * x(Vector3(0, 3.1, 0)), 0.03)
		var poly := PackedVector2Array([Vector2(-4.1, -0.1), Vector2(4.1, -0.1), Vector2(0, 2.6)])
		b.add("slate", AnvilHubs.prism(poly, n * w + 0.3), rowt * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 6.2, 0)))
		for k: int in n - 1:
			c.bx("brick", Vector3(0.9, 3.6, 1.6), rowt * x(Vector3(-n * w * 0.5 + (k + 1) * w, 7.8, -0.6)), 0.03)
		c.bx("brick", Vector3(n * w, 1.5, 0.3), rowt * x(Vector3(0, 0.75, -8.35)), 0.03)
	else:
		for k: int in n:
			_cottage(c, rowt * x(Vector3(-n * w * 0.5 + (k + 0.5) * w, 0, 0)), w, k, c.derelict and k == c.variant % n)
		_wall_lamp(c, rowt * x(Vector3(0, 3.0, 3.76)))
		if c.restored:
			for k2: int in n:
				_planter(c, rowt * x(Vector3(-n * w * 0.5 + (k2 + 0.5) * w + (1.5 if k2 % 2 == 0 else -1.5), 0, 4.3)), 1.6)
	# The washing line at the gable end: two posts, a line, the week's wash.
	var px: float = 8.6
	var pa := Vector3(px, 0, 4.6)
	var pb := Vector3(px, 0, -1.6)
	var lean: float = 16.0 if c.derelict else 0.0
	c.rod("paint:pole", pa + Vector3(0, -0.6, 0), pa + Vector3(0, 2.3, 0), 0.06, 6)
	var top_b: Vector3 = pb + Vector3(sin(deg_to_rad(lean)) * 2.3, cos(deg_to_rad(lean)) * 2.3, 0)
	c.rod("paint:pole", pb + Vector3(0, -0.6, 0), top_b, 0.06, 6)
	for p: Vector3 in [pa, pb]:
		c.bx("paint:pole", Vector3(0.06, 0.06, 0.9), x(p + Vector3(0, 2.2, 0)) if p == pa or not c.derelict else x(top_b - Vector3(0, 0.1, 0), Vector3(0, 0, -lean)), 0.01)
	if c.derelict:
		# The line came down; what was on it is rag in the dust.
		KitProps.cable(b, Transform3D.IDENTITY, pa + Vector3(0, 2.2, 0), Vector3(px + 0.5, 0.05, 1.8), -0.5, 0.012)
		if not c.far:
			for k: int in 2:
				c.bx("cloth", Vector3(0.9, 0.03, 0.7), x(Vector3(px + 0.3 + k * 0.5, 0.04, 2.4 - k * 1.5), Vector3(0, 30 + k * 50, 0)), 0.01)
	else:
		var la: Vector3 = pa + Vector3(0, 2.2, 0)
		var lb: Vector3 = pb + Vector3(0, 2.2, 0)
		KitProps.cable(b, Transform3D.IDENTITY, la, lb, 0.22, 0.012)
		var keys: Array = ["cloth", "cloth", "paint:#6f8291", "cloth", "paint:#8e3a2c", "cloth"]
		var hung: int = 6 if c.restored else 3
		for k: int in hung if not c.far else 2:
			var f: float = (k + 0.7) / 6.6
			var hgt: float = [1.1, 0.7, 0.9, 1.25, 0.6, 1.0][k]
			var sagy: float = 0.22 * 4.0 * f * (1.0 - f)
			c.bx(keys[k], Vector3(0.025, hgt, 0.78), x(la.lerp(lb, f) + Vector3(0, -sagy - hgt * 0.5, 0), Vector3(0, 0, c.rng.randf_range(-4, 4))), 0.008)
	_scrub(c, x(Vector3(px + 0.2, 0, 1.5)), 1.0, 3, 0.4)
	_lichen(c, rowt * x(Vector3(0, 0.02, 4.4)), 6.0, 5)
	# One block: houses, back yards and the drying ground. Nothing to walk into.
	c.box(-1.6, -0.15, 16.6, 12.6, 6.5)
	c.box(8.2, 1.5, 3.0, 7.0, 2.4)


static func _p_pump_shed(c: Ctx) -> void:
	var b: KitMesh.Builder = c.b
	var sx: float = -3.3
	if c.far:
		c.bx("brick", Vector3(4.6, 3.3, 3.8), x(Vector3(sx, 1.65, 0)), 0.03)
		b.add("roofing", AnvilHubs.prism(PackedVector2Array([Vector2(-2.25, -0.1), Vector2(2.25, -0.1), Vector2(0, 1.3)]), 4.9), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(sx, 3.3, 0)))
	else:
		_hut(c, x(Vector3(sx, 0, 0)), Vector3(4.6, 3.3, 3.8), {"roof": "gable", "roof_key": "roofing", "rise": 1.3, "door": -1.1,
			"win": [1.1], "win_y": 1.9, "hole": c.derelict and c.variant % 2 == 0})
		b.decal("label_water", Vector2(0.9, 0.45), x(Vector3(sx + 1.15, 0.9, 1.92)))
		_wall_lamp(c, x(Vector3(sx - 1.1, 2.95, 1.9)))
		# The pump's exhaust through the roof.
		c.cyl("iron" if c.derelict else "dark_steel", 0.14, 1.6, x(Vector3(sx + 1.2, 3.6, -0.8), Vector3(0, 0, 7 if c.derelict else 0)), 0.02, 8)
	# The tank on its stand.
	var tx: float = 3.7
	var deck: float = 2.7
	var lean := Vector3(0, 0, 3.5) if c.derelict else Vector3.ZERO
	var tt: Transform3D = x(Vector3(tx, 0, 0), lean)
	for kx: float in [-1.0, 1.0]:
		for kz: float in [-1.0, 1.0]:
			_footing(c, Vector3(tx + kx * 1.25, 0, kz * 1.25), 0.6, 0.3)
			c.rod("paint:main", tt * Vector3(kx * 1.25, 0.25, kz * 1.25), tt * Vector3(kx * 1.05, deck, kz * 1.05), 0.09, 6)
	if not c.far:
		for f: int in 4:
			var rot := Basis(Vector3.UP, PI * 0.5 * f)
			c.rod("paint:main", tt * (rot * Vector3(-1.2, 0.5, 1.2)), tt * (rot * Vector3(1.08, deck - 0.2, 1.08)), 0.035, 4)
			c.rod("paint:main", tt * (rot * Vector3(1.2, 0.5, 1.2)), tt * (rot * Vector3(-1.08, deck - 0.2, 1.08)), 0.035, 4)
	c.bx("dark_steel", Vector3(2.9, 0.16, 2.9), tt * x(Vector3(0, deck, 0)), 0.04)
	if c.far:
		c.cyl("paint:main", 1.35, 2.9, tt * x(Vector3(0, deck + 0.1, 0)), 0.2, 10)
	else:
		KitProps.tank(b, tt * x(Vector3(0, deck - 0.4, 0)), 1.35, 2.7, "paint:main" if not c.derelict else "iron", c.st)
		_ladder(c, tt * x(Vector3(0, 0.2, 1.46)), deck + 0.4)
	# The delivery main from the tank down into the shed (overhead: nothing to walk into).
	if c.far:
		c.rod("paint:pipe", Vector3(tx - 1.2, deck - 0.2, 0), Vector3(sx + 2.3, 2.4, 0), 0.12, 6)
	else:
		b.tube(c.pk("paint:pipe"), PackedVector3Array([Vector3(tx - 0.4, deck + 0.3, 0), Vector3(tx - 1.7, deck + 0.3, 0), Vector3(tx - 1.7, 2.75, 0), Vector3(sx + 2.3, 2.75, 0)]), 0.12, 8, 0.36)
		c.cyl("dark_steel", 0.2, 0.08, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(sx + 2.42, 2.75, 0)), 0.0, 10)
		# A standpipe and trough by the stand: water again when restored.
		c.bx("concrete", Vector3(1.5, 0.45, 0.7), x(Vector3(tx, 0.22, 1.25)), 0.05)
		c.bx("water" if c.restored else "dirt", Vector3(1.3, 0.04, 0.5), x(Vector3(tx, 0.44, 1.25)), 0.01)
		c.rod("steel", Vector3(tx + 0.55, 0.3, 1.25), Vector3(tx + 0.55, 1.1, 1.25), 0.04, 6)
		_lichen(c, x(Vector3(tx, 0.46, 1.5)), 0.5, 3)
	_scrub(c, x(Vector3(tx, 0, 1.6)), 1.3, 6, 0.45)
	_scrub(c, x(Vector3(sx, 0, -2.3)), 1.8, 4, 0.45)
	c.box(sx, 0.0, 5.0, 4.2, 4.4)
	c.box(tx, 0.15, 3.4, 3.7, 5.8)


static func _sheet(c: Ctx, px: float, pz: float, w: float, lean: float, yaw: float = 0.0) -> void:
	c.bx("sheet", Vector3(w - 0.06, 2.1, 0.05), x(Vector3(px, 1.1, pz), Vector3(lean, yaw, c.rng.randf_range(-1.2, 1.2) if not c.restored else 0.0)), 0.01)


static func _fence(c: Ctx, x0: float, x1: float) -> void:
	var b: KitMesh.Builder = c.b
	var n: int = maxi(1, roundi((x1 - x0) / 2.2))
	var w: float = (x1 - x0) / n
	for k: int in n + 1:
		c.rod("paint:pole", Vector3(x0 + k * w, -0.7, 0), Vector3(x0 + k * w, 2.3, 0), 0.07, 6)
	for k: int in n:
		var roll: float = c.rng.randf()
		if c.derelict and roll < 0.22:
			# A sheet down in front of its bay.
			c.bx("sheet", Vector3(w - 0.1, 0.05, 2.1), x(Vector3(x0 + (k + 0.5) * w, 0.05, 1.2), Vector3(0, c.rng.randf_range(-14, 14), 0)), 0.01)
			continue
		_sheet(c, x0 + (k + 0.5) * w, 0.06, w, (c.rng.randf_range(4, 11) if roll < 0.5 else 0.0) if c.derelict else 0.0)
	if not c.far:
		for ry: float in [0.5, 1.9]:
			c.rod("dark_steel", Vector3(x0, ry, -0.03), Vector3(x1, ry, -0.03), 0.035, 4)


static func _gate_leaf(c: Ctx, hinge: Vector3, yaw_deg: float, flat: bool) -> void:
	var b: KitMesh.Builder = c.b
	var t: Transform3D = x(hinge, Vector3(0, yaw_deg, 0)) if not flat else x(hinge + Vector3(0, 0.06, 0.2), Vector3(-90, yaw_deg, 0))
	var wl: float = 2.5
	for ry: float in [0.15, 1.9]:
		c.rod("paint:accent", t * Vector3(0, ry, 0), t * Vector3(wl, ry, 0), 0.045, 5)
	for rx: float in [0.0, wl]:
		c.rod("paint:accent", t * Vector3(rx, 0.15, 0), t * Vector3(rx, 1.9, 0), 0.045, 5)
	c.rod("paint:accent", t * Vector3(0, 0.15, 0), t * Vector3(wl, 1.9, 0), 0.03, 4)
	if not c.far:
		for k: int in 7:
			c.rod("dark_steel", t * Vector3(0.3 + k * 0.32, 0.15, 0), t * Vector3(0.3 + k * 0.32, 1.9, 0), 0.016, 4)


static func _p_scrap_yard(c: Ctx) -> void:
	var b: KitMesh.Builder = c.b
	# Fence along x (the yard is behind it, -z); the gate between x -2.6 and 2.6.
	_fence(c, -11.0, -2.6)
	_fence(c, 6.5, 11.0)
	# Gate posts and leaves: one fallen, one ajar; mended, pulled to; restored, pinned open.
	for gx: float in [-2.6, 2.6]:
		c.bx("paint:pole", Vector3(0.24, 3.4, 0.24), x(Vector3(gx, 1.0, 0)), 0.04)
	if c.derelict:
		_gate_leaf(c, Vector3(-2.5, 0, 0), 62.0, false)
		_gate_leaf(c, Vector3(2.5, 0, 0.3), 196.0, true)
	else:
		_gate_leaf(c, Vector3(-2.5, 0, 0), 90.0, false)
		_gate_leaf(c, Vector3(2.5, 0, 0), 90.0, false)
	# The gate cabin, right of the gate, built into the fence line.
	var cx: float = 4.55
	if c.far:
		c.bx("brick", Vector3(3.3, 2.9, 3.0), x(Vector3(cx, 1.45, 0.3)), 0.03)
		c.bx("concrete", Vector3(3.5, 0.2, 3.2), x(Vector3(cx, 3.0, 0.3)), 0.03)
	else:
		_hut(c, x(Vector3(cx, 0, 0.3)), Vector3(3.3, 2.9, 3.0), {"roof": "flat", "roof_key": "concrete", "door": 0.7, "win": [-0.8], "win_y": 1.75, "win_size": Vector2(0.9, 1.0)})
		# The checker's window faces the gate.
		_window(c, x(Vector3(cx - 1.65, 1.75, 0.5), Vector3(0, -90, 0)), Vector2(1.2, 1.0), c.derelict)
		b.decal("label_scrap", Vector2(1.2, 0.6), x(Vector3(cx - 0.8, 2.45, 1.81)))
		_wall_lamp(c, x(Vector3(cx - 1.65, 2.6, 1.2), Vector3(0, -90, 0)))
		# The weigh barrier: up, and left up.
		c.bx("concrete", Vector3(0.4, 1.1, 0.4), x(Vector3(2.95, 0.55, 1.5)), 0.05)
		c.rod("hazard", Vector3(2.95, 1.05, 1.5), Vector3(2.95, 1.05, 1.5) + Vector3(-0.9, 0.42, 0).normalized() * 4.2 if not c.restored else Vector3(2.95, 5.2, 1.5), 0.06, 6)
	# Behind the fence, against it: cubed scrap and a stack of tyres. Sorted when restored.
	var cubes: int = [7, 6, 4][c.band] if not c.far else 3
	for k: int in cubes:
		var col: int = k % 3
		var row: int = k / 3
		var key: String = ["iron", "paint:accent", "iron", "paint:main"][(k + c.variant) % 4]
		var jit: float = 0.0 if c.restored else c.rng.randf_range(-9, 9)
		if c.far:
			c.bx(key, Vector3(1.5, 1.25, 1.5), x(Vector3(-9.6 + col * 1.75 + row * 0.5, 0.63 + row * 1.27, -1.15)))
		else:
			b.add(c.pk(key), AnvilLandKit.bale(k + c.variant), x(Vector3(-9.6 + col * 1.75 + row * 0.5, row * 1.24, -1.15), Vector3(0, jit + 90.0 * (k % 4), jit * 0.25)) * Transform3D(Basis.from_scale(Vector3(1.6, 1.3, 1.6)), Vector3.ZERO))
	if not c.far:
		for k: int in 4:
			b.add("rubber", _ring(0.4, 0.15, 12), x(Vector3(-4.2, 0.15 + k * 0.3, -1.0), Vector3(0, 0, 0 if c.restored else c.rng.randf_range(-5, 5))))
		if c.derelict:
			_litter(c, x(Vector3(-6.5, 0.02, -1.6)), 1.4, 8)
	_scrub(c, x(Vector3(8.8, 0, 0.9)), 1.8, 5, 0.45)
	_lichen(c, x(Vector3(cx, 3.11, 0.3)), 1.0, 4)
	if c.restored:
		_line(c, x(Vector3(cx, 2.86, 1.84)), 2.9)
	c.box(-6.8, -1.1, 8.6, 3.3, 3.2)
	c.box(cx + 2.15, 0.3, 8.1, 3.4, 3.4)
	if not c.derelict:
		for gx2: float in [-2.6, 2.6]:
			c.box(gx2, -1.35, 0.4, 2.7, 2.0)
	else:
		c.box(-2.6, -0.2, 0.5, 0.5, 2.4)


static func _p_settling_pond(c: Ctx) -> void:
	var b: KitMesh.Builder = c.b
	var w: float = 14.0
	var d: float = 9.0
	var hgt: float = 0.75
	# Rim walls; one length cracked and settled while derelict.
	for sz: float in [-1.0, 1.0]:
		var crack: bool = c.derelict and sz > 0
		if crack:
			c.bx("concrete", Vector3(w * 0.56, hgt + 1.0, 0.5), x(Vector3(-w * 0.22, (hgt - 1.0) * 0.5, sz * d * 0.5)), 0.05)
			c.bx("concrete", Vector3(w * 0.42, hgt + 1.0, 0.5), x(Vector3(w * 0.29, (hgt - 1.0) * 0.5 - 0.16, sz * d * 0.5 + 0.1), Vector3(5, 1.5, -2)), 0.05)
		else:
			c.bx("concrete", Vector3(w + 0.5, hgt + 1.0, 0.5), x(Vector3(0, (hgt - 1.0) * 0.5, sz * d * 0.5)), 0.05)
	for sx: float in [-1.0, 1.0]:
		c.bx("concrete", Vector3(0.5, hgt + 1.0, d - 0.5), x(Vector3(sx * w * 0.5, (hgt - 1.0) * 0.5, 0)), 0.05)
	# The floor: cracked dry mud, a low stain line on the walls; water when restored.
	c.bx("mud", Vector3(w - 0.5, 0.3, d - 0.5), x(Vector3(0, 0.03, 0)), 0.02)
	if c.restored:
		c.bx("water", Vector3(w - 0.52, 0.04, d - 0.52), x(Vector3(0, 0.52, 0)), 0.005)
	elif c.band == MENDED:
		c.cyl("water", 1.0, 0.03, Transform3D(Basis.from_scale(Vector3(3.2, 1.0, 2.0)), Vector3(-2.6, 0.19, 0.5)), 0.01, 12 if c.far else 18)
	# Inlet: a pipe over the rim at one end with its valve; the outfall notch at the other.
	if c.far:
		c.rod("paint:pipe", Vector3(-w * 0.5 - 0.45, 1.15, -1.4), Vector3(-w * 0.5 + 1.2, 1.15, -1.4), 0.22, 6)
	else:
		b.tube(c.pk("paint:pipe"), PackedVector3Array([Vector3(-w * 0.5 - 0.48, 0.3, -1.4), Vector3(-w * 0.5 - 0.48, 1.15, -1.4), Vector3(-w * 0.5 + 1.2, 1.15, -1.4), Vector3(-w * 0.5 + 1.2, 0.7, -1.4)]), 0.22, 10, 0.6)
		c.cyl("dark_steel", 0.32, 0.08, x(Vector3(-w * 0.5 + 1.2, 0.7, -1.4)), 0.0, 10)
		b.add("paint:accent", _ring(0.3, 0.035, 12), x(Vector3(-w * 0.5 + 0.2, 1.75, -1.4)))
		c.cyl("dark_steel", 0.06, 0.45, x(Vector3(-w * 0.5 + 0.2, 1.3, -1.4)), 0.01, 6)
	c.bx("dark_steel", Vector3(0.12, 0.5, 1.4), x(Vector3(w * 0.5, hgt - 0.1, 1.8)), 0.02)
	# The depth post, banded.
	c.bx("paint:#d9c7a8", Vector3(0.16, 1.9, 0.16), x(Vector3(2.4, 1.0, -1.2), Vector3(0, 0, 6 if c.derelict else 0)), 0.02)
	for k: int in 3:
		c.bx("paint:accent", Vector3(0.18, 0.14, 0.18), x(Vector3(2.4 + (0.1 * (0.5 + k * 0.5 - 1.0) * -1.0 if c.derelict else 0.0), 0.5 + k * 0.5, -1.2), Vector3(0, 0, 6 if c.derelict else 0)), 0.02)
	if not c.far:
		if c.derelict:
			# Drums left in the dried silt.
			_barrel(c, x(Vector3(-3.0, 0.02, 2.0), Vector3(14, 30, 8)), "iron", false)
			_barrel(c, x(Vector3(-1.8, 0.1, 2.6), Vector3(0, 70, 0)), "iron", true)
			_litter(c, x(Vector3(3.0, 0.19, 1.0)), 2.4, 7)
		for sz2: float in [-1.0, 1.0]:
			_lichen(c, x(Vector3(c.rng.randf_range(-4, 4), hgt, sz2 * d * 0.5)), 2.4, 4)
		if c.restored:
			# Reeds at the shallow end, scrub outside the wall.
			for k: int in 12:
				KitProps.bush(b, x(Vector3(w * 0.5 - 0.9 - c.rng.randf() * 1.4, 0.5, c.rng.randf_range(-3.6, 3.6))) * Transform3D(Basis.from_scale(Vector3(0.6, 1.5, 0.6)), Vector3.ZERO), 0.4)
	_scrub(c, x(Vector3(0, 0, d * 0.5 + 0.55)), 5.5, 7, 0.45)
	c.box(0.0, 0.0, w + 0.5, d + 0.5, 0.95)


static func _p_signal_box(c: Ctx) -> void:
	var b: KitMesh.Builder = c.b
	var bx: float = -1.6
	var base_h: float = 2.9
	if c.far:
		c.bx("brick", Vector3(5.0, base_h, 3.4), x(Vector3(bx, base_h * 0.5, 0)), 0.03)
	else:
		_hut(c, x(Vector3(bx, 0, 0)), Vector3(5.0, base_h, 3.4), {"roof": "none", "door": -1.5, "win": [0.2, 1.6], "win_y": 1.6, "win_size": Vector2(0.7, 0.8)})
	# The operating floor: boarded walls, a band of windows on three sides, a slate roof.
	var up: Transform3D = x(Vector3(bx, base_h, 0))
	c.bx("paint:#d9c7a8" if not c.derelict else "paint:main", Vector3(5.3, 2.3, 3.7), up * x(Vector3(0, 1.15, 0)), 0.04, true)
	c.bx("dark_steel", Vector3(5.5, 0.14, 3.9), up * x(Vector3(0, 0.07, 0)), 0.03)
	if not c.far:
		for k: int in 4:
			_window(c, up * x(Vector3(-1.95 + k * 1.3, 1.3, 1.86)), Vector2(1.1, 1.2), c.derelict and c.rng.randf() < 0.5)
		for sx: float in [-1.0, 1.0]:
			_window(c, up * x(Vector3(sx * 2.66, 1.3, 0.4), Vector3(0, sx * 90, 0)), Vector2(1.6, 1.2), c.derelict and c.rng.randf() < 0.5)
		b.decal("num_0%d" % (1 + c.variant), Vector2(0.7, 0.7), x(Vector3(bx + 1.7, 1.5, 1.71)))
		_line(c, up * x(Vector3(0, 2.2, 1.88)), 5.0)
		_wall_lamp(c, up * x(Vector3(-2.2, 2.05, 1.86)))
	var roof := PackedVector2Array([Vector2(-2.25, -0.05), Vector2(2.25, -0.05), Vector2(0, 1.25)])
	b.add("slate", AnvilHubs.prism(roof, 5.9), up * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 2.3, 0)))
	c.cyl("iron" if c.derelict else "dark_steel", 0.13, 1.3, up * x(Vector3(1.8, 2.7, -0.8), Vector3(0, 0, 8 if c.derelict else 0)), 0.02, 8)
	# Outside stairs up the left end to a landing by the door.
	var land: Transform3D = x(Vector3(bx - 3.1, base_h, 0.9))
	c.bx("dark_steel", Vector3(1.3, 0.1, 1.5), land * x(Vector3(0, 0.0, 0)), 0.02)
	for sz: float in [-0.65, 0.65]:
		c.rod("paint:main", Vector3(bx - 3.6, -0.6, 0.9 + sz), Vector3(bx - 3.6, base_h, 0.9 + sz), 0.07, 5)
	if c.far:
		c.bx("dark_steel", Vector3(1.1, 0.14, 4.5), Transform3D(Basis(Vector3.RIGHT, -atan2(base_h, 3.4)), Vector3(bx - 3.1, base_h * 0.5, -1.55)), 0.02)
	else:
		_stairs(c, x(Vector3(bx - 3.1, 0, -3.3)), base_h, 3.45, 1.0)
		for rail: Array in [[Vector3(bx - 3.72, 0, 0.2), Vector3(bx - 3.72, 0, 1.62)], [Vector3(bx - 3.72, 0, 1.62), Vector3(bx - 2.5, 0, 1.62)]]:
			for ry: float in [0.55, 1.0]:
				c.rod("paint:rail", (rail[0] as Vector3) + Vector3(0, base_h + ry, 0), (rail[1] as Vector3) + Vector3(0, base_h + ry, 0), 0.03, 4)
			c.rod("paint:rail", (rail[1] as Vector3) + Vector3(0, base_h, 0), (rail[1] as Vector3) + Vector3(0, base_h + 1.0, 0), 0.03, 4)
	# The semaphore: at danger and drooping; pulled off (clear) with a green lamp when restored.
	var px: float = 5.0
	_footing(c, Vector3(px, 0, 0.6), 0.8, 0.3)
	c.rod("paint:#d9c7a8" if not c.derelict else "paint:pole", Vector3(px, 0.3, 0.6), Vector3(px, 7.6, 0.6), 0.11, 8)
	b.add("dark_steel", KitMesh.pebble(0), Transform3D(Basis.from_scale(Vector3(0.16, 0.36, 0.16)), Vector3(px, 7.6, 0.6)))
	var arm_deg: float = [-68.0, 0.0, 42.0][c.band]
	var at: Transform3D = x(Vector3(px, 6.7, 0.76), Vector3(0, 0, arm_deg))
	c.bx("paint:accent", Vector3(1.7, 0.3, 0.04), at * x(Vector3(-0.85, 0, 0)), 0.01)
	c.bx("paint:#d9c7a8", Vector3(0.22, 0.3, 0.045), at * x(Vector3(-1.25, 0, 0)), 0.01)
	c.bx("dark_steel", Vector3(0.42, 0.42, 0.1), at * x(Vector3(0.24, 0, -0.03)), 0.03)
	c.cyl("trim:green" if c.restored else ("trim:red" if c.band == MENDED else "rubber"), 0.1, 0.06, at * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.24, 0, 0.04)), 0.01, 8)
	if not c.far:
		_ladder(c, x(Vector3(px, 0.3, 0.72)), 6.2)
	_scrub(c, x(Vector3(bx + 1.0, 0, 2.3)), 2.2, 6, 0.45)
	_lichen(c, x(Vector3(bx, 0.02, 2.0)), 2.4, 4)
	c.box(bx, 0.0, 5.6, 4.0, 6.4)
	c.box(bx - 3.1, -0.8, 1.6, 5.4, 4.0)
	c.box(px, 0.6, 0.9, 0.9, 7.6)


static func _p_chimney_stump(c: Ctx) -> void:
	var b: KitMesh.Builder = c.b
	var sx: float = -2.6
	var sides: int = 8
	var h: float = 6.2 + c.variant * 0.5
	var t: Transform3D = x(Vector3(sx, 0, 0), Vector3(0, 22.5, 0))
	# (A brick plinth: a plain concrete drum read as a white tub once the land was restored.)
	var jag := PackedFloat32Array()
	for k: int in sides:
		jag.append([1.5, 0.9, 0.3, 0.0, 0.5, 1.2, 1.9, 1.1][(k + c.variant) % 8])
	b.add("brick", AnvilLandKit.tower(PackedVector2Array([Vector2(2.6, -1.0), Vector2(2.6, 0.7), Vector2(2.12, 0.98), Vector2(2.05, 1.3), Vector2(1.78, h)]), sides, jag, 0.45, 2.4), t)
	# Iron bands: rust; new when restored.
	for by: float in [2.2, 4.4]:
		var rr: float = lerpf(2.05, 1.78, (by - 1.3) / (h - 1.3)) + 0.05
		c.cyl("iron" if not c.restored else "dark_steel", rr, 0.22, t * x(Vector3(0, by, 0)), 0.03, sides)
	if not c.far:
		# The flue door at the foot.
		c.bx("dark_steel", Vector3(1.0, 1.3, 0.12), x(Vector3(sx, 1.6, 1.96)), 0.03)
		b.decal("warn", Vector2(0.5, 0.5), x(Vector3(sx, 2.7, 1.9)))
	# The length that fell: a broken barrel of brick on its side, and the spill between.
	var fx: float = 3.6
	var fall := PackedVector3Array([Vector3(1.7, 0, 1), Vector3(1.6, 4.4, 0), Vector3(1.6, 4.41, 1), Vector3(1.2, 4.41, 1), Vector3(1.25, 0, 0), Vector3(1.7, 0, 1)])
	b.add("brick", KitMesh.lathe(fall, sides, 250.0), x(Vector3(fx - 1.9, 0.75, 0.2), Vector3(0, 0, -90)) * x(Vector3.ZERO, Vector3(0, 55, 0)))
	for k: int in 3 if c.far else 7:
		var sc: float = c.rng.randf_range(0.6, 1.3)
		b.add("brick", KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, k * 1.1) * Basis.from_scale(Vector3(sc * 1.2, sc * 0.9, sc)), Vector3(lerpf(-0.2, fx + 1.8, k / 6.0), -0.05, c.rng.randf_range(-1.3, 1.5))))
	_lichen(c, x(Vector3(fx, 1.9, 0.3)), 1.4, 5)
	_scrub(c, x(Vector3(fx - 0.5, 0, 2.2)), 2.4, 7, 0.5)
	if c.restored:
		# Red-leaf rooted in the open top; a light line round the foot keeps it as a marker.
		_scrub(c, t * x(Vector3(0, h - 0.3, 0)), 1.0, 6, 0.7)
		c.cyl("trim:warm", 2.63, 0.05, t * x(Vector3(0, 0.9, 0)), 0.015, sides)
	c.box(sx, 0.0, 5.2, 5.2, h + 1.5)
	c.box(2.8, 0.2, 5.6, 4.6, 2.6)


static func _p_notice_board(c: Ctx) -> void:
	var b: KitMesh.Builder = c.b
	for sx: float in [-1.0, 1.0]:
		c.bx("paint:pole", Vector3(0.16, 3.5, 0.16), x(Vector3(sx * 1.25, 1.05, 0), Vector3(0, 0, (-3.0 if c.derelict else 0.0))), 0.03)
		_footing(c, Vector3(sx * 1.25, 0, 0), 0.45, 0.2)
	# The board: hanging by one corner while derelict.
	var hang: float = -13.0 if c.derelict else 0.0
	var bt: Transform3D = x(Vector3(-1.1, 2.45, 0.02), Vector3(0, 0, hang)) * x(Vector3(1.1, -0.75, 0))
	c.bx("dark_steel", Vector3(2.3, 1.5, 0.08), bt, 0.02)
	c.bx("paint:#3c4638", Vector3(2.14, 1.34, 0.04), bt * x(Vector3(0, 0, 0.045)), 0.01)
	b.decal("logo", Vector2(0.5, 0.5), bt * x(Vector3(-0.72, 0.34, 0.08)))
	b.decal("warn", Vector2(0.36, 0.36), bt * x(Vector3(0.8, 0.4, 0.08)))
	# Pinned notices: shift lists and orders; most are gone while derelict.
	var n: int = [2, 4, 6][c.band]
	for k: int in n if not c.far else 2:
		var col: int = k % 3
		var row: int = k / 3
		var tint: String = ["paint:#e2dccb", "paint:#cfc6ae", "paint:#d8cfa0"][k % 3]
		c.bx(tint, Vector3(0.42, 0.5, 0.008), bt * x(Vector3(-0.2 + col * 0.5, 0.3 - row * 0.62, 0.07 + 0.002 * k), Vector3(0, 0, c.rng.randf_range(-5, 5) if not c.restored else c.rng.randf_range(-1, 1))), 0.002)
	# The little roof over it.
	var roof := PackedVector2Array([Vector2(-0.5, 0.0), Vector2(0.5, 0.0), Vector2(0, 0.34)])
	b.add("slate", AnvilHubs.prism(roof, 3.0), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 2.75, 0)))
	if c.restored:
		_line(c, x(Vector3(0, 2.68, 0.2)), 2.2)
		c.b.lights.append({"pos": Vector3(0, 2.2, 0.7)})
	if not c.far and c.derelict:
		c.bx("paint:#cfc6ae", Vector3(0.42, 0.008, 0.5), x(Vector3(0.6, 0.02, 0.7), Vector3(0, 30, 0)), 0.002)
	_scrub(c, x(Vector3(0, 0, -0.3)), 1.2, 4, 0.4)
	_lichen(c, x(Vector3(0, 0.21, 0)), 1.2, 2)
	c.box(0.0, 0.0, 3.0, 0.7, 3.0)


# --- The plan: what goes along the way between two bases ----------------------------------------

## Lanes (side offset in metres from the straight way between the bases, + is to the right
## walking from A to B). The middle 8 m stays clear: that is the way across.
const LANE: Dictionary = {"rail": 9.0, "pipe": -12.0, "road": 30.0}
const PYLON_SIDE: float = -30.0
const CLEAR_M: float = 4.0     # half width of the way kept clear down the middle
const NEAR_M: float = 150.0   # "near a base": cottages, the notice board, the road
const PLAN_GAP_M: float = 3.0  # least gap between two footprints that do not abut in a lane
const BASE_MARGIN_M: float = 8.0


## What stands between two bases `dist_m` apart (centre to centre). Pure data, the same for the
## same arguments. Each entry: {piece, along (m from A's centre towards B), side (m, + right),
## yaw (rad about up; 0 = the piece's +X along A to B), seed, role ("line" | "near" | "off")}.
## Nothing reaches inside base_r_a of A or base_r_b of B; footprints keep PLAN_GAP_M apart
## (pieces of one lane abut). The rail runs the whole way, the pipeline in stretches, the road
## and the cottages near the bases, heaps, ponds and yards off the line. CLEAR_M each side of the
## straight way stays empty.
static func plan(dist_m: float, seed_v: int, base_r_a: float = 75.0, base_r_b: float = 75.0) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 2654435761 + 1013
	# Start far enough out that the widest corridor (the far lanes) clears both base circles.
	var s0: float = base_r_a + BASE_MARGIN_M
	var s1: float = dist_m - base_r_b - BASE_MARGIN_M
	if s1 - s0 < LINE_STEP * 2.0:
		return out
	var n: int = int((s1 - s0) / LINE_STEP)
	var lead: float = s0 + ((s1 - s0) - n * LINE_STEP) * 0.5 + LINE_STEP * 0.5
	var used: Array = []  # [centre: Vector2 (along, side), half: Vector2, yaw]
	# The ore line, the whole way; one wagon came off about every 400 m.
	var wagon_every: int = 16
	var wagon_at: int = rng.randi_range(mini(3, n - 1), mini(wagon_every, n) - 1) if n > 2 else -1
	for k: int in n:
		var piece: String = "derailed_wagon" if (k - wagon_at) % wagon_every == 0 and k >= wagon_at and wagon_at >= 0 else "ore_rail"
		_put(out, used, piece, lead + k * LINE_STEP, LANE["rail"], 0.0, rng, "line", true)
	# The slurry main, in stretches of 3-6 lengths with breaks (it was cut up for scrap).
	var k2: int = rng.randi_range(0, 2)
	while k2 < n:
		var run: int = mini(rng.randi_range(3, 6), n - k2)
		var leak: int = rng.randi_range(0, run - 1) if run >= 3 else -1
		for q: int in run:
			_put(out, used, "leaking_joint" if q == leak else "pipeline", lead + (k2 + q) * LINE_STEP, LANE["pipe"], 0.0, rng, "line", true)
		k2 += run + rng.randi_range(2, 5)
	# The works road, three lengths out from each base, with one lorry left on it.
	for end: int in 2:
		var lengths: int = mini(3, n / 2)
		var lorry: int = rng.randi_range(0, maxi(lengths - 1, 0))
		for q: int in lengths:
			var kk: int = q if end == 0 else n - 1 - q
			_put(out, used, "lorry_shell" if q == lorry and end == (seed_v & 1) else "concrete_road", lead + kk * LINE_STEP, LANE["road"], 0.0 if end == 0 else PI, rng, "line", true)
	# Near each base: the notice board by the way, cottages facing it, the signal box on the
	# line, a pump shed by the main.
	for end2: int in 2:
		var sgn: float = 1.0 if end2 == 0 else -1.0
		var from: float = s0 if end2 == 0 else s1
		var span: float = minf(NEAR_M, (s1 - s0) * 0.5)
		_try(out, used, "notice_board", from + sgn * 4.0, -(CLEAR_M + 1.0), 0.0, rng, "near", s0, s1)
		_try(out, used, "signal_box", from + sgn * minf(34.0, span * 0.5), LANE["rail"] + 9.0, PI, rng, "near", s0, s1)  # (8.5 left exactly PLAN_GAP_M to the rail: refused by a rounding error, every time)
		_try(out, used, "cottage_row", from + sgn * minf(30.0 + rng.randf_range(0, 20), span * 0.6), 46.5 + rng.randf_range(0, 5), PI, rng, "near", s0, s1)
		if span > 90.0:
			_try(out, used, "cottage_row", from + sgn * (70.0 + rng.randf_range(0, 30)), -(44.5 + rng.randf_range(0, 5)), 0.0, rng, "near", s0, s1)
		_try(out, used, "pump_shed", from + sgn * minf(52.0 + rng.randf_range(0, 20), span * 0.8), LANE["pipe"] - 8.5, 0.0, rng, "near", s0, s1)
	# Along the way: pylons every third length on the right, past the rail.
	var k3: int = rng.randi_range(0, 2)
	while k3 < n:
		_try(out, used, "pylon_row", lead + k3 * LINE_STEP, PYLON_SIDE, 0.0, rng, "off", s0, s1)
		k3 += 3
	# Off the line: heaps, ponds, yards and a stump, one about every 110 m, alternating sides.
	var off_kinds: Array[String] = ["slag_heap", "settling_pond", "scrap_yard", "chimney_stump"]
	var at: float = s0 + NEAR_M * 0.5 + rng.randf_range(0.0, 40.0)
	var turn: int = rng.randi() % 4
	while at < s1 - 20.0:
		var piece2: String = off_kinds[turn % off_kinds.size()]
		var right: bool = turn % 2 == 0
		# Right of the rail the land is open once the road has ended; left, past the pylons.
		var by_road: bool = at < s0 + LINE_STEP * 3.5 or at > s1 - LINE_STEP * 3.5
		var side: float = ((62.0 if by_road else 30.0) + rng.randf_range(0.0, 14.0)) if right else -(48.0 + rng.randf_range(0.0, 12.0))
		# Heaps tip away from the line; yards and ponds face it.
		var yaw: float = rng.randf_range(-0.35, 0.35) + (PI if right else 0.0)
		_try(out, used, piece2, at, side, yaw, rng, "off", s0, s1)
		at += 90.0 + rng.randf_range(0.0, 45.0)
		turn += 1
	# [anvil-ways] Further out (round_plan has the land near a base): something tall every 170 m or so
	# to walk towards, wild rock between. On numbers of their own, after everything else, so what stood
	# here before still stands where it did.
	var far_rng := RandomNumberGenerator.new()
	far_rng.seed = seed_v * 40503 + 77
	var tall: Array[String] = AnvilLandmarks.TALL.duplicate()
	_mix(tall, far_rng)
	var q2: int = 0
	var at2: float = base_r_a + 330.0
	while at2 < dist_m - base_r_b - 330.0:
		var sd: float = (1.0 if q2 % 2 == 0 else -1.0) * far_rng.randf_range(70.0, 80.0)
		_try(out, used, tall[q2 % tall.size()], at2, sd, far_rng.randf_range(-0.3, 0.3) + (PI if sd > 0.0 else 0.0), far_rng, "off", s0, s1)
		_try(out, used, AnvilLandmarks.WILD[q2 % 2], at2 + far_rng.randf_range(60.0, 90.0), -sd * far_rng.randf_range(0.8, 1.05), far_rng.randf_range(-PI, PI), far_rng, "off", s0, s1)
		at2 += far_rng.randf_range(150.0, 195.0)
		q2 += 1
	at2 = s0 + 20.0
	while at2 < s1 - 20.0:
		_try(out, used, "boulders", at2, (1.0 if far_rng.randf() < 0.5 else -1.0) * far_rng.randf_range(20.0, 88.0), far_rng.randf_range(-PI, PI), far_rng, "off", s0, s1)
		at2 += far_rng.randf_range(38.0, 80.0)
	return out


static func _mix(a: Array[String], rng: RandomNumberGenerator) -> void:
	for i: int in range(a.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var t: String = a[i]
		a[i] = a[j]
		a[j] = t


## [anvil-ways] What stands in the land round one base, in every direction and not only along its ways:
## places to try, in slots (the first place of a slot that is free gets the piece). Entries as plan()'s,
## measured from the base: along towards the next base, side to the right. Reaches ROUND_M out.
##   tall    the six tall things, one every 60 degrees, 200 to 310 m out, and further out all six once
##           more in the gaps between: each kind's other variant, on the far side of the base from its first
##   works   the coke ovens and the steam shovel, nearer
##   old     a slag heap, a pond, a scrap yard and a chimney stump
##   wild    basalt, ridges and boulders, from the edge of the base's own ground outwards
const ROUND_M: float = 450.0

static func round_plan(seed_v: int, base_r: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v * 69069 + 5
	var a0: float = rng.randf() * TAU
	var tall: Array[String] = AnvilLandmarks.TALL.duplicate()
	_mix(tall, rng)
	var slots: Array = []  # [piece, bearing, least and most metres out, how far the bearing may move]
	for k: int in tall.size():
		slots.append([tall[k], a0 + TAU * k / 6.0 + rng.randf_range(-0.2, 0.2), 200.0, 310.0, 0.5])
	for k: int in tall.size():
		slots.append([tall[(k + 3) % 6], a0 + TAU * (k + 0.5) / 6.0 + rng.randf_range(-0.15, 0.15), 320.0, 430.0, 0.4])
	slots.append(["coke_ovens", a0 + TAU / 12.0, 180.0, 290.0, 0.6])
	slots.append(["steam_shovel", a0 + TAU * 7.0 / 12.0, 165.0, 260.0, 0.6])
	var old: Array[String] = ["slag_heap", "settling_pond", "scrap_yard", "chimney_stump"]
	_mix(old, rng)
	for k: int in 4:
		slots.append([old[k], a0 + TAU * (k + 0.5) / 4.0 + 0.35, 170.0, 390.0, 0.6])
	for k: int in 18:
		slots.append([["boulders", "basalt_crag", "boulders", "lava_ridge"][k % 4], a0 + k * 2.39996, 150.0 + 14.0 * k, 190.0 + 14.0 * k, 0.8])
	for i: int in slots.size():
		var s: Array = slots[i]
		var half: float = footprint(s[0]).length() * 0.5
		var seed_e: int = int(rng.randi() & 0x7fffffff)
		if i < 12:  # the first ring one variant, the second the other
			seed_e = (seed_e & ~1) | ((int(i >= 6) + seed_v + tall.find(s[0])) & 1)
		for go: int in 7:
			var wide: float = float(s[4]) * go / 6.0
			var b: float = float(s[1]) + rng.randf_range(-wide, wide)
			var d: float = maxf(rng.randf_range(s[2], s[3]), base_r + 6.0 + half)
			if d > ROUND_M - half:
				d = ROUND_M - half
			# The front looks at the base (rock lies any way it likes).
			var yaw: float = atan2(-cos(b), -sin(b)) + rng.randf_range(-0.4, 0.4)
			if s[0] in AnvilLandmarks.WILD:
				yaw = rng.randf() * TAU
			out.append({"piece": s[0], "along": cos(b) * d, "side": sin(b) * d, "yaw": yaw, "seed": seed_e, "role": "round", "slot": i})
	return out


## plan() for two base positions: flat points (radius 0) or points / directions on a globe of
## `radius` (the way is the great circle between them).
static func plan_between(a: Vector3, b: Vector3, seed_v: int, base_r_a: float = 75.0, base_r_b: float = 75.0, radius: float = 0.0) -> Array[Dictionary]:
	return plan(distance(a, b, radius), seed_v, base_r_a, base_r_b)


static func distance(a: Vector3, b: Vector3, radius: float = 0.0) -> float:
	return a.distance_to(b) if radius <= 0.0 else a.normalized().angle_to(b.normalized()) * radius


## Where a plan entry stands. Flat (radius 0): a and b are points, +Y is up. Globe: a and b are
## directions (or points) from the planet's centre; the origin is on the sphere of `radius`
## (add the terrain's height along the basis' +Y). Basis: +Y up, +X the piece's long axis.
static func place(a: Vector3, b: Vector3, entry: Dictionary, radius: float = 0.0) -> Transform3D:
	var along: float = float(entry["along"])
	var side: float = float(entry["side"])
	var yaw: float = float(entry.get("yaw", 0.0))
	if radius <= 0.0:
		var f: Vector3 = (b - a)
		f.y = 0.0
		f = f.normalized()
		var r: Vector3 = f.cross(Vector3.UP).normalized()
		var o: Vector3 = a + f * along + r * side
		var fx: Vector3 = f.rotated(Vector3.UP, yaw)
		return Transform3D(Basis(fx, Vector3.UP, fx.cross(Vector3.UP).normalized()), o)
	var da: Vector3 = a.normalized()
	var db: Vector3 = b.normalized()
	var axis: Vector3 = da.cross(db).normalized()  # the great circle's pole
	var up0: Vector3 = da.rotated(axis, along / radius)
	var fwd0: Vector3 = axis.cross(up0).normalized()
	# Step sideways along the geodesic at right angles to the way.
	var up: Vector3 = up0.rotated(fwd0, side / radius).normalized()
	var fwd: Vector3 = (fwd0 - up * fwd0.dot(up)).normalized()
	var fx2: Vector3 = fwd.rotated(up, yaw)
	return Transform3D(Basis(fx2, up, fx2.cross(up).normalized()), up * radius)


## Which bases to join: each base to its `per_base` nearest (no pair twice), as index pairs
## (lower index first: use it as A, and seed the pair's plan from both indices).
static func links(points: Array[Vector3], per_base: int = 2, radius: float = 0.0) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for i: int in points.size():
		var order: Array = []
		for j: int in points.size():
			if j != i:
				order.append([distance(points[i], points[j], radius), j])
		order.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0] or (p[0] == q[0] and p[1] < q[1]))
		for k: int in mini(per_base, order.size()):
			var j2: int = order[k][1]
			var pair := Vector2i(mini(i, j2), maxi(i, j2))
			if not out.has(pair):
				out.append(pair)
	return out


## The gap (m) between two footprints given as [centre (along, side), half size, yaw].
static func rect_gap(a: Array, b: Array) -> float:
	var best: float = -INF
	for pair: Array in [[a, b], [b, a]]:
		var p: Array = pair[0]
		var q: Array = pair[1]
		for ax: Vector2 in [Vector2.RIGHT.rotated(float(p[2])), Vector2.DOWN.rotated(float(p[2]))]:
			var rp: float = absf(ax.dot(Vector2.RIGHT.rotated(float(p[2])))) * (p[1] as Vector2).x + absf(ax.dot(Vector2.DOWN.rotated(float(p[2])))) * (p[1] as Vector2).y
			var rq: float = absf(ax.dot(Vector2.RIGHT.rotated(float(q[2])))) * (q[1] as Vector2).x + absf(ax.dot(Vector2.DOWN.rotated(float(q[2])))) * (q[1] as Vector2).y
			best = maxf(best, absf(ax.dot((q[0] as Vector2) - (p[0] as Vector2))) - rp - rq)
	return best


## An entry's footprint as rect_gap wants it. In plan space x = along, y = side; a yaw about +Y
## turns the piece's +X towards -side, here towards +side: a turned piece is measured mirrored, so two that stand
## cornerwise can come a little nearer than PLAN_GAP_M. Left so: -yaw would refuse other places, and what stands on
## the land of every game would change.
static func entry_rect(e: Dictionary) -> Array:
	return [Vector2(float(e["along"]), float(e["side"])), footprint(str(e["piece"])) * 0.5, float(e.get("yaw", 0.0))]


static func _put(out: Array[Dictionary], used: Array, piece: String, along: float, side: float, yaw: float, rng: RandomNumberGenerator, role: String, lane: bool) -> void:
	var e: Dictionary = {"piece": piece, "along": along, "side": side, "yaw": yaw, "seed": int(rng.randi() & 0x7fffffff), "role": role}
	if lane:
		e["lane"] = LINE.get(piece, "")
	out.append(e)
	used.append(entry_rect(e))


## Adds the piece if it is clear of the bases' ends and of everything already placed.
static func _try(out: Array[Dictionary], used: Array, piece: String, along: float, side: float, yaw: float, rng: RandomNumberGenerator, role: String, s0: float, s1: float) -> bool:
	var seed_e: int = int(rng.randi() & 0x7fffffff)  # drawn either way, so one refusal does not reshuffle the rest
	var e: Dictionary = {"piece": piece, "along": along, "side": side, "yaw": yaw, "seed": seed_e, "role": role}
	var r: Array = entry_rect(e)
	var half: Vector2 = r[1]
	var ext: float = absf(cos(yaw)) * half.x + absf(sin(yaw)) * half.y
	if along - ext < s0 or along + ext > s1:
		return false
	var reach: float = half.length() + PLAN_GAP_M
	for u: Array in used:
		# (Far apart along the way: no need to measure. A long way has two hundred footprints.)
		if absf((u[0] as Vector2).x - along) < reach + (u[1] as Vector2).length() and rect_gap(r, u) < PLAN_GAP_M:
			return false
	out.append(e)
	used.append(r)
	return true


## The game's hook (planet/planets/anvil/hooks.gd, core/planet_hooks.gd "outskirts"): the land
## between the bases on the real globe (anvil_outskirts_field.gd), under `host`.
static func hook(host: Node3D, ctx: Dictionary) -> Node3D:
	if host == null or ctx.get("grid") == null or ctx.get("terrain") == null or ctx.get("cells") == null:
		return null
	var hubs: Array = ctx.get("hubs", [])
	if hubs.size() < 2:
		return null
	var field := AnvilOutskirtsField.new()
	field.name = "AnvilOutskirts"
	host.add_child(field)
	field.setup(ctx)
	AnvilOutskirtsShots.attach(field, host)
	return field

class_name AnvilSites
extends RefCounted
## [planet-anvil] Anvil's placeable site prefabs: compact local scenes (60-100 m across) built on a
## locally flat patch around the site root's origin, local +Y up. No world origin, no horizon, no
## far terrain: a sphere placer orients `site_root` on the globe and calls
##   AnvilSites.build(site_root, site_id, stage, restoration)
## stage = base level 1..5 (ruin 1, mid 2-3, restored 4-5), restoration = 0..1 (mean hex level / 5).
## Sites (listed in data/planets.json anvil.sites):
##   foundry_yard    hub base: casting hall, two stacks, conveyor truss, ore spur, ember slag; keeps
##                   a 12 m clear core for the hub's own depot/workbench/pad
##   foundry_tower   landmark: the Ledger's colossal foundry stack, buttresses, a lattice crane
##   lava_forge      landmark: a running furnace pouring molten slag down a channel to a pool
##   ruined_smelter  landmark: a collapsed smelter hall, tipped pots, a toppled stack
## [anvil-bases] More hub bases, so Anvil's 20 bases differ (built in AnvilHubs, anvil_hubs.gd):
##   rolling_mill    hub: long saw-tooth mill shed, coil yard under a portal gantry crane
##   slag_quarry     hub: horseshoe of terraced slag tips, tipping rail with pot cars, winch house
##   rail_depot      hub: ore wagons on sidings, water and sand towers, signal gantry, turntable
##                   and brick roundhouse
##   cooling_towers  hub: squat hyperboloid cooling towers, big pipes, brick pump house
##   furnace_row     hub: a workers' town street, brick terraces, the canteen, a little square
##   ore_dock        hub: canal with ore barges, ship loader, hopper bins, bucket-wheel reclaimer
## [anvil-looks] Bases 11-20 (switchback_yard, raincatch, kiln_street, bucket_bend, twin_flues,
## ribbon_mill, blackglass_cut, roundhouse_end, pipe_orchard, lantern_court) keep their prefab id
## in data/planets.json but build a design of their own, picked by opts.hub.id (AnvilHubs.LOOKS).
## Hubs take an optional opts {"seed"} / {"hub_index"}: build(site_root, id, stage, r, opts).
## Every site is fully trashed while ruined (junk MultiMeshes with the rust/soot coat, scrap
## mounds); restoration clears the trash, cools the lava, greens the ground and plants it, and
## stage 4-5 adds vertical gardens, domes and thin warm-white light lines.

const Batch = PropBatch.Batch
const SITES: Array[String] = ["foundry_yard", "foundry_tower", "lava_forge", "ruined_smelter",
	"rolling_mill", "slag_quarry", "rail_depot", "cooling_towers", "furnace_row", "ore_dock"]
const TRASH: Array[String] = ["rusted_wheel_rim_02", "Barrel_01", "old_tyre", "tire_pump", "wooden_crate_02", "metal_jerrycan", "can_rusted", "oil_tin", "propane_tank"]


static func build(site_root: Node3D, site_id: String, stage: int, restoration: float, opts: Dictionary = {}) -> Node3D:
	var kit: AnvilEnv = AnvilEnv.kit()
	site_root.add_child(kit)
	var root := Node3D.new()
	root.name = "AnvilSite_" + site_id
	site_root.add_child(root)
	stage = clampi(stage, 1, 5)
	restoration = clampf(restoration, 0.0, 1.0)
	_apply_site_recovery(kit, stage, restoration)
	var look: String = AnvilHubs.look_id(site_id, opts)  # [anvil-looks] bases 11-20: their own design
	match site_id if look == "" else "":
		"":
			for step: Callable in AnvilHubs.steps(look, kit, root, stage, restoration, opts):
				step.call()
		"foundry_yard":
			_foundry_yard(kit, root, stage, restoration)
		"foundry_tower":
			_foundry_tower(kit, root, stage, restoration, opts.has("hub"))
		"lava_forge":
			_lava_forge(kit, root, stage, restoration, opts.has("hub"))
		"ruined_smelter":
			_ruined_smelter(kit, root, stage, restoration)
		_:
			if AnvilHubs.has(site_id):
				for step: Callable in AnvilHubs.steps(site_id, kit, root, stage, restoration, opts):
					step.call()
			else:
				push_warning("AnvilSites: unknown site " + site_id)
	AnvilHeat.dress(kit, root, opts)  # molten slag: its light, embers, smoke and what grows back
	_vary(root, site_id if look == "" else look, opts)
	_own_dirt(kit, root)
	KitBatch.merge(root)  # [orbE] perf: the site's kit buildings as one surface per material
	PropBatch.merge(root)  # [orbE] and its static loose pieces
	root.set_meta("site", site_id)
	root.set_meta("look", look)
	root.set_meta("stage", stage)
	root.set_meta("restoration", restoration)
	return root


## [orbE] build() behind the globe's loading screen: the hub yard yields between its steps
## (BuildBudget) so no frame runs over ~1 s; the landmarks build at once, as before. Same result.
static func build_async(site_root: Node3D, site_id: String, stage: int, restoration: float, opts: Dictionary = {}) -> Node3D:
	if DevHooks.has("anvil-tour"):  # dev: Anvil's bases on the globe in one run (anvil_tour.gd)
		(load("res://planet/planets/anvil/anvil_tour.gd") as GDScript).call("maybe_start", site_root)
	if not is_hub(site_id) or not BuildBudget.active():
		return build(site_root, site_id, stage, restoration, opts)
	var kit: AnvilEnv = AnvilEnv.kit()
	site_root.add_child(kit)
	var root := Node3D.new()
	root.name = "AnvilSite_" + site_id
	site_root.add_child(root)
	stage = clampi(stage, 1, 5)
	restoration = clampf(restoration, 0.0, 1.0)
	_apply_site_recovery(kit, stage, restoration)
	var look: String = AnvilHubs.look_id(site_id, opts)  # [anvil-looks]
	var steps: Array[Callable] = _foundry_yard_steps(kit, root, stage, restoration) if site_id == "foundry_yard" and look == "" else AnvilHubs.steps(site_id if look == "" else look, kit, root, stage, restoration, opts)
	for step: Callable in steps:
		step.call()
		await BuildBudget.check("anvil:" + site_id)
		if not is_instance_valid(root):
			return null  # flown on before it stood
	AnvilHeat.dress(kit, root, opts)  # molten slag: its light, embers, smoke and what grows back
	_vary(root, site_id if look == "" else look, opts)
	_own_dirt(kit, root)
	KitBatch.merge(root)  # [orbE]
	PropBatch.merge(root)
	root.set_meta("site", site_id)
	root.set_meta("look", look)
	root.set_meta("stage", stage)
	root.set_meta("restoration", restoration)
	return root


## The dirt between and round the kit's paving is a yellow sand, right for Verdance. Here it lay on the red
## ground as a pale patch with a hard edge, round the yard and round every building: it takes the yard's own.
static func _own_dirt(kit: AnvilEnv, root: Node3D) -> void:
	for patch: Node in root.find_children("KitGroundPatch*", "Node3D", true, false):
		var plates := patch.get_node_or_null("Plates") as MeshInstance3D
		if plates == null or not plates.mesh is ArrayMesh:
			continue
		for i: int in plates.mesh.get_surface_count():
			if (plates.mesh as ArrayMesh).surface_get_name(i) == "dirt":
				plates.set_surface_override_material(i, kit.terrain_mat)


## [anvil-bases] Hub prefabs (the stepped, async-built ones): the foundry yard and AnvilHubs'.
static func is_hub(site_id: String) -> bool:
	return site_id == "foundry_yard" or AnvilHubs.has(site_id)


const HOME_YAW: float = 0.0


## [anvil-bases] A base's own heading: with opts seed / hub_index the whole hub yard turns about
## its clear core, so the same prefab at two bases meets the suns and the paths differently.
static func _vary(root: Node3D, site_id: String, opts: Dictionary) -> void:
	if not is_hub(site_id) or not (opts.has("seed") or opts.has("hub_index")):
		return
	# The home base keeps one heading on every map: its machines, landing pad and Museum are placed for it.
	root.rotation.y = HOME_YAW if int(opts.get("hub_index", -1)) == 0 else AnvilHubs.variation(site_id, opts).yaw
	root.set_meta("variation", opts.duplicate())


static func _apply_site_recovery(kit: AnvilEnv, stage: int, restoration: float) -> void:
	kit.level = stage
	kit.restore = restoration
	# Lichen first, then pockets of meadow as the site comes back to life.
	# Preserve exposed oxide on paths and the dark slag on steep faces.
	var cover := eff(stage, restoration)
	kit.terrain_mat.set_shader_parameter("restore", cover * 0.88)
	kit.cover_heaps(cover)  # with the ground and the walls: they turned red and green, and the heaps stayed black


## Restoration actually shown (a high base stage counts too: a rebuilt base is never grim).
static func eff(stage: int, restoration: float) -> float:
	return maxf(restoration, float(stage - 1) / 4.0 * 0.8)


# --- Shared pieces ------------------------------------------------------------------------------

## Temporary planting surface. Each sector is spanned by two radial steps.
## In those coordinates x + y is the ring number. Follow the same diagonal
## as ground_patch so even the sloping rim matches the rendered triangles.
class PlantingSurface:
	const SECTORS := 96
	const RINGS := 28
	var heights := PackedFloat32Array()
	var spokes := PackedVector2Array()

	func height(x: float, z: float) -> float:
		var p := Vector2(x, z)
		var j := clampi(floori(fposmod(p.angle(), TAU) * SECTORS / TAU), 0, SECTORS - 1)
		var a := spokes[j]
		var b := spokes[j + 1]
		var det := a.cross(b)
		var u := maxf(p.cross(b) / det, 0.0)
		var v := maxf(a.cross(p) / det, 0.0)
		var ring := u + v
		if ring > RINGS - 1:
			return INF
		var i := mini(floori(ring), RINGS - 2)
		var f := ring - i
		var k := j * RINGS + i
		if i > 0 and v <= i * (1.0 - f):
			var w := v / i
			return heights[k] * (1.0 - f - w) + heights[k + 1] * f + heights[k + RINGS] * w
		var w := u / (i + 1)
		return heights[k + 1] * w + heights[k + RINGS] * (1.0 - f) + heights[k + RINGS + 1] * (f - w)


## The site's own ground: a noisy-edged disc of dust with low bumps, dipping under at the rim so it
## melts into whatever surface the site is placed on.
static func ground_patch(kit: AnvilEnv, root: Node3D, radius: float, seed_v: int) -> void:
	var yard: Vector3 = root.get_meta("yard_centre", Vector3.INF)
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	nz.frequency = 0.05
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var na := PlantingSurface.SECTORS
	var nr := PlantingSurface.RINGS
	var surface := PlantingSurface.new()
	root.set_meta("planting_surface", surface)
	for j: int in na + 1:
		var a: float = TAU * float(j % na) / na
		var edge_r: float = radius * (1.0 + nz.get_noise_1d(a * 9.0) * 0.12)
		surface.spokes.append(Vector2(cos(a), sin(a)) * edge_r / (nr - 1))
		for i: int in nr:
			var u: float = float(i) / (nr - 1)
			var rr: float = edge_r * u
			var x: float = cos(a) * rr
			var z: float = sin(a) * rr
			# Keep the interior above the underlying soil. Let only the
			# perimeter roll down into it, avoiding triangular bare patches.
			var relief := nz.get_noise_2d(x, z) * 0.35 * smoothstep(0.15, 0.5, u)
			if relief < 0.0:
				relief = 0.16 * tanh(relief / 0.16)
			# Everything is built at y = 0: where it stands the ground only breathes, so the soil does
			# not come up through the floors and barrels do not hang over a dip.
			relief *= lerpf(0.25, 1.0, smoothstep(0.75, 0.95, u))
			var y := relief - 0.3 * smoothstep(0.9, 1.0, u) - 0.03
			if yard.is_finite():
				y = lerpf(-0.04, y, smoothstep(13.0, 16.0, yard.distance_to(Vector3(x, 0, z))))
			surface.heights.append(y)
			st.add_vertex(Vector3(x, y, z))
	for j: int in na:
		for i: int in nr - 1:
			var a0: int = j * nr + i
			var b0: int = (j + 1) * nr + i
			for idx: int in [a0, a0 + 1, b0, b0, a0 + 1, b0 + 1]:
				st.add_index(idx)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = st.commit()
	mi.material_override = kit.terrain_mat
	mi.set_meta("heights", surface)  # what is set down here later asks this, not the graphics card
	root.add_child(mi)


## Whether something `reach` metres wide at p would stand on ground that is kept free.
static func _in_clear(clear: Rect2, p: Vector3, reach: float) -> bool:
	return clear.has_area() and clear.grow(reach).has_point(Vector2(p.x, p.z))


## A low, broken ring of slag ridges and junk round the site, so its edge never ends in a line.
static func edge_ring(kit: AnvilEnv, root: Node3D, radius: float, restoration: float, seed_v: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var b := Batch.new()
	var n: int = int(radius * 0.7)
	for k: int in n:
		var a: float = TAU * k / n + rng.randf_range(-0.08, 0.08)
		if rng.randf() < 0.18:
			continue  # gaps: ways in
		var r: float = radius * rng.randf_range(0.88, 1.12)
		var len_: float = rng.randf_range(5.0, 11.0)
		var hgt: float = rng.randf_range(0.6, 2.2)
		var bs := Basis(Vector3.UP, -a) * Basis.from_scale(Vector3(rng.randf_range(2.0, 3.5), hgt, len_ * 0.5))
		var at := Vector3(cos(a) * r, -0.35, sin(a) * r)
		if not _in_clear(root.get_meta("keep_clear", Rect2()), at, 4.0):
			b.add(AnvilProps.slag_mesh(seed_v + k), Transform3D(bs, at), kit.mat("ridge"))
		if rng.randf() < 0.35:
			var r2: float = r + rng.randf_range(4.0, 9.0)
			b.add(AnvilProps.slag_mesh(seed_v + 400 + k), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(1.2, 3.0) * Vector3(1.0, 0.45, 1.0)), Vector3(cos(a + 0.05) * r2, -0.3, sin(a + 0.05) * r2)), kit.mat("rust_heap") if k % 2 else kit.mat("ridge"))
	b.flush(root)
	trash(kit, root, radius * 1.35, radius * 0.86, 260, restoration * 0.6, seed_v + 77, -0.2, "EdgeTrash_")


## Restored ground: zones of meadow grass with flowers, red-leaf thickets, lichen beds and bare
## dust, crossed by gravel paths; grass heights vary by zone and noise.
static func ground_cover(kit: AnvilEnv, root: Node3D, radius: float, keep_r: float, restoration: float, seed_v: int) -> void:
	var surface: PlantingSurface = root.get_meta("planting_surface")
	root.remove_meta("planting_surface")
	if restoration < 0.08:
		return
	kit.set_meta("planted", surface)  # AnvilHeat.dress plants the banks on it, and drops it
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	nz.frequency = 0.045
	var nz2 := FastNoiseLite.new()
	nz2.seed = seed_v + 5
	nz2.frequency = 0.16
	# Gravel paths out from the core.
	var paths: Array[PackedVector3Array] = []
	var n_paths: int = 3
	for p: int in n_paths:
		var a0: float = TAU * p / n_paths + rng.randf_range(-0.4, 0.4)
		var pts := PackedVector3Array()
		var steps: int = int(radius / 2.0)
		for k: int in steps + 1:
			var t: float = float(k) / steps
			var a: float = a0 + sin(t * 3.0 + p) * 0.25
			var r: float = lerpf(keep_r * 0.8, radius * 0.95, t)
			pts.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
		paths.append(pts)
		path_ribbon(kit, root, pts, 1.8, seed_v + p)
	var yard: Vector3 = root.get_meta("yard_centre", Vector3.INF)
	var clear: Rect2 = root.get_meta("keep_clear", Rect2())
	var wet: Dictionary = AnvilHeat.cells(root)  # no meadow in the slag
	var near_path := func(x: float, z: float, w: float) -> bool:
		if (yard.is_finite() and yard.distance_to(Vector3(x, 0, z)) < 13.0) or AnvilHeat.on_slag(wet, x, z) or _in_clear(clear, Vector3(x, 0, z), 0.5):
			return true
		for pts: PackedVector3Array in paths:
			for k: int in range(0, pts.size(), 1):
				if Vector2(pts[k].x - x, pts[k].z - z).length() < w:
					return true
		return false
	var q: int = clampi(Settings.quality, 0, 3)
	var grass_n: int = int([1800, 2600, 3600, 4200][q] * restoration)
	var flower_n: int = int([300, 450, 600, 700][q] * restoration)
	var tuft: ArrayMesh = Meadow._tuft_mesh()
	var flower: ArrayMesh = Meadow._flower_mesh()
	var gmat := ShaderMaterial.new()
	gmat.shader = preload("res://planet/planets/anvil/anvil_grass.gdshader")
	FloraKit.sways(gmat)
	for kind: int in 2:
		var want: int = grass_n if kind == 0 else flower_n
		var xfs: Array[Transform3D] = []
		var cols: Array[Color] = []
		var tries: int = 0
		while xfs.size() < want and tries < want * 6:
			tries += 1
			var a: float = rng.randf() * TAU
			var r: float = lerpf(keep_r, radius * 0.97, sqrt(rng.randf()))
			var x: float = cos(a) * r
			var z: float = sin(a) * r
			var zone: float = nz.get_noise_2d(x, z)
			# Meadow where zone is low-mid; flowers only in its heart.
			if zone > 0.12 or zone < -0.45:
				continue
			if kind == 1 and (zone > -0.05 or nz2.get_noise_2d(x, z) < 0.1):
				continue
			if near_path.call(x, z, 1.5):
				continue
			var lush: float = clampf(0.5 - zone * 1.6 + nz2.get_noise_2d(x, z) * 0.5, 0.0, 1.0)
			var hgt: float = lerpf(0.25, 0.95, lush) * rng.randf_range(0.7, 1.25) * (0.7 if kind == 1 else 1.0)
			var wid: float = rng.randf_range(0.8, 1.3) * (0.6 if kind == 1 else 1.0)
			var ground := surface.height(x, z)
			if not is_finite(ground):
				continue
			xfs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(wid, hgt, wid)), Vector3(x, ground - 0.035, z)))
			var g := Color(0.28, 0.5, 0.17).lerp(Color(0.5, 0.52, 0.2), rng.randf() * (1.0 - lush))
			g = g.lerp(Color(0.62, 0.22, 0.14), 0.25 * rng.randf() * (1.0 - lush))
			cols.append(Color(g.r, g.g, g.b, rng.randf()))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = kind == 1  # Preserve the petal mask on Compatibility.
		mm.mesh = tuft if kind == 0 else flower
		mm.instance_count = xfs.size()
		for i: int in xfs.size():
			mm.set_instance_transform(i, xfs[i])
			if mm.use_colors:
				mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, cols[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Plants_meadow" if kind == 0 else "Plants_flowers"
		mmi.multimesh = mm
		mmi.material_override = gmat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 110.0
		root.add_child(mmi)
	# Red-leaf thickets (zone high) and lichen beds (zone very low): the planet's own models.
	var defs: Array = kit.look.get("plants", [])
	for d: Dictionary in defs:
		var id: String = str(d["id"])
		var mesh: Mesh = AnvilEnv.tinted_mesh(id, AnvilEnv.col(d.get("tint"), Color.WHITE), 500)
		if mesh == null:
			continue
		var lichen: bool = id in ["moss_01", "shrub_01"]
		var want2: int = int(160 * restoration)
		var mm2 := MultiMesh.new()
		mm2.transform_format = MultiMesh.TRANSFORM_3D
		mm2.mesh = mesh
		var xf2: Array[Transform3D] = []
		var sc: Array = d.get("scale", [1.0, 1.5])
		var tries2: int = 0
		while xf2.size() < want2 and tries2 < want2 * 10:
			tries2 += 1
			var a: float = rng.randf() * TAU
			var r: float = lerpf(keep_r, radius * 0.97, sqrt(rng.randf()))
			var x: float = cos(a) * r
			var z: float = sin(a) * r
			var zone: float = nz.get_noise_2d(x, z)
			if (lichen and zone > -0.42) or (not lichen and (zone < 0.14 or zone > 0.5)):
				continue
			if near_path.call(x, z, 1.3):
				continue
			var ground := surface.height(x, z)
			if not is_finite(ground):
				continue
			xf2.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(float(sc[0]), float(sc[1]))), Vector3(x, ground - 0.05, z)))
		mm2.instance_count = xf2.size()
		for i: int in xf2.size():
			mm2.set_instance_transform(i, xf2[i])
		var mmi2 := MultiMeshInstance3D.new()
		mmi2.name = "Plants_" + id
		mmi2.multimesh = mm2
		mmi2.visibility_range_end = 110.0
		mmi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi2)


## A gravel path ribbon (UV in metres) with a scatter of edging stones.
static func path_ribbon(kit: AnvilEnv, root: Node3D, pts: PackedVector3Array, width: float, seed_v: int) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dist: float = 0.0
	var stones := Batch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	for i: int in pts.size():
		var p: Vector3 = pts[i]
		var t: Vector3 = pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		t.y = 0.0
		t = t.normalized()
		var side := Vector3(-t.z, 0, t.x)
		if i > 0:
			dist += pts[i].distance_to(pts[i - 1])
		var hw: float = width * 0.5 * (1.0 + nz.get_noise_1d(dist * 4.0) * 0.25)
		st.set_uv(Vector2(-hw, dist))
		st.add_vertex(Vector3(p.x, 0.06, p.z) - side * hw)
		st.set_uv(Vector2(hw, dist))
		st.add_vertex(Vector3(p.x, 0.06, p.z) + side * hw)
		for sgn: float in [-1.0, 1.0]:
			if rng.randf() < 0.7:
				var q: Vector3 = p + side * sgn * (hw + rng.randf_range(0.0, 0.25)) + t * rng.randf_range(-0.8, 0.8)
				var g: float = rng.randf_range(0.12, 0.3)
				stones.add(AnvilProps.slag_mesh(seed_v + i * 2 + int(sgn)), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(g, g * 0.6, g)), q + Vector3(0, 0.02, 0)), kit.mat("kerb"))
	for i: int in pts.size() - 1:
		var a: int = i * 2
		for idx: int in [a, a + 2, a + 1, a + 1, a + 2, a + 3]:
			st.add_index(idx)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "GravelPath"
	mi.mesh = st.commit()
	mi.material_override = kit.mat("gravel")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	stones.flush(root)


## Junk everywhere (outside keep_r), rust/soot coated; restoration clears it piece by piece.
## Nothing lies about inside a quarry's wall or on its melt. Junk set into the wall stuck out of it here and
## there and looked as if it hung in the air. `off`: "at", "arc" (radians, open to +z), "from" and "to" (m from
## "at": the wall), "pool" (its half axes) and "pool_at".
static func _off_limits(off: Dictionary, p: Vector3) -> bool:
	if off.is_empty():
		return false
	var d: Vector3 = p - Vector3(off["at"])
	var r: float = Vector2(d.x, d.z).length()
	if r > float(off["from"]) and r < float(off["to"]) and absf(atan2(d.x, -d.z)) < float(off["arc"]) * 0.5:
		return true
	var e: Vector3 = p - Vector3(off["pool_at"])
	var half: Vector2 = off["pool"]
	return Vector2(e.x / half.x, e.z / half.y).length() < 1.0


static func trash(kit: AnvilEnv, root: Node3D, radius: float, keep_r: float, count: int, restoration: float, seed_v: int, y0: float = 0.0, prefix: String = "Trash_") -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var coat := ShaderMaterial.new()
	coat.shader = preload("res://planet/planets/anvil/anvil_coat.gdshader")
	coat.set_shader_parameter("dust", Color(0.5, 0.18, 0.08))
	coat.set_shader_parameter("top_amt", 0.8)
	coat.set_shader_parameter("film", 0.55)
	var left: float = 1.0 - clampf(restoration * 1.1, 0.0, 1.0)
	var per: int = int(float(count) / TRASH.size())
	var yard: Vector3 = root.get_meta("yard_centre", Vector3.INF)
	var clear: Rect2 = root.get_meta("keep_clear", Rect2())
	var off: Dictionary = root.get_meta("no_trash", {})
	for id: String in TRASH:
		if not AssetLib.has_model(id):
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = AssetLib.model_mesh_lite(id, 420)
		mm.instance_count = per
		var aabb: AABB = mm.mesh.get_aabb()
		var used: int = 0
		for i: int in per:
			# Clumped: most junk lies in drifts, some scattered.
			var a: float = rng.randf() * TAU
			var r: float = lerpf(keep_r, radius * 0.95, pow(rng.randf(), 0.8))
			var p := Vector3(cos(a) * r, 0, sin(a) * r)
			var tilt := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 1.4)) if rng.randf() < 0.55 else Basis()
			var bs: Basis = Basis(Vector3.UP, rng.randf() * TAU) * tilt * Basis.from_scale(Vector3.ONE * rng.randf_range(1.1, 1.8))
			if (yard.is_finite() and p.distance_to(yard) < 14.0) or _in_clear(clear, p, 1.0) or _off_limits(off, p):
				continue
			p.y = -aabb.position.y * 0.6 - 0.05 + y0
			mm.set_instance_transform(used, Transform3D(bs, p))
			used += 1
		mm.visible_instance_count = int(used * left)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = prefix + id
		mmi.multimesh = mm
		mmi.material_overlay = coat
		mmi.visibility_range_end = 140.0
		root.add_child(mmi)
	# Scrap mounds: lumpy heaps of slag and rusted scrap.
	var b := Batch.new()
	var n_m: int = int(22 * left + 0.5)
	for k: int in n_m:
		var a: float = rng.randf() * TAU
		var r: float = rng.randf_range(keep_r + 4.0, radius * 0.85)
		var w: float = rng.randf_range(2.0, 5.0)
		var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(w, w * rng.randf_range(0.35, 0.6), w * 0.8)), Vector3(cos(a) * r, -0.15, sin(a) * r))
		if (not yard.is_finite() or xf.origin.distance_to(yard) >= 12.0 + w) and not _in_clear(clear, xf.origin, w) and not _off_limits(off, xf.origin):
			b.add(AnvilProps.slag_mesh(seed_v + k), xf, kit.mat("rust_heap") if k % 2 == 0 else kit.mat("ore"))
	b.flush(root)


## A molten channel along a polyline (local points, y ignored): ribbon with UV.x = metres along,
## UV.y across, set a little into the ground, lined with slag banks.
static func lava_channel(kit: AnvilEnv, root: Node3D, pts: PackedVector3Array, width: float, lava: Material, seed_v: int) -> void:
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dist: float = 0.0
	var banks := Batch.new()
	for i: int in pts.size():
		var p: Vector3 = pts[i]
		var t: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)])
		t.y = 0.0
		t = t.normalized()
		var side := Vector3(-t.z, 0, t.x)
		if i > 0:
			dist += pts[i].distance_to(pts[i - 1])
		var hw: float = width * 0.5 * (1.0 + nz.get_noise_1d(dist * 3.0) * 0.3)
		st.set_uv(Vector2(dist, 0.0))
		st.add_vertex(Vector3(p.x, 0.12, p.z) - side * hw)
		st.set_uv(Vector2(dist, 1.0))
		st.add_vertex(Vector3(p.x, 0.12, p.z) + side * hw)
		if i % 2 == 0:
			for sgn: float in [-1.0, 1.0]:
				var q: Vector3 = p + side * sgn * (hw + 0.6)
				var w: float = 1.1 + absf(nz.get_noise_1d(dist * 5.0 + sgn * 40.0)) * 1.6
				banks.add(AnvilProps.slag_mesh(seed_v + i * 2 + int(sgn)), Transform3D(Basis(Vector3.UP, dist) * Basis.from_scale(Vector3(w, w * 0.32, w * 0.8)), Vector3(q.x, -0.1, q.z)), kit.slag_mat)
	for i: int in pts.size() - 1:
		var a: int = i * 2
		for idx: int in [a, a + 2, a + 1, a + 1, a + 2, a + 3]:
			st.add_index(idx)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "LavaChannel"
	mi.set_meta("line", pts)  # for AnvilHeat
	mi.set_meta("width", width)
	mi.mesh = st.commit()
	mi.material_override = lava
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("anvil_hot")  # animals keep off it (fauna/planets/anvil_life.gd)
	root.add_child(mi)
	banks.flush(root)


## A noisy-edged pool disc; UV.x in metres, UV.y across (hot in the middle).
static func lava_pool_mesh(rx: float, rz: float, seed_v: int) -> ArrayMesh:
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = 48
	st.set_uv(Vector2(0.0, 0.5))
	st.add_vertex(Vector3.ZERO)
	for k: int in n + 1:
		var a: float = TAU * float(k % n) / n
		var e: float = 1.0 + nz.get_noise_1d(a * 25.0) * 0.18
		var v := Vector3(cos(a) * rx * e, 0.0, sin(a) * rz * e)
		st.set_uv(Vector2(v.x, 0.5 + v.z / (rz * 2.6)))
		st.add_vertex(v)
	for k: int in n:
		for idx: int in [0, k + 1, k + 2]:
			st.add_index(idx)
	st.generate_normals()
	return st.commit()


## The yard's own ground, pushed up round a pool: from under the melt over an uneven lip and down again,
## in the ground's own material, so there is no edge where the two meet, open towards `inlet`, where a run comes in. Without it the melt ended in a line, like a sheet laid on the yard.
static func lava_bank_mesh(rx: float, rz: float, seed_v: int, inlet := Vector3.ZERO) -> ArrayMesh:
	var edge := FastNoiseLite.new()  # as lava_pool_mesh
	edge.seed = seed_v
	var nz := FastNoiseLite.new()
	nz.seed = seed_v + 7
	nz.frequency = 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N: int = 96
	const R: int = 6
	for k: int in N:
		var a: float = TAU * float(k) / N
		# The pool's own edge, whose corners are 48.
		var f: float = float(k % 2) * 0.5
		var a0: float = TAU * float(k / 2) / 48.0
		var a1: float = TAU * float((k / 2 + 1) % 48) / 48.0
		var e0: float = 1.0 + edge.get_noise_1d(a0 * 25.0) * 0.18
		var e1: float = 1.0 + edge.get_noise_1d(a1 * 25.0) * 0.18
		var rim := Vector3(cos(a0) * rx * e0, 0.0, sin(a0) * rz * e0).lerp(Vector3(cos(a1) * rx * e1, 0.0, sin(a1) * rz * e1), f)
		var out := Vector3(cos(a), 0.0, sin(a))
		var wide: float = 1.5 + nz.get_noise_2d(rim.x, rim.z) * 1.1
		var high: float = 0.16 + absf(nz.get_noise_2d(rim.x + 40.0, rim.z)) * 0.4
		if inlet != Vector3.ZERO:
			high *= smoothstep(0.35, 0.7, out.angle_to(inlet))
			if high < 0.12:
				high = -0.3
		var inner: float = 0.45 + nz.get_noise_2d(rim.x * 2.0, rim.z * 2.0 + 90.0) * 0.6
		for row: Array in [[-inner - 0.25, -0.12], [-inner * 0.6, high * 0.55], [0.15, high], [wide * 0.4, high * 0.6], [wide * 0.8, high * 0.2], [wide * 1.7, -0.25]]:
			var p: Vector3 = rim + out * float(row[0])
			var bump: float = nz.get_noise_2d(p.x * 3.0, p.z * 3.0 + 20.0) * 0.16 if float(row[1]) > 0.0 else 0.0
			st.add_vertex(p + Vector3(0.0, float(row[1]) + bump, 0.0))
	for k: int in N:
		for i: int in R - 1:
			var a: int = k * R + i
			var b: int = ((k + 1) % N) * R + i
			for idx: int in [a, a + 1, b, a + 1, b + 1, b]:
				st.add_index(idx)
	st.generate_normals()
	return st.commit()


static func lava_bank(kit: AnvilEnv, pool: MeshInstance3D, rx: float, rz: float, seed_v: int, inlet := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Bank"
	mi.mesh = lava_bank_mesh(rx, rz, seed_v, inlet)
	mi.material_override = kit.terrain_mat
	pool.add_child(mi)


static func lava_material(heat: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://planet/planets/anvil/anvil_lava.gdshader")
	m.set_shader_parameter("heat", heat)
	return m


# --- Sites (built from the art kit: AnvilKit + KitBuilding) ------------------------------------

static func _b(stage: int, seed_v: int, palette: Dictionary) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_v, palette, AnvilKit.kit_state(stage))


static func _kit_patch(root: Node3D, size: Vector2, stage: int, seed_v: int, pos: Vector3, yaw_deg: float = 0.0) -> void:
	var gp: Node3D = KitMesh.ground_patch(size, AnvilKit.kit_state(stage), seed_v)
	gp.position = pos + Vector3(0, 0.02, 0)
	gp.rotation_degrees.y = yaw_deg
	root.add_child(gp)


## A kit wind turbine (scaled up to Anvil size) with its spinning rotor.
static func turbine(root: Node3D, stage: int, base: Vector3, scl: float, k: int) -> void:
	var st: String = AnvilKit.kit_state(stage)
	var b := _b(stage, 70 + k, AnvilKit.HABITAT)
	var t := Transform3D(Basis(Vector3.UP, k * 0.9).scaled(Vector3.ONE * scl), base)
	KitProps.wind_turbine(b, t, 14.0, st)
	AnvilKit.node(b, root, "Turbine%d" % k, stage >= 2)
	var rot := AnvilRotor.new()
	rot.name = "TurbineRotor%d" % k
	rot.speed = 0.6 + 0.1 * (k % 3)
	rot.transform = Transform3D(t.basis, t * KitProps.turbine_hub(14.0))
	var mi := MeshInstance3D.new()
	mi.mesh = KitProps.turbine_rotor(st, 6.0, AnvilKit.HABITAT)
	KitMat.apply(mi, st, stage >= 2)
	rot.add_child(mi)
	root.add_child(rot)


## Lived-in clutter: crate stacks, barrels (some tipped), a lamp post, debris when broken.
static func _clutter(b: KitMesh.Builder, spots: Array, lamp_at: Array) -> void:
	var st: String = b.state
	for k: int in spots.size():
		var p: Vector3 = spots[k]
		var yaw: float = b.rng.randf_range(0, 360)
		match k % 3:
			0:
				KitProps.crate_stack(b, AnvilKit.x(p, Vector3(0, yaw, 0)), 3 + k % 3, st)
			1:
				for q: int in 3:
					KitProps.barrel(b, AnvilKit.x(p + Vector3(q * 0.75, 0, b.rng.randf_range(-0.3, 0.3)), Vector3(0, yaw, 0)), "paint:barrel", st == "broken" and q == 1)
			_:
				if st == "broken":
					KitProps.debris(b, AnvilKit.x(p), 3.0, 10)
				else:
					KitProps.crate(b, AnvilKit.x(p, Vector3(0, yaw, 0)))
	for lp: Vector3 in lamp_at:
		KitProps.lamp_post(b, AnvilKit.x(lp), 5.5, st)


static func _foundry_yard(kit: AnvilEnv, root: Node3D, stage: int, restoration: float) -> void:
	for step: Callable in _foundry_yard_steps(kit, root, stage, restoration):
		step.call()


## The overhead service ends on a braced crossarm beside the casting hall.
## Keep both cable ends attached even when the roof is missing panels.
static func _foundry_power(b: KitMesh.Builder) -> void:
	var mast := Vector3(-12.5, 0, -23)
	var rail := mast + Vector3.UP * 12.6
	b.box("concrete", Vector3(1.55, 1.2, 1.55), AnvilKit.x(mast + Vector3.UP * 0.55), 0.09)
	b.box("paint:accent", Vector3(4.8, 0.28, 0.42), AnvilKit.x(rail), 0.035)
	for side: float in [-1.0, 1.0]:
		var leg := Vector3.RIGHT * side * 0.42
		b.rod("dark_steel", mast + leg, rail + leg, 0.15, 8)
		b.rod("steel", rail + leg - Vector3.UP * 1.8, rail + leg * 5.0, 0.08, 6)
		for k: int in 6:
			var joint := mast + Vector3.UP * (1.1 + 1.9 * k)
			b.rod("steel", joint + leg, joint - leg + Vector3.UP * 1.9, 0.045, 5)
	for k: int in 3:
		var pin := rail + Vector3.RIGHT * ((k - 1) * 1.9)
		var anchor := Vector3(-22.1, 14.0 + k * 1.3, -38.6)
		var tip := pin + Vector3.UP * 0.9
		b.rod("steel", pin, tip, 0.085, 8)
		for ring: int in 3:
			var center := pin + Vector3.UP * (0.25 + ring * 0.22)
			b.cyl("paint:main", 0.19, 0.11, AnvilKit.x(center), 0.015, 10)
		KitProps.cable(b, Transform3D.IDENTITY, anchor, tip, 1.4 + k * 0.4, 0.06)


## [orbE] The foundry yard as steps, so the globe's loading screen can yield between them
## (build_async). Same pieces in the same order as before; build() runs them back to back.
static func _foundry_yard_steps(kit: AnvilEnv, root: Node3D, stage: int, restoration: float) -> Array[Callable]:
	var r: float = eff(stage, restoration)
	var pw: bool = stage >= 2
	var steps: Array[Callable] = []
	root.set_meta("keep_clear", Museum.ground("anvil"))  # built later: no slag or trash on its floor
	steps.append(func() -> void:
		ground_patch(kit, root, 48.0, 101)
		_kit_patch(root, Vector2(26, 22), stage, 5, Vector3(0, 0, -2)))
	# Kit buildings: the casting hall, an office module, a machine house and a tank farm.
	steps.append(func() -> void: AnvilKit.building(root, "hangar", stage, 11, AnvilKit.FOUNDRY, Vector3(-2, 0, -29), 0.0, 1.6))
	steps.append(func() -> void: AnvilKit.building(root, "module_medium", stage, 12, AnvilKit.HABITAT, Vector3(-27, 0, 4), 70.0, 1.2))
	steps.append(func() -> void: AnvilKit.building(root, "machine_housing", stage, 13, AnvilKit.FOUNDRY, Vector3(25, 0, -12), -80.0, 1.3))
	steps.append(func() -> void: AnvilKit.building(root, "tank_farm", stage, 14, AnvilKit.FOUNDRY, Vector3(27, 0, 16), -120.0, 1.15))
	steps.append(func() -> void:
		var b := _b(stage, 15, AnvilKit.FOUNDRY)
		AnvilKit.stack(b, AnvilKit.x(Vector3(-24, 0, -40)), 40.0, 3.0, 1)
		AnvilKit.stack(b, AnvilKit.x(Vector3(20, 0, -42)), 33.0, 2.6, 4)
		AnvilKit.truss(b, Vector3(10, 0, -22), Vector3(30, 0, 2), 8.0)
		var hop := PackedVector3Array([Vector3(0.6, 0, 1), Vector3(2.4, 3.0, 0), Vector3(2.6, 3.1, 1), Vector3(2.6, 3.4, 1), Vector3(0.6, 3.4, 0)])
		b.add("paint:main", KitMesh.lathe(hop, 16), AnvilKit.x(Vector3(31, 6.0, 4)))
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				b.rod("paint:accent", Vector3(31 + sx * 1.8, 0.2, 4 + sz * 1.8), Vector3(31 + sx * 1.3, 6.2, 4 + sz * 1.3), 0.14, 6)
		AnvilKit.track(b, Vector3(-30, 0, 26), Vector3(6, 0, 31))
		for k: int in 3:
			var tp: Vector3 = Vector3(-30, 0, 26).lerp(Vector3(6, 0, 31), 0.2 + 0.28 * k)
			AnvilKit.ore_cart(b, Transform3D(Basis(Vector3.UP, atan2(36.0, 5.0) + PI * 0.5), tp + Vector3(0, 0.3, 0)), stage == 1 and k == 1)
		_foundry_power(b)
		_clutter(b, [Vector3(-8, 0, 12), Vector3(9, 0, 11), Vector3(-15, 0, -12), Vector3(15, 0, -6), Vector3(-6, 0, 20), Vector3(18, 0, 22)], [Vector3(-13.5, 0, 8.5), Vector3(13.5, 0, 8.5)])
		AnvilKit.node(b, root, "Foundry", pw))
	steps.append(func() -> void:
		if stage >= 3:
			AnvilKit.building(root, "dome", stage, 61, AnvilKit.HABITAT, Vector3(-28, 0, 28), 40.0, 1.08)
		var hb := _b(stage, 16, AnvilKit.LEDGER)
		AnvilKit.hauler(hb, Transform3D(Basis(Vector3.UP, 2.1), Vector3(32, 0, 30)))
		AnvilKit.node(hb, root, "Hauler", pw)
		if stage < 4:  # carted off for the greenhouse, which stands where it lay
			# Clear of the office: in a gap between the two the camera had no room behind Lumi.
			var sb := Batch.new()
			sb.add(AnvilProps.slag_mesh(21), Transform3D(Basis(Vector3.UP, 1.2) * Basis.from_scale(Vector3(7.0, 4.4, 6.2)), Vector3(-36.5, -0.2, 16)), kit.slag_mat)
			sb.flush(root))
	steps.append(func() -> void:
		if stage >= 4:
			AnvilKit.building(root, "greenhouse", stage, 66, AnvilKit.HABITAT, Vector3(-38, 0, 14), 75.0, 1.0)
		if stage >= 2:
			turbine(root, stage, Vector3(40, 0, -26), 1.7, 0)
		if stage >= 4:
			turbine(root, stage, Vector3(-42, 0, -10), 1.9, 1))
	steps.append(func() -> void: edge_ring(kit, root, 46.0, r, 1501))
	steps.append(func() -> void: trash(kit, root, 46.0, 13.0, 700, r, 501))
	steps.append(func() -> void: ground_cover(kit, root, 46.0, 13.0, r, 601))
	return steps


## The original touchdown and work area were inside the closed octagonal
## plinth. Surface queries from the inside cannot see its back faces.
static func inside_tower_base(local: Vector3) -> bool:
	var edge: float = 7.0 * 1.5 * cos(PI / 8.0)
	var x: float = absf(local.x)
	var z: float = absf(local.z)
	return local.y < 2.95 and maxf(x, z) < edge and (x + z) < edge * sqrt(2.0)


## The authored frame also locates the standard yard anchors, parked
## hull, lights and the destination while this site is streamed out.
static func _landing_pad(root: Node3D, b: KitMesh.Builder, site_id: String) -> void:
	var definition: Dictionary = SiteBuilders.find("anvil", site_id)
	var yard: Transform3D = SitePrefab.yard_for(definition)
	root.set_meta("yard_centre", yard.origin)
	var pad: Transform3D = yard.translated_local(SitePrefab.default_pad(float(definition.get("clear_core_m", 12.0))))
	b.box("concrete", Vector3(8.6, 0.2, 8.6), pad.translated_local(Vector3.DOWN * 0.1), 0.05)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			b.box("hazard", Vector3(1.6, 0.012, 0.2), pad.translated_local(Vector3(x * 3, 0.006, z * 3.7)), 0)
			b.box("hazard", Vector3(0.2, 0.012, 1.4), pad.translated_local(Vector3(x * 3.7, 0.006, z * 2.9)), 0)


static func _foundry_tower(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, base: bool = false) -> void:
	var r: float = eff(stage, restoration)
	var pw: bool = stage >= 2
	var b := _b(stage, 21, AnvilKit.FOUNDRY)
	_landing_pad(root, b, "foundry_tower")
	# [anvil-old] Wake the tower from open ground off its plinth's south-east side, beside the landing
	# (the old spot was inside the plinth's concrete).
	root.set_meta("landmark", {"pos": Vector3(12.5, 0, 6.5), "top": Vector3(0, 122, 0)})
	ground_patch(kit, root, 42.0, 202)
	_kit_patch(root, Vector2(28, 28), stage, 9, Vector3.ZERO, 20.0)
	if base:  # [anvil-old] the player's yard is paved like every other base's, up to the landing pad
		_kit_patch(root, Vector2(15, 22), stage, 10, Vector3(29.0, 0, -2.0))
	AnvilKit.stack(b, AnvilKit.x(Vector3.ZERO), 118.0, 7.0, 3)
	# Buttresses: four lattice legs braced to the first gallery, on concrete feet.
	for k: int in 4:
		var a: float = TAU * k / 4.0 + PI * 0.25  # [anvil-old] square to the yard: one foot stood 0.4 m inside its clear core
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		var foot: Vector3 = d * 21.0
		var top: Vector3 = d * 7.8 + Vector3(0, 42.0, 0)
		for sgn: float in [-1.0, 1.0]:
			b.rod("paint:accent", foot + side * 2.0 * sgn + Vector3(0, 1.0, 0), top + side * 0.9 * sgn, 0.42, 8)
		for j: int in 7:
			var t0: float = float(j) / 7.0
			var t1: float = float(j + 1) / 7.0
			b.rod("paint:main", foot.lerp(top, t0) + side * lerpf(2.0, 0.9, t0) + Vector3(0, 1.0, 0), foot.lerp(top, t1) - side * lerpf(2.0, 0.9, t1) + Vector3(0, 1.0, 0), 0.16, 6)
		b.box("concrete", Vector3(5.5, 1.6, 4.0), AnvilKit.x(foot + Vector3(0, 0.8, 0), Vector3(0, rad_to_deg(-a), 0)), 0.25)
		b.decal("chevrons", Vector2(2.2, 0.8), AnvilKit.x(foot + d * 2.76 + Vector3(0, 0.9, 0), Vector3(0, rad_to_deg(atan2(d.x, d.z)), 0)))
	# Pipes snaking out of the plinth into the ground.
	for k: int in 4:
		var a2: float = 1.03 + k * 0.34
		KitProps.pipe_run(b, Transform3D.IDENTITY, PackedVector3Array([Vector3(cos(a2) * 10.5, 2.2, sin(a2) * 10.5), Vector3(cos(a2) * 18.0, 2.2, sin(a2) * 18.0), Vector3(cos(a2) * 22.0, 0.3, sin(a2) * 22.0)]), 0.45, "paint:pipe")
	if stage == 1:
		b.add("paint:main", KitMesh.bevel_cylinder(3.6, 18.0, 0.3, 28), Transform3D(Basis(Vector3.UP, 2.2) * Basis(Vector3.FORWARD, PI * 0.5 + 0.06), Vector3(-26, 3.4, 18)))
		KitProps.debris(b, AnvilKit.x(Vector3(-20, 0, 22)), 6.0, 18)
	_clutter(b, [Vector3(-3, 0, 25), Vector3(-22, 0, 4), Vector3(6, 0, -20), Vector3(-20, 0, -3)], [Vector3(11, 0, 10), Vector3(-11, 0, -10)])
	AnvilHubs.node(b, root, "Tower", pw)
	AnvilKit.building(root, "module_medium", stage, 22, AnvilKit.HABITAT, Vector3(24, 0, 16), -40.0, 1.15)
	AnvilKit.building(root, "machine_housing", stage, 23, AnvilKit.FOUNDRY, Vector3(-27, 0, -15), 120.0, 1.2)
	var sb := Batch.new()
	for k: int in 3:
		var a3: float = 3.6 + k * 0.9
		sb.add(AnvilProps.slag_mesh(30 + k), Transform3D(Basis(Vector3.UP, a3) * Basis.from_scale(Vector3(8.0, 4.0 + k, 6.5)), Vector3(cos(a3) * 30.0, -0.2, sin(a3) * 30.0)), kit.slag_mat)
	sb.flush(root)
	if stage >= 3:
		AnvilKit.building(root, "dome", stage, 62, AnvilKit.HABITAT, Vector3(29, 0, -23), 80.0, 1.00)
	if stage >= 4:
		turbine(root, stage, Vector3(-34, 0, 22), 1.7, 2)
	edge_ring(kit, root, 40.0, r, 1503)
	trash(kit, root, 40.0, 15.0, 650, r, 503)
	ground_cover(kit, root, 40.0, 15.0, r, 603)


## [anvil-old] What makes The Pour the last and greatest furnace: three domed hot-blast stoves on an
## arc behind it, their great pipe round to the bustle main, the charging bridge up to its throat
## with two skips on it, a lit gallery round its crown. All of it stands behind the furnace; the
## furnace, tap, channel, pool, ladle crane and chimney (which the finish moment films) are where
## they always were. f = the furnace's foot.
static func _forge_works(b: KitMesh.Builder, f: Vector3) -> void:
	var st: String = b.state
	var broken: bool = st == "broken"
	var shell: String = "rusty" if broken else "paint:main"
	var stoves: Array[Vector3] = [Vector3(-24, 0, -23), Vector3(-18, 0, -32.5), Vector3(-7, 0, -37)]
	var main_pts := PackedVector3Array()
	for k: int in stoves.size():
		var c: Vector3 = stoves[k]
		var h: float = 21.0 + k * 2.5
		var r: float = 3.6
		var t: Transform3D = AnvilKit.x(c)
		b.add("concrete", KitMesh.bevel_cylinder(r + 0.9, 1.2, 0.15, 12), t)
		var p := PackedVector3Array([Vector3(r, 1.0, 1), Vector3(r, h, 0)])
		if broken and k == 1:  # its dome has fallen in
			p.append_array(PackedVector3Array([Vector3(r, h + 0.1, 1), Vector3(r - 0.3, h + 0.1, 1), Vector3(r - 0.3, h - 5.0, 0), Vector3(0, h - 5.0, 0)]))
			b.add(shell, KitMesh.lathe(p, 28), t)
		else:
			b.add(shell, KitMesh.lathe(p, 28), t)
			var dome := PackedVector3Array([Vector3(r + 0.35, h - 0.3, 1), Vector3(r + 0.35, h + 0.2, 1)])
			for q: int in 6:
				var qa: float = PI * 0.5 * (q + 1) / 6.0
				dome.append(Vector3(cos(qa) * (r + 0.2), h + 0.2 + sin(qa) * 2.9, 0))
			b.add("rusty" if broken else "paint:#b9743c", KitMesh.lathe(dome, 28), t)
			b.add("dark_steel", KitMesh.bevel_cylinder(0.5, 1.4, 0.05, 10), t * AnvilKit.x(Vector3(0, h + 2.9, 0)))
		for q2: int in 4:
			b.add("paint:accent", KitMesh.bevel_cylinder(r + 0.14, 0.7, 0.08, 28), t * AnvilKit.x(Vector3(0, 2.6 + q2 * (h - 4.6) / 3.0, 0)))
		b.add("dark_steel", KitMesh.bevel_cylinder(r + 1.3, 0.22, 0.05, 24), t * AnvilKit.x(Vector3(0, h - 3.4, 0)))
		for q3: int in 12:
			if broken and q3 % 3 == 0:
				continue
			var a0: float = TAU * q3 / 12.0
			var a1: float = TAU * (q3 + 1) / 12.0
			KitProps.railing(b, t, Vector3(cos(a0) * (r + 1.2), h - 3.2, sin(a0) * (r + 1.2)), Vector3(cos(a1) * (r + 1.2), h - 3.2, sin(a1) * (r + 1.2)), 1.0, "paint:rail", st)
		b.add("trim:warm", KitMesh.bevel_cylinder(r + 0.08, 0.14, 0.03, 28), t * AnvilKit.x(Vector3(0, h - 2.2, 0)))
		var d: Vector3 = Vector3(f.x - c.x, 0, f.z - c.z).normalized()
		main_pts.append(c + d * 6.2 + Vector3(0, 9.0, 0))
		if not (broken and k == 1):
			b.rod("paint:pipe", c + d * (r - 0.2) + Vector3(0, 9.0, 0), c + d * 6.2 + Vector3(0, 9.0, 0), 0.8, 12)
		b.rod("dark_steel", c + d * 6.2 + Vector3(0, 0.2, 0), c + d * 6.2 + Vector3(0, 8.4, 0), 0.24, 8)
		if st == "restored":
			b.add("planting", KitMesh.lathe(PackedVector3Array([Vector3(r + 0.05, 3.6, 1), Vector3(r + 0.4, 4.0, 0), Vector3(r + 0.4, 8.0, 0), Vector3(r + 0.05, 8.4, 1)]), 28), t)
	# The hot-blast main past all three, then down onto the bustle ring.
	var into: Vector3 = f + Vector3(2.0, 6.2, -9.0)
	b.tube("paint:pipe", PackedVector3Array([main_pts[0], main_pts[1], main_pts[2], into + Vector3(0, 2.8, -1.5), into]), 1.0, 14, 2.4)
	# A lit gallery round the crown, on brackets.
	var gy: float = 13.0
	b.add("dark_steel", AnvilHubs.ring(4.7, 6.7, gy - 0.2, gy, 32), AnvilKit.x(f))
	b.add("hazard", AnvilHubs.ring(6.7, 6.76, gy - 0.24, gy + 0.04, 32), AnvilKit.x(f))
	for q4: int in 16:
		var b0: float = TAU * q4 / 16.0
		var b1: float = TAU * (q4 + 1) / 16.0
		if not (broken and q4 % 4 == 1):
			KitProps.railing(b, AnvilKit.x(f), Vector3(cos(b0) * 6.6, gy, sin(b0) * 6.6), Vector3(cos(b1) * 6.6, gy, sin(b1) * 6.6), 1.0, "paint:rail", st)
		if q4 % 2 == 0:
			b.rod("paint:accent", f + Vector3(cos(b0) * 6.3, gy - 2.6, sin(b0) * 6.3), f + Vector3(cos(b0) * 6.5, gy - 0.2, sin(b0) * 6.5), 0.12, 6)
	b.add("trim:warm", AnvilHubs.ring(6.2, 6.34, gy - 0.36, gy - 0.24, 32), AnvilKit.x(f))
	# The charging bridge: a lattice incline from the stock yard up to the throat, two skips on it.
	var foot := Vector3(23.0, 1.0, -39.0)
	var head: Vector3 = f + Vector3(3.6, 17.6, -2.6)
	var run: Vector3 = head - foot
	var bs := Basis.looking_at(run.normalized(), Vector3.UP)
	var n: int = 11
	for sx: float in [-1.5, 1.5]:
		var o: Vector3 = bs.x * sx
		b.rod("paint:accent", foot + o, head + o, 0.22, 8)
		b.rod("paint:accent", foot + o + bs.y * 2.2, head + o + bs.y * 2.2, 0.18, 8)
		for q5: int in n:
			var p0: Vector3 = foot + o + run * (float(q5) / n)
			var p1: Vector3 = foot + o + run * (float(q5 + 1) / n)
			b.rod("dark_steel", p0, p1 + bs.y * 2.2, 0.09, 5)
			b.rod("dark_steel", p1, p1 + bs.y * 2.2, 0.09, 5)
	b.box("dark_steel", Vector3(3.0, 0.2, run.length()), Transform3D(bs, foot + run * 0.5 + bs.y * 0.1), 0.03)
	for q6: int in 3:
		var at: Vector3 = foot + run * (0.28 + 0.26 * q6)
		for sx2: float in [-1.0, 1.0]:
			b.rod("paint:main", Vector3(at.x, 0.4, at.z) + bs.x * sx2 * 3.0, at + bs.x * sx2 * 1.5, 0.28, 8)
			b.box("concrete", Vector3(1.6, 0.9, 1.6), AnvilKit.x(Vector3(at.x, 0.45, at.z) + bs.x * sx2 * 3.0), 0.1)
		b.rod("paint:main", Vector3(at.x, at.y * 0.5, at.z) - bs.x * 2.2, Vector3(at.x, at.y * 0.5, at.z) + bs.x * 2.2, 0.14, 6)
	for q7: int in 2:
		var sk: Vector3 = foot + run * ([0.16, 0.7][q7] if not broken else [0.05, 0.36][q7]) + bs.y * 1.2
		b.box("paint:accent" if not broken else "rusty", Vector3(2.2, 1.7, 3.0), Transform3D(bs, sk), 0.12)
		b.box("rusty", Vector3(1.9, 0.5, 2.6), Transform3D(bs, sk + bs.y * 0.8), 0.15)
	if st != "broken":
		for sx3: float in [-1.0, 1.0]:
			b.add("trim:warm", KitMesh.bevel_box(Vector3(0.1, 0.1, run.length() - 1.0), 0.02), Transform3D(bs, foot + run * 0.5 + bs.x * sx3 * 1.74 + bs.y * 0.1))


static func _lava_forge(kit: AnvilEnv, root: Node3D, stage: int, restoration: float, base: bool = false) -> void:
	var r: float = eff(stage, restoration)
	var pw: bool = stage >= 2
	var b := _b(stage, 31, AnvilKit.FOUNDRY)
	_landing_pad(root, b, "lava_forge")
	# The dry side of the tap, outside the lava channel.
	root.set_meta("landmark", {"pos": Vector3(-11.0, 0, -7.0), "top": Vector3(-6, 20, -18)})
	ground_patch(kit, root, 46.0, 303)
	var heat: float = 1.0 - 0.9 * smoothstep(0.1, 0.85, r)
	var lava: ShaderMaterial = lava_material(heat)
	var f := Vector3(-6, 0, -18)
	_kit_patch(root, Vector2(24, 12), stage, 13, f + Vector3(0, 0, 14))
	if base:  # [anvil-old] the player's yard is paved like every other base's (the finish moment keeps bare ground)
		_kit_patch(root, Vector2(21, 15), stage, 14, Vector3(-7.0, 0, 19.2))
	AnvilKit.furnace(b, AnvilKit.x(f))
	# The pour: a channel winding out to a cooling pool, a ladle crane straddling it.
	var pts := PackedVector3Array()
	for k: int in 34:
		var t: float = float(k) / 33.0
		pts.append(f + Vector3(sin(t * 4.2) * 6.0 + t * 26.0, 0, 9.5 + t * 34.0))
	lava_channel(kit, root, pts, 2.6, lava, 7)
	var pool_c: Vector3 = pts[pts.size() - 1] + Vector3(3, 0, 4)
	var pool := MeshInstance3D.new()
	pool.name = "LavaPool"
	pool.mesh = lava_pool_mesh(7.5, 6.0, 88)
	pool.position = pool_c + Vector3(0, 0.1, 0)
	pool.material_override = lava
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.set_meta("round", true)
	pool.add_to_group("anvil_hot")
	lava_bank(kit, pool, 7.5, 6.0, 88, Vector3(-3, 0, -4).normalized())
	root.add_child(pool)
	var sb := Batch.new()
	for k: int in 9:
		var a: float = TAU * k / 9.0
		sb.add(AnvilProps.slag_mesh(120 + k), Transform3D(Basis(Vector3.UP, a) * Basis.from_scale(Vector3(2.6, 1.2, 2.0)), pool_c + Vector3(cos(a) * 7.6, -0.2, sin(a) * 6.2)), kit.slag_mat)
	sb.flush(root)
	var cc: Vector3 = pts[14]
	AnvilKit.crane(b, Vector3(cc.x, 0, cc.z), 15.0, 12.0, 0.35, 1.2)  # [anvil-old] its yard leg stands 1.2 m in: it was inside the clear core
	_forge_works(b, f)
	_clutter(b, [Vector3(-20, 0, -2), Vector3(-21, 0, 9), Vector3(6, 0, -24), Vector3(-24, 0, -18)], [Vector3(-12, 0, 2), Vector3(4, 0, -6)])
	# An iron mouth round the tap hole: a cast ring on a backing plate, clamps, and a lip to pour over.
	var mouth := Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.0, 1.0, 0.72)), f + Vector3(0, 2.2, 7.2))
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(1.12, -0.5, 0.2), Vector3(1.75, -0.5, 0.4), Vector3(1.75, 0.3, 0.6), Vector3(1.6, 0.48, 0.6), Vector3(1.3, 0.48, 0.6), Vector3(1.12, 0.3, 0.3), Vector3(1.12, -0.5, 0.2)]), 28), mouth)
	for k: int in 10:
		var ba: float = TAU * k / 10.0
		b.add("steel", KitMesh.bolt(0.07, 0.07), mouth * Transform3D(Basis(), Vector3(cos(ba) * 1.45, 0.48, sin(ba) * 1.45)))
	for sx: float in [-1.0, 1.0]:
		b.box("dark_steel", Vector3(0.34, 2.9, 0.5), AnvilKit.x(f + Vector3(sx * 1.95, 2.1, 7.1)), 0.05)
		b.box("rusty", Vector3(0.7, 0.24, 0.3), AnvilKit.x(f + Vector3(sx * 1.7, 2.2, 7.6)), 0.04)
	b.box("dark_steel", Vector3(1.9, 0.22, 1.1), AnvilKit.x(f + Vector3(0, 1.22, 7.9), Vector3(14, 0, 0)), 0.05)
	AnvilHubs.node(b, root, "Forge", pw)
	# The tap hole: lava light, whatever the power state.
	var hm := MeshInstance3D.new()
	hm.name = "TapHole"
	hm.mesh = ProcMesh.sphere(1.3, 16, 8)
	hm.basis = Basis.from_scale(Vector3(1.0, 0.7, 0.5)) * Basis(Vector3.UP, PI * 0.5)  # its texture seam looks into the furnace
	hm.position = f + Vector3(0, 2.2, 7.3)
	hm.material_override = lava_material(heat)  # it was one flat glow, a pale green disc by day
	root.add_child(hm)
	AnvilKit.building(root, "machine_housing", stage, 32, AnvilKit.FOUNDRY, Vector3(16, 0, -26), -30.0, 1.2)
	AnvilKit.building(root, "tank_farm", stage, 33, AnvilKit.FOUNDRY, Vector3(-30, 0, -4), 80.0, 1.0)
	if stage >= 3:
		AnvilKit.building(root, "dome", stage, 63, AnvilKit.HABITAT, Vector3(-28, 0, 22), 120.0, 1.08)
	if stage >= 4:
		turbine(root, stage, Vector3(34, 0, -22), 1.6, 3)
	edge_ring(kit, root, 44.0, r, 1505)
	trash(kit, root, 44.0, 8.0, 650, r, 505)
	ground_cover(kit, root, 44.0, 10.0, r, 605)


## A beam from a to c with a bolted cleat at each end. In a ruin it may be gone, or hang from one end.
static func _tie(b: KitMesh.Builder, a: Vector3, c: Vector3, w: float, key: String, broken: bool, rng: RandomNumberGenerator) -> void:
	var fate: float = rng.randf() if broken else 1.0
	var drop: float = rng.randf_range(2.0, 4.5)
	if fate > 0.45:
		AnvilKit.i_beam(b, a, c, w, key)
	elif fate > 0.25:  # one end has let go
		var reach: float = a.distance_to(c) * 0.94
		var end: Vector3 = a + ((c - Vector3(0, drop, 0)) - a).normalized() * reach
		AnvilKit.i_beam(b, a, end, w, key)
	for at: Vector3 in [a, c]:
		AnvilKit.splice(b, at, Vector3.UP, (c - a).cross(Vector3.UP), Vector2(w * 1.5, w * 1.7), w * 0.62)


## What ties Old Smelt's frames together, on both long sides: eaves beams from column to column and
## crossed rods in every third bay. In the ruin about half of it is left, some hanging by one end.
static func _hall_steel(b: KitMesh.Builder, tops: Dictionary, broken: bool, key: String, rng: RandomNumberGenerator) -> void:
	for side: int in [-1, 1]:
		for k: int in 7:
			var a: Vector3 = tops.get(Vector2i(k, side), Vector3.INF)
			var c: Vector3 = tops.get(Vector2i(k + 1, side), Vector3.INF)
			if not a.is_finite() or not c.is_finite():
				continue
			_tie(b, a - Vector3(0, 0.45, 0), c - Vector3(0, 0.45, 0), 0.32, key, broken, rng)
			if k % 3 == 0:
				for pair: Array in [[a, c], [c, a]]:
					if not broken or rng.randf() < 0.6:
						b.rod("dark_steel", (pair[0] as Vector3) - Vector3(0, 11.0, 0), (pair[1] as Vector3) - Vector3(0, 0.9, 0), 0.035, 5)


## Old Smelt's hall: its middle, north of the yard's clear core.
const HALL_Z: float = -24.5


static func _ruined_smelter(kit: AnvilEnv, root: Node3D, stage: int, restoration: float) -> void:
	var r: float = eff(stage, restoration)
	var pw: bool = stage >= 2
	# [anvil-old] White ironwork: from the air Old Smelt is the pale frame with a garden on it.
	var pal: Dictionary = AnvilKit.FOUNDRY.duplicate()
	pal["main"] = "#cfd3cb"
	pal["accent"] = "#3f7d5c"
	pal["broken_main"] = "#6a5c50"
	pal["broken_accent"] = "#3b4a3e"
	var b := _b(stage, 41, pal)
	_landing_pad(root, b, "ruined_smelter")
	root.set_meta("landmark", {"pos": Vector3(12.2, 0, -8.6), "top": Vector3(0, 22, -24)})
	ground_patch(kit, root, 42.0, 404)
	_kit_patch(root, Vector2(24, 20), stage, 17, Vector3(0, 0, 0), -6.0)
	var broken: bool = stage == 1
	var restored: bool = stage >= 4
	var key: String = "rusty" if broken else "paint:main"
	var basis := Basis(Vector3.UP, -0.1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	AnvilHubs.floor_node(root, stage, 43, pal, "HallFloor", func(fb: KitMesh.Builder) -> void:
		fb.box("cinder", Vector3(39.0, 0.1, 22.0), Transform3D(basis, Vector3(0, 0, HALL_Z)), 0.02))
	# The Smelter Frame: the hall's columns and arched trusses, north of the yard. (It stood round the
	# yard's middle before: five columns were inside the ground the player builds on.) Standing,
	# leaning or snapped when ruined, half the trusses down.
	var hgt0: float = 13.0
	var rise: float = 6.0
	var bits := RandomNumberGenerator.new()  # the small steel has its own draws: the frame stands as it did
	bits.seed = 405
	var heads: Dictionary = {}  # Vector2i(row, side) -> top of a column that still stands
	var ridge: Array[Vector3] = []
	for k: int in 8:
		var tops: Array[Vector3] = []
		for side: float in [-1.0, 1.0]:
			var base: Vector3 = basis * Vector3(-17.5 + k * 5.0, 0, side * 10.0) + Vector3(0, 0, HALL_Z)
			var hgt: float = hgt0 if (not broken or rng.randf() > 0.3) else rng.randf_range(4.0, 8.0)
			var lean := Vector3(rng.randf_range(-1.4, 1.4), 0, rng.randf_range(-1.4, 1.4)) if (broken and rng.randf() < 0.4) else Vector3.ZERO
			AnvilKit.i_beam(b, base, base + lean + Vector3(0, hgt, 0), 0.75, key)
			b.box("concrete", Vector3(1.6, 0.7, 1.6), AnvilKit.x(base + Vector3(0, 0.35, 0)), 0.1)
			AnvilKit.column_foot(b, base + Vector3(0, 0.7, 0), KitMesh.look_y(base, lean + Vector3(0, hgt, 0)).basis, 0.75)
			if hgt > 10.0:
				heads[Vector2i(k, int(side))] = base + lean + Vector3(0, hgt, 0)
			else:
				AnvilKit.torn_end(b, base + lean + Vector3(0, hgt, 0), lean + Vector3(0, hgt, 0), 0.75, key, bits)
			tops.append(base + lean + Vector3(0, hgt, 0) if hgt > 10.0 else Vector3.INF)
			if restored:
				# Vines up every column, a warm lamp line at head height.
				AnvilKit.planting(b, Vector3(1.0, hgt0 * 0.72, 1.1), AnvilKit.x(base + Vector3(0, hgt0 * 0.38 + 0.6, 0)))
				b.add("trim:warm", KitMesh.bevel_box(Vector3(0.12, hgt0 * 0.8, 0.12), 0.03), AnvilKit.x(base + basis * Vector3(0.6, hgt0 * 0.5, 0.6 * -side)))
		# Arched truss: a curved top chord, a straight tie, webs. In the ruin only some still span.
		var span: bool = tops[0].is_finite() and tops[1].is_finite() and (not broken or k in [0, 2, 3, 6])
		if not span:
			if broken and tops[0].is_finite():
				AnvilKit.i_beam(b, tops[0], tops[0] + basis * Vector3(0.4, 1.8, 6.0), 0.5, key)  # snapped short
				AnvilKit.torn_end(b, tops[0] + basis * Vector3(0.4, 1.8, 6.0), basis * Vector3(0.4, 1.8, 6.0), 0.5, key, bits)
			continue
		var prev := Vector3.ZERO
		for q: int in 9:
			var u: float = q / 8.0
			var tie: Vector3 = tops[0].lerp(tops[1], u)
			var crown: Vector3 = tie + Vector3(0, 0.5 + sin(PI * u) * rise, 0)
			if q > 0:
				b.rod(key, prev, crown, 0.26, 6)
				if q < 8:
					b.rod(key, tie, crown, 0.1, 5)
			prev = crown
			if q == 4:
				ridge.append(crown)
		b.rod(key, tops[0], tops[1], 0.16, 6)
		# The arch stands on its columns: a short post, a knee brace and a bolted plate at each end.
		for e: int in 2:
			var head: Vector3 = tops[e]
			var inward: Vector3 = (tops[1 - e] - head).normalized()
			b.box(key, Vector3(0.7, 0.14, 0.95), Transform3D(basis, head), 0.02)
			b.rod(key, head, head + Vector3(0, 0.55, 0), 0.26, 8)
			b.add(key, KitMesh.pebble(1), Transform3D(Basis.from_scale(Vector3.ONE * 0.27), head + Vector3(0, 0.5, 0)))
			AnvilKit.i_beam(b, head - Vector3(0, 2.4, 0), head + inward * 2.4, 0.3, key)
			AnvilKit.splice(b, head + Vector3(0, 0.05, 0), Vector3.UP, basis * Vector3.RIGHT, Vector2(0.95, 1.1), 0.36)
	_hall_steel(b, heads, broken, key, bits)
	# Purlins along the arch, and the roof garden trained over them once restored: alternate strips,
	# so the frame still reads through the green.
	if not broken:
		for q2: int in [0, 2, 4, 6, 8]:
			var u2: float = q2 / 8.0
			var pa: Vector3 = basis * Vector3(-17.5, hgt0 + 0.55 + sin(PI * u2) * rise, lerpf(-10.0, 10.0, u2)) + Vector3(0, 0, HALL_Z)
			var pc: Vector3 = pa + basis * Vector3(35.0, 0, 0)
			b.rod("paint:accent", pa, pc, 0.2, 6)
		if restored:
			for k2: int in 7:
				for q3: int in 8:
					if (k2 + q3 / 2) % 2 == 1:
						continue
					var u0: float = q3 / 8.0
					var u1: float = (q3 + 1) / 8.0
					var g0 := Vector2(lerpf(-10.0, 10.0, u0), hgt0 + 0.8 + sin(PI * u0) * rise)
					var g1 := Vector2(lerpf(-10.0, 10.0, u1), hgt0 + 0.8 + sin(PI * u1) * rise)
					var gm: Vector2 = (g0 + g1) * 0.5
					AnvilKit.planting(b, Vector3(4.5, 0.55, (g1 - g0).length() + 0.25), Transform3D(basis, Vector3(0, 0, HALL_Z)) * Transform3D(Basis(Vector3.RIGHT, -atan2(g1.y - g0.y, g1.x - g0.x)), Vector3(-15.0 + k2 * 5.0, gm.y, gm.x)))
			for sz: float in [-1.0, 1.0]:
				b.add("trim:warm", KitMesh.bevel_box(Vector3(35.0, 0.12, 0.12), 0.03), Transform3D(basis, Vector3(0, 0, HALL_Z)) * AnvilKit.x(Vector3(0, hgt0 - 0.5, sz * 10.5)))
		# The old charging crane still rides the hall's rails, its pot over the middle bay.
		for sz2: float in [-1.0, 1.0]:
			b.box("paint:accent", Vector3(35.4, 0.8, 0.5), Transform3D(basis, Vector3(0, 0, HALL_Z)) * AnvilKit.x(Vector3(0, hgt0 - 2.2, sz2 * 9.3)), 0.06)
		b.box("hazard", Vector3(1.4, 1.2, 18.6), Transform3D(basis, Vector3(0, 0, HALL_Z)) * AnvilKit.x(Vector3(0, hgt0 - 1.4, 0)), 0.08)
		for dx: float in [-1.4, 1.4]:
			b.rod("rubber", basis * Vector3(dx * 0.3, hgt0 - 2.0, 2.0) + Vector3(0, 0, HALL_Z), basis * Vector3(dx, 6.4, 2.0) + Vector3(0, 0, HALL_Z), 0.07, 5)
		AnvilKit.pot(b, Transform3D(basis * Basis.from_scale(Vector3.ONE * 0.62), basis * Vector3(0, 3.0, 2.0) + Vector3(0, 0, HALL_Z)))
		b.lights.append({"pos": Vector3(-9.0, 8.0, HALL_Z), "color": KitMat.GLOW["warm"], "range": 18.0, "energy": 1.8})
		b.lights.append({"pos": Vector3(9.0, 8.0, HALL_Z), "color": KitMat.GLOW["warm"], "range": 18.0, "energy": 1.8})
	if broken:
		for k3: int in 5:
			var p: Vector3 = basis * Vector3(rng.randf_range(-15, 15), 0, rng.randf_range(-7, 5)) + Vector3(0, 0, HALL_Z)
			AnvilKit.i_beam(b, p + Vector3(0, 0.3, 0), p + Vector3(rng.randf_range(-6, 6), rng.randf_range(0.5, 3.0), rng.randf_range(-5, 5)), 0.5, "rusty")
		# A whole truss lies where it fell, its arch across the hall floor.
		var fp := Vector3.ZERO
		for q4: int in 9:
			var fa: float = PI * q4 / 8.0
			var fq: Vector3 = basis * Vector3(cos(fa) * 9.0 + 2.0, 0.7 + 0.25 * (q4 % 2), 4.0 - sin(fa) * 6.0) + Vector3(0, 0, HALL_Z)
			if q4 > 0:
				b.rod("rusty", fp, fq, 0.26, 6)
			fp = fq
		KitProps.debris(b, AnvilKit.x(Vector3(-6, 0, HALL_Z + 2.0)), 8.0, 24)
	# Smelting pots: upright, tipped, and one spilled with a frozen slag tongue.
	var pots: Array = [[Vector3(-10, 0, 16), 0.0], [Vector3(2, 0, 18), 0.6 if broken else 0.0], [Vector3(13, 0, 15), 1.45 if broken else 0.0]]
	for k: int in pots.size():
		var pp: Vector3 = pots[k][0]
		var tilt: float = float(pots[k][1])
		AnvilKit.pot(b, Transform3D(Basis(Vector3.UP, k * 1.7) * Basis(Vector3.RIGHT, tilt), pp + Vector3(0, 0.6 + (2.6 if tilt > 1.0 else 0.0), 0)))
	# The toppled stack (broken) or a short restored stack.
	if broken:
		AnvilKit.stack(b, Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.1) * Basis(Vector3.FORWARD, PI * 0.5 - 0.04), Vector3(-29, 3.2, 14)), 22.0, 2.6, 6)
	else:
		AnvilKit.stack(b, AnvilKit.x(Vector3(-28, 0, -26)), 30.0, 2.8, 6)
	_clutter(b, [Vector3(-19, 0, 5), Vector3(20, 0, -1), Vector3(-4, 0, 17), Vector3(22, 0, 9)], [Vector3(-15, 0, -9), Vector3(16, 0, 9)])
	AnvilHubs.node(b, root, "Smelter", pw)
	var sb := Batch.new()
	sb.add(AnvilProps.slag_mesh(310), Transform3D(Basis(Vector3.UP, 0.4) * Basis.from_scale(Vector3(8.0, 1.0, 4.0)), Vector3(18, -0.1, 17)), kit.slag_mat)
	sb.add(AnvilProps.slag_mesh(332), Transform3D(Basis.from_scale(Vector3(6.0, 3.5, 5.0)), Vector3(31, -0.2, -20)), kit.slag_mat)
	sb.flush(root)
	if stage >= 3:
		AnvilKit.building(root, "dome", stage, 64, AnvilKit.HABITAT, Vector3(26, 0, 24), 160.0, 1.00)
	if stage >= 4:
		turbine(root, stage, Vector3(-34, 0, 18), 1.6, 4)
	edge_ring(kit, root, 40.0, r, 1507)
	trash(kit, root, 40.0, 13.0, 700, r, 507)
	ground_cover(kit, root, 40.0, 13.0, r, 607)

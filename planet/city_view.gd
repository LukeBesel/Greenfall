class_name CityView
extends Node3D
## Builds the city around the play field from a CityLayout: sidewalks with curbs, buildings
## assembled from the modular facade kits, street furniture, and a hazy skyline backdrop.
## Static presentation; batched as MultiMeshes per block per kit piece.

const StreetLantern := preload("res://planet/street_lantern.gd")
const APT: String = "modular_urban_apartments_facade"
const FAC: String = "modular_factory_facade"
const FLOOR_H: float = 3.0
const BAY: float = 3.0

var layout: CityLayout
var ground_material: Material
var play_radius: float = 60.0

var _kit: Dictionary = {}  # kit id -> {name -> Mesh}
var _batches: Dictionary = {}  # "blockkey|kit|piece" -> Array[Transform3D]
var _rng := RandomNumberGenerator.new()
var _curb_mat: StandardMaterial3D
var _detail := BuildingDetail.new()
## Per-block merged building geometry (BuildingDetail.Geo): body (always drawn) and detail
## (rooftop props, balconies, fire escapes, awnings; culled beyond DETAIL_RANGE).
var _body: BuildingDetail.Geo
var _det: BuildingDetail.Geo
var _mended: BuildingDetail.Geo
const DETAIL_RANGE: float = 240.0
## [deck] Static city batches: sidewalk tops / curbs / fences merged per 72 m cell (world ==
## object space for these, so merging is exact), fire escapes instanced per cell.
var _static := MeshBatch.new()
var _details := MeshBatch.new()  # Low: the roof and wall details of 2 x 2 blocks in one mesh
var _props := MeshBatch.new()
## [worlds2] A Cradle Mode world's facade tint (systems/world_look.gd): frosted, sun-bleached,
## coastal, overgrown or corroded cities. White on Verdance.
var look_tint := Color.WHITE
var _prop_body: StaticBody3D  # [world2] street furniture and lot fences (PhysLayers.PROP)
## [orbD] A hub site prefab on the globe (planet/sites/verdance_site.gd): no skyline backdrop
## (the globe's own far shell is the horizon).
var skyline: bool = true
## [orbD] false: sidewalks, kerbs, fences and street furniture only (the site places kit buildings).
var buildings: bool = true
## [orbD] Flush sidewalks (2 cm, no slab or kerb colliders): on a globe site loose junk lies on the
## cells under them, and a 12 cm slab hid it and snagged Lumi along the kerb.
var flush_walks: bool = false
## [v3city] Globe hub towns (planet/sites/verdance_site.gd): blocks within detail_ring get the
## kit facades, the rest proxies; proxy_collide gives every proxy building a box collider (the
## town is walkable, not a backdrop); street props reach prop_ring blocks within prop_radius m.
var detail_ring: int = DETAIL_RING
var proxy_collide: bool = false
var prop_ring: int = DETAIL_RING
var prop_radius: float = INF
var _bld_body: StaticBody3D  # [v3city] one body for every proxy building's box
## [v3city] func(x, z) -> bool: site-local point on a lake cell (globe towns): no props there.
var water_fn: Callable
var road_clear: Callable
## [a2] func(x, z) -> int: the globe cell under a site point. Set: pavements are TownRoad meshes
## (site-metre UVs, owner cell per vertex) so they show the clean-up like the streets.
var cell_fn: Callable


## Each facade kit piece still draws in a single batch. Its unchanging
## instances occupy the front. Only the short tail depends on block repairs.
class FacadeBatch:
	var slots: Array[Dictionary] = []
	var mesh: MultiMesh
	var shown: Array
	var fixed: int

	func refresh(done: Dictionary) -> void:
		shown.resize(fixed)
		for slot: Dictionary in slots:
			var xf: Variant = slot.clean if done.has(slot.block) else slot.broken
			if xf != null:
				mesh.set_instance_transform(shown.size(), xf)
				shown.append(xf)
		mesh.visible_instance_count = shown.size()


var _merged: LowMerge = null  # the facade batches as one mesh a material, on Low
var _facades: Dictionary = {}  # kit|piece -> FacadeBatch
var _pieces: Dictionary = {}  # block -> set of batches containing repairs
var _roofs: MeshInstance3D = null  # all of them in one mesh, on Low
var _caps: Dictionary = {}  # block -> {node, broken, clean} for non-solid roof damage
var _bent: Dictionary = {}  # block -> tilted posts in their existing street batches
var _shops: Dictionary = {}  # houses with a shop (ShopBay.houses)
var _life: TownLife
var _done: Dictionary = {}
var _changing: Dictionary = {}


## TownLife derives these blocks again on load and when a site streams in.
## No polling while idle, and no mesh generation when a crew finishes a block.
func watch_repairs(life: TownLife) -> void:
	set_process(false)
	_changing.clear()
	_life = life
	life.settled.connect(_settle_repairs, CONNECT_ONE_SHOT)
	life.repair_changed.connect(_on_repair_changed)


func _settle_repairs() -> void:
	for key: Vector2i in layout.blocks:
		if _life.is_repaired(key) != _done.has(key):
			_changing[key] = _life.is_repaired(key)
	_apply_repairs()


func _on_repair_changed(key: Vector2i, repaired: bool) -> void:
	if not _caps.has(key) and not _pieces.has(key):
		return
	_changing[key] = repaired
	if Settings.reduced_motion:
		_apply_repairs()
	else:
		set_process(true)


func _process(_delta: float) -> void:
	if not is_instance_valid(_life):
		set_process(false)
		return
	_apply_repairs()


## Change the silhouette halfway through the wash. Blocks sharing a
## window model can finish together without writing its batch twice.
func _apply_repairs() -> void:
	var touched := {}
	var roofs_changed := false
	for key: Vector2i in _changing.keys():
		var repaired: bool = _changing[key]
		if (_life.repair_mix(key) >= 0.5) != repaired:
			continue
		_changing.erase(key)
		if _done.has(key) == repaired:
			continue
		if repaired:
			_done[key] = true
		else:
			_done.erase(key)
		if _pieces.has(key):
			touched.merge(_pieces[key])
		for post: Dictionary in _bent.get(key, []):
			var xf: Transform3D = post.clean if repaired else post.broken
			if post.node is MultiMeshInstance3D:
				var batch := post.node as MultiMeshInstance3D
				batch.multimesh.set_instance_transform(post.slot, xf)
				(batch.get_meta("inst_xf") as Array)[post.slot] = xf
			else:
				(post.node as MeshInstance3D).transform = xf
		if not _caps.has(key):
			continue
		var cap: Dictionary = _caps[key]
		roofs_changed = true
		var roof: Mesh = cap.clean if repaired else cap.broken
		var node: MeshInstance3D = cap.node
		node.visible = roof != null
		if roof and node.mesh != roof:
			node.mesh = roof
		for panel: CollisionShape3D in cap.later:
			panel.visible = repaired
	if _roofs and roofs_changed:
		_join_caps()
	for batch: FacadeBatch in touched:
		batch.refresh(_done)
	if _merged and not touched.is_empty():
		_merged.refresh()
	set_process(not _changing.is_empty())


func _wet(x: float, z: float) -> bool:
	return water_fn.is_valid() and bool(water_fn.call(x, z))


func _walk_h() -> float:  # [orbD] the sidewalk top street furniture stands on
	return 0.02 if flush_walks else CityLayout.CURB_H



func build(p_layout: CityLayout, p_ground_material: Material) -> void:
	layout = p_layout
	ground_material = p_ground_material
	_rng.seed = layout.seed_value + 1234
	look_tint = WorldLook.city_tint(WorldLook.current())  # [worlds2]
	_detail.world_tint = look_tint
	_static.cell = CityLayout.PITCH * (4.0 if LowMerge.wanted() else 2.0)
	_details.cell = CityLayout.PITCH * 2.0
	# The distance counts from the middle of four blocks now, so no detail goes sooner than it did.
	_details.visibility_end = DETAIL_RANGE + CityLayout.PITCH * 1.5
	_details.visibility_margin = 20.0
	_props.cell = CityLayout.PITCH * 2.0
	_props.visibility_end = 260.0
	_props.visibility_margin = StreetDressing.VIS_MARGIN  # [v8bld] hysteresis
	await _load_kit(APT)
	await _load_kit(FAC)
	if buildings:
		_shops = ShopBay.houses(layout, detail_ring)
		if not _shops.is_empty():
			_kit[ShopBay.KIT] = await ShopBay.load_kit()
	if buildings:  # [v5load] the fire escape's file and its light mesh (130 ms inside the first apartment block)
		var fe: Resource = await BuildBudget.fetch(AssetLib.MODEL_DIR % ["modular_fire_escape", "modular_fire_escape"])
		await BuildBudget.check("city:fire escape")
		AssetLib.lite(_fire_escape_mesh("modular_fire_escape_platform_middle"), 800)
		fe = null
	_curb_mat = AssetLib.pbr_material("concrete_pavement", 1.2, Color(0.82, 0.8, 0.78) if not cell_fn.is_valid() else Color(0.4, 0.39, 0.375), true)  # [a2] darker kerb stones beside the damp streets
	var bi: int = 0
	for key: Vector2i in layout.blocks:
		bi += 1
		BuildBudget.sub(0.6 * float(bi) / layout.blocks.size())
		await BuildBudget.check("city:block")  # [leftovers] time-sliced behind the loading screen
		await _build_block(key, layout.blocks[key])
	await BuildBudget.check("city:batches")
	await _flush_batches()
	if not layout.wild:
		await BuildBudget.check("city:props")
		await _build_street_props()
		if skyline:  # [orbD]
			await BuildBudget.check("city:skyline")
			await _build_skyline()  # wilderness has its own horizon (FieldView hills and biome wrecks)
	await BuildBudget.check("city:static")
	await _static.flush_async(self)
	await _details.flush_async(self)
	_share_roofs()
	await BuildBudget.check("city:props flush")
	var props := await _props.flush_async(self)
	if not skyline and not props.is_empty():
		_bind_lanterns(props)


# --- Kit --------------------------------------------------------------------------

func _load_kit(id: String) -> void:
	var keep: Resource = await BuildBudget.fetch(AssetLib.MODEL_DIR % [id, id])  # [leftovers]
	await BuildBudget.check("city:kit")
	var ps: PackedScene = keep if keep is PackedScene else load(AssetLib.MODEL_DIR % [id, id])
	var root: Node = ps.instantiate()
	var d: Dictionary = {}
	for c: Node in root.get_children():
		if c is MeshInstance3D:
			d[String(c.name)] = (c as MeshInstance3D).mesh
	root.free()
	_kit[id] = d


## Random piece whose name starts with prefix (e.g. "window_centered_large_").
func _pick(kit: String, prefix: String) -> String:
	var names: Array = []
	for n: String in _kit[kit]:
		if n.begins_with(prefix):
			names.append(n)
	if names.is_empty():
		return ""
	return names[_rng.randi() % names.size()]


func _place(_block: Vector2i, kit: String, piece: String, xf: Transform3D) -> void:
	if piece == "" or not (_kit[kit] as Dictionary).has(piece):
		return
	# [deck] One MultiMesh per kit piece for the whole detail ring (was one per block per piece).
	var key: String = "%s|%s" % [kit, piece]
	if not _batches.has(key):
		_batches[key] = []
	var arr: Array = _batches[key]
	arr.append(xf)
	_batches[key] = arr


func _repair_piece(block: Vector2i, kit: String, piece: String, clean: Transform3D, broken: Variant = null) -> void:
	if piece == "" or not (_kit[kit] as Dictionary).has(piece):
		return
	var key: String = "%s|%s" % [kit, piece]
	if not _batches.has(key):
		_batches[key] = []
	if not _facades.has(key):
		_facades[key] = FacadeBatch.new()
	_reserve(_facades[key], block, clean, broken)


func _reserve(batch: FacadeBatch, block: Vector2i, clean: Transform3D, broken: Variant = null) -> void:
	batch.slots.append({"block": block, "broken": broken, "clean": clean})
	if not _pieces.has(block):
		_pieces[block] = {}
	_pieces[block][batch] = true


func _flush_batches() -> void:
	var finishes: Dictionary = {}
	if LowMerge.wanted():
		_merged = LowMerge.new()
		_merged.name = "Merged"
		add_child(_merged)
	for key: String in _batches:
		await BuildBudget.check("city:batch")
		var parts: PackedStringArray = key.split("|")
		var source: Mesh = _kit[parts[0]][parts[1]]
		var budget := 600
		if parts[0] == APT:
			if parts[1].begins_with("door_") and source.get_surface_count() > 1:
				# A glass transom takes half the budget, leaving 300 for the
				# wood. Only the next LOD keeps the door (684 or 861 total).
				budget = 1800
			elif parts[1].begins_with("wall_") and source.get_aabb().size.z < 0.001:
				# Spend less on the flat plaster around the openings.
				# Recessed returns, trim and glazing keep their detail.
				budget = 300
		var mesh: Mesh = AssetLib.lite(source, budget) if parts[0] != ShopBay.KIT else source
		var xfs: Array = _batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var mmi := MultiMeshInstance3D.new()
		# Keep the source kit and its cached LOD untouched. A pane and its
		# frame need separate finishes, but stay in the original batch.
		if parts[0] == ShopBay.KIT:
			pass  # its files bring their own finish
		elif mesh.get_surface_count() == 1:
			mmi.material_override = _facade_finish(mesh.surface_get_material(0), finishes)
		elif mesh.get_surface_count() > 1:
			mesh = mesh.duplicate() as Mesh
			for s: int in mesh.get_surface_count():
				mesh.surface_set_material(s, _facade_finish(mesh.surface_get_material(s), finishes))
		mm.mesh = mesh
		var batch: FacadeBatch = _facades.get(key)
		mm.instance_count = xfs.size() + (batch.slots.size() if batch else 0)
		for i: int in xfs.size():
			mm.set_instance_transform(i, xfs[i])
		if batch:
			batch.fixed = xfs.size()
			batch.shown = xfs
			batch.mesh = mm
			batch.refresh(_done)
		mmi.multimesh = mm
		mmi.set_meta("inst_xf", xfs)  # [world2] for the collider audit
		mmi.visibility_range_end = 420.0
		mmi.visibility_range_end_margin = StreetDressing.VIS_MARGIN  # [v8bld]
		# [v5load] Facade pieces that lie flat on the wall (windows, doors, panels, trims: under
		# FLAT_PIECE_M deep) don't cast: the building's body behind them does, and at the sun's
		# shadow resolution a few centimetres of relief never showed. Balconies, awnings and the
		# like keep their shadows. About a third of the town's shadow draws.
		var bb: Vector3 = mesh.get_aabb().size
		if (parts[0] == ShopBay.KIT or minf(bb.x, minf(bb.y, bb.z)) < FLAT_PIECE_M) and not DevHooks.has("no-shadow-trim"):
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		if _merged:
			_merged.add(mmi)
	_batches.clear()
	if _merged:
		await BuildBudget.check("city:merge")
		_merged.build()


## Both facade kits use a colour JPEG on the glazing. Without an explicit
## transmission factor it hides the rooms even though the material is blended.
static func _facade_finish(src: Material, finishes: Dictionary) -> Material:
	if not src is BaseMaterial3D:
		return src
	if finishes.has(src):
		return finishes[src]
	var mat := src.duplicate() as BaseMaterial3D
	var glass: bool = mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	var plaster: bool = src.resource_name.ends_with("_plaster")
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.normal_scale *= 0.26 if glass else 0.48
	mat.metallic_specular = minf(mat.metallic_specular, 0.18 if plaster else 0.3)
	if glass:
		mat.albedo_color *= Color(0.62, 0.78, 0.86, 0.5)
		mat.metallic *= 0.3
	elif plaster:
		mat.albedo_color *= Color(0.77, 0.8, 0.84)
	elif src.resource_name == FAC + "_brick_doors":
		# The cream door leaves read as lit panes even in an unpowered
		# factory. Keep the hinges, scuffs and handles in the enamel.
		mat.albedo_color *= Color(0.38, 0.52, 0.50)
		mat.metallic_specular = minf(mat.metallic_specular, 0.14)
	finishes[src] = mat
	return mat


const FLAT_PIECE_M: float = 0.3
const CORE_IN: float = 0.03  # [v9bld] the dark core inside the shell walls


# --- Blocks -------------------------------------------------------------------------

## Blocks within this Chebyshev distance of the hub get full kit detail; the rest are proxies.
const DETAIL_RING: int = 1


func _build_block(key: Vector2i, b: Dictionary) -> void:
	var rect: Rect2 = b["rect"]
	if layout.wild:
		return  # the hub yard's fence belongs to StreetDressing (it is ruined, then repaired)
	var detailed: bool = maxi(absi(key.x), absi(key.y)) <= detail_ring  # [v3city]
	_build_sidewalks(rect, detailed)
	match int(b["type"]):
		CityLayout.Block.BUILDINGS:
			_body = BuildingDetail.Geo.new()
			_det = BuildingDetail.Geo.new()
			_detail.roof_damage = BuildingDetail.Geo.new()
			_mended = BuildingDetail.Geo.new()
			var roofline := false
			for bd: Dictionary in (b["buildings"] if buildings else []):  # [orbD]
				roofline = roofline or bool(bd.get("ruined", false))
				if detailed:
					_build_building(key, bd)
				else:
					_detail.proxy_building(bd, _body, _det)
					if proxy_collide:  # [v3city]
						_proxy_box(bd)
				await BuildBudget.check("city:building")  # [v5load] a detailed block was one 150 ms slice
			_flush_block(key, roofline)
		CityLayout.Block.HUB:
			pass  # yard fence: StreetDressing
		CityLayout.Block.PARKING, CityLayout.Block.VACANT:
			_build_fence(rect, false)


## [v3city] A proxy building's collider: its footprint up to the roof (tiers set back above).
func _proxy_box(bd: Dictionary) -> void:
	if _bld_body == null:
		_bld_body = StaticBody3D.new()
		_bld_body.name = "ProxyBuildings"
		add_child(_bld_body)
	var r: Rect2 = bd["rect"]
	var h: float = float(bd["floors"]) * FLOOR_H
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(r.size.x, h, r.size.y)
	cs.shape = box
	cs.position = Vector3(r.get_center().x, h * 0.5, r.get_center().y)
	_bld_body.add_child(cs)


func _share_roofs() -> void:
	if LowMerge.wanted() and not _caps.is_empty():
		_join_caps()
		Settings.changed.connect(_show_caps)


## Low: the roof tops of every block in one mesh, made again when a block is repaired. The blocks'
## own nodes stay, on no layer, as the truth and for the other presets.
func _join_caps() -> void:
	var all := BuildingDetail.Geo.new()
	for key: Vector2i in _caps:
		var g: BuildingDetail.Geo = _caps[key]["clean_g" if _done.has(key) else "broken_g"]
		all.v.append_array(g.v)
		all.n.append_array(g.n)
		all.c.append_array(g.c)
		all.u.append_array(g.u)
		all.u2.append_array(g.u2)
	if _roofs == null:
		_roofs = MeshInstance3D.new()
		_roofs.name = "Rooflines"
		_roofs.material_override = BuildingDetail.material()
		_roofs.set_meta("no_collide", true)
		add_child(_roofs)
	_roofs.mesh = null if all.empty() else all.mesh()
	_show_caps()


func _show_caps() -> void:
	_roofs.visible = LowMerge.wanted()
	for key: Vector2i in _caps:
		LiveLayers.put(_caps[key]["node"] as MeshInstance3D, 0 if _roofs.visible else 1)


## One body and one detail MeshInstance per block, centred on the block so the detail mesh's
## visibility range measures from there.
func _flush_block(key: Vector2i, roofline: bool) -> void:
	var c := Vector3(key.x * CityLayout.PITCH, 0.0, key.y * CityLayout.PITCH)
	for pass_i: int in 2:
		var g: BuildingDetail.Geo = _body if pass_i == 0 else _det
		if g == null or g.empty():
			continue
		if pass_i == 0:
			# [deck] Bodies merge per 72 m cell (world-space shader: exact); detail meshes stay per
			# block so their 240 m visibility range still measures from the block.
			_static.merge(MeshData.of(g.arrays(c)), Transform3D(Basis.IDENTITY, c), BuildingDetail.material(), true)
			continue
		if LowMerge.wanted():
			_details.merge(MeshData.of(g.arrays(c)), Transform3D(Basis.IDENTITY, c), BuildingDetail.material(), true)
			continue
		var mi := MeshInstance3D.new()
		mi.name = "Buildings%s_%d_%d" % ["" if pass_i == 0 else "Detail", key.x, key.y]
		mi.mesh = g.mesh(c)
		mi.material_override = BuildingDetail.material()
		mi.position = c
		if pass_i == 1:
			mi.visibility_range_end = DETAIL_RANGE
			mi.visibility_range_end_margin = 20.0
		add_child(mi)
	# A broken front and its repair mostly have the same hoods: one panel for both. A hood that
	# only the repair brings has its panel from then on.
	var seen: Array[Vector3] = []
	var later: Array[CollisionShape3D] = []
	for ledge: Array in _detail.ledges:
		var at: Transform3D = ledge[0]
		if not seen.has(at.origin):
			seen.append(at.origin)
			var panel := StreetDressing.view_panel(self, at, ledge[1])
			if ledge.size() > 2:
				panel.visible = _done.has(key)
				later.append(panel)
	_detail.ledges.clear()
	# Only a damaged block gets a removable cap. No overlapping copies of
	# the walls, no new collision bodies, and no rubble hidden under repairs.
	if not _detail.roof_damage.empty():
		var cap := MeshInstance3D.new()
		cap.name = "Roofline_%d_%d" % [key.x, key.y]
		cap.position = c
		cap.mesh = _detail.roof_damage.mesh(c)
		cap.material_override = BuildingDetail.material()
		if not roofline:  # Just the loose objects among the equipment.
			cap.visibility_range_end = DETAIL_RANGE
			cap.visibility_range_end_margin = 20.0
		add_child(cap)
		_caps[key] = {"node": cap, "broken": cap.mesh, "clean": null if _mended.empty() else _mended.mesh(c), "later": later}
		if LowMerge.wanted():
			_caps[key].merge({"broken_g": _detail.roof_damage, "clean_g": _mended})
	_detail.roof_damage = null
	_mended = null
	_body = null
	_det = null


func _build_sidewalks(r: Rect2, detailed: bool = true) -> void:
	# Sidewalk ring around the block: 4 slabs; tops use the shared ground shader so hex state
	# and dirt show on them; curb faces are concrete. Collision slopes up so Patch can roll on.
	var w: float = CityLayout.WALK_W
	var h: float = CityLayout.CURB_H if not flush_walks else 0.02  # [orbD]
	var outer := r.grow(w)
	var slabs: Array[Rect2] = [
		Rect2(outer.position, Vector2(outer.size.x, w)),
		Rect2(Vector2(outer.position.x, r.end.y), Vector2(outer.size.x, w)),
		Rect2(Vector2(outer.position.x, r.position.y), Vector2(w, r.size.y)),
		Rect2(Vector2(r.end.x, r.position.y), Vector2(w, r.size.y)),
	]
	if water_fn.is_valid():  # [v3city] a lakeside block: its sidewalk and kerb stop at the shore
		slabs = _dry_pieces(slabs)
	for s: Rect2 in slabs:
		if cell_fn.is_valid():  # [a2]
			_static.merge(MeshData.of(_walk_surface(s, h).commit_to_arrays()), Transform3D.IDENTITY, ground_material, false, Vector3(s.get_center().x, h, s.get_center().y))
		else:
			var pm := PlaneMesh.new()
			pm.size = s.size
			pm.subdivide_width = int(s.size.x / 2.0)
			pm.subdivide_depth = int(s.size.y / 2.0)
			pm.material = ground_material
			_static.merge(pm, Transform3D(Basis.IDENTITY, Vector3(s.get_center().x, h, s.get_center().y)), null, false)  # [deck]
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := ConvexPolygonShape3D.new()
		var x0: float = s.position.x
		var x1: float = s.end.x
		var z0: float = s.position.y
		var z1: float = s.end.y
		var bev: float = 0.35
		shape.points = PackedVector3Array([
			Vector3(x0 - bev, 0, z0 - bev), Vector3(x1 + bev, 0, z0 - bev), Vector3(x1 + bev, 0, z1 + bev), Vector3(x0 - bev, 0, z1 + bev),
			Vector3(x0, h, z0), Vector3(x1, h, z0), Vector3(x1, h, z1), Vector3(x0, h, z1)])
		cs.shape = shape
		body.add_child(cs)
		if detailed and not flush_walks:  # [orbD] flush walks: nothing to catch on (globe sites)
			add_child(body)
		else:
			body.free()
	# The flush road overlaps the pavement by 20 cm at y=0.030.
	# Keep the stone lip above it and below the markings at y=0.045.
	var curb_top := 0.038 if flush_walks else h + 0.005
	var curb_base := -0.015
	var curb_height := curb_top - curb_base
	var curb_y := (curb_top + curb_base) * 0.5
	const CURB_WIDTH := 0.22
	# Run the horizontal stones through the corners. The side stones
	# butt against them without two coplanar tops in the same place.
	var dx := Vector2.RIGHT * (CURB_WIDTH * 0.5) if flush_walks else Vector2.ZERO
	var dz := Vector2.DOWN * (CURB_WIDTH * 0.5) if flush_walks else Vector2.ZERO
	var curb_parts: Array = []
	var ne := Vector2(outer.end.x, outer.position.y)
	var sw := Vector2(outer.position.x, outer.end.y)
	var edges: Array = [[outer.position - dx, ne + dx], [sw - dx, outer.end + dx],
			[outer.position + dz, sw - dz], [ne + dz, outer.end - dz]]
	if water_fn.is_valid():  # [v3city] kerb runs only on dry ground
		var dry: Array = []
		for e0: Array in edges:
			var a0: Vector2 = e0[0]
			var b0: Vector2 = e0[1]
			var k: int = maxi(1, int(ceil(a0.distance_to(b0) / 3.0)))
			for i: int in k:
				var p0: Vector2 = a0.lerp(b0, float(i) / k)
				var p1: Vector2 = a0.lerp(b0, float(i + 1) / k)
				var m0: Vector2 = (p0 + p1) * 0.5
				if not _wet(m0.x, m0.y) and not _wet(p0.x, p0.y) and not _wet(p1.x, p1.y):
					dry.append([p0, p1])
		edges = dry
	for e: Array in edges:
		var a: Vector2 = e[0]
		var bb: Vector2 = e[1]
		var len_: float = a.distance_to(bb)
		var mid: Vector2 = (a + bb) * 0.5
		var horiz: bool = absf(a.y - bb.y) < 0.01
		curb_parts.append(ProcMesh.part(ProcMesh.box(Vector3(len_, curb_height, CURB_WIDTH) if horiz else Vector3(CURB_WIDTH, curb_height, len_)),
			ProcMesh.xf(Vector3(mid.x, curb_y, mid.y))))
	_static.merge(MeshData.of(ProcMesh.merged_arrays(curb_parts)), Transform3D.IDENTITY, _curb_mat, not (flush_walks and LowMerge.wanted()), Vector3(r.get_center().x, 0, r.get_center().y))  # [deck]


## [a2] A pavement slab as a grid of quads about 2.6 m a side, each corner with its owner cell.
func _walk_mesh(s: Rect2, h: float) -> ArrayMesh:
	return _walk_surface(s, h).commit()


func _walk_surface(s: Rect2, h: float) -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx: int = maxi(1, int(round(s.size.x / 2.6)))
	var nz: int = maxi(1, int(round(s.size.y / 2.6)))
	for j: int in nz:
		for i: int in nx:
			var pts: Array[Vector3] = []
			var cell: Array = []
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var x: float = s.position.x + s.size.x * float(i + q.x) / nx
				var z: float = s.position.y + s.size.y * float(j + q.y) / nz
				pts.append(Vector3(x, h, z))
				cell.append(int(cell_fn.call(x, z)))
			TownRoad.quad(st, pts[0], pts[1], pts[2], pts[3], [0.0, 0.0, 0.0, 0.0], [1.0, 1.0, 1.0, 1.0], cell)
	st.generate_tangents()
	return st


## [v3city] Slabs cut into pieces of at most 3 m, keeping only the dry ones.
func _dry_pieces(slabs: Array[Rect2]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r: Rect2 in slabs:
		var along_x: bool = r.size.x >= r.size.y
		var length: float = r.size.x if along_x else r.size.y
		var k: int = maxi(1, int(ceil(length / 3.0)))
		var step: float = length / k
		for i: int in k:
			var pr: Rect2 = Rect2(r.position + Vector2(i * step, 0), Vector2(step, r.size.y)) if along_x \
				else Rect2(r.position + Vector2(0, i * step), Vector2(r.size.x, step))
			var wet: bool = false
			for q: Vector2 in [pr.get_center(), pr.position, pr.end, Vector2(pr.position.x, pr.end.y), Vector2(pr.end.x, pr.position.y)]:
				if _wet(q.x, q.y):
					wet = true
					break
			if not wet:
				out.append(pr)
	return out


func _build_building(block: Vector2i, bd: Dictionary) -> void:
	var r: Rect2 = bd["rect"]
	var face: Vector2 = bd["face"]
	var floors: int = int(bd["floors"])
	var kit: String = FAC if bd["style"] == "factory" else APT
	var bays: int = int(bd["bays"])
	_rng.seed = int(bd["seed"])
	var height: float = floors * FLOOR_H
	var frame: Array = BuildingDetail.facade_frame(r, face)
	var origin: Vector2 = frame[0]
	var along: Vector2 = frame[1]
	# Kit modules face +Z and extend from 0 to -3 in X. Place each at the
	# start of its bay, with -X along the street. A reflected instance would
	# turn the two-sided plaster's back face (and its normals) toward the sun.
	var bx := Vector3(along.x, 0, along.y)
	var bz := Vector3(face.x, 0, face.y)
	var basis_ := Basis(-bx, Vector3.UP, bz)
	var ruin_from: int = floors
	if bd.get("ruined", false):
		ruin_from = maxi(1, floors - _rng.randi_range(1, 3))
	var crown := ""
	var shop: bool = _shops.has(r)
	if shop:
		_shop(block, origin + along * ShopBay.DOOR_BAY * BAY, basis_)
	for i: int in bays:
		var bay_floors: int = floors if i % 3 != 1 or ruin_from == floors else ruin_from
		var o2: Vector2 = origin + along * i * BAY
		var doorway := false
		for f: int in bay_floors:
			var o := Vector3(o2.x, f * FLOOR_H, o2.y)
			var xf := Transform3D(basis_, o)
			var opening: String
			if f == 0:
				opening = ["door_centered_large", "door_centered_small", "door_offset_small", "window_centered_large", "window_centered_double"][_rng.randi() % 5] if kit == APT \
					else ["door_centered_large", "window_tall_large", "window_tall_small", "door_recessed_large"][_rng.randi() % 4]
			else:
				opening = ["window_centered_large", "window_centered_small", "window_centered_double", "window_offset_small"][_rng.randi() % 4] if kit == APT \
					else ["window_centered_large", "window_centered_medium", "window_centered_small", "window_centered_double"][_rng.randi() % 4]
			var wall: String = _pick(kit, "wall_" + opening + "_")
			if wall == "":
				wall = _pick(kit, "wall_standard_standard_")
				opening = ""
			if f == 0:
				doorway = opening.begins_with("door_")
			var own: bool = shop and ShopBay.covers(i, f)  # the same draws, but the shop stands here
			if not own:
				_place(block, kit, wall, xf)
			if opening != "" and _rng.randf() > 0.12:
				# The kit suffix fixes sill height and left/right offset. Preserve
				# the old frame draw so the next wall and its plinth stay put.
				# _place skips solid panels, which have no matching insert.
				_rng.randi()
				if not own:
					_place(block, kit, wall.trim_prefix("wall_"), xf)
					if f < 2 and not bd.get("ruined", false):
						_note_front(kit, wall.trim_prefix("wall_"), xf, r)
			elif opening != "" and not own:
				_repair_piece(block, kit, wall.trim_prefix("wall_"), xf)
			# Every cut bay has a full neighbour on its left. Copy that
			# storey's kit and matching insert, consuming no new random draws.
			if f >= ruin_from and i % 3 == 0 and i + 1 < bays:
				var next := Transform3D(basis_, o + bx * BAY)
				_repair_piece(block, kit, wall, next)
				_repair_piece(block, kit, wall.trim_prefix("wall_"), next)
			if f > 0 and f == bay_floors - 1:
				crown = _pick(kit, "crown_standard_standard_")
				if bay_floors == floors:
					_place(block, kit, crown, Transform3D(basis_, o + Vector3(0, FLOOR_H, 0)))
			elif f < bay_floors - 1 and (f == 0 or _rng.randf() < 0.3):
				var cornice: String = _pick(kit, "cornice_standard_standard_") if kit == APT else _pick(kit, "cornice02_standard_standard_")
				if not own or f > 0:
					_place(block, kit, cornice, Transform3D(basis_, o + Vector3(0, FLOOR_H, 0)))
		if bay_floors < floors:
			var low := Transform3D(basis_, Vector3(o2.x, bay_floors * FLOOR_H, o2.y))
			var high := Transform3D(basis_, Vector3(o2.x, height, o2.y))
			_repair_piece(block, kit, crown, high, low if bay_floors > 1 else null)
		# The 75 cm stone plinth belongs under windows. Still sample one per
		# bay to keep the next facade unchanged. The factory kit also ships
		# corner returns that would run back through a neighbouring room.
		var base := _pick(kit, "base_standard_standard_" if kit == FAC else "base_standard_")
		if not doorway and not (shop and ShopBay.covers(i, 0)):
			_place(block, kit, base, Transform3D(basis_, Vector3(o2.x, 0, o2.y)))
	# Interior/back mass, set just behind the facade so windows read as dark rooms.
	var inset: float = 0.35
	var mass_r: Rect2 = r
	if face.y < 0:
		mass_r = Rect2(r.position + Vector2(0, inset), r.size - Vector2(0, inset))
	elif face.y > 0:
		mass_r = Rect2(r.position, r.size - Vector2(0, inset))
	elif face.x < 0:
		mass_r = Rect2(r.position + Vector2(inset, 0), r.size - Vector2(inset, 0))
	else:
		mass_r = Rect2(r.position, r.size - Vector2(inset, 0))
	var mass_h: float = float(maxi(ruin_from, 1) if ruin_from < floors else floors) * FLOOR_H
	# Interior mass (dark rooms behind the windows), side/back walls with windows, and the
	# roof (membrane, parapets, bulkheads, HVAC, tanks...) all go into the block's merged mesh.
	# [v9bld] The dark core sits CORE_IN m inside the shell's side and back walls (its front stays just
	# behind the kit facade). It used to stand 2 cm outside them, so every near building's sides and
	# back were flat black slabs (the start yard looked straight at one).
	var core_r: Rect2 = BuildingDetail._inset_front(mass_r.grow(-CORE_IN), face, -CORE_IN, 0.0)
	_body.mat(BuildingDetail.K_DARK, Color(0.05, 0.045, 0.045))
	var core_y: float = ShopBay.ROOM_TOP + 0.05 if shop else 0.0  # the room panel hides that it starts over the shop
	_body.abox(Vector3(core_r.position.x, core_y, core_r.position.y), Vector3(core_r.size.x, mass_h - 0.05 - core_y, core_r.size.y))
	var pal: Array = BuildingDetail.APT_PALETTE[(int(bd["seed"]) >> 3) % BuildingDetail.APT_PALETTE.size()]
	# The shell: the side and back walls on the footprint's edges, its front a little behind the
	# core's (the core's front is what the kit windows show).
	var shell_depth := inset + 0.05
	var shell_r: Rect2 = BuildingDetail._inset_front(r, face, shell_depth, 0.0)
	_body.uv = BuildingDetail._bay_uv(r, int(bd["seed"]) & 0xffff)
	_body.mat(BuildingDetail.K_FACADE, pal[1] * look_tint, pal[0], BuildingDetail.F_RIBBON if kit == FAC else 0)  # [worlds2] tint
	_body.abox(Vector3(shell_r.position.x, 0.0, shell_r.position.y), Vector3(shell_r.size.x, height, shell_r.size.y), BuildingDetail.K_ROOF if ruin_from < floors else -2)
	if shop:
		_body.drop_last_box_side(bz)  # it would stand across the shop's room
		ShopBay.room(_body, Transform3D(Basis(bx, Vector3.UP, bz), Vector3(origin.x, 0.0, origin.y) + bx * ShopBay.DOOR_BAY * BAY), BuildingDetail.T_CONCRETE)
	# Close the ends beside the recessed doors. Without these two wall
	# returns the room panel shows through the corner behind the downpipe.
	_body.mat(BuildingDetail.K_PLAIN, pal[1] * look_tint, pal[0])
	var rise := Vector3.UP * height
	for end_i: int in 2:
		var corner := Vector3(origin.x, 0.0, origin.y) + bx * (end_i * absf(along.dot(r.size)))
		var back := corner - bz * shell_depth
		_body.quad(corner, back, back + rise, corner + rise, -bx if end_i == 0 else bx)
	_detail.way_in = Vector2(ShopBay.DOOR_BAY, ShopBay.DOOR_BAY + 1) * BAY if shop else Vector2.ZERO
	if ruin_from < floors and _detail.roof_damage != null:
		_detail.kit_roof(_detail.roof_damage, _detail.roof_damage, r, face, mass_h, floors, kit == FAC, int(bd["seed"]), true)
		var broken: int = _detail.ledges.size()
		_detail.kit_roof(_mended, _mended, r, face, height, floors, kit == FAC, int(bd["seed"]), false, true)
		for i: int in range(broken, _detail.ledges.size()):
			(_detail.ledges[i] as Array).append(true)  # comes with the repair
	else:
		_detail.kit_roof(_body, _det, r, face, mass_h, floors, kit == FAC, int(bd["seed"]), ruin_from < floors)
	# [art3] Ivy over most kit fronts (two cut-out cards; the growth is in the shader). Drawn from the
	# building's seed, not _rng: the dressing after this lands where it did.
	# [a2] On by default (`--no-ivy-cards`). They "drew black": the leaves' colour was too dark for the
	# game's light and had no sheen (art/shaders/building_ivy.gdshader); the cards themselves were right.
	# Only on the brick (factory kit) fronts: on the pale plaster of the apartment kit the dark leaves read
	# as black blotches at play distance, in the first minute of the game (play-test frame b5pad/03).
	if not DevHooks.has("no-ivy-cards") and kit == FAC and (int(bd["seed"]) >> 5) % 100 < 60 and mass_h > 4.0:
		_static.merge(BuildingDetail.ivy_card(Vector3(origin.x, 0.0, origin.y), bx, bz, float(bays) * BAY, mass_h, int(bd["seed"]) >> 7),
			Transform3D.IDENTITY, BuildingDetail.ivy_material(), false, Vector3(r.get_center().x, 0.0, r.get_center().y))
	# Fire escape on some apartment facades.
	if kit == APT and floors >= 3 and _rng.randf() < 0.45:
		var bay: int = _rng.randi_range(0, maxi(bays - 2, 0))
		var o2: Vector2 = origin + along * (bay + 1.5) * BAY + face * 0.7
		escapes.append(o2)
		for f: int in range(1, floors):
			_static.instance(AssetLib.lite(_fire_escape_mesh("modular_fire_escape_platform_middle"), 800), Transform3D(basis_, Vector3(o2.x, f * FLOOR_H, o2.y)))  # [deck]
	# Collision for the whole building footprint.
	var body := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(r.size.x, height, r.size.y)
	for solid: Array in (ShopBay.solids(bd, height) if shop else [[box, Transform3D(Basis.IDENTITY, Vector3(r.get_center().x, height * 0.5, r.get_center().y))]]):
		var cs := CollisionShape3D.new()
		cs.shape = solid[0]
		cs.transform = solid[1]
		body.add_child(cs)
	add_child(body)


## The Quay shop in a house's front: broken until the block is clean, then grown over. The back
## wall of its room is a kit wall with a shut door.
func _shop(block: Vector2i, at: Vector2, basis_: Basis) -> void:
	var xf := Transform3D(basis_, Vector3(at.x, 0.0, at.y))
	for i: int in 2:
		var key: String = "%s|%s" % [ShopBay.KIT, ShopBay.STATES[i]]
		if not _batches.has(key):
			_batches[key] = []
			_facades[key] = FacadeBatch.new()
		(_facades[key] as FacadeBatch).slots.append({"block": block, "broken": xf if i == 0 else null, "clean": xf if i == 1 else null})
		if not _pieces.has(block):
			_pieces[block] = {}
		_pieces[block][_facades[key]] = true
	for piece: String in _kit[APT]:
		if piece.begins_with("wall_door_centered_small_") and _kit[APT].has(piece.trim_prefix("wall_")):
			var back := xf.translated_local(Vector3(0.0, 0.0, -ShopBay.ROOM_BACK))
			_place(block, APT, piece, back)
			_place(block, APT, piece.trim_prefix("wall_"), back)
			return


var _fe_cache: Dictionary = {}


func _fire_escape_mesh(node: String) -> Mesh:
	if _fe_cache.has(node):
		return _fe_cache[node]
	var ps: PackedScene = load(AssetLib.MODEL_DIR % ["modular_fire_escape", "modular_fire_escape"])
	var root: Node = ps.instantiate()
	var mesh: Mesh = null
	for c: Node in root.get_children():
		if c is MeshInstance3D and String(c.name) == node:
			mesh = (c as MeshInstance3D).mesh
	root.free()
	_fe_cache[node] = mesh
	return mesh


func _build_fence(r: Rect2, partial: bool) -> void:
	# [world2] Broken chain-link runs along a lot's edges: a few panels standing, then a gap where
	# the fence is down, so a lot is never boxed in. Each standing run gets one thin box collider.
	var mat: StandardMaterial3D = Mats.metal("steel")
	var parts: Array = []
	if _prop_body == null:
		_prop_body = PropColliders.body(self, "StreetProps")
	var edges: Array = [[r.position, Vector2(r.end.x, r.position.y)], [r.position, Vector2(r.position.x, r.end.y)]]
	if not partial:
		edges.append([Vector2(r.end.x, r.position.y), r.end])
	for e: Array in edges:
		var a: Vector2 = e[0]
		var bb: Vector2 = e[1]
		var n: int = int(a.distance_to(bb) / 2.5)
		var k: int = _rng.randi_range(0, 2)  # start a little way in: corners stay open
		while k < n:
			var run: int = mini(_rng.randi_range(1, 3), n - k)
			var p0: Vector2 = a.lerp(bb, float(k) / n)
			var p1: Vector2 = a.lerp(bb, float(k + run) / n)
			if _wet(p0.x, p0.y) or _wet(p1.x, p1.y) or (road_clear.is_valid() and road_clear.call((p0 + p1) * 0.5, p0.distance_to(p1) * 0.5)):
				k += run + 2
				continue
			for q: int in run + 1:
				var p: Vector2 = a.lerp(bb, float(k + q) / n)
				parts.append(ProcMesh.part(ProcMesh.cyl(0.03, 0.03, 1.8, 6), ProcMesh.xf(Vector3(p.x, 0.9, p.y), Vector3(_rng.randf_range(-4, 4), 0, _rng.randf_range(-4, 4)))))
			var mid: Vector2 = (p0 + p1) * 0.5
			var len_: float = p0.distance_to(p1)
			var horiz: bool = absf(a.y - bb.y) < 0.01
			for y: float in [1.78, 0.9]:
				parts.append(ProcMesh.part(ProcMesh.cyl(0.02, 0.02, len_, 6), ProcMesh.xf(Vector3(mid.x, y, mid.y), Vector3(0, 0, 90) if horiz else Vector3(90, 0, 0))))
			# Chain-link suggested by a diagonal lattice of thin wires.
			for q: int in int(len_ / 0.6):
				var t0: float = float(q) / int(len_ / 0.6)
				var t1: float = minf(t0 + 0.6 / len_, 1.0)
				var x0: Vector2 = p0.lerp(p1, t0)
				var x1: Vector2 = p0.lerp(p1, t1)
				var d3 := Vector3(x1.x - x0.x, 1.6, x1.y - x0.y)
				var c3 := Vector3((x0.x + x1.x) * 0.5, 0.88, (x0.y + x1.y) * 0.5)
				parts.append(ProcMesh.part(ProcMesh.cyl(0.006, 0.006, d3.length(), 3), Transform3D(_align_y(d3), c3)))
				var d4 := Vector3(x0.x - x1.x, 1.6, x0.y - x1.y)
				parts.append(ProcMesh.part(ProcMesh.cyl(0.006, 0.006, d4.length(), 3), Transform3D(_align_y(d4), c3)))
			PropColliders.add_run(_prop_body, Vector3(p0.x, 0, p0.y), Vector3(p1.x, 0, p1.y), 1.8, 0.16)
			k += run + _rng.randi_range(2, 3)  # the gap: two or three panels down
	_static.merge(MeshData.of(ProcMesh.merged_arrays(parts)), Transform3D.IDENTITY, mat, true, Vector3(r.get_center().x, 0, r.get_center().y))  # [deck]


## Basis whose Y axis points along d (for rods between two points).
static func _align_y(d: Vector3) -> Basis:
	var y: Vector3 = d.normalized()
	var x: Vector3 = y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return Basis(x, y, x.cross(y))


# --- Street furniture ---------------------------------------------------------------

## The bent casings have no original bulb. Their colliders already stand
## upright on the foot, so remove only the roll and fit glass in one
## shared batch. Ordinary powered lamps, pools and real lights stay put.
func _bind_lanterns(props: Array[GeometryInstance3D]) -> void:
	var casing := StreetLantern.casing()
	var glass := FacadeBatch.new()
	for node: GeometryInstance3D in props:
		var frames: Array
		if node is MultiMeshInstance3D and node.multimesh.mesh == casing:
			frames = node.get_meta("inst_xf")
		elif node is MeshInstance3D and node.mesh == casing:
			frames = [node.transform]
		else:
			continue
		for i: int in frames.size():
			var xf: Transform3D = frames[i]
			if xf.basis.y == Vector3.UP:
				continue
			var key := layout.block_key_at(xf.origin.x, xf.origin.z)
			var clean := Transform3D(Basis.looking_at(-xf.basis.z), xf.origin)
			if not _bent.has(key):
				_bent[key] = []
			_bent[key].append({"node": node, "slot": i, "broken": xf, "clean": clean})
			_reserve(glass, key, clean.translated_local(Vector3.UP * StreetLantern.HEAD_Y))
	if glass.slots.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = StreetLantern.panes()
	mm.instance_count = glass.slots.size()
	mm.visible_instance_count = 0
	for i: int in mm.instance_count:
		mm.set_instance_color(i, Color(1.0, 0.64, 0.27))
	glass.mesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/street_glass.gdshader")
	mat.set_shader_parameter("power", 1.0)
	var panes := MultiMeshInstance3D.new()
	panes.name = "RepairedLanterns"
	panes.multimesh = mm
	panes.material_override = mat
	panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panes.visibility_range_end = 200.0
	panes.visibility_range_end_margin = StreetDressing.VIS_MARGIN
	panes.set_meta("inst_xf", glass.shown)
	add_child(panes)


## [deck] Street props are instanced per model and 72 m cell (MeshBatch); collision stays as
## plain StaticBody3D nodes with the same transform.
func _mesh_prop(model: String, pos: Vector3, yaw: float, collide: bool, scl: float = 1.0, roll: float = 0.0, post_limit: float = INF) -> bool:
	if _wet(pos.x, pos.z) or (collide and road_clear.is_valid() and road_clear.call(Vector2(pos.x, pos.z), 1.6)):
		return false
	var mesh: Mesh
	if model == "street_lamp":
		mesh = StreetLantern.casing()
	else:
		mesh = AssetLib.lite(AssetLib.model_part(model.get_slice("::", 0), model.get_slice("::", 1)) if "::" in model else AssetLib.model_mesh(model), 2500)
	var xf := Transform3D(Basis.from_euler(Vector3(0.0, yaw, roll)) * Basis.from_scale(Vector3.ONE * scl), pos)
	# [v5load] Props that lie on the ground (manhole covers, grates: under 12 cm tall) cast no shadow.
	_props.instance(mesh, xf, null, mesh.get_aabb().size.y * scl >= 0.12 or DevHooks.has("no-shadow-trim"))
	if collide:
		# [world2] One shared PROP body, shared shapes; lamp posts get a slim post (their heads and
		# arms are overhead), everything else a box of its bounds.
		if _prop_body == null:
			_prop_body = PropColliders.body(self, "StreetProps")
		var aabb: AABB = mesh.get_aabb()
		var rot := Basis.from_euler(Vector3(0.0, yaw, roll))
		if "lamp" in model:
			# [v6feel] A round pole (a 0.3 m box's corners caught Lumi and narrowed the gap to walls).
			PropColliders.add_cyl(_prop_body, pos, 0.12, minf(post_limit, aabb.end.y * scl))
		else:
			PropColliders.add_box(_prop_body, Transform3D(rot, pos + rot * (aabb.get_center() * scl)), Vector3(maxf(aabb.size.x, 0.2), aabb.size.y, maxf(aabb.size.z, 0.2)) * scl * 0.9)
	return true


## Where the street's small moments can happen (planet/bellford/street_wakes.gd): the near whole houses'
## doors and windows of the first two floors {xf (the bay's start, +z out), piece, mesh, house},
## their fire escapes, and the hydrants (+z over the kerb).
var fronts: Array[Dictionary] = []
var escapes: Array[Vector2] = []
var hydrants: Array[Transform3D] = []


func _note_front(kit: String, piece: String, xf: Transform3D, house: Rect2) -> void:
	if (_kit[kit] as Dictionary).has(piece):
		fronts.append({"xf": xf, "piece": piece, "mesh": _kit[kit][piece], "house": house})


## [world3] Street lamp heads, [Transform3D, Color]: dead bulbs that StreetPower lights by hex.
var lamp_bulbs: Array = []


func _build_street_props() -> void:
	var lamp_spacing: float = 18.0
	var n: int = int(layout.extent / CityLayout.PITCH)
	var half: float = CityLayout.PITCH * 0.5
	var walk_mid: float = half - CityLayout.ROAD_W * 0.5 - CityLayout.WALK_W * 0.5
	for bx: int in range(-n, n + 1):
		for bz: int in range(-n, n + 1):
			await BuildBudget.check("city:street props")
			var c := Vector2(bx, bz) * CityLayout.PITCH
			if c.length() > (prop_radius if prop_radius < INF else layout.extent):  # [v3city]
				continue
			if prop_radius < INF and not layout.blocks.has(Vector2i(bx, bz)):
				continue  # [v3city] a globe town's dropped blocks (off the pad)
			var near: bool = maxi(absi(bx), absi(bz)) <= prop_ring  # [v3city]
			if not near:
				continue
			# Lamps and poles on two sidewalks of each block.
			var posts: Array[Vector2] = []
			for side: int in 2:
				var count: int = int(CityLayout.PITCH / lamp_spacing)
				for k: int in count:
					var t: float = -half + 6.0 + k * lamp_spacing
					var p: Vector2 = c + (Vector2(t, -walk_mid - 0.6) if side == 0 else Vector2(walk_mid + 0.6, t))
					var yaw: float = PI if side == 0 else -PI * 0.5
					if _rng.randf() < 0.75 and not _wet(p.x, p.y):  # [v3city]
						# street_lamp_02 is a wall bracket. Keep its seeded collision
						# height for existing routes but stand every street bulb on a post.
						var post_limit: float = 1.280118 if _rng.randf() < 0.5 else INF
						var lamp_yaw: float = yaw + _rng.randf_range(-0.05, 0.05)
						var lean: float = _rng.randf_range(-0.15, 0.15) if _rng.randf() < 0.15 else 0.0  # leaning, half-collapsed
						if lean == 0.0 and fmod(absf(p.x * 0.37 + p.y * 0.61), 1.0) < 0.2:
							lean = 0.2 if p.x > p.y else -0.18  # [world3] more of them bent (own hash: the RNG stays as it was)
						var foot := Vector3(p.x, _walk_h(), p.y)
						var placed := _mesh_prop("street_lamp", foot, lamp_yaw, near, 1.0, lean, post_limit)
						if not placed:
							continue
						posts.append(p)
						if lean == 0.0:
							var head := Transform3D(Basis(Vector3.UP, lamp_yaw), foot + Vector3.UP * StreetLantern.HEAD_Y)
							lamp_bulbs.append([head, Color(1.0, 0.64, 0.27)])
			var q: Vector2 = c + Vector2(_rng.randf_range(-half + 5, half - 5), -walk_mid + 0.7)
			if _mesh_prop("fire_hydrant::fire_hydrant_aged", Vector3(q.x, _walk_h(), q.y), _rng.randf() * TAU, true):
				hydrants.append(Transform3D(Basis(Vector3.UP, PI), Vector3(q.x, _walk_h(), q.y)))
			# Seat the cover in the running lane, clear of the painted centre line.
			var m: Vector2 = c + Vector2(_rng.randf_range(-6, 6), half - 1.1)
			_mesh_prop("water_manhole_cover", Vector3(m.x, 0.005, m.y), _rng.randf() * TAU, false)
			if _rng.randf() < 0.4:
				var u: Vector2 = c + Vector2(walk_mid + 0.5, _rng.randf_range(-half + 4, half - 4))
				# Leave walking room beside leaning posts too. Keep the original
				# position draw so a skipped box never rerolls the next street.
				if not posts.any(func(post: Vector2) -> bool: return post.distance_to(u) < 1.6):
					_mesh_prop("utility_box_01", Vector3(u.x, _walk_h(), u.y), -PI * 0.5, true)
			if _rng.randf() < 0.1:
				var pp: Vector2 = c + Vector2(_rng.randf_range(-half + 4, half - 4), walk_mid + 0.3)
				_mesh_prop("korean_public_payphone_01", Vector3(pp.x, _walk_h(), pp.y), 0.0, true)


# --- Skyline ------------------------------------------------------------------------

func _build_skyline() -> void:
	# Far city: real building silhouettes (windows, floor bands, grime) in sun-faded facade colours,
	# with setbacks, rooftop water tanks, masts and AC boxes, a few broken tops. They fade into haze.
	var facades: Array = [["painted_concrete", Color(0.86, 0.78, 0.66)], ["brick_wall_02", Color(0.9, 0.82, 0.76)],
		["red_brick", Color(0.88, 0.72, 0.66)], ["factory_wall", Color(0.8, 0.82, 0.8)], ["painted_concrete", Color(0.7, 0.8, 0.82)],
		["painted_concrete", Color(0.92, 0.86, 0.72)], ["concrete_wall_008", Color(0.78, 0.76, 0.74)]]
	var mats: Array[ShaderMaterial] = []
	for i: int in facades.size():
		var m := ShaderMaterial.new()
		m.shader = preload("res://art/shaders/building_far.gdshader")
		m.set_shader_parameter("wall_alb", AssetLib.tex(facades[i][0], "diff"))
		m.set_shader_parameter("wall_nrm", AssetLib.tex(facades[i][0], "nor_gl"))
		m.set_shader_parameter("tint", facades[i][1] * look_tint)  # [worlds2]
		m.set_shader_parameter("seed", 3.1 + float(i) * 0.61)
		mats.append(m)
	var roof_mat: StandardMaterial3D = AssetLib.pbr_material("concrete_wall_008", 0.2, Color(0.55, 0.53, 0.5), true)
	var rust_mat: StandardMaterial3D = AssetLib.pbr_material("rusty_metal_02", 0.5, Color(0.9, 0.85, 0.8), true)
	var r0: float = layout.extent + 20.0
	# [deck] Batched: far-shader masses merge per material (the shader is world-space), roof
	# props instance per mesh (their triplanar materials are object-space). ~700 nodes -> ~20.
	# Four quadrant cells keep frustum culling useful.
	var batch := MeshBatch.new()
	batch.cell = r0 + 200.0
	var tank_mesh: Mesh = ProcMesh.cyl(1.6, 1.6, 3.0, 12)
	var leg_mesh: Mesh = ProcMesh.cyl(0.12, 0.12, 2.2, 5)
	var ac_mesh: Mesh = ProcMesh.box(Vector3(2.0, 1.2, 1.6))
	# Unique-size slabs and masts merge with world-space triplanar copies (same texture scale; at
	# 200+ m in haze only the projection's phase differs).
	var roof_w: StandardMaterial3D = roof_mat.duplicate()
	roof_w.uv1_world_triplanar = true
	var rust_w: StandardMaterial3D = rust_mat.duplicate()
	rust_w.uv1_world_triplanar = true
	for i: int in 90:
		if i % 10 == 9:
			await BuildBudget.check("city:skyline")
		var ang: float = TAU * i / 90.0 + _rng.randf_range(-0.03, 0.03)
		var dist: float = r0 + _rng.randf_range(0.0, 170.0)
		var w: float = _rng.randf_range(14.0, 28.0)
		var d: float = w * _rng.randf_range(0.7, 1.2)
		var h: float = roundf(_rng.randf_range(24.0, 110.0) / 3.0) * 3.0
		var root := Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), Vector3(cos(ang) * dist, -1.0, sin(ang) * dist))
		var at := func(p: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
			return root * Transform3D(Basis.from_euler(rot), p)
		var mat: ShaderMaterial = mats[_rng.randi() % mats.size()]
		var y: float = 0.0
		var cw: float = w
		var cd: float = d
		var tiers: int = 1 + (_rng.randi() % 3 if h > 50.0 else 0)
		for t: int in tiers:
			var th: float = h / float(tiers) * (1.2 if t == 0 else 0.9)
			batch.merge(ProcMesh.box(Vector3(cw, th, cd)), at.call(Vector3(0, y + th * 0.5, 0)), mat, false)
			y += th
			cw *= _rng.randf_range(0.65, 0.85)
			cd *= _rng.randf_range(0.65, 0.85)
		# Roof: parapet slab plus clutter.
		batch.merge(ProcMesh.box(Vector3(cw / 0.75 * 0.98, 0.6, cd / 0.75 * 0.98)), at.call(Vector3(0, y + 0.3, 0)), roof_w, false)
		if _rng.randf() < 0.6:
			var tp := Vector3(_rng.randf_range(-cw, cw) * 0.25, y + 3.6, _rng.randf_range(-cd, cd) * 0.25)
			batch.instance(tank_mesh, at.call(tp), rust_mat, false)
			for k: int in 4:
				batch.instance(leg_mesh, at.call(tp + Vector3((1.0 if k % 2 == 0 else -1.0) * 1.1, -2.6, (1.0 if k < 2 else -1.0) * 1.1)), rust_mat, true)
		if _rng.randf() < 0.45:
			var mh: float = _rng.randf_range(5.0, 14.0)
			var mast_mesh: Mesh = ProcMesh.cyl(0.15, 0.3, mh, 6)
			batch.merge(mast_mesh, at.call(Vector3(_rng.randf_range(-cw, cw) * 0.3, y + mh * 0.5, _rng.randf_range(-cd, cd) * 0.3)), rust_w, true)
		for k: int in _rng.randi() % 4:
			batch.instance(ac_mesh, at.call(Vector3(_rng.randf_range(-cw, cw) * 0.35, y + 1.2, _rng.randf_range(-cd, cd) * 0.35)), roof_mat, false)
		if _rng.randf() < 0.18:
			# Broken top: a tilted slab of the last floor.
			batch.merge(ProcMesh.box(Vector3(cw * 0.6, 4.0, cd * 0.5)), at.call(Vector3(cw * 0.15, y + 1.2, 0), Vector3(0.0, 0.0, _rng.randf_range(0.25, 0.5))), mat, true)
	var sky := Node3D.new()
	sky.name = "Skyline"
	add_child(sky)
	batch.flush(sky)

extends GutTest
## The first shoots use the same positions before and after a patch is fully cleaned.
## They neither alter the cleanup ledger nor raise a block's power or restoration level.


func test_partial_cleanup_only_grows_pioneers_on_playable_land() -> void:
	var last: float = 0.0
	for i: int in 11:
		var left: float = 1.0 - float(i) / 10.0
		var k: float = CellVerdure.sprout_share(PlanetData.State.JUNK, left, SphereCells.F_SITE)
		assert_gte(k, last)
		if i < 3:
			assert_eq(k, 0.0)
		elif i == 6:
			assert_between(k, 0.2, 0.95)
		assert_eq(CellVerdure.sprout_share(PlanetData.State.WATER, left, 0), 0.0)
		assert_eq(CellVerdure.sprout_share(PlanetData.State.JUNK, left, SphereCells.F_HUB), 0.0)
		last = k
	assert_eq(last, 1.0)
	assert_eq(last, CellVerdure.sprout_share(PlanetData.State.CLEAN, 0.0, 0))


func test_the_final_pickup_keeps_the_same_shoots_until_the_lawn_grows() -> void:
	var grid := SphereGrid.new()
	grid.generate(2)
	grid.radius_m = SphereGrid.radius_for(2, 10.0)
	var v := CellVerdure.new()
	autofree(v)
	v.grid = grid
	v.terrain = SphereTerrain.new(grid)
	v.cells = SphereCells.new(grid.cell_count())
	v.cells.cell_changed.connect(v._on_cell)
	v._zone[3] = 0
	v._kind("weed", 2, null, false)
	v._kind("grass_lod", 2, null, false)
	# Two shoots on the leading edge of a drift, with a dormant flower and fern.
	var xf: Array[Transform3D] = []
	for i: int in 4:
		xf.append(Transform3D(Basis.IDENTITY, Vector3(i, 0, 1)))
	v._cache[3] = {"xf": xf, "m": PackedFloat32Array([0.06, 0.06, 0.06, 0.06]),
		"dr": PackedFloat32Array([0.9, 0.9, 0.9, 0.9]), "rnd": PackedFloat32Array([0.1, 0.1, 0.1, 0.1]),
		"cls": PackedByteArray([CellVerdure.C_FLOWER, CellVerdure.C_WEED, CellVerdure.C_FERN, CellVerdure.C_GRASS]),
		"slots": 0, "done": true, "small": true}
	v.cells.set_junk(3, 0.12)
	assert_true(v._todo.has(3))
	assert_true(v._write_block(3))
	assert_eq(v.cells.state[3], PlanetData.State.JUNK)
	assert_eq(v.cells.green[3], 0)
	assert_eq(v._shown.get(3, 0), 2)
	var slots: Dictionary = v._inst.get(3, {}).duplicate(true)
	v.cells.set_junk(3, 0.0)
	assert_true(v._write_block(3))
	assert_eq(v.cells.green[3], 0, "the ground has only just started recovering")
	assert_eq(v._inst.get(3, {}), slots)
	v._zone[3] = 2
	assert_true(v._write_block(3))
	assert_false(v._inst.has(3), "small shoots are released outside the near ring")


func test_kerb_trees_and_grass_avoid_only_the_bollards_that_were_placed() -> void:
	var site: VerdanceSite = autofree(VerdanceSite.new())
	site.layout = CityLayout.new(4471, VerdanceSite.START_EXTENT)
	var street := StreetFurniture.new()
	site.add_child(street)
	site.furniture = street
	street._body = PropColliders.body(street)
	street._rng.seed = 4471
	var post := Vector2(43.5, 49.0)
	var tree := Vector2(post.x, CityLayout.PITCH + TownGreen.KERB - TownGreen.PIT_IN)
	var clear := TownGreen.context_of(site)
	assert_true(TownGreen.free_at(site.layout, clear, [], [], tree, 2.6, true))
	street._bollard(post)
	street.road_clear = func(_p: Vector2, _radius: float) -> bool: return true
	street._bollard(post + Vector2.LEFT * 5.0)
	var ctx := TownGreen.context_of(site)
	assert_false(TownGreen.free_at(site.layout, ctx, [], [], tree, 2.6, true))
	assert_false(TownGreen.free_at(site.layout, ctx, [], [], post, 0.85, false))
	assert_true(TownGreen.free_at(site.layout, ctx, [], [], tree + Vector2.LEFT * 5.0, 2.6, true))
	assert_true(street.obstacles.is_empty(), "regrowth leaves the seeded parking pass unchanged")


func test_street_pots_follow_soil_height_quality_and_their_own_patch() -> void:
	var layout := CityLayout.new(4471, VerdanceSite.START_EXTENT)
	var key := Vector2i(1, 1)
	var dress := StreetDressing.new()
	autofree(dress)
	dress.kit_yard = true
	dress._rng.seed = 42
	dress._pot(Vector3(36, CityLayout.CURB_H, 48), true)
	dress._pot(Vector3(2, 0, 4))
	assert_eq(dress.shop_pots.size(), 1, "leave level-dependent yard pots alone")
	var pot: Transform3D = dress.shop_pots[0]
	assert_almost_eq(pot.origin.y, TownGreen.WALK_Y, 0.001)
	assert_eq(pot, dress._pots[0][0], "use the instance's own rotation, scale and origin")
	var pots: Dictionary = {}
	pots[key] = [pot]
	var high: int = 0
	for q: int in [3, 0]:
		var ctx := {"density": TownGreen.density_for(q), "pots": pots}
		var plan := TownGreen.Plan.new()
		plan.rng.seed = 4471
		TownGreen.run_job(["pots"], layout, key, ctx, [], [], plan, Callable())
		assert_gt(plan.p.size(), 1)
		if q == 3:
			high = plan.p.size()
		else:
			assert_lte(plan.p.size(), high)
		for i: int in plan.p.size():
			var local: Vector3 = pot.affine_inverse() * plan.p[i]
			assert_between(local.y, 0.325, 0.345)
			assert_lt(Vector2(local.x, local.z).length(), 0.19)
			assert_eq(plan.cls[i], TownGreen.S_POT)
			assert_true(TownGreen.look(plan.cls[i], 0.0, 5.0, plan.rnd[i], plan.vr[i], 0, plan.lim[i]).is_empty())
			var grown := TownGreen.look(plan.cls[i], 3.0, 0.0, plan.rnd[i], plan.vr[i], 0, plan.lim[i])
			assert_false(grown.is_empty())
			assert_true(grown[0] == "fern" if i == 0 else grown[0] in TownGreen.STREET_FLOWERS)
			assert_true(TownGreen.look(plan.cls[i], 5.0, 5.0, plan.rnd[i], plan.vr[i], 2, plan.lim[i]).is_empty())


func test_curled_kerb_leaves_root_in_the_joint_within_the_grass_budget() -> void:
	var tuft := TownGreen.KerbFoliage.tuft()
	assert_same(tuft, TownGreen.KerbFoliage.tuft())
	assert_eq(tuft.get_surface_count(), 1)
	assert_lte(tuft.get_faces().size(), FloraKit.mesh("grass_a").get_faces().size())
	var data := tuft.surface_get_arrays(0)
	var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var tones: PackedColorArray = data[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	assert_eq(tones.size(), vertices.size())
	assert_eq(uv.size(), vertices.size())
	var fixed := 0
	var wind := 0
	for i: int in vertices.size():
		assert_gte(vertices[i].y, 0.0)
		if vertices[i].y < 0.01:
			assert_eq(tones[i].r, 0.0, "gusts leave the root anchored")
			fixed += 1
		elif tones[i].r > 0.05:
			wind += 1
	assert_gt(fixed, 4)
	assert_gt(wind, fixed)
	assert_eq(TownGreen.look(TownGreen.S_GRASS, 2.0, 0.0, 0.4, 0, 1)[0], "grass_lod")


func test_slab_shoots_follow_actual_mortar_lines_in_site_metres() -> void:
	var layout := CityLayout.new(4471, VerdanceSite.START_EXTENT)
	var ctx := {"density": 1.0, "town_r": 200.0, "hash": {}}
	var plan := TownGreen.Plan.new()
	plan.rng.seed = 4471
	for key: Vector2i in [Vector2i(-1, 1), Vector2i(1, 0), Vector2i(0, -1)]:
		for side: int in 4:
			TownGreen.run_job(["cracks", side], layout, key, ctx, [], [], plan, Callable())
	var aligned := 0
	var walk := 0
	for p: Vector3 in plan.p:
		if not is_equal_approx(p.y, TownGreen.WALK_Y):
			continue
		walk += 1
		if minf(absf(snappedf(p.x, TownRoad.SLAB_M) - p.x), absf(snappedf(p.z, TownRoad.SLAB_M) - p.z)) < 0.026:
			aligned += 1
	assert_gt(walk, 25)
	assert_gt(float(aligned), walk * 0.55, "most growth follows joints, with a few diagonal cracks")
	var mat := TownRoad.material(null, 1, true, 4471)
	assert_eq(mat.get_shader_parameter("walk_ring"), Vector4(CityLayout.PITCH, TownGreen.KERB, TownGreen.INNER, TownRoad.SLAB_M))


func test_moss_and_first_blades_stay_on_the_pavement_at_every_size() -> void:
	var mat := TownGreen.KerbFoliage.mat()
	assert_same(mat, TownGreen.KerbFoliage.mat())
	assert_eq(mat.get_faces().size(), FloraKit.mesh("moss").get_faces().size())
	var moss := mat.get_aabb()
	var blades := TownGreen.KerbFoliage.tuft().get_aabb()
	for h: float in [0.015, 0.11, 0.24, 0.55, 1.0]:
		var raised := TownGreen.root_offset(TownGreen.S_MOSS, h)
		assert_almost_eq(raised + moss.get_center().y * h, 0.004, 0.0001)
		var base := TownGreen.root_offset(TownGreen.S_GRASS, h)
		assert_lte(base + blades.position.y * h, 0.0)
		assert_gt(base + blades.end.y * h, h * 0.9)
		assert_eq(TownGreen.root_offset(TownGreen.S_POT, h), 0.0)


func test_verdance_greens_while_the_first_block_is_still_in_view() -> void:
	var saved := LifeCfg.planet_id
	LifeCfg.use_planet("verdance")
	CellVerdure.configure()
	var cells := SphereCells.new(6)
	var grass: CellVerdure = autofree(CellVerdure.new())
	grass.cells = cells
	cells.cell_changed.connect(grass._on_cell)
	cells.set_junk(3, 0.0)
	var clean := CellVerdure.TARGET[1]
	var duration := clean / CellVerdure.GROW_PER_S
	assert_eq(cells.green[3], 0)
	for k in 7:
		grass.step(0.5)
	assert_between(float(cells.green[3]) / 255.0, clean * 0.75, clean * 0.85)
	assert_eq(cells.level[3], 0, "the physical growth of plants still controls levels")
	grass.step(duration - 3.6)
	assert_true(grass.growing(3), "the first green hasn't advanced the end of the clean stage")
	grass.step(0.2)
	assert_false(grass.growing(3))
	assert_almost_eq(CellVerdure.next_green(0, duration + 7.0, clean), clean + 7.0 * CellVerdure.GROW_PER_S, 0.00001)
	assert_almost_eq(CellVerdure.next_green(clean, 3.0, clean), clean + 3.0 * CellVerdure.GROW_PER_S, 0.00001)
	LifeCfg.use_planet("testworld")
	CellVerdure.configure()
	assert_almost_eq(CellVerdure.next_green(0, 3.0, clean), 3.0 * CellVerdure.GROW_PER_S, 0.00001, "each world sets its own rhythm")
	LifeCfg.use_planet(saved)
	CellVerdure.configure()


func test_grass_grows_in_patches_at_a_clean_kerb_and_stays_as_the_meadow_fills() -> void:
	var first := 0
	var mature := 0
	for i: int in 100:
		var mask := float(i) / 100.0
		var phase := 0.0
		for stage: float in [0.0, 0.25, 0.5, 0.8, 1.0, 1.5, 2.0, 3.0, 5.0]:
			var k := TownGreen.verge_stage(stage, mask)
			assert_gte(k, phase)
			phase = k
			var blade := TownGreen.look(TownGreen.S_VERGE, k, stage, fmod(mask * 13.4, 1.0), 0, 0)
			if stage == 0.0:
				assert_true(blade.is_empty())
			elif stage == 0.8 and not blade.is_empty():
				first += 1
			elif stage == 5.0 and not blade.is_empty():
				mature += 1
	assert_between(first, 15, 70)
	assert_eq(mature, 100)


func test_growth_reaches_both_yard_kerbs_and_leaves_the_shop_verge_alone() -> void:
	for side: int in 4:
		var axis := TownGreen.side_axes(side)[0]
		var dir := Vector3(axis.x, 0, axis.y)
		var base := Vector3.UP * TownGreen.ROAD_Y
		var near_side := TownGreen.KERB + 0.05
		assert_true(TownGreen.yard_street(base + dir * near_side))
		assert_true(TownGreen.yard_street(base + dir * (CityLayout.PITCH - near_side)))
		assert_false(TownGreen.yard_street(base + dir * (CityLayout.PITCH + near_side)))
		assert_false(TownGreen.yard_street(Vector3.UP * TownGreen.WALK_Y + dir * near_side))


func test_the_yard_gutter_spreads_on_its_own_cleared_hex_without_replacing_shoots() -> void:
	var tg: TownGreen = autofree(TownGreen.new())
	tg.site = autofree(VerdanceSite.new())
	tg.site.layout = CityLayout.new(4471, VerdanceSite.START_EXTENT)
	tg.grid = SphereGrid.new()
	tg.grid.generate(2)
	var up := tg.grid.centers[3]
	tg._xf = Transform3D(SphereGrid.frame(up), up * SphereGrid.radius_for(2, 10.0))
	tg.cells = SphereCells.new(tg.grid.cell_count())
	tg.cells.cell_changed.connect(tg._on_cell)
	tg.cells.green_changed.connect(tg._on_cell)
	tg._lumi = Vector2.ZERO
	tg._ctx = {"seed": 4471}
	for mesh_name: String in ["moss", "grass_a", "weed"]:
		tg._kind(mesh_name, 80, null, false)
	var b := TownGreen.Block.new()
	b.jobs = [["cells"], ["kerb", 2, 0], ["kerb", 2, 1]]
	tg._blocks.append(b)
	assert_true(tg._plan_step(0, b, Time.get_ticks_usec() + 1000000))
	assert_gt(b.p.size(), 20)
	var ci := b.cell[10]
	for i: int in b.p.size():
		var p := b.p[i]
		assert_eq(b.cell[i], tg.grid.cell_at_exact(tg._xf * Vector3(p.x, 0.0, p.z)))
	tg.cells.set_junk(ci, 0.15)
	tg._drain(Time.get_ticks_usec() + 1000000)
	var before: Array = b.sz.duplicate()
	var slots: Array = b.sl.duplicate()
	tg.cells.set_junk(ci, 0.0)
	tg._drain(Time.get_ticks_usec() + 1000000)
	assert_eq(b.sz, before, "the last item leaves the first shoots intact")
	tg.cells.set_green(ci, roundi(0.8 * CellVerdure.TARGET[1] * 255.0))
	tg._drain(Time.get_ticks_usec() + 1000000)
	var grown := 0
	for i: int in b.p.size():
		if b.cell[i] != ci:
			assert_eq(b.sk[i], -1, "no growth across the boundary")
		elif slots[i] >= 0:
			assert_eq(b.sl[i], slots[i])
			assert_gte(b.sz[i], float(before[i]))
			if b.sz[i] > float(before[i]) * 1.08:
				grown += 1
	assert_gt(grown, 4)
	tg.cells.set_state(ci, PlanetData.State.WATER)
	tg._drain(Time.get_ticks_usec() + 1000000)
	assert_eq(b.sk.count(-1), b.p.size())


## Leaf tips stuck up through the yard's slabs: the cells had picked their spots before the base stood.
func test_a_base_coming_up_makes_the_cells_round_it_choose_their_spots_again() -> void:
	var grid := SphereGrid.new()
	grid.generate(2)
	grid.radius_m = SphereGrid.radius_for(2, 10.0)
	var v: CellVerdure = autofree(CellVerdure.new())
	v.grid = grid
	v.terrain = SphereTerrain.new(grid)
	v.cells = SphereCells.new(grid.cell_count())
	var here: int = 3
	var far: int = 0
	for c: int in grid.cell_count():
		if grid.centers[c].distance_to(grid.centers[here]) > grid.centers[far].distance_to(grid.centers[here]):
			far = c
	v.cells.flags[here] |= SphereCells.F_SITE
	v.cells.flags[far] |= SphereCells.F_SITE
	v._cache[here] = {}
	v._cache[far] = {}
	v._choose_again(grid.centers[here], 4.0, true)
	assert_false(v._cache.has(here))
	assert_true(v._todo.has(here))
	assert_true(v._cache.has(far), "a cell far from the base keeps its plants")

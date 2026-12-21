extends GutTest
## [greening] A town's streets green up as its blocks are cleaned (plants/town_green.gd): what each
## spot shows at each stage, that it grows in without a pop, and where the spots lie (never in a
## walkway, a road, a building or the street furniture).

const SMALL: Array[int] = [TownGreen.S_MOSS, TownGreen.S_GRASS, TownGreen.S_WEED, TownGreen.S_FERN, TownGreen.S_FLOWER, TownGreen.S_VERGE]


## How big a plant looks: the moss card's footprint, else the cube root of its box.
func _size(a: Array) -> float:
	if a.is_empty():
		return 0.0
	var s: Vector3 = a[1]
	return sqrt(s.x * s.z) if a[0] == "moss" else pow(s.x * s.y * s.z, 1.0 / 3.0)


func _shows(cls: int, k: float, st: float, zone: int = 0) -> int:
	var n: int = 0
	for i: int in 50:
		if not TownGreen.look(cls, k, st, (i + 0.5) / 50.0, i % 7, zone).is_empty():
			n += 1
	return n


func test_nothing_grows_on_fresh_or_dirty_ground() -> void:
	for m: float in [0.0, 0.3, 0.7, 1.0]:
		assert_eq(TownGreen.local_stage(0.0, m), 0.0, "a just-cleaned cell shows nothing yet, whatever its patch")
	for cls: int in SMALL:
		assert_eq(_shows(cls, 0.0, 0.0), 0, "class %d on bare ground" % cls)
	assert_eq(_shows(TownGreen.S_TREE, 0.0, 0.0), 0)
	assert_eq(_shows(TownGreen.S_BUSH, 0.0, 0.0), 0)


func test_the_street_greens_in_order_moss_then_verges_then_trees() -> void:
	# Swept (the block's ground at Clean, stage about 1): moss and blades in the joints only.
	assert_gt(_shows(TownGreen.S_MOSS, 1.1, 1.0), 20, "moss along the kerb")
	assert_gt(_shows(TownGreen.S_GRASS, 1.4, 1.0), 5, "the first blades")
	assert_eq(_shows(TownGreen.S_VERGE, 1.2, 1.0), 0, "no verge yet")
	assert_eq(_shows(TownGreen.S_FLOWER, 1.2, 1.0), 0, "no flowers yet")
	assert_eq(_shows(TownGreen.S_TREE, 1.2, 1.2), 0, "no trees yet")
	# Clean and greening (Grassy, stage 2+): the verges close; still no trees.
	assert_gt(_shows(TownGreen.S_VERGE, 2.6, 2.4), 25, "verges")
	assert_eq(_shows(TownGreen.S_TREE, 2.4, 2.4), 0)
	assert_eq(_shows(TownGreen.S_BUSH, 2.4, 2.4), 0)
	# Blooming: low flowers and the first saplings.
	assert_gt(_shows(TownGreen.S_FLOWER, 3.6, 3.2), 10, "low flowers")
	assert_gt(_shows(TownGreen.S_TREE, 3.2, 3.2), 10, "saplings")
	# Thriving: every tree spot carries a grown tree, every bush spot a bush.
	assert_eq(_shows(TownGreen.S_TREE, 5.0, 5.0), 50)
	assert_eq(_shows(TownGreen.S_BUSH, 5.0, 5.0), 50)
	for i: int in 10:
		var a: Array = TownGreen.look(TownGreen.S_TREE, 5.0, 5.0, (i + 0.5) / 10.0, [0, 1, 3][i % 3], 1)
		assert_true(str(a[0]).ends_with("_2"), "grown: " + str(a[0]))
		var far: Array = TownGreen.look(TownGreen.S_TREE, 5.0, 5.0, (i + 0.5) / 10.0, [0, 1, 3][i % 3], 4)
		assert_true(str(far[0]).ends_with("_2_lod"), "far twin past LOD_M: " + str(far[0]))


func test_small_plants_stay_by_lumi_and_woody_ones_everywhere() -> void:
	assert_eq(_shows(TownGreen.S_GRASS, 4.0, 4.0, 2), 0, "blades only near")
	assert_gt(_shows(TownGreen.S_VERGE, 4.0, 4.0, 2), 40, "the verges and the moss reach a bit further")
	assert_eq(_shows(TownGreen.S_VERGE, 4.0, 4.0, 3), 0)
	assert_eq(_shows(TownGreen.S_MOSS, 4.0, 4.0, 3), 0)
	assert_eq(_shows(TownGreen.S_TREE, 4.0, 5.0, 4), 50, "trees across the whole town")
	assert_eq(TownGreen.zone_of(Vector2.ZERO, Vector2(3, 3)), 0, "Lumi's own block")
	assert_eq(TownGreen.zone_of(Vector2.ZERO, Vector2(18 + 20, 0)), 1)
	assert_eq(TownGreen.zone_of(Vector2.ZERO, Vector2(18 + 40, 0)), 2)
	assert_eq(TownGreen.zone_of(Vector2.ZERO, Vector2(18 + 200, 0)), 4)
	assert_eq(TownGreen.zone_of(Vector2.ZERO, Vector2(INF, INF)), 4, "Lumi away: woody far twins only")


func test_every_plant_grows_in_by_scale_without_a_pop() -> void:
	for cls: int in SMALL + [TownGreen.S_BUSH, TownGreen.S_PIT]:
		for i: int in 12:
			var rnd: float = (i + 0.5) / 12.0
			var last: float = 0.0
			var first: float = -1.0
			var k: float = 0.0
			while k <= 5.0:
				var sz: float = _size(TownGreen.look(cls, k, k, rnd, i, 0))
				if first < 0.0 and sz > 0.0:
					first = sz
					assert_lte(sz, 0.08, "class %d rnd %.2f comes up as a sprout, a few cm (%.3f)" % [cls, rnd, sz])
				elif last > 0.0:
					assert_lte(absf(sz - last), 0.05, "class %d rnd %.2f: a jump at stage %.2f (%.3f -> %.3f)" % [cls, rnd, k, last, sz])
				last = sz
				k += 0.01
			assert_gt(first, 0.0, "class %d shows at Thriving" % cls)
			assert_lte(first, last * 0.4, "class %d starts small (%.3f of %.3f)" % [cls, first, last])


func _layout() -> CityLayout:
	return CityLayout.new(4471, VerdanceSite.START_EXTENT)


func _ctx(obstacles: Array[Vector2] = [], rects: Array[Rect2] = []) -> Dictionary:
	return {"obstacles": obstacles, "rects": rects, "keep": [] as Array[Vector3], "town_r": 400.0, "seed": 9,
		"hub_block": Vector2i.ZERO, "density": 1.0, "hash": TownGreen.obstacle_hash(obstacles)}


## (along-side distance from the block's middle, across distance) of a site point in its block.
func _local(key: Vector2i, p: Vector3) -> Vector2:
	var l := Vector2(p.x, p.z) - Vector2(key) * CityLayout.PITCH
	return l.abs()


func test_plants_keep_to_joints_verges_and_wall_feet_never_a_road_or_a_building() -> void:
	var lay: CityLayout = _layout()
	var keys: Array[Vector2i] = [Vector2i(1, 1), Vector2i(-1, -1), Vector2i(2, 0), Vector2i(0, 2), Vector2i(1, -1)]
	var counts: Dictionary = {}
	for key: Vector2i in keys:
		var pl: TownGreen.Plan = TownGreen.plan_block(lay, key, _ctx())
		var bl: Dictionary = lay.blocks.get(key, {})
		for i: int in pl.p.size():
			var p: Vector3 = pl.p[i]
			var cl: int = pl.cls[i]
			counts[cl] = int(counts.get(cl, 0)) + 1
			for bd: Dictionary in bl.get("buildings", []):
				assert_false((bd["rect"] as Rect2).has_point(Vector2(p.x, p.z)), "spot %d (class %d) inside a building at %s" % [i, cl, str(p)])
			var l: Vector2 = _local(key, p)
			var out: float = maxf(l.x, l.y)  # how far out from the block's middle (its ring)
			assert_lte(out, TownGreen.KERB + 2.5, "class %d out in the road at %s" % [cl, str(p)])
			match cl:
				TownGreen.S_TREE:
					if int(bl.get("type", -1)) == CityLayout.Block.BUILDINGS:
						assert_between(out, TownGreen.KERB - 1.0, TownGreen.KERB - 0.4, "a street tree stands in the kerb strip, not the walkway: %s" % str(p))
						assert_lte(minf(l.x, l.y), TownGreen.KERB - TownGreen.CORNER_CLEAR + 0.01, "and off the corner's crossing: %s" % str(p))
					assert_gte(pl.lim[i], 0.9, "room for a crown")
					assert_lte(pl.lim[i], TownGreen.wall_room(lay, Vector2(p.x, p.z)) - 0.2, "the crown stays out of the facade")
				TownGreen.S_VERGE:
					assert_between(out, TownGreen.KERB - 1.0, TownGreen.KERB - 0.3, "verge on the kerb side of the sidewalk")
					assert_lte(minf(l.x, l.y), TownGreen.KERB - TownGreen.CORNER_CLEAR + 0.01, "verges keep off the corners")
				TownGreen.S_BUSH:
					assert_true(out < TownGreen.INNER + 1.0, "a bush stands against the wall or inside a lot: %s" % str(p))
	for cl: int in [TownGreen.S_MOSS, TownGreen.S_GRASS, TownGreen.S_VERGE, TownGreen.S_TREE, TownGreen.S_FLOWER]:
		assert_gt(int(counts.get(cl, 0)), 0, "class %d planned" % cl)


func test_plants_keep_off_street_furniture_parked_wrecks_and_the_base() -> void:
	var lay: CityLayout = _layout()
	var key := Vector2i(1, 1)
	var c := Vector2(key) * CityLayout.PITCH
	var obs: Array[Vector2] = []
	for u: float in range(-12, 13, 3):  # lamps and bins all along the north kerb strip
		obs.append(c + Vector2(u, -(TownGreen.KERB - 0.7)))
	var car := Rect2(c + Vector2(-6.0, TownGreen.KERB + 0.2), Vector2(4.6, 2.0))  # a wreck parked by the south kerb
	var rects: Array[Rect2] = [car]
	var ctx: Dictionary = _ctx(obs, rects)
	ctx["keep"] = [Vector3(c.x + 13.0, c.y + 2.0, 4.5)] as Array[Vector3]  # a machine's anchor by the east kerb
	var pl: TownGreen.Plan = TownGreen.plan_block(lay, key, ctx)
	for i: int in pl.p.size():
		var q := Vector2(pl.p[i].x, pl.p[i].z)
		var woody: bool = pl.cls[i] >= TownGreen.S_BUSH
		assert_false(car.has_point(q), "nothing grows through a parked wreck: %s" % str(q))
		for o: Vector2 in obs:
			assert_gte(q.distance_to(o), 2.6 if woody else 0.3, "class %d by a lamp at %s" % [pl.cls[i], str(o)])
		if woody:
			assert_gte(q.distance_to(Vector2(c.x + 13.0, c.y + 2.0)), 4.5, "no tree on a machine's spot")


func test_a_plan_is_the_same_every_time() -> void:
	var lay: CityLayout = _layout()
	var a: TownGreen.Plan = TownGreen.plan_block(lay, Vector2i(1, 0), _ctx())
	var b: TownGreen.Plan = TownGreen.plan_block(lay, Vector2i(1, 0), _ctx())
	assert_eq(a.p, b.p)
	assert_eq(a.cls, b.cls)
	assert_eq(a.vr, b.vr)


func test_street_trees_are_one_species_along_a_street() -> void:
	var lay: CityLayout = _layout()
	var by_street: Dictionary = {}
	for key: Vector2i in lay.blocks:
		var pl: TownGreen.Plan = TownGreen.plan_block(lay, key, _ctx())
		for i: int in pl.p.size():
			if pl.cls[i] != TownGreen.S_TREE or int(lay.blocks[key]["type"]) != CityLayout.Block.BUILDINGS:
				continue
			var c := Vector2(key) * CityLayout.PITCH
			var l: Vector2 = Vector2(pl.p[i].x, pl.p[i].z) - c
			# the street a kerb tree faces: its axis and the line of its centre
			var n := Vector2(0.0, signf(l.y)) if absf(l.y) > absf(l.x) else Vector2(signf(l.x), 0.0)
			var line: int = TownGreen.street_line(c, n) * 2 + (1 if absf(n.x) > 0.5 else 0)
			var sp: Array = by_street.get(line, [])
			if not pl.vr[i] in sp:
				sp.append(pl.vr[i])
			by_street[line] = sp
	assert_gt(by_street.size(), 2, "trees on several streets")
	for line: int in by_street:
		assert_eq((by_street[line] as Array).size(), 1, "street %d has one species: %s" % [line, str(by_street[line])])


func test_greens_are_the_kits_olive_and_petals_mostly_white() -> void:
	var white: int = 0
	for i: int in 60:
		if TownGreen.petal(i) == CellVerdure.PETALS[0]:
			white += 1
	assert_gt(white, 25, "white flowers most")
	var a: Array = TownGreen.look(TownGreen.S_MOSS, 2.0, 2.0, 0.4, 0, 0)
	assert_eq(a[2], Color.WHITE, "moss and grass keep the kit's own (olive) colour: no tint")

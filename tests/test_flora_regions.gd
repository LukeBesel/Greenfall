extends GutTest
## [regions] Each part of the planet grows its own plants (plants/flora_regions.gd, data/life.json
## "flora"): the nearest base's community, blended with the next base's near the line between them,
## and a marsh, dust or frost community laid over by that land's share. The data names only plants
## the kit has, and petals stay in the olive world's calm colours.

const R: float = 1840.0


func _regions() -> FloraRegions:
	var r: FloraRegions = FloraRegions.from_cfg(LifeCfg.section("flora"))
	r.radius = R
	return r


## A direction `m` metres from +Y along the great circle toward +X.
func _dir(m: float) -> Vector3:
	var a: float = m / R
	return Vector3(sin(a), cos(a), 0.0)


func test_a_cell_takes_its_nearest_base_and_blends_softly_at_the_border() -> void:
	var r: FloraRegions = _regions()
	r.hub_dirs.clear()
	r.hub_comm.clear()
	r.add_hub(_dir(0.0), "garden_row", "suburb")
	r.add_hub(_dir(1600.0), "gantry_works", "industrial")
	var garden: int = r.community("garden")
	var pioneer: int = r.community("pioneer")
	assert_true(garden >= 0 and pioneer >= 0 and garden != pioneer)
	var near: Dictionary = r.weights(_dir(100.0))
	assert_almost_eq(float(near.get(garden, 0.0)), 1.0, 0.001, "deep in the first base's land: only its plants")
	var mid: Dictionary = r.weights(_dir(800.0))
	assert_almost_eq(float(mid.get(garden, 0.0)), 0.5, 0.02, "halfway: half and half")
	assert_almost_eq(float(mid.get(pioneer, 0.0)), 0.5, 0.02)
	# no step anywhere along the way: the weight slides
	var last: float = 1.0
	for k: int in range(0, 161):
		var w: float = float(r.weights(_dir(k * 10.0)).get(garden, 0.0))
		assert_lte(w, last + 0.0001, "the first base's share only falls going away from it")
		assert_lt(last - w, 0.06, "no hard border (at %d m)" % (k * 10))
		last = w
	assert_almost_eq(last, 0.0, 0.001, "deep in the second base's land")


func test_bases_without_an_id_go_by_their_town_look() -> void:
	var r: FloraRegions = _regions()
	r.hub_dirs.clear()
	r.hub_comm.clear()
	r.add_hub(_dir(0.0), "", "downtown")
	assert_eq(FloraRegions.main_of(r.region(r.weights(_dir(10.0)))), r.community("upland"))
	r.add_hub(_dir(3000.0), "no_such_base", "no_such_town")
	assert_eq(FloraRegions.main_of(r.region(r.weights(_dir(2900.0)))), r.fallback, "an unknown base grows the default")


func test_marsh_dust_and_frost_land_lay_their_own_plants_over_by_share() -> void:
	var r: FloraRegions = _regions()
	r.hub_dirs.clear()
	r.hub_comm.clear()
	r.add_hub(_dir(0.0), "landing_yard", "oldtown")
	var marsh_b: int = PlanetData.BIOMES.find("fungal_marsh")
	var dry_b: int = PlanetData.BIOMES.find("dust_dunes")
	var frost_b: int = PlanetData.BIOMES.find("frostcap")
	for pair: Array in [[marsh_b, "marsh"], [dry_b, "dry"], [frost_b, "frost"]]:
		var full: Dictionary = r.weights(_dir(50.0), {pair[0]: 1.0})
		assert_almost_eq(float(full.get(r.community(pair[1]), 0.0)), 1.0, 0.001, "%s land all round" % pair[1])
		var edge: Dictionary = r.weights(_dir(50.0), {pair[0]: 0.45})
		var we: float = float(edge.get(r.community(pair[1]), 0.0))
		assert_between(we, 0.2, 0.8, "%s at its edge: a mix" % pair[1])
		assert_almost_eq(we + float(edge.get(r.community("meadow"), 0.0)), 1.0, 0.001)
	var none: Dictionary = r.weights(_dir(50.0), {PlanetData.BIOMES.find("rustlands"): 1.0})
	assert_almost_eq(float(none.get(r.community("meadow"), 0.0)), 1.0, 0.001, "plain land keeps its base's plants")


func test_regions_blend_their_numbers_and_pick_by_weight() -> void:
	var r: FloraRegions = _regions()
	var a: int = r.community("garden")
	var b: int = r.community("dry")
	var reg: Dictionary = r.region({a: 0.25, b: 0.75})
	var k: Dictionary = reg["k"]
	assert_almost_eq(float(k["dry"]), 0.25 * float(r.comms[a]["dry"]) + 0.75 * float(r.comms[b]["dry"]), 0.001)
	assert_almost_eq(float(k["flower_k"]), 0.25 * float(r.comms[a]["flower_k"]) + 0.75 * float(r.comms[b]["flower_k"]), 0.001)
	var n_a: int = 0
	for i: int in 1000:
		n_a += 1 if FloraRegions.pick(reg, (i + 0.5) / 1000.0) == a else 0
	assert_almost_eq(n_a, 250, 2, "a quarter of the spots")
	assert_eq(FloraRegions.main_of(reg), b)


func test_every_base_on_the_main_path_has_a_community_and_they_differ() -> void:
	var r: FloraRegions = _regions()
	var seen: Dictionary = {}
	for e: Dictionary in HubPlan.entries("verdance"):
		r.hub_dirs.clear()
		r.hub_comm.clear()
		r.add_hub(Vector3.UP, str(e["id"]), str(e.get("town", "")))
		var c: int = r.hub_comm[0]
		assert_true(c >= 0 and c < r.comms.size(), str(e["id"]))
		seen[r.comms[c]["name"]] = true
	assert_gte(seen.size(), 4, "the bases grow at least four different communities")
	for nm: String in ["garden", "pioneer", "upland", "meadow"]:
		assert_true(seen.has(nm), nm)


func test_the_data_names_only_kit_plants_and_calm_petals() -> void:
	var sec: Dictionary = LifeCfg.section("flora")
	var cs: Dictionary = sec.get("communities", {})
	assert_gte(cs.size(), 7, "meadow, garden, pioneer, upland, marsh, dry, frost")
	for nm: String in cs:
		var d: Dictionary = cs[nm]
		for t: String in d.get("trees", {}):
			assert_true(FloraKit.TREES.has(t), "%s tree %s" % [nm, t])
		for b: String in d.get("bushes", {}):
			assert_true(FloraKit.BUSHES.has(b), "%s bush %s" % [nm, b])
		var cols: Dictionary = {}
		for f: Array in d.get("flowers", []):
			assert_true(FloraKit.FLOWERS.has("flower_" + str(f[0])), "%s flower %s" % [nm, f[0]])
			var c: Color = Color.from_string(str(f[1]), Color.BLACK)
			assert_lte(c.s, 0.6, "%s petal %s: nothing over saturation 0.6" % [nm, f[1]])
			assert_false(c.g > c.r and c.g > c.b and c.s > 0.3, "%s petal %s: no green petals (green is the plants')" % [nm, f[1]])
			cols[str(f[1])] = true
		assert_lte(cols.size(), 5, "%s: a few calm colours, not confetti" % nm)
		assert_between(float(d.get("grass_k", 1.0)), 0.0, 1.0, nm + " grass_k")
		assert_between(float(d.get("dry", 0.0)), 0.0, 1.0, nm + " dry")
		var r: Dictionary = FloraRegions.parse_community(nm, d)
		assert_false((r["trees"] as PackedInt32Array).is_empty())
		assert_false((r["flowers"] as Array).is_empty())


func test_the_dry_tone_rides_with_the_random_and_dithers_between_steps() -> void:
	for rr: float in [0.0, 0.3, 0.77, 0.999]:
		var p: float = CellVerdure.pack_rnd(rr, 0.0)
		assert_lt(p, 1.0, "dry 0 leaves the random as it was")
		assert_almost_eq(p, minf(rr, 0.99), 0.0001)
		var q: float = CellVerdure.pack_rnd(rr, 1.0)
		assert_eq(int(floor(q)), 8, "fully dry")
		assert_almost_eq(q - floor(q), minf(rr, 0.99), 0.0001)
	var sum: float = 0.0
	for i: int in 400:
		sum += floorf(CellVerdure.pack_rnd((i + 0.5) / 400.0, 0.3)) / 8.0
	assert_almost_eq(sum / 400.0, 0.3, 0.02, "between two eighths: a mix that averages out")

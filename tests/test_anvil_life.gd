extends GutTest
## Anvil's own plants (data/planets/anvil/life.json, read by core/life_cfg.gd and
## plants/flora_regions.gd): every name in it exists, every base has a community, fruit trees grow
## only at Pipe Orchard, and nothing asks for more plants than the default land of the kit.

const COUNTS: Array[String] = ["tree_k", "bush_k", "flower_k", "grass_k", "tall_k", "fern_k", "moss_k"]

var _was: String


func before_each() -> void:
	_was = LifeCfg.planet_id
	LifeCfg.use_planet("anvil")


func after_each() -> void:
	LifeCfg.use_planet(_was)


func test_every_name_exists() -> void:
	var sec: Dictionary = LifeCfg.section("flora")
	var comms: Dictionary = sec["communities"]
	assert_true(comms.has("works") and not comms.has("meadow"), "Anvil's own communities, not Verdance's")
	assert_true(comms.has(str(sec["default"])))
	for nm: String in comms:
		var c: Dictionary = comms[nm]
		for t: String in c["trees"]:
			assert_true(FloraKit.TREES.has(t), "%s: tree %s" % [nm, t])
		for b: String in c["bushes"]:
			assert_true(FloraKit.BUSHES.has(b), "%s: bush %s" % [nm, b])
		for f: Array in c["flowers"]:
			assert_true(FloraKit.FLOWERS.has("flower_" + str(f[0])), "%s: flower %s" % [nm, f[0]])
			var col := Color.from_string(str(f[1]), Color.MAGENTA)
			assert_lte(col.s, 0.62, "%s: a calm petal (%s)" % [nm, f[1]])
		for k: String in FloraRegions.KEYS:
			assert_true(c.has(k), "%s gives %s" % [nm, k])
	for id: String in sec["hubs"]:
		assert_true(comms.has(str(sec["hubs"][id])), "base %s" % id)
	assert_true((sec["biomes"] as Dictionary).is_empty(), "a base's own plants, whatever land lies round it")


func test_every_base_has_its_plants_and_fruit_trees_stand_only_in_the_orchard() -> void:
	var sec: Dictionary = LifeCfg.section("flora")
	var hubs: Array = PlanetFiles.planets()["anvil"]["hubs"]
	assert_eq((sec["hubs"] as Dictionary).size(), hubs.size())
	for h: Dictionary in hubs:
		assert_true((sec["hubs"] as Dictionary).has(h["id"]), str(h["id"]))
	for nm: String in sec["communities"]:
		assert_eq((sec["communities"][nm]["trees"] as Dictionary).has("blossom"), nm == "orchard", nm)
	for id: String in sec["hubs"]:
		assert_eq(sec["hubs"][id] == "orchard", id == "pipe_orchard", id)
	var c: Dictionary = sec["communities"]
	assert_gt(float(c["canal"]["grass_k"]), float(c["works"]["grass_k"]), "canal land is greener")
	assert_lt(float(c["quarry"]["grass_k"]), float(c["works"]["grass_k"]), "quarry land is sparser")


func test_no_more_plants_than_the_default_land() -> void:
	# What Anvil's bases grew before this file: the shared default community.
	LifeCfg.use_planet("_default")
	var shared: Dictionary = LifeCfg.section("flora")
	var ground: Dictionary = LifeCfg.section("ground")
	var flutter: Dictionary = LifeCfg.section("flutter")
	LifeCfg.use_planet("anvil")
	var base: Dictionary = shared["communities"][shared["default"]]
	var comms: Dictionary = LifeCfg.section("flora")["communities"]
	for nm: String in comms:
		for k: String in COUNTS:
			assert_lte(float(comms[nm][k]), float(base[k]), "%s %s" % [nm, k])
	var mine: Dictionary = LifeCfg.section("ground")
	for k: String in ["tufts_per_cell", "tuft_rings", "flower_share", "grow_s"]:
		assert_eq(mine[k], ground[k], k)
	for i: int in 6:
		assert_lte(float(mine["green_per_level"][i]), float(ground["green_per_level"][i]), "level %d" % i)
		if i > 0:
			assert_gt(float(mine["green_per_level"][i]), float(mine["green_per_level"][i - 1]), "each level is greener")
	assert_eq(LifeCfg.section("flutter")["per_level"], flutter["per_level"], "no more butterflies")

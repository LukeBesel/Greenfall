extends GutTest
## [planet-looks] Each later planet's junk on the globe is its own (PlanetLook.junk, data/planet_looks.json):
## a biome set that registers and has models (ochre's procedural ones included), a coat; Verdance
## keeps exactly its own junk (biome "", no coat, density 1).

const LATER: Array[String] = ["ochre", "tidewell", "rime", "anvil"]


func before_each() -> void:
	PlanetLook.reload()


func test_verdance_keeps_its_junk() -> void:
	var j: Dictionary = PlanetLook.junk("verdance")
	assert_eq(str(j.get("biome", "x")), "", "Verdance's biome set")
	assert_eq(float(j.get("density", 0.0)), 1.0, "Verdance's density")
	assert_eq(PlanetLook.junk_coat("verdance").a, 0.0, "no coat on Verdance")
	assert_eq(PlanetLook.register_junk("verdance"), {}, "Verdance registers no set")


func test_later_planets_resolve_their_own_set() -> void:
	for id: String in LATER:
		var j: Dictionary = PlanetLook.junk(id)
		var bid: String = str(j.get("biome", ""))
		assert_ne(bid, "", "%s: a junk biome" % id)
		var bs: Dictionary = PlanetLook.register_junk(id)
		assert_false(bs.is_empty(), "%s: biome set '%s' registered" % [id, bid])
		assert_true(Economy.biome_sets.has(bid), "%s: in Economy.biome_sets" % id)
		var models: Dictionary = bs.get("models", {})
		assert_false(models.is_empty(), "%s: the set has models" % id)
		for tid: Variant in models:
			assert_true(Economy.junk_types.has(str(tid)), "%s: junk type %s exists" % [id, tid])
			for m: Variant in (models[tid] as Array):
				var mid: String = str((m as Dictionary).get("id", ""))
				assert_true(AssetLib.has_mesh(mid), "%s: model %s loads" % [id, mid])
		assert_gt(PlanetLook.junk_coat(id).a, 0.0, "%s: a coat" % id)
		assert_gt(float(j.get("density", 0.0)), 0.0, "%s: density" % id)

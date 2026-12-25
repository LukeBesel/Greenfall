extends GutTest
## [wildlife] Verdance's own animals (fauna/fauna_native_models.gd): every native species in
## data/fauna.json has its model, each model is rigged for the motion its species needs, stays in its
## triangle budget and is the size the species is meant to be.

const BUDGET: Dictionary = {"glasswing_fly": 2600, "mossback": 4400, "mossback_tuck": 3000, "skipper": 2500,
	"driftbell": 1600, "longback": 4000}


static func _parts(m: Mesh) -> Dictionary:
	var out: Dictionary = {}
	var cu: PackedFloat32Array = m.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0]
	for k: int in range(3, cu.size(), 4):
		out[int(cu[k] + 0.5)] = true
	return out


func test_every_native_species_has_a_model() -> void:
	for d: Dictionary in FaunaRules.defs():
		if not bool(d.get("native", false)):
			continue
		var sp: String = str(d["id"])
		var id: String = sp + "_fly" if str(d.get("kind", "")) == "soarer" else sp
		assert_true(id in FaunaModels.IDS, "%s: %s is prewarmed" % [sp, id])
		assert_true(id in FaunaNativeModels.IDS, "%s: %s is built natively" % [sp, id])
	assert_true("mossback_tuck" in FaunaModels.IDS)


func test_models_build_rigged_and_in_budget() -> void:
	for id: String in FaunaNativeModels.IDS:
		var m: Mesh = FaunaModels.mesh(id)
		assert_not_null(m, id)
		assert_true(Fauna.is_rigged(m), id + " carries CUSTOM0")
		var tris: int = (m.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		assert_between(tris, 200, int(BUDGET[id]), id + " triangle budget")
		gut.p("%s: %d tris, aabb %s" % [id, tris, str(m.get_aabb())])


func test_rig_parts_match_the_motion() -> void:
	var gw: Dictionary = _parts(FaunaModels.mesh("glasswing_fly"))
	for p: int in [FaunaMesh.WING_L, FaunaMesh.WING_R, FaunaMesh.WINGTIP_L, FaunaMesh.WINGTIP_R, FaunaMesh.FLEX, FaunaMesh.HEAD]:
		assert_true(gw.has(p), "glasswing has part %d" % p)
	var mb: Dictionary = _parts(FaunaModels.mesh("mossback"))
	for p: int in [FaunaMesh.LEG_FL, FaunaMesh.LEG_FR, FaunaMesh.LEG_BL, FaunaMesh.LEG_BR, FaunaMesh.HEAD]:
		assert_true(mb.has(p), "mossback has part %d" % p)
	assert_eq(_parts(FaunaModels.mesh("mossback_tuck")).keys(), [FaunaMesh.BODY], "tucked: nothing moves")
	var sk: Dictionary = _parts(FaunaModels.mesh("skipper"))
	for p: int in [FaunaMesh.LEG_FL, FaunaMesh.LEG_FR, FaunaMesh.LEG_BL, FaunaMesh.LEG_BR, FaunaMesh.HIND, FaunaMesh.FRONT, FaunaMesh.HEAD]:
		assert_true(sk.has(p), "skipper has part %d (six legs, eye stalks)" % p)
	var db: Dictionary = _parts(FaunaModels.mesh("driftbell"))
	for p: int in [FaunaMesh.LEG_FL, FaunaMesh.LEG_BL, FaunaMesh.WING_L, FaunaMesh.WING_R]:
		assert_true(db.has(p), "driftbell pulses with part %d" % p)
	assert_true(_parts(FaunaModels.mesh("longback")).has(FaunaMesh.HIND), "longback flukes lift")


func test_sizes() -> void:
	var gw: AABB = FaunaModels.mesh("glasswing_fly").get_aabb()
	assert_between(gw.size.x, 1.6, 2.0, "glasswing span")
	var mb: AABB = FaunaModels.mesh("mossback").get_aabb()
	assert_between(mb.size.z, 0.4, 0.55, "mossback length")
	assert_almost_eq(mb.position.y, 0.0, 0.015, "mossback stands on its feet, their round soles pressed into the ground")
	assert_lt(FaunaModels.mesh("mossback_tuck").get_aabb().size.y, mb.size.y, "tucked is lower")
	var sk: AABB = FaunaModels.mesh("skipper").get_aabb()
	assert_between(sk.size.x, 0.15, 0.22, "skipper width")
	var db: AABB = FaunaModels.mesh("driftbell").get_aabb()
	assert_between(db.size.x, 0.3, 0.4, "driftbell across")
	var lb: AABB = FaunaModels.mesh("longback").get_aabb()
	assert_between(lb.size.z, 6.0, 8.0, "longback length")
	assert_between(lb.end.y, 0.3, 0.6, "longback: only the back stands above the water line")

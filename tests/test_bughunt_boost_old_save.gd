extends GutTest
## Bug hunt, 23 Dec: a save from before the limited boost, the Boost Cell, the Sled Post and the
## saved parking spot (PR 191) has none of their keys. Loaded, it gives the defaults and nothing
## for free: the base charge, Boost Cell level 0 at its first price, no post, no "sled owned" flag,
## and a sled that is bought stays bought.

var _state: Dictionary


func before_all() -> void:
	_state = GameState.to_dict()


func after_all() -> void:
	GameState.from_dict(_state)


func _old_save(sled_level: int) -> Dictionary:
	GameState.new_game()
	GameState.add_currency(Currencies.CUBES, BigNum.from_float(1234.0))
	GameState.upgrades["move_speed"] = 2
	if sled_level > 0:
		GameState.upgrades[HoverSled.UPGRADE_ID] = sled_level
	var d: Dictionary = GameState.to_dict().duplicate(true)
	(d["upgrades"] as Dictionary).erase("boost_cell")
	(d["flags"] as Dictionary).erase(SledPost.FLAG)
	var camp: Variant = (d["world"] as Dictionary).get("camp")
	if camp is Dictionary and (camp as Dictionary).get("built") is Dictionary:
		((camp as Dictionary)["built"] as Dictionary).erase(SledPost.ID)
	return d


func test_an_old_save_gets_the_base_boost_and_nothing_free() -> void:
	var d: Dictionary = _old_save(2)
	GameState.from_dict(d)
	HoverSled.register_upgrade()
	assert_eq(GameState.level_of("boost_cell"), 0)
	assert_almost_eq(Economy.stat("boost_seconds"), Economy.base_stat("boost_seconds"), 0.001, "the base charge")
	assert_gt(Economy.base_stat("boost_seconds"), 1.0, "and there is one (data/patch.json stats.boost_seconds)")
	assert_false(SledPost.is_built(), "no Sled Post for free")
	assert_false(bool(GameState.flags.get(SledPost.FLAG, false)))
	assert_eq(HoverSled.owned_tier(), 2, "the sled bought before is still level 2")
	assert_almost_eq(GameState.get_currency(Currencies.CUBES).to_float(), 1234.0, 0.5, "money as saved")
	assert_false(OrbitSites.sled_spot_ok((d.get("site_state", {}) as Dictionary).get("sled_at")), "no parked spot: the sled waits at the pad")


func test_boost_cell_levels_last_longer_and_are_saved() -> void:
	GameState.from_dict(_old_save(0))
	var base: float = Economy.stat("boost_seconds")
	GameState.upgrades["boost_cell"] = 3
	assert_gt(Economy.stat("boost_seconds"), base + 1.0)
	var d: Dictionary = GameState.to_dict().duplicate(true)
	GameState.from_dict(d)
	assert_eq(GameState.level_of("boost_cell"), 3, "the level comes back after a load")
	d["upgrades"]["boost_cell"] = 99
	GameState.from_dict(d)
	assert_eq(GameState.level_of("boost_cell"), Economy.upgrade_max("boost_cell"), "an edited save grants only the top level")

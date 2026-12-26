extends GutTest
## On the later planets Lumi's own bales and loose loads pay less than his gear alone would give
## (far_hub.own_bale in data/planets/<id>/homeward.json): he lands there with a chest and a press that
## make a bale of his fifty times a robot's, and the money lay about in heaps. His upgrades stay as they are.

const LATER: Array[String] = ["tidewell", "rime", "anvil"]
const EARLY: Array[String] = ["verdance", "ochre"]

var _profile: Dictionary


func before_each() -> void:
	_profile = CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()


func after_each() -> void:
	CradleMode.profile = _profile
	DevHooks.args.erase("own-bale")


func _own(id: String) -> float:
	return float(Hub.far_cfg(Homeward.planet_index(id)).get("own_bale", 1.0))


func test_only_the_later_planets_pay_less() -> void:
	for id: String in EARLY:
		assert_eq(_own(id), 1.0, id)
	for id: String in LATER:
		assert_between(_own(id), 0.2, 0.5, "%s: less, but a bale of his is still worth many of a robot's" % id)


func test_the_bale_pays_less_and_the_gear_stays() -> void:
	DevHooks.args["own-bale"] = "0.3"
	var share: float = Hub.own_bale()
	assert_almost_eq(share, 0.3, 0.0001)
	var plain: float = CradleMode.mod_mult("cube_value_mult", CradleMode.modifiers()) * Decor.stat_mult("cube_value_mult") * Nursery.stat_mult("cube_value_mult")
	assert_almost_eq(CradleMode.stat_mod("cube_value_mult", 10.0), 10.0 * plain * share, 0.001)
	for id: String in ["scoop_rate", "magnet_radius", "compartment_size"]:
		var rest: float = CradleMode.mod_mult(id, CradleMode.modifiers()) * Decor.stat_mult(id) * Nursery.stat_mult(id)
		assert_almost_eq(CradleMode.stat_mod(id, 10.0), 10.0 * rest, 0.001, id)

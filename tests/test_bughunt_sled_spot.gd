extends GutTest
## Bug hunt, 23 Dec: the parked hover-sled's place is saved (site_state.sled_at). Only a well-formed
## spot is used on load; anything else leaves the sled at the start pad as before.
## The whole round trip in the real game: tools/bughunt/sled_probe.gd.


func test_only_a_whole_saved_spot_moves_the_sled() -> void:
	assert_true(OrbitSites.sled_spot_ok([0.64, 0.22, -0.73, 0.0, 1, 0, 0, 0, 1, 0, 0, 0, 1]))
	assert_true(OrbitSites.sled_spot_ok([0.0, 1.0, 0.0, 0.5]), "a spot without its basis still places the sled")
	assert_false(OrbitSites.sled_spot_ok(null), "an old save has no spot")
	assert_false(OrbitSites.sled_spot_ok([0.0, 1.0, 0.0]))
	assert_false(OrbitSites.sled_spot_ok([0.0, 0.0, 0.0, 0.0]), "no direction")
	assert_false(OrbitSites.sled_spot_ok([0.0, "x", 0.0, 0.0]))
	assert_false(OrbitSites.sled_spot_ok([0.0, 1.0, 0.0, null]), "NaN is saved as null")
	assert_false(OrbitSites.sled_spot_ok({"at": 1}))

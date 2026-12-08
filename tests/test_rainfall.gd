extends GutTest
## Rain falls only under a thick cloud deck in clear air (planet/rainfall.gd), so the dusty start
## of the game is dry and the first showers come over cleaned land.


func test_dusty_air_is_dry_whatever_the_clouds() -> void:
	assert_eq(Rainfall.wanted(0.85, 1.0), 0.0)
	assert_eq(Rainfall.wanted(0.85, 0.7), 0.0)


func test_thin_cloud_is_dry_whatever_the_air() -> void:
	assert_eq(Rainfall.wanted(0.35, 0.15), 0.0)
	assert_eq(Rainfall.wanted(0.6, 0.15), 0.0)


func test_thick_deck_over_clear_air_rains() -> void:
	assert_almost_eq(Rainfall.wanted(0.8, 0.4), 1.0, 0.0001)
	assert_gt(Rainfall.wanted(0.7, 0.4), 0.0)
	assert_lt(Rainfall.wanted(0.7, 0.4), 1.0)


func test_a_clean_patch_early_in_the_game_can_get_a_shower() -> void:
	var haze: float = LocalAir.haze_target(0.0, 0.0, 0.0, 1.0)
	assert_gt(Rainfall.wanted(0.75, haze), 0.0, "all clean round Lumi, nothing else on the planet")
	assert_eq(Rainfall.wanted(0.75, LocalAir.haze_target(0.0, 0.0, 0.0, 0.3)), 0.0, "a third clean: still dry")

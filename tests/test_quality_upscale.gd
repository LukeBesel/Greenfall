extends GutTest
## High and Ultra draw 3D smaller only where MetalFX can rebuild the picture.


func test_only_high_and_ultra_with_support() -> void:
	assert_false(QualityUpscale.wanted(0, true))
	assert_false(QualityUpscale.wanted(1, true))
	assert_true(QualityUpscale.wanted(2, true))
	assert_true(QualityUpscale.wanted(3, true))
	assert_false(QualityUpscale.wanted(2, false), "no MetalFX, no smaller picture")


func test_scale_follows_the_players_render_scale() -> void:
	assert_almost_eq(QualityUpscale.scale_for(2, 1.0), QualityUpscale.SCALE[2], 0.001)
	assert_lt(QualityUpscale.scale_for(2, 0.75), QualityUpscale.scale_for(2, 1.0))
	assert_almost_eq(QualityUpscale.scale_for(2, 0.3), QualityUpscale.MIN_SCALE, 0.001)

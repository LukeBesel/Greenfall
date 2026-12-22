extends GutTest
## TAA and MetalFX's temporal kind need motion vectors, and those make Godot compile a second, much
## larger set of every shader (docs/PERFORMANCE.md). No preset may switch them on.

var _quality: int


func before_each() -> void:
	_quality = Settings.quality


func after_each() -> void:
	Settings.quality = _quality


func test_no_preset_needs_motion_vectors() -> void:
	assert_eq(RenderingServer.get_current_rendering_method(), "forward_plus", "or every preset counts as Low here")
	var vp := SubViewport.new()
	add_child_autofree(vp)
	for q: int in 4:
		Settings.quality = q
		vp.use_taa = true
		Settings.apply_render_quality(Environment.new(), vp)
		assert_false(vp.use_taa, "TAA, preset %d" % q)
		assert_ne(vp.screen_space_aa, Viewport.SCREEN_SPACE_AA_DISABLED, "edges are smoothed, preset %d" % q)
		QualityUpscale.put(vp)
		assert_eq(vp.scaling_3d_mode, Viewport.SCALING_3D_MODE_METALFX_SPATIAL, "preset %d" % q)

extends GutTest
## Low on built-in PC graphics draws 3D smaller at 1080p (QualityDetect.pick); nothing else moves.


func _info(adapter: String, type: int, screen: Vector2i, os_name: String = "Windows", extra: Dictionary = {}) -> Dictionary:
	var d: Dictionary = {"adapter": adapter, "vendor": "", "type": type, "os": os_name, "arch": "x86_64",
		"screen": screen, "dpi": 96, "steam_deck_env": false, "method": "forward_plus", "ram_gb": 16.0}
	d.merge(extra, true)
	return d


func _scale(d: Dictionary) -> float:
	return float(QualityDetect.pick(d)["render_scale"])


func test_built_in_graphics_draw_smaller_at_1080p() -> void:
	var d: Dictionary = QualityDetect.pick(_info("Intel(R) Graphics", RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, Vector2i(1920, 1080)))
	assert_eq(int(d["quality"]), QualityDetect.LOW)
	assert_almost_eq(float(d["render_scale"]), QualityDetect.BUILT_IN_SCALE, 0.001)
	assert_almost_eq(_scale(_info("AMD Radeon(TM) Graphics", RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, Vector2i(1920, 1200))), QualityDetect.BUILT_IN_SCALE, 0.001)


func test_small_screens_stay_full_size() -> void:
	for screen: Vector2i in [Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1280, 800)]:
		assert_almost_eq(_scale(_info("Intel(R) UHD Graphics 620", RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, screen)), 1.0, 0.001, str(screen))


func test_larger_screens_keep_their_steps() -> void:
	assert_almost_eq(_scale(_info("Intel(R) Graphics", RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, Vector2i(2560, 1440))), 0.75, 0.001)
	assert_almost_eq(_scale(_info("Intel(R) Graphics", RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, Vector2i(3840, 2160))), 0.67, 0.001)


func test_other_hardware_is_untouched_at_1080p() -> void:
	var full := Vector2i(1920, 1080)
	assert_almost_eq(_scale(_info("NVIDIA GeForce GTX 1050 Ti", RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, full)), 1.0, 0.001)
	assert_almost_eq(_scale(_info("NVIDIA GeForce RTX 3060", RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, full)), 1.0, 0.001)
	assert_almost_eq(_scale(_info("AMD Radeon Pro 5300M", RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, full, "macOS")), 1.0, 0.001, "Intel Mac")
	assert_almost_eq(_scale(_info("Apple M1", RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, full, "macOS", {"arch": "arm64"})), 1.0, 0.001, "Apple Silicon")
	assert_almost_eq(_scale(_info("AMD Custom GPU 0405 (RADV VANGOGH)", RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, Vector2i(1280, 800), "Linux")), 1.0, 0.001, "Steam Deck")
	# The Light renderer has no FSR: its Low keeps the full size.
	assert_almost_eq(_scale(_info("Intel(R) HD Graphics 4000", RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, full, "Windows", {"method": "gl_compatibility"})), 1.0, 0.001)


func test_only_low_is_scaled_this_way() -> void:
	for q: int in 4:
		assert_almost_eq(QualityUpscale.SCALE[q], [1.0, 1.0, 0.77, 0.85][q], 0.001, "preset %d keeps its own scale" % q)

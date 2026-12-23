extends GutTest
## Settings > Renderer > Light also asks for more worker threads: with one per processor core, Godot
## 4.7's Mobile renderer can stand still for good on a first launch (Settings.LIGHT_WORKERS).

var _was: String = ""


func before_each() -> void:
	_was = Settings.renderer_override()


func after_each() -> void:
	Settings.set_renderer_override(_was)


func _workers() -> int:
	var cfg := ConfigFile.new()
	cfg.load(Settings.RENDERER_OVERRIDE)
	return int(cfg.get_value("threading", "worker_pool/max_threads", 0))


func test_light_brings_its_workers() -> void:
	Settings.set_renderer_override("mobile")
	assert_eq(Settings.renderer_override(), "mobile")
	assert_gte(_workers(), Settings.LIGHT_WORKERS)


func test_standard_leaves_no_file() -> void:
	Settings.set_renderer_override("mobile")
	Settings.set_renderer_override("")
	assert_false(FileAccess.file_exists(Settings.RENDERER_OVERRIDE))


func test_a_choice_from_before_gets_them_too() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("rendering", "renderer/rendering_method", "mobile")
	cfg.save(Settings.RENDERER_OVERRIDE)
	Settings._renew_renderer_override()
	assert_eq(Settings.renderer_override(), "mobile", "the choice stays")
	assert_gte(_workers(), Settings.LIGHT_WORKERS)

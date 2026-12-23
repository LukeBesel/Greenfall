extends GutTest
## The title hides the far edge of its set in depth fog. A new quality (or "Reset to defaults", or
## the title's own question about it) applied the preset again and wrote the planets' fog number over
## it: the fog all but went and the light got stronger until the title was loaded again.

var _quality: int


func before_each() -> void:
	_quality = Settings.quality


func after_each() -> void:
	Settings.quality = _quality


## A scene with one environment, set up as its own code does it and then given the preset.
func _scene(depth_fog: bool) -> Environment:
	var env := Environment.new()
	env.fog_enabled = true
	if depth_fog:  # as in ui/main_menu.gd
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_density = 1.0
		env.set_meta("ambient_share", 0.8)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child_autofree(we)
	Settings.apply_render_quality(env, null)
	return env


func test_the_title_keeps_its_fog_and_light() -> void:
	var env := _scene(true)
	var light: float = env.ambient_light_energy
	assert_almost_eq(light, 1.7 * 0.8, 0.001)
	for q: int in 4:
		Settings.quality = q
		Settings.apply_quality_to_tree(self)
		assert_almost_eq(env.fog_density, 1.0, 0.001, "preset %d: the fog at full strength" % q)
		assert_almost_eq(env.ambient_light_energy, light, 0.001, "preset %d: the same light" % q)


func test_a_planet_still_gets_the_presets_fog() -> void:
	var env := _scene(false)
	assert_lt(env.fog_density, 0.0051)
	assert_almost_eq(env.ambient_light_energy, 1.7, 0.001)


func test_the_title_asks_for_it() -> void:
	var src: String = FileAccess.get_file_as_string("res://ui/main_menu.gd")
	assert_string_contains(src, "set_meta(\"ambient_share\", 0.8)")
	assert_lt(src.find("env.fog_density = 1.0"), src.find("Settings.apply_render_quality(env"), "set before the preset, which leaves it alone")

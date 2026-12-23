extends GutTest
## systems/low_saves.gd: work the graphics chip is spared on Low, each saving with a switch of its own.
## What it saves can only be timed on a screen (`--low-split`); here: only Low saves, every saving can
## be put back alone, and the shaders and the script mean the same bit.

var _was: int = 0


func before_each() -> void:
	_was = Settings.quality
	LowSaves.held.clear()


func after_each() -> void:
	Settings.quality = _was
	LowSaves.held.clear()
	for name_: String in LowSaves.NAMES:
		DevHooks.args.erase("no-low-" + name_)
	LowSaves.apply(null)


func _all_bits() -> int:
	var all: int = 0
	for name_: String in LowSaves.BITS:
		all |= int(LowSaves.BITS[name_])
	return all


func test_only_low_saves() -> void:
	for q: int in 4:
		Settings.quality = q
		LowSaves.apply(null)
		assert_eq(LowSaves.bits, _all_bits() if q == Settings.Quality.LOW else 0, "preset %d" % q)
		for name_: String in LowSaves.NAMES:
			assert_eq(LowSaves.on(name_), q == Settings.Quality.LOW, "%s on preset %d" % [name_, q])


func test_each_saving_can_be_put_back_alone() -> void:
	Settings.quality = Settings.Quality.LOW
	for name_: String in LowSaves.NAMES:
		var bit: int = int(LowSaves.BITS.get(name_, 0))
		DevHooks.args["no-low-" + name_] = "1"
		LowSaves.apply(null)
		assert_eq(LowSaves.bits, _all_bits() & ~bit, "--no-low-" + name_)
		for other: String in LowSaves.NAMES:
			assert_eq(LowSaves.on(other), other != name_, "%s with --no-low-%s" % [other, name_])
		DevHooks.args.erase("no-low-" + name_)
		LowSaves.held[name_] = true
		assert_false(LowSaves.on(name_), "%s taken back while the game runs" % name_)
		LowSaves.held.clear()


func test_every_shader_switch_has_a_bit_of_its_own() -> void:
	var seen: int = 0
	for name_: String in LowSaves.BITS:
		var bit: int = int(LowSaves.BITS[name_])
		assert_true(name_ in LowSaves.NAMES, name_)
		assert_eq(seen & bit, 0, "%s shares its bit" % name_)
		seen |= bit
	assert_eq(str((ProjectSettings.get_setting("shader_globals/low_saves") as Dictionary)["type"]), "int")


## The preset sets it on the view, as it sets the rest of the picture.
func test_textures_are_read_twice_at_most_along_the_ground_on_low() -> void:
	var vp := SubViewport.new()
	add_child_autofree(vp)
	var env := Environment.new()
	for q: int in 4:
		Settings.quality = q
		Settings.apply_render_quality(env, vp)
		assert_eq(vp.anisotropic_filtering_level, Viewport.ANISOTROPY_2X if q == Settings.Quality.LOW else Viewport.ANISOTROPY_4X, "preset %d" % q)
	Settings.quality = Settings.Quality.LOW
	LowSaves.held["aniso"] = true
	Settings.apply_render_quality(env, vp)
	assert_eq(vp.anisotropic_filtering_level, Viewport.ANISOTROPY_4X, "put back")


func test_the_measuring_tool_loads() -> void:
	assert_true((load("res://tools/low_split.gd") as GDScript).can_instantiate())

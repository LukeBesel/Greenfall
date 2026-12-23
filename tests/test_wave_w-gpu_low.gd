extends GutTest
## systems/low_saves.gd: work the graphics chip is spared on Low, each saving with a switch of its own.
## What it saves can only be timed on a screen (`--low-split`); here: only Low saves, every saving can
## be put back alone, and the shaders and the script mean the same bit.

## Name of the saving -> the shaders that look at it.
const SHADERS: Dictionary = {
	"ground": ["planet/sphere/sphere_ground.gdshader"],
}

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


## The bit is a plain number in the shader: it has to be the one LowSaves sets. A shader that no longer
## compiles lists none of its values.
func test_shaders_look_at_the_bit_of_their_name() -> void:
	for name_: String in SHADERS:
		var bit: int = int(LowSaves.BITS.get(name_, 0))
		assert_gt(bit, 0, name_)
		for path: String in SHADERS[name_]:
			var shader := load("res://" + path) as Shader
			assert_true(shader.code.contains("global uniform int low_saves;"), path)
			assert_true(shader.code.contains("(low_saves & %d)" % bit), "%s asks for %s" % [path, name_])
			assert_gt(shader.get_shader_uniform_list().size(), 5, "%s compiles" % path)


## Side by side: how much of each side the ground mixes, before and with "ground" on. No side jumps, and
## the ones left out were worth next to nothing.
func test_the_sides_left_out_of_the_ground_were_worth_next_to_nothing() -> void:
	var code: String = (load("res://planet/sphere/sphere_ground.gdshader") as Shader).code
	assert_true(code.contains("w = max(w - 0.02, vec3(0.0));"), "the sum below is the shader's")
	var left_out: int = 0
	var most: float = 0.0
	var step: float = 0.0
	var last := Vector3.INF
	for i: int in 900:
		var a: float = deg_to_rad(i * 0.1)
		var n := Vector3(sin(a) * 0.95, cos(a), sin(a) * 0.3).normalized().abs()
		var w := n * n * n * n
		w /= w.x + w.y + w.z
		var t := (w - Vector3.ONE * 0.02).max(Vector3.ZERO)
		t /= t.x + t.y + t.z
		most = maxf(most, t.distance_to(w))
		if last != Vector3.INF:
			step = maxf(step, t.distance_to(last))
		last = t
		left_out += int(t.x == 0.0) + int(t.y == 0.0) + int(t.z == 0.0)
	assert_lt(most, 0.05)
	assert_lt(step, 0.02, "no side jumps")
	assert_gt(left_out, 700, "about one side in three is not read")

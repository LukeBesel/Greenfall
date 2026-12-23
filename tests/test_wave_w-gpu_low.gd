extends GutTest
## systems/low_saves.gd: work the graphics chip is spared on Low, each saving with a switch of its own.
## What it saves can only be timed on a screen (`--low-split`); here: only Low saves, every saving can
## be put back alone, and the shaders and the script mean the same bit.

## Name of the saving -> the shaders that look at it.
const SHADERS: Dictionary = {
	"ground": ["planet/sphere/sphere_ground.gdshader"],
	"sky": ["planet/orbit/orbit_sky.gdshader"],
	"facades": ["art/shaders/building_city.gdshader"],
	"relief": ["art/shaders/building_city.gdshader", "art/shaders/junk_piece.gdshader"],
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


## A texture read beside a pixel that skips it has no width to go by, which can draw a line where the
## dirt ends. The change of the cover from pixel to pixel has to be asked for outside the branch.
func test_the_edge_of_the_dirt_is_read_on_both_sides() -> void:
	var code: String = (load("res://planet/sphere/sphere_ground.gdshader") as Shader).code
	var asks: int = code.find("float seen = dirty - fwidth(dirty);")
	assert_gt(asks, 0)
	assert_gt(code.find("if (!thrift || seen < 0.999) {"), asks)
	assert_false(code.contains("dirty < 0.999"))


## Junk between 23 and 26 m is drawn with its far shape on Low. Hysteresis stays: what is near stays near
## a few metres longer.
func test_the_ring_of_full_junk_is_smaller_on_low_only() -> void:
	assert_eq(JunkLod.NEAR_RADIUS.slice(1), [32.0, 32.0, 44.0] as Array[float])
	assert_eq(JunkLod.NEAR_RADIUS[0], 23.0)
	assert_gt(JunkLod.NEAR_RADIUS[0], JunkLod.HEAVY_RADIUS[0], "the ring of the heavy models lies inside")
	var grid := SphereGrid.for_hex_size(5, 10.0)
	var field := SphereField.new(grid, SphereTerrain.new(grid, 4471), SphereCells.new(grid.cell_count()), 4471)
	var cell: int = grid.cell_at(Vector3(0.3, 0.8, 0.2).normalized())
	var at: Vector3 = field.hex_center(cell)
	for q: int in [Settings.Quality.LOW, Settings.Quality.MEDIUM]:
		Settings.quality = q
		var view := SphereJunkView.new()
		add_child_autofree(view)
		view.setup(field)
		assert_eq(view._band_for(cell, at + at.normalized() * 25.0, 0), 0 if q == Settings.Quality.LOW else 1, "25 m off, preset %d" % q)
		assert_eq(view._band_for(cell, at + at.normalized() * 25.0, 1), 1, "it was near: it stays so")
		assert_ne(view._band_for(cell, at + at.normalized() * 21.0, 0), 0, "21 m off")


## A cloud layer Low leaves out counts as its mean, so there are as many clouds as before.
func test_the_plain_clouds_keep_the_mean_of_what_they_leave_out() -> void:
	var code: String = (load("res://planet/orbit/sky_clouds.gdshaderinc") as ShaderInclude).code
	var spared: int = 0
	for line: String in code.split("\n"):
		if line.contains("plain < "):
			for part: String in line.split("plain < ").slice(1):
				assert_true(part.contains(": 0.5"), line.strip_edges())
				spared += 1
	assert_eq(spared, 7, "3 layers less in the sky, 4 more in its light map")


## Verdance has clouds of its own (harbour_sky): Low has to spare something there too.
func test_the_first_planets_clouds_are_plain_on_low_too() -> void:
	var deck: String = (load("res://planet/orbit/sky_clouds.gdshaderinc") as ShaderInclude).code
	assert_true(deck.contains("return harbour_clouds(col, d, e, c1, cm, vism, lift, plain);"), "Low's word reaches them")
	var own: String = (load("res://planet/orbit/harbour_clouds.gdshaderinc") as ShaderInclude).code
	assert_eq(own.count("(plain < 1 ? cloud_field("), 2, "the finest layer of the bank and of the fringe")
	assert_eq(own.count(" : 0.5)"), 2, "each counts as its mean")
	for name_: String in ["cloud_bank(", "cloud_fringe("]:
		assert_eq(own.count(" = " + name_), 3, name_)
	assert_eq(own.count(", plain);"), 6, "every look at the clouds")

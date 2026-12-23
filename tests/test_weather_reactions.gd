extends "res://addons/gut/test.gd"
## Lumi, the crew and the plants take a little notice of the weather (planet/weather/weather_reactions.gd).

const CFG := {"layers": {}, "spells": [
	{"id": "sand", "wind": 1.4, "lamps": 1.5, "leaves": "sand"},
	{"id": "gold", "wind": 0.8, "lovely": true},
	{"id": "plain"}]}

var _flags: Dictionary
var _calm: bool


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = _flags.duplicate(true)
	_calm = Settings.reduced_motion
	Settings.reduced_motion = false


func after_each() -> void:
	GameState.flags = _flags
	Settings.reduced_motion = _calm
	FloraKit.set_wind(1.0)
	RobotVisual.light_lamps(1.0)


class World extends Node3D:
	var patch: Patch


## A world with this weather in it; its nodes only move when a test steps them.
func _reactions(spell: String, lumi: Patch = null) -> WeatherReactions:
	var world := World.new()
	world.patch = lumi
	add_child_autofree(world)
	var sky := SkyDirector.new()
	world.add_child(sky)
	sky.set_process(false)
	var w := PlanetWeather.new()
	w.sky = sky
	w.planet = "test"
	w.setup(CFG)
	w.hold(spell)
	world.add_child(w)
	w.set_process(false)
	var r := WeatherReactions.make(w, world)
	w.add_child(r)
	r.set_process(false)
	return r


## Lumi standing on a globe, his idle clock running.
func _lumi() -> Patch:
	var p := Patch.new()
	var inp := FeelProbe.FeelInput.new()
	inp.world_space = true
	p.input = inp
	p.enable_sphere(SphereSurface.new(1840.0), null)
	add_child_autofree(p)
	p.place_on_sphere(Vector3.UP * 1840.0, Vector3.FORWARD)
	for i: int in 1200:
		await get_tree().physics_frame
		if p._idle_time > 0.5:
			break
	return p


func _run(r: WeatherReactions, seconds: float) -> void:
	for i: int in ceili(seconds / 0.2):
		r.step(0.2)


func test_the_plants_feel_the_wind_and_get_their_own_back() -> void:
	var mat: ShaderMaterial = FloraKit.material()
	var crown: ShaderMaterial = FloraKit.material_near_fade()
	var flag := ShaderMaterial.new()
	flag.shader = load("res://art/shaders/fabric.gdshader")
	flag.set_shader_parameter("sway", 0.16)
	FloraKit.sways(flag, "sway", 0.16)
	var r := _reactions("sand")
	r.step(0.2)
	assert_lt(r.wind, 1.05, "slowly")
	_run(r, 6.0)
	assert_almost_eq(float(mat.get_shader_parameter("wind")), 1.4, 0.021)
	assert_almost_eq(float(crown.get_shader_parameter("wind")), 1.4, 0.021)
	assert_almost_eq(float(flag.get_shader_parameter("sway")), 0.16 * 1.4, 0.004)
	var late := ShaderMaterial.new()
	late.shader = flag.shader
	FloraKit.sways(late, "sway", 0.09)
	assert_almost_eq(float(late.get_shader_parameter("sway")), 0.09 * 1.4, 0.004, "cloth hung up during the wind feels it too")
	r.weather.hold("-")
	_run(r, 6.0)
	assert_eq(float(mat.get_shader_parameter("wind")), 1.0, "exactly")
	r.weather.hold("sand")
	_run(r, 6.0)
	r.weather.get_parent().remove_child(r.weather)
	assert_eq(float(mat.get_shader_parameter("wind")), 1.0, "leaving the planet in a wind")
	assert_eq(float(crown.get_shader_parameter("wind")), 1.0)
	assert_eq(float(flag.get_shader_parameter("sway")), 0.16)
	r.weather.free()


func test_a_shower_stirs_the_plants_a_little() -> void:
	var r := _reactions("-")
	r.weather.sky.rain = 1.0
	_run(r, 4.0)
	assert_almost_eq(r.wind, 1.0 + WeatherReactions.RAIN_WIND, 0.001)
	assert_eq(r.leaves(), "wet")


func test_reduced_motion_never_adds_wind() -> void:
	Settings.reduced_motion = true
	var r := _reactions("sand")
	_run(r, 4.0)
	assert_eq(r.wind, 1.0)


func test_robot_lamps_brighten_and_go_back() -> void:
	RobotVisual._load_wparts()
	var r := _reactions("sand")
	_run(r, 8.0)
	assert_almost_eq(RobotVisual._lamp_mat.albedo_color.srgb_to_linear().r, 1.5, 0.03)
	r.weather.get_parent().remove_child(r.weather)
	assert_eq(RobotVisual._lamp_mat.albedo_color, Color.WHITE)
	r.weather.free()


func test_lumi_shakes_off_the_sand_at_most_once_in_90_s() -> void:
	var p: Patch = await _lumi()
	var r := _reactions("sand", p)
	p.idle_life.squint = 0.0
	p._idle_time = 4.0
	_run(r, WeatherReactions.SHAKE_FIRST - 1.0)
	assert_eq(p.idle_life.script_fidgets.size(), 0, "not the moment the sand comes")
	for i: int in 10:
		if p.idle_life.script_fidgets.is_empty():
			r.step(0.2)
	assert_eq(str(p.idle_life.script_fidgets[0][1]), "shake")
	p.idle_life.script_fidgets = []  # he has begun it
	r.step(0.2)
	assert_eq(r._shake_in, WeatherReactions.SHAKE_GAP)
	_run(r, 80.0)
	assert_eq(p.idle_life.script_fidgets.size(), 0)


func test_a_shake_he_has_no_time_for_is_forgotten() -> void:
	var p: Patch = await _lumi()
	var r := _reactions("sand", p)
	p._idle_time = 4.0
	r._shake_in = 0.0
	r.step(0.2)
	assert_eq(p.idle_life.script_fidgets.size(), 1)
	p.idle_life.busy = true
	r.step(0.2)
	assert_eq(p.idle_life.script_fidgets.size(), 0)
	r._shake_in = 0.0
	(p.input as FeelProbe.FeelInput).scoop = true
	r.step(0.2)
	assert_eq(p.idle_life.script_fidgets.size(), 0, "never while he works")
	(p.input as FeelProbe.FeelInput).scoop = false


func test_the_whole_shake_plays_and_nothing_is_left_behind() -> void:
	var p: Patch = await _lumi()
	var r := _reactions("sand", p)
	p._idle_time = 4.0
	r._shake_in = 0.0
	var seen: bool = false
	for i: int in 360:
		await get_tree().physics_frame
		if i % 12 == 0:
			r.step(0.2)
		seen = seen or p.idle_life.fidget == "shake"
	assert_true(seen, "he shakes")
	assert_eq(p.idle_life.fidget, "")
	assert_gt(p._idle_time, 6.0, "his idle clock runs on")
	assert_gt(p.idle_life.squint, 0.1, "lids a little lower in the sand")
	assert_lte(p.idle_life.squint, 0.22)
	r.weather.get_parent().remove_child(r.weather)
	assert_eq(p.idle_life.squint, 0.0)
	r.weather.free()


func test_he_looks_up_once_when_a_lovely_spell_begins() -> void:
	var p: Patch = await _lumi()
	var r := _reactions("gold", p)
	p._idle_time = 4.0
	await get_tree().physics_frame
	p.idle_life._fidget_at = 20.0
	r.step(0.2)
	assert_eq(str(p.idle_life.target.get("id", "")), "weather")
	await get_tree().physics_frame
	assert_gt(p.idle_life._gaze.y, 0.1, "up")
	p.idle_life.target = {}
	_run(r, 10.0)
	assert_true(p.idle_life.target.is_empty(), "once")


func test_reduced_motion_keeps_lumi_still() -> void:
	var p: Patch = await _lumi()
	Settings.reduced_motion = true
	for spell: String in ["sand", "gold"]:
		var r := _reactions(spell, p)
		p._idle_time = 6.0
		p.idle_life.target = {}
		r._shake_in = 0.0
		_run(r, 5.0)
		assert_eq(p.idle_life.script_fidgets.size(), 0)
		assert_true(p.idle_life.target.is_empty())


func test_the_nearest_robot_nods_in_sand_and_in_nothing_else() -> void:
	var bot := Bot.new()
	var v := RobotVisual.new()
	bot.visual = v
	add_child_autofree(bot)
	bot.add_child(v)
	bot.add_to_group("robot")
	for c: Array in [["plain", false], ["sand", true]]:
		var r := _reactions(c[0])
		r.weather.sky.player_fn = func() -> Vector3: return Vector3(3, 0, 0)
		v._head_pitch_v = 0.0
		r._nod_in = 0.0
		r.step(0.2)
		assert_eq(v._head_pitch_v != 0.0, c[1], c[0])


class Bot extends Node3D:
	var visual: RobotVisual

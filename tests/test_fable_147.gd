extends GutTest
## [F147] The bearing across the Wend Bridge ramp at walking speed and at full boost, on the real
## Verdance survey. Lumi is moved by SphereMotor's own speed rule (systems/fable/f147/
## speed_follower.gd). docs/fable/F147.md has the full counts; this file runs a spread sample.

const Fixture := preload("res://systems/fable/f146/journey_fixture.gd")
const Probe := preload("res://systems/fable/f147/speed_probe.gd")
const LineUp := preload("res://systems/fable/f147/ramp_line_up.gd")
const Follower := preload("res://systems/fable/f147/speed_follower.gd")

var fx: Fixture


func before_all() -> void:
	fx = Fixture.new()
	fx.build(self)
	fx.open_bridge(true)


func after_all() -> void:
	fx.restore()


func _mode(rows: Array[Dictionary], name: String) -> Dictionary:
	for r: Dictionary in rows:
		if r.mode == name:
			return r
	return {}


func test_follower_reaches_the_motors_speeds() -> void:
	var f := Follower.new(fx.globe, fx.pad)
	var west: PackedInt32Array = fx.bank_edges().west
	var start := fx.ground(west[0])
	var far := func(_here: Vector3) -> Vector3: return fx.pad
	var walk: Dictionary = f.run(start, far, false, 0.0, 3.0)
	assert_almost_eq(float(walk.top_mps), 4.6, 0.1, "walking top speed")
	var boost: Dictionary = f.run(start, far, true, 0.0, 3.0)
	assert_almost_eq(float(boost.top_mps), 18.4, 0.3, "boost is four times the walk")


func test_west_bank_has_no_reversal_at_any_speed() -> void:
	var rows: Array[Dictionary] = Probe.run(fx, 14, false, "west")
	for r: Dictionary in rows:
		assert_eq(int(r.lane), int(r.starts), r.mode)
		assert_eq(int(r.reversals), 0, r.mode)


## REPRODUCTION of the open defect. Delete when Bellford.crossing_target's line-up is changed;
## the next test holds the requirement.
func test_boost_overshoots_the_games_line_up_and_the_arrow_swings_back() -> void:
	var rows: Array[Dictionary] = Probe.run(fx, 8, false, "east")
	var walk := _mode(rows, "walk")
	var late := _mode(rows, "boost +0.25 s")
	assert_eq(int(late.lane), int(late.starts), "he still gets there")
	assert_gt(int(late.reversals), int(walk.reversals) + 5, "many more about-turns at boost")
	assert_gt(float(late.metres), float(walk.metres) * 1.4, "and far more ground covered hunting for the spot")


func test_moving_line_up_keeps_boost_close_to_the_walked_distance() -> void:
	var game: Array[Dictionary] = Probe.run(fx, 8, false, "east")
	var fixed: Array[Dictionary] = Probe.run(fx, 8, false, "east", true)
	for r: Dictionary in fixed:
		assert_eq(int(r.lane), int(r.starts), "%s arrives" % r.mode)
		assert_lt(int(r.rail), 2, "%s keeps off the rails" % r.mode)
	var walked := float(_mode(game, "walk").metres)
	assert_lt(float(_mode(fixed, "boost +0.25 s").metres), walked * 1.2, "boost covers about the walked distance")
	assert_lt(float(_mode(fixed, "boost +0.25 s").secs), float(_mode(game, "boost +0.25 s").secs) * 0.75, "and is quicker than hunting")
	assert_lt(float(_mode(fixed, "walk").metres), walked * 1.1, "walking is not made longer")
	assert_lt(int(_mode(fixed, "boost +0.25 s").reversals), int(_mode(game, "boost +0.25 s").reversals))


func test_line_up_only_replaces_the_line_up_point() -> void:
	var elsewhere := fx.ground(fx.home)
	var east: PackedInt32Array = fx.bank_edges().east
	assert_eq(LineUp.aim(fx.town, fx.ground(east[0]), false, 18.0, elsewhere), elsewhere)


func test_line_up_always_enters_the_mouth_inside_the_rails() -> void:
	var span := fx.town.bridge
	var spot := LineUp.approach(fx.town, false)
	var half := span.width * 0.5
	for out: float in [1.5, 3.0, 6.0, 12.0, 25.0]:
		for lat: float in [-20.0, -6.0, -3.0, -1.0, 0.0, 2.5, 8.0, 30.0]:
			for speed: float in [0.0, 4.6, 18.4]:
				var pos := span.to_global(Vector3(span.length + out, 0.0, lat))
				var aim := span.to_local(LineUp.aim(fx.town, pos, false, speed, spot))
				assert_almost_eq(aim.z, 0.0, 0.05, "the aim is on the axis")
				assert_lt(aim.x, span.length + out + 0.01, "and never behind him")
				if aim.x < span.length:
					# Where the straight line crosses the mouth.
					var at_mouth := lat * (span.length - aim.x) / (span.length + out - aim.x)
					assert_lt(absf(at_mouth), half - LineUp.RAIL_MARGIN_M + 0.01, "out %.1f lat %.1f speed %.1f" % [out, lat, speed])
	# Beside the rail the game's own back-out step is kept.
	var beside := span.to_global(Vector3(span.length - 2.0, 0.0, half + 0.7))
	assert_eq(LineUp.aim(fx.town, beside, false, 4.6, spot), spot)

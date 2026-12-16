extends "res://tests/test_pace.gd"
const Ferry := preload("res://systems/field_relics.gd")

func test_echo_has_no_junk_multiplier() -> void:
	GameState.flags={}
	var detector: PartDetector = autofree(PartDetector.new())
	var base := detector.range_m()
	for density in [10,100,1000]:
		GameState.flags={}
		var values := []
		for passes in [0,1,5]:
			for i in passes: assert_eq(Ferry.reward("echo"),passes==1)
			var amount := 0.0
			var hits := 0
			var r := RandomNumberGenerator.new()
			r.seed=183
			for i in density:
				if r.randf()<float(Economy.robot_cfg.part_drop.electronics):
					hits+=1
					amount+=RobotParts.value(0)
			assert_almost_eq(detector.range_m(),base+(5.0 if passes else 0.0),0.001)
			values.append(amount)
		assert_eq(values[0],values[1])
		assert_eq(values[1],values[2])
		print("F183 electronics=",density," common equivalent=",values)
	assert_true(Ferry.reward("fare"))
	assert_false(Ferry.reward("fare"))
	assert_eq(GameState.get_currency("parts").to_float(),30.0)

extends "res://tests/test_pace.gd"

func test_hour_without_buried_loot() -> void:
	var price := Economy.upgrade_cost("detector_range",0).to_float()
	var gain := Economy.stat_with_upgrade_level("detector_range",1)-Economy.stat("detector_range")
	assert_gt(price,0.0)
	assert_gt(gain,0.0)
	for id in ["metal","electronics","plastic"]:
		var chance := float(Economy.robot_cfg.part_drop.get(id,0))
		var totals := []
		for invest in [false,true]:
			GameState.upgrades={"detector_range":int(invest)}
			var rng := RandomNumberGenerator.new()
			rng.seed=181
			var drops := 0
			var yield_parts := 0.0
			for i in int(Economy.stat("scoop_rate")*3600):
				if rng.randf()<chance:
					drops+=1
					yield_parts+=RobotParts.value(0)
			totals.append([drops,yield_parts])
		assert_eq(totals[0],totals[1])
		print("F181 ",id," matched drops and common equivalent=",totals[0]," cost=",price," gain=",gain)

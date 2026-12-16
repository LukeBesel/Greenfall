extends "res://tests/test_pace.gd"

func test_sled_purchase_before_crossing() -> void:
	GameState.flags = {"wend_local_route":true}
	GameState.upgrades = {"compartment_size":1,Pace.UP_BALER:1,Pace.UP_LIFT:1}
	HoverSled.register_upgrade()
	var price := Economy.upgrade_cost(HoverSled.UPGRADE_ID).to_float()
	var value := float(Economy.evaluate_cube({"metal":7.0,"plastic":7.0},15.0,1.0).value.to_float())*Hub.trade_mult()
	var sales := ceili(price/value)
	for i in sales:
		GameState.add_currency("cubes",BigNum.from_float(value))
	assert_eq(Economy.buy_upgrade(HoverSled.UPGRADE_ID),1)
	assert_eq(HoverSled.owned_tier(),1)
	assert_false(Bellford.bridge_fixed())
	assert_false(Homeward.charted(1,[0.0]))
	assert_false(Homeward.charted(1,[0.149]))
	assert_true(Homeward.charted(1,[0.15]))
	var meters := 1866.982
	var walk := meters/SphereMotor.new().speed
	print("F185 sales=",sales," price=",price," value=",value," walking=",walk," riding=",walk/float(HoverSled.tune(1).speed_mult))

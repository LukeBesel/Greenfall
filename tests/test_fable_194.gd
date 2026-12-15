extends "res://tests/test_bot_fabricator.gd"

func test_recover_held_haul() -> void:
	var f := _verdance_fab()
	f.set_mix({})
	f.cap = 1
	f.enqueue("haulbug")
	f.enqueue("scoopie")
	f.set_paused(false)
	var room := [1]
	var open := [false]
	var deliveries := []
	f.count_fn = func(): return room[0]
	f.spawn_fn = func(rid,_tier):
		if not open[0]: return false
		deliveries.append(rid)
		return true
	var keep := f.reserve()
	var price := BotFabricator.robot_cost("haulbug","verdance")
	_give(keep.cubes+price.cubes,keep.parts+price.parts-1)
	f.tick(180)
	assert_eq(f.queue(),["haulbug","scoopie"])
	room[0] = 0
	f.tick(180)
	assert_eq(f.queue(),["haulbug","scoopie"])
	_give(keep.cubes+price.cubes,keep.parts+price.parts)
	f.tick(180)
	assert_eq(f.queue(),["scoopie"])
	for i in 5:
		f.tick(180)
		assert_eq(deliveries,[])
		assert_eq(BotFabricator.state("verdance").cur,"haulbug")
	open[0] = true
	f.tick(1)
	assert_eq(deliveries,["haulbug"])
	assert_eq(f.queue(),["scoopie"])
	for id in price:
		assert_eq(int(GameState.get_currency(id).to_float()),int(keep[id]))

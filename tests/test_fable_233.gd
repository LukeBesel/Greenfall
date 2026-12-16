extends "res://tests/test_bot_fabricator.gd"

func test_delayed_resume() -> void:
	var was := Loader.active
	var sf := SphereFleet.new()
	add_child_autofree(sf)
	sf.crew = _crew()
	var key := "bay_orders_"+PlanetSteps.planet()
	GameState.flags[key]={"home":{"type":"scoopie","left":60.0}}
	var f := _verdance_fab()
	f.cap = 1
	f.set_paused(false)
	_give(1e8,1e6)
	var ready := []
	f.count_fn = func(): return ready.size()
	f.spawn_fn = func(id,_tier):
		ready.append(id)
		return true
	f.tick(1.0)
	var t: float = BotFabricator.state("verdance").t
	Loader.active=true
	sf._process(120.0)
	f._process(120.0)
	assert_eq(BotFabricator.state("verdance").t,t)
	assert_eq(sf.bay_orders().home.left,0.0)
	Loader.active=false
	f._process(120.0)
	f._process(0.016)
	assert_eq(ready.size(),1)
	Loader.active=was

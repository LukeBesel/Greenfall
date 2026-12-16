extends "res://tests/test_bot_fabricator.gd"

func test_gate_clock_quantization() -> void:
	var f := _verdance_fab()
	var threshold := Homeward.leave_pct(0)
	assert_almost_eq(threshold,0.15,0.00001)
	for hz in [1,10,30,60,120]:
		var rng := RandomNumberGenerator.new()
		rng.seed=239
		var globe: OrbitPlanet = autofree(OrbitPlanet.new())
		globe.grid=_g5
		globe.cells=SphereCells.new(_g5.cell_count())
		globe.cells.junk.fill(1.0)
		globe.cells.refresh_all()
		var manager: SiteManager = autofree(SiteManager.new())
		globe.sites=[{"cell":100}]
		manager.setup(globe,"verdance",globe.sites)
		var order: Array = Array(manager.regions[0])
		var total := manager.live_counts().y
		var need := ceili(total*threshold)
		var clean := 0
		assert_eq(manager.live_counts().x,0)
		var at := 0
		var paid := 0
		var workers := [0]
		var delivered := [0]
		GameState.flags.erase("fabricator")
		BotFabricator.state("verdance").built=true
		f.set_paused(false)
		f.set_protected_funds(false)
		f.set_mix({"scoopie":1})
		f.count_fn=func(): return workers[0]
		f.spawn_fn=func(_id,_tier):
			workers[0]+=1
			return true
		_give(1e5,1e4)
		var clear_at := 120
		for tick in range(1,121*hz+1):
			f.tick(1.0/hz)
			if workers[0] and not delivered[0]: delivered[0]=tick
			while clean < floori(minf(1.0,float(tick)/(clear_at*hz))*need):
				globe.cells.set_junk(order.pop_at(rng.randi_range(0,order.size()-1)),0.0)
				clean+=1
			if tick==clear_at*hz:
				paid=100000-int(GameState.get_currency("cubes").to_float())
			if not at and Homeward.charted(1,[manager.planet_fraction()]): at=tick
		print("F239 land=",manager.live_counts()," hz=",hz," chart=",float(at)/hz," delivered=",float(delivered[0])/hz," spent at chart=",paid)
		assert_eq(at,120*hz)
		assert_lte(absi(delivered[0]-at),1)
		assert_eq(workers[0],1)

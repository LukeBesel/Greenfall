extends "res://tests/test_event_save.gd"

func test_reentry_footprint() -> void:
	var old := [GameState.flags,GameState.orbit]
	GameState.flags = {"has_baler":true,"has_signal_finder":true}
	GameState.orbit = {}
	var grid := SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ,GlobeSpec.HEX_M)
	var snapshots := []
	var peak := 0
	for i in 10:
		var globe := OrbitPlanet.new()
		globe.grid=grid
		globe.cells=SphereCells.new(grid.cell_count())
		var sm := SiteManager.new()
		globe.add_child(sm)
		globe.site_manager=sm
		globe.sites=[{"cell":100},{"cell":3000}]
		sm.setup(globe,"verdance",globe.sites)
		sm.set_built(1)
		var world := _world()
		var ev := _events(world)
		var kind := "rain_shower" if i%2 else "rare_part_signal"
		ev._process(0.1)
		assert_true(ev.start(kind,true))
		ev._process(0.1)
		ev=_reload(world,ev)
		ev._process(0.1)
		assert_eq(ev.active.get("id"),kind)
		GameState.flags["bay_orders_verdance"]={"home":{"type":"scoopie","left":0.0,"paid":{"parts":30,"cubes":150}}}
		var data := JSON.parse_string(JSON.stringify([GameState.flags,sm.save_state()])) as Array
		GameState.flags=data[0]
		sm.load_state(data[1])
		assert_true(bool(sm.built[1]))
		peak=maxi(peak,OS.get_static_memory_usage())
		var ref := weakref(globe) as WeakRef
		ev.cancel()
		world.queue_free()
		globe.free()
		assert_null(ref.get_ref())
		await wait_process_frames(2)
		snapshots.append([OS.get_static_memory_usage(),Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	print("F238 peak sampled=",peak," retained=",snapshots)
	assert_lte(float(snapshots[-1][1]),float(snapshots[2][1])+2)
	GameState.flags=old[0]
	GameState.orbit=old[1]

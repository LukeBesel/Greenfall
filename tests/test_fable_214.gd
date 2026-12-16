extends "res://tests/test_verdance_coverage.gd"

func test_moving_base_keeps_cell_progress() -> void:
	var state := _globe.cells
	for c in _sites.regions[0]:
		state.set_junk(c,50.0 if c%3==0 else 0.0)
	var snapshot := state.junk.duplicate()
	var start := _sites.region_counts(0)
	for hub in [HOME,_grid.cells_around(HOME,4)[-1],_hub,HOME]:
		var manager: SiteManager = autofree(SiteManager.new())
		var sites: Array[Dictionary] = [{"cell":hub}]
		manager.setup(_globe,"verdance",sites)
		var count := manager.region_counts(0)
		var dirty := 0
		for c in manager.regions[0]:
			if snapshot[c]>0: dirty+=1
		assert_eq(count.y-count.x,dirty)
		assert_eq(snapshot,state.junk)
		if hub==HOME: assert_eq(count,start)
		print("F214 hub=",hub," counts=",count)

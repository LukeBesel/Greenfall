extends "res://tests/test_zones_clear.gd"

func test_separate_dirty_island() -> void:
	for center in [100,200,300,400,500]:
		var crew := _crew(1)
		var ring := _g.cells_around(center,8)
		var link: int = _g.neighbors(center)[0]
		var island := ring[-1]
		assert_false(island in _g.neighbors(link))
		for c in [center,link,island]:
			crew.cells.state[c] = 0
			crew.cells.junk[c] = 100.0
			crew.set_zone_cell("clean",c,true)
		crew.cells.state[center] = 1
		assert_eq(crew.prune_zones(),0)
		crew.cells.state[link] = 1
		assert_eq(crew.prune_zones(),2)
		assert_eq(crew.zones.clean,{island:true})
		for tick in 10: assert_eq(crew.prune_zones(),0)
		crew.cells.state[island] = 1
		assert_eq(crew.prune_zones(),1)
		assert_false(crew.zones.has("clean"))

extends "res://tests/test_zones_clear.gd"

func test_moving_mask_paint_then_erase() -> void:
	var cmd: SphereCommand = autofree(SphereCommand.new())
	cmd.grid = _g
	cmd.crew = _crew(1)
	cmd.coverage = SphereCommand.SignalMask.new(_g)
	var edge := _g.cells_around(100,12)[-1]
	var expected := {}
	for step in 24:
		var src := 100 if step%2==0 else edge
		var other := edge if src==100 else 100
		cmd.coverage.clear()
		cmd.coverage.add_source(_g.centers[src],1.0,src)
		cmd._brush(src,1)
		expected[src] = true
		cmd._brush(other,-1)
		assert_ne(cmd.dispatch_hint,"")
		assert_eq(cmd.crew.zones.clean,expected)
		cmd.coverage.add_source(_g.centers[other],1.0,other)
		cmd._brush(other,-1)
		expected.erase(other)
		assert_eq(cmd.dispatch_hint,"")
		cmd.coverage.clear()
		cmd.coverage.add_source(_g.centers[src],1.0,src)
		cmd._brush(other,1)
		assert_eq(cmd.crew.zones.clean,expected)

extends "res://tests/test_verdance_coverage.gd"

func test_shore_after_recall() -> void:
	var next := _grid.cells_around(HOME,10)[-1]
	_team.hubs=PackedInt32Array([HOME,next])
	var skimmers := []
	for site in [HOME,next]:
		var lake: int = _grid.neighbors(site)[0]
		_team.cells.state[lake]=5
		skimmers.append(_team.spawn("skimmer",0,lake,site))
	var driver := _team.spawn("haulbug",0,HOME,HOME)
	var away := _team.spawn("haulbug",0,next,next)
	_team.transfer(away,HOME)
	var peak := 0
	for tick in 12:
		for unit in skimmers:
			unit.hopper=3.0
			_team._drop_bale(unit)
		_team.run_far(5.0,0.5)
		peak=maxi(peak,_team.bales.size())
	print("F217 peak=",peak," pending=",_team.bales.size()," cash=",_team.cashed)
	assert_lte(_team.bales.size(),24)
	assert_eq(driver.hub,HOME)
	_team.transfer(away,next)
	_team.run_far(600.0,0.5)
	print("F217 left=",_team.bales.size()," cash=",_team.cashed)
	assert_eq(_team.bales.size(),0)
	assert_gt(_team.cashed,0.0)

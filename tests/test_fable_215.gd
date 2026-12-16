extends "res://tests/test_verdance_coverage.gd"

func test_seeded_coast_fragments() -> void:
	var cells := _globe.cells
	for seed_id in [215,4471,4473,4477]:
		var random := RandomNumberGenerator.new()
		random.seed=seed_id
		var expected := 0
		var last := -1
		for c in _sites.regions[0]:
			var kind := random.randi_range(0,4)
			cells.set_state(c,5 if kind==0 else 0)
			cells.set_flag(c,SphereCells.F_HUB,kind==1)
			cells.set_junk(c,0.0 if kind>1 else 100.0)
			if kind>1:
				last=c
				expected+=1
		assert_eq(_sites.region_counts(0),Vector2i(expected,expected))
		assert_eq(_sites.restoration_of(0),1.0)
		cells.set_flag(last,SphereCells.F_SITE,true)
		cells.set_state(last,0)
		cells.set_junk(last,1.0)
		assert_eq(_sites.region_counts(0),Vector2i(expected-1,expected))
		print("F215 seed=",seed_id," eligible=",expected," blocked=",last)
		_sites._clear_cell(last)
		assert_eq(_sites.restoration_of(0),1.0)

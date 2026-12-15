extends GutTest

const Bugs := preload("res://planet/sites/scrap_beetles.gd")


func test_reapproach_from_both_sides_after_unload_and_continue() -> void:
	var original := GameState.to_dict().duplicate(true)
	GameState.new_game()
	var b := Bugs.new()
	add_child_autofree(b)
	b.set_physics_process(false)
	b.lumi = Patch.new()
	add_child_autofree(b.lumi)
	b.lumi.set_physics_process(false)
	b.sites = autofree(OrbitSites.new())
	b.sites.sm = autofree(SiteManager.new())
	b.sites.so = autofree(SliceOrbit.new())
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	b.sites.so.globe = globe
	globe.grid = SphereGrid.for_freq(16)
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.terrain = SphereTerrain.new(globe.grid)
	var paid := 0
	var start := GameState.get_currency("parts").to_float()
	for id in globe.grid.cell_count():
		if hash(id) % 43 != 0:
			continue
		var pt := globe.terrain.ground(globe.grid.centers[id])
		var step := SphereGrid.frame(pt.normalized()).x * 3.0
		b.lumi.global_position = pt + step
		b._find()
		if b.cell != id:
			if b.cell >= 0:
				b._clear()
			continue
		b._impact(pt)
		b._clear()
		GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
		b.lumi.global_position = pt - step
		b._find()
		assert_eq(b.cell, id)
		assert_eq(b.hits, 0)
		b._impact(pt)
		assert_eq(GameState.get_currency("parts").to_float(), start + paid * Bugs.REWARD)
		b._impact(pt)
		paid += 1
		for side in [-1, 1]:
			GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
			b.lumi.global_position = pt + step * side
			b._find()
			assert_ne(b.cell, id)
			if b.cell >= 0:
				b._clear()
			# Force stale delivery through the actual payout handler too.
			b.cell = id
			b.hits = 1
			b._impact(pt)
			assert_eq(GameState.get_currency("parts").to_float(), start + paid * Bugs.REWARD)
		if paid == 8:
			break
	print("F187 encounters=", paid, " earned=", GameState.get_currency("parts").to_float() - start)
	assert_eq(paid, 8)
	GameState.from_dict(original)

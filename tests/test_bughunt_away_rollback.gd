extends GutTest
## [bughunt] A profile older than a world's last landing (an older cloud copy, a restored backup)
## must not pay that landing's stay again (O169), and must not take it out of the next stay either.

var _keep: Array


func before_each() -> void:
	_keep = [CradleMode.profile, CradleMode.persist, GameState.flags, GameState.stats, GameState.currencies, GameState.orbit]
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState.orbit = {}
	RemoteProgress._acc = 0.0


func after_each() -> void:
	CradleMode.profile = _keep[0]
	CradleMode.persist = _keep[1]
	GameState.flags = _keep[2]
	GameState.stats = _keep[3]
	GameState.currencies = _keep[4]
	GameState.orbit = _keep[5]
	RemoteProgress._acc = 0.0
	RemoteProgress._dirty = false


func _crew() -> OrbitCrews:
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	globe.grid = SphereGrid.for_hex_size(5, 10.0)
	globe.cells = SphereCells.new(globe.grid.cell_count())
	var crews: OrbitCrews = autofree(OrbitCrews.new())
	crews.setup(globe)
	crews.crew = autofree(SphereCrew.new())
	var prior := SphereCrew.active
	crews.crew.visuals = false
	crews.crew.setup(globe.grid, globe.cells, null, SphereSurface.new(globe.grid.radius_m))
	SphereCrew.active = prior
	crews.crew.hub_cell = 100
	crews.crew.depot_cell = 100
	crews.crew.rings = 6
	crews.crew.spawn("scoopie", 0, 100)
	crews.crew.spawn("haulbug", 0, 100)
	return crews


func test_an_older_profile_neither_repays_the_last_stay_nor_shortens_the_next() -> void:
	var crews := _crew()
	var w: Dictionary = CradleMode.current_world()
	RemoteProgress.add_away(w, 400.0)
	var older: Dictionary = w.duplicate(true)  # the copy that comes back later
	RemoteProgress.add_away(w, 600.0)
	var first := RemoteProgress.arrive(crews)
	assert_eq(first.get("elapsed"), 1000.0, "the stay is paid on landing")
	var paid: float = GameState.get_currency("cubes").to_float()
	assert_gt(paid, 0.0)
	# The world's save keeps its landing receipt (GameState.flags); the profile is the older copy.
	w.clear()
	w.merge(older)
	assert_true(RemoteProgress.arrive(crews).is_empty(), "the paid stay is not paid again")
	assert_eq(GameState.get_currency("cubes").to_float(), paid)
	# The next trip: fifteen minutes away.
	RemoteProgress.add_away(w, 900.0)
	var next := RemoteProgress.arrive(crews)
	assert_eq(next.get("elapsed", 0.0), 900.0, "the whole new stay is paid")
	assert_true(RemoteProgress.arrive(crews).is_empty(), "once")

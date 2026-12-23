extends GutTest
## [last-tenth] After the ending: why the count stops, and where the last dirty ground is (story/free_play.gd).

var _keep: Array


func before_each() -> void:
	_keep = [GameState.orbit, GameState.flags, CradleMode.profile, CradleMode.persist]
	CradleMode.persist = false
	CradleMode.profile = {}
	GameState.orbit = {}
	GameState.flags = {}


func after_each() -> void:
	GameState.orbit = _keep[0]
	GameState.flags = _keep[1]
	CradleMode.profile = _keep[2]
	CradleMode.persist = _keep[3]


func _pct(k: int, v: float) -> void:
	(Homeward.state()["pct"] as Dictionary)[str(Homeward.planet_def(k)["id"])] = v


func test_the_count_says_once_why_it_stops() -> void:
	_pct(0, 0.67)
	assert_eq(FreePlay.limit_line(0), "", "still counting")
	_pct(0, Homeward.cap_for(0))
	var line := FreePlay.limit_line(0)
	for part: String in ["Verdance", "68%", "Deep Drill", "Ochre", "still counts later"]:
		assert_string_contains(line, part)
	assert_eq(FreePlay.limit_line(0), "", "once")
	Homeward.techs().append("deep_drill")
	assert_eq(FreePlay.limit_line(0), "", "the drill lifts the limit")
	_pct(0, Homeward.cap_for(0))
	assert_string_contains(FreePlay.limit_line(0), "80%", "the next limit has its own line")


func test_every_planet_with_a_limit_can_name_its_tool() -> void:
	for k: int in Homeward.planets().size():
		if Homeward.blocking_tech(k) == "":
			continue
		_pct(k, Homeward.cap_for(k))
		var line := FreePlay.limit_line(k)
		assert_string_contains(line, Homeward.planet_name(k))
		assert_false(line.contains("%s") or line.contains("?"), line)


func test_the_last_ground_is_marked_patch_by_patch() -> void:
	var grid := SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)
	var sm: SiteManager = autofree(SiteManager.new())
	sm.grid = grid
	sm.cells = SphereCells.new(grid.cell_count())
	sm.cells.junk.fill(0.0)
	sm.sites = [{"cell": 100}, {"cell": 3000}]
	sm.built = PackedByteArray([1, 1])
	sm.regions = [grid.cells_around(100, 5), grid.cells_around(3000, 5)]
	for i: int in 2:
		for c: int in sm.regions[i]:
			sm._region_of[c] = i
	assert_true(FreePlay.last_spots(sm).is_empty(), "all clean")
	sm.cells.set_junk(100, 1.0)
	sm.cells.set_junk(grid.neighbors(100)[0], 1.0)
	sm.cells.set_junk(3000, 1.0)
	var spots := FreePlay.last_spots(sm)
	assert_eq(spots.map(func(s: Dictionary) -> int: return s.n), [2, 1], "two patches, the bigger one first")
	assert_eq(FreePlay.left_by_base(sm), [2, 1] as Array[int])
	assert_almost_eq(spots[1].dir as Vector3, grid.centers[3000].normalized(), Vector3.ONE * 0.001)
	sm.cells.set_junk(3000, 0.0)
	assert_eq(FreePlay.last_spots(sm).size(), 1)
	for c: int in sm.regions[1]:
		sm.cells.set_junk(c, 1.0)
	assert_true(FreePlay.last_spots(sm).is_empty(), "before the last tenth the colours of the map are enough")
	assert_true(FreePlay.left_by_base(sm).is_empty())


func test_the_map_shows_the_marks_and_takes_them_away() -> void:
	var map := GlobeView.new()
	autofree(map)
	map._pivot = Node3D.new()
	add_child_autofree(map._pivot)
	map.areas_fn = func() -> Array: return []
	var now := {"spots": [{"dir": Vector3.UP, "n": 3}, {"dir": Vector3.RIGHT, "n": 1}]}
	map.spots_fn = func() -> Array: return now.spots
	map._place_spots()
	if map.progress_mode():
		assert_eq(map._spot_marks.get_child_count(), 2)
		now.spots = []
		map._place_spots()
		assert_null(map._spot_marks)
	else:
		fail_test("the map is not in progress mode")


func test_a_long_message_comes_in_two_rows_and_loses_nothing() -> void:
	var stack := NotifyStack.new()
	add_child_autofree(stack)
	var line := "Verdance counts as 68% clean for now. The rest needs Deep Drill from Ochre. Trash you clear still counts later."
	stack.push(line, "story")
	var said: String = (stack._rows[0]["label"] as Label).text
	assert_false(said.contains("still counts"), "the first row holds what fits: %s" % said)
	stack._process(NotifyStack.GAP_S + 0.1)
	assert_eq(stack.count(), 1, "the first row gets its reading time")
	stack._process(NotifyStack.PAGE_S - NotifyStack.GAP_S)
	assert_eq(stack.count(), 2)
	said += " " + (stack._rows[1]["label"] as Label).text
	assert_eq(said, line)
	assert_eq(stack.pending(), 0)


func test_short_messages_and_single_sentences_stay_whole() -> void:
	var face := UITheme.face("medium")
	assert_eq(NotifyStack.pages("Base upgraded: Harbour Yard.", face, 16, 220.0).size(), 1)
	assert_eq(NotifyStack.pages("One very long sentence that goes on and on without a stop until it needs far more than two lines of the row", face, 16, 220.0).size(), 1)
	assert_eq(NotifyStack.pages("地面还没有清理干净，请继续清理这里的垃圾，机器人会帮忙，请继续清理。清理过的垃圾以后仍然有效，机器人会帮忙，请继续清理。", face, 16, 220.0).size(), 2)

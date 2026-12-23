extends GutTest
## The opening film's run-through behind the loading screen (story/film_rehearsal.gd).


func _shots() -> Array:
	return Intro.timeline(Intro.load_table())


func test_every_shot_off_the_planet_is_drawn_from_start_to_end() -> void:
	var shots := _shots()
	var plan := FilmRehearsal.plan(shots)
	for i: int in shots.size():
		var at: Array = plan.filter(func(p: Vector2) -> bool: return int(p.x) == i).map(func(p: Vector2) -> float: return p.y)
		if str(shots[i]["set"]) == "world":
			assert_eq(at.size(), 0, "%s needs the planet" % shots[i]["id"])
			continue
		assert_gt(at.size(), 2, str(shots[i]["id"]))
		assert_lt(float(at[0]), 0.2)
		assert_gt(float(at[-1]), float(shots[i]["d"]) - 0.2)


func test_every_cue_is_seen_just_after_it() -> void:
	var shots := _shots()
	var plan := FilmRehearsal.plan(shots)
	for i: int in shots.size():
		if str(shots[i]["set"]) == "world":
			continue
		for c: Variant in shots[i]["cues"]:
			var from: float = minf(float(c[0]), float(shots[i]["d"]) - 0.2)
			assert_true(plan.any(func(p: Vector2) -> bool: return int(p.x) == i and p.y >= from and p.y <= from + 0.3), "%s %s" % [shots[i]["id"], c[1]])


func test_the_plan_runs_forward() -> void:
	var last := Vector2(-1, 0)
	for p: Vector2 in FilmRehearsal.plan(_shots()):
		assert_true(p.x > last.x or (p.x == last.x and p.y > last.y), str(p))
		last = p


func test_it_plays_silent_and_lets_the_loading_screen_go() -> void:
	var ld: LoadingScreen = get_node("/root/Loader")
	var said: Subtitles = Subtitles.current
	var brief: Variant = GameState.flags.get("onboard_brief")
	var r := FilmRehearsal.new()
	r._loader = ld
	add_child(r)
	assert_false(ld._holders.is_empty(), "the cover waits")
	for i: int in 200:
		if not is_instance_valid(r):
			break
		await get_tree().process_frame
	assert_false(is_instance_valid(r), "it ends by itself")
	assert_true(ld._holders.is_empty(), "and lets go")
	assert_eq(Subtitles.current, said, "no line was spoken")
	assert_eq(GameState.flags.get("onboard_brief"), brief)
	assert_false(get_viewport().disable_3d, "the game's own view is left alone")

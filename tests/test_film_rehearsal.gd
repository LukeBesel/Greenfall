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


func _to_its_end(r: Node) -> void:
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(r) and Time.get_ticks_msec() - t0 < 30000:
		await get_tree().process_frame


## The world is built with the game's scene disabled. Played after it, the rehearsal was most of the last
## stretch before the film.
func test_it_plays_while_the_world_round_it_is_built() -> void:
	var game := Node.new()
	game.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(game)
	var r := FilmRehearsal.new()
	r._loader = get_node("/root/Loader")
	game.add_child(r)
	await _to_its_end(r)
	assert_false(is_instance_valid(r), "it ended though the game stands still")


func test_the_stage_goes_up_piece_by_piece_and_is_the_same() -> void:
	var at_once := SpaceStage.new()
	add_child_autofree(at_once)
	var pieces := SpaceStage.new()
	pieces.in_pieces = true
	pieces.under_cover = true
	add_child_autofree(pieces)
	assert_eq(pieces.vp.msaa_3d, at_once.vp.msaa_3d, "the film's own antialiasing")
	pieces.raise()
	assert_false(pieces.whole(), "not all in one frame")
	var t0 := Time.get_ticks_msec()
	while not pieces.whole() and Time.get_ticks_msec() - t0 < 30000:
		await get_tree().process_frame
	assert_true(pieces.whole())
	assert_eq(pieces._pano.panorama, at_once._pano.panorama, "one sky for both")
	for id: String in ["space", "vault", "garden"]:
		assert_eq(_drawn(pieces.root_of(id)), _drawn(at_once.root_of(id)), id)
		assert_eq(pieces.root_of(id).visible, at_once.root_of(id).visible, id)


## What a set is made of: how many things to draw, and their triangles.
func _drawn(root: Node) -> Vector2i:
	var out := Vector2i.ZERO
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		out.x += 1
		if m.mesh:
			for s: int in m.mesh.get_surface_count():
				out.y += AssetLib.surf_arrays(m.mesh, s)[Mesh.ARRAY_VERTEX].size()
	return out


func test_it_plays_silent_and_lets_the_loading_screen_go() -> void:
	var ld: LoadingScreen = get_node("/root/Loader")
	var said: Subtitles = Subtitles.current
	var brief: Variant = GameState.flags.get("onboard_brief")
	var r := FilmRehearsal.new()
	r._loader = ld
	add_child(r)
	assert_false(ld._holders.is_empty(), "the cover waits")
	await _to_its_end(r)
	assert_false(is_instance_valid(r), "it ends by itself")
	assert_true(ld._holders.is_empty(), "and lets go")
	assert_eq(Subtitles.current, said, "no line was spoken")
	assert_eq(GameState.flags.get("onboard_brief"), brief)
	assert_false(get_viewport().disable_3d, "the game's own view is left alone")

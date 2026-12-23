extends GutTest
## Issue 98 V04: the Fairground's wake (planet/sites/character/fairground_wake.gd). The booth opens
## and lights first, then the crown lamps, then the carousel turns half a round on its rotor and
## stops in its home pose; the horses stay on their poles; it plays once, only on a live wake;
## a load or a rebuilt base shows it settled; reduced motion, pause and a far camera are respected.

const HUB: int = 2


func _character() -> BaseCharacter:
	var root := Node3D.new()
	add_child_autofree(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "prefab": "ruin_block", "transform": Transform3D.IDENTITY, "hub_index": HUB, "seed": 4471}, 1, 0.0)
	if not p.is_built:
		await p.rebuilt
	for n: Node in p.find_children("Character", "", true, false):
		if n is BaseCharacter:
			return n
	return null


func _wake(c: BaseCharacter) -> FairWake:
	for n: Node in c.get_children():
		if n is FairWake:
			return n
	return null


func after_each() -> void:
	Settings.reduced_motion = false
	get_tree().paused = false


func test_asleep_then_wakes_in_sequence_and_settles_home() -> void:
	var c: BaseCharacter = await _character()
	assert_not_null(c)
	var w: FairWake = _wake(c)
	assert_not_null(w, "the fair has its wake")
	if w == null:
		return
	assert_not_null(w.rotor, "a carousel was placed")
	assert_not_null(w.shutter, "a ticket booth was placed")
	assert_eq(w.horses.size(), 3)
	assert_eq(w.crown_lamps.size(), 4)
	# asleep: shutter down, lamps dark, no light, home pose
	assert_almost_eq(w.shutter.scale.y, 1.0, 0.001)
	assert_false(w.booth_is_lit())
	assert_eq(w.crown_lamps_lit(), 0)
	assert_false(w.light.visible)
	var home: float = w.rotor.rotation.y
	var home_xf: Transform3D = w.rotor.transform
	c.set_level(2)
	assert_true(w.playing, "a live broken -> powered change plays the wake")
	# step through it; note when each part first moves
	var first_booth: float = -1.0
	var first_crown: float = -1.0
	var first_turn: float = -1.0
	var shutter_up: float = -1.0
	var last_a: float = 0.0
	var max_bob: float = 0.0
	var steps: int = 0
	while w.playing and steps < 2000:
		w._process(0.05)
		steps += 1
		var a: float = absf(angle_difference(home, w.rotor.rotation.y))
		if first_booth < 0.0 and w.booth_is_lit():
			first_booth = w.t
		if shutter_up < 0.0 and w.shutter.scale.y <= FairWake.SHUTTER_MIN + 0.001:
			shutter_up = w.t
		if first_crown < 0.0 and w.crown_lamps_lit() > 0:
			first_crown = w.t
		if first_turn < 0.0 and a > 0.001:
			first_turn = w.t
		var turn: float = w.turn_at(w.t)
		assert_true(turn >= last_a - 0.0001, "the carousel only turns one way (t %.2f)" % w.t)
		last_a = turn
		for g: Node3D in w.horses:
			max_bob = maxf(max_bob, absf(g.position.y))
	assert_false(w.playing, "it stops")
	assert_almost_eq(w.t, FairWake.DURATION, 0.001)
	assert_gt(first_booth, 0.0)
	assert_gt(shutter_up, first_booth, "the booth lamp catches before the shutter is up")
	assert_gt(first_crown, shutter_up, "then the crown lamps")
	assert_gt(first_turn, first_crown, "then the carousel turns")
	assert_lt(FairWake.DURATION, 15.0, "short")
	# horses ride their poles: at most two crank throws, never off the deck or into the crown
	assert_lt(max_bob, FairWake.BOB * 2.0 + 0.001)
	assert_gt(max_bob, 0.05, "the horses do rise and fall")
	# settled: half a turn on, which is the home look; horses back at rest; all lit
	assert_almost_eq(last_a, PI, 0.001)
	for g2: Node3D in w.horses:
		assert_almost_eq(g2.position.y, 0.0, 0.001, "horse group back at its rest height")
	assert_almost_eq(w.rotor.transform.origin.distance_to(home_xf.origin), 0.0, 0.001, "turns on its own axis")
	assert_true(w.booth_is_lit())
	assert_eq(w.crown_lamps_lit(), 4)
	assert_true(w.light.visible)
	assert_lt(w.light.light_energy, 1.01, "a modest light")
	assert_lt(w.light.omni_range, 10.0, "a local light")
	assert_false(w.is_processing(), "nothing runs once it has stopped")
	# repeated updates never replay
	c.set_level(3)
	c.set_level(2)
	assert_false(w.playing)
	assert_eq(w.played, 1)
	c.set_level(5)
	assert_false(w.playing)
	# back to broken and woken again: plays once more (a real second wake)
	c.set_level(1)
	assert_almost_eq(w.shutter.scale.y, 1.0, 0.001)
	assert_eq(w.crown_lamps_lit(), 0)
	c.set_level(2)
	assert_true(w.playing)
	assert_eq(w.played, 2)


func test_repeated_update_mid_wake_does_not_restart() -> void:
	var c: BaseCharacter = await _character()
	var w: FairWake = _wake(c)
	c.set_level(2)
	for k: int in 120:
		w._process(0.05)
	var t_mid: float = w.t
	c.set_level(2)
	c.set_level(3)
	assert_true(w.playing)
	assert_almost_eq(w.t, t_mid, 0.001, "a repeated update mid-wake leaves it running where it was")


func test_built_powered_shows_settled() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "prefab": "ruin_block", "transform": Transform3D.IDENTITY, "hub_index": HUB, "seed": 4471}, 3, 0.0)
	if not p.is_built:
		await p.rebuilt
	var c: BaseCharacter = null
	for n: Node in p.find_children("Character", "", true, false):
		if n is BaseCharacter:
			c = n
	assert_not_null(c)
	var w: FairWake = _wake(c)
	assert_not_null(w)
	assert_false(w.playing, "a loaded / streamed-in powered base does not replay")
	assert_eq(w.played, 0)
	assert_almost_eq(w.t, FairWake.DURATION, 0.001)
	assert_almost_eq(w.shutter.scale.y, FairWake.SHUTTER_MIN, 0.001)
	assert_eq(w.crown_lamps_lit(), 4)
	assert_true(w.booth_is_lit())


func test_unloaded_mid_wake() -> void:
	var c: BaseCharacter = await _character()
	var w: FairWake = _wake(c)
	c.set_level(2)
	for k: int in 80:
		w._process(0.05)
	assert_true(w.playing)
	var site: Node = c.get_parent()
	site.get_parent().remove_child(site)  # the hub streams out mid-wake
	w._process(0.05)
	assert_false(w.playing, "out of the tree: settled at once")
	assert_almost_eq(w.t, FairWake.DURATION, 0.001)
	site.free()


func test_reduced_motion() -> void:
	var c: BaseCharacter = await _character()
	var w: FairWake = _wake(c)
	Settings.reduced_motion = true
	var home: float = w.rotor.rotation.y
	c.set_level(2)
	var blinks: int = 0
	var was: bool = false
	while w.playing:
		w._process(0.02)
		assert_almost_eq(w.rotor.rotation.y, home, 0.0001, "no turn")
		for g: Node3D in w.horses:
			assert_almost_eq(g.position.y, 0.0, 0.0001, "no bob")
		if w.booth_is_lit() and not was:
			blinks += 1
		was = w.booth_is_lit()
	assert_eq(blinks, 1, "no stutter: the lamp comes on once")
	assert_eq(w.crown_lamps_lit(), 4)
	assert_almost_eq(w.shutter.scale.y, FairWake.SHUTTER_MIN, 0.001)


func test_pause_holds() -> void:
	var c: BaseCharacter = await _character()
	var w: FairWake = _wake(c)
	c.set_level(2)
	for k: int in 3:
		await get_tree().process_frame
	assert_true(w.playing)
	get_tree().paused = true
	var t0: float = w.t
	for k: int in 10:
		await get_tree().process_frame
	assert_almost_eq(w.t, t0, 0.0001, "paused: the wake holds")
	get_tree().paused = false
	for k: int in 5:
		await get_tree().process_frame
	assert_gt(w.t, t0, "and goes on")


func test_far_wake_settles_at_once() -> void:
	var c: BaseCharacter = await _character()
	var w: FairWake = _wake(c)
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.global_position = w.rotor.global_position + Vector3(0, 0, FairWake.FAR_M + 40.0)
	cam.make_current()
	c.set_level(2)
	assert_false(w.playing)
	assert_almost_eq(w.t, FairWake.DURATION, 0.001)
	assert_eq(w.crown_lamps_lit(), 4)

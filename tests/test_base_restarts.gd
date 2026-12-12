extends GutTest
## The base restarts (issue 97): Gantry Works' plate lift (planet/sites/character/gantry_lift.gd).
## It plays once on a live repair, never on a
## repeated state update, shows its settled pose at once on a load or a base built already
## repaired, survives its base being unloaded mid-move, keeps still under reduced motion and pause,
## and does no work once settled far from the camera.

const GANTRY_HUB: int = 7
const STEP: float = 0.1


func _build(hub: int, stage: int) -> Array:
	var root := Node3D.new()
	add_child_autofree(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "prefab": "ruin_block", "hub_index": hub, "seed": 4471}, stage, 0.0)
	if not p.is_built:
		await p.rebuilt
	var vs: VerdanceSite = p.content.get_child(0) as VerdanceSite
	return [root, vs]


func _lift(vs: VerdanceSite) -> GantryLift:
	return vs.character._builder.get("lift") if vs and vs.character else null


func after_each() -> void:
	Settings.reduced_motion = false
	get_tree().paused = false


# --- Gantry Works ----------------------------------------------------------------------------------

func test_gantry_first_repair_plays_once_and_stays_connected() -> void:
	var b: Array = await _build(GANTRY_HUB, 1)
	var vs: VerdanceSite = b[1]
	var lift: GantryLift = _lift(vs)
	assert_not_null(lift, "Gantry Works has its plate lift")
	if lift == null:
		return
	assert_false(lift.playing, "asleep: nothing moves")
	assert_eq(lift.t, 0.0, "asleep: the broken pose")
	assert_gt(lift.slack_at(lift.t), 0.2, "asleep: the ropes hang slack")
	assert_true(lift.rope_ends_connected(), "asleep: ropes run from the trolley to the hook")
	var rest: Vector3 = lift.plate_transform().origin
	vs.set_level(2)  # the live wake
	assert_true(lift.playing, "the wake starts the lift")
	assert_eq(lift.played, 1)
	var moved: bool = false
	var max_sway: float = 0.0
	var at_drop: Vector3 = Vector3(lift.drop.x, lift.drop.y - GantryLift.PLATE_DROP, lift.drop.z)
	while lift.playing:
		lift._process(STEP)
		assert_true(lift.rope_ends_connected(), "t %.1f: hook, ropes and trolley stay connected" % lift.t)
		if lift.t < GantryLift.T_RELEASE:
			assert_true(lift.plate_on_hook(), "t %.1f: the plate hangs on the magnets" % lift.t)
		if lift.plate_transform().origin.distance_to(rest) > 0.5:
			moved = true
		max_sway = maxf(max_sway, absf(lift.sway_at(lift.t)))
		# The plate never goes through the wagon's load or the ground.
		if absf(lift.plate_transform().origin.x - lift.drop.x) < 1.4:
			assert_gt(lift.plate_transform().origin.y, at_drop.y - 0.01, "t %.1f: the plate stays above its seat" % lift.t)
	assert_true(moved, "the plate was carried")
	assert_gt(max_sway, 0.005, "it sways a little (weight)")
	assert_lt(max_sway, 0.06, "it sways only a little")
	assert_eq(lift.t, GantryLift.DURATION, "the move ends settled")
	assert_almost_eq(lift.plate_transform().origin.distance_to(at_drop), 0.0, 0.001, "the plate lies on the wagon")
	assert_almost_eq(lift.plate_transform().basis.get_euler().length(), 0.0, 0.001, "level")
	assert_almost_eq(lift.sway_at(lift.t), 0.0, 0.0001, "no sway left")
	assert_false(lift.is_processing(), "nothing runs once settled")


func test_gantry_repeated_updates_do_not_replay() -> void:
	var b: Array = await _build(GANTRY_HUB, 1)
	var vs: VerdanceSite = b[1]
	var lift: GantryLift = _lift(vs)
	if lift == null:
		fail_test("no lift")
		return
	vs.set_level(2)
	for k: int in 30:
		lift._process(STEP)
	var t_mid: float = lift.t
	vs.set_level(3)  # the region gets cleaner during the move
	vs.set_level(3)
	assert_true(lift.playing, "a level change mid-move does not stop it")
	assert_almost_eq(lift.t, t_mid, 0.001, "...nor restart it")
	while lift.playing:
		lift._process(STEP)
	var settled_at: Transform3D = lift.plate_transform()
	for lv: int in [3, 4, 5, 4, 2]:
		vs.set_level(lv)
		assert_false(lift.playing, "level %d: no replay" % lv)
	assert_eq(lift.played, 1, "played once")
	assert_true(lift.plate_transform().is_equal_approx(settled_at), "the settled pose holds")
	vs.set_level(5)
	assert_true(vs.character.find_child("Lashing", true, false).visible, "restored: the plate is lashed down")
	assert_false(vs.character.find_child("RailClamps", true, false).visible, "powered: the rail clamps are off")


func test_gantry_loads_settled() -> void:
	var b: Array = await _build(GANTRY_HUB, 2)  # a save, or the base streamed back in, already repaired
	var lift: GantryLift = _lift(b[1])
	if lift == null:
		fail_test("no lift")
		return
	assert_false(lift.playing, "a load does not play the lift")
	assert_eq(lift.played, 0)
	assert_eq(lift.t, GantryLift.DURATION, "settled at once")
	assert_false(lift.is_processing())
	var at_drop: Vector3 = Vector3(lift.drop.x, lift.drop.y - GantryLift.PLATE_DROP, lift.drop.z)
	assert_almost_eq(lift.plate_transform().origin.distance_to(at_drop), 0.0, 0.001, "the plate already lies on the wagon")
	assert_true(lift.rope_ends_connected())
	(b[1] as VerdanceSite).set_level(2)
	assert_false(lift.playing, "the same level again: nothing plays")


func test_gantry_unloaded_mid_move() -> void:
	var b: Array = await _build(GANTRY_HUB, 1)
	var root: Node3D = b[0]
	var vs: VerdanceSite = b[1]
	var lift: GantryLift = _lift(vs)
	if lift == null:
		fail_test("no lift")
		return
	vs.set_level(2)
	for k: int in 3:
		await get_tree().process_frame
	assert_true(lift.playing)
	var ref: WeakRef = weakref(lift)
	root.queue_free()  # the rocket leaves: the base streams out mid-move
	for k: int in 4:
		await get_tree().process_frame
	assert_null(ref.get_ref(), "the lift went with its base")
	var b2: Array = await _build(GANTRY_HUB, 2)  # streamed back in, repaired
	var lift2: GantryLift = _lift(b2[1])
	assert_false(lift2.playing, "back in: no replay")
	assert_eq(lift2.t, GantryLift.DURATION, "back in: settled")


func test_gantry_reduced_motion_and_pause() -> void:
	Settings.reduced_motion = true
	var b: Array = await _build(GANTRY_HUB, 1)
	var vs: VerdanceSite = b[1]
	var lift: GantryLift = _lift(vs)
	if lift == null:
		fail_test("no lift")
		return
	vs.set_level(2)
	var sway: float = 0.0
	while lift.playing:
		lift._process(STEP)
		sway = maxf(sway, absf(lift.sway_at(lift.t)))
	assert_eq(sway, 0.0, "reduced motion: no swing")
	# Pause: the move holds still while the game is paused.
	var b2: Array = await _build(GANTRY_HUB, 1)
	var vs2: VerdanceSite = b2[1]
	var lift2: GantryLift = _lift(vs2)
	vs2.set_level(2)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = true
	var t0: float = lift2.t
	for k: int in 6:
		await get_tree().process_frame
	assert_almost_eq(lift2.t, t0, 0.0001, "paused: the lift holds")
	get_tree().paused = false
	for k: int in 3:
		await get_tree().process_frame
	assert_gt(lift2.t, t0, "unpaused: it goes on")


func test_gantry_far_wake_settles_at_once() -> void:
	var b: Array = await _build(GANTRY_HUB, 1)
	var vs: VerdanceSite = b[1]
	var lift: GantryLift = _lift(vs)
	if lift == null:
		fail_test("no lift")
		return
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.global_position = lift.global_position + Vector3(0, 50, GantryLift.FAR_M + 100.0)
	cam.current = true
	vs.set_level(2)
	assert_false(lift.playing, "out of sight: nothing plays")
	assert_eq(lift.t, GantryLift.DURATION, "out of sight: settled")
	assert_false(lift.is_processing())

extends GutTest
## Crane Court's installed section (issue 98 V06, planet/sites/character/crane_court_section.gd):
## asleep one curtain-wall unit hangs askew and proud off its bracket and nothing is lit; a live wake
## jacks it home once (always hanging from the same bracket, never past level or into the frame, clear
## of the scaffold), then lights the storeys in order; repeated updates, loads and a base streamed
## back in settle at once; restored hands over to the full glass skin; reduced motion, pause and a
## far wake behave. Nothing here is carried by the crane (Gantry Works' plate lift is the crane one).

const HUB: int = 1  # data/planets.json verdance: crane_court is site 1
const STEP: float = 0.1


func _build(stage: int) -> Array:
	var root := Node3D.new()
	add_child_autofree(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "prefab": "ruin_block", "hub_index": HUB, "seed": 4471}, stage, 0.0)
	if not p.is_built:
		await p.rebuilt
	var vs: VerdanceSite = p.content.get_child(0) as VerdanceSite
	return [root, vs]


func _sec(vs: VerdanceSite) -> CraneCourtSection:
	return vs.character._builder.get("section") if vs and vs.character else null


func after_each() -> void:
	Settings.reduced_motion = false
	get_tree().paused = false


func _drop(sec: CraneCourtSection) -> float:
	var c: Array = sec.unit_corners(3)
	return (c[0] as Vector3).y - (c[1] as Vector3).y  # bracket corner minus the free top corner


func test_asleep_hanging_and_dark() -> void:
	var b: Array = await _build(1)
	var sec: CraneCourtSection = _sec(b[1])
	assert_not_null(sec, "Crane Court has its installed section")
	if sec == null:
		return
	assert_false(sec.playing)
	assert_eq(sec.t, 0.0, "asleep: the broken pose")
	assert_gt(_drop(sec), 0.15, "asleep: the free corner hangs low")
	assert_gt((sec.unit_corners(3)[0] as Vector3).z, 0.1, "asleep: it stands proud of the frame line")
	assert_eq(sec.lamp_flags(), [false, false], "asleep: dark")
	for k: int in 3:
		assert_almost_eq((sec.unit_corners(k)[1] as Vector3).y, (sec.unit_corners(k)[0] as Vector3).y, 0.001, "unit %d is fixed level" % k)


func test_first_wake_plays_once() -> void:
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var sec: CraneCourtSection = _sec(vs)
	if sec == null:
		fail_test("no section")
		return
	var pivot: Vector3 = sec.bracket(3)
	vs.set_level(2)
	assert_true(sec.playing, "the wake starts it")
	assert_eq(sec.played, 1)
	var last_drop: float = 99.0
	var first: Array = [-1.0, -1.0]
	while sec.playing:
		sec._process(STEP)
		var c: Array = sec.unit_corners(3)
		assert_almost_eq(Vector2((c[0] as Vector3).x, (c[0] as Vector3).y).distance_to(Vector2(pivot.x, pivot.y)), 0.0, 0.001, "t %.1f: it hangs from its bracket" % sec.t)
		var d: float = _drop(sec)
		assert_gt(d, -0.001, "t %.1f: never past level" % sec.t)
		assert_lt(d, last_drop + 0.0001, "t %.1f: it only comes up" % sec.t)
		last_drop = d
		for p: Vector3 in c:
			assert_gt(p.z, -0.001, "t %.1f: never into the frame" % sec.t)
			assert_lt(p.z, 0.2, "t %.1f: clear of the scaffold's inner standards" % sec.t)
		var l: Array = sec.lamp_flags()
		for k: int in 2:
			if l[k] and first[k] < 0.0:
				first[k] = sec.t
	assert_eq(sec.t, CraneCourtSection.DURATION)
	assert_almost_eq(_drop(sec), 0.0, 0.0001, "settled level")
	assert_almost_eq((sec.unit_corners(3)[0] as Vector3).z, 0.0, 0.0001, "settled home")
	assert_true(first[0] >= CraneCourtSection.T_HOME1 and first[0] < first[1], "lights after the unit is home, its own bay first %s" % str(first))
	assert_eq(sec.lamp_flags(), [true, true])
	assert_false(sec.is_processing(), "nothing runs once settled")


func test_repeated_updates_loads_and_restored() -> void:
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var sec: CraneCourtSection = _sec(vs)
	if sec == null:
		fail_test("no section")
		return
	vs.set_level(2)
	for k: int in 25:
		sec._process(STEP)
	var t_mid: float = sec.t
	vs.set_level(3)
	vs.set_level(3)
	assert_true(sec.playing)
	assert_almost_eq(sec.t, t_mid, 0.001, "a level change mid-move does not restart it")
	while sec.playing:
		sec._process(STEP)
	for lv: int in [3, 2, 3]:
		vs.set_level(lv)
		assert_false(sec.playing, "level %d: no replay" % lv)
		assert_true(sec.visible, "repaired: the section shows")
	vs.set_level(5)
	assert_false(sec.visible, "restored: the full skin takes over")
	assert_eq(sec.played, 1)
	var b2: Array = await _build(2)
	var sec2: CraneCourtSection = _sec(b2[1])
	assert_false(sec2.playing, "a load does not play")
	assert_eq(sec2.played, 0)
	assert_eq(sec2.t, CraneCourtSection.DURATION, "settled at once")
	assert_eq(sec2.lamp_flags(), [true, true])
	var b3: Array = await _build(5)
	var sec3: CraneCourtSection = _sec(b3[1])
	assert_false(sec3.visible, "built restored: hidden under the skin")


func test_unloaded_mid_move() -> void:
	var b: Array = await _build(1)
	var root: Node3D = b[0]
	var vs: VerdanceSite = b[1]
	var sec: CraneCourtSection = _sec(vs)
	if sec == null:
		fail_test("no section")
		return
	vs.set_level(2)
	for k: int in 3:
		await get_tree().process_frame
	assert_true(sec.playing)
	var ref: WeakRef = weakref(sec)
	root.queue_free()
	for k: int in 4:
		await get_tree().process_frame
	assert_null(ref.get_ref(), "the section went with its base")
	var b2: Array = await _build(2)
	var sec2: CraneCourtSection = _sec(b2[1])
	assert_false(sec2.playing, "back in: no replay")
	assert_eq(sec2.t, CraneCourtSection.DURATION)


func test_reduced_motion_pause_and_far() -> void:
	Settings.reduced_motion = true
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var sec: CraneCourtSection = _sec(vs)
	if sec == null:
		fail_test("no section")
		return
	vs.set_level(2)
	var max_step: float = 0.0
	var last: float = _drop(sec)
	while sec.playing:
		sec._process(STEP)
		max_step = maxf(max_step, absf(last - _drop(sec)))
		last = _drop(sec)
	assert_lt(max_step, 0.02, "reduced motion: an even, slow move")
	Settings.reduced_motion = false
	var b2: Array = await _build(1)
	var vs2: VerdanceSite = b2[1]
	var sec2: CraneCourtSection = _sec(vs2)
	vs2.set_level(2)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = true
	var t0: float = sec2.t
	for k: int in 6:
		await get_tree().process_frame
	assert_almost_eq(sec2.t, t0, 0.0001, "paused: it holds")
	get_tree().paused = false
	for k: int in 3:
		await get_tree().process_frame
	assert_gt(sec2.t, t0, "unpaused: it goes on")
	var b3: Array = await _build(1)
	var vs3: VerdanceSite = b3[1]
	var sec3: CraneCourtSection = _sec(vs3)
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.global_position = sec3.global_position + Vector3(0, 50, CraneCourtSection.FAR_M + 100.0)
	cam.current = true
	vs3.set_level(2)
	assert_false(sec3.playing, "out of sight: nothing plays")
	assert_eq(sec3.t, CraneCourtSection.DURATION)

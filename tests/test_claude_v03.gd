extends GutTest
## Tank Hill's reservoir gauge and main valve (issue 98 V03, planet/sites/character/tank_hill_gauge.gd):
## asleep the valve is chained shut, the dial reads nothing and the gauge's pointer rests in the red
## at the top; a live wake opens the valve, brings the dial up and lets the pointer down into the
## green once (the cable stays on the pulley every step, the pointer only goes down, after the
## valve is open); repeated updates, loads and a base streamed back in settle at once; reduced
## motion, pause and a far wake behave. No new mechanic: nothing but the look changes.

const HUB: int = 3  # data/planets.json verdance: tank_hill is site 3
const STEP: float = 0.1


func _build(stage: int) -> Array:
	var root := Node3D.new()
	add_child_autofree(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "prefab": "ruin_block", "hub_index": HUB, "seed": 4471}, stage, 0.0)
	if not p.is_built:
		await p.rebuilt
	var vs: VerdanceSite = p.content.get_child(0) as VerdanceSite
	return [root, vs]


func _g(vs: VerdanceSite) -> TankHillGauge:
	return vs.character._builder.get("gauge") if vs and vs.character else null


func after_each() -> void:
	Settings.reduced_motion = false
	get_tree().paused = false


func test_asleep_shut_and_empty() -> void:
	var b: Array = await _build(1)
	var g: TankHillGauge = _g(b[1])
	assert_not_null(g, "Tank Hill has its reservoir gauge")
	if g == null:
		return
	assert_false(g.playing)
	assert_eq(g.t, 0.0)
	assert_almost_eq(g.pointer_height(), TankHillGauge.PTR_EMPTY, 0.001, "asleep: the pointer in the red, at the top")
	assert_eq(g.open_at(g.t), 0.0, "asleep: the valve shut")
	assert_eq(g.dial_at(g.t), 0.0, "asleep: the dial at rest")
	assert_true(g.chain_on(), "asleep: chained")
	assert_true(g.cable_connected(), "the cable runs from the pointer to the pulley")


func test_first_wake_plays_once() -> void:
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var g: TankHillGauge = _g(vs)
	if g == null:
		fail_test("no gauge")
		return
	vs.set_level(2)
	assert_true(g.playing)
	assert_eq(g.played, 1)
	assert_false(g.chain_on(), "the chain is off once it plays")
	var last: float = 99.0
	var max_dial: float = 0.0
	while g.playing:
		g._process(STEP)
		assert_true(g.cable_connected(), "t %.1f: cable on the pulley" % g.t)
		var y: float = g.pointer_height()
		assert_lt(y, last + 0.0001, "t %.1f: the pointer only comes down" % g.t)
		if y < TankHillGauge.PTR_EMPTY - 0.001:
			assert_almost_eq(g.open_at(g.t), 1.0, 0.001, "t %.1f: the level only rises once the valve is open" % g.t)
		last = y
		max_dial = maxf(max_dial, g.dial_at(g.t))
	assert_eq(g.t, TankHillGauge.DURATION)
	assert_almost_eq(g.pointer_height(), TankHillGauge.PTR_FULL, 0.001, "full: the pointer in the green")
	assert_almost_eq(g.dial_at(g.t), TankHillGauge.DIAL_DEG, 0.001, "the dial at working pressure")
	assert_gt(max_dial, TankHillGauge.DIAL_DEG + 2.0, "the needle overshoots a little")
	assert_lt(max_dial, TankHillGauge.DIAL_DEG * 1.1, "...only a little")
	assert_false(g.is_processing())


func test_repeated_updates_and_loads() -> void:
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var g: TankHillGauge = _g(vs)
	if g == null:
		fail_test("no gauge")
		return
	vs.set_level(2)
	for k: int in 45:
		g._process(STEP)
	var t_mid: float = g.t
	vs.set_level(3)
	vs.set_level(3)
	assert_true(g.playing)
	assert_almost_eq(g.t, t_mid, 0.001)
	while g.playing:
		g._process(STEP)
	for lv: int in [3, 4, 5, 4, 2]:
		vs.set_level(lv)
		assert_false(g.playing, "level %d: no replay" % lv)
		assert_almost_eq(g.pointer_height(), TankHillGauge.PTR_FULL, 0.001)
	assert_eq(g.played, 1)
	var b2: Array = await _build(2)
	var g2: TankHillGauge = _g(b2[1])
	assert_false(g2.playing, "a load does not play")
	assert_eq(g2.played, 0)
	assert_eq(g2.t, TankHillGauge.DURATION)
	assert_false(g2.chain_on())
	var b3: Array = await _build(5)
	assert_eq(_g(b3[1]).t, TankHillGauge.DURATION, "restored: full")


func test_unloaded_mid_move() -> void:
	var b: Array = await _build(1)
	var root: Node3D = b[0]
	var vs: VerdanceSite = b[1]
	var g: TankHillGauge = _g(vs)
	if g == null:
		fail_test("no gauge")
		return
	vs.set_level(2)
	for k: int in 3:
		await get_tree().process_frame
	assert_true(g.playing)
	var ref: WeakRef = weakref(g)
	root.queue_free()
	for k: int in 4:
		await get_tree().process_frame
	assert_null(ref.get_ref())
	var b2: Array = await _build(2)
	var g2: TankHillGauge = _g(b2[1])
	assert_false(g2.playing)
	assert_eq(g2.t, TankHillGauge.DURATION)


func test_reduced_motion_pause_and_far() -> void:
	Settings.reduced_motion = true
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var g: TankHillGauge = _g(vs)
	if g == null:
		fail_test("no gauge")
		return
	vs.set_level(2)
	var max_dial: float = 0.0
	while g.playing:
		g._process(STEP)
		max_dial = maxf(max_dial, g.dial_at(g.t))
	assert_almost_eq(max_dial, TankHillGauge.DIAL_DEG, 0.001, "reduced motion: no overshoot")
	Settings.reduced_motion = false
	var b2: Array = await _build(1)
	var vs2: VerdanceSite = b2[1]
	var g2: TankHillGauge = _g(vs2)
	vs2.set_level(2)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = true
	var t0: float = g2.t
	for k: int in 6:
		await get_tree().process_frame
	assert_almost_eq(g2.t, t0, 0.0001, "paused: it holds")
	get_tree().paused = false
	for k: int in 3:
		await get_tree().process_frame
	assert_gt(g2.t, t0)
	var b3: Array = await _build(1)
	var vs3: VerdanceSite = b3[1]
	var g3: TankHillGauge = _g(vs3)
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.global_position = g3.focus_point() + Vector3(0, 50, TankHillGauge.FAR_M + 100.0)
	cam.current = true
	vs3.set_level(2)
	assert_false(g3.playing, "out of sight: nothing plays")
	assert_eq(g3.t, TankHillGauge.DURATION)

extends GutTest
## Bus Depot's repaired bay (issue 98 V02, planet/sites/character/bus_depot_bay.gd): asleep the
## roller door hangs jammed askew and every lamp is dark; a live wake plays the door up once (the
## curtain stays whole and in its guides every step), then the lamps in order; repeated updates,
## loads and a base streamed back in show the settled pose at once; reduced motion and pause hold;
## a far wake settles at once; the bench and the bus are solid and clear of the bay's door.

const BUS_HUB: int = 5  # data/planets.json verdance: bus_depot is site 5
const STEP: float = 0.1


func _build(stage: int) -> Array:
	var root := Node3D.new()
	add_child_autofree(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "prefab": "ruin_block", "hub_index": BUS_HUB, "seed": 4471}, stage, 0.0)
	if not p.is_built:
		await p.rebuilt
	var vs: VerdanceSite = p.content.get_child(0) as VerdanceSite
	return [root, vs]


func _bay(vs: VerdanceSite) -> BusDepotBay:
	return vs.character._builder.get("bay") if vs and vs.character else null


func after_each() -> void:
	Settings.reduced_motion = false
	get_tree().paused = false


func test_asleep_jammed_and_dark() -> void:
	var b: Array = await _build(1)
	var bay: BusDepotBay = _bay(b[1])
	assert_not_null(bay, "Bus Depot has its repaired bay")
	if bay == null:
		return
	assert_false(bay.playing, "asleep: nothing moves")
	assert_eq(bay.t, 0.0, "asleep: the broken pose")
	var e: Array = bay.bar_ends()
	assert_gt(absf((e[1] as Vector3).y - (e[0] as Vector3).y), 0.3, "asleep: the bottom bar hangs askew")
	assert_lt(bay.curtain_bottom(), 2.0, "asleep: the door is two thirds down")
	assert_gt(bay.curtain_bottom(), 1.0, "...with the bus showing under it")
	assert_true(bay.curtain_continuous(), "asleep: the curtain is whole")
	assert_eq(bay.lamp_flags(), [false, false, false], "asleep: no lamp is lit")
	assert_false(bay.get_node("BayLight").visible, "asleep: no light")


func test_first_wake_plays_once_in_order() -> void:
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var bay: BusDepotBay = _bay(vs)
	if bay == null:
		fail_test("no bay")
		return
	vs.set_level(2)  # the live wake
	assert_true(bay.playing, "the wake starts the door")
	assert_eq(bay.played, 1)
	var first_lit: Array = [-1.0, -1.0, -1.0]
	var last_y: float = -1.0
	var hw: float = bay.open_w * 0.5
	while bay.playing:
		bay._process(STEP)
		assert_true(bay.curtain_continuous(), "t %.1f: the curtain is whole, covered above" % bay.t)
		for p: Vector3 in bay.bar_ends():
			assert_lt(absf(p.x), hw + 0.01, "t %.1f: the bar stays between the guides" % bay.t)
		var y: float = bay.bar_at(bay.t).x
		if bay.t > BusDepotBay.T_LEVEL:
			assert_gt(y, last_y - 0.0001, "t %.1f: once level it only goes up" % bay.t)
			assert_eq(bay.bar_at(bay.t).y, 0.0, "t %.1f: level" % bay.t)
		last_y = y
		var l: Array = bay.lamp_flags()
		for k: int in 3:
			if l[k] and first_lit[k] < 0.0:
				first_lit[k] = bay.t
	assert_eq(bay.t, BusDepotBay.DURATION, "settled")
	assert_gt(bay.curtain_bottom(), BusDepotBay.OPEN_H, "the door is up clear of the opening")
	assert_true(first_lit[0] > BusDepotBay.T_UP1 - 0.01 and first_lit[0] < first_lit[1] and first_lit[1] < first_lit[2], "lamps come on after the door, in order: bay, bench, bus %s" % str(first_lit))
	assert_eq(bay.lamp_flags(), [true, true, true], "settled: all lit")
	assert_true(bay.get_node("BayLight").visible, "settled: the bay light is on")
	assert_false(bay.is_processing(), "nothing runs once settled")


func test_repeated_updates_and_loads() -> void:
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var bay: BusDepotBay = _bay(vs)
	if bay == null:
		fail_test("no bay")
		return
	vs.set_level(2)
	for k: int in 40:
		bay._process(STEP)
	var t_mid: float = bay.t
	vs.set_level(3)
	vs.set_level(3)
	assert_true(bay.playing, "a level change mid-move does not stop it")
	assert_almost_eq(bay.t, t_mid, 0.001, "...nor restart it")
	while bay.playing:
		bay._process(STEP)
	for lv: int in [3, 4, 5, 4, 2]:
		vs.set_level(lv)
		assert_false(bay.playing, "level %d: no replay" % lv)
		assert_eq(bay.t, BusDepotBay.DURATION)
	assert_eq(bay.played, 1, "played once")
	# A load, or the base streamed back in, already repaired.
	var b2: Array = await _build(2)
	var bay2: BusDepotBay = _bay(b2[1])
	assert_false(bay2.playing, "a load does not play")
	assert_eq(bay2.played, 0)
	assert_eq(bay2.t, BusDepotBay.DURATION, "settled at once")
	assert_eq(bay2.lamp_flags(), [true, true, true], "lit at once")
	(b2[1] as VerdanceSite).set_level(2)
	assert_false(bay2.playing, "the same level again: nothing plays")


func test_unloaded_mid_move() -> void:
	var b: Array = await _build(1)
	var root: Node3D = b[0]
	var vs: VerdanceSite = b[1]
	var bay: BusDepotBay = _bay(vs)
	if bay == null:
		fail_test("no bay")
		return
	vs.set_level(2)
	for k: int in 3:
		await get_tree().process_frame
	assert_true(bay.playing)
	var ref: WeakRef = weakref(bay)
	root.queue_free()
	for k: int in 4:
		await get_tree().process_frame
	assert_null(ref.get_ref(), "the bay went with its base")
	var b2: Array = await _build(2)
	var bay2: BusDepotBay = _bay(b2[1])
	assert_false(bay2.playing, "back in: no replay")
	assert_eq(bay2.t, BusDepotBay.DURATION, "back in: settled")


func test_reduced_motion_and_pause() -> void:
	Settings.reduced_motion = true
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var bay: BusDepotBay = _bay(vs)
	if bay == null:
		fail_test("no bay")
		return
	vs.set_level(2)
	var last_y: float = -1.0
	var flick: int = 0
	var was: bool = false
	while bay.playing:
		bay._process(STEP)
		var y: float = bay.bar_at(bay.t).x
		assert_gt(y, last_y - 0.0001, "reduced motion t %.1f: no jerk back" % bay.t)
		last_y = y
		var on: bool = bay.lamp_flags()[0]
		if was and not on:
			flick += 1
		was = on
	assert_eq(flick, 0, "reduced motion: no flicker")
	Settings.reduced_motion = false
	var b2: Array = await _build(1)
	var vs2: VerdanceSite = b2[1]
	var bay2: BusDepotBay = _bay(vs2)
	vs2.set_level(2)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = true
	var t0: float = bay2.t
	for k: int in 6:
		await get_tree().process_frame
	assert_almost_eq(bay2.t, t0, 0.0001, "paused: the door holds")
	get_tree().paused = false
	for k: int in 3:
		await get_tree().process_frame
	assert_gt(bay2.t, t0, "unpaused: it goes on")


func test_far_wake_settles_at_once() -> void:
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var bay: BusDepotBay = _bay(vs)
	if bay == null:
		fail_test("no bay")
		return
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.global_position = bay.global_position + Vector3(0, 50, BusDepotBay.FAR_M + 100.0)
	cam.current = true
	vs.set_level(2)
	assert_false(bay.playing, "out of sight: nothing plays")
	assert_eq(bay.t, BusDepotBay.DURATION)
	assert_false(bay.is_processing())


func test_bench_and_bus_are_solid_and_clear_of_the_door() -> void:
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var bay: BusDepotBay = _bay(vs)
	if bay == null:
		fail_test("no bay")
		return
	var c: BaseCharacter = vs.character
	var inv: Transform3D = bay.transform.affine_inverse()  # site -> bay frame (both under c)
	var bench_hit: bool = false
	var bus_hit: bool = false
	for s: Array in c.solids:
		var p: Vector3 = inv * (s[0] as Vector3)
		var sz: Vector3 = s[1]
		if p.distance_to(bay.bench_box()[0]) < 0.05:
			bench_hit = true
			assert_gt(p.z - sz.z * 0.5, 0.0, "the bench stands outside the piers' face, clear of the door")
		if absf(p.x) < 0.1 and absf(p.z + 5.95) < 0.1:
			bus_hit = true
			assert_lt(p.z + sz.z * 0.5, BusDepotBay.DOOR_Z - 0.05, "the bus's nose is behind the door's plane")
	assert_true(bench_hit, "the bench is solid")
	assert_true(bus_hit, "the bus is solid")

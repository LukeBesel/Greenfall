extends GutTest
## Issue 98 V07: Lake Light (planet/sites/character/lake_light.gd, lake_light_boat.gd).
## - The pieces that differ between broken and mended (boardwalk boards, fences, window boxes) follow
##   the level live: a base woken in play no longer keeps its broken pieces until it is reloaded.
## - The swamped boat is bailed out and floats level once, on a live wake only; loads settled; its
##   line stays fast to the cleat and the boat; it never sinks below its swamped pose nor rises above
##   its afloat one; reduced motion and pause hold; a far wake settles; nothing runs once settled.
## - Night light stays local: at most four warm lamps, short range, no shadows, the jetty's end lit.

const HUB: int = 6
const STEP: float = 0.1


func _build(stage: int) -> Array:
	var root := Node3D.new()
	add_child_autofree(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "prefab": "ruin_block", "hub_index": HUB, "seed": 4471}, stage, 0.0)
	if not p.is_built:
		await p.rebuilt
	return [root, p.content.get_child(0) as VerdanceSite]


func _ll(vs: VerdanceSite) -> Object:
	return vs.character._builder if vs and vs.character else null


func after_each() -> void:
	Settings.reduced_motion = false
	get_tree().paused = false


func _shown(vs: VerdanceSite, suffix: String) -> int:
	var n: int = 0
	for mi: Node in vs.character.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).visible and String(mi.name).ends_with(suffix):
			n += 1
	return n


func test_pieces_follow_the_level_live() -> void:
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	assert_gt(_shown(vs, "_b"), 0, "broken: gappy boards and fences shown")
	assert_eq(_shown(vs, "_r"), 0, "broken: the mended ones hidden")
	vs.set_level(2)  # woken in play: no rebuild
	assert_eq(_shown(vs, "_b"), 0, "woken: the broken boards go at once")
	assert_gt(_shown(vs, "_r"), 0, "woken: whole boards and fences")
	assert_gt(_shown(vs, "_m"), 0, "repaired: green window boxes")
	vs.set_level(5)
	assert_eq(_shown(vs, "_m"), 0, "restored: the repaired boxes give way to the flowering ones")
	assert_gt(_shown(vs, "_r"), 0)
	# the same as a base built at that level
	var b5: Array = await _build(5)
	assert_eq(_shown(b5[1], "_b"), 0)
	assert_eq(_shown(b5[1], "_r"), _shown(vs, "_r"), "live and loaded agree")


func test_wake_bails_the_boat_once() -> void:
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var w: LakeLightBoat = _ll(vs).get("wake")
	assert_not_null(w, "Lake Light has its swamped boat")
	if w == null:
		return
	assert_eq(w.t, 0.0, "asleep: swamped")
	assert_true(w.bilge_shown(), "asleep: the lake is inside it")
	assert_lt(w.hull_transform().origin.y, w.afloat.origin.y - 0.25, "asleep: low in the water")
	assert_false(w.is_processing())
	vs.set_level(2)
	assert_true(w.playing, "the wake starts the bailing")
	assert_eq(w.played, 1)
	var lo: float = w.afloat.origin.y - LakeLightBoat.SWAMP_DROP - 0.001
	var hi: float = w.afloat.origin.y + LakeLightBoat.BOB_M + 0.001
	var last_bilge: float = 9.0
	while w.playing:
		w._process(STEP)
		var y: float = w.hull_transform().origin.y
		assert_between(y, lo, hi, "t %.1f: between swamped and afloat (plus a small rock)" % w.t)
		var ends: Array[Vector3] = w.line_ends()
		assert_almost_eq(ends[0].distance_to(w.cleat), 0.0, 0.01, "t %.1f: the line is fast to the cleat" % w.t)
		assert_almost_eq(ends[1].distance_to(ends[2]), 0.0, 0.01, "t %.1f: the line's two pieces meet" % w.t)
		var bow: Vector3 = w.hull_transform() * Vector3(0, 0.5, minf(1.8, w.length * 0.42))
		assert_almost_eq(ends[3].distance_to(bow), 0.0, 0.01, "t %.1f: ...and reach the bow" % w.t)
		var bh: float = w.bilge_at(w.t)
		assert_lte(bh, last_bilge + 0.02, "t %.1f: the water in it only goes down" % w.t)
		last_bilge = bh
	assert_eq(w.t, LakeLightBoat.DURATION)
	assert_false(w.bilge_shown(), "a dry bilge")
	assert_true(w.hull_transform().is_equal_approx(w.afloat), "afloat, level, at its mooring")
	assert_false(w.is_processing(), "nothing runs once settled")
	for lv: int in [2, 3, 5, 4]:
		vs.set_level(lv)
		assert_false(w.playing, "level %d: no replay" % lv)
	assert_eq(w.played, 1)


func test_loads_and_streams_back_settled() -> void:
	var b: Array = await _build(2)
	var w: LakeLightBoat = _ll(b[1]).get("wake")
	assert_not_null(w)
	if w == null:
		return
	assert_false(w.playing)
	assert_eq(w.played, 0)
	assert_eq(w.t, LakeLightBoat.DURATION, "loaded woken: afloat at once")
	# unloaded mid-move
	var b1: Array = await _build(1)
	var w1: LakeLightBoat = _ll(b1[1]).get("wake")
	(b1[1] as VerdanceSite).set_level(2)
	await get_tree().process_frame
	var ref: WeakRef = weakref(w1)
	(b1[0] as Node).queue_free()
	for k: int in 4:
		await get_tree().process_frame
	assert_null(ref.get_ref(), "the boat went with its base")


func test_reduced_motion_pause_and_far() -> void:
	Settings.reduced_motion = true
	var b: Array = await _build(1)
	var vs: VerdanceSite = b[1]
	var w: LakeLightBoat = _ll(vs).get("wake")
	vs.set_level(2)
	while w.playing:
		w._process(STEP)
		assert_eq(w.bob_at(w.t), Vector2.ZERO, "reduced motion: no rocking")
	Settings.reduced_motion = false
	var b2: Array = await _build(1)
	var vs2: VerdanceSite = b2[1]
	var w2: LakeLightBoat = _ll(vs2).get("wake")
	vs2.set_level(2)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().paused = true
	var t0: float = w2.t
	for k: int in 6:
		await get_tree().process_frame
	assert_almost_eq(w2.t, t0, 0.0001, "paused: holds")
	get_tree().paused = false
	for k: int in 3:
		await get_tree().process_frame
	assert_gt(w2.t, t0, "unpaused: goes on")
	var b3: Array = await _build(1)
	var vs3: VerdanceSite = b3[1]
	var w3: LakeLightBoat = _ll(vs3).get("wake")
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.global_position = w3.focus_point() + Vector3(0, 50, LakeLightBoat.FAR_M + 100.0)
	cam.current = true
	vs3.set_level(2)
	assert_false(w3.playing, "out of sight: nothing plays")
	assert_eq(w3.t, LakeLightBoat.DURATION)


func test_night_light_stays_local() -> void:
	var b: Array = await _build(5)
	var vs: VerdanceSite = b[1]
	var ll: Object = _ll(vs)
	var lights: Array = ll.get("lights")
	assert_between(lights.size(), 1, 4, "a few lamps, not a floodlit shore")
	var lit_end: bool = false
	var base: Vector3 = ll.get("jetty_base")
	var out: Vector3 = ll.get("jetty_dir")
	var end: Vector3 = base + out * 27.0
	for l: OmniLight3D in lights:
		assert_true(l.visible, "restored: the lamps are lit")
		assert_lte(l.omni_range, 10.0, "short range")
		assert_false(l.shadow_enabled, "no shadow cost")
		var lp: Vector3 = vs.character.global_transform.affine_inverse() * l.global_position
		if Vector2(lp.x - end.x, lp.z - end.z).length() < 6.0:
			lit_end = true
	assert_true(lit_end, "the jetty's end lamp is one of the lit ones")
	vs.set_level(2)
	for l2: OmniLight3D in lights:
		assert_false(l2.visible, "repaired: lamps dark until restored (as before)")
	var b1: Array = await _build(1)
	for l3: OmniLight3D in _ll(b1[1]).get("lights"):
		assert_false(l3.visible, "broken: unpowered, no light")

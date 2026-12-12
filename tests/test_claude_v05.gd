extends GutTest
## Issue 98 V05: Stack Works' feed conveyor takes up its first load (stack_works_feed.gd). Asleep:
## the load on the belt's tail, still, the furnace door dark. On a live wake the belt draws the
## load up and tips it into the furnace, then stops; the door glows. The drums, idlers and cleats
## sit in their frame; the conveyor is solid and keeps off the street; plays once; settled on a
## load or a rebuilt base; reduced motion, pause and a far camera are respected.

const HUB: int = 4


func _build(stage: int) -> BaseCharacter:
	var root := Node3D.new()
	add_child_autofree(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "prefab": "ruin_block", "transform": Transform3D.IDENTITY, "hub_index": HUB, "seed": 4471}, stage, 0.0)
	if not p.is_built:
		await p.rebuilt
	for n: Node in p.find_children("Character", "", true, false):
		if n is BaseCharacter:
			return n
	return null


func _feed(c: BaseCharacter) -> StackFeed:
	for n: Node in c.get_children():
		if n is StackFeed:
			return n
	return null


func after_each() -> void:
	Settings.reduced_motion = false
	get_tree().paused = false


## The cleats' mesh, slid by the belt's travel, stays on the top run between the drums.
func _cleats_in_frame(f: StackFeed) -> bool:
	var cl: Node3D = f.get_node("Cleats")
	var mi: MeshInstance3D = cl.get_child(0)
	var bb: AABB = mi.get_aabb()
	var off: float = fposmod(f.travel_at(f.t), StackFeed.CLEAT)
	var lo: float = bb.position.z + off
	var hi: float = bb.end.z + off
	return lo >= -0.001 and hi <= f.belt_len + 0.001 and absf(bb.get_center().x) < 0.01


func test_first_load_goes_up_and_in() -> void:
	var c: BaseCharacter = await _build(1)
	assert_not_null(c)
	var f: StackFeed = _feed(c)
	assert_not_null(f, "Stack Works has its feed conveyor")
	if f == null:
		return
	# asleep
	assert_false(f.playing)
	assert_true(f.load_on_belt(), "asleep: the load lies on the belt's tail")
	assert_false(f.glow_lit(), "asleep: the furnace door is dark")
	var load: Node3D = f.get_node("FirstLoad")
	var p0: Vector3 = load.position
	assert_lt(p0.y, f.tail_y + 0.6, "the load lies low on the tail")
	c.set_level(2)
	assert_true(f.playing, "a live broken -> powered change plays it")
	var last_s: float = 0.0
	var max_v: float = 0.0
	var tipped_at: float = -1.0
	var steps: int = 0
	var deck_inv: Transform3D = f.deck.affine_inverse()
	while f.playing and steps < 3000:
		f._process(0.05)
		steps += 1
		var s: float = f.travel_at(f.t)
		assert_true(s >= last_s - 0.0001, "the belt only runs forward")
		max_v = maxf(max_v, s - last_s)
		last_s = s
		assert_true(_cleats_in_frame(f), "cleats on the top run at t %.2f" % f.t)
		if f.load_on_belt():
			var lp: Vector3 = deck_inv * load.position
			assert_almost_eq(lp.y, StackFeed.R_DRUM + 0.02, 0.001, "the load rides on the belt's top")
			assert_almost_eq(lp.x, 0.0, 0.001)
		if tipped_at < 0.0 and not f.load_visible():
			tipped_at = f.t
	assert_false(f.playing)
	assert_lt(max_v / 0.05, StackFeed.SPEED + 0.01, "belt speed no more than its rating")
	assert_gt(tipped_at, 0.0, "the load went into the chute")
	assert_lt(tipped_at, StackFeed.T_STOP, "before the belt stops")
	assert_true(f.glow_lit(), "the furnace door glows")
	assert_almost_eq(f.speed_at(f.t), 0.0, 0.001, "stopped")
	assert_false(f.is_processing(), "nothing runs once it has stopped")
	# drums sit on their axles at the stringers' ends
	var hd: Node3D = f.get_node("HeadDrum")
	var td: Node3D = f.get_node("TailDrum")
	assert_almost_eq((deck_inv * hd.position).distance_to(Vector3(0, 0, f.belt_len)), 0.0, 0.001)
	assert_almost_eq((deck_inv * td.position).distance_to(Vector3.ZERO), 0.0, 0.001)
	# repeated updates never replay
	c.set_level(3)
	c.set_level(2)
	c.set_level(5)
	assert_false(f.playing)
	assert_eq(f.played, 1)
	assert_false(f.load_visible(), "the load stays in")


func test_conveyor_solid_and_clear() -> void:
	var c: BaseCharacter = await _build(1)
	var f: StackFeed = _feed(c)
	if f == null:
		fail_test("no feed")
		return
	# its colliders cover the belt's footprint (Lumi walks round it, never under it)
	var hits: int = 0
	for z: float in [0.2, 2.0, 4.0, 6.0, 7.0]:
		var q: Vector3 = f.transform * Vector3(0, 0, z)
		for fr: Rect2 in c.foot:
			if fr.has_point(Vector2(q.x, q.z)):
				hits += 1
				break
	assert_eq(hits, 5, "solid along its whole run")
	# and keeps off the yard
	var yard := Rect2(-BaseCharacter.YARD_R, -BaseCharacter.YARD_R, BaseCharacter.YARD_R * 2.0, BaseCharacter.YARD_R * 2.0)
	var tail: Vector3 = f.transform * Vector3.ZERO
	assert_false(yard.has_point(Vector2(tail.x, tail.z)))
	assert_lt(Vector2(tail.x, tail.z).length(), c.town_r - 2.0)


func test_built_powered_shows_settled() -> void:
	var c: BaseCharacter = await _build(3)
	var f: StackFeed = _feed(c)
	assert_not_null(f)
	assert_false(f.playing, "a loaded / streamed-in powered base does not replay")
	assert_eq(f.played, 0)
	assert_false(f.load_visible(), "the load is already in")
	assert_true(f.glow_lit())


func test_repeat_mid_wake_and_unload() -> void:
	var c: BaseCharacter = await _build(1)
	var f: StackFeed = _feed(c)
	c.set_level(2)
	for k: int in 100:
		f._process(0.05)
	var t_mid: float = f.t
	c.set_level(2)
	c.set_level(3)
	assert_true(f.playing)
	assert_almost_eq(f.t, t_mid, 0.001, "a repeated update mid-wake leaves it running")
	var site: Node = c.get_parent()
	site.get_parent().remove_child(site)
	f._process(0.05)
	assert_false(f.playing, "out of the tree: settled at once")
	assert_false(f.load_visible())
	site.free()


func test_reduced_motion_still_delivers() -> void:
	Settings.reduced_motion = true
	var c: BaseCharacter = await _build(1)
	var f: StackFeed = _feed(c)
	c.set_level(2)
	var deck_inv: Transform3D = f.deck.affine_inverse()
	var load: Node3D = f.get_node("FirstLoad")
	while f.playing:
		f._process(0.05)
		if f.load_visible():
			var lp: Vector3 = deck_inv * load.position
			assert_almost_eq(lp.y, StackFeed.R_DRUM + 0.02, 0.001, "no tumble over the head")
	assert_false(f.load_visible(), "the load still goes in")
	assert_true(f.glow_lit())


func test_pause_holds() -> void:
	var c: BaseCharacter = await _build(1)
	var f: StackFeed = _feed(c)
	c.set_level(2)
	for k: int in 3:
		await get_tree().process_frame
	get_tree().paused = true
	var t0: float = f.t
	for k: int in 8:
		await get_tree().process_frame
	assert_almost_eq(f.t, t0, 0.0001, "paused: holds")
	get_tree().paused = false
	for k: int in 3:
		await get_tree().process_frame
	assert_gt(f.t, t0)


func test_far_wake_settles_at_once() -> void:
	var c: BaseCharacter = await _build(1)
	var f: StackFeed = _feed(c)
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.global_position = f.global_position + Vector3(0, 0, StackFeed.FAR_M + 40.0)
	cam.make_current()
	c.set_level(2)
	assert_false(f.playing)
	assert_false(f.load_visible())
	assert_true(f.glow_lit())

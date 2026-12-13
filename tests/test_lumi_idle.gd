extends GutTest
## [idle] Lumi's idle life (player/lumi_idle.gd, PatchModel.idle_*): the layers come in their order
## (settle, then looks, then rare fidgets, then the drowse), looks go to real things head first and
## the body after, fidgets never repeat back to back, a doze ends in one small startle, and the
## whole layer fades (never pops) the moment he is busy. Deterministic: seeded generators, a
## scripted clock and injected targets.

const DT: float = 1.0 / 60.0
## The model at the origin, facing -Z (left is -X).
const XF := Transform3D.IDENTITY


func _idle(seed_: int, targets: Array = []) -> LumiIdle:
	var idle := LumiIdle.new(seed_)
	idle.scan = func() -> Array: return targets
	return idle


static func _at(p: Vector3) -> Callable:
	return func() -> Variant: return p


func _model() -> PatchModel:
	var m := PatchModel.new()
	m.preview_variant = "aurora"
	add_child_autofree(m)
	return m


func test_settle_comes_first() -> void:
	var idle := _idle(1, [{"kind": "animal", "id": "cat", "pos": _at(Vector3(-2.0, 0.15, -3.0))}])
	var min_sink: float = 0.0
	var t: float = 0.0
	while t < 3.0:
		idle.tick(DT, t, false, XF)
		assert_eq(idle.fidget, "", "no fidget while he settles (%.2f s)" % t)
		assert_true(idle.target.is_empty(), "no look while he settles (%.2f s)" % t)
		min_sink = minf(min_sink, idle.sink)
		t += DT
	assert_gt(idle.relax, 0.9, "the arms have relaxed by 3 s")
	assert_lt(min_sink, -0.008, "a breath out sinks him about a centimetre")
	assert_between(idle.sink, -0.008, -0.003, "and he stays a little lower")


func test_looks_at_real_things_head_first() -> void:
	var cat := Vector3(-3.0, 0.15, -2.0)  # front left, about 56 degrees round
	var idle := _idle(5, [{"kind": "animal", "id": "cat", "pos": _at(cat)},
		{"kind": "robot", "id": "behind", "pos": _at(Vector3(0.5, 0.5, 4.0))}])
	var want: float = (LumiIdle.gaze_to(cat, XF) as Vector2).x
	var looks: int = 0
	var t0: float = -1.0
	var checked: int = 0
	var t: float = 0.0
	while t < 40.0:
		var before: Dictionary = idle.target
		idle.tick(DT, t, false, XF)
		if not idle.target.is_empty():
			assert_ne(idle.target.get("id"), "behind", "never something right behind him")
		if idle.target.get("id") == "cat" and before.get("id") != "cat":
			looks += 1
			t0 = t
		if t0 >= 0.0 and idle.target.get("id") == "cat":
			var s: float = t - t0
			if absf(s - 0.1) < DT * 0.5:
				assert_lt(idle.eyes.x, -0.05, "the eyes go first (eyes %.3f)" % idle.eyes.x)
			if absf(s - 0.3) < DT * 0.5:
				assert_gt(idle.head.y, 0.2, "then the head (%.3f rad)" % idle.head.y)
				assert_lt(idle.body_yaw, 0.05, "while the body has not moved yet (%.3f rad)" % idle.body_yaw)
				checked += 1
			if absf(s - 1.6) < DT * 0.5:
				assert_gt(idle.body_yaw, 0.25, "the body follows (%.3f rad)" % idle.body_yaw)
				assert_almost_eq(idle.head.y + idle.body_yaw, want, 0.08, "and together they face the cat")
				checked += 1
		t += DT
	assert_gt(looks, 1, "he looks at the cat now and then (%d looks)" % looks)
	assert_gt(checked, 1, "the timing was checked on a look")


func test_glances_with_nothing_about() -> void:
	var idle := _idle(9)
	var glances: int = 0
	var t: float = 0.0
	while t < 28.0:
		var had: bool = not idle.target.is_empty()
		idle.tick(DT, t, false, XF)
		if not had and not idle.target.is_empty():
			assert_eq(idle.target["kind"], "glance")
			glances += 1
		t += DT
	assert_gt(glances, 2, "he still looks about (%d glances)" % glances)


func test_fidgets_are_rare_and_never_repeat() -> void:
	var idle := _idle(7)
	var seen: Dictionary = {}
	var last: String = ""
	var before_last: String = ""
	for stretch: int in 30:
		var starts: Array = []
		var t: float = 0.0
		while t < 29.0:
			idle.tick(DT, t, false, XF)
			if idle.started != "":
				starts.append([t, idle.started])
				assert_ne(idle.started, last, "never the same fidget twice running")
				assert_ne(idle.started, before_last, "nor the one before (five to choose from)")
				before_last = last
				last = idle.started
				seen[idle.started] = true
			t += DT
		assert_gt(starts.size(), 0, "a fidget in a 29 s stretch")
		assert_between(float(starts[0][0]), 7.0, 12.9, "the first comes 7-12 s in")
		for i: int in range(1, starts.size()):
			var dur: float = float(LumiIdle.FIDGETS[starts[i - 1][1]][0])
			assert_between(float(starts[i][0]) - float(starts[i - 1][0]), dur + 8.0, dur + 20.9, "8-20 s apart")
		for i: int in 30:  # he moves for half a second: the next stretch starts over
			idle.tick(DT, 0.0, true, XF)
	assert_eq(seen.size(), 5, "all five fidgets come up: %s" % str(seen.keys()))


func test_nothing_while_busy() -> void:
	var idle := _idle(3, [{"kind": "animal", "id": "cat", "pos": _at(Vector3(-2.0, 0.15, -3.0))}])
	var t: float = 0.0
	while t < 60.0:
		idle.tick(DT, t, true, XF)
		assert_eq(idle.started, "", "no fidget while busy")
		assert_true(idle.target.is_empty(), "no looks while busy")
		t += DT
	assert_eq(idle.active, 0.0)
	assert_eq(idle.drowsy, 0.0, "no drowse while busy")


func test_drowse_then_sleep_then_wake() -> void:
	var idle := _idle(11)
	var lid_peak: float = 0.0
	var nod_min: float = 0.0
	var t: float = 0.0
	while t < 50.0:
		idle.tick(DT, t, false, XF)
		if t > 37.0:
			assert_eq(idle.started, "", "no fidget once drowsy (%.1f s)" % t)
		if t > 31.0 and t < 45.0:
			lid_peak = maxf(lid_peak, idle.lid)
			nod_min = minf(nod_min, idle.nod)
		if absf(t - 38.0) < DT * 0.5:
			assert_between(idle.drowsy, 0.2, 0.7, "drowsy by 38 s")
			assert_gt(idle.lid, 0.05, "lids a little lower")
		t += DT
	assert_gt(idle.drowsy, 0.97, "fully drowsy at the sleep")
	assert_gt(lid_peak, 0.9, "slow blinks close the eyes")
	assert_lt(nod_min, -0.06, "he nods off at least once")
	idle.tick(DT, 0.0, true, XF)
	assert_gt(idle.woke, 0.9, "woken from sleep: a startle")
	idle.tick(DT, 0.0, true, XF)
	assert_eq(idle.woke, 0.0, "only once")
	# A short stretch ends without one.
	t = 0.0
	while t < 20.0:
		idle.tick(DT, t, false, XF)
		t += DT
	idle.tick(DT, 0.0, true, XF)
	assert_eq(idle.woke, 0.0, "no startle when he was wide awake")


## The model with the layer on: it shows while he stands, follows a fidget and a look smoothly,
## and fades within a quarter second when he moves, with no jump in any joint on the way.
func test_model_layer_never_pops() -> void:
	var m := _model()
	var idle := _idle(4, [{"kind": "animal", "id": "cat", "pos": _at(Vector3(-2.5, 0.15, -2.0))}])
	idle.kinds = m.idle_kinds()
	idle.script_fidgets = [[6.0, "shake"], [9.0, "hopper"], [12.5, "claws"]]
	var joints: Array[Node3D] = [m._head, m._float, m._arm_r, m._arm_l, m._arm_r.get_meta("elbow"), m._arm_l.get_meta("elbow")]
	var prev: Array = []
	var worst: float = 0.0
	var worst_at: String = ""
	var t: float = 0.0
	var moving_from: float = 14.4
	var faded_at: float = -1.0
	while t < 15.2:
		var busy: bool = t >= moving_from
		var speed: float = clampf((t - moving_from) * 16.0, 0.0, 4.6) if busy else 0.0
		m.set_motion(speed, speed / 4.6, Vector2(0.0, 16.0 if busy and speed < 4.6 else 0.0), DT)
		idle.tick(DT, 0.0 if busy else t, busy, m.global_transform)
		idle.apply(m)
		m._process(DT)
		if t > 4.0 and t < moving_from:
			assert_gt(m.idle_amount(), 0.99, "the layer shows while he stands (%.2f s)" % t)
		if busy and faded_at < 0.0 and m.idle_amount() <= 0.0:
			faded_at = t - moving_from
		var now: Array = []
		for j: Node3D in joints:
			now.append(j.rotation)
		now.append(Vector3(0, m._float.position.y * 10.0, 0))  # 1 cm counts as 0.1
		if not prev.is_empty():
			for i: int in now.size():
				var d: float = ((now[i] as Vector3) - (prev[i] as Vector3)).length()
				if d > worst:
					worst = d
					worst_at = "joint %d at %.2f s" % [i, t]
		prev = now
		t += DT
	assert_true(m._idl_kind == "claws", "the scripted fidgets ran (last %s)" % m._idl_kind)
	assert_between(faded_at, 0.0, 0.25, "gone within a quarter second of moving (%.3f s)" % faded_at)
	assert_lt(worst, 0.09, "no joint jumps more than 0.09 rad in a frame (worst %.3f, %s)" % [worst, worst_at])


func test_idle_look_replaces_the_random_glance() -> void:
	var m := _model()
	var idle := _idle(2)
	var t: float = 0.0
	while t < 12.0:
		m.set_motion(0.0, 0.0, Vector2.ZERO, DT)
		idle.tick(DT, t, false, m.global_transform)
		idle.apply(m)
		m._process(DT)
		if t > 3.5:
			assert_eq(m._glance, 0.0, "no random glance on top of the idle look (%.2f s)" % t)
		t += DT


func test_idle_kinds_follow_the_build() -> void:
	var m := _model()
	assert_eq(m.idle_kinds().size(), 5, "Aurora can do all five")
	var sprout := PatchModel.new()
	sprout.preview_variant = "sprout"
	add_child_autofree(sprout)
	assert_false(sprout.idle_kinds().has("fin"), "no fin to flick without the fin")
	var patch_v := PatchModel.new()
	patch_v.preview_variant = "patch"
	add_child_autofree(patch_v)
	assert_false(patch_v.idle_kinds().has("hopper"), "the carry case keeps the left claw busy")


func test_scan_finds_nearby_robots_and_follows_them() -> void:
	var bot := Node3D.new()
	add_child_autofree(bot)
	bot.add_to_group("robot")
	bot.global_position = Vector3(1.0, 0.0, -5.0)
	var far := Node3D.new()
	add_child_autofree(far)
	far.add_to_group("robot")
	far.global_position = Vector3(0.0, 0.0, -40.0)
	var found: Dictionary = {}
	for c: Dictionary in LumiIdle.scan_around(get_tree(), null, Vector3.ZERO):
		if c["kind"] == "robot":
			found[c["id"]] = c
	assert_true(found.has(bot.get_instance_id()), "the robot 5 m away is worth a look")
	assert_false(found.has(far.get_instance_id()), "one 40 m away is not")
	var pos: Callable = found[bot.get_instance_id()]["pos"]
	bot.global_position = Vector3(2.0, 0.0, -4.0)
	assert_almost_eq((pos.call() as Vector3).distance_to(Vector3(2.0, 0.5, -4.0)), 0.0, 0.001, "the look follows it")
	bot.free()
	assert_null(pos.call(), "and lets go when it is gone")


## Patch's hook: the idle clock stops while he is busy (scooping, pressing a bale), the layer shows
## while he stands, and a doze broken by the scoop wakes him with a startle.
func test_patch_hook() -> void:
	var lumi := Patch.new()
	var inp := FeelProbe.FeelInput.new()
	inp.world_space = true
	lumi.input = inp
	lumi.enable_sphere(SphereSurface.new(1840.0), null)
	add_child_autofree(lumi)
	lumi.place_on_sphere(Vector3.UP * 1840.0, Vector3.FORWARD)
	var n: int = 0
	while lumi._idle_time < 1.6 and n < 1200:
		await get_tree().physics_frame
		n += 1
	assert_gt(lumi._idle_time, 1.5, "standing still counts")
	assert_false(lumi.idle_life.busy, "and leaves him free")
	inp.scoop = true
	for i: int in 6:
		await get_tree().physics_frame
	assert_eq(lumi._idle_time, 0.0, "scooping stops the idle clock")
	assert_true(lumi.idle_life.busy)
	inp.scoop = false
	for i: int in 3:
		await get_tree().physics_frame
	lumi._idle_time = 50.0
	for i: int in 30:
		await get_tree().physics_frame
	assert_true(lumi.model.sleeping, "asleep after 45 s")
	inp.scoop = true
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_false(lumi.model.sleeping, "the scoop wakes him")
	assert_true(lumi.model._idl_wake_t >= 0.0, "with a startle")
	inp.scoop = false


func test_leaving_a_town_releases_the_animal_lumi_was_following() -> void:
	var fa := Fauna.new()
	fa.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(fa)
	fa.add_to_group("fauna")
	var cat := Fauna.Animal.new()
	cat.kind = "cat"
	cat.fade = 1.0
	cat.pos = Vector3(0, 0, -3)
	fa.animals.append(cat)
	var targets := LumiIdle.scan_around(get_tree(), null, Vector3.ZERO)
	var idle := _idle(3)
	for candidate: Dictionary in targets:
		if candidate.id == cat:
			idle.target = candidate
	assert_false(idle.target.is_empty())
	if idle.target.is_empty():
		fa.free()
		return
	cat.pos.x += 1.0
	assert_eq(idle.target.pos.call(), cat.pos + Vector3.UP * 0.15)
	fa.free()
	idle._attend(DT, 4.0, XF)
	assert_true(idle.target.is_empty(), "the next town can supply a new look")


func test_junk_target_expires_with_the_field() -> void:
	var field := HexField.new()
	field.piece_alive = PackedByteArray([1])
	field.piece_pos = PackedVector3Array([Vector3.FORWARD])
	var position := LumiIdle._piece_pos(field, 0)
	assert_eq(position.call(), Vector3.FORWARD)
	field.piece_alive.clear()
	assert_null(position.call())
	field = null
	assert_null(position.call())

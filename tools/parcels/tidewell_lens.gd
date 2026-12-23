extends RefCounted
## The lens of the Pan Light (story/parcels/tidewell_lens.gd), played by tools/parcels/play.gd: a cloudy piece
## is put down again, the glass goes up, and the light is turned by walking round the crank and with E held.

const Whole := preload("res://tools/whole_game.gd")
const Play := preload("res://tools/parcels/play.gd")
const Lens := preload("res://story/parcels/tidewell_lens.gd")


## The first cloudy piece goes back on the ground, and the marker leads to another one.
static func held(so: SliceOrbit, d: Dictionary) -> void:
	var tree: SceneTree = so.w.get_tree()
	var w: Lens = _work(d)
	var kind: String = str(d["offers"][w._held])
	await _close_look(so, "3_%s" % kind, w)
	WalkPlanets._check(w._patch != null, "a %s piece shows on the ground what it is" % kind)
	if kind != "cloudy" or Lens.seen(d).filter(func(i: int) -> bool: return str(d["offers"][i]) == "cloudy").size() > 1:
		return
	var i: int = w._held
	await WalkPlanets._tap(tree, "interact")
	await WalkPlanets._wait(tree, 0.5)
	WalkPlanets._check(w._held < 0 and w._offers[i] != null, "the cloudy piece is put down again")
	WalkPlanets._check(w.old_target() != w._offers[i].global_position, "the marker leads to another piece")
	await Play.picture(so, "3_put_down", w._offers[i].global_transform.orthonormalized() * Vector3(1.6, 1.5, 2.6), w._offers[i].global_position)
	await Play.press_there(so)
	WalkPlanets._check(w._held >= 0 and w._held != i, "another piece is in his arms")
	if w._held >= 0 and str(d["offers"][w._held]) == "clear":
		await _close_look(so, "3_clear", w)


static func play(so: SliceOrbit, d: Dictionary) -> SliceOrbit:
	var tree: SceneTree = so.w.get_tree()
	await Play.until_target(tree)
	if not Lens.fitted(d):
		var x: Transform3D = _work(d)._case.global_transform
		await Play.picture(so, "5_case", x * Vector3(2.2, 2.2, 3.4), x * Vector3(0, 0.4, 0))
		await Play.press_there(so)
		WalkPlanets._check(_work(d)._carry != null, "the box of glass is in his arms")
		await Play.shot(tree, "5_carried")
		so = await _again(so, d)
		if so == null:
			return null
		if _work(d)._carry == null:
			WalkPlanets._check(_work(d)._case.visible, "after Continue the box stands by the rocket again")
			await Play.press_there(so)
		await Play.press_there(so)
		for i: int in 8:
			if _work(d).busy and DevHooks.get_s("parcel-shots", "") != "":
				await tree.create_timer(1.1).timeout  # the film's own clock: it is slow in a drawn run
				await Play.shot(tree, "6_up_%d" % i)
		await _until(tree, func() -> bool: return not _work(d).busy)
		WalkPlanets._check(Lens.fitted(d) and not _work(d).busy and is_instance_valid(_work(d)._lens), "the lens is in its ring")
		if Play.stuck():
			return null
	var light: Transform3D = _work(d).pan_light().global_transform
	await Play.picture(so, "7_deck", light * Vector3(7.5, 5.5, -17.0), light * Vector3(0, 0.5, -9.0))
	await Play.picture(so, "7_lens", light * Vector3(4.5, 17.5, -5.0), light * Vector3(0, 16.0, 0))
	for k: int in range(Lens.lit(d), 3):
		if k == 1:
			so = await _again(so, d)
			if so == null:
				return null
			await _until(tree, func() -> bool: return _work(d)._glow[0] > 0.9)
			WalkPlanets._check(Lens.lit(d) == 1 and _work(d)._glow[0] > 0.9 and _work(d)._glow[1] < 0.1, "one mark is lit after Continue")
		light = _work(d).pan_light().global_transform
		var m: Transform3D = _work(d)._marks[k].global_transform
		await Play.picture(so, "7_mark_%d" % k, m * Vector3(5.0, 3.0, 6.5), m * Vector3(0, 1.4, 0))
		if not _work(d)._at_crank():
			await Play.walk_there(so)
		await _until(tree, func() -> bool: return (so.w.get("sky_director") as SkyDirector).daylight < 0.3)
		WalkPlanets._check((so.w.get("sky_director") as SkyDirector).daylight < 0.3, "it is evening")
		WalkPlanets._check(_work(d)._at_crank(), "he is at the crank")
		if k == 0:
			await _walk_round(so, d, k)
		else:
			await _hold_e(so, d, k)
		WalkPlanets._check(Lens.lit(d) == k + 1, "mark %d has answered" % (k + 1))
		if Play.stuck():
			return null
		if k < 2:
			await _until(tree, func() -> bool: return _work(d)._glow[k] > 0.9)
			await Play.shot(tree, "8_answer_%d" % k)
			await _night(so, "8_crank_%d" % k, light * Vector3(-3.0 if k == 0 else 3.0, 4.0, -5.5), m.origin + light.basis.y * 3.5)
			await _night(so, "8_wide_%d" % k, light * Vector3(-13.0 if k == 0 else 13.0, 9.0, 16.0), light * Vector3(5.0 if k == 0 else -5.0, 4.0, -14.0))
	if DevHooks.get_s("parcel-shots", "") != "":
		for i: int in 5:
			await tree.create_timer(3.0).timeout
			await Play.shot(tree, "9_end_%d" % i)
	await Play.until_done(tree, d)
	so = await _again(so, d)
	if so == null:
		return null
	var w: Lens = _work(d)
	WalkPlanets._check(w._marks.size() == 3 and w._glow.min() > 0.9 and is_instance_valid(w._lens), "the lens and the three lamps are there for good")
	var before: float = w._light._angle
	await tree.create_timer(2.0).timeout
	WalkPlanets._check(absf(angle_difference(before, w._light._angle)) > 0.2, "and the light goes round by itself")
	await _night(so, "9_stays_a", light * Vector3(22.0, 6.0, 30.0), light * Vector3(-2.0, 8.0, -10.0))
	await _night(so, "9_stays_b", light * Vector3(-30.0, 3.0, -26.0), light * Vector3(4.0, 9.0, 4.0))
	await Play.picture(so, "9_stays_day", light * Vector3(-14.0, 6.0, -24.0), light * Vector3(0, 6.0, 0))
	return so


## For what takes its time in the game: a drawn run is much slower than the clock.
static func _until(tree: SceneTree, what: Callable) -> void:
	for i: int in 240:
		if what.call():
			return
		await WalkPlanets._wait(tree, 0.5)


static func _work(d: Dictionary) -> Lens:
	return WorldParcels.here.work(d) as Lens


## Quit and Continue. Left out in a drawn run: loading takes too long there for the walk's clock.
static func _again(so: SliceOrbit, d: Dictionary) -> SliceOrbit:
	if DevHooks.get_s("parcel-shots", "") != "":
		return so
	so = await Whole._again(so)
	if so == null:
		return null
	var tree: SceneTree = so.w.get_tree()
	for i: int in 120:
		if is_instance_valid(WorldParcels.here) and _work(d) != null and _work(d)._deck != null:
			break
		await WalkPlanets._wait(tree, 0.5)
	await WalkPlanets._wait(tree, 1.0)
	return so


## Lumi walks round the crank a small step at a time, the short way, and stops when the light is there.
static func _walk_round(so: SliceOrbit, d: Dictionary, k: int) -> void:
	var w: Lens = _work(d)
	var tree: SceneTree = so.w.get_tree()
	var lumi: Patch = so.w.get("patch")
	for i: int in 200:
		var off: float = w.off_mark(k)
		if absf(off) < deg_to_rad(2.0):
			break
		var at: Transform3D = w._deck.global_transform
		var p: Vector3 = at.affine_inverse() * lumi.global_position
		var a: float = atan2(p.x, p.z) + clampf(off / Lens.GEAR, -0.16, 0.16)
		lumi.place_on_sphere(at * Vector3(sin(a) * 1.9, p.y, cos(a) * 1.9), (at.origin - lumi.global_position).slide(lumi.up()).normalized(), true)
		await WalkPlanets._wait(tree, 0.05)
	WalkPlanets._check(absf(w.off_mark(k)) < deg_to_rad(Lens.NEAR_DEG), "walking round turned the light to mark %d" % (k + 1))
	for i: int in 20:
		if Lens.lit(d) > k:
			return
		await WalkPlanets._wait(tree, 0.3)


static func _hold_e(so: SliceOrbit, d: Dictionary, k: int) -> void:
	var tree: SceneTree = so.w.get_tree()
	WalkTravel._send("interact", true)
	for i: int in 200:
		if Lens.lit(d) > k:
			break
		await WalkPlanets._wait(tree, 0.3)
	WalkTravel._send("interact", false)


static func _close_look(so: SliceOrbit, what: String, w: Lens) -> void:
	var lumi: Patch = so.w.get("patch")
	var x: Transform3D = lumi.global_transform.orthonormalized()
	await WalkPlanets._wait(so.w.get_tree(), 0.2)
	await Play.picture(so, what, x * Vector3(3.0, 2.4, 3.4), x.origin.lerp(w._patch.global_position, 0.5) + x.basis.y * 0.6)


## A picture from a place of its own, at the hour that it is.
static func _night(so: SliceOrbit, what: String, from: Vector3, at: Vector3) -> void:
	if DevHooks.get_s("parcel-shots", "") == "":
		return
	var tree: SceneTree = so.w.get_tree()
	var cam := Camera3D.new()
	so.w.add_child(cam)
	cam.far = 5000.0
	cam.look_at_from_position(from, at, at.normalized())
	var before: Camera3D = tree.root.get_camera_3d()
	cam.current = true
	await WalkPlanets._wait(tree, 0.6)
	await Play.shot(tree, what)
	before.current = true
	cam.queue_free()

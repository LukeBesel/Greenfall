extends RefCounted
## The cold spring at Slagback Quarry (story/parcels/anvil_ice.gd), played by tools/parcels/play.gd: Lumi
## pushes the ice with the move keys, all the way from the yard into the basin.

const Whole := preload("res://tools/whole_game.gd")
const Play := preload("res://tools/parcels/play.gd")
const Ice := preload("res://story/parcels/anvil_ice.gd")
const Props := preload("res://story/parcels/anvil_ice_props.gd")

const MOVES: Array[String] = ["move_left", "move_right", "move_forward", "move_back"]
## `--parcel-straight`: no quit and Continue, for pictures on a machine that draws slowly.
const STRAIGHT := "parcel-straight"
const PUSH_MAX_S: float = 180.0


static func play(so: SliceOrbit, d: Dictionary) -> SliceOrbit:
	var tree: SceneTree = so.w.get_tree()
	await Play.until_target(tree)
	await WalkPlanets._wait(tree, 1.0)
	if not _work(d)._in():
		await _look(so, d, "5_land", Vector3(6.5, 5.0, 25.0), Vector3(1.5, 0.4, 6.0))
		await _look(so, d, "5_dry", Vector3(5.5, 2.6, 7.5), Vector3(6.6, 0.6, 0.6))
		_corridor(so, d)
		await _push(so, d, 0.45)
		if Play.stuck():
			return null
		await _look(so, d, "6_trail", Vector3(-3.5, 3.4, 21.5), Vector3(1.6, 0.2, 14.5))
		await _aside(so, d)
		var was: Vector2 = _work(d).ice_at()
		so = await _again(so)
		if so == null:
			return null
		await Play.until_target(tree)
		await WalkPlanets._wait(tree, 1.0)
		WalkPlanets._check(_work(d).ice_at().distance_to(was) < 0.05 and _work(d)._ice != null, "the ice is where he left it after Continue: %s, was %s" % [_work(d).ice_at(), was])
		await _push(so, d, 2.0)
		if Play.stuck():
			return null
	for i: int in 200:
		if _work(d).pots_open() >= 3:
			break
		if i % 6 == 0:
			await _look(so, d, "7_run_%02d" % (i / 6), Vector3(4.5, 2.6, 6.0), Vector3(3.2, 0.8, 0.4))
		await WalkPlanets._wait(tree, 0.5)
	WalkPlanets._check(_work(d).pots_open() >= 3, "the water came to pot %d" % _work(d).pots_open())
	if WorldParcels.at(d) == "back":
		var open: int = _work(d).pots_open()
		so = await _again(so)
		if so == null:
			return null
		await Play.until_target(tree)
		WalkPlanets._check(_work(d)._in() and _work(d).pots_open() >= open, "%d pots are in flower after Continue, were %d" % [_work(d).pots_open(), open])
	var film: int = 0
	for i: int in 400:
		if WorldParcels.at(d) == "done" and not _work(d).busy:
			break
		await WalkPlanets._wait(tree, 0.5)
		if StoryScene.busy(so.w) and i % 3 == 0:
			await Play.shot(tree, "8_film_%02d" % film)
			film += 1
	await Play.until_done(tree, d)
	_stays(d, "after the closing scene")
	so = await _again(so)
	if so != null:
		await WalkPlanets._wait(tree, 3.0)
		_stays(d, "after Continue")
		await _look(so, d, "9_stays", Vector3(8.5, 3.4, 11.0), Vector3(5.8, 0.6, 0.6))
		await _look(so, d, "9_basin", Vector3(-1.2, 3.0, 4.6), Vector3(0.6, 1.0, 0.0))
		await _look(so, d, "9_pots", Vector3(6.6, 1.7, 4.4), Vector3(6.9, 0.8, 0.8))
		await _look(so, d, "9_new_pot", Vector3(14.2, 1.7, 5.4), Vector3(12.4, 0.4, 1.8))
	return so


static func _again(so: SliceOrbit) -> SliceOrbit:
	return so if DevHooks.has(STRAIGHT) else await Whole._again(so)


static func _work(d: Dictionary) -> Ice:
	return WorldParcels.here.work(d) as Ice


static func _look(so: SliceOrbit, d: Dictionary, what: String, from: Vector3, at: Vector3) -> void:
	var x: Transform3D = _work(d)._spring.global_transform
	await Play.picture(so, what, x * from, x * at)


static func _stays(d: Dictionary, when: String) -> void:
	var w: Ice = _work(d)
	WalkPlanets._check(w != null and w._spring != null and w._ice != null and w._pool.visible and w._puddle.visible and w._new_pot != null, "%s: the ice, the water and the new pot are there" % when)
	if w != null and w._spring != null:
		for i: int in Props.POTS:
			var k: float = ((w._pots[i].get_child(-1) as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter("bloom")
			WalkPlanets._check(k > 0.99, "%s: pot %d is in flower" % [when, i + 1])


## Nothing solid where the ice may go, nor where Lumi has to stand to push it.
static func _corridor(so: SliceOrbit, d: Dictionary) -> void:
	var w: Ice = _work(d)
	var ball := SphereShape3D.new()
	ball.radius = 0.5
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	ask.collision_mask = PhysLayers.SOLID
	var skip: Array[RID] = []
	for b: Node in w.find_children("*", "StaticBody3D", true, false):
		skip.append((b as StaticBody3D).get_rid())
	ask.exclude = skip
	var space: PhysicsDirectSpaceState3D = (so.w as Node3D).get_world_3d().direct_space_state
	var hits: Dictionary = {}
	var s: float = -2.4
	while s < w._long:
		var dir: Vector3 = w.way_dir(s)
		var reach: float = w.room(s) + (Ice.ICE_ROUND + 1.2 if w.way_at(s).z > Props.RAMP_Z else 0.0)
		for k: int in range(-6, 7):
			var p: Vector3 = w.way_at(s) + dir.cross(Vector3.UP) * reach * k / 6.0
			for y: float in [0.75, 1.6]:
				ask.transform = Transform3D(Basis(), w._spring.global_transform * Vector3(p.x, w._ice_y(p) + y, p.z))
				for h: Dictionary in space.intersect_shape(ask, 4):
					hits["%s at %.0f m" % [(h["collider"] as Node).get_path(), s]] = true
		s += 0.5
	WalkPlanets._check(hits.is_empty(), "the path is clear, %.1f m long %s" % [w._long, str(hits.keys().slice(0, 6))])
	var reach_: TargetReach = TargetReach.for_world(so.w, true, w)
	for f: float in [0.0, 0.25, 0.5]:
		var at: Vector3 = w._spring.global_transform * w.way_at(w._long * f)
		WalkPlanets._check(reach_.reach(at) == "", "Lumi can come to the path at %.0f%%: '%s'" % [f * 100.0, reach_.reach(at)])


## Lumi walks round behind the ice and pushes it along the path, as far as `share` of it.
static func _push(so: SliceOrbit, d: Dictionary, share: float) -> void:
	var w: Ice = _work(d)
	var tree: SceneTree = so.w.get_tree()
	await Play.walk_there(so)
	var t: float = 0.0
	var still: float = 0.0
	var last: float = w.ice_at().x
	var shot_at: float = 0.12
	while t < PUSH_MAX_S and not w._in() and w.ice_at().x < w._long * share:
		_steer(so, w, Vector3.ZERO)
		await tree.physics_frame
		var dt: float = 1.0 / Engine.physics_ticks_per_second
		t += dt
		still = 0.0 if absf(w.ice_at().x - last) > 0.05 else still + dt
		if still == 0.0:
			last = w.ice_at().x
		if still > 12.0:
			break
		if w.ice_at().x > w._long * shot_at:
			await Play.shot(tree, "6_push_%02d" % int(shot_at * 100.0))
			shot_at += 0.15
	_let_go()
	WalkPlanets._check(w._in() or w.ice_at().x >= w._long * share, "he pushed the ice %.1f of %.1f m in %.0f s" % [w.ice_at().x, w._long, t])


## Pushed to the edge of the path, the ice stays on it, and E brings it back.
static func _aside(so: SliceOrbit, d: Dictionary) -> void:
	var w: Ice = _work(d)
	var tree: SceneTree = so.w.get_tree()
	for side: float in [1.0, -1.0]:
		for i: int in 60 * 14:
			if absf(w.ice_at().y) > w.room(w.ice_at().x) - 0.05 and w.ice_at().y * side > 0.0:
				break
			_steer(so, w, w.way_dir(w.ice_at().x).cross(Vector3.UP) * side)
			await tree.physics_frame
		_let_go()
		WalkPlanets._check(w.ice_at().y * side > w.room(w.ice_at().x) - 0.3, "he pushed it to the edge: %s" % w.ice_at())
		await WalkPlanets._wait(tree, 1.5)
		await Play.shot(tree, "6_edge_%d" % int(side))
		var patch: Patch = so.w.get("patch") as Patch
		WalkPlanets._check(patch.prompt.contains(WalkPlanets.tr_(str(d["middle_prompt"]))), "E is offered: '%s'" % patch.prompt)
		await WalkPlanets._tap(tree, "interact")
		for i: int in 40:
			await WalkPlanets._wait(tree, 0.5)
			if absf(w.ice_at().y) < 0.1 and not w._centring:  # it still glides the last hand's width
				break
		WalkPlanets._check(absf(w.ice_at().y) < 0.1, "E brought it back to the middle: %s" % w.ice_at())


## The move keys for a step round the ice, or against it once he stands behind it. `way`: where it should
## go, in the spring's frame (zero: along the path, back to its middle on the way).
static func _steer(so: SliceOrbit, w: Ice, way: Vector3) -> void:
	var patch: Patch = so.w.get("patch") as Patch
	var v: Vector2 = w.ice_at()
	if way == Vector3.ZERO:
		way = (w.way_at(v.x + 2.5) - w._ice.position) * Vector3(1, 0, 1)
	way = way.normalized()
	var him: Vector3 = w._spring.global_transform.affine_inverse() * patch.global_position
	var off: Vector3 = (him - w._ice.position) * Vector3(1, 0, 1)
	var side: Vector3 = way.cross(Vector3.UP)
	var beside: float = off.dot(side)
	var go: Vector3
	if off.dot(way) > -0.9:  # round it first
		go = (side * (2.4 if beside >= 0.0 else -2.4) - way * 1.6 - off) if absf(beside) > 1.6 else side * (1.0 if beside >= 0.0 else -1.0)
	elif absf(beside) > 0.55:
		go = (-way * 1.9 - off) * 0.45
	else:
		go = way - side * beside
	go = go.limit_length(1.0)
	var world_go: Vector3 = w._spring.global_basis * go
	var f: Basis = patch.sphere_cam.get("frame")
	var key := Vector2(world_go.dot(f.x), world_go.dot(f.z)).limit_length(1.0)
	for k: int in 4:
		var amount: float = maxf(0.0, [-key.x, key.x, -key.y, key.y][k])
		if amount > 0.02:
			Input.action_press(MOVES[k], amount)
		else:
			Input.action_release(MOVES[k])


static func _let_go() -> void:
	for a: String in MOVES:
		Input.action_release(a)

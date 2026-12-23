extends RefCounted
## The pool at Thaw Springs (story/parcels/rime_moss.gd), played by tools/parcels/play.gd: the pipes with a quit
## and Continue halfway, the ice, another quit, the plants, and the green pool after the last Continue.

const Whole := preload("res://tools/whole_game.gd")
const Play := preload("res://tools/parcels/play.gd")
const Moss := preload("res://story/parcels/rime_moss.gd")


static func play(so: SliceOrbit, d: Dictionary) -> SliceOrbit:
	var tree: SceneTree = so.w.get_tree()
	var kept: Dictionary = WorldParcels.own(d)
	await Play.until_target(tree)
	_check_place(so, d)
	if not kept.get("run", false):
		await _look(so, d, "5_frozen", Vector3(1.0, 6.0, 12.0), Vector3(2.4, 0.0, 1.0))
		var half: bool = false
		for press: int in 30:
			if WorldParcels.own(d).get("run", false):
				break
			if not half and Moss.flow(Moss.turns(d)).size() >= 3:
				half = true
				await WalkPlanets._wait(tree, 3.0)
				await _look(so, d, "6_half_joined", Vector3(-1.0, 4.4, 7.5), Vector3(0.0, 0.2, 0.0))
				var before: Array = Moss.turns(d).duplicate()
				so = await _again(so)
				if so == null:
					return null
				await Play.until_target(tree)
				WalkPlanets._check(Moss.turns(d).map(func(t: Variant) -> int: return int(t)) == before, "the pipes lie as they did after Continue: %s" % str(before))
			await _turn_one(so, d)
			if Play.stuck():
				return null
		WalkPlanets._check(WorldParcels.own(d).get("run", false), "the water runs through")
		if Play.stuck():
			return null
		await _until(tree, func() -> bool: return _work(d)._thaw > 0.4)
		await _look(so, d, "7_thawing", Vector3(2.6, 5.0, 10.0), Vector3(6.2, 0.0, 1.2))
	await _until(tree, func() -> bool: return WorldParcels.own(d).get("warm", false))
	WalkPlanets._check(WorldParcels.own(d).get("warm", false), "the ice is gone")
	so = await _again(so)
	if so == null:
		return null
	await Play.until_target(tree)
	WalkPlanets._check(_work(d)._thaw == 1.0, "and stays gone after Continue")
	await WalkPlanets._wait(tree, 6.0)
	await _look(so, d, "8_warm", Vector3(2.0, 4.4, 10.5), Vector3(5.4, 0.0, 1.8))
	await Play.press_there(so)
	WalkPlanets._check(WorldParcels.own(d).get("green", false), "the plants are in the pool")
	if Play.stuck():
		return null
	await WalkPlanets._wait(tree, 2.5)
	await Play.shot(tree, "9_letting_go")
	await _until(tree, func() -> bool: return _work(d)._front > Moss.SPREAD_M * 0.5)
	await Play.shot(tree, "9_spreading")
	await _until(tree, func() -> bool: return WorldParcels.at(d) == "done" and not _work(d).busy)
	await Play.until_done(tree, d)
	so = await _again(so)
	if so != null:
		await WalkPlanets._wait(tree, 8.0)
		WalkPlanets._check(_work(d) != null and _work(d)._front == Moss.SPREAD_M and _work(d)._tubs == null, "the green pool is there for good")
		await _look(so, d, "10_stays", Vector3(1.0, 5.0, 11.0), Vector3(4.6, 0.0, 1.2))
		await _look(so, d, "10_close", Vector3(5.0, 1.7, 7.0), Vector3(7.6, 0.3, 2.0))
	return so


## Waits for it; a drawn run is slow.
static func _until(tree: SceneTree, there: Callable) -> void:
	for i: int in 600:
		if there.call():
			return
		await WalkPlanets._wait(tree, 0.5)


## Quit and Continue. Not in a run that takes pictures: drawn, a new world takes minutes.
static func _again(so: SliceOrbit) -> SliceOrbit:
	return so if DevHooks.has("parcel-shots") else await Whole._again(so)


static func _work(d: Dictionary) -> Moss:
	return WorldParcels.here.work(d) as Moss


static func _look(so: SliceOrbit, d: Dictionary, what: String, from: Vector3, at: Vector3) -> void:
	await Play.picture(so, what, _work(d)._x * from, _work(d)._x * at)


## Lumi stands over the piece the marker shows and presses E once.
static func _turn_one(so: SliceOrbit, d: Dictionary) -> void:
	var tree: SceneTree = so.w.get_tree()
	if not await Play.walk_there(so):
		return
	var spot: Vector3 = WorldParcels.here.target()
	var piece: int = Moss.wrong_piece(Moss.turns(d))
	var was: int = int(Moss.turns(d)[piece])
	WalkPlanets._stand(so, so.w.get("patch"), spot + SphereGrid.frame(spot.normalized()).x * 0.3, spot)
	await WalkPlanets._wait(tree, 0.3)
	await WalkPlanets._tap(tree, "interact")
	await WalkPlanets._wait(tree, 0.6)
	WalkPlanets._check(int(Moss.turns(d)[piece]) == (was + 1) % 4, "E turns piece %d: the water comes %d pieces far" % [piece, Moss.flow(Moss.turns(d)).size()])


## Every piece and the pool's edge can be reached, and the pool stands on its own ground.
static func _check_place(so: SliceOrbit, d: Dictionary) -> void:
	var w: Moss = _work(d)
	var reach: TargetReach = TargetReach.for_world(so.w, true, w)
	for i: int in Moss.PIECES.size():
		WalkPlanets._check(reach.reach(w._x * Moss.cell_at(i)) == "", "Lumi gets to pipe %d" % i)
	WalkPlanets._check(reach.reach(w._x * (w._edge_toward(Moss.EDGE) + Vector3(-1.0, 0, 1.0))) == "", "and to the pool's edge")
	var around: TargetReach = TargetReach.for_world(so.w, true)
	var mid: Vector3 = w._x * Vector3(3, 0, 1.5)
	var shut: int = around.pockets(mid, 13.0, 17.0, 0.6)
	var f: Basis = SphereGrid.frame(mid.normalized())
	WalkPlanets._check(shut == 0, "no pocket to be shut in: %s" % str(around.last_shut.map(func(q: Vector2i) -> Vector3: return (w._x.affine_inverse() * (mid + (f.x * q.x + f.z * q.y) * 0.6)).snappedf(0.1))))
	var low: float = INF
	var high: float = -INF
	for i: int in 20:
		for j: int in 11:
			var h: float = w._ground_h(w._x, w._x * Vector3(Moss.GROUND.position.x + i, 0, Moss.GROUND.position.y + j))
			low = minf(low, h)
			high = maxf(high, h)
	WalkPlanets._check(low > -0.3 and high < 0.1, "the ground under it lies between %.2f and %.2f m" % [low, high])
	print("[parcel] the pool stands %.0f m from the pad, %s" % [(w._x * Moss.POOL).distance_to(w.pad()), str(w._x.origin)])

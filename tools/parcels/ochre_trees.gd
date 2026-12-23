extends RefCounted
## The windbreak at Bench Cut (story/parcels/ochre_trees.gd), played by tools/parcels/play.gd.

const Whole := preload("res://tools/whole_game.gd")
const Play := preload("res://tools/parcels/play.gd")
const Trees := preload("res://story/parcels/ochre_trees.gd")


static func play(so: SliceOrbit, d: Dictionary) -> SliceOrbit:
	var tree: SceneTree = so.w.get_tree()
	var n: int = Trees.trees(d)
	for k: int in range(Trees.planted(d).size(), n):
		if k == n / 2:
			so = await Whole._again(so)
			if so == null:
				return null
			await Play.until_target(tree)
			await WalkPlanets._wait(tree, 1.0)
			WalkPlanets._check(_work(d)._row.size() == k, "%d trees stand after Continue" % _work(d)._row.size())
		await Play.until_target(tree)
		if k == 0:
			await Play.shot(tree, "5_wind")
			await Play.picture(so, "5_row", _work(d)._air * Vector3(24.0, 7.0, 14.0), _work(d)._air * Vector3(0.0, 1.0, 0.0))
		await _plant(so, d)
		WalkPlanets._check(Trees.planted(d).size() == k + 1, "tree %d stands, wind %.2f" % [k + 1, Trees.wind(d)])
		if Play.stuck():
			return null
		await WalkPlanets._wait(tree, 0.4)
	await WalkPlanets._wait(tree, 5.0)
	await Play.shot(tree, "6_end")
	await Play.until_done(tree, d)
	so = await Whole._again(so)
	if so != null:
		await WalkPlanets._wait(tree, 3.0)
		WalkPlanets._check(_work(d)._row.size() == n, "the windbreak is there for good")
	return so


static func _work(d: Dictionary) -> Trees:
	return WorldParcels.here.work(d) as Trees


## The young tree stands where Lumi looks: he steps round until it fits.
static func _plant(so: SliceOrbit, d: Dictionary) -> void:
	var tree: SceneTree = so.w.get_tree()
	if not await Play.walk_there(so):
		return
	var spot: Vector3 = WorldParcels.here.target()
	var side: Vector3 = SphereGrid.frame(spot.normalized()).x
	for i: int in 8:
		if _work(d)._ghost.visible:
			break
		WalkPlanets._stand(so, so.w.get("patch"), so.globe.terrain.ground((spot + side.rotated(spot.normalized(), TAU * i / 8.0) * 1.6).normalized()), spot)
		await WalkPlanets._wait(tree, 0.6)
	await WalkPlanets._tap(tree, "interact")
	await WalkPlanets._wait(tree, 0.4)

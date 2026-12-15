extends "res://planet/sites/character/town_look.gd"
## Landing Yard (home, the start town): an old brick town square round the landing yard. A market
## on the west forecourt and a flower market on the east one (striped awnings, planters, street
## trees, lantern posts with bunting to the brick fronts), the main street north
## and south dressed with trees, planters and bunting across, and a street clock facing the yard.
## No water here (owner: no lake in the start town). Everything keeps clear of the yard (YARD_R),
## the start yard's machines (VerdanceSite.START_YARD_ANCHORS: all inside the yard or at the
## stations, x 16.5) and the lane north out of the yard (|x| < 2.5).


func build(c: BaseCharacter) -> void:
	for side: float in [-1.0, 1.0]:
		var bt := Batch.new(c.rng.seed + int(side * 7.0))
		_market(c, bt, side)
		await BuildBudget.check("site:character flush")  # [perf] geometry and meshes in separate frames
		flush(c, bt, "market_w" if side < 0.0 else "market_e")
		await BuildBudget.check("site:character")
	for sz: float in [-1.0, 1.0]:
		var bt := Batch.new(c.rng.seed + int(sz * 13.0))
		_main_street(c, bt, sz)
		await BuildBudget.check("site:character flush")
		flush(c, bt, "street_n" if sz < 0.0 else "street_s")
		await BuildBudget.check("site:character")
	# The town's own ivy cards already climb these fronts (docs/art/TOWN_LOOK.md): no second ivy here.
	print("[base-look] landing_yard: %d solids" % c.foot.size())


## One forecourt beside the yard (side -1 west, +1 east): a row of stalls with their backs to the
## brick fronts, a line of planters, trees and two lantern posts along the street, bunting from
## the lanterns to the walls.
func _market(c: BaseCharacter, bt: Batch, side: float) -> void:
	var face: float = -side * PI * 0.5  # stalls face the yard
	var stripes: Array = [["paint:awn_red", "paint:awn_cream"], ["paint:awn_teal", "paint:awn_cream"], ["paint:awn_ochre", "paint:awn_cream"], ["paint:awn_green", "paint:awn_cream"]]
	var k: int = 0 if side < 0.0 else 2
	for z: float in [-8.2, -4.6, 4.6, 8.2]:
		var p: Vector2 = first_free(c, [Vector2(side * 31.6, z), Vector2(side * 30.6, z), Vector2(side * 32.6, z)], Vector2(2.4, 3.4), 0.3)
		if p != Vector2.INF:
			stall(c, bt, p, face, stripes[k % stripes.size()])
		k += 1
	for z: float in [-5.4, 5.4]:
		var p: Vector2 = first_free(c, [Vector2(side * 26.9, z), Vector2(side * 27.6, z)], Vector2(0.9, 2.5))
		if p != Vector2.INF:
			planter(c, bt, p, PI * 0.5, 2.4)
	for z: float in [-9.8, 9.8]:
		var p: Vector2 = first_free(c, [Vector2(side * 26.9, z), Vector2(side * 27.6, z), Vector2(side * 26.9, z * 0.9)], Vector2(1.5, 1.5))
		if p != Vector2.INF:
			tree(c, bt, p, c.rng.randf_range(6.5, 8.0))
	var hooks: Array[Vector3] = []
	for z: float in [-2.1, 2.1]:
		var p: Vector2 = first_free(c, [Vector2(side * 26.6, z), Vector2(side * 27.4, z)], Vector2(0.5, 0.5), 0.6)
		if p != Vector2.INF:
			hooks.append(lantern(c, bt, p, 7.0, 0.0 if side < 0.0 else PI))
	if hooks.size() == 2:
		bunting(c, bt, hooks[0], hooks[1], 0.35)
	for hk: Vector3 in hooks:
		for dz: float in [-7.0, 0.0, 7.0]:
			var w: Dictionary = wall_hit(c, Vector2(hk.x, hk.z + dz), Vector2(side, 0.0), 16.0)
			if w.is_empty():
				continue
			var wp: Vector2 = w["p"]
			var wy: float = clampf(float(w["h"]) - 1.2, 5.9, 7.2)  # flags stay above 4.5 m
			bunting(c, bt, hk, Vector3(wp.x, wy, wp.y), 0.5)


## The main street north (sz -1) or south (+1) of the yard: lantern pairs with bunting across the
## open lots and the cross streets, street trees and planters on the kerbs, the clock on the north.
func _main_street(c: BaseCharacter, bt: Batch, sz: float) -> void:
	var lanterns: Dictionary = {}
	for z: float in [28.0, 42.0]:
		for x: float in [-23.9, -12.3, 12.3, 23.9]:
			var p: Vector2 = first_free(c, [Vector2(x, sz * z), Vector2(x, sz * (z + 1.5)), Vector2(x, sz * (z - 1.5))], Vector2(0.5, 0.5), 0.5)
			if p != Vector2.INF:
				lanterns[Vector2(x, z)] = lantern(c, bt, p, 7.4, PI * 0.5 if x > 0.0 else -PI * 0.5)
	for z: float in [28.0, 42.0]:
		for pair: Array in [[-12.3, 12.3], [-23.9, -12.3], [12.3, 23.9]]:
			var a: Variant = lanterns.get(Vector2(pair[0], z))
			var b: Variant = lanterns.get(Vector2(pair[1], z))
			if a is Vector3 and b is Vector3:
				bunting(c, bt, a, b, 0.75 if absf(float(pair[1]) - float(pair[0])) > 15.0 else 0.4)
	for z: float in [35.0, 48.5]:
		for x: float in [-12.3, 12.3]:
			var p: Vector2 = first_free(c, [Vector2(x, sz * z), Vector2(x, sz * (z + 1.5)), Vector2(x, sz * (z - 1.5))], Vector2(1.5, 1.5))
			if p != Vector2.INF:
				tree(c, bt, p, c.rng.randf_range(7.0, 8.5))
	for z: float in [31.5, 38.5, 45.5]:
		for x: float in [-12.3, 12.3]:
			var p: Vector2 = first_free(c, [Vector2(x, sz * z), Vector2(x + signf(x) * 0.6, sz * z)], Vector2(0.9, 2.1))
			if p != Vector2.INF:
				planter(c, bt, p, PI * 0.5, 2.0)
	if sz < 0.0:
		var cp: Vector2 = first_free(c, [Vector2(9.2, -24.2), Vector2(-9.2, -24.2), Vector2(8.0, -26.0), Vector2(-8.0, -26.0)], Vector2(1.0, 1.0), 0.8)  # beside the yard sign, not behind it
		if cp != Vector2.INF:
			clock_post(c, bt, cp, 0.0)
		var fc: Vector2 = first_free(c, [Vector2(-cp.x if cp != Vector2.INF else -9.0, -25.2), Vector2(-7.5, -26.5), Vector2(7.5, -26.5)], Vector2(2.2, 1.6), 0.6)
		if fc != Vector2.INF:
			flower_cart(c, bt, fc, 0.25 if fc.x < 0.0 else -0.25)
	# the corners of the square: a tree and a planter on each, where the kerb is free
	for sx: float in [-1.0, 1.0]:
		var tp: Vector2 = first_free(c, [Vector2(sx * 24.6, sz * 24.6), Vector2(sx * 26.5, sz * 24.4), Vector2(sx * 24.4, sz * 26.5)], Vector2(1.5, 1.5), 0.4)
		if tp != Vector2.INF:
			tree(c, bt, tp, c.rng.randf_range(6.5, 7.5))
		var pp: Vector2 = first_free(c, [Vector2(sx * 28.6, sz * 24.2), Vector2(sx * 24.2, sz * 28.6)], Vector2(2.2, 0.9), 0.4)
		if pp != Vector2.INF:
			planter(c, bt, pp, 0.0, 2.0)


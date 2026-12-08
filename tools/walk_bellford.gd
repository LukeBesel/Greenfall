class_name WalkBellford
extends RefCounted
## Bellford walk check (`--walk-bellford`, headless, `-- --fresh --orbit --no-intro`): the Wend and
## its bridge with real keys (W/A/S/D toward a target, E at the repair spot).
##   1. a new game has the river, both banks have hexes, the pad's bank is west
##   2. broken: walking at the bridge from the west end keeps Lumi on the west bank and out of the water
##   3. the repair spot asks for a cleaner west bank first; E there does nothing yet
##   4. with the west bank clean enough and the parts, E repairs it (flag set, parts spent)
##   5. fixed: Lumi walks over to the east bank, and back again
##   6. the flag is in the save (GameState.to_dict)
## [walk-bellford] lines; exit 1 on a failure.

const TAG: String = "[walk-bellford]"

static var _fails: Array[String] = []


static func run_dev(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	await tree.create_timer(DevHooks.get_f("walk-bellford", 6.0)).timeout
	var w: Node = so.w
	for k: int in 240:
		if not bool(w.get("building")) and w.get("patch") != null and Bellford.active():
			break
		await tree.create_timer(0.5).timeout
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	var bf: Bellford = Bellford.inst
	var p: Patch = w.get("patch")
	_check(bf != null, "the start city has its river (Bellford active)")
	if bf == null or p == null:
		_end(tree)
		return
	var g: Dictionary = bf.geo
	var br: Dictionary = g.get("bridge", {})
	var N: Vector2 = g["N"]
	_check(int(g.get("cells", 0)) > 120, "the river has %d hexes" % int(g.get("cells", 0)))
	_check(bf.west_cells.size() > 200 and bf.east_cells.size() > 100, "both banks have land (west %d, east %d hexes)" % [bf.west_cells.size(), bf.east_cells.size()])
	_check(not Bellford.on_east(so.globe.terrain.ground(g["c0"])), "the start pad is on the west bank")
	var west_end: Vector3 = bf.world_at(N * (float(br["a"]) - 5.0))
	var east_end: Vector3 = bf.world_at(N * (float(br["b"]) + 12.0))
	# 2. Broken.
	p.place_on_sphere(west_end + west_end.normalized() * 0.4, east_end - west_end)
	await _walk_to(tree, p, east_end, 14.0)
	_check(not Bellford.on_east(p.global_position), "broken bridge: Lumi stays on the west bank")
	_check(not p.call("_water_at", p.global_position), "broken bridge: Lumi is not in the water")
	# 3. Too early.
	var spot: Vector3 = Bellford.repair_spot()
	p.place_on_sphere(spot + spot.normalized() * 0.4, east_end - spot)
	await tree.create_timer(0.6).timeout
	var pr: String = bf.prompt()
	_check(pr.contains("%"), "the repair spot asks for a cleaner west bank first ('%s')" % pr)
	await WalkTravel._tap(tree, "interact")
	_check(not Bellford.bridge_fixed(), "E before the west bank is clean leaves the bridge broken")
	# 4. Repair with real E.
	(BellfordRiver.cfg()["bridge"] as Dictionary)["west_share"] = 0.0
	var cost: Dictionary = bf.cost()
	GameState.add_all(cost)
	GameState.add_all(cost)
	var before: Dictionary = {}
	for k: String in cost:
		before[k] = GameState.get_currency(k).to_float()
	await tree.create_timer(0.6).timeout
	_check(str(p.prompt).contains("Repair") or bf.prompt().contains("Repair"), "the repair spot offers the repair ('%s')" % bf.prompt())
	await WalkTravel._tap(tree, "interact")
	await tree.create_timer(0.5).timeout
	_check(Bellford.bridge_fixed(), "E at the repair spot repairs the bridge")
	for k: String in cost:
		_check(GameState.get_currency(k).to_float() < float(before[k]) - 0.5, "the repair took its %s" % k)
	# 5. Over and back.
	p.place_on_sphere(west_end + west_end.normalized() * 0.4, east_end - west_end)
	await tree.create_timer(2.2).timeout
	await _walk_to(tree, p, east_end, 22.0)
	_check(Bellford.on_east(p.global_position), "fixed bridge: Lumi walks over to the east bank (%.1f m from the far end)" % p.global_position.distance_to(east_end))
	await _walk_to(tree, p, west_end, 22.0)
	_check(not Bellford.on_east(p.global_position), "fixed bridge: Lumi walks back to the west bank")
	# 6. Saved.
	var d: Dictionary = GameState.to_dict()
	_check(bool((d.get("flags", {}) as Dictionary).get(Bellford.FLAG_FIXED, false)), "the bridge flag is in the save")
	_end(tree)


static func _walk_to(tree: SceneTree, p: Patch, to: Vector3, secs: float) -> void:
	var t: float = 0.0
	while t < secs:
		var u: Vector3 = p.global_position.normalized()
		var d: Vector3 = to - p.global_position
		d -= u * d.dot(u)
		if d.length() < 2.0:
			break
		WalkJourney._keys(p, d.normalized())
		await tree.create_timer(0.1).timeout
		t += 0.1
	WalkJourney._release()
	await tree.create_timer(0.3).timeout


static func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "ok  " if ok else "FAIL", what])
	if not ok:
		_fails.append(what)


static func _end(tree: SceneTree) -> void:
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)])
	await tree.create_timer(0.5).timeout
	tree.quit(0 if _fails.is_empty() else 1)

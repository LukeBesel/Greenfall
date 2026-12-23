class_name WalkBellford
extends RefCounted
## Bellford walk check (`--walk-bellford`, headless, `-- --fresh --orbit --no-intro`): the Wend and
## its bridge with real keys (W/A/S/D toward a target, E at the repair spot).
##   1. a new game has the river, both banks have hexes, the pad's bank is west
##   2. broken: walking at the bridge from the west end keeps Lumi on the west bank and out of the water
##   3. the repair spot asks for a cleaner west bank first; E there does nothing yet
##   4. with the west bank clean enough and the parts, E repairs it (flag set, parts spent)
##      Add --walk-bellford-load to take a bale through the repair and the crossing.
##   5. fixed: Lumi walks over to the east bank, then continues to Garden Row. Use --walk-bellford-legacy to test the old return trip.
##   6. the flag is in the save (GameState.to_dict)
## [walk-bellford] lines; exit 1 on a failure.

const TAG: String = "[walk-bellford]"

static var _fails: Array[String] = []


static func run_dev(so: SliceOrbit) -> void:
	# This fixture starts after the Workshop. Set the flags before Objectives
	# can queue the opening radio call during the initial city build.
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	Camp.stage_bin(so.w)
	var tree: SceneTree = so.w.get_tree()
	await tree.create_timer(DevHooks.get_f("walk-bellford", 6.0)).timeout
	var w: Node = so.w
	# Loading advances by frames. A fast simulation can use up the old
	# game-time timeout before the player even starts processing input.
	if bool(w.get("building")):
		await w.built
	await Loader.wait_done()
	if bool(w.get("building")) or w.get("objectives") == null:
		_check(false, "the start city finished loading")
		_end(tree)
		return
	var bf: Bellford = Bellford.inst
	var p: Patch = w.get("patch")
	_check(bf != null, "the start city has its river (Bellford active)")
	if bf == null or p == null:
		_end(tree)
		return
	var legacy := DevHooks.has("walk-bellford-legacy")
	if legacy:
		GameState.flags.erase("wend_local_route")
	var ob := w.get("objectives") as Objectives
	WalkTravel._set_story(ob, "hub_fly_2")
	_check(ob.current().get("id") == "wend_approach", "the first task is on the landing side")
	var expected := "0 / 16" if legacy else "0 / 50"
	_check(ob.progress()[1] == expected, "opening west quota %s (got %s)" % [expected, ob.progress()[1]])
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
	var pr: String = p.prompt
	_check(pr.contains(str(ob.current()["text"])) and pr.contains(str(ob.progress()[1])),
		"the bridge shows the same west bank task and block count as the card ('%s')" % pr)
	await WalkTravel._tap(tree, "interact")
	_check(not Bellford.bridge_fixed(), "E before the west bank is clean leaves the bridge broken")
	# 4. Repair with real E.
	clear_for_test(bf, "west", bf.west_needed())
	_check(ob.current().get("id") == "wend_repair", "working the near bank points to the repair")
	_check(ob.step_price() == bf.cost(), "card and bridge charge the same Parts")
	var cost: Dictionary = bf.cost()
	var short := float(cost.parts) - 1.0
	GameState.currencies["parts"] = BigNum.from_float(short)
	EventBus.currency_changed.emit("parts", GameState.get_currency("parts"))
	await tree.create_timer(0.6).timeout
	_check(p.prompt == "~ " + Currencies.need_text(cost, true), "the field shows only the missing Part")
	_check(ob.step_target(ob.current()).to == "hex", "one Part short sends Lumi back to salvage")
	await WalkTravel._tap(tree, "interact")
	_check(not Bellford.bridge_fixed() and is_equal_approx(GameState.get_currency("parts").to_float(), short),
		"a short payment keeps the Parts and the bridge stays closed")
	var cargo: JunkCube
	if DevHooks.has("walk-bellford-load"):
		cargo = JunkCube.create(BigNum.from_float(20.0), {})
		w.add_cube(cargo)
		cargo.global_position = p.global_position
		p.pick_up(cargo)
	GameState.add_currency("parts", BigNum.from_float(1.0))
	var target := ob.step_target(ob.current())
	_check(target.to == "place" and target.pos.is_equal_approx(spot), "the last Part points to the breaker")
	await tree.create_timer(0.6).timeout
	_check(p.prompt == bf.prompt() and not p.prompt.is_empty() and not p.prompt.begins_with("~ "), "the funded controls offer Interact")
	await WalkTravel._tap(tree, "interact")
	await tree.create_timer(0.5).timeout
	_check(Bellford.bridge_fixed(), "E at the repair spot repairs the bridge")
	if cargo:
		_check(p.carried.has(cargo), "the repair leaves the bale in Lumi’s hands")
	_check(ob.current().get("id") == "wend_east", "east cleanup follows the repair")
	_check(is_zero_approx(GameState.get_currency("parts").to_float()), "the repair took exactly its Parts")
	# 5. Walk from the actual controls, outside the rail. Follow the
	# mission's approach and exit points for the current profile.
	await tree.create_timer(2.2).timeout
	await _follow_bridge(tree, p, ob, "east")
	clear_for_test(bf, "east", bf.bank_goal())
	if legacy:
		_check(ob.current().get("id") == "wend_west", "legacy profile has remaining west work")
		await _follow_bridge(tree, p, ob, "west")
		clear_for_test(bf, "west", bf.bank_goal())
	else:
		_check(Bellford.on_east(p.global_position) and bf.shares.west >= bf.bank_goal(), "home bank finished before leaving the east bank")
	_check(not Bellford.crossing_due() and ob.current().get("id") == "hub_fly_2", "both banks lead to the Garden Row walk")
	if cargo:
		_check(p.carried.has(cargo), "the same bale survived the route")
	# 6. Saved.
	var d: Dictionary = GameState.to_dict()
	_check(bool((d.get("flags", {}) as Dictionary).get(Bellford.FLAG_FIXED, false)), "the bridge flag is in the save")
	_end(tree)


## Stage only cleanup totals in an isolated test. The repair price, the
## mission logic and the crossing remain live. Production never calls this.
static func clear_for_test(bf: Bellford, bank: String, threshold: float) -> void:
	var cells: SphereCells = bf.so.globe.cells
	var counts: Vector2i = bf.totals[bank]
	var left := ceili(threshold * counts.y) - counts.x
	var pool: PackedInt32Array = bf.west_cells if bank == "west" else bf.east_cells
	for c: int in pool:
		if left <= 0:
			break
		if cells.is_dirty(c) and not cells.has_flag(c, SphereCells.F_HUB):
			cells.set_junk(c, 0.0)
			left -= 1
	bf._measure()


static func stage_route() -> void:
	if not Bellford.crossing_due():
		return
	var town := Bellford.inst
	clear_for_test(town, "west", town.bank_goal())
	if not Bellford.bridge_fixed():
		town._fix(true)
	clear_for_test(town, "east", town.bank_goal())


static func _follow_bridge(tree: SceneTree, p: Patch, ob: Objectives, bank: String) -> void:
	for leg in 3:
		var guide := ob.step_target(ob.current())
		if guide.to != "place":
			break
		await _walk_to(tree, p, guide.pos, 32.0)
		print("[walk-bellford]   leg %d to %s: %.1f m short, on the deck %s, east %s, beside %s" % [leg + 1, guide.pos, OrbitUp.ground_dist(p.global_position, guide.pos),
			Bellford.deck_at(p.global_position), Bellford.on_east(p.global_position), WalkJourney._what_near(p)])
	_check(Bellford.on_east(p.global_position) == (bank == "east") and not Bellford.deck_at(p.global_position)
		and ob.step_target(ob.current()).to == "hex", "the guide leads across to a block on the %s bank" % bank)


static func _walk_to(tree: SceneTree, p: Patch, to: Vector3, secs: float) -> void:
	var t: float = 0.0
	var was: Vector3 = p.global_position
	var still: float = 0.0
	while t < secs:
		var u: Vector3 = p.global_position.normalized()
		var d: Vector3 = to - p.global_position
		d -= u * d.dot(u)
		if d.length() < 2.0:
			break
		WalkJourney._keys(p, d.normalized())
		await tree.create_timer(0.1).timeout
		t += 0.1
		# Trash is solid and can be climbed: a person who is stopped by it hops onto it.
		still = still + 0.1 if p.global_position.distance_to(was) < 0.15 else 0.0
		was = p.global_position
		if still > 0.6 and p.can_hop() and WalkJourney._solid_trash_ahead(p, d.normalized()):
			still = 0.0
			WalkTravel._send("jump", true)
			await tree.create_timer(0.4).timeout
			WalkTravel._send("jump", false)
			t += 0.4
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

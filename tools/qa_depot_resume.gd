extends Node
## Two launches on a fresh, isolated profile. Run from the project directory.
## dir=qa_depot_$(date +%s)
## godot --headless tools/qa_depot_resume.tscn -- --save-dir=$dir --fresh --stations=conveyor --no-intro
## godot --headless tools/qa_depot_resume.tscn -- --save-dir=$dir --menu --no-intro
##
## Quit while two bales are being swallowed, a third is riding the belt and a
## fourth is on the turntable. Start again via the title's real Continue button.

var _failed: bool = false
var _receipts: Dictionary = {}
var _depot: Depot
var _belt: Conveyor


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _run() -> void:
	var tree := get_tree()
	var fresh := DevHooks.has("fresh")
	if not SaveManager.dev_dir.begins_with("qa_depot_") or SaveManager.has_save() == fresh \
			or not (DevHooks.has("stations") if fresh else DevHooks.has("menu")):
		push_error("Use the two commands in tools/qa_depot_resume.gd with an unused qa_depot_ directory.")
		tree.quit(2)
		return
	reparent(tree.root)
	tree.create_timer(180.0, true, false, true).timeout.connect(func() -> void:
		push_error("Timed out waiting for the depot save/Continue check")
		tree.quit(2))
	Settings.reduced_motion = false
	EventBus.cube_cashed.connect(_receipt)
	var prior: Dictionary = {} if fresh else SaveManager.read_save(SaveManager.slot_path())
	Loader.goto("res://scenes/slice.tscn" if fresh else "res://scenes/main_menu.tscn")
	await Loader.wait_done()
	if not fresh:
		var button := tree.current_scene.get("_continue") as Button
		if not _check(button and button.is_visible_in_tree() and not button.disabled, "Continue is offered"):
			tree.quit(1)
			return
		button.pressed.emit()
		while not Loader.busy():
			await tree.process_frame
		await Loader.wait_done()
	var w := tree.current_scene
	_depot = w.get("depot") as Depot
	var stations := Stations.of(w)
	if not _check(_depot and stations and stations.conveyor, "Depot and Conveyor Feeder are present"):
		tree.quit(1)
		return
	_belt = stations.conveyor
	if fresh:
		await _save_during_intake(w)
	else:
		await _continue(w, prior)
	print("[depot QA] ", "FAIL" if _failed else "PASS", " ", SaveManager.slot_path())
	tree.quit(1 if _failed else 0)


func _save_during_intake(w: Node) -> void:
	var before := _totals(GameState.to_dict())
	var carried := _bale(w, 11, true)
	var patch: Patch = w.get("patch")
	patch.global_position = _depot.to_global(Vector3.UP * 0.3)
	patch.pick_up(carried)
	# Stage one crew delivery at the very end of the belt. Let the real
	# transfer, turntable, scale, and stack release run before the save.
	var loadout: Array[JunkCube] = [_bale(w, 17, true), _bale(w, 29, false), _bale(w, 43, true)]
	_belt.demo_load(loadout)
	var line: Conveyor.Line = _belt.lines["depot"]
	line.items[0]["s"] = line.total - 0.001
	_belt._physics_process(1.0 / 60.0)
	_depot._physics_process(1.0 / 60.0)
	var start := carried.global_position
	await get_tree().create_timer(0.12).timeout
	_check(is_instance_valid(carried) and carried.claimed and start.distance_to(carried.global_position) > 0.01
			and is_instance_valid(loadout[0]) and loadout[0].claimed, "both paid bales are still moving into the chute")
	_check(_belt._pending == loadout[2] and line.items.size() == 1, "one unpaid turntable bale and one unpaid belt bale")
	_check(_receipts == {11: false, 17: true}, "player handoff clears the crew tag, belt delivery keeps it")
	if _check(SaveManager.save_game(), "SaveManager wrote the mid-intake slot"):
		var saved := SaveManager.read_save(SaveManager.slot_path())
		_compare(_totals(saved), before, 28)
		_cargo(saved, {29: false, 43: true})


func _continue(w: Node, prior: Dictionary) -> void:
	var before := _totals(prior)
	_check(_totals(GameState.to_dict()).is_equal_approx(before) and _receipts.is_empty(), "Continue preserves all paid totals without replay")
	_check(w.patch.carried.is_empty(), "paid player stack is empty")
	var restored: Dictionary = {}
	for c: JunkCube in get_tree().get_nodes_in_group("junk_cube"):
		var value := roundi(c.value.to_float())
		restored[value] = c.has_meta("crew_delivery")
		var offset := _belt.to_local(c.global_position) - _belt.hopper_pos()
		_check(c.claimed or _belt.pad_contains(c.global_position), "restored bale %d on feeder, offset %s" % [value, offset])
	_check(restored == {29: false, 43: true}, "only unpaid bales restored with original receipt tags")
	# Let the real feeder take them, release both onto the scale and finish
	# both animations. An extra second catches an accidental tween payout.
	for i: int in 30:
		if _receipts.size() >= 2:
			break
		await get_tree().create_timer(0.5).timeout
	await get_tree().create_timer(1.0).timeout
	_check(_receipts == {29: false, 43: true}, "exactly two remaining sales retain their attribution")
	_check(get_tree().get_nodes_in_group("junk_cube").is_empty(), "all four bales consumed")
	if not _failed and _check(SaveManager.save_game(), "SaveManager wrote the settled slot"):
		var saved := SaveManager.read_save(SaveManager.slot_path())
		_compare(_totals(saved), before, 72)
		_cargo(saved, {})


func _bale(w: Node, value: int, crew: bool) -> JunkCube:
	var c := JunkCube.create(BigNum.from_float(value), {"volume": 12.0, "dominant": "metal"})
	if crew:
		c.set_meta("crew_delivery", true)
	w.add_cube(c)
	c.global_position = _depot.global_position + _depot.global_basis.y
	return c


func _receipt(amount: BigNum, _at: Vector3) -> void:
	if not _depot:
		_check(false, "sale during startup")
		return
	var value := roundi(amount.to_float() / _depot.sell_factor())
	for c: JunkCube in get_tree().get_nodes_in_group("junk_cube"):
		if c.claimed and roundi(c.value.to_float()) == value:
			_check(not _receipts.has(value), "one receipt for %d" % value)
			_receipts[value] = c.has_meta("crew_delivery")
			return
	_check(false, "unexpected receipt %d" % value)


func _totals(snapshot: Dictionary) -> Vector4:
	var stats: Dictionary = snapshot["stats"]
	var lumi: Dictionary = snapshot["flags"].get("lumi", {})
	return Vector4(BigNum.from_serialized(snapshot["currencies"]["cubes"]).to_float(),
			BigNum.from_serialized(stats["cubes_earned_total"]).to_float(),
			int(stats["cubes_cashed"]), int(lumi.get("total", 0)))


func _compare(after: Vector4, before: Vector4, sum: int) -> void:
	var gain := sum * _depot.sell_factor()
	var expected := Vector4(gain, gain, 2, 2 * LumiLevel.xp_for("bale_sold"))
	_check((after - before).is_equal_approx(expected), "wallet, lifetime, sales and XP %s -> %s (expected +%s)" % [before, after, expected])


func _cargo(snapshot: Dictionary, expected: Dictionary) -> void:
	var orbit: Dictionary = snapshot["orbit"]
	var held: Array = orbit["hub_worlds"]["0"]["stations"]["held"]
	var tags: Dictionary = {}
	for d: Dictionary in held:
		tags[roundi(BigNum.from_serialized(d["value"]).to_float())] = d.get("crew_delivery", false)
	_check(tags == expected and held.size() == expected.size(), "saved conveyor cargo %s" % tags)
	_check(orbit["cubes"].is_empty() and orbit["lumi"]["cargo"]["carried"].is_empty(), "no paid cargo on disk")


func _check(ok: bool, label: String) -> bool:
	if not ok:
		_failed = true
	print("[depot QA] ", "ok " if ok else "FAIL ", label)
	return ok

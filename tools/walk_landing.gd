class_name WalkLanding
extends RefCounted
## A landing on a new planet, played with real input: nothing stands at the landing yard, and Lumi gets
## going from an empty wallet (Lucas, 23 Dec: "Make sure garbage and all that is not setup when crash
## land. you build everything in the bases even later on").
##   Nothing: no trash bin, workbench, Bot Bay, Locker or signal tower stands; the bin's and the bench's
##     spots are marked, and the hidden bench is not solid. The card has a step.
##   E on the bin's spot, then on the bench's, builds each with 0 money; E again opens the workbench.
##   Trash scooped here (the scoop button held) is sold here: the money goes up from 0.
## Run: godot --headless --path . -- --fresh --orbit --no-intro --planet-start=ochre --walk-landing --save-dir=NAME
##   then the same without --fresh and --planet-start, with --walk-landing=reload: Continue keeps both.
## [walk-landing] lines, exit 1 on a failure. tools/check_exit.sh runs all four planets.

static var _fails: Array[String] = []


static func run_dev(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	var w: Node = so.w
	await tree.create_timer(6.0).timeout
	for k: int in 240:
		if not bool(w.get("building")) and w.get("objectives") != null and w.get("patch") != null and Camp.of(w) != null:
			break
		await tree.create_timer(0.5).timeout
	await Loader.wait_done()
	await tree.create_timer(1.0).timeout
	var nm: String = Homeward.planet_name(Homeward.current_planet())
	if DevHooks.get_s("walk-landing", "") == "reload":
		_check(Camp.bench_ok() and Camp.bin_ok() and so.bench.visible and (w.get("depot") as Depot).standing,
			"%s after Continue: the bin and the workbench Lumi built still stand" % nm)
	else:
		await _land(so, w, nm)
	print("[walk-landing] %s" % ("PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)))
	await tree.create_timer(1.0).timeout
	tree.quit(0 if _fails.is_empty() else 1)


static func _land(so: SliceOrbit, w: Node, nm: String) -> void:
	var tree: SceneTree = w.get_tree()
	var p: Patch = w.get("patch") as Patch
	var ob: Objectives = w.get("objectives") as Objectives
	var dep: Depot = w.get("depot") as Depot
	_check(Homeward.current_planet() > 0, "landed on %s" % nm)
	await WalkPlanets._close_docs(so)
	# 1. Nothing stands.
	_check(Camp.of(w).standing().is_empty(), "%s: no machine stands on landing (%s)" % [nm, str(Camp.of(w).standing())])
	_check(not Camp.bin_ok() and not dep.standing, "%s: no trash bin" % nm)
	_check(Camp.bench_missing() and not so.bench.visible and _solid(so.bench) == 0, "%s: no workbench, and nothing solid where it goes" % nm)
	_check(not BotBay.built() and not LockerCabinet.is_built() and SignalTower.tier() == 0, "%s: no Bot Bay, Locker or signal tower" % nm)
	var spot: Node3D = so.bench.get_parent().get_node_or_null("BuildSpot_bench") as Node3D
	_check(spot != null and spot.visible, "%s: the workbench's spot is marked" % nm)
	_check(ob.revealed and not ob.current().is_empty(), "%s: the card has a step ('%s')" % [nm, ob.texts(ob.current())[0] if not ob.current().is_empty() else ""])
	# 2. Both are built with an empty wallet.
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	GameState.currencies["parts"] = BigNum.from_float(0.0)
	await _press_at(so, w, dep.global_position, "Build the trash bin", nm)
	_check(Camp.bin_ok() and dep.standing, "%s: E builds the trash bin for free" % nm)
	await _press_at(so, w, so.bench_position(), "Build the workbench", nm)
	for k: int in 40:
		if Camp.bench_ok():
			break
		await tree.create_timer(0.25).timeout
	await tree.create_timer(1.0).timeout
	_check(Camp.bench_ok() and so.bench.visible and _solid(so.bench) > 0, "%s: E builds the workbench for free" % nm)
	_check(so.bench.scale.is_equal_approx(Vector3.ONE), "%s: it stands full size (%s)" % [nm, str(so.bench.scale)])
	_check(not is_instance_valid(spot) or spot.is_queued_for_deletion(), "%s: its marked spot is gone" % nm)
	await _press_at(so, w, so.bench_position(), "Open the workbench", nm)
	var up: UpgradesScreen = w.get("upgrades") as UpgradesScreen
	_check(up.is_open, "%s: E opens the workbench" % nm)
	if up.is_open:
		await WalkTravel._tap(tree, "ui_cancel")
		await tree.create_timer(0.6).timeout
	# 3. Trash from here earns money here.
	await _earn(so, w, p, dep, nm)
	SaveManager.save_game()


static func _earn(so: SliceOrbit, w: Node, p: Patch, dep: Depot, nm: String) -> void:
	var tree: SceneTree = w.get_tree()
	var hex: int = WalkTravel._junk_hex_near(so, 0, p.global_position, dep.global_position)
	_check(hex >= 0, "%s: there is trash near the yard" % nm)
	if hex < 0:
		return
	for k: int in 3:
		await WalkTravel._scoop_real(so, p, hex)
		if p.compartment.fill > 0.0 or not p.carried.is_empty():
			break
	_check(p.compartment.fill > 0.0 or not p.carried.is_empty(), "%s: holding Scoop fills the chest (%.1f)" % [nm, p.compartment.fill])
	var had: float = GameState.get_currency("cubes").to_float()
	if Pace.baler_unlocked() and not Pace.dump_allowed():
		if p.carried.is_empty():
			await tree.create_timer(1.0).timeout
			await WalkTravel._tap(tree, "cube")
			await tree.create_timer(3.0).timeout
		_check(not p.carried.is_empty(), "%s: the chest is pressed into a bale" % nm)
		WalkTravel._stand(so, p, dep.global_position, dep.bin_world())
	else:
		WalkTravel._stand(so, p, dep.bin_world() + (dep.global_position - dep.bin_world()).normalized() * 1.4, dep.bin_world())
	for k: int in 60:
		if GameState.get_currency("cubes").to_float() > had:
			break
		await tree.create_timer(0.25).timeout
	_check(GameState.get_currency("cubes").to_float() > had, "%s: the new bin pays for it (%.0f -> %.0f %s)" % [
		nm, had, GameState.get_currency("cubes").to_float(), Currencies.local_name()])


## Lumi stands by `at`, the prompt says `want`, E is pressed.
static func _press_at(so: SliceOrbit, w: Node, at: Vector3, want: String, nm: String) -> void:
	var tree: SceneTree = w.get_tree()
	var p: Patch = w.get("patch") as Patch
	WalkTravel._stand(so, p, at + (so.yard_point("pod") - at).normalized() * 1.5, at)
	await WalkTravel._frames(tree, 8)
	var seen: String = so.interact_prompt(p)
	_check(seen.contains(want), "%s: the prompt says '%s' ('%s')" % [nm, want, seen])
	await WalkTravel._tap(tree, "interact")
	await tree.create_timer(1.0).timeout


static func _solid(n: Node) -> int:
	return n.find_children("*", "CollisionShape3D", true, false).filter(func(c: Node) -> bool: return not (c as CollisionShape3D).disabled).size()


static func _check(ok: bool, what: String) -> void:
	print("[walk-landing] %s %s" % ["PASS" if ok else "FAIL", what])
	if not ok:
		_fails.append(what)

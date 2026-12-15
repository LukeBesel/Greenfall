extends RefCounted
## Exercise the final purchase, both uses of the real globe bed, orbital reunion,
## credits and free play. No save directory is needed. --fresh keeps the profile
## in memory. Pass --save-dir=UNIQUE_TEST_NAME to also check the world checkpoint.
## godot --headless --path . -- --fresh --orbit --no-intro --hop-skip --walk-homecoming
## With --save-dir it also quits to the title and presses Continue twice (TASKS.md "Next by impact"
## #10): once with all five worlds restored before the last purchase, once after the credits.

const TAG := "[walk-homecoming]"


static func run_dev(so: SliceOrbit) -> void:
	if WalkTravel._live:  # a Continue built a new world: the walk already running picks it up (WalkTravel._reload)
		WalkTravel._reborn = so
		return
	WalkTravel._live = true
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	if not _check(tree, DevHooks.has("fresh") and not Homeward.done() and not GameState.flags.get("home_last_seed", false), "fresh profile required"):
		return
	await WalkPlanets._ready(so)
	await WalkTravel._wait(tree, 2.0)
	var hd: HomewardDirector = HomewardDirector.of(w)
	var p: Patch = w.get("patch") as Patch
	if not _check(tree, hd != null and hd.map != null and p != null and Homeward.at_home_site(w), "at the home yard on Verdance"):
		return
	# Seed the state just before the last purchase. Use the actual price and
	# stored records so a mismatch between the gate and the map is visible.
	YardBuilds.mark_built("shuttle")
	YardBuilds.state()["bench"] = true
	GameState.orbit["rocket_owned"] = true
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	Homeward.state()["drive"] = 6
	for k: int in Homeward.planets().size():
		Homeward.state()["pct"][Homeward.planet_def(k)["id"]] = 1.0
	Homeward.hud_override = 1.0
	Homeward.mirror_stats()
	var cost: Dictionary = Homeward.drive_def(7)["cost"]
	WalkPlanets._set_money(float(cost.get("cubes", 0)), float(cost.get("parts", 0)))
	if SaveManager.dev_dir != "":  # [todo-qa] Continue with all five worlds restored, before the last purchase
		var so_r: SliceOrbit = await WalkTravel._reload(so, "five worlds restored")
		if not _check(tree, so_r != null, "Continue at five-world recovery builds the world again"):
			return
		so = so_r
		w = so.w
		hd = HomewardDirector.of(w)
		p = w.get("patch") as Patch
		var all_pct: bool = true
		for k: int in Homeward.planets().size():
			all_pct = all_pct and float(Homeward.state()["pct"].get(Homeward.planet_def(k)["id"], 0.0)) >= 0.999
		if not _check(tree, all_pct and Homeward.drive() == 6 and not Homeward.done() and not Homecoming.playing, "Continue keeps all five worlds at 100%, drive Mk VI, no ending yet"):
			return
		if not _check(tree, absf(GameState.get_currency("cubes").to_float() - float(cost.get("cubes", 0))) < 1.0 and absf(GameState.get_currency("parts").to_float() - float(cost.get("parts", 0))) < 1.0, "Continue keeps the money for Mk VII (%s cubes, %s parts)" % [GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float()]):
			return
		if not _check(tree, hd != null and hd.map != null and p != null and Homeward.at_home_site(w), "after Continue: at the home yard with the system map"):
			return
		Homeward.hud_override = 1.0
		WalkPlanets._set_money(float(cost.get("cubes", 0)), float(cost.get("parts", 0)))  # robot income while paused must not tip the price check
		await WalkTravel._wait_input(tree, p)
	if not _check(tree, StoryArc.full() and Homeward.drive_blocker(true) == "", "enough fuel, power and materials for Mk VII"):
		return
	hd.map.open_map(false, true)
	await WalkTravel._wait(tree, 1.5)
	var button: Button = WalkTravel._find_button(hd.map, TranslationServer.translate("Build the drive"))
	if not _check(tree, button != null and not button.disabled, "drive purchase available on the system map"):
		return
	await WalkTravel._click(tree, button)
	await WalkTravel._wait(tree, 0.5)
	hd.map.close_map()
	await WalkTravel._frames(tree, 5)
	if not _check(tree, Homeward.drive() == 7 and hd._bed != null and hd._bed.is_visible_in_tree(), "purchase places the last seed bed"):
		return
	if not _check(tree, GameState.get_currency("cubes").to_float() < 0.5 and GameState.get_currency("parts").to_float() < 0.5, "purchase took the listed price"):
		return
	var bed: Node3D = hd._bed
	WalkTravel._stand(so, p, bed.to_global(Vector3(0, 0, 1.7)), bed.global_position)
	await WalkTravel._wait_input(tree, p)
	await WalkTravel._tap(tree, "interact")
	if not _check(tree, HomewardDirector.home_ready(w) and (bed.get_node("Sprout") as Node3D).visible and not bool(w.get("launching")), "first interaction plants and stays on the ground"):
		return
	await WalkTravel._wait(tree, 0.5)
	await WalkTravel._tap(tree, "interact")
	for i: int in 180:
		if Homecoming.playing:
			break
		await WalkTravel._wait(tree, 0.25)
	if not _check(tree, Homecoming.playing, "second interaction launches the orbital reunion"):
		return
	if not DevHooks.has("watch-homecoming"):
		await WalkTravel._wait(tree, 1.0)
		await WalkTravel._tap(tree, "ui_cancel")
	var roll: CreditsRoll
	for i: int in 600:
		for child: Node in w.get_children():
			if child is CreditsRoll:
				roll = child
		if roll != null:
			break
		await WalkTravel._wait(tree, 0.25)
	if not _check(tree, roll != null and Homeward.done() and tree.paused, "home reached and credits running"):
		return
	if SaveManager.dev_dir != "":
		var saved: Dictionary = SaveManager.read_save(SaveManager.slot_path())
		var flags: Dictionary = saved.get("flags", {})
		if not _check(tree, flags.get("home_last_seed", false) and flags.get("credits_seen", false), "world checkpoint includes the final seed and credits"):
			return
	await WalkTravel._wait(tree, 1.0)
	await WalkTravel._tap(tree, "ui_accept")
	for i: int in 80:
		if not is_instance_valid(roll):
			break
		await WalkTravel._wait(tree, 0.25)
	if not _check(tree, not tree.paused and not Homecoming.playing and not bool(w.get("launching")) and not HomewardDirector.home_ready(w), "credits skipped and launch closed"):
		return
	if not _check(tree, p.is_visible_in_tree() and p.is_physics_processing() and (p.input as PlayerInput).enabled and so.cam.input_enabled and w.hud.visible, "player, camera and HUD restored"):
		return
	var start: Vector3 = p.global_position
	await WalkTravel._hold(tree, "move_right", 0.6)
	if not _check(tree, OrbitUp.ground_dist(start, p.global_position) > 0.2, "movement works after credits"):
		return
	if SaveManager.dev_dir != "":  # [todo-qa] Continue after the credits: free play, no second ending
		var so2: SliceOrbit = await WalkTravel._reload(so, "after credits")
		if not _check(tree, so2 != null, "Continue after credits builds the world again"):
			return
		var w2: Node = so2.w
		var p2: Patch = w2.get("patch") as Patch
		await WalkTravel._wait(tree, 3.0)
		var replay: bool = Homecoming.playing or bool(w2.get("launching")) or HomewardDirector.home_ready(w2)
		for child: Node in w2.get_children():
			replay = replay or child is CreditsRoll
		if not _check(tree, Homeward.done() and GameState.flags.get("credits_seen", false) and GameState.flags.get("home_last_seed", false), "Continue after credits keeps the ending done"):
			return
		if not _check(tree, not replay and not tree.paused, "Continue after credits does not replay the reunion or credits"):
			return
		if not _check(tree, p2 != null and p2.is_visible_in_tree() and (p2.input as PlayerInput).enabled and w2.hud.visible, "after Continue: player and HUD in free play"):
			return
		await WalkTravel._wait_input(tree, p2)
		var start2: Vector3 = p2.global_position
		await WalkTravel._hold(tree, "move_right", 0.6)
		if not _check(tree, OrbitUp.ground_dist(start2, p2.global_position) > 0.2, "movement works after Continue"):
			return
	if not _check(tree, WalkTravel._fails.is_empty(), "all controls were visible and bound"):
		return
	print(TAG, " ALL PASS")
	tree.quit(0)


static func _check(tree: SceneTree, ok: bool, what: String) -> bool:
	print(TAG, " PASS " if ok else " FAIL ", what)
	if not ok:
		tree.quit(1)
	return ok

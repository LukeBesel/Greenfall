extends RefCounted
## Exercise the final purchase, both uses of the real globe bed, orbital reunion,
## credits and free play. No save directory is needed. --fresh keeps the profile
## in memory. Pass --save-dir=UNIQUE_TEST_NAME to also check the world checkpoint.
## godot --headless --path . -- --fresh --orbit --no-intro --hop-skip --walk-homecoming

const TAG := "[walk-homecoming]"


static func run_dev(so: SliceOrbit) -> void:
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
	Camp.stage_bin(w)
	Homeward.state()["drive"] = 6
	for k: int in Homeward.planets().size():
		Homeward.state()["pct"][Homeward.planet_def(k)["id"]] = 1.0
	Homeward.hud_override = 1.0
	Homeward.mirror_stats()
	var cost: Dictionary = Homeward.drive_def(7)["cost"]
	WalkPlanets._set_money(float(cost.get("cubes", 0)), float(cost.get("parts", 0)))
	if not _check(tree, StoryArc.full() and Homeward.drive_blocker(true) == "", "enough fuel, power and materials for Mk VII"):
		return
	hd.map.open_map(false, true)
	await WalkTravel._wait(tree, 1.5)
	# The last drive is on Verdance's card. This made-up save never flew anywhere, so the map opens on
	# Ochre, its first trip; a save that was played through opens on Verdance (whole_game.gd, home).
	var button: Button
	for i: int in Homeward.planets().size():
		button = WalkTravel._find_button(hd.map, TranslationServer.translate("Build the drive"))
		if button != null:
			break
		await WalkTravel._tap(tree, "ui_left")
		await WalkTravel._wait(tree, 0.3)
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
	if not await plant_and_fly(so, hd._bed):
		return
	print(TAG, " ALL PASS")
	tree.quit(0)


## From the last seed's bed to free play after the credits, by the keys. False (and quit 1) on a failure.
## Also the end of a save played through all five planets (tools/whole_game.gd).
static func plant_and_fly(so: SliceOrbit, bed: Node3D) -> bool:
	var w: Node = so.w
	var tree: SceneTree = w.get_tree()
	var p: Patch = w.get("patch") as Patch
	WalkTravel._stand(so, p, bed.to_global(Vector3(0, 0, 1.7)), bed.global_position)
	await WalkTravel._wait_input(tree, p)
	await WalkTravel._tap(tree, "interact")
	if not _check(tree, HomewardDirector.home_ready(w) and (bed.get_node("Sprout") as Node3D).visible and not bool(w.get("launching")), "first interaction plants and stays on the ground"):
		return false
	await WalkTravel._wait(tree, 0.5)
	await WalkTravel._tap(tree, "interact")
	for i: int in 180:
		if Homecoming.playing:
			break
		await WalkTravel._wait(tree, 0.25)
	if not _check(tree, Homecoming.playing, "second interaction launches the orbital reunion"):
		return false
	if not DevHooks.has("watch-homecoming"):
		await WalkTravel._wait(tree, 1.0)
		await WalkTravel._tap(tree, "ui_cancel")
	var roll: CreditsRoll
	var bare: int = 0  # frames with the yard on screen between the film and the title
	var from: int = Time.get_ticks_msec()
	var dark_from: int = 0
	var darkest: int = 0  # longest unbroken black, in ms
	while roll == null and Time.get_ticks_msec() - from < 150000:
		var black: bool = false
		for child: Node in w.get_children():
			if child is CreditsRoll:
				roll = child
				black = roll._bg.color.a >= 1.0
			elif child is Homecoming:
				var film: Cine = (child as Homecoming)._c
				black = film != null and (not film._restored or film._fade.color.a >= 1.0)
				if film == null or film._fade.color.a < 0.99:
					dark_from = Time.get_ticks_msec()
				elif dark_from > 0:
					darkest = maxi(darkest, Time.get_ticks_msec() - dark_from)
		if not black:
			bare += 1
		await tree.process_frame
	if not _check(tree, bare == 0, "nothing of the yard shows between the film and the title (%d frames)" % bare):
		return false
	print("[walk-homecoming] film %.1f s, longest black %.1f s" % [(Time.get_ticks_msec() - from) / 1000.0, darkest / 1000.0])
	if DevHooks.has("watch-homecoming") and not _check(tree, darkest < 4000, "black lasts only a moment"):
		return false
	if not _check(tree, roll != null and Homeward.done() and tree.paused, "home reached and credits running"):
		return false
	if SaveManager.dev_dir != "":
		var saved: Dictionary = SaveManager.read_save(SaveManager.slot_path())
		var flags: Dictionary = saved.get("flags", {})
		if not _check(tree, flags.get("home_last_seed", false) and flags.get("credits_seen", false), "world checkpoint includes the final seed and credits"):
			return false
	while is_instance_valid(roll) and roll._t < 1.0:  # its own clock: it takes no key at first, and falls behind on a busy box
		await tree.process_frame
	await WalkTravel._tap(tree, "ui_accept")
	for i: int in 80:
		if not is_instance_valid(roll):
			break
		await WalkTravel._wait(tree, 0.25)
	if not _check(tree, not tree.paused and not Homecoming.playing and not bool(w.get("launching")) and not HomewardDirector.home_ready(w), "credits skipped and launch closed"):
		return false
	if not _check(tree, p.is_visible_in_tree() and p.is_physics_processing() and (p.input as PlayerInput).enabled and so.cam.input_enabled and w.hud.visible, "player, camera and HUD restored"):
		return false
	var start: Vector3 = p.global_position
	await WalkTravel._hold(tree, "move_right", 0.6)
	if not _check(tree, OrbitUp.ground_dist(start, p.global_position) > 0.2, "movement works after credits"):
		return false
	if not _check(tree, WalkTravel._fails.is_empty(), "all controls were visible and bound"):
		return false
	return true


static func _check(tree: SceneTree, ok: bool, what: String) -> bool:
	print(TAG, " PASS " if ok else " FAIL ", what)
	if not ok:
		tree.quit(1)
	return ok

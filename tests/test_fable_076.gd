extends GutTest
## F076: two save profiles taking turns in one process while the crew works.
## See docs/fable/F076.md. The game is the real one throughout
## (tools/fable/f076/slot_swap.gd); saves go to their own folder.

const Scan := preload("res://systems/fable/f076/state_scan.gd")
const Swap := preload("res://tools/fable/f076/slot_swap.gd")
const ProfileReset := preload("res://systems/fable/f076/profile_reset.gd")

## Values only the rich profile can own: its robots' names and its own unlock flag.
const MARKERS: PackedStringArray = ["F076-RICH", "f076_rich"]
## The defect this task found: new-look notices queued in one profile play in the next.
const NOTICE_KEYS: PackedStringArray = ["/root::parked", "res://systems/designs.gd::pending_toasts", "res://ui/design_toast.gd::_inst"]
## Carried over, read and judged harmless (docs/fable/F076.md has the reason for each).
const HARMLESS: PackedStringArray = [
	"/root/SaveManager::_write_path", "/root/SaveManager::_write_box", "/root/SaveManager::_write_parts",
	"/root/Audio::_last_play", "/root/Audio::_last_take", "/root/Audio::_next_player", "/root/Audio::_rep",
	"res://robots/robot_visual.gd::_sun_dir", "res://robots/robot_visual.gd::_sun_frame",
	"res://robots/worker_load.gd::_layers", "res://robots/worker_load.gd::_metal",
	# Clocks, counters, caches keyed by instance and random picks: they differ after any
	# session, and now and then two sessions happen to agree on one.
	"/root/Audio::_music", "/root/Audio::_music_last_us", "/root/Audio::game_t", "/root/DevHooks::_elapsed", "/root/DevHooks::_frames",
	"/root/GameState::_clock", "/root/GameState::_income_log", "/root/GameState::_sim_accum", "/root/GameState::flags",
	"/root/SaveManager::_timer", "/root/Settings::_text_binds", "/root/Vfx::_pool_idx", "res://art/asset_lib.gd::_lite_by_rid",
	"res://art/kit/kit_mesh.gd::stats", "res://automation/outposts.gd::_plan_cache", "res://core/currencies.gd::_hud_frame",
	"res://core/currencies.gd::_hud_shown", "res://fauna/fauna.gd::still_s", "res://fauna/fauna_space.gd::_tops",
	"res://planet/sites/site_reach.gd::_since", "res://planet/sites/site_reach.gd::frames_yielded", "res://systems/cradle_mode.gd::profile",
]


## A profile well into the game, through the calls play makes: money, upgrades, a crew of
## four, a Locker, three looks earned at once.
func _enrich(s: Swap) -> void:
	GameState.add_currency("cubes", BigNum.from_float(777001.0))
	GameState.add_currency("parts", BigNum.from_float(43.0))
	GameState.flags["f076_rich_unlock"] = true
	for id: String in ["baler", "lift_strength", "scoop_width", "tread_speed"]:
		Economy.buy_upgrade(id, 2)
	var home: int = s.crew().hub_cell
	for i: int in 3:
		s.crew().spawn("scoopie", 0, home, home, "F076-RICH-%d" % i)
	s.crew().spawn("haulbug", 0, home, home, "F076-RICH-H")


func _earn_looks() -> void:
	GameState.flags["locker_owned"] = true
	GameState.inc_stat("cubes_made", 600.0)
	GameState.inc_stat("wildlife_petted", 25.0)
	GameState.inc_stat("outposts_repaired", 3.0)


func test_scan_sees_statics_and_ignores_instance_ids() -> void:
	var rp: GDScript = load("res://systems/remote_progress.gd")
	var st := Scan.statics_of(rp)
	assert_true(st.has("_acc") and st.has("_snaps") and st.has("_gains"), "static variables are listed")
	assert_false(st.has("resource_path"), "the script's own properties are not")
	var a := Node.new()
	var b := Node.new()
	assert_eq(Scan.digest({"n": a, 2: [1.5, "x"]}), Scan.digest({2: [1.5, "x"], "n": b}), "same content, other instance, other key order")
	a.free()
	assert_eq(Scan.digest([a]), "[FREED]", "a freed object is named, not read")
	b.free()
	assert_ne(Scan.digest(PackedInt32Array([1, 2])), Scan.digest(PackedInt32Array([1, 3])))
	var res := Scan.carried_over({"clock": "1", "leak": "b", "same": "s"}, {"clock": "2", "leak": "b", "same": "s"}, {"clock": "3", "leak": "A", "same": "s"})
	assert_eq(Array(res["leaks"]), ["leak"])
	assert_eq(Array(res["noise"]), ["clock"])
	assert_eq(Scan.holding({"k": "{\"name\":\"F076-RICH-1\"}", "j": "x"}, MARKERS).keys(), ["k"])
	assert_eq(Array(Scan.save_diff({"a": 1, "b": [1, 2], "t": 5}, {"a": 1.0, "b": [1, 3], "t": 6}, ["t"])), ["/b[1] (2 against 3)"])
	var snap := Scan.snapshot(get_tree(), ["res://systems/remote_progress.gd"])
	assert_true(snap.has("res://systems/remote_progress.gd::_acc") and snap.has("/root/GameState::currencies") and snap.has("/root::parked"))


## Poor is loaded three times: twice after a session on a copy of itself (of different
## lengths) and once after a session on Rich. Whatever differs only after Rich was
## carried from Rich's game into Poor's.
func test_profiles_keep_their_own_wallet_crew_and_unlocks() -> void:
	var s := Swap.new(self)
	s.begin()
	var keep := "user://fable_f076_keep"
	await s.new_game(1, "Rich")
	_enrich(s)
	await s.play(12.0)
	assert_eq(s.crew().units.size(), 4)
	await s.quit()
	await s.new_game(2, "Poor")
	GameState.add_currency("cubes", BigNum.from_float(11.0))
	await s.play(4.0)
	var poor_first := s.summary()
	await s.quit()
	Swap.copy_dir(SaveManager.profile_dir(2), keep)
	var snaps: Array = []
	var saves: Array = []
	var sums: Array = []
	var rich_left := {}
	var lens := [6.0, 3.3, 6.0]
	for prev: int in [3, 3, 1]:
		Swap.copy_dir(keep, SaveManager.profile_dir(2))
		Swap.copy_dir(keep, SaveManager.profile_dir(3))
		var poor_files := Swap.folder_print(SaveManager.profile_dir(2))
		await s.continue_game(prev)
		assert_eq(s.crew().units.size(), 4 if prev == 1 else 0, "profile %d loads its own crew" % prev)
		await s.play(2.0)  # the first check after a load is silent by design
		if prev == 1:
			_earn_looks()
		await s.play(lens[snaps.size()])
		SaveManager.save_game(true, true)  # an autosave is still being written as the player quits
		if prev == 1:
			rich_left = s.summary()
		await s.quit()
		assert_eq(Swap.folder_print(SaveManager.profile_dir(2)), poor_files, "Poor's files while profile %d played" % prev)
		var other_files := Swap.folder_print(SaveManager.profile_dir(prev))
		await s.continue_game(2)
		snaps.append(Scan.snapshot(get_tree()))
		saves.append(s.save_now())
		sums.append(s.summary())
		await s.play(3.0)
		await s.quit(false)
		assert_eq(Swap.folder_print(SaveManager.profile_dir(prev)), other_files, "profile %d's files while Poor played" % prev)
	assert_eq(sums[2], sums[0], "Poor after Rich is Poor after its copy: wallet, crew, upgrades, unlock flags")
	for k: String in ["cubes", "parts", "crew", "upgrades", "pilot"]:
		assert_eq(sums[2][k], poor_first[k], "Poor's %s as it was saved" % k)
	var save_noise := Scan.save_diff(saves[0], saves[1])
	var save_leaks: Array = []
	for path: String in Scan.save_diff(saves[0], saves[2]):
		if not (path.get_slice(" (", 0) in Array(save_noise).map(func(n: String) -> String: return n.get_slice(" (", 0))):
			save_leaks.append(path)
	assert_eq(save_leaks, [], "what Poor would save next does not depend on who played before")
	assert_eq(Scan.holding(snaps[2], MARKERS), {}, "nothing of Rich's is left anywhere outside the scene")
	var res := Scan.carried_over(snaps[0], snaps[1], snaps[2])
	var unknown: Array = []
	for k: String in res["leaks"]:
		gut.p("carried from Rich: %s %s" % [k, Scan.where(snaps[0].get(k, "-"), snaps[2].get(k, "-"), 120)])
		if not (k in HARMLESS or k in NOTICE_KEYS):
			unknown.append(k)
	for k: String in res["noise"]:
		gut.p("carried from any session: %s %s" % [k, Scan.where(snaps[0].get(k, "-"), snaps[1].get(k, "-"), 100)])
	gut.p("%d pieces of state compared, %d depend on the save played before, %d on the session only" % [snaps[0].size(), res["leaks"].size(), res["noise"].size()])
	assert_gt(snaps[0].size(), 600)
	assert_eq(unknown, [], "every carried value has been read and judged")
	assert_true("res://systems/designs.gd::pending_toasts" in res["leaks"], "the scan finds the queued notices by itself")
	await s.continue_game(1)
	assert_eq(s.summary(), rich_left, "Rich comes back as it was left")
	Swap.wipe(keep)
	await s.end()


## The defect, in the player's steps: Rich earns two looks, quits to the title, and
## Poor is continued. Poor's game shows Rich's notices. With ProfileReset at the profile
## change it does not, and Rich keeps the looks either way.
func test_new_look_notices_follow_the_player_into_another_profile() -> void:
	var s := Swap.new(self)
	s.begin()
	await s.new_game(2, "Poor")
	await s.play(2.0)
	await s.quit()
	await s.new_game(1, "Rich")
	await s.play(2.0)
	for fixed: bool in [false, true]:
		if fixed:
			await s.continue_game(1)
			await s.play(2.0)  # the first check after a load is silent by design
			GameState.inc_stat("cubes_made", 600.0)
			GameState.inc_stat("plants_bloomed", 80.0)
		else:
			GameState.flags["locker_owned"] = true
			GameState.inc_stat("wildlife_petted", 25.0)
			GameState.inc_stat("outposts_repaired", 3.0)
		await s.play(2.0)
		var earned: Array = Designs.unlocked().duplicate()
		assert_eq(earned.size(), 5 if fixed else 3, "Rich earns two more looks")
		assert_gt(Designs.pending_toasts.size(), 0, "with notices still waiting")
		await s.quit()
		if fixed:
			ProfileReset.leave_profile()
		await s.continue_game(2)
		assert_eq(Designs.unlocked().size(), 1, "Poor owns only the first look")
		if fixed:
			assert_eq(Designs.pending_toasts.size(), 0, "fixed: nothing waits to be shown in Poor's game")
			await s.play(0.2)
			assert_false(Scan.snapshot(get_tree(), ["res://systems/designs.gd"])["/root::parked"].contains("design_toast"), "fixed: no card on screen")
		else:
			assert_gt(Designs.pending_toasts.size(), 0, "DEFECT: Rich's notices wait in Poor's game")
			var named: String = Designs.pending_toasts[0]
			assert_false(Designs.is_unlocked(named), "DEFECT: the notice names a look Poor does not own (%s)" % named)
			var waiting := Designs.pending_toasts.size()
			await s.play(8.0)
			assert_lt(Designs.pending_toasts.size(), waiting, "DEFECT: and they are played there")
			Designs.pending_toasts.clear()
		await s.quit(false)
		await s.continue_game(1)
		assert_eq(Designs.unlocked(), earned, "Rich keeps its looks")
		await s.quit()
	await s.end()

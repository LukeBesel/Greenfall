extends GutTest
## O138: replay both ending paths "from the Codex" on a finished profile, then let another save
## profile start a new campaign in the same process. Real production calls throughout:
## Homecoming.play_now (the orbital ending), VerdanceEnding.play (the one-planet ending),
## SaveManager.set_profile + CradleMode.reload_for_profile + ProfilePicker.start_new_game (the
## title screen's profile card and New Game), SaveManager.save_game / load_game.
##
## Finding 0 (limitation): base 6762a034 has no ending replay in the Codex. The Codex's only film
## button is "Watch the opening again" (Intro.replay). So "replay" here means calling the same
## production entry points a replay button would have to call, on a profile that has finished.

const DIR := "o138_test"

var _keep: Array
var _w: Node3D


func before_each() -> void:
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile.duplicate(true), CradleMode.persist,
		CradleMode.path_override, GameState.flags.duplicate(true), GameState.stats.duplicate(true), GameState.world, GameState.districts,
		GameState.currencies.duplicate(), GameState.reload_in_memory, Audio.get_music_mood()]
	SaveManager.dev_dir = DIR
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	GameState.new_game()
	CradleMode.profile = CradleMode.default_profile()
	CradleMode.apply_current()
	_w = _stub_world()


func after_each() -> void:
	SaveManager.finish_write()
	_wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	CradleMode.profile = _keep[3]
	CradleMode.persist = _keep[4]
	CradleMode.path_override = _keep[5]
	GameState.flags = _keep[6]
	GameState.stats = _keep[7]
	GameState.world = _keep[8]
	GameState.districts = _keep[9]
	GameState.currencies = _keep[10]
	GameState.reload_in_memory = _keep[11]
	if str(_keep[12]) != "":
		Audio.set_music_mood(str(_keep[12]))
	Homecoming.playing = false
	VerdanceEnding.playing = false
	BloomFinale.playing = false
	get_viewport().disable_3d = false


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


## The smallest world the films run in: a node with a `patch` (Lumi) and a camera.
func _stub_world() -> Node3D:
	var s := GDScript.new()
	s.source_code = "extends Node3D\nvar patch: Node3D\nvar launching := false\n"
	s.reload()
	var w: Node3D = s.new()
	add_child_autofree(w)
	var p := Node3D.new()
	p.name = "Patch"
	w.add_child(p)
	w.set("patch", p)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.current = true
	return w


## A profile that has seen the orbital ending, as Continue loads it: Homeward done, the world's
## ending flags, the Codex entry, stats.homecoming 1 (mirror_stats after a reload).
func _finish_orbital_profile() -> void:
	var s: Dictionary = Homeward.state()
	s["launched"] = true
	s["done"] = true
	s["drive"] = 7
	CradleMode.profile["unlocked"] = true
	CradleMode.profile["name"] = "Finished"
	GameState.flags["bloom_finale_seen"] = true
	GameState.flags["credits_seen"] = true
	GameState.flags["home_last_seed"] = true
	Codex.unlock("homeward:homecoming")
	Homeward.mirror_stats()
	assert_eq(float(GameState.stats.get("homecoming", 0)), 1.0, "fixture: one ending, as a reload counts it")
	assert_true(CradleMode.save_profile())
	assert_true(SaveManager.write_dict(SaveManager.slot_path(), GameState.to_dict()))


func _rolls() -> Array:
	return _w.get_children().filter(func(n: Node) -> bool: return n is CreditsRoll)


## Homecoming.play_now as a replay would call it; Esc pressed at once (Cine.skipped), the credits
## skipped as soon as they roll. Returns whether a credits roll appeared.
func _replay_homecoming() -> bool:
	var h: Homecoming = Homecoming.play_now(_w)
	assert_true(Homecoming.playing, "the replay owns the screen")
	h._c.skipped = true
	var rolled := false
	var t := 0.0
	while Homecoming.playing and t < 20.0:
		await get_tree().process_frame
		t += get_process_delta_time()
		for r: Node in _rolls():
			rolled = true
			(r as CreditsRoll).skip()
	assert_false(Homecoming.playing, "the replay finished within 20 s (%.1f s)" % t)
	await wait_frames(3)
	return rolled


## The other save profile, as the title screen's profile card and New Game do it.
func _new_campaign_in_profile_2() -> void:
	SaveManager.set_profile(2)
	CradleMode.reload_for_profile()
	assert_true(ProfilePicker.start_new_game("Second"), "New Game in profile 2")


## Everything a finished profile could carry into a fresh campaign in the same process.
func _assert_fresh_campaign(tag: String) -> void:
	assert_eq(SaveManager.profile_slot, 2, tag + ": profile 2")
	assert_false(Homecoming.playing, tag + ": Homecoming.playing")
	assert_false(BloomFinale.playing, tag + ": BloomFinale.playing")
	assert_false(BloomFinale.wrapping_up, tag + ": BloomFinale.wrapping_up")
	assert_false(VerdanceEnding.playing, tag + ": VerdanceEnding.playing")
	assert_false(CradleAnswers.playing, tag + ": CradleAnswers.playing")
	assert_false(Subtitles.film_holds_toasts, tag + ": Subtitles film hold (toasts held back)")
	assert_false(Homeward.done(), tag + ": Homeward done")
	assert_false(bool(Homeward.state().get("launched", false)), tag + ": Homeward launched")
	assert_eq(Homeward.drive(), 0, tag + ": drive tier")
	assert_false(bool(CradleMode.profile.get("unlocked", false)), tag + ": Cradle profile unlocked")
	assert_eq(str(CradleMode.profile.get("name", "")), "Second", tag + ": profile name")
	for f: String in ["bloom_finale_seen", "credits_seen", "home_last_seed", VerdanceEnding.FLAG, VerdanceEnding.FLAG_AT, "codex", "achievements"]:
		assert_false(GameState.flags.has(f), "%s: flag %s" % [tag, f])
	assert_false(Codex.is_unlocked("homeward:homecoming"), tag + ": Codex Homecoming page")
	assert_false(GameState.stats.has("homecoming"), tag + ": stats.homecoming")
	Homeward.mirror_stats()
	assert_false(GameState.stats.has("homecoming"), tag + ": stats.homecoming after mirror_stats")
	assert_false(SaveManager.has_save(0), tag + ": no world save yet in profile 2")


# --- Finding 0: what the Codex offers --------------------------------------------------------

func test_codex_offers_only_the_opening_film() -> void:
	var src: String = (load("res://ui/codex_screen.gd") as GDScript).source_code
	assert_true(src.contains("(intro as Intro).replay"), "the Codex rewatches the opening")
	for cls: String in ["Homecoming", "VerdanceEnding", "BloomFinale", "CreditsRoll"]:
		assert_false(src.contains(cls), "no %s replay in the Codex on base 6762a034" % cls)
	var e: Dictionary = Codex.entry("homeward:homecoming")
	assert_false(e.is_empty(), "the Homecoming page exists (text only)")


# --- Orbital ending -----------------------------------------------------------------------------

func test_orbital_replay_then_profile_2_new_campaign() -> void:
	_finish_orbital_profile()
	_w.patch.position = Vector3(5, 0, 5)
	var rolled: bool = await _replay_homecoming()
	# F1: the production entry is not replay-safe. It counts the ending again and rolls the credits
	# again whatever credits_seen says, and rewrites the world save.
	assert_eq(float(GameState.stats.get("homecoming", 0)), 2.0, "F1 documented: a replay via Homecoming.play counts the ending again (1 -> 2)")
	assert_true(rolled, "F1 documented: Homecoming rolls the credits again although credits_seen is true")
	assert_true(Homeward.done(), "done stays true")
	assert_eq(Audio.get_music_mood(), "homecoming", "F2 documented: the 'homecoming' music mood outlives the film (only a world's MusicHooks clears it)")
	var disk: Dictionary = SaveManager.read_world(SaveManager.slot_path())
	assert_eq(float((disk.get("stats", {}) as Dictionary).get("homecoming", 0)), 2.0, "F1 documented: the double count reached profile 1's world save")
	# Profile 2 starts a new campaign in the same process.
	await _new_campaign_in_profile_2()
	_assert_fresh_campaign("after orbital replay")
	# Profile 1 is as the replay left it (no loss).
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	assert_true(Homeward.done(), "profile 1 still done")
	assert_eq(str(CradleMode.profile.get("name", "")), "Finished")
	assert_true(SaveManager.load_game())
	assert_true(bool(GameState.flags.get("bloom_finale_seen", false)) and bool(GameState.flags.get("credits_seen", false)), "profile 1 keeps finale and credits")
	assert_true(Codex.is_unlocked("homeward:homecoming"), "profile 1 keeps its Codex page")


func test_orbital_reload_normalises_the_count() -> void:
	# O009's note, re-checked here: one played ending reads 2 in the session and 1 after a reload.
	var s: Dictionary = Homeward.state()
	s["drive"] = 7
	assert_true(CradleMode.save_profile())
	await _replay_homecoming()
	assert_eq(float(GameState.stats.get("homecoming", 0)), 2.0, "the first ending itself reads 2 (mirror_stats sets 1, inc_stat adds 1)")
	Homeward.mirror_stats()
	assert_eq(float(GameState.stats.get("homecoming", 0)), 1.0, "mirror_stats (every load) puts it back to 1")


func test_profile_switch_during_a_replay_releases_statics() -> void:
	# A quit to the title in the middle of the replay frees the film (the scene goes).
	_finish_orbital_profile()
	var h: Homecoming = Homecoming.play_now(_w)
	await wait_frames(5)
	assert_true(Homecoming.playing)
	assert_true(Subtitles.film_holds_toasts, "the film holds the toasts")
	_w.remove_child(h)
	h.free()
	await wait_frames(2)
	await _new_campaign_in_profile_2()
	_assert_fresh_campaign("after a replay cut off by a scene change")


# --- One-planet ending ------------------------------------------------------------------------

func test_one_planet_replay_moves_the_parked_ark_then_profile_2() -> void:
	GameState.flags[VerdanceEnding.FLAG] = true
	GameState.flags[VerdanceEnding.FLAG_AT] = [1.0, 0.0, 2.0]
	GameState.flags["bloom_finale_seen"] = true
	GameState.flags["credits_seen"] = true
	CradleMode.profile["name"] = "Finished"
	assert_true(CradleMode.save_profile())
	_w.patch.position = Vector3(40, 0, -30)
	var e: VerdanceEnding = VerdanceEnding.play(_w)
	assert_not_null(e, "the one-planet ending starts again on a finished save")
	await wait_frames(5)
	assert_true(VerdanceEnding.playing and BloomFinale.playing, "it raises both flags")
	e._skipped = true
	e._end()
	await wait_frames(3)
	assert_false(VerdanceEnding.playing or BloomFinale.playing, "skip releases both flags")
	assert_eq(_rolls().size(), 0, "credits_seen holds the roll back")
	# F3: the replay rewrites where the ark stays parked on later loads.
	assert_eq(GameState.flags[VerdanceEnding.FLAG_AT], [40.0, 0.0, -30.0], "F3 documented: FLAG_AT now follows where Lumi stood for the replay")
	await wait_seconds(1.6)
	await _new_campaign_in_profile_2()
	_assert_fresh_campaign("after one-planet replay")

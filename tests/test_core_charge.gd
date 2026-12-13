extends GutTest
## Lumi's Bloom Core (story/core_charge.gd): charge from blooms / hex levels / Verdance Bloom
## progress, never drops, 100% only with the Verdance Bloom, milestones recorded once in flags.

var _flags: Dictionary


class FilmRoom extends Node3D:
	var patch: Patch
	var hud: CanvasLayer
	var launching := false


class ShortMemory extends CoreCharge:
	var skip := false

	func measure() -> float:
		return 0.3

	func _beat_memory() -> bool:
		return skip


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	GameState.flags = {}


func after_each() -> void:
	DevHooks.args.erase("open-planets")
	GameState.flags = _flags


func test_compute_starts_low_and_caps_below_full() -> void:
	assert_almost_eq(CoreCharge.compute(0.0, 0.0, 0.0, false), CoreCharge.START, 0.0001)
	var most: float = CoreCharge.compute(1.0e6, 1.0e6, 0.999, false)
	assert_true(most < 1.0, "never full before the Verdance Bloom")
	assert_eq(CoreCharge.compute(0.0, 0.0, 0.0, true), 1.0)


func test_compute_grows_with_each_input() -> void:
	var base: float = CoreCharge.compute(0.0, 0.0, 0.0, false)
	assert_gt(CoreCharge.compute(20.0, 0.0, 0.0, false), base)
	assert_gt(CoreCharge.compute(0.0, 100.0, 0.0, false), base)
	assert_gt(CoreCharge.compute(0.0, 0.0, 0.3, false), base)


func test_bloom_progress_uses_thriving_hexes() -> void:
	assert_eq(CoreCharge.bloom_progress({}), 0.0)
	var half: float = CoreCharge.bloom_progress({"thriving_hexes": 207, "thriving_districts": 0, "planet_pct": 0.0})
	assert_almost_eq(half, 0.5, 0.01)
	# [beat] Three thriving districts are no longer the finale; the Cradle path is.
	assert_lt(CoreCharge.bloom_progress({"thriving_hexes": 0, "thriving_districts": 3, "planet_pct": 0.0}), 1.0)
	assert_eq(CoreCharge.bloom_progress({"cradle_returned": 1.0}), 1.0)
	assert_almost_eq(CoreCharge.bloom_progress({"campaign": 0.4}), 0.4, 0.001)


func test_campaign_progress_steps_along_the_cradle_path() -> void:
	var fh: Dictionary = {"dust_flats": 50, "frozen_port": 51, "sunken_city": 52, "cradle_returns": 53}
	var saved: Dictionary = GameState.flags.duplicate(true)
	var saved_d: Dictionary = GameState.districts.duplicate(true)
	GameState.flags.erase("cradle_returned")
	for k: String in ["dust_flats", "frozen_port", "sunken_city", "cradle_returns"]:
		GameState.flags.erase("frontier_seen_" + k)
	var p0: float = CoreCharge.campaign_progress(fh)
	GameState.flags["frontier_seen_dust_flats"] = true
	GameState.districts[50] = {"hub_level": 5, "frontier": {"growing_frac": 0.5}}
	var p1: float = CoreCharge.campaign_progress(fh)
	assert_gt(p1 - p0, 0.21, "a finished frontier is worth about a fifth of the path")
	GameState.flags["cradle_returned"] = true
	assert_eq(CoreCharge.campaign_progress(fh), 1.0)
	GameState.flags = saved
	GameState.districts = saved_d


func test_store_never_drops_and_records_beats_once() -> void:
	assert_eq(CoreCharge.store(0.2), [] as Array[int])
	assert_eq(CoreCharge.store(0.3), [25] as Array[int])
	assert_eq(CoreCharge.store(0.1), [] as Array[int])
	assert_almost_eq(CoreCharge.stored(), 0.3, 0.0001)
	# [pace2] On Verdance the core stops at the cap of the tech found so far (later planets).
	var keep: Dictionary = CradleMode.profile.duplicate(true)
	var keep_p: bool = CradleMode.persist
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	# [end] The cap is the five-planet campaign's (the Deep Drill is found on Ochre). With Ochre
	# closed nothing caps the core: tests/test_one_planet_ending.gd.
	DevHooks.args["open-planets"] = true
	assert_eq(CoreCharge.store(0.8), [50] as Array[int], "75% waits for the Deep Drill")
	assert_almost_eq(CoreCharge.stored(), Homeward.cap_for(0), 0.0001)
	for t: Dictionary in Homeward.tech_defs():
		Homeward.techs().append(str(t["id"]))
	assert_eq(CoreCharge.store(0.8), [75] as Array[int])
	assert_eq(CoreCharge.store(1.0), [100] as Array[int])
	CradleMode.profile = keep
	CradleMode.persist = keep_p
	assert_eq(CoreCharge.beats_done(), [25, 50, 75, 100])


func test_half_charge_has_one_visible_announcement(captions: bool = use_parameters([true, false])) -> void:
	var previous := Settings.subtitles_enabled
	Settings.subtitles_enabled = captions
	var core: CoreCharge = autofree(CoreCharge.new())
	var radio := Wren.new()
	add_child_autofree(radio)
	var speech: Array[String] = []
	var notices: Array[String] = []
	radio.line_out.connect(func(line: String, _stage: int) -> void: speech.append(line))
	var note := func(line: String, kind: String) -> void:
		if kind == "story":
			notices.append(line)
	EventBus.toast.connect(note)
	GameState.flags["signal_tower"] = 2
	core._announce_glow(radio)
	assert_eq(speech.size(), 1)
	assert_string_contains(speech.front(), "Half charged")
	assert_eq(notices.size(), 0 if captions else 1)
	GameState.flags["signal_tower"] = 0
	notices.clear()
	core._announce_glow(radio)
	assert_eq(speech.size(), 1)
	assert_eq(notices.size(), 1)
	assert_string_contains(notices.front(), "50%")
	assert_false(GameState.flags.has("wren_backlog"), "never replay this before a later goal")
	EventBus.toast.disconnect(note)
	Settings.subtitles_enabled = previous


func test_glow_brightens_after_half_charge() -> void:
	assert_eq(CoreCharge.glow_for_flags(), CoreCharge.GLOW_DIM)
	CoreCharge.store(0.5)
	assert_eq(CoreCharge.glow_for_flags(), CoreCharge.GLOW_BRIGHT)


## [qa] A beat reached but not played through (a quit in the middle of the 25% memory film, or the
## beat crossed while a screen was up and the game closed) was lost for good: store() marked it
## reached at once and the queue lived only in memory. It is owed until it has played.
func test_a_beat_cut_short_is_owed_on_the_next_load() -> void:
	assert_eq(CoreCharge.owed(), [] as Array[int], "a new game owes nothing")
	var got: Array[int] = CoreCharge.store(0.3)
	assert_eq(got, [25] as Array[int], "25% reached")
	assert_eq(CoreCharge.owed(), [25] as Array[int], "owed until it plays (a quit now keeps it)")
	CoreCharge.mark_played(25)
	assert_eq(CoreCharge.owed(), [] as Array[int], "played through: not owed")
	# JSON brings the lists back as floats.
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_eq(CoreCharge.owed(), [] as Array[int], "still not owed after a save and load")


func test_an_old_save_replays_no_beat() -> void:
	GameState.flags["core_charge"] = 0.6
	GameState.flags["core_beats"] = [25.0, 50.0]
	assert_eq(CoreCharge.owed(), [] as Array[int], "a save from before counts every reached beat as played")


func test_charging_ochre_first_keeps_the_verdance_films_for_verdance() -> void:
	var previous := CradleMode.profile
	var persist := CradleMode.persist
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	Homeward.make_planet_world(1)
	CradleMode.profile["current"] = 1
	var away: CoreCharge = autofree(CoreCharge.new())
	away._queue_beats(CoreCharge.owed())
	away._queue_beats(CoreCharge.store(0.8))
	assert_eq(away._pending, [50] as Array[int], "the glow still plays without taking control")
	assert_eq(CoreCharge.beats_done(), [25, 50, 75])
	assert_eq(CoreCharge.glow_for_flags(), CoreCharge.GLOW_BRIGHT)
	CoreCharge.mark_played(50)
	assert_eq(CoreCharge.owed(), [] as Array[int])
	# An old save interrupted one of the films on Ochre.
	GameState.flags["core_beats_played"] = [50.0]
	var resumed: CoreCharge = autofree(CoreCharge.new())
	resumed._queue_beats(CoreCharge.owed())
	assert_true(resumed._pending.is_empty())
	assert_true(CoreCharge.owed().is_empty())
	# Return to Verdance with its own slot, then break the first tech cap.
	CradleMode.profile["current"] = 0
	DevHooks.args["open-planets"] = true
	GameState.flags = {"core_charge": 0.68, "core_beats": [25.0, 50.0], "core_beats_played": [25.0, 50.0]}
	var home: CoreCharge = autofree(CoreCharge.new())
	home._queue_beats(CoreCharge.owed())
	home._queue_beats(CoreCharge.store(0.8))
	assert_true(home._pending.is_empty(), "the cap still holds")
	Homeward.techs().append("deep_drill")
	home._queue_beats(CoreCharge.store(0.8))
	assert_eq(home._pending, [75] as Array[int], "the Cradle is first seen here")
	assert_eq(CoreCharge.owed(), [75] as Array[int], "a quit mid-film still keeps Verdance's beat")
	CoreCharge.mark_played(75)
	assert_true(CoreCharge.owed().is_empty())
	CradleMode.profile = previous
	CradleMode.persist = persist


func _room() -> FilmRoom:
	var room := FilmRoom.new()
	add_child_autofree(room)
	room.patch = Patch.new()
	room.patch.world = room
	room.patch.input = PlayerInput.new()
	room.add_child(room.patch)
	room.patch.set_physics_process(false)
	room.hud = CanvasLayer.new()
	room.add_child(room.hud)
	return room


func test_memory_waits_for_work_and_keeps_the_owed_beat_until_it_plays() -> void:
	var room := _room()
	var cc := ShortMemory.new()
	autofree(cc)
	cc.world = room
	var old := Settings.subtitles_enabled
	Settings.subtitles_enabled = true
	CoreCharge.owed()
	watch_signals(EventBus)
	var p := room.patch
	p.compartment.pending = 0.5
	cc._process(CoreCharge.CHECK_S)
	assert_eq(CoreCharge.owed(), [25] as Array[int], "preserve the memory during a scoop")
	p.compartment.pending = 0.0
	p._cubing = 0.3
	cc._process(CoreCharge.CHECK_S)
	assert_eq(CoreCharge.owed(), [25] as Array[int], "finish pressing the bale")
	p._cubing = 0.0
	var bale := JunkCube.new()
	autofree(bale)
	p.carried.append(bale)
	cc._process(CoreCharge.CHECK_S)
	assert_eq(CoreCharge.owed(), [25] as Array[int], "let Lumi deliver it")
	p.carried.clear()
	cc._process(CoreCharge.CHECK_S)
	assert_eq(CoreCharge.owed(), [] as Array[int])
	assert_signal_not_emitted(EventBus, "toast", "WREN already confirmed the signal on screen")
	Settings.subtitles_enabled = old


func test_a_long_haul_cannot_hide_the_memory_and_a_skip_keeps_its_summary() -> void:
	var room := _room()
	var cc := ShortMemory.new()
	autofree(cc)
	cc.world = room
	cc.skip = true
	CoreCharge.owed()
	var bale := JunkCube.new()
	autofree(bale)
	room.patch.carried.append(bale)
	watch_signals(EventBus)
	for i: int in ceili(CoreCharge.WORK_GRACE_S / CoreCharge.CHECK_S) + 2:
		cc._process(CoreCharge.CHECK_S)
	assert_eq(CoreCharge.owed(), [] as Array[int])
	assert_signal_emit_count(EventBus, "toast", 1)
	assert_eq(room.patch.carried, [bale] as Array[JunkCube])
	room.patch.carried.clear()


func test_skip_and_pause_stay_live_through_the_last_wren_caption() -> void:
	var room := _room()
	var prev := Subtitles.current
	var old := Settings.subtitles_enabled
	Settings.subtitles_enabled = true
	var bar := Subtitles.new()
	room.add_child(bar)
	var film := Cine.new()
	film.world = room
	room.add_child(film)
	film.begin()
	film.wren("One last line.")
	film.end()
	await get_tree().process_frame
	assert_true(bar.is_busy("wren"))
	assert_false((room.patch.input as PlayerInput).enabled)
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_SPACE
	film._unhandled_input(key)
	assert_true(film._pauser.paused)
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	film._unhandled_input(cancel)
	assert_true(film.skipped)
	assert_false(film._pauser.paused)
	film._pauser.set_paused(false)
	await get_tree().process_frame
	assert_false(bar.is_busy("wren"), "skip clears the unread tail")
	await film.ended
	await get_tree().process_frame  # let Cine finish emitting before GUT frees its room
	assert_true((room.patch.input as PlayerInput).enabled)
	assert_true(room.hud.visible)
	Settings.subtitles_enabled = old
	Subtitles.current = prev


func test_crew_rewards_wait_for_the_film_and_survive_skip() -> void:
	var room := _room()
	var prev := Subtitles.current
	var enabled := Settings.subtitles_enabled
	Settings.subtitles_enabled = true
	var bar := Subtitles.new()
	room.add_child(bar)
	Subtitles.current = bar
	bar.queue_toast("Cleaned the riverbank", "story")
	var film := Cine.new()
	film.world = room
	room.add_child(film)
	film.begin()
	bar.queue_toast("New sale at the scale", "story")
	assert_true(Subtitles.film_holds_toasts)
	assert_eq(bar._held_toasts.size(), 2)
	assert_eq(bar.current_text(), "")
	film.wren("Here is our star.")
	assert_true(bar.is_busy("wren"))
	film.skipped = true
	await film.end()
	assert_false(Subtitles.film_holds_toasts)
	bar._flush_held_toasts()
	assert_eq(bar._held_toasts.size(), 0)
	assert_false(bar.is_busy("wren"))
	assert_eq(bar.current_text(), "Cleaned the riverbank")
	assert_eq(bar._queue.size(), 1, "the second reward still has a turn")
	await get_tree().process_frame
	Settings.subtitles_enabled = enabled
	Subtitles.current = prev


func test_interrupted_film_only_releases_its_own_caption_hold() -> void:
	var room := _room()
	for already_held: bool in [false, true]:
		Subtitles.film_hold(already_held)
		var film := Cine.new()
		film.world = room
		room.add_child(film)
		film.begin()
		assert_true(Subtitles.film_holds_toasts)
		film.free()
		assert_eq(Subtitles.film_holds_toasts, already_held)
	Subtitles.film_hold(false)
